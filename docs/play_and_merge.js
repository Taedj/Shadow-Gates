'use strict';

// Shadow Gates Engine Studio:
// 1. Live Play-in-Browser Combat Simulator (uses engineData prefabs/skills/waves
//    and the loaded char.hunter.novice sprite sheet when available).
// 2. Interactive 3-Way Merge Conflict Resolver (mirrors Dart ContentMerge M1.3).

let simRaf = null;
let simState = null;

function simSkillCfg(id, fallback) {
  if (typeof engineData === 'undefined') return fallback;
  const slot = id === 'skill_domain' ? 'monarchBurst' : id.slice(6);
  const bound = engineData.skillBindings?.[slot] ?? id;
  return engineData.skills?.[bound] ?? fallback;
}

function openPlaySimulator() {
  const dlg = $('play-sim-dialog');
  if (!dlg) return;
  try {
    validateEngineDraft(engineData, undefined, selectedWaveGate);
  } catch (error) {
    studioMessage(error.message, true);
    return;
  }
  const canvas = $('play-sim-canvas');
  const enemies = [];
  const gateWaves = engineData.waves?.[selectedWaveGate]?.waves ?? [];
  const waveDef = gateWaves[0]?.enemies || [{id: 'goblin', count: 4}];
  let idx = 0;
  for (const row of waveDef) {
    const prefab = Object.hasOwn(engineData.prefabs, row.id) ? effectivePrefab(engineData.prefabs, row.id) : null;
    for (let i = 0; i < Math.min(row.count || 1, 6); i++) {
      const a = (idx++ / 6) * Math.PI * 2;
      enemies.push({
        id: row.id,
        x: 360 + Math.cos(a) * 165,
        y: 210 + Math.sin(a) * 105,
        hp: prefab?.baseHp ?? 60,
        maxHp: prefab?.baseHp ?? 60,
        dmg: prefab?.baseDmg ?? 11,
        r: Math.max(14, (prefab?.hitboxRadius ?? 0.42) * 34),
        flash: 0
      });
    }
  }
  const hunterImg = new Image();
  const entry = typeof assetManifest !== 'undefined' ? assetManifest.assets['char.hunter.novice'] : null;
  const src = studioImageUrl('char.hunter.novice');
  if (src) hunterImg.src = src;
  simState = {
    px: 360, py: 210, fx: 1, fy: 0, hp: 120, maxHp: 120,
    cds: {slash: 0, dash: 0, storm: 0, domain: 0},
    dashT: 0, slashT: 0, domainT: 0, proj: [], texts: [],
    keys: new Set(), enemies, img: hunterImg, sheet: entry?.spriteSheet ?? null,
    transform: assetTransformFor('char.hunter.novice', 0.85),
    action: '', actionStart: 0, actionDuration: 0, moving: false,
    t: 0, last: performance.now()
  };

  const onKeyDown = e => {
    const k = e.key.toLowerCase();
    simState?.keys.add(k);
    if (k === ' ' || k === '1') { e.preventDefault(); simCast('slash'); }
    else if (k === 'shift') simCast('dash');
    else if (k === '2') simCast('storm');
    else if (k === '3') simCast('domain');
  };
  const onKeyUp = e => simState?.keys.delete(e.key.toLowerCase());
  window.addEventListener('keydown', onKeyDown);
  window.addEventListener('keyup', onKeyUp);
  dlg.onclose = () => {
    if (simRaf) cancelAnimationFrame(simRaf);
    simRaf = null;
    window.removeEventListener('keydown', onKeyDown);
    window.removeEventListener('keyup', onKeyUp);
    simState = null;
  };
  dlg.showModal();
  const ctx = canvas.getContext('2d');
  const step = now => {
    if (!simState) return;
    const dt = Math.min(0.05, (now - simState.last) / 1000);
    simState.last = now;
    simState.t += dt;
    updatePlaySim(dt);
    drawPlaySim(ctx, canvas.width, canvas.height);
    simRaf = requestAnimationFrame(step);
  };
  simRaf = requestAnimationFrame(step);
}

function simCast(kind) {
  if (!simState || simState.cds[kind] > 0) return;
  const s = simState;
  const cfg = simSkillCfg('skill_' + kind, {cooldown: 0.8, range: 2.6, damagePct: 100});
  s.cds[kind] = Math.max(0.15, Number(cfg.cooldown) || 0.8);
  const slot = kind === 'domain' ? 'monarchBurst' : kind;
  const pattern = engineData.skillBindings?.[slot] ? cfg.pattern : null;
  kind = {cone: 'slash', volley: 'storm', burst: 'domain', heal: 'heal'}[pattern] ?? kind;
  s.action = cfg.animState || (kind === 'dash' ? 'dash' : 'skill_' + kind);
  s.actionStart = s.t;
  s.actionDuration = {dash: 0.24, slash: 0.36, storm: 0.42, domain: 0.55, heal: 0.42}[kind];
  const rangePx = (Number(cfg.range) || 2.6) * 32;
  const dmg = Math.round(18 * Number(cfg.damagePct ?? 100) / 100);
  if (kind === 'heal') {
    s.hp = Math.min(s.maxHp, s.hp + dmg);
  } else if (kind === 'slash') {
    s.slashT = 0.25;
    hitSimEnemies(rangePx, dmg);
  } else if (kind === 'dash') {
    s.dashT = 0.18;
  } else if (kind === 'storm') {
    const baseAngle = Math.atan2(s.fy, s.fx);
    for (let i = 0; i < 6; i++) {
      const a = baseAngle + (i - 2.5) * 0.22;
      s.proj.push({x: s.px, y: s.py, vx: Math.cos(a) * 368, vy: Math.sin(a) * 368,
        ttl: cfg.range == null ? 1.4 : cfg.range / 11.5, dmg});
    }
  } else if (kind === 'domain') {
    s.domainT = 0.55;
    hitSimEnemies(rangePx, dmg);
  }
}

function hitSimEnemies(rangePx, dmg) {
  const s = simState;
  for (const e of s.enemies) {
    if (e.hp <= 0) continue;
    if (Math.hypot(e.x - s.px, e.y - s.py) <= rangePx + e.r) {
      e.hp = Math.max(0, e.hp - dmg);
      e.flash = 0.15;
      s.texts.push({x: e.x, y: e.y - 20, txt: String(dmg), ttl: 0.7});
    }
  }
}

function updatePlaySim(dt) {
  const s = simState;
  for (const k of Object.keys(s.cds)) s.cds[k] = Math.max(0, s.cds[k] - dt);
  if (s.slashT > 0) s.slashT -= dt;
  if (s.domainT > 0) s.domainT -= dt;
  let mx = 0, my = 0;
  if (s.keys.has('a') || s.keys.has('arrowleft')) mx -= 1;
  if (s.keys.has('d') || s.keys.has('arrowright')) mx += 1;
  if (s.keys.has('w') || s.keys.has('arrowup')) my -= 1;
  if (s.keys.has('s') || s.keys.has('arrowdown')) my += 1;
  const len = Math.hypot(mx, my);
  s.moving = len > 0;
  if (len > 0) { mx /= len; my /= len; s.fx = mx; s.fy = my; }
  const spd = s.dashT > 0 ? 480 : 190;
  if (s.dashT > 0) { s.dashT -= dt; mx = s.fx; my = s.fy; }
  s.px = Math.max(28, Math.min(692, s.px + mx * spd * dt));
  s.py = Math.max(28, Math.min(392, s.py + my * spd * dt));

  for (let i = s.proj.length - 1; i >= 0; i--) {
    const p = s.proj[i];
    p.x += p.vx * dt; p.y += p.vy * dt; p.ttl -= dt;
    let hit = false;
    for (const e of s.enemies) {
      if (e.hp > 0 && Math.hypot(e.x - p.x, e.y - p.y) <= e.r + 6) {
        e.hp = Math.max(0, e.hp - p.dmg); e.flash = 0.15;
        s.texts.push({x: e.x, y: e.y - 18, txt: String(p.dmg), ttl: 0.7});
        hit = true; break;
      }
    }
    if (hit || p.ttl <= 0) s.proj.splice(i, 1);
  }
  for (const e of s.enemies) {
    if (e.flash > 0) e.flash -= dt;
    if (e.hp <= 0) continue;
    const dx = s.px - e.x, dy = s.py - e.y, d = Math.hypot(dx, dy);
    if (d > e.r + 22) { e.x += (dx / d) * 38 * dt; e.y += (dy / d) * 38 * dt; }
  }
  for (let i = s.texts.length - 1; i >= 0; i--) {
    s.texts[i].y -= 32 * dt; s.texts[i].ttl -= dt;
    if (s.texts[i].ttl <= 0) s.texts.splice(i, 1);
  }
}

function drawPlaySim(ctx, w, h) {
  const s = simState;
  ctx.fillStyle = '#0d1422';
  ctx.fillRect(0, 0, w, h);
  ctx.strokeStyle = '#1e293b';
  for (let x = 0; x < w; x += 36) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke(); }
  for (let y = 0; y < h; y += 36) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke(); }
  if (s.domainT > 0) {
    ctx.strokeStyle = '#a855f7'; ctx.lineWidth = 4;
    ctx.beginPath(); ctx.arc(s.px, s.py, 150 * (1 - s.domainT * 0.4), 0, Math.PI * 2); ctx.stroke();
  }
  for (const e of s.enemies) {
    if (e.hp <= 0) continue;
    ctx.fillStyle = e.flash > 0 ? '#f8fafc' : '#22c55e';
    ctx.beginPath(); ctx.arc(e.x, e.y, e.r, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = '#0f172a'; ctx.lineWidth = 2; ctx.stroke();
    ctx.fillStyle = '#111827'; ctx.fillRect(e.x - 18, e.y - e.r - 10, 36, 5);
    ctx.fillStyle = '#ef4444'; ctx.fillRect(e.x - 18, e.y - e.r - 10, 36 * (e.hp / e.maxHp), 5);
  }
  for (const p of s.proj) {
    ctx.fillStyle = '#38bdf8'; ctx.beginPath(); ctx.arc(p.x, p.y, 5, 0, Math.PI * 2); ctx.fill();
  }
  if (s.img?.complete && s.img.naturalWidth) {
    const cols = s.sheet?.columns || 1, rows = s.sheet?.rows || 1;
    const fw = s.img.naturalWidth / cols, fh = s.img.naturalHeight / rows;
    const {index: idx, flip} = simulatorPose(s);
    const cx = (idx % cols) * fw, cy = Math.floor(idx / cols) * fh;
    ctx.save(); ctx.translate(s.px, s.py); if (flip) ctx.scale(-1, 1);
    const height = 72 * s.transform.scale;
    const width = height * fw / fh;
    ctx.drawImage(s.img, cx, cy, fw, fh, -width * s.transform.anchorX, -height * s.transform.anchorY, width, height);
    ctx.restore();
  } else {
    ctx.fillStyle = '#38bdf8'; ctx.beginPath(); ctx.arc(s.px, s.py, 15, 0, Math.PI * 2); ctx.fill();
  }
  if (s.slashT > 0) {
    const a = Math.atan2(s.fy, s.fx);
    ctx.strokeStyle = '#38bdf8'; ctx.lineWidth = 6;
    ctx.beginPath(); ctx.arc(s.px, s.py, 58, a - 0.9, a + 0.9); ctx.stroke();
  }
  ctx.font = 'bold 13px Consolas, monospace'; ctx.textAlign = 'center';
  for (const t of s.texts) { ctx.fillStyle = '#facc15'; ctx.fillText(t.txt, t.x, t.y); }
  const hud = $('play-sim-hud');
  if (hud) {
    const alive = s.enemies.filter(e => e.hp > 0).length;
    hud.textContent = tr(
      `Enemies: ${alive} | [1/Space] Slash ${s.cds.slash.toFixed(1)}s · [Shift] Dash ${s.cds.dash.toFixed(1)}s · [2] Storm ${s.cds.storm.toFixed(1)}s · [3] Domain ${s.cds.domain.toFixed(1)}s`,
      `الأعداء: ${alive} | [1/Space] ضربة ${s.cds.slash.toFixed(1)}ث · [Shift] اندفاع ${s.cds.dash.toFixed(1)}ث · [2] عاصفة ${s.cds.storm.toFixed(1)}ث · [3] نطاق ${s.cds.domain.toFixed(1)}ث`
    );
  }
}

function simulatorPose(s) {
  const flip = s.fx < 0;
  if (!s.sheet) return {index: 0, flip};
  const facing = Math.abs(s.fy) > Math.abs(s.fx) || (s.fx === 0 && s.fy === 0)
    ? (s.fy < 0 ? 'up' : 'down') : (flip ? 'left' : 'right');
  const opposite = {left: 'right', right: 'left'}[facing];
  const {stateFrames = {}, stateConfig = {}, columns = 1, rows = 1} = s.sheet;
  const elapsed = s.t - s.actionStart;
  const action = elapsed < s.actionDuration ? s.action : '';
  const candidates = [action || (s.moving ? 'walk' : 'idle')];
  if (action === 'dash') candidates.push('walk');
  if (action === 'skill_domain') candidates.push('cast');
  if (action.startsWith('skill_')) candidates.push('attack');
  const keys = Object.keys(stateFrames);
  const choices = [...candidates, 'idle'].flatMap(action => [
    action + '_' + facing, ...(opposite ? [action + '_' + opposite] : []), action
  ]);
  const state = [...choices, ...keys.filter(key => !atlasFacingSuffix.test(key)),
    ...keys.filter(key => key.endsWith('_down')), ...keys].find(key => stateFrames[key]?.length);
  const frames = stateFrames[state];
  const config = stateConfig[state];
  const loop = config?.loop ?? (state ? ['walk', 'idle'].includes(state.replace(atlasFacingSuffix, '')) : s.sheet.loop !== false);
  const count = frames?.length ?? s.sheet.frameCount ?? columns * rows;
  const tick = Math.floor((action ? elapsed : s.t) * (config?.fps ?? s.sheet.fps ?? 10));
  const index = loop ? tick % count : Math.min(tick, count - 1);
  const mappedView = state?.match(atlasFacingSuffix)?.[1];
  return {index: frames ? frames[index] : index, flip: mappedView ? mappedView === opposite : flip};
}

// Mirrors Dart ContentMerge (M1.3) for interactive browser conflict resolution.
const MERGE_ABSENT = Symbol('absent');
function deepEq(a, b) {
  if (a === b) return true;
  if (!a || !b || typeof a !== 'object' || typeof b !== 'object' ||
      Array.isArray(a) !== Array.isArray(b)) return false;
  const keys = Object.keys(a);
  return keys.length === Object.keys(b).length &&
    keys.every(k => Object.hasOwn(b, k) && deepEq(a[k], b[k]));
}
function threeWayMerge(base, local, remote, prefix = [], conflicts = []) {
  const keys = new Set([...Object.keys(base || {}), ...Object.keys(local || {}), ...Object.keys(remote || {})]);
  const out = Object.create(null);
  for (const k of keys) {
    const path = [...prefix, k];
    const b = Object.hasOwn(base || {}, k) ? base[k] : MERGE_ABSENT;
    const l = Object.hasOwn(local || {}, k) ? local[k] : MERGE_ABSENT;
    const r = Object.hasOwn(remote || {}, k) ? remote[k] : MERGE_ABSENT;
    if (deepEq(l, r)) { if (l !== MERGE_ABSENT) out[k] = structuredClone(l); continue; }
    if (deepEq(b, l)) { if (r !== MERGE_ABSENT) out[k] = structuredClone(r); continue; }
    if (deepEq(b, r)) { if (l !== MERGE_ABSENT) out[k] = structuredClone(l); continue; }
    if (b && l && r && typeof b === 'object' && typeof l === 'object' && typeof r === 'object' &&
        !Array.isArray(b) && !Array.isArray(l) && !Array.isArray(r)) {
      out[k] = threeWayMerge(b, l, r, path, conflicts);
      continue;
    }
    conflicts.push({
      path,
      base: b === MERGE_ABSENT ? undefined : b,
      local: l === MERGE_ABSENT ? undefined : l,
      remote: r === MERGE_ABSENT ? undefined : r,
      choice: null
    });
    // Match ContentMerge's tentative result. Applying still requires a choice.
    out[k] = structuredClone(l === MERGE_ABSENT ? r : l);
  }
  return out;
}

function setByPath(obj, path, value) {
  let cur = obj;
  for (const part of path.slice(0, -1)) cur = cur[part];
  if (value === undefined) delete cur[path.at(-1)];
  else Object.defineProperty(cur, path.at(-1), {
    value: structuredClone(value), enumerable: true, writable: true, configurable: true
  });
}

function openMergeDialog(base, local, remote, onApply) {
  const dlg = $('merge-dialog');
  if (!dlg) return;
  const conflicts = [];
  const {revision, ...remoteFields} = remote;
  const {revision: baseRevision, ...baseFields} = base;
  const {revision: draftRevision, ...localFields} = local;
  const merged = threeWayMerge(baseFields, localFields, remoteFields, [], conflicts);
  merged.revision = revision;
  const body = $('merge-conflicts-body');
  const apply = $('merge-apply-btn');
  apply.disabled = conflicts.length > 0;
  body.replaceChildren();
  if (!conflicts.length) {
    body.textContent = tr('Unrelated changes merged cleanly! Click Apply.', 'تم دمج التعديلات غير المتعارضة بنجاح! اضغط تطبيق.');
  } else {
    conflicts.forEach((c, i) => {
      const row = document.createElement('div');
      row.className = 'eng-card';
      row.innerHTML = `<code></code>
        <div class="merge-row">
          <label><input type="radio" name="mc-${i}" value="local"> ${tr('Mine', 'مسودتي')}: <code></code></label>
          <label><input type="radio" name="mc-${i}" value="remote"> ${tr('Remote', 'المنشور')}: <code></code></label>
        </div>`;
      const [path, localValue, remoteValue] = row.querySelectorAll('code');
      path.textContent = c.path.join(' → ');
      localValue.textContent = JSON.stringify(c.local) ?? tr('Deleted', 'محذوف');
      remoteValue.textContent = JSON.stringify(c.remote) ?? tr('Deleted', 'محذوف');
      row.onchange = e => {
        c.choice = e.target.value;
        apply.disabled = conflicts.some(item => !item.choice);
      };
      body.append(row);
    });
  }
  apply.onclick = () => {
    if (apply.disabled) return;
    for (const c of conflicts) {
      setByPath(merged, c.path, c.choice === 'remote' ? c.remote : c.local);
    }
    dlg.close();
    onApply(merged);
  };
  $('merge-close-btn').onclick = () => dlg.close();
  dlg.showModal();
}

window.addEventListener('DOMContentLoaded', () => {
  const playBtn = $('play-sim-btn');
  if (playBtn) playBtn.onclick = openPlaySimulator;
  const closeBtn = $('play-sim-close');
  if (closeBtn) closeBtn.onclick = () => $('play-sim-dialog').close();
  const resetBtn = $('play-sim-reset');
  if (resetBtn) resetBtn.onclick = () => {
    const dialog = $('play-sim-dialog');
    dialog.addEventListener('close', openPlaySimulator, {once: true});
    dialog.close();
  };
});
