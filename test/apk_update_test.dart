import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/engine/apk_update_service.dart';
import 'package:shadow_gates/ui/apk_update_button.dart';

const packageId = 'com.shadowgates.shadow_gates';
const indexUrl =
    'https://github.com/example/game/releases/latest/download/update.json';
final release = {
  'schemaVersion': 1,
  'channel': 'development',
  'packageId': packageId,
  'versionCode': 3,
  'versionName': '1.0.2',
  'minSdk': 24,
  'url':
      'https://github.com/example/game/releases/download/v1.0.2/app-debug.apk',
  'size': 50000000,
  'sha256': 'a' * 64,
  'notes': {'en': 'New maps', 'ar': 'خرائط جديدة'},
};

ApkRelease? parse(Map<String, Object> data) => ApkRelease.parse(
  jsonEncode(data),
  packageId: packageId,
  installedCode: 2,
  sdk: 35,
);

void main() {
  test('only newer compatible APKs prompt for an update', () {
    expect(parse(release)?.code, 3);
    for (final code in [1, 2]) {
      expect(parse({...release, 'versionCode': code}), isNull);
    }
    expect(parse({...release, 'minSdk': 36}), isNull);
  });

  test('reject invalid packages, hosts, digests and sizes', () {
    expect(validUpdateIndexUrl(indexUrl), isTrue);
    expect(validUpdateIndexUrl('https://github.com.example.org/file'), isFalse);
    expect(validUpdateIndexUrl('http://github.com/file'), isFalse);
    for (final invalid in [
      {'packageId': 'other'},
      {'channel': 'stable'},
      {'url': 'https://example.org/other.apk'},
      {'size': apkUpdateLimit + 1},
      {'size': 0},
      {'sha256': 'invalid'},
      {'versionCode': '3'},
      {'schemaVersion': 2},
    ]) {
      expect(() => parse({...release, ...invalid}), throwsFormatException);
    }
  });

  const channel = MethodChannel('shadow_gates/apk_updates');
  final calls = <MethodCall>[];
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  final initialLanguage = AppLocale.current.value;
  String? url;
  bool offline = false;
  bool failedDownload = false;
  bool permissionDenied = false;
  Completer<void>? pendingDownload;

  setUp(() {
    calls.clear();
    url = indexUrl;
    offline = failedDownload = permissionDenied = false;
    pendingDownload = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getUrl':
          return url;
        case 'setUrl':
          url = call.arguments['url'];
          return null;
        case 'check':
          if (offline) throw PlatformException(code: 'check_failed');
          return {
            'index': jsonEncode(release),
            'packageId': packageId,
            'versionCode': 2,
            'sdk': 35,
          };
        case 'download':
          if (failedDownload) throw PlatformException(code: 'download_failed');
          await pendingDownload?.future;
          return null;
        case 'cancel':
          pendingDownload!.completeError(PlatformException(code: 'canceled'));
          return null;
        case 'install':
          return permissionDenied ? 'denied' : 'opened';
        default:
          throw StateError(call.method);
      }
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    AppLocale.setLanguage(initialLanguage);
  });

  Future<void> start(
    WidgetTester tester,
    AppLanguage language,
    Size size,
  ) async {
    AppLocale.setLanguage(language);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => Directionality(
          textDirection: AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
        home: const Scaffold(body: ApkUpdateButton()),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final language in AppLanguage.values) {
    for (final size in [const Size(844, 390), const Size(1280, 720)]) {
      testWidgets('Later skips the download at $size in $language', (
        tester,
      ) async {
        await start(tester, language, size);
        expect(
          find.text(AppLocale.isAr ? 'خرائط جديدة' : 'New maps'),
          findsOneWidget,
        );
        await tester.tap(find.text(AppLocale.t('update_later')));
        await tester.pumpAndSettle();
        expect(calls.map((c) => c.method), ['getUrl', 'check']);
        expect(find.byType(AlertDialog), findsNothing);
      });
    }
  }

  testWidgets('offline startup leaves the title usable', (tester) async {
    offline = true;
    await start(tester, AppLanguage.en, const Size(844, 390));
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('canceling an active download never opens the installer', (
    tester,
  ) async {
    pendingDownload = Completer<void>();
    await start(tester, AppLanguage.en, const Size(844, 390));
    await tester.tap(find.text(AppLocale.t('update_accept')));
    await tester.pump();
    await tester.tap(find.text(AppLocale.t('recovery_confirm_cancel')));
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.method), [
      'getUrl',
      'check',
      'download',
      'cancel',
    ]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('configure index on first launch and approve installer handoff', (
    tester,
  ) async {
    url = '';
    await start(tester, AppLanguage.en, const Size(844, 390));
    expect(calls.single.method, 'getUrl');
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), indexUrl);
    await tester.tap(find.text(AppLocale.t('update_check')));
    await tester.pumpAndSettle();
    expect(url, indexUrl);
    await tester.tap(find.text(AppLocale.t('update_accept')));
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.method), [
      'getUrl',
      'setUrl',
      'check',
      'download',
      'install',
    ]);
    expect(calls[3].arguments['sha256'], release['sha256']);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets(
    'download failure blocks installation, permission retry reuses verified APK',
    (tester) async {
      failedDownload = true;
      await start(tester, AppLanguage.en, const Size(844, 390));
      final accept = find.text(AppLocale.t('update_accept'));
      await tester.tap(accept);
      await tester.pumpAndSettle();
      expect(calls.last.method, 'download');
      expect(find.text(AppLocale.t('update_failed')), findsOneWidget);
      failedDownload = false;
      permissionDenied = true;
      await tester.tap(accept);
      await tester.pumpAndSettle();
      expect(find.text(AppLocale.t('update_permission')), findsOneWidget);
      permissionDenied = false;
      await tester.tap(accept);
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method).toList().sublist(2), [
        'download',
        'download',
        'install',
        'install',
      ]);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
