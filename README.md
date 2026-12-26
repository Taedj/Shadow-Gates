# Shadow Gates

Android development builds and world data for Shadow Gates, a 2.5D action RPG.

[Download the latest Android debug APK](https://github.com/Taedj/Shadow-Gates/releases/latest/download/app-debug.apk) · [Release notes](https://github.com/Taedj/Shadow-Gates/releases)

## Android updates

The game checks for newer builds at the title screen. Select **Update** to download a verified APK, then confirm installation in Android. Choose **Later** to keep playing.

The phone update icon configures the [release index](https://github.com/Taedj/Shadow-Gates/releases/latest/download/update.json). Build 2 needs that URL entered once. Build 3 and later use it by default.

## World data

[content/maps/world.json](content/maps/world.json) contains Main City and Northern Wilderness. Build 3 checks this file on startup. In overworld Settings, use the refresh icon to check the revision. A download that finishes during play takes effect on the next launch. Offline play uses the last valid maps or the built-in world.

### Publish a map change

1. Open the current [world file](https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/content/maps/world.json) in the World Editor. Edit the maps and export for Android.
2. Keep both maps, the existing IDs and schema version 1. Increase the integer `revision` for each change. Keep the UTF-8 file at or below 64 KiB.
3. Preview the export with **Import world for this session**. Check both travel doors and their arrival points.
4. Replace `content/maps/world.json` on `main`. GitHub may cache the previous file for several minutes. Check the new revision on the next launch.

To roll back, restore an earlier file from Git history and give it a revision higher than the most recent publication.

### Publish an Android build

Use a higher Android version code and the same signing key. Attach `app-debug.apk` and its generated `update.json` to the same GitHub Release and mark it latest. Keep the signing key local.
