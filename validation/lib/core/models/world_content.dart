/// Deterministic static world content for the initial overworld regions.
///
/// Pure Dart, zero Flutter imports. `kInitialWorldContent` is keyed by
/// `Region.id` and describes `city_main` and `wilderness_north` only — no
/// additional initial regions or maps are introduced here.
///
/// Content is intentionally modest: procedural descriptions and stable
/// identifiers, not final art assets. Later milestones can swap draw
/// callbacks without touching this data model.
library;

import 'package:shadow_gates/core/models/world_object.dart';

class WorldCatalog {
  WorldCatalog._();

  /// Initial world content keyed by region ID.
  ///
  /// The returned map is unmodifiable; individual `WorldRegionData` objects
  /// and their `objects` lists are also unmodifiable.
  static final Map<String, WorldRegionData> kInitialWorldContent =
      Map.unmodifiable(_buildContent());

  static Map<String, WorldRegionData> _buildContent() {
    return {
      'city_main': WorldRegionData(
        regionId: 'city_main',
        groundPaletteId: 'slate_cobblestone',
        objects: [
          WorldObject(
            id: 'city_main_gate_portal',
            regionId: 'city_main',
            kind: WorldObjectKind.gateArch,
            x: 0.0,
            y: -3.8,
            radius: 2.5,
            height: 6.0,
            scale: 1.0,
            variant: 'hub_portal',
          ),
          WorldObject(
            id: 'city_main_plaza_fountain',
            regionId: 'city_main',
            kind: WorldObjectKind.building,
            x: 0.0,
            y: -8.0,
            radius: 2.0,
            height: 2.0,
            scale: 1.0,
            variant: 'stone_fountain',
          ),
          WorldObject(
            id: 'city_main_guild_hall',
            regionId: 'city_main',
            kind: WorldObjectKind.building,
            x: -6.0,
            y: 2.0,
            radius: 4.0,
            height: 5.0,
            scale: 1.0,
            variant: 'guild_hall_main',
          ),
          WorldObject(
            id: 'city_main_guild_hall_wing',
            regionId: 'city_main',
            kind: WorldObjectKind.building,
            x: 6.0,
            y: 2.0,
            radius: 3.0,
            height: 4.0,
            scale: 0.9,
            variant: 'guild_hall_wing',
          ),
          WorldObject(
            id: 'city_main_road_north',
            regionId: 'city_main',
            kind: WorldObjectKind.road,
            x: 0.0,
            y: -15.0,
            radius: 1.0,
            height: 0.2,
            scale: 1.0,
            variant: 'cobblestone_road',
          ),
          WorldObject(
            id: 'city_main_north_gate',
            regionId: 'city_main',
            kind: WorldObjectKind.gateArch,
            x: 0.0,
            y: -28.0,
            radius: 3.0,
            height: 5.0,
            scale: 1.0,
            variant: 'north_exit',
          ),
        ],
      ),
      'wilderness_north': WorldRegionData(
        regionId: 'wilderness_north',
        groundPaletteId: 'moss_ashen_soil',
        objects: [
          WorldObject(
            id: 'wilderness_north_trail_start',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.road,
            x: 0.0,
            y: 54.0,
            radius: 1.0,
            height: 0.2,
            scale: 1.0,
            variant: 'dirt_trail',
          ),
          WorldObject(
            id: 'wilderness_north_old_tree',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.tree,
            x: -22.0,
            y: 9.0,
            radius: 2.5,
            height: 8.0,
            scale: 1.0,
            variant: 'gnarled_oak',
          ),
          WorldObject(
            id: 'wilderness_north_standing_stone',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.rock,
            x: 5.0,
            y: 15.0,
            radius: 1.5,
            height: 3.0,
            scale: 1.0,
            variant: 'standing_stone',
          ),
          WorldObject(
            id: 'wilderness_north_pine_tree',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.tree,
            x: 15.0,
            y: -40.0,
            radius: 2.0,
            height: 7.0,
            scale: 0.9,
            variant: 'pine',
          ),
          WorldObject(
            id: 'wilderness_north_boulder',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.rock,
            x: -15.0,
            y: -35.0,
            radius: 2.0,
            height: 2.5,
            scale: 1.0,
            variant: 'ashen_boulder',
          ),
          WorldObject(
            id: 'wilderness_north_trail_marker',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.banner,
            x: 0.0,
            y: -45.0,
            radius: 0.5,
            height: 1.5,
            scale: 1.0,
            variant: 'wooden_signpost',
          ),
          WorldObject(
            id: 'wilderness_north_lookout_rock',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.rock,
            x: 12.0,
            y: -40.0,
            radius: 3.0,
            height: 4.0,
            scale: 1.0,
            variant: 'cliff_outlook',
          ),
          const WorldObject(
            id: 'wilderness_north_south_gate',
            regionId: 'wilderness_north',
            kind: WorldObjectKind.gateArch,
            x: 0,
            y: 56,
            radius: 3,
            height: 5,
            scale: 1,
            variant: 'south_exit',
          ),
        ],
      ),
    };
  }
}
