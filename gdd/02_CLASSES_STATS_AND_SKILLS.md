# 02 — Classes, Stats, Formulas & Skills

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
| `maxHp` | `(110 + 18*L + 14*VIT) * (epicPlus>=4 ? 1.2 : 1.0) * (1 + ironVitalityRank*0.10)` | — |
| `maxMp` | `60 + 8*L + 6*INT` | — |
| `mpRegen / sec` | `5.5 + 0.22*baseINT` | — |
| `attack` | `(12 + 2.4*STR + 2.0*L + weaponEffDmg) * (rarePlus>=2 ? 1.12 : 1.0) * (1 + bladeMasteryRank*0.08)` | — |
| `skillPower` | `(24 + 3.6*INT + 1.1*STR + 0.8*weaponEffDmg) * classSkill * subFrost * (1 + arcaneSurgeRank*0.10)` | `classSkill = 1.3` (battlemage), `subFrost = 1.2` (frostWeaver) |
| `defense` | `4 + 0.9*VIT + armorEffDef` | — |
| `moveSpeed` | `(4.4 + 0.065*AGI) * (1 + shadowSwiftnessRank*0.05)` | Base `4.4..7.6`, final `4.4..9.2` |
| `critChance` | `0.08 + 0.005*AGI + 0.004*PER + classCrit + (epicPlus>=4 ? 0.15 : 0.0)` | Base `0.05..0.72`, final `0.05..0.85` (`classCrit = 0.12` assassin) |
| `critMultiplier` | `1.55 + 0.025*PER + (sub == nightblade ? 0.35 : 0.0)` | — |
| `dropBonus` | `(0.015*PER) + (fortuneEyeRank*0.10)` | Base `0..0.75`, final `0..0.90` |
| `maxShadows` | `2 + (INT ~/ 8) + classShadows + (equipped.length>=6 ? 2 : 0) + monarchWillRank` | Base `2..8`, final `2..12` (`classShadows = 2` monarch) |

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

## 5. Passive Skill Tree (`SkillNode`, Max Rank `3` Each)
Costs **`1 skillPoint`** per rank; saved in `skillRanks`.

| Enum | EN Name | AR Name | Effect per Rank (Max 3) |
| :--- | :--- | :--- | :--- |
| `bladeMastery` | Blade Mastery | إتقان النصل | `+8%` Attack (`+24%` max) |
| `shadowSwiftness` | Shadow Swiftness | رشاقة الظل | `+5%` Move Speed & `-5%` Dash Cooldown |
| `ironVitality` | Iron Vitality | حيوية الحديد | `+10%` Max HP (`+30%` max) |
| `arcaneSurge` | Arcane Surge | تدفّق السحر | `+10%` Skill Power (`+30%` max) |
| `monarchWill` | Monarch Will | إرادة الملك | `+1` Max Shadow slot (`+3` max) |
| `fortuneEye` | Fortune Eye | عين الحظ | `+10%` Drop Bonus & `+15%` Silver/Gold |

---

## 6. Active Skills & Combat Mechanics (`SkillId`)
| Skill | Key (Desktop) | Cooldown | MP Cost | Effect & Frame Data |
| :--- | :--- | :--- | :--- | :--- |
| `slash` (Ruler Slash) | `Space` / `J` | `0.45s` | `0` | Cone arc (`±1.05 rad`, range `2.55m`), `1.15× ATK`, knockback `4.5`, hit-stop `25ms`, shake `3.8` |
| `dash` (Shadow Step) | `Shift` / `K` | `1.60s` | `12` | `0.20s` dash at `3.1× moveSpeed`, **full I-frames**, spawns translucent afterimages |
| `storm` (Dagger Storm) | `Q` / `1` | `4.50s` | `25` | Fires `6` projectiles in fan (`±0.22 rad` step), speed `11.5`, `0.72× SkillPower`, TTL `1.4s`, shake `5.5` |
| `monarchBurst` (Monarch Domain) | `R` / `2` | `9.00s` | `42` | `360°` AoE (`r = 4.1m`), `2.10× SkillPower`, knockback `7.5`, hit-stop `45ms`, shake `10.5` |
| `arise` (`ARISE` / `انهض`) | `E` / `F` | `0.0s` | `0` | Context action within `3.2m` (button shows at `2.8m`) of pulsing corpse |
| `HP` / `MP` Potion | `H` / `M` | `0.0s` | `0` | Restores `+45% Max HP` or `+60% Max MP` |

### Combat Rules
- **Defense Mitigation (Enemy → Player):** `max(1.0, raw * (100.0 / (100.0 + defense)))`
- **Dash I-Frames:** Any damage while `dashTimer > 0` is completely ignored.
- **Combo Crit Streak:** Every `10` consecutive hits adds `+5%` Crit Chance (capped at `+20%`, total capped at `95%`). Combo resets after `3.2s` without a hit.
- **Smart Auto-Aim (`autoAimEnabled`, default `true`):** Non-dash skills snap facing toward the nearest enemy within `5.5m`.
- **Smart Auto-Battle (`AUTO` / `تلقائي`):**
  1. Uses HP Potion below `35% HP`
  2. Auto-extracts nearby `ARISE` corpses when Shadow slots are open
  3. Dashes out of Boss telegraph zones when Dash is ready
  4. Chases closest enemy and weaves `Domain` (2+ foes) → `Storm` → `Slash`
