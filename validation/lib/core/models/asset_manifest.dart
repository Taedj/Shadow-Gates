import 'dart:convert';

/// Optional per-action playback tuning inside a master sprite-sheet atlas.
class StateAnimConfig {
  const StateAnimConfig({
    required this.fps,
    required this.loop,
  });

  final double fps;
  final bool loop;

  Map<String, dynamic> toJson() => {
    'fps': fps,
    'loop': loop,
  };

  factory StateAnimConfig.fromJson(Map<String, dynamic> json, String slotId, String stateKey) {
    final fps = json['fps'] ?? 10;
    final loop = json['loop'] ?? (stateKey == 'idle' || stateKey == 'walk');
    if (fps is! num || !fps.isFinite || fps < 1 || fps > 60) {
      throw FormatException('Invalid stateConfig fps for $slotId.$stateKey.');
    }
    if (loop is! bool) {
      throw FormatException('Invalid stateConfig loop flag for $slotId.$stateKey.');
    }
    return StateAnimConfig(fps: fps.toDouble(), loop: loop);
  }
}

/// Optional sprite-sheet slicing and playback metadata attached to an [AssetEntry]
/// for animated characters, monsters, shadows, and VFX bursts.
class SpriteSheetMeta {
  const SpriteSheetMeta({
    this.columns = 1,
    this.rows = 1,
    this.frameCount = 1,
    this.fps = 10.0,
    this.loop = true,
    this.state,
    this.stateFrames,
    this.stateConfig,
  });

  final int columns;
  final int rows;
  final int frameCount;
  final double fps;
  final bool loop;
  final String? state; // e.g. idle, walk, attack, dash, hit, death, cast
  /// Optional master-atlas mapping: action state -> ordered 0-based cell indices.
  final Map<String, List<int>>? stateFrames;
  /// Optional per-action playback settings (`fps`, `loop`).
  final Map<String, StateAnimConfig>? stateConfig;

  Map<String, dynamic> toJson() => {
    'columns': columns,
    'rows': rows,
    'frameCount': frameCount,
    'fps': fps,
    'loop': loop,
    if (state != null) 'state': state,
    if (stateFrames != null && stateFrames!.isNotEmpty)
      'stateFrames': stateFrames,
    if (stateConfig != null && stateConfig!.isNotEmpty)
      'stateConfig': {
        for (final entry in stateConfig!.entries) entry.key: entry.value.toJson(),
      },
  };

  factory SpriteSheetMeta.fromJson(Map<String, dynamic> json, String slotId) {
    final cols = json['columns'] ?? 1;
    final rows = json['rows'] ?? 1;
    final frames = json['frameCount'] ?? (cols is int && rows is int ? cols * rows : 1);
    final fps = json['fps'] ?? 10;
    final loop = json['loop'] ?? true;
    final state = json['state'];
    if (cols is! int || cols < 1 || cols > 64) {
      throw FormatException('Invalid sprite columns for $slotId.');
    }
    if (rows is! int || rows < 1 || rows > 64) {
      throw FormatException('Invalid sprite rows for $slotId.');
    }
    if (frames is! int || frames < 1 || frames > cols * rows) {
      throw FormatException('Invalid sprite frameCount for $slotId.');
    }
    if (fps is! num || !fps.isFinite || fps < 1 || fps > 60) {
      throw FormatException('Invalid sprite fps for $slotId.');
    }
    if (loop is! bool) {
      throw FormatException('Invalid sprite loop flag for $slotId.');
    }
    if (state != null &&
        (state is! String || !RegExp(r'^[a-z_]{2,24}$').hasMatch(state))) {
      throw FormatException('Invalid animation state for $slotId.');
    }
    Map<String, List<int>>? parsedStateFrames;
    final rawMap = json['stateFrames'];
    if (rawMap != null) {
      if (rawMap is! Map<String, dynamic>) {
        throw FormatException('Invalid stateFrames for $slotId.');
      }
      final maxCells = cols * rows;
      parsedStateFrames = {};
      for (final entry in rawMap.entries) {
        if (!RegExp(r'^[a-z_]{2,24}$').hasMatch(entry.key) ||
            entry.value is! List) {
          throw FormatException('Invalid stateFrames entry ${entry.key} for $slotId.');
        }
        final list = <int>[];
        for (final v in entry.value as List) {
          if (v is! int || v < 0 || v >= maxCells) {
            throw FormatException('Frame index $v out of range for $slotId.${entry.key}.');
          }
          list.add(v);
        }
        if (list.isNotEmpty) {
          parsedStateFrames[entry.key] = List.unmodifiable(list);
        }
      }
    }
    Map<String, StateAnimConfig>? parsedStateConfig;
    final rawCfg = json['stateConfig'];
    if (rawCfg != null) {
      if (rawCfg is! Map<String, dynamic>) {
        throw FormatException('Invalid stateConfig for $slotId.');
      }
      parsedStateConfig = {};
      for (final entry in rawCfg.entries) {
        if (!RegExp(r'^[a-z_]{2,24}$').hasMatch(entry.key) ||
            entry.value is! Map<String, dynamic>) {
          throw FormatException('Invalid stateConfig entry ${entry.key} for $slotId.');
        }
        parsedStateConfig[entry.key] = StateAnimConfig.fromJson(
          entry.value as Map<String, dynamic>,
          slotId,
          entry.key,
        );
      }
    }
    return SpriteSheetMeta(
      columns: cols,
      rows: rows,
      frameCount: frames,
      fps: fps.toDouble(),
      loop: loop,
      state: state as String?,
      stateFrames: parsedStateFrames == null || parsedStateFrames.isEmpty
          ? null
          : Map.unmodifiable(parsedStateFrames),
      stateConfig: parsedStateConfig == null || parsedStateConfig.isEmpty
          ? null
          : Map.unmodifiable(parsedStateConfig),
    );
  }
}

/// Stable, pure-Dart manifest schema for remotely attached game assets
/// (PNG sprites, sprite sheets, backgrounds, portraits, HUD icons, VFX, and WAV SFX)
/// published from the hosted Shadow Gates Game Builder to GitHub.
class AssetEntry {
  const AssetEntry({
    required this.slotId,
    required this.file,
    required this.bytes,
    this.anchorX = 0.5,
    this.anchorY = 0.85,
    this.scale = 1.0,
    this.sha256,
    this.updatedAt,
    this.spriteSheet,
  });

  final String slotId;
  final String file;
  final int bytes;
  final double anchorX;
  final double anchorY;
  final double scale;
  final String? sha256;
  final String? updatedAt;
  final SpriteSheetMeta? spriteSheet;

  bool get isAnimated => spriteSheet != null && spriteSheet!.frameCount > 1;

  Map<String, dynamic> toJson() => {
    'file': file,
    'bytes': bytes,
    'anchorX': anchorX,
    'anchorY': anchorY,
    'scale': scale,
    if (sha256 != null) 'sha256': sha256,
    if (updatedAt != null) 'updatedAt': updatedAt,
    if (spriteSheet != null) 'spriteSheet': spriteSheet!.toJson(),
  };

  factory AssetEntry.fromJson(String slotId, Map<String, dynamic> json) {
    final file = json['file'];
    final bytes = json['bytes'];
    if (file is! String ||
        file.isEmpty ||
        file.contains('..') ||
        file.startsWith('/') ||
        !RegExp(r'^[a-zA-Z0-9._/-]+\.(png|webp|jpg|jpeg|wav)$').hasMatch(file)) {
      throw FormatException('Invalid asset file path for $slotId.');
    }
    if (bytes is! int || bytes <= 0 || bytes > AssetManifest.maxAssetBytes) {
      throw FormatException('Invalid asset byte size for $slotId.');
    }
    double numField(String key, double fallback, double min, double max) {
      final v = json[key] ?? fallback;
      if (v is! num || !v.isFinite || v < min || v > max) {
        throw FormatException('Invalid $key for $slotId.');
      }
      return v.toDouble();
    }

    final sha = json['sha256'];
    if (sha != null && (sha is! String || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(sha))) {
      throw FormatException('Invalid sha256 for $slotId.');
    }
    SpriteSheetMeta? sheet;
    final rawSheet = json['spriteSheet'];
    if (rawSheet != null) {
      if (rawSheet is! Map<String, dynamic>) {
        throw FormatException('Invalid spriteSheet for $slotId.');
      }
      sheet = SpriteSheetMeta.fromJson(rawSheet, slotId);
    }
    return AssetEntry(
      slotId: slotId,
      file: file,
      bytes: bytes,
      anchorX: numField('anchorX', 0.5, 0.0, 1.0),
      anchorY: numField('anchorY', 0.85, 0.0, 1.0),
      scale: numField('scale', 1.0, 0.1, 4.0),
      sha256: sha as String?,
      updatedAt: json['updatedAt'] is String ? json['updatedAt'] as String : null,
      spriteSheet: sheet,
    );
  }
}

class AssetManifest {
  const AssetManifest({
    required this.schemaVersion,
    required this.revision,
    required this.assets,
  });

  static const int currentSchemaVersion = 1;
  static const int maxManifestBytes = 131072; // 128 KiB
  static const int maxAssetBytes = 4 * 1024 * 1024; // 4 MiB per file
  static const int maxAssets = 256;

  final int schemaVersion;
  final int revision;
  final Map<String, AssetEntry> assets;

  AssetEntry? operator [](String slotId) => assets[slotId];

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'revision': revision,
    'assets': assets.map((k, v) => MapEntry(k, v.toJson())),
  };

  factory AssetManifest.parse(String source) {
    if (source.length > maxManifestBytes ||
        utf8.encode(source).length > maxManifestBytes) {
      throw const FormatException('Asset manifest exceeds size limit.');
    }
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Asset manifest must be a JSON object.');
    }
    final schema = decoded['schemaVersion'];
    final revision = decoded['revision'];
    final rawAssets = decoded['assets'];
    if (schema != currentSchemaVersion ||
        revision is! int ||
        revision < 1 ||
        revision > 2147483647 ||
        rawAssets is! Map<String, dynamic> ||
        rawAssets.length > maxAssets) {
      throw const FormatException('Invalid asset manifest header.');
    }
    final slotPattern = RegExp(r'^[a-z][a-z0-9_]*(\.[a-z0-9_]+){1,5}$');
    final parsed = <String, AssetEntry>{};
    for (final entry in rawAssets.entries) {
      if (!slotPattern.hasMatch(entry.key) || entry.value is! Map<String, dynamic>) {
        throw FormatException('Invalid asset slot entry: ${entry.key}');
      }
      parsed[entry.key] = AssetEntry.fromJson(
        entry.key,
        entry.value as Map<String, dynamic>,
      );
    }
    return AssetManifest(
      schemaVersion: schema as int,
      revision: revision,
      assets: Map.unmodifiable(parsed),
    );
  }
}
