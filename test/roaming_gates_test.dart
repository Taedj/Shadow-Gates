import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  const root = 'test/fixtures/solo_campaign/content';
  final world = File('$root/maps/world.json').readAsStringSync();
  final engine = File('$root/gameplay/engine.json').readAsStringSync();
  final patch = WorldMapPatch.parsePublished(world);
  late DateTime now;
  late GameSimulation sim;

  void configure({
    int? alternative,
    int delay = 0,
    int price = 20,
    String currency = 'silver',
  }) {
    final source = jsonDecode(engine);
    final entry = source['waves']['e']['entrance'];
    if (alternative != null) {
      entry['alternatives'] = [entry['alternatives'][alternative]];
    }
    entry['guide']['currency'] = currency;
    entry['guide']['price'] = price;
    entry['delaySeconds'] = delay;
    final config = EngineConfig.parse(jsonEncode(source));
    config.checkWorld(patch.maps);
    EngineConfig.apply(config);
  }

  setUp(() {
    now = DateTime.utc(2026, 12, 31);
    configure();
    sim = GameSimulation(clock: () => now)..applyMapPatch(patch);
    sim.economy.silver = 200;
  });
  tearDown(EngineConfig.clear);

  void reload() {
    final raw = sim.exportSaveJson();
    sim = GameSimulation(clock: () => now)..applyMapPatch(patch);
    expect(sim.importSaveJson(raw), isTrue);
  }

  void guide() {
    sim.dismissStory();
    sim.resetOverworldPositionToCity();
    sim.playerX = 5;
    sim.playerY = -4;
    sim.tick(0.05);
    sim.dismissStory();
    expect(sim.nearbyGuide, 'guild.guide');
  }

  GameCommand ride(GateRank rank) {
    final quote = sim.guideQuote(rank);
    expect(quote, isNotNull);
    return GameCommand.fromJson(
      GameCommand(
        type: CommandType.takeGuide,
        doorId: quote,
        gateRank: rank,
      ).toJson(),
    );
  }

  void visit(String spawn) {
    final point = sim.sceneMap.spawnPoints[spawn]!;
    sim.playerX = point.x;
    sim.playerY = point.y;
    sim.tick(0.05);
  }

  void enter(GateRank rank) {
    sim.applyCommand(
      GameCommand(
        type: CommandType.enterGate,
        gateRank: rank,
        doorId: sim.nearbyEntrance!.id,
      ),
    );
    expect(sim.inMappedGate, isTrue);
  }

  void finish() {
    final route = EngineConfig.active!.dungeons[sim.currentRank]!;
    for (final step in route.path.skip(1)) {
      visit(step);
      for (var i = 0; i < 10 && sim.enemies.isNotEmpty; i++) {
        sim.debugClearWave();
        sim.tick(0.05);
      }
    }
    expect(sim.phase, GamePhase.hub);
    sim.dismissStory();
  }

  void walk(double x, double y) {
    for (var i = 0; i < 400; i++) {
      final dx = x - sim.playerX, dy = y - sim.playerY;
      if (dx * dx + dy * dy < 0.09) break;
      sim.applyCommand(GameCommand(type: CommandType.move, dx: dx, dy: dy));
      sim.tick(0.05);
    }
    sim.applyCommand(const GameCommand(type: CommandType.move));
    expect(sim.playerX, closeTo(x, 0.3));
    expect(sim.playerY, closeTo(y, 0.3));
  }

  void travel(double x, double y, String destination) {
    walk(x, y);
    sim.applyCommand(
      GameCommand(
        type: CommandType.travelDoor,
        doorId: sim.nearbyTravelDoor!.id,
      ),
    );
    expect(sim.overworldRegionId, destination);
  }

  void forestRoad() {
    travel(0, -24, 'wilderness_north');
    travel(-24, 4, 'watch_pass');
    travel(0, -25, 'shadow_forest');
  }

  void claim(String quest) {
    sim.applyCommand(
      GameCommand(type: CommandType.claimQuestReward, questId: 'studio.$quest'),
    );
    sim.dismissStory();
  }

  for (final ferry in [true, false]) {
    final chosen = ferry ? 'ferry' : 'canopy';
    final other = ferry ? 'canopy' : 'ferry';
    test('forest $chosen persists and the ledger pays once', () {
      sim.level = GateRank.c.unlockLevel;
      sim.hunterClass = HunterClass.monarch;
      sim.economy.gateClears['d'] = GateRank.c.requiredPrevClears;
      sim.economy.totalGatesCleared = GateRank.c.requiredPrevClears;
      reload();
      forestRoad();
      expect(sim.isGateVisible(chosen), isFalse);
      expect(sim.isGateVisible(other), isFalse);
      if (ferry) {
        visit('warden');
        sim.dismissStory();
      }
      walk(0, 19);
      walk(5, 12);
      walk(11, 7);
      expect(sim.activeCampId, 'web_camp');
      sim.autoBattleEnabled = true;
      for (var i = 0; i < 1800 && sim.activeCampId != null; i++) {
        if (sim.enemiesSlain == 3) visit('cocoons');
        sim.tick(0.05);
      }
      expect(sim.seenStoryIds, contains('camp.web_camp'));
      visit('warden');
      sim.dismissStory();
      final keys = sim.economy.gateKeys;
      claim('forest_silk');
      expect(sim.economy.gateKeys, keys + 1);
      final shards = sim.economy.shadowShards;
      claim('forest_$chosen');
      expect(sim.economy.shadowShards, shards + 2);
      reload();
      claim('forest_$other');
      claim('forest_$chosen');
      expect(sim.economy.shadowShards, shards + 2);
      forestRoad();
      expect(sim.isGateVisible(chosen), isTrue);
      expect(sim.isGateVisible(other), isFalse);
      travel(ferry ? -9 : 9, 25, 'shadow_forest');
      expect(sim.playerX, ferry ? -20 : 20);
      if (!ferry) {
        guide();
        final silver = sim.economy.silver;
        sim.applyCommand(ride(GateRank.c));
        expect(sim.economy.silver, silver - 100);
      }
      expect(sim.nearbyEntrance?.rank, GateRank.c);
      enter(GateRank.c);
      expect(sim.sceneMap.id, 'sunken_sluice');
      finish();
      expect(sim.activeEntrance(GateRank.c)?.spawn, 'east_sluice');
      final gold = sim.economy.gold;
      visit('warden');
      expect(sim.claimedQuestIds, contains('studio.forest_ledger'));
      expect(sim.economy.gold, gold + 30);
      reload();
      forestRoad();
      visit('warden');
      expect(sim.economy.gold, gold + 30);
    });
  }

  for (final crossMap in [false, true]) {
    test(
      'roaming E clears on foot then moves to ${crossMap ? 'another map' : 'another trail'}',
      () {
        configure(alternative: crossMap ? 1 : 0);
        guide();
        final stale = ride(GateRank.e);
        visit('north_gate_arrival');
        sim.playerY = -24;
        sim.applyCommand(
          GameCommand(
            type: CommandType.travelDoor,
            doorId: sim.nearbyTravelDoor!.id,
          ),
        );
        expect(sim.gateDiscovered(GateRank.e), isFalse);
        visit('patrol_ridge_gate');
        expect(sim.gateDiscovered(GateRank.e), isTrue);
        final original = sim.nearbyEntrance!.id;
        enter(GateRank.e);
        finish();
        expect((sim.playerX, sim.playerY), (0.0, 14.0));
        expect(sim.nearbyEntrance, isNull);
        expect(sim.gateDiscovered(GateRank.e), isFalse);
        final moved = sim.activeEntrance(GateRank.e)!;
        expect(moved.id, isNot(original));
        expect(moved.spawn, crossMap ? 'bridge' : 'stone_trail');
        reload();
        expect(sim.activeEntrance(GateRank.e)!.id, moved.id);
        guide();
        final before = sim.economy.silver;
        sim.applyCommand(stale);
        expect(sim.economy.silver, before);
        final trip = ride(GateRank.e);
        sim.applyCommand(trip);
        sim.applyCommand(trip);
        expect(sim.economy.silver, before - 20);
        expect(sim.overworldRegionId, moved.map);
        expect(sim.playerX, crossMap ? -12 : -13);
        reload();
        expect(sim.nearbyEntrance?.id, moved.id);
        expect(sim.economy.silver, before - 20);
        sim.enterGate(GateRank.e, doorId: original);
        expect(sim.phase, GamePhase.hub);
        enter(GateRank.e);
        reload();
        expect(sim.inMappedGate, isTrue);
        sim.returnToHub();
        expect(sim.nearbyEntrance?.id, moved.id);
        guide();
        sim.applyCommand(trip);
        expect(sim.overworldRegionId, 'city_main');
        expect(sim.economy.silver, before - 20);
      },
    );
  }

  test('guide rechecks rank, price, balance and proximity before accepting Gold or a free ride', () {
    guide();
    expect(sim.guideQuote(GateRank.d), isNull);
    final old = ride(GateRank.e);
    sim.economy.silver = 19;
    sim.applyCommand(old);
    expect(sim.guideQuote(GateRank.e), isNull);
    expect(sim.economy.silver, 19);
    configure(currency: 'gold', price: 7);
    sim.applyCommand(old);
    final quote = ride(GateRank.e);
    sim.playerX = 0;
    sim.applyCommand(quote);
    expect(sim.economy.gold, 180);
    guide();
    sim.applyCommand(quote);
    expect(sim.economy.gold, 173);
    expect(sim.economy.silver, 19);
    guide();
    configure(price: 0);
    sim.economy.silver = 0;
    sim.applyCommand(ride(GateRank.e));
    expect(sim.nearbyEntrance?.rank, GateRank.e);
  });

  test('D guide charges travel separately and a cleared D route relocates to the mill', () {
    sim.level = GateRank.d.unlockLevel;
    sim.economy.gateClears['e'] = GateRank.d.requiredPrevClears;
    guide();
    sim.applyCommand(ride(GateRank.d));
    expect(sim.economy.silver, 140);
    expect(sim.economy.gateKeys, 5);
    expect(sim.inMappedGate, isFalse);
    enter(GateRank.d);
    expect(sim.economy.gateKeys, 4);
    expect(sim.sceneMap.id, 'webbed_cellar');
    finish();
    expect(sim.activeEntrance(GateRank.d)!.spawn, 'mill');
    expect(sim.economy.gateClears['d'], 1);
    expect(sim.activeEntrance(GateRank.e)!.spawn, 'patrol_ridge_gate');
  });

  test('roaming Gate cooldown persists, blocked replacement waits and a safe map restores travel', () {
    configure(alternative: 0, delay: 30);
    guide();
    sim.applyCommand(ride(GateRank.e));
    final changed = jsonDecode(world);
    changed['maps']['wilderness_north']['spawns']['stone_landing'] = [0, 46];
    final unsafe = WorldMapPatch.parsePublished(jsonEncode(changed));
    expect(
      () => EngineConfig.active!.checkWorld(unsafe.maps),
      throwsFormatException,
    );
    sim.applyMapPatch(unsafe);
    visit('patrol_ridge_gate');
    enter(GateRank.e);
    finish();
    expect(sim.activeEntrance(GateRank.e), isNull);
    reload();
    guide();
    expect(sim.guideQuote(GateRank.e), isNull);
    now = now.add(const Duration(seconds: 31));
    sim.tick(0.05);
    final quote = ride(GateRank.e);
    sim.applyMapPatch(unsafe);
    sim.playerX = 5;
    sim.playerY = -4;
    final before = sim.economy.silver;
    sim.applyCommand(quote);
    expect(sim.economy.silver, before);
    expect(sim.overworldRegionId, 'city_main');
    final blocked = sim.exportSaveJson();
    sim = GameSimulation(clock: () => now)..applyMapPatch(unsafe);
    expect(sim.importSaveJson(blocked), isTrue);
    guide();
    expect(sim.activeEntrance(GateRank.e), isNull);
    expect(sim.guideQuote(GateRank.e), isNull);
    sim.applyMapPatch(patch);
    guide();
    expect(sim.activeEntrance(GateRank.e)?.spawn, 'stone_trail');
    sim.applyCommand(ride(GateRank.e));
    reload();
    expect(sim.nearbyEntrance?.spawn, 'stone_trail');
    expect(sim.economy.silver, before - 20);
  });
}
