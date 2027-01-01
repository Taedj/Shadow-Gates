import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/dev_bundle_documents.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/dev_bundle_sync.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/engine/world_map_sync.dart';
import 'package:shadow_gates/main.dart' show ShadowGatesApp;
import 'package:shadow_gates/ui/apk_update_button.dart';
import 'package:shadow_gates/ui/game_screen.dart';

import '../tool/package_dev_bundle.dart';

class _CampaignAssets extends CachingAssetBundle {
  _CampaignAssets(this.root);
  final Directory root;

  @override
  Future<ByteData> load(String key) async {
    final bytes = await File('${root.path}/$key').readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const host = MethodChannel('shadow_gates/maps');
  final fixture = Directory('test/fixtures/solo_campaign');
  late Directory root, cache, output;
  late String packageId;
  late int buildCode;

  setUp(() {
    root = Directory.systemTemp.createTempSync('sg-campaign-');
    cache = Directory('${root.path}/cache');
    output = Directory('${root.path}/campaign');
    packageId = 'com.shadowgates.shadow_gates.campaign';
    buildCode = 18;
    messenger.setMockMethodCallHandler(host, (call) async {
      expect(call.method, 'bundleStorage');
      return {
        'directory': cache.path,
        'packageId': packageId,
        'versionCode': buildCode,
      };
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(host, null);
    EngineConfig.clear();
    GameCatalog.clear();
    AppLocale.clearOverrides();
    SaveStore.resetForTesting();
    root.deleteSync(recursive: true);
  });

  Future<WorldMapSync> boot() =>
      DevBundleSync.openAndroid(embedded: _CampaignAssets(root));

  for (final size in [const Size(844, 390), const Size(1280, 720)]) {
    testWidgets(
      'campaign title protects the save and switches languages at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          AppLocale.setLanguage(AppLanguage.ar);
        });
        await tester.pumpWidget(const ShadowGatesApp(offlineCampaign: true));
        expect(find.text('حملة دون اتصال'), findsOneWidget);
        expect(find.byType(ApkUpdateButton), findsNothing);
        expect(find.text(AppLocale.t('campaign_load_failed')), findsOneWidget);
        await tester.tap(find.text(AppLocale.t('tap_to_awaken')));
        await tester.pump();
        expect(find.byType(GameScreen), findsNothing);
        await tester.tap(find.text('EN'));
        await tester.pump();
        expect(find.text('Offline campaign'), findsOneWidget);
        expect(find.text(AppLocale.t('campaign_load_failed')), findsOneWidget);

        final sync = (await tester.runAsync(() async {
          packageDevBundle(fixture, output, revision: 18, minBuild: 18);
          return boot();
        }))!;
        addTearDown(sync.dispose);
        await tester.pumpWidget(
          ShadowGatesApp(offlineCampaign: true, worldSync: sync),
        );
        expect(find.text(AppLocale.t('campaign_load_failed')), findsNothing);
        expect(find.byType(ApkUpdateButton), findsNothing);
        await tester.tap(find.text(AppLocale.t('tap_to_awaken')));
        await tester.pump();
        expect(
          tester.widget<GameScreen>(find.byType(GameScreen)).worldSync,
          sync,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('private startup requires separate storage and a verified snapshot', () async {
    final first = packageDevBundle(fixture, output, revision: 18, minBuild: 18);
    packageId = 'com.shadowgates.shadow_gates';
    await expectLater(boot(), throwsStateError);
    expect(cache.existsSync(), isFalse);
    packageId = 'com.shadowgates.shadow_gates.campaign';
    final file = File(
      '${output.path}/bundles/${first.bundleId}/${DevBundleDocuments.enginePath}',
    );
    final broken = file.readAsBytesSync()..[0] ^= 1;
    file.writeAsBytesSync(broken);
    await expectLater(boot(), throwsFormatException);
    expect(EngineConfig.active, isNull);
  });

  test('campaign save survives an interrupted update, offline resume and A → B → A', () async {
    final first = packageDevBundle(fixture, output, revision: 18, minBuild: 18);
    final veteran = GameSimulation()..level = GateRank.d.unlockLevel;
    veteran.seenStoryIds.addAll(['trial.d', 'exit.ridge_hollow']);
    veteran.claimedQuestIds.add('studio.patrol_homecoming');
    veteran.economy.gateKeys = 3;
    var persisted = veteran.exportSaveJson();

    Future<GameController> launch(Future<WorldMapSync> Function() open) async {
      await SaveStore.waitForIdle();
      SaveStore.resetForTesting();
      SaveStore.configureForTesting(
        reader: (key) async => key == SaveStore.saveKey ? persisted : null,
        writer: (key, value) async {
          expect(key, SaveStore.saveKey);
          persisted = value;
          return true;
        },
      );
      await SaveStore.init();
      EngineConfig.clear();
      GameCatalog.clear();
      AppLocale.clearOverrides();
      final sync = await open();
      final controller = GameController(worldSync: sync);
      addTearDown(sync.dispose);
      addTearDown(controller.dispose);
      expect(controller.isSaveBlocked, isFalse);
      expect(
        controller.sim.claimedQuestIds,
        contains('studio.patrol_homecoming'),
      );
      expect(controller.sim.seenStoryIds, contains('trial.d'));
      return controller;
    }

    final initial = await launch(boot);
    final report = jsonDecode(initial.worldSync!.activeBundleReport!);
    expect(report['bundleId'], first.bundleId);
    expect(report['buildCode'], 18);
    expect(report['worldRevision'], 7);
    expect(report['manifestRevision'], 1);
    expect(GameCatalog.active!.revision, 2);
    expect(AppLocale.t('watch_pass'), 'ممر الحرس');
    final sim = initial.sim;
    sim.playerY = -24;
    initial.send(
      GameCommand(
        type: CommandType.travelDoor,
        doorId: sim.nearbyTravelDoor!.id,
      ),
    );
    void reach(String id) {
      final point = sim.sceneMap.spawnPoints[id]!;
      sim.playerX = point.x;
      sim.playerY = point.y;
      sim.tick(0.05);
    }

    reach('deep_wood');
    initial.send(
      GameCommand(
        type: CommandType.enterGate,
        gateRank: GateRank.d,
        doorId: sim.nearbyEntrance!.id,
      ),
    );
    expect(sim.economy.gateKeys, 2);
    sim.dismissStory();
    reach('webs');
    for (var i = 0; i < 3 && sim.enemies.isNotEmpty; i++) {
      sim.debugClearWave();
      sim.tick(0.05);
    }
    reach('hearth');
    const flush = GameCommand(type: CommandType.move);
    initial.send(flush);
    await SaveStore.waitForIdle();
    expect(jsonDecode(persisted)['dungeonRun']['last'], 'hearth');
    final gold = sim.economy.gold;
    final kills = sim.enemiesSlain;

    // Upgrade the app and index while keeping the same five campaign files.
    buildCode = 19;
    packageDevBundle(fixture, output, revision: 19, minBuild: 18);
    final upgraded = await launch(boot);
    final upgradedReport = jsonDecode(upgraded.worldSync!.activeBundleReport!);
    expect(upgradedReport['buildCode'], 19);
    expect(upgradedReport['revision'], 19);
    expect(upgradedReport['bundleId'], first.bundleId);
    expect(upgraded.sim.sceneMap.id, 'webbed_cellar');
    expect(upgraded.sim.routeTarget, upgraded.sim.sceneMap.spawnPoints['nest']);
    expect(upgraded.sim.economy.gateKeys, 2);
    expect(upgraded.sim.economy.gold, gold);
    expect(upgraded.sim.enemiesSlain, kills);
    upgraded.send(flush);
    await SaveStore.waitForIdle();
    expect(jsonDecode(persisted)['dungeonRun']['last'], 'hearth');

    // Change two documents so the transport fails after one valid new file.
    final draft = Directory('${root.path}/draft');
    for (final entry in first.files) {
      final target = File('${draft.path}/${entry.path}')
        ..createSync(recursive: true);
      File('${fixture.path}/${entry.path}').copySync(target.path);
    }
    for (final path in [
      DevBundleDocuments.enginePath,
      DevBundleDocuments.localePath,
    ]) {
      final file = File('${draft.path}/$path');
      final data = jsonDecode(file.readAsStringSync());
      data['revision']++;
      if (path == DevBundleDocuments.enginePath) {
        data['waves']['d']['waves'][0]['enemies'][0]['count'] = 4;
      }
      file.writeAsStringSync(jsonEncode(data));
    }
    packageDevBundle(draft, output, revision: 20, minBuild: 18);
    final downloads = <String>[];
    var offline = false;
    Future<WorldMapSync> network() => DevBundleSync.open(
      directory: cache,
      appBuildCode: buildCode,
      download: (uri, limit) async {
        if (offline) throw const SocketException('Offline');
        final path = uri.pathSegments.skip(3).join('/');
        downloads.add(path);
        if (path.endsWith(DevBundleDocuments.localePath)) {
          throw const SocketException('Interrupted');
        }
        return File('${output.path}/$path').readAsBytes();
      },
    );
    final interrupted = await network();
    addTearDown(interrupted.dispose);
    await interrupted.refresh();
    expect(downloads, [
      'channels/dev.json',
      endsWith(DevBundleDocuments.enginePath),
      endsWith(DevBundleDocuments.localePath),
    ]);
    expect(interrupted.status, MapSyncStatus.failed);
    expect(interrupted.queuedBundleRevision, isNull);
    offline = true;
    final resumed = await launch(network);
    await resumed.worldSync!.refresh();
    expect(resumed.worldSync!.activeBundleRevision, 19);
    expect(resumed.sim.sceneMap.id, 'webbed_cellar');
    expect((resumed.sim.playerX, resumed.sim.playerY), (0.0, 0.0));
    expect(resumed.sim.routeTarget, resumed.sim.sceneMap.spawnPoints['nest']);
    expect(resumed.sim.economy.gateKeys, 2);
    expect(resumed.sim.gateDiscovered(GateRank.d), isTrue);

    // The replacement APK includes B. Its changed route invalidates the
    // checkpoint, so the first save after recovery must settle one refund.
    final recovered = await launch(boot);
    expect(recovered.worldSync!.activeBundleRevision, 20);
    expect(EngineConfig.active!.revision, 8);
    expect(recovered.sim.phase, GamePhase.hub);
    expect(recovered.sim.overworldRegionId, 'wilderness_north');
    expect(recovered.sim.nearbyEntrance!.rank, GateRank.d);
    expect(recovered.sim.economy.gateKeys, 3);
    recovered.send(flush);
    await SaveStore.waitForIdle();
    expect(jsonDecode(persisted)['dungeonRun'], isNull);

    packageDevBundle(fixture, output, revision: 21, minBuild: 18);
    final restored = await launch(boot);
    expect(restored.worldSync!.activeBundleRevision, 21);
    expect(
      jsonDecode(restored.worldSync!.activeBundleReport!)['bundleId'],
      first.bundleId,
    );
    expect(EngineConfig.active!.revision, 7);
    expect(restored.sim.phase, GamePhase.hub);
    expect(restored.sim.economy.gateKeys, 3);
    expect(restored.sim.economy.gold, gold);
    expect(restored.sim.enemiesSlain, kills);
    expect(restored.sim.gateDiscovered(GateRank.d), isTrue);
  });
}
