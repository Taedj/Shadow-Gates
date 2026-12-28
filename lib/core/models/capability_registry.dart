/// Typed capability contract shared between the Android runtime, validators,
/// and the generated Game Builder metadata (`tool/world_editor/capabilities.generated.json`).
enum CapabilitySupport { live, metadataOnly, planned }

class CapabilityField {
  const CapabilityField({
    required this.id,
    required this.path,
    required this.type,
    required this.defaultValue,
    required this.support,
    required this.minBuild,
    required this.helpEn,
    required this.helpAr,
    this.min,
    this.max,
  });

  final String id;
  final String path;
  final String type;
  final Object defaultValue;
  final double? min;
  final double? max;
  final CapabilitySupport support;
  final String minBuild;
  final String helpEn;
  final String helpAr;

  double validateDouble(Object? raw) {
    final value = raw ?? defaultValue;
    if (value is! num || !value.isFinite) {
      throw FormatException('Invalid numeric value for $id: $value');
    }
    final d = value.toDouble();
    if ((min != null && d < min!) || (max != null && d > max!)) {
      throw FormatException(
        'Value for $id out of range [${min ?? '-inf'}, ${max ?? 'inf'}]: $d',
      );
    }
    return d;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'path': path,
    'type': type,
    'default': defaultValue,
    if (min != null) 'min': min,
    if (max != null) 'max': max,
    'support': support.name,
    'minBuild': minBuild,
    'helpEn': helpEn,
    'helpAr': helpAr,
  };
}

class CapabilityRegistry {
  static const int schemaVersion = 1;

  static const CapabilityField mapRulesSpeed = CapabilityField(
    id: 'map.rules.speed',
    path: 'maps.<mapId>.rules.speed',
    type: 'number',
    defaultValue: 1.0,
    min: 0.1,
    max: 5.0,
    support: CapabilitySupport.live,
    minBuild: '1.0.4+5',
    helpEn: 'Walk and dash speed multiplier for this map (0.1–5.0, default 1.0).',
    helpAr: 'مضاعف سرعة المشي والاندفاع لهذه الخريطة (0.1–5.0، الافتراضي 1.0).',
  );

  static const propRotationX = CapabilityField(
    id: 'prop.rotation.x',
    path: 'maps.<mapId>.objects.<id>.rotationX',
    type: 'number',
    defaultValue: 0.0,
    min: -360,
    max: 360,
    support: CapabilitySupport.live,
    minBuild: '1.0.11+12',
    helpEn: 'Tilt the artwork about its horizontal axis at the ground anchor.',
    helpAr: 'أمل الصورة حول محورها الأفقي عند نقطة ارتكازها على الأرض.',
  );

  static const propRotationY = CapabilityField(
    id: 'prop.rotation.y',
    path: 'maps.<mapId>.objects.<id>.rotationY',
    type: 'number',
    defaultValue: 0.0,
    min: -360,
    max: 360,
    support: CapabilitySupport.live,
    minBuild: '1.0.11+12',
    helpEn: 'Turn the artwork about its upright axis at the ground anchor.',
    helpAr: 'أدر الصورة حول محورها الرأسي عند نقطة ارتكازها على الأرض.',
  );

  static const actorFacing = CapabilityField(
    id: 'actor.sprite.facing',
    path: 'assets.<slotId>.spriteSheet.stateFrames.<action>_<direction>',
    type: 'frameIndices',
    defaultValue: <int>[],
    support: CapabilitySupport.live,
    minBuild: '1.0.11+12',
    helpEn: 'Map separate front, back and side frames in the master sheet.',
    helpAr: 'عيّن إطارات مستقلة للأمام والخلف والجانبين في لوحة الحركات.',
  );

  static const List<CapabilityField> all = [
    mapRulesSpeed,
    propRotationX,
    propRotationY,
    actorFacing,
  ];

  static Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'capabilities': [for (final field in all) field.toJson()],
  };
}
