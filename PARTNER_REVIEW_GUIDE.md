# Shadow Gates (بوابات الظل) — Partner Review & Architecture Guide

> **Audience:** Co-founder / Designer / Advisor / Developer reviewing the project to give feedback, corrections, and enhancement ideas.  
> **Current Stage:** **Stage 2 (Post-MVP Alpha/Beta)** — fully playable, tested (`0` analyzer issues, `35/35` tests passing), Arabic RTL default + English LTR toggle.  
> **Platforms:** **Android** (landscape-locked, custom launcher icon, tested on `RMX3850` Android 16), **Windows Desktop**, and **Chrome Web**.  
> **Related Deep Spec:** [SHADOW_GATES_FULL_GDD.md](SHADOW_GATES_FULL_GDD.md)

---

## 1. Elevator Pitch & Vision
**Shadow Gates (بوابات الظل)** is a *Solo Leveling*-inspired **2.5D Action MMORPG / Dungeon Crawler** designed mobile-first in Flutter.

- Players start at **Level 0** (`0 Silver`, tattered gear) as an unawakened Hunter.
- They awaken the **Silent System**, gather world materials inside Gates, fight waves of distinct creatures and multi-phase Bosses, extract fallen enemies into an evolving **Shadow Army (`ARISE` / `انهض`)**, craft guaranteed high-tier gear, climb the **Infinite Abyss Tower**, and eventually team up via **Co-op Rooms**.
- **Core Ethical Monetization Rule:** **Anti-P2W.** Every Mythic item, Commander Shadow, and endgame milestone is **100% earnable free** through gameplay, transparent drop odds, and guaranteed Shard crafting. Optional spending only buys convenience (extra keys, extra pity pulls) and **purely cosmetic Prestige Auras**.

---

## 2. Project Architecture (How the Code Is Organized)

```text
d:\work\Dev\Game\
├── lib/
│   ├── main.dart                     # App boot, landscape lock, RTL/LTR Directionality
│   ├── core/                         # PURE DART (zero Flutter imports — shareable with server!)
│   │   ├── i18n/app_locale.dart      # Complete AR (default) / EN dictionary + itemDisplayName()
│   │   ├── models/
│   │   │   ├── enums.dart            # GateRank, ItemRarity, EquipmentSlot, HunterClass,
│   │   │   │                         # SubEvolution, SkillId, SkillNode, EnemyKind, AuraSkin,
│   │   │   │                         # WeeklyAffix, GamePhase
│   │   │   ├── stats.dart            # HunterStats & DerivedStats exact math
│   │   │   ├── item.dart             # GearItem generation, enhancement, salvage, toJson/fromJson
│   │   │   ├── shadow_unit.dart      # ShadowUnit + 4-tier ShadowTier evolution
│   │   │   ├── entity.dart           # Enemy, Corpse, Projectile, Hazard, ResourceNode, RemoteHunter
│   │   │   ├── economy.dart          # Currencies, materials, drop odds, Hunter Pass rewards
│   │   │   ├── quest.dart            # Ordered Quest Book (Q0.1 -> Q3.1) + ResourceKind
│   │   │   ├── achievement.dart      # 7 Achievement milestones
│   │   │   ├── codex.dart            # World Lore & Bestiary catalog
│   │   │   └── commands.dart         # Serializable GameCommand + GameTransport interface
│   │   └── systems/
│   │       ├── dungeon_generator.dart# Seeded 2.5D arena layout & pillars
│   │       └── simulation.dart       # Deterministic game loop, combat, AI, Auto-Battle, save/load
│   ├── engine/                       # Flutter rendering, I/O & networking adapters
│   │   ├── iso_projection.dart       # 2.5D oblique projection (ySquash = 0.66)
│   │   ├── procedural_rig.dart       # Procedural Hunter, weapons, Shadows, Enemies & Bosses
│   │   ├── dungeon_painter.dart      # Biomes, weather, Hub portal, ARISE beams, Mini-Radar
│   │   ├── game_controller.dart      # 60Hz Ticker loop + throttled HUD + Auto-save + Co-op sync
│   │   ├── save_store*.dart          # Conditional IO (shadow_gates_save.json) / Web stub
│   │   ├── ws_transport*.dart        # Conditional WebSocket client / Web stub
│   │   └── sfx_service.dart          # Lightweight SFX cue toggle (bundled .wav assets ready)
│   └── ui/                           # Solo Leveling-style System UI overlays
│       ├── title_screen.dart         # Animated Gate portal boot screen + language switch
│       ├── game_screen.dart          # Hub, slim combat HUD, thumb-arc skills, Pause, Result
│       ├── gate_select_screen.dart   # Abyss Tower card + E->RED Gates with open odds & affix
│       ├── character_panel.dart      # Stats/Class/Sub-Evo/Skill Tree/Respec, Gear/Set/CP, Shadows
│       ├── forge_panel.dart          # Materials strip, Crafted gear, Refine, Potions, Salvage, Enhance
│       ├── quest_panel.dart          # 3 Tabs: Quests (+Daily Trial/Streak), Achievements, Codex
│       ├── shop_panel.dart           # Daily Gift, Hunter Pass Track (Lv.1-5), Pity Altar, Auras
│       ├── settings_panel.dart       # Language, Auto-Aim, Haptics, SFX, Hitboxes, Reset
│       ├── story_dialog.dart         # Slim non-blocking top-edge story card
│       └── debug_overlay.dart        # F9 Chrome/Windows Debug Panel + 19.5:9 Mobile Frame + Co-op
├── server/
│   ├── coop_server.dart              # Dart WebSocket server (Rooms, Shared Boss HP, /leaderboard)
│   ├── leaderboard.json              # Persistent server leaderboard file (auto-created at runtime)
│   └── Dockerfile                    # Cloud deployment container
├── assets/sfx/                       # 6 synthesized .wav files (slash, dash, arise, domain, crit, level_up)
├── tool/
│   ├── generate_sfx.py               # Procedural audio generator
│   └── generate_icon.py              # Pure-Python custom Android launcher icon generator
└── test/
    ├── widget_test.dart              # Core logic, math, save/load, economy, AI & UI tests
    └── layout_audit_test.dart        # Automated overflow/error audit @ 1280x720 & 844x390 RTL
```

---

## 3. Complete Database / Persistence Schema (Extracted)

Currently the game uses a **local JSON document database** (`shadow_gates_save.json` via `save_store_io.dart`) on the client, plus a **server JSON file** (`server/leaderboard.json`) for global rankings. Everything is structured cleanly so it can be migrated 1:1 to **Postgres / Supabase / Serverpod / Nakama** later.

### 3.1 Root Save Document (`shadow_gates_save.json`)
| Field | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `version` | `int` | `1` | Schema version for future migrations |
| `level` | `int` | `0` | Hunter level (starts at `0`, per story) |
| `xp` | `int` | `0` | Current XP toward next level |
| `statPoints` | `int` | `5` | Unspent stat points (`+3`/level) |
| `skillPoints` | `int` | `1` | Unspent Skill Mastery points (`+1`/level) |
| `skillRanks` | `Map<String, int>` | all `0` | Passive nodes (`bladeMastery`, `shadowSwiftness`, `ironVitality`, `arcaneSurge`, `monarchWill`, `fortuneEye`), each `0..3` |
| `hunterClass` | `String` | `"novice"` | `novice` / `assassin` / `battlemage` / `monarch` |
| `subEvolution` | `String` | `"none"` | `none` / `nightblade` / `venomDancer` / `frostWeaver` / `abyssPyro` / `legionCommander` / `soulReaper` |
| `baseStats` | `Object` | `{10,10,10,10,10}` | `{ str, agi, vit, intl, per }` |
| `economy` | `Object` | *(see 3.2)* | Currencies, materials, pity, pass, cosmetics |
| `quests` | `Object` | *(see 3.3)* | Lifetime quest counters, Daily Trial & Streak |
| `equipped` | `Map<Slot, GearItem>` | starter 3 items | Active items keyed by `weapon`, `armor`, `cloak`, `relic`, `ring`, `amulet` |
| `inventory` | `List<GearItem>` | `[]` | Owned unequipped items |
| `shadows` | `List<ShadowRecord>` | `[]` | Extracted Shadow Army units |
| `seenStoryIds` | `List<String>` | `[]` | One-time story cards already shown |
| `claimedAchievementIds` | `List<String>` | `[]` | Achievement IDs already claimed |
| `settings` | `Object` | `{true, true}` | `{ autoAimEnabled, hapticsEnabled }` |
| `tower` | `Object` | `{1, 0}` | `{ currentFloor, bestFloor }` |

### 3.2 `economy` Sub-Document
| Field | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `silver` | `int` | `0` | Starter currency (mobs, gathering, quests; `100S → 25G`) |
| `gold` | `int` | `180` | Enhancement, guaranteed crafting, `Lv.20+` respec |
| `manaCrystals` | `int` | `140` | Premium-equivalent currency (earnable free + future IAP) |
| `gateKeys` | `int` | `5` | Entry keys for `D`–`RED` Gates (`E` & `Tower` are always free) |
| `shadowShards` | `int` | `12` | Anti-P2W crafting & Shadow evolution currency |
| `hpPotions` | `int` | `2` | Combat heal consumable (`+45% HP`, hotkey `H`) |
| `mpPotions` | `int` | `2` | Combat mana consumable (`+60% MP`, hotkey `M`) |
| `materials` | `Map<String, int>` | all `0` | `scrapIron`, `manaHerb`, `venomGland`, `frostCrystal`, `demonEmber`, `abyssHeart` |
| `pityCounter` | `int` | `0` | Relic Altar pull count (`0..9`; pull #10 guarantees Epic+) |
| `dailyClaimed` | `bool` | `false` | Whether free Daily System Gift was claimed today |
| `seasonXp` | `int` | `0` | Hunter Pass XP (`120 XP` per Pass level) |
| `totalGatesCleared` | `int` | `0` | Lifetime cleared Gates |
| `redGatesCleared` | `int` | `0` | Lifetime cleared Red Gates |
| `unlockedAuras` | `List<String>` | `["none"]` | Owned cosmetic aura skins |
| `equippedAura` | `String` | `"none"` | Active visual aura (`none`, `violetMonarch`, `crimsonEclipse`, `solarAscendant`) |
| `claimedPassLevels` | `List<int>` | `[]` | Claimed free Hunter Pass milestone levels (`1..5`) |

### 3.3 `quests` Sub-Document
| Field | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `nodesGathered` | `int` | `0` | Total resource nodes collected |
| `enemiesSlain` | `int` | `0` | Total monsters defeated |
| `statPointsSpent` | `int` | `0` | Total stat points allocated |
| `shadowsExtracted` | `int` | `0` | Total Shadows successfully extracted via `ARISE` |
| `itemsCrafted` | `int` | `0` | Total guaranteed items crafted at Forge |
| `dcGatesCleared` | `int` | `0` | Total `D` or `C` Rank Gates cleared |
| `claimedQuestIds` | `List<String>` | `[]` | Completed Quest IDs (`q0_gather` .. `q3_red_gate`) |
| `dailyDateKey` | `String` | `""` | Local `YYYY-M-D` key for automatic daily reset |
| `dailyKills` | `int` | `0` | Today's kills (`target: 10`) |
| `dailyGathers` | `int` | `0` | Today's gathers (`target: 3`) |
| `dailyGates` | `int` | `0` | Today's cleared Gates (`target: 1`) |
| `dailyTrialClaimed` | `bool` | `false` | Today's Daily Trial reward status |
| `dailyStreak` | `int` | `0` | Consecutive days completed (Day 7 = free Legendary!) |

### 3.4 `GearItem` Record (in `equipped` and `inventory`)
```json
{
  "id": "item_12_48391",
  "name": "Epic Demon King Dagger",
  "slot": "weapon",
  "rarity": "epic",
  "level": 5,
  "str": 14, "agi": 5, "vit": 3, "intl": 4, "per": 8,
  "weaponDamage": 28.0,
  "armorDefense": 0.0,
  "enhanceLevel": 2,
  "isCosmeticSpecial": false
}
```

### 3.5 `ShadowRecord` (in `shadows`)
```json
{
  "id": "sh_19",
  "name": "Igris-Echo",
  "sourceKind": "boss",
  "rank": "e",
  "damage": 26.0,
  "maxHp": 240.0,
  "tier": "knight"
}
```
*Note: `damage` & `maxHp` store base values; runtime stats multiply by `tier.statMultiplier` (`soldier: 1.0`, `knight: 1.4`, `eliteKnight: 1.85`, `commander: 2.5`).*

### 3.6 Server Database (`server/leaderboard.json`)
Array of top 50 entries sorted descending by `bestFloor`:
```json
[
  { "name": "Hunter_Ali", "bestFloor": 18 },
  { "name": "ZeroRank_01", "bestFloor": 12 }
]
```

### 3.7 Live Co-op WebSocket Protocol (`ws://host:8080/ws`)
| Direction | Event / Type | Payload | Purpose |
| :--- | :--- | :--- | :--- |
| Server → Client | `welcome` | `{ playerId, room, bossHp, peers[] }` | Assigned ID & current room state |
| Client → Server | `join_room` | `{ event: "join_room", room }` | Switch party room (`global_gate`, `raid_1`, etc.) |
| Client → Server | `boss_damage` | `{ event: "boss_damage", amount }` | Subtract damage from shared room Boss HP |
| Server → Room | `boss_state` | `{ event: "boss_state", room, bossHp }` | Broadcast updated shared Boss HP |
| Client ↔ Room | `GameCommand` | `{ type, playerId, dx, dy, skill, ... }` | Real-time peer movement & slash sync |
| HTTP | `POST /leaderboard` | `{ name, bestFloor }` | Submit Abyss Tower record (persisted to disk) |
| HTTP | `GET /leaderboard` | — | Fetch top 50 sorted rankings |

---

## 4. Gameplay Loops & Key Numbers Summary

- **Combat Controls (Mobile-First Landscape):**
  - Left 42% of screen = dynamic floating joystick.
  - Right thumb arc = `SLASH` (74dp), `DASH` (56dp, i-frames), `STORM/Q` (54dp), `DOMAIN/R` (54dp), context `ARISE/E` (62dp), mini `HP`/`MP` potions (`H`/`M`), and **`AUTO` (`تلقائي`)** smart AI toggle.
  - Desktop/Chrome debug keys: `WASD`/Arrows, `Space`, `Shift`, `Q`, `R`, `E`, `H`, `M`, `G`, `C`, `B`, `Esc`, and **`F9` (Debug + 19.5:9 Mobile Frame + Co-op)**.
- **Biomes & Bosses:**
  - `E` Goblin Gate (**Goblin Warchief**, free) • `D` Spider Cavern (**Venomfang Alpha**, web slow) • `C` Lizardman Swamp (**Swamp Tyrant**) • `B` Ice Elf Tundra (**Frost Sovereign**, falling snow + frost rings) • `A` Demon Castle (**Baron Vulcan**, abyss fire) • `S` Shadow Citadel (**Gate Sovereign**) • `RED` Abyss Gate (**Monarch of Ruin**, weekly rotating affix) • **Infinite Abyss Tower** (free, Boss + Abyss Heart every 5th floor).
- **Economy Loops:**
  - **Faucets:** Mob drops, 4 glowing resource nodes per Gate, Boss guaranteed `+2` biome materials (`+1` extra Abyss Heart on `S`/`RED`), Quest Book (`Q0.1–Q3.1`), Daily Trial & 7-day Streak, Achievements, Hunter Pass free track.
  - **Sinks:** `100 Silver → 25 Gold`, `3 Scrap → 45 Silver`, `2 Rare Mat → 4 Shards`, `1 Mana Herb + 30 Silver → Potion`, Gear Enhancement, Guaranteed Craft (`Epic: 15 Shards + 200g`, `Legendary: 40 + 500g`, `Mythic: 90 + 1200g`), Shadow Evolution (`10 / 25 / 50 + 1 Heart`), `Lv.20+` Respec (`100g`), Cosmetic Auras (`120–400 Crystals`).
- **Build & Progression Variety:**
  - 4 Classes + 6 Sub-Evolutions + 6-node Passive Skill Tree (0→3 each) + 6 Equipment Slots (`weapon`, `armor`, `cloak`, `relic`, `ring`, `amulet`) + 3 Set Bonuses (`2pc Rare+`, `4pc Epic+`, `6/6 Monarch`).

---

## 5. Questions for Your Partner's Review & Advice

Please ask your partner to review these 6 areas and suggest corrections or improvements:

1. **Pacing & Economy Balance:**
   - Is `Lv.0 → Lv.1` (`60 XP`) and earning your first **Epic craft** (`15 Shards + 200g`) fast and exciting enough in the first 10 minutes?
   - Does `100 Silver → 25 Gold` feel rewarding or too grindy?
2. **Monetization Fairness:**
   - Are the **Relic Altar** (`60C`, Epic+ pity on pull #10) and **Hunter Pass** rewards attractive without making free players feel forced to pay?
   - What future cosmetic items would players *gladly* buy (weapon skins, Shadow colors, victory animations, profile frames)?
3. **Combat Feel & Mobile Ergonomics:**
   - After playing on a real phone, do the button sizes, joystick sensitivity, `AUTO` AI behavior, and Boss telegraph timing feel responsive and fun?
4. **Content & Visual Identity:**
   - Should we keep pure procedural vector 2.5D art (super lightweight + instant gear visuals), or blend in custom painted sprite portraits/icons/backgrounds for key NPCs, Bosses, and Weapons?
5. **Audio Direction:**
   - We generated 6 starter `.wav` files in `assets/sfx/`—what kind of dark fantasy music & voice lines (e.g., iconic *"Arise!"* / *"انهض!"*) would make the biggest emotional impact?
6. **Multiplayer Roadmap:**
   - What should be our first live online milestone: **global Abyss Tower Leaderboard**, **2–4 player Co-op Boss Raid**, or **Guilds**?
   - Should accounts use **Guest + Google Play Games / Apple Sign-In** with cloud save?

---

*Prepared automatically from the live verified codebase (`flutter analyze`: 0 issues, `flutter test`: 35/35 passed).*
