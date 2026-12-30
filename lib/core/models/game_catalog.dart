import 'dart:convert';

import 'enums.dart';

class CatalogName {
  const CatalogName(this.en, this.ar);
  final String en;
  final String ar;

  String localized(bool arabic) => arabic ? ar : en;
}

class ClassDesign {
  const ClassDesign(this.name, this.base, this.unlockLevel, this.attackPct);
  final CatalogName name;
  final HunterClass base;
  final int unlockLevel;
  final int attackPct;
}

class GearDesign {
  const GearDesign(this.name, this.rarity, this.slot, this.setId);
  final CatalogName name;
  final ItemRarity rarity;
  final EquipmentSlot slot;
  final String? setId;
}

class GearSet {
  const GearSet(this.name, this.pieces, this.defensePct);
  final CatalogName name;
  final int pieces;
  final int defensePct;
}

/// Remote-overridable gate progression row from `content/gameplay/catalog.json`.
class GateCatalogOverride {
  const GateCatalogOverride({
    this.unlockLevel,
    this.prevClears,
    this.waves,
  });

  final int? unlockLevel;
  final int? prevClears;
  final int? waves;
}

/// Remote-overridable monster base stat row from `content/gameplay/catalog.json`.
class EnemyCatalogOverride {
  const EnemyCatalogOverride({
    this.baseHp,
    this.baseDmg,
    this.speed,
  });

  final double? baseHp;
  final double? baseDmg;
  final double? speed;
}

/// Remote-overridable Forge craft cost row from `content/gameplay/catalog.json`.
class ForgeCostOverride {
  const ForgeCostOverride({
    this.shards,
    this.gold,
    this.slot,
    this.qualityPct,
  });

  final int? shards;
  final int? gold;
  final EquipmentSlot? slot;
  final int? qualityPct;
}

/// Remote-overridable Skill scaling row from `content/gameplay/catalog.json`.
class SkillCatalogOverride {
  const SkillCatalogOverride({
    this.maxRank,
    this.perRankPct,
    this.classCaps = const {},
    this.requiresNode,
  });

  // Historical ceiling for earned ranks written by catalog-enabled builds.
  static const int maxSupportedRank = 50;

  final int? maxRank;
  final double? perRankPct;
  final Map<HunterClass, int> classCaps;
  final SkillNode? requiresNode;
}

/// Pure-Dart validated representation of `content/gameplay/catalog.json`
/// authored in the Game Builder Catalogs Studio.
///
/// Safe to apply statically via [active] so existing gameplay formulas
/// keep their signatures while immediately honoring live catalog tuning.
class GameCatalog {
  const GameCatalog({
    required this.schemaVersion,
    required this.revision,
    this.classes = const {},
    this.gear = const {},
    this.sets = const {},
    this.gates = const {},
    this.enemies = const {},
    this.dropOdds = const {},
    this.forge = const {},
    this.keyPackCost,
    this.skills = const {},
  });

  static const int maxBytes = 128 * 1024;
  static const int maxSchemaVersion = 1;

  /// Currently applied remote catalog override, or `null` to use compiled defaults.
  static GameCatalog? active;

  final int schemaVersion;
  final int revision;
  final Map<String, ClassDesign> classes;
  final Map<String, GearDesign> gear;
  final Map<String, GearSet> sets;
  final Map<GateRank, GateCatalogOverride> gates;
  final Map<String, EnemyCatalogOverride> enemies;
  final Map<GateRank, Map<ItemRarity, double>> dropOdds;
  final Map<ItemRarity, ForgeCostOverride> forge;
  final int? keyPackCost;
  bool get requiresBuild16 =>
      classes.isNotEmpty || gear.isNotEmpty || sets.isNotEmpty || keyPackCost != null ||
      forge.values.any((recipe) => recipe.slot != null || recipe.qualityPct != null) ||
      skills.values.any((skill) => skill.classCaps.isNotEmpty || skill.requiresNode != null);
  final Map<String, SkillCatalogOverride> skills;

  static void apply(GameCatalog catalog) {
    active = catalog;
  }

  static void clear() {
    active = null;
  }

  static GateRank? _parseGateRank(String key) {
    for (final rank in GateRank.values) {
      if (rank.name == key) return rank;
    }
    return null;
  }

  static ItemRarity? _parseRarity(String key) {
    for (final rarity in ItemRarity.values) {
      if (rarity.name == key) return rarity;
    }
    return null;
  }

  /// Parses and validates `content/gameplay/catalog.json`.
  /// Rejects invalid schema versions, negative stats, or drop odds whose
  /// sum deviates from `100%` by more than `0.05%`.
  factory GameCatalog.parse(String rawJson) {
    if (rawJson.length > maxBytes || utf8.encode(rawJson).length > maxBytes) {
      throw const FormatException('Catalog JSON exceeds max byte limit.');
    }
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Catalog root must be a JSON object.');
    }
    final schemaVersion = decoded['schemaVersion'];
    final revision = decoded['revision'];
    if (schemaVersion is! int ||
        schemaVersion < 1 ||
        schemaVersion > maxSchemaVersion) {
      throw FormatException('Unsupported catalog schemaVersion: $schemaVersion');
    }
    if (revision is! int || revision < 1) {
      throw FormatException('Invalid catalog revision: $revision');
    }

    final classes = _definitions(decoded, 'classDesigns', (row, name) {
      final base = HunterClass.values.asNameMap()[row['base']];
      if (base == null || base == HunterClass.novice) {
        throw const FormatException('Invalid class base.');
      }
      return ClassDesign(name, base,
          _optInt(row['unlockLevel'], 10, 200, 'unlockLevel') ?? 10,
          _optInt(row['attackPct'], 0, 100, 'attackPct') ?? 0);
    });
    final sets = _definitions(decoded, 'gearSets', (row, name) => GearSet(
      name, _optInt(row['pieces'], 2, 6, 'pieces') ?? 2,
      _optInt(row['defensePct'], 0, 100, 'defensePct') ?? 0,
    ));
    final gear = _definitions(decoded, 'gearDesigns', (row, name) {
      final slot = EquipmentSlot.values.asNameMap()[row['slot']];
      final rarity = ItemRarity.values.asNameMap()[row['rarity']];
      final set = row['setId'];
      if (slot == null || rarity == null || rarity.index < ItemRarity.epic.index ||
          (set != null && !sets.containsKey(set))) {
        throw const FormatException('Check the item slot, rarity and set.');
      }
      return GearDesign(name, rarity, slot, set as String?);
    });

    final gates = <GateRank, GateCatalogOverride>{};
    final rawGates = decoded['gates'];
    if (rawGates is Map<String, dynamic>) {
      for (final entry in rawGates.entries) {
        final rank = _parseGateRank(entry.key);
        if (rank == null || entry.value is! Map<String, dynamic>) continue;
        final m = entry.value as Map<String, dynamic>;
        final unlockLevel = _optInt(m['unlockLevel'], 0, 200, 'gates.${entry.key}.unlockLevel');
        final prevClears = _optInt(m['prevClears'], 0, 1000, 'gates.${entry.key}.prevClears');
        final waves = _optInt(m['waves'], 1, 20, 'gates.${entry.key}.waves');
        gates[rank] = GateCatalogOverride(
          unlockLevel: unlockLevel,
          prevClears: prevClears,
          waves: waves,
        );
      }
    }

    final enemies = <String, EnemyCatalogOverride>{};
    final rawEnemies = decoded['enemies'];
    if (rawEnemies is Map<String, dynamic>) {
      for (final entry in rawEnemies.entries) {
        if (entry.value is! Map<String, dynamic>) continue;
        final m = entry.value as Map<String, dynamic>;
        final hp = _optDouble(m['baseHp'], 1, 1e7, 'enemies.${entry.key}.baseHp');
        final dmg = _optDouble(m['baseDmg'], 0, 1e6, 'enemies.${entry.key}.baseDmg');
        final speed = _optDouble(m['speed'], 0.1, 25, 'enemies.${entry.key}.speed');
        enemies[entry.key] = EnemyCatalogOverride(
          baseHp: hp,
          baseDmg: dmg,
          speed: speed,
        );
      }
    }

    final dropOdds = <GateRank, Map<ItemRarity, double>>{};
    final rawOdds = decoded['dropOdds'];
    if (decoded.containsKey('dropOdds') && rawOdds is! Map<String, dynamic>) {
      throw const FormatException('Expected an object for dropOdds.');
    }
    if (rawOdds is Map<String, dynamic>) {
      for (final entry in rawOdds.entries) {
        final rank = _parseGateRank(entry.key);
        if (rank == null) continue;
        if (entry.value is! Map<String, dynamic>) {
          throw FormatException('Expected an object for dropOdds.${entry.key}.');
        }
        final m = entry.value as Map<String, dynamic>;
        final row = <ItemRarity, double>{};
        var sumPct = 0.0;
        for (final rarity in ItemRarity.values) {
          final v = m[rarity.name];
          if (v is! num || !v.isFinite || v < 0 || v > 100) {
            throw FormatException('Invalid dropOdds.${entry.key}.${rarity.name}: $v');
          }
          sumPct += v.toDouble();
          row[rarity] = v.toDouble() / 100.0;
        }
        if ((sumPct - 100.0).abs() > 0.05) {
          throw FormatException(
            'dropOdds.${entry.key} must sum to 100% (got ${sumPct.toStringAsFixed(2)}%).',
          );
        }
        dropOdds[rank] = Map.unmodifiable(row);
      }
    }

    final forge = <ItemRarity, ForgeCostOverride>{};
    final rawForge = decoded['forge'];
    if (rawForge is Map<String, dynamic>) {
      for (final entry in rawForge.entries) {
        final rarity = _parseRarity(entry.key);
        if (rarity == null || entry.value is! Map<String, dynamic>) continue;
        final m = entry.value as Map<String, dynamic>;
        final slot = EquipmentSlot.values.asNameMap()[m['slot']];
        if (m['slot'] != null && slot == null) {
          throw FormatException('Unknown forge slot: ${m['slot']}');
        }
        forge[rarity] = ForgeCostOverride(
          slot: slot,
          qualityPct: _optInt(m['qualityPct'], 80, 120, 'forge.${entry.key}.qualityPct'),
          shards: _optInt(m['shards'], 0, 1000000, 'forge.${entry.key}.shards'),
          gold: _optInt(m['gold'], 0, 100000000, 'forge.${entry.key}.gold'),
        );
      }
    }

    final skills = <String, SkillCatalogOverride>{};
    final rawSkills = decoded['skills'];
    if (rawSkills is Map<String, dynamic>) {
      for (final entry in rawSkills.entries) {
        if (entry.value is! Map<String, dynamic>) continue;
        final m = entry.value as Map<String, dynamic>;
        final caps = <HunterClass, int>{};
        final rawCaps = m['classCaps'] ?? <String, dynamic>{};
        if (rawCaps is! Map<String, dynamic>) {
          throw FormatException('Invalid class caps for ${entry.key}');
        }
        for (final cap in rawCaps.entries) {
          final hunter = HunterClass.values.asNameMap()[cap.key];
          final value = _optInt(cap.value, 1, SkillCatalogOverride.maxSupportedRank,
              'skills.${entry.key}.classCaps.${cap.key}');
          if (hunter == null || value == null) throw FormatException('Invalid class: ${cap.key}');
          caps[hunter] = value;
        }
        final node = SkillNode.values.asNameMap()[entry.key];
        final parent = SkillNode.values.asNameMap()[m['requiresNode']];
        if ((m['requiresNode'] != null && (parent == null || node == null || parent.index >= node.index)) ||
            (caps.isNotEmpty && node == null)) {
          throw FormatException('Invalid skill tree entry: ${entry.key}');
        }
        skills[entry.key] = SkillCatalogOverride(
          classCaps: Map.unmodifiable(caps),
          requiresNode: parent,
          maxRank: _optInt(
            m['maxRank'],
            1,
            SkillCatalogOverride.maxSupportedRank,
            'skills.${entry.key}.maxRank',
          ),
          perRankPct: _optDouble(m['perRankPct'], 0, 200, 'skills.${entry.key}.perRankPct'),
        );
      }
    }

    return GameCatalog(
      schemaVersion: schemaVersion,
      revision: revision,
      classes: classes,
      sets: sets,
      gear: gear,
      gates: Map.unmodifiable(gates),
      enemies: Map.unmodifiable(enemies),
      dropOdds: Map.unmodifiable(dropOdds),
      forge: Map.unmodifiable(forge),
      keyPackCost: _optInt(decoded['keyPackCost'], 1, 1000000, 'keyPackCost'),
      skills: Map.unmodifiable(skills),
    );
  }

  static Map<String, T> _definitions<T>(
    Map<String, dynamic> data, String key,
    T Function(Map<String, dynamic>, CatalogName) parse,
  ) {
    final rows = data[key] ?? <String, dynamic>{};
    if (rows is! Map<String, dynamic> || rows.length > 32) {
      throw FormatException('Invalid definitions: $key');
    }
    final result = <String, T>{};
    for (final entry in rows.entries) {
      final row = entry.value;
      if (row is! Map<String, dynamic> || entry.key == 'constructor' ||
          !RegExp(r'^[a-z][a-z0-9_]{0,39}$').hasMatch(entry.key)) {
        throw FormatException('Invalid $key ID: ${entry.key}');
      }
      String label(String field) {
        final value = row[field];
        if (value is! String || value.trim().isEmpty || value.length > 32) {
          throw FormatException('Invalid $key.${entry.key}.$field');
        }
        return value.trim();
      }
      result[entry.key] = parse(row, CatalogName(label('en'), label('ar')));
    }
    return Map.unmodifiable(result);
  }

  static int? _optInt(Object? raw, int min, int max, String field) {
    if (raw == null) return null;
    if (raw is! int || raw < min || raw > max) {
      throw FormatException('Invalid int for $field: $raw');
    }
    return raw;
  }

  static double? _optDouble(Object? raw, double min, double max, String field) {
    if (raw == null) return null;
    if (raw is! num || !raw.isFinite || raw < min || raw > max) {
      throw FormatException('Invalid number for $field: $raw');
    }
    return raw.toDouble();
  }
}
