import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/dev_bundle_documents.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/dungeon_painter.dart';
import 'package:shadow_gates/engine/locale_sync.dart';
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
  final namedWorld = WorldMapPatch.parsePublished(
    File('test/fixtures/engine/three_maps.json').readAsStringSync(),
  );
  final names = File('test/fixtures/engine/map_names.json').readAsStringSync();
  final worldData = jsonDecode(File('test/fixtures/engine/three_maps.json').readAsStringSync());
  worldData['schemaVersion'] = 6;
  final forestMap = worldData['maps']['shadow_forest'];
  forestMap['landmarks'] = jsonDecode(File('test/fixtures/engine/landmarks.json').readAsStringSync());
  forestMap['rules']['discoveryRadius'] = 3;
  final landmarkWorld = jsonEncode(worldData);
  test('landmark bundles require a compatible Android build', () {
    final docs = DevBundleDocuments(
      (path) => path == DevBundleDocuments.worldPath
          ? landmarkWorld
          : '{"schemaVersion":1,"revision":1,"assets":{}}',
      DevBundleDocuments.requiredDocuments.toSet(),
    );
    expect(() => docs.checkMinimumBuild(15), throwsFormatException);
    docs.checkMinimumBuild(16);
  });
  for (final size in [const Size(844, 390), const Size(1280, 720)]) {
    for (final language in AppLanguage.values) {
      testWidgets('custom landmark discovery at $size in ${language.name}', (tester) async {
        final sim = await openGame(tester, size, language);
        sim.applyMapPatch(WorldMapPatch.parsePublished(landmarkWorld));
        final gate = sim.overworldMap.travelDoors.singleWhere((door) => door.id == 'to_shadow_forest');
        sim.playerX = gate.position.x;
        sim.playerY = gate.position.y;
        await pumpWorld(tester);
        await tester.tap(find.byKey(const Key('hud_primary_action')));
        await pumpWorld(tester);
        expect(sim.visibleMapLandmarks.single.id, 'landmark_2');
        sim.playerX = 8.9;
        await pumpWorld(tester);
        expect(sim.visibleMapLandmarks, hasLength(1));
        sim.playerX = 9;
        await pumpWorld(tester);
        sim.playerX = 0;
        await pumpWorld(tester);
        expect(sim.visibleMapLandmarks, hasLength(2));
        await tester.tap(find.byKey(const Key('hud_minimap')));
        await pumpWorld(tester);
        expect(find.text(AppLocale.isAr ? 'التلة' : 'Hill'), findsOneWidget);
        expect(find.text(AppLocale.isAr ? 'المخيم' : 'Camp'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('map names survive offline travel at $size in ${language.name}', (
        tester,
      ) async {
        addTearDown(AppLocale.clearOverrides);
        final sync = LocaleSync(
          cachedJson: names,
          fetchText: (_) async => throw const SocketException('offline'),
          persistJson: (_) async => fail('Offline refresh replaced the cache'),
        );
        addTearDown(sync.dispose);
        await sync.refresh();
        expect(sync.status, LocaleSyncStatus.failed);
        final sim = await openGame(tester, size, language);
        sim.applyMapPatch(namedWorld);
        final city = AppLocale.isAr ? 'قلعة القمر' : 'Moon Citadel';
        final forest = AppLocale.isAr ? 'غابة الهمس' : 'Whispering Woods';
        expect(find.text(city), findsOneWidget);

        Future<void> travel(String id, String destination) async {
          final gate = sim.overworldMap.travelDoors.singleWhere(
            (door) => door.id == id,
          );
          sim.playerX = gate.position.x;
          sim.playerY = gate.position.y;
          await pumpWorld(tester);
          final label = AppLocale.t('map_travel_to', {'map': destination});
          expect(find.byTooltip(label), findsOneWidget);
          await tester.tap(find.byKey(const Key('hud_primary_action')));
          await pumpWorld(tester);
          expect(find.text(destination), findsOneWidget);
        }

        await travel('to_shadow_forest', forest);
        expect(sim.overworldRegionId, 'shadow_forest');
        await tester.tap(find.byKey(const Key('hud_minimap')));
        await pumpWorld(tester);
        expect(find.text(forest), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close));
        await pumpWorld(tester);
        await travel('shadow_forest_gate', city);
        expect(sim.overworldRegionId, 'city_main');
        expect(tester.takeException(), isNull);
      });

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
          // The source touch is still down. Its movement and later release
          // must leave a new joystick gesture in the destination alone.
          await touch.moveBy(const Offset(0, -12));
          expect(sim.moveInputY, 0);
          final newTouch = await tester.startGesture(tester.getCenter(joystick));
          await newTouch.moveBy(const Offset(40, 0));
          await touch.up();
          expect(sim.moveInputX, isPositive);
          await newTouch.up();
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

  testWidgets('quick return from a custom map keeps session discoveries', (
    tester,
  ) async {
    final sim = await openGame(tester, const Size(844, 390), AppLanguage.ar);
    sim.applyMapPatch(namedWorld);

    Future<void> travel(String id) async {
      final door = sim.overworldMap.travelDoors.singleWhere((d) => d.id == id);
      sim.playerX = door.position.x;
      sim.playerY = door.position.y;
      await pumpWorld(tester);
      await tester.tap(find.byKey(const Key('hud_primary_action')));
      await pumpWorld(tester);
      expect(sim.overworldRegionId, door.targetMapId);
    }

    await travel('north_gate');
    final stone = sim.overworldMap.landmarks.singleWhere(
      (marker) => marker.id == 'standing_stone',
    );
    sim.playerX = stone.position.x;
    sim.playerY = stone.position.y;
    await pumpWorld(tester);
    expect(sim.visibleMapLandmarks, contains(stone));
    await travel('south_gate');
    await travel('to_shadow_forest');
    expect(sim.visibleMapLandmarks, isEmpty);
    await tester.tap(find.byKey(const Key('hud_menu')));
    await pumpWorld(tester);
    await tester.tap(find.byKey(const Key('hud_menu_item_return_city')));
    await pumpWorld(tester);
    expect(sim.overworldRegionId, 'city_main');
    expect((sim.playerX, sim.playerY), (0, 3.5));
    await travel('north_gate');
    expect(sim.visibleMapLandmarks, contains(stone));
    sim.applyMapPatch(namedWorld);
    expect(sim.visibleMapLandmarks, isEmpty);
    sim.playerX = stone.position.x;
    sim.playerY = stone.position.y;
    await pumpWorld(tester);
    expect(sim.visibleMapLandmarks, contains(stone));
    sim.resetProgress();
    await travel('north_gate');
    expect(sim.visibleMapLandmarks, isEmpty);
    expect(tester.takeException(), isNull);
  });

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

  testWidgets('backgrounding clears a held touch and its pending dash', (
    tester,
  ) async {
    final sim = await openGame(tester, const Size(844, 390), AppLanguage.en);
    final held = await tester.startGesture(tester.getCenter(joystick));
    await held.moveBy(const Offset(38, 0));
    expect(sim.moveInputX, isPositive);
    sim.dashTimer = 0.2;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    addTearDown(() => tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    ));
    expect(sim.moveInputX, 0);
    expect(sim.dashTimer, 0);
    await tester.pump();
    expect(joystick, findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await held.moveBy(const Offset(12, 0));
    expect(sim.moveInputX, 0);
    final next = await tester.startGesture(tester.getCenter(joystick));
    await next.moveBy(const Offset(-36, 0));
    await held.up();
    expect(sim.moveInputX, isNegative);
    await next.up();
    expect(sim.moveInputX, 0);
  });

  testWidgets(
    'Gate entry keeps dungeon touch controls and pause clears input',
    (tester) async {
      final sim = await openGame(tester, const Size(844, 390), AppLanguage.en);
      await tester.tap(find.byKey(const Key('hud_menu')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('hud_menu_item_gates')));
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
      // Pause via Settings (closes Settings and shows Pause overlay)
      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings_pause_btn')));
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

  testWidgets(
    'Combat HUD buttons execute skills and potions in wilderness_north only',
    (tester) async {
      final sim = await openGame(tester, const Size(844, 390), AppLanguage.en);

      // Main City blocks combat actions.
      expect(sim.overworldRegionId, 'city_main');
      expect(sim.canUseCombatActions, isFalse);
      final mpCity = sim.playerMp;
      sim.applyCommand(
        const GameCommand(type: CommandType.skill, skill: SkillId.slash),
      );
      expect(sim.playerMp, mpCity);
      expect(sim.skillCooldowns[SkillId.slash] ?? 0, 0);

      // Travel to Northern Wilderness.
      sim.playerY = -28;
      await pumpWorld(tester);
      await tester.tap(find.byKey(const Key('hud_primary_action')));
      await pumpWorld(tester);
      expect(sim.overworldRegionId, 'wilderness_north');
      expect(sim.canUseCombatActions, isTrue);

      // Move slightly south away from the door so primary button is Slash.
      sim.playerY = 46;
      await pumpWorld(tester);

      // Slash executes (0 MP cost) and starts cooldown + slash arc.
      await tester.tap(find.byKey(const Key('hud_primary_action')));
      await tester.pump();
      expect(sim.skillCooldowns[SkillId.slash] ?? 0, greaterThan(0));
      expect(sim.slashArcs, isNotEmpty);

      // Dash executes, spends MP, and moves the player.
      final mpBefore = sim.playerMp;
      final yBeforeDash = sim.playerY;
      sim.facingX = 0;
      sim.facingY = -1;
      await tester.tap(find.byKey(const Key('hud_radial_dash')));
      await pumpWorld(tester);
      expect(sim.skillCooldowns[SkillId.dash] ?? 0, greaterThan(0));
      expect(sim.playerMp, lessThan(mpBefore));
      expect(sim.playerY, lessThan(yBeforeDash));

      // HP potion button consumes a potion.
      final hpPotsBefore = sim.economy.hpPotions;
      await tester.tap(find.byKey(const Key('hud_radial_hp_potion')));
      await pumpWorld(tester);
      expect(sim.economy.hpPotions, hpPotsBefore - 1);

      expect(tester.takeException(), isNull);
    },
  );
}
