# 02 — Classes, Stats, Formulas & Skills

**Solo P5 · Unit-Tested** · The private S and Red trials target levels 68 and 85. Exit A and report to Nura or finish False Patrol. Exit S and report to Ilyas or finish Three Signals. Each report shares the corresponding camp’s XP receipt. The Red credential covers both repeat clears and Tower floor 30. Veteran access still accepts 25 S clears plus floor 30 and level 85 at default settings. [Journeys and rollback](../test/regional_campaign_test.dart)

**Solo P4 · Unit-Tested** · Exiting a mapped dungeon and completing its assigned camp with all clues can replace the previous rank’s repeat clears. Either order counts. D, C, B and A still require levels 10, 22, 36 and 52 in the fixture. C requires a class and A a sub-evolution. Award up to the configured XP once, capped at the missing XP for that level. A multi-level award grants all points with one level-up cue. [Fresh journeys](../test/regional_campaign_test.dart)

**Solo P3 and first P4 region · Unit-Tested** · Guide quotes and physical admission use the same rank requirements. C needs a class and A needs a sub-evolution. The forest tests start with a qualified hunter. Leveling pace and combat balance through C are `Pending`. [Tests](../test/roaming_gates_test.dart)

**Solo P2 · Unit-Tested** · Inside a mapped Gate the hunter steers between encounters. Auto-Battle engages during fights. Clearing a room heals 14% of maximum HP up to the cap. Reaching the checkpoint refills HP and MP. The mapped fight pauses while the route map is open or the app is inactive. [Combat and route](../lib/core/systems/dungeon_route.dart)

**Solo P1 · Unit-Tested** · Overworld attacks use the hunter's existing skill bindings and class stats. A solid or active no-combat zone blocks melee, bursts and projectile paths. Manual movement can approach a bell while Auto-Battle and deployed Shadows wait for the pack to engage. [Combat tests](../test/camp_combat_test.dart)

**Build 16 · Classes & gear** · Add a bilingual class based on Assassin, Battlemage or Monarch. It inherits that class's combat, artwork and rank limits. Choose a level from 10 to 200 and an attack bonus of 0–100%. The Character panel lists the name, unlock level and bonus. A missing or incompatible design falls back to the saved base class. Reinstating the same ID and base restores the bonus at the required level. [Catalog fixture](../test/fixtures/engine/designs.json)

**Build 16 · Skill tree** · Each node can require a rank in an earlier node for purchases. Each class can override the shared rank cap from 1 to 50. Switching class preserves earned ranks. Attack bindings accept frontal strike, six projectiles, area burst or self-heal. Healing scales with skill power and stops at maximum health. The bound button supplies the mana cost and cooldown. Dash retains its movement handler.

**Build 16 · Skill bindings** · Bind an authored skill to Slash, Dash, Storm or Domain. Original costs, input actions and class modifiers apply. Slash damage uses attack, Storm uses skill power per dagger and Domain uses skill power before the existing evolution modifier. Damage accepts 0–2000%. Range accepts 0.5–25 world units. Dash moves over 0.2 seconds subject to collision. Storm range measures travel after launch. Bound effects, animation and sound use the supplied slot, state and cue. Unbound legacy built-ins retain cooldown overrides. Monarch Will adds one slot every three ranks. [Example](../test/fixtures/engine/gameplay.json)

> **Source files:** `lib/core/models/enums.dart`, `lib/core/models/stats.dart`, `lib/core/systems/simulation.dart`

---

## 1. Starting State & Leveling
- **Starting Level:** `0` (`Lv.0` — unawakened)
- **Starting Base Stats:** `STR: 10`, `AGI: 10`, `VIT: 10`, `INT: 10`, `PER: 10`
- **Starting Unspent Points:** `statPoints = 5`, `skillPoints = 1`
- **On Level Up:**
  - `level += 1`
  - `statPoints += 3`
  - `skillPoints += 1`
  - Full restore of `HP` & `MP` + cyan burst + `LEVEL UP!` floating text
- **XP Curve (`xpToNextLevel`):**
  - When `level == 0`: **`60 XP`**
  - When `level >= 1`: **`round(80 + 45 * level + 12 * level^1.65)`**

---

## 2. Derived Stats Formulas (`DerivedStats.compute` + modifiers)
Let $S = S_{\text{base}} + S_{\text{gear}}$.

| Stat | Exact Code Formula | Clamps / Caps |
| :--- | :--- | :--- |
| `maxHp` | `(110 + 18*L + 14*VIT) * (epicPlus>=4 ? 1.2 : 1.0) * (1 + ironVitalityRank*vitPer) * (1 + masteryHpBonus)` | Default `vitPer = 0.03` |
| `maxMp` | `60 + 8*L + 6*INT` | — |
| `mpRegen / sec` | `5.5 + 0.22*baseINT` | — |
| `attack` | `(12 + 2.4*STR + 2.0*L + weaponEffDmg) * (rarePlus>=2 ? 1.12 : 1.0) * (1 + bladeMasteryRank*bladePer) * (1 + masteryAttackBonus)` | Default `bladePer = 0.025` |
| `skillPower` | `(24 + 3.6*INT + 1.1*STR + 0.8*weaponEffDmg) * classSkill * subFrost * (1 + arcaneSurgeRank*arcPer)` | Default `arcPer = 0.03`, `classSkill = 1.3` (battlemage), `subFrost = 1.2` (frostWeaver) |
| `defense` | `4 + 0.9*VIT + armorEffDef` | — |
| `moveSpeed` | `(4.4 + 0.065*AGI) * (1 + shadowSwiftnessRank*swiftPer)` | Default `swiftPer = 0.015`. Base `4.4..7.6`, final `4.4..9.2` before map speed |
| `critChance` | `0.08 + 0.005*AGI + 0.004*PER + classCrit + (epicPlus>=4 ? 0.15 : 0.0)` | Base `0.05..0.72`, final `0.05..0.85` (`classCrit = 0.12` assassin) |
| `critMultiplier` | `1.55 + 0.025*PER + (sub == nightblade ? 0.35 : 0.0)` | — |
| `dropBonus` | `(0.015*PER) + (fortuneEyeRank*fortPer)` | Default `fortPer = 0.012`. Base `0..0.75`, final `0..0.90` |
| `maxShadows` | `2 + (INT ~/ 8) + classShadows + (equipped.length>=6 ? 2 : 0) + (monarchWillRank ~/ 3)` | Base `2..8`, final `2..12` (`classShadows = 2` monarch) |

### Combat Power (`powerScore`)
```text
powerScore = (level * 40) + ((str + agi + vit + intl + per) * 6) + sum(equippedItem.powerScore) + (shadows.length * 45)
```

### Stat Respec (`respecStats`)
- Refunds all points above `10` per base stat back into `statPoints`.
- **Cost:** **Free (`0g`)** below `Lv.20`; **`100 Gold`** at `Lv.20+`.

---

## 3. Classes (`HunterClass`)
Switchable freely anytime inside **Character → Stats & Class**.

| Enum | EN Label | AR Label | Gameplay Bonus |
| :--- | :--- | :--- | :--- |
| `novice` | E-Rank Hunter | صياد رتبة E | Balanced starter |
| `assassin` | Shadow Assassin | قاتل الظل | `+12%` Crit Chance |
| `battlemage` | Arcane Breaker | كاسر السحر | `1.3×` Skill Power |
| `monarch` | Shadow Monarch | ملك الظلال | `+2` Max Shadows |

---

## 4. Sub-Evolutions (`SubEvolution`)
Switchable anytime inside **Character → Stats & Class**; saved in `subEvolution`.

| Enum | EN Label | AR Label | Exact Effect in Code |
| :--- | :--- | :--- | :--- |
| `none` | None | بدون | No bonus |
| `nightblade` | Nightblade | نصل الليل | `+0.35` Crit Multiplier (`+35%` Crit Dmg) |
| `venomDancer` | Venom Dancer | راقص السم | `0.80×` Slash Cooldown (`20%` faster) |
| `frostWeaver` | Frost Weaver | ناسج الصقيع | `1.20×` Skill Power |
| `abyssPyro` | Abyss Pyro | ساحر اللهب | `1.25×` Monarch Domain AoE Damage |
| `legionCommander` | Legion Cmdr | قائد الفيلق | `1.30×` Shadow Unit Attack Damage |
| `soulReaper` | Soul Reaper | حاصد الأرواح | Heals `10% Max HP` on successful `ARISE` |

---

## 5. Passive Skill Tree (`SkillNode`)

Each upgrade costs one skill point and persists in `skillRanks`. The [Character panel](../lib/ui/character_panel.dart) and [simulation](../lib/core/systems/simulation.dart) share `skillMaxRank(node)`, default 10 with a [catalog](../lib/core/models/game_catalog.dart) range of 1–50. `skillRank` reports earned progress. `effectiveSkillRank` applies the active cap to stats, coins and cooldowns. A lower cap suspends extra ranks without spending or refunding points. Raising it restores their effects. Derived stats refresh on the next tick when the catalog changes. [R-19](../audit/TECHNICAL_RISKS.md)

For the five percentage-based nodes, the catalog field `perRankPct` divided by 100 replaces the corresponding default multiplier. Mastery adds `masteryRank * 0.002` to each of the HP and attack multipliers.

| Enum | EN Name | AR Name | Default effect |
| :--- | :--- | :--- | :--- |
| `bladeMastery` | Blade Mastery | إتقان النصل | +2.5% attack per rank |
| `shadowSwiftness` | Shadow Swiftness | رشاقة الظل | +1.5% movement speed per rank. Normal dash cooldown decreases by 5% of base per active rank down to the 0.2 s dash duration. |
| `ironVitality` | Iron Vitality | حيوية الحديد | +3% max HP per rank |
| `arcaneSurge` | Arcane Surge | تدفّق السحر | +3% skill power per rank |
| `monarchWill` | Monarch Will | إرادة الملك | One extra Shadow slot every three ranks, subject to the overall cap |
| `fortuneEye` | Fortune Eye | عين الحظ | +0.012 drop bonus and +2.5% silver and gold from kills per rank |

---

## 6. Active Skills & Combat Mechanics (`SkillId`)

Dagger Storm tags its own projectiles for `vfx.dagger_storm` playback from launch. Critical damage requests `sfx.crit`. Hunter and outfit action strips can fall back to attack and cast. Shadow sprites use movement, attack and hit states and retain their damage bars. [Asset review](../audit/BUILDER_ASSET_REVIEW.md)

Android debug reads base cooldowns from `content/gameplay/engine.json` for `skill_slash`, `skill_dash`, `skill_storm` and `skill_domain` (Monarch Burst). The Builder path is **Prefabs & combat → Combat skills → Android cooldown**. Valid values are 0.15–60 seconds. Missing overrides use the defaults below. The simulation and radial HUD share `cooldownDuration`. Other Engine Studio skill fields and custom IDs are preview data. [Tests](../test/engine_sync_test.dart)

| Skill | Key (Desktop) | Cooldown | MP Cost | Effect & Frame Data |
| :--- | :--- | :--- | :--- | :--- |
| `slash` (Ruler Slash) | `Space` / `J` | `0.45s` | `0` | Cone arc (`±1.05 rad`, range `2.55m`), `1.15× ATK`, knockback `4.5`, hit-stop `25ms`, shake `3.8` |
| `dash` (Shadow Step) | `Shift` / `K` | `1.60s` | `12` | `0.20s` dash at `3.1× moveSpeed`, **full I-frames**, spawns translucent afterimages |
| `storm` (Dagger Storm) | `Q` / `1` | `4.50s` | `25` | Fires `6` projectiles in fan (`±0.22 rad` step), speed `11.5`, `0.72× SkillPower`, TTL `1.4s`, shake `5.5` |
| `monarchBurst` (Monarch Domain) | `R` / `2` | `9.00s` | `42` | `360°` AoE (`r = 4.1m`), `2.10× SkillPower`, knockback `7.5`, hit-stop `45ms`, shake `10.5` |
| `arise` (`ARISE` / `انهض`) | `E` / `F` | `0.0s` | `0` | Context action within `3.2m` (button shows at `2.8m`) of pulsing corpse |
| `HP` / `MP` Potion | `H` / `M` | `0.0s` | `0` | Restores `+45% Max HP` or `+60% Max MP` |

### Combat Rules
- Manual movement overrides Auto-Battle steering while held and for 0.6 seconds after release. Emergency potion and extraction checks precede the steering guard. Turning Auto off preserves held movement.
- HUD cooldown arcs use the same `cooldownDuration` as casts. Red Gate Mana Surge takes priority at 60% of base. Otherwise Venom Dancer Slash uses 80% and Dash applies the rank modifier.
- **Defense Mitigation (Enemy → Player):** `max(1.0, raw * (100.0 / (100.0 + defense)))`
- **Dash I-Frames:** Any damage while `dashTimer > 0` is completely ignored.
- **Combo Crit Streak:** Every `10` consecutive hits adds `+5%` Crit Chance (capped at `+20%`, total capped at `95%`). Combo resets after `3.2s` without a hit.
- **Smart Auto-Aim (`autoAimEnabled`, default `true`):** Non-dash skills snap facing toward the nearest enemy within `5.5m`.
- **Smart Auto-Battle (`AUTO` / `تلقائي`):**
  1. Uses HP Potion below `35% HP`
  2. Auto-extracts nearby `ARISE` corpses when Shadow slots are open
  3. Dashes out of Boss telegraph zones when Dash is ready
  4. Chases closest enemy and weaves `Domain` (2+ foes) → `Storm` → `Slash`
