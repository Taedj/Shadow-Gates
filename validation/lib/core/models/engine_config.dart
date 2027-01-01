import 'dart:convert';

import 'achievement.dart';
import 'encounter_contract.dart';
import 'enums.dart';
import 'quest.dart';
import 'template_registry.dart';
import 'world.dart';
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

class TowerArena {
  const TowerArena(this.mapId, this.enemySpawns, this.bossSpawnId);

  final String mapId;
  final List<String> enemySpawns;
  final String bossSpawnId;

  factory TowerArena.parse(Object? data) {
    Never invalid() => throw const FormatException('Invalid Tower arena');
    String id(Object? value) {
      if (value is! String || !RegExp(r'^[a-z0-9_]{1,80}$').hasMatch(value)) invalid();
      return value;
    }
    if (data is! Map<String, dynamic>) invalid();
    final enemies = data['enemySpawns'];
    if (enemies is! List || enemies.isEmpty || enemies.length > 12) invalid();
    final boss = id(data['bossSpawnId']);
    final points = enemies.map(id).toList();
    if ({'start', ...points, boss}.length != points.length + 2) invalid();
    return TowerArena(id(data['mapId']), List.unmodifiable(points), boss);
  }

  bool fits(WorldMap map) {
    final start = map.spawnPoints['start'];
    if (!map.isDungeon || map.id != mapId || start == null ||
        !map.canPlaceEntrance(start) || !map.allowsCombat(start.x, start.y)) {
      return false;
    }
    final used = {(start.x, start.y)};
    for (final id in [...enemySpawns, bossSpawnId]) {
      final point = map.spawnPoints[id];
      if (point == null || !used.add((point.x, point.y)) ||
          !map.canPlaceEntrance(point) ||
          !map.clearCombatPath(start.x, start.y, point.x, point.y)) {
        return false;
      }
    }
    return true;
  }
}

class TowerBand {
  const TowerBand({
    required this.first,
    required this.last,
    required this.rank,
    this.layout,
    this.arena,
    this.seed,
    required this.difficultyCap,
    required this.rewardCap,
    required this.healPercent,
    required this.hazards,
    this.lootRank,
    this.gold,
    this.silver,
    this.crystals,
    this.shards,
  });

  final int first, last;
  final GateRank rank;
  final ArenaLayout? layout;
  final TowerArena? arena;
  final int? seed;
  final int difficultyCap, rewardCap, healPercent;
  final bool hazards;
  final GateRank? lootRank;
  final int? gold, silver, crystals, shards;
  bool get exact => first == last;
  bool covers(int floor) => first <= floor && floor <= last;

  static const maxFloor = 1000000;

  static Map<String, TowerBand> parse(Object? raw) {
    if (raw == null) return const {};
    if (raw is! Map<String, dynamic> || raw.length > 64) {
      throw const FormatException('Invalid Tower bands');
    }
    final bands = <String, TowerBand>{};
    // Resolve ranges before exceptions, regardless of JSON property order.
    final singles = <String>[];
    void parseRow(String id, {bool resolveExact = false}) {
      final source = raw[id];
      Never invalid() => throw FormatException('Invalid Tower band: $id');
      if (!RegExp(r'^[a-z][a-z0-9_]{0,47}$').hasMatch(id) ||
          source is! Map<String, dynamic>) {
        invalid();
      }
      final row = Map<String, dynamic>.of(source);
      int integer(String key, int min, int max, [int? fallback]) {
        final value = row.containsKey(key) ? row[key] : fallback;
        if (value is! int || value < min || value > max) invalid();
        return value;
      }
      final first = integer('first', 1, maxFloor);
      final last = integer('last', first, maxFloor, maxFloor);
      if (first == last) {
        if (!resolveExact) {
          singles.add(id);
          return;
        }
        for (final entry in bands.entries) {
          if (!entry.value.exact && entry.value.covers(first)) {
            row.addAll(raw[entry.key] as Map<String, dynamic>);
            row.addAll(source);
            break;
          }
        }
      }
      final rank = GateRank.values.asNameMap()[row['rank']];
      final lootRank = GateRank.values.asNameMap()[row['lootRank']];
      final layout = ArenaLayout.values.asNameMap()[row['layout']];
      final hazards = row['hazards'] ?? true;
      if (source['rank'] == null || rank == null ||
          (row['lootRank'] != null && lootRank == null) ||
          (row['layout'] != null && layout == null) ||
          hazards is! bool) {
        invalid();
      }
      int? reward(String key) => row[key] == null ? null : integer(key, 0, 1000000);
      final band = TowerBand(
        first: first, last: last, rank: rank, layout: layout,
        arena: row['arena'] == null ? null : TowerArena.parse(row['arena']),
        seed: row['seed'] == null ? null : integer('seed', 0, 2147483647),
        difficultyCap: integer('difficultyCap', 1, maxFloor, 100),
        rewardCap: integer('rewardCap', 1, maxFloor, 100),
        healPercent: integer('healPercent', 0, 100, 14),
        hazards: hazards,
        lootRank: lootRank,
        gold: reward('gold'),
        silver: reward('silver'),
        crystals: reward('crystals'),
        shards: reward('shards'),
      );
      if (bands.values.any((other) => other.exact == band.exact &&
          band.first <= other.last && other.first <= band.last)) {
        invalid();
      }
      bands[id] = band;
    }
    for (final id in raw.keys) {
      parseRow(id);
    }
    for (final id in singles) {
      parseRow(id, resolveExact: true);
    }
    return Map.unmodifiable(bands);
  }
}

class GateLocation {
  const GateLocation(this.map, this.spawn, this.weight, this.arrival);

  final String map;
  final String spawn;
  final int weight;
  final String arrival;
  String get key => '$map/$spawn';

  factory GateLocation.parse(Object? raw) {
    Never invalid() => throw const FormatException('Invalid Gate marker.');
    if (raw is! Map) invalid();
    final map = raw['mapId'], spawn = raw['spawnId'];
    final weight = raw['weight'] ?? 1;
    final arrival = raw['arrivalId'] ?? spawn;
    final name = RegExp(r'^[a-z0-9_]{1,80}$');
    if (map is! String ||
        !name.hasMatch(map) ||
        spawn is! String ||
        !name.hasMatch(spawn) ||
        arrival is! String ||
        !name.hasMatch(arrival) ||
        weight is! int ||
        weight < 1 ||
        weight > 100) {
      invalid();
    }
    return GateLocation(map, spawn, weight, arrival);
  }

  bool fits(WorldMap? region) {
    if (region == null || region.isDungeon || !region.combat) return false;
    final point = region.spawnPoints[spawn];
    final landing = region.spawnPoints[arrival];
    if (point == null ||
        landing == null ||
        !region.canPlaceEntrance(point) ||
        !region.canPlaceEntrance(landing)) {
      return false;
    }
    final dx = landing.x - point.x, dy = landing.y - point.y;
    return dx * dx + dy * dy <= 4 &&
        region.allowsCombat(point.x, point.y) &&
        region.allowsCombat(landing.x, landing.y) &&
        region.clearCombatPath(point.x, point.y, landing.x, landing.y);
  }
}

enum FareCurrency { silver, gold }

class GateFare {
  const GateFare(this.npcId, this.currency, this.price, this.enabled);

  final String npcId;
  final FareCurrency currency;
  final int price;
  final bool enabled;

  factory GateFare.parse(GateRank rank, Object? raw) {
    Never invalid() => throw FormatException('Invalid guide for ${rank.name}');
    if (raw is! Map || rank.index > GateRank.a.index) invalid();
    final npc = raw['npcId'],
        price = raw['price'],
        enabled = raw['enabled'] ?? true;
    final currency = FareCurrency.values
        .asNameMap()[raw['currency'] ?? 'silver'];
    if (npc is! String ||
        currency == null ||
        enabled is! bool ||
        price is! int ||
        price < 0 ||
        price > 1000000) {
      invalid();
    }
    return GateFare(npc, currency, price, enabled);
  }
}

class TimedEntrance {
  const TimedEntrance(
    this.rank,
    this.map,
    this.spawn,
    this.open,
    this.closed, {
    this.pool = const [],
    this.delay = 0,
    this.guide,
    this.generation = 0,
    this.siteId,
  });
  final GateRank rank;
  final String map;
  final String spawn;
  final int open;
  final int closed;

  final List<GateLocation> pool;
  final GateFare? guide;
  final int delay;
  final int generation;
  final String? siteId;

  String get id => siteId != null
      ? 'site.$siteId'
      : (generation == 0
          ? 'timed.${rank.name}'
          : 'roam.${rank.name}.$generation.$map.$spawn');
  bool visible(double elapsed) => elapsed % (open + closed) < open;

  TimedEntrance at(GateLocation point, int turn) => TimedEntrance(
    rank,
    point.map,
    point.spawn,
    open,
    closed,
    pool: pool,
    guide: guide,
    delay: delay,
    generation: turn,
    siteId: siteId,
  );

  factory TimedEntrance.parse(GateRank? rank, Object? raw, {String? siteId}) {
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
    final alternatives = raw['alternatives'];
    if (alternatives == null &&
        raw['guide'] == null &&
        raw['delaySeconds'] == null) {
      return TimedEntrance(rank, map, spawn, open, closed, siteId: siteId);
    }
    final delay = raw['delaySeconds'] ?? 0;
    if (alternatives is! List ||
        alternatives.isEmpty ||
        alternatives.length > 15 ||
        closed != 0 ||
        delay is! int ||
        delay < 0 ||
        delay > 86400) {
      throw FormatException('Invalid roaming Gate ${rank.name}');
    }
    final pool = [
      GateLocation.parse(raw),
      ...alternatives.map(GateLocation.parse),
    ];
    if (pool.map((p) => p.key).toSet().length != pool.length) {
      throw FormatException('Duplicate Gate marker for ${rank.name}');
    }
    return TimedEntrance(
      rank,
      map,
      spawn,
      open,
      closed,
      pool: List.unmodifiable(pool),
      delay: delay,
      guide: raw['guide'] == null ? null : GateFare.parse(rank, raw['guide']),
    );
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
    return StoryEvent(
      message,
      trigger,
      trigger == StoryTrigger.map ? map as String : null,
      target,
      gold,
      keys,
    );
  }
}

/// A Gate's room order follows its waves. Each spawn doubles as a stable room ID.
class DungeonRoute {
  const DungeonRoute({
    required this.mapId,
    required this.rooms,
    required this.checkpointId,
    required this.bossSpawnId,
    required this.exitId,
    this.rescueId,
    this.scoutId,
    this.survivorId,
    this.rescueMessageId,
    this.trialCampId,
    this.trialQuestId,
    this.trialXp = 0,
    this.roomRadius = 4.5,
    this.preSpawn = false,
  });

  final String mapId;
  final List<String> rooms;
  final String checkpointId;
  final String bossSpawnId;
  final String exitId;
  final String? rescueId;
  final String? scoutId;
  final String? survivorId;
  final String? rescueMessageId;
  final String? trialCampId;
  final String? trialQuestId;
  bool get hasTrial => trialCampId != null || trialQuestId != null;
  final int trialXp;
  final double roomRadius;
  final bool preSpawn;

  List<String> get path => [
    'start',
    ...rooms,
    checkpointId,
    bossSpawnId,
    exitId,
  ];

  bool fits(WorldMap map) {
    if (!map.isDungeon || !map.combat || map.id != mapId) return false;
    WorldPosition? prior;
    final positions = <(double, double)>{};
    for (final id in [...path, ?rescueId]) {
      final p = map.spawnPoints[id];
      if (p == null ||
          !map.canPlaceEntrance(p) ||
          !map.allowsCombat(p.x, p.y) ||
          !positions.add((p.x, p.y))) {
        return false;
      }
      if (id == rescueId) prior = map.spawnPoints[checkpointId];
      if (prior != null && !map.clearCombatPath(prior.x, prior.y, p.x, p.y)) {
        return false;
      }
      prior = p;
    }
    return true;
  }

  static DungeonRoute parse(Map<String, dynamic> gate) {
    final row = gate['dungeon'];
    Never invalid() => throw const FormatException('Invalid dungeon route');
    if (row is! Map<String, dynamic> || gate['entrance'] == null) invalid();
    String location(Object? value) {
      if (value is! String || !RegExp(r'^[a-z0-9_]{1,80}$').hasMatch(value)) {
        invalid();
      }
      return value;
    }

    String? reference(String key) {
      final value = row[key];
      if (value == null) return null;
      if (value is! String ||
          !RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(value)) {
        invalid();
      }
      return value;
    }

    final trial = reference('trialCampId');
    final report = reference('trialQuestId');
    final xp = row['trialXp'] ?? 0;
    if (xp is! int || xp < 0 || xp > 10000000 ||
        (trial == null && report == null && row['trialXp'] != null)) {
      invalid();
    }
    final rawRadius = row['roomRadius'];
    final roomRadius = rawRadius == null
        ? 4.5
        : (rawRadius is num && rawRadius.isFinite && rawRadius >= 2 && rawRadius <= 24)
            ? rawRadius.toDouble()
            : invalid();
    final rawPreSpawn = row['preSpawn'];
    if (rawPreSpawn != null && rawPreSpawn is! bool) invalid();
    final route = DungeonRoute(
      mapId: location(row['mapId']),
      rooms: List.unmodifiable(
        (gate['waves'] as List).map((w) => location(w['spawnId'])),
      ),
      checkpointId: location(row['checkpointId']),
      bossSpawnId: location(row['bossSpawnId']),
      exitId: location(row['exitId']),
      rescueId: row['rescueId'] == null ? null : location(row['rescueId']),
      scoutId: reference('scoutId'),
      survivorId: reference('survivorId'),
      rescueMessageId: reference('rescueMessageId'),
      trialCampId: trial,
      trialQuestId: report,
      trialXp: xp,
      roomRadius: roomRadius,
      preSpawn: rawPreSpawn == true,
    );
    final keys = [...route.path, ?route.rescueId];
    if (keys.toSet().length != keys.length ||
        (route.rescueId == null &&
            (route.survivorId != null || route.rescueMessageId != null))) {
      invalid();
    }
    return route;
  }
}

class DungeonSiteDef {
  const DungeonSiteDef({
    required this.id,
    required this.rank,
    required this.entrance,
    required this.dungeon,
    required this.encounter,
  });

  final String id;
  final GateRank rank;
  final TimedEntrance entrance;
  final DungeonRoute dungeon;
  final EncounterDef encounter;
}

class CampDef {
  const CampDef({
    required this.id,
    required this.mapId,
    required this.spawnId,
    required this.rank,
    required this.radius,
    required this.respawnSeconds,
    required this.encounter,
    required this.packSpawns,
    required this.patrols,
    required this.clues,
    this.alarmId,
    this.reinforcements = 2,
    this.scoutId,
  });

  final String id;
  final String mapId;
  final String spawnId;
  final GateRank rank;
  final double radius;
  final int respawnSeconds;
  final EncounterDef encounter;
  final List<String> packSpawns;
  final List<String?> patrols;
  final List<String> clues;
  final String? alarmId;
  final int reinforcements;
  final String? scoutId;

  bool fits(WorldMap map) {
    if (map.isDungeon || map.id != mapId || !map.combat) return false;
    final center = map.spawnPoints[spawnId];
    if (center == null) return false;
    for (final key in {
      spawnId,
      ...packSpawns,
      ...patrols.whereType<String>(),
      ?alarmId,
    }) {
      final p = map.spawnPoints[key];
      if (p == null || !map.canPlaceEntrance(p) || !map.allowsCombat(p.x, p.y)) {
        return false;
      }
      final dx = p.x - center.x, dy = p.y - center.y;
      if (dx * dx + dy * dy > radius * radius) return false;
    }
    return clues.isEmpty ||
        (map.discoveryRadius > 0 &&
            clues.every(
              (id) => map.landmarks.any((marker) => marker.id == id),
            ));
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
    this.towerBands = const {},
    this.bindings = const {},
    this.quests = const [],
    this.npcs = const [],
    this.entrances = const [],
    this.camps = const {},
    this.dungeons = const {},
    this.dungeonSites = const {},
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
  final Map<String, TowerBand> towerBands;
  TowerBand? towerBandAt(int floor) =>
      towerBands.values.where((band) => band.exact && band.covers(floor)).firstOrNull ??
      towerBands.values.where((band) => band.covers(floor)).firstOrNull;
  final Map<SkillId, EngineSkillDef> bindings;
  final List<QuestDef> quests;
  final List<EngineNpc> npcs;
  final List<TimedEntrance> entrances;
  bool get hasGateJournal => entrances.any((gate) => gate.pool.isNotEmpty);
  final Map<String, CampDef> camps;
  final Map<GateRank, DungeonRoute> dungeons;
  final Map<String, DungeonSiteDef> dungeonSites;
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

  bool get requiresBuild19 => dungeonSites.isNotEmpty;

  bool get requiresBuild18 => towerBands.isNotEmpty ||
      dungeons.values.any((d) => d.hasTrial);

  bool get requiresBuild17 =>
      camps.isNotEmpty ||
      dungeons.isNotEmpty ||
      quests.any((q) => q.metric == QuestMetric.clearGateRank);

  bool get requiresBuild16 =>
      encounters.isNotEmpty ||
      towerEncounters.isNotEmpty ||
      bindings.isNotEmpty ||
      quests.isNotEmpty ||
      npcs.isNotEmpty ||
      hudPreset != 'standard' ||
      entrances.isNotEmpty ||
      events.isNotEmpty ||
      hudTheme != HudTheme.standard ||
      menuOrder != MenuOrder.standard ||
      achievements.isNotEmpty ||
      codex.isNotEmpty ||
      hudAnchors.isNotEmpty ||
      largeActionLabels;

  void checkWorld(Map<String, WorldMap> maps) {
    resolveGateQuests(maps);
    for (final band in towerBands.values) {
      final arena = band.arena;
      if (arena == null) continue;
      final map = maps[arena.mapId];
      if (map == null || !arena.fits(map)) {
        throw FormatException('Invalid or obstructed Tower arena: ${arena.mapId}');
      }
    }
    for (final route in dungeons.values) {
      final map = maps[route.mapId];
      if (map == null || !route.fits(map)) {
        throw FormatException(
          'Invalid or obstructed dungeon route: ${route.mapId}',
        );
      }
    }
    for (final site in dungeonSites.values) {
      final map = maps[site.dungeon.mapId];
      if (map == null || !site.dungeon.fits(map)) {
        throw FormatException(
          'Invalid or obstructed dungeon site: ${site.id} (${site.dungeon.mapId})',
        );
      }
      final entryMap = maps[site.entrance.map];
      final entryPt = entryMap?.spawnPoints[site.entrance.spawn];
      if (entryMap == null || entryMap.isDungeon || entryPt == null ||
          !entryMap.canPlaceEntrance(entryPt)) {
        throw FormatException('Invalid dungeon site entrance: ${site.id}');
      }
    }
    final centers = <(String, double, double)>{};
    for (final camp in camps.values) {
      final map = maps[camp.mapId];
      if (map == null || !camp.fits(map)) {
        throw FormatException('Invalid camp location or clue: ${camp.id}');
      }
      final p = map.spawnPoints[camp.spawnId]!;
      if (!centers.add((map.id, p.x, p.y))) {
        throw FormatException('Overlapping camp centers: ${camp.id}');
      }
    }
    for (final event in events) {
      if (event.map != null && maps[event.map]?.isDungeon != false) {
        throw FormatException('Missing story map: ${event.map}');
      }
    }
    final markers = <(String, WorldPosition, bool)>[];
    for (final gate in entrances) {
      final map = maps[gate.map];
      final point = map?.spawnPoints[gate.spawn];
      if (map == null ||
          map.isDungeon ||
          point == null ||
          !map.canPlaceEntrance(point)) {
        throw FormatException('Missing or blocked entrance: ${gate.id}');
      }
      final roaming = gate.pool.isNotEmpty;
      final locations = roaming
          ? gate.pool
          : [GateLocation(gate.map, gate.spawn, 1, gate.spawn)];
      for (final location in locations) {
        final region = maps[location.map];
        if (roaming && !location.fits(region)) {
          throw FormatException('Unsafe Gate marker: ${location.key}');
        }
        final pos = region!.spawnPoints[location.spawn]!;
        for (final (mapId, other, moving) in markers) {
          if (location.map != mapId) continue;
          final dx = pos.x - other.x, dy = pos.y - other.y;
          if (dx * dx + dy * dy <= (roaming || moving ? 16 : 0)) {
            throw FormatException('Overlapping entrances: ${gate.id}');
          }
        }
        markers.add((location.map, pos, roaming));
      }
    }
    for (final npc in npcs) {
      final map = maps[npc.map];
      final spawn = map?.spawnPoints[npc.spawn];
      if (map == null || map.isDungeon || spawn == null) {
        throw FormatException('Missing NPC spawn: ${npc.map} / ${npc.spawn}');
      }
      if (entrances.any((gate) => gate.guide?.npcId == npc.prefab.id) &&
          !map.canPlaceEntrance(spawn)) {
        throw FormatException('Blocked city guide: ${npc.prefab.id}');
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
    Map<String, EnginePrefabDef> prefabs, {
    bool hasCaptain = true,
  }) {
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
    final boss = enemy(gate['bossId'] ?? 'boss', boss: true);
    final encounter = EncounterDef(
      id: id,
      layoutSeed: seed as int?,
      layout: layout,
      waves: List.unmodifiable(waves),
      bossId: hasCaptain ? boss : null,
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
    final dungeons = <GateRank, DungeonRoute>{};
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
          if (gateObj['enabled'] == true && gateObj['dungeon'] != null) {
            dungeons[rank] = DungeonRoute.parse(gateObj);
          }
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
      npcs.add(
        EngineNpc(
          prefab,
          map,
          spawn,
          message.single,
          _optDouble(source['talkRadius'], 0.5, 10, 'talkRadius') ?? 2,
        ),
      );
    }
    final camps = _parseCamps(decoded['camps'], prefabs, npcs);
    final dungeonSites = _parseDungeonSites(decoded['dungeonSites'], prefabs);
    final survivors = <String>{};
    final maps = <String>{};
    for (final entry in dungeons.entries) {
      final route = entry.value;
      if ((route.hasTrial && entry.key == GateRank.red) ||
          (route.trialCampId != null && !camps.containsKey(route.trialCampId))) {
        throw FormatException('Invalid field trial: ${entry.key.name}');
      }
      if (!maps.add(route.mapId) ||
          (route.survivorId != null && !survivors.add(route.survivorId!)) ||
          [route.scoutId, route.survivorId].whereType<String>().any(
            (id) => !npcs.any((n) => n.prefab.id == id),
          ) ||
          (route.rescueMessageId != null &&
              messages.where((m) => m.id == route.rescueMessageId).length !=
                  1)) {
        throw FormatException('Invalid dungeon references: ${route.mapId}');
      }
    }
    if (dungeons.values.any((d) => survivors.contains(d.scoutId)) ||
        camps.values.any((c) => survivors.contains(c.scoutId))) {
      throw const FormatException(
        'A quest giver must be visible before rescue.',
      );
    }
    for (final gate in entrances.where((entry) => entry.pool.isNotEmpty)) {
      if (!dungeons.containsKey(gate.rank)) {
        throw const FormatException('A roaming Gate requires a dungeon.');
      }
      final guide = gate.guide;
      if (guide != null &&
          (survivors.contains(guide.npcId) ||
              !npcs.any(
                (n) => n.map == cityMapId && n.prefab.id == guide.npcId,
              ))) {
        throw FormatException('Missing city guide: ${guide.npcId}');
      }
    }
    final quests = _parseQuests(decoded['quests'] ?? const [], messages, camps);
    for (final entry in dungeons.entries) {
      final report = entry.value.trialQuestId;
      if (report != null && !quests.any((q) =>
          q.id == 'studio.$report' && q.metric == QuestMetric.reportDungeon &&
          q.gateRank == entry.key)) {
        throw FormatException('Invalid trial report: $report');
      }
    }
    for (final q in quests.where(
      (q) => q.metric == QuestMetric.reportDungeon,
    )) {
      if (dungeons[q.gateRank]?.scoutId == null ||
          q.messageId == null ||
          q.target != 1) {
        throw FormatException('Invalid dungeon report: ${q.id}');
      }
    }
    return EngineConfig(
      schemaVersion: schemaVersion,
      revision: revision,
      prefabs: Map.unmodifiable(prefabs),
      skills: Map.unmodifiable(skills),
      waves: Map.unmodifiable(waves),
      encounters: Map.unmodifiable(encounters),
      towerEncounters: Map.unmodifiable(tower),
      towerBands: TowerBand.parse(decoded['towerBands']),
      bindings: Map.unmodifiable(bindings),
      npcs: List.unmodifiable(npcs),
      achievements: List.unmodifiable(achievements),
      codex: List.unmodifiable(codex),
      hudTheme: hudTheme,
      menuOrder: menuOrder,
      entrances: List.unmodifiable(entrances),
      camps: camps,
      dungeons: Map.unmodifiable(dungeons),
      dungeonSites: dungeonSites,
      events: List.unmodifiable(events),
      hudPreset: hudPreset,
      hudAnchors: Map.unmodifiable(anchors),
      largeActionLabels: largeLabels,
      quests: quests,
      systemMessages: List.unmodifiable(messages),
    );
  }

  static Map<String, DungeonSiteDef> _parseDungeonSites(
    Object? raw,
    Map<String, EnginePrefabDef> prefabs,
  ) {
    if (raw == null) return const {};
    if (raw is! Map || raw.length > 64) {
      throw const FormatException('Invalid dungeonSites map.');
    }
    final result = <String, DungeonSiteDef>{};
    final validId = RegExp(r'^[a-z][a-z0-9_]{0,47}$');
    for (final entry in raw.entries) {
      final id = entry.key;
      final row = entry.value;
      if (id is! String || !validId.hasMatch(id) || row is! Map<String, dynamic>) {
        throw FormatException('Invalid dungeonSite: $id');
      }
      if (row['enabled'] != true) continue;
      final rank = GateRank.values.asNameMap()[row['rank']];
      if (rank == null || row['entrance'] == null || row['dungeon'] == null) {
        throw FormatException('Incomplete dungeonSite: $id');
      }
      final entrance = TimedEntrance.parse(rank, row['entrance'], siteId: id);
      final dungeon = DungeonRoute.parse(row);
      final encounter = _encounter('site.$id', row, prefabs);
      result[id] = DungeonSiteDef(
        id: id,
        rank: rank,
        entrance: entrance,
        dungeon: dungeon,
        encounter: encounter,
      );
    }
    return Map.unmodifiable(result);
  }

  static Map<String, CampDef> _parseCamps(
    Object? raw,
    Map<String, EnginePrefabDef> prefabs,
    List<EngineNpc> npcs,
  ) {
    if (raw == null) return const {};
    if (raw is! Map<String, dynamic> || raw.length > 64) {
      throw const FormatException('Invalid camp table');
    }
    final result = <String, CampDef>{};
    for (final entry in raw.entries) {
      final id = entry.key;
      final row = entry.value;
      Never invalid() => throw FormatException('Invalid camp: $id');
      if (!RegExp(r'^[a-z][a-z0-9_]{0,47}$').hasMatch(id) ||
          row is! Map<String, dynamic> ||
          row['enabled'] is! bool) {
        invalid();
      }
      if (row['enabled'] != true) continue;
      String location(Object? value) {
        if (value is! String || !RegExp(r'^[a-z0-9_]{1,80}$').hasMatch(value)) {
          invalid();
        }
        return value;
      }

      final rank = GateRank.values.asNameMap()[row['rank'] ?? 'e'];
      final seconds = row['respawnSeconds'] ?? 120;
      final extra = row['reinforcements'] ?? 2;
      final scout = row['scoutId'];
      final hasCaptain =
          row.containsKey('captainEnabled') ? row['captainEnabled'] : true;
      if (extra is! int ||
          extra < 1 ||
          extra > 6 ||
          hasCaptain is! bool ||
          (scout != null && !npcs.any((npc) => npc.prefab.id == scout))) {
        invalid();
      }
      final clues = row['clues'] ?? const [];
      if (rank == null ||
          seconds is! int ||
          seconds < 1 ||
          seconds > 86400 ||
          clues is! List ||
          clues.length > 8 ||
          clues.toSet().length != clues.length ||
          clues.any(
            (id) =>
                id is! String ||
                !RegExp(r'^landmark_[1-9][0-9]{0,5}$').hasMatch(id),
          )) {
        invalid();
      }
      final encounter = _encounter(id, row, prefabs, hasCaptain: hasCaptain);
      final waves = row['waves'] as List;
      final center = location(row['spawnId']);
      result[id] = CampDef(
        id: id,
        mapId: location(row['mapId']),
        spawnId: center,
        rank: rank,
        radius: _optDouble(row['radius'], 3, 48, 'radius') ?? 10,
        respawnSeconds: seconds,
        encounter: encounter,
        packSpawns: List.unmodifiable(
          waves.map((w) => location(w['spawnId'] ?? center)),
        ),
        patrols: List.unmodifiable(
          waves.map(
            (w) => w['patrolId'] == null ? null : location(w['patrolId']),
          ),
        ),
        alarmId: row['alarmId'] == null ? null : location(row['alarmId']),
        reinforcements: extra,
        scoutId: scout as String?,
        clues: List.unmodifiable(clues.cast<String>()),
      );
    }
    return Map.unmodifiable(result);
  }

  static List<QuestDef> _parseQuests(
    List rows,
    List<EngineSystemMessage> messages,
    Map<String, CampDef> camps,
  ) {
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
      GateRank? rank;
      if (metric == QuestMetric.clearGateRank ||
          metric == QuestMetric.reportDungeon) {
        rank = GateRank.values.asNameMap()[row['gateRank']];
        if (rank == null) invalid('gateRank');
      }
      final camp = metric == QuestMetric.clearCamp
          ? camps[row['campId']]
          : null;
      if (metric == QuestMetric.clearCamp && camp == null) invalid('campId');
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
      quests.add(
        QuestDef(
          id: 'studio.$id',
          code: '+${quests.length + 1}',
          titleEn: text('titleEn', 64),
          titleAr: text('titleAr', 64),
          objectiveEn: text('objectiveEn', 160),
          objectiveAr: text('objectiveAr', 160),
          metric: metric,
          gateRank: rank,
          campId: camp?.id,
          target: camp == null
              ? amount('targetCount', 1000, min: 1)
              : camp.clues.length + 1,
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
        ),
      );
    }
    return List.unmodifiable(quests);
  }
}
