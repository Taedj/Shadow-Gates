# SHADOW GATES (بوابات الظل) — Full Master Game Design Document & Mathematical Specification

> **Document Version:** `1.0 — Full Scale Blueprint`  
> **Primary Platform:** Mobile-First (**Android & iOS, Landscape 16:9 / 19.5:9 / 20:9**)  
> **Debug / Test Platforms:** **Windows Desktop & Chrome Web** (with `F9` Mobile Frame Preview)  
> **Languages:** **Arabic (Default, RTL)** & **English (LTR)** — instant live toggle  
> **Engine & Architecture:** **Flutter + Pure-Dart Deterministic Core (`lib/core/`)** + Procedural 2.5D Oblique Canvas Renderer (`lib/engine/`) + Authoritative Dart WebSocket Server (`server/`)  
> **Genre:** Large-Scale 2.5D Action MMORPG / Dungeon Crawler / Live-Ops Collection RPG  

---

## Table of Contents
1. [Executive Vision & Core Design Pillars](#1-executive-vision--core-design-pillars)
2. [World Lore, Timeline, Factions & Story Campaign (Acts 0–VI)](#2-world-lore-timeline-factions--story-campaign-acts-0vi)
3. [Complete Character Progression, Classes & Skill Trees](#3-complete-character-progression-classes--skill-trees)
4. [Exact Mathematical Engine (All Game Formulas & Calculations)](#4-exact-mathematical-engine-all-game-formulas--calculations)
5. [World Maps, Biomes, Dungeons & Infinite Abyss Tower](#5-world-maps-biomes-dungeons--infinite-abyss-tower)
6. [Complete Bestiary, Elites & Multi-Phase Boss AI](#6-complete-bestiary-elites--multi-phase-boss-ai)
7. [Equipment, Loot Tables, Affixes, Set Bonuses & Forge Math](#7-equipment-loot-tables-affixes-set-bonuses--forge-math)
8. [Shadow Army System (Extraction, Evolution & AI Squads)](#8-shadow-army-system-extraction-evolution--ai-squads)
9. [Gathering, World Materials & Macro Economy (Faucets & Sinks)](#9-gathering-world-materials--macro-economy-faucets--sinks)
10. [Quest Book, Daily Trials, Retention & Live-Ops Systems](#10-quest-book-daily-trials-retention--live-ops-systems)
11. [Fair Monetization Architecture (Smart Spending, Anti-P2W)](#11-fair-monetization-architecture-smart-spending-anti-p2w)
12. [Screen-by-Screen UI/UX, Thumb Ergonomics & Controls](#12-screen-by-screen-uiux-thumb-ergonomics--controls)
13. [Multiplayer & Authoritative Backend Architecture](#13-multiplayer--authoritative-backend-architecture)
14. [Audio, Haptics, Performance Budgets & Production Roadmap](#14-audio-haptics-performance-budgets--production-roadmap)

---

## 1. Executive Vision & Core Design Pillars

### 1.1 High Concept
**Shadow Gates (بوابات الظل)** is a dark neon-fantasy 2.5D Action MMORPG where every player begins as an unawakened **Lv.0 Zero-Rank Hunter**, awakens a mysterious floating **System**, conquers escalating **Gates (E → S → Red Abyss)**, gathers world resources, extracts fallen bosses into an evolving **Shadow Army (`ARISE` / `انهض`)**, crafts guaranteed high-tier gear, and climbs the **Infinite Abyss Tower**—built on a pure-Dart deterministic simulation ready to expand seamlessly into **Co-op Parties, Guild Raids, and World Bosses**.

### 1.2 The Five Core Pillars
1. **Zero-to-Monarch Fantasy:** Start with `Lv.0`, `0 Silver`, and basic cloth; earn your way to National-Level Monarch leading a glowing army of evolved Shadow Commanders.
2. **Smart Procedural 2.5D Motion:** Layered vector/shader rigs, spring-swaying cloaks, squash-and-stretch impact physics, hit-stop freeze frames, afterimages, and rarity-scaled weapons—tiny download size, instant visual upgrades when swapping gear, silky 60 FPS on mid-range phones.
3. **Fair Play First (Anti-P2W Guarantee):** Every Mythic weapon, Shadow Commander tier, and endgame achievement is **100% earnable free** through high-difficulty Gates, transparent drop rates, and deterministic **Shard Crafting**. Optional spending accelerates convenience (keys, extra pity pulls) and unlocks **Prestige Cosmetics**.
4. **Always Expandable Live-Ops:** New biomes, bosses, classes, set bonuses, events, and story seasons plug into declarative Dart registries without rewriting the engine.
5. **Arabic-First Global Accessibility:** Built from line one with native **RTL Arabic** default and instant **English LTR** switching.

---

## 2. World Lore, Timeline, Factions & Story Campaign (Acts 0–VI)

### 2.1 The Shattered World: *Aethel-Earth (2036)*
- **Year 0 (The First Fracture):** Seven colossal dimensional rifts tore open above major regions. Raw **Mana** flooded Earth, mutating wildlife and rendering conventional weapons useless.
- **Year 2 (The Awakening):** Roughly `0.4%` of humans manifested Mana cores and became **Hunters**, classified from **E-Rank** to **S-Rank**.
- **Year 8 (The Gate Guilds):** The **Dawn Guild** standardized Gate licensing, Silver/Gold conversion, and bounty boards. Rival profiteers formed the **Obsidian Syndicate**.
- **Year 12 (Present Day):** Deep beneath the ruined metro of Sector 4 lies an anomaly known as the **Double Dungeon**. You—**Zero-Rank #4092**—are left behind inside it. On the brink of death, the **Silent System** chooses you as its sole **Vessel**.

### 2.2 The Three Factions
| Faction | Arabic | Ideology | Gameplay Role |
| :--- | :--- | :--- | :--- |
| **The Dawn Guild** | نقابة الفجر | Order, survival, fair licensing | Hub NPCs, Quest Book, Daily Trials, Rank Exams |
| **The Obsidian Syndicate** | اتحاد السبج | Profit, monopolizing rare Gates | Mid-game rival ambushes, future Guild PvP / War |
| **The Silent System** | النظام الصامت | Unknown origin (The Architects) | Leveling, Stat Points, `ARISE`, Penalty/Ascension Trials |

### 2.3 Full Campaign Structure (Expandable Seasons)
| Chapter | Level Band | Title | Unlock / Milestone | Primary Boss |
| :--- | :--- | :--- | :--- | :--- |
| **Prologue** | `Lv.0–1` | *The Double Dungeon* | Movement, Gathering, Dodge Telegraph, **Awaken to Lv.1** | Stone Sentinel |
| **Act I** | `Lv.1–10` | *Ash & Fang* | E/D Gates, Silver Economy, Basic Forge, **First `ARISE`** | Goblin Warchief / Venomfang Alpha |
| **Act II** | `Lv.11–22` | *Mire & Syndicate* | C-Rank Swamp, **Class Awakening Trial**, Rival Ambush | Swamp Tyrant |
| **Act III** | `Lv.23–35` | *White Fracture* | B-Rank Tundra, Frost Hazards, Shadow **Knight** Evolution | Frost Sovereign |
| **Act IV** | `Lv.36–50` | *The Red Citadel* | A-Rank Demon Castle, **Guaranteed Legendary Craft**, Lore Reveal | Baron Vulcan |
| **Act V** | `Lv.51–70` | *Throne of Echoes* | S-Rank Citadel, **Commander** Shadow Tier, **Red Gate: Abyss** | Gate Sovereign (Phase 2) |
| **Act VI** | `Lv.71–100` | *War of the Monarchs* | Co-op Raids, Mythic Sets, **Infinite Abyss Tower (100+)** | Monarch of Ruin |
| **Season 2+** | `Lv.100+` | *Outer Rift Expansion* | Rotating World Bosses, Guild Wars, New Monarch Classes | Seasonal Outer Gods |

---

## 3. Complete Character Progression, Classes & Skill Trees

### 3.1 Core Attributes (5 Primary Stats)
Players gain **`+3` Stat Points per Level** *(+5 starting bonus at Lv.0)* and **`+10` bonus points** at Rank-Up Exams (`Lv.10, 25, 45, 70`).

| Stat | Arabic | Primary Effect per Point | Secondary Synergy |
| :--- | :--- | :--- | :--- |
| **STR** | قوة | `+2.4` Base Attack | `+1.1` Skill Power, knockback force |
| **AGI** | رشاقة | `+0.065` Move Speed (cap `7.6`) | `+0.5%` Crit Chance, dash cooldown feel |
| **VIT** | حيوية | `+14` Max HP | `+0.9` Base Defense |
| **INT** | ذكاء | `+3.6` Skill Power, `+6` Max MP | `+1` Max Shadow slot per `8 INT` |
| **PER** | إدراك | `+2.5%` Crit Damage | `+0.4%` Crit Chance, `+1.5%` Drop Bonus (cap `75%`) |

### 3.2 Playable Classes & Sub-Evolutions (Free Switching in MVP; Small Gold Fee After Lv.30)
| Base Class | Unlock | Signature Bonus | Sub-Evolution A | Sub-Evolution B |
| :--- | :--- | :--- | :--- | :--- |
| **E-Rank Hunter (صياد رتبة E)** | `Lv.0` | Balanced survivor, `+10%` XP gain | — | — |
| **Shadow Assassin (قاتل الظل)** | `Lv.10` | `+12%` Crit Chance, lethal Dash | **Nightblade:** Backstab `+35%` Crit Dmg | **Venom Dancer:** Hits apply Poison DoT |
| **Arcane Breaker (كاسر السحر)** | `Lv.10` | `+30%` Skill Power, faster MP regen | **Frost Weaver:** Skills chill/slow `-35%` | **Abyss Pyromancer:** Skills burn ground |
| **Shadow Monarch (ملك الظلال)** | `Lv.10` | `+2` Max Shadows, `+25%` Shadow Aura | **Legion Commander:** Shadows `+30%` HP/ATK | **Soul Reaper:** Heal `8% HP` on `ARISE` |

### 3.3 Core Active Skills & Frame Data
| Skill | Hotkey (Desktop) | Cooldown | MP Cost | Power Scaling | Properties |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Ruler Slash** | `Space` / `J` | `0.45s` | `0` | `1.15 × ATK` | Cone arc (`120°`, range `2.55m`), hit-stop `25ms`, knockback `4.5` |
| **Shadow Step (Dash)** | `Shift` / `K` | `1.60s` | `12` | — | Speed `3.1×` for `0.20s`, **full I-frames**, afterimage trail |
| **Dagger Storm** | `Q` / `1` | `4.50s` | `25` | `6 × (0.72 × SkillPower)` | Fan of 6 piercing/fast projectiles, range `15m` |
| **Monarch Domain** | `R` / `2` | `9.00s` | `42` | `2.10 × SkillPower` | `360°` AoE slam (`r = 4.1m`), hit-stop `45ms`, heavy knockback `7.5` |
| **ARISE (Extract)** | `E` / `F` | `0.0s` | `0` | Summon AI Unit | Context button within `2.8m` of pulsing violet corpse (`8s` TTL) |
| **HP / MP Potion** | `H` / `M` | `1.0s` | `0` | `+45% HP` / `+60% MP` | Instant burst restore, crafted from `Mana Herb + 30 Silver` |

---

## 4. Exact Mathematical Engine (All Game Formulas & Calculations)

> Every calculation below is implemented directly in `lib/core/` (pure Dart) so the client and authoritative server stay **100% deterministic**.

### 4.1 Level & Experience Curve
- **Current MVP Curve:**
  $$\text{XP}_{\text{next}}(L) = 85 + (L - 1) \times 55$$
- **Full-Scale Endgame Curve (`Lv.1 → Lv.100`):**
  $$\text{XP}_{\text{next}}(L) = \text{round}\big(80 + 45L + 12L^{1.65}\big)$$

| Level `L` | MVP `XP` | Full-Scale `XP` | Cumulative Notes |
| :--- | :--- | :--- | :--- |
| `0 → 1` | `30` (1st fight) | `60` | Awakening Tutorial |
| `1 → 2` | `85` | `137` | 1 E-Rank Gate |
| `10` | `580` | `1,065` | Class Trial |
| `25` | `1,405` | `3,640` | Act III (Ice Elf Tundra) |
| `50` | `2,780` | `9,975` | Act V (Shadow Citadel) |
| `100` | `5,530` | `28,540` | Endgame Monarch |

### 4.2 Derived Hunter Stats
Let total attributes be $S = S_{\text{base}} + S_{\text{gear}}$.

- **Max HP:**
  $$\text{MaxHP} = \big(110 + 18L + 14\cdot\text{VIT}\big) \times M_{\text{set\_hp}}$$
  where $M_{\text{set\_hp}} = 1.20$ if **4pc Epic+** set bonus is active, else `1.0`.
- **Max MP:**
  $$\text{MaxMP} = 60 + 8L + 6\cdot\text{INT}$$
- **MP Regeneration (per second):**
  $$\text{MP}_{\text{regen}} = 5.5 + 0.22\cdot\text{INT}$$
- **Attack (`ATK`):**
  $$\text{ATK} = \big(12 + 2.4\cdot\text{STR} + 2.0L + W_{\text{eff}}\big) \times M_{\text{set\_atk}}$$
  where $M_{\text{set\_atk}} = 1.12$ if **2pc Rare+** set bonus is active, else `1.0`.
- **Skill Power (`SP`):**
  $$\text{SP} = \big(24 + 3.6\cdot\text{INT} + 1.1\cdot\text{STR} + 0.8\cdot W_{\text{eff}}\big) \times M_{\text{class\_skill}}$$
  where $M_{\text{class\_skill}} = 1.30$ for **Arcane Breaker**, else `1.0`.
- **Defense (`DEF`):**
  $$\text{DEF} = 4 + 0.9\cdot\text{VIT} + A_{\text{eff}}$$
- **Move Speed (units/sec):**
  $$\text{Speed} = \text{clamp}(4.4 + 0.065\cdot\text{AGI},\; 4.4,\; 7.6)$$
- **Crit Chance:**
  $$\text{CritChance} = \text{clamp}\big(0.08 + 0.005\cdot\text{AGI} + 0.004\cdot\text{PER} + C_{\text{class}} + C_{\text{set}},\; 0.05,\; 0.85\big)$$
  ($C_{\text{class}} = 0.12$ for Assassin; $C_{\text{set}} = 0.15$ for **4pc Epic+**).
- **Crit Multiplier:**
  $$\text{CritMult} = 1.55 + 0.025\cdot\text{PER}$$
- **Drop Rate Bonus:**
  $$\text{DropBonus} = \text{clamp}(0.015\cdot\text{PER},\; 0.0,\; 0.75)$$
- **Max Active Shadows:**
  $$\text{MaxShadows} = \text{clamp}\big(2 + \lfloor \text{INT}/8 \rfloor + S_{\text{class}} + S_{\text{set}},\; 2,\; 10\big)$$
  ($S_{\text{class}} = 2$ for Monarch; $S_{\text{set}} = 2$ for **6/6 Monarch Set**).

### 4.3 Combat Damage Pipeline (Exact Order)
**Player → Enemy:**
1. $\text{Raw} = \text{SourcePower} \times \text{SkillCoeff}$
2. $\text{IsCrit} = (\text{rng}() < \text{CritChance})$
3. $\text{FinalDmg} = \text{Raw} \times (\text{IsCrit} ? \text{CritMult} : 1.0)$
4. Apply Knockback: $\vec{v} \mathrel{+}= \hat{d} \cdot \text{KB} \cdot (\text{isBoss} ? 0.25 : 1.0)$
5. Trigger Hit-Stop (`25–45ms`), Screen Shake, Damage Popup, Combo `+1` (`3.2s` window).

**Enemy → Player (MVP flat-ratio + Full-Scale asymptotic formula):**
- **If Dashing (`dashTimer > 0`):** Damage = `0` (I-frames!).
- **MVP Mitigation:** $\text{Taken} = \max(2.0,\; \text{Raw} - 0.45\cdot\text{DEF})$
- **Full-Scale Recommended Mitigation (prevents 1-shots & invulnerability):**
  $$\text{Taken} = \max\!\left(1.0,\; \text{Raw} \times \frac{100}{100 + \text{DEF}}\right)$$

### 4.4 Combat Power (`CP`) Score
$$\text{CP} = 40L + 6(\text{STR}+\text{AGI}+\text{VIT}+\text{INT}+\text{PER}) + \sum_{i \in \text{equipped}} \text{ItemCP}_i + 45\cdot N_{\text{shadows}}$$
where per item:
$$\text{ItemCP} = \text{round}\big(8\cdot\Sigma\text{stats} + 5\cdot W_{\text{eff}} + 6\cdot A_{\text{eff}} + 35\cdot\text{rarityIndex}\big)$$

### 4.5 Infinite Abyss Tower Scaling (Floor $F \ge 1$)
- **Enemy Stat Scale:** $S_F = 0.8 + 0.28F$
- **Enemy Count:** $N_F = 3 + \min(6,\; \lfloor F/2 \rfloor)$
- **Boss Floor:** Every $F \bmod 5 = 0$ spawns Gate Sovereign at $1.15 \times S_F$ + guarantees **+1 Abyss Heart**.
- **Floor Rewards:**
  - $\text{Silver} = 45 + 18F$
  - $\text{Gold} = 30 + 12F$
  - $\text{Crystals} = 10 + 3F$
  - $\text{Shadow Shards} = 3 + F$

---

## 5. World Maps, Biomes, Dungeons & Infinite Abyss Tower

| Rank | Biome Name | Arabic | Difficulty Mult | Rec. Lv | Key Cost | Waves | Biome Hazard | Primary Material |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **E** | Goblin Gate | بوابة الغوبلن | `1.00×` | `1` | **Free (0)** | `3` | None (tutorial safe) | Scrap Iron |
| **D** | Spider Cavern | كهف العناكب | `1.45×` | `4` | `1 Key` | `3` | **Web Zones** (`0.58×` move speed) | Venom Gland |
| **C** | Lizardman Swamp | مستنقع الزواحف | `2.00×` | `8` | `1 Key` | `3` | Mud slow / poison pools | Mana Herb |
| **B** | Ice Elf Tundra | تندرا الجان الجليدي | `2.80×` | `14` | `1 Key` | `3` | **Frost Rings** (`8 + 3·rank` dmg / `1.35s`) | Frost Crystal |
| **A** | Demon Castle | قلعة الشياطين | `4.00×` | `22` | `1 Key` | `3` | **Abyssal Fire** (`11 + 3.5·rank` dmg / `0.95s`) | Demon Ember |
| **S** | Shadow Citadel | معقل الظل | `6.00×` | `32` | `1 Key` | `4` | **Abyssal Fire** + twin elites | Abyss Heart |
| **RED** | Red Gate: Abyss | البوابة الحمراء | `8.50×` | `40` | `1 Key` | `4` | **4× Abyssal Fire** + **No Escape** | Abyss Heart |
| **TOWER** | Infinite Abyss Tower | برج الهاوية | `0.8+0.28F` | `Any` | **Free (0)** | `1/floor` | Scales by floor biome | All + Heart every 5F |

---

## 6. Complete Bestiary, Elites & Multi-Phase Boss AI

### 6.1 Base Creature Archetypes
| Creature | Arabic | Base HP | Base DMG | Speed | Radius | Silhouette & AI |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Goblin Stalker** | غوبلن متسلل | `58` | `11` | `2.45` | `0.36` | Crouched nimble raider, pointed ears, melee swarm |
| **Ash Archer** | رامي الرماد | `48` | `14` | `2.10` | `0.36` | Hooded cloak + glowing bow, kites at `5.8m`, fires bolts |
| **Iron Brute** | الوحش الحديدي | `125` | `20` | `1.75` | `0.50` | Heavy armored tank, wide pauldrons, high knockback resist |
| **Frost Lancer** | رمّاح الجليد | `145` | `24` | `2.55` | `0.36` | Tall crystalline silhouette + floating ice spear, fast rush |
| **Gate Sovereign (Boss)** | سيد البوابة | `480` | `34` | `2.05` | `0.72` | Mantled horned titan, `0.25×` KB, multi-phase AI |

### 6.2 Gate Sovereign Boss State Machine
- **Phase 1 (`100% → 50% HP`):** Alternates between:
  - **Pattern A — Ground Slam Telegraph:** `0.78s` expanding red ring (`r = 3.0m`) at player snapshot; `1.35× DMG` + heavy screen shake.
  - **Pattern B/C — Radial Orb Volley:** Fires **7 red orbs** evenly distributed over `360°` at `5.4 m/s`.
- **Phase 2 Enrage (`< 50% HP`):**
  - Triggers pulsing **crimson enrage aura** around the boss + system alert.
  - Slam ring widens (`r = 3.4m`) and charges faster (`0.58s`).
  - Orb volley escalates to **10 violet orbs** at `6.6 m/s`, cooldown drops from `2.15s` to `1.55s`.

---

## 7. Equipment, Loot Tables, Affixes, Set Bonuses & Forge Math

### 7.1 Rarity Multipliers & Published Drop Odds
| Rarity | Arabic | Stat Mult | Common Use | Salvage Shards |
| :--- | :--- | :--- | :--- | :--- |
| **Common** | عادي | `1.00×` | Starter gear / salvage fodder | `1` |
| **Uncommon** | غير شائع | `1.35×` | E–D Gates | `2` |
| **Rare** | نادر | `1.80×` | Unlocks **2pc Set Bonus** | `3` |
| **Epic** | ملحمي | `2.50×` | Pity #10 / Forge guaranteed | `4` |
| **Legendary** | أسطوري | `3.60×` | High-end raids / Forge | `5` |
| **Mythic** | خرافي | `5.20×` | Endgame Sovereign / Forge | `6` |

#### Exact Published Dungeon Drop Odds (before `PER` bonus)
| Gate Rank | Common | Uncommon | Rare | Epic | Legendary | Mythic |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **E** | `55.0%` | `30.0%` | `12.0%` | `2.5%` | `0.45%` | `0.05%` |
| **D** | `42.0%` | `34.0%` | `18.0%` | `4.8%` | `1.00%` | `0.20%` |
| **C** | `28.0%` | `34.0%` | `26.0%` | `9.0%` | `2.50%` | `0.50%` |
| **B** | `18.0%` | `28.0%` | `32.0%` | `16.0%` | `5.00%` | `1.00%` |
| **A** | `10.0%` | `22.0%` | `32.0%` | `24.0%` | `9.50%` | `2.50%` |
| **S** | `5.0%` | `15.0%` | `30.0%` | `30.0%` | `15.0%` | `5.00%` |
| **RED** | `0.0%` | `10.0%` | `25.0%` | `35.0%` | `21.0%` | `9.00%` |

- **`PER` Drop Modifier:** $\text{Roll}_{\text{adj}} = \text{clamp}(\text{rng}() - 0.18\cdot\text{DropBonus},\; 0,\; 0.999)$ (shifts rolls upward toward Mythic/Legendary!).

### 7.2 Gear Slots (6 Active Slots)
`Weapon (سلاح)` • `Armor (درع)` • `Cloak (عباءة)` • `Relic (تميمة)` • `Ring (خاتم)` • `Amulet (قلادة)`

### 7.3 Enhancement & Guaranteed Crafting Formulas
- **Effective Weapon Damage:** $W_{\text{eff}} = W_{\text{base}} \times (1 + 0.14\cdot e)$
- **Effective Armor Defense:** $A_{\text{eff}} = A_{\text{base}} \times (1 + 0.12\cdot e)$
- **Enhance Cost (level $e \to e+1$):**
  - $\text{Gold} = 45 + 35e$
  - $\text{Shadow Shards} = 2 + 2e$
- **Salvage Gold Yield:** $\text{Gold}_{\text{salvage}} = (15 + 8\cdot L_{\text{item}}) \times (\text{rarityIndex} + 1)$
- **Guaranteed Anti-P2W Forge Craft Costs:**
  - **Epic:** `15 Shards + 200 Gold`
  - **Legendary:** `40 Shards + 500 Gold`
  - **Mythic:** `90 Shards + 1200 Gold`
- **Active Set Bonuses:**
  - **2pc Rare+:** `+12% ATK`
  - **4pc Epic+:** `+15% CRIT Chance` & `+20% Max HP`
  - **6/6 Monarch Set (all slots filled):** `+2 Max Active Shadows`

---

## 8. Shadow Army System (Extraction, Evolution & AI Squads)

- **Corpse Spawn Chance on Death:**
  - Normal: `28%` • Brute/Elite: `48%` • Boss: `92%`
- **Extraction Success Chance (`ARISE`):**
  - Normal/Elite: `72%` • Boss: `85%` (corpse TTL: `8.0s`)
- **4 Evolution Tiers:**

| Tier | Arabic | Shard Cost | Abyss Heart Cost | Stat Mult | Visual Aura & Trim |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Soldier** | جندي | `0` | `0` | `1.00×` | Base Violet (`#8B5CF6`) |
| **Knight** | فارس | `10` | `0` | `1.40×` | Glowing Purple Ring (`#A855F7`) |
| **Elite Knight** | فارس نخبة | `25` | `0` | `1.85×` | Cyan-Blue Edge (`#38BDF8`) |
| **Commander** | قائد | `50` | `1` | `2.50×` | **Golden Crown Plume + Aura (`#FACC15`)** |

- **AI Behavior:** Acquires closest enemy; engages at melee range (`0.85s` attack cooldown) with purple slash arcs; when idle, smoothly orbits the Hunter.

---

## 9. Gathering, World Materials & Macro Economy (Faucets & Sinks)

### 9.1 Currencies
| Currency | Arabic | Primary Faucets (Inflow) | Primary Sinks (Outflow) |
| :--- | :--- | :--- | :--- |
| **Silver** | فضة | Mob kills, Gathering nodes, Quests, Tower | Potion brewing (`30S`), **Exchange `100S → 25G`**, basic costs |
| **Gold** | ذهب | Gate clears, Bosses, Salvaging, Silver exchange | Slot Enhancement, Guaranteed Crafting, Respec (late game) |
| **Mana Crystals** | بلورات مانا | First-clears, Bosses, Daily Gift (`+60`), Quests, Tower *(+ optional IAP)* | Gate Keys (`5 for 40C`), Relic Altar (`60C`), Prestige Auras |
| **Shadow Shards** | شظايا الظل | Bulk Salvage, Tower floors (`3+F`) | Gear Enhancement, **Guaranteed Epic/Leg/Mythic Craft**, Shadow Evolution |

### 9.2 World Materials (4 glowing nodes spawn per Gate)
- `Scrap Iron (حديد خردة)` — E-Rank ruins
- `Mana Herb (عشبة مانا)` — C-Rank & secondary node (brews **HP/MP Potions**)
- `Venom Gland (غدة سم)` — D-Rank Spider Cavern
- `Frost Crystal (بلورة صقيع)` — B-Rank Ice Elf Tundra
- `Demon Ember (جمرة شيطان)` — A-Rank Demon Castle
- `Abyss Heart (قلب الهاوية)` — S-Rank, Red Gates & **every 5th Tower floor** (evolves **Commanders**!)

---

## 10. Quest Book, Daily Trials, Retention & Live-Ops Systems

### 10.1 Ordered Quest Book (`Q0.1 → Q3.1`, Implemented)
| Code | Title | Objective | Silver | Gold | Crystals | Keys | XP |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `Q0.1` | Gather Before the Storm | Walk over `2` resource nodes | `60` | `20` | `15` | `1` | `45` |
| `Q0.2` | First Blood | Defeat `5` monsters | `90` | `30` | `20` | `1` | `65` |
| `Q1.1` | The Double Dungeon | Clear `1` Gate | `150` | `60` | `30` | `2` | `90` |
| `Q1.2` | Shape Your Build | Spend `3` Stat Points | `120` | `45` | `25` | `1` | `70` |
| `Q1.3` | Awaken the Dead | Extract `1` Shadow (`ARISE`) | `200` | `80` | `45` | `2` | `120` |
| `Q2.1` | Iron & Will | Craft `1` guaranteed item | `260` | `120` | `50` | `2` | `150` |
| `Q2.2` | Beyond the Ruins | Clear `1` D or C-Rank Gate | `350` | `160` | `70` | `3` | `210` |
| `Q3.1` | Survive the Abyss | Clear `1` Red Gate: Abyss | `700` | `350` | `150` | `4` | `360` |

### 10.2 Planned Live-Ops Retention Loops
- **Daily System Trial (Solo Leveling Penalty/Reward):** Kill `20` foes, gather `3` nodes, clear `1` Gate → Streak rewards (`Day 7` = Legendary Chest!).
- **Weekly Rotating Red Gate Affix:** e.g., *Blood Moon (`+30%` enemy speed, `+50%` Shard drops)* or *Mana Surge (`-40%` skill cooldowns)*.
- **Seasonal Hunter Pass (`120 XP/level`):** Free track for everyone + optional Premium track with extra keys, shards, and seasonal **Aura Skin**.

---

## 11. Fair Monetization Architecture (Smart Spending, Anti-P2W)

| Product | Price Tier (Planned) | What Player Gets | F2P Alternative |
| :--- | :--- | :--- | :--- |
| **Daily Free System Gift** | `$0` | `+3 Keys, +60 Crystals, +150g` | Always free |
| **Starter Hunter Bundle** | `$1.99–$2.99` | Keys + Crystals + Cosmetic Cloak | Earnable in ~3 days of play |
| **Hunter Pass (Seasonal)** | `$4.99–$7.99` | Extra Keys, Shards, Seasonal Aura | Free track gives core progression |
| **Mana Crystal Packs** | `$0.99–$49.99` | Crystals for Keys / Relic Altar / Auras | Earned from Bosses, Quests & Tower |
| **Prestige Auras** | `120–400 C` | **Pure visual flair** (Violet / Crimson / Solar) | Earnable via Crystals grind |

**Pity Guarantee (Relic Altar — `60 Crystals/pull`):**
- Base Pull Odds: `2.5%` Mythic • `8.5%` Legendary • `21%` Epic • `38%` Rare • `30%` Uncommon.
- **Hard Pity #10:** Guaranteed **Epic (`75%`)** or **Legendary (`25%`)**.

---

## 12. Screen-by-Screen UI/UX, Thumb Ergonomics & Controls

- **Mobile Safe-Area Landscape Layout:**
  - **Arena Center (`65%+`):** Always unobstructed; toasts and story cards are slim, translucent, `IgnorePointer` top strips.
  - **Left `42%` Width:** Invisible dynamic floating virtual joystick (`48dp` max radius).
  - **Bottom-Right Curved Thumb Arc:** `SLASH` (`74dp` primary), `DASH` (`56dp`), `STORM/Q` (`54dp`), `DOMAIN/R` (`54dp`), context-sensitive `ARISE` (`62dp`), mini potions `H`/`M` (`40dp`).
- **Desktop / Chrome Debug Controls:**
  - `WASD` / Arrows (Move) • `Space`/`J` (Slash) • `Shift`/`K` (Dash) • `Q`/`1` (Storm) • `R`/`2` (Domain) • `E`/`F` (ARISE) • `H`/`M` (Potions) • `G` (Gates) • `C` (Character) • `B` (Shop) • `Esc` (Pause) • **`F9` (Debug Panel + 19.5:9 Mobile Frame Preview + Hitboxes + Co-op Connect)**.

---

## 13. Multiplayer & Authoritative Backend Architecture

- **Command Envelope (`GameCommand`):** Every player action serializes to compact JSON (`type`, `playerId`, `dx/dy`, `skill`, `gateRank`, `itemId`, `shadowId`, `questId`, `ts`).
- **Transport Abstraction (`GameTransport`):**
  - `LocalLoopbackTransport` — zero-latency offline/single-player.
  - `CoopTransport` (`lib/engine/ws_transport.dart`) — live WebSocket relay syncing peers into `remoteHunters` (already included!).
- **Included Server (`server/coop_server.dart`):** Run with `dart run server/coop_server.dart` (`ws://0.0.0.0:8080/ws`).
- **Next Backend Upgrade Path (Production MMO):**
  1. Server-owned **Rooms / Parties** (`2–4` players per Gate, shared Boss HP).
  2. Persistent cloud database (**Postgres / Serverpod / Nakama**) for accounts, anti-cheat economy validation, and **Global Abyss Tower Leaderboards**.
  3. **Guilds & Weekly World Boss Raids**.

---

## 14. Audio, Haptics, Performance Budgets & Production Roadmap

### 14.1 Performance & Mobile Targets
- **Target FPS:** Locked `60 FPS` on mid-range Android (`API 24+` through `API 36`) & iOS.
- **UI Rebuild Discipline:** Canvas renders via `ValueNotifier<int> frameTick` at `60Hz`, while Flutter HUD overlays throttle to `~15Hz`.
- **Save Persistence:** Auto-save JSON on every meaningful state change (`shadow_gates_save.json` on IO platforms; ready for `SharedPreferences`/Cloud sync).

### 14.2 Audio & Haptics Spec (Next Polish Pass)
- **Haptics (`HapticFeedback`):** `lightImpact` (Slash hit), `mediumImpact` (Crit / Dash), `heavyImpact` (Boss slam / `ARISE!` / Level Up).
- **SFX List:** Sword whoosh, Crit ding, Shadow extract bass drop, Crystal gather chime, Forge hammer clang, Boss roar, Gate warp hum.

### 14.3 Current Implementation Status (Verified!)
- ✅ **Pure-Dart Simulation Core + Command Architecture** (`lib/core/`)
- ✅ **Procedural 2.5D Renderer + Distinct Creature Silhouettes + Biome Visual Themes & Weather + Boss Phase 2** (`lib/engine/`)
- ✅ **In-Dungeon Mini-Radar + Smart Auto-Aim + Smart Auto-Battle AI (`AUTO` / `تلقائي`) + Haptics & SFX Service**
- ✅ **Full Arabic RTL (default) & English LTR Localization** (`lib/core/i18n/app_locale.dart`)
- ✅ **Lv.0 Start, Silver/Gold/Crystals/Shards, Gathering Nodes, Boss Material Drops, Refining & Ordered Quest Book (`Q0.1 → Q3.1`)**
- ✅ **Daily System Trials & 7-Day Streak + 7 Achievements + World Lore & Bestiary Codex**
- ✅ **Shadow Army Extraction + 4-Tier Evolution + HP/MP Potions**
- ✅ **6 Equipment Slots (incl. Ring & Amulet) + Set Bonuses + CP Comparison + Auto-Equip Best + Anti-P2W Guaranteed Forge**
- ✅ **Classes + 6 Sub-Evolutions + Passive Skill Tree (6 Nodes, 0→3) + Stat Respec (Free `<Lv.20`, `100g` `Lv.20+`)**
- ✅ **Weekly Rotating Red Gate Affixes + Hunter Pass Free Rewards Track (Lv.1–5) + Settings Panel**
- ✅ **Infinite Abyss Tower (`bestTowerFloor` saved) + Quick Retry / Next Floor Result Overlay**
- ✅ **Co-op WebSocket Server (`server/coop_server.dart`) with Party Rooms, Shared Boss HP Sync & `/leaderboard` API + Client Integration**
- ✅ **Android Landscape APK verified on `RMX3850` (Android 16) + `connect_phone.bat` auto-connect** *(awaiting your command to push latest build)*
- ✅ **Automated Test Suite:** `flutter analyze` **0 issues**, `flutter test` **35/35 passing** (desktop `1280×720` + mobile `844×390` RTL).

---

*This document is the single source of truth for **Shadow Gates (بوابات الظل)**. Keep it updated whenever new systems, balance curves, biomes, or multiplayer features are added.*
