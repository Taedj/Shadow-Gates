# GitHub content delivery plan

Android (non-web debug, profile and release) has five content loaders and an APK updater. The local [Builder](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits) uses loaded GitHub revisions, explicit conflict review and one commit per media upload with its manifest. Settings shows map revision/status with an explicit **Apply** action in all builds for a queued newer map; debug-only **Import world for this session** remains for private tests. Each session keeps the revision it started with. Session-wide bundle activation remains `Pending`.

## Goal

Starting with Android debug build 3, edits to the published world can reach the next game session through GitHub; current source runs the five loaders on any non-web Android build. The app checks the map at startup and on demand in overworld Settings (explicit **Apply** when a newer revision is queued). Each session keeps the version chosen when play starts. The title screen offers newer APKs from GitHub Releases.

## No-code Game Builder

The [hosted Builder](https://taedj.github.io/Shadow-Gates/) and local project have separate delivery histories. Check [task.md](../task.md#handoff-between-models) before relying on a fix. The local source supports conflict review for world, catalog, locale and engine edits, master-sheet publish resolution (`activeAssetKey()`) and Builder/Android art parity; the hosted Pages copy must be updated before these appear live. For an asset conflict, save the staged file, compare the incoming manifest and re-stage deliberately.

| Area | Evidence | Editing goal |
| --- | --- | --- |
| Scene, collision and gameplay | `Implemented` | Edit both maps, select built-in art, draw solid bodies, preview walking, set movement and combat rules. |
| Asset library and reusable objects | `Unit-Tested` | [Asset coverage](../audit/BUILDER_ASSET_REVIEW.md) includes staging, exports, atlas rows and Android image decoding. The local editor labels preview-only slots. Persistent media recovery is `Pending`. |
| Worlds and travel | `Unit-Tested` | In the local Builder, custom maps and additional doors are tab-only previews. Published travel uses the two bundled maps and original links. |
| NPCs, enemies and encounters | `Source-Verified` | Known monster stats and Gate wave counts are tunable. New NPCs, patrols and encounter definitions are `Planned`. |
| Items, abilities and progression | `Unit-Tested` | **Balance & text → Skill tree → Max Rank** accepts 1–50 in local source. The updated Android reader preserves earned ranks across lower caps and offline fallback. Deployment and phone checks are `Pending` (R-19). |
| Quests and event logic | `Planned` | Connect triggers, conditions and actions visually. A first example is entering a zone with a quest item to open a door and update an objective. |
| Interface and localization | `Source-Verified` | AR/EN string overrides exist. Visual mobile HUD composition and new action bindings are `Planned`. |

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

Install Android debug build 5 or later once for schema 3 publications. Open the [hosted Game Builder](https://taedj.github.io/Shadow-Gates/). It reads both maps from `main` and the file's blob SHA. Move any object outside the oval to hide it, or use **Add object**, **Delete object** and the Inspector to customize the map. Choose **Auto-publish** to commit changes after a three-second pause, including typed coordinates and dimensions, or **Publish to GitHub** to publish manually. The editor commits to `content/maps/world.json` with the loaded SHA and increments the revision. Wait for the **Live revision** number to increase before checking the phone. A conflict pauses publishing. In the reviewed local version, select a value for each conflict, apply the merged draft and publish explicitly. If the deployed version lacks this dialog, export your draft before reloading.

To write, enter a [fine-grained GitHub token](https://github.com/settings/personal-access-tokens/new?name=Shadow+Gates+World+Editor&target_name=Taedj&contents=write) scoped to **Only select repositories → Taedj/Shadow-Gates**, **Contents → Read and write**. The editor keeps it in page memory until disconnect, reload or close. Anyone can view the map. GitHub enforces write access on each commit.

GitHub Pages serves `main/docs` from the public [delivery repository](https://github.com/Taedj/Shadow-Gates). Its independent local checkout lives at `.publish/Shadow-Gates/`. Check for edits in both repositories and review any differences before syncing `index.html`, `editor.css`, `editor.js`, `builder.js`, `studio.js`, `engine_studio.js`, `play_and_merge.js` and `capabilities.generated.json` from `tool/world_editor/` to `docs/`. Sync `city_main_bg.png` and `dungeon_gate.png` from `assets/images/` to `docs/images/` when the artwork changes. To undo a site change, restore the previous editor files in a new commit. The game reads the map separately. As of 2026-12-28, local `.publish/Shadow-Gates` is fast-forwarded to `f0bbcbc` (`origin/main`, world 45 / manifest 43) with uncommitted `docs/builder.js`, `docs/studio.js` and `docs/index.html` edits from the earlier parity work. Review these alongside the newer local UX and asset changes before any authorized publication.

### Offline editing and manual publication

1. Pull the public checkout with `git -C .publish/Shadow-Gates pull --ff-only`. Open `content/maps/world.json` in the local Game Builder. Export with a higher revision and replace that file.
2. From the game project run `dart tool/validate_content.dart .publish/Shadow-Gates` and `dart tool/sync_delivery_validator.dart --check`. Check the diff and preview both doors in the Android debug build.
3. Commit the world file in the public checkout and push `main`. The game downloads [the raw map file](https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/content/maps/world.json). GitHub caching may delay new revisions. Check the refresh icon in overworld Settings. A change that finishes after play starts waits for the next launch.
4. Roll back by restoring a known good file and increasing its revision above the highest published revision.

**Validator handoff** · The [generator](../tool/sync_delivery_validator.dart) copies the shared Dart parser sources, CLI and [workflow](../tool/delivery/validate.yml) into the separate delivery checkout. Review the generated files before publication. The [isolated check](../test/delivery_validation_check.dart) runs the local and delivery commands with matching inputs. The workflow runs on pull requests and after pushes to `main`. Direct writes can reach clients before CI finishes. Protected bundle activation is tracked in M2.

### Future catalog layout and automation

```
content/
  maps/           # Game Builder exports, then full maps as the schema grows
  locale/         # AR and EN catalogs
  gameplay/       # Items, enemies, gates, rewards and quests
  assets/         # Asset manifests and small source files
```

1. Edit in the Game Builder or the repo. Push to the configured development branch.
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
- Keep manual editor import for unpublished work. A session preview overrides the published map data until restored or the game closes. It cannot replace the published cache. Preview packages and downloaded content stay separate from player saves.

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

## APK updates from GitHub Releases

**Development setup** · Debug build 3 defaults to `https://github.com/Taedj/Shadow-Gates/releases/latest/download/update.json`. On debug APK `1.0.1+2`, enter that URL using the title-screen update icon and tap **Save and check**. Clearing the URL and saving disables APK checks. A build can supply a different default using `--dart-define=APK_UPDATE_INDEX_URL=...`. A saved setting takes priority.

**Prepare a later build** · Increase the version in `pubspec.yaml`, for example to `1.0.5+6`, update the localized title badge and run `flutter build apk --debug --no-pub` with the same local signing key. If the Kotlin cache fails, use `.\build_apk.bat --no-pause` after Flutter refreshes the version properties. With Python 3.11+ and Android SDK build-tools, run the following from the project root.

```powershell
python tool/prepare_apk_update.py Taedj/Shadow-Gates v1.0.5
```

The script reads the APK and writes `update.json` beside it. Optional `--en` and `--ar` arguments supply release notes. Attach both `app-debug.apk` and `update.json` to a GitHub Release in `Taedj/Shadow-Gates` with the exact tag supplied to the tool. Mark that release latest. Drafts and prereleases are excluded from GitHub's latest-release URL. Publication is manual.

1. **Publish on demand.** Start a build from a version tag or manual workflow. Run the required checks, increment Android `versionCode`, build and sign an APK, and attach it to the GitHub Release. Publish the development update index only after the APK is available. Data-only pushes skip the APK workflow.
2. **Check at startup.** Fetch the small APK index at the title screen. Compare its Android `versionCode` with the installed app. If there is a newer compatible build, show the version, download size and AR/EN release notes with **Update** and **Later**. An unavailable update check leaves the current game playable.
3. **Download and hand off.** On **Update**, download to app-private temporary storage with progress and cancellation. Check the expected size and digest, package ID, version code and signing identity. Open Android's system installer. Android may first ask the user to allow installs from this app. The user then confirms installation in Android's own prompt. If the download or install fails or is canceled, the current app remains available.
4. **Verify on restart.** Android replaces the installed app in place when package ID and signing identity match and the build is newer. Keep the current save data. On next launch, read the installed version and clear stale downloads. Roll back by publishing a fixed APK with a higher version code.

The update index is separate from the content index. It includes the channel, version name, version code, package ID, Android compatibility, release notes, asset URL, byte size and SHA-256 digest. Only the GitHub distribution build requests Android's install permission. A future Google Play build would use Play's update flow.

**Signing decision.** The [published Android debug build](https://github.com/Taedj/Shadow-Gates/releases/tag/v1.0.4) is `1.0.4+5`, package `com.shadowgates.shadow_gates`. Its signing certificate matches the locally archived `1.0.3+4`. Preserve that signing identity across updates. To revert a change for installed clients, publish the corrected build with a higher version code. Production signing remains tracked under R-08.

**Acceptance.** Install test build A, publish build B, accept the prompt, complete Android's installer, and verify that the app shows the new version with the same save. Also test **Later**, offline startup, cancellation, a mismatched signature, and an older version code.

## Pending Android check

Test **publish → restart → revision visible → travel through the edited door**. Restart offline to check the cache. Add GitHub Actions after the phone workflow passes.
