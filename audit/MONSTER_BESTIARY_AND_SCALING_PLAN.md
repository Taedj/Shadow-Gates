# MONSTER_BESTIARY_AND_SCALING_PLAN.md — Shadow Gates

> **Date:** `2026-12-27`  
> **Scope:** Design plan for **monster variety**, **distinct procedural silhouettes/shapes**, **combat types/archetypes**, **monster levels**, and **balanced difficulty power** across every Gate Rank (`E` → `RED`) and Abyss Tower floor.  
> **Companion Documents:** [PROGRESSION_AND_LOOT_MASTER_PLAN.md](PROGRESSION_AND_LOOT_MASTER_PLAN.md) • [BALANCE_AND_PROGRESSION_STUDY.md](BALANCE_AND_PROGRESSION_STUDY.md)  
> **Status:** Design plan only (**no source code modified yet**).

---

## 1. Current Verified State (`lib/core/models/enums.dart`, `entity.dart`, `procedural_rig.dart`)

- **Only `5` `EnemyKind` values exist today:** `goblin`, `archer`, `brute`, `frostElf`, `boss`.
- **No `level` or `tier` field on `EnemyEntity`:** difficulty comes only from `layout.rank.difficulty` (`1.0 → 8.5`).
- **Identical biome pools:** `_pickEnemyKind()` uses the same `goblin` / `archer` / `brute` mix in `E`, `D`, `C`, `A`, `S`, and `RED` (only adding `frostElf` at `B+`).
- **Shape/visual gap:** All 4 normal mobs have distinct basic Canvas silhouettes, while all 7 named bosses share one mantle-and-horns base (now rank-tinted with halo + crown diamond on `A`/`S`/`RED` from UX Priority 4).

---

## 2. Monster Tier & Level System (Balanced With Campaign Chapters)

Add two pure-Dart fields to `EnemyEntity`:
- **`int level`** — assigned from the Gate/Tower chapter band (with slight wave variance: `+0` in wave 1 up to `+2` on Boss wave).
- **`EnemyTier tier`** — `normal` • `elite` • `miniBoss` • `boss` • `sovereign`.

| Tier | HP Mult | DMG Mult | Size Scale | XP / Loot Mult | Visual Signifier |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **`normal`** | `1.00×` | `1.00×` | `1.00×` | `1.0×` | Base silhouette |
| **`elite`** | `2.60×` | `1.45×` | `1.22×` | `2.8×` | Glowing outer aura ring + **★** marker |
| **`miniBoss`** | `6.50×` | `1.95×` | `1.45×` | `6.0×` | Pulsing colored ground rune + thicker HP bar |
| **`boss`** | `16.0×` | `2.40×` | `1.80×` | `15.0×` | Halo ring, crown/horns, Phase 2 & 3 enrage |
| **`sovereign`** *(RED / Tower 50+)* | `32.0×` | `3.10×` | `2.05×` | `25.0×` | Double rotating rune rings + wing/mantle flare |

### Monster Stat Scaling Formula
```text
finalHp  = kind.baseHp  * gateHpMult(rank)  * tier.hpMult  * (1 + (level - rank.minLv) * 0.045)
finalDmg = kind.baseDmg * gateDmgMult(rank) * tier.dmgMult * (1 + (level - rank.minLv) * 0.032)
```
- Displays a crisp **mini level badge** (`Lv.12`) only on `elite+` mobs and Boss bars so combat stays uncluttered on `844×390` phones.

---

## 3. Combat Archetypes (Types & Counterplay)

| Archetype (`EnemyType`) | Behavior Pattern | Player Counterplay |
| :--- | :--- | :--- |
| **`swarm`** | Low HP, fast rush, surrounds player | AoE `Storm` / kite around pillars |
| **`tank`** | High HP, heavy slow slam, knockback-resistant | `Dash` behind & burst with `Slash` |
| **`ranged`** | Keeps distance, fires projectiles (blocked by pillars `R-12`) | Use pillar cover & close gap with `Dash` |
| **`caster`** | Drops delayed ground AoE telegraphs (poison/frost/fire) | Watch ground rings & dodge i-frames |
| **`assassin`** | Fast lunge telegraph, high crit-like burst | Side-step telegraph then punish |
| **`summoner`** | Periodically spawns 1–2 weak minions until slain | Priority-target first! |
| **`bruiserBoss`** | Multi-phase melee + slam + volley + adds | Full kit management & potions |

---

## 4. Expanded Bestiary: 21 Distinct Monsters + 7 Unique Bosses

Every monster uses a **distinct procedural Canvas shape** in `procedural_rig.dart` (fast on Android, zero heavy sprite sheets required — and fully swappable later).

### `E-Rank` — Goblin Gate (`Lv.1 – 10`, Stone Ruins)
| Monster (EN / AR) | Type | Distinct Shape / Silhouette | Base HP | Base DMG | Speed |
| :--- | :---: | :--- | :---: | :---: | :---: |
| **Goblin Stalker** / غوبلن متسلل | `swarm` | Crouched oval + long pointed ears + short dagger | `110` | `15` | `2.5` |
| **Cave Rat** / جرذ الكهف | `swarm` | Low hunched body + curved tail + twitching whiskers | `75` | `12` | `3.1` |
| **Ash Archer** / رامي الرماد | `ranged` | Hooded cloak + curved ember bow | `95` | `19` | `2.1` |
| **Stone Imp** / عفريت حجري | `caster` | Floating jagged diamond + orbiting pebbles | `135` | `21` | `1.9` |
| **Iron Brute** / الوحش الحديدي | `tank` | Wide boxy shoulders + spiked pauldrons + club | `260` | `26` | `1.7` |
| **Boss: Goblin Warchief** / زعيم الغوبلن | `bruiserBoss` | Horned war-crest + spiked shoulder cape + cleaver | `1,200` | `46` | `2.0` |

### `D-Rank` — Spider Cavern (`Lv.10 – 22`, Venom Webs)
| Monster (EN / AR) | Type | Distinct Shape / Silhouette | Base HP | Base DMG | Speed |
| :--- | :---: | :--- | :---: | :---: | :---: |
| **Web Skitterer** / عنكبوت متسلل | `swarm` | Flat rounded thorax + **6–8 animated spider legs** | `115` | `16` | `3.0` |
| **Spitter Spider** / عنكبوت نافث | `ranged` | Bulging green venom sac + fang mandibles | `125` | `23` | `2.0` |
| **Venom Stalker** / مطارد السم | `assassin` | Sleek elongated body + glowing lime pincers | `165` | `28` | `3.2` |
| **Broodmother** / أمّ العناكب | `summoner` | Large bulbous abdomen + egg-glow dots | `290` | `22` | `1.5` |
| **Boss: Venomfang Alpha** / ألفا ناب السم | `bruiserBoss` | Giant spider abdomen + twin curved fangs + venom crown | `1,320` | `50` | `2.1` |

### `C-Rank` — Lizardman Swamp (`Lv.22 – 36`, Poison Mire)
| Monster (EN / AR) | Type | Distinct Shape / Silhouette | Base HP | Base DMG | Speed |
| :--- | :---: | :--- | :---: | :---: | :---: |
| **Swamp Viper** / أفعى المستنقع | `assassin` | Sinuous **S-curve coiled serpent** + flared hood | `135` | `27` | `2.9` |
| **Lizardman Scout** / كشاف السحالي | `swarm` | Crested reptilian head + sweeping tail + spear | `145` | `20` | `2.6` |
| **Bog Shaman** / شامان المستنقع | `caster` | Tattered tall mask + floating green totem staff | `155` | `29` | `1.9` |
| **Croc Guardian** / حارس التمساح | `tank` | Armored ridged back + wide heavy jaws | `310` | `32` | `1.7` |
| **Boss: Swamp Tyrant** / طاغية المستنقع | `bruiserBoss` | Towering finned lizard-king + jagged halberd + mire aura | `1,450` | `54` | `2.0` |

### `B-Rank` — Ice Elf Tundra (`Lv.36 – 52`, Frozen Peaks)
| Monster (EN / AR) | Type | Distinct Shape / Silhouette | Base HP | Base DMG | Speed |
| :--- | :---: | :--- | :---: | :---: | :---: |
| **Frost Wisp** / طيف الصقيع | `caster` | Floating **6-point ice crystal** + orbiting snowflakes | `130` | `30` | `2.4` |
| **Ice Wolf** / ذئب الجليد | `assassin` | Sleek quadruped lupine silhouette + icy mane | `175` | `31` | `3.3` |
| **Frost Lancer** / رمّاح الجليد | `ranged` | Tall angular elf + long floating ice spear | `210` | `33` | `2.5` |
| **Glacier Golem** / غولم الجليد | `tank` | Massive faceted diamond torso + floating rock fists | `390` | `38` | `1.5` |
| **Boss: Frost Sovereign** / سيد الصقيع | `bruiserBoss` | Tall crowned elf-monarch + dual frost wings + blizzard halo | `1,600` | `58` | `2.2` |

### `A-Rank` — Demon Castle (`Lv.52 – 68`, Hellfire Citadel)
| Monster (EN / AR) | Type | Distinct Shape / Silhouette | Base HP | Base DMG | Speed |
| :--- | :---: | :--- | :---: | :---: | :---: |
| **Ember Imp** / عفريت الجمر | `swarm` | Small winged silhouette + fiery tail tip | `150` | `28` | `3.1` |
| **Hellhound** / كلب الجحيم | `assassin` | Horned canine silhouette + blazing ember spine | `205` | `36` | `3.4` |
| **Ash Cultist** / كاهن الرماد | `summoner` | High-collared robe + floating flame grimoire | `215` | `35` | `2.0` |
| **Flame Knight** / فارس اللهب | `tank` | Broad horned plate armor + glowing magma greatsword | `430` | `42` | `1.8` |
| **Boss: Baron Vulcan** / البارون فولكان | `bruiserBoss` | Broad demon warlord + curved bat wings + magma crown | `1,850` | `64` | `2.1` |

### `S-Rank` & `RED Gate` — Shadow Citadel & Abyss (`Lv.68 – 100+`)
| Monster (EN / AR) | Type | Distinct Shape / Silhouette | Base HP | Base DMG | Speed |
| :--- | :---: | :--- | :---: | :---: | :---: |
| **Abyss Shade** / شبح الهاوية | `assassin` | Drifting **tattered wraith cloak** + twin violet eyes | `230` | `42` | `3.4` |
| **Void Stalker** / مطارد الفراغ | `ranged` | Floating armored orb + **3 rotating void rings** | `260` | `44` | `2.3` |
| **Ruin Colossus** / عملاق الخراب | `tank` | Towering jagged monolith body + glowing fracture core | `540` | `50` | `1.5` |
| **Sovereign Guard** / حارس السيادة | `caster` | Tall knight silhouette + floating rune halberd + halo | `360` | `46` | `2.2` |
| **Boss (`S`): Gate Sovereign** / سيد البوابة | `bruiserBoss` | Regal armored monarch + sweeping violet cloak + rune crown | `2,200` | `70` | `2.3` |
| **Boss (`RED`): Monarch of Ruin** / ملك الخراب | `sovereign` | Massive horned abyssal wings + double crimson rune halos | `2,800` | `82` | `2.4` |

*(Plus reuse biome-matched roaming monsters for **`wilderness_north`**: `Cave Rat`, `Goblin Stalker`, `Ash Archer`, and occasional `Ice Wolf` patrol elites!)*

---

## 5. Balanced Wave Composition Per Gate Rank

| Wave | Composition | Purpose |
| :---: | :--- | :--- |
| **Wave 1** | `swarm` + `ranged` (normal) | Warm-up & positioning |
| **Wave 2** | `swarm` + `tank` + `caster` | Tests cover & crowd control |
| **Wave 3** | `ranged` + `assassin` + `1 elite` | First skill-check spike |
| **Wave 4–5** *(C+)* | Mixed biome squad + `1 miniBoss` or `summoner` | Resource & potion drain |
| **Final Wave** | `2–3` biome guards + **Named Rank Boss** | Climax + guaranteed loot & `ARISE` chance |

---

## 6. Phased Implementation Plan (Clean & Low Risk)

1. **Step M-1 (Data & Level Scaling):** Add `EnemyType`, `EnemyTier`, and `level`/`tier` fields to `EnemyEntity`; keep existing 5 `EnemyKind` enum values intact so saves & shadow references remain 100% backward compatible.
2. **Step M-2 (New Monster Roster & Spawn Tables):** Expand `EnemyKind` with the new biome creatures (starting with `D`/`C`/`B`/`A`/`S`/`RED` signature mobs) and replace `_pickEnemyKind()` with rank-specific biome pools.
3. **Step M-3 (Procedural Shapes):** Add shape builders in `lib/engine/procedural_rig.dart` for `spider` (animated legs), `serpent` (S-curve), `wisp/crystal` (orbiting shards), `quadruped` (wolf/hellhound), `golem/monolith`, `winged imp`, and **distinct boss silhouettes** (`Venomfang Alpha`, `Swamp Tyrant`, `Frost Sovereign`, `Baron Vulcan`, `Monarch of Ruin`).
4. **Step M-4 (Behaviors & Telegraphs):** Wire `caster` delayed AoE ring, `assassin` dash lunge, and `summoner` capped minion spawn (max 2 adds alive) + `elite+` level badges.
5. **Step M-5 (Codex & AR/EN Localization):** Add localized AR/EN names and short lore entries for every new monster in `app_locale.dart` and `codex.dart`, connected to the Bestiary kill ranks from `PROGRESSION_AND_LOOT_MASTER_PLAN.md`.

---

**Plan complete — zero source code modified yet. Say "start P-A" or "start M-1" whenever you want to begin implementing!**
