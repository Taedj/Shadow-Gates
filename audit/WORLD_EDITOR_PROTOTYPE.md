# World Editor prototype

2026-12-26 · [Local editor](../tool/world_editor/index.html) · [Exchange contract](../gdd/WORLD_MAP_CONTRACT.md#editor-exchange-v1)

| Evidence | Result |
| --- | --- |
| `Browser-Verified` | Local Chrome at 1280×720. Dragged the north door to (6, −28), exercised undo and redo, blocked an invalid door, moved the wilderness arrival to (8, 53), resized the map to 180×120, exported JSON and reopened it in the Arabic interface. |
| `Unit-Tested` | 288/288 Flutter tests passed. Browser export fixture covers linked paths, props, travel, bounds, rejection, rollback and save integrity. Mock picker tests exercise Settings in AR and EN at 844×390 and 1280×720. |
| `Source-Verified` | Flutter and server analyzers reported zero issues. |
| `Build-Verified` | Android debug APK at `build/app/outputs/apk/debug/app-debug.apk` via Gradle `:app:assembleDebug -Pkotlin.incremental=false` (R-18). |
| `Pending` | Physical Android document selection, visual checks, travel and restore. |

The standalone browser tool uses a schematic 2.5D placement view. Synchronization uses manual JSON transfer. Debug previews last for the current game process. Editing supports resizing the two existing maps and moving their existing props, doors and spawns.
