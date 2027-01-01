# Shadow Gates solo campaign and Builder roadmap

**P0–P5 · Unit-Tested locally** · The [private world](../test/fixtures/solo_campaign/content/maps/world.json) contains five overworld regions, seven walkable Gate dungeons and one Tower arena. Six regression journeys reach Red without the Tower, including three classes using starter gear and zero quest claims. The publisher verified standard build 19 and the hosted Builder at `26bebb7`. The campaign requires build 18+. P6 hardware acceptance is `Pending`. [Campaign evidence](../audit/BUILDER_PIPELINE_REVIEW.md#offline-campaign-acceptance) · [Public release](../audit/GITHUB_DELIVERY.md#android-build-19-and-hosted-builder)

This roadmap covers the opening Fracture saga. The [long-form plan](SOLO_CAMPAIGNS_AND_PROGRESSION.md) expands it to 12 central and 24 regional campaigns, progression through free exploration and a shared difficulty and loot budget.

[Campaign](#campaign-outline) · [Camps and dungeons](#three-kinds-of-encounter) · [Gates and guide](#roaming-gates-and-main-city-transport) · [Tower](#infinite-abyss-tower) · [Builder](#builder-authoring-workflow) · [Milestones](#delivery-sequence)

## The game loop

Start in Main City. Walk straight out of town or take a contract from someone in the world. Follow a road or clue, fight through a camp, and decide whether to investigate a Gate on the way. Come home with loot, turn in any contract, use the Forge, and unlock a new expedition. Keep the Abyss Tower as the place for short, repeatable arena fights and high-floor progression. Use Albion's exploration rhythm as a reference for how a route unfolds. Give Shadow Gates its own geography, stories, encounters and art.

**Start with a complete journey.** Build one scout, one trail, one camp, one walkable E dungeon and a return to the scout. Let a designer move a pack, change the boss reward and replay the journey from the Builder draft on Android before producing the other ranks.

## What the current project can support

The P5 baseline is `main` at `142b62f` with world 92, manifest 69, catalog 1 and engine 11. The table describes the original starting point. Hosted rollout and Android acceptance have their own evidence in the tracker. [World data](../content/maps/world.json) · [Current Builder controls](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits)

| Existing starting point | Proposed work |
| --- | --- |
| **Scene → + Add spawn → + Add gate → Door linker** already connects maps. Each of the three maps outside Main City has one placed object in world 92. Sahara has combat disabled. | Keep the travel doors and named returns. Add roads, obstacles, camp routes and landmarks. Enable combat in the Sahara campaign draft with safe arrivals and protected caravan stops. |
| **Prefabs & combat → Prefabs** supplies actor variants and NPC dialogue. **Waves → + New camp** reuses encounters and the map's combat rules. | Extend shared combat to rooms that open routes when cleared. [Simulation](../lib/core/systems/simulation.dart) |
| **Waves → rank → Dungeon entrance** links one timed spawn per rank. **Waves** also configures groups, caps, bosses and stages for arena fights. | Keep reusable monster groups, boss stages and Tower arenas. Add physical Gate placement pools, dungeon maps, room objectives and per-floor Tower rules. [Encounter controls](03_GATES_TOWER_AND_BESTIARY.md) |
| **Story → Quests** supports lifetime totals, prerequisites, choices, shortcut reveals, camp clues, captain credit and claim receipts. | Add the rescue outcome, physical exit and scout turn-in. [Quest Book](05_QUESTS_ACHIEVEMENTS_AND_UI.md) |

## Campaign outline

| Chapter | Place | Story and playable work |
| --- | --- | --- |
| 1 · The Missing Patrol | Main City → Northern Wilderness | A guild scout sends you to find a lost patrol. Follow three clues, clear a goblin camp from lookout to captain, and find the first E Gate. Its boss teaches a readable dodge and gives the first meaningful ARISE opportunity. Return to report what you found. |
| 2 · The Black Canopy | Shadow Forest | The patrol's notes point to hunters collecting Gate fragments. Clear a webbed camp, rescue a scout or recover a ledger, and follow the evidence into D and C Gates. The choice changes who helps you and which optional route opens. Both paths lead to the next chapter. |
| 3 · The Buried Road | Sahara | Reopen a caravan road by clearing camps around wells and ruins. Learn why the Obsidian Syndicate trades in Gate locations. B and A dungeons introduce optional elites, stronger hazards and rewards for exploring a side route. |
| 4 · The Architect | Revisit the three regions | Use clues assembled in the Codex to find S and Red Gates. Resolve the campaign at a final dungeon with a boss whose phases draw on mechanics taught earlier. After the ending, camps, Gates, gear sets, and the Tower remain replayable. |

Give each region a safe arrival, a readable main road, a landmark visible from that road, a camp that can be approached in more than one way, and a reason to make a return trip. Use the existing maps before expanding the world. Let the quest book name the next action and mark an area of interest. Reveal exact positions through discovery or paid transport. Introduce each combat mechanic in a small encounter before a boss uses it.

### First playable quest · The Missing Patrol

| Step | What happens on the map | What the author connects |
| --- | --- | --- |
| 1 · The empty watch | A Dawn Guild scout near the plaza asks why the northern watch missed its signal. The player accepts, leaves through the north door and arrives at the south end of the wilderness. | A repeatable conversation at `city_main`, a single quest ID and a search area near `wilderness_north/south_gate_arrival`. Returning early gives a hint. |
| 2 · Broken trail | A torn banner, an overturned cart and a cold fire lead toward the ridge. A survivor scratched a drawing of a bell into the cart. | Three distinct interactable clues, collectible in any order. Each updates the same journal entry and persists across map changes. |
| 3 · The bell camp | Defeat a lookout patrol. Take the ridge to silence the bell or attack the front and face reinforcements. Fight archers by the stores, then brutes at the stockade. The captain carries a guild badge with a second, unfamiliar seal. | Three packs, a one-use alarm, a capped reinforcement group and an elite captain. Link the badge to the captain's defeat. A player who cleared the camp early can recover the badge from the stores. |
| 4 · Below the ridge | The badge reacts near an E Gate. Fight through a collapsed tunnel and a guard room. Detour into a flooded store to free a patrol member. At the last firepit, dodge the Goblin Warchief's slam, defeat him and try ARISE. | Two required rooms, an optional rescue, a pre-boss checkpoint and an exit. The quest requires the clear. Extraction success and the rescue are optional. |
| 5 · The second seal | Return through the physical exit to the original ridge. At the guild, the survivor identifies the seal or the scout deciphers the badge. A new lead points to Shadow Forest. | One claim receipt, a Forest lead, a Forge introduction and a different follow-up conversation for the rescue. Show the rescued hunter at the guild on later visits. |

Target a first session of roughly 15–25 minutes, with safe stopping points after the camp and before the boss. Time a new player on Android before tuning distances, health or reward amounts. Returning players can follow a short recap and keep their existing rank access.

### Long campaign and replay

Plan for four opening chapters of four to six main quests each, two optional contracts per region and seven distinct dungeon routes. These are initial content targets. Reuse the existing rank identities, materials, boss names and Codex factions. Let players follow the same ranks through field discoveries and trials with no story quests active. [World lore and bosses](01_WORLD_STORY_AND_CODEX.md) · [Loot and Forge](04_ITEMS_LOOT_FORGE_AND_ECONOMY.md) · [Exploration progression](SOLO_CAMPAIGNS_AND_PROGRESSION.md#free-exploration-and-its-own-progression)

| Rank | Journey inside the Gate | Story or progression payoff |
| --- | --- | --- |
| E · Goblin Gate | Collapsed tunnels → guard room → firepit. Goblin Warchief. | Discover the second seal. Bring Scrap Iron to the Forge. |
| D · Spider Cavern | Cut web anchors to open a ravine crossing. A side nest holds a witness. Venomfang Alpha. | Trace the missing hunters and unlock an antidote supply route. |
| C · Lizardman Swamp | Navigate reed islands, open sluices and flank the flooded shrine. Swamp Tyrant. | A recovered ledger or witness reveals the caravan buyers. Teach class-specific tactics. |
| B · Ice Elf Tundra | A frozen breach beneath a desert well leads to a pass between shelters. Frost Sovereign. | Relight the caravan beacons. The restored road opens a safer return to town. |
| A · Demon Castle | Disable one of two furnaces to weaken a chosen boss attack. Baron Vulcan. | Recover the Syndicate's chart of Gate movements and a regional Forge design. |
| S · Shadow Citadel | Follow the patrol's old signals through mirrored halls. Gate Sovereign. | Assemble the Architect's coordinates from the Codex and open a path to Red. |
| Red · Abyss | Cross a fracture using the bell, sluice and furnace mechanics under a rotating affix. Monarch of Ruin. | Decide whether the Guild seals the route or leaves a guarded passage. Reflect the outcome in city dialogue and the memorial. Keep repeat runs available as echoes. |

**Progression proposal.** The current defaults require 10 E clears for D, then 15, 20, 25, 30 and 25 previous-rank clears. C also checks class, A checks sub-evolution and Red checks Tower floor 30. For the new paths, one previous-rank clear plus either a chapter objective or free exploration evidence satisfies the clear requirement. Red also accepts the story coordinates or an S-rank field expedition in place of floor 30. Preserve earned access and retain the existing progression rules for veterans. Move the existing **Balance & text → Gates** rank fields into **Gates & travel** alongside the new alternatives. Use the same eligibility result for the journal, guide and physical entrance. [Rank defaults](../lib/core/models/enums.dart) · [Unlock checks](../lib/core/systems/simulation.dart)

Simulate the shortest campaign and exploration routes without paid rides, random drops or optional Tower runs. Flag any rank where the player runs out of keys or required XP. Keep long-term rewards for mastering optional rooms, improving the Shadow Army, completing sets and climbing the Tower. [XP and key budget](SOLO_CAMPAIGNS_AND_PROGRESSION.md#xp-and-key-budget-for-the-opening-saga)

**After the ending.** A rotating guild board offers contracts on reachable camps and Gates. Recover a stolen caravan, silence all alarms, or defeat an elite under a weekly Red modifier. A cleared camp can become a temporary rest stop before new enemies occupy it. Save the rotation and use local progression so play continues offline. Keep permanent quest choices visible after the region resets.

## Three kinds of encounter

| System | What the player does | What the Builder controls |
| --- | --- | --- |
| Overworld camp | Enter through the perimeter, fight patrols and guards, then reach the camp captain. Optional supplies, prisoners or clues give the location a purpose outside combat. | Draw a camp area. Place packs, patrol waypoints, activation and retreat zones, captain and loot. Set an alive-enemy cap, objective order, reset policy, first-clear reward and repeat reward. |
| Gate dungeon | Walk through an entrance, corridors and rooms. Meet enemy packs along the way, find an optional branch, then face a boss in the last room. Leave through an exit that returns to the entrance marker. | Create a private dungeon map with its own terrain, art, collision and minimap. Link named rooms and corridors. Place spawns, packs, hazards, checkpoints, boss room and exit. Set required rooms, optional rooms, encounter presets and reward tables. |
| Infinite Abyss Tower | Fight waves in compact arenas. Clear a floor, collect the reward, then continue or leave. Boss floors mark progression. | Define floor bands and exceptions, choose or build arenas, assign wave and boss presets, tune scaling, set affix rotations, and control first-clear, milestone and repeat loot. |

Use one encounter definition for monsters, phases, spawn limits and loot references. Camps call it at an overworld location, dungeon rooms call it along a route, and the Tower calls it by floor. Keep room progression, camp reset and Tower floor progression separate in their respective runtime controllers.

### Camp and dungeon rules

- A camp activates nearby packs in a bounded area. Place enemies at authored points along the path, with optional patrols and ambush triggers. Enemies leash back when the hunter retreats. Shadows and auto-battle target only engaged enemies and respect walls and safe areas. A required final pack unlocks the captain encounter. Camp respawns wait until the hunter leaves the activation area and the authored cooldown passes. Story evidence and first-clear rewards stay recorded after a camp resets.
- Use continuous dungeon terrain with the existing map camera, joystick and minimap. Reveal explored corridors and mark the last checkpoint. Draw boss attacks with enough warning to dodge on a landscape phone. A door can require clearing a room, obtaining an instance objective or reaching a checkpoint. Verify the player can walk to the boss, retreat and exit. Required progress follows stable IDs for the dungeon, room and objective.
- Start with one authored route per rank and reusable room templates. Add weighted route variants and occasional side-room substitutions after the fixed routes play well. Keep the first clear of a story dungeon predictable.
- Pin the dungeon definition and seed on entry. Save at room checkpoints and after rewards with enough state to resume on Android. If the pinned version cannot be recovered, return the hunter safely to the entrance and reconcile paid entry and any recorded rewards under the run's saved policy. Retrying after defeat reopens the same unfinished Gate and reuses its instance or checkpoint. A completed run cannot pay twice.

## Roaming Gates and Main City transport

**World access.** Replace the player-facing **Enter Gate** rank menu with a **Gate Journal** for known ranks, clues and discovered entrances. Keep a separate Tower entry at the city spire or its keeper. Each new run requires an active Gate ID, proximity, rank access and the displayed entry cost. Check these in the simulation, including requests from shortcuts and the victory screen. Gate art, a clear rank label and a minimap marker make it readable once discovered. Use a distinct icon for permanent travel doors.

**Random placement.** Paint allowed areas and place candidate markers in Scene. Give each marker a rank pool, weight, prerequisite and safe return point. Use authored marker pools first so entrances land on tested, reachable ground. Configure a minimum and maximum active count per rank plus a map cap and spacing. Reserve a reachable slot for each current story objective. Draw additional ranks and locations by weight, excluding protected areas, solid ground, other portals, occupied markers and recently used positions. Persist the active Gate ID, rank, marker, dungeon and seed per save. Reloading preserves the result.

**After a clear.** Grant completion and retire the old Gate in the same saved transaction. Keep the hunter's exit anchored to the old entrance. After the configured delay, replace it with a Gate of the same rank at a different eligible marker on the same map or another reachable map. Prefer a position outside the current view. When no candidate qualifies, queue the placement and retry as maps unlock or markers free up. Validate at least two reachable alternatives for mandatory rotations. Pin the prologue E Gate to the ridge until its first clear. A Gate stays stable while the hunter travels to it or has a run in progress. Retreat and defeat keep the unfinished entrance available.

**Paid guide.** Add an NPC in Main City with configurable services for **E, D, C, B and A**. Each row sets a bilingual name, unlock rule, destination, currency (Silver or Gold), price including free, and whether the offer is enabled. The normal destination resolves to the current active Gate's safe arrival marker. The Builder can also choose an authored staging point for a service. Quote the fare and destination before moving the hunter. Recheck the active Gate and arrival on confirmation, then charge and move together. An unavailable or changed Gate prompts a fresh quote without taking payment. This fare covers transport. The hunter still confirms entry at the physical Gate, where any separate key cost is shown. Walking and discovering every campaign Gate remains possible without paying the guide. Reserve S and Red Gate access for exploration and story by default.

**Example ride.** A D Gate moves from the wilderness bridge to the forest mill. The guide offers “D · Forest mill · 60 Silver” with the separate key requirement visible. If two D Gates are active, show a destination choice. Confirming once saves the deduction and safe arrival together. A second tap reuses the same receipt. Reject an unaffordable quote or a blocked landing. Start the fare simulation with E at 20 Silver, D at 60 Silver, C at 100 Silver, B at 40 Gold and A at 60 Gold. Compare each fare with a typical clear and Forge costs before setting live prices.

## Infinite Abyss Tower

**P5 pilot · Unit-Tested** · The private rules cover 1–5, 6–15 and 16 onward. An exact floor 30 uses the Chamber of the Lens. The Builder resolves the selected encounter, map, base multipliers and rewards for a test floor. The table below describes longer-term content goals. Independent per-floor monster presets, custom affix rotations, lighting and audio overrides, guaranteed gear, first-clear chests and editable retry policies remain `Pending`. [Current controls](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits)

Keep short, wave-based arena fights and the existing current and best floor records. Give the author a floor list, an arena preview and a test-floor input. Store Tower settings separately from Gate rank defaults so the same monster can be tuned for a single floor without changing its campaign encounters.

| Illustrative floors | Arena and enemies | Difficulty and loot |
| --- | --- | --- |
| 1–5 | Training courtyard, open lanes, goblins and archers. A brute captain on 5. | Teach dodging, allow recovery between waves, award crafting materials and a one-time milestone chest. |
| 6–15 | Ruined gallery, rotating cover and web hazards. Mixed packs and a boss every fifth floor. | Introduce elite limits and staggered spawn timing. Preview crystals, Silver and gear rolls. |
| 16–30 | Split forge with frost and fire variants. A unique floor 30 guardian uses two phases. | Tune hazard damage separately from monster stats. Offer a floor 30 cosmetic and an optional Red access route. |
| 31 onward | Seeded arena pool, rotating modifiers and repeatable boss cycles. | Cap active enemies and movement speed. Tune health, attack and reward growth independently. Test floors 31, 100 and 1,000. |

**Builder controls.** Select an arena map with ground, scenery, collision, lighting, audio, effects and actor art from Assets. Place player and enemy spawn groups in Scene. Assign enemies, elites, bosses, wave delays, hazards and phases by reference. Set difficulty curves, per-wave healing, checkpoints, defeat and retreat rules, loot tables, guaranteed items, drop odds and first-clear receipts. Duplicate a band and override a single floor. Resolve each field from the exact floor, then its band, then Tower defaults. Show the source of each value and the resulting combat stats. Reject overlaps, missing fallbacks, unsafe spawns, non-finite scaling and unreachable bosses. Offer the current compiled rules as a migration preset.

## Builder authoring workflow

| Workspace | Owns | Preview and validation |
| --- | --- | --- |
| **Scene** | Overworld, dungeon and Tower arena layouts. Props, terrain, routes, named spawns, patrols, rooms, Gate markers, hazards and exits. | Walk and dash at Android scale. Overlay safe arrivals, collision, patrol paths, room locks and minimap. Flag isolated rooms and overlapping interactions. |
| **Assets** | Bilingual categories, backgrounds, modular scenery, actors, props, hitboxes, directional sheets, effects, audio, and HUD slots. | Show references from Scene and encounters. Preview ground pivot, four facings, animation, sound and fallback. Replace media without changing stable references. |
| **Encounters** | Extend Prefabs & combat and Waves into one encounter editor. Edit inherited actors, patrol and aggro behaviors, packs, phases, camp reset and room conditions. | Preview with a selected player level and seed. Show enemy caps, combat actions, bosses and resulting loot. Reuse the same pack from camps, Gate rooms or the Tower. |
| **Story** | NPC dialogue, choices, quest chains, journal entries and linked actions. Support talk, visit, defeat a specific pack or boss, collect evidence, clear a Gate and return to the quest giver. | Show branching and prerequisites, missing translations and unavailable objectives. Reuse existing reward receipts and check both choices on a fresh profile. |
| **Gates & travel** | Rank pools referencing Scene markers, rotation rules, dungeon selection, unlocks, entry costs and guide fares. | Run seeded placement simulations over multiple clears. Check reachable candidates, safe return, stale booking, and currency charged. |
| **Abyss Tower** | Arena selection, floor bands, one-off floors, hazard and encounter references, modifiers, difficulty curves and caps, healing, entry, retreat, checkpoints and reward assignments. | Jump to a representative floor and preview scaled enemy health and damage, boss behavior and reward odds. Show fallback arena and rules for floors beyond the last authored band. |
| **Balance & loot** | Shared loot tables, named gear and sets, currencies, crafting, drops and repeat rewards. | Preview expected yields per route, rank and Tower band. Flag invalid odds, missing items, duplicate guaranteed payouts and runaway scaling. |

Give each definition one editable home. Scene places it, and its owning panel edits it. For example, tapping a Tower floor's boss opens its prefab in Encounters. Editing the prefab lists every affected room and floor. **Override this floor** stores a local adjustment, and **Reset to inherited** removes it. Replace older entry points with links to the owning panel.

Provide create, edit, duplicate and reference-aware retire/delete, plus undo and draft recovery. Each control shows its default, inherited value, Arabic and English help and minimum compatible build. Provide a single campaign validation view with links to the exact field and a seeded **Play from here** preview. Label approximate Builder previews accordingly and use Android for gameplay acceptance. [Shared authoring workflow](GAME_ENGINE_MASTER_PLAN.md#assistant-workflow)

### Example authoring run

1. Load the current GitHub `main` revision in the [hosted Builder](https://taedj.github.io/Shadow-Gates/). Create an isolated campaign draft with explicit draft, published and Android-active revisions. Confirm the draft targets the development channel before editing.
2. In **Assets**, assign the banner, alarm bell, goblin variant and boss sheet. In **Scene**, place the scout and clues, draw the camp boundary and drop spawn groups onto the road.
3. In **Encounters**, link the groups to the camp, set the alarm outcome and attach the captain and loot. In **Story**, reference those exact IDs, link the rescue and both turn-in lines, then check Arabic and English.
4. In **Scene**, create a private dungeon from a route template. Connect rooms, exit and checkpoint. In **Gates & travel**, assign the E route to the ridge and two replacement markers. Bind the city guide to the E service.
5. Validate, preview both approaches, export, reopen, then move one pack and change one reward. Reimport the result in code and reopen a code-side edit in Builder. Check stable IDs, unknown fields, draft recovery and conflict handling against the originally loaded revision.
6. On a compatible Android build, verify the pack has moved, the reward matches the edited amount, the exit returns to the ridge and the new E Gate appears elsewhere. Use a separate profile to check the other branch.

## Delivery sequence

P0–P2 form the first playable chapter in a private test world. P3 depends on a working physical return from P2. Prove relocation before multiplying routes in P4. Tower editing can reuse the encounter and loot definitions once P2 works. Complete P5 before switching the whole campaign to physical entry. Verify each stage locally and reserve P6 for acceptance of the complete Android journey.

| Milestone | Deliver together | Exit test |
| --- | --- | --- |
| **P0 · Campaign foundation** | `Unit-Tested` · An isolated two-map fixture exercises the overworld, Gate and Tower contexts, shared encounter, quest and equipment IDs and v1 save compatibility. | Simulated dev delivery, offline reopening, invalid rank rollback, veteran progress and one-time rewards pass locally. Device upgrade is `Pending`. |
| **P1 · The Missing Patrol** | `Unit-Tested` · Scout dialogue, three proximity clues, three packs, captain, quest tracker and camp editor. The badge is recorded on defeat of the captain, including an early clear. | Fresh-save frontal and silent approaches, unrelated kills, one claim, defeat, retreat, timers, replay and reload passed locally. [Evidence](../audit/BUILDER_PIPELINE_REVIEW.md#bell-camp) |
| **P2 · First walkable dungeon** | `Unit-Tested` · Ridge Hollow, two rooms, optional rescue, checkpoint, Warchief, physical exit, report and room editor. | Both reports, free exploration, simulated backgrounding, paid retries, stale revisions and one payout passed. [Evidence](../audit/BUILDER_PIPELINE_REVIEW.md#ridge-hollow) |
| **P3 · Gate discovery and guide** | `Unit-Tested` · Journal, one persisted Gate per configured rank, weighted rotation, delayed replacement, guide fares and physical entry. | Same-map and cross-map clears, blocked landings, stale quotes, locked ranks, insufficient funds and recovery passed. [Results](../audit/BUILDER_PIPELINE_REVIEW.md#roaming-gates-and-shadow-forest) |
| **P4 · Regional campaign** | `Unit-Tested` · Forest crossings, Sahara wells, beacons, B and A routes, optional Glassmaker, field trials and Caravan Guard gear. | Fresh free exploration and both caravan choices reached A. Repeated clears, rollback and guide travel passed. Duration and long-term balance are `Pending`. [Results](../audit/BUILDER_PIPELINE_REVIEW.md#the-buried-road) |
| **P5 · Tower authoring and endgame** | `Unit-Tested` · Three bands, single-floor exceptions, Scene arenas, separate difficulty and reward limits, S and Red dungeons, two memorial choices and seven physical Gates. | Builder arena creation and reopen, floor 1,000, defeat, retreat, payouts, blocked menu requests and both ways to Red passed locally. [Evidence and remaining controls](../audit/BUILDER_PIPELINE_REVIEW.md#abyss-tower-and-the-architect) |
| **P6 · Android campaign acceptance** | `Build-Verified` · Private APKs 18 and 19. `Unit-Tested` · Simulated upgrade, offline recovery, rollback, inventory and Forge limits, [60 journeys and 14,000 payouts](SOLO_CAMPAIGNS_AND_PROGRESSION.md#pilot-measurements). | `Pending` · Existing-save upgrade on Android, touch navigation, recovery, profiling populated maps and large sheets, human pacing and loot tuning. |

## Offline Android campaign

The campaign APK uses **Shadow Gates Campaign** or **حملة بوابات الظل** on Android. Package `com.shadowgates.shadow_gates.campaign` has a separate character and content cache. The private APKs in `build/campaign/` embed the same five campaign documents. Record **Settings → Copy active revisions for Game Builder** after Awakening and after each upgrade. Expect world 7 and manifest 1 on both builds. [Build helper and revision rules](GITHUB_CONTENT_DELIVERY_PLAN.md#development-bundle-mode)

1. On authorized hardware, start with `shadow-gates-campaign-18.apk` in airplane mode. Expect build and bundle 18. Check Arabic RTL and English LTR. Walk from Main City to Bell Camp and enter Ridge Hollow through the physical E Gate. Save at the Webbed Cellar hearth in D. Record keys, inventory, Gold and objective, then force-stop and reopen offline.
2. Upgrade in place to `shadow-gates-campaign.apk`. Expect build and bundle 19. The hearth, boss objective, balances and receipts should survive. The existing entry stays paid. Craft Glass Mail with the new build, restart and check the salvage payout of 11 Gold and zero shards.
3. Follow the story and exploration routes through Red. Check relocation, guide fares, both memorial arches on separate profiles and Tower floor 30. Record progress, drops, timings, touch targets and frame performance at phone and tablet sizes.
4. For a separate incompatible-route rehearsal, save at a paid checkpoint, issue a changed route at a higher private revision and restore the original at a still higher revision. Expect one refund, a safe return and retained receipts. Use the networked dev reader for a real interrupted download. Verify the standard APK upgrade over its own saved profile independently.

## Save, offline and publishing contract

**Compatibility.** New behaviors need a compatible Android build after 16. Assign the actual minimum build to each capability when its consumer ships. Keep legacy timed entrances and old saves readable. Treat a fixed entrance as a candidate when converting a draft, then require validated alternatives before enabling rotation. Let authors tune supported content through Builder updates after the compatible APK is installed.

Keep active Gate markers, quest decisions, camp first clears, dungeon checkpoints and reward receipts in the player's local save. Keep campaign authoring in GitHub. Package compatible world, campaign, art, encounter, loot and localization revisions as one validated snapshot. Start with the isolated development channel. Keep the last complete compatible snapshot locally, and stage new optional media and definitions before activation. Pin one revision during a run and switch at a safe boundary. Provide an Android report for the active revision. If a definition is missing after an upgrade or rollback, use an explicit replacement ID or a safe city recovery point and preserve completed rewards.

Each milestone pairs the actual Builder export with the shared delivery validator and an observable Android outcome. Exercise conflict recovery, stable IDs, interrupted downloads and both locales. Rehearse rollback by reissuing the last compatible snapshot at a higher revision. Check that recovered receipts prevent double charges or duplicate loot. Keep experimental fixtures out of the live world. The user runs the [publisher](../publish_github.bat) for approved rollout on `main`. [Delivery plan](GITHUB_CONTENT_DELIVERY_PLAN.md)
