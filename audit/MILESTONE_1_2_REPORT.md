# MILESTONE_1_2_REPORT.md — Save Integrity, Recovery & Regression Hardening

> **Date:** `2026-12-24`  
> **Scope:** Milestone 1.2 only — save persistence/lifecycle, recovery/error handling, import validation/migration, daily reset calendar safety, loot boundary handling, regression tests, and affected technical/GDD documentation.  
> **Not changed:** UI/game-screen redesign, Flame migration, rendering engine, gameplay/economy rebalancing, AI Visual Factory, Co-op protocol redesign, Android deployment, or unrelated refactors.  
> **No deployment, build, install, or on-device/browser verification was performed.**

---

## 1. Problems Addressed

1. **Overlapping saves could complete out of order or overwrite newer state** — replaced fire-and-forget writes with a single-flight latest-wins queue in `SaveStore`. At most one platform write is in flight; newer requests supersede stale pending payloads; stale payloads can never become the confirmed save.
2. **Save requests had no reliable completion, retry, or failure state** — every `save()` call now returns a future that always completes (`true` when its payload or a newer replacing payload is confirmed persisted, `false` if the latest write cycle fails after bounded retries). Failed saves retry with bounded backoff (`500ms → 1s → 2s`, then `SaveStatus.failed`) while keeping the dirty payload available for explicit `retryPending()`.
3. **Stale success could clear a newer error / unhandled async exceptions** — sequence numbers (`_latestRequestSeq`, `_persistedSeq`, `_errorSeq`) ensure an older success never clears a newer failure, and reader/writer/validator/marker exceptions are caught, logged, and surfaced via `lastError`.
4. **`GameController` marked progress saved before persistence succeeded** — `lastSavedSimVersion` now advances only after confirmed `SaveStore` success, and `retryPendingSave()` updates it only on success.
5. **Corrupt or malformed imports were silently ignored or partially applied** — `GameSimulation.importSaveJson` now validates the entire version-1 snapshot before mutating any state, rejects invalid data with `lastImportError`, rolls back defensively on apply failure, and fully resets missing optional sections to compatible defaults when importing into a non-fresh simulation.
6. **A failed import could be overwritten by auto-save** — `GameController` checks the import result, exposes `saveLoadError`, blocks auto-save (`isSaveBlocked`), and leaves the original persisted save untouched.
7. **Legacy desktop migration lacked validation, error preservation, and idempotence** — migration validates the legacy JSON before writing, only writes the `.migrated` marker after confirmed `SharedPreferences` persistence, preserves the original `shadow_gates_save.json` (never deletes/overwrites), reports explicit `LegacyMigrationResult` states, and supports marker retry without rewriting data.
8. **Historical v1 saves with missing optional fields could leave stale state** — absent sections (`economy`, `quests`, `settings`, `tower`, equipment/inventory/shadows/story/achievement collections, skill ranks, class/sub-evolution/stats) now apply defaults instead of preserving prior simulation values.
9. **Daily streak reset used local `Duration.inDays`** — `ensureDailyReset` now compares UTC-normalized calendar dates (`DateTime.utc(y, m, d)`), validates the stored date key, handles DST/leap/month/year boundaries, resets malformed keys, and preserves the streak (while resetting daily counters) when the clock moves backwards.
10. **Loot odds mishandled non-finite/excessive bonuses and zero-probability fallback** — `computeAdjustedDropOdds` explicitly handles `NaN`, `±Infinity`, negative and excessive values; `rollRarityFromOdds` skips zero-probability rarities and falls back to a valid positive-probability rarity (e.g., never `common` in RED). Base drop tables and luck scaling constants are unchanged.
11. **Existing tests were non-hermetic and one was statistically weak** — `SaveStore.configureForTesting` now isolates legacy loading by default so tests never read or mark a developer's root save files; the P0 rarity test was replaced with a deterministic seeded 20,000-sample check; the P0 daily reset test uses calendar-date construction.
12. **Docs overstated or mislabeled verification** — corrected status labels to distinguish `Implemented`, `Source-Verified`, `Unit-Tested`, `Device-Verified`, `Production-Ready`, and `Blocked`; documented that no device/browser verification has run and that Co-op production remains blocked.

---

## 2. Root Causes

- **Persistence queue:** `SaveStore.save` awaited `SharedPreferences.setString` directly with no in-flight tracking. Concurrent callers could overlap, a slow older write could finish after a newer one, and there was no retry/backoff or defined completion/error state. `lastError` was last-writer-wins, so stale successes could erase newer errors.
- **Controller version tracking:** `_autoSaveIfNeeded()` updated `_lastSavedVersion` immediately on requesting a save instead of on confirmed persistence, masking failures.
- **Import mutation:** Import parsed/converted fields inline while mutating simulation fields, so malformed input could throw mid-import after partial mutation; failures were swallowed; missing optional sections retained prior simulation state.
- **Migration:** Legacy desktop file read was treated as trusted input, written without prior validation, and had no marker; errors could be overwritten later in `init()`; the relative path was resolved against process CWD (unchanged, now documented).
- **Daily reset:** `DateTime` local-date `difference().inDays` is affected by 23h/25h DST days and did not validate stored keys.
- **Loot:** `dropBonus.clamp(...)` does not define `NaN` behavior meaningfully (`NaN` propagation), infinite bonuses were not explicitly mapped, and the old cumulative fallback returned `common` even when RED-gate base odds give `common` probability `0.0`.
- **Test isolation:** `configureForTesting` reset omitted hooks to `null`, which fell back to the real desktop legacy loader during tests with an empty store, reading/marking the developer's root `shadow_gates_save.json`.

---

## 3. Files Modified

| File | Change |
| :--- | :--- |
| `lib/engine/save_store.dart` | Serialized latest-wins single-flight writer, `SaveStatus` (`idle`/`saving`/`retrying`/`failed`), `hasPendingSave`, bounded retry/backoff, sequence-safe `lastError`, exception containment, controlled waiter completion, `LegacyMigrationResult` (incl. `markerFailed`), hermetic test hooks |
| `lib/engine/save_store_io.dart` | Legacy desktop reader throws/surfaces read errors; explicit relative-path CWD limitation; non-destructive `.migrated` marker helper; Android/iOS skip legacy file IO |
| `lib/engine/save_store_stub.dart` | Web legacy loader/marker stubs (`null` / `true`) matching the migration contract |
| `lib/engine/game_controller.dart` | Import result checking, `saveLoadError`, `isSaveBlocked`, `lastSavedSimVersion` updated only on confirmed saves, `retryPendingSave()`, save-future error handling |
| `lib/core/systems/simulation.dart` | `validateSaveJson` + `_ParsedSave` validation-first import, `lastImportError`, `_applyParsedSave` default reset/full replace, serial scan across all ID collections, UTC calendar-date `ensureDailyReset`, non-finite loot handling + `rollRarityFromOdds` + `debugRollRarity` |
| `test/milestone1_2_test.dart` | **New:** 27 regression tests across save lifecycle, legacy migration, atomic import/validation, daily reset, loot boundaries, and controller recovery |
| `test/milestone1_p0_test.dart` | Hermetic legacy loader in save test; calendar-date daily test; deterministic seeded rarity distribution test |
| `.gitignore` | Added `shadow_gates_save.json.migrated` alongside existing local runtime save artifacts |
| `gdd/COMPASS.md` | Living tracker updated to Milestone 1.2 statuses, evidence labels, 69/69 counts, changelog entry, report links |
| `gdd/00_INDEX.md` | Build/test counts and save/migration description updated |
| `gdd/04_ITEMS_LOOT_FORGE_AND_ECONOMY.md` | Documented loot bonus bounds, normalization, positive-probability fallback, deterministic roll helper |
| `gdd/05_QUESTS_ACHIEVEMENTS_AND_UI.md` | Documented DST-safe calendar reset rules, skipped-day reset, backward clock, malformed keys |
| `gdd/06_DATA_SCHEMA_AND_MULTIPLAYER.md` | Documented save lifecycle queue/retry, import validation/auto-save blocking, legacy migration/marker, corrected Co-op fixed-window wording and blocked production items, current test suite counts |
| `audit/TECHNICAL_RISKS.md` | Standardized evidence labels and updated `R-01`, `R-03`, `R-04`, `R-06`, `R-07`, `R-11`, `R-15`, `R-16` statuses/notes |
| `audit/MILESTONE_1_P0_REPORT.md` | Preserved historical Milestone 1 report; appended Milestone 1.2 corrections/clarifications |
| `audit/MILESTONE_1_2_REPORT.md` | **New:** this report |

*Working tree note:* prior uncommitted Milestone 1 changes in `pubspec*`, `windows/`, `android/`, `server/`, `web/`, `lib/main.dart`, `lib/engine/dungeon_painter.dart`, `lib/ui/*` remain untouched from that baseline. The developer's ignored root `shadow_gates_save.json` was not deleted or modified. The test-generated root `shadow_gates_save.json.migrated` was removed and is now ignored; the root cause (non-hermetic test hook) was fixed.

---

## 4. Save Queue / Retry Design

**State in `SaveStore` (`lib/engine/save_store.dart`):**
- `_persistedJson`: last confirmed persisted JSON (only value returned by `load()`).
- `_latestRequestedJson` / `_latestRequestSeq`: newest requested dirty payload and monotonic request sequence (`_requestCounter` increments per `save`).
- `_persistedSeq`: sequence confirmed persisted.
- `_errorSeq` / `lastError`: sequence of latest failure; success clears `lastError` only when `seq >= _errorSeq`.
- `_writeInFlight`: enforces single-flight platform writes.
- `_waiters`: per-request `Completer<bool>` list, resolved together up to a settled sequence.
- `_saveStatus`: `idle` → `saving` (initial write) → `retrying` (backoff timer waiting) → `failed` (retries exhausted) → `idle` on success.
- `hasPendingSave`: `_latestRequestedJson != null && _latestRequestSeq > _persistedSeq`.

**Behavior:**
- **Serialization / latest-wins:** If a write is in flight, a newer `save(json)` records the new latest payload/sequence and returns its waiter without starting a second platform write. When the in-flight write completes successfully, `_persistedJson`/`_persistedSeq` advance, waiters up to that sequence resolve `true`, and if a newer request exists the writer immediately starts it. A stale pending payload is superseded — the newest payload is persisted, not the stale one. A stale write failure with a newer pending payload skips retrying the stale value and starts the newer payload immediately.
- **Defined completion:** Every `save()` future completes. It resolves `true` when its payload is persisted (or a newer replacement that superseded it is persisted). It resolves `false` only when the latest write cycle fails after exhausting bounded retries; waiters with seq ≤ failed seq resolve `false`. Exceptions are caught inside `_performWrite`/`init`/marker paths; save futures never complete with an unhandled error.
- **Retries / backoff:** Default retry delays are `500ms`, `1s`, `2s` (initial attempt + up to 3 retries). A newer `save()` while a retry timer waits cancels the timer and starts the newest payload immediately. After the last failed retry: `saveStatus = failed`, `hasPendingSave` remains `true`, `lastError` holds the failure reason, and the latest payload is retained for explicit `retryPending()`.
- **Redundant clean save:** If idle/clean and the requested JSON equals already-confirmed persisted JSON, the request completes `true` without a platform write.
- **Error sequencing:** A failure at sequence N sets `lastError` (`_errorSeq = N`). An older completion with seq < N cannot clear it. A later success with seq ≥ N clears it.
- **Confirmed-only reads:** `load()` never returns an in-flight or failed payload.
- **Controller integration:** `_autoSaveIfNeeded()` skips when blocked, when `saveVersion` equals either the last saved or last requested version (avoiding duplicate per-frame requests), and otherwise requests a save and updates `_lastSavedVersion` only from the future's success. `onError` logs unexpected future errors. `retryPendingSave()` returns `false` while import-blocked and otherwise delegates to `SaveStore.retryPending()`.

---

## 5. Import Validation / Recovery Design

**Validation-first parse (`_ParsedSave.parse`):**
- Rejects malformed JSON; requires top-level map, integer `version == 1`, and required integer `level` in `0..10000`.
- Validates all present fields/sections strictly: integers within bounds (counters/currencies/stats/levels/floors/enhance), strictly typed booleans, finite doubles (`weaponDamage`, `armorDefense`, `shadows.damage/maxHp`), enum names for skills/classes/sub-evolutions/equipment slots/rarities/resource kinds/auras/shadow kinds/ranks/tiers, list/map sizes capped, equipped item slot must match map key, and `dailyDateKey` must be a valid calendar date (or empty).
- `_ParsedSave` defaults for absent sections/fields are the constructor defaults (e.g., starter economy `gold=180`, `manaCrystals=140`, `gateKeys=5`, `shadowShards=12`, potions `2`, `settings` defaults, tower current floor `1`/best `0`, empty collections, zero skill ranks, `HunterClass.novice`, `SubEvolution.none`, default `HunterStats`).
- Unknown extra fields are ignored; `serial` defaults from explicit `serial` or scans all `equipped`, `inventory`, and `shadows` IDs for `_(\d+)` and advances past the highest seen number.
- Pure validation `GameSimulation.validateSaveJson(raw)` returns an error string or `null` without mutation (used by legacy migration and tests).

**Atomic import (`importSaveJson`):**
1. Parse/validate completely before any mutation. On failure: set `lastImportError`, return `false`, simulation unchanged.
2. Snapshot `exportSaveJson()` as backup.
3. Apply via `_applyParsedSave`:
   - Scalars (`level`, `xp`, `statPoints`, `skillPoints`), skill ranks, class/sub-evolution/stats.
   - Full replacement of `economy`, quest/daily state, equipped/inventory/shadows, story/achievement sets, settings, tower state. **Absent sections apply default objects/empty collections**, clearing prior state from non-fresh simulations.
   - Recompute derived stats (`_recomputeDerived`), reset HP/MP to derived max, advance `_serial = max(_serial, parsed.serialFloor)`, and call `_ensureDailyReset()`.
4. If apply throws unexpectedly, re-apply the backup snapshot, set `lastImportError`, return `false`. On success clear `lastImportError` and return `true`.

**Controller recovery:**
- `GameController` constructor loads `SaveStore.load()`; if import fails it sets `_saveBlocked = true`, stores `saveLoadError`, and logs the error. Auto-save is suppressed while blocked so the corrupt persisted value is not overwritten by a fresh simulation.
- `SfxService.enabled` still syncs from simulation settings.

---

## 6. Legacy Migration Behavior

- **Trigger:** Only during `SaveStore.init()` when `SharedPreferences` has no non-empty save. `save_store_io.dart` reads `shadow_gates_save.json` relative to the process working directory; Android/iOS skip legacy file IO. Relative CWD resolution is a documented limitation of the pre-Milestone-1 reader (not "fixed" with invented paths).
- **Marker:** If a sibling `shadow_gates_save.json.migrated` exists, the legacy file is ignored (preventing stale resurrection).
- **Validation before write:** The legacy JSON is validated with `GameSimulation.validateSaveJson` (injectable validator hook for tests). Invalid JSON sets `LegacyMigrationResult.invalidJson` + `lastError`, performs **no write** and **no marker**.
- **Read failures:** Loader exceptions are caught, logged, reported as `LegacyMigrationResult.readFailed` with `lastError` preserved, and no marker.
- **Persistence confirmation:** The validated JSON is written to `SharedPreferences` first. Success sets `legacyMigrationResult = success` and only then attempts the marker. Persistence failure sets `persistFailed` + `lastError`, writes no marker, does not delete/overwrite the legacy file; validated legacy data remains readable in memory from the legacy source for that launch (documented behavior), and migration will be retried on a later launch while `SharedPreferences` remains empty.
- **Non-destructive:** The original `shadow_gates_save.json` is never deleted or overwritten. The marker file contains only `"Migrated to SharedPreferences key shadow_gates_save_v1.\n"`.
- **Marker failure:** If data persistence succeeded but marker writing returns false/throws, status becomes `markerFailed` and `lastError` carries an explicit warning. `retryPending()` (or `GameController.retryPendingSave()`) retries only the marker without rewriting already-persisted data; success clears the warning and restores `success`. A warning is not cleared by an older unrelated success if a newer error sequence exists.
- **Migration errors preserved:** `init()` returns early on read/validation/persist failures so later initialization lines cannot erase `lastError`.
- **Test safety:** `SaveStore.configureForTesting` defaults the legacy loader to `() => null`, so tests only exercise migration with explicit injected loaders. `.migrated` is gitignored. No real desktop/browser restart migration was executed against an actual device/OS store in this milestone.

---

## 7. Daily / Loot Changes

**Daily reset (`ensureDailyReset`):**
- Computes local `today = DateTime(current.year, current.month, current.day)` and key `'Y-M-D'`; same key is a no-op.
- Parses stored key into `y/m/d`, rejects malformed parts/values, and verifies `DateTime.utc(y, m, d)` round-trips exactly (rejects impossible dates like Feb 30). Invalid/malformed keys reset `dailyStreak` to `0`.
- Computes `dayDiff = DateTime.utc(today.y, today.m, today.d).difference(DateTime.utc(last.y, last.m, last.d)).inDays`, which is exact calendar-day arithmetic unaffected by DST 23h/25h local days.
- `dayDiff == 1` preserves `dailyStreak`; `dayDiff > 1` resets it to `0`; `dayDiff < 0` (clock moved backwards) preserves the streak while daily counters reset for the new date.
- Always updates `dailyDateKey`, resets `dailyKills/dailyGathers/dailyGates/dailyTrialClaimed` and `economy.dailyClaimed` when the date changes. Month/year/leap-year transitions follow actual calendar days.

**Loot boundaries (`computeAdjustedDropOdds`, `rollRarityFromOdds`):**
- `baseOdds` from `EconomyState.dungeonDropOdds(rank)` and all `rarityLuckScale` constants are unchanged; published base tables preserved.
- Bonus handling: `NaN` → `0.0`; `-Infinity` → `0.0`; `+Infinity` → `0.90`; finite values clamp to `0.0..0.90`; negative values clamp to `0.0`.
- Each rarity weight = `base <= 0 ? 0.0 : base * (1 + bonus * rarityLuckScale[rarity])`; weights normalize by total (fallback to base odds if total is non-finite/non-positive). Zero base probabilities remain exactly `0.0`.
- `rollRarityFromOdds(odds, roll)`: non-finite roll maps to `0.0`; clamps finite roll to `0..1`; iterates from rarest to common, skipping non-positive/non-finite probabilities; returns the first rarity whose cumulative probability exceeds the sample; if rounding/`roll == 1.0` leaves the cumulative sum short, returns the lowest-probability rarity with positive weight (`uncommon` in RED) instead of zero-probability `common`.
- `_rollRarity` uses `computeAdjustedDropOdds(rank, derived.dropBonus)` with `_rng.nextDouble()`; `debugRollRarity(rank)` exposes the same RNG-backed path to deterministic tests. High PER improves odds smoothly; Mythic is never guaranteed.

---

## 8. New Tests and What Each Proves

**New `test/milestone1_2_test.dart` — 27 tests:**

*SaveStore serialized lifecycle (6):*
1. `multiple consecutive saves persist newest payload in order` — sequential saves write each payload once in order, final `load()`/status/error clean.
2. `overlapping saves are serialized and older payloads cannot win` — with controllable completers, platform writes never overlap; newer C supersedes pending B; every request completes `true`; persisted state is C.
3. `failed save retries with bounded policy then succeeds on retry` — writer false twice, success on third attempt; final state persisted and clean.
4. `retries stop at bounded limit and preserve dirty state for manual retry` — failure after configured retry budget keeps `failed`/`hasPendingSave`, does not advance `load()` to failed payload, then `retryPending()` succeeds.
5. `writer exceptions are caught, tracked, and recoverable` — thrown writer error is recorded in `lastError` and pending state, then retry recovers without unhandled async exception.
6. `older successful completion does not clear newer failed write state` — older success resolves `true`; newer failure remains `lastError`/`failed`/pending; persisted value stays older confirmed data.
   *(Also `waitForIdle` used by controller tests.)*

*Legacy desktop migration (5):*
7. `valid legacy save migrates, persists, and marks original without deleting` — validates, writes `SharedPreferences`, marks `.migrated`; original loader file untouched and migration status `success`.
8. `legacy migration write failure keeps error and does not mark migrated` — `persistFailed` preserves `lastError`, writes no marker, and exposes readable legacy data.
9. `marker failure is explicit and can be retried without rewriting data` — `markerFailed` sets warning; retry writes only the marker and clears error (`success`), writer not called again.
10. `invalid legacy save is rejected before any write` — malformed legacy JSON rejected via validator with zero writer/marker calls and `invalidJson`.
11. `marker preserves original file and prevents stale resurrection` — real IO helper in a temp directory: original file preserved, marker written, subsequent load returns `null` (preventing re-migration).

*Atomic save import and validation (4):*
12. `corrupt or invalid JSON does not partially mutate simulation` — malformed JSON, bad version, bad types, invalid enums, non-finite numbers, bad list/type/date, out-of-range values all rejected; pre-existing simulation state/collections/serial unchanged; `lastImportError` populated.
13. `historical version 1 save with missing optional fields loads with defaults` — minimal legacy save keeps existing defaults (`sfxEnabled=true`, `autoBattleEnabled=false`, gold 180, tower floor 1, streak 0).
14. `importing minimal historical v1 resets missing optional state to defaults` — importing into a populated simulation clears prior equipment/inventory/shadows/story/achievements/skill ranks/class/sub-evo/stats/settings/tower/economy materials and applies defaults.
15. `serial collision prevention after legacy import scans all ID collections` — missing `serial` scans equipped, inventory, and shadows IDs and ensures next generated IDs exceed all loaded numeric suffixes.

*Daily reset calendar boundaries (7):*
16. `consecutive day preserves streak and resets counters` — same-day no-op, next calendar day resets daily counters/flags but keeps streak.
17. `one skipped day and multiple skipped days reset streak` — gaps >1 calendar days reset streak to 0.
18. `month and year boundaries are calendar based` — Dec 31→Jan 1 consecutive preserves streak; month boundaries without skip preserve; skips reset.
19. `leap-year boundaries follow actual calendar days` — 2024-02-28→2024-02-29 consecutive preserves; 2024-02-28→2024-03-01 is 2-day skip; non-leap 2023-02-28→2023-03-01 is consecutive.
20. `DST transition dates and skipped days are unaffected` — local times around typical spring/fall DST dates with hour offsets still compare calendar dates correctly.
21. `clock moving backwards preserves streak and resets daily counters` — negative day diff preserves streak while clearing counters and updating date key.
22. `malformed date key resets streak safely` — invalid keys (`bad`, `2026-13-40`, `2026-2-30`, empty segments) reset streak and do not crash.

*Loot probability edge handling (3):*
23. `negative, excessive, NaN and infinite bonuses are handled safely` — negative/`NaN`/`-Infinity` match base odds; `+Infinity` and excessive finite values clamp to the same normalized max-bonus odds; all sums are `1.0`, RED common remains `0.0`, rare odds increase.
24. `rarity roll boundaries never select zero-probability Common in RED` — exact cumulative boundaries, `1.0`, and `NaN` rolls never return zero-probability `common`; fallback is `uncommon`.
25. `deterministic seeded RED rolls at max luck never yield Common` — 5,000 seeded max-luck RED rolls yield `common == 0` and all non-zero-probability rarities are reachable with exact total count.

*GameController recovery (2):*
26. `failed save does not mark version saved and retry succeeds` — auto-save failure leaves `lastSavedSimVersion` behind `saveVersion`, `hasPendingSave` true, no persisted data; `retryPendingSave()` succeeds, advances saved version, and persisted JSON restores silver.
27. `corrupt import is reported, preserve original and blocks auto-save` — constructor sets `saveLoadError`/`isSaveBlocked`; command/saveVersion change performs zero writes; corrupt original remains `SaveStore.load()`.

**Updated `test/milestone1_p0_test.dart` (7 existing tests preserved/strengthened):**
- R-01 save test now injects `legacyLoader: () => null` so it never touches a real developer save/marker.
- Loot max-luck test now uses deterministic 20,000 seeded `debugRollRarity` samples against adjusted E-Rank odds with tolerance ranges (replacing the weak statistical duplicate).
- Daily streak test uses calendar-date construction (`DateTime(y, m, day + n)`) instead of `Duration(days:)`.
- Other P0 tests (base odds normalization, high PER bounds, `debugForceEpicDrop`, serial legacy scan/defaults) remain.

---

## 9. Exact Analyzer / Test Results

Final verification commands executed from `D:\work\Dev\Game`:

| Command | Result |
| :--- | :--- |
| `dart format lib\engine\save_store.dart lib\engine\save_store_io.dart lib\engine\save_store_stub.dart lib\engine\game_controller.dart lib\core\systems\simulation.dart test\milestone1_2_test.dart test\milestone1_p0_test.dart` | `Formatted 7 files (0 changed) in 0.12 seconds.` |
| `flutter analyze` | `No issues found!` — **0 issues** (re-run after doc updates: also `No issues found!`) |
| `dart analyze server/coop_server.dart` | `No issues found!` — **0 issues** |
| `flutter test` | **69/69 passed** (`All tests passed!`, log elapsed `00:07`) |

Test breakdown: 42 existing tests (35 widget/layout + 7 Milestone 1 P0) + 27 new Milestone 1.2 tests = **69 passing**, 0 failing. Verified after the full suite that the root `shadow_gates_save.json` remained `3758` bytes with original timestamp `12/24/2026 3:10:46 AM`, and no root `.migrated` marker existed.

**Verification boundary:** These are unit/widget/mock-platform tests. No real Android install/relaunch, Chrome reload, Windows process restart, iOS build, Play Store release signing, or server deployment was run. No `Device-Verified` or `Production-Ready` claim is made. A mid-work test failure was traced to the non-hermetic legacy loader reading the root developer save; after making `configureForTesting` default to an isolated loader, the final full suite passed cleanly without creating a marker.

---

## 10. Remaining Risks

- **Device/browser restart persistence not verified (`Device-Verified` pending):** `SharedPreferences` mock tests do not prove Android process-death persistence, Web `localStorage` reload, or Windows AppData persistence. Manual restart verification on approved targets is still required.
- **Legacy path CWD limitation:** `shadow_gates_save.json` is resolved relative to the process working directory; on desktop launch contexts where CWD differs from where the legacy file lives, migration may not find it. Left documented rather than guessing a path.
- **Legacy migration on persist failure:** The validated legacy JSON remains readable in memory for that launch even though it was not persisted; subsequent launches retry while `SharedPreferences` is empty. A marker write failure leaves `markerFailed` warning and requires retry or leaves a future launch to re-read legacy only if `SharedPreferences` becomes empty again.
- **Import forward-compatibility:** Unknown extra JSON fields are ignored and dropped on the next export; a newer app version's fields would not round-trip through this version. Version is strictly `1`.
- **Import bounds are large:** Collection/count limits exist (`100000` for some lists/counters), so a maliciously huge but within-limit save can still cause expensive parsing; not a security boundary against hostile local files.
- **Test hook default is test-only:** `configureForTesting` isolation does not affect production; future tests that want real legacy IO must pass explicit loaders/temp paths.
- **Co-op production (`R-04`) remains `Blocked`:** Server is LAN/local prototype only; fixed 1-second rate window, no TLS/auth, no server-authoritative combat/loot, unbounded connections/rooms, chunked HTTP body buffering not fully bounded, leaderboard trust unresolved. `dart analyze` clean does not change this.
- **Platform gaps unchanged:** iOS/Linux/macOS host projects are not scaffolded/verified here; Web WebSocket transport remains stubbed (`R-07`); Android release keystore/applicationId/adaptive icon pending (`R-08`); no build or deployment performed.
- **Unrelated deferred items:** P1 modularization of `simulation.dart`/`game_screen.dart` (`R-05`), entity physics/camera/rendering perf (`R-12`, `R-13`), command parity (`R-14`), `Mini-Radar` RTL/SafeArea (`R-15` partial), Auto-Battle joystick yield (`R-09`), `.wav` playback (`R-11`), configurable server URL (`R-10`).

---

## 11. Updated COMPASS Status

`gdd/COMPASS.md` now reflects **Milestone 1.2** with evidence labels and 69/69 verification:

| Track | Status | Progress |
| :--- | :--- | :---: |
| Core Simulation & Math | `Unit-Tested` | `90%` |
| World / Story / Codex / Quests | `Unit-Tested` | `80%` |
| Classes / Skills / Shadow Army | `Unit-Tested` | `85%` |
| Items / Forge / Economy | `Unit-Tested` | `90%` |
| Rendering / Animation / Camera | `Source-Verified` | `40%` |
| Audio & Haptics | `Implemented` (partial; persistence `Unit-Tested`) | `40%` |
| Save / Persistence | `Unit-Tested` (device restart pending) | `92%` |
| Mobile & Platform Readiness | `Source-Verified` | `70%` |
| Multiplayer & Backend | `Source-Verified` (LAN prototype; production `Blocked`) | `45%` |
| UI / UX & Localization (AR/EN) | `Unit-Tested` (widget tests) | `82%` |

`audit/TECHNICAL_RISKS.md` statuses updated with the same labels; `audit/MILESTONE_1_P0_REPORT.md` retains its historical record with a Milestone 1.2 correction addendum; GDD `00`, `04`, `05`, `06` updated to match implemented behavior.

---

## 12. GO / NO-GO

- **Milestone 1.2 automated/source scope: GO.** All required save-lifecycle, retry/recovery, import validation, legacy migration, daily reset, and loot boundary hardening is `Implemented` and `Unit-Tested`; `flutter analyze` 0 issues, `dart analyze server/coop_server.dart` 0 issues, `flutter test` 69/69 passing.
- **Production / device readiness: NO-GO (conditional hold).** Do not claim `Device-Verified` or `Production-Ready` until real Android and Web (and approved desktop) restart persistence and build checks are executed. No deployment was performed.
- **Public/cloud Multiplayer: NO-GO / `Blocked`.** Requires approved protocol redesign (TLS `wss://`, session authentication, server-authoritative combat/loot/leaderboard, bounded connections/rooms/body buffering) before exposure.
- **Next step:** Await approval before starting any further milestone (device verification, P1 modularization, rendering/Flame decisions, or multiplayer redesign). No new Git checkpoint was created; the working tree remains ready for review.
