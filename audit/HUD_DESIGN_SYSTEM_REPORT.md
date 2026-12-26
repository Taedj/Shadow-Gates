# HUD Mobile Design System — Implementation & Verification Report

**Date:** 2026-12-26
**Scope:** Android landscape mobile only (phone and tablet). Windows/Web/desktop untouched (inactive future targets).
**Specification:** "SHADOW GATES — MASTER MOBILE HUD & VIEWPORT DESIGN SPECIFICATION" — all phases implemented.

---

## 1. Summary

The mobile HUD was redesigned around a single centralized responsive layout model, with every control bound to real `GameSimulation` state and localized in Arabic (RTL, default) and English (LTR). No simulation rules, save schemas, or control contracts were changed except the intentional removal of the old hub bottom navigation dock (replaced by the radial action cluster per spec); all 225 pre-existing tests still pass alongside 56 new HUD tests (281 total).

| Evidence | Result |
| :--- | :--- |
| **Implemented** | `lib/ui/design_system.dart`, `lib/ui/hud/*` (10 files), rewritten `lib/ui/game_screen.dart`, restyled `lib/ui/sg_joystick.dart`, loc keys in `lib/core/i18n/app_locale.dart`, `initialTab` in `lib/ui/character_panel.dart` |
| **Source-Verified** | `flutter analyze` → 0 issues; server untouched (`dart analyze server/coop_server.dart` not required, no server files changed) |
| **Unit-Tested** | `flutter test` → **281/281 passed**, including 56 new tests in `test/hud_design_system_test.dart` |
| **Build-Verified** | Android debug APK `Build-Verified` via R-18 fallback: `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` |
| **Device-Verified** | **Pending** — no Android device/emulator attached (`flutter devices` showed desktop/Chrome only; `adb devices` empty) |
| **Browser-Verified** | Out of scope (Web untouched) |
| **Production-Ready** | **Blocked** — release signing `R-08`, no device run, performance unmeasured |

---

## 2. Artifact

| Item | Value |
| :--- | :--- |
| APK path | `build/app/outputs/flutter-apk/app-debug.apk` (identical copy at `build/app/outputs/apk/debug/app-debug.apk`) |
| Size | 190,892,345 bytes |
| Built | 2026-12-26 19:31:43 |
| SHA-256 | `3368F15A24B024A7F3B794B07229F8B348D207EE5377D6FC60380A180B118BF9` |
| Build command | `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` |
| Default build | `flutter build apk --debug` failed on known Kotlin 2.4.0 incremental cache issue (`R-18`) |

---

## 3. Implemented Architecture

### 3.1 Centralized responsive geometry
- `lib/ui/hud/hud_layout_spec.dart` — reference 1536×698, normalized anchor ratios, diameter clamps, `minTouchTarget = 48`, radial ring angles (inner `[180°, 225°, 270°]`, outer `[180°, 210°, 240°, 270°]`), portrait classes, asset identifiers.
- `lib/ui/hud/hud_layout_metrics.dart` — resolves diameters primarily from viewport **height** (clamped), hit sizes (≥48dp separate from visual sizes), radial radii via circular formulas (`inner = max(pR + sR + gap, (sHit + gap) / (2·sin 22.5°))`, `outer = max(inner + sHit + gap, (sHit + gap) / (2·sin 15°))`), responsive spacing/typography units.
- `lib/ui/hud/hud_layout.dart` — `HudLayout.resolve(size:, safePadding:)` outputs rects for portrait, status panel, 3 shortcuts, region pill, minimap, settings, menu, currency strip, quest pill (+ separate ≥48dp touch rect), joystick, primary action, 7 radial slots, currency/quick-menu popup, plus overlay rects (`bossBarRect`, `saveStatusRect`, `statusBannerRect`, `comboRect`, `hubStoryRect`, `menuPopupRect`). Includes circular hit areas (`isCircle`, `center`, `radius`) and `overlappingHitAreas()` collision verifier. Uses `MediaQuery.paddingOf` for safe-area insets; positions are never mirrored by text direction.
- Preserved size hierarchy at all tested viewports: minimap (`~0.301H`) > joystick (`~0.238H`) > primary action (`~0.166H`) > secondary buttons (`~0.092H`), clamped to ≥48dp hit targets on small screens.

### 3.2 Widgets and real-state bindings
- `lib/ui/hud/hud_widgets.dart` — `HudCircularHitBox`/`RenderHudCircularHitBox` (true circular hit testing with disjoint radial hitboxes), `HudStatBar`, `HudGlassPanel`, `HudCircleButton` (pressed scale 0.92, disabled opacity + non-interactive, selected ring + Semantics, cooldown arc + numeric text + non-interactive, notification dot, optional tooltip, injected child for potions).
- `lib/ui/hud/hud_status_cluster.dart` — `HudPortrait` (class portrait via `SgHudAssets`), `HudStatusPanel` (level, rank, CP, HP/MP/XP bars from live sim), 3 horizontal shortcuts below: language toggle (`EN`/`ع`), Debug overlay, Pause (enabled only in active non-paused dungeon).
- `lib/ui/hud/hud_region.dart` — top-center region pill: hub region name; dungeon encounter floor/wave summary.
- `lib/ui/hud/hud_top_right.dart` — circular functional minimap (`HudMinimap`/`HudMinimapPainter`, bound to overworld/dungeon sim), settings gear, three-dot menu; currency strip directly below minimap (silver/gold/crystals/gate keys).
- `lib/ui/hud/hud_minimap.dart` — live minimap canvas for hub and dungeon.
- `lib/ui/hud/hud_quest_pill.dart` — compact bottom-center quest pill bound to the first unclaimed `QuestDef.catalog` objective, then daily-trial state, then all-done; claimable accent/dot; taps open `QuestPanel`.
- `lib/ui/hud/hud_radial.dart` — bottom-right asymmetric radial cluster (1 primary + 7 secondary):
  - Hub: primary `ENTER GATE` → `GateSelectPanel`; secondaries Sword→gates, Skills→Character tab 0, Quest Book→quests, Forge→forge, Hero→character, Shadows→Character tab 2, Shop→shop.
  - Dungeon: primary `Slash` (mana + cooldown binding); secondaries Dash, Storm, Domain, Arise (disabled unless `sim.canAriseNearby`), Auto (selected toggle → `sim.autoBattleEnabled`, save bump, neutral move when off), HP Potion / MP Potion (disabled at zero count, consume on use).
- `lib/ui/hud/hud_menu.dart` — `HudQuickMenu` (5 real routes: gates, character, forge, quests, shop + outside-tap barrier).
- `lib/ui/hud/hud_nameplate.dart` — world-space player nameplate (`LV.X Rank` + thin HP bar) projected outside the cached world layer via `IsoProjection` (`center = (w·0.5, h·0.54)`, `ySquash = 0.66`, head height 1.6), wrapped in `IgnorePointer`.
- `lib/ui/hud/hud_assets.dart` — `SgHudAssets` centralized asset registry with descriptors (kind/fallback) for all spec asset IDs, 4 procedural portrait classes, and `registerOverride`/`removeOverride`/`hasOverride`/`clearOverrides`/`resolve` for future AI Visual Factory swaps.
- `lib/ui/sg_joystick.dart` — restyled night-glass circular joystick; pointer ownership lifecycle, `normalizeJoystick`, dead zone, neutral output on release/cancel, ignoring non-owner pointers all preserved.
- `lib/ui/design_system.dart` — dark fantasy palette tokens integrated with `SgTokens`, `minTouchHud = 48`.
- `lib/ui/game_screen.dart` — full-screen world canvas behind HUD, `RepaintBoundary` world caching, all legacy overlays preserved (results, pause, story dialog, modals, debug overlay, save/recovery, boss bar, status banner, combo, hub story). Controller throttles HUD rebuilds (~15Hz); frequently updating painters repaint independently.
- `lib/core/i18n/app_locale.dart` — new AR/EN keys for HUD labels, shortcuts, quest states, region/map labels.
- `lib/ui/character_panel.dart` — optional `initialTab` (backward compatible).

### 3.3 Test coverage (`test/hud_design_system_test.dart`)
- **Geometry:** all 7 required viewports (640×360, 720×360, 800×360, 844×390, 915×412, 960×432, 1280×720) × 3 safe-area padding sets (zero, asymmetric inset, notch inset) → no overlapping hitboxes, hierarchy, 48dp minimum, square/circular controls, radial angle/radius mapping, anchors, shortcuts row, currency strip, quest pill bounds, all rects inside viewport and safe area; H-scaling vs W-independence; safe-area shift without size change.
- **Controls:** circular corner-miss/center-hit, pressed/disabled/selected/cooldown/notification states, `SgHudAssets` registry + override lifecycle.
- **Screens:** 7 viewports × AR/EN `GameScreen` render, all HUD keys, localized labels, RTL/LTR direction, corner anchors, shortcut row, currency/minimap placement, zero exceptions; dungeon HUD/quick-menu/pause overlays at 640×360 and 1280×720 × AR/EN; AR↔EN switch preserves control rects.
- **Bindings:** HP/MP/XP ratios, level/rank/CP, currency, notification dot, minimap painter identity; quest pill active→claimable→daily→all-done and panel opening.
- **Actions:** all hub primary/radial/settings routes + pause disabled in hub; three-dot menu routes; debug toggle; dungeon content swap, contextual `ARISE`, slash cooldown/interactivity, auto toggle persistence, potions count/disable, cooldown display.
- **Input:** `normalizeJoystick`, hub joystick movement, pointer cancellation neutralizes input, simultaneous joystick + action pointer, third non-owner pointer ignored, pause neutralizes held touch and resume restores, camera follows player while every HUD rect stays fixed and nameplate projects from camera snapshot (`IgnorePointer`).
- **Regressions:** full pre-existing suite (225 tests) passes unchanged.

---

## 4. Verification Commands Run

```powershell
flutter analyze                         # No issues found!
flutter test                            # 00:28 +281: All tests passed!
.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"
Get-FileHash build\app\outputs\flutter-apk\app-debug.apk -Algorithm SHA256
```

`flutter build apk --debug` failed with the known `R-18` Kotlin incremental-cache path error; the documented Gradle fallback produced the APK above.

---

## 5. Pending / Out of Scope

- **Pending:** Real Android device/emulator visual + touch verification (no device attached); on-device RTL shaping review; frame-time/performance measurement (no perf profiling performed; no performance claim is made).
- **Pending / `R-08` `Blocked`:** Release signing, adaptive icon, release APK/AAB verification.
- **Out of scope:** Desktop (`windows/`) and Web (`web/`) builds; Cloud multiplayer remains `Blocked`.
