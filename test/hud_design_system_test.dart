import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/i18n/locale_document.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/models/quest.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/iso_projection.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/ui/character_panel.dart';
import 'package:shadow_gates/ui/forge_panel.dart';
import 'package:shadow_gates/ui/game_screen.dart';
import 'package:shadow_gates/ui/gate_select_screen.dart';
import 'package:shadow_gates/ui/hud/hud_assets.dart';
import 'package:shadow_gates/ui/hud/hud_layout.dart';
import 'package:shadow_gates/ui/hud/hud_layout_spec.dart';
import 'package:shadow_gates/ui/hud/hud_minimap.dart';
import 'package:shadow_gates/ui/hud/hud_nameplate.dart';
import 'package:shadow_gates/ui/hud/hud_widgets.dart';
import 'package:shadow_gates/ui/quest_panel.dart';
import 'package:shadow_gates/ui/settings_panel.dart';
import 'package:shadow_gates/ui/sg_joystick.dart';
import 'package:shadow_gates/ui/shop_panel.dart';

const List<Size> kRequiredViewports = [
  Size(640, 360),
  Size(720, 360),
  Size(800, 360),
  Size(844, 390),
  Size(915, 412),
  Size(960, 432),
  Size(1280, 720),
];

const List<EdgeInsets> kSafePaddings = [
  EdgeInsets.zero,
  EdgeInsets.fromLTRB(24, 20, 18, 12),
  EdgeInsets.fromLTRB(48, 0, 12, 0),
];

void expectRectInside(Rect rect, Size size, String label) {
  expect(rect.left, greaterThanOrEqualTo(-1e-6), reason: '$label left');
  expect(rect.top, greaterThanOrEqualTo(-1e-6), reason: '$label top');
  expect(rect.right, lessThanOrEqualTo(size.width + 1e-6), reason: '$label right');
  expect(
    rect.bottom,
    lessThanOrEqualTo(size.height + 1e-6),
    reason: '$label bottom',
  );
}

Future<GameController> pumpGame(
  WidgetTester tester, {
  required Size size,
  required AppLanguage language,
  EdgeInsets padding = const EdgeInsets.fromLTRB(24, 20, 18, 12),
}) async {
  final originalLanguage = AppLocale.current.value;
  AppLocale.setLanguage(language);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(
    left: padding.left,
    top: padding.top,
    right: padding.right,
    bottom: padding.bottom,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetPadding();
    AppLocale.setLanguage(originalLanguage);
  });
  await tester.pumpWidget(
    ValueListenableBuilder<AppLanguage>(
      valueListenable: AppLocale.current,
      builder: (_, active, _) => MaterialApp(
        builder: (_, child) => Directionality(
          textDirection: active == AppLanguage.ar
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: child!,
        ),
        home: const GameScreen(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 20));
  return tester.widget<HudMinimap>(find.byType(HudMinimap)).controller;
}

Future<void> pumpFrames(WidgetTester tester, [int frames = 5]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> enterDungeon(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('hud_menu')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('hud_menu_item_gates')));
  await tester.pump();
  await tester.tap(find.text(AppLocale.t('enter_free')).first);
  await tester.pump();
  final ok = find.text(AppLocale.t('ok'));
  if (ok.evaluate().isNotEmpty) {
    await tester.tap(ok);
    await tester.pump();
  }
}

Future<void> closeModal(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.close));
  await tester.pump();
  await pumpFrames(tester, 3);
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

  for (final size in const [Size(844, 390), Size(1280, 720)]) {
    for (final language in AppLanguage.values) {
      testWidgets('Scene Tower victory and next floor at $size in ${language.name}', (tester) async {
        const root = 'test/fixtures/solo_campaign/content';
        addTearDown(EngineConfig.clear);
        EngineConfig.apply(EngineConfig.parse(File('$root/gameplay/engine.json').readAsStringSync()));
        final controller = await pumpGame(tester, size: size, language: language);
        controller.applyMapPatch(WorldMapPatch.parsePublished(File('$root/maps/world.json').readAsStringSync()));
        final sim = controller.sim;
        sim.currentTowerFloor = 30;
        controller.send(const GameCommand(type: CommandType.enterTowerFloor));
        await pumpFrames(tester);
        expect(sim.sceneMap.id, 'lens_chamber');
        for (var i = 0; i < 20 && sim.bestTowerFloor == 0; i++) {
          sim.enemies.clear();
          await pumpFrames(tester, 2);
        }
        expect(find.text('${AppLocale.t('tower_title')} • 30'), findsOneWidget);
        await tester.tap(find.text(AppLocale.t('next_floor', {'f': '31'})));
        await pumpFrames(tester);
        expect(sim.displayedTowerFloor, 31);
        expect(sim.usesSceneMap, isFalse);
        expect(tester.takeException(), isNull);
      });

      testWidgets('field trial journal and Sahara fares at $size in ${language.name}', (tester) async {
        const root = 'test/fixtures/solo_campaign/content';
        addTearDown(EngineConfig.clear);
        addTearDown(AppLocale.clearOverrides);
        AppLocale.applyOverrides(LocaleDocument.parse(File('$root/locale/strings.json').readAsStringSync()).strings);
        EngineConfig.apply(EngineConfig.parse(File('$root/gameplay/engine.json').readAsStringSync()));
        final controller = await pumpGame(tester, size: size, language: language);
        controller.applyMapPatch(WorldMapPatch.parsePublished(File('$root/maps/world.json').readAsStringSync()));
        final sim = controller.sim;
        await tester.tap(find.byKey(const Key('hud_menu')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('hud_menu_item_gates')));
        await tester.pump();
        expect(find.text(AppLocale.t('gate_journal')), findsOneWidget);
        final hint = sim.gateLockSummary(GateRank.a);
        expect(hint, contains(AppLocale.isAr ? 'الصحراء' : 'Sahara'));
        expect(hint, contains('0/3'));
        final scroll = find.descendant(of: find.byType(GateSelectPanel), matching: find.byType(Scrollable));
        await tester.scrollUntilVisible(find.text(hint), 120, scrollable: scroll.first);
        expect(find.text(hint), findsOneWidget);
        final red = sim.gateLockSummary(GateRank.red);
        expect(red, contains(AppLocale.isAr ? 'الحرس المنعكس' : 'The Mirrored Watch'));
        await tester.scrollUntilVisible(find.text(red), 120, scrollable: scroll.first);
        expect(tester.takeException(), isNull);
        await closeModal(tester);
        sim.level = GateRank.a.unlockLevel;
        sim.subEvolution = SubEvolution.legionCommander;
        sim.economy.gateClears['b'] = GateRank.a.requiredPrevClears;
        sim.playerX = 5;
        sim.playerY = -4;
        await pumpFrames(tester);
        await tester.tap(find.text(AppLocale.t('ok')));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const Key('hud_primary_action')));
        await tester.pump();
        final ride = find.byKey(const Key('guide_a'));
        await tester.scrollUntilVisible(ride, 120, scrollable: scroll.first);
        await tester.ensureVisible(ride);
        await tester.pump();
        expect(find.text(AppLocale.t('guide_fare', {
          'price': '60', 'currency': AppLocale.t('gold'),
        })), findsOneWidget);
        await tester.tap(ride);
        await pumpFrames(tester);
        expect(sim.overworldRegionId, 'sahara');
        expect(sim.nearbyEntrance?.rank, GateRank.a);
        expect(tester.takeException(), isNull);
      });

      testWidgets('patrol guide fare and physical confirmation at $size in ${language.name}', (tester) async {
        addTearDown(EngineConfig.clear);
        const root = 'test/fixtures/solo_campaign/content';
        EngineConfig.apply(EngineConfig.parse(File('$root/gameplay/engine.json').readAsStringSync()));
        final controller = await pumpGame(tester, size: size, language: language);
        controller.applyMapPatch(WorldMapPatch.parsePublished(File('$root/maps/world.json').readAsStringSync()));
        final sim = controller.sim;
        sim.economy.silver = 20;
        sim.playerX = 5;
        sim.playerY = -4;
        await pumpFrames(tester);
        await tester.tap(find.text(AppLocale.t('ok')));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const Key('hud_primary_action')));
        await tester.pump();
        expect(find.text(AppLocale.t('gate_guide')), findsOneWidget);
        expect(find.text(AppLocale.t('guide_fare', {
          'price': '20', 'currency': AppLocale.t('silver'),
        })), findsOneWidget);
        expect(tester.widget<FilledButton>(find.byKey(const Key('guide_d'))).onPressed, isNull);
        await tester.tap(find.byKey(const Key('guide_e')));
        await pumpFrames(tester);
        expect(sim.economy.silver, 0);
        expect(sim.nearbyEntrance?.rank, GateRank.e);
        expect(sim.phase, GamePhase.hub);
        await tester.tap(find.byKey(const Key('hud_primary_action')));
        await tester.pump();
        expect(find.text(AppLocale.t('enter_free')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('patrol dungeon HUD, map and retry at $size in ${language.name}', (tester) async {
        addTearDown(EngineConfig.clear);
        const root = 'test/fixtures/solo_campaign/content';
        EngineConfig.apply(EngineConfig.parse(File('$root/gameplay/engine.json').readAsStringSync()));
        final controller = await pumpGame(tester, size: size, language: language);
        controller.applyMapPatch(WorldMapPatch.parsePublished(File('$root/maps/world.json').readAsStringSync()));
        final sim = controller.sim;
        await tester.tap(find.byKey(const Key('hud_menu')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('hud_menu_item_gates')));
        await tester.pump();
        expect(find.text(AppLocale.t('gate_journal')), findsOneWidget);
        expect(find.textContaining(AppLocale.t('route_find')), findsOneWidget);
        expect(find.text(AppLocale.t('enter_free')), findsNothing);
        await closeModal(tester);
        sim.playerY = -24;
        controller.send(GameCommand(type: CommandType.travelDoor, doorId: sim.nearbyTravelDoor!.id));
        sim.playerY = 14;
        await pumpFrames(tester);
        await tester.tap(find.byKey(const Key('hud_primary_action')));
        await tester.pump();
        await tester.tap(find.text(AppLocale.t('enter_free')));
        await pumpFrames(tester);
        expect(sim.inMappedGate, isTrue);
        expect(find.text(sim.routeObjective!), findsOneWidget);
        sim.playerHp = 1;
        sim.playerY = 14;
        sim.tick(0.05);
        expect(sim.enemies, hasLength(2));
        await tester.tap(find.byKey(const Key('hud_minimap')));
        await tester.pump();
        expect(find.byType(HudMapPanel), findsOneWidget);
        for (var i = 0; i < 100; i++) {
          sim.tick(0.05);
        }
        expect(sim.phase, GamePhase.inDungeon);
        await closeModal(tester);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
        for (var i = 0; i < 100; i++) {
          sim.tick(0.05);
        }
        expect(sim.phase, GamePhase.inDungeon);
        expect(sim.playerHp, 1);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        for (var i = 0; i < 100 && sim.phase == GamePhase.inDungeon; i++) {
          sim.tick(0.05);
        }
        await pumpFrames(tester);
        expect(sim.phase, GamePhase.defeat);
        expect(find.text(AppLocale.t('next_gate')), findsNothing);
        await tester.tap(find.text(AppLocale.t('retry')));
        await pumpFrames(tester);
        expect(sim.phase, GamePhase.inDungeon);
        expect(sim.playerY, 24);
        expect(sim.playerHp, sim.derived.maxHp);
        expect(tester.takeException(), isNull);
      });

      testWidgets('camp tracker and captain at $size in ${language.name}', (tester) async {
        addTearDown(EngineConfig.clear);
        const root = 'test/fixtures/solo_campaign/content';
        final config = EngineConfig.parse(File('$root/gameplay/engine.json').readAsStringSync());
        EngineConfig.apply(config);
        final controller = await pumpGame(tester, size: size, language: language);
        controller.applyMapPatch(WorldMapPatch.parsePublished(File('$root/maps/world.json').readAsStringSync()));
        final sim = controller.sim;
        sim.playerX = -3;
        sim.playerY = -4;
        sim.tick(0.05);
        sim.dismissStory();
        sim.playerX = 0;
        sim.playerY = -24;
        controller.send(GameCommand(type: CommandType.travelDoor, doorId: sim.nearbyTravelDoor!.id));
        sim.playerX = 4;
        sim.playerY = 17;
        await pumpFrames(tester);
        expect(sim.campAlarm, isNotNull);
        expect(find.text(sim.campStatus!), findsOneWidget);
        final badge = config.quests.singleWhere((q) => q.campId == 'bell_camp');
        expect(find.text(sim.questTitle(badge)), findsOneWidget);
        sim.playerX = 10;
        sim.playerY = 22;
        sim.autoBattleEnabled = true;
        for (var i = 0; i < 1200 && sim.activeBoss == null; i++) {
          sim.tick(0.05);
        }
        sim.autoBattleEnabled = false;
        await pumpFrames(tester);
        expect(find.byKey(const Key('hud_boss_bar')), findsOneWidget);
        expect(find.text(AppLocale.t('camp_captain')), findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('choose class and Forge design at $size in ${language.name}', (tester) async {
        addTearDown(GameCatalog.clear);
        GameCatalog.apply(GameCatalog.parse(
            File('test/fixtures/engine/designs.json').readAsStringSync()));
        final controller = await pumpGame(tester, size: size, language: language);
        final sim = controller.sim;
        sim.level = 12;
        sim.economy.shadowShards = 5;
        await tester.tap(find.byKey(const Key('hud_menu')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('hud_menu_item_character')));
        await tester.pump();
        final label = AppLocale.isAr ? 'الحارس' : 'Warden';
        final chip = find.textContaining(label);
        await tester.ensureVisible(chip.first);
        await tester.pump();
        await tester.tap(chip.first);
        await tester.pump();
        expect(sim.classDesignId, 'warden');
        await closeModal(tester);
        await tester.tap(find.byKey(const Key('hud_menu')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('hud_menu_item_forge')));
        await tester.pump();
        final craft = find.text('${AppLocale.t('craft')} ▾');
        await tester.tap(craft);
        await pumpFrames(tester, 16);
        expect(sim.itemsCrafted, 0);
        await tester.tap(find.textContaining(AppLocale.isAr ? 'الوميض' : 'Gleam'));
        await pumpFrames(tester, 16);
        expect(sim.inventory.first.designId, 'blade');
        expect(sim.itemsCrafted, 1);
        expect(tester.takeException(), isNull);
      });

      testWidgets('timed entrance and themed quick menu at $size in ${language.name}', (tester) async {
        addTearDown(EngineConfig.clear);
        EngineConfig.apply(EngineConfig.parse('''
          {"schemaVersion":1,"revision":1,"hudTheme":"ember","menuOrder":"trade",
           "waves":{"e":{"entrance":{"mapId":"city_main","spawnId":"plaza"}}}}
        '''));
        final controller = await pumpGame(tester, size: size, language: language);
        expect(controller.sim.nearbyEntrance, isNotNull);
        await tester.tap(find.byKey(const Key('hud_primary_action')));
        await tester.pump();
        expect(tester.widget<GateSelectPanel>(find.byType(GateSelectPanel)).entranceOnly, isTrue);
        await tester.tap(find.byIcon(Icons.close).first);
        await tester.pump();
        await tester.tap(find.byKey(const Key('hud_menu')));
        await tester.pump();
        final menu = tester.widget<Container>(find.byKey(const Key('hud_quick_menu')));
        expect((menu.decoration as BoxDecoration).color, const Color(0xF0331B19));
        final forge = tester.getCenter(find.byKey(const Key('hud_menu_item_forge')));
        final gates = tester.getCenter(find.byKey(const Key('hud_menu_item_gates')));
        expect(forge.dy, lessThan(gates.dy));
        expect(tester.takeException(), isNull);
      });
    }
  }

  group('Responsive HUD geometry', () {
    for (final viewport in kRequiredViewports) {
      for (final padding in kSafePaddings) {
        test(
          'layout invariants at ${viewport.width.toInt()}x${viewport.height.toInt()} '
          'safe=$padding',
          () {
            final layout = HudLayout.resolve(
              size: viewport,
              safePadding: padding,
            );
            final metrics = layout.metrics;
            const eps = 1e-6;

            // 1. No overlapping interactive hitboxes anywhere.
            expect(layout.overlappingHitAreas(), isEmpty);

            // 2. Size hierarchy: minimap > joystick > primary > secondary.
            expect(metrics.minimapDiameter, greaterThan(metrics.joystickDiameter));
            expect(metrics.joystickDiameter, greaterThan(metrics.primaryDiameter));
            expect(metrics.primaryDiameter, greaterThan(metrics.secondaryDiameter));

            // 3. Every interactive target meets the 48dp minimum.
            expect(metrics.primaryHitSize, greaterThanOrEqualTo(48));
            expect(metrics.secondaryHitSize, greaterThanOrEqualTo(48));
            expect(metrics.shortcutHitSize, greaterThanOrEqualTo(48));
            expect(metrics.utilityHitSize, greaterThanOrEqualTo(48));
            expect(layout.questPillTouchRect.height, greaterThanOrEqualTo(48));

            // 4. Circular controls stay circular (square visual/hit bounds).
            expect(layout.minimapRect.width, closeTo(layout.minimapRect.height, eps));
            expect(layout.portraitRect.width, closeTo(layout.portraitRect.height, eps));
            expect(layout.joystickRect.width, closeTo(layout.joystickRect.height, eps));
            expect(layout.primaryRect.width, closeTo(layout.primaryRect.height, eps));
            for (final shortcut in layout.shortcutRects) {
              expect(shortcut.width, closeTo(shortcut.height, eps));
              expect(shortcut.width, greaterThanOrEqualTo(48 - eps));
            }
            expect(layout.settingsRect.width, closeTo(layout.settingsRect.height, eps));
            expect(layout.menuRect.width, closeTo(layout.menuRect.height, eps));
            expect(layout.radialSlots, hasLength(7));
            for (final slot in layout.radialSlots) {
              expect(slot.rect.width, closeTo(slot.rect.height, eps));
              expect(slot.visualRect.width, closeTo(slot.visualRect.height, eps));
              expect(slot.hitSize, greaterThanOrEqualTo(48));
              expect(slot.hitSize, greaterThanOrEqualTo(slot.visualSize - eps));
              expect(slot.hitRadius, closeTo(slot.hitSize / 2, eps));
            }

            // 5. Anchors: black-ghost fixed corners, never mirrored.
            final leftEdge = padding.left + metrics.margin;
            final rightEdge = viewport.width - padding.right - metrics.margin;
            final topEdge = padding.top + metrics.margin;
            final bottomEdge = viewport.height - padding.bottom - metrics.margin;
            expect(layout.portraitRect.left, closeTo(leftEdge, eps));
            expect(layout.portraitRect.top, closeTo(topEdge, eps));
            expect(
              layout.statusPanelRect.left,
              closeTo(layout.portraitRect.right + metrics.gap, eps),
            );
            expect(layout.joystickRect.left, closeTo(leftEdge, eps));
            final joystickBottomLift =
                (viewport.height * 0.045).clamp(14.0, 26.0).toDouble();
            expect(
              layout.joystickRect.bottom,
              closeTo(bottomEdge - joystickBottomLift, eps),
            );
            expect(layout.minimapRect.right, closeTo(rightEdge, eps));
            expect(layout.minimapRect.top, closeTo(topEdge, eps));
            expect(layout.primaryRect.right, closeTo(rightEdge, eps));
            expect(layout.primaryRect.bottom, closeTo(bottomEdge, eps));
            expect(layout.joystickRect.center.dx, lessThan(viewport.width / 2));
            expect(layout.primaryRect.center.dx, greaterThan(viewport.width / 2));
            expect(layout.minimapRect.center.dx, greaterThan(viewport.width / 2));
            expect(layout.minimapRect.center.dy, lessThan(viewport.height / 2));
            expect(layout.joystickRect.center.dy, greaterThan(viewport.height / 2));
            expect(layout.primaryRect.center.dy, greaterThan(viewport.height / 2));

            // 6. Three horizontal shortcuts under the status cluster.
            expect(layout.shortcutRects, hasLength(3));
            for (var i = 0; i < 3; i++) {
              expect(layout.shortcutRects[i].top, closeTo(layout.shortcutRects[0].top, eps));
              expect(layout.shortcutRects[i].left, greaterThan(layout.shortcutRects[0].left - eps));
              expect(
                layout.shortcutRects[i].top,
                greaterThanOrEqualTo(math.max(layout.portraitRect.bottom, layout.statusPanelRect.bottom) - eps),
              );
            }

            // 7. Currency strip directly under minimap.
            expect(
              layout.currencyStripRect.top,
              closeTo(layout.minimapRect.bottom + metrics.gap, eps),
            );
            expect(layout.currencyStripRect.width, closeTo(layout.minimapRect.width, eps));

            // 8. Quest pill bottom-center, between joystick and radial cluster.
            expect(
              layout.questPillRect.center.dx,
              closeTo(viewport.width / 2, eps),
            );
            expect(layout.questPillRect.bottom, closeTo(bottomEdge, eps));
            expect(layout.questPillRect.width, greaterThanOrEqualTo(80));
            expect(layout.questPillTouchRect.width, closeTo(layout.questPillRect.width, eps));
            expect(layout.questPillTouchRect.bottom, lessThanOrEqualTo(bottomEdge + eps));

            // 9. Radial ring order/angles and distances from primary center.
            for (var i = 0; i < layout.radialSlots.length; i++) {
              final slot = layout.radialSlots[i];
              final expectedRing =
                  i < 3 ? HudRadialRing.inner : HudRadialRing.outer;
              final expectedAngle = i < 3
                  ? HudLayoutSpec.innerRadialAngles[i]
                  : HudLayoutSpec.outerRadialAngles[i - 3];
              expect(slot.ring, expectedRing);
              expect(slot.angleDegrees, expectedAngle);
              expect(slot.index, i);
              final offset = slot.center - layout.primaryRect.center;
              final expectedRadius = i < 3
                  ? metrics.radialInnerRadius
                  : metrics.radialOuterRadius;
              expect(offset.distance, closeTo(expectedRadius, eps));
              final angle = ((math.atan2(offset.dy, offset.dx) * 180 / math.pi) %
                          360 +
                      360) %
                  360;
              expect(angle, closeTo(expectedAngle % 360, 1e-4));
            }

            // 10. All zones remain inside the viewport and safe area.
            expectRectInside(layout.portraitRect, viewport, 'portrait');
            expectRectInside(layout.statusPanelRect, viewport, 'statusPanel');
            expectRectInside(layout.regionPillRect, viewport, 'regionPill');
            expectRectInside(layout.minimapRect, viewport, 'minimap');
            expectRectInside(layout.settingsRect, viewport, 'settings');
            expectRectInside(layout.menuRect, viewport, 'menu');
            expectRectInside(layout.currencyStripRect, viewport, 'currency');
            expectRectInside(layout.questPillRect, viewport, 'questPill');
            expectRectInside(layout.questPillTouchRect, viewport, 'questPillTouch');
            expectRectInside(layout.joystickRect, viewport, 'joystick');
            expectRectInside(layout.primaryRect, viewport, 'primary');
            expectRectInside(layout.bossBarRect, viewport, 'bossBar');
            expectRectInside(layout.saveStatusRect, viewport, 'saveStatus');
            expectRectInside(layout.statusBannerRect, viewport, 'statusBanner');
            expectRectInside(layout.comboRect, viewport, 'combo');
            expectRectInside(layout.hubStoryRect, viewport, 'hubStory');
            expectRectInside(layout.menuPopupRect, viewport, 'menuPopup');
            for (final slot in layout.radialSlots) {
              expectRectInside(slot.rect, viewport, 'radial_${slot.index}');
            }
            for (final area in layout.hitAreas) {
              if (area.isCircle) {
                expect(area.center!.dx - area.radius!, greaterThanOrEqualTo(padding.left - eps));
                expect(area.center!.dx + area.radius!, lessThanOrEqualTo(viewport.width - padding.right + eps));
                expect(area.center!.dy - area.radius!, greaterThanOrEqualTo(padding.top - eps));
                expect(area.center!.dy + area.radius!, lessThanOrEqualTo(viewport.height - padding.bottom + eps));
              } else {
                expect(area.rect!.left, greaterThanOrEqualTo(padding.left - eps));
                expect(area.rect!.right, lessThanOrEqualTo(viewport.width - padding.right + eps));
                expect(area.rect!.top, greaterThanOrEqualTo(padding.top - eps));
                expect(area.rect!.bottom, lessThanOrEqualTo(viewport.height - padding.bottom + eps));
              }
            }
          },
        );
      }
    }

    test('circle sizes scale primarily with viewport height', () {
      final narrow = HudLayout.resolve(
        size: const Size(640, 360),
        safePadding: EdgeInsets.zero,
      ).metrics;
      final wide = HudLayout.resolve(
        size: const Size(960, 360),
        safePadding: EdgeInsets.zero,
      ).metrics;
      expect(narrow.minimapDiameter, closeTo(wide.minimapDiameter, 1e-6));
      expect(narrow.joystickDiameter, closeTo(wide.joystickDiameter, 1e-6));
      expect(narrow.primaryDiameter, closeTo(wide.primaryDiameter, 1e-6));
      expect(narrow.secondaryDiameter, closeTo(wide.secondaryDiameter, 1e-6));

      final handheld = HudLayout.resolve(
        size: const Size(844, 390),
        safePadding: EdgeInsets.zero,
      ).metrics;
      final tablet = HudLayout.resolve(
        size: const Size(1280, 720),
        safePadding: EdgeInsets.zero,
      ).metrics;
      expect(tablet.minimapDiameter, greaterThan(handheld.minimapDiameter));
      expect(tablet.joystickDiameter, greaterThan(handheld.joystickDiameter));
      expect(tablet.primaryDiameter, greaterThan(handheld.primaryDiameter));
      expect(tablet.secondaryDiameter, greaterThan(handheld.secondaryDiameter));
      expect(tablet.unit, greaterThan(handheld.unit));
    });

    test('safe-area insets shift anchors without changing circle sizes', () {
      final zero = HudLayout.resolve(
        size: const Size(844, 390),
        safePadding: EdgeInsets.zero,
      );
      final inset = HudLayout.resolve(
        size: const Size(844, 390),
        safePadding: const EdgeInsets.fromLTRB(24, 20, 18, 12),
      );
      expect(inset.portraitRect.left - zero.portraitRect.left, closeTo(24, 1e-6));
      expect(inset.portraitRect.top - zero.portraitRect.top, closeTo(20, 1e-6));
      expect(inset.minimapRect.right - zero.minimapRect.right, closeTo(-18, 1e-6));
      expect(inset.minimapRect.top - zero.minimapRect.top, closeTo(20, 1e-6));
      expect(inset.joystickRect.left - zero.joystickRect.left, closeTo(24, 1e-6));
      expect(inset.joystickRect.bottom - zero.joystickRect.bottom, closeTo(-12, 1e-6));
      expect(inset.primaryRect.right - zero.primaryRect.right, closeTo(-18, 1e-6));
      expect(inset.primaryRect.bottom - zero.primaryRect.bottom, closeTo(-12, 1e-6));
      expect(inset.metrics.minimapDiameter, closeTo(zero.metrics.minimapDiameter, 1e-6));
      expect(inset.metrics.joystickDiameter, closeTo(zero.metrics.joystickDiameter, 1e-6));
    });
  });

  group('Circular hit testing and HUD control states', () {
    testWidgets('circular hitbox rejects square corners and accepts center',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 100,
                  top: 100,
                  child: HudCircleButton(
                    key: const Key('circle'),
                    actionId: 'test',
                    label: 'TEST',
                    hitSize: 48,
                    visualSize: 40,
                    onTap: () => taps++,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byKey(const Key('circle')));
      // Top-left corner of the 48x48 square is outside the circular hitbox.
      await tester.tapAt(origin + const Offset(1, 1));
      await tester.pump();
      expect(taps, 0);
      // Center hits cleanly.
      await tester.tapAt(origin + const Offset(24, 24));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('pressed, disabled, selected, cooldown and notification states',
        (tester) async {
      var taps = 0;
      Widget host(HudCircleButton button) => MaterialApp(
            home: Scaffold(body: Center(child: button)),
          );

      HudCircleButton make({
        bool enabled = true,
        bool selected = false,
        double cooldown = 0,
        bool notification = false,
      }) =>
          HudCircleButton(
            key: const Key('btn'),
            actionId: 'act',
            label: 'ACT',
            hitSize: 48,
            visualSize: 48,
            enabled: enabled,
            selected: selected,
            cooldown: cooldown,
            cooldownMax: 4,
            notification: notification,
            iconAssetId: HudLayoutSpec.assetIconGate,
            onTap: () => taps++,
          );

      // Pressed scale animation.
      await tester.pumpWidget(host(make()));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('btn'))),
      );
      await tester.pump(const Duration(milliseconds: 120));
      final pressedScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const Key('btn')),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(pressedScale.scale, closeTo(0.92, 1e-6));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 160));
      final releasedScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const Key('btn')),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(releasedScale.scale, 1.0);
      expect(taps, 1);

      // Disabled: not interactive and tapping does nothing.
      await tester.pumpWidget(host(make(enabled: false)));
      final disabled = tester.widget<HudCircleButton>(
        find.byKey(const Key('btn')),
      );
      expect(disabled.interactive, isFalse);
      expect(disabled.disabled, isTrue);
      await tester.tap(find.byKey(const Key('btn')));
      await tester.pump();
      expect(taps, 1);

      // Selected + notification + cooldown render all state affordances.
      await tester.pumpWidget(
        host(make(selected: true, notification: true, cooldown: 2.5)),
      );
      final cooling = tester.widget<HudCircleButton>(
        find.byKey(const Key('btn')),
      );
      expect(cooling.selected, isTrue);
      expect(cooling.onCooldown, isTrue);
      expect(cooling.interactive, isFalse);
      expect(find.byKey(const Key('hud_notify_act')), findsOneWidget);
      expect(find.text('2.5'), findsOneWidget);
      final semantics = tester
          .widgetList<Semantics>(
            find.descendant(
              of: find.byKey(const Key('btn')),
              matching: find.byType(Semantics),
            ),
          )
          .where((s) => s.properties.selected ?? false);
      expect(semantics, isNotEmpty);
      await tester.tap(find.byKey(const Key('btn')));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('asset registry resolves descriptors and allows art overrides',
        (tester) async {
      expect(
        SgHudAssets.descriptor(HudLayoutSpec.assetIconGate)!.kind,
        HudAssetKind.icon,
      );
      for (final className in HudLayoutSpec.portraitClasses) {
        final descriptor =
            SgHudAssets.descriptor(HudLayoutSpec.portraitAssetFor(className));
        expect(descriptor, isNotNull);
        expect(descriptor!.kind, HudAssetKind.portrait);
      }
      expect(SgHudAssets.descriptor('sg.hud.unknown'), isNull);

      const overrideKey = Key('art_override');
      SgHudAssets.registerOverride(
        HudLayoutSpec.assetIconGate,
        (context, visual) => SizedBox(
          key: overrideKey,
          width: visual.size,
          height: visual.size,
          child: const ColoredBox(color: Colors.purple),
        ),
      );
      addTearDown(() => SgHudAssets.removeOverride(HudLayoutSpec.assetIconGate));
      expect(SgHudAssets.hasOverride(HudLayoutSpec.assetIconGate), isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: SgHudAssets.resolve(
                context,
                HudLayoutSpec.assetIconGate,
                size: 32,
                accent: Colors.cyan,
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(overrideKey), findsOneWidget);

      SgHudAssets.removeOverride(HudLayoutSpec.assetIconGate);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: SgHudAssets.resolve(
                context,
                HudLayoutSpec.assetIconGate,
                size: 32,
                accent: Colors.cyan,
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(overrideKey), findsNothing);
      expect(find.byIcon(Icons.blur_circular), findsOneWidget);
    });
  });

  group('HUD across required viewports and locales', () {
    for (final viewport in kRequiredViewports) {
      for (final language in AppLanguage.values) {
        testWidgets(
          'GameScreen HUD renders at ${viewport.width.toInt()}x${viewport.height.toInt()} '
          'in ${language.name}',
          (tester) async {
            final controller = await pumpGame(
              tester,
              size: viewport,
              language: language,
            );
            final sim = controller.sim;
            expect(tester.takeException(), isNull);

            // Language/Debug/Pause shortcuts moved into Settings; top-left stays clean.
            for (final key in const [
              'hud_portrait',
              'hud_status_panel',
              'hud_minimap',
              'hud_currency_strip',
              'hud_settings',
              'hud_menu',
              'hud_quest_pill',
              'hud_region_pill',
            ]) {
              expect(find.byKey(Key(key)), findsOneWidget, reason: key);
            }
            // Nameplate is intentionally hidden in peaceful Main City.
            expect(find.byKey(const Key('hud_player_nameplate')), findsNothing);
            expect(find.byKey(const Key('hud_shortcut_language')), findsNothing);
            expect(find.byKey(const Key('hud_shortcut_debug')), findsNothing);
            expect(find.byKey(const Key('hud_shortcut_pause')), findsNothing);
            expect(find.byType(SgJoystick), findsOneWidget);
            expect(find.byKey(const Key('hud_primary_action')), findsNothing);
            for (final id in const [
              'hub_sword',
              'hub_skills',
              'hub_quests',
              'hub_forge',
              'hub_hero',
              'hub_shadows',
              'hub_shop',
            ]) {
              expect(find.byKey(Key('hud_radial_$id')), findsNothing, reason: id);
            }

            // Region label uses locale text direction.
            final regionText = tester.widget<Text>(
              find.byKey(const Key('hud_region_label')),
            );
            expect(regionText.data, AppLocale.t('region_city_main'));
            expect(
              Directionality.of(tester.element(find.byKey(const Key('hud_region_label')))),
              language == AppLanguage.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            );

            // Quest pill binds to the first unclaimed objective and shows
            // localized title/progress.
            final firstQuest = QuestDef.catalog.first;
            expect(
              tester.widget<Text>(find.byKey(const Key('hud_quest_title'))).data,
              AppLocale.t('${firstQuest.id}_title'),
            );
            expect(
              tester
                  .widget<Text>(find.byKey(const Key('hud_quest_progress')))
                  .data,
              AppLocale.t('hud_quest_progress', {
                'c': '${sim.questProgress(firstQuest).clamp(0, firstQuest.target)}',
                't': '${firstQuest.target}',
              }),
            );

            // Fixed corner anchors survive RTL/LTR (no gameplay mirroring).
            final joystickCenter = tester.getCenter(find.byType(SgJoystick));
            final minimapCenter =
                tester.getCenter(find.byKey(const Key('hud_minimap')));
            final portraitCenter =
                tester.getCenter(find.byKey(const Key('hud_portrait')));
            expect(joystickCenter.dx, lessThan(viewport.width / 2));
            expect(joystickCenter.dy, greaterThan(viewport.height / 2));
            expect(minimapCenter.dx, greaterThan(viewport.width / 2));
            expect(minimapCenter.dy, lessThan(viewport.height / 2));
            expect(portraitCenter.dx, lessThan(viewport.width / 2));
            expect(portraitCenter.dy, lessThan(viewport.height / 2));

            // Currency strip under minimap and bound to live economy.
            final currencyRect =
                tester.getRect(find.byKey(const Key('hud_currency_strip')));
            expect(currencyRect.top, greaterThanOrEqualTo(minimapCenter.dy + 10));
            expect(
              tester.widget<Text>(find.byKey(const Key('hud_currency_gold'))).data,
              '${sim.economy.gold}',
            );
            expect(
              tester.widget<Text>(find.byKey(const Key('hud_currency_keys'))).data,
              '${sim.economy.gateKeys}',
            );

            // No text overflows / render exceptions.
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('language shortcut switches AR/EN copy without moving controls',
        (tester) async {
      const size = Size(844, 390);
      final controller = await pumpGame(
        tester,
        size: size,
        language: AppLanguage.ar,
      );
      // Reset to Arabic explicitly because pumpGame preserves initial map.
      AppLocale.setLanguage(AppLanguage.ar);
      await tester.pump();
      expect(AppLocale.isAr, isTrue);
      expect(find.byTooltip(AppLocale.t('tt_settings')), findsOneWidget);
      final beforeJoystick = tester.getRect(find.byType(SgJoystick));
      final beforeMenu = tester.getRect(find.byKey(const Key('hud_menu')));
      final beforeMinimap = tester.getRect(find.byKey(const Key('hud_minimap')));
      final beforeSettings = tester.getRect(find.byKey(const Key('hud_settings')));

      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump();
      await tester.tap(find.text('العربية / EN'));
      await tester.pump();
      await closeModal(tester);
      await pumpFrames(tester, 2);
      expect(AppLocale.isAr, isFalse);
      expect(controller.sim.phase, GamePhase.hub);

      expect(tester.getRect(find.byType(SgJoystick)), beforeJoystick);
      expect(tester.getRect(find.byKey(const Key('hud_menu'))), beforeMenu);
      expect(find.byKey(const Key('hud_minimap')).evaluate(), isNotEmpty);
      expect(tester.getRect(find.byKey(const Key('hud_minimap'))), beforeMinimap);
      expect(tester.getRect(find.byKey(const Key('hud_settings'))), beforeSettings);
      expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
      expect(find.byTooltip(AppLocale.t('tt_settings')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final viewport in const [Size(640, 360), Size(1280, 720)]) {
      for (final language in AppLanguage.values) {
        testWidgets(
          'dungeon HUD, quick menu and pause overlays fit at '
          '${viewport.width.toInt()}x${viewport.height.toInt()} in ${language.name}',
          (tester) async {
            await pumpGame(tester, size: viewport, language: language);
            await enterDungeon(tester);
            await pumpFrames(tester, 4);
            expect(find.byKey(const Key('hud_primary_action')), findsOneWidget);
            expect(find.text(AppLocale.t('slash')), findsOneWidget);
            expect(find.byKey(const Key('hud_radial_arise')), findsOneWidget);
            expect(find.byKey(const Key('hud_radial_auto')), findsOneWidget);
            expect(tester.takeException(), isNull);

            await tester.tap(find.byKey(const Key('hud_menu')));
            await tester.pump();
            expect(find.byKey(const Key('hud_quick_menu')), findsOneWidget);
            expect(tester.takeException(), isNull);

            await tester.tap(find.byKey(const Key('hud_menu_barrier')));
            await tester.pump();
            expect(find.byKey(const Key('hud_quick_menu')), findsNothing);

            await tester.tap(find.byKey(const Key('hud_settings')));
            await tester.pump();
            await tester.tap(find.byKey(const Key('settings_pause_btn')));
            await tester.pump();
            expect(find.text(AppLocale.t('paused')), findsOneWidget);
            expect(find.text(AppLocale.t('resume')), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });

  group('Real game-state bindings', () {
    testWidgets('status bars, level, rank, CP and currency track simulation',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;

      HudStatBar bar(String key) =>
          tester.widget<HudStatBar>(find.byKey(Key(key)));
      expect(
        bar('hud_hp_bar').ratio,
        closeTo(sim.playerHp / sim.derived.maxHp, 0.02),
      );
      expect(
        bar('hud_mp_bar').ratio,
        closeTo(sim.playerMp / sim.derived.maxMp, 0.02),
      );
      expect(bar('hud_xp_bar').ratio, closeTo(sim.xpRatio, 1e-3));

      // Mutate live state and wait for the throttled HUD refresh.
      sim.playerHp = sim.derived.maxHp * 0.4;
      sim.playerMp = sim.derived.maxMp * 0.25;
      sim.level = 7;
      sim.xp = (sim.xpToNextLevel * 0.5).floor();
      sim.economy.silver = 4321;
      sim.economy.gold = 99;
      sim.economy.manaCrystals = 77;
      sim.economy.gateKeys = 3;
      await pumpFrames(tester, 6);

      expect(
        bar('hud_hp_bar').ratio,
        closeTo(sim.playerHp / sim.derived.maxHp, 0.02),
      );
      expect(
        bar('hud_mp_bar').ratio,
        closeTo(sim.playerMp / sim.derived.maxMp, 0.02),
      );
      expect(bar('hud_xp_bar').ratio, closeTo(sim.xpRatio, 1e-3));
      expect(bar('hud_hp_bar').ratio, lessThan(0.75));
      expect(bar('hud_mp_bar').ratio, lessThan(0.6));
      expect(find.textContaining('${AppLocale.t('lv')}7'), findsOneWidget);
      expect(find.textContaining('${AppLocale.t('cp')} '), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_currency_silver'))).data,
        '4321',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_currency_gold'))).data,
        '99',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_currency_crystals'))).data,
        '77',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_currency_keys'))).data,
        '3',
      );

      // Minimap painter stays bound to the live simulation.
      final minimapPaint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byKey(const Key('hud_minimap')),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(minimapPaint.painter, isA<HudMinimapPainter>());
      expect((minimapPaint.painter! as HudMinimapPainter).sim, same(sim));
    });

    testWidgets('quest pill switches between active, claimable and daily states',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      final first = QuestDef.catalog.first;
      expect(find.byKey(const Key('hud_quest_claim_dot')), findsNothing);

      sim.nodesGathered = first.target;
      await pumpFrames(tester, 6);
      expect(find.byKey(const Key('hud_quest_claim_dot')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_quest_progress'))).data,
        AppLocale.t('hud_quest_progress', {
          'c': '${first.target}',
          't': '${first.target}',
        }),
      );

      // Claim all quests so the pill falls through to the daily trial state.
      sim.claimedQuestIds.addAll(QuestDef.catalog.map((q) => q.id));
      sim.dailyDateKey = '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}';
      sim.dailyTrialClaimed = false;
      sim.dailyKills = 10;
      sim.dailyGathers = 3;
      sim.dailyGates = 1;
      await pumpFrames(tester, 6);
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_quest_title'))).data,
        AppLocale.t('hud_quest_daily'),
      );
      expect(find.byKey(const Key('hud_quest_claim_dot')), findsOneWidget);

      // Claim the daily trial so the pill shows all-done.
      sim.dailyTrialClaimed = true;
      await pumpFrames(tester, 6);
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_quest_title'))).data,
        AppLocale.t('hud_quest_done'),
      );
      expect(find.byKey(const Key('hud_quest_claim_dot')), findsNothing);

      // Tapping the pill opens the quest book.
      await tester.tap(find.byKey(const Key('hud_quest_pill')));
      await tester.pump();
      expect(find.byType(QuestPanel), findsOneWidget);
      expect(find.byType(SgJoystick), findsNothing);
      await closeModal(tester);
      expect(find.byType(SgJoystick), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Hub HUD actions and quick menu', () {
    testWidgets('radial secondaries and primary open their real panels',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;

      Future<void> openAndClose(
        String key,
        Type expectedPanel, {
        void Function()? verify,
      }) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pump();
        expect(find.byType(expectedPanel), findsOneWidget, reason: key);
        expect(find.byType(SgJoystick), findsNothing, reason: key);
        verify?.call();
        await closeModal(tester);
        expect(find.byType(expectedPanel), findsNothing, reason: key);
        expect(find.byType(SgJoystick), findsOneWidget, reason: key);
      }

      Future<void> openViaMenuAndClose(
        String itemKey,
        Type expectedPanel,
      ) async {
        await tester.tap(find.byKey(const Key('hud_menu')));
        await tester.pump();
        await tester.tap(find.byKey(Key(itemKey)));
        await tester.pump();
        expect(find.byType(expectedPanel), findsOneWidget, reason: itemKey);
        expect(find.byType(SgJoystick), findsNothing, reason: itemKey);
        await closeModal(tester);
        expect(find.byType(expectedPanel), findsNothing, reason: itemKey);
        expect(find.byType(SgJoystick), findsOneWidget, reason: itemKey);
      }

      // Main City hides radial circle buttons completely.
      expect(find.byKey(const Key('hud_primary_action')), findsNothing);
      await openViaMenuAndClose('hud_menu_item_gates', GateSelectPanel);
      await openViaMenuAndClose('hud_menu_item_character', CharacterPanel);
      await openViaMenuAndClose('hud_menu_item_forge', ForgePanel);
      await openViaMenuAndClose('hud_menu_item_quests', QuestPanel);
      await openViaMenuAndClose('hud_menu_item_shop', ShopPanel);
      await openAndClose('hud_settings', SettingsPanel);

      // Hub pause button inside Settings is disabled in hub.
      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump();
      final pauseButton = tester.widget<OutlinedButton>(
        find.byKey(const Key('settings_pause_btn')),
      );
      expect(pauseButton.onPressed, isNull);
      await closeModal(tester);
      expect(sim.phase, GamePhase.hub);
    });

    testWidgets('three-dot menu opens compact quick menu and routes to panels',
        (tester) async {
      await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      await tester.tap(find.byKey(const Key('hud_menu')));
      await tester.pump();
      expect(find.byKey(const Key('hud_quick_menu')), findsOneWidget);
      expect(find.byType(SgJoystick), findsNothing);
      expect(find.byKey(const Key('hud_menu_item_gates')), findsOneWidget);
      expect(find.byKey(const Key('hud_menu_item_character')), findsOneWidget);
      expect(find.byKey(const Key('hud_menu_item_forge')), findsOneWidget);
      expect(find.byKey(const Key('hud_menu_item_quests')), findsOneWidget);
      expect(find.byKey(const Key('hud_menu_item_shop')), findsOneWidget);

      // Barrier closes the menu.
      await tester.tapAt(const Offset(10, 200));
      await tester.pump();
      expect(find.byKey(const Key('hud_quick_menu')), findsNothing);
      expect(find.byType(SgJoystick), findsOneWidget);

      // Selecting an entry closes the menu and opens the target panel.
      await tester.tap(find.byKey(const Key('hud_menu')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('hud_menu_item_shop')));
      await tester.pump();
      expect(find.byKey(const Key('hud_quick_menu')), findsNothing);
      expect(find.byType(ShopPanel), findsOneWidget);
      await closeModal(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('debug button in Settings toggles overlay while pause remains disabled in hub',
        (tester) async {
      await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings_debug_btn')));
      await tester.pump();
      expect(find.byIcon(Icons.bug_report), findsOneWidget);
      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings_debug_btn')));
      await tester.pump();
      expect(find.byIcon(Icons.bug_report), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dungeon HUD content, cooldowns and contextual actions', () {
    test('safe HUD moves follow the screen and collisions revert the whole layout', () {
      final valid = EngineConfig.parse('''{"schemaVersion":1,"revision":1,
        "hudAnchors":{"joystick":[0.06,0.95],"storm":[0.62,0.59]}}''');
      final colliding = EngineConfig.parse('''{"schemaVersion":1,"revision":1,
        "hudAnchors":{"joystick":[0.06,0.95],"storm":[1,1]}}''');
      for (final size in [const Size(844, 390), const Size(1280, 720)]) {
        for (final padding in kSafePaddings) {
          HudLayout resolve(EngineConfig? config) =>
              HudLayout.resolve(size: size, safePadding: padding, config: config);
          final original = resolve(null);
          final moved = resolve(valid);
          expect(moved.joystickRect.left, greaterThan(original.joystickRect.left));
          expect(moved.radialSlots[1].center, isNot(original.radialSlots[1].center));
          expect(moved.overlappingHitAreas(), isEmpty);
          expect(resolve(colliding).joystickRect, original.joystickRect);
        }
      }
    });
    for (final (size, language) in [
      (const Size(844, 390), AppLanguage.ar),
      (const Size(1280, 720), AppLanguage.en),
    ]) {
      testWidgets('reversed HUD preserves touch targets and bound action at $size', (tester) async {
        final controller = await pumpGame(tester, size: size, language: language);
        await enterDungeon(tester);
        final storm = find.byKey(const Key('hud_radial_storm'));
        final dash = find.byKey(const Key('hud_radial_dash'));
        final home = tester.getRect(storm);
        final last = tester.getRect(find.byKey(const Key('hud_radial_mp_potion')));
        EngineConfig.apply(EngineConfig.parse('''
          {"schemaVersion":1,"revision":8,"hudPreset":"reversed","largeActionLabels":true,
          "hudAnchors":{"joystick":[0.06,0.95]},
          "skills":{"ice":{"labelEn":"Ice knives","labelAr":"خناجر الجليد","cooldown":2}},
          "skillBindings":{"storm":"ice"}}
        '''));
        addTearDown(EngineConfig.clear);
        await pumpFrames(tester);
        expect(tester.getRect(dash), last);
        expect(tester.getRect(storm), isNot(home));
        final action = tester.widget<HudCircleButton>(storm);
        expect(action.fontScale, greaterThan(1.2));
        expect(action.label, language == AppLanguage.ar ? 'خناجر الجليد' : 'Ice knives');
        await tester.tap(storm);
        await tester.pump();
        expect(controller.sim.skillCooldowns[SkillId.storm], closeTo(2, 0.05));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('entering a gate swaps to dungeon radial content and labels',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      await enterDungeon(tester);
      expect(sim.phase, GamePhase.inDungeon);
      await pumpFrames(tester, 3);

      // Region pill becomes encounter summary; hub label disappears.
      expect(find.byKey(const Key('hud_region_pill')), findsOneWidget);
      expect(find.text(AppLocale.t('region_city_main')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('hud_region_label'))).data,
        contains(AppLocale.t('wave_short')),
      );

      // Contextual primary label + dungeon secondaries.
      final primary = tester.widget<HudCircleButton>(
        find.byKey(const Key('hud_primary_action')),
      );
      expect(primary.label, AppLocale.t('slash'));
      expect(primary.enabled, isTrue);
      expect(primary.interactive, isTrue);
      for (final id in const [
        'dash',
        'storm',
        'domain',
        'arise',
        'auto',
        'hp_potion',
        'mp_potion',
      ]) {
        expect(find.byKey(Key('hud_radial_$id')), findsOneWidget, reason: id);
      }
      for (final id in const ['hub_sword', 'hub_shop', 'hub_forge']) {
        expect(find.byKey(Key('hud_radial_$id')), findsNothing, reason: id);
      }
      expect(find.byTooltip(AppLocale.t('enter_gate')), findsNothing);

      // ARISE is contextually unavailable without corpses.
      final arise = tester.widget<HudCircleButton>(
        find.byKey(const Key('hud_radial_arise')),
      );
      expect(sim.canAriseNearby, isFalse);
      expect(arise.enabled, isFalse);
      expect(arise.interactive, isFalse);

      // Pause button in Settings becomes enabled in active dungeon.
      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump();
      final pause = tester.widget<OutlinedButton>(
        find.byKey(const Key('settings_pause_btn')),
      );
      expect(pause.onPressed, isNotNull);
      await closeModal(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('contextual primary, potions, auto and cooldown states bind live',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      await enterDungeon(tester);
      await pumpFrames(tester, 2);
      final primaryFinder = find.byKey(const Key('hud_primary_action'));

      // Slash casts immediately and puts the primary on cooldown.
      final arcsBefore = sim.slashArcs.length;
      await tester.tap(primaryFinder);
      await tester.pump();
      expect(sim.skillCooldowns[SkillId.slash]!, greaterThan(0));
      expect(sim.slashArcs.length, greaterThan(arcsBefore));
      expect(
        tester.widget<HudCircleButton>(primaryFinder).onCooldown,
        isTrue,
      );
      // While cooling down the button is not interactive: no second cast.
      final arcsAfterCast = sim.slashArcs.length;
      final cooldownAfterCast = sim.skillCooldowns[SkillId.slash]!;
      final notInteractive = tester.widget<HudCircleButton>(primaryFinder);
      expect(notInteractive.interactive, isFalse);
      await tester.tap(primaryFinder);
      await tester.pump(const Duration(milliseconds: 20));
      expect(sim.slashArcs.length, lessThanOrEqualTo(arcsAfterCast));
      expect(
        sim.skillCooldowns[SkillId.slash]!,
        lessThan(cooldownAfterCast),
      );

      await pumpFrames(tester, 4);
      final cooling = tester.widget<HudCircleButton>(primaryFinder);
      expect(cooling.cooldownMax, sim.cooldownDuration(SkillId.slash));
      expect(cooling.cooldown, inExclusiveRange(0, cooling.cooldownMax));

      // A nearly finished cooldown still rejects input. The next tick that
      // reaches zero must expose the action without waiting for the HUD timer.
      sim.skillCooldowns[SkillId.slash] = 0.005;
      await tester.pump(const Duration(milliseconds: 10));
      expect(tester.widget<HudCircleButton>(primaryFinder).interactive, isTrue);
      await tester.tap(primaryFinder);
      expect(sim.skillCooldowns[SkillId.slash], isPositive);

      // Auto battle toggle reflects selected state and saves.
      final autoFinder = find.byKey(const Key('hud_radial_auto'));
      expect(tester.widget<HudCircleButton>(autoFinder).selected, isFalse);
      await tester.tap(autoFinder);
      await tester.pump();
      expect(sim.autoBattleEnabled, isTrue);
      await pumpFrames(tester, 6);
      expect(tester.widget<HudCircleButton>(autoFinder).selected, isTrue);
      await tester.tap(autoFinder);
      await tester.pump();
      expect(sim.autoBattleEnabled, isFalse);

      // HP potion disabled at zero, enabled with stock, and consumes on use.
      final hpFinder = find.byKey(const Key('hud_radial_hp_potion'));
      final initialPotions = sim.economy.hpPotions;
      expect(initialPotions, greaterThan(0));
      expect(tester.widget<HudCircleButton>(hpFinder).enabled, isTrue);
      sim.playerHp = sim.derived.maxHp * 0.4;
      await pumpFrames(tester, 6);
      final hpBefore = sim.playerHp;
      await tester.tap(hpFinder);
      await tester.pump();
      expect(sim.economy.hpPotions, initialPotions - 1);
      expect(sim.playerHp, greaterThan(hpBefore));

      sim.economy.hpPotions = 0;
      sim.economy.mpPotions = 0;
      await pumpFrames(tester, 6);
      expect(tester.widget<HudCircleButton>(hpFinder).enabled, isFalse);
      final mpFinder = find.byKey(const Key('hud_radial_mp_potion'));
      expect(tester.widget<HudCircleButton>(mpFinder).enabled, isFalse);
      final hpAtZero = sim.playerHp;
      await tester.tap(hpFinder);
      await tester.pump();
      expect(sim.playerHp, hpAtZero);

      // Forced cooldown disables the primary interaction until ready.
      sim.skillCooldowns[SkillId.slash] = 3.0;
      await pumpFrames(tester, 2);
      final forcedCooling = tester.widget<HudCircleButton>(primaryFinder);
      expect(forcedCooling.cooldown, greaterThan(1.0));
      expect(forcedCooling.interactive, isFalse);
      final cooldownLabels = tester
          .widgetList<Text>(
            find.descendant(of: primaryFinder, matching: find.byType(Text)),
          )
          .map((t) => t.data ?? '');
      expect(
        cooldownLabels.any((label) => RegExp(r'^\d+\.\d$').hasMatch(label)),
        isTrue,
      );
      sim.skillCooldowns[SkillId.slash] = 0.0;
      await pumpFrames(tester, 6);
      expect(
        tester.widget<HudCircleButton>(primaryFinder).interactive,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Multi-touch, pointer cancellation and camera independence', () {
    testWidgets('held stick survives banners, a skill tap and Auto toggles',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      await enterDungeon(tester);
      await pumpFrames(tester);
      final joystick = find.byType(SgJoystick);
      final stick = await tester.startGesture(tester.getCenter(joystick));
      await stick.moveBy(const Offset(-44, 0));
      final direction = sim.moveInputX;
      expect(direction, isNegative);

      // A transient sibling being added or removed must keep the same stick.
      sim.statusBannerTimer = 0;
      await pumpFrames(tester);
      expect(sim.moveInputX, direction);
      sim.statusBannerTimer = 1;
      sim.statusBanner = 'Ready';
      await pumpFrames(tester);
      expect(sim.moveInputX, direction);

      final auto = find.byKey(const Key('hud_radial_auto'));
      await tester.tap(auto);
      await pumpFrames(tester);
      expect(sim.autoBattleEnabled, isTrue);
      await tester.tap(auto);
      await pumpFrames(tester);
      expect(sim.autoBattleEnabled, isFalse);
      expect(sim.moveInputX, direction);

      final dash = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('hud_radial_dash'))),
      );
      expect(sim.dashTimer, isPositive);
      expect(sim.dashDirX, closeTo(-1, 0.001));
      await dash.cancel();
      await pumpFrames(tester);
      await stick.moveBy(const Offset(90, 0));
      expect(sim.moveInputX, isPositive);
      await stick.up();
      expect(sim.moveInputX, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hub joystick drives movement and resets on pointer cancel',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      final joystick = find.byType(SgJoystick);
      expect(normalizeJoystick(const Offset(100, 0), 48, 8).dx, 1.0);
      expect(normalizeJoystick(const Offset(4, 0), 48, 8).dx, 0.0);

      final gesture = await tester.startGesture(tester.getCenter(joystick));
      await gesture.moveBy(const Offset(42, 0));
      await pumpFrames(tester, 2);
      expect(sim.moveInputX, isPositive);
      expect(sim.moveInputY, closeTo(0, 1e-6));

      // Pointer cancellation must kill movement and reset the knob.
      await gesture.cancel();
      await pumpFrames(tester, 2);
      expect(sim.moveInputX, 0);
      expect(sim.moveInputY, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('simultaneous joystick + action input, extra pointer ignored',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      await enterDungeon(tester);
      await pumpFrames(tester, 2);
      final joystick = find.byType(SgJoystick);

      final movePointer = await tester.startGesture(tester.getCenter(joystick));
      await movePointer.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 20));
      expect(sim.moveInputX, isPositive);

      // A second pointer tapping the primary action does not steal the
      // joystick or cancel movement, and still fires the action.
      final arcsBefore = sim.slashArcs.length;
      final actionPointer = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('hud_primary_action'))),
      );
      await actionPointer.up();
      await tester.pump(const Duration(milliseconds: 20));
      expect(sim.skillCooldowns[SkillId.slash]!, greaterThan(0));
      expect(sim.slashArcs.length, greaterThan(arcsBefore));
      expect(sim.moveInputX, isPositive);

      // A third pointer touching the joystick is ignored while the owner
      // pointer is still held.
      final otherPointer = await tester.startGesture(
        tester.getCenter(joystick),
      );
      await otherPointer.moveBy(const Offset(-40, 0));
      await tester.pump(const Duration(milliseconds: 20));
      expect(sim.moveInputX, isPositive);

      await otherPointer.up();
      await movePointer.up();
      await pumpFrames(tester, 2);
      expect(sim.moveInputX, 0);
      expect(sim.moveInputY, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HUD geometry stays fixed while camera follows the player',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      await pumpFrames(tester, 2);

      Rect rectOf(String key) => tester.getRect(find.byKey(Key(key)));
      final keys = [
        'hud_minimap',
        'hud_settings',
        'hud_menu',
        'hud_quest_pill',
      ];
      final before = {for (final k in keys) k: rectOf(k)};
      final joystickBefore = tester.getRect(find.byType(SgJoystick));
      final cameraBefore = controller.cameraSnapshot;

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(SgJoystick)),
      );
      await gesture.moveBy(const Offset(44, -20));
      await pumpFrames(tester, 18);
      await gesture.up();
      await pumpFrames(tester, 6);

      final cameraAfter = controller.cameraSnapshot;
      expect(
        cameraAfter.x != cameraBefore.x || cameraAfter.y != cameraBefore.y,
        isTrue,
        reason: 'camera should follow player movement',
      );
      for (final k in keys) {
        expect(rectOf(k), before[k], reason: k);
      }
      expect(tester.getRect(find.byType(SgJoystick)), joystickBefore);

      // World nameplate projection does depend on player/camera state.
      final nameplateBefore = HudWorldNameplate.resolveRect(
        viewport: const Size(844, 390),
        camera: cameraBefore,
        playerX: sim.playerX,
        playerY: sim.playerY,
      );
      final nameplateAfter = HudWorldNameplate.resolveRect(
        viewport: const Size(844, 390),
        camera: cameraAfter,
        playerX: sim.playerX + 2,
        playerY: sim.playerY - 1,
      );
      expect(nameplateAfter, isNot(nameplateBefore));

      // Same projection as DungeonPainter / IsoProjection.
      final scale = cameraAfter.baseScale * cameraAfter.zoom;
      final proj = IsoProjection(
        center: const Offset(844 * 0.5, 390 * 0.54),
        scale: scale,
        cameraX: cameraAfter.x,
        cameraY: cameraAfter.y,
      );
      final ground = proj.project(sim.playerX + 2, sim.playerY - 1, 0);
      final head = proj.project(
        sim.playerX + 2,
        sim.playerY - 1,
        HudWorldNameplate.playerHeadHeight,
      );
      expect(head.dx, closeTo(ground.dx, 1e-6));
      expect(head.dy, lessThan(ground.dy));
      expect(
        nameplateAfter.center.dx,
        closeTo(head.dx, 1e-6),
      );

      // Nameplate is hidden in peaceful Main City; verify projection & IgnorePointer in dungeon.
      expect(find.byKey(const Key('hud_player_nameplate')), findsNothing);
      await enterDungeon(tester);
      await pumpFrames(tester, 2);
      final ignorePointer = tester.widget<IgnorePointer>(
        find
            .ancestor(
              of: find.byKey(const Key('hud_player_nameplate')),
              matching: find.byType(IgnorePointer),
            )
            .first,
      );
      expect(ignorePointer.ignoring, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pause hides joystick and clears input; resume restores',
        (tester) async {
      final controller = await pumpGame(
        tester,
        size: const Size(844, 390),
        language: AppLanguage.en,
      );
      final sim = controller.sim;
      await enterDungeon(tester);
      await pumpFrames(tester, 2);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(SgJoystick)),
      );
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 20));
      expect(sim.moveInputX, isPositive);

      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('settings_pause_btn')));
      await tester.pump();
      expect(sim.paused, isTrue);
      expect(find.byType(SgJoystick), findsNothing);
      expect(sim.moveInputX, 0);

      // Moves from the still-held pointer are neutralized during pause.
      await gesture.moveBy(const Offset(30, 0));
      await pumpFrames(tester, 2);
      expect(sim.moveInputX, 0);
      await gesture.up();

      await tester.tap(find.text(AppLocale.t('resume')));
      await tester.pump();
      expect(sim.paused, isFalse);
      expect(find.byType(SgJoystick), findsOneWidget);
      expect(sim.moveInputX, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
