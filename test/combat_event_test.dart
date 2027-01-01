import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/combat_event.dart';

void main() {
  test('CombatEventLog distinguishes attempts from confirmed impacts and stays bounded', () {
    final log = CombatEventLog(capacity: 3);
    final e1 = log.emit(CombatEventKind.swingAttempt, worldX: 1, worldY: 2);
    final e2 = log.emit(CombatEventKind.confirmedHit, magnitude: 1.5, tag: 'slash');
    final e3 = log.emit(CombatEventKind.critHit, magnitude: double.nan);
    final e4 = log.emit(CombatEventKind.ariseSuccess);

    expect(e1.isConfirmedImpact, false);
    expect(e2.isConfirmedImpact, true);
    expect(e3.magnitude, 1.0); // non-finite clamped safely
    expect(log.events.length, 3); // oldest evicted
    expect(log.events.first.seq, e2.seq);
    expect(log.since(e2.seq).map((e) => e.seq), [e3.seq, e4.seq]);

    log.clear();
    expect(log.events, isEmpty);
  });
}
