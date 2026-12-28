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

## Scene review

**2026-12-28 · `Unit-Tested` locally.** Scene now opens the object's image slot and displays which picture or fallback it draws. The Assets state initializes before the first Scene draw. A staged file that finishes decoding after changing tabs repaints the visible scene. Both tabs use the same repository-relative paths. [Editor route](../gdd/WORLD_MAP_CONTRACT.md#scene-and-assets)

| Check | Result |
| --- | --- |
| Local delivery `f0bbcbc` | World 45 and manifest 43 passed validation. All seven images decoded through `AssetSync`. The city north gate uses `prop.north_gate`. The four other city objects are outside the territory. The south gate uses generated artwork with rotation −90° and scale 4. |
| Placement and travel | The north gate and arrival share (0.2, −17.6). Selecting the arrival before dragging now moves it independently. The simulation traveled city → wilderness → city, with clear arrivals at (−32.3, 36.3) and (0.2, −17.6). |
| Template and collision comparison | An isolated run compared all 12 editable defaults, including their variant and ordered image candidates, with `WorldCatalog`. Scene and Android agreed on 800 city and 3,712 wilderness point checks inside the territory using the 0.36 hunter radius. Test walk samples steps. Android uses swept movement and sliding. |
| Simulated publication and reload | A temporary copy gained a prop at (6, 2) with scale 2, rotation −90°, local body radius 1.5, image scale 1.5 and anchor (0.25, 0.75). The simulated GitHub store advanced to world 46 and manifest 44. A fresh Builder reopened both cleanly. The game loaded eight images and held world 45 until Apply. The resulting body had radius 3. |
| Rendering | Scene and Flutter computed the same 73.2832 × 99 destination at 10 pixels per unit. With its base outside a 100 × 100 viewport the image contributed 392 visible pixels. The renderer shares destination math between culling and painting to prevent early disappearance. Regression tests also cover the rotated procedural arch, portal fallback, equal-depth order and late staging. |

The simulated revisions exist only in isolated fixtures. Arabic and English projection and source labels were checked at 844 × 390 and 1280 × 720 in the simulated editor. Visual layout and active phone revisions are `Pending`. The Android startup path still refreshes world and media separately. A map update can therefore pair with an earlier or later set of images. [R-21](TECHNICAL_RISKS.md)

## Three-axis props and four-way actors · 2026-12-28

- `Unit-Tested` locally · The Scene and Flutter tests agree on the ground-anchored transform for X 90°, Y 30° and Z −90°. Tests cover styled placement export, reload, deletion, undo, collision scale and camera-edge visibility. Invalid X angles are rejected by both local validators.
- `Unit-Tested` · The master-sheet picker maps front and back cells through simulated publication. The combat preview checks front, back, mirrored and explicit side frames. Flutter pixel tests check all four hunter views, the Frost Lancer's back view and a shadow's front view with synthetic frames and health indicators. Generated actor shapes also use directional face cues.
- `Source-Verified` · Manifest 48 has action mappings for the novice hunter and three shadow tiers. It lacks separate facing mappings. Real front and back artwork, hosted deployment, Android build 12 and device verification are `Pending`. [Editing instructions](../gdd/WORLD_MAP_CONTRACT.md#actor-facing)

## Evidence and limits

- `Unit-Tested` · An isolated Flutter run loaded revision 43 through the real AssetSync decoder using local file reads. All seven lengths and digests matched. The decoded images totaled 6,864,896 pixels, about 26.2 MiB at four bytes per pixel before additional copies. Device memory profiling is `Pending`.
- `Unit-Tested` · Synthetic frame colors and pixel checks cover shadow animations, the Frost Lancer walk frame and health indicators. Simulated Builder tests cover staging, races, metadata export, invalid grids, status labels and publishing. [Rendering tests](../test/asset_sync_test.dart) · [Builder tests](../test/studio_publish_test.cjs)
- `Source-Verified` · Map previews, anchor placement, image cleanup, WebP conversion and native sound routing were inspected. Debug Kotlin compilation passed. Direct manipulation, conversion quality and device playback are `Pending`. Combat preview uses a novice base sheet and its own simulation. It does not reproduce equipped outfits or every Android effect.
- `Build-Verified` · Local Android debug `1.0.10+11` includes the renderer and asset sync changes from `3.1` at `daf5cef` plus working changes. GitHub Pages serves Builder commit `3255d04` with world 60 and manifest 48. Checking the active revisions and visuals on Android is `Pending`. [APK evidence](GITHUB_DELIVERY.md#local-android-debug-build-11--2026-12-28) · [Handoff](../task.md)
