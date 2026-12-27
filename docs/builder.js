'use strict';

// The builder shares the editor's map, history and publication pipeline.
let mode = 'scene';
let tool = 'select';
let zoneIndex = -1;
let draftZone = null;
let anchorId = '';
let wallWidth = 0.6;
let viewZoom = 1, viewX = 0, viewY = 0;
let walker = null;
const cityArt = new Image();
const gateArt = new Image();
const zones = () => active().solids ?? [];
const roundUnit = n => Math.round(n * 10000) / 10000;
const distance = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);
const skinOptions = {
  gateArch: {id: 'hub_portal', title: ['Dungeon portal', 'بوابة الزنازين']},
  tree: {id: 'pine', title: ['Pine', 'صنوبر']},
  building: {id: 'stone_fountain', title: ['Stone fountain', 'نافورة حجرية']}
};
const defaultSkins = {
  city_main_gate_portal: 'hub_portal',
  city_main_plaza_fountain: 'stone_fountain',
  wilderness_north_pine_tree: 'pine'
};
const skinOf = (id, style) => style.skin ??
  (styleDefaults[id]?.[0] === style.kind ? defaultSkins[id] : '') ?? '';
const clampMetric = (n, max) => Math.max(0.1, Math.min(max, n));
const ruleIds = ['combat', 'speed', 'doorRadius', 'discoveryRadius', 'terrain'];
function rules() {
  const city = mapId === 'city_main';
  return {speed: 1, doorRadius: 2, discoveryRadius: 5, combat: !city,
    terrain: city ? 'city' : 'grass', ...active().rules};
}

function validLayer(map) {
  for (const obj of Object.values(map.objects)) {
    if (obj.skin !== undefined && obj.skin !== '' && obj.skin !== skinOptions[obj.kind]?.id) return false;
  }
  if (map.rules !== undefined) {
    if (!map.rules || typeof map.rules !== 'object' || Array.isArray(map.rules)) return false;
    for (const [id, value] of Object.entries(map.rules)) {
      if (!ruleIds.includes(id)) return false;
      if (id === 'combat') {
        if (typeof value !== 'boolean') return false;
      } else if (id === 'terrain') {
        if (!['city', 'grass', 'stone'].includes(value)) return false;
      } else if (!Number.isFinite(value) || value < Number($(id).min) || value > Number($(id).max)) {
        return false;
      }
    }
  }
  if (map.solids === undefined) return true;
  return Array.isArray(map.solids) && map.solids.every(zone => {
    if (!zone || !Array.isArray(zone.points) ||
        !zone.points.every(point => validPair(point) && point.every(v => Math.abs(v) <= 65536)) ||
        !Number.isFinite(zone.radius) || zone.radius > 65536 ||
        (zone.enabled !== undefined && typeof zone.enabled !== 'boolean') ||
        (zone.objectId !== undefined && (typeof zone.objectId !== 'string' ||
          !Object.hasOwn(map.objects, zone.objectId)))) return false;
    if (zone.type === 'circle') return zone.points.length === 1 && zone.radius > 0;
    if (zone.type === 'wall') return zone.points.length >= 2 && zone.radius > 0;
    return zone.type === 'polygon' && zone.points.length >= 3 && zone.radius === 0;
  });
}

// Attached vertices use object-local ground units. Scaling and moving a prop
// therefore moves its collision without rewriting the original drawing.
function anchorTransform(id) {
  if (!id) return {position: [0, 0], scale: 1};
  const style = objectStyle(id, active().objects[id]);
  return {position: style.position, scale: clampMetric(style.scale, 8)};
}

function worldZone(zone) {
  const {position, scale} = anchorTransform(zone.objectId);
  return {...zone, radius: zone.radius * scale,
    points: zone.points.map(([x, y]) => [x * scale + position[0], y * scale + position[1]])};
}

function localZone(zone, id) {
  const {position, scale} = anchorTransform(id);
  const local = {...zone, radius: roundUnit(zone.radius / scale),
    points: zone.points.map(([x, y]) => [
      roundUnit((x - position[0]) / scale), roundUnit((y - position[1]) / scale)
    ])};
  if (id) local.objectId = id;
  else delete local.objectId;
  return local;
}

function enabled(zone) {
  return zone.enabled !== false && (!zone.objectId || !outsideMap(coordinates(active().objects[zone.objectId])));
}

function refreshSkin(style) {
  const option = skinOptions[style.kind];
  $('skin').replaceChildren(new Option(tr('Standard', 'افتراضي'), ''));
  if (option) $('skin').add(new Option(tr(...option.title), option.id));
  $('skin').value = skinOf(selected, style);
  $('skin').parentElement.hidden = !option;
}

function refreshBuilder() {
  for (const button of document.querySelectorAll('[data-mode]')) {
    button.setAttribute('aria-pressed', button.dataset.mode === mode);
  }
  for (const button of document.querySelectorAll('[data-tool]')) {
    button.setAttribute('aria-pressed', button.dataset.tool === tool);
  }
  $('scene-tree').hidden = $('scene-inspector').hidden = mode !== 'scene';
  $('zone-tree').hidden = $('zone-inspector').hidden = mode !== 'collision';
  $('rules-tree').hidden = $('game-inspector').hidden = mode !== 'gameplay';
  $('drawing-tools').hidden = mode !== 'collision' || !!walker;
  $('walk-hint').hidden = !walker;
  $('test-walk').textContent = walker ? tr('■ Stop', '■ إيقاف') : tr('▷ Test walk', '▷ تجربة المشي');
  $('test-walk').setAttribute('aria-pressed', !!walker);
  $('fit').textContent = Math.round(viewZoom * 100) + '%';
  const config = rules();
  for (const id of ruleIds) {
    if (id === 'combat') $(id).checked = config[id];
    else $(id).value = config[id];
  }
  if (mode !== 'collision') return;
  const labels = {
    circle: tr('Circle', 'دائرة'), wall: tr('Wall', 'جدار'), polygon: tr('Area', 'منطقة')
  };
  $('empty-zones').hidden = zones().length > 0;
  $('zones').replaceChildren();
  zones().forEach((zone, index) => {
    const button = document.createElement('button');
    button.textContent = labels[zone.type] + ' ' + (index + 1) + (zone.objectId ? ' · ' + nameOf(zone.objectId) : '');
    button.setAttribute('aria-pressed', zoneIndex === index);
    button.classList.toggle('inactive', !enabled(zone));
    button.onclick = () => selectZone(index);
    $('zones').append(button);
  });
  const zone = zones()[zoneIndex];
  if (zone) anchorId = zone.objectId ?? '';
  if (!Object.hasOwn(active().objects, anchorId)) anchorId = '';
  $('anchor').replaceChildren(new Option(tr('Map', 'الخريطة'), ''));
  for (const id of Object.keys(active().objects)) $('anchor').add(new Option(nameOf(id), id));
  $('anchor').value = anchorId;
  $('zone-edit').hidden = !zone;
  $('solid').checked = zone?.enabled !== false;
  $('closed-wrap').hidden = tool !== 'pen';
  $('width-wrap').hidden = zone ? zone.type === 'polygon' : tool !== 'line' && !(tool === 'pen' && !$('closed').checked);
  const circle = zone?.type === 'circle';
  $('size-label').textContent = circle ? tr('Radius', 'نصف القطر') : tr('Wall width', 'عرض الجدار');
  $('zone-size').value = zone ? roundUnit(worldZone(zone).radius * (circle ? 1 : 2)) : wallWidth;
  const help = {
    select: tr('Drag a zone to move it. Drag a handle to reshape it.', 'اسحب المنطقة لنقلها أو إحدى نقاطها لتعديل شكلها.'),
    circle: tr('Drag from the center to the edge.', 'اسحب من المركز إلى الحافة.'),
    box: tr('Drag between opposite corners.', 'اسحب بين زاويتين متقابلتين.'),
    line: tr('Drag to draw a solid wall.', 'اسحب لرسم جدار صلب.'),
    pen: tr('Draw freely. Release to finish.', 'ارسم بحرية ثم ارفع القلم للإنهاء.')
  };
  $('drawing-help').textContent = anchorId && outsideMap(coordinates(active().objects[anchorId]))
    ? tr('Off-map object · collision inactive', 'عنصر خارج الخريطة · التصادم معطل') : help[tool];
}

function selectZone(index) {
  stopWalking();
  mode = 'collision';
  tool = 'select';
  zoneIndex = index;
  anchorId = zones()[index]?.objectId ?? '';
  refresh();
}

function appendZone(zone) {
  const before = snapshot();
  active().solids ??= [];
  active().solids.push(zone);
  zoneIndex = zones().length - 1;
  mode = 'collision';
  tool = 'select';
  commit(before);
}

function resetView() {
  stopWalking();
  zoneIndex = -1;
  anchorId = '';
  tool = 'select';
  viewZoom = 1;
  viewX = viewY = 0;
}

function zoomBy(factor, focus) {
  if (drag) return;
  const {cx, cy} = projection();
  const next = Math.max(0.5, Math.min(12, viewZoom * factor));
  const change = next / viewZoom;
  if (focus) {
    viewX += (focus[0] - cx) * (1 - change);
    viewY += (focus[1] - cy) * (1 - change);
  } else {
    viewX *= change;
    viewY *= change;
  }
  viewZoom = next;
  $('fit').textContent = Math.round(viewZoom * 100) + '%';
  draw();
}

function initBuilder() {
  const art = location.protocol === 'file:' ? '../../assets/images/' : 'images/';
  cityArt.onload = gateArt.onload = draw;
  cityArt.src = art + 'city_main_bg.png';
  gateArt.src = art + 'dungeon_gate.png';
  for (const button of document.querySelectorAll('[data-mode]')) {
    button.onclick = () => {
      stopWalking();
      mode = button.dataset.mode;
      tool = 'select';
      zoneIndex = -1;
      anchorId = '';
      refresh();
    };
  }
  for (const button of document.querySelectorAll('[data-tool]')) {
    button.onclick = () => {
      tool = button.dataset.tool;
      zoneIndex = -1;
      refresh();
    };
  }
  $('add-body').onclick = () => {
    const style = objectStyle(selected, active().objects[selected]);
    const index = zones().findIndex(zone => zone.objectId === selected &&
      zone.type === 'circle' && distance(zone.points[0], [0, 0]) === 0);
    if (index >= 0) return selectZone(index);
    appendZone({type: 'circle', points: [[0, 0]], radius: clampMetric(style.radius, 64), objectId: selected});
  };
  $('trace-body').onclick = () => {
    mode = 'collision';
    zoneIndex = -1;
    anchorId = selected;
    tool = 'pen';
    refresh();
  };
  $('skin').onchange = () => {
    const before = snapshot();
    active().objects[selected] = {...objectStyle(selected, active().objects[selected]), skin: $('skin').value};
    commit(before);
  };
  $('anchor').onchange = () => {
    anchorId = $('anchor').value;
    const zone = zones()[zoneIndex];
    if (zone) {
      const before = snapshot();
      zones()[zoneIndex] = localZone(worldZone(zone), anchorId);
      commit(before);
    } else refresh();
  };
  $('closed').onchange = refresh;
  $('zone-size').onchange = () => {
    const value = $('zone-size').valueAsNumber;
    if (!Number.isFinite(value) || value < 0.01) return refresh();
    const zone = zones()[zoneIndex];
    if (!zone) {
      wallWidth = value;
      return;
    }
    const before = snapshot();
    zone.radius = value / (zone.type === 'circle' ? 1 : 2) / anchorTransform(zone.objectId).scale;
    commit(before);
  };
  $('solid').onchange = () => {
    const before = snapshot();
    zones()[zoneIndex].enabled = $('solid').checked;
    commit(before);
  };
  $('delete-zone').onclick = () => {
    const before = snapshot();
    zones().splice(zoneIndex, 1);
    if (!zones().length) delete active().solids;
    zoneIndex = -1;
    anchorId = '';
    commit(before);
  };
  for (const id of ruleIds) {
    const input = $(id);
    input.onchange = () => {
      if (!input.checkValidity() || input.value === '') return refresh();
      const before = snapshot();
      const config = active().rules ??= {};
      if (id === 'combat') config.combat = input.checked;
      else config[id] = id === 'terrain' ? input.value : input.valueAsNumber;
      commit(before);
    };
  }
  $('reset-rules').onclick = () => {
    const before = snapshot();
    delete active().rules;
    commit(before);
  };
  $('zoom-in').onclick = () => zoomBy(1.3);
  $('zoom-out').onclick = () => zoomBy(1 / 1.3);
  $('fit').onclick = () => {
    viewZoom = 1;
    viewX = viewY = 0;
    refresh();
  };
  canvas.onwheel = event => {
    event.preventDefault();
    zoomBy(event.deltaY > 0 ? 1 / 1.15 : 1.15, cursor(event));
  };
  canvas.oncontextmenu = event => event.preventDefault();
  $('test-walk').onclick = toggleWalking;
  canvas.onkeydown = handleKey;
  canvas.onlostpointercapture = () => { if (drag) canvas.onpointercancel(); };
  numericFields.push('speed', 'doorRadius', 'discoveryRadius', 'zone-size');
}

function drawCity(left, top, width, height) {
  if (rules().terrain !== 'city' || !cityArt.naturalWidth) return false;
  ctx.drawImage(cityArt, left - width * 0.04, top - height * 0.14, width * 1.08, height * 1.38);
  return true;
}

function paintZone(zone, screen, scale, selected, active) {
  const [x, y] = screen(zone.points[0]);
  ctx.save();
  // Draw the outline in ground units, like Android.
  ctx.translate(x, y);
  ctx.scale(scale, scale * 0.66);
  ctx.beginPath();
  if (zone.type === 'circle') {
    ctx.arc(0, 0, zone.radius, 0, Math.PI * 2);
  } else {
    ctx.moveTo(0, 0);
    const [px, py] = zone.points[0];
    for (const [qx, qy] of zone.points.slice(1)) ctx.lineTo(qx - px, qy - py);
    if (zone.type === 'polygon') ctx.closePath();
  }
  ctx.strokeStyle = selected ? '#ffe0a6' : active ? '#ff946d' : '#a5b5c5';
  ctx.fillStyle = active ? '#f673524d' : '#94a5bb22';
  ctx.lineWidth = 1.7 / scale;
  if (zone.type === 'wall') {
    const stroke = ctx.strokeStyle;
    ctx.lineCap = ctx.lineJoin = 'round';
    ctx.lineWidth = zone.radius * 2 + 2 / scale;
    ctx.stroke();
    ctx.strokeStyle = active ? '#703e39' : '#3b4654';
    ctx.lineWidth = zone.radius * 2;
    ctx.stroke();
    ctx.strokeStyle = stroke;
  } else {
    ctx.fill('evenodd');
    ctx.stroke();
  }
  ctx.restore();
  if (!selected || walker) return;
  const handles = zone.type === 'circle'
    ? [...zone.points, [zone.points[0][0] + zone.radius, zone.points[0][1]]]
    : zone.points;
  ctx.fillStyle = '#ffe0a6';
  for (const p of handles) {
    const [hx, hy] = screen(p);
    ctx.fillRect(hx - 3, hy - 3, 6, 6);
  }
}

function drawProp(id, style, x, y, r, h) {
  const skin = skinOf(id, style);
  const depth = r * 0.66;
  const top = y - h * 0.9;
  function ellipse(px, py, rx, ry, color) {
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.ellipse(px, py, rx, ry, 0, 0, 2 * Math.PI);
    ctx.fill();
  }
  function face(points, color) {
    ctx.fillStyle = color;
    ctx.beginPath();
    for (const p of points) ctx.lineTo(...p);
    ctx.closePath();
    ctx.fill();
  }
  ellipse(x, y, r, depth * 0.625, '#08091266');
  switch (style.kind) {
    case 'tree':
      ctx.fillStyle = '#563f35';
      ctx.fillRect(x - r * 0.12, top + depth * 0.45, r * 0.24, y - top - depth * 0.45);
      if (skin === 'pine') {
        face([[x, top], [x + r, top + depth * 1.75], [x - r, top + depth * 1.75]], '#437058');
      } else ellipse(x, top + depth * 0.6, r, depth * 0.63, '#597950');
      break;
    case 'building':
      if (skin === 'stone_fountain') {
        ellipse(x, y - h * 0.27, r, depth * 0.625, '#778796');
        ellipse(x, y - h * 0.27, r * 0.85, depth * 0.47, '#406d83');
      } else {
        ctx.fillStyle = '#394252';
        ctx.fillRect(x - r, top + depth * 0.35, r * 2, y - top - depth * 0.35);
        face([[x - r, top + depth * 0.35], [x, top - depth * 0.35], [x + r, top + depth * 0.35]], '#66718a');
        ctx.fillStyle = '#b39a70';
        ctx.fillRect(x - r * 0.18, y - h * 0.38, r * 0.36, h * 0.38);
      }
      break;
    case 'gateArch':
      ctx.fillStyle = '#737c8c';
      ctx.fillRect(x - r, top, r * 0.3, y - top);
      ctx.fillRect(x + r * 0.7, top, r * 0.3, y - top);
      ctx.fillRect(x - r, top, r * 2, depth * 0.32);
      ellipse(x, top + depth * 0.16, r * 0.09, r * 0.09, '#73e8f5');
      break;
    case 'banner':
      ctx.fillStyle = '#7f6d51';
      ctx.fillRect(x - 1, top, 2, y - top);
      ctx.fillStyle = '#764057';
      ctx.fillRect(x, top, r, h * 0.4);
      break;
    case 'rock':
      face([[x - r, y], [x - r * 0.5, top + depth * 0.35], [x + r * 0.25, top], [x + r, y - depth * 0.25]], '#65716d');
      break;
  }
}

function drawArtAndZones(screen, scale) {
  const painted = rules().terrain === 'city' && cityArt.naturalWidth;
  const objects = Object.entries(active().objects).sort((a, b) => coordinates(a[1])[1] - coordinates(b[1])[1]);
  for (const [id, value] of objects) {
    const style = objectStyle(id, value);
    if (outsideMap(style.position)) continue;
    const [x, y] = screen(style.position);
    const h = scale * clampMetric(style.height, 64) * clampMetric(style.scale, 8);
    const r = scale * clampMetric(style.radius, 64) * clampMetric(style.scale, 8);
    if (skinOf(id, style) === 'hub_portal' && gateArt.naturalWidth) {
      const height = h * (5.8 / 6);
      const width = r * (5.8 / 2.5) * (gateArt.naturalWidth / gateArt.naturalHeight);
      ctx.drawImage(gateArt, x - width / 2, y - height * 0.96, width, height);
    } else {
      const original = templates[mapId].objects[id];
      if (painted && Array.isArray(value) && original && distance(original, value) === 0) continue;
      drawProp(id, style, x, y, r, h);
    }
    if (mode === 'collision' && anchorId === id && !walker) {
      ctx.beginPath();
      ctx.ellipse(x, y, r, r * 0.66, 0, 0, Math.PI * 2);
      ctx.strokeStyle = '#90fff2';
      ctx.lineWidth = 2;
      ctx.stroke();
    }
  }
  if (mode !== 'collision' && !walker) return;
  zones().forEach((zone, i) => paintZone(worldZone(zone), screen, scale, i === zoneIndex, enabled(zone)));
  if (draftZone) paintZone(draftZone, screen, scale, false, true);
  if (walker) {
    const [x, y] = screen(walker.point);
    ctx.beginPath();
    ctx.ellipse(x, y, Math.max(scale * 0.36, 4), Math.max(scale * 0.238, 3), 0, 0, Math.PI * 2);
    ctx.fillStyle = '#a4f2ed';
    ctx.fill();
    ctx.strokeStyle = '#192532';
    ctx.lineWidth = 2;
    ctx.stroke();
  }
}

function penDistance(p, a, b) {
  const dx = b[0] - a[0], dy = b[1] - a[1];
  const length = dx * dx + dy * dy;
  const ratio = length ? Math.max(0, Math.min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / length)) : 0;
  return Math.hypot(p[0] - a[0] - dx * ratio, p[1] - a[1] - dy * ratio);
}

function covers(zone, point, padding) {
  let inside = false;
  const polygon = zone.type === 'polygon';
  for (let i = 0; i < zone.points.length; i++) {
    const a = zone.points[i];
    const b = zone.points[i + 1] ?? (polygon ? zone.points[0] : a);
    if (penDistance(point, a, b) < zone.radius + padding) return true;
    if (polygon && (a[1] > point[1]) !== (b[1] > point[1]) &&
        point[0] < a[0] + (b[0] - a[0]) * (point[1] - a[1]) / (b[1] - a[1])) inside = !inside;
  }
  return inside;
}

function clampPoint([x, y]) {
  const [w, h] = active().size;
  const radius = Math.max(1, Math.hypot(x / (w / 2 - 2), y / (h / 2 - 2)));
  return [x / radius, y / radius];
}

function isClear(point) {
  return !walker.solids.some(zone => covers(zone, point, 0.36));
}

function previewArrival(point) {
  if (isClear(point)) return point;
  for (let distance = 0.5; distance <= Math.max(...active().size); distance += Math.max(0.5, distance / 16)) {
    for (let i = 0; i < 48; i++) {
      const angle = i * Math.PI / 24;
      const candidate = clampPoint([point[0] + Math.cos(angle) * distance, point[1] + Math.sin(angle) * distance]);
      if (isClear(candidate)) return candidate;
    }
  }
  return point;
}

function toggleWalking() {
  if (drag) return;
  if (walker) stopWalking();
  else {
    walker = {solids: zones().filter(enabled).map(worldZone), point: null};
    const spawnId = Object.keys(templates[mapId].spawns)[0];
    walker.point = previewArrival(clampPoint(active().spawns[spawnId]));
    canvas.focus({preventScroll: true});
  }
  refresh();
}

function stopWalking() {
  walker = null;
}

function walkTo(target) {
  const start = walker.point;
  if (!isClear(start)) return;
  target = clampPoint(target);
  // Small steps keep the cursor-driven test from skipping thin walls.
  const steps = Math.ceil(distance(start, target) / 0.16);
  for (let i = 1; i <= steps; i++) {
    const point = start.map((v, axis) => v + (target[axis] - v) * i / steps);
    if (!isClear(point)) break;
    walker.point = point;
  }
  draw();
  const [x, y] = walker.point;
  status(tr('Player', 'اللاعب') + ' · ' + x.toFixed(2) + ', ' + y.toFixed(2));
}

function handleKey(event) {
  if (event.key === 'Escape') {
    if (drag) canvas.onpointercancel();
    else if (walker) toggleWalking();
    return;
  }
  if (!walker) return;
  const steps = {ArrowLeft: [-0.8, 0], ArrowRight: [0.8, 0], ArrowUp: [0, -0.8], ArrowDown: [0, 0.8]};
  const step = steps[event.key];
  if (!step) return;
  event.preventDefault();
  walkTo(walker.point.map((v, i) => v + step[i] * rules().speed));
}

function drawPoint(point) {
  return point.map(v => $('snap').checked ? Math.round(v) : roundUnit(v));
}

function beginBuilderDrag(event) {
  const p = cursor(event);
  const start = drawPoint(projection().world(p));
  if (event.button === 1 || event.button === 2 || (event.altKey && event.button === 0)) {
    drag = {kind: 'pan', id: event.pointerId, p, x: viewX, y: viewY};
  } else if (event.button !== 0) return false;
  else if (walker) {
    drag = {kind: 'walk', id: event.pointerId};
    walkTo(start);
  } else if (mode === 'gameplay') return true;
  else if (mode !== 'collision') return false;
  else if (tool === 'select') {
    const {screen, scale} = projection();
    const zone = zones()[zoneIndex];
    if (zone) {
      const world = worldZone(zone);
      const points = world.type === 'circle'
        ? [world.points[0], [world.points[0][0] + world.radius, world.points[0][1]]]
        : world.points;
      const handle = points.findIndex(pt => distance(screen(pt), p) <= 9);
      if (handle !== -1) drag = {kind: 'zone', id: event.pointerId, start, world, handle, before: snapshot()};
    }
    if (!drag) {
      const index = zones().findLastIndex(z => covers(worldZone(z), start, 7 / scale));
      selectZone(index);
      if (index < 0) return true;
      drag = {kind: 'zone', id: event.pointerId, start, world: worldZone(zones()[index]), handle: -1, before: snapshot()};
    }
    clearPublishTimer();
  } else {
    clearPublishTimer();
    drag = {kind: 'draw', id: event.pointerId, start, points: [start]};
  }
  canvas.focus({preventScroll: true});
  canvas.setPointerCapture(event.pointerId);
  return true;
}

function moveBuilderDrag(event, point) {
  const end = drawPoint(point);
  if (drag.kind === 'pan') {
    const p = cursor(event);
    viewX = drag.x + p[0] - drag.p[0];
    viewY = drag.y + p[1] - drag.p[1];
  } else if (drag.kind === 'walk') walkTo(end);
  else if (drag.kind === 'draw') {
    const {start, points} = drag;
    const radius = distance(start, end);
    if (tool === 'circle') draftZone = {type: 'circle', points: [start], radius};
    else if (tool === 'box') {
      draftZone = {type: 'polygon', points: [start, [end[0], start[1]], end, [start[0], end[1]]], radius: 0};
    } else if (tool === 'line') draftZone = {type: 'wall', points: [start, end], radius: wallWidth / 2};
    else {
      if (distance(points.at(-1), end) >= 3 / projection().scale) points.push(end);
      const closed = $('closed').checked && points.length >= 3;
      const path = points.length > 1 ? points : [start, end];
      draftZone = {type: closed ? 'polygon' : 'wall', points: path, radius: closed ? 0 : wallWidth / 2};
    }
  } else if (drag.kind === 'zone') {
    const {world, start, handle} = drag;
    const result = structuredClone(world);
    if (world.type === 'circle' && handle === 1) result.radius = Math.max(0.01, distance(world.points[0], end));
    else result.points = world.points.map((p, i) => handle === -1 || i === handle
      ? p.map((v, axis) => v + end[axis] - start[axis]) : p);
    zones()[zoneIndex] = localZone(result, world.objectId);
  } else return false;
  draw();
  return true;
}

function finishBuilderDrag(event) {
  const {kind, before, start} = drag;
  if (!kind) return false;
  const end = drawPoint(projection().world(cursor(event)));
  if (kind === 'draw' && (distance(start, end) > 0 || draftZone)) moveBuilderDrag(event, end);
  const draft = draftZone;
  draftZone = drag = null;
  if (kind === 'draw') {
    const usable = draft && (tool === 'circle' ? draft.radius >= 0.01 :
      tool === 'box' ? start[0] !== end[0] && start[1] !== end[1] :
      tool === 'line' ? distance(start, end) >= 0.01 :
      draft.points.length >= ($('closed').checked ? 3 : 2) && distance(draft.points[0], draft.points[1]) > 0);
    if (usable) appendZone(localZone(draft, anchorId));
    else {
      draw();
      schedulePublish();
    }
  } else if (kind === 'zone') commit(before);
  else schedulePublish();
  return true;
}
