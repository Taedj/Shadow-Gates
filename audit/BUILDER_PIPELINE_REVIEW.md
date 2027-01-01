# Builder to Android pipeline review · 28 December 2026

## Offline campaign acceptance

**1 January 2027 · P6 · Build-Verified** · `build/campaign/shadow-gates-campaign.apk` is an Android debug build of `1.0.17+18` with package `com.shadowgates.shadow_gates.campaign`. Its size is 158,078,647 bytes and SHA-256 is `5f092005f0e9c654f9bb0965ad344198087f6261db85802ccfad957444b49a16`. Android Build Tools 36.0.0 verified the launcher, English and Arabic labels, package-specific provider authority, v2 signature and matching debug certificate. ZIP integrity passed. The standard APK's digest still matches [GitHub v1.0.17](GITHUB_DELIVERY.md#android-build-18-and-hosted-builder).

- **Scope** · The [private build helper](../tool/build_campaign_apk.py) runs the existing packager and Android batch in a disposable project. It keeps the campaign out of the standard delivery path and isolates the save. The repeat build passed after enabling long paths for cleanup and copying the verified file with workspace permissions. The only Builder source delta reserves the two new localized title keys against custom map names.
- **Payload** · Private bundle 18, minimum build 18, ID `7170b44ce30560b948b394949531a697af5f56b22d60698683fcfdf20d1cea8b`. All five embedded files matched their declared SHA-256, size and normalized fixture bytes. World 7 and engine 7 contain five regions, seven walking dungeons and a Tower arena. Catalog 2 and locale 4 supply the campaign data. Manifest 1 uses bundled artwork with zero remote media overrides.
- **Recovery · Unit-Tested** · The Android channel mock refused the standard package ID. A single changed byte prevented first activation. The title kept play disabled until a verified bundle was available. The bilingual language toggle and entry into the game passed at 844×390 and 1280×720. The standard APK updater was absent on the private title.
- **Save · Unit-Tested** · A seeded v1 character paid one key at the D Gate, cleared the first room using the test helper and saved at the Webbed Cellar hearth. A simulated network update broke on the locale after the engine download. Offline reopen restored the hearth, boss target and two remaining keys. The changed route in bundle 19 returned the character to the wilderness Gate with three keys. After saving and reissuing the first payload at revision 20, three keys, kill count, Gold, discovery, quest and trial receipts persisted. [Regression tests](../test/campaign_acceptance_test.dart)
- **Checks** · Clean Flutter analysis, 536 Flutter tests, four targeted tests with `SG_OFFLINE_CAMPAIGN=true`, 68 Builder cases and 84 game/delivery parity cases. Both validator copies, generated Inspector, live and fixture content checks passed. GitHub Actions evidence covers `fab50c0`. P6 edits are local.
- **Device · Pending** · ADB reported zero devices. Verify first launch and the active report, saved-profile upgrade, both stories, exploration, Tower, touch input, performance, playback and rollback on authorized hardware. Use a networked development build for the real download interruption. [Acceptance steps](../gdd/SOLO_CAMPAIGN_ROADMAP.md#offline-android-campaign)

## Abyss Tower and the Architect

**31 December 2026 · P5 · Unit-Tested** · Local and GitHub `main` at `142b62f`. The fast-forward brought in 14 Builder publishes. The delivery checkout validates world 92, manifest 69 with 15 assets, catalog 1 and engine 11. The campaign uses [private world 7](../test/fixtures/solo_campaign/content/maps/world.json), [engine 7](../test/fixtures/solo_campaign/content/gameplay/engine.json), manifest 1, catalog 2 and locale 4. The isolated dev package requires Android build 18+. Publishing the application and Builder preserves the authored live world.

- **Adventure** · Three level-zero profiles walked to every physical Gate and cleared Red with zero Tower floors. A request without the entrance ID failed at every rank before admission. One profile claimed zero quests and used no rides. The two story profiles completed the memorial, tried the opposite ending after reload and traveled through the selected arch. The trial package accelerates XP. Campaign duration and other class builds need playtesting. [Journeys](../test/regional_campaign_test.dart)
- **Tower** · Simulated Builder actions created a private Scene arena, three bands and one exception, changed spawns, copied and removed rules, previewed both languages and reopened an export. Publishing against an older world without that arena failed. Scene floor 30 used two enemy markers, its boss marker and the configured currency amounts through a mid-fight refresh. Victory showed 30 before entry into 31. High-floor checks covered 1,000, the v1 limit, a missing map, defeat, retreat, rewards and gaps. [Builder](../test/studio_publish_test.cjs) · [Runtime](../test/regional_campaign_test.dart)
- **Compatibility** · The dev reader declined build 17 and recovered the build 18 package offline in simulation. Removing a floor rule restores the broader range or original rank selector. Reissue an earlier complete package at a higher bundle revision for rollback. Rank receipts remain in the save and the veteran path applies when its trial is absent. [Offline tests](../test/dev_bundle_sync_test.dart)
- **Verification** · Flutter analysis clean, 532 Flutter tests, 68 simulated Builder cases and 84 game/delivery parity cases passed. Capability and validator drift checks, both content roots and `git diff --check` passed. Arabic and English widget checks covered the Journal and Tower victory at 844×390 and 1280×720. [HUD tests](../test/hud_design_system_test.dart) · [Validation](../test/delivery_validation_check.dart)
- **Android · Build-Verified** · `build_apk.bat --no-pause` produced debug `1.0.16+17`, `com.shadowgates.shadow_gates`, 175,580,622 bytes. SHA-256 `277B92CB4CBD81A843D64969C899A61D5398C1E417E5A52A7625F6B0E24870B6`. The v2 certificate matches the publisher. ADB listed zero devices. Build 18, hosted Builder, Actions and observed Android revision are `Pending`.
- **Remaining scope** · Separate Tower-only enemy presets, fully custom affix rotations and reward tables, first-clear chests and configurable failure policies are `Pending`. The pilot uses existing rank waves and odds. P6 covers hardware acceptance, performance, balance and offline recovery. [Roadmap](../gdd/SOLO_CAMPAIGN_ROADMAP.md#delivery-sequence)

## The Buried Road

**31 December 2026 · P4 · Unit-Tested** · Local `main` and tracking ref at `89501bf` before edits. The private package combines world 6, engine 6, catalog 2, locale 3 and manifest 1. The checkout validates world 92 and manifest 67. The new package requires Android build 18. Hosted Builder, Actions for this change, APK 18 and observed device revision are `Pending`.

- **Regional journey** · Three fresh level-zero profiles used movement commands, Auto-Battle, earned equipment and stat points to walk the five dungeons through A. Exploration required zero quest claims and zero Tower floors. The two caravan branches checked exclusive doors, 40 and 60 Gold fares, key separation, saved arrivals, both cartographer outcomes and one report payment across two A clears. The optional Glassmaker paid the two-piece Forge cost. [Journey tests](../test/regional_campaign_test.dart)
- **Progression** · Each trial links an E–B exit to a camp and its clues. The rank receipt replaces repeat clears. Level, class, specialization and admission costs still apply. Existing evidence grants the capped reward once. Reload and rollback preserve it. Multi-level gains grant all points and play one level-up cue. The pilot accelerates XP through level 52. Campaign duration, build diversity and long-term loot balance remain `Pending`.
- **Corrections** · Both validators rejected the B replacement inside the sheltered well. It now sits at (−35, 5). A fast shot pushed the last wolf around a corner at the spillway and stalled Auto-Battle. Mapped combat now normalizes shot direction for knockback. Regression tests cover speeds 2 and 16. [Placement](../test/delivery_validation_check.dart) · [Combat](../test/regional_campaign_test.dart)
- **Builder and delivery** · A simulated edit removed and recreated the trial, previewed AR/EN and reopened the authored XP with unknown fields intact. Invalid camp and XP values failed. Offline activation accepted 18 and declined 17. Roll back by staging the previous complete compatible snapshot at a higher bundle revision. A configuration without trials uses the veteran clear counts until the trial definitions return. [Builder](../test/studio_publish_test.cjs) · [Offline sync](../test/dev_bundle_sync_test.dart)
- **Verification** · Flutter analysis clean. 522 Flutter tests, 66 simulated Builder cases, 66 game/delivery cases including deliberate drift detection, both generated-file checks and both content roots passed. The Journal and A guide purchase passed widget checks at 844×390 and 1280×720 in AR and EN. [HUD](../test/hud_design_system_test.dart)

## Roaming Gates and Shadow Forest

**31 December 2026 · P3 and first P4 region · Unit-Tested** · Local `main` based on `792e40b`. Private world 5, engine 5, locale 2, catalog 1 and manifest 1 target Android `1.0.16+17`. The delivery checkout validates world 92 and manifest 67. Hosted deployment, Actions for this source, APK 17 and device acceptance are `Pending`.

- **Builder** · Simulated GitHub edits and reopen retained replacement spawns, weight, separate landing, delay, guide and fare. The shared parser checks spacing, safe approaches and references. The private package exercises offline activation at build 17. [Builder cases](../test/studio_publish_test.cjs) · [Delivery](../test/dev_bundle_sync_test.dart)
- **Travel** · A clear returns to the original spot before the hunter searches for the next Gate. Tests cover same-map and cross-map rotation, cooldown, missing alternatives, a blocked saved landing and recovery, duplicate commands, fare changes, insufficient funds, rank checks, retreat and reloading a paid arrival. The guide supports E through A. The fixture configures E, D and C. [Tests](../test/roaming_gates_test.dart)
- **Shadow Forest** · Qualified profiles walked through Watch Pass, fought Web Camp before or after the briefing and used earlier D clears. Each profile repaired one crossing. Reload preserved the choice and prevented a second reward. Both reached the C route, one by guide. The ledger paid once. The test advances C rooms using markers and clears waves with the debug helper. Fresh leveling, uninterrupted walking through the dungeon and difficulty tuning are `Pending`. [Private campaign](../test/fixtures/solo_campaign/content/gameplay/engine.json)
- **Verification** · Flutter analysis clean, 511 Flutter tests, 65 simulated Builder tests and 62 game/delivery cases passed. The deliberately stale validator was detected. Both content roots, validator sync and Inspector drift checks passed. The guide and admission widget tests cover AR/EN at 844×390 and 1280×720. [HUD](../test/hud_design_system_test.dart)
- **Recovery** · Keep world, engine and locale together. Restore the previous compatible package at a higher bundle revision for rollback. Legacy fixed-only worlds retain arena access. A roaming campaign requires an entrance for every playable rank. The private journey currently stops at C.

## Ridge Hollow

**31 December 2026 · P2 · Unit-Tested** · Local `main` based on `792e40b`. The private package used world 3, engine 3, catalog 1 and manifest 1. The delivery checkout validated world 92 and manifest 67. Build 17, hosted publication, GitHub Actions for this source and the Android revision are `Pending`.

- **Builder** · Scene creation, duplication and deletion passed with simulated GitHub data. Waves linked the rooms and scout. Export and reopen retained unknown fields. The ordered text preview and validation detected blocked paths, conflicting references and invalid doors. A changed draft exports the next engine revision while preserving its loaded base. [Simulations](../test/studio_publish_test.cjs)
- **Journey** · The offline package test walked both rooms and used Auto-Battle, reloaded at the firepit and after the boss, crossed the exit and returned to the ridge. Both the rescued and missing patrol member branches paid one shard at the scout after claiming the badge. The free-roam player completed the dungeon before the camp. [Offline test](../test/dev_bundle_sync_test.dart)
- **Recovery** · An isolated paid D variant checked interrupted kills, boss defeat, retry, retreat, changed revisions, missing origin and recovery from invalid save data. Slot receipts prevent repeat kill rewards. Unmapped arenas and the Tower remained independent. [Tests](../test/dungeon_route_test.dart)
- **Checks** · Clean Flutter analysis, 500 Flutter tests, 64 Builder cases and 56 game/delivery parity cases. Inspector and validator drift checks passed. Arabic and English widgets at 844×390 and 1280×720 exercised entrance confirmation, expanded map, interrupted combat, resume and retry. [HUD tests](../test/hud_design_system_test.dart)

## Bell Camp

**30 December 2026 · P1 · Unit-Tested.** Local `main` based on `792e40b`. The private fixture uses world 2, engine 2, catalog 1 and manifest 1. Delivery content in the checkout validates world 92 and manifest 67. The target is Android build 17. Hosted Builder, Actions for this source, APK 17 and observed Android revision are `Pending`.

- **Game** · From fresh saves, the scout route recorded three landmarks and silenced the bell. The direct route cleared before speaking to the scout. Normal movement and Auto-Battle defeated five or seven guards respectively, with at most two alive. The captain appeared alone. The badge and clues survived reload. The quest paid 18 Gold once even after rollback, replay and another claim. [Combat tests](../test/camp_combat_test.dart)
- **Boundaries** · Solids and active safe zones blocked attacks. Patrols waited for engagement. Shadows waited and were recalled on travel. Retreat reset the fight. Defeat returned to Main City. A saved 120-second timer survived reload. Remaining inside prevented respawn past expiry until exit. The simulation clock is internal to support deterministic boundary checks.
- **Builder** · Simulated GitHub edits created, duplicated, linked and deleted camps. Tests exercised route previews, an invalid published destination and missing clues, as well as preservation of unknown camp and pack fields. The route preview summarizes positions by spawn ID and counts. [Round trip](../test/studio_publish_test.cjs)
- **Delivery** · The offline bundle test exercised the expanded fixture, minimum build 17 and the separate rank quest. Shared parsers rejected missing destinations, duplicate clues and a quest referencing a disabled camp. Rollback uses an earlier compatible content set at a higher revision. Keep the original IDs to recover earned progress. [Offline test](../test/dev_bundle_sync_test.dart) · [Parity](../test/delivery_validation_check.dart)
- **Checks** · Clean Flutter analysis, 490 Flutter tests including the camp HUD at 844×390 and 1280×720 in AR/EN, 62 simulated Builder cases and 52 delivery parity cases. Capability and validator drift checks passed. Both content roots passed validation. The P2 walkable E route, rescue, checkpoint, exit and scout report remain `Pending`.

## Solo campaign foundation

**30 December 2026 · P0 · Unit-Tested.** Source on local `main` based on `792e40b`. The development bundle uses [two maps](../test/fixtures/solo_campaign/content/maps/world.json), an [engine document](../test/fixtures/solo_campaign/content/gameplay/engine.json), a [Forge catalog](../test/fixtures/solo_campaign/content/gameplay/catalog.json) and an empty asset manifest for built-in art. It lives under `test/fixtures/solo_campaign`. The local delivery checkout still validates world 92 and manifest 67.

- **Builder** · Story → Quests → Count → Clear Gates by rank → Gate rank. The simulated GitHub round trip edited E to S, checked a missing rank, switched counters and reopened the intended E definition. Builder validation and the Dart parser reject invalid ranks. [Builder tests](../test/studio_publish_test.cjs)
- **Delivery** · The isolated packager rejected a minimum below build 17. A simulated build 16 client rejected the build 17 package. The compatible client staged the four files and reopened offline. An invalid engine refresh retained the last good configuration. [Bundle test](../test/dev_bundle_sync_test.dart) · [Engine checks](../test/engine_sync_test.dart)
- **Game result** · Both the scout and direct paths used the physical E entrance. The test invokes the debug kill helper to advance the existing wave and boss. It checks the return position, one 12 Gold claim, Forge creation of `patrol_blade` and reload. A synthetic v1 veteran save retained its data. D clears and Tower victories did not satisfy the E objective. A rejected Gate entry kept the active Tower run isolated. The new `PlayArea` state is internal because it follows game transitions automatically.
- **Recovery** · Keep rank quests on a compatible development bundle. Reissue the previous compatible bundle at a higher revision to roll back. Reinstating the same quest ID retains prior claim history. Preserve the older `clearGates` metric for all-rank quests.
- **Checks** · Flutter analysis clean, 478 Flutter tests, 60 simulated Builder cases and 48 game/delivery parity cases passed. Validator sync, generated Inspector drift and both content roots passed. Hosted deployment, GitHub Actions for this source, APK build 17 and on-device checks are `Pending`. P1 adds actual camp enemies, specific kill evidence and resets. P2 adds the walking dungeon.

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
