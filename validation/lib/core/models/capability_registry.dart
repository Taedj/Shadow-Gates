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

  static const List<CapabilityField> all = [
    mapRulesSpeed,
  ];

  static Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'capabilities': [for (final field in all) field.toJson()],
  };
}
