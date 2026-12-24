import 'dart:ui';

/// 2.5D oblique projection: X spans horizontally, Y compresses for floor depth,
/// and Z lifts entities vertically off the ground plane.
class IsoProjection {
  const IsoProjection({
    required this.center,
    required this.scale,
    required this.cameraX,
    required this.cameraY,
  });

  final Offset center;
  final double scale;
  final double cameraX;
  final double cameraY;

  static const double ySquash = 0.66;

  Offset project(double x, double y, [double z = 0]) {
    final sx = center.dx + (x - cameraX) * scale;
    final sy = center.dy + (y - cameraY) * scale * ySquash - z * scale * 0.9;
    return Offset(sx, sy);
  }
}
