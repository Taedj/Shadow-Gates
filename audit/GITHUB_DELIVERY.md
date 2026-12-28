# GitHub delivery · 2026-12-27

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
