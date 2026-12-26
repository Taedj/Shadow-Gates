# 05 — Quests, Achievements, UI Screens & Controls

> **Source files:** `lib/core/models/quest.dart`, `lib/core/models/achievement.dart`, `lib/ui/*.dart`, `lib/ui/hud/*.dart`, `lib/ui/design_system.dart`, `lib/core/i18n/app_locale.dart`

---

## 1. Ordered Quest Book (`QuestDef.catalog` — Easiest → Hardest)
| Code | ID | Metric | Target | Silver | Gold | Crystals | Keys | XP |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `Q0.1` | `q0_gather` | `gatherNodes` | `2` | `60` | `20` | `15` | `1` | `45` |
| `Q0.2` | `q0_slay` | `slayEnemies` | `5` | `90` | `30` | `20` | `1` | `65` |
| `Q1.1` | `q1_clear_e` | `clearGates` | `1` | `150` | `60` | `30` | `2` | `90` |
| `Q1.2` | `q1_stats` | `spendStats` | `3` | `120` | `45` | `25` | `1` | `70` |
| `Q1.3` | `q1_arise` | `extractShadows` | `1` | `200` | `80` | `45` | `2` | `120` |
| `Q2.1` | `q2_craft` | `craftGear` | `1` | `260` | `120` | `50` | `2` | `150` |
| `Q2.2` | `q2_dc_gate` | `clearDCGate` | `1` | `350` | `160` | `70` | `3` | `210` |
| `Q3.1` | `q3_red_gate` | `clearRedGate` | `1` | `700` | `350` | `150` | `4` | `360` |

## 2. Daily System Trial & 7-Day Streak
- **Requirements (resets daily via local `YYYY-M-D`):** `10 Kills` • `3 Resource Gathers` • `1 Gate Cleared`
- **Reward:** `+2 Keys, +80 Crystals, +15 Shards, +200 Silver, +40 Season XP`, `dailyStreak += 1`.
- **Day-7 Streak Bonus (`dailyStreak % 7 == 0`):** Drops a free **Legendary** gear item!
- **Calendar Reset (`ensureDailyReset`):** Compares calendar dates normalized as UTC date-only values (`DateTime.utc(y, m, d)`), so 23h/25h DST transition days cannot change streak behavior. Same date is a no-op; a consecutive calendar day (`diff == 1`) resets daily counters/claim flags while preserving `dailyStreak`; skipping one or more days (`diff > 1`) also resets `dailyStreak` to `0`; a backward clock preserves the streak and resets daily counters for the new date; malformed date keys safely reset the streak. Month, year, and leap-year boundaries follow actual calendar days (`2024-02-28 → 2024-03-01` is a 2-day skip; `2023-02-28 → 2023-03-01` is consecutive).

## 3. Achievements (`AchievementDef.catalog`)
| ID | Metric | Target | Crystals | Shards |
| :--- | :--- | :--- | :--- | :--- |
| `ach_lv5` | `level` | `5` | `50` | `10` |
| `ach_slay25` | `enemiesSlain` | `25` | `40` | `8` |
| `ach_gates5` | `totalGates` | `5` | `80` | `15` |
| `ach_shadows3` | `shadowsExtracted` | `3` | `90` | `18` |
| `ach_craft3` | `itemsCrafted` | `3` | `60` | `12` |
| `ach_tower5` | `bestTowerFloor` | `5` | `120` | `25` |
| `ach_streak3` | `dailyStreak` | `3` | `100` | `20` |

---

## 4. Screen & Modal Inventory
| Screen / File | Purpose & Key UI Elements |
| :--- | :--- |
| `TitleScreen` | Rotating 2.5D Gate portal, rising embers, `v0.1.0 Alpha` badge, server badge, `EN/عربي` toggle, `TAP TO AWAKEN` |
| Android debug update control | The phone update icon opens GitHub index settings. A configured title screen checks for newer builds in the background. The localized prompt offers Update or Later, shows download progress and allows cancellation. Android handles install permission and confirmation. |
| `GameScreen` (Hub) | Fullscreen 2.5D Hunter + glowing Gate portal + orbiting Shadows behind a responsive HUD: top-left circular portrait overlapping compact status panel (Lv, Rank, CP, HP/MP/XP bars) with 3 horizontal shortcuts (language `EN`/`ع`, Debug, Pause-unavailable), top-center region pill, top-right circular minimap + settings gear + three-dot quick menu with currency strip below, bottom-center quest pill, bottom-left `SgJoystick`, bottom-right radial cluster (primary `ENTER GATE` + 7 secondary hub actions), world-space player nameplate (`LV.X Rank` + HP) |
| `GameScreen` (Dungeon) | Fullscreen arena with the same HUD frame; region pill becomes encounter floor/wave summary; radial cluster becomes `Slash` primary + Dash/Storm/Domain/Arise/Auto/HP Potion/MP Potion secondaries with live cooldown, disabled/selected/contextual states; Pause shortcut enabled; Pause overlay, Result overlay (`RETRY` / `FLOOR N` / `NEXT GATE` / `HUB`), boss bar, combo, toast, save-status and story overlays preserved |
| `GateSelectPanel` | Featured **Infinite Abyss Tower** card + scrollable `E`→`RED` Gates with published drop odds & weekly Red Gate affix |
| `CharacterPanel` | 3 Tabs: **Stats & Class** (5 stats, Respec, 4 Classes, 6 Sub-Evolutions, 6-node Skill Tree), **Gear & Enhance** (Active Set Bonuses, 6 slots, Inventory CP diff, `EQUIP BEST`), **Shadow Army** (4-tier Evolution button) |
| `ForgePanel` | Live 6-materials chip strip, Guaranteed Craft (Epic/Leg/Mythic), Bulk Salvage (`<= Common/Uncommon/Rare`), Material Refining, Potion Brewing, Equipped Slot Enhancement |
| `QuestPanel` | 3 Tabs: **Quests** (Daily Trial/Streak + Silver→Gold + `Q0.1–Q3.1`), **Achievements** (7 milestones), **Codex** (World Lore & Bestiary) |
| `ShopPanel` | Fair-Play guarantee banner, Daily Gift, Hunter Pass card + horizontal **Free Rewards Track (Lv.1–5)**, Relic Altar (pity counter), 4 Prestige Auras |
| `SettingsPanel` | Language switch, Smart Auto-Aim, Haptic Vibration, Sound Effects, Show Hitboxes, Reset Progress. Android debug hub sessions also offer world JSON import and a restore icon. |
| `StoryDialogCard` | Slim translucent top-edge one-time narrative card |
| `DebugOverlay` (`F9`) | Entity counts, **Mobile 19.5:9 Frame Preview**, Hitboxes, `+Resources`, `Level Up`, `Spawn Boss`, `Clear Wave`, `Drop ARISE`, `Epic Loot`, **Co-op connect/room/shared Boss HP** |

---

### Canvas and pause behavior (M2.5 Steps 4–5)

`GameScreen` supplies the actual canvas dimensions to the controller through `LayoutBuilder`. A `RepaintBoundary` isolates the world canvas from HUD rebuilds. During pause, camera follow and routine world repaints stop. Shake decay can finish and the canvas can still refresh on commands, language changes, and resize. The painter reads the live camera snapshot for hub, dungeon and Tower scenes and caches the extraction label for each language.

### Mobile HUD Design System (2026-12-26)

The HUD is built from centralized responsive geometry in `lib/ui/hud/hud_layout_spec.dart`, `hud_layout_metrics.dart` and `hud_layout.dart` using a 1536×698 reference, `MediaQuery` safe-area padding, and mostly height-driven circle scaling (minimap ~0.301H > joystick ~0.238H > primary ~0.166H > secondary ~0.092H). Every interactive target has a disjoint circular/rectangular hit area of at least 48dp, separate from its visual size; positions are never mirrored by RTL/LTR. The dark fantasy palette lives in `lib/ui/design_system.dart` (`SgTokens`), and all visual identifiers resolve through the centralized `SgHudAssets` registry (`lib/ui/hud/hud_assets.dart`) with override hooks for future generated art.

- **Zones:** top-left portrait + status panel + 3 shortcuts; top-center region/encounter pill; top-right circular minimap + settings + three-dot `HudQuickMenu` (routes to Gates, Character, Forge, Quests, Shop) + currency strip (silver/gold/crystals/keys); bottom-center quest pill bound to the first unclaimed quest, then daily trial, then all-done; bottom-left `SgJoystick`; bottom-right radial cluster (1 primary + 7 secondaries on inner/outer rings); `IgnorePointer` world-space player nameplate projected with `IsoProjection` outside the cached world layer.
- **State bindings:** HP/MP/XP bars, level/rank/CP, currencies, minimap, quest state, skill cooldowns, `ARISE` availability (`sim.canAriseNearby`), `AUTO` selected state (`sim.autoBattleEnabled`), potion counts, and Pause availability all read live `GameSimulation` state.
- **Hub radial routes** · The primary icon opens the dungeon selector or becomes a travel door within two units of an exit. The seven secondary icons open Gates, Skills, Quests, Forge, Hero, Shadows and Shop. AR/EN tooltips and accessibility labels identify the actions.
- **Overworld minimap** · Tap to enlarge the current map and see the names of visible landmarks. Cyan rings mark doors, gold diamonds mark landmarks, and the player arrow follows facing direction. Opening the panel clears joystick movement.
- **Dungeon radial actions:** primary Slash (mana + cooldown); secondaries Dash, Storm, Domain, Arise (disabled without extractable corpses), Auto, HP Potion, MP Potion (disabled at zero stock).
- **Performance posture:** world canvas wrapped in `RepaintBoundary`, HUD rebuilds throttled by controller ticks, per-zone painters isolated. On-device performance profiling remains `Pending` (no performance claim made).
- **Verification:** 56 new tests in `test/hud_design_system_test.dart` cover geometry across 7 viewports × 3 safe-area paddings, circular hit testing, control states, asset overrides, AR/EN `GameScreen` rendering at all 7 viewports, real-state bindings, hub/dungeon actions, multi-touch/pointer cancel, pause, and camera independence; full suite 281/281 passes. Device visual/touch checks are `Pending`. See [HUD_DESIGN_SYSTEM_REPORT.md](../audit/HUD_DESIGN_SYSTEM_REPORT.md).

## 5. Dual Controls

The bottom-left `SgJoystick` moves the hunter in the hub or dungeon while play is active and menus are closed. It keeps exclusive pointer ownership (extra pointers ignored, release/cancel emits neutral once). Opening a menu or pausing hides the HUD controls and neutralizes held touch input. Top-left shortcuts and bottom-right radial controls respond to separate simultaneous pointers. The hub HUD shows the localized region name within the top-center pill inside the safe area.

| Action | Mobile Touch (Primary) | Desktop / Chrome (Debug) |
| :--- | :--- | :--- |
| Move | Circular left `SgJoystick` (height-scaled, inside safe area) | `WASD` / `Arrow Keys` |
| Ruler Slash / Primary | Primary radial circle (hub: `ENTER GATE`; dungeon: `Slash`) | `Space` / `J` |
| Shadow Step (Dash) | Inner radial circle | `Shift` / `K` |
| Dagger Storm | Inner radial circle | `Q` / `1` |
| Monarch Domain | Outer radial circle | `R` / `2` |
| `ARISE` (Extract) | Outer radial circle, contextually disabled without corpses | `E` / `F` |
| HP / MP Potions | Outer radial circles, disabled at zero stock | `H` / `M` |
| Auto-Battle | Outer radial circle (selected ring reflects `autoBattleEnabled`) | Tap / Click |
| Hub radial cluster | Primary `ENTER GATE` + Sword/Skills/Quest Book/Forge/Hero/Shadows/Shop | `G` (Gates), `C` (Character), `B` (Shop), `Esc` (Pause/Close), `F9` (Debug) |
| System | Shortcuts (language, debug, pause), minimap settings gear, three-dot `HudQuickMenu` | Top HUD & Hub nav icons |

---

## 6. Localization Architecture (`AppLocale`)
- **Default:** `AppLanguage.ar` (**RTL** `Directionality`).
- **Live Toggle:** Instant reactive rebuild via `ValueNotifier<AppLanguage> AppLocale.current` across `MaterialApp` & `GameScreen`.
- **Parameterized strings:** `AppLocale.t(key, {'k': 'v'})` replaces `{k}` tokens cleanly.
