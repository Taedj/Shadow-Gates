# GAME_BUILDER_AND_VISUAL_ROADMAP.md — Shadow Gates

> **Date:** `2026-12-28`  
> **Scope:** Unified roadmap connecting the **hosted GitHub Game Builder** (`https://taedj.github.io/Shadow-Gates/`), **Taedj/Shadow-Gates** delivery repo, and **Android-only Flutter 2.5D runtime**.  
> **Constraint:** Keep `CustomPainter` + zero heavy package dependencies + instant procedural/bundled fallbacks offline.

**2026-12-27 review** · The [engine master plan](../gdd/GAME_ENGINE_MASTER_PLAN.md) records current consumers, limits and migration order. The GB rows describe historical scope. Apply the following evidence corrections.

---

## Phased Execution Roadmap (`GB-1` → `GB-6`)

| Phase | Deliverable | Target Files | Status |
| :---: | :--- | :--- | :---: |
| **`GB-1`** | **Android `AssetSync`** downloads media, checks byte counts, loads assets independently in parallel, isolates per-asset failures, registers each successful override, caches the manifest only when every asset succeeds and starts on all non-web Android builds. SHA-256 comparison, persistent downloaded media and atomic activation are `Pending` (R-21). | `lib/engine/asset_sync.dart`, `lib/engine/world_art_assets.dart`, `test/asset_sync_test.dart` | `Unit-Tested` |
| **`GB-2`** | **In-Builder Auto BG Remover + WebP Optimizer + Style Lock:** Drop any AI-generated image into `Assets`, click **Remove White BG** or **Remove Black BG** (edge flood-fill + anti-aliased fringe feathering), resize/convert to **WebP** right in the browser before uploading to GitHub, and auto-prepend the master dark-fantasy style lock to every prompt. | `tool/world_editor/studio.js`, `index.html`, `editor.css`, `.publish/Shadow-Gates/docs/*` | `Implemented` |
| **`GB-3`** | **4-Layer Map Atmosphere & Weather System:** Live-editable per-map weather (`mana_motes`, `snow`, `embers`, `spores`, `crimson_ash`), ambient fog tint, vignette, and lantern glow intensity in the Builder + `OverworldRenderer` / `DungeonPainter`. | `tool/world_editor/*`, `lib/engine/overworld_renderer.dart`, `lib/engine/dungeon_painter.dart` | `Unit-Tested` |
| **`GB-4`** | **Slots and publishing allowlist** exist. Non-web Android builds (debug/profile/release) refresh maps, assets, catalog and locale separately; Settings shows map revision/status and Apply in all builds while debug import remains. A single channel index is `Planned`. | `.publish/Shadow-Gates/.gitignore`, `tool/world_editor/studio.js`, `lib/main.dart`, `lib/ui/settings_panel.dart` | `Unit-Tested` |
| **`GB-5`** | **Runtime Sprite-Sheet & VFX Playback:** Play attached `idle`/`walk`/`attack`/`dash`/`hit`/`death` actor sheets and 8 VFX sheets inside `ProceduralRig` & `DungeonPainter` with instant procedural fallback. | `lib/engine/procedural_rig.dart`, `lib/engine/dungeon_painter.dart`, `lib/engine/world_art_assets.dart` | `Unit-Tested` |
| **`GB-6`** | **Full Catalog Tabs (Loot/Economy/Skills/AR-EN) + GitHub Actions Validator:** Edit drop odds (`100%` guard), `+30` enhance curve, Forge, 10-rank skills, and AR/EN strings in Builder; auto-validate pushes on GitHub. | `tool/world_editor/*`, `tool/validate_content.dart`, `.publish/Shadow-Gates/.github/workflows/validate.yml` | `Source-Verified` |

---

## Core Quality & Security Guardrails · Target state
- **Zero-trust remote content:** Strict HTTPS, approved host (`raw.githubusercontent.com`), no redirects, size caps (`128 KiB` manifest, `4 MiB` per file), extension allowlist, and SHA-256 verification before activating any asset.
- **No broken offline play:** Last valid cached revision and bundled assets always win if offline, interrupted, or corrupt.
- **Android-first performance:** Prefer WebP alpha assets, lazy per-biome decoding, and `RepaintBoundary` layer isolation for locked mobile frame times.
- **Save isolation:** Remote content never touches player save files or credentials.
