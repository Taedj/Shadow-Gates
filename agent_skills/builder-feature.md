# Skill: Builder Feature & Content Parity

Use when adding or modifying any designer-facing control in `tool/world_editor/`.

## Checklist
1. **Check existing support first** in `tool/world_editor/capabilities.generated.json` and `lib/core/models/`.
2. **One authored definition:** reuse the same draft, stable IDs, selectors, validation, export, and runtime consumer.
3. **Preserve unknown fields & drafts:** never drop foreign keys on load/reopen or overwrite another author's blob without explicit conflict review.
4. **Localize in AR & EN:** every label, button, tooltip, and error needs Arabic (`dir="rtl"`) and English (`dir="ltr"`).
5. **Keep publishing explicit:** preview/shuffle buttons must stay read-only; never auto-publish.
6. **Cache-bust edited assets:** bump `?v=` on modified CSS/JS imports in `tool/world_editor/index.html`.
7. **Update manual & tests:** update `tool/world_editor/manual.html` and add a VM regression case in `test/studio_publish_test.cjs`.

## Required Verification
```powershell
node --check tool/world_editor/engine_studio.js
node --test test/studio_publish_test.cjs
dart tool/generate_capabilities.dart --check
dart tool/validate_content.dart .
dart tool/validate_content.dart test/fixtures/solo_campaign
```
If a shared parser/validator changed, run `dart tool/sync_delivery_validator.dart`, verify with `--check`, and run `dart test/delivery_validation_check.dart`.
