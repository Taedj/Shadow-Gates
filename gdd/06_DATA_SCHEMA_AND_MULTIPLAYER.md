# 06 — Data Schema, Commands, Multiplayer & Tooling

**Solo P6 economy · Unit-Tested** · Save v1 adds optional `forgeCost` to equipped and inventory gear. When present it carries integer `gold` (0–100,000,000) and `shards` (0–1,000,000) paid at creation. Loading a malformed price rejects the save atomically. Items without the field retain legacy salvage because their original purchase price cannot be reconstructed. The next standard client targets build 20+. Reverting catalog data keeps saved prices. Older APKs can omit the field when rewriting a save. [Gear](../lib/core/models/item.dart) · [Save tests](../test/campaign_economy_test.dart)

**Solo P6 · Unit-Tested** · Android `bundleStorage` provides `packageId` alongside the directory and version code. The embedded loader requires `com.shadowgates.shadow_gates.campaign`. It reads the APK's schema 1 descriptor and payload through the dev validator, then opens the committed slot before restoring a v1 character. A compatible checkpoint resumes. A changed world or engine revision returns the character to a safe origin, refunds a paid admission once and clears the stale run on save. [Startup](../lib/engine/dev_bundle_sync.dart) · [Regression](../test/campaign_acceptance_test.dart)

**Solo P5 · Unit-Tested** · In engine schema 1, source ranks E–S can link `trialCampId`, `trialQuestId` or both. The latter names an enabled `reportDungeon` quest for the same rank. Exit evidence plus either credential settles one `trial.<target>` receipt. Existing v1 Tower floors and story receipts survive rollback. Target a build 18+ development bundle. [Parser](../lib/core/models/engine_config.dart)

`towerBands` accepts up to 64 entries keyed by `[a-z][a-z0-9_]{0,47}`. Each requires a rank and a first floor in 1–1,000,000. The inclusive last floor defaults to 1,000,000. A single floor overlays one range. Two ranges or two single floors cannot overlap. Optional fields include `layout`, `seed`, `arena`, `difficultyCap`, `rewardCap`, `healPercent`, `hazards`, `lootRank`, `gold`, `silver`, `crystals` and `shards`. Seed runs from 0 to 2,147,483,647, healing from 0 to 100 and currency overrides from 0 to 1,000,000. Explicit `arena: null` selects generated geometry. Removing a rule restores the covering range or original floor logic. [Fixture](../test/fixtures/solo_campaign/content/gameplay/engine.json)

**Solo P4 · Unit-Tested** · For source ranks E through B, optional `waves.<rank>.dungeon.trialCampId` references an enabled camp. Optional integer `trialXp` defaults to 0 and accepts up to 10,000,000. A trial requires a build 18+ development bundle. Save v1 reuses `seenStoryIds` for `trial.<target rank>`. Existing exit, camp and clue evidence is reconciled on hub load. A rollback to a definition without that trial restores the ordinary clear requirement and retains earned XP and its receipt. [Runtime](../lib/core/systems/roaming_gates.dart)

**Solo P3 and first P4 region · Unit-Tested** · Engine schema 1 supports 1–15 `entrance.alternatives`, each with map and spawn IDs, optional `arrivalId` and weight 1–100. Use `closedSeconds: 0`, optional `delaySeconds` from 0 to 86400 and an optional E–A `guide` with city NPC ID, price, currency and enabled flag. Optional v1 keys `gatePlacements`, `guideRides` and `guideArrival` retain placement, discovery, delay and paid arrival. Older saves start at the primary marker. [Reader](../lib/core/systems/roaming_gates.dart)

**Solo P2 · Unit-Tested** · World schema 6 adds optional `dungeon: true` for a custom combat map. Engine schema 1 links `waves.<rank>.dungeon` to that map, a timed `entrance`, wave `spawnId` values and distinct `checkpointId`, `bossSpawnId` and `exitId`. `rescueId` enables optional `survivorId` and `rescueMessageId`. `reportDungeon` needs `scoutId`, `gateRank`, `targetCount: 1` and a message. [Example](../test/fixtures/solo_campaign/content/gameplay/engine.json)

Save v1 adds optional `dungeonRun` with rank, map, seed, world and engine revisions, origin coordinates, last step, rescued flag and defeated slots in the unfinished room. Save slots are internal to prevent duplicate kill payments. Incompatible revisions recover at the old origin or Main City. Permanent exit, rescue and report evidence lives in `seenStoryIds` alongside existing quest claims. Keep all referenced IDs stable. [Recovery tests](../test/dungeon_route_test.dart)

**Solo P1 · Build 17 target** · Engine schema 1 accepts up to 64 optional `camps` keyed by stable lowercase IDs. Each enabled row specifies `mapId`, captain `spawnId`, `waves` and a boss. Rank defaults to E, radius to 10 (3–48), and `respawnSeconds` to 120 (1–86400). Pack `spawnId` defaults to the captain's location. `patrolId` and `alarmId` refer to Scene spawns. An alarm adds 1–6 guards, default 2. `scoutId` links an interactive NPC. `clues` accepts up to eight distinct schema 6 landmark IDs. A `clearCamp` quest needs an enabled `campId`. [Example](../test/fixtures/solo_campaign/content/gameplay/engine.json)

Save v1 stores `clue.<camp>.<landmark>` and `camp.<id>` in `seenStoryIds`, the reward in `quests.claimedQuestIds` and optional `campRespawns` as UTC epoch seconds by ID. Missing timers default to empty. The current pack resets on reload. Keep camp, NPC, landmark and quest IDs stable over revisions for continuity. Restore a prior compatible snapshot at a higher bundle revision for rollback. Restoring the original IDs recovers existing credit. [Save and rollback tests](../test/camp_combat_test.dart)

**Solo P0 · Build 17 target** · Engine schema 1 accepts the enabled quest metric `clearGateRank` with required `gateRank` of `e`, `d`, `c`, `b`, `a`, `s` or `red`. The Builder initially selects E. Bundle validation requires minimum build 17. Older readers reject the unknown metric, so use an isolated compatible bundle. Save v1 uses `economy.gateClears` and `quests.claimedQuestIds`. The legacy fallback for saves missing the rank map credits historical clears to E. Keep the quest ID stable across updates to retain its receipt. [Compatibility tests](../test/engine_sync_test.dart)

**Build 16 · Authoring extensions** · Catalog schema 1 accepts up to 32 entries per table in `classDesigns`, `gearDesigns` and `gearSets`. Names require both languages and stable IDs. Save v1 optionally carries `classDesignId` and item `designId`. Class and Forge commands serialize `designId`. Engine schema 1 adds `waves.<rank>.entrance`, `layout`, `hudTheme`, `menuOrder` and up to 64 System Message triggers. One-time receipts use `event.<messageId>` in `seenStoryIds`. Removing an optional field restores its default. Preserve IDs when rolling a definition forward. [Capability registry](../lib/core/models/capability_registry.dart) · [Map contract](WORLD_MAP_CONTRACT.md)

**Build 16 · Optional schema 1 fields** · Engine adds combat prefab `inherits` and `retired`, encounter `layoutSeed`, skill `pattern`, `hudAnchors` pairs in 0–1, `largeActionLabels`, quest `revealGate` in `mapId/objectId` form and System Message `achievement` and `inCodex`. Achievement grants use `studio.<messageId>` in the existing claimed achievement set. Catalog adds `classCaps` and `requiresNode` per skill node and `qualityPct` per recipe. Omitted fields preserve legacy behavior. [Example engine](../test/fixtures/engine/gameplay.json) · [Example catalog](../test/fixtures/engine/economy.json)

**Build 16 · Compatible extensions** · Engine schema 1 accepts optional `skillBindings`, `hudPreset`, interactive NPC prefabs, per-rank `enabled` and `tower` flags and up to 64 enabled quests. NPCs reference a real map/spawn and unique message. The dev bundle and checkout validate the references. Catalog schema 1 adds optional `forge.<rarity>.slot` and `keyPackCost`. These features and schema 6 landmarks require dev bundles targeting build 16+. Save v1 retains `studio.<id>` and `choice.<group>` in `quests.claimedQuestIds` and `npc.<prefab>` and `result.studio.<id>` in `seenStoryIds`. IDs survive temporary content removal. [Validation cases](../test/delivery_validation_check.dart)

> **Source files:** `lib/core/models/commands.dart`, `lib/core/systems/simulation.dart`, `lib/engine/save_store*.dart`, `lib/engine/ws_transport*.dart`, `server/coop_server.dart`, `server/Dockerfile`, `tool/*.py`, `test/*.dart`

---

## 1. Local Save Schema (`shadow_gates_save_v1` in `SharedPreferences` — `version: 1`)

M2.6 keeps the active map, discovered landmarks and Gate/Tower return coordinates in memory for the session. Movement and door travel preserve the serialized profile and its save counter. A fresh simulation starts at the city origin after loading a v1 profile.

Local source retains per-map discoveries during quick return to the city. Applying a world or resetting progress clears the discovery sets. This runtime correction uses the existing save and world schemas.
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
- **Skill rank compatibility** · The v1 reader accepts integer ranks 0–50 independently of the current catalog. Export retains earned ranks. Downgrade and offline fallback cap active effects, and restoring a compatible cap reactivates saved progress. Older readers reject ranks above 3. Use the updated reader when rolling back content. [Compatibility tests](../test/content_sync_test.dart)
- `GameController` checks the import result. If a persisted save exists but fails validation/import, it sets `saveLoadError`, logs the failure, **blocks auto-save** (`isSaveBlocked == true`), and leaves the original persisted save untouched so a fresh simulation cannot silently overwrite it.

### Legacy Desktop Migration (`save_store_io.dart`)
- Occurs only during `SaveStore.init()` when `SharedPreferences` has no save. Reads `shadow_gates_save.json` relative to the process working directory (documented CWD limitation; Android/iOS skip legacy file IO).
- Validates the full JSON with `GameSimulation.validateSaveJson` before writing. Invalid/unreadable legacy data is reported via `LegacyMigrationResult.invalidJson` / `readFailed` with `lastError` preserved (not erased by later init lines).
- Persisting to `SharedPreferences` must succeed before migration is considered successful. Only then is a sibling non-destructive `.migrated` marker written. The original legacy file is **never deleted or overwritten**.
- A successful marker prevents stale legacy data resurrection on later launches. If the marker write fails, status is `LegacyMigrationResult.markerFailed` with a warning in `lastError`; retry can mark it without rewriting the already-persisted save.

---

## 2. All `CommandType` Actions (29 Total)
| Group | Commands |
| :--- | :--- |
| Movement & Combat | `move`, `skill`, `arise`, `useHpPotion`, `useMpPotion` |
| Navigation | `enterGate`, `enterTowerFloor`, `returnHub`, `travelDoor` (local, validates `doorId` against the nearby door) |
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

Double-click [publish_github.bat](../publish_github.bat) on `main` for a combined source update, Builder deployment and Android debug release. The [publisher workflow](GITHUB_CONTENT_DELIVERY_PLAN.md#publish-the-apk-and-builder-together) covers automatic versioning, local checks and interrupted uploads. Both validator commands default to the current checkout.

Before running `build_apk.bat --no-pause`, check that `flutter.versionName` and `flutter.versionCode` in `android/local.properties` match the version in `pubspec.yaml`. The script invokes Gradle directly. Verify the finished APK with `aapt dump badging` and `apksigner verify --print-certs`. [Build 11 verification](../audit/GITHUB_DELIVERY.md#local-android-debug-build-11--2026-12-28)

Use [prepare_apk_update.py](../tool/prepare_apk_update.py) to generate the [GitHub Releases index](GITHUB_CONTENT_DELIVERY_PLAN.md#apk-updates-from-github-releases) for `Taedj/Shadow-Gates`, the default repository for new debug builds. The debug title screen stores the URL in Android preferences named `apk_updates`. The `shadow_gates/apk_updates` channel downloads the APK to private cache. The debug manifest grants temporary read access through a FileProvider limited to the verified update directory. Player progress uses its existing v1 save.

Local Builder and Android build 14 support same-map and cross-map gates with named arrivals in [schema 5 worlds](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5). Builds through 12 support at most schema 4. The local **Duplicate map** action exports the existing schema 5 format with a new map ID and rewired internal portals. Basic placement uses schema 2, rules and basic solids use schema 3, and extended zone data uses [schema 4](WORLD_MAP_CONTRACT.md#game-builder-exchange-v4). Build 5 reads through schema 3. The [local editor](../tool/world_editor/index.html) supports offline JSON exchange. Android debug Settings reads a selected document through the `shadow_gates/maps` channel. Ending a validated preview restores the world chosen for this session.

Standard Android builds refresh world, assets, catalog, locale and engine data independently. The controller pins the world at play entry. The asset loader installs overrides incrementally. The [opt-in debug adapter](../lib/engine/dev_bundle_sync.dart) pins all five domains at startup and stages updates for the next launch. [Engine delivery design](GAME_ENGINE_MASTER_PLAN.md#from-github-to-android)

[Map names](WORLD_MAP_CONTRACT.md#map-display-names) use the existing schema 1 `content/locale/strings.json` feed. Each `strings[map.nameKey]` entry stores `en` and `ar`. The Builder starts with an empty override set when the feed is absent. A higher revision with the override removed restores the default after refresh, including on a later cached launch. World revisions and save data are independent of these names.

Asset schema 1 uses lowercase slot IDs and up to 256 entries in 128 KiB. The local Builder exports digest-named staged media paths. Android checks byte length and the optional SHA-256 before decoding. The image limit is 4 MiB and the native WAV limit is 2,000,000 bytes. A complete update removes superseded image strips. [Asset controls and verification](../audit/BUILDER_ASSET_REVIEW.md)

The asset library extends schema 1 with optional Builder metadata. `builderCategories` defaults to an empty array of records with a stable string `id` and editable `name`. Each entry may have a string `builderName` and a category ID in `builderCategory`. Absence selects its original label and no category. `builderPreviews` defaults to an empty object keyed by `library.<type>.<id>` and optional action suffix, with the same media fields as an asset. The Builder includes previews in its count and byte limits. Android downloads the `assets` table only. Duplicating a library file into an available game slot uses that slot's existing runtime behavior. Existing manifests need no migration. [Library workflow](../audit/BUILDER_ASSET_REVIEW.md#asset-library)

The [debug WAV contract](../lib/core/models/dev_bundle_audio.dart) reuses schema 1 and the existing IDs `sfx.slash`, `sfx.crit`, `sfx.dash`, `sfx.domain`, `sfx.arise` and `sfx.level_up`. Each override points to a `.wav` file without sprite metadata. RIFF size and chunk boundaries must match. One PCM format chunk precedes one nonempty data chunk with whole frames, matching block alignment and byte rate. Accept 1–2 channels, 8 or 16 bits, 8,000–48,000 Hz, and at most 1,048,576 bytes of decoded PCM16 per cue. Existing image-only bundles need no migration.

Android debug build 12 with `SG_DEV_BUNDLES=true` uses `shadow_gates/sfx` method `loadBundle`. The `clips` map holds cue names without the `sfx.` prefix and their raw WAV bytes. With `activate=false` a successful probe releases the new IDs. With `activate=true` startup replaces the complete override set, including an empty set. The APK supplies omitted cues. An error discards the pending IDs. The independent feed uses `loadOverride` per cue. [Native batch](../android/app/src/main/kotlin/com/shadowgates/shadow_gates/BundleSounds.kt)

The local Scene Inspector opens the existing prop slot or offers a slot based on the object's full ID. Creating a placement alone leaves the manifest clean. Scene and the Android renderer use the same slot priority and ground pivot. Moving and scaling an object transforms its local collision points. Artwork transforms stay in the manifest and rotation stays on the map object. [Scene and Assets contract](WORLD_MAP_CONTRACT.md#scene-and-assets)

The local orientation controls store optional `rotationX` and `rotationY` on the map object. The existing `rotation` remains the screen-plane Z roll. The asset atlas stores directional frames under action keys such as `walk_up` and `walk_down` in the existing manifest. Both additions target Android build 12. [Placement and facing contracts](WORLD_MAP_CONTRACT.md#scene-and-assets)

`content/gameplay/engine.json` uses schema 1, a positive revision and a 128 KiB UTF-8 limit. Android consumes `skills.<id>.cooldown` for four built-in IDs. [Current coverage](GAME_ENGINE_MASTER_PLAN.md#what-connects-today) · [Five-feed validator](../tool/validate_content.dart) · [Shared locale parser](../lib/core/i18n/locale_document.dart)

The local and generated delivery validators check raw file sizes and share Android's Dart parsers. World schema versions must be integers. Malformed skill or prefab entries, invalid drop odds and non-string translations fail validation. Sparse skill overrides remain valid. Missing translations warn and allow fallback. [Parity checks](../test/delivery_validation_check.dart)

[Bundle descriptor schema 1](../lib/core/models/content_bundle.dart) caps the UTF-8 descriptor at 128 KiB, each file at 4 MiB and the complete declared payload at 32 MiB. It rejects duplicate and noncanonical file paths. Promotion requires the expected channel, a compatible Android build and verified content. A retry at the same revision must keep the bundle ID, build requirement and file digests unchanged.

The [local packager](GITHUB_CONTENT_DELIVERY_PLAN.md#package-a-development-revision-locally) and debug Android reader share document and dependency checks. The bundle ID is derived from sorted paths, file digests, lengths and minimum build. The channel sequence is independent of the payload ID, so a higher revision can point back to the same previous files.

Schema 1 adds optional display metadata `worldRevision`, `manifestRevision` and, for [reviewed promotion](GITHUB_CONTENT_DELIVERY_PLAN.md#review-and-promote-a-development-revision), `sourceCommit`. Older indexes still load. Android derives the clipboard report from the decoded startup snapshot and installed build. Its fields are `report: "sg-dev-v1"`, `buildCode`, `bundleId`, `revision`, `worldRevision` and `manifestRevision`. Builder comparison requires both revision fields in the channel index. The pasted values are a user-supplied observation.

The hosted `channels/dev.json` is revision 1 with minimum build 12 and bundle ID `bb41374078eb2ba07e64f29510276a4f1447756fe0d634d4f633643b76dd8117`. It contains world 68, manifest 51 and eight images. GitHub raw bytes matched all ten declared sizes and SHA-256 digests. Branch `main` has no protection rule. The [bundle disk cache](../lib/engine/content_snapshot_store.dart) keeps two files per channel. Each contains a four-byte big-endian descriptor length, 32-byte SHA-256 descriptor digest, UTF-8 descriptor and raw files in descriptor order. The debug `shadow_gates/maps` method `bundleStorage` supplies the installed build and `noBackupFilesDir/dev-bundles`. The reader checks lengths, digests, schemas and media decoding and can recover the previous compatible copy. A flushed temporary file replaces the inactive slot. Player saves use separate storage. [Activation and limits](GITHUB_CONTENT_DELIVERY_PLAN.md#development-bundle-mode)

In Android debug builds from build 3, [WorldMapSync](../lib/engine/world_map_sync.dart) downloads `content/maps/world.json` from `Taedj/Shadow-Gates` on `main`. The HTTPS request uses an eight-second deadline and rejects redirects. Published packages must cover every bundled map within 64 KiB. Only increasing revisions enter the cache. One `SharedPreferencesAsync` write stores the latest and previous JSON together under `shadow_gates_world_v1`. The controller takes a snapshot at the start of play. Player saves and LAN transport are independent of this cache.

| Path | Purpose |
| :--- | :--- |
| `content/maps/world.json` | Delivery requires both bundled maps and their original spawn IDs. Schema 5 permits additional maps and spawns. Authored gate destinations must resolve to valid arrivals. [Map contract](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5) |
| `assets/sfx/*.wav` | 6 bundled synthesized SFX files (`slash`, `dash`, `arise`, `domain`, `crit`, `level_up`) |
| `tool/generate_sfx.py` | Pure-Python generator for `assets/sfx/*.wav` |
| `tool/generate_icon.py` | Pure-Python generator for all 5 Android `mipmap-*/ic_launcher.png` icons |
| `run_game.bat` | Launcher menu (Windows, Chrome, Auto-connect Android, Tests) |
| `connect_phone.bat` | One-click mDNS wireless ADB reconnect for paired `RMX3850` |

---

## 5. Automated Verification Suite (`test/`)
- **`test/widget_test.dart`:** Title→Hub RTL + live EN toggle, E-Rank entry/combat/pause/boss/pity, Forge/salvage/story/save round-trip, Biome hazards, `Lv.0` start/gathering/Silver exchange/Quest claim, Shadow Evolution & Potions, 6 slots & Set Bonuses, Abyss Tower, Co-op peer sync, XP curve & Daily Trial, Sub-Evolutions & Weekly Affix, Achievements/Settings/Reset, Skill Tree, Equip Best, Auto-Battle, Hunter Pass, Stat Respec.
- **`test/layout_audit_test.dart`** checks Arabic RTL layouts at **`1280×720` Android tablet** and **`844×390` Android phone** in landscape.
- **`test/milestone1_p0_test.dart`:** 7 P0 regression tests (mock-restart save/load, published odds + max-luck deterministic rarity rolls, zero debug metric increment, calendar-safe daily streak, serial persistence/legacy ID scan).
- **`test/milestone1_2_test.dart`:** 27 Milestone 1.2 integrity tests: consecutive/overlapping saves, controlled completion order, bounded retries, failed save recovery, writer exception containment, sequence-safe error state, legacy migration success/failure/invalid/marker status, atomic import rejection/no partial mutation, historical v1 defaults/full replacement, serial collision prevention, calendar/DST/leap-year/backward-clock daily boundaries, non-finite/excessive/negative loot bounds and positive-probability fallback, deterministic positive-probability rarity rolls, and `GameController` save-version/import-recovery behavior.
- **`test/milestone2_5_test.dart`** covers 24 camera/localization cases and 47 world content and region-management cases. The region manager holds runtime state in memory.
- **`test/milestone2_5_step3_test.dart`** covers movement and boundaries, door validation, discovery, instance returns, reset and byte-identical saves after travel.
- **`test/milestone2_5_step4_test.dart`** covers seven controller and widget cases for camera follow, bounds, scene transitions, resize, pause, shake decay, and canvas repaint behavior.
- **`test/milestone2_5_step5_test.dart`** covers active-map rendering, the north door, Gate and Tower scenes, prop culling and deterministic depth ordering.
- **`test/milestone2_5_step6_test.dart`** covers six Android widget cases for touch movement, region changes, RTL/LTR layout, modal interruption and dungeon pause.
- **M2.5 Step 7** · `Unit-Tested` · 225/225 tests passed across the full suite. Flutter and server analysis found zero issues. See the [final report](../audit/MILESTONE_2_5_REPORT.md).
