(function () {
  'use strict';

  var API_BASE = 'http://127.0.0.1:8790';
  var modal = null;
  var activeTab = 'prompt';
  var currentDataUrl = '';
  var currentMeta = null;
  var currentSpec = null;
  var animTimer = 0;
  var animFrame = 0;
  var checkerOn = true;
  var statusEl = null;
  var previewCanvas = null;
  var previewCtx = null;
  var metaOut = null;
  var catalogBox = null;

  var CATEGORIES = [
    'character', 'npc', 'enemy', 'boss', 'creature', 'undead', 'flying',
    'weapon', 'armor', 'accessory', 'consumable', 'material', 'quest_item', 'chest',
    'building', 'dungeon', 'ruin', 'bridge', 'gate', 'wall', 'furniture',
    'tree', 'bush', 'rock', 'mountain', 'water', 'ground',
    'vfx_fire', 'vfx_magic', 'vfx_weather', 'tile', 'platform', 'prop'
  ];

  var ANIM_TYPES = [
    'idle', 'breathe', 'walk', 'run', 'attack', 'jump', 'fly',
    'float', 'rotate', 'glow', 'pulse', 'fire', 'smoke', 'water', 'open_close', 'sway'
  ];

  function isAr() {
    return typeof document !== 'undefined' && document.documentElement && document.documentElement.lang === 'ar';
  }

  function api(path, opts) {
    return fetch(API_BASE + path, opts || {}).then(function (r) {
      return r.json().then(function (d) { return { status: r.status, data: d }; });
    }).catch(function () {
      return { status: 0, data: { ok: false, error: 'offline', message: isAr() ? 'شغّل start_asset_studio.bat لتفعيل الاستوديو المحلي المجاني.' : 'Run start_asset_studio.bat to start the free local Asset Production Studio.' } };
    });
  }

  function drawPreviewFrame() {
    if (!previewCanvas || !previewCtx) return;
    var W = previewCanvas.width;
    var H = previewCanvas.height;
    previewCtx.clearRect(0, 0, W, H);
    if (checkerOn) {
      for (var y = 0; y < H; y += 16) {
        for (var x = 0; x < W; x += 16) {
          previewCtx.fillStyle = ((x / 16 + y / 16) % 2 === 0) ? '#1b2230' : '#121824';
          previewCtx.fillRect(x, y, 16, 16);
        }
      }
    } else {
      previewCtx.fillStyle = '#090d16';
      previewCtx.fillRect(0, 0, W, H);
    }
    if (!currentDataUrl) return;
    var img = new Image();
    img.onload = function () {
      var cols = (currentMeta && currentMeta.columns) || 1;
      var rows = (currentMeta && currentMeta.rows) || 1;
      var fw = Math.floor(img.width / cols);
      var fh = Math.floor(img.height / rows);
      var stateSel = document.getElementById('as-anim-state');
      var st = stateSel && stateSel.value;
      var list = (currentMeta && currentMeta.stateFrames && currentMeta.stateFrames[st]) || null;
      var idx = 0;
      if (list && list.length) idx = list[animFrame % list.length];
      else if (cols * rows > 1) idx = animFrame % (cols * rows);
      var r = Math.floor(idx / cols);
      var c = idx % cols;
      var scale = Math.min((W - 24) / Math.max(1, fw), (H - 24) / Math.max(1, fh));
      var dw = fw * scale;
      var dh = fh * scale;
      previewCtx.drawImage(img, c * fw, r * fh, fw, fh, (W - dw) * 0.5, (H - dh) * 0.5, dw, dh);
      // Pivot crosshair
      var pxEl = document.getElementById('as-pivot-x');
      var pyEl = document.getElementById('as-pivot-y');
      var px = pxEl ? Number(pxEl.value) : 0.5;
      var py = pyEl ? Number(pyEl.value) : 0.92;
      var cx = (W - dw) * 0.5 + dw * px;
      var cy = (H - dh) * 0.5 + dh * py;
      previewCtx.strokeStyle = '#ff4d6d';
      previewCtx.lineWidth = 2;
      previewCtx.beginPath();
      previewCtx.arc(cx, cy, 5, 0, Math.PI * 2);
      previewCtx.stroke();
    };
    img.src = currentDataUrl;
  }

  function startAnimLoop() {
    if (animTimer) clearInterval(animTimer);
    var fpsEl = document.getElementById('as-fps');
    var fps = fpsEl ? Math.max(1, Number(fpsEl.value) || 10) : 10;
    animTimer = setInterval(function () {
      if (!modal || modal.hidden) return;
      var playEl = document.getElementById('as-play');
      if (playEl && !playEl.checked) return;
      animFrame += 1;
      drawPreviewFrame();
    }, Math.round(1000 / fps));
  }

  function setAsset(dataUrl, meta, spec) {
    currentDataUrl = dataUrl || '';
    currentMeta = meta || null;
    if (spec) {
      currentSpec = spec;
      var slotEl = document.getElementById('as-slot-id');
      if (slotEl && spec.suggestedId) slotEl.value = spec.suggestedId;
      var catEl = document.getElementById('as-cat');
      if (catEl && spec.category) catEl.value = spec.category;
    }
    var stSel = document.getElementById('as-anim-state');
    if (stSel && currentMeta && currentMeta.stateFrames) {
      stSel.innerHTML = Object.keys(currentMeta.stateFrames).map(function (k) {
        return '<option value="' + k + '">' + k + '</option>';
      }).join('');
    }
    animFrame = 0;
    drawPreviewFrame();
    if (metaOut) metaOut.textContent = JSON.stringify({ spec: currentSpec, spriteSheet: currentMeta }, null, 2);
  }

  function refreshCatalog() {
    if (!catalogBox) return;
    api('/api/audit').then(function (r) {
      if (!r.data.ok) {
        catalogBox.innerHTML = '<p style="color:#f6ad55">' + (r.data.message || 'Offline') + '</p>';
        return;
      }
      var d = r.data;
      catalogBox.innerHTML =
        '<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin-bottom:10px">'
        + '<div style="background:#0d1320;padding:8px;border-radius:8px"><b>' + d.totalManifestAssets + '</b><br><small>Manifest</small></div>'
        + '<div style="background:#0d1320;padding:8px;border-radius:8px"><b>' + d.missingFiles.length + '</b><br><small>Missing</small></div>'
        + '<div style="background:#0d1320;padding:8px;border-radius:8px"><b>' + d.duplicateGroups.length + '</b><br><small>Duplicates</small></div>'
        + '<div style="background:#0d1320;padding:8px;border-radius:8px"><b>' + d.unusedAssets.length + '</b><br><small>Unused</small></div>'
        + '</div>'
        + '<div style="font-size:11px;color:#9bb6db;max-height:140px;overflow:auto">'
        + (d.unusedAssets.length ? 'Unused: ' + d.unusedAssets.slice(0, 12).join(', ') : 'All assets referenced.')
        + '</div>';
    });
  }

  function switchTab(id) {
    activeTab = id;
    ['prompt', 'import', 'anim', 'dir16', 'catalog'].forEach(function (t) {
      var p = document.getElementById('as-tab-' + t);
      if (p) p.hidden = (t !== id);
    });
    if (id === 'catalog') refreshCatalog();
  }

  function ensureModal() {
    if (modal) return;
    modal = document.createElement('div');
    modal.id = 'asset-studio-modal';
    modal.hidden = true;
    modal.style.cssText = 'position:fixed;inset:0;z-index:10000;background:rgba(5,8,15,0.92);display:flex;align-items:center;justify-content:center;padding:12px;';

    var card = document.createElement('div');
    card.style.cssText = 'width:min(1140px,97vw);max-height:92vh;overflow:auto;background:#101624;border:1px solid #2b6cb0;border-radius:14px;padding:14px;color:#eef5ff;font-family:system-ui,sans-serif;';

    var hdr = document.createElement('div');
    hdr.style.cssText = 'display:flex;justify-content:space-between;align-items:center;border-bottom:1px solid #1e2d47;padding-bottom:8px;margin-bottom:10px;';
    hdr.innerHTML = '<h2 style="margin:0;font-size:16px">' + (isAr() ? 'استوديو إنتاج الأصول 2.5D (محلي ومجاني)' : 'Asset Production Studio 2.5D (Free & Local)') + '</h2>';
    var closeBtn = document.createElement('button');
    closeBtn.type = 'button';
    closeBtn.className = 'primary';
    closeBtn.textContent = isAr() ? 'إغلاق' : 'Close';
    closeBtn.onclick = function () { modal.hidden = true; };
    hdr.appendChild(closeBtn);
    card.appendChild(hdr);

    statusEl = document.createElement('div');
    statusEl.style.cssText = 'font-size:12px;padding:6px 10px;background:#090d16;border-radius:8px;margin-bottom:10px;color:#68d391;';
    card.appendChild(statusEl);

    var nav = document.createElement('div');
    nav.style.cssText = 'display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px;';
    [['prompt', 'Prompt Generator'], ['import', 'Universal Importer'], ['anim', 'Animation & Sheets'], ['dir16', '16-Direction'], ['catalog', 'Catalog & Audit']].forEach(function (pair) {
      var b = document.createElement('button');
      b.type = 'button';
      b.textContent = pair[1];
      b.onclick = function () { switchTab(pair[0]); };
      nav.appendChild(b);
    });
    card.appendChild(nav);

    var layout = document.createElement('div');
    layout.style.cssText = 'display:grid;grid-template-columns:1.2fr 1fr;gap:12px;';

    var left = document.createElement('div');
    left.innerHTML =
      // Prompt Generator Tab
      '<div id="as-tab-prompt">'
      + '<label style="display:block;font-size:12px;margin-bottom:6px">Prompt<textarea id="as-prompt" rows="3" placeholder="Dark fantasy cyan shadow knight hunter, obsidian steel armor..." style="width:100%;margin-top:4px"></textarea></label>'
      + '<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:8px">'
      + '<label style="font-size:12px">Category<select id="as-cat" style="width:100%;margin-top:4px">' + CATEGORIES.map(function (c) { return '<option value="' + c + '">' + c + '</option>'; }).join('') + '</select></label>'
      + '<label style="font-size:12px">Size (px)<input id="as-size" type="number" min="96" max="512" step="32" value="256" style="width:100%;margin-top:4px"></label>'
      + '</div>'
      + '<button id="as-btn-gen" type="button" class="primary">Generate Local 2.5D Asset</button>'
      + '</div>'
      // Universal Importer Tab
      + '<div id="as-tab-import" hidden>'
      + '<input id="as-file-input" type="file" accept=".png,.jpg,.jpeg,.webp,.bmp,.gif,.tif,.tiff,.zip,.glb,.gltf,.fbx,.obj,.blend" multiple style="margin-bottom:8px">'
      + '<div style="display:flex;gap:10px;flex-wrap:wrap;font-size:12px;margin-bottom:8px">'
      + '<label><input id="as-rmbg" type="checkbox" checked> Remove BG</label>'
      + '<label><input id="as-crop" type="checkbox" checked> Auto-crop</label>'
      + '<label><input id="as-25d" type="checkbox" checked> 2.5D AO/Rim Lighting</label>'
      + '<label><input id="as-grid" type="checkbox"> Detect Sprite Grid</label>'
      + '</div>'
      + '</div>'
      // Animation & Sprite Sheet Tab
      + '<div id="as-tab-anim" hidden>'
      + '<label style="display:block;font-size:12px;margin-bottom:6px">Animations (Ctrl-click multi)<select id="as-anim-list" multiple size="5" style="width:100%;margin-top:4px">' + ANIM_TYPES.map(function (a) { return '<option value="' + a + '"' + (a === 'idle' || a === 'walk' || a === 'attack' ? ' selected' : '') + '>' + a + '</option>'; }).join('') + '</select></label>'
      + '<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:8px">'
      + '<label style="font-size:12px">Frames/State<input id="as-frames" type="number" min="2" max="16" value="6" style="width:100%"></label>'
      + '<label style="font-size:12px">FPS<input id="as-fps" type="number" min="1" max="30" value="10" style="width:100%"></label>'
      + '</div>'
      + '<button id="as-btn-anim" type="button" class="primary">Generate Sprite Sheet</button>'
      + '</div>'
      // 16-Dir Tab
      + '<div id="as-tab-dir16" hidden>'
      + '<p style="font-size:12px;color:#9bb6db">Generates a 22.5°-step turnaround sheet (identity, dimensions &amp; pivot locked) for characters/enemies/bosses.</p>'
      + '<button id="as-btn-dir16" type="button" class="primary">Generate 16-Direction Sheet</button>'
      + '</div>'
      // Catalog & Audit Tab
      + '<div id="as-tab-catalog" hidden><div id="as-catalog-box"></div></div>'
      // Shared Registration Bar
      + '<hr style="border-color:#1e2d47;margin:12px 0">'
      + '<div style="display:grid;grid-template-columns:1.2fr 0.6fr 0.6fr 0.6fr;gap:6px;margin-bottom:8px">'
      + '<label style="font-size:11px">Slot ID<input id="as-slot-id" type="text" placeholder="prop.custom_1" style="width:100%"></label>'
      + '<label style="font-size:11px">Pivot X<input id="as-pivot-x" type="number" step="0.01" min="0" max="1" value="0.50" style="width:100%"></label>'
      + '<label style="font-size:11px">Pivot Y<input id="as-pivot-y" type="number" step="0.01" min="0" max="1" value="0.92" style="width:100%"></label>'
      + '<label style="font-size:11px">Scale<input id="as-scale" type="number" step="0.1" min="0.1" max="5" value="1.0" style="width:100%"></label>'
      + '</div>'
      + '<div style="display:flex;gap:8px;flex-wrap:wrap">'
      + '<label style="font-size:12px;display:flex;align-items:center;gap:4px"><input id="as-overwrite" type="checkbox"> Version/Replace existing</label>'
      + '<button id="as-btn-reg" type="button" class="primary">Register in manifest.json</button>'
      + '<button id="as-btn-dl" type="button">Export PNG</button>'
      + '</div>'
      + '<pre id="as-meta" style="background:#090d16;border:1px solid #1e2d47;border-radius:8px;padding:8px;font-size:10px;max-height:130px;overflow:auto;color:#b8d4f5;margin-top:8px"></pre>';

    var right = document.createElement('div');
    right.innerHTML =
      '<div style="display:flex;gap:8px;align-items:center;margin-bottom:6px;font-size:12px">'
      + '<label><input id="as-play" type="checkbox" checked> Play</label>'
      + '<select id="as-anim-state" style="flex:1"></select>'
      + '<button id="as-btn-checker" type="button">Checker</button>'
      + '</div>';
    previewCanvas = document.createElement('canvas');
    previewCanvas.width = 360;
    previewCanvas.height = 360;
    previewCanvas.style.cssText = 'width:100%;height:auto;border:1px solid #2b4c7e;border-radius:10px;background:#090d16;display:block;';
    previewCtx = previewCanvas.getContext('2d');
    right.appendChild(previewCanvas);

    layout.appendChild(left);
    layout.appendChild(right);
    card.appendChild(layout);
    modal.appendChild(card);
    document.body.appendChild(modal);

    metaOut = document.getElementById('as-meta');
    catalogBox = document.getElementById('as-catalog-box');

    document.getElementById('as-btn-checker').onclick = function () { checkerOn = !checkerOn; drawPreviewFrame(); };
    document.getElementById('as-anim-state').onchange = function () { animFrame = 0; drawPreviewFrame(); };
    document.getElementById('as-fps').onchange = startAnimLoop;
    document.getElementById('as-pivot-x').oninput = drawPreviewFrame;
    document.getElementById('as-pivot-y').oninput = drawPreviewFrame;

    document.getElementById('as-btn-gen').onclick = function () {
      api('/api/generate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          prompt: document.getElementById('as-prompt').value,
          category: document.getElementById('as-cat').value,
          size: Number(document.getElementById('as-size').value) || 256,
        }),
      }).then(function (r) {
        if (r.data.ok) setAsset(r.data.dataUrl, null, r.data.spec);
        else metaOut.textContent = JSON.stringify(r.data, null, 2);
      });
    };

    document.getElementById('as-file-input').onchange = function (ev) {
      var file = ev.target.files && ev.target.files[0];
      if (!file) return;
      var reader = new FileReader();
      reader.onload = function () {
        api('/api/import', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            filename: file.name,
            dataBase64: reader.result,
            removeBg: document.getElementById('as-rmbg').checked,
            autoCrop: document.getElementById('as-crop').checked,
            enhance25d: document.getElementById('as-25d').checked,
            detectGrid: document.getElementById('as-grid').checked,
          }),
        }).then(function (r) {
          if (r.data.ok && r.data.dataUrl) setAsset(r.data.dataUrl, r.data.detectedGrid, r.data.spec);
          else metaOut.textContent = JSON.stringify(r.data, null, 2);
        });
      };
      reader.readAsDataURL(file);
    };

    document.getElementById('as-btn-anim').onclick = function () {
      if (!currentDataUrl) return;
      var sel = document.getElementById('as-anim-list');
      var anims = Array.prototype.slice.call(sel.selectedOptions || []).map(function (o) { return o.value; });
      api('/api/animate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          dataBase64: currentDataUrl,
          animations: anims.length ? anims : ['idle'],
          framesPerState: Number(document.getElementById('as-frames').value) || 6,
          fps: Number(document.getElementById('as-fps').value) || 10,
        }),
      }).then(function (r) {
        if (r.data.ok) { setAsset(r.data.dataUrl, r.data.spriteSheet, currentSpec); startAnimLoop(); }
        else metaOut.textContent = JSON.stringify(r.data, null, 2);
      });
    };

    document.getElementById('as-btn-dir16').onclick = function () {
      if (!currentDataUrl) return;
      api('/api/directions16', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ dataBase64: currentDataUrl, directions: 16 }),
      }).then(function (r) {
        if (r.data.ok) setAsset(r.data.dataUrl, r.data.spriteSheet, currentSpec);
        else metaOut.textContent = JSON.stringify(r.data, null, 2);
      });
    };

    document.getElementById('as-btn-reg').onclick = function () {
      if (!currentDataUrl) return;
      api('/api/register', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          slotId: document.getElementById('as-slot-id').value.trim(),
          dataBase64: currentDataUrl,
          category: document.getElementById('as-cat').value,
          pivotX: Number(document.getElementById('as-pivot-x').value),
          pivotY: Number(document.getElementById('as-pivot-y').value),
          scale: Number(document.getElementById('as-scale').value),
          spriteSheet: currentMeta,
          prompt: document.getElementById('as-prompt').value,
          allowOverwrite: document.getElementById('as-overwrite').checked,
        }),
      }).then(function (r) { metaOut.textContent = JSON.stringify(r.data, null, 2); });
    };

    document.getElementById('as-btn-dl').onclick = function () {
      if (!currentDataUrl) return;
      var a = document.createElement('a');
      a.href = currentDataUrl;
      a.download = (document.getElementById('as-slot-id').value.trim() || 'asset') + '.png';
      a.click();
    };

    startAnimLoop();
  }

  function openStudio() {
    ensureModal();
    modal.hidden = false;
    api('/api/health').then(function (r) {
      if (r.data.ok) statusEl.textContent = 'Ready · Free & Local (' + (r.data.libraries || []).join(' + ') + ') · ' + r.data.taxonomyCount + ' asset categories';
      else statusEl.textContent = r.data.message || 'Offline';
    });
  }

  function init() {
    if (typeof document === 'undefined' || !document.querySelector) return;
    var actions = document.querySelector('header .actions');
    if (!actions || document.getElementById('open-asset-studio')) return;
    var btn = document.createElement('button');
    btn.id = 'open-asset-studio';
    btn.type = 'button';
    btn.setAttribute('data-ar', 'استوديو الأصول');
    btn.textContent = isAr() ? 'استوديو الأصول' : 'Asset Studio';
    btn.addEventListener('click', openStudio);
    if (typeof actions.insertBefore === 'function') actions.insertBefore(btn, actions.firstChild || null);
    else if (typeof actions.appendChild === 'function') actions.appendChild(btn);
  }

  if (typeof document !== 'undefined') {
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
    else init();
  }
})();
