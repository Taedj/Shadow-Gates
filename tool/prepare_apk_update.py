"""Generate update.json beside a signed APK for a GitHub Release."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess


def find_aapt():
    installed = shutil.which("aapt")
    if installed:
        return installed
    sdk = os.getenv("ANDROID_HOME") or os.getenv("ANDROID_SDK_ROOT")
    if not sdk:
        properties = Path("android/local.properties").read_text(encoding="utf-8")
        sdk = re.search(r"^sdk\.dir=(.+)$", properties, re.M)[1].replace("\\\\", "\\")
    tools = Path(sdk) / "build-tools"
    executable = "aapt.exe" if os.name == "nt" else "aapt"
    versions = [path for path in tools.iterdir() if re.fullmatch(r"\d+(\.\d+)*", path.name)
                and (path / executable).is_file()]
    if not versions:
        raise SystemExit("Install Android SDK build-tools or put aapt on PATH.")
    return max(versions, key=lambda p: tuple(map(int, p.name.split(".")))) / executable


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repository", help="GitHub OWNER/REPO")
    parser.add_argument("tag", help="Release tag, e.g. v1.0.1")
    parser.add_argument("--apk", type=Path,
                        default=Path("build/app/outputs/apk/debug/app-debug.apk"))
    parser.add_argument("--en", default="Development update")
    parser.add_argument("--ar", default="تحديث نسخة التطوير")
    args = parser.parse_args()
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", args.repository, re.ASCII):
        parser.error("Expected OWNER/REPO.")
    if not re.fullmatch(r"[\w.-]+", args.tag, re.ASCII) or args.tag in (".", ".."):
        parser.error("Use a simple release tag such as v1.0.1.")
    apk = args.apk
    if not re.fullmatch(r"[\w.-]+\.apk", apk.name, re.ASCII):
        parser.error("Use a simple APK filename without spaces.")
    if not 0 < apk.stat().st_size <= 384 * 1024 * 1024:
        parser.error("APK must be between 1 byte and 384 MiB.")
    if max(len(text.encode("utf-16-le")) for text in (args.en, args.ar)) > 3000:
        parser.error("Release notes are too long.")

    badging = subprocess.check_output([find_aapt(), "dump", "badging", apk], encoding="utf-8")
    package = re.search(r"^package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", badging, re.M)
    sdk = re.search(r"^sdkVersion:'(\d+)'", badging, re.M)
    if not package or not sdk or package[1] != "com.shadowgates.shadow_gates":
        parser.error("Expected a Shadow Gates APK with Android version metadata.")
    with apk.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    releases = f"https://github.com/{args.repository}/releases"
    data = {
        "schemaVersion": 1,
        "channel": "development",
        "packageId": package[1],
        "versionCode": int(package[2]),
        "versionName": package[3],
        "minSdk": int(sdk[1]),
        "url": f"{releases}/download/{args.tag}/{apk.name}",
        "size": apk.stat().st_size,
        "sha256": digest,
        "notes": {"en": args.en, "ar": args.ar},
    }
    index = apk.with_name("update.json")
    index.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Attach {apk} and {index} to the {args.tag} release.")
    print(f"Startup index: {releases}/latest/download/update.json")


if __name__ == "__main__":
    main()
