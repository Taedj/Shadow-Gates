# COMPASS.md — Shadow Gates (بوابات الظل) Living Progress Tracker & Agent Rulebook

> **READ THIS FIRST.** When starting any new coding session (with any AI model), read this file before planning, editing, building, or documenting. It is both the **rulebook** and the **single live progress dashboard** for the project.

---

## 0. START HERE — Mandatory Rules for All AI Agents

Every agent working on this repository **MUST** follow these rules without exception:

1. **Android Mobile Only (Hard Rule):**
   - This is an **Android mobile game** (landscape `sensorLandscape`).
   - Focus **all** development, fixes, builds, tests, and proposals on **Android** (iOS only if/when requested and scaffolded).
   - **Desktop (`windows/`) and Browser (`web/`/Chrome) are OUT OF SCOPE.** Leave those folders intact as inactive future targets—do **not** delete them, and do **not** spend time building, fixing, verifying, or proposing Web/desktop work unless the user explicitly changes this rule.
2. **Default Language & UX:**
   - Default language is **Arabic (RTL)** with a live **English (LTR)** toggle (`lib/core/i18n/app_locale.dart`). Every new visible string must be localized in both AR and EN and checked for mobile landscape layout (`844×390` and `1280×720` tablet).
3. **Update `gdd/` and `COMPASS.md` on EVERY Modification or Action (Mandatory):**
   - After **any** code change, fix, refactor, build check, or device test:
     - Update **`gdd/COMPASS.md`** (statuses, progress %, baseline verification, and add a dated Change Log entry).
     - Update **every affected doc in `gdd/`** (`00_INDEX.md` .. `06_DATA_SCHEMA_AND_MULTIPLAYER.md`) so docs never drift from the actual codebase.
     - Update **`audit/TECHNICAL_RISKS.md`** for any risk status change (and add a report in `audit/` for milestones or device runs).
4. **Honest Standardized Evidence Labels:**
   - Only use these exact labels: `Implemented` • `Source-Verified` • `Unit-Tested` • `Build-Verified` • `Device-Verified` • `Browser-Verified` • `Production-Ready` • `Blocked` • `Pending` (`Planned` = unstarted backlog).
   - **Never** claim `Device-Verified` or `Production-Ready` without real Android hardware evidence. If no device run occurred, report the build/test result and mark on-device checks explicitly **`Pending`**.
5. **Preserve Existing Work & Scope:**
   - Never discard, reset, overwrite, or delete existing working-tree changes, user save files, or historical milestone/audit reports.
   - Public/cloud multiplayer remains **out of scope and `Blocked`**; `server/coop_server.dart` stays a LAN/local prototype only.
   - Do **not** deploy/install onto the user's phone unless explicitly asked (or when the user authorizes device testing).
6. **Standard Android Verification Loop:**
   - For M2.5 Steps 5 and 6, run `flutter analyze` and the relevant Flutter tests. Run server analysis when the work affects server code.
   - Defer the Android debug APK to M2.5 Step 7. At final verification, run `flutter analyze`, `dart analyze server/coop_server.dart`, and the full `flutter test` suite. Build with `flutter build apk --debug`, or use `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` if Kotlin incremental caching fails (R-18).
7. **Before You Start Checklist:**
   - Read this file (`gdd/COMPASS.md`) → read `AGENTS.md` → check relevant `gdd/01..06*.md` and `audit/TECHNICAL_RISKS.md` → inspect actual source code (never assume docs are ahead of code) → confirm scope before large refactors (`R-05`, Flame/art/multiplayer decisions in §3).
8. **Conserve Tokens and Keep Work Focused:**
   - Perform only changes and checks essential to the authorized step. Skip optional work, redundant commands, and unrelated cleanup. Keep updates and reports concise while recording results and open issues.

---

> **Last Updated** · `2026-12-27`
>
> **Active Platform Focus** · Android mobile only. See `AGENTS.md`.
>
> **Current Stage** · M2.5 complete (7/7 steps). M2.6 [map travel and editor preview](WORLD_MAP_CONTRACT.md) `Implemented`. The standalone local browser editor is an authorized development tool for the Android game. Device checks and tuning are `Pending`. Dynamic Gates remain `Planned`.
>
> **Baseline Verification** · [GitHub APK updater](../audit/APK_UPDATER.md) · Flutter and server analyzers found **0 issues**. Full suite **298/298** `Unit-Tested`. Android debug APK `1.0.1+2` `Build-Verified` via R-18. Live GitHub and Android installer checks `Pending`. Production release `Blocked` (R-08).
>
> **Evidence labels:** `Implemented` (code exists) • `Source-Verified` (inspected/analyzed, not executed on target) • `Unit-Tested` (automated tests with mocks/unit/widget harnesses) • `Build-Verified` (build artifact produced) • `Device-Verified` (real target device run) • `Browser-Verified` (browser run) • `Production-Ready` (release-hardened) • `Blocked` (requires an unapproved decision/redesign) • `Pending` (not yet executed). `Planned` marks unstarted backlog items.
>
> **Current evidence gap:** Verification covers one Android 16 phone (debug APK only; release config/build not verified, `R-08`) and headless desktop Chrome 159 on localhost (historical, not active target). Save-failure/corrupt-save recovery UI (`R-17`) is now `Implemented` + `Unit-Tested` with limited on-device verification; default `flutter build apk --debug` failed in this environment (`R-18`, Gradle workaround used). Windows desktop intentionally skipped under mobile-only scope; no iOS/Linux/macOS or LAN Co-op device run. See `audit/MILESTONE_1_3_REPORT.md`.

---

## 1. Overall Evolution Progress

| Track | Status | Progress | Notes |
| :--- | :---: | :---: | :--- |
| **Core Simulation & Math** | `Unit-Tested` | █████████░ `90%` | `_rollRarity()` boundary-hardened (`R-03`), DST-safe calendar `dailyStreak` reset (`R-15`), `debugForceEpicDrop` fixed; P1 modular split pending |
| **World / Story / Codex / Quests** | `Unit-Tested` | ████████░░ `80%` | `Q0.1–Q3.1`, Daily Trial, 7 Achievements, 8 Codex entries, 4 Story cards. Independent city and wilderness maps, 14 placed objects, two-way travel, session landmark discovery and Gate/Tower return points. |
| **Classes / Skills / Shadow Army** | `Unit-Tested` | █████████░ `85%` | 4 Classes, 6 Sub-Evos, 6 Skill Nodes, Respec, 4-tier Shadow evolution |
| **Items / Forge / Economy** | `Unit-Tested` | █████████░ `90%` | Multiplicative drop odds (`R-03`) with non-finite bonus guards + positive-probability fallback; persisted `_serial` (`R-06`) |
| **Rendering / Animation / Camera** | `Source-Verified` + `Unit-Tested` | ███████░░░ `70%` | Step 5 uses the camera snapshot for all scenes, draws visible region props by ground depth, and caches AR/EN extraction labels. Android verification `Pending`. |
| **Audio & Haptics** | `Implemented` *(partial)* | ████░░░░░░ `40%` | Haptics work; `sfxEnabled`/`autoBattleEnabled` persistence `Unit-Tested`; 6 `.wav` files still unwired (`R-11`) |
| **Save / Persistence** | `Device-Verified` *(Android debug)* + `Browser-Verified` *(Chrome 159 headless)* + `Unit-Tested` | █████████░ `96%` | `SharedPreferences` (`R-01`), serialized latest-wins saves, bounded retry/backoff, error sequencing, validated atomic import, legacy migration with non-destructive marker (`R-06`); realme RMX3850 Android 16 debug APK verified controlled progress→force-stop→relaunch (byte-identical prefs), corrupt-save preservation, and induced save-failure logging; Web localStorage verified launch, progress, reload, close/reopen, corrupt preservation; save-failure/corrupt recovery UI (`R-17`) and release build pending |
| **Mobile & Platform Readiness** | `Device-Verified` *(Android debug, 1 device)* + `Build-Verified` *(Android debug workaround)* + `Source-Verified` | ████████░░ `80%` | **Android-only active target.** `android:label` branded to `Shadow Gates`, `pubspec.yaml` description updated, `run_game.bat` & `README.md` switched to Android-first. Main `INTERNET` perm present (`R-02`). `windows/` and `web/` remain intact as inactive future targets. Production release **NO-GO** (`R-08` release signing, `R-18` Kotlin incremental cache workaround). |
| **Multiplayer & Backend** | `Source-Verified` | █████░░░░░ `45%` | Non-breaking guards added to `coop_server.dart` (`R-04`); **LAN prototype only, not `Production-Ready`**; TLS/auth/authority redesign `Blocked` pending approval |
| **UI / UX & Localization (AR/EN)** | `Unit-Tested` *(widget)* + `Device-Verified` *(historical sampled)* + `Source-Verified` | █████████░ `92%` | Centralized responsive mobile HUD design system (`lib/ui/hud/*`, `design_system.dart`): safe-area layout, circular hitboxes ≥48dp, 1 primary + 7 radial actions, minimap/settings/menu/currency, status cluster, shortcuts, quest pill, world nameplate, centralized `SgHudAssets` registry, restyled joystick. Live AR RTL / EN LTR across 7 viewports (640×360…1280×720) with zero collisions/exceptions; 281/281 tests pass. On-device HUD visual/touch and performance checks `Pending` |

---

## 2. Active Priority Queue (From `audit/TECHNICAL_RISKS.md`)

Status legend: `Planned` • `Implemented` • `Source-Verified` • `Unit-Tested` • `Build-Verified` • `Device-Verified` • `Browser-Verified` • `Production-Ready` • `Blocked` • `Pending`

### P0 — Critical Blockers (Milestone 1 / 1.2 / 1.3)
- [x] **`R-01`** **`[Device-Verified]` *(Android debug)* + `[Browser-Verified]` *(Chrome 159 headless)* + `[Unit-Tested]`** `SaveStore` migrated to `shared_preferences: 2.5.6` with serialized latest-wins writes, bounded retry/backoff, `SaveStatus`/`hasPendingSave`/`lastError`, controlled completion for every save request, and hermetic test hooks. Realme RMX3850 (Android 16 debug APK hash-matched) verified: fresh state → gate progress (`level 2`, `serial 50`) → force-stop → relaunch restored exact stats with byte-identical prefs; corrupt saves preserved with auto-save blocked; induced write failure logged repeatedly without modifying prefs. Chrome 159 headless verified: launch, progress (`level 2`, `serial 42`), reload, close/reopen, localStorage hash match, corrupt localStorage preserved on fresh fallback. Remaining gaps: user-visible save-failure/recovery UI (`R-17`), release build, broader device/browser coverage, process-death mid-write.
- [~] **`R-02`** **`[Source-Verified]`** Added `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml`; presence confirmed in installed debug APK launch, but no on-device network call was exercised (Co-op LAN not run on device).
- [x] **`R-03`** **`[Unit-Tested]`** Replaced `_rollRarity()` flat subtraction with normalized multiplicative `computeAdjustedDropOdds()`; Milestone 1.2 adds non-finite/negative/excessive bonus guards, zero-probability-safe `rollRarityFromOdds()`, and deterministic seeded rarity-roll tests.
- [~] **`R-04`** **`[Source-Verified]` / production `[Blocked]`** Non-breaking validation/rate-limit/cleanup guards in `server/coop_server.dart`; **TLS (`wss://`), auth, server-authoritative state, bounded connections/rooms/body buffering, and leaderboard trust require approved protocol redesign**.

### P1 — Architecture & Platform Foundations
- [ ] **`R-05`** **`[Planned]`** Modularize `simulation.dart` (`2,481+` lines) and `game_screen.dart` (`1,134` lines)
- [x] **`R-06`** **`[Device-Verified]` *(Android debug)* + `[Browser-Verified]` *(Chrome 159 headless)* + `[Unit-Tested]`** Persist `_serial` counter + legacy v1 regex scan (all ID collections); atomic validated import prevents partial mutation/corruption; async `SharedPreferences` saves replace sync file writes. Controlled roundtrip verified restored `serial 50` (Android) and `serial 42` (Web Chrome) with progress and no duplicate/stale restoration.
- [~] **`R-07`** **`[Blocked]` *(out of active Android-only scope)*** Web (`web/`) and desktop (`windows/`) remain intact as inactive future targets per `AGENTS.md`. Historical Chrome 159 headless persistence verification preserved in `audit/MILESTONE_1_3_REPORT.md`; no further Web/desktop work planned unless scope changes.
- [~] **`R-08`** **`[Blocked]` *(production release)* + `[Source-Verified]` + `[Build-Verified]` *(debug APK only)*** `android:label` now branded to `Shadow Gates`. Upload keystore, `key.properties` signing config, adaptive `ic_launcher.xml`, and release APK/AAB verification remain pending (`Blocked`).
- [~] **`R-17`** **`[Implemented]` + `[Unit-Tested]` *(on-device re-check `Pending`)*** `lib/ui/save_recovery.dart` (`SaveStatusIndicator`, corrupt-save recovery UI) is now wired into `game_screen.dart` and covered by `test/milestone1_4_test.dart`; on-device Android verification of the new UI is `Pending`.
- [ ] **`R-09`** **`[Planned]`** Auto-Battle yields cleanly when player drags the virtual joystick

### P2 — Game Feel, Rendering, Camera & Polish
- [ ] **`R-10`** **`[Planned]`** Configurable Co-op server URL (Settings + `--dart-define`)
- [~] **`R-11`** **`[Implemented]`** `sfxEnabled` & `autoBattleEnabled` persisted (`Unit-Tested`); **real `.wav` audio playback still pending**
- [ ] **`R-12`** **`[Planned]`** Entity-to-entity separation, projectile-vs-pillar collisions, safe spawn checks
- [~] **`R-13`** `Unit-Tested` (partial). Paused frame gating, canvas isolation and static extraction label caching are implemented. Android profiling and review of dynamic text allocation are `Pending`.
- [ ] **`R-14`** **`[Planned]`** Route remaining direct UI calls through `GameCommand` + complete `GameCommand.toJson()` (`subEvolution`, `isHpPotion`)
- [~] **`R-15`** **`[Unit-Tested]`** Fixed `debugForceEpicDrop()` (`itemsCrafted++`), DST-safe calendar `dailyStreak` reset, `FloatingText` RTL; **`Mini-Radar` `SafeArea`/RTL pending**
- [~] **`R-18`** **`[Build-Verified]` *(workaround)* + `[Source-Verified]` *(failure observed)*** Default `flutter build apk --debug` failed on Kotlin 2.4.0 incremental cache in this environment; debug APK built via `gradlew.bat :app:assembleDebug -Pkotlin.incremental=false` (hash-matched install). No repo config changed; investigate/pin toolchain or approve documented flag for CI/release.

### P3 — Repo Hygiene
- [x] **`R-16`** **`[Source-Verified]`** Added `shadow_gates_save.json`, `shadow_gates_save.json.migrated`, and `server/leaderboard.json` to `.gitignore`; pre-Milestone 1 checkpoint committed; persistence tests isolated from developer root save files.

---

## 3. Open Design Decisions (Pending Approval)
1. **Rendering Engine:** **Decision locked — stay on enhanced `CustomPainter` + sprite/shader layers.** Flame migration is **NOT approved**. Future rendering/animation improvements must not require Flame.
2. **Art Style:** Keep procedural vector rigs, hybrid (vector + painted portraits/icons), OR full **2D sprite sheets / tilesets**?
3. **Multiplayer Redesign (`R-04`):** Approve breaking protocol migration to TLS (`wss://`) + session auth + server-authoritative combat/loot, or keep LAN-only prototype?

---

## 4. Document Cross-Links
- **Milestone Reports:** [HUD_DESIGN_SYSTEM_REPORT.md](../audit/HUD_DESIGN_SYSTEM_REPORT.md) • [MILESTONE_1_3_REPORT.md](../audit/MILESTONE_1_3_REPORT.md) • [ANDROID_DEVICE_VERIFICATION_2026-12-25.md](../audit/ANDROID_DEVICE_VERIFICATION_2026-12-25.md) • [MILESTONE_1_P0_REPORT.md](../audit/MILESTONE_1_P0_REPORT.md) • [MILESTONE_1_2_REPORT.md](../audit/MILESTONE_1_2_REPORT.md) • [MILESTONE_1_1_VERIFICATION_REPORT.md](../audit/MILESTONE_1_1_VERIFICATION_REPORT.md) • [MILESTONE_2_4_REPORT.md](../audit/MILESTONE_2_4_REPORT.md) • [MILESTONE_2_4_HARDENING_REPORT.md](../audit/MILESTONE_2_4_HARDENING_REPORT.md) • [MILESTONE_2_4_POST_HARDENING_AUDIT.md](../audit/MILESTONE_2_4_POST_HARDENING_AUDIT.md) • [MILESTONE_2_4_FINAL_REVIEW.md](../audit/MILESTONE_2_4_FINAL_REVIEW.md) • [MILESTONE_2_4_ZOOM_ANCHOR_SAFETY_REPORT.md](../audit/MILESTONE_2_4_ZOOM_ANCHOR_SAFETY_REPORT.md) • [MILESTONE_2_4_FINAL_COORDINATE_AUDIT.md](../audit/MILESTONE_2_4_FINAL_COORDINATE_AUDIT.md) • [MILESTONE_2_4_CLOSURE_REVIEW.md](../audit/MILESTONE_2_4_CLOSURE_REVIEW.md)
- **Game Design (Codebase-Exact):** [00_INDEX.md](00_INDEX.md) • [01](01_WORLD_STORY_AND_CODEX.md) • [02](02_CLASSES_STATS_AND_SKILLS.md) • [03](03_GATES_TOWER_AND_BESTIARY.md) • [04](04_ITEMS_LOOT_FORGE_AND_ECONOMY.md) • [05](05_QUESTS_ACHIEVEMENTS_AND_UI.md) • [06](06_DATA_SCHEMA_AND_MULTIPLAYER.md)
- **Technical Audit Reports:** [PROJECT_AUDIT.md](../audit/PROJECT_AUDIT.md) • [CURRENT_ARCHITECTURE.md](../audit/CURRENT_ARCHITECTURE.md) • [EXISTING_ASSETS_CATALOG.md](../audit/EXISTING_ASSETS_CATALOG.md) • [RENDERING_AND_ANIMATION_AUDIT.md](../audit/RENDERING_AND_ANIMATION_AUDIT.md) • [DUNGEON_AND_CAMERA_AUDIT.md](../audit/DUNGEON_AND_CAMERA_AUDIT.md) • [GAMEPLAY_SYSTEMS_AUDIT.md](../audit/GAMEPLAY_SYSTEMS_AUDIT.md) • [TECHNICAL_RISKS.md](../audit/TECHNICAL_RISKS.md)

---

## 5. Change Log (Newest First)

| Date | Summary | Touched Docs |
| :--- | :--- | :--- |
| `2026-12-27` | **GitHub APK updater.** Configurable startup index, AR/EN prompt, verified download and Android installer handoff. 298/298 tests passed. Version code 2 and the previous local APK share a signer. | [Updater report](../audit/APK_UPDATER.md), [delivery plan](GITHUB_CONTENT_DELIVERY_PLAN.md), COMPASS, GDD 00, 05 and 06 |
| `2026-12-26` | **World Editor prototype.** Edit both maps offline, export versioned JSON and preview or restore from Android debug Settings. Browser export verified, 288/288 tests, analyzers clean, debug APK built. | [Editor report](../audit/WORLD_EDITOR_PROTOTYPE.md), COMPASS, map contract, GDD 00, 01, 05, 06 |
| `2026-12-26` | **M2.6 map prototype.** Active-map movement and rendering, local door commands, contextual icons and expandable minimap. Both analyzers clean, 282/282 tests passed, Android debug APK `Build-Verified` via R-18. | [Report](../audit/MILESTONE_2_6_MAP_PROTOTYPE.md), map contract, COMPASS, GDD 00, 01, 05, 06 |
| `2026-12-26` | **HUD Mobile Design System — full implementation.** Centralized safe-area responsive geometry, circular hitboxes ≥48dp, status cluster/shortcuts, minimap/settings/menu/currency, quest pill, world nameplate, radial action cluster with real sim bindings, quick menu, centralized `SgHudAssets` registry, redesigned `SgJoystick`, full AR/EN. `flutter analyze` 0 issues; **281/281** `Unit-Tested` (56 new HUD tests across 7 viewports × 2 locales); Android debug APK `Build-Verified` via R-18 (SHA-256 `3368F15A…B118BF9`). Device checks and performance profiling `Pending`. | [HUD report](../audit/HUD_DESIGN_SYSTEM_REPORT.md), `COMPASS.md`, GDD 00, 05, `audit/TECHNICAL_RISKS.md` |
| `2026-12-26` | Documented independent city and wilderness maps, two-way door travel, minimap data and prototype acceptance. | [Map and travel contract](WORLD_MAP_CONTRACT.md), COMPASS, GDD 00 and 01 |
| `2026-12-26` | **M2.5 Step 7 — final verification.** Both analyzers clean, 225/225 tests passed, Android debug APK `Build-Verified` via R-18. Device checks and profiling `Pending`. | [Final report](../audit/MILESTONE_2_5_REPORT.md), COMPASS, GDD 00, 01, 06 and technical risks |
| `2026-12-26` | **M2.5 Step 6 — overworld touch and region HUD.** Joystick input clears on modal and pause transitions. AR/EN names follow region changes. Flutter analysis clean, 32/32 targeted tests. APK deferred to Step 7. | [Step 6 report](../audit/MILESTONE_2_5_STEP_6_REPORT.md), `COMPASS.md`, GDD 00, 01, 05 and 06 |
| `2026-12-26` | **M2.5 Step 5 — overworld rendering.** Camera projection, visible props, ground sorting and AR/EN label cache. Analyzer clean, 28/28 targeted tests. APK deferred to Step 7. | [Step 5 report](../audit/MILESTONE_2_5_STEP_5_REPORT.md), `COMPASS.md`, GDD 00, 01, 05, 06 and `TECHNICAL_RISKS.md` |
| `2026-12-26` | Limited work and checks to essentials. Deferred the M2.5 Android debug APK to Step 7. | `COMPASS.md` |
| `2026-12-26` | **M2.5 Step 4 — controller camera and pause behavior.** Camera follow, layout updates and scene bounds are active in the controller. The canvas retains its picture through paused HUD updates. 7 new tests, 216/216 total. Both analyzers clean. Debug APK `Build-Verified` via R-18. Device checks `Pending`. | [Step 4 report](../audit/MILESTONE_2_5_STEP_4_REPORT.md), `COMPASS.md`, GDD 00, 05, 06 and `TECHNICAL_RISKS.md` |
| `2026-12-26` | **M2.5 Step 3 — overworld simulation.** Movement follows city and wilderness bounds. Instance retries and Tower floors preserve the original return point. Movement preserves v1 save bytes. 13 new cases, 209/209 total. Both analyzers clean. Debug APK `Build-Verified` via R-18. Device checks `Pending`. | [Step 3 report](../audit/MILESTONE_2_5_STEP_3_REPORT.md), `COMPASS.md`, GDD 00, 01, 03, 05, 06 |
| `2026-12-26` | **M2.5 Step 2 — world content and region management.** Reconciled the existing implementation with the plan, corrected transition state and conflicting test expectations, and verified ordered immutable snapshots. 47 Step 2 cases, 196/196 total. Both analyzers clean. Debug APK `Build-Verified` via R-18. Device checks `Pending`. | [Step 2 report](../audit/MILESTONE_2_5_STEP_2_REPORT.md), `COMPASS.md`, `00_INDEX.md`, `01_WORLD_STORY_AND_CODEX.md`, `06_DATA_SCHEMA_AND_MULTIPLAYER.md` |
| `2026-12-25` | **M2.5 Step 1 — Camera2D Mutators & Region Localization:** Added `setViewport`, `setBounds`, `setProjectionScale`, `snapTo` to `lib/core/camera/camera2d.dart` (non-finite guards, position/zoom preserved, partial bounds updates). Added `region_city_main` + `region_wilderness_north` (AR/EN) to `lib/core/i18n/app_locale.dart`. 149/149 tests pass, `flutter analyze` 0 issues, `dart analyze server/coop_server.dart` 0 issues. Steps 2–7 not started. | `lib/core/camera/camera2d.dart`, `lib/core/i18n/app_locale.dart`, `test/milestone2_5_test.dart`, `gdd/COMPASS.md`, `audit/MILESTONE_2_5_STEP_1_REPORT.md` |
| `2026-12-25` | **M2.4 Formal Closure:** M2.4 Camera2D standalone pure-Dart foundation formally closed as COMPLETE. Evidence: `Implemented` + `Source-Verified` + `Unit-Tested` (125/125 total tests; 23 dedicated M2.4 tests in `milestone2_4_test.dart`) + `Build-Verified` (Android debug APK). Device visual verification `Pending`, deferred to M2.5. R-13 camera foundation complete; pause repaint gating + `TextPainter` caching remain Planned for M2.5. | `gdd/COMPASS.md`, `audit/MILESTONE_2_4_CLOSURE_REVIEW.md` |
| `2026-12-25` | **M2.4 Final Coordinate Audit:** Verified projection/viewport math; test-count correction (milestone2_4_test.dart has 20 tests, total 123, not 30); minor risk: non-finite zoom anchor not guarded **at that time**; later resolved (guard + 3 tests) and M2.4 formally closed as COMPLETE. | `gdd/COMPASS.md`, `audit/MILESTONE_2_4_FINAL_COORDINATE_AUDIT.md` |
| `2026-12-25` | **World Roadmap Reconciliation:** Revised Phase 2 sequence: M2.3 World Foundation, M2.4 Camera System, M2.5 World Rendering & Region Loading, M2.6 Open World Gameplay & Dynamic Gates, M2.7 Dungeon & Tower Integration, M2.8 World Persistence & Save Compatibility. Single-player open-world RPG; one main city + surrounding territories. World architecture audit referenced as accepted investigation (not implementation). | `gdd/COMPASS.md`, `audit/WORLD_ARCHITECTURE_AUDIT.md` |
| `2026-12-25` | **Milestone 2.2 — Mobile Touch Controls:** Implemented reusable SgJoystick + normalizeJoystick, integrated into game_screen.dart via existing move command path. 91/91 tests pass, analyzer 0. User-verified on RMX3850 Android 16 (directional, diagonal, release/neutral). | `lib/ui/sg_joystick.dart`, `lib/ui/game_screen.dart`, `test/milestone2_2_test.dart`, `audit/MILESTONE_2_2_*.md`, `gdd/COMPASS.md` |
| `2026-12-25` | **Android-Only Project Alignment:** Updated `pubspec.yaml` description, `android/app/src/main/AndroidManifest.xml` (`android:label="Shadow Gates"`), `README.md`, `run_game.bat` (Android-only launcher), `lib/core/i18n/app_locale.dart` (removed Chrome/Windows/F9 wording), `lib/ui/game_screen.dart` comment, and `test/layout_audit_test.dart` viewport labels (`android_tablet_1280x720`, `android_phone_844x390`). Kept `windows/` and `web/` intact as inactive future targets per `AGENTS.md`. Reconciled `R-17` status (`lib/ui/save_recovery.dart` already present). | `pubspec.yaml`, `AndroidManifest.xml`, `README.md`, `run_game.bat`, `app_locale.dart`, `game_screen.dart`, `layout_audit_test.dart`, `gdd/COMPASS.md`, `audit/TECHNICAL_RISKS.md` |
| `2026-12-25` | **Milestone 1.3 — Platform Verification & Release Baseline:** Regression baseline `flutter analyze` 0 issues, `dart analyze server/coop_server.dart` 0 issues, `flutter test` 69/69 passed. Android debug APK built via Gradle `-Pkotlin.incremental=false` workaround (`R-18`, default `flutter build apk --debug` failed on Kotlin 2.4.0 incremental cache; no code/Gradle config changed), installed/hash-matched on realme RMX3850 Android 16; `Device-Verified` existing-save load, fresh progress→force-stop→relaunch exact restoration, corrupt-save preservation (two variants), and induced save-failure logging (no UI visibility, `R-17`); original Lv.47 save restored/verified. Web release build `flutter build web --release` (`Build-Verified`) + Chrome 159 headless `Browser-Verified` launch, progress/localStorage persistence, reload, close/reopen, corrupt-save preservation, and restore. Windows skipped (not approved under mobile-only directive). Build/config review found debug signing release config (`R-08`), default `web/index.html` metadata, lowercase `android:label`, default `pubspec` description. **Verification baseline GO; production release NO-GO.** | `audit/MILESTONE_1_3_REPORT.md`, `audit/TECHNICAL_RISKS.md`, `gdd/COMPASS.md` |
| `2026-12-25` | **Android Device Verification (debug, realme RMX3850 / Android 16):** Installed debug APK hash matched local `build/app/outputs/apk/debug/app-debug.apk`; saved progress (Lv.47 monarch/nightblade, hub resources, tower 103) loaded after `am force-stop` cold restart; Arabic RTL title/hub/Settings rendered without overflow or logcat errors; read-only navigation left prefs untouched; save shows `dailyDateKey: 2026-12-25` after CET midnight. No source/code changes; controlled write→relaunch roundtrip, release signing, full screen sweep, and Web/desktop remain pending. | `audit/ANDROID_DEVICE_VERIFICATION_2026-12-25.md`, `audit/TECHNICAL_RISKS.md`, `gdd/COMPASS.md` |
| `2026-12-24` | **Milestone 1.2 — Save Integrity, Recovery & Regression Hardening:** Serialized latest-wins `SaveStore` writes with bounded retry/backoff, dirty/pending tracking, sequence-safe error state, exception containment, and confirmed-save version tracking in `GameController`; full validation-first atomic `importSaveJson` with `lastImportError`, default application for missing optional sections, and corrupt-save auto-save blocking; validated non-destructive legacy desktop migration with `.migrated` marker and explicit failure statuses; DST-safe UTC-normalized calendar-date daily reset; non-finite/excessive loot bonus guards and positive-probability rarity fallback (`rollRarityFromOdds`); 27 new regression tests (`test/milestone1_2_test.dart`), deterministic seeded rarity test, hermetic save test hooks. `dart analyze`: **0**, `flutter analyze`: **0**, `flutter test`: **69/69 passed** (unit/widget/mock tests only; no device verification). | `audit/MILESTONE_1_2_REPORT.md`, `audit/MILESTONE_1_P0_REPORT.md`, `audit/TECHNICAL_RISKS.md`, `gdd/COMPASS.md`, `gdd/00_INDEX.md`, `gdd/04_*.md`, `gdd/05_*.md`, `gdd/06_*.md` |
| `2026-12-24` | **Milestone 1 — P0 Stability & Data Integrity:** Fixed `R-01` (`SharedPreferences` + legacy migration), `R-02` (Android `INTERNET`), `R-03` (multiplicative drop odds), `R-04` (non-breaking server guards), `R-06` (`serial` + async save), `R-16` (`.gitignore` + checkpoint), plus `debugForceEpicDrop`, `dailyStreak`, `FloatingText` RTL, `sfxEnabled`/`autoBattleEnabled` persistence, `web/manifest.json`. `dart analyze`: **0**, `flutter analyze`: **0**, `flutter test`: **42/42 passed** *(historical snapshot; later superseded by 69/69 after Milestone 1.2)*. | `audit/MILESTONE_1_P0_REPORT.md`, `audit/TECHNICAL_RISKS.md`, `gdd/COMPASS.md`, `gdd/04_*.md`, `gdd/06_*.md` |
| `2026-12-24` | Organized all 7 technical audit reports into `audit/`; created living `gdd/COMPASS.md` tracker; baseline locked with zero gameplay changes. | `audit/*`, `gdd/COMPASS.md`, `gdd/00_INDEX.md` |
| `2026-12-24` | Completed full read-only codebase audit identifying `R-01`..`R-16` risks and doc-vs-code drift. | `audit/*` |
| `2026-12-24` | Generated codebase-exact GDD suite in `gdd/`. | `gdd/00..06*.md` |
| `2026-12-24` | Stage 2 Track 1 & 2: Hub Gate portal, ARISE soul beacons, weapon glow/hilt, 7 named Bosses, 6 `.wav` SFX assets, 5 Android launcher icons, persistent server leaderboard, `Dockerfile`. | `PARTNER_REVIEW_GUIDE.md` |
