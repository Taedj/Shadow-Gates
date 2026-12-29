import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package_dev_bundle.dart';

const _indexPath = 'channels/dev.json';

void main(List<String> args) {
  final objectId = RegExp(r'^[a-f0-9]{40}$');
  final publish = args.length == 7 && args[5] == '--publish-tree';
  final revision = args.length == 5 || publish ? int.tryParse(args[3]) : null;
  final minBuild = args.length >= 5 ? int.tryParse(args[4]) : null;
  if (revision == null ||
      revision < 1 ||
      minBuild == null ||
      !objectId.hasMatch(args[2]) ||
      (publish && !objectId.hasMatch(args[6]))) {
    stderr.writeln(
      'Usage: dart tool/stage_dev_promotion.dart '
      '<delivery-repository> <new-checkout> <reviewed-main-sha> '
      '<revision> <min-build> [--publish-tree <reviewed-tree-sha>]',
    );
    exitCode = 64;
    return;
  }
  try {
    _stage(
      args[0],
      Directory(args[1]).absolute,
      args[2],
      revision,
      minBuild,
      approvedTree: publish ? args[6] : null,
    );
  } catch (error) {
    stderr.writeln('Development promotion failed: $error');
    exitCode = 1;
  }
}

void _stage(
  String repository,
  Directory checkout,
  String reviewedCommit,
  int revision,
  int minBuild, {
  String? approvedTree,
}) {
  if (FileSystemEntity.typeSync(checkout.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    throw const FormatException('Use a new checkout path.');
  }
  _git([
    '-c',
    'core.autocrlf=false',
    'clone',
    '--quiet',
    '--no-local',
    '--single-branch',
    '--branch',
    'main',
    '--',
    repository,
    checkout.path,
  ]);
  String git(List<String> args) =>
      utf8.decode(_git(args, checkout: checkout)).trim();

  final head = git(['rev-parse', 'HEAD']);
  // A lost response can leave the reviewed direct child on main. Recheck
  // its complete payload below and only accept an exact no-op.
  final retry = head != reviewedCommit;
  if (retry &&
      (approvedTree == null ||
          git(['rev-parse', 'HEAD^{tree}']) != approvedTree ||
          git(['show', '-s', '--format=%P', head]) != reviewedCommit)) {
    throw const FormatException(
      'Main changed since review. Review its new tip.',
    );
  }
  final bundle = packageDevBundle(
    checkout,
    checkout,
    revision: revision,
    minBuild: minBuild,
    sourceCommit: reviewedCommit,
  );
  final payload = 'bundles/${bundle.bundleId}';
  final paths = {
    _indexPath,
    '$payload/.gitattributes',
    for (final file in bundle.files) '$payload/${file.path}',
  };
  // Delivery ignores new top-level folders. Only override that rule for
  // the generated inventory, keeping the local lock and scratch files out.
  final inventory = File('${checkout.path}/.git/dev-promotion-paths');
  inventory.writeAsStringSync(paths.join('\n'));
  try {
    git(['add', '--force', '--pathspec-from-file=${inventory.path}']);
  } finally {
    inventory.deleteSync();
  }
  git(['diff', '--cached', '--check']);
  final changed = git(['diff', '--cached', '--name-only', '-z'])
      .split('\x00')
      .where((path) => path.isNotEmpty)
      .toSet();
  if (!paths.containsAll(changed) ||
      (changed.isNotEmpty && !changed.contains(_indexPath))) {
    throw const FormatException('Unexpected changes in the promotion tree.');
  }
  List<int> staged(String path) =>
      _git(['cat-file', 'blob', ':$path'], checkout: checkout);

  final index = staged(_indexPath);
  if (utf8.decode(index) !=
      File('${checkout.path}/$_indexPath').readAsStringSync()) {
    throw const FormatException('Staged channel index differs from package.');
  }
  if (changed.isNotEmpty || retry) {
    final descriptor = jsonDecode(utf8.decode(index));
    if (descriptor['sourceCommit'] != reviewedCommit ||
        descriptor['bundleId'] != bundle.bundleId ||
        descriptor['revision'] != revision ||
        descriptor['minBuildCode'] != minBuild ||
        descriptor['channel'] != 'dev') {
      throw const FormatException('Index differs from the reviewed candidate.');
    }
  }
  if (utf8.decode(staged('$payload/.gitattributes')).replaceAll('\r\n', '\n') !=
      payloadAttributes) {
    throw const FormatException('Staged bundle Git attributes are invalid.');
  }
  for (final file in bundle.files) {
    // Checkout filters must not substitute content for the reviewed blobs.
    final original = _git([
      'cat-file',
      'blob',
      '$reviewedCommit:${file.path}',
    ], checkout: checkout);
    final source = file.path.endsWith('.json')
        ? utf8.encode(utf8.decode(original).replaceAll('\r\n', '\n'))
        : original;
    final bytes = staged('$payload/${file.path}');
    if (bytes.length != file.bytes ||
        sha256.convert(source).toString() != file.sha256 ||
        sha256.convert(bytes).toString() != file.sha256) {
      throw FormatException('Staged bundle file differs: ${file.path}');
    }
  }
  final tree = git(['write-tree']);
  if (approvedTree != null && approvedTree != tree) {
    throw const FormatException(
      'Generated tree differs from the reviewed tree.',
    );
  }
  if (tree == git(['rev-parse', 'HEAD^{tree}'])) {
    stdout.writeln('Dev revision $revision is already on main.');
    return;
  }
  if (retry) {
    throw const FormatException('Retry would change the approved tree.');
  }
  git([
    'commit',
    '-m',
    'Promote development content revision $revision',
    '-m',
    'Delivery-source: $reviewedCommit\nBundle-id: ${bundle.bundleId}',
  ]);
  final commit = git(['rev-parse', 'HEAD']);
  if (git(['show', '-s', '--format=%P', commit]) != reviewedCommit ||
      git(['rev-parse', '$commit^{tree}']) != tree) {
    throw const FormatException('Promotion commit differs from reviewed tree.');
  }
  if (approvedTree == null) {
    stdout.writeln(
      'Dev revision $revision staged at $commit. Review tree $tree.',
    );
    return;
  }
  // Only the verified direct child can be sent. Require the exact old tip
  // even if another writer deletes or rewinds main after our clone.
  git([
    'push',
    '--no-follow-tags',
    '--force-with-lease=refs/heads/main:$reviewedCommit',
    'origin',
    '$commit:refs/heads/main',
  ]);
  stdout.writeln('Promoted dev revision $revision at $commit.');
}

List<int> _git(List<String> args, {Directory? checkout}) {
  final result = Process.runSync(
    'git',
    args,
    workingDirectory: checkout?.path,
    stdoutEncoding: null,
  );
  if (result.exitCode != 0) {
    throw StateError('git ${args.first}: ${result.stderr.toString().trim()}');
  }
  return result.stdout as List<int>;
}
