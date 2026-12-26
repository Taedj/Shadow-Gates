import 'dart:math' as math;

/// 2D camera with isometric projection conventions.
///
/// Projection convention (matches `IsoProjection`):
///   sx = centerX + (worldX - camX) * scale * zoom
///   sy = centerY + (worldY - camY) * scale * zoom * ySquash - z * scale * zoom * 0.9
///
/// `scale` is world->screen pixels per world unit. `zoom` multiplies it.
/// `viewportWidth/Height` are SCREEN PIXELS.
class Camera2D {
  Camera2D({
    double positionX = 0,
    double positionY = 0,
    double zoom = 1.0,
    double minZoom = 0.5,
    double maxZoom = 3.0,
    double followStrength = 8.0,
    double lookAhead = 0.0,
    double projectionScale = 30,
    double? boundsMinX,
    double? boundsMinY,
    double? boundsMaxX,
    double? boundsMaxY,
    double? viewportWidth,
    double? viewportHeight,
  })  : positionX = _finiteOr(positionX, 0),
        positionY = _finiteOr(positionY, 0),
        zoom = _clampZoom(zoom, minZoom, maxZoom),
        minZoom = minZoom.isFinite && minZoom > 0 ? minZoom : 0.5,
        maxZoom = maxZoom.isFinite && maxZoom >= (minZoom.isFinite && minZoom > 0 ? minZoom : 0.5)
            ? maxZoom
            : (minZoom.isFinite && minZoom > 0 ? minZoom : 0.5),
        followStrength = followStrength.isFinite && followStrength >= 0 ? followStrength : 0,
        lookAhead = lookAhead.isFinite ? lookAhead : 0,
        projectionScale = projectionScale.isFinite && projectionScale != 0 ? projectionScale : 30,
        boundsMinX = _finiteOrNull(boundsMinX),
        boundsMinY = _finiteOrNull(boundsMinY),
        boundsMaxX = _finiteOrNull(boundsMaxX),
        boundsMaxY = _finiteOrNull(boundsMaxY),
        viewportWidth = _finiteOrNull(viewportWidth),
        viewportHeight = _finiteOrNull(viewportHeight) {
    _clampBounds();
  }

  double positionX;
  double positionY;
  double zoom;
  final double minZoom;
  final double maxZoom;
  final double followStrength;
  final double lookAhead;
  double projectionScale;
  double? boundsMinX;
  double? boundsMinY;
  double? boundsMaxX;
  double? boundsMaxY;
  double? viewportWidth;
  double? viewportHeight;

  double targetX = 0;
  double targetY = 0;

  static double _finiteOr(double v, double fallback) => v.isFinite ? v : fallback;
  static double? _finiteOrNull(double? v) => (v != null && v.isFinite) ? v : null;

  static double _clampZoom(double z, double minZ, double maxZ) {
    final mn = (minZ.isFinite && minZ > 0) ? minZ : 0.5;
    final mx = (maxZ.isFinite && maxZ >= mn) ? maxZ : mn;
    if (!z.isFinite) return 1.0.clamp(mn, mx);
    return z.clamp(mn, mx);
  }

  void setTarget(double x, double y, {double vx = 0, double vy = 0}) {
    final tx = x.isFinite ? x : 0.0;
    final ty = y.isFinite ? y : 0.0;
    final vvx = vx.isFinite ? vx : 0.0;
    final vvy = vy.isFinite ? vy : 0.0;
    targetX = tx + vvx * lookAhead;
    targetY = ty + vvy * lookAhead;
  }

  void update(double dt) {
    if (!dt.isFinite || dt <= 0) return;
    final k = 1 - math.exp(-followStrength * dt);
    positionX += (targetX - positionX) * k;
    positionY += (targetY - positionY) * k;
    _clampBounds();
  }

  /// Visible ground-plane half-extents in world units from SCREEN-PIXEL viewport.
  /// Horizontal: width / (scale*zoom). Vertical uses ySquash.
  (double, double) _visibleHalfExtents() {
    final scale = projectionScale.isFinite && projectionScale != 0 ? projectionScale : 30;
    final z = zoom.isFinite && zoom != 0 ? zoom : 1;
    final halfX = (viewportWidth ?? 0) / (2 * scale * z);
    final halfY = (viewportHeight ?? 0) / (2 * scale * z * 0.66);
    return (halfX, halfY);
  }

  void _clampBounds() {
    double? minX = boundsMinX;
    double? maxX = boundsMaxX;
    double? minY = boundsMinY;
    double? maxY = boundsMaxY;
    if (minX != null && maxX != null && minX > maxX) { final t = minX; minX = maxX; maxX = t; }
    if (minY != null && maxY != null && minY > maxY) { final t = minY; minY = maxY; maxY = t; }

    final (halfX, halfY) = _visibleHalfExtents();
    if (minX != null && maxX != null) {
      if (halfX <= 0) {
        positionX = positionX.clamp(minX, maxX);
      } else {
        final worldW = maxX - minX;
        if (worldW <= 2 * halfX) {
          positionX = (minX + maxX) / 2;
        } else {
          positionX = positionX.clamp(minX + halfX, maxX - halfX);
        }
      }
    }
    if (minY != null && maxY != null) {
      if (halfY <= 0) {
        positionY = positionY.clamp(minY, maxY);
      } else {
        final worldH = maxY - minY;
        if (worldH <= 2 * halfY) {
          positionY = (minY + maxY) / 2;
        } else {
          positionY = positionY.clamp(minY + halfY, maxY - halfY);
        }
      }
    }
  }

  void setZoom(double z) {
    zoom = _clampZoom(z, minZoom, maxZoom);
    _clampBounds();
  }

  /// Update the screen-pixel viewport without resetting camera position or zoom.
  /// Non-finite or non-positive values are ignored (current values retained).
  /// After applying, the camera position is re-clamped to the current bounds.
  void setViewport(double width, double height) {
    if (!width.isFinite || width <= 0) return;
    if (!height.isFinite || height <= 0) return;
    viewportWidth = width;
    viewportHeight = height;
    _clampBounds();
  }

  /// Update camera bounds. Each edge is optional; omitted edges are unchanged.
  /// Non-finite edges are cleared (treated as null). Reversed edges are
  /// normalized during clamping. After applying, the camera position is
  /// re-clamped to the new bounds.
  void setBounds({
    double? minX,
    double? minY,
    double? maxX,
    double? maxY,
  }) {
    if (minX != null) boundsMinX = _finiteOrNull(minX);
    if (minY != null) boundsMinY = _finiteOrNull(minY);
    if (maxX != null) boundsMaxX = _finiteOrNull(maxX);
    if (maxY != null) boundsMaxY = _finiteOrNull(maxY);
    _clampBounds();
  }

  /// Update the world->screen pixels-per-unit projection scale.
  /// Non-finite or zero values are ignored (current scale retained).
  /// Does not reset camera position or zoom.
  void setProjectionScale(double scale) {
    if (!scale.isFinite || scale == 0) return;
    projectionScale = scale;
    _clampBounds();
  }

  /// Instantly move the camera to a world position, clamped by current bounds.
  /// Non-finite coordinates are ignored (position unchanged).
  /// Also updates the follow target so the camera remains at the snapped point.
  void snapTo(double x, double y) {
    if (!x.isFinite || !y.isFinite) return;
    positionX = x;
    positionY = y;
    targetX = x;
    targetY = y;
    _clampBounds();
  }

  /// Zoom while keeping a world point at a SCREEN anchor fixed.
  /// [anchorScreenX/Y] is the screen pixel that should remain fixed.
  void zoomAnchoredToScreen(double newZoom, double anchorScreenX, double anchorScreenY) {
    if (!anchorScreenX.isFinite || !anchorScreenY.isFinite) return;
    final targetZoom = _clampZoom(newZoom, minZoom, maxZoom);
    if (!targetZoom.isFinite || targetZoom == zoom) return;
    final double s = projectionScale.isFinite && projectionScale != 0 ? projectionScale : 30;
    final double worldX = screenToWorldX(anchorScreenX, 0.0, s);
    final double worldY = screenToWorldY(anchorScreenY, 0.0, s);
    zoom = targetZoom;
    final double posX = worldX - anchorScreenX / (s * zoom);
    final double posY = worldY - anchorScreenY / (s * zoom * 0.66);
    positionX = posX;
    positionY = posY;
    _clampBounds();
  }

  static const double ySquash = 0.66;

  double worldToScreenX(double worldX, double centerX, double scale) {
    final s = scale.isFinite && scale != 0 ? scale : 1.0;
    return centerX + (worldX - positionX) * s * zoom;
  }

  double worldToScreenY(double worldY, double worldZ, double centerY, double scale) {
    final s = scale.isFinite && scale != 0 ? scale : 1.0;
    return centerY + (worldY - positionY) * s * zoom * ySquash - worldZ * s * zoom * 0.9;
  }

  double screenToWorldX(double sx, double centerX, double scale) {
    final s = scale.isFinite && scale != 0 ? scale : 1.0;
    final denom = s * zoom;
    if (denom == 0) return positionX;
    return positionX + (sx - centerX) / denom;
  }

  /// Inverse Y assumes ground-plane z = 0. Non-zero Z is not invertible here.
  double screenToWorldY(double sy, double centerY, double scale) {
    final s = scale.isFinite && scale != 0 ? scale : 1.0;
    final denom = s * zoom * ySquash;
    if (denom == 0) return positionY;
    return positionY + (sy - centerY) / denom;
  }
}
