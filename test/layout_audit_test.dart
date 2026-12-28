import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/ui/character_panel.dart';
import 'package:shadow_gates/ui/debug_overlay.dart';
import 'package:shadow_gates/ui/forge_panel.dart';
import 'package:shadow_gates/ui/game_screen.dart';
import 'package:shadow_gates/ui/gate_select_screen.dart';
import 'package:shadow_gates/ui/quest_panel.dart';
import 'package:shadow_gates/ui/settings_panel.dart';
import 'package:shadow_gates/ui/shop_panel.dart';
import 'package:shadow_gates/ui/story_dialog.dart';
import 'package:shadow_gates/ui/title_screen.dart';

void main() {
  final sizes = <String, Size>{
    'android_tablet_1280x720': const Size(1280, 720),
    'android_phone_844x390': const Size(844, 390),
  };

  Future<void> pumpAtSize(
    WidgetTester tester,
    Size size,
    Widget child, {
    AppLanguage language = AppLanguage.ar,
  }) async {
    AppLocale.setLanguage(language);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      builder: (_, w) => Directionality(
        textDirection: AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr,
        child: w ?? const SizedBox.shrink(),
      ),
      home: Scaffold(body: child),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  for (final entry in sizes.entries) {
    final label = entry.key;
    final size = entry.value;

    testWidgets('Audit TitleScreen @ $label', (tester) async {
      await pumpAtSize(tester, size, TitleScreen(onAwaken: () {}));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Audit GameScreen Hub + Dungeon + Boss @ $label', (tester) async {
      await pumpAtSize(tester, size, const GameScreen());
      expect(tester.takeException(), isNull);

      // Open Gates via 3-dot quick menu & enter E-Rank (Arabic RTL default)
      await tester.tap(find.byKey(const Key('hud_menu')));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(find.byKey(const Key('hud_menu_item_gates')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('دخول مجاني').first);
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);

      // Dismiss story card if present
      final ok = find.text('حسناً');
      if (ok.evaluate().isNotEmpty) {
        await tester.tap(ok);
        await tester.pump(const Duration(milliseconds: 80));
      }
      expect(tester.takeException(), isNull);

      // Open Debug panel via Settings (Debug & Pause moved into Settings)
      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(find.byKey(const Key('settings_debug_btn')));
      await tester.pump(const Duration(milliseconds: 80));
      expect(tester.takeException(), isNull);

      // Spawn Boss & check Boss HP bar
      await tester.tap(find.text('استدعاء زعيم'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      // Open Pause overlay via Settings
      await tester.tap(find.byKey(const Key('hud_settings')));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(find.byKey(const Key('settings_pause_btn')));
      await tester.pump(const Duration(milliseconds: 80));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Audit GateSelectPanel @ $label', (tester) async {
      final c = GameController(simulation: GameSimulation(seed: 1));
      addTearDown(c.dispose);
      await pumpAtSize(tester, size, GateSelectPanel(controller: c, onClose: () {}));
      expect(tester.takeException(), isNull);
    });

    for (final language in AppLanguage.values) {
      testWidgets(
        'Character skill panel uses the active cap @ $label ${language.name}',
        (tester) async {
          SaveStore.resetForTesting();
          SaveStore.configureForTesting(
            reader: (_) async => null,
            writer: (_, _) async => true,
          );
          addTearDown(SaveStore.resetForTesting);
          await SaveStore.init();
          addTearDown(GameCatalog.clear);
          addTearDown(() => AppLocale.setLanguage(AppLanguage.ar));
          GameCatalog.apply(
            GameCatalog.parse('''
        {"schemaVersion":1,"revision":2,"skills":{
          "bladeMastery":{"maxRank":5,"perRankPct":3.5},"shadowSwiftness":{"maxRank":2}
        }}
      '''),
          );
          final c = GameController(simulation: GameSimulation(seed: 1));
          addTearDown(c.dispose);
          c.sim.skillRanks[SkillNode.bladeMastery] = 3;
          c.sim.skillRanks[SkillNode.shadowSwiftness] = 4;
          c.sim.skillPoints = 1;
          await pumpAtSize(
            tester,
            size,
            CharacterPanel(controller: c, onClose: () {}),
            language: language,
          );

          final blade = AppLocale.t('node_bladeMastery');
          final swift = AppLocale.t('node_shadowSwiftness');
          expect(find.text('$blade (3/5)'), findsOneWidget);
          expect(find.text('$swift (2/2)'), findsOneWidget);
          expect(find.textContaining('3.5%'), findsOneWidget);
          expect(
            find.text(AppLocale.t('skill_inactive_ranks', {'n': '2'})),
            findsOneWidget,
          );
          final swiftButton = find.byKey(
            const ValueKey('upgrade_shadowSwiftness'),
          );
          expect(tester.widget<IconButton>(swiftButton).onPressed, isNull);
          final bladeButton = find.byKey(
            const ValueKey('upgrade_bladeMastery'),
          );
          expect(tester.widget<IconButton>(bladeButton).onPressed, isNotNull);
          await tester.ensureVisible(bladeButton);
          await tester.pumpAndSettle();
          expect(bladeButton.hitTestable(), findsOneWidget);
          expect(
            tester.getSize(bladeButton).shortestSide,
            greaterThanOrEqualTo(48),
          );
          await tester.tap(bladeButton);
          await tester.pump();
          expect(c.sim.skillRank(SkillNode.bladeMastery), 4);
          expect(c.sim.skillRank(SkillNode.shadowSwiftness), 4);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('Audit CharacterPanel (all 3 tabs) @ $label', (tester) async {
      final c = GameController(simulation: GameSimulation(seed: 1));
      c.sim.applyCommand(const GameCommand(type: CommandType.summonRelic));
      addTearDown(c.dispose);
      await pumpAtSize(tester, size, CharacterPanel(controller: c, onClose: () {}));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('المعدات والتطوير'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('جيش الظلال'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Audit ForgePanel @ $label', (tester) async {
      final c = GameController(simulation: GameSimulation(seed: 1));
      addTearDown(c.dispose);
      await pumpAtSize(tester, size, ForgePanel(controller: c, onClose: () {}));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Audit QuestPanel @ $label', (tester) async {
      final c = GameController(simulation: GameSimulation(seed: 1));
      c.sim.economy.silver = 150;
      addTearDown(c.dispose);
      await pumpAtSize(tester, size, QuestPanel(controller: c, onClose: () {}));
      expect(tester.takeException(), isNull);

      await tester.tap(find.textContaining('الإنجازات'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('الأرشيف'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Audit SettingsPanel @ $label', (tester) async {
      final c = GameController(simulation: GameSimulation(seed: 1));
      addTearDown(c.dispose);
      await pumpAtSize(tester, size, SettingsPanel(controller: c, onClose: () {}));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Audit ShopPanel @ $label', (tester) async {
      final c = GameController(simulation: GameSimulation(seed: 1));
      addTearDown(c.dispose);
      await pumpAtSize(tester, size, ShopPanel(controller: c, onClose: () {}));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Audit DebugOverlay + StoryDialogCard @ $label', (tester) async {
      final c = GameController(simulation: GameSimulation(seed: 1));
      addTearDown(c.dispose);
      await pumpAtSize(
        tester,
        size,
        Stack(
          children: [
            DebugOverlay(
              controller: c,
              mobileFrameMode: false,
              onToggleMobileFrame: () {},
              onClose: () {},
            ),
            StoryDialogCard(
              title: 'PROLOGUE',
              body: 'System awakened. Clear the E-Rank Gate.',
              onDismiss: () {},
            ),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
