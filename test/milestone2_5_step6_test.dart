import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/dungeon_painter.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/ui/game_screen.dart';
import 'package:shadow_gates/ui/sg_joystick.dart';

Future<GameSimulation> openGame(
  WidgetTester tester,
  Size size,
  AppLanguage language,
) async {
  final originalLanguage = AppLocale.current.value;
  AppLocale.setLanguage(language);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(left: 24, top: 20, bottom: 12);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetPadding();
    AppLocale.setLanguage(originalLanguage);
  });
  await tester.pumpWidget(
    ValueListenableBuilder(
      valueListenable: AppLocale.current,
      builder: (_, language, _) => MaterialApp(
        builder: (_, child) => Directionality(
          textDirection: language == AppLanguage.ar
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: child!,
        ),
        home: const GameScreen(),
      ),
    ),
  );
  final canvas = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is DungeonPainter,
  );
  return (tester.widget<CustomPaint>(canvas).painter! as DungeonPainter).sim;
}

Future<void> pumpWorld(WidgetTester tester) async {
  for (var frame = 0; frame < 5; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() {
    SaveStore.resetForTesting();
    SaveStore.configureForTesting(
      writer: (_, _) async => true,
      retryDelays: const [],
    );
  });
  tearDown(SaveStore.resetForTesting);

  final joystick = find.byType(SgJoystick);
  for (final size in [const Size(844, 390), const Size(1280, 720)]) {
    for (final language in AppLanguage.values) {
      testWidgets(
        'overworld touch and region HUD at $size in ${language.name}',
        (tester) async {
          final sim = await openGame(tester, size, language);
          final city = find.text(AppLocale.t('region_city_main'));
          expect(city, findsOneWidget);
          expect(tester.getTopLeft(city).dy, greaterThanOrEqualTo(20));
          expect(
            Directionality.of(tester.element(city)),
            language == AppLanguage.ar ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.getTopLeft(joystick).dx, greaterThanOrEqualTo(24));
          expect(
            tester.getBottomRight(joystick).dy,
            lessThan(size.height - 12),
          );

          sim.playerY = -26;
          final touch = await tester.startGesture(tester.getCenter(joystick));
          await touch.moveBy(const Offset(0, -46));
          await pumpWorld(tester);
          expect(sim.playerY, lessThan(-26));
          expect(sim.overworldRegionId, 'city_main');
          expect(find.byIcon(Icons.door_front_door_outlined), findsOneWidget);
          await tester.tap(find.byKey(const Key('hud_primary_action')));
          await pumpWorld(tester);
          expect(sim.playerY, 53);
          expect(
            find.text(AppLocale.t('region_wilderness_north')),
            findsOneWidget,
          );
          expect(city, findsNothing);
          await touch.moveBy(const Offset(0, -12));
          await touch.up();
          final position = sim.playerY;
          await pumpWorld(tester);
          expect(sim.playerY, position);
          expect(sim.moveInputY, 0);
          await tester.tap(find.byKey(const Key('hud_minimap')));
          await pumpWorld(tester);
          expect(joystick, findsNothing);
          await tester.tap(find.byIcon(Icons.close));
          await pumpWorld(tester);
          sim.playerY = 56;
          await pumpWorld(tester);
          await tester.tap(find.byKey(const Key('hud_primary_action')));
          await pumpWorld(tester);
          expect(sim.playerY, -25);
          expect(city, findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'opening a hub modal neutralizes the held touch and hides the HUD label',
    (tester) async {
      final sim = await openGame(tester, const Size(844, 390), AppLanguage.en);
      final touch = await tester.startGesture(tester.getCenter(joystick));
      await touch.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 33));
      expect(sim.moveInputX, isPositive);

      await tester.tap(find.byTooltip(AppLocale.t('tt_settings')));
      await pumpWorld(tester);
      expect(joystick, findsNothing);
      expect(find.text(AppLocale.t('region_city_main')), findsNothing);
      expect(sim.moveInputX, 0);
      final position = sim.playerX;
      await touch.moveBy(const Offset(20, 0));
      await touch.up();
      await tester.tap(find.byIcon(Icons.close));
      await pumpWorld(tester);
      expect(joystick, findsOneWidget);
      expect(find.text(AppLocale.t('region_city_main')), findsOneWidget);
      expect(sim.playerX, position);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Gate entry keeps dungeon touch controls and pause clears input',
    (tester) async {
      final sim = await openGame(tester, const Size(844, 390), AppLanguage.en);
      await tester.tap(find.byTooltip(AppLocale.t('enter_gate')));
      await tester.pump();
      await tester.tap(find.text(AppLocale.t('enter_free')).first);
      await tester.pump();
      final storyOk = find.text(AppLocale.t('ok'));
      if (storyOk.evaluate().isNotEmpty) {
        await tester.tap(storyOk);
        await tester.pump();
      }
      expect(sim.phase, GamePhase.inDungeon);
      expect(find.text(AppLocale.t('region_city_main')), findsNothing);
      expect(joystick, findsOneWidget);

      final touch = await tester.startGesture(tester.getCenter(joystick));
      await touch.moveBy(const Offset(40, 0));
      expect(sim.moveInputX, isPositive);
      await tester.tap(find.byTooltip(AppLocale.t('tt_pause')));
      await tester.pump();
      expect(joystick, findsNothing);
      expect(sim.moveInputX, 0);
      await touch.up();
      await tester.tap(find.text(AppLocale.t('resume')));
      await tester.pump();
      expect(joystick, findsOneWidget);
      expect(sim.moveInputX, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
