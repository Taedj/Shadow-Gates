import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../core/models/world.dart';
import '../core/models/world_content.dart';
import '../core/models/world_map.dart';
import '../core/models/world_object.dart';
import 'iso_projection.dart';

class OverworldRenderer {
  final _paint = Paint();

  void paintGround(
    Canvas canvas,
    Size size,
    IsoProjection projection,
    String? activeRegionId, {
    WorldMap? map,
  }) {
    final viewport = Offset.zero & size;
    _paint.color = const Color(0xFFFFFFFF);
    _paint.shader = const RadialGradient(
      colors: [Color(0xFF252D38), Color(0xFF0B1220)],
    ).createShader(viewport);
    canvas.drawRect(viewport, _paint);
    _paint.shader = null;

    final region = map ?? worldMaps[activeRegionId];
    if (region == null) return;
    final ground = _groundRect(projection, region.bounds);
    final visible = ground.intersect(viewport);
    if (visible.isEmpty) return;
    canvas.drawRect(
      ground.shift(const Offset(0, 10)),
      _paint..color = const Color(0xFF131721),
    );
    final content = WorldCatalog.kInitialWorldContent[region.id];
    final city = content?.groundPaletteId == 'slate_cobblestone';
    final (light, dark, lines, road) = city
        ? (
            const Color(0xFF3D4959),
            const Color(0xFF232C39),
            const Color(0x4077879D),
            const Color(0xFF50505D),
          )
        : (
            const Color(0xFF35463B),
            const Color(0xFF25342D),
            const Color(0x30778964),
            const Color(0xFF555342),
          );
    // Clip tile detail to the visible part of each region.
    _paint.color = const Color(0xFFFFFFFF);
    _paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [light, dark],
    ).createShader(ground);
    canvas.drawRect(visible, _paint);
    _paint.shader = null;
    final step = projection.scale * 2;
    final verticalStep = step * IsoProjection.ySquash;
    _paint.color = lines;
    for (
      var x = ground.left + ((visible.left - ground.left) / step).ceil() * step;
      x < visible.right;
      x += step
    ) {
      canvas.drawLine(
        Offset(x, visible.top),
        Offset(x, visible.bottom),
        _paint,
      );
    }
    for (
      var y =
          ground.top +
          ((visible.top - ground.top) / verticalStep).ceil() * verticalStep;
      y < visible.bottom;
      y += verticalStep
    ) {
      canvas.drawLine(
        Offset(visible.left, y),
        Offset(visible.right, y),
        _paint,
      );
    }

    final roadPaint = Paint()
      ..color = road
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = projection.scale * 2.7;
    for (final points in region.paths) {
      final start = projection.project(points.first.x, points.first.y);
      final path = Path()..moveTo(start.dx, start.dy);
      for (final point in points.skip(1)) {
        final screen = projection.project(point.x, point.y);
        path.lineTo(screen.dx, screen.dy);
      }
      canvas.drawPath(path, roadPaint);
    }
    if (city) {
      final fountain = region.paths.first.last;
      final plaza = Rect.fromCenter(
        center: projection.project(fountain.x, fountain.y),
        width: projection.scale * 9,
        height: projection.scale * 9 * IsoProjection.ySquash,
      );
      if (plaza.overlaps(visible)) {
        canvas.drawOval(plaza, _paint..color = const Color(0xFF535867));
      }
      _paintCityEdges(canvas, ground, viewport, projection.scale);
    }
  }

  void _paintCityEdges(Canvas canvas, Rect city, Rect viewport, double scale) {
    for (final edge in [city.left, city.right]) {
      final mist = Rect.fromLTRB(
        edge - scale,
        city.top,
        edge + scale,
        city.bottom,
      );
      if (!mist.overlaps(viewport)) continue;
      _paint.color = const Color(0xFFFFFFFF);
      _paint.shader = const LinearGradient(
        colors: [Color(0x00798DA9), Color(0x66798DA9), Color(0x00798DA9)],
      ).createShader(mist);
      canvas.drawRect(mist, _paint);
      _paint.shader = null;
    }
  }

  Rect _groundRect(IsoProjection projection, RegionBounds bounds) =>
      Rect.fromPoints(
        projection.project(bounds.minX, bounds.minY),
        projection.project(bounds.maxX, bounds.maxY),
      );

  /// Uses the ground footprint and projected height to keep tall props that
  /// extend into view even when their base is off-screen.
  Iterable<WorldObject> visibleProps(
    Size size,
    IsoProjection projection,
    String? activeRegionId, {
    List<WorldObject>? objects,
  }) sync* {
    final viewport = (Offset.zero & size).inflate(24);
    final props =
        objects ?? WorldCatalog.kInitialWorldContent[activeRegionId]?.objects;
    if (props == null) return;
    for (final prop in props) {
      if (prop.kind == WorldObjectKind.road) continue;
      final base = projection.project(prop.x, prop.y);
      final top = projection.project(prop.x, prop.y, prop.height * prop.scale);
      final radius = prop.radius * prop.scale * projection.scale;
      final depth = radius * IsoProjection.ySquash;
      final bounds = Rect.fromLTRB(
        base.dx - radius,
        top.dy - depth,
        base.dx + radius,
        base.dy + depth,
      );
      if (bounds.overlaps(viewport)) yield prop;
    }
  }

  void paintProp(Canvas canvas, IsoProjection projection, WorldObject prop) {
    final base = projection.project(prop.x, prop.y);
    final top = projection.project(prop.x, prop.y, prop.height * prop.scale);
    final radius = prop.radius * prop.scale * projection.scale;
    final depth = radius * IsoProjection.ySquash;
    final shadow = Rect.fromCenter(
      center: base,
      width: radius * 2,
      height: depth * 1.25,
    );
    canvas.drawOval(shadow, _paint..color = const Color(0x66080912));

    switch (prop.kind) {
      case WorldObjectKind.building:
        if (prop.variant == 'stone_fountain') {
          canvas.drawOval(
            shadow.shift(Offset(0, (top.dy - base.dy) * 0.3)),
            _paint..color = const Color(0xFF7A8296),
          );
          canvas.drawOval(
            shadow
                .deflate(depth * 0.16)
                .shift(Offset(0, (top.dy - base.dy) * 0.3)),
            _paint..color = const Color(0xFF406D83),
          );
          break;
        }
        final front = Rect.fromLTRB(
          base.dx - radius,
          top.dy + depth * 0.35,
          base.dx + radius,
          base.dy,
        );
        canvas.drawRect(front, _paint..color = const Color(0xFF394252));
        canvas.drawPath(
          Path()
            ..moveTo(base.dx - radius, front.top)
            ..lineTo(base.dx, top.dy - depth * 0.35)
            ..lineTo(base.dx + radius, front.top)
            ..close(),
          _paint..color = const Color(0xFF66718A),
        );
        canvas.drawRect(
          Rect.fromLTRB(
            base.dx - radius * 0.18,
            front.top + front.height * 0.48,
            base.dx + radius * 0.18,
            front.bottom,
          ),
          _paint..color = const Color(0xFFB39A70),
        );
      case WorldObjectKind.tree:
        canvas.drawRect(
          Rect.fromLTRB(
            base.dx - radius * 0.12,
            top.dy + depth * 0.45,
            base.dx + radius * 0.12,
            base.dy,
          ),
          _paint..color = const Color(0xFF46392F),
        );
        if (prop.variant == 'pine') {
          canvas.drawPath(
            Path()
              ..moveTo(top.dx, top.dy)
              ..lineTo(top.dx + radius, top.dy + depth * 1.75)
              ..lineTo(top.dx - radius, top.dy + depth * 1.75)
              ..close(),
            _paint..color = const Color(0xFF324F46),
          );
        } else {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(top.dx, top.dy + depth * 0.6),
              width: radius * 2,
              height: depth * 1.25,
            ),
            _paint..color = const Color(0xFF46644D),
          );
        }
      case WorldObjectKind.rock:
        canvas.drawPath(
          Path()
            ..moveTo(base.dx - radius, base.dy)
            ..lineTo(top.dx - radius * 0.5, top.dy + depth * 0.35)
            ..lineTo(top.dx + radius * 0.25, top.dy)
            ..lineTo(base.dx + radius, base.dy - depth * 0.25)
            ..close(),
          _paint..color = const Color(0xFF65716D),
        );
      case WorldObjectKind.gateArch:
        final post = radius * 0.3;
        final left = base.dx - radius;
        final right = base.dx + radius;
        final lintel = top.dy + depth * 0.32;
        _paint.color = const Color(0xFF737C8C);
        canvas.drawRect(
          Rect.fromLTRB(left, top.dy, left + post, base.dy),
          _paint,
        );
        canvas.drawRect(
          Rect.fromLTRB(right - post, top.dy, right, base.dy),
          _paint,
        );
        canvas.drawRect(Rect.fromLTRB(left, top.dy, right, lintel), _paint);
        final center = Offset(base.dx, (top.dy + lintel) / 2);
        canvas.drawCircle(
          center,
          post * 0.45,
          _paint..color = const Color(0xFF0A2331),
        );
        canvas.drawCircle(
          center,
          post * 0.26,
          _paint..color = const Color(0xFF73E8F5),
        );
      case WorldObjectKind.banner:
        canvas.drawRect(
          Rect.fromLTRB(top.dx - 1, top.dy, base.dx + 1, base.dy),
          _paint..color = const Color(0xFF7F6D51),
        );
        canvas.drawRect(
          Rect.fromLTRB(
            top.dx,
            top.dy,
            top.dx + radius,
            math.min(base.dy, top.dy + radius),
          ),
          _paint..color = const Color(0xFFAE8758),
        );
      case WorldObjectKind.road:
        break;
    }
  }
}

class WorldDrawable {
  const WorldDrawable(this.sortY, this.draw, {this.id = '', this.priority = 0});

  final double sortY;
  final VoidCallback draw;
  final String id;
  final int priority;

  static int compareDepth(WorldDrawable a, WorldDrawable b) {
    final depth = a.sortY.compareTo(b.sortY);
    if (depth != 0) return depth;
    final kind = a.priority.compareTo(b.priority);
    return kind == 0 ? a.id.compareTo(b.id) : kind;
  }
}
