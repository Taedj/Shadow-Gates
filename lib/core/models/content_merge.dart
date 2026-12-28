/// Deterministic pure-Dart three-way merge helper for authored content JSON
/// documents (`world.json`, `catalog.json`, `strings.json`, `manifest.json`).
///
/// Compares [base] (the revision originally loaded), [local] (the author's
/// draft), and [remote] (the latest published revision). Unrelated changes
/// merge automatically; same-field divergent edits and delete-vs-edit cases
/// are surfaced explicitly in [MergeResult.conflicts] without losing data.
class MergeConflict {
  const MergeConflict({
    required this.path,
    this.segments = const [],
    required this.base,
    required this.local,
    required this.remote,
    required this.kind,
  });

  final String path;
  /// Original keys for applying a resolution. A single ID may contain dots.
  final List<String> segments;
  final Object? base;
  final Object? local;
  final Object? remote;
  /// One of: `modify_modify`, `delete_modify`, `modify_delete`.
  final String kind;

  @override
  String toString() => 'MergeConflict($kind at $path)';
}

class MergeResult {
  const MergeResult({
    required this.merged,
    required this.conflicts,
  });

  final Map<String, dynamic> merged;
  final List<MergeConflict> conflicts;

  bool get hasConflicts => conflicts.isNotEmpty;
}

class ContentMerge {
  static const Object _absent = _AbsentSentinel();

  static MergeResult mergeMaps({
    required Map<String, dynamic> base,
    required Map<String, dynamic> local,
    required Map<String, dynamic> remote,
  }) {
    final conflicts = <MergeConflict>[];
    final merged = _mergeObject(const [], base, local, remote, conflicts);
    return MergeResult(
      merged: merged,
      conflicts: List.unmodifiable(conflicts),
    );
  }

  static Map<String, dynamic> _mergeObject(
    List<String> prefix,
    Map<String, dynamic> base,
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
    List<MergeConflict> conflicts,
  ) {
    final keys = <String>{...base.keys, ...local.keys, ...remote.keys};
    final out = <String, dynamic>{};
    for (final key in keys) {
      final b = base.containsKey(key) ? base[key] : _absent;
      final l = local.containsKey(key) ? local[key] : _absent;
      final r = remote.containsKey(key) ? remote[key] : _absent;

      if (_deepEqual(l, r)) {
        if (!identical(l, _absent)) out[key] = _clone(l);
        continue;
      }
      if (_deepEqual(b, l)) {
        // Only remote changed (or deleted).
        if (!identical(r, _absent)) out[key] = _clone(r);
        continue;
      }
      if (_deepEqual(b, r)) {
        // Only local changed (or deleted).
        if (!identical(l, _absent)) out[key] = _clone(l);
        continue;
      }
      // Both sides changed differently.
      final path = [...prefix, key];
      if (b is Map<String, dynamic> &&
          l is Map<String, dynamic> &&
          r is Map<String, dynamic>) {
        out[key] = _mergeObject(path, b, l, r, conflicts);
        continue;
      }
      final localDeleted = identical(l, _absent);
      final remoteDeleted = identical(r, _absent);
      final kind = switch ((localDeleted, remoteDeleted)) {
        (true, _) => 'delete_modify',
        (_, true) => 'modify_delete',
        _ => 'modify_modify',
      };
      conflicts.add(MergeConflict(
        path: path.join('.'),
        segments: List.unmodifiable(path),
        base: identical(b, _absent) ? null : _clone(b),
        local: localDeleted ? null : _clone(l),
        remote: remoteDeleted ? null : _clone(r),
        kind: kind,
      ));
      // Keep the edited value visible until the deletion is explicitly chosen.
      out[key] = _clone(localDeleted ? r : l);
    }
    return out;
  }

  static bool _deepEqual(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEqual(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final entry in a.entries) {
        if (!b.containsKey(entry.key)) return false;
        if (!_deepEqual(entry.value, b[entry.key])) return false;
      }
      return true;
    }
    return a == b;
  }

  static Object? _clone(Object? value) {
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _clone(entry.value),
      };
    }
    if (value is List) {
      return [for (final item in value) _clone(item)];
    }
    return value;
  }
}

class _AbsentSentinel {
  const _AbsentSentinel();
}
