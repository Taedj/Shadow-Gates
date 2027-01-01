'use strict';

// The builder shares the editor's map, history and publication pipeline.
let mode = 'scene';
let tool = 'select';
let zoneIndex = -1;
let draftZone = null;
let chainPoints = null; // continuous multi-node line tool state
let chainCursor = null;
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
  city_main_north_gate: 'north_exit',
  city_main_gate_portal: 'hub_portal',
  city_main_plaza_fountain: 'stone_fountain',
  city_main_guild_hall: 'guild_hall_main',
  city_main_guild_hall_wing: 'guild_hall_wing',
  wilderness_north_south_gate: 'south_exit',
  wilderness_north_old_tree: 'gnarled_oak',
  wilderness_north_standing_stone: 'standing_stone',
  wilderness_north_pine_tree: 'pine',
  wilderness_north_boulder: 'ashen_boulder',
  wilderness_north_trail_marker: 'wooden_signpost',
  wilderness_north_lookout_rock: 'cliff_outlook'
};
const skinOf = (id, style) => style.skin ??
  (styleDefaults[id]?.[0] === style.kind ? defaultSkins[id] : '') ?? '';
const clampMetric = (n, max) => Math.max(0.1, Math.min(max, n));
const ruleIds = ['combat', 'speed', 'doorRadius', 'discoveryRadius', 'terrain', 'weather', 'weatherDensity'];
function rules() {
  const city = mapId === 'city_main';
  return {speed: Number($('speed').placeholder), doorRadius: 2, discoveryRadius: 5, combat: !city,
    terrain: city ? 'city' : 'grass',
    weather: city ? 'mana_motes' : 'spores',
    weatherDensity: 0.6,
    ...active().rules};
}

const terrainColors = {mud: '#6b4528', ice: '#5abdd8', grass: '#4d9952'};
const shapeFields = ['type', 'points', 'radius', 'radiusY', 'fill', 'side'];

function sharedShapes(data) {
  return Object.values(data).flatMap(map => map.solids ?? []).filter(zone => zone.templateId);
}

function shapeSignature(zone) {
  return JSON.stringify([zone.type, zone.points, zone.radius, zone.radiusY, zone.fill ?? true, zone.side ?? 'interior']);
}

function validSharedShapes(data) {
  const definitions = new Map();
  for (const map of Object.values(data)) {
    const attached = new Set();
    for (const zone of map.solids ?? []) {
      const id = zone.templateId;
      if (id == null) continue;
      const key = zone.objectId + '/' + id;
      const signature = shapeSignature(zone);
      if (!zone.objectId || (zone.role ?? 'solid') !== 'solid' || typeof id !== 'string' ||
          !/^[a-z0-9_]{1,80}$/.test(id) || attached.has(key) ||
          (definitions.has(id) && definitions.get(id) !== signature)) return false;
      attached.add(key);
      definitions.set(id, signature);
    }
  }
  return true;
}

// Each placement stores its own local geometry for legacy readers. A single
// editing transaction changes all linked copies, including those on other maps.
function syncSharedShape(before) {
  if (mode !== 'collision' || before.mapId !== mapId || before.zoneIndex !== zoneIndex) return;
  const zone = zones()[zoneIndex];
  const previous = before.maps[mapId]?.solids?.[zoneIndex];
  if (!zone?.templateId || previous?.templateId !== zone.templateId ||
      previous.objectId !== zone.objectId || shapeSignature(previous) === shapeSignature(zone)) return;
  for (const target of sharedShapes(maps)) {
    if (target === zone || target.templateId !== zone.templateId) continue;
    for (const field of shapeFields) {
      if (Object.hasOwn(zone, field)) target[field] = structuredClone(zone[field]);
      else delete target[field];
    }
  }
}

function refreshSharedShapes() {
  const menu = $('shared-hitbox');
  menu.replaceChildren(new Option(tr('Choose a shape…', 'اختر شكلاً…'), ''));
  const used = new Set(zones().filter(z => z.objectId === selected).map(z => z.templateId));
  for (const zone of sharedShapes(maps)) {
    if (used.has(zone.templateId)) continue;
    menu.add(new Option((zone.name || zone.objectId) + ' · ' + zone.templateId.slice(-6), zone.templateId));
    used.add(zone.templateId);
  }
  menu.value = '';
  $('shared-hitbox-wrap').hidden = menu.options.length <= 1;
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
      } else if (id === 'weather') {
        if (!['none', 'mana_motes', 'snow', 'embers', 'spores', 'crimson_ash'].includes(value)) return false;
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
    if (zone.role === 'terrain' && (!Object.hasOwn(terrainColors, zone.surface) ||
        zone.type === 'wall' || zone.fill === false || zone.side === 'exterior')) return false;
    if (zone.type === 'circle' || zone.type === 'ellipse') {
      return zone.points.length === 1 && zone.radius > 0 &&
        (zone.radiusY === undefined || (Number.isFinite(zone.radiusY) && zone.radiusY > 0 && zone.radiusY <= 65536));
    }
    if (zone.type === 'wall') return zone.points.length >= 2 && zone.radius > 0;
    return zone.type === 'polygon' && zone.points.length >= 3 && zone.radius >= 0;
  });
}

// Attached vertices use object-local ground units. Scaling and moving a prop
// therefore moves its collision without rewriting the original drawing.
function anchorTransform(id, map = active()) {
  if (!id) return {position: [0, 0], scale: 1};
  const style = objectStyle(id, map.objects[id]);
  return {position: style.position, scale: clampMetric(style.scale, 8)};
}

function worldZone(zone, map = active()) {
  const {position, scale} = anchorTransform(zone.objectId, map);
  return {
    ...zone,
    radius: zone.radius * scale,
    ...(zone.radiusY !== undefined ? {radiusY: zone.radiusY * scale} : {}),
    points: zone.points.map(([x, y]) => [x * scale + position[0], y * scale + position[1]])
  };
}

function localZone(zone, id) {
  const {position, scale} = anchorTransform(id);
  const local = {
    ...zone,
    radius: roundUnit(zone.radius / scale),
    ...(zone.radiusY !== undefined ? {radiusY: roundUnit(zone.radiusY / scale)} : {}),
    points: zone.points.map(([x, y]) => [
      roundUnit((x - position[0]) / scale), roundUnit((y - position[1]) / scale)
    ])
  };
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
  $('skin').value = skinOf(selected, style) === option?.id ? option.id : '';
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
  $('travel-tools').hidden = mode !== 'scene' && mode !== 'gameplay';
  $('drawing-tools').hidden = mode !== 'collision' || !!walker;
  $('walk-hint').hidden = !walker;
  $('test-walk').textContent = walker ? tr('■ Stop', '■ إيقاف') : tr('▷ Test walk', '▷ تجربة المشي');
  $('test-walk').setAttribute('aria-pressed', !!walker);
  $('fit').textContent = Math.round(viewZoom * 100) + '%';
  if (typeof refreshStudio === 'function') refreshStudio();
  if (['assets', 'catalogs', 'prefabs', 'waves', 'quests'].includes(mode)) return;
  if (!$('travel-tools').hidden && typeof renderDoorLinker === 'function') renderDoorLinker();
  if (!$('travel-tools').hidden && typeof renderLandmarks === 'function') renderLandmarks();
  const config = rules();
  const speed = $('speed');
  speed.title = tr(speed.dataset.helpEn, speed.dataset.helpAr);
  for (const id of ruleIds) {
    if (id === 'combat') $(id).checked = config[id];
    else $(id).value = config[id];
  }
  if (mode === 'scene') refreshSharedShapes();
  if (mode !== 'collision') return;
  const labels = {
    circle: tr('Circle', 'دائرة'), ellipse: tr('Ellipse', 'شكل بيضاوي'),
    wall: tr('Wall', 'جدار'), polygon: tr('Area', 'منطقة')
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
  if (zone) {
    $('zone-name').value = zone.name ?? '';
    $('terrain-wrap').hidden = zone.role !== 'terrain';
    $('zone-surface').value = zone.surface ?? 'mud';
    $('zone-side').disabled = $('zone-fill').disabled = zone.role === 'terrain';
    $('zone-toggle-closed').disabled = zone.role === 'terrain';
    $('hitbox-links').hidden = !zone.objectId || (zone.role ?? 'solid') !== 'solid';
    $('share-hitbox').textContent = zone.templateId
      ? tr('Detach this copy', 'فصل هذه النسخة') : tr('Share hitbox', 'مشاركة التصادم');
    $('hitbox-help').textContent = zone.templateId
      ? tr('Shape edits affect all linked objects · ', 'تعديل الشكل يؤثر في كل العناصر المرتبطة · ') +
        sharedShapes(maps).filter(z => z.templateId === zone.templateId).length
      : tr('Reuse under Scene → object → Attach shared hitbox.', 'أعد استخدامه من المشهد ← العنصر ← إرفاق منطقة تصادم مشتركة.');
    $('zone-role').value = zone.role ?? 'solid';
    $('zone-gameplay-wrap').hidden = !['no_combat', 'trigger', 'spawn_zone'].includes(zone.role);
    $('zone-gameplay').checked = zone.gameplay === true;
    $('zone-fill').value = zone.fill === false ? 'false' : 'true';
    $('zone-side').value = zone.side === 'exterior' ? 'exterior' : 'interior';
    $('zone-locked').checked = !!zone.locked;
    const isRadial = zone.type === 'circle' || zone.type === 'ellipse';
    $('zone-ellipse-wrap').hidden = !isRadial;
    if (isRadial) {
      const wz = worldZone(zone);
      $('zone-rx').value = roundUnit(wz.radius);
      $('zone-ry').value = roundUnit(wz.radiusY ?? wz.radius);
    }
    $('zone-toggle-closed').hidden = zone.type !== 'wall' && zone.type !== 'polygon';
    $('zone-simplify').hidden = zone.type !== 'wall' && zone.type !== 'polygon';
  }
  const kb = (new Blob([JSON.stringify({schemaVersion: 4, revision, maps})]).size / 1024).toFixed(1);
  $('zone-budget').textContent = tr(`JSON size: ${kb} / 64 KB`, `حجم الملف: ${kb} / 64 KB`);
  $('solid').checked = zone?.enabled !== false;
  $('closed-wrap').hidden = tool !== 'pen';
  const showWidth = zone
    ? (zone.type === 'wall' || (zone.type === 'polygon' && zone.fill === false))
    : (tool === 'line' || (tool === 'pen' && !$('closed').checked));
  $('width-wrap').hidden = !showWidth;
  if (showWidth) $('zone-size').value = zone ? roundUnit(worldZone(zone).radius * 2) : wallWidth;
  const help = {
    select: tr('Drag shape or handles. Click + midpoint to add node; Alt-click node to delete.', 'اسحب الشكل أو النقاط. اضغط + لإضافة عقدة أو Alt+نقر لحذفها.'),
    circle: tr('Drag center to rim, then stretch any of the 8 handles to shape an ellipse.', 'اسحب من المركز ثم عدّل المقابض الـ 8 لتشكيل دائرة أو بيضاوي.'),
    box: tr('Drag between opposite corners.', 'اسحب بين زاويتين متقابلتين.'),
    line: tr('Click nodes continuously. Click first node to close, Enter to finish, Backspace to undo node.', 'انقر لإضافة عقد متصلة. انقر الأولى للإغلاق، Enter للإنهاء، Backspace للتراجع.'),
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
  $('share-hitbox').onclick = () => {
    const zone = zones()[zoneIndex];
    if (!zone?.objectId || (zone.role ?? 'solid') !== 'solid') return;
    const before = snapshot();
    if (zone.templateId) delete zone.templateId;
    else zone.templateId = 'shape_' + crypto.randomUUID().replaceAll('-', '');
    commit(before);
  };
  $('shared-hitbox').onchange = event => {
    const source = sharedShapes(maps).find(z => z.templateId === event.target.value);
    if (!source || group() !== 'objects' ||
        zones().some(z => z.objectId === selected && z.templateId === source.templateId)) return;
    const copy = {objectId: selected, templateId: source.templateId, name: source.name ?? ''};
    for (const key of shapeFields) if (Object.hasOwn(source, key)) copy[key] = structuredClone(source[key]);
    appendZone(copy);
  };
  $('zone-surface').onchange = event => {
    const zone = zones()[zoneIndex];
    if (zone?.role !== 'terrain') return;
    const before = snapshot();
    zone.surface = event.target.value;
    commit(before);
  };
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
      delete zones()[zoneIndex].templateId;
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
    zone.radius = value / 2 / anchorTransform(zone.objectId).scale;
    commit(before);
  };
  $('solid').onchange = () => {
    const before = snapshot();
    zones()[zoneIndex].enabled = $('solid').checked;
    commit(before);
  };
  $('zone-gameplay').onchange = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    if ($('zone-gameplay').checked) zone.gameplay = true;
    else delete zone.gameplay;
    commit(before);
  };
  $('zone-name').onchange = () => {
    if (!zones()[zoneIndex]) return;
    const before = snapshot();
    zones()[zoneIndex].name = $('zone-name').value.trim();
    commit(before);
  };
  $('zone-role').onchange = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    if ($('zone-role').value === 'terrain' && zone.type === 'wall') {
      $('zone-role').value = zone.role ?? 'solid';
      return status(tr('Close the outline before painting terrain.', 'أغلق الشكل قبل رسم التضاريس.'), true);
    }
    zone.role = $('zone-role').value;
    if (zone.role !== 'solid') delete zone.templateId;
    if (zone.role === 'terrain') {
      zone.surface ??= 'mud';
      zone.fill = true;
      zone.side = 'interior';
    } else delete zone.surface;
    delete zone.gameplay;
    if (zone.role === 'boundary') zone.side = 'exterior';
    commit(before);
  };
  $('zone-fill').onchange = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    zone.fill = $('zone-fill').value === 'true';
    if (!zone.fill && zone.type === 'polygon' && zone.radius === 0) zone.radius = 0.3;
    commit(before);
  };
  $('zone-side').onchange = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    zone.side = $('zone-side').value;
    commit(before);
  };
  $('zone-locked').onchange = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    zone.locked = $('zone-locked').checked;
    commit(before);
  };
  $('zone-rx').onchange = () => {
    const zone = zones()[zoneIndex];
    const v = $('zone-rx').valueAsNumber;
    if (!zone || !Number.isFinite(v) || v < 0.01) return refresh();
    const before = snapshot();
    const s = anchorTransform(zone.objectId).scale;
    zone.radius = v / s;
    commit(before);
  };
  $('zone-ry').onchange = () => {
    const zone = zones()[zoneIndex];
    const v = $('zone-ry').valueAsNumber;
    if (!zone || !Number.isFinite(v) || v < 0.1) return refresh();
    const before = snapshot();
    const s = anchorTransform(zone.objectId).scale;
    zone.type = 'ellipse';
    zone.radiusY = roundUnit(v / s);
    commit(before);
  };
  $('zone-toggle-closed').onclick = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    if (zone.type === 'wall' && zone.points.length >= 3) {
      zone.type = 'polygon';
      zone.fill = true;
    } else if (zone.type === 'polygon') {
      zone.type = 'wall';
      if (zone.radius <= 0) zone.radius = wallWidth / 2;
    }
    commit(before);
  };
  $('zone-duplicate').onclick = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const copy = structuredClone(zone);
    delete copy.templateId;
    if (!copy.objectId) copy.points = copy.points.map(([x, y]) => [roundUnit(x + 2), roundUnit(y + 2)]);
    copy.name = (copy.name || 'Zone') + ' copy';
    copy.locked = false;
    appendZone(copy);
  };
  $('zone-flip-h').onclick = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    const cx = zone.points.reduce((a, p) => a + p[0], 0) / zone.points.length;
    zone.points = zone.points.map(([x, y]) => [roundUnit(cx - (x - cx)), y]);
    commit(before);
  };
  $('zone-flip-v').onclick = () => {
    const zone = zones()[zoneIndex];
    if (!zone) return;
    const before = snapshot();
    const cy = zone.points.reduce((a, p) => a + p[1], 0) / zone.points.length;
    zone.points = zone.points.map(([x, y]) => [x, roundUnit(cy - (y - cy))]);
    commit(before);
  };
  $('zone-simplify').onclick = () => {
    const zone = zones()[zoneIndex];
    if (!zone || zone.points.length <= 3) return;
    const before = snapshot();
    zone.points = simplifyPoints(zone.points, 0.35);
    commit(before);
  };
  $('autofit-city').onclick = () => {
    const [w, h] = active().size;
    appendZone({
      type: 'ellipse',
      name: mapId === 'city_main' ? 'City Island Edge' : 'Wilderness Edge',
      role: 'boundary',
      fill: false,
      side: 'exterior',
      points: [[0, 0]],
      radius: roundUnit(w * 0.46),
      radiusY: roundUnit(h * 0.44),
      enabled: true
    });
  };
  canvas.ondblclick = () => {
    if (chainPoints && chainPoints.length >= 2) finishChain(false);
  };
  canvas.addEventListener('pointermove', event => {
    if (!chainPoints || drag) return;
    chainCursor = drawPoint(projection().world(cursor(event)));
    draw();
  });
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
      else config[id] = input.type === 'number' ? input.valueAsNumber : input.value;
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
  numericFields.push('speed', 'doorRadius', 'discoveryRadius', 'zone-size', 'zone-rx', 'zone-ry', 'weatherDensity');
}

const studioImgCache = new Map();

function resolveSceneImage(slotId, fallbackImg) {
  const url = studioImageUrl(slotId);
  if (!url) return fallbackImg && fallbackImg.naturalWidth ? fallbackImg : null;
  let rec = studioImgCache.get(slotId);
  if (!rec || rec.url !== url) {
    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.onload = () => { if (typeof draw === 'function') draw(); };
    img.src = url;
    rec = {url, img};
    studioImgCache.set(slotId, rec);
  }
  return rec.img.naturalWidth ? rec.img : (fallbackImg && fallbackImg.naturalWidth ? fallbackImg : null);
}

function clampAssetTransform(value, fallback, min, max) {
  const n = Number(value);
  return Number.isFinite(n) ? Math.max(min, Math.min(max, n)) : fallback;
}

// Read live manifest anchor/scale the same way Android's WorldArtAssets does.
function assetTransformFor(slotId, defaultAnchorY) {
  const entry = typeof assetManifest !== 'undefined' ? assetManifest?.assets?.[slotId] : null;
  const staged = typeof pendingUploads !== 'undefined' && pendingUploads.has(slotId);
  if (!entry) {
    // A freshly staged upload will be published with the manifest's 0.85
    // default anchor unless the inspector has already authored a transform.
    return {scale: 1, anchorX: 0.5, anchorY: staged ? 0.85 : defaultAnchorY};
  }
  return {
    scale: clampAssetTransform(entry.scale, 1, 0.1, 4),
    anchorX: clampAssetTransform(entry.anchorX, 0.5, 0, 1),
    anchorY: clampAssetTransform(entry.anchorY ?? 0.85, 0.85, 0, 1),
  };
}

function sceneBackground() {
  const slot = 'world.' + mapId + '.bg';
  const background = resolveSceneImage(slot, mapId === 'city_main' ? cityArt : null);
  if (background || rules().terrain !== 'city' || mapId === 'city_main') return background;
  return resolveSceneImage('world.city_main.bg', cityArt);
}

function drawCity(left, top, width, height) {
  const img = sceneBackground();
  if (!img) return false;
  if (rules().terrain === 'city') {
    ctx.drawImage(img, left - width * 0.04, top - height * 0.14, width * 1.08, height * 1.38);
  } else {
    ctx.drawImage(img, left - width * 0.04, top - height * 0.10, width * 1.08, height * 1.26);
  }
  return true;
}

function simplifyPoints(pts, eps) {
  if (pts.length <= 3) return pts;
  const first = pts[0], last = pts.at(-1);
  let maxDist = 0, index = 0;
  for (let i = 1; i < pts.length - 1; i++) {
    const d = penDistance(pts[i], first, last);
    if (d > maxDist) { maxDist = d; index = i; }
  }
  if (maxDist > eps) {
    const left = simplifyPoints(pts.slice(0, index + 1), eps);
    const right = simplifyPoints(pts.slice(index), eps);
    return [...left.slice(0, -1), ...right];
  }
  return [first, last];
}

function radialHandles(zone) {
  const [cx, cy] = zone.points[0];
  const rx = zone.radius;
  const ry = zone.type === 'ellipse' && zone.radiusY ? zone.radiusY : rx;
  const d = 0.7071;
  return [
    [cx, cy],                  // 0: center move
    [cx + rx, cy],             // 1: E (rx)
    [cx - rx, cy],             // 2: W (rx)
    [cx, cy - ry],             // 3: N (ry)
    [cx, cy + ry],             // 4: S (ry)
    [cx + rx * d, cy - ry * d],// 5: NE (scale)
    [cx - rx * d, cy - ry * d],// 6: NW (scale)
    [cx + rx * d, cy + ry * d],// 7: SE (scale)
    [cx - rx * d, cy + ry * d] // 8: SW (scale)
  ];
}

function midpointHandles(zone) {
  if (zone.type !== 'wall' && zone.type !== 'polygon') return [];
  const out = [];
  const count = zone.type === 'polygon' ? zone.points.length : zone.points.length - 1;
  for (let i = 0; i < count; i++) {
    const a = zone.points[i];
    const b = zone.points[(i + 1) % zone.points.length];
    out.push([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]);
  }
  return out;
}

function finishChain(closed) {
  if (!chainPoints) return;
  const pts = chainPoints;
  chainPoints = null;
  chainCursor = null;
  if (closed && pts.length >= 3) {
    appendZone(localZone({type: 'polygon', points: pts, radius: 0, fill: true, side: 'interior'}, anchorId));
  } else if (pts.length >= 2) {
    appendZone(localZone({type: 'wall', points: pts, radius: wallWidth / 2}, anchorId));
  } else {
    draw();
  }
}

function paintZone(zone, screen, scale, selected, active, terrainOnly = false) {
  const [x, y] = screen(zone.points[0]);
  const isRadial = zone.type === 'circle' || zone.type === 'ellipse';
  const rx = zone.radius;
  const ry = zone.type === 'ellipse' && zone.radiusY ? zone.radiusY : rx;
  const isExterior = zone.side === 'exterior';
  const isHollow = zone.fill === false;
  const roleColor = zone.role === 'terrain' ? terrainColors[zone.surface]
    : zone.role === 'boundary' || isExterior ? '#38bdf8'
    : zone.role === 'no_combat' ? '#4ade80'
    : zone.role === 'trigger' ? '#c084fc'
    : zone.role === 'spawn_zone' ? '#facc15'
    : zone.role === 'occlusion' ? '#22d3ee'
    : '#ff946d';

  ctx.save();
  // Draw the outline in ground units, like Android.
  ctx.translate(x, y);
  ctx.scale(scale, scale * 0.66);
  ctx.beginPath();
  if (isRadial) {
    ctx.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2);
  } else {
    ctx.moveTo(0, 0);
    const [px, py] = zone.points[0];
    for (const [qx, qy] of zone.points.slice(1)) ctx.lineTo(qx - px, qy - py);
    if (zone.type === 'polygon') ctx.closePath();
  }
  if (terrainOnly) {
    ctx.fillStyle = roleColor + '80';
    ctx.fill('evenodd');
    ctx.restore();
    return;
  }
  ctx.strokeStyle = selected ? '#ffe0a6' : active ? roleColor : '#a5b5c5';
  ctx.fillStyle = active ? (isExterior ? '#38bdf818' : roleColor + '42') : '#94a5bb22';
  ctx.lineWidth = (isExterior ? 2.4 : 1.7) / scale;
  if (isExterior) ctx.setLineDash([0.8, 0.5]);
  if (zone.type === 'wall' || isHollow) {
    const stroke = ctx.strokeStyle;
    ctx.lineCap = ctx.lineJoin = 'round';
    if (zone.type === 'wall') {
      ctx.lineWidth = zone.radius * 2 + 2 / scale;
      ctx.stroke();
      ctx.strokeStyle = active ? '#703e39' : '#3b4654';
      ctx.lineWidth = zone.radius * 2;
      ctx.stroke();
      ctx.strokeStyle = stroke;
    } else {
      ctx.lineWidth = Math.max(2 / scale, (zone.radius || 0.25) * 2);
      ctx.stroke();
    }
  } else {
    ctx.fill('evenodd');
    ctx.stroke();
  }
  ctx.restore();
  if (!selected || walker) return;

  // Draw midpoint + insert handles on walls & polygons.
  if (!isRadial) {
    const mids = midpointHandles(zone);
    ctx.fillStyle = '#38bdf8';
    for (const m of mids) {
      const [mx, my] = screen(m);
      ctx.beginPath();
      ctx.arc(mx, my, 4.5, 0, Math.PI * 2);
      ctx.fill();
    }
  }
  const handles = isRadial ? radialHandles(zone) : zone.points;
  for (let i = 0; i < handles.length; i++) {
    const [hx, hy] = screen(handles[i]);
    ctx.fillStyle = isRadial && i === 0 ? '#38bdf8' : '#ffe0a6';
    ctx.fillRect(hx - 4, hy - 4, 8, 8);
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
      if (skin === 'hub_portal') {
        const height = h * (4.6 / 6);
        ellipse(x, y - height * 0.48, r * (2.1 / 2.5), height / 2, '#581c87');
        break;
      }
      ctx.fillStyle = '#737c8c';
      ctx.fillRect(x - r, top, r * 0.3, y - top);
      ctx.fillRect(x + r * 0.7, top, r * 0.3, y - top);
      ctx.fillRect(x - r, top, r * 2, depth * 0.32);
      ellipse(x, top + depth * 0.16, r * 0.135, r * 0.135, '#0a2331');
      ellipse(x, top + depth * 0.16, r * 0.078, r * 0.078, '#73e8f5');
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

function shortPropId(regionId, id) {
  return id.startsWith(regionId + '_') ? id.slice(regionId.length + 1) : id;
}

function propSlots(regionId, id, style) {
  const skin = skinOf(id, style);
  if (skin === 'hub_portal') return ['prop.hub_portal'];
  const shortId = shortPropId(regionId, id);
  return [
    'prop.' + id,
    ...(shortId !== id ? ['prop.' + shortId] : []),
    ...(skin ? ['prop.' + skin] : []),
    ...(skin === 'stone_fountain' || shortId === 'plaza_fountain' ? ['prop.fountain'] : []),
    'prop.' + style.kind.toLowerCase(),
  ];
}

function drawPropImage(img, slot, portal, r, h) {
  const tf = img === gateArt
    ? {scale: 1, anchorX: 0.5, anchorY: 0.96}
    : assetTransformFor(slot, portal ? 0.96 : 0.9);
  // Android paints the first frame for static props with legacy sheet metadata.
  const sheet = portal ? null : assetManifest.assets[slot]?.spriteSheet;
  const frameWidth = img.naturalWidth / (sheet?.columns ?? 1);
  const frameHeight = img.naturalHeight / (sheet?.rows ?? 1);
  const height = h * (portal ? 5.8 / 6 : 1.1) * tf.scale;
  const width = (portal ? r * (5.8 / 2.5) * tf.scale : height) * frameWidth / frameHeight;
  const dest = [-width * tf.anchorX, -height * tf.anchorY, width, height];
  if (sheet) ctx.drawImage(img, 0, 0, frameWidth, frameHeight, ...dest);
  else ctx.drawImage(img, ...dest);
}

// Keep in step with IsoProjection.propOrientation. The anchor is the origin.
function propOrientation(style) {
  const radians = Math.PI / 180;
  const x = (style.rotationX ?? 0) * radians;
  const y = (style.rotationY ?? 0) * radians;
  const z = (style.rotation ?? 0) * radians;
  const sinX = Math.sin(x), cosX = Math.cos(x);
  const sinY = Math.sin(y), cosY = Math.cos(y);
  const sinZ = Math.sin(z), cosZ = Math.cos(z);
  const depth = 0.66 / 0.9;
  const projectedX = -depth * sinY;
  const projectedY = cosX + depth * cosY * sinX;
  const shear = sinY * sinX;
  return [cosZ * cosY - sinZ * projectedX, sinZ * cosY + cosZ * projectedX,
    cosZ * shear - sinZ * projectedY, sinZ * shear + cosZ * projectedY, 0, 0];
}

function drawArtAndZones(screen, scale, painted = !!sceneBackground()) {
  for (const zone of zones()) {
    if (zone.role === 'terrain' && enabled(zone)) paintZone(worldZone(zone), screen, scale, false, true, true);
  }
  const paintedCity = painted && rules().terrain === 'city';
  const objects = Object.entries(active().objects).sort(([a, left], [b, right]) =>
    coordinates(left)[1] - coordinates(right)[1] || (a < b ? -1 : a > b ? 1 : 0));
  const source = $('scene-art-source');
  source.hidden = true;
  for (const [id, value] of objects) {
    const style = objectStyle(id, value);
    if (outsideMap(style.position)) continue;
    const [x, y] = screen(style.position);
    const h = scale * clampMetric(style.height, 64) * clampMetric(style.scale, 8);
    const r = scale * clampMetric(style.radius, 64) * clampMetric(style.scale, 8);
    const portal = skinOf(id, style) === 'hub_portal';
    let img, slot;
    for (slot of propSlots(mapId, id, style)) {
      img = resolveSceneImage(slot, slot === 'prop.hub_portal' ? gateArt : null);
      if (img) break;
    }
    const original = templates[mapId]?.objects?.[id];
    const baked = !img && !portal && paintedCity && Array.isArray(value) && original && distance(original, value) === 0;
    if (mode === 'scene' && id === selected) {
      source.hidden = false;
      source.textContent = img ? tr('Showing ', 'الصورة المعروضة ') + slot
        : baked ? tr('Part of the city background', 'جزء من خلفية المدينة')
        : tr('Generated shape · approximate preview', 'شكل مولّد · معاينة تقريبية');
    }
    if (!baked) {
      ctx.save();
      ctx.translate(x, y);
      if (!portal) {
        ctx.fillStyle = '#08091266';
        ctx.beginPath();
        ctx.ellipse(0, 0, r, r * 0.66 * 0.625, 0, 0, 2 * Math.PI);
        ctx.fill();
      }
      if (style.rotationX || style.rotationY || style.rotation) ctx.transform(...propOrientation(style));
      if (img) drawPropImage(img, slot, portal, r, h);
      else drawProp(id, style, 0, 0, r, h);
      ctx.restore();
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
  if (chainPoints && chainPoints.length > 0) {
    const preview = chainCursor ? [...chainPoints, chainCursor] : chainPoints;
    ctx.save();
    ctx.strokeStyle = '#a3f4e6';
    ctx.lineWidth = 2;
    ctx.setLineDash([6, 4]);
    ctx.beginPath();
    preview.forEach((pt, idx) => {
      const [sx, sy] = screen(pt);
      if (idx === 0) ctx.moveTo(sx, sy);
      else ctx.lineTo(sx, sy);
    });
    ctx.stroke();
    ctx.restore();
    chainPoints.forEach((pt, idx) => {
      const [sx, sy] = screen(pt);
      ctx.fillStyle = idx === 0 ? '#38bdf8' : '#ffe0a6';
      ctx.beginPath();
      ctx.arc(sx, sy, idx === 0 ? 6 : 4, 0, Math.PI * 2);
      ctx.fill();
    });
  }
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
  if (zone.role && zone.role !== 'solid' && zone.role !== 'boundary') return false;
  if (zone.type === 'circle' || zone.type === 'ellipse') {
    const c = zone.points[0];
    const rx = Math.max(0.01, zone.radius);
    const ry = Math.max(0.01, zone.type === 'ellipse' && zone.radiusY ? zone.radiusY : rx);
    if (zone.side === 'exterior') {
      const erx = Math.max(0.01, rx - padding);
      const ery = Math.max(0.01, ry - padding);
      return ((point[0] - c[0]) / erx) ** 2 + ((point[1] - c[1]) / ery) ** 2 > 1;
    }
    if (zone.fill === false) {
      const ox = (point[0] - c[0]) / (rx + padding), oy = (point[1] - c[1]) / (ry + padding);
      const ix = (point[0] - c[0]) / Math.max(0.01, rx - padding), iy = (point[1] - c[1]) / Math.max(0.01, ry - padding);
      return (ox * ox + oy * oy <= 1) && (ix * ix + iy * iy >= 1);
    }
    return ((point[0] - c[0]) / (rx + padding)) ** 2 + ((point[1] - c[1]) / (ry + padding)) ** 2 < 1;
  }
  let inside = false;
  const polygon = zone.type === 'polygon';
  let minEdge = Infinity;
  for (let i = 0; i < zone.points.length; i++) {
    const a = zone.points[i];
    const b = zone.points[i + 1] ?? (polygon ? zone.points[0] : a);
    const d = penDistance(point, a, b);
    if (d < minEdge) minEdge = d;
    if (polygon && (a[1] > point[1]) !== (b[1] > point[1]) &&
        point[0] < a[0] + (b[0] - a[0]) * (point[1] - a[1]) / (b[1] - a[1])) inside = !inside;
  }
  const clearance = (zone.radius || 0) + padding;
  if (polygon && zone.side === 'exterior') return !inside || minEdge < clearance;
  if (polygon && zone.fill === false) return minEdge < clearance;
  return inside || minEdge < clearance;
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
    walker = {solids: zones().filter(enabled).map(zone => worldZone(zone)), point: null};
    const spawnId = Object.keys(templates[mapId]?.spawns ?? active().spawns)[0];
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
  const mask = walker.solids.findLast(z => z.role === 'terrain' &&
    covers({...z, role: 'solid', radius: z.type === 'polygon' ? 0 : z.radius}, [x, y], 0));
  const speed = rules().speed * ({mud: 0.55, ice: 1.35}[mask?.surface] ?? 1);
  status(tr('Player', 'اللاعب') + ' · ' + x.toFixed(2) + ', ' + y.toFixed(2) +
    ' · ×' + Math.max(0.1, Math.min(5, speed)).toFixed(2));
}

function handleKey(event) {
  if (event.key === 'Escape') {
    if (chainPoints) { chainPoints = chainCursor = null; draw(); }
    else if (drag) canvas.onpointercancel();
    else if (walker) toggleWalking();
    return;
  }
  if (chainPoints) {
    if (event.key === 'Enter') {
      event.preventDefault();
      finishChain(false);
    } else if (event.key === 'Backspace') {
      event.preventDefault();
      chainPoints.pop();
      if (!chainPoints.length) chainPoints = chainCursor = null;
      draw();
    }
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
  else if (tool === 'line') {
    // Continuous multi-node chain tool: click to append points, click P1 to close.
    const {screen} = projection();
    if (chainPoints && chainPoints.length >= 3 && distance(screen(chainPoints[0]), p) <= 12) {
      finishChain(true);
      return true;
    }
    chainPoints ??= [];
    chainPoints.push(start);
    chainCursor = start;
    draw();
    return true;
  } else if (tool === 'select') {
    const {screen, scale} = projection();
    const zone = zones()[zoneIndex];
    if (zone && !zone.locked) {
      const world = worldZone(zone);
      const isRadial = world.type === 'circle' || world.type === 'ellipse';
      // Check midpoint + handles first to insert a new node.
      if (!isRadial) {
        const mids = midpointHandles(world);
        const midIdx = mids.findIndex(pt => distance(screen(pt), p) <= 9);
        if (midIdx !== -1) {
          const before = snapshot();
          const inserted = structuredClone(world);
          inserted.points.splice(midIdx + 1, 0, mids[midIdx]);
          zones()[zoneIndex] = localZone(inserted, world.objectId);
          drag = {kind: 'zone', id: event.pointerId, start, world: inserted, handle: midIdx + 1, before};
          canvas.focus({preventScroll: true});
          canvas.setPointerCapture(event.pointerId);
          draw();
          return true;
        }
      }
      const points = isRadial ? radialHandles(world) : world.points;
      const handle = points.findIndex(pt => distance(screen(pt), p) <= 9);
      // Alt-click node on wall/polygon deletes it.
      if (handle !== -1 && !isRadial && event.altKey) {
        const minPts = world.type === 'polygon' ? 3 : 2;
        if (world.points.length > minPts) {
          const before = snapshot();
          world.points.splice(handle, 1);
          zones()[zoneIndex] = localZone(world, world.objectId);
          commit(before);
          return true;
        }
      }
      if (handle !== -1) drag = {kind: 'zone', id: event.pointerId, start, world, handle, before: snapshot()};
    }
    if (!drag) {
      const index = zones().findLastIndex(z => covers(worldZone(z), start, 7 / scale));
      selectZone(index);
      if (index < 0 || zones()[index]?.locked) return true;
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
    const isRadial = world.type === 'circle' || world.type === 'ellipse';
    if (isRadial && handle >= 1) {
      const [cx, cy] = world.points[0];
      const baseRx = world.radius;
      const baseRy = world.type === 'ellipse' && world.radiusY ? world.radiusY : baseRx;
      if (handle === 1 || handle === 2) {
        result.type = 'ellipse';
        result.radius = Math.max(0.1, Math.abs(end[0] - cx));
        result.radiusY = baseRy;
      } else if (handle === 3 || handle === 4) {
        result.type = 'ellipse';
        result.radius = baseRx;
        result.radiusY = Math.max(0.1, Math.abs(end[1] - cy));
      } else {
        const ratio = Math.max(0.1, distance([cx, cy], end) / Math.max(0.1, Math.hypot(baseRx, baseRy) * 0.7071));
        result.radius = Math.max(0.1, baseRx * ratio);
        if (result.type === 'ellipse') result.radiusY = Math.max(0.1, baseRy * ratio);
      }
    } else result.points = world.points.map((p, i) => handle === -1 || i === handle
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
