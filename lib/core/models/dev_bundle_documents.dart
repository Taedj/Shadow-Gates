import 'dart:convert';
import 'dart:typed_data';

import '../i18n/locale_document.dart';
import 'asset_manifest.dart';
import 'content_bundle.dart';
import 'dev_bundle_audio.dart';
import 'engine_config.dart';
import 'game_catalog.dart';
import 'world_map_patch.dart';

/// Document and dependency rules shared by the dev packager and Android.
class DevBundleDocuments {
  DevBundleDocuments(String Function(String path) read, Set<String> paths)
    : world = _parseWorld(read(worldPath)),
      manifest = AssetManifest.parse(read(manifestPath)),
      catalog = paths.contains(catalogPath)
          ? GameCatalog.parse(read(catalogPath))
          : null,
      engine = paths.contains(enginePath)
          ? EngineConfig.parse(read(enginePath))
          : null,
      strings = paths.contains(localePath)
          ? LocaleDocument.parse(read(localePath)).strings
          : const {} {
    engine?.checkWorld(world.maps);
  }

  static const worldPath = 'content/maps/world.json';
  static const manifestPath = 'content/assets/manifest.json';
  static const catalogPath = 'content/gameplay/catalog.json';
  static const enginePath = 'content/gameplay/engine.json';
  static const localePath = 'content/locale/strings.json';
  static const requiredDocuments = [worldPath, manifestPath];
  static const optionalDocuments = [catalogPath, enginePath, localePath];
  static const maxDocumentBytes = {
    worldPath: WorldMapPatch.maxBytes,
    manifestPath: AssetManifest.maxManifestBytes,
    catalogPath: GameCatalog.maxBytes,
    enginePath: EngineConfig.maxBytes,
    localePath: LocaleDocument.maxBytes,
  };

  final WorldMapPatch world;
  final AssetManifest manifest;
  final GameCatalog? catalog;
  final EngineConfig? engine;
  final Map<String, ({String? en, String? ar})> strings;

  static WorldMapPatch _parseWorld(String source) {
    final world = WorldMapPatch.parsePublished(source);
    final maps = (jsonDecode(source) as Map)['maps'] as Map;
    if (world.schemaVersion < WorldMapPatch.multiMapSchema &&
        maps.values.any((map) => (map as Map).containsKey('doors'))) {
      throw const FormatException('Experimental door table in dev bundle.');
    }
    return world;
  }

  Map<String, Uint8List> checkFiles(
    ContentBundle bundle,
    Map<String, Uint8List> files,
  ) {
    checkMinimumBuild(bundle.minBuildCode);
    final entries = {for (final file in bundle.files) file.path: file};
    final expected = {...requiredDocuments, ...optionalDocuments};
    final clips = <String, Uint8List>{};
    for (final entry in manifest.assets.values) {
      final file = entries[entry.file];
      final bytes = files[entry.file];
      if (file == null ||
          bytes == null ||
          entry.bytes != file.bytes ||
          (entry.sha256 != null &&
              entry.sha256!.toLowerCase() != file.sha256)) {
        throw FormatException('Missing or inconsistent media: ${entry.slotId}');
      }
      if (DevBundleAudio.isAudio(entry.slotId, entry.file)) {
        final clip = DevBundleAudio.clipFor(
          entry.slotId,
          entry.file,
          entry.bytes,
        );
        if (entry.spriteSheet != null) {
          throw FormatException(
            'Sprite metadata on audio slot: ${entry.slotId}.',
          );
        }
        DevBundleAudio.validate(bytes);
        clips[clip] = bytes;
      }
      expected.add(entry.file);
    }
    if (entries.keys.any((path) => !expected.contains(path))) {
      throw const FormatException('Unexpected file in dev bundle.');
    }
    return clips;
  }

  void checkMinimumBuild(int minBuild) {
    if (minBuild < 18 && engine?.requiresBuild18 == true) {
      throw const FormatException('Field trials and Tower bands require build 18 or later.');
    }
    if (minBuild < 17 && (engine?.requiresBuild17 == true ||
        world.maps.values.any((m) => m.isDungeon))) {
      throw const FormatException('Camps, dungeons and rank quests require build 17 or later.');
    }
    if (minBuild < 16 &&
        (engine?.requiresBuild16 == true || catalog?.requiresBuild16 == true ||
         world.maps.values.any((map) => map.solids.any((zone) => zone.gameplay)))) {
      throw const FormatException('Authored gameplay requires build 16 or later.');
    }
    if (world.schemaVersion == WorldMapPatch.landmarkSchema &&
        minBuild < WorldMapPatch.landmarkBuild) {
      throw const FormatException('Schema 6 landmarks require build 16 or later.');
    }
    if (world.schemaVersion == WorldMapPatch.multiMapSchema &&
        minBuild < WorldMapPatch.multiMapBuild) {
      throw const FormatException('Schema 5 travel requires build 14 or later.');
    }
  }
}
