# Shadow Gates · Game Engine Implementation Tracker

**Next critical task** · P6 Android campaign acceptance. On authorized hardware upgrade private build 18 to 19 over a Webbed Cellar checkpoint. Record the active revisions, recovery, touch UX, pacing and performance. Rehearse the standard app upgrade on its own saved profile. [Acceptance steps](gdd/SOLO_CAMPAIGN_ROADMAP.md#offline-android-campaign)

**Solo campaign · P0–P5 Unit-Tested** · 6/7 pilot milestones. Six E–Red regression journeys pass without Tower floors. P6 includes 60 seeded timing runs and 14,000 Gate payouts. [Game and Builder roadmap](gdd/SOLO_CAMPAIGN_ROADMAP.md) · [Pilot measurements and long-form targets](gdd/SOLO_CAMPAIGNS_AND_PROGRESSION.md#pilot-measurements)

**Ready for another model** · Use the [roadmap verification notes](audit/BUILDER_PIPELINE_REVIEW.md#roadmap-verification--2026-12-30) and the [device acceptance sequence](audit/BUILDER_PIPELINE_REVIEW.md#wav-staging-and-offline-recovery).

**Progress** · 19/26 task checks passed locally · 2/10 engine milestones closed through their dependencies. Public build 19 and Pages were verified at `26bebb7`. Device checks are `Pending`. [Master plan](gdd/GAME_ENGINE_MASTER_PLAN.md) · [Project rules](AGENTS.md) · [Risk register](audit/TECHNICAL_RISKS.md)

## Builder completion roadmap

| Phase | Local checkpoint | Acceptance still open |
| --- | --- | --- |
| 1 | `Unit-Tested` · Draft recovery, conflicted uploads, export and lost-response retry. | Verify the updated hosted Builder after rollout. |
| 2 | `Unit-Tested` · Pinned dev snapshots, standard media cache, offline reopen, retry and per-tab Studio recovery. | Android A → B → A, WAV playback, interrupted download and cold restart. |
| 3 | `Unit-Tested` · Three-axis props, four-way actors, HUD/VFX bindings, shared hitboxes across placements, inheritance and retirement. | Verify art and collision alignment after asset replacement, removal and offline restart on Android. |
| 4 | `Unit-Tested` · Map CRUD, named spawns, portals, landmarks, terrain masks, prop culling and on-demand collision cells. | Hosted routes and duplication, third-map travel and cell boundaries on Android. Schema 6 uses debug import or a compatible dev bundle. |
| 5 | `Unit-Tested` · NPCs, timed entrances, three arena layouts, pinned waves, prefabs and boss stages. | Android playthrough, including timer closure, key costs and instance returns. |
| 6 | `Unit-Tested` · Named classes, unlock levels, attack bonuses, skill patterns, ranks, Forge designs, set defense, Shop costs and rollback. | Verify the existing-save upgrade, crafting and equipment on Android. |
| 7 | `Unit-Tested` · Dialogue, quests, achievements, Codex, shortcuts, one-time map and counter events with gold and key grants. | Android playthrough of both choices and interrupted reward recovery. |
| 8 | `Unit-Tested` · HUD themes, quick menu order, labels, draggable anchors and collision fallback at 844×390 and 1280×720 in Arabic and English. | Device touch, readability and insets. |
| 9 | `Build-Verified` · Public Android debug 19 and separate private campaign builds 18 and 19. | ADB reported zero devices. Upgrade, playback, offline recovery, rollback and performance are `Pending`. Production signing is `Blocked` under R-08. |

| Order | Work | Acceptance |
| --- | --- | --- |
| 1 · `Unit-Tested` locally | Protect exports and publishes. Schema 5 exports authored maps, spawns and doors. Legacy records stay in the draft until reviewed. | Simulated publish, reopen, blocked legacy delivery, undo, redo and lost-response retry passed. Hosted acceptance is `Pending`. |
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
| [x] | M3.1 | GPT | M2 | `Unit-Tested` · TemplateRegistry, inherited combat behavior, local stat overrides, retired parents, cycles and missing references. [Runtime](test/engine_sync_test.dart) · [Builder](test/studio_publish_test.cjs) |
| [ ] | M3.2 | Any model | M3.1 | `Unit-Tested` for [library actions](audit/BUILDER_ASSET_REVIEW.md#asset-library), replacement, categories, duplicate, deletion, fallback and linked hitbox propagation. Offline alignment on an authorized Android device is `Pending`. |
| [x] | M4.1 | GPT | M3 | `Unit-Tested` · [Published world validation](test/world_editor_test.dart) rejects missing targets, blocked arrivals and missing return paths. World 92 simulation reached Sahara and Shadow Forest and returned to their named city arrivals. |
| [ ] | M4.2 | Any model | M4.1 | `Unit-Tested` · Independent gates and spawns, same-map links, cross-map travel, custom maps, draft recovery, duplication and bilingual display names. Hosted duplication, hosted renaming and device checks remain `Pending`. [Evidence](audit/BUILDER_PIPELINE_REVIEW.md#map-names--2026-12-29) |
| [x] | M5.1 | GPT | M4 | `Unit-Tested` · Spawn caps, descending phase thresholds, queues, failed runs, retry, victory and Tower isolation passed. [Runtime](test/engine_sync_test.dart) |
| [x] | M5.2 | Any model | M5.1 | `Unit-Tested` · Builder authors NPCs, monster variants and Gate/Tower waves. [Fixture](test/fixtures/engine/encounter.json) pins arena seed 47. |
| [x] | M6.1 | GPT | M5, M0.2 | `Unit-Tested` · Skill caps, prerequisites, cooldowns, seeded drops, capacity rejection, old profiles and reward receipts passed. |
| [x] | M6.2 | Any model | M6.1 | `Unit-Tested` · [Named builds and set items](test/fixtures/engine/designs.json) passed class selection, Forge, equip, bonus removal and reactivation. AR/EN widget checks exercised class and item choices at both sizes. |
| [x] | M7.1 | GPT | M6 | `Unit-Tested` · [Command and receipt tests](test/engine_contracts_test.dart) cover sub-evolution, potion flags and bounded receipts. Permanent rewards use existing save sets. |
| [x] | M7.2 | Any model | M7.1 | `Unit-Tested` · Authored clues, achievements, Codex and quest rewards. Both outcomes of the hidden gate example survived reload. |
| [x] | M8.1 | GPT | M7 | `Unit-Tested` · [HUD tests](test/hud_design_system_test.dart) cover independent pointers, modals, lifecycle, cooldowns, collision fallback and Auto-Battle. |
| [x] | M8.2 | Any model | M8.1 | `Unit-Tested` · HUD preset, draggable controls, larger labels, AR/EN previews and icon bindings at phone and tablet sizes. Device readability `Pending`. |
| [ ] | M9.1 | Any model | M8 | Run the authorized Android performance and offline recovery checklist. Record build, device, content revision and observed results. |
| [ ] | M9.2 | GPT | M9.1 | Review compatibility, save integrity and distribution rollback. Production signing stays `Blocked` under R-08 until separately approved and verified. |

## Handoff between models

Keep one short current entry. Record the branch, base commit and existing uncommitted changes as needed so the next model can continue from the workspace. Preserve user edits. Share fixture paths or sanitized examples only.

| Field | Current handoff |
| --- | --- |
| Task and state | 2027-01-01 · The Builder rollout is verified at `2e151c7`. Visual interaction checks and P6 Android acceptance are `Pending`. [Handoff for the next agent](gdd/BUILDER_AND_CAMPAIGN_HANDOFF.md) |
| Game source | Release source `07a73f9` and local tracking baseline `2e151c7`. Android standard build 20 includes the economy safeguards. |
| Solo campaign | The [fixture](test/fixtures/solo_campaign/content/maps/world.json) pins world 7, engine 7, catalog 2, locale 4 and manifest 1. Build 18+ is required. |
| Builder source | 71 Builder, three publisher and 60 focused Flutter cases passed locally. Validated a disposable combined patrol camp and dungeon export. Hosted index and 20-chapter manual matched the deployed files. Interaction and print preview checks are `Pending`. [Manual](https://taedj.github.io/Shadow-Gates/manual.html) |
| Next campaign action | On authorized hardware play through Red, both memorial choices and a Scene Tower floor. Verify upgrade, offline recovery and rollback. Measure play time, XP, drops, device performance and touch UX. [Acceptance steps](gdd/SOLO_CAMPAIGN_ROADMAP.md#offline-android-campaign) |
| Delivery checkout | `2e151c7` validates world 92, manifest 69 with 15 assets, catalog 1 and engine 11. The publisher verified the public updater and hosted Builder. |
| Local Android APK | Standard `1.0.19+20` matches the public APK digest. The separate `com.shadowgates.shadow_gates.campaign` builds 18 and 19 share the campaign data. [Private APKs and digests](audit/BUILDER_PIPELINE_REVIEW.md#offline-campaign-acceptance) |
| GitHub release | [v1.0.19](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.19) · Source `07a73f9`, Pages and release target `2e151c7`. |
| Observed Android revision | `Pending` for installation, active content and playback. ADB listed zero connected devices. |
| Evidence | `Unit-Tested` · Flutter analysis clean, 550 Flutter tests, 21 focused cases in offline campaign mode and 68 Builder cases. Live and private content and both drift checks passed. The previous 84 parity cases cover the shared parsers. Only player save parsing changed. |
| Decision or blocker | The GitHub `main` branch has no protection rule. Reviewed promotion uses a lease, but other writers can bypass it. The default APK is a debug build and production signing remains `Blocked` under R-08. |
| Exact next action | With installation authorized, launch `build/campaign/shadow-gates-campaign-18.apk` offline, save at the D hearth, upgrade to `build/campaign/shadow-gates-campaign.apk` and compare the active report, inventory and keys. |
| Safe work for another model | Reuse [campaign tests](test/campaign_acceptance_test.dart) for simulated revisions 18 → 19 → 20 → 21. A changed route and rollback require new private revisions after 19. The networked dev reader covers real download interruption. |

**Resume prompt**

> Read `gdd/COMPASS.md`, `AGENTS.md` and `task.md`. Resume the recorded task, or choose one unblocked Any model task if GPT is unavailable. Check existing Builder capabilities first. Continue from the workspace and recorded evidence. Run the relevant checks and update the tracker with changed files, results, pending checks and the exact next action. Build an APK only at the agreed Android checkpoint.

## Progress log

| Date | Task | Result and evidence | Next task |
| --- | --- | --- | --- |
| 2027-01-01 | Guided authoring + GF3A foundations | `Unit-Tested` · Added 4-step guided Camp/Dungeon authoring (`tool/world_editor/` + `manual.html`), mini `agent_skills/` router (5 files), `audit/P6_ACCEPTANCE_RUBRIC.md`, `tool/qa_asset.py` (`8/8` assets OK, 0 errors/warnings), pure-Dart `VfxEffectTree` + `VfxTreeExecutor` (`CustomPainter`), and `CombatEventLog` ring buffer with unit tests. `72/72` Builder cases, `generate_capabilities.dart --check`, and both `validate_content.dart` roots passed. ADB listed zero devices; P6 hardware checks remain `Pending`. | User runs `publish_github.bat` to publish; attach Android device for P6 build `18 → 19`. |
| 2027-01-01 | Guided encounter authoring | `Unit-Tested` · Added collapsible 4-step guided Camp & Walkable dungeon workflow in `tool/world_editor/{index.html,editor.css,engine_studio.js}` with Scene jump + return bar, preview-only shuffle, explicit preset apply, live validation checklist, bilingual `manual.html` note, and VM regression test. `72/72` Builder cases (`71` prior + `1` new), `generate_capabilities.dart --check`, and `validate_content.dart` (main & `solo_campaign`) passed. ADB listed zero devices; P6 Android checks remain `Pending`. | Run `publish_github.bat` to deploy Builder updates when ready; attach an authorized Android device for P6 build 18→19 rehearsal. |
| 2027-01-01 | M5.2 and Builder UX | `Unit-Tested` · [Bilingual manual](tool/world_editor/manual.html), preview-only random selection, new drafts, named enemy lists and two-room setup. [Checks](audit/BUILDER_PIPELINE_REVIEW.md#builder-manual-and-encounter-examples) | Hosted verification after the user runs the publisher. Device checks remain `Pending`. |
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
| 2026-12-30 | M2–M9 | `Build-Verified` · Build 16, current media cache and travel checks, publisher retry and [verification](audit/BUILDER_PIPELINE_REVIEW.md#roadmap-verification--2026-12-30). | User-run rollout, device checks and remaining authoring gaps above. |
| 2026-12-30 | Solo campaign | `Planned` · [Four chapters, roaming Gates, guide fares, dungeon maps and Tower authoring](gdd/SOLO_CAMPAIGN_ROADMAP.md). | P0 in a private draft when implementation begins. |
| 2026-12-30 | Solo campaign expansion | `Planned` · [12 central and 24 regional campaigns, free exploration through Red, class and Shadow growth, loot and economy targets](gdd/SOLO_CAMPAIGNS_AND_PROGRESSION.md). | Build and test the first story and free-roam paths against the same fixture. |
| 2026-12-30 | Solo P0 | `Unit-Tested` · Private city and wilderness package, rank-specific counts, Tower isolation, offline and rollback checks. [Results](audit/BUILDER_PIPELINE_REVIEW.md#solo-campaign-foundation) | P1 · Bell camp combat and objective evidence. |
| 2026-12-30 | Solo P1 | `Unit-Tested` · Scout and free-roam paths, three clues, two camp approaches, capped enemies, saved badge, reset and Builder editing. [Results](audit/BUILDER_PIPELINE_REVIEW.md#bell-camp) | P2 · Walkable E dungeon, rescue, checkpoint, return and report. |
| 2026-12-31 | Solo P2 | `Unit-Tested` · Dungeon map, room editor, rescue, checkpoint, paid retry, exit and both reports. [Results](audit/BUILDER_PIPELINE_REVIEW.md#ridge-hollow) | P3 · Gate discovery, rotation and guide travel. |
| 2026-12-31 | Solo P3 and first P4 region | `Unit-Tested` · Roaming E–C Gates, city guide, both forest paths and one-time ledger report. 511 Flutter tests, 65 Builder cases and 62 delivery cases passed. [Results](audit/BUILDER_PIPELINE_REVIEW.md#roaming-gates-and-shadow-forest) | P4 · Sahara, progression and balance. |
| 2026-12-31 | Solo P4 | `Unit-Tested` · Three fresh journeys, E–A physical routes, field trials, optional kiln, caravan choices, repeat rewards and rollback. [Results](audit/BUILDER_PIPELINE_REVIEW.md#the-buried-road) | P5 · Tower authoring and endgame. |
| 2026-12-31 | Solo P5 | `Unit-Tested` · Scene Tower, bands, floor overrides, S and Red dungeons, independent exploration and the Architect finale. Debug 17 `Build-Verified`. [Results](audit/BUILDER_PIPELINE_REVIEW.md#abyss-tower-and-the-architect) | P6 · Build 18+ and Android campaign acceptance. |
| 2027-01-01 | Solo P6 | `Build-Verified` · Isolated Android campaign APK 18. `Unit-Tested` · Bilingual startup, interrupted update, Webbed Cellar recovery, changed route and rollback. [Results](audit/BUILDER_PIPELINE_REVIEW.md#offline-campaign-acceptance) | `Pending` · Authorized hardware, timing, balance and profiling. |
| 2027-01-01 | Solo P6 upgrade | `Build-Verified` · Public build 19 and subsequent private campaign 19. `Unit-Tested` · Same-route upgrade, Forge receipts, wallet limits, reserved loot and seeded pacing. [Results](audit/BUILDER_PIPELINE_REVIEW.md#offline-campaign-acceptance) | `Pending` · Authorized phone upgrade, human pacing, touch and performance. |
