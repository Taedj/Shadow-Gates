# M2.6 — Independent map prototype

2026-12-26 · Android · `Implemented` · `Source-Verified` · `Unit-Tested` · `Build-Verified`

The [map contract](../gdd/WORLD_MAP_CONTRACT.md) drives two compiled map definitions. Travel requires a local interaction within two units of a door. The camera, props, paths and minimap use the active map. Discovery lasts for the session. The hub radial controls use localized icon tooltips. Tap the minimap to open its larger view.

| Check | Result |
| --- | --- |
| Flutter and server analysis | 0 issues |
| Full Flutter suite | 282/282 passed, including AR/EN touch travel and minimap interaction at 844×390 and 1280×720 |
| Android debug APK | Gradle `:app:assembleDebug` with `-Pkotlin.incremental=false` (R-18), 51 seconds |
| Artifact | `build/app/outputs/apk/debug/app-debug.apk` · 190,892,345 bytes |

**Device checks** · `Pending`. Check the north and south entrances while holding the joystick, camera framing at each edge, trail visibility, landmark discovery and Gate/Tower returns. Measure walking times and frame performance before tuning map scale.

Dynamic Gates, editor import and persistent map discovery remain `Planned`.
