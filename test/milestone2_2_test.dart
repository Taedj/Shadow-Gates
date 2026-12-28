import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/ui/sg_joystick.dart';

void main() {
  test('joystick center dead zone returns zero', () {
    final out = normalizeJoystick(Offset.zero, 48, 8);
    expect(out.dx, 0);
    expect(out.dy, 0);
  });

  test('joystick right direction', () {
    final out = normalizeJoystick(const Offset(48, 0), 48, 8);
    expect(out.dx, closeTo(1.0, 0.01));
    expect(out.dy, closeTo(0.0, 0.01));
  });

  test('joystick diagonal normalized', () {
    final out = normalizeJoystick(const Offset(48, 48), 48, 8);
    final len = (out.dx * out.dx + out.dy * out.dy);
    expect(len, closeTo(1.0, 0.05));
  });

  test('dragging beyond the ring preserves the original bearing', () {
    final out = normalizeJoystick(const Offset(96, 48), 48, 8);
    expect(out.dx / out.dy, closeTo(2, 1e-6));
    expect(out.dx * out.dx + out.dy * out.dy, closeTo(1, 1e-6));
    expect(normalizeJoystick(Offset.zero, 48, 0).dx, 0);
  });

  test('joystick release via zero delta', () {
    final out = normalizeJoystick(Offset.zero, 48, 8);
    expect(out.dx, 0);
    expect(out.dy, 0);
  });

  testWidgets('joystick pointer down/move/up emits neutral on release', (tester) async {
    SgJoystickOutput? last;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 100,
            height: 100,
            child: SgJoystick(onChanged: (o) => last = o),
          ),
        ),
      ),
    ));
    final center = tester.getCenter(find.byType(SgJoystick));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    expect(last, isNotNull);
    await gesture.up();
    await tester.pump();
    expect(last!.dx, 0);
    expect(last!.dy, 0);
  });

  testWidgets('joystick different dimensions keep direction', (tester) async {
    SgJoystickOutput? last;
    for (final size in [const Size(60, 60), const Size(120, 80)]) {
      last = null;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: SgJoystick(onChanged: (o) => last = o),
            ),
          ),
        ),
      ));
      final center = tester.getCenter(find.byType(SgJoystick));
      final gesture = await tester.startGesture(center);
      await tester.pump();
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(last, isNotNull);
      expect(last!.dx, greaterThan(0));
      await gesture.up();
      await tester.pump();
    }
  });

  testWidgets('unrelated pointer cannot control active joystick', (tester) async {
    SgJoystickOutput? last;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 100,
            height: 100,
            child: SgJoystick(onChanged: (o) => last = o),
          ),
        ),
      ),
    ));
    final center = tester.getCenter(find.byType(SgJoystick));
    final g1 = await tester.startGesture(center);
    await tester.pump();
    final g2 = await tester.startGesture(center + const Offset(40, 0));
    await tester.pump();
    await g2.moveBy(const Offset(10, 0));
    await tester.pump();
    // g1 still owner; output should reflect g1 neutral (no movement sent by g1)
    // release g1
    await g1.up();
    await tester.pump();
    expect(last!.dx, 0);
    await g2.up();
    await tester.pump();
  });

  testWidgets('active release emits neutral once', (tester) async {
    final outputs = <SgJoystickOutput>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 100,
            height: 100,
            child: SgJoystick(onChanged: outputs.add),
          ),
        ),
      ),
    ));
    final center = tester.getCenter(find.byType(SgJoystick));
    final g = await tester.startGesture(center);
    await tester.pump();
    await g.up();
    await tester.pump();
    expect(outputs.last.dx, 0);
    expect(outputs.last.dy, 0);
  });
}


