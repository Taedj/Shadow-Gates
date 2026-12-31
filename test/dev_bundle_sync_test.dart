import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show Endian;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/content_bundle.dart';
import 'package:shadow_gates/core/models/dev_bundle_audio.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/content_bundle_manager.dart';
import 'package:shadow_gates/engine/content_snapshot_store.dart';
import 'package:shadow_gates/engine/dev_bundle_sync.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/engine/world_art_assets.dart';
import 'package:shadow_gates/engine/world_map_sync.dart';
import 'package:shadow_gates/ui/settings_panel.dart';

import '../tool/package_dev_bundle.dart';

const imagePath = 'content/assets/files/gate.png';
Uint8List encode(Object value) => utf8.encode(jsonEncode(value));

ContentSnapshot fixture(
  int revision, {
  bool invalidCatalog = false,
  bool badImage = false,
  Map<String, Uint8List> audio = const {},
}) {
  final image = badImage
      ? Uint8List(2)
      : File('assets/images/dungeon_gate.png').readAsBytesSync();
  final header = {'schemaVersion': 1, 'revision': revision};
  final files = {
    'content/maps/world.json': File('test/fixtures/engine/world.json')
        .readAsBytesSync(),
    imagePath: image,
    for (final clip in audio.entries)
      'content/assets/files/${clip.key}.wav': clip.value,
    'content/assets/manifest.json': encode({
      ...header,
      'assets': {
        for (final clip in audio.entries)
          'sfx.${clip.key}': {
            'file': 'content/assets/files/${clip.key}.wav',
            'bytes': clip.value.length,
            'sha256': sha256.convert(clip.value).toString(),
          },
        'prop.hub_portal': {
          'file': imagePath,
          'bytes': image.length,
          'sha256': sha256.convert(image).toString(),
          'scale': 1.3,
        },
      },
    }),
    'content/gameplay/catalog.json': encode({
      ...header,
      'gates': {
        'd': {'unlockLevel': invalidCatalog ? 'bad' : 14 + revision},
      },
    }),
    'content/gameplay/engine.json': encode({
      ...header,
      'skills': {
        'skill_slash': {'cooldown': 2.1},
      },
    }),
    'content/locale/strings.json': encode({
      ...header,
      'strings': {
        'app_title': {'en': 'Test $revision', 'ar': 'اختبار $revision'},
      },
    }),
  };
  final descriptor = ContentBundle.parse(
    jsonEncode({
      ...header,
      'bundleId': 'sample-$revision',
      'minBuildCode': 12,
      'channel': 'dev',
      'files': [
        for (final file in files.entries)
          {
            'path': file.key,
            'bytes': file.value.length,
            'sha256': sha256.convert(file.value).toString(),
          },
      ],
    }),
  );
  return ContentSnapshot(bundle: descriptor, files: files);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Directory source;
  late Directory output;
  late ContentSnapshot remote;
  final downloads = <String>[];
  bool offline = false;
  String? interrupted;
  const soundChannel = MethodChannel('shadow_gates/sfx');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final audio = {
    for (final clip in DevBundleAudio.clips)
      clip: File('assets/sfx/$clip.wav').readAsBytesSync(),
  };

  void writeSource(ContentSnapshot value) {
    for (final file in value.files.entries) {
      File('${source.path}/${file.key}')
        ..createSync(recursive: true)
        ..writeAsBytesSync(file.value);
    }
  }

  ContentBundle pack(int revision, {int minBuild = 12}) =>
      packageDevBundle(source, output, revision: revision, minBuild: minBuild);

  Future<WorldMapSync> open() => DevBundleSync.open(
    directory: directory,
    appBuildCode: 12,
    download: (url, limit) async {
      if (offline) throw const SocketException('Offline');
      expect(url.host, 'raw.githubusercontent.com');
      if (url.path == '/Taedj/Shadow-Gates/main/channels/dev.json') {
        return encode(remote.bundle.toJson());
      }
      final prefix =
          '/Taedj/Shadow-Gates/main/bundles/${remote.bundle.bundleId}/';
      expect(url.path, startsWith(prefix));
      final path = url.path.substring(prefix.length);
      downloads.add(path);
      if (path == interrupted) throw const SocketException('Interrupted');
      expect(limit, remote.files[path]!.length);
      return remote.files[path]!;
    },
  );

  setUp(() {
    directory = Directory.systemTemp.createTempSync('sg-dev-bundle-');
    source = Directory('${directory.path}/source');
    output = Directory('${directory.path}/delivery');
    remote = fixture(1);
    downloads.clear();
    offline = false;
    interrupted = null;
    SaveStore.resetForTesting();
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(soundChannel, null);
    WorldArtAssets.clearOverrides();
    AppLocale.clearOverrides();
    GameCatalog.clear();
    EngineConfig.clear();
    SaveStore.resetForTesting();
    directory.deleteSync(recursive: true);
  });

  test('private patrol bundle supports scout and free-roam clears offline', () async {
    final draft = Directory('test/fixtures/solo_campaign');
    ContentBundle package(int build) =>
        packageDevBundle(draft, output, revision: 1, minBuild: build);
    expect(() => package(16), throwsFormatException);
    expect(() => package(17), throwsFormatException);
    final staged = package(18);
    messenger.setMockMethodCallHandler(soundChannel, (_) async => null);
    Future<WorldMapSync> launch(int build) => DevBundleSync.open(
      directory: Directory('${directory.path}/patrol-cache'),
      appBuildCode: build,
      download: (uri, _) async {
        if (offline) throw const SocketException('Offline');
        final path = uri.pathSegments.skip(3).join('/');
        return File('${output.path}/$path').readAsBytes();
      },
    );

    final legacy = await launch(17);
    await legacy.refresh();
    expect(legacy.queuedBundleRevision, isNull);
    final fresh = await launch(18);
    await fresh.refresh();
    expect(fresh.queuedBundleRevision, staged.revision);
    expect(EngineConfig.active, isNull);
    offline = true;
    final active = await launch(18);
    await active.refresh();
    expect(active.activeBundleRevision, staged.revision);
    expect(EngineConfig.active!.towerBandAt(30)!.gold, 600);
    expect(EngineConfig.active!.dungeons[GateRank.red]!.mapId, 'abyss_fracture');
    final quest = EngineConfig.active!.quests.singleWhere((q) => q.id == 'studio.patrol_report');
    expect(quest.gateRank, GateRank.e);
    final claim = GameCommand(type: CommandType.claimQuestReward, questId: quest.id);
    for (final talkToScout in [false, true]) {
      var sim = GameSimulation()..applyMapPatch(active.latest!);
      bool survivorVisible() => sim.visibleNpcs.any((n) => n.npc.prefab.id == 'patrol.survivor');
      expect(survivorVisible(), isFalse);
      sim.enterGate(GateRank.e);
      expect(sim.phase, GamePhase.hub);
      if (talkToScout) {
        sim.playerX = -3;
        sim.playerY = -4;
        sim.tick(0.05);
        expect(sim.activeStoryTitle, isNotNull);
        sim.dismissStory();
        sim.playerX = 0;
      }
      void walkUntil(bool Function() arrived) {
        sim.applyCommand(const GameCommand(type: CommandType.move, dy: -1, dx: 0));
        for (var i = 0; i < 300 && !arrived(); i++) {
          sim.tick(0.05);
        }
        expect(arrived(), isTrue);
      }

      walkUntil(() => sim.nearbyTravelDoor != null);
      sim.applyCommand(GameCommand(
        type: CommandType.travelDoor,
        doorId: sim.nearbyTravelDoor!.id,
      ));
      expect(sim.overworldRegionId, 'wilderness_north');
      walkUntil(() => sim.nearbyEntrance != null);
      expect(sim.seenStoryIds.contains('npc.patrol.scout'), talkToScout);
      sim.applyCommand(const GameCommand(type: CommandType.move));
      sim.enterGate(GateRank.e);
      expect(sim.phase, GamePhase.hub);
      void clearCamp() {
        sim.playerX = 10;
        sim.playerY = 22;
        sim.autoBattleEnabled = true;
        sim.tick(0.05);
        expect(sim.activeCampId, 'bell_camp');
        for (var i = 0; i < 1800 && sim.activeCampId != null; i++) {
          sim.tick(0.05);
        }
        expect(sim.seenStoryIds, contains('camp.bell_camp'));
      }
      if (talkToScout) {
        clearCamp();
        sim.playerX = 0;
        sim.playerY = 14;
      }
      final returnPoint = (sim.playerX, sim.playerY);
      sim.applyCommand(GameCommand(
        type: CommandType.enterGate,
        doorId: sim.nearbyEntrance!.id,
        gateRank: GateRank.e,
      ));
      expect(sim.playArea, PlayArea.gate);
      expect(sim.sceneMap.id, 'ridge_hollow');
      expect(sim.enemies, isEmpty);
      expect(sim.questProgress(quest), 0);
      void approach(String id) {
        final p = sim.sceneMap.spawnPoints[id]!;
        for (var i = 0; i < 300 && sim.inMappedGate; i++) {
          final dx = p.x - sim.playerX, dy = p.y - sim.playerY;
          if (dx * dx + dy * dy < 0.09 || sim.enemies.isNotEmpty) break;
          sim.applyCommand(GameCommand(type: CommandType.move, dx: dx, dy: dy));
          sim.tick(0.05);
        }
        sim.applyCommand(const GameCommand(type: CommandType.move));
      }
      void fight(String id) {
        approach(id);
        expect(sim.enemies, isNotEmpty, reason: id);
        if (id == 'collapsed_tunnel') expect(sim.enemies.first.maxHp, 45);
        if (id == 'warchief') expect(sim.activeBoss, isNotNull);
        for (var i = 0; i < 1600 && sim.enemies.isNotEmpty; i++) {
          sim.tick(0.05);
        }
        expect(sim.phase, GamePhase.inDungeon, reason: id);
        expect(sim.enemies, isEmpty, reason: id);
      }
      sim.autoBattleEnabled = true;
      fight('collapsed_tunnel');
      fight('guard_room');
      approach('firepit');
      if (talkToScout) {
        approach('flooded_store');
        expect(sim.routeRescue, isNull);
        approach('firepit');
      }
      final saved = sim.exportSaveJson();
      expect(jsonDecode(saved)['dungeonRun']['last'], 'firepit');
      sim = GameSimulation()..applyMapPatch(active.latest!);
      expect(sim.importSaveJson(saved), isTrue);
      expect((sim.playerX, sim.playerY), (0.0, -6.0));
      fight('warchief');
      expect(sim.questProgress(quest), 0);
      expect(sim.economy.totalGatesCleared, 0);
      final afterBoss = sim.exportSaveJson();
      sim = GameSimulation()..applyMapPatch(active.latest!);
      expect(sim.importSaveJson(afterBoss), isTrue);
      expect(sim.routeTarget, sim.sceneMap.spawnPoints['exit']);
      approach('exit');
      expect(sim.phase, GamePhase.hub);
      expect(sim.seenStoryIds.contains('rescue.ridge_hollow'), talkToScout);
      expect(sim.economy.totalGatesCleared, 1);
      expect(sim.questProgress(quest), 1);
      sim.dismissStory();
      expect(sim.playArea, PlayArea.overworld);
      expect((sim.playerX, sim.playerY), returnPoint);
      final gold = sim.economy.gold;
      sim.applyCommand(claim);
      expect(sim.economy.gold, gold + 12);
      sim.applyCommand(const GameCommand(
        type: CommandType.craftGuaranteedGear,
        targetRarity: ItemRarity.epic,
        designId: 'patrol_blade',
      ));
      expect(sim.inventory.first.designId, 'patrol_blade');
      void reload() {
        final data = sim.exportSaveJson();
        sim = GameSimulation()..applyMapPatch(active.latest!);
        expect(sim.importSaveJson(data), isTrue);
        expect(sim.inMappedGate, isFalse);
      }
      sim.applyCommand(claim);
      expect(sim.economy.gold, gold);
      if (!talkToScout) clearCamp();
      sim.playerX = 0;
      sim.playerY = 46;
      sim.applyCommand(GameCommand(type: CommandType.travelDoor, doorId: sim.nearbyTravelDoor!.id));
      expect(sim.overworldRegionId, 'city_main');
      expect(survivorVisible(), talkToScout);
      reload();
      expect(sim.inventory.first.designId, 'patrol_blade');
      expect(survivorVisible(), talkToScout);
      void visitScout() {
        sim.playerX = -3;
        sim.playerY = -4;
        sim.tick(0.05);
      }
      visitScout();
      expect(sim.activeStoryTitle != null, !talkToScout);
      sim.dismissStory();
      sim.applyCommand(const GameCommand(
        type: CommandType.claimQuestReward, questId: 'studio.patrol_badge',
      ));
      sim.dismissStory();
      const report = 'studio.patrol_homecoming';
      final shards = sim.economy.shadowShards;
      sim.applyCommand(const GameCommand(type: CommandType.claimQuestReward, questId: report));
      expect(sim.claimedQuestIds, isNot(contains(report)));
      visitScout();
      final messageId = talkToScout ? 'patrol.rescued' : 'patrol.unanswered';
      final message = EngineConfig.active!.systemMessages.singleWhere((m) => m.id == messageId);
      expect(sim.activeStoryBody, AppLocale.isAr ? message.bodyAr : message.bodyEn);
      expect(sim.claimedQuestIds, contains(report));
      expect(sim.economy.shadowShards, shards + 1);
      reload();
      visitScout();
      sim.applyCommand(claim);
      expect(sim.activeStoryTitle, isNull);
      expect(sim.economy.shadowShards, shards + 1);
      expect(sim.economy.totalGatesCleared, 1);
    }
  });

  test(
    'packaged A to B to A works through the runtime and offline cache',
    () async {
      Map clips = {};
      messenger.setMockMethodCallHandler(soundChannel, (call) async {
        expect(call.method, 'loadBundle');
        if (call.arguments['activate']) clips = call.arguments['clips'];
        return null;
      });
      final index = File('${output.path}/channels/dev.json');
      Future<WorldMapSync> launch() => DevBundleSync.open(
        directory: Directory('${directory.path}/cache'),
        appBuildCode: 12,
        download: (uri, _) async =>
            File('${output.path}/${uri.pathSegments.skip(3).join('/')}')
                .readAsBytes(),
      );

      writeSource(fixture(1, audio: audio));
      final a = pack(1);
      final descriptorA = index.readAsStringSync();
      expect(pack(1).bundleId, a.bundleId);
      expect(index.readAsStringSync(), descriptorA);
      final fresh = await launch();
      await fresh.refresh();
      expect(fresh.queuedBundleRevision, 1);
      expect(clips, isEmpty);
      final first = await launch();
      expect(clips, audio);
      expect(first.activeBundleRevision, 1);
      expect(GateRank.d.unlockLevel, 15);
      writeSource(fixture(2));
      expect(() => pack(1), throwsFormatException);
      expect(index.readAsStringSync(), descriptorA);
      final b = pack(2);
      expect(b.bundleId, isNot(a.bundleId));
      await first.refresh();
      expect(first.queuedBundleRevision, 2);
      expect(clips, audio);
      expect(GateRank.d.unlockLevel, 15);
      final second = await launch();
      expect(clips, isEmpty);
      expect(second.activeBundleRevision, 2);
      expect(GateRank.d.unlockLevel, 16);
      writeSource(fixture(1, audio: audio));
      expect(() => pack(1), throwsFormatException);
      expect(pack(3).bundleId, a.bundleId);
      await second.refresh();
      expect(second.queuedBundleRevision, 3);
      expect(clips, isEmpty);
      expect(GateRank.d.unlockLevel, 16);
      expect((await launch()).activeBundleRevision, 3);
      expect(clips, audio);
      expect(GateRank.d.unlockLevel, 15);
    },
  );

  test(
    'WAV validation rejects invalid slots, broken framing and decoded overflow',
    () {
      writeSource(remote);
      pack(1);
      final valid = audio['slash']!;
      final truncated = Uint8List.sublistView(valid, 0, valid.length - 2);
      final badFrame = Uint8List.fromList(valid)..[32] = 3;
      final tooLong = Uint8List(44 + 1024 * 1024 + 2)..setRange(0, 44, valid);
      ByteData.sublistView(tooLong)
        ..setUint32(4, tooLong.length - 8, Endian.little)
        ..setUint32(40, tooLong.length - 44, Endian.little);
      for (final clips in [
        {'unknown': valid},
        {'slash': truncated},
        {'crit': badFrame},
        {'arise': tooLong},
      ]) {
        writeSource(fixture(2, audio: clips));
        expect(() => pack(2), throwsFormatException);
      }
      final index = File('${output.path}/channels/dev.json');
      expect(ContentBundle.parse(index.readAsStringSync()).revision, 1);
    },
  );

  test('failed WAV updates preserve the active set and offline fallback', () async {
    final original = {'slash': audio['slash']!};
    final replacement = {'slash': audio['crit']!, 'dash': audio['dash']!};
    Map playing = {};
    var probes = 0;
    var failProbe = false;
    var failStartup = false;
    messenger.setMockMethodCallHandler(soundChannel, (call) async {
      expect(call.method, 'loadBundle');
      final clips = call.arguments['clips'] as Map;
      if (call.arguments['activate']) {
        if (failStartup && clips.containsKey('dash')) {
          throw PlatformException(code: 'decode');
        }
        playing = clips;
      } else {
        probes++;
        if (failProbe) throw PlatformException(code: 'timeout');
      }
      return null;
    });
    remote = fixture(1, audio: original);
    final fresh = await open();
    await fresh.refresh();
    final session = await open();
    expect(playing, original);
    remote = fixture(2, audio: replacement);
    interrupted = 'content/assets/files/dash.wav';
    await session.refresh();
    expect(session.status, MapSyncStatus.failed);
    expect(probes, 1);
    expect(playing, original);
    interrupted = null;
    remote = fixture(2, audio: {'dash': Uint8List(128)});
    await session.refresh();
    expect(session.status, MapSyncStatus.failed);
    expect(probes, 1);
    remote = fixture(2, audio: replacement);
    failProbe = true;
    await session.refresh();
    expect(session.status, MapSyncStatus.failed);
    expect(session.queuedBundleRevision, isNull);
    expect((await open()).activeBundleRevision, 1);
    expect(playing, original);
    failProbe = false;
    await session.refresh();
    expect(session.queuedBundleRevision, 2);
    expect(playing, original);
    // A second refresh must preserve the slot that actually played on startup.
    remote = fixture(3, audio: replacement);
    await session.refresh();
    expect(session.queuedBundleRevision, 3);
    expect(playing, original);
    offline = true;
    failStartup = true;
    expect((await open()).activeBundleRevision, 1);
    expect(playing, original);
    expect(GateRank.d.unlockLevel, 15);
    failStartup = false;
    expect((await open()).activeBundleRevision, 3);
    expect(playing, replacement);
    expect(GateRank.d.unlockLevel, 17);
  });

  test('Windows and LF checkouts produce one Git-safe payload', () {
    writeSource(remote);
    final world = File('${source.path}/content/maps/world.json');
    final lf = '${world.readAsStringSync().trim()}\n';
    final crlf = lf.replaceAll('\n', '\r\n');
    world.writeAsStringSync(crlf);
    final a = pack(1);
    final payload = '${output.path}/bundles/${a.bundleId}';
    expect(world.readAsStringSync(), crlf);
    expect(File('$payload/content/maps/world.json').readAsStringSync(), lf);
    final attributes = File('$payload/.gitattributes');
    expect(attributes.readAsStringSync(), 'content/** -text\n');
    world.writeAsStringSync(lf);
    expect(pack(1).bundleId, a.bundleId);
    attributes.writeAsStringSync('content/** text\n');
    expect(() => pack(2), throwsFormatException);
    final index = File('${output.path}/channels/dev.json');
    expect(ContentBundle.parse(index.readAsStringSync()).revision, 1);
  });

  test(
    'invalid inputs and a changed immutable payload keep the current index',
    () {
      writeSource(remote);
      expect(() => pack(1, minBuild: 11), throwsFormatException);
      final a = pack(1);
      final index = File('${output.path}/channels/dev.json');
      final before = index.readAsStringSync();
      final image = File('${source.path}/$imagePath');
      image.deleteSync();
      expect(() => pack(2), throwsFormatException);
      image.writeAsBytesSync(Uint8List(remote.files[imagePath]!.length));
      expect(() => pack(2), throwsFormatException);
      image.writeAsBytesSync(remote.files[imagePath]!);
      final immutable = File('${output.path}/bundles/${a.bundleId}/$imagePath');
      immutable.writeAsBytesSync([0, 1]);
      expect(() => pack(2), throwsFormatException);
      expect(index.readAsStringSync(), before);
      expect(immutable.readAsBytesSync(), [0, 1]);
    },
  );

  test(
    'all five feeds activate on offline restart and later updates stay queued',
    () async {
      final fresh = await open();
      await fresh.refresh();
      expect(fresh.status, MapSyncStatus.current);
      expect(fresh.queuedBundleRevision, 1);
      expect(fresh.latest, isNull);
      expect(fresh.activeBundleReport, isNull);
      expect(GameCatalog.active, isNull);
      offline = true;
      final session = await open();
      await session.refresh();
      expect(session.status, MapSyncStatus.failed);
      final controller = GameController(worldSync: session);
      addTearDown(controller.dispose);
      expect(controller.sim.mapRevision, 13);
      expect(GateRank.d.unlockLevel, 15);
      expect(EngineConfig.active!.skillFor(SkillId.slash)!.cooldown, 2.1);
      expect(AppLocale.t('app_title'), AppLocale.isAr ? 'اختبار 1' : 'Test 1');
      expect(WorldArtAssets.dungeonGate, isNotNull);
      expect(WorldArtAssets.transformFor('prop.hub_portal').scale, 1.3);
      offline = false;
      downloads.clear();
      remote = fixture(2);
      await session.refresh();
      expect(downloads, isNot(contains(imagePath)));
      expect(session.activeBundleRevision, 1);
      expect(session.activeManifestRevision, 1);
      expect(jsonDecode(session.activeBundleReport!), {
        'report': 'sg-dev-v1',
        'buildCode': 12,
        'bundleId': 'sample-1',
        'revision': 1,
        'worldRevision': 13,
        'manifestRevision': 1,
      });
      expect(session.queuedBundleRevision, 2);
      expect(GateRank.d.unlockLevel, 15);
      final restarted = await open();
      expect(restarted.activeBundleRevision, 2);
      expect(restarted.activeManifestRevision, 2);
      expect(jsonDecode(restarted.activeBundleReport!)['bundleId'], 'sample-2');
      expect(GateRank.d.unlockLevel, 16);
    },
  );

  test(
    'invalid images or documents cannot replace a usable revision',
    () async {
      final sync = await open();
      await sync.refresh();
      remote = fixture(2, badImage: true);
      await sync.refresh();
      expect(sync.status, MapSyncStatus.failed);
      expect((await open()).activeBundleRevision, 1);
      remote = fixture(2, invalidCatalog: true);
      await sync.refresh();
      expect(sync.status, MapSyncStatus.failed);
      // An older runtime might have persisted semantically invalid bytes.
      final disk = await ContentSnapshotStore.open(directory, appBuildCode: 12);
      await disk.persist(remote);
      expect((await open()).activeBundleRevision, 1);
      expect(GateRank.d.unlockLevel, 15);
    },
  );

  for (final lang in AppLanguage.values) {
    for (final size in [const Size(844, 390), const Size(1280, 720)]) {
      testWidgets('bundle Settings at $size in $lang', (tester) async {
        final original = AppLocale.current.value;
        AppLocale.setLanguage(lang);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        const report = '{"report":"sg-dev-v1","revision":1}';
        String? copied;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'];
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        final sync = WorldMapSync.pinned(
          world: WorldMapPatch.parsePublished(
            utf8.decode(remote.files['content/maps/world.json']!),
          ),
          activeBundleRevision: 1,
          activeManifestRevision: 1,
          activeBundleReport: report,
          checkBundle: () async => 2,
        );
        final controller = GameController(worldSync: sync);
        addTearDown(() {
          tester.view.resetDevicePixelRatio();
          tester.view.resetPhysicalSize();
          AppLocale.setLanguage(original);
          controller.dispose();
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
        await tester.tap(find.byTooltip(AppLocale.t('bundle_refresh')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppLocale.t('bundle_active', {'bundle': '1', 'map': '13'})),
          findsOneWidget,
        );
        expect(
          find.text(
            '${AppLocale.t('bundle_assets', {'revision': '1'})} • '
            '${AppLocale.t('world_next', {'revision': '2'})}',
          ),
          findsOneWidget,
        );
        expect(find.byTooltip(AppLocale.t('world_apply')), findsNothing);
        final copy = find.byTooltip(AppLocale.t('bundle_copy'));
        await tester.tap(copy);
        await tester.pumpAndSettle();
        expect(copied, report);
        controller.applyMapPatch(sync.latest);
        await tester.pumpAndSettle();
        expect(copy, findsNothing);
        controller.applyMapPatch(null);
        await tester.pumpAndSettle();
        expect(copy, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
