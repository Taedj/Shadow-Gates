import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/world.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void move(GameSimulation sim, double x, double y) {
  sim.applyCommand(GameCommand(type: CommandType.move, dx: x, dy: y));
}

void walkNorth(GameSimulation sim) {
  move(sim, 0, -1);
  for (var i = 0; i < 300 && sim.nearbyTravelDoor == null; i++) {
    sim.tick(0.05);
  }
  sim.applyCommand(
    const GameCommand(type: CommandType.travelDoor, doorId: 'north_gate'),
  );
}

void main() {
  late GameSimulation sim;
  setUp(() => sim = GameSimulation());

  test('hub starts in the city and accepts normalized move commands', () {
    expect(sim.phase, GamePhase.hub);
    expect(sim.overworldRegionId, 'city_main');
    expect((sim.playerX, sim.playerY), (0, 0));

    sim.autoBattleEnabled = true;
    move(sim, 1, -1);
    sim.tick(0.05);
    expect(sim.playerX, isPositive);
    expect(sim.playerY, isNegative);
    expect(
      sqrt(sim.playerVx * sim.playerVx + sim.playerVy * sim.playerVy),
      closeTo(sim.derived.moveSpeed, 1e-9),
    );
    expect(sim.enemies, isEmpty);

    move(sim, 0, 0);
    final position = (sim.playerX, sim.playerY);
    sim.tick(0.05);
    expect((sim.playerX, sim.playerY), position);
    expect((sim.playerVx, sim.playerVy), (0, 0));
  });

  test('pause, zero dt and nonfinite commands do not move the player', () {
    move(sim, 0, 1);
    sim.paused = true;
    sim.tick(0.05);
    sim.paused = false;
    sim.tick(0);
    expect((sim.playerX, sim.playerY), (0, 0));

    move(sim, double.infinity, 1);
    sim.tick(0.05);
    expect((sim.playerX, sim.playerY), (0, 0));
    expect((sim.facingX, sim.facingY), (0, 1));
  });

  test('travel requires a nearby door and returns to a safe arrival', () {
    const north = GameCommand(
      type: CommandType.travelDoor,
      doorId: 'north_gate',
    );
    const south = GameCommand(
      type: CommandType.travelDoor,
      doorId: 'south_gate',
    );
    sim.applyCommand(north);
    expect(sim.overworldRegionId, 'city_main');
    sim.playerY = -30;
    move(sim, 0, -1);
    sim.tick(0.05);
    expect(sim.playerY, -30);
    sim.applyCommand(south);
    expect(sim.overworldRegionId, 'city_main');
    sim.paused = true;
    sim.applyCommand(north);
    expect(sim.overworldRegionId, 'city_main');
    sim.paused = false;
    sim.applyCommand(north);
    expect(sim.overworldRegionId, 'wilderness_north');
    expect((sim.playerX, sim.playerY), (0, 53));
    expect((sim.moveInputY, sim.playerVy), (0, 0));
    sim.applyCommand(south);
    expect(sim.overworldRegionId, 'wilderness_north');
    sim.playerY = 56;
    sim.applyCommand(south);
    expect(sim.overworldRegionId, 'city_main');
    expect(sim.playerY, -25);
    expect(sim.nearbyTravelDoor, isNull);
  });

  test('discovery is local to each map and retained during a round trip', () {
    walkNorth(sim);
    expect(sim.visibleMapLandmarks, isEmpty);
    sim.playerY = 15;
    sim.tick(0.05);
    expect(sim.visibleMapLandmarks.single.id, 'standing_stone');
    sim.playerY = 56;
    sim.applyCommand(
      const GameCommand(type: CommandType.travelDoor, doorId: 'south_gate'),
    );
    expect(sim.visibleMapLandmarks.map((m) => m.id), [
      'guild_hall',
      'dungeon_portal',
    ]);
    walkNorth(sim);
    expect(sim.visibleMapLandmarks.single.id, 'standing_stone');
  });

  for (final side in [-1.0, 1.0]) {
    test('diagonal movement slides along the city edge on side $side', () {
      sim.playerX = side * 29.9;
      move(sim, side, -1);
      sim.tick(0.05);
      final map = sim.overworldMap;
      final r1 =
          pow((sim.playerX - map.centerX) / map.walkRadiusX, 2) +
          pow((sim.playerY - map.centerY) / map.walkRadiusY, 2);
      expect(r1, lessThanOrEqualTo(1.000001));
      final firstY = sim.playerY;
      sim.tick(0.05);
      final r2 =
          pow((sim.playerX - map.centerX) / map.walkRadiusX, 2) +
          pow((sim.playerY - map.centerY) / map.walkRadiusY, 2);
      expect(r2, closeTo(1.0, 1e-5));
      expect(sim.playerX * side, greaterThan(0));
      expect(sim.playerY, lessThan(firstY));
      expect(sim.overworldRegionId, 'city_main');
    });

    test('wilderness south edge cannot trigger travel on side $side', () {
      walkNorth(sim);
      final map = sim.overworldMap;
      sim.playerX = side * 30;
      sim.playerY = 53.0;
      move(sim, 0, 1);
      for (var i = 0; i < 40; i++) {
        sim.tick(0.05);
      }
      final normR =
          pow((sim.playerX - map.centerX) / map.walkRadiusX, 2) +
          pow((sim.playerY - map.centerY) / map.walkRadiusY, 2);
      expect(normR, lessThanOrEqualTo(1.000001));
      expect(sim.playerY, greaterThan(53.0));
      expect(sim.nearbyTravelDoor, isNull);
      expect(sim.overworldRegionId, 'wilderness_north');
    });
  }

  test('wilderness movement clamps to the outer circular boundary', () {
    walkNorth(sim);
    final map = sim.overworldMap;
    move(sim, 1, -1);
    for (var i = 0; i < 900; i++) {
      sim.tick(0.05);
      final normR =
          pow((sim.playerX - map.centerX) / map.walkRadiusX, 2) +
          pow((sim.playerY - map.centerY) / map.walkRadiusY, 2);
      expect(normR, lessThanOrEqualTo(1.000001));
      final position = WorldPosition(sim.playerX, sim.playerY);
      expect(map.walkBounds.contains(position), isTrue);
    }
    final finalR =
        pow((sim.playerX - map.centerX) / map.walkRadiusX, 2) +
        pow((sim.playerY - map.centerY) / map.walkRadiusY, 2);
    expect(finalR, closeTo(1.0, 1e-5));
    // Square corner (78, -58) must be pulled inside the ellipse.
    expect(sim.playerX, lessThan(78));
    expect(sim.playerY, greaterThan(-58));
    expect(sim.overworldRegionId, 'wilderness_north');
  });

  test('Gate entry and retry preserve the original return location', () {
    walkNorth(sim);
    final position = (sim.playerX, sim.playerY);
    sim.applyCommand(
      const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e),
    );
    sim.dismissStory(); // System prologue message auto-pauses until OK
    expect(sim.phase, GamePhase.inDungeon);
    expect(sim.enemies, isNotEmpty);
    expect((sim.playerX, sim.playerY), (0, 0));
    expect((sim.moveInputX, sim.moveInputY), (0, 0));

    move(sim, 1, 0);
    sim.tick(0.05);
    expect(sim.playerX, isPositive);
    sim.phase = GamePhase.defeat;
    sim.enterGate(GateRank.e);
    expect((sim.playerX, sim.playerY), (0, 0));
    sim.applyCommand(const GameCommand(type: CommandType.returnHub));
    expect(sim.phase, GamePhase.hub);
    expect((sim.playerX, sim.playerY), position);
    expect(sim.overworldRegionId, 'wilderness_north');
    expect((sim.playerVx, sim.playerVy), (0, 0));
    sim.tick(0.05);
    sim.returnToHub();
    expect((sim.playerX, sim.playerY), position);
  });

  test('Tower victory and next floor preserve the same return location', () {
    walkNorth(sim);
    final position = (sim.playerX, sim.playerY);
    sim.enterTowerFloor();
    expect(sim.phase, GamePhase.inDungeon);
    expect(sim.inTowerMode, isTrue);
    expect((sim.playerX, sim.playerY), (0, 0));

    sim.enemies.clear();
    sim.tick(0.05);
    expect(sim.phase, GamePhase.victory);
    expect(sim.currentTowerFloor, 2);
    sim.enterTowerFloor();
    expect((sim.playerX, sim.playerY), (0, 0));
    sim.returnToHub();
    expect((sim.playerX, sim.playerY), position);
    expect(sim.overworldRegionId, 'wilderness_north');
  });

  test('a refused Gate entry leaves the overworld position intact', () {
    walkNorth(sim);
    final position = (sim.playerX, sim.playerY);
    sim.economy.gateKeys = 0;
    sim.enterGate(GateRank.d);
    expect(sim.phase, GamePhase.hub);
    expect((sim.playerX, sim.playerY), position);
    expect(sim.overworldRegionId, 'wilderness_north');
  });

  test('reset from the Tower clears the saved overworld location', () {
    walkNorth(sim);
    sim.enterTowerFloor();
    sim.resetProgress();
    expect(sim.phase, GamePhase.hub);
    expect((sim.playerX, sim.playerY), (0, 0));
    expect(sim.overworldRegionId, 'city_main');
    sim.enterGate(GateRank.e);
    sim.returnToHub();
    expect((sim.playerX, sim.playerY), (0, 0));
  });

  test('overworld movement keeps the save bytes and version unchanged', () {
    final save = sim.exportSaveJson();
    final saveVersion = sim.saveVersion;
    walkNorth(sim);
    expect(sim.overworldRegionId, 'wilderness_north');
    expect(sim.exportSaveJson(), save);
    expect(sim.saveVersion, saveVersion);
    final reopened = GameSimulation();
    expect(reopened.importSaveJson(save), isTrue);
    expect((reopened.playerX, reopened.playerY), (0, 0));
    expect(reopened.overworldRegionId, 'city_main');
  });
}
