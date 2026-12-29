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
      titleEn: 'Gather Before the Storm',
      titleAr: 'الاستعداد قبل العاصفة',
      objectiveEn: 'Clear 2 Goblin Gates',
      objectiveAr: 'أنهِ بوابتي غوبلن',
      targetCount: 2,
      rewardGold: 500,
      rewardShards: 15,
      rewardKeys: 2
    }
  ]
};

let engineData = structuredClone(DEFAULT_ENGINE_DATA);
let engineSubTab = 'prefabs'; // 'prefabs' | 'skills'
let selectedPrefabId = 'char.hunter.novice';
let selectedSkillId = 'skill_slash';
let selectedWaveGate = 'e';
let selectedStoryTab = 'messages'; // 'messages' | 'quests'
let selectedMessageIdx = 0;
let selectedQuestIdx = 0;

function isEngineMode() {
  return mode === 'prefabs' || mode === 'waves' || mode === 'quests';
}

function validateEngineDraft(data) {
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
    addBtn.textContent = tr('+ Add Wave', '+ موجة جديدة');
    for (const gate of ['e', 'd', 'c', 'b', 'a', 's', 'red']) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', gate === selectedWaveGate);
      const count = (engineData.waves[gate]?.waves ?? []).length;
      btn.textContent = `${gate.toUpperCase()} (${count})`;
      btn.onclick = () => {
        selectedWaveGate = gate;
        renderEngineSidebar();
        renderWavesStudio();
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

  const card = document.createElement('div');
  card.className = 'eng-card';

  if (engineSubTab === 'prefabs') {
    const p = engineData.prefabs[selectedPrefabId];
    if (!p) {
      wrap.textContent = tr('Select or create a prefab.', 'اختر أو أنشئ قالباً.');
      return;
    }
    card.innerHTML = `
      <div class="eng-card-head">
        <h3>${htmlText(arabic ? p.labelAr : p.labelEn)}</h3>
        <code>${htmlText(selectedPrefabId)}</code>
        <button type="button" id="eng-dup-item">${tr('Duplicate', 'نسخ')}</button>
        <button type="button" id="eng-del-item" class="danger">${tr('Delete', 'حذف')}</button>
      </div>
      <div class="eng-grid">
        <label>${tr('Kind', 'النوع')}
          <select data-pf="kind">
            ${['hunter', 'monster', 'boss', 'npc', 'prop'].map(k => `<option value="${k}" ${p.kind === k ? 'selected' : ''}>${k}</option>`).join('')}
          </select>
        </label>
        <label>${tr('Label (EN)', 'الاسم بالإنجليزية')}<input type="text" data-pf="labelEn" value="${htmlText(p.labelEn ?? '')}"></label>
        <label>${tr('Label (AR)', 'الاسم بالعربية')}<input type="text" dir="rtl" data-pf="labelAr" value="${htmlText(p.labelAr ?? '')}"></label>
        <label>${tr('Asset Slot / Atlas', 'خانة الصورة / اللوحة')}<input type="text" data-pf="assetSlot" value="${htmlText(p.assetSlot ?? '')}"></label>
        <label>${tr('Hitbox Radius', 'نصف قطر التصادم')}<input type="number" min="0.1" max="5" step="0.05" data-pf="hitboxRadius" value="${htmlText(p.hitboxRadius ?? 0.45)}"></label>
        <label>${tr('Base HP', 'الصحة الأساسية')}<input type="number" min="1" max="100000" data-pf="baseHp" value="${htmlText(p.baseHp ?? 60)}"></label>
        <label>${tr('Base DMG', 'الضرر الأساسي')}<input type="number" min="0" max="10000" data-pf="baseDmg" value="${htmlText(p.baseDmg ?? 10)}"></label>
        <label>${tr('Speed', 'السرعة')}<input type="number" min="0.1" max="15" step="0.05" data-pf="speed" value="${htmlText(p.speed ?? 2.5)}"></label>
        <label>${tr('VFX Slot', 'خانة المؤثر')}<input type="text" data-pf="vfxSlot" value="${htmlText(p.vfxSlot ?? '')}"></label>
        <label>${tr('SFX Clip', 'ملف الصوت')}<input type="text" data-pf="sfxClip" value="${htmlText(p.sfxClip ?? '')}"></label>
      </div>`;
    wrap.append(card);
    card.oninput = e => {
      const f = e.target.dataset.pf;
      if (!f) return;
      p[f] = e.target.type === 'number' ? Number(e.target.value) : e.target.value;
      if (f === 'labelEn' || f === 'labelAr') renderEngineSidebar();
    };
    $('eng-dup-item').onclick = () => {
      const id = unusedEngineId(engineData.prefabs, selectedPrefabId + '_copy');
      engineData.prefabs[id] = structuredClone(p);
      selectedPrefabId = id;
      refreshEngineStudio();
    };
    $('eng-del-item').onclick = () => {
      if (Object.keys(engineData.prefabs).length <= 1) return;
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
        <label>${Object.hasOwn(DEFAULT_ENGINE_DATA.skills, selectedSkillId)
          ? tr('Android cooldown (s)', 'التهدئة في أندرويد (ثانية)')
          : tr('Preview cooldown (s)', 'التهدئة في المعاينة (ثانية)')}<input type="number" min="0.15" max="60" step="any" data-skf="cooldown" value="${htmlText(sk.cooldown ?? DEFAULT_ENGINE_DATA.skills[selectedSkillId]?.cooldown ?? 1)}"></label>
        <label>${tr('Range', 'المدى')}<input type="number" min="0.5" max="20" step="0.1" data-skf="range" value="${htmlText(sk.range ?? 2.5)}"></label>
        <label>${tr('Damage %', 'الضرر %')}<input type="number" min="0" max="1000" step="1" data-skf="damagePct" value="${htmlText(sk.damagePct ?? 100)}"></label>
        <label>${tr('Atlas Anim State', 'حركة اللوحة')}<input type="text" data-skf="animState" value="${htmlText(sk.animState ?? 'attack')}"></label>
        <label>${tr('VFX Slot', 'خانة المؤثر')}<input type="text" data-skf="vfxSlot" value="${htmlText(sk.vfxSlot ?? '')}"></label>
        <label>${tr('SFX Clip', 'ملف الصوت')}<input type="text" data-skf="sfxClip" value="${htmlText(sk.sfxClip ?? '')}"></label>
      </div>`;
    wrap.append(card);
    card.oninput = e => {
      const f = e.target.dataset.skf;
      if (!f) return;
      sk[f] = e.target.type === 'number' ? Number(e.target.value) : e.target.value;
      if (f === 'labelEn' || f === 'labelAr') renderEngineSidebar();
    };
    $('eng-dup-item').onclick = () => {
      const id = unusedEngineId(engineData.skills, selectedSkillId + '_copy');
      engineData.skills[id] = structuredClone(sk);
      selectedSkillId = id;
      refreshEngineStudio();
    };
    $('eng-del-item').onclick = () => {
      if (Object.keys(engineData.skills).length <= 1) return;
      delete engineData.skills[selectedSkillId];
      selectedSkillId = Object.keys(engineData.skills)[0];
      refreshEngineStudio();
    };
  }
}

function renderWavesStudio() {
  const wrap = $('waves-editor');
  if (!wrap) return;
  wrap.replaceChildren();
  const gate = engineData.waves[selectedWaveGate] ?? {bossId: 'enemy.boss', bossPhases: [0.5], waves: []};

  const head = document.createElement('div');
  head.className = 'eng-card';
  head.innerHTML = `
    <div class="eng-card-head">
      <h3>${tr(`Gate ${selectedWaveGate.toUpperCase()} Encounter`, `مواجهة البوابة ${selectedWaveGate.toUpperCase()}`)}</h3>
      <label>${tr('Boss Prefab', 'زعيم البوابة')}<input type="text" id="wave-boss-id" value="${htmlText(gate.bossId ?? 'enemy.boss')}"></label>
      <label>${tr('Phase HP Ratios', 'عتبات غضب الزعيم')}<input type="text" id="wave-boss-phases" value="${(gate.bossPhases ?? [0.5]).join(', ')}"></label>
    </div>`;
  wrap.append(head);
  $('wave-boss-id').oninput = e => {
    gate.bossId = e.target.value;
    engineData.waves[selectedWaveGate] = gate;
  };
  $('wave-boss-phases').onchange = e => {
    const nums = e.target.value.split(',').map(v => Number(v.trim())).filter(n => Number.isFinite(n) && n > 0 && n < 1);
    nums.sort((a, b) => b - a);
    gate.bossPhases = nums.length ? nums : [0.5];
    engineData.waves[selectedWaveGate] = gate;
    e.target.value = gate.bossPhases.join(', ');
  };

  (gate.waves ?? []).forEach((w, idx) => {
    const card = document.createElement('div');
    card.className = 'eng-card';
    const mobSummary = w.enemies.map(m => `${m.id} ×${m.count}`).join(' · ');
    card.innerHTML = `
      <div class="eng-card-head">
        <h4>${tr(`Wave ${idx + 1}`, `الموجة ${idx + 1}`)} — <span class="mono-note">${htmlText(mobSummary || tr('Empty', 'فارغة'))}</span></h4>
        <button type="button" data-del-wave="${idx}" class="danger">${tr('Remove Wave', 'حذف الموجة')}</button>
      </div>
      <div class="eng-grid">
        <label>${tr('Max Alive', 'الحد الأقصى')}<input type="number" min="1" max="40" data-wi="${idx}" data-wf="maxAlive" value="${w.maxAlive ?? 8}"></label>
        <label>${tr('Elites', 'النخبة')}<input type="number" min="0" max="10" data-wi="${idx}" data-wf="eliteCount" value="${w.eliteCount ?? 0}"></label>
        <label>${tr('Mini-Boss ID', 'شبه الزعيم')}<input type="text" data-wi="${idx}" data-wf="miniBossId" value="${w.miniBossId ?? ''}"></label>
      </div>
      <div class="eng-mobs">
        ${w.enemies.map((m, mi) => `
          <span class="eng-mob-chip">
            <input type="text" value="${htmlText(m.id)}" data-wi="${idx}" data-mi="${mi}" data-mf="id" style="width:92px">
            × <input type="number" min="1" max="25" value="${htmlText(m.count)}" data-wi="${idx}" data-mi="${mi}" data-mf="count" style="width:52px">
            <button type="button" data-del-mob="${idx}:${mi}" class="atlas-del-btn">×</button>
          </span>`).join('')}
        <button type="button" data-add-mob="${idx}">${tr('+ Add Enemy', '+ إضافة وحش')}</button>
      </div>`;
    wrap.append(card);
  });

  wrap.oninput = e => {
    const t = e.target;
    if (t.dataset.wf) {
      const w = gate.waves[Number(t.dataset.wi)];
      if (w) w[t.dataset.wf] = t.type === 'number' ? Number(t.value) : t.value;
    } else if (t.dataset.mf) {
      const m = gate.waves[Number(t.dataset.wi)]?.enemies[Number(t.dataset.mi)];
      if (m) m[t.dataset.mf] = t.dataset.mf === 'count' ? Math.max(1, Number(t.value)) : t.value;
    }
  };
  wrap.onclick = e => {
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
        <button type="button" id="eng-del-story" class="danger">${tr('Delete', 'حذف')}</button>
      </div>
      <div class="eng-grid">
        <label>${tr('Title (EN)', 'العنوان (EN)')}<input type="text" data-sm="titleEn" value="${htmlText(msg.titleEn ?? '')}"></label>
        <label>${tr('Title (AR)', 'العنوان (AR)')}<input type="text" dir="rtl" data-sm="titleAr" value="${htmlText(msg.titleAr ?? '')}"></label>
      </div>
      <label>${tr('Message Body (EN)', 'نص الرسالة (EN)')}<textarea rows="3" data-sm="bodyEn">${htmlText(msg.bodyEn ?? '')}</textarea></label>
      <label>${tr('Message Body (AR)', 'نص الرسالة (AR)')}<textarea rows="3" dir="rtl" data-sm="bodyAr">${htmlText(msg.bodyAr ?? '')}</textarea></label>
      <div class="eng-msg-preview" dir="${arabic ? 'rtl' : 'ltr'}">
        <div class="eng-msg-title">${htmlText(arabic ? msg.titleAr : msg.titleEn)}</div>
        <div class="eng-msg-body">${htmlText(arabic ? msg.bodyAr : msg.bodyEn)}</div>
        <span class="eng-msg-ok">${tr('OK', 'موافق')}</span>
      </div>`;
    wrap.append(card);
    card.oninput = e => {
      const f = e.target.dataset.sm;
      if (!f) return;
      msg[f] = e.target.value;
      const pv = card.querySelector('.eng-msg-preview');
      if (pv) {
        pv.querySelector('.eng-msg-title').textContent = arabic ? msg.titleAr : msg.titleEn;
        pv.querySelector('.eng-msg-body').textContent = arabic ? msg.bodyAr : msg.bodyEn;
      }
      renderEngineSidebar();
    };
    $('eng-del-story').onclick = () => {
      if (engineData.systemMessages.length <= 1) return;
      engineData.systemMessages.splice(selectedMessageIdx, 1);
      selectedMessageIdx = 0;
      refreshEngineStudio();
    };
  } else {
    const q = engineData.quests[selectedQuestIdx];
    if (!q) return;
    const card = document.createElement('div');
    card.className = 'eng-card';
    card.innerHTML = `
      <div class="eng-card-head">
        <h3>${tr('Quest Definition', 'تعريف المهمة')}</h3>
        <code>${htmlText(q.id)}</code>
        <button type="button" id="eng-del-story" class="danger">${tr('Delete', 'حذف')}</button>
      </div>
      <div class="eng-grid">
        <label>${tr('Title (EN)', 'العنوان (EN)')}<input type="text" data-qf="titleEn" value="${htmlText(q.titleEn ?? '')}"></label>
        <label>${tr('Title (AR)', 'العنوان (AR)')}<input type="text" dir="rtl" data-qf="titleAr" value="${htmlText(q.titleAr ?? '')}"></label>
        <label>${tr('Objective (EN)', 'الهدف (EN)')}<input type="text" data-qf="objectiveEn" value="${htmlText(q.objectiveEn ?? '')}"></label>
        <label>${tr('Objective (AR)', 'الهدف (AR)')}<input type="text" dir="rtl" data-qf="objectiveAr" value="${htmlText(q.objectiveAr ?? '')}"></label>
        <label>${tr('Target Count', 'العدد المطلوب')}<input type="number" min="1" max="1000" data-qf="targetCount" value="${htmlText(q.targetCount ?? 1)}"></label>
        <label>${tr('Gold Reward', 'مكافأة الذهب')}<input type="number" min="0" max="1000000" data-qf="rewardGold" value="${htmlText(q.rewardGold ?? 0)}"></label>
        <label>${tr('Shards Reward', 'مكافأة الشظايا')}<input type="number" min="0" max="10000" data-qf="rewardShards" value="${htmlText(q.rewardShards ?? 0)}"></label>
        <label>${tr('Keys Reward', 'مكافأة المفاتيح')}<input type="number" min="0" max="100" data-qf="rewardKeys" value="${htmlText(q.rewardKeys ?? 0)}"></label>
      </div>`;
    wrap.append(card);
    card.oninput = e => {
      const f = e.target.dataset.qf;
      if (!f) return;
      q[f] = e.target.type === 'number' ? Number(e.target.value) : e.target.value;
      renderEngineSidebar();
    };
    $('eng-del-story').onclick = () => {
      if (engineData.quests.length <= 1) return;
      engineData.quests.splice(selectedQuestIdx, 1);
      selectedQuestIdx = 0;
      refreshEngineStudio();
    };
  }
}

function addCustomMapFromEngine() {
  const raw = prompt(
    tr('New map ID (lowercase a-z, 0-9, _ — e.g. shadow_forest):', 'معرّف الخريطة الجديدة (مثل shadow_forest):'),
    'shadow_forest'
  );
  if (!raw) return;
  const id = raw.trim().toLowerCase().replace(/[^a-z0-9_]/g, '_');
  if (!/^[a-z][a-z0-9_]{2,28}$/.test(id) || Object.hasOwn(maps, id) || Object.hasOwn(preview.maps, id)) {
    return status(tr('Invalid or duplicate map ID.', 'معرّف خريطة غير صالح أو مكرر.'), true);
  }
  const starterPortalId = id + '_gate';
  const starterTreeId = id + '_tree';
  const before = snapshot();
  preview.maps[id] = {
    size: [96, 96],
    objects: {
      [starterPortalId]: {position: [0, -18], kind: 'gateArch', skin: 'hub_portal', radius: 2.5, height: 6, scale: 1},
      [starterTreeId]: {position: [-14, -6], kind: 'tree', skin: 'pine', radius: 2.2, height: 5.5, scale: 1}
    },
    spawns: {start: [0, 0]},
    solids: [],
    rules: {speed: 1, doorRadius: 2, discoveryRadius: 5, combat: true, terrain: 'grass', weather: 'spores', weatherDensity: 0.6}
  };
  mapId = id;
  selected = starterPortalId;
  mode = 'scene';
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

function renderDoorLinker() {
  const wrap = $('door-linker-list');
  if (!wrap) return;
  wrap.replaceChildren();
  if (!active()) return;
  const editable = previewingMap();
  $('add-gate-btn').hidden = !editable;
  $('door-linker-hint').hidden = editable;
  if (!editable) {
    if (active().doors) showLegacyLinks(wrap, active().doors);
    return;
  }

  const allMaps = {...maps, ...preview.maps};
  const gateEntries = Object.entries(active().objects).filter(([id, obj]) => {
    const style = objectStyle(id, obj);
    return style.kind === 'gateArch';
  });

  const doors = preview.doors[mapId] ?? {};

  if (gateEntries.length === 0) {
    wrap.textContent = tr('Add a preview gate to link this map.', 'أضف بوابة تجريبية لربط هذه الخريطة.');
    return;
  }

  for (const [objectId, gateObj] of gateEntries) {
    const door = doors[objectId] || {targetMapId: '', targetSpawnId: '', radius: 2};
    const targetMap = door.targetMapId || Object.keys(allMaps).find(id => id !== mapId) || mapId;
    const targetSpawns = Object.keys(allMaps[targetMap]?.spawns ?? {});
    const targetSpawn = door.targetSpawnId || targetSpawns[0] || '';

    const row = document.createElement('div');
    row.className = 'door-row';
    row.innerHTML = `
      <code>${objectId}</code>
      <select data-oid="${objectId}" data-df="targetMapId">
        ${Object.keys(allMaps).map(id => `<option value="${id}" ${targetMap === id ? 'selected' : ''}>${id}</option>`).join('')}
      </select>
      <select data-oid="${objectId}" data-df="targetSpawnId">
        ${targetSpawns.map(id => `<option value="${id}" ${targetSpawn === id ? 'selected' : ''}>${id}</option>`).join('')}
      </select>
      <label>${tr('Radius', 'نصف القطر')} <input type="number" data-oid="${objectId}" data-df="radius" value="${door.radius}" min="0.1" max="64" step="any"></label>
      <button type="button" data-del-gate="${objectId}" class="atlas-del-btn">×</button>
    `;
    wrap.append(row);
  }

  wrap.onchange = e => {
    if (!previewingMap()) return;
    const t = e.target;
    const objectId = t.dataset.oid;
    if (!objectId) return;
    const before = snapshot();
    const doors = preview.doors[mapId] ??= {};
    const targetMap = Object.keys(allMaps).find(id => id !== mapId) ?? mapId;
    doors[objectId] ??= {
      targetMapId: targetMap,
      targetSpawnId: Object.keys(allMaps[targetMap].spawns)[0],
      radius: 2,
    };
    if (t.dataset.df === 'targetMapId') {
      doors[objectId].targetMapId = t.value;
      const newSpawns = Object.keys(allMaps[t.value]?.spawns ?? {});
      doors[objectId].targetSpawnId = newSpawns[0] || '';
    } else if (t.dataset.df === 'targetSpawnId') {
      doors[objectId].targetSpawnId = t.value;
    } else if (t.dataset.df === 'radius') {
      const radius = Number(t.value);
      if (Number.isFinite(radius) && radius >= 0.1 && radius <= 64) {
        doors[objectId].radius = radius;
      }
    }
    commit(before);
    renderDoorLinker();
  };

  wrap.onclick = e => {
    if (!previewingMap()) return;
    if (e.target.dataset.delGate !== undefined) {
      const before = snapshot();
      const doors = preview.doors[mapId];
      if (doors) {
        delete doors[e.target.dataset.delGate];
        if (Object.keys(doors).length === 0) delete preview.doors[mapId];
      }
      commit(before);
      renderDoorLinker();
    }
  };
}

function wireEngineStudio() {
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
      const gate = engineData.waves[selectedWaveGate] ??= {bossId: 'enemy.boss', bossPhases: [0.5], waves: []};
      gate.waves ??= [];
      gate.waves.push({enemies: [{id: 'goblin', count: 3}], eliteCount: 0, miniBossId: '', maxAlive: 8});
    } else if (mode === 'quests') {
      if (selectedStoryTab === 'messages') {
        engineData.systemMessages.push({
          id: 'msg_' + (engineData.systemMessages.length + 1),
          titleEn: 'SYSTEM MESSAGE', titleAr: 'رسالة النظام',
          bodyEn: 'Enter message text...', bodyAr: 'اكتب نص الرسالة...'
        });
        selectedMessageIdx = engineData.systemMessages.length - 1;
      } else {
        engineData.quests.push({
          id: 'q_' + (engineData.quests.length + 1),
          titleEn: 'New Quest', titleAr: 'مهمة جديدة',
          objectiveEn: 'Defeat enemies', objectiveAr: 'اهزم الوحوش',
          targetCount: 5, rewardGold: 300, rewardShards: 10, rewardKeys: 1
        });
        selectedQuestIdx = engineData.quests.length - 1;
      }
    }
    refreshEngineStudio();
  };
  $('engine-export').onclick = () => downloadJson('engine.json', engineData);
  $('engine-publish').onclick = () => publishStudio('engine');
  $('add-map-btn').onclick = addCustomMapFromEngine;
  $('add-gate-btn').onclick = () => {
    if (!previewingMap()) return;
    const before = snapshot();
    let ordinal = 1;
    while (Object.hasOwn(active().objects, mapId + '_gate_' + ordinal)) ordinal++;
    const gateId = mapId + '_gate_' + ordinal;
    active().objects[gateId] = {position: [0, 0], kind: 'gateArch', radius: 2, height: 6, scale: 1, rotation: 0, skin: 'hub_portal'};
    const doors = preview.doors[mapId] ??= {};
    const allMaps = {...maps, ...preview.maps};
    const target = Object.keys(allMaps).find(id => id !== mapId) ?? mapId;
    const targetSpawns = Object.keys(allMaps[target]?.spawns ?? {});
    doors[gateId] = {
      targetMapId: target,
      targetSpawnId: targetSpawns[0] || '',
      radius: 2,
    };
    selected = gateId;
    commit(before);
    renderDoorLinker();
  };
  renderDoorLinker();
}

window.addEventListener('DOMContentLoaded', wireEngineStudio);
