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
let revision = 1;
let mapId = 'city_main';
let selected = 'city_main_north_gate';
let arabic = false;
let drag = null;
const gitEnabled = window === window.top && location.origin === 'https://taedj.github.io' &&
  location.pathname.startsWith('/Shadow-Gates/');
const worldEndpoint = 'https://api.github.com/repos/Taedj/Shadow-Gates/contents/content/maps/world.json';
let remoteWorld = null;
let githubToken = '';
let githubBusy = false;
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
const numericFields = ['x', 'y', 'width', 'height', 'scale', 'object-height', 'radius'];
const styleFields = {scale: 'scale', 'object-height': 'height', radius: 'radius'};

function objectStyle(id, value) {
  if (!Array.isArray(value)) return value;
  const [kind, radius, height, scale] = styleDefaults[id];
  return {position: value, kind, radius, height, scale};
}

function validate(data) {
  const bad = tr('Invalid world package.', 'ملف عالم غير صالح.');
  if (!data || typeof data !== 'object' || Array.isArray(data) || !Object.keys(data).length) return bad;
  for (const [id, map] of Object.entries(data)) {
    if (!Object.hasOwn(templates, id) || !map || Object.keys(map).length !== 3) return bad;
    if (!Array.isArray(map.size) || map.size.length !== 2 ||
        !map.size.every(n => Number.isInteger(n) && n >= 64 && n <= 512)) {
      return tr('Map dimensions must be integers from 64 to 512.', 'الأبعاد أعداد صحيحة بين 64 و512.');
    }
    if (!map.spawns || Object.keys(map.spawns).length !== Object.keys(templates[id].spawns).length ||
        !Object.keys(templates[id].spawns).every(key => validPair(map.spawns[key])) ||
        !map.objects || typeof map.objects !== 'object' || Array.isArray(map.objects)) return bad;
    for (const [key, value] of Object.entries(map.objects)) {
      if (!/^[a-z0-9_]{1,80}$/.test(key) || Object.hasOwn(map.spawns, key)) return bad;
      if (Array.isArray(value)) {
        if (!Object.hasOwn(templates[id].objects, key) || !validPair(value)) return bad;
      } else if (!value || !validPair(value.position) || !kinds.includes(value.kind) ||
          ![value.radius, value.height, value.scale].every(Number.isFinite)) return bad;
    }
  }
  return '';
}

function snapshot() {
  return {maps: structuredClone(maps), mapId, selected};
}

function commit(before) {
  if (JSON.stringify(before.maps) !== JSON.stringify(maps)) {
    past.push(before);
    if (past.length > 100) past.shift();
    future.length = 0;
  }
  refresh();
  schedulePublish();
}

function restore(from, to) {
  if (!from.length || drag) return;
  to.push(snapshot());
  ({maps, mapId, selected} = from.pop());
  refresh();
  schedulePublish();
}

function status(message, error = false) {
  $('status').textContent = message;
  $('status').classList.toggle('error', error);
}

function refresh() {
  if (!Object.hasOwn(active().objects, selected) && !Object.hasOwn(active().spawns, selected)) {
    selected = firstPlacement();
  }
  $('map').value = mapId;
  const deleted = Object.keys(templates[mapId].objects).filter(id => !Object.hasOwn(active().objects, id));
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
  $('reset').disabled = !Object.hasOwn(templates[mapId][group()], selected);
  $('undo').disabled = !past.length;
  $('redo').disabled = !future.length;
  $('revision').textContent = tr('Next export · v', 'التصدير التالي · v') + revision;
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
    for (const [field, key] of Object.entries(styleFields)) $(field).value = style[key];
  } else {
    $('hint').textContent = tr('Arrivals stay inside the walkable area.', 'تبقى نقاط الوصول ضمن منطقة الحركة.');
  }
  const error = validate(maps);
  $('export').disabled = Boolean(error);
  if (gitEnabled) updateGitControls();
  const ready = gitEnabled ? tr('Map valid', 'الخريطة صالحة') : tr('Ready to export', 'جاهز للتصدير');
  status(error || ready, Boolean(error));
  draw();
}

$('map').onchange = event => {
  mapId = event.target.value;
  selected = firstPlacement();
  refresh();
};
$('undo').onclick = () => restore(past, future);
$('redo').onclick = () => restore(future, past);
$('reset').onclick = () => {
  const before = snapshot();
  const point = templates[mapId][group()][selected];
  if (!point) return;
  position().splice(0, 2, ...point);
  commit(before);
};
$('add-object').onclick = () => {
  const before = snapshot();
  let ordinal = 1;
  while (Object.hasOwn(active().objects, mapId + '_prop_' + ordinal)) ordinal++;
  selected = mapId + '_prop_' + ordinal;
  active().objects[selected] = {position: [0, 0], kind: 'tree', radius: 1.5, height: 3, scale: 1};
  commit(before);
};
$('restore-object').onchange = event => {
  const id = event.target.value;
  if (!id) return;
  const before = snapshot();
  active().objects[id] = [...templates[mapId].objects[id]];
  selected = id;
  commit(before);
};
$('delete-object').onclick = () => {
  const before = snapshot();
  delete active().objects[selected];
  selected = firstPlacement();
  commit(before);
};
$('kind').onchange = () => {
  const before = snapshot();
  const style = objectStyle(selected, active().objects[selected]);
  active().objects[selected] = {...style, kind: $('kind').value};
  commit(before);
};
for (const id of numericFields) {
  $(id).onchange = () => {
    const value = $(id).valueAsNumber;
    const dimension = id === 'width' || id === 'height';
    if (!Number.isFinite(value) || (dimension && !$(id).checkValidity())) {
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
    if (Object.keys(data).length !== 3 || ![1, 2].includes(data.schemaVersion) ||
        !Number.isInteger(data.revision) || data.revision < 1 || data.revision > 2147483647) throw Error();
    const error = validate(data.maps);
    if (error) return status(error, true);
    const before = snapshot();
    maps = {...structuredClone(templates), ...data.maps};
    revision = Math.max(revision, data.revision + 1);
    commit(before);
  } catch {
    status(tr('Could not open this world file.', 'تعذّر فتح ملف العالم.'), true);
  }
};
$('export').onclick = () => {
  if (validate(maps) || drag) return;
  const data = JSON.stringify({schemaVersion: 2, revision, maps}, null, 2);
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
  return JSON.stringify(maps) !== (remoteWorld?.maps ?? JSON.stringify(templates));
}

function updateGitControls() {
  const dirty = hasEdits();
  const unavailable = githubBusy || !remoteWorld?.sha || remoteWorld.revision >= 2147483647;
  $('github-publish').disabled = unavailable || !dirty || Boolean(validate(maps));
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

function requestAccess(automatic) {
  const dialog = $('github-auth');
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
    const response = await githubRequest('GET');
    if (!response.ok) throw Error();
    const file = await response.json();
    if (file.encoding !== 'base64' || file.size > 65536 || !/^[0-9a-f]{40}$/.test(file.sha)) throw Error();
    const bytes = Uint8Array.from(atob(file.content), char => char.charCodeAt(0));
    const data = JSON.parse(new TextDecoder('utf-8', {fatal: true}).decode(bytes));
    if (bytes.length > 65536 || Object.keys(data).length !== 3 || ![1, 2].includes(data.schemaVersion) ||
        !Number.isInteger(data.revision) || data.revision < 1 || data.revision > 2147483647 ||
        validate(data.maps) || Object.keys(data.maps).length !== Object.keys(templates).length) throw Error();
    maps = data.maps;
    remoteWorld = {revision: data.revision, sha: file.sha, maps: JSON.stringify(maps)};
    revision = remoteWorld.revision + 1;
    past.length = future.length = 0;
    message = tr('Loaded GitHub revision ', 'تم تحميل إصدار GitHub ') + data.revision;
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

async function publishWorld() {
  if (drag || $('github-publish').disabled) return;
  if (!githubToken) {
    requestAccess(false);
    return;
  }
  const next = remoteWorld.revision + 1;
  const data = JSON.stringify({schemaVersion: 2, revision: next, maps}, null, 2) + '\n';
  const bytes = new TextEncoder().encode(data);
  if (bytes.length > 65536) {
    status(tr('Map exceeds 64 KiB.', 'حجم الخريطة يتجاوز 64 كيلوبايت.'), true);
    return;
  }
  githubBusyState(true);
  status(tr('Publishing to GitHub…', 'جارٍ النشر على GitHub…'));
  let message;
  let failed = true;
  try {
    const response = await githubRequest('PUT', JSON.stringify({
      branch: 'main', message: 'Publish world revision ' + next, sha: remoteWorld.sha,
      content: btoa(Array.from(bytes, byte => String.fromCharCode(byte)).join('')),
    }));
    if (response.status === 401 || response.status === 403 || response.status === 404) {
      githubToken = '';
      message = tr('GitHub denied access. Check the token’s repository and Contents write permission.', 'رفض GitHub الوصول. تحقق من المستودع وصلاحية الكتابة للمحتويات.');
    } else if (response.status === 409 || response.status === 422) {
      remoteWorld.sha = null;
      message = tr('GitHub rejected the commit. Export your edits before reloading the published map.', 'رفض GitHub حفظ التعديلات. صدّرها قبل إعادة تحميل الخريطة المنشورة.');
    } else {
      if (!response.ok) throw Error();
      const result = await response.json();
      if (!/^[0-9a-f]{40}$/.test(result.content?.sha)) throw Error();
      remoteWorld = {revision: next, sha: result.content.sha, maps: JSON.stringify(maps)};
      revision = Math.max(revision, next + 1);
      failed = false;
      message = tr('Published revision ', 'تم نشر الإصدار ') + next;
    }
  } catch {
    remoteWorld.sha = null;
    message = tr('Could not confirm publication. Export your edits before reloading from GitHub.', 'تعذّر تأكيد النشر. صدّر تعديلاتك قبل إعادة التحميل من GitHub.');
  } finally {
    if (failed) {
      stopAutoPublish();
      gitIssue = message;
    }
    githubBusyState(false);
    refresh();
    status(message, failed);
  }
}

function projection() {
  const width = canvas.clientWidth, height = canvas.clientHeight;
  const [w, h] = active().size;
  const scale = Math.max(0.1, Math.min((width - 64) / w, (height - 88) / (h * 0.66)));
  return {
    width, height, scale,
    screen: ([x, y]) => [width / 2 + x * scale, height / 2 + y * scale * 0.66],
    world: ([x, y]) => [(x - width / 2) / scale, (y - height / 2) / (scale * 0.66)]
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
  const door = id.endsWith('_gate');
  const style = spawn ? null : objectStyle(id, active().objects[id]);
  const color = spawn || outsideMap(style.position) ? '#f4c775' : door ? '#72eedb' : '#c6aafa';
  const icons = {tree: '♠', building: '⌂', gateArch: '⋂', rock: '♦', banner: '⚑'};
  const glyph = spawn ? '✦' : id.includes('portal') && style.kind === 'gateArch' ? '◎' : icons[style.kind];
  ctx.save();
  ctx.translate(...center);
  if (door) {
    ctx.beginPath();
    ctx.ellipse(0, 0, scale * 2, scale * 1.32, 0, 0, 2 * Math.PI);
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
  const {screen, width, height, scale} = projection();
  const ratio = window.devicePixelRatio || 1;
  canvas.width = Math.round(width * ratio);
  canvas.height = Math.round(height * ratio);
  ctx.scale(ratio, ratio);
  const map = active(), city = mapId === 'city_main';
  const [w, h] = map.size;
  const [left, top] = screen([-w / 2, -h / 2]);
  const gradient = ctx.createRadialGradient(width / 2, height / 2, 0, width / 2, height / 2, Math.hypot(width, height) / 2);
  gradient.addColorStop(0, city ? '#344762' : '#244f47');
  gradient.addColorStop(1, city ? '#182132' : '#112322');
  ctx.save();
  ctx.beginPath();
  ctx.ellipse(width / 2, height / 2, w * scale / 2, h * scale * 0.33, 0, 0, Math.PI * 2);
  ctx.clip();
  ctx.fillStyle = gradient;
  ctx.fillRect(left, top, w * scale, h * scale * 0.66);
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
  ctx.ellipse(width / 2, height / 2, (w / 2 - 2) * scale, (h / 2 - 2) * scale * 0.66, 0, 0, Math.PI * 2);
  ctx.stroke();
  ctx.setLineDash([]);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  const o = Object.fromEntries(Object.entries(map.objects).map(([id, value]) => [id, coordinates(value)]));
  const paths = city ? [[o.city_main_north_gate, o.city_main_plaza_fountain]] : [
    [o.wilderness_north_south_gate, [0, 41], o.wilderness_north_standing_stone, [3, -8], o.wilderness_north_lookout_rock],
    [o.wilderness_north_standing_stone, [-9, 12], o.wilderness_north_old_tree]
  ];
  for (const path of paths) {
    if (path.some(point => !point || Math.hypot(point[0] / (w / 2), point[1] / (h / 2)) > 1)) continue;
    line(path.map(screen), '#cec4ac26', scale * 2.7);
    line(path.map(screen), '#f7e3bf6b');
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
  if (drag || event.button !== 0) return;
  const {screen, world} = projection();
  const pointer = cursor(event);
  let nearest = 17, target;
  for (const [id, point] of placements()) {
    const [x, y] = screen(point);
    const distance = Math.hypot(pointer[0] - x, pointer[1] - y);
    if (distance < nearest) {
      nearest = distance;
      target = id;
    }
  }
  if (!target) return;
  selected = target;
  drag = {before: snapshot(), start: world(pointer), point: [...position()], id: event.pointerId};
  canvas.setPointerCapture(event.pointerId);
  refresh();
};
canvas.onpointermove = event => {
  const point = projection().world(cursor(event));
  $('pointer').textContent = 'X ' + point[0].toFixed(1) + '   Y ' + point[1].toFixed(1);
  if (!drag || event.pointerId !== drag.id) return;
  const units = $('snap').checked ? 1 : 10;
  const next = point.map((v, i) => Math.round((drag.point[i] + v - drag.start[i]) * units) / units);
  if (next.every(Number.isFinite)) position().splice(0, 2, ...next);
  updateInputs();
};
canvas.onpointerup = event => {
  if (!drag || event.pointerId !== drag.id) return;
  const before = drag.before;
  drag = null;
  commit(before);
};
canvas.onpointercancel = () => {
  if (!drag) return;
  maps = drag.before.maps;
  drag = null;
  refresh();
  schedulePublish();
};
$('grid').onchange = draw;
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
    if ($('github-auto').checked) schedulePublish();
    else publishWorld();
  };
  window.addEventListener('beforeunload', event => {
    if (hasEdits()) {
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
