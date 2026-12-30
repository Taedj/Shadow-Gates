import 'dart:io';

import 'package:shadow_gates/core/i18n/locale_document.dart';
import 'package:shadow_gates/core/models/asset_manifest.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';

/// Validates all remotely publishable content files under a checkout root
/// using the same strict parsers as the Android runtime:
/// - `content/maps/world.json` (required, via [WorldMapPatch.parsePublished])
/// - `content/assets/manifest.json` (optional, via [AssetManifest.parse])
/// - `content/gameplay/catalog.json` (optional, via [GameCatalog.parse])
/// - `content/gameplay/engine.json` (optional, via [EngineConfig.parse])
/// - `content/locale/strings.json` (optional, via [LocaleDocument.parse])
void main(List<String> args) {
  final root = args.isNotEmpty ? args.first : '.';
  void check(
    String path,
    int maxBytes,
    String Function(String) parse, {
    bool optional = true,
  }) {
    final file = File('$root/$path');
    try {
      if (!file.existsSync()) {
        if (optional &&
            FileSystemEntity.typeSync(file.path) ==
                FileSystemEntityType.notFound) {
          return;
        }
        throw const FormatException('Missing or invalid content file.');
      }
      // Check raw bytes before decoding, just like the Android downloaders.
      if (file.lengthSync() > maxBytes) {
        throw FormatException('File exceeds $maxBytes bytes.');
      }
      final summary = parse(file.readAsStringSync());
      stdout.writeln('OK $path · $summary');
    } on FormatException catch (error) {
      stderr.writeln('ERROR $path · ${error.message}');
      exitCode = 1;
    } on FileSystemException catch (error) {
      stderr.writeln('ERROR $path · ${error.message}');
      exitCode = 1;
    }
  }

  WorldMapPatch? world;
  check('content/maps/world.json', WorldMapPatch.maxBytes, (raw) {
    final patch = WorldMapPatch.parsePublished(raw);
    world = patch;
    return 'rev ${patch.revision} · ${patch.maps.keys.join(', ')}';
  }, optional: false);

  check('content/assets/manifest.json', AssetManifest.maxManifestBytes, (raw) {
    final manifest = AssetManifest.parse(raw);
    return 'rev ${manifest.revision} · ${manifest.assets.length} assets';
  });

  check('content/gameplay/catalog.json', GameCatalog.maxBytes, (raw) {
    final catalog = GameCatalog.parse(raw);
    return 'rev ${catalog.revision} · ${catalog.gates.length} gates · '
        '${catalog.enemies.length} enemies · ${catalog.skills.length} skills';
  });

  check('content/gameplay/engine.json', EngineConfig.maxBytes, (raw) {
    final engine = EngineConfig.parse(raw);
    if (world != null) engine.checkWorld(world!.maps);
    return 'rev ${engine.revision} · ${engine.skills.length} skills';
  });

  check('content/locale/strings.json', LocaleDocument.maxBytes, (raw) {
    var missing = 0;
    final locale = LocaleDocument.parse(
      raw,
      onMissingTranslation: (key) {
        stderr.writeln('WARN missing AR/EN translation for $key');
        missing++;
      },
    );
    return 'rev ${locale.revision} · ${locale.strings.length} usable keys '
        '($missing warnings)';
  });
}
