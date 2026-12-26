# M2.5 Step 5 — Overworld rendering

**2026-12-26** · Android · `Implemented` · `Source-Verified` · `Unit-Tested`

`OverworldRenderer` draws the city plaza, guild buildings, portal, northern crossing, trail and wilderness props using temporary procedural artwork. Culling accounts for projected height. Props and actors share a queue ordered by ground Y, kind priority and stable ID.

`DungeonPainter` reads the live `GameController` camera snapshot on each paint. Hub rendering excludes dungeon hazards, pillars and combat effects. The Gate and Tower passes retain the existing arena renderer. `GameScreen` disposes the painter's cached Arabic and English extraction labels.

- `flutter analyze --no-pub` found zero issues.
- `flutter test --no-pub --reporter expanded test/milestone2_5_step5_test.dart test/milestone2_5_step4_test.dart test/layout_audit_test.dart` passed 28/28 cases. Three new cases cover tall prop culling, deterministic ordering and canvas smoke checks across both regions, the seam, Gate and Tower.
- Visual checks and Android profiling are `Pending`. R-13 remains partial. Full verification and the debug APK are scheduled for Step 7. Step 6 requires approval.
