# COMPASS.md — Shadow Gates (بوابات الظل) Living Progress Tracker

> **Purpose:** Single live dashboard tracking where the project stands, what is done, what is broken/risky, and what comes next.  
> **Rule:** Update this file + affected `gdd/` & `audit/` docs **after every code modification**.  
> **Last Updated:** `2026-12-24`  
> **Current Stage:** `Stage 2 — Post-MVP Alpha`  
> **Baseline Verification:** `flutter analyze`: **0 issues** • `flutter test`: **35/35 passing** • `dart analyze server/coop_server.dart`: **0 issues**

---

## 1. Overall Evolution Progress

| Track | Status | Progress | Notes |
| :--- | :---: | :---: | :--- |
| **Core Simulation & Math** | Active | ████████░░ `80%` | Pure Dart works; needs modular split & `_rollRarity()` fix (`R-03`) |
| **World / Story / Codex / Quests** | Strong | ████████░░ `80%` | `Q0.1–Q3.1`, Daily Trial, 7 Achievements, 8 Codex entries, 4 Story cards |
| **Classes / Skills / Shadow Army** | Strong | █████████░ `85%` | 4 Classes, 6 Sub-Evos, 6 Skill Nodes, Respec, 4-tier Shadow evolution |
| **Items / Forge / Economy** | Strong | ████████░░ `80%` | 6 slots, Sets, CP diff, Equip Best, Craft/Refine/Salvage/Potions |
| **Rendering / Animation / Camera** | MVP | ████░░░░░░ `40%` | Vector `CustomPainter` + oblique 2.5D; **no sprites, no shaders, partial camera** |
| **Audio & Haptics** | Partial | ███░░░░░░░ `30%` | Haptics work; 6 `.wav` files generated & bundled **but not played yet** (`R-11`) |
| **Save / Persistence** | **At Risk** | ████░░░░░░ `40%` | Works on Windows CWD; **silently fails on Android/iOS** (`R-01`) & Web memory-only (`R-07`) |
| **Mobile & Platform Readiness** | Partial | █████░░░░░ `50%` | Landscape APK ran on `RMX3850`; **missing main `INTERNET` perm** (`R-02`), debug signing (`R-08`) |
| **Multiplayer & Backend** | Prototype | ███░░░░░░░ `30%` | Local WS relay + Rooms + `/leaderboard` file; **no auth/authority** (`R-04`) |
| **UI / UX & Localization (AR/EN)** | Strong | ████████░░ `80%` | Full AR RTL default + EN toggle, zero overflows @ `1280×720` & `844×390` |

---

## 2. Active Priority Queue (From `audit/TECHNICAL_RISKS.md`)

### P0 — Critical Blockers (Fix First)
- [ ] **`R-01`** Fix `save_store_io.dart` relative path → use `path_provider` app documents dir + async safe writes
- [ ] **`R-02`** Add `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml`
- [ ] **`R-03`** Fix `_rollRarity()` drop-bonus math bug (flat subtraction causes Mythic inflation at high `PER`/`Fortune Eye`)
- [ ] **`R-04`** Plan & harden `server/coop_server.dart` (authority, auth, validation, empty room cleanup)

### P1 — Architecture & Platform Foundations
- [ ] **`R-05`** Modularize `simulation.dart` (2,481 lines) and `game_screen.dart` (1,134 lines)
- [ ] **`R-06`** Persist `_serial` counter (prevent duplicate item/shadow IDs across restarts) + async debounced saves
- [ ] **`R-07`** Add Web persistent save (`localStorage`) + WebSocket support + fix `web/manifest.json` (`landscape`, branding)
- [ ] **`R-08`** Configure Android release keystore & adaptive launcher icon
- [ ] **`R-09`** Auto-Battle yields cleanly when player drags the virtual joystick

### P2 — Game Feel, Rendering, Camera & Polish
- [ ] **`R-10`** Configurable Co-op server URL (Settings + `--dart-define`)
- [ ] **`R-11`** Wire real `.wav` audio playback for `assets/sfx/*.wav` + persist `SfxService.enabled` & `autoBattleEnabled`
- [ ] **`R-12`** Entity-to-entity separation, projectile-vs-pillar collisions, safe spawn checks
- [ ] **`R-13`** Pause repaint gating, `TextPainter` caching, `Camera2D` with lerp/zoom/look-ahead/`screenToWorld`
- [ ] **`R-14`** Route remaining direct UI calls through `GameCommand` + complete `GameCommand.toJson()` (`subEvolution`, `isHpPotion`)
- [ ] **`R-15`** Fix `debugForceEpicDrop()` (`itemsCrafted++`), `dailyStreak` day-delta reset, `FloatingText` RTL, `Mini-Radar` `SafeArea`/RTL

### P3 — Repo Hygiene
- [ ] **`R-16`** Add `shadow_gates_save.json` and `server/leaderboard.json` to `.gitignore`

---

## 3. Open Design Decisions (Pending Approval)
1. **Rendering Engine:** Stay on enhanced **`CustomPainter` + sprite/shader layers**, OR migrate world canvas to **Flame**?
2. **Art Style:** Keep procedural vector rigs, hybrid (vector + painted portraits/icons), OR full **2D sprite sheets / tilesets**?
3. **Next Multiplayer Milestone:** LAN Co-op + in-app Leaderboard UI vs. cloud-hosted authoritative backend?

---

## 4. Document Cross-Links
- **Game Design (Codebase-Exact):** [00_INDEX.md](00_INDEX.md) • [01](01_WORLD_STORY_AND_CODEX.md) • [02](02_CLASSES_STATS_AND_SKILLS.md) • [03](03_GATES_TOWER_AND_BESTIARY.md) • [04](04_ITEMS_LOOT_FORGE_AND_ECONOMY.md) • [05](05_QUESTS_ACHIEVEMENTS_AND_UI.md) • [06](06_DATA_SCHEMA_AND_MULTIPLAYER.md)
- **Technical Audit Reports:** [PROJECT_AUDIT.md](../audit/PROJECT_AUDIT.md) • [CURRENT_ARCHITECTURE.md](../audit/CURRENT_ARCHITECTURE.md) • [EXISTING_ASSETS_CATALOG.md](../audit/EXISTING_ASSETS_CATALOG.md) • [RENDERING_AND_ANIMATION_AUDIT.md](../audit/RENDERING_AND_ANIMATION_AUDIT.md) • [DUNGEON_AND_CAMERA_AUDIT.md](../audit/DUNGEON_AND_CAMERA_AUDIT.md) • [GAMEPLAY_SYSTEMS_AUDIT.md](../audit/GAMEPLAY_SYSTEMS_AUDIT.md) • [TECHNICAL_RISKS.md](../audit/TECHNICAL_RISKS.md)

---

## 5. Change Log (Newest First)

| Date | Summary | Touched Docs |
| :--- | :--- | :--- |
| `2026-12-24` | Organized all 7 technical audit reports into `audit/`; created living `gdd/COMPASS.md` tracker; baseline locked with zero gameplay changes. | `audit/*`, `gdd/COMPASS.md`, `gdd/00_INDEX.md` |
| `2026-12-24` | Completed full read-only codebase audit identifying `R-01`..`R-16` risks and doc-vs-code drift. | `audit/*` |
| `2026-12-24` | Generated codebase-exact GDD suite in `gdd/`. | `gdd/00..06*.md` |
| `2026-12-24` | Stage 2 Track 1 & 2: Hub Gate portal, ARISE soul beacons, weapon glow/hilt, 7 named Bosses, 6 `.wav` SFX assets, 5 Android launcher icons, persistent server leaderboard, `Dockerfile`. | `PARTNER_REVIEW_GUIDE.md` |
