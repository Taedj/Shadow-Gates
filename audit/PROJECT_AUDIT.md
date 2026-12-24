# PROJECT_AUDIT.md — Shadow Gates (بوابات الظل)

> **Audit Type:** Complete read-only technical audit of the live repository (`d:\work\Dev\Game`).  
> **Code Modifications Made:** **None** (strictly read-only inspection).  
> **Verified Tooling:** Flutter `3.47.2` / Dart `3.13.2` • Android SDK `36.0.0` • Visual Studio 2022 Community.  

---

## 1. Executive Summary

**Shadow Gates** is a playable, Arabic-first (RTL default + English LTR) **2.5D Action RPG** MVP/post-MVP prototype built in **pure Flutter + Dart** (no Flame engine, no external state/audio/network/storage packages).

- **Strengths:** Clean separation of pure-Dart simulation (`lib/core/`) from rendering (`lib/engine/`) and UI (`lib/ui/`). Zero analyzer issues. 35/35 automated tests pass across desktop (`1280×720`) and mobile landscape (`844×390`) RTL layouts. Rich gameplay loop already implemented (`Lv.0`, stats, classes, sub-evolutions, skill tree, 6 gear slots, set bonuses, Shadow Army 4-tier evolution, Forge, Quests, Daily Trial/Streak, Achievements, Codex, Infinite Abyss Tower, Auto-Aim, Auto-Battle, local Co-op relay).
- **Critical Gaps Blocking Real Production Evolution:**
  1. **No Flame engine / no sprite pipeline:** Rendering is 100% procedural `CustomPainter` vector primitives.
  2. **Broken Android save persistence:** `save_store_io.dart` writes to relative `File('shadow_gates_save.json')`, which silently fails on Android/iOS.
  3. **Monolithic simulation & HUD files:** `simulation.dart` is **2,481 lines** (`2,327` non-empty); `game_screen.dart` is **1,134 lines**.
  4. **Unused audio assets:** 6 `.wav` files are bundled in `pubspec.yaml`, but `SfxService` only calls `SystemSound.play`.
  5. **Release Android manifest & networking blockers:** Missing `INTERNET` permission in main `AndroidManifest.xml`, hardcoded `ws://127.0.0.1:8080/ws`, debug signing on release builds, and client-authoritative multiplayer relay.

---

## 2. Actual Directory Structure & File Inventory

```text
d:\work\Dev\Game\
├── lib/
│   ├── main.dart                           (58 lines)   Entry point, landscape lock, RTL/LTR Directionality
│   ├── core/                                            Pure Dart (zero Flutter imports)
│   │   ├── i18n/app_locale.dart            (811 lines)  AR/EN dictionary & itemDisplayName()
│   │   ├── models/
│   │   │   ├── achievement.dart            (77 lines)   7 milestone achievements
│   │   │   ├── codex.dart                  (74 lines)   8 world lore / bestiary entries
│   │   │   ├── commands.dart               (104 lines)  28 CommandType enums + GameCommand + GameTransport
│   │   │   ├── economy.dart                (110 lines)  Currencies, drop odds, Hunter Pass Lv.1–5
│   │   │   ├── entity.dart                 (263 lines)  Vec2, Pillar, Enemy, Corpse, Projectile, FX, Hazard, Node, RemoteHunter
│   │   │   ├── enums.dart                  (157 lines)  11 core enums
│   │   │   ├── item.dart                   (188 lines)  GearItem + procedural generator + JSON serialization
│   │   │   ├── quest.dart                  (135 lines)  ResourceKind + 8 ordered quests (Q0.1–Q3.1)
│   │   │   ├── shadow_unit.dart            (67 lines)   ShadowTier (4 tiers) + ShadowUnit
│   │   │   └── stats.dart                  (104 lines)  HunterStats + DerivedStats.compute()
│   │   └── systems/
│   │       ├── dungeon_generator.dart      (66 lines)   Seeded rectangular arena + pillars
│   │       └── simulation.dart             (2,481 lines) Monolithic simulation, combat, AI, economy, persistence
│   ├── engine/
│   │   ├── dungeon_painter.dart            (744 lines)  CustomPainter 2.5D world, weather, radar, portal, hitboxes
│   │   ├── game_controller.dart            (121 lines)  60Hz Ticker, throttled HUD notify, auto-save, Co-op bridge
│   │   ├── iso_projection.dart             (25 lines)   Oblique 2.5D projection helper (ySquash = 0.66)
│   │   ├── procedural_rig.dart             (460 lines)  Vector rigs for Hunter, Shadows, 5 Enemy kinds
│   │   ├── save_store.dart / _io / _stub   (32 lines)   Conditional file save / memory stub
│   │   ├── sfx_service.dart                (17 lines)   SystemSound click/alert wrapper
│   │   └── ws_transport.dart / _io / _stub (126 lines)  Conditional dart:io WebSocket / no-op stub
│   └── ui/
│       ├── character_panel.dart            (568 lines)  Stats/Class/Sub-Evo/Skill Tree/Respec, Gear/Sets, Shadows
│       ├── debug_overlay.dart              (185 lines)  F9 debug drawer + 19.5:9 mobile frame + Co-op toggle
│       ├── forge_panel.dart                (365 lines)  Materials strip, craft, salvage, refine, potions, enhance
│       ├── game_screen.dart                (1,134 lines) Main Hub + Dungeon + HUD + Controls + Pause + Result
│       ├── gate_select_screen.dart         (219 lines)  Tower card + E–RED gate list
│       ├── quest_panel.dart                (413 lines)  Quests + Daily Trial + Achievements + Codex tabs
│       ├── settings_panel.dart             (158 lines)  Language, Auto-Aim, Haptics, SFX, Hitboxes, Reset
│       ├── shop_panel.dart                 (294 lines)  Daily Gift, Pass Track, Relic Altar, Prestige Auras
│       ├── story_dialog.dart               (87 lines)   Slim top-edge narrative card
│       ├── system_theme.dart               (26 lines)   Shared colors & box decoration
│       └── title_screen.dart               (220 lines)  Animated portal boot screen
├── server/
│   ├── coop_server.dart                    (5,886 bytes) Standalone dart:io WebSocket relay + /leaderboard HTTP
│   └── Dockerfile                          (149 bytes)   Minimal dart:stable container
├── assets/sfx/                                          6 synthesized PCM WAV files (71 KB total)
├── tool/
│   ├── generate_sfx.py                                  Python WAV generator
│   └── generate_icon.py                                 Python Android mipmap icon generator
├── test/
│   ├── widget_test.dart                    (15,766 bytes) Core logic + TitleScreen AR/EN tests
│   └── layout_audit_test.dart              (6,565 bytes)  Overflow/exception audit (1280×720 & 844×390 RTL)
├── gdd/                                                 Codebase-derived GDD folder (7 files)
├── android/  windows/  web/                             Standard Flutter platform runners
├── pubspec.yaml                                         Only deps: flutter, cupertino_icons ^1.0.8
├── run_game.bat / connect_phone.bat                     Windows dev launcher & mDNS phone reconnect
└── shadow_gates_save.json                  (3,758 bytes) Local desktop dev save artifact in repo root
```

---

## 3. Dependency Audit (`pubspec.yaml`)
- **Runtime dependencies:** `flutter` SDK, `cupertino_icons: ^1.0.8` only.
- **Dev dependencies:** `flutter_test` SDK, `flutter_lints: ^6.0.0`.
- **Missing typical game packages:** No `flame`, no `flame_audio` / `audioplayers`, no `path_provider`, no `shared_preferences`, no `web_socket_channel`, no `http`, no `flutter_riverpod` / state manager, no `intl`.

---

## 4. Platform Readiness Snapshot
| Platform | Status | Key Constraints Found |
| :--- | :--- | :--- |
| **Android** | Builds & launches (`RMX3850`, API 36) | `sensorLandscape` set; **saves silently fail** (relative `File` path); **missing `INTERNET` permission** in main manifest (debug manifest only); **release uses debug signing**; `android:label="shadow_gates"` |
| **Windows** | Builds & runs (`x64` debug) | Saves work in CWD only; default `app_icon.ico` (Flutter template icon); `dart:io` WebSocket works for localhost |
| **Web (Chrome)** | Compiles (untested live with new assets) | **No persistent save** (in-memory only); **WebSocket disabled** (`ws_transport_stub.dart` is no-op); `web/manifest.json` still says **`portrait-primary`** and Flutter blue `#0175C2` |

---

## 5. Reuse / Refactor / Missing Matrix
| Area | Can Reuse As-Is | Requires Refactoring | Genuinely Missing |
| :--- | :--- | :--- | :--- |
| **Core Models** | `enums.dart`, `stats.dart`, `item.dart`, `shadow_unit.dart`, `quest.dart`, `achievement.dart`, `codex.dart`, `economy.dart` | `entity.dart` (split VFX vs gameplay entities); `commands.dart` (add missing actions like `respec`, `equipBest`, `refine`, `claimPass`) | Account/profile model, party/guild models, multi-room dungeon graph model, equipment affix/set registry |
| **Simulation** | Pure-Dart deterministic math & command pattern | **Split `simulation.dart` (2,481 lines)** into CombatSystem, WaveSystem, ProgressionSystem, EconomySystem, PersistenceCodec, AutoBattleAI | Multi-room traversal, collision response between entities (unit separation), cooldown/status-effect framework (poison/burn/freeze) |
| **Rendering** | `IsoProjection` math concept, `DungeonPainter` layering concept | Replace hardcoded vector primitives with a structured **Entity Renderer / Flame World** or layered sprite+shader pipeline | Real sprite sheets / textures, tilemaps, animated VFX sheets, proper dynamic camera, Y-sorted multi-room props |
| **Audio** | 6 `.wav` files in `assets/sfx/` | Replace `SfxService` `SystemSound` stub with real audio playback | Background music, hit/crit/gather/forge/UI SFX wiring, mute & volume persistence |
| **Persistence** | JSON document schema & `import/exportSaveJson` | Replace `save_store_io.dart` relative path + sync I/O; implement Web `localStorage` | `path_provider` / `SharedPreferences`, schema migration pipeline, cloud backup/sync |
| **Multiplayer** | `GameTransport` abstraction, `server/coop_server.dart` skeleton | Move URL to config, add absolute position sync, room lifecycle & server validation | Auth, anti-cheat authoritative sim, enemy/wave sync, reconnection, cloud hosting |
| **UI** | `SystemTheme`, AR/EN `AppLocale` pattern, modular modal panels | Split `game_screen.dart` (1,134 lines); extract Hub/Dungeon/Controls widgets | Proper multi-touch pointer handling (move + attack simultaneously!), in-app Leaderboard UI, error boundaries, loading/transition screens |
| **Tests** | `layout_audit_test.dart` concept (AR RTL @ desktop & mobile) | Add English LTR & multi-aspect tests; avoid mutating global `AppLocale.current` without teardown | Headless server tests, Web build smoke test, Android integration test, save migration tests |

---

## 6. Prioritized Implementation Proposal (Before Next Coding Phase)
1. **P0 — Fix Critical Platform & Architecture Bugs (Low Effort, High Impact):**
   - Fix Android/Web save storage (`path_provider` + Web `localStorage`, async safe writes).
   - Add `<uses-permission android:name="android.permission.INTERNET"/>` to main `AndroidManifest.xml`.
   - Fix `web/manifest.json` (`landscape`, title, dark theme color) and `debugForceEpicDrop()` falsely incrementing `itemsCrafted`.
   - Persist `SfxService.enabled` and `autoBattleEnabled`.
2. **P1 — Modularize `simulation.dart` & `game_screen.dart`:**
   - Extract focused pure-Dart systems out of `simulation.dart` (without changing gameplay).
   - Extract `HubOverlay`, `DungeonHud`, `ThumbArcControls`, `PauseOverlay`, and `ResultOverlay` out of `game_screen.dart`.
3. **P2 — Rendering & Camera Upgrade Path (Decide: Enhanced CustomPainter vs. Flame):**
   - True world-space camera with clamping, zoom, and look-ahead (supports larger scrollable dungeons & multi-room maps).
   - Sprite/atlas-ready renderer interface + real multi-frame animation state machine (`idle`, `run`, `attack`, `dash`, `hurt`, `die`).
   - Entity-to-entity soft separation so enemies don't stack into one pixel.
4. **P3 — Real Audio & Multi-Touch Polish:**
   - Wire `audioplayers` / `flame_audio` to actually play `assets/sfx/*.wav` + add ambient BGM.
   - Verify simultaneous multi-touch (left joystick drag + right skill tap) on real Android hardware (`RMX3850`).
5. **P4 — Production Multiplayer & Release Pipeline:**
   - Configurable server URL, authoritative enemy/boss state, authentication, persistent DB, release Android keystore, and CI checks.
