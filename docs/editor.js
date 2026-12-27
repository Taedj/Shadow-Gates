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
const nameOf = id => labels[id][arabic ? 1 : 0];
const active = () => maps[mapId];
const group = () => Object.hasOwn(active().objects, selected) ? 'objects' : 'spawns';
const position = () => active()[group()][selected];

function validate(data) {
  const bad = tr('Invalid world package.', 'ملف عالم غير صالح.');
  if (!data || typeof data !== 'object' || Array.isArray(data) || !Object.keys(data).length) return bad;
  for (const [id, map] of Object.entries(data)) {
    if (!Object.hasOwn(templates, id) || !map || Object.keys(map).length !== 3) return bad;
    if (!Array.isArray(map.size) || map.size.length !== 2 ||
        !map.size.every(n => Number.isInteger(n) && n >= 64 && n <= 512)) {
      return tr('Map dimensions must be integers from 64 to 512.', 'الأبعاد أعداد صحيحة بين 64 و512.');
    }
    const [width, height] = map.size;
    for (const type of ['objects', 'spawns']) {
      const defaults = templates[id][type];
      if (!map[type] || Object.keys(map[type]).length !== Object.keys(defaults).length) return bad;
      for (const key of Object.keys(defaults)) {
        const point = map[type][key];
        if (!Array.isArray(point) || point.length !== 2 || !point.every(Number.isFinite)) return bad;
        const margin = key.endsWith('_gate') ? 4 : 2;
        if (Math.abs(point[0]) > width / 2 - margin || Math.abs(point[1]) > height / 2 - margin) {
          return nameOf(key) + tr(' is outside its allowed area.', ' خارج المساحة المسموحة.');
        }
      }
    }
    const gateId = Object.keys(map.objects).find(key => key.endsWith('_gate'));
    const [gx, gy] = map.objects[gateId];
    for (const [key, [x, y]] of Object.entries(map.spawns)) {
      if (Math.hypot(x - gx, y - gy) <= 2) {
        return nameOf(key) + tr(' must be over 2 units from the door.', ' يجب أن تبعد أكثر من وحدتين عن الباب.');
      }
    }
    if (id === 'wilderness_north' && height < 86) return tr('The northern trail needs height 86 or more.', 'يحتاج الدرب الشمالي إلى ارتفاع 86 على الأقل.');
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
  $('map').value = mapId;
  for (const type of ['objects', 'spawns']) {
    $(type).replaceChildren();
    for (const id of Object.keys(active()[type])) {
      const button = document.createElement('button');
      button.textContent = nameOf(id);
      button.setAttribute('aria-pressed', id === selected);
      button.onclick = () => { selected = id; refresh(); };
      $(type).append(button);
    }
  }
  $('name').textContent = nameOf(selected);
  $('id').textContent = selected;
  $('hint').textContent = selected.endsWith('_gate')
    ? tr('The dashed ring is the two-unit travel radius.', 'الدائرة المتقطعة تمثل نطاق السفر بوحدتين.')
    : tr('Drag on the map or edit the coordinates.', 'اسحب العنصر أو عدّل الإحداثيات.');
  $('undo').disabled = !past.length;
  $('redo').disabled = !future.length;
  $('revision').textContent = tr('Next export · v', 'التصدير التالي · v') + revision;
  updateInputs();
}

function updateInputs() {
  [$('width').value, $('height').value] = active().size;
  [$('x').value, $('y').value] = position();
  const error = validate(maps);
  $('export').disabled = Boolean(error);
  if (gitEnabled) updateGitControls();
  const ready = gitEnabled ? tr('Map valid', 'الخريطة صالحة') : tr('Ready to export', 'جاهز للتصدير');
  status(error || ready, Boolean(error));
  draw();
}

$('map').onchange = event => {
  mapId = event.target.value;
  selected = Object.keys(active().objects)[0];
  refresh();
};
$('undo').onclick = () => restore(past, future);
$('redo').onclick = () => restore(future, past);
$('reset').onclick = () => {
  const before = snapshot();
  active()[group()][selected] = [...templates[mapId][group()][selected]];
  commit(before);
};
for (const id of ['x', 'y', 'width', 'height']) {
  $(id).onchange = () => {
    const value = $(id).valueAsNumber;
    const dimension = id === 'width' || id === 'height';
    if (!Number.isFinite(value) || (dimension && !$(id).checkValidity())) {
      refresh();
      status(tr('Check the entered value.', 'تحقق من القيمة.'), true);
      return;
    }
    const before = snapshot();
    const pair = dimension ? active().size : position();
    pair[id === 'x' || id === 'width' ? 0 : 1] = value;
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
    if (Object.keys(data).length !== 3 || data.schemaVersion !== 1 ||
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
  const data = JSON.stringify({schemaVersion: 1, revision, maps}, null, 2);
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
    if (bytes.length > 65536 || Object.keys(data).length !== 3 || data.schemaVersion !== 1 ||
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
  const data = JSON.stringify({schemaVersion: 1, revision: next, maps}, null, 2) + '\n';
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
  const scale = Math.min((width - 64) / w, (height - 88) / (h * 0.66));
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
  const color = spawn ? '#f4c775' : door ? '#72eedb' : '#c6aafa';
  const glyph = spawn ? '✦' : door ? '⋂' : id.includes('tree') ? '♠' :
    id.includes('hall') ? '⌂' : id.includes('portal') ? '◎' : '♦';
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
  const radius = Math.max(6, Math.min(scale * 1.08, 14));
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
  ctx.strokeStyle = '#9fb2cb66';
  ctx.setLineDash([6, 5]);
  ctx.strokeRect(left + scale * 2, top + scale * 1.32, (w - 4) * scale, (h - 4) * scale * 0.66);
  ctx.setLineDash([]);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  const o = map.objects;
  const paths = city ? [[o.city_main_north_gate, o.city_main_plaza_fountain]] : [
    [o.wilderness_north_south_gate, [0, 41], o.wilderness_north_standing_stone, [3, -8], o.wilderness_north_lookout_rock],
    [o.wilderness_north_standing_stone, [-9, 12], o.wilderness_north_old_tree]
  ];
  for (const path of paths) {
    line(path.map(screen), '#cec4ac26', scale * 2.7);
    line(path.map(screen), '#f7e3bf6b');
  }
  const points = {...o, ...map.spawns};
  for (const [id, p] of Object.entries(points)) {
    if (id !== selected) marker(id, screen(p), scale);
  }
  marker(selected, screen(points[selected]), scale);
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
  for (const [id, point] of Object.entries({...active().objects, ...active().spawns})) {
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
  active()[group()][selected] = point.map((v, i) => Math.round((drag.point[i] + v - drag.start[i]) * units) / units);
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
  for (const id of ['x', 'y', 'width', 'height']) {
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
