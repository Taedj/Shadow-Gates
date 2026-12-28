import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/models/asset_manifest.dart';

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
    _overrides.clear();
    _meta.clear();
    _transforms.clear();
  }

  static void retainOverrides(Set<String> slots) {
    _overrides.removeWhere((key, _) => !slots.contains(key));
    _meta.removeWhere((key, _) => !slots.contains(key));
    _transforms.removeWhere((key, _) => !slots.contains(key));
  }

  @visibleForTesting
  static void debugSetBundled({ui.Image? city, ui.Image? gate}) {
    _bundledCityMainBg = city;
    _bundledDungeonGate = gate;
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
    if (meta == null) {
      return ui.Rect.fromLTWH(0, 0, iw, ih);
    }
    String? resolvedState;
    List<int>? assigned;
    if (state != null && meta.stateFrames != null) {
      final candidates = [state, ...fallbackStates, 'idle', ...meta.stateFrames!.keys];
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
      final fps = cfg?.fps ?? meta.fps;
      final loopState = cfg?.loop ?? (resolvedState == 'idle' || resolvedState == 'walk');
      final raw = (time * fps).floor();
      final pos = loopState
          ? raw % assigned.length
          : raw.clamp(0, assigned.length - 1);
      final idx = assigned[pos];
      final col = idx % meta.columns;
      final row = idx ~/ meta.columns;
      final fw = iw / meta.columns;
      final fh = ih / meta.rows;
      return ui.Rect.fromLTWH(col * fw, row * fh, fw, fh);
    }
    if (meta.columns == 1 && meta.rows == 1) {
      return ui.Rect.fromLTWH(0, 0, iw, ih);
    }
    final rawIndex = (time * meta.fps).floor();
    final idx = meta.loop
        ? rawIndex % meta.frameCount
        : rawIndex.clamp(0, meta.frameCount - 1);
    final col = idx % meta.columns;
    final row = idx ~/ meta.columns;
    final fw = iw / meta.columns;
    final fh = ih / meta.rows;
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
  }) {
    for (final slotId in slotIds) {
      final image = resolve(slotId);
      if (image == null) continue;
      final meta = _meta[slotId];
      final src = frameRect(
        image,
        meta,
        time,
        state: state,
        fallbackStates: fallbackStates,
      );
      final dest = anchoredRect(
        slotId,
        src,
        groundPoint,
        baseHeight: baseHeight,
        fallbackAnchorY: fallbackAnchorY,
        flipX: flipX,
      );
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
