import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/entity.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  test('skill projectiles carry their origin and critical hits trigger their clip', () {
    final sim = GameSimulation(seed: 34);
    sim.enterGate(GateRank.e);
    sim.dismissStory();
    final played = <String>[];
    final previous = GameSimulation.onSfx;
    GameSimulation.onSfx = played.add;
    addTearDown(() => GameSimulation.onSfx = previous);
    sim.applyCommand(const GameCommand(type: CommandType.skill, skill: SkillId.storm));
    expect(sim.projectiles, hasLength(6));
    expect(sim.projectiles.every((p) => p.skill == SkillId.storm), isTrue);
    sim.enemies.clear();
    for (var i = 0; i < 80; i++) {
      sim.enemies.add(EnemyEntity(
        id: 'target$i', kind: EnemyKind.goblin, rank: GateRank.e,
        x: sim.playerX + 1, y: sim.playerY, maxHp: 10000, speed: 0, damage: 0,
      ));
    }
    sim.applyCommand(const GameCommand(type: CommandType.skill, skill: SkillId.slash));
    final criticalHits = sim.floatingTexts.where((text) => text.isCrit).length;
    expect(criticalHits, greaterThan(0));
    expect(played.where((clip) => clip == 'crit'), hasLength(criticalHits));
  });

  test('R-09: manual move yields Auto-Battle movement steering', () {
    final sim = GameSimulation(seed: 10);
    sim.applyCommand(
      const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e),
    );
    sim.dismissStory();
    sim.autoBattleEnabled = true;

    // Force an enemy to the right (+x) so Auto-Battle would steer right.
    sim.enemies
      ..clear()
      ..add(
        EnemyEntity(
          id: 't_right',
          kind: EnemyKind.goblin,
          rank: GateRank.e,
          x: 6.0,
          y: 0.0,
          maxHp: 100,
          damage: 5,
          speed: 0.1,
        ),
      );

    // Player drags joystick left (-x).
    sim.applyCommand(const GameCommand(type: CommandType.move, dx: -1, dy: 0));
    for (var i = 0; i < 20; i++) {
      sim.tick(0.05);
    }
    expect(sim.moveInputX, lessThan(0));
    expect(sim.playerX, lessThan(0));

    // The override starts when the stick is released, even after a long hold.
    sim.applyCommand(const GameCommand(type: CommandType.move));
    for (var i = 0; i < 8; i++) {
      sim.tick(0.05);
    }
    expect(sim.moveInputX, 0);
    for (var i = 0; i < 12; i++) {
      sim.tick(0.05);
    }
    expect(sim.moveInputX, greaterThan(0));
  });

  test('R-12: stacked enemies separate instead of collapsing to one point', () {
    final sim = GameSimulation(seed: 20);
    sim.applyCommand(
      const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e),
    );
    sim.dismissStory();
    sim.enemies
      ..clear()
      ..addAll([
        EnemyEntity(
          id: 'e1',
          kind: EnemyKind.goblin,
          rank: GateRank.e,
          x: 2.0,
          y: 2.0,
          maxHp: 100,
          damage: 5,
          speed: 0,
        ),
        EnemyEntity(
          id: 'e2',
          kind: EnemyKind.goblin,
          rank: GateRank.e,
          x: 2.0,
          y: 2.0,
          maxHp: 100,
          damage: 5,
          speed: 0,
        ),
      ]);

    sim.tick(0.016);
    final dx = sim.enemies[0].x - sim.enemies[1].x;
    final dy = sim.enemies[0].y - sim.enemies[1].y;
    final dist = sqrt(dx * dx + dy * dy);
    expect(dist, greaterThan(0.2));
  });

  test('R-12: projectile colliding with a pillar is destroyed', () {
    final sim = GameSimulation(seed: 30);
    sim.applyCommand(
      const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e),
    );
    sim.dismissStory();
    final pillar = sim.layout.pillars.first;
    sim.projectiles
      ..clear()
      ..add(
        Projectile(
          x: pillar.x - pillar.radius - 0.1,
          y: pillar.y,
          vx: 8.0,
          vy: 0.0,
          damage: 10,
          fromPlayer: false,
          colorHex: 0xFFEF4444,
          radius: 0.2,
          ttl: 2.0,
        ),
      );

    sim.tick(0.05);
    expect(sim.projectiles, isEmpty);
  });

  test('Wilderness Dagger Storm projectiles move and expire cleanly', () {
    final sim = GameSimulation(seed: 40);
    sim.playerY = -30;
    sim.applyCommand(
      const GameCommand(type: CommandType.travelDoor, doorId: 'north_gate'),
    );
    expect(sim.overworldRegionId, 'wilderness_north');
    expect(sim.canUseCombatActions, isTrue);

    sim.applyCommand(
      const GameCommand(type: CommandType.skill, skill: SkillId.storm),
    );
    expect(sim.projectiles, isNotEmpty);
    final startX = sim.projectiles.first.x;
    final startY = sim.projectiles.first.y;

    sim.tick(0.05);
    expect(
      sim.projectiles.isNotEmpty &&
          (sim.projectiles.first.x != startX ||
              sim.projectiles.first.y != startY),
      isTrue,
    );

    // After ttl expires, projectiles must be completely removed.
    for (var i = 0; i < 40; i++) {
      sim.tick(0.05);
    }
    expect(sim.projectiles, isEmpty);
  });
}
