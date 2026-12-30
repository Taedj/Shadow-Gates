import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel, PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/asset_manifest.dart';
import 'package:shadow_gates/core/models/entity.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/shadow_unit.dart';
import 'package:shadow_gates/core/models/world_map.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/models/world_object.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/asset_sync.dart';
import 'package:shadow_gates/engine/dungeon_painter.dart';
import 'package:shadow_gates/engine/iso_projection.dart';
import 'package:shadow_gates/engine/overworld_renderer.dart';
import 'package:shadow_gates/engine/procedural_rig.dart';
import 'package:shadow_gates/engine/world_art_assets.dart';

Future<ui.Image> _makeTestImage([int color = 0xFF38BDF8]) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 2, 2),
    ui.Paint()..color = ui.Color(color),
  );
  return recorder.endRecording().toImage(2, 2);
}

void main() {
  tearDown(() {
    WorldArtAssets.clearOverrides();
    WorldArtAssets.debugSetBundled(city: null, gate: null);
  });

  test('standard assets survive an interrupted replacement, offline reopen, retry and corruption', () async {
    final directory = await Directory.systemTemp.createTemp('sg-media-');
    addTearDown(() => directory.delete(recursive: true));
    final requests = <String>[];
    final files = {
      for (final name in ['a', 'b', 'c', 'd'])
        '$name.png': Uint8List.fromList(utf8.encode(name)),
    };
    String manifest(int revision, String tree, String rock) => jsonEncode({
      'schemaVersion': 1, 'revision': revision,
      'assets': {
        for (final pair in {'prop.tree': tree, 'prop.rock': rock}.entries)
          pair.key: {'file': pair.value, 'bytes': 1,
            'sha256': sha256.convert(files[pair.value]!).toString()},
      },
    });
    final first = manifest(1, 'a.png', 'b.png');
    final second = manifest(2, 'c.png', 'd.png');
    var remote = first;
    var disconnected = false;
    var storageFull = false;
    String? saved;
    AssetSync open() => AssetSync(
      mediaDirectory: directory,
      cachedManifest: saved,
      persistManifest: (raw) async {
        if (storageFull) throw const FileSystemException('full');
        saved = raw;
      },
      fetchText: (_) async => remote,
      fetchBytes: (uri, _) async {
        final name = uri.pathSegments.last;
        requests.add(name);
        if (disconnected) throw const SocketException('offline');
        if (name == 'c.png') disconnected = true;
        return files[name]!;
      },
      decodeImage: (_) => _makeTestImage(),
    );
    var sync = open();
    await sync.refresh();
    expect(saved, first);
    final tree = WorldArtAssets.resolve('prop.tree');
    expect(tree, isNotNull);
    remote = second;
    await sync.refresh();
    expect(sync.status, AssetSyncStatus.failed);
    expect(WorldArtAssets.resolve('prop.tree'), same(tree));
    expect(saved, first);
    WorldArtAssets.clearOverrides();
    sync = open();
    requests.clear();
    await sync.restoreMedia();
    expect(sync.loadedOverrides, 2);
    expect(requests, isEmpty);
    expect(WorldArtAssets.resolve('prop.rock'), isNotNull);
    disconnected = false;
    storageFull = true;
    await sync.refresh();
    expect(sync.status, AssetSyncStatus.failed);
    expect(requests, ['d.png']);
    expect(saved, first);
    storageFull = false;
    await sync.refresh();
    expect(saved, second);
    expect(requests, ['d.png']);
    expect(await directory.list().length, 2);
    final badFile = File('${directory.path}/${sha256.convert(files['d.png']!)}.media');
    await badFile.writeAsBytes(Uint8List(33));
    WorldArtAssets.clearOverrides();
    sync = open();
    await sync.restoreMedia();
    expect(sync.status, AssetSyncStatus.failed);
    expect(WorldArtAssets.resolve('prop.tree'), isNull);
    await sync.refresh();
    expect(sync.status, AssetSyncStatus.current);
    expect(requests, ['d.png', 'd.png']);
    remote = first;
    await sync.refresh();
    expect(sync.manifest?.revision, 2);
  });

  test('standard cue replacements roll back on native failure and retire on deletion', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('shadow_gates/sfx');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final directory = await Directory.systemTemp.createTemp('sg-cues-');
    addTearDown(() => directory.delete(recursive: true));
    final activations = <int>[];
    var reject = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'loadBundle');
      if (call.arguments['activate'] == true) {
        if (reject) throw PlatformException(code: 'decode');
        activations.add((call.arguments['clips'] as Map).length);
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var revision = 1;
    String? saved;
    final sync = AssetSync(
      mediaDirectory: directory,
      persistManifest: (raw) async => saved = raw,
      fetchText: (_) async => jsonEncode({'schemaVersion': 1, 'revision': revision,
        'assets': {if (revision == 1) 'sfx.slash': {'file': 'slash.wav', 'bytes': 128}}}),
      fetchBytes: (_, _) async => Uint8List(128),
    );
    await sync.refresh();
    final original = saved;
    expect(activations, [1]);
    revision++;
    reject = true;
    await sync.refresh();
    expect(saved, original);
    expect(sync.manifest?.revision, 1);
    reject = false;
    await sync.refresh();
    expect(activations, [1, 0]);
    expect(sync.manifest?.revision, 2);
  });

  test('AssetSync downloads manifest, registers image overrides, and persists revision', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('shadow_gates/sfx');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'loadOverride');
      expect(call.arguments['clip'], 'slash');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    String? saved;
    final fakeBytes = Uint8List.fromList([1, 2, 3, 4]);
    final fakeWav = Uint8List(128);
    final manifestJson = jsonEncode({
      'schemaVersion': 1,
      'revision': 2,
      'assets': {
        'prop.hub_portal': {
          'file': 'content/assets/files/prop.hub_portal.png',
          'bytes': fakeBytes.length,
          'anchorX': 0.5,
          'anchorY': 0.9,
          'scale': 1.0,
        },
        'sfx.slash': {
          'file': 'content/assets/files/sfx.slash.wav',
          'bytes': fakeWav.length,
        },
      },
    });

    final sync = AssetSync(
      persistManifest: (raw) async => saved = raw,
      fetchText: (_) async => manifestJson,
      fetchBytes: (uri, _) async =>
          uri.path.endsWith('.wav') ? fakeWav : fakeBytes,
      decodeImage: (_) => _makeTestImage(),
    );

    await sync.refresh();
    expect(sync.status, AssetSyncStatus.current);
    expect(sync.manifest?.revision, 2);
    expect(sync.loadedOverrides, 2);
    expect(saved, manifestJson);
    expect(WorldArtAssets.resolve('prop.hub_portal'), isNotNull);
    messenger.setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: 'decode'));
    await sync.refresh();
    expect(sync.status, AssetSyncStatus.failed);
    expect(sync.failureCount, 1);
    expect(sync.loadedOverrides, 1);
  });

  test('a same-size digest mismatch or undecodable file fails without replacing working art', () async {
    final previous = await _makeTestImage();
    WorldArtAssets.registerOverride('prop.tree', previous);
    final raw = jsonEncode({
      'schemaVersion': 1,
      'revision': 3,
      'assets': {
        'prop.tree': {'file': 'tree.png', 'bytes': 3, 'sha256': '0' * 64},
        'prop.rock': {'file': 'rock.png', 'bytes': 3},
      },
    });
    final sync = AssetSync(
      persistManifest: (_) async => fail('invalid update persisted'),
      fetchText: (_) async => raw,
      fetchBytes: (_, _) async => Uint8List.fromList([1, 2, 3]),
    );
    await sync.refresh().timeout(const Duration(seconds: 5));
    expect(sync.status, AssetSyncStatus.failed);
    expect(sync.failureCount, 2);
    expect(WorldArtAssets.resolve('prop.tree'), same(previous));
  });

  test('a complete refresh retires superseded strips and verifies the media digest', () async {
    WorldArtAssets.registerOverride('shadow.soldier.walk', await _makeTestImage());
    final raw = jsonEncode({
      'schemaVersion': 1,
      'revision': 2,
      'assets': {
        'shadow.soldier': {
          'file': 'sheet.png',
          'bytes': 3,
          'sha256': '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
        },
      },
    });
    final sync = AssetSync(
      persistManifest: (_) async {},
      fetchText: (_) async => raw,
      fetchBytes: (_, _) async => Uint8List.fromList([1, 2, 3]),
      decodeImage: (_) => _makeTestImage(),
    );
    await sync.refresh();
    expect(sync.status, AssetSyncStatus.current);
    expect(WorldArtAssets.resolve('shadow.soldier.walk'), isNull);
    expect(WorldArtAssets.resolve('shadow.soldier'), isNotNull);
  });

  test('sprite actors select mapped frames and keep overhead health bars', () async {
    const projection = IsoProjection(
      center: ui.Offset(60, 90), scale: 40, cameraX: 0, cameraY: 0,
    );
    final atlasRecorder = ui.PictureRecorder();
    final atlasCanvas = ui.Canvas(atlasRecorder);
    const colors = [0xffff0000, 0xff00ff00, 0xff0000ff, 0xffffffff];
    for (var i = 0; i < colors.length; i++) {
      atlasCanvas.drawRect(
        ui.Rect.fromLTWH(i * 32.0, 0, 32, 32),
        ui.Paint()..color = ui.Color(colors[i]),
      );
    }
    final atlas = await atlasRecorder.endRecording().toImage(128, 32);
    const sheet = SpriteSheetMeta(
      columns: 4, rows: 1, frameCount: 4,
      stateFrames: {
        'idle': [0], 'walk': [1], 'attack': [2], 'hit': [3],
        'walk_up': [2], 'walk_down': [3],
      },
    );
    WorldArtAssets.registerOverride('shadow.soldier', atlas, meta: sheet);
    WorldArtAssets.registerOverride('enemy.frostelf', atlas, meta: sheet);
    final unit = ShadowUnit(
      id: 'test', name: 'Test', sourceKind: EnemyKind.goblin, rank: GateRank.e,
      damage: 1, maxHp: 10, x: 0, y: 0,
    )..hp = 5;
    final enemy = EnemyEntity(
      id: 'test', kind: EnemyKind.frostElf, rank: GateRank.e,
      maxHp: 10, speed: 1, damage: 1, x: 0, y: 0,
    )..isMoving = true;
    Future<void> checkFrame(int color, {bool monster = false}) async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      if (monster) {
        ProceduralRig.drawEnemy(canvas, projection, enemy, 10);
      } else {
        ProceduralRig.drawShadowUnit(canvas, projection, unit, 10);
      }
      final image = await recorder.endRecording().toImage(120, 120);
      final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final rgb = pixels.getUint32((75 * 120 + 60) * 4) >> 8;
      expect(rgb, color & 0xffffff);
      final barY = monster ? 31 : 34;
      expect(pixels.getUint8((barY * 120 + 55) * 4 + 3), greaterThan(150));
      image.dispose();
    }
    await checkFrame(colors[0]);
    unit.isMoving = true;
    await checkFrame(colors[1]);
    unit.attackCooldown = unit.archetype.attackCooldown;
    await checkFrame(colors[2]);
    unit.flashTimer = 0.14;
    await checkFrame(colors[3]);
    await checkFrame(colors[1], monster: true);
    enemy.facingX = 0;
    enemy.facingY = -1;
    await checkFrame(colors[2], monster: true);
    unit.flashTimer = 0;
    unit.attackCooldown = 0;
    unit.facingX = 0;
    unit.facingY = 1;
    await checkFrame(colors[3]);
    atlas.dispose();
  });

  test('AssetSync rejects mismatched byte sizes and keeps previous state', () async {
    final manifestJson = jsonEncode({
      'schemaVersion': 1,
      'revision': 5,
      'assets': {
        'world.city_main.bg': {
          'file': 'content/assets/files/world.city_main.bg.png',
          'bytes': 999,
        },
      },
    });

    final sync = AssetSync(
      persistManifest: (_) async => fail('Should not persist failed update'),
      fetchText: (_) async => manifestJson,
      fetchBytes: (_, _) async => Uint8List.fromList([1, 2, 3]),
      decodeImage: (_) => _makeTestImage(),
    );

    await sync.refresh();
    expect(sync.status, AssetSyncStatus.failed);
    expect(sync.manifest, isNull);
  });

  test('AssetSync keeps loading later assets when one entry fails', () async {
    String? saved;
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final manifestJson = jsonEncode({
      'schemaVersion': 1,
      'revision': 2,
      'assets': {
        'char.hunter.novice': {
          'file': 'content/assets/files/char.hunter.novice.png',
          'bytes': 999,
        },
        'prop.hub_portal': {
          'file': 'content/assets/files/prop.hub_portal.png',
          'bytes': bytes.length,
          'anchorX': 0.4,
          'anchorY': 0.8,
          'scale': 1.5,
        },
        'world.city_main.bg': {
          'file': 'content/assets/files/world.city_main.bg.png',
          'bytes': bytes.length,
        },
      },
    });
    final sync = AssetSync(
      persistManifest: (raw) async => saved = raw,
      fetchText: (_) async => manifestJson,
      fetchBytes: (uri, _) async => bytes,
      decodeImage: (_) => _makeTestImage(),
    );

    await sync.refresh();
    expect(sync.status, AssetSyncStatus.failed);
    expect(sync.failureCount, 1);
    expect(sync.loadedOverrides, 2);
    expect(sync.manifest, isNull);
    expect(saved, isNull);
    expect(WorldArtAssets.resolve('prop.hub_portal'), isNotNull);
    expect(WorldArtAssets.resolve('world.city_main.bg'), isNotNull);
    expect(
      WorldArtAssets.propTransformFor('prop.hub_portal', defaultAnchorY: 0.96)
          .anchorY,
      closeTo(0.8, 1e-6),
    );
    expect(
      WorldArtAssets.propTransformFor('prop.hub_portal', defaultAnchorY: 0.96)
          .scale,
      closeTo(1.5, 1e-6),
    );
  });

  test('WorldArtAssets keeps remote overrides over bundled art and clears safely', () async {
    final bundled = await _makeTestImage(0xFF0000FF);
    final remote = await _makeTestImage(0xFFFF0000);
    WorldArtAssets.debugSetBundled(city: bundled, gate: bundled);
    expect(WorldArtAssets.cityMainBg, same(bundled));
    expect(WorldArtAssets.resolve('world.city_main.bg'), same(bundled));
    expect(WorldArtAssets.dungeonGate, same(bundled));

    WorldArtAssets.registerOverride(
      'world.city_main.bg',
      remote,
      scale: 1.4,
      anchorX: 0.3,
      anchorY: 0.7,
    );
    WorldArtAssets.registerOverride(
      'prop.hub_portal',
      remote,
      scale: 1.2,
      anchorX: 0.5,
      anchorY: 0.8,
    );
    expect(WorldArtAssets.cityMainBg, same(remote));
    expect(WorldArtAssets.resolve('world.city_main.bg'), same(remote));
    expect(WorldArtAssets.dungeonGate, same(remote));
    expect(WorldArtAssets.resolve('prop.hub_portal'), same(remote));

    // A bundled load completing afterwards must not clobber the override.
    WorldArtAssets.debugSetBundled(city: bundled, gate: bundled);
    expect(WorldArtAssets.cityMainBg, same(remote));
    expect(WorldArtAssets.resolve('world.city_main.bg'), same(remote));
    expect(WorldArtAssets.dungeonGate, same(remote));

    expect(
      WorldArtAssets.propTransformFor('unregistered.prop').anchorY,
      closeTo(0.9, 1e-6),
    );
    expect(
      WorldArtAssets.propTransformFor(
        'unregistered.portal',
        defaultAnchorY: 0.96,
      ).anchorY,
      closeTo(0.96, 1e-6),
    );

    WorldArtAssets.clearOverrides();
    expect(WorldArtAssets.cityMainBg, same(bundled));
    expect(WorldArtAssets.resolve('world.city_main.bg'), same(bundled));
    expect(WorldArtAssets.dungeonGate, same(bundled));
    expect(WorldArtAssets.resolve('prop.hub_portal'), same(bundled));
    expect(WorldArtAssets.transformFor('world.city_main.bg').anchorY, 0.85);
  });

  test('custom map uses its own published background and drops the removed override', () async {
    final patch = WorldMapPatch.parsePublished(
      File('test/fixtures/engine/three_maps.json').readAsStringSync(),
    );
    final map = patch.maps['shadow_forest']!;
    const key = 'world.shadow_forest.bg';
    final manifest = {
      'schemaVersion': 1,
      'revision': 54,
      'builderCategories': [
        {'id': 'forest', 'name': 'Forest'},
      ],
      'builderPreviews': {
        'library.audio.birds': {'file': 'content/assets/files/birds.wav', 'bytes': 128},
      },
      'assets': {
        key: {
          'file': 'content/assets/files/forest.png',
          'bytes': 1,
          'builderName': 'Forest at night',
          'builderCategory': 'forest',
        },
      },
    };
    final requests = <String>[];
    final sync = AssetSync(
      persistManifest: (_) async {},
      fetchText: (_) async => jsonEncode(manifest),
      fetchBytes: (uri, _) async {
        requests.add(uri.pathSegments.last);
        return Uint8List(1);
      },
      decodeImage: (_) => _makeTestImage(0xFFFF0000),
    );
    await sync.refresh();
    expect(sync.status, AssetSyncStatus.current);
    expect(requests, ['forest.png']);
    final recorder = ui.PictureRecorder();
    OverworldRenderer().paintGround(
      ui.Canvas(recorder),
      const ui.Size(100, 100),
      IsoProjection(
        center: const ui.Offset(50, 50),
        scale: 2,
        cameraX: map.centerX,
        cameraY: map.centerY,
      ),
      map.id,
      map: map,
    );
    final image = await recorder.endRecording().toImage(100, 100);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(data!.getUint8((50 * 100 + 50) * 4), greaterThan(240));
    image.dispose();
    manifest['revision'] = 55;
    manifest['assets'] = {};
    await sync.refresh();
    expect(sync.status, AssetSyncStatus.current);
    expect(WorldArtAssets.resolve(key), isNull);
    expect(requests, ['forest.png']);
  });

  test('painted city ground uses the remote background before bundled art', () async {
    final bundled = await _makeTestImage(0xFF0000FF);
    final remote = await _makeTestImage(0xFFFF0000);
    WorldArtAssets.debugSetBundled(city: bundled, gate: bundled);
    WorldArtAssets.registerOverride('world.city_main.bg', remote);
    final recorder = ui.PictureRecorder();
    const size = ui.Size(100, 100);
    const projection = IsoProjection(
      center: ui.Offset(50, 50),
      scale: 2,
      cameraX: 0,
      cameraY: 0,
    );
    OverworldRenderer().paintGround(
      ui.Canvas(recorder),
      size,
      projection,
      'city_main',
      map: worldMaps['city_main']!,
    );
    final image = await recorder.endRecording().toImage(100, 100);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final center = (50 * 100 + 50) * 4;
    expect(data!.getUint8(center), greaterThan(200));
    expect(data.getUint8(center + 2), lessThan(60));
  });

  test('hub painter draws an unchanged city prop when a prop image is attached', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final background = await _makeTestImage(0xFF000000);
    final prop = await _makeTestImage(0xFFFF00FF);
    WorldArtAssets.registerOverride('world.city_main.bg', background);
    WorldArtAssets.registerOverride('prop.stone_fountain', prop);
    final sim = GameSimulation();
    final repaint = ValueNotifier<int>(0);
    final painter = DungeonPainter(
      sim,
      readCamera: () => (
        x: 0,
        y: 0,
        zoom: 1,
        baseScale: 26,
        viewportWidth: 844,
        viewportHeight: 390,
      ),
      repaintListenable: repaint,
    );
    const size = ui.Size(844, 390);
    final recorder = ui.PictureRecorder();
    painter.paint(ui.Canvas(recorder), size);
    painter.dispose();
    repaint.dispose();
    final image = await recorder.endRecording().toImage(844, 390);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    var found = false;
    for (var i = 0; i < data!.lengthInBytes; i += 4) {
      if (data.getUint8(i) > 120 &&
          data.getUint8(i + 1) < 80 &&
          data.getUint8(i + 2) > 120) {
        found = true;
        break;
      }
    }
    expect(found, isTrue);
    expect(sim.overworldMap.terrain, 'city');
    expect(GateRank.values, isNotEmpty);
  });

  test('a rotated prop stays visible when only its anchored image reaches the camera', () async {
    const tree = WorldObject(
      id: 'city_main_prop_1',
      regionId: 'city_main',
      kind: WorldObjectKind.tree,
      x: 6,
      y: 2,
      radius: 1.5,
      height: 3,
      scale: 2,
      rotation: -90,
      variant: '',
    );
    const projection = IsoProjection(
      center: ui.Offset(50, 50),
      scale: 10,
      cameraX: -5,
      cameraY: 2,
    );
    const size = ui.Size(100, 100);
    final renderer = OverworldRenderer();
    // Exercise the large map index with an image reaching across a cell
    // boundary. Replacing art must invalidate the cached cell extent.
    final objects = [
      tree,
      for (var i = 0; i < 96; i++)
        WorldObject(id: 'far_$i', regionId: 'city_main', kind: WorldObjectKind.rock,
            x: 32 + i.toDouble(), y: 0, radius: 1, height: 1, scale: 1, variant: ''),
    ];
    Iterable<WorldObject> visible() => renderer.visibleProps(
      size,
      projection,
      'city_main',
      objects: objects,
      map: worldMaps['city_main'],
    );
    expect(projection.project(tree.x, tree.y), const ui.Offset(160, 50));
    final source = ui.PictureRecorder();
    ui.Canvas(source).drawColor(const ui.Color(0xFFFF00FF), ui.BlendMode.src);
    final art = await source.endRecording().toImage(4, 2);
    WorldArtAssets.registerOverride('prop.city_main_prop_1', art, anchorY: 0);
    expect(visible(), isEmpty);
    WorldArtAssets.registerOverride(
      'prop.city_main_prop_1',
      art,
      scale: 1.5,
      anchorX: 0.25,
      anchorY: 0.75,
    );
    final recorder = ui.PictureRecorder();
    renderer.paintProp(ui.Canvas(recorder), projection, visible().single);
    final result = await recorder.endRecording().toImage(100, 100);
    final pixels = await result.toByteData(format: ui.ImageByteFormat.rawRgba);
    // Local rect (-49.5, -74.25, 198, 99) rotates to a left edge at 85.75.
    expect(pixels!.getUint32((50 * 100 + 94) * 4), 0xFF00FFFF);
    expect(pixels.getUint32((50 * 100 + 80) * 4), 0);
    WorldArtAssets.registerOverride('prop.city_main_prop_1', art, anchorY: 0);
    expect(visible(), isEmpty);
  });

  test('the wilderness gate rotates around its base without a custom image', () async {
    const gate = WorldObject(
      id: 'wilderness_north_south_gate',
      regionId: 'wilderness_north',
      kind: WorldObjectKind.gateArch,
      x: -32.4,
      y: 35.9,
      radius: 8,
      height: 10,
      scale: 4,
      rotation: -90,
      variant: 'south_exit',
    );
    const projection = IsoProjection(
      center: ui.Offset(50, 50),
      scale: 10,
      cameraX: -72.2,
      cameraY: 35.9,
    );
    final renderer = OverworldRenderer();
    final visible = renderer.visibleProps(
      const ui.Size(100, 100),
      projection,
      'wilderness_north',
      objects: const [gate],
      map: worldMaps['wilderness_north'],
    );
    final recorder = ui.PictureRecorder();
    renderer.paintProp(ui.Canvas(recorder), projection, visible.single);
    final result = await recorder.endRecording().toImage(100, 100);
    final pixels = await result.toByteData(format: ui.ImageByteFormat.rawRgba);
    // The rotated lintel starts at x=448 - 10 * 4 * 10 * 0.9 = 88.
    // Sample its straight edge above the central circular ornament.
    expect(pixels!.getUint8((15 * 100 + 94) * 4 + 3), 255);
    expect(pixels.getUint8((15 * 100 + 80) * 4 + 3), 0);
  });

  test('portal culling uses gate width and ignores generic arches', () async {
    const portal = WorldObject(
      id: 'city_main_gate_portal',
      regionId: 'city_main',
      kind: WorldObjectKind.gateArch,
      x: 12,
      y: 0,
      radius: 2.5,
      height: 6,
      scale: 1,
      variant: 'hub_portal',
    );
    const projection = IsoProjection(
      center: ui.Offset(50, 50),
      scale: 10,
      cameraX: 0,
      cameraY: 0,
    );
    Iterable<WorldObject> visible() => OverworldRenderer().visibleProps(
      const ui.Size(100, 100),
      projection,
      'city_main',
      objects: const [portal],
    );
    final art = await _makeTestImage();
    WorldArtAssets.registerOverride('prop.gatearch', art, scale: 4);
    expect(visible(), isEmpty);
    WorldArtAssets.registerOverride('prop.hub_portal', art, scale: 2, anchorX: 0.9);
    expect(visible().single, portal);
  });

  test('WorldArtAssets.frameRect slices sprite sheets accurately (loop & clamp)', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 400, 200),
      ui.Paint()..color = const ui.Color(0xFF38BDF8),
    );
    final sheet = await recorder.endRecording().toImage(400, 200);
    const metaLoop = SpriteSheetMeta(
      columns: 4,
      rows: 2,
      frameCount: 6,
      fps: 10,
      loop: true,
    );
    // At t = 0.0 -> frame 0 (0, 0, 100, 100)
    expect(
      WorldArtAssets.frameRect(sheet, metaLoop, 0.0),
      const ui.Rect.fromLTWH(0, 0, 100, 100),
    );
    // At t = 0.45 -> frame 4 -> row 1, col 0 (0, 100, 100, 100)
    expect(
      WorldArtAssets.frameRect(sheet, metaLoop, 0.45),
      const ui.Rect.fromLTWH(0, 100, 100, 100),
    );
    // Looping at t = 0.6 -> frame 6 % 6 = 0
    expect(
      WorldArtAssets.frameRect(sheet, metaLoop, 0.6),
      const ui.Rect.fromLTWH(0, 0, 100, 100),
    );

    const metaOnce = SpriteSheetMeta(
      columns: 4,
      rows: 2,
      frameCount: 6,
      fps: 10,
      loop: false,
    );
    // Clamped non-looping at t = 2.0 -> last frame 5 -> row 1, col 1
    expect(
      WorldArtAssets.frameRect(sheet, metaOnce, 2.0),
      const ui.Rect.fromLTWH(100, 100, 100, 100),
    );

    WorldArtAssets.registerOverride('enemy.goblin.walk', sheet, meta: metaLoop);
    expect(WorldArtAssets.metaFor('enemy.goblin.walk')?.frameCount, 6);
  });

  test('prop orientation projects all three axes around the ground point', () {
    const prop = WorldObject(
      id: 'example', regionId: 'city_main', kind: WorldObjectKind.tree,
      x: 0, y: 0, radius: 1, height: 2, scale: 1, variant: '',
      rotationX: 90, rotationY: 30, rotation: -90,
    );
    final matrix = IsoProjection.propOrientation(prop);
    // This is the same authored transform exercised by the Builder test.
    expect(matrix.entry(0, 0), closeTo(-0.366667, 1e-6));
    expect(matrix.entry(1, 0), closeTo(-0.866025, 1e-6));
    expect(matrix.entry(0, 1), closeTo(0.635085, 1e-6));
    expect(matrix.entry(1, 1), closeTo(-0.5, 1e-6));
    expect(matrix.entry(0, 3), 0);
    expect(matrix.entry(1, 3), 0);
  });

  test('actor facing paints front, back and side frames from the authored atlas', () async {
    const colors = [0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFF00];
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (var i = 0; i < colors.length; i++) {
      canvas.drawRect(
        ui.Rect.fromLTWH(i * 8.0, 0, 8, 8),
        ui.Paint()..color = ui.Color(colors[i]),
      );
    }
    final sheet = await recorder.endRecording().toImage(32, 8);
    const slot = 'char.hunter.novice';
    WorldArtAssets.registerOverride(
      slot,
      sheet,
      meta: SpriteSheetMeta.fromJson({
        'columns': 4,
        'stateFrames': {
          'walk_up': [0],
          'walk_down': [1],
          'walk_left': [2],
          'walk_right': [3],
        },
      }, slot),
    );
    final legacy = await _makeTestImage(0xFFFFFFFF);
    WorldArtAssets.registerOverride('$slot.walk', legacy);
    const directions = [(0.0, -1.0), (0.0, 1.0), (-1.0, 0.0), (1.0, 0.0)];
    for (var i = 0; i < directions.length; i++) {
      final (dx, dy) = directions[i];
      final picture = ui.PictureRecorder();
      ProceduralRig.drawHunter(
        ui.Canvas(picture),
        const IsoProjection(
          center: ui.Offset(32, 40), scale: 20, cameraX: 0, cameraY: 0,
        ),
        x: 0, y: 0, facingX: dx, facingY: dy,
        animPhase: 0, squash: 1, flash: 0,
        aura: AuraSkin.none, weaponRarity: ItemRarity.common,
        hunterClass: HunterClass.novice, time: 1, isMoving: true,
      );
      final image = await picture.endRecording().toImage(64, 64);
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final pixel = data.getUint32((30 * 64 + 32) * 4);
      expect(pixel, ((colors[i] & 0xffffff) << 8) | 0xff);
      image.dispose();
    }
    sheet.dispose();
    legacy.dispose();
  });

  test('WorldArtAssets stores live scale and anchor transforms per slot', () async {
    final img = await _makeTestImage();
    WorldArtAssets.registerOverride(
      'char.hunter.novice',
      img,
      scale: 1.65,
      anchorX: 0.48,
      anchorY: 0.92,
    );
    final tf = WorldArtAssets.transformFor('char.hunter.novice');
    expect(tf.scale, closeTo(1.65, 1e-6));
    expect(tf.anchorX, closeTo(0.48, 1e-6));
    expect(tf.anchorY, closeTo(0.92, 1e-6));
  });

  test('Master sprite-sheet stateFrames slices action rows from one image', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 400, 600),
      ui.Paint()..color = const ui.Color(0xFFA855F7),
    );
    final atlas = await recorder.endRecording().toImage(400, 600);
    const meta = SpriteSheetMeta(
      columns: 4,
      rows: 6,
      frameCount: 24,
      fps: 10,
      loop: true,
      stateFrames: {
        'idle': [0, 1, 2, 3],
        'attack': [8, 9, 10, 11],
        'death': [20, 21, 22, 23],
      },
    );
    // Attack frame 1 at t=0.1 -> cell index 9 -> row 2, col 1 -> (100, 200, 100, 100)
    expect(
      WorldArtAssets.frameRect(atlas, meta, 0.1, state: 'attack'),
      const ui.Rect.fromLTWH(100, 200, 100, 100),
    );
    // Death clamps on final cell 23 -> row 5, col 3 -> (300, 500, 100, 100)
    expect(
      WorldArtAssets.frameRect(atlas, meta, 5.0, state: 'death'),
      const ui.Rect.fromLTWH(300, 500, 100, 100),
    );
    // Roundtrip manifest JSON preserves stateFrames
    final raw = jsonEncode({
      'schemaVersion': 1,
      'revision': 7,
      'assets': {
        'char.hunter.novice': {
          'file': 'content/assets/files/char.hunter.novice.webp',
          'bytes': 12345,
          'spriteSheet': meta.toJson(),
        },
      },
    });
    final parsed = AssetManifest.parse(raw);
    expect(parsed['char.hunter.novice']?.spriteSheet?.stateFrames?['attack'], [8, 9, 10, 11]);
  });

  test('stateConfig overrides per-action fps/loop and fallbackStates resolves missing skill', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 400, 600),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    final atlas = await recorder.endRecording().toImage(400, 600);
    const meta = SpriteSheetMeta(
      columns: 4,
      rows: 6,
      frameCount: 24,
      fps: 10,
      loop: true,
      stateFrames: {
        'idle': [0, 1, 2, 3],
        'attack': [8, 9, 10, 11],
      },
      stateConfig: {
        'attack': StateAnimConfig(fps: 20, loop: true),
      },
    );
    // Custom skill_storm falls back to attack; at 20 FPS, t=0.25s -> frame 5 % 4 = 1 -> cell 9.
    expect(
      WorldArtAssets.frameRect(
        atlas,
        meta,
        0.25,
        state: 'skill_storm',
        fallbackStates: const ['attack', 'idle'],
      ),
      const ui.Rect.fromLTWH(100, 200, 100, 100),
    );
    final raw = jsonEncode({
      'schemaVersion': 1,
      'revision': 8,
      'assets': {
        'char.hunter.novice.armor_mythic': {
          'file': 'content/assets/files/char.hunter.novice.armor_mythic.webp',
          'bytes': 4096,
          'spriteSheet': meta.toJson(),
        },
      },
    });
    final parsed = AssetManifest.parse(raw);
    final cfg = parsed['char.hunter.novice.armor_mythic']?.spriteSheet?.stateConfig?['attack'];
    expect(cfg?.fps, 20);
    expect(cfg?.loop, isTrue);
  });
}
