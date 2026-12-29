import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shadow_gates/core/models/content_bundle.dart';
import 'package:shadow_gates/core/models/dev_bundle_documents.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';

const _usage =
    'Usage: dart tool/package_dev_bundle.dart <source> <output> <revision> <min-build>';
const _minBundleBuild = 12;
const payloadAttributes = 'content/** -text\n';

void main(List<String> args) {
  final revision = args.length == 4 ? int.tryParse(args[2]) : null;
  final minBuild = args.length == 4 ? int.tryParse(args[3]) : null;
  if (revision == null ||
      revision < 1 ||
      minBuild == null ||
      minBuild < _minBundleBuild) {
    stderr.writeln(
      '$_usage\nUse a positive revision and minimum build 12 or later.',
    );
    exitCode = 64;
    return;
  }
  try {
    final bundle = packageDevBundle(
      Directory(args[0]),
      Directory(args[1]),
      revision: revision,
      minBuild: minBuild,
    );
    stdout.writeln(
      'Dev revision ${bundle.revision} · ${bundle.bundleId} · ${bundle.files.length} files',
    );
  } catch (error) {
    stderr.writeln('Dev bundle packaging failed: $error');
    exitCode = 1;
  }
}

/// Stages a local channel update. Publish the resulting payload and index
/// in the same fast-forward delivery commit.
ContentBundle packageDevBundle(
  Directory source,
  Directory output, {
  required int revision,
  required int minBuild,
  String? sourceCommit,
}) {
  if (minBuild < _minBundleBuild) {
    throw const FormatException('Bundle mode requires build 12 or later.');
  }
  final root = source.resolveSymbolicLinksSync();
  final files = <String, Uint8List>{};
  for (final doc in DevBundleDocuments.maxDocumentBytes.entries) {
    final type = _fileType(root, doc.key);
    if (type == FileSystemEntityType.notFound &&
        DevBundleDocuments.optionalDocuments.contains(doc.key)) {
      continue;
    }
    // Git's autocrlf can produce two different checkouts of the same source.
    final raw = _read(root, doc.key, doc.value);
    files[doc.key] = utf8.encode(utf8.decode(raw).replaceAll('\r\n', '\n'));
  }
  final documents = DevBundleDocuments(
    (path) => utf8.decode(files[path]!),
    files.keys.toSet(),
  );
  if (documents.world.schemaVersion == WorldMapPatch.multiMapSchema &&
      minBuild < WorldMapPatch.multiMapBuild) {
    throw const FormatException('Schema 5 travel requires build 14 or later.');
  }
  var totalBytes = files.values.fold(0, (sum, bytes) => sum + bytes.length);
  for (final asset in documents.manifest.assets.values) {
    // Validate the canonical path before touching the filesystem.
    ContentFileDigest.validatePath(asset.file);
    if (files.containsKey(asset.file)) continue;
    totalBytes += asset.bytes;
    if (totalBytes > ContentBundle.maxPayloadBytes) {
      throw const FormatException('Bundle exceeds the payload limit.');
    }
    files[asset.file] = _read(root, asset.file, asset.bytes);
  }
  final paths = files.keys.toList()..sort();
  if (paths.map((path) => path.toLowerCase()).toSet().length != paths.length) {
    throw const FormatException('Bundle paths differ only by case.');
  }
  final entries = [
    for (final path in paths)
      ContentFileDigest(
        path: path,
        sha256: sha256.convert(files[path]!).toString(),
        bytes: files[path]!.length,
      ).toJson(),
  ];
  final payload = {
    'schemaVersion': 1,
    'minBuildCode': minBuild,
    'files': entries,
  };
  final identity = sha256.convert(utf8.encode(jsonEncode(payload))).toString();
  final bundle = ContentBundle.parse(
    jsonEncode({
      ...payload,
      'bundleId': identity,
      'revision': revision,
      'channel': 'dev',
    }),
  );
  documents.checkFiles(bundle, files);
  final index = jsonEncode({
    ...bundle.toJson(),
    'sourceCommit': ?sourceCommit,
    'worldRevision': documents.world.revision,
    'manifestRevision': documents.manifest.revision,
  });
  if (utf8.encode(index).length > ContentBundle.maxBytes) {
    throw const FormatException('Development index exceeds the size limit.');
  }
  _stage(output, bundle, files, index);
  return bundle;
}

FileSystemEntityType _fileType(String root, String path) {
  final parts = path.split('/');
  var current = root;
  for (final part in parts.take(parts.length - 1)) {
    current = '$current/$part';
    final type = FileSystemEntity.typeSync(current, followLinks: false);
    if (type == FileSystemEntityType.notFound) return type;
    if (type != FileSystemEntityType.directory) {
      throw FormatException('Invalid directory for $path.');
    }
  }
  return FileSystemEntity.typeSync('$root/$path', followLinks: false);
}

Uint8List _read(String root, String path, int limit) {
  if (_fileType(root, path) != FileSystemEntityType.file) {
    throw FormatException('Missing or invalid file: $path.');
  }
  final file = File('$root/$path').openSync();
  try {
    final length = file.lengthSync();
    if (length == 0 || length > limit) {
      throw FormatException('Invalid file size: $path.');
    }
    final bytes = file.readSync(length);
    if (bytes.length != length || file.lengthSync() != length) {
      throw FormatException('File changed while reading: $path.');
    }
    return bytes;
  } finally {
    file.closeSync();
  }
}

void _stage(
  Directory output,
  ContentBundle bundle,
  Map<String, Uint8List> files,
  String index,
) {
  output.createSync(recursive: true);
  final root = output.resolveSymbolicLinksSync();
  for (final name in ['channels', 'bundles']) {
    final path = '$root/$name';
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      Directory(path).createSync(recursive: true);
    }
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw FormatException('Expected a local directory: $path.');
    }
  }

  const indexPath = 'channels/dev.json';
  final lockPath = '$root/channels/.dev.lock';
  final lockType = FileSystemEntity.typeSync(lockPath, followLinks: false);
  if (lockType != FileSystemEntityType.notFound &&
      lockType != FileSystemEntityType.file) {
    throw const FormatException('Invalid local channel lock.');
  }
  final lock = File(lockPath).openSync(mode: FileMode.append);
  try {
    lock.lockSync(FileLock.blockingExclusive);
    final current = _fileType(root, indexPath) == FileSystemEntityType.notFound
        ? null
        : ContentBundle.parse(
            utf8.decode(_read(root, indexPath, ContentBundle.maxBytes)),
          );
    if (!bundle.canPromoteOver(
      current,
      verified: true,
      appBuildCode: bundle.minBuildCode,
    )) {
      throw const FormatException('Stale or conflicting development revision.');
    }
    final payload = '$root/bundles/${bundle.bundleId}';
    final type = FileSystemEntity.typeSync(payload, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      final attributes = _read(payload, '.gitattributes', 128);
      if (utf8.decode(attributes).replaceAll('\r\n', '\n') !=
          payloadAttributes) {
        throw const FormatException(
          'Existing payload has different Git attributes.',
        );
      }
      for (final entry in bundle.files) {
        final bytes = _read(payload, entry.path, entry.bytes);
        if (bytes.length != entry.bytes ||
            sha256.convert(bytes).toString() != entry.sha256) {
          throw FormatException('Existing payload differs: ${entry.path}.');
        }
      }
    } else if (type != FileSystemEntityType.notFound) {
      throw const FormatException('Invalid immutable payload directory.');
    }
    final staging = Directory(root).createTempSync('.dev-stage-');
    try {
      if (type == FileSystemEntityType.notFound) {
        for (final entry in files.entries) {
          File('${staging.path}/payload/${entry.key}')
            ..createSync(recursive: true)
            ..writeAsBytesSync(entry.value, flush: true);
        }
        // Prevent checkout filters from changing the bytes the phone verifies.
        File('${staging.path}/payload/.gitattributes')
            .writeAsStringSync(payloadAttributes, flush: true);
        Directory('${staging.path}/payload').renameSync(payload);
      }
      if (current?.revision != bundle.revision) {
        final next = File('${staging.path}/dev.json');
        next.writeAsStringSync(index, flush: true);
        next.renameSync('$root/$indexPath');
      }
    } finally {
      staging.deleteSync(recursive: true);
    }
  } finally {
    lock.closeSync();
  }
}
