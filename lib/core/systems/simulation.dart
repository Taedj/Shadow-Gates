import 'dart:convert';
import 'dart:math';

import '../i18n/app_locale.dart';
import '../models/achievement.dart';
import '../models/commands.dart';
import '../models/economy.dart';
import '../models/entity.dart';
import '../models/enums.dart';
import '../models/item.dart';
import '../models/quest.dart';
import '../models/shadow_unit.dart';
import '../models/stats.dart';
import 'dungeon_generator.dart';

class GameSimulation {
  GameSimulation({int seed = 42}) : _rng = Random(seed) {
    _ensureDailyReset();
    _seedStarterGear();
    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
  }

  final Random _rng;
  int _serial = 1;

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
  int xp = 0;
  int statPoints = 5;
  int skillPoints = 1;
  final Map<SkillNode, int> skillRanks = {
    for (final n in SkillNode.values) n: 0,
  };
  int skillRank(SkillNode node) => skillRanks[node] ?? 0;
  HunterClass hunterClass = HunterClass.novice;
  SubEvolution subEvolution = SubEvolution.none;
  HunterStats baseStats = const HunterStats();

  /// Rotating Weekly Red Gate Affix (deterministic by week number).
  WeeklyAffix get currentWeeklyAffix {
    final week = DateTime.now().millisecondsSinceEpoch ~/ (1000 * 60 * 60 * 24 * 7);
    return WeeklyAffix.values[week % WeeklyAffix.values.length];
  }
  final Map<EquipmentSlot, GearItem> equipped = {};
  final List<GearItem> inventory = [];
  late DerivedStats derived;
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

  // Ordered Quest Book tracking
  int nodesGathered = 0;
  int enemiesSlain = 0;
  int statPointsSpent = 0;
  int shadowsExtracted = 0;
  int itemsCrafted = 0;
  int dcGatesCleared = 0;
  final Set<String> claimedQuestIds = {};

  int questProgress(QuestDef q) => switch (q.metric) {
        QuestMetric.gatherNodes => nodesGathered,
        QuestMetric.slayEnemies => enemiesSlain,
        QuestMetric.clearGates => economy.totalGatesCleared,
        QuestMetric.spendStats => statPointsSpent,
        QuestMetric.extractShadows => shadowsExtracted,
        QuestMetric.craftGear => itemsCrafted,
        QuestMetric.clearDCGate => dcGatesCleared,
        QuestMetric.clearRedGate => economy.redGatesCleared,
      };

  // Daily System Trials & Streak (GDD §10.2)
  String dailyDateKey = '';
  int dailyKills = 0;
  int dailyGathers = 0;
  int dailyGates = 0;
  bool dailyTrialClaimed = false;
  int dailyStreak = 0;

  void _ensureDailyReset() {
    final now = DateTime.now();
    final key = '${now.year}-${now.month}-${now.day}';
    if (dailyDateKey != key) {
      dailyDateKey = key;
      dailyKills = 0;
      dailyGathers = 0;
      dailyGates = 0;
      dailyTrialClaimed = false;
      economy.dailyClaimed = false;
    }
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

  bool get hasClaimableAchievement => AchievementDef.catalog.any(
        (a) =>
            !claimedAchievementIds.contains(a.id) &&
            achievementProgress(a) >= a.target,
      );

  bool get hasClaimableQuest =>
      dailyTrialReady ||
      hasClaimableAchievement ||
      QuestDef.catalog.any(
        (q) => !claimedQuestIds.contains(q.id) && questProgress(q) >= q.target,
      );

  // Runtime flags (Phase A: Pause + Debug + Settings)
  bool paused = false;
  bool showDebugHitboxes = false;
  bool autoAimEnabled = true;
  bool hapticsEnabled = true;
  bool autoBattleEnabled = false;

  // Infinite Abyss Tower (Step 4)
  bool inTowerMode = false;
  int currentTowerFloor = 1;
  int bestTowerFloor = 0;

  // Story System Dialogs (Phase B)
  final Set<String> seenStoryIds = {};
  String? activeStoryTitle;
  String? activeStoryBody;
  int saveVersion = 0; // incremented on meaningful state change for auto-save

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
      return 'Act II–IV: Push toward S-Rank & survive a Red Gate: Abyss.';
    }
    return 'Season Ready: Master Red Gates & prepare your Shadow Army for Co-op Raids.';
  }

  int get xpToNextLevel => level == 0
      ? 60
      : (80 + (45 * level) + (12 * pow(level, 1.65))).round();
  double get xpRatio => (xp / xpToNextLevel).clamp(0.0, 1.0);
  int get powerScore {
    var score = (level * 40) +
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

  bool get canAriseNearby {
    for (final c in corpses) {
      final d = _dist(playerX, playerY, c.x, c.y);
      if (d <= 2.8) return true;
    }
    return false;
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
    final rarePlus = equipped.values.where((i) => i.rarity.index >= ItemRarity.rare.index).length;
    final epicPlus = equipped.values.where((i) => i.rarity.index >= ItemRarity.epic.index).length;
    if (rarePlus >= 2) keys.add('set_bonus_2');
    if (epicPlus >= 4) keys.add('set_bonus_4');
    if (equipped.length >= 6) keys.add('set_bonus_6');
    return keys;
  }

  void _recomputeDerived() {
    var gearStats = const HunterStats(str: 0, agi: 0, vit: 0, intl: 0, per: 0);
    var weaponDmg = 0.0;
    var armorDef = 0.0;
    for (final item in equipped.values) {
      gearStats = gearStats.add(item.bonusStats);
      weaponDmg += item.effectiveDamage;
      armorDef += item.effectiveDefense;
    }
    final rarePlus = equipped.values.where((i) => i.rarity.index >= ItemRarity.rare.index).length;
    final epicPlus = equipped.values.where((i) => i.rarity.index >= ItemRarity.epic.index).length;
    final baseDerived = DerivedStats.compute(
      base: baseStats,
      gear: gearStats,
      level: level,
      hunterClass: hunterClass,
      weaponDamage: weaponDmg,
      armorDefense: armorDef,
    );
    final bladeRank = skillRank(SkillNode.bladeMastery);
    final swiftRank = skillRank(SkillNode.shadowSwiftness);
    final vitRank = skillRank(SkillNode.ironVitality);
    final arcRank = skillRank(SkillNode.arcaneSurge);
    final willRank = skillRank(SkillNode.monarchWill);
    final fortRank = skillRank(SkillNode.fortuneEye);

    derived = DerivedStats(
      maxHp: baseDerived.maxHp * (epicPlus >= 4 ? 1.2 : 1.0) * (1 + vitRank * 0.10),
      maxMp: baseDerived.maxMp,
      attack: baseDerived.attack * (rarePlus >= 2 ? 1.12 : 1.0) * (1 + bladeRank * 0.08),
      skillPower: baseDerived.skillPower *
          (subEvolution == SubEvolution.frostWeaver ? 1.2 : 1.0) *
          (1 + arcRank * 0.10),
      defense: baseDerived.defense,
      moveSpeed: (baseDerived.moveSpeed * (1 + swiftRank * 0.05)).clamp(4.4, 9.2),
      critChance: (baseDerived.critChance + (epicPlus >= 4 ? 0.15 : 0.0)).clamp(0.05, 0.85),
      critMultiplier: baseDerived.critMultiplier + (subEvolution == SubEvolution.nightblade ? 0.35 : 0.0),
      dropBonus: (baseDerived.dropBonus + fortRank * 0.10).clamp(0.0, 0.90),
      maxShadows: (baseDerived.maxShadows + (equipped.length >= 6 ? 2 : 0) + willRank).clamp(2, 12),
    );
    playerHp = min(playerHp, derived.maxHp);
    playerMp = min(playerMp, derived.maxMp);
  }

  void applyCommand(GameCommand cmd) {
    switch (cmd.type) {
      case CommandType.move:
        final len = sqrt(cmd.dx * cmd.dx + cmd.dy * cmd.dy);
        if (len > 0.001) {
          final clampLen = min(1.0, len);
          moveInputX = (cmd.dx / len) * clampLen;
          moveInputY = (cmd.dy / len) * clampLen;
          facingX = cmd.dx / len;
          facingY = cmd.dy / len;
        } else {
          moveInputX = 0;
          moveInputY = 0;
        }
      case CommandType.skill:
        if (cmd.skill != null && phase == GamePhase.inDungeon) {
          _useSkill(cmd.skill!);
        }
      case CommandType.arise:
        if (phase == GamePhase.inDungeon) _tryArise();
      case CommandType.enterGate:
        if (cmd.gateRank != null) enterGate(cmd.gateRank!);
      case CommandType.returnHub:
        returnToHub();
      case CommandType.allocateStat:
        if (cmd.statKey != null) _allocateStat(cmd.statKey!);
      case CommandType.changeClass:
        if (cmd.hunterClass != null) {
          hunterClass = cmd.hunterClass!;
          _recomputeDerived();
          _banner(AppLocale.t('b_class_evolved', {'c': AppLocale.t('class_${hunterClass.name}')}));
        }
      case CommandType.changeSubEvolution:
        if (cmd.subEvolution != null) {
          subEvolution = cmd.subEvolution!;
          _recomputeDerived();
          _banner(AppLocale.t('b_sub_evolved', {'s': AppLocale.t('sub_${subEvolution.name}')}));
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
          _banner(AppLocale.t('b_aura_equipped', {'a': AppLocale.t('aura_${cmd.auraSkin!.name}')}));
        }
      case CommandType.summonRelic:
        _summonRelic();
      case CommandType.claimDailyBonus:
        _claimDailyBonus();
      case CommandType.craftGuaranteedGear:
        if (cmd.targetRarity != null) _craftGuaranteedGear(cmd.targetRarity!);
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
        _usePotion(true);
      case CommandType.useMpPotion:
        _usePotion(false);
      case CommandType.enterTowerFloor:
        enterTowerFloor();
      case CommandType.claimAchievement:
        if (cmd.achievementId != null) _claimAchievement(cmd.achievementId!);
      case CommandType.upgradeSkillNode:
        if (cmd.skillNode != null) _upgradeSkillNode(cmd.skillNode!);
    }
    if (cmd.type != CommandType.move && cmd.type != CommandType.skill) {
      saveVersion++;
    }
  }

  void _banner(String text) {
    statusBanner = text;
    statusBannerTimer = 2.8;
  }

  void enterTowerFloor() {
    inTowerMode = true;
    currentRank = currentTowerFloor >= 15
        ? GateRank.red
        : (currentTowerFloor >= 10
            ? GateRank.s
            : (currentTowerFloor >= 6
                ? GateRank.a
                : (currentTowerFloor >= 3 ? GateRank.c : GateRank.e)));
    layout = DungeonGenerator.generate(currentRank);
    phase = GamePhase.inDungeon;
    currentWave = 1;
    playerX = 0;
    playerY = 0;
    playerVx = 0;
    playerVy = 0;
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
    _spawnBiomeHazards(currentRank);
    _spawnResourceNodes(currentRank);

    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
    for (final s in shadows) {
      s.hp = s.maxHp;
      s.x = playerX + (_rng.nextDouble() - 0.5) * 2.0;
      s.y = playerY + (_rng.nextDouble() - 0.5) * 2.0;
    }

    final scale = 0.8 + currentTowerFloor * 0.28;
    final count = 3 + min(6, currentTowerFloor ~/ 2);
    for (var i = 0; i < count; i++) {
      final a = (i / count) * pi * 2;
      final x = (cos(a) * 5.6).clamp(-layout.halfWidth + 1.4, layout.halfWidth - 1.4);
      final y = (sin(a) * 4.8).clamp(-layout.halfHeight + 1.4, layout.halfHeight - 1.4);
      _spawnEnemy(_pickEnemyKind(1), x, y, scale);
    }
    if (currentTowerFloor % 5 == 0) {
      _spawnEnemy(EnemyKind.boss, 0, -layout.halfHeight + 2.5, scale * 1.15);
    }
    _banner(AppLocale.t('b_tower_entered', {'f': '$currentTowerFloor'}));
  }

  void enterGate(GateRank rank) {
    inTowerMode = false;
    if (rank.keyCost > 0 && economy.gateKeys < rank.keyCost) {
      _banner(AppLocale.t('b_need_key'));
      return;
    }
    if (rank.keyCost > 0) {
      economy.gateKeys -= rank.keyCost;
    }
    currentRank = rank;
    layout = DungeonGenerator.generate(rank);
    phase = GamePhase.inDungeon;
    currentWave = 1;
    playerX = 0;
    playerY = 0;
    playerVx = 0;
    playerVy = 0;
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
    _spawnBiomeHazards(rank);
    _spawnResourceNodes(rank);

    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
    for (final s in shadows) {
      s.hp = s.maxHp;
      s.x = playerX + (_rng.nextDouble() - 0.5) * 2.0;
      s.y = playerY + (_rng.nextDouble() - 0.5) * 2.0;
    }
    _spawnWave(currentWave);
    _banner(AppLocale.t('b_gate_entered', {'r': rank.label, 't': '${layout.totalWaves}'}));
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

  void returnToHub() {
    phase = GamePhase.hub;
    moveInputX = 0;
    moveInputY = 0;
    enemies.clear();
    corpses.clear();
    projectiles.clear();
    telegraphs.clear();
    hazards.clear();
    _recomputeDerived();
    playerHp = derived.maxHp;
    playerMp = derived.maxMp;
  }

  void _spawnWave(int wave) {
    final isBossWave = wave == layout.totalWaves;
    final diff = layout.rank.difficulty;
    final count = isBossWave ? 3 : (4 + wave + (layout.rank.index ~/ 2));

    for (var i = 0; i < count; i++) {
      final angle = (i / count) * pi * 2 + _rng.nextDouble() * 0.4;
      final dist = 5.2 + _rng.nextDouble() * 2.8;
      final x = (cos(angle) * dist).clamp(-layout.halfWidth + 1.4, layout.halfWidth - 1.4);
      final y = (sin(angle) * dist).clamp(-layout.halfHeight + 1.4, layout.halfHeight - 1.4);

      final kind = _pickEnemyKind(wave);
      _spawnEnemy(kind, x, y, diff);
    }

    if (isBossWave) {
      _spawnEnemy(EnemyKind.boss, 0, -layout.halfHeight + 2.5, diff * 1.15);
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
    if (layout.rank.index >= GateRank.b.index && r < 0.25) {
      return EnemyKind.frostElf;
    }
    if (r < 0.25 + wave * 0.06) return EnemyKind.brute;
    if (r < 0.56) return EnemyKind.archer;
    return EnemyKind.goblin;
  }

  void _spawnEnemy(EnemyKind kind, double x, double y, double diff) {
    final isRedAffix = layout.rank == GateRank.red;
    final hpMult = (isRedAffix && currentWeeklyAffix == WeeklyAffix.ironHorde) ? 1.25 : 1.0;
    final spdMult = (isRedAffix && currentWeeklyAffix == WeeklyAffix.bloodMoon) ? 1.30 : 1.0;
    enemies.add(
      EnemyEntity(
        id: 'en_${_serial++}',
        kind: kind,
        rank: layout.rank,
        x: x,
        y: y,
        maxHp: kind.baseHp * diff * hpMult,
        damage: kind.baseDamage * (0.75 + diff * 0.35),
        speed: (kind.baseSpeed + (layout.rank.index * 0.08)) * spdMult,
      ),
    );
    _burstParticles(x, y, kind.colorHex, 8);
  }

  void tick(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.05);
    worldTime += dt;

    if (statusBannerTimer > 0) statusBannerTimer -= dt;
    if (shakeIntensity > 0) shakeIntensity = max(0, shakeIntensity - dt * 28);

    if (paused) return;

    // Passive MP regen
    playerMp = min(derived.maxMp, playerMp + dt * (5.5 + baseStats.intl * 0.22));
    if (phase == GamePhase.hub) {
      playerAnimPhase += dt * 3.0;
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

    for (final s in SkillId.values) {
      final cd = skillCooldowns[s] ?? 0;
      if (cd > 0) skillCooldowns[s] = max(0, cd - dt);
    }

    if (autoBattleEnabled) {
      _runAutoBattle();
    }
    _updatePlayer(dt);
    _updateResourceNodes();
    _updateHazards(dt);
    _updateShadows(dt);
    _updateEnemies(dt);
    _updateProjectiles(dt);
    _updateCorpses(dt);
    _updateParticlesAndFx(dt);

    if (enemies.isEmpty && phase == GamePhase.inDungeon) {
      if (inTowerMode) {
        _handleTowerFloorVictory();
      } else if (currentWave < layout.totalWaves) {
        currentWave++;
        _spawnWave(currentWave);
        _banner(AppLocale.t('b_wave_incoming', {'w': '$currentWave', 't': '${layout.totalWaves}'}));
        playerHp = min(derived.maxHp, playerHp + derived.maxHp * 0.14);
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
      peer.x = (peer.x + dx * 0.25).clamp(-layout.halfWidth + 0.5, layout.halfWidth - 0.5);
      peer.y = (peer.y + dy * 0.25).clamp(-layout.halfHeight + 0.5, layout.halfHeight - 0.5);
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

    if (bestD > target.radius + 1.55) {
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

  void _updatePlayer(double dt) {
    if (playerFlash > 0) playerFlash -= dt;
    playerSquash += (1.0 - playerSquash) * min(1.0, dt * 14);

    if (dashTimer > 0) {
      dashTimer -= dt;
      final dashSpeed = derived.moveSpeed * 3.1;
      playerX += dashDirX * dashSpeed * dt;
      playerY += dashDirY * dashSpeed * dt;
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
        (h) => h.kind == HazardKind.web && _dist(playerX, playerY, h.x, h.y) <= h.radius,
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

  void _useSkill(SkillId skill) {
    if ((skillCooldowns[skill] ?? 0) > 0) return;
    if (playerMp < skill.manaCost) {
      _banner(AppLocale.t('b_no_mana'));
      return;
    }

    final cdMult = (layout.rank == GateRank.red && currentWeeklyAffix == WeeklyAffix.manaSurge)
        ? 0.60
        : (skill == SkillId.slash && subEvolution == SubEvolution.venomDancer
            ? 0.80
            : (skill == SkillId.dash ? (1 - skillRank(SkillNode.shadowSwiftness) * 0.05) : 1.0));
    skillCooldowns[skill] = skill.cooldown * cdMult;
    playerMp -= skill.manaCost;

    // Smart Auto-Aim Assist (mobile-first): snap facing toward closest enemy within 5.5m
    if (autoAimEnabled && skill != SkillId.dash && enemies.isNotEmpty) {
      EnemyEntity? nearest;
      var bestD = 5.5;
      for (final e in enemies) {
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

    switch (skill) {
      case SkillId.slash:
        playerSquash = 1.22;
        slashArcs.add(
          SlashArc(
            x: playerX,
            y: playerY,
            angle: aimAngle,
            range: 2.3,
            colorHex: economy.equippedAura.colorHex,
          ),
        );
        _damageEnemiesInCone(
          x: playerX,
          y: playerY,
          angle: aimAngle,
          range: 2.55,
          halfArc: 1.05,
          baseDmg: derived.attack * 1.15,
          knockback: 4.5,
        );
      case SkillId.dash:
        dashTimer = 0.2;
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
        shakeIntensity = max(shakeIntensity, 5.5);
        for (var i = 0; i < 6; i++) {
          final a = aimAngle + (i - 2.5) * 0.22;
          projectiles.add(
            Projectile(
              x: playerX + cos(a) * 0.5,
              y: playerY + sin(a) * 0.5,
              vx: cos(a) * 11.5,
              vy: sin(a) * 11.5,
              damage: derived.skillPower * 0.72,
              fromPlayer: true,
              colorHex: economy.equippedAura.colorHex,
              radius: 0.28,
              ttl: 1.4,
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
        shakeIntensity = max(shakeIntensity, 10.5);
        hitStopTimer = 0.045;
        telegraphs.add(
          TelegraphZone(
            x: playerX,
            y: playerY,
            radius: 4.1,
            duration: 0.32,
            colorHex: economy.equippedAura.colorHex,
          ),
        );
        _damageEnemiesInRadius(
          x: playerX,
          y: playerY,
          radius: 4.1,
          baseDmg: derived.skillPower * 2.1 * (subEvolution == SubEvolution.abyssPyro ? 1.25 : 1.0),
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
      if (d > range + e.radius) continue;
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
      if (d <= radius + e.radius) {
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
    final comboCritBonus = ((comboCount ~/ 10) * 0.05).clamp(0.0, 0.20);
    final isCrit = _rng.nextDouble() < (derived.critChance + comboCritBonus).clamp(0.05, 0.95);
    final dmg = rawDamage * (isCrit ? derived.critMultiplier : 1.0);
    e.hp -= dmg;
    if (e.kind.isBoss) {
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
    _burstParticles(e.x, e.y, isCrit ? 0xFFFACC15 : e.kind.colorHex, isCrit ? 9 : 5);

    if (e.hp <= 0) {
      _killEnemy(e);
    }
  }

  void _killEnemy(EnemyEntity e) {
    _ensureDailyReset();
    enemies.remove(e);
    enemiesSlain++;
    dailyKills++;
    final gainXp = (e.kind.isBoss ? 95 : 18) * layout.rank.difficulty;
    final ecoMult = ((layout.rank == GateRank.red && currentWeeklyAffix == WeeklyAffix.ironHorde) ? 1.5 : 1.0) *
        (1 + skillRank(SkillNode.fortuneEye) * 0.15);
    final gainGold = (e.kind.isBoss ? 70 : 12) * layout.rank.difficulty * ecoMult;
    final gainSilver = (e.kind.isBoss ? 95 : 22) * layout.rank.difficulty * ecoMult;
    _grantXp(gainXp.round());
    economy.gold += gainGold.round();
    economy.silver += gainSilver.round();
    economy.seasonXp += e.kind.isBoss ? 30 : 4;
    _burstParticles(e.x, e.y, 0xFFA855F7, e.kind.isBoss ? 28 : 12);

    // Boss & elite biome material drops
    if (e.kind.isBoss) {
      final dropMat = switch (layout.rank) {
        GateRank.e => ResourceKind.scrapIron,
        GateRank.d => ResourceKind.venomGland,
        GateRank.c => ResourceKind.manaHerb,
        GateRank.b => ResourceKind.frostCrystal,
        GateRank.a => ResourceKind.demonEmber,
        GateRank.s || GateRank.red => ResourceKind.abyssHeart,
      };
      economy.materials[dropMat] = (economy.materials[dropMat] ?? 0) + 2;
      if (layout.rank.isSpecial && dropMat != ResourceKind.abyssHeart) {
        economy.materials[ResourceKind.abyssHeart] =
            (economy.materials[ResourceKind.abyssHeart] ?? 0) + 1;
      }
      floatingTexts.add(
        FloatingText(
          x: e.x,
          y: e.y,
          z: 2.0,
          text: '+2 ${AppLocale.t('res_${dropMat.name}')}',
          colorHex: 0xFFFACC15,
          isCrit: true,
        ),
      );
    }

    // Shadow extraction chance ("ARISE!")
    final extractChance = e.kind.isBoss ? 0.92 : (e.kind == EnemyKind.brute ? 0.48 : 0.28);
    if (shadows.length < derived.maxShadows && _rng.nextDouble() < extractChance) {
      corpses.add(
        ExtractableCorpse(
          id: 'corpse_${_serial++}',
          kind: e.kind,
          rank: e.rank,
          x: e.x,
          y: e.y,
          ttl: 8.0,
          chance: e.kind.isBoss ? 0.85 : 0.72,
        ),
      );
    }
  }

  void _tryArise() {
    ExtractableCorpse? closest;
    var bestD = 3.2;
    for (final c in corpses) {
      final d = _dist(playerX, playerY, c.x, c.y);
      if (d < bestD) {
        bestD = d;
        closest = c;
      }
    }
    if (closest == null) return;
    corpses.remove(closest);
    if (shadows.length >= derived.maxShadows) {
      _banner(AppLocale.t('b_shadow_full', {'m': '${derived.maxShadows}'}));
      return;
    }
    if (_rng.nextDouble() <= closest.chance) {
      final shadow = ShadowUnit(
        id: 'sh_${_serial++}',
        name: closest.kind.isBoss
            ? AppLocale.t('shadow_echo')
            : AppLocale.t('shadow_soldier'),
        sourceKind: closest.kind,
        rank: closest.rank,
        damage: (closest.kind.isBoss ? 26 : 11) * (1 + closest.rank.index * 0.22),
        maxHp: (closest.kind.isBoss ? 240 : 95) * (1 + closest.rank.index * 0.18),
        x: closest.x,
        y: closest.y,
      );
      shadows.add(shadow);
      shadowsExtracted++;
      if (subEvolution == SubEvolution.soulReaper) {
        playerHp = min(derived.maxHp, playerHp + derived.maxHp * 0.10);
      }
      _burstParticles(closest.x, closest.y, 0xFF7C3AED, 24);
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
      _banner(AppLocale.t('b_extracted', {
        'n': shadow.name,
        'c': '${shadows.length}',
        'm': '${derived.maxShadows}',
      }));
    } else {
      floatingTexts.add(
        FloatingText(
          x: closest.x,
          y: closest.y,
          z: 1.6,
          text: AppLocale.t('failed_txt'),
          colorHex: 0xFF94A3B8,
        ),
      );
    }
  }

  void _updateShadows(double dt) {
    for (var i = 0; i < shadows.length; i++) {
      final s = shadows[i];
      if (s.flashTimer > 0) s.flashTimer -= dt;
      if (s.attackCooldown > 0) s.attackCooldown -= dt;
      s.animPhase += dt * 7.5;

      EnemyEntity? target;
      var bestD = 999.0;
      for (final e in enemies) {
        final d = _dist(s.x, s.y, e.x, e.y);
        if (d < bestD) {
          bestD = d;
          target = e;
        }
      }

      if (target != null) {
        final dx = target.x - s.x;
        final dy = target.y - s.y;
        final d = max(0.01, sqrt(dx * dx + dy * dy));
        s.facingX = dx / d;
        s.facingY = dy / d;
        if (d > target.radius + 0.8) {
          s.x += (dx / d) * 4.5 * dt;
          s.y += (dy / d) * 4.5 * dt;
        } else if (s.attackCooldown <= 0) {
          s.attackCooldown = 0.85;
          final sDmg = s.damage * (subEvolution == SubEvolution.legionCommander ? 1.30 : 1.0);
          _applyDamageToEnemy(target, sDmg, dx, dy, d, 2.2);
          slashArcs.add(
            SlashArc(
              x: s.x,
              y: s.y,
              angle: atan2(dy, dx),
              range: 1.4,
              colorHex: 0xFF7C3AED,
              duration: 0.16,
            ),
          );
        }
      } else {
        // Orbit around hunter
        final orbitAngle = worldTime * 1.1 + i * (pi * 2 / max(1, shadows.length));
        final ox = playerX + cos(orbitAngle) * 1.8;
        final oy = playerY + sin(orbitAngle) * 1.4;
        s.x += (ox - s.x) * min(1.0, dt * 4.5);
        s.y += (oy - s.y) * min(1.0, dt * 4.5);
      }

      final r = _resolveBoundsAndPillars(s.x, s.y, 0.3);
      s.x = r.x;
      s.y = r.y;
    }
  }

  void _updateEnemies(double dt) {
    for (final e in enemies.toList()) {
      if (e.flashTimer > 0) e.flashTimer -= dt;
      if (e.attackCooldown > 0) e.attackCooldown -= dt;
      e.squash += (1.0 - e.squash) * min(1.0, dt * 12);
      e.animPhase += dt * (e.kind.isBoss ? 4.2 : 6.4);

      // Apply knockback decay
      e.x += e.vx * dt;
      e.y += e.vy * dt;
      e.vx *= pow(0.08, dt).toDouble();
      e.vy *= pow(0.08, dt).toDouble();

      final dx = playerX - e.x;
      final dy = playerY - e.y;
      final d = max(0.01, sqrt(dx * dx + dy * dy));
      e.facingX = dx / d;
      e.facingY = dy / d;

      if (e.isTelegraphing) {
        e.telegraphTimer -= dt;
        if (e.telegraphTimer <= 0) {
          // Execute boss slam
          final radius = e.kind.isBoss ? 3.0 : 1.7;
          if (_dist(playerX, playerY, e.targetX, e.targetY) <= radius) {
            _damagePlayer(e.damage * 1.35);
          }
          _burstParticles(e.targetX, e.targetY, 0xFFEF4444, 18);
          shakeIntensity = max(shakeIntensity, 7.0);
          e.attackCooldown = e.kind.isBoss ? 2.1 : 1.5;
        }
      } else if (e.kind == EnemyKind.archer) {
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
            final enraged = e.hp < e.maxHp * 0.5;
            if (enraged && !_bossEnragedBannerShown) {
              _bossEnragedBannerShown = true;
              _banner(AppLocale.t('b_enraged'));
              shakeIntensity = max(shakeIntensity, 8.5);
            }
            _bossPatternIndex = (_bossPatternIndex + 1) % 3;
            if (_bossPatternIndex == 1) {
              // Pattern 1: Big Ground Slam Telegraph
              e.targetX = playerX;
              e.targetY = playerY;
              final dur = enraged ? 0.58 : 0.78;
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
              final orbCount = enraged ? 10 : 7;
              final baseAngle = atan2(dy, dx);
              for (var i = 0; i < orbCount; i++) {
                final a = baseAngle + (i / orbCount) * pi * 2;
                projectiles.add(
                  Projectile(
                    x: e.x + cos(a) * 0.7,
                    y: e.y + sin(a) * 0.7,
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
            _damagePlayer(e.damage);
          }
        }
      }

      final r = _resolveBoundsAndPillars(e.x, e.y, e.radius);
      e.x = r.x;
      e.y = r.y;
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
      phase = GamePhase.defeat;
      _banner(AppLocale.t('b_defeat'));
    }
  }

  void _updateProjectiles(double dt) {
    for (final p in projectiles.toList()) {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.ttl -= dt;
      if (p.ttl <= 0 ||
          p.x.abs() > layout.halfWidth ||
          p.y.abs() > layout.halfHeight) {
        projectiles.remove(p);
        continue;
      }

      if (p.fromPlayer) {
        for (final e in enemies.toList()) {
          if (_dist(p.x, p.y, e.x, e.y) <= p.radius + e.radius) {
            _applyDamageToEnemy(e, p.damage, p.vx, p.vy, 1.0, 2.5);
            projectiles.remove(p);
            break;
          }
        }
      } else {
        if (_dist(p.x, p.y, playerX, playerY) <= p.radius + 0.42) {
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
    final clearedFloor = currentTowerFloor;
    phase = GamePhase.victory;
    bestTowerFloor = max(bestTowerFloor, clearedFloor);
    currentTowerFloor++;

    final rewardCrystals = 10 + clearedFloor * 3;
    final rewardShards = 3 + clearedFloor;
    economy.silver += 45 + clearedFloor * 18;
    economy.gold += 30 + clearedFloor * 12;
    economy.manaCrystals += rewardCrystals;
    economy.shadowShards += rewardShards;
    economy.seasonXp += 25 + clearedFloor * 4;
    if (clearedFloor % 5 == 0) {
      economy.materials[ResourceKind.abyssHeart] =
          (economy.materials[ResourceKind.abyssHeart] ?? 0) + 1;
    }

    final item = GearItem.generate(
      rng: _rng,
      level: max(level, clearedFloor),
      rarity: _rollRarity(currentRank),
      serial: _serial++,
    );
    lastRunLoot.add(item);
    inventory.add(item);
    saveVersion++;
    _banner(AppLocale.t('b_tower_cleared', {
      'f': '$clearedFloor',
      'c': '$rewardCrystals',
      'sh': '$rewardShards',
    }));
  }

  void _handleVictory() {
    phase = GamePhase.victory;
    _ensureDailyReset();
    economy.totalGatesCleared++;
    dailyGates++;
    if (currentRank == GateRank.d || currentRank == GateRank.c) {
      dcGatesCleared++;
    }
    if (currentRank == GateRank.red) economy.redGatesCleared++;

    // Earnable crystals, keys & gold — fair F2P progression!
    final rewardGold = (75 * currentRank.difficulty).round();
    final rewardCrystals = 14 + currentRank.index * 8;
    economy.gold += rewardGold;
    economy.manaCrystals += rewardCrystals;
    if (currentRank == GateRank.red && currentWeeklyAffix == WeeklyAffix.bloodMoon) {
      economy.shadowShards += 12;
    }
    economy.seasonXp += 45 + currentRank.index * 15;
    if (currentRank == GateRank.e || _rng.nextDouble() < 0.45) {
      economy.gateKeys += 1;
    }

    // Roll 2 gear items using transparent odds + PER drop bonus
    final rolls = currentRank.isSpecial ? 3 : 2;
    for (var i = 0; i < rolls; i++) {
      final rarity = _rollRarity(currentRank);
      final item = GearItem.generate(
        rng: _rng,
        level: max(level, currentRank.recommendedLevel),
        rarity: rarity,
        serial: _serial++,
      );
      lastRunLoot.add(item);
      inventory.add(item);
    }
    _banner(AppLocale.t('b_victory', {'r': currentRank.label, 'c': '$rewardCrystals'}));
    saveVersion++;
    if (economy.totalGatesCleared == 1) {
      _triggerStoryOnce(
        'first_clear',
        AppLocale.t('story_clear_title'),
        AppLocale.t('story_clear_body'),
      );
    }
  }

  ItemRarity _rollRarity(GateRank rank) {
    final odds = EconomyState.dungeonDropOdds(rank);
    final roll = (_rng.nextDouble() - derived.dropBonus * 0.18).clamp(0.0, 0.999);
    var acc = 0.0;
    for (final rarity in ItemRarity.values.reversed) {
      acc += odds[rarity] ?? 0;
      if (roll <= acc) return rarity;
    }
    return ItemRarity.common;
  }

  void _grantXp(int amount) {
    xp += amount;
    while (xp >= xpToNextLevel) {
      xp -= xpToNextLevel;
      level++;
      statPoints += 3;
      skillPoints += 1;
      _recomputeDerived();
      playerHp = derived.maxHp;
      playerMp = derived.maxMp;
      _burstParticles(playerX, playerY, 0xFF38BDF8, 22);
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
    _banner(AppLocale.t('b_equipped', {
      'n': AppLocale.itemDisplayName(
        slotName: item.slot.name,
        rarityName: item.rarity.name,
        fallback: item.name,
      ),
    }));
  }

  void _salvageItem(String itemId) {
    final idx = inventory.indexWhere((e) => e.id == itemId);
    if (idx == -1) return;
    final item = inventory.removeAt(idx);
    economy.gold += item.salvageGold;
    economy.shadowShards += item.salvageShards;
    _banner(AppLocale.t('b_salvaged', {'g': '${item.salvageGold}', 's': '${item.salvageShards}'}));
  }

  void _enhanceSlot(EquipmentSlot slot) {
    final item = equipped[slot];
    if (item == null) return;
    final costGold = 45 + item.enhanceLevel * 35;
    final costShards = 2 + item.enhanceLevel * 2;
    if (economy.gold < costGold || economy.shadowShards < costShards) {
      _banner(AppLocale.t('b_need_enhance', {'g': '$costGold', 's': '$costShards'}));
      return;
    }
    economy.gold -= costGold;
    economy.shadowShards -= costShards;
    equipped[slot] = item.enhanced();
    _recomputeDerived();
    _banner(AppLocale.t('b_enhanced', {
      'slot': AppLocale.t('slot_${slot.name}'),
      'lv': '${equipped[slot]!.enhanceLevel}',
    }));
  }

  void _buyKeyPack() {
    if (economy.manaCrystals < EconomyState.keyPackCostCrystals) {
      _banner(AppLocale.t('b_no_crystals'));
      return;
    }
    economy.manaCrystals -= EconomyState.keyPackCostCrystals;
    economy.gateKeys += 5;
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
    _banner(AppLocale.t('b_aura_equipped', {'a': AppLocale.t('aura_${aura.name}')}));
  }

  void _summonRelic() {
    if (economy.manaCrystals < EconomyState.summonCostCrystals) {
      _banner(AppLocale.t('b_no_crystals'));
      return;
    }
    economy.manaCrystals -= EconomyState.summonCostCrystals;
    economy.pityCounter++;
    ItemRarity rarity;
    if (economy.pityCounter >= EconomyState.epicPityThreshold) {
      economy.pityCounter = 0;
      rarity = _rng.nextDouble() < 0.25 ? ItemRarity.legendary : ItemRarity.epic;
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
    _banner(AppLocale.t('b_summoned', {
      'n': AppLocale.itemDisplayName(
        slotName: item.slot.name,
        rarityName: item.rarity.name,
        fallback: item.name,
      ),
    }));
  }

  void _claimDailyBonus() {
    if (economy.dailyClaimed) {
      _banner(AppLocale.t('b_daily_already'));
      return;
    }
    economy.dailyClaimed = true;
    economy.gateKeys += 3;
    economy.manaCrystals += 60;
    economy.gold += 150;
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

  static int craftShardCost(ItemRarity rarity) => switch (rarity) {
        ItemRarity.epic => 15,
        ItemRarity.legendary => 40,
        ItemRarity.mythic => 90,
        _ => 10,
      };

  static int craftGoldCost(ItemRarity rarity) => switch (rarity) {
        ItemRarity.epic => 200,
        ItemRarity.legendary => 500,
        ItemRarity.mythic => 1200,
        _ => 80,
      };

  void _craftGuaranteedGear(ItemRarity rarity) {
    final shards = craftShardCost(rarity);
    final gold = craftGoldCost(rarity);
    if (economy.shadowShards < shards || economy.gold < gold) {
      _banner(AppLocale.t('b_need_craft', {
        's': '$shards',
        'g': '$gold',
        'r': AppLocale.t('rarity_${rarity.name}'),
      }));
      return;
    }
    economy.shadowShards -= shards;
    economy.gold -= gold;
    final item = GearItem.generate(
      rng: _rng,
      level: max(level, rarity == ItemRarity.mythic ? 12 : 4),
      rarity: rarity,
      serial: _serial++,
    );
    inventory.insert(0, item);
    itemsCrafted++;
    _banner(AppLocale.t('b_crafted', {
      'n': AppLocale.itemDisplayName(
        slotName: item.slot.name,
        rarityName: item.rarity.name,
        fallback: item.name,
      ),
    }));
  }

  void _salvageByRarity(ItemRarity maxRarity) {
    var count = 0;
    var goldSum = 0;
    var shardSum = 0;
    inventory.removeWhere((item) {
      if (item.rarity.index <= maxRarity.index) {
        count++;
        goldSum += item.salvageGold;
        shardSum += item.salvageShards;
        return true;
      }
      return false;
    });
    if (count == 0) {
      _banner(AppLocale.t('b_salvage_none', {'r': AppLocale.t('rarity_${maxRarity.name}')}));
      return;
    }
    economy.gold += goldSum;
    economy.shadowShards += shardSum;
    _banner(AppLocale.t('b_salvage_bulk', {'n': '$count', 'g': '$goldSum', 's': '$shardSum'}));
  }

  String exportSaveJson() {
    return jsonEncode({
      'version': 1,
      'level': level,
      'xp': xp,
      'statPoints': statPoints,
      'skillPoints': skillPoints,
      'skillRanks': skillRanks.map((k, v) => MapEntry(k.name, v)),
      'hunterClass': hunterClass.name,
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
          .map((s) => {
                'id': s.id,
                'name': s.name,
                'sourceKind': s.sourceKind.name,
                'rank': s.rank.name,
                'damage': s.baseDamage,
                'maxHp': s.baseMaxHp,
                'tier': s.tier.name,
              })
          .toList(),
      'seenStoryIds': seenStoryIds.toList(),
      'claimedAchievementIds': claimedAchievementIds.toList(),
      'settings': {
        'autoAimEnabled': autoAimEnabled,
        'hapticsEnabled': hapticsEnabled,
      },
      'tower': {
        'currentFloor': currentTowerFloor,
        'bestFloor': bestTowerFloor,
      },
    });
  }

  bool importSaveJson(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      level = data['level'] as int? ?? 1;
      xp = data['xp'] as int? ?? 0;
      statPoints = data['statPoints'] as int? ?? 5;
      skillPoints = data['skillPoints'] as int? ?? 1;
      final sr = data['skillRanks'] as Map<String, dynamic>?;
      if (sr != null) {
        for (final entry in sr.entries) {
          final node = SkillNode.values.byName(entry.key);
          skillRanks[node] = (entry.value as int? ?? 0).clamp(0, 3);
        }
      }
      if (data['hunterClass'] is String) {
        hunterClass = HunterClass.values.byName(data['hunterClass'] as String);
      }
      if (data['subEvolution'] is String) {
        subEvolution = SubEvolution.values.byName(data['subEvolution'] as String);
      }
      final bs = data['baseStats'] as Map<String, dynamic>?;
      if (bs != null) {
        baseStats = HunterStats(
          str: bs['str'] as int? ?? 10,
          agi: bs['agi'] as int? ?? 10,
          vit: bs['vit'] as int? ?? 10,
          intl: bs['intl'] as int? ?? 10,
          per: bs['per'] as int? ?? 10,
        );
      }
      final eco = data['economy'] as Map<String, dynamic>?;
      if (eco != null) {
        economy.silver = eco['silver'] as int? ?? 0;
        economy.gold = eco['gold'] as int? ?? 180;
        economy.manaCrystals = eco['manaCrystals'] as int? ?? 140;
        economy.gateKeys = eco['gateKeys'] as int? ?? 5;
        economy.shadowShards = eco['shadowShards'] as int? ?? 12;
        economy.hpPotions = eco['hpPotions'] as int? ?? 2;
        economy.mpPotions = eco['mpPotions'] as int? ?? 2;
        final mats = eco['materials'] as Map<String, dynamic>?;
        if (mats != null) {
          for (final entry in mats.entries) {
            final rk = ResourceKind.values.byName(entry.key);
            economy.materials[rk] = entry.value as int? ?? 0;
          }
        }
        economy.pityCounter = eco['pityCounter'] as int? ?? 0;
        economy.dailyClaimed = eco['dailyClaimed'] as bool? ?? false;
        economy.seasonXp = eco['seasonXp'] as int? ?? 0;
        economy.totalGatesCleared = eco['totalGatesCleared'] as int? ?? 0;
        economy.redGatesCleared = eco['redGatesCleared'] as int? ?? 0;
        final auras = (eco['unlockedAuras'] as List<dynamic>?) ?? [];
        economy.unlockedAuras
          ..clear()
          ..add(AuraSkin.none);
        for (final a in auras) {
          if (a is String) {
            economy.unlockedAuras.add(AuraSkin.values.byName(a));
          }
        }
        if (eco['equippedAura'] is String) {
          economy.equippedAura = AuraSkin.values.byName(eco['equippedAura'] as String);
        }
        final cp = (eco['claimedPassLevels'] as List<dynamic>?) ?? [];
        economy.claimedPassLevels
          ..clear()
          ..addAll(cp.whereType<int>());
      }
      final eq = data['equipped'] as Map<String, dynamic>?;
      if (eq != null) {
        equipped.clear();
        for (final entry in eq.entries) {
          final slot = EquipmentSlot.values.byName(entry.key);
          equipped[slot] = GearItem.fromJson(entry.value as Map<String, dynamic>);
        }
      }
      final inv = data['inventory'] as List<dynamic>?;
      if (inv != null) {
        inventory
          ..clear()
          ..addAll(inv.map((e) => GearItem.fromJson(e as Map<String, dynamic>)));
      }
      final sh = data['shadows'] as List<dynamic>?;
      if (sh != null) {
        shadows.clear();
        for (final s in sh) {
          final m = s as Map<String, dynamic>;
          shadows.add(ShadowUnit(
            id: m['id'] as String,
            name: m['name'] as String,
            sourceKind: EnemyKind.values.byName(m['sourceKind'] as String),
            rank: GateRank.values.byName(m['rank'] as String),
            damage: (m['damage'] as num).toDouble(),
            maxHp: (m['maxHp'] as num).toDouble(),
            x: 0,
            y: 0,
            tier: m['tier'] is String
                ? ShadowTier.values.byName(m['tier'] as String)
                : ShadowTier.soldier,
          ));
        }
      }
      final qData = data['quests'] as Map<String, dynamic>?;
      if (qData != null) {
        nodesGathered = qData['nodesGathered'] as int? ?? 0;
        enemiesSlain = qData['enemiesSlain'] as int? ?? 0;
        statPointsSpent = qData['statPointsSpent'] as int? ?? 0;
        shadowsExtracted = qData['shadowsExtracted'] as int? ?? 0;
        itemsCrafted = qData['itemsCrafted'] as int? ?? 0;
        dcGatesCleared = qData['dcGatesCleared'] as int? ?? 0;
        final cq = (qData['claimedQuestIds'] as List<dynamic>?) ?? [];
        claimedQuestIds
          ..clear()
          ..addAll(cq.whereType<String>());
        dailyDateKey = qData['dailyDateKey'] as String? ?? '';
        dailyKills = qData['dailyKills'] as int? ?? 0;
        dailyGathers = qData['dailyGathers'] as int? ?? 0;
        dailyGates = qData['dailyGates'] as int? ?? 0;
        dailyTrialClaimed = qData['dailyTrialClaimed'] as bool? ?? false;
        dailyStreak = qData['dailyStreak'] as int? ?? 0;
        _ensureDailyReset();
      }
      final tData = data['tower'] as Map<String, dynamic>?;
      if (tData != null) {
        currentTowerFloor = tData['currentFloor'] as int? ?? 1;
        bestTowerFloor = tData['bestFloor'] as int? ?? 0;
      }
      final seen = data['seenStoryIds'] as List<dynamic>?;
      if (seen != null) {
        seenStoryIds
          ..clear()
          ..addAll(seen.whereType<String>());
      }
      final ach = data['claimedAchievementIds'] as List<dynamic>?;
      if (ach != null) {
        claimedAchievementIds
          ..clear()
          ..addAll(ach.whereType<String>());
      }
      final st = data['settings'] as Map<String, dynamic>?;
      if (st != null) {
        autoAimEnabled = st['autoAimEnabled'] as bool? ?? true;
        hapticsEnabled = st['hapticsEnabled'] as bool? ?? true;
      }
      _recomputeDerived();
      playerHp = derived.maxHp;
      playerMp = derived.maxMp;
      return true;
    } catch (_) {
      return false;
    }
  }

  void debugGrantResources() {
    economy.gold += 1000;
    economy.manaCrystals += 200;
    economy.gateKeys += 10;
    economy.shadowShards += 20;
    _banner(AppLocale.t('b_dbg_res'));
  }

  void debugLevelUp() {
    _grantXp(xpToNextLevel);
  }

  void debugSpawnBoss() {
    if (phase != GamePhase.inDungeon) {
      enterGate(currentRank);
    }
    _spawnEnemy(EnemyKind.boss, 0, -layout.halfHeight + 2.5, layout.rank.difficulty);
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
    final item = GearItem.generate(
      rng: _rng,
      level: max(level, 5),
      rarity: ItemRarity.epic,
      serial: _serial++,
    );
    inventory.insert(0, item);
    itemsCrafted++;
    _banner(AppLocale.t('b_dbg_epic', {
      'n': AppLocale.itemDisplayName(
        slotName: item.slot.name,
        rarityName: item.rarity.name,
        fallback: item.name,
      ),
    }));
  }

  void _upgradeSkillNode(SkillNode node) {
    if (skillPoints <= 0) {
      _banner(AppLocale.t('b_no_skill_points'));
      return;
    }
    final current = skillRank(node);
    if (current >= 3) return;
    skillPoints--;
    skillRanks[node] = current + 1;
    _recomputeDerived();
    _banner(AppLocale.t('b_node_upgraded', {
      'n': AppLocale.t('node_${node.name}'),
      'r': '${current + 1}',
    }));
  }

  bool refineScrapToSilver() {
    final count = economy.materials[ResourceKind.scrapIron] ?? 0;
    if (count < 3) {
      _banner(AppLocale.t('b_need_refine'));
      return false;
    }
    economy.materials[ResourceKind.scrapIron] = count - 3;
    economy.silver += 45;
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
        economy.materials[k] = count - 2;
        economy.shadowShards += 4;
        saveVersion++;
        _banner(AppLocale.t('b_refined_essence', {'m': AppLocale.t('res_${k.name}')}));
        return true;
      }
    }
    _banner(AppLocale.t('b_need_refine'));
    return false;
  }

  bool respecStats() {
    final refund = (baseStats.str - 10) +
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

    economy.claimedPassLevels.add(passLevel);
    economy.manaCrystals += reward.crystals;
    economy.shadowShards += reward.shards;
    economy.gateKeys += reward.keys;
    saveVersion++;
    _banner(AppLocale.t('b_pass_claimed', {
      'lv': '$passLevel',
      'c': '${reward.crystals}',
      's': '${reward.shards}',
      'k': '${reward.keys}',
    }));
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
    final idx = AchievementDef.catalog.indexWhere((a) => a.id == achievementId);
    if (idx == -1) return;
    final a = AchievementDef.catalog[idx];
    if (achievementProgress(a) < a.target) return;

    claimedAchievementIds.add(a.id);
    economy.manaCrystals += a.rewardCrystals;
    economy.shadowShards += a.rewardShards;
    _banner(AppLocale.t('b_ach_claimed', {
      'c': '${a.rewardCrystals}',
      's': '${a.rewardShards}',
    }));
  }

  void resetProgress() {
    level = 0;
    xp = 0;
    statPoints = 5;
    skillPoints = 1;
    for (final n in SkillNode.values) {
      skillRanks[n] = 0;
    }
    hunterClass = HunterClass.novice;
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
    inTowerMode = false;
    seenStoryIds.clear();
    dismissStory();
    returnToHub();
    _banner(AppLocale.t('setting_reset_done'));
    saveVersion++;
  }

  void _claimQuestReward(String questId) {
    if (claimedQuestIds.contains(questId)) return;
    final idx = QuestDef.catalog.indexWhere((q) => q.id == questId);
    if (idx == -1) return;
    final q = QuestDef.catalog[idx];
    if (questProgress(q) < q.target) return;

    claimedQuestIds.add(q.id);
    economy.silver += q.rewardSilver;
    economy.gold += q.rewardGold;
    economy.manaCrystals += q.rewardCrystals;
    economy.gateKeys += q.rewardKeys;
    _grantXp(q.rewardXp);
    _banner(AppLocale.t('b_quest_claimed', {
      's': '${q.rewardSilver}',
      'c': '${q.rewardCrystals}',
    }));
  }

  void _claimDailyTrial() {
    _ensureDailyReset();
    if (!dailyTrialReady) return;
    dailyTrialClaimed = true;
    dailyStreak++;
    economy.gateKeys += 2;
    economy.manaCrystals += 80;
    economy.shadowShards += 15;
    economy.silver += 200;
    economy.seasonXp += 40;
    if (dailyStreak % 7 == 0) {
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
    economy.silver -= 100;
    economy.gold += 25;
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
      _banner(AppLocale.t('b_need_evolve', {
        's': '${next.shardCost}',
        'h': '${next.abyssHeartCost}',
      }));
      return;
    }
    economy.shadowShards -= next.shardCost;
    if (next.abyssHeartCost > 0) {
      economy.materials[ResourceKind.abyssHeart] = hearts - next.abyssHeartCost;
    }
    s.tier = next;
    s.hp = s.maxHp;
    _burstParticles(s.x, s.y, next.auraColorHex, 18);
    _banner(AppLocale.t('b_evolved', {
      'n': s.name,
      't': AppLocale.t('tier_${next.name}'),
    }));
  }

  void _craftPotion(bool isHp) {
    final herbs = economy.materials[ResourceKind.manaHerb] ?? 0;
    if (herbs < 1 || economy.silver < 30) {
      _banner(AppLocale.t('b_need_brew'));
      return;
    }
    economy.materials[ResourceKind.manaHerb] = herbs - 1;
    economy.silver -= 30;
    if (isHp) {
      economy.hpPotions++;
    } else {
      economy.mpPotions++;
    }
    _banner(AppLocale.t('b_brewed', {
      'p': AppLocale.t(isHp ? 'hp_potion' : 'mp_potion'),
    }));
  }

  void _usePotion(bool isHp) {
    if (phase != GamePhase.inDungeon) return;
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
      resourceNodes.add(
        ResourceNode(
          id: 'res_${_serial++}',
          kind: i == 0 && rank != GateRank.e ? ResourceKind.manaHerb : kind,
          x: (cos(a) * dist).clamp(-layout.halfWidth + 1.5, layout.halfWidth - 1.5),
          y: (sin(a) * dist).clamp(-layout.halfHeight + 1.5, layout.halfHeight - 1.5),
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
        _ensureDailyReset();
        n.collected = true;
        nodesGathered++;
        dailyGathers++;
        economy.materials[n.kind] = (economy.materials[n.kind] ?? 0) + n.amount;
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
        _banner(AppLocale.t('b_gathered', {
          'a': '${n.amount}',
          'r': AppLocale.t('res_${n.kind.name}'),
          's': '${n.silverBonus}',
        }));
        saveVersion++;
      }
    }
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
      hazards.add(
        HazardZone(
          kind: kind,
          x: (cos(a) * dist).clamp(-layout.halfWidth + 2.0, layout.halfWidth - 2.0),
          y: (sin(a) * dist).clamp(-layout.halfHeight + 2.0, layout.halfHeight - 2.0),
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
          _damagePlayer(h.kind == HazardKind.frost
              ? 8 + currentRank.index * 3.0
              : 11 + currentRank.index * 3.5);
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
    var rx = x.clamp(-layout.halfWidth + radius + 0.2, layout.halfWidth - radius - 0.2);
    var ry = y.clamp(-layout.halfHeight + radius + 0.2, layout.halfHeight - radius - 0.2);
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
