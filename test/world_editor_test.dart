import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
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
      exported.replaceFirst('"schemaVersion": 1', '"schemaVersion": 2'),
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
        final controller = GameController();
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
        await tester.tap(find.text(AppLocale.t('editor_import')));
        await tester.pumpAndSettle();
        expect(controller.sim.mapRevision, 1);
        await tester.tap(find.byTooltip(AppLocale.t('editor_revert')));
        await tester.pumpAndSettle();
        expect(controller.sim.mapRevision, isNull);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
