'use strict';

const $ = id => document.getElementById(id);
const canvas = $('canvas');
const ctx = canvas.getContext('2d');
const templates = {
  city_main: {
    size: [64, 64],
    objects: {
      city_main_north_gate: [0, -28],
      city_main_gate_portal: [0, -3.8],
      city_main_plaza_fountain: [0, -8],
      city_main_guild_hall: [-6, 2],
      city_main_guild_hall_wing: [6, 2]
    },
    spawns: {plaza: [0, 0], north_gate_arrival: [0, -25]}
  },
  wilderness_north: {
    size: [160, 120],
    objects: {
      wilderness_north_south_gate: [0, 56],
      wilderness_north_old_tree: [-22, 9],
      wilderness_north_standing_stone: [5, 15],
      wilderness_north_pine_tree: [15, -40],
      wilderness_north_boulder: [-15, -35],
      wilderness_north_trail_marker: [0, -45],
      wilderness_north_lookout_rock: [12, -40]
    },
    spawns: {south_gate_arrival: [0, 53]}
  }
};
const labels = {
  city_main_north_gate: ['North gate', 'الباب الشمالي'],
  city_main_gate_portal: ['Dungeon portal', 'بوابة الزنازين'],
  city_main_plaza_fountain: ['Fountain', 'النافورة'],
  city_main_guild_hall: ['Guild hall', 'قاعة النقابة'],
  city_main_guild_hall_wing: ['Guild wing', 'جناح النقابة'],
  plaza: ['Starting plaza', 'ساحة البداية'],
  north_gate_arrival: ['North arrival', 'الوصول الشمالي'],
  wilderness_north_south_gate: ['South gate', 'الباب الجنوبي'],
  wilderness_north_old_tree: ['Old tree', 'الشجرة القديمة'],
  wilderness_north_standing_stone: ['Standing stone', 'الحجر القائم'],
  wilderness_north_pine_tree: ['Pine tree', 'شجرة الصنوبر'],
  wilderness_north_boulder: ['Boulder', 'الصخرة'],
  wilderness_north_trail_marker: ['Trail marker', 'علامة الدرب'],
  wilderness_north_lookout_rock: ['Lookout', 'المرصد'],
  south_gate_arrival: ['South arrival', 'الوصول الجنوبي']
};
const styleDefaults = {
  city_main_north_gate: ['gateArch', 3, 5, 1],
  city_main_gate_portal: ['gateArch', 2.5, 6, 1],
  city_main_plaza_fountain: ['building', 2, 2, 1],
  city_main_guild_hall: ['building', 4, 5, 1],
  city_main_guild_hall_wing: ['building', 3, 4, 0.9],
  wilderness_north_south_gate: ['gateArch', 3, 5, 1],
  wilderness_north_old_tree: ['tree', 2.5, 8, 1],
  wilderness_north_standing_stone: ['rock', 1.5, 3, 1],
  wilderness_north_pine_tree: ['tree', 2, 7, 0.9],
  wilderness_north_boulder: ['rock', 2, 2.5, 1],
  wilderness_north_trail_marker: ['banner', 0.5, 1.5, 1],
  wilderness_north_lookout_rock: ['rock', 3, 4, 1]
};
const kinds = ['building', 'tree', 'rock', 'gateArch', 'banner'];
const past = [], future = [];
let maps = structuredClone(templates);
const hasCustomMaps = data => Object.keys(data).some(id => !Object.hasOwn(templates, id));
const completeWorld = data => Object.keys(templates).every(id => Object.hasOwn(data, id));
const hasRouteData = data => Object.entries(data).some(([id, map]) =>
  Object.hasOwn(map, 'doors') || Object.keys(map.spawns).some(spawn => !Object.hasOwn(templates[id].spawns, spawn)));
let authorRoutes = false;
const routesFrom = data => data.schemaVersion >= 5;
const needsSchema6 = data => Object.values(data).some(map => map.dungeon || Object.hasOwn(map, 'landmarks') ||
  (Array.isArray(map.solids) && map.solids.some(zone => zone?.role === 'terrain')));
const needsSchema5 = (data, authored) => hasCustomMaps(data) || (authored && hasRouteData(data));
let revision = 1;
let mapId = 'city_main';
let selected = 'city_main_north_gate';
let arabic = false;
let drag = null;
const gitEnabled = window === window.top && location.origin === 'https://taedj.github.io' &&
  location.pathname.startsWith('/Shadow-Gates/');
const worldEndpoint = 'https://api.github.com/repos/Taedj/Shadow-Gates/contents/content/maps/world.json';
let remoteWorld = null;
let importedWorld = null;
const draftPrefix = 'shadow-gates:world:v1:' + (gitEnabled ? 'Taedj/Shadow-Gates:main' : location.pathname) + ':';
const draftKey = draftPrefix + Date.now() + '-' + Math.random().toString(36).slice(2);
let githubToken = '';
let githubBusy = false;
let studioPublishing = false;
let afterGitHubAccess;
let publishTimer;
let gitIssue = '';
const tr = (en, ar) => arabic ? ar : en;
const nameOf = id => Object.hasOwn(labels, id) ? labels[id][arabic ? 1 : 0] : id;
const active = () => maps[mapId];
const group = () => Object.hasOwn(active().objects, selected) ? 'objects' : 'spawns';
const coordinates = value => Array.isArray(value) ? value : value.position;
const position = () => coordinates(active()[group()][selected]);
const firstPlacement = () => Object.keys(active().objects)[0] ?? Object.keys(active().spawns)[0];
const placements = () => Object.entries({...active().objects, ...active().spawns})
  .map(([id, value]) => [id, coordinates(value)]);
const validPair = value => Array.isArray(value) && value.length === 2 && value.every(Number.isFinite);
function outsideMap([x, y]) {
  const [w, h] = active().size;
  return (2 * x / w) ** 2 + (2 * y / h) ** 2 > 1;
}
const styleFields = {
  scale: 'scale', 'object-height': 'height', radius: 'radius',
  'rotation-x': 'rotationX', 'rotation-y': 'rotationY', rotation: 'rotation',
};
const numericFields = ['x', 'y', 'width', 'height', ...Object.keys(styleFields)];
const rotationFields = ['rotation', 'rotationX', 'rotationY'];

function objectStyle(id, value) {
  if (!Array.isArray(value)) return {rotation: 0, ...value};
  const [kind, radius, height, scale] = styleDefaults[id];
  return {position: value, kind, radius, height, scale, rotation: 0};
}

function validLandmarks(map) {
  const table = map.landmarks;
  if (!table || typeof table !== 'object' || Array.isArray(table) || Object.keys(table).length > 32) return false;
  const [width, height] = map.size;
  return Object.entries(table).every(([id, mark]) => {
    if (!/^landmark_[1-9][0-9]{0,5}$/.test(id) || !mark || Object.keys(mark).length !== 4 ||
        !validPair(mark.position) || typeof mark.always !== 'boolean' ||
        ![mark.ar, mark.en].every(name => typeof name === 'string' && name.trim() && name.length <= 48)) return false;
    const [x, y] = mark.position;
    return (2 * x / width) ** 2 + (2 * y / height) ** 2 <= 1;
  });
}

function validate(data) {
  const bad = tr('Invalid world package.', 'ملف عالم غير صالح.');
  if (!data || typeof data !== 'object' || Array.isArray(data) || !Object.keys(data).length) return bad;
  for (const [id, map] of Object.entries(data)) {
    const template = Object.hasOwn(templates, id) ? templates[id] : {spawns: {start: [0, 0]}, objects: {}};
    if (!/^[a-z][a-z0-9_]{2,28}$/.test(id) || id === 'constructor' || !map || Object.keys(map).some(key =>
        !['size', 'spawns', 'objects', 'rules', 'solids', 'doors', 'landmarks', 'dungeon'].includes(key))) return bad;
    if (Object.hasOwn(map, 'dungeon') && (map.dungeon !== true || Object.hasOwn(templates, id) ||
        map.rules?.combat === false || Object.keys(map.doors ?? {}).length)) {
      return tr('Dungeon maps need combat and use a Gate exit.', 'فعّل القتال في الزنزانة واستخدم مخرج البوابة.');
    }
    // Preserve old linker records for manual recovery, even incomplete routes.
    if (Object.hasOwn(map, 'doors') &&
        (!map.doors || typeof map.doors !== 'object' || Array.isArray(map.doors))) return bad;
    if (!Array.isArray(map.size) || map.size.length !== 2 ||
        !map.size.every(n => Number.isInteger(n) && n >= 64 && n <= 512)) {
      return tr('Map dimensions must be integers from 64 to 512.', 'الأبعاد أعداد صحيحة بين 64 و512.');
    }
    if (Object.hasOwn(map, 'landmarks') && !validLandmarks(map)) {
      return tr('Check landmark names and positions.', 'راجع أسماء المعالم ومواقعها.');
    }
    if (!map.spawns || typeof map.spawns !== 'object' || Array.isArray(map.spawns) ||
        !Object.keys(template.spawns).every(key => validPair(map.spawns[key])) ||
        !Object.entries(map.spawns).every(([key, point]) => /^[a-z0-9_]{1,80}$/.test(key) && validPair(point)) ||
        !map.objects || typeof map.objects !== 'object' || Array.isArray(map.objects)) return bad;
    for (const [key, value] of Object.entries(map.objects)) {
      if (!/^[a-z0-9_]{1,80}$/.test(key) || Object.hasOwn(map.spawns, key)) return bad;
      if (Array.isArray(value)) {
        if (!Object.hasOwn(template.objects, key) || !validPair(value)) return bad;
      } else if (!value || !validPair(value.position) || !kinds.includes(value.kind) ||
          ![value.radius, value.height, value.scale].every(Number.isFinite) ||
          rotationFields.some(key => value[key] !== undefined &&
            (!Number.isFinite(value[key]) || Math.abs(value[key]) > 360))) return bad;
    }
    if (!validLayer(map)) return tr('Invalid collision or gameplay data.', 'بيانات التصادم أو اللعب غير صالحة.');
  }
  if (!validSharedShapes(data)) return tr('Check shared hitbox attachments or detach a conflicting copy.',
    'راجع روابط مناطق التصادم أو افصل النسخة المتعارضة.');
  return '';
}

function validateDelivery(data, authored = authorRoutes) {
  const error = validate(data);
  if (error) return error;
  if (!completeWorld(data)) return tr('Both original maps are required.', 'الخريطتان الأصليتان مطلوبتان.');
  if (needsSchema5(data, authored) || (needsSchema6(data) && !hasRouteData(data))) return validateRoutes(data);
  for (const [id, map] of Object.entries(data)) {
    if (Object.hasOwn(map, 'doors')) {
      return tr(`${id} · Review old links in Map rules → Door linker before delivery.`,
        `${id} · راجع الروابط القديمة في قواعد الخريطة ← ربط الأبواب قبل النشر.`);
    }
    for (const spawnId of Object.keys(map.spawns)) {
      if (!Object.hasOwn(templates[id].spawns, spawnId)) {
        return tr(`Select and remove the unsupported spawn ${spawnId} before exporting or publishing.`,
          `حدد نقطة الوصول غير المدعومة ${spawnId} واحذفها قبل التصدير أو النشر.`);
      }
    }
  }
  return '';
}

function prepareRouteEdit() {
  if (authorRoutes || hasCustomMaps(maps) || !hasRouteData(maps)) return true;
  status(validateDelivery(maps), true);
  return false;
}

function snapshot() {
  return structuredClone({maps, authorRoutes, mapId, selected, zoneIndex});
}

function commit(before) {
  syncSharedShape(before);
  const worldChanged = JSON.stringify(before.maps) !== JSON.stringify(maps);
  if (worldChanged) {
    stopWalking();
    past.push(before);
    if (past.length > 100) past.shift();
    future.length = 0;
  }
  refresh();
  if (worldChanged) {
    saveWorldDraft();
    schedulePublish();
  }
}

function restore(from, to) {
  if (!from.length || drag) return;
  to.push(snapshot());
  const previousMap = mapId;
  ({maps, authorRoutes, mapId, selected, zoneIndex} = from.pop());
  if (previousMap !== mapId) resetView();
  stopWalking();
  refresh();
  saveWorldDraft();
  schedulePublish();
}

function status(message, error = false) {
  $('status').textContent = message;
  $('status').classList.toggle('error', error);
}

function refresh() {
  if (!Object.hasOwn(maps, mapId)) mapId = 'city_main';
  if (!Object.hasOwn(active().objects, selected) && !Object.hasOwn(active().spawns, selected)) {
    selected = firstPlacement();
  }
  refreshMapNames();
  const tpl = templates[mapId] ?? {objects: {}, spawns: {}};
  const deleted = Object.keys(tpl.objects).filter(id => !Object.hasOwn(active().objects, id));
  const restoreMenu = $('restore-object');
  restoreMenu.hidden = !deleted.length;
  restoreMenu.replaceChildren(new Option(tr('Restore deleted…', 'استعادة المحذوف…'), ''));
  for (const id of deleted) restoreMenu.add(new Option(nameOf(id), id));
  for (const type of ['objects', 'spawns']) {
    $(type).replaceChildren();
    for (const id of Object.keys(active()[type])) {
      const button = document.createElement('button');
      button.textContent = nameOf(id);
      if (type === 'objects' && outsideMap(coordinates(active().objects[id]))) {
        button.classList.add('off-map');
      }
      button.setAttribute('aria-pressed', id === selected);
      button.onclick = () => { selected = id; refresh(); };
      $(type).append(button);
    }
  }
  $('name').textContent = nameOf(selected);
  $('id').textContent = selected;
  $('object-controls').hidden = group() !== 'objects';
  $('delete-map-btn').hidden = Object.hasOwn(templates, mapId);
  $('add-gate-btn').disabled = !!active().dungeon;
  $('delete-spawn-btn').hidden = group() !== 'spawns' ||
    Object.hasOwn(templates[mapId]?.spawns ?? {}, selected) ||
    (!Object.hasOwn(templates, mapId) && selected === 'start');
  $('reset').disabled = !Object.hasOwn((templates[mapId]?.[group()]) ?? {}, selected);
  $('undo').disabled = !past.length;
  $('redo').disabled = !future.length;
  $('revision').textContent = tr('Next export · v', 'التصدير التالي · v') + revision;
  refreshBuilder();
  updateInputs();
}

function updateInputs() {
  [$('width').value, $('height').value] = active().size;
  [$('x').value, $('y').value] = position();
  if (group() === 'objects') {
    $('hint').textContent = outsideMap(position())
      ? tr('Outside the map · hidden in game', 'خارج الخريطة · مخفي في اللعبة')
      : tr('Move outside the oval to hide in game.', 'اسحب خارج الشكل البيضاوي للإخفاء في اللعبة.');
    const style = objectStyle(selected, active().objects[selected]);
    $('kind').value = style.kind;
    refreshSkin(style);
    $('scene-asset').hidden = false;
    for (const [field, key] of Object.entries(styleFields)) $(field).value = style[key] ?? 0;
  } else {
    $('hint').textContent = tr('Arrivals stay inside the walkable area.', 'تبقى نقاط الوصول ضمن منطقة الحركة.');
  }
  const error = validateDelivery(maps);
  $('export').disabled = Boolean(error);
  if (gitEnabled) updateGitControls();
  const ready = gitEnabled ? tr('Map valid', 'الخريطة صالحة') : tr('Ready to export', 'جاهز للتصدير');
  if (typeof isStudioMode === 'function' && isStudioMode()) {
    status(studioNotice.text, studioNotice.error);
  } else if (!error && Object.values(maps).some(map => map.dungeon)) {
    status(tr('Dungeon map · Link spawns in Waves and export for a build 17+ development bundle.',
      'خريطة زنزانة · اربط النقاط في الموجات وصدّرها لحزمة تطوير بالبناء 17 فأحدث.'));
  } else if (!error && needsSchema6(maps)) {
    status(tr('Landmarks / terrain · Debug import on build 16 or later',
      'المعالم والتضاريس · استيراد تجريبي على البناء 16 أو أحدث'));
  } else if (!error && needsSchema5(maps, authorRoutes)) {
    status(tr('Map valid · Requires game build 14 or later', 'الخريطة صالحة · تتطلب بناء اللعبة 14 أو أحدث'));
  } else {
    status(error || ready, Boolean(error));
  }
  draw();
}

$('map').onchange = event => {
  mapId = event.target.value;
  resetView();
  selected = firstPlacement();
  refresh();
};
$('undo').onclick = () => restore(past, future);
$('redo').onclick = () => restore(future, past);
$('reset').onclick = () => {
  const before = snapshot();
  const point = templates[mapId]?.[group()]?.[selected];
  if (!point) return;
  position().splice(0, 2, ...point);
  commit(before);
};
$('add-object').onclick = () => {
  const before = snapshot();
  let ordinal = 1;
  // An object's art may outlive the placement in the manifest or upload queue.
  while (Object.hasOwn(active().objects, mapId + '_prop_' + ordinal) ||
      hasAssetDraft('prop.' + mapId + '_prop_' + ordinal) ||
      hasAssetDraft('prop.prop_' + ordinal)) ordinal++;
  selected = mapId + '_prop_' + ordinal;
  active().objects[selected] = {position: [0, 0], kind: 'tree', radius: 1.5, height: 3, scale: 1, rotation: 0};
  commit(before);
};
$('add-spawn-btn').onclick = () => {
  if (!prepareRouteEdit()) return;
  const point = freeGatePosition(active());
  if (!point) return status(tr('Clear space for a spawn point.', 'أخلِ مساحة لنقطة وصول.'), true);
  const before = snapshot();
  authorRoutes = true;
  let ordinal = 1;
  while (Object.hasOwn(active().spawns, mapId + '_spawn_' + ordinal) ||
      Object.hasOwn(active().objects, mapId + '_spawn_' + ordinal)) ordinal++;
  selected = mapId + '_spawn_' + ordinal;
  active().spawns[selected] = point;
  mode = 'scene';
  commit(before);
};
$('delete-spawn-btn').onclick = () => {
  if ($('delete-spawn-btn').hidden) return;
  if (locationInUse(mapId, selected)) return;
  for (const map of Object.values(maps)) {
    const gate = Object.entries(map.doors ?? {}).find(([, door]) =>
      door?.targetMapId === mapId && door.targetSpawnId === selected);
    if (gate) return status(tr('Relink gate first: ', 'غيّر رابط البوابة أولاً: ') + gate[0], true);
  }
  const before = snapshot();
  delete active().spawns[selected];
  commit(before);
};
$('restore-object').onchange = event => {
  const id = event.target.value;
  if (!id) return;
  const before = snapshot();
  const orig = templates[mapId]?.objects?.[id];
  if (!orig) return;
  active().objects[id] = [...orig];
  selected = id;
  commit(before);
};
$('delete-object').onclick = () => {
  const before = snapshot();
  delete active().objects[selected];
  if (active().doors) {
    delete active().doors[selected];
    if (!Object.keys(active().doors).length) delete active().doors;
  }
  if (active().solids) {
    active().solids = zones().filter(zone => zone.objectId !== selected);
    if (!active().solids.length) delete active().solids;
  }
  zoneIndex = -1;
  selected = firstPlacement();
  commit(before);
};
$('kind').onchange = () => {
  const before = snapshot();
  const style = objectStyle(selected, active().objects[selected]);
  active().objects[selected] = {...style, kind: $('kind').value};
  delete active().objects[selected].skin;
  commit(before);
};
for (const id of numericFields) {
  $(id).onchange = () => {
    const value = $(id).valueAsNumber;
    const dimension = id === 'width' || id === 'height';
    if (!Number.isFinite(value) || !$(id).checkValidity()) {
      refresh();
      status(tr('Check the entered value.', 'تحقق من القيمة.'), true);
      return;
    }
    const before = snapshot();
    if (Object.hasOwn(styleFields, id)) {
      const style = objectStyle(selected, active().objects[selected]);
      active().objects[selected] = {...style, [styleFields[id]]: value};
    } else {
      const pair = dimension ? active().size : position();
      pair[id === 'x' || id === 'width' ? 0 : 1] = value;
    }
    commit(before);
  };
}
$('language').onclick = () => {
  arabic = !arabic;
  document.documentElement.lang = tr('en', 'ar');
  document.documentElement.dir = tr('ltr', 'rtl');
  for (const el of document.querySelectorAll('[data-ar]')) {
    el.dataset.en ??= el.textContent;
    el.textContent = tr(el.dataset.en, el.dataset.ar);
  }
  $('language').textContent = tr('العربية', 'English');
  refresh();
};
$('open').onclick = () => {
  stopAutoPublish();
  $('file').click();
};
$('file').onchange = async () => {
  const file = $('file').files[0];
  $('file').value = '';
  if (!file) return;
  try {
    if (file.size > 65536) throw Error();
    const data = JSON.parse(await file.text());
    if (Object.keys(data).length !== 3 || ![1, 2, 3, 4, 5, 6].includes(data.schemaVersion) ||
        !Number.isInteger(data.revision) || data.revision < 1 || data.revision > 2147483647) throw Error();
    const error = validate(data.maps);
    if (error) return status(error, true);
    const incoming = {...structuredClone(templates), ...data.maps};
    if (needsSchema6(incoming) && data.schemaVersion !== 6) throw Error();
    if (hasCustomMaps(incoming) && !routesFrom(data)) throw Error();
    const source = {revision: data.revision, schemaVersion: data.schemaVersion, maps: JSON.stringify(incoming)};
    if (hasEdits() && !deepEq(maps, incoming)) {
      stopAutoPublish();
      return reviewWorldConflict(remoteWorld ?? importedWorld, source);
    }
    const before = snapshot();
    maps = incoming;
    authorRoutes = routesFrom(source);
    if (!gitEnabled && !remoteWorld) importedWorld = source;
    if (!Object.hasOwn(maps, mapId)) mapId = 'city_main';
    resetView();
    revision = Math.max(revision, data.revision + 1);
    commit(before);
    if (!hasEdits()) saveWorldDraft();
  } catch {
    status(tr('Could not open this world file.', 'تعذّر فتح ملف العالم.'), true);
  }
};
function packageText(next) {
  if (validateDelivery(maps)) return null;
  const extended = Object.values(maps).some(map =>
    map.rules || map.solids || Object.values(map.objects).some(obj => obj.skin !== undefined));
  const v4 = Object.values(maps).some(map =>
    (map.solids ?? []).some(z =>
      z.type === 'ellipse' || z.fill === false || z.side === 'exterior' ||
      z.role !== undefined || z.name !== undefined || z.radiusY !== undefined || z.locked !== undefined));
  const schemaVersion = needsSchema6(maps) ? 6 : needsSchema5(maps, authorRoutes) ? 5 : v4 ? 4 : extended ? 3 : 2;
  const pkg = {schemaVersion, revision: next, maps};
  const text = JSON.stringify(pkg, null, extended || schemaVersion >= 5 ? 0 : 2) + '\n';
  if (new TextEncoder().encode(text).length <= 65536) return text;
  status(tr('Over 64 KiB. Reduce objects or pen detail.', 'تجاوز الحجم 64 كيلوبايت. قلل العناصر أو تفاصيل الرسم.'), true);
  return null;
}

$('export').onclick = () => {
  if (drag) return;
  const data = packageText(revision);
  if (!data) return;
  const link = document.createElement('a');
  link.download = 'shadow-gates-world-v' + revision + '.json';
  link.href = URL.createObjectURL(new Blob([data], {type: 'application/json'}));
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  revision++;
  refresh();
  status(tr('Exported ', 'تم تصدير ') + link.download);
};

function hasEdits() {
  return JSON.stringify(maps) !== (remoteWorld?.maps ?? importedWorld?.maps ?? JSON.stringify(templates));
}

// Each tab owns one key. A restored draft is copied, so another open tab keeps
// its original. Persist only the map document and its base, never access tokens.
function saveWorldDraft() {
  try {
    if (!hasEdits()) {
      window.localStorage.removeItem(draftKey);
    } else if (!validate(maps)) {
      const base = remoteWorld ?? importedWorld ?? {revision: 0, maps: JSON.stringify(templates)};
      const draft = {
        base, maps, revision, authorRoutes, savedAt: Date.now(),
        mapId
      };
      window.localStorage.setItem(draftKey, JSON.stringify(draft));
    }
    $('draft-warning').hidden = true;
  } catch {
    $('draft-warning').hidden = false;
  }
}

function listWorldDrafts() {
  const menu = $('draft-list');
  const selectedKey = menu.value;
  const drafts = [];
  try {
    const storage = window.localStorage;
    for (let i = 0; i < storage.length; i++) {
      const key = storage.key(i);
      if (!key?.startsWith(draftPrefix) || key === draftKey) continue;
      try {
        const draft = JSON.parse(storage.getItem(key));
        if (Number.isFinite(draft?.savedAt) && Object.hasOwn(draft.maps, draft.mapId)) {
          drafts.push({key, draft});
        }
      } catch {
        // A damaged record must not prevent recovery of other tabs.
      }
    }
  } catch {
    $('draft-warning').hidden = false;
  }
  menu.replaceChildren();
  drafts.sort((a, b) => b.draft.savedAt - a.draft.savedAt);
  for (const {key, draft} of drafts) {
    const date = new Date(draft.savedAt).toLocaleString(arabic ? 'ar' : 'en');
    menu.add(new Option(`${draft.mapId} · v${draft.base?.revision ?? 0} · ${date}`, key));
  }
  if (drafts.some(item => item.key === selectedKey)) menu.value = selectedKey;
  $('draft-panel').hidden = !drafts.length;
}

function restoreWorldDraft() {
  if (githubBusy || drag) return;
  if (hasEdits()) {
    return status(tr('Open a clean tab to restore a different draft.',
      'افتح صفحة جديدة لاستعادة مسودة أخرى.'), true);
  }
  const key = $('draft-list').value;
  if (!key?.startsWith(draftPrefix) || key === draftKey) return;
  let draft;
  let baseMaps;
  try {
    draft = JSON.parse(window.localStorage.getItem(key));
    baseMaps = JSON.parse(draft.base.maps);
    const complete = data => !validate(data) && completeWorld(data);
    if (!complete(draft.maps) || !complete(baseMaps) || !Object.hasOwn(draft.maps, draft.mapId) ||
        !Number.isInteger(draft.revision) || draft.revision < 1 ||
        !Number.isInteger(draft.base.revision) || draft.base.revision < 0) throw Error();
  } catch {
    return status(tr('This draft is unavailable or incompatible.', 'المسودة غير متاحة أو غير متوافقة.'), true);
  }
  stopAutoPublish();
  const current = remoteWorld ?? importedWorld;
  const apply = candidate => {
    if (githubBusy || current !== (remoteWorld ?? importedWorld) || hasEdits() || validate(candidate.maps)) {
      return status(tr('Map changed or merge invalid. Review the draft again.',
        'تغيّرت الخريطة أو تعذّر الدمج. راجع المسودة مجدداً.'), true);
    }
    // Recovery can supply an offline baseline, never a GitHub write SHA.
    if (!current) {
      importedWorld = {...draft.base};
      delete importedWorld.sha;
      maps = baseMaps;
      authorRoutes = routesFrom(importedWorld);
    }
    const before = snapshot();
    maps = deepEq(candidate.maps, maps) ? maps : candidate.maps;
    authorRoutes = draft.authorRoutes === true || hasCustomMaps(draft.maps) ||
      (current && routesFrom(current)) || false;
    mapId = Object.hasOwn(maps, draft.mapId) ? draft.mapId : 'city_main';
    selected = firstPlacement();
    revision = Math.max(revision, draft.revision);
    resetView();
    commit(before);
    status(tr('Draft restored. Review before publishing.', 'تمت استعادة المسودة. راجعها قبل النشر.'));
  };
  if (current && !deepEq(JSON.parse(current.maps), baseMaps)) {
    openMergeDialog({maps: baseMaps}, {maps: draft.maps}, {maps: JSON.parse(current.maps)}, apply);
  } else {
    apply(draft);
  }
}

function discardWorldDraft() {
  const key = $('draft-list').value;
  if (!key?.startsWith(draftPrefix) || key === draftKey) return;
  try {
    const storage = window.localStorage;
    const saved = storage.getItem(key);
    if (confirm(tr('Delete this saved map draft?', 'حذف مسودة الخريطة المحفوظة؟')) &&
        storage.getItem(key) === saved) storage.removeItem(key);
    listWorldDrafts();
  } catch {
    $('draft-warning').hidden = false;
  }
}

let checkedRevisions = null;
let checkFailed = false;

const validRevision = value => Number.isSafeInteger(value) && value > 0;
const validBundleId = value => typeof value === 'string' && /^[a-zA-Z0-9._-]{3,64}$/.test(value);

async function checkRevisions() {
  const button = $('revision-check');
  if (button.disabled) return;
  button.disabled = true;
  checkedRevisions = null;
  checkFailed = false;
  renderRevisions();
  try {
    // Read a single immutable tree. Checking never replaces an editor base.
    const {files, devSha} = await readStudioTree('main');
    const [world, assets, dev] = await Promise.all([
      readStudioJson(gitSha(files.get('content/maps/world.json'))),
      readStudioDocument('assets', gitSha(files.get(STUDIO_PATHS.assets))),
      devSha ? readStudioJson(devSha) : null,
    ]);
    if (!validRevision(world.revision)) throw Error();
    if (devSha && (dev?.channel !== 'dev' || dev.schemaVersion !== 1 ||
        !validRevision(dev.revision) || !validRevision(dev.minBuildCode) ||
        !validBundleId(dev.bundleId) || !Array.isArray(dev.files) ||
        !dev.files.some(file => file.path === 'content/maps/world.json') ||
        !dev.files.some(file => file.path === STUDIO_PATHS.assets))) throw Error();
    checkedRevisions = {world: world.revision, assets: assets.revision, dev};
  } catch {
    checkFailed = true;
  } finally {
    button.disabled = false;
    renderRevisions();
  }
}

function renderRevisions() {
  const unknown = tr('Unknown', 'غير معروف');
  const pair = (world, assets) =>
    tr('Map ', 'الخريطة ') + (validRevision(world) ? world : '—') +
    tr(' · Assets ', ' · الأصول ') + (validRevision(assets) ? assets : '—');
  const assetBase = studioBases.get('assets');
  const draft = pair((remoteWorld ?? importedWorld)?.revision, assetBase?.sha ? assetBase.data.revision : null);
  $('revision-draft').textContent = draft +
    (hasEdits() ? tr(' · Map edited', ' · تعديل الخريطة') : '') +
    (studioDocumentDirty('assets') ? tr(' · Assets edited', ' · تعديل الأصول') : '');
  const state = $('revision-check').disabled ? tr('Checking…', 'جارٍ التحقق…')
    : checkFailed ? tr('Check failed. Retry.', 'تعذّر التحقق. أعد المحاولة.') : unknown;
  const dev = checkedRevisions?.dev;
  $('revision-published').textContent = checkedRevisions
    ? pair(checkedRevisions.world, checkedRevisions.assets) : state;
  const devLine = $('revision-dev');
  devLine.textContent = checkedRevisions ? tr('No dev index', 'لا يوجد فهرس تطوير') : state;
  devLine.title = '';
  if (dev) {
    const sha = /^[a-f0-9]{40}$/.test(dev.sourceCommit ?? '') ? dev.sourceCommit : '';
    devLine.title = sha;
    devLine.textContent = '#' + dev.revision + ' · ' + pair(dev.worldRevision, dev.manifestRevision) +
      tr(' · Build ≥ ', ' · البناء ≥ ') + dev.minBuildCode +
      tr(' · Schema ', ' · المخطط ') + dev.schemaVersion +
      (sha ? tr(' · Source ', ' · المصدر ') + sha.slice(0, 8) : '');
  }

  const device = $('revision-device');
  const input = $('revision-report').value?.trim();
  device.textContent = tr('Active on Android · ', 'النشط على أندرويد · ') + unknown;
  if (!input) return;
  try {
    const report = JSON.parse(input);
    if (report.report !== 'sg-dev-v1' || !validBundleId(report.bundleId) ||
        ![report.buildCode, report.revision, report.worldRevision, report.manifestRevision]
          .every(validRevision)) throw Error();
    device.textContent = tr('Reported by Android · Build ', 'تقرير أندرويد · البناء ') +
      report.buildCode + ' · #' + report.revision + ' · ' +
      pair(report.worldRevision, report.manifestRevision);
    if (dev && validRevision(dev.worldRevision) && validRevision(dev.manifestRevision)) {
      const matches = report.buildCode >= dev.minBuildCode && report.bundleId === dev.bundleId &&
        report.revision === dev.revision && report.worldRevision === dev.worldRevision &&
        report.manifestRevision === dev.manifestRevision;
      device.textContent += matches ? tr(' · Matches dev', ' · يطابق التطوير')
        : tr(' · Differs from dev', ' · يختلف عن التطوير');
    }
  } catch {
    device.textContent = tr('Invalid Android report', 'تقرير أندرويد غير صالح');
  }
}

$('delivery-revisions').ontoggle = renderRevisions;
$('revision-report').oninput = renderRevisions;
$('revision-check').onclick = checkRevisions;

function updateGitControls() {
  const dirty = hasEdits();
  const unavailable = githubBusy || !remoteWorld?.sha || remoteWorld.revision >= 2147483647 || needsSchema6(maps);
  $('github-publish').disabled = unavailable || !dirty || Boolean(validateDelivery(maps));
  $('github-auto').disabled = unavailable;
  $('github-disconnect').hidden = !githubToken;
  const state = $('github-state');
  state.classList.toggle('error', Boolean(gitIssue));
  if (gitIssue) {
    state.textContent = gitIssue;
  } else if (githubBusy) {
    state.textContent = tr('Syncing…', 'جارٍ المزامنة…');
  } else if (remoteWorld) {
    const suffix = publishTimer !== undefined
      ? tr(' · Auto-publish queued', ' · النشر التلقائي في الانتظار')
      : dirty ? tr(' · Unpublished edits', ' · تعديلات غير منشورة') : '';
    state.textContent = tr('Live revision ', 'الإصدار المنشور ') + remoteWorld.revision + suffix;
  }
}

function clearPublishTimer() {
  clearTimeout(publishTimer);
  publishTimer = undefined;
}

function stopAutoPublish() {
  clearPublishTimer();
  $('github-auto').checked = false;
  if (gitEnabled) updateGitControls();
}

function schedulePublish(numberField) {
  clearPublishTimer();
  if (!$('github-auto').checked || githubBusy ||
      (!numberField && $('github-publish').disabled)) {
    if (gitEnabled) updateGitControls();
    return;
  }
  publishTimer = setTimeout(() => {
    publishTimer = undefined;
    updateGitControls();
    if (drag || githubBusy) return;
    if (numberField) {
      if (!Number.isFinite(numberField.valueAsNumber) || !numberField.checkValidity()) return;
      numberField.onchange();
    }
    publishWorld();
  }, 3000);
  updateGitControls();
}

function requestAccess(automatic, onGranted = publishWorld) {
  const dialog = $('github-auth');
  if (dialog.open) return;
  afterGitHubAccess = automatic ? () => schedulePublish() : onGranted;
  dialog.returnValue = '';
  $('github-confirm').textContent = automatic
    ? tr('Enable auto-publish', 'تفعيل النشر التلقائي')
    : tr('Publish changes', 'نشر التعديلات');
  dialog.showModal();
}

function githubBusyState(busy) {
  githubBusy = busy;
  document.querySelector('main').inert = busy;
  $('github-reload').disabled = busy;
  $('open').disabled = busy;
  $('language').disabled = busy;
  if (busy) {
    clearPublishTimer();
    gitIssue = '';
  }
  updateGitControls();
}

async function githubRequest(method, body) {
  const headers = {Accept: 'application/vnd.github+json'};
  if (method === 'PUT') {
    headers.Authorization = 'Bearer ' + githubToken;
    headers['Content-Type'] = 'application/json';
  }
  return fetch(worldEndpoint + (method === 'GET' ? '?ref=main' : ''), {
    method, headers, body, credentials: 'omit', redirect: 'error',
    cache: 'no-store', signal: AbortSignal.timeout(15000),
  });
}

async function readPublishedWorld() {
  const response = await githubRequest('GET');
  if (!response.ok) throw Error();
  const file = await response.json();
  if (file.encoding !== 'base64' || file.size > 65536 || !/^[0-9a-f]{40}$/.test(file.sha)) throw Error();
  const bytes = Uint8Array.from(atob(file.content), char => char.charCodeAt(0));
  if (bytes.length !== file.size) throw Error();
  const data = JSON.parse(new TextDecoder('utf-8', {fatal: true}).decode(bytes));
  if (Object.keys(data).length !== 3 || ![1, 2, 3, 4, 5, 6].includes(data.schemaVersion) ||
      !Number.isInteger(data.revision) || data.revision < 1 || data.revision > 2147483647 ||
      validate(data.maps) || !completeWorld(data.maps) ||
      (needsSchema6(data.maps) && data.schemaVersion !== 6) ||
      (hasCustomMaps(data.maps) && !routesFrom(data)) ||
      (routesFrom(data) && validateDelivery(data.maps, true))) throw Error();
  return {revision: data.revision, schemaVersion: data.schemaVersion, sha: file.sha, maps: JSON.stringify(data.maps)};
}

async function loadPublishedWorld() {
  if (drag || githubBusy) return;
  if (hasEdits() &&
      !confirm(tr('Replace your unsaved edits with the GitHub version?', 'هل تستبدل تعديلاتك غير المنشورة بإصدار GitHub؟'))) return;
  stopAutoPublish();
  githubBusyState(true);
  status(tr('Loading map from GitHub…', 'جارٍ تحميل الخريطة من GitHub…'));
  let message;
  let failed = false;
  try {
    remoteWorld = await readPublishedWorld();
    maps = JSON.parse(remoteWorld.maps);
    authorRoutes = routesFrom(remoteWorld);
    if (!Object.hasOwn(maps, mapId)) mapId = 'city_main';
    resetView();
    revision = remoteWorld.revision + 1;
    past.length = future.length = 0;
    saveWorldDraft();
    message = tr('Loaded GitHub revision ', 'تم تحميل إصدار GitHub ') + remoteWorld.revision;
  } catch {
    failed = true;
    message = tr('Could not load the published world. Try Reload from GitHub.', 'تعذّر تحميل العالم المنشور. حاول إعادة التحميل من GitHub.');
    gitIssue = message;
  } finally {
    githubBusyState(false);
    refresh();
    status(message, failed);
  }
}

function reviewWorldConflict(base, incoming) {
  const local = structuredClone(maps);
  const localAuthored = authorRoutes;
  const remote = JSON.parse(incoming.maps);
  const original = base ? JSON.parse(base.maps) : templates;
  openMergeDialog({maps: original}, {maps: local}, {maps: remote}, merged => {
    if (githubBusy || (remoteWorld ?? importedWorld) !== base || !deepEq(maps, local) ||
        authorRoutes !== localAuthored || validate(merged.maps)) {
      status(tr('Draft changed or merge invalid. Review your edits and retry.',
        'تغيّرت المسودة أو تعذّر الدمج. راجع التعديلات وحاول من جديد.'), true);
      return;
    }
    stopAutoPublish();
    // Opening a file cannot advance the GitHub write base.
    if (incoming.sha) remoteWorld = incoming;
    else if (!remoteWorld) importedWorld = incoming;
    revision = Math.max(revision, incoming.revision + 1);
    past.length = future.length = 0;
    gitIssue = '';
    if (!Object.hasOwn(maps, mapId)) mapId = 'city_main';
    resetView();
    maps = remote;
    authorRoutes = routesFrom(incoming);
    const before = snapshot();
    maps = deepEq(merged.maps, remote) ? remote : merged.maps;
    authorRoutes = routesFrom(incoming) || localAuthored;
    commit(before);
    if (maps === remote) saveWorldDraft();
    if (hasEdits()) status(tr('Merged draft ready for review.', 'المسودة المدمجة جاهزة للمراجعة.'));
  });
}

async function publishWorld() {
  if (drag || $('github-publish').disabled || needsSchema6(maps)) return;
  if (studioPublishing) {
    if ($('github-auto').checked) schedulePublish();
    else status(tr('A GitHub operation is in progress.', 'المزامنة مع GitHub قيد التنفيذ.'), true);
    return;
  }
  if (!githubToken) {
    requestAccess(false);
    return;
  }
  const base = remoteWorld;
  const next = base.revision + 1;
  const data = packageText(next);
  if (!data) return;
  const submitted = JSON.stringify(maps);
  const publishedEngine = studioBases.get('engine')?.data;
  const scenes = JSON.parse(data).maps;
  const missingNpc = Object.values(publishedEngine?.prefabs ?? {}).some(p =>
    p.kind === 'npc' && p.interactive && !Object.hasOwn(scenes[p.mapId]?.spawns ?? {}, p.spawnId));
  const gateError = checkQuestGates(publishedEngine?.quests, scenes) || locationError(publishedEngine, scenes) ||
    (missingNpc && tr('Move the published NPC before removing its spawn.',
      'انقل الشخصية المنشورة قبل حذف نقطة ظهورها.'));
  if (gateError) {
    stopAutoPublish();
    return status(gateError, true);
  }
  const {schemaVersion} = JSON.parse(data);
  const bytes = new TextEncoder().encode(data);
  githubBusyState(true);
  status(tr('Publishing to GitHub…', 'جارٍ النشر على GitHub…'));
  let message;
  let failed = true;
  try {
    const response = await githubRequest('PUT', JSON.stringify({
      branch: 'main', message: 'Publish world revision ' + next, sha: base.sha,
      content: btoa(Array.from(bytes, byte => String.fromCharCode(byte)).join('')),
    }));
    if (response.status === 401 || response.status === 403 || response.status === 404) {
      githubToken = '';
      message = tr('GitHub denied access. Check the token’s repository and Contents write permission.', 'رفض GitHub الوصول. تحقق من المستودع وصلاحية الكتابة للمحتويات.');
    } else if (response.status === 409 || response.status === 422) {
      const incoming = await readPublishedWorld();
      if (incoming.revision === next && incoming.schemaVersion === schemaVersion && incoming.maps === submitted) {
        remoteWorld = incoming;
        revision = Math.max(revision, next + 1);
        failed = false;
        message = tr('Confirmed revision ', 'تم تأكيد الإصدار ') + next;
      } else if (incoming.sha !== base.sha && incoming.revision >= base.revision) {
        reviewWorldConflict(base, incoming);
        message = tr('GitHub changed. Review the merge or keep your draft.',
          'تغيّرت الخريطة على GitHub. راجع الدمج أو احتفظ بمسودتك.');
      } else {
        message = tr('GitHub rejected the update. Draft kept.', 'رفض GitHub التحديث. بقيت المسودة.');
      }
    } else {
      if (!response.ok) throw Error();
      const result = await response.json();
      if (!/^[0-9a-f]{40}$/.test(result.content?.sha)) throw Error();
      remoteWorld = {revision: next, schemaVersion, sha: result.content.sha, maps: submitted};
      revision = Math.max(revision, next + 1);
      failed = false;
      message = tr('Published revision ', 'تم نشر الإصدار ') + next;
    }
  } catch {
    message = tr('Could not confirm publication. Retry to check GitHub. Draft kept.',
      'تعذّر تأكيد النشر. أعد المحاولة للتحقق من GitHub. بقيت المسودة.');
  } finally {
    if (failed) {
      stopAutoPublish();
      gitIssue = message;
    } else {
      saveWorldDraft();
    }
    githubBusyState(false);
    refresh();
    status(message, failed);
  }
}

function projection() {
  const width = canvas.clientWidth, height = canvas.clientHeight;
  const [w, h] = active().size;
  const scale = viewZoom * Math.max(0.1, Math.min((width - 46) / (w * 1.08), (height - 60) / (h * 0.84)));
  const cx = width / 2 + viewX;
  const cy = height / 2 - 12 + viewY;
  return {
    width, height, scale, cx, cy,
    screen: ([x, y]) => [cx + x * scale, cy + y * scale * 0.66],
    world: ([x, y]) => [(x - cx) / scale, (y - cy) / (scale * 0.66)]
  };
}

function line(points, color, width = 1) {
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.beginPath();
  ctx.moveTo(...points[0]);
  for (const point of points.slice(1)) ctx.lineTo(...point);
  ctx.stroke();
}

function marker(id, center, scale) {
  const spawn = Object.hasOwn(active().spawns, id);
  const door = !spawn && (id.endsWith('_gate') || Object.hasOwn(active().doors ?? {}, id));
  const style = spawn ? null : objectStyle(id, active().objects[id]);
  const color = spawn || outsideMap(style.position) ? '#f4c775' : door ? '#72eedb' : '#c6aafa';
  const icons = {tree: '♠', building: '⌂', gateArch: '⋂', rock: '♦', banner: '⚑'};
  const glyph = spawn ? '✦' : skinOf(id, style) === 'hub_portal' ? '◎' : icons[style.kind];
  ctx.save();
  ctx.translate(...center);
  if (door) {
    ctx.beginPath();
    const r = scale * (active().doors?.[id]?.radius ?? rules().doorRadius);
    ctx.ellipse(0, 0, r, r * 0.66, 0, 0, 2 * Math.PI);
    ctx.setLineDash([3, 3]);
    ctx.strokeStyle = color;
    ctx.lineWidth = 1;
    ctx.stroke();
    ctx.setLineDash([]);
  }
  const radius = Math.max(6, Math.min(scale * 1.08 * (style?.scale ?? 1), 18));
  ctx.beginPath();
  ctx.arc(0, 0, radius, 0, 2 * Math.PI);
  ctx.fillStyle = id === selected ? color : '#111b2b';
  ctx.fill();
  ctx.lineWidth = id === selected ? 2 : 1;
  ctx.strokeStyle = color;
  ctx.stroke();
  ctx.font = 'bold ' + (radius * 1.36) + 'px "Segoe UI Symbol", sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillStyle = id === selected ? '#10212a' : color;
  ctx.fillText(glyph, 0, 0);
  if (id === selected) {
    ctx.font = '600 13px "Segoe UI"';
    const title = nameOf(id);
    const w = ctx.measureText(title).width + 20;
    const y = center[1] < 50 ? radius + 18 : -radius - 19;
    const x = Math.max(w / 2 - center[0], Math.min(0, canvas.clientWidth - center[0] - w / 2));
    ctx.fillStyle = '#090f1bec';
    ctx.fillRect(x - w / 2, y - 13, w, 26);
    ctx.fillStyle = color;
    ctx.fillText(title, x, y);
  }
  ctx.restore();
}

function draw() {
  const {screen, width, height, scale, cx, cy} = projection();
  const ratio = window.devicePixelRatio || 1;
  canvas.width = Math.round(width * ratio);
  canvas.height = Math.round(height * ratio);
  ctx.scale(ratio, ratio);
  const map = active(), city = mapId === 'city_main';
  const [w, h] = map.size;
  const [left, top] = screen([-w / 2, -h / 2]);
  const stone = rules().terrain !== 'grass';
  const painted = drawCity(left, top, w * scale, h * scale * 0.66);
  const gradient = ctx.createRadialGradient(cx, cy, 0, cx, cy, Math.hypot(width, height) / 2);
  gradient.addColorStop(0, stone ? '#344762' : '#244f47');
  gradient.addColorStop(1, stone ? '#182132' : '#112322');
  ctx.save();
  ctx.beginPath();
  ctx.ellipse(cx, cy, w * scale / 2, h * scale * 0.33, 0, 0, Math.PI * 2);
  ctx.clip();
  ctx.fillStyle = gradient;
  if (!painted) ctx.fillRect(left, top, w * scale, h * scale * 0.66);
  if ($('grid').checked) {
    const step = scale < 4 ? 8 : 2;
    for (let x = 0; x <= w / 2; x += step) {
      for (const side of [-1, 1]) line([screen([side * x, -h / 2]), screen([side * x, h / 2])], '#bccfed18');
    }
    for (let y = 0; y <= h / 2; y += step) {
      for (const side of [-1, 1]) line([screen([-w / 2, side * y]), screen([w / 2, side * y])], '#bccfed18');
    }
  }
  ctx.restore();
  ctx.strokeStyle = '#9fb2cb66';
  ctx.setLineDash([6, 5]);
  ctx.beginPath();
  ctx.ellipse(cx, cy, (w / 2 - 2) * scale, (h / 2 - 2) * scale * 0.66, 0, 0, Math.PI * 2);
  ctx.stroke();
  ctx.setLineDash([]);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  const o = Object.fromEntries(Object.entries(map.objects).map(([id, value]) => [id, coordinates(value)]));
  const paths = city ? [[o.city_main_north_gate, o.city_main_plaza_fountain]] : [
    [o.wilderness_north_south_gate, [0, 41], o.wilderness_north_standing_stone, [3, -8], o.wilderness_north_lookout_rock],
    [o.wilderness_north_standing_stone, [-9, 12], o.wilderness_north_old_tree]
  ];
  for (const path of painted ? [] : paths) {
    if (path.some(point => !point || Math.hypot(point[0] / (w / 2), point[1] / (h / 2)) > 1)) continue;
    line(path.map(screen), '#cec4ac26', scale * 2.7);
    line(path.map(screen), '#f7e3bf6b');
  }
  drawArtAndZones(screen, scale, painted);
  if (mode !== 'scene' || walker) return;
  for (const mark of Object.values(map.landmarks ?? {})) {
    const [x, y] = screen(mark.position);
    ctx.fillStyle = '#f4c775';
    ctx.font = '12px sans-serif';
    ctx.fillText('◆ ' + tr(mark.en, mark.ar), x, y);
  }
  for (const [gate, route] of Object.entries(map.doors ?? {})) {
    if (route?.targetMapId !== mapId || !Object.hasOwn(map.objects, gate) ||
        !Object.hasOwn(map.spawns, route.targetSpawnId) ||
        (selected !== gate && selected !== route.targetSpawnId)) continue;
    ctx.setLineDash([6, 5]);
    line([screen(coordinates(map.objects[gate])), screen(map.spawns[route.targetSpawnId])], '#72eedb', 2);
    ctx.setLineDash([]);
  }
  for (const [id, p] of placements()) {
    const center = screen(p);
    if (id !== selected && center[0] >= -32 && center[0] <= width + 32 &&
        center[1] >= -32 && center[1] <= height + 32) marker(id, center, scale);
  }
  const center = screen(position());
  if (center[0] >= -32 && center[0] <= width + 32 &&
      center[1] >= -32 && center[1] <= height + 32) marker(selected, center, scale);
}

function cursor(event) {
  const rect = canvas.getBoundingClientRect();
  return [event.clientX - rect.left, event.clientY - rect.top];
}
canvas.onpointerdown = event => {
  if (drag || githubBusy || beginBuilderDrag(event) || event.button !== 0) return;
  const {screen, world} = projection();
  const pointer = cursor(event);
  let nearest = 17, target;
  for (const [id, point] of placements()) {
    const [x, y] = screen(point);
    const distance = Math.hypot(pointer[0] - x, pointer[1] - y);
    if (distance < nearest || (target && distance === nearest && id === selected)) {
      nearest = distance;
      target = id;
    }
  }
  if (!target) return;
  clearPublishTimer();
  selected = target;
  drag = {before: snapshot(), start: world(pointer), point: [...position()], id: event.pointerId};
  canvas.setPointerCapture(event.pointerId);
  refresh();
};
canvas.onpointermove = event => {
  const point = projection().world(cursor(event));
  $('pointer').textContent = 'X ' + point[0].toFixed(1) + '   Y ' + point[1].toFixed(1);
  if (!drag || event.pointerId !== drag.id) return;
  if (moveBuilderDrag(event, point)) return;
  const units = $('snap').checked ? 1 : 10;
  const next = point.map((v, i) => Math.round((drag.point[i] + v - drag.start[i]) * units) / units);
  if (next.every(Number.isFinite)) position().splice(0, 2, ...next);
  updateInputs();
};
canvas.onpointerup = event => {
  if (!drag || event.pointerId !== drag.id) return;
  if (finishBuilderDrag(event)) return;
  const before = drag.before;
  drag = null;
  commit(before);
};
canvas.onpointercancel = () => {
  if (!drag) return;
  if (drag.before) ({maps, authorRoutes} = drag.before);
  draftZone = null;
  drag = null;
  refresh();
  schedulePublish();
};
$('grid').onchange = draw;
$('draft-restore').onclick = restoreWorldDraft;
$('draft-discard').onclick = discardWorldDraft;
window.addEventListener('storage', event => {
  if (!event.key || event.key.startsWith(draftPrefix)) listWorldDrafts();
});
listWorldDrafts();
initBuilder();
new ResizeObserver(draw).observe(canvas);
refresh();
if (gitEnabled) {
  $('local-panel').hidden = true;
  $('export').classList.remove('primary');
  $('github-panel').hidden = $('github-publish').hidden = false;
  $('github-reload').onclick = loadPublishedWorld;
  $('github-publish').onclick = publishWorld;
  $('github-cancel').onclick = () => $('github-auth').close('cancel');
  $('github-auto').onchange = () => {
    if (!$('github-auto').checked) return stopAutoPublish();
    if (!githubToken) return requestAccess(true);
    schedulePublish();
  };
  $('github-disconnect').onclick = () => {
    githubToken = '';
    stopAutoPublish();
    updateGitControls();
  };
  for (const id of numericFields) {
    $(id).oninput = event => schedulePublish(event.target);
    $(id).onblur = () => schedulePublish();
    $(id).onkeydown = event => {
      if (event.key === 'Enter') event.target.blur();
    };
  }
  $('github-auth').onclose = () => {
    const resume = afterGitHubAccess;
    afterGitHubAccess = undefined;
    const token = $('github-token');
    const candidate = token.value.trim();
    token.value = '';
    if ($('github-auth').returnValue !== 'publish' || !candidate) {
      stopAutoPublish();
      return;
    }
    githubToken = candidate;
    gitIssue = '';
    updateGitControls();
    resume?.();
  };
  window.addEventListener('beforeunload', event => {
    if (hasEdits() || studioPublishing || (typeof hasStudioEdits === 'function' && hasStudioEdits())) {
      event.preventDefault();
      event.returnValue = true;
    }
  });
  window.addEventListener('pagehide', () => {
    githubToken = '';
    $('github-token').value = '';
    stopAutoPublish();
    updateGitControls();
  });
  loadPublishedWorld();
}
