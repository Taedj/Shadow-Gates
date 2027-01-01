'use strict';

// Shadow Gates Visual Game Engine Studio:
// 1. Prefabs & Skills — assemble Hunter/Monster prefabs (atlas, hitbox, stats, VFX, SFX)
//    and visual Skill definitions (cooldown, range, damage %, animation state, VFX, SFX).
// 2. Waves & Bosses — visually compose Gate E..RED waves, elites, miniBosses, maxAlive caps,
//    and strictly descending boss HP phase thresholds.
// 3. Story & Quests — author full-screen System Messages and Quests in AR/EN with live preview.
// 4. + New Map & Door Linker — create custom maps and link doors inside the existing world editor.

const DEFAULT_ENGINE_DATA = {
  schemaVersion: 1,
  revision: 1,
  prefabs: {
    'char.hunter.novice': {
      kind: 'hunter',
      labelEn: 'Hunter: Novice',
      labelAr: 'صياد: مبتدئ',
      assetSlot: 'char.hunter.novice',
      hitboxRadius: 0.45,
      baseHp: 120,
      baseDmg: 18,
      speed: 5.2,
      vfxSlot: 'vfx.slash_arc',
      sfxClip: 'slash'
    },
    'enemy.goblin': {
      kind: 'monster',
      labelEn: 'Goblin Stalker',
      labelAr: 'غوبلن متسلل',
      assetSlot: 'enemy.goblin',
      hitboxRadius: 0.42,
      baseHp: 58,
      baseDmg: 11,
      speed: 2.45,
      vfxSlot: 'vfx.hit_spark',
      sfxClip: 'crit'
    },
    'enemy.boss': {
      kind: 'boss',
      labelEn: 'Gate Sovereign',
      labelAr: 'سيد البوابة',
      assetSlot: 'enemy.boss',
      hitboxRadius: 0.85,
      baseHp: 480,
      baseDmg: 34,
      speed: 2.05,
      vfxSlot: 'vfx.boss_enrage',
      sfxClip: 'domain'
    }
  },
  skills: {
    skill_slash: {
      labelEn: 'Ruler Slash',
      labelAr: 'ضربة الحاكم',
      cooldown: 0.45,
      range: 2.55,
      damagePct: 115,
      animState: 'skill_slash',
      vfxSlot: 'vfx.slash_arc',
      sfxClip: 'slash'
    },
    skill_dash: {
      labelEn: 'Shadow Step',
      labelAr: 'خطوة الظل',
      cooldown: 1.6,
      range: 4.0,
      damagePct: 0,
      animState: 'dash',
      vfxSlot: 'vfx.dash_trail',
      sfxClip: 'dash'
    },
    skill_storm: {
      labelEn: 'Dagger Storm',
      labelAr: 'عاصفة الخناجر',
      cooldown: 4.5,
      range: 8.0,
      damagePct: 72,
      animState: 'skill_storm',
      vfxSlot: 'vfx.dagger_storm',
      sfxClip: 'crit'
    },
    skill_domain: {
      labelEn: 'Monarch Domain',
      labelAr: 'نطاق الملك',
      cooldown: 9.0,
      range: 5.5,
      damagePct: 185,
      animState: 'skill_domain',
      vfxSlot: 'vfx.monarch_domain',
      sfxClip: 'domain'
    }
  },
  waves: {
    e: {
      bossId: 'enemy.boss',
      bossPhases: [0.7, 0.35],
      waves: [
        {enemies: [{id: 'goblin', count: 4}], eliteCount: 0, miniBossId: '', maxAlive: 8},
        {enemies: [{id: 'goblin', count: 3}, {id: 'archer', count: 2}], eliteCount: 1, miniBossId: '', maxAlive: 8},
        {enemies: [{id: 'brute', count: 2}, {id: 'archer', count: 2}], eliteCount: 1, miniBossId: '', maxAlive: 8},
        {enemies: [{id: 'goblin', count: 2}], eliteCount: 0, miniBossId: 'boss', maxAlive: 6}
      ]
    },
    d: {
      bossId: 'enemy.boss',
      bossPhases: [0.65, 0.3],
      waves: [
        {enemies: [{id: 'spider', count: 5}], eliteCount: 1, miniBossId: '', maxAlive: 10},
        {enemies: [{id: 'spider', count: 4}, {id: 'archer', count: 2}], eliteCount: 1, miniBossId: '', maxAlive: 10}
      ]
    }
  },
  systemMessages: [
    {
      id: 'msg_prologue',
      titleEn: 'PROLOGUE :: AWAKENING',
      titleAr: 'التمهيد :: اليقظة',
      bodyEn: 'Clear the E-Rank Goblin Gate to awaken your power.',
      bodyAr: 'طهّر بوابة الغوبلن رتبة E لإيقاظ قوتك.'
    },
    {
      id: 'msg_boss_enrage',
      titleEn: 'ACT I :: GATE SOVEREIGN',
      titleAr: 'الفصل الأول :: سيد البوابة',
      bodyEn: 'The dungeon ruler awakens! Watch the ground for red slam rings.',
      bodyAr: 'استيقظ حاكم الزنزانة! راقب الأرض لتفادي حلقات الضربات الحمراء.'
    }
  ],
  quests: [
    {
      id: 'q_gather_storm',
      metric: 'clearGates',
      titleEn: 'Gather Before the Storm',
      titleAr: 'الاستعداد قبل العاصفة',
      objectiveEn: 'Clear 2 Gates',
      objectiveAr: 'أنهِ بوابتين',
      targetCount: 2,
      rewardGold: 500,
      rewardShards: 15,
      rewardKeys: 2
    }
  ]
};

let engineData = structuredClone(DEFAULT_ENGINE_DATA);
let engineSubTab = 'prefabs'; // 'prefabs' | 'skills' | 'hud'
let selectedPrefabId = 'char.hunter.novice';
let selectedSkillId = 'skill_slash';
let selectedWaveGate = 'e';
let selectedTowerBand = null;
let towerPreviewFloor = 1;
let selectedCampId = null;
let selectedDungeonSiteId = null;
let guidedEncounterOpen = false;
let guidedEncounterType = 'camp'; // 'camp' | 'dungeon'
let guidedEncounterPreset = '0'; // '' (blank) | index in encounterExamples
let guidedEncounterReturn = null; // {type, id, rank, mapId}
let selectedStoryTab = 'messages'; // 'messages' | 'quests'
let selectedMessageIdx = 0;
let selectedQuestIdx = 0;

function isEngineMode() {
  return mode === 'prefabs' || mode === 'waves' || mode === 'quests';
}

const enemyBehaviors = ['goblin', 'archer', 'brute', 'frostElf', 'spider', 'serpent', 'wisp', 'wolf', 'golem', 'wraith', 'boss'];
const monsterExamples = [
  {name: ['Trail lookout', 'كشّاف الدرب'], help: ['A nimble melee monster. Give it room to close in.', 'وحش اشتباك سريع. اترك له مساحة ليقترب.'],
    fields: {kind: 'monster', behavior: 'goblin', baseHp: 75, baseDmg: 12, speed: 3}},
  {name: ['Ridge archer', 'رامي الحافة'], help: ['A ranged monster. Place it across a clear lane.', 'وحش بعيد المدى. ضعه أمام ممر مفتوح.'],
    fields: {kind: 'monster', behavior: 'archer', baseHp: 65, baseDmg: 11, speed: 2.2}},
  {name: ['Stone captain', 'قائد الحجر'], help: ['A boss for the Captain or Boss field. Check its health phases in the encounter.', 'زعيم لخانة القائد أو الزعيم. تحقق من مراحل صحته في المواجهة.'],
    fields: {kind: 'boss', behavior: 'boss', baseHp: 240, baseDmg: 20, speed: 1.7}}
];
const encounterExamples = [
  {name: ['Lookout patrol', 'دورية الكشّافة'], help: ['Two melee enemies and one archer. Start with open ground.', 'وحشا اشتباك ورامٍ واحد. ابدأ في أرض مفتوحة.'],
    enemies: [{id: 'goblin', count: 2}, {id: 'archer', count: 1}], maxAlive: 3},
  {name: ['Bridge ambush', 'كمين الجسر'], help: ['Two spiders and two archers. Only two enemies are active at once.', 'عنكبوتان وراميان. يقاتل وحشان فقط في الوقت نفسه.'],
    enemies: [{id: 'spider', count: 2}, {id: 'archer', count: 2}], maxAlive: 2},
  {name: ['Heavy guard', 'الحرس الثقيل'], help: ['A brute and two goblins. Use this as a tougher room before the boss.', 'وحش ضخم وغولان. استخدمها غرفةً أصعب قبل الزعيم.'],
    enemies: [{id: 'brute', count: 1}, {id: 'goblin', count: 2}], maxAlive: 3}
];

function exampleWave({enemies, maxAlive}) {
  return {enemies: structuredClone(enemies), maxAlive};
}

function renderExamples(wrap, title, instructions, examples, applyLabel, apply) {
  const panel = document.createElement('details');
  panel.className = 'eng-card example-panel';
  panel.innerHTML = `<summary>${tr(...title)}</summary><p>${tr(...instructions)}</p>`;
  const row = document.createElement('div');
  row.className = 'example-row';
  const picker = document.createElement('select');
  picker.setAttribute('aria-label', tr(...title));
  examples.forEach((example, i) => picker.add(new Option(tr(...example.name), String(i))));
  const preview = document.createElement('p');
  preview.setAttribute('aria-live', 'polite');
  const shuffle = document.createElement('button');
  shuffle.type = 'button';
  shuffle.textContent = tr('Random example', 'مثال عشوائي');
  const use = document.createElement('button');
  use.type = 'button';
  use.className = 'primary';
  use.textContent = tr(...applyLabel);
  function show() {
    const example = examples[Number(picker.value)];
    const mob = example.fields;
    const values = mob ? [mob.behavior, tr('HP ', 'صحة ') + mob.baseHp,
      tr('Damage ', 'ضرر ') + mob.baseDmg, tr('Speed ', 'سرعة ') + mob.speed] :
      example.enemies.map(enemy => enemy.id + ' × ' + enemy.count)
        .concat(tr('Max Alive ', 'الحد الأقصى ') + example.maxAlive);
    preview.textContent = tr(...example.help) + ' ' + values.join(' · ');
  }
  picker.onchange = show;
  shuffle.onclick = () => {
    const offset = 1 + Math.floor(Math.random() * (examples.length - 1));
    picker.value = String((Number(picker.value) + offset) % examples.length);
    show();
  };
  use.onclick = () => apply(examples[Number(picker.value)]);
  show();
  row.append(picker, shuffle, use);
  panel.append(row, preview);
  wrap.append(panel);
}

function createMonsterExample(example) {
  const id = unusedEngineId(engineData.prefabs, 'enemy.example_' + example.fields.behavior.toLowerCase());
  engineData.prefabs[id] = {
    ...example.fields, labelEn: example.name[0], labelAr: example.name[1]
  };
  selectedPrefabId = id;
  refreshEngineStudio();
  studioMessage(tr('Prefab created. Choose it by name in Waves.', 'أُنشئ القالب في المسودة. اختره بالاسم في الموجات.'));
}

const skillActions = {
  slash: ['Slash', 'الضربة'], dash: ['Dash · movement only', 'اندفاع · حركة فقط'],
  storm: ['Storm · per dagger', 'العاصفة · لكل خنجر'], monarchBurst: ['Domain', 'النطاق']
};
const skillPatterns = {
  cone: ['Frontal strike', 'ضربة أمامية'], volley: ['Six projectiles', 'ستة مقذوفات'],
  burst: ['Area burst', 'انفجار دائري'], heal: ['Self heal', 'شفاء ذاتي']
};
const achievementMetrics = {
  level: ['Level', 'المستوى'], totalGates: ['Gates cleared', 'البوابات المكتملة'],
  enemiesSlain: ['Enemies slain', 'الأعداء المهزومون'], shadowsExtracted: ['Shadows extracted', 'الظلال المستخرجة'],
  bestTowerFloor: ['Highest Tower floor', 'أعلى طابق في البرج'], dailyStreak: ['Daily streak', 'الأيام المتتالية'],
  itemsCrafted: ['Gear crafted', 'العتاد المصنوع']
};

function effectivePrefab(prefabs, id) {
  const seen = new Set();
  const kind = prefabs[id]?.kind ?? 'monster';
  const values = {};
  const chain = [];
  let current = id;
  while (current != null) {
    if (typeof current !== 'string' || !Object.hasOwn(prefabs, current) || seen.has(current) ||
        (prefabs[current].kind ?? 'monster') !== kind ||
        (current !== id && !['monster', 'boss'].includes(kind))) {
      throw Error(tr('Check prefab inheritance: ', 'راجع تسلسل القوالب: ') + id);
    }
    seen.add(current);
    chain.push(prefabs[current]);
    const base = current.replace(/^enemy\./, '');
    if (prefabs[current].inherits == null && enemyBehaviors.includes(base)) values.behavior = base;
    current = prefabs[current].inherits;
  }
  for (const row of chain.reverse()) {
    for (const key of ['behavior', 'assetSlot', 'hitboxRadius', 'baseHp', 'baseDmg', 'speed', 'vfxSlot', 'sfxClip']) {
      if (row[key] != null && row[key] !== '') values[key] = row[key];
    }
  }
  if (kind === 'monster' || kind === 'boss') values.behavior ??= kind === 'boss' ? 'boss' : 'goblin';
  return {...values, kind};
}
const questMetrics = {
  reportDungeon: ['Report dungeon to scout · 17+', 'إبلاغ الكشّاف بعد الزنزانة · 17+'],
  clearCamp: ['Camp clues and clear · 17+', 'أدلة المعسكر وتطهيره · 17+'],
  clearGateRank: ['Clear Gates by rank · 17+', 'إنهاء بوابات حسب الرتبة · 17+'],
  gatherNodes: ['Gather nodes', 'جمع الموارد'], slayEnemies: ['Defeat enemies', 'هزيمة الأعداء'],
  clearGates: ['Clear Gates', 'إنهاء البوابات'], spendStats: ['Spend stat points', 'إنفاق نقاط السمات'],
  extractShadows: ['Extract shadows', 'استخراج الظلال'], craftGear: ['Craft gear', 'صنع العتاد'],
  clearDCGate: ['Clear D or C Gates', 'إنهاء بوابات D أو C'], clearRedGate: ['Clear Red Gates', 'إنهاء البوابات الحمراء']
};

function engineOptions(choices, selected) {
  return Object.entries(choices).map(([id, labels]) =>
    `<option value="${htmlText(id)}" ${id === selected ? 'selected' : ''}>${htmlText(tr(...labels))}</option>`).join('');
}

function validateQuestDrafts(data) {
  const earlier = new Map();
  const validId = id => typeof id === 'string' && /^[A-Za-z0-9_.-]{1,64}$/.test(id);
  for (const q of data.quests) {
    if (q?.enabled !== true) continue;
    const fail = field => { throw Error(tr('Check quest ', 'راجع المهمة ') + q.id + ' · ' + field); };
    if (!validId(q.id) || earlier.has(q.id) || earlier.size >= 64) fail('ID');
    if (!Object.hasOwn(questMetrics, q.metric)) fail('metric');
    if (q.metric === 'clearCamp' && (typeof q.campId !== 'string' ||
        data.camps?.[q.campId]?.enabled !== true)) fail('campId');
    if (q.metric === 'reportDungeon') {
      const gate = data.waves?.[q.gateRank];
      if (gate?.enabled !== true || !gate.dungeon?.scoutId || !q.messageId || q.targetCount !== 1) fail('report');
    }
    if (['clearGateRank', 'reportDungeon'].includes(q.metric) &&
        (typeof q.gateRank !== 'string' || !Object.hasOwn(DEFAULT_CATALOG.gates, q.gateRank))) fail('gateRank');
    if (q.choiceGroup != null && !validId(q.choiceGroup)) fail('choiceGroup');
    if (q.requiresQuest != null && (!earlier.has(q.requiresQuest) ||
        (q.choiceGroup && earlier.get(q.requiresQuest) === q.choiceGroup))) fail('requiresQuest');
    if (q.messageId != null && (!validId(q.messageId) ||
        data.systemMessages.filter(m => m.id === q.messageId).length !== 1)) fail('messageId');
    for (const field of ['titleEn', 'titleAr', 'objectiveEn', 'objectiveAr']) {
      const value = q[field];
      if (typeof value !== 'string' || !value.trim() || value.length > (field.startsWith('title') ? 64 : 160)) fail(field);
    }
    for (const [field, max] of Object.entries({targetCount: 1000, rewardGold: 1000000, rewardShards: 10000, rewardKeys: 100})) {
      if (field === 'targetCount' && q.metric === 'clearCamp') continue;
      const value = q[field] ?? 0;
      if (!Number.isInteger(value) || value < (field === 'targetCount' ? 1 : 0) || value > max) fail(field);
    }
    earlier.set(q.id, q.choiceGroup);
  }
}

function validateEncounter(rank, gate, prefabs) {
  const fail = field => { throw Error(tr('Check encounter ', 'راجع المواجهة ') + rank + ' · ' + field); };
  if (!Object.hasOwn(DEFAULT_CATALOG.gates, rank)) fail('rank');
  if (!Object.hasOwn(arenaLayouts, gate.layout ?? 'standard')) fail('layout');
  if (gate.layoutSeed != null && (!Number.isInteger(gate.layoutSeed) ||
      gate.layoutSeed < 0 || gate.layoutSeed > 2147483647)) fail('layoutSeed');
  function enemy(id, boss) {
    if (typeof id !== 'string' || !id) fail('ID');
    const prefab = Object.hasOwn(prefabs, id) ? prefabs[id] : null;
    const base = id.replace(/^enemy\./, '');
    const behavior = prefab?.behavior ?? (enemyBehaviors.includes(base) ? base :
      prefab ? (prefab.kind === 'boss' ? 'boss' : 'goblin') : null);
    if (!enemyBehaviors.includes(behavior) ||
        (boss !== undefined && (behavior === 'boss') !== boss) ||
        (prefab && (prefab.kind ?? 'monster') !== (behavior === 'boss' ? 'boss' : 'monster'))) fail(id);
  }
  enemy(gate.bossId ?? 'boss', true);
  const phases = gate.bossPhases ?? [0.5];
  if (!Array.isArray(phases) || !phases.length || phases.length > 6 ||
      phases.some((v, i) => !Number.isFinite(v) || v <= 0 || v >= (i ? phases[i - 1] : 1))) fail('bossPhases');
  if (!Array.isArray(gate.waves) || !gate.waves.length || gate.waves.length > 20) fail('waves');
  for (const [index, wave] of gate.waves.entries()) {
    if (!Array.isArray(wave?.enemies) || !wave.enemies.length) fail(index + 1);
    const cap = wave.maxAlive ?? 8, elites = wave.eliteCount ?? 0;
    let total = 0;
    for (const group of wave.enemies) {
      enemy(group?.id, false);
      if (!Number.isInteger(group.count) || group.count < 1 || group.count > 25) fail(group.id);
      total += group.count;
    }
    if (total > 100 || !Number.isInteger(cap) || cap < 1 || cap > 40 ||
        !Number.isInteger(elites) || elites < 0 || elites > Math.min(cap, total)) fail(index + 1);
    if (wave.miniBossId != null && wave.miniBossId !== '') enemy(wave.miniBossId);
  }
}

const arenaLayouts = {
  standard: ['Standard', 'عادي'], lanes: ['Two rows', 'صفّان'], open: ['Open arena', 'ساحة مفتوحة']
};
const storyTriggers = {
  map: ['Visit a map', 'زيارة خريطة'], level: ['Reach a level', 'بلوغ مستوى'],
  totalGates: ['Clear Gates', 'إنهاء البوابات'], itemsCrafted: ['Craft items', 'صنع العتاد']
};

function overlapsTravelDoor(id, map, point) {
  const doors = {...map.doors};
  const original = originalDoors[id]?.gate;
  if (original && !Object.hasOwn(doors, original)) {
    doors[original] = {radius: map.rules?.doorRadius ?? 2};
  }
  return Object.entries(doors).some(([key, door]) => {
    if (!map.objects[key]) return false;
    const position = coordinates(map.objects[key]);
    const [w, h] = map.size;
    return (2 * position[0] / w) ** 2 + (2 * position[1] / h) ** 2 <= 1 &&
      distance(position, point) <= (door?.radius ?? 2);
  });
}

function campSpawns(camp) {
  const ids = [camp.spawnId, camp.alarmId];
  for (const wave of camp.waves ?? []) ids.push(wave.spawnId, wave.patrolId);
  return ids.filter(id => id != null);
}

function campLocationError(camps, scenes) {
  if (camps == null) return '';
  const bad = tr('Check camp map, spawns or clues · ', 'راجع خريطة المعسكر والنقاط والأدلة · ');
  if (typeof camps !== 'object' || Array.isArray(camps) || Object.keys(camps).length > 64) return bad + 'camps';
  const centers = new Set();
  const validLocation = id => typeof id === 'string' && /^[a-z0-9_]{1,80}$/.test(id);
  for (const [id, camp] of Object.entries(camps)) {
    if (!/^[a-z][a-z0-9_]{0,47}$/.test(id) || typeof camp?.enabled !== 'boolean') return bad + id;
    if (!camp.enabled) continue;
    const clues = camp.clues ?? [];
    const radius = camp.radius ?? 10;
    if (!validLocation(camp.mapId) || !validLocation(camp.spawnId) ||
        !Number.isFinite(radius) || radius < 3 || radius > 48 ||
        !Array.isArray(camp.waves) || camp.waves.some(w => !w || w.spawnId === '') ||
        !campSpawns(camp).every(validLocation) ||
        !Array.isArray(clues) || clues.length > 8 || new Set(clues).size !== clues.length ||
        clues.some(key => typeof key !== 'string' || !/^landmark_[1-9][0-9]{0,5}$/.test(key))) return bad + id;
    if (!scenes) continue;
    const map = scenes[camp.mapId];
    const center = map?.spawns?.[camp.spawnId];
    const key = camp.mapId + '/' + center;
    if (!Array.isArray(center) || map.dungeon || centers.has(key) || !(map.rules?.combat ?? (camp.mapId !== 'city_main')) ||
        (clues.length && map.rules?.discoveryRadius === 0) ||
        clues.some(clue => !Object.hasOwn(map.landmarks ?? {}, clue))) return bad + id;
    centers.add(key);
    const clear = mapClearance(map, true);
    for (const spawn of campSpawns(camp)) {
      const point = map.spawns[spawn];
      if (!Array.isArray(point) || !clear(point) || overlapsTravelDoor(camp.mapId, map, point) ||
          distance(center, point) > radius) return bad + id + ' / ' + spawn;
    }
  }
  return '';
}

function dungeonPath(gate) {
  const route = gate.dungeon;
  return ['start', ...(gate.waves ?? []).map(w => w?.spawnId), route.checkpointId, route.bossSpawnId, route.exitId];
}

const trialTargets = {e: 'D', d: 'C', c: 'B', b: 'A', a: 'S', s: 'RED'};

function trialReports(data, rank) {
  return data.quests.filter(q => q.enabled === true && q.metric === 'reportDungeon' &&
    q.gateRank === rank).map(q => q.id);
}

function clearSpawnPath(from, to, clear) {
  const steps = Math.ceil(distance(from, to) / 0.12);
  for (let i = 1; i < steps; i++) {
    if (!clear(to.map((v, axis) => from[axis] + (v - from[axis]) * i / steps))) return false;
  }
  return true;
}

function dungeonError(data, scenes) {
  const used = new Set(), survivors = new Set();
  const scouts = new Set(Object.values(data?.camps ?? {}).filter(c => c.enabled).map(c => c.scoutId));
  for (const [rank, gate] of Object.entries(data?.waves ?? {})) {
    const d = gate?.dungeon;
    if (d == null || gate.enabled !== true) continue;
    const bad = tr('Check dungeon ', 'راجع الزنزانة ') + rank + ' · ';
    if (!gate.entrance || !Array.isArray(gate.waves) || !gate.waves.length ||
        typeof d.mapId !== 'string' || used.has(d.mapId)) return bad + 'mapId';
    used.add(d.mapId);
    if (d.trialCampId != null && (!Object.hasOwn(trialTargets, rank) ||
        typeof d.trialCampId !== 'string' || data.camps?.[d.trialCampId]?.enabled !== true)) {
      return bad + tr('Choose an active trial camp', 'اختر معسكر اختبار مفعّلًا');
    }
    if (d.trialQuestId != null && (!Object.hasOwn(trialTargets, rank) ||
        !trialReports(data, rank).includes(d.trialQuestId))) {
      return bad + tr('Choose a report for this rank', 'اختر تقريرًا لهذه الرتبة');
    }
    if (d.trialXp != null && ((d.trialCampId == null && d.trialQuestId == null) || !Number.isInteger(d.trialXp) ||
        d.trialXp < 0 || d.trialXp > 10000000)) return bad + 'trialXp';
    for (const id of [d.scoutId, d.survivorId]) {
      const npc = data.prefabs?.[id];
      if (id != null && (typeof id !== 'string' || npc?.kind !== 'npc' || npc.interactive !== true)) return bad + 'NPC';
    }
    if (d.scoutId) scouts.add(d.scoutId);
    if (d.survivorId) {
      if (survivors.has(d.survivorId)) return bad + 'survivorId';
      survivors.add(d.survivorId);
    }
    if ((!d.rescueId && (d.survivorId != null || d.rescueMessageId != null)) ||
        (d.rescueMessageId != null && data.systemMessages.filter(m => m.id === d.rescueMessageId).length !== 1)) {
      return bad + 'rescue';
    }
    const ids = dungeonPath(gate);
    if (d.rescueId != null) ids.push(d.rescueId);
    if (ids.some(id => typeof id !== 'string' || !/^[a-z0-9_]{1,80}$/.test(id)) ||
        new Set(ids).size !== ids.length) return bad + tr('Use distinct spawns', 'اختر نقاطًا مختلفة');
    if (!scenes) continue;
    const map = scenes[d.mapId];
    if (!map?.dungeon || map.rules?.combat === false) return bad + 'mapId';
    const clear = mapClearance(map, true);
    const positions = new Set();
    let previous;
    for (const id of ids) {
      const p = map.spawns[id];
      if (!Array.isArray(p) || !clear(p) || positions.has(p.join())) return bad + id;
      positions.add(p.join());
      if (id === d.rescueId) previous = map.spawns[d.checkpointId];
      if (previous && !clearSpawnPath(previous, p, clear)) {
        return bad + tr('Blocked path to ', 'طريق مسدود نحو ') + id;
      }
      previous = p;
    }
  }
  for (const id of survivors) {
    if (scouts.has(id)) return tr('Choose a separate survivor.', 'اختر ناجيًا مختلفًا عن الكشّاف.');
  }
  return '';
}

function roamingError(data, rank, gate, scenes, occupied) {
  const entry = gate.entrance;
  const choices = entry.alternatives;
  const roaming = choices != null || entry.guide != null || entry.delaySeconds != null;
  const bad = tr('Check roaming Gate ', 'راجع البوابة المتنقلة ') + rank + ' · ';
  const delay = entry.delaySeconds ?? 0;
  if (roaming && (!Array.isArray(choices) || choices.length < 1 || choices.length > 15 ||
      gate.enabled !== true || !gate.dungeon || entry.closedSeconds !== 0 ||
      !Number.isInteger(delay) || delay < 0 || delay > 86400)) return bad + 'alternatives';
  const fare = entry.guide;
  if (fare != null) {
    const npc = data.prefabs?.[fare.npcId];
    if (!['e', 'd', 'c', 'b', 'a'].includes(rank) || typeof fare.npcId !== 'string' ||
        npc?.kind !== 'npc' || npc.interactive !== true || npc.mapId !== 'city_main' ||
        Object.values(data.waves).some(g => g.dungeon?.survivorId === fare.npcId) ||
        typeof (fare.enabled ?? true) !== 'boolean' || !['silver', 'gold'].includes(fare.currency ?? 'silver') ||
        !Number.isInteger(fare.price) || fare.price < 0 || fare.price > 1000000) return bad + 'guide';
    const city = scenes?.city_main;
    const marker = city?.spawns?.[npc.spawnId];
    if (scenes && (!marker || !mapClearance(city)(marker) || overlapsTravelDoor('city_main', city, marker))) {
      return bad + tr('Blocked guide', 'موقع الدليل مسدود');
    }
  }
  const keys = new Set();
  for (const spot of [entry, ...(choices ?? [])]) {
    const key = spot?.mapId + '/' + spot?.spawnId;
    const weight = spot?.weight ?? 1;
    const arrival = spot?.arrivalId ?? spot?.spawnId;
    if (roaming && (keys.has(key) || !Number.isInteger(weight) || weight < 1 || weight > 100 ||
        ![spot?.mapId, spot?.spawnId, arrival].every(v => typeof v === 'string' && /^[a-z0-9_]{1,80}$/.test(v)))) {
      return bad + key;
    }
    keys.add(key);
    if (!scenes) continue;
    const map = scenes[spot.mapId];
    const point = map?.spawns?.[spot.spawnId];
    if (!Array.isArray(point) || map.dungeon || overlapsTravelDoor(spot.mapId, map, point)) return bad + key;
    const clear = mapClearance(map, roaming);
    if (!clear(point)) return bad + key;
    for (const other of occupied) {
      if (other.map === spot.mapId && distance(point, other.point) <= (roaming || other.roaming ? 4 : 0)) {
        return bad + tr('Move markers apart', 'باعد بين النقاط');
      }
    }
    occupied.push({map: spot.mapId, point, roaming});
    if (!roaming) continue;
    const landing = map.spawns[arrival];
    if (!(map.rules?.combat ?? (spot.mapId !== 'city_main')) || !Array.isArray(landing) ||
        !clear(landing) || overlapsTravelDoor(spot.mapId, map, landing) || distance(point, landing) > 2) {
      return bad + key + ' · ' + tr('Unsafe landing', 'وصول غير آمن');
    }
    const steps = Math.ceil(distance(point, landing) / 0.12);
    for (let i = 1; i < steps; i++) {
      if (!clear(point.map((v, axis) => v + (landing[axis] - v) * i / steps))) return bad + key;
    }
  }
  return '';
}

function locationError(data, scenes) {
  const arenaError = towerArenaError(data?.towerBands, scenes);
  if (arenaError) return arenaError;
  const routeError = dungeonError(data, scenes);
  if (routeError) return routeError;
  const campError = campLocationError(data?.camps, scenes);
  if (campError) return campError;
  const occupied = [];
  for (const [rank, gate] of Object.entries(data?.waves ?? {})) {
    const entry = gate?.entrance;
    if (entry == null) continue;
    const open = entry.openSeconds ?? 60, closed = entry.closedSeconds ?? 30;
    if (!Object.hasOwn(DEFAULT_CATALOG.gates, rank) || typeof entry.mapId !== 'string' ||
        !entry.mapId || typeof entry.spawnId !== 'string' || !entry.spawnId ||
        !Number.isInteger(open) || open < 5 || open > 3600 ||
        !Number.isInteger(closed) || closed < 0 || closed > 3600) {
      return tr('Check the entrance and timer for Gate ', 'راجع المدخل والتوقيت للبوابة ') + rank;
    }
    const error = roamingError(data, rank, gate, scenes, occupied);
    if (error) return error;
  }
  for (const msg of data?.systemMessages ?? []) {
    if (msg.eventTrigger === 'map' && (!msg.eventMap || typeof msg.eventMap !== 'string' ||
        (scenes && (!Object.hasOwn(scenes, msg.eventMap) || scenes[msg.eventMap].dungeon)))) {
      return tr('Select an event map for ', 'اختر خريطة الحدث ') + msg.id;
    }
  }
  return '';
}

function validateEngineDraft(data, scenes = typeof maps === 'undefined' ? null : maps, previewRank) {
  validateTowerBands(data.towerBands);
  validateQuestDrafts(data);
  const gateError = checkQuestGates(data.quests, scenes) || locationError(data, scenes);
  let eventCount = 0;
  if (gateError) throw Error(gateError);
  for (const msg of data.systemMessages) {
    if (msg.achievement !== true && msg.inCodex !== true && msg.eventTrigger == null) continue;
    const fail = () => { throw Error(tr('Check journal entry ', 'راجع السجل ') + msg.id); };
    if (typeof msg.id !== 'string' || !/^[A-Za-z0-9_.-]{1,64}$/.test(msg.id) ||
        data.systemMessages.filter(m => m.id === msg.id).length !== 1 ||
        ['titleEn', 'titleAr', 'bodyEn', 'bodyAr'].some(k => typeof msg[k] !== 'string' || !msg[k].trim())) fail();
    if (msg.eventTrigger != null) {
      if (++eventCount > 64 || !Object.hasOwn(storyTriggers, msg.eventTrigger)) fail();
      for (const [field, min, max] of [['eventTarget', 1, 10000], ['eventGold', 0, 100000], ['eventKeys', 0, 100]]) {
        const value = msg[field] ?? min;
        if (!Number.isInteger(value) || value < min || value > max) fail();
      }
    }
    if (msg.achievement === true) {
      if (!Object.hasOwn(achievementMetrics, msg.metric)) fail();
      for (const [key, min] of [['targetCount', 1], ['rewardCrystals', 0], ['rewardShards', 0]]) {
        const value = msg[key] ?? min;
        if (!Number.isInteger(value) || value < min || value > 10000) fail();
      }
    }
  }
  const resolved = Object.fromEntries(Object.keys(data.prefabs).map(id => [id, effectivePrefab(data.prefabs, id)]));
  const npcs = Object.entries(data.prefabs).filter(([, p]) => p.kind === 'npc' && p.interactive === true);
  for (const [id, camp] of Object.entries(data.camps ?? {})) {
    if (!camp.enabled) continue;
    const seconds = camp.respawnSeconds ?? 120;
    const extra = camp.reinforcements ?? 2;
    if (!Number.isInteger(seconds) || seconds < 1 || seconds > 86400 ||
        !Number.isInteger(extra) || extra < 1 || extra > 6 ||
        (Object.hasOwn(camp, 'captainEnabled') && typeof camp.captainEnabled !== 'boolean') ||
        (camp.scoutId != null && !npcs.some(([npc]) => npc === camp.scoutId))) {
      throw Error(tr('Check camp settings · ', 'راجع إعدادات المعسكر · ') + id);
    }
    validateEncounter(camp.rank ?? 'e', camp, resolved);
  }
  for (const [id, p] of npcs) {
    if (npcs.length > 32 || !/^[a-zA-Z0-9_.-]{1,64}$/.test(id) ||
        !p.mapId || !p.spawnId || !p.messageId ||
        (scenes && (scenes[p.mapId]?.dungeon || !Object.hasOwn(scenes[p.mapId]?.spawns ?? {}, p.spawnId))) ||
        data.systemMessages.filter(m => m.id === p.messageId).length !== 1 ||
        (p.talkRadius != null && (!Number.isFinite(p.talkRadius) || p.talkRadius < 0.5 || p.talkRadius > 10))) {
      throw Error(tr('Check NPC spawn, radius and message: ', 'راجع نقطة ظهور الشخصية والمدى والرسالة: ') + id);
    }
  }
  if (!['standard', 'reversed'].includes(data.hudPreset ?? 'standard')) throw Error('hudPreset');
  validateHud(data);
  for (const [id, skill] of Object.entries(data.skills)) {
    if (skill.pattern != null && !Object.hasOwn(skillPatterns, skill.pattern)) {
      throw Error(tr('Check skill pattern · ', 'راجع نمط المهارة · ') + id);
    }
  }
  const bound = new Set();
  for (const [action, id] of Object.entries(data.skillBindings ?? {})) {
    if (!Object.hasOwn(skillActions, action) || !id || typeof id !== 'string' ||
        !Object.hasOwn(data.skills, id) || (action === 'dash' && data.skills[id].pattern != null) ||
        bound.has(id)) {
      throw Error(tr('Check skill binding ', 'راجع ربط المهارة ') + action);
    }
    bound.add(id);
  }
  for (const [rank, gate] of Object.entries(data.waves ?? {})) {
    if (gate?.enabled === true || gate?.tower === true || rank === previewRank) {
      validateEncounter(rank, gate, resolved);
    }
  }
  const limits = {
    prefabs: {hitboxRadius: [0.05, 8], baseHp: [1, 1e6], baseDmg: [0, 1e5], speed: [0.1, 25]},
    skills: {cooldown: [0.15, 60], range: [0.5, 25], damagePct: [0, 2000]}
  };
  for (const [section, fields] of Object.entries(limits)) {
    for (const [id, item] of Object.entries(data[section])) {
      for (const [field, [min, max]] of Object.entries(fields)) {
        const value = item[field];
        if (value != null && (!Number.isFinite(value) || value < min || value > max)) {
          throw Error(`${id} · ${field} ${tr('must be between', 'يجب أن يكون بين')} ${min}–${max}.`);
        }
      }
    }
  }
}

function unusedEngineId(collection, stem) {
  let id = stem;
  let suffix = 2;
  while (Object.hasOwn(collection, id)) id = stem + '_' + suffix++;
  return id;
}

function refreshEngineStudio() {
  const active = isEngineMode();
  const pPanel = $('prefabs-panel');
  const wPanel = $('waves-panel');
  const qPanel = $('quests-panel');
  const eTree = $('engine-tree');
  if (!pPanel || !wPanel || !qPanel || !eTree) return;

  pPanel.hidden = mode !== 'prefabs';
  wPanel.hidden = mode !== 'waves';
  qPanel.hidden = mode !== 'quests';
  eTree.hidden = !active;
  $('play-sim-btn').hidden = mode !== 'prefabs';
  renderEncounterReturnBar();

  if (!active) return;
  renderEngineSidebar();
  if (mode === 'prefabs') renderPrefabsStudio();
  if (mode === 'waves') renderWavesStudio();
  if (mode === 'quests') renderQuestsStudio();
}

function renderEngineSidebar() {
  const list = $('engine-sidebar-list');
  if (!list) return;
  list.replaceChildren();
  const addBtn = $('engine-add-btn');
  addBtn.hidden = mode === 'prefabs' && engineSubTab === 'hud';
  if (addBtn.hidden) return;
  if (mode === 'prefabs') {
    addBtn.textContent = engineSubTab === 'prefabs'
      ? tr('+ New Prefab', '+ قالب جديد')
      : tr('+ New Skill', '+ مهارة جديدة');
    const items = engineSubTab === 'prefabs'
      ? Object.entries(engineData.prefabs)
      : Object.entries(engineData.skills);
    const activeId = engineSubTab === 'prefabs' ? selectedPrefabId : selectedSkillId;
    for (const [id, obj] of items) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', id === activeId);
      btn.textContent = arabic ? (obj.labelAr || obj.labelEn || id) : (obj.labelEn || id);
      btn.onclick = () => {
        if (engineSubTab === 'prefabs') selectedPrefabId = id;
        else selectedSkillId = id;
        renderEngineSidebar();
        renderPrefabsStudio();
      };
      list.append(btn);
    }
  } else if (mode === 'waves') {
    if (!Object.hasOwn(engineData.camps ?? {}, selectedCampId)) selectedCampId = null;
    if (!Object.hasOwn(engineData.dungeonSites ?? {}, selectedDungeonSiteId)) selectedDungeonSiteId = null;
    addBtn.textContent = selectedCampId ? tr('+ Add pack', '+ مجموعة جديدة') :
      selectedWaveGate === 'tower' ? tr('+ Add floor band', '+ نطاق طوابق') : tr('+ Add Wave', '+ موجة جديدة');
    const gatesLabel = document.createElement('h2');
    gatesLabel.textContent = tr('Gates and dungeons', 'البوابات والزنازين');
    list.append(gatesLabel);
    for (const gate of ['e', 'd', 'c', 'b', 'a', 's', 'red']) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', !selectedCampId && !selectedDungeonSiteId && gate === selectedWaveGate);
      const count = (engineData.waves[gate]?.waves ?? []).length;
      btn.textContent = `${gate.toUpperCase()} (${count})`;
      btn.onclick = () => {
        selectedCampId = null;
        selectedDungeonSiteId = null;
        selectedWaveGate = gate;
        renderEngineSidebar();
        renderWavesStudio();
      };
      list.append(btn);
    }
    const tower = document.createElement('button');
    tower.type = 'button';
    tower.textContent = tr('Abyss Tower · 18+', 'برج الهاوية · 18+');
    tower.setAttribute('aria-pressed', !selectedCampId && !selectedDungeonSiteId && selectedWaveGate === 'tower');
    tower.onclick = () => {
      selectedCampId = null;
      selectedDungeonSiteId = null;
      selectedWaveGate = 'tower';
      refreshEngineStudio();
    };
    list.append(tower);
    const campsLabel = document.createElement('h2');
    campsLabel.textContent = tr('Overworld camps', 'معسكرات العالم');
    list.append(campsLabel);
    const create = document.createElement('button');
    create.type = 'button';
    create.textContent = tr('+ New camp · 17+', '+ معسكر جديد · 17+');
    create.onclick = () => createCamp();
    list.append(create);
    for (const id of Object.keys(engineData.camps ?? {})) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', id === selectedCampId);
      btn.textContent = id;
      btn.onclick = () => {
        selectedCampId = id;
        selectedDungeonSiteId = null;
        refreshEngineStudio();
      };
      list.append(btn);
    }
    const sitesLabel = document.createElement('h2');
    sitesLabel.textContent = tr('Extra dungeons', 'زنازين إضافية');
    list.append(sitesLabel);
    const createSite = document.createElement('button');
    createSite.type = 'button';
    createSite.textContent = tr('+ New dungeon site', '+ زنزانة إضافية');
    createSite.onclick = () => createDungeonSite();
    list.append(createSite);
    for (const [id, site] of Object.entries(engineData.dungeonSites ?? {})) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', id === selectedDungeonSiteId);
      btn.textContent = `${String(site.rank ?? 'c').toUpperCase()} · ${id}`;
      btn.onclick = () => {
        selectedCampId = null;
        selectedDungeonSiteId = id;
        selectedWaveGate = site.rank ?? 'c';
        refreshEngineStudio();
      };
      list.append(btn);
    }
  } else if (mode === 'quests') {
    addBtn.textContent = selectedStoryTab === 'messages'
      ? tr('+ New Message', '+ رسالة جديدة')
      : tr('+ New Quest', '+ مهمة جديدة');
    const arr = selectedStoryTab === 'messages' ? engineData.systemMessages : engineData.quests;
    const activeIdx = selectedStoryTab === 'messages' ? selectedMessageIdx : selectedQuestIdx;
    arr.forEach((item, i) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', i === activeIdx);
      btn.textContent = arabic ? (item.titleAr || item.titleEn || item.id) : (item.titleEn || item.id);
      btn.onclick = () => {
        if (selectedStoryTab === 'messages') selectedMessageIdx = i;
        else selectedQuestIdx = i;
        renderEngineSidebar();
        renderQuestsStudio();
      };
      list.append(btn);
    });
  }
}

function renderPrefabsStudio() {
  for (const btn of document.querySelectorAll('[data-eng-tab]')) {
    btn.setAttribute('aria-pressed', btn.dataset.engTab === engineSubTab);
  }
  const wrap = $('prefabs-editor');
  if (!wrap) return;
  wrap.replaceChildren();
  $('prefab-examples').replaceChildren();
  if (engineSubTab === 'hud') return renderHudStudio(wrap);

  const card = document.createElement('div');
  card.className = 'eng-card';

  if (engineSubTab === 'prefabs') {
    renderExamples($('prefab-examples'), ['Monster and boss examples', 'أمثلة الوحوش والزعماء'],
      ['Create a prefab, then choose it by name in Waves. Monsters go in packs. Bosses lead camps or guard exits.',
        'أنشئ قالبًا ثم اختره بالاسم في الموجات. تنضم الوحوش إلى المجموعات، ويقود الزعماء المعسكرات أو يحرسون المخارج.'],
      monsterExamples, ['Create prefab', 'إنشاء قالب'], createMonsterExample);
    const p = engineData.prefabs[selectedPrefabId];
    if (!p) {
      wrap.textContent = tr('Select or create a prefab.', 'اختر أو أنشئ قالباً.');
      return;
    }
    const scenes = typeof maps === 'undefined' ? {} : maps;
    const combat = ['monster', 'boss'].includes(p.kind ?? 'monster');
    const parents = Object.keys(engineData.prefabs).filter(id => id !== selectedPrefabId &&
      (engineData.prefabs[id].kind ?? 'monster') === (p.kind ?? 'monster') &&
      (!engineData.prefabs[id].retired || p.inherits === id));
    function options(ids, selected) {
      return [''].concat(ids).map(id =>
        `<option value="${htmlText(id)}" ${id === selected ? 'selected' : ''}>${htmlText(id)}</option>`).join('');
    }
    card.innerHTML = `
      <div class="eng-card-head">
        <h3>${htmlText(arabic ? p.labelAr : p.labelEn)}</h3>
        <code>${htmlText(selectedPrefabId)}</code>
        ${combat && !p.retired ? `<button type="button" id="eng-variant">${tr('New variant', 'نسخة مرتبطة')}</button>` : ''}
        <button type="button" id="eng-dup-item">${tr('Duplicate', 'نسخ')}</button>
        <button type="button" id="eng-del-item" class="danger">${tr('Delete', 'حذف')}</button>
      </div>
      <div class="eng-grid">
        <label>${tr('Kind', 'النوع')}
          <select data-pf="kind">
            ${['hunter', 'monster', 'boss', 'npc', 'prop'].map(k => `<option value="${k}" ${p.kind === k ? 'selected' : ''}>${k}</option>`).join('')}
          </select>
        </label>
        ${p.kind === 'npc' ? `
          <label><input type="checkbox" data-pf="interactive" ${p.interactive ? 'checked' : ''}>
            ${tr('Show NPC · talk once on approach · 16+', 'إظهار الشخصية والتحدث مرة عند الاقتراب · 16+')}</label>
          <label>${tr('Map', 'الخريطة')}<select data-pf="mapId">${options(Object.keys(scenes).filter(id => !scenes[id].dungeon), p.mapId)}</select></label>
          <label>${tr('Scene spawn', 'نقطة الظهور')}<select data-pf="spawnId">${options(Object.keys(scenes[p.mapId]?.spawns ?? {}), p.spawnId)}</select></label>
          <label>${tr('Dialogue', 'الحوار')}<select data-pf="messageId">${options(engineData.systemMessages.map(m => m.id), p.messageId)}</select></label>
          <label>${tr('Talk radius', 'مدى الحوار')}<input type="number" min="0.5" max="10" step="any" data-pf="talkRadius" value="${htmlText(p.talkRadius ?? 2)}"></label>
          <p>${htmlText(scenes[p.mapId]?.spawns?.[p.spawnId]?.join(', ') ?? '')} · ${htmlText(engineData.systemMessages.find(m => m.id === p.messageId)?.[arabic ? 'bodyAr' : 'bodyEn'] ?? '')}</p>
        ` : ''}
        ${['hunter', 'prop'].includes(p.kind) ? `<p>${tr('Preview only', 'للمعاينة فقط')}</p>` : ''}
        ${combat ? `
          <label>${tr('Inherit blank fields from', 'وراثة الحقول الفارغة من')}<select data-pf="inherits">${options(parents, p.inherits)}</select></label>
          <label><input type="checkbox" data-pf="retired" ${p.retired ? 'checked' : ''}>
            ${tr('Retire from new selections', 'إخفاء من الاختيارات الجديدة')}</label>
          <output id="prefab-values"></output>
        ` : ''}
        <label>${tr('Combat behavior', 'سلوك القتال')}
          <select data-pf="behavior">
            <option value="">${tr('Default for prefab', 'افتراضي للقالب')}</option>
            ${enemyBehaviors.map(kind => `<option ${p.behavior === kind ? 'selected' : ''}>${kind}</option>`).join('')}
          </select>
        </label>
        <label>${tr('Label (EN)', 'الاسم بالإنجليزية')}<input type="text" data-pf="labelEn" value="${htmlText(p.labelEn ?? '')}"></label>
        <label>${tr('Label (AR)', 'الاسم بالعربية')}<input type="text" dir="rtl" data-pf="labelAr" value="${htmlText(p.labelAr ?? '')}"></label>
        <label>${tr('Asset Slot / Atlas', 'خانة الصورة / اللوحة')}<input type="text" data-pf="assetSlot" value="${htmlText(p.assetSlot ?? '')}"></label>
        <label>${tr('Hitbox Radius', 'نصف قطر التصادم')}<input type="number" min="0.05" max="8" step="any" data-pf="hitboxRadius" value="${htmlText(p.hitboxRadius ?? '')}"></label>
        <label>${tr('Base HP', 'الصحة الأساسية')}<input type="number" min="1" max="1000000" data-pf="baseHp" value="${htmlText(p.baseHp ?? '')}"></label>
        <label>${tr('Base DMG', 'الضرر الأساسي')}<input type="number" min="0" max="100000" data-pf="baseDmg" value="${htmlText(p.baseDmg ?? '')}"></label>
        <label>${tr('Speed', 'السرعة')}<input type="number" min="0.1" max="25" step="any" data-pf="speed" value="${htmlText(p.speed ?? '')}"></label>
        <label>${tr('VFX Slot', 'خانة المؤثر')}<input type="text" data-pf="vfxSlot" value="${htmlText(p.vfxSlot ?? '')}"></label>
        <label>${tr('SFX Clip', 'ملف الصوت')}<input type="text" data-pf="sfxClip" value="${htmlText(p.sfxClip ?? '')}"></label>
      </div>`;
    wrap.append(card);
    function previewPrefab() {
      if (!combat) return;
      try {
        const values = effectivePrefab(engineData.prefabs, selectedPrefabId);
        $('prefab-values').textContent = [values.behavior, values.assetSlot,
          tr('HP ', 'صحة ') + (values.baseHp ?? '—'), tr('Damage ', 'ضرر ') + (values.baseDmg ?? '—'),
          tr('Speed ', 'سرعة ') + (values.speed ?? '—')].filter(Boolean).join(' · ');
      } catch (error) {
        $('prefab-values').textContent = error.message;
      }
    }
    previewPrefab();
    if (combat && !p.retired) $('eng-variant').onclick = () => {
      const id = unusedEngineId(engineData.prefabs, selectedPrefabId + '_variant');
      engineData.prefabs[id] = {kind: p.kind ?? 'monster', inherits: selectedPrefabId};
      selectedPrefabId = id;
      refreshEngineStudio();
    };
    card.oninput = e => {
      const f = e.target.dataset.pf;
      if (!f) return;
      if (e.target.type === 'checkbox') p[f] = e.target.checked;
      else if (!e.target.value) delete p[f];
      else p[f] = e.target.type === 'number' ? Number(e.target.value) : e.target.value;
      if (f === 'mapId') delete p.spawnId;
      if (f === 'kind') delete p.inherits;
      if (['kind', 'mapId', 'spawnId', 'messageId', 'retired'].includes(f)) renderPrefabsStudio();
      else previewPrefab();
      if (f === 'labelEn' || f === 'labelAr') renderEngineSidebar();
    };
    $('eng-dup-item').onclick = () => {
      const id = unusedEngineId(engineData.prefabs, selectedPrefabId + '_copy');
      engineData.prefabs[id] = structuredClone(p);
      if (p.kind === 'npc') engineData.prefabs[id].interactive = false;
      selectedPrefabId = id;
      refreshEngineStudio();
    };
    $('eng-del-item').onclick = () => {
      if (Object.keys(engineData.prefabs).length <= 1) return;
      if (Object.values(engineData.prefabs).some(child => child.inherits === selectedPrefabId)) {
        return studioMessage(tr('Reassign variants first.', 'غيّر مصدر النسخ المرتبطة أولاً.'), true);
      }
      if ([...Object.values(engineData.waves), ...Object.values(engineData.camps ?? {})].some(gate =>
        gate.scoutId === selectedPrefabId || gate.dungeon?.scoutId === selectedPrefabId ||
        gate.dungeon?.survivorId === selectedPrefabId || gate.entrance?.guide?.npcId === selectedPrefabId ||
        gate.bossId === selectedPrefabId || gate.waves?.some(wave =>
          wave.miniBossId === selectedPrefabId || wave.enemies?.some(mob => mob.id === selectedPrefabId)))) {
        return studioMessage(tr('Replace this prefab in Waves first.', 'استبدل القالب في الموجات أولاً.'), true);
      }
      delete engineData.prefabs[selectedPrefabId];
      selectedPrefabId = Object.keys(engineData.prefabs)[0];
      refreshEngineStudio();
    };
  } else {
    const sk = engineData.skills[selectedSkillId];
    if (!sk) {
      wrap.textContent = tr('Select or create a skill.', 'اختر أو أنشئ مهارة.');
      return;
    }
    const binding = Object.keys(engineData.skillBindings ?? {}).find(key => engineData.skillBindings[key] === selectedSkillId);
    card.innerHTML = `
      <div class="eng-card-head">
        <h3>${htmlText(arabic ? sk.labelAr : sk.labelEn)}</h3>
        <code>${htmlText(selectedSkillId)}</code>
        <button type="button" id="eng-dup-item">${tr('Duplicate', 'نسخ')}</button>
        <button type="button" id="eng-del-item" class="danger">${tr('Delete', 'حذف')}</button>
      </div>
      <div class="eng-grid">
        <label>${tr('Label (EN)', 'الاسم بالإنجليزية')}<input type="text" data-skf="labelEn" value="${htmlText(sk.labelEn ?? '')}"></label>
        <label>${tr('Label (AR)', 'الاسم بالعربية')}<input type="text" dir="rtl" data-skf="labelAr" value="${htmlText(sk.labelAr ?? '')}"></label>
        <label>${tr('Bind to action · 16+', 'ربط بزر · 16+')}<select id="skill-binding">
          <option value="">${tr('Unbound', 'غير مرتبط')}</option>${engineOptions(skillActions, binding)}</select></label>
        <label>${tr('Effect when bound', 'التأثير عند الربط')}<select data-skf="pattern" ${binding === 'dash' ? 'disabled' : ''}>
          <option value="">${tr('Action default', 'تأثير الزر الأصلي')}</option>${engineOptions(skillPatterns, sk.pattern)}</select></label>
        <label>${tr('Cooldown (s)', 'التهدئة (ثانية)')}<input type="number" min="0.15" max="60" step="any" data-skf="cooldown" value="${htmlText(sk.cooldown ?? '')}"></label>
        <label>${tr('Range', 'المدى')}<input type="number" min="0.5" max="25" step="any" data-skf="range" ${sk.pattern === 'heal' ? 'disabled' : ''} value="${htmlText(sk.range ?? '')}"></label>
        <label>${sk.pattern === 'heal' ? tr('Healing % of skill power', 'الشفاء ٪ من قوة المهارة') : tr('Damage %', 'الضرر %')}<input type="number" min="0" max="2000" step="any" data-skf="damagePct" ${binding === 'dash' ? 'disabled' : ''} value="${htmlText(sk.damagePct ?? '')}"></label>
        <label>${tr('Atlas Anim State', 'حركة اللوحة')}<input type="text" data-skf="animState" value="${htmlText(sk.animState ?? 'attack')}"></label>
        <label>${tr('VFX Slot', 'خانة المؤثر')}<input type="text" data-skf="vfxSlot" value="${htmlText(sk.vfxSlot ?? '')}"></label>
        <label>${tr('SFX Clip', 'ملف الصوت')}<input type="text" data-skf="sfxClip" value="${htmlText(sk.sfxClip ?? '')}"></label>
      </div>`;
    wrap.append(card);
    $('skill-binding').onchange = e => {
      const key = e.target.value;
      if (key === 'dash' && sk.pattern) {
        e.target.value = binding ?? '';
        return studioMessage(tr('Choose the default effect for Dash.', 'اختر التأثير الافتراضي للاندفاع.'), true);
      }
      const bindings = engineData.skillBindings ??= {};
      if (key && bindings[key] && bindings[key] !== selectedSkillId) {
        e.target.value = binding ?? '';
        return studioMessage(tr('Unbind the current skill first: ', 'ألغِ ربط المهارة الحالية أولاً: ') + bindings[key], true);
      }
      if (binding) delete bindings[binding];
      if (key) bindings[key] = selectedSkillId;
      renderPrefabsStudio();
    };
    card.oninput = e => {
      const f = e.target.dataset.skf;
      if (!f) return;
      if (e.target.value === '') delete sk[f];
      else sk[f] = e.target.type === 'number' ? Number(e.target.value) : e.target.value;
      if (f === 'pattern') renderPrefabsStudio();
      if (f === 'labelEn' || f === 'labelAr') renderEngineSidebar();
    };
    $('eng-dup-item').onclick = () => {
      const id = unusedEngineId(engineData.skills, selectedSkillId + '_copy');
      engineData.skills[id] = structuredClone(sk);
      selectedSkillId = id;
      refreshEngineStudio();
    };
    $('eng-del-item').onclick = () => {
      if (binding) return studioMessage(tr('Unbind the skill first.', 'ألغِ ربط المهارة أولاً.'), true);
      delete engineData.skills[selectedSkillId];
      selectedSkillId = Object.keys(engineData.skills)[0];
      refreshEngineStudio();
    };
  }
}

function sceneChoices(selected, spawns = false) {
  const options = {};
  for (const [id, map] of Object.entries(typeof maps === 'undefined' ? {} : maps)) {
    if (map.dungeon) continue;
    if (spawns) {
      for (const spawn of Object.keys(map.spawns)) {
        const key = id + '/' + spawn;
        options[key] = [key, key];
      }
    } else options[id] = [id, id];
  }
  if (selected && !Object.hasOwn(options, selected)) options[selected] = [selected, selected];
  return engineOptions(options, selected);
}

function createDungeonSite(source) {
  const sites = engineData.dungeonSites ??= {};
  if (Object.keys(sites).length >= 64) return studioMessage(tr('Limit 64 dungeon sites.', 'الحد 64 زنزانة إضافية.'), true);
  const rank = source?.rank ?? (selectedWaveGate === 'tower' ? 'c' : selectedWaveGate);
  const id = 'site_' + crypto.randomUUID().slice(0, 8);
  sites[id] = source ? {...structuredClone(source), enabled: false} : {
    enabled: false,
    rank,
    bossId: 'enemy.boss',
    bossPhases: [0.5],
    waves: [{enemies: [{id: 'goblin', count: 2}], maxAlive: 4}]
  };
  selectedCampId = null;
  selectedDungeonSiteId = id;
  selectedWaveGate = rank;
  refreshEngineStudio();
}

function createCamp(source, example) {
  const camps = engineData.camps ??= {};
  if (Object.keys(camps).length >= 64) return studioMessage(tr('Limit 64 camps.', 'الحد 64 معسكرًا.'), true);
  // Save receipts outlive deletions. A new site needs a fresh identity.
  const id = 'camp_' + crypto.randomUUID().slice(0, 8);
  const combatMap = id => maps[id] && !maps[id].dungeon && (maps[id].rules?.combat ?? (id !== 'city_main'));
  const region = combatMap(mapId) ? mapId : Object.keys(maps).find(combatMap);
  camps[id] = source ? {...structuredClone(source), enabled: false} : {
    enabled: false, mapId: region ?? '', spawnId: '', radius: 10, respawnSeconds: 120, rank: 'e',
    clues: [], bossId: 'boss', bossPhases: [0.5],
    waves: [example ? exampleWave(example) : {enemies: [{id: 'goblin', count: 2}], maxAlive: 2}]
  };
  selectedCampId = id;
  refreshEngineStudio();
}

function campOptions(ids, selected, empty) {
  const options = empty ? [`<option value="">${htmlText(empty)}</option>`] : [];
  if (selected && !ids.includes(selected)) {
    options.push(`<option selected value="${htmlText(selected)}">${tr('Missing', 'مفقود')} · ${htmlText(selected)}</option>`);
  }
  for (const id of ids) options.push(`<option ${id === selected ? 'selected' : ''}>${htmlText(id)}</option>`);
  return options.join('');
}

function campControls(camp) {
  const map = maps[camp.mapId];
  const spawns = Object.keys(map?.spawns ?? {});
  const scouts = Object.keys(engineData.prefabs).filter(id => {
    const p = engineData.prefabs[id];
    return p.kind === 'npc' && p.interactive === true;
  });
  const clues = new Set(camp.clues ?? []);
  const markers = new Set([...Object.keys(map?.landmarks ?? {}), ...clues]);
  return `<button type="button" id="camp-copy">${tr('Duplicate', 'نسخ')}</button>
    <button type="button" class="danger" id="camp-delete">${tr('Delete', 'حذف')}</button>
    </div><div class="eng-grid">
    <label>${tr('Combat map', 'خريطة القتال')}<select data-camp="mapId">
      ${campOptions(Object.keys(maps).filter(id => !maps[id].dungeon), camp.mapId, tr('Choose map', 'اختر خريطة'))}</select></label>
    <label>${camp.captainEnabled === false ? tr('Camp center', 'مركز المعسكر') : tr('Captain spawn', 'نقطة القائد')}<select data-camp="spawnId">
      ${campOptions(spawns, camp.spawnId, tr('Choose spawn', 'اختر نقطة'))}</select></label>
    <label>${tr('Rank', 'الرتبة')}<select data-camp="rank">
      ${campOptions(Object.keys(DEFAULT_CATALOG.gates), camp.rank ?? 'e')}</select></label>
    <label>${tr('Radius', 'نصف القطر')}<input type="number" data-camp="radius" min="3" max="48" step="0.5" value="${htmlText(camp.radius ?? 10)}"></label>
    <label>${tr('Reset delay (s)', 'مهلة العودة (ث)')}<input type="number" data-camp="respawnSeconds" min="1" max="86400" value="${htmlText(camp.respawnSeconds ?? 120)}"></label>
    <label>${tr('Alarm bell', 'جرس الإنذار')}<select data-camp="alarmId">
      ${campOptions(spawns, camp.alarmId, tr('No alarm', 'بلا إنذار'))}</select></label>
    ${camp.alarmId ? `<label>${tr('Extra lookouts', 'حراس إضافيون')}<input type="number" data-camp="reinforcements" min="1" max="6" value="${htmlText(camp.reinforcements ?? 2)}"></label>` : ''}
    <label>${tr('Quest giver', 'مانح المهمة')}<select data-camp="scoutId">
      ${campOptions(scouts, camp.scoutId, tr('Available immediately', 'متاحة فوراً'))}</select></label>
    </div><p>${tr('Place clear spawns in Scene. Approach the bell before the first fight to avoid extra lookouts. Leave the area and wait for reset.',
      'ضع نقاطًا سالكة في المشهد. اقترب من الجرس قبل القتال لتجنب الحراس الإضافيين. غادر المنطقة وانتظر عودة المعسكر.')}</p>
    <fieldset><legend>${tr('Quest clues · up to 8 landmarks', 'أدلة المهمة · حتى 8 معالم')}</legend>
      ${[...markers].map(id => {
        const marker = map?.landmarks?.[id];
        const name = (arabic ? marker?.ar : marker?.en) ?? id;
        return `<label><input type="checkbox" data-clue="${htmlText(id)}" ${clues.has(id) ? 'checked' : ''}>${htmlText(name)}</label>`;
      }).join(' ') || tr('Add landmarks in Scene.', 'أضف معالم في المشهد.')}
    </fieldset><p class="eng-msg-preview" id="camp-preview"></p><div class="eng-grid">`;
}

function previewCamp(id, camp) {
  const error = campLocationError({[id]: {...camp, enabled: true}}, maps);
  const packs = (camp.waves ?? []).map(wave => {
    const count = wave.enemies.reduce((sum, mob) => sum + mob.count, 0) + (wave.miniBossId ? 1 : 0);
    const route = [wave.spawnId || camp.spawnId, wave.patrolId].filter(Boolean).join(' ↔ ');
    return route + ' ×' + count + tr(' (cap ', ' (الحد ') + (wave.maxAlive ?? 8) + ')';
  });
  $('camp-preview').textContent = [
    tr('Route preview', 'معاينة المسار'), error,
    packs.concat(camp.captainEnabled === false ? tr('Camp clear', 'تطهير المعسكر') : camp.bossId ?? 'boss').join(' → '),
    camp.alarmId && tr('Alarm +', 'الإنذار +') + (camp.reinforcements ?? 2) + tr(' / silent +0', ' / صامت +0'),
    (camp.clues?.length ?? 0) + tr(' clues + camp clear', ' أدلة + تطهير المعسكر')
  ].filter(Boolean).join(' · ');
}

function bindCamp(camp) {
  const id = selectedCampId;
  $('camp-copy').onclick = () => createCamp(camp);
  $('camp-delete').onclick = () => {
    if (Object.values(engineData.waves).some(g => g.dungeon?.trialCampId === id)) {
      return studioMessage(tr('Unlink this camp from its field trial first.', 'افصل هذا المعسكر عن الاختبار الميداني أولًا.'), true);
    }
    if (engineData.quests.some(q => q.campId === id)) {
      return studioMessage(tr('Unlink this camp in Story first.', 'افصل المعسكر عن القصة أولاً.'), true);
    }
    delete engineData.camps[id];
    selectedCampId = null;
    refreshEngineStudio();
  };
  previewCamp(id, camp);
}

function renderGateTravel(wrap, gate) {
  const entry = gate.entrance;
  if (!entry || (!gate.dungeon && !entry.alternatives)) return;
  const alternatives = entry.alternatives ?? [];
  const guide = entry.guide;
  const guides = Object.keys(engineData.prefabs).filter(id => {
    const p = engineData.prefabs[id];
    return p.kind === 'npc' && p.interactive && p.mapId === 'city_main';
  });
  const scenes = typeof maps === 'undefined' ? {} : maps;
  const candidates = Object.entries(scenes)
    .filter(([id, map]) => !map.dungeon && (map.rules?.combat ?? id !== 'city_main'))
    .flatMap(([id, map]) => Object.keys(map.spawns).map(spawn => id + '/' + spawn));
  const card = document.createElement('div');
  card.className = 'eng-card';
  const rows = alternatives.length ? [entry, ...alternatives] : [];
  const prices = {e: 20, d: 60, c: 100, b: 40, a: 60};
  card.innerHTML = `
    <div class="eng-card-head"><h4>${tr('Roaming Gate · 17+', 'بوابة متنقلة · 17+')}</h4>
      <button type="button" id="gate-add-spot" ${alternatives.length >= 15 ? 'disabled' : ''}>
        ${tr('+ Replacement', '+ موقع بديل')}</button>
    </div>
    <small>${tr('Replacements enable the Gate Journal and on-foot entry for all ranks. Keep the first Gate open until cleared, then choose another by weight. Land within 2 units.',
      'تفعّل البدائل سجل البوابات والدخول الميداني لكل الرتب. يبقى المدخل الأول مفتوحًا حتى الاجتياز، ثم يُختار موقع آخر حسب الوزن. اجعل الوصول ضمن وحدتين.')}</small>
    ${rows.map((spot, index) => `<div class="eng-grid">
      ${index ? `<label>${tr('Replacement', 'موقع بديل')}<select data-site="${index}" data-field="location">
        ${campOptions(candidates, spot.spawnId && spot.mapId + '/' + spot.spawnId, tr('Choose spawn', 'اختر نقطة'))}
      </select></label>` : `<small>${tr('First', 'الأول')} · ${htmlText(entry.mapId + '/' + entry.spawnId)}</small>`}
      <label>${tr('Weight', 'الوزن')}<input type="number" min="1" max="100" data-site="${index}" data-field="weight" value="${htmlText(spot.weight ?? 1)}"></label>
      <label>${tr('Guide landing', 'وصول الدليل')}<select data-site="${index}" data-field="arrivalId">
        ${campOptions(Object.keys(scenes[spot.mapId]?.spawns ?? {}), spot.arrivalId, tr('At Gate', 'عند البوابة'))}
      </select></label>
      ${index ? `<button type="button" data-copy-site="${index}">${tr('Duplicate', 'نسخ')}</button>
        <button type="button" data-remove-site="${index}">${tr('Remove', 'حذف')}</button>` : ''}
    </div>`).join('')}
    ${rows.length ? `<div class="eng-grid">
      <label>${tr('Delay after clear (s)', 'الانتظار بعد الاجتياز (ث)')}<input type="number" id="gate-delay" min="0" max="86400" value="${htmlText(entry.delaySeconds ?? 0)}"></label>
      ${Object.hasOwn(prices, selectedWaveGate) ? `<label>${tr('Main City guide', 'دليل المدينة')}<select id="gate-guide">
        ${campOptions(guides, guide?.npcId, tr('Walking only', 'سيرًا فقط'))}</select></label>` : ''}
      ${guide ? `<label><input type="checkbox" id="guide-enabled" ${guide.enabled !== false ? 'checked' : ''}>${tr('Offer ride', 'إتاحة الرحلة')}</label>
        <label>${tr('Fare', 'الأجرة')}<input type="number" id="guide-price" min="0" max="1000000" value="${htmlText(guide.price)}"></label>
        <label>${tr('Currency', 'العملة')}<select id="guide-currency">
          ${engineOptions({silver: ['Silver','فضة'], gold: ['Gold','ذهب']}, guide.currency ?? 'silver')}</select></label>` : ''}
    </div><small>${tr('Use an interactive city NPC. The fare pays for travel. Entry keys are checked at the Gate.',
      'اختر شخصية تفاعلية في المدينة. الأجرة للنقل ويُفحص مفتاح الدخول عند البوابة.')}</small>
    <p class="eng-msg-preview" id="gate-travel-preview"></p>` : ''}`;
  wrap.append(card);
  function addSpot(copy = {}) {
    if (alternatives.length >= 15) return;
    const spot = structuredClone(copy);
    delete spot.spawnId;
    delete spot.arrivalId;
    entry.closedSeconds = 0;
    entry.alternatives = [...alternatives, spot];
    renderWavesStudio();
  }
  $('gate-add-spot').onclick = () => addSpot();
  if (!rows.length) return;
  $('wave-closed').disabled = true;
  function preview() {
    const odds = rows.map(p => (p.spawnId || '…') + ' ×' + (p.weight ?? 1));
    const fare = entry.guide;
    const service = fare && fare.enabled !== false
        ? fare.npcId + ' · ' + fare.price + ' ' + (fare.currency === 'gold' ? tr('Gold','ذهب') : tr('Silver','فضة'))
        : tr('Walking only', 'سيرًا فقط');
    $('gate-travel-preview').textContent = [locationError(engineData, scenes), odds.join(' / '),
      (entry.delaySeconds ?? 0) + tr(' s', ' ث'), service].filter(Boolean).join(' · ');
  }
  card.oninput = e => {
    const target = e.target;
    const field = target.dataset.field;
    if (field) {
      const spot = rows[Number(target.dataset.site)];
      if (field === 'location') {
        [spot.mapId, spot.spawnId] = target.value.split('/');
        delete spot.arrivalId;
        return renderWavesStudio();
      }
      if (target.value === '') delete spot[field];
      else spot[field] = field === 'weight' ? Number(target.value) : target.value;
    } else if (target.id === 'gate-delay') entry.delaySeconds = Number(target.value);
    else if (target.id === 'guide-price') guide.price = Number(target.value);
    else if (target.id === 'guide-enabled') guide.enabled = target.checked;
    else if (target.id === 'guide-currency') guide.currency = target.value;
    preview();
  };
  if (Object.hasOwn(prices, selectedWaveGate)) $('gate-guide').onchange = e => {
    if (!e.target.value) delete entry.guide;
    else entry.guide = {price: prices[selectedWaveGate],
      currency: ['a', 'b'].includes(selectedWaveGate) ? 'gold' : 'silver', ...guide, npcId: e.target.value};
    renderWavesStudio();
  };
  card.onclick = e => {
    const {copySite, removeSite} = e.target.dataset;
    if (copySite) return addSpot(rows[Number(copySite)]);
    if (!removeSite) return;
    if (alternatives.length === 1 && guide) {
      return studioMessage(tr('Choose Walking only before removing the last replacement.',
        'اختر السير فقط قبل حذف آخر بديل.'), true);
    }
    alternatives.splice(Number(removeSite) - 1, 1);
    if (!alternatives.length) {
      delete entry.alternatives;
      delete entry.delaySeconds;
      delete entry.weight;
      delete entry.arrivalId;
    }
    renderWavesStudio();
  };
  preview();
}

function renderDungeonControls(wrap, gate) {
  const scenes = typeof maps === 'undefined' ? {} : maps;
  const ids = Object.keys(scenes).filter(id => scenes[id].dungeon);
  const route = gate.dungeon;
  const target = trialTargets[selectedWaveGate];
  const camps = Object.keys(engineData.camps ?? {}).filter(id => engineData.camps[id].enabled);
  const spawns = Object.keys(scenes[route?.mapId]?.spawns ?? {}).filter(id => id !== 'start');
  const npcs = Object.keys(engineData.prefabs).filter(id => {
    const p = engineData.prefabs[id];
    return p.kind === 'npc' && p.interactive;
  });
  function field(key, label, choices, optional = false) {
    const empty = optional ? tr('None', 'بلا') : tr('Choose spawn', 'اختر نقطة');
    return `<label>${label}<select data-route="${key}">${campOptions(choices, route[key], empty)}</select></label>`;
  }
  const card = document.createElement('div');
  card.className = 'eng-card';
  card.innerHTML = `<div class="eng-grid">
    <label>${tr('Dungeon map · 17+', 'خريطة الزنزانة · 17+')}<select id="dungeon-map">
      ${campOptions(ids, route?.mapId, tr('Wave arena', 'ساحة موجات'))}</select></label>
    ${route ? [
      field('checkpointId', tr('Checkpoint', 'نقطة الحفظ'), spawns),
      field('bossSpawnId', tr('Boss spawn', 'نقطة الزعيم'), spawns),
      field('exitId', tr('Exit', 'المخرج'), spawns),
      `<label>${tr('Room trigger radius', 'نصف قطر تفعيل الغرفة')}
        <input type="number" min="2" max="24" step="0.5" data-route="roomRadius" value="${htmlText(route.roomRadius ?? 4.5)}"></label>`,
      `<label><input type="checkbox" data-route="preSpawn" ${route.preSpawn ? 'checked' : ''}>
        ${tr('Pre-spawn room monsters', 'إظهار وحوش الغرفة مسبقًا')}</label>`,
      field('rescueId', tr('Optional rescue', 'الإنقاذ الاختياري'), spawns, true),
      field('scoutId', tr('Report to', 'تقديم التقرير إلى'), npcs, true),
      field('survivorId', tr('Survivor NPC', 'الشخصية الناجية'), npcs, true),
      field('rescueMessageId', tr('Rescue outcome', 'نتيجة الإنقاذ'), engineData.systemMessages.map(m => m.id), true),
      target && field('trialCampId', tr('Field trial · 18+ → ', 'اختبار ميداني · 18+ ← ') + target, camps, true),
      target && field('trialQuestId', tr('Story report · 18+ → ', 'تقرير القصة · 18+ ← ') + target,
        trialReports(engineData, selectedWaveGate), true),
      (route.trialCampId || route.trialQuestId) && `<label>${tr('One-time XP limit', 'حد الخبرة لمرة واحدة')}
        <input type="number" min="0" max="10000000" data-route="trialXp" value="${htmlText(route.trialXp ?? 0)}"></label>`
    ].join('') : ''}
    </div><small>${tr('Create a dungeon in Scene. Set its entrance above. Give each wave a distinct room spawn on a clear path. The scout receives reports after exit.',
      'أنشئ زنزانة في المشهد واختر مدخلها أعلاه. عيّن نقطة غرفة مختلفة لكل موجة على مسار سالك. يتلقى الكشّاف التقرير بعد الخروج.')}</small>
    ${route && target ? `<small>${tr('Exit and complete either the camp with all clues or the selected report. Both paths share one XP award and replace repeat clears and the Red Tower requirement.',
      'اخرج وأكمل المعسكر بكل أدلته أو سلّم التقرير المحدد. يشترك المساران في مكافأة خبرة واحدة ويغنيان عن تكرار الاجتياز وشرط البرج للبوابة الحمراء.')}</small>` : ''}
    ${route ? '<p id="dungeon-preview" class="eng-msg-preview"></p>' : ''}`;
  wrap.append(card);
  $('dungeon-map').onchange = e => {
    const mapId = e.target.value;
    if (!mapId && gate.entrance?.alternatives?.length) {
      e.target.value = route?.mapId ?? '';
      return studioMessage(tr('Remove Gate replacements first.', 'احذف المواقع البديلة للبوابة أولاً.'), true);
    }
    if (!mapId && engineData.quests.some(q => q.metric === 'reportDungeon' && q.gateRank === selectedWaveGate)) {
      e.target.value = route.mapId;
      return studioMessage(tr('Unlink the report quest first.', 'افصل مهمة التقرير أولاً.'), true);
    }
    if (!mapId) delete gate.dungeon;
    else {
      const points = scenes[mapId].spawns;
      gate.dungeon = {...route, mapId};
      for (const [field, id] of [['checkpointId', 'checkpoint'], ['bossSpawnId', 'boss'], ['exitId', 'exit']]) {
        if (!points[gate.dungeon[field]] && points[id]) gate.dungeon[field] = id;
      }
      (gate.waves ?? []).forEach((wave, i) => {
        const id = 'room_' + (i + 1);
        if (!points[wave.spawnId] && points[id]) wave.spawnId = id;
      });
    }
    engineData.waves[selectedWaveGate] = gate;
    renderWavesStudio();
  };
  if (route) previewDungeon(gate);
}

function previewDungeon(gate) {
  const route = gate.dungeon;
  const scenes = typeof maps === 'undefined' ? {} : maps;
  const positions = scenes[route.mapId]?.spawns ?? {};
  const steps = dungeonPath(gate).map(id => positions[id] ? id + ' (' + positions[id].join(', ') + ')' : id || '…');
  const warning = dungeonError({...engineData, waves: {...engineData.waves,
    [selectedWaveGate]: {...gate, enabled: true}}}, scenes);
  $('dungeon-preview').textContent = [tr('Route preview', 'معاينة المسار'), warning, steps.join(' → '),
    route.rescueId && tr('Detour · ', 'مسار جانبي · ') + route.rescueId,
    route.scoutId && tr('Report · ', 'التقرير · ') + route.scoutId,
    (route.trialCampId || route.trialQuestId) && tr('Trial ', 'اختبار ') + trialTargets[selectedWaveGate] + ' · ' +
      [route.trialCampId, route.trialQuestId].filter(Boolean).join(tr(' or ', ' أو ')) +
      tr(' · up to ', ' · حتى ') + (route.trialXp ?? 0) + tr(' XP', ' خبرة')].filter(Boolean).join(' · ');
}

const maxTowerFloor = 1000000;
const towerNumbers = {
  first: ['First floor', 'أول طابق', 1, maxTowerFloor],
  last: ['Last floor', 'آخر طابق', 1, maxTowerFloor],
  seed: ['Arena seed', 'بذرة الساحة', 0, 2147483647],
  difficultyCap: ['Stop scaling at floor', 'تثبيت الصعوبة عند الطابق', 1, maxTowerFloor],
  healPercent: ['Heal between waves %', 'العلاج بين الموجات ٪', 0, 100],
  rewardCap: ['Cap rewards at floor', 'تثبيت المكافآت عند الطابق', 1, maxTowerFloor],
  silver: ['Silver', 'فضة', 0, 1000000],
  gold: ['Gold', 'ذهب', 0, 1000000],
  crystals: ['Mana crystals', 'بلورات المانا', 0, 1000000],
  shards: ['Shadow shards', 'شظايا الظل', 0, 1000000]
};

function towerArenaError(bands, scenes) {
  for (const [id, band] of Object.entries(bands ?? {})) {
    const arena = band?.arena;
    if (arena == null) continue;
    const bad = tr('Check Tower arena ', 'راجع ساحة البرج ') + id + ' · ';
    const valid = value => typeof value === 'string' && /^[a-z0-9_]{1,80}$/.test(value);
    if (!valid(arena.mapId) || !Array.isArray(arena.enemySpawns) ||
        !arena.enemySpawns.length || arena.enemySpawns.length > 12) return bad + tr('Choose 1–12 enemy spawns', 'اختر 1–12 نقطة للأعداء');
    const ids = ['start', ...arena.enemySpawns, arena.bossSpawnId];
    if (!ids.every(valid) || new Set(ids).size !== ids.length) return bad + tr('Use distinct spawns', 'اختر نقاطًا مختلفة');
    if (!scenes) continue;
    const map = scenes[arena.mapId];
    if (!map?.dungeon || map.rules?.combat === false) return bad + arena.mapId;
    const clear = mapClearance(map, true);
    const used = new Set();
    for (const point of ids) {
      const p = map.spawns[point];
      if (!Array.isArray(p) || !clear(p) || used.has(p.join()) ||
          !clearSpawnPath(map.spawns.start, p, clear)) return bad + point;
      used.add(p.join());
    }
  }
  return '';
}

function validateTowerBands(bands) {
  if (bands == null) return;
  if (typeof bands !== 'object' || Array.isArray(bands) || Object.keys(bands).length > 64) {
    throw Error(tr('Use up to 64 Tower rules.', 'استخدم حتى 64 قاعدة للبرج.'));
  }
  const ranges = [];
  for (const [id, band] of Object.entries(bands)) {
    const fail = field => { throw Error(tr('Check Tower rule ', 'راجع قاعدة البرج ') + id + ' · ' + field); };
    if (!/^[a-z][a-z0-9_]{0,47}$/.test(id) || !band || typeof band !== 'object' ||
        Array.isArray(band) || !Object.hasOwn(band, 'first')) fail('id / first');
    const rank = value => typeof value === 'string' && Object.hasOwn(DEFAULT_CATALOG.gates, value);
    if (!rank(band.rank) || (band.lootRank != null && !rank(band.lootRank))) fail('rank');
    if (band.layout != null && (typeof band.layout !== 'string' ||
        !Object.hasOwn(arenaLayouts, band.layout))) fail('layout');
    if (band.hazards != null && typeof band.hazards !== 'boolean') fail('hazards');
    for (const [field, [, , min, max]] of Object.entries(towerNumbers)) {
      const value = band[field];
      if (!Object.hasOwn(band, field)) continue;
      if (value == null && ['seed', 'silver', 'gold', 'crystals', 'shards'].includes(field)) continue;
      if (!Number.isInteger(value) || value < min || value > max) fail(field);
    }
    const first = band.first, last = band.last ?? maxTowerFloor;
    if (last < first) fail('last');
    const overlap = ranges.find(r => (first === last) === (r.first === r.last) &&
      first <= r.last && r.first <= last);
    if (overlap) fail(tr('Overlaps ', 'يتداخل مع ') + overlap.id);
    ranges.push({id, first, last});
  }
}

function resolveTowerFloor(floor) {
  const matches = Object.entries(engineData.towerBands ?? {}).filter(([, b]) =>
    b.first <= floor && floor <= (b.last ?? maxTowerFloor));
  matches.sort(([, a], [, b]) => a.first - b.first || (b.last ?? maxTowerFloor) - (a.last ?? maxTowerFloor));
  const band = Object.assign({}, ...matches.map(([, b]) => b));
  const rank = band.rank ?? (floor >= 15 ? 'red' : floor >= 10 ? 's' : floor >= 6 ? 'a' : floor >= 3 ? 'c' : 'e');
  return {rank, band, sources: matches.map(([id]) => id)};
}

function previewTowerFloor() {
  const output = $('tower-preview');
  const floor = towerPreviewFloor;
  try {
    validateTowerBands(engineData.towerBands);
    const error = towerArenaError(engineData.towerBands, typeof maps === 'undefined' ? null : maps);
    if (error) throw Error(error);
    if (!Number.isInteger(floor) || floor < 1 || floor > maxTowerFloor) {
      throw Error(tr('Choose a floor from 1 to 1000000.', 'اختر طابقًا بين 1 و1000000.'));
    }
    const {rank, band, sources} = resolveTowerFloor(floor);
    const gate = engineData.waves[rank];
    const encounter = gate?.tower === true ? gate : null;
    const layout = band.layout ?? encounter?.layout ?? 'standard';
    const seed = band.seed ?? encounter?.layoutSeed;
    const scale = 0.8 + Math.min(floor, band.difficultyCap ?? (sources.length ? 100 : floor)) * 0.28;
    const reward = Math.min(floor, band.rewardCap ?? (sources.length ? 100 : floor));
    const pillars = layout === 'open' ? 0 : layout === 'lanes' || ['b', 'a', 's', 'red'].includes(rank) ? 6 : 4;
    const boss = encounter ? encounter.bossId : floor % 5 === 0 ? 'boss' : null;
    output.textContent = [
      sources.join(' → ') || tr('Default floors', 'الطوابق الافتراضية'), rank.toUpperCase(),
      band.arena ? [band.arena.mapId, 'start', ...band.arena.enemySpawns, band.arena.bossSpawnId].join(' · ') :
        tr(...arenaLayouts[layout]) + ' · ' + pillars + tr(' pillars', ' أعمدة'),
      !band.arena && (seed == null ? tr('Random seed', 'بذرة عشوائية') : '#' + seed),
      encounter ? encounter.waves.length + tr(' waves', ' موجات') :
        (3 + Math.min(6, Math.floor(floor / 2))) + tr(' generated enemies', ' أعداء مولدون'),
      boss && tr('Boss ', 'الزعيم ') + boss,
      tr('Base HP ×', 'الصحة الأساسية ×') + scale.toFixed(2),
      tr('Damage ×', 'الضرر ×') + (0.75 + scale * 0.35).toFixed(2),
      tr('Heal ', 'علاج ') + (band.healPercent ?? 14) + '%',
      band.hazards === false || ['e', 'c'].includes(rank) ? tr('No hazards', 'بلا مخاطر') : tr('Biome hazards', 'مخاطر البيئة'),
      tr('Silver ', 'فضة ') + (band.silver ?? 45 + reward * 18),
      tr('Gold ', 'ذهب ') + (band.gold ?? 30 + reward * 12),
      tr('Crystals ', 'بلورات ') + (band.crystals ?? Math.round(10 + Math.min(40, reward * 0.8))),
      tr('Shards ', 'شظايا ') + (band.shards ?? Math.round(3 + Math.min(26, reward * 0.55) + Math.floor(reward / 5) * 2)),
      tr('Gear odds ', 'احتمالات العتاد ') + (band.lootRank ?? rank).toUpperCase()
    ].filter(Boolean).join(' · ');
  } catch (error) {
    output.textContent = error.message;
  }
}

function createTowerBand(source, exact = false) {
  const bands = engineData.towerBands ??= {};
  if (Object.keys(bands).length >= 64) return studioMessage(tr('Limit 64 rules.', 'الحد 64 قاعدة.'), true);
  const first = exact ? towerPreviewFloor : 1 + Math.max(0, ...Object.values(bands)
    .filter(b => b.first !== (b.last ?? maxTowerFloor)).map(b => b.last ?? maxTowerFloor));
  if (!Number.isInteger(first) || first < 1 || first > maxTowerFloor) {
    return studioMessage(tr('Check the floor or shorten the last band.', 'تحقق من الطابق أو قصّر النطاق الأخير.'), true);
  }
  const last = exact ? first : Math.min(maxTowerFloor, first + (source ? (source.last ?? maxTowerFloor) - source.first : 4));
  if (first === last && Object.values(bands).some(b => b.first === first && (b.last ?? maxTowerFloor) === first)) {
    return studioMessage(tr('This floor already has an override.', 'لهذا الطابق قاعدة خاصة بالفعل.'), true);
  }
  const id = unusedEngineId(bands, (exact ? 'floor_' : 'band_') + first);
  const rank = source?.rank ?? resolveTowerFloor(first).rank;
  bands[id] = {...structuredClone(source ?? {}), first, last, rank};
  selectedTowerBand = id;
  towerPreviewFloor = first;
  refreshEngineStudio();
}

function towerArenaControls(band) {
  const scenes = typeof maps === 'undefined' ? {} : maps;
  const ids = Object.keys(scenes).filter(id => scenes[id].dungeon);
  const arena = band.arena;
  const spawns = Object.keys(scenes[arena?.mapId]?.spawns ?? {}).filter(id => id !== 'start');
  return `<label>${tr('Scene arena', 'ساحة المشهد')}<select data-tower="arena">
    <option value="">${tr('Inherit', 'توريث')}</option>
    <option value="-" ${arena === null ? 'selected' : ''}>${tr('Generated', 'مولّدة')}</option>
    ${campOptions(ids, arena?.mapId)}
    </select></label>
    ${arena ? `<label>${tr('Boss spawn', 'نقطة الزعيم')}<select data-tower="bossSpawnId">
      ${campOptions(spawns, arena.bossSpawnId, tr('Choose spawn', 'اختر نقطة'))}</select></label>
      <fieldset><legend>${tr('Enemy spawns', 'نقاط الأعداء')}</legend>
      ${[...new Set([...spawns, ...arena.enemySpawns])].map(id => `<label>
        <input type="checkbox" data-tower="enemySpawns" value="${htmlText(id)}"
          ${arena.enemySpawns.includes(id) ? 'checked' : ''}> ${htmlText(id)}</label>`).join('')}</fieldset>` : ''}`;
}

function renderTowerStudio(wrap) {
  const bands = engineData.towerBands ?? {};
  const ids = Object.keys(bands).sort((a, b) => bands[a].first - bands[b].first);
  if (!Object.hasOwn(bands, selectedTowerBand)) selectedTowerBand = ids[0] ?? null;
  const band = bands[selectedTowerBand];
  const inherit = tr('Inherit', 'توريث');
  const number = field => {
    const [en, ar, min, max] = towerNumbers[field];
    return `<label>${tr(en, ar)}<input type="number" min="${min}" max="${max}" data-tower="${field}"
      placeholder="${field === 'last' ? maxTowerFloor : inherit}" value="${htmlText(band[field] ?? '')}"></label>`;
  };
  const ranks = Object.fromEntries(Object.keys(DEFAULT_CATALOG.gates).map(id => [id, [id.toUpperCase(), id.toUpperCase()]]));
  const select = (field, label, options) => `<label>${label}<select data-tower="${field}">
    ${field === 'rank' ? '' : `<option value="">${inherit}</option>`}
    ${engineOptions(options, String(band[field]))}</select></label>`;
  const card = document.createElement('div');
  card.className = 'eng-card';
  card.innerHTML = `<div class="eng-card-head"><h3>${tr('Abyss Tower', 'برج الهاوية')}</h3>
    <label>${tr('Test floor', 'اختبار الطابق')} <input type="number" min="1" max="${maxTowerFloor}" data-tower="preview" value="${towerPreviewFloor}"></label>
    <button type="button" id="tower-exact">${tr('Override this floor', 'تخصيص هذا الطابق')}</button></div>
    <output class="eng-msg-preview" id="tower-preview"></output>
    <p>${tr('A single floor inherits empty fields from its band. Gaps use the original Tower. To edit enemies, choose the rank in Waves and enable it for Tower floors.',
        'يرث الطابق المفرد الحقول الفارغة من نطاقه. تستخدم الفجوات البرج الأصلي. لتعديل الأعداء اختر الرتبة في الموجات وفعّلها لطوابق البرج.')}</p>
    ${band ? `<div class="eng-card-head"><select id="tower-rule" aria-label="${tr('Floor rules', 'قواعد الطوابق')}">
        ${ids.map(id => `<option value="${htmlText(id)}" ${id === selectedTowerBand ? 'selected' : ''}>${htmlText(id)} · ${htmlText(bands[id].first)}–${htmlText(bands[id].last ?? maxTowerFloor)}</option>`).join('')}
      </select><button type="button" id="tower-copy">${tr('Duplicate', 'نسخ')}</button>
      <button type="button" id="tower-delete" class="danger">${tr('Delete rule', 'حذف القاعدة')}</button></div>
      <div class="eng-grid">${number('first')}${number('last')}${select('rank', tr('Encounter rank', 'رتبة المواجهة'), ranks)}
        ${towerArenaControls(band)}
        ${select('layout', tr('Generated pillars', 'الأعمدة المولّدة'), arenaLayouts)}${number('seed')}
        ${select('hazards', tr('Hazards', 'المخاطر'), {true: ['Biome', 'حسب البيئة'], false: ['Off', 'إيقاف']})}
        ${number('difficultyCap')}${number('healPercent')}</div>
      <small>${tr('Use Scene → + Dungeon map. Keep clear paths from start to every enemy and boss. Generated arenas use the pillar layout and seed.',
        'استخدم المشهد ← إضافة خريطة زنزانة. أبقِ المسار من البداية إلى كل عدو والزعيم سالكًا. تستخدم الساحات المولّدة توزيع الأعمدة والبذرة.')}</small>
      <h4>${tr('Floor rewards', 'مكافآت الطابق')}</h4>
      <div class="eng-grid">${number('rewardCap')}${select('lootRank', tr('Gear odds', 'احتمالات العتاد'), ranks)}
        ${number('silver')}${number('gold')}${number('crystals')}${number('shards')}</div>
      <small>${tr('New bands cap scaling and rewards at floor 100 and heal 14%. Leave amounts blank for scaled rewards or enter zero to disable a payout.',
        'تتوقف زيادة الصعوبة والمكافآت افتراضيًا عند الطابق 100 والعلاج 14٪. اترك المبلغ فارغًا للتحجيم أو ضع صفرًا لتعطيله.')}</small>` : ''}
  `;
  wrap.append(card);
  wrap.onclick = null;
  wrap.oninput = ({target}) => {
    const key = target.dataset.tower;
    if (!key) return;
    if (key === 'arena') {
      if (!target.value) delete band.arena;
      else if (target.value === '-') band.arena = null;
      else {
        const spawns = Object.keys(maps[target.value].spawns).filter(id => id !== 'start');
        const boss = spawns.includes('boss') ? 'boss' : spawns.at(-1);
        const enemy = spawns.find(id => id !== boss);
        band.arena = {...band.arena, mapId: target.value, enemySpawns: enemy ? [enemy] : [], bossSpawnId: boss};
      }
      return renderWavesStudio();
    }
    if (key === 'enemySpawns') {
      const chosen = new Set(band.arena.enemySpawns);
      if (target.checked) chosen.add(target.value);
      else chosen.delete(target.value);
      band.arena.enemySpawns = [...chosen];
    } else if (key === 'bossSpawnId') band.arena.bossSpawnId = target.value;
    else if (key === 'preview') towerPreviewFloor = Number(target.value);
    else if (target.value === '') delete band[key];
    else if (key === 'hazards') band[key] = target.value === 'true';
    else band[key] = target.type === 'number' ? Number(target.value) : target.value;
    if (key === 'first' || key === 'last') {
      const option = $('tower-rule').selectedOptions?.[0];
      if (option) option.textContent = selectedTowerBand + ' · ' + (band.first ?? '?') + '–' + (band.last ?? maxTowerFloor);
    }
    previewTowerFloor();
  };
  $('tower-exact').onclick = () => createTowerBand(null, true);
  if (band) {
    $('tower-rule').onchange = e => {
      selectedTowerBand = e.target.value;
      towerPreviewFloor = bands[selectedTowerBand].first;
      renderWavesStudio();
    };
    $('tower-copy').onclick = () => createTowerBand(band);
    $('tower-delete').onclick = () => {
      if (!confirm(tr('Delete this floor rule?', 'حذف قاعدة الطابق؟'))) return;
      delete bands[selectedTowerBand];
      renderWavesStudio();
    };
  }
  previewTowerFloor();
}

function encounterChoices(kind) {
  const choices = new Map();
  for (const id of enemyBehaviors) {
    if ((id === 'boss') === (kind === 'boss')) choices.set(id, id);
  }
  for (const [id, prefab] of Object.entries(engineData.prefabs)) {
    if (prefab.retired || (prefab.kind ?? 'monster') !== kind) continue;
    const name = tr(prefab.labelEn || prefab.labelAr, prefab.labelAr || prefab.labelEn);
    choices.set(id, name ? name + ' · ' + id : id);
  }
  return choices;
}

function encounterOptions(choices, selected) {
  // Older IDs and retired prefabs must survive opening the editor.
  const current = choices.has(selected) ? '' :
    `<option selected value="${htmlText(selected)}">${htmlText(selected)}</option>`;
  return current + Array.from(choices, ([id, label]) =>
    `<option value="${htmlText(id)}" ${id === selected ? 'selected' : ''}>${htmlText(label)}</option>`).join('');
}

function renderEncounterReturnBar() {
  const bar = $('encounter-return-bar');
  if (!bar) return;
  if (!guidedEncounterReturn || mode !== 'scene') {
    bar.hidden = true;
    return;
  }
  const ret = guidedEncounterReturn;
  const label = ret.type === 'camp'
    ? tr('Camp · ', 'معسكر · ') + ret.id
    : tr('Dungeon · Gate ', 'زنزانة · البوابة ') + ret.rank.toUpperCase();
  const hint = ret.type === 'camp'
    ? tr('Place a camp center and optional pack, patrol and alarm points.',
      'ضع مركز المعسكر وأضف نقاط المجموعة والدورية والجرس عند الحاجة.')
    : tr('Place clear spawns for entrance, room_1+, checkpoint, boss and exit.',
      'ضع نقاطًا سالكة للمدخل والغرف ونقطة الحفظ والزعيم والمخرج.');
  bar.hidden = false;
  bar.innerHTML = `<span class="mono-note"><strong>${htmlText(label)}</strong> · ${htmlText(hint)}</span>
    <button type="button" id="encounter-return-btn" class="primary">${tr('← Return to encounter', '← العودة للمواجهة')}</button>
    <button type="button" id="encounter-dismiss-btn">${tr('Dismiss', 'إخفاء')}</button>`;
  $('encounter-return-btn').onclick = () => {
    if (ret.type === 'camp' && engineData.camps?.[ret.id]) {
      selectedCampId = ret.id;
    } else {
      selectedCampId = null;
      selectedWaveGate = ret.rank;
    }
    guidedEncounterOpen = true;
    mode = 'waves';
    if (typeof refresh === 'function') refresh();
    else refreshEngineStudio();
  };
  $('encounter-dismiss-btn').onclick = () => {
    guidedEncounterReturn = null;
    renderEncounterReturnBar();
  };
}

function goToSceneForEncounter(type, targetMapId) {
  if (!targetMapId || !maps[targetMapId]) {
    return studioMessage(tr('Choose or create a map first.', 'اختر أو أنشئ خريطة أولًا.'), true);
  }
  guidedEncounterReturn = {
    type,
    id: type === 'camp' ? selectedCampId : selectedWaveGate,
    rank: selectedWaveGate,
    mapId: targetMapId
  };
  mapId = targetMapId;
  selected = Object.keys(maps[targetMapId].spawns ?? {})[0] ?? Object.keys(maps[targetMapId].objects ?? {})[0];
  mode = 'scene';
  if (typeof resetView === 'function') resetView();
  if (typeof refresh === 'function') refresh();
  else refreshEngineStudio();
}

function renderGuidedEncounter(host, camp, gate) {
  if (!host) return;
  host.replaceChildren();
  const isCamp = guidedEncounterType === 'camp';
  const activeCamp = camp || null;
  const noCaptain = activeCamp?.captainEnabled === false;
  const activeDungeon = !camp && gate?.dungeon ? gate : null;
  const targetRank = camp ? (camp.rank ?? 'e') : selectedWaveGate;
  const selectedMapId = camp ? camp.mapId : (gate?.dungeon?.mapId || '');
  const enabledFlag = camp ? camp.enabled === true : gate?.enabled === true;

  const panel = document.createElement('details');
  panel.className = 'eng-card guided-panel';
  panel.open = guidedEncounterOpen;
  panel.ontoggle = () => { guidedEncounterOpen = panel.open; };

  const presetOptions = [
    `<option value="" ${guidedEncounterPreset === '' ? 'selected' : ''}>${tr('Blank starting draft', 'مسودة فارغة')}</option>`,
    ...encounterExamples.map((ex, i) =>
      `<option value="${i}" ${guidedEncounterPreset === String(i) ? 'selected' : ''}>${htmlText(tr(...ex.name))}</option>`)
  ].join('');

  const presetObj = guidedEncounterPreset === '' ? null : encounterExamples[Number(guidedEncounterPreset)];
  const presetPreview = presetObj
    ? tr(...presetObj.help) + ' · ' + presetObj.enemies.map(e => `${e.id} ×${e.count}`).join(' · ') +
      ' · ' + tr('Max Alive ', 'الحد الأقصى ') + presetObj.maxAlive
    : tr('Start with an empty encounter draft and add enemies manually below.',
      'ابدأ بمسودة مواجهة فارغة وأضف الأعداء يدويًا بالأسفل.');

  const checks = [];
  let nextAction = '';
  let validationError = '';
  if (isCamp) {
    if (!activeCamp) {
      checks.push(['todo', tr('Create or select a camp draft.', 'أنشئ أو اختر مسودة معسكر.')]);
      nextAction = tr('Click "Create camp draft" in Step 1.', 'اضغط "إنشاء مسودة معسكر" في الخطوة 1.');
    } else {
      const m = maps[activeCamp.mapId];
      const sp = m?.spawns ?? {};
      checks.push([m && !m.dungeon ? 'ok' : 'todo', tr('Combat map: ', 'خريطة القتال: ') + (activeCamp.mapId || '—')]);
      const centerLabel = noCaptain ? tr('Camp center: ', 'مركز المعسكر: ') : tr('Captain spawn: ', 'نقطة القائد: ');
      checks.push([sp[activeCamp.spawnId] ? 'ok' : 'todo', centerLabel + (activeCamp.spawnId || tr('missing', 'غير محددة'))]);
      const packCount = (activeCamp.waves ?? []).length;
      const hasPatrol = (activeCamp.waves ?? []).some(w => w.patrolId && sp[w.patrolId]);
      checks.push([packCount ? 'ok' : 'todo', tr('Enemy packs: ', 'مجموعات الأعداء: ') + packCount]);
      checks.push([hasPatrol ? 'ok' : 'opt', tr('Optional patrol & alarm: ', 'الدورية والإنذار (اختياري): ') +
        (hasPatrol ? tr('patrol set', 'دورية محددة') : tr('none', 'لا يوجد')) + ' · ' +
        (activeCamp.alarmId && sp[activeCamp.alarmId] ? tr('alarm set', 'إنذار محدد') : tr('no alarm', 'بلا إنذار'))]);
      validationError = campLocationError({[selectedCampId]: {...activeCamp, enabled: true}}, maps);
      if (!m || m.dungeon) nextAction = tr('Pick a non-dungeon combat map.', 'اختر خريطة قتال غير زنزانة.');
      else if (!sp[activeCamp.spawnId]) nextAction = noCaptain
        ? tr('Place and pick the Camp center.', 'ضع واختر مركز المعسكر.')
        : tr('Place and pick the Captain spawn.', 'ضع واختر نقطة القائد.');
      else if (!packCount) nextAction = tr('Add at least one enemy pack below.', 'أضف مجموعة أعداء واحدة على الأقل بالأسفل.');
      else if (validationError) nextAction = validationError;
      else nextAction = tr('Review the packs and camp settings, then enable or export.', 'راجع المجموعات وإعدادات المعسكر ثم فعّل أو صدّر.');
    }
  } else {
    const d = gate?.dungeon;
    const m = d ? maps[d.mapId] : null;
    const sp = m?.spawns ?? {};
    const ent = gate?.entrance;
    const entOk = !!(ent && maps[ent.mapId]?.spawns?.[ent.spawnId]);
    checks.push([entOk ? 'ok' : 'todo', tr('Outdoor entrance: ', 'المدخل الخارجي: ') +
      (ent ? `${ent.mapId}/${ent.spawnId}` : tr('missing', 'غير محدد'))]);
    checks.push([m && m.dungeon ? 'ok' : 'todo', tr('Dungeon map: ', 'خريطة الزنزانة: ') + (d?.mapId || tr('not linked', 'غير مرتبطة'))]);
    const roomIds = (gate?.waves ?? []).map(w => w.spawnId).filter(id => id && sp[id]);
    const distinctRooms = new Set(roomIds).size;
    checks.push([distinctRooms && distinctRooms === (gate?.waves ?? []).length ? 'ok' : 'todo',
      tr('Distinct room spawns: ', 'نقاط الغرف المميزة: ') + distinctRooms + '/' + (gate?.waves?.length ?? 0)]);
    checks.push([d && sp[d.checkpointId] ? 'ok' : 'todo', tr('Checkpoint: ', 'نقطة الحفظ: ') + (d?.checkpointId || '—')]);
    checks.push([d && sp[d.bossSpawnId] ? 'ok' : 'todo', tr('Boss spawn: ', 'نقطة الزعيم: ') + (d?.bossSpawnId || '—')]);
    checks.push([d && sp[d.exitId] ? 'ok' : 'todo', tr('Exit: ', 'المخرج: ') + (d?.exitId || '—')]);
    if (d) {
      validationError = dungeonError({...engineData, waves: {...engineData.waves,
        [selectedWaveGate]: {...gate, enabled: true}}}, maps);
    }
    if (!entOk) nextAction = tr('Choose an outdoor entrance spawn (#wave-entrance).', 'اختر نقطة مدخل خارجي (#wave-entrance).');
    else if (!d || !m?.dungeon) nextAction = tr('Link a dungeon map (#dungeon-map) or create one in Scene.', 'اربط خريطة زنزانة (#dungeon-map) أو أنشئ واحدة في المشهد.');
    else if (!sp[d.checkpointId] || !sp[d.bossSpawnId] || !sp[d.exitId]) nextAction = tr('Set checkpoint, boss, and exit spawns.', 'حدد نقاط الحفظ والزعيم والمخرج.');
    else if (!(gate?.waves?.length)) nextAction = tr('Add at least one room wave below.', 'أضف موجة غرفة واحدة على الأقل بالأسفل.');
    else if (validationError) nextAction = validationError;
    else nextAction = tr('Ready: validate matching world + engine bundle before enabling.', 'جاهز: تحقق من حزمة العالم والمحرك قبل التفعيل.');
  }

  panel.innerHTML = `
    <summary>${tr('Guided encounter authoring · Camp & Walkable dungeon', 'الإعداد الموجّه للمواجهة · معسكر أو زنزانة')}</summary>
    <div class="guided-steps">
      <div class="guided-step">
        <h4>1. ${tr('Choose encounter', 'اختيار المواجهة')}</h4>
        <div class="guided-row">
          <button type="button" id="guided-type-camp" aria-pressed="${isCamp}">${tr('Camp', 'معسكر')}</button>
          <button type="button" id="guided-type-dungeon" aria-pressed="${!isCamp}">${tr('Walkable dungeon', 'زنزانة قابلة للمشي')}</button>
        </div>
        <label>${tr('Starting preset', 'نموذج البداية')}
          <select id="guided-preset">${presetOptions}</select>
        </label>
        <p class="mono-note" id="guided-preset-preview">${htmlText(presetPreview)}</p>
        <div class="guided-row">
          <button type="button" id="guided-shuffle">${tr('Preview random example', 'معاينة مثال عشوائي')}</button>
          <button type="button" id="guided-create" class="primary">${isCamp
            ? tr('Create camp draft', 'إنشاء مسودة معسكر')
            : tr('Apply preset to Gate', 'تطبيق النموذج على البوابة')}</button>
        </div>
        <div class="guided-row">
          <span class="guided-badge">${tr('Map', 'الخريطة')}: ${htmlText(selectedMapId || '—')}</span>
          <span class="guided-badge">${tr('Rank', 'الرتبة')}: ${htmlText(String(targetRank).toUpperCase())}</span>
          <span class="guided-badge ${enabledFlag ? 'on' : 'off'}">${enabledFlag ? tr('Enabled', 'مفعّل') : tr('Disabled draft', 'مسودة غير مفعّلة')}</span>
        </div>
      </div>
      <div class="guided-step">
        <h4>2. ${tr('Place positions in Scene', 'تحديد المواضع في المشهد')}</h4>
        <ul class="guided-checklist">
          ${checks.map(([cls, text]) => `<li class="${cls}">${cls === 'ok' ? '✓' : cls === 'opt' ? '·' : '○'} ${htmlText(text)}</li>`).join('')}
        </ul>
        <div class="guided-row">
          <button type="button" id="guided-open-scene" ${selectedMapId && maps[selectedMapId] ? '' : 'disabled'}>${isCamp
            ? tr('Open map in Scene', 'فتح الخريطة في المشهد')
            : tr('Open dungeon in Scene', 'فتح الزنزانة في المشهد')}</button>
          ${!isCamp && gate?.entrance?.mapId && maps[gate.entrance.mapId]
            ? `<button type="button" id="guided-open-entrance">${tr('Open entrance map', 'فتح خريطة المدخل')}</button>` : ''}
        </div>
      </div>
      <div class="guided-step">
        <h4>3. ${tr('Choose enemies & boss', 'اختيار الأعداء والزعيم')}</h4>
        <p class="mono-note">${tr('Boss / Captain:', 'الزعيم / القائد:')} <strong>${noCaptain ? tr('No captain', 'بلا قائد') : htmlText(gate?.bossId ?? (isCamp ? 'boss' : 'enemy.boss'))}</strong> ·
          ${tr('Waves / Packs:', 'الموجات / المجموعات:')} <strong>${gate?.waves?.length ?? 0}</strong></p>
        <p>${noCaptain ? tr('Clear every pack to finish this camp.', 'اهزم كل المجموعات لتطهير المعسكر.')
          : tr('Use the Boss/Captain and Monster selectors below. Preview shuffle never edits your draft.',
            'استخدم قوائم الزعيم والوحوش بالأسفل. معاينة المثال العشوائي لا تعدّل مسودتك.')}</p>
        <p class="mono-note"><strong>${tr('Next:', 'التالي:')}</strong> ${htmlText(nextAction)}</p>
      </div>
      <div class="guided-step">
        <h4>4. ${tr('Preview & validate', 'المعاينة والتحقق')}</h4>
        <p class="${validationError ? 'guided-error' : 'guided-ok'}">${validationError
          ? htmlText(validationError)
          : tr('No location conflicts detected. Review route preview below before enabling or exporting.',
            'لا توجد تعارضات في المواقع. راجع معاينة المسار بالأسفل قبل التفعيل أو التصدير.')}</p>
        <p class="mono-note">${noCaptain ? tr('No captain requires Android build 21+.', 'يتطلب خيار بلا قائد بناء أندرويد 21 فأحدث.')
          : tr('Minimum target: Build 17+ (18+ for field trials). Publishing remains an explicit action.',
            'الحد الأدنى للهدف: البناء 17+ (18+ للاختبارات الميدانية). يبقى النشر إجراءً يدويًا صريحًا.')}</p>
      </div>
    </div>`;

  host.append(panel);

  $('guided-type-camp').onclick = () => {
    guidedEncounterType = 'camp';
    guidedEncounterOpen = true;
    renderWavesStudio();
  };
  $('guided-type-dungeon').onclick = () => {
    guidedEncounterType = 'dungeon';
    guidedEncounterOpen = true;
    if (selectedCampId) selectedCampId = null;
    renderWavesStudio();
  };
  $('guided-preset').onchange = e => {
    guidedEncounterPreset = e.target.value;
    renderWavesStudio();
  };
  $('guided-shuffle').onclick = () => {
    const idx = Math.floor(Math.random() * encounterExamples.length);
    guidedEncounterPreset = String(idx);
    renderWavesStudio();
  };
  $('guided-create').onclick = () => {
    const chosen = guidedEncounterPreset === '' ? null : encounterExamples[Number(guidedEncounterPreset)];
    guidedEncounterOpen = true;
    if (isCamp) {
      createCamp(null, chosen);
      studioMessage(tr('Camp draft created (disabled). Next: place Captain spawn in Scene.',
        'أُنشئت مسودة معسكر (غير مفعّلة). التالي: ضع نقطة القائد في المشهد.'));
    } else {
      const next = structuredClone(engineData.waves[selectedWaveGate] ?? {bossId: 'enemy.boss', bossPhases: [0.5], waves: []});
      next.enabled = false;
      if (chosen) next.waves = [...(next.waves ?? []), exampleWave(chosen)];
      engineData.waves[selectedWaveGate] = next;
      refreshEngineStudio();
      studioMessage(chosen
        ? tr('Preset appended to Gate draft (disabled). Assign a distinct Room spawn before enabling.',
          'أُضيف النموذج إلى مسودة البوابة (غير مفعّلة). عيّن نقطة غرفة مميزة قبل التفعيل.')
        : tr('Blank Gate draft ready (disabled). Link an entrance and dungeon map.',
          'مسودة البوابة الفارغة جاهزة (غير مفعّلة). اربط المدخل وخريطة الزنزانة.'));
    }
  };
  if ($('guided-open-scene')) {
    $('guided-open-scene').onclick = () => goToSceneForEncounter(isCamp ? 'camp' : 'dungeon', selectedMapId);
  }
  if ($('guided-open-entrance')) {
    $('guided-open-entrance').onclick = () => goToSceneForEncounter('dungeon', gate.entrance.mapId);
  }
}

function renderWavesStudio() {
  const wrap = $('waves-editor');
  if (!wrap) return;
  wrap.replaceChildren();
  $('camp-examples').replaceChildren();
  const camp = selectedCampId && engineData.camps?.[selectedCampId];
  const site = !camp && selectedDungeonSiteId && engineData.dungeonSites?.[selectedDungeonSiteId];
  if (!camp && !site && selectedWaveGate === 'tower') {
    if ($('guided-encounter')) $('guided-encounter').replaceChildren();
    return renderTowerStudio(wrap);
  }
  const gate = camp || site || engineData.waves[selectedWaveGate] || {bossId: 'enemy.boss', bossPhases: [0.5], waves: []};
  const noCaptain = camp?.captainEnabled === false;
  renderGuidedEncounter($('guided-encounter'), camp, gate);
  renderExamples($('camp-examples'), ['Camp examples', 'أمثلة المعسكرات'],
    ['Create a disabled camp. Choose a combat map, a captain spawn and optional pack, patrol and bell points. Check Route preview before enabling.',
      'أنشئ معسكرًا غير مفعّل. اختر خريطة قتال ونقطة للقائد، وأضف نقاط المجموعة والدورية والجرس عند الحاجة. راجع معاينة المسار قبل التفعيل.'],
    encounterExamples, ['Create camp draft', 'إنشاء مسودة معسكر'],
    example => createCamp(null, example));
  function saveEncounter() {
    if (camp) previewCamp(selectedCampId, camp);
    else if (site) engineData.dungeonSites[selectedDungeonSiteId] = site;
    else engineData.waves[selectedWaveGate] = gate;
  }

  const head = document.createElement('div');
  head.className = 'eng-card';
  head.innerHTML = `
    <div class="eng-card-head">
      <h3>${camp ? tr('Camp · ', 'معسكر · ') + htmlText(selectedCampId) :
        site ? tr('Dungeon site · ', 'زنزانة إضافية · ') + htmlText(selectedDungeonSiteId) :
        tr(`Gate ${selectedWaveGate.toUpperCase()} Encounter`, `مواجهة البوابة ${selectedWaveGate.toUpperCase()}`)}</h3>
      ${site ? `<label>${tr('Rank', 'الرتبة')}<select id="site-rank">
        ${campOptions(Object.keys(DEFAULT_CATALOG.gates), site.rank ?? 'c')}</select></label>
        <button type="button" id="site-copy">${tr('Duplicate', 'نسخ')}</button>
        <button type="button" class="danger" id="site-delete">${tr('Delete', 'حذف')}</button>` : ''}
      <label><input type="checkbox" id="wave-enabled" ${gate.enabled === true ? 'checked' : ''}>
        ${camp ? tr('Enable camp', 'تفعيل المعسكر') + (noCaptain ? ' · 21+' : ' · 17+') :
          site ? tr('Enable dungeon site', 'تفعيل الزنزانة الإضافية') :
          tr('Use encounter in game · Build 16+', 'تفعيل المواجهة في اللعبة · البناء 16 فأحدث')}</label>
      ${camp ? `<label><input type="checkbox" id="camp-no-captain" ${noCaptain ? 'checked' : ''}>
        ${tr('No captain · Android build 21+', 'بلا قائد · بناء أندرويد 21 فأحدث')}</label>` : ''}
      ${!camp && !site ? `<label><input type="checkbox" id="wave-tower" ${gate.tower ? 'checked' : ''}>
        ${tr('Use on Tower floors of this rank', 'استخدام في طوابق البرج من هذه الرتبة')}</label>` : ''}
      ${camp ? campControls(camp) : `<label>${tr('Arena seed · blank for random', 'بذرة الساحة · اتركها فارغة للعشوائية')}
        <input type="number" id="wave-seed" min="0" max="2147483647" value="${htmlText(gate.layoutSeed ?? '')}"></label>
      <label>${tr('Pillars', 'الأعمدة')}<select id="wave-shape">${engineOptions(arenaLayouts, gate.layout)}</select></label>
      <output id="wave-layout"></output>
      <label>${tr('Dungeon entrance · Scene spawn', 'مدخل الزنزانة · نقطة ظهور')}
        <select id="wave-entrance"><option value="">${tr('Menu only', 'القائمة فقط')}</option>
          ${sceneChoices(gate.entrance && gate.entrance.mapId + '/' + gate.entrance.spawnId, true)}</select></label>
      ${gate.entrance ? `
        <label>${tr('Open (s)', 'الفتح (ث)')}<input id="wave-open" type="number" min="5" max="3600" value="${htmlText(gate.entrance.openSeconds ?? 60)}"></label>
        <label>${tr('Closed (s)', 'الإغلاق (ث)')}<input id="wave-closed" type="number" min="0" max="3600" value="${htmlText(gate.entrance.closedSeconds ?? 30)}"></label>
        <output id="wave-cycle"></output>
        <p>${tr('Use a clear spawn away from travel doors. The timer runs while exploring. Set closed to 0 to keep it open.',
          'اختر نقطة خالية بعيدة عن أبواب السفر. يعمل المؤقت أثناء الاستكشاف. أدخل صفرًا للإغلاق ليبقى المدخل مفتوحًا.')}</p>` : ''}`}
      ${noCaptain ? `<p>${tr('The camp clears after the last pack. Leave Mini-Boss ID empty in each pack for regular monsters only.',
        'يُطهَّر المعسكر بعد آخر مجموعة. اترك حقل معرّف الزعيم المصغّر فارغًا في كل مجموعة لتضم الوحوش العادية فقط.')}</p>` : `
      <label>${camp ? tr('Captain prefab', 'قالب القائد') : tr('Boss Prefab', 'زعيم البوابة')}
        <select id="wave-boss-id">${encounterOptions(encounterChoices('boss'), gate.bossId ?? (camp ? 'boss' : 'enemy.boss'))}</select></label>
      <label>${tr('Phase HP Ratios', 'عتبات غضب الزعيم')}<input type="text" id="wave-boss-phases" value="${htmlText((gate.bossPhases ?? [0.5]).join(', '))}"></label>
      `}
    </div>`;
  wrap.append(head);
  if (camp) {
    bindCamp(camp);
    $('camp-no-captain').onchange = e => {
      if (e.target.checked) camp.captainEnabled = false;
      else delete camp.captainEnabled;
      renderWavesStudio();
    };
  } else {
    if (site) {
      $('site-rank').onchange = e => {
        site.rank = e.target.value;
        selectedWaveGate = site.rank;
        renderEngineSidebar();
      };
      $('site-copy').onclick = () => createDungeonSite(site);
      $('site-delete').onclick = () => {
        delete engineData.dungeonSites[selectedDungeonSiteId];
        selectedDungeonSiteId = null;
        refreshEngineStudio();
      };
    }
    bindGateOptions(gate);
    renderDungeonControls(wrap, gate);
    if (!site) renderGateTravel(wrap, gate);
  }
  $('wave-enabled').onchange = e => {
    gate.enabled = e.target.checked;
    saveEncounter();
  };
  if (!noCaptain) {
    $('wave-boss-id').oninput = e => {
      gate.bossId = e.target.value;
      saveEncounter();
      renderGuidedEncounter($('guided-encounter'), camp, gate);
    };
    $('wave-boss-phases').onchange = e => {
      const nums = e.target.value.split(',').map(v => Number(v.trim()));
      if (nums.length > 6 || nums.some((n, i) => !Number.isFinite(n) || n <= 0 || n >= (i ? nums[i - 1] : 1))) {
        e.target.value = (gate.bossPhases ?? [0.5]).join(', ');
        return studioMessage(tr('Use 1–6 decreasing ratios between 0 and 1.', 'أدخل من 1 إلى 6 نسب تنازلية بين 0 و1.'), true);
      }
      gate.bossPhases = nums;
      saveEncounter();
      e.target.value = gate.bossPhases.join(', ');
    };
  }
  if (gate.dungeon && !gate.waves?.length && !gate.enabled && !gate.tower) {
    const points = maps[gate.dungeon.mapId]?.spawns;
    const used = new Set([...dungeonPath(gate), gate.dungeon.rescueId]);
    if (points?.room_1 && points.room_2 && !used.has('room_1') && !used.has('room_2')) {
      const starter = document.createElement('button');
      starter.type = 'button';
      starter.textContent = tr('Add two rooms · Lookout patrol → Heavy guard',
        'أضف غرفتين · دورية الكشّافة ثم الحرس الثقيل');
      starter.onclick = () => {
        if (gate.waves?.length || gate.enabled || gate.tower) return;
        gate.waves = [encounterExamples[0], encounterExamples[2]].map((example, index) =>
          ({...exampleWave(example), spawnId: 'room_' + (index + 1)}));
        refreshEngineStudio();
      };
      wrap.append(starter);
    }
  }
  renderExamples(wrap, camp ? ['Pack examples', 'أمثلة المجموعات'] : ['Room and wave examples', 'أمثلة الغرف والموجات'],
    camp ? ['Append a pack to this camp. Pick its spawn and patrol point below.',
      'أضف مجموعة إلى هذا المعسكر. اختر نقطة ظهورها ووجهة دوريتها أدناه.'] :
      ['Append a wave to this rank. In a walkable dungeon, assign it a distinct Room spawn and check the route preview.',
        'أضف موجة إلى هذه الرتبة. في الزنزانة القابلة للمشي، عيّن للموجة نقطة غرفة مختلفة وتحقق من معاينة المسار.'],
    encounterExamples, [camp ? 'Add pack' : 'Add wave', camp ? 'إضافة مجموعة' : 'إضافة موجة'], example => {
      if ((gate.waves?.length ?? 0) >= 20) {
        return studioMessage(tr('This encounter already has 20 waves.', 'تضم هذه المواجهة بالفعل 20 موجة.'), true);
      }
      const wave = exampleWave(example);
      if (gate.dungeon) {
        const points = maps[gate.dungeon.mapId]?.spawns ?? {};
        const used = new Set([...dungeonPath(gate), gate.dungeon.rescueId]);
        const room = Object.keys(points).find(id => /^room_\d+$/.test(id) && !used.has(id));
        if (room) wave.spawnId = room;
      }
      (gate.waves ??= []).push(wave);
      if (!camp) engineData.waves[selectedWaveGate] = gate;
      refreshEngineStudio();
      studioMessage(tr('Added to the draft. Review the new pack and its spawn before exporting.',
        'أُضيفت إلى المسودة. راجع المجموعة الجديدة ونقطة ظهورها قبل التصدير.'));
    });
  renderWaveCards(wrap, gate, camp);
}

function bindGateOptions(gate) {
  function previewLayout() {
    const pillars = gate.layout === 'open' ? 0 :
      gate.layout === 'lanes' || ['b', 'a', 's', 'red'].includes(selectedWaveGate) ? 6 : 4;
    if (gate.entrance) {
      const seconds = (gate.entrance.openSeconds ?? 60) + (gate.entrance.closedSeconds ?? 30);
      $('wave-cycle').textContent = gate.entrance.closedSeconds === 0
        ? tr('Always open', 'مفتوح دائمًا') : tr('Repeats every ', 'يتكرر كل ') + seconds + tr(' s', ' ث');
    }
    $('wave-layout').textContent = pillars + tr(' pillars · ', ' أعمدة · ') +
      (gate.layoutSeed == null ? tr('Random placement', 'مواضع عشوائية') :
        tr('Fixed placement #', 'مواضع ثابتة #') + gate.layoutSeed);
  }
  previewLayout();
  $('wave-shape').onchange = e => {
    engineData.waves[selectedWaveGate] = gate;
    gate.layout = e.target.value;
    previewLayout();
  };
  $('wave-entrance').onchange = e => {
    engineData.waves[selectedWaveGate] = gate;
    const [mapId, spawnId] = e.target.value.split('/');
    if (!mapId && gate.dungeon) {
      e.target.value = gate.entrance ? gate.entrance.mapId + '/' + gate.entrance.spawnId : '';
      return studioMessage(tr('Unlink the dungeon first.', 'افصل الزنزانة أولاً.'), true);
    }
    if (!mapId) delete gate.entrance;
    else {
      gate.entrance = {...gate.entrance, mapId, spawnId};
      delete gate.entrance.arrivalId;
    }
    renderWavesStudio();
  };
  if (gate.entrance) {
    for (const field of ['open', 'closed']) {
      $('wave-' + field).oninput = e => {
        gate.entrance[field + 'Seconds'] = Number(e.target.value);
        previewLayout();
      };
    }
  }
  $('wave-seed').oninput = e => {
    if (e.target.value === '') delete gate.layoutSeed;
    else gate.layoutSeed = Number(e.target.value);
    engineData.waves[selectedWaveGate] = gate;
    previewLayout();
  };
  if ($('wave-tower')) $('wave-tower').onchange = e => {
    gate.tower = e.target.checked;
    engineData.waves[selectedWaveGate] = gate;
  };
}

function renderWaveCards(wrap, gate, camp) {
  const scene = camp || gate.dungeon;
  const spawns = scene ? Object.keys(maps[scene.mapId]?.spawns ?? {}) : [];
  const monsters = encounterChoices('monster');
  const summary = wave => wave.enemies.map(m => `${m.id} ×${m.count}`).join(' · ') || tr('Empty', 'فارغة');
  (gate.waves ?? []).forEach((w, idx) => {
    const card = document.createElement('div');
    card.className = 'eng-card';
    card.innerHTML = `
      <div class="eng-card-head">
        <h4>${tr(`Wave ${idx + 1}`, `الموجة ${idx + 1}`)} — <span id="wave-summary-${idx}" class="mono-note">${htmlText(summary(w))}</span></h4>
        ${gate.dungeon ? `<button type="button" data-copy-room="${idx}">${tr('Duplicate room', 'نسخ الغرفة')}</button>` : ''}
        <button type="button" data-del-wave="${idx}" class="danger">${tr('Remove Wave', 'حذف الموجة')}</button>
      </div>
      <div class="eng-grid">
        ${gate.dungeon ? `<label>${tr('Room spawn', 'نقطة الغرفة')}<select data-wi="${idx}" data-wf="spawnId">
          ${campOptions(spawns.filter(id => id !== 'start'), w.spawnId, tr('Choose spawn', 'اختر نقطة'))}</select></label>` : ''}
        ${camp ? `<label>${tr('Pack spawn', 'نقطة المجموعة')}<select data-wi="${idx}" data-wf="spawnId">
          ${campOptions(spawns, w.spawnId, tr('At camp center', 'عند مركز المعسكر'))}</select></label>
          <label>${tr('Patrol to', 'وجهة الدورية')}<select data-wi="${idx}" data-wf="patrolId">
          ${campOptions(spawns, w.patrolId, tr('Stand guard', 'حراسة ثابتة'))}</select></label>` : ''}
        <label>${tr('Max Alive', 'الحد الأقصى')}<input type="number" min="1" max="40" data-wi="${idx}" data-wf="maxAlive" value="${htmlText(w.maxAlive ?? 8)}"></label>
        <label>${tr('Elites', 'النخبة')}<input type="number" min="0" max="40" data-wi="${idx}" data-wf="eliteCount" value="${htmlText(w.eliteCount ?? 0)}"></label>
        <label>${tr('Mini-Boss ID', 'شبه الزعيم')}<input type="text" data-wi="${idx}" data-wf="miniBossId" value="${htmlText(w.miniBossId ?? '')}"></label>
      </div>
      <div class="eng-mobs">
        ${w.enemies.map((m, mi) => `
          <span class="eng-mob-chip">
            <select aria-label="${tr('Monster', 'الوحش')} ${mi + 1}" data-wi="${idx}" data-mi="${mi}" data-mf="id">${encounterOptions(monsters, m.id)}</select>
            × <input aria-label="${tr('Count', 'العدد')} ${mi + 1}" type="number" min="1" max="25" value="${htmlText(m.count)}" data-wi="${idx}" data-mi="${mi}" data-mf="count">
            <button type="button" aria-label="${tr('Remove monster', 'حذف الوحش')} ${mi + 1}" data-del-mob="${idx}:${mi}" class="atlas-del-btn">×</button>
          </span>`).join('')}
        <button type="button" data-add-mob="${idx}">${tr('+ Add Enemy', '+ إضافة وحش')}</button>
      </div>`;
    wrap.append(card);
  });

  wrap.oninput = e => {
    const t = e.target;
    if (gate.dungeon && t.dataset.route) {
      if (t.type === 'checkbox') {
        if (t.checked) gate.dungeon[t.dataset.route] = true;
        else delete gate.dungeon[t.dataset.route];
      } else if (t.value) gate.dungeon[t.dataset.route] = t.type === 'number' ? Number(t.value) : t.value;
      else delete gate.dungeon[t.dataset.route];
      if (['trialCampId', 'trialQuestId'].includes(t.dataset.route)) {
        if (!gate.dungeon.trialCampId && !gate.dungeon.trialQuestId) delete gate.dungeon.trialXp;
        return renderWavesStudio();
      }
    } else if (camp && t.dataset.camp) {
      const field = t.dataset.camp;
      if (t.value === '') delete camp[field];
      else camp[field] = t.type === 'number' ? Number(t.value) : t.value;
      if (field === 'mapId' || field === 'alarmId') return renderWavesStudio();
    } else if (camp && t.dataset.clue) {
      const clues = new Set(camp.clues ?? []);
      if (t.checked) clues.add(t.dataset.clue);
      else clues.delete(t.dataset.clue);
      camp.clues = [...clues];
    } else if (t.dataset.wf) {
      const w = gate.waves[Number(t.dataset.wi)];
      if (w && t.value === '' && ['spawnId', 'patrolId'].includes(t.dataset.wf)) delete w[t.dataset.wf];
      else if (w) w[t.dataset.wf] = t.type === 'number' ? Number(t.value) : t.value;
    } else if (t.dataset.mf) {
      const wave = gate.waves[Number(t.dataset.wi)];
      const m = wave?.enemies[Number(t.dataset.mi)];
      if (m) {
        m[t.dataset.mf] = t.dataset.mf === 'count' ? Math.max(1, Number(t.value)) : t.value;
        $('wave-summary-' + t.dataset.wi).textContent = summary(wave);
      }
    }
    if (camp) previewCamp(selectedCampId, camp);
    if (gate.dungeon) previewDungeon(gate);
  };
  wrap.onclick = e => {
    const copyRoom = e.target.dataset.copyRoom;
    if (copyRoom !== undefined) {
      const index = Number(copyRoom);
      const copy = structuredClone(gate.waves[index]);
      delete copy.spawnId;
      gate.waves.splice(index + 1, 0, copy);
      return refreshEngineStudio();
    }
    const delWave = e.target.dataset.delWave;
    const addMob = e.target.dataset.addMob;
    const delMob = e.target.dataset.delMob;
    if (delWave !== undefined) {
      gate.waves.splice(Number(delWave), 1);
      refreshEngineStudio();
    } else if (addMob !== undefined) {
      gate.waves[Number(addMob)].enemies.push({id: 'goblin', count: 2});
      renderWavesStudio();
    } else if (delMob !== undefined) {
      const [wi, mi] = delMob.split(':').map(Number);
      gate.waves[wi].enemies.splice(mi, 1);
      renderWavesStudio();
    }
  };
}

function renderQuestsStudio() {
  for (const btn of document.querySelectorAll('[data-story-tab]')) {
    btn.setAttribute('aria-pressed', btn.dataset.storyTab === selectedStoryTab);
  }
  const wrap = $('quests-editor');
  if (!wrap) return;
  wrap.replaceChildren();

  if (selectedStoryTab === 'messages') {
    const msg = engineData.systemMessages[selectedMessageIdx];
    if (!msg) return;
    const card = document.createElement('div');
    card.className = 'eng-card';
    card.innerHTML = `
      <div class="eng-card-head">
        <h3>${tr('System Message', 'رسالة النظام')}</h3>
        <code>${htmlText(msg.id)}</code>
        <button type="button" id="eng-dup-story">${tr('Duplicate', 'نسخ')}</button>
        <button type="button" id="eng-del-story" class="danger">${tr('Delete', 'حذف')}</button>
      </div>
      <div class="eng-grid">
        <label>${tr('Title (EN)', 'العنوان (EN)')}<input type="text" data-sm="titleEn" value="${htmlText(msg.titleEn ?? '')}"></label>
        <label>${tr('Title (AR)', 'العنوان (AR)')}<input type="text" dir="rtl" data-sm="titleAr" value="${htmlText(msg.titleAr ?? '')}"></label>
      </div>
      <label>${tr('Message Body (EN)', 'نص الرسالة (EN)')}<textarea rows="3" data-sm="bodyEn">${htmlText(msg.bodyEn ?? '')}</textarea></label>
      <label>${tr('Message Body (AR)', 'نص الرسالة (AR)')}<textarea rows="3" dir="rtl" data-sm="bodyAr">${htmlText(msg.bodyAr ?? '')}</textarea></label>
      <div class="eng-grid">
        <label><input type="checkbox" data-sm="inCodex" ${msg.inCodex ? 'checked' : ''}>${tr('Show in Codex · 16+', 'عرض في الموسوعة · 16+')}</label>
        <label><input type="checkbox" data-sm="achievement" ${msg.achievement ? 'checked' : ''}>${tr('Use as achievement · 16+', 'استخدام كإنجاز · 16+')}</label>
        ${msg.achievement ? `
          <label>${tr('Achievement counter', 'عداد الإنجاز')}<select data-sm="metric">
            <option value="">${tr('Choose a counter', 'اختر عداداً')}</option>${engineOptions(achievementMetrics, msg.metric)}</select></label>
          <label>${tr('Target', 'الهدف')}<input type="number" min="1" max="10000" data-sm="targetCount" value="${htmlText(msg.targetCount ?? 1)}"></label>
          <label>${tr('Crystals', 'البلورات')}<input type="number" min="0" max="10000" data-sm="rewardCrystals" value="${htmlText(msg.rewardCrystals ?? 0)}"></label>
          <label>${tr('Shards', 'الشظايا')}<input type="number" min="0" max="10000" data-sm="rewardShards" value="${htmlText(msg.rewardShards ?? 0)}"></label>
        ` : ''}
      </div>
      <div class="eng-grid">
        <label>${tr('One-time event · 16+', 'حدث لمرة واحدة · 16+')}<select data-sm="eventTrigger">
          <option value="">${tr('Disabled', 'معطّل')}</option>${engineOptions(storyTriggers, msg.eventTrigger)}</select></label>
        ${msg.eventTrigger ? `
          ${msg.eventTrigger === 'map' ? `<label>${tr('Map', 'الخريطة')}<select data-sm="eventMap">
            <option value="">—</option>${sceneChoices(msg.eventMap)}</select></label>` :
          `<label>${tr('Target', 'الهدف')}<input type="number" min="1" max="10000" data-sm="eventTarget" value="${htmlText(msg.eventTarget ?? 1)}"></label>`}
          <label>${tr('Gold', 'الذهب')}<input type="number" min="0" max="100000" data-sm="eventGold" value="${htmlText(msg.eventGold ?? 0)}"></label>
          <label>${tr('Keys', 'المفاتيح')}<input type="number" min="0" max="100" data-sm="eventKeys" value="${htmlText(msg.eventKeys ?? 0)}"></label>
          <p>${tr('Displays this message and grants rewards once per save while exploring.', 'تعرض الرسالة وتمنح المكافآت مرة لكل ملف حفظ أثناء الاستكشاف.')}</p>` : ''}
      </div>
      <div class="eng-msg-preview" dir="${arabic ? 'rtl' : 'ltr'}">
        <div class="eng-msg-title">${htmlText(arabic ? msg.titleAr : msg.titleEn)}</div>
        <div class="eng-msg-body">${htmlText(arabic ? msg.bodyAr : msg.bodyEn)}</div>
        <span class="eng-msg-ok">${tr('OK', 'موافق')}</span>
      </div>`;
    wrap.append(card);
    card.oninput = e => {
      const f = e.target.dataset.sm;
      if (!f) return;
      if (e.target.type === 'checkbox') {
        msg[f] = e.target.checked;
        renderQuestsStudio();
        return;
      }
      msg[f] = e.target.type === 'number' ? Number(e.target.value) : e.target.value;
      if (f === 'eventTrigger') {
        if (!msg.eventTrigger) delete msg.eventTrigger;
        renderQuestsStudio();
        return;
      }
      const pv = card.querySelector('.eng-msg-preview');
      if (pv) {
        pv.querySelector('.eng-msg-title').textContent = arabic ? msg.titleAr : msg.titleEn;
        pv.querySelector('.eng-msg-body').textContent = arabic ? msg.bodyAr : msg.bodyEn;
      }
      renderEngineSidebar();
    };
    $('eng-dup-story').onclick = () => {
      engineData.systemMessages.push({...structuredClone(msg), id: 'msg_' + crypto.randomUUID(),
        inCodex: false, achievement: false});
      delete engineData.systemMessages.at(-1).eventTrigger;
      selectedMessageIdx = engineData.systemMessages.length - 1;
      refreshEngineStudio();
    };
    $('eng-del-story').onclick = () => {
      if (Object.values(engineData.waves).some(g => g.dungeon?.rescueMessageId === msg.id) ||
          engineData.quests.some(q => q.messageId === msg.id) ||
          Object.values(engineData.prefabs).some(p => p.messageId === msg.id)) {
        return studioMessage(tr('Unlink this message first.', 'ألغِ ربط هذه الرسالة أولاً.'), true);
      }
      engineData.systemMessages.splice(selectedMessageIdx, 1);
      selectedMessageIdx = 0;
      refreshEngineStudio();
    };
  } else {
    const q = engineData.quests[selectedQuestIdx];
    if (!q) return;
    const gates = Object.entries(typeof maps === 'undefined' ? {} : maps).flatMap(([mapId, map]) =>
      Object.keys(map.doors ?? {}).map(id => mapId + '/' + id));
    if (q.revealGate && !gates.includes(q.revealGate)) gates.push(q.revealGate);
    const references = (items, selected) => items.map(item =>
      `<option value="${htmlText(item.id)}" ${selected === item.id ? 'selected' : ''}>${htmlText((arabic ? item.titleAr : item.titleEn) || item.id)}</option>`).join('');
    const card = document.createElement('div');
    card.className = 'eng-card';
    card.innerHTML = `
      <div class="eng-card-head">
        <h3>${tr('Quest Definition', 'تعريف المهمة')}</h3>
        <code>${htmlText(q.id)}</code>
        <button type="button" id="eng-dup-story">${tr('Duplicate', 'نسخ')}</button>
        <button type="button" id="eng-del-story" class="danger">${tr('Delete', 'حذف')}</button>
      </div>
      <div class="eng-grid">
        <label><input type="checkbox" data-qf="enabled" ${q.enabled === true ? 'checked' : ''}>${tr('Enable in Quest Book', 'تفعيل في سجل المهام')} · ${['clearGateRank', 'clearCamp', 'reportDungeon'].includes(q.metric) ? 17 : 16}+</label>
        <label>${tr('Count', 'عداد التقدم')}<select data-qf="metric">
          <option value="">${tr('Choose a counter', 'اختر عداداً')}</option>${engineOptions(questMetrics, q.metric)}</select></label>
        ${q.metric === 'clearCamp' ? `<label>${tr('Camp', 'المعسكر')}
          <select data-qf="campId">${campOptions(Object.keys(engineData.camps ?? {}), q.campId, tr('Choose camp', 'اختر معسكرًا'))}</select>
          <small>${tr('Collect all clues and clear the camp once. Earlier exploration counts. Enable the camp in Waves.',
            'اجمع كل الأدلة وطهّر المعسكر مرة واحدة. يُحتسب الاستكشاف السابق. فعّل المعسكر في الموجات.')}</small></label>` : ''}
        ${['clearGateRank', 'reportDungeon'].includes(q.metric) ? `
          <label>${tr('Gate rank', 'رتبة البوابة')}
            <select data-qf="gateRank">
              <option value="">${tr('Choose rank', 'اختر الرتبة')}</option>
              ${Object.entries(DEFAULT_CATALOG.gates).map(([rank, gate]) =>
                `<option value="${rank}" ${rank === q.gateRank ? 'selected' : ''}>${htmlText(gate.label)}</option>`).join('')}
            </select>
            <small>${q.metric === 'reportDungeon' ? tr('Set the scout in Waves and select a message on claim. Return after using the exit.',
              'حدّد الكشّاف في الموجات واختر رسالة الاستلام. عد إليه بعد عبور المخرج.') : tr('Includes earlier clears during exploration. Tower floors are separate.',
              'يشمل البوابات المكتملة أثناء الاستكشاف السابق. تُحسب طوابق البرج بشكل مستقل.')}</small>
          </label>` : ''}
        <label>${tr('After quest', 'بعد مهمة')}<select data-qf="requiresQuest">
          <option value="">${tr('Available immediately', 'متاحة فوراً')}</option>${references(engineData.quests.slice(0, selectedQuestIdx), q.requiresQuest)}</select></label>
        <label>${tr('Choice group · only one reward per group', 'مجموعة خيارات · مكافأة واحدة لكل مجموعة')}
          <input type="text" maxlength="64" placeholder="route_1" data-qf="choiceGroup" value="${htmlText(q.choiceGroup ?? '')}"></label>
        <label>${tr('Message on claim', 'رسالة عند الاستلام')}<select data-qf="messageId">
          <option value="">${tr('None', 'بلا رسالة')}</option>${references(engineData.systemMessages, q.messageId)}</select></label>
        <label>${tr('Reveal shortcut on claim · keep another route', 'إظهار بوابة مختصرة عند الاستلام · اترك مساراً بديلاً')}
          <select data-qf="revealGate"><option value="">${tr('None', 'بلا بوابة')}</option>
            ${gates.map(key => `<option ${key === q.revealGate ? 'selected' : ''}>${htmlText(key)}</option>`).join('')}
          </select></label>
        <label>${tr('Title (EN)', 'العنوان (EN)')}<input type="text" data-qf="titleEn" value="${htmlText(q.titleEn ?? '')}"></label>
        <label>${tr('Title (AR)', 'العنوان (AR)')}<input type="text" dir="rtl" data-qf="titleAr" value="${htmlText(q.titleAr ?? '')}"></label>
        <label>${tr('Objective (EN)', 'الهدف (EN)')}<input type="text" data-qf="objectiveEn" value="${htmlText(q.objectiveEn ?? '')}"></label>
        <label>${tr('Objective (AR)', 'الهدف (AR)')}<input type="text" dir="rtl" data-qf="objectiveAr" value="${htmlText(q.objectiveAr ?? '')}"></label>
        ${['clearCamp', 'reportDungeon'].includes(q.metric) ? '' : `<label>${tr('Target Count', 'العدد المطلوب')}<input type="number" min="1" max="1000" data-qf="targetCount" value="${htmlText(q.targetCount ?? 1)}"></label>`}
        <label>${tr('Gold Reward', 'مكافأة الذهب')}<input type="number" min="0" max="1000000" data-qf="rewardGold" value="${htmlText(q.rewardGold ?? 0)}"></label>
        <label>${tr('Shards Reward', 'مكافأة الشظايا')}<input type="number" min="0" max="10000" data-qf="rewardShards" value="${htmlText(q.rewardShards ?? 0)}"></label>
        <label>${tr('Keys Reward', 'مكافأة المفاتيح')}<input type="number" min="0" max="100" data-qf="rewardKeys" value="${htmlText(q.rewardKeys ?? 0)}"></label>
      </div>
      <p id="quest-preview" class="eng-msg-preview"></p>`;
    wrap.append(card);
    function previewQuest() {
      const title = arabic ? q.titleAr : q.titleEn;
      const objective = arabic ? q.objectiveAr : q.objectiveEn;
      const rank = ['clearGateRank', 'reportDungeon'].includes(q.metric) && DEFAULT_CATALOG.gates[q.gateRank]?.label;
      const camp = q.metric === 'clearCamp' && engineData.camps?.[q.campId];
      const count = camp ? (camp.clues?.length ?? 0) + 1 : q.targetCount;
      $('quest-preview').textContent = [title, objective, rank && tr('Rank ', 'الرتبة ') + rank,
        camp && q.campId, count && '0/' + count,
        (q.rewardGold ?? 0) + tr(' gold', ' ذهب'), (q.rewardShards ?? 0) + tr(' shards', ' شظايا'),
        (q.rewardKeys ?? 0) + tr(' keys', ' مفاتيح'),
        q.revealGate && tr('Unlock ', 'فتح ') + q.revealGate].filter(Boolean).join(' · ');
    }
    previewQuest();
    card.oninput = e => {
      const f = e.target.dataset.qf;
      if (!f) return;
      if (e.target.type === 'checkbox') q[f] = e.target.checked;
      else if (e.target.value === '') delete q[f];
      else q[f] = e.target.type === 'number' ? Number(e.target.value) : e.target.value;
      if (f === 'metric') {
        if (q.metric !== 'clearCamp') {
          delete q.campId;
          q.targetCount ??= 1;
        }
        if (q.metric === 'reportDungeon') q.targetCount = 1;
        if (['clearGateRank', 'reportDungeon'].includes(q.metric)) q.gateRank ??= 'e';
        else delete q.gateRank;
        renderQuestsStudio();
        renderEngineSidebar();
        return;
      }
      previewQuest();
      renderEngineSidebar();
    };
    $('eng-dup-story').onclick = () => {
      engineData.quests.push({...structuredClone(q), id: 'q_' + crypto.randomUUID(), enabled: false});
      selectedQuestIdx = engineData.quests.length - 1;
      refreshEngineStudio();
    };
    $('eng-del-story').onclick = () => {
      if (Object.values(engineData.waves).some(g => g.dungeon?.trialQuestId === q.id)) {
        return studioMessage(tr('Unlink this report from its dungeon trial first.', 'افصل هذا التقرير عن اختبار الزنزانة أولًا.'), true);
      }
      if (engineData.quests.some(other => other.requiresQuest === q.id)) {
        return studioMessage(tr('Remove this prerequisite first.', 'أزل شرط إتمام هذه المهمة أولاً.'), true);
      }
      engineData.quests.splice(selectedQuestIdx, 1);
      selectedQuestIdx = 0;
      refreshEngineStudio();
    };
  }
}

const originalDoors = {
  city_main: {gate: 'city_main_north_gate', target: 'wilderness_north'},
  wilderness_north: {gate: 'wilderness_north_south_gate', target: 'city_main'}
};

function mapClearance(map, combat = false) {
  const [width, height] = map.size;
  const inside = ([x, y], inset) => (x / (width / 2 - inset)) ** 2 + (y / (height / 2 - inset)) ** 2 <= 1;
  const solids = (map.solids ?? []).filter(zone => zone.enabled !== false &&
    (!zone.objectId || inside(coordinates(map.objects[zone.objectId]), 0)))
    .map(zone => worldZone(combat && zone.gameplay === true && zone.role === 'no_combat'
      ? {...zone, role: 'solid'} : zone, map));
  return point => inside(point, 2) && !solids.some(zone => covers(zone, point, 0.36));
}

function checkQuestGates(quests, scenes) {
  const locks = new Set();
  for (const q of quests ?? []) {
    if (q?.enabled !== true || q.revealGate == null) continue;
    const [source, gate, extra] = String(q.revealGate).split('/');
    if (typeof q.revealGate !== 'string' || extra != null || locks.has(q.revealGate) ||
        !Object.hasOwn(scenes?.[source]?.doors ?? {}, gate)) {
      return tr('Check the shortcut for quest ', 'راجع بوابة المهمة ') + q.id;
    }
    locks.add(q.revealGate);
  }
  return locks.size ? validateRoutes(scenes, locks) : '';
}

function validateRoutes(data, locks = new Set()) {
  const clear = new Map(Object.entries(data).map(([id, map]) => [id, mapClearance(map)]));
  const routes = new Map();
  for (const [id, map] of Object.entries(data)) {
    const gates = [];
    const destinations = [];
    routes.set(id, destinations);
    const base = originalDoors[id];
    if (base && map.objects[base.gate] && !Object.hasOwn(map.doors ?? {}, base.gate)) {
      const point = coordinates(map.objects[base.gate]);
      const [w, h] = map.size;
      if ((2 * point[0] / w) ** 2 + (2 * point[1] / h) ** 2 <= 1) {
        destinations.push(base.target);
        gates.push({point, radius: map.rules?.doorRadius ?? 2});
      }
    }
    for (const [gate, door] of Object.entries(map.doors ?? {})) {
      const object = Object.hasOwn(map.objects, gate) && map.objects[gate];
      const target = door?.targetMapId;
      const spawn = door?.targetSpawnId;
      const radius = door?.radius ?? 2;
      if (!object || objectStyle(gate, object).kind !== 'gateArch' ||
          !clear.has(target) || data[target].dungeon || typeof spawn !== 'string' || !Object.hasOwn(data[target].spawns, spawn) ||
          !Number.isFinite(radius) || radius < 0.1 || radius > 64 ||
          Object.keys(door).some(key => !['targetMapId', 'targetSpawnId', 'radius'].includes(key))) {
        return tr('Review Map rules → Door linker: ', 'راجع قواعد الخريطة ← ربط الأبواب: ') + id + '/' + gate;
      }
      const point = coordinates(object);
      if (!clear.get(id)(point) || !clear.get(target)(data[target].spawns[spawn])) {
        return tr('Move the gate or arrival to clear ground: ', 'انقل البوابة أو نقطة الوصول إلى أرض سالكة: ') + id + '/' + gate;
      }
      if (gates.some(other => Math.hypot(point[0] - other.point[0], point[1] - other.point[1]) < radius + other.radius)) {
        return tr('Separate overlapping gates: ', 'أبعد البوابات المتداخلة: ') + id + '/' + gate;
      }
      gates.push({point, radius});
      if (!locks.has(id + '/' + gate)) destinations.push(target);
    }
  }
  function reachable(start) {
    const seen = new Set([start]);
    for (const id of seen) for (const target of routes.get(id)) seen.add(target);
    return seen;
  }
  const fromCity = reachable('city_main');
  for (const key of locks) {
    const [source, gate] = key.split('/');
    if (!reachable(source).has(data[source].doors[gate].targetMapId)) {
      return tr('Keep another route for ', 'اترك مساراً بديلاً للبوابة ') + key;
    }
  }
  for (const [id, map] of Object.entries(data)) {
    if (Object.hasOwn(templates, id)) continue;
    if (!clear.get(id)(map.spawns.start)) return tr('Move start to clear ground: ', 'انقل البداية إلى أرض سالكة: ') + id;
    if (!map.dungeon && (!fromCity.has(id) || !reachable(id).has('city_main'))) {
      return tr('Connect a route to and from the city: ', 'اربط مسارًا من المدينة وإليها: ') + id;
    }
  }
  return '';
}

function freeGatePosition(map) {
  const clear = mapClearance(map);
  const gates = Object.entries(map.objects).filter(([id, obj]) => objectStyle(id, obj).kind === 'gateArch');
  const points = [...Object.values(map.objects).map(coordinates), ...Object.values(map.spawns)];
  for (let r = 6; r <= Math.max(...map.size) / 2; r += 4) {
    for (let i = 0; i < 24; i++) {
      const point = [Math.round(r * Math.cos(i * Math.PI / 12)), Math.round(r * Math.sin(i * Math.PI / 12))];
      const distance = ([x, y]) => Math.hypot(x - point[0], y - point[1]);
      if (clear(point) && points.every(p => distance(p) > 3) &&
          gates.every(([id, obj]) => distance(coordinates(obj)) > 2 + (map.doors?.[id]?.radius ?? map.rules?.doorRadius ?? 2))) return point;
    }
  }
  return null;
}

function placeGate(map, id, position, targetMapId, targetSpawnId) {
  map.objects[id] = {position, kind: 'gateArch', radius: 2, height: 6, scale: 1, rotation: 0, skin: 'hub_portal'};
  if (targetMapId) {
    map.doors ??= {};
    map.doors[id] = {targetMapId, targetSpawnId, radius: 2};
  }
}

function addCustomMapFromEngine(duplicate = false, dungeon = false) {
  if (!prepareRouteEdit()) return;
  const raw = duplicate
    ? prompt(tr(
      'ID for the copy. Same-map portals are copied. Routes to other maps and the background can be assigned after copying.',
      'معرّف النسخة. تُنسخ البوابات داخل الخريطة. يمكنك ربط الخرائط الأخرى وتعيين الخلفية بعد النسخ.'
    ), mapId.slice(0, 24) + '_copy')
    : prompt(tr('New map ID (a–z, 0–9, _)', 'معرّف الخريطة الجديدة (مثل shadow_forest)'), dungeon ? 'dungeon_e' : 'shadow_forest');
  if (!raw) return;
  const id = raw.trim().toLowerCase();
  if (!/^[a-z][a-z0-9_]{2,28}$/.test(id) || id === 'constructor' || Object.hasOwn(maps, id)) {
    return status(tr('Use a unique ID of 3–29 characters starting with a letter.', 'استخدم معرّفًا فريدًا من 3 إلى 29 رمزًا يبدأ بحرف.'), true);
  }
  const before = snapshot();
  const candidate = structuredClone(maps);
  const source = candidate[mapId];
  if (dungeon || (duplicate && source.dungeon)) {
    candidate[id] = duplicate ? structuredClone(source) : {
      dungeon: true, size: [64, 64], objects: {}, solids: [],
      rules: {combat: true, terrain: 'stone', weather: 'embers'},
      spawns: {start: [0, 24], room_1: [0, 14], room_2: [0, 4], checkpoint: [0, -5],
        boss: [0, -15], exit: [0, -24], rescue: [12, -5]}
    };
    const error = validateDelivery(candidate, true);
    if (error) return status(error, true);
    authorRoutes = true;
    maps = candidate;
    mapId = id;
    selected = 'start';
    mode = 'scene';
    resetView();
    commit(before);
    return;
  }
  if (source.dungeon) return status(tr('Select a world map to connect a new region.',
    'اختر خريطة عالم لربط منطقة جديدة.'), true);
  const point = freeGatePosition(source);
  if (!point) return status(tr('Clear space for a new gate first.', 'أخلِ مساحة لبوابة جديدة أولاً.'), true);
  const gate = 'to_' + id;
  const arrival = 'from_' + id;
  if ([gate, arrival].some(key => Object.hasOwn(source.objects, key) || Object.hasOwn(source.spawns, key))) {
    return status(tr('Gate ID already used. Choose another map ID.', 'معرّف البوابة مستخدم. اختر معرّف خريطة آخر.'), true);
  }
  const copy = duplicate ? duplicateMapLayout(id) : {
    size: [96, 96],
    objects: {
      [id + '_tree']: {position: [-14, -6], kind: 'tree', skin: 'pine', radius: 2.2, height: 5.5, scale: 1}
    },
    spawns: {start: [0, 0]},
    solids: [],
    rules: {speed: 1, doorRadius: 2, discoveryRadius: 5, combat: true, terrain: 'grass', weather: 'spores', weatherDensity: 0.6}
  };
  if (!copy) return;
  const returnGate = id + '_gate';
  const returnPoint = duplicate ? freeGatePosition(copy) : [0, -6];
  if (!returnPoint || Object.hasOwn(copy.objects, returnGate) || Object.hasOwn(copy.spawns, returnGate)) {
    return status(tr('The new map needs a free spot and ID for its return gate.',
      'تحتاج الخريطة الجديدة إلى مساحة ومعرّف غير مستخدم لبوابة العودة.'), true);
  }
  const clear = mapClearance(source);
  source.spawns[arrival] = [[0, 3], [0, -3], [3, 0], [-3, 0]]
    .map(([dx, dy]) => [point[0] + dx, point[1] + dy]).find(clear) ?? [...point];
  placeGate(source, gate, point, id, 'start');
  placeGate(copy, returnGate, returnPoint, mapId, arrival);
  candidate[id] = copy;
  if (duplicate) {
    const error = validateDelivery(candidate, true);
    if (error) return status(error, true);
  }
  authorRoutes = true;
  maps = candidate;
  mapId = id;
  selected = returnGate;
  mode = 'scene';
  resetView();
  commit(before);
}

function duplicateMapLayout(id) {
  const copy = structuredClone(active());
  copy.rules = rules();
  for (const [key, value] of Object.entries(copy.objects)) {
    // A custom map requires full placement records, even when the source
    // stores only coordinates for a built-in prop.
    const style = objectStyle(key, value);
    const skin = skinOf(key, style);
    if (skin && skinOptions[style.kind]?.id === skin) style.skin = skin;
    copy.objects[key] = style;
  }
  for (const [gate, door] of Object.entries(copy.doors ?? {})) {
    if (door?.targetMapId === mapId) door.targetMapId = id;
    else delete copy.doors[gate];
  }
  if (!Object.hasOwn(copy.spawns, 'start')) {
    const start = Object.values(copy.spawns).find(mapClearance(copy));
    if (!start || Object.hasOwn(copy.objects, 'start')) {
      status(tr('The copy needs a walkable start spawn.', 'تحتاج النسخة إلى نقطة بداية سالكة.'), true);
      return null;
    }
    copy.spawns.start = [...start];
  }
  return copy;
}

function locationInUse(region, spawn) {
  if (Object.values(engineData.towerBands ?? {}).some(b => b.arena?.mapId === region &&
      (spawn == null || spawn === 'start' || b.arena.bossSpawnId === spawn || b.arena.enemySpawns.includes(spawn)))) {
    status(tr('Unlink the Tower arena first.', 'افصل ساحة البرج أولًا.'), true);
    return true;
  }
  if (Object.values(engineData.waves ?? {}).some(g => g.dungeon?.mapId === region &&
      (spawn == null || dungeonPath(g).includes(spawn) || g.dungeon.rescueId === spawn))) {
    status(tr('Unlink the dungeon spawn in Waves first.', 'افصل نقطة الزنزانة من الموجات أولًا.'), true);
    return true;
  }
  const camp = Object.entries(engineData.camps ?? {}).find(([, c]) =>
    c.mapId === region && (spawn == null || campSpawns(c).includes(spawn)));
  if (camp) {
    status(tr('Move the camp first · ', 'انقل المعسكر أولاً · ') + camp[0], true);
    return true;
  }
  if (Object.values(engineData.waves ?? {}).some(g =>
      [g.entrance, ...(g.entrance?.alternatives ?? [])].some(p => p?.mapId === region &&
        (spawn == null || p.spawnId === spawn || p.arrivalId === spawn))) ||
      (spawn == null && engineData.systemMessages.some(m => m.eventTrigger === 'map' && m.eventMap === region))) {
    status(tr('Move the dungeon entrance or story event first.', 'انقل مدخل الزنزانة أو حدث القصة أولاً.'), true);
    return true;
  }
  const entry = Object.entries(engineData.prefabs).find(([, p]) =>
    p.kind === 'npc' && p.mapId === region && (spawn == null || p.spawnId === spawn));
  if (!entry) return false;
  status(tr('Move NPC first: ', 'انقل الشخصية أولاً: ') + entry[0], true);
  return true;
}

function deleteCustomMap() {
  if (Object.hasOwn(templates, mapId)) return;
  if (locationInUse(mapId)) return;
  const candidate = structuredClone(maps);
  delete candidate[mapId];
  for (const [sourceId, map] of Object.entries(candidate)) {
    for (const [gate, door] of Object.entries(map.doors ?? {})) {
      if (door?.targetMapId !== mapId) continue;
      if (gate !== 'to_' + mapId || map.solids?.some(zone => zone.objectId === gate)) {
        return status(tr('Relink or remove gate first: ', 'غيّر رابط البوابة أو احذفها أولاً: ') + gate, true);
      }
      delete map.doors[gate];
      delete map.objects[gate];
      if (!Object.keys(map.doors).length) delete map.doors;
    }
    const returnGate = active().doors?.[mapId + '_gate'];
    if (returnGate?.targetMapId === sourceId && returnGate.targetSpawnId === 'from_' + mapId) {
      if (locationInUse(sourceId, returnGate.targetSpawnId)) return;
      delete map.spawns[returnGate.targetSpawnId];
    }
  }
  const error = validateDelivery(candidate);
  if (error) return status(error, true);
  if (!confirm(tr('Delete this map and its automatic travel connections?', 'حذف الخريطة وروابط السفر التلقائية؟'))) return;
  const before = snapshot();
  maps = candidate;
  mapId = 'city_main';
  selected = firstPlacement();
  resetView();
  commit(before);
}

function showLegacyLinks(wrap, links) {
  const ids = Object.keys(links);
  // Even an empty table is an unknown field to older Android builds.
  if (!ids.length) ids.push(null);
  for (const id of ids) {
    const link = links[id];
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = id === null
      ? tr('Remove empty link table', 'حذف جدول الروابط الفارغ')
      : tr('Remove old link', 'حذف الرابط القديم') +
        ` · ${id} → ${link?.targetMapId ?? '?'}/${link?.targetSpawnId ?? '?'}`;
    button.onclick = () => {
      if (active().doors !== links) return;
      const before = snapshot();
      if (id !== null) delete links[id];
      if (!Object.keys(links).length) delete active().doors;
      commit(before);
    };
    wrap.append(button);
  }
}

function showTravelPlacement(region, placement) {
  if (!Object.hasOwn(maps, region)) return;
  const target = maps[region];
  if (!Object.hasOwn(target.objects, placement) && !Object.hasOwn(target.spawns, placement)) return;
  stopWalking();
  mode = 'scene';
  mapId = region;
  selected = placement;
  resetView();
  refresh();
}

function renderDoorLinker() {
  const wrap = $('door-linker-list');
  if (!wrap) return;
  wrap.replaceChildren();
  if (!active()) return;
  const map = active();
  if (map.dungeon) {
    const help = document.createElement('p');
    help.textContent = tr('Set the entrance and exit in Waves.', 'حدّد المدخل والمخرج في الموجات.');
    wrap.append(help);
    return;
  }
  const sourceId = mapId;
  if (!authorRoutes && !hasCustomMaps(maps) && map.doors) {
    showLegacyLinks(wrap, map.doors);
    return;
  }
  const doors = map.doors ?? {};
  const gates = Object.keys(map.objects).filter(id => objectStyle(id, map.objects[id]).kind === 'gateArch');
  const orphaned = Object.keys(doors).filter(id => !gates.includes(id));
  if (!gates.length && !orphaned.length) {
    wrap.textContent = tr('Add a gate to link this map.', 'أضف بوابة لربط هذه الخريطة.');
    return;
  }

  function unlink(id) {
    if (active() !== map || !Object.hasOwn(doors, id)) return;
    const before = snapshot();
    delete doors[id];
    if (!Object.keys(doors).length) delete map.doors;
    commit(before);
  }

  for (const id of orphaned) {
    const remove = document.createElement('button');
    remove.textContent = tr('Remove broken link · ', 'حذف الرابط المعطّل · ') + id;
    remove.onclick = () => unlink(id);
    wrap.append(remove);
  }
  if (gates.includes(selected)) gates.unshift(...gates.splice(gates.indexOf(selected), 1));
  for (const id of gates) {
    const door = Object.hasOwn(doors, id) ? doors[id] : null;
    const target = door?.targetMapId;
    const arrivals = Object.hasOwn(maps, target) ? maps[target].spawns : {};
    const destination = door?.targetSpawnId;
    const original = originalDoors[sourceId]?.gate === id;
    const row = document.createElement('div');
    row.className = 'door-row';
    const button = (parent, label, action) => {
      const control = document.createElement('button');
      control.type = 'button';
      control.textContent = label;
      control.onclick = action;
      parent.append(control);
      return control;
    };
    const field = (label, type) => {
      const wrapper = document.createElement('label');
      wrapper.textContent = label;
      const control = document.createElement(type);
      wrapper.append(control);
      row.append(wrapper);
      return control;
    };
    button(row, id, () => showTravelPlacement(sourceId, id)).className = 'gate-name';
    const region = field(tr('Destination map', 'خريطة الوجهة'), 'select');
    region.add(new Option(original ? tr('Original route', 'المسار الأصلي') : tr('Unlinked', 'غير مرتبط'), ''));
    for (const key of Object.keys(maps)) {
      if (maps[key].dungeon) continue;
      const label = (key === sourceId ? tr('This map · ', 'هذه الخريطة · ') : '') + mapLabel(key);
      region.add(new Option(label, key));
    }
    region.value = target ?? '';
    const spawn = field(tr('Arrival spawn', 'نقطة الوصول'), 'select');
    for (const [key, point] of Object.entries(arrivals)) {
      spawn.add(new Option(nameOf(key) + ' (' + point.join(', ') + ')', key));
    }
    spawn.disabled = !Object.keys(arrivals).length;
    spawn.value = destination ?? '';
    const radius = field(tr('Radius', 'نصف القطر'), 'input');
    Object.assign(radius, {type: 'number', min: '0.1', max: '64', step: 'any',
      value: door?.radius ?? 2, disabled: !door});
    const actions = document.createElement('div');
    actions.className = 'gate-actions';
    if (door) {
      const view = button(actions, tr('Show arrival', 'عرض الوصول'), () => showTravelPlacement(target, destination));
      view.disabled = !Object.hasOwn(arrivals, destination);
      button(actions, original ? tr('Restore route', 'استعادة المسار') : tr('Unlink', 'فصل الرابط'), () => unlink(id));
    }
    row.append(actions);
    wrap.append(row);

    function setRoute(regionId, spawnId, range) {
      if (active() !== map || !prepareRouteEdit()) return;
      if (!Object.hasOwn(maps, regionId) || maps[regionId].dungeon ||
          !Object.hasOwn(maps[regionId].spawns, spawnId)) return;
      if (!Number.isFinite(range) || range < 0.1 || range > 64) {
        radius.value = door?.radius ?? 2;
        return status(tr('Radius must be 0.1–64.', 'يجب أن يكون نصف القطر بين 0.1 و64.'), true);
      }
      const before = snapshot();
      authorRoutes = true;
      map.doors ??= {};
      map.doors[id] = {...door, targetMapId: regionId, targetSpawnId: spawnId, radius: range};
      selected = id;
      commit(before);
    }
    region.onchange = () => {
      if (!region.value) return unlink(id);
      const choices = maps[region.value].spawns;
      setRoute(region.value, Object.keys(choices)[0], door?.radius ?? 2);
    };
    spawn.onchange = () => setRoute(target, spawn.value, door?.radius ?? 2);
    radius.onchange = () => setRoute(target, destination, radius.valueAsNumber);
  }
}

function renderLandmarks() {
  const list = $('landmark-list');
  list.replaceChildren();
  for (const [id, mark] of Object.entries(active()?.landmarks ?? {})) {
    const item = document.createElement('button');
    item.type = 'button';
    item.textContent = tr(mark.en, mark.ar) + ' · ' + mark.position.join(', ');
    item.onclick = () => editLandmark(id);
    list.append(item);
  }
}

function editLandmark(id, copy) {
  if (!prepareRouteEdit()) return;
  const map = active();
  const original = map.landmarks?.[id];
  const source = copy ?? original;
  const dialog = $('landmark-dialog');
  const nextId = () => {
    let ordinal = 1;
    while (Object.hasOwn(map.landmarks ?? {}, 'landmark_' + ordinal)) ordinal++;
    return 'landmark_' + ordinal;
  };
  const key = id ?? nextId();
  $('landmark-id').textContent = key;
  $('landmark-error').textContent = '';
  $('landmark-en').value = source?.en ?? '';
  $('landmark-ar').value = source?.ar ?? '';
  $('landmark-always').checked = source?.always ?? false;
  [$('landmark-x').value, $('landmark-y').value] = source?.position ?? position();
  $('landmark-cancel').onclick = () => dialog.close();
  $('landmark-copy').hidden = $('landmark-delete').hidden = !original;
  $('landmark-copy').onclick = () => {
    dialog.close();
    editLandmark(undefined, original);
  };
  function apply(mark) {
    if (active() !== map || map.landmarks?.[key] !== original) {
      $('landmark-error').textContent = tr('Map changed. Reopen the landmark.', 'تغيرت الخريطة. أعد فتح المعلم.');
      return;
    }
    if (!mark && Object.values(engineData.camps ?? {}).some(c =>
        maps[c.mapId] === map && c.clues?.includes(key))) {
      $('landmark-error').textContent = tr('Remove this clue from the camp first.', 'أزل هذا الدليل من المعسكر أولاً.');
      return;
    }
    const landmarks = {...map.landmarks};
    if (mark) landmarks[key] = mark;
    else delete landmarks[key];
    if (mark && !validLandmarks({...map, landmarks})) {
      $('landmark-error').textContent = tr('Use both names and a position inside the map. Limit 32.',
        'أدخل الاسمين وموقعًا داخل الخريطة. الحد الأقصى 32 معلمًا.');
      return;
    }
    const before = snapshot();
    if (Object.keys(landmarks).length) map.landmarks = landmarks;
    else delete map.landmarks;
    dialog.close();
    commit(before);
  }
  $('landmark-delete').onclick = () => apply(null);
  $('landmark-form').onsubmit = event => {
    event.preventDefault();
    apply({
      position: [$('landmark-x').valueAsNumber, $('landmark-y').valueAsNumber],
      en: $('landmark-en').value.trim(), ar: $('landmark-ar').value.trim(),
      always: $('landmark-always').checked
    });
  };
  dialog.showModal();
}

function wireEngineStudio() {
  $('new-landmark').onclick = () => editLandmark();
  renderLandmarks();
  for (const btn of document.querySelectorAll('[data-eng-tab]')) {
    btn.onclick = () => {
      engineSubTab = btn.dataset.engTab;
      renderEngineSidebar();
      renderPrefabsStudio();
    };
  }
  for (const btn of document.querySelectorAll('[data-story-tab]')) {
    btn.onclick = () => {
      selectedStoryTab = btn.dataset.storyTab;
      renderEngineSidebar();
      renderQuestsStudio();
    };
  }
  $('engine-add-btn').onclick = () => {
    if (mode === 'prefabs') {
      if (engineSubTab === 'prefabs') {
        const id = unusedEngineId(engineData.prefabs, 'enemy.custom_' + (Object.keys(engineData.prefabs).length + 1));
        engineData.prefabs[id] = {
          kind: 'monster', labelEn: 'New Monster', labelAr: 'وحش جديد',
          assetSlot: id, hitboxRadius: 0.45, baseHp: 90, baseDmg: 14, speed: 2.6,
          vfxSlot: 'vfx.hit_spark', sfxClip: 'crit'
        };
        selectedPrefabId = id;
      } else {
        const id = unusedEngineId(engineData.skills, 'skill_custom_' + (Object.keys(engineData.skills).length + 1));
        engineData.skills[id] = {
          labelEn: 'New Skill', labelAr: 'مهارة جديدة',
          cooldown: 3.0, range: 3.5, damagePct: 120, animState: 'attack',
          vfxSlot: 'vfx.slash_arc', sfxClip: 'slash'
        };
        selectedSkillId = id;
      }
    } else if (mode === 'waves') {
      if (!selectedCampId && selectedWaveGate === 'tower') return createTowerBand();
      const gate = (selectedCampId && engineData.camps?.[selectedCampId]) ??
        (engineData.waves[selectedWaveGate] ??= {bossId: 'enemy.boss', bossPhases: [0.5], waves: []});
      gate.waves ??= [];
      gate.waves.push({enemies: [{id: 'goblin', count: 3}], eliteCount: 0, miniBossId: '', maxAlive: 8});
    } else if (mode === 'quests') {
      if (selectedStoryTab === 'messages') {
        engineData.systemMessages.push({
          id: 'msg_' + crypto.randomUUID(),
          titleEn: 'SYSTEM MESSAGE', titleAr: 'رسالة النظام',
          bodyEn: 'Enter message text...', bodyAr: 'اكتب نص الرسالة...'
        });
        selectedMessageIdx = engineData.systemMessages.length - 1;
      } else {
        engineData.quests.push({
          id: 'q_' + crypto.randomUUID(), metric: 'slayEnemies',
          titleEn: 'New Quest', titleAr: 'مهمة جديدة',
          objectiveEn: 'Defeat enemies', objectiveAr: 'اهزم الوحوش',
          targetCount: 5, rewardGold: 300, rewardShards: 10, rewardKeys: 1
        });
        selectedQuestIdx = engineData.quests.length - 1;
      }
    }
    refreshEngineStudio();
  };
  $('engine-export').onclick = () => {
    try {
      validateEngineDraft(engineData);
      const base = studioBases.get('engine');
      const next = base?.sha && studioDocumentDirty('engine') ? base.data.revision + 1 : engineData.revision;
      if (next > 2147483647) throw Error(tr('Revision limit reached.', 'بلغت حدّ الإصدارات.'));
      downloadJson('engine.json', {...engineData, revision: next});
    } catch (error) {
      studioMessage(error.message, true);
    }
  };
  $('engine-publish').onclick = () => publishStudio('engine');
  $('add-map-btn').onclick = () => addCustomMapFromEngine();
  $('add-dungeon-btn').onclick = () => addCustomMapFromEngine(false, true);
  $('duplicate-map-btn').onclick = () => addCustomMapFromEngine(true);
  $('delete-map-btn').onclick = deleteCustomMap;
  $('add-gate-btn').onclick = () => {
    if (active().dungeon || !prepareRouteEdit()) return;
    const point = freeGatePosition(active());
    if (!point) return status(tr('Clear space for a gate.', 'أخلِ مساحة لبوابة.'), true);
    const before = snapshot();
    let ordinal = 1;
    while (Object.hasOwn(active().objects, mapId + '_gate_' + ordinal) ||
        Object.hasOwn(active().spawns, mapId + '_gate_' + ordinal)) ordinal++;
    selected = mapId + '_gate_' + ordinal;
    placeGate(active(), selected, point);
    mode = 'scene';
    $('door-linker').open = true;
    commit(before);
  };
  renderDoorLinker();
}

window.addEventListener('DOMContentLoaded', wireEngineStudio);
