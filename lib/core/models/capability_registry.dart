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
      id: 'prop.sharedHitbox', path: 'maps.<mapId>.solids[].templateId', type: 'shapeId',
      defaultValue: null, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Share local ground geometry across placed objects. Detach a copy to edit independently.',
      helpAr: 'شارك شكل التصادم بين العناصر وافصل نسخة لتعديلها بمفردها.',
    ),
    CapabilityField(
      id: 'map.surface', path: 'maps.<mapId>.solids[].surface', type: 'enum',
      defaultValue: null, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Paint mud, ice or grass on a closed terrain mask. The last mask wins.',
      helpAr: 'ارسم الطين أو الجليد أو العشب داخل قناع مغلق. الأولوية لآخر قناع.',
    ),
    CapabilityField(
      id: 'encounter.layout', path: 'waves.<rank>.layout', type: 'enum',
      defaultValue: 'standard', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Choose the standard pillars, two lanes or an open arena.',
      helpAr: 'اختر الأعمدة المعتادة أو صفّين أو ساحة مفتوحة.',
    ),
    CapabilityField(
      id: 'encounter.entrance', path: 'waves.<rank>.entrance', type: 'timedEntrance',
      defaultValue: null, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Choose a clear spawn and set the open and closed durations in seconds.',
      helpAr: 'اختر نقطة ظهور خالية وحدد مدتي الفتح والإغلاق بالثواني.',
    ),
    CapabilityField(
      id: 'class.design', path: 'classDesigns.<id>', type: 'classDesign',
      defaultValue: null, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Set a base class, level requirement and attack bonus.',
      helpAr: 'اختر فئة أساسية ومستوى الفتح ومكافأة الهجوم.',
    ),
    CapabilityField(
      id: 'forge.design', path: 'gearDesigns.<id>', type: 'gearDesign',
      defaultValue: null, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Add a named choice to a rarity recipe and optionally select a set.',
      helpAr: 'أضف خيارًا باسم لوصفة ندرة واختر مجموعة عند الحاجة.',
    ),
    CapabilityField(
      id: 'gear.set', path: 'gearSets.<id>', type: 'gearSet',
      defaultValue: null, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Equip two to six pieces to unlock a defense bonus.',
      helpAr: 'جهّز قطعتين إلى ست قطع لفتح مكافأة الدفاع.',
    ),
    CapabilityField(
      id: 'story.event', path: 'systemMessages[].eventTrigger', type: 'enum',
      defaultValue: null, support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Show a one-time message and grant gold or keys on a map visit or progress threshold.',
      helpAr: 'اعرض رسالة وامنح الذهب أو المفاتيح مرة واحدة عند زيارة خريطة أو تحقيق هدف.',
    ),
    CapabilityField(
      id: 'hud.theme', path: 'hudTheme', type: 'enum',
      defaultValue: 'standard', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Apply a theme to HUD controls and the quick menu.',
      helpAr: 'اختر سمة لأزرار الواجهة والقائمة السريعة.',
    ),
    CapabilityField(
      id: 'hud.menu', path: 'menuOrder', type: 'enum',
      defaultValue: 'standard', support: CapabilitySupport.live, minBuild: '1.0.15+16',
      helpEn: 'Place Gates, Character or Forge first in the quick menu.',
      helpAr: 'ابدأ القائمة السريعة بالبوابات أو الشخصية أو الحدادة.',
    ),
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
      id: 'encounter.roaming', path: 'waves.<rank>.entrance.alternatives', type: 'gateLocations',
      defaultValue: [], support: CapabilitySupport.live, minBuild: '1.0.16+17',
      helpEn: 'Place one Gate per rank. Choose weighted replacement spawns and a delay after each clear.',
      helpAr: 'ضع بوابة لكل رتبة واختر نقاطًا بديلة بأوزان ووقت انتظار بعد كل اجتياز.',
    ),
    CapabilityField(
      id: 'encounter.guide', path: 'waves.<rank>.entrance.guide', type: 'gateFare',
      defaultValue: {}, support: CapabilitySupport.live, minBuild: '1.0.16+17',
      helpEn: 'Assign a Main City NPC and a fare in Silver or Gold. Travel ends outside the Gate.',
      helpAr: 'عيّن دليلًا في المدينة وحدد الأجرة بالفضة أو الذهب. تنتهي الرحلة خارج البوابة.',
    ),
    CapabilityField(
      id: 'encounter.dungeon', path: 'waves.<rank>.dungeon', type: 'dungeonRoute',
      defaultValue: {}, support: CapabilitySupport.live, minBuild: '1.0.16+17',
      helpEn: 'Choose a private Scene map. Assign a spawn per wave, a checkpoint, boss, exit and optional rescue.',
      helpAr: 'اختر خريطة زنزانة وحدّد نقطة لكل موجة ونقطة حفظ وزعيمًا ومخرجًا وإنقاذًا اختياريًا.',
    ),
    CapabilityField(
      id: 'tower.arena', path: 'towerBands.<id>.arena', type: 'towerArena',
      defaultValue: {}, support: CapabilitySupport.live, minBuild: '1.0.17+18',
      helpEn: 'Use a private Scene map with a start, up to 12 enemy spawns and a separate boss spawn. Keep every path from start clear.',
      helpAr: 'اختر خريطة مشهد خاصة فيها بداية وحتى 12 نقطة للأعداء ونقطة منفصلة للزعيم. أبقِ المسارات من البداية سالكة.',
    ),
    CapabilityField(
      id: 'tower.bands', path: 'towerBands.<id>', type: 'towerBand',
      defaultValue: {}, support: CapabilitySupport.live, minBuild: '1.0.17+18',
      helpEn: 'Choose a rank, arena and scaling for a floor range. A single-floor rule takes priority.',
      helpAr: 'اختر الرتبة والساحة والتحجيم لنطاق من الطوابق. تسود قاعدة الطابق المفرد.',
    ),
    CapabilityField(
      id: 'encounter.trialReport', path: 'waves.<rank>.dungeon.trialQuestId', type: 'string',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.17+18',
      helpEn: 'Choose a report for this dungeon as a second route to the next rank. Both routes share one XP award.',
      helpAr: 'اختر تقريرًا لهذه الزنزانة كطريق آخر للرتبة التالية. يشترك المساران في مكافأة خبرة واحدة.',
    ),
    CapabilityField(
      id: 'encounter.fieldTrial', path: 'waves.<rank>.dungeon.trialCampId', type: 'string',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.17+18',
      helpEn: 'Exit the dungeon and clear this camp with its clues to meet the next rank’s clear requirement.',
      helpAr: 'اخرج من الزنزانة وأكمل المعسكر وأدلته لاستيفاء شرط الاجتياز للرتبة التالية.',
    ),
    CapabilityField(
      id: 'encounter.trialXp', path: 'waves.<rank>.dungeon.trialXp', type: 'integer',
      min: 0, max: 10000000,
      defaultValue: 0, support: CapabilitySupport.live, minBuild: '1.0.17+18',
      helpEn: 'Grant XP once up to the next rank’s level. Zero grants only the trial credit.',
      helpAr: 'امنح الخبرة مرة واحدة حتى مستوى الرتبة التالية. الصفر يسجل النجاح فقط.',
    ),
    CapabilityField(
      id: 'quest.reportDungeon', path: 'quests[].metric', type: 'enum',
      defaultValue: 'reportDungeon', support: CapabilitySupport.live, minBuild: '1.0.16+17',
      helpEn: 'Return to the scout after exiting the selected dungeon to receive the reward once.',
      helpAr: 'عد إلى الكشاف بعد الخروج من الزنزانة المختارة لتحصل على المكافأة مرة واحدة.',
    ),
    CapabilityField(
      id: 'encounter.camps', path: 'camps.<id>', type: 'encounter',
      defaultValue: {}, support: CapabilitySupport.live, minBuild: '1.0.16+17',
      helpEn: 'Bind packs and the camp center to Scene spawns. Link a quest to track clues and first clear.',
      helpAr: 'اربط المجموعات ومركز المعسكر بنقاط المشهد. اربط مهمة لتتبع الأدلة وأول انتصار.',
    ),
    CapabilityField(
      id: 'camp.captainEnabled', path: 'camps.<id>.captainEnabled', type: 'boolean',
      defaultValue: true, support: CapabilitySupport.live, minBuild: '1.0.20+21',
      helpEn: 'Choose No captain to clear the camp after the final pack and reinforcements.',
      helpAr: 'اختر بلا قائد لتطهير المعسكر بعد هزيمة آخر مجموعة والتعزيزات.',
    ),
    CapabilityField(
      id: 'quest.campId', path: 'quests[].campId', type: 'string',
      defaultValue: '', support: CapabilitySupport.live, minBuild: '1.0.16+17',
      helpEn: 'Choose an active camp. The quest counts unique clues and clearing the camp, even before meeting the scout.',
      helpAr: 'اختر معسكرًا نشطًا. تُحتسب الأدلة المختلفة وتطهير المعسكر حتى قبل لقاء الكشاف.',
    ),
    CapabilityField(
      id: 'quest.gateRank', path: 'quests[].gateRank', type: 'enum',
      defaultValue: 'e', support: CapabilitySupport.live, minBuild: '1.0.16+17',
      helpEn: 'Clear Gates by rank counts saved clears for the selected rank, including earlier exploration.',
      helpAr: 'يحتسب عداد الرتبة البوابات المكتملة من الرتبة المختارة، بما فيها ما أُنجز أثناء الاستكشاف السابق.',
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
