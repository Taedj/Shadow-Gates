# GAMEPLAY_SYSTEMS_AUDIT.md — Shadow Gates

> Inspects every implemented system in `lib/core/systems/simulation.dart` (2,481 lines) and `lib/core/models/*.dart`.

---

## 1. System Inventory & Health Rating

| System | Implementation Location | Health | Notes & Bugs Found |
| :--- | :--- | :---: | :--- |
| **Stats & Derived Math** | `stats.dart`, `simulation.dart:_recomputeDerived` | Good | Clean formulas; asymptotic DEF mitigation (`100 / (100 + DEF)`). **Gap:** `moveSpeed` clamp differs (`7.6` base vs `9.2` final). |
| **XP & Leveling** | `simulation.dart:xpToNextLevel`, `_grantXp` | Good | `Lv.0 -> 1` = `60 XP`, then `round(80 + 45L + 12L^1.65)`. **Gap:** Full HP/MP refill on level-up works mid-fight without cap check on burst XP. |
| **Classes & Sub-Evolutions** | `enums.dart`, `simulation.dart` | Fair | 4 classes + 6 sub-evolutions work, **but** any sub-evolution can be equipped with **any class** (no class gating enforced in code, e.g., Novice can pick `legionCommander`). |
| **Passive Skill Tree** | `enums.dart:SkillNode`, `simulation.dart` | Good | 6 nodes, 0→3 ranks, persisted cleanly. **Gap:** No skill-point respec (only stat respec exists). |
| **Active Combat & Skills** | `simulation.dart:_useSkill`, `_damageEnemies*` | Good | Hit-stop, screen shake, dash i-frames, Auto-Aim (`5.5m`), Combo Crit Streak (`+5%` per 10 hits, max `+20%`). **Gap:** `dash` does not leave a damaging decoy or obey `hitStop` cleanly; `storm` projectiles don't collide with pillars or pierce. |
| **Auto-Battle AI** | `simulation.dart:_runAutoBattle` | Fair | Potions <35% HP, auto-ARISE, dashes out of telegraphs, chases closest enemy, weaves Domain/Storm/Slash. **Gap:** Does **not** actively steer around `frost`/`abyssFire` hazards or pick up nearby resource nodes when safe; `autoBattleEnabled` is not persisted and shows no pause-when-user-drags override (dragging joystick fights against Auto-Battle every frame!). |
| **Shadow Army** | `shadow_unit.dart`, `simulation.dart:_updateShadows` | Good | Extraction (`ARISE`), 4 evolution tiers (`soldier`→`commander`), orbit idle, melee chase. **Gap:** Shadows never take damage (their `hp` and `flashTimer` fields are effectively unused in combat). |
| **Loot & Drop Odds** | `economy.dart`, `item.dart`, `simulation.dart:_rollRarity` | Fair | Published odds look great. **SUBTLE MATH BUG in `_rollRarity()`!** See Section 2 below. |
| **Forge, Salvage & Refine** | `simulation.dart`, `forge_panel.dart` | Good | Guaranteed Craft (Epic/Leg/Mythic), Bulk Salvage, Refine Scrap→Silver & Rare Mat→Shards, Potions, Enhance. **Gap:** Refining uses hardcoded first-available material (`venomGland` before `frostCrystal` before `demonEmber`) — player cannot choose which rare material to refine. |
| **Quests, Daily Trial & Achievements** | `quest.dart`, `achievement.dart`, `simulation.dart` | Good | 8 ordered quests, Daily Trial + 7-day Streak (Day 7 = Legendary), 7 Achievements. **BUG:** `debugForceEpicDrop()` increments `itemsCrafted++` (inflates craft quest/achievement!). **BUG:** `dailyStreak` never resets to `0` if player skips a day (only checks `dailyDateKey != key`, so playing 2 weeks later still continues the streak!). |
| **Shop, Relic Altar & Pass** | `economy.dart`, `shop_panel.dart` | Good | Daily Gift, Keys pack, Pity 10 Relic Altar, 4 Prestige Auras, Pass Free Track (`Lv.1–5`). **Gap:** Pass rewards stop at `Lv.5` (`passRewards` map only has keys `1..5`) even though `seasonLevel` climbs forever! |
| **Save / Load Persistence** | `save_store*.dart`, `simulation.dart:export/importSaveJson` | **Critical** | `shadow_gates_save.json` relative path fails silently on Android/iOS; Web is memory-only. Missing fields: `SfxService.enabled`, `autoBattleEnabled`, `_serial` counter (resetting `_serial = 1` on load could cause duplicate item/shadow IDs!). |
| **Localization (AR/EN)** | `app_locale.dart` | Good | Very strong coverage. **Gap:** Simulation bakes banner/floating text/shadow names at creation time instead of storing translation keys, so toggling AR↔EN leaves old banners/shadows in the previous language. |

---

## 2. Subtle Bug Spotlight: `_rollRarity()` Cumulative Probability
In `lib/core/systems/simulation.dart` (`_rollRarity`):
- `odds` sums to `1.0` across all 6 rarities (`ItemRarity.values.reversed`).
- `roll = (_rng.nextDouble() - derived.dropBonus * 0.18).clamp(0.0, 0.999)` — subtracting shifts the roll toward `0.0`, which checks `mythic` first, then `legendary`, etc. **That part works as intended**, *however*:
  - If `derived.dropBonus == 0.90` (maxed `PER` + `Fortune Eye`), `0.18 * 0.90 = 0.162`. So **16.2% of ALL rolls clamp to `0.0`**, guaranteeing a **Mythic drop 16.2% of the time even in an E-Rank Gate** (where published Mythic odds are `0.05%`)!
  - This massively breaks the endgame economy and published drop-rate honesty. Fix during refactor: multiply rarer weights relative to `common` instead of subtracting a flat offset from the uniform roll.

---

## 3. Codebase-vs-Docs Drift Found
| Item | Existing Docs Claim | Actual Code Reality |
| :--- | :--- | :--- |
| `GameCommand.toJson()` | Serializes full command | Omits `subEvolution` and `isHpPotion` |
| `itemsCrafted` | Counts Forge crafts | Also incremented by `debugForceEpicDrop()` |
| `SfxService` | Plays `assets/sfx/*.wav` | Only calls `SystemSound.play(click/alert)` |
| `Android Save` | Persists on Android | Writes to relative `File('shadow_gates_save.json')` (fails silently on Android) |
| `Flame` | Mentioned in early brainstorm | Not installed in `pubspec.yaml` |
| `dailyStreak` | Consecutive days | Increments on any new calendar day even after missing weeks |
| `Pass Rewards` | Seasonal Hunter Pass | Hardcoded to levels `1..5` only |
| `Bosses` | Unique bosses per rank | 7 distinct **names**, **1** shared `EnemyKind.boss` silhouette & AI |

---

## 4. Missing Core MMORPG / ARPG Gameplay Foundations
- Status effects engine (`poison`, `burn`, `slow`, `freeze`, `stun`, `shield`).
- Entity-to-entity separation (crowd steering).
- Active dodge / skill Telegraph indicators for player skills or enemy ranged shots.
- Item locking/favoriting (to prevent accidental bulk-salvage of a favorite item).
- Inventory capacity limit / sorting / filtering.
- In-app Leaderboard viewer UI (the server `/leaderboard` endpoint exists, the client never fetches or posts to it!).
- Sound/BGM asset playback engine with volume sliders.
