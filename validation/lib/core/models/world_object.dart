import 'world.dart';

/// Pure-Dart world object schema for overworld region content.
///
/// Zero Flutter types. Data only — adding or replacing world objects later
/// should not require rewriting `RegionManager` or gameplay systems.
///
/// `id` and `regionId` are stable identifiers used for deterministic lookup.
/// `kind` classifies the visual/collision role; `variant` selects among
/// cosmetic families without changing behavior.
enum WorldObjectKind { building, tree, rock, gateArch, banner, road }

/// A single static prop placed inside a region.
class WorldObject {
  WorldObject at(WorldPosition? point) => point == null
      ? this
      : WorldObject(
          id: id,
          regionId: regionId,
          kind: kind,
          x: point.x,
          y: point.y,
          radius: radius,
          height: height,
          scale: scale,
          variant: variant,
          rotation: rotation,
          rotationX: rotationX,
          rotationY: rotationY,
          authored: authored || point.x != x || point.y != y,
        );

  const WorldObject({
    required this.id,
    required this.regionId,
    required this.kind,
    required this.x,
    required this.y,
    required this.radius,
    required this.height,
    required this.scale,
    required this.variant,
    this.rotation = 0.0,
    this.rotationX = 0.0,
    this.rotationY = 0.0,
    this.authored = false,
  });

  /// Globally unique within the initial world content.
  final String id;

  /// Region this object belongs to (must match a `Region.id`).
  final String regionId;

  /// Visual/collision role of the object.
  final WorldObjectKind kind;

  /// World-space X coordinate (units).
  final double x;

  /// World-space Y coordinate (units).
  final double y;

  /// Circular footprint radius (units), used for culling and future collision.
  final double radius;

  /// Visual height (units), affects screen lift only, not depth sorting.
  final double height;

  /// Uniform scale multiplier for rendering.
  final double scale;

  /// Screen-plane Z rotation in degrees around the ground anchor.
  final double rotation;

  /// Tilt around the prop?s horizontal axis and turn around its upright axis.
  final double rotationX;
  final double rotationY;

  bool get hasOrientation => rotation != 0 || rotationX != 0 || rotationY != 0;

  /// Cosmetic family name (e.g. `'gnarled_oak'`, `'hub_portal'`).
  final String variant;

  /// Draw an explicitly changed prop over the painted Main City background.
  final bool authored;
}

/// Immutable per-region visual/collision payload.
///
/// `objects` is unmodifiable to prevent accidental mutation of shared
/// initial-world definitions.
class WorldRegionData {
  WorldRegionData({
    required this.regionId,
    required this.groundPaletteId,
    required List<WorldObject> objects,
  }) : objects = List.unmodifiable(objects);

  /// Region this data describes (matches a `Region.id`).
  final String regionId;

  /// Ground palette identifier (cosmetic family, e.g. `'slate_cobblestone'`).
  final String groundPaletteId;

  /// Static props in this region, in deterministic insertion order.
  final List<WorldObject> objects;
}
