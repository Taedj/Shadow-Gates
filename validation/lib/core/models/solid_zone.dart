import 'dart:collection';
import 'dart:math' as math;

import 'world.dart';

// All distances use ground coordinates, before the 2.5D projection.
const hunterRadius = 0.36;

enum SolidKind { circle, wall, polygon, ellipse }

enum SolidSide { interior, exterior }

enum ZoneRole { solid, boundary, noCombat, trigger, spawnZone, terrain, occlusion }

enum TerrainSurface {
  mud(0.55, 0x806B4528),
  ice(1.35, 0x805ABDD8),
  grass(1.0, 0x804D9952);

  const TerrainSurface(this.speed, this.color);
  final double speed;
  final int color;
}

class SolidZone {
  SolidZone(
    this.kind,
    List<WorldPosition> vertices,
    this.radius, {
    this.radiusY,
    this.fill = true,
    this.side = SolidSide.interior,
    this.role = ZoneRole.solid,
    this.name = '',
    this.gameplay = false,
    this.surface,
    this.templateId,
  }) : points = List.unmodifiable(vertices) {
    final ry = effectiveRadiusY;
    final padding = (kind == SolidKind.ellipse || kind == SolidKind.circle)
        ? math.max(radius, ry) + hunterRadius
        : radius + hunterRadius;
    left = vertices.map((p) => p.x).reduce(math.min) - padding;
    right = vertices.map((p) => p.x).reduce(math.max) + padding;
    top = vertices.map((p) => p.y).reduce(math.min) - padding;
    bottom = vertices.map((p) => p.y).reduce(math.max) + padding;
  }

  final SolidKind kind;
  final List<WorldPosition> points;
  final double radius; // radiusX for ellipse, radius for circle, half-width for wall/hollow
  final double? radiusY;
  final bool fill;
  final SolidSide side;
  final ZoneRole role;
  final String name;
  final bool gameplay;
  final TerrainSurface? surface;
  final String? templateId;
  late final double left, right, top, bottom;

  double get effectiveRadiusY =>
      (kind == SolidKind.ellipse && radiusY != null && radiusY! > 0)
          ? radiusY!
          : radius;

  bool get blocksMovement =>
      role == ZoneRole.solid || role == ZoneRole.boundary;

  int get edgeCount =>
      kind == SolidKind.polygon ? points.length : points.length - 1;

  bool _pointInsidePolygon(double x, double y) {
    var inside = false;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      if ((a.y > y) != (b.y > y) &&
          x < a.x + dx * (y - a.y) / dy) {
        inside = !inside;
      }
    }
    return inside;
  }

  double _minEdgeDistSq(double x, double y) {
    var best = double.infinity;
    final count = kind == SolidKind.polygon ? points.length : points.length - 1;
    for (var i = 0; i < count; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0
          ? 0.0
          : (((x - a.x) * dx + (y - a.y) * dy) / len2).clamp(0.0, 1.0);
      final px = x - a.x - t * dx;
      final py = y - a.y - t * dy;
      final d2 = px * px + py * py;
      if (d2 < best) best = d2;
    }
    return best;
  }

  bool containsGroundPoint(double x, double y) {
    if (kind == SolidKind.polygon) return _pointInsidePolygon(x, y);
    final dx = (x - points.first.x) / radius;
    final dy = (y - points.first.y) / effectiveRadiusY;
    return dx * dx + dy * dy <= 1;
  }

  bool covers(double x, double y) => blocksMovement && overlapsHunter(x, y);

  bool overlapsHunter(double x, double y) {
    final isRadial = kind == SolidKind.circle || kind == SolidKind.ellipse;

    if (isRadial) {
      final c = points.first;
      final rx = math.max(0.01, radius);
      final ry = math.max(0.01, effectiveRadiusY);
      if (side == SolidSide.exterior) {
        // Containment: blocked when hunter footprint reaches outside the ellipse.
        final erx = math.max(0.01, rx - hunterRadius);
        final ery = math.max(0.01, ry - hunterRadius);
        final nx = (x - c.x) / erx;
        final ny = (y - c.y) / ery;
        return nx * nx + ny * ny > 1.0;
      }
      if (!fill) {
        // Hollow ring: block only near the perimeter.
        final outerX = rx + hunterRadius;
        final outerY = ry + hunterRadius;
        final innerX = math.max(0.01, rx - hunterRadius);
        final innerY = math.max(0.01, ry - hunterRadius);
        final onx = (x - c.x) / outerX;
        final ony = (y - c.y) / outerY;
        final inx = (x - c.x) / innerX;
        final iny = (y - c.y) / innerY;
        return (onx * onx + ony * ony <= 1.0) && (inx * inx + iny * iny >= 1.0);
      }
      // Filled interior block.
      if (x < left || x > right || y < top || y > bottom) return false;
      final nx = (x - c.x) / (rx + hunterRadius);
      final ny = (y - c.y) / (ry + hunterRadius);
      return nx * nx + ny * ny < 1.0;
    }

    if (kind == SolidKind.polygon) {
      final inside = _pointInsidePolygon(x, y);
      final borderThickness = radius > 0 ? radius : 0.0;
      final edgeDistSq = _minEdgeDistSq(x, y);
      final clearance = borderThickness + hunterRadius;
      if (side == SolidSide.exterior) {
        // Must stay strictly inside polygon with hunterRadius margin from edges.
        return !inside || edgeDistSq < clearance * clearance;
      }
      if (!fill) {
        // Hollow polygon perimeter wall.
        return edgeDistSq < clearance * clearance;
      }
      // Filled polygon interior block.
      if (x < left || x > right || y < top || y > bottom) return false;
      return inside || edgeDistSq < clearance * clearance;
    }

    // Standard open wall polyline.
    if (x < left || x > right || y < top || y > bottom) return false;
    final clearance = radius + hunterRadius;
    if (points.length == 1) {
      final a = points.first;
      final dx = x - a.x;
      final dy = y - a.y;
      return dx * dx + dy * dy < clearance * clearance;
    }
    return _minEdgeDistSq(x, y) < clearance * clearance;
  }
}

/// Cast the hunter's footprint along the whole movement, including dashes.
/// Supports swept circle/wall/polygon blocking, hollow rings, ellipses, and
/// exterior containment boundaries.
class _Sweep {
  _Sweep(this.x, this.y, this.dx, this.dy);

  final double x, y, dx, dy;
  double fraction = 1;
  double normalX = 0, normalY = 0;

  void check(SolidZone zone, {bool combat = false}) {
    if (!zone.blocksMovement &&
        !(combat && zone.gameplay && zone.role == ZoneRole.noCombat)) {
      return;
    }
    // Fast path for standard circle/wall/filled-interior polygon sweep.
    if (zone.side == SolidSide.interior &&
        zone.fill &&
        zone.kind != SolidKind.ellipse) {
      if (math.max(x, x + dx) < zone.left ||
          math.min(x, x + dx) > zone.right ||
          math.max(y, y + dy) < zone.top ||
          math.min(y, y + dy) > zone.bottom) {
        return;
      }
      final r = zone.radius + hunterRadius;
      final travel2 = dx * dx + dy * dy;
      for (var i = 0; i < zone.points.length; i++) {
        final a = zone.points[i];
        final px = x - a.x;
        final py = y - a.y;
        final dot = px * dx + py * dy;
        final discriminant = dot * dot - travel2 * (px * px + py * py - r * r);
        if (dot < 0 && discriminant > 0) {
          final t = (-dot - math.sqrt(discriminant)) / travel2;
          if (t >= -1e-8 && t < fraction) {
            fraction = math.max(0, t);
            normalX = (px + dx * t) / r;
            normalY = (py + dy * t) / r;
          }
        }
        if (i >= zone.edgeCount) continue;
        final b = zone.points[(i + 1) % zone.points.length];
        final ex = b.x - a.x;
        final ey = b.y - a.y;
        final length = math.sqrt(ex * ex + ey * ey);
        if (length < 1e-9) continue;
        final side = ex * py - ey * px < 0 ? -1 : 1;
        final nx = -ey * side / length;
        final ny = ex * side / length;
        final toward = dx * nx + dy * ny;
        if (toward >= 0) continue;
        final t = (r - px * nx - py * ny) / toward;
        if (t < -1e-8 || t >= fraction) continue;
        final along = (px + t * dx) * ex + (py + t * dy) * ey;
        if (along < 0 || along > length * length) continue;
        fraction = math.max(0, t);
        normalX = nx;
        normalY = ny;
      }
      return;
    }

    // General sub-step sweep for ellipses, hollow rings, and exterior boundaries.
    final dist = math.sqrt(dx * dx + dy * dy);
    final steps = math.max(1, (dist / 0.12).ceil());
    for (var s = 1; s <= steps; s++) {
      final t = s / steps;
      final sx = x + dx * t;
      final sy = y + dy * t;
      if (zone.overlapsHunter(sx, sy)) {
        final safeT = (s - 1) / steps;
        if (safeT < fraction) {
          fraction = safeT;
          if (combat) return;
          // Estimate outward normal via tiny finite difference.
          const eps = 0.05;
          final gx = (zone.covers(sx + eps, sy) ? 1.0 : 0.0) -
              (zone.covers(sx - eps, sy) ? 1.0 : 0.0);
          final gy = (zone.covers(sx, sy + eps) ? 1.0 : 0.0) -
              (zone.covers(sx, sy - eps) ? 1.0 : 0.0);
          final gl = math.sqrt(gx * gx + gy * gy);
          if (gl > 1e-6) {
            normalX = -gx / gl;
            normalY = -gy / gl;
          } else {
            normalX = -dx / math.max(1e-6, dist);
            normalY = -dy / math.max(1e-6, dist);
          }
        }
        break;
      }
    }
  }
}

bool hasCombatPath(Iterable<SolidZone> zones, double x, double y, double toX, double toY) {
  final sweep = _Sweep(x, y, toX - x, toY - y);
  for (final zone in zones) {
    if (!zone.blocksMovement && !(zone.gameplay && zone.role == ZoneRole.noCombat)) continue;
    if (zone.overlapsHunter(x, y) || zone.overlapsHunter(toX, toY)) return false;
    sweep.check(zone, combat: true);
    if (sweep.fraction < 1) return false;
  }
  return true;
}

WorldPosition moveAroundSolids(
  List<SolidZone> solids,
  double x,
  double y,
  WorldPosition target,
  WorldPosition Function(double, double) clampWalkable,
) {
  var goal = target;
  for (var pass = 0; pass < 3; pass++) {
    final dx = goal.x - x;
    final dy = goal.y - y;
    if (dx * dx + dy * dy < 1e-14) break;
    final sweep = _Sweep(x, y, dx, dy);
    for (final zone in solids) {
      sweep.check(zone);
    }
    if (sweep.fraction == 1) return goal;
    final safe = math.max(0.0, sweep.fraction - 1e-6);
    x += dx * safe;
    y += dy * safe;
    // Keep the tangential component, then test it against corners and the rim.
    final normal = dx * sweep.normalX + dy * sweep.normalY;
    final remaining = 1 - sweep.fraction;
    goal = clampWalkable(
      x + (dx - normal * sweep.normalX) * remaining,
      y + (dy - normal * sweep.normalY) * remaining,
    );
  }
  return WorldPosition(x, y);
}


/// Local, validated world data stays available offline. Only the most recently
/// visited cells keep expanded vertices and collision bounds in memory.
class ZoneChunks extends ListBase<SolidZone> {
  ZoneChunks(List<SolidZone Function()> sources) {
    final cells = <(int, int), _ZoneCell>{};
    for (final load in sources) {
      final zone = load();
      final key = ((zone.left / 16).floor(), (zone.top / 16).floor());
      final cell = cells.putIfAbsent(key, _ZoneCell.new);
      _order.add((cell, cell.sources.length));
      cell.indices.add(_order.length - 1);
      cell.sources.add(load);
      cell.left = math.min(cell.left, zone.left);
      cell.top = math.min(cell.top, zone.top);
      cell.right = math.max(cell.right, zone.right);
      cell.bottom = math.max(cell.bottom, zone.bottom);
      if (zone.side == SolidSide.exterior) cell.always = true;
      if (zone.surface != null) cell.hasTerrain = true;
      if (zone.gameplay) _named.add((zone.role, zone.name));
    }
    _cells.addAll(cells.values);
  }

  final _order = <(_ZoneCell, int)>[];
  final _cells = <_ZoneCell>[];
  final _named = <(ZoneRole, String)>{};
  final _resident = <_ZoneCell, List<SolidZone>>{};
  static const capacity = 12;
  int get residentCount => _resident.length;
  bool hasNamed(ZoneRole role, String name) => _named.contains((role, name));

  List<SolidZone> _load(_ZoneCell cell) {
    final cached = _resident.remove(cell);
    if (_resident.length >= capacity) _resident.remove(_resident.keys.first);
    return _resident[cell] = cached ?? [for (final load in cell.sources) load()];
  }

  List<SolidZone> query(double left, double top, double right, double bottom,
      {bool terrainOnly = false}) {
    final matches = <(int, SolidZone)>[];
    for (final cell in _cells) {
      if (terrainOnly && !cell.hasTerrain) continue;
      if (!cell.always && (cell.right < left || cell.left > right ||
          cell.bottom < top || cell.top > bottom)) {
        continue;
      }
      // Load each intersecting cell once, even when the viewport spans more
      // cells than the cache holds or the author interleaved their objects.
      final zones = _load(cell);
      for (var i = 0; i < zones.length; i++) {
        matches.add((cell.indices[i], zones[i]));
      }
    }
    // Paint order and simultaneous collision ties follow the authored list.
    matches.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final match in matches) match.$2];
  }

  @override
  int get length => _order.length;
  @override
  set length(int value) => throw UnsupportedError('Immutable world');
  @override
  SolidZone operator [](int index) {
    final (cell, local) = _order[index];
    return _load(cell)[local];
  }
  @override
  void operator []=(int index, SolidZone value) => throw UnsupportedError('Immutable world');
}

class _ZoneCell {
  final indices = <int>[];
  final sources = <SolidZone Function()>[];
  double left = double.infinity, top = double.infinity;
  double right = double.negativeInfinity, bottom = double.negativeInfinity;
  bool always = false;
  bool hasTerrain = false;
}
