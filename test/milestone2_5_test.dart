import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/camera/camera2d.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/world.dart';
import 'package:shadow_gates/core/models/world_map.dart';
import 'package:shadow_gates/core/models/world_object.dart';
import 'package:shadow_gates/core/models/world_content.dart';
import 'package:shadow_gates/core/systems/region_manager.dart';

void main() {
  group('Camera2D setViewport', () {
    test('valid viewport update preserves position and zoom', () {
      final c = Camera2D(positionX: 10, positionY: 20, zoom: 2.0);
      c.setViewport(800, 600);
      expect(c.viewportWidth, 800);
      expect(c.viewportHeight, 600);
      expect(c.positionX, 10);
      expect(c.positionY, 20);
      expect(c.zoom, 2.0);
    });

    test('zero viewport width is ignored', () {
      final c = Camera2D(viewportWidth: 800, viewportHeight: 600);
      c.setViewport(0, 600);
      expect(c.viewportWidth, 800);
      expect(c.viewportHeight, 600);
    });

    test('zero viewport height is ignored', () {
      final c = Camera2D(viewportWidth: 800, viewportHeight: 600);
      c.setViewport(800, 0);
      expect(c.viewportWidth, 800);
      expect(c.viewportHeight, 600);
    });

    test('negative viewport is ignored', () {
      final c = Camera2D(viewportWidth: 800, viewportHeight: 600);
      c.setViewport(-100, 600);
      expect(c.viewportWidth, 800);
      c.setViewport(800, -50);
      expect(c.viewportHeight, 600);
    });

    test('non-finite viewport is ignored', () {
      final c = Camera2D(viewportWidth: 800, viewportHeight: 600);
      c.setViewport(double.nan, 600);
      expect(c.viewportWidth, 800);
      c.setViewport(800, double.infinity);
      expect(c.viewportHeight, 600);
    });
  });

  group('Camera2D setProjectionScale', () {
    test('valid scale update preserves position and zoom', () {
      final c = Camera2D(
        positionX: 10,
        positionY: 20,
        zoom: 2.0,
        projectionScale: 30,
      );
      c.setProjectionScale(100);
      expect(c.projectionScale, 100);
      expect(c.positionX, 10);
      expect(c.positionY, 20);
      expect(c.zoom, 2.0);
    });

    test('zero scale is ignored', () {
      final c = Camera2D(projectionScale: 30);
      c.setProjectionScale(0);
      expect(c.projectionScale, 30);
    });

    test('negative scale is accepted (matches constructor)', () {
      final c = Camera2D(projectionScale: 30);
      c.setProjectionScale(-5);
      expect(c.projectionScale, -5);
    });

    test('non-finite scale is ignored', () {
      final c = Camera2D(projectionScale: 30);
      c.setProjectionScale(double.nan);
      expect(c.projectionScale, 30);
      c.setProjectionScale(double.infinity);
      expect(c.projectionScale, 30);
    });
  });

  group('Camera2D setBounds', () {
    test('valid bounds clamp position to edges', () {
      final c = Camera2D(
        positionX: 100,
        positionY: 100,
        viewportWidth: 20,
        viewportHeight: 20,
        projectionScale: 100,
        zoom: 1,
      );
      c.setBounds(minX: 0, minY: 0, maxX: 10, maxY: 10);
      final halfX = 20 / (2 * 100);
      final halfY = 20 / (2 * 100 * 0.66);
      expect(c.positionX, closeTo(10 - halfX, 0.01));
      expect(c.positionY, closeTo(10 - halfY, 0.01));
    });

    test('reversed bounds are normalized during clamping', () {
      final c = Camera2D(
        positionX: 50,
        positionY: 50,
        viewportWidth: 20,
        viewportHeight: 20,
        projectionScale: 100,
        zoom: 1,
      );
      c.setBounds(minX: 10, minY: 10, maxX: 0, maxY: 0);
      final halfX = 20 / (2 * 100);
      final halfY = 20 / (2 * 100 * 0.66);
      // Normalized bounds: min=0, max=10 → position clamps to [0+half, 10-half]
      expect(c.positionX, closeTo(10 - halfX, 0.01));
      expect(c.positionY, closeTo(10 - halfY, 0.01));
    });

    test('non-finite bounds are cleared', () {
      final c = Camera2D(boundsMinX: 0, boundsMaxX: 100);
      c.setBounds(minX: double.nan, maxX: double.infinity);
      expect(c.boundsMinX, isNull);
      expect(c.boundsMaxX, isNull);
    });

    test('partial bounds update leaves other edges unchanged', () {
      final c = Camera2D(boundsMinX: 0, boundsMinY: 0, boundsMaxX: 100, boundsMaxY: 100);
      c.setBounds(minX: 10);
      expect(c.boundsMinX, 10);
      expect(c.boundsMinY, 0);
      expect(c.boundsMaxX, 100);
      expect(c.boundsMaxY, 100);
    });
  });

  group('Camera2D snapTo', () {
    test('valid snap updates position and respects bounds', () {
      final c = Camera2D(
        positionX: 0,
        positionY: 0,
        boundsMinX: -5,
        boundsMaxX: 5,
        boundsMinY: -5,
        boundsMaxY: 5,
      );
      c.snapTo(10, 10);
      expect(c.positionX, 5);
      expect(c.positionY, 5);
    });

    test('snap inside bounds sets exact position', () {
      final c = Camera2D(
        positionX: 0,
        positionY: 0,
        boundsMinX: -100,
        boundsMaxX: 100,
        boundsMinY: -100,
        boundsMaxY: 100,
      );
      c.snapTo(3, -7);
      expect(c.positionX, 3);
      expect(c.positionY, -7);
    });

    test('non-finite snap is ignored', () {
      final c = Camera2D(positionX: 3, positionY: 4);
      c.snapTo(double.nan, 10);
      expect(c.positionX, 3);
      expect(c.positionY, 4);
      c.snapTo(10, double.infinity);
      expect(c.positionX, 3);
      expect(c.positionY, 4);
    });

    test('snap updates follow target so camera stays put', () {
      final c = Camera2D(followStrength: 10);
      c.setTarget(100, 100);
      c.snapTo(3, 4);
      expect(c.positionX, 3);
      expect(c.positionY, 4);
      expect(c.targetX, 3);
      expect(c.targetY, 4);
    });
  });

  group('Camera2D mutators preserve smoothing and zoom', () {
    test('setViewport does not reset zoom or follow target', () {
      final c = Camera2D(followStrength: 10, zoom: 1.5);
      c.setTarget(5, 5);
      c.setViewport(800, 600);
      expect(c.zoom, 1.5);
      expect(c.targetX, 5);
      expect(c.targetY, 5);
    });

    test('setProjectionScale does not reset zoom or position', () {
      final c = Camera2D(positionX: 7, zoom: 2.5, projectionScale: 30);
      c.setProjectionScale(60);
      expect(c.positionX, 7);
      expect(c.zoom, 2.5);
      expect(c.projectionScale, 60);
    });

    test('setBounds does not reset zoom', () {
      final c = Camera2D(zoom: 2.0);
      c.setBounds(minX: -10, minY: -10, maxX: 10, maxY: 10);
      expect(c.zoom, 2.0);
    });
  });

  group('AppLocale region keys', () {
    test('region_city_main English', () {
      AppLocale.setLanguage(AppLanguage.en);
      expect(AppLocale.t('region_city_main'), 'Main City');
    });

    test('region_city_main Arabic', () {
      AppLocale.setLanguage(AppLanguage.ar);
      expect(AppLocale.t('region_city_main'), 'المدينة الرئيسية');
    });

    test('region_wilderness_north English', () {
      AppLocale.setLanguage(AppLanguage.en);
      expect(AppLocale.t('region_wilderness_north'), 'Northern Wilderness');
    });

    test('region_wilderness_north Arabic', () {
      AppLocale.setLanguage(AppLanguage.ar);
      expect(AppLocale.t('region_wilderness_north'), 'البرية الشمالية');
    });
  });

  group('WorldObject construction and validation', () {
    test('WorldObject stores all fields', () {
      final obj = WorldObject(
        id: 'test_obj_1',
        regionId: 'city_main',
        kind: WorldObjectKind.tree,
        x: 5.0,
        y: -10.0,
        radius: 2.0,
        height: 5.0,
        scale: 1.0,
        variant: 'oak',
      );
      expect(obj.id, 'test_obj_1');
      expect(obj.regionId, 'city_main');
      expect(obj.kind, WorldObjectKind.tree);
      expect(obj.x, 5.0);
      expect(obj.y, -10.0);
      expect(obj.radius, 2.0);
      expect(obj.height, 5.0);
      expect(obj.scale, 1.0);
      expect(obj.variant, 'oak');
    });

    test('WorldObjectKind has all expected values', () {
      expect(WorldObjectKind.values, containsAll([
        WorldObjectKind.building,
        WorldObjectKind.tree,
        WorldObjectKind.rock,
        WorldObjectKind.gateArch,
        WorldObjectKind.banner,
        WorldObjectKind.road,
      ]));
    });
  });

  group('WorldRegionData immutability', () {
    test('objects list is unmodifiable', () {
      final data = WorldRegionData(
        regionId: 'city_main',
        groundPaletteId: 'slate_cobblestone',
        objects: const [
          WorldObject(
            id: 'obj_a',
            regionId: 'city_main',
            kind: WorldObjectKind.tree,
            x: 1,
            y: 2,
            radius: 1,
            height: 3,
            scale: 1,
            variant: 'v',
          ),
        ],
      );
      expect(() => data.objects.add(const WorldObject(
            id: 'obj_b',
            regionId: 'city_main',
            kind: WorldObjectKind.tree,
            x: 0,
            y: 0,
            radius: 1,
            height: 1,
            scale: 1,
            variant: 'v',
          )),
        throwsUnsupportedError,
      );
    });
  });

  group('WorldCatalog initial content', () {
    test('contains exactly two regions', () {
      expect(WorldCatalog.kInitialWorldContent.length, 2);
      expect(WorldCatalog.kInitialWorldContent.containsKey('city_main'), true);
      expect(
        WorldCatalog.kInitialWorldContent.containsKey('wilderness_north'),
        true,
      );
    });

    test('city_main content matches plan', () {
      final data = WorldCatalog.kInitialWorldContent['city_main']!;
      expect(data.regionId, 'city_main');
      expect(data.groundPaletteId, 'slate_cobblestone');
      expect(data.objects.length, 6);
    });

    test('wilderness_north content matches plan', () {
      final data = WorldCatalog.kInitialWorldContent['wilderness_north']!;
      expect(data.regionId, 'wilderness_north');
      expect(data.groundPaletteId, 'moss_ashen_soil');
      expect(data.objects.length, 8);
    });

    test('city_main has gate portal at (0, -3.8)', () {
      final portal = WorldCatalog.kInitialWorldContent['city_main']!
          .objects
          .firstWhere((o) => o.id == 'city_main_gate_portal');
      expect(portal.kind, WorldObjectKind.gateArch);
      expect(portal.x, 0.0);
      expect(portal.y, -3.8);
    });

    test('wilderness_north has trail start at (0, 54)', () {
      final trail = WorldCatalog.kInitialWorldContent['wilderness_north']!
          .objects
          .firstWhere((o) => o.id == 'wilderness_north_trail_start');
      expect(trail.kind, WorldObjectKind.road);
      expect(trail.x, 0.0);
      expect(trail.y, 54.0);
    });

    test('object IDs are nonempty and unique across the catalog', () {
      final ids = WorldCatalog.kInitialWorldContent.values
          .expand((region) => region.objects)
          .map((object) => object.id)
          .toList();
      expect(ids, everyElement(isNotEmpty));
      expect(ids.toSet().length, ids.length);
    });

    test('objects reference known regions and have valid placement data', () {
      for (final entry in WorldCatalog.kInitialWorldContent.entries) {
        final region = worldMaps[entry.key];
        expect(region, isNotNull);
        expect(entry.value.regionId, entry.key);
        for (final obj in entry.value.objects) {
          expect(obj.regionId, entry.key);
          expect(region!.bounds.contains(WorldPosition(obj.x, obj.y)), isTrue,
              reason: obj.id);
          expect(obj.radius.isFinite && obj.radius >= 0, isTrue);
          expect(obj.height.isFinite && obj.height >= 0, isTrue);
          expect(obj.scale.isFinite && obj.scale > 0, isTrue);
        }
      }
    });

    test('deterministic insertion order is stable across accesses', () {
      final first = WorldCatalog.kInitialWorldContent['city_main']!
          .objects
          .map((o) => o.id)
          .toList();
      final second = WorldCatalog.kInitialWorldContent['city_main']!
          .objects
          .map((o) => o.id)
          .toList();
      expect(first, second);
    });
  });

  group('WorldCatalog no accidental mutation', () {
    test('returned map cannot have entries removed', () {
      expect(() => WorldCatalog.kInitialWorldContent.remove('city_main'),
        throwsUnsupportedError,
      );
    });

    test('region data objects list is unmodifiable', () {
      final data = WorldCatalog.kInitialWorldContent['city_main']!;
      final originalLength = data.objects.length;
      expect(() => data.objects.add(const WorldObject(
            id: 'obj_b',
            regionId: 'city_main',
            kind: WorldObjectKind.tree,
            x: 0,
            y: 0,
            radius: 1,
            height: 1,
            scale: 1,
            variant: 'v',
          )),
        throwsUnsupportedError,
      );
      expect(data.objects.length, originalLength);
    });
  });

  group('RegionManager region lookup', () {
    late RegionManager manager;

    setUp(() {
      manager = RegionManager(kInitialWorld);
    });

    test('regionById returns existing region', () {
      expect(manager.regionById('city_main')?.id, 'city_main');
      expect(manager.regionById('wilderness_north')?.id, 'wilderness_north');
    });

    test('regionById returns null for unknown region', () {
      expect(manager.regionById('nonexistent'), isNull);
    });

    test('hasRegion returns true for known regions', () {
      expect(manager.hasRegion('city_main'), true);
      expect(manager.hasRegion('wilderness_north'), true);
    });

    test('hasRegion returns false for unknown region', () {
      expect(manager.hasRegion('nonexistent'), false);
    });

    test('neighborIds returns mutual neighbors', () {
      expect(manager.neighborIds('city_main'), ['wilderness_north']);
      expect(manager.neighborIds('wilderness_north'), ['city_main']);
    });

    test('neighborIds returns empty for unknown region', () {
      expect(manager.neighborIds('nonexistent'), isEmpty);
    });

    test('isInRegion checks the requested region bounds without activating it', () {
      expect(manager.isInRegion('city_main', 0, 0), isTrue);
      expect(manager.isInRegion('city_main', 0, -30), isFalse);
      expect(manager.isInRegion('wilderness_north', 0, -30), isTrue);
      expect(manager.activeRegionId, isNull);
    });
  });

  group('RegionManager active region and neighbors', () {
    late RegionManager manager;

    setUp(() {
      manager = RegionManager(kInitialWorld);
    });

    test('starts with no active region', () {
      expect(manager.activeRegionId, isNull);
      expect(manager.activeRegion, isNull);
      expect(manager.loadedRegionIds, isEmpty);
      expect(manager.lastTransition, isNull);
    });

    test('setActiveRegion activates city_main', () {
      manager.setActiveRegion('city_main');
      expect(manager.activeRegionId, 'city_main');
      expect(manager.activeRegion?.id, 'city_main');
      expect(manager.activeRegion?.type, RegionType.city);
    });

    test('setActiveRegion activates wilderness_north', () {
      manager.setActiveRegion('wilderness_north');
      expect(manager.activeRegionId, 'wilderness_north');
      expect(manager.activeRegion?.type, RegionType.wilderness);
    });

    test('loadedRegionIds includes active + neighbors for city_main', () {
      manager.setActiveRegion('city_main');
      expect(manager.loadedRegionIds, containsAll(['city_main', 'wilderness_north']));
      expect(manager.loadedRegionIds.length, 2);
    });

    test('loadedRegionIds includes active + neighbors for wilderness_north', () {
      manager.setActiveRegion('wilderness_north');
      expect(manager.loadedRegionIds, containsAll(['wilderness_north', 'city_main']));
      expect(manager.loadedRegionIds.length, 2);
    });

    test('resident and neighbor IDs are immutable ordered snapshots', () {
      manager.setActiveRegion('wilderness_north');
      final residents = manager.loadedRegionIds;
      final neighbors = manager.neighborIds('wilderness_north');
      expect(residents.clear, throwsUnsupportedError);
      expect(neighbors.clear, throwsUnsupportedError);

      manager.setActiveRegion('city_main');
      expect(residents.toList(), ['wilderness_north', 'city_main']);
      expect(neighbors, ['city_main']);
      expect(manager.loadedRegionIds.toList(), ['city_main', 'wilderness_north']);
    });

    test('setActiveRegion with unknown id leaves current unchanged', () {
      manager.setActiveRegion('city_main');
      manager.setActiveRegion('nonexistent');
      expect(manager.activeRegionId, 'city_main');
    });

    test('setActiveRegion twice to same id does not change', () {
      manager.setActiveRegion('city_main');
      manager.setActiveRegion('city_main');
      expect(manager.activeRegionId, 'city_main');
      expect(manager.lastTransition, (null, 'city_main'));
    });

    test('clear removes active region', () {
      manager.setActiveRegion('city_main');
      manager.clear();
      expect(manager.activeRegionId, isNull);
      expect(manager.loadedRegionIds, isEmpty);
      expect(manager.lastTransition, isNull);
    });
  });

  group('RegionManager transition callback', () {
    test('onRegionChanged fires on region switch', () {
      final manager = RegionManager(kInitialWorld);
      final transitions = <(String?, String)>[];
      manager.onRegionChanged = (from, to) {
        transitions.add((from, to));
      };

      manager.setActiveRegion('city_main');
      manager.updatePlayerPosition(0, -25);

      expect(transitions.length, 2);
      expect(transitions[0].$1, isNull);
      expect(transitions[0].$2, 'city_main');
      expect(transitions[1].$1, 'city_main');
      expect(transitions[1].$2, 'wilderness_north');
    });

    test('lastTransition records from and to', () {
      final manager = RegionManager(kInitialWorld);
      manager.setActiveRegion('city_main');
      expect(manager.lastTransition, (null, 'city_main'));
      manager.setActiveRegion('wilderness_north');
      expect(manager.lastTransition, ('city_main', 'wilderness_north'));
    });

    test('no transition when same region reactivated', () {
      final manager = RegionManager(kInitialWorld);
      final activations = <String>[];
      manager.onRegionChanged = (_, to) => activations.add(to);
      manager.setActiveRegion('city_main');
      manager.setActiveRegion('city_main');
      manager.updatePlayerPosition(double.nan, 0);
      manager.setActiveRegion('unknown');
      expect(activations, ['city_main']);
      expect(manager.lastTransition, (null, 'city_main'));
    });
  });

  group('RegionManager position resolution', () {
    late RegionManager manager;

    setUp(() {
      manager = RegionManager(kInitialWorld);
    });

    test('updatePlayerPosition inside city_main activates it', () {
      final result = manager.updatePlayerPosition(0, 0);
      expect(result, 'city_main');
      expect(manager.activeRegionId, 'city_main');
    });

    test('updatePlayerPosition inside wilderness_north activates it', () {
      final result = manager.updatePlayerPosition(0, -30);
      expect(result, 'wilderness_north');
      expect(manager.activeRegionId, 'wilderness_north');
    });

    test('crossing y=-20 seam from city to wilderness', () {
      manager.updatePlayerPosition(0, 0);
      expect(manager.activeRegionId, 'city_main');
      manager.updatePlayerPosition(0, -25);
      expect(manager.activeRegionId, 'wilderness_north');
    });

    test('crossing y=-20 seam from wilderness to city', () {
      manager.updatePlayerPosition(0, -30);
      expect(manager.activeRegionId, 'wilderness_north');
      manager.updatePlayerPosition(0, -10);
      expect(manager.activeRegionId, 'city_main');
    });

    test('shared boundary y=-20, x=0 owned by city_main (registered first)', () {
      manager.setActiveRegion('wilderness_north');
      expect(manager.updatePlayerPosition(0, -20), 'city_main');
    });

    test('position outside all regions retains last active', () {
      manager.updatePlayerPosition(0, 0);
      expect(manager.activeRegionId, 'city_main');
      final result = manager.updatePlayerPosition(100, 100);
      expect(result, 'city_main');
      expect(manager.activeRegionId, 'city_main');
    });

    test('position outside all regions with no prior active returns null', () {
      final result = manager.updatePlayerPosition(100, 100);
      expect(result, isNull);
      expect(manager.activeRegionId, isNull);
    });

    test('isWalkable true inside city_main', () {
      manager.setActiveRegion('city_main');
      expect(manager.isWalkable(0, 0), true);
    });

    test('isWalkable true inside wilderness_north', () {
      manager.setActiveRegion('wilderness_north');
      expect(manager.isWalkable(0, -30), true);
    });

    test('isWalkable false in inverted-T void corner outside all regions', () {
      manager.setActiveRegion('city_main');
      // (-30, 0) is outside city_main and not in any loaded neighbor (wilderness_north is y<=-20)
      expect(manager.isWalkable(-30, 0), false);
      expect(manager.isWalkable(30, 0), false);
      expect(manager.isWalkable(0, -25), true);
    });

    test('isWalkable true at seam x=0, y=-20 (city_main owns it)', () {
      manager.setActiveRegion('city_main');
      expect(manager.isWalkable(0, -20), true);
    });

    test('isInRegion false for unknown region', () {
      expect(manager.isInRegion('nonexistent', 0, 0), false);
    });
  });

  group('RegionManager deterministic ordering and safety', () {
    test('city_main object IDs are in deterministic order', () {
      final ids = WorldCatalog.kInitialWorldContent['city_main']!
          .objects
          .map((o) => o.id)
          .toList();
      expect(ids, [
        'city_main_gate_portal',
        'city_main_plaza_fountain',
        'city_main_guild_hall',
        'city_main_guild_hall_wing',
        'city_main_road_north',
        'city_main_north_gate',
      ]);
    });

    test('wilderness_north object IDs are in deterministic order', () {
      final ids = WorldCatalog.kInitialWorldContent['wilderness_north']!
          .objects
          .map((o) => o.id)
          .toList();
      expect(ids, [
        'wilderness_north_trail_start',
        'wilderness_north_old_tree',
        'wilderness_north_standing_stone',
        'wilderness_north_pine_tree',
        'wilderness_north_boulder',
        'wilderness_north_trail_marker',
        'wilderness_north_lookout_rock',
        'wilderness_north_south_gate',
      ]);
    });

    test('shared initial world definition is not mutated by manager', () {
      final before = WorldCatalog.kInitialWorldContent['city_main']!.objects.length;
      final manager = RegionManager(kInitialWorld);
      manager.setActiveRegion('city_main');
      manager.updatePlayerPosition(100, 100);
      manager.clear();
      expect(WorldCatalog.kInitialWorldContent['city_main']!.objects.length, before);
    });
  });
}
