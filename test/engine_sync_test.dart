import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/engine_sync.dart';

void main() {
  tearDown(() {
    EngineConfig.clear();
  });

  group('EngineConfig & EngineSync', () {
    const validEngine = '''
{
  "schemaVersion": 1,
  "revision": 3,
  "prefabs": {
    "enemy.goblin": {"kind": "monster", "baseHp": 75, "baseDmg": 14, "speed": 2.8}
  },
  "skills": {
    "skill_slash": {"cooldown": 0.40, "range": 3.0, "damagePct": 135},
    "skill_storm": {"cooldown": 3.2, "range": 9.0, "damagePct": 85}
  },
  "waves": {
    "e": {
      "bossId": "enemy.boss",
      "bossPhases": [0.7, 0.35],
      "waves": [
        {"enemies": [{"id": "goblin", "count": 4}], "eliteCount": 1, "maxAlive": 8}
      ]
    }
  },
  "systemMessages": [
    {"id": "msg_1", "titleEn": "ALERT", "titleAr": "تنبيه", "bodyEn": "Boss near", "bodyAr": "زعيم قريب"}
  ]
}
''';

    test('parses, persists, and overrides skill cooldown live', () async {
      final sim = GameSimulation(seed: 1);
      final baseSlashCd = sim.cooldownDuration(SkillId.slash);

      final persisted = <String>[];
      final sync = EngineSync(
        persistJson: (raw) async => persisted.add(raw),
        fetchText: (_) async => validEngine,
      );
      await sync.refresh();

      expect(sync.status, EngineSyncStatus.current);
      expect(persisted.length, 1);
      expect(sim.cooldownDuration(SkillId.slash), closeTo(0.40, 1e-6));
      expect(sim.cooldownDuration(SkillId.slash), isNot(baseSlashCd));
      expect(EngineConfig.active?.waves[GateRank.e]?.first.eliteCount, 1);
      expect(EngineConfig.active?.systemMessages.first.titleAr, 'تنبيه');
    });

    test('rejects revision downgrade on refresh', () async {
      final sync = EngineSync(
        cachedJson: validEngine,
        persistJson: (_) async {},
        fetchText: (_) async => '{"schemaVersion": 1, "revision": 2}',
      );
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.failed);
      expect(sync.config?.revision, 3);
    });

    test('partial skill updates survive failed writes, retry and restart', () async {
      const partial = '''
      {"schemaVersion":1,"revision":4,"skills":{
        "skill_slash":{"cooldown":0.35},"skill_dash":{"cooldown":1.2},
        "skill_storm":{"cooldown":2.4},"skill_domain":{"cooldown":7.5}
      }}
      ''';
      var canSave = false;
      String? saved;
      final sync = EngineSync(
        cachedJson: validEngine,
        persistJson: (raw) async {
          if (!canSave) throw Exception('Storage unavailable');
          saved = raw;
        },
        fetchText: (_) async => partial,
      );
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.failed);
      expect(sync.config?.revision, 3);
      expect(EngineConfig.active?.revision, 3);
      canSave = true;
      await sync.refresh();
      expect(saved, partial);
      EngineConfig.clear();
      final reopened = EngineSync(
        cachedJson: saved,
        persistJson: (_) async => fail('Already cached'),
        fetchText: (_) async => '{"schemaVersion":1,"revision":4}',
      );
      await reopened.refresh();
      final sim = GameSimulation(seed: 1);
      expect(SkillId.values.map(sim.cooldownDuration), [0.35, 1.2, 2.4, 7.5]);
    });

    test('malformed cached and remote values keep the last good config', () async {
      const bad = '{"schemaVersion":1,"revision":5,"skills":{"a":{"sfxClip":3}}}';
      final sync = EngineSync(
        cachedJson: bad,
        persistJson: (_) async {},
        fetchText: (_) async => bad,
      );
      expect(sync.config, isNull);
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.failed);
      expect(EngineConfig.active, isNull);
      final cached = EngineSync(
        cachedJson: validEngine,
        persistJson: (_) async => fail('Invalid data must stay out of storage'),
        fetchText: (_) async => bad,
      );
      await cached.refresh();
      expect(cached.status, EngineSyncStatus.failed);
      expect(EngineConfig.active?.revision, 3);
    });
  });
}
