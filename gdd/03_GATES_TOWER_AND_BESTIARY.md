# 03 — Gates, Tower & Bestiary

**Encounter examples · Unit-Tested** · The Builder can create a melee lookout, a ranged archer and a boss captain. Waves offers Lookout patrol, Bridge ambush and Heavy guard. These use existing prefab, pack and wave fields. Random selection affects the author’s preview. The chosen roster stays fixed in the draft until edited. [Camp walkthrough](../tool/world_editor/manual.html#camps) · [Two-room walkthrough](../tool/world_editor/manual.html#dungeons)

**Solo P6 · Unit-Tested** · Gate admission reserves two inventory spaces for E–A or three for S and Red before charging a key. Tower entry reserves one. Crafting, summoning and seventh-day gear grants respect the reservation. At an older full checkpoint, free space at the exit to finish the dungeon and collect its loot. Boss materials and combat currency payouts respect save limits. [Exit regression](../test/dungeon_route_test.dart) · [Reward checks](../test/campaign_economy_test.dart)

**Solo P5 · Unit-Tested** · The private Shadow Citadel and Fracture Below have three and four packs respectively. Each has a checkpoint, a phased boss and an exit. Their Gates move from Shadow Forest to Sahara and from Watch Pass to the northern wilderness after a clear. All seven ranks require physical admission in the private world. [Journey tests](../test/regional_campaign_test.dart)

**Solo P4 · Unit-Tested** · The B Frozen Aqueduct and A Twin Furnaces each have three combat rooms, a checkpoint, a boss and an exit. Both Gates alternate between two Sahara markers. The Glassmaker guards an optional kiln off the main path. On mapped terrain projectile knockback uses the shot direction so faster projectiles cannot multiply the impulse. [Tests](../test/regional_campaign_test.dart)

**Solo P3 and first P4 region · Unit-Tested** · One roaming entrance per configured rank stays at its primary marker until the first clear. The exit returns to the old marker. A weighted draw excludes that marker and unsafe destinations. A missing replacement waits and retries. A roaming campaign requires physical admission for every rank. Legacy fixed-only worlds retain arena access. The private fixture covers E through C. [Runtime](../lib/core/systems/roaming_gates.dart)

**Solo P2 · Unit-Tested** · A mapped rank requires the nearby open entrance and its matching ID. Walk within 4.5 units of the next pack or boss with a clear path. Clear every queued enemy before advancing. The checkpoint, optional rescue and exit use two units. Defeat allows retry from the last completed step. Leaving voluntarily ends the run. Ranks without a dungeon retain the arena flow. Tower floors keep their separate encounters. [Tests](../test/dungeon_route_test.dart)

**Solo P1 · Unit-Tested** · An overworld camp activates within its captain's radius. One pack at a time uses shared enemy caps, AI, elite rules and boss phases. A patrol turns back at its endpoint. A hit or an unobstructed approach within five units starts combat. Walking within 1.75 units of the bell first silences it. Otherwise extra copies of the first guard join the first pack under its cap. The captain appears after all queued guards fall. Retreat beyond the radius plus three units resets combat. Defeat restores the hunter in Main City. A cleared camp needs both an exit and the authored delay to repopulate. [Runtime](../lib/core/systems/camp_combat.dart)

**Solo P0 · Unit-Tested** · The simulation and region HUD distinguish overworld, Gate and Tower through `PlayArea`. A locked Gate request during Tower combat keeps the Tower encounter and its reward path. The private E Gate uses the current arena with two lookouts and a boss. [Tests](../test/engine_sync_test.dart)

**Build 16 · Dungeon entrances** · Waves → rank → Dungeon entrance links one spawn per rank. Place it outside travel door radii on clear ground. The timer advances during exploration for 5–3600 seconds open and 0–3600 seconds closed, default 60 and 30. Zero closed time keeps it visible. Approach within two units and confirm the rank and cost. Stale entrance commands fail before charging. Normal menu access and instance returns still apply. Enabled encounters support standard pillars, two rows of three or an open arena.

**Build 16 · Variants and arena layout** · Combat variants inherit fields from a parent of the same kind. Retiring a parent hides it from new suggestions and preserves active waves and child overrides. Cycles and missing parents block publication. An optional arena seed from 0 to 2147483647 repeats pillar placement. Clearing the seed restores randomized layouts. [Encounter fixture](../test/fixtures/engine/encounter.json)

**Build 16 · Encounters** · Enable a rank separately for Gates and Tower floors. The instance pins the definition on entry. Each of 1–20 waves queues up to 100 regular enemies, in groups of 1–25. The concurrent cap is 1–40. Elites count toward the regular group. The optional mini-boss follows the group and the last wave adds the boss. Boss stage thresholds are 1–6 strictly descending HP fractions. Tower floors retain their level scaling, progression and loot. Disabling a definition restores generated waves on the next entry. [Example](../test/fixtures/engine/encounter.json)

> **Source files:** `lib/core/models/enums.dart`, `lib/core/models/entity.dart`, `lib/core/systems/dungeon_generator.dart`, `lib/core/systems/simulation.dart`, `lib/engine/dungeon_painter.dart`, `lib/engine/procedural_rig.dart`

---

## 1. All 7 Gate Ranks (`GateRank`)
| Rank | Title (EN / AR) | Difficulty Mult | Rec. Lv | Key Cost | Waves | Arena Half-Size | Biome Hazard | Weather |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `e` | Goblin Gate / بوابة الغوبلن | `1.00×` | `1` | **Free (0)** | `3` | `10.0 × 8.5` | None | Rising slate motes |
| `d` | Spider Cavern / كهف العناكب | `1.45×` | `4` | `1 Key` | `3` | `10.0 × 8.5` | **3× Web** (`0.58×` speed) | Rising green spores |
| `c` | Lizardman Swamp / مستنقع الزواحف | `2.00×` | `8` | `1 Key` | `3` | `10.0 × 8.5` | None | Rising blue mist |
| `b` | Ice Elf Tundra / تندرا الجان الجليدي | `2.80×` | `14` | `1 Key` | `3` | `10.0 × 8.5` | **3× Frost** (`8+3*rankIdx` dmg / `1.35s`) | **Falling snow** |
| `a` | Demon Castle / قلعة الشياطين | `4.00×` | `22` | `1 Key` | `3` | `10.0 × 8.5` | **3× Abyss Fire** (`11+3.5*rankIdx` dmg / `0.95s`) | Rising orange embers |
| `s` | Shadow Citadel / معقل الظل | `6.00×` | `32` | `1 Key` | `4` | `11.5 × 9.5` | **4× Abyss Fire** | Rising violet motes |
| `red` | Red Gate: Abyss / البوابة الحمراء | `8.50×` | `40` | `1 Key` | `4` | `11.5 × 9.5` | **4× Abyss Fire** + **Weekly Affix** | Rising crimson storm |

### Procedural Arena Layout (`DungeonGenerator`)
- **Pillars:** 4 corner-quadrant pillars (`r = 0.72`, `height = 2.2..3.1`) with seeded slight offsets.
- **Extra Pillars (Rank `B+`):** 2 additional mid-side pillars (`r = 0.62`, `height = 1.9`).
- **Wave Clear Heal:** Advancing to the next wave restores `+14% Max HP`.
- **Biome Floor Themes:** Distinct top/bottom gradient, slab color, background glow, and grid tint for all 7 ranks.

---

## 2. Weekly Rotating Red Gate Affixes (`WeeklyAffix`)
Selected deterministically via `weekNumber % 3`. Only applies inside `GateRank.red`.

| Enum | EN Label | AR Label | Exact Gameplay Effect |
| :--- | :--- | :--- | :--- |
| `bloodMoon` | Blood Moon | القمر الدموي | `+30%` enemy speed, `+12` bonus **Shadow Shards** on Gate clear |
| `manaSurge` | Mana Surge | تدفّق المانا | `-40%` cooldowns (`0.60×`) on all active skills |
| `ironHorde` | Iron Horde | الجحفل الحديدي | `+25%` enemy HP, `+50%` Silver & Gold drops |

---

## 3. Infinite Abyss Tower (`enterTowerFloor`)

**Build 18+ · Unit-Tested** · In **Waves → Abyss Tower**, choose an encounter rank, a generated layout or a private Scene arena, the difficulty and reward ceilings, healing, hazards and loot. The floor pins these settings at entry. Defeat and retreat keep the current floor. Victory advances it once up to the save limit of 1,000,000. The victory panel labels the completed floor and the button names the next one. [Controls](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits)

An exact floor inherits omitted options from its covering range. Layout and seed can fall back to the selected Tower encounter. Authored ranges default to a difficulty ceiling and reward ceiling of 100, 14% healing between waves and biome hazards enabled. The difficulty ceiling limits the floor used for the enemy multiplier. The reward ceiling limits `F` for the formulas below. Uncovered floors use the original rules.

- **Entry Cost:** **Free (`0 Keys`)**, repeatable indefinitely.
- **Floor Rank Theme:** `F>=15` → `RED`, `F>=10` → `S`, `F>=6` → `A`, `F>=3` → `C`, else `E`.
- **Enemy Scaling:** `scale = 0.8 + currentTowerFloor * 0.28`
- **Enemy Count:** `3 + min(6, currentTowerFloor ~/ 2)`
- **Boss Floors** · Generated packs add a boss every fifth floor at `1.15× scale`. Authored encounters add their boss in the last wave. An extra Abyss Heart drops every fifth floor from 25 onward.
- **Rewards per Floor Clear:**
  - `silver += 45 + 18 * F`
  - `gold += 30 + 12 * F`
  - `manaCrystals += round(10 + min(40, 0.8 * F))`
  - `shadowShards += round(3 + min(26, 0.55 * F) + 2 * floor(F / 5))`
  - `seasonXp += 25 + 4 * F`
  - One gear piece at the higher of player level and `F`. The odds come from `lootRank` or the combat rank. Explicit currency amounts replace individual formula payouts.
- **Best Record:** Persisted in `tower.bestFloor` (`currentFloor` advances automatically on win).

### Return to the overworld

Gate and Tower entry place the hunter at `(0, 0)` in the instance and keep the overworld location in memory. Gate retries and consecutive Tower floors preserve that location. Returning to the hub restores the coordinates and their region and clears movement input and velocity.

---

## 4. Enemy Bestiary (`EnemyKind`)

Enemy sprites select idle, movement and hit rows. The boss telegraph uses elapsed attack time. Health bars and elite tags remain visible on custom sprites. The Frost Lancer asset key is `enemy.frostelf` for the `frostElf` kind. [Asset review](../audit/BUILDER_ASSET_REVIEW.md)
| Enum | EN / AR Name | Base HP | Base DMG | Base Speed | Radius | Procedural Silhouette & AI |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `goblin` | Goblin Stalker / غوبلن متسلل | `58` | `11` | `2.45` | `0.36` | Crouched green silhouette with pointed ears; melee rush |
| `archer` | Ash Archer / رامي الرماد | `48` | `14` | `2.10` | `0.36` | Hooded cloak + glowing bow; kites at `5.8m`, fires bolts (`speed 6.4`, `cd 2.0s`) |
| `brute` | Iron Brute / الوحش الحديدي | `125` | `20` | `1.75` | `0.50` | Wide armored shoulders & heavy pauldrons; melee |
| `frostElf` | Frost Lancer / رمّاح الجليد | `145` | `24` | `2.55` | `0.36` | Tall crystalline body + floating ice spear (`Rank B+` spawn pool) |
| `boss` | Gate Sovereign / سيد البوابة | `480` | `34` | `2.05` | `0.72` | Horned mantled titan, `0.25×` knockback taken, multi-phase AI |

### Enemy Scaling per Spawn
- `maxHp = baseHp * diff * hpMult`
- `damage = baseDamage * (0.75 + diff * 0.35)`
- `speed = (baseSpeed + rank.index * 0.08) * spdMult`

### Boss Multi-Phase AI State Machine
- **Phase 1 (`HP >= 50%`):** Alternates (`_bossPatternIndex % 3`):
  - **Pattern 1 (Ground Slam):** `0.78s` red expanding telegraph (`r = 3.0m`), deals `1.35× dmg` if player is inside.
  - **Pattern 2 / 3 (Radial Volley):** Fires **`7` red orbs** (`360°`, speed `5.4`, `0.85× dmg`, TTL `2.2s`), cooldown `2.15s`.
- **Phase 2 Enrage (`HP < 50%`):**
  - Triggers pulsing crimson ground aura + `b_enraged` banner + shake `8.5`.
  - Ground slam charges faster (**`0.58s`**) and widens (**`r = 3.4m`**).
  - Radial volley fires **`10` violet orbs** at speed **`6.6`**, cooldown drops to **`1.55s`**.

### Boss Guaranteed Material Drops
Every Boss kill drops **`+2`** of the Gate's primary biome material (`e`→Scrap Iron, `d`→Venom Gland, `c`→Mana Herb, `b`→Frost Crystal, `a`→Demon Ember, `s/red`→Abyss Heart). `S` & `RED` Bosses also drop **`+1` bonus Abyss Heart** if not already primary.
