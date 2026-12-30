"""Exercise the Windows publisher with real local Git and simulated Android and GitHub."""

import hashlib
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool"))
import publish_github as publisher


class PublisherTest(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / "game project"
        self.remote = Path(folder.name) / "github.git"
        self.editor = Path(folder.name) / "online"
        self.root.mkdir()
        stage = self.root / "build/github-publish"
        stage.mkdir(parents=True)
        self.latest = "v1.0.13"
        self.draft = None
        self.builds = 0
        self.files = {}
        self.git("init", "--bare", "-b", "main", self.remote)
        self.git("init", "-b", "main")
        self.git("remote", "add", "origin", self.remote.as_posix())
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.com")
        self.write(".gitignore", "/build/\n")
        self.write("pubspec.yaml", "version: 1.0.13+14\n")
        self.write("lib/core/i18n/app_locale.dart",
                   "'alpha_badge': 'v1.0.4 Android',\n'alpha_badge': 'نسخة 1.0.4',\n")
        self.write("content/maps/world.json", "74")
        self.write("channels/dev.json", "1")
        self.write("validation/pubspec.yaml", "name: shadow_gates")
        self.write(".github/workflows/validate.yml", "workflow")
        for name in publisher.BUILDER_FILES:
            text = '{"schemaVersion":1}' if name.endswith(".json") else name
            self.write("tool/world_editor/" + name, text)
        for name in ("city_main_bg.png", "dungeon_gate.png"):
            self.write("assets/images/" + name, "image")
        self.git("add", ".")
        self.git("commit", "-m", "base")
        self.git("push", "-u", "origin", "main")
        self.git("clone", self.remote, self.editor)
        self.write("lib/new.dart", "game")
        self.write(".kilo/private.md", "private")
        self.write("android/key.properties", "private")
        self.write("tool/world_editor/studio.js", "new controls")
        real_run = publisher.run

        def local_commands(*args, **kwargs):
            if args[0] == "git":
                return real_run(*args, **kwargs)
            if args[0] == "dart" and "--list-files" in args:
                self.assertIn("--check", args)
                return "validation/lib/core/models/quest.dart"
            if args[:2] == ("dart", "tool/sync_delivery_validator.dart") and "--check" not in args:
                target = Path(args[2]) / "validation/lib/core/models/quest.dart"
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text("verified dependency", encoding="utf-8")
            if args[0] not in {"gh", "dart", "flutter", "node"}:
                self.fail(f"Unexpected command {args[0]}")

        mocks = patch.multiple(
            publisher, ROOT=self.root, ORIGIN=self.remote.as_posix(),
            STAGING=stage, STATE=stage / "release-state.json", run=local_commands,
            gh=self.release, api=self.api, fetch_public=self.fetch, stage_apk=self.apk,
        )
        mocks.start()
        self.addCleanup(mocks.stop)

    def git(self, *args, cwd=None):
        return subprocess.check_output(["git", *args], cwd=cwd or self.root, text=True).strip()

    def write(self, path, text):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def api(self, path, *flags):
        if path == "releases/latest":
            return self.draft if self.draft and not self.draft["draft"] else {"tag_name": self.latest}
        return [[self.draft]] if self.draft else [[]]

    def apk(self, stage, version, code, reuse):
        apk = stage / publisher.APK_NAME
        index = stage / "update.json"
        if not reuse:
            self.builds += 1
            apk.write_bytes(b"PK\x03\x04")
            index.write_text(json.dumps({
                "sha256": hashlib.sha256(apk.read_bytes()).hexdigest(),
                "versionCode": code, "versionName": version,
            }))
        return apk, index, json.loads(index.read_bytes())

    def release(self, command, action, tag, *args):
        self.assertEqual(command, "release")
        if action == "create":
            self.draft = {"tag_name": tag, "draft": True, "assets": []}
        elif action == "upload":
            for file in args:
                data = file.read_bytes()
                self.files[file.name] = data
                self.draft["assets"].append({
                    "name": file.name, "size": len(data), "state": "uploaded",
                    "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
                })
            # A designer publishes a new map while the APK is uploading.
            (self.editor / "content/maps/world.json").write_text("75")
            self.git("-c", "user.name=Editor", "-c", "user.email=editor@example.com",
                     "commit", "-am", "new map", cwd=self.editor)
            self.git("push", "origin", "main", cwd=self.editor)
            raise OSError("lost upload response")
        elif action == "edit":
            self.assertEqual(args[1], self.git("rev-parse", "main", cwd=self.remote))
            self.draft["draft"] = False
            self.latest = tag
        else:
            self.fail(action)

    def fetch(self, url, **kwargs):
        if url.startswith(publisher.PAGES):
            name = url.removeprefix(publisher.PAGES).split("?")[0]
            return self.git("show", "main:docs/" + name, cwd=self.remote).encode()
        if "v1.0.13/" in url:
            return b'{"versionCode":14,"versionName":"1.0.13"}'
        return self.files[url.split("/")[-1]]

    def test_one_click_retry_preserves_online_content_and_only_pushes_main(self):
        self.write("validation/lib/core/models/quest.dart", "verified dependency")
        self.write("validation/lib/private.dart", "unrelated")
        with self.assertRaisesRegex(OSError, "lost upload"):
            publisher.publish(False, False)
        publisher.publish(False, False)
        publisher.publish(False, False)
        self.assertEqual(self.builds, 1)
        self.assertEqual(self.latest, "v1.0.14")
        self.assertEqual(publisher.read_version(), ("1.0.14", 15))
        self.assertEqual(self.git("branch", "--format=%(refname:short)", cwd=self.remote), "main")
        self.assertEqual(self.git("show", "main:content/maps/world.json", cwd=self.remote), "75")
        self.assertEqual(self.git("show", "main:channels/dev.json", cwd=self.remote), "1")
        self.assertEqual(self.git("show", "main:docs/studio.js", cwd=self.remote), "new controls")
        self.assertEqual(self.git("show", "main:lib/new.dart", cwd=self.remote), "game")
        self.assertEqual(self.git("show", "main:validation/lib/core/models/quest.dart", cwd=self.remote),
                         "verified dependency")
        self.assertEqual(self.git("ls-files", "validation/lib/private.dart"), "")
        self.assertEqual(self.git("ls-files", ".kilo", "android/key.properties"), "")

    def test_live_content_edit_stops_before_build(self):
        self.write("content/maps/world.json", "local draft")
        with self.assertRaisesRegex(ValueError, "delivery files"):
            publisher.publish(False, False)
        self.assertEqual(self.builds, 0)
        self.assertEqual(self.git("show", "main:content/maps/world.json", cwd=self.remote), "74")

    def test_manual_higher_version_is_kept(self):
        index = {"versionCode": 14, "versionName": "1.0.13"}
        self.assertEqual(publisher.release_version(("2.0.0", 21), index), ("2.0.0", 21))
