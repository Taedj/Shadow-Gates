import 'dart:convert';

import 'enums.dart';

/// Authored skill definition override from `content/gameplay/engine.json`.
class EngineSkillDef {
  const EngineSkillDef({
    required this.id,
    this.cooldown,
    this.range,
    this.damagePct,
    this.animState,
    this.vfxSlot,
    this.sfxClip,
  });

  final String id;
  final double? cooldown;
  final double? range;
  final double? damagePct;
  final String? animState;
  final String? vfxSlot;
  final String? sfxClip;
}

/// Authored prefab definition override from `content/gameplay/engine.json`.
class EnginePrefabDef {
  const EnginePrefabDef({
    required this.id,
    required this.kind,
    this.assetSlot,
    this.hitboxRadius,
    this.baseHp,
    this.baseDmg,
    this.speed,
    this.vfxSlot,
    this.sfxClip,
  });

  final String id;
  final String kind;
  final String? assetSlot;
  final double? hitboxRadius;
  final double? baseHp;
  final double? baseDmg;
  final double? speed;
  final String? vfxSlot;
  final String? sfxClip;
}

/// Authored wave entry from `content/gameplay/engine.json`.
class EngineWaveDef {
  const EngineWaveDef({
    required this.enemies,
    this.eliteCount = 0,
    this.miniBossId,
    this.maxAlive = 8,
  });

  final List<({String id, int count})> enemies;
  final int eliteCount;
  final String? miniBossId;
  final int maxAlive;
}

/// Authored AR/EN System Message from `content/gameplay/engine.json`.
class EngineSystemMessage {
  const EngineSystemMessage({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.bodyEn,
    required this.bodyAr,
  });

  final String id;
  final String titleEn;
  final String titleAr;
  final String bodyEn;
  final String bodyAr;
}

/// Pure-Dart validated representation of `content/gameplay/engine.json`
/// authored in the Game Engine Studio (`Prefabs & Skills`, `Waves & Bosses`,
/// `Story & Quests`).
class EngineConfig {
  const EngineConfig({
    required this.schemaVersion,
    required this.revision,
    this.prefabs = const {},
    this.skills = const {},
    this.waves = const {},
    this.systemMessages = const [],
  });

  static const int maxBytes = 128 * 1024;
  static const int supportedSchemaVersion = 1;

  /// Currently active remote Engine Studio configuration, or `null` for defaults.
  static EngineConfig? active;

  final int schemaVersion;
  final int revision;
  final Map<String, EnginePrefabDef> prefabs;
  final Map<String, EngineSkillDef> skills;
  final Map<GateRank, List<EngineWaveDef>> waves;
  final List<EngineSystemMessage> systemMessages;

  static void apply(EngineConfig config) {
    active = config;
  }

  static void clear() {
    active = null;
  }

  /// Resolves a skill override for [SkillId] using Engine Studio's key scheme.
  EngineSkillDef? skillFor(SkillId skill) {
    final key = switch (skill) {
      SkillId.slash => 'skill_slash',
      SkillId.dash => 'skill_dash',
      SkillId.storm => 'skill_storm',
      SkillId.monarchBurst => 'skill_domain',
    };
    return skills[key];
  }

  static GateRank? _parseRank(String key) {
    for (final rank in GateRank.values) {
      if (rank.name == key) return rank;
    }
    return null;
  }

  static double? _optDouble(Object? raw, double min, double max, String field) {
    if (raw == null) return null;
    if (raw is! num || !raw.isFinite || raw < min || raw > max) {
      throw FormatException('Invalid number for $field: $raw');
    }
    return raw.toDouble();
  }

  static String? _text(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value == null || value is String) return value;
    throw FormatException('Invalid text for $key.');
  }

  factory EngineConfig.parse(String rawJson) {
    if (rawJson.length > maxBytes || utf8.encode(rawJson).length > maxBytes) {
      throw const FormatException('engine.json exceeds max byte limit.');
    }
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('engine.json root must be a JSON object.');
    }
    final schemaVersion = decoded['schemaVersion'];
    final revision = decoded['revision'];
    if (schemaVersion is! int || schemaVersion != supportedSchemaVersion) {
      throw FormatException('Unsupported engine.json schemaVersion: $schemaVersion');
    }
    if (revision is! int || revision < 1 || revision > 2147483647) {
      throw FormatException('Invalid engine.json revision: $revision');
    }
    for (final key in ['prefabs', 'skills', 'waves']) {
      if (decoded.containsKey(key) && decoded[key] is! Map<String, dynamic>) {
        throw FormatException('Expected an object for $key.');
      }
    }
    for (final key in ['systemMessages', 'quests']) {
      if (decoded.containsKey(key) && decoded[key] is! List) {
        throw FormatException('Expected a list for $key.');
      }
    }

    final prefabs = <String, EnginePrefabDef>{};
    final rawPrefabs = decoded['prefabs'];
    if (rawPrefabs is Map<String, dynamic>) {
      for (final entry in rawPrefabs.entries) {
        if (entry.value is! Map<String, dynamic>) {
          throw FormatException('Expected an object for prefabs.${entry.key}.');
        }
        final m = entry.value as Map<String, dynamic>;
        prefabs[entry.key] = EnginePrefabDef(
          id: entry.key,
          kind: _text(m, 'kind') ?? 'monster',
          assetSlot: _text(m, 'assetSlot'),
          hitboxRadius: _optDouble(m['hitboxRadius'], 0.05, 8, 'prefabs.${entry.key}.hitboxRadius'),
          baseHp: _optDouble(m['baseHp'], 1, 1e6, 'prefabs.${entry.key}.baseHp'),
          baseDmg: _optDouble(m['baseDmg'], 0, 1e5, 'prefabs.${entry.key}.baseDmg'),
          speed: _optDouble(m['speed'], 0.1, 25, 'prefabs.${entry.key}.speed'),
          vfxSlot: _text(m, 'vfxSlot'),
          sfxClip: _text(m, 'sfxClip'),
        );
      }
    }

    final skills = <String, EngineSkillDef>{};
    final rawSkills = decoded['skills'];
    if (rawSkills is Map<String, dynamic>) {
      for (final entry in rawSkills.entries) {
        if (entry.value is! Map<String, dynamic>) {
          throw FormatException('Expected an object for skills.${entry.key}.');
        }
        final m = entry.value as Map<String, dynamic>;
        skills[entry.key] = EngineSkillDef(
          id: entry.key,
          cooldown: _optDouble(m['cooldown'], 0.15, 60, 'skills.${entry.key}.cooldown'),
          range: _optDouble(m['range'], 0.5, 25, 'skills.${entry.key}.range'),
          damagePct: _optDouble(m['damagePct'], 0, 2000, 'skills.${entry.key}.damagePct'),
          animState: _text(m, 'animState'),
          vfxSlot: _text(m, 'vfxSlot'),
          sfxClip: _text(m, 'sfxClip'),
        );
      }
    }

    final waves = <GateRank, List<EngineWaveDef>>{};
    final rawWaves = decoded['waves'];
    if (rawWaves is Map<String, dynamic>) {
      for (final entry in rawWaves.entries) {
        final rank = _parseRank(entry.key);
        if (rank == null || entry.value is! Map<String, dynamic>) continue;
        final gateObj = entry.value as Map<String, dynamic>;
        final rawList = gateObj['waves'];
        if (rawList is! List) continue;
        final parsedList = <EngineWaveDef>[];
        for (final w in rawList) {
          if (w is! Map<String, dynamic>) continue;
          final rawEnemies = w['enemies'];
          final enemies = <({String id, int count})>[];
          if (rawEnemies is List) {
            for (final em in rawEnemies) {
              if (em is! Map<String, dynamic>) continue;
              final id = em['id'];
              final count = em['count'];
              if (id is String && count is int && count >= 1 && count <= 25) {
                enemies.add((id: id, count: count));
              }
            }
          }
          final maxAlive = (w['maxAlive'] is int)
              ? (w['maxAlive'] as int).clamp(1, 40)
              : 8;
          final eliteCount = (w['eliteCount'] is int)
              ? (w['eliteCount'] as int).clamp(0, maxAlive)
              : 0;
          final miniBossRaw = w['miniBossId'];
          parsedList.add(EngineWaveDef(
            enemies: List.unmodifiable(enemies),
            eliteCount: eliteCount,
            miniBossId: miniBossRaw is String && miniBossRaw.isNotEmpty ? miniBossRaw : null,
            maxAlive: maxAlive,
          ));
        }
        if (parsedList.isNotEmpty) {
          waves[rank] = List.unmodifiable(parsedList);
        }
      }
    }

    final messages = <EngineSystemMessage>[];
    final rawMessages = decoded['systemMessages'];
    if (rawMessages is List) {
      for (final item in rawMessages) {
        if (item is! Map<String, dynamic>) continue;
        final id = item['id'];
        if (id is! String || id.isEmpty) continue;
        final title = _text(item, 'titleEn') ?? id;
        final body = _text(item, 'bodyEn') ?? '';
        messages.add(EngineSystemMessage(
          id: id,
          titleEn: title,
          titleAr: _text(item, 'titleAr') ?? title,
          bodyEn: body,
          bodyAr: _text(item, 'bodyAr') ?? body,
        ));
      }
    }

    return EngineConfig(
      schemaVersion: schemaVersion,
      revision: revision,
      prefabs: Map.unmodifiable(prefabs),
      skills: Map.unmodifiable(skills),
      waves: Map.unmodifiable(waves),
      systemMessages: List.unmodifiable(messages),
    );
  }
}
