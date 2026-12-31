# 01 — World, Story & Codex

**Solo P5 · Unit-Tested** · Nura’s chart points to a reversed patrol in northwest Shadow Forest. Fight through the Shadow Citadel and bring its lens to Ilyas in northern Watch Pass. He reads the bell, the sluice and the furnace as coordinates for the Red breach to the east. Recover the bell from the Monarch of Ruin. The keeper south of Main City plaza reveals who built the escape route. Seal the breach to open the west memorial arch to the patrol trail, or keep watch to open the east arch to Watch Pass. Echoes of the breach remain accessible in the northern wilderness. [Private chapter](../test/fixtures/solo_campaign/content/gameplay/engine.json)

**Solo P4 · Unit-Tested** · Follow the salt road north from Shadow Forest. Nura’s missing convoy leaves water skins and a marked wagon near Dry Well Camp. Trace both beacons, fight the watch and clear the Frozen Aqueduct. Use the wagons to reopen the sheltered well or the high road. In Twin Furnaces, look west from the anvil for the cartographer. Nura interprets the chart differently if the cartographer returns. Both endings point to the tower. [Dialogue and encounters](../test/fixtures/solo_campaign/content/gameplay/engine.json)

**Solo P3 and first P4 region · Unit-Tested** · Walk west from the north trail into Watch Pass and follow the north road to Shadow Forest. Salma tracks a convoy wheel, cut rope and Web Camp. With a D clear, choose the west ferry or east canopy bridge. Both banks remain reachable on foot. Report the C exit to Salma for a lead on the Sahara wells. Exploration before meeting her counts. [Private story](../test/fixtures/solo_campaign/content/gameplay/engine.json)

**Solo P2 · Unit-Tested** · At the ridge, enter on foot, clear the collapsed tunnel and guard room, then decide whether to search the flooded store. After leaving through the exit, rescued Mira waits by the guild and recognizes the seal. Otherwise, the scout makes a charcoal rubbing. Both reports point to Shadow Forest. The scout accepts earlier exploration once the badge quest is claimed. [Dialogue](../test/fixtures/solo_campaign/content/gameplay/engine.json)

**Solo P1 · Unit-Tested** · In the private [patrol world](../test/fixtures/solo_campaign/content/maps/world.json), meet the scout near the plaza or head straight north. Passing the torn banner, marked cart and cold fire records three clues in any order. The trail leads east to Bell Camp. Approach the lookout directly or circle east and silence the bell. The captain carries a badge with a second seal. The hunter can meet the scout after the fight and claim the same journal reward. The north trail also leads directly to `patrol_ridge_gate`.

**Build 16 · Story events** · In Story → System Messages, choose a map visit or a threshold for level, Gates cleared or items crafted. The first eligible event displays during exploration after pending dialogue. Its gold and key rewards and the receipt use one save update. A full balance defers the event. [Event tests](../test/engine_sync_test.dart)

**Build 16 · Journal and shortcuts** · A bilingual System Message can appear in the Codex and supply an achievement. A quest can reveal an authored gate by map and object ID. Claiming the chosen branch reveals the shortcut in the world, minimap and travel action. All destinations must remain reachable with every quest shortcut hidden.

**Build 16 · NPCs and discovery** · Place an interactive NPC at a named Scene spawn, select a System Message and choose the talk radius (0.5–10, default 2). The NPC follows the spawn. Entering range displays the localized clue once per save. A missing spawn suppresses the NPC until the matching world is available. Gameplay-enabled trigger and spawn zones use the prefab ID for the zone name. A trigger replaces the proximity check. A spawn zone limits visibility. Scene landmarks support separate Arabic and English labels, discovery radius and always-visible mode. [Map format](WORLD_MAP_CONTRACT.md)

> **Source files:** `lib/core/models/codex.dart`, `lib/core/systems/simulation.dart`, `lib/core/i18n/app_locale.dart`

## Independent overworld maps (M2.6 prototype)

**Quick menu → Return to city** restores the current city plaza spawn and retains discovered landmarks for the session in local source. A world replacement or progress reset clears discoveries. Gate retries and Tower floor changes retain the player's original map and coordinates until the instance ends.

The [map and travel contract](WORLD_MAP_CONTRACT.md) defines the active map, spawn points, doors, paths and markers. On-device movement and camera checks are `Pending`.

| Region ID | Bounds (X × Y) | Static content |
| :--- | :--- | :--- |
| `city_main` | `[-32, 32] × [-32, 32]` | Six objects including the dungeon portal at `(0, -3.8)` and north door at `(0, -28)`. |
| `wilderness_north` | `[-80, 80] × [-60, 60]` | Eight objects including the south door at `(0, 56)`, standing stone, old tree and lookout. |

`WorldCatalog.kInitialWorldContent` holds the palettes and ordered, immutable prop lists. Each map uses local coordinates and walk bounds inset by two units. Movement clamps independently on each axis.

The hunter starts at the city plaza. Within two units of the north door, the primary action travels to `(0, 53)` in the wilderness. The south door returns to `(0, -25)` in the city. The camera snaps within the destination bounds. The renderer draws the active map and sorts visible props by ground Y, priority and ID. Approaching a wilderness landmark within five units reveals it for the session.

The table describes bundled defaults. Android debug builds from build 3 use the latest validated [published world](https://github.com/Taedj/Shadow-Gates/blob/main/content/maps/world.json) available when play starts. Build 4 supports added, customized and deleted props in both maps. Moving a prop outside the map oval hides it and its linked marker, door or trail. Build 5 adds map or object collision, movement speed, door and discovery radii, combat controls and ground artwork per map. Walking and dashing respect solid boundaries. Arrivals search for clearance if the spawn is blocked. A [Game Builder](../tool/world_editor/index.html) preview overrides the session world.

**Scene → + New map** creates a playable map with two-way gates in the local Builder. Select **Map rules → Door linker** to review destinations before publishing. Choose **+ Add gate** and **+ Add spawn** on any map for independent routes. Build 14 and later support same-map portals and travel across maps. **Scene → Duplicate map** copies the layout and internal portals and adds a two-way connection to the source. [Map contract](WORLD_MAP_CONTRACT.md#game-builder-exchange-v5)

**Scene → Rename map** edits the name players see in Arabic and English. The stable map ID links travel, spawn points and background art. [Display names](WORLD_MAP_CONTRACT.md#map-display-names)

**World sources** · `lib/core/models/world_map.dart`, `lib/core/models/world_map_patch.dart`, `lib/core/models/world_object.dart`, `lib/core/models/world_content.dart`, `lib/core/systems/simulation.dart`

---

## 1. Story Progression Hints (Hub Banner)
Displayed along the bottom of the Hub screen (`GameSimulation.currentStoryHint` / `app_locale.dart`):

| Condition | English | Arabic |
| :--- | :--- | :--- |
| `totalGatesCleared == 0` | Prologue: Clear the E-Rank Goblin Gate to awaken your power. | المقدمة: امسح بوابة الغوبلن (رتبة E) لإيقاظ قوتك. |
| `totalGatesCleared < 3` | Act I: Extract a Shadow (ARISE) and challenge D/C-Rank Gates. | الفصل الأول: استخرج ظلاً (انهض) وتحدّ بوابات D و C. |
| `redGatesCleared == 0` | Act II–IV: Push toward S-Rank & survive a Red Gate: Abyss. | الفصول المتقدمة: اصعد نحو رتبة S واهرب من البوابة الحمراء. |
| `redGatesCleared >= 1` | Season Ready: Master Red Gates & prepare your Shadow Army for Co-op. | الموسم جاهز: أتقن البوابات الحمراء وجهّز جيش الظلال للتعاون. |

---

## 2. One-Time Story Dialog Cards (`StoryDialogCard`)
Tracked in `seenStoryIds` inside the save file so each card appears only once. Rendered as a slim, translucent top-edge bar so it never blocks combat.

| Story ID | Trigger | Title (EN / AR) | Body (EN / AR) |
| :--- | :--- | :--- | :--- |
| `prologue_enter` | Entering `GateRank.e` | `PROLOGUE :: THE SILENT SYSTEM` / `المقدمة :: النظام الصامت` | Abandoned in the Double Dungeon; a glowing interface chose you as its Vessel. Clear Gate waves, dodge red telegraphs, survive. |
| `first_boss` | First Boss wave spawns | `ACT I :: GATE SOVEREIGN` / `الفصل الأول :: سيد البوابة` | Dungeon ruler awakens! Watch for red slam rings, dash through with Shadow Step, then press `ARISE` on its shadow. |
| `first_clear` | First Gate cleared (`totalGatesCleared == 1`) | `SYSTEM :: AWAKENING COMPLETE` / `النظام :: اكتمل الاستيقاظ` | First Gate cleared. Visit the `FORGE` to salvage extra loot into Shadow Shards and guarantee-craft Epic or Legendary gear. |
| `red_gate_enter` | Entering `GateRank.red` | `WARNING :: RED GATE ANOMALY` / `تحذير :: خلل البوابة الحمراء` | The portal seals shut behind you. Only the strongest Hunters escape with Mythic relics intact. |

---

## 3. Codex Catalog (`CodexEntry.catalog`)
Displayed in **Quest Book → Tab 3 (`الأرشيف` / `CODEX`)**.

### World Lore (`codex_cat_world` / `أسرار العالم`)
| ID | Accent | Title (EN / AR) | Lore Text (EN) |
| :--- | :--- | :--- | :--- |
| `lore_fracture` | `#38BDF8` | The First Fracture (2024) / الشق الأول (2024) | Twelve years ago, seven Gates tore open the skies. Raw Mana awakened 0.4% of humanity into Hunters. |
| `lore_factions` | `#A855F7` | Dawn Guild & Obsidian Syndicate / نقابة الفجر واتحاد السبج | The Dawn Guild manages Gate permits and fair markets. The Syndicate monopolizes rare Gates and Silver mines. |
| `lore_system` | `#FACC15` | The Silent System / النظام الصامت | An interface bound solely to you after the Double Dungeon. Its true Architect remains hidden beyond the Red Gate. |

### Bestiary (`codex_cat_bestiary` / `موسوعة الوحوش`)
| ID | Accent | Title (EN / AR) | Lore Text (EN) |
| :--- | :--- | :--- | :--- |
| `mob_goblin` | `#4ADE80` | Goblin Stalker / غوبلن متسلل | Nimble scavengers of E-Rank stone ruins. Weak alone, deadly in swarms. |
| `mob_archer` | `#FB923C` | Ash Archer / رامي الرماد | Ash-cloaked sharpshooters who kite at range and fire glowing ember bolts. |
| `mob_brute` | `#94A3B8` | Iron Brute / الوحش الحديدي | Heavy armored giants with massive knockback resistance and crushing blows. |
| `mob_frostElf` | `#38BDF8` | Frost Lancer / رمّاح الجليد | Crystalline lancers of B-Rank Tundra who strike fast beside freezing rings. |
| `mob_boss` | `#EF4444` | Gate Sovereign / سيد البوابة | Ruler of the Gate. Enrages below 50% HP, widening slams and unleashing 10 violet orbs. |

---

## 4. Distinct Boss Names by Gate Rank (`boss_<rank>`)
| Gate Rank | English Boss Name | Arabic Boss Name |
| :--- | :--- | :--- |
| `E` | Goblin Warchief | زعيم الغوبلن |
| `D` | Venomfang Alpha | ألفا ناب السم |
| `C` | Swamp Tyrant | طاغية المستنقع |
| `B` | Frost Sovereign | سيد الصقيع |
| `A` | Baron Vulcan | البارون فولكان |
| `S` | Gate Sovereign | سيد البوابة |
| `RED` | Monarch of Ruin | ملك الخراب |
