# Shadow Gates · Game Engine Implementation Tracker

**Next critical task** · Verify the build 16 toolchain and run the isolated Android acceptance sequence when an authorized device is connected. Local work now exercises authored content across all nine phases. See the acceptance gaps below before closing any milestone.

**Ready for another model** · Use the [roadmap verification notes](audit/BUILDER_PIPELINE_REVIEW.md#roadmap-verification--2026-12-30) and the [device acceptance sequence](audit/BUILDER_PIPELINE_REVIEW.md#wav-staging-and-offline-recovery).

**Progress** · 9/26 tasks · M0 and M1 `Unit-Tested` locally · 2/10 milestones closed at local acceptance. Hosted Builder at `6256794`. Android debug baseline `1.0.14+15`. Device checks are `Pending`. [Master plan](gdd/GAME_ENGINE_MASTER_PLAN.md) · [Project rules](AGENTS.md) · [Risk register](audit/TECHNICAL_RISKS.md)

## Builder completion roadmap

| Phase | Local checkpoint | Acceptance still open |
| --- | --- | --- |
| 1 | `Unit-Tested` · Draft recovery, conflicted uploads, export and lost-response retry. | Verify the updated hosted Builder after rollout. |
| 2 | `Unit-Tested` · Pinned dev snapshots and offline cache recovery. | A → B → A, interrupted WAV/image download and cold restart on Android. Durable Studio document and staged media recovery. |
| 3 | `Unit-Tested` · Three-axis prop placement, four-way actors and all built-in HUD/VFX slot bindings. | Device art and alignment sweep, template inheritance and retirement through the Builder. |
| 4 | `Unit-Tested` · Map CRUD, multiple gate destinations, named spawns, bilingual landmarks and opt-in zones. | Third-map round trip on Android, large-world chunks and route validation on the hosted feed. |
| 5 | `Unit-Tested` · NPC clues, Gate and Tower opt-in, prefab behaviors, wave queues and boss stages. | Physical playthrough and procedural authoring beyond registered encounter behaviors. |
| 6 | `Unit-Tested` · Custom definitions bind four existing combat actions. Forge slot, key cost, equip and respec survive rollback. | General class trees, equipment definitions and new action behaviors. |
| 7 | `Unit-Tested` · Localized one-time dialogues, prerequisite quests and exclusive reward choices. | General event actions, authorable achievements and Codex entries. |
| 8 | `Implemented` · Safe secondary-action ordering and replaceable HUD visuals. | Device readability, free positioning and additional accessibility controls. |
| 9 | `Pending` · Android debug acceptance in progress. ADB reported zero devices. | Android offline, upgrade, rollback and performance. Production signing is `Blocked` under R-08. |

| Order | Work | Acceptance |
| --- | --- | --- |
| 1 · `Unit-Tested` locally | Protect current exports and publishes. The local Builder keeps new spawns and gate links on preview maps. Legacy extra spawns and door tables stay in the draft until explicitly removed. | Simulated publish after preview editing, fresh reopen, blocked legacy delivery, undo, redo and retry after a lost response passed. Hosted rollout is `Pending`. |
| 2 | Finish M2.2–M2.4. Activate one validated map, art, catalog, locale and engine snapshot. Store downloaded files for offline startup. Show draft, published and active device revisions. | Interrupt the second asset, relaunch offline and verify the last complete world and art load together. Run A → B → A on an authorized Android device. |
| 3 | Finish M3 and M4. Wire reusable asset definitions to placements. Define a versioned map and route format for a compatible APK and channel. Add stable IDs, safe arrivals, one route per gate, reference-aware delete, persistent drafts and minimaps. | Add a named spawn and replace a gate link. Test undo, reopen, merge and retry after a lost response. Create a third map, publish to the isolated channel, travel there and back, and repeat after relaunch. Keep older APKs on compatible content. |
| 4 | Finish M5–M6. Connect actor variants, wave compositions, boss phases, skills and rewards through registered gameplay behaviors. | Author a new encounter and skill, run it with a fixed seed, and verify completion, loot and save compatibility. |
| 5 | Finish M7–M9. Connect story and quest drafts, finish HUD bindings and run Android acceptance. | Complete a localized quest, replay its event without duplicating rewards, verify phone and tablet touch layouts, then test update and rollback. |

### Remaining checks by dependency

- **M2 · Sync and editor recovery** · Validate the exact package before promotion. Keep activation ordered during overlapping downloads. Recover staged media and Studio drafts against their loaded revisions. Make one publish action per document, identify the target APK and label preview-only controls in Arabic and English. Roll back by issuing a higher revision of the last complete snapshot.
- **M3 · Assets** · After M2, verify build 12's tilt and four-way artwork in the game. Track each of the 14 HUD and six VFX preview slots through a real consumer. Check equipment variants, pivots, collision alignment and fallback after replacing or retiring a template. Keep the last verified media available offline.
- **M4 · Maps** · After M3, test creation, duplication, rename, deletion and restore. Reject broken references, overlapping duplicate routes, invalid radii and fully blocked arrivals. Check minimap, camera, off-map portals and instance returns. Connect no-combat, trigger and spawn zones to their respective runtime handlers before enabling those behaviors. Roll back to the two-map fixture through a higher compatible revision.
- **M5–M6 · Combat and balance** · After M4, connect prefab behavior, enemy type, custom skills, waves and boss phases. Reconcile Monarch Will with the actual slot rule. Test old saves and downgrades with earned ranks, gear and currencies preserved.
- **M7–M9 · Story, HUD and release** · After M6, verify repeat-safe events and reward receipts, Arabic and English layouts at 844×390 and 1280×720, install-over-existing-save, offline restart and rollback. Keep the previous compatible data available. An APK correction needs a higher version code and matching signer.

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
| [ ] | M2.2 | GPT | M2.1 | `Unit-Tested` for pinned startup, images, [WAV staging](lib/engine/dev_bundle_sync.dart) and [disk recovery](lib/engine/content_snapshot_store.dart). An interrupted download or failed decoder keeps the last working snapshot available. Android hardware acceptance is `Pending`. R-11, R-21. |
| [ ] | M2.3 | Any model | M2.1 | `Unit-Tested` locally; hosted revision 1 and Builder are `Source-Verified` · All ten bundle files matched their published sizes and SHA-256 digests. Content validation and Pages Actions passed. Main has no branch protection, so the milestone remains open. |
| [ ] | M2.4 | Any model → GPT review | M2.2, M2.3 | Verify A → B → A, late-update deferral and offline restart with one compatible APK on an authorized Android device. Use an isolated development channel. Log bundle IDs and preserve the live map. |

## M3–M9 · Extend authoring after synchronization works

| Done | ID | Model | After | Task and acceptance |
| --- | --- | --- | --- | --- |
| [ ] | M3.1 | GPT | M2 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Added pure-Dart `TemplateRegistry`, `TemplateDef`, and `TemplateInstance` (`lib/core/models/template_registry.dart`) with inheritance resolution, cycle/unknown checks, override preservation on base edits, and non-breaking retirement (`replacedBy`). Verified in `test/template_registry_test.dart` (**3/3 passed**). |
| [ ] | M3.2 | Any model | M3.1 | `Unit-Tested` locally for [library actions](audit/BUILDER_ASSET_REVIEW.md#asset-library), categories, duplicate, removal and fallback. Template replacement, hitbox attachment and offline device acceptance remain `Pending`. |
| [ ] | M4.1 | GPT | M3 | `Implemented` + `Unit-Tested` *(pending GPT review)* · Added `MapLinkContract` (`lib/core/models/map_link_contract.dart`) validating two-way travel doors, missing target maps/spawns, and walkable arrival points against `test/fixtures/engine/world.json`. |
| [ ] | M4.2 | Any model | M4.1 | `Unit-Tested` · Independent gates and spawns, same-map links, cross-map travel, custom maps, draft recovery, duplication and bilingual display names. Hosted duplication, hosted renaming and device checks remain `Pending`. [Evidence](audit/BUILDER_PIPELINE_REVIEW.md#map-names--2026-12-29) |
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
| Task and state | 2026-12-30 · Local landmarks, NPC zones, Gate and Tower encounters, bound skills, economy, quest choices and HUD presets. [Acceptance](audit/BUILDER_PIPELINE_REVIEW.md#roadmap-verification--2026-12-30) |
| Game source | `main` based on `6256794` with local engine, runtime, Builder and documentation edits. The user runs `publish_github.bat` for public releases. |
| Delivery checkout | GitHub `main` baseline `6256794`, world 74, manifest 53. Local delivery content trees match that baseline. |
| Local Android APK | Build 16 is required for authored content introduced in this pass. Debug build verification `Pending`. |
| GitHub release | [v1.0.14](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.14), build 15, is latest. |
| Observed Android revision | `Pending` for installation, active content and playback. ADB listed zero connected devices. |
| Evidence | `Unit-Tested` · 52 Builder tests, 12 focused engine tests and 33 local game/delivery parity cases. Capability metadata and world 74/manifest 53 validated. GitHub Actions for these changes `Pending`. |
| Decision or blocker | The GitHub `main` branch has no protection rule. Reviewed promotion uses a lease, but other writers can bypass it. The default APK is a debug build and production signing remains `Blocked` under R-08. |
| Exact next action | Verify a build 16 APK and the updated hosted Builder after release. On an authorized device load an isolated bundle, use both quest branches on separate profiles, check travel, test interrupted download/restart, and roll back through a higher revision. |
| Safe work for another model | Run `dart test/dev_promotion_check.dart` against disposable Git refs. After authorized rollout, compare hosted Pages files and check phone revisions using the active report. Public promotion and phone installation require explicit authorization. |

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
| 2026-12-28 | Orientation and facing | `Unit-Tested` · Added prop tilt, turn and actor facing across the Builder and Android source. | Directional artwork and build 12 verification `Pending` |
| 2026-12-28 | Builder pipelines and GitHub helper | `Unit-Tested` · [Route failures, coverage and retry evidence](audit/BUILDER_PIPELINE_REVIEW.md). Corrected batch parsing and Windows tool invocation. | Two-map round trip, M2.2 and build 12 verification `Pending` |
| 2026-12-28 | Map delivery protection | `Unit-Tested` · 34 Builder tests and 23 focused Flutter tests passed. Added a [completion roadmap](#builder-completion-roadmap), local legacy draft recovery and isolated preview edits. | Hosted rollout, M2.2 and playable additional maps remain `Pending` |
| 2026-12-28 | M2.2 disk cache | `Unit-Tested` · 30 focused Flutter tests and scoped Dart analysis passed. Verified offline reads, interrupted media download, corrupt-slot fallback, downgrade and immutable bytes. Internal storage change. | Bundle consumer validation, Android startup and device checks `Pending` |
| 2026-12-28 | M2.2 dev startup | `Unit-Tested` · Opt-in image bundles, gameplay and locale overrides, delayed activation, invalid image/catalog fallback and bilingual Settings passed. Compiled the Android debug host. | M2.3 producer, staged audio and authorized device tests |
| 2026-12-29 | M2.3 local staging | `Unit-Tested` · [Dev revision 1 and Pages](audit/BUILDER_PIPELINE_REVIEW.md#local-packaging--29-december-2026) passed Git byte checks. Competing writers, interrupted updates, offline startup and higher-revision rollback passed locally. | Protected promotion, revision displays and hosted acceptance |
| 2026-12-29 | M2.3 reviewed promotion | `Unit-Tested` · Approved-tree promotion, stale job rejection, retry and draft → published → Android comparison passed locally. | M2.2 audio staging, authorized hosted checks and M2.4 |
| 2026-12-29 | M2.2 WAV staging | `Unit-Tested` · Six cues round-trip through packaging, simulated SoundPool staging, rollback and offline startup. Repeated refreshes preserve the startup slot. 64 Flutter, 36 Builder and 19 parity cases passed. | M2.2 device acceptance, M2.3 hosted rollout and M2.4 Android tests `Pending`. |
| 2026-12-29 | M2 development APK | `Build-Verified` · Flutter analysis clean, 425/425 tests passed. Debug build 12 contains the new native loader and six matching WAVs. | ADB listed zero devices. Authorized hosted and device checks `Pending`. |
| 2026-12-29 | M2 publication candidate | `Source-Verified` · Prepared an isolated Builder and dev-content candidate from delivery `770171a`. Commit `b094fb5` has tree `88bc0a4f3650299bd654127adfefe4e57a858a7a`. | GitHub authentication failed because the saved token is invalid. Push and hosted verification `Pending`. |
| 2026-12-29 | M2.3 hosted rollout and build 12 | `Build-Verified` · Published Builder, dev revision 1 and standard APK v1.0.11. Exact raw bundle bytes matched, Pages served studio.js v19, content and Pages Actions passed, and GitHub Release asset digests matched. GitHub main has no protection rule. | Android playback, offline restart and rollback checks `Pending`. |
| 2026-12-29 | M3.2 asset library | `Unit-Tested` · [Library and map backgrounds](audit/BUILDER_ASSET_REVIEW.md#asset-library) in `tool/world_editor/{studio.js,index.html,editor.css}`, `test/studio_publish_test.cjs` and `test/asset_sync_test.dart`. 43 Builder, 50 Flutter and 23 delivery cases passed. | Hosted and Android acceptance `Pending`. |
| 2026-12-29 | M4.2 | `Unit-Tested` · 45 Builder and 18 focused Flutter tests passed including duplication, simulated publishing, collision and two-way travel. [Evidence](audit/BUILDER_PIPELINE_REVIEW.md#map-duplication--2026-12-29) | Map renaming and Android device acceptance |
| 2026-12-29 | M4.2 | `Unit-Tested` · 48 Builder and 41 focused Flutter tests passed for bilingual names, travel, offline recovery and reset. [Evidence](audit/BUILDER_PIPELINE_REVIEW.md#map-names--2026-12-29) | Custom map camera, minimap markers, instance returns and Android acceptance |
| 2026-12-29 | M4.2 | `Unit-Tested` · 48 Builder and 65 Flutter tests passed. Fixed lost discoveries on quick return. [Evidence](audit/BUILDER_PIPELINE_REVIEW.md#custom-map-returns) | Custom landmarks, hosted rollout and Android acceptance |
