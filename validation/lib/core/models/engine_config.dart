import 'dart:convert';

import 'achievement.dart';
import 'encounter_contract.dart';
import 'enums.dart';
import 'quest.dart';
import 'template_registry.dart';
import 'world_map.dart';

enum SkillPattern { cone, volley, burst, heal }

/// Authored skill definition override from `content/gameplay/engine.json`.
class EngineSkillDef {
  const EngineSkillDef({
    required this.id,
    this.cooldown,
    this.range,
    this.damagePct,
    this.pattern,
    this.labelEn,
    this.labelAr,
    this.animState,
    this.vfxSlot,
    this.sfxClip,
  });

  final String id;
  final double? cooldown;
  final double? range;
  final double? damagePct;
  final SkillPattern? pattern;
  final String? labelEn;
  final String? labelAr;
  final String? animState;
  final String? vfxSlot;
  final String? sfxClip;
}

/// Authored prefab definition override from `content/gameplay/engine.json`.
class EnginePrefabDef {
  const EnginePrefabDef({
    required this.id,
    required this.kind,
    this.behavior,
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
  final String? behavior;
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

enum HudTheme { standard, frost, ember }
enum MenuOrder { standard, progression, trade }

class TimedEntrance {
  const TimedEntrance(this.rank, this.map, this.spawn, this.open, this.closed);
  final GateRank rank;
  final String map;
  final String spawn;
  final int open;
  final int closed;

  String get id => 'timed.${rank.name}';
  bool visible(double elapsed) => elapsed % (open + closed) < open;

  factory TimedEntrance.parse(GateRank? rank, Object? raw) {
    if (rank == null || raw is! Map) throw const FormatException('Invalid entrance.');
    final map = raw['mapId'];
    final spawn = raw['spawnId'];
    final open = raw['openSeconds'] ?? 60;
    final closed = raw['closedSeconds'] ?? 30;
    if (map is! String || map.isEmpty || spawn is! String || spawn.isEmpty ||
        open is! int || open < 5 || open > 3600 ||
        closed is! int || closed < 0 || closed > 3600) {
      throw FormatException('Invalid entrance for ${rank.name}');
    }
    return TimedEntrance(rank, map, spawn, open, closed);
  }
}

enum StoryTrigger { map, level, totalGates, itemsCrafted }

class StoryEvent {
  const StoryEvent(this.message, this.trigger, this.map, this.target, this.gold, this.keys);
  final EngineSystemMessage message;
  final StoryTrigger trigger;
  final String? map;
  final int target;
  final int gold;
  final int keys;

  factory StoryEvent.parse(EngineSystemMessage message, Map<String, dynamic> data) {
    final trigger = StoryTrigger.values.asNameMap()[data['eventTrigger']];
    final map = data['eventMap'];
    final target = data['eventTarget'] ?? 1;
    final gold = data['eventGold'] ?? 0;
    final keys = data['eventKeys'] ?? 0;
    if (trigger == null || (trigger == StoryTrigger.map && (map is! String || map.isEmpty)) ||
        target is! int || target < 1 || target > 10000 ||
        gold is! int || gold < 0 || gold > 100000 ||
        keys is! int || keys < 0 || keys > 100) {
      throw FormatException('Invalid event: ${message.id}');
    }
    return StoryEvent(message, trigger, trigger == StoryTrigger.map ? map as String : null,
        target, gold, keys);
  }
}

class EngineNpc {
  const EngineNpc(this.prefab, this.map, this.spawn, this.message, this.radius);

  final EnginePrefabDef prefab;
  final String map;
  final String spawn;
  final EngineSystemMessage message;
  final double radius;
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
    this.encounters = const {},
    this.towerEncounters = const {},
    this.bindings = const {},
    this.quests = const [],
    this.npcs = const [],
    this.entrances = const [],
    this.events = const [],
    this.hudTheme = HudTheme.standard,
    this.menuOrder = MenuOrder.standard,
    this.achievements = const [],
    this.codex = const [],
    this.hudPreset = 'standard',
    this.hudAnchors = const {},
    this.largeActionLabels = false,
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
  final Map<GateRank, EncounterDef> encounters;
  final Map<GateRank, EncounterDef> towerEncounters;
  final Map<SkillId, EngineSkillDef> bindings;
  final List<QuestDef> quests;
  final List<EngineNpc> npcs;
  final List<TimedEntrance> entrances;
  final List<StoryEvent> events;
  final HudTheme hudTheme;
  final MenuOrder menuOrder;
  final List<AchievementDef> achievements;
  final List<EngineSystemMessage> codex;
  final String hudPreset;
  static const secondaryActions = [
    'dash', 'storm', 'domain', 'arise', 'auto', 'hp_potion', 'mp_potion',
  ];
  final Map<String, (double, double)> hudAnchors;
  final bool largeActionLabels;
  final List<EngineSystemMessage> systemMessages;

  bool get requiresBuild16 => encounters.isNotEmpty || towerEncounters.isNotEmpty ||
      bindings.isNotEmpty || quests.isNotEmpty || npcs.isNotEmpty || hudPreset != 'standard' ||
      entrances.isNotEmpty || events.isNotEmpty ||
      hudTheme != HudTheme.standard || menuOrder != MenuOrder.standard ||
      achievements.isNotEmpty || codex.isNotEmpty || hudAnchors.isNotEmpty || largeActionLabels;

  void checkWorld(Map<String, WorldMap> maps) {
    resolveGateQuests(maps);
    for (final event in events) {
      if (event.map != null && !maps.containsKey(event.map)) {
        throw FormatException('Missing story map: ${event.map}');
      }
    }
    for (final gate in entrances) {
      final map = maps[gate.map];
      final point = map?.spawnPoints[gate.spawn];
      if (map == null || point == null || !map.canPlaceEntrance(point)) {
        throw FormatException('Missing or blocked entrance: ${gate.id}');
      }
      for (final other in entrances) {
        if (other == gate || other.map != gate.map) continue;
        final p = map.spawnPoints[other.spawn];
        if (p != null && p.x == point.x && p.y == point.y) {
          throw FormatException('Overlapping entrances: ${gate.id}');
        }
      }
    }
    for (final npc in npcs) {
      if (maps[npc.map]?.spawnPoints.containsKey(npc.spawn) != true) {
        throw FormatException('Missing NPC spawn: ${npc.map} / ${npc.spawn}');
      }
    }
  }

  /// Removing all quest shortcuts must preserve each source-to-target route,
  /// including on profiles that permanently picked the other outcome.
  Map<String, String> resolveGateQuests(Map<String, WorldMap> maps) {
    final locks = <String, String>{};
    for (final quest in quests) {
      final key = quest.revealGate;
      if (key == null) continue;
      if (locks.containsKey(key)) throw FormatException('Duplicate quest gate: $key');
      locks[key] = quest.id;
    }
    for (final key in locks.keys) {
      final source = key.split('/').first;
      final door = maps[source]?.travelDoors.where((d) => '$source/${d.id}' == key).firstOrNull;
      if (door == null || door.id != door.objectId) {
        throw FormatException('Missing authored gate: $key');
      }
      final reachable = <String>{};
      final pending = [source];
      while (pending.isNotEmpty) {
        final id = pending.removeLast();
        if (!reachable.add(id)) continue;
        for (final edge in maps[id]!.travelDoors) {
          if (!locks.containsKey('$id/${edge.id}') &&
              maps[edge.targetMapId]?.spawnPoints.containsKey(edge.targetSpawnId) == true) {
            pending.add(edge.targetMapId);
          }
        }
      }
      if (!reachable.contains(door.targetMapId)) {
        throw FormatException('Quest gate needs another route: $key');
      }
    }
    return locks;
  }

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
    return bindings[skill] ?? skills[key];
  }

  static GateRank? _parseRank(String key) {
    for (final rank in GateRank.values) {
      if (rank.name == key) return rank;
    }
    return null;
  }

  static EnemyKind enemyKind(String id, EnginePrefabDef? prefab) {
    final name = prefab?.behavior ?? id.replaceFirst(RegExp(r'^enemy\.'), '');
    final kind = EnemyKind.values.asNameMap()[name];
    if (kind != null) return kind;
    if (prefab != null && prefab.behavior == null) {
      return prefab.kind == 'boss' ? EnemyKind.boss : EnemyKind.goblin;
    }
    throw FormatException('Unknown enemy behavior: $id');
  }

  static EncounterDef _encounter(
    String id,
    Map<String, dynamic> gate,
    Map<String, EnginePrefabDef> prefabs,
  ) {
    Never invalid() => throw FormatException('Invalid active encounter: $id');
    String enemy(Object? raw, {bool? boss}) {
      if (raw is! String || raw.isEmpty) invalid();
      final prefab = prefabs[raw];
      final kind = enemyKind(raw, prefab);
      if (boss != null && kind.isBoss != boss) invalid();
      if (prefab != null && prefab.kind != (kind.isBoss ? 'boss' : 'monster')) {
        invalid();
      }
      return raw;
    }

    final rows = gate['waves'];
    final phases = gate['bossPhases'] ?? [0.5];
    if (rows is! List || rows.length > 20 || phases is! List ||
        phases.isEmpty || phases.length > 6 || phases.any((v) => v is! num)) {
      invalid();
    }
    final waves = <EncounterWaveDef>[];
    for (final row in rows) {
      if (row is! Map || row['enemies'] is! List) invalid();
      final ids = <String>[];
      for (final group in row['enemies'] as List) {
        if (group is! Map) invalid();
        final count = group['count'];
        if (count is! int || count < 1 || count > 25 || ids.length + count > 100) invalid();
        ids.addAll(List.filled(count, enemy(group['id'], boss: false)));
      }
      final cap = row['maxAlive'] ?? 8;
      final elites = row['eliteCount'] ?? 0;
      final mini = row['miniBossId'];
      if (cap is! int || elites is! int || elites > ids.length) invalid();
      waves.add(EncounterWaveDef(
        enemyIds: List.unmodifiable(ids),
        maxAlive: cap,
        eliteCount: elites,
        miniBossId: mini == null || mini == '' ? null : enemy(mini),
      ));
    }
    final layout = ArenaLayout.values.asNameMap()[gate['layout'] ?? 'standard'];
    if (layout == null) invalid();
    final seed = gate['layoutSeed'];
    if (seed != null && (seed is! int || seed < 0 || seed > 2147483647)) invalid();
    final encounter = EncounterDef(
      id: id,
      layoutSeed: seed as int?,
      layout: layout,
      waves: List.unmodifiable(waves),
      bossId: enemy(gate['bossId'] ?? 'boss', boss: true),
      bossPhaseThresholds: List.unmodifiable(phases.cast<num>().map((v) => v.toDouble())),
    );
    encounter.validate();
    return encounter;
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
    for (final key in ['prefabs', 'skills', 'waves', 'skillBindings']) {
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
      final definitions = <TemplateDef>[];
      for (final entry in rawPrefabs.entries) {
        if (entry.value is! Map<String, dynamic>) {
          throw FormatException('Expected an object for prefabs.${entry.key}.');
        }
        final row = entry.value as Map<String, dynamic>;
        final kind = _text(row, 'kind') ?? 'monster';
        final parent = _text(row, 'inherits');
        if (parent != null && (kind != 'monster' && kind != 'boss')) {
          throw FormatException('Only combat prefabs inherit: ${entry.key}');
        }
        final natural = entry.key.replaceFirst(RegExp(r'^enemy\.'), '');
        definitions.add(TemplateDef(
          id: entry.key,
          kind: kind,
          parentId: parent,
          retired: row['retired'] == true,
          defaults: {
            if (parent == null && (kind == 'monster' || kind == 'boss'))
              'behavior': EnemyKind.values.asNameMap().containsKey(natural)
                  ? natural : (kind == 'boss' ? 'boss' : 'goblin'),
            for (final field in row.entries)
              if (field.value != null && field.value != '') field.key: field.value,
          },
        ));
      }
      final registry = TemplateRegistry(definitions);
      for (final entry in definitions) {
        if (entry.parentId != null && registry[entry.parentId!]?.kind != entry.kind) {
          throw FormatException('Incompatible prefab parent: ${entry.id}');
        }
        final m = registry.resolveInstance(TemplateInstance(id: entry.id, templateId: entry.id));
        final key = entry.id;
        prefabs[key] = EnginePrefabDef(
          id: key,
          kind: entry.kind,
          behavior: _text(m, 'behavior'),
          assetSlot: _text(m, 'assetSlot'),
          hitboxRadius: _optDouble(m['hitboxRadius'], 0.05, 8, 'prefabs.$key.hitboxRadius'),
          baseHp: _optDouble(m['baseHp'], 1, 1e6, 'prefabs.$key.baseHp'),
          baseDmg: _optDouble(m['baseDmg'], 0, 1e5, 'prefabs.$key.baseDmg'),
          speed: _optDouble(m['speed'], 0.1, 25, 'prefabs.$key.speed'),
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
        final pattern = SkillPattern.values.asNameMap()[m['pattern']];
        if (m['pattern'] != null && pattern == null) {
          throw FormatException('Unknown skill pattern: ${entry.key}');
        }
        skills[entry.key] = EngineSkillDef(
          id: entry.key,
          pattern: pattern,
          labelEn: m['labelEn'] is String ? m['labelEn'] : null,
          labelAr: m['labelAr'] is String ? m['labelAr'] : null,
          cooldown: _optDouble(m['cooldown'], 0.15, 60, 'skills.${entry.key}.cooldown'),
          range: _optDouble(m['range'], 0.5, 25, 'skills.${entry.key}.range'),
          damagePct: _optDouble(m['damagePct'], 0, 2000, 'skills.${entry.key}.damagePct'),
          animState: _text(m, 'animState'),
          vfxSlot: _text(m, 'vfxSlot'),
          sfxClip: _text(m, 'sfxClip'),
        );
      }
    }

    final bindings = <SkillId, EngineSkillDef>{};
    final rawBindings = decoded['skillBindings'] as Map<String, dynamic>?;
    for (final entry in (rawBindings ?? <String, dynamic>{}).entries) {
      final slot = SkillId.values.asNameMap()[entry.key];
      final skill = skills[entry.value];
      if (slot == null || skill == null || skill.id.isEmpty ||
          (slot == SkillId.dash && skill.pattern != null) ||
          bindings.containsValue(skill)) {
        throw FormatException('Invalid skill binding: ${entry.key}');
      }
      bindings[slot] = skill;
    }
    final hudTheme = HudTheme.values.asNameMap()[decoded['hudTheme'] ?? 'standard'];
    final menuOrder = MenuOrder.values.asNameMap()[decoded['menuOrder'] ?? 'standard'];
    if (hudTheme == null || menuOrder == null) throw const FormatException('Invalid HUD style.');
    final hudPreset = decoded['hudPreset'] ?? 'standard';
    if (hudPreset != 'standard' && hudPreset != 'reversed') {
      throw const FormatException('Invalid HUD preset.');
    }
    final anchors = <String, (double, double)>{};
    final rawAnchors = decoded['hudAnchors'] ?? <String, dynamic>{};
    final largeLabels = decoded['largeActionLabels'] ?? false;
    if (rawAnchors is! Map<String, dynamic> || largeLabels is! bool) {
      throw const FormatException('Invalid HUD settings.');
    }
    for (final entry in rawAnchors.entries) {
      final point = entry.value;
      if (!const ['primary', 'joystick', ...secondaryActions].contains(entry.key) ||
          point is! List || point.length != 2 ||
          point.any((v) => v is! num || !v.isFinite || v < 0 || v > 1)) {
        throw FormatException('Invalid HUD anchor: ${entry.key}');
      }
      anchors[entry.key] = ((point[0] as num).toDouble(), (point[1] as num).toDouble());
    }
    final waves = <GateRank, List<EngineWaveDef>>{};
    final entrances = <TimedEntrance>[];
    final encounters = <GateRank, EncounterDef>{};
    final tower = <GateRank, EncounterDef>{};
    final rawWaves = decoded['waves'];
    if (rawWaves is Map<String, dynamic>) {
      for (final entry in rawWaves.entries) {
        final rank = _parseRank(entry.key);
        if (entry.value is! Map<String, dynamic>) continue;
        final gateObj = entry.value as Map<String, dynamic>;
        if (gateObj['entrance'] != null) {
          entrances.add(TimedEntrance.parse(rank, gateObj['entrance']));
        }
        if (gateObj['enabled'] == true || gateObj['tower'] == true) {
          if (rank == null) throw FormatException('Unknown rank: ${entry.key}');
          final encounter = _encounter(entry.key, gateObj, prefabs);
          if (gateObj['enabled'] == true) encounters[rank] = encounter;
          if (gateObj['tower'] == true) tower[rank] = encounter;
        }
        if (rank == null) continue;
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

    final events = <StoryEvent>[];
    final messages = <EngineSystemMessage>[];
    final achievements = <AchievementDef>[];
    final codex = <EngineSystemMessage>[];
    final rawMessages = decoded['systemMessages'];
    if (rawMessages is List) {
      for (final item in rawMessages) {
        if (item is! Map<String, dynamic>) continue;
        final id = item['id'];
        if (id is! String || id.isEmpty) {
          if (item['inCodex'] == true || item['achievement'] == true || item['eventTrigger'] != null) {
            throw const FormatException('Missing journal ID.');
          }
          continue;
        }
        final title = _text(item, 'titleEn') ?? id;
        final body = _text(item, 'bodyEn') ?? '';
        final message = EngineSystemMessage(
          id: id,
          titleEn: title,
          titleAr: _text(item, 'titleAr') ?? title,
          bodyEn: body,
          bodyAr: _text(item, 'bodyAr') ?? body,
        );
        messages.add(message);
        if (item['inCodex'] != true && item['achievement'] != true && item['eventTrigger'] == null) continue;
        if (!RegExp(r'^[A-Za-z0-9_.-]{1,64}$').hasMatch(id) ||
            rawMessages.where((m) => m is Map && m['id'] == id).length != 1 ||
            ['titleEn', 'titleAr', 'bodyEn', 'bodyAr'].any((key) =>
                _text(item, key)?.trim().isNotEmpty != true)) {
          throw FormatException('Invalid journal entry: $id');
        }
        if (item['eventTrigger'] != null) {
          if (events.length >= 64) throw const FormatException('Too many story events.');
          events.add(StoryEvent.parse(message, item));
        }
        if (item['inCodex'] == true) codex.add(message);
        if (item['achievement'] == true) {
          final metric = AchievementMetric.values.asNameMap()[item['metric']];
          final target = item['targetCount'] ?? 1;
          final shards = item['rewardShards'] ?? 0;
          final crystals = item['rewardCrystals'] ?? 0;
          if (metric == null || target is! int || target < 1 || target > 10000 ||
              shards is! int || shards < 0 || shards > 10000 ||
              crystals is! int || crystals < 0 || crystals > 10000) {
            throw FormatException('Invalid achievement: $id');
          }
          achievements.add(AchievementDef(
            id: 'studio.$id',
            metric: metric,
            target: target,
            rewardCrystals: crystals,
            rewardShards: shards,
            titleEn: message.titleEn,
            titleAr: message.titleAr,
            bodyEn: message.bodyEn,
            bodyAr: message.bodyAr,
          ));
        }
      }
    }

    final npcs = <EngineNpc>[];
    for (final prefab in prefabs.values) {
      final source = rawPrefabs[prefab.id] as Map<String, dynamic>;
      if (prefab.kind != 'npc' || source['interactive'] != true) continue;
      final map = _text(source, 'mapId');
      final spawn = _text(source, 'spawnId');
      final message = messages.where((m) => m.id == source['messageId']);
      if (npcs.length >= 32 || !RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(prefab.id) ||
          map == null || map.isEmpty || spawn == null || spawn.isEmpty ||
          message.length != 1) {
        throw FormatException('Invalid NPC: ${prefab.id}');
      }
      npcs.add(EngineNpc(prefab, map, spawn, message.single,
          _optDouble(source['talkRadius'], 0.5, 10, 'talkRadius') ?? 2));
    }
    return EngineConfig(
      schemaVersion: schemaVersion,
      revision: revision,
      prefabs: Map.unmodifiable(prefabs),
      skills: Map.unmodifiable(skills),
      waves: Map.unmodifiable(waves),
      encounters: Map.unmodifiable(encounters),
      towerEncounters: Map.unmodifiable(tower),
      bindings: Map.unmodifiable(bindings),
      npcs: List.unmodifiable(npcs),
      achievements: List.unmodifiable(achievements),
      codex: List.unmodifiable(codex),
      hudTheme: hudTheme,
      menuOrder: menuOrder,
      entrances: List.unmodifiable(entrances),
      events: List.unmodifiable(events),
      hudPreset: hudPreset,
      hudAnchors: Map.unmodifiable(anchors),
      largeActionLabels: largeLabels,
      quests: _parseQuests(decoded['quests'] ?? const [], messages),
      systemMessages: List.unmodifiable(messages),
    );
  }

  static List<QuestDef> _parseQuests(List rows, List<EngineSystemMessage> messages) {
    final quests = <QuestDef>[];
    final ids = <String>{};
    final identifier = RegExp(r'^[A-Za-z0-9_.-]{1,64}$');
    for (final row in rows) {
      // Unbound drafts predate runtime support and remain inert.
      if (row is! Map<String, dynamic> || row['enabled'] != true) continue;
      Never invalid(String key) => throw FormatException('Invalid quest ${row['id']} · $key');
      String name(String key) {
        final value = row[key];
        if (value is! String || !identifier.hasMatch(value)) invalid(key);
        return value;
      }
      String text(String key, int limit) {
        final value = row[key];
        if (value is! String || value.trim().isEmpty || value.length > limit) invalid(key);
        return value.trim();
      }
      int amount(String key, int limit, {int min = 0}) {
        final value = row[key] ?? 0;
        if (value is! int || value < min || value > limit) invalid(key);
        return value;
      }
      final id = name('id');
      final metric = QuestMetric.values.asNameMap()[row['metric']];
      if (metric == null) invalid('metric');
      if (quests.length >= 64 || !ids.add(id)) invalid('id');
      final message = row['messageId'] == null ? null : name('messageId');
      if (message != null && messages.where((m) => m.id == message).length != 1) {
        invalid('messageId');
      }
      final requiredId = row['requiresQuest'] == null ? null : name('requiresQuest');
      final group = row['choiceGroup'] == null ? null : name('choiceGroup');
      // Requiring an earlier entry makes cycles impossible.
      if (requiredId != null && !quests.any((q) => q.id == 'studio.$requiredId' &&
          (group == null || q.choiceGroup != group))) {
        invalid('requiresQuest');
      }
      quests.add(QuestDef(
        id: 'studio.$id',
        code: '+${quests.length + 1}',
        titleEn: text('titleEn', 64),
        titleAr: text('titleAr', 64),
        objectiveEn: text('objectiveEn', 160),
        objectiveAr: text('objectiveAr', 160),
        metric: metric,
        target: amount('targetCount', 1000, min: 1),
        rewardGold: amount('rewardGold', 1000000),
        rewardShards: amount('rewardShards', 10000),
        rewardKeys: amount('rewardKeys', 100),
        rewardCrystals: 0,
        rewardSilver: 0,
        rewardXp: 0,
        messageId: message,
        revealGate: _text(row, 'revealGate'),
        requiresQuest: requiredId == null ? null : 'studio.$requiredId',
        choiceGroup: group,
      ));
    }
    return List.unmodifiable(quests);
  }
}
