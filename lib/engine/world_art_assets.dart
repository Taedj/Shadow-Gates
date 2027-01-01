import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/models/asset_manifest.dart';

enum SpriteFacing {
  up, down, left, right;

  static SpriteFacing fromVector(double x, double y) {
    if (x == 0 && y == 0) return down;
    if (y.abs() > x.abs()) return y < 0 ? up : down;
    return x < 0 ? left : right;
  }

  bool get isSide => this == left || this == right;

  static const List<String> compass16 = [
    'down', 'sse', 'se', 'ese', 'right', 'ene', 'ne', 'nne',
    'up', 'nnw', 'nw', 'wnw', 'left', 'wsw', 'sw', 'ssw',
  ];

  static String direction16(double x, double y) {
    if (x == 0 && y == 0) return 'down';
    // atan2(x, y): 0 = down (0,1), +pi/2 = right (1,0), +/-pi = up (0,-1), -pi/2 = left (-1,0)
    final angle = math.atan2(x, y);
    final normalized = angle < 0 ? angle + math.pi * 2 : angle;
    final sector = ((normalized + math.pi / 16) / (math.pi / 8)).floor() % 16;
    return compass16[sector];
  }

  static String? mirror16(String dir) => switch (dir) {
    'left' => 'right',
    'right' => 'left',
    'ssw' => 'sse',
    'sse' => 'ssw',
    'sw' => 'se',
    'se' => 'sw',
    'wsw' => 'ese',
    'ese' => 'wsw',
    'wnw' => 'ene',
    'ene' => 'wnw',
    'nw' => 'ne',
    'ne' => 'nw',
    'nnw' => 'nne',
    'nne' => 'nnw',
    _ => null,
  };

  SpriteFacing? get oppositeSide => switch (this) {
    left => right,
    right => left,
    _ => null,
  };
}

/// Lazy, zero-dependency cache for 2.5D painted world art, actor sprite sheets,
/// and VFX sheets with alpha channels.
/// Supports runtime overrides attached from the hosted GitHub Game Builder via
/// [registerOverride] while keeping bundled PNGs and procedural shapes as
/// instant reliable fallbacks.
class WorldArtAssets {
  WorldArtAssets._();

  static ui.Image? _bundledCityMainBg;
  static ui.Image? _bundledDungeonGate;
  static final Map<String, ui.Image> _overrides = {};
  static final Map<String, SpriteSheetMeta> _meta = {};
  static final Map<String, ({double scale, double anchorX, double anchorY})>
      _transforms = {};
  static bool _loading = false;
  static bool _loaded = false;
  static int _geometryRevision = 0;

  /// Cached prop bounds depend on image dimensions, frame sizes and anchors.
  static int get geometryRevision => _geometryRevision;

  /// Public art getters always prefer a registered Builder override and only
  /// fall back to the bundled PNG before/after [ensureLoaded] completes.
  static ui.Image? get cityMainBg =>
      _overrides['world.city_main.bg'] ?? _bundledCityMainBg;
  static ui.Image? get dungeonGate =>
      _overrides['prop.hub_portal'] ?? _bundledDungeonGate;

  static ui.Image? resolve(String slotId) {
    final override = _overrides[slotId];
    if (override != null) return override;
    return switch (slotId) {
      'world.city_main.bg' => _bundledCityMainBg,
      'prop.hub_portal' => _bundledDungeonGate,
      _ => null,
    };
  }

  static SpriteSheetMeta? metaFor(String slotId) => _meta[slotId];

  static ({double scale, double anchorX, double anchorY}) transformFor(
    String slotId,
  ) =>
      _transforms[slotId] ?? (scale: 1.0, anchorX: 0.5, anchorY: 0.85);

  /// Prop/portal defaults match the Builder: 0.9 for regular props, 0.96 for
  /// the gate portal. Manifest entries keep their authored anchor/scale.
  static ({double scale, double anchorX, double anchorY}) propTransformFor(
    String slotId, {
    double defaultAnchorY = 0.9,
  }) =>
      _transforms[slotId] ??
      (scale: 1.0, anchorX: 0.5, anchorY: defaultAnchorY);

  static void registerOverride(
    String slotId,
    ui.Image image, {
    SpriteSheetMeta? meta,
    double scale = 1.0,
    double anchorX = 0.5,
    double anchorY = 0.85,
  }) {
    _geometryRevision++;
    _overrides[slotId] = image;
    _transforms[slotId] = (
      scale: scale.isFinite ? scale.clamp(0.1, 4.0) : 1.0,
      anchorX: anchorX.isFinite ? anchorX.clamp(0.0, 1.0) : 0.5,
      anchorY: anchorY.isFinite ? anchorY.clamp(0.0, 1.0) : 0.85,
    );
    if (meta != null) {
      _meta[slotId] = meta;
    } else {
      _meta.remove(slotId);
    }
  }

  /// Clears Builder overrides while keeping bundled art available as fallback.
  static void clearOverrides() {
    _geometryRevision++;
    _overrides.clear();
    _meta.clear();
    _transforms.clear();
  }

  static void retainOverrides(Set<String> slots) {
    _geometryRevision++;
    _overrides.removeWhere((key, _) => !slots.contains(key));
    _meta.removeWhere((key, _) => !slots.contains(key));
    _transforms.removeWhere((key, _) => !slots.contains(key));
  }

  @visibleForTesting
  static void debugSetBundled({ui.Image? city, ui.Image? gate}) {
    _geometryRevision++;
    _bundledCityMainBg = city;
    _bundledDungeonGate = gate;
  }

  static final _facingSuffix = RegExp(
    r'_(up|down|left|right|ssw|sw|wsw|wnw|nw|nnw|nne|ne|ene|ese|se|sse)$',
  );

  static ({String state, bool flip})? _facingFrame(
    String slotId,
    SpriteFacing facing,
    String state,
    List<String> fallbackStates, {
    String? facing16,
  }) {
    final frames = _meta[slotId]?.stateFrames;
    if (frames == null) return null;
    for (final action in [state, ...fallbackStates, 'idle']) {
      // 1) Try exact 16-direction heading (22.5° steps) and its horizontal mirror.
      if (facing16 != null) {
        final key16 = '${action}_$facing16';
        if (frames[key16]?.isNotEmpty ?? false) {
          return (state: key16, flip: false);
        }
        final opp16 = SpriteFacing.mirror16(facing16);
        if (opp16 != null) {
          final mir16 = '${action}_$opp16';
          if (frames[mir16]?.isNotEmpty ?? false) {
            return (state: mir16, flip: true);
          }
        }
      }
      // 2) Fall back to exact/mirrored 4-direction cardinal facing.
      final key = '${action}_${facing.name}';
      if (frames[key]?.isNotEmpty ?? false) return (state: key, flip: false);
      final opposite = facing.oppositeSide;
      if (opposite != null) {
        final mirrored = '${action}_${opposite.name}';
        if (frames[mirrored]?.isNotEmpty ?? false) {
          return (state: mirrored, flip: true);
        }
      }
      // Keep an existing attack/walk animation when that view isn't authored.
      if ((frames[action]?.isNotEmpty ?? false) ||
          resolve('$slotId.$action') != null) {
        return null;
      }
    }
    return null;
  }

  /// Computes the source frame [ui.Rect] inside [image] for [meta] at [time].
  /// When [state] is provided and `meta.stateFrames[state]` exists, plays only
  /// those assigned cell indices from a single master sprite-sheet atlas.
  static ui.Rect frameRect(
    ui.Image image,
    SpriteSheetMeta? meta,
    double time, {
    String? state,
    List<String> fallbackStates = const [],
  }) {
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    if (meta == null || iw <= 0 || ih <= 0 || meta.columns <= 0 || meta.rows <= 0) {
      return ui.Rect.fromLTWH(0, 0, iw > 0 ? iw : 1, ih > 0 ? ih : 1);
    }
    final safeTime = time.isFinite && time > 0 ? time : 0.0;
    final totalCells = meta.columns * meta.rows;
    final fw = iw / meta.columns;
    final fh = ih / meta.rows;
    String? resolvedState;
    List<int>? assigned;
    if (state != null && meta.stateFrames != null) {
      final keys = meta.stateFrames!.keys;
      final candidates = [state, ...fallbackStates, 'idle']
          .followedBy(keys.where((key) => !_facingSuffix.hasMatch(key)))
          .followedBy(keys.where((key) => key.endsWith('_down')))
          .followedBy(keys);
      for (final candidate in candidates) {
        final frames = meta.stateFrames![candidate];
        if (frames != null && frames.isNotEmpty) {
          resolvedState = candidate;
          assigned = frames;
          break;
        }
      }
    }
    if (assigned != null && assigned.isNotEmpty && resolvedState != null) {
      final cfg = meta.stateConfig?[resolvedState];
      final rawFps = cfg?.fps ?? meta.fps;
      final fps = rawFps.isFinite && rawFps > 0 ? rawFps : 1.0;
      final action = resolvedState.replaceFirst(_facingSuffix, '');
      final loopState = cfg?.loop ?? (action == 'idle' || action == 'walk');
      final raw = (safeTime * fps).floor();
      final pos = loopState
          ? raw % assigned.length
          : raw.clamp(0, assigned.length - 1);
      final idx = assigned[pos].clamp(0, totalCells - 1);
      final col = idx % meta.columns;
      final row = idx ~/ meta.columns;
      return ui.Rect.fromLTWH(col * fw, row * fh, fw, fh);
    }
    if (meta.columns == 1 && meta.rows == 1) {
      return ui.Rect.fromLTWH(0, 0, iw, ih);
    }
    final safeFps = meta.fps.isFinite && meta.fps > 0 ? meta.fps : 1.0;
    final safeCount = meta.frameCount.clamp(1, totalCells);
    final rawIndex = (safeTime * safeFps).floor();
    final idx = (meta.loop
        ? rawIndex % safeCount
        : rawIndex.clamp(0, safeCount - 1)).clamp(0, totalCells - 1);
    final col = idx % meta.columns;
    final row = idx ~/ meta.columns;
    return ui.Rect.fromLTWH(col * fw, row * fh, fw, fh);
  }

  /// Draws the first matching slot override from [slotIds] into [dest].
  /// Returns `true` if drawn, or `false` so callers fall back to procedural art.
  static bool drawFirstMatch(
    ui.Canvas canvas,
    List<String> slotIds,
    ui.Rect dest, {
    double time = 0,
    bool flipX = false,
    double opacity = 1.0,
  }) {
    for (final slotId in slotIds) {
      final image = resolve(slotId);
      if (image == null) continue;
      final src = frameRect(image, _meta[slotId], time);
      final paint = ui.Paint()
        ..filterQuality = ui.FilterQuality.medium
        ..color = ui.Color.fromARGB(
          (opacity.clamp(0.0, 1.0) * 255).round(),
          255,
          255,
          255,
        );
      if (flipX) {
        canvas.save();
        canvas.translate(dest.center.dx, dest.center.dy);
        canvas.scale(-1, 1);
        canvas.drawImageRect(
          image,
          src,
          ui.Rect.fromCenter(
            center: ui.Offset.zero,
            width: dest.width,
            height: dest.height,
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawImageRect(image, src, dest, paint);
      }
      return true;
    }
    return false;
  }

  /// Shared by image painting and viewport culling, before pivot rotation.
  static ui.Rect anchoredRect(
    String slotId,
    ui.Rect source,
    ui.Offset groundPoint, {
    required double baseHeight,
    double? fallbackAnchorY,
    bool flipX = false,
  }) {
    final tf = propTransformFor(slotId, defaultAnchorY: fallbackAnchorY ?? 0.85);
    final height = baseHeight * tf.scale;
    final width = source.height > 0 ? height * source.width / source.height : height;
    final anchorX = flipX ? 1.0 - tf.anchorX : tf.anchorX;
    return ui.Rect.fromLTWH(
      groundPoint.dx - width * anchorX,
      groundPoint.dy - height * tf.anchorY,
      width,
      height,
    );
  }

  /// Draws the first matching override pinned at [groundPoint] using the
  /// asset's live `scale`, `anchorX`, `anchorY` and true frame aspect ratio.
  static bool drawAnchoredMatch(
    ui.Canvas canvas,
    List<String> slotIds,
    ui.Offset groundPoint, {
    required double baseHeight,
    double time = 0,
    String? state,
    List<String> fallbackStates = const [],
    bool flipX = false,
    double opacity = 1.0,
    double? fallbackAnchorY,
    SpriteFacing? facing,
    double? facingX,
    double? facingY,
  }) {
    final facing16 = (facingX != null && facingY != null)
        ? SpriteFacing.direction16(facingX, facingY)
        : null;
    for (final candidate in slotIds) {
      if (resolve(candidate) == null) continue;
      var slotId = candidate;
      ({String state, bool flip})? directional;
      if (facing != null && state != null) {
        // A separate action strip may coexist with a directional master.
        // Never treat an equipped outfit as an action of its parent.
        final separator = candidate.lastIndexOf('.');
        final suffix = candidate.substring(separator + 1);
        if (separator > 0 && (suffix == state || fallbackStates.contains(suffix))) {
          final parent = candidate.substring(0, separator);
          directional = _facingFrame(parent, facing, state, fallbackStates, facing16: facing16);
          if (directional != null) slotId = parent;
        }
        directional ??= _facingFrame(slotId, facing, state, fallbackStates, facing16: facing16);
      }
      final image = resolve(slotId);
      if (image == null) continue;
      final mirror = directional?.flip ?? flipX;
      final meta = _meta[slotId];
      final src = frameRect(
        image,
        meta,
        time,
        state: directional?.state ?? state,
        fallbackStates: fallbackStates,
      );
      final dest = anchoredRect(
        slotId,
        src,
        groundPoint,
        baseHeight: baseHeight,
        fallbackAnchorY: fallbackAnchorY,
        flipX: mirror,
      );
      final paint = ui.Paint()
        ..filterQuality = ui.FilterQuality.medium
        ..color = ui.Color.fromARGB(
          (opacity.clamp(0.0, 1.0) * 255).round(),
          255,
          255,
          255,
        );
      if (mirror) {
        canvas.save();
        canvas.translate(dest.center.dx, dest.center.dy);
        canvas.scale(-1, 1);
        canvas.drawImageRect(
          image,
          src,
          ui.Rect.fromCenter(
            center: ui.Offset.zero,
            width: dest.width,
            height: dest.height,
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawImageRect(image, src, dest, paint);
      }
      return true;
    }
    return false;
  }

  static Future<void> ensureLoaded({VoidCallback? onLoaded}) async {
    if (_loaded || _loading) return;
    _loading = true;
    try {
      final results = await Future.wait([
        _loadImage('assets/images/city_main_bg.png'),
        _loadImage('assets/images/dungeon_gate.png'),
      ]);
      // Keep bundled artwork separate so a slow load can never overwrite a
      // remote Builder override that already arrived from AssetSync.
      _bundledCityMainBg = results[0];
      _bundledDungeonGate = results[1];
      _geometryRevision++;
      _loaded = true;
      onLoaded?.call();
    } catch (_) {
      // Headless/unit test environments without bundled PNGs keep procedural fallback.
    } finally {
      _loading = false;
    }
  }

  static Future<ui.Image?> _loadImage(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, completer.complete);
    return completer.future;
  }
}
