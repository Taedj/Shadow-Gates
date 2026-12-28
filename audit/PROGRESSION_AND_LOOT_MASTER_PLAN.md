# PROGRESSION_AND_LOOT_MASTER_PLAN.md — Shadow Gates

> **Date:** `2026-12-27`  
> **Goal:** Deep long-horizon design for **player character progression**, **loot gaining**, and **dungeon mastery** so **every single Gate Rank and character tier takes real playtime, preparation, and strategy** — turning Shadow Gates into a multi-month dark-fantasy RPG journey where even tiny gains feel rewarding.  
> **Companion Document:** [BALANCE_AND_PROGRESSION_STUDY.md](BALANCE_AND_PROGRESSION_STUDY.md) *(current-code audit & `B-01..B-10` root causes)*  
> **Status:** Design plan only (**no source code modified yet**).

---

## 1. Macro Journey Architecture: 7 Real Chapters (Months, Not Minutes)

Instead of clearing `E → RED` in one afternoon, every Gate Rank is a full **campaign chapter** requiring multiple clears, gear farming, enhancement milestones, skill ranks, and shadow army upgrades before advancing.

| Chapter / Gate | Level Band | Unlock Requirement (Strict) | Est. Clears Needed to Graduate | Est. Active Playtime | Dungeon Clear Time (On-Level) |
| :---: | :---: | :--- | :---: | :---: | :---: |
| **`E` — Goblin Gate** | `Lv.0 – 10` | Open (free starter key) | `15 – 25` clears | `1.5 – 2.5 hrs` | `3.5 – 5 min` |
| **`D` — Spider Cavern** | `Lv.10 – 22` | `Lv.10` **AND** `E ×10` clears | `30 – 45` clears | `4 – 6 hrs` | `4.5 – 6 min` |
| **`C` — Lizardman Swamp** | `Lv.22 – 36` | `Lv.22` **AND** `D ×15` clears + **Class Evo** | `50 – 75` clears | `8 – 12 hrs` | `5.5 – 7.5 min` |
| **`B` — Ice Elf Tundra** | `Lv.36 – 52` | `Lv.36` **AND** `C ×20` clears | `80 – 120` clears | `15 – 22 hrs` | `6.5 – 9 min` |
| **`A` — Demon Castle** | `Lv.52 – 68` | `Lv.52` **AND** `B ×25` clears + **Sub-Evo** | `120 – 180` clears | `25 – 35 hrs` | `8 – 11 min` |
| **`S` — Shadow Citadel** | `Lv.68 – 85` | `Lv.68` **AND** `A ×30` clears | `200 – 300` clears | `45 – 70 hrs` | `9 – 13 min` |
| **`RED` — Abyss Gate** | `Lv.85 – 100+` | `Lv.85` **AND** `S ×25` clears + `Tower F30` | Infinite Endgame | `100+ hrs` | `12 – 16 min` |

> **Anti-Rush Rule:** Unlike the softer "Level OR Clears" option, **AND** gating ensures players *actually master* each chapter's biome, boss, and loot pool before unlocking the next tier.

---

## 2. Character Progression: 6 Layered Growth Tracks

A player should **never** finish a dungeon feeling like "nothing moved." Even when no Rare+ item drops, multiple micro-bars advance:

### Track 1 — Hunter Level (`Lv.0 → Lv.100`, Steep Long Curve)
```text
xpToNext(L) = L == 0
  ? 180
  : round(220 + 110 * L + 42 * pow(L, 2.15))
```
| Level | XP Needed (Next Lv) | Est. On-Level Mob Kills | Cumulative Feel |
| :---: | :---: | :---: | :--- |
| `0 → 1` | `180` | `~6` | First Awakening tutorial |
| `10 → 11` | `7,230` | `~65` | Unlocks **D-Rank** + **Class Evolution Trial** |
| `25 → 26` | `45,450` | `~180` | Unlocks **C-Rank** grind phase |
| `40 → 41` | `121,400` | `~320` | Unlocks **Sub-Evolution Trial** (`Lv.40`) |
| `60 → 61` | `294,800` | `~550` | Late-midgame push toward `S-Rank` |
| `85 → 86` | `664,000` | `~900` | Entry into `RED Gate` endgame |
| `99 → 100` | `917,000` | `~1,200` | True prestige milestone |

- **Level-Gap XP Modifier:**
  - Gate `> 6 levels` below player: **`0.25×` XP** (prevents infinite E-Rank leveling).
  - Gate within `±5 levels`: **`1.00×` XP**.
  - Gate higher than player: **`1.10×` XP** (capped so carries don't break progression).
- **Per-Level Gain:** `+3` Stat Points (`STR/AGI/VIT/INT/PER`). Soft-cap diminishing returns begin at `120` in a single stat (`+0.5×` efficiency above `120`, `+0.25×` above `250`) to encourage balanced builds.

### Track 2 — Class & Sub-Evolution Trials (Earned, Not Free)
- **Lv.0–9:** `Novice` (`E-Rank Survivor`) only.
- **Lv.10 (`Class Evolution`):** Must complete **1× D-Rank Boss Solo** + pay `1,500 Gold` + `15 Shadow Shards` → choose `Assassin`, `Battlemage`, or `Shadow Monarch`.
- **Lv.40 (`Sub-Evolution`):** Must complete **1× B-Rank Boss** + pay `12,000 Gold` + `120 Shadow Shards` + `10 Frost Crystals` → choose specialization (`Nightblade`, `Venom Dancer`, `Frost Weaver`, `Abyss Pyro`, `Legion Commander`, `Soul Reaper`).

### Track 3 — Expanded Skill Tree (60 Ranks + Passive Micro-Nodes)
- Grant **`+1 Skill Point` every `2` levels** (`Lv.2, 4, 6, ...` = `50` points by `Lv.100`) + **`+1` bonus point** on first clear of each Gate Rank (`+7`) + Tower milestones (`F20, F40, F60` = `+3`) → **`60` total points**.
- Expand each of the **6 Skill Nodes** from `maxRank = 3` → **`maxRank = 10`**:
  - `Blade Mastery`: `+2.5% ATK` / rank (`+25%` max)
  - `Shadow Swiftness`: `+1.5% Move Speed` & `-2.5% Dash CD` / rank
  - `Iron Vitality`: `+3.0% Max HP` / rank (`+30%` max)
  - `Arcane Surge`: `+3.0% Skill Power` / rank (`+30%` max)
  - `Monarch Will`: `+1 Max Shadow` at ranks `3, 6, 9` + `+3% Shadow DMG` / rank
  - `Fortune Eye`: `+1.2% Loot Luck` & `+2.5% Silver/Gold` / rank

### Track 4 — Shadow Army Long Grind
- **Extraction (`ARISE`) Success Rates (tightened for thrill):**
  - Normal mob: `18%` • Brute/Elite: `30%` • Boss: `45%` *(with `+0.5%` pity per failed extraction on the same corpse rank, max `+25%`)*.
- **Tier Evolution Costs (True Long-Term Sink):**
  - `Soldier → Knight`: `35 Shards` + `1,000g`
  - `Knight → Elite Knight`: `120 Shards` + `5,000g` + `4 Rare Biome Mats`
  - `Elite Knight → Commander`: `350 Shards` + `18,000g` + `5 Abyss Hearts`
  - **New Shadow XP / Leveling:** shadows deployed in combat gain XP and level `1 → 50` (`+0.8%` DMG/HP per level) — making early extracted bosses worth keeping!

### Track 5 — Infinite Hunter Mastery ("0.001% Feel" After Every Run)
- **Every enemy killed** grants `1`–`15` Mastery XP into a persistent account bar.
- Every Mastery Rank grants **`+1 Mastery Point`** spent on tiny infinite boosts:
  - **Might:** `+0.20% ATK`
  - **Fortitude:** `+0.20% Max HP`
  - **Precision:** `+0.08% CRIT DMG`
  - **Greed:** `+0.05% Drop Luck` & `+0.25% Gold`
- Even a failed dungeon run gives Mastery XP from slain mobs — **zero wasted time**.

### Track 6 — Bestiary / Codex Kill Mastery
- Track kills per `EnemyKind` (`goblin`, `archer`, `brute`, `frostElf`, `boss`).
- Milestones at **`50 / 250 / 1,000 / 3,500 / 10,000`** kills grant **`+0.6%` damage vs that enemy family** + small permanent CP bump (`+3%` total per family!).

---

## 3. Loot Gaining System: Rare, Exciting, Zero Skips

### 3.1 Strict Loot Level Rule
```text
dropLevel = min(playerLevel + 1, gateRank.recommendedMaxLevel)
```
- Stops players from skipping chapters by sneaking one drop from a higher rank.

### 3.2 Rebalanced Drop Odds per Boss / Clear Roll
Each Gate clear gives **`1` guaranteed loot roll** (`2` on `A`/`S`/`RED` + `1` extra roll when defeating the Boss with zero deaths).

| Gate | Common | Uncommon | Rare | Epic | Legendary | Mythic |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`E`** | `68.0%` | `26.0%` | `5.5%` | `0.48%` | `0.02%` | **`0.00%`** |
| **`D`** | `54.0%` | `32.0%` | `12.0%` | `1.9%` | `0.10%` | **`0.00%`** |
| **`C`** | `38.0%` | `36.0%` | `20.0%` | `5.4%` | `0.55%` | **`0.05%`** |
| **`B`** | `24.0%` | `32.0%` | `29.0%` | `12.5%` | `2.30%` | **`0.20%`** |
| **`A`** | `14.0%` | `24.0%` | `32.0%` | `22.5%` | `6.80%` | **`0.70%`** |
| **`S`** | `6.0%` | `14.0%` | `28.0%` | `32.0%` | `17.0%` | **`3.00%`** |
| **`RED`** | `0.0%` | `8.0%` | `20.0%` | `36.0%` | `27.0%` | **`9.00%`** |

> **Why `0.00%` Mythic in `E`/`D`:** Getting a Mythic inside your very first 10 minutes kills the excitement of climbing to `S`/`RED`. Every rarity tier gets its own spotlight chapter!

### 3.3 Item Quality Roll (`80% – 120%`) & Sub-Stat Chase
Every dropped or crafted `GearItem` rolls a **hidden-then-shown Quality %**:
- `80–94%` *(Worn)*: `45%` chance
- `95–104%` *(Standard)*: `38%` chance
- `105–114%` *(Superior)*: `14%` chance
- `115–120%` *(Masterwork)*: `3%` chance

Because Quality multiplies `weaponDamage`, `armorDefense`, and bonus stats, players always have a reason to keep farming a Gate even after owning the right rarity!

### 3.4 Smart Pity / Bad-Luck Protection (Per Gate Rank)
- Separate **per-rank drop pity counter** (never resets on lower tiers):
  - `E/D`: guaranteed **Rare+** every **`12`** clears without one.
  - `C/B`: guaranteed **Epic+** every **`25`** clears without one.
  - `A/S`: guaranteed **Legendary+** every **`40`** clears without one.
  - `RED`: guaranteed **Mythic** every **`60`** clears without one.
- **Fair F2P Guarantee:** Even the unluckiest player reaches full Mythic endgame strictly through persistent play!

### 3.5 Enhancement Curve (`+0 → +30`, No-Break Fair Pity)
- **Stat gain per level:** **`+4.5%`** base power (plus **`+10%` milestone bonus** at `+10`, `+20`, `+30`!).
- **Cost formula:**
  - `goldCost(lv) = round(65 * pow(1.24, lv))`
  - `shardCost(lv) = round(3 * pow(1.22, lv))`
- **Success Chance:**
  - `+1..+5`: `100%`
  - `+6..+10`: `85%`
  - `+11..+15`: `65%`
  - `+16..+20`: `45%`
  - `+21..+25`: `28%`
  - `+26..+30`: `15%`
- **Fail Safety:** Failed tries **never destroy or downgrade** gear; each fail grants **`+8%` pity bonus** on that slot until it succeeds.

### 3.6 Forge Crafting (Earned Endgame Backup, Not Shortcut)
| Rarity | Shards | Gold | Biome Material |
| :---: | :---: | :---: | :--- |
| **`Rare`** | `25` | `600` | `8 Scrap Iron` |
| **`Epic`** | `85` | `2,800` | `10 Venom Gland` or `Frost Crystal` |
| **`Legendary`** | `280` | `11,000` | `14 Demon Ember` |
| **`Mythic`** | `800` | `35,000` | `12 Abyss Heart` |

### 3.7 Economy & Daily Key Pacing
- **`E-Rank`:** always **free** (infinite practice & Mastery/Silver grind).
- **`D–RED` Keys:** regenerated slowly via **Daily System Gift (`+3 Keys`)**, **Daily Trial (`+2 Keys`)**, **Silver→Key craft** (`250 Silver → 1 Key` capped at `3/day`), and occasional Boss key drops (`12%`).
- **Tower Rewards (No Snowball):**
  - `rewardShards = round(3 + min(26, floor * 0.55) + (floor ~/ 5) * 2)`
  - `rewardCrystals = round(10 + min(40, floor * 0.8))`
  - `Abyss Heart` drops strictly from **Floor `25+` bosses**.

---

## 4. Dungeon Duration & Pacing Redesign

To make **every dungeon run feel like a real expedition** (`3.5 – 16 min`):
1. **More Waves:** `E/D = 4`, `C/B = 5`, `A/S = 6`, `RED = 7`.
2. **Higher Mob Density & Staggered Spawns:** `6–10` mobs/wave arriving in **2 staggered pulses** (forces positioning around pillars & smart cooldown timing instead of one-shotting the whole wave in 1 second).
3. **Multi-Phase Bosses:**
   - **Phase 1 (`100–60%` HP):** standard attacks & telegraphs.
   - **Phase 2 (`60–25%` HP):** enrage speed/orb volley + summons `2` mini-adds.
   - **Phase 3 (`<25%` HP):** desperation slams (faster telegraphs, double rewards on flawless dodge!).
4. **Gathering & Side-Chests Inside Gates:** bonus **Treasure Shrines** spawn in wave 3+ rewarding Shards, Silver, and rare materials.

---

## 5. Phased Implementation Roadmap (Zero Wipes, Backward-Compatible Saves)

| Phase | Files Touched | Deliverable |
| :---: | :--- | :--- |
| **P-A (Gates & Duration)** | `enums.dart`, `dungeon_generator.dart`, `simulation.dart`, `gate_select_screen.dart` | Strict **AND** Gate unlock locks, `4–7` waves, exponential HP/DMG scaling, level-relative defense, drop-level cap |
| **P-B (Loot & Forge)** | `item.dart`, `economy.dart`, `simulation.dart`, `forge_panel.dart`, `character_panel.dart` | Tightened rarity mults, `0%` Mythic in `E`/`D`, Quality `%` (`80–120%`), `+30` Enhance w/ fair pity, per-rank drop pity, rebalanced Forge & Tower |
| **P-C (Character Journey)** | `simulation.dart`, `shadow_unit.dart`, `character_panel.dart` | Steep `Lv.0→100` XP curve, `Lv.10`/`Lv.40` Class/Sub-Evo trials, `10`-rank Skill Tree (`60` pts), Shadow leveling & higher evolution costs |
| **P-D (Micro-Progression)** | `simulation.dart`, `codex.dart`, `character_panel.dart`, `quest_panel.dart` | **Hunter Mastery** infinite micro-track + **Bestiary kill ranks** (`+0.6%` dmg/milestone) with **optional backward-compatible v1 save fields** |

---

## 6. Success Metrics (How We Verify It Works)
- **Simulated Progression Tests** (`test/balance_progression_test.dart`):
  - Fresh `Lv.0` Hunter cannot enter `D`/`RED` Gate directly.
  - `E-Rank` Boss cannot be killed in `< 15s` with starter gear.
  - `RED Gate` drops stay `0%` in `E`/`D` and scale smoothly with `dropBonus` + per-rank pity.
  - Enhance `+0 → +30` cost grows exponentially, never destroys gear, and guarantees upgrade via pity.
  - Existing v1 saves load cleanly without data loss.

---

**Master plan complete — zero source code modified yet. Say "start P-A" whenever you want me to implement Phase A first!**
