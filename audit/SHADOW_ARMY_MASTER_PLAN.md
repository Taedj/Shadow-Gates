# SHADOW_ARMY_MASTER_PLAN.md — Shadow Gates (بوابات الظل)

> **Date:** `2026-12-27`  
> **Scope:** Deep technical review, bug diagnosis, combat aggro design, mana economy, shadow classes/variants/naming, boss extraction, `ARISE` failure-rate study, and phased rollout plan for the **Shadow Army** system.  
> **Status:** Design & audit plan only (**no source code modified yet**).

---

## 1. Verified Bugs in the Current Implementation

Inspecting [shadow_unit.dart](file:///d:/work/Dev/Game/lib/core/models/shadow_unit.dart), [simulation.dart](file:///d:/work/Dev/Game/lib/core/systems/simulation.dart), and [procedural_rig.dart](file:///d:/work/Dev/Game/lib/engine/procedural_rig.dart) confirms **5 root causes**:

| # | Bug Reported | Exact Root Cause in Code |
| :---: | :--- | :--- |
| **1** | **Shadows remain stuck in the Hub after battle** | `returnToHub()` ([simulation.dart:881-897](file:///d:/work/Dev/Game/lib/core/systems/simulation.dart#L881-L897)) clears `enemies`, `corpses`, `projectiles`, `telegraphs`, and `hazards`, **but never dismisses `shadows`**. `_updateShadows(dt)` only runs in `GamePhase.inDungeon`, so shadows freeze in place in `city_main`. |
| **2** | **Monsters never attack Shadows** | `_updateEnemies(dt)` ([simulation.dart:1797-1860](file:///d:/work/Dev/Game/lib/core/systems/simulation.dart#L1797-L1860)) always aims at `(playerX, playerY)` and only calls `_damagePlayer(...)`. There is no `aggroShadowId` / threat target on `EnemyEntity`. |
| **3** | **Shadows are immortal (HP never drops)** | `ShadowUnit` already has `hp`, `maxHp`, `alive`, and `flashTimer` ([shadow_unit.dart:44-69](file:///d:/work/Dev/Game/lib/core/models/shadow_unit.dart#L44-L69)), **but nothing ever subtracts HP**, removes dead shadows, or renders a shadow health bar in `drawShadowUnit()`. |
| **4** | **Owned Roster vs. Active Summons are merged** | One `shadows` list acts as both your permanent collection and the units currently on the battlefield. You cannot dismiss them in the Hub, pay mana to summon them, or revive fallen shadows. |
| **5** | **Identical AI & generic names** | `_tryArise()` gives only 2 names (`shadow_soldier` / `shadow_echo`). Every shadow uses the same melee chase + `0.85s` slash loop regardless of `sourceKind` (`goblin`, `archer`, `spider`, `wisp`, `golem`, `wraith`, `boss`). |

---

## 2. Core Architecture Fix: **Owned Roster ≠ Deployed Army**

Split `shadows` cleanly into two concepts (100% backward compatible with v1 saves):

- **Permanent Roster (`shadows` — saved):** All shadows you have extracted, with their `id`, `name`, `sourceKind`, `rank`, `tier`, `shadowLevel (1..50)`, `shadowXp`, and `cooldown` / `reviveTimer`.
- **Deployed Field Army (`activeShadowIds` — runtime only, NEVER saved):** Which roster shadows are currently standing on the battlefield, with live `hp` and position.
- **Hub Rule:** Entering `city_main` (`returnToHub()`) **automatically recalls all deployed shadows** cleanly back into the player's shadow with a dissolve burst (zero stuck sprites in the Hub). Inside `wilderness_north`, Dungeons, and Abyss Tower, you can deploy them!

---

## 3. Shadow Combat AI & Monster Aggro Rule (Your Exact Request)

### Specific Shadow Aggro
Add two lightweight runtime fields on `EnemyEntity`:
- `String? aggroShadowId`
- `double aggroTimer = 0`

**Rule:**
1. When a **Shadow** hits a monster (`s` → `e`), set `e.aggroShadowId = s.id` and `e.aggroTimer = 4.5s`.
2. **Monster target priority in `_updateEnemies()`:**
   - If `e.aggroShadowId` points to an **alive, deployed shadow** within `12m` and `e.aggroTimer > 0` → the monster turns and attacks **that specific shadow** (melee, ranged projectile, or slam telegraph!).
   - Otherwise → attack the **player** normally.
3. **Tank Shadow Bonus:** `brute` / `golem` / `boss` shadows have a **Taunt** passive (`aggroTimer = 7.0s` + slightly higher threat).
4. **Shadow Death & Recovery:**
   - Add `_damageShadow(ShadowUnit s, double rawDmg)` applying shadow defense + white flash + floating damage number.
   - Draw a crisp **mini violet HP bar** above damaged shadows (only when `hp < maxHp` so the screen stays clean).
   - When `s.hp <= 0`: shadow dissolves in purple smoke, is removed from `activeShadowIds`, clears any monster's `aggroShadowId`, and enters a **`reviveCooldown`** (`15s` normal, `30s` Boss) — or can be re-summoned early for `1.5×` mana!

---

## 4. Parallel Shadow Archetypes, Stats & Naming

Every extracted monster becomes a **parallel Shadow** with distinct **Role**, **Attack Style**, **Stats**, and **Generated Title** (AR + EN):

| Source Monster (`EnemyKind`) | Shadow Role | Attack Behavior | Base HP | Base DMG | ATK CD | Speed | DEF % | Example Shadow Name (EN / AR) |
| :--- | :---: | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **`goblin`** | Skirmisher | Fast melee slash | `90` | `12` | `0.70s` | `4.8` | `5%` | *Vex / فيكس* |
| **`archer`** | Ranger | Fires violet shadow arrows (`7m`) | `72` | `15` | `1.35s` | `4.0` | `4%` | *Cinder / رماد* |
| **`brute`** | Vanguard Tank | Heavy slam + **7s Taunt** | `190` | `17` | `1.25s` | `3.4` | `20%` | *Grimrock / الصخر* |
| **`spider`** | Poison Swarm | Rapid bite + minor DoT | `82` | `13` | `0.62s` | `5.2` | `6%` | *Silkfang / ناب الحرير* |
| **`serpent`** | Assassin | Fast dash lunge crit (`1.3×`) | `98` | `20` | `0.95s` | `5.1` | `8%` | *Viperis / أفعوان* |
| **`frostElf`** | Frost Lancer | Piercing ice spear (`6m`) | `130` | `22` | `1.15s` | `4.2` | `10%` | *Glacian / صقيع* |
| **`wisp`** | Arcane Support | Homing bolts + **tiny MP regen** | `76` | `16` | `1.45s` | `4.1` | `5%` | *Luma / طيف* |
| **`wolf`** | Pack Hunter | Fast flank bite + bleed | `118` | `21` | `0.72s` | `5.6` | `8%` | *Fenrir / فنرير* |
| **`golem`** | Juggernaut | AoE stone stomp + **high Taunt** | `265` | `25` | `1.55s` | `3.0` | `28%` | *Obsid / أوبسيديان* |
| **`wraith`** | Dark Mage | Void orb + weakens target DMG `-10%` | `112` | `26` | `1.50s` | `4.2` | `10%` | *Nyx / نيكس* |
| **`boss`** | **Shadow Sovereign** | Heavy cleave + AoE shockwave + **Taunt** | `340` | `38` | `1.10s` | `4.1` | `24%` | *Igris / إيغريس · Beru / بيرو · Iron / آيرون* |

*(Plus players can **rename** any extracted shadow in the Character → Shadows panel!)*

---

## 5. Balanced Progression: Extraction → `Lv.50` / `Commander`

Multiply base shadow stats by:
```text
finalStat = baseStat
          * (1 + rank.index * 0.18)          // Gate Rank caught (E=1.0x .. RED=2.08x)
          * tier.statMultiplier              // Soldier 1.0 | Knight 1.4 | Elite 1.85 | Commander 2.5
          * (1 + (shadowLevel - 1) * 0.015)  // Lv.1..50 (+73.5% at Lv.50!)
```
- **XP Sharing:** Deployed, alive shadows earn **35% of enemy kill XP** (capped so idle shadows don't outlevel the player).
- **Tier Evolution Gates:** `Knight` (`Lv.10`, `35` Shards) → `Elite Knight` (`Lv.25`, `120` Shards) → `Commander` (`Lv.40`, `350` Shards + `5` Abyss Hearts).
- **Power Check:** An `E-Rank` Goblin Soldier (`Lv.1`) helps slightly (~10% of hunter DPS). A `RED-Rank` Boss Commander (`Lv.50`) feels like a true **Shadow General** tanking hits and dealing ~35–45% of hunter DPS — **never** playing the game automatically while you AFK.

---

## 6. Smart Single **`ARISE`** Button + Mana Economy

Use the **exact same `ARISE` button** with intelligent priority (zero extra clutter on your mobile HUD):

| Condition | **Short Tap (`ARISE`)** | **Long Press (`ARISE`)** |
| :--- | :--- | :--- |
| **Extractable corpse within `3.2m`** | **Extract (`ARISE!`)** that corpse *(shows `%` chance ring)* | Extract nearest corpse |
| **No corpse nearby + undeployed shadows exist** | **Summon 1 shadow** (next ready slot) | **SUMMON ALL** up to `maxShadows` & available MP |
| **All slots already deployed** | **Recall / Dismiss** lowest-HP shadow (refunds 30% MP) | **Recall ALL** (refunds 30% remaining-HP MP) |

*(And inside `Character → Shadows`, each shadow card gets a **Summon / Recall** toggle button so you can pick a **specific** shadow like your Golem Tank or Boss anytime!)*

### Mana Cost Table (Rebalanced Around `maxMp` + Passive Regen)
| Action | Mana Cost | Discount / Perk |
| :--- | :---: | :--- |
| **Extract Attempt (`ARISE!` corpse)** | **`15 MP`** *(normal)* / **`35 MP`** *(Boss)* | **No MP refunded on failure** (creates tension!) |
| **Summon 1 Normal Shadow** | **`18 MP`** *(+4 MP per Tier above Soldier)* | `Soul Reaper` sub-evo: **`-20%` cost** |
| **Summon 1 Boss Shadow** | **`45 MP`** *(+8 MP per Tier)* | `Legion Commander`: **`-20%` cost** |
| **Summon ALL** | **`85%` of total individual cost** | **15% bundle discount!** Automatically skips shadows you can't afford |
| **Re-summon a fallen shadow (on cooldown)** | **`1.5×` normal summon MP** | Instant tactical clutch revive |
| **Passive Upkeep** *(optional, recommended: soft)* | **`0 MP/s` while idle, `0.6 MP/s` per active Boss** | Keeps player choosing *when* to deploy Bosses |

---

## 7. `ARISE` Extraction & Failure-Rate Study (Solo Leveling Feel!)

Current code uses a flat `0.72` (normal) / `0.85` (boss) with **only 1 attempt** — too predictable and zero drama.

### Proposed **3-Attempt Extraction System**
Every extractable corpse stays for **`10s`** and allows up to **3 `ARISE` attempts** (`Attempts Left: 3/3`):

| Enemy Tier / Rank | Attempt 1 | Attempt 2 | Attempt 3 | Total Success (if all 3 tried) |
| :--- | :---: | :---: | :---: | :---: |
| **Normal Mob (`E`–`D`)** | `45%` | `55%` | `65%` | **`89.3%`** |
| **Normal Mob (`C`–`A`)** | `35%` | `45%` | `55%` | **`83.9%`** |
| **Normal Mob (`S`–`RED`)** | `25%` | `35%` | `45%` | **`73.2%`** |
| **Elite / Mini-Boss** | `20%` | `30%` | `40%` | **`66.4%`** |
| **Rank Boss (`E`–`A`)** | `15%` | `25%` | `35%` | **`58.6%`** |
| **Sovereign Boss (`S`–`RED`)** | `10%` | `18%` | `28%` | **`46.9%`** |

*(Each failed attempt shakes the screen, plays a dark echo crack, burns MP, and leaves a dramatic `FAILED (2 left)` floating text — on the 3rd failure, the shadow dissolves forever into ash!)*

### Fair Modifiers (Player Feels Smarter & Stronger)
- **Stat bonus (`INT` / `Monarch Will`):** `+0.25%` per `INT` point and `+2.0%` per `Monarch Will` rank (capped at **`+25%`** total bonus).
- **Level gap penalty:** Trying to extract a Boss **`>10 levels`** above you cuts chance by **`-3%` per extra level** (min `5%`).
- **Boss Pity Token (`Shadow Essence`):** Every failed Boss extraction drops **+1 Shadow Essence**; spend `3` Essence to boost your next Boss `ARISE` attempt by **`+25%`**!

---

## 8. Creative Bonus Ideas to Make Shadows Feel Amazing

1. **Shadow Formation Toggle** *(in Shadows panel)*: **`Balanced`** (auto), **`Guard`** (stay close & intercept attackers), **`Hunt`** (chase lowest-HP/ranged foes first).
2. **Synergy Buffs**: Deploying **2+ shadows of the same Gate Rank or Archetype** grants a tiny aura bonus (e.g. `2 Tanks`: `+8% DEF`; `2 Assassins`: `+6% Crit DMG`; `Boss + 2 Soldiers`: `+10% Shadow ATK`).
3. **Named Boss Echoes**: Extracting each Rank Boss (`Goblin Warchief`, `Venomfang Alpha`, `Swamp Tyrant`, `Frost Sovereign`, `Baron Vulcan`, `Gate Sovereign`, `Monarch of Ruin`) awards a **unique legendary title & badge** in the Codex.
4. **Shadow Swap / Dismiss**: Let players dismiss weak old `E-Rank` shadows for **Shadow Shards** (`+5` to `+25` shards based on rank & level) to free roster slots.

---

## 9. Recommended Implementation Sequence (Safe, Incremental)

| Phase | Changes | Risk |
| :---: | :--- | :---: |
| **Phase S-1** *(Bug Fixes First)* | Split permanent roster vs `activeShadowIds`; **recall all shadows in `returnToHub()`**; add `aggroShadowId`/`aggroTimer` on `EnemyEntity`; add `_damageShadow()`, shadow death/revive timer, and mini HP bar in `procedural_rig.dart`. | Low |
| **Phase S-2** *(Mana & `ARISE` Rework)* | Wire single `ARISE` button (Extract → Summon 1 → Recall; Long Press = Summon All); add 3-attempt extraction with failure rates, MP costs, and Boss Essence pity. | Low |
| **Phase S-3** *(Archetypes & Naming)* | Add role-specific AI (ranged, tank taunt, assassin lunge, wisp/wraith bolts) and generated AR/EN parallel names + rename support in `CharacterPanel → Shadows`. | Medium |
| **Phase S-4** *(Synergies & Polish)* | Add Formation toggle (`Guard`/`Balanced`/`Hunt`), Synergy badges, Boss Echo titles, and Dismiss-for-Shards. | Low |

**No source code was modified in this review.** Say **"start S-1"** whenever you want to begin fixing the stuck-in-hub, monster-aggro, and shadow-HP bugs first!
