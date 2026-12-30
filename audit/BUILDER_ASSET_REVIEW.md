# Game Builder assets and Android · 2026-12-28

**2026-12-30 · Shared placement geometry** · `Unit-Tested` for attach, propagation, undo, redo, detachment, scaled ground coordinates and conflict rejection. A template belongs to the world layer. Replacing media in the same slot keeps its linked bodies. Android art alignment and touch acceptance remain `Pending`. [Placement controls](../gdd/WORLD_MAP_CONTRACT.md)

**2026-12-30 · Build 16** · `Source-Verified` paths for the 14 HUD and six VFX slots previously limited to preview. The active action, class, map and equipment determine which artwork appears. Device-specific art verification is `Pending`. [Builder slots](../tool/world_editor/studio.js) · [Runtime registry](../lib/engine/world_art_assets.dart)

**Local follow-up** · `Unit-Tested` · Combat variants keep inheritance through retirement. The standard debug APK source restores cached assets, reuses verified files after interruption, and stages replacement sounds together. The Studio stores document and media drafts per tab and verifies restored upload digests. [Current evidence](BUILDER_PIPELINE_REVIEW.md#roadmap-verification--2026-12-30)

## Asset library

**29 December 2026 · `Implemented` and `Unit-Tested` locally.** The candidate starts at GitHub `cd98cb4` with world 74, manifest 53 and eight attached files. Public rollout and Android device verification are `Pending`.

- **Scene → select map → Map background in Assets** opens the corresponding background. For a new map, verify the image in Scene and publish both the world and the asset. Build 14 already resolves the new map ID.
- **Assets → + Add asset** offers eight types. **Use for** lists available slots, character outfits and a library preview option. Choose a unique ID for a preview, then **Choose file**. The Builder stores these files in `builderPreviews`. Use **Duplicate** to copy one file and its settings into an available compatible slot, then publish that slot. Independent action strips have separate entries. A new enemy, skill or sound trigger requires a gameplay binding.
- **Edit** changes the card name and category while keeping the stable game ID. Replace the file in the Inspector. **My categories** supports creation, rename and deletion. **Publish categories** saves these changes independently. **Publish asset + categories** also saves the selected slot. Removing a category clears its memberships and preserves its files.
- **Delete** stages removal of the selected entry. **Undo** restores its metadata and pending file. **Publish deletion** removes that one published entry. Shared files stay available. Built-in slots remain available for replacement. A full image refresh restores the next fallback. Restart the standard APK after removing a sound override. Unpublished changes and undo history live in the current tab.

The simulated GitHub store took the real three-map configuration from asset revision 53 to 54 with a sample `world.shadow_forest.bg`, reopened it and removed it at 55. World 74 and the eight original entries matched exactly. These two higher revisions exist only in the simulation. A Flutter test observed the custom background pixel, zero preview WAV downloads and removal after a complete refresh. 43 Builder tests, 50 targeted Flutter tests and 23 delivery parity cases passed. Capability drift and delivery content checks passed. [Builder tests](../test/studio_publish_test.cjs) · [Renderer and sync](../test/asset_sync_test.dart)

The candidate changes `docs/index.html`, `docs/editor.css` and `docs/studio.js`. Roll back the interface by reverting the Builder-only change on the latest delivery branch. A deleted override can be restored by republishing its retained file at a higher manifest revision. [Schema](../gdd/06_DATA_SCHEMA_AND_MULTIPLAYER.md#4-assets-tools--launch-scripts)

## What reaches the game

| Assets category | Current local Android behavior | How to check |
| --- | --- | --- |
| Maps · 2 | City and wilderness use terrain-specific framing. Scale and anchor controls are hidden for backgrounds. | Stage a background, switch to Scene and select the matching map. Check the edge of the walkable island. |
| Props · 10 | The portal skin uses its own art. Other props resolve full ID, short ID, skin, fountain alias, then kind. Gate Arch uses `prop.gatearch`. | Stage a fountain and inspect the city plaza. Check the feet after resizing a prop. |
| Monsters · 11 | Idle, movement and hit use the matching strip or atlas. The boss uses attack during the slam warning. Frost Lancer uses `enemy.frostelf`. Sprites retain HP and elite labels. | Compare moving, stationary and damaged enemies. Ordinary monster attack, dash and death rows are previews. |
| Characters · 7 | Four hunter classes use idle, walk, dash and skill actions. Slash and storm can use attack. Domain can use cast or attack. Three portraits use static images. | Try the novice master sheet in Combat preview. In Android, check the equipped class and rarity. Hunter hit, death and arise rows are previews. |
| Shadows · 3 | Soldier, knight and commander select idle, walk, attack and hit. A damaged shadow retains its HP bar. Elite knight falls back to soldier without a dedicated slot. | Map distinct rows, summon a shadow in a Gate and compare movement, attack and damage. Dash and death rows are previews. |
| HUD · 14 | The HUD registry reads primary, secondary and minimap frames and four currency icons. The Forge shows the shard icon and Character uses the six equipment slots. | Use transparent centers for ring art. Check the cooldown, tap and fallback after removal. |
| VFX · 8 | Slash and Dagger Storm use the arc and projectile painters. Dash, domain, extraction, level-up, hit and enrage emit transient visual effects. | Compare a Storm cast with enemy fire. Verify effect expiry and fallback when art is missing. |
| Audio · 6 | Slash, crit, dash, domain, arise and level up trigger the SoundPool channel. A new clip replaces the old ID after a successful load callback. | Check the cue with sound enabled. Failed decode, timeout or invalid size should keep the previous clip. Real playback is `Pending`. |

Additional outfits use `char.hunter.<class>.armor_<rarity>` or `weapon_<rarity>`. Rarities are common, uncommon, rare, epic, legendary and mythic. Other custom outfits are previews. The two former mixed-case IDs failed the schema 1 slot rule. Re-stage those files in the lowercase slots on a compatible build. [Painter](../lib/engine/dungeon_painter.dart) · [Rig](../lib/engine/procedural_rig.dart) · [HUD](../lib/ui/hud/hud_status_cluster.dart)

## Editing and delivery

**29 December follow-up** · The local Audio inspector adds AR/EN PCM limits and keeps the previous staged WAV after an invalid upload. Opt-in debug build 12 stages WAV overrides with the complete snapshot and restores them at launch, including offline. An omitted override restores the APK cue. Device playback is `Pending`. [Tests and acceptance](BUILDER_PIPELINE_REVIEW.md#wav-staging-and-offline-recovery)

- **Assets → slot → Choose file** stages a local replacement. Images must decode and fit 4 MiB. WAV files need a RIFF/WAVE header and at most 2,000,000 bytes. A failed read retains the earlier stage. A later selection wins when reads finish out of order.
- **Map Master Sheet Cells → action → cells → Apply Mapping** preserves one-row sheets and checks cell bounds. A separate pending strip blocks replacing that action. Mapped rows share the base media, grid, anchor and scale. FPS and loop can vary per action. The frame count follows the assignment. A mapped row resolves to the base file for upload and publishing.
- **Save staged file** downloads the digest-named file. **Export manifest.json** writes a snapshot that references staged files under `content/assets/files/`. Save each referenced file separately. A new slot needs media before export. A hosted publication commits one selected slot and its media after checking the loaded revision.
- In standard feed mode, Android checks size and any declared SHA-256 before decoding. A bad entry fails independently. Only a complete refresh retires removed image slots and saves a new manifest. The debug bundle path stages all required media before launch-time activation. [AssetSync](../lib/engine/asset_sync.dart) · [Development bundle mode](../gdd/GITHUB_CONTENT_DELIVERY_PLAN.md#development-bundle-mode)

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
