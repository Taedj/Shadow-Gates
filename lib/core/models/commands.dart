import 'enums.dart';

/// Serializable command envelope so the exact same actions can later
/// be sent over WebSocket / Serverpod / Nakama for multiplayer.
enum CommandType {
  move,
  skill,
  arise,
  enterGate,
  returnHub,
  allocateStat,
  changeClass,
  equipItem,
  salvageItem,
  enhanceSlot,
  buyKeyPack,
  buyAuraSkin,
  equipAuraSkin,
  summonRelic,
  claimDailyBonus,
  craftGuaranteedGear,
  salvageByRarity,
  claimQuestReward,
  convertSilverToGold,
  claimDailyTrial,
  changeSubEvolution,
  evolveShadow,
  craftPotion,
  useHpPotion,
  useMpPotion,
  enterTowerFloor,
  claimAchievement,
  upgradeSkillNode,
  travelDoor,
  takeGuide,
  summonShadow,
  recallShadow,
  summonAllShadows,
  recallAllShadows,
  dismissShadow,
}

class GameCommand {
  const GameCommand({
    required this.type,
    this.playerId = 'local_hunter',
    this.dx = 0,
    this.dy = 0,
    this.skill,
    this.gateRank,
    this.statKey,
    this.hunterClass,
    this.designId,
    this.subEvolution,
    this.itemId,
    this.slot,
    this.auraSkin,
    this.targetRarity,
    this.questId,
    this.shadowId,
    this.achievementId,
    this.skillNode,
    this.doorId,
    this.isHpPotion = true,
    this.timestampMs = 0,
  });

  final CommandType type;
  final String playerId;
  final double dx;
  final double dy;
  final SkillId? skill;
  final GateRank? gateRank;
  final String? statKey;
  final HunterClass? hunterClass;
  final String? designId;
  final SubEvolution? subEvolution;
  final String? itemId;
  final EquipmentSlot? slot;
  final AuraSkin? auraSkin;
  final ItemRarity? targetRarity;
  final String? questId;
  final String? shadowId;
  final String? achievementId;
  final SkillNode? skillNode;
  final String? doorId;
  final bool isHpPotion;
  final int timestampMs;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'playerId': playerId,
        'dx': dx,
        'dy': dy,
        if (skill != null) 'skill': skill!.name,
        if (gateRank != null) 'gateRank': gateRank!.name,
        if (statKey != null) 'statKey': statKey,
        if (designId != null) 'designId': designId,
        if (hunterClass != null) 'hunterClass': hunterClass!.name,
        if (subEvolution != null) 'subEvolution': subEvolution!.name,
        if (itemId != null) 'itemId': itemId,
        if (slot != null) 'slot': slot!.name,
        if (auraSkin != null) 'auraSkin': auraSkin!.name,
        if (targetRarity != null) 'targetRarity': targetRarity!.name,
        if (questId != null) 'questId': questId,
        if (shadowId != null) 'shadowId': shadowId,
        if (achievementId != null) 'achievementId': achievementId,
        if (skillNode != null) 'skillNode': skillNode!.name,
        if (doorId != null) 'doorId': doorId,
        'isHpPotion': isHpPotion,
        'ts': timestampMs,
      };

  static T? _enumByName<T extends Enum>(List<T> values, Object? raw) {
    if (raw is! String) return null;
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return null;
  }

  factory GameCommand.fromJson(Map<String, dynamic> json) {
    final type = _enumByName(CommandType.values, json['type']);
    if (type == null) {
      throw FormatException('Unknown CommandType: ${json['type']}');
    }
    return GameCommand(
      type: type,
      playerId: json['playerId'] as String? ?? 'local_hunter',
      dx: (json['dx'] as num?)?.toDouble() ?? 0,
      dy: (json['dy'] as num?)?.toDouble() ?? 0,
      skill: _enumByName(SkillId.values, json['skill']),
      gateRank: _enumByName(GateRank.values, json['gateRank']),
      statKey: json['statKey'] as String?,
      designId: json['designId'] as String?,
      hunterClass: _enumByName(HunterClass.values, json['hunterClass']),
      subEvolution: _enumByName(SubEvolution.values, json['subEvolution']),
      itemId: json['itemId'] as String?,
      slot: _enumByName(EquipmentSlot.values, json['slot']),
      auraSkin: _enumByName(AuraSkin.values, json['auraSkin']),
      targetRarity: _enumByName(ItemRarity.values, json['targetRarity']),
      questId: json['questId'] as String?,
      shadowId: json['shadowId'] as String?,
      achievementId: json['achievementId'] as String?,
      skillNode: _enumByName(SkillNode.values, json['skillNode']),
      doorId: json['doorId'] as String?,
      isHpPotion: json['isHpPotion'] as bool? ?? true,
      timestampMs: (json['ts'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Transport abstraction: today uses [LocalLoopbackTransport]; later plug in
/// a WebSocketTransport pointing to an authoritative Dart server.
abstract class GameTransport {
  void send(GameCommand command);
}
