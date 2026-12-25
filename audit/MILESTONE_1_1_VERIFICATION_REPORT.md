# MILESTONE_1_1_VERIFICATION_REPORT.md — Independent Verification & Balance Review

> **Date:** `2026-12-24`  
> **Mode:** Read-only independent verification (no source, test, config, asset, or existing documentation files modified).  
> **Scope reviewed:** `audit/MILESTONE_1_P0_REPORT.md`, `gdd/COMPASS.md`, `audit/TECHNICAL_RISKS.md`, related GDD files, and the actual source/platform/test files changed for Milestone 1.  
> **Verification commands executed:** `flutter test` → **42/42 passed**; `flutter analyze` → **No issues found**; `dart analyze server/coop_server.dart` → **No issues found**. No Android/Web/desktop build or phone deployment was performed.

---

## 1. Executive Assessment

**Overall:** Milestone 1 substantially improves the codebase, and the headline **loot rarity math fix (`R-03`) is genuinely implemented and mathematically sound**. The Android `INTERNET` permission and basic save-path migration are also present in source. However, **Milestone 1 should not yet be treated as a fully verified P0 data-integrity completion**.

Key conclusions:

| Area | Assessment |
| :--- | :--- |
| **Loot math / balance (`R-03`)** | **Verified in code.** Multiplicative luck weights + normalization replace the old flat-subtraction bug. Tables sum to 100%, zero base odds stay zero (except an effectively unreachable fallback edge), and high luck does not recreate the old guaranteed-Mythic bug. Economy impact is material but bounded and broadly sensible. Tests for this area are weaker than the report implies. |
| **Save persistence (`R-01`, `R-06`)** | **Partially verified.** `SharedPreferences` implementation, startup order, legacy migration path, `serial` persistence, and platform registration exist. Failure recovery is not robust: failed saves are not retried, optimistic cache update is not rolled back, migration errors are accidentally erased, corrupt imports are ignored/partially applied, and unawaited writes have no app-level ordering/version guard. No automated test covers failure, multiple saves, or legacy file migration. |
| **Android / Web platform config** | **Source-verified, not build/device-verified.** Main manifest has `INTERNET`; web manifest has landscape/branding; web `shared_preferences` uses `localStorage`; Android release signing still uses debug keys. `web/index.html` still has template branding. No iOS host project exists in this repository. |
| **Co-op server (`R-04`)** | **Source-hardened prototype only — NOT secure for public multiplayer.** Some validation and cleanup exist, but there is no TLS/auth/server authority, `boss_damage` remains client-controlled, rate limiting is a fixed window and not applied uniformly, chunked HTTP bodies bypass early size checks, and the leaderboard is trivially forgeable. The P0 report correctly flags the architectural redesign as pending, but several hardening statements are overstated. |
| **Regression tests** | **Passing but incomplete and partly misleading.** One test named “statistical sample” does not sample loot at all; the “published base odds” test compares the implementation against itself rather than independent published constants; no failure/concurrency/migration/server tests exist. |
| **Documentation accuracy** | **Overstates verification in places.** `COMPASS.md`, `TECHNICAL_RISKS.md`, GDD, and the P0 report use “Tested/Verified” more broadly than the evidence supports, and contain several concrete inaccuracies (notably “moved saves off synchronous UI-thread file writes”, “sliding window” rate limit, and `applicationId` claim). |

**Recommendation:** **NO-GO** for moving to Milestone 2 as a completed-P0 handoff. See §11 for conditions and a narrow exception discussion.

---

## 2. Verified Fixes

The following were verified against actual code and/or execution:

1. **Startup initialization order (`lib/main.dart`)** — `WidgetsFlutterBinding.ensureInitialized()` then `await SaveStore.init()` before `runApp(...)`. Verified at `lib/main.dart:10-18`.
2. **Android `INTERNET` permission** — Present in `android/app/src/main/AndroidManifest.xml:2`; debug/profile manifests also contain it; main manifest is inherited by release builds. Verified statically; no APK/AAB built.
3. **Loot base table and normalization** —
   - Base probabilities in `EconomyState.dungeonDropOdds()` (`lib/core/models/economy.dart:43-108`) sum to `1.0` for all 7 gate ranks and match the published GDD table.
   - `GameSimulation.computeAdjustedDropOdds()` (`lib/core/systems/simulation.dart:1507-1538`) applies `weight = base * (1 + clamp(bonus, 0, 0.90) * rarityLuckScale)` and normalizes by total weight.
   - Zero base probability (`ItemRarity.common` in `red`) maps to weight `0.0`.
   - `_rollRarity()` (`simulation.dart:1540-1549`) now uses an unbiased `_rng.nextDouble()` against the normalized distribution. No flat subtraction, no clamped zero-roll Mythic guarantee remains.
4. **Original `_rollRarity()` bug confirmed from Git baseline** — `git show HEAD:lib/core/systems/simulation.dart` contains the flat subtraction `(rng - dropBonus * 0.18).clamp(0.0, 0.999)` with reversed rarity order, which turned a large share of rolled values into Mythics at high luck. The current implementation removes that path.
5. **`debugForceEpicDrop()` fix (`R-15`)** — `simulation.dart:2086-2101` no longer increments `itemsCrafted`. Covered by a genuine regression test.
6. **`FloatingText` RTL fix (`R-15`)** — `lib/engine/dungeon_painter.dart:518` and `:619` use `AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr`. Visually unverified in a running UI, but source-verified.
7. **Settings persistence additions** — `sfxEnabled` and `autoBattleEnabled` are exported in `exportSaveJson()` (`simulation.dart:1853-1858`) and restored in `importSaveJson()` (`:2005-2011`); `GameController` syncs `SfxService.enabled = sim.sfxEnabled` after load (`game_controller.dart:44`). Settings UI increments `saveVersion` for SFX/auto-battle. Verified source.
8. **`_serial` persistence + legacy v1 regex scan** — `serial` exported (`:1796`), restored and advanced past the highest serial seen in `equipped`, `inventory`, and `shadows` (`:2012-2032`). Current generated item IDs are `item_<serial>_<random>` (`item.dart:171`) and shadow IDs are `sh_<serial>` (`simulation.dart:1120`), so the first `_(\d+)` match is indeed the serial for current formats. Verified source + basic test.
9. **`ensureDailyReset()` calendar delta behavior** — Added day comparison resets counters and sets `dailyStreak = 0` when `dayDiff > 1`; preserves streak on consecutive day. Normal-date behavior verified by test. DST caveat noted in §5/§9.
10. **Web manifest** — `web/manifest.json` updated to name `Shadow Gates`, short name `ShadowGates`, dark theme colors, and `orientation: landscape`. Icons referenced exist under `web/icons/`.
11. **Git hygiene** — `.gitignore` includes `shadow_gates_save.json` and `server/leaderboard.json`. (The local ignored `shadow_gates_save.json` artifact still exists in the working tree, which is consistent with ignored legacy data.)
12. **Analyzer/test claims** — `flutter test` reproducibly passes **42 tests**; `flutter analyze` and `dart analyze server/coop_server.dart` report **0 issues**.

---

## 3. Partially Verified Fixes

1. **`R-01` Save Storage Reliability (partially verified):**
   - Implementation uses `shared_preferences: 2.5.6` under key `shadow_gates_save_v1`, with conditional IO import for legacy desktop file reading and a web stub returning `null`.
   - Android plugin registration is present (`GeneratedPluginRegistrant.java` includes `SharedPreferencesPlugin`); Web plugin (`shared_preferences_web 2.4.3`) uses `window.localStorage`; Windows Dart plugin registration is present in generated `dart_plugin_registrant.dart` and uses `shared_preferences_windows 2.4.1`.
   - **Not fully verified/reliable:** failure recovery, concurrency, legacy file migration test, corrupt-save handling, and real device restart persistence. See §7 and §10.
   - **Documentation overstatement:** P0 report says saves were moved “off synchronous UI-thread file writes.” The Windows plugin implementation (`shared_preferences_windows-2.4.1`) still performs `writeAsStringSync` inside its async `setValue` path, and web `localStorage.setItem` is synchronous. The call is asynchronous at the Dart API layer, but not guaranteed off the UI thread on all platforms.

2. **`R-03` Loot Rarity Math (code verified, test evidence partial):**
   - Formula and normalization verified; **base odds table values in tests are not independently checked**.
   - Test 4 (“statistical sample…”) does not actually sample loot; it only compares enemy list lengths across two same-seed runs. See §9.
   - Behavioral edge: `_rollRarity()` fallback returns `ItemRarity.common` if cumulative sum never matches; for `red` where common has base zero, this could only occur from a floating-point cumulative-sum tail (effectively negligible, but the fallback targets a zero-probability rarity). No test covers this or extreme `dropBonus` inputs.

3. **`R-04` Co-op Server Hardening (partially verified, prototype-grade only):**
   - Source contains size checks, rate counter, room regex, allowed relay types, server-stamped `playerId`, `dx/dy` clamping, `boss_damage` validation/clamp, ping interval, empty-room cleanup, and some leaderboard truncation/clamping.
   - Does **not** provide public-multiplayer security. No server tests exist; only static analysis. Details in §8.

4. **`R-06` Persistent `_serial` & Async Saves (partially verified):**
   - Persistence and legacy regex scan work for current ID formats and the tested legacy item shape.
   - Saves are async at API level, but callers do not await them; no serialization queue/sequence guard; failure semantics are weak. “Avoid duplicate IDs on legacy v1 saves” is true for current generated-ID formats under normal import; no test generates new items after import to prove collision freedom, and malformed/alternate IDs have edge cases.

5. **`R-15` Daily Streak Reset (partially verified):**
   - Works for normal calendar dates as tested.
   - Uses `today.difference(lastDate).inDays > 1`. Because `inDays` is elapsed-duration based, DST transitions can misclassify a skipped calendar day (e.g., 47 elapsed hours across spring-forward can produce `inDays == 1`), and tests are DST-sensitive because they construct later dates with `Duration(days: ...)`. Month/year boundaries are likely handled correctly by `DateTime(y, m, d)` but are untested.

6. **Web/Platform Configuration (partially verified):**
   - Web manifest branding/orientation updated; `web/index.html` still has placeholder title/description (`shadow_gates`, “A new Flutter project.”), so complete web branding is not done.
   - Android manifest permission verified; release signing remains debug keys (`android/app/build.gradle.kts:32-38`), as the report acknowledges under `R-08`.
   - No `ios/`, `macos/`, or `linux/` host project directories exist in the repository; only dependency entries are present in the lockfile. iOS persistence behavior cannot be build-verified from this repo.

7. **Documentation updates (partially accurate):**
   - Progress/state docs reflect many real changes, but several claims are stronger than the evidence. See §6 below.

---

## 4. Unverified Claims

The following claims in `MILESTONE_1_P0_REPORT.md` / `COMPASS.md` / `TECHNICAL_RISKS.md` / GDD are not fully supported by the code/tests:

1. **Real Android/Web/desktop/iOS app-restart persistence.** The P0 report honestly notes device tests were not run; this remains unverified. The automated test only simulates restart within one Flutter test process using an in-memory `SharedPreferences` mock (`setMockInitialValues`). iOS host project is absent, so iOS is entirely unverified.
2. **Desktop legacy migration verification.** No test covers `save_store_io.dart` legacy file reading, migration write, or failure. Migration path is a relative `File('shadow_gates_save.json')` dependent on process working directory; error on failed migration is cleared (§7).
3. **“Never silently swallowed” error handling (GDD 06).** Not accurate:
   - `SaveStore.init()` writes a migration failure into `lastError`, then immediately overwrites it with `lastError = null` at `save_store.dart:42`.
   - `GameController` ignores the boolean return from `sim.importSaveJson(saved)` (`game_controller.dart:40-43`), and `importSaveJson()` catches all exceptions and returns `false` without logging/backoff/backup.
   - `SaveStore.save()` failure is returned to callers, but `GameController._autoSaveIfNeeded()` ignores the Future/result and has already advanced `_lastSavedVersion`.
4. **“Statistical sample” loot test.** Test 4 in `test/milestone1_p0_test.dart` does not sample rarity rolls or assert any loot distribution; it only checks `simA.enemies.length == simB.enemies.length` after `debugClearWave()`.
5. **“Published base odds” test.** Test 2 compares `computeAdjustedDropOdds(rank, 0)` against `EconomyState.dungeonDropOdds(rank)`, i.e., implementation against the same source table. It would not catch an incorrect base table in `economy.dart` if both moved together.
6. **“Boundary” coverage.** No tests for negative `dropBonus`, `dropBonus > 0.90`, `NaN`, `Infinity`, exact 0/1 rolls, accumulated floating-point tail, or empirical `_rollRarity()` output.
7. **Sliding-window rate limit claim.** Server code uses a fixed window anchored at the first message of each second (`windowStartMs`, resets when elapsed `>= 1000 ms`). It is not a true sliding window, and bursts around window boundaries can exceed 60/second over a sub-second interval. Oversized/binary messages return before the counter increments.
8. **Leaderboard “sanitization” as security.** Only name length/trim and `bestFloor` numeric clamp are applied; the values are entirely client-submitted, unauthenticated, and overwrite existing entries with the same name. Sanitization is not integrity protection.
9. **“Moved saves off synchronous UI-thread file writes.”** As noted, Windows `shared_preferences_windows` writes preferences via `writeAsStringSync` inside its async API; web `localStorage` is synchronous. The legacy read itself (`loadLegacySave()`) is also synchronous during startup.
10. **Windows `generated_plugins.cmake` description.** The report lists this file as “Added `shared_preferences: 2.5.6`”; the actual diff adds `jni` to `FLUTTER_FFI_PLUGIN_LIST`. `shared_preferences_windows` is a Dart-only plugin and is not in that CMake list; it is registered by generated Dart plugin registrant instead.
11. **`TECHNICAL_RISKS.md` claim that `applicationId` is placeholder-commented** — actual `android/app/build.gradle.kts:18-19` sets `applicationId = "com.shadowgates.shadow_gates"` (with a TODO comment above it); it is not commented out.
12. **`R-02` / `R-03` “Verified” status.** `R-02` is source-verified only (no release build), and `R-03` code is verified but its test claims are overstated. Status labels should distinguish source-verified, unit-tested, and device-verified.

---

## 5. Newly Discovered Risks

| Risk | Severity | Detail |
| :--- | :---: | :--- |
| **Failed saves are not retried and failure can be missed** | **P0/P1** | `SaveStore.save()` updates `_cachedJson` before awaiting the write; `GameController._autoSaveIfNeeded()` sets `_lastSavedVersion = sim.saveVersion` before launching an unawaited save. If the write returns `false` or throws, nothing schedules a retry unless the simulation later changes `saveVersion` again. `SaveStore.lastError` is not displayed to the user anywhere in `lib/`. |
| **Concurrent save completion can mask failure** | **P1** | Two overlapping saves (A older, B newer) race on static `lastError`. If B fails and A succeeds later, A’s `lastError = null` clears B’s failure; `_cachedJson` holds B while disk/cache may not. Even where platform writes happen to be ordered (Android serialized dispatcher, web synchronous localStorage), there is no application-level sequence/version guard. |
| **Failed migration error is erased** | **P1** | `SaveStore.init()` sets `lastError` when legacy migration `setString` returns `false`, then unconditionally sets `lastError = null` at line 42 and sets `_initialized = true`. The migration failure is unobservable. |
| **Optimistic cache vs. persistence divergence** | **P1** | On failed save, `_cachedJson` and `SharedPreferences._preferenceCache` are updated before platform confirmation; `SaveStore.load()` in the same session returns unsaved data even though `lastError` says save failed. |
| **Corrupt/partial import is silently ignored or partially applied** | **P1** | `importSaveJson()` assigns fields progressively inside one try/catch. If a later field throws, earlier mutations remain and the method returns `false`; `GameController` ignores the return value. No backup, validation, quarantine, or user-visible recovery path. |
| **Legacy file migration edge cases** | **P1/P2** | Relative `File('shadow_gates_save.json')` depends on working directory (launch-from-shortcut can differ from old run directory). Legacy file is never removed/marked migrated; clearing prefs can resurrect stale legacy save. Legacy read errors only `debugPrint`, not `lastError`. Synchronous read during startup on desktop. |
| **No JSON schema/version validation on save import** | **P2** | `data['version']` is never checked. Import does not clamp many fields (level, currencies, stats, item stats/levels, tower floors, daily counters). Malformed/tampered saves can create negative/huge values or fail partially. |
| **Red-rank zero-probability fallback tail** | **P3** | `computeAdjustedDropOdds()` keeps Red `common` exact `0.0`, but `_rollRarity()` falls back to `ItemRarity.common` if the reversed cumulative sum never exceeds `roll` (possible only via floating-point sum `< 1.0`). Effectively negligible, but fallback should target the last positive rarity or assert sum normalization. |
| **Daily reset DST / clock edge** | **P2** | `DateTime(...).difference(...).inDays` is elapsed duration, not calendar-day count; DST transitions can cause skipped-day reset to fail. Clock rollback preserves streak and resets counters to an earlier date. Tests are also DST-sensitive on the fall-back day. |
| **Web branding incomplete** | **P3** | `web/index.html` still has `title: shadow_gates`, `description: A new Flutter project.`, apple title `shadow_gates`; manifest alone was updated. |
| **Debug drop doesn't mark dirty** | **P3** | `debugForceEpicDrop()` adds inventory item and consumes `_serial` but does not increment `saveVersion`; item is persisted only if another save-triggering change occurs. Debug-only, low impact. |
| **Co-op HTTP body memory exhaustion** | **P1 (prototype)** | Chunked POST without `Content-Length` bypasses the early check and `utf8.decoder.bind(request).join()` buffers the entire body before checking `body.length > maxBodyBytes`. `body.length` counts UTF-16 code units, not bytes. |
| **Co-op oversized/binary messages bypass rate count** | **P2 (prototype)** | Size/non-string guard returns before incrementing `windowCount`; giant WebSocket frames are still buffered by the engine before callback. No max connection/room count or per-IP throttle. |
| **Co-op unhandled upgrade/welcome errors** | **P2 (prototype)** | `WebSocketTransformer.upgrade` and the initial `socket.add(welcome)` / accept loop are outside the per-message try/catch; a malformed/closed handshake could throw and terminate the accept loop. No runtime tests. |
| **Co-op boss damage and leaderboard trust** | **P1 (public risk)** | Any client can deal up to 500 damage per message × 60/s = 30,000 damage/s to a 1,000-HP room boss. Leaderboard accepts arbitrary name/floor up to 10000 and lets any client replace an existing same-name entry. |
| **Gate UI shows base odds only** | **P3** | `gate_select_screen.dart:128-131` displays `EconomyState.dungeonDropOdds(rank)` (base odds) without showing the player's luck-adjusted odds, so the in-game “published” display does not reflect current PER/Fortune Eye effect. |

---

## 6. Loot Probability Comparison Tables

### 6.1 Model facts verified in code

- **Base odds source:** `EconomyState.dungeonDropOdds()` (`lib/core/models/economy.dart:43-108`); file unmodified from pre-Milestone-1 baseline. Base tables sum to `1.0` for all ranks.
- **Drop bonus derivation:** `DerivedStats.compute()` sets `dropBonus = (s.per * 0.015).clamp(0.0, 0.75)` where `s.per = base.per + gear.per` (`lib/core/models/stats.dart:98-100`); `_recomputeDerived()` adds `fortuneEyeRank * 0.10` and clamps final to `0.0..0.90` (`simulation.dart:330-343`). Fortune Eye rank max is 3 (0..3).
- **Bonus points used in tables:**
  - **None:** `0.00` (0 PER / no Fortune Eye bonus).
  - **Moderate:** `0.25` (e.g., base PER 10 → `0.15`, plus Fortune Eye rank 1 `+0.10`; or effective PER ~17 without Fortune Eye).
  - **High:** `0.50` (e.g., PER 20 → `0.30`, plus Fortune Eye rank 2 `+0.20`; or effective PER ~34).
  - **Maximum supported:** `0.90` (cap; reached with effective PER ≥ 40 + Fortune Eye rank 3, and anything above is clamped by `computeAdjustedDropOdds`).
- **Formula:** For each rarity with `base > 0`, `w = base * (1 + bonus * scale)`, where `scale = {common: 0.0, uncommon: 0.25, rare: 0.60, epic: 1.10, legendary: 1.60, mythic: 2.10}`; zero base gives `w = 0`; probabilities are `w / sum(w)`. Total is exactly `1.0` mathematically (displayed table components are rounded to 4 decimals and may differ by ±0.0001% from the displayed total).
- **Rolls per clear:** 2 for `e,d,c,b,a`; 3 for special ranks `s` and `red` (`simulation.dart:1480`); Tower floor victory rolls 1 item (`:1440-1445`). The table below is **per roll**, not per clear.

### 6.2 Per-rank probability tables (percent, per roll)

#### E-Rank (`GateRank.e`)

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Total |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| None `0.00` | 55.0000% | 30.0000% | 12.0000% | 2.5000% | 0.4500% | 0.0500% | 100.0000% |
| Moderate `0.25` | 52.5970% | 30.4823% | 13.1971% | 3.0482% | 0.6025% | 0.0729% | 100.0000% |
| High `0.50` | 50.3951% | 30.9243% | 14.2939% | 3.5506% | 0.7422% | 0.0939% | 100.0000% |
| Max `0.90` | 47.2316% | 31.5593% | 15.8698% | 4.2723% | 0.9429% | 0.1241% | 100.0000% |

#### D-Rank (`GateRank.d`)

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Total |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| None `0.00` | 42.0000% | 34.0000% | 18.0000% | 4.8000% | 1.0000% | 0.2000% | 100.0000% |
| Moderate `0.25` | 39.3812% | 33.8725% | 19.4093% | 5.7384% | 1.3127% | 0.2860% | 100.0000% |
| High `0.50` | 37.0697% | 33.7599% | 20.6531% | 6.5666% | 1.5887% | 0.3619% | 100.0000% |
| Max `0.90` | 33.8874% | 33.6050% | 22.3657% | 7.7070% | 1.9687% | 0.4664% | 100.0000% |

#### C-Rank (`GateRank.c`)

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Total |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| None `0.00` | 28.0000% | 34.0000% | 26.0000% | 9.0000% | 2.5000% | 0.5000% | 100.0000% |
| Moderate `0.25` | 25.5096% | 32.9120% | 27.2406% | 10.4544% | 3.1887% | 0.6947% | 100.0000% |
| High `0.50` | 23.4261% | 32.0017% | 28.2786% | 11.6712% | 3.7649% | 0.8576% | 100.0000% |
| Max `0.90` | 20.7185% | 30.8188% | 29.6274% | 13.2524% | 4.5137% | 1.0692% | 100.0000% |

#### B-Rank (`GateRank.b`)

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Total |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| None `0.00` | 18.0000% | 28.0000% | 32.0000% | 16.0000% | 5.0000% | 1.0000% | 100.0000% |
| Moderate `0.25` | 15.8625% | 26.2172% | 32.4301% | 17.9775% | 6.1688% | 1.3439% | 100.0000% |
| High `0.50` | 14.1788% | 24.8129% | 32.7688% | 19.5353% | 7.0894% | 1.6148% | 100.0000% |
| Max `0.90` | 12.1204% | 23.0961% | 33.1830% | 21.4396% | 8.2149% | 1.9460% | 100.0000% |

#### A-Rank (`GateRank.a`)

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Total |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| None `0.00` | 10.0000% | 22.0000% | 32.0000% | 24.0000% | 9.5000% | 2.5000% | 100.0000% |
| Moderate `0.25` | 8.4827% | 19.8282% | 31.2162% | 25.9570% | 11.2819% | 3.2340% | 100.0000% |
| High `0.50` | 7.3651% | 18.2287% | 30.6389% | 27.3983% | 12.5944% | 3.7746% | 100.0000% |
| Max `0.90` | 6.0829% | 16.3934% | 29.9766% | 29.0520% | 14.1002% | 4.3949% | 100.0000% |

#### S-Rank (`GateRank.s`)

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Total |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| None `0.00` | 5.0000% | 15.0000% | 30.0000% | 30.0000% | 15.0000% | 5.0000% | 100.0000% |
| Moderate `0.25` | 4.0879% | 13.0301% | 28.2064% | 31.2724% | 17.1691% | 6.2340% | 100.0000% |
| High `0.50` | 3.4572% | 11.6681% | 26.9663% | 32.1521% | 18.6690% | 7.0873% | 100.0000% |
| Max `0.90` | 2.7728% | 10.1899% | 25.6204% | 33.1069% | 20.2967% | 8.0133% | 100.0000% |

#### Red Gate (`GateRank.red`)

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Total |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| None `0.00` | 0.0000% | 10.0000% | 25.0000% | 35.0000% | 21.0000% | 9.0000% | 100.0000% |
| Moderate `0.25` | 0.0000% | 8.3579% | 22.6155% | 35.1032% | 23.1268% | 10.7965% | 100.0000%* |
| High `0.50` | 0.0000% | 7.2934% | 21.0697% | 35.1702% | 24.5057% | 11.9611% | 100.0000%* |
| Max `0.90` | 0.0000% | 6.1978% | 19.4789% | 35.2391% | 25.9246% | 13.1596% | 100.0000%* |

\* Displayed components round to `99.9999%` for Red rows; actual normalized sum is `1.0` (verified in computation). Zero-probability Red `common` remains `0.0000%` in `computeAdjustedDropOdds()`; see fallback note below.

### 6.3 Mathematical findings

- **Zero-probability rarities:** Red `common` has base `0.0` and adjusted weight `0.0` at all bonuses. It never appears in the computed table. However `_rollRarity()` fallback returns `ItemRarity.common` if no bucket matches; with the reversed loop and normalized sum ~1.0 this is only a floating-point tail possibility, not a practical drop rate, but it is a poor fallback target.
- **Monotonicity is per-rarity monotonic, not “all rarities increase”.** Writing `A = sum(base[r] * scale[r])` (a constant per rank), each probability is `base[r]*(1+b*s[r])/(1+b*A)`, so direction depends on `s[r] - A`:
  - E: `A ≈ 0.18275` → all non-common rarities (scales `0.25..2.10`) increase; common decreases.
  - D: `A ≈ 0.266` → uncommon (`0.25`) decreases; rare/epic/legendary/mythic increase.
  - C: `A ≈ 0.3905` → uncommon decreases; rare+ increase.
  - B: `A ≈ 0.539` → uncommon decreases; rare+ increase.
  - A: `A ≈ 0.7155` → uncommon and rare decrease; epic/legendary/mythic increase.
  - S: `A ≈ 0.8925` → uncommon and rare decrease; epic/legendary/mythic increase.
  - Red: `A ≈ 1.085` → uncommon and rare decrease; epic (slightly, `1.10 > 1.085`), legendary, mythic increase; common stays zero.
- **Quality progression:** Epic, Legendary, and Mythic probabilities increase monotonically with luck at every rank. Mythic/Legendary probabilities also increase monotonically across gate ranks at each fixed bonus (e.g., max luck Mythic: E 0.1241% → D 0.4664% → C 1.0692% → B 1.9460% → A 4.3949% → S 8.0133% → Red 13.1596%). Rare probabilities are not ordered strictly across ranks at high luck (`A` rare at max `29.9766%` is below `B` rare `33.1830%`), because higher-rank base tables reallocate weight to Epic+; this is not an inversion of quality tiers. Total always `1.0`.
- **High-luck economy impact:** The old bug at `0.90` bonus produced ~16% Mythic per E roll; the current model produces `0.1241%` Mythic in E (roughly 2.48× its `0.05%` base, still tiny) and `0.9429%` Legendary (≈2.1× base). At Red with 3 rolls/clear, max-luck Mythic is `13.16%` per roll (≈1.46× base) → roughly `34.5%` chance of at least one Mythic per Red clear at max luck vs roughly `24.7%` at base (independent-roll assumption); Legendary+ per Red roll is `39.08%` max vs `30.0%` base → roughly `77.7%` vs `65.7%` per clear. This is generous at Red by base design but not the old runaway bug, and the `0.90` clamp caps further scaling. Fortune Eye additionally adds `+15%` silver/gold per rank in `_killEnemy` (`simulation.dart:1049`), so maxing PER + Fortune Eye meaningfully accelerates currency and top-tier gear; monitor if Red/S economy matters, but no immediate unintended mathematical imbalance was found.

---

## 7. Save Persistence and Concurrency Analysis

### 7.1 Initialization and platform paths

- **Startup order:** `main()` calls `WidgetsFlutterBinding.ensureInitialized(); await SaveStore.init();` then sets orientation/UI mode and `runApp()`. Correct order verified. If `init()` fails it catches, sets `lastError`, leaves `_initialized = false`, and `main()` still proceeds; app can run without persistence.
- **Android:** `shared_preferences_android 2.5.5` registered; legacy plugin uses app-private `Context.MODE_PRIVATE` SharedPreferences (`LegacySharedPreferencesPlugin.kt`) and commits via `Dispatchers.IO.limitedParallelism(1)`. Permission-independent storage; `INTERNET` not needed for save. Cannot verify on device in this read-only review.
- **iOS/macOS:** `shared_preferences_foundation 2.5.7` exists in lockfile and conditional registrant; however there is **no `ios/` (or `macos/`) host project in the repository**, so iOS persistence/build cannot be verified here.
- **Web:** `save_store_stub.dart` returns `null` for legacy file. `shared_preferences_web 2.4.3` implements `setValue` with synchronous `window.localStorage.setItem(key, encoded)` and keys prefixed `flutter.` (so actual key is `flutter.shadow_gates_save_v1`). Browser storage failures (private mode/security/quota) throw from `setItem`; `SaveStore.save()` catches and records `lastError`, but has already mutated caches. No web device/browser test was performed.
- **Windows/Desktop:** `shared_preferences_windows 2.4.1` is a Dart-only plugin registered via generated `dart_plugin_registrant.dart`; stores `shared_preferences.json` under the application-support path provided by `path_provider_windows` (`%APPDATA%` style), using asynchronous API around synchronous file exists/create/write operations (`existsSync`, `createSync`, `writeAsStringSync`). `windows/flutter/generated_plugins.cmake` lists `jni` as FFI plugin, not `shared_preferences_windows`. Linux/macOS host folders absent.
- **Legacy desktop migration:** `lib/engine/save_store_io.dart` returns `null` immediately on Android/iOS; otherwise reads relative `File('shadow_gates_save.json')` synchronously. `SaveStore.init()` invokes it only when SharedPreferences key is null/empty, then persists the legacy JSON with `setString`. Caveats:
  - relative path depends on process CWD, so launch shortcuts/other working directories may not find the old file;
  - read exceptions are only `debugPrint`, not `lastError`;
  - if `setString` returns `false`, `lastError` is set then immediately cleared by `lastError = null` line 42;
  - legacy file is not deleted/marked migrated, so clearing prefs later can resurrect an older legacy save;
  - no JSON validity check before migrating;
  - migration is not tested.

### 7.2 Error handling and recovery

- `SaveStore.save()` returns `Future<bool>` and sets static `lastError` on false/exception, with `debugPrint`; `load()` catches getString errors into `lastError`.
- **Not observable to player:** no UI/controller reads `SaveStore.lastError`; `GameController._autoSaveIfNeeded()` ignores the Future and return value.
- **Not recoverable:** on failure, `SaveStore` leaves `_cachedJson` (and the SharedPreferences in-memory cache) holding the new value; the controller has already advanced `_lastSavedVersion`, so no retry occurs until another state change. There is no dirty flag, retry/backoff, backup save, corruption quarantine, or fallback copy.
- **Import error handling:** `GameController` calls `sim.importSaveJson(saved)` without checking the boolean. `importSaveJson()` catches all errors and returns `false` silently; because assignments happen incrementally before a possible throw, a malformed save can leave a partially mutated simulation. No schema `version` check.
- **Failed saves are only logged:** failures update static `lastError` and `debugPrint`, with no UI surfacing, no automatic retry, and no backup recovery path.

### 7.3 Concurrency and stale-overwrite analysis

- `GameController` triggers `SaveStore.save(sim.exportSaveJson())` from `_autoSaveIfNeeded()` without `await`; `_onTick()` can invoke this every tick when state changes, and `send()` calls it synchronously before returning. Rapid successive state changes (e.g., fast toggles/actions) can issue overlapping save Futures.
- **No app-level serialization/coalescing:** every call independently does `_cachedJson = json` then awaits `prefs.setString(saveKey, json)`. There is no write queue, single-flight future, sequence number, timestamp, or “reject older save” check. `SaveStore` has no knowledge of which JSON is newer.
- **Can async saves overwrite newer state with older state?**
  - At the API/design level: **yes, this is not prevented.** Correctness relies entirely on platform plugin write ordering. If an older save’s platform write executes later than a newer one (or a future platform implementation changes ordering), the older JSON wins on disk. The app has no guard.
  - On the currently inspected platform implementations in normal single-isolate flow:
    - Android legacy plugin serializes commits on `limitedParallelism(1)` IO dispatcher → likely ordered.
    - Web `localStorage.setItem` is synchronous → call order preserved.
    - Windows shares an in-memory preferences map and performs synchronous file write after async path lookup; same-key concurrent mutations generally end with the latest map value, but this is incidental behavior, not an enforced contract, and the writes still block the isolate.
  - Thus a stale overwrite is **possible by contract/design but not reproduced** on the inspected code paths; what is definitely observable is **failure/error-state racing**: if a newer save B fails while an older save A succeeds afterward, A sets `lastError = null` and returns `true`, masking B’s failure while in-memory `_cachedJson` holds B but persistence may hold A or nothing. Callers ignore both futures, so silent data loss is possible.
- **Rapid-save failure scenario:** state change 1 → save A launched unawaited; state change 2 → save B launched unawaited; B fails (quota/disk/exception), A completes later successfully → final `lastError` is null, disk lacks B’s data, `_cachedJson` has B, next restart loses state change 2 with no error shown. Conversely if A fails after B succeeds, stale failure flag remains until next save.
- **Save API failure before `init`:** if `init` failed, `save()` retries `SharedPreferences.getInstance()`; `_initialized` remains false but save can succeed. `_initialized` is not checked by save/load. This is only an observability/state inconsistency, not data loss by itself.

### 7.4 Legacy save compatibility and serial migration

- `exportSaveJson()` is still `version: 1` JSON with `serial` added and settings fields added; old v1 saves without `serial`/settings import with defaults (`serial` default 1, `sfxEnabled` default true, `autoBattleEnabled` default false; other missing sections are skipped/defaulted).
- `importSaveJson()` computes `maxSeenSerial` from `(data['serial'] as int? ?? 1) - 1`, scans `equipped` values, `inventory`, and `shadows` IDs with `RegExp(r'_(\d+)')` using `firstMatch`, then sets `_serial = max(_serial, maxSeenSerial + 1)`.
- Verified against current formats: `GearItem.generate()` id `item_${serial}_${rng.nextInt(99999)}` and shadow id `sh_${_serial++}` put serial first, so regex works. Starter gear in a fresh simulation consumes serials 1..3 before import, but `max(...)` handles imported higher serial correctly.
- **Edge cases not handled/covered:** IDs with another numeric segment before serial would parse the wrong number; IDs not matching `_(\d+)` don't advance; duplicate IDs already inside a corrupted save are not detected; `serial` present as double/string causes import cast error; import only scans persisted collections (fine for current runtime-only IDs, but no test for equipped/shadow scanning); no test actually generates a new item after legacy import and asserts its ID is unique; no test for malformed legacy desktop file.

---

## 8. Co-op Security Assessment

### 8.1 What the current protections do prevent

- **Basic malformed-message robustness at WS application level:** non-`String` frames and frames over `maxMessageBytes` (4096 UTF-16 code units) return; JSON decode/map/cast errors are caught in the per-message try/catch; non-map JSON is ignored. Top-level unexpected message types (`join_room`, `boss_damage`, then allowed `type` relay) are ignored if not matching; unknown fields on the relay path are stripped; binary/junk does not crash the message handler in normal testing (no runtime tests, only code inspection).
- **Relay field validation:** Only `type` in `{move, skill, arise}` is relayed; server replaces any client-supplied `playerId` with its session ID; `dx/dy` are clamped to `-1..1` when numeric; only selected fields forwarded in `safeMsg`.
- **Boss damage type/range checks:** `boss_damage` requires numeric `amount`, rejects `null`, `NaN`, `Infinity`, and `<= 0`; clamps accepted damage to `0..500` per packet; boss HP is clamped to `0..999999`.
- **Room ID shape:** `join_room` room ID must match `^[a-zA-Z0-9_-]{1,32}$`; invalid IDs fall back to `global_gate`.
- **Per-client message-rate cap (partial):** A counter limits processed messages after 60 in a 1-second fixed window per WebSocket session.
- **Lifecycle hygiene:** `pingInterval = 25s`; onDone/onError call `cleanupClient`; disconnect broadcasts `peer_left`; empty non-default rooms have `roomBossHp` entries removed; `_broadcastRoom` catches per-socket add exceptions.
- **Leaderboard shape bounds:** name trimmed/defaulted and truncated to 24 characters; `bestFloor` converted to int and clamped `0..10000`; duplicate exact names replaced; sorted descending, capped at 50; file loaded with malformed JSON catch.

### 8.2 What the protections do not prevent

- **No TLS and no authentication/authorization:** Plain `ws://0.0.0.0:8080/ws` and HTTP `/leaderboard`; any client on the network can connect, join any room, send relay commands, damage bosses, and post leaderboard entries. `playerId` stamping prevents trivial client-supplied ID spoofing *within a session message*, but provides no authentication, session ownership, reconnect protection, or anti-abuse identity. Do not expose this relay to the public internet and do not describe it as secure public multiplayer.
- **Client-controlled `boss_damage` remains fundamentally trusted:** Server only bounds each packet to 500 and validates JSON type; it does not derive damage from authoritative stats/skills/cooldowns or even enforce a per-second damage budget beyond the 60 msg/s counter. At 60 × 500/s = 30,000 damage/s, any single client can kill the 1,000-HP default/room boss essentially instantly. A client can also send repeated/rapid damage from multiple connections. The clamp stops one-packet absurd values but not cheating or griefing. `boss_state` is broadcast as truth to room clients.
- **Rate limiting is weak and not global:** Fixed 1-second windows reset based on first message, allowing bursts across boundaries; only processed messages counted (oversized/binary frames return before count); per-connection only — unlimited connections with no max clients/rooms/per-IP throttle/idle TTL; no cap on total `roomBossHp` map size or WebSocket outgoing buffer backpressure. It does not protect against resource exhaustion.
- **Payload/message limits are not robust:**
  - WebSocket `raw.length > 4096` counts code units, not UTF-8 bytes; oversized frames are fully received/buffered by engine before callback.
  - HTTP POST early `Content-Length` check rejects >1024, but chunked/unknown `contentLength` skips early check and `utf8.decoder.bind(request).join()` buffers the whole body into memory before checking `body.length > 1024`; `body.length` is code units, not bytes. A chunked large body is a memory DoS.
  - No HTTP rate limit; every POST performs `leaderboardFile.writeAsStringSync` synchronously on the event loop (blocking DoS), and leaderboard path is relative to CWD (Docker `WORKDIR /app` matches `server/leaderboard.json`, local launch from repo root expected).
  - Malformed existing `leaderboard.json` entries are not re-sanitized on load; a non-int `bestFloor` in a loaded entry can throw during `sort` on later POST (caught, prevents file write).
  - `skill` string on relay is not validated against `SkillId`; arbitrary string up to message size is forwarded; if client consumers trust skill names, downstream validation is required. `type` is validated only against three strings. Unexpected `event` strings fall through to the `type` relay branch, which is not a bypass of `type` allowlist/field stripping but means `event` is not an allowlisted dispatch field.
  - Server accept loop robustness: `WebSocketTransformer.upgrade` and initial `socket.add(welcome)` are outside try/catch; failure could propagate out of the `await for` and terminate the server. No tests verify server behavior under malformed HTTP/WS or disconnect races.
- **Leaderboard trust:** Completely client-submitted; any client can claim any name and `bestFloor = 10000`, and `removeWhere((e) => e['name'] == name)` lets anyone overwrite/delete another player’s same-name entry. Sanitization only limits string length/floor range; it does not verify gameplay, authenticate identity, prevent replay/spam, or establish a trustworthy ranking. Report/GDD acknowledge server-authoritative leaderboard redesign is pending; the implemented code must not be presented as trustworthy ranking.

### 8.3 Malformed/unexpected message bypass summary

- **Blocked/contained:** malformed JSON, non-map JSON, wrong field types (throws inside per-message try), unknown relay `type`, oversized String frames, binary frames, non-positive/NaN/Infinite `boss_damage`, extreme `dx/dy`, invalid room IDs, direct `playerId` spoof in relay messages, huge leaderboard name/floor.
- **Not blocked:** resource exhaustion via chunked HTTP body, unbounded connection/room counts, oversized WebSocket frame buffering, oversized/binary frame rate-limit bypass, fixed-window burst, instant boss-kill via valid repeated `boss_damage`, arbitrary room access, arbitrary leaderboard name/score/overwrite, arbitrary `skill` string, and any TLS/auth/identity trust. Public release would be irresponsible without protocol redesign.

---

## 9. Test Coverage Gaps

### 9.1 Existing tests in `test/milestone1_p0_test.dart`

| Test | Genuine? | Assessment |
| :--- | :--- | :--- |
| `SaveStore` simulated restart | **Partial / genuine basic path** | Actually writes JSON via `SaveStore.save()` into mocked SharedPreferences, resets SaveStore statics, re-inits, reloads, imports and checks level/silver/settings. It does not simulate platform persistence, failed writes, multiple saves, legacy migration, corrupt JSON, or recovery. `resetForTesting()` clears only SaveStore fields, not the mock platform store, so it validates key/JSON wrapper, not real process restart. |
| Base odds match published table + sum at 0/.25/.50/.90 | **Weak/tautological for base table** | Compares `computeAdjustedDropOdds(rank, 0)` to the same `EconomyState.dungeonDropOdds(rank)` source rather than hard-coded published values. Normalization and red-common-zero checks are useful; does not test `_rollRarity`, clamp boundaries (`<0`, `>0.90`), `NaN`/`Infinity`, or empirical distribution. |
| High PER + Fortune Eye 3/3 E-Rank | **Partial implementation-level** | Sets PER=60 and Fortune rank 3, asserts adjusted E probabilities satisfy loose bounds (`mythic < .005`, `legendary < .02`) and increase vs base. Does not sample `_rollRarity()` or prove “not guaranteed” empirically; uses `computeAdjustedDropOdds` directly. |
| “Statistical sample with max dropBonus…” | **Mismatch / does not test claimed behavior** | Does not sample loot or inspect rarity at all. It creates two identical seeds, enters E, calls `debugClearWave()`, and asserts enemy counts equal. This is a determinism test for enemy spawn/clear side effects, not a statistical loot-table test. Misleading name/claim. |
| `debugForceEpicDrop` does not increment `itemsCrafted` | **Genuine** | Checks inventory gains item and `itemsCrafted` remains `0`. Good. Does not check `saveVersion`/persistence. |
| Daily streak same/consecutive/skipped day | **Genuine normal-date behavior** | Uses explicit `DateTime` dates and checks streak preservation/reset plus some daily counters. Only tests Day 1→2→4; no month/year/leap-year boundaries, no backwards clock, no malformed `dailyDateKey`; DST-sensitive construction (`add(Duration(days: ...))`) and does not test DST production behavior. |
| `_serial` persistence + legacy v1 regex | **Partial** | Genuine round trip for two summons and legacy JSON without `serial`/settings; asserts `nextSerial >= beforeSerial` (weak; not exact) and legacy `nextSerial > 42`, settings defaults. Does not test generated ID uniqueness after import, equipped/shadow ID scanning, serial field lower than max ID, malformed values, or multiple legacy formats. |

### 9.2 Missing tests (recommended additions — not made in this read-only review)

- **Save multiple consecutive/rapid saves:** verify final persisted JSON is newest, no lost update/reordering, and no stale overwrite even when calls overlap. Requires injectable/fake platform store with controllable completion order.
- **Failed save:** simulate `setString` returning `false` and throwing; assert `lastError`, return value, caller retry/dirty behavior, cache rollback or explicit recovery, and no false `lastError = null` from older completion.
- **Legacy desktop file migration:** test `save_store_io.dart` path handling/read error/failed migration write/`lastError` retention, JSON validation, legacy deletion/marker semantics. Current hard-coded relative `File` makes this hard without refactor/injection.
- **Save import corruption:** malformed JSON, wrong types, `version` validation, partial mutation prevention/rollback, unknown enum names, negative/huge fields.
- **Serial collision edge cases:** serial smaller than max item/shadow ID; equipped + inventory + shadow IDs with serial positions; generation of new item IDs after legacy import and assertion of uniqueness; corrupted duplicate IDs; large serial.
- **Loot boundaries/extremes:** `dropBonus < 0`, `> 0.90`, `NaN`, `Infinity`, exact `0.0/1.0` RNG values, clamp behavior at `.90`, Red zero-probability fallback, cumulative precision; Monte Carlo or mocked-RNG `_rollRarity()` distribution test with deterministic draws; actual “statistical sample” test currently missing.
- **Daily reset month/year/DST/leap/backward clock:** Dec 31→Jan 1, Feb 28→Mar 1 leap/non-leap, timezone/DST spring-forward/fall-back, skipped multiple days, clock rollback.
- **Co-op server tests:** none exist. Need tests for relay filtering, `boss_damage` NaN/Inf/0/negative/>500 and multi-packet DPS, room regex/join/leave cleanup, oversized/binary frames, rate-limit boundary, HTTP chunked/oversized body, malformed leaderboard entries/overwrite/floor/name bounds, malformed upgrade/disconnect handling.
- **Real platform persistence:** Android release/restart and browser reload pending as report notes; iOS has no host project to test.

---

## 10. Recommended Corrective Actions (Ordered by Priority)

### P0 — Before declaring Milestone 1 complete / moving to Milestone 2

1. **Harden `SaveStore` write lifecycle (data integrity):**
   - Serialize saves in `SaveStore` (single-flight queue or coalescing “latest wins” writer); return/await the actual write completion; never allow an older write to complete after a newer one.
   - Do not advance `GameController._lastSavedVersion` until save succeeds; maintain a dirty flag and retry failed saves (with backoff) or surface a retry UI. Keep `_cachedJson` consistent with persisted state or clearly mark it dirty; avoid optimistic cache updates that pretend success.
   - Make `lastError` sequence-aware so an older success cannot clear a newer failure; expose save status/error to the UI/log.
2. **Fix migration/import error handling and recovery:**
   - In `SaveStore.init()`, do not clear a migration `lastError`; distinguish “no existing save” from “migration failed”; keep `_initialized` semantics clear.
   - Validate legacy/imported JSON before persisting/importing; make `importSaveJson` atomic (parse/validate into temporary state or snapshot/rollback) and have `GameController` check its return value, log/report failure, and preserve the broken save/backup rather than silently starting partially mutated.
   - Decide legacy file cleanup/marker semantics (e.g., delete/rename after successful migration or store migration-complete marker) to prevent stale resurrection; document working-directory dependency or resolve legacy path appropriately.
3. **Add/repair the P0 regression tests listed in §9** — especially failure handling, overlapping saves, legacy migration, serial collision generation, corrupt import, daily month/year/DST, extreme/boundary luck and an actual `_rollRarity()` statistical/mocked-RNG test. Replace the misleading “statistical sample” test. (No test changes were made during this read-only review.)
4. **Co-op decision gate:** Keep server explicitly LAN/prototype-only and do not expose publicly as secure. Before any public multiplayer, implement the approved protocol redesign: TLS (`wss://`), session auth/identity, server-authoritative combat/boss HP/damage/loot/leaderboard, cooldowns/range/speed validation, per-IP/connection/room limits and idle eviction. At minimum now: enforce streaming body cap for chunked HTTP, apply rate limit/byte cap uniformly before buffering, cap connections/rooms, wrap upgrade/welcome/accept loop errors, validate `skill` values, throttle leaderboard writes, and validate loaded leaderboard entries. Add server tests.

### P1 — High-priority correctness / documentation

5. **Fix daily reset DST sensitivity:** compute calendar-day differences using UTC-normalized calendar dates (e.g., `DateTime.utc(y,m,d)`) or date-only epoch arithmetic rather than local `difference(...).inDays`; add timezone/DST/month/year tests.
6. **Harden loot edge handling:** make `computeAdjustedDropOdds` handle non-finite input defensively and document clamp behavior; make `_rollRarity()` fallback target the last positive-probability rarity (or assert cumulative sum) instead of `common` so Red zero-probability cannot leak; consider adding an explicit test for Red common across many seeded rolls.
7. **Correct verification/documentation statuses (future docs task, not modified in this review):**
   - Update `MILESTONE_1_P0_REPORT.md` / `COMPASS.md` / `TECHNICAL_RISKS.md` / GDD to distinguish **source-verified / unit-tested / device-pending** and not mark `Verified` where only source inspection or a mock test exists.
   - Correct inaccuracies: “sliding window” → fixed window; “moved saves off synchronous UI-thread file writes” (Windows/web caveat); “statistical sample” test description; `windows/flutter/generated_plugins.cmake` is `jni`, not `shared_preferences`; `applicationId` is set, not commented; GDD “never silently swallowed” error claim; leaderboard sanitization ≠ trust.
   - Record the new P0/P1/P2 risks from §5 in `TECHNICAL_RISKS.md`.

### P2 — Platform / polish

8. **Platform checks when approved:** run Android release/restart test and Chrome reload persistence test; verify Windows actual disk save/restart; create/verify iOS host project if iOS is a target; replace Android debug signing with a release keystore (`R-08`); finish `web/index.html` branding (`title`, description, apple title); consider Android label capitalization.
9. **UI transparency / minor game fixes:** show luck-adjusted drop odds in Gate Select or clearly label base odds as base; increment `saveVersion` in `debugForceEpicDrop` if debug drops should autosave; revisit `Fortune Eye` gold/silver + drop combined economy if balance targets require.
10. **Architecture deferrals:** proceed with P1 modularization (`R-05`), rendering/Flame direction decisions, web WS transport (`R-07`), and remaining `R-15` Mini-Radar `SafeArea`/RTL only after P0 closure.

---

## 11. GO / NO-GO Recommendation for Milestone 2

# **NO-GO**

**Do not proceed to Milestone 2 on the assumption that Milestone 1 P0 stability and data integrity are verified complete.**

The reasoning is specific:

- The **rarity probability fix (`R-03`) is accepted** as implemented; the old flat-subtraction bug is gone, normalization is correct, and the balance curve is acceptable with minor caveats.
- **Save/persistence P0 is not fully closed:** failed saves are not retried or surfaced to the player, an older save completion can clear a newer failure, migration failure errors are erased, corrupt imports are silently ignored/partially applied, and none of these are tested. Real Android/Web/desktop restart verification is still pending, and iOS is unbuildable in this repo.
- **Co-op hardening is prototype-only**, which is acceptable only if explicitly kept out of public exposure; it is not a verified secure public backend.
- **Tests and documentation overstate coverage/verification**, so moving on would lock in unsupported “Tested/Verified” status.

**Minimum conditions to reconsider a GO after a focused P0 follow-up (ideally a short Milestone 1.2):**

1. Serialize/retry/surface save writes and fix migration/import error paths and cache/disk consistency (P0 items 1–2 in §10).
2. Add and pass the failure/multi-save/migration/serial/corrupt-import/loot-boundary/daily-boundary regression tests (P0 item 3), including an actual RNG/mocked-roll rarity test replacing the misleading test.
3. Correct documentation/report status labels and inaccuracies, and keep co-op explicitly LAN/prototype-only unless the full authoritative/TLS/auth redesign is approved.
4. Perform permitted device/browser restart verification when the user authorizes it.

*A narrow exception:* if Milestone 2 work is strictly limited to **non-persistence, non-networking P1 modularization** and the user explicitly accepts the open save/co-op risks, that work could be started in parallel. For a normal gate review, the recommendation remains **NO-GO**.

---

*End of Milestone 1.1 verification report. No source, test, configuration, asset, or existing documentation files were modified; only this report was created.*
