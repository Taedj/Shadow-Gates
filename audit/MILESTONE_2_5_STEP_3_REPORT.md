# M2.5 Step 3 — Overworld simulation

**2026-12-26** · Android · `Implemented` · `Source-Verified` · `Unit-Tested` · `Build-Verified` (debug APK)

## Simulation behavior

`lib/core/systems/simulation.dart` initializes the existing `RegionManager` at the city start. The hub branch of `tick` consumes normalized movement commands at the hunter's derived speed. Pause suspends movement. The hub branch returns before dungeon combat, hazards, and auto-battle updates.

The simulation checks the horizontal step and then the vertical step against the two resident regions. A blocked component stops at the region boundary while the other component can slide along it. Velocity reflects the resulting displacement. The city owns the shared edge. The wilderness extends beyond that edge to either side.

Successful Gate and Tower entries from the hub capture the overworld position and retain the active region in memory. Each instance starts at the origin. Retries and subsequent floors preserve the original return point. Returning restores that point, resolves its region and clears input and velocity. Resetting progress clears the return point and starts at the city origin.

## Verification

| Check | Evidence |
| :--- | :--- |
| `flutter analyze --no-pub` | `Source-Verified` · zero issues |
| `dart analyze server/coop_server.dart` via the bundled Dart SDK | `Source-Verified` · zero issues |
| `flutter test --no-pub --reporter expanded` | `Unit-Tested` · 209/209 passed, including 13 new cases in `test/milestone2_5_step3_test.dart` |
| `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` | `Build-Verified` · BUILD SUCCESSFUL in 36 seconds using the R-18 workaround |
| Physical Android run | `Pending` · hub joystick integration is scheduled for Step 6 |

Tests cover normalized input, pause, release, non-finite input, crossing the shared edge in both directions, sliding along both city edges, both void corners and outer bounds. Instance cases cover Gate retry, refused entry, Tower victory and floor advancement, return and progress reset. Walking to the wilderness preserved the exact exported JSON and save counter. A fresh simulation loaded that profile at the city origin.

**APK** · `build/app/outputs/apk/debug/app-debug.apk` · 190,892,345 bytes

**SHA-256** · `7BDE8D7D036071599D7F9096F728564939AFBE446EDD801CBEDB7E114631EB84`

The packaged debug kernel contains `_updateOverworldPlayer`. Gradle reported existing Kotlin plugin and deprecation warnings. R-18 remains open. Camera integration, world rendering, and mobile hub controls are pending. Step 4 requires explicit approval.
