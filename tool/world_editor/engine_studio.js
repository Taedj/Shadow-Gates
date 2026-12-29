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

const originalDoors = {
  city_main: {gate: 'city_main_north_gate', target: 'wilderness_north'},
  wilderness_north: {gate: 'wilderness_north_south_gate', target: 'city_main'}
};

function mapClearance(map) {
  const [width, height] = map.size;
  const inside = ([x, y], inset) => (x / (width / 2 - inset)) ** 2 + (y / (height / 2 - inset)) ** 2 <= 1;
  const solids = (map.solids ?? []).filter(zone => zone.enabled !== false &&
    (!zone.objectId || inside(coordinates(map.objects[zone.objectId]), 0)))
    .map(zone => worldZone(zone, map));
  return point => inside(point, 2) && !solids.some(zone => covers(zone, point, 0.36));
}

function validateRoutes(data) {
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
          !clear.has(target) || typeof spawn !== 'string' || !Object.hasOwn(data[target].spawns, spawn) ||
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
      destinations.push(target);
    }
  }
  function reachable(start) {
    const seen = new Set([start]);
    for (const id of seen) for (const target of routes.get(id)) seen.add(target);
    return seen;
  }
  const fromCity = reachable('city_main');
  for (const [id, map] of Object.entries(data)) {
    if (Object.hasOwn(templates, id)) continue;
    if (!clear.get(id)(map.spawns.start)) return tr('Move start to clear ground: ', 'انقل البداية إلى أرض سالكة: ') + id;
    if (!fromCity.has(id) || !reachable(id).has('city_main')) {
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

function addCustomMapFromEngine() {
  if (!prepareRouteEdit()) return;
  const raw = prompt(tr('New map ID (a–z, 0–9, _)', 'معرّف الخريطة الجديدة (مثل shadow_forest)'), 'shadow_forest');
  if (!raw) return;
  const id = raw.trim().toLowerCase();
  if (!/^[a-z][a-z0-9_]{2,28}$/.test(id) || id === 'constructor' || Object.hasOwn(maps, id)) {
    return status(tr('Use a unique ID of 3–29 characters starting with a letter.', 'استخدم معرّفًا فريدًا من 3 إلى 29 رمزًا يبدأ بحرف.'), true);
  }
  const source = active();
  const point = freeGatePosition(source);
  if (!point) return status(tr('Clear space for a new gate first.', 'أخلِ مساحة لبوابة جديدة أولاً.'), true);
  const before = snapshot();
  const gate = 'to_' + id;
  const arrival = 'from_' + id;
  if ([gate, arrival].some(key => Object.hasOwn(source.objects, key) || Object.hasOwn(source.spawns, key))) {
    return status(tr('Gate ID already used. Choose another map ID.', 'معرّف البوابة مستخدم. اختر معرّف خريطة آخر.'), true);
  }
  authorRoutes = true;
  const clear = mapClearance(source);
  source.spawns[arrival] = [[0, 3], [0, -3], [3, 0], [-3, 0]]
    .map(([dx, dy]) => [point[0] + dx, point[1] + dy]).find(clear) ?? [...point];
  placeGate(source, gate, point, id, 'start');
  maps[id] = {
    size: [96, 96],
    objects: {
      [id + '_tree']: {position: [-14, -6], kind: 'tree', skin: 'pine', radius: 2.2, height: 5.5, scale: 1}
    },
    spawns: {start: [0, 0]},
    solids: [],
    rules: {speed: 1, doorRadius: 2, discoveryRadius: 5, combat: true, terrain: 'grass', weather: 'spores', weatherDensity: 0.6}
  };
  placeGate(maps[id], id + '_gate', [0, -6], mapId, arrival);
  mapId = id;
  selected = id + '_gate';
  mode = 'scene';
  resetView();
  commit(before);
}

function deleteCustomMap() {
  if (Object.hasOwn(templates, mapId)) return;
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
      const label = key === sourceId ? tr('This map · ', 'هذه الخريطة · ') + key : key;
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
      if (!Object.hasOwn(maps, regionId) || !Object.hasOwn(maps[regionId].spawns, spawnId)) return;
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
  $('delete-map-btn').onclick = deleteCustomMap;
  $('add-gate-btn').onclick = () => {
    if (!prepareRouteEdit()) return;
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
