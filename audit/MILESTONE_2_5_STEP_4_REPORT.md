# M2.5 Step 4 — Controller camera and pause behavior

**2026-12-26** · Android · `Implemented` · `Source-Verified` · `Unit-Tested` · `Build-Verified` (debug APK)

## Implementation

- `lib/engine/game_controller.dart` owns a single `Camera2D` and provides a read-only snapshot. After simulation updates it follows the player with strength 10 and velocity look-ahead of 0.08 seconds. Hub bounds come from the full region envelope. Gate and Tower bounds follow the current arena, including during results. Entry, retry and return snap the camera to the player within those bounds.
- `lib/ui/game_screen.dart` measures the canvas through `LayoutBuilder`. The controller ignores repeated or invalid dimensions. A persistent painter and `RepaintBoundary` isolate the world from HUD rebuilds. Language changes explicitly invalidate the canvas.
- `lib/engine/dungeon_painter.dart` shares the viewport scale calculation with the layout hook and compares simulation and repaint sources when delegates change. Per the [implementation sequence](MILESTONE_2_5_IMPLEMENTATION_PLAN.md), Step 5 will replace the existing inline projection camera with the controller snapshot.
- Routine paused ticks skip camera follow and frame signals. The last shake frame clears the offset. Scene changes and explicit commands can still request repaints. Simulation time, save checks and HUD notifications retain their existing tick paths.

## Verification

| Check | Evidence |
| :--- | :--- |
| `flutter analyze --no-pub` | `Source-Verified` · zero issues |
| `dart analyze server/coop_server.dart` via the bundled SDK | `Source-Verified` · zero issues |
| `flutter test --no-pub --reporter expanded` | `Unit-Tested` · 216/216 passed, including seven cases in `test/milestone2_5_step4_test.dart` |
| `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` | `Build-Verified` · BUILD SUCCESSFUL in 41 seconds using the documented R-18 workaround |
| Android visual checks and performance profiling | `Pending` |

The tests cover smooth region crossing, viewport-aware clamping, oversized viewports, Gate retries, Tower entry, hub return, pause/resume and final shake cleanup. The GameScreen test checks that the world layer retains its picture across eight paused frames and refreshes after a language switch and a resize from 844×390 to 1280×720.

**APK** · `build/app/outputs/apk/debug/app-debug.apk` · 190,892,345 bytes

**SHA-256** · `B43E30B619494D243C5ED3D518FC393251E55636421B6FDCE6E0B7518FF9D62D`

R-13 remains partial. Static text caching belongs to Step 5. Gradle reported existing plugin deprecation warnings. Step 5 requires explicit approval.
