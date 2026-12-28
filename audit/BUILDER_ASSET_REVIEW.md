# Game Builder assets and Android · 2026-12-28

**20 of 61 built-in asset slots have no Android consumer.** The local Builder labels them “Preview only” / “للمعاينة فقط”. The other 41 have source paths in the current checkout. The active action, class, map and equipment still determine which art the player sees. [Builder slots](../tool/world_editor/studio.js) · [Runtime registry](../lib/engine/world_art_assets.dart)

## What reaches the game

| Assets category | Current local Android behavior | How to check |
| --- | --- | --- |
| Maps · 2 | City and wilderness use terrain-specific framing. Scale and anchor controls are hidden for backgrounds. | Stage a background, switch to Scene and select the matching map. Check the edge of the walkable island. |
| Props · 10 | The portal skin uses its own art. Other props resolve full ID, short ID, skin, fountain alias, then kind. Gate Arch uses `prop.gatearch`. | Stage a fountain and inspect the city plaza. Check the feet after resizing a prop. |
| Monsters · 11 | Idle, movement and hit use the matching strip or atlas. The boss uses attack during the slam warning. Frost Lancer uses `enemy.frostelf`. Sprites retain HP and elite labels. | Compare moving, stationary and damaged enemies. Ordinary monster attack, dash and death rows are previews. |
| Characters · 7 | Four hunter classes use idle, walk, dash and skill actions. Slash and storm can use attack. Domain can use cast or attack. Three portraits use static images. | Try the novice master sheet in Combat preview. In Android, check the equipped class and rarity. Hunter hit, death and arise rows are previews. |
| Shadows · 3 | Soldier, knight and commander select idle, walk, attack and hit. A damaged shadow retains its HP bar. Elite knight falls back to soldier without a dedicated slot. | Map distinct rows, summon a shadow in a Gate and compare movement, attack and damage. Dash and death rows are previews. |
| HUD · 14 | Three frames, six gear icons and five currency icons are previews. The HUD uses its own registry. | For the player image use Characters → Portrait. |
| VFX · 8 | Slash arc and Dagger Storm have painters. Dagger Storm uses projectile age and only the hunter's storm projectiles. Dash trail, domain, arise, level up, hit spark and boss enrage are previews. | Compare a storm cast with enemy fire and shadow projectiles. |
| Audio · 6 | Slash, crit, dash, domain, arise and level up trigger the SoundPool channel. A new clip replaces the old ID after a successful load callback. | Check the cue with sound enabled. Failed decode, timeout or invalid size should keep the previous clip. Real playback is `Pending`. |

Additional outfits use `char.hunter.<class>.armor_<rarity>` or `weapon_<rarity>`. Rarities are common, uncommon, rare, epic, legendary and mythic. Other custom outfits are previews. The two former mixed-case IDs failed the schema 1 slot rule. Re-stage those files in the lowercase slots on a compatible build. [Painter](../lib/engine/dungeon_painter.dart) · [Rig](../lib/engine/procedural_rig.dart) · [HUD](../lib/ui/hud/hud_status_cluster.dart)

## Editing and delivery

- **Assets → slot → Choose file** stages a local replacement. Images must decode and fit 4 MiB. WAV files need a RIFF/WAVE header and at most 2,000,000 bytes. A failed read retains the earlier stage. A later selection wins when reads finish out of order.
- **Map Master Sheet Cells → action → cells → Apply Mapping** preserves one-row sheets and checks cell bounds. A separate pending strip blocks replacing that action. Mapped rows share the base media, grid, anchor and scale. FPS and loop can vary per action. The frame count follows the assignment. A mapped row resolves to the base file for upload and publishing.
- **Save staged file** downloads the digest-named file. **Export manifest.json** writes a snapshot that references staged files under `content/assets/files/`. Save each referenced file separately. A new slot needs media before export. A hosted publication commits one selected slot and its media after checking the loaded revision.
- Android checks size and any declared SHA-256 before decoding. A bad entry fails independently. Only a complete refresh retires removed image slots and saves a new manifest. Offline media restoration and consistent activation of an entire release remain `Pending`. [AssetSync](../lib/engine/asset_sync.dart) · [SoundPool](../android/app/src/main/kotlin/com/shadowgates/shadow_gates/MainActivity.kt)

## Evidence and limits

- `Unit-Tested` · An isolated Flutter run loaded revision 43 through the real AssetSync decoder using local file reads. All seven lengths and digests matched. The decoded images totaled 6,864,896 pixels, about 26.2 MiB at four bytes per pixel before additional copies. Device memory profiling is `Pending`.
- `Unit-Tested` · Synthetic frame colors and pixel checks cover shadow animations, the Frost Lancer walk frame and health indicators. Simulated Builder tests cover staging, races, metadata export, invalid grids, status labels and publishing. [Rendering tests](../test/asset_sync_test.dart) · [Builder tests](../test/studio_publish_test.cjs)
- `Source-Verified` · Map previews, anchor placement, image cleanup, WebP conversion and native sound routing were inspected. Debug Kotlin compilation passed. Direct manipulation, conversion quality and device playback are `Pending`. Combat preview uses a novice base sheet and its own simulation. It does not reproduce equipped outfits or every Android effect.
- Local game source `6fef764` plus working changes targets `1.0.10+11`. Delivery checkout `f0bbcbc` contains world 45 and manifest 43. The last recorded APK is `1.0.9+10`. These fixes require the updated editor and a build from the updated source. Hosted publishing, APK and device acceptance are `Pending`. [Handoff](../task.md)
