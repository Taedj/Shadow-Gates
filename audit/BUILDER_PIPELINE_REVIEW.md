# Builder to Android pipeline review · 28 December 2026

## Roadmap verification · 2026-12-30

The local Builder and Android candidate target build 16. GitHub main `75d56c3` uses world 92 and manifest 67. Local main starts at `36ba23f`. All authored examples below use isolated fixtures. The user controls publication through `publish_github.bat`.

| Operation | Result |
| --- | --- |
| Scene and travel | `Unit-Tested` · Map duplication preserves linked return points, independent names and discovery. Schema 6 adds bilingual minimap landmarks. Legacy drafts use their prior schema. Standard feed publication of landmark worlds is gated. |
| Waves and prefabs | `Unit-Tested` · A pinned rank configuration spawns an authored archer, queues excess enemies, advances to a mini-boss and finishes with a phased boss. Retry, disable, invalid references and Tower reward isolation passed. |
| Combat and economy | `Unit-Tested` · A bound Storm variant produces six projectiles with authored power, sound, animation and lifetime. A recipe creates a rare weapon. Equipping, respec, key purchases and save reload after catalog rollback passed. |
| NPCs, zones and choices | `Unit-Tested` · NPC spawn and trigger zones, safe area, one-time translated clue, both exclusive branches, prerequisite visibility, full-currency rejection, replay and rollback passed. |
| HUD | `Unit-Tested` · Secondary order and skill labels at 844×390 Arabic and 1280×720 English. The suite also checks touch, Auto-Battle, modals, cancellation, cooldown and lifecycle behavior. |
| Drafts and media | `Unit-Tested` · IndexedDB restores a copy of per-tab Studio drafts, compares loaded revisions and checks staged media digests. Standard Android media reuse preserves the complete active set on interrupted replacement. Offline reopen, retry of only missing signed media, storage failure, corrupted cache recovery and native sound rejection passed in tests. |
| Templates and maps | `Unit-Tested` · Linked combat variants inherit blank fields and preserve overrides after retirement. Cycles block preview. The renderer groups large prop lists into 16-unit cells and keeps tilted images crossing the cell edge visible. Asset replacement invalidates cached extents. |
| Gameplay and HUD | `Unit-Tested` · Seeded Gate and Tower layout, bound skill patterns, class caps and prerequisites, saved Forge quality, achievements and Codex. Both quest choices were replayed after save reload. The chosen quest alone reveals its optional gate. Both reference landscape sizes exercised moveable HUD anchors, collision fallback and larger labels. |
| New map layers | `Unit-Tested` · Shared hitbox edits, undo, redo, detach, scaling and geometry conflicts. Terrain masks apply to walking and dashing. The large-map case revisits evicted cells and crosses a thin wall spanning adjacent cells. The 64 KiB world limit still applies. |
| New gameplay | `Unit-Tested` · Timed entrance closure, stale taps, overlap rejection and position restoration. Named classes and set gear survive catalog rollback. Story events wait for capacity and pay once after reload. Phone and tablet widgets cover class selection, Forge choice, entrance confirmation, theme and menu order in Arabic and English. |
| Source checks | `Unit-Tested` · Flutter analysis clean, 475 Flutter tests, 59 Builder tests, 46 game/delivery parity cases and 3 publisher simulations. Isolated promotion rejected stale jobs and supported retry. Earlier isolated world 92 checks decoded all 14 images offline and exercised both Sahara and Shadow Forest return trips. |

**Build evidence** · `Build-Verified` · Debug `1.0.15+16` · `com.shadowgates.shadow_gates` · 175,303,986 bytes · SHA-256 `F229C6873B0D95DF40BF87D0C9332D21E770D6AC29D8E73BFFAC507EB3AAF0B8`. The Android archive passed an integrity check. Its v2 signer matches the GitHub v1.0.14 APK. ADB returned zero devices and the Android SDK has no emulator installed. The publisher's offline staging and validation passed for the current changes. [GitHub evidence](GITHUB_DELIVERY.md#single-branch-publisher)

**Rollback** · Remove bindings or clear enable flags and deliver a higher compatible revision. For dev bundles, use a new revision containing the last complete payload. Keep the same quest, group and NPC IDs to preserve receipts. Build 15 uses schema 5 or earlier. A signed APK correction needs a higher version code.

**Pending** · Observe the new Pages build and GitHub Actions after the user runs the publisher. Verify the debug candidate on an authorized Android device. Exercise A → B → A offline recovery, rendering, actual WAV playback, frame pacing, storage pressure and install over a saved profile. Production signing is `Blocked` under R-08.

## Historical baseline

> The opening warning and original findings below describe the December 28 baseline. See the dated follow-ups for schema 5 maps and routes.

**Keep public edits to the two bundled maps, their existing spawn IDs and original routes.** New map previews disappear on reload. Add Spawn can invalidate a complete world update. Add Gate can publish a world that the Builder cannot open again. Turn off Auto-publish before experimenting and use an isolated copy of the world.

## Evidence and versions

**Local follow-up** · `Unit-Tested` · The first [roadmap step](../task.md#builder-completion-roadmap) protects the existing two-map workflow. Local Builder changes isolate gate and spawn creation on preview maps, reopen older door tables for correction and preserve their original records through undo. Builder 34/34 and focused Flutter 23/23 passed. The reproduction table describes the audited delivery version. Hosted rollout and Android support for additional maps remain `Pending`.

| Layer | Observation |
| --- | --- |
| Game source | `3.1` at `12ba4ae`, targeting Android `1.0.11+12`. Local parser and simulation results below apply to this source. |
| Delivery | `Source-Verified` · GitHub main `e1680d7` contains schema 4 world **68**, schema 1 manifest **51** and development channel revision 1. The live Builder requests `studio.js?v=19`. |
| Android | Public updater advertises debug **1.0.11+12**, now `Build-Verified` and latest. The local development build and public standard build were both compiled as build 12. Installed build and active phone revisions are `Pending`. [APK evidence](GITHUB_DELIVERY.md) |
| Local checks | `Unit-Tested` · 32 Builder tests, 410 Flutter tests and 19 validator parity cases passed. Capability generation, delivery validator drift and checkout content checks passed. Optional catalog, locale and engine inputs used isolated fixtures. |

The review also exercised the actual editor handlers with the [simulated GitHub harness](../test/studio_publish_test.cjs), then sent exported JSON through [WorldMapPatch.parsePublished](../lib/core/models/world_map_patch.dart) and [GameSimulation.travelDoor handling](../lib/core/systems/simulation.dart). These probes are separate from the passing regression suites. Revision **69** below existed only in the simulation.

## Custom map returns

**29 December 2026 · `Unit-Tested`.** The [map regression](../test/world_editor_test.dart) resizes the Builder copy to 128×80 in memory. At 844×390 and 1280×720 it checks the camera limit near an edge, the painted player position, two portal rings, same-map arrival, Gate retry, Tower floor change, exact return and fallback after removing the map.

The [quick-menu test](../test/milestone2_5_step6_test.dart) reproduced loss of the wilderness standing stone after returning from a custom map. The simulation now clears discoveries on world replacement or a progress reset. Quick return only moves the player to the city spawn and performs the usual hub cleanup. This internal fix requires an updated Android build. Build 15 predates the change.

48 Builder and 65 focused Flutter tests passed. Targeted Dart analysis passed. Hosted rollout and device verification remain `Pending`. New custom landmark definitions remain `Pending`.

## Map names · 2026-12-29

`Unit-Tested` on local `main` based on `6256794`. **Scene → Rename map → Save draft → Review text** uses the existing locale publisher. The map selector and Door linker resolve each label from the same draft. A simulated first publication contained only the edited translation. Reopening the [shared fixture](../test/fixtures/engine/map_names.json) preserved unrelated text and metadata, the world, routes and background manifest. A later revision cleared the override and restored defaults after restart.

The [Builder suite](../test/studio_publish_test.cjs) passed 48/48. The focused [HUD](../test/milestone2_5_step6_test.dart), [sync](../test/content_sync_test.dart) and [world](../test/world_editor_test.dart) suites passed 41/41. English and Arabic travel tooltips, region names, enlarged map titles and return travel passed at 844×390 and 1280×720 with a cached locale and failed refresh. Targeted analysis, capability generation check, checkout validation and isolated world 14 with locale 5 passed. ADB listed zero devices. Hosted rollout and Android device acceptance are `Pending`.

## Map duplication · 2026-12-29

`Unit-Tested` locally on `main` based on `6256794`. The Builder harness verifies copy, undo and redo, simulated publish and reopen, deletion and copying a bundled map. A [Builder export](../test/fixtures/engine/duplicate_map.json) passed the Flutter simulation for copied collision, preserved movement rules, a same-map portal and the return gate to the source. All 45 Builder tests and 18 focused Flutter tests passed.

The copy keeps IDs local to the new map and uses schema 5, supported by Android build 14 or later. External outbound routes and map backgrounds are assigned separately. The hosted release remains build 15 with world 74 and manifest 53. Hosted duplication and Android device acceptance are `Pending`.

## Independent travel gates · 2026-12-29

`Unit-Tested` · The Builder created multiple arrivals and gates on the original two maps, previewed destinations, protected linked arrivals from deletion, recovered the draft and reopened the simulated GitHub publish. The [shared export](../test/fixtures/engine/portal_routes.json) passed offline reload, city teleport, wilderness travel, return to a different city spawn, camera snap and save comparison. An isolated Builder run also used checkout world 68. Flutter 429/429, Builder 37/37 and validator comparisons 23/23 passed. Flutter analysis, capability drift, delivery drift and the local publisher dry run passed.

`Build-Verified` · Android debug 1.0.13+14, 157,831,088 bytes, SHA-256 `7d8c411594a986e6bb8b6974fbbb1ea47fce5cd379cc3dac7fff7190ad0cab7c`. The publisher verified the existing signer and generated update.json. GitHub deployment, installation, touch interaction and on-device camera checks are `Pending`. Roll back content with a higher revision of the prior valid world. An APK correction requires a higher version code and matching signer.

## Custom map publishing · 2026-12-29

`Unit-Tested` · The local Builder now includes custom maps in the world draft and revision-checked publish. The [shared fixture](../test/fixtures/engine/three_maps.json) comes from the simulated Builder publish. Tests cover recovery, deletion, undo, reload, safe arrivals, travel to the new map and back, and applying a world that removes the active map. A separate simulation used the delivery checkout's revision 68. All 36 Builder, 427 Flutter and 21 validation cases passed. Flutter analysis, capability and delivery drift checks passed.

`Build-Verified` · Standard Android debug 1.0.12+13 is 157,830,188 bytes, SHA-256 `ae035c00edcaf899143592888766a3f38b26e0d4febb2bdb9dee393934fdaa16`. Package version and signing certificate checked against build 12. Hosted rollout, real map travel and touch checks are `Pending`. The audit below records the earlier behavior.

## Map creation and travel

| Priority | Reproduction | Observed effect |
| --- | --- | --- |
| P1 | **Scene → Spawn points → + Add Spawn** in Main City, then export or simulate publishing. | The Builder accepts a third city key, reports revision 69 and reopens it. The shared Dart parser requires exactly the bundled keys and rejects the entire revision with `Invalid position table.` A phone with a good cached world keeps it. |
| P1 | **Map rules → Door linker → + Add Gate** in Main City. Keep Northern Wilderness and `south_gate_arrival`. Publish in the harness, then load in a fresh editor. | The gate works in the local simulation. The Builder reports success, then rejects its own file because `validate()` excludes `doors`. A simulated lost response leaves the author on 68 with an unconfirmed draft even after retry. |
| P1 | **Scene → + New map (tab preview)** → `shadow_forest`. Return to Main City, add a gate and select the preview destination. | The new 96 × 96 map exists only in `preview.maps`. Its export button is disabled and a reload drops it. The city route **does** reach the simulated GitHub file. Parsing accepts the dangling link and travel leaves the player in the city. Manually including the third map fails with `Invalid map ID or edits.` |
| P1 | Change just a door's destination or radius. Check publish availability, restore a draft and inspect exported JSON. | Door edits alone leave the world marked clean. A later unrelated map edit can publish the link. Recovery and merge omit it. Changing only a displayed default radius can produce a record without a destination, which the reader skips. |
| P1 | Rewire an original gate, or change an exported route to a missing spawn. | The parser appends a second route for the original gate. The first nearby door wins. A missing destination spawn passes parsing and the travel command returns without moving. |
| P2 | Delete an added gate via **Scene → Delete object**, or set its exported radius to a string in an isolated fixture. | Object deletion leaves a stale route in the export. The reader skips an absent source object. A string radius on a present gate throws `TypeError`, outside the map refresh handler's `on Exception` recovery. |

**Why ordinary tests passed.** The preview test checks that the serialized string contains `doors` and validates the in-memory `maps` object. It skips reopening the serialized package. [editor.js](../tool/world_editor/editor.js) compares, saves and merges `maps`, then adds `preview.doors` during packaging. The GitHub success snapshot also uses `maps`. [Engine Studio](../tool/world_editor/engine_studio.js) replaces the earlier Add Gate click handler on startup. The two handlers create different data. The linker displays inferred targets before an actual record exists.

The [shared validator](../tool/validate_content.dart) uses the Android parser. The separate [MapLinkContract](../lib/core/models/map_link_contract.dart) checks destinations and clamped coordinates in isolation. The published parser bypasses it. Its clamp check alone also misses solid coverage. The runtime [arrival search](../lib/core/models/world_map.dart) can return a blocked start when the whole area is covered.

## Coverage across the eight modes

| Builder control | Export and Android behavior | Boundary |
| --- | --- | --- |
| Scene | `world.json` → map patch → simulation and overworld renderer. Existing prop placement, scale, skins, original two-way travel and hidden objects have local coverage. | X tilt and Y turn target build 12. Moving a bundled arrival keeps its ID. Adding one fails as above. |
| Collision | World solids → movement, dash and arrival checks. The existing [Scene review](BUILDER_ASSET_REVIEW.md#scene-review) includes 4,512 collision samples. | Test walk uses a separate movement implementation. Trigger, spawn zone and no-combat roles carry metadata. |
| Map rules | Speed, map-wide combat, original door and discovery radii, terrain and weather have consumers. | Linker defaults and saved targets can differ. The Scene marker uses the gate ID suffix and map radius, so a numbered gate's interaction circle can be missing. |
| Assets | Media and manifest share one Git commit. [AssetSync](../lib/engine/asset_sync.dart) checks bytes and supplied digests before applying overrides. | [41 of 61 slots](BUILDER_ASSET_REVIEW.md) have runtime consumers. Four-way playback needs matching artwork and build 12. A partial refresh can mix new images with old ones. |
| Balance & text | Separate catalog and locale files update known monster stats, Gate wave counts, skill tuning, drop weights, forge costs and existing translation keys. | Enemy type is ignored. Monarch Will still grants a slot per three ranks. New strings need a caller. |
| Prefabs & combat | [Engine config](../lib/core/models/engine_config.dart) → four base cooldowns for Slash, Dash, Storm and Domain. | Custom skills, prefab stats and effects lack gameplay handlers. The combat preview runs separate logic. |
| Waves | Engine Studio exports wave drafts in `engine.json`. | Custom compositions and boss phases have no active encounter consumer. Use **Balance & text → Gates → Waves** for the existing count. |
| Story | Engine Studio exports message and quest drafts in the same document. | Story, objectives and rewards still run from compiled definitions. A successful upload gives no in-game activation evidence. |

## Publishing, sync and recovery

- **Map** · The hosted editor writes directly to `main` using the loaded blob SHA. CI runs after a direct write. [WorldMapSync](../lib/engine/world_map_sync.dart) parses and stores a newer world with its previous revision. Check **Settings → Map updates → Apply** when a newer version is queued. Verify both directions of travel. If a bad revision prevents reopening, restore the last good world in a separate checkout, give it a higher revision, validate it and review the diff before an authorized publication.
- **Media and other feeds** · [Android startup](../lib/main.dart) refreshes five feeds independently. A cached manifest cannot recreate missing image bytes after an offline restart. Complete snapshot activation, offline restart and interrupted-download recovery remain open under M2.2.
- **APK and Builder code** · The [batch publisher](../gdd/GITHUB_CONTENT_DELIVERY_PLAN.md#publish-the-apk-and-builder-together) stages the editor and validator separately from the APK release. It uses the delivery repository's existing content. The local dry run passed. A simulated interrupted upload, mismatched digest rejection, missing-file retry and duplicate version rejection passed. Live release execution and on-device installation are `Pending`.

### Local packaging · 29 December 2026

`Unit-Tested` · The [development packager](../tool/package_dev_bundle.dart) staged delivery `770171a` as dev revision 1 for Android debug build 12. Its ten files total 10,072,222 bytes. The package ID is `9546901ed1533912be5ee9bb29d2ae9f3963ba3cd18491401831d94fe843ddc1`.

- Windows Git initially changed the JSON bytes. With LF normalization and the payload's `.gitattributes`, the fresh local clone matched the index and all ten lengths and digests. A retry reused the ID. Two competing writers at revision 1 produced one winner. Revisions 2 and 3 finished with 3 active.
- The Flutter reader restored world 68 and all eight images from manifest 50 using a mock Android storage bridge. The [fixture round trip](../test/dev_bundle_sync_test.dart) included catalog, engine and locale. Gate D's unlock level followed 15 → 16 → 15 at the next launch for each revision. Revision 3 reused the first payload. The running session kept its original level.
- The [Builder dry run](../tool/publish_github.py) verified 11 staged files for capability schema 1. Both Git line-ending settings produced `34290f2b046f9ccfbfac291ccb0c3ebb4e274df1f91f0e01c7429a4314e619c5`. Changing the staged `editor.js` failed verification in both cases.

29 focused Flutter tests, 34 Builder tests, 19 delivery parity cases, scoped Dart analysis, capability and content checks passed. Hosted promotion, verification of deployed bytes, WAV overrides and Android device checks are `Pending`.

### Reviewed promotion and revision comparison

2026-12-29 · `Unit-Tested` · [Staging](../tool/stage_dev_promotion.dart) used delivery `770171a` as the sole parent of the local candidate in `build/m23-candidate`. Two independent clones produced tree `c5a1b73ce04f578775b854fd7fa7ba7056ba9ed4`. The delivery ignore rules exclude new top-level folders. The tool explicitly stages the ten content files in this snapshot, their Git attributes and the index. A local lock stays outside the commit.

The [isolated Git check](../test/dev_promotion_check.dart) used a temporary bare repository. A different tree, a late branch write, a stale reviewed tip and a lower sequence failed. The approved tree succeeded and a retry after a simulated lost response recognized the accepted commit. This protects writes through the tool. GitHub repository rules and Actions for the new candidate remain `Pending`.

The [revision panel](../gdd/GITHUB_CONTENT_DELIVERY_PLAN.md#compare-revisions-in-the-builder) kept an edited draft on world 13 while a check found published world 14 and bundle world 13. Missing reports, differing builds and IDs, missing metadata, invalid indexes and clearing the report were exercised. Android widget tests covered AR/EN at 844×390 and 1280×720, copying the active report with an update queued and hiding copy during a private preview.

35 Builder tests, 42 focused Flutter tests, 19 validator parity cases and scoped analysis passed. The final Pages dry run verified 11 files with SHA-256 `ad111774c7fe9dac6402a79bd067a3d66bb62b5b927f0cef37cb9fc7807baaec`. GitHub deployment, build 12 and a report from a real phone are `Pending`.

### WAV staging and offline recovery

2026-12-29 · `Unit-Tested` · Existing `sfx.*` slots flow from the local [Assets Inspector](../tool/world_editor/studio.js) through the [packager](../tool/package_dev_bundle.dart), the [shared WAV check](../lib/core/models/dev_bundle_audio.dart), the [Android bundle reader](../lib/engine/dev_bundle_sync.dart) and the [SoundPool batch](../android/app/src/main/kotlin/com/shadowgates/shadow_gates/BundleSounds.kt). The reader probes replacements before committing the next snapshot. It keeps the cache slot that opened at startup until a later launch accepts its replacement.

- 64 focused Flutter tests passed. The round trip exercised all six WAVs, higher-revision rollback, omission and restoration, a broken WAV, an interrupted download, a simulated decoder timeout and a failed offline launch after two queued revisions.
- 36 Builder tests passed. They exercised the six staged previews, exact uploaded bytes, draft retention after malformed WAV input and bilingual format guidance. The offline publishing dry run verified 19 delivery validator parity cases and 11 staged files with SHA-256 `ac7102b2707119d3262cc490b6c66364b8f8d989a0b594dc0f140e2b845b6744`.
- A JVM probe with simulated SoundPool callbacks passed for atomic activation, probe cleanup, partial rejection, timeout, late callbacks, retirement and teardown. Flutter analysis and 425 tests passed. [Local development build 12](GITHUB_DELIVERY.md#local-android-development-build-12--2026-12-29) is `Build-Verified`. Playback on Android is `Pending`.

For Android acceptance, use debug build 12 with `SG_DEV_BUNDLES=true`. On an authorized device, use an isolated development source to stage A with a recognizable cue, then queue B with a replacement or an omission. Confirm that A still plays before restart. Force-stop and open offline to check B, then promote A's payload at a higher revision and repeat. Interrupt a download and confirm the last working cue and content report survive offline. Observe Settings revisions, cue latency and save continuity. Hosted promotion and GitHub Actions verification are `Pending`. The delivery checkout remained at `770171a`, world 68 and manifest 50.

### Hosted rollout and standard APK · 29 December 2026

`Build-Verified` · GitHub main advanced from `770171a` through the reviewed delivery update at `4553f3b` and Builder plus dev bundle promotion `3197c44`. The current Builder cache-key follow-up is `e1680d7`. The local `.publish/Shadow-Gates` checkout remains unchanged at `770171a`.

The hosted dev channel advertises revision 1, minimum build 12, world 68 and manifest 51. Every referenced payload file was downloaded from GitHub and checked against the index. All ten files totaling 10,072,222 bytes matched. The Pages deployment and content validation Actions passed for `3197c44`. A live Builder check confirmed the v19 script key and WAV help.

The local development branch has no GitHub branch-protection rule. Direct authorized writers can bypass the reviewed promotion tool and deploy before CI completes. This remains a `Pending` hardening task.

The standard default-feed Android debug `1.0.11+12` is latest on GitHub Releases. The APK digest, updater-index digest and asset sizes matched. The APK has the established debug signer. No Android device was attached, so playback and offline startup remain `Pending`.

## Repair order and acceptance

1. **Protect the current world.** Keep preview-only links and unsupported spawns out of public packages. Validate the exact outgoing bytes against the target build before any write. Surface invalid IDs in AR/EN. Keep the author's draft available.
2. **Repair two-map editing.** Use one door record per gate for editing, undo, save, merge, export and reopen. Define replacement and deletion behavior for built-in routes. Require valid map and spawn references, typed radius and a reachable arrival. Test fresh reopen, interruption after commit, conflicts, offline recovery and both travel directions.
3. **Support additional maps.** Version the map registry and start points. Cover objects, bounds, collision, camera, rendering, minimap, discovery and return from instances. Provide a compatible channel for earlier APKs. Require a persistent city → forest → city trip after restart on Android before enabling publication.
