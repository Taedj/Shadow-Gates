import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/encounter_contract.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/event_receipt_log.dart';
import 'package:shadow_gates/core/models/map_link_contract.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';

void main() {
  group('M4.1 MapLinkContract', () {
    test('live delivery world fixture has valid two-way travel links', () {
      final raw = File('test/fixtures/engine/world.json').readAsStringSync();
      final patch = WorldMapPatch.parsePublished(raw);
      final issues = MapLinkContract.validate(patch.maps);
      expect(issues, isEmpty);
    });
  });

  group('M5.1 EncounterContract', () {
    test('validates bounded spawn caps and strictly descending boss phases', () {
      const valid = EncounterDef(
        id: 'gate_e_goblin',
        bossId: 'boss',
        bossPhaseThresholds: [0.7, 0.35],
        waves: [
          EncounterWaveDef(enemyIds: ['goblin', 'archer'], maxAlive: 8, eliteCount: 1),
          EncounterWaveDef(enemyIds: ['brute'], maxAlive: 4),
        ],
      );
      expect(() => valid.validate(), returnsNormally);

      const badPhases = EncounterDef(
        id: 'bad_phases',
        bossPhaseThresholds: [0.4, 0.6],
        waves: [EncounterWaveDef(enemyIds: ['goblin'], maxAlive: 4)],
      );
      expect(() => badPhases.validate(), throwsFormatException);

      const badCap = EncounterDef(
        id: 'bad_cap',
        waves: [EncounterWaveDef(enemyIds: ['goblin'], maxAlive: 99)],
      );
      expect(() => badCap.validate(), throwsFormatException);
    });
  });

  group('M7.1 GameCommand round-trip & EventReceiptLog (R-14)', () {
    test('GameCommand preserves subEvolution and isHpPotion across JSON round-trip', () {
      const cmd = GameCommand(
        type: CommandType.changeSubEvolution,
        subEvolution: SubEvolution.nightblade,
        isHpPotion: false,
        timestampMs: 123456,
      );
      final reparsed = GameCommand.fromJson(jsonDecode(jsonEncode(cmd.toJson())) as Map<String, dynamic>);
      expect(reparsed.type, CommandType.changeSubEvolution);
      expect(reparsed.subEvolution, SubEvolution.nightblade);
      expect(reparsed.isHpPotion, isFalse);
      expect(reparsed.timestampMs, 123456);
    });

    test('EventReceiptLog prevents duplicate grants and stays bounded', () {
      final log = EventReceiptLog(maxEntries: 2);
      expect(log.recordOnce('q1'), isTrue);
      expect(log.recordOnce('q1'), isFalse);
      expect(log.recordOnce('q2'), isTrue);
      expect(log.recordOnce('q3'), isTrue);
      expect(log.hasReceipt('q1'), isFalse); // evicted
      expect(log.hasReceipt('q2'), isTrue);
      expect(log.hasReceipt('q3'), isTrue);
      expect(log.toJson(), ['q2', 'q3']);
    });
  });
}
