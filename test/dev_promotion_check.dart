import 'dart:convert';
import 'dart:io';

// Run from the game root. All refs and pushes belong to a disposable fixture.
void main() {
  final root = Directory.systemTemp.createTempSync('sg-promotion-');
  try {
    verifyPromotion(root.path);
  } finally {
    root.deleteSync(recursive: true);
  }
}

void verifyPromotion(String root) {
  final remote = '$root/delivery.git';
  final author = '$root/author';
  String run(
    String command,
    List<String> args, {
    String? directory,
    String? rejection,
  }) {
    final result = Process.runSync(
      command,
      args,
      workingDirectory: directory,
      environment: const {
        'GIT_AUTHOR_NAME': 'Fixture',
        'GIT_AUTHOR_EMAIL': 'fixture@example.invalid',
        'GIT_COMMITTER_NAME': 'Fixture',
        'GIT_COMMITTER_EMAIL': 'fixture@example.invalid',
        'LC_ALL': 'C',
      },
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    final success = result.exitCode == 0;
    if (rejection == null
        ? !success
        : success || !result.stderr.toString().contains(rejection)) {
      throw StateError('$command $args\n${result.stdout}\n${result.stderr}');
    }
    return result.stdout.toString().trim();
  }

  String git(String directory, List<String> args, {String? rejection}) =>
      run('git', args, directory: directory, rejection: rejection);
  String tip() => git(remote, ['rev-parse', 'main']);
  String stage(
    String name,
    String base,
    int revision, {
    String? approvedTree,
    String? rejection,
  }) {
    final checkout = '$root/$name';
    run(Platform.resolvedExecutable, [
      'tool/stage_dev_promotion.dart',
      remote,
      checkout,
      base,
      '$revision',
      '12',
      if (approvedTree != null) ...['--publish-tree', approvedTree],
    ], rejection: rejection);
    return git(checkout, ['rev-parse', 'HEAD']);
  }

  git(root, ['init', '--bare', '-b', 'main', remote]);
  git(root, ['clone', remote, author]);
  File('$author/.gitignore').writeAsStringSync('/channels/\n/bundles/\n');
  File('$author/content/maps/world.json')
    ..createSync(recursive: true)
    ..writeAsBytesSync(
      File('test/fixtures/engine/world.json').readAsBytesSync(),
    );
  File('$author/content/assets/manifest.json')
    ..createSync(recursive: true)
    ..writeAsStringSync('{"schemaVersion":1,"revision":7,"assets":{}}');
  git(author, ['add', '.']);
  git(author, ['commit', '-m', 'Reviewed inputs']);
  git(author, ['push', remote, 'HEAD:refs/heads/main']);
  final reviewed = tip();
  final late = stage('late', reviewed, 1);
  stage('winner', reviewed, 2);
  final tree = git('$root/winner', ['rev-parse', 'HEAD^{tree}']);
  stage(
    'wrong',
    reviewed,
    3,
    approvedTree: tree,
    rejection: 'differs from the reviewed tree',
  );
  if (tip() != reviewed) throw StateError('Staging moved the remote ref.');
  final winner = stage('approved', reviewed, 2, approvedTree: tree);
  git('$root/late', [
    'push',
    '--force-with-lease=refs/heads/main:$reviewed',
    remote,
    '$late:refs/heads/main',
  ], rejection: 'rejected');
  stage('stale', reviewed, 3, rejection: 'Main changed since review');
  stage('older', winner, 1, rejection: 'Stale or conflicting');
  final retry = stage('retry', reviewed, 2, approvedTree: tree);
  final index = jsonDecode(git(remote, ['show', 'main:channels/dev.json']));
  final paths = git(remote, [
    'diff',
    '--name-only',
    reviewed,
    winner,
  ]).split('\n').toSet();
  final payload = 'bundles/${index['bundleId']}';
  final expected = {
    'channels/dev.json',
    '$payload/.gitattributes',
    '$payload/content/maps/world.json',
    '$payload/content/assets/manifest.json',
  };
  if (tip() != winner ||
      retry != winner ||
      index['revision'] != 2 ||
      index['sourceCommit'] != reviewed ||
      index['worldRevision'] != 13 ||
      index['manifestRevision'] != 7 ||
      paths.length != expected.length ||
      !paths.containsAll(expected)) {
    throw StateError('Unexpected final channel or staged files: $index $paths');
  }
  stdout.writeln(
    'Pinned source, isolated promotion, stale jobs and retry passed.',
  );
}
