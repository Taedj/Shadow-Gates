/// Compact, closed-vocabulary VFX Effect Tree inspired by 3AGameFactory-VFX.
///
/// Pure Dart (zero Flutter imports) so trees can be validated by CLI tools,
/// authored in the Game Builder, synced offline in `engine.json`, and compiled
/// deterministically by [VfxTreeExecutor] on Android.
class VfxEnvelope {
  const VfxEnvelope({
    this.start = 0.0,
    this.duration = 0.45,
    this.attack = 0.12,
    this.sustain = 0.25,
    this.curve = VfxCurve.easeOut,
    this.loop = false,
  });

  final double start;
  final double duration;
  final double attack;
  final double sustain;
  final VfxCurve curve;
  final bool loop;

  double evaluate(double elapsedSeconds) {
    if (elapsedSeconds < start || duration <= 0) return 0;
    var t = elapsedSeconds - start;
    if (loop) {
      t = t % duration;
    } else if (t >= duration) {
      return 0;
    }
    final norm = (t / duration).clamp(0.0, 1.0);
    final attackEnd = attack.clamp(0.0, 0.95);
    final sustainEnd = (attackEnd + sustain).clamp(attackEnd, 1.0);
    double raw;
    if (attackEnd > 0 && norm < attackEnd) {
      raw = norm / attackEnd;
    } else if (norm <= sustainEnd) {
      raw = 1.0;
    } else {
      final tail = (1.0 - sustainEnd).clamp(1e-6, 1.0);
      raw = 1.0 - ((norm - sustainEnd) / tail).clamp(0.0, 1.0);
    }
    return curve.apply(raw);
  }

  Map<String, Object?> toJson() => {
        'start': start,
        'duration': duration,
        'attack': attack,
        'sustain': sustain,
        'curve': curve.name,
        'loop': loop,
      };

  static VfxEnvelope fromJson(Map<String, dynamic> json) {
    double numOr(String key, double fallback, double min, double max) {
      final v = json[key];
      if (v is num && v.isFinite) return v.toDouble().clamp(min, max);
      return fallback;
    }

    return VfxEnvelope(
      start: numOr('start', 0.0, 0.0, 10.0),
      duration: numOr('duration', 0.45, 0.05, 10.0),
      attack: numOr('attack', 0.12, 0.0, 0.95),
      sustain: numOr('sustain', 0.25, 0.0, 1.0),
      curve: VfxCurve.values.firstWhere(
        (c) => c.name == json['curve'],
        orElse: () => VfxCurve.easeOut,
      ),
      loop: json['loop'] == true,
    );
  }
}

enum VfxKind { particle, ring, ribbon, slashArc, beam, groundDecal, screenPulse }

enum VfxSpace { local, world }

enum VfxBlend { normal, additive }

enum VfxShape { point, circle, cone, line }

enum VfxCurve {
  linear,
  easeIn,
  easeOut,
  easeInOut;

  double apply(double t) {
    final x = t.clamp(0.0, 1.0);
    return switch (this) {
      VfxCurve.linear => x,
      VfxCurve.easeIn => x * x,
      VfxCurve.easeOut => 1.0 - (1.0 - x) * (1.0 - x),
      VfxCurve.easeInOut => x < 0.5 ? 2 * x * x : 1 - ((-2 * x + 2) * (-2 * x + 2)) / 2,
    };
  }
}

class VfxElement {
  const VfxElement({
    required this.id,
    required this.kind,
    this.space = VfxSpace.world,
    this.blend = VfxBlend.additive,
    this.shape = VfxShape.point,
    this.envelope = const VfxEnvelope(),
    this.count = 1,
    this.radius = 1.0,
    this.speed = 0.0,
    this.spreadRad = 6.2831853,
    this.sizeStart = 6.0,
    this.sizeEnd = 1.0,
    this.colorStartArgb = 0xFF38BDF8,
    this.colorEndArgb = 0x007C3AED,
    this.spriteSlot,
  });

  static const int maxParticlesPerElement = 64;

  final String id;
  final VfxKind kind;
  final VfxSpace space;
  final VfxBlend blend;
  final VfxShape shape;
  final VfxEnvelope envelope;
  final int count;
  final double radius;
  final double speed;
  final double spreadRad;
  final double sizeStart;
  final double sizeEnd;
  final int colorStartArgb;
  final int colorEndArgb;
  final String? spriteSlot;

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'space': space.name,
        'blend': blend.name,
        'shape': shape.name,
        'envelope': envelope.toJson(),
        'count': count.clamp(1, maxParticlesPerElement),
        'radius': radius,
        'speed': speed,
        'spreadRad': spreadRad,
        'sizeStart': sizeStart,
        'sizeEnd': sizeEnd,
        'colorStart': '#${colorStartArgb.toRadixString(16).padLeft(8, '0').toUpperCase()}',
        'colorEnd': '#${colorEndArgb.toRadixString(16).padLeft(8, '0').toUpperCase()}',
        if (spriteSlot != null && spriteSlot!.isNotEmpty) 'spriteSlot': spriteSlot,
      };

  static int _parseArgb(Object? raw, int fallback) {
    if (raw is int) return raw;
    if (raw is String) {
      final clean = raw.replaceFirst('#', '').trim();
      final parsed = int.tryParse(clean, radix: 16);
      if (parsed != null) {
        return clean.length == 6 ? (0xFF000000 | parsed) : parsed;
      }
    }
    return fallback;
  }

  static VfxElement fromJson(Map<String, dynamic> json) {
    double numOr(String key, double fallback, double min, double max) {
      final v = json[key];
      if (v is num && v.isFinite) return v.toDouble().clamp(min, max);
      return fallback;
    }

    final rawCount = json['count'];
    final count = (rawCount is num && rawCount.isFinite)
        ? rawCount.toInt().clamp(1, maxParticlesPerElement)
        : 1;

    return VfxElement(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? (json['id'] as String).trim()
          : 'el',
      kind: VfxKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => VfxKind.particle,
      ),
      space: VfxSpace.values.firstWhere(
        (s) => s.name == json['space'],
        orElse: () => VfxSpace.world,
      ),
      blend: VfxBlend.values.firstWhere(
        (b) => b.name == json['blend'],
        orElse: () => VfxBlend.additive,
      ),
      shape: VfxShape.values.firstWhere(
        (s) => s.name == json['shape'],
        orElse: () => VfxShape.point,
      ),
      envelope: json['envelope'] is Map<String, dynamic>
          ? VfxEnvelope.fromJson(json['envelope'] as Map<String, dynamic>)
          : const VfxEnvelope(),
      count: count,
      radius: numOr('radius', 1.0, 0.0, 64.0),
      speed: numOr('speed', 0.0, 0.0, 64.0),
      spreadRad: numOr('spreadRad', 6.2831853, 0.0, 6.2831853),
      sizeStart: numOr('sizeStart', 6.0, 0.5, 256.0),
      sizeEnd: numOr('sizeEnd', 1.0, 0.0, 256.0),
      colorStartArgb: _parseArgb(json['colorStart'], 0xFF38BDF8),
      colorEndArgb: _parseArgb(json['colorEnd'], 0x007C3AED),
      spriteSlot: json['spriteSlot'] as String?,
    );
  }
}

class VfxEffectTree {
  const VfxEffectTree({
    required this.effectId,
    required this.elements,
    this.seed = 0,
  });

  static const int maxElements = 12;

  final String effectId;
  final List<VfxElement> elements;
  final int seed;

  double get totalDuration {
    var maxEnd = 0.0;
    for (final e in elements) {
      final end = e.envelope.start + e.envelope.duration;
      if (end > maxEnd) maxEnd = end;
    }
    return maxEnd;
  }

  Map<String, Object?> toJson() => {
        'effectId': effectId,
        'seed': seed,
        'elements': elements.take(maxElements).map((e) => e.toJson()).toList(),
      };

  static VfxEffectTree fromJson(Map<String, dynamic> json) {
    final id = (json['effectId'] as String?)?.trim() ?? '';
    if (id.isEmpty || !RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(id)) {
      throw FormatException('Invalid effectId: "$id"');
    }
    final rawElements = json['elements'];
    if (rawElements is! List || rawElements.isEmpty) {
      throw FormatException('VFX tree "$id" must have at least one element.');
    }
    if (rawElements.length > maxElements) {
      throw FormatException(
        'VFX tree "$id" exceeds max $maxElements elements (${rawElements.length}).',
      );
    }
    final parsed = <VfxElement>[];
    for (final entry in rawElements) {
      if (entry is! Map<String, dynamic>) {
        throw FormatException('VFX tree "$id" contains a non-object element.');
      }
      parsed.add(VfxElement.fromJson(entry));
    }
    final rawSeed = json['seed'];
    return VfxEffectTree(
      effectId: id,
      seed: rawSeed is int ? rawSeed : 0,
      elements: List.unmodifiable(parsed),
    );
  }

  /// Built-in Shadow Gates presets (available offline without external assets).
  static const Map<String, VfxEffectTree> builtInPresets = {
    'vfx.slash_arc': VfxEffectTree(
      effectId: 'vfx.slash_arc',
      seed: 11,
      elements: [
        VfxElement(
          id: 'arc',
          kind: VfxKind.slashArc,
          envelope: VfxEnvelope(duration: 0.22, attack: 0.1, sustain: 0.25),
          radius: 2.2,
          spreadRad: 1.9,
          sizeStart: 12,
          sizeEnd: 2,
          colorStartArgb: 0xFF7DD3FC,
          colorEndArgb: 0x0038BDF8,
        ),
        VfxElement(
          id: 'sparks',
          kind: VfxKind.particle,
          shape: VfxShape.cone,
          envelope: VfxEnvelope(duration: 0.30, attack: 0.05, sustain: 0.2),
          count: 10,
          speed: 6.5,
          spreadRad: 1.4,
          sizeStart: 4,
          sizeEnd: 0.5,
          colorStartArgb: 0xFFE0F2FE,
          colorEndArgb: 0x006366F1,
        ),
      ],
    ),
    'vfx.dash_trail': VfxEffectTree(
      effectId: 'vfx.dash_trail',
      seed: 17,
      elements: [
        VfxElement(
          id: 'after_mist',
          kind: VfxKind.particle,
          shape: VfxShape.line,
          envelope: VfxEnvelope(duration: 0.34, attack: 0.08, sustain: 0.25),
          count: 12,
          speed: 2.2,
          sizeStart: 9,
          sizeEnd: 2,
          colorStartArgb: 0xCC7C3AED,
          colorEndArgb: 0x001E1B4B,
        ),
      ],
    ),
    'vfx.monarch_domain': VfxEffectTree(
      effectId: 'vfx.monarch_domain',
      seed: 29,
      elements: [
        VfxElement(
          id: 'shock_ring',
          kind: VfxKind.ring,
          envelope: VfxEnvelope(duration: 0.65, attack: 0.08, sustain: 0.3),
          radius: 5.5,
          sizeStart: 10,
          sizeEnd: 2,
          colorStartArgb: 0xFFA78BFA,
          colorEndArgb: 0x004C1D95,
        ),
        VfxElement(
          id: 'decal',
          kind: VfxKind.groundDecal,
          envelope: VfxEnvelope(duration: 0.90, attack: 0.1, sustain: 0.5),
          radius: 5.0,
          colorStartArgb: 0x664C1D95,
          colorEndArgb: 0x001E1B4B,
        ),
        VfxElement(
          id: 'pulse',
          kind: VfxKind.screenPulse,
          envelope: VfxEnvelope(duration: 0.24, attack: 0.1, sustain: 0.2),
          colorStartArgb: 0x338B5CF6,
          colorEndArgb: 0x00000000,
        ),
      ],
    ),
    'vfx.arise_burst': VfxEffectTree(
      effectId: 'vfx.arise_burst',
      seed: 43,
      elements: [
        VfxElement(
          id: 'pillar',
          kind: VfxKind.beam,
          envelope: VfxEnvelope(duration: 0.72, attack: 0.12, sustain: 0.4),
          sizeStart: 28,
          sizeEnd: 6,
          colorStartArgb: 0xCC38BDF8,
          colorEndArgb: 0x006D28D9,
        ),
        VfxElement(
          id: 'souls',
          kind: VfxKind.particle,
          shape: VfxShape.circle,
          envelope: VfxEnvelope(duration: 0.85, attack: 0.1, sustain: 0.35),
          count: 18,
          radius: 1.6,
          speed: 3.4,
          sizeStart: 5,
          sizeEnd: 1,
          colorStartArgb: 0xFF67E8F9,
          colorEndArgb: 0x004C1D95,
        ),
      ],
    ),
  };
}
