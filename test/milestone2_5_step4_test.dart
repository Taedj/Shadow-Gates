import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/dungeon_painter.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/ui/game_screen.dart';

void main() {
  late AppLanguage originalLanguage;

  setUp(() {
    originalLanguage = AppLocale.current.value;
    SaveStore.resetForTesting();
    SaveStore.configureForTesting(
      writer: (_, _) async => true,
      retryDelays: const [],
    );
  });

  tearDown(() {
    SaveStore.resetForTesting();
    AppLocale.setLanguage(originalLanguage);
  });

  testWidgets('camera follows smoothly inside the city and snaps on travel', (
    tester,
  ) async {
    final sim = GameSimulation()..playerY = -19.9;
    final controller = GameController(simulation: sim);
    controller.updateViewport(844, 390, 26);
    controller.attachTicker(tester);
    sim.applyCommand(const GameCommand(type: CommandType.move, dy: -1));

    await tester.pump();
    final before = controller.cameraSnapshot;
    await tester.pump(const Duration(milliseconds: 50));
    expect(sim.overworldRegionId, 'city_main');
    final after = controller.cameraSnapshot;
    expect(after.y, lessThan(before.y));
    expect(after.y, greaterThan(sim.playerY - sim.derived.moveSpeed * 0.08));
    expect(after.y, isNot(sim.playerY));
    sim.playerY = -28;
    controller.send(
      const GameCommand(type: CommandType.travelDoor, doorId: 'north_gate'),
    );
    expect(
      controller.cameraSnapshot.y,
      closeTo(60 - 390 / (2 * 26 * 0.66), 1e-9),
    );
    controller.dispose();
  });

  test('phone viewport clamps to the full wilderness envelope', () {
    final sim = GameSimulation()
      ..playerY = -28
      ..applyCommand(
        const GameCommand(type: CommandType.travelDoor, doorId: 'north_gate'),
      )
      ..playerX = 78
      ..playerY = -58;
    final controller = GameController(simulation: sim);
    addTearDown(controller.dispose);
    final scale = DungeonPainter.baseScaleForViewport(844, 390);
    controller.updateViewport(844, 390, scale);
    final snapshot = controller.cameraSnapshot;
    expect(snapshot.baseScale, 26);
    expect(snapshot.zoom, 1);
    expect(snapshot.x, closeTo(80 - 844 / (2 * scale), 1e-9));
    expect(snapshot.y, closeTo(-60 + 390 / (2 * scale * 0.66), 1e-9));
  });

  testWidgets('camera snaps to Gate, retry, Tower and restored hub positions', (
    tester,
  ) async {
    final sim = GameSimulation()..playerY = -25;
    final controller = GameController(simulation: sim);
    // A small viewport leaves room for the camera to follow inside the arena.
    controller.updateViewport(240, 120, 24);
    expect(controller.cameraSnapshot.y, -25);
    controller.send(
      const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e),
    );
    expect(controller.cameraSnapshot.y, 0);

    sim.playerY = -3;
    controller.attachTicker(tester);
    await tester.pump();
    expect(controller.cameraSnapshot.y, isNegative);

    sim.phase = GamePhase.defeat;
    controller.send(
      const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e),
    );
    expect(controller.cameraSnapshot.y, 0);
    controller.send(const GameCommand(type: CommandType.enterTowerFloor));
    expect(controller.cameraSnapshot.y, 0);
    controller.send(const GameCommand(type: CommandType.returnHub));
    expect(controller.cameraSnapshot.y, -25);
    controller.dispose();
  });

  test(
    'viewport updates preserve a valid position and clamp to final extents',
    () {
      final sim = GameSimulation()
        ..enterGate(GateRank.e)
        ..playerX = 4;
      final controller = GameController(simulation: sim);
      addTearDown(controller.dispose);
      controller.updateViewport(240, 120, 24);
      expect(controller.cameraSnapshot.x, 4);

      controller.updateViewport(600, 300, 56);
      expect(controller.cameraSnapshot.x, 4);
      controller.updateViewport(844, 390, 26);
      final snapshot = controller.cameraSnapshot;
      expect(snapshot.x, 0);
      expect(snapshot.y, 0);
      expect(snapshot.viewportWidth, 844);
      expect(snapshot.viewportHeight, 390);
      controller.updateViewport(0, 390, 26);
      controller.updateViewport(844, double.nan, 26);
      controller.updateViewport(844, 390, 0);
      controller.updateViewport(844, 390, 26);
      expect(controller.cameraSnapshot, snapshot);
      expect(controller.frameTick.value, 0);
    },
  );

  testWidgets('paused ticks stop camera follow and routine invalidation', (
    tester,
  ) async {
    final sim = GameSimulation();
    final controller = GameController(simulation: sim);
    controller.updateViewport(844, 390, 26);
    controller.attachTicker(tester);
    await tester.pump();

    final before = controller.cameraSnapshot;
    final frame = controller.frameTick.value;
    sim.paused = true;
    sim.playerX = 5;
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.cameraSnapshot, before);
    expect(controller.frameTick.value, frame);

    sim.paused = false;
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.cameraSnapshot.x, greaterThan(before.x));
    expect(controller.frameTick.value, frame + 1);
    controller.dispose();
  });

  testWidgets('shake decay paints its last zero-shake frame while paused', (
    tester,
  ) async {
    final sim = GameSimulation()..paused = true;
    final controller = GameController(simulation: sim);
    controller.attachTicker(tester);
    await tester.pump();
    expect(controller.frameTick.value, 0);

    sim.shakeIntensity = 0.2;
    await tester.pump(const Duration(milliseconds: 20));
    expect(sim.shakeIntensity, 0);
    expect(controller.frameTick.value, 1);
    await tester.pump(const Duration(milliseconds: 20));
    expect(controller.frameTick.value, 1);

    controller.send(const GameCommand(type: CommandType.enterTowerFloor));
    expect(controller.frameTick.value, 2);
    controller.dispose();
  });

  testWidgets(
    'world layer stays cached through paused HUD updates and repaints on locale and resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(844, 390);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const MaterialApp(home: GameScreen()));
      final world = find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is DungeonPainter,
      );
      final worldBoundary = find.byWidgetPredicate(
        (widget) =>
            widget is RepaintBoundary &&
            widget.child is CustomPaint &&
            (widget.child! as CustomPaint).painter is DungeonPainter,
      );
      final painter =
          tester.widget<CustomPaint>(world).painter! as DungeonPainter;
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        worldBoundary,
      );
      expect(boundary.size, const Size(844, 390));
      painter.sim.paused = true;
      final picture = (boundary.debugLayer! as OffsetLayer).firstChild;
      expect(picture, isNotNull);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.widget<CustomPaint>(world).painter, same(painter));
      expect((boundary.debugLayer! as OffsetLayer).firstChild, same(picture));

      AppLocale.setLanguage(AppLocale.isAr ? AppLanguage.en : AppLanguage.ar);
      await tester.pump();
      final localized = (boundary.debugLayer! as OffsetLayer).firstChild;
      expect(localized, isNot(same(picture)));
      tester.view.physicalSize = const Size(1280, 720);
      await tester.pump();
      expect(boundary.size, const Size(1280, 720));
      expect(
        (boundary.debugLayer! as OffsetLayer).firstChild,
        isNot(same(localized)),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
