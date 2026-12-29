import 'dart:convert';
import 'dart:io';

// Run with dart test/delivery_validation_check.dart from the game checkout.
// Exercise both CLIs in separate packages, including the actual CI invocation.
ProcessResult dart(List<String> args, {String? directory, int expected = 0}) {
  final result = Process.runSync(
    Platform.resolvedExecutable,
    args,
    workingDirectory: directory,
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
  if (result.exitCode != expected) {
    throw StateError(
      'dart ${args.join(' ')} exited ${result.exitCode}\n'
      '${result.stdout}${result.stderr}',
    );
  }
  return result;
}

void main() {
  final checkout = Directory.systemTemp.createTempSync('sg-delivery-');
  try {
    verify(checkout.path);
  } finally {
    checkout.deleteSync(recursive: true);
  }
}

void verify(String root) {
  const sync = 'tool/sync_delivery_validator.dart';
  const cli = 'tool/validate_content.dart';
  final package = '$root/validation';
  dart([sync, root]);
  dart([sync, '--check', root]);
  dart(['pub', 'get', '--offline'], directory: package);

  var count = 0;
  void check(String label, {String? error, String? warning}) {
    final expected = error == null ? 0 : 1;
    final game = dart([cli, root], expected: expected);
    final delivery = dart(
      ['run', cli, '..'],
      directory: package,
      expected: expected,
    );
    if (game.stdout != delivery.stdout ||
        game.stderr != delivery.stderr ||
        (error != null && !game.stderr.contains('ERROR content/$error')) ||
        (warning != null && !game.stderr.contains(warning))) {
      throw StateError(
        '$label\nGame: ${game.stdout}${game.stderr}\n'
        'Delivery: ${delivery.stdout}${delivery.stderr}',
      );
    }
    count++;
  }

  File content(String path) {
    final file = File('$root/content/$path');
    file.parent.createSync(recursive: true);
    return file;
  }

  const world = 'maps/world.json';
  const manifest = 'assets/manifest.json';
  const catalog = 'gameplay/catalog.json';
  const engine = 'gameplay/engine.json';
  const strings = 'locale/strings.json';
  const header = {'schemaVersion': 1, 'revision': 7};
  void write(String path, Map<String, Object> fields) {
    content(path).writeAsStringSync(jsonEncode({...header, ...fields}));
  }

  check('world is required', error: world);
  final fixture = File('test/fixtures/engine/world.json').readAsStringSync();
  content(world).writeAsStringSync(fixture);
  check('optional feeds absent');
  final portals = File('test/fixtures/engine/portal_routes.json').readAsStringSync();
  content(world).writeAsStringSync(portals);
  check('same-map and inter-map portals on the bundled maps');
  final dangling = jsonDecode(portals);
  dangling['maps']['city_main']['doors']['city_main_gate_1']['targetSpawnId'] = 'gone';
  content(world).writeAsStringSync(jsonEncode(dangling));
  check('missing same-map arrival', error: world);
  final multiMap = File('test/fixtures/engine/three_maps.json').readAsStringSync();
  content(world).writeAsStringSync(multiMap);
  check('Builder world with automatic return gates');
  final brokenMap = jsonDecode(multiMap);
  brokenMap['maps']['shadow_forest']['doors'] = {};
  content(world).writeAsStringSync(jsonEncode(brokenMap));
  check('custom map without return', error: world);
  final invalidWorld = jsonDecode(fixture) as Map<String, dynamic>;
  invalidWorld['schemaVersion'] = 4.0;
  content(world).writeAsStringSync(jsonEncode(invalidWorld));
  check('non-integer world schema', error: world);
  invalidWorld['schemaVersion'] = 4;
  invalidWorld['maps']['wilderness_north']['rules'] = {'speed': 5.1};
  content(world).writeAsStringSync(jsonEncode(invalidWorld));
  check('speed above maximum', error: world);
  final orientedWorld = jsonDecode(fixture) as Map<String, dynamic>;
  final objects = orientedWorld['maps']['city_main']['objects'] as Map;
  final prop = {
    'position': [0, 0],
    'kind': 'tree',
    'radius': 1,
    'height': 2,
    'scale': 1,
    'rotation': -90,
    'rotationX': 90,
    'rotationY': 45,
  };
  objects['prop_orientation_fixture'] = prop;
  content(world).writeAsStringSync(jsonEncode(orientedWorld));
  check('valid X, Y and Z artwork orientation');
  prop['rotationX'] = 361;
  content(world).writeAsStringSync(jsonEncode(orientedWorld));
  check('X orientation above maximum', error: world);
  content(world).writeAsStringSync(fixture);

  write(manifest, {
    'assets': {
      'prop.tree': {'file': '../tree.png', 'bytes': 3},
    },
  });
  check('invalid media path', error: manifest);
  File('test/fixtures/engine/manifest.json').copySync(content(manifest).path);
  write(catalog, {
    'dropOdds': {'e': false},
  });
  check('invalid odds row', error: catalog);
  write(catalog, {
    'dropOdds': {
      'e': {
        'common': 99,
        'uncommon': 0,
        'rare': 0,
        'epic': 0,
        'legendary': 0,
        'mythic': 0,
      },
    },
  });
  check('odds below 100%', error: catalog);
  write(catalog, {
    'gates': {
      'e': {'waves': 3},
    },
  });

  write(strings, {
    'strings': {
      'map.title': {'ar': false},
    },
  });
  check('wrong translation type', error: strings);
  write(strings, {
    'strings': {
      'map.title': {'en': 'City'},
    },
  });
  check(
    'missing Arabic falls back',
    warning: 'WARN missing AR/EN translation for map.title',
  );
  write(strings, {
    'strings': {
      'map.title': {'en': 'City', 'ar': 'المدينة'},
    },
  });
  for (final value in [
    false,
    {'cooldown': '1'},
    {'cooldown': -1},
    {'cooldown': 60.1},
  ]) {
    write(engine, {
      'skills': {'skill_slash': value},
    });
    check('invalid skill $value', error: engine);
  }
  write(engine, {
    'skills': {
      'skill_slash': {'cooldown': 0.15},
    },
  });
  check('all five feeds with sparse skills');
  final bytes = content(engine).lengthSync();
  content(engine)
      .writeAsStringSync(' ' * (131072 - bytes), mode: FileMode.append);
  check('engine exactly at byte limit');
  content(engine).writeAsStringSync(' ', mode: FileMode.append);
  check('engine above byte limit', error: engine);
  write(engine, {});
  write(strings, {
    'strings': {
      'map.title': {'en': 'City', 'ar': 'ع' * 65536},
    },
  });
  check('Arabic text exceeds UTF-8 byte limit', error: strings);

  final script = File('$package/$cli');
  script.writeAsStringSync('// drift\n', mode: FileMode.append);
  dart([sync, '--check', root], expected: 1);
  if (!script.readAsStringSync().endsWith('// drift\n')) {
    throw StateError('Read-only check overwrote the delivery copy.');
  }
  stdout.writeln('$count game/delivery cases passed. Stale copy detected.');
}
