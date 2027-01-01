# Shadow Gates — Task-Scoped Agent Skills Router

Read this tiny router before opening large docs. Open **only** the skill matching your current task to keep sessions fast, accurate, and aligned across Codex, Gemini, DeepSeek, and Antigravity.

| Task | Skill | Primary Files |
| :--- | :--- | :--- |
| Add/edit a Builder feature, preset, map rule, or validator | [builder-feature.md](builder-feature.md) | `tool/world_editor/`, `lib/core/models/`, `tool/validate_content.dart` |
| Author or tune a combat/skill/Gate VFX Effect Tree | [vfx-tree.md](vfx-tree.md) | `lib/core/models/vfx_effect_tree.dart`, `lib/engine/vfx_tree_executor.dart` |
| Prepare, validate, or upload images/sprites/WAV audio | [asset-qa.md](asset-qa.md) | `tool/qa_asset.py`, `content/assets/manifest.json` |
| Rehearse P6 Android build/upgrade/offline/rollback checks | [android-acceptance.md](android-acceptance.md) | `audit/P6_ACCEPTANCE_RUBRIC.md`, `build/campaign/` |

## Standing Rules (Always Active)
- **Android mobile only** (`sensorLandscape`, Flutter `CustomPainter` + sprite/shader layers).
- **Arabic RTL default** + live **English LTR** toggle for every visible string.
- **No silent paid API calls** and **no unapproved engine switches**.
- **User runs `publish_github.bat`** for public releases unless explicitly authorized otherwise.
- Full rulebook & live state: [AGENTS.md](../AGENTS.md) · [COMPASS.md](../gdd/COMPASS.md) · [task.md](../task.md).
