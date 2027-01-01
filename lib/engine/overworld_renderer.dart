import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../core/models/solid_zone.dart';
import '../core/models/world.dart';
import '../core/models/world_content.dart';
import '../core/models/world_map.dart';
import '../core/models/world_object.dart';
import 'iso_projection.dart';
import 'world_art_assets.dart';

class _PropChunk {
  final indices = <int>[];
  Rect? bounds;
}

class OverworldRenderer {
  final _paint = Paint();
  List<WorldObject>? _indexedProps;
  int _artRevision = -1;
  final _chunks = <(int, int), _PropChunk>{};

  // Patch lists are immutable. Store each prop once, growing its cell to
  // cover overhanging art so even very wide or tilted images cross seams.
  void _indexProps(List<WorldObject> props) {
    _chunks.clear();
    for (var i = 0; i < props.length; i++) {
      final prop = props[i];
      if (prop.kind == WorldObjectKind.road) continue;
      final cell = ((prop.x / 16).floor(), (prop.y / 16).floor());
      final chunk = _chunks.putIfAbsent(cell, _PropChunk.new);
      final radius = prop.radius * prop.scale;
      final depth = radius * IsoProjection.ySquash;
      final footprint = Rect.fromLTRB(
          -radius, -prop.height * prop.scale * 0.9 - depth, radius, depth);
      var image = _localImageRect(prop, 1) ?? footprint;
      if (prop.hasOrientation) {
        image = MatrixUtils.transformRect(IsoProjection.propOrientation(prop), image);
      }
      final bounds = footprint.expandToInclude(image)
          .shift(Offset(prop.x, prop.y * IsoProjection.ySquash));
      chunk.bounds = chunk.bounds?.expandToInclude(bounds) ?? bounds;
      chunk.indices.add(i);
    }
    _indexedProps = props;
    _artRevision = WorldArtAssets.geometryRevision;
  }

  Iterable<WorldObject> _candidates(
    List<WorldObject> props, IsoProjection projection, Rect viewport,
  ) {
    if (props.length < 32 || projection.scale <= 0) return props;
    if (!identical(props, _indexedProps) || _artRevision != WorldArtAssets.geometryRevision) {
      _indexProps(props);
    }
    final camera = Offset(projection.cameraX, projection.cameraY * IsoProjection.ySquash);
    Offset unproject(Offset p) => (p - projection.center) / projection.scale + camera;
    final view = Rect.fromPoints(unproject(viewport.topLeft), unproject(viewport.bottomRight));
    final indices = <int>[
      for (final chunk in _chunks.values)
        if (chunk.bounds!.overlaps(view)) ...chunk.indices,
    ]..sort();
    return indices.map((index) => props[index]);
  }

  void paintGround(
    Canvas canvas,
    Size size,
    IsoProjection projection,
    String? activeRegionId, {
    WorldMap? map,
    Iterable<TravelDoor>? doors,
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
    _paintGroundLayer(canvas, viewport, projection, region, doors);
    if (region.solids.isEmpty || projection.scale <= 0) return;
    final sx = projection.scale, sy = sx * IsoProjection.ySquash;
    final origin = projection.project(0, 0);
    final zones = region.zonesIn(-origin.dx / sx, -origin.dy / sy,
        (size.width - origin.dx) / sx, (size.height - origin.dy) / sy, terrainOnly: true);
    if (!zones.any((zone) => zone.surface != null)) return;
    canvas.save();
    canvas.clipPath(Path()..addOval(_groundRect(projection, region.bounds)));
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(sx, sy);
    final tint = Paint();
    for (final zone in zones) {
      final surface = zone.surface;
      if (surface == null) continue;
      tint.color = Color(surface.color);
      final first = zone.points.first;
      if (zone.kind == SolidKind.polygon) {
        final path = Path()..fillType = PathFillType.evenOdd..moveTo(first.x, first.y);
        for (final point in zone.points.skip(1)) {
          path.lineTo(point.x, point.y);
        }
        canvas.drawPath(path..close(), tint);
      } else {
        canvas.drawOval(Rect.fromCenter(center: Offset(first.x, first.y),
            width: zone.radius * 2, height: zone.effectiveRadiusY * 2), tint);
      }
    }
    canvas.restore();
  }

  void _paintGroundLayer(Canvas canvas, Rect viewport, IsoProjection projection,
      WorldMap region, Iterable<TravelDoor>? doors) {
    final ground = _groundRect(projection, region.bounds);
    final visible = ground.intersect(viewport);
    if (visible.isEmpty) return;

    final city = region.terrain != 'grass';
    final isCityTerrain = region.terrain == 'city';
    final cityImg = isCityTerrain
        ? (WorldArtAssets.resolve('world.${region.id}.bg') ??
            WorldArtAssets.cityMainBg)
        : null;
    if (cityImg != null) {
      // Painted 2.5D floating circular city island with alpha transparency.
      // Slightly expand height so the rocky underside hangs cleanly beneath the walkable rim.
      final dest = Rect.fromLTRB(
        ground.left - ground.width * 0.04,
        ground.top - ground.height * 0.14,
        ground.right + ground.width * 0.04,
        ground.bottom + ground.height * 0.24,
      );
      canvas.drawImageRect(
        cityImg,
        Rect.fromLTWH(0, 0, cityImg.width.toDouble(), cityImg.height.toDouble()),
        dest,
        _paint..filterQuality = FilterQuality.medium,
      );
      return;
    }

    // Any non-city terrain (grass or stone) can use a published background;
    // the Builder draws these with the wider wilderness frame.
    final wildImg = isCityTerrain
        ? null
        : WorldArtAssets.resolve('world.${region.id}.bg');
    if (wildImg != null) {
      final dest = Rect.fromLTRB(
        ground.left - ground.width * 0.04,
        ground.top - ground.height * 0.10,
        ground.right + ground.width * 0.04,
        ground.bottom + ground.height * 0.16,
      );
      canvas.drawImageRect(
        wildImg,
        Rect.fromLTWH(0, 0, wildImg.width.toDouble(), wildImg.height.toDouble()),
        dest,
        _paint..filterQuality = FilterQuality.medium,
      );
      return;
    }

    // Real circular/elliptical territory shape matching the circular minimap.
    final ovalPath = Path()..addOval(ground);
    canvas.drawOval(
      ground.shift(const Offset(0, 12)),
      _paint..color = const Color(0xFF131721),
    );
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
    canvas.save();
    canvas.clipPath(ovalPath);
    // Clip tile detail to the circular territory and visible viewport.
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
      final fountain = region.paths.isEmpty ? null : region.paths.first.last;
      if (fountain != null) {
        final plaza = Rect.fromCenter(
          center: projection.project(fountain.x, fountain.y),
          width: projection.scale * 9,
          height: projection.scale * 9 * IsoProjection.ySquash,
        );
        if (plaza.overlaps(visible)) {
          canvas.drawOval(plaza, _paint..color = const Color(0xFF535867));
        }
      }
      // Subtle warm lantern glows along the main north avenue.
      for (final ly in const [-18.0, -10.0, -2.0]) {
        for (final lx in const [-4.2, 4.2]) {
          final lp = projection.project(lx, ly);
          if (!viewport.inflate(40).contains(lp)) continue;
          final lr = projection.scale * 1.4;
          _paint.shader = RadialGradient(
            colors: [
              const Color(0x44FACC15),
              const Color(0x00FACC15),
            ],
          ).createShader(Rect.fromCircle(center: lp, radius: lr));
          canvas.drawCircle(lp, lr, _paint);
          _paint.shader = null;
          canvas.drawCircle(lp, 2.5, _paint..color = const Color(0xFFFDE68A));
        }
      }
    }
    canvas.restore();

    // Subtle circular territory border rim.
    canvas.drawOval(
      ground,
      Paint()
        ..color = (city ? const Color(0x8838BDF8) : const Color(0x884ADE80))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // Glowing rune beacons at travel doors so region exits are immediately visible.
    for (final door in doors ?? region.travelDoors) {
      final dp = projection.project(door.position.x, door.position.y);
      if (!viewport.inflate(60).contains(dp)) continue;
      final w = projection.scale * 3.8;
      final h = w * IsoProjection.ySquash;
      final rect = Rect.fromCenter(center: dp, width: w, height: h);
      _paint.shader = RadialGradient(
        colors: [
          const Color(0x5538BDF8),
          const Color(0x22A855F7),
          const Color(0x00000000),
        ],
      ).createShader(rect.inflate(16));
      canvas.drawOval(rect.inflate(16), _paint);
      _paint.shader = null;
      canvas.drawOval(
        rect,
        Paint()
          ..color = const Color(0xCC38BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.drawOval(
        Rect.fromCenter(center: dp, width: w * 0.58, height: h * 0.58),
        Paint()
          ..color = const Color(0x99C084FC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  /// Lightweight 4th-layer atmospheric weather + vignette pass.
  /// Pure procedural Canvas particles (zero allocations per frame) tuned for Android.
  void paintAtmosphere(
    Canvas canvas,
    Size size,
    double time, {
    required String weather,
    double density = 0.6,
  }) {
    if (size.isEmpty) return;
    final clamped = density.clamp(0.0, 1.0);
    if (weather != 'none' && clamped > 0.01) {
      final count = (18 + clamped * 28).round();
      final (color, fallY, driftX, radius) = switch (weather) {
        'snow' => (const Color(0xCCE0F2FE), 28.0, 12.0, 2.2),
        'embers' => (const Color(0xCCFB923C), -36.0, 18.0, 2.0),
        'spores' => (const Color(0xB34ADE80), -14.0, 16.0, 2.4),
        'crimson_ash' => (const Color(0xCCEF4444), 24.0, -16.0, 2.1),
        _ => (const Color(0x9938BDF8), -12.0, 9.0, 2.0), // mana_motes
      };
      _paint.shader = null;
      _paint.style = PaintingStyle.fill;
      _paint.color = color;
      final w = size.width;
      final h = size.height;
      for (var i = 0; i < count; i++) {
        final seedX = ((i * 97 + 13) % 100) / 100.0;
        final seedY = ((i * 53 + 29) % 100) / 100.0;
        final spd = 0.7 + ((i * 19) % 10) * 0.08;
        final px = ((seedX * w + time * driftX * spd + math.sin(time + i) * 14) % w + w) % w;
        final py = ((seedY * h + time * fallY * spd) % h + h) % h;
        final r = radius * (0.65 + ((i * 7) % 5) * 0.14);
        canvas.drawCircle(Offset(px, py), r, _paint);
      }
    }

    // Subtle dark-fantasy edge vignette for visual depth.
    final rect = Offset.zero & size;
    _paint.shader = RadialGradient(
      center: Alignment.center,
      radius: 0.92,
      colors: const [Color(0x00000000), Color(0x55050814)],
      stops: const [0.58, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, _paint);
    _paint.shader = null;
  }

  Rect _groundRect(IsoProjection projection, RegionBounds bounds) =>
      Rect.fromPoints(
        projection.project(bounds.minX, bounds.minY),
        projection.project(bounds.maxX, bounds.maxY),
      );

  /// Check the cheap footprint first. A scaled or rotated image can reach
  /// into the camera even when its entire ground footprint is off-screen.
  Iterable<WorldObject> visibleProps(
    Size size,
    IsoProjection projection,
    String? activeRegionId, {
    List<WorldObject>? objects,
    WorldMap? map,
  }) sync* {
    final viewport = (Offset.zero & size).inflate(24);
    final props =
        objects ?? WorldCatalog.kInitialWorldContent[activeRegionId]?.objects;
    if (props == null) return;
    for (final prop in _candidates(props, projection, viewport)) {
      if (prop.kind == WorldObjectKind.road ||
          (map != null && !map.containsTerritory(prop.x, prop.y))) {
        continue;
      }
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
      if (bounds.overlaps(viewport)) {
        yield prop;
        continue;
      }
      final image = _localImageRect(prop, projection.scale);
      if (image == null && !prop.hasOrientation) continue;
      final local = image ?? bounds.shift(-base);
      final rotated = prop.hasOrientation
          ? MatrixUtils.transformRect(IsoProjection.propOrientation(prop), local)
          : local;
      if (rotated.shift(base).overlaps(viewport)) yield prop;
    }
  }

  static Rect? _localImageRect(WorldObject prop, double scale) {
    for (final slot in propSlotCandidates(prop)) {
      final image = WorldArtAssets.resolve(slot);
      if (image == null) continue;
      if (prop.variant == 'hub_portal') {
        return portalImageRect(prop, scale, image.width / image.height);
      }
      final source = WorldArtAssets.frameRect(image, WorldArtAssets.metaFor(slot), 0);
      return WorldArtAssets.anchoredRect(
        slot,
        source,
        Offset.zero,
        baseHeight: scale * prop.height * prop.scale * 1.1,
        fallbackAnchorY: 0.9,
      );
    }
    return null;
  }

  static Rect portalImageRect(WorldObject prop, double scale, double aspect) {
    final tf = WorldArtAssets.propTransformFor('prop.hub_portal', defaultAnchorY: 0.96);
    final unit = scale * prop.scale * tf.scale;
    final height = unit * prop.height * (5.8 / 6);
    final width = unit * prop.radius * (5.8 / 2.5) * aspect;
    return Rect.fromLTWH(-width * tf.anchorX, -height * tf.anchorY, width, height);
  }

  /// Slot lookup order shared by Android prop rendering and the Builder.
  static List<String> propSlotCandidates(WorldObject prop) {
    if (prop.variant == 'hub_portal') return const ['prop.hub_portal'];
    final shortId = prop.id.startsWith('${prop.regionId}_')
        ? prop.id.substring(prop.regionId.length + 1)
        : prop.id;
    return [
      'prop.${prop.id}',
      if (shortId != prop.id) 'prop.$shortId',
      if (prop.variant.isNotEmpty) 'prop.${prop.variant}',
      if (prop.variant == 'stone_fountain' || shortId == 'plaza_fountain') 'prop.fountain',
      'prop.${prop.kind.name.toLowerCase()}',
    ];
  }

  void paintProp(
    Canvas canvas,
    IsoProjection projection,
    WorldObject prop, {
    double time = 0,
  }) {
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

    // Match the Builder's size formula: h = projection * height * scale,
    // then draw the image at h * 1.1 with its manifest or prop anchor.
    final propHeight = projection.scale * prop.height * prop.scale;
    if (prop.hasOrientation) {
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.transform(IsoProjection.propOrientation(prop).storage);
      canvas.translate(-base.dx, -base.dy);
    }
    final drew = WorldArtAssets.drawAnchoredMatch(
      canvas,
      propSlotCandidates(prop),
      base,
      baseHeight: propHeight * 1.1,
      time: time,
      state: 'idle',
      fallbackAnchorY: 0.9,
    );
    if (!drew) _paintFallback(canvas, prop, base, top, radius, depth, shadow);
    if (prop.hasOrientation) canvas.restore();
  }

  void _paintFallback(
    Canvas canvas,
    WorldObject prop,
    Offset base,
    Offset top,
    double radius,
    double depth,
    Rect shadow,
  ) {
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
