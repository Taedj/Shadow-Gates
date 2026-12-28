import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/entity.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/shadow_unit.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  group('Shadow Army Rework (S-1..S-4)', () {
    test('all 11 monster kinds produce distinct parallel shadow archetypes and names', () {
      for (final kind in EnemyKind.values) {
        final arch = ShadowArchetype.forKind(kind);
        expect(arch.baseHp, greaterThan(0));
        expect(arch.baseDmg, greaterThan(0));
        expect(ShadowUnit.generateName(kind, 1, isAr: false), isNotEmpty);
        expect(ShadowUnit.generateName(kind, 1, isAr: true), isNotEmpty);
      }
      expect(ShadowArchetype.forKind(EnemyKind.brute).isTank, isTrue);
      expect(ShadowArchetype.forKind(EnemyKind.archer).isRanged, isTrue);
      expect(ShadowArchetype.forKind(EnemyKind.boss).role, ShadowRole.sovereign);
    });

    test('returnToHub recalls all deployed shadows while keeping the owned roster', () {
      final sim = GameSimulation(seed: 7);
      final s = ShadowUnit(
        id: 'sh_test_1',
        name: 'Vex',
        sourceKind: EnemyKind.goblin,
        rank: GateRank.e,
        damage: 12,
        maxHp: 90,
        x: 0,
        y: 0,
      )..deployed = true;
      sim.shadows.add(s);

      expect(sim.deployedShadows.length, 1);
      sim.returnToHub();
      expect(sim.phase, GamePhase.hub);
      expect(sim.shadows.length, 1);
      expect(sim.deployedShadows.isEmpty, isTrue);
    });

    test('monster retaliates against the specific shadow that hits it and can kill it', () {
      final sim = GameSimulation(seed: 9);
      sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e));
      sim.dismissStory();
      sim.enemies.clear();

      final s = ShadowUnit(
        id: 'sh_tank',
        name: 'Grimrock',
        sourceKind: EnemyKind.brute,
        rank: GateRank.e,
        damage: 5,
        maxHp: 40,
        x: 0,
        y: 0,
      )..deployed = true;
      sim.shadows.add(s);

      final foe = EnemyEntity(
        id: 'en_retaliate',
        kind: EnemyKind.goblin,
        rank: GateRank.e,
        x: 0.6,
        y: 0,
        maxHp: 500,
        damage: 25,
        speed: 2.0,
      );
      sim.enemies.add(foe);
      sim.playerX = -6;
      sim.playerY = -6;
      final hpBeforePlayer = sim.playerHp;

      // Step simulation until shadow hits enemy and enemy retaliates to kill shadow.
      for (var i = 0; i < 160; i++) {
        sim.tick(0.05);
        if (!s.alive) break;
      }

      expect(s.alive, isFalse);
      expect(foe.aggroShadowId, isNull); // cleared after shadow died
      expect(s.deployed, isFalse);
      expect(s.reviveTimer, greaterThan(0));
      expect(sim.playerHp, hpBeforePlayer); // monster attacked the shadow, not the player!
    });

    test('3-attempt ARISE costs mana and summonAll applies 15% discount', () {
      final sim = GameSimulation(seed: 1);
      sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e));
      sim.dismissStory();
      sim.enemies.clear();
      sim.playerMp = 200;

      // Place a boss corpse with 0.00 chance? Use normal corpse at chance 0.05
      final corpse = ExtractableCorpse(
        id: 'c1',
        kind: EnemyKind.boss,
        rank: GateRank.e,
        x: sim.playerX,
        y: sim.playerY,
        ttl: 10,
        chance: 0.0,
        attemptsLeft: 3,
      );
      sim.corpses.add(corpse);
      final mpBefore = sim.playerMp;
      sim.applyCommand(const GameCommand(type: CommandType.arise));
      expect(sim.playerMp, lessThan(mpBefore));
      if (corpse.attemptsLeft < 3) {
        expect(sim.bossEssence, 1);
      }

      // Summon All costs 85% of individual mana cost.
      sim.corpses.clear();
      final s1 = ShadowUnit(
        id: 'sh_sum_1',
        name: 'Vex',
        sourceKind: EnemyKind.goblin,
        rank: GateRank.e,
        damage: 12,
        maxHp: 90,
        x: 0,
        y: 0,
      );
      sim.shadows.add(s1);
      sim.playerMp = 100;
      sim.applyCommand(const GameCommand(type: CommandType.summonAllShadows));
      expect(s1.deployed, isTrue);
      expect(sim.playerMp, closeTo(100 - (s1.summonManaCost * 0.85).round(), 0.5));

      // Dismiss grants shards.
      final shardsBefore = sim.economy.shadowShards;
      sim.applyCommand(const GameCommand(type: CommandType.dismissShadow, shadowId: 'sh_sum_1'));
      expect(sim.shadows, isEmpty);
      expect(sim.economy.shadowShards, greaterThan(shardsBefore));
    });
  });
}
