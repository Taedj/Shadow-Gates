import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/capability_registry.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  group('M1.1 / M1.2 map.rules.speed capability contract', () {
    test('defaults, validates bounds, and preserves sibling fields on round-trip', () {
      const cap = CapabilityRegistry.mapRulesSpeed;
      expect(cap.validateDouble(null), 1.0);
      expect(cap.validateDouble(0.85), 0.85);
      expect(() => cap.validateDouble(0.05), throwsFormatException);
      expect(() => cap.validateDouble(5.1), throwsFormatException);
      expect(() => cap.validateDouble(double.nan), throwsFormatException);

      final baseJson = jsonDecode(
        File('test/fixtures/engine/world.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final maps = baseJson['maps'] as Map<String, dynamic>;
      final cityMap = maps['city_main'] as Map<String, dynamic>;
      final cityRules = Map<String, dynamic>.from((cityMap['rules'] as Map?) ?? const {});
      cityRules['speed'] = 0.85;
      cityRules['combat'] = false;
      cityRules['weather'] = 'mana_motes';
      cityRules['doorRadius'] = 2.5;
      cityMap['rules'] = cityRules;
      final patch = WorldMapPatch.parsePublished(jsonEncode(baseJson));
      final city = patch.maps['city_main']!;
      expect(city.speed, closeTo(0.85, 1e-9));
      expect(city.combat, isFalse);
      expect(city.weather, 'mana_motes');
      expect(city.travelDoors.first.radius, closeTo(2.5, 1e-9));
    });

    test('0.85x map speed scales both overworld walk and dash displacement', () {
      WorldMapPatch loadWithSpeed(String mapId, double speedMult, {bool? combat}) {
        final data = jsonDecode(
          File('test/fixtures/engine/world.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        final maps = data['maps'] as Map<String, dynamic>;
        final m = maps[mapId] as Map<String, dynamic>;
        final rules = Map<String, dynamic>.from((m['rules'] as Map?) ?? const {});
        rules['speed'] = speedMult;
        if (combat != null) rules['combat'] = combat;
        m['rules'] = rules;
        return WorldMapPatch.parsePublished(jsonEncode(data));
      }

      double displacement(double speedMult, {bool city = false, bool dash = false}) {
        final patch = loadWithSpeed('wilderness_north', speedMult, combat: true);
        final sim = GameSimulation(seed: 7)..applyMapPatch(patch);
        if (!city) {
          final northDoor = sim.overworldMap.travelDoors
              .firstWhere((d) => d.id == 'north_gate');
          sim.playerX = northDoor.position.x;
          sim.playerY = northDoor.position.y;
          sim.applyCommand(
            const GameCommand(type: CommandType.travelDoor, doorId: 'north_gate'),
          );
          expect(sim.overworldMap.id, 'wilderness_north');
        }
        final startX = sim.playerX;
        sim.applyCommand(const GameCommand(type: CommandType.move, dx: 1, dy: 0));
        if (dash) {
          sim.applyCommand(const GameCommand(type: CommandType.skill, skill: SkillId.dash));
        }
        sim.tick(0.05);
        return sim.playerX - startX;
      }

      final baseWalk = displacement(1.0);
      final slowWalk = displacement(0.85);
      expect(baseWalk, greaterThan(0));
      expect(slowWalk / baseWalk, closeTo(0.85, 1e-4));

      final baseDash = displacement(1.0, dash: true);
      final slowDash = displacement(0.85, dash: true);
      expect(baseDash, greaterThan(baseWalk));
      expect(slowDash / baseDash, closeTo(0.85, 1e-4));
      final cityWalk = displacement(1.0, city: true);
      expect(cityWalk, greaterThan(0));
      expect(displacement(0.85, city: true), closeTo(cityWalk, 1e-6));
    });

    test('generated Builder capabilities metadata matches Dart registry', () {
      final file = File('tool/world_editor/capabilities.generated.json');
      expect(file.existsSync(), isTrue);
      final actual = file.readAsStringSync().replaceAll('\r\n', '\n');
      final expected =
          '${const JsonEncoder.withIndent('  ').convert(CapabilityRegistry.toJson())}\n';
      expect(actual, expected);
    });
  });
}
