import 'dart:convert';

/// Immutable digest record for a single file inside a [ContentBundle].
class ContentFileDigest {
  const ContentFileDigest({
    required this.path,
    required this.sha256,
    required this.bytes,
  });

  final String path;
  final String sha256;
  final int bytes;

  static const maxBytes = 4 * 1024 * 1024;
  static final _pathPattern = RegExp(
    r'^content/(?:[a-zA-Z0-9._-]+/)*[a-zA-Z0-9._-]+\.(json|png|webp|jpg|jpeg|wav)$',
  );
  static final _shaPattern = RegExp(r'^[a-f0-9]{64}$');

  static void validatePath(String path) {
    if (path.contains('..') ||
        !_pathPattern.hasMatch(path) ||
        path.split('/').contains('.')) {
      throw FormatException('Invalid bundle file path: $path');
    }
  }

  Map<String, dynamic> toJson() => {
    'path': path,
    'sha256': sha256,
    'bytes': bytes,
  };

  factory ContentFileDigest.fromJson(Map<String, dynamic> json) {
    final path = json['path'];
    final sha = json['sha256'];
    final bytes = json['bytes'];
    if (path is! String) {
      throw FormatException('Invalid bundle file path: $path');
    }
    validatePath(path);
    if (sha is! String || !_shaPattern.hasMatch(sha)) {
      throw FormatException('Invalid SHA-256 digest for $path');
    }
    if (bytes is! int || bytes <= 0 || bytes > maxBytes) {
      throw FormatException('Invalid byte size for $path: $bytes');
    }
    return ContentFileDigest(path: path, sha256: sha, bytes: bytes);
  }
}

/// Pure-Dart immutable content bundle descriptor supporting ordered channel
/// promotion and minimum Android build compatibility checks (`M2.1`, `R-21`).
class ContentBundle {
  const ContentBundle._({
    required this.schemaVersion,
    required this.bundleId,
    required this.revision,
    required this.minBuildCode,
    required this.files,
    required this.channel,
  });

  static const int maxBytes = 128 * 1024;
  static const int maxPayloadBytes = 32 * 1024 * 1024;
  static const int supportedSchemaVersion = 1;
  static final _idPattern = RegExp(r'^[a-zA-Z0-9._-]{3,64}$');
  static const Set<String> allowedChannels = {'dev', 'beta', 'prod'};

  final int schemaVersion;
  final String bundleId;
  final int revision;
  final int minBuildCode;
  final String channel;
  final List<ContentFileDigest> files;

  bool isCompatibleWithBuild(int appBuildCode) => appBuildCode >= minBuildCode;

  /// Allows verified updates for the expected channel and build. A retry at
  /// the same revision must describe the same bundle and payload.
  bool canPromoteOver(
    ContentBundle? current, {
    required bool verified,
    required int appBuildCode,
    String expectedChannel = 'dev',
  }) {
    if (!verified ||
        channel != expectedChannel ||
        !isCompatibleWithBuild(appBuildCode)) {
      return false;
    }
    if (current == null) return true;
    if (current.channel != expectedChannel || revision < current.revision) {
      return false;
    }
    if (bundleId != current.bundleId) return revision > current.revision;
    return _samePayload(current);
  }

  bool _samePayload(ContentBundle current) {
    if (schemaVersion != current.schemaVersion ||
        minBuildCode != current.minBuildCode ||
        files.length != current.files.length) {
      return false;
    }
    final currentFiles = {for (final file in current.files) file.path: file};
    return files.every((file) {
      final previous = currentFiles[file.path];
      return previous != null &&
          previous.bytes == file.bytes &&
          previous.sha256 == file.sha256;
    });
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'bundleId': bundleId,
    'revision': revision,
    'minBuildCode': minBuildCode,
    'channel': channel,
    'files': [for (final f in files) f.toJson()],
  };

  factory ContentBundle.parse(String rawJson) {
    if (rawJson.length > maxBytes || utf8.encode(rawJson).length > maxBytes) {
      throw const FormatException('Bundle JSON exceeds max byte limit.');
    }
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Bundle root must be a JSON object.');
    }
    final schemaVersion = decoded['schemaVersion'];
    final bundleId = decoded['bundleId'];
    final revision = decoded['revision'];
    final minBuildCode = decoded['minBuildCode'];
    final channel = decoded['channel'] ?? 'dev';
    final rawFiles = decoded['files'];

    if (schemaVersion is! int || schemaVersion != supportedSchemaVersion) {
      throw FormatException('Unsupported bundle schemaVersion: $schemaVersion');
    }
    if (bundleId is! String || !_idPattern.hasMatch(bundleId)) {
      throw FormatException('Invalid bundleId: $bundleId');
    }
    if (revision is! int || revision < 1) {
      throw FormatException('Invalid bundle revision: $revision');
    }
    if (minBuildCode is! int || minBuildCode < 1) {
      throw FormatException('Invalid minBuildCode: $minBuildCode');
    }
    if (channel is! String || !allowedChannels.contains(channel)) {
      throw FormatException('Invalid bundle channel: $channel');
    }
    if (rawFiles is! List || rawFiles.isEmpty) {
      throw const FormatException('Bundle files list must be non-empty.');
    }
    final files = <ContentFileDigest>[];
    final seenPaths = <String>{};
    var payloadBytes = 0;
    for (final item in rawFiles) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Bundle file entry must be an object.');
      }
      final digest = ContentFileDigest.fromJson(item);
      if (!seenPaths.add(digest.path)) {
        throw FormatException('Duplicate file path in bundle: ${digest.path}');
      }
      payloadBytes += digest.bytes;
      if (payloadBytes > maxPayloadBytes) {
        throw const FormatException('Bundle payload exceeds max byte limit.');
      }
      files.add(digest);
    }
    for (final path in seenPaths) {
      for (
        var slash = path.lastIndexOf('/');
        slash > 0;
        slash = path.lastIndexOf('/', slash - 1)
      ) {
        if (seenPaths.contains(path.substring(0, slash))) {
          throw FormatException('Bundle path has a file as a parent: $path');
        }
      }
    }
    return ContentBundle._(
      schemaVersion: schemaVersion,
      bundleId: bundleId,
      revision: revision,
      minBuildCode: minBuildCode,
      channel: channel,
      files: List.unmodifiable(files),
    );
  }
}
