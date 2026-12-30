'use strict';

const hudControls = {
  joystick: ['Move', 'حركة'], primary: ['Slash', 'ضربة'],
  dash: ['Dash', 'اندفاع'], storm: ['Storm', 'عاصفة'], domain: ['Domain', 'نطاق'],
  arise: ['Arise', 'انهض'], auto: ['Auto', 'تلقائي'], hp_potion: ['HP', 'صحة'], mp_potion: ['MP', 'مانا']
};

const hudThemes = {standard: ['Standard', 'عادي'], frost: ['Frost', 'جليد'], ember: ['Ember', 'جمر']};
const menuOrders = {
  standard: ['Gates first', 'البوابات أولًا'], progression: ['Character first', 'الشخصية أولًا'],
  trade: ['Forge first', 'الحدادة أولًا']
};

function validateHud(data) {
  if (!Object.hasOwn(hudThemes, data.hudTheme ?? 'standard') ||
      !Object.hasOwn(menuOrders, data.menuOrder ?? 'standard')) throw Error('HUD');
  const anchors = data.hudAnchors ?? {};
  if (typeof anchors !== 'object' || Array.isArray(anchors) ||
      typeof (data.largeActionLabels ?? false) !== 'boolean') throw Error('HUD');
  for (const [name, pair] of Object.entries(anchors)) {
    if (!Object.hasOwn(hudControls, name) || !Array.isArray(pair) || pair.length !== 2 ||
        pair.some(v => !Number.isFinite(v) || v < 0 || v > 1)) {
      throw Error(tr('Check HUD position · ', 'راجع موضع الزر · ') + name);
    }
  }
}

// Same landscape reference sizes and circle centers as HudLayout.resolve,
// without device insets. Anchors are relative to the available center area.
function hudPreview(width, height, data) {
  const margin = height * 0.018;
  const gap = Math.min(8, height * 0.012);
  const joystick = Math.min(168, height * 0.278) / 2;
  const primary = Math.min(112, height * 0.166) / 2;
  const secondary = Math.max(48, Math.min(60, height * 0.092)) / 2;
  const inner = Math.max(primary + secondary + gap, (secondary * 2 + gap) / (2 * Math.sin(Math.PI / 8)));
  const outer = Math.max(inner + secondary * 2 + gap, (secondary * 2 + gap) / (2 * Math.sin(Math.PI / 12)));
  const controls = [];
  function place(name, radius, x, y) {
    const inset = margin + radius;
    const point = data.hudAnchors?.[name];
    if (point) {
      x = inset + point[0] * (width - 2 * inset);
      y = inset + point[1] * (height - 2 * inset);
    }
    controls.push({name, x, y, radius, inset});
  }
  place('joystick', joystick, margin + joystick, height - margin - joystick - Math.min(26, height * 0.045));
  const right = width - margin - primary, bottom = height - margin - primary;
  place('primary', primary, right, bottom);
  const order = Object.keys(hudControls).slice(2);
  if (data.hudPreset === 'reversed') order.reverse();
  [180, 225, 270, 180, 210, 240, 270].forEach((angle, i) => {
    const distance = i < 3 ? inner : outer;
    const radians = angle * Math.PI / 180;
    place(order[i], secondary, right + Math.cos(radians) * distance, bottom + Math.sin(radians) * distance);
  });
  return controls;
}

function renderHudStudio(wrap) {
  const card = document.createElement('div');
  card.className = 'eng-card';
  card.innerHTML = `
    <div class="eng-card-head">
      <label>${tr('Button order', 'ترتيب الأزرار')}
        <select id="hud-preset">${engineOptions({standard: ['Standard', 'عادي'], reversed: ['Reversed', 'معكوس']}, engineData.hudPreset)}</select>
      </label>
      <label>${tr('Theme', 'السمة')}<select id="hud-theme">${engineOptions(hudThemes, engineData.hudTheme)}</select></label>
      <label>${tr('Quick menu', 'القائمة السريعة')}<select id="hud-menu">${engineOptions(menuOrders, engineData.menuOrder)}</select></label>
      <label>${tr('Preview', 'معاينة')}<select id="hud-screen"><option>844 × 390</option><option>1280 × 720</option></select></label>
      <label><input id="hud-large" type="checkbox" ${engineData.largeActionLabels ? 'checked' : ''}>${tr('Larger labels', 'عناوين أكبر')}</label>
      <button type="button" id="hud-reset">${tr('Reset positions', 'إعادة ضبط المواضع')}</button>
    </div>
    <p>${tr('Drag controls. Game build 16+ restores the default positions if a control covers another HUD element.',
      'اسحب الأزرار. يستخدم البناء 16 فأحدث المواضع الافتراضية عند تداخل عناصر الواجهة.')}</p>
    <canvas id="hud-stage" dir="ltr" style="width:100%;height:auto;touch-action:none"></canvas>
    <output id="hud-warning"></output>`;
  wrap.append(card);
  const canvas = $('hud-stage');
  const ctx = canvas.getContext('2d');
  const dragging = new Map();
  let controls;
  function draw() {
    const tablet = $('hud-screen').selectedIndex === 1;
    const width = canvas.width = tablet ? 1280 : 844;
    const height = canvas.height = tablet ? 720 : 390;
    controls = hudPreview(width, height, engineData);
    ctx.fillStyle = '#0b1220';
    ctx.fillRect(0, 0, width, height);
    const theme = engineData.hudTheme ?? 'standard';
    const panel = {standard: '#203048', frost: '#08273c', ember: '#331b19'}[theme];
    const accent = {standard: '#244b71', frost: '#166786', ember: '#914126'}[theme];
    ctx.fillStyle = panel;
    ctx.fillRect(width * 0.365, height - 48 - height * 0.018, width * 0.27, 48);
    ctx.fillRect(0, 0, width, height * 0.27);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.direction = arabic ? 'rtl' : 'ltr';
    const labels = {
      gates: tr('Gates', 'البوابات'), character: tr('Character', 'الشخصية'),
      forge: tr('Forge', 'الحدادة'), quests: tr('Quests', 'المهام'), shop: tr('Shop', 'المتجر')
    };
    const menu = {
      standard: Object.keys(labels),
      progression: ['character', 'quests', 'gates', 'forge', 'shop'],
      trade: ['forge', 'shop', 'character', 'quests', 'gates']
    }[engineData.menuOrder ?? 'standard'];
    ctx.fillStyle = '#fff';
    ctx.font = '15px sans-serif';
    ctx.fillText(menu.map(key => labels[key]).join(' · '), width / 2, height * 0.13, width * 0.9);
    const overflow = [];
    for (const control of controls) {
      const {x, y, name, radius} = control;
      const overlap = controls.some(c => c !== control && Math.hypot(c.x - x, c.y - y) < radius + c.radius);
      const action = name === 'primary' ? 'slash' : name === 'domain' ? 'monarchBurst' : name;
      const skill = engineData.skills[engineData.skillBindings?.[action]];
      const label = skill?.[arabic ? 'labelAr' : 'labelEn'] || tr(...hudControls[name]);
      ctx.beginPath();
      ctx.arc(x, y, radius, 0, Math.PI * 2);
      ctx.fillStyle = overlap ? '#9b343a' : engineData.hudAnchors?.[name] ? '#096e6b' : accent;
      ctx.fill();
      ctx.fillStyle = '#fff';
      ctx.font = (engineData.largeActionLabels ? 15 : 12) + 'px sans-serif';
      ctx.fillText(label, x, y, radius * 1.8);
      if (overlap || ctx.measureText(label).width > radius * 1.8) overflow.push(label);
    }
    $('hud-warning').textContent = overflow.length
      ? tr('Check spacing or label length · ', 'راجع المسافات أو طول العناوين · ') + overflow.join(' · ') : '';
  }
  function pointer(event) {
    const rect = canvas.getBoundingClientRect();
    return [(event.clientX - rect.left) * canvas.width / rect.width,
      (event.clientY - rect.top) * canvas.height / rect.height];
  }
  canvas.onpointerdown = event => {
    const [x, y] = pointer(event);
    const selected = controls.find(c => Math.hypot(c.x - x, c.y - y) <= c.radius);
    if (!selected || [...dragging.values()].some(c => c.name === selected.name)) return;
    canvas.setPointerCapture(event.pointerId);
    dragging.set(event.pointerId, {...selected, dx: x - selected.x, dy: y - selected.y});
  };
  canvas.onpointermove = event => {
    const selected = dragging.get(event.pointerId);
    if (!selected) return;
    const [x, y] = pointer(event);
    const {inset, name, dx, dy} = selected;
    const fraction = (v, length) =>
      Number(Math.max(0, Math.min(1, (v - inset) / (length - 2 * inset))).toFixed(5));
    engineData.hudAnchors ??= {};
    engineData.hudAnchors[name] = [fraction(x - dx, canvas.width), fraction(y - dy, canvas.height)];
    queueStudioSave('engine');
    draw();
  };
  canvas.onlostpointercapture = event => dragging.delete(event.pointerId);
  $('hud-screen').onchange = draw;
  $('hud-theme').onchange = event => { engineData.hudTheme = event.target.value; draw(); };
  $('hud-menu').onchange = event => { engineData.menuOrder = event.target.value; draw(); };
  $('hud-preset').onchange = event => { engineData.hudPreset = event.target.value; draw(); };
  $('hud-large').onchange = event => { engineData.largeActionLabels = event.target.checked; draw(); };
  $('hud-reset').onclick = () => { delete engineData.hudAnchors; draw(); };
  draw();
}
