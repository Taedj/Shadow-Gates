# Shadow Gates — Local Asset Production System (2.5D)

> **Status:** Implemented (testing & publishing paused per directive).  
> **Architecture:** 100% free & local-first on Windows — Python 3.14 + Pillow + NumPy + OpenCV + SciPy. Zero mandatory paid APIs. Preserves the existing Flutter 2.5D engine and `content/assets/manifest.json` schema.

## Quick Start
1. Double-click `start_asset_studio.bat` (starts local backend on `http://127.0.0.1:8790`).
2. Open `tool/world_editor/index.html` (or hosted Builder after publishing) and click **Asset Studio / استوديو الأصول**.

## Backend Modules (`tool/asset_studio/`)
- `classifier.py` — 33-category taxonomy covering Characters/Creatures, Equipment/Inventory, Buildings/Architecture, Environment/Nature, Effects/VFX, and Maps/World Components. Natural-language EN/AR prompt parser, palette/material extraction, animation & direction recommendations (never forces 16 directions onto static assets).
- `image_ops.py` — Universal image loader (`png`, `jpg`, `jpeg`, `webp`, `bmp`, `gif`, `tif`, `tiff`), ZIP archive extractor, border-seeded background removal with edge feathering, alpha auto-crop, pivot-aligned normalization, distance-transform 2.5D ambient occlusion + directional key light + rim light + soft contact shadow, sprite-sheet row/column auto-detection, SHA-256 & perceptual `dhash`.
- `prompt_renderer.py` — Real local procedural dark-fantasy 2.5D sprite renderer (labeled `generator='local_procedural'`).
- `animator.py` — Frame-based animation synthesis (`idle`, `breathe`, `walk`, `run`, `attack`, `jump`, `fly`, `float`, `rotate`, `glow`, `pulse`, `fire`, `smoke`, `water`, `open_close`, `sway`), sprite-sheet assembler (Workflows A/B/C), and 16-direction (22.5°) turnaround sheet builder.
- `catalog.py` — Non-destructive registrar for `content/assets/manifest.json` (content-addressed `content/assets/files/<slot>.<sha256>.png`, never silently overwrites) plus sidecar `content/assets/production_catalog.json` (tags, favorites, versions, history, audit for missing/duplicate/unused assets & dependencies).
- `server.py` — Local HTTP API (`/api/health`, `/api/taxonomy`, `/api/classify`, `/api/generate`, `/api/import`, `/api/animate`, `/api/assemble_frames`, `/api/directions16`, `/api/register`, `/api/catalog`, `/api/audit`, `/api/favorite`).

## Builder Integration (`tool/world_editor/`)
- `asset_studio.js` — Integrated **Asset Studio / استوديو الأصول** modal with 5 tabs (**Prompt Generator**, **Universal Importer**, **Animation & Sheets**, **16-Direction**, **Catalog & Audit**), animated checkerboard preview, pivot crosshair, FPS/state selector, manifest registration, and PNG export.
- `index.html` — Adds `http://127.0.0.1:8790` to CSP `connect-src` and loads `asset_studio.js?v=1`.

## Dependencies & Commercial Licensing
All libraries are already installed locally on this machine — zero new paid packages:
- **Pillow 12.3.0** — HPND License (commercial-friendly)
- **NumPy 2.5.3** — BSD 3-Clause (commercial-friendly)
- **OpenCV (`cv2`) 5.0.0** — Apache 2.0 (commercial-friendly)
- **SciPy 1.18.1** — BSD 3-Clause (commercial-friendly)
- **Python 3.14.7** — PSF License (commercial-friendly)

## Honest Limitations
- Local prompt generation (`local_procedural`) produces stylized, shaded 2.5D sprites locally without external AI weights; photorealistic/AAA concept paintings or true back-side multi-angle skeletal turnarounds require either imported external artwork/3D source files (`.glb`/`.gltf`/`.fbx`/`.obj`/`.blend`) or an optional local/external generative model.
- `rembg` (neural segmentation) is not installed locally; background removal uses OpenCV border-seeded flood-fill + Gaussian edge feathering, which works best on solid/studio backgrounds.
- 3D source files (`.glb`/`.gltf`/`.fbx`/`.obj`/`.blend`) are accepted and tracked as reference metadata; headless 3D-to-2.5D multi-angle rendering requires Blender installed locally if desired later.
