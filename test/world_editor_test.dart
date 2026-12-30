import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/solid_zone.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/iso_projection.dart';
import 'package:shadow_gates/engine/overworld_renderer.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/engine/world_map_sync.dart';
import 'package:shadow_gates/ui/design_system.dart';
import 'package:shadow_gates/ui/hud/hud_minimap.dart';
import 'package:shadow_gates/ui/settings_panel.dart';

// Exported by the browser editor after dragging the city door, moving the
// wilderness arrival and resizing that map.
const exported = '''
{
  "schemaVersion": 1,
  "revision": 1,
  "maps": {
    "city_main": {
      "size": [64, 64],
      "objects": {
        "city_main_north_gate": [6, -28],
        "city_main_gate_portal": [0, -3.8],
        "city_main_plaza_fountain": [0, -8],
        "city_main_guild_hall": [-6, 2],
        "city_main_guild_hall_wing": [6, 2]
      },
      "spawns": {
        "plaza": [0, 0],
        "north_gate_arrival": [0, -25]
      }
    },
    "wilderness_north": {
      "size": [180, 120],
      "objects": {
        "wilderness_north_south_gate": [0, 56],
        "wilderness_north_old_tree": [-22, 9],
        "wilderness_north_standing_stone": [5, 15],
        "wilderness_north_pine_tree": [15, -40],
        "wilderness_north_boulder": [-15, -35],
        "wilderness_north_trail_marker": [0, -45],
        "wilderness_north_lookout_rock": [12, -40]
      },
      "spawns": {
        "south_gate_arrival": [8, 53]
      }
    }
  }
}
''';

void main() {
  final portals = File('test/fixtures/engine/portal_routes.json').readAsStringSync();
  test('linked shapes scale with placements and reject conflicting geometry', () {
    final data = jsonDecode(portals);
    final city = data['maps']['city_main'];
    for (final index in [1, 2]) {
      city['objects']['rock_$index'] = {
        'position': [index * 5, 5], 'radius': 1, 'height': 2, 'scale': index, 'kind': 'rock',
      };
    }
    city['solids'] = [
      for (final index in [1, 2])
        {'objectId': 'rock_$index', 'templateId': 'feet', 'type': 'circle',
          'points': [[0, 1]], 'radius': 1},
    ];
    final map = WorldMapPatch.parsePublished(jsonEncode(data)).maps['city_main']!;
    expect(map.solids.last.templateId, 'feet');
    expect(map.solids.last.radius, 2);
    expect(map.solids.last.points.first.y, 7);
    expect(map.blockedAt(10, 8.8), isTrue);
    city['solids'][0]['radius'] = 2;
    expect(() => WorldMapPatch.parsePublished(jsonEncode(data)), throwsFormatException);
  });

  test('local zone pages evict, reopen, and preserve seams and terrain order', () {
    final data = jsonDecode(portals);
    data['schemaVersion'] = 6;
    final city = data['maps']['city_main'];
    city['size'] = [512, 512];
    city['solids'] = [
      for (var i = 0; i < 40; i++)
        {'type': 'circle', 'points': [[(i % 20 - 10) * 16, 42 + (i ~/ 20) * 16]], 'radius': 1},
      {'type': 'wall', 'points': [[-60, 18], [60, 18]], 'radius': 0.1},
      {'type': 'ellipse', 'points': [[0, 0]], 'radius': 6, 'radiusY': 3, 'role': 'terrain', 'surface': 'mud'},
      {'type': 'polygon', 'points': [[0, 0], [3, 0], [0, 3]], 'radius': 0, 'role': 'terrain', 'surface': 'ice'},
    ];
    final map = WorldMapPatch.parsePublished(jsonEncode(data)).maps['city_main']!;
    final pages = map.solids as ZoneChunks;
    for (var i = 0; i < 20; i++) {
      expect(map.blockedAt((i - 10) * 16, 42), isTrue);
    }
    expect(pages.residentCount, lessThanOrEqualTo(ZoneChunks.capacity));
    expect(map.blockedAt(-160, 42), isTrue);
    expect(map.move(16, 15, 16, 22).y, lessThan(18));
    expect(map.speedAt(1, 1), closeTo(map.speed * 1.35, 0.0001));
    expect(map.speedAt(-2, 0), closeTo(map.speed * 0.55, 0.0001));
    expect(map.speedAt(15, 0), map.speed);
    expect(map.blockedAt(1, 1), isFalse);
    data['schemaVersion'] = 5;
    expect(() => WorldMapPatch.parsePublished(jsonEncode(data)), throwsFormatException);
  });

  test('same-map portal snaps camera, other gates travel and return independently', () async {
    final cached = <String>[];
    final sync = WorldMapSync(
      cached: const [],
      persist: (values) async => cached.addAll(values),
      fetch: () async => portals,
    );
    await sync.refresh();
    final offline = WorldMapSync(cached: cached, persist: (_) async {});
    final world = offline.latest!;
    expect(world.maps.length, 2);
    SaveStore.resetForTesting();
    addTearDown(SaveStore.resetForTesting);
    final sim = GameSimulation()..applyMapPatch(world);
    final controller = GameController(simulation: sim);
    addTearDown(controller.dispose);
    controller.updateViewport(844, 390, 26);
    final saved = sim.exportSaveJson();
    void travel(String gateId, String region, String spawnId) {
      final gate = sim.overworldMap.travelDoors.singleWhere((d) => d.id == gateId);
      sim.playerX = gate.position.x;
      sim.playerY = gate.position.y;
      expect(sim.nearbyTravelDoor?.id, gateId);
      controller.send(GameCommand(type: CommandType.travelDoor, doorId: gateId));
      expect(sim.overworldRegionId, region);
      final spawn = sim.overworldMap.spawnPoints[spawnId]!;
      expect((sim.playerX, sim.playerY), (spawn.x, spawn.y));
      expect(controller.cameraSnapshot.x, closeTo(spawn.x, 0.001));
      expect(controller.cameraSnapshot.y, closeTo(spawn.y, 0.001));
    }
    travel('city_main_gate_1', 'city_main', 'city_main_spawn_2');
    travel('city_main_gate_2', 'wilderness_north', 'wilderness_north_spawn_1');
    travel('wilderness_north_gate_1', 'city_main', 'city_main_spawn_1');
    expect(sim.exportSaveJson(), saved);
  });

  test('portals reject overlapping gates and missing same-map targets', () {
    final data = jsonDecode(portals);
    final map = data['maps']['city_main'];
    final route = map['doors']['city_main_gate_1'];
    route['targetSpawnId'] = 'gone';
    expect(() => WorldMapPatch.parsePublished(jsonEncode(data)), throwsFormatException);
    route['targetSpawnId'] = 'city_main_spawn_1';
    map['objects']['city_main_gate_1']['position'] = map['objects']['city_main_gate_2']['position'];
    expect(() => WorldMapPatch.parsePublished(jsonEncode(data)), throwsFormatException);
  });

  final threeMaps = File('test/fixtures/engine/three_maps.json').readAsStringSync();
  test('Builder world travels through both gates and rolls back safely', () {
    final patch = WorldMapPatch.parsePublished(threeMaps);
    final sim = GameSimulation();
    final save = sim.exportSaveJson();
    sim.applyMapPatch(patch);
    void travel(String id) {
      final gate = sim.overworldMap.travelDoors.singleWhere((d) => d.id == id);
      sim.playerX = gate.position.x;
      sim.playerY = gate.position.y;
      expect(sim.nearbyTravelDoor?.id, id);
      sim.applyCommand(GameCommand(type: CommandType.travelDoor, doorId: id));
    }
    travel('to_shadow_forest');
    expect(sim.overworldRegionId, 'shadow_forest');
    expect(sim.overworldMap.bounds.maxX, 48);
    expect(sim.overworldObjects.any((o) => o.id == 'shadow_forest_tree'), isTrue);
    expect((sim.playerX, sim.playerY), (0, 0));
    sim.applyMapPatch(patch);
    travel('shadow_forest_gate');
    expect(sim.overworldRegionId, 'city_main');
    final spawn = sim.overworldMap.spawnPoints['from_shadow_forest']!;
    expect((sim.playerX, sim.playerY), (spawn.x, spawn.y));
    travel('to_shadow_forest');
    sim.applyMapPatch(WorldMapPatch.parsePublished(exported));
    expect(sim.overworldRegionId, 'city_main');
    expect(sim.exportSaveJson(), save);
  });

  test('a Builder copy keeps its collision and travels within and back to its source', () {
    final patch = WorldMapPatch.parsePublished(
      File('test/fixtures/engine/duplicate_map.json').readAsStringSync(),
    );
    final sim = GameSimulation()..applyMapPatch(patch);
    void travel(String id) {
      final gate = sim.overworldMap.travelDoors.singleWhere(
        (door) => door.id == id,
      );
      sim.playerX = gate.position.x;
      sim.playerY = gate.position.y;
      expect(sim.nearbyTravelDoor?.id, id);
      sim.applyCommand(GameCommand(type: CommandType.travelDoor, doorId: id));
    }

    travel('to_shadow_forest');
    travel('to_shadow_forest_copy');
    expect(sim.overworldRegionId, 'shadow_forest_copy');
    expect(sim.overworldMap.speed, 0.85);
    final tree = sim.overworldObjects.singleWhere(
      (object) => object.id == 'shadow_forest_tree',
    );
    expect(sim.overworldMap.solids.single.covers(tree.x, tree.y), isTrue);
    travel('local_portal');
    expect(sim.overworldRegionId, 'shadow_forest_copy');
    expect((sim.playerX, sim.playerY), (0, 0));
    travel('shadow_forest_copy_gate');
    expect(sim.overworldRegionId, 'shadow_forest');
    final arrival = sim.overworldMap.spawnPoints['from_shadow_forest_copy']!;
    expect((sim.playerX, sim.playerY), (arrival.x, arrival.y));
  });

  for (final size in [const Size(844, 390), const Size(1280, 720)]) {
    test('custom map camera, minimap and instance returns at $size', () {
      SaveStore.resetForTesting();
      SaveStore.configureForTesting(writer: (_, _) async => true);
      addTearDown(SaveStore.resetForTesting);
      final data = jsonDecode(
        File('test/fixtures/engine/duplicate_map.json').readAsStringSync(),
      );
      final copy = data['maps']['shadow_forest_copy'];
      copy['size'] = [128, 80];
      copy['spawns']['start'] = [52, -12];
      final patch = WorldMapPatch.parsePublished(jsonEncode(data));
      final sim = GameSimulation()..applyMapPatch(patch);
      final controller = GameController(simulation: sim);
      addTearDown(controller.dispose);
      const scale = 26.0;
      controller.updateViewport(size.width, size.height, scale);

      void travel(String id) {
        final door = sim.overworldMap.travelDoors.singleWhere(
          (door) => door.id == id,
        );
        sim.playerX = door.position.x;
        sim.playerY = door.position.y;
        controller.send(GameCommand(type: CommandType.travelDoor, doorId: id));
      }

      void expectCopyArrival() {
        expect(sim.overworldRegionId, 'shadow_forest_copy');
        expect((sim.playerX, sim.playerY), (52, -12));
        final rightLimit = 64 - size.width / (2 * scale);
        expect(controller.cameraSnapshot.x, closeTo(rightLimit, 1e-9));
        expect(controller.cameraSnapshot.y, -12);
      }

      travel('to_shadow_forest');
      travel('to_shadow_forest_copy');
      expectCopyArrival();

      // Record the actual portal rings painted on the resized minimap.
      final painter = HudMinimapPainter(
        sim,
        accent: SgTokens.spectralCyan,
        repaint: controller.frameTick,
      );
      final canvas = TestRecordingCanvas();
      painter.paint(canvas, const Size.square(128));
      final markers = canvas.invocations
          .map((record) => record.invocation)
          .where((call) {
            if (call.memberName != #drawCircle) return false;
            final paint = call.positionalArguments[2] as Paint;
            return paint.style == PaintingStyle.stroke &&
                paint.color.toARGB32() == SgTokens.manaCyan.toARGB32();
          })
          .map((call) => call.positionalArguments.first as Offset);
      expect(markers, hasLength(2));
      for (final gate in [const Offset(14, 12), const Offset(2, 6)]) {
        final expected = const Offset(64, 64) + gate * 0.88;
        expect(markers, contains(offsetMoreOrLessEquals(expected)));
      }
      final player = canvas.invocations
          .map((record) => record.invocation)
          .singleWhere((call) => call.memberName == #translate)
          .positionalArguments;
      expect(player[0], closeTo(64 + 52 * 0.88, 1e-9));
      expect(player[1], closeTo(64 - 12 * 0.88, 1e-9));

      controller.send(const GameCommand(type: CommandType.move, dx: 1));
      travel('local_portal');
      expectCopyArrival();
      expect((sim.moveInputX, sim.moveInputY), (0, 0));

      const gate = GameCommand(type: CommandType.enterGate, gateRank: GateRank.e);
      const tower = GameCommand(type: CommandType.enterTowerFloor);
      const exit = GameCommand(type: CommandType.returnHub);
      controller.send(gate);
      expect(sim.phase, GamePhase.inDungeon);
      expect(controller.cameraSnapshot.x, 0);
      sim.dismissStory();
      sim.phase = GamePhase.defeat;
      controller.send(gate);
      expect(sim.phase, GamePhase.inDungeon);
      controller.send(exit);
      expectCopyArrival();
      controller.send(tower);
      expect(sim.phase, GamePhase.inDungeon);
      expect(controller.cameraSnapshot.x, 0);
      sim.enemies.clear();
      sim.tick(0.05);
      expect(sim.phase, GamePhase.victory);
      expect(sim.currentTowerFloor, 2);
      controller.send(tower);
      expect(sim.phase, GamePhase.inDungeon);
      controller.send(exit);
      expectCopyArrival();

      controller.applyMapPatch(WorldMapPatch.parsePublished(threeMaps));
      expect(sim.overworldRegionId, 'city_main');
      expect(controller.cameraSnapshot.x, 0);
      expect(sim.overworldMap.travelDoors.any(
        (door) => door.targetMapId == 'shadow_forest_copy',
      ), isFalse);
    });
  }

  test('custom routes require compatible schema, safe arrivals and return', () {
    for (final mutate in <void Function(dynamic)>[
      (data) => data['schemaVersion'] = 4,
      (data) => data['maps']['shadow_forest']['doors'] = {},
      (data) => data['maps']['shadow_forest']['spawns']['start'] = [100, 0],
      (data) => data['maps']['city_main']['doors']['to_shadow_forest']['radius'] = 0,
      (data) => data['maps']['shadow_forest']['solids'] = [
        {'type': 'circle', 'points': [[0, 0]], 'radius': 3},
      ],
    ]) {
      final data = jsonDecode(threeMaps);
      mutate(data);
      expect(() => WorldMapPatch.parsePublished(jsonEncode(data)), throwsFormatException);
    }
  });
  final revision2 = exported.replaceFirst('"revision": 1', '"revision": 2');

  WorldMapPatch builderPatch(
    List<Map<String, dynamic>> solids, {
    Map<String, dynamic>? rules,
    Map<String, dynamic>? prop,
  }) {
    final data = jsonDecode(exported) as Map<String, dynamic>;
    data['schemaVersion'] = 3;
    final city = data['maps']['city_main'];
    city['solids'] = solids;
    if (rules != null) city['rules'] = rules;
    if (prop != null) city['objects']['city_main_prop_1'] = prop;
    return WorldMapPatch.parsePublished(jsonEncode(data));
  }

  test('walking and fast dashes stop at thin walls and slide along them', () {
    final patch = builderPatch(
      [
        {
          'type': 'wall',
          'points': [
            [2, -12],
            [2, 12],
          ],
          'radius': 0.01,
        },
      ],
      rules: {
        'combat': true,
        'terrain': 'stone',
        'speed': 5,
        'doorRadius': 3,
        'discoveryRadius': 10,
      },
    );
    final sim = GameSimulation()..applyMapPatch(patch);
    final map = sim.overworldMap;
    expect(sim.canUseCombatActions, isTrue);
    expect(map.terrain, 'stone');
    expect(map.travelDoors.single.radius, 3);
    expect(map.discoveryRadius, 10);
    final diagonal = map.move(-9, 0, 10, 6);
    expect(diagonal.x, closeTo(1.63, 0.001));
    expect(diagonal.y, closeTo(6, 0.001));
    expect(map.move(8, 1, -8, 1).x, closeTo(2.37, 0.001));
    sim.dashTimer = 0.3;
    sim.tick(0.05);
    expect(sim.playerX, closeTo(1.63, 0.001));
    sim.dashTimer = 0;
    sim.moveInputX = 1;
    sim.tick(0.05);
    expect(sim.playerX, closeTo(1.63, 0.001));
    sim.moveInputX = -1;
    sim.tick(0.05);
    expect(sim.playerX, lessThan(1));
    sim.applyMapPatch(null);
    expect(sim.overworldMap.solids, isEmpty);
    expect(sim.canUseCombatActions, isFalse);
  });

  test('solid bodies follow scaled artwork and deactivate off map', () {
    final body = {
      'type': 'circle',
      'objectId': 'city_main_prop_1',
      'points': [
        [1, 0],
      ],
      'radius': 1,
    };
    final prop = <String, dynamic>{
      'position': [5, 0],
      'scale': 2,
      'kind': 'gateArch',
      'skin': 'hub_portal',
    };
    final patch = builderPatch([body], prop: prop);
    final city = patch.maps['city_main']!;
    expect(patch.objects['city_main']!.last.variant, 'hub_portal');
    expect(city.solids.single.points.first.x, 7);
    expect(city.move(0, 0, 25, 0).x, closeTo(4.64, 0.001));
    expect(city.move(0, 4, 25, 4).x, 25);
    expect(patch.maps['wilderness_north']!.solids, isEmpty);
    prop['position'] = [100, 100];
    expect(builderPatch([body], prop: prop).maps['city_main']!.solids, isEmpty);
    expect(() => builderPatch([body]), throwsFormatException);
  });

  test('filled freehand shapes protect arrivals, edges and concave gaps', () {
    final patch = builderPatch([
      {
        'type': 'polygon',
        'radius': 0,
        'points': [
          [-2, -2],
          [4, -2],
          [4, 1],
          [1, 1],
          [1, 4],
          [-2, 4],
        ],
      },
      {
        'type': 'circle',
        'radius': 20,
        'points': [
          [0, 0],
        ],
        'enabled': false,
      },
    ]);
    final sim = GameSimulation()..applyMapPatch(patch);
    final map = sim.overworldMap;
    final zone = map.solids.single;
    expect(zone.covers(0, 0), isTrue);
    expect(zone.covers(2, 2), isFalse);
    expect(zone.covers(sim.playerX, sim.playerY), isFalse);
    expect(map.move(-10, 0, 10, 0).x, closeTo(-2.36, 0.001));
    expect(map.move(3, 4, 3, -10).y, closeTo(1.36, 0.001));
    expect(
      () => builderPatch([
        {
          'type': 'wall',
          'radius': 0.2,
          'points': [
            [2, 2],
          ],
        },
      ]),
      throwsFormatException,
    );
    expect(() => builderPatch([], rules: {'speed': -1}), throwsFormatException);
  });

  test('legacy maps hide markers outside the oval and show moved props', () {
    final source = exported
        .replaceFirst('[0, -3.8]', '[-30, -30]')
        .replaceFirst('[-6, 2]', '[-30, 0]');
    final sim = GameSimulation()
      ..applyMapPatch(WorldMapPatch.parsePublished(source));
    expect(sim.visibleMapLandmarks.map((marker) => marker.id), ['guild_hall']);
    final hall = sim.overworldObjects.singleWhere(
      (object) => object.id == 'city_main_guild_hall',
    );
    expect(hall.authored, isTrue);
    expect(hall.x, -30);
  });

  test(
    'v2 keeps off-map coordinates and changes props without changing saves',
    () {
      final data = jsonDecode(revision2) as Map<String, dynamic>;
      data['schemaVersion'] = 2;
      final maps = data['maps'] as Map<String, dynamic>;
      final city = maps['city_main'] as Map<String, dynamic>;
      final objects = city['objects'] as Map<String, dynamic>;
      objects['city_main_gate_portal'] = [0, -36];
      objects.remove('city_main_guild_hall');
      objects['city_main_north_gate'] = [32, -28];
      objects['city_main_prop_1'] = {
        'position': [4, 4],
        'kind': 'tree',
        'radius': 2,
        'height': 8,
        'scale': 1.2,
      };
      city['spawns']['plaza'] = [200, 0];
      maps['wilderness_north']['size'] = [64, 64];
      final patch = WorldMapPatch.parsePublished(jsonEncode(data));
      final sim = GameSimulation();
      final save = sim.exportSaveJson();
      sim.applyMapPatch(patch);
      expect(sim.playerX, 30);
      expect(sim.overworldMap.spawnPoints['plaza']?.x, 200);
      expect(sim.overworldMap.travelDoors, isEmpty);
      expect(sim.overworldMap.landmarks, isEmpty);
      expect(
        sim.overworldObjects.any((o) => o.id == 'city_main_guild_hall'),
        isFalse,
      );
      expect(
        sim.overworldObjects.singleWhere((o) => o.variant == 'hub_portal').y,
        -36,
      );
      const viewport = Size(844, 390);
      const projection = IsoProjection(
        center: Offset(422, 195),
        scale: 2,
        cameraX: 0,
        cameraY: 0,
      );
      final visible = OverworldRenderer().visibleProps(
        viewport,
        projection,
        sim.overworldRegionId,
        objects: sim.overworldObjects,
        map: sim.overworldMap,
      );
      expect(visible.any((o) => o.variant == 'hub_portal'), isFalse);
      expect(visible.singleWhere((o) => o.id == 'city_main_prop_1').scale, 1.2);
      // Resizing can leave unedited props outside the new boundary too.
      const north = 'wilderness_north';
      final resized = OverworldRenderer().visibleProps(
        viewport,
        projection,
        north,
        objects: patch.objects[north],
        map: patch.maps[north],
      );
      expect(resized.map((o) => o.id), [
        'wilderness_north_old_tree',
        'wilderness_north_standing_stone',
      ]);
      expect(sim.exportSaveJson(), save);
    },
  );

  test(
    'world updates are serialized, persisted and pinned to a session',
    () async {
      final response = Completer<String>();
      var fetches = 0;
      var cache = [exported];
      final sync = WorldMapSync(
        cached: cache,
        persist: (revisions) async => cache = revisions,
        fetch: () {
          fetches++;
          return response.future;
        },
      );
      final request = sync.refresh();
      final controller = GameController(worldSync: sync);
      addTearDown(controller.dispose);
      final save = controller.sim.exportSaveJson();
      await sync.refresh();
      expect(fetches, 1);
      response.complete(revision2);
      await request;
      expect(cache, [revision2, exported]);
      expect(controller.sim.mapRevision, 1);
      expect(sync.latest?.revision, 2);
      controller.applyMapPatch(WorldMapPatch.parse(revision2));
      expect(controller.previewRevision, 2);
      controller.applyMapPatch(null);
      expect(controller.sim.mapRevision, 1);
      expect(controller.sim.exportSaveJson(), save);

      final offline = WorldMapSync(
        cached: cache,
        persist: (_) async => fail('Offline startup wrote to the cache'),
        fetch: () async => throw TimeoutException('offline'),
      );
      await offline.refresh();
      final next = GameController(worldSync: offline);
      addTearDown(next.dispose);
      expect(next.sim.mapRevision, 2);
      expect(offline.status, MapSyncStatus.failed);
    },
  );

  test(
    'incomplete, stale or unwritable updates preserve the last good map',
    () async {
      final partial = jsonDecode(revision2) as Map<String, dynamic>;
      partial['maps'].remove('city_main');
      final bad = jsonEncode(partial);
      var writes = 0;
      var source = bad;
      final sync = WorldMapSync(
        cached: ['{', exported],
        persist: (_) async {
          writes++;
          throw const FormatException('write failed');
        },
        fetch: () async => source,
      );
      expect(sync.latest?.revision, 1);
      await sync.refresh();
      expect(sync.status, MapSyncStatus.failed);
      expect(writes, 0);
      source = revision2;
      await sync.refresh();
      expect(writes, 1);
      expect(sync.status, MapSyncStatus.failed);
      expect(sync.latest?.revision, 1);
      for (final response in [revision2, exported]) {
        final fresh = WorldMapSync(
          cached: [revision2, exported],
          persist: (_) async => fail('Replaced a newer or identical revision'),
          fetch: () async => response,
        );
        await fresh.refresh();
        expect(fresh.latest?.revision, 2);
      }
    },
  );

  test(
    'editor package drives props, paths, interaction and the return trip',
    () {
      final sim = GameSimulation();
      final save = sim.exportSaveJson();
      sim.applyMapPatch(WorldMapPatch.parse(exported));
      expect(
        sim.overworldObjects
            .singleWhere((o) => o.id == 'city_main_north_gate')
            .x,
        6,
      );
      expect(sim.overworldMap.paths.first.first.x, 6);
      sim.playerY = -28;
      expect(sim.nearbyTravelDoor, isNull);
      sim.playerX = 6;
      sim.applyCommand(
        const GameCommand(type: CommandType.travelDoor, doorId: 'north_gate'),
      );
      expect((sim.playerX, sim.playerY), (8, 53));
      expect(sim.overworldMap.bounds.maxX, 90);
      expect(sim.overworldMap.walkBounds.maxX, 88);
      sim.playerX = 0;
      sim.playerY = 56;
      sim.applyCommand(
        const GameCommand(type: CommandType.travelDoor, doorId: 'south_gate'),
      );
      expect(sim.overworldMap.travelDoors.single.position.x, 6);
      sim.applyMapPatch(null);
      expect(sim.overworldMap.travelDoors.single.position.x, 0);
      expect(sim.exportSaveJson(), save);
    },
  );

  test('bad revisions leave the active package intact', () {
    final sim = GameSimulation()..applyMapPatch(WorldMapPatch.parse(exported));
    final active = sim.overworldMap;
    for (final invalid in [
      exported.replaceFirst(
        '"schemaVersion": 1',
        '"schemaVersion": ${WorldMapPatch.landmarkSchema + 1}',
      ),
      exported.replaceFirst('north_gate_arrival', 'unknown'),
      exported.replaceFirst('[6, -28]', '[0, -30]'),
      exported.replaceFirst('[8, 53]', '[0, 56]'),
      exported.replaceFirst('[180, 120]', '[180, 70]'),
      exported.replaceFirst('[8, 53]', '[1e999, 53]'),
      ' ' * 65537,
    ]) {
      expect(
        () => sim.applyMapPatch(WorldMapPatch.parse(invalid)),
        throwsFormatException,
      );
      expect(sim.overworldMap, same(active));
    }
  });

  for (final language in AppLanguage.values) {
    for (final size in [const Size(844, 390), const Size(1280, 720)]) {
      testWidgets('Settings import and revert at $size in $language', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        final originalLanguage = AppLocale.current.value;
        AppLocale.setLanguage(language);
        SaveStore.resetForTesting();
        final sync = WorldMapSync(
          cached: const [],
          persist: (_) async {},
          fetch: () async => revision2,
        );
        final controller = GameController(worldSync: sync);
        const picker = MethodChannel('shadow_gates/maps');
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(picker, (call) async {
          expect(call.method, 'pick');
          return Uint8List.fromList(utf8.encode(exported));
        });
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          AppLocale.setLanguage(originalLanguage);
          controller.dispose();
          messenger.setMockMethodCallHandler(picker, null);
          SaveStore.resetForTesting();
        });
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: AppLocale.isAr
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: SettingsPanel(controller: controller, onClose: () {}),
            ),
          ),
        );
        await tester.tap(find.byTooltip(AppLocale.t('world_refresh')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppLocale.t('world_next', {'revision': '2'})),
          findsOneWidget,
        );
        expect(controller.sim.mapRevision, isNull);
        await tester.tap(find.byTooltip(AppLocale.t('world_apply')));
        await tester.pumpAndSettle();
        expect(controller.sim.mapRevision, 2);
        expect(controller.previewRevision, 2);
        expect(find.byTooltip(AppLocale.t('world_apply')), findsNothing);
        await tester.tap(find.text(AppLocale.t('editor_import')));
        await tester.pumpAndSettle();
        expect(controller.sim.mapRevision, 1);
        await tester.tap(find.byTooltip(AppLocale.t('editor_revert')));
        await tester.pumpAndSettle();
        expect(controller.sim.mapRevision, isNull);
        expect(sync.latest?.revision, 2);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
