# GitHub delivery · 2026-12-27

## Android build 19 and hosted Builder

**1 January 2027 · Build-Verified** · The user-run publisher recorded `verified: true` for [v1.0.18](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.18). The standard APK `com.shadowgates.shadow_gates` is `1.0.18+19`, 158,057,348 bytes. The staged and regular APKs match SHA-256 `e863de0a1f584b73eb0bf160fe234860ec83cb726882b72b27750c3a981a34d8`. The publisher checked the release assets, update index, APK header and hosted Builder source files.

The release includes source `2e7fbe0` and Pages `26bebb7`. Local and tracking refs matched. The delivery diff from `fab50c0` under `content/`, `channels/` and `bundles/` was empty. Both Actions passed. The P6 salvage and inventory changes came after this release. [Content validation](https://github.com/Taedj/Shadow-Gates/actions/runs/53119911934) · [Pages deployment](https://github.com/Taedj/Shadow-Gates/actions/runs/53119910293)

## Android build 18 and hosted Builder

**31 December 2026 · Source-Verified** · The public release comes from `939eeb9`. The Pages update at `fab50c0` matched local `main`. All 11 served Builder files matched the publisher's normalized source and image bytes at that commit. Both Actions runs passed. [Content validation](https://github.com/Taedj/Shadow-Gates/actions/runs/53043081867) · [Pages deployment](https://github.com/Taedj/Shadow-Gates/actions/runs/53043080168)

**Build-Verified** · [v1.0.17](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.17) is Android debug `1.0.17+18`, package `com.shadowgates.shadow_gates`. The local standard APK matched the release asset's 158,055,692 bytes and SHA-256 `e061ae0b6475a69dbfb35ce368cc347caa86171161b392ba08b27d3abbb3ddee`. Its v2 signer matched the publisher. The live update index agreed with the release and a range request returned the APK's ZIP header. Active revisions on a phone are `Pending`.

The published game reads the standard feeds. The [P6 campaign build](BUILDER_PIPELINE_REVIEW.md#offline-campaign-acceptance) uses its own package ID, output and content. The standard publisher accepts only the standard app ID.

## Single branch publisher

**30 December 2026 · `Unit-Tested`** · The offline publisher staged 12 Builder files, validated world 92 and manifest 67, and checked 46 cases with both validator copies. Three simulations exercised retries, including new untracked validator dependencies after the interrupted source commit `36ba23f`. New generated files enter the source commit only after allowlist and content verification. The isolated promotion fixture passed source pinning, stale job rejection and retry.

**Published baseline** · `Source-Verified` · GitHub main `75d56c3` passed [content validation](https://github.com/Taedj/Shadow-Gates/actions/runs/52591297682) and [Pages deployment](https://github.com/Taedj/Shadow-Gates/actions/runs/52591296288). The staged v1.0.14 APK matches GitHub's 157,830,884 bytes and SHA-256 `510d85c5a848e43e200185ebcbb15a8288f9e74f344d3d5882c3356917c5d29b`.

**Local candidate** · `Build-Verified` · Debug `1.0.15+16` · `com.shadowgates.shadow_gates` · 175,303,986 bytes · SHA-256 `F229C6873B0D95DF40BF87D0C9332D21E770D6AC29D8E73BFFAC507EB3AAF0B8`. Android Build Tools 36.0.0 verified v2 signing. The debug certificate SHA-256 for both artifacts is `faec9846a84d6e0d4d567d5efc67c6611ffffd2e01fefb8ea794f0b59ad1419c`. Hosted build 16, its Actions run, and Android upgrade checks are `Pending`. The user runs [publish_github.bat](../publish_github.bat) to release.

**29 December 2026 · `Implemented` and `Unit-Tested`.** Local `main` tracks `origin/main`. Merge `34470e0` joins source `12ba4ae` and delivery `cd98cb4`. Git confirmed identical `content/`, `channels/` and `bundles/` trees. Local commit `1cbab0c` contains the generated Builder and validator update. The former source branch `3.1` was deleted locally and remotely after its history was merged into `main`.

The [batch](../publish_github.bat) runs the [publisher](../tool/publish_github.py) on user request. Source and Pages changes go to `main` with a fast-forward push. The release tag targets that commit. Version, build code, title labels and the Android properties update together. The publisher records the source fingerprint and APK digest under `build/github-publish/` to resume interrupted uploads and verification.

The batch dry run validated 11 package files, world 74 and manifest 53. The three [publisher tests](../test/publish_github_test.py) used disposable repositories and simulated GitHub and Android calls. They covered a concurrent map publication, lost upload response, repeat launch, protected local content edits and manually chosen versions. The unified checkout passed 430 Flutter tests, Flutter analysis, 43 Builder cases and 23 delivery parity cases. The user-run batch published build 15. Android installation is `Pending`. Recover a failed upload by rerunning the same batch. Revert a published code change with a new commit and higher build number.

## GitHub Builder and APK v1.0.14 · 2026-12-29

`Source-Verified` · The user-run batch published the hosted asset library from `6256794` and [Android debug v1.0.14](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.14), build 15. The live world remained at revision 74 and the manifest at revision 53. Android device acceptance is `Pending`.

## GitHub Builder and APK v1.0.13 · 2026-12-29

- `Source-Verified` · GitHub main advanced from `e1680d7` to `e1f92924104effbf97b7ce1e76ca91b89de4012b`. The publish commit changed seven Builder and validator files. The `content/` and `channels/` tree IDs match the pre-release commit exactly.
- `Source-Verified` · [Content validation](https://github.com/Taedj/Shadow-Gates/actions/runs/52519782072) and [Pages deployment](https://github.com/Taedj/Shadow-Gates/actions/runs/52519779617) passed. Six served Builder files matched their source bytes, including editor.js v17 and engine_studio.js v8.
- `Build-Verified` · [v1.0.13](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.13) was the Android debug release at this checkpoint. Build 14, 157,831,088 bytes, SHA-256 `7d8c411594a986e6bb8b6974fbbb1ea47fce5cd379cc3dac7fff7190ad0cab7c`. GitHub asset sizes and digests, public updater index and APK download header passed.
- Windows checkout required `core.longpaths=true` for the existing bundle's asset paths. The publisher retried against the current GitHub branch and reused the draft after it appeared in the release list. Android device verification remains `Pending`.

## Local Android development build 12 · 2026-12-29

- `Build-Verified` · Local debug `1.0.11+12` from `3.1` at `12ba4ae` plus workspace edits. The build process supplied the base64 encoding of `SG_DEV_BUNDLES=true` as Gradle property `dart-defines` to `build_apk.bat --no-pause`. This test APK uses the opt-in development channel. The standard publisher builds with the default feed configuration.
- `build/app/outputs/flutter-apk/app-debug.apk` was 157,822,232 bytes. SHA-256 `5fba0a2e7592c18fc0b39edba442016e2f6a1351c5f8d2e1689a29a44faa3d25`. The standard build below later replaced this path. The development artifact was not installed.
- Flutter analysis passed with zero issues and all 425 tests passed. `aapt` confirmed debug package `com.shadowgates.shadow_gates`, version code 12, minimum API 24 and target API 36. The v2 signing certificate matched build 11. All 583 ZIP entries passed CRC checks. Both images and six WAVs matched the source files. The APK contains the compiled `BundleSounds` class and the current Dart kernel, including the cache and WAV reader.
- `Pending` · ADB listed zero connected devices. Installation, gameplay, active content revisions and offline playback require an Android target.

## GitHub release v1.0.11 · 2026-12-29

- `Build-Verified` · Published standard Android debug build `1.0.11+12` with the default five-feed startup to [GitHub Releases](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.11). It is the latest release.
- The APK is 157,822,232 bytes. SHA-256 `ebc11650f7bbd44a37a4cdda584d173b9a04fe608ed58daf47b3f1ca1917a457`. The public `update.json` is 467 bytes with SHA-256 `9c8a947313259dec00e3dc4907e186ca49017c755ed06f1679368921bf18bcd1`. Both GitHub asset digests and sizes match the staged files.
- The APK uses package `com.shadowgates.shadow_gates`, version code 12, minimum API 24 and target API 36. Its v2 signature matches build 11. Flutter analysis reported zero issues and all 425 tests passed. The APK was built without `SG_DEV_BUNDLES=true`.
- `Pending` · No Android device was connected. Installation, save retention, gameplay, audio playback, offline restart and active phone revisions have not been checked.

## Hosted development channel · 2026-12-29

- GitHub main is at `e1680d79302c4c11242b3a4381f398136d49b22a`. It contains reviewed Builder updates, a development channel index and the cache key fix for `studio.js?v=19`.
- Dev revision 1 requires Android build 12. It contains world 68, manifest 51 and eight image files. The channel descriptor references source commit `80e490ec3c4af139ed1a4f3c7f670dd5d8485a86`. All ten published files, 10,072,222 bytes, matched the descriptor's declared sizes and SHA-256 digests through GitHub's raw endpoint. Bundle ID `bb41374078eb2ba07e64f29510276a4f1447756fe0d634d4f633643b76dd8117`.
- GitHub Actions content validation and Pages deployment passed for Builder promotion `3197c444960643446827c18b6ec0ffdd7371ca5d`. A live Pages check confirmed the index requests `studio.js?v=19` and the served script contains the PCM WAV guidance.
- GitHub reports that `main` has no branch protection. The local promotion tool checks reviewed trees and uses a lease, but repository settings do not require those checks for other writers. Android acceptance is `Pending`.

## Local Android debug build 11 · 2026-12-28

- `Build-Verified` · `build_apk.bat --no-pause` produced `build/app/outputs/flutter-apk/app-debug.apk` from game branch `3.1` at `daf5cef` plus local work. Size 157,773,180 bytes. SHA-256 `e86506c21e541502a34fd7100f83e68c6687518a519428feadc7ea258bd6c3ba`.
- The first Gradle assembly reused `1.0.9+10`. Updating `flutter.versionName` and `flutter.versionCode` in the local `android/local.properties` to match `pubspec.yaml` and rebuilding corrected it. Check these values before direct Gradle builds.
- `aapt` confirmed `com.shadowgates.shadow_gates` version `1.0.10+11`, minimum API 24, target API 36, Internet and package installation permissions. `apksigner` verified the v2 signature and the previous local debug certificate SHA-256 `faec9846a84d6e0d4d567d5efc67c6611ffffd2e01fefb8ea794f0b59ad1419c`.
- All 583 ZIP entries passed CRC checks. Both bundled images and all six WAVs matched the workspace. The debug kernel contains the current main, asset sync, world art, overworld renderer and dungeon painter sources. Android device verification is `Pending`.

## GitHub release v1.0.10 · 2026-12-28

- `Source-Verified` · GitHub marked [v1.0.10](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.10) latest at 16:54 UTC. The release targets delivery commit `3255d04`. Both GitHub asset sizes and SHA-256 digests matched the staged files in `build/github-v1.0.10/`.
- The latest and versioned public indexes returned HTTP 200 and matched the 598-byte `update.json` for build 11. SHA-256 `b36c5b391d29c92cbe17f41f3fe591a331e9d29e97116394ec3ebbe3ce13a142`. The public APK returned HTTP 206, the ZIP signature and the expected total length of 157,773,180 bytes.
- `Pending` · On-device update, save retention and active map and asset revisions.

## Scene and Assets delivery · 2026-12-28

- Pushed seven Builder files to `main/docs`. Content stayed at world 60 and manifest 48. The Android renderer changes remain in the local game source. [Commit 3255d04](https://github.com/Taedj/Shadow-Gates/commit/3255d04bc5429e65c217e5a0424f2b731f337115)
- All 32 simulated Builder tests passed. Capability, content and validator drift checks passed locally. The GitHub Actions validation run succeeded. [Content validation run](https://github.com/Taedj/Shadow-Gates/actions/runs/52338246443)
- GitHub Pages deployment succeeded. An HTTP check returned the new Scene asset control and `builder.js?v=12`. Interactive checks and Android device verification remain `Pending`. [Pages deployment run](https://github.com/Taedj/Shadow-Gates/actions/runs/52338242005)

## Game Builder and Android build 5

- `Implemented` · [Game Builder commit 73e19e7](https://github.com/Taedj/Shadow-Gates/commit/73e19e79ab432d70b6135ff3f62ba4158bb7403b) introduced Scene, Collision, Gameplay and Test walk. Map and object solids block walking and dashes. The public map retained the user's schema 2 revision 10, Git blob `4d7c2328d08ceb2ff6ed1aaa29308bd8015900b2`.
- `Browser-Verified` · The live builder loaded both maps, terrain artwork and tools. Isolated Chrome checks exercised drawing circles, boxes, lines, open and filled pen shapes, attached and scaled bodies, deletion, undo/redo, movement preview, rule editing, RTL, simulated GitHub publishing and conflicts and offline JSON round trips.
- `Unit-Tested` · 327/327 Flutter tests passed, including 13 focused map cases. The game parser accepted live revision 10 and isolated schema 3 revision 12. Flutter analysis reported zero issues.
- `Build-Verified` · Android debug `1.0.4+5` built via `build_apk.bat --no-pause`. The APK passed ZIP and Android signature checks. Package `com.shadowgates.shadow_gates`, minimum API 24, update permission and signing identity match build 4.
- `Source-Verified` · [v1.0.4](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.4) is latest. Both GitHub asset sizes and SHA-256 hashes matched the staged files. The latest and versioned indexes matched byte for byte. The APK returned HTTP 206, the ZIP header and the expected total size. All six deployed builder files matched local content.
- `Pending` · In-place update, save retention, first live schema 3 publication and Android refresh, walking, dashing, debug overlay and offline restart on a phone.

| Asset | Bytes | SHA-256 |
| --- | ---: | --- |
| `app-debug.apk` | 157601612 | `9b1cf7d61ec97143c16b8c88f2023ebe0dc49f819b53f7df55ee50373167856c` |
| `update.json` | 830 | `420a9991a7a35de9f0eccee86e4fee0cc9ab1ea66088483f51246a2410905f76` |

Rollback uses a new editor commit, a higher map revision for restored content and a higher version code with the same signer for an APK correction. The old editor accepts map schemas 1 and 2.

## Object editing and Android build 4

- `Implemented` · [Editor commit 1dbdf84](https://github.com/Taedj/Shadow-Gates/commit/1dbdf84b42dc555212a85c111617d0e9e738e021) added object creation, deletion, restoration, styling and unrestricted finite placement. The commit changed only the README and three editor files. The public map retained revision 9, Git blob `7e5829ebbdcf5c52a66a168c0a28c1a511da6344`.
- `Browser-Verified` · GitHub Pages served the new editor. Both maps loaded and the live portal at (-30, -30) showed as hidden. Isolated writes tested manual and automatic publication, object edits, undo/redo, conflict handling and RTL. The game parser accepted a simulated schema 2 export and the live schema 1 map.
- `Unit-Tested` · 324/324 Flutter tests passed. Cases include the legacy portal marker, off-map doors, deleted and styled props, map resizing, spawn clamping and save retention. Flutter analysis reported zero issues.
- `Build-Verified` · `build_apk.bat --no-pause` produced Android debug `1.0.3+4`, package `com.shadowgates.shadow_gates`, minimum API 24 with installer permission. The signature matches build 3. The batch wrapper now escapes parentheses in its status output.
- `Source-Verified` · [v1.0.3](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.3) is latest. Both GitHub asset sizes and SHA-256 digests matched the local files. Both public index URLs returned identical bytes. The APK range request returned HTTP 206, the ZIP header and the expected size.
- `Pending` · In-place update, save retention, the first live schema 2 publication, Android map refresh, portal visibility and offline restart on a phone.

| Asset | Bytes | SHA-256 |
| --- | ---: | --- |
| `app-debug.apk` | 174656788 | `ff864ac0d66151f9ef74927ebd8bd4fa6518da51516e96dfd5a9c659961ef2ed` |
| `update.json` | 849 | `bd749c9cf5948522df5dbf4da2e6fbf69d46b273b55ea9924616157ec25142f4` |

Restore earlier editor files through a new commit. Restore a previous map with a higher revision. A corrected APK needs the same signer and a higher Android version code.

## Initial map delivery and Android build 3

| Evidence | Result |
| --- | --- |
| `Implemented` | Android debug build 3 adds world updates at startup and manual refresh in Settings. The next session uses the latest validated map. A failed download, invalid file or failed cache write preserves the last good world. |
| `Source-Verified` | Flutter and server analyzers found zero issues in the map-sync snapshot. Downloaded [world revision 1](https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/content/maps/world.json), matched it to commit [11e2b03](https://github.com/Taedj/Shadow-Gates/commit/11e2b03652cacf914ac3865de152a3f386575a32) and validated both maps with the game parser. The parser also accepted the file after later workspace changes. |
| `Unit-Tested` | 300/300 Flutter tests passed in the map-sync snapshot. Coverage includes cache fallback, stale and incomplete revisions, failed writes, offline loading, session pinning and localized Settings. |
| `Build-Verified` | The Flutter build hit R-18. Direct Gradle assembly with `-Pkotlin.incremental=false` produced Android debug APK `1.0.2+3`. Android SDK verified its package, version, minimum API 24, installer permission and matching signer with build 2. The generated update index matched that APK's size and digest. |
| `Build-Verified` | The approved replacement APK reports package `com.shadowgates.shadow_gates`, Android debug `1.0.2+3`, minimum API 24 and installer permission. Its signing certificate matches the archived build 2. Both GitHub URLs and the map cache key were present in the APK. |
| `Source-Verified` | Published [v1.0.2](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.2) as latest. GitHub reported matching SHA-256 digests for both assets. The anonymous latest and versioned index URLs returned the exact local bytes. A range request to the APK returned HTTP 206, the ZIP header and the expected total length. |
| `Pending` | In-place installation, save retention and map revision changes on a phone. |

The independent public checkout lives at `.publish/Shadow-Gates/`. Its `main` branch contains the README and `content/maps/world.json`. [Publishing steps](../gdd/GITHUB_CONTENT_DELIVERY_PLAN.md)

The approved replacement APK, regenerated index and notes were staged in `build/github-v1.0.2/`. The published APK is 157,579,348 bytes with SHA-256 `1f8bcd405f52cb85ac291b09ce1c87e4fd0d5d08b0179cd3c4510c35e75ed52d`. The index is 652 bytes with SHA-256 `1b24666b75a02a9b28eed5a42b9f39415aa01fc6b046d91b8a8288e719e167c3`.

## Hosted World Editor

- `Implemented` · [Commit f9813dd](https://github.com/Taedj/Shadow-Gates/commit/f9813dd799d9da942aa223db68dbfddb24255526) added the editor under `main/docs`. GitHub Pages serves that directory. The editor uses the current file SHA for conditional writes and keeps publishing credentials in page memory.
- `Browser-Verified` · The [live editor](https://taedj.github.io/Shadow-Gates/) loaded revision 1 in Chrome. Both map lists and authorization cancellation worked. Isolated tests with simulated GitHub writes covered manual publishing, automatic publishing after a pause, invalid coordinates, revision increments, disconnect, conflicting edits, RTL and offline editor mode.
- `Source-Verified` · The Android game parser accepted both maps in a simulated revision 3 export. The live map stayed at revision 1.
- `Pending` · An authenticated editor commit and receipt of that revision by the Android game on a phone.

The follow-up check found a single public map commit and revision 1 at the Android download URL. The editor now starts the Auto-publish timer on numeric input and applies valid values when that timer expires, even while the field remains focused. Chrome verified the behavior with simulated writes. The published Android build paints the Main City backdrop and hides its procedural props except for the dungeon portal. Map data can change coordinates without repainting that artwork.
