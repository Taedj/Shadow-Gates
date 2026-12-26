import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/world_content.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/dungeon_painter.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/iso_projection.dart';
import 'package:shadow_gates/engine/overworld_renderer.dart';

void main() {
  test('culling admits a tall prop only on the active map', () {
    const size = Size(180, 120);
    const projection = IsoProjection(
      center: Offset(90, 60),
      scale: 30,
      cameraX: -22,
      cameraY: 0,
    );
    final props = OverworldRenderer()
        .visibleProps(size, projection, 'wilderness_north')
        .map((prop) => prop.id);
    expect(projection.project(-22, 9).dy, greaterThan(size.height + 24));
    expect(
      OverworldRenderer().visibleProps(size, projection, 'city_main'),
      isEmpty,
    );
    expect(props, contains('wilderness_north_old_tree'));
    expect(props, isNot(contains('city_main_gate_portal')));
    expect(props, isNot(contains('wilderness_north_pine_tree')));
    expect(props, isNot(contains('wilderness_north_trail_start')));
  });

  test('draw order uses ground Y, then actor priority and stable prop ID', () {
    final wilderness = WorldCatalog.kInitialWorldContent['wilderness_north']!;
    final tree = wilderness.objects.firstWhere(
      (object) => object.id == 'wilderness_north_old_tree',
    );
    final drawOrder = [
      WorldDrawable(10, () {}, id: 'player', priority: 3),
      WorldDrawable(10, () {}, id: 'stone_b'),
      WorldDrawable(tree.y, () {}, id: tree.id),
      WorldDrawable(10, () {}, id: 'stone_a'),
    ]..sort(WorldDrawable.compareDepth);
    expect(drawOrder.map((drawable) => drawable.id), [
      tree.id,
      'stone_a',
      'stone_b',
      'player',
    ]);
  });

  testWidgets(
    'painter renders the city, north door, wilderness, Gate and Tower',
    (_) async {
      final sim = GameSimulation();
      void paint(Size size, {bool checkArise = false}) {
        final controller = GameController(simulation: sim);
        final painter = DungeonPainter(
          sim,
          readCamera: () => controller.cameraSnapshot,
          repaintListenable: controller.frameTick,
        );
        controller.updateViewport(
          size.width,
          size.height,
          DungeonPainter.baseScaleForViewport(size.width, size.height),
        );
        final originalLanguage = AppLocale.current.value;
        try {
          final languages = checkArise
              ? AppLanguage.values
              : [originalLanguage];
          for (final language in languages) {
            AppLocale.setLanguage(language);
            final recorder = PictureRecorder();
            painter.paint(Canvas(recorder), size);
            recorder.endRecording().dispose();
          }
        } finally {
          AppLocale.setLanguage(originalLanguage);
          painter.dispose();
          controller.dispose();
        }
      }

      const phone = Size(844, 390);
      const tablet = Size(1280, 720);
      paint(phone);
      sim.playerY = -28;
      paint(tablet);
      sim.applyCommand(
        const GameCommand(type: CommandType.travelDoor, doorId: 'north_gate'),
      );
      sim.applyCommand(const GameCommand(type: CommandType.move, dy: -1));
      for (var i = 0; i < 48; i++) {
        sim.tick(0.05);
      }
      expect(sim.overworldRegionId, 'wilderness_north');
      paint(phone);
      sim.enterGate(GateRank.e);
      sim.debugSpawnAriseCorpse();
      sim.debugSpawnAriseCorpse();
      paint(phone, checkArise: true);
      sim.enterTowerFloor();
      paint(tablet);
    },
  );
}
