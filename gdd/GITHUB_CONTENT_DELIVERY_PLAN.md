# GitHub content delivery plan

**Build 16 · Standard media cache** · Android debug startup restores the last complete manifest from preferences and verifies its private media files before a network refresh. Files with published digests can be reused across attempts. A failed replacement keeps the complete set available. Successful refreshes retire unused images and sound overrides. Independent world, strings, catalog and engine updates can still arrive at different times. The isolated dev channel pins all documents together.

Standard Android builds use five content loaders and an APK updater. The [Builder](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits) uses loaded GitHub revisions, explicit conflict review and one commit per media upload with its manifest. Settings offers **Apply** for a queued map in the standard path. [Development bundle mode](#development-bundle-mode) stages a complete update for the next launch. On 1 January 2027 the publisher verified the hosted Builder at `26bebb7` and standard debug APK `1.0.18+19`. Public dev revision 1 and the private campaign have independent revision sequences. Main has no branch protection. [Observed rollout](../audit/GITHUB_DELIVERY.md#android-build-19-and-hosted-builder)

## Goal

Starting with Android debug build 3, edits to the published world can reach the next game session through GitHub; current source runs the five loaders on any non-web Android build. The app checks the map at startup and on demand in overworld Settings (explicit **Apply** when a newer revision is queued). Each session keeps the version chosen when play starts. The title screen offers newer APKs from GitHub Releases.

## No-code Game Builder

The [hosted Builder](https://taedj.github.io/Shadow-Gates/) uses GitHub main for authoring. The baseline at `75d56c3` contains world 92 and manifest 67. Dev channel revision 1 contains world 68, manifest 51 and eight images. All ten payload files match the declared bytes and SHA-256 values. Content validation and Pages deployment passed. GitHub main has no branch protection, so other authorized writers can bypass the local reviewed promotion tool. Check [task.md](../task.md#handoff-between-models) for Android device status. For an asset conflict, save the staged file, compare the incoming manifest and re-stage deliberately.

| Area | Evidence | Editing goal |
| --- | --- | --- |
| Scene, collision and gameplay | `Implemented` | Edit both maps, select built-in art, draw solid bodies, preview walking, set movement and combat rules. |
| Asset library and reusable objects | `Unit-Tested` | [Asset coverage](../audit/BUILDER_ASSET_REVIEW.md) includes staging, exports, atlas rows, image decoding and WAV checks. The debug bundle restores media offline. Per-tab upload recovery is `Unit-Tested`. |
| Worlds and travel | `Unit-Tested` | Create and duplicate maps, link named arrivals and draw shared hitboxes. Terrain and landmarks require schema 6 through debug import or a compatible development bundle. |
| NPCs, enemies and encounters | `Unit-Tested` | Author interactive NPCs, variants, waves, boss phases, pillar layouts and timed entrances. |
| Items, abilities and progression | `Unit-Tested` | Class designs, skill caps, prerequisites, bindings, recipes and named sets preserve earned ranks and gear on rollback. |
| Quests and event logic | `Unit-Tested` | Add a choice, shortcut, NPC clue or one-time reward on a map visit or counter threshold. |
| Interface and localization | `Unit-Tested` | Edit Arabic and English strings, HUD anchors, label size, theme and quick menu order. |

## What can update remotely

| Content | Migration |
| --- | --- |
| Map sizes, props, doors, arrival points | Build 5 reads schemas 1–3. The current reader also handles [schema 4](WORLD_MAP_CONTRACT.md#game-builder-exchange-v4). Match the target build to the exported schema. |
| New maps, paths, minimap markers and travel links | Add full map definitions and reference validation. Existing markers and door links follow their original object IDs. |
| Arabic and English copy, dialogue, Codex | Move text catalogs to data. Validate required translations and keep bundled strings as fallback. |
| Items, equipment, shops, loot, enemies, gate and dungeon tables, abilities and quests | Migrate one catalog at a time. Data can combine supported conditions, effects and behaviors. A new mechanic needs an engine change first. |
| Sprites, textures, sound, music and UI themes | Add a versioned asset registry and file cache. Use separately downloadable media with explicit decoding, storage and memory limits. |
| Dart/Flutter code, native Android features, new UI interactions, renderer changes | Ship a new APK whenever the installed runtime needs new behavior. |

Player saves and credentials stay local or with their authorized service. A content update carries authored definitions only. LAN Co-op and a future MMO are separate. A future authoritative server would use approved content revisions and tell clients which revision is compatible.

## GitHub publishing workflow

Use the [hosted Game Builder](https://taedj.github.io/Shadow-Gates/) for authoring. GitHub `main` holds the published map and asset configuration. A Builder opened from a local HTML file uses local defaults or an imported file. In either location, unpublished drafts belong to that browser. Start Builder and APK releases from the latest GitHub `main` and preserve the existing content and channel trees.

**Before enabling Auto-publish**, confirm that the target phone has build 14 for new maps and custom travel. Use **Show arrival** to review each gate before publishing. Build 12 uses cached or bundled content when it encounters schema 5. [Map and route contract](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5)

Install Android debug build 5 or later once for schema 3 publications. Open the [hosted Game Builder](https://taedj.github.io/Shadow-Gates/). It reads both maps from `main` and the file's blob SHA. Move any object outside the oval to hide it, or use **Add object**, **Delete object** and the Inspector to customize the map. Choose **Auto-publish** to commit changes after a three-second pause, including typed coordinates and dimensions, or **Publish to GitHub** to publish manually. The editor commits to `content/maps/world.json` with the loaded SHA and increments the revision. Wait for the **Live revision** number to increase before checking the phone. A conflict pauses publishing. In the reviewed local version, select a value for each conflict, apply the merged draft and publish explicitly. If the deployed version lacks this dialog, export your draft before reloading.

To write, enter a [fine-grained GitHub token](https://github.com/settings/personal-access-tokens/new?name=Shadow+Gates+World+Editor&target_name=Taedj&contents=write) scoped to **Only select repositories → Taedj/Shadow-Gates**, **Contents → Read and write**. The editor keeps it in page memory until disconnect, reload or close. Anyone can view the map. GitHub enforces write access on each commit.

GitHub Pages serves `main/docs` from the [game repository](https://github.com/Taedj/Shadow-Gates). Work in `tool/world_editor/` on `main`. The [publisher](#publish-the-apk-and-builder-together) generates the Pages package and validates it against the same branch. To undo a site change, restore the previous editor source in a new commit and republish. [Delivery history](../audit/GITHUB_DELIVERY.md)

### Offline editing and manual publication

1. Start from the latest published `content/maps/world.json` on `main`. Open it in the local Game Builder for offline editing and save the export as a separate draft.
2. Validate a candidate checkout with `dart tool/validate_content.dart <checkout>`. Run `dart tool/sync_delivery_validator.dart --check` in the project. Preview both doors in the Android debug build.
3. Review the current online revision in the hosted Game Builder before publishing the map. The game downloads [the raw map file](https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/content/maps/world.json). GitHub caching may delay new revisions. Check the refresh icon in overworld Settings. A change that finishes after play starts waits for the next launch.
4. Roll back by restoring a known good file and increasing its revision above the highest published revision.

**Validator handoff** · The [generator](../tool/sync_delivery_validator.dart) copies the shared Dart parser sources, CLI and [workflow](../tool/delivery/validate.yml) into the current checkout by default. Review the generated files before publication. The [isolated check](../test/delivery_validation_check.dart) runs the local and delivery commands with matching inputs. The workflow runs on pull requests and after pushes to `main`. Direct writes can reach clients before CI finishes. Protected bundle activation is tracked in M2.

### Future catalog layout and automation

```
content/
  maps/           # Game Builder exports, then full maps as the schema grows
  locale/         # AR and EN catalogs
  gameplay/       # Items, enemies, gates, rewards and quests
  assets/         # Asset manifests and small source files
```

1. Edit in the Game Builder or the repo. Publish to `main`.
2. GitHub Actions validates the changed files using the same Dart parser and rules as the game. Later catalog checks include missing references, duplicate IDs, invalid paths, unresolved translations and out-of-range values.
3. Publish an immutable content bundle or revision directory first, then update the small development channel index. A failed validation or publish leaves the previous index in place. Serialize publishing per channel and guard against an older workflow overwriting a newer revision.
4. Once release content delivery is approved, add a separate stable channel. Promote an already tested development bundle through an explicit approval step. Roll back by publishing a newer channel index that points to a previous compatible bundle.

GitHub credentials stay outside the APK. Keep the same manifest contract if larger media or traffic later warrants a CDN.

## Android startup and cache

- Configure a starting HTTPS URL on the debug APK. Use a dedicated content loader and keep networking outside `GameSimulation`. The manifest and file URLs stay on approved hosts, including redirect destinations.
- Read the last valid revision from app-private storage. Check the network while the title screen is visible, with a short deadline. Use conditional requests where supported. Starting the game never requires GitHub to respond.
- Phase 1 fetches one map JSON file directly and checks its schema and revision using the existing 64 KiB limit. Phase 2 adds an index with its own schema version, channel, publish sequence, content revision, minimum compatible app build and package URL. When packs contain multiple files, list their sizes and SHA-256 digests so the loader can verify downloads against the trusted index.
- Download into temporary storage and validate the entire update before activation. Only then switch the active revision. Keep the last working revision and bundled defaults. Interrupted downloads, invalid data, full storage and incompatible builds fall back to a usable revision. A payload can become active only after validation.
- The local [bundle contract](../lib/core/models/content_bundle.dart) treats the revision as the channel sequence. Rollback advances that sequence while pointing to a previously published immutable payload. The client compares against the current descriptor. The publisher must keep previously issued bundle IDs immutable across channel history.
- Pin one content snapshot for each game session. If a download completes after play starts, queue it for the next session. Debug Settings shows the source, active revision, update result and available revision.
- The [disk cache](../lib/engine/content_snapshot_store.dart) restores documents, images and WAV files from two verified slots per channel. Tests cover interruption, corruption and downgrade.
- Keep manual editor import for unpublished work. A session preview overrides the published map data until restored or the game closes. It cannot replace the published cache. Preview packages and downloaded content stay separate from player saves.

### Development bundle mode

**Offline Android campaign** · Run `python -B tool/build_campaign_apk.py` from the game root after local checks. The [helper](../tool/build_campaign_apk.py) stages the pilot in a temporary copy under `build/campaign/`, enables `SG_OFFLINE_CAMPAIGN=true` and runs `build_apk.bat --no-pause`. It verifies package, version, launcher activity, signer and embedded bytes before replacing `build/campaign/shadow-gates-campaign.apk`. This internal test path isolates the campaign save and keeps refreshes inside the APK. It uses the same authored documents and requires Android build 18+.

The private bundle revision defaults to the APK build code. For a changed fixture or a rollback at the same build code, supply `--revision N` with a value higher than the installed campaign bundle. Reissue the complete earlier fixture for rollback. A different payload with the same revision is rejected. The standard publisher builds the ordinary game. [Acceptance steps](SOLO_CAMPAIGN_ROADMAP.md#offline-android-campaign)

The [local Android debug build 12](../audit/GITHUB_DELIVERY.md#local-android-development-build-12--2026-12-29) enables `SG_DEV_BUNDLES=true`. It selects the last verified compatible snapshot from private storage at launch, falling back to built-in data. It then checks `channels/dev.json` on delivery `main` in the background. Repeated refreshes protect the slot that opened at launch. Settings shows the active bundle and map, a refresh action and any revision queued for the next launch. Omit the define to return to the separate feed readers.

The index contains the [schema 1 descriptor](../lib/core/models/content_bundle.dart). Each file path is relative to `bundles/<bundleId>/`. Include the complete published world, asset manifest, referenced images and WAV files, plus any optional catalog, locale and engine documents. A refresh reuses matching cached bytes by path and digest. The client checks the complete package and decodes the images before committing. Single-frame images and sprite atlases share a 24 Mi-pixel limit. Experimental door tables reject the candidate.

**Evidence** · `Unit-Tested` with [isolated WAV fixtures](../test/dev_bundle_sync_test.dart) and a local copy of delivery `770171a` for map and image recovery. The hosted index and playback on Android remain `Pending`.

### Sound effects in a development bundle

1. In the local Builder use **Assets → Audio → select a cue → Choose file**. Preview the replacement with the audio player. The six slots accept RIFF/WAVE files up to 2,000,000 bytes. Development bundles require mono or stereo PCM, 8 or 16 bits, 8–48 kHz and at most 1 MiB per cue after decoding to PCM16. The Inspector flags incompatible encodings in Arabic and English. A malformed upload keeps the previous draft.
2. Include the manifest and each referenced file in the reviewed source. Packaging rejects an incompatible cue before advancing the channel. A regular Builder upload updates the independent feed. The development channel requires [promotion of a complete snapshot](#review-and-promote-a-development-revision).
3. During refresh, Android probes every override in SoundPool and releases the temporary IDs. The current session keeps its sounds. At the next cold start, the complete replacement set takes effect after all callbacks succeed. Omitting a slot restores the APK sound. A failed load or ten-second timeout discards the batch. Startup then tries the previous compatible cache slot and finally the APK defaults. [Implementation and rollback checks](../audit/BUILDER_PIPELINE_REVIEW.md#wav-staging-and-offline-recovery)

### Package a development revision locally

Run the [packager](../tool/package_dev_bundle.dart) from the game source directory. Supply the authoring snapshot, a separate staging directory, the channel revision and minimum Android build code.

```powershell
dart tool/package_dev_bundle.dart . build/m23-dev 2 14
```

The packager and Android reader share [document and media checks](../lib/core/models/dev_bundle_documents.dart) for the world, manifest, referenced images and sounds, and present optional documents. They verify declared lengths, supplied digests and PCM framing, and reject experimental routes. Android also decodes the images and probes the sound set before caching it.

The packager converts CRLF in JSON to LF before hashing. Each payload includes a `.gitattributes` rule that preserves its content bytes through Git checkout. Keep this file with the payload. The ID derives from sorted paths, byte lengths, file digests and minimum build.

An identical retry verifies the existing files and preserves the index. Conflicting or older revisions fail. The local lock serializes writers to the staging directory. The packager stages files first and atomically replaces `channels/dev.json` last. Keep `channels/.dev.lock` local. [Round-trip and recovery evidence](../audit/BUILDER_PIPELINE_REVIEW.md#local-packaging--29-december-2026)

### Review and promote a development revision

The [promotion tool](../tool/stage_dev_promotion.dart) reads the committed delivery snapshot. Supply the full reviewed GitHub `main` SHA, a new checkout path, a channel sequence and the minimum build. This example uses the three-map snapshot from 29 December.

```powershell
dart tool/stage_dev_promotion.dart https://github.com/Taedj/Shadow-Gates.git build/dev-review cd98cb4355f55e30cd9236026b2d64badb6e3c9c 2 14
git -C build/dev-review diff HEAD^ HEAD --stat
git -C build/dev-review show HEAD:channels/dev.json
```

Review the printed tree ID and diff. The tool compares every packaged file against the reviewed Git blob and the staged bytes. It creates one local commit containing the payload, its Git attributes and the index. The developer checkout and offline drafts stay separate.

For an explicitly authorized GitHub promotion, use the delivery repository URL as the first argument. Repeat the reviewed inputs with a fresh checkout path and append `--publish-tree <full-reviewed-tree-sha>`. The tool accepts only the approved tree with the reviewed commit as its sole parent. A Git lease requires the same branch tip at the moment of the push. Restrict other writes to the channel through repository controls. Hosted enforcement is `Pending`.

After a lost response, retry with the same reviewed inputs and a fresh checkout path. An exact accepted child passes without another write. If another change landed, review the new tip. For rollback, restore the prior authored content in the isolated development source, use the original minimum build and advance the channel sequence. Recheck the payload ID and tree before promotion. [Local integration test](../test/dev_promotion_check.dart)

### Compare revisions in the Builder

Open **Scene or Assets → Inspector → Content revisions → Check GitHub**. The panel compares the draft base with the map, asset manifest and development index from one Git tree. This read preserves unsaved edits. A failed check clears the previous remote result.

On an opt-in Android debug build with an active bundle, open **Settings → Copy active revisions for Game Builder** in the overworld. Paste the report into **Android report**. The report stays in the current tab. It records the installed build, active bundle ID and sequence, world and manifest. Queued downloads wait for restart. End any private map preview before copying. The device line shows **Unknown** until a report is supplied. Repeat after a restart to check the new session.

## Save compatibility

Use stable IDs for maps, items, enemies and quests. Save references to IDs, with explicit aliases or fallbacks for moved or retired definitions. Validate a new catalog against old save fixtures before publication. A deleted spawn needs a safe substitute. An item with a retired definition needs a defined legacy representation or migration. Treat saves and content as separate versioned formats.

## Rollout

| Phase | Deliverable | Acceptance |
| --- | --- | --- |
| 1 · GitHub map sync | One GitHub URL, the current map JSON, startup fetch, local cache, a manual refresh and revision status | On the same APK, publish revision A then B and see the changed door or arrival on the phone. Offline, interrupted and invalid updates still allow play. |
| 2 · Publishing automation | Validate each push, publish immutable revisions and update a development index | A broken push leaves the active revision available. A rollback restores the previous tested map. |
| 3 · Data migration | Full maps first, then AR/EN text, items, loot, enemies, gates, dialogue and quests | Each migrated area is editable through data, validated in CI and compatible with existing saves. |
| 4 · Media delivery | Connect Visual Factory packs to the content cache | The phone downloads changed media only, stays inside measured storage and memory budgets, and renders fallbacks when needed. |
| 5 · Stable distribution | Approved promotion, compatibility checks and release monitoring | An approved revision can be promoted or rolled back for supported installed builds. |

Phase 1 needs one development APK build. Build again when a phase introduces a new loader or schema capability. Routine edits within a supported schema flow through GitHub.

## Publish the APK and Builder together

Run [publish_github.bat](../publish_github.bat) from the game project. It uses [publish_github.py](../tool/publish_github.py), Python 3.11+, Git, GitHub CLI, Node.js, Flutter, Dart, Android SDK build-tools and the original debug signing key. Use `gh auth login` once with an account that can push to `Taedj/Shadow-Gates`, including workflow updates, and publish releases.

1. Work on `main`. When ready to publish publicly, double-click **publish_github.bat**. The optional `.\publish_github.bat --dry-run` checks the local package offline. The dry run leaves the version, branch and Releases intact.
2. The publisher fetches GitHub `main`, incorporates online content updates and picks the next patch version and Android build number. A higher manually chosen version is respected. It updates both title badges, runs Flutter analysis and tests, and checks Builder operations, capabilities, content and validator parity.
3. The batch commits tracked project changes and recognized new project files, generates and verifies the 13-file Pages package including [manual.html](../tool/world_editor/manual.html) and builds the debug APK. It verifies the original signing certificate, version and file digests. After uploading the APK and `update.json` to a draft, it checks GitHub again, pushes only `main`, promotes the draft and checks the public updater and hosted Builder.
4. After an interruption, double-click the same file. The recorded source fingerprint and APK digest allow a matching staged build to resume. A completed release with the same source skips the build. Staging and verification state live under `build/github-publish/`. If source edits changed a pending build, the batch keeps the older draft and chooses a higher version.

If an older publisher pauses at Git's `(END)` screen, press **q** in that terminal to continue. The updated publisher prints the staged Builder summary directly. Keep source files stable during the run so the source check before pushing can pass.

The batch checks the published `content/`, `channels/` and `bundles/` against GitHub before pushing. Use the hosted Builder to publish map, media and Studio drafts. A failure after a push can leave the editor ahead of the APK. For rollback, restore prior source in a new commit and issue a corrected APK with a higher build number.

**Verification** · Local dry run and simulated retry checks passed. Public one-click publication and Android installer checks are `Pending`. [Evidence](../audit/GITHUB_DELIVERY.md#single-branch-publisher)

## APK updates from GitHub Releases

**Development setup** · Debug build 3 defaults to `https://github.com/Taedj/Shadow-Gates/releases/latest/download/update.json`. On debug APK `1.0.1+2`, enter that URL using the title-screen update icon and tap **Save and check**. Clearing the URL and saving disables APK checks. A build can supply a different default using `--dart-define=APK_UPDATE_INDEX_URL=...`. A saved setting takes priority.

**Manual release** · Increase the version in `pubspec.yaml`, update the localized title badge and refresh the Android version properties. Run `.\build_apk.bat --no-pause` with the same local signing key. Use the matching tag and APK path with Python 3.11+ and Android SDK build-tools.

```powershell
python tool/prepare_apk_update.py Taedj/Shadow-Gates v1.0.11 --apk build/app/outputs/flutter-apk/app-debug.apk
```

The script reads the APK and writes `update.json` beside it. Optional `--en` and `--ar` arguments supply release notes. Attach both `app-debug.apk` and `update.json` to a GitHub Release in `Taedj/Shadow-Gates` with the exact tag supplied to the tool. Mark that release latest. Drafts and prereleases are excluded from GitHub's latest-release URL. Publication is manual.

1. **Publish on demand.** Start a build from a version tag or manual workflow. Run the required checks, increment Android `versionCode`, build and sign an APK, and attach it to the GitHub Release. Publish the development update index only after the APK is available. Data-only pushes skip the APK workflow.
2. **Check at startup.** Fetch the small APK index at the title screen. Compare its Android `versionCode` with the installed app. If there is a newer compatible build, show the version, download size and AR/EN release notes with **Update** and **Later**. An unavailable update check leaves the current game playable.
3. **Download and hand off.** On **Update**, download to app-private temporary storage with progress and cancellation. Check the expected size and digest, package ID, version code and signing identity. Open Android's system installer. Android may first ask the user to allow installs from this app. The user then confirms installation in Android's own prompt. If the download or install fails or is canceled, the current app remains available.
4. **Verify on restart.** Android replaces the installed app in place when package ID and signing identity match and the build is newer. Keep the current save data. On next launch, read the installed version and clear stale downloads. Roll back by publishing a fixed APK with a higher version code.

The update index is separate from the content index. It includes the channel, version name, version code, package ID, Android compatibility, release notes, asset URL, byte size and SHA-256 digest. Only the GitHub distribution build requests Android's install permission. A future Google Play build would use Play's update flow.

**Signing decision.** The [published Android debug build](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.10) is `1.0.10+11`, package `com.shadowgates.shadow_gates`. Its signing certificate matches the previous local debug APK. Preserve that signing identity across updates. To revert a change for installed clients, publish the corrected build with a higher version code. Production signing remains tracked under R-08.

**Acceptance.** Install test build A, publish build B, accept the prompt, complete Android's installer, and verify that the app shows the new version with the same save. Also test **Later**, offline startup, cancellation, a mismatched signature, and an older version code.

## Pending Android check

Test **publish → restart → revision visible → travel through the edited door**. Restart offline to check the cache. Add GitHub Actions after the phone workflow passes.
