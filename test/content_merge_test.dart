import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/content_merge.dart';

void main() {
  group('M1.3 ContentMerge three-way merge', () {
    test('matches Builder fixture including dotted IDs and deletions', () {
      final data = jsonDecode(
        File('test/fixtures/engine/merge.json').readAsStringSync(),
      );
      final result = ContentMerge.mergeMaps(
        base: data['base'],
        local: data['local'],
        remote: data['remote'],
      );
      expect(result.merged, data['merged']);
      expect([
        for (final conflict in result.conflicts)
          {'path': conflict.segments, 'kind': conflict.kind},
      ], data['conflicts']);
    });

    test('merges unrelated field edits cleanly with zero conflicts', () {
      final base = {
        'revision': 1,
        'maps': {
          'city_main': {
            'rules': {'speed': 1.0, 'weather': 'mana_motes'},
          },
        },
      };
      final local = {
        'revision': 1,
        'maps': {
          'city_main': {
            'rules': {'speed': 0.85, 'weather': 'mana_motes'},
          },
        },
      };
      final remote = {
        'revision': 2,
        'maps': {
          'city_main': {
            'rules': {'speed': 1.0, 'weather': 'snow'},
          },
        },
      };

      final res = ContentMerge.mergeMaps(base: base, local: local, remote: remote);
      expect(res.hasConflicts, isFalse);
      final rules = ((res.merged['maps'] as Map)['city_main'] as Map)['rules'] as Map;
      expect(rules['speed'], 0.85);
      expect(rules['weather'], 'snow');
      expect(res.merged['revision'], 2);
    });

    test('flags same-field divergent edits and preserves local draft', () {
      final base = {'gates': {'e': {'waves': 4}}};
      final local = {'gates': {'e': {'waves': 6}}};
      final remote = {'gates': {'e': {'waves': 5}}};

      final res = ContentMerge.mergeMaps(base: base, local: local, remote: remote);
      expect(res.conflicts.length, 1);
      expect(res.conflicts.single.path, 'gates.e.waves');
      expect(res.conflicts.single.kind, 'modify_modify');
      expect(((res.merged['gates'] as Map)['e'] as Map)['waves'], 6);
    });

    test('flags delete-vs-edit and edit-vs-delete conflicts explicitly', () {
      final base = {'assets': {'a': 1, 'b': 2}};
      final local = {'assets': {'b': 20}}; // deleted a, edited b
      final remote = {'assets': {'a': 10}}; // edited a, deleted b

      final res = ContentMerge.mergeMaps(base: base, local: local, remote: remote);
      final kinds = {for (final c in res.conflicts) c.path: c.kind};
      expect(kinds['assets.a'], 'delete_modify');
      expect(kinds['assets.b'], 'modify_delete');
    });

    test('preserves edits made during an in-flight upload', () {
      // Pre-upload snapshot had speed=1.0; upload committed speed=0.85 while
      // author kept editing weather='embers' locally.
      final base = {'rules': {'speed': 1.0, 'weather': 'mana_motes'}};
      final committedRemote = {'rules': {'speed': 0.85, 'weather': 'mana_motes'}};
      final postUploadLocal = {'rules': {'speed': 0.85, 'weather': 'embers'}};

      final res = ContentMerge.mergeMaps(
        base: base,
        local: postUploadLocal,
        remote: committedRemote,
      );
      expect(res.hasConflicts, isFalse);
      final rules = res.merged['rules'] as Map;
      expect(rules['speed'], 0.85);
      expect(rules['weather'], 'embers');
    });
  });
}
