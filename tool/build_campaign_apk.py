"""Build the offline Android campaign in a disposable copy of the game."""

import argparse
import base64
import hashlib
import json
from pathlib import Path
import shutil
from tempfile import NamedTemporaryFile, TemporaryDirectory
from zipfile import ZipFile

from prepare_apk_update import find_aapt
from publish_github import PUBLISHED_SIGNER, ROOT, read_version, run


PACKAGE = "com.shadowgates.shadow_gates.campaign"
OUTPUT = ROOT / "build/campaign/shadow-gates-campaign.apk"


def replace_once(path, old, new):
    source = path.read_text(encoding="utf-8")
    if source.count(old) != 1:
        raise ValueError(f"Check the campaign build setting in {path.name}: {old}")
    path.write_text(source.replace(old, new), encoding="utf-8")


def prepare(project, version, code, revision):
    for name in ("lib", "assets", "android/app/src", "android/gradle"):
        shutil.copytree(ROOT / name, project / name)
    for name in (
        "pubspec.yaml", "pubspec.lock", "build_apk.bat", "android/gradlew.bat",
        "android/local.properties", "android/gradle.properties",
        "android/build.gradle.kts", "android/settings.gradle.kts", "android/app/build.gradle.kts",
    ):
        shutil.copy2(ROOT / name, project / name)

    android = project / "android"
    replace_once(android / "app/build.gradle.kts", 'applicationId = "com.shadowgates.shadow_gates"',
                 f'applicationId = "{PACKAGE}"')
    replace_once(android / "app/src/main/AndroidManifest.xml", 'android:label="Shadow Gates"',
                 'android:label="@string/campaign_name"')
    for locale, label in (("values", "Shadow Gates Campaign"), ("values-ar", "حملة بوابات الظل")):
        resource = android / "app/src/main/res" / locale / "campaign.xml"
        resource.parent.mkdir(exist_ok=True)
        resource.write_text(f'<resources><string name="campaign_name">{label}</string></resources>',
                            encoding="utf-8")
    flag = base64.b64encode(b"SG_OFFLINE_CAMPAIGN=true").decode("ascii")
    with (android / "gradle.properties").open("a", encoding="utf-8") as props:
        props.write(f"\ndart-defines={flag}\n")

    campaign = project / "campaign"
    run("dart", "tool/package_dev_bundle.dart", "test/fixtures/solo_campaign", campaign, revision, 18)
    index = json.loads((campaign / "channels/dev.json").read_bytes())
    assets = ["campaign/channels/dev.json"]
    assets.extend(f"campaign/bundles/{index['bundleId']}/{entry['path']}" for entry in index["files"])
    entries = "".join(f"    - {asset}\n" for asset in assets)
    replace_once(project / "pubspec.yaml", "  assets:\n", "  assets:\n" + entries)
    run("flutter", "pub", "get", "--offline", "--enforce-lockfile", cwd=project)
    # Gradle reads version metadata independently of pubspec.yaml.
    properties = android / "local.properties"
    lines = properties.read_text(encoding="utf-8").splitlines()
    sdk = [line for line in lines if line.startswith(("flutter.sdk=", "sdk.dir="))]
    properties.write_text("\n".join([*sdk, "flutter.buildMode=debug", f"flutter.versionName={version}",
                                     f"flutter.versionCode={code}", ""]), encoding="utf-8")
    return assets


def build(revision):
    version, code = read_version()
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    # D8 creates synthetic class names that exceed MAX_PATH during cleanup.
    # Only Python needs extended paths. Gradle and Flutter use ordinary paths.
    with TemporaryDirectory(dir=f"\\\\?\\{OUTPUT.parent}") as staging:
        project = OUTPUT.parent / Path(staging).name
        assets = prepare(project, version, code, code if revision is None else revision)
        run(project / "build_apk.bat", "--no-pause", cwd=project)
        apk = project / "build/app/outputs/flutter-apk/app-debug.apk"
        aapt = Path(find_aapt())
        badging = run(aapt, "dump", "badging", apk, capture=True)
        expected = f"package: name='{PACKAGE}' versionCode='{code}' versionName='{version}'"
        if expected not in badging or "launchable-activity: name='com.shadowgates.shadow_gates.MainActivity'" not in badging:
            raise ValueError("Unexpected campaign package, version or activity.")
        signature = run(aapt.with_name("apksigner.bat"), "verify", "--verbose", "--print-certs", apk, capture=True)
        if "Verified using v2 scheme (APK Signature Scheme v2): true" not in signature or (
            f"certificate sha-256 digest: {PUBLISHED_SIGNER}" not in signature.lower()
        ):
            raise ValueError("Unexpected campaign signature.")
        with ZipFile(apk) as package:
            for asset in assets:
                if package.read("assets/flutter_assets/" + asset) != (project / asset).read_bytes():
                    raise ValueError(f"Campaign payload mismatch: {asset}")
        # Create the final file beside its destination so it inherits normal
        # workspace permissions instead of the private staging directory's ACL.
        with NamedTemporaryFile(dir=OUTPUT.parent, suffix=".part", delete=False) as pending:
            temporary = Path(pending.name)
        try:
            shutil.copyfile(apk, temporary)
            temporary.replace(OUTPUT)
        finally:
            temporary.unlink(missing_ok=True)
    with OUTPUT.open("rb") as stream:
        print(f"{OUTPUT} | {PACKAGE} | {version}+{code} | {hashlib.file_digest(stream, 'sha256').hexdigest()}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--revision", type=int, help="Private bundle revision, defaults to the APK build code")
    build(parser.parse_args().revision)
