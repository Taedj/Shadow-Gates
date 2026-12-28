import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart' show Matrix4;

import '../core/models/world_object.dart';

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

  /// Artwork plane pitched about X, turned about Y, then rolled about Z.
  /// Depth is projected with the same slope as the map's ground plane.
  static Matrix4 propOrientation(WorldObject prop) {
    final radians = math.pi / 180;
    final x = prop.rotationX * radians;
    final y = prop.rotationY * radians;
    final z = prop.rotation * radians;
    final sinX = math.sin(x);
    final cosX = math.cos(x);
    final sinY = math.sin(y);
    final cosY = math.cos(y);
    final sinZ = math.sin(z);
    final cosZ = math.cos(z);
    const depth = ySquash / 0.9;
    final projectedX = -depth * sinY;
    final projectedY = cosX + depth * cosY * sinX;
    final shear = sinY * sinX;
    return Matrix4.identity()
      ..setEntry(0, 0, cosZ * cosY - sinZ * projectedX)
      ..setEntry(1, 0, sinZ * cosY + cosZ * projectedX)
      ..setEntry(0, 1, cosZ * shear - sinZ * projectedY)
      ..setEntry(1, 1, sinZ * shear + cosZ * projectedY);
  }

  Offset project(double x, double y, [double z = 0]) {
    final sx = center.dx + (x - cameraX) * scale;
    final sy = center.dy + (y - cameraY) * scale * ySquash - z * scale * 0.9;
    return Offset(sx, sy);
  }
}
