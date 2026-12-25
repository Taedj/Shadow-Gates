# COMPASS.md — Shadow Gates (بوابات الظل) Living Progress Tracker

> **Purpose:** Single live dashboard tracking where the project stands, what is done, what is broken/risky, and what comes next.  
> **Rule:** Update this file + affected `gdd/` & `audit/` docs **after every code modification**.  
> **Last Updated:** `2026-12-25`  
> **Current Stage:** `Milestone 1.2 — Save Integrity, Recovery & Regression Hardening (Implemented; Unit-Tested; Android debug cold-start Device-Verified)`  
> **Baseline Verification:** `flutter analyze`: **0 issues** • `flutter test`: **69/69 passing** • `dart analyze server/coop_server.dart`: **0 issues** • Android `Device-Verified` (debug APK, realme RMX3850 / Android 16): cold-start save load, title→hub, Settings layout, no logcat errors  
>
> **Evidence labels:** `Implemented` (code exists) • `Source-Verified` (inspected/analyzed, not executed on target) • `Unit-Tested` (automated tests with mocks/unit/widget harnesses) • `Device-Verified` (real target device/browser run) • `Production-Ready` (release-hardened) • `Blocked` (requires an unapproved decision/redesign). `Planned` marks unstarted backlog items.
>
> **Current evidence gap:** Android device verification covers one real phone's debug APK cold-start persistence/read path and three inspected screens only (`audit/ANDROID_DEVICE_VERIFICATION_2026-12-25.md`). No controlled write→force-stop→relaunch play roundtrip, release build/signing, full screen sweep, Web/desktop run, or deployment has been executed.

---

## 1. Overall Evolution Progress

| Track | Status | Progress | Notes |
| :--- | :---: | :---: | :--- |
| **Core Simulation & Math** | `Unit-Tested` | █████████░ `90%` | `_rollRarity()` boundary-hardened (`R-03`), DST-safe calendar `dailyStreak` reset (`R-15`), `debugForceEpicDrop` fixed; P1 modular split pending |
| **World / Story / Codex / Quests** | `Unit-Tested` | ████████░░ `80%` | `Q0.1–Q3.1`, Daily Trial (calendar-safe streak reset), 7 Achievements, 8 Codex entries, 4 Story cards |
| **Classes / Skills / Shadow Army** | `Unit-Tested` | █████████░ `85%` | 4 Classes, 6 Sub-Evos, 6 Skill Nodes, Respec, 4-tier Shadow evolution |
| **Items / Forge / Economy** | `Unit-Tested` | █████████░ `90%` | Multiplicative drop odds (`R-03`) with non-finite bonus guards + positive-probability fallback; persisted `_serial` (`R-06`) |
| **Rendering / Animation / Camera** | `Source-Verified` | ████░░░░░░ `40%` | Vector `CustomPainter` + oblique 2.5D; `FloatingText` RTL fixed; sprites/shaders/camera deferred |
| **Audio & Haptics** | `Implemented` *(partial)* | ████░░░░░░ `40%` | Haptics work; `sfxEnabled`/`autoBattleEnabled` persistence `Unit-Tested`; 6 `.wav` files still unwired (`R-11`) |
| **Save / Persistence** | `Device-Verified` *(Android debug cold-start)* + `Unit-Tested` | █████████░ `94%` | `SharedPreferences` (`R-01`), serialized latest-wins saves, bounded retry/backoff, error sequencing, validated atomic import, legacy migration with non-destructive marker (`R-06`); realme RMX3850 Android 16 debug APK cold-start loaded saved progress and rendered hub/settings with no errors; controlled write→relaunch roundtrip & release build pending |
| **Mobile & Platform Readiness** | `Device-Verified` *(debug APK on 1 device)* + `Source-Verified` | ████████░░ `75%` | Realme RMX3850 Android 16 debug APK install/launch (landscape RTL, hub, Settings) verified; main `INTERNET` perm added (`R-02`); `web/manifest.json` updated; release keystore (`R-08`) pending; iOS/Linux/macOS host shells not scaffolded/verified |
| **Multiplayer & Backend** | `Source-Verified` | █████░░░░░ `45%` | Non-breaking guards added to `coop_server.dart` (`R-04`); **LAN prototype only, not `Production-Ready`**; TLS/auth/authority redesign `Blocked` pending approval |
| **UI / UX & Localization (AR/EN)** | `Unit-Tested` *(widget)* | ████████░░ `82%` | Full AR RTL default + EN toggle, `FloatingText` RTL fixed, zero overflows @ `1280×720` & `844×390` in widget tests; no device/browser run |

---

## 2. Active Priority Queue (From `audit/TECHNICAL_RISKS.md`)

Status legend: `Planned` • `Implemented` • `Source-Verified` • `Unit-Tested` • `Device-Verified` • `Production-Ready` • `Blocked`

### P0 — Critical Blockers (Milestone 1 / 1.2)
- [x] **`R-01`** **`[Device-Verified]`** *(Android debug cold-start)* `SaveStore` migrated to `shared_preferences: 2.5.6` with serialized latest-wins writes, bounded retry/backoff, `SaveStatus`/`hasPendingSave`/`lastError`, controlled completion for every save request, and hermetic test hooks. Realme RMX3850 (Android 16) verified: APK hash match, existing on-device save written by this build loaded after `force-stop` + cold launch, prefs untouched by read-only navigation. Controlled write→force-stop→relaunch gameplay roundtrip and release build still pending.
- [~] **`R-02`** **`[Source-Verified]`** Added `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml`; presence confirmed in installed debug APK launch, but no on-device network call was exercised (Co-op LAN not run on device).
- [x] **`R-03`** **`[Unit-Tested]`** Replaced `_rollRarity()` flat subtraction with normalized multiplicative `computeAdjustedDropOdds()`; Milestone 1.2 adds non-finite/negative/excessive bonus guards, zero-probability-safe `rollRarityFromOdds()`, and deterministic seeded rarity-roll tests.
- [~] **`R-04`** **`[Source-Verified]` / production `[Blocked]`** Non-breaking validation/rate-limit/cleanup guards in `server/coop_server.dart`; **TLS (`wss://`), auth, server-authoritative state, bounded connections/rooms/body buffering, and leaderboard trust require approved protocol redesign**.

### P1 — Architecture & Platform Foundations
- [ ] **`R-05`** **`[Planned]`** Modularize `simulation.dart` (`2,481+` lines) and `game_screen.dart` (`1,134` lines)
- [x] **`R-06`** **`[Device-Verified]`** *(Android debug cold-start)* Persist `_serial` counter + legacy v1 regex scan (all ID collections); atomic validated import prevents partial mutation/corruption; async `SharedPreferences` saves replace sync file writes. On-device save contains persisted `serial`, equipment/shadow IDs, and loaded cleanly after cold restart. Full mutation→relaunch roundtrip still pending.
- [~] **`R-07`** **`[Source-Verified]`** Web `localStorage` via `SharedPreferences` + `web/manifest.json` (`landscape`, branding) updated; **WebSocket Web transport still pending; browser run not executed**.
- [ ] **`R-08`** **`[Planned]`** Configure Android release keystore & adaptive launcher icon *(production release `Blocked`)*
- [ ] **`R-09`** **`[Planned]`** Auto-Battle yields cleanly when player drags the virtual joystick

### P2 — Game Feel, Rendering, Camera & Polish
- [ ] **`R-10`** **`[Planned]`** Configurable Co-op server URL (Settings + `--dart-define`)
- [~] **`R-11`** **`[Implemented]`** `sfxEnabled` & `autoBattleEnabled` persisted (`Unit-Tested`); **real `.wav` audio playback still pending**
- [ ] **`R-12`** **`[Planned]`** Entity-to-entity separation, projectile-vs-pillar collisions, safe spawn checks
- [ ] **`R-13`** **`[Planned]`** Pause repaint gating, `TextPainter` caching, `Camera2D` with lerp/zoom/look-ahead/`screenToWorld`
- [ ] **`R-14`** **`[Planned]`** Route remaining direct UI calls through `GameCommand` + complete `GameCommand.toJson()` (`subEvolution`, `isHpPotion`)
- [~] **`R-15`** **`[Unit-Tested]`** Fixed `debugForceEpicDrop()` (`itemsCrafted++`), DST-safe calendar `dailyStreak` reset, `FloatingText` RTL; **`Mini-Radar` `SafeArea`/RTL pending**

### P3 — Repo Hygiene
- [x] **`R-16`** **`[Source-Verified]`** Added `shadow_gates_save.json`, `shadow_gates_save.json.migrated`, and `server/leaderboard.json` to `.gitignore`; pre-Milestone 1 checkpoint committed; persistence tests isolated from developer root save files.

---

## 3. Open Design Decisions (Pending Approval)
1. **Rendering Engine:** Stay on enhanced **`CustomPainter` + sprite/shader layers**, OR migrate world canvas to **Flame**?
2. **Art Style:** Keep procedural vector rigs, hybrid (vector + painted portraits/icons), OR full **2D sprite sheets / tilesets**?
3. **Multiplayer Redesign (`R-04`):** Approve breaking protocol migration to TLS (`wss://`) + session auth + server-authoritative combat/loot, or keep LAN-only prototype?

---

## 4. Document Cross-Links
- **Milestone Reports:** [ANDROID_DEVICE_VERIFICATION_2026-12-25.md](../audit/ANDROID_DEVICE_VERIFICATION_2026-12-25.md) • [MILESTONE_1_P0_REPORT.md](../audit/MILESTONE_1_P0_REPORT.md) • [MILESTONE_1_2_REPORT.md](../audit/MILESTONE_1_2_REPORT.md) • [MILESTONE_1_1_VERIFICATION_REPORT.md](../audit/MILESTONE_1_1_VERIFICATION_REPORT.md)
- **Game Design (Codebase-Exact):** [00_INDEX.md](00_INDEX.md) • [01](01_WORLD_STORY_AND_CODEX.md) • [02](02_CLASSES_STATS_AND_SKILLS.md) • [03](03_GATES_TOWER_AND_BESTIARY.md) • [04](04_ITEMS_LOOT_FORGE_AND_ECONOMY.md) • [05](05_QUESTS_ACHIEVEMENTS_AND_UI.md) • [06](06_DATA_SCHEMA_AND_MULTIPLAYER.md)
- **Technical Audit Reports:** [PROJECT_AUDIT.md](../audit/PROJECT_AUDIT.md) • [CURRENT_ARCHITECTURE.md](../audit/CURRENT_ARCHITECTURE.md) • [EXISTING_ASSETS_CATALOG.md](../audit/EXISTING_ASSETS_CATALOG.md) • [RENDERING_AND_ANIMATION_AUDIT.md](../audit/RENDERING_AND_ANIMATION_AUDIT.md) • [DUNGEON_AND_CAMERA_AUDIT.md](../audit/DUNGEON_AND_CAMERA_AUDIT.md) • [GAMEPLAY_SYSTEMS_AUDIT.md](../audit/GAMEPLAY_SYSTEMS_AUDIT.md) • [TECHNICAL_RISKS.md](../audit/TECHNICAL_RISKS.md)

---

## 5. Change Log (Newest First)

| Date | Summary | Touched Docs |
| :--- | :--- | :--- |
| `2026-12-25` | **Android Device Verification (debug, realme RMX3850 / Android 16):** Installed debug APK hash matched local `build/app/outputs/apk/debug/app-debug.apk`; saved progress (Lv.47 monarch/nightblade, hub resources, tower 103) loaded after `am force-stop` cold restart; Arabic RTL title/hub/Settings rendered without overflow or logcat errors; read-only navigation left prefs untouched; save shows `dailyDateKey: 2026-12-25` after CET midnight. No source/code changes; controlled write→relaunch roundtrip, release signing, full screen sweep, and Web/desktop remain pending. | `audit/ANDROID_DEVICE_VERIFICATION_2026-12-25.md`, `audit/TECHNICAL_RISKS.md`, `gdd/COMPASS.md` |
| `2026-12-24` | **Milestone 1.2 — Save Integrity, Recovery & Regression Hardening:** Serialized latest-wins `SaveStore` writes with bounded retry/backoff, dirty/pending tracking, sequence-safe error state, exception containment, and confirmed-save version tracking in `GameController`; full validation-first atomic `importSaveJson` with `lastImportError`, default application for missing optional sections, and corrupt-save auto-save blocking; validated non-destructive legacy desktop migration with `.migrated` marker and explicit failure statuses; DST-safe UTC-normalized calendar-date daily reset; non-finite/excessive loot bonus guards and positive-probability rarity fallback (`rollRarityFromOdds`); 27 new regression tests (`test/milestone1_2_test.dart`), deterministic seeded rarity test, hermetic save test hooks. `dart analyze`: **0**, `flutter analyze`: **0**, `flutter test`: **69/69 passed** (unit/widget/mock tests only; no device verification). | `audit/MILESTONE_1_2_REPORT.md`, `audit/MILESTONE_1_P0_REPORT.md`, `audit/TECHNICAL_RISKS.md`, `gdd/COMPASS.md`, `gdd/00_INDEX.md`, `gdd/04_*.md`, `gdd/05_*.md`, `gdd/06_*.md` |
| `2026-12-24` | **Milestone 1 — P0 Stability & Data Integrity:** Fixed `R-01` (`SharedPreferences` + legacy migration), `R-02` (Android `INTERNET`), `R-03` (multiplicative drop odds), `R-04` (non-breaking server guards), `R-06` (`serial` + async save), `R-16` (`.gitignore` + checkpoint), plus `debugForceEpicDrop`, `dailyStreak`, `FloatingText` RTL, `sfxEnabled`/`autoBattleEnabled` persistence, `web/manifest.json`. `dart analyze`: **0**, `flutter analyze`: **0**, `flutter test`: **42/42 passed** *(historical snapshot; later superseded by 69/69 after Milestone 1.2)*. | `audit/MILESTONE_1_P0_REPORT.md`, `audit/TECHNICAL_RISKS.md`, `gdd/COMPASS.md`, `gdd/04_*.md`, `gdd/06_*.md` |
| `2026-12-24` | Organized all 7 technical audit reports into `audit/`; created living `gdd/COMPASS.md` tracker; baseline locked with zero gameplay changes. | `audit/*`, `gdd/COMPASS.md`, `gdd/00_INDEX.md` |
| `2026-12-24` | Completed full read-only codebase audit identifying `R-01`..`R-16` risks and doc-vs-code drift. | `audit/*` |
| `2026-12-24` | Generated codebase-exact GDD suite in `gdd/`. | `gdd/00..06*.md` |
| `2026-12-24` | Stage 2 Track 1 & 2: Hub Gate portal, ARISE soul beacons, weapon glow/hilt, 7 named Bosses, 6 `.wav` SFX assets, 5 Android launcher icons, persistent server leaderboard, `Dockerfile`. | `PARTNER_REVIEW_GUIDE.md` |
