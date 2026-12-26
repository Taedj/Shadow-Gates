# M2.5 Step 6 — Android touch and region HUD

**2026-12-26** · `Implemented` · `Source-Verified` · `Unit-Tested`

`lib/ui/game_screen.dart` enables the existing joystick in the hub and dungeon and clears held touch input when menus open, play pauses or the scene changes. The hub HUD uses the active region's existing AR/EN name. The HUD and joystick respect safe-area insets. `lib/ui/sg_joystick.dart` ignores pointer events delivered after the joystick is removed.

- Flutter analysis found zero issues.
- The Step 6, joystick and Android layout suites passed 32/32 cases. Six new cases cover Arabic and English at 844×390 and 1280×720, movement across the seam, release, modal interruption and dungeon pause.
- Android verification is `Pending`. The full suite and debug APK are scheduled for Step 7. R-09 dungeon Auto-Battle behavior remains a separate risk.
