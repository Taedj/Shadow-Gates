# 05 — Quests, Achievements, UI Screens & Controls

**Builder guidance · Implemented** · The header opens a searchable, printable manual. Steps for this tab follows the editor language and the current selection. Story opens the [scout, event and achievement example](../tool/world_editor/manual.html#messages) or the [camp quest walkthrough](../tool/world_editor/manual.html#story). The manual also covers [combat skills and HUD](../tool/world_editor/manual.html#skills).

**P6 rewards · Unit-Tested** · The Gate and Tower entry message shows how many inventory slots to free. The same check protects the seventh-day Legendary item. A full wallet leaves the daily gift, trial, Hunter Pass, achievement or quest available to claim after spending currency. The game shows the existing reward limit message in the selected language. [Tests](../test/campaign_economy_test.dart)

**Solo P6 · Unit-Tested** · The private Android title reads **حملة دون اتصال** or **Offline campaign**. A missing or invalid first package disables Awaken and shows a translated recovery message. The language toggle stays available. The campaign hides the standard APK updater. Both title layouts passed at 844×390 and 1280×720. [Campaign tests](../test/campaign_acceptance_test.dart)

**Solo P5 · Unit-Tested** · The Gate Journal lists a linked story report alongside the field trial. The city keeper receives the final report after the Red exit. Choose the fate of the passage in the Quest Book. One choice opens a memorial arch and excludes the other choice on reload. The Journal and the Tower floor 30 victory → 31 transition passed Arabic and English widget checks at 844×390 and 1280×720. [HUD tests](../test/hud_design_system_test.dart)

**Solo P4 · Unit-Tested** · Open the Gate Journal to see either the repeat-clear requirement or the previous exit and field evidence needed at the marked camp. The caravan repair choice opens one shortcut per profile. The optional kiln and Nura’s report have independent rewards. The two mobile layouts cover the locked trial and A guide purchase in Arabic and English. [HUD checks](../test/hud_design_system_test.dart)

**Solo P3 and first P4 region · Unit-Tested** · The Gate Journal shows discovery and replacement status. Approach the Main City guide to see fares and separate key costs. In Shadow Forest, the Quest Book offers two mutually exclusive repairs. Claiming one reveals its travel door. The Sluice Ledger report accepts an earlier C exit independently of the repair. [Checks](../test/roaming_gates_test.dart)

**Solo P2 · Unit-Tested** · **Story → Quests → Count → Report dungeon to scout** requires one mapped rank, a scout and a message. The Quest Book tracks the report. Approach the designated scout after the physical exit to receive the reward. The HUD shows the next room, checkpoint, boss or exit. Tap the minimap to expand the discovered trail and rescue marker. [AR/EN widget checks](../test/hud_design_system_test.dart)

**Solo P1 · Unit-Tested** · **Story → Quests → Count → Camp clues and captain → Camp** derives the target from the selected clues plus one captain. The optional quest giver unlocks the journal entry on first conversation. Prior discoveries count immediately. The HUD prioritizes an available camp quest, shows pack and enemy counts, then displays the captain's health. The private badge claim reveals the second seal. [Phone and tablet widget tests](../test/hud_design_system_test.dart)

**Build 17 target · Unit-Tested** · In **Story → Quests → Count → Clear Gates by rank**, select **Gate rank** and set **Target Count**. The preview displays the selected rank. The player can earn credit before meeting the scout. Any completed Gate of the selected rank counts, including an existing menu entry. Tower floors have separate records. [Patrol quest](../test/fixtures/solo_campaign/content/gameplay/engine.json)

**Build 16 · Menu and events** · HUD → Theme selects Standard, Frost or Ember for circular controls and the quick menu. Quick menu can start with Gates, Character or Forge. The phone and tablet tests exercise both languages, timed Gate selection, class selection and a named Forge craft. Story events use the existing modal and save receipts. [HUD checks](../test/hud_design_system_test.dart)

**Build 16 · Story and HUD** · A System Message can award crystals and shards once for a selected achievement counter. The HUD tab previews phone and tablet layouts. Drag the joystick, primary or secondary controls and enable larger labels. Android checks hit areas and fixed panels after applying safe insets. A collision restores the automatic positions for that viewport. The hub story banner fits beside moved controls.

**Build 16 · Quest Book** · Enabled quests extend the compiled list using lifetime counters. Claims can grant gold, shards and keys. A prerequisite references an earlier enabled quest. A shared choice group allows one outcome per save. The claim command checks capacity before granting the reward and recording the receipt. A linked message opens after claiming. Enable the same IDs at a later revision to resume existing progress. [Both branches](../test/fixtures/engine/gameplay.json)

**Combat HUD** · Standard and reversed secondary orders keep the physical anchor and touch sizes. Each action carries its cooldown, accessibility label and command. Artwork uses the current HUD slot overrides with procedural fallbacks. [Asset bindings](../audit/BUILDER_ASSET_REVIEW.md#what-reaches-the-game)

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
| `TitleScreen` | Rotating 2.5D Gate portal, rising embers, `v1.0.4 Alpha` badge, server badge, `EN/عربي` toggle, `TAP TO AWAKEN` |
| Android debug update control | The phone update icon opens GitHub index settings. A configured title screen checks for newer builds in the background. The localized prompt offers Update or Later, shows download progress and allows cancellation. Android handles install permission and confirmation. |
| `GameScreen` (Hub) | Fullscreen 2.5D world with portrait and status, region pill, minimap, Settings, quick menu, currency strip, quest pill, joystick and player nameplate. Map rules select contextual travel or combat controls. |
| `GameScreen` (Dungeon) | Fullscreen arena with the same HUD frame; region pill becomes encounter floor/wave summary; radial cluster becomes `Slash` primary + Dash/Storm/Domain/Arise/Auto/HP Potion/MP Potion secondaries with live cooldown, disabled/selected/contextual states; Pause shortcut enabled; Pause overlay, Result overlay (`RETRY` / `FLOOR N` / `NEXT GATE` / `HUB`), boss bar, combo, toast, save-status and story overlays preserved |
| `GateSelectPanel` | Featured **Infinite Abyss Tower** card + scrollable `E`→`RED` Gates with published drop odds & weekly Red Gate affix |
| `CharacterPanel` | **Stats & Class** groups class choices and six skill tiles in a scrollable section with 48 dp upgrade buttons. Each tile displays the active rank and catalog cap, plus any saved ranks above it. **Gear & Enhance** and **Shadow Army** provide equipment and evolution actions. [Skill rules](02_CLASSES_STATS_AND_SKILLS.md) |
| `ForgePanel` | Live 6-materials chip strip, Guaranteed Craft (Epic/Leg/Mythic), Bulk Salvage (`<= Common/Uncommon/Rare`), Material Refining, Potion Brewing, Equipped Slot Enhancement |
| `QuestPanel` | 3 Tabs: **Quests** (Daily Trial/Streak + Silver→Gold + `Q0.1–Q3.1`), **Achievements** (7 milestones), **Codex** (World Lore & Bestiary) |
| `ShopPanel` | Fair-Play guarantee banner, Daily Gift, Hunter Pass card + horizontal **Free Rewards Track (Lv.1–5)**, Relic Altar (pity counter), 4 Prestige Auras |
| `SettingsPanel` | Language switch, Smart Auto-Aim, Haptic Vibration, Sound Effects, Show Hitboxes (player footprint and active map solids in the overworld), Reset Progress. Android debug hub sessions show the active world source and revision, a refresh icon, next-launch updates, JSON import and a preview restore icon. |
| [Development bundle Settings](GITHUB_CONTENT_DELIVERY_PLAN.md#compare-revisions-in-the-builder) | In opt-in debug builds the AR/EN panel shows the active bundle, map, assets and any revision queued for the next launch. Copy the active report to compare with the Builder. Copy is available after bundle activation and outside a private map preview. In-session map Apply belongs to the independent loader path. |
| `StoryDialogCard` | Slim translucent top-edge one-time narrative card |
| `DebugOverlay` (`F9`) | Entity counts, **Mobile 19.5:9 Frame Preview**, Hitboxes, `+Resources`, `Level Up`, `Spawn Boss`, `Clear Wave`, `Drop ARISE`, `Epic Loot`, **Co-op connect/room/shared Boss HP** |

---

### Canvas and pause behavior (M2.5 Steps 4–5)

`GameScreen` supplies the actual canvas dimensions to the controller through `LayoutBuilder`. A `RepaintBoundary` isolates the world canvas from HUD rebuilds. During pause, camera follow and routine world repaints stop. Shake decay can finish and the canvas can still refresh on commands, language changes, and resize. The painter reads the live camera snapshot for hub, dungeon and Tower scenes and caches the extraction label for each language.

### Mobile HUD Design System (2026-12-26)

The portrait widget reads the current class portrait with a monarch fallback. The fourteen Builder HUD frame, equipment and currency slots are preview-only. [Asset coverage](../audit/BUILDER_ASSET_REVIEW.md)

In the local Builder, **Assets → + Add asset → Characters** offers available portraits, hunter sprites and **Outfit / Variant**. Custom categories organize cards across types. Choose **HUD** to preview interface art. [Library workflow](../audit/BUILDER_ASSET_REVIEW.md#asset-library)

The HUD uses responsive geometry in `lib/ui/hud/hud_layout_spec.dart`, `hud_layout_metrics.dart` and `hud_layout.dart`. Safe-area padding and height-driven scaling preserve thumb positions in RTL and LTR. The layout targets disjoint hit areas of at least 48 dp independently of visual size. The palette lives in `lib/ui/design_system.dart` and HUD identifiers in `lib/ui/hud/hud_assets.dart`.

- **Zones** · Status sits at top left, region or encounter at top center and minimap, Settings, quick menu and currency at top right. The quest pill sits between the left joystick and right actions. The projected nameplate ignores touches.
- **State bindings:** HP/MP/XP bars, level/rank/CP, currencies, minimap, quest state, skill cooldowns, `ARISE` availability (`sim.canAriseNearby`), `AUTO` selected state (`sim.autoBattleEnabled`), potion counts, and Pause availability all read live `GameSimulation` state.
- **Overworld actions** · Peaceful maps show a travel action only within an active door's radius. Combat maps replace the primary attack with travel near a door. Build 14 labels same-map travel with the arrival ID in AR/EN and snaps the camera to the destination. The quick menu provides access to panels.
- **Overworld minimap** · Tap to enlarge the current map and see the names of visible landmarks. Cyan rings mark doors, gold diamonds mark landmarks, and the player arrow follows facing direction. Opening the panel clears joystick movement.
- **Custom maps** · The minimap follows the active map dimensions. Same-map portals and cross-map exits have rings. Unlinked arches are decorative. The local quick-menu return preserves discoveries on other maps. [Verification](../audit/BUILDER_PIPELINE_REVIEW.md#custom-map-returns)
- **Dungeon radial actions:** primary Slash (mana + cooldown); secondaries Dash, Storm, Domain, Arise (disabled without extractable corpses), Auto, HP Potion, MP Potion (disabled at zero stock).
- **Performance posture:** world canvas wrapped in `RepaintBoundary`, HUD rebuilds throttled by controller ticks, per-zone painters isolated. On-device performance profiling remains `Pending` (no performance claim made).
- **Verification** · The latest controls pass is `Unit-Tested` with 78 focused tests and 348 full-suite passes. Android device checks are `Pending`. [Original HUD report](../audit/HUD_DESIGN_SYSTEM_REPORT.md) · [R-09](../audit/TECHNICAL_RISKS.md)

## 5. Dual Controls

The left joystick owns one pointer. Radial clamping preserves direction. A second finger can trigger a HUD action immediately while the first continues moving. Stable parent slots preserve both controls when banners appear. Releasing or cancelling the owner ends movement. Map, phase, modal, pause and Android lifecycle transitions clear stale input. Auto-Battle yields steering while held and for 0.6 seconds after release. Cooldown rings use effective skill durations, and readiness transitions refresh the HUD immediately.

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

The HUD region label, expanded minimap title and travel prompt use the map's `nameKey`. The Builder edits both translations in [Rename map](WORLD_MAP_CONTRACT.md#map-display-names). Cached names and two-way travel passed AR/EN widget tests at 844×390 and 1280×720.

- **Default:** `AppLanguage.ar` (**RTL** `Directionality`).
- **Live Toggle:** Instant reactive rebuild via `ValueNotifier<AppLanguage> AppLocale.current` across `MaterialApp` & `GameScreen`.
- **Parameterized strings:** `AppLocale.t(key, {'k': 'v'})` replaces `{k}` tokens cleanly.
