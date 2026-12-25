# 05 — Quests, Achievements, UI Screens & Controls

> **Source files:** `lib/core/models/quest.dart`, `lib/core/models/achievement.dart`, `lib/ui/*.dart`, `lib/core/i18n/app_locale.dart`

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
| `GameScreen` (Hub) | Live 2.5D Hunter + glowing Gate arch portal + orbiting Shadows, slim top HUD, bottom story hint, compact bottom nav (`HERO`, `FORGE`, `ENTER GATE`, `SHADOWS`, `QUESTS`, `SHOP`) |
| `GameScreen` (Dungeon) | Unobstructed center arena, top-left `88×64` **Mini-Radar**, ultra-slim Boss HP bar, fading click-through toast, left `42%` floating joystick zone, right curved thumb-arc controls, `Pause` overlay, `Result` overlay (`RETRY` / `FLOOR N` / `NEXT GATE` / `HUB`) |
| `GateSelectPanel` | Featured **Infinite Abyss Tower** card + scrollable `E`→`RED` Gates with published drop odds & weekly Red Gate affix |
| `CharacterPanel` | 3 Tabs: **Stats & Class** (5 stats, Respec, 4 Classes, 6 Sub-Evolutions, 6-node Skill Tree), **Gear & Enhance** (Active Set Bonuses, 6 slots, Inventory CP diff, `EQUIP BEST`), **Shadow Army** (4-tier Evolution button) |
| `ForgePanel` | Live 6-materials chip strip, Guaranteed Craft (Epic/Leg/Mythic), Bulk Salvage (`<= Common/Uncommon/Rare`), Material Refining, Potion Brewing, Equipped Slot Enhancement |
| `QuestPanel` | 3 Tabs: **Quests** (Daily Trial/Streak + Silver→Gold + `Q0.1–Q3.1`), **Achievements** (7 milestones), **Codex** (World Lore & Bestiary) |
| `ShopPanel` | Fair-Play guarantee banner, Daily Gift, Hunter Pass card + horizontal **Free Rewards Track (Lv.1–5)**, Relic Altar (pity counter), 4 Prestige Auras |
| `SettingsPanel` | Language switch, Smart Auto-Aim, Haptic Vibration, Sound Effects, Show Hitboxes, Reset Progress |
| `StoryDialogCard` | Slim translucent top-edge one-time narrative card |
| `DebugOverlay` (`F9`) | Entity counts, **Mobile 19.5:9 Frame Preview**, Hitboxes, `+Resources`, `Level Up`, `Spawn Boss`, `Clear Wave`, `Drop ARISE`, `Epic Loot`, **Co-op connect/room/shared Boss HP** |

---

## 5. Dual Controls
| Action | Mobile Touch (Primary) | Desktop / Chrome (Debug) |
| :--- | :--- | :--- |
| Move | Dynamic floating joystick (left `42%` width) | `WASD` / `Arrow Keys` |
| Ruler Slash | `74dp` primary circle | `Space` / `J` |
| Shadow Step (Dash) | `56dp` inner-arc circle | `Shift` / `K` |
| Dagger Storm | `54dp` arc button | `Q` / `1` |
| Monarch Domain | `54dp` arc button | `R` / `2` |
| `ARISE` (Extract) | `62dp` pulsing context button | `E` / `F` |
| HP / MP Potions | `40dp` mini circles | `H` / `M` |
| Auto-Battle | `AUTO` / `تلقائي` pill | Tap / Click |
| Modals / System | Top HUD & Hub nav icons | `G` (Gates), `C` (Character), `B` (Shop), `Esc` (Pause/Close), `F9` (Debug) |

---

## 6. Localization Architecture (`AppLocale`)
- **Default:** `AppLanguage.ar` (**RTL** `Directionality`).
- **Live Toggle:** Instant reactive rebuild via `ValueNotifier<AppLanguage> AppLocale.current` across `MaterialApp` & `GameScreen`.
- **Parameterized strings:** `AppLocale.t(key, {'k': 'v'})` replaces `{k}` tokens cleanly.
