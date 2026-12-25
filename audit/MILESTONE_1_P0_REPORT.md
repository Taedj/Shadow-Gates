# MILESTONE_1_P0_REPORT.md — P0 Stability & Data Integrity

> **Date:** `2026-12-24`  
> **Scope:** Milestone 1 P0 fixes only (no UI redesign, no Flame migration, no P1 modularization, no AI Visual Factory, no phone deployment).  
> **Git Checkpoint:** Initialized repository and committed baseline `"Checkpoint: pre-Milestone 1 P0 baseline"` prior to edits.

---

## 1. Problems Fixed

1. **R-01 (P0) — Save Storage Reliability:** Replaced relative-path `File('shadow_gates_save.json')` with `shared_preferences: 2.5.6` (`shadow_gates_save_v1`) with error logging and one-time desktop legacy migration.
2. **R-02 (P0) — Android Release `INTERNET` Permission:** Added `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml`.
3. **R-03 (P0) — Loot Rarity Math Bug:** Replaced flat subtraction in `_rollRarity()` with normalized multiplicative luck scaling (`GameSimulation.computeAdjustedDropOdds`).
4. **R-04 (P0) — Co-op Server Non-Breaking Hardening:** Added payload/body size limits, sliding-window rate limiting, room ID validation, server-stamped `playerId`, `dx/dy` & `boss_damage` clamping, ping/error cleanup, and leaderboard sanitization.
5. **R-06 (P1) — Persistent `_serial` & Async Saves:** Persisted `serial` in save JSON, added legacy v1 regex scan to avoid duplicate IDs, and moved saves off synchronous UI-thread file writes.
6. **R-15 (Partial) — Verified Data & Localization Bugs:**
   - Removed erroneous `itemsCrafted++` from `debugForceEpicDrop()`.
   - Implemented calendar-day delta check in `ensureDailyReset()` so `dailyStreak` resets to `0` when more than 1 calendar day is skipped.
   - Fixed `FloatingText` in `dungeon_painter.dart` to respect `AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr`.
7. **Settings & Web Persistence (`R-07`/`R-11` partial):** Persisted `sfxEnabled` and `autoBattleEnabled` in save JSON; synced `SfxService.enabled` on load; updated `web/manifest.json` (`orientation: landscape`, Shadow Gates branding/theme).
8. **R-16 (P3) — Repo Hygiene:** Added `shadow_gates_save.json` and `server/leaderboard.json` to `.gitignore`.

---

## 2. Root Causes

- **R-01:** Relative file path resolved to a read-only directory on Android/iOS, and empty `catch (_) {}` hid every failure.
- **R-02:** `INTERNET` permission existed only in `src/debug/`, leaving release APK/AAB builds unable to open sockets or HTTP connections.
- **R-03:** Subtracting `dropBonus * 0.18` from `rng()` and clamping to `0.0` before checking `mythic` first turned a large share of rolls into guaranteed Mythics at high `PER`/`Fortune Eye`.
- **R-04:** Relay server trusted raw client payloads, allowed unbounded messages/rooms, and never cleaned up empty rooms on socket errors.
- **R-06:** `_serial` always re-initialized to `1` on restart, risking duplicate `item.id` / `shadow.id` values across sessions.
- **Daily Streak:** `dailyStreak` incremented on claim but never checked how many calendar days had elapsed since `dailyDateKey`.

---

## 3. Files Modified

| File | Purpose |
| :--- | :--- |
| `pubspec.yaml`, `pubspec.lock`, `windows/flutter/generated_plugins.cmake` | Added `shared_preferences: 2.5.6` |
| `lib/engine/save_store.dart` | `SharedPreferences` save/load, `init()`, `lastError`, legacy migration, `resetForTesting()` |
| `lib/engine/save_store_io.dart` | Desktop-only `loadLegacySave()` with error logging |
| `lib/engine/save_store_stub.dart` | Web stub returning `null` for legacy desktop file |
| `lib/main.dart` | `await SaveStore.init()` before `runApp` |
| `lib/engine/game_controller.dart` | Sync `SfxService.enabled = sim.sfxEnabled` after load |
| `android/app/src/main/AndroidManifest.xml` | Added `INTERNET` permission to main manifest |
| `lib/core/systems/simulation.dart` | `computeAdjustedDropOdds`, `ensureDailyReset`, `debugForceEpicDrop`, `serial`, `sfxEnabled`, `autoBattleEnabled` |
| `lib/engine/dungeon_painter.dart` | `FloatingText` uses `AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr` |
| `lib/ui/settings_panel.dart` | Bound SFX switch to `sim.sfxEnabled` and incremented `saveVersion` |
| `lib/ui/game_screen.dart` | Incremented `saveVersion` on `AUTO` toggle |
| `server/coop_server.dart` | Non-breaking input validation, rate limits, clamping, room/socket cleanup |
| `web/manifest.json` | Landscape orientation & Shadow Gates branding |
| `test/milestone1_p0_test.dart` | New regression test suite (7 tests) |
| `gdd/COMPASS.md`, `gdd/04_*.md`, `gdd/06_*.md`, `audit/TECHNICAL_RISKS.md` | Living docs updated |

---

## 4. Implementation Details

- **Multiplicative Drop Odds (`R-03`):**
  - `bonus = dropBonus.clamp(0.0, 0.90)`
  - `rarityLuckScale`: `common: 0.0`, `uncommon: 0.25`, `rare: 0.60`, `epic: 1.10`, `legendary: 1.60`, `mythic: 2.10`
  - Each non-zero base probability is multiplied by `1.0 + bonus * rarityLuckScale[r]`, then normalized so total equals `1.0`. Zero base probabilities stay `0.0`.
  - `_rollRarity()` rolls an unbiased `_rng.nextDouble()`.
- **Daily Streak Boundary (`ensureDailyReset`):**
  - Same local calendar date → no change.
  - `dayDiff == 1` → resets daily counters & claim flag, **preserves** `dailyStreak`.
  - `dayDiff > 1` → resets daily counters, claim flag, **and** `dailyStreak = 0`.
- **Co-op Server Hardening (`R-04`):**
  - `maxMessageBytes = 4096`, `maxBodyBytes = 1024`, `maxMsgsPerSecond = 60` per-client window.
  - `roomPattern = ^[a-zA-Z0-9_-]{1,32}$`.
  - `allowedRelayTypes`: `move`, `skill`, `arise`; server overwrites `playerId` and clamps `dx/dy` to `-1..1`.
  - `boss_damage` clamped to `0..500.0`; ignores `NaN`, `Infinity`, and `<= 0`.
  - `pingInterval = 25s`, `onError` handler, automatic deletion of empty non-default rooms.
  - Leaderboard `name` sanitized (max 24 chars), `bestFloor` clamped `0..10000`.

---

## 5. Save Migration Compatibility

- **Format:** Remains `version: 1` JSON stored under `SharedPreferences` key `shadow_gates_save_v1`.
- **Legacy Desktop Migration:** On Windows/macOS/Linux, if `shadow_gates_save_v1` is absent, `SaveStore.init()` reads legacy `shadow_gates_save.json` once and persists it into `SharedPreferences`.
- **Legacy v1 Missing Fields:** `serial`, `sfxEnabled`, and `autoBattleEnabled` default safely when absent. Missing `serial` triggers a regex scan (`RegExp(r'_(\d+)')`) across `equipped`, `inventory`, and `shadows` IDs so new items/shadows never collide with existing IDs.

---

## 6. Tests Added (`test/milestone1_p0_test.dart`)

1. `R-01` `SaveStore` simulated restart: save → clear cache → re-init → exact JSON restored.
2. `R-03` Base odds match published table and sum to `1.0` for every gate rank.
3. `R-03` High `PER` + `Fortune Eye` 3/3 improves quality without guaranteeing Mythic in E-Rank.
4. `R-03` Statistical/determinism check with identical seeds and max drop bonus.
5. `debugForceEpicDrop()` does not increment `itemsCrafted`.
6. `dailyStreak` persists on same day and consecutive day (`+1`), resets after skipped day (`+2`).
7. `_serial` persists across save/load and avoids duplicate IDs on legacy v1 saves.

---

## 7. Tests Executed & Results

| Command | Result |
| :--- | :--- |
| `dart analyze server/coop_server.dart` | **No issues found!** |
| `flutter analyze` | **No issues found!** (`38.2s`) |
| `flutter test` | **42/42 passed!** (`35` existing + `7` new Milestone 1 tests) |

> **Important Note on On-Device Persistence Testing:**  
> Real Android (`RMX3850`) app-restart and Chrome/Web page-refresh persistence tests were **not** executed in this milestone per the project constraint (*do not build/deploy to the Android phone until explicitly requested*). Only automated `SharedPreferences` mock restart verification ran.

---

## 8. Remaining Risks

- **R-01 (Device check pending):** Needs manual restart verification on Android and Web when approved.
- **R-04 (Major):** `server/coop_server.dart` still lacks TLS (`wss://`), authentication, and server-authoritative combat/loot state.
- **R-05 (P1):** `simulation.dart` (`2,481+` lines) and `game_screen.dart` (`1,134` lines) remain monolithic.
- **R-07 (P1):** Web WebSocket transport (`ws_transport_stub.dart`) still unimplemented.
- **R-08 (P1):** Android release signing still uses debug keys.
- **R-11 (P2):** Bundled `assets/sfx/*.wav` files are not yet played (only `SystemSound`).
- **R-15 (Partial):** `Mini-Radar` `SafeArea`/RTL adjustment remains pending.

---

## 9. Co-op Security Recommendations (Future Breaking Redesign)

Before any public or cloud multiplayer release, approve a protocol redesign introducing:
1. **Transport & Auth:** Terminate TLS (`wss://`) via reverse proxy; issue signed short-lived session tokens (JWT or opaque token) instead of trusting client identity.
2. **Server-Authoritative State:** Move boss HP, damage calculation, skill cooldowns, drops, and currency changes to the server simulation; clients send **intents** (`move`, `skill`, `arise`) only.
3. **Command Validation & Anti-Cheat:** Validate cooldowns, MP cost, range, and movement speed deltas per player tick.
4. **Room & Connection Lifecycle:** Add max rooms, max players/room, idle room TTL eviction, and per-IP connection throttling.
5. **Client Trust Boundary:** Treat client-submitted leaderboard scores as untrusted until computed server-side from verified Tower runs.

---

## 10. Updated COMPASS Progress

Updated in [COMPASS.md](../gdd/COMPASS.md):
- **Core Simulation & Math:** `80%` → **`88%`** (`Tested`)
- **Items / Forge / Economy:** `80%` → **`88%`** (`Tested`)
- **Audio & Haptics:** `30%` → **`40%`** (`In Progress`)
- **Save / Persistence:** `40%` → **`80%`** (`Tested` — device restart pending)
- **Mobile & Platform Readiness:** `50%` → **`70%`** (`In Progress`)
- **Multiplayer & Backend:** `30%` → **`45%`** (`In Progress`)
- **UI / UX & Localization (AR/EN):** `80%` → **`82%`** (`Verified`)

---

**Milestone 1 complete. Stopping here and awaiting your approval before starting P1 modularization or rendering changes.**

---

## 11. Milestone 1.2 Corrections & Clarifications (Post-Review, 2026-12-24)

The sections above are preserved as the historical Milestone 1 record. The following statements were incomplete or superseded by Milestone 1.2; see `audit/MILESTONE_1_2_REPORT.md` for full evidence.

- **Test count:** `42/42` was the Milestone 1 snapshot. After Milestone 1.2, `flutter test` is **69/69 passing** (42 existing + 27 new in `test/milestone1_2_test.dart`), with `flutter analyze` and `dart analyze server/coop_server.dart` both **0 issues**.
- **Save lifecycle (R-01) — Milestone 1 gap:** Milestone 1 did not serialize overlapping writes, retry failed saves, guarantee completion for every save request, track dirty/pending state, or prevent a stale success from clearing a newer failure. Milestone 1.2 implements these in `SaveStore` (`SaveStatus`, `hasPendingSave`, `lastError`, sequence numbers, single-flight latest-wins write, bounded retry backoff `500ms → 1s → 2s`, exception containment). `GameController` now updates `lastSavedSimVersion` only after confirmed persistence and exposes `retryPendingSave()`. **Status: `Unit-Tested`; not `Device-Verified`.**
- **Corrupt import handling (R-06/R-15) — Milestone 1 gap:** Milestone 1 `importSaveJson` ignored failures and could partially mutate state. Milestone 1.2 validates the entire version-1 snapshot before mutation (`validateSaveJson` / `_ParsedSave.parse`), applies defaults for missing optional sections on non-fresh simulations, rolls back on apply failure, sets `lastImportError`, and `GameController` sets `saveLoadError`, blocks auto-save (`isSaveBlocked`), and preserves the original corrupt save.
- **Legacy desktop migration (R-01) — Milestone 1 gap:** Milestone 1 read and persisted legacy JSON without validating it first, could erase migration errors, and had no migration marker. Milestone 1.2 validates legacy JSON before writing, persists to `SharedPreferences` before writing the non-destructive sibling `shadow_gates_save.json.migrated` marker, never deletes/overwrites the original file, surfaces `LegacyMigrationResult` (`notNeeded`/`success`/`readFailed`/`invalidJson`/`persistFailed`/`markerFailed`), and keeps the relative CWD path limitation documented.
- **Daily streak (`R-15`) — Milestone 1 detail corrected:** Milestone 1 used `difference().inDays` on local dates, which is DST-sensitive. Milestone 1.2 normalizes local calendar dates to UTC date-only values (`DateTime.utc(y, m, d)`), validates stored `dailyDateKey` (malformed resets streak), preserves streak on a backward clock while resetting daily counters, and covers consecutive/skipped/month/year/leap/DST cases.
- **Loot odds (`R-03`) — Milestone 1 edge gaps:** Milestone 1 clamping did not define `NaN`/`±Infinity` behavior and could fall back to a zero-probability rarity (`common` in RED). Milestone 1.2 maps `NaN`/`-Infinity` bonus to `0.0` and `+Infinity` to `0.90`, keeps zero-probability rarities at `0.0`, adds `rollRarityFromOdds()` with positive-probability fallback, and adds deterministic seeded rarity-roll tests (`debugRollRarity`). Constants/base tables unchanged.
- **R-04 wording:** Milestone 1 described a "sliding-window" rate limit; the implementation is a per-client **fixed 1-second window** (`maxMsgsPerSecond = 60`) with a boundary burst risk. The server remains a **LAN/local prototype only**, not `Production-Ready`; TLS (`wss://`), authentication, server-authoritative combat/loot, bounded connections/rooms/body buffering, and leaderboard trust remain `Blocked` pending protocol redesign approval.
- **P0 test #4 wording:** What was described as a statistical/determinism check is now a deterministic seeded 20,000-sample rarity distribution check using `debugRollRarity` against adjusted E-Rank odds with tolerance bounds (replaced in Milestone 1.2).
- **Test hermeticity:** `SaveStore.configureForTesting` now defaults the legacy loader to `() => null` so tests never read or mark a developer's root `shadow_gates_save.json`; `.migrated` was added to `.gitignore`. The original ignored root save file was never deleted or overwritten.
- **Unchanged verification boundary:** No Android build/install/restart, Web browser reload, or Windows desktop process-restart verification was executed. `Device-Verified` and `Production-Ready` remain unclaimed.
