# Shadow Gates · Game Engine Master Plan

**28 December 2026 · Android landscape · 2.5D · Flutter / CustomPainter**

Track implementation progress, task dependencies and model handoffs in [task.md](../task.md).

The current [Game Builder](https://taedj.github.io/Shadow-Gates/) is the starting point. The engine will let a designer build a playable area, populate it, define its rules, test it and update a phone from one project. A developer or coding assistant will work on the same definitions. An edit made on either side must survive a round trip through the other.

**Evidence** · Local Builder controls and Android consumers are `Source-Verified` and partially `Unit-Tested`. Follow the [current handoff](../task.md#handoff-between-models) for the remaining two-way editing and activation checks.

| If you want to… | Start here |
| --- | --- |
| Make a change today | [Current controls and limits](#current-controls-and-limits) |
| Work with any coding assistant | [Assistant workflow](#assistant-workflow) |
| See how the systems connect | [Project ownership](#project-ownership) and [synchronization](#synchronization) |
| Design a new feature | [Capability contract](#capability-contract) and [authoring experience](#authoring-experience) |
| Start implementation | [Milestones](#milestones) and [first acceptance run](#first-acceptance-run) |

## Current controls and limits

The public Android debug baseline is `1.0.18+19`. GitHub main `26bebb7` contains world 92, manifest 69, catalog 1 and engine 11. The private campaign uses world 7 and engine 7 with build 18+. The public dev channel remains at revision 1 with world 68 and manifest 51. Main has no protection rule. Active revisions and playback on Android are `Pending`. [Delivery evidence](../audit/GITHUB_DELIVERY.md#android-build-19-and-hosted-builder) · [Private campaign](SOLO_CAMPAIGN_ROADMAP.md#delivery-sequence)

### Quick guide for the current Builder

The Builder groups its eight modes under **Map**, **Game content** and **Encounters & story**. Choose a table in the **Balance & text** sidebar. The source line shows the active document and revision. The local update adds **Builder manual** in the header and **Steps for this tab** beside the workspace hint. [Hosted Builder](https://taedj.github.io/Shadow-Gates/) · [Local manual in English and Arabic](../tool/world_editor/manual.html)

| Task | Existing route | How to check |
| --- | --- | --- |
| Create a monster | **Prefabs & combat → Prefabs → Monster and boss examples → Create prefab**. Edit the labels and base stats. | Select it by name in Waves. Bosses appear in Captain prefab or Boss Prefab. Compare the ID to distinguish copies. |
| Create a patrol | **Scene → + Add spawn**, then **Waves → Camp examples → Lookout patrol → Create camp draft**. Set the combat map, captain and optional pack, patrol and bell positions. | Review Route preview before enabling the camp. Compare the reinforcements with and without silencing the bell on Android 17+. |
| Create a dungeon route | **Scene → + Dungeon map**, then **Waves → unused rank → Dungeon entrance → Dungeon map → Add two rooms**. Use the default room names and an empty, disabled rank. | Review the checkpoint, boss and exit. Export world and engine together for a compatible development bundle. [Example and delivery steps](../tool/world_editor/manual.html#dungeons) |
| Compare the draft, published files and Android | **Scene or Assets → Inspector → Content revisions → Check GitHub** in local source. | Paste the active report from debug Android Settings. [Build 12 and comparison steps](GITHUB_CONTENT_DELIVERY_PLAN.md#compare-revisions-in-the-builder) |
| Change a map or hide a portal | **Scene → choose map → Objects → select object**. Drag outside the oval to park it. Use **Add object** or **Delete object** for placement changes. | Check the marker and attached body. Moving an original travel door outside deactivates that route. A decorative portal alone creates no connection. |
| Link travel gates | **Scene → + Add spawn → + Add gate → Door linker**. Choose the current map or another map and select an arrival. | Use **Show arrival**, reopen the export, then travel through each gate on Android build 14. [Route contract](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5) |
| Duplicate a map | **Scene → select map → Duplicate map → enter a unique ID** in the local Builder. | Check the copied portals and both new travel gates. Export for Android build 14 or later. [Map contract](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5) |
| Rename a map | **Scene → select map → Rename map → Save draft → Review text** in the local Builder. | Check both translations, then publish or export strings.json. Check the HUD, travel prompt and minimap on build 15. [Display names](WORLD_MAP_CONTRACT.md#map-display-names) |
| Set a new map background | **Scene → select map → Map background in Assets → Choose file** in the local update. | Check the preview in Scene. Publish the map and its background separately for Android build 14. |
| Manage assets | **Assets → + Add asset → Asset type → Use for**. Choose a free game slot or a library preview. Hunter outfits are under Characters. | Select a card to **Edit** the display name or category, **Choose file** to replace media, **Duplicate** to reuse it, or **Delete → Undo / Publish deletion**. [Local library checks](../audit/BUILDER_ASSET_REVIEW.md#asset-library) |
| Organize assets | **Assets → My categories → + Add category**. Select a category to edit or delete it. | **Publish categories** saves the category list. Deleting a category keeps its assets under their game types. |
| Set a prop image | **Scene → Objects → select object → Open object slot in Assets → Choose file**. Adjust Anchor X/Y and Scale. | Return to **Scene** and check the displayed slot and ground contact. Use **Collision → Test walk** to verify the footprint. [Calibration and slot order](WORLD_MAP_CONTRACT.md#scene-and-assets) |
| Orient placed artwork | **Scene → Objects → select object → X tilt / Y turn / Z roll**. | Check the ground pivot in Scene. X/Y require Android build 12. [Placement contract](WORLD_MAP_CONTRACT.md#scene-and-assets) |
| Set actor viewing angles | **Assets → actor → Map Master Sheet Cells → Facing view**. | Assign cells for each action and inspect the animation preview. Upload front and back artwork for those views. Runtime support targets Android build 12. [Facing contract](WORLD_MAP_CONTRACT.md#actor-facing) |
| Block movement around artwork | **Scene → object → Draw hitbox** or **Collision → Circle / Box / Chain Line / Pen → Attach to**. Trace the feet of the object. | Use **Test walk** on both sides. Move the object and repeat. Check dashes and corners in Android preview. |
| Share a collision shape | **Collision → Attach to → Share hitbox**, then **Scene → object → Attach shared hitbox**. | Edit the shared shape and check both placements with Test walk. Detach for an independent override. |
| Paint terrain | **Collision → closed shape → Role → Terrain mask → Surface**. | Use Test walk to read the speed. Use schema 6 debug import or a compatible bundle on build 16+. |
| Set a timed dungeon entrance | **Waves → rank → Dungeon entrance → Scene spawn**. Set open and closed seconds. | Check the cycle preview and the minimap. Approach the entrance and confirm the rank. Choose **Menu only** to remove it. |
| Move a Gate after a clear | **Waves → rank → Dungeon entrance → Roaming Gate → + Replacement**. Select a private dungeon and overworld spawns, weights and delay. | Build 17+. One active Gate per rank. The first roaming pool enables physical admission across the campaign. Check the preview and walk to each location. Remove the guide before removing the last replacement. |
| Sell guide travel | **Waves → rank → Roaming Gate → Main City guide**. Choose an interactive city NPC, guide landing, fare and currency. Toggle **Offer ride** or choose **Walking only**. | E through A. Set zero for free travel. Test the fare and separate entry key, then reload at the destination. [Results](../audit/BUILDER_PIPELINE_REVIEW.md#roaming-gates-and-shadow-forest) |
| Make a walkable dungeon | **Scene → + Dungeon map**, then **Waves → rank → Dungeon entrance → Dungeon map**. Assign one room spawn per wave, then a checkpoint, boss spawn and exit. Enable the encounter. | Build 17+. Check the text preview for ordered coordinates. Duplicate a room and select a fresh spawn. Walk to the boss, retry and leave by the exit. [Route](WORLD_MAP_CONTRACT.md) |
| Report a rescue | **Waves → rank → Optional rescue / Report to / Survivor NPC / Rescue outcome**, then **Story → Quests → Count → Report dungeon to scout**. Choose a rank and default message. | Use two distinct interactive NPCs. Check both endings on separate saves. Unlink the quest before switching to **Wave arena**. [Checks](../audit/BUILDER_PIPELINE_REVIEW.md#ridge-hollow) |
| Add a rank trial | **Waves → source rank E–S → Dungeon map → Field trial / Story report → One-time XP limit**. Select an enabled camp or a report quest for that rank, or both. | Build 18+. Exit the dungeon and complete either the report or all camp evidence. Verify the next rank in the Journal. Both alternatives share one receipt, including the optional Red route around floor 30. Clearing both links removes the XP setting. [Evidence](../audit/BUILDER_PIPELINE_REVIEW.md#abyss-tower-and-the-architect) |
| Build a Tower arena | **Scene → + Dungeon map**, place the player at `start`, then **Waves → Abyss Tower → + Add floor band → Scene arena**. Choose the map, boss and enemy points. | Build 18+. Check a clear path from the player to each spawn. Choose **Generated** for the seeded pillar layout. Reopen the export and enter the selected floor on the compatible game. [Scene contract](WORLD_MAP_CONTRACT.md) |
| Tune Tower floors | **Waves → Abyss Tower → + Add floor band**. Set first and last floors, encounter rank, difficulty and reward ceilings, healing, hazards, gear odds and currency grants. Use **Test floor → Override this floor** for an exception. | Build 18+. Enable **Use on Tower floors** in the rank to use its authored waves. Preview the floor before and after the exception. **Delete rule** restores inheritance. A blank last floor extends to 1,000,000. [Rules](03_GATES_TOWER_AND_BESTIARY.md#3-infinite-abyss-tower-entertowerfloor) |
| Add classes and named items | **Balance & text → Classes & gear**. Create a class, set and Forge items. | Review the slot count. In Character choose the class, then craft and equip different pieces for the set bonus. |
| Check Forge salvage | **Balance & text → Loot & Forge → Forge Craft Costs**. Set the Gold and shard prices per rarity. | Private campaign 19 or standard 20+. Craft, reload, change the recipe and salvage. Each paid resource returns at most its original cost minus one. Free ingredients return zero. [Rules](04_ITEMS_LOOT_FORGE_AND_ECONOMY.md) |
| Trigger a reward | **Story → System Messages → One-time event**. | Set a map or counter, gold and keys. Reach the objective twice on one save and confirm one grant. |
| Customize the quick menu | **Prefabs & combat → HUD → Theme / Quick menu**. | Review the palette and order at both preview sizes. |
| Change map feel | **Map rules → Move speed × / Combat controls / Door interaction radius**. Edit the selected map. | Compare the same path or door at two settings. Speed affects walking and dashing. |
| Prepare a sprite | **Assets → slot → upload sheet → map action frames → preview → apply mapping**. | Check [Android slot and action support](../audit/BUILDER_ASSET_REVIEW.md), feet and frame order. **Attach & Publish to GitHub** writes to the public delivery repo. |
| Replace a sound cue | **Assets → Audio → choose a cue → Choose file**. Use the audio player to preview it. | The local Inspector shows PCM limits and flags incompatible WAV encodings. Test the cue after a cold restart on opt-in Android debug build 12. [Sound delivery](GITHUB_CONTENT_DELIVERY_PLAN.md#sound-effects-in-a-development-bundle) |
| Recover a Studio draft | **Open the edited tab → select a saved draft → Restore copy**. | Review newer remote edits before publishing. If the manifest has changed, stage the media again against its new revision. |
| Create a linked monster or boss | **Prefabs & combat → Prefabs → New variant**. Set overrides and leave inherited fields blank. | Edit the parent and check effective values. Retirement hides new suggestions. Replace child and wave references before deleting a template. |
| Author an encounter | **Waves → rank → Use encounter in game / Use on Tower floors**. Add enemies using built-in or monster prefab IDs. | Build 16+ queues excess enemies and uses the named boss and ordered HP phases. Choose standard, two rows or open under **Pillars**. Set **Arena seed** to repeat placement. |
| Place an NPC | **Prefabs & combat → Prefabs → Kind: NPC → Map → Scene spawn → Dialogue**. Enable the NPC. | The player sees it at the named spawn and receives the localized clue once. Build 16+. |
| Tune combat | **Prefabs & combat → Combat skills → Bind to action → Effect when bound**. | Build 16+ uses the selected strike, volley, area burst or heal with that action's cost and cooldown. Dash retains movement. Unbind to restore the original action. |
| Move HUD controls | **Prefabs & combat → HUD → Preview**. Drag buttons, change the secondary order or select larger labels. | Check both languages at 844×390 and 1280×720. Android adapts to device insets and reverts colliding placements. **Reset positions** clears overrides. |
| Customize class progression | **Balance & text → Skill Tree → Class limits / Upgrade first**. | Set a class cap and prerequisite. Switch classes and check earned ranks. Clear a class override to restore the shared cap. |
| Configure gear and key prices | **Balance & text → Loot & Forge → Gear slot / Quality % / Crystals per five keys**. | Build 16+ uses the same recipe and pack costs shown in the Android Forge and Shop. |
| Add an achievement or Codex page | **Story → System Messages → Show in Codex / Use as achievement**. | Fill both languages, select a counter and check the reward after save reload. |
| Reveal an optional route | **Scene → Door linker**, then **Story → Quests → Reveal shortcut on claim**. | Select an authored gate with an alternate path. Test both outcomes on separate profiles. The minimap and interaction prompt follow the saved claim. |
| Author a quest choice | **Story → Quests → Enable in Quest Book → Count → Choice group / After quest / Message on claim**. | Build 16+ awards one outcome per group. Check both choices on separate profiles. |
| Count one Gate rank | **Story → Quests → Count → Clear Gates by rank → Gate rank**. Enable the quest and set the target. | Build 17+ target. Verify the preview rank. Clear that rank before meeting an NPC, then claim once and reopen. A Tower win does not advance this counter. |
| Place a camp | **Scene → + Add spawn** on a combat map, then **Waves → + New camp**. Choose captain, rank, packs, patrol, optional alarm and reset delay. Enable the camp after placing it. | Build 17+ target. Check the preview route, first-pack extras and caps. Approach from both sides. Verify retreat and reset. [Example](../test/fixtures/solo_campaign/content/gameplay/engine.json) |
| Track a camp | **Waves → camp ID → Quest giver / Quest clues**, then **Story → Quests → Count → Camp clues and captain → Camp**. Enable the quest. | Check the total against clues plus one. Clear before talking to the NPC, then claim and reload. Unlink quests before deleting the camp. |
| Set a combat cooldown | **Prefabs & combat → Combat skills → built-in skill → Android cooldown**. Publish `engine.json` in an authorized channel. | Check the radial cooldown after a cast. The local Builder defaults match the four compiled base cooldowns. |
| Tune rewards or text | **Balance & text → Loot & Forge** or **AR / EN**. Use complete rarity weights and existing translation keys. | Check the 100% total, craft cost and both text directions. Catalog, strings and world have distinct publish actions today. |

In Android **Settings → Map updates** (all builds), revision/status is shown and a queued newer map has an explicit **Apply** action; each session keeps the revision it started with. For a private map test, export the JSON and use debug **Settings → Import world for this session**. Restore the session world after testing. The current hosted map **Auto-publish** writes directly to the public branch after a pause. Use a local copy for experiments. [Current publishing instructions](GITHUB_CONTENT_DELIVERY_PLAN.md#github-publishing-workflow) · [Map format](WORLD_MAP_CONTRACT.md)

### What connects today

| System | Current path and boundary | Next authoring capability |
| --- | --- | --- |
| Project and editor | [HTML](../tool/world_editor/index.html), [editor.js](../tool/world_editor/editor.js), [builder.js](../tool/world_editor/builder.js) and [studio.js](../tool/world_editor/studio.js) own separate pieces of state, validation and publishing. The [local publisher](../tool/publish_github.py) verifies the staged Pages files against source. | Verify the deployed package, show draft and delivery revisions alongside observed Android data, and unify document history and validation. |
| Maps and travel | The local Builder and Android build 14 or later accept [custom maps and named travel routes](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5). Duplication, internal portals, bilingual names and return travel passed local tests. | Hosted duplication and renaming, and phone acceptance are `Pending`. |
| Collision and projection | [SolidZone](../lib/core/models/solid_zone.dart), [simulation](../lib/core/systems/simulation.dart) and [projection](../lib/engine/iso_projection.dart) govern solids, boundaries and ground coordinates. Test walk has its own implementation. | Shared hitboxes and terrain masks are `Unit-Tested`. Device alignment is `Pending`. |
| Art, animation and audio | [Manifest](../lib/core/models/asset_manifest.dart) → [AssetSync](../lib/engine/asset_sync.dart) → [art registry](../lib/engine/world_art_assets.dart), [rig](../lib/engine/procedural_rig.dart), [overworld](../lib/engine/overworld_renderer.dart), [dungeon painter](../lib/engine/dungeon_painter.dart) and [SFX](../lib/engine/sfx_service.dart). Slots, sheet states, weather and WAV overrides have specific consumers; Builder and Android share prop/portal sizing, anchor, rotation and city-background resolution. | Reusable visual templates with pivots, layers, animation states, sound cues and measured memory costs. |
| Enemies, Gates and Tower | [GameCatalog](../lib/core/models/game_catalog.dart) owns tuning and odds. [EngineConfig](../lib/core/models/engine_config.dart) resolves floor bands, Scene arenas and encounters. Rank identities, AI patterns and the default scaling formulas are compiled. | Variants, waves, boss phases, layouts, roaming entrances and floor overrides are `Unit-Tested`. Custom Tower modifier rotations, guaranteed gear, first-clear chests and device playthrough are `Pending`. |
| Character and companions | [Stats](../lib/core/models/stats.dart), [shadows](../lib/core/models/shadow_unit.dart), simulation and [Character panel](../lib/ui/character_panel.dart) share progression. Some skill tuning is read from the catalog. | Class trees, unlocks, skill effects, costs, cooldowns, summons, extraction and evolution with derived-stat previews. |
| Items and economy | [Economy](../lib/core/models/economy.dart) and simulation consume drop weights and forge costs. [Gear](../lib/core/models/item.dart), crafting, modifiers, shop offers and reward formulas have compiled parts. | Named Forge items and sets, quality and Shop prices are `Unit-Tested`. Device verification is `Pending`. |
| Narrative and NPCs | [Quests](../lib/core/models/quest.dart), [achievements](../lib/core/models/achievement.dart), [Codex](../lib/core/models/codex.dart), story progression and interactions are substantially compiled. | NPC templates, dialogue choices, objectives, journal entries, repeat rules and visual events. |
| HUD, controls and languages | [Game screen](../lib/ui/game_screen.dart) → [HUD layout](../lib/ui/hud/hud_layout.dart), [joystick](../lib/ui/sg_joystick.dart) and [commands](../lib/core/models/commands.dart). [LocaleSync](../lib/engine/locale_sync.dart) supplies string overrides for [AppLocale](../lib/core/i18n/app_locale.dart). | Presets, anchors, icons, action bindings, themes and menu order are `Unit-Tested`. Device readability is `Pending`. |
| Engine Studio | [EngineSync](../lib/engine/engine_sync.dart) loads `content/gameplay/engine.json`. Build 16+ applies opt-in NPCs, waves, skill bindings, quests and HUD settings. The Canvas remains an approximate combat preview. | Independent new action behaviors, additional event handlers and device acceptance. |
| Launch, save and updates | [Startup](../lib/main.dart) defaults to five independent Android feeds. [Development bundle mode](GITHUB_CONTENT_DELIVERY_PLAN.md#development-bundle-mode) pins verified data, images and sounds at launch. [SaveStore](../lib/engine/save_store.dart) persists player state. [APK updater](../lib/engine/apk_update_service.dart) handles application releases. | Protected hosted promotion, Android acceptance and independent save migrations. |

### Findings that determine the order

1. **Progression compatibility** · M0.2 `Unit-Tested`. The previous reader rejected ranks above 3. Current source preserves earned ranks through 50 and applies the active catalog cap to gameplay. The panel and upgrade commands agree. Dash cooldown stays at or above 0.2 seconds. The fixed reader still needs Android rollout. [R-19](../audit/TECHNICAL_RISKS.md)
2. **Concurrent authors** · Maps, catalogs, strings and engine drafts support reviewed merges against loaded blob IDs. Studio saves document copies and staged media per tab in IndexedDB. Restoring a copy checks its original revision and media digest. Conflicting media requires re-staging. [Simulated GitHub tests](../test/studio_publish_test.cjs)
3. **Session revisions** · Standard build 16 caches verified media in Android private storage and stages replacements before swapping images and cues. Recovery can reuse files downloaded before an interruption. World, catalog, strings and engine feeds still refresh independently. Choose an isolated dev snapshot to pin all five together. [Sync services](../lib/engine/asset_sync.dart)
4. **Compatibility.** The Builder preserves legacy gate `mythicPct` and `monarchWill.perRankPct` fields. Edit drop odds in **Loot & Forge**. Monarch Will grants one slot per three ranks. Zones require `gameplay: true` on build 16+. [Catalog parser](../lib/core/models/game_catalog.dart) · [Zone roles](../lib/core/models/solid_zone.dart)
5. **Validation** · The [delivery generator](../tool/sync_delivery_validator.dart) packages the [five-feed validator](../tool/validate_content.dart) and Android parsers for GitHub Actions. Local parity is `Unit-Tested`. Hosted verification is `Pending`. [Capability generation](../tool/generate_capabilities.dart) covers map speed in JSON and the offline Inspector.
6. **Preview and command parity** · `GameCommand` round-trips `subEvolution` and `isHpPotion`. The Builder simulator has a separate update loop. Shared command replay and consumer coverage remain `Pending`. [R-14](../audit/TECHNICAL_RISKS.md)

## Assistant workflow

This applies to people, GPT/Codex, Gemini, Antigravity, DeepSeek and other coding tools. [AGENTS.md](../AGENTS.md) and [COMPASS](COMPASS.md) hold the standing rules. For a client that needs a manual project instruction, use this one line.

> Read gdd/COMPASS.md and AGENTS.md. Check the engine capability for my request first. Give me the exact Builder steps when supported. For new behavior, make it reusable, editable and tested in the same change.

1. Search by intent and synonyms in the current guide, then the generated capability registry when available. Confirm the actual field, runtime consumer and target build. A tab name alone is insufficient.
2. **Already supported** — answer with the shortest UI path, what to change and how to verify. If asked to do the edit, use the canonical content draft. Skip redundant implementation and APK builds.
3. **Partly supported** — explain the exact missing behavior. Reuse the closest component or action. Expose only the missing parameters and verify existing definitions still load.
4. **New behavior** — add a stable capability ID, typed contract and defaults, runtime handler, editor controls, preview, migration, localized help, documentation and tests together. Include one reusable example and the minimum compatible build. A new presentation of an existing mechanic should reuse that mechanic.
5. **Internal change** — keep a short reason for code-only work such as scheduling, renderer internals or Android permissions. Surface designer-relevant settings through the same contract. For existing unregistered work, report the gap and preserve the author's changes.
6. Record changed paths, base revision, tests, compatibility and next action in the project evidence. Keep credentials, private drafts and player saves out of assistant prompts.

**Worked example** · “Make the wilderness slower” → **Map rules → Move speed × → 0.85 → Test walk**. “Make only the mud slow the hunter” → check for a speed zone. Until available, implement one reusable `zone.speedMultiplier` with enter/leave, overlap, dash and travel rules. Every future mud, ice or haste area then uses the Inspector.

Instruction discovery varies by client. Enforce the contract in checks shared by all contributors. A change touching a designer-facing Dart consumer must reference its capability and fixtures or declare the reviewed internal reason. CI should detect missing bindings, stale generated files and failed outcome tests. Human review catches new hard-coded behavior that automated checks cannot infer.

## Project ownership

Keep the existing game repository and public delivery repository. Assign each fact one editable home. The hosted editor cannot see uncommitted local Dart. A local preview reads the selected checkout. The hosted version follows published project revisions. Both must display exactly which version they loaded.

| Owner | Proposed location | Editable source and derived output |
| --- | --- | --- |
| Game project | `engine/contracts/` | Versioned JSON Schema, UI annotations, registered actions, defaults, migration descriptors and compatibility. Generate typed bindings, help, fixtures and a searchable capability index. |
| Game project | `lib/core/`, `lib/engine/`, `lib/ui/`, `android/` | Deterministic rules and behavior handlers, rendering, input, storage and host services. Keep Flutter dependencies out of the shared parser. |
| Game project | `tool/world_editor/`, `tool/validate_content.dart` | Editor source and validation entry point. Deploy an allowlisted, reproducible Pages package with its contract version. Compare output hashes and include styles and all scripts. |
| Hosted content | `content/` on `main` | The hosted Builder edits authored definitions on the same branch as game source and Pages. The [release batch](GITHUB_CONTENT_DELIVERY_PLAN.md#publish-the-apk-and-builder-together) preserves GitHub content updates. |
| Delivery project | `bundles/<id>/`, `channels/dev.json` | Immutable, generated output plus one small promoted pointer. Pin compatible source and contract revisions. Generate the bundled baseline in the game project from an explicitly selected known-good release. |
| Local only | Editor draft store and Android private storage | Recoverable drafts with a base revision, staged downloads, current and previous verified content, and separately versioned player saves. Public GitHub branches are visible to everyone. |

During migration, designate ownership per domain. An existing Dart constant stays authoritative until its export can reproduce current behavior. Then switch the reader and bundled fallback to the generated definition and retire the duplicate default. Compare old and new outcomes on the same seed before switching. Keep changes to unrelated systems small.

```mermaid
flowchart TD
  Contracts[Versioned contracts and handlers] --> Generate[Generate bindings, controls and help]
  Generate --> Editor[Game Builder]
  Generate --> Check[Shared validator and outcome tests]
  Generate --> Runtime[Android runtime]
  Editor <--> Draft[Authored content at a known base]
  Tools[Local project and coding assistants] <--> Draft
  Draft --> Check
  Check --> Bundle[Immutable tested bundle]
  Bundle --> Channel[Development channel]
  Channel --> Stage[Download, verify and stage privately]
  Stage --> Session[Snapshot selected at session start]
  Runtime --> Session
  Session --> Play[Simulation, rendering, HUD and audio]
```

## Capability contract

A capability describes one observable action or editable property. Store its stable ID, synonyms, data path, value type, range, units, default provider, dependencies, editor path, localized hint, runtime handler, supported operations, minimum build, migration and outcome fixture. Generate the catalog for both designers and assistants. Support search by display name, code symbol and data path.

**Example registry entry** · Proposed description of a current property. The field already works. The registry and fixture ID are design examples.

```json
{
  "id": "map.rules.speed",
  "aliases": ["movement", "walk speed", "dash speed"],
  "path": "/maps/{mapId}/rules/speed",
  "value": {"type": "number", "minimum": 0.1, "maximum": 5, "default": 1},
  "operations": ["set", "reset"],
  "inspector": ["Gameplay", "Move speed ×"],
  "helpKey": "builder.map.speed.help",
  "consumer": "GameSimulation._updateOverworldPlayer",
  "minimumWorldSchema": 3,
  "minimumAndroidBuild": 5,
  "outcomeFixture": "map_speed_walk_and_dash"
}
```

- **Defaults** · Implement fallback resolution explicitly. Resolve bundled definition → template → variant → local override. Reset removes only the override. Distinguish absence from `false`, `0` and permitted nulls. Show the final value and its source.
- **Types** · Reuse number, range, enum, reference, vector, transform, polygon, curve, color, localized text, weighted table and action-list editors. Custom tools such as the atlas picker use the same validation, undo and error reporting.
- **Stable identity** · Separate template, placed instance, media slot and runtime/save IDs. Preserve all legacy IDs. Rename a label freely. Duplicate with a fresh ID and remap internal links. Track references both ways. Detect cycles in inheritance.
- **Lifecycle** · Create, duplicate, edit, bulk edit, disable, move off-map, archive, restore, replace references and delete wherever meaningful. Report dependent scenes, saves and event nodes. Resolve required links or supply an alias/fallback in the same transaction. Keep inactive artwork and off-map objects legal.
- **Compatibility** · Tag capabilities by evidence and target build. Hide or explain unsupported controls. Preserve unknown optional fields on import/export. Open an incompatible major format in read-only recovery mode with export. Reject activation of unsupported required behavior.
- **Validation** · Structural schema checks run immediately. The same pure Dart parser and semantic checks run in the CLI, publishing pipeline and Android. Export generated editor constraints and golden fixtures for JavaScript. Require identical outcomes, diagnostics and stable canonical serialization. Sort keyed collections, preserve intentional order and numeric precision.

## Synchronization

### From either editing surface

1. **Open** a repository, branch and project version. Resolve a commit once and load its exact files with their blob IDs. Restore a draft only against its recorded base. Show `Source commit`, `Contract`, `Draft`, `Published` and `Active on device` separately. The phone supplies its own observed revision. Show unknown until evidence exists.
2. **Edit** through one command history. Record stable ID, field, old value, new value and transaction ID. Group pointer drags into one undo step. Autosave locally while typing. An optional connected mode syncs a valid draft to the selected branch after the existing three-second pause.
3. **Observe** external changes on focus, manual refresh and a rate-limited conditional check. For local work, first support explicit folder import/export and a diff. Later add an opt-in project watcher restricted to the selected data folder. Ignore self-writes by content hash. A clean draft can reload automatically. Preserve selection and view position.
4. **Reconcile** dirty work using base, local and incoming versions. Merge independent fields by ID. For the same field, deletion versus edit, ordered actions or binary changes, show both versions and a preview. Resolve per conflict, validate again and retain the losing draft until the result is saved. Never replace the old SHA just to make a write succeed.
5. **Commit** one coherent change. Use the loaded SHA for a single file. For multiple files construct one tree and commit with the reviewed base as parent, then move its branch by fast-forward only. Re-read on a race. Serialize writes per project. An interrupted request must check the remote result before retrying. Edits made during an upload stay dirty.
6. **Promote** a tested candidate. Build from the accepted commit, upload immutable media and definitions, then update the channel last. A newer accepted revision wins over a slow older job. Show the exact diff, affected scenes, build requirement and rollback target. Keep automatic development publishing configurable. Require explicit approval for public releases and destructive operations.

**Bridge between repositories** · Pin the generator, contract digest and compatible runtime build in the delivery metadata. Export only the public editor package, schema, fixtures, capability index and reviewed validation tooling. Run the complete runtime checks in the game project against that exact candidate if the public workflow lacks access. An isolated worktree can validate a clean candidate while preserving an artist's dirty checkout. Establish a read-only comparison before enabling writes.

**When code changes** · A registered parameter regenerates its inspector, search entry, defaults and help. New compiled handlers land in a compatible Android build before dependent content is offered to it. A raw Dart edit can be flagged for registration. Arbitrary source code has no reliable automatic conversion into visual controls.

### From GitHub to Android

The development index should contain a monotonically increasing sequence, immutable bundle ID, source commit, contract version, required capabilities, minimum build and a manifest digest. The manifest lists every required path, byte length, SHA-256, media type and dependency. Keep index trust separate from file integrity. Restrict origins and redirects, protect promotion credentials and plan signed release metadata for stable distribution.

M2.1 validates the local [bundle descriptor](../lib/core/models/content_bundle.dart) and promotion rules. M2.2 uses the opt-in [Android debug reader](../lib/engine/dev_bundle_sync.dart) for session pinning, WAV staging and offline fallback. M2.3 [reviewed promotion](GITHUB_CONTENT_DELIVERY_PLAN.md#review-and-promote-a-development-revision) verifies the source and exact output tree before advancing a channel. Media recovery, Git races and revision comparison are `Unit-Tested` locally. Hosted rollout and Android device checks are `Pending`.

1. On startup, open the last verified compatible local bundle or packaged fallback. Check for a newer index under a short deadline. A phone can play offline immediately.
2. Download missing files by digest into private staging. Enforce normalized relative paths, byte and file-count limits, decoded image dimensions, frame counts, audio duration, memory and disk budgets. Measure budgets on Android. Retain the current 64 KiB map, 128 KiB manifest and 4 MiB media-file limits until a measured replacement exists.
3. Validate all bytes, schemas, dependencies, save references and runtime capabilities. Decode or probe required media in isolation. Prepare sound and image handles separately. A failed candidate releases temporary resources and leaves the entire previous set available.
4. Persist the complete candidate and atomically move a small pointer. Recover from process death before or after that write. Keep the previous verified bundle until the new one opens successfully. Garbage-collect unreferenced blobs only after active sessions release them.
5. At play entry create one immutable `ContentSnapshot`. Give simulation, catalog lookup, renderers, strings, HUD and audio the same snapshot. A late download waits until the next session. The player may switch languages within the current snapshot. A temporary preview has its own snapshot and disposable save.
6. Show active and staged versions, failure reason and retry in Android debug Settings. To roll back, publish a higher channel sequence referencing a prior compatible bundle. Preserve installed saves and the per-device fallback chain. Keep old single-file readers on a compatible feed during migration.

**APK boundary** · Values, media, maps and event combinations supported by the installed build travel as data. New native APIs, parsers, action handlers, rendering primitives and input interactions require an Android update. Keep the existing GitHub Releases updater and Android installation consent separate from content delivery. Download declarative data only.

### Save compatibility

Keep player state independent of the current catalog. Store earned ranks and stable references even when a later catalog lowers the playable cap. Compute the current effective rank separately, show any suspended ranks and restore them on a compatible revision. Use a versioned historical validation envelope, explicit migrations and a safe lower bound for cooldowns. Make the panel, command checks and formulas read the same policy.

For retired records, retain a legacy representation for owned gear, preserve completed objectives and reward receipts, resolve renamed IDs via aliases, and move missing arrivals to a tested safe spawn. Validate the entire candidate before changing state. Keep the original save recoverable, including when migration fails or a newer format appears offline. A content rollback must never replay rewards.

## Authoring experience

**Workspace** · Keep the existing canvas central. Place the project tree and search on the left, a collapsible Inspector on the right, and a resizable tray for errors, references, history and play traces below. A top bar selects project, branch, scene and preview target. One search box finds “door”, “dash cooldown” or “quest reward” and opens the exact field. Default to common settings with advanced properties one click away.

**Every control** · Show a short description, units, default, current source, live effect and reset. Link an error to the offending object and show a repair. Allow incomplete drafts. Treat parking objects outside a zone as intentional. Reserve promotion failures for incompatible or unusable output. Keep undo available after validation errors.

| Example Inspector label | One-line help |
| --- | --- |
| Ground anchor | Place this point where the feet touch the ground so depth sorting stays consistent. |
| Attach to | Choose a prop to move its hitbox with it, or choose the map for a fixed wall. |
| Apply to template | Update every linked instance that inherits this property. Preview affected maps first. |
| Arrival | Select the destination spawn. The preview shows where the hunter can safely stand. |
| Once per save | Record the event receipt with its reward so reconnecting cannot pay twice. |
| Publish | Review exactly which changes the selected channel will receive and which builds can read them. |

### Proposed creator workflows

| Goal | Steps in the planned engine | Success condition |
| --- | --- | --- |
| Make a reusable forest ruin | **Assets → Import → Ground anchor → Collision → Save as template**. Place three copies and customize one. | Updating the shared visual preserves the local override and all footprints. |
| Add a large territory | **World → New map → Terrain and bounds → Spawn → Link doors → Route test**. Choose a minimap and weather. | Only the active area renders. Travel requires its door. Return, safe arrival, movement and minimap work at both ends. |
| Add a merchant | **Actors → NPC → Dialogue → Shop → Place → Test interaction**. Select stock and an existing currency. | Both languages display correctly. One purchase updates inventory and currency together. |
| Design a boss encounter | **Actors → Duplicate enemy → Behavior → Phase thresholds → Encounter → Simulate**. Add a reward pool. | The same seed reproduces waves, telegraphs, damage, completion and rewards. |
| Create a class skill | **Progression → Skill → Target → Effects → Cost and cooldown → Bind icon**. Preview minimum and maximum ranks. | Commands, HUD readiness, damage preview and save reload agree. |
| Open a hidden route | **Events → Enter zone → Has item → Open door → Advance objective**. Add a once-per-save receipt. | False conditions give a localized clue. A repeated trigger, interruption or reload cannot duplicate a reward. |
| Rearrange the controls | **Interface → Landscape preset → Drag anchors → Bind actions → Simulate two touches**. Preview Arabic and English. | Safe areas, thumb reach, independent touch ownership, icon labels and gameplay visibility pass. |

**Visual logic** · Start with a readable list of **When → If → Do → Otherwise** blocks. Give advanced users a graph view of the same document. Use registered types for triggers, conditions, targets and actions. Define scope, ordering, cancellation, persistent flags, deterministic randomness and atomic reward changes. Disallow unbounded cycles, impose per-tick work limits and provide a trace of the last event, failed condition and affected IDs. Keep arbitrary scripts, shell operations, network calls and file access outside the action catalog.

**Preview fidelity** · Label instant visual estimates separately from Dart simulation results and Android playtests. Use a seeded test character, time controls, safe reset, spawn selector, path and collision overlays, damage timeline, economy histogram and event trace. Start with the previews needed by each milestone. Keep the mobile HUD icon-first with localized accessibility labels. Arabic RTL and English LTR must preserve physical control positions, touch targets of at least 48 dp and usable play space at 844×390 and 1280×720.

## Milestones

Complete each exit test before making the next feature depend on it. Extend the existing editor and runtime incrementally. The browser hosts the Android authoring tool. The game stays on the Android 2.5D renderer. Public multiplayer remains `Blocked`. Preserve stable IDs and deterministic commands for the LAN prototype and possible future server work.

| Order | Deliverable | Exit test |
| --- | --- | --- |
| **M0 · Protect current work** | Capture fixtures from both repositories. Fix stale writes, save-rank compatibility and unsafe derived cooldowns. Mark unsupported controls. Align validators. | Two authors cannot lose edits. Save ranks 0, 3, 4, 10 and historical high values survive import, downgrade and offline restart. Invalid extremes give precise errors. |
| **M1 · Prove two-way editing** | Add the first contract, generated inspector and help, capability search, shared commands, deterministic export, external change detection and a draft diff for `map.rules.speed`. | [First acceptance run](#first-acceptance-run) passes in an isolated project. A stale generated file fails the check. |
| **M2 · Deliver one revision** | Reproducible Pages package, protected development channel, immutable bundles, complete staging, session snapshot, active revision display and rollback. | Missing second image, bad digest, full disk, interrupted activation, late download, obsolete build and older CI job each preserve a usable version. A→B→A works on one compatible APK. |
| **M3 · Templates and media** | Library, variants, placement overrides, sheet animation, visual layers, audio and shared hitboxes. | Duplicate, rename, inherit, override, reassign and delete with reference checks. Test removed and missing media offline. |
| **M4 · Worlds and routes** | Full map CRUD, chunks for large maps, terrain, masks, minimaps, spawn and travel graph, dungeon entrances and returns. | Create a third map from the UI. Walk, dash, cross a door, return, hide a portal and reload. Compare editor and runtime at thin walls, rotated shapes and seams. |
| **M5 · Actors and encounters** | NPCs, interactions, creature templates, encounter tables, boss phases, procedural layouts, Tower and dynamic Gates. | Author a new variant and encounter entirely through existing behaviors. Verify spawn caps, completion, failure and retry on a fixed seed. |
| **M6 · Builds and economy** | Classes, shadows, abilities, items, sets, recipes, shop, rewards, odds and progression curves. | Assemble a character build, craft, equip and respec. Validate formulas at every permitted boundary, seeded drop distributions and old saves. |
| **M7 · Narrative and logic** | Complete command serialization and mutation coverage, then dialogue, quests, events, achievements and Codex. | Build the hidden-route example. Test both branches, duplicate triggers, cancellation, interrupted rewards and replay. |
| **M8 · Interface and localization** | Safe HUD presets, action binding, menu layouts, icons, themes and full translation coverage. Localize every earlier feature as it lands. | Two-finger play, overlays, lifecycle, cooldowns, Auto-Battle and language switching pass at both reference sizes. |
| **M9 · Android rollout** | Profile large maps and sheets, storage, startup and frame pacing. Rehearse signed distribution and rollback when approved. | Verify on authorized Android hardware, record build, bundle and device evidence, recover offline and retain progress. Production signing remains `Blocked` under R-08. |

### First acceptance run

2026-12-27 · `Unit-Tested` locally on [schema 4, world 13](../test/fixtures/engine/world.json) from `804988a`. The [Builder harness](../test/studio_publish_test.cjs) preserved both maps across export, recovery, merge and rollback. Both CLIs accepted 0.85, 1.10 and 1.0 and rejected 5.1. [Simulation](../test/capability_m1_test.dart) used a 0.0001 tolerance for the walk and dash ratios and 0.000001 for city displacement. External changes enter via file import or a GitHub revision check. Automatic file watching and wider capability search remain `Pending`.

1. Copy the reviewed world to an isolated fixture. Record source commit, schema, map ID and the original value. Start with a 1.0 multiplier in the fixture. Keep the live map outside the exercise.
2. Change Northern Wilderness speed to **0.85** in the Inspector. Export, parse and reopen. Only the intended value and revision metadata may change. Unknown fields, parked objects, attached zones and the city must survive.
3. In a clean fixture lane, use the same input, actor, time step and distance from obstacles. Walking and dash displacement must scale to 85% within a declared tolerance. The city control run stays at its original speed.
4. Change the same data to **1.10** through the project checkout. A clean Builder reload shows 1.10 with its source. During a local 0.90 draft, a competing 1.20 edit opens a conflict. A concurrent change to an unrelated name merges cleanly.
5. Exercise undo, redo, recovery after closing, invalid values, duplicate retry, an in-flight edit and a simulated stale SHA. Compare editor, CLI and Dart outcomes. Revert the fixture and confirm a clean semantic diff.
6. At M2 repeat the accepted edit on a development channel. Verify the phone's active bundle, late-update deferral, offline restart and rollback. Use one compatible APK for repeat data edits. Record Android evidence separately from automated tests.

### Checkpoints and recovery

Each milestone records source commit, contract and content revisions, affected capabilities, fixtures, actual results, build requirement and recovery procedure in [COMPASS](COMPASS.md) and the [risk register](../audit/TECHNICAL_RISKS.md). Use the existing [world](../test/world_editor_test.dart), [collision](../test/solid_zone_v4_test.dart), [sync](../test/content_sync_test.dart), [asset](../test/asset_sync_test.dart) and [HUD](../test/hud_design_system_test.dart) suites as starting points. Run the relevant checks during development and the full suite and analyzer before a planned Android build. Batch runtime updates at agreed phone-test milestones.

Keep each migration switch reversible until the new reader passes old fixtures. For an editor regression, restore the previous generated package and export any newer drafts. For a content regression, promote a known compatible bundle under a higher sequence. For a runtime regression, retain the previous supported content path until a corrected build is available. Preserve original saves and user-authored maps throughout.

Related design inputs include the [visual roadmap](../audit/GAME_BUILDER_AND_VISUAL_ROADMAP.md), [collision plan](../audit/COLLISION_STUDIO_MASTER_PLAN.md), [monster plan](../audit/MONSTER_BESTIARY_AND_SCALING_PLAN.md), [progression plan](../audit/PROGRESSION_AND_LOOT_MASTER_PLAN.md) and [GitHub delivery plan](GITHUB_CONTENT_DELIVERY_PLAN.md). Their feature ideas enter through this capability contract.

## Research applied

| Design choice | Primary references |
| --- | --- |
| Separate reusable typed data from runtime behavior. Support specialized inspectors for complex fields. | [Godot Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html) · [Inspector plugins](https://docs.godotengine.org/en/stable/tutorials/plugins/editor/inspector_plugins.html) |
| Keep template defaults and local overrides distinct. Give definitions and placed instances independent identities. | [Unity Prefabs](https://docs.unity.com/en-us/engine/6000.0/manual/working-with-gameobjects/prefabs) · [LDtk JSON](https://ldtk.io/docs/game-dev/json-overview/) |
| Use typed properties, hints, examples and explicit default resolution. Schema annotations describe a default and leave applying it to the application. | [Tiled custom properties](https://doc.mapeditor.org/en/stable/manual/custom-properties/) · [JSON Schema annotations](https://json-schema.org/understanding-json-schema/reference/annotations) |
| Begin visual scripting with readable conditions and actions. Keep one underlying event format. | [GDevelop events](https://wiki.gdevelop.io/gdevelop5/events/) |
| Tie each write to the loaded base and promote via fast-forward updates. Isolate verification from an active working tree. | [GitHub Contents API](https://docs.github.com/en/rest/repos/contents) · [Git references](https://docs.github.com/en/rest/git/refs) · [Git worktrees](https://git-scm.com/docs/git-worktree) |
| Generate typed serialization, validate inputs and keep downloaded content declarative. | [Flutter JSON serialization](https://docs.flutter.dev/data-and-backend/serialization/json) · [Android dynamic code loading guidance](https://developer.android.com/privacy-and-security/risks/dynamic-code-loading) |
