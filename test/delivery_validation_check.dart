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
  final named = jsonDecode(multiMap);
  final landmarks = jsonDecode(
    File('test/fixtures/engine/landmarks.json').readAsStringSync(),
  );
  named['maps']['shadow_forest']['landmarks'] = landmarks;
  content(world).writeAsStringSync(jsonEncode(named));
  check('landmarks in an older world', error: world);
  named['schemaVersion'] = 6;
  content(world).writeAsStringSync(jsonEncode(named));
  check('bilingual landmarks');
  final mask = {'type': 'circle', 'points': [[2, 2]], 'radius': 2, 'role': 'terrain', 'surface': 'ice'};
  named['maps']['shadow_forest']['solids'] = [mask];
  content(world).writeAsStringSync(jsonEncode(named));
  check('terrain mask');
  mask['surface'] = 'unknown';
  content(world).writeAsStringSync(jsonEncode(named));
  check('unknown terrain', error: world);
  mask['surface'] = 'mud';
  landmarks['landmark_1']['position'] = [45, 45];
  content(world).writeAsStringSync(jsonEncode(named));
  check('landmark outside oval', error: world);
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
  final encounter = jsonDecode(File('test/fixtures/engine/encounter.json').readAsStringSync());
  content(engine).writeAsStringSync(jsonEncode(encounter));
  check('enabled Gate with queued reinforcements');
  encounter['prefabs']['enemy.bow']['inherits'] = 'enemy.scout';
  content(engine).writeAsStringSync(jsonEncode(encounter));
  check('cyclic prefab inheritance', error: engine);
  encounter['prefabs']['enemy.bow'].remove('inherits');
  encounter['waves']['e']['waves'][0]['maxAlive'] = 41;
  content(engine).writeAsStringSync(jsonEncode(encounter));
  check('invalid spawn cap', error: engine);
  final story = jsonDecode(File('test/fixtures/engine/gameplay.json').readAsStringSync());
  final rankStory = jsonDecode(jsonEncode(story));
  rankStory['quests'][0]['metric'] = 'clearGateRank';
  rankStory['quests'][0]['gateRank'] = 'e';
  content(engine).writeAsStringSync(jsonEncode(rankStory));
  check('quest counts one Gate rank');
  rankStory['quests'][0]['gateRank'] = 'unknown';
  content(engine).writeAsStringSync(jsonEncode(rankStory));
  check('invalid Gate quest rank', error: engine);
  const patrolRoot = 'test/fixtures/solo_campaign/content';
  final originalWorld = content(world).readAsStringSync();
  File('$patrolRoot/$world').copySync(content(world).path);
  final patrol = jsonDecode(File('$patrolRoot/$engine').readAsStringSync());
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('camp patrol, clues, scout and captain');
  final noCaptain = jsonDecode(jsonEncode(patrol));
  noCaptain['camps']['bell_camp']['captainEnabled'] = false;
  content(engine).writeAsStringSync(jsonEncode(noCaptain));
  check('camp with no captain');
  noCaptain['camps']['bell_camp']['captainEnabled'] = 'false';
  content(engine).writeAsStringSync(jsonEncode(noCaptain));
  check('invalid camp captain toggle', error: engine);
  content(engine).writeAsStringSync(jsonEncode(patrol));
  for (final (field, value) in [
    ('first', 15), ('last', 1000001), ('difficultyCap', 0), ('rewardCap', 2.5),
    ('gold', -1), ('healPercent', 101), ('lootRank', 'other'), ('hazards', 'no'),
    ('layout', 'blocked'), ('seed', -1), ('rank', 'unknown'),
  ]) {
    final modified = jsonDecode(jsonEncode(patrol));
    modified['towerBands']['deep_forge'][field] = value;
    content(engine).writeAsStringSync(jsonEncode(modified));
    check('invalid Tower $field', error: engine);
  }
  for (final (field, value) in [
    ('mapId', 'city_main'), ('bossSpawnId', 'west'), ('enemySpawns', ['missing']),
  ]) {
    final modified = jsonDecode(jsonEncode(patrol));
    modified['towerBands']['keeper']['arena'][field] = value;
    content(engine).writeAsStringSync(jsonEncode(modified));
    check('invalid Tower arena $field', error: engine);
  }
  final blockedArena = jsonDecode(content(world).readAsStringSync());
  blockedArena['maps']['lens_chamber']['solids'].add({
    'type': 'circle', 'points': [[0,-2]], 'radius': 1
  });
  content(world).writeAsStringSync(jsonEncode(blockedArena));
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('blocked Tower boss', error: engine);
  File('$patrolRoot/$world').copySync(content(world).path);
  final duplicate = jsonDecode(jsonEncode(patrol));
  duplicate['towerBands']['copy'] = duplicate['towerBands']['keeper'];
  content(engine).writeAsStringSync(jsonEncode(duplicate));
  check('duplicate Tower override', error: engine);
  final invalidReport = jsonDecode(jsonEncode(patrol));
  invalidReport['waves']['s']['dungeon']['trialQuestId'] = 'road_chart';
  content(engine).writeAsStringSync(jsonEncode(invalidReport));
  check('trial report for a different dungeon', error: engine);
  final finalTrial = jsonDecode(jsonEncode(patrol));
  finalTrial['waves']['red']['dungeon']['trialCampId'] = 'false_patrol';
  content(engine).writeAsStringSync(jsonEncode(finalTrial));
  check('trial after final rank', error: engine);
  final unsafeShelter = jsonDecode(jsonEncode(patrol));
  unsafeShelter['waves']['b']['entrance']['alternatives'][0]['spawnId'] = 'shelter';
  content(engine).writeAsStringSync(jsonEncode(unsafeShelter));
  check('B Gate inside protected shelter', error: engine);
  for (final (field, value) in [('trialCampId', 'retired'), ('trialXp', -1), ('trialXp', 0.5)]) {
    final modified = jsonDecode(jsonEncode(patrol));
    modified['waves']['e']['dungeon'][field] = value;
    content(engine).writeAsStringSync(jsonEncode(modified));
    check('invalid trial $field $value', error: engine);
  }
  for (final (name, field, value) in [
    ('invalid Gate weight', 'weight', 0),
    ('unsafe guide landing', 'arrivalId', 'from_pass'),
    ('overlapping Gate markers', 'spawnId', 'deep_wood'),
  ]) {
    final modified = jsonDecode(jsonEncode(patrol));
    modified['waves']['e']['entrance']['alternatives'][0][field] = value;
    content(engine).writeAsStringSync(jsonEncode(modified));
    check(name, error: engine);
  }
  for (final (field, value) in [('price', -1), ('currency', 'keys'), ('npcId', 'patrol.survivor')]) {
    final modified = jsonDecode(jsonEncode(patrol));
    modified['waves']['e']['entrance']['guide'][field] = value;
    content(engine).writeAsStringSync(jsonEncode(modified));
    check('invalid guide $field', error: engine);
  }
  final gateRoute = patrol['waves']['e']['dungeon'];
  gateRoute['exitId'] = 'firepit';
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('exit reuses the checkpoint', error: engine);
  gateRoute['exitId'] = 'exit';
  gateRoute['rescueMessageId'] = 'missing';
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('missing rescue dialogue', error: engine);
  gateRoute['rescueMessageId'] = 'patrol.rescued';
  final routeWorld = jsonDecode(content(world).readAsStringSync());
  routeWorld['maps']['ridge_hollow']['solids'].add({
    'type': 'wall', 'points': [[-5,-10], [5,-10]], 'radius': 0.5
  });
  content(world).writeAsStringSync(jsonEncode(routeWorld));
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('blocked route to boss', error: engine);
  routeWorld['maps']['ridge_hollow'].remove('dungeon');
  content(world).writeAsStringSync(jsonEncode(routeWorld));
  check('unreachable ordinary world map', error: world);
  File('$patrolRoot/$world').copySync(content(world).path);
  final bell = patrol['camps']['bell_camp'];
  bell['waves'][0]['patrolId'] = 'missing';
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('missing patrol destination', error: engine);
  bell['waves'][0]['patrolId'] = 'bell_watch';
  bell['clues'].add('landmark_1');
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('duplicate camp clue', error: engine);
  bell['clues'].removeLast();
  bell['enabled'] = false;
  content(engine).writeAsStringSync(jsonEncode(patrol));
  check('quest points to disabled camp', error: engine);
  content(world).writeAsStringSync(originalWorld);
  File('test/fixtures/engine/economy.json').copySync(content(catalog).path);
  content(engine).writeAsStringSync(jsonEncode(story));
  check('NPC, skill binding, forge and quest choices');
  story['quests'][0]['revealGate'] = 'city_main/city_main_gate_1';
  content(engine).writeAsStringSync(jsonEncode(story));
  check('missing quest shortcut', error: engine);
  final combined = jsonDecode(portals);
  combined['schemaVersion'] = 6;
  combined['maps']['city_main']['landmarks'] =
      jsonDecode(File('test/fixtures/engine/landmarks.json').readAsStringSync());
  content(world).writeAsStringSync(jsonEncode(combined));
  encounter['waves']['e']['waves'][0]['maxAlive'] = 2;
  story['prefabs'].addAll(encounter['prefabs']);
  story['waves'] = encounter['waves'];
  content(engine).writeAsStringSync(jsonEncode(story));
  check('landmarks, quest gate, both combat prefabs, HUD, NPC and catalog');
  File('test/fixtures/engine/designs.json').copySync(content(catalog).path);
  story['waves']['e']['entrance'] = {'mapId': 'city_main', 'spawnId': 'plaza'};
  story['waves']['e']['layout'] = 'lanes';
  story['systemMessages'][0]['eventTrigger'] = 'map';
  story['systemMessages'][0]['eventMap'] = 'city_main';
  story['menuOrder'] = 'trade';
  story['hudTheme'] = 'ember';
  content(engine).writeAsStringSync(jsonEncode(story));
  check('timed entrance, map trigger, theme, class and set recipes');
  story['waves']['e']['entrance']['spawnId'] = 'missing';
  content(engine).writeAsStringSync(jsonEncode(story));
  check('missing entrance spawn', error: engine);
  story['waves']['e'].remove('entrance');
  story['systemMessages'][0]['eventGold'] = -1;
  content(engine).writeAsStringSync(jsonEncode(story));
  check('invalid event reward', error: engine);
  story['systemMessages'][0].remove('eventGold');
  story['hudAnchors']['primary'] = [1.5, 0];
  content(engine).writeAsStringSync(jsonEncode(story));
  check('out of range HUD anchor', error: engine);
  story['hudAnchors'].remove('primary');
  story['systemMessages'][0]['rewardCrystals'] = -1;
  content(engine).writeAsStringSync(jsonEncode(story));
  check('negative achievement reward', error: engine);
  story['systemMessages'][0]['rewardCrystals'] = 20;
  story['prefabs']['guide']['spawnId'] = 'missing';
  content(engine).writeAsStringSync(jsonEncode(story));
  check('missing NPC spawn', error: engine);
  story['prefabs']['guide']['spawnId'] = 'plaza';
  story['quests'][0]['rewardKeys'] = 101;
  content(engine).writeAsStringSync(jsonEncode(story));
  check('invalid quest reward', error: engine);
  story['quests'][0]['rewardKeys'] = 1;
  story['skillBindings']['storm'] = 'missing';
  content(engine).writeAsStringSync(jsonEncode(story));
  check('missing skill definition', error: engine);
  write(engine, {});
  final designs = jsonDecode(File('test/fixtures/engine/designs.json').readAsStringSync());
  designs['gearSets'] = {};
  content(catalog).writeAsStringSync(jsonEncode(designs));
  check('unresolved gear set', error: catalog);
  write(catalog, {'keyPackCost': 0});
  check('invalid shop cost', error: catalog);
  write(catalog, {'skills': {'bladeMastery': {'requiresNode': 'arcaneSurge'}}});
  check('invalid skill prerequisite', error: catalog);
  write(catalog, {'forge': {'rare': {'qualityPct': 121}}});
  check('invalid gear quality', error: catalog);
  File('test/fixtures/engine/economy.json').copySync(content(catalog).path);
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
