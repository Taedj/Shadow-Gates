import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/ui/game_screen.dart';
import 'package:shadow_gates/ui/save_recovery.dart';

const _corruptSave = '{"version":1,"level":"broken"}';

void main() {
  setUp(() {
    SaveStore.resetForTesting();
    AppLocale.setLanguage(AppLanguage.en);
  });

  tearDown(() {
    SaveStore.resetForTesting();
  });

  Future<void> pumpAtSize(
    WidgetTester tester,
    Size size,
    Widget home, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(),
        builder: (_, child) => Directionality(
          textDirection: direction,
          child: child ?? const SizedBox.shrink(),
        ),
        home: home,
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> pumpFrames(WidgetTester tester, {int count = 6}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  String validSaveWithSilver(int silver) {
    final sim = GameSimulation(seed: 41);
    sim.economy.silver = silver;
    sim.saveVersion++;
    return sim.exportSaveJson();
  }

  group('SaveStore recovery primitives', () {
    test('reloadPersisted reads only and updates confirmed save view', () async {
      var raw = _corruptSave;
      final writes = <String, String>{};
      SaveStore.configureForTesting(
        reader: (key) async => key == SaveStore.saveKey ? raw : null,
        writer: (key, value) async {
          writes[key] = value;
          return true;
        },
        retryDelays: const [],
      );
      await SaveStore.init();
      expect(SaveStore.load(), _corruptSave);

      final valid = validSaveWithSilver(222);
      raw = valid;
      expect(await SaveStore.reloadPersisted(), valid);
      expect(SaveStore.load(), valid);
      expect(writes, isEmpty);
    });

    test('preserveRecoveryBackup keeps active save untouched', () async {
      final writes = <String, String>{};
      SaveStore.configureForTesting(
        reader: (_) async => _corruptSave,
        writer: (key, value) async {
          writes[key] = value;
          return true;
        },
        retryDelays: const [],
      );
      await SaveStore.init();

      expect(await SaveStore.preserveRecoveryBackup(_corruptSave), isTrue);
      expect(writes, {SaveStore.recoveryBackupKey: _corruptSave});
      expect(writes.containsKey(SaveStore.saveKey), isFalse);
      expect(SaveStore.load(), _corruptSave);
      expect(SaveStore.recoveryBackupSaved, isTrue);
    });
  });

  group('Save failure and pending UI', () {
    testWidgets(
      'pending save is shown as pending, failed save opens no dialog, and retry clears warning only after success',
      (tester) async {
        var mode = 'hold';
        final hold = Completer<void>();
        final saveWrites = <String>[];
        SaveStore.configureForTesting(
          reader: (_) async => null,
          writer: (key, value) async {
            if (key != SaveStore.saveKey) return true;
            saveWrites.add(value);
            if (mode == 'hold') {
              await hold.future;
              return true;
            }
            if (mode == 'fail') return false;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        final controller = GameController(simulation: GameSimulation(seed: 7));
        addTearDown(controller.dispose);
        await pumpAtSize(
          tester,
          const Size(640, 360),
          Scaffold(body: Center(child: SaveStatusIndicator(controller: controller))),
        );

        // Trigger a save request; it will be in-flight pending the hold future.
        controller.sim.economy.silver = 50;
        controller.sim.saveVersion++;
        controller.send(const GameCommand(type: CommandType.move));
        await pumpFrames(tester, count: 2);

        expect(find.byKey(const Key('save_status_pending')), findsOneWidget);
        expect(find.text(AppLocale.t('save_saving')), findsOneWidget);
        expect(find.byKey(const Key('save_status_success')), findsNothing);
        expect(find.byKey(const Key('save_status_failed')), findsNothing);
        // Details dialog should not appear without explicit user action.
        expect(find.byType(Dialog), findsNothing);
        expect(SaveStore.hasPendingSave, isTrue);
        expect(SaveStore.saveStatus, SaveStatus.saving);
        // Verified: no valid persisted JSON yet.
        expect(SaveStore.load(), isNull);
        expect(
          controller.lastSavedSimVersion,
          lessThan(controller.sim.saveVersion),
        );

        // Resume the hold so the pending write can complete.
        mode = 'ok';
        hold.complete();
        await pumpFrames(tester);
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.saveStatus, SaveStatus.idle);
        final confirmedSilver50 = SaveStore.load();
        expect(confirmedSilver50, isNotNull);
        expect(confirmedSilver50, contains('"silver":50'));
        expect(find.byKey(const Key('save_status_pending')), findsNothing);
        expect(find.byKey(const Key('save_status_failed')), findsNothing);
        expect(find.byKey(const Key('save_status_success')), findsNothing);
        expect(
          controller.lastSavedSimVersion,
          controller.sim.saveVersion,
        );

        // Switch to failing writes; next save attempt will be rejected.
        mode = 'fail';
        controller.sim.economy.silver = 75;
        controller.sim.saveVersion++;
        controller.send(const GameCommand(type: CommandType.move));
        await pumpFrames(tester);

        expect(SaveStore.saveStatus, SaveStatus.failed);
        expect(SaveStore.hasPendingSave, isTrue);
        expect(find.byKey(const Key('save_status_failed')), findsOneWidget);
        expect(
          find.text(AppLocale.t('save_failed_progress_warning')),
          findsOneWidget,
        );
        // Details dialog should not appear without explicit user tap.
        expect(find.byType(Dialog), findsNothing);
        expect(SaveStore.lastError, isNotNull);
        // After a failed write, the previously confirmed save remains intact.
        expect(SaveStore.load(), confirmedSilver50);
        expect(
          controller.lastSavedSimVersion,
          lessThan(controller.sim.saveVersion),
        );

        // Failure must not repeatedly pop interrupting dialogs.
        await pumpFrames(tester, count: 4);
        expect(find.byKey(const Key('save_status_failed')), findsOneWidget);
        // Dialog should still not appear without explicit tap.
        expect(find.byType(Dialog), findsNothing);
        expect(find.byKey(const Key('save_status_pending')), findsNothing);

        // Explicit tap on warning opens exactly one dialog that can close.
        await tester.tap(
          find.text(AppLocale.t('save_failed_progress_warning')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Dialog), findsOneWidget);
        await pumpFrames(tester, count: 3);
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byKey(const Key('save_status_failed')), findsOneWidget);
        await tester.tap(find.byKey(const Key('save_details_close')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Dialog), findsNothing);
        expect(find.byKey(const Key('save_status_failed')), findsOneWidget);

        // Resume with a successful write; pill appears and is transient.
        mode = 'ok';
        await tester.tap(find.byKey(const Key('save_warning_retry')));
        await pumpFrames(tester);
        await pumpFrames(tester);

        expect(saveWrites.length, greaterThan(0));
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.lastError, isNull);
        expect(SaveStore.load(), contains('"silver":75'));
        expect(find.byKey(const Key('save_status_failed')), findsNothing);
        expect(find.byKey(const Key('save_status_pending')), findsNothing);
        expect(find.byKey(const Key('save_status_success')), findsOneWidget);
        expect(find.text(AppLocale.t('save_success')), findsOneWidget);
        expect(
          controller.lastSavedSimVersion,
          controller.sim.saveVersion,
        );

        // Success pill is transient and clears without bringing warning back.
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
        expect(find.byKey(const Key('save_status_success')), findsNothing);
        expect(find.byKey(const Key('save_status_failed')), findsNothing);
      },
    );

    testWidgets(
      'GameScreen surfaces save failure after gameplay change and retries via recovery action',
      (tester) async {
        var shouldFail = true;
        String? persisted;
        SaveStore.configureForTesting(
          reader: (_) async => persisted,
          writer: (key, value) async {
            if (key != SaveStore.saveKey) return true;
            if (shouldFail) return false;
            persisted = value;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        await pumpAtSize(
          tester,
          const Size(844, 390),
          const GameScreen(),
        );

        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byType(Switch).first);
        await pumpFrames(tester);
        await tester.tap(find.byIcon(Icons.close));
        await pumpFrames(tester);

        expect(SaveStore.saveStatus, SaveStatus.failed);
        expect(SaveStore.hasPendingSave, isTrue);
        expect(SaveStore.lastError, isNotNull);
        expect(persisted, isNull);
        expect(find.byKey(const Key('save_status_failed')), findsOneWidget);
        expect(
          find.text(AppLocale.t('save_failed_progress_warning')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('save_details_dialog')), findsNothing);
        expect(tester.takeException(), isNull);

        shouldFail = false;
        await tester.tap(find.byKey(const Key('save_warning_retry')));
        await pumpFrames(tester);
        await pumpFrames(tester);

        expect(persisted, isNotNull);
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.lastError, isNull);
        expect(find.byKey(const Key('save_status_failed')), findsNothing);
        expect(find.byKey(const Key('save_status_success')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
        expect(find.byKey(const Key('save_status_success')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Corrupt save recovery', () {
    test(
      'corrupt save blocks auto-save and preserve/start-new keep original data',
      () async {
        final writes = <String>[];
        final values = <String, String>{};
        SaveStore.configureForTesting(
          reader: (_) async => _corruptSave,
          writer: (key, value) async {
            writes.add(key);
            values[key] = value;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        final controller = GameController(simulation: GameSimulation(seed: 32));
        addTearDown(controller.dispose);
        expect(controller.isSaveBlocked, isTrue);
        expect(controller.saveLoadError, isNotNull);
        expect(controller.corruptSaveRaw, _corruptSave);
        expect(SaveStore.load(), _corruptSave);

        controller.sim.economy.silver = 9999;
        controller.sim.saveVersion++;
        controller.send(const GameCommand(type: CommandType.move));
        await SaveStore.waitForIdle();
        expect(writes, isEmpty);
        expect(SaveStore.load(), _corruptSave);

        expect(await controller.preserveCorruptSaveBackup(), isTrue);
        expect(writes, [SaveStore.recoveryBackupKey]);
        expect(values[SaveStore.recoveryBackupKey], _corruptSave);
        expect(SaveStore.load(), _corruptSave);

        expect(await controller.startNewGameAfterCorruptSave(), isTrue);
        expect(controller.isSaveBlocked, isFalse);
        expect(controller.saveLoadError, isNull);
        expect(controller.corruptSaveRaw, isNull);
        expect(controller.sim.level, 0);
        expect(controller.sim.economy.silver, 0);
        expect(controller.lastSavedSimVersion, controller.sim.saveVersion);

        final backupIndex = writes.lastIndexOf(SaveStore.recoveryBackupKey);
        final activeIndex = writes.indexOf(SaveStore.saveKey);
        expect(backupIndex, greaterThanOrEqualTo(0));
        expect(activeIndex, greaterThan(backupIndex));
        expect(values[SaveStore.recoveryBackupKey], _corruptSave);
        final active = values[SaveStore.saveKey]!;
        expect(active, isNot(_corruptSave));
        expect(GameSimulation.validateSaveJson(active), isNull);
        expect(SaveStore.load(), active);
      },
    );

    test('retry load keeps block on corrupt data and imports valid data', () async {
      var raw = _corruptSave;
      final writes = <String, String>{};
      SaveStore.configureForTesting(
        reader: (key) async => key == SaveStore.saveKey ? raw : null,
        writer: (key, value) async {
          writes[key] = value;
          return true;
        },
        retryDelays: const [],
      );
      await SaveStore.init();
      final controller = GameController(simulation: GameSimulation(seed: 9));
      addTearDown(controller.dispose);

      expect(controller.isSaveBlocked, isTrue);
      expect(await controller.retryLoadSave(), isFalse);
      expect(controller.isSaveBlocked, isTrue);
      expect(controller.corruptSaveRaw, _corruptSave);
      expect(SaveStore.load(), _corruptSave);

      final valid = validSaveWithSilver(777);
      raw = valid;
      expect(await controller.retryLoadSave(), isTrue);
      expect(controller.isSaveBlocked, isFalse);
      expect(controller.saveLoadError, isNull);
      expect(controller.corruptSaveRaw, isNull);
      expect(controller.sim.economy.silver, 777);
      expect(SaveStore.load(), valid);
      expect(writes, isEmpty);
    });

    testWidgets(
      'recovery screen retry loading unblocks gameplay without writing',
      (tester) async {
        var raw = _corruptSave;
        final writes = <String>[];
        SaveStore.configureForTesting(
          reader: (key) async => key == SaveStore.saveKey ? raw : null,
          writer: (key, value) async {
            writes.add(key);
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        await pumpAtSize(
          tester,
          const Size(844, 390),
          const GameScreen(),
        );
        await pumpFrames(tester);

        expect(
          find.byKey(const Key('corrupt_save_recovery_screen')),
          findsOneWidget,
        );
        expect(find.byTooltip(AppLocale.t('enter_gate')), findsNothing);
        expect(writes, isEmpty);
        expect(SaveStore.load(), _corruptSave);

        final valid = validSaveWithSilver(777);
        raw = valid;
        await tester.tap(find.byKey(const Key('recovery_retry_load')));
        await pumpFrames(tester);
        await pumpFrames(tester);

        expect(
          find.byKey(const Key('corrupt_save_recovery_screen')),
          findsNothing,
        );
        expect(find.byTooltip(AppLocale.t('enter_gate')), findsWidgets);
        expect(SaveStore.load(), valid);
        expect(writes, isEmpty);
        expect(find.byKey(const Key('save_status_failed')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'recovery preserve and copy actions keep original active save unchanged',
      (tester) async {
        final values = <String, String>{};
        SaveStore.configureForTesting(
          reader: (_) async => _corruptSave,
          writer: (key, value) async {
            values[key] = value;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();
        final controller = GameController(simulation: GameSimulation(seed: 3));
        addTearDown(controller.dispose);

        final clipboardCalls = <MethodCall>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardCalls.add(call);
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        await pumpAtSize(
          tester,
          const Size(844, 390),
          CorruptSaveRecoveryScreen(controller: controller),
        );

        await tester.tap(find.byKey(const Key('recovery_preserve')));
        await pumpFrames(tester);
        expect(values, {SaveStore.recoveryBackupKey: _corruptSave});
        expect(SaveStore.load(), _corruptSave);
        expect(
          find.text(AppLocale.t('recovery_preserve_done')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('recovery_copy_raw')));
        await pumpFrames(tester);
        expect(clipboardCalls, hasLength(1));
        final args = clipboardCalls.single.arguments as Map<Object?, Object?>;
        expect(args['text'], _corruptSave);
        expect(find.text(AppLocale.t('recovery_copy_done')), findsOneWidget);
        expect(values.containsKey(SaveStore.saveKey), isFalse);
        expect(SaveStore.load(), _corruptSave);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'start new game requires confirmation and preserves corrupt save before overwrite',
      (tester) async {
        final writes = <String>[];
        final values = <String, String>{};
        SaveStore.configureForTesting(
          reader: (_) async => _corruptSave,
          writer: (key, value) async {
            writes.add(key);
            values[key] = value;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        await pumpAtSize(
          tester,
          const Size(844, 390),
          const GameScreen(),
        );
        await pumpFrames(tester);

        await tester.tap(find.byKey(const Key('recovery_start_new')));
        await tester.pump();
        expect(find.byKey(const Key('recovery_confirm_dialog')), findsOneWidget);
        expect(find.text(AppLocale.t('recovery_confirm_title')), findsOneWidget);
        expect(find.text(AppLocale.t('recovery_confirm_body')), findsOneWidget);
        expect(writes, isEmpty);
        expect(SaveStore.load(), _corruptSave);

        await tester.tap(find.byKey(const Key('recovery_confirm_cancel')));
        await tester.pump();
        expect(find.byKey(const Key('recovery_confirm_dialog')), findsNothing);
        expect(
          find.byKey(const Key('corrupt_save_recovery_screen')),
          findsOneWidget,
        );
        expect(writes, isEmpty);
        expect(SaveStore.load(), _corruptSave);

        await tester.tap(find.byKey(const Key('recovery_start_new')));
        await tester.pump();
        expect(find.byKey(const Key('recovery_confirm_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('recovery_confirm_start')));
        await pumpFrames(tester, count: 10);

        expect(
          find.byKey(const Key('corrupt_save_recovery_screen')),
          findsNothing,
        );
        expect(find.byKey(const Key('recovery_confirm_dialog')), findsNothing);
        expect(find.byTooltip(AppLocale.t('enter_gate')), findsWidgets);
        expect(writes.first, SaveStore.recoveryBackupKey);
        final activeIndex = writes.indexOf(SaveStore.saveKey);
        expect(activeIndex, greaterThan(0));
        expect(values[SaveStore.recoveryBackupKey], _corruptSave);
        final active = values[SaveStore.saveKey]!;
        expect(active, isNot(_corruptSave));
        expect(GameSimulation.validateSaveJson(active), isNull);
        expect(SaveStore.load(), active);
        expect(SaveStore.recoveryBackupSaved, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'backup failure prevents start-new from overwriting corrupt original',
      (tester) async {
        var backupAttempted = false;
        final writes = <String, String>{};
        SaveStore.configureForTesting(
          reader: (_) async => _corruptSave,
          writer: (key, value) async {
            if (key == SaveStore.recoveryBackupKey) {
              backupAttempted = true;
              return false;
            }
            writes[key] = value;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        await pumpAtSize(
          tester,
          const Size(844, 390),
          const GameScreen(),
        );
        await pumpFrames(tester);

        await tester.tap(find.byKey(const Key('recovery_start_new')));
        await tester.pump();
        expect(find.byKey(const Key('recovery_confirm_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('recovery_confirm_start')));
        await pumpFrames(tester);

        expect(backupAttempted, isTrue);
        expect(writes.containsKey(SaveStore.saveKey), isFalse);
        expect(SaveStore.load(), _corruptSave);
        expect(SaveStore.recoveryBackupSaved, isFalse);
        expect(
          find.byKey(const Key('corrupt_save_recovery_screen')),
          findsOneWidget,
        );
        expect(
          find.text(AppLocale.t('recovery_backup_failed_start')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('recovery_confirm_dialog')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    for (final entry in <String, ({Size size, AppLanguage lang, TextDirection dir})>{
      'English LTR mobile 844x390': (
        size: const Size(844, 390),
        lang: AppLanguage.en,
        dir: TextDirection.ltr,
      ),
      'Arabic RTL mobile 844x390': (
        size: const Size(844, 390),
        lang: AppLanguage.ar,
        dir: TextDirection.rtl,
      ),
      'English LTR small 640x360': (
        size: const Size(640, 360),
        lang: AppLanguage.en,
        dir: TextDirection.ltr,
      ),
      'Arabic RTL small 640x360': (
        size: const Size(640, 360),
        lang: AppLanguage.ar,
        dir: TextDirection.rtl,
      ),
    }.entries) {
      testWidgets('recovery layout ${entry.key}', (tester) async {
        final spec = entry.value;
        AppLocale.setLanguage(spec.lang);
        SaveStore.configureForTesting(
          reader: (_) async => _corruptSave,
          writer: (key, value) async => true,
          retryDelays: const [],
        );
        await SaveStore.init();
        final controller = GameController(simulation: GameSimulation(seed: 12));
        addTearDown(controller.dispose);

        await pumpAtSize(
          tester,
          spec.size,
          CorruptSaveRecoveryScreen(controller: controller),
          direction: spec.dir,
        );

        final screen = find.byKey(const Key('corrupt_save_recovery_screen'));
        expect(screen, findsOneWidget);
        expect(Directionality.of(tester.element(screen)), spec.dir);
        expect(find.text(AppLocale.t('recovery_title')), findsOneWidget);
        expect(find.text(AppLocale.t('recovery_explanation')), findsOneWidget);
        expect(find.byKey(const Key('recovery_retry_load')), findsOneWidget);
        expect(find.byKey(const Key('recovery_preserve')), findsOneWidget);
        expect(find.byKey(const Key('recovery_copy_raw')), findsOneWidget);
        expect(find.byKey(const Key('recovery_start_new')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Confirmation dialog must also fit small landscape screens without
        // overflow in either direction.
        await tester.tap(find.byKey(const Key('recovery_start_new')));
        await tester.pump();
        expect(
          find.byKey(const Key('recovery_confirm_dialog')),
          findsOneWidget,
        );
        expect(
          find.text(AppLocale.t('recovery_confirm_title')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('recovery_confirm_cancel')));
        await tester.pump();
        expect(find.byKey(const Key('recovery_confirm_dialog')), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
