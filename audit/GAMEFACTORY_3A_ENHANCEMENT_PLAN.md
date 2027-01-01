# GameFactory-3A (`OpenDCAI/GameFactory-3A`) — Codebase Review & Enhancement Plan for Shadow Gates

> **Date:** 2027-01-01  
> **Scope:** Full read-only review of the **Shadow Gates (بوابات الظل)** codebase + live GitHub inspection of [`OpenDCAI/GameFactory-3A`](https://github.com/OpenDCAI/GameFactory-3A).  
> **Active Target:** Android landscape (`sensorLandscape`, Flutter `CustomPainter` + sprite/shader layers; Arabic RTL default + live English LTR toggle).  
> **No source code was modified.** All recommendations respect `AGENTS.md` and `gdd/COMPASS.md`.

---

## 1. Executive Summary

**GameFactory-3A (3AGameFactory)** is an Apache-2.0 open-source **AI game-generation skill and asset pipeline framework** (`2,130` stars, `247` forks, actively updated through `2026-12-29`). It does **not** replace Flutter or your custom Game Builder — it is a **companion production methodology and offline asset/QA pipeline** targeting coding agents (Codex, Claude Code, Gemini CLI, Antigravity) across UE5, Blender, Unity, Godot 4, and Three.js.

### Bottom-Line Fit Verdict

| Decision | Area | Why |
| :--- | :--- | :--- |
| **ADOPT (High ROI)** | **Executable VFX Effect Trees (`3AGameFactory-VFX`)** | Compact JSON effect trees compiled by a deterministic Flutter `CustomPainter` executor fit Shadow Gates' data-driven `EngineSync` + Builder + offline Android bundle architecture perfectly. |
| **ADOPT (High ROI)** | **`game-feel` Contract & Camera Rig Separation** | Confirmed-event cues, `1 - exp(-response * dt)` damping, explicit reduced-motion/shake toggles, and immediate offset cleanup on pause directly address `R-09`, `R-12`, and `R-13`. |
| **ADOPT (High ROI)** | **Structured `agent_skills/` + QA Checklists** | Codifying Shadow Gates' existing rules, schemas, and asset QA checks into modular task-scoped skill files cuts token cost and prevents cross-model drift. |
| **ADOPT (Medium-High ROI)** | **Asset QA + Offline Matting / Audio Pipeline** | Automated alpha extraction (`RMBG`), framing/orientation validation, and license-checked `.wav` sourcing upgrade the Builder's asset workflow and `R-11` audio cues. |
| **ADAPT (Medium ROI)** | **Offline 3D/Motion → 2.5D Sprite-Sheet Baker** | Use `GameFactory-3A`'s 3D/motion/Blender pipelines **offline** to render crisp 4-directional sprite sheets (matching your existing four-way master-sheet support) with **zero 3D runtime cost** on Android. |
| **ADAPT (Medium ROI)** | **GameBench-Style 3-Stage Rubric** | Borrow the Whitebox → Asset → Integration rubric and automated playtest trace approach to structure **P6 Android Acceptance** and Builder ↔ Android parity checks. |
| **OPTIONAL (Later)** | **CG Video Micro-Clips (`gen_cg_video`)** | Useful for store/GitHub trailers, title loops, or short boss-intro clips — keep out of the core APK unless compressed & cached optionally. |
| **SKIP (Do Not Adopt)** | **Engine Migration (UE5 / Unity / Godot / Three.js)** | Shadow Gates explicitly locks `CustomPainter` + sprite/shader layers. Migrating engines would discard ~41K lines of working, tested code and Builder infrastructure. |
| **SKIP (Unapproved Spend)** | **Paid Cloud APIs (Tripo, Meshy, Seedream, Seedance, ElevenLabs)** | Keep strictly opt-in; never wire automated paid calls without explicit user budget & key approval. |

---

## 2. Shadow Gates Codebase Snapshot (Verified)

Current repository state (`pubspec.yaml` version **`1.0.17+18`**, dependencies: `flutter`, `cupertino_icons ^1.0.8`, `shared_preferences ^2.5.6`, `crypto ^3.0.7`):

### Codebase Scale

| Layer | Files | Lines | Key Responsibilities |
| :--- | ---: | ---: | :--- |
| **`lib/core/`** *(pure Dart)* | 37 | 14,836 | Models (`enums`, `stats`, `item`, `shadow_unit`, `entity`, `economy`, `quest`, `achievement`, `codex`, `commands`, `world`, `world_map`, `world_map_patch`, `world_object`, `solid_zone`, `engine_config`, `game_catalog`, `asset_manifest`, `capability_registry`, `content_bundle`, `content_merge`, `template_registry`, `encounter_contract`, `map_link_contract`, `event_receipt_log`), `app_locale.dart` (60 KB AR/EN), and systems (`simulation.dart` = **5,274 lines**, `camp_combat.dart`, `dungeon_generator.dart`, `dungeon_route.dart`, `region_manager.dart`, `roaming_gates.dart`). |
| **`lib/engine/`** *(Flutter/IO)* | 22 | 5,656 | 2.5D rendering (`iso_projection.dart`, `procedural_rig.dart` 30 KB, `dungeon_painter.dart` 34 KB, `overworld_renderer.dart` 22 KB, `world_art_assets.dart`), sync (`world_map_sync`, `asset_sync`, `catalog_sync`, `locale_sync`, `engine_sync`, `dev_bundle_sync`, `content_bundle_manager`, `content_snapshot_store`), persistence (`save_store*.dart`), `apk_update_service.dart`, `sfx_service.dart` (`SoundPool`), `game_controller.dart`, `ws_transport*.dart`. |
| **`lib/ui/`** *(AR/EN HUD & Panels)* | 28 | 11,061 | Responsive mobile HUD design system (`lib/ui/hud/*`, 13 files), `sg_joystick.dart`, `game_screen.dart` (42 KB), `character_panel.dart` (52 KB), `save_recovery.dart` (35 KB), `forge_panel.dart`, `settings_panel.dart`, `quest_panel.dart`, `gate_select_screen.dart`, `shop_panel.dart`, `story_dialog.dart`, `title_screen.dart`, `debug_overlay.dart`. |
| **`tool/world_editor/`** *(Builder)* | 8 | 9,378 | Web-hosted Game Builder (`studio.js` 151 KB, `engine_studio.js` 135 KB, `index.html` 54 KB, `editor.js` 52 KB, `builder.js` 52 KB, `editor.css` 19 KB, `play_and_merge.js` 15 KB, `hud_studio.js` 8.7 KB). |
| **`server/`** *(LAN prototype)* | 1 | 251 | `coop_server.dart` (WebSocket Co-op + HTTP leaderboard; production `Blocked`). |
| **`test/`** | 37 test files | — | 532 Flutter tests reported in `task.md`, plus Node Builder tests (`test/studio_publish_test.cjs`) and validator parity checks (`test/delivery_validation_check.dart`). |
| **`tool/`** *(CLI pipelines)* | 11 scripts | — | `generate_capabilities.dart`, `sync_delivery_validator.dart`, `validate_content.dart`, `package_dev_bundle.dart`, `stage_dev_promotion.dart`, `publish_github.py`, `build_campaign_apk.py`, `prepare_apk_update.py`, `generate_sfx.py`, `generate_icon.py`. |
| **`assets/`** *(bundled)* | 8 files | ~2.2 MB | `city_main_bg.png` (1.8 MB), `dungeon_gate.png` (302 KB), and 6 `.wav` SFX (`arise`, `crit`, `dash`, `domain`, `level_up`, `slash`). |

### Key Strengths Already Built (Don't Reinvent!)
1. **Engine-First Data Sync:** `world.json`, `manifest.json`, `catalog.json`, `strings.json`, `engine.json` with shared Android parsers, `validate_content.dart`, `CapabilityRegistry` (`generate_capabilities.dart --check`), and atomic Git Data API publishing in `studio.js`.
2. **Offline-Safe Bundle Architecture:** `ContentBundle` + `ContentSnapshotStore` + `DevBundleSync` (including WAV staging and rollback via higher revision).
3. **3-Axis Props & 4-Way Actors:** Local X/Y/Z prop orientation and 4-way master sprite-sheet frames already exist in Builder + runtime.
4. **Rich Solo RPG Core:** P0–P5 campaign (`Bell Camp`, `Ridge Hollow`, `Roaming Gates`, `Shadow Forest`, `The Buried Road`, `Abyss Tower & The Architect`), Shadow Army rework (`S-1..S-4`), 7 Gate ranks (`E..RED`), Forge `+30` enhance with pity, Bestiary, Hunter Mastery, Arabic RTL / English LTR responsive HUD.

### Real Bottlenecks & Open Risks Relevant to GameFactory-3A
- **`R-05` (P1):** `lib/core/systems/simulation.dart` has grown to **5,274 lines** (double the earlier 2,481-line audit figure) and `game_screen.dart` is 42 KB — hard to extend cleanly with new VFX/feel systems.
- **Visual & Art Depth:** Most monsters, shadows, skills, and VFX still rely on procedural `CustomPainter` shapes + a small set of synced images (`city_main_bg`, `dungeon_gate`, `hunter`, `north_gate`).
- **Static VFX Slots:** `vfx.*` slots exist in `manifest.json` / Builder, but there is **no composable, data-driven VFX particle/ribbon/screen-response tree executor** yet.
- **`R-11` (P2):** Only 6 tiny procedural `.wav` cues (6–26 KB each); no ambience, footsteps, UI clicks, hit impacts, or boss BGM layers.
- **`R-13` (P2):** Rendering performance and dynamic damage label allocations are still unprofiled on Android hardware.
- **`R-14` (P2):** Not all UI mutations flow strictly through `GameCommand`, and `EventReceiptLog` persistence is still maturing.
- **Device Acceptance Gap:** `P6` Android campaign acceptance, `M2.4` A → B → A rollback, and real-device frame-time/audio checks remain `Pending`.
- **Release Blocker (`R-08`):** Debug signing only; production keystore and adaptive icon still `Blocked`.

---

## 3. What `OpenDCAI/GameFactory-3A` Actually Is

Verified directly from `OpenDCAI/GameFactory-3A` (`main`, Apache-2.0, `pushed_at: 2026-12-29`):

### Repository Architecture
```text
GameFactory-3A/
├── agent_skills/
│   ├── setting_overview.md         # Master routing guide for coding agents
│   ├── game_design/                # a1_story, a2_systems_balance, a3_3c_levels, a4_interaction, a5_decomp, a6_tracking
│   ├── game-feel/                  # Playable cameras, confirmed-event cues, reduced-motion, cleanup-on-pause
│   ├── asset_qa/                   # Per-modality generation + QA: image, 3d_object, 3d_scene, motion, audio, cg_video, vfx
│   ├── code_gen/                   # mechanic/ and ui/ integration contracts
│   ├── engine_context/             # ue5, blender, unity3d, godot, three_js, browser_serving, playtest
│   └── develop_harness/            # CPU-only smoke harness contracts (model → operator → pipeline)
├── engine_adapters/                # ue5, blender, unity3d, godot, three_js, browser_serving
├── models/                         # Local + cloud model wrappers
├── operators/                      # Composed task operators (e.g., gen_vfx, gen_tpose_image)
├── pipeline/
│   ├── assets_gen/                 # gen_tpose_image, gen_3d_object, gen_3d_scene, gen_motion, gen_audio, gen_cg_video, gen_vfx
│   └── code_gen/                   # gen_mechanic, gen_ui
├── docs/papers/
│   ├── GameFactory3A-VFX.md        # arXiv:2612.03822 — Executable Effect Trees across UE5/Unity/Godot
│   ├── GameFactory3A-Motion.md     # arXiv:2611.30013 — Agentic rigging & complex 3D motion
│   └── GameFactory3A-GameBench.md  # arXiv:2612.01413 — 3-stage LLM game-dev benchmark
└── test/                           # Contract, integration, smoke checks + vfx_tree_examples/
```

### Three Research Pillars Most Relevant to Shadow Gates
1. **`3AGameFactory-VFX` (`arXiv:2612.03822`):** Represents VFX as a **compact, closed-vocabulary JSON Effect Tree** (`id`, `role`, `kind`, `space`, `phase.envelope`, `spawn`, `motion`, `appearance`) compiled deterministically by an engine executor. **One JSON tree → multiple engines** (UE5, Unity, Godot — and easily a **Flutter `CustomPainter` executor**). In their benchmarks, agents writing effect trees matched/beat raw engine code in **~¼ the time** with **100% delivery**.
2. **`3AGameFactory-Motion` (`arXiv:2611.30013`):** Agentic rigging and complex motion generation for diverse 3D assets (including non-humanoids, spiders, wolves, quadrupeds — very relevant to Shadow Gates' monster roster!).
3. **`3AGameFactory-GameBench` (`arXiv:2612.01413`):** Evaluates games across **3 explicit stages**: (1) Whitebox construction, (2) Standalone asset generation, (3) Integration & refinement — using **rendered gameplay evidence + frozen rubrics**, not just "it compiles".

### Core Engineering Principles Inside `GameFactory-3A`
- **Whitebox → Refine → Validate loop** with stable asset IDs (never break gameplay/UI contracts when replacing art).
- **Separate Asset QA from Code Integration:** Never compensate for bad orientation/scale with scattered gameplay rotations — record validated metadata once and let the runtime apply it consistently.
- **`UI → Mechanic → Runtime` ownership:** A swing/fire event is **not** a confirmed impact. Presentation consumes confirmed events; shake/FOV/haptics never live inside simulation rules.
- **Explicit Reduced-Motion & Cleanup:** Zero optional motion keeps health/direction/outcomes readable; pause/focus loss immediately clears active transient offsets (don't freeze a shaken frame!).
- **Cost & License Gate:** Stop and ask before running paid cloud APIs; record provenance and licenses for every generated/downloaded asset.

---

## 4. Side-by-Side Comparison

| Dimension | Shadow Gates (Today) | GameFactory-3A | Enhancement Opportunity |
| :--- | :--- | :--- | :--- |
| **Runtime** | Flutter Android `CustomPainter` + sprites (locked) | UE5 / Unity / Godot / Blender / Three.js | Keep Flutter; write a lightweight **Dart VFX Effect Tree executor**. |
| **Authoring Tool** | Hosted **Game Builder** (`tool/world_editor/`) | Coding agent + CLI pipelines + Skills | Upgrade Builder with **VFX Tree Editor + Asset QA checklist**. |
| **VFX System** | Hardcoded painter FX + empty `vfx.*` image slots | Closed-vocabulary JSON **Effect Trees** | **#1 highest-impact addition** (reusable, editable, offline). |
| **Game Feel & Camera** | `Camera2D`, manual override timer, haptics, hitboxes | Formal `game-feel` contract, `1-exp(-k*dt)`, reduced-motion | Add confirmed-event bus + `reducedMotion` / `shakeIntensity` settings. |
| **Asset Generation** | Manual AI prompts in `studio.js` | End-to-end pipelines (T-pose, RMBG alpha, 3D, Motion, Audio, CG) | Add offline **batch asset prep + alpha/framing QA** before upload to Builder. |
| **Audio** | 6 tiny procedural `.wav`s (`SoundPool`) | Licensed recordings + Seed Audio / ElevenLabs SFX & BGM | Upgrade combat/UI/ambience `.wav` pack with provenance metadata. |
| **Motion / Sprites** | 4-way master sprite sheets (manual art) | Agentic rigging & motion (`3AGameFactory-Motion`) | **Offline Blender bake** → 4-way crisp sprite sheets for Hunter/Bosses/Shadows. |
| **Agent Workflows** | `AGENTS.md`, `COMPASS.md`, `task.md` | Modular `agent_skills/` routed by `setting_overview.md` | Add tiny focused Shadow Gates skills (VFX, Builder, Solo QA, AR/EN). |
| **Testing / Eval** | 532 unit/widget tests + 68 Builder + 84 parity | GameBench 3-stage rubric + visual playback evidence | Formalize **P6 Android Rubric** + scripted combat trace replay. |

---

## 5. Seven Concrete Enhancements for Shadow Gates

### Enhancement 1 — Executable VFX Effect Trees in Flutter *(Highest Impact)*
- **Problem:** Shadow Gates skills (`skill_slash`, `skill_dash`, `skill_domain`, `ARISE`, boss slams, elemental hazards) rely on bespoke Dart code inside `dungeon_painter.dart` (34 KB) and `procedural_rig.dart` (30 KB). Adding or tweaking a skill VFX in the Builder currently cannot compose layered particles, shockwaves, trails, or screen flashes.
- **Borrowed Concept:** `3AGameFactory-VFX` JSON **Effect Tree** (`phase.envelope`, `spawn`, `motion`, `appearance`, `space: local/world`).
- **Shadow Gates Adaptation (Zero Extra Dependencies):**
  1. Add a compact pure-Dart schema `lib/core/models/vfx_effect_tree.dart` (subset of GF3A VFX 4.3 tailored for 2.5D Canvas):
     - Element `kind`: `particle` | `ring` | `ribbon` | `slashArc` | `beam` | `groundDecal` | `screenPulse`
     - `phase.envelope`: `{start, appearance, climax, sustain, dissipation, curve, loop}`
     - `spawn`: `{count, rate, shape: point|circle|cone|line, spreadRad}`
     - `motion`: `{speed, gravity, radial, drag, orbit}`
     - `appearance`: `{colorStart, colorEnd, sizeStart, sizeEnd, blend: normal|additive, spriteSlot?}`
     - Hard Android budgets: max `12` elements/tree, max `64` live particles/effect, pooled arrays to protect `R-13`.
  2. Add a deterministic `lib/engine/vfx_tree_executor.dart` that renders active trees via `CustomPainter` (and respects `reducedMotion`).
  3. Store trees in `content/gameplay/engine.json` under `vfxTrees` (or a small companion manifest key) and validate them in `tool/validate_content.dart`.
  4. Add a **VFX Tree Editor + live canvas preview** tab in `tool/world_editor/engine_studio.js` (reusing `play_and_merge.js`'s `<canvas>` loop) — sliders for envelope timing, colors, particle count, and **Copy AI VFX Tree Prompt** so any agent can output a valid JSON tree directly.
- **Effort:** Medium (~2–3 focused sessions).  
- **Direct Payoff:** Every future skill, boss phase, Gate opening, and Shadow summon becomes data-driven, editable in Builder, synced offline, and **4× faster** for AI agents to author.

### Enhancement 2 — Formal `game-feel` Event Bus, Camera Damping & Reduced Motion
- **Problem:** Combat cues (damage numbers, hit sparks, screen shake, SFX, haptics) are coupled inside `simulation.dart` (5,274 lines), making `R-05` modularization and `R-13` tuning harder.
- **Borrowed Concept:** `agent_skills/game-feel/SKILL.md` (`UI → Mechanic → Runtime`, confirmed-event table, `1 - exp(-response * dt)` follow damping, single camera writer, instant offset clear on pause/modal, reduced-motion accessibility).
- **Shadow Gates Adaptation:**
  1. Introduce a lightweight `CombatEvent` ring buffer (`swing`, `confirmedHit`, `crit`, `shadowHit`, `bossPhase`, `gateOpen`, `ariseSuccess`, `ariseFail`, `playerHurt`, `death`) emitted by `GameSimulation` — separating **attempt** from **confirmed outcome**.
  2. Ensure `Camera2D` keeps **one final writer**: base pose damped with `1 - exp(-response * dt)` + transient shake offset **never integrated into base pose** and **cleared immediately** on pause, story modal, map travel, or backgrounding.
  3. Add AR/EN toggles in `SettingsPanel`: **Screen Shake (`0–100%`)** and **Reduced Motion** (disables camera shake, FOV/zoom pulses, and extra particles while keeping HP bars, hit numbers, and static cues crisp).
  4. Keep gameplay hit/aim calculations strictly on base world coordinates (never shaken display coordinates).
- **Effort:** Low–Medium (~1–2 sessions).  
- **Direct Payoff:** Cleaner separation from `simulation.dart` (`R-05`), noticeably tighter mobile combat feel, and zero stuck-offset bugs during pauses or modals.

### Enhancement 3 — Offline Asset QA & Local Alpha-Matting Workflow
- **Problem:** In earlier sessions, uploaded master sprite sheets had baked dashed grid borders, clipped previews, mismatched anchors, and inconsistent sizes between Builder and Android.
- **Borrowed Concept:** `agent_skills/asset_qa/image/SKILL.md` + `agent_skills/asset_qa/README.md` (single-subject extraction, `RMBG` matting, strict visual/structural QA gate **before** runtime integration, metadata-only transform ownership, and provenance/license tracking).
- **Shadow Gates Adaptation:**
  1. Add a lightweight Python pre-flight CLI `tool/qa_asset.py` that checks any new PNG/WebP/WAV before Builder staging:
     - Images: RGBA alpha present, no solid white/black box corners, tight content bounding-box report, recommended `anchorX`/`anchorY` (bottom-center of feet), power-of-two/aspect sanity, WebP compression ratio, max byte budget (matching `validate_content.dart`).
     - Audio (`.wav`): mono/stereo, sample rate (`22050/44100 Hz`), peak clipping check, leading/trailing silence trim check, max duration for SFX vs BGM.
  2. Extend `manifest.json` optional metadata with `provenance: {source, license, authorOrModel}` (ignored safely by older Android APKs — zero breaking change!).
  3. Optionally run local `RMBG` / background removal offline for clean transparent character/prop cutouts before uploading to the Builder.
- **Effort:** Low (~1 session).  
- **Direct Payoff:** Eliminates recurring sprite border/alpha/anchor bugs and guarantees every shipped asset is legally traceable.

### Enhancement 4 — Upgrade Audio Library Beyond 6 Procedural `.wav`s (`R-11`)
- **Problem:** `assets/sfx/` holds only 6 tiny synthesized cues (6–26 KB). Combat lacks crisp hit impacts, enemy death cues, UI taps, footsteps, Gate hum ambience, and boss music.
- **Borrowed Concept:** `agent_skills/asset_qa/audio/SKILL.md`: **prefer license-checked real recordings for natural/mechanical one-shots** (impacts, doors, wind, footsteps) before generating AI audio; reserve synthesis/AI audio for supernatural fantasy cues (`ARISE`, Monarch Domain, shadow whisper).
- **Shadow Gates Adaptation:**
  1. Curate a compact **Android-friendly audio pack** (target `< 4 MB` total for APK or optional dev bundle):
     - Natural impacts, sword clangs, stone gate rumble, footsteps, UI clicks (CC0 / license-checked recordings).
     - Fantasy cues (`ARISE` choir burst, Boss phase roar, Red Gate drone, level-up chime).
  2. Keep `SoundPool` for short low-latency SFX (`< 5 s`), and record source/license in `manifest.json`.
  3. Use `DevBundleSync` WAV staging (already built in `M2.2`!) to hot-swap and test new audio without rebuilding the APK.
- **Effort:** Low–Medium (~1 session).  
- **Direct Payoff:** Huge perceived-quality jump for players with minimal APK overhead.

### Enhancement 5 — Offline 3D/Motion → 4-Way 2.5D Sprite-Sheet Baker
- **Problem:** Drawing consistent 4-directional (`front`, `back`, `left`, `right`) animation sheets (`idle`, `walk`, `attack`, `dash`, `hit`, `death`) by hand or raw 2D AI generation causes frame-to-frame flickering, drifting silhouettes, and inconsistent proportions (especially for Shadow Gates' spider, serpent, wolf, golem, wraith, and boss roster).
- **Borrowed Concept:** `3AGameFactory-Motion` (`arXiv:2611.30013`) + `engine_adapters/blender/` offline pipeline.
- **Shadow Gates Adaptation (Strictly Offline — Zero 3D in Android APK!):**
  1. When creating a hero class, boss, or signature monster, generate/source a single 3D rigged model **offline**.
  2. Apply/retarget animations via Blender (or `3AGameFactory-Motion` when GPU is available).
  3. Run a deterministic headless Blender ortho-camera script (`2.5D` matching `iso_projection.dart`'s `ySquash = 0.66` angle!) to render **4-way transparent PNG frames**, auto-pack them into Shadow Gates' existing **Master Sprite-Sheet** format (4 views × N states), and auto-emit exact `cols`, `rows`, `anchorX`, `anchorY`, and `stateFrames` JSON for `manifest.json`.
- **Effort:** High (future art milestone, requires Blender + optional GPU).  
- **Direct Payoff:** True AAA-consistent silhouette, lighting, and smooth animations across all 4 directions — **using your exact existing 4-way Builder & Android renderer**.

### Enhancement 6 — Shadow Gates `agent_skills/` Pack (Cross-Model Consistency)
- **Problem:** Rules and workflows currently live inside long monolithic markdown docs (`COMPASS.md` 114 KB, `GAME_ENGINE_MASTER_PLAN.md` 50 KB, `SOLO_CAMPAIGNS_AND_PROGRESSION.md` 29 KB). Agents spend lots of tokens re-reading context and occasionally miss subtle parity rules.
- **Borrowed Concept:** `GameFactory-3A/agent_skills/setting_overview.md` — a tiny router that points agents to the **minimum task-specific skill** needed.
- **Shadow Gates Adaptation:** Add a compact `.agent_skills/` (or `docs/skills/`) folder with 4 short, task-scoped guides (< 100 lines each):
  - `builder-feature.md` (data → validator → Builder → Android → round-trip test checklist)
  - `vfx-tree.md` (Effect Tree schema + mobile particle budget + Builder preview)
  - `asset-qa.md` (alpha, anchors, 4-way sheets, `.wav` specs, `provenance` fields)
  - `android-acceptance.md` (P6 checklist: AR/EN, `844×390` & `1280×720`, offline restart, A → B → A rollback)
- **Effort:** Low (~30–60 minutes).  
- **Direct Payoff:** Faster, cheaper, more reliable coding sessions across Codex, Gemini, DeepSeek, and Antigravity.

### Enhancement 7 — GameBench-Style 3-Stage Rubric & Automated Combat Traces
- **Problem:** You already have **532 unit/widget tests**, but **visual/feel regressions** and **full playthrough pacing** (e.g., `P6` Android campaign acceptance, Builder ↔ Android prop alignment) still rely heavily on manual inspection.
- **Borrowed Concept:** `3AGameFactory-GameBench` (`arXiv:2612.01413`) — frozen rubrics split across **(1) Whitebox Mechanics**, **(2) Standalone Assets**, **(3) Integration & Refinement**, judged on **observed runtime output**.
- **Shadow Gates Adaptation:**
  1. Add a **scripted combat/progression trace test** (fixed RNG seed, simulated inputs across `Bell Camp` → `E..RED` → `Abyss Tower`) that exports a JSON summary (TTK, XP/hr, gold/hr, drop distribution, death rate, max live particles, save byte size).
  2. Create a concise frozen **P6 Android Acceptance Rubric** (`audit/P6_ACCEPTANCE_RUBRIC.md`) scoring each stage honestly with `Device-Verified` / `Pending` evidence labels.
  3. Capture before/after screenshots or short screen recordings for every visual change (VFX tree, HUD, camera feel) using the **same seed and viewport**.
- **Effort:** Low–Medium (~1 session).  
- **Direct Payoff:** Catches balance drift, visual clipping, and performance drops objectively before publishing an APK.

---

## 6. What **NOT** to Adopt (Guardrails)

1. **No Engine Switch:** Do **not** port Shadow Gates to UE5, Unity, Godot 4, or Three.js. Your `AGENTS.md` / `COMPASS.md` locks Flutter `CustomPainter` + sprite/shader layers for Android mobile.
2. **No Runtime 3D Assets in APK:** Keep APKs fast, lightweight, and thermal-friendly on mid-range Android phones. Use 3D/motion tools **offline only** to bake 2D/2.5D sheets.
3. **No Silent Paid Cloud API Calls:** `GameFactory-3A` itself enforces a strict *pause and ask before spending* rule for Tripo, Meshy, Seedream, Seedance, ElevenLabs, etc. Keep the same rule in Shadow Gates.
4. **No Bypassing Single-Source-of-Truth Contracts:** Any new VFX tree, audio slot, or `game-feel` setting must go through `validate_content.dart`, `sync_delivery_validator.dart`, and the Builder (`tool/world_editor/`) — never hardcoded separately in Android and Builder.
5. **No Unchecked Third-Party Code Copying:** `GameFactory-3A` is Apache-2.0, which is permissive — still keep attribution/notices if adapting any schema ideas, and **always** check individual third-party model/checkpoint/audio licenses before shipping generated assets.

---

## 7. Prioritized Implementation Roadmap

Aligned with your existing `task.md`, `P6` milestone, and `audit/TECHNICAL_RISKS.md`:

| Phase | Action | Addresses | Est. Effort | APK Needed? |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 0 (Quick Wins)** | Create Shadow Gates mini `agent_skills/` router + frozen `P6_ACCEPTANCE_RUBRIC.md` + `tool/qa_asset.py` pre-flight checker | Agent efficiency, Asset QA, `P6` | ~1 session | No |
| **Phase 1 (Feel & Audio)** | Add `CombatEvent` confirmed-event buffer, `Camera2D` single-writer damping + `Reduced Motion` / `Shake %` settings, and upgrade `.wav` SFX library via `DevBundleSync` | `R-05`, `R-11`, `R-13`, `P6` | ~1–2 sessions | Yes (for new Settings + Event Bus) |
| **Phase 2 (VFX Trees)** | Build `vfx_effect_tree.dart` + `vfx_tree_executor.dart` (`CustomPainter`) + Builder live VFX preview tab + validation parity | Visual quality, Builder power, `R-13` | ~2–3 sessions | Yes |
| **Phase 3 (Art Pipeline)** | Optional offline Blender + `3AGameFactory-Motion` baker emitting 4-way master sheets directly into `manifest.json` + optional CG trailer/boss-intro clips | AAA visual leap | Future milestone | No (art swaps via Builder/sync!) |

---

## 8. Quick Reference Links

- **GameFactory-3A Repo:** https://github.com/OpenDCAI/GameFactory-3A *(Apache-2.0)*
- **VFX Paper (`3AGameFactory-VFX`):** https://arxiv.org/abs/2612.03822
- **Motion Paper (`3AGameFactory-Motion`):** https://arxiv.org/abs/2611.30013
- **GameBench Paper (`3AGameFactory-GameBench`):** https://arxiv.org/abs/2612.01413
- **Shadow Gates Tracker:** [COMPASS.md](../gdd/COMPASS.md) · [task.md](../task.md) · [TECHNICAL_RISKS.md](TECHNICAL_RISKS.md)
