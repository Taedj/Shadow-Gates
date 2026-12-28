"""Build and publish Shadow Gates and its Builder to GitHub on demand."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from urllib.request import Request, urlopen

from prepare_apk_update import find_aapt


ROOT = Path(__file__).resolve().parents[1]
REPO = "Taedj/Shadow-Gates"
ORIGIN = f"https://github.com/{REPO}.git"
RELEASES = f"https://github.com/{REPO}/releases"
APK_NAME = "app-debug.apk"
APK_OUTPUT = ROOT / "build/app/outputs/flutter-apk" / APK_NAME
PUBLISHED_SIGNER = "faec9846a84d6e0d4d567d5efc67c6611ffffd2e01fefb8ea794f0b59ad1419c"
BUILDER_FILES = (
    "index.html", "editor.css", "editor.js", "builder.js", "studio.js",
    "engine_studio.js", "play_and_merge.js", "capabilities.generated.json",
)


def run(*args, cwd=ROOT, capture=False):
    command = [str(arg) for arg in args]
    # On Windows, .bat/.cmd wrappers (flutter.bat, dart.bat, build_apk.bat)
    # require shell=True so cmd.exe can dispatch them.
    shell = sys.platform == "win32"
    result = subprocess.run(
        command, cwd=cwd, check=True, capture_output=capture,
        text=True, encoding="utf-8", errors="replace", shell=shell,
    )
    return result.stdout.strip() if capture else None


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
        run("flutter", "analyze", "--no-pub")
        run("flutter", "test", "--no-pub")
        refresh_android_version(version, code)
        run(ROOT / "build_apk.bat", "--no-pause")
        shutil.copy2(APK_OUTPUT, apk)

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


def stage_builder(checkout):
    for name in BUILDER_FILES:
        shutil.copyfile(ROOT / "tool/world_editor" / name, checkout / "docs" / name)
    for name in ("city_main_bg.png", "dungeon_gate.png"):
        shutil.copyfile(ROOT / "assets/images" / name, checkout / "docs/images" / name)
    run("dart", "tool/sync_delivery_validator.dart", checkout)
    run("dart", "tool/sync_delivery_validator.dart", "--check", checkout)
    run("dart", "tool/validate_content.dart", checkout)
    run("git", "add", "--", "docs", "validation", ".github/workflows/validate.yml", cwd=checkout)
    run("git", "diff", "--cached", "--check", cwd=checkout)
    run("git", "diff", "--cached", "--stat", cwd=checkout)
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


def publish(version, code, dry_run, reuse):
    tag = f"v{version}"
    stage = ROOT / "build/github-publish" / tag
    stage.mkdir(parents=True, exist_ok=True)
    print(f"Shadow Gates {version}+{code} -> {REPO}", flush=True)
    draft = None
    if not dry_run:
        latest = api("releases/latest")
        latest_index = fetch_public(f"{RELEASES}/download/{latest['tag_name']}/update.json")
        if code <= json.loads(latest_index)["versionCode"]:
            raise ValueError(f"{latest['tag_name']} is already published. Increase version and build in pubspec.yaml.")
        draft = find_release(tag)
        if draft and not draft["draft"]:
            raise ValueError(f"The release {tag} already exists. Choose a new version in pubspec.yaml.")

    run("node", "--test", "test/studio_publish_test.cjs")
    run("dart", "tool/generate_capabilities.dart", "--check")
    run("dart", "test/delivery_validation_check.dart")
    with TemporaryDirectory(prefix="builder-", dir=stage, ignore_cleanup_errors=True) as directory:
        checkout = Path(directory) / "delivery"
        source = ROOT / ".publish/Shadow-Gates" if dry_run else ORIGIN
        run("git", "clone", "--quiet", "--depth", "1", "--branch", "main", source, checkout)
        changed = stage_builder(checkout)
        if dry_run:
            print("Dry run passed. Builder files validated locally. No APK build or GitHub writes.")
            return

        apk, index, data = stage_apk(stage, version, code, reuse)
        expected = {
            APK_NAME: (apk, data["sha256"]),
            "update.json": (index, hashlib.sha256(index.read_bytes()).hexdigest()),
        }
        if draft:
            check_assets(draft, expected)
        target = run("git", "rev-parse", "HEAD", cwd=checkout, capture=True)
        if run("git", "ls-remote", "--tags", "origin", f"refs/tags/{tag}", cwd=checkout, capture=True):
            raise ValueError(f"Git tag {tag} already exists. Choose a new version in pubspec.yaml.")
        if not draft:
            gh("release", "create", tag, "--target", target, "--draft",
               "--title", f"Shadow Gates {tag} (build {code})",
               "--notes", f"Android debug build {code} and Game Builder update.")
        draft = find_release(tag)
        if not draft or not draft["draft"]:
            raise ValueError("Expected a draft release. Review GitHub before retrying.")
        missing = check_assets(draft, expected)
        if missing:
            gh("release", "upload", tag, *(expected[name][0] for name in sorted(missing)))
        draft = find_release(tag)
        if not draft or not draft["draft"] or check_assets(draft, expected):
            raise ValueError("The draft did not contain both verified files.")
        if api("releases/latest")["tag_name"] != latest["tag_name"]:
            raise ValueError("The latest release changed during upload. Review the draft before making it latest.")
        if changed:
            run("git", "commit", "-m", f"Publish Game Builder for {tag}", cwd=checkout)
            run("git", "-c", "credential.helper=", "-c",
                "credential.helper=!gh auth git-credential", "push", "origin", "HEAD:main",
                cwd=checkout)
            target = run("git", "rev-parse", "HEAD", cwd=checkout, capture=True)
        gh("release", "edit", tag, "--target", target, "--draft=false", "--latest")

    published = api("releases/latest")
    if published["tag_name"] != tag or check_assets(published, expected):
        raise ValueError("GitHub did not report the expected latest release. Check the Releases page.")
    if fetch_public(f"{RELEASES}/latest/download/update.json") != index.read_bytes():
        raise ValueError("GitHub published the release, but the public update index has not refreshed yet.")
    if fetch_public(data["url"], byte_range="bytes=0-3") != b"PK\x03\x04":
        raise ValueError("The public APK download did not return the expected ZIP header.")
    print(f"Published and verified {RELEASES}/tag/{tag}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="validate Builder staging offline")
    parser.add_argument("--reuse-apk", action="store_true", help="retry with the APK staged for this version")
    args = parser.parse_args()
    try:
        publish(*read_version(), args.dry_run, args.reuse_apk)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        if isinstance(error, subprocess.CalledProcessError) and error.stderr:
            print(error.stderr.strip(), file=sys.stderr)
        print(f"Publish stopped: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
