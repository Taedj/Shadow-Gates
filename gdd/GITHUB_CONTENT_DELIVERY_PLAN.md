# GitHub content delivery plan

The Android debug APK updater is `Implemented`. Automatic content delivery is `Planned`. The local World Editor remains the authoring tool.

## Goal

Install one development APK with a content loader. After that, edit supported game data, push it to GitHub, and see it the next time the phone starts the game. Add a **Check for updates** button in debug Settings so a developer can test a new revision without relaunching Android. Activate each revision at the title screen or when starting a new game session.

For changes that require a new APK, add an optional startup update prompt for the GitHub-distributed build.

## What can update remotely

| Content | Migration |
| --- | --- |
| Map sizes, existing props, doors, arrival points | First. Reuse the World Editor JSON and the existing Dart validator. |
| New maps, objects, paths, minimap markers and travel links | Add full map definitions and reference validation. The current editor format only overrides existing definitions. |
| Arabic and English copy, dialogue, Codex | Move text catalogs to data. Validate required translations and keep bundled strings as fallback. |
| Items, equipment, shops, loot, enemies, gate and dungeon tables, abilities and quests | Migrate one catalog at a time. Data can combine supported conditions, effects and behaviors. A new mechanic needs an engine change first. |
| Sprites, textures, sound, music and UI themes | Add a versioned asset registry and file cache. Use separately downloadable media with explicit decoding, storage and memory limits. |
| Dart/Flutter code, native Android features, new UI interactions, renderer changes | Ship a new APK whenever the installed runtime needs new behavior. |

Player saves and credentials stay local or with their authorized service. A content update carries authored definitions only. LAN Co-op and a future MMO are separate. A future authoritative server would use approved content revisions and tell clients which revision is compatible.

## GitHub publishing workflow

```
content/
  maps/           # World Editor exports, then full maps as the schema grows
  locale/         # AR and EN catalogs
  gameplay/       # Items, enemies, gates, rewards and quests
  assets/         # Asset manifests and small source files
```

1. Edit in the World Editor or the repo. Push to the configured development branch.
2. GitHub Actions validates the changed files using the same Dart parser and rules as the game. Later catalog checks include missing references, duplicate IDs, invalid paths, unresolved translations and out-of-range values.
3. Publish an immutable content bundle or revision directory first, then update the small development channel index. A failed validation or publish leaves the previous index in place. Serialize publishing per channel and guard against an older workflow overwriting a newer revision.
4. Once release content delivery is approved, add a separate stable channel. Promote an already tested development bundle through an explicit approval step. Roll back by publishing a newer channel index that points to a previous compatible bundle.

Start with a dedicated public content repo or a public GitHub publishing endpoint if the content may be shared. A private authoring repo can still publish selected public artifacts. If the data must stay private end to end, serve it through an authenticated endpoint. GitHub credentials must stay outside the APK. GitHub is suitable for JSON and early asset packs. Keep the same manifest contract if larger media or traffic later warrants a CDN.

## Android startup and cache

- Configure a starting HTTPS URL on the debug APK. Use a dedicated content loader and keep networking outside `GameSimulation`. The manifest and file URLs stay on approved hosts, including redirect destinations.
- Read the last valid revision from app-private storage. Check the network while the title screen is visible, with a short deadline. Use conditional requests where supported. Starting the game never requires GitHub to respond.
- Phase 1 fetches one map JSON file directly and checks its schema and revision using the existing 64 KiB limit. Phase 2 adds an index with its own schema version, channel, publish sequence, content revision, minimum compatible app build and package URL. When packs contain multiple files, list their sizes and SHA-256 digests so the loader can verify downloads against the trusted index.
- Download into temporary storage and validate the entire update before activation. Only then switch the active revision. Keep the last working revision and bundled defaults. Interrupted downloads, invalid data, full storage and incompatible builds fall back to a usable revision. A payload can become active only after validation.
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

**Development setup** · Install the updater-enabled debug APK `1.0.1+2` once. Tap the phone update icon on the title screen and enter `https://github.com/OWNER/REPO/releases/latest/download/update.json`. Replace OWNER and REPO with the public release repository. Tap **Save and check**. Clearing the URL and saving disables checks. A build can also supply a default using `--dart-define=APK_UPDATE_INDEX_URL=...`. A saved setting takes priority.

**Prepare a later build** · Increase the version in `pubspec.yaml`, for example to `1.0.2+3`, and run `flutter build apk --debug --no-pub` with the same local signing key. If the Kotlin cache fails, use `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` after Flutter refreshes the version properties. With Python 3.11+ and Android SDK build-tools, run the following from the project root.

```powershell
python tool/prepare_apk_update.py OWNER/REPO v1.0.2
```

The script reads the APK and writes `update.json` beside it. Optional `--en` and `--ar` arguments supply release notes. Attach both `app-debug.apk` and `update.json` to a GitHub Release with the exact tag supplied to the tool. Mark that release latest. Drafts and prereleases are excluded from GitHub's latest-release URL. Use a dedicated development repository when publishing debug builds. Publication is manual.

1. **Publish on demand.** Start a build from a version tag or manual workflow. Run the required checks, increment Android `versionCode`, build and sign an APK, and attach it to the GitHub Release. Publish the development update index only after the APK is available. Data-only pushes skip the APK workflow.
2. **Check at startup.** Fetch the small APK index at the title screen. Compare its Android `versionCode` with the installed app. If there is a newer compatible build, show the version, download size and AR/EN release notes with **Update** and **Later**. An unavailable update check leaves the current game playable.
3. **Download and hand off.** On **Update**, download to app-private temporary storage with progress and cancellation. Check the expected size and digest, package ID, version code and signing identity. Open Android's system installer. Android may first ask the user to allow installs from this app. The user then confirms installation in Android's own prompt. If the download or install fails or is canceled, the current app remains available.
4. **Verify on restart.** Android replaces the installed app in place when package ID and signing identity match and the build is newer. Keep the current save data. On next launch, read the installed version and clear stale downloads. Roll back by publishing a fixed APK with a higher version code.

The update index is separate from the content index. It includes the channel, version name, version code, package ID, Android compatibility, release notes, asset URL, byte size and SHA-256 digest. Only the GitHub distribution build requests Android's install permission. A future Google Play build would use Play's update flow.

**Signing decision.** The updater build is `1.0.1+2`, package `com.shadowgates.shadow_gates`. It uses the same signing certificate as the preceding local debug APK. Verify the installed app's signing certificate before an in-place development test. Preserve the signing identity across updates. Production signing remains tracked under R-08.

**Acceptance.** Install test build A, publish build B, accept the prompt, complete Android's installer, and verify that the app shows the new version with the same save. Also test **Later**, offline startup, cancellation, a mismatched signature, and an older version code.

## First implementation

Use the current World Editor export to test **publish → restart → revision visible → travel through the edited door**. Implement the loader, validation, cache and startup status first. Start with manual publication of a single JSON file. Add GitHub Actions after the phone workflow passes. The repository or URL can be supplied when publishing the first file.
