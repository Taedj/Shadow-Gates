import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/camera/camera2d.dart';

void main() {
  test('camera follow converges', () {
    final c = Camera2D(followStrength: 10);
    c.setTarget(5, 5);
    for (int i = 0; i < 100; i++) { c.update(0.016); }
    expect(c.positionX, closeTo(5, 0.01));
    expect(c.positionY, closeTo(5, 0.01));
  });

  test('zoom clamping', () {
    final c = Camera2D(minZoom: 0.5, maxZoom: 2);
    c.setZoom(10);
    expect(c.zoom, 2);
    c.setZoom(0.1);
    expect(c.zoom, 0.5);
  });

  test('bounds clamping', () {
    final c = Camera2D(boundsMinX: -5, boundsMaxX: 5, boundsMinY: -5, boundsMaxY: 5);
    c.setTarget(100, 100);
    for (int i = 0; i < 100; i++) { c.update(0.016); }
    expect(c.positionX, 5);
    expect(c.positionY, 5);
  });

  test('idle stable', () {
    final c = Camera2D();
    c.setTarget(0, 0);
    final before = c.positionX;
    c.update(0.016);
    expect(c.positionX, closeTo(before, 0.001));
  });

  test('invalid dt ignored', () {
    final c = Camera2D();
    c.setTarget(5, 5);
    c.update(0);
    expect(c.positionX, 0);
    c.update(double.nan);
    expect(c.positionX, 0);
  });

  test('viewport-aware bounds', () {
    final c = Camera2D(boundsMinX: 0, boundsMaxX: 100, boundsMinY: 0, boundsMaxY: 100, viewportWidth: 20, viewportHeight: 20, zoom: 1, projectionScale: 10);
    c.setTarget(200, 200);
    for (int i = 0; i < 200; i++) { c.update(0.016); }
    final halfX = 20 / (2 * 10);
    final halfY = 20 / (2 * 10 * 0.66);
    expect(c.positionX, closeTo(100 - halfX, 0.01));
    expect(c.positionY, closeTo(100 - halfY, 0.01));
  });

  test('viewport larger than world centers', () {
    final c = Camera2D(boundsMinX: 0, boundsMaxX: 10, boundsMinY: 0, boundsMaxY: 10, viewportWidth: 100, viewportHeight: 100, zoom: 1, projectionScale: 100);
    c.setTarget(5, 5);
    for (int i = 0; i < 1000; i++) { c.update(0.016); }
    expect(c.positionX, closeTo(5, 0.001));
    expect(c.positionY, closeTo(5, 0.001));
  });

  test('non-finite scale safe', () {
    final c = Camera2D();
    expect(c.worldToScreenX(1, 0, double.nan).isFinite, true);
    expect(c.screenToWorldX(1, 0, 0).isFinite, true);
  });

  test('frame rate consistency', () {
    final a = Camera2D(followStrength: 5);
    final b = Camera2D(followStrength: 5);
    a.setTarget(10, 10);
    b.setTarget(10, 10);
    for (int i = 0; i < 10; i++) { a.update(0.1); }
    for (int i = 0; i < 100; i++) { b.update(0.01); }
    expect(a.positionX, closeTo(b.positionX, 0.05));
  });

  test('screen-pixel viewport bounds with projection scale', () {
    final c = Camera2D(
      boundsMinX: 0, boundsMaxX: 1000, boundsMinY: 0, boundsMaxY: 1000,
      viewportWidth: 800, viewportHeight: 600, zoom: 1, projectionScale: 100,
    );
    c.setTarget(5000, 5000);
    for (int i = 0; i < 200; i++) { c.update(0.016); }
    final halfX = 800 / (2 * 100);
    final halfY = 600 / (2 * 100 * 0.66);
    expect(c.positionX, closeTo(1000 - halfX, 0.01));
    expect(c.positionY, closeTo(1000 - halfY, 0.01));
  });

  test('isometric vertical viewport conversion', () {
    final c = Camera2D(
      boundsMinX: 0, boundsMaxX: 1000, boundsMinY: 0, boundsMaxY: 1000,
      viewportWidth: 800, viewportHeight: 600, zoom: 1, projectionScale: 100,
    );
    c.setTarget(5000, 0);
    for (int i = 0; i < 200; i++) { c.update(0.016); }
    final halfY = 600 / (2 * 100 * 0.66);
    expect(c.positionY, closeTo(0 + halfY, 0.01));
  });

  test('bounds all four edges', () {
    final c = Camera2D(boundsMinX: -100, boundsMaxX: 100, boundsMinY: -100, boundsMaxY: 100,
      viewportWidth: 20, viewportHeight: 20, zoom: 1, projectionScale: 100);
    c.setTarget(-1000, -1000);
    for (int i = 0; i < 200; i++) { c.update(0.016); }
    final halfX = 20 / (2 * 100);
    final halfY = 20 / (2 * 100 * 0.66);
    expect(c.positionX, closeTo(-100 + halfX, 0.01));
    expect(c.positionY, closeTo(-100 + halfY, 0.01));
  });

  test('reversed bounds normalized', () {
    final c = Camera2D(boundsMinX: 100, boundsMaxX: 0, boundsMinY: 100, boundsMaxY: 0,
      viewportWidth: 20, viewportHeight: 20, zoom: 1, projectionScale: 100);
    c.setTarget(0, 0);
    for (int i = 0; i < 200; i++) { c.update(0.016); }
    final halfX = 20 / (2 * 100);
    final halfY = 20 / (2 * 100 * 0.66);
    expect(c.positionX, closeTo(0 + halfX, 0.01));
    expect(c.positionY, closeTo(0 + halfY, 0.01));
  });

  test('invalid bounds ignored or clamped', () {
    final c = Camera2D(boundsMinX: double.nan, boundsMaxX: 100, boundsMinY: 0, boundsMaxY: 100);
    expect(c.boundsMinX, isNull);
  });

  test('non-finite initial position safe', () {
    final c = Camera2D(positionX: double.nan, positionY: double.infinity);
    expect(c.positionX, 0);
    expect(c.positionY, 0);
  });

  test('non-finite target safe', () {
    final c = Camera2D();
    c.setTarget(double.nan, double.infinity);
    expect(c.targetX, 0);
    expect(c.targetY, 0);
  });

  test('invalid viewport dimensions ignored', () {
    final c = Camera2D(viewportWidth: double.nan, viewportHeight: double.infinity);
    expect(c.viewportWidth, isNull);
    expect(c.viewportHeight, isNull);
  });

  test('invalid zoom configuration safe', () {
    final c = Camera2D(minZoom: 0, maxZoom: 0, zoom: 1);
    expect(c.minZoom, 0.5);
    expect(c.maxZoom, 0.5);
    expect(c.zoom, 0.5);
  });

  test('non-zero Z inverse limitation', () {
    final c = Camera2D();
    c.setTarget(0, 0);
    for (int i = 0; i < 100; i++) { c.update(0.016); }
    final sy = c.worldToScreenY(0, 5, 0, 30);
    final wy = c.screenToWorldY(sy, 0, 30);
    expect(wy, isNot(closeTo(0, 0.001))); // inverse assumes z=0 and does not recover original Z lift
  });

  test('zoom anchoring keeps world point fixed', () {
    final c = Camera2D(projectionScale: 100);
    c.setTarget(0, 0);
    for (int i = 0; i < 100; i++) { c.update(0.016); }
    final anchorX = 100.0;
    final anchorY = 100.0;
    final worldBeforeX = c.screenToWorldX(anchorX, 0, 100);
    final worldBeforeY = c.screenToWorldY(anchorY, 0, 100);
    c.zoomAnchoredToScreen(2.0, anchorX, anchorY);
    final worldAfterX = c.screenToWorldX(anchorX, 0, 100);
    final worldAfterY = c.screenToWorldY(anchorY, 0, 100);
    expect(worldAfterX, closeTo(worldBeforeX, 0.01));
    expect(worldAfterY, closeTo(worldBeforeY, 0.01));
  });

  test('zoom anchor invalid anchors leave state unchanged', () {
    final c = Camera2D(projectionScale: 100);
    c.setTarget(0, 0);
    for (int i = 0; i < 100; i++) { c.update(0.016); }
    final beforeX = c.positionX;
    final beforeY = c.positionY;
    final beforeZoom = c.zoom;
    c.zoomAnchoredToScreen(2.0, double.nan, 100);
    c.zoomAnchoredToScreen(2.0, 100, double.nan);
    c.zoomAnchoredToScreen(2.0, double.infinity, 100);
    c.zoomAnchoredToScreen(2.0, 100, double.infinity);
    expect(c.positionX, beforeX);
    expect(c.positionY, beforeY);
    expect(c.zoom, beforeZoom);
    expect(c.positionX.isFinite, true);
    expect(c.positionY.isFinite, true);
  });

  test('zoom anchor off-center valid', () {
    final c = Camera2D(projectionScale: 100);
    c.setTarget(0, 0);
    for (int i = 0; i < 100; i++) { c.update(0.016); }
    final anchorX = 300.0;
    final anchorY = 50.0;
    c.zoomAnchoredToScreen(1.5, anchorX, anchorY);
    expect(c.positionX.isFinite, true);
    expect(c.positionY.isFinite, true);
    expect(c.zoom, closeTo(1.5, 0.001));
  });
}


