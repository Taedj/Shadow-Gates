/// Confirmed combat & world events consumed by presentation layers (VFX, SFX,
/// camera shake, haptics). Inspired by GameFactory-3A's `game-feel` contract:
/// attempted actions never masquerade as confirmed impacts.
enum CombatEventKind {
  swingAttempt,
  confirmedHit,
  critHit,
  shadowHit,
  playerHurt,
  bossPhaseShift,
  ariseSuccess,
  ariseFail,
  gateOpened,
  entityDefeated,
}

class CombatEvent {
  const CombatEvent({
    required this.seq,
    required this.kind,
    required this.worldX,
    required this.worldY,
    this.magnitude = 1.0,
    this.tag = '',
  });

  final int seq;
  final CombatEventKind kind;
  final double worldX;
  final double worldY;
  final double magnitude;
  final String tag;

  bool get isConfirmedImpact => switch (kind) {
        CombatEventKind.confirmedHit ||
        CombatEventKind.critHit ||
        CombatEventKind.shadowHit ||
        CombatEventKind.playerHurt ||
        CombatEventKind.bossPhaseShift ||
        CombatEventKind.entityDefeated =>
          true,
        _ => false,
      };
}

/// Bounded ring-buffer event log with monotonic sequence numbers so audio,
/// camera, and VFX consumers never replay stale events or grow memory unbounded.
class CombatEventLog {
  CombatEventLog({this.capacity = 64}) : assert(capacity > 0);

  final int capacity;
  final List<CombatEvent> _events = [];
  int _nextSeq = 1;

  List<CombatEvent> get events => List.unmodifiable(_events);
  int get latestSeq => _nextSeq - 1;

  CombatEvent emit(
    CombatEventKind kind, {
    double worldX = 0,
    double worldY = 0,
    double magnitude = 1.0,
    String tag = '',
  }) {
    final event = CombatEvent(
      seq: _nextSeq++,
      kind: kind,
      worldX: worldX,
      worldY: worldY,
      magnitude: magnitude.isFinite ? magnitude.clamp(0.0, 4.0) : 1.0,
      tag: tag,
    );
    _events.add(event);
    if (_events.length > capacity) {
      _events.removeRange(0, _events.length - capacity);
    }
    return event;
  }

  List<CombatEvent> since(int lastSeenSeq) =>
      _events.where((e) => e.seq > lastSeenSeq).toList(growable: false);

  void clear() => _events.clear();
}
