import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/engine/world_map_sync.dart';

void main() {
  const root = 'test/fixtures/solo_campaign/content';
  final world = File('$root/maps/world.json').readAsStringSync();
  final engine = File('$root/gameplay/engine.json').readAsStringSync();
  final patch = WorldMapPatch.parsePublished(world);

  EngineConfig paidRoute({int? revision}) {
    final data = jsonDecode(engine);
    if (revision != null) data['revision'] = revision;
    final gates = data['waves'];
    gates['d'] = gates.remove('e');
    // This compatibility fixture predates the Gate Journal.
    for (final gate in gates.values) {
      final entrance = gate['entrance'] as Map?;
      entrance?.remove('alternatives');
      entrance?.remove('guide');
      entrance?.remove('delaySeconds');
    }
    final report = (data['quests'] as List).singleWhere(
      (q) => q['id'] == 'patrol_homecoming',
    );
    report['gateRank'] = 'd';
    final config = EngineConfig.parse(jsonEncode(data));
    config.checkWorld(patch.maps);
    return config;
  }

  setUp(() {
    EngineConfig.apply(paidRoute());
    SaveStore.resetForTesting();
    SaveStore.configureForTesting(
      writer: (_, _) async => true,
      retryDelays: const [],
    );
  });

  tearDown(() {
    SaveStore.resetForTesting();
    EngineConfig.clear();
  });

  GameController launch(WorldMapPatch snapshot) {
    final sync = WorldMapSync.pinned(
      world: snapshot,
      activeBundleRevision: 1,
      checkBundle: () async => null,
    );
    final controller = GameController(worldSync: sync);
    addTearDown(sync.dispose);
    addTearDown(controller.dispose);
    return controller;
  }

  const admit = GameCommand(
    type: CommandType.enterGate,
    gateRank: GateRank.d,
    doorId: 'timed.d',
  );
  const retry = GameCommand(type: CommandType.enterGate, gateRank: GateRank.d);

  GameController start() {
    final controller = launch(patch);
    final sim = controller.sim;
    sim.economy.gateKeys = 1;
    controller.send(admit);
    expect(sim.phase, GamePhase.hub);
    sim.playerY = -24;
    controller.send(
      GameCommand(
        type: CommandType.travelDoor,
        doorId: sim.nearbyTravelDoor!.id,
      ),
    );
    sim.playerY = 14;
    controller.send(admit);
    expect(sim.economy.gateKeys, 1);
    sim.level = GateRank.d.unlockLevel;
    sim.economy.gateClears['e'] = GateRank.d.requiredPrevClears;
    controller.send(retry);
    expect(sim.phase, GamePhase.hub);
    controller.send(admit);
    expect(sim.inMappedGate, isTrue);
    expect(sim.economy.gateKeys, 0);
    return controller;
  }

  test('paid patrol retries preserve unfinished room kills, checkpoint and admission', () async {
    final controller = start();
    final sim = controller.sim;
    sim.playerY = -24;
    sim.tick(0.05);
    expect(sim.economy.totalGatesCleared, 0);
    sim.playerY = 14;
    sim.tick(0.05);
    expect(sim.enemies, hasLength(2));
    sim.enemies.first.hp = 1;
    sim.enemies.last.hp = 10000;
    sim.autoBattleEnabled = true;
    for (var i = 0; i < 150 && sim.enemiesSlain == 0; i++) {
      sim.tick(0.05);
    }
    expect(sim.enemiesSlain, 1);
    controller.toggleAutoBattle();
    final gold = sim.economy.gold;
    await SaveStore.waitForIdle();
    final reopened = launch(patch);
    final run = reopened.sim;
    expect(run.playerY, 24);
    run.playerY = 14;
    run.tick(0.05);
    expect(run.enemies.single.roomSlot, 1);
    expect(run.economy.gold, gold);
    run.debugClearWave();
    run.tick(0.05);
    expect(run.enemiesSlain, 2);
    run.playerX = -3;
    run.playerY = 3;
    run.tick(0.05);
    expect(run.enemies, hasLength(2));
    run.debugClearWave();
    run.tick(0.05);
    run.playerX = 0;
    run.playerY = -6;
    run.tick(0.05);
    run.playerHp = 1;
    run.playerY = -16;
    for (var i = 0; i < 160 && run.phase == GamePhase.inDungeon; i++) {
      run.tick(0.05);
    }
    expect(run.phase, GamePhase.defeat);
    run.enterTowerFloor();
    run.enterGate(GateRank.e);
    expect(run.phase, GamePhase.defeat);
    reopened.send(retry);
    expect(run.phase, GamePhase.inDungeon);
    expect(run.playerY, -6);
    expect(run.routeTarget, run.sceneMap.spawnPoints['warchief']);
    expect(run.enemiesSlain, 4);
    expect(run.economy.gateKeys, 0);
    reopened.send(const GameCommand(type: CommandType.returnHub));
    await SaveStore.waitForIdle();
    expect(run.playerY, 14);
    expect(run.economy.totalGatesCleared, 0);
    expect(jsonDecode(SaveStore.load()!)['dungeonRun'], isNull);
  });

  test('an older full backpack can free space at the exit without replaying the boss', () {
    final sim = start().sim;
    for (final id in ['collapsed_tunnel', 'guard_room', 'firepit', 'warchief']) {
      final point = sim.sceneMap.spawnPoints[id]!;
      sim.playerX = point.x;
      sim.playerY = point.y;
      sim.tick(0.05);
      sim.debugClearWave();
      sim.tick(0.05);
    }
    final exit = sim.sceneMap.spawnPoints['exit']!;
    expect(sim.routeTarget, exit);
    sim.inventory.addAll(List.filled(99999, sim.equipped.values.first));
    sim.playerX = exit.x;
    sim.playerY = exit.y;
    sim.tick(0.05);
    expect(sim.phase, GamePhase.inDungeon);
    expect(sim.seenStoryIds, isNot(contains('exit.ridge_hollow')));
    expect(sim.economy.totalGatesCleared, 0);
    expect(sim.lastRunLoot, isEmpty);
    sim.inventory.removeLast();
    sim.tick(0.05);
    expect(sim.phase, GamePhase.hub);
    expect(sim.inventory.length, 100000);
    expect(sim.economy.totalGatesCleared, 1);
    expect(sim.lastRunLoot, hasLength(2));
  });

  for (final change in ['world', 'engine', 'missing origin']) {
    test('paid patrol refunds once after changing $change', () async {
      start();
      await SaveStore.waitForIdle();
      var next = patch;
      if (change == 'world') {
        final data = jsonDecode(world)..['revision'] = patch.revision + 1;
        next = WorldMapPatch.parsePublished(jsonEncode(data));
      } else if (change == 'engine') {
        EngineConfig.apply(
          paidRoute(revision: EngineConfig.active!.revision + 1),
        );
      } else {
        final stale = jsonDecode(SaveStore.load()!);
        stale['dungeonRun']['origin'] = 'retired_region';
        await SaveStore.save(jsonEncode(stale));
      }
      final recovered = launch(next);
      expect(recovered.sim.phase, GamePhase.hub);
      expect(
        recovered.sim.overworldRegionId,
        change == 'missing origin' ? 'city_main' : 'wilderness_north',
      );
      expect(recovered.sim.economy.gateKeys, 1);
      recovered.send(const GameCommand(type: CommandType.move));
      await SaveStore.waitForIdle();
      expect(jsonDecode(SaveStore.load()!)['dungeonRun'], isNull);
      expect(launch(next).sim.economy.gateKeys, 1);
    });
  }

  test(
    'patrol recovery rejects duplicate kill slots and persists a later refund',
    () async {
      start();
      await SaveStore.waitForIdle();
      final original = SaveStore.load()!;
      final broken = jsonDecode(original);
      broken['dungeonRun']['defeated'] = [0, 0];
      var persisted = jsonEncode(broken);
      SaveStore.resetForTesting();
      SaveStore.configureForTesting(
        reader: (key) async => key == SaveStore.saveKey ? persisted : null,
        writer: (_, value) async {
          persisted = value;
          return true;
        },
        retryDelays: const [],
      );
      await SaveStore.init();
      EngineConfig.apply(
        paidRoute(revision: EngineConfig.active!.revision + 1),
      );
      final recovered = launch(patch);
      expect(recovered.isSaveBlocked, isTrue);
      expect(recovered.corruptSaveRaw, persisted);
      persisted = original;
      expect(await recovered.retryLoadSave(), isTrue);
      expect(recovered.sim.economy.gateKeys, 1);
      recovered.send(const GameCommand(type: CommandType.move));
      await SaveStore.waitForIdle();
      expect(jsonDecode(persisted)['dungeonRun'], isNull);
      expect(launch(patch).sim.economy.gateKeys, 1);
    },
  );

  test('patrol map leaves unmapped Gate and Tower arenas independent', () {
    final sim = GameSimulation()..applyMapPatch(patch);
    sim.enterGate(GateRank.e);
    expect(sim.playArea, PlayArea.gate);
    expect(sim.usesSceneMap, isFalse);
    expect(sim.enemies, isNotEmpty);
    sim.dismissStory();
    sim.returnToHub();
    sim.enterTowerFloor();
    expect(sim.playArea, PlayArea.tower);
    expect(sim.usesSceneMap, isFalse);
    sim.debugClearWave();
    sim.tick(0.05);
    expect(sim.bestTowerFloor, 1);
    expect(sim.economy.totalGatesCleared, 0);
    expect(sim.seenStoryIds, isNot(contains('exit.ridge_hollow')));
  });
}
