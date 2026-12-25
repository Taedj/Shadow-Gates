# Shadow Gates (بوابات الظل) — Codebase-Exact Game Design Document

> **Source of Truth:** Extracted directly from the live verified codebase in `d:\work\Dev\Game\` (`lib/`, `server/`, `assets/`, `tool/`, `test/`).  
> **Build Status:** `flutter analyze`: **0 issues** • `flutter test`: **69/69 passing** (`1280×720` desktop + `844×390` mobile RTL; no on-device persistence run yet)  
> **Platforms:** Android (`sensorLandscape`, custom launcher icons, tested on `RMX3850` Android 16), Windows Desktop, Chrome Web  
> **Languages:** Arabic (**Default, RTL**) & English (**LTR**) — live toggle

---

## Document Index

| File | Contents |
| :--- | :--- |
| **[COMPASS.md](COMPASS.md)** | **Living Progress Tracker:** % progress by track, open `P0–P3` risk checklist, design decisions, and dated change log |
| **[01_WORLD_STORY_AND_CODEX.md](01_WORLD_STORY_AND_CODEX.md)** | World lore, factions, one-time System story dialog cards, Hub story progression hints, Boss names, and full Codex catalog (World Lore & Bestiary) |
| **[02_CLASSES_STATS_AND_SKILLS.md](02_CLASSES_STATS_AND_SKILLS.md)** | `Lv.0` start, XP curve, 5 base stats, exact `DerivedStats` & combat damage pipeline, 4 Classes, 6 Sub-Evolutions, 4 Active Skills, 6 Passive Skill Tree nodes, Stat Respec, Combo Crit Streak, Auto-Aim & Auto-Battle AI |
| **[03_GATES_TOWER_AND_BESTIARY.md](03_GATES_TOWER_AND_BESTIARY.md)** | All 7 Gate Ranks (`E` → `RED`), biome palettes & weather particles, dungeon generator layout, hazards, 3 Weekly Red Gate Affixes, Infinite Abyss Tower scaling, all 5 enemy archetypes, and Boss Phase 1/2 AI |
| **[04_ITEMS_LOOT_FORGE_AND_ECONOMY.md](04_ITEMS_LOOT_FORGE_AND_ECONOMY.md)** | 6 rarities, 6 equipment slots, full item name tables, generation/enhancement/salvage/CP math, published drop odds, 3 Set Bonuses, Shadow Army extraction & 4-tier evolution, Forge crafting/refining/potions, currencies, world materials, Shop, Relic Altar pity, Prestige Auras, and Hunter Pass |
| **[05_QUESTS_ACHIEVEMENTS_AND_UI.md](05_QUESTS_ACHIEVEMENTS_AND_UI.md)** | Ordered Quest Book (`Q0.1–Q3.1`), Daily System Trial & 7-Day Streak, 7 Achievements, every screen/modal, mobile thumb-arc & keyboard controls, `F9` debug panel, Settings, and AR/EN localization |
| **[06_DATA_SCHEMA_AND_MULTIPLAYER.md](06_DATA_SCHEMA_AND_MULTIPLAYER.md)** | Complete `SharedPreferences` save schema (`shadow_gates_save_v1`) + legacy desktop migration, `server/leaderboard.json`, all `GameCommand` types, WebSocket Co-op & HTTP API protocol, `Dockerfile`, `.wav` SFX & icon generator tools, and test suite |

### Technical Audit Folder (`audit/`)
[PROJECT_AUDIT.md](../audit/PROJECT_AUDIT.md) • [CURRENT_ARCHITECTURE.md](../audit/CURRENT_ARCHITECTURE.md) • [EXISTING_ASSETS_CATALOG.md](../audit/EXISTING_ASSETS_CATALOG.md) • [RENDERING_AND_ANIMATION_AUDIT.md](../audit/RENDERING_AND_ANIMATION_AUDIT.md) • [DUNGEON_AND_CAMERA_AUDIT.md](../audit/DUNGEON_AND_CAMERA_AUDIT.md) • [GAMEPLAY_SYSTEMS_AUDIT.md](../audit/GAMEPLAY_SYSTEMS_AUDIT.md) • [TECHNICAL_RISKS.md](../audit/TECHNICAL_RISKS.md)

---

## Core Architecture Map

```text
lib/
├── main.dart                     # Landscape lock, immersive mode, RTL/LTR Directionality
├── core/                         # PURE DART (zero Flutter imports — shareable with server)
│   ├── i18n/app_locale.dart      # Complete AR/EN strings + itemDisplayName()
│   ├── models/                   # enums, stats, item, shadow_unit, entity, economy,
│   │                             # quest, achievement, codex, commands
│   └── systems/                  # dungeon_generator.dart, simulation.dart
├── engine/                       # Flutter 2.5D rendering, I/O, audio, WebSocket
│   ├── iso_projection.dart       # 2.5D oblique projection (ySquash = 0.66)
│   ├── procedural_rig.dart       # Hunter, weapon glow, Shadows, 5 Enemy silhouettes, Boss enrage
│   ├── dungeon_painter.dart      # Biomes, weather, Hub portal, ARISE beams, Mini-Radar, hitboxes
│   ├── game_controller.dart      # 60Hz Ticker, ~15Hz HUD throttle, Auto-save, Co-op sync
│   ├── save_store*.dart          # SharedPreferences SaveStore + legacy desktop migration / Web stub
│   ├── ws_transport*.dart        # Conditional WebSocket / Web stub
│   └── sfx_service.dart          # Lightweight SFX cue service
└── ui/                           # Solo Leveling "System" overlays
    ├── title_screen.dart         # Animated portal boot screen
    ├── game_screen.dart          # Hub, slim HUD, thumb-arc controls, Pause, Result
    ├── gate_select_screen.dart   # Abyss Tower card + E->RED Gates
    ├── character_panel.dart      # Stats/Class/Sub-Evo/Skill Tree/Respec, Gear/Set/CP, Shadows
    ├── forge_panel.dart          # Materials strip, Craft, Salvage, Refine, Potions, Enhance
    ├── quest_panel.dart          # 3 tabs: Quests (+Daily Trial), Achievements, Codex
    ├── shop_panel.dart           # Daily Gift, Hunter Pass Track (Lv.1-5), Relic Altar, Auras
    ├── settings_panel.dart       # Language, Auto-Aim, Haptics, SFX, Hitboxes, Reset
    ├── story_dialog.dart         # Slim non-blocking top-edge story card
    └── debug_overlay.dart        # F9 Debug Panel + 19.5:9 Mobile Frame + Co-op controls
```

---

## How to Use This Folder for Enhancements
Edit any file in `gdd/` to propose new numbers, mechanics, stories, bosses, items, or UI changes. Every table here reflects the **exact values currently running in code**, so diffs map 1:1 to Dart updates.
