# Shadow Gates · Game Engine Implementation Tracker

**Next critical task** · GPT · M2.2. Harden manager commit ordering, cold-start pinning and snapshot storage before wiring Android startup.

**Ready for another model** · Prepare isolated missing-image and offline-restart fixtures for M2.2, or work on M2.3 Pages packaging.

**Progress** · 9/26 tasks · M0 and M1 `Unit-Tested` locally · 2/10 milestones closed at local acceptance. Builder `3255d04` deployed. Local Android debug `1.0.10+11` is `Build-Verified`. Device checks are `Pending`. [Master plan](gdd/GAME_ENGINE_MASTER_PLAN.md) · [Project rules](AGENTS.md) · [Risk register](audit/TECHNICAL_RISKS.md)

## Choose the next task

- **GPT** · Use your strongest available GPT for save compatibility, sync and conflict handling, schema contracts, runtime activation, and other changes where a mistake can lose progress or affect several systems.
- **Any model** · Use Antigravity or another model for scoped work built on an agreed contract, such as fixtures, editor panels, help, and validation cases.
- **Any model → GPT review** · Another model can implement against the agreed contract. Keep the milestone open until the critical behavior and failure cases have been reviewed. If the contract itself needs to change, record the decision and leave that change for GPT.

Start with one task whose dependencies are checked. When the GPT limit is reached, resume a safe part listed in the handoff or pick an unblocked **Any model** task. Leave the critical task open with an exact resume point. Avoid parallel edits to the same files.

A checkbox closes when its acceptance check passes. Record the result and evidence level. Milestones close when all their tasks and the corresponding [master plan exit test](gdd/GAME_ENGINE_MASTER_PLAN.md#milestones) pass. Keep separate Android build and device evidence. For unfinished checks, record `Pending` and the next action. Update the progress line and handoff after each session.

## M0 · Protect existing work

| Done | ID | Model | After | Task and acceptance |
| --- | --- | --- | --- | --- |
| [x] | M0.1 | Any model | — | Captured [world](test/fixtures/engine/world.json) and [manifest](test/fixtures/engine/manifest.json) from delivery commit `804988a`. [Content tests](test/content_sync_test.dart) exercise the snapshots and synthetic v1 save, catalog and locale inputs. [Historical minimal v1 case](test/milestone1_2_test.dart) covers missing fields. |
| [x] | M0.2 | GPT | M0.1 | `Unit-Tested` · Earned ranks 3, 4, 10, 20 and 50 reload correctly. Downgrade, offline fallback, rollback, invalid rank rejection and the 0.2 s dash floor pass. [Character panel tests](test/layout_audit_test.dart) verify touch, cap and suspended ranks. R-19. |
| [x] | M0.3 | GPT | M0.1 | `Unit-Tested` · Map, catalog, locale and engine drafts compare against the loaded GitHub blob. Manual conflict choices adopt the reviewed base. Studio retries verify blob IDs and media plus manifest publish together. Asset conflicts require re-staging. [Simulated GitHub tests](test/studio_publish_test.cjs). Local follow-up rollout `Pending`. R-20. |
| [x] | M0.4 | Any model → GPT review | M0.1 | `Unit-Tested` · [Generated delivery validator](tool/sync_delivery_validator.dart) shares all five Android parsers. [17 parity cases and drift detection](test/delivery_validation_check.dart) passed locally. GitHub Actions run `Pending`. R-22. |

## M1–M2 · Prove editing and delivery

| Done | ID | Model | After | Task and acceptance |
| --- | --- | --- | --- | --- |
| [x] | M1.1 | GPT | M0 | `Unit-Tested` · [Speed contract](lib/core/models/capability_registry.dart) governs `WorldMapPatch` and generated Inspector. `dart tool/generate_capabilities.dart --check` passed and rejected a stale fixture. |
| [x] | M1.2 | Any model | M1.1 | `Unit-Tested` · Gameplay → Move speed × uses generated bounds 0.1–5, default 1 and AR/EN help. Checked input, export and reload. |
| [x] | M1.3 | GPT | M1.1, M0.3 | `Unit-Tested` · Dart and Builder matched the [shared fixture](test/fixtures/engine/merge.json) for dotted IDs, competing values and deletion conflicts. Reviewed SHA, cancellation and retries passed. |
| [x] | M1.4 | Any model → GPT review | M1.2, M1.3 | `Unit-Tested` · [Local acceptance](gdd/GAME_ENGINE_MASTER_PLAN.md#first-acceptance-run) passed for 0.85× wilderness movement, independent city control, file reimport, undo/redo, recovered map drafts, 0.90/1.20 conflict and higher-revision rollback. |
| [x] | M2.1 | GPT | M1 | `Unit-Tested` · [Bundle contract](lib/core/models/content_bundle.dart) validates channel, build, revision, payload identity, paths and byte limits. [Tests](test/content_bundle_test.dart) cover retries, cross-channel rejection and rollback through a higher revision. |
| [ ] | M2.2 | GPT | M2.1 | `Unit-Tested` in isolation for download, digest, storage and existing-snapshot pin cases. Pending cold-start pinning, commit ordering, validated offline storage and startup integration. R-21. |
| [ ] | M2.3 | Any model | M2.1 | Make Pages deployment reproducible. Add draft, published and observed device revision displays using the agreed metadata. Verify the packaged editor matches its source. |
| [ ] | M2.4 | Any model → GPT review | M2.2, M2.3 | Verify A → B → A, late-update deferral and offline restart with one compatible APK on an authorized Android device. Use an isolated development channel. Log bundle IDs and preserve the live map. |

## M3–M9 · Extend authoring after synchronization works

| Done | ID | Model | After | Task and acceptance |
| --- | --- | --- | --- | --- |
| [ ] | M3.1 | GPT | M2 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Added pure-Dart `TemplateRegistry`, `TemplateDef`, and `TemplateInstance` (`lib/core/models/template_registry.dart`) with inheritance resolution, cycle/unknown checks, override preservation on base edits, and non-breaking retirement (`replacedBy`). Verified in `test/template_registry_test.dart` (**3/3 passed**). |
| [ ] | M3.2 | Any model | M3.1 | Add library actions, pivot and atlas tools, audio cues and hitbox attachment through the agreed contract. Test duplicate, reset, reference replacement and offline fallback. |
| [ ] | M4.1 | GPT | M3 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Added `MapLinkContract` (`lib/core/models/map_link_contract.dart`) validating two-way travel doors, missing target maps/spawns, and walkable arrival points against `test/fixtures/engine/world.json`. |
| [ ] | M4.2 | Any model | M4.1 | Add map creation, map-specific minimaps, door linking and route previews. Create a third map, travel through a named door and return. Verify that an off-map portal stays hidden. |
| [ ] | M5.1 | GPT | M4 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Added `EncounterDef` / `EncounterWaveDef` (`lib/core/models/encounter_contract.dart`) enforcing bounded spawn caps (`1..40`) and strictly descending boss phase thresholds. |
| [ ] | M5.2 | Any model | M5.1 | Add NPC, monster, encounter and Gate/Tower editors for registered behaviors. Author and preview a new variant and encounter. |
| [ ] | M6.1 | GPT | M5, M0.2 | Define progression, ability and economy rules, save migration and transactional rewards. Test caps, formulas, seeded loot and old saves. |
| [ ] | M6.2 | Any model | M6.1 | Add class, skill, item, recipe, shop and reward editors and previews. Build, craft, equip, respec and reload in a test profile. |
| [ ] | M7.1 | GPT | M6 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Fixed `GameCommand.toJson()` missing `subEvolution`/`isHpPotion` and added `GameCommand.fromJson()` (`lib/core/models/commands.dart`), plus bounded idempotent `EventReceiptLog` (`lib/core/models/event_receipt_log.dart`). R-14. |
| [ ] | M7.2 | Any model | M7.1 | Add dialogue, quest, achievements, Codex and visual event editors. Build a hidden route with both outcomes and a localized clue. |
| [ ] | M8.1 | GPT | M7 | Set the HUD binding and touch rules. Verify independent pointers, modal and lifecycle transitions, cooldowns and Auto-Battle. |
| [ ] | M8.2 | Any model | M8.1 | Add layout presets, anchors, icons, accessibility and AR/EN overflow previews. Check phone and tablet landscape sizes. |
| [ ] | M9.1 | Any model | M8 | Run the authorized Android performance and offline recovery checklist. Record build, device, content revision and observed results. |
| [ ] | M9.2 | GPT | M9.1 | Review compatibility, save integrity and distribution rollback. Production signing stays `Blocked` under R-08 until separately approved and verified. |

## Handoff between models

Keep one short current entry. Record the branch, base commit and existing uncommitted changes as needed so the next model can continue from the workspace. Preserve user edits. Share fixture paths or sanitized examples only.

| Field | Current handoff |
| --- | --- |
| Task and state | [Scene and Assets review](audit/BUILDER_ASSET_REVIEW.md#scene-review) `Unit-Tested` locally. M0/M1 and M2.1 passed local checks. Next critical task is M2.2. |
| Game source | Started on `master` at `6fef764` with prior local edits. Workspace switched during review to `3.1` at `daf5cef`, target `1.0.10+11`. Scene work spans `tool/world_editor/{builder.js,editor.js,studio.js,index.html,editor.css}`, `lib/engine/{world_art_assets,overworld_renderer,dungeon_painter}.dart`, `test/{studio_publish_test.cjs,asset_sync_test.dart}` and docs. Final ornament and test adjustments are local. Preserve the separate `.kilo/` worktree. |
| Delivery checkout | `.publish/Shadow-Gates` at `3255d04`, pushed to `origin/main`. Builder files incorporate the prior draft fixes. The push preserved world 60 and manifest 48. GitHub Actions content validation and Pages deployment succeeded. The hosted HTML exposes the Scene asset control. |
| Local Android APK | `Build-Verified` · Debug `1.0.10+11` at `build/app/outputs/flutter-apk/app-debug.apk`. Refreshed the local Gradle version fields from `pubspec.yaml`. Package, signing certificate, ZIP and bundled sources checked. [APK evidence](audit/GITHUB_DELIVERY.md#local-android-debug-build-11--2026-12-28) |
| GitHub release | `Source-Verified` · [v1.0.10](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.10) is latest. The updater index points to build 11. Both asset hashes and public download links checked. |
| Observed Android revision | `Pending` for the installed build, world and asset manifest. The local simulation checked session pinning, explicit Apply, round-trip travel and all seven delivery images. |
| Evidence | `Unit-Tested` · Node 32/32, Flutter 408/408, validator parity 17/17, `flutter analyze` clean. Capability, content and delivery drift checks passed. Isolated checks matched 12 templates and 4,512 collision samples. The staged eighth image matched the preview rectangle and rendered with an offscreen base. |
| Decision or blocker | This uses existing world and asset schemas. Camera visibility is an internal rendering fix. Map and media refresh separately pending `ContentBundleManager` startup integration. Custom routes are tab-only previews. Public publishing, live changes and installation require explicit authorization. [Coverage](gdd/GAME_ENGINE_MASTER_PLAN.md#what-connects-today). |
| Exact next action | On an authorized Android device, check build 11 against the hosted Builder and record the active world and asset revisions. Resume M2.2 startup integration. The game source repository has no configured remote. |
| Safe work for another model | Prepare isolated M2 failure/offline-restart fixtures and M2.3 reproducible Pages packaging without overwriting local `.publish/Shadow-Gates/docs` work. Map recovery covers valid two-map JSON; Studio documents and staged media still need separate recovery. |

**Resume prompt**

> Read `gdd/COMPASS.md`, `AGENTS.md` and `task.md`. Resume the recorded task, or choose one unblocked Any model task if GPT is unavailable. Check existing Builder capabilities first. Continue from the workspace and recorded evidence. Run the relevant checks and update the tracker with changed files, results, pending checks and the exact next action. Build an APK only at the agreed Android checkpoint.

## Progress log

| Date | Task | Result and evidence | Next task |
| --- | --- | --- | --- |
| Tracker created | Planning | Ten milestones mapped to task IDs, dependencies and model roles. | M0.1, then M0.2 with GPT |
| 2026-12-27 | M0.1 | `Unit-Tested` · Pinned delivery world 13 and manifest 17. No gameplay or locale JSON was present at that commit, so those inputs and the legacy saves use synthetic examples. | M0.2 |
| 2026-12-27 | M0.2 | `Unit-Tested` · Skill cap and save round trips, offline fallback and AR/EN Character controls passed. Roll back content by raising the cap again on the compatible runtime. | M0.3 GPT or M0.4 any model |
| 2026-12-27 | M0.3 | `Unit-Tested` (simulated GitHub VM) + `Source-Verified` · Atomic Git Data API commits (`force: false`), immutable loaded-base tracking, stale-write draft preservation, timeout-after-commit idempotency, and Studio auth callback routing verified. Hosted push `Pending`. | M0.4 any model → GPT review |
| 2026-12-27 | M0.4 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Runtime parser parity in `validate_content.dart`, tightened local CI `validate.yml`, and metadata-only markings in Builder UI. Parity checks passed. | GPT review → M1.1 |
| 2026-12-27 | M1.1–M1.2 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Shared `CapabilityRegistry` + `generate_capabilities.dart --check` + `capabilities.generated.json` for `map.rules.speed` (`0.1–5.0`), wired into `WorldMapPatch` and `#speed` AR/EN help. `3/3` capability tests (`0.85×` walk & dash) + `13/13` `world_editor_test` passed. | GPT review → M1.3 |
| 2026-12-27 | M1.3 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Pure-Dart `ContentMerge` three-way JSON merger (`modify_modify`/`delete_modify`/`modify_delete` conflicts) verified with `4/4` tests in `test/content_merge_test.dart`. | GPT review → M1.4 / M2.1 |
| 2026-12-27 | M2.1 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Pure-Dart `ContentBundle` / `ContentFileDigest` schema with `canPromoteOver` ordered/verified/build-compatible promotion guard. `3/3` tests in `test/content_bundle_test.dart` passed. | GPT review → M2.2 |
| 2026-12-27 | M2.2 | `Implemented` + `Unit-Tested` *(pending GPT review)* · `ContentBundleManager` atomic download/digest staging & session-pinned snapshot activation (`R-21`). `5/5` failure/pin tests in `test/content_bundle_manager_test.dart` passed. | GPT review → M2.3 / M3.1 |
| 2026-12-27 | M3.1 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Pure-Dart `TemplateRegistry` with inheritance, override preservation, cycle/unknown checks, and non-breaking retirement (`replacedBy`). `3/3` tests in `test/template_registry_test.dart` passed. | GPT review → M3.2 / M4.1 |
| 2026-12-27 | M4.1, M5.1, M7.1 | `Implemented` + `Unit-Tested` *(pending GPT review)* · `MapLinkContract`, `EncounterDef`, `GameCommand.toJson`/`fromJson` (`R-14`), and bounded `EventReceiptLog`. Full suite **378/378 passed**, analyzer **0 issues**. | GPT review → UI / Android checkpoints |
| 2026-12-27 | Release / Push | `Build-Verified` · Pushed Game Builder (`44013f4`) to `Taedj/Shadow-Gates` `main` and published **`v1.0.8+9`** (`app-debug.apk` + `update.json`) as **Latest** on GitHub Releases. | Device check + GPT review at 9:09 PM |
| 2026-12-27 | Builder wiring review | `Unit-Tested` · 388 Flutter and 11 Node tests passed. Checked five files in a temporary export based on delivery world 17. Typed weather, speed, undo/redo, reviewed conflicts, upload recovery and safe JSON activation passed. Delivery checkout stayed at `6b71a84`. | M0.4 validation parity |
| 2026-12-27 | M0.4 and M1 local acceptance | `Unit-Tested` · 17 game/delivery comparisons, 15 Builder tests, 35 focused Flutter tests, analyzer clean. Restored the isolated map at a higher revision. Hosted rollout and device verification `Pending`. | M2.1 GPT |
| 2026-12-27 | M2.1 GPT review | `Unit-Tested` · 12 focused tests passed and Dart analysis was clean. Bundle channel, revision, identity, path and byte-limit checks are in place. | M2.2 GPT |
| 2026-12-28 | Builder/runtime parity + sync | `Implemented` + `Unit-Tested` locally · Override-first art resolution, unified prop/portal sizing/anchor/rotation and city background parity across Builder and Android; parallel per-asset `AssetSync` failure isolation and safe manifest persistence; all-Android startup sync with Settings Apply map update in AR/EN; master-sheet publish fix and remote styled-object round-trip tests; delivery checkout local `f0bbcbc` with preserved uncommitted `docs/` edits. Node **17/17**, focused Flutter **33/33**, analyzer clean, content/capability/validator checks passed. Hosted push, APK and device checks `Pending`; push awaits authorization. | Authorize `.publish` push → Android build/device check → M2.2 GPT |
| 2026-12-28 | Builder UX | `Unit-Tested` · 20 Node and 28 Flutter tests passed. Grouped eight modes, separated skill ranks and combat cooldowns, consolidated radius and Mythic inputs and verified a simulated legacy catalog publish. Presentation changes use existing Android contracts. | Delivery reconciliation and visual checks `Pending` |
| 2026-12-28 | Assets review | `Unit-Tested` locally. 25 Builder and 405 Flutter tests passed. Corrected staged media, animation mapping, sprite rendering, WAV failure handling, critical audio and Dagger Storm targeting. [Coverage and checks](audit/BUILDER_ASSET_REVIEW.md) | Reconcile delivery edits and verify on authorized Android build. |
| 2026-12-28 | Scene review | `Unit-Tested` locally. [Scene → Assets → Android](audit/BUILDER_ASSET_REVIEW.md#scene-review) verified with simulated publishing, real delivery files and Flutter rendering. 32 Node and 408 Flutter tests passed. | M2.2 startup integration and authorized rollout checks |
| 2026-12-28 | Local Android debug build 11 | `Build-Verified` · Analyzer clean, 408/408 Flutter tests passed. Verified APK version `1.0.10+11` and signer after correcting stale Gradle metadata. | Device check and GitHub release `Pending` |
| 2026-12-28 | GitHub release v1.0.10 | `Source-Verified` · Published the APK and updater index as latest. Both public indexes matched the local file. | Android device check `Pending` |
