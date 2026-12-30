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
  final Object? defaultValue;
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
    CapabilityField(
      id: 'prefab.retired', path: 'prefabs.<id>.retired', type: 'boolean',
      defaultValue: false, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Hide the template from new choices and retain its existing references.',
      helpAr: 'أخفِ القالب من الاختيارات الجديدة مع الإبقاء على الروابط الحالية.',
    ),
    CapabilityField(
      id: 'encounter.seed', path: 'waves.<rank>.layoutSeed', type: 'integer',
      defaultValue: null, min: 0, max: 2147483647, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Repeat pillar placement or leave the seed blank for random layouts.',
      helpAr: 'ثبّت مواضع الأعمدة أو اترك البذرة فارغة للتوزيع العشوائي.',
    ),
    CapabilityField(
      id: 'skill.pattern', path: 'skills.<id>.pattern', type: 'enum',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Choose a strike, volley, burst or heal on a bound attack.',
      helpAr: 'اختر ضربة أو مقذوفات أو انفجاراً أو شفاءً لزر هجوم مرتبط.',
    ),
    CapabilityField(
      id: 'skill.classCap', path: 'skills.<node>.classCaps.<class>', type: 'integer',
      defaultValue: null, min: 1, max: 50, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Set a class limit or use the shared cap. Earned ranks are saved.',
      helpAr: 'حدّد سقف الفئة أو استخدم الحد العام. تبقى الرتب المكتسبة محفوظة.',
    ),
    CapabilityField(
      id: 'skill.prerequisite', path: 'skills.<node>.requiresNode', type: 'skillNode',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Require one rank in an earlier node before buying another rank.',
      helpAr: 'اشترط رتبة واحدة في مهارة سابقة قبل شراء رتبة جديدة.',
    ),
    CapabilityField(
      id: 'forge.quality', path: 'forge.<rarity>.qualityPct', type: 'integer',
      defaultValue: null, min: 80, max: 120, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Fix crafted gear quality or leave it random.',
      helpAr: 'ثبّت جودة العتاد المصنوع أو اتركها عشوائية.',
    ),
    CapabilityField(
      id: 'quest.revealGate', path: 'quests[].revealGate', type: 'mapGate',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Reveal a shortcut on claim. Keep another route to the destination.',
      helpAr: 'أظهر بوابة بعد الاستلام مع الاحتفاظ بمسار بديل إلى الوجهة.',
    ),
    CapabilityField(
      id: 'hud.anchors', path: 'hudAnchors.<action>', type: 'normalizedPoint',
      defaultValue: null, min: 0, max: 1, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Drag a button or joystick. Overlap restores the automatic layout.',
      helpAr: 'اسحب الزر أو عصا الحركة. يعيد التداخل التخطيط التلقائي.',
    ),
    CapabilityField(
      id: 'hud.largeLabels', path: 'largeActionLabels', type: 'boolean',
      defaultValue: false, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Increase combat action label size by 30%.',
      helpAr: 'كبّر عناوين أزرار القتال بنسبة 30٪.',
    ),
    CapabilityField(
      id: 'prefab.inherits', path: 'prefabs.<id>.inherits', type: 'prefabId',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Choose a combat parent. Blank fields follow its current values.',
      helpAr: 'اختر قالباً أساسياً للقتال. تتبع الحقول الفارغة قيمه الحالية.',
    ),
    CapabilityField(
      id: 'story.codex', path: 'systemMessages[].inCodex', type: 'boolean',
      defaultValue: false, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Add a bilingual message to the Codex.',
      helpAr: 'أضف رسالة باللغتين إلى الموسوعة.',
    ),
    CapabilityField(
      id: 'story.achievement', path: 'systemMessages[].achievement', type: 'boolean',
      defaultValue: false, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Use a progress counter and a one-time achievement reward.',
      helpAr: 'اختر عداد تقدم ومكافأة إنجاز لمرة واحدة.',
    ),
    CapabilityField(
      id: 'map.landmarks', path: 'maps.<mapId>.landmarks', type: 'landmarkMap',
      defaultValue: {}, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Place up to 32 named landmarks in a compatible dev bundle.',
      helpAr: 'ضع حتى 32 معلماً مسمى في حزمة تطوير متوافقة.',
    ),
    CapabilityField(
      id: 'zone.gameplay', path: 'maps.<mapId>.solids[].gameplay', type: 'boolean',
      defaultValue: false, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Enable a safe zone or name an NPC trigger or spawn zone with its prefab ID.',
      helpAr: 'فعّل منطقة آمنة أو سمّ منطقة الحوار أو الظهور بمعرّف قالب الشخصية.',
    ),
    CapabilityField(
      id: 'npc.interaction', path: 'prefabs.<id>.interactive', type: 'boolean',
      defaultValue: false, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Select a map, named spawn and message for a one-time conversation.',
      helpAr: 'اختر الخريطة ونقطة الظهور والرسالة لحوار مرة واحدة.',
    ),
    CapabilityField(
      id: 'encounter.waves', path: 'waves.<rank>', type: 'encounter',
      defaultValue: {}, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Activate waves independently for Gates and the Tower.',
      helpAr: 'فعّل الموجات للبوابات والبرج بشكل مستقل.',
    ),
    CapabilityField(
      id: 'skill.binding', path: 'skillBindings.<action>', type: 'skillId',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Bind one skill variant per combat action.',
      helpAr: 'اربط نسخة مهارة واحدة بكل زر قتال.',
    ),
    CapabilityField(
      id: 'forge.slot', path: 'forge.<rarity>.slot', type: 'equipmentSlot',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Choose a gear slot or leave it random.',
      helpAr: 'اختر خانة عتاد أو اتركها عشوائية.',
    ),
    CapabilityField(
      id: 'shop.keyPackCost', path: 'keyPackCost', type: 'integer',
      defaultValue: 40, min: 1, max: 1000000, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Set the crystal cost for five keys.',
      helpAr: 'حدد تكلفة خمسة مفاتيح بالكريستال.',
    ),
    CapabilityField(
      id: 'quest.enabled', path: 'quests[].enabled', type: 'boolean',
      defaultValue: false, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Count lifetime progress and pay once per save.',
      helpAr: 'احسب التقدم الإجمالي وامنح المكافأة مرة واحدة لكل حفظ.',
    ),
    CapabilityField(
      id: 'hud.preset', path: 'hudPreset', type: 'enum',
      defaultValue: 'standard', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Reverse secondary button order while keeping touch targets fixed.',
      helpAr: 'اعكس ترتيب الأزرار الثانوية مع تثبيت مواضع اللمس.',
    ),
  ];

  static Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'capabilities': [for (final field in all) field.toJson()],
  };
}
