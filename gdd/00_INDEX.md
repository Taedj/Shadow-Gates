# Shadow Gates (بوابات الظل) — Codebase-Exact Game Design Document

**World Builder manual · Implemented** · [English and Arabic HTML guide](../tool/world_editor/manual.html) · [Create a camp](../tool/world_editor/manual.html#camps) · [Choose monsters](../tool/world_editor/manual.html#monsters) · [Build a dungeon](../tool/world_editor/manual.html#dungeons)

**Solo P6 · Build-Verified** · Private Android campaign builds 18 and 19. The simulated upgrade, checkpoint recovery and reward limits are `Unit-Tested`. Phone acceptance and long-term balance are `Pending`. [Private Android campaign](SOLO_CAMPAIGN_ROADMAP.md#offline-android-campaign) · [Pacing measurements](SOLO_CAMPAIGNS_AND_PROGRESSION.md#pilot-measurements)

**Solo P5 · Unit-Tested** · [Abyss Tower and the Architect](../audit/BUILDER_PIPELINE_REVIEW.md#abyss-tower-and-the-architect) · Private world and engine 7, catalog 2, locale 4, Android build 18+. [Builder controls](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits)

**Solo P4 · Unit-Tested** · [The Buried Road and D–A trials](../audit/BUILDER_PIPELINE_REVIEW.md#the-buried-road) · Private world and engine 6, catalog 2, locale 3, Android build 18+. [Builder controls](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits)

**Solo P3 and first P4 region · Unit-Tested** · [Roaming Gates, guide fares and Shadow Forest](../audit/BUILDER_PIPELINE_REVIEW.md#roaming-gates-and-shadow-forest) · Private world and engine 5, locale 2, minimum Android build 17. [Controls](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits)

**Solo P2 · Unit-Tested** · [Ridge Hollow, two rescue outcomes and the scout report](../audit/BUILDER_PIPELINE_REVIEW.md#ridge-hollow) · [Builder steps](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits) · [Dungeon map contract](WORLD_MAP_CONTRACT.md)

**Solo P1 · Unit-Tested** · [Bell Camp and free exploration](../audit/BUILDER_PIPELINE_REVIEW.md#bell-camp) · [Private patrol fixture and rank-specific quests](../audit/BUILDER_PIPELINE_REVIEW.md#solo-campaign-foundation) · [Game and Builder roadmap](SOLO_CAMPAIGN_ROADMAP.md) · [12 central and 24 regional campaigns, free exploration and progression](SOLO_CAMPAIGNS_AND_PROGRESSION.md)

**2026-12-30 · Local Android build 16** · [Roadmap and device acceptance](../task.md#builder-completion-roadmap) · [Builder paths](GAME_ENGINE_MASTER_PLAN.md#quick-guide-for-the-current-builder) · [Validation](../audit/BUILDER_PIPELINE_REVIEW.md#roadmap-verification--2026-12-30)

The Builder and runtime are `Unit-Tested` locally. Android debug `1.0.15+16` is `Build-Verified` with the same signer as the prior release. Hosted rollout and on-device acceptance are `Pending`.

> **Source of Truth:** Extracted directly from the live verified codebase in `d:\work\Dev\Game\` (`lib/`, `server/`, `assets/`, `tool/`, `test/`).  
> **Map support** · The hosted Builder and Android build 14 support same-map travel and cross-map gates. Phone checks are `Pending`. [Create and link travel gates](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5)
>
> **Asset library** · The local update covers custom map backgrounds, all eight asset types, categories and reversible deletion. `Unit-Tested` against a copy of world 74 and manifest 53. [Workflow and evidence](../audit/BUILDER_ASSET_REVIEW.md#asset-library)
>
> **One-click release** · Work on `main`. Double-click [publish_github.bat](../publish_github.bat) when ready to publish the game source, hosted Builder and Android debug APK. [Release workflow](GITHUB_CONTENT_DELIVERY_PLAN.md#publish-the-apk-and-builder-together)
>
> **GitHub delivery** · [Android debug 1.0.14+15](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.14) is the latest published APK. GitHub main `75d56c3` contains world 92, manifest 67 and dev revision 1. [Delivery evidence](../audit/GITHUB_DELIVERY.md)
>
> **[Hosted Game Builder](https://taedj.github.io/Shadow-Gates/)** · [Quick guide and current limits](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits) · [Setup](GITHUB_CONTENT_DELIVERY_PLAN.md#github-publishing-workflow) · [Cross-model workflow](GAME_ENGINE_MASTER_PLAN.md#assistant-workflow)
>
> **Active target** · Android (`sensorLandscape`, phone and tablet). Device checks are `Pending`.
>
> **Languages:** Arabic (**Default, RTL**) & English (**LTR**) — live toggle

---

## Document Index

| File | Contents |
| :--- | :--- |
| **[COMPASS.md](COMPASS.md)** | **Living Progress Tracker:** % progress by track, open `P0–P3` risk checklist, design decisions, and dated change log |
| **[GAME_ENGINE_MASTER_PLAN.md](GAME_ENGINE_MASTER_PLAN.md)** | Builder coverage, code and content ownership, synchronization, no-code workflows, staged rollout and acceptance tests |
| **[task.md](../task.md)** | Builder wiring review, current tests, delivery baseline, open Android integration work and model handoff. |
| **[WORLD_MAP_CONTRACT.md](WORLD_MAP_CONTRACT.md)** | M2.6 prototype data and acceptance criteria for independent maps, travel doors and minimaps |
| **[GITHUB_CONTENT_DELIVERY_PLAN.md](GITHUB_CONTENT_DELIVERY_PLAN.md)** | Local bundle packaging, offline image and WAV recovery, reviewed promotion, Builder and Android revision comparison, release instructions and rollout plan |
| **[01_WORLD_STORY_AND_CODEX.md](01_WORLD_STORY_AND_CODEX.md)** | Initial regions and static objects, world lore, factions, one-time System story dialog cards, Hub story progression hints, Boss names, and full Codex catalog (World Lore & Bestiary) |
| **[02_CLASSES_STATS_AND_SKILLS.md](02_CLASSES_STATS_AND_SKILLS.md)** | `Lv.0` start, XP curve, 5 base stats, exact `DerivedStats` & combat damage pipeline, 4 Classes, 6 Sub-Evolutions, 4 Active Skills, 6 Passive Skill Tree nodes, Stat Respec, Combo Crit Streak, Auto-Aim & Auto-Battle AI |
| **[03_GATES_TOWER_AND_BESTIARY.md](03_GATES_TOWER_AND_BESTIARY.md)** | All 7 Gate Ranks (`E` → `RED`), biome palettes & weather particles, dungeon generator layout, hazards, 3 Weekly Red Gate Affixes, Infinite Abyss Tower scaling, all 5 enemy archetypes, and Boss Phase 1/2 AI |
| **[04_ITEMS_LOOT_FORGE_AND_ECONOMY.md](04_ITEMS_LOOT_FORGE_AND_ECONOMY.md)** | 6 rarities, 6 equipment slots, full item name tables, generation/enhancement/salvage/CP math, published drop odds, 3 Set Bonuses, Shadow Army extraction & 4-tier evolution, Forge crafting/refining/potions, currencies, world materials, Shop, Relic Altar pity, Prestige Auras, and Hunter Pass |
| **[05_QUESTS_ACHIEVEMENTS_AND_UI.md](05_QUESTS_ACHIEVEMENTS_AND_UI.md)** | Ordered Quest Book (`Q0.1–Q3.1`), Daily System Trial & 7-Day Streak, 7 Achievements, every screen/modal, mobile thumb-arc & keyboard controls, `F9` debug panel, Settings, and AR/EN localization |
| **[06_DATA_SCHEMA_AND_MULTIPLAYER.md](06_DATA_SCHEMA_AND_MULTIPLAYER.md)** | Complete `SharedPreferences` save schema (`shadow_gates_save_v1`) + legacy desktop migration, `server/leaderboard.json`, all `GameCommand` types, WebSocket Co-op & HTTP API protocol, `Dockerfile`, `.wav` SFX & icon generator tools, and test suite |

### Technical Audit Folder (`audit/`)
[PROJECT_AUDIT.md](../audit/PROJECT_AUDIT.md) • [CURRENT_ARCHITECTURE.md](../audit/CURRENT_ARCHITECTURE.md) • [EXISTING_ASSETS_CATALOG.md](../audit/EXISTING_ASSETS_CATALOG.md) • [RENDERING_AND_ANIMATION_AUDIT.md](../audit/RENDERING_AND_ANIMATION_AUDIT.md) • [DUNGEON_AND_CAMERA_AUDIT.md](../audit/DUNGEON_AND_CAMERA_AUDIT.md) • [GAMEPLAY_SYSTEMS_AUDIT.md](../audit/GAMEPLAY_SYSTEMS_AUDIT.md) • [TECHNICAL_RISKS.md](../audit/TECHNICAL_RISKS.md) • [HUD_DESIGN_SYSTEM_REPORT.md](../audit/HUD_DESIGN_SYSTEM_REPORT.md)

---

## Core Architecture Map

```text
lib/
├── main.dart                     # Landscape lock, immersive mode, RTL/LTR Directionality
├── core/                         # PURE DART (zero Flutter imports — shareable with server)
│   ├── i18n/app_locale.dart      # Complete AR/EN strings + itemDisplayName()
│   ├── models/                   # enums, stats, item, shadow_unit, entity, economy,
│   │                             # quest, achievement, codex, commands, world, world_object, world_content
│   └── systems/                  # dungeon_generator.dart, simulation.dart, region_manager.dart
├── engine/                       # Flutter 2.5D rendering, I/O, audio, WebSocket
│   ├── iso_projection.dart       # 2.5D oblique projection (ySquash = 0.66)
│   ├── procedural_rig.dart       # Hunter, weapon glow, Shadows, 5 Enemy silhouettes, Boss enrage
│   ├── dungeon_painter.dart      # Biomes, weather, Hub portal, ARISE beams, hitboxes
│   ├── overworld_renderer.dart   # Region surfaces, roads, viewport culling and procedural props
│   ├── game_controller.dart      # Ticker, Camera2D, paused repaint gating, HUD throttle, auto-save, Co-op sync
│   ├── save_store*.dart          # SharedPreferences SaveStore + legacy desktop migration / Web stub
│   ├── ws_transport*.dart        # Conditional WebSocket / Web stub
│   └── sfx_service.dart          # Lightweight SFX cue service
├── ui/                           # Solo Leveling "System" overlays
│   ├── design_system.dart      # Dark fantasy SgTokens palette + 48dp touch token
│   ├── hud/                    # Centralized responsive HUD: layout spec/metrics/layout,
│   │                           # asset registry, widgets, status cluster, minimap, top-right,
│   │                           # region, quest pill, radial cluster, quick menu, nameplate
│   ├── sg_joystick.dart        # Restyled circular joystick (pointer-owner contract)
│   ├── save_recovery.dart      # Save-status indicator + corrupt-save recovery UI
│   ├── title_screen.dart       # Animated portal boot screen
│   ├── game_screen.dart        # Fullscreen world + responsive HUD, Pause, Result
│   ├── gate_select_screen.dart # Abyss Tower card + E->RED Gates
│   ├── character_panel.dart    # Stats/Class/Sub-Evo/Skill Tree/Respec, Gear/Set/CP, Shadows
│   ├── forge_panel.dart        # Materials strip, Craft, Salvage, Refine, Potions, Enhance
│   ├── quest_panel.dart        # 3 tabs: Quests (+Daily Trial), Achievements, Codex
│   ├── shop_panel.dart         # Daily Gift, Hunter Pass Track (Lv.1-5), Relic Altar, Auras
│   ├── settings_panel.dart     # Language, Auto-Aim, Haptics, SFX, Hitboxes, Reset
│   ├── story_dialog.dart       # Slim non-blocking top-edge story card
│   └── debug_overlay.dart      # F9 Debug Panel + 19.5:9 Mobile Frame + Co-op controls
```

---

## How to Use This Folder for Enhancements
Edit any file in `gdd/` to propose new numbers, mechanics, stories, bosses, items, or UI changes. Every table here reflects the **exact values currently running in code**, so diffs map 1:1 to Dart updates.
