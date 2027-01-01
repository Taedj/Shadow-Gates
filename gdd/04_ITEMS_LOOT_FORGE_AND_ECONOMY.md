# 04 — Items, Loot, Shadows, Forge & Economy

**P6 wallet limits · Unit-Tested** · A currency, potion or material stack holds up to 1,000,000,000. When a payout would exceed that limit, the player can spend down the balance and retry a purchase, exchange, claim, Shadow dismissal, refinement or brew. A nearby resource node waits until both Silver and material fit, then counts once. Combat awards stop at the limit. [Boundary tests](../test/campaign_economy_test.dart)

**Solo P6 · Unit-Tested** · In **Balance & text → Loot & Forge → Forge Craft Costs**, set the ingredients for each rarity. The next standard build (20+) stores the actual price on new Forge items. At level 52, the private recipe for Glass Mail costs 12 Gold and one shard. Salvage now returns 11 Gold and zero shards. Enhancement and catalog rollback retain the original price. Both individual and bulk salvage keep all items if a currency payout would exceed its save limit. [Economy tests](../test/campaign_economy_test.dart)

**Solo P5 · Unit-Tested** · S and Red each cost one key and roll three items. Five starting keys plus the guaranteed E return cover one clear of each paid rank. Ilyas awards a key and four shards, the memorial pays 120 Gold and either ending grants eight shards once. Tower floor 30 uses Red gear odds, 600 Gold and 45 shards. Floor 1,000 uses S odds and a reward ceiling of 80. Combat drops are separate from floor payouts. [Formulas](03_GATES_TOWER_AND_BESTIARY.md#3-infinite-abyss-tower-entertowerfloor)

**Solo P4 · Unit-Tested** · The B and A rides cost 40 and 60 Gold. Each dungeon charges one key at admission and gives two gear rolls per clear. The optional Glassmaker quest grants 24 Gold and two shards once, enough to forge Glass Mail and Ash Cloak. Equipping both adds 12% defense. Nura’s report grants 60 Gold and three shards once. These are private tuning values. [Drop odds and set](../test/fixtures/solo_campaign/content/gameplay/catalog.json)

**Solo P3 and first P4 region · Unit-Tested** · The private guide charges 20, 60 and 100 Silver for E, D and C. A confirmed fare buys travel to the entrance. Admission still checks keys there. The forest camp quest awards one key, either crossing awards two shards and Salma pays 30 Gold once for the ledger. Prices and rewards await progression playtests. [Fixture](../test/fixtures/solo_campaign/content/gameplay/engine.json)

**Solo P2 · Unit-Tested** · Each kill in an unfinished room pays once. Retry retains the entry key payment. An incompatible saved run refunds the key and removes the run. The physical exit awards the standard Gate payout. The private homecoming report gives one Shadow Shard once after the badge claim, with either outcome. [Checks](../test/dungeon_route_test.dart)

**Solo P1 · Unit-Tested** · Camp kills use the defeated actor's rank for XP, Gold, Silver, boss materials and ARISE. Each replay grants normal combat rewards. The badge is a saved first-clear record. The private `patrol_badge` quest pays 18 Gold once, independently of the 12 Gold E Gate objective. Map travel clears corpses and recalls deployed Shadows while preserving the roster. [Tests](../test/camp_combat_test.dart)

**Build 16 · Classes & gear** · Named equipment uses the selected slot and the Epic, Legendary or Mythic recipe's price and quality. Open Forge → Craft and select the design or the original recipe. Sets can grant 0–100% defense for 2–6 equipped pieces in distinct slots. Set percentages add before multiplication. Save data retains the generated stats, quality, ID and fallback name through enhancement and catalog removal. A matching ID, slot and rarity restore the localized label and set membership. [Example](../test/fixtures/engine/designs.json)

**Build 16 · Crafted quality** · A rarity recipe can set quality from 80% to 120%. The Forge displays the value before crafting. Blank restores the existing random roll. Created gear keeps its saved quality through equipment changes, enhancement and catalog rollback.

**Build 16 · Loot & Forge** · An optional equipment slot on a rarity recipe fixes the crafted item type while preserving generated stats. Clearing the slot restores random selection. The shop charges `keyPackCost` crystals for five keys (1–1,000,000, default 40). The displayed cost and transaction use the same getter. Existing gear keeps its saved slot when the catalog changes. [Fixture](../test/fixtures/engine/economy.json)

> **Source files:** `lib/core/models/item.dart`, `lib/core/models/shadow_unit.dart`, `lib/core/models/economy.dart`, `lib/core/systems/simulation.dart`

---

## 1. Equipment Rarities & Multipliers (`ItemRarity`)
| Enum | EN / AR Label | Color | Multiplier | Salvage Shards |
| :--- | :--- | :--- | :--- | :--- |
| `common` | Common / عادي | `#9CA3AF` | `1.00×` | `1` |
| `uncommon` | Uncommon / غير شائع | `#22C55E` | `1.35×` | `2` |
| `rare` | Rare / نادر | `#3B82F6` | `1.80×` | `3` |
| `epic` | Epic / ملحمي | `#A855F7` | `2.50×` | `4` |
| `legendary` | Legendary / أسطوري | `#F59E0B` | `3.60×` | `5` |
| `mythic` | Mythic / خرافي | `#EF4444` | `5.20×` | `6` |

## 2. Equipment Slots & Item Name Tables (`EquipmentSlot`)
| Slot (EN / AR) | Common → Mythic Names (English) | Primary Roll Focus |
| :--- | :--- | :--- |
| `weapon` (سلاح) | Rasaka Fang • Knight Killer • Shadow Edge • Kasaka Venom • Demon King Dagger • Monarch Twinblade | `STR` + `weaponDamage = 8 * mult` |
| `armor` (درع) | Hunter Coat • Shadow Plate • Warden Cuirass • Obsidian Mail • Abyssal Mantle • Sovereign Harness | `VIT` + `armorDefense = 4.5 * mult` |
| `cloak` (عباءة) | Tattered Cape • Mist Shroud • Umbral Drape • Nightfall Cloak • Eclipse Mantle • Monarch Cape | `AGI` |
| `relic` (تميمة) | Runestone • Gate Shard • Blood Ring • Soul Lantern • Void Heart • Sovereign Seal | `INT` |
| `ring` (خاتم) | Iron Band • Mana Loop • Shadow Ring • Frost Signet • Demon Band • Monarch Ring | `AGI` |
| `amulet` (قلادة) | Stone Charm • Hunter Pendant • Umbral Choker • Glacier Talisman • Abyssal Locket • Sovereign Heart | `INT` |

*In Arabic, `AppLocale.itemDisplayName` formats items as `<slot> <rarity>` (e.g., `سلاح ملحمي`).*  
*Visuals: Rare+ weapons render an outer rarity glow bloom + crossguard hilt and lengthen with rarity index.*

### Item Formulas
- `mult = rarity.multiplier * (1 + level * 0.08)`
- `effectiveDamage = weaponDamage * (1 + enhanceLevel * 0.14)`
- `effectiveDefense = armorDefense * (1 + enhanceLevel * 0.12)`
- `powerScore = round(statTotal * 8 + effectiveDamage * 5 + effectiveDefense * 6 + rarity.index * 35)`
- Base salvage gives `(15 + level * 8) * (rarity.index + 1)` Gold and `rarity.index + 1` shards. Gear with a saved Forge price pays `min(base, max(0, paid - 1))` independently for each currency. Loot and older items without a price use base salvage.
- `enhanceCost`: `gold = 45 + enhanceLevel * 35`, `shadowShards = 2 + enhanceLevel * 2`

### Active Set Bonuses (`activeSetBonusKeys`)
- **2pc Rare+ (`set_bonus_2`):** `+12% ATK`
- **4pc Epic+ (`set_bonus_4`):** `+15% CRIT Chance` & `+20% Max HP`
- **6/6 Equipped (`set_bonus_6`):** `+2 Max Shadows`

### Inventory QoL
- Live **CP comparison delta** badge (`(+N)` green / `(-N)` red / `(=)` grey) against equipped slot.
- One-tap **`EQUIP BEST` / `تجهيز الأقوى`** (`equipBestGear`).

---

## 3. Published Dungeon Drop Odds (`EconomyState.dungeonDropOdds`)
| Gate Rank | Common | Uncommon | Rare | Epic | Legendary | Mythic | Rolls / Clear |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `e` | `55.0%` | `30.0%` | `12.0%` | `2.5%` | `0.45%` | `0.05%` | `2` |
| `d` | `42.0%` | `34.0%` | `18.0%` | `4.8%` | `1.00%` | `0.20%` | `2` |
| `c` | `28.0%` | `34.0%` | `26.0%` | `9.0%` | `2.50%` | `0.50%` | `2` |
| `b` | `18.0%` | `28.0%` | `32.0%` | `16.0%` | `5.00%` | `1.00%` | `2` |
| `a` | `10.0%` | `22.0%` | `32.0%` | `24.0%` | `9.50%` | `2.50%` | `2` |
| `s` | `5.0%` | `15.0%` | `30.0%` | `30.0%` | `15.0%` | `5.00%` | `3` |
| `red` | `0.0%` | `10.0%` | `25.0%` | `35.0%` | `21.0%` | `9.00%` | `3` |

`PER` / `Fortune Eye` drop modifier (**updated in Milestone 1 — `R-03` fix; boundary-hardened in Milestone 1.2**):
`computeAdjustedDropOdds(rank, dropBonus)` in `lib/core/systems/simulation.dart` applies a **multiplicative luck weight** to each non-zero base rarity probability and re-normalizes so probabilities always sum to `1.0`:
- `bonus`: finite values clamp to `0.0..0.90`; `NaN` and `-Infinity` map to `0.0`; `+Infinity` maps to `0.90`.
- `rarityLuckScale`: `common: 0.0`, `uncommon: 0.25`, `rare: 0.60`, `epic: 1.10`, `legendary: 1.60`, `mythic: 2.10`.
- `weight[r] = base[r] * (1.0 + bonus * rarityLuckScale[r])` (zero base odds remain `0.0`, including `common` in `RED`).
- `adjusted[r] = weight[r] / sum(weight)`; published base tables and scaling constants are unchanged.
- `rollRarityFromOdds(odds, roll)` maps a uniform sample in `[0, 1]` to rarities from rarest to common, **skipping zero-probability rarities**. If rounding/`roll == 1.0` leaves the cumulative sum short, it falls back to the lowest-probability rarity with **positive** weight (e.g., `uncommon` in `RED`, never zero-probability `common`). Non-finite rolls are treated as `0.0`.
- `_rollRarity()` uses an unbiased `_rng.nextDouble()` against the normalized distribution (`debugRollRarity`/seeded tests verify deterministic rolls). High `PER` improves drop quality smoothly without ever clamping rolls to `0.0` or guaranteeing Mythic drops.

---

## 4. Shadow Army System (`ShadowUnit` & `ShadowTier`)
- **Corpse Spawn Chance:** Normal `28%` • Brute `48%` • Boss `92%` (`ttl = 8.0s`, vertical violet soul beam rendered).
- **Extraction (`ARISE`) Success Chance:** Normal/Elite `72%` • Boss `85%`.
- **Base Shadow Stats on Extract:**
  - Normal: `dmg = 11 * (1 + rank.index * 0.22)`, `hp = 95 * (1 + rank.index * 0.18)`
  - Boss (`Igris-Echo` / `صدى إيغريس`): `dmg = 26 * (1 + rank.index * 0.22)`, `hp = 240 * (1 + rank.index * 0.18)`

| Tier | EN / AR Name | Shard Cost | Abyss Heart Cost | Stat Mult | Aura Hex | Visual |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `soldier` (1) | Soldier / جندي | `0` | `0` | `1.00×` | `#8B5CF6` | Base silhouette |
| `knight` (2) | Knight / فارس | `10` | `0` | `1.40×` | `#A855F7` | Ground glow ring |
| `eliteKnight` (3) | Elite Knight / فارس نخبة | `25` | `0` | `1.85×` | `#38BDF8` | Cyan edge & larger body |
| `commander` (4) | Commander / قائد | `50` | `1` | `2.50×` | `#FACC15` | Golden ring + knight plume |

---

## 5. Currencies, Materials & Forge Recipes
### Starter Values (`EconomyState`)
`silver: 0` • `gold: 180` • `manaCrystals: 140` • `gateKeys: 5` • `shadowShards: 12` • `hpPotions: 2` • `mpPotions: 2`

### World Materials (`ResourceKind` — 4 glowing nodes spawn per Gate)
| Enum | EN / AR Name | Node Color | Primary Gate |
| :--- | :--- | :--- | :--- |
| `scrapIron` | Scrap Iron / حديد خردة | `#CBD5E1` | `E` |
| `manaHerb` | Mana Herb / عشبة مانا | `#4ADE80` | `C` + secondary node (`D+`) |
| `venomGland` | Venom Gland / غدة سم | `#A3E635` | `D` |
| `frostCrystal` | Frost Crystal / بلورة صقيع | `#38BDF8` | `B` |
| `demonEmber` | Demon Ember / جمرة شيطان | `#FB923C` | `A` |
| `abyssHeart` | Abyss Heart / قلب الهاوية | `#C084FC` | `S`, `RED`, & every 5th Tower floor |

### Forge & Exchange Recipes
- **Guaranteed Craft:** Epic `15 Shards + 200g` • Legendary `40 Shards + 500g` • Mythic `90 Shards + 1200g`
- **Bulk Salvage:** One-tap salvage all items `<= Common / Uncommon / Rare`
- **Material Refining:** `3 Scrap Iron → +45 Silver` • `2 Rare Mat (Venom/Frost/Ember) → +4 Shards`
- **Potion Brewing:** `1 Mana Herb + 30 Silver → +1 HP or MP Potion`
- **Silver Exchange (Quest Book):** `100 Silver → +25 Gold`

---

## 6. Fair Shop, Hunter Pass & Prestige Auras
- **Daily Free System Gift:** `+3 Keys, +60 Crystals, +150g` (resets daily via `dailyDateKey`).
- **Key Pack:** `40 Crystals → +5 Gate Keys`.
- **Relic Altar (`60 Crystals/pull`, Pity `10`):**
  - Base odds: Mythic `2.5%`, Legendary `8.5%`, Epic `21%`, Rare `38%`, Uncommon `30%`.
  - On pull `#10`: Guaranteed **Epic (`75%`)** or **Legendary (`25%`)**.
- **Hunter Pass Free Track (`120 XP / level`):**
  - `Lv.1`: `+20C, +4Sh, +1K` • `Lv.2`: `+35C, +8Sh, +1K` • `Lv.3`: `+50C, +12Sh, +2K` • `Lv.4`: `+75C, +18Sh, +2K` • `Lv.5`: `+120C, +25Sh, +3K`
- **Cosmetic Prestige Auras (`AuraSkin` — zero stat advantage):**
  - `none` Default Cyan (`0 C`) • `violetMonarch` (`120 C`) • `crimsonEclipse` (`240 C`) • `solarAscendant` (`400 C`, orbiting prestige orbs)
