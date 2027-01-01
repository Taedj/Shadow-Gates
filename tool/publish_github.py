"""Build and publish Shadow Gates and its Builder to GitHub on demand."""

import argparse
from contextlib import contextmanager
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import time
from urllib.request import Request, urlopen

from prepare_apk_update import find_aapt


ROOT = Path(__file__).resolve().parents[1]
REPO = "Taedj/Shadow-Gates"
ORIGIN = f"https://github.com/{REPO}.git"
RELEASES = f"https://github.com/{REPO}/releases"
PAGES = "https://taedj.github.io/Shadow-Gates/"
SOURCE_BRANCH = "main"
STAGING = ROOT / "build/github-publish"
STATE = STAGING / "release-state.json"
LIVE_CONTENT = ("content", "channels", "bundles")
APK_NAME = "app-debug.apk"
APK_OUTPUT = ROOT / "build/app/outputs/flutter-apk" / APK_NAME
PUBLISHED_SIGNER = "faec9846a84d6e0d4d567d5efc67c6611ffffd2e01fefb8ea794f0b59ad1419c"
BUILDER_FILES = (
    "index.html", "editor.css", "editor.js", "builder.js", "studio.js",
    "engine_studio.js", "hud_studio.js", "play_and_merge.js", "capabilities.generated.json",
    "manual.html",
)


def run(*args, cwd=None, capture=False, input_text=None):
    command = [str(arg) for arg in args]
    # Resolve Windows .bat wrappers on PATH as well as native executables.
    command[0] = shutil.which(command[0]) or command[0]
    result = subprocess.run(
        command, cwd=cwd or ROOT, check=True, capture_output=capture, input=input_text,
        text=True, encoding="utf-8", errors="replace",
    )
    return result.stdout.rstrip("\r\n") if capture else None


@contextmanager
def publisher_lock():
    # Windows releases the byte-range lock even when the console is closed.
    import msvcrt
    STAGING.mkdir(parents=True, exist_ok=True)
    with (STAGING / "publish.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError as error:
            raise ValueError("A publisher is already running. Wait for its window to finish.") from error
        yield


def write_state(state):
    temporary = STATE.with_suffix(".tmp")
    temporary.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")
    temporary.replace(STATE)


def git_output(*args, cwd=None):
    return run("git", *args, cwd=cwd, capture=True)


def source_paths():
    if git_output("branch", "--show-current") != SOURCE_BRANCH:
        raise ValueError(f"Open the game checkout on branch {SOURCE_BRANCH} before publishing.")
    if git_output("remote", "get-url", "--push", "--all", "origin") != ORIGIN:
        raise ValueError(f"Expected the game source origin to be {ORIGIN}.")
    staged = set(git_output("diff", "--cached", "--name-only", "-z").split("\0")) - {""}
    if staged.intersection(git_output("diff", "--name-only", "-z").split("\0")):
        raise ValueError("There are partially staged files. Finish those edits before publishing.")
    tracked = git_output("diff", "--name-only", "--no-renames", "-z", "HEAD").split("\0")
    if any(path.split("/", 1)[0] in (*LIVE_CONTENT, "docs") for path in tracked):
        raise ValueError("Local delivery files have edits. Publish content in the Builder and edit Builder source in tool/world_editor.")
    untracked = set(git_output("ls-files", "--others", "--exclude-standard", "-z").split("\0"))
    paths = {path for path in tracked if path}
    if any(path.startswith("validation/") or path == ".github/workflows/validate.yml"
           for path in paths | untracked):
        # The generated Pages commit is merged into this same checkout. Include
        # verified new dependencies first so they cannot block its fast-forward.
        generated = run("dart", "tool/sync_delivery_validator.dart", "--check",
                        "--list-files", capture=True).splitlines()
        paths.update(untracked.intersection(generated))
    # New files must be project sources. Keep worktrees, device settings,
    # credentials and generated output out of the public source branch.
    types = {
        "lib": {".dart"}, "server": {".dart"},
        "android": {".kt", ".java", ".gradle", ".kts", ".xml", ".png", ".webp"},
        "assets": {".png", ".jpg", ".jpeg", ".webp", ".wav", ".ttf", ".otf", ".json"},
        "test": {".dart", ".cjs", ".py", ".json"},
        "tool": {".dart", ".py", ".html", ".js", ".css", ".json", ".yml"},
        "gdd": {".md"}, "audit": {".md"},
    }
    for name in untracked:
        if not name or name.endswith("/"):
            continue
        file = Path(name)
        if len(file.parts) == 1 and file.suffix.lower() in {".md", ".bat"}:
            paths.add(name)
        elif file.suffix.lower() in types.get(file.parts[0], set()):
            if not any(part.startswith(".") for part in file.parts):
                paths.add(name)
    return sorted(paths)


def commit_source(tag):
    paths = source_paths()
    if paths:
        run("git", "--literal-pathspecs", "add", "--pathspec-from-file=-", "--pathspec-file-nul",
            input_text="\0".join(paths) + "\0")
        if git_output("diff", "--cached", "--name-only", "-z"):
            run("git", "commit", "-m", f"Publish Shadow Gates {tag} and Game Builder")


def sync_main():
    run("git", "fetch", "--no-tags", "origin", "main")
    base = git_output("merge-base", "HEAD", "origin/main")
    incoming = git_output("diff", "--name-only", "-z", base, "origin/main").split("\0")
    content_only = all(not path or path.split("/", 1)[0] in LIVE_CONTENT for path in incoming)
    mode = "--no-edit" if content_only else "--ff-only"
    run("git", "-c", "core.longpaths=true", "merge", mode, "origin/main")
    if git_output("diff", "--name-only", "origin/main", "HEAD", "--", *LIVE_CONTENT):
        raise ValueError("Local main differs from GitHub's published maps, assets or channels. Review the content changes before releasing.")


def source_id():
    files = git_output("ls-tree", "-z", "HEAD").split("\0")
    source = [entry for entry in files if entry and
              entry.split("\t", 1)[1] not in (*LIVE_CONTENT, "docs", "validation", ".github")]
    return hashlib.sha256("\0".join(source).encode()).hexdigest()


def gh(*args, capture=False):
    return run("gh", *args, "--repo", REPO, capture=capture)


def api(path, *flags):
    return json.loads(run("gh", "api", f"repos/{REPO}/{path}", *flags, capture=True))


def fetch_public(url, *, byte_range=None):
    headers = {"Range": byte_range} if byte_range else {}
    with urlopen(Request(url, headers=headers), timeout=30) as response:
        if byte_range and response.status != 206:
            raise ValueError("The published APK did not return a partial download.")
        return response.read()


def read_version():
    source = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    match = re.search(r"^version:[ \t]*(\d+\.\d+\.\d+)\+([1-9]\d*)[ \t]*$", source, re.M)
    if not match:
        raise ValueError("Set pubspec.yaml version to MAJOR.MINOR.PATCH+BUILD.")
    return match[1], int(match[2])


def release_version(local, latest):
    name, code = local
    live = latest["versionName"]
    if not re.fullmatch(r"\d+\.\d+\.\d+", live):
        raise ValueError("Invalid version in the published Android index.")
    major, minor, patch = map(int, live.split("."))
    if tuple(map(int, name.split("."))) <= (major, minor, patch):
        name = f"{major}.{minor}.{patch + 1}"
    return name, max(code, latest["versionCode"] + 1)


def set_release_version(version, code):
    spec = ROOT / "pubspec.yaml"
    labels = ROOT / "lib/core/i18n/app_locale.dart"
    updated, count = re.subn(rb"(?m)^version:[ \t]*\d+\.\d+\.\d+\+\d+[ \t]*(?=\r?$)",
                             f"version: {version}+{code}".encode(), spec.read_bytes())
    badges, badge_count = re.subn(rb"(?m)('alpha_badge': '[^'\r\n]*?)\d+\.\d+\.\d+",
                                  lambda match: match[1] + version.encode(), labels.read_bytes())
    if count != 1 or badge_count != 2:
        raise ValueError("Check pubspec.yaml and both localized alpha_badge versions.")
    for file, content in ((spec, updated), (labels, badges)):
        if file.read_bytes() != content:
            file.write_bytes(content)


def refresh_android_version(version, code):
    props = ROOT / "android/local.properties"
    raw = props.read_bytes()
    newline = b"\r\n" if b"\r\n" in raw else b"\n"
    for key, value in {
        "flutter.buildMode": "debug",
        "flutter.versionName": version,
        "flutter.versionCode": str(code),
    }.items():
        field = f"{key}={value}".encode("ascii")
        raw, count = re.subn(rb"(?m)^" + re.escape(key.encode()) + rb"=[^\r\n]*", field, raw)
        if not count:
            raw += (newline if raw and not raw.endswith(b"\n") else b"") + field + newline
    props.write_bytes(raw)


def stage_apk(stage, version, code, reuse):
    apk = stage / APK_NAME
    if reuse:
        if not apk.is_file():
            raise ValueError(f"No staged APK to reuse at {apk}. Run without --reuse-apk.")
    else:
        if apk.exists():
            raise ValueError(f"{apk} already exists. Use --reuse-apk to retry with that APK.")
        refresh_android_version(version, code)
        run(ROOT / "build_apk.bat", "--no-pause")
        partial = apk.with_suffix(".part")
        shutil.copy2(APK_OUTPUT, partial)
        partial.replace(apk)

    signer = Path(find_aapt()).with_name("apksigner.bat")
    signature = run(signer, "verify", "--print-certs", apk, capture=True)
    if f"certificate sha-256 digest: {PUBLISHED_SIGNER}" not in signature.lower():
        raise ValueError("APK signing certificate differs from the published debug APK.")
    tag = f"v{version}"
    run(sys.executable, ROOT / "tool/prepare_apk_update.py", REPO, tag, "--apk", apk)
    index = stage / "update.json"
    data = json.loads(index.read_bytes())
    if data["versionName"] != version or data["versionCode"] != code:
        raise ValueError("The staged APK version does not match pubspec.yaml.")
    return apk, index, data


def builder_package():
    files = {"docs/.nojekyll": b""}
    for name in BUILDER_FILES:
        source = ROOT / "tool/world_editor" / name
        files[f"docs/{name}"] = source.read_bytes().replace(b"\r\n", b"\n")
    for name in ("city_main_bg.png", "dungeon_gate.png"):
        files[f"docs/images/{name}"] = (ROOT / "assets/images" / name).read_bytes()
    return files


def verify_staged_builder(checkout, files):
    # Git filters can change the bytes between the working tree and the index.
    digests = {}
    for path, expected in files.items():
        staged = subprocess.check_output(["git", "cat-file", "blob", f":{path}"], cwd=checkout)
        if staged != expected:
            raise ValueError(f"Staged Builder file differs from source: {path}")
        digests[path] = hashlib.sha256(staged).hexdigest()
    schema = json.loads(files["docs/capabilities.generated.json"])["schemaVersion"]
    package_id = hashlib.sha256(json.dumps(digests, sort_keys=True).encode()).hexdigest()
    print(f"Verified Builder schema {schema}, {len(files)} files, SHA-256 {package_id}", flush=True)


def stage_builder(checkout):
    files = builder_package()
    for path, data in files.items():
        destination = checkout / path
        if destination.is_symlink() or not destination.resolve().is_relative_to(checkout.resolve()):
            raise ValueError(f"Invalid Builder destination: {path}")
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
    run("dart", "tool/sync_delivery_validator.dart", checkout)
    run("dart", "tool/sync_delivery_validator.dart", "--check", checkout)
    run("dart", "tool/validate_content.dart", checkout)
    run("git", "add", "--", *files, "validation", ".github/workflows/validate.yml", cwd=checkout)
    verify_staged_builder(checkout, files)
    run("git", "diff", "--cached", "--check", cwd=checkout)
    run("git", "--no-pager", "diff", "--cached", "--stat", cwd=checkout)
    return bool(run("git", "diff", "--cached", "--name-only", cwd=checkout, capture=True))


def find_release(tag):
    pages = api("releases?per_page=100", "--paginate", "--slurp")
    return next((release for page in pages for release in page if release["tag_name"] == tag), None)


def check_assets(release, expected):
    for asset in release["assets"]:
        name = asset["name"]
        if name not in expected:
            raise ValueError(f"Unexpected release asset {name}. Review the draft on GitHub.")
        file, digest = expected[name]
        if (asset["state"] != "uploaded" or asset["size"] != file.stat().st_size
                or asset["digest"] != f"sha256:{digest}"):
            raise ValueError(f"GitHub asset {name} differs from the staged file. Review the draft.")
    return set(expected) - {asset["name"] for asset in release["assets"]}


def prepare_builder(tag=None):
    run("node", "--test", "test/studio_publish_test.cjs")
    run("dart", "tool/generate_capabilities.dart", "--check")
    run("dart", "test/delivery_validation_check.dart")
    if tag:
        commit_source(tag)
    # Generate and verify files away from the developer's index. Only a
    # successful package can advance the current main checkout.
    with TemporaryDirectory(prefix="builder-", dir=STAGING, ignore_cleanup_errors=True) as directory:
        checkout = Path(directory) / "main"
        run("git", "clone", "--quiet", "--shared", "--branch", "main",
            "--config", "core.longpaths=true", ROOT, checkout)
        changed = stage_builder(checkout)
        if changed and tag:
            run("git", "-c", "user.name=" + git_output("config", "user.name"),
                "-c", "user.email=" + git_output("config", "user.email"),
                "commit", "--quiet", "-m", "Update hosted Game Builder and validator", cwd=checkout)
            run("git", "fetch", "--no-tags", checkout, "main")
            run("git", "merge", "--ff-only", "FETCH_HEAD")


def expected_assets(stage, digest):
    index = stage / "update.json"
    return {
        APK_NAME: (stage / APK_NAME, digest),
        "update.json": (index, hashlib.sha256(index.read_bytes()).hexdigest()),
    }


def wait_for_draft(tag, expected, complete=False):
    for delay in (0, 2, 4, 8, 15):
        time.sleep(delay)
        draft = find_release(tag)
        if not draft:
            continue
        if not draft["draft"]:
            raise ValueError(f"{tag} has already been published.")
        missing = check_assets(draft, expected)
        if not complete or not missing:
            return missing
    raise ValueError(f"Waiting for GitHub to show the verified {tag} draft. Run the batch again.")


def verify_publication(state):
    tag = state["tag"]
    stage = STAGING / tag
    expected = expected_assets(stage, state["sha256"])
    index = (stage / "update.json").read_bytes()
    files = builder_package()
    print("Checking GitHub Releases and waiting for the hosted Builder...")
    for delay in (0, 3, 6, 12, 20, 30, 30):
        time.sleep(delay)
        published = api("releases/latest")
        if published["tag_name"] != tag or check_assets(published, expected):
            continue
        try:
            if fetch_public(f"{RELEASES}/latest/download/update.json") != index:
                continue
            if fetch_public(f"{RELEASES}/download/{tag}/{APK_NAME}", byte_range="bytes=0-3") != b"PK\x03\x04":
                continue
            if any(fetch_public(f"{PAGES}{name}?release={tag}") != files["docs/" + name]
                   for name in BUILDER_FILES):
                continue
        except OSError:
            continue
        write_state({**state, "verified": True})
        print(f"Published and verified {RELEASES}/tag/{tag} and {PAGES}")
        return
    raise ValueError("GitHub verification is pending. Re-run the batch to check the same release.")


def publish(dry_run, reuse):
    paths = source_paths()
    if dry_run:
        print(f"Offline check of main. {len(paths)} source file changes.")
        prepare_builder()
        print("Dry run passed. No version edits, APK build, commits or GitHub writes.")
        return

    run("gh", "auth", "status", "--hostname", "github.com", capture=True)
    sync_main()
    paths = source_paths()
    latest = api("releases/latest")["tag_name"]
    local = read_version()
    state = json.loads(STATE.read_bytes()) if STATE.is_file() else {}
    same_source = not paths and state.get("source") == source_id()
    if same_source and state["tag"] == latest:
        if state.get("verified"):
            print(f"{latest} is already published. No new project changes.")
        else:
            verify_publication(state)
        return

    live = json.loads(fetch_public(f"{RELEASES}/download/{latest}/update.json"))
    version, code = release_version(local, live)
    tag = f"v{version}"
    resume = same_source and state["tag"] == tag and not state.get("verified")
    if reuse and (version, code) != local:
        raise ValueError("The current version is already published. Double-click the batch for a new build.")
    if state.get("tag") == tag and not same_source:
        if reuse:
            raise ValueError("The source changed since staging the APK. Run without --reuse-apk.")
        # Keep the previous draft intact when work changed after an interruption.
        version, code = release_version(local, {"versionName": version, "versionCode": code})
        tag = f"v{version}"
    stage = STAGING / tag
    stage.mkdir(parents=True, exist_ok=True)
    print(f"Shadow Gates {version}+{code} -> {REPO} main")
    draft = find_release(tag)
    if draft and not draft["draft"]:
        raise ValueError(f"The release {tag} already exists.")
    if git_output("ls-remote", "--tags", "origin", f"refs/tags/{tag}"):
        raise ValueError(f"Git tag {tag} already exists. Review GitHub Releases.")
    if not (reuse or resume):
        set_release_version(version, code)
        run("flutter", "pub", "get")
        run("dart", "pub", "get", "--offline", cwd=ROOT / "validation")
        run("flutter", "analyze", "--no-pub")
        run("flutter", "test", "--no-pub")
    prepare_builder(tag)
    source = source_id()
    _, _, data = stage_apk(stage, version, code, reuse or resume)
    if resume and state["sha256"] != data["sha256"]:
        raise ValueError("The staged APK changed since the interrupted upload.")
    state = {"tag": tag, "source": source, "sha256": data["sha256"], "verified": False}
    write_state(state)
    expected = expected_assets(stage, data["sha256"])
    if not draft:
        gh("release", "create", tag, "--target", git_output("rev-parse", "origin/main"), "--draft",
           "--title", f"Shadow Gates {tag} (build {code})",
           "--notes", f"Android debug build {code} and Game Builder update.")
    missing = wait_for_draft(tag, expected)
    if missing:
        gh("release", "upload", tag, *(expected[name][0] for name in sorted(missing)))
        wait_for_draft(tag, expected, complete=True)
    if api("releases/latest")["tag_name"] != latest:
        raise ValueError("The latest release changed during upload. Review the draft.")
    sync_main()
    if source_paths() or source_id() != source:
        raise ValueError("Source changed during the build. Re-run the batch to include those edits.")
    run("dart", "tool/validate_content.dart", ROOT)
    target = git_output("rev-parse", "HEAD")
    run("git", "-c", "credential.helper=", "-c", "credential.helper=!gh auth git-credential",
        "push", "origin", f"{target}:refs/heads/main")
    gh("release", "edit", tag, "--target", target, "--draft=false", "--latest")
    verify_publication(state)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="validate Builder staging offline")
    parser.add_argument("--reuse-apk", action="store_true", help="retry with the APK staged for this version")
    args = parser.parse_args()
    try:
        with publisher_lock():
            publish(args.dry_run, args.reuse_apk)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        if isinstance(error, subprocess.CalledProcessError) and error.stderr:
            print(error.stderr.strip(), file=sys.stderr)
        print(f"Publish stopped: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
