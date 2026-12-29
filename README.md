# Shadow Gates (بوابات الظل)

**Android-first 2.5D Action RPG** built with Flutter (landscape, Arabic RTL default with live EN toggle).

> **Active Platform Directive:** Mobile only (**Android** first). Desktop (`windows/`) and browser (`web/`) directories remain in the repository untouched as **inactive future targets** and are out of scope for current builds, tests, and fixes. See [`AGENTS.md`](AGENTS.md).

[Open Game Builder](https://taedj.github.io/Shadow-Gates/) · [Download the latest Android debug APK](https://github.com/Taedj/Shadow-Gates/releases/latest/download/app-debug.apk) · [Release notes](https://github.com/Taedj/Shadow-Gates/releases)

## Android updates

The game checks for newer builds at the title screen. Select **Update** to download a verified APK, then confirm installation in Android. Choose **Later** to keep playing.

The phone update icon configures the [release index](https://github.com/Taedj/Shadow-Gates/releases/latest/download/update.json). Build 2 needs that URL entered once. Build 3 and later use it by default.

## Publish from main

Double-click [publish_github.bat](publish_github.bat) to publish the source, hosted Builder and Android debug APK from `main`. To check the package locally, run `.\publish_github.bat --dry-run`. Make map and media edits in the [hosted Builder](https://taedj.github.io/Shadow-Gates/). [Release guide](gdd/GITHUB_CONTENT_DELIVERY_PLAN.md#publish-the-apk-and-builder-together)

## Project Structure

- `lib/core/` — Pure Dart simulation, models, stats, loot odds, quests, localization (`i18n/app_locale.dart`)
- `lib/engine/` — Game controller, `CustomPainter` renderer, `SharedPreferences` save store (`save_store.dart`), SFX & Co-op transport
- `lib/ui/` — Mobile landscape screens, HUD, virtual controls, panels, and save recovery UI (`save_recovery.dart`)
- `android/` — Active Android host project (`com.shadowgates.shadow_gates`, `sensorLandscape`, `INTERNET` permission)
- `server/` — Local LAN Co-op prototype server (`coop_server.dart`)
- `assets/sfx/` — Bundled `.wav` SFX assets (real playback wiring pending)
- `test/` — Unit, regression, and mobile/layout widget tests
- `gdd/` — Living Game Design Documents & progress tracker ([`gdd/COMPASS.md`](gdd/COMPASS.md))
- `audit/` — Technical audits, risk register ([`audit/TECHNICAL_RISKS.md`](audit/TECHNICAL_RISKS.md)), and milestone reports
- `windows/`, `web/` — Inactive future targets (kept intact, not currently maintained)

## Common Commands (Android)

```powershell
# Static analysis
dart pub get --offline -C validation
flutter analyze
dart analyze server/coop_server.dart

# Automated tests
flutter test

# Build Android debug APK
flutter build apk --debug
# (Fallback if Kotlin incremental cache fails — see R-18)
.\android\gradlew.bat -p android :app:assembleDebug -Pkotlin.incremental=false

# Run on connected Android device
.\run_game.bat
```

## Status & Living Documentation

- **Progress Dashboard:** [`gdd/COMPASS.md`](gdd/COMPASS.md)
- **Risk Register:** [`audit/TECHNICAL_RISKS.md`](audit/TECHNICAL_RISKS.md)
- **All contributors and coding assistants** · Read [COMPASS](gdd/COMPASS.md) and [AGENTS.md](AGENTS.md) first. Check [what the Builder already supports](gdd/GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits) before adding code. Follow the [engine workflow](gdd/GAME_ENGINE_MASTER_PLAN.md#assistant-workflow) for new behavior.

## World data

[content/maps/world.json](content/maps/world.json) contains Main City and Northern Wilderness. Install **1.0.4 (build 5)** once for collision, artwork and gameplay rules. Build 5 reads map versions 1–3. In overworld Settings, use the refresh icon to check the revision. A download that finishes during play takes effect on the next launch. Offline play uses the last valid maps or the built-in world.

### Draw solid areas

1. For fixed scenery, open **Collision** and set **Attach to** to **Map**. To follow a prop, select it in **Scene** and choose **Draw hitbox**. **Add solid body** creates a circle matching its footprint.
2. Drag **Circle** from its center, **Box** between corners or **Line** between endpoints. Use **Pen** to trace a filled area. Clear **Fill pen shape** to draw a curved wall. Trace the ground covered by the object. Zoom with the wheel and pan by dragging with the right mouse button.
3. Choose **Select** to move a shape or drag its handles. Adjust radius or wall width, change the attachment, toggle movement blocking or delete the zone. Attached shapes move and scale with the prop. Hiding the prop disables its zones and deleting it removes them.
4. Click **Test walk** and drag or use the arrow keys to try the layout. Press Escape to exit. In Android, **Show Hitboxes** in Settings reveals the active solids. Players walk and dash around them. Keep a clear path to travel doors and an open arrival area.

**Gameplay** controls movement speed, combat controls, interaction distance, discovery distance and terrain per map. **Scene** includes artwork choices for gates, trees and buildings. Published maps share a 64 KiB limit.

### Edit objects

- Move any object outside the oval to hide it in the game. For example, select **Dungeon portal** in Main City and set **Y** to `-80`. Off-map objects stay in the list and can move back inside. Their linked markers and travel triggers disappear while hidden.
- Use **Add object** or **Delete object** and adjust type, scale, height and footprint radius in the Inspector. **Undo** and **Redo** work during editing. **Restore deleted…** brings back a built-in object.
- The city backdrop is painted scenery. Object edits affect the separate props drawn over it. Travel links belong to the original doors.

### Publish a map change

1. Open the [Game Builder](https://taedj.github.io/Shadow-Gates/). It loads the current maps from `main`.
2. For publishing, create a [fine-grained GitHub token](https://github.com/settings/personal-access-tokens/new?name=Shadow+Gates+World+Editor&target_name=Taedj&contents=write). Choose **Only select repositories → Taedj/Shadow-Gates** and **Contents → Read and write**. Your GitHub account needs write access.
3. Turn on **Auto-publish** and enter the token in the editor. It commits valid changes after a three-second pause. For manual publishing, edit first and click **Publish to GitHub**. The token stays in page memory until disconnect, reload or close.
4. Check the live revision after publishing. GitHub may cache the previous map for a few minutes. In the Android game, refresh in Settings and restart to use the new revision.

If the file has changed since you opened it, export your draft before reloading and reapplying your edits. The editor checks the file version on every write.

To roll back, restore an earlier file from Git history and give it a revision higher than the most recent publication.

### Publish an Android build

Use a higher Android version code and the same signing key. Attach `app-debug.apk` and its generated `update.json` to the same GitHub Release and mark it latest. Keep the signing key local.
