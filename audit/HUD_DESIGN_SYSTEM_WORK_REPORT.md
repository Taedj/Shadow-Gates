# Shadow Gates — Mobile HUD Redesign: Complete Work Report

**Date:** 2026-12-27
**Scope:** Android landscape mobile only (phone + tablet). Desktop/Web untouched and out of scope.
**Specification:** "SHADOW GATES — MASTER MOBILE HUD & VIEWPORT DESIGN SPECIFICATION" — all phases implemented end-to-end.

---

## 1. Executive Summary

I completely replaced the legacy mobile HUD with a premium dark-fantasy, touch-first HUD driven by one centralized responsive layout model and bound to live `GameSimulation` state. The redesign covers:

- safe-area-aware responsive geometry for 7 target viewports,
- circular controls with true circular hitboxes (≥48dp) that never overlap,
- top-left portrait/status cluster + 3 shortcuts,
- top-center region/encounter pill,
- top-right circular minimap + settings + three-dot quick menu + currency strip,
- bottom-center contextual quest pill,
- bottom-left restyled `SgJoystick` (same pointer/API contract),
- bottom-right radial action cluster: 1 primary + 7 secondary buttons,
- world-space player nameplate (`LV.X Rank` + HP bar) projected outside the cached world layer,
- dark fantasy `SgTokens` palette,
- centralized `SgHudAssets` registry for future AI-generated art,
- full Arabic RTL / English LTR localization with no control mirroring.

The simulation, save schema, `Camera2D`/`IsoProjection`, and existing feature behavior were preserved. All 225 pre-existing tests still pass, plus 56 new HUD tests (281 total).

| Evidence | Status |
| :--- | :--- |
| `Implemented` | All HUD phases and supporting docs complete |
| `Source-Verified` | `flutter analyze` → 0 issues |
| `Unit-Tested` | `flutter test` → 281/281 passed |
| `Build-Verified` | Android debug APK built via R-18 Gradle fallback |
| `Device-Verified` | **Pending** — no Android device/emulator attached |
| `Browser-Verified` | Out of scope (Web untouched) |
| `Production-Ready` | **Blocked** — release signing R-08 + no device/perf verification |

---

## 2. Final APK Artifact

| Field | Value |
| :--- | :--- |
| Primary path | `build/app/outputs/flutter-apk/app-debug.apk` |
| Mirror path | `build/app/outputs/apk/debug/app-debug.apk` |
| Size | 190,892,345 bytes |
| Built at | 2026-12-26 19:31:43 |
| SHA-256 | `3368F15A24B024A7F3B794B07229F8B348D207EE5377D6FC60380A180B118BF9` |
| Successful command | `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` |
| Standard build result | `flutter build apk --debug` failed on known Kotlin 2.4.0 incremental-cache issue (`R-18`) |

---

## 3. Files Added / Modified

### 3.1 New HUD package — `lib/ui/hud/`

| File | Lines/Size | Purpose |
| :--- | :--- | :--- |
| `hud_layout_spec.dart` | 5.8 KB | Reference geometry (1536×698), anchor ratios, diameter clamps, `minTouchTarget = 48`, radial ring angles (inner `[180°, 225°, 270°]`, outer `[180°, 210°, 240°, 270°]`), portrait classes, asset identifiers |
| `hud_layout_metrics.dart` | 7.6 KB | Height-driven circular diameters, visual vs hit sizes, radial radii formulas, responsive spacing/typography unit, safe-area helpers |
| `hud_layout.dart` | 14.3 KB | `HudLayout.resolve(size:, safePadding:)` computing all HUD/overlay rects, circular and rectangular hit areas, `overlappingHitAreas()` collision verifier |
| `hud_assets.dart` | 12.2 KB | `SgHudAssets` centralized registry: descriptors (kind/fallback) for every spec asset ID, 4 procedural portrait classes, `registerOverride` / `removeOverride` / `hasOverride` / `clearOverrides` / `resolve` |
| `hud_widgets.dart` | 14.5 KB | `HudCircularHitBox` + `RenderHudCircularHitBox` true circular hit testing, `HudStatBar`, `HudGlassPanel`, `HudCircleButton` (pressed/disabled/selected/cooldown/notification states, optional tooltip, child injection for potions) |
| `hud_status_cluster.dart` | 9.6 KB | `HudPortrait` (class portrait via asset registry), `HudStatusPanel` (live level, rank, CP, HP/MP/XP bars), `HudShortcuts` (language `EN`/`ع`, debug, pause with contextual enablement) |
| `hud_region.dart` | 3.2 KB | Top-center `HudRegionPill` — localized hub region name; dungeon floor/wave encounter summary |
| `hud_top_right.dart` | 6.0 KB | `HudMinimapZone`, `HudSettingsButton`, `HudMenuButton`, `HudCurrencyStrip` (silver/gold/crystals/gate keys bound to `sim.economy`) |
| `hud_minimap.dart` | 12.0 KB | `HudMinimap` + `HudMinimapPainter` bound to live overworld/dungeon simulation, repaint on `frameTick` |
| `hud_quest_pill.dart` | 5.4 KB | Bottom-center quest pill bound to first unclaimed `QuestDef.catalog` entry → daily trial → all-done, with claimable accent/dot and tap-to-open Quest panel |
| `hud_radial.dart` | 13.2 KB | Bottom-right radial cluster: `HudRadialCluster`, `_RadialActionData`, `_PotionFace`; hub and dungeon action wiring; live cooldown/selected/disabled/contextual state |
| `hud_menu.dart` | 5.2 KB | `HudQuickMenu`: 5 real routes (gates, character, forge, quests, shop) + outside-tap barrier |
| `hud_nameplate.dart` | 6.0 KB | `HudWorldNameplate` + `HudWorldNameplatePainter`: world-space nameplate projected via `IsoProjection` outside world cache, `IgnorePointer`, repaints on `frameTick` + locale |

### 3.2 Modified UI files

| File | Changes |
| :--- | :--- |
| `lib/ui/game_screen.dart` | Rewritten with fullscreen world canvas behind HUD `Stack`, `RepaintBoundary` world caching, safe-area padding, all new HUD zones, quick menu, pause/results/story/modals/debug overlay integration, controller-driven throttled HUD refresh, legacy overlays preserved |
| `lib/ui/sg_joystick.dart` | Restyled night-glass circular joystick; preserved exclusive pointer ownership, `normalizeJoystick`, dead zone, neutral-on-release/cancel, ignoring non-owner pointers |
| `lib/ui/design_system.dart` | Dark fantasy palette tokens added to `SgTokens`; `minTouchHud = 48` |
| `lib/ui/character_panel.dart` | Added optional `initialTab` via `DefaultTabController` (backward compatible) to deep-link Skills (tab 0) and Shadows (tab 2) |
| `lib/core/i18n/app_locale.dart` | Added AR/EN keys: `sword`, `skills`, `map_guild_hall`, `map_dungeon_portal`, `map_standing_stone`, `map_old_tree`, `map_lookout`, `hud_quest_claimable`, `hud_quest_done`, `hud_quest_daily`, `hud_quest_progress`, `tt_hud_menu` (plus earlier M2.5 keys) |

### 3.3 Tests added

| File | Purpose |
| :--- | :--- |
| `test/hud_design_system_test.dart` | 1,267 lines, 20 test declarations expanding to **56 executed tests** (loops over viewports/locales/paddings) |

### 3.4 Documentation added / updated

| File | Changes |
| :--- | :--- |
| `audit/HUD_DESIGN_SYSTEM_REPORT.md` | New implementation + verification report with artifact hash, architecture, test coverage, evidence labels |
| `gdd/COMPASS.md` | Updated current stage, baseline verification, UI/UX track progress (92%), report link, dated change log entry |
| `gdd/05_QUESTS_ACHIEVEMENTS_AND_UI.md` | Rewrote Hub/Dungeon screen descriptions, added full HUD Design System section, updated Dual Controls table, source files |
| `gdd/00_INDEX.md` | Updated verification header, architecture map (`ui/hud/`, `design_system.dart`, `sg_joystick.dart`, `save_recovery.dart`), audit links |
| `audit/TECHNICAL_RISKS.md` | Updated R-13 (HUD performance posture, profiling pending), R-15 (Mini-Radar replaced by safe-area `HudMinimap`), R-18 (latest APK hash), evidence baseline header |

---

## 4. Detailed Implementation

### 4.1 Responsive layout model

`HudLayout.resolve(size: viewport, safePadding: MediaQuery padding)` is the single source of truth for every HUD position. It computes:

- portrait, overlapping status panel, HP/MP/XP bars,
- 3 horizontal shortcut circles under the top-left cluster,
- top-center region pill,
- circular minimap, settings gear, three-dot menu, currency strip below minimap,
- bottom-center quest pill + separate ≥48dp touch rect,
- bottom-left joystick circle,
- bottom-right primary action + 7 radial slot visuals, hit rects, and circular hit areas,
- overlay zones: boss bar, save status, status banner, combo, hub story, quick-menu popup.

Invariants verified at every viewport and safe-area padding:

- no overlapping interactive hitboxes,
- minimap > joystick > primary > secondary diameter hierarchy,
- all hit targets ≥ 48dp,
- visual and hit shapes circular/ square bounds for circular controls,
- radial slots at exact ring angles/radii via circular spacing formulas,
- anchors in correct corners, unaffected by RTL/LTR,
- all rects within viewport and safe padding.

### 4.2 Controls and states

- `HudCircleButton`: press scale 0.92, disabled opacity + non-interactive, selected ring + semantics, cooldown arc + numeric label + non-interactive, notification dot keyed `hud_notify_<actionId>`, optional tooltip, child injection for potion count faces.
- `HudCircularHitBox`: corner taps outside circle rejected; center taps accepted.

### 4.3 Hub actions

- Primary: `ENTER GATE` → `GateSelectPanel`.
- Secondaries: Sword → gates, Skills → Character tab 0, Quest Book → Quest panel, Forge → Forge panel, Hero → Character panel, Shadows → Character tab 2, Shop → Shop panel.
- Shortcuts: language toggle (`EN`/`ع`), Debug overlay toggle, Pause (disabled in hub).
- Top-right: Settings panel, three-dot quick menu (Gates, Character, Forge, Quests, Shop + barrier).
- Quest pill opens Quest panel.

### 4.4 Dungeon actions

- Primary: `Slash` — consumes mana, starts cooldown, cooldown state blocks re-cast, displays cooldown number/arc.
- Secondaries:
  - Dash / Storm / Domain cast real skills,
  - Arise enabled only when `sim.canAriseNearby`,
  - Auto reflects/toggles `sim.autoBattleEnabled` and bumps save version/frame tick, sends neutral move when toggled off,
  - HP Potion / MP Potion use real consumables, disabled at zero count.
- Pause shortcut enabled only in active non-paused dungeon.
- Region pill shows encounter wave/floor summary instead of hub region name.

### 4.5 World nameplate

`HudWorldNameplate.resolveRect` uses center `(w*0.5, h*0.54)`, `scale = baseScale * zoom`, `IsoProjection.ySquash = 0.66`, head height 1.6. Painted with `HudWorldNameplatePainter` on merged `frameTick` + `AppLocale.current`, wrapped in `IgnorePointer`, outside the cached world canvas.

### 4.6 Asset factory readiness

`SgHudAssets` centralizes every visual identifier (`HudLayoutSpec.asset*`), includes 4 procedural portrait classes, and supports art overrides that swap only the visual while geometry, hitboxes, logic, and animation remain untouched.

### 4.7 Localization

- Arabic default RTL, English LTR via live toggle.
- New HUD strings localized in both languages.
- Layout positions fixed by physical screen corners, not text direction.
- Language switch was verified not to move joystick, primary action, minimap, or settings rects.

---

## 5. Test Coverage — 56 new HUD tests

1. **Geometry matrix** — 7 viewports (640×360, 720×360, 800×360, 844×390, 915×412, 960×432, 1280×720) × 3 safe-area paddings (zero, asymmetric, notch inset) = 21 tests covering hierarchy, ≥48dp, circularity, anchors, shortcuts row, currency strip, quest pill, radial angle/radius, bounds, no hitbox overlaps.
2. **Scaling** — height-driven diameters; quadrant anchors.
3. **Safe-area** — insets shift anchors without changing diameters.
4. **Circular hit test** — corner miss, center hit.
5. **Button states** — pressed scale, disabled, selected, notification, cooldown, semantics, tap guards.
6. **Asset registry** — descriptor coverage, portrait coverage, unknown lookup, override register/resolve/remove.
7. **Screen render matrix** — 7 viewports × 2 locales = 14 tests: all major keys present, localized primary/shop/region/quest text, RTL/LTR direction, quadrant centers, horizontal shortcuts, currency strip/painter bindings, live economy text, no exceptions.
8. **Language toggle** — AR→EN swaps copy while all control rects stay identical.
9. **Dungeon/quick-menu/pause fit** — 640×360 and 1280×720 × 2 locales = 4 tests.
10. **Live status bindings** — HP/MP/XP ratios, level/rank/CP, currency updates, notification dot changes, minimap painter identity.
11. **Quest pill states** — active → claimable → daily → all-done, opens Quest panel.
12. **Hub radial/menu/debug** — every route opens correct panel and closes via existing modal close; pause disabled in hub; quick-menu barrier/route behavior; debug toggle.
13. **Dungeon bindings** — gate entry swaps labels/secondaries, Arise contextual disabled, slash cooldown, auto toggle, potions count/consume/disable, forced cooldown display/interactivity.
14. **Input** — `normalizeJoystick`, joystick movement, pointer cancel reset, simultaneous joystick + action pointer, extra non-owner pointer ignored, pause hides HUD/clears input and resume restores, camera follows player while all HUD rects stay fixed, nameplate projection matches `IsoProjection` and is `IgnorePointer`.

---

## 6. Verification Commands and Results

```powershell
flutter analyze
# → No issues found!

flutter test
# → 00:28 +281: All tests passed!
#   (225 pre-existing + 56 new HUD tests)

flutter build apk --debug
# → failed on R-18 Kotlin incremental cache path issue

.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"
# → BUILD SUCCESSFUL; APK at build/app/outputs/flutter-apk/app-debug.apk

Get-FileHash build\app\outputs\flutter-apk\app-debug.apk -Algorithm SHA256
# → 3368F15A24B024A7F3B794B07229F8B348D207EE5377D6FC60380A180B118BF9
```

Server code was untouched, so server analysis was not required.

---

## 7. Pending / Limitations / Honest Evidence Notes

- **`Device-Verified` — Pending:** `flutter devices` showed only Windows/Chrome/Edge; `adb devices` listed no Android device or emulator. Android on-device visual, touch, and Arabic shaping checks have not been run.
- **Performance — Pending:** architecture uses `RepaintBoundary`, isolated painters, cached tokens, and throttled HUD rebuilds, but no frame-time profiling was performed; no performance claim is made.
- **`Production-Ready` — Blocked:** release signing and release verification remain `R-08`; cloud multiplayer remains out of scope.
- **Existing working-tree changes:** all pre-existing uncommitted files and historical audit reports were preserved; nothing was reset/deleted.
- **R-18 note:** the default Flutter debug build issue persists in this environment; the documented Gradle fallback with `-Pkotlin.incremental=false` produced the verified APK.
