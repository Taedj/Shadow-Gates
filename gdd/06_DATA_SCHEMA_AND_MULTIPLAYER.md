# 06 — Data Schema, Commands, Multiplayer & Tooling

> **Source files:** `lib/core/models/commands.dart`, `lib/core/systems/simulation.dart`, `lib/engine/save_store*.dart`, `lib/engine/ws_transport*.dart`, `server/coop_server.dart`, `server/Dockerfile`, `tool/*.py`, `test/*.dart`

---

## 1. Local Save Schema (`shadow_gates_save_v1` in `SharedPreferences` — `version: 1`)
Persisted through `SaveStore` (`shared_preferences`) on the host projects present in this repository (`android/`, `web/`, `windows/`). The plugin also targets iOS/Linux/macOS, but those host shells are not scaffolded or verified here. `GameController._autoSaveIfNeeded()` requests a save whenever `sim.saveVersion` advances; each request is queued, serialized, and completion-tracked (see Save Lifecycle below). Save errors are logged with `debugPrint` and exposed through `SaveStore.lastError`, `SaveStore.saveStatus`, `SaveStore.hasPendingSave`, and `GameController.saveLoadError` (never silently swallowed).

```json
{
  "version": 1,
  "serial": 1,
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
  "settings": {
    "autoAimEnabled": true,
    "hapticsEnabled": true,
    "sfxEnabled": true,
    "autoBattleEnabled": false
  },
  "tower": { "currentFloor": 1, "bestFloor": 0 }
}
```
*Backward compatibility: loading legacy v1 saves without `serial` scans existing `equipped`, `inventory`, and `shadows` IDs (`RegExp(r'_(\d+)')`) to advance `_serial` past the highest existing number and prevent ID collisions. Missing optional fields use compatible defaults, and a valid import fully replaces the simulation's prior optional state.*

### Save Lifecycle (`SaveStore`, Milestone 1.2)
- **Single-flight latest-wins queue:** At most one platform write is in flight. Overlapping `save(json)` calls never overlap; a newer payload supersedes a stale pending payload while older callers still receive a defined completion.
- **State tracking:** `SaveStatus` is `idle` / `saving` / `retrying` / `failed`; `hasPendingSave` is true while the latest requested payload is not yet confirmed persisted. `SaveStore.load()` returns only confirmed persisted JSON (last durable value), never an in-flight/failed payload.
- **Bounded retry/backoff:** Default retries wait `500ms → 1s → 2s`, then stop in `failed` with the payload still pending for explicit retry via `SaveStore.retryPending()` / `GameController.retryPendingSave()`. Sequence numbers prevent an older success from clearing a newer failure error (`lastError`).
- **Controller confirmation:** `GameController` updates `lastSavedSimVersion` only after `SaveStore.save` confirms success. A failed save leaves the version unsaved and does not pretend progress is stored.

### Save Import Validation & Recovery (`GameSimulation`)
- `GameSimulation.validateSaveJson(raw)` / `importSaveJson(raw)` parse and validate the **entire** version-1 snapshot before applying any mutation. Required `level` and `version == 1` are checked; sections must have valid types, enum names, finite numeric values, bounded counters, and list sizes. Invalid/corrupt saves leave the simulation unchanged and set `lastImportError`.
- Missing optional sections/fields default safely; when present, all sections replace prior state. Legacy v1 saves missing `serial`, `settings.sfxEnabled`, or `settings.autoBattleEnabled` still load.
- `GameController` checks the import result. If a persisted save exists but fails validation/import, it sets `saveLoadError`, logs the failure, **blocks auto-save** (`isSaveBlocked == true`), and leaves the original persisted save untouched so a fresh simulation cannot silently overwrite it.

### Legacy Desktop Migration (`save_store_io.dart`)
- Occurs only during `SaveStore.init()` when `SharedPreferences` has no save. Reads `shadow_gates_save.json` relative to the process working directory (documented CWD limitation; Android/iOS skip legacy file IO).
- Validates the full JSON with `GameSimulation.validateSaveJson` before writing. Invalid/unreadable legacy data is reported via `LegacyMigrationResult.invalidJson` / `readFailed` with `lastError` preserved (not erased by later init lines).
- Persisting to `SharedPreferences` must succeed before migration is considered successful. Only then is a sibling non-destructive `.migrated` marker written. The original legacy file is **never deleted or overwritten**.
- A successful marker prevents stale legacy data resurrection on later launches. If the marker write fails, status is `LegacyMigrationResult.markerFailed` with a warning in `lastError`; retry can mark it without rewriting the already-persisted save.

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
> **Status:** LAN / local prototype only — not `Production-Ready`. Do not expose publicly without the approved TLS/auth/server-authority redesign.
- **Run locally:** `dart run server/coop_server.dart` (`ws://0.0.0.0:8080/ws`)
- **Cloud container:** `server/Dockerfile` (`FROM dart:stable`, exposes `8080`)
- **Persistent ranking file:** `server/leaderboard.json` (auto-saved top 50 sorted by `bestFloor` descending)
- **Milestone 1 Hardening (Non-breaking guards):**
  - `maxMessageBytes = 4096`, `maxBodyBytes = 1024`, `maxMsgsPerSecond = 60` per-client **fixed 1-second window** (not a true sliding window; burst boundary risk remains).
  - Room ID sanitization (`^[a-zA-Z0-9_-]{1,32}$`).
  - Allowed relay command types: `move`, `skill`, `arise`; server stamps `playerId` and clamps `dx/dy` to `-1..1`.
  - `boss_damage` clamped to `0..500.0` (ignores `NaN`/`Infinity`/`<= 0`).
  - `socket.pingInterval = 25s`, `onError` handling, and automatic cleanup of empty non-default rooms.
  - Leaderboard `name` sanitized (max 24 chars) and `bestFloor` clamped (`0..10000`).
  - **Still pending / Blocked on protocol redesign approval:** TLS (`wss://`), session authentication, server-authoritative combat/loot state, bounded connections/rooms, body buffering limits, and leaderboard trust. Remaining risks are recorded in `audit/MILESTONE_1_2_REPORT.md` and `audit/TECHNICAL_RISKS.md`.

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
- **`test/milestone1_p0_test.dart`:** 7 P0 regression tests (mock-restart save/load, published odds + max-luck deterministic rarity rolls, zero debug metric increment, calendar-safe daily streak, serial persistence/legacy ID scan).
- **`test/milestone1_2_test.dart`:** 27 Milestone 1.2 integrity tests: consecutive/overlapping saves, controlled completion order, bounded retries, failed save recovery, writer exception containment, sequence-safe error state, legacy migration success/failure/invalid/marker status, atomic import rejection/no partial mutation, historical v1 defaults/full replacement, serial collision prevention, calendar/DST/leap-year/backward-clock daily boundaries, non-finite/excessive/negative loot bounds and positive-probability fallback, deterministic positive-probability rarity rolls, and `GameController` save-version/import-recovery behavior.
- **Current Result (Milestone 1.2):** `dart analyze server/coop_server.dart` (**0 issues**), `flutter analyze` (**0 issues**), `flutter test` (**69/69 passed**; unit/widget/mock-test coverage only — no real device or browser persistence run).
