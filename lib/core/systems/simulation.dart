import 'dart:convert';
import 'dart:math';

import '../i18n/app_locale.dart';
import '../models/achievement.dart';
import '../models/commands.dart';
import '../models/economy.dart';
import '../models/encounter_contract.dart';
import '../models/entity.dart';
import '../models/engine_config.dart';
import '../models/enums.dart';
import '../models/game_catalog.dart';
import '../models/item.dart';
import '../models/quest.dart';
import '../models/shadow_unit.dart';
import '../models/solid_zone.dart';
import '../models/stats.dart';
import '../models/world.dart';
import '../models/world_content.dart';
import '../models/world_map.dart';
import '../models/world_map_patch.dart';
import '../models/world_object.dart';
import 'dungeon_generator.dart';

part 'camp_combat.dart';
part 'dungeon_route.dart';
part 'roaming_gates.dart';

class GameSimulation {
  GameSimulation({int seed = 42, this._clock = DateTime.now}) : _rng = Random(seed) {
    _moveToCitySpawn();
    _ensureDailyReset();
    _seedStarterGear();
    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
  }

  final Random _rng;
  final DateTime Function() _clock;
  int _serial = 1;

  String _overworldMapId = cityMapId;
  WorldMapPatch? _mapPatch;
  WorldPosition? _overworldReturnPosition;
  final _discoveredLandmarks = <String, Set<String>>{};

  /// The active overworld map is retained during Gate and Tower runs.
  WorldMap get _overworldMap => _mapFor(_overworldMapId)!;
  /// Returns the player directly to Main City's starting spawn point.
  void resetOverworldPositionToCity() {
    _moveToCitySpawn();
    returnToHub();
  }

  /// Scene maps own their combat rules, including instanced arenas.
  bool get canUseCombatActions =>
      (phase == GamePhase.inDungeon && (!usesSceneMap || sceneMap.allowsCombat(playerX, playerY))) ||
      (phase == GamePhase.hub && _overworldMap.allowsCombat(playerX, playerY));

  _CampRun? _camp;
  final _campRespawns = <String, int>{};
  final _waitForExit = <String>{};
  String? get activeCampId => _camp?.def.id;
  String? get campStatus {
    final run = _camp;
    if (run == null) return null;
    if (run.captain != null) return null;
    return AppLocale.t('camp_pack', {
      'n': '${run.pack + 1}', 'total': '${run.def.packSpawns.length}',
      'foes': '${enemies.length}',
    });
  }

  WorldPosition? get campAlarm {
    final run = _camp;
    if (run == null || run.pack != 0 || run.alarmSilenced || run.engaged) return null;
    return _overworldMap.spawnPoints[run.def.alarmId];
  }

  // Manual steering owns movement until release, then Auto-Battle waits briefly.
  bool _manualMoveHeld = false;
  double _manualMoveOverrideTimer = 0;
  bool _movementSuspended = false;

  void _stopMovement() {
    _manualMoveHeld = false;
    _manualMoveOverrideTimer = 0;
    moveInputX = moveInputY = playerVx = playerVy = 0;
    dashTimer = 0;
  }

  void resetControlInput({required bool suspended}) {
    _movementSuspended = suspended;
    _stopMovement();
  }

  void toggleAutoBattle() {
    autoBattleEnabled = !autoBattleEnabled;
    if (!autoBattleEnabled && !_manualMoveHeld) {
      moveInputX = moveInputY = 0;
    }
    saveVersion++;
  }

  WorldMap get overworldMap => _overworldMap;
  _DungeonRun? _route;
  bool get inMappedGate => _route != null;
  WorldMap? _towerMap;
  bool get usesSceneMap => phase == GamePhase.hub || inMappedGate || _towerMap != null;
  WorldMap get sceneMap => _route?.map ?? _towerMap ?? _overworldMap;
  List<WorldObject> get sceneObjects =>
      sceneMap.isDungeon ? _mapPatch!.objects[sceneMap.id]! : overworldObjects;
  String? get routeObjective => _route?.objective;
  WorldPosition? get routeTarget => _route?.target;
  WorldPosition? get routeRescue => _route?.rescue;
  List<WorldPosition> get routeTrail => _route?.trail ?? const [];
  PlayArea _instanceArea = PlayArea.gate;
  PlayArea get playArea =>
      phase == GamePhase.hub ? PlayArea.overworld : _instanceArea;
  String get overworldRegionId => _overworldMapId;
  List<WorldObject> get overworldObjects => _mapPatch?.objects[_overworldMapId] ??
      WorldCatalog.kInitialWorldContent[_overworldMapId]!.objects;
  int? get mapRevision => _mapPatch?.revision;

  WorldMap? _mapFor(String id) => _mapPatch?.maps[id] ?? worldMaps[id];
  WorldMap? mapForTravel(String id) => _mapFor(id);

  void applyMapPatch(WorldMapPatch? patch) {
    if (phase != GamePhase.hub) return;
    _endGuideArrival();
    _leaveCampMap();
    _mapPatch = patch;
    _gateRulesSource = null;
    _gateRules = const {};
    _discoveredLandmarks.clear();
    if (_mapFor(_overworldMapId)?.isDungeon != false) _overworldMapId = cityMapId;
    final startId = worldMaps[_overworldMapId]?.spawnPoints.keys.first ?? 'start';
    final spawn = _overworldMap.spawnPoints[startId]!;
    final arrival = _overworldMap.arrival(spawn);
    playerX = arrival.x;
    playerY = arrival.y;
    _stopMovement();
  }

  Iterable<MapLandmark> get visibleMapLandmarks => sceneMap.landmarks.where(
    (marker) => marker.always ||
        (_discoveredLandmarks[sceneMap.id]?.contains(marker.id) ?? false) ||
        (phase == GamePhase.hub && _isSavedClue(marker.id)),
  );

  bool _insideNpcZones(EngineNpc npc, ZoneRole role, {required bool fallback}) {
    final layer = _overworldMap.solids;
    var matched = layer is ZoneChunks && layer.hasNamed(role, npc.prefab.id);
    for (final zone in _overworldMap.zonesAt(playerX, playerY)) {
      if (!zone.gameplay || zone.role != role || zone.name != npc.prefab.id) continue;
      matched = true;
      if (zone.overlapsHunter(playerX, playerY)) return true;
    }
    return !matched && fallback;
  }

  Iterable<({EngineNpc npc, WorldPosition point})> get visibleNpcs sync* {
    if (phase != GamePhase.hub) return;
    for (final npc in EngineConfig.active?.npcs ?? const <EngineNpc>[]) {
      if (npc.map != _overworldMapId) continue;
      final rescue = EngineConfig.active!.dungeons.values
          .where((d) => d.survivorId == npc.prefab.id).firstOrNull;
      if (rescue != null && !seenStoryIds.contains('rescue.${rescue.mapId}')) continue;
      final point = _overworldMap.spawnPoints[npc.spawn];
      if (point != null && _insideNpcZones(npc, ZoneRole.spawnZone, fallback: true)) {
        yield (npc: npc, point: point);
      }
    }
  }

  double _explorationTime = 0;
  final _placements = <GateRank, _GatePlacement>{};
  GateRank? _guideArrival;
  int _rideCount = 0;

  Iterable<({TimedEntrance gate, WorldPosition point})> get visibleEntrances sync* {
    if (phase != GamePhase.hub) return;
    final config = EngineConfig.active;
    for (final definition in config?.entrances ?? const <TimedEntrance>[]) {
      final gate = _placedEntrance(definition);
      if (gate == null) continue;
      if (gate.map != _overworldMapId || !gate.visible(_explorationTime)) continue;
      final point = _overworldMap.spawnPoints[gate.spawn];
      if (point != null && _overworldMap.canPlaceEntrance(point)) {
        yield (gate: gate, point: point);
      }
    }
    for (final site in config?.dungeonSites.values ?? const <DungeonSiteDef>[]) {
      final gate = site.entrance;
      if (gate.map != _overworldMapId || !gate.visible(_explorationTime)) continue;
      final point = _overworldMap.spawnPoints[gate.spawn];
      if (point != null && _overworldMap.canPlaceEntrance(point)) {
        yield (gate: gate, point: point);
      }
    }
  }

  TimedEntrance? get nearbyEntrance {
    if (paused || activeStoryTitle != null || nearbyTravelDoor != null) return null;
    TimedEntrance? nearest;
    var distance = 2.0;
    for (final entry in visibleEntrances) {
      final current = _dist(entry.point.x, entry.point.y, playerX, playerY);
      if (current <= distance) {
        nearest = entry.gate;
        distance = current;
      }
    }
    return nearest;
  }

  void _checkStoryEvents() {
    for (final event in EngineConfig.active?.events ?? const <StoryEvent>[]) {
      final eligible = switch (event.trigger) {
        StoryTrigger.map => _overworldMapId == event.map,
        StoryTrigger.level => level >= event.target,
        StoryTrigger.totalGates => economy.totalGatesCleared >= event.target,
        StoryTrigger.itemsCrafted => itemsCrafted >= event.target,
      };
      if (!eligible) continue;
      final msg = event.message;
      final id = 'event.${msg.id}';
      if (seenStoryIds.contains(id) || seenStoryIds.length >= _maxSaveListItems ||
          economy.gold + event.gold > _maxSaveCurrency ||
          economy.gateKeys + event.keys > _maxSaveCurrency) {
        continue;
      }
      economy.gold += event.gold;
      economy.gateKeys += event.keys;
      final body = [
        AppLocale.isAr ? msg.bodyAr : msg.bodyEn,
        if (event.gold > 0) '+${event.gold} ${AppLocale.t('gold')}',
        if (event.keys > 0) '+${event.keys} ${AppLocale.t('keys')}',
      ].join('\n');
      _triggerStoryOnce(id, AppLocale.isAr ? msg.titleAr : msg.titleEn, body);
      _stopMovement();
      saveVersion++;
      return;
    }
  }

  void _checkNpcDialogue() {
    for (final entry in visibleNpcs) {
      final npc = entry.npc;
      final id = 'npc.${npc.prefab.id}';
      if (!_insideNpcZones(npc, ZoneRole.trigger, fallback: _within(entry.point, npc.radius))) continue;
      if (_reportToScout(npc.prefab.id)) return;
      if (seenStoryIds.contains(id)) continue;
      final message = npc.message;
      _triggerStoryOnce(id, AppLocale.isAr ? message.titleAr : message.titleEn,
          AppLocale.isAr ? message.bodyAr : message.bodyEn);
      _stopMovement();
      saveVersion++;
      break;
    }
  }

  bool _within(WorldPosition position, double radius) {
    final dx = position.x - playerX;
    final dy = position.y - playerY;
    return dx * dx + dy * dy <= radius * radius;
  }

  EngineConfig? _gateRulesSource;
  Map<String, String> _gateRules = const {};

  bool isGateVisible(String objectId) {
    if (sceneMap.isDungeon) return true;
    final config = EngineConfig.active;
    if (!identical(config, _gateRulesSource)) {
      _gateRulesSource = config;
      try {
        _gateRules = config?.resolveGateQuests(_mapPatch?.maps ?? worldMaps) ?? const {};
      } on FormatException {
        // Independent feeds can briefly disagree. Preserve a route home.
        _gateRules = const {};
      }
    }
    final quest = _gateRules['$_overworldMapId/$objectId'];
    return quest == null || claimedQuestIds.contains(quest);
  }

  Iterable<TravelDoor> get visibleTravelDoors =>
      sceneMap.isDungeon ? const [] : _overworldMap.travelDoors.where((door) => isGateVisible(door.objectId));

  TravelDoor? get nearbyTravelDoor {
    if (phase != GamePhase.hub || paused) return null;
    for (final door in visibleTravelDoors) {
      if (_within(door.position, door.radius)) return door;
    }
    return null;
  }

  void _travel(String? doorId) {
    final door = nearbyTravelDoor;
    if (door == null || door.id != doorId) return;
    final destination = _mapFor(door.targetMapId);
    final spawn = destination?.spawnPoints[door.targetSpawnId];
    if (destination == null || spawn == null) {
      return;
    }
    _leaveCampMap();
    _endGuideArrival();
    _overworldMapId = destination.id;
    final arrival = destination.arrival(spawn);
    playerX = arrival.x;
    playerY = arrival.y;
    _stopMovement();
  }

  void _endGuideArrival() {
    if (_guideArrival == null) return;
    _guideArrival = null;
    saveVersion++;
  }

  void _moveToCitySpawn() {
    _endGuideArrival();
    _leaveCampMap();
    _overworldMapId = cityMapId;
    final spawn = _overworldMap.spawnPoints[startingSpawnId]!;
    final arrival = _overworldMap.arrival(spawn);
    playerX = arrival.x;
    playerY = arrival.y;
    _stopMovement();
    _overworldReturnPosition = null;
  }

  // Game phase & arena
  GamePhase phase = GamePhase.hub;
  GateRank currentRank = GateRank.e;
  DungeonLayout layout = DungeonGenerator.generate(GateRank.e, seed: 101);
  int currentWave = 0;
  double worldTime = 0;

  // Player state
  double playerX = 0;
  double playerY = 0;
  double playerVx = 0;
  double playerVy = 0;
  double moveInputX = 0;
  double moveInputY = 0;
  double facingX = 1;
  double facingY = 0;
  static const double _dashDuration = 0.2;
  double? _dashRange;
  double dashTimer = 0;
  double dashDirX = 1;
  double dashDirY = 0;
  double playerFlash = 0;
  double playerAnimPhase = 0;
  double playerSquash = 1.0;

  // Juice
  double hitStopTimer = 0;
  double shakeIntensity = 0;
  int comboCount = 0;
  double comboTimer = 0;

  // Progression & build (Starts at Lv.0 per the Master Game Bible!)
  int level = 0;
  static const int maxSkillRank = 10;

  static int skillMaxRank(SkillNode node) =>
      GameCatalog.active?.skills[node.name]?.maxRank ?? maxSkillRank;

  static const List<int> bestiaryMilestones = [50, 250, 1000, 3500, 10000];

  /// Runtime-only animation state emitted on skill casts/dash/arise for master sprite sheets.
  String? playerActionState;
  final List<CombatEffect> combatEffects = [];

  void _effect(String slot, double x, double y, double size) {
    if (combatEffects.length >= 32) combatEffects.removeAt(0);
    combatEffects.add(CombatEffect(slot, x, y, size));
  }
  double playerActionTimer = 0;
  double playerActionElapsed = 0;

  void _triggerPlayerAction(String state, double duration) {
    playerActionState = state;
    playerActionTimer = duration;
    playerActionElapsed = 0;
  }

  /// Optional audio callback bound by the Flutter controller (keeps core pure-Dart).
  static void Function(String clip)? onSfx;

  int xp = 0;
  int masteryRank = 0;
  int masteryXp = 0;
  final Map<String, int> bestiaryKills = {};
  int statPoints = 5;
  int skillPoints = 1;
  final Map<SkillNode, int> skillRanks = {
    for (final n in SkillNode.values) n: 0,
  };
  /// Earned rank, including ranks temporarily inactive under a lower cap.
  int skillRank(SkillNode node) => skillRanks[node] ?? 0;

  int classSkillLimit(SkillNode node) =>
      GameCatalog.active?.skills[node.name]?.classCaps[hunterClass] ?? skillMaxRank(node);

  int effectiveSkillRank(SkillNode node) => min(skillRank(node), classSkillLimit(node));

  // Prerequisites apply to future purchases. Already-earned ranks remain usable.
  SkillNode? missingPrerequisite(SkillNode node) {
    final parent = GameCatalog.active?.skills[node.name]?.requiresNode;
    return parent != null && skillRank(parent) == 0 ? parent : null;
  }

  int get masteryXpToNext => 120 + masteryRank * 45;
  double get masteryAttackBonus => masteryRank * 0.002;
  double get masteryHpBonus => masteryRank * 0.002;

  /// Permanent damage bonus vs [kind] from Bestiary kill milestones (+0.6% each).
  double bestiaryBonusFor(EnemyKind kind) {
    final kills = bestiaryKills[kind.name] ?? 0;
    var tiers = 0;
    for (final m in bestiaryMilestones) {
      if (kills >= m) tiers++;
    }
    return tiers * 0.006;
  }
  HunterClass hunterClass = HunterClass.novice;
  String? classDesignId;

  ClassDesign? get classDesign {
    final design = GameCatalog.active?.classes[classDesignId];
    return design != null && design.base == hunterClass && level >= design.unlockLevel
        ? design : null;
  }

  String get className => classDesign?.name.localized(AppLocale.isAr) ??
      AppLocale.t('class_${hunterClass.name}');

  Iterable<GearSet> get activeGearSets sync* {
    final catalog = GameCatalog.active;
    if (catalog == null || catalog.sets.isEmpty) return;
    final counts = <String, int>{};
    for (final item in equipped.values) {
      final id = item.design?.setId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    for (final entry in counts.entries) {
      final set = catalog.sets[entry.key];
      if (set != null && entry.value >= set.pieces) yield set;
    }
  }

  SubEvolution subEvolution = SubEvolution.none;
  HunterStats baseStats = const HunterStats();

  /// Rotating Weekly Red Gate Affix (deterministic by week number).
  WeeklyAffix get currentWeeklyAffix {
    final week =
        _clock().millisecondsSinceEpoch ~/ (1000 * 60 * 60 * 24 * 7);
    return WeeklyAffix.values[week % WeeklyAffix.values.length];
  }

  final Map<EquipmentSlot, GearItem> equipped = {};
  final List<GearItem> inventory = [];
  late DerivedStats derived;
  GameCatalog? _derivedCatalog;
  double playerHp = 200;
  double playerMp = 100;

  final Map<SkillId, double> skillCooldowns = {
    for (final s in SkillId.values) s: 0.0,
  };

  // Economy & live-ops ready state
  final EconomyState economy = EconomyState();
  final List<GearItem> lastRunLoot = [];
  String statusBanner = AppLocale.t('b_awakened');
  double statusBannerTimer = 4.0;

  // Active dungeon entities
  void Function(double amount)? onBossDamaged;
  final List<EnemyEntity> enemies = [];
  final List<ShadowUnit> shadows = [];
  final List<ExtractableCorpse> corpses = [];
  final List<Projectile> projectiles = [];
  final List<SlashArc> slashArcs = [];
  final List<AfterImage> afterImages = [];
  final List<Particle> particles = [];
  final List<FloatingText> floatingTexts = [];
  final List<TelegraphZone> telegraphs = [];
  final List<HazardZone> hazards = [];
  final List<ResourceNode> resourceNodes = [];
  final Map<String, RemoteHunter> remoteHunters = {};
  int _bossPatternIndex = 0;
  bool _bossEnragedBannerShown = false;
  EngineConfig? _gateConfig;
  DungeonSiteDef? _activeSite;
  EncounterDef? get _encounter => switch (playArea) {
    PlayArea.overworld => _camp?.def.encounter,
    PlayArea.tower => _gateConfig?.towerEncounters[currentRank],
    PlayArea.gate => _activeSite?.encounter ?? _gateConfig?.encounters[currentRank],
  };
  int _spawnCursor = 0;

  // Ordered Quest Book tracking
  int nodesGathered = 0;
  int enemiesSlain = 0;
  int statPointsSpent = 0;
  int shadowsExtracted = 0;
  int itemsCrafted = 0;
  int dcGatesCleared = 0;
  final Set<String> claimedQuestIds = {};

  List<QuestDef> get availableQuests {
    final extra = EngineConfig.active?.quests;
    if (extra == null || extra.isEmpty) return QuestDef.catalog;
    return [
      ...QuestDef.catalog,
      for (final q in extra)
        if (claimedQuestIds.contains(q.id) ||
            (_hasCampBriefing(q) &&
             (q.requiresQuest == null || claimedQuestIds.contains(q.requiresQuest)) &&
             (q.choiceGroup == null || !claimedQuestIds.contains('choice.${q.choiceGroup}'))))
          q,
    ];
  }

  String questTitle(QuestDef q) =>
      (AppLocale.isAr ? q.titleAr : q.titleEn) ?? AppLocale.t('${q.id}_title');

  String questObjective(QuestDef q) =>
      (AppLocale.isAr ? q.objectiveAr : q.objectiveEn) ?? AppLocale.t('${q.id}_desc');

  String questRewards(QuestDef q) => [
    if (q.rewardSilver > 0) '+${q.rewardSilver}${AppLocale.t('silver_short')}',
    if (q.rewardGold > 0) '+${q.rewardGold}${AppLocale.t('gold_short')}',
    if (q.rewardCrystals > 0) '+${q.rewardCrystals}${AppLocale.t('crystals_short')}',
    if (q.rewardShards > 0) '+${q.rewardShards} ${AppLocale.t('shards')}',
    if (q.rewardKeys > 0) '+${q.rewardKeys}${AppLocale.t('keys_short')}',
  ].join(' ');

  int questProgress(QuestDef q) => switch (q.metric) {
    QuestMetric.gatherNodes => nodesGathered,
    QuestMetric.slayEnemies => enemiesSlain,
    QuestMetric.clearGates => economy.totalGatesCleared,
    QuestMetric.clearGateRank => economy.gateClears[q.gateRank?.name] ?? 0,
    QuestMetric.clearCamp => _campProgress(q.campId),
    QuestMetric.reportDungeon => seenStoryIds.contains('report.${q.id}') ? 1 : 0,
    QuestMetric.spendStats => statPointsSpent,
    QuestMetric.extractShadows => shadowsExtracted,
    QuestMetric.craftGear => itemsCrafted,
    QuestMetric.clearDCGate => dcGatesCleared,
    QuestMetric.clearRedGate => economy.redGatesCleared,
  };

  // Daily System Trials & Streak (GDD Â§10.2)
  String dailyDateKey = '';
  int dailyKills = 0;
  int dailyGathers = 0;
  int dailyGates = 0;
  bool dailyTrialClaimed = false;
  int dailyStreak = 0;

  void _ensureDailyReset({DateTime? now}) {
    ensureDailyReset(now: now);
  }

  /// Resets daily counters when the local calendar date changes.
  /// Resets [dailyStreak] to 0 if more than 1 calendar day was skipped.
  ///
  /// Day differences are computed from UTC-normalized calendar dates so DST
  /// transitions (23h/25h local days) cannot affect streak resets.
  void ensureDailyReset({DateTime? now}) {
    final current = now ?? _clock();
    final today = DateTime(current.year, current.month, current.day);
    final key = '${today.year}-${today.month}-${today.day}';
    if (dailyDateKey == key) return;

    if (dailyDateKey.isNotEmpty) {
      final parts = dailyDateKey.split('-');
      var validDate = parts.length == 3;
      DateTime? lastDate;
      if (validDate) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y == null || m == null || d == null || y < 1 || y > 9999) {
          validDate = false;
        } else {
          final candidate = DateTime.utc(y, m, d);
          if (candidate.year != y ||
              candidate.month != m ||
              candidate.day != d) {
            validDate = false;
          } else {
            lastDate = candidate;
          }
        }
      }
      if (!validDate || lastDate == null) {
        dailyStreak = 0;
      } else {
        final todayUtc = DateTime.utc(today.year, today.month, today.day);
        final dayDiff = todayUtc.difference(lastDate).inDays;
        if (dayDiff > 1) {
          dailyStreak = 0;
        }
        // dayDiff == 1 preserves streak; negative (clock moved backwards)
        // also preserves the streak while counters reset for the new date.
      }
    }

    dailyDateKey = key;
    dailyKills = 0;
    dailyGathers = 0;
    dailyGates = 0;
    dailyTrialClaimed = false;
    economy.dailyClaimed = false;
  }

  bool get dailyTrialReady =>
      !dailyTrialClaimed &&
      dailyKills >= 10 &&
      dailyGathers >= 3 &&
      dailyGates >= 1;

  // Achievements tracking
  final Set<String> claimedAchievementIds = {};

  int achievementProgress(AchievementDef a) => switch (a.metric) {
    AchievementMetric.level => level,
    AchievementMetric.totalGates => economy.totalGatesCleared,
    AchievementMetric.enemiesSlain => enemiesSlain,
    AchievementMetric.shadowsExtracted => shadowsExtracted,
    AchievementMetric.bestTowerFloor => bestTowerFloor,
    AchievementMetric.dailyStreak => dailyStreak,
    AchievementMetric.itemsCrafted => itemsCrafted,
  };

  List<AchievementDef> get achievements {
    final extra = EngineConfig.active?.achievements;
    if (extra == null || extra.isEmpty) return AchievementDef.catalog;
    return [...AchievementDef.catalog, ...extra];
  }

  bool get hasClaimableAchievement => achievements.any(
    (a) =>
        !claimedAchievementIds.contains(a.id) &&
        achievementProgress(a) >= a.target,
  );

  bool get hasClaimableQuest =>
      dailyTrialReady ||
      hasClaimableAchievement ||
      availableQuests.any(
        (q) => !claimedQuestIds.contains(q.id) && questProgress(q) >= q.target,
      );

  // Runtime flags (Phase A: Pause + Debug + Settings)
  bool paused = false;
  bool showDebugHitboxes = false;
  bool devModeEnabled = false;
  bool autoAimEnabled = true;
  bool hapticsEnabled = true;
  bool sfxEnabled = true;
  bool autoBattleEnabled = false;

  /// Exposed for deterministic tests verifying sequence persistence.
  int get nextSerial => _serial;

  // Infinite Abyss Tower (Step 4)
  bool get inTowerMode => playArea == PlayArea.tower;
  int currentTowerFloor = 1;
  int bestTowerFloor = 0;
  int _enteredFloor = 1;
  int get displayedTowerFloor => inTowerMode ? _enteredFloor : currentTowerFloor;
  TowerBand? _towerBand;
  double get _towerScale =>
      0.8 + min(_enteredFloor, _towerBand?.difficultyCap ?? _maxSaveFloor) * 0.28;

  WorldPosition? _towerSpawn(int index, {required bool boss}) {
    final map = _towerMap;
    if (map == null) return null;
    final arena = _towerBand!.arena!;
    final points = arena.enemySpawns;
    return map.spawnPoints[boss ? arena.bossSpawnId : points[index % points.length]];
  }

  // Story System Dialogs (Phase B)
  final Set<String> seenStoryIds = {};
  String? activeStoryTitle;
  String? activeStoryBody;
  int saveVersion = 0; // incremented on meaningful state change for auto-save

  /// Last import validation/application error; null after a successful import.
  String? lastImportError;

  /// Validates a raw version-1 save JSON string without mutating any state.
  /// Returns null when valid, or a human-readable error message.
  static String? validateSaveJson(String raw) {
    try {
      _ParsedSave.parse(raw);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  EnemyEntity? get activeBoss {
    for (final e in enemies) {
      if (e.kind.isBoss) return e;
    }
    return null;
  }

  String get currentStoryHint {
    if (economy.totalGatesCleared == 0) {
      return 'Prologue: Clear the E-Rank Goblin Gate to awaken your power.';
    }
    if (economy.totalGatesCleared < 3) {
      return 'Act I: Extract a Shadow (ARISE) and challenge D/C-Rank Gates.';
    }
    if (economy.redGatesCleared == 0) {
      return 'Act IIâ€“IV: Push toward S-Rank & survive a Red Gate: Abyss.';
    }
    return 'Season Ready: Master Red Gates & prepare your Shadow Army for Co-op Raids.';
  }

  int get xpToNextLevel => _levelCost(level);
  static int _levelCost(int level) =>
      level == 0 ? 180 : (220 + (110 * level) + (42 * pow(level, 2.15))).round();
  double get xpRatio => (xp / xpToNextLevel).clamp(0.0, 1.0);
  int get powerScore {
    var score =
        (level * 40) +
        ((baseStats.str +
                baseStats.agi +
                baseStats.vit +
                baseStats.intl +
                baseStats.per) *
            6);
    for (final item in equipped.values) {
      score += item.powerScore;
    }
    return score + shadows.length * 45;
  }

  /// Runtime-only boss extraction pity tokens (`3` = +25% next Boss ARISE attempt).
  int bossEssence = 0;
  ShadowFormation shadowFormation = ShadowFormation.balanced;

  Iterable<ShadowUnit> get deployedShadows =>
      shadows.where((s) => s.deployed && s.alive);

  bool get canAriseNearby {
    for (final c in corpses) {
      final d = _dist(playerX, playerY, c.x, c.y);
      if (d <= 3.2 && _clearShot(playerX, playerY, c.x, c.y)) return true;
    }
    return false;
  }

  /// True when the single `ARISE` button has a valid extract, summon, or recall action.
  bool get canUseAriseButton {
    if (canAriseNearby) return true;
    if (!canUseCombatActions) return false;
    return shadows.isNotEmpty;
  }

  void _recallAllShadows({bool refundMana = false}) {
    var refunded = 0.0;
    for (final s in shadows) {
      if (s.deployed) {
        if (refundMana && s.alive) {
          refunded += s.summonManaCost * 0.30 * (s.hp / max(1.0, s.maxHp));
        }
        s.deployed = false;
        _burstParticles(s.x, s.y, 0xFF7C3AED, 6);
      }
    }
    if (refunded > 0) {
      playerMp = min(derived.maxMp, playerMp + refunded);
    }
    for (final e in enemies) {
      e.aggroShadowId = null;
      e.aggroTimer = 0;
    }
  }

  double _shadowManaDiscount() {
    if (subEvolution == SubEvolution.soulReaper ||
        subEvolution == SubEvolution.legionCommander) {
      return 0.80;
    }
    return 1.0;
  }

  void _summonShadowById(String id, {double bundleMult = 1.0}) {
    if (!canUseCombatActions) return;
    ShadowUnit? target;
    for (final s in shadows) {
      if (s.id == id) {
        target = s;
        break;
      }
    }
    if (target == null || target.deployed) return;
    final activeCount = deployedShadows.length;
    if (activeCount >= derived.maxShadows) {
      _banner(AppLocale.t('b_shadow_full', {'m': '${derived.maxShadows}'}));
      return;
    }
    final revivePenalty = target.isOnReviveCooldown ? 1.5 : 1.0;
    final mpCost = (target.summonManaCost * _shadowManaDiscount() * revivePenalty * bundleMult).round();
    if (playerMp < mpCost) {
      _banner(AppLocale.t('b_no_mana'));
      return;
    }
    playerMp -= mpCost;
    target.deployed = true;
    target.reviveTimer = 0;
    target.hp = target.maxHp;
    final angle = activeCount * 1.1;
    final position = _resolveActor(playerX, playerY,
        playerX + cos(angle) * 1.4, playerY + sin(angle) * 1.1, 0.3);
    target.x = position.x;
    target.y = position.y;
    onSfx?.call('arise');
    _burstParticles(target.x, target.y, target.tier.auraColorHex, 14);
  }

  void _recallShadowById(String id) {
    for (final s in shadows) {
      if (s.id == id && s.deployed) {
        final refund = s.alive ? s.summonManaCost * 0.30 * (s.hp / max(1.0, s.maxHp)) : 0.0;
        playerMp = min(derived.maxMp, playerMp + refund);
        s.deployed = false;
        _burstParticles(s.x, s.y, 0xFF7C3AED, 8);
        for (final e in enemies) {
          if (e.aggroShadowId == s.id) {
            e.aggroShadowId = null;
            e.aggroTimer = 0;
          }
        }
        return;
      }
    }
  }

  void summonAllShadows() {
    if (!canUseCombatActions) return;
    final candidates = shadows.where((s) => !s.deployed && !s.isOnReviveCooldown).toList();
    for (final s in candidates) {
      if (deployedShadows.length >= derived.maxShadows) break;
      _summonShadowById(s.id, bundleMult: 0.85);
    }
  }

  void _dismissShadowById(String id) {
    final idx = shadows.indexWhere((s) => s.id == id);
    if (idx < 0) return;
    final s = shadows[idx];
    if (!_tryCredit(shards: s.dismissShardValue)) return;
    for (final e in enemies) {
      if (e.aggroShadowId == s.id) {
        e.aggroShadowId = null;
        e.aggroTimer = 0;
      }
    }
    shadows.removeAt(idx);
  }

  void _damageShadow(ShadowUnit s, double rawDmg) {
    if (!s.deployed || !s.alive) return;
    final mitigated = max(1.0, rawDmg * (1.0 - s.defensePct));
    s.hp = max(0.0, s.hp - mitigated);
    s.flashTimer = 0.14;
    floatingTexts.add(
      FloatingText(
        x: s.x,
        y: s.y,
        z: 1.4,
        text: '-${mitigated.round()}',
        colorHex: 0xFFC084FC,
      ),
    );
    if (s.hp <= 0) {
      s.deployed = false;
      s.reviveTimer = s.reviveCooldownDuration;
      _burstParticles(s.x, s.y, 0xFF7C3AED, 18);
      for (final e in enemies) {
        if (e.aggroShadowId == s.id) {
          e.aggroShadowId = null;
          e.aggroTimer = 0;
        }
      }
    }
  }

  void _seedStarterGear() {
    equipped[EquipmentSlot.weapon] = GearItem.generate(
      rng: _rng,
      level: 1,
      rarity: ItemRarity.common,
      forcedSlot: EquipmentSlot.weapon,
      serial: _serial++,
    );
    equipped[EquipmentSlot.armor] = GearItem.generate(
      rng: _rng,
      level: 1,
      rarity: ItemRarity.common,
      forcedSlot: EquipmentSlot.armor,
      serial: _serial++,
    );
    equipped[EquipmentSlot.cloak] = GearItem.generate(
      rng: _rng,
      level: 1,
      rarity: ItemRarity.uncommon,
      forcedSlot: EquipmentSlot.cloak,
      serial: _serial++,
    );
  }

  List<String> get activeSetBonusKeys {
    final keys = <String>[];
    final rarePlus = equipped.values
        .where((i) => i.rarity.index >= ItemRarity.rare.index)
        .length;
    final epicPlus = equipped.values
        .where((i) => i.rarity.index >= ItemRarity.epic.index)
        .length;
    if (rarePlus >= 2) keys.add('set_bonus_2');
    if (epicPlus >= 4) keys.add('set_bonus_4');
    if (equipped.length >= 6) keys.add('set_bonus_6');
    return keys;
  }

  void _recomputeDerived() {
    _derivedCatalog = GameCatalog.active;
    var gearStats = const HunterStats(str: 0, agi: 0, vit: 0, intl: 0, per: 0);
    var weaponDmg = 0.0;
    var armorDef = 0.0;
    for (final item in equipped.values) {
      gearStats = gearStats.add(item.bonusStats);
      weaponDmg += item.effectiveDamage;
      armorDef += item.effectiveDefense;
    }
    final rarePlus = equipped.values
        .where((i) => i.rarity.index >= ItemRarity.rare.index)
        .length;
    final epicPlus = equipped.values
        .where((i) => i.rarity.index >= ItemRarity.epic.index)
        .length;
    final baseDerived = DerivedStats.compute(
      base: baseStats,
      gear: gearStats,
      level: level,
      hunterClass: hunterClass,
      weaponDamage: weaponDmg,
      armorDefense: armorDef,
    );
    final bladeRank = effectiveSkillRank(SkillNode.bladeMastery);
    final swiftRank = effectiveSkillRank(SkillNode.shadowSwiftness);
    final vitRank = effectiveSkillRank(SkillNode.ironVitality);
    final arcRank = effectiveSkillRank(SkillNode.arcaneSurge);
    final willRank = effectiveSkillRank(SkillNode.monarchWill);
    final fortRank = effectiveSkillRank(SkillNode.fortuneEye);

    final vitPer = SkillNode.ironVitality.perRankMultiplier;
    final bladePer = SkillNode.bladeMastery.perRankMultiplier;
    final arcPer = SkillNode.arcaneSurge.perRankMultiplier;
    final swiftPer = SkillNode.shadowSwiftness.perRankMultiplier;
    final fortPer = SkillNode.fortuneEye.perRankMultiplier;

    derived = DerivedStats(
      maxHp:
          baseDerived.maxHp *
          (epicPlus >= 4 ? 1.2 : 1.0) *
          (1 + vitRank * vitPer) *
          (1 + masteryHpBonus),
      maxMp: baseDerived.maxMp,
      attack:
          baseDerived.attack *
          (rarePlus >= 2 ? 1.12 : 1.0) *
          (1 + bladeRank * bladePer) *
          (1 + masteryAttackBonus) *
          (1 + (classDesign?.attackPct ?? 0) / 100),
      skillPower:
          baseDerived.skillPower *
          (subEvolution == SubEvolution.frostWeaver ? 1.2 : 1.0) *
          (1 + arcRank * arcPer),
      defense: baseDerived.defense *
          (1 + activeGearSets.fold<int>(0, (sum, set) => sum + set.defensePct) / 100),
      moveSpeed: (baseDerived.moveSpeed * (1 + swiftRank * swiftPer)).clamp(
        4.4,
        9.2,
      ),
      critChance: (baseDerived.critChance + (epicPlus >= 4 ? 0.15 : 0.0)).clamp(
        0.05,
        0.85,
      ),
      critMultiplier:
          baseDerived.critMultiplier +
          (subEvolution == SubEvolution.nightblade ? 0.35 : 0.0),
      dropBonus: (baseDerived.dropBonus + fortRank * fortPer).clamp(0.0, 0.90),
      maxShadows:
          (baseDerived.maxShadows +
                  (equipped.length >= 6 ? 2 : 0) +
                  (willRank ~/ 3))
              .clamp(2, 12),
    );
    playerHp = min(playerHp, derived.maxHp);
    playerMp = min(playerMp, derived.maxMp);
  }

  void applyCommand(GameCommand cmd) {
    switch (cmd.type) {
      case CommandType.move:
        if (_movementSuspended) return;
        final len = sqrt(cmd.dx * cmd.dx + cmd.dy * cmd.dy);
        if (len.isFinite && len > 0.001) {
          final clampLen = min(1.0, len);
          moveInputX = (cmd.dx / len) * clampLen;
          moveInputY = (cmd.dy / len) * clampLen;
          facingX = cmd.dx / len;
          facingY = cmd.dy / len;
          _manualMoveHeld = true;
        } else {
          moveInputX = 0;
          moveInputY = 0;
          if (_manualMoveHeld) _manualMoveOverrideTimer = 0.6;
          _manualMoveHeld = false;
        }
      case CommandType.skill:
        if (!_movementSuspended && cmd.skill != null && canUseCombatActions) {
          _useSkill(cmd.skill!);
        }
      case CommandType.arise:
        if (!_movementSuspended && canUseCombatActions) _tryArise();
      case CommandType.enterGate:
        if (cmd.gateRank != null) enterGate(cmd.gateRank!, doorId: cmd.doorId);
      case CommandType.returnHub:
        returnToHub();
      case CommandType.travelDoor:
        _travel(cmd.doorId);
        return;
      case CommandType.takeGuide:
        _takeGuide(cmd.gateRank, cmd.doorId);
        return;
      case CommandType.allocateStat:
        if (cmd.statKey != null) _allocateStat(cmd.statKey!);
      case CommandType.changeClass:
        if (cmd.hunterClass != null) {
          final target = cmd.hunterClass!;
          final design = GameCatalog.active?.classes[cmd.designId];
          if (cmd.designId != null && design?.base != target) return;
          final requiredLevel = design?.unlockLevel ?? 10;
          if (target != HunterClass.novice && level < requiredLevel) {
            _banner(AppLocale.t('b_class_lv_req', {'lv': '$requiredLevel'}));
            return;
          }
          hunterClass = target;
          classDesignId = cmd.designId;
          if (hunterClass == HunterClass.novice) {
            subEvolution = SubEvolution.none;
          }
          _recomputeDerived();
          _banner(
            AppLocale.t('b_class_evolved', {
              'c': className,
            }),
          );
        }
      case CommandType.changeSubEvolution:
        if (cmd.subEvolution != null) {
          final target = cmd.subEvolution!;
          if (target != SubEvolution.none && level < 40) {
            _banner(AppLocale.t('b_sub_lv_req', {'lv': '40'}));
            return;
          }
          subEvolution = target;
          _recomputeDerived();
          _banner(
            AppLocale.t('b_sub_evolved', {
              's': AppLocale.t('sub_${subEvolution.name}'),
            }),
          );
        }
      case CommandType.equipItem:
        if (cmd.itemId != null) _equipItem(cmd.itemId!);
      case CommandType.salvageItem:
        if (cmd.itemId != null) _salvageItem(cmd.itemId!);
      case CommandType.enhanceSlot:
        if (cmd.slot != null) _enhanceSlot(cmd.slot!);
      case CommandType.buyKeyPack:
        _buyKeyPack();
      case CommandType.buyAuraSkin:
        if (cmd.auraSkin != null) _buyAura(cmd.auraSkin!);
      case CommandType.equipAuraSkin:
        if (cmd.auraSkin != null &&
            economy.unlockedAuras.contains(cmd.auraSkin)) {
          economy.equippedAura = cmd.auraSkin!;
          _banner(
            AppLocale.t('b_aura_equipped', {
              'a': AppLocale.t('aura_${cmd.auraSkin!.name}'),
            }),
          );
        }
      case CommandType.summonRelic:
        _summonRelic();
      case CommandType.claimDailyBonus:
        _claimDailyBonus();
      case CommandType.craftGuaranteedGear:
        if (cmd.targetRarity != null) _craftGuaranteedGear(cmd.targetRarity!, cmd.designId);
      case CommandType.salvageByRarity:
        if (cmd.targetRarity != null) _salvageByRarity(cmd.targetRarity!);
      case CommandType.claimQuestReward:
        if (cmd.questId != null) _claimQuestReward(cmd.questId!);
      case CommandType.convertSilverToGold:
        _convertSilverToGold();
      case CommandType.claimDailyTrial:
        _claimDailyTrial();
      case CommandType.evolveShadow:
        if (cmd.shadowId != null) _evolveShadow(cmd.shadowId!);
      case CommandType.craftPotion:
        _craftPotion(cmd.isHpPotion);
      case CommandType.useHpPotion:
        if (!_movementSuspended) _usePotion(true);
      case CommandType.useMpPotion:
        if (!_movementSuspended) _usePotion(false);
      case CommandType.enterTowerFloor:
        enterTowerFloor();
      case CommandType.claimAchievement:
        if (cmd.achievementId != null) _claimAchievement(cmd.achievementId!);
      case CommandType.upgradeSkillNode:
        if (cmd.skillNode != null) _upgradeSkillNode(cmd.skillNode!);
      case CommandType.summonShadow:
        if (cmd.shadowId != null) _summonShadowById(cmd.shadowId!);
      case CommandType.recallShadow:
        if (cmd.shadowId != null) _recallShadowById(cmd.shadowId!);
      case CommandType.summonAllShadows:
        summonAllShadows();
      case CommandType.recallAllShadows:
        _recallAllShadows(refundMana: true);
      case CommandType.dismissShadow:
        if (cmd.shadowId != null) _dismissShadowById(cmd.shadowId!);
    }
    if (cmd.type != CommandType.move && cmd.type != CommandType.skill) {
      saveVersion++;
    }
  }

  void _banner(String text) {
    statusBanner = text;
    statusBannerTimer = 2.8;
  }

  void _enterDungeon(PlayArea area) {
    _guideArrival = null;
    _endCamp();
    combatEffects.clear();
    if (phase == GamePhase.hub) {
      _overworldReturnPosition = WorldPosition(playerX, playerY);
    }
    _stopMovement();
    _instanceArea = area;
    phase = GamePhase.inDungeon;
    playerX = 0;
    playerY = 0;
  }

  static int _gateRolls(GateRank rank) => rank.isSpecial ? 3 : 2;

  bool _hasGearSpace(int count) {
    final missing = inventory.length + count - _maxSaveListItems;
    if (missing <= 0) return true;
    _banner(AppLocale.t('gear_space', {'n': '$missing'}));
    return false;
  }

  // Keep room for earned loot when a player crafts or summons mid-run.
  bool _canAddGear() {
    final reserved = switch (playArea) {
      PlayArea.gate when inMappedGate || phase == GamePhase.inDungeon =>
        _gateRolls(currentRank),
      PlayArea.tower when phase == GamePhase.inDungeon => 1,
      _ => 0,
    };
    return _hasGearSpace(reserved + 1);
  }

  void enterTowerFloor() {
    if (inMappedGate || !_hasGearSpace(1)) return;
    _gateConfig = EngineConfig.active;
    _enteredFloor = currentTowerFloor;
    final band = _gateConfig?.towerBandAt(_enteredFloor);
    _towerBand = band;
    final arena = band?.arena;
    final map = _mapPatch?.maps[arena?.mapId];
    // The independent engine feed can arrive before the matching map.
    _towerMap = arena != null && map != null && arena.fits(map) ? map : null;
    currentRank = band?.rank ?? switch (currentTowerFloor) {
      >= 15 => GateRank.red,
      >= 10 => GateRank.s,
      >= 6 => GateRank.a,
      >= 3 => GateRank.c,
      _ => GateRank.e,
    };
    final encounter = _gateConfig?.towerEncounters[currentRank];
    layout = DungeonGenerator.generate(currentRank,
        waveCount: encounter?.waves.length, seed: band?.seed ?? encounter?.layoutSeed,
        layout: band?.layout ?? encounter?.layout ?? ArenaLayout.standard);
    _enterDungeon(PlayArea.tower);
    final start = _towerMap?.spawnPoints['start'];
    if (start != null) {
      playerX = start.x;
      playerY = start.y;
    }
    currentWave = 1;
    comboCount = 0;
    comboTimer = 0;
    lastRunLoot.clear();

    enemies.clear();
    corpses.clear();
    projectiles.clear();
    slashArcs.clear();
    afterImages.clear();
    particles.clear();
    floatingTexts.clear();
    telegraphs.clear();
    hazards.clear();
    resourceNodes.clear();
    _bossPatternIndex = 0;
    _bossEnragedBannerShown = false;
    if (band?.hazards ?? true) _spawnBiomeHazards(currentRank);
    _spawnResourceNodes(currentRank);

    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
    for (final s in shadows) {
      s.hp = s.maxHp;
      s.x = playerX + (_rng.nextDouble() - 0.5) * 2.0;
      s.y = playerY + (_rng.nextDouble() - 0.5) * 2.0;
    }

    if (_encounter != null) {
      _spawnWave(currentWave);
      _banner(AppLocale.t('b_tower_entered', {'f': '$currentTowerFloor'}));
      return;
    }
    final scale = _towerScale;
    final count = 3 + min(6, currentTowerFloor ~/ 2);
    for (var i = 0; i < count; i++) {
      final a = (i / count) * pi * 2;
      final x = (cos(a) * 5.6).clamp(
        -layout.halfWidth + 1.4,
        layout.halfWidth - 1.4,
      );
      final y = (sin(a) * 4.8).clamp(
        -layout.halfHeight + 1.4,
        layout.halfHeight - 1.4,
      );
      final point = _towerSpawn(i, boss: false);
      _spawnEnemy(_pickEnemyKind(1), point?.x ?? x, point?.y ?? y, scale);
    }
    if (currentTowerFloor % 5 == 0) {
      final point = _towerSpawn(0, boss: true);
      _spawnEnemy(EnemyKind.boss, point?.x ?? 0, point?.y ?? -layout.halfHeight + 2.5, scale * 1.15);
    }
    _banner(AppLocale.t('b_tower_entered', {'f': '$currentTowerFloor'}));
  }

  /// Strict AND-gated campaign progression checks (P-A).
  bool isGateUnlocked(GateRank rank) {
    if (rank == GateRank.e) return true;
    if (level < rank.unlockLevel) return false;
    final prev = GateRank.values[rank.index - 1];
    final prevClears = economy.gateClears[prev.name] ?? 0;
    if (!_passedTrial(rank)) {
      if (prevClears < rank.requiredPrevClears) return false;
      if (rank == GateRank.red && bestTowerFloor < 30) return false;
    }
    if (rank == GateRank.c && hunterClass == HunterClass.novice) return false;
    if (rank == GateRank.a && subEvolution == SubEvolution.none) return false;
    return true;
  }

  /// Clear human-readable requirement hint for locked gates.
  String gateLockSummary(GateRank rank) {
    if (rank == GateRank.e) return '';
    final parts = <String>[];
    if (level < rank.unlockLevel) {
      parts.add(AppLocale.t('gate_req_level', {'n': '${rank.unlockLevel}'}));
    }
    final prev = GateRank.values[rank.index - 1];
    final prevClears = economy.gateClears[prev.name] ?? 0;
    final needsClears = prevClears < rank.requiredPrevClears;
    final needsTower = rank == GateRank.red && bestTowerFloor < 30;
    if (!_passedTrial(rank) && (needsClears || needsTower)) {
      if (needsClears) {
        parts.add(AppLocale.t('gate_req_clears', {
          'rank': prev.label,
          'have': '$prevClears',
          'need': '${rank.requiredPrevClears}',
        }));
      }
      if (needsTower) {
        parts.add(AppLocale.t('gate_req_tower', {'have': '$bestTowerFloor'}));
      }
      final hint = _trialHint(prev);
      if (hint != null) parts.add(hint);
    }
    if (rank == GateRank.c && hunterClass == HunterClass.novice) {
      parts.add(AppLocale.t('field_class'));
    }
    if (rank == GateRank.a && subEvolution == SubEvolution.none) {
      parts.add(AppLocale.t('field_specialize'));
    }
    return parts.join(' • ');
  }

  bool requiresGateEntrance(GateRank rank) =>
      EngineConfig.active?.dungeons.containsKey(rank) ?? false;

  void enterGate(GateRank rank, {String? doorId}) {
    if (inMappedGate) {
      if (phase == GamePhase.defeat && rank == currentRank && doorId == null) {
        _beginGate(rank);
      }
      return;
    }
    final config = EngineConfig.active;
    final DungeonSiteDef? site = (doorId != null && doorId.startsWith('site.'))
        ? config?.dungeonSites[doorId.substring(5)]
        : null;
    final route = site?.dungeon ?? config?.dungeons[rank];
    if (site != null) {
      if (site.rank != rank) return;
      final gate = nearbyEntrance;
      if (gate == null || gate.id != doorId || gate.rank != rank) return;
    } else if (doorId != null || route != null || hasGateJournal) {
      final gate = nearbyEntrance;
      if (gate == null || gate.id != doorId || gate.rank != rank) return;
    }
    if (!isGateUnlocked(rank)) {
      _banner(AppLocale.t('b_gate_locked', {'r': gateLockSummary(rank)}));
      return;
    }
    if (rank.keyCost > 0 && economy.gateKeys < rank.keyCost) {
      _banner(AppLocale.t('b_need_key'));
      return;
    }
    if (!_hasGearSpace(_gateRolls(rank))) return;
    if (route != null) {
      final map = _mapPatch?.maps[route.mapId];
      if (map == null || !route.fits(map)) return;
      _route = _DungeonRun(route, map, _DungeonSave(
        rank: rank, mapId: map.id, world: _mapPatch!.revision,
        engine: config!.revision, origin: overworldRegionId,
        x: playerX, y: playerY,
        seed: (site?.encounter ?? config.encounters[rank]!).layoutSeed ??
            _rng.nextInt(0x7fffffff),
      ));
    }
    economy.gateKeys -= rank.keyCost;
    _gateConfig = config;
    _activeSite = site;
    _beginGate(rank);
  }

  void _beginGate(GateRank rank) {
    _towerBand = null;
    _towerMap = null;
    currentRank = rank;
    layout = DungeonGenerator.generate(
      rank,
      waveCount: _gateConfig?.encounters[rank]?.waves.length,
      seed: _route?.save.seed ?? _gateConfig?.encounters[rank]?.layoutSeed,
      layout: _gateConfig?.encounters[rank]?.layout ?? ArenaLayout.standard,
    );
    _enterDungeon(PlayArea.gate);
    currentWave = 1;
    comboCount = 0;
    comboTimer = 0;
    lastRunLoot.clear();

    enemies.clear();
    corpses.clear();
    projectiles.clear();
    slashArcs.clear();
    afterImages.clear();
    particles.clear();
    floatingTexts.clear();
    telegraphs.clear();
    hazards.clear();
    resourceNodes.clear();
    _bossPatternIndex = 0;
    _bossEnragedBannerShown = false;
    final run = _route;
    if (run == null) {
      _spawnBiomeHazards(rank);
      _spawnResourceNodes(rank);
    } else {
      run.fighting = false;
      final spawn = run.map.spawnPoints[run.save.last]!;
      playerX = spawn.x;
      playerY = spawn.y;
      dashTimer = hitStopTimer = 0;
      _recallAllShadows();
      saveVersion++;
    }

    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
    for (final s in shadows) {
      s.hp = s.maxHp;
      s.x = playerX + (_rng.nextDouble() - 0.5) * 2.0;
      s.y = playerY + (_rng.nextDouble() - 0.5) * 2.0;
    }
    if (run != null) {
      statusBannerTimer = 0;
      return;
    }
    _spawnWave(currentWave);
    _banner(
      AppLocale.t('b_gate_entered', {
        'r': rank.label,
        't': '${layout.totalWaves}',
      }),
    );
    if (rank == GateRank.e) {
      _triggerStoryOnce(
        'prologue_enter',
        AppLocale.t('story_prologue_title'),
        AppLocale.t('story_prologue_body'),
      );
    } else if (rank == GateRank.red) {
      _triggerStoryOnce(
        'red_gate_enter',
        AppLocale.t('story_red_title'),
        AppLocale.t('story_red_body'),
      );
    }
  }

  void _resetPlayerAnimState() {
    playerActionState = null;
    playerActionTimer = 0;
    playerActionElapsed = 0;
    dashTimer = 0;
    _dashRange = null;
    playerFlash = 0;
    playerSquash = 1.0;
    hitStopTimer = 0;
    shakeIntensity = 0;
    slashArcs.clear();
    afterImages.clear();
  }

  void returnToHub() {
    if (_route != null) {
      _route = null;
      saveVersion++;
    }
    _endCamp();
    _resetPlayerAnimState();
    combatEffects.clear();
    _gateConfig = null;
    _activeSite = null;
    _towerBand = null;
    _towerMap = null;
    if (phase != GamePhase.hub) {
      playerX = _overworldReturnPosition?.x ?? 0;
      playerY = _overworldReturnPosition?.y ?? 0;
      _overworldReturnPosition = null;
    }
    phase = GamePhase.hub;
    _stopMovement();
    _recallAllShadows();
    enemies.clear();
    corpses.clear();
    projectiles.clear();
    telegraphs.clear();
    hazards.clear();
    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
  }

  void _fillAuthoredWave() {
    final camp = _camp;
    final config = camp?.source ?? _gateConfig;
    final encounter = _encounter;
    if (encounter == null || config == null) return;
    final waveIndex = camp?.pack ?? currentWave - 1;
    final wave = encounter.waves[waveIndex];
    final regular = wave.enemyIds.length;
    final mini = wave.miniBossId;
    final addsBoss = encounter.bossId != null &&
        !inMappedGate &&
        waveIndex == encounter.waves.length - 1;
    final reinforcements = camp?.reinforcements ?? 0;
    final guards = wave.guardCount + reinforcements;
    final count = guards + (addsBoss ? 1 : 0);
    while (enemies.length < wave.maxAlive && _spawnCursor < count) {
      if (camp != null && _spawnCursor == guards && enemies.isNotEmpty) return;
      final i = _spawnCursor++;
      if (_route?.save.defeated.contains(i) == true) continue;
      final boss = addsBoss && i == count - 1;
      final String id;
      final EnemyTier tier;
      if (boss) {
        id = encounter.bossId!;
        tier = (camp?.def.rank ?? currentRank) == GateRank.red ? EnemyTier.sovereign : EnemyTier.boss;
      } else if (i == regular && mini != null) {
        id = mini;
        tier = EnemyTier.miniBoss;
      } else if (i >= regular) {
        id = wave.enemyIds.first;
        tier = EnemyTier.normal;
      } else {
        id = wave.enemyIds[i];
        tier = i < wave.eliteCount ? EnemyTier.elite : EnemyTier.normal;
      }
      final prefab = config.prefabs[id];
      final kind = EngineConfig.enemyKind(id, prefab);
      if (camp != null) {
        _spawnCampEnemy(camp, kind, tier, prefab, captain: boss);
        continue;
      }
      final point = _route?.target ?? _towerSpawn(i, boss: boss);
      final angle = point == null ? i * 2.399963 + _rng.nextDouble() * 0.25 : 0.0;
      final distance = point == null ? 5.2 + _rng.nextDouble() * 1.6 : 0.0;
      _spawnEnemy(
        kind,
        point?.x ?? (boss ? 0 : cos(angle) * distance),
        point?.y ?? (boss ? -layout.halfHeight + 2.5 : sin(angle) * distance),
        (inTowerMode ? _towerScale : currentRank.difficulty) *
            (boss ? 1.15 : 1),
        level: currentRank.recommendedLevel + currentWave - (boss ? 0 : 1),
        roomSlot: inMappedGate ? i : null,
        tier: tier,
        prefab: prefab,
      );
      if (boss) _banner(AppLocale.t('b_boss_detected'));
    }
  }

  void _spawnWave(int wave) {
    if (_encounter != null) {
      _spawnCursor = 0;
      _fillAuthoredWave();
      return;
    }
    final isBossWave = wave == layout.totalWaves;
    final diff = layout.rank.difficulty;
    final count = isBossWave ? 3 : (4 + wave + (layout.rank.index ~/ 2));
    final waveLevel = layout.rank.recommendedLevel + (wave - 1);

    for (var i = 0; i < count; i++) {
      final angle = (i / count) * pi * 2 + _rng.nextDouble() * 0.4;
      final dist = 5.2 + _rng.nextDouble() * 2.8;
      final x = (cos(angle) * dist).clamp(
        -layout.halfWidth + 1.4,
        layout.halfWidth - 1.4,
      );
      final y = (sin(angle) * dist).clamp(
        -layout.halfHeight + 1.4,
        layout.halfHeight - 1.4,
      );

      final kind = _pickEnemyKind(wave);
      EnemyTier tier = EnemyTier.normal;
      if (!isBossWave && i == 0 && wave >= 4 && layout.rank.index >= GateRank.c.index) {
        tier = EnemyTier.miniBoss;
      } else if (!isBossWave && i == 0 && wave >= 2) {
        tier = EnemyTier.elite;
      }
      _spawnEnemy(kind, x, y, diff, level: waveLevel, tier: tier);
    }

    if (isBossWave) {
      final bossTier = layout.rank == GateRank.red
          ? EnemyTier.sovereign
          : EnemyTier.boss;
      _spawnEnemy(
        EnemyKind.boss,
        0,
        -layout.halfHeight + 2.5,
        diff * 1.15,
        level: waveLevel + 1,
        tier: bossTier,
      );
      _banner(AppLocale.t('b_boss_detected'));
      _triggerStoryOnce(
        'first_boss',
        AppLocale.t('story_boss_title'),
        AppLocale.t('story_boss_body'),
      );
    }
  }

  EnemyKind _pickEnemyKind(int wave) {
    final r = _rng.nextDouble();
    return switch (layout.rank) {
      GateRank.e => r < 0.22 + wave * 0.05
          ? EnemyKind.brute
          : (r < 0.56 ? EnemyKind.archer : EnemyKind.goblin),
      GateRank.d => r < 0.50
          ? EnemyKind.spider
          : (r < 0.78 ? EnemyKind.archer : EnemyKind.brute),
      GateRank.c => r < 0.42
          ? EnemyKind.serpent
          : (r < 0.68 ? EnemyKind.spider : (r < 0.86 ? EnemyKind.brute : EnemyKind.archer)),
      GateRank.b => r < 0.34
          ? EnemyKind.frostElf
          : (r < 0.62 ? EnemyKind.wisp : EnemyKind.wolf),
      GateRank.a => r < 0.36
          ? EnemyKind.golem
          : (r < 0.68 ? EnemyKind.wolf : EnemyKind.wraith),
      GateRank.s || GateRank.red => r < 0.38
          ? EnemyKind.wraith
          : (r < 0.66 ? EnemyKind.golem : (r < 0.84 ? EnemyKind.frostElf : EnemyKind.serpent)),
    };
  }

  void _spawnEnemy(
    EnemyKind kind,
    double x,
    double y,
    double diff, {
    int? level,
    EnemyTier? tier,
    EnginePrefabDef? prefab,
    int? roomSlot,
  }) {
    final rank = _camp?.def.rank ?? layout.rank;
    final isRedAffix = _camp == null && rank == GateRank.red;
    final resolvedLevel = level ?? rank.recommendedLevel;
    final resolvedTier =
        tier ?? (kind.isBoss ? EnemyTier.boss : EnemyTier.normal);
    final levelGap = max(0, resolvedLevel - rank.recommendedLevel);
    final lvHpScale = 1.0 + levelGap * 0.045;
    final lvDmgScale = 1.0 + levelGap * 0.032;
    // Apply tier scaling relative to normal/boss baseHp so existing boss HP stays balanced.
    final tierHpFactor = kind.isBoss
        ? (resolvedTier == EnemyTier.sovereign ? 1.65 : 1.0)
        : resolvedTier.hpMult;
    final tierDmgFactor = kind.isBoss
        ? (resolvedTier == EnemyTier.sovereign ? 1.25 : 1.0)
        : resolvedTier.dmgMult;

    final hpMult = (isRedAffix && currentWeeklyAffix == WeeklyAffix.ironHorde)
        ? 1.25
        : 1.0;
    final spdMult = (isRedAffix && currentWeeklyAffix == WeeklyAffix.bloodMoon)
        ? 1.30
        : 1.0;
    final enemyOverride = GameCatalog.active?.enemies[kind.name];
    final baseHp = prefab?.baseHp ?? enemyOverride?.baseHp ?? kind.baseHp;
    final baseDmg = prefab?.baseDmg ?? enemyOverride?.baseDmg ?? kind.baseDamage;
    final baseSpd = prefab?.speed ?? enemyOverride?.speed ?? kind.baseSpeed;
    enemies.add(
      EnemyEntity(
        id: 'en_${_serial++}',
        roomSlot: roomSlot,
        kind: kind,
        rank: rank,
        level: resolvedLevel,
        tier: resolvedTier,
        assetSlot: prefab?.assetSlot,
        hitEffect: prefab?.vfxSlot,
        hitSound: prefab?.sfxClip,
        hitboxRadius: prefab?.hitboxRadius,
        x: x,
        y: y,
        maxHp: baseHp * diff * hpMult * tierHpFactor * lvHpScale,
        damage:
            baseDmg * (0.75 + diff * 0.35) * tierDmgFactor * lvDmgScale,
        speed: (baseSpd + (rank.index * 0.08)) * spdMult,
      ),
    );
    _burstParticles(x, y, kind.colorHex, 8);
  }

  // Refresh action availability immediately, even between ordinary HUD frames.
  int skillStateVersion = 0;

  void _tickCooldowns(double dt) {
    if (playerActionTimer > 0) {
      playerActionTimer = max(0.0, playerActionTimer - dt);
      playerActionElapsed += dt;
      if (playerActionTimer == 0) {
        playerActionState = null;
        playerActionElapsed = 0;
      }
    }
    for (final skill in SkillId.values) {
      final remaining = skillCooldowns[skill] ?? 0;
      if (remaining <= 0) continue;
      final next = max(0.0, remaining - dt);
      skillCooldowns[skill] = next;
      if (next == 0) skillStateVersion++;
    }
  }

  void tick(double rawDt) {
    if (!identical(_derivedCatalog, GameCatalog.active)) {
      _recomputeDerived();
    }
    final dt = rawDt.clamp(0.0, 0.05);
    worldTime += dt;

    if (statusBannerTimer > 0) statusBannerTimer -= dt;
    if (shakeIntensity > 0) shakeIntensity = max(0, shakeIntensity - dt * 28);

    if (paused || activeStoryTitle != null) return;
    // The hunter cannot defend while reading the route map or backgrounded.
    if (usesSceneMap && phase == GamePhase.inDungeon && _movementSuspended) return;

    // Passive MP regen
    playerMp = min(
      derived.maxMp,
      playerMp + dt * (5.5 + baseStats.intl * 0.22),
    );
    if (phase == GamePhase.hub) {
      if (_overworldMap.combat) _tickCooldowns(dt);
      _updateParticlesAndFx(dt);
      if (!_movementSuspended) {
        _explorationTime += dt;
        _updateMapPlayer(dt, _overworldMap);
        if (hasGateJournal) _discoverGates();
        final evidence = seenStoryIds.length;
        _tickCamps(dt);
        if (seenStoryIds.length != evidence) _settleTrials(EngineConfig.active);
        _checkNpcDialogue();
        if (activeStoryTitle == null) _checkStoryEvents();
      }
      return;
    }

    if (phase != GamePhase.inDungeon) {
      _updateParticlesAndFx(dt);
      return;
    }

    if (hitStopTimer > 0) {
      hitStopTimer -= dt;
      return;
    }

    if (comboTimer > 0) {
      comboTimer -= dt;
      if (comboTimer <= 0) comboCount = 0;
    }

    _tickCooldowns(dt);

    if (!_movementSuspended) {
      if (!_manualMoveHeld && _manualMoveOverrideTimer > 0) {
        _manualMoveOverrideTimer = max(0, _manualMoveOverrideTimer - dt);
      }
      if (autoBattleEnabled && (_route == null || _route!.fighting)) _runAutoBattle();
      if (usesSceneMap) {
        _updateMapPlayer(dt, sceneMap);
      } else {
        _updatePlayer(dt);
      }
    }
    _updateResourceNodes();
    _updateHazards(dt);
    _updateShadows(dt);
    _updateEnemies(dt);
    _updateProjectiles(dt);
    _updateCorpses(dt);
    _updateParticlesAndFx(dt);

    if (_route != null) {
      if (phase == GamePhase.inDungeon) _advanceRoute(_route!, dt);
      return;
    }
    if (phase == GamePhase.inDungeon) _fillAuthoredWave();
    if (enemies.isEmpty && phase == GamePhase.inDungeon) {
      if (inTowerMode && (_encounter == null || currentWave == layout.totalWaves)) {
        _handleTowerFloorVictory();
      } else if (currentWave < layout.totalWaves) {
        currentWave++;
        _spawnWave(currentWave);
        _banner(
          AppLocale.t('b_wave_incoming', {
            'w': '$currentWave',
            't': '${layout.totalWaves}',
          }),
        );
        final heal = inTowerMode ? (_towerBand?.healPercent ?? 14) / 100 : 0.14;
        playerHp = min(derived.maxHp, playerHp + derived.maxHp * heal);
      } else {
        _handleVictory();
      }
    }
  }

  void applyRemoteEvent(Map<String, dynamic> msg) {
    final event = msg['event'] as String?;
    final id = msg['playerId'] as String?;
    if (id == null) return;
    if (event == 'peer_left') {
      remoteHunters.remove(id);
      return;
    }
    final peer = remoteHunters.putIfAbsent(id, () => RemoteHunter(id: id));
    if (msg['type'] == CommandType.move.name) {
      final dx = (msg['dx'] as num?)?.toDouble() ?? 0;
      final dy = (msg['dy'] as num?)?.toDouble() ?? 0;
      peer.x = (peer.x + dx * 0.25).clamp(
        -layout.halfWidth + 0.5,
        layout.halfWidth - 0.5,
      );
      peer.y = (peer.y + dy * 0.25).clamp(
        -layout.halfHeight + 0.5,
        layout.halfHeight - 0.5,
      );
      if (dx.abs() > 0.05) peer.facingX = dx;
      peer.animPhase += 0.4;
    } else if (msg['type'] == CommandType.skill.name) {
      slashArcs.add(
        SlashArc(
          x: peer.x,
          y: peer.y,
          angle: peer.facingX >= 0 ? 0 : pi,
          range: 2.0,
          colorHex: 0xFF38BDF8,
        ),
      );
    }
  }

  void _runAutoBattle() {
    // 1. Emergency HP potion below 35%
    if (playerHp < derived.maxHp * 0.35 && economy.hpPotions > 0) {
      _usePotion(true);
    }

    // 2. Auto-extract nearby Shadows when slot available
    if (canAriseNearby && shadows.length < derived.maxShadows) {
      _tryArise();
    }

    if (_manualMoveHeld || _manualMoveOverrideTimer > 0) return;

    // 3. Dodge boss telegraph if standing inside it
    for (final t in telegraphs) {
      final d = _dist(playerX, playerY, t.x, t.y);
      if (d <= t.radius + 0.3 && (skillCooldowns[SkillId.dash] ?? 0) <= 0) {
        final dx = playerX - t.x;
        final dy = playerY - t.y;
        final l = max(0.01, sqrt(dx * dx + dy * dy));
        facingX = dx / l;
        facingY = dy / l;
        moveInputX = facingX;
        moveInputY = facingY;
        _useSkill(SkillId.dash);
        return;
      }
    }

    // 4. Prefer closest enemy; if far, collect nearby resource nodes on the way
    EnemyEntity? target;
    var bestD = 999.0;
    for (final e in enemies) {
      if (!_clearShot(playerX, playerY, e.x, e.y)) continue;
      final d = _dist(playerX, playerY, e.x, e.y);
      if (d < bestD) {
        bestD = d;
        target = e;
      }
    }

    if (target == null) {
      moveInputX = 0;
      moveInputY = 0;
      return;
    }

    final dx = target.x - playerX;
    final dy = target.y - playerY;
    final len = max(0.01, sqrt(dx * dx + dy * dy));
    facingX = dx / len;
    facingY = dy / len;

    final reach = _boundSkill(SkillId.slash)?.range ?? 1.55;
    if (bestD > target.radius + min(1.55, reach)) {
      moveInputX = facingX;
      moveInputY = facingY;
    } else {
      moveInputX = 0;
      moveInputY = 0;
      if ((skillCooldowns[SkillId.monarchBurst] ?? 0) <= 0 &&
          playerMp >= SkillId.monarchBurst.manaCost &&
          enemies.length >= 2) {
        _useSkill(SkillId.monarchBurst);
      } else if ((skillCooldowns[SkillId.storm] ?? 0) <= 0 &&
          playerMp >= SkillId.storm.manaCost) {
        _useSkill(SkillId.storm);
      } else if ((skillCooldowns[SkillId.slash] ?? 0) <= 0) {
        _useSkill(SkillId.slash);
      }
    }
  }

  void _updateMapPlayer(double dt, WorldMap activeMap) {
    if (dt <= 0) return;
    final startX = playerX;
    final startY = playerY;

    if (canUseCombatActions) {
      if (playerFlash > 0) playerFlash -= dt;
      playerSquash += (1.0 - playerSquash) * min(1.0, dt * 14);
    }

    if (canUseCombatActions && dashTimer > 0) {
      final distance = _dashDistance(dt, activeMap.speedAt(startX, startY));
      final clamped = activeMap.move(
        startX, startY,
        startX + dashDirX * distance,
        startY + dashDirY * distance,
      );
      playerX = clamped.x;
      playerY = clamped.y;
      if (_rng.nextDouble() < 0.72) {
        afterImages.add(
          AfterImage(
            x: playerX,
            y: playerY,
            facingX: facingX,
            colorHex: economy.equippedAura.colorHex,
          ),
        );
      }
    } else {
      final distance = derived.moveSpeed * activeMap.speedAt(startX, startY) * dt;
      final clamped = activeMap.move(
        startX, startY,
        startX + moveInputX * distance,
        startY + moveInputY * distance,
      );
      playerX = clamped.x;
      playerY = clamped.y;
    }

    for (final marker in activeMap.landmarks) {
      if (!marker.always && _within(marker.position, activeMap.discoveryRadius)) {
        (_discoveredLandmarks[activeMap.id] ??= {}).add(marker.id);
      }
    }

    playerVx = (playerX - startX) / dt;
    playerVy = (playerY - startY) / dt;
    final moving = playerX != startX || playerY != startY;
    playerAnimPhase += dt * (moving ? 8.5 + derived.moveSpeed * 0.6 : 3.0);
  }

  void _updatePlayer(double dt) {
    if (playerFlash > 0) playerFlash -= dt;
    playerSquash += (1.0 - playerSquash) * min(1.0, dt * 14);

    if (dashTimer > 0) {
      final distance = _dashDistance(dt, 1);
      playerX += dashDirX * distance;
      playerY += dashDirY * distance;
      if (_rng.nextDouble() < 0.72) {
        afterImages.add(
          AfterImage(
            x: playerX,
            y: playerY,
            facingX: facingX,
            colorHex: economy.equippedAura.colorHex,
          ),
        );
      }
    } else {
      final inWeb = hazards.any(
        (h) =>
            h.kind == HazardKind.web &&
            _dist(playerX, playerY, h.x, h.y) <= h.radius,
      );
      final speedMult = inWeb ? 0.58 : 1.0;
      playerVx = moveInputX * derived.moveSpeed * speedMult;
      playerVy = moveInputY * derived.moveSpeed * speedMult;
      playerX += playerVx * dt;
      playerY += playerVy * dt;
      if (moveInputX.abs() > 0.05 || moveInputY.abs() > 0.05) {
        playerAnimPhase += dt * (8.5 + derived.moveSpeed * 0.6);
      } else {
        playerAnimPhase += dt * 2.4;
      }
    }

    final resolved = _resolveBoundsAndPillars(playerX, playerY, 0.36);
    playerX = resolved.x;
    playerY = resolved.y;
  }

  double _dashDistance(double dt, double speed) {
    final elapsed = min(dt, dashTimer);
    dashTimer -= elapsed;
    return (_dashRange ?? derived.moveSpeed * speed * 3.1 * _dashDuration) *
        elapsed / _dashDuration;
  }

  EngineSkillDef? _boundSkill(SkillId skill) => EngineConfig.active?.bindings[skill];

  String skillLabel(SkillId skill) {
    final def = _boundSkill(skill);
    final label = AppLocale.isAr ? def?.labelAr : def?.labelEn;
    return label != null && label.trim().isNotEmpty
        ? label
        : AppLocale.t(skill == SkillId.monarchBurst ? 'domain' : skill.name);
  }

  double cooldownDuration(SkillId skill) {
    final baseCd = EngineConfig.active?.skillFor(skill)?.cooldown ?? skill.cooldown;
    if (phase == GamePhase.inDungeon && layout.rank == GateRank.red &&
        currentWeeklyAffix == WeeklyAffix.manaSurge) {
      return max(skill == SkillId.dash ? _dashDuration : 0.0, baseCd * 0.60);
    }
    if (skill == SkillId.slash && subEvolution == SubEvolution.venomDancer) {
      return baseCd * 0.80;
    }
    if (skill == SkillId.dash) {
      final rank = effectiveSkillRank(SkillNode.shadowSwiftness);
      return max(_dashDuration, baseCd * (1 - rank * 0.05));
    }
    return baseCd;
  }

  void _useSkill(SkillId skill) {
    if ((skillCooldowns[skill] ?? 0) > 0) return;
    if (playerMp < skill.manaCost) {
      _banner(AppLocale.t('b_no_mana'));
      return;
    }

    skillCooldowns[skill] = cooldownDuration(skill);
    skillStateVersion++;
    playerMp -= skill.manaCost;
    final def = _boundSkill(skill);
    final damage = def?.damagePct;
    final effect = def?.vfxSlot?.startsWith('vfx.') == true ? def?.vfxSlot : null;
    final state = def?.animState;
    final sound = def?.sfxClip;
    void start(String action, double duration, [String? clip]) {
      _triggerPlayerAction(state == null || state.isEmpty ? action : state, duration);
      final cue = sound == null || sound.isEmpty ? clip : sound;
      if (cue != null) onSfx?.call(cue);
    }

    if (def?.pattern == SkillPattern.heal) {
      start('cast', 0.42);
      playerHp = min(derived.maxHp, playerHp + derived.skillPower * (damage ?? 100) / 100);
      _effect(effect ?? 'vfx.monarch_domain', playerX, playerY, 2.4);
      return;
    }
    final behavior = switch (def?.pattern) {
      SkillPattern.cone => SkillId.slash,
      SkillPattern.volley => SkillId.storm,
      SkillPattern.burst => SkillId.monarchBurst,
      _ => skill,
    };

    // Smart Auto-Aim Assist (mobile-first): snap facing toward closest enemy within 5.5m
    if (autoAimEnabled && skill != SkillId.dash && enemies.isNotEmpty) {
      EnemyEntity? nearest;
      var bestD = 5.5;
      for (final e in enemies) {
        if (!_clearShot(playerX, playerY, e.x, e.y)) continue;
        final d = _dist(playerX, playerY, e.x, e.y);
        if (d < bestD) {
          bestD = d;
          nearest = e;
        }
      }
      if (nearest != null) {
        final dx = nearest.x - playerX;
        final dy = nearest.y - playerY;
        final l = max(0.01, sqrt(dx * dx + dy * dy));
        facingX = dx / l;
        facingY = dy / l;
      }
    }

    final aimAngle = atan2(facingY, facingX);

    switch (behavior) {
      case SkillId.slash:
        start('skill_slash', 0.36, 'slash');
        playerSquash = 1.22;
        slashArcs.add(
          SlashArc(
            x: playerX,
            y: playerY,
            angle: aimAngle,
            range: def?.range ?? 2.3,
            vfxSlot: effect,
            colorHex: economy.equippedAura.colorHex,
          ),
        );
        _damageEnemiesInCone(
          x: playerX,
          y: playerY,
          angle: aimAngle,
          range: def?.range ?? 2.55,
          halfArc: 1.05,
          baseDmg: derived.attack * ((damage ?? 115) / 100),
          knockback: 4.5,
        );
      case SkillId.dash:
        start('dash', 0.24, 'dash');
        _dashRange = def?.range;
        _effect(effect ?? 'vfx.dash_trail', playerX, playerY, 2.4);
        dashTimer = _dashDuration;
        dashDirX = moveInputX.abs() > 0.05 || moveInputY.abs() > 0.05
            ? moveInputX
            : facingX;
        dashDirY = moveInputX.abs() > 0.05 || moveInputY.abs() > 0.05
            ? moveInputY
            : facingY;
        final l = sqrt(dashDirX * dashDirX + dashDirY * dashDirY);
        if (l > 0.01) {
          dashDirX /= l;
          dashDirY /= l;
        }
        playerFlash = 0.22;
        _burstParticles(playerX, playerY, economy.equippedAura.colorHex, 10);
      case SkillId.storm:
        start('skill_storm', 0.42);
        shakeIntensity = max(shakeIntensity, 5.5);
        for (var i = 0; i < 6; i++) {
          final a = aimAngle + (i - 2.5) * 0.22;
          projectiles.add(
            Projectile(
              x: usesSceneMap ? playerX : playerX + cos(a) * 0.5,
              y: usesSceneMap ? playerY : playerY + sin(a) * 0.5,
              vx: cos(a) * 11.5,
              vy: sin(a) * 11.5,
              damage: derived.skillPower * ((damage ?? 72) / 100),
              fromPlayer: true,
              skill: SkillId.storm,
              vfxSlot: effect,
              colorHex: economy.equippedAura.colorHex,
              radius: 0.28,
              ttl: def?.range == null ? 1.4 : def!.range! / 11.5,
            ),
          );
        }
        slashArcs.add(
          SlashArc(
            x: playerX,
            y: playerY,
            angle: aimAngle,
            range: 2.8,
            colorHex: 0xFFA855F7,
          ),
        );
      case SkillId.monarchBurst:
        start('skill_domain', 0.55, 'domain');
        _effect(effect ?? 'vfx.monarch_domain', playerX, playerY, (def?.range ?? 4.1) * 2);
        shakeIntensity = max(shakeIntensity, 10.5);
        hitStopTimer = 0.045;
        telegraphs.add(
          TelegraphZone(
            x: playerX,
            y: playerY,
            radius: def?.range ?? 4.1,
            duration: 0.32,
            colorHex: economy.equippedAura.colorHex,
          ),
        );
        _damageEnemiesInRadius(
          x: playerX,
          y: playerY,
          radius: def?.range ?? 4.1,
          baseDmg:
              derived.skillPower *
              ((damage ?? 210) / 100) *
              (subEvolution == SubEvolution.abyssPyro ? 1.25 : 1.0),
          knockback: 7.5,
        );
        _burstParticles(playerX, playerY, economy.equippedAura.colorHex, 26);
        _banner(AppLocale.t('b_domain'));
    }
  }

  void _damageEnemiesInCone({
    required double x,
    required double y,
    required double angle,
    required double range,
    required double halfArc,
    required double baseDmg,
    required double knockback,
  }) {
    var hitAny = false;
    for (final e in enemies.toList()) {
      final dx = e.x - x;
      final dy = e.y - y;
      final d = sqrt(dx * dx + dy * dy);
      if (d > range + e.radius || !_clearShot(x, y, e.x, e.y)) continue;
      final a = atan2(dy, dx);
      final diff = _angleDiff(a, angle).abs();
      if (diff <= halfArc || d < 0.9) {
        _applyDamageToEnemy(e, baseDmg, dx, dy, d, knockback);
        hitAny = true;
      }
    }
    if (hitAny) {
      hitStopTimer = max(hitStopTimer, 0.025);
      shakeIntensity = max(shakeIntensity, 3.8);
    }
  }

  void _damageEnemiesInRadius({
    required double x,
    required double y,
    required double radius,
    required double baseDmg,
    required double knockback,
  }) {
    for (final e in enemies.toList()) {
      final dx = e.x - x;
      final dy = e.y - y;
      final d = sqrt(dx * dx + dy * dy);
      if (d <= radius + e.radius && _clearShot(x, y, e.x, e.y)) {
        _applyDamageToEnemy(e, baseDmg, dx, dy, d, knockback);
      }
    }
  }

  void _applyDamageToEnemy(
    EnemyEntity e,
    double rawDamage,
    double dx,
    double dy,
    double dist,
    double knockback,
  ) {
    if (_camp != null) _engageCamp(_camp!);
    final comboCritBonus = ((comboCount ~/ 10) * 0.05).clamp(0.0, 0.20);
    final isCrit =
        _rng.nextDouble() <
        (derived.critChance + comboCritBonus).clamp(0.05, 0.95);
    final dmg = rawDamage * (isCrit ? derived.critMultiplier : 1.0);
    _effect(e.hitEffect ?? 'vfx.hit_spark', e.x, e.y, 1.6);
    if (e.hitSound?.isNotEmpty == true) {
      onSfx?.call(e.hitSound!);
    } else if (isCrit) {
      onSfx?.call('crit');
    }
    e.hp -= dmg;
    if (e.kind.isBoss && phase == GamePhase.inDungeon) {
      onBossDamaged?.call(dmg);
    }
    e.flashTimer = 0.14;
    e.squash = 1.24;
    final safeD = max(0.05, dist);
    final kbFactor = e.kind.isBoss ? 0.25 : 1.0;
    e.vx += (dx / safeD) * knockback * kbFactor;
    e.vy += (dy / safeD) * knockback * kbFactor;

    comboCount++;
    comboTimer = 3.2;

    floatingTexts.add(
      FloatingText(
        x: e.x + (_rng.nextDouble() - 0.5) * 0.4,
        y: e.y,
        z: 1.5,
        text: isCrit ? '${dmg.round()}!' : '${dmg.round()}',
        colorHex: isCrit ? 0xFFFACC15 : 0xFFFFFFFF,
        isCrit: isCrit,
      ),
    );
    _burstParticles(
      e.x,
      e.y,
      isCrit ? 0xFFFACC15 : e.kind.colorHex,
      isCrit ? 9 : 5,
    );

    if (e.hp <= 0) {
      _killEnemy(e);
    }
  }

  void _killEnemy(EnemyEntity e) {
    if (!enemies.remove(e)) return;
    _ensureDailyReset();
    final slot = e.roomSlot;
    if (_route != null && slot != null) {
      if (!_route!.save.defeated.add(slot)) return;
      saveVersion++;
    }
    if (_camp != null) saveVersion++;
    enemiesSlain++;
    dailyKills++;
    // P-D: Bestiary kill tracking + infinite Hunter Mastery XP
    bestiaryKills[e.kind.name] = (bestiaryKills[e.kind.name] ?? 0) + 1;
    final mGain = e.kind.isBoss ? 15 : (e.tier == EnemyTier.normal ? 2 : 6);
    masteryXp += mGain;
    while (masteryXp >= masteryXpToNext) {
      masteryXp -= masteryXpToNext;
      masteryRank++;
    }
    // P-C: Deployed Shadow XP / leveling
    final sGain = e.kind.isBoss ? 30 : 8;
    for (final s in shadows) {
      if (s.alive) s.gainXp(sGain);
    }
    final gainXp = (e.kind.isBoss ? 95 : 18) * e.rank.difficulty;
    final ecoMult =
        ((phase == GamePhase.inDungeon && e.rank == GateRank.red &&
                currentWeeklyAffix == WeeklyAffix.ironHorde)
            ? 1.5
            : 1.0) *
        (1 + effectiveSkillRank(SkillNode.fortuneEye) * 0.025);
    final gainGold =
        (e.kind.isBoss ? 70 : 12) * e.rank.difficulty * ecoMult;
    final gainSilver =
        (e.kind.isBoss ? 95 : 22) * e.rank.difficulty * ecoMult;
    _grantXp(gainXp.round());
    economy.gold = min(_maxSaveCurrency, economy.gold + gainGold.round());
    economy.silver = min(_maxSaveCurrency, economy.silver + gainSilver.round());
    economy.seasonXp = min(
      _maxSaveCounterLarge,
      economy.seasonXp + (e.kind.isBoss ? 30 : 4),
    );
    _burstParticles(e.x, e.y, 0xFFA855F7, e.kind.isBoss ? 28 : 12);

    // Boss & elite biome material drops
    if (e.kind.isBoss) {
      final dropMat = switch (e.rank) {
        GateRank.e => ResourceKind.scrapIron,
        GateRank.d => ResourceKind.venomGland,
        GateRank.c => ResourceKind.manaHerb,
        GateRank.b => ResourceKind.frostCrystal,
        GateRank.a => ResourceKind.demonEmber,
        GateRank.s || GateRank.red => ResourceKind.abyssHeart,
      };
      final held = economy.materials[dropMat] ?? 0;
      final gained = min(2, _maxSaveCurrency - held);
      if (gained > 0) {
        economy.materials[dropMat] = held + gained;
        floatingTexts.add(
          FloatingText(
            x: e.x,
            y: e.y,
            z: 2.0,
            text: '+$gained ${AppLocale.t('res_${dropMat.name}')}',
            colorHex: 0xFFFACC15,
            isCrit: true,
          ),
        );
      }
    }

    // Shadow extraction chance ("ARISE!") — 3 attempts with progressive failure rates.
    final extractChance = e.kind.isBoss
        ? 0.95
        : (e.kind == EnemyKind.brute ? 0.50 : 0.34);
    if (shadows.length < derived.maxShadows &&
        _rng.nextDouble() < extractChance) {
      final baseFirstTry = e.kind.isBoss
          ? (e.tier == EnemyTier.sovereign ? 0.10 : 0.15)
          : (e.tier == EnemyTier.elite || e.tier == EnemyTier.miniBoss)
              ? 0.20
              : (e.rank.index >= GateRank.s.index
                  ? 0.25
                  : e.rank.index >= GateRank.c.index
                      ? 0.35
                      : 0.45);
      corpses.add(
        ExtractableCorpse(
          id: 'corpse_${_serial++}',
          kind: e.kind,
          rank: e.rank,
          x: e.x,
          y: e.y,
          ttl: 10.0,
          chance: baseFirstTry,
          attemptsLeft: 3,
          maxAttempts: 3,
        ),
      );
    }
    final camp = _camp;
    if (camp != null &&
        (camp.captain == e || (enemies.isEmpty && camp.isLastGuard(_spawnCursor)))) {
      _recordCampClear(camp);
    }
  }

  void _tryArise() {
    ExtractableCorpse? closest;
    var bestD = 3.2;
    for (final c in corpses) {
      final d = _dist(playerX, playerY, c.x, c.y);
      if (d < bestD && _clearShot(playerX, playerY, c.x, c.y)) {
        bestD = d;
        closest = c;
      }
    }
    if (closest == null) {
      // Smart single ARISE button: summon next ready undeployed shadow,
      // or recall the lowest-HP deployed shadow if all slots are active.
      if (canUseCombatActions) {
        final ready = shadows.where((s) => !s.deployed && !s.isOnReviveCooldown);
        if (ready.isNotEmpty && deployedShadows.length < derived.maxShadows) {
          _summonShadowById(ready.first.id);
          return;
        }
        final active = deployedShadows.toList()
          ..sort((a, b) => (a.hp / max(1.0, a.maxHp)).compareTo(b.hp / max(1.0, b.maxHp)));
        if (active.isNotEmpty) {
          _recallShadowById(active.first.id);
        }
      }
      return;
    }

    if (shadows.length >= derived.maxShadows) {
      corpses.remove(closest);
      _banner(AppLocale.t('b_shadow_full', {'m': '${derived.maxShadows}'}));
      return;
    }

    final mpCost = closest.kind.isBoss ? 35.0 : 15.0;
    if (playerMp < mpCost) {
      _banner(AppLocale.t('b_no_mana'));
      return;
    }
    playerMp -= mpCost;

    // Progressive 3-attempt chance + INT/Monarch Will bonus + Boss Essence pity.
    final attemptIndex = (closest.maxAttempts - closest.attemptsLeft).clamp(0, 2);
    final statBonus = min(
      0.25,
      baseStats.intl * 0.0025 + effectiveSkillRank(SkillNode.monarchWill) * 0.02,
    );
    var essenceBonus = 0.0;
    if (closest.kind.isBoss && bossEssence >= 3) {
      bossEssence -= 3;
      essenceBonus = 0.25;
    }
    final finalChance = (closest.chance + attemptIndex * 0.10 + statBonus + essenceBonus)
        .clamp(0.05, 0.98);

    if (_rng.nextDouble() <= finalChance) {
      corpses.remove(closest);
      final arch = ShadowArchetype.forKind(closest.kind);
      final rankScale = 1.0 + closest.rank.index * 0.18;
      final shadow = ShadowUnit(
        id: 'sh_${_serial++}',
        name: ShadowUnit.generateName(closest.kind, _serial, isAr: AppLocale.isAr),
        sourceKind: closest.kind,
        rank: closest.rank,
        damage: arch.baseDmg * rankScale,
        maxHp: arch.baseHp * rankScale,
        x: closest.x,
        y: closest.y,
      )..deployed = true;
      shadows.add(shadow);
      shadowsExtracted++;
      onSfx?.call('arise');
      if (subEvolution == SubEvolution.soulReaper) {
        playerHp = min(derived.maxHp, playerHp + derived.maxHp * 0.10);
      }
      _burstParticles(closest.x, closest.y, 0xFF7C3AED, 24);
      _effect('vfx.arise_portal', closest.x, closest.y, 3);
      floatingTexts.add(
        FloatingText(
          x: closest.x,
          y: closest.y,
          z: 1.9,
          text: AppLocale.t('arise_bang'),
          colorHex: 0xFFC084FC,
          isCrit: true,
        ),
      );
      shakeIntensity = max(shakeIntensity, 6.5);
      _banner(
        AppLocale.t('b_extracted', {
          'n': shadow.name,
          'c': '${shadows.length}',
          'm': '${derived.maxShadows}',
        }),
      );
    } else {
      closest.attemptsLeft--;
      if (closest.kind.isBoss) bossEssence++;
      shakeIntensity = max(shakeIntensity, 3.0);
      if (closest.attemptsLeft <= 0) {
        corpses.remove(closest);
      }
      floatingTexts.add(
        FloatingText(
          x: closest.x,
          y: closest.y,
          z: 1.6,
          text: closest.attemptsLeft > 0
              ? '${AppLocale.t('failed_txt')} (${closest.attemptsLeft})'
              : AppLocale.t('failed_txt'),
          colorHex: 0xFF94A3B8,
        ),
      );
    }
  }

  void _updateShadows(double dt) {
    final activeList = <ShadowUnit>[];
    for (final s in shadows) {
      if (s.reviveTimer > 0) {
        s.reviveTimer = max(0.0, s.reviveTimer - dt);
      }
      if (s.deployed && s.alive) activeList.add(s);
    }

    for (var i = 0; i < activeList.length; i++) {
      final s = activeList[i];
      final arch = s.archetype;
      final previousX = s.x;
      final previousY = s.y;
      if (s.flashTimer > 0) s.flashTimer -= dt;
      if (s.attackCooldown > 0) s.attackCooldown -= dt;
      s.animPhase += dt * 7.5;

      EnemyEntity? target;
      var bestScore = 9999.0;
      for (final e in enemies) {
        if (_camp?.engaged == false || !_clearShot(s.x, s.y, e.x, e.y)) continue;
        final d = _dist(s.x, s.y, e.x, e.y);
        if (shadowFormation == ShadowFormation.guard &&
            _dist(playerX, playerY, e.x, e.y) > 7.5) {
          continue;
        }
        final score = shadowFormation == ShadowFormation.hunt
            ? d + (e.hp / max(1.0, e.maxHp)) * 2.5
            : d;
        if (score < bestScore) {
          bestScore = score;
          target = e;
        }
      }

      if (target != null) {
        final dx = target.x - s.x;
        final dy = target.y - s.y;
        final d = max(0.01, sqrt(dx * dx + dy * dy));
        s.facingX = dx / d;
        s.facingY = dy / d;
        final desiredRange = target.radius + arch.attackRange;
        if (d > desiredRange) {
          s.x += (dx / d) * arch.moveSpeed * dt;
          s.y += (dy / d) * arch.moveSpeed * dt;
        } else if (s.attackCooldown <= 0) {
          s.attackCooldown = arch.attackCooldown;
          final roleMult = arch.role == ShadowRole.assassin ? 1.30 : 1.0;
          final sDmg =
              s.damage *
              roleMult *
              (subEvolution == SubEvolution.legionCommander ? 1.30 : 1.0);
          // Aggro the specific monster onto this specific shadow.
          target.aggroShadowId = s.id;
          target.aggroTimer = arch.tauntDuration;
          if (arch.role == ShadowRole.support) {
            playerMp = min(derived.maxMp, playerMp + 2.0);
          }
          if (arch.isRanged) {
            projectiles.add(
              Projectile(
                x: s.x,
                y: s.y,
                vx: (dx / d) * 8.5,
                vy: (dy / d) * 8.5,
                damage: sDmg,
                fromPlayer: true,
                colorHex: s.tier.auraColorHex,
                radius: 0.22,
                ttl: 1.4,
              ),
            );
          } else {
            _applyDamageToEnemy(target, sDmg, dx, dy, d, arch.isTank ? 3.0 : 2.2);
            slashArcs.add(
              SlashArc(
                x: s.x,
                y: s.y,
                angle: atan2(dy, dx),
                range: arch.role == ShadowRole.sovereign ? 2.0 : 1.4,
                colorHex: s.tier.auraColorHex,
                duration: 0.16,
              ),
            );
          }
        }
      } else {
        // Orbit around hunter
        final orbitAngle =
            worldTime * 1.1 + i * (pi * 2 / max(1, activeList.length));
        final ox = playerX + cos(orbitAngle) * 1.8;
        final oy = playerY + sin(orbitAngle) * 1.4;
        s.x += (ox - s.x) * min(1.0, dt * 4.5);
        s.y += (oy - s.y) * min(1.0, dt * 4.5);
      }

      final r = _resolveActor(previousX, previousY, s.x, s.y, 0.3);
      s.x = r.x;
      s.y = r.y;
      s.isMoving = _dist(previousX, previousY, s.x, s.y) > dt * 0.05;
    }

    // Shadow-vs-shadow circle separation (R-12) so allies never stack into one blob.
    for (var i = 0; i < activeList.length; i++) {
      for (var j = i + 1; j < activeList.length; j++) {
        final a = activeList[i];
        final b = activeList[j];
        final dx = b.x - a.x;
        final dy = b.y - a.y;
        final d2 = dx * dx + dy * dy;
        const minDist = 0.72;
        if (d2 < minDist * minDist) {
          final d = d2 > 0.0001 ? sqrt(d2) : 0.01;
          final nx = d2 > 0.0001 ? dx / d : cos(i * 1.3 + j);
          final ny = d2 > 0.0001 ? dy / d : sin(i * 1.3 + j);
          final push = (minDist - d) * 0.5;
          final ra = _resolveActor(a.x, a.y, a.x - nx * push, a.y - ny * push, 0.3);
          final rb = _resolveActor(b.x, b.y, b.x + nx * push, b.y + ny * push, 0.3);
          a.x = ra.x;
          a.y = ra.y;
          b.x = rb.x;
          b.y = rb.y;
        }
      }
    }
  }

  void _updateEnemies(double dt) {
    for (final e in enemies.toList()) {
      final startX = e.x, startY = e.y;
      if (e.flashTimer > 0) e.flashTimer -= dt;
      if (e.attackCooldown > 0) e.attackCooldown -= dt;
      e.squash += (1.0 - e.squash) * min(1.0, dt * 12);
      e.animPhase += dt * (e.kind.isBoss ? 4.2 : 6.4);

      // Apply knockback decay
      e.x += e.vx * dt;
      e.y += e.vy * dt;
      e.vx *= pow(0.08, dt).toDouble();
      e.vy *= pow(0.08, dt).toDouble();

      // Attack the specific shadow that hit this enemy while aggro is active.
      ShadowUnit? aggroShadow;
      if (e.aggroTimer > 0 && e.aggroShadowId != null) {
        e.aggroTimer = max(0.0, e.aggroTimer - dt);
        for (final s in shadows) {
          if (s.id == e.aggroShadowId && s.deployed && s.alive) {
            if (_dist(e.x, e.y, s.x, s.y) <= 12.0) aggroShadow = s;
            break;
          }
        }
        if (aggroShadow == null || e.aggroTimer <= 0) {
          e.aggroShadowId = null;
          e.aggroTimer = 0;
        }
      }
      final targetX = aggroShadow != null ? aggroShadow.x : playerX;
      final targetY = aggroShadow != null ? aggroShadow.y : playerY;
      final previousX = e.x;
      final previousY = e.y;
      final dx = targetX - e.x;
      final dy = targetY - e.y;
      final d = max(0.01, sqrt(dx * dx + dy * dy));
      e.facingX = dx / d;
      e.facingY = dy / d;

      if (e.isTelegraphing) {
        e.telegraphTimer -= dt;
        if (e.telegraphTimer <= 0) {
          // Execute boss slam against player AND any deployed shadows inside the ring.
          final radius = e.kind.isBoss ? 3.0 : 1.7;
          if (_dist(playerX, playerY, e.targetX, e.targetY) <= radius &&
              _clearShot(e.x, e.y, playerX, playerY)) {
            _damagePlayer(e.damage * 1.35);
          }
          for (final s in deployedShadows.toList()) {
            if (_dist(s.x, s.y, e.targetX, e.targetY) <= radius &&
                _clearShot(e.x, e.y, s.x, s.y)) {
              _damageShadow(s, e.damage * 1.15);
            }
          }
          _burstParticles(e.targetX, e.targetY, 0xFFEF4444, 18);
          shakeIntensity = max(shakeIntensity, 7.0);
          e.attackCooldown = e.kind.isBoss ? 2.1 : 1.5;
        }
      } else if (!_clearShot(e.x, e.y, targetX, targetY)) {
        e.isMoving = false;
      } else if (e.kind == EnemyKind.archer ||
          e.kind == EnemyKind.wisp ||
          e.kind == EnemyKind.wraith) {
        if (d > 5.8) {
          e.x += (dx / d) * e.speed * dt;
          e.y += (dy / d) * e.speed * dt;
        } else if (e.attackCooldown <= 0) {
          e.attackCooldown = 2.0;
          projectiles.add(
            Projectile(
              x: e.x,
              y: e.y,
              vx: (dx / d) * 6.4,
              vy: (dy / d) * 6.4,
              damage: e.damage,
              fromPlayer: false,
              colorHex: 0xFFFB923C,
            ),
          );
        }
      } else {
        if (d > e.radius + 0.72) {
          e.x += (dx / d) * e.speed * dt;
          e.y += (dy / d) * e.speed * dt;
        } else if (e.attackCooldown <= 0) {
          if (e.kind.isBoss) {
            final phases = _encounter?.bossPhaseThresholds;
            final stage = phases?.where((ratio) => e.hp <= e.maxHp * ratio).length ??
                (e.hp < e.maxHp * 0.5 ? 1 : 0);
            final enraged = stage > 0;
            if (enraged && !_bossEnragedBannerShown) {
              _bossEnragedBannerShown = true;
              _effect('vfx.boss_enrage', e.x, e.y, 4);
              _banner(AppLocale.t('b_enraged'));
              shakeIntensity = max(shakeIntensity, 8.5);
            }
            _bossPatternIndex = (_bossPatternIndex + 1) % 3;
            if (_bossPatternIndex == 1) {
              // Pattern 1: Big Ground Slam Telegraph
              e.targetX = phase == GamePhase.hub ? targetX : playerX;
              e.targetY = phase == GamePhase.hub ? targetY : playerY;
              final dur = enraged ? 0.58 - 0.04 * (stage - 1) : 0.78;
              e.telegraphTimer = dur;
              e.telegraphMax = dur;
              telegraphs.add(
                TelegraphZone(
                  x: e.targetX,
                  y: e.targetY,
                  radius: enraged ? 3.4 : 3.0,
                  duration: dur,
                  colorHex: 0xFFEF4444,
                ),
              );
            } else {
              // Pattern 2/3: Radial Orb Volley
              final orbCount = enraged ? 10 + 2 * (stage - 1) : 7;
              final baseAngle = atan2(dy, dx);
              for (var i = 0; i < orbCount; i++) {
                final a = baseAngle + (i / orbCount) * pi * 2;
                projectiles.add(
                  Projectile(
                    x: usesSceneMap ? e.x : e.x + cos(a) * 0.7,
                    y: usesSceneMap ? e.y : e.y + sin(a) * 0.7,
                    vx: cos(a) * (enraged ? 6.6 : 5.4),
                    vy: sin(a) * (enraged ? 6.6 : 5.4),
                    damage: e.damage * 0.85,
                    fromPlayer: false,
                    colorHex: enraged ? 0xFFA855F7 : 0xFFEF4444,
                    radius: 0.24,
                    ttl: 2.2,
                  ),
                );
              }
              _burstParticles(e.x, e.y, enraged ? 0xFFA855F7 : 0xFFEF4444, 14);
              e.attackCooldown = enraged ? 1.55 : 2.15;
            }
          } else {
            e.attackCooldown = 1.15;
            if (aggroShadow != null) {
              _damageShadow(aggroShadow, e.damage);
            } else {
              _damagePlayer(e.damage);
            }
          }
        }
      }

      final r = _resolveActor(startX, startY, e.x, e.y, e.radius);
      e.x = r.x;
      e.y = r.y;
      e.isMoving = _dist(previousX, previousY, e.x, e.y) > dt * 0.05;
    }

    // Enemy-vs-enemy circle separation (R-12) so swarms remain readable.
    for (var i = 0; i < enemies.length; i++) {
      for (var j = i + 1; j < enemies.length; j++) {
        final a = enemies[i];
        final b = enemies[j];
        final dx = b.x - a.x;
        final dy = b.y - a.y;
        final minDist = a.radius + b.radius + 0.08;
        final d2 = dx * dx + dy * dy;
        if (d2 < minDist * minDist) {
          final d = d2 > 0.0001 ? sqrt(d2) : 0.01;
          final nx = d2 > 0.0001 ? dx / d : cos(i * 1.7 + j);
          final ny = d2 > 0.0001 ? dy / d : sin(i * 1.7 + j);
          final push = (minDist - d) * 0.5;
          final ra = _resolveActor(
            a.x, a.y,
            a.x - nx * push,
            a.y - ny * push,
            a.radius,
          );
          final rb = _resolveActor(
            b.x, b.y,
            b.x + nx * push,
            b.y + ny * push,
            b.radius,
          );
          a.x = ra.x;
          a.y = ra.y;
          b.x = rb.x;
          b.y = rb.y;
        }
      }
    }
  }

  void _damagePlayer(double raw) {
    if (dashTimer > 0) return; // i-frames during Shadow Step
    final reduced = max(1.0, raw * (100.0 / (100.0 + derived.defense)));
    playerHp -= reduced;
    playerFlash = 0.22;
    shakeIntensity = max(shakeIntensity, 5.2);
    floatingTexts.add(
      FloatingText(
        x: playerX,
        y: playerY,
        z: 1.8,
        text: '-${reduced.round()}',
        colorHex: 0xFFEF4444,
      ),
    );
    if (playerHp <= 0) {
      playerHp = 0;
      if (phase != GamePhase.hub) phase = GamePhase.defeat;
      _banner(AppLocale.t('b_defeat'));
    }
  }

  void _updateProjectiles(double dt) {
    for (final p in projectiles.toList()) {
      final startX = p.x, startY = p.y;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.ttl -= dt;
      final outOfBounds = usesSceneMap
          ? !sceneMap.containsTerritory(p.x, p.y) ||
              !_clearShot(startX, startY, p.x, p.y)
          : (p.x.abs() > layout.halfWidth || p.y.abs() > layout.halfHeight);
      if (p.ttl <= 0 || outOfBounds) {
        projectiles.remove(p);
        continue;
      }

      // Projectile-vs-pillar collision (R-12, dungeon arenas only).
      if (!usesSceneMap) {
        var hitPillar = false;
        for (final pillar in layout.pillars) {
          if (_dist(p.x, p.y, pillar.x, pillar.y) <= p.radius + pillar.radius) {
            _burstParticles(p.x, p.y, p.colorHex, 3);
            hitPillar = true;
            break;
          }
        }
        if (hitPillar) {
          projectiles.remove(p);
          continue;
        }
      }

      if (p.fromPlayer) {
        for (final e in enemies.toList()) {
          if (_dist(p.x, p.y, e.x, e.y) <= p.radius + e.radius &&
              _clearShot(p.x, p.y, e.x, e.y)) {
            // In mapped rooms a fast volley can push a foe out of sight.
            // Use direction alone there and retain the existing arena impulse.
            final divisor = usesSceneMap ? sqrt(p.vx * p.vx + p.vy * p.vy) : 1.0;
            _applyDamageToEnemy(e, p.damage, p.vx, p.vy, divisor, 2.5);
            projectiles.remove(p);
            break;
          }
        }
      } else {
        if (_dist(p.x, p.y, playerX, playerY) <= p.radius + 0.42 &&
            _clearShot(p.x, p.y, playerX, playerY)) {
          _damagePlayer(p.damage);
          projectiles.remove(p);
        }
      }
    }
  }

  void _updateCorpses(double dt) {
    for (final c in corpses.toList()) {
      c.ttl -= dt;
      if (c.ttl <= 0) corpses.remove(c);
    }
  }

  void _updateParticlesAndFx(double dt) {
    for (final effect in combatEffects) {
      effect.elapsed += dt;
    }
    combatEffects.removeWhere((effect) => effect.elapsed >= 0.4);
    for (final s in slashArcs.toList()) {
      s.duration -= dt;
      if (s.duration <= 0) slashArcs.remove(s);
    }
    for (final a in afterImages.toList()) {
      a.ttl -= dt;
      if (a.ttl <= 0) afterImages.remove(a);
    }
    for (final t in telegraphs.toList()) {
      t.duration -= dt;
      if (t.duration <= 0) telegraphs.remove(t);
    }
    for (final p in particles.toList()) {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.z = max(0, p.z + p.vz * dt);
      p.vz -= 9.5 * dt;
      p.ttl -= dt;
      if (p.ttl <= 0) particles.remove(p);
    }
    for (final f in floatingTexts.toList()) {
      f.z += dt * 1.45;
      f.ttl -= dt;
      if (f.ttl <= 0) floatingTexts.remove(f);
    }
  }

  void _handleTowerFloorVictory() {
    final clearedFloor = _enteredFloor;
    phase = GamePhase.victory;
    bestTowerFloor = max(bestTowerFloor, clearedFloor);
    currentTowerFloor = min(clearedFloor + 1, _maxSaveFloor);

    final band = _towerBand;
    final rewardFloor = min(clearedFloor, band?.rewardCap ?? _maxSaveFloor);
    final rewardCrystals = min(_maxSaveCurrency - economy.manaCrystals,
        band?.crystals ?? (10 + min(40, rewardFloor * 0.8)).round());
    final rewardShards = min(_maxSaveCurrency - economy.shadowShards,
        band?.shards ?? (3 + min(26, rewardFloor * 0.55) + (rewardFloor ~/ 5) * 2).round());
    economy.silver = min(_maxSaveCurrency, economy.silver + (band?.silver ?? 45 + rewardFloor * 18));
    economy.gold = min(_maxSaveCurrency, economy.gold + (band?.gold ?? 30 + rewardFloor * 12));
    economy.manaCrystals += rewardCrystals;
    economy.shadowShards += rewardShards;
    economy.seasonXp = min(_maxSaveCounterLarge, economy.seasonXp + 25 + rewardFloor * 4);
    if (clearedFloor >= 25 && clearedFloor % 5 == 0) {
      economy.materials[ResourceKind.abyssHeart] =
          min(_maxSaveCurrency, (economy.materials[ResourceKind.abyssHeart] ?? 0) + 1);
    }

    final item = GearItem.generate(
      rng: _rng,
      level: max(level, rewardFloor),
      rarity: _rollRarity(band?.lootRank ?? currentRank),
      serial: _serial++,
    );
    lastRunLoot.add(item);
    inventory.add(item);
    saveVersion++;
    _banner(
      AppLocale.t('b_tower_cleared', {
        'f': '$clearedFloor',
        'c': '$rewardCrystals',
        'sh': '$rewardShards',
      }),
    );
  }

  void _handleVictory() {
    phase = GamePhase.victory;
    _ensureDailyReset();
    economy.totalGatesCleared++;
    economy.gateClears[currentRank.name] =
        (economy.gateClears[currentRank.name] ?? 0) + 1;
    dailyGates++;
    if (currentRank == GateRank.d || currentRank == GateRank.c) {
      dcGatesCleared++;
    }
    if (currentRank == GateRank.red) economy.redGatesCleared++;

    // Earnable crystals, keys & gold â€” fair F2P progression!
    final rewardGold = (75 * currentRank.difficulty).round();
    final rewardCrystals = min(
      _maxSaveCurrency - economy.manaCrystals,
      14 + currentRank.index * 8,
    );
    economy.gold = min(_maxSaveCurrency, economy.gold + rewardGold);
    economy.manaCrystals += rewardCrystals;
    if (currentRank == GateRank.red &&
        currentWeeklyAffix == WeeklyAffix.bloodMoon) {
      economy.shadowShards = min(_maxSaveCurrency, economy.shadowShards + 12);
    }
    economy.seasonXp = min(
      _maxSaveCounterLarge,
      economy.seasonXp + 45 + currentRank.index * 15,
    );
    if (currentRank == GateRank.e || _rng.nextDouble() < 0.45) {
      economy.gateKeys = min(_maxSaveCurrency, economy.gateKeys + 1);
    }

    // Use the same roll count reserved at admission.
    final rolls = _gateRolls(currentRank);
    for (var i = 0; i < rolls; i++) {
      final rarity = _rollRarity(currentRank);
      final item = GearItem.generate(
        rng: _rng,
        level: min(max(1, level + 1), currentRank.recommendedMaxLevel),
        rarity: rarity,
        serial: _serial++,
      );
      lastRunLoot.add(item);
      inventory.add(item);
    }
    _banner(
      AppLocale.t('b_victory', {
        'r': currentRank.label,
        'c': '$rewardCrystals',
      }),
    );
    saveVersion++;
    if (economy.totalGatesCleared == 1) {
      _triggerStoryOnce(
        'first_clear',
        AppLocale.t('story_clear_title'),
        AppLocale.t('story_clear_body'),
      );
    }
  }

  /// Computes normalized drop probabilities for [rank] and [dropBonus].
  /// At `dropBonus <= 0` (or NaN), returns the exact published base odds.
  /// Higher `dropBonus` multiplicatively boosts rarer weights without ever
  /// clamping rolls to 0.0 or guaranteeing Mythic drops. Total is always 1.0.
  /// Non-finite bonus values are handled explicitly: NaN -> 0.0,
  /// +Infinity -> 0.90, -Infinity -> 0.0.
  static Map<ItemRarity, double> computeAdjustedDropOdds(
    GateRank rank,
    double dropBonus,
  ) {
    final baseOdds = EconomyState.dungeonDropOdds(rank);
    final double bonus;
    if (dropBonus.isNaN) {
      bonus = 0.0;
    } else if (dropBonus == double.infinity) {
      bonus = 0.90;
    } else if (dropBonus == double.negativeInfinity) {
      bonus = 0.0;
    } else {
      bonus = dropBonus.clamp(0.0, 0.90).toDouble();
    }
    const rarityLuckScale = <ItemRarity, double>{
      ItemRarity.common: 0.0,
      ItemRarity.uncommon: 0.25,
      ItemRarity.rare: 0.60,
      ItemRarity.epic: 1.10,
      ItemRarity.legendary: 1.60,
      ItemRarity.mythic: 2.10,
    };

    final weighted = <ItemRarity, double>{};
    var total = 0.0;
    for (final rarity in ItemRarity.values) {
      final base = baseOdds[rarity] ?? 0.0;
      final w = base <= 0.0
          ? 0.0
          : base * (1.0 + bonus * (rarityLuckScale[rarity] ?? 0.0));
      weighted[rarity] = w;
      total += w;
    }

    if (!total.isFinite || total <= 0.0) {
      return Map<ItemRarity, double>.from(baseOdds);
    }
    return {
      for (final rarity in ItemRarity.values)
        rarity: (weighted[rarity] ?? 0.0) / total,
    };
  }

  /// Maps a uniform sample in `[0, 1]` to a rarity using [odds].
  ///
  /// Zero-probability rarities are never returned. If the cumulative sum is
  /// short of 1.0 due to floating-point rounding (or for roll == 1.0), the
  /// fallback is the lowest-probability rarity with a positive weight rather
  /// than a zero-probability rarity.
  static ItemRarity rollRarityFromOdds(
    Map<ItemRarity, double> odds,
    double roll,
  ) {
    final sample = roll.isFinite ? roll.clamp(0.0, 1.0).toDouble() : 0.0;
    var acc = 0.0;
    ItemRarity? fallback;
    for (final rarity in ItemRarity.values.reversed) {
      final p = odds[rarity] ?? 0.0;
      if (!(p > 0.0) || !p.isFinite) continue;
      fallback = rarity;
      acc += p;
      if (sample < acc) return rarity;
    }
    return fallback ?? ItemRarity.common;
  }

  ItemRarity _rollRarity(GateRank rank) {
    final odds = computeAdjustedDropOdds(rank, derived.dropBonus);
    final rolled = rollRarityFromOdds(odds, _rng.nextDouble());
    final threshold = EconomyState.pityThresholdFor(rank);
    final minRarity = EconomyState.pityMinRarityFor(rank);
    final currentPity = economy.rankDropPity[rank.name] ?? 0;
    if (rolled.index >= minRarity.index) {
      economy.rankDropPity[rank.name] = 0;
      return rolled;
    }
    if (currentPity + 1 >= threshold) {
      economy.rankDropPity[rank.name] = 0;
      return minRarity;
    }
    economy.rankDropPity[rank.name] = currentPity + 1;
    return rolled;
  }

  /// Deterministic RNG-backed rarity roll exposed for regression tests.
  ItemRarity debugRollRarity(GateRank rank) => _rollRarity(rank);

  void _grantXp(int amount) {
    xp += amount;
    while (xp >= xpToNextLevel) {
      xp -= xpToNextLevel;
      level++;
      statPoints += 3;
      if (level % 2 == 0) skillPoints += 1;
      // A multi-level award has one final stat refresh and one feedback burst.
      if (xp >= xpToNextLevel) continue;
      onSfx?.call('level_up');
      _recomputeDerived();
      playerHp = derived.maxHp;
      playerMp = derived.maxMp;
      _burstParticles(playerX, playerY, 0xFF38BDF8, 22);
      _effect('vfx.level_up_burst', playerX, playerY, 3);
      floatingTexts.add(
        FloatingText(
          x: playerX,
          y: playerY,
          z: 2.2,
          text: AppLocale.t('level_up_txt'),
          colorHex: 0xFF38BDF8,
          isCrit: true,
        ),
      );
      _banner(AppLocale.t('b_level_up', {'l': '$level'}));
    }
  }

  void _allocateStat(String key) {
    if (statPoints <= 0) return;
    statPoints--;
    statPointsSpent++;
    baseStats = switch (key) {
      'str' => baseStats.copyWith(str: baseStats.str + 1),
      'agi' => baseStats.copyWith(agi: baseStats.agi + 1),
      'vit' => baseStats.copyWith(vit: baseStats.vit + 1),
      'intl' => baseStats.copyWith(intl: baseStats.intl + 1),
      'per' => baseStats.copyWith(per: baseStats.per + 1),
      _ => baseStats,
    };
    _recomputeDerived();
  }

  void _equipItem(String itemId) {
    final idx = inventory.indexWhere((e) => e.id == itemId);
    if (idx == -1) return;
    final item = inventory.removeAt(idx);
    final prev = equipped[item.slot];
    equipped[item.slot] = item;
    if (prev != null) inventory.add(prev);
    _recomputeDerived();
    _banner(
      AppLocale.t('b_equipped', {
        'n': item.displayName,
      }),
    );
  }

  // A voluntary transaction must fit in full before it consumes a cost or claim.
  bool _tryCredit({
    int gold = 0,
    int silver = 0,
    int shards = 0,
    int crystals = 0,
    int keys = 0,
  }) {
    if (economy.gold + gold > _maxSaveCurrency ||
        economy.silver + silver > _maxSaveCurrency ||
        economy.shadowShards + shards > _maxSaveCurrency ||
        economy.manaCrystals + crystals > _maxSaveCurrency ||
        economy.gateKeys + keys > _maxSaveCurrency) {
      _banner(AppLocale.t('reward_full'));
      return false;
    }
    economy.gold += gold;
    economy.silver += silver;
    economy.shadowShards += shards;
    economy.manaCrystals += crystals;
    economy.gateKeys += keys;
    return true;
  }

  void _salvageItem(String itemId) {
    final idx = inventory.indexWhere((e) => e.id == itemId);
    if (idx == -1) return;
    final item = inventory[idx];
    if (!_tryCredit(gold: item.salvageGold, shards: item.salvageShards)) return;
    inventory.removeAt(idx);
    _banner(
      AppLocale.t('b_salvaged', {
        'g': '${item.salvageGold}',
        's': '${item.salvageShards}',
      }),
    );
  }

  void _enhanceSlot(EquipmentSlot slot) {
    final item = equipped[slot];
    if (item == null) return;
    if (item.enhanceLevel >= GearItem.maxEnhanceLevel) {
      _banner(
        AppLocale.t('b_enhance_max', {'slot': AppLocale.t('slot_${slot.name}')}),
      );
      return;
    }
    final costGold = GearItem.enhanceGoldCost(item.enhanceLevel);
    final costShards = GearItem.enhanceShardCost(item.enhanceLevel);
    if (economy.gold < costGold || economy.shadowShards < costShards) {
      _banner(
        AppLocale.t('b_need_enhance', {'g': '$costGold', 's': '$costShards'}),
      );
      return;
    }
    economy.gold -= costGold;
    economy.shadowShards -= costShards;
    final pity = economy.enhancePity[slot.name] ?? 0;
    final chance = (GearItem.enhanceBaseChance(item.enhanceLevel) + pity * 0.08)
        .clamp(0.0, 1.0);
    if (_rng.nextDouble() < chance) {
      economy.enhancePity[slot.name] = 0;
      equipped[slot] = item.enhanced();
      _recomputeDerived();
      _banner(
        AppLocale.t('b_enhanced', {
          'slot': AppLocale.t('slot_${slot.name}'),
          'lv': '${equipped[slot]!.enhanceLevel}',
        }),
      );
    } else {
      // Fail-safe: never destroys or downgrades gear; grants +8% pity bonus.
      economy.enhancePity[slot.name] = pity + 1;
      _banner(
        AppLocale.t('b_enhance_fail', {
          'slot': AppLocale.t('slot_${slot.name}'),
        }),
      );
    }
    saveVersion++;
  }

  int get keyPackCost => GameCatalog.active?.keyPackCost ?? EconomyState.keyPackCostCrystals;

  void _buyKeyPack() {
    if (economy.manaCrystals < keyPackCost) {
      _banner(AppLocale.t('b_no_crystals'));
      return;
    }
    if (!_tryCredit(keys: 5)) return;
    economy.manaCrystals -= keyPackCost;
    _banner(AppLocale.t('b_bought_keys'));
  }

  void _buyAura(AuraSkin aura) {
    if (economy.unlockedAuras.contains(aura)) {
      economy.equippedAura = aura;
      return;
    }
    if (economy.manaCrystals < aura.crystalCost) {
      _banner(AppLocale.t('b_no_crystals'));
      return;
    }
    economy.manaCrystals -= aura.crystalCost;
    economy.unlockedAuras.add(aura);
    economy.equippedAura = aura;
    _banner(
      AppLocale.t('b_aura_equipped', {'a': AppLocale.t('aura_${aura.name}')}),
    );
  }

  void _summonRelic() {
    if (!_canAddGear()) return;
    if (economy.manaCrystals < EconomyState.summonCostCrystals) {
      _banner(AppLocale.t('b_no_crystals'));
      return;
    }
    economy.manaCrystals -= EconomyState.summonCostCrystals;
    economy.pityCounter++;
    ItemRarity rarity;
    if (economy.pityCounter >= EconomyState.epicPityThreshold) {
      economy.pityCounter = 0;
      rarity = _rng.nextDouble() < 0.25
          ? ItemRarity.legendary
          : ItemRarity.epic;
    } else {
      final r = _rng.nextDouble();
      if (r < 0.025) {
        rarity = ItemRarity.mythic;
      } else if (r < 0.11) {
        rarity = ItemRarity.legendary;
      } else if (r < 0.32) {
        rarity = ItemRarity.epic;
      } else if (r < 0.7) {
        rarity = ItemRarity.rare;
      } else {
        rarity = ItemRarity.uncommon;
      }
    }
    final item = GearItem.generate(
      rng: _rng,
      level: max(level, 2),
      rarity: rarity,
      serial: _serial++,
    );
    inventory.insert(0, item);
    itemsCrafted++;
    _banner(
      AppLocale.t('b_summoned', {
        'n': item.displayName,
      }),
    );
  }

  void _claimDailyBonus() {
    if (economy.dailyClaimed) {
      _banner(AppLocale.t('b_daily_already'));
      return;
    }
    if (!_tryCredit(keys: 3, crystals: 60, gold: 150)) return;
    economy.dailyClaimed = true;
    _banner(AppLocale.t('b_daily_ok'));
  }

  void _triggerStoryOnce(String id, String title, String body) {
    if (seenStoryIds.contains(id)) return;
    seenStoryIds.add(id);
    activeStoryTitle = title;
    activeStoryBody = body;
  }

  void dismissStory() {
    activeStoryTitle = null;
    activeStoryBody = null;
  }

  static int craftShardCost(ItemRarity rarity) {
    final override = GameCatalog.active?.forge[rarity]?.shards;
    if (override != null) return override;
    return switch (rarity) {
      ItemRarity.rare => 25,
      ItemRarity.epic => 85,
      ItemRarity.legendary => 280,
      ItemRarity.mythic => 800,
      _ => 12,
    };
  }

  static int craftGoldCost(ItemRarity rarity) {
    final override = GameCatalog.active?.forge[rarity]?.gold;
    if (override != null) return override;
    return switch (rarity) {
      ItemRarity.rare => 600,
      ItemRarity.epic => 2800,
      ItemRarity.legendary => 11000,
      ItemRarity.mythic => 35000,
      _ => 120,
    };
  }

  void _craftGuaranteedGear(ItemRarity rarity, String? designId) {
    final design = GameCatalog.active?.gear[designId];
    if (designId != null && design?.rarity != rarity) return;
    if (!_canAddGear()) return;
    final shards = craftShardCost(rarity);
    final gold = craftGoldCost(rarity);
    if (economy.shadowShards < shards || economy.gold < gold) {
      _banner(
        AppLocale.t('b_need_craft', {
          's': '$shards',
          'g': '$gold',
          'r': AppLocale.t('rarity_${rarity.name}'),
        }),
      );
      return;
    }
    economy.shadowShards -= shards;
    economy.gold -= gold;
    final item = GearItem.generate(
      rng: _rng,
      level: max(level, rarity == ItemRarity.mythic ? 12 : 4),
      designId: designId,
      designName: design?.name.en,
      forgeCost: (gold: gold, shards: shards),
      forcedSlot: design?.slot ?? GameCatalog.active?.forge[rarity]?.slot,
      forcedQualityPct: GameCatalog.active?.forge[rarity]?.qualityPct,
      rarity: rarity,
      serial: _serial++,
    );
    inventory.insert(0, item);
    itemsCrafted++;
    _banner(
      AppLocale.t('b_crafted', {
        'n': item.displayName,
      }),
    );
  }

  void _salvageByRarity(ItemRarity maxRarity) {
    var count = 0;
    var goldSum = 0;
    var shardSum = 0;
    bool eligible(GearItem item) => item.rarity.index <= maxRarity.index;
    for (final item in inventory.where(eligible)) {
      count++;
      goldSum += item.salvageGold;
      shardSum += item.salvageShards;
    }
    if (count == 0) {
      _banner(
        AppLocale.t('b_salvage_none', {
          'r': AppLocale.t('rarity_${maxRarity.name}'),
        }),
      );
      return;
    }
    if (!_tryCredit(gold: goldSum, shards: shardSum)) return;
    inventory.removeWhere(eligible);
    _banner(
      AppLocale.t('b_salvage_bulk', {
        'n': '$count',
        'g': '$goldSum',
        's': '$shardSum',
      }),
    );
  }

  String exportSaveJson() {
    return jsonEncode({
      'version': 1,
      'serial': _serial,
      'level': level,
      'xp': xp,
      'masteryRank': masteryRank,
      'masteryXp': masteryXp,
      'bestiaryKills': bestiaryKills,
      'statPoints': statPoints,
      'skillPoints': skillPoints,
      'skillRanks': skillRanks.map((k, v) => MapEntry(k.name, v)),
      'hunterClass': hunterClass.name,
      if (classDesignId != null) 'classDesignId': classDesignId,
      'subEvolution': subEvolution.name,
      'baseStats': baseStats.toJson(),
      'economy': {
        'silver': economy.silver,
        'gold': economy.gold,
        'manaCrystals': economy.manaCrystals,
        'gateKeys': economy.gateKeys,
        'shadowShards': economy.shadowShards,
        'hpPotions': economy.hpPotions,
        'mpPotions': economy.mpPotions,
        'materials': economy.materials.map((k, v) => MapEntry(k.name, v)),
        'pityCounter': economy.pityCounter,
        'dailyClaimed': economy.dailyClaimed,
        'seasonXp': economy.seasonXp,
        'totalGatesCleared': economy.totalGatesCleared,
        'redGatesCleared': economy.redGatesCleared,
        'gateClears': economy.gateClears,
        'rankDropPity': economy.rankDropPity,
        'enhancePity': economy.enhancePity,
        'unlockedAuras': economy.unlockedAuras.map((e) => e.name).toList(),
        'equippedAura': economy.equippedAura.name,
        'claimedPassLevels': economy.claimedPassLevels.toList(),
      },
      'quests': {
        'nodesGathered': nodesGathered,
        'enemiesSlain': enemiesSlain,
        'statPointsSpent': statPointsSpent,
        'shadowsExtracted': shadowsExtracted,
        'itemsCrafted': itemsCrafted,
        'dcGatesCleared': dcGatesCleared,
        'claimedQuestIds': claimedQuestIds.toList(),
        'dailyDateKey': dailyDateKey,
        'dailyKills': dailyKills,
        'dailyGathers': dailyGathers,
        'dailyGates': dailyGates,
        'dailyTrialClaimed': dailyTrialClaimed,
        'dailyStreak': dailyStreak,
      },
      'equipped': equipped.map((k, v) => MapEntry(k.name, v.toJson())),
      'inventory': inventory.map((e) => e.toJson()).toList(),
      'shadows': shadows
          .map(
            (s) => {
              'id': s.id,
              'name': s.name,
              'sourceKind': s.sourceKind.name,
              'rank': s.rank.name,
              'damage': s.baseDamage,
              'maxHp': s.baseMaxHp,
              'tier': s.tier.name,
              'level': s.shadowLevel,
              'xp': s.shadowXp,
            },
          )
          .toList(),
      'seenStoryIds': seenStoryIds.toList(),
      if (_campRespawns.isNotEmpty) 'campRespawns': _campRespawns,
      if (_route != null) 'dungeonRun': _route!.save.toJson(),
      if (_placements.isNotEmpty)
        'gatePlacements': _placements.map((rank, spot) => MapEntry(rank.name, spot.toJson())),
      if (_guideArrival != null) 'guideArrival': _guideArrival!.name,
      if (_rideCount != 0) 'guideRides': _rideCount,
      'claimedAchievementIds': claimedAchievementIds.toList(),
      'settings': {
        'autoAimEnabled': autoAimEnabled,
        'hapticsEnabled': hapticsEnabled,
        'sfxEnabled': sfxEnabled,
        'autoBattleEnabled': autoBattleEnabled,
      },
      'tower': {'currentFloor': currentTowerFloor, 'bestFloor': bestTowerFloor},
    });
  }

  /// Atomically validates and imports a version-1 save.
  ///
  /// Parsing/validation completes before any simulation field is mutated; on
  /// failure the simulation is unchanged and [lastImportError] is populated.
  bool importSaveJson(String raw) {
    _ParsedSave parsed;
    try {
      parsed = _ParsedSave.parse(raw);
    } catch (e) {
      lastImportError = 'Save import failed: $e';
      return false;
    }
    final backup = exportSaveJson();
    try {
      _applyParsedSave(parsed);
      lastImportError = null;
      return true;
    } catch (e) {
      // Defensive rollback: validation should make apply non-throwing, but a
      // failed import must never leave a partially mutated simulation.
      try {
        _applyParsedSave(_ParsedSave.parse(backup));
      } catch (_) {}
      lastImportError = 'Save import failed: $e';
      return false;
    }
  }

  void _applyParsedSave(_ParsedSave p) {
    if (inMappedGate || inTowerMode) returnToHub();
    _leaveCampMap();
    _campRespawns
      ..clear()
      ..addAll(p.campRespawns);
    level = p.level;
    xp = p.xp;
    masteryRank = p.masteryRank;
    masteryXp = p.masteryXp;
    bestiaryKills
      ..clear()
      ..addAll(p.bestiaryKills);
    statPoints = p.statPoints;
    skillPoints = p.skillPoints;
    skillRanks
      ..clear()
      ..addAll(p.skillRanks ?? {for (final node in SkillNode.values) node: 0});
    hunterClass = p.hunterClass ?? HunterClass.novice;
    classDesignId = p.classDesignId;
    subEvolution = p.subEvolution ?? SubEvolution.none;
    baseStats = p.baseStats ?? const HunterStats();

    final eco = p.economy ?? _ParsedEconomy();
    economy.silver = eco.silver;
    economy.gold = eco.gold;
    economy.manaCrystals = eco.manaCrystals;
    economy.gateKeys = eco.gateKeys;
    economy.shadowShards = eco.shadowShards;
    economy.hpPotions = eco.hpPotions;
    economy.mpPotions = eco.mpPotions;
    economy.materials
      ..clear()
      ..addAll(eco.materials);
    economy.pityCounter = eco.pityCounter;
    economy.dailyClaimed = eco.dailyClaimed;
    economy.seasonXp = eco.seasonXp;
    economy.totalGatesCleared = eco.totalGatesCleared;
    economy.redGatesCleared = eco.redGatesCleared;
    economy.gateClears
      ..clear()
      ..addAll({for (final r in GateRank.values) r.name: 0})
      ..addAll(eco.gateClears);
    economy.rankDropPity
      ..clear()
      ..addAll({for (final r in GateRank.values) r.name: 0})
      ..addAll(eco.rankDropPity);
    economy.enhancePity
      ..clear()
      ..addAll({for (final s in EquipmentSlot.values) s.name: 0})
      ..addAll(eco.enhancePity);
    economy.unlockedAuras
      ..clear()
      ..addAll(eco.unlockedAuras);
    economy.equippedAura = eco.equippedAura;
    economy.claimedPassLevels
      ..clear()
      ..addAll(eco.claimedPassLevels);

    final quests = p.quests ?? _ParsedQuests();
    nodesGathered = quests.nodesGathered;
    enemiesSlain = quests.enemiesSlain;
    statPointsSpent = quests.statPointsSpent;
    shadowsExtracted = quests.shadowsExtracted;
    itemsCrafted = quests.itemsCrafted;
    dcGatesCleared = quests.dcGatesCleared;
    claimedQuestIds
      ..clear()
      ..addAll(quests.claimedQuestIds);
    dailyDateKey = quests.dailyDateKey;
    dailyKills = quests.dailyKills;
    dailyGathers = quests.dailyGathers;
    dailyGates = quests.dailyGates;
    dailyTrialClaimed = quests.dailyTrialClaimed;
    dailyStreak = quests.dailyStreak;

    equipped
      ..clear()
      ..addAll(p.equipped ?? const <EquipmentSlot, GearItem>{});
    inventory
      ..clear()
      ..addAll(p.inventory ?? const <GearItem>[]);
    shadows
      ..clear()
      ..addAll(p.shadows ?? const <ShadowUnit>[]);
    seenStoryIds
      ..clear()
      ..addAll(p.seenStoryIds ?? const <String>{});
    claimedAchievementIds
      ..clear()
      ..addAll(p.claimedAchievementIds ?? const <String>{});

    final settings = p.settings ?? _ParsedSettings();
    autoAimEnabled = settings.autoAimEnabled;
    hapticsEnabled = settings.hapticsEnabled;
    sfxEnabled = settings.sfxEnabled;
    autoBattleEnabled = settings.autoBattleEnabled;

    final tower = p.tower ?? _ParsedTower();
    currentTowerFloor = tower.currentFloor;
    bestTowerFloor = tower.bestFloor;

    // Restore or safely derive _serial so reloaded saves never collide on IDs.
    _serial = max(_serial, p.serialFloor);
    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
    _ensureDailyReset();
    _placements
      ..clear()
      ..addAll(p.placements);
    _rideCount = p.rideCount;
    _guideArrival = p.guideArrival;
    if (_guideArrival != null) _restoreGuideArrival();
    if (p.dungeonRun != null) _restoreRoute(p.dungeonRun!);
    if (phase == GamePhase.hub) _settleTrials(EngineConfig.active);
  }

  void debugGrantResources() {
    if (!_tryCredit(gold: 1000, crystals: 200, keys: 10, shards: 20)) return;
    _banner(AppLocale.t('b_dbg_res'));
  }

  void debugLevelUp() {
    _grantXp(xpToNextLevel);
  }

  void debugSpawnBoss() {
    if (phase != GamePhase.inDungeon) {
      enterGate(currentRank);
    }
    if (phase != GamePhase.inDungeon) return;
    _spawnEnemy(
      EnemyKind.boss,
      0,
      -layout.halfHeight + 2.5,
      layout.rank.difficulty,
    );
    _banner(AppLocale.t('b_dbg_boss'));
  }

  void debugClearWave() {
    if (phase != GamePhase.inDungeon) return;
    for (final e in enemies.toList()) {
      _killEnemy(e);
    }
    _banner(AppLocale.t('b_dbg_wave'));
  }

  void debugSpawnAriseCorpse() {
    if (phase != GamePhase.inDungeon) return;
    corpses.add(
      ExtractableCorpse(
        id: 'dbg_corpse_${_serial++}',
        kind: EnemyKind.boss,
        rank: currentRank,
        x: playerX + facingX * 1.4,
        y: playerY + facingY * 1.4,
        ttl: 12.0,
        chance: 1.0,
      ),
    );
    _banner(AppLocale.t('b_dbg_arise'));
  }

  void debugForceEpicDrop() {
    if (!_canAddGear()) return;
    final item = GearItem.generate(
      rng: _rng,
      level: max(level, 5),
      rarity: ItemRarity.epic,
      serial: _serial++,
    );
    inventory.insert(0, item);
    _banner(
      AppLocale.t('b_dbg_epic', {
        'n': item.displayName,
      }),
    );
  }

  void _upgradeSkillNode(SkillNode node) {
    if (skillPoints <= 0) {
      _banner(AppLocale.t('b_no_skill_points'));
      return;
    }
    final current = skillRank(node);
    if (current >= classSkillLimit(node) || missingPrerequisite(node) != null) return;
    skillPoints--;
    skillRanks[node] = current + 1;
    _recomputeDerived();
    _banner(
      AppLocale.t('b_node_upgraded', {
        'n': AppLocale.t('node_${node.name}'),
        'r': '${current + 1}',
      }),
    );
  }

  bool refineScrapToSilver() {
    final count = economy.materials[ResourceKind.scrapIron] ?? 0;
    if (count < 3) {
      _banner(AppLocale.t('b_need_refine'));
      return false;
    }
    if (!_tryCredit(silver: 45)) return false;
    economy.materials[ResourceKind.scrapIron] = count - 3;
    saveVersion++;
    _banner(AppLocale.t('b_refined_scrap'));
    return true;
  }

  bool refineRareMatToShards() {
    const candidates = [
      ResourceKind.venomGland,
      ResourceKind.frostCrystal,
      ResourceKind.demonEmber,
    ];
    for (final k in candidates) {
      final count = economy.materials[k] ?? 0;
      if (count >= 2) {
        if (!_tryCredit(shards: 4)) return false;
        economy.materials[k] = count - 2;
        saveVersion++;
        _banner(
          AppLocale.t('b_refined_essence', {'m': AppLocale.t('res_${k.name}')}),
        );
        return true;
      }
    }
    _banner(AppLocale.t('b_need_refine'));
    return false;
  }

  bool respecStats() {
    final refund =
        (baseStats.str - 10) +
        (baseStats.agi - 10) +
        (baseStats.vit - 10) +
        (baseStats.intl - 10) +
        (baseStats.per - 10);
    if (refund <= 0) return false;
    final costGold = level >= 20 ? 100 : 0;
    if (economy.gold < costGold) {
      _banner(AppLocale.t('b_respec_gold', {'g': '$costGold'}));
      return false;
    }
    economy.gold -= costGold;
    baseStats = const HunterStats();
    statPoints += refund;
    _recomputeDerived();
    saveVersion++;
    _banner(AppLocale.t('b_respec_done', {'p': '$refund'}));
    return true;
  }

  bool claimPassReward(int passLevel) {
    final reward = EconomyState.passRewards[passLevel];
    if (reward == null) return false;
    if (economy.seasonLevel < passLevel) return false;
    if (economy.claimedPassLevels.contains(passLevel)) return false;

    if (!_tryCredit(
      crystals: reward.crystals,
      shards: reward.shards,
      keys: reward.keys,
    )) {
      return false;
    }
    economy.claimedPassLevels.add(passLevel);
    saveVersion++;
    _banner(
      AppLocale.t('b_pass_claimed', {
        'lv': '$passLevel',
        'c': '${reward.crystals}',
        's': '${reward.shards}',
        'k': '${reward.keys}',
      }),
    );
    return true;
  }

  int equipBestGear() {
    var swapped = 0;
    for (final slot in EquipmentSlot.values) {
      final current = equipped[slot];
      final currentCp = current?.powerScore ?? -1;
      var bestIdx = -1;
      var bestCp = currentCp;
      for (var i = 0; i < inventory.length; i++) {
        final item = inventory[i];
        if (item.slot != slot) continue;
        if (item.powerScore > bestCp) {
          bestCp = item.powerScore;
          bestIdx = i;
        }
      }
      if (bestIdx != -1) {
        final next = inventory.removeAt(bestIdx);
        if (current != null) inventory.add(current);
        equipped[slot] = next;
        swapped++;
      }
    }
    if (swapped > 0) {
      _recomputeDerived();
      saveVersion++;
      _banner(AppLocale.t('b_auto_equipped', {'n': '$swapped'}));
    }
    return swapped;
  }

  void _claimAchievement(String achievementId) {
    if (claimedAchievementIds.contains(achievementId)) return;
    final available = achievements;
    final idx = available.indexWhere((a) => a.id == achievementId);
    if (idx == -1) return;
    final a = available[idx];
    if (achievementProgress(a) < a.target) return;
    if (claimedAchievementIds.length >= _maxSaveListItems) {
      _banner(AppLocale.t('reward_full'));
      return;
    }
    if (!_tryCredit(crystals: a.rewardCrystals, shards: a.rewardShards)) return;
    claimedAchievementIds.add(a.id);
    _banner(
      AppLocale.t('b_ach_claimed', {
        'c': '${a.rewardCrystals}',
        's': '${a.rewardShards}',
      }),
    );
  }

  void resetProgress() {
    level = 0;
    xp = 0;
    masteryRank = 0;
    masteryXp = 0;
    bestiaryKills.clear();
    statPoints = 5;
    skillPoints = 1;
    for (final n in SkillNode.values) {
      skillRanks[n] = 0;
    }
    hunterClass = HunterClass.novice;
    classDesignId = null;
    _explorationTime = 0;
    _campRespawns.clear();
    subEvolution = SubEvolution.none;
    baseStats = const HunterStats();
    equipped.clear();
    inventory.clear();
    shadows.clear();
    _seedStarterGear();
    economy.silver = 0;
    economy.gold = 180;
    economy.manaCrystals = 140;
    economy.gateKeys = 5;
    economy.shadowShards = 12;
    economy.hpPotions = 2;
    economy.mpPotions = 2;
    economy.pityCounter = 0;
    economy.dailyClaimed = false;
    economy.seasonXp = 0;
    economy.totalGatesCleared = 0;
    economy.redGatesCleared = 0;
    for (final r in GateRank.values) {
      economy.gateClears[r.name] = 0;
      economy.rankDropPity[r.name] = 0;
    }
    for (final s in EquipmentSlot.values) {
      economy.enhancePity[s.name] = 0;
    }
    economy.unlockedAuras
      ..clear()
      ..add(AuraSkin.none);
    economy.equippedAura = AuraSkin.none;
    economy.claimedPassLevels.clear();
    for (final k in ResourceKind.values) {
      economy.materials[k] = 0;
    }
    nodesGathered = 0;
    enemiesSlain = 0;
    statPointsSpent = 0;
    shadowsExtracted = 0;
    itemsCrafted = 0;
    dcGatesCleared = 0;
    claimedQuestIds.clear();
    claimedAchievementIds.clear();
    dailyKills = 0;
    dailyGathers = 0;
    dailyGates = 0;
    dailyTrialClaimed = false;
    dailyStreak = 0;
    currentTowerFloor = 1;
    bestTowerFloor = 0;
    seenStoryIds.clear();
    _placements.clear();
    _rideCount = 0;
    dismissStory();
    _discoveredLandmarks.clear();
    _moveToCitySpawn();
    returnToHub();
    _banner(AppLocale.t('setting_reset_done'));
    saveVersion++;
  }

  void _claimQuestReward(String questId) {
    if (claimedQuestIds.contains(questId)) return;
    final quests = availableQuests;
    final idx = quests.indexWhere((q) => q.id == questId);
    if (idx == -1) return;
    final q = quests[idx];
    if (questProgress(q) < q.target) return;
    final choice = q.choiceGroup;
    if (claimedQuestIds.length + (choice == null ? 1 : 2) > _maxSaveListItems) {
      _banner(AppLocale.t('reward_full'));
      return;
    }
    if (!_tryCredit(
      shards: q.rewardShards,
      silver: q.rewardSilver,
      gold: q.rewardGold,
      crystals: q.rewardCrystals,
      keys: q.rewardKeys,
    )) {
      return;
    }
    claimedQuestIds.add(q.id);
    if (q.metric == QuestMetric.reportDungeon) _settleTrials(EngineConfig.active);
    if (choice != null) claimedQuestIds.add('choice.$choice');
    if (q.rewardXp > 0) _grantXp(q.rewardXp);
    if (q.titleEn != null) {
      _banner('${questTitle(q)} ${questRewards(q)}');
      if (q.messageId != null) {
        final route = q.metric == QuestMetric.reportDungeon
            ? EngineConfig.active!.dungeons[q.gateRank] : null;
        final rescued = route != null && seenStoryIds.contains('rescue.${route.mapId}');
        final messageId = rescued ? route.rescueMessageId ?? q.messageId : q.messageId;
        final message = EngineConfig.active!.systemMessages.firstWhere((m) => m.id == messageId);
        _triggerStoryOnce('result.${q.id}',
            AppLocale.isAr ? message.titleAr : message.titleEn,
            AppLocale.isAr ? message.bodyAr : message.bodyEn);
      }
      return;
    }
    _banner(
      AppLocale.t('b_quest_claimed', {
        's': '${q.rewardSilver}',
        'c': '${q.rewardCrystals}',
      }),
    );
  }

  void _claimDailyTrial() {
    _ensureDailyReset();
    if (!dailyTrialReady) return;
    final grantsGear = (dailyStreak + 1) % 7 == 0;
    if (grantsGear && !_canAddGear()) return;
    if (!_tryCredit(keys: 2, crystals: 80, shards: 15, silver: 200)) return;
    dailyTrialClaimed = true;
    dailyStreak = min(_maxSaveStreak, dailyStreak + 1);
    economy.seasonXp = min(_maxSaveCounterLarge, economy.seasonXp + 40);
    if (grantsGear) {
      final bonus = GearItem.generate(
        rng: _rng,
        level: max(level, 6),
        rarity: ItemRarity.legendary,
        serial: _serial++,
      );
      inventory.insert(0, bonus);
    }
    _banner(AppLocale.t('b_daily_trial_ok', {'d': '$dailyStreak'}));
  }

  void _convertSilverToGold() {
    if (economy.silver < 100) {
      _banner(AppLocale.t('b_need_silver'));
      return;
    }
    if (!_tryCredit(gold: 25)) return;
    economy.silver -= 100;
    _banner(AppLocale.t('b_silver_exchanged'));
  }

  void _evolveShadow(String shadowId) {
    final idx = shadows.indexWhere((s) => s.id == shadowId);
    if (idx == -1) return;
    final s = shadows[idx];
    final next = s.tier.next;
    if (next == null) return;
    final hearts = economy.materials[ResourceKind.abyssHeart] ?? 0;
    if (economy.shadowShards < next.shardCost || hearts < next.abyssHeartCost) {
      _banner(
        AppLocale.t('b_need_evolve', {
          's': '${next.shardCost}',
          'h': '${next.abyssHeartCost}',
        }),
      );
      return;
    }
    economy.shadowShards -= next.shardCost;
    if (next.abyssHeartCost > 0) {
      economy.materials[ResourceKind.abyssHeart] = hearts - next.abyssHeartCost;
    }
    s.tier = next;
    s.hp = s.maxHp;
    _burstParticles(s.x, s.y, next.auraColorHex, 18);
    _banner(
      AppLocale.t('b_evolved', {
        'n': s.name,
        't': AppLocale.t('tier_${next.name}'),
      }),
    );
  }

  void _craftPotion(bool isHp) {
    final herbs = economy.materials[ResourceKind.manaHerb] ?? 0;
    if (herbs < 1 || economy.silver < 30) {
      _banner(AppLocale.t('b_need_brew'));
      return;
    }
    if ((isHp ? economy.hpPotions : economy.mpPotions) >= _maxSaveCurrency) {
      _banner(AppLocale.t('reward_full'));
      return;
    }
    economy.materials[ResourceKind.manaHerb] = herbs - 1;
    economy.silver -= 30;
    if (isHp) {
      economy.hpPotions++;
    } else {
      economy.mpPotions++;
    }
    _banner(
      AppLocale.t('b_brewed', {
        'p': AppLocale.t(isHp ? 'hp_potion' : 'mp_potion'),
      }),
    );
  }

  void _usePotion(bool isHp) {
    if (!canUseCombatActions) return;
    if (isHp) {
      if (economy.hpPotions <= 0) {
        _banner(AppLocale.t('b_no_potion', {'p': AppLocale.t('hp_potion')}));
        return;
      }
      economy.hpPotions--;
      playerHp = min(derived.maxHp, playerHp + derived.maxHp * 0.45);
      _burstParticles(playerX, playerY, 0xFF22C55E, 14);
      _banner(AppLocale.t('b_used_hp'));
    } else {
      if (economy.mpPotions <= 0) {
        _banner(AppLocale.t('b_no_potion', {'p': AppLocale.t('mp_potion')}));
        return;
      }
      economy.mpPotions--;
      playerMp = min(derived.maxMp, playerMp + derived.maxMp * 0.6);
      _burstParticles(playerX, playerY, 0xFF38BDF8, 14);
      _banner(AppLocale.t('b_used_mp'));
    }
  }

  void _spawnResourceNodes(GateRank rank) {
    final kind = switch (rank) {
      GateRank.e => ResourceKind.scrapIron,
      GateRank.d => ResourceKind.venomGland,
      GateRank.c => ResourceKind.manaHerb,
      GateRank.b => ResourceKind.frostCrystal,
      GateRank.a => ResourceKind.demonEmber,
      GateRank.s || GateRank.red => ResourceKind.abyssHeart,
    };
    const count = 4;
    for (var i = 0; i < count; i++) {
      final a = (i / count) * pi * 2 + 0.4;
      final dist = 3.2 + _rng.nextDouble() * 3.0;
      final x = playerX + cos(a) * dist, y = playerY + sin(a) * dist;
      if (!_safeTowerPoint(x, y)) continue;
      resourceNodes.add(
        ResourceNode(
          id: 'res_${_serial++}',
          kind: i == 0 && rank != GateRank.e ? ResourceKind.manaHerb : kind,
          x: x,
          y: y,
          amount: 1 + (rank.index ~/ 2),
          silverBonus: 20 + rank.index * 15,
        ),
      );
    }
  }

  void _updateResourceNodes() {
    for (final n in resourceNodes) {
      if (n.collected) continue;
      if (_dist(playerX, playerY, n.x, n.y) <= 1.15) {
        final materials = (economy.materials[n.kind] ?? 0) + n.amount;
        if (materials > _maxSaveCurrency ||
            economy.silver + n.silverBonus > _maxSaveCurrency) {
          if (statusBannerTimer <= 0) _banner(AppLocale.t('reward_full'));
          continue;
        }
        _ensureDailyReset();
        n.collected = true;
        nodesGathered++;
        dailyGathers++;
        economy.materials[n.kind] = materials;
        economy.silver += n.silverBonus;
        _burstParticles(n.x, n.y, 0xFF38BDF8, 10);
        floatingTexts.add(
          FloatingText(
            x: n.x,
            y: n.y,
            z: 1.4,
            text: '+${n.amount} ${AppLocale.t('res_${n.kind.name}')}',
            colorHex: 0xFF7DD3FC,
          ),
        );
        _banner(
          AppLocale.t('b_gathered', {
            'a': '${n.amount}',
            'r': AppLocale.t('res_${n.kind.name}'),
            's': '${n.silverBonus}',
          }),
        );
        saveVersion++;
      }
    }
  }

  bool _safeTowerPoint(double x, double y) {
    final map = _towerMap;
    return map == null || (map.canPlaceEntrance(WorldPosition(x, y)) &&
        map.clearCombatPath(playerX, playerY, x, y));
  }

  void _spawnBiomeHazards(GateRank rank) {
    final HazardKind? kind = switch (rank) {
      GateRank.d => HazardKind.web,
      GateRank.b => HazardKind.frost,
      GateRank.a || GateRank.s || GateRank.red => HazardKind.abyssFire,
      _ => null,
    };
    if (kind == null) return;
    final count = rank.isSpecial ? 4 : 3;
    for (var i = 0; i < count; i++) {
      final a = (i / count) * pi * 2 + _rng.nextDouble() * 0.5;
      final dist = 3.8 + _rng.nextDouble() * 2.6;
      final x = playerX + cos(a) * dist, y = playerY + sin(a) * dist;
      if (!_safeTowerPoint(x, y)) continue;
      hazards.add(
        HazardZone(
          kind: kind,
          x: x,
          y: y,
          radius: kind == HazardKind.web ? 1.65 : 1.45,
          phaseOffset: i * 1.4,
        ),
      );
    }
  }

  void _updateHazards(double dt) {
    for (final h in hazards) {
      if (h.kind == HazardKind.web) continue;
      h.tickTimer -= dt;
      if (h.tickTimer <= 0) {
        h.tickTimer = h.kind == HazardKind.frost ? 1.35 : 0.95;
        if (_dist(playerX, playerY, h.x, h.y) <= h.radius) {
          _damagePlayer(
            h.kind == HazardKind.frost
                ? 8 + currentRank.index * 3.0
                : 11 + currentRank.index * 3.5,
          );
        }
      }
    }
  }

  void _burstParticles(double x, double y, int colorHex, int count) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * pi * 2;
      final sp = 1.2 + _rng.nextDouble() * 3.8;
      particles.add(
        Particle(
          x: x,
          y: y,
          z: 0.4 + _rng.nextDouble() * 0.6,
          vx: cos(a) * sp,
          vy: sin(a) * sp,
          vz: 2.2 + _rng.nextDouble() * 3.2,
          colorHex: colorHex,
          size: 2.5 + _rng.nextDouble() * 3.2,
          ttl: 0.32 + _rng.nextDouble() * 0.35,
        ),
      );
    }
  }

  Vec2 _resolveBoundsAndPillars(double x, double y, double radius) {
    var rx = x.clamp(
      -layout.halfWidth + radius + 0.2,
      layout.halfWidth - radius - 0.2,
    );
    var ry = y.clamp(
      -layout.halfHeight + radius + 0.2,
      layout.halfHeight - radius - 0.2,
    );
    for (final p in layout.pillars) {
      final dx = rx - p.x;
      final dy = ry - p.y;
      final d = sqrt(dx * dx + dy * dy);
      final minD = radius + p.radius;
      if (d < minD && d > 0.0001) {
        rx = p.x + (dx / d) * minD;
        ry = p.y + (dy / d) * minD;
      }
    }
    return Vec2(rx, ry);
  }

  double _dist(double x1, double y1, double x2, double y2) =>
      sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));

  double _angleDiff(double a, double b) {
    var d = a - b;
    while (d > pi) {
      d -= pi * 2;
    }
    while (d < -pi) {
      d += pi * 2;
    }
    return d;
  }
}

class LocalLoopbackTransport implements GameTransport {
  LocalLoopbackTransport(this.simulation);
  final GameSimulation simulation;

  @override
  void send(GameCommand command) {
    simulation.applyCommand(command);
  }
}

// ---------------------------------------------------------------------------
// Save validation/parsing (version 1). Parsing is pure; GameSimulation only
// applies a fully validated snapshot in one step.
// ---------------------------------------------------------------------------

const int _maxSaveCurrency = 1000000000;
const int _maxSaveCounter = 1000000000;
const int _maxSaveCounterLarge = 1000000000000;
const int _maxSaveLevel = 10000;
const int _maxSaveItemLevel = 1000000;
const int _maxSaveSerial = 1000000000000;
const int _maxSaveStat = 1000000;
const int _maxSaveEnhance = 10000;
const int _maxSaveStreak = 100000;
const int _maxSaveFloor = TowerBand.maxFloor;
const int _maxSaveListItems = 100000;

class _ParsedEconomy {
  int silver = 0;
  int gold = 180;
  int manaCrystals = 140;
  int gateKeys = 5;
  int shadowShards = 12;
  int hpPotions = 2;
  int mpPotions = 2;
  Map<ResourceKind, int> materials = {
    for (final kind in ResourceKind.values) kind: 0,
  };
  int pityCounter = 0;
  bool dailyClaimed = false;
  int seasonXp = 0;
  int totalGatesCleared = 0;
  int redGatesCleared = 0;
  Map<String, int> gateClears = {
    for (final r in GateRank.values) r.name: 0,
  };
  Map<String, int> rankDropPity = {
    for (final r in GateRank.values) r.name: 0,
  };
  Map<String, int> enhancePity = {
    for (final s in EquipmentSlot.values) s.name: 0,
  };
  Set<AuraSkin> unlockedAuras = {AuraSkin.none};
  AuraSkin equippedAura = AuraSkin.none;
  Set<int> claimedPassLevels = {};
}

class _ParsedQuests {
  int nodesGathered = 0;
  int enemiesSlain = 0;
  int statPointsSpent = 0;
  int shadowsExtracted = 0;
  int itemsCrafted = 0;
  int dcGatesCleared = 0;
  Set<String> claimedQuestIds = {};
  String dailyDateKey = '';
  int dailyKills = 0;
  int dailyGathers = 0;
  int dailyGates = 0;
  bool dailyTrialClaimed = false;
  int dailyStreak = 0;
}

class _ParsedSettings {
  bool autoAimEnabled = true;
  bool hapticsEnabled = true;
  bool sfxEnabled = true;
  bool autoBattleEnabled = false;
}

class _ParsedTower {
  int currentFloor = 1;
  int bestFloor = 0;
}

class _ParsedSave {
  int level = 1;
  int xp = 0;
  int masteryRank = 0;
  int masteryXp = 0;
  Map<String, int> bestiaryKills = {};
  int statPoints = 5;
  int skillPoints = 1;
  Map<SkillNode, int>? skillRanks;
  HunterClass? hunterClass;
  String? classDesignId;
  SubEvolution? subEvolution;
  HunterStats? baseStats;
  _ParsedEconomy? economy;
  _ParsedQuests? quests;
  Map<EquipmentSlot, GearItem>? equipped;
  List<GearItem>? inventory;
  List<ShadowUnit>? shadows;
  Set<String>? seenStoryIds;
  final campRespawns = <String, int>{};
  _DungeonSave? dungeonRun;
  final placements = <GateRank, _GatePlacement>{};
  GateRank? guideArrival;
  int rideCount = 0;
  Set<String>? claimedAchievementIds;
  _ParsedSettings? settings;
  _ParsedTower? tower;
  int serialFloor = 1;

  static _ParsedSave parse(String raw) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (e) {
      throw FormatException('Invalid JSON: $e');
    }
    final data = _asMap(decoded, 'save');
    final version = data['version'];
    if (version is! int || version != 1) {
      throw FormatException('Unsupported or missing save version: $version');
    }

    final parsed = _ParsedSave();
    parsed.level = _reqInt(data, 'level', 'level', 0, _maxSaveLevel);
    parsed.xp = _optInt(data, 'xp', 'xp', 0, 0, _maxSaveCounterLarge);
    parsed.masteryRank = _optInt(
      data,
      'masteryRank',
      'masteryRank',
      0,
      0,
      _maxSaveCounter,
    );
    parsed.masteryXp = _optInt(
      data,
      'masteryXp',
      'masteryXp',
      0,
      0,
      _maxSaveCounterLarge,
    );
    final bkMap = _optMap(data, 'bestiaryKills');
    if (bkMap != null) {
      for (final entry in bkMap.entries) {
        parsed.bestiaryKills[entry.key] = _optionalIntValue(
          entry.value,
          'bestiaryKills.${entry.key}',
          0,
          0,
          _maxSaveCounterLarge,
        );
      }
    }
    parsed.statPoints = _optInt(
      data,
      'statPoints',
      'statPoints',
      5,
      0,
      _maxSaveStat,
    );
    parsed.skillPoints = _optInt(
      data,
      'skillPoints',
      'skillPoints',
      1,
      0,
      _maxSaveStat,
    );

    final skillRanksRaw = _optMap(data, 'skillRanks');
    if (skillRanksRaw != null) {
      final ranks = <SkillNode, int>{
        for (final node in SkillNode.values) node: 0,
      };
      for (final entry in skillRanksRaw.entries) {
        final node = _parseEnum(SkillNode.values, entry.key, 'skillRanks');
        ranks[node] = _optionalIntValue(
          entry.value,
          'skillRanks.${entry.key}',
          0,
          0,
          SkillCatalogOverride.maxSupportedRank,
        );
      }
      parsed.skillRanks = ranks;
    }

    if (_hasValue(data, 'classDesignId')) {
      parsed.classDesignId = _reqString(data, 'classDesignId', 'classDesignId', maxLength: 40);
    }
    if (_hasValue(data, 'hunterClass')) {
      parsed.hunterClass = _parseEnum(
        HunterClass.values,
        _reqString(data, 'hunterClass', 'hunterClass', maxLength: 64),
        'hunterClass',
      );
    }
    if (_hasValue(data, 'subEvolution')) {
      parsed.subEvolution = _parseEnum(
        SubEvolution.values,
        _reqString(data, 'subEvolution', 'subEvolution', maxLength: 64),
        'subEvolution',
      );
    }

    final bs = _optMap(data, 'baseStats');
    if (bs != null) {
      parsed.baseStats = HunterStats(
        str: _optInt(bs, 'str', 'baseStats.str', 10, 0, _maxSaveStat),
        agi: _optInt(bs, 'agi', 'baseStats.agi', 10, 0, _maxSaveStat),
        vit: _optInt(bs, 'vit', 'baseStats.vit', 10, 0, _maxSaveStat),
        intl: _optInt(bs, 'intl', 'baseStats.intl', 10, 0, _maxSaveStat),
        per: _optInt(bs, 'per', 'baseStats.per', 10, 0, _maxSaveStat),
      );
    }

    final eco = _optMap(data, 'economy');
    if (eco != null) {
      parsed.economy = _parseEconomy(eco);
    }

    final qData = _optMap(data, 'quests');
    if (qData != null) {
      parsed.quests = _parseQuests(qData);
    }

    final eq = _optMap(data, 'equipped');
    if (eq != null) {
      final entries = <EquipmentSlot, GearItem>{};
      for (final entry in eq.entries) {
        final slot = _parseEnum(EquipmentSlot.values, entry.key, 'equipped');
        final item = _parseGearItem(entry.value, 'equipped.${entry.key}');
        if (item.slot != slot) {
          throw FormatException(
            'equipped.${entry.key} item slot "item.${item.slot.name}" does not match map key',
          );
        }
        entries[slot] = item;
      }
      parsed.equipped = entries;
    }

    if (_hasValue(data, 'inventory')) {
      parsed.inventory = _parseGearList(
        _reqListValue(data['inventory'], 'inventory'),
        'inventory',
      );
    }

    if (_hasValue(data, 'shadows')) {
      final list = _reqListValue(data['shadows'], 'shadows');
      if (list.length > _maxSaveListItems) {
        throw FormatException('shadows has too many entries');
      }
      final shadows = <ShadowUnit>[];
      for (var i = 0; i < list.length; i++) {
        shadows.add(_parseShadow(list[i], 'shadows[$i]'));
      }
      parsed.shadows = shadows;
    }

    final run = _optMap(data, 'dungeonRun');
    if (run != null) parsed.dungeonRun = _DungeonSave.parse(run);
    final placements = _optMap(data, 'gatePlacements');
    if (placements != null) {
      for (final entry in placements.entries) {
        final rank = _parseEnum(GateRank.values, entry.key, 'gatePlacements');
        parsed.placements[rank] = _GatePlacement.parse(_asMap(entry.value, 'gatePlacements.${entry.key}'));
      }
    }
    if (data['guideRides'] != null) {
      parsed.rideCount = _reqInt(data, 'guideRides', 'guideRides', 0, 2147483647);
    }
    if (data['guideArrival'] != null) {
      final rank = _parseEnum(GateRank.values,
          _reqString(data, 'guideArrival', 'guideArrival', maxLength: 3), 'guideArrival');
      if (run != null || !parsed.placements.containsKey(rank) || parsed.rideCount == 0) {
        throw const FormatException('Invalid guide arrival');
      }
      parsed.guideArrival = rank;
    }
    final respawns = _optMap(data, 'campRespawns');
    if (respawns != null) {
      if (respawns.length > _maxSaveListItems) throw const FormatException('Too many camps');
      for (final id in respawns.keys) {
        if (!RegExp(r'^[a-z][a-z0-9_]{0,47}$').hasMatch(id)) {
          throw const FormatException('Invalid camp ID');
        }
        parsed.campRespawns[id] = _reqInt(respawns, id, 'campRespawns.$id', 0, 253402300799);
      }
    }
    if (_hasValue(data, 'seenStoryIds')) {
      parsed.seenStoryIds = _parseStringSet(
        _reqListValue(data['seenStoryIds'], 'seenStoryIds'),
        'seenStoryIds',
      );
    }
    if (_hasValue(data, 'claimedAchievementIds')) {
      parsed.claimedAchievementIds = _parseStringSet(
        _reqListValue(data['claimedAchievementIds'], 'claimedAchievementIds'),
        'claimedAchievementIds',
      );
    }

    final st = _optMap(data, 'settings');
    if (st != null) {
      parsed.settings = _ParsedSettings()
        ..autoAimEnabled = _optBool(
          st,
          'autoAimEnabled',
          'settings.autoAimEnabled',
          true,
        )
        ..hapticsEnabled = _optBool(
          st,
          'hapticsEnabled',
          'settings.hapticsEnabled',
          true,
        )
        ..sfxEnabled = _optBool(st, 'sfxEnabled', 'settings.sfxEnabled', true)
        ..autoBattleEnabled = _optBool(
          st,
          'autoBattleEnabled',
          'settings.autoBattleEnabled',
          false,
        );
    }

    final tData = _optMap(data, 'tower');
    if (tData != null) {
      parsed.tower = _ParsedTower()
        ..currentFloor = _optInt(
          tData,
          'currentFloor',
          'tower.currentFloor',
          1,
          1,
          _maxSaveFloor,
        )
        ..bestFloor = _optInt(
          tData,
          'bestFloor',
          'tower.bestFloor',
          0,
          0,
          _maxSaveFloor,
        );
    }

    // Derive the next serial from the explicit field and all persisted IDs.
    final serial = _optInt(data, 'serial', 'serial', 1, 1, _maxSaveSerial);
    var maxSeenSerial = serial - 1;
    void scanId(String id) {
      final match = RegExp(r'_(\d+)').firstMatch(id);
      if (match != null) {
        final parsedId = int.tryParse(match.group(1)!);
        if (parsedId != null && parsedId > maxSeenSerial) {
          maxSeenSerial = parsedId;
        }
      }
    }

    for (final item in parsed.equipped?.values ?? const <GearItem>[]) {
      scanId(item.id);
    }
    for (final item in parsed.inventory ?? const <GearItem>[]) {
      scanId(item.id);
    }
    for (final shadow in parsed.shadows ?? const <ShadowUnit>[]) {
      scanId(shadow.id);
    }
    parsed.serialFloor = maxSeenSerial + 1;
    return parsed;
  }

  static _ParsedEconomy _parseEconomy(Map<String, dynamic> eco) {
    final result = _ParsedEconomy();
    result.silver = _optInt(
      eco,
      'silver',
      'economy.silver',
      0,
      0,
      _maxSaveCurrency,
    );
    result.gold = _optInt(
      eco,
      'gold',
      'economy.gold',
      180,
      0,
      _maxSaveCurrency,
    );
    result.manaCrystals = _optInt(
      eco,
      'manaCrystals',
      'economy.manaCrystals',
      140,
      0,
      _maxSaveCurrency,
    );
    result.gateKeys = _optInt(
      eco,
      'gateKeys',
      'economy.gateKeys',
      5,
      0,
      _maxSaveCurrency,
    );
    result.shadowShards = _optInt(
      eco,
      'shadowShards',
      'economy.shadowShards',
      12,
      0,
      _maxSaveCurrency,
    );
    result.hpPotions = _optInt(
      eco,
      'hpPotions',
      'economy.hpPotions',
      2,
      0,
      _maxSaveCurrency,
    );
    result.mpPotions = _optInt(
      eco,
      'mpPotions',
      'economy.mpPotions',
      2,
      0,
      _maxSaveCurrency,
    );

    final mats = _optMap(eco, 'materials');
    if (mats != null) {
      final parsedMats = <ResourceKind, int>{
        for (final kind in ResourceKind.values) kind: 0,
      };
      for (final entry in mats.entries) {
        final kind = _parseEnum(
          ResourceKind.values,
          entry.key,
          'economy.materials',
        );
        parsedMats[kind] = _optionalIntValue(
          entry.value,
          'economy.materials.${entry.key}',
          0,
          0,
          _maxSaveCurrency,
        );
      }
      result.materials = parsedMats;
    }

    result.pityCounter = _optInt(
      eco,
      'pityCounter',
      'economy.pityCounter',
      0,
      0,
      _maxSaveListItems,
    );
    result.dailyClaimed = _optBool(
      eco,
      'dailyClaimed',
      'economy.dailyClaimed',
      false,
    );
    result.seasonXp = _optInt(
      eco,
      'seasonXp',
      'economy.seasonXp',
      0,
      0,
      _maxSaveCounterLarge,
    );
    result.totalGatesCleared = _optInt(
      eco,
      'totalGatesCleared',
      'economy.totalGatesCleared',
      0,
      0,
      _maxSaveCounter,
    );
    result.redGatesCleared = _optInt(
      eco,
      'redGatesCleared',
      'economy.redGatesCleared',
      0,
      0,
      _maxSaveCounter,
    );

    final gcMap = _optMap(eco, 'gateClears');
    if (gcMap != null) {
      for (final r in GateRank.values) {
        result.gateClears[r.name] = _optInt(
          gcMap,
          r.name,
          'economy.gateClears.${r.name}',
          0,
          0,
          _maxSaveCounter,
        );
      }
    } else if (result.totalGatesCleared > 0) {
      // Legacy v1 save compatibility: credit prior clears to E-Rank.
      result.gateClears[GateRank.e.name] = result.totalGatesCleared;
    }

    final rpMap = _optMap(eco, 'rankDropPity');
    if (rpMap != null) {
      for (final r in GateRank.values) {
        result.rankDropPity[r.name] = _optInt(
          rpMap,
          r.name,
          'economy.rankDropPity.${r.name}',
          0,
          0,
          _maxSaveCounter,
        );
      }
    }

    final epMap = _optMap(eco, 'enhancePity');
    if (epMap != null) {
      for (final s in EquipmentSlot.values) {
        result.enhancePity[s.name] = _optInt(
          epMap,
          s.name,
          'economy.enhancePity.${s.name}',
          0,
          0,
          _maxSaveCounter,
        );
      }
    }

    final auras = <AuraSkin>{AuraSkin.none};
    if (_hasValue(eco, 'unlockedAuras')) {
      final list = _reqListValue(eco['unlockedAuras'], 'economy.unlockedAuras');
      if (list.length > _maxSaveListItems) {
        throw FormatException('economy.unlockedAuras has too many entries');
      }
      for (final rawAura in list) {
        if (rawAura is! String) {
          throw FormatException(
            'economy.unlockedAuras entries must be strings',
          );
        }
        auras.add(
          _parseEnum(AuraSkin.values, rawAura, 'economy.unlockedAuras'),
        );
      }
    }
    result.unlockedAuras = auras;

    if (_hasValue(eco, 'equippedAura')) {
      result.equippedAura = _parseEnum(
        AuraSkin.values,
        _reqString(eco, 'equippedAura', 'economy.equippedAura', maxLength: 64),
        'economy.equippedAura',
      );
    }

    if (_hasValue(eco, 'claimedPassLevels')) {
      final list = _reqListValue(
        eco['claimedPassLevels'],
        'economy.claimedPassLevels',
      );
      if (list.length > _maxSaveListItems) {
        throw FormatException('economy.claimedPassLevels has too many entries');
      }
      final levels = <int>{};
      for (final rawLevel in list) {
        if (rawLevel is! int || rawLevel < 1 || rawLevel > 1000) {
          throw FormatException(
            'economy.claimedPassLevels entries must be integers in 1..1000',
          );
        }
        levels.add(rawLevel);
      }
      result.claimedPassLevels = levels;
    }
    return result;
  }

  static _ParsedQuests _parseQuests(Map<String, dynamic> qData) {
    final result = _ParsedQuests();
    result.nodesGathered = _optInt(
      qData,
      'nodesGathered',
      'quests.nodesGathered',
      0,
      0,
      _maxSaveCounter,
    );
    result.enemiesSlain = _optInt(
      qData,
      'enemiesSlain',
      'quests.enemiesSlain',
      0,
      0,
      _maxSaveCounter,
    );
    result.statPointsSpent = _optInt(
      qData,
      'statPointsSpent',
      'quests.statPointsSpent',
      0,
      0,
      _maxSaveCounter,
    );
    result.shadowsExtracted = _optInt(
      qData,
      'shadowsExtracted',
      'quests.shadowsExtracted',
      0,
      0,
      _maxSaveCounter,
    );
    result.itemsCrafted = _optInt(
      qData,
      'itemsCrafted',
      'quests.itemsCrafted',
      0,
      0,
      _maxSaveCounter,
    );
    result.dcGatesCleared = _optInt(
      qData,
      'dcGatesCleared',
      'quests.dcGatesCleared',
      0,
      0,
      _maxSaveCounter,
    );
    if (_hasValue(qData, 'claimedQuestIds')) {
      result.claimedQuestIds = _parseStringSet(
        _reqListValue(qData['claimedQuestIds'], 'quests.claimedQuestIds'),
        'quests.claimedQuestIds',
      );
    }
    result.dailyDateKey = _optString(
      qData,
      'dailyDateKey',
      'quests.dailyDateKey',
      '',
      maxLength: 20,
    );
    _validateDailyDateKey(result.dailyDateKey);
    result.dailyKills = _optInt(
      qData,
      'dailyKills',
      'quests.dailyKills',
      0,
      0,
      _maxSaveCounter,
    );
    result.dailyGathers = _optInt(
      qData,
      'dailyGathers',
      'quests.dailyGathers',
      0,
      0,
      _maxSaveCounter,
    );
    result.dailyGates = _optInt(
      qData,
      'dailyGates',
      'quests.dailyGates',
      0,
      0,
      _maxSaveCounter,
    );
    result.dailyTrialClaimed = _optBool(
      qData,
      'dailyTrialClaimed',
      'quests.dailyTrialClaimed',
      false,
    );
    result.dailyStreak = _optInt(
      qData,
      'dailyStreak',
      'quests.dailyStreak',
      0,
      0,
      _maxSaveStreak,
    );
    return result;
  }
}

Map<String, dynamic> _asMap(dynamic value, String path) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw FormatException('$path must be a JSON object');
}

Map<String, dynamic>? _optMap(Map<String, dynamic> map, String key) {
  if (!_hasValue(map, key)) return null;
  return _asMap(map[key], key);
}

List<dynamic> _reqListValue(dynamic value, String path) {
  if (value is List) return value;
  throw FormatException('$path must be a list');
}

bool _hasValue(Map<String, dynamic> map, String key) =>
    map.containsKey(key) && map[key] != null;

int _optionalIntValue(
  dynamic value,
  String path,
  int defaultValue,
  int min,
  int max,
) {
  if (value == null) return defaultValue;
  if (value is! int) throw FormatException('$path must be an integer');
  if (value < min || value > max) {
    throw FormatException('$path must be between $min and $max');
  }
  return value;
}

int _optInt(
  Map<String, dynamic> map,
  String key,
  String path,
  int defaultValue,
  int min,
  int max,
) {
  if (!_hasValue(map, key)) return defaultValue;
  return _optionalIntValue(map[key], path, defaultValue, min, max);
}

int _reqInt(
  Map<String, dynamic> map,
  String key,
  String path,
  int min,
  int max,
) {
  if (!_hasValue(map, key)) {
    throw FormatException('$path is required');
  }
  final value = map[key];
  if (value is! int) throw FormatException('$path must be an integer');
  if (value < min || value > max) {
    throw FormatException('$path must be between $min and $max');
  }
  return value;
}

String _optString(
  Map<String, dynamic> map,
  String key,
  String path,
  String defaultValue, {
  required int maxLength,
  bool allowEmpty = true,
}) {
  if (!_hasValue(map, key)) return defaultValue;
  final value = map[key];
  if (value is! String) throw FormatException('$path must be a string');
  if (!allowEmpty && value.isEmpty) {
    throw FormatException('$path must not be empty');
  }
  if (value.length > maxLength) {
    throw FormatException('$path exceeds maximum length $maxLength');
  }
  return value;
}

String _reqString(
  Map<String, dynamic> map,
  String key,
  String path, {
  required int maxLength,
}) {
  if (!_hasValue(map, key)) {
    throw FormatException('$path is required');
  }
  final value = map[key];
  if (value is! String) throw FormatException('$path must be a string');
  if (value.isEmpty) throw FormatException('$path must not be empty');
  if (value.length > maxLength) {
    throw FormatException('$path exceeds maximum length $maxLength');
  }
  return value;
}

bool _optBool(
  Map<String, dynamic> map,
  String key,
  String path,
  bool defaultValue,
) {
  if (!_hasValue(map, key)) return defaultValue;
  final value = map[key];
  if (value is! bool) throw FormatException('$path must be a boolean');
  return value;
}

double _optDouble(
  Map<String, dynamic> map,
  String key,
  String path,
  double defaultValue,
  double min,
  double max,
) {
  if (!_hasValue(map, key)) return defaultValue;
  final value = map[key];
  if (value is! num) throw FormatException('$path must be a number');
  final result = value.toDouble();
  if (!result.isFinite || result < min || result > max) {
    throw FormatException(
      '$path must be a finite number between $min and $max',
    );
  }
  return result;
}

double _reqDouble(
  Map<String, dynamic> map,
  String key,
  String path,
  double min,
  double max,
) {
  if (!_hasValue(map, key)) {
    throw FormatException('$path is required');
  }
  final value = map[key];
  if (value is! num) throw FormatException('$path must be a number');
  final result = value.toDouble();
  if (!result.isFinite || result < min || result > max) {
    throw FormatException(
      '$path must be a finite number between $min and $max',
    );
  }
  return result;
}

T _parseEnum<T extends Enum>(List<T> values, String raw, String path) {
  for (final value in values) {
    if (value.name == raw) return value;
  }
  throw FormatException('$path has unknown value "$raw"');
}

Set<String> _parseStringSet(List<dynamic> list, String path) {
  if (list.length > _maxSaveListItems) {
    throw FormatException('$path has too many entries');
  }
  final result = <String>{};
  for (final raw in list) {
    if (raw is! String) {
      throw FormatException('$path entries must be strings');
    }
    if (raw.isEmpty || raw.length > 128) {
      throw FormatException('$path contains an invalid identifier');
    }
    result.add(raw);
  }
  return result;
}

void _validateDailyDateKey(String key) {
  if (key.isEmpty) return;
  final match = RegExp(r'^(\d{4,})-(\d{1,2})-(\d{1,2})$').firstMatch(key);
  if (match == null) {
    throw FormatException('quests.dailyDateKey has invalid format');
  }
  final y = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  final d = int.parse(match.group(3)!);
  if (y < 1 || y > 9999) {
    throw FormatException('quests.dailyDateKey year is out of range');
  }
  final candidate = DateTime.utc(y, m, d);
  if (candidate.year != y || candidate.month != m || candidate.day != d) {
    throw FormatException('quests.dailyDateKey is not a valid date');
  }
}

List<GearItem> _parseGearList(List<dynamic> list, String path) {
  if (list.length > _maxSaveListItems) {
    throw FormatException('$path has too many entries');
  }
  final result = <GearItem>[];
  for (var i = 0; i < list.length; i++) {
    result.add(_parseGearItem(list[i], '$path[$i]'));
  }
  return result;
}

GearItem _parseGearItem(dynamic raw, String path) {
  final json = _asMap(raw, path);
  final id = _reqString(json, 'id', '$path.id', maxLength: 128);
  final name = _reqString(json, 'name', '$path.name', maxLength: 200);
  final slot = _parseEnum(
    EquipmentSlot.values,
    _reqString(json, 'slot', '$path.slot', maxLength: 64),
    '$path.slot',
  );
  final rarity = _parseEnum(
    ItemRarity.values,
    _reqString(json, 'rarity', '$path.rarity', maxLength: 64),
    '$path.rarity',
  );
  final level = _reqInt(json, 'level', '$path.level', 0, _maxSaveItemLevel);
  final bonusStats = HunterStats(
    str: _optInt(json, 'str', '$path.str', 0, 0, _maxSaveStat),
    agi: _optInt(json, 'agi', '$path.agi', 0, 0, _maxSaveStat),
    vit: _optInt(json, 'vit', '$path.vit', 0, 0, _maxSaveStat),
    intl: _optInt(json, 'intl', '$path.intl', 0, 0, _maxSaveStat),
    per: _optInt(json, 'per', '$path.per', 0, 0, _maxSaveStat),
  );
  final weaponDamage = _optDouble(
    json,
    'weaponDamage',
    '$path.weaponDamage',
    0,
    0.0,
    _maxSaveCurrency.toDouble(),
  );
  final armorDefense = _optDouble(
    json,
    'armorDefense',
    '$path.armorDefense',
    0,
    0.0,
    _maxSaveCurrency.toDouble(),
  );
  final enhanceLevel = _optInt(
    json,
    'enhanceLevel',
    '$path.enhanceLevel',
    0,
    0,
    _maxSaveEnhance,
  );
  final qualityPct = _optInt(
    json,
    'qualityPct',
    '$path.qualityPct',
    100,
    80,
    120,
  );
  final isCosmeticSpecial = _optBool(
    json,
    'isCosmeticSpecial',
    '$path.isCosmeticSpecial',
    false,
  );
  return GearItem(
    id: id,
    designId: _hasValue(json, 'designId')
        ? _reqString(json, 'designId', '$path.designId', maxLength: 40) : null,
    forgeCost: GearItem.readForgeCost(json['forgeCost']),
    name: name,
    slot: slot,
    rarity: rarity,
    level: level,
    bonusStats: bonusStats,
    weaponDamage: weaponDamage,
    armorDefense: armorDefense,
    enhanceLevel: enhanceLevel,
    qualityPct: qualityPct,
    isCosmeticSpecial: isCosmeticSpecial,
  );
}

ShadowUnit _parseShadow(dynamic raw, String path) {
  final json = _asMap(raw, path);
  final id = _reqString(json, 'id', '$path.id', maxLength: 128);
  final name = _reqString(json, 'name', '$path.name', maxLength: 200);
  final sourceKind = _parseEnum(
    EnemyKind.values,
    _reqString(json, 'sourceKind', '$path.sourceKind', maxLength: 64),
    '$path.sourceKind',
  );
  final rank = _parseEnum(
    GateRank.values,
    _reqString(json, 'rank', '$path.rank', maxLength: 64),
    '$path.rank',
  );
  final damage = _reqDouble(
    json,
    'damage',
    '$path.damage',
    0.0,
    _maxSaveCurrency.toDouble(),
  );
  final maxHp = _reqDouble(
    json,
    'maxHp',
    '$path.maxHp',
    0.0,
    _maxSaveCurrency.toDouble(),
  );
  final tier = _hasValue(json, 'tier')
      ? _parseEnum(
          ShadowTier.values,
          _reqString(json, 'tier', '$path.tier', maxLength: 64),
          '$path.tier',
        )
      : ShadowTier.soldier;
  final shadowLevel = _optInt(
    json,
    'level',
    '$path.level',
    1,
    1,
    ShadowUnit.maxShadowLevel,
  );
  final shadowXp = _optInt(
    json,
    'xp',
    '$path.xp',
    0,
    0,
    _maxSaveCounterLarge,
  );
  return ShadowUnit(
    id: id,
    name: name,
    sourceKind: sourceKind,
    rank: rank,
    damage: damage,
    maxHp: maxHp,
    x: 0,
    y: 0,
    tier: tier,
    shadowLevel: shadowLevel,
    shadowXp: shadowXp,
  );
}
