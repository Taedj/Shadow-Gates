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
        if (hunterClass != null) 'hunterClass': hunterClass!.name,
        if (itemId != null) 'itemId': itemId,
        if (slot != null) 'slot': slot!.name,
        if (auraSkin != null) 'auraSkin': auraSkin!.name,
        if (targetRarity != null) 'targetRarity': targetRarity!.name,
        if (questId != null) 'questId': questId,
        if (shadowId != null) 'shadowId': shadowId,
        if (achievementId != null) 'achievementId': achievementId,
        if (skillNode != null) 'skillNode': skillNode!.name,
        if (doorId != null) 'doorId': doorId,
        'ts': timestampMs,
      };
}

/// Transport abstraction: today uses [LocalLoopbackTransport]; later plug in
/// a WebSocketTransport pointing to an authoritative Dart server.
abstract class GameTransport {
  void send(GameCommand command);
}
