# M2.5 — World rendering and region loading

2026-12-26 · Android · 7/7 steps complete

The camera follows the hunter through the city and northern wilderness. The renderer culls and sorts 13 props. Touch movement, AR/EN region names and in-session Gate/Tower returns are implemented. Walking preserves the v1 save data.

## Step 7 verification

| Check | Evidence |
| --- | --- |
| `flutter analyze --no-pub` | `Source-Verified` · 0 issues |
| `dart analyze server/coop_server.dart` | `Source-Verified` · 0 issues |
| `flutter test --no-pub --reporter expanded` | `Unit-Tested` · 225/225 passed |
| `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` | `Build-Verified` · 22 s via R-18 |

APK · `build/app/outputs/apk/debug/app-debug.apk` · 190,892,345 bytes.

Gradle reported deprecated features ahead of Gradle 10. The build used the documented Kotlin workaround directly. Default build reliability remains `Pending` (R-18).

## Android device checks — `Pending`

- Walk north from the city and back. Check camera movement, region labels in AR/EN and rendering at the boundary.
- Open a modal while moving, then resume. Check that movement stops on release and pause.
- Return from a Gate and the Tower and check the original overworld position.
- Measure frame performance on Android (R-13).

Production release is `Blocked` (R-08). M2.6 is `Planned` pending approval.
