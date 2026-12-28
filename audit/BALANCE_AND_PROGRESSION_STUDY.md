# BALANCE_AND_PROGRESSION_STUDY.md — Shadow Gates

> **Date:** `2026-12-27`  
> **Scope:** Expert mathematical audit of the **actual current codebase** + full redesign blueprint to turn Shadow Gates into a **long, deeply rewarding RPG adventure** where even tiny (`0.1%` / `0.001%` feel) upgrades matter.  
> **Status:** Study & proposal only (**no gameplay balance code modified yet**).

---

## 1. Diagnosis: Why the Game Currently Feels Short & Too Easy

Verified directly in `lib/core/models/stats.dart`, `item.dart`, `economy.dart`, `shadow_unit.dart`, `enums.dart`, and `lib/core/systems/simulation.dart`:

| # | Root Cause (Verified in Code) | Exact Formula / Value Today | Player Experience Result |
| :---: | :--- | :--- | :--- |
| **B-01** | **Weak Gate Scaling** | `difficulty`: `E=1.0, D=1.45, C=2.0, B=2.8, A=4.0, S=6.0, RED=8.5` | `RED` HP is only `8.5×` `E-Rank` while a single geared player scales `20×–60×`! |
| **B-02** | **No Gate Unlock / Level Lock** | `enterGate()` checks only `gateKeys >= 1` | A **Lv.1** player can enter `RED Gate` immediately and roll **Lv.40 loot** (`max(level, recommendedLevel)`). |
| **B-03** | **Enemy Damage Falls Behind Defense** | `damage = baseDamage * (0.75 + diff * 0.35)` vs `100 / (100 + DEF)` | At `RED` (`diff=8.5`), enemy damage is only `3.73×` base (less than half of HP scaling!). High-rank hits tickle. |
| **B-04** | **Dungeons Are Micro-Length** | `3 waves` (`4` for S/RED), `4–7` mobs/wave, `Boss HP = 480 * diff * 1.15` | Total `E-Rank` HP ≈ `1,800`; `RED` Boss HP is only `4,692` → cleared in **10–25 seconds**. |
| **B-05** | **Cheap Guaranteed Mythic Crafting** | `Mythic` = `90 Shards + 1,200 Gold` (`craftShardCost` / `craftGoldCost`) | Breaks the loot chase! Players craft Mythics long before farming `A`/`S`/`RED` Gates. |
| **B-06** | **Infinite Uncapped Linear Enhance** | `weaponDamage * (1 + enh * 0.14)`, cost `45 + enh*35` Gold & `2 + enh*2` Shards | Zero cap, linear cost, huge `+14%` jump per tap. Players rocket past intended DPS quickly. |
| **B-07** | **Tower Economy Snowball** | `rewardShards = 3 + floor`, `rewardCrystals = 10 + floor * 3` | At Floor 50 you earn **`53` Shards & `160` Crystals per 1-wave floor** — trivializing every other system! |
| **B-08** | **Fast Skill Tree & Class Max-Out** | `+1 skillPoint` **every level** (6 nodes × 3 = `18` pts → maxed at **Lv.17**); Classes/Sub-Evos are free at **Lv.0** | Zero build journey! All class identity and passives unlock in the first session. |
| **B-09** | **No Micro-Progression Tracks** | Only coarse upgrades (`+14%` enhance, `+3` stat pts, `5.2×` Mythic jump) | Players don't feel continuous incremental growth between big milestones. |
| **B-10** | **Loot Drops Scale Too High Too Early** | `GearItem.generate()` uses `mult = rarity.multiplier * (1 + level * 0.08)` with no tier cap | One lucky Epic/Legendary drop makes an entire Gate rank trivial instantly. |

---

## 2. Core Design Philosophy: The "Long Adventure" Curve

1. **Every Gate Rank Is a Real Chapter (Not a 2-Minute Speedbump):**
   - Target clear time: **2.5 – 4.5 minutes** for an appropriately geared Hunter on a standard Gate; **5 – 8 minutes** on `S`/`RED` Boss raids.
   - **Recommended Clear Progression:**
     - **Session 1 (Day 1):** `E-Rank` (Lv.0–8) → craft Uncommon/Rare, extract first Soldier shadows.
     - **Days 2–4:** `D-Rank` (Lv.8–16) → unlock first **Class Evolution (Lv.10)**.
     - **Week 1–2:** `C-Rank` (Lv.16–26) → build 2pc/4pc Rare+ sets, evolve Knights.
     - **Week 2–4:** `B-Rank` (Lv.26–38) → unlock **Sub-Evolution (Lv.25)**, Frost gear.
     - **Month 1–2:** `A-Rank` (Lv.38–52) → chase Epic sets, Elite Knights.
     - **Month 2–4:** `S-Rank` (Lv.52–70) → optimize affixes, Commander shadows, first Legendaries.
     - **Endgame (Month 4+):** `RED Gate` & Abyss Tower `50+` (Lv.70–100+) → Mythic relics & Paragon micro-upgrades.
2. **True "0.001% Feel" (Continuous Micro-Progression):**
   - Big jumps feel rare and celebrated; **tiny persistent gains happen every single run** through **4 stacked micro-layers**:
     1. **Precision Enhancement (`+1` → `+30`):** smooth diminishing gain + milestone bonuses at `+5/+10/+15/+20/+25/+30`.
     2. **Hunter Mastery Rank (Paragon / Resonance):** every kill/clear fills a micro-bar awarding **`+0.25% ATK` / `+0.20% HP` / `+0.10% CRIT DMG`** permanently (even after Lv.100!).
     3. **Bestiary / Codex Completion Bonuses:** each monster kill milestone (`50 / 250 / 1000 / 5000`) gives tiny permanent bonuses (`+0.5%` damage vs that monster family, `+0.1%` drop luck).
     4. **Gear Quality Roll (`80% – 120%`) & Sub-Stat Micro-Refinement:** lets players chase perfect rolls on the *same* sword for weeks!

---

## 3. Proposed Gate Rank Progression & Difficulty Table

Replace flat `1.0 → 8.5` with **exponential chapter scaling** + **soft unlock gates** (Clear previous rank **OR** reach minimum level):

| Gate | Rec Lv | Unlock Gate | HP Mult (Old → **New**) | DMG Mult (Old → **New**) | Waves | Boss HP (Base 1,200) | Target Clear Time |
| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :---: |
| **`E`** | `1–8` | Open | `1.0` → **`1.0`** | `1.10` → **`1.0`** | `4` | **`1,200`** *(was 552)* | `2.0–3.0 min` |
| **`D`** | `9–16` | Clear `E` ×3 or Lv.8 | `1.45` → **`2.6`** | `1.26` → **`1.85`** | `4` | **`3,120`** *(was 800)* | `2.5–3.5 min` |
| **`C`** | `17–26` | Clear `D` ×4 or Lv.16 | `2.0` → **`6.5`** | `1.45` → **`3.4`** | `5` | **`7,800`** *(was 1,104)* | `3.0–4.0 min` |
| **`B`** | `27–38` | Clear `C` ×5 or Lv.26 | `2.8` → **`16.0`** | `1.73` → **`6.0`** | `5` | **`19,200`** *(was 1,546)* | `3.5–4.5 min` |
| **`A`** | `39–52` | Clear `B` ×6 or Lv.38 | `4.0` → **`38.0`** | `2.15` → **`10.5`** | `6` | **`45,600`** *(was 2,208)* | `4.0–5.5 min` |
| **`S`** | `53–70` | Clear `A` ×8 or Lv.52 | `6.0` → **`90.0`** | `2.85` → **`18.5`** | `6` | **`108,000`** *(was 3,312)* | `5.0–7.0 min` |
| **`RED`** | `71+` | Clear `S` ×5 or Lv.70 | `8.5` → **`210.0`** | `3.73` → **`32.0`** | `7` | **`252,000`** *(was 4,692)* | `6.0–9.0 min` |

*Key anti-exploit rule:* **Gear drops are capped to `min(playerLevel + 2, rank.recommendedLevel)`** — so sneaking into a high gate never yields broken endgame gear early.

---

## 4. Enemy & Boss Combat Rebalance

### 4.1 Base Enemy Profiles (`enums.dart`)
| EnemyKind | Base HP (Old → **New**) | Base DMG (Old → **New**) | Role & Counterplay |
| :--- | :---: | :---: | :--- |
| **`goblin`** | `58` → **`120`** | `11` → **`16`** | Fast swarm pressure; rewards AoE `Storm` |
| **`archer`** | `48` → **`95`** | `14` → **`22`** | Kites & uses pillars; punishes ignoring cover (`R-12`) |
| **`brute`** | `125` → **`280`** | `20` → **`28`** | Frontline tank; forces `Dash` flanking |
| **`frostElf`** | `145` → **`310`** | `24` → **`34`** | Elite striker; high threat in `B+` |
| **`boss`** | `480` → **`1,200`** | `34` → **`48`** | Multi-phase raid boss (Phase 2 enrage at `50%`, Phase 3 desperation at `20%`) |

### 4.2 Armor / Defense Mitigation Formula
Current: `reduction = 100 / (100 + DEF)` — scales too hard early, becomes flat late.  
**Proposed (level-relative mitigation):**
```text
mitigation = 1.0 - (DEF / (DEF + 120 + attackerLevel * 18))
```
- Keeps `DEF` valuable at **every** level from Lv.1 to Lv.100 without letting low-level gear negate `RED Gate` bosses!
- Caps max damage reduction at **`78%`** so boss telegraphs always stay dangerous.

---

## 5. Equipment, Rarity & Enhancement Redesign

### 5.1 Rarity Multipliers (Tighter Early, Worthy Late)
| Rarity | Old Mult | **New Mult** | Drop Feel |
| :--- | :---: | :---: | :--- |
| `common` | `1.00×` | **`1.00×`** | Starter / salvage fodder |
| `uncommon` | `1.35×` | **`1.18×`** | Solid E–D upgrade |
| `rare` | `1.80×` | **`1.42×`** | Core D–B build piece |
| `epic` | `2.50×` | **`1.78×`** | Chase piece for B–A |
| `legendary` | `3.60×` | **`2.30×`** | Major milestone (S+) |
| `mythic` | `5.20×` | **`3.10×`** | True endgame relic (`RED` / high Tower) |

*Why:* Cutting `Mythic` from `5.2×` to `3.1×` (while still feeling huge!) stops a single drop from invalidating 30 levels of stats, skill nodes, sets, and mastery!

### 5.2 Smooth Micro-Enhancement Curve (`+0` → `+30` Max)
Instead of flat `+14%` forever with cheap linear cost:
- **Stat gain per level:** **`+4.5%`** base weapons/armor (with **`+10%` milestone spark** at `+10`, `+20`, `+30`!).
- **Exponential cost curve:**
  - `goldCost(lv) = round(65 * pow(1.24, lv))`
  - `shardCost(lv) = round(3 * pow(1.22, lv))`
  - `successChance(lv)`: `100%` (`+1..+5`), `85%` (`+6..+10`), `65%` (`+11..+15`), `45%` (`+16..+20`), `28%` (`+21..+25`), `15%` (`+26..+30`).
  - **Fair Pity (No Destroying Gear!):** Failed attempts **never** downgrade or destroy your item — instead they add **`+8%` pity bonus** to the next attempt until guaranteed!

### 5.3 Guaranteed Forge Crafting Costs (Stop Skipping Progression)
| Rarity | Old Shards / Gold | **New Shards / Gold / Gate Material** |
| :--- | :---: | :--- |
| **`Epic`** | `15 Sh` / `200g` | **`60 Sh` / `1,800g` / `6 Venom or Frost`** |
| **`Legendary`** | `40 Sh` / `500g` | **`220 Sh` / `8,500g` / `10 Demon Ember`** |
| **`Mythic`** | `90 Sh` / `1,200g` | **`650 Sh` / `28,000g` / `8 Abyss Heart`** |

---

## 6. XP Curve, Class Unlocks & Skill Tree Pacing

### 6.1 XP Curve (`Lv.0` → `Lv.100`)
- **Current:** `80 + 45*L + 12*L^1.65` (way too fast after Lv.10).
- **Proposed:**
  ```text
  xpToNext(L) = L == 0 ? 120 : round(140 + 75 * L + 28 * pow(L, 2.05))
  ```
- **Kill XP penalty/bonus by level gap:**
  - Fighting gates **`> 8 levels` below** you gives reduced XP (`0.35×`) so players move forward.
  - Fighting **recommended-level** gates gives **`1.0×`**.
  - Defeating higher-rank content gives **`1.15×`** (capped so carries don't break pacing).

### 6.2 Class & Skill Tree Journey
- **Class Evolution (`assassin` / `battlemage` / `monarch`):** locked until **`Lv.10`** (after clearing `E-Rank` ×3).
- **Sub-Evolution:** locked until **`Lv.25`** (after clearing `C-Rank` ×3).
- **Skill Points:** grant **`+1 skillPoint` every `2` levels** (instead of every level) and raise max rank per `SkillNode` from **`3` → `10`** with smaller per-rank steps (`+2.5%` ATK, `+1.5%` Move Speed, `+3%` HP, `+3%` Skill Power, `+0.5%` Drop Luck — **60 total ranks**!). Every point visibly nudges CP!

---

## 7. Economy & Tower Anti-Snowball

- **Tower Rewards (diminishing curve instead of infinite linear):**
  - `rewardShards(floor) = round(4 + min(30, floor * 0.65) + floor ~/ 5 * 2)`
  - `rewardCrystals(floor) = round(12 + min(45, floor * 0.9))`
  - **Boss every 5th floor** drops rare crafting material (`Abyss Heart` only from Floor `25+`!).
- **Silver / Gold Sink Balance:**
  - Keep **Silver** as early crafting/potions/refining currency (`100 Silver → 15 Gold`, down from `25`).
  - Make **Shadow Shards** + **Biome Materials** the true long-term progression currencies.

---

## 8. Four New Micro-Progression Systems ("0.001% Feel")

1. **Hunter Mastery (Paragon Track, unlocked Lv.1+):** every enemy killed grants Mastery XP into 4 tiny infinite tracks (`+0.2% ATK`, `+0.2% HP`, `+0.1% DEF`, `+0.05% CRIT DMG` per rank).
2. **Bestiary Kill Ranks (using existing `CodexEntry`):** tracking kills per `EnemyKind` grants **`+0.5%` dmg vs that enemy** at `50 / 200 / 750 / 2500 / 10000` kills.
3. **Gear Quality Roll (`80% – 120%`):** shown in the Paper-Doll inspector strip (e.g., `Q: 114%`), giving players a reason to hunt better copies of the *same* Epic/Legendary item.
4. **Daily/Weekly Gate Lockouts & Soft Caps:** keep E-Rank free for infinite practice/farming, while high-rank Gates reward **bonus first-clear chests** daily.

---

## 9. Phased Implementation Plan (Safe & Test-Verified)

Do **not** change everything in one giant commit. Roll out in 4 clean, testable phases:

| Phase | Scope | Impact | Risk |
| :---: | :--- | :--- | :---: |
| **Phase 1** | **Gate Unlock Locks, Level-Relative Defense, & Enemy/Wave Scaling** (`enums.dart`, `simulation.dart`, `dungeon_generator.dart`) | Immediately fixes "rush RED Gate at Lv.1" and "15-second dungeons" | Low–Med |
| **Phase 2** | **Gear Rarity Tightening, `+30` Enhance Curve w/ Fair Pity, Forge Costs & Tower Anti-Snowball** (`item.dart`, `simulation.dart`, `forge_panel.dart`) | Fixes "instant Mythic" and infinite Tower economy | Med |
| **Phase 3** | **XP Curve, Class/Sub-Evo Level Gates (`Lv.10`/`Lv.25`), 10-Rank Skill Tree** (`simulation.dart`, `character_panel.dart`) | Turns build progression into a multi-week adventure | Med |
| **Phase 4** | **Micro-Progression ("0.001% Feel"):** Hunter Mastery, Bestiary kill bonuses, Gear Quality `%` (`save_store` backward-compatible optional fields) | Gives players a tangible upgrade on almost every single run | Low |

---

## 10. Decisions Needed Before Implementing Phase 1

1. **Gate Unlock Rule:** Prefer **Clear count OR Level** (e.g., `D` unlocks at `E ×3` **OR** `Lv.8`), or **strict sequential clear only**?
2. **Enhancement Failure:** Confirm **Fair Pity** (no item break/downgrade, failed tries add `+8%` pity chance), OR 100% success with higher costs?
3. **Existing High-Level Saves:** Should Phase 1 preserve existing player levels/gear as-is (recommended — zero wipe, just re-scaled combat), or add a balance reset notice?
4. **Target Adventure Pace:** **Medium-Long** (`2–4 min` Gates, weeks to `S/RED`) as tabled above, or even **Hardcore Long** (`5–10 min` Gates, months to `RED`)?

---

**Study complete. No balance code has been changed yet. Confirm your preferences above and I'll start Phase 1 cleanly!**
