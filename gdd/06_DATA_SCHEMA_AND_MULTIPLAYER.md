# 06 — Data Schema, Commands, Multiplayer & Tooling

> **Source files:** `lib/core/models/commands.dart`, `lib/core/systems/simulation.dart`, `lib/engine/save_store*.dart`, `lib/engine/ws_transport*.dart`, `server/coop_server.dart`, `server/Dockerfile`, `tool/*.py`, `test/*.dart`

---

## 1. Local Save Schema (`shadow_gates_save.json` — `version: 1`)
Saved automatically via `GameController._autoSaveIfNeeded()` whenever `sim.saveVersion` increments (IO platforms write to disk; Web uses in-memory stub).

```json
{
  "version": 1,
  "level": 0,
  "xp": 0,
  "statPoints": 5,
  "skillPoints": 1,
  "skillRanks": {
    "bladeMastery": 0,
    "shadowSwiftness": 0,
    "ironVitality": 0,
    "arcaneSurge": 0,
    "monarchWill": 0,
    "fortuneEye": 0
  },
  "hunterClass": "novice",
  "subEvolution": "none",
  "baseStats": { "str": 10, "agi": 10, "vit": 10, "intl": 10, "per": 10 },
  "economy": {
    "silver": 0,
    "gold": 180,
    "manaCrystals": 140,
    "gateKeys": 5,
    "shadowShards": 12,
    "hpPotions": 2,
    "mpPotions": 2,
    "materials": {
      "scrapIron": 0, "manaHerb": 0, "venomGland": 0,
      "frostCrystal": 0, "demonEmber": 0, "abyssHeart": 0
    },
    "pityCounter": 0,
    "dailyClaimed": false,
    "seasonXp": 0,
    "totalGatesCleared": 0,
    "redGatesCleared": 0,
    "unlockedAuras": ["none"],
    "equippedAura": "none",
    "claimedPassLevels": []
  },
  "quests": {
    "nodesGathered": 0, "enemiesSlain": 0, "statPointsSpent": 0,
    "shadowsExtracted": 0, "itemsCrafted": 0, "dcGatesCleared": 0,
    "claimedQuestIds": [],
    "dailyDateKey": "", "dailyKills": 0, "dailyGathers": 0,
    "dailyGates": 0, "dailyTrialClaimed": false, "dailyStreak": 0
  },
  "equipped": { "<slot>": { "...GearItem..." } },
  "inventory": [ { "...GearItem..." } ],
  "shadows": [
    { "id": "sh_1", "name": "...", "sourceKind": "boss", "rank": "e",
      "damage": 26.0, "maxHp": 240.0, "tier": "soldier" }
  ],
  "seenStoryIds": [],
  "claimedAchievementIds": [],
  "settings": { "autoAimEnabled": true, "hapticsEnabled": true },
  "tower": { "currentFloor": 1, "bestFloor": 0 }
}
```

---

## 2. All `CommandType` Actions (28 Total)
| Group | Commands |
| :--- | :--- |
| Movement & Combat | `move`, `skill`, `arise`, `useHpPotion`, `useMpPotion` |
| Navigation | `enterGate`, `enterTowerFloor`, `returnHub` |
| Character Build | `allocateStat`, `changeClass`, `changeSubEvolution`, `upgradeSkillNode` |
| Gear & Forge | `equipItem`, `salvageItem`, `salvageByRarity`, `enhanceSlot`, `craftGuaranteedGear`, `craftPotion` |
| Shadow Army | `evolveShadow` |
| Quests & Achievements | `claimQuestReward`, `claimDailyTrial`, `claimAchievement`, `convertSilverToGold` |
| Shop & Cosmetics | `claimDailyBonus`, `buyKeyPack`, `summonRelic`, `buyAuraSkin`, `equipAuraSkin` |

*Direct controller/sim actions outside `CommandType`: `respecStats()`, `equipBestGear()`, `refineScrapToSilver()`, `refineRareMatToShards()`, `claimPassReward(lv)`, `resetProgress()`, plus `debug*()` helpers.*

---

## 3. Co-op Server & Protocol (`server/coop_server.dart`)
- **Run locally:** `dart run server/coop_server.dart` (`ws://0.0.0.0:8080/ws`)
- **Cloud container:** `server/Dockerfile` (`FROM dart:stable`, exposes `8080`)
- **Persistent ranking file:** `server/leaderboard.json` (auto-saved top 50 sorted by `bestFloor` descending)

| Channel | Event / Endpoint | Direction | Payload |
| :--- | :--- | :--- | :--- |
| WS | `welcome` | Server → Client | `{ playerId, room, bossHp, peers[] }` |
| WS | `join_room` | Client → Server | `{ event: "join_room", room }` |
| WS | `room_joined` | Server → Client | `{ event: "room_joined", room, bossHp }` |
| WS | `boss_damage` | Client → Server | `{ event: "boss_damage", amount }` |
| WS | `boss_state` | Server → Room | `{ event: "boss_state", room, bossHp }` |
| WS | `peer_joined` / `peer_left` | Server → Room | `{ event, playerId }` |
| WS | `GameCommand` | Client ↔ Room | `{ type, playerId, dx, dy, skill, ... }` |
| HTTP | `POST /leaderboard` | Client → Server | `{ name, bestFloor }` |
| HTTP | `GET /leaderboard` | Client → Server | Returns `{ leaderboard: [{ name, bestFloor }, ...] }` |
| HTTP | `GET /` | Client → Server | Returns `{ service: "shadow_gates_coop", online, rooms }` |

---

## 4. Assets, Tools & Launch Scripts
| Path | Purpose |
| :--- | :--- |
| `assets/sfx/*.wav` | 6 bundled synthesized SFX files (`slash`, `dash`, `arise`, `domain`, `crit`, `level_up`) |
| `tool/generate_sfx.py` | Pure-Python generator for `assets/sfx/*.wav` |
| `tool/generate_icon.py` | Pure-Python generator for all 5 Android `mipmap-*/ic_launcher.png` icons |
| `run_game.bat` | Launcher menu (Windows, Chrome, Auto-connect Android, Tests) |
| `connect_phone.bat` | One-click mDNS wireless ADB reconnect for paired `RMX3850` |

---

## 5. Automated Verification Suite (`test/`)
- **`test/widget_test.dart`:** Title→Hub RTL + live EN toggle, E-Rank entry/combat/pause/boss/pity, Forge/salvage/story/save round-trip, Biome hazards, `Lv.0` start/gathering/Silver exchange/Quest claim, Shadow Evolution & Potions, 6 slots & Set Bonuses, Abyss Tower, Co-op peer sync, XP curve & Daily Trial, Sub-Evolutions & Weekly Affix, Achievements/Settings/Reset, Skill Tree, Equip Best, Auto-Battle, Hunter Pass, Stat Respec.
- **`test/layout_audit_test.dart`:** Zero-overflow/zero-exception audit of every screen and tab at both **`1280×720` desktop** and **`844×390` mobile landscape** in **Arabic RTL**.
- **Current Result:** `dart analyze server/coop_server.dart` (**0 issues**), `flutter analyze` (**0 issues**), `flutter test` (**35/35 passed**).
