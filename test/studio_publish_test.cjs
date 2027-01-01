const assert = require('node:assert/strict');
const {createHash, webcrypto} = require('node:crypto');
const fs = require('node:fs');
const test = require('node:test');
const vm = require('node:vm');

const dir = 'tool/world_editor/';
const html = fs.readFileSync(dir + 'index.html', 'utf8');
const paths = {
  world: 'content/maps/world.json',
  catalog: 'content/gameplay/catalog.json',
  locale: 'content/locale/strings.json',
  engine: 'content/gameplay/engine.json',
  assets: 'content/assets/manifest.json'
};

function fakeGit(initial = {}) {
  const blobs = new Map(), trees = new Map(), commits = new Map();
  const hash = (algorithm, bytes) => createHash(algorithm).update(bytes).digest('hex');
  function blob(bytes) {
    const sha = hash('sha1', bytes);
    blobs.set(sha, bytes);
    return sha;
  }
  function tree(files) {
    const sha = hash('sha1', JSON.stringify([...files]));
    trees.set(sha, files);
    return sha;
  }
  function commit(treeSha, parent) {
    const sha = hash('sha1', treeSha + parent);
    commits.set(sha, {tree: treeSha, parent});
    return sha;
  }
  const state = {head: commit(tree(new Map()), ''), writes: [], afterPatch: null, failBlob: '', beforePatch: null};
  state.put = (path, data) => {
    const files = new Map(trees.get(commits.get(state.head).tree));
    files.set(path, blob(Buffer.isBuffer(data) ? data : Buffer.from(JSON.stringify(data))));
    state.head = commit(tree(files), state.head);
  };
  for (const [kind, value] of Object.entries(initial)) state.put(paths[kind], value);
  state.files = () => trees.get(commits.get(state.head).tree);
  state.read = kind => JSON.parse(blobs.get(state.files().get(paths[kind])).toString());
  state.fetch = async (url, options) => {
    const {method} = options;
    const reply = (data, status = 200) => ({ok: status < 300, status, json: async () => data});
    if (new URL(url).pathname === '/repos/Taedj/Shadow-Gates/contents/' + paths.world) {
      const sha = state.files().get(paths.world);
      const bytes = blobs.get(sha);
      if (method === 'GET') {
        return reply({sha, size: bytes.length, encoding: 'base64', content: bytes.toString('base64')});
      }
      assert.equal(method, 'PUT');
      const body = JSON.parse(options.body);
      if (body.sha !== sha) return reply({}, 409);
      state.put(paths.world, JSON.parse(Buffer.from(body.content, 'base64').toString()));
      if (state.afterPatch) state.afterPatch();
      return reply({content: {sha: state.files().get(paths.world)}});
    }
    assert.ok(url.startsWith('https://api.github.com/repos/Taedj/Shadow-Gates/git/'));
    const path = new URL(url).pathname.split('/git/')[1];
    if (method === 'GET') {
      if (path === 'ref/heads/main') return reply({object: {sha: state.head}});
      const [type, sha] = path.split('/');
      if (type === 'commits') return reply({tree: {sha: commits.get(sha).tree}});
      if (type === 'trees') {
        const id = sha === 'main' ? commits.get(state.head).tree : sha;
        return reply({sha: id, truncated: false, tree: [...trees.get(id)].map(
          ([file, blobSha]) => ({path: file, sha: blobSha, type: 'blob'}))});
      }
      const bytes = blobs.get(sha);
      return reply({sha, size: bytes.length, content: bytes.toString('base64'), encoding: 'base64'});
    }
    const body = JSON.parse(options.body);
    state.writes.push({method, path, body});
    if (path === 'blobs') {
      if (body.encoding === state.failBlob) throw Error('Simulated upload interruption');
      return reply({sha: blob(Buffer.from(body.content, body.encoding === 'base64' ? 'base64' : 'utf8'))});
    }
    if (path === 'trees') {
      const files = new Map(trees.get(body.base_tree));
      for (const entry of body.tree) files.set(entry.path, entry.sha);
      return reply({sha: tree(files)});
    }
    if (path === 'commits') return reply({sha: commit(body.tree, body.parents[0])});
    assert.equal(path, 'refs/heads/main');
    assert.equal(body.force, false);
    if (state.beforePatch) state.beforePatch();
    if (commits.get(body.sha).parent !== state.head) return reply({}, 422);
    state.head = body.sha;
    if (state.afterPatch) state.afterPatch();
    return reply({object: {sha: state.head}});
  };
  return state;
}

function draftStorage() {
  const entries = new Map();
  return {
    get length() { return entries.size; },
    key(index) { return [...entries.keys()][index]; },
    getItem(key) { return entries.get(key) ?? null; },
    setItem(key, value) { entries.set(key, value); },
    removeItem(key) { entries.delete(key); }
  };
}

function draftDatabaseForTests() {
  const records = new Map();
  return {
    records,
    open() {
      const request = {result: {
        transaction() {
          const transaction = {objectStore: () => ({
            getAllKeys: () => ({result: [...records.keys()]}),
            get: key => ({result: structuredClone(records.get(key))}),
            put: (data, key) => {
              records.set(key, structuredClone(data));
              return {result: key};
            },
            delete: key => ({result: records.delete(key)}),
          })};
          queueMicrotask(() => transaction.oncomplete());
          return transaction;
        },
      }};
      queueMicrotask(() => request.onsuccess());
      return request;
    },
  };
}

function editor(git, {world = false, storage = draftStorage(), indexedDB} = {}) {
  const elements = new Map();
  const canvas = new Proxy({
    measureText: () => ({width: 50}),
    createRadialGradient: () => ({addColorStop() {}})
  }, {get: (target, key) => target[key] ?? (() => {})});
  const element = () => ({
    classList: {toggle() {}, add() {}, remove() {}}, style: {}, textContent: '', children: [],
    options: [], parentElement: {}, dataset: {}, clientWidth: 844, clientHeight: 390,
    set innerHTML(markup) {
      this.markup = markup;
      for (const [, id] of markup.matchAll(/\bid="([^"]+)"/g)) elements.set(id, element());
    },
    setAttribute() {}, addEventListener() {},
    add(option) {
      if (!this.options.length) this.value = option.value;
      this.options.push(option);
    },
    getContext: () => canvas, checkValidity: () => true,
    replaceChildren() { this.children = []; this.options = []; },
    append(...children) { this.children.push(...children); },
    querySelectorAll() { return [element(), element(), element()]; },
    pause() {},
    showModal() { this.open = true; },
    close() { this.open = false; }
  });
  for (const [, id] of html.matchAll(/\bid="([^"]+)"/g)) elements.set(id, element());
  elements.get('map-name-dialog').dataset.reservedKeys = html.match(/data-reserved-keys="([^"]+)"/)[1];
  const modes = [...html.matchAll(/data-mode="([^"]+)"/g)].map(([, mode]) => ({
    ...element(), dataset: {mode}
  }));
  const catalogTabs = [...html.matchAll(/data-cat-tab="([^"]+)"/g)].map(([, catTab]) => ({
    ...element(), dataset: {catTab}
  }));
  const assetTypes = [...html.matchAll(/data-asset-cat="([^"]+)"[^>]*>([^<]+)/g)].map(([, assetCat, label]) => ({
    ...element(), dataset: {assetCat}, textContent: label
  }));
  for (const [, tag] of html.matchAll(/<(input\b[^>]+)>/g)) {
    const input = elements.get(tag.match(/\bid="([^"]+)"/)?.[1]);
    if (!input) continue;
    for (const [, key, value] of tag.matchAll(/(min|max|type|placeholder)="([^"]+)"/g)) input[key] = value;
    for (const [, lang, value] of tag.matchAll(/data-help-(en|ar)="([^"]+)"/g)) {
      input.dataset[lang === 'en' ? 'helpEn' : 'helpAr'] = value;
    }
  }
  const ready = [];
  const ctx = vm.createContext({
    structuredClone, TextDecoder, TextEncoder, atob, btoa, AbortSignal, Blob, setTimeout, clearTimeout,
    document: {
      getElementById: id => elements.get(id), createElement: element, querySelector: element,
      querySelectorAll(selector) {
        if (selector === '[data-mode]') return modes;
        if (selector === '[data-cat-tab]') return catalogTabs;
        if (selector === '[data-asset-cat]') return assetTypes;
        return [];
      }
    },
    window: {localStorage: storage, indexedDB, addEventListener: (event, fn) => { if (event === 'DOMContentLoaded') ready.push(fn); }},
    requestAnimationFrame() {}, fetch: git.fetch, location: {protocol: 'file:', pathname: '/index.html'},
    crypto: webcrypto,
    Image: class {
      async decode() {
        if (!this.src.startsWith('data:image/png;base64,iVBOR')) throw Error('invalid image');
        this.naturalWidth = this.naturalHeight = 1;
      }
    },
    ResizeObserver: class { observe() {} },
    Option: class { constructor(text, value) { this.text = text; this.value = value; } remove() {} },
    prompt: () => 'shadow_forest'
  });
  if (!world) Object.assign(ctx, {
    $: id => elements.get(id), mode: 'scene', gitEnabled: true, active: () => null,
    githubToken: 'fake-token', githubBusy: false, studioPublishing: false,
    requestAccess: (_auto, fn) => { ctx.resumeWithToken = fn; }, updateGitControls() {},
    status() {}, tr: en => en
  });
  const scripts = [...html.matchAll(/<script src="([^"?]+)/g)].map(match => match[1]);
  for (const name of world ? scripts : ['studio.js', 'hud_studio.js', 'engine_studio.js', 'play_and_merge.js']) {
    vm.runInContext(fs.readFileSync(dir + name, 'utf8'), ctx, {filename: name});
  }
  return {
    run: expression => vm.runInContext(expression, ctx),
    element: id => elements.get(id),
    modes,
    catalogTabs,
    wire: () => ready.forEach(fn => fn()),
    grant: () => { ctx.githubToken = 'fake-token'; return ctx.resumeWithToken(); }
  };
}

test('Builder matches Dart merge decisions and requires explicit deletion choices', () => {
  const ui = editor(fakeGit());
  const fixture = JSON.parse(fs.readFileSync('test/fixtures/engine/merge.json', 'utf8'));
  ui.run(`const {base, local, remote} = ${JSON.stringify(fixture)};
    const conflicts = [];
    const merged = threeWayMerge(base, local, remote, [], conflicts);`);
  assert.deepEqual(JSON.parse(ui.run('JSON.stringify(merged)')), fixture.merged);
  const conflicts = structuredClone(ui.run('conflicts'));
  assert.deepEqual(conflicts.map(({path, local, remote}) => ({
    path, kind: local === undefined ? 'delete_modify' : remote === undefined ? 'modify_delete' : 'modify_modify'
  })), fixture.conflicts);
  ui.run('let result; openMergeDialog(base, local, remote, value => result = value)');
  const rows = ui.element('merge-conflicts-body').children;
  const apply = ui.element('merge-apply-btn');
  rows[0].onchange({target: {value: 'remote'}});
  rows[1].onchange({target: {value: 'local'}});
  apply.onclick();
  assert.equal(ui.run('result'), undefined);
  rows[2].onchange({target: {value: 'remote'}});
  apply.onclick();
  assert.deepEqual(JSON.parse(ui.run('JSON.stringify(result)')), {
    ...fixture.merged, strings: fixture.remote.strings, objects: {}
  });
});

test('all mode buttons open without editing documents and a new outfit selects the base slot', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  assert.equal(ui.modes.length, 8);
  for (const button of ui.modes) {
    button.onclick();
    assert.equal(ui.run('mode'), button.dataset.mode);
    assert.equal(ui.element('inspector').hidden, ['catalogs', 'prefabs', 'waves', 'quests'].includes(button.dataset.mode));
    assert.equal(ui.element('play-sim-btn').hidden, button.dataset.mode !== 'prefabs');
    assert.equal(ui.run('hasEdits() || hasStudioEdits()'), false);
  }
  ui.run('mode = "assets"; selectedAnimState = "walk"');
  ui.element('asset-add').onclick();
  ui.element('asset-type').value = 'characters';
  ui.element('asset-type').onchange();
  ui.element('asset-target').value = 'outfit';
  ui.element('asset-target').onchange();
  ui.element('asset-slug').value = 'walk';
  ui.element('asset-form').onsubmit({preventDefault() {}});
  assert.ok(ui.element('asset-error').textContent);
  ui.element('asset-slug').value = 'shadow_forest';
  ui.element('asset-form').onsubmit({preventDefault() {}});
  assert.equal(ui.run('activeSlotKey()'), 'char.hunter.novice.shadow_forest');
});

test('balance sidebar switches the document and export action with the selected table', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.modes.find(button => button.dataset.mode === 'catalogs').onclick();
  assert.equal(ui.catalogTabs.length, 6);
  for (const tab of ui.catalogTabs) {
    tab.onclick();
    const name = tab.dataset.catTab;
    assert.equal(ui.element('cat-pane-' + name).hidden, false);
    assert.equal(ui.element('catalog-export').hidden, name === 'locale');
    assert.equal(ui.element('locale-export').hidden, name !== 'locale');
    assert.ok(ui.element('workspace-source').textContent.startsWith(name === 'locale' ? 'strings.json' : 'catalog.json'));
  }
  assert.equal(ui.run('hasStudioEdits()'), false);
});

test('shared hitboxes update linked placements, detach, survive history and export with terrain', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run('selected = "city_main_guild_hall"; refresh()');
  ui.element('add-body').onclick();
  ui.element('share-hitbox').onclick();
  const id = ui.run('zones()[zoneIndex].templateId');
  assert.match(id, /^shape_/);
  ui.run('mode = "scene"; selected = "city_main_plaza_fountain"; refresh()');
  ui.element('shared-hitbox').onchange({target: {value: id}});
  assert.equal(ui.run('zones().filter(z => z.templateId).length'), 2);
  ui.run('const beforeShape = snapshot(); zones()[zoneIndex].radius = 1.25; commit(beforeShape)');
  assert.equal(ui.run('zones().filter(z => z.radius === 1.25).length'), 2);
  ui.run('restore(past, future); restore(future, past)');
  assert.equal(ui.run('zones()[0].radius'), 1.25);
  ui.element('share-hitbox').onclick();
  assert.equal(ui.run('zones()[zoneIndex].templateId'), undefined);
  ui.element('zone-role').value = 'terrain';
  ui.element('zone-role').onchange();
  ui.element('zone-surface').onchange({target: {value: 'ice'}});
  const pkg = JSON.parse(ui.run('packageText(3)'));
  assert.equal(pkg.schemaVersion, 6);
  assert.equal(pkg.maps.city_main.solids.at(-1).surface, 'ice');
  assert.equal(pkg.maps.city_main.solids[0].templateId, id);
  assert.equal(ui.run('validateDelivery(JSON.parse(packageText(3)).maps)'), '');
  ui.run('zones().at(-1).surface = "bad"');
  assert.equal(ui.run('packageText(4)'), null);
});

test('class and gear editing preserves linked sets and names after simulated GitHub reopen', async () => {
  const catalog = JSON.parse(fs.readFileSync('test/fixtures/engine/designs.json', 'utf8'));
  catalog.classDesigns.warden.extra = 'keep';
  const git = fakeGit({catalog});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadStudioDocuments()');
  ui.run('mode = "catalogs"; catalogTab = "designs"; renderCatalogsStudio()');
  const pane = ui.element('cat-pane-designs');
  const card = pane.children[1];
  card.oninput({target: {dataset: {key: 'attackPct'}, type: 'number', value: '25'}});
  assert.equal(pane.children[3].children.at(-1).disabled, true);
  card.children[1].onclick();
  assert.equal(ui.run('Object.keys(catalogData.classDesigns).length'), 2);
  pane.children[2].children[2].onclick();
  for (const edit of ['c.classDesigns.warden.unlockLevel = 2', 'c.gearSets.dusk.pieces = 9',
    'delete c.gearSets.dusk', 'c.gearDesigns.blade.rarity = "common"']) {
    assert.throws(() => ui.run('{ const c = structuredClone(catalogData); ' + edit + '; validateCatalogDraft(c) }'));
  }
  await ui.run('commitStudioDocument("catalog", studioBases.get("catalog"))');
  const reopened = editor(git);
  await reopened.run('loadStudioDocuments()');
  catalog.classDesigns.warden.attackPct = 25;
  catalog.revision++;
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(catalogData)')), catalog);
});

test('timed Gate, map event and quick menu survive one engine publish and recheck the target world', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const engine = JSON.parse(fs.readFileSync('test/fixtures/engine/encounter.json', 'utf8'));
  engine.systemMessages = [{id: 'hello', titleAr: 'أهلا', titleEn: 'Hello', bodyAr: 'سافر', bodyEn: 'Travel'}];
  const git = fakeGit({world, engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('mode = "waves"; renderWavesStudio()');
  ui.element('wave-shape').onchange({target: {value: 'lanes'}});
  ui.element('wave-entrance').onchange({target: {value: 'city_main/plaza'}});
  ui.element('wave-open').oninput({target: {value: '5'}});
  ui.element('wave-closed').oninput({target: {value: '2'}});
  assert.match(ui.element('wave-cycle').textContent, /7/);
  ui.run('mode = "prefabs"; engineSubTab = "hud"; renderPrefabsStudio()');
  ui.element('hud-theme').onchange({target: {value: 'frost'}});
  ui.element('hud-menu').onchange({target: {value: 'trade'}});
  ui.run('mode = "quests"; selectedStoryTab = "messages"; renderQuestsStudio()');
  const edit = (key, value, type) => {
    const card = ui.element('quests-editor').children[0];
    card.querySelector = () => null;
    card.oninput({target: {dataset: {sm: key}, type, value}});
  };
  edit('eventTrigger', 'map', 'select-one');
  edit('eventMap', 'city_main', 'select-one');
  edit('eventKeys', '2', 'number');
  assert.equal(ui.run('locationInUse("city_main", "plaza")'), true);
  for (const edit of ['c.waves.e.entrance.openSeconds = 0', 'c.waves.e.entrance.spawnId = "gone"',
    'c.waves.e.entrance.spawnId = "north_gate_arrival"',
    'c.systemMessages[0].eventKeys = 200', 'c.menuOrder = "other"', 'c.hudTheme = "wrong"']) {
    assert.throws(() => ui.run('{ const c = structuredClone(engineData); ' + edit + '; validateEngineDraft(c) }'));
  }
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  const saved = git.read('engine');
  assert.equal(saved.waves.e.entrance.openSeconds, 5);
  assert.equal(saved.waves.e.layout, 'lanes');
  assert.equal(saved.menuOrder, 'trade');
  assert.equal(saved.hudTheme, 'frost');
  assert.equal(saved.systemMessages[0].eventKeys, 2);
});

test('collision shows radius axes for ellipses and a separate width for walls', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run(`active().solids = [
    {type: 'ellipse', points: [[10, 10]], radius: 2, radiusY: 3},
    {type: 'wall', points: [[10, 10], [20, 10]], radius: 1}
  ]; selectZone(0)`);
  assert.equal(ui.element('width-wrap').hidden, true);
  assert.equal(ui.element('zone-ellipse-wrap').hidden, false);
  ui.element('zone-rx').valueAsNumber = 4;
  ui.element('zone-rx').onchange();
  const ellipse = JSON.parse(ui.run('packageText(4)')).maps.city_main.solids[0];
  assert.equal(ellipse.radius, 4);
  assert.equal(ellipse.radiusY, 3);
  assert.equal(ui.run('validate(maps)'), '');

  ui.run('selectZone(1)');
  assert.equal(ui.element('width-wrap').hidden, false);
  assert.equal(ui.element('zone-ellipse-wrap').hidden, true);
  assert.equal(ui.element('zone-size').value, 2);
});

test('gate progression hides legacy Mythic metadata and preserves it when publishing', async () => {
  const catalog = {schemaVersion: 1, revision: 4, gates: {
    e: {label: 'E', unlockLevel: 0, prevClears: 0, waves: 4, mythicPct: 8}
  }};
  const git = fakeGit({catalog});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('mode = "catalogs"; renderCatalogsStudio()');
  const row = ui.element('catalog-gates-body').children[0];
  assert.match(row.markup, /data-f="waves"/);
  assert.doesNotMatch(row.markup, /mythicPct/);

  ui.run('wireStudioEvents()');
  ui.element('catalog-gates-body').oninput({target: {dataset: {g: 'e', f: 'waves'}, value: '5'}});
  await ui.run('publishStudio("catalog")');
  assert.deepEqual(git.read('catalog').gates.e, {...catalog.gates.e, waves: 5});
});

test('sparse skills reopen, validate before writing and preserve unrelated fields', async () => {
  const engine = {
    schemaVersion: 1, revision: 4, skills: {skill_slash: {cooldown: 0.6}},
    notes: {label: 'Keep "this" & <that>'}
  };
  const git = fakeGit({engine});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  assert.equal(ui.run('hasStudioEdits()'), false);
  assert.equal(ui.run('htmlText(engineData.notes.label)'), 'Keep &quot;this&quot; &amp; &lt;that&gt;');
  ui.run('engineData.skills.skill_slash.cooldown = 0');
  await ui.run('publishStudio("engine")');
  assert.deepEqual(git.writes, []);
  ui.run('engineData.skills.skill_slash.cooldown = 0.8');
  await ui.run('publishStudio("engine")');
  assert.equal(git.read('engine').revision, 5);
  assert.deepEqual(git.read('engine').notes, engine.notes);
  assert.deepEqual(git.read('engine').skills, {skill_slash: {cooldown: 0.8}});
});

test('startup and door rendering leave the active Android world valid and clean', () => {
  const ui = editor(fakeGit(), {world: true});
  const before = ui.run('JSON.stringify(maps)');
  ui.wire();
  ui.run('mode = "gameplay"; refresh(); renderDoorLinker()');
  assert.equal(ui.run('JSON.stringify(maps)'), before);
  assert.equal(ui.run('validate(maps)'), '');
  assert.equal(ui.run('hasEdits()'), false);
});

test('Scene drags the selected arrival when it overlaps a gate and undoes only that move', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run(`
    active().objects.city_main_north_gate = [0.2, -17.6];
    active().spawns.north_gate_arrival = [0.2, -17.6];
    selected = 'north_gate_arrival';
    canvas.getBoundingClientRect = () => ({left: 0, top: 0});
    canvas.setPointerCapture = () => {};
    refresh();
  `);
  const canvas = ui.element('canvas');
  const [clientX, clientY] = ui.run('projection().screen(position())');
  const event = {button: 0, pointerId: 1, clientX, clientY};
  canvas.onpointerdown(event);
  canvas.onpointermove({...event, clientX: clientX + ui.run('projection().scale')});
  canvas.onpointerup(event);
  assert.equal(ui.run('selected'), 'north_gate_arrival');
  const city = JSON.parse(ui.run('packageText(46)')).maps.city_main;
  assert.deepEqual(city.spawns.north_gate_arrival, [1.2, -17.6]);
  assert.deepEqual(city.objects.city_main_north_gate, [0.2, -17.6]);
  ui.element('undo').onclick();
  assert.equal(ui.run('position()[0]'), 0.2);
});

test('Scene resolves inherited variants, orders equal-depth props by ID and hides parked art', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run(`
    mapId = 'wilderness_north';
    active().objects = {
      wilderness_north_old_tree: [-22, 9],
      wilderness_north_boulder: [4, 9],
      wilderness_north_trail_marker: [100, 100]
    };
    const images = [];
    ctx.drawImage = img => images.push(img.src);
    for (const key of ['prop.gnarled_oak', 'prop.tree', 'prop.rock', 'prop.banner']) {
      pendingUploads.set(key, {dataUrl: key});
      studioImgCache.set(key, {url: key, img: {src: key, naturalWidth: 8, naturalHeight: 8}});
    }
    drawArtAndZones(p => p, 10);
  `);
  assert.deepEqual([...ui.run('images')], ['prop.rock', 'prop.gnarled_oak']);
  ui.run(`
    images.length = 0;
    active().objects = Object.fromEntries(Object.entries(active().objects).reverse());
    drawArtAndZones(p => p, 10);
  `);
  assert.deepEqual([...ui.run('images')], ['prop.rock', 'prop.gnarled_oak']);
});

test('portal art stays dedicated and uses the transform of the image actually drawn', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run(`
    active().objects = {city_main_gate_portal: [0, -3.8]};
    const images = [];
    ctx.drawImage = (image, ...args) => images.push(args);
    pendingUploads.set('prop.gatearch', {dataUrl: 'generic'});
    studioImgCache.set('prop.gatearch', {url: 'generic', img: {naturalWidth: 1, naturalHeight: 1}});
    const portal = 'prop.hub_portal';
    assetManifest.assets[portal] = {file: 'content/assets/files/gate.png', bytes: 25, scale: 2, anchorY: 0.4};
    drawArtAndZones(p => p, 10);
  `);
  assert.equal(ui.run('images.length'), 0);
  ui.run('gateArt.naturalWidth = gateArt.naturalHeight = 8; drawArtAndZones(p => p, 10)');
  const check = (height, anchor) => {
    const [x, y, w, h] = ui.run('images.at(-1)');
    assert.ok(Math.abs(h - height) < 1e-6 && Math.abs(w - height) < 1e-6);
    assert.ok(Math.abs(y + anchor * height) < 1e-6 && Math.abs(x + w / 2) < 1e-6);
  };
  check(58, 0.96);
  ui.run(`
    Object.assign(studioImgCache.get(portal).img, {naturalWidth: 8, naturalHeight: 8});
    drawArtAndZones(p => p, 10);
  `);
  check(116, 0.4);
  ui.run(`
    delete assetManifest.assets[portal];
    pendingUploads.set(portal, {dataUrl: 'staged'});
    studioImgCache.set(portal, {url: 'staged', img: {naturalWidth: 8, naturalHeight: 8}});
    drawArtAndZones(p => p, 10);
  `);
  check(58, 0.85);
});

test('city terrain on a second map uses the attached city fallback and the correct framing', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run(`
    mapId = 'wilderness_north';
    active().rules = {terrain: 'city'};
    cityArt.naturalWidth = 2;
    const citySlot = 'world.city_main.bg';
    assetManifest.assets[citySlot] = {file: 'art/city.png', bytes: 25};
    const url = studioImageUrl(citySlot);
    studioImgCache.set(citySlot, {url, img: {src: url, naturalWidth: 2, naturalHeight: 2}});
    const calls = [];
    ctx.drawImage = (image, ...args) => calls.push([image.src, ...args]);
    drawCity(0, 0, 100, 100);
  `);
  const [source, ...frame] = ui.run('calls[0]');
  assert.equal(source, 'https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/art/city.png');
  assert.deepEqual(frame.map(Math.round), [-4, -14, 108, 138]);
  ui.run("active().rules.terrain = 'stone'");
  assert.equal(ui.run('drawCity(0, 0, 100, 100)'), false);
});

test('Scene opens object art in Assets and preserves object, image and collision scales independently', async () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.element('scene-asset').onclick();
  assert.equal(ui.run('activeAssetKey()'), 'prop.north_gate');
  assert.equal(ui.run('hasEdits() || hasStudioEdits()'), false);
  ui.modes.find(button => button.dataset.mode === 'scene').onclick();
  ui.element('add-object').onclick();
  for (const [id, value] of Object.entries({x: 6, y: 2, scale: 2, 'rotation-x': 90, 'rotation-y': 30, rotation: -90})) {
    ui.element(id).valueAsNumber = value;
    ui.element(id).onchange();
  }
  ui.element('add-body').onclick();
  ui.modes.find(button => button.dataset.mode === 'scene').onclick();
  ui.element('scene-asset').onclick();
  const key = 'prop.city_main_prop_1';
  assert.equal(ui.run('mode'), 'assets');
  assert.equal(ui.run('activeAssetKey()'), key);
  assert.equal(ui.element('asset-support').hidden, true);
  const file = Object.assign(new Blob([Buffer.from('89504e470d0a1a0a', 'hex')]), {name: 'oak.png'});
  await ui.element('asset-file').onchange({target: {files: [file]}});
  ui.element('asset-anchor-x').value = 0.25;
  ui.element('asset-anchor-y').value = 0.75;
  ui.element('asset-scale').value = 1.5;
  ui.element('asset-scale').oninput();
  ui.run('let exported; downloadJson = (_, data) => exported = data');
  ui.element('asset-export-manifest').onclick();
  const entry = ui.run('exported.assets')[key];
  assert.deepEqual([entry.anchorX, entry.anchorY, entry.scale], [0.25, 0.75, 1.5]);
  ui.modes.find(button => button.dataset.mode === 'scene').onclick();
  ui.run(`
    const image = studioImgCache.get('prop.city_main_prop_1').img;
    image.naturalWidth = 20;
    image.naturalHeight = 10;
    const draws = [];
    ctx.translate = (x, y) => draws.push([x, y]);
    ctx.transform = (...matrix) => draws.push(matrix);
    ctx.drawImage = (img, ...args) => draws.push(args);
    drawArtAndZones(p => [p[0] * 10, p[1] * 6.6], 10);
  `);
  const [base, orientation, rect] = JSON.parse(ui.run('JSON.stringify(draws.slice(-3))'));
  assert.deepEqual(base, [60, 13.2]);
  assert.deepEqual(orientation.map(n => Number(n.toFixed(6))), [-0.366667, -0.866025, 0.635085, -0.5, 0, 0]);
  assert.deepEqual(rect, [-49.5, -74.25, 198, 99]);
  assert.deepEqual(JSON.parse(ui.run('JSON.stringify(worldZone(zones()[0]))')).points, [[6, 2]]);
  assert.equal(ui.run('worldZone(zones()[0]).radius'), 3);
  const world = ui.run('packageText(46)');
  const reopened = editor(fakeGit(), {world: true});
  reopened.wire();
  reopened.element('file').files = [new Blob([world])];
  await reopened.element('file').onchange();
  assert.deepEqual(JSON.parse(reopened.run('packageText(47)')).maps, JSON.parse(world).maps);
  ui.element('delete-object').onclick();
  assert.equal(ui.run('zones().length'), 0);
  ui.element('add-object').onclick();
  assert.equal(ui.run('selected'), 'city_main_prop_2');
  assert.equal(ui.run('pendingUploads.size'), 1);
});

test('revision comparison preserves drafts and requires an Android report', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const git = fakeGit({world, assets: {schemaVersion: 1, revision: 7, assets: {}}});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('maps.city_main.objects.city_main_north_gate[0] = 2');
  const panel = ui.element('delivery-revisions');
  panel.open = true;
  panel.ontoggle();
  const line = id => ui.element('revision-' + id).textContent;
  assert.match(line('draft'), /Map 13 · Assets 7 · Map edited/);
  assert.match(line('device'), /Unknown/);
  const check = ui.element('revision-check');
  await check.onclick();
  assert.match(line('dev'), /No dev index/);
  const dev = {schemaVersion: 1, channel: 'dev', revision: 2, bundleId: 'sample-2',
    worldRevision: 13, manifestRevision: 7, minBuildCode: 12, sourceCommit: git.head,
    files: [{path: paths.world}, {path: paths.assets}]};
  git.put('channels/dev.json', dev);
  git.put(paths.world, {...world, revision: 14});
  await check.onclick();
  assert.match(line('published'), /Map 14 · Assets 7/);
  assert.match(line('draft'), /Map 13/);
  assert.match(line('dev'), /#2 · Map 13 · Assets 7 · Build ≥ 12 · Schema 1/);
  assert.equal(ui.element('revision-dev').title, dev.sourceCommit);
  assert.match(line('device'), /Unknown/);
  const input = ui.element('revision-report');
  const report = {report: 'sg-dev-v1', buildCode: 12, bundleId: 'sample-2',
    revision: 2, worldRevision: 13, manifestRevision: 7};
  for (const change of [{revision: 1}, {manifestRevision: 6}, {worldRevision: 14},
                        {buildCode: 11}, {bundleId: 'sample-1'}]) {
    input.value = JSON.stringify({...report, ...change});
    input.oninput();
    assert.match(line('device'), /Differs from dev/);
  }
  input.value = JSON.stringify(dev);
  input.oninput();
  assert.match(line('device'), /Invalid Android report/);
  input.value = JSON.stringify(report);
  input.oninput();
  assert.match(line('device'), /Matches dev/);
  git.put('channels/dev.json', {...dev, worldRevision: undefined, manifestRevision: undefined});
  await check.onclick();
  assert.doesNotMatch(line('device'), /Matches dev|Differs from dev/);
  git.put('channels/dev.json', dev);
  await check.onclick();
  ui.run('arabic = true; refresh()');
  assert.match(line('device'), /يطابق التطوير/);
  git.put('channels/dev.json', {...dev, channel: 'prod'});
  await check.onclick();
  assert.match(line('dev'), /تعذّر التحقق/);
  assert.doesNotMatch(line('device'), /يطابق التطوير/);
  input.value = '';
  input.oninput();
  assert.match(line('device'), /غير معروف/);
  assert.equal(ui.run('remoteWorld.revision'), 13);
  assert.equal(ui.run('maps.city_main.objects.city_main_north_gate[0]'), 2);
  assert.equal(git.writes.length, 0);
});

function routeFields(ui, id) {
  const row = ui.element('door-linker-list').children.find(item => item.children[0]?.textContent === id);
  assert.ok(row, 'missing gate ' + id);
  const [gate, map, spawn, radius, actions] = row.children;
  return {gate, map: map.children[0], spawn: spawn.children[0], radius: radius.children[0],
    preview: actions.children[0], unlink: actions.children[1]};
}

function changeField(field, value) {
  field.value = value;
  field.onchange();
}

test('multiple portals on bundled maps support same-map and cross-map travel without a third map', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const git = fakeGit({world});
  const storage = draftStorage();
  const ui = editor(git, {world: true, storage});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  const selectMap = id => ui.element('map').onchange({target: {value: id}});
  const add = kind => ui.element('add-' + kind + '-btn').onclick();
  add('spawn');
  add('spawn');
  const local = 'city_main_gate_1';
  const remote = 'city_main_gate_2';
  add('gate');
  changeField(routeFields(ui, local).map, 'city_main');
  changeField(routeFields(ui, local).spawn, 'city_main_spawn_2');
  const fields = routeFields(ui, local);
  fields.radius.valueAsNumber = 1.25;
  fields.radius.onchange();
  routeFields(ui, local).preview.onclick();
  assert.equal(ui.run('selected'), 'city_main_spawn_2');
  ui.element('delete-spawn-btn').onclick();
  assert.match(ui.element('status').textContent, /Relink gate first/);
  assert.notDeepEqual(ui.run('active().spawns.city_main_spawn_1'), ui.run('active().spawns.city_main_spawn_2'));
  selectMap('wilderness_north');
  add('spawn');
  selectMap('city_main');
  add('gate');
  changeField(routeFields(ui, remote).map, 'wilderness_north');
  changeField(routeFields(ui, remote).spawn, 'wilderness_north_spawn_1');
  routeFields(ui, remote).preview.onclick();
  assert.equal(ui.run('mapId'), 'wilderness_north');
  assert.equal(ui.run('selected'), 'wilderness_north_spawn_1');
  add('gate');
  changeField(routeFields(ui, 'wilderness_north_gate_1').map, 'city_main');
  changeField(routeFields(ui, 'wilderness_north_gate_1').spawn, 'city_main_spawn_1');
  assert.equal(ui.run('validateDelivery(maps)'), '');
  const recovered = editor(git, {world: true, storage});
  recovered.wire();
  await recovered.run('loadPublishedWorld()');
  recovered.run('listWorldDrafts(); restoreWorldDraft()');
  assert.equal(recovered.run('JSON.parse(packageText(99)).schemaVersion'), 5);
  await ui.run('updateGitControls(); publishWorld()');
  const published = git.read('world');
  assert.equal(published.schemaVersion, 5);
  assert.equal(Object.keys(published.maps).length, 2);
  assert.deepEqual(published.maps.city_main.doors[local],
    {targetMapId: 'city_main', targetSpawnId: 'city_main_spawn_2', radius: 1.25});
  assert.equal(published.maps.city_main.doors[remote].targetSpawnId, 'wilderness_north_spawn_1');
  assert.deepEqual(published, JSON.parse(fs.readFileSync('test/fixtures/engine/portal_routes.json', 'utf8')));
  const fresh = editor(git, {world: true});
  fresh.wire();
  await fresh.run('loadPublishedWorld()');
  assert.equal(routeFields(fresh, local).spawn.value, 'city_main_spawn_2');
  routeFields(fresh, local).unlink.onclick();
  assert.equal(fresh.run('active().doors.city_main_gate_1'), undefined);
  fresh.element('undo').onclick();
  assert.equal(routeFields(fresh, local).map.value, 'city_main');
});

test('new maps publish with round-trip gates, survive reload and reject blocked routes', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const git = fakeGit({world});
  const storage = draftStorage();
  const ui = editor(git, {world: true, storage});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  ui.element('add-map-btn').onclick();
  assert.equal(ui.run('mapId'), 'shadow_forest');
  assert.equal(ui.run('validateDelivery(maps)'), '');
  assert.equal(ui.element('export').disabled, false);
  ui.run('updateGitControls()');
  assert.equal(ui.element('github-publish').disabled, false);
  assert.equal(storage.length, 1);
  const recovered = editor(git, {world: true, storage});
  recovered.wire();
  await recovered.run('loadPublishedWorld()');
  recovered.run('listWorldDrafts(); restoreWorldDraft()');
  assert.equal(recovered.run('mapId'), 'shadow_forest');
  assert.equal(recovered.run('active().doors.shadow_forest_gate.targetMapId'), 'city_main');
  ui.element('add-spawn-btn').onclick();
  ui.run('mode = "gameplay"; refresh()');
  ui.element('add-gate-btn').onclick();
  changeField(routeFields(ui, 'shadow_forest_gate_1').map, 'city_main');
  assert.ok(ui.run('active().doors.shadow_forest_gate_1'));
  ui.element('undo').onclick();
  assert.equal(ui.run('active().doors.shadow_forest_gate_1'), undefined);
  ui.element('redo').onclick();
  ui.run('active().doors.shadow_forest_gate_1.radius = 100');
  assert.equal(ui.run('packageText(99)'), null);
  ui.run('active().doors.shadow_forest_gate_1.radius = 2; active().solids = [{type:"circle", points:[[0,0]],radius:2}]');
  assert.equal(ui.run('packageText(99)'), null);
  ui.run('active().solids = []; updateGitControls()');
  await ui.run('publishWorld()');
  const published = git.read('world');
  assert.equal(published.schemaVersion, 5);
  assert.equal(published.revision, world.revision + 1);
  assert.equal(published.maps.city_main.doors.to_shadow_forest.targetMapId, 'shadow_forest');
  assert.equal(published.maps.shadow_forest.doors.shadow_forest_gate.targetSpawnId, 'from_shadow_forest');
  assert.deepEqual(published.maps.wilderness_north, world.maps.wilderness_north);
  assert.ok(published.maps.shadow_forest.spawns.shadow_forest_spawn_1);
  assert.deepEqual(published, JSON.parse(fs.readFileSync('test/fixtures/engine/three_maps.json', 'utf8')));
  const reopened = editor(git, {world: true});
  reopened.wire();
  await reopened.run('loadPublishedWorld()');
  assert.equal(reopened.run('remoteWorld.revision'), published.revision);
  reopened.element('map').onchange({target: {value: 'shadow_forest'}});
  assert.equal(reopened.run('active().doors.shadow_forest_gate.targetMapId'), 'city_main');
  reopened.run('globalThis.confirm = () => true; deleteCustomMap()');
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(maps)')), world.maps);
  reopened.element('undo').onclick();
  assert.equal(reopened.run('mapId'), 'shadow_forest');
});

test('duplicating a map copies local portals and attached collision and publishes a two-way link', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/three_maps.json', 'utf8'));
  const git = fakeGit({world});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  ui.element('map').onchange({target: {value: 'shadow_forest'}});
  ui.run(`
    active().rules.speed = 0.85;
    active().solids.push({type: 'circle', points: [[0, 0]], radius: 0.6, objectId: 'shadow_forest_tree'});
    placeGate(active(), 'local_portal', [14, 12], mapId, 'start');
    globalThis.prompt = () => 'shadow_forest_copy';
  `);
  const source = JSON.parse(ui.run('JSON.stringify(active())'));
  ui.element('duplicate-map-btn').onclick();
  assert.equal(ui.run('mapId'), 'shadow_forest_copy');
  const copy = JSON.parse(ui.run('JSON.stringify(active())'));
  assert.deepEqual(copy.size, source.size);
  assert.deepEqual(copy.spawns, source.spawns);
  assert.deepEqual(copy.solids, source.solids);
  assert.equal(copy.rules.speed, 0.85);
  assert.deepEqual(copy.objects.shadow_forest_tree.position, source.objects.shadow_forest_tree.position);
  assert.equal(copy.doors.shadow_forest_gate, undefined);
  assert.equal(copy.doors.local_portal.targetMapId, 'shadow_forest_copy');
  assert.equal(copy.doors.shadow_forest_copy_gate.targetMapId, 'shadow_forest');
  assert.equal(ui.run('maps.shadow_forest.doors.local_portal.targetMapId'), 'shadow_forest');
  assert.equal(ui.run('maps.shadow_forest.doors.to_shadow_forest_copy.targetSpawnId'), 'start');
  assert.ok(ui.run('packageText(15)'));
  ui.element('undo').onclick();
  assert.deepEqual(JSON.parse(ui.run('JSON.stringify(active())')), source);
  ui.element('redo').onclick();
  ui.run('updateGitControls()');
  await ui.run('publishWorld()');
  assert.equal(git.read('world').revision, world.revision + 1);
  assert.deepEqual(git.read('world'), JSON.parse(fs.readFileSync('test/fixtures/engine/duplicate_map.json', 'utf8')));
  const fresh = editor(git, {world: true});
  fresh.wire();
  await fresh.run('loadPublishedWorld()');
  fresh.element('map').onchange({target: {value: 'shadow_forest_copy'}});
  assert.deepEqual(JSON.parse(fresh.run('JSON.stringify(active())')), copy);
  fresh.run('globalThis.confirm = () => true; deleteCustomMap()');
  assert.deepEqual(JSON.parse(fresh.run('JSON.stringify(maps.shadow_forest)')), source);
});

test('custom landmarks round-trip as schema 6 (build 17+) and publish to main', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/three_maps.json', 'utf8'));
  const git = fakeGit({world});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  ui.element('map').onchange({target: {value: 'shadow_forest'}});
  const submit = (x, y) => {
    ui.element('landmark-x').valueAsNumber = x;
    ui.element('landmark-y').valueAsNumber = y;
    ui.element('landmark-form').onsubmit({preventDefault() {}});
  };
  const list = ui.element('landmark-list');
  ui.element('new-landmark').onclick();
  ui.element('landmark-en').value = 'Hill';
  ui.element('landmark-ar').value = 'التلة';
  submit(99, 0);
  assert.ok(ui.element('landmark-error').textContent);
  assert.equal(list.children.length, 0);
  submit(12, 0);
  list.children[0].onclick();
  ui.element('landmark-copy').onclick();
  ui.element('landmark-always').checked = true;
  submit(-8, 0);
  list.children[1].onclick();
  ui.element('landmark-en').value = 'Camp';
  ui.element('landmark-ar').value = 'المخيم';
  submit(-9, 0);
  const pkg = JSON.parse(ui.run('packageText(15)'));
  assert.equal(pkg.schemaVersion, 6);
  assert.deepEqual(pkg.maps.shadow_forest.landmarks,
    JSON.parse(fs.readFileSync('test/fixtures/engine/landmarks.json', 'utf8')));
  await ui.run('updateGitControls()');
  assert.equal(ui.element('github-publish').disabled, false);
  await ui.run('publishWorld()');
  assert.equal(git.read('world').schemaVersion, 6);
  assert.deepEqual(git.read('world').maps.shadow_forest.landmarks,
    JSON.parse(fs.readFileSync('test/fixtures/engine/landmarks.json', 'utf8')));
  const fresh = editor(git, {world: true});
  fresh.wire();
  fresh.element('file').files = [new Blob([JSON.stringify(pkg)])];
  await fresh.element('file').onchange();
  assert.deepEqual(JSON.parse(fresh.run('packageText(15)')), pkg);
  for (let i = 0; i < 2; i++) {
    list.children[0].onclick();
    ui.element('landmark-delete').onclick();
  }
  assert.equal(ui.run('JSON.parse(packageText(16)).schemaVersion'), 5);
  ui.element('undo').onclick();
  assert.equal(list.children.length, 1);
  ui.element('redo').onclick();
  assert.equal(list.children.length, 0);
});

test('duplicate map converts original placements and cancels without changing the world', async () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  const before = ui.run('JSON.stringify(maps)');
  ui.run('globalThis.prompt = () => "city_main"');
  ui.element('duplicate-map-btn').onclick();
  assert.equal(ui.run('JSON.stringify(maps)'), before);
  ui.run('globalThis.prompt = () => "city_copy"');
  ui.element('duplicate-map-btn').onclick();
  assert.equal(ui.run('mapId'), 'city_copy');
  assert.equal(ui.run('active().rules.terrain'), 'city');
  assert.equal(ui.run('active().objects.city_main_gate_portal.skin'), 'hub_portal');
  assert.equal(ui.run('active().objects.city_main_north_gate.kind'), 'gateArch');
  assert.ok(ui.run('packageText(1)'));
});

test('a legacy extra spawn stays in the draft until removed and blocks both delivery paths', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const git = fakeGit({world});
  const storage = draftStorage();
  const ui = editor(git, {world: true, storage});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  ui.run('const previous = snapshot(); maps.city_main.spawns.city_main_spawn_1 = [4, 5]; selected = "city_main_spawn_1"; commit(previous)');
  assert.equal(storage.length, 1);
  assert.equal(ui.element('export').disabled, true);
  assert.equal(ui.run('packageText(99)'), null);
  await ui.run('updateGitControls(); publishWorld()');
  assert.deepEqual(git.read('world'), world);
  ui.element('delete-spawn-btn').onclick();
  assert.equal(ui.element('export').disabled, false);
  assert.equal(ui.run('validateDelivery(maps)'), '');
  ui.element('undo').onclick();
  assert.equal(ui.element('export').disabled, true);
});

test('legacy door files reopen for explicit correction and preserve the reviewed GitHub base', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  world.maps.city_main.doors = {
    city_main_north_gate: {targetMapId: 'shadow_forest', targetSpawnId: 'start', radius: 2},
    orphan: {radius: 4},
  };
  const git = fakeGit({world});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  assert.equal(ui.run('remoteWorld.revision'), world.revision);
  ui.run('mode = "gameplay"; refresh()');
  const panel = ui.element('door-linker-list');
  assert.equal(panel.children.length, 2);
  panel.children[0].onclick();
  await ui.run('updateGitControls(); publishWorld()');
  assert.deepEqual(git.read('world'), world);
  assert.equal(ui.run('packageText(99)'), null);
  ui.element('undo').onclick();
  assert.deepEqual(JSON.parse(ui.run('JSON.stringify(maps.city_main.doors)')), world.maps.city_main.doors);
  ui.element('redo').onclick();
  panel.children[0].onclick();
  git.afterPatch = () => { throw Error('Response lost'); };
  await ui.run('updateGitControls(); publishWorld()');
  await ui.run('updateGitControls(); publishWorld()');
  assert.equal(ui.run('remoteWorld.revision'), world.revision + 1);
  assert.equal(ui.run('hasEdits()'), false);
  delete world.maps.city_main.doors;
  assert.deepEqual(git.read('world').maps, world.maps);
});

test('gameplay controls serialize weather and speed and reopen a project edit', async () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.element('map').onchange({target: {value: 'wilderness_north'}});
  ui.run('mode = "gameplay"; refresh()');
  const speed = ui.element('speed');
  const [capability] = JSON.parse(fs.readFileSync(dir + 'capabilities.generated.json', 'utf8')).capabilities;
  assert.equal(speed.value, capability.default);
  assert.equal(speed.title, capability.helpEn);
  ui.run('arabic = true; refresh()');
  assert.equal(speed.title, capability.helpAr);
  const weather = ui.element('weather');
  weather.value = 'snow';
  weather.onchange();
  speed.valueAsNumber = 0.85;
  speed.onchange();
  const data = JSON.parse(ui.run('packageText(9)'));
  assert.deepEqual(data.maps.wilderness_north.rules, {weather: 'snow', speed: 0.85});
  assert.equal(ui.run('validate(maps)'), '');
  data.maps.wilderness_north.rules.speed = 1.1;
  ui.element('file').files = [new Blob([JSON.stringify(data)])];
  await ui.element('file').onchange();
  assert.equal(ui.element('merge-dialog').open, true);
  assert.equal(Number(speed.value), 0.85);
  ui.element('merge-conflicts-body').children[0].onchange({target: {value: 'remote'}});
  ui.element('merge-apply-btn').onclick();
  assert.equal(Number(speed.value), 1.1);
  assert.equal(ui.run('hasEdits()'), false);
});

test('reopening an edited map restores its base and keeps other tabs and tokens separate', async () => {
  const storage = draftStorage();
  const git = fakeGit();
  const original = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const north = original.maps.wilderness_north;
  north.rules = {...north.rules, speed: 1};
  const open = async () => {
    const ui = editor(git, {world: true, storage});
    ui.wire();
    ui.element('file').files = [new Blob([JSON.stringify(original)])];
    await ui.element('file').onchange();
    ui.element('map').onchange({target: {value: 'wilderness_north'}});
    ui.run('mode = "gameplay"; refresh()');
    return ui;
  };
  const ui = await open();
  ui.run('githubToken = "private-session-value"');
  assert.equal(storage.length, 0);
  const speed = ui.element('speed');
  speed.valueAsNumber = 0.85;
  speed.onchange();
  const key = storage.key(0);
  assert.ok(!storage.getItem(key).includes('private-session-value'));
  const edited = JSON.parse(ui.run('packageText(revision)'));
  assert.deepEqual(edited.maps, {
    ...original.maps,
    wilderness_north: {...north, rules: {...north.rules, speed: 0.85}}
  });
  ui.element('undo').onclick();
  assert.equal(storage.length, 0);
  assert.equal(ui.run('hasEdits()'), false);
  ui.element('redo').onclick();
  const saved = storage.getItem(key);
  const reopened = editor(git, {world: true, storage});
  reopened.wire();
  reopened.element('draft-restore').onclick();
  assert.equal(reopened.run('mapId'), 'wilderness_north');
  assert.deepEqual(JSON.parse(reopened.run('packageText(revision)')), edited);
  assert.equal(storage.length, 2);
  reopened.element('undo').onclick();
  assert.equal(reopened.run('hasEdits()'), false);
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(maps)')), original.maps);
  assert.equal(storage.getItem(key), saved);
  north.rules.speed = 1.1;
  original.revision++;
  const external = await open();
  assert.equal(external.element('speed').value, 1.1);
  external.element('draft-list').value = key;
  external.element('draft-restore').onclick();
  assert.equal(external.element('merge-dialog').open, true);
  external.element('merge-close-btn').onclick();
  assert.equal(external.element('speed').value, 1.1);
  assert.equal(storage.getItem(key), saved);
  external.element('speed').valueAsNumber = 0.9;
  external.element('speed').onchange();
  north.rules.speed = 1.2;
  original.revision++;
  original.maps.city_main.objects.city_main_gate_portal = [98, 98];
  external.element('file').files = [new Blob([JSON.stringify(original)])];
  await external.element('file').onchange();
  external.element('merge-conflicts-body').children[0].onchange({target: {value: 'local'}});
  external.element('merge-apply-btn').onclick();
  assert.equal(external.element('speed').value, 0.9);
  assert.deepEqual(JSON.parse(external.run('JSON.stringify(maps.city_main)')), original.maps.city_main);
  external.element('undo').onclick();
  assert.equal(external.run('hasEdits()'), false);
  assert.deepEqual(JSON.parse(external.run('JSON.stringify(maps)')), original.maps);
});

test('recovered GitHub draft reviews new edits before publishing against the current blob', async () => {
  const storage = draftStorage();
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const north = world.maps.wilderness_north;
  north.rules = {...north.rules, speed: 1};
  const git = fakeGit({world});
  const first = editor(git, {world: true, storage});
  first.wire();
  await first.run('loadPublishedWorld()');
  first.element('map').onchange({target: {value: 'wilderness_north'}});
  first.element('speed').valueAsNumber = 0.9;
  first.element('speed').onchange();
  north.rules.speed = 1.2;
  world.revision++;
  world.maps.city_main.objects.city_main_gate_portal = [100, 100];
  git.put(paths.world, world);
  const head = git.head;
  const reopened = editor(git, {world: true, storage});
  reopened.wire();
  await reopened.run('loadPublishedWorld()');
  reopened.element('github-auto').checked = true;
  reopened.element('draft-restore').onclick();
  assert.equal(reopened.element('github-auto').checked, false);
  const rows = reopened.element('merge-conflicts-body').children;
  assert.equal(rows.length, 1);
  rows[0].onchange({target: {value: 'local'}});
  reopened.element('merge-apply-btn').onclick();
  assert.equal(git.head, head);
  assert.equal(reopened.run('remoteWorld.sha'), git.files().get(paths.world));
  await reopened.run('githubToken = "fake-token"; updateGitControls(); publishWorld()');
  north.rules.speed = 0.9;
  assert.deepEqual(git.read('world').maps, world.maps);
  assert.equal(reopened.run('hasEdits()'), false);
  assert.equal(storage.length, 1);
});

test('unavailable draft storage leaves the map editable and exportable', () => {
  const storage = draftStorage();
  storage.setItem = () => { throw Error('Quota exceeded'); };
  const ui = editor(fakeGit(), {world: true, storage});
  ui.wire();
  ui.element('add-object').onclick();
  assert.equal(ui.element('draft-warning').hidden, false);
  assert.ok(JSON.parse(ui.run('packageText(1)')).maps.city_main.objects.city_main_prop_1);
});

test('a competing wilderness speed edit requires review and the next write uses the reviewed SHA', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const north = world.maps.wilderness_north;
  north.rules = {...north.rules, speed: 1};
  const git = fakeGit({world});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  assert.equal(ui.run('remoteWorld.revision'), world.revision);
  ui.run('maps.wilderness_north.rules.speed = 0.9; updateGitControls()');
  north.rules.speed = 1.2;
  world.maps.city_main.objects.city_main_gate_portal = [100, 100];
  world.revision++;
  git.put(paths.world, world);
  await ui.run('publishWorld()');
  assert.equal(ui.element('merge-dialog').open, true);
  assert.equal(ui.element('merge-apply-btn').disabled, true);
  const rows = ui.element('merge-conflicts-body').children;
  assert.equal(rows.length, 1);
  rows[0].onchange({target: {value: 'local'}});
  ui.element('merge-apply-btn').onclick();
  assert.equal(ui.run('remoteWorld.sha'), git.files().get(paths.world));
  assert.equal(git.read('world').maps.wilderness_north.rules.speed, 1.2);
  git.afterPatch = () => { throw Error('Response lost'); };
  await ui.run('updateGitControls(); publishWorld()');
  const committed = git.head;
  await ui.run('updateGitControls(); publishWorld()');
  assert.equal(git.head, committed);
  assert.equal(ui.run('hasEdits()'), false);
  assert.equal(git.read('world').revision, world.revision + 1);
  north.rules.speed = 0.9;
  assert.deepEqual(git.read('world').maps, world.maps);

  // Restore the reviewed source at a new revision so Android can accept it.
  north.rules.speed = 1.2;
  ui.element('file').files = [new Blob([JSON.stringify(world)])];
  await ui.element('file').onchange();
  assert.equal(ui.run('hasEdits()'), true);
  assert.equal(ui.run('remoteWorld.sha'), git.files().get(paths.world));
  git.afterPatch = null;
  await ui.run('updateGitControls(); publishWorld()');
  assert.equal(ui.run('hasEdits()'), false);
  assert.deepEqual(git.read('world'), {...world, revision: world.revision + 2});
});

test('opt-in Gate waves validate prefab references, spawn limits and boss phases', async () => {
  const engine = JSON.parse(fs.readFileSync('test/fixtures/engine/encounter.json', 'utf8'));
  engine.waves.e.enabled = false;
  const git = fakeGit({engine});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('mode = "waves"; renderWavesStudio()');
  ui.element('wave-enabled').onchange({target: {checked: true}});
  ui.element('wave-seed').oninput({target: {value: '47'}});
  assert.match(ui.element('wave-layout').textContent, /47/);
  ui.run('validateEngineDraft(engineData)');
  assert.equal(ui.run('effectivePrefab(engineData.prefabs, "enemy.scout").speed'), 3);
  assert.throws(() => ui.run(`{const copy = structuredClone(engineData);
    copy.prefabs["enemy.bow"].inherits = "enemy.scout"; validateEngineDraft(copy)}`), /inheritance/);
  for (const edit of ['gate.layoutSeed = -1', 'gate.bossPhases = [0.1, 0.6]', 'gate.waves[0].maxAlive = 0',
    'gate.bossId = "enemy.scout"', 'gate.waves[0].enemies[0].id = "gone"']) {
    assert.throws(() => ui.run(`{const copy = structuredClone(engineData); const gate = copy.waves.e;
      ${edit}; validateEngineDraft(copy)}`), /encounter/);
  }
  await ui.run('publishStudio("engine")');
  assert.deepEqual(git.read('engine').waves.e, {...engine.waves.e, enabled: true});
});

test('variant edits and retirement preserve live references and block broken previews', async () => {
  const engine = JSON.parse(fs.readFileSync('test/fixtures/engine/encounter.json', 'utf8'));
  const git = fakeGit({engine});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('let arabic = false; mode = "prefabs"; selectedPrefabId = "enemy.bow"; refreshEngineStudio()');
  ui.element('eng-variant').onclick();
  assert.equal(ui.run('selectedPrefabId'), 'enemy.bow_variant');
  const edit = (pf, value, type) => ui.element('prefabs-editor').children[0].oninput({
    target: {dataset: {pf}, value, type, checked: value}
  });
  edit('baseHp', '43', 'number');
  ui.run('selectedPrefabId = "enemy.bow"; refreshEngineStudio()');
  edit('inherits', 'enemy.bow_variant', 'select-one');
  ui.run('openPlaySimulator()');
  assert.match(ui.run('studioNotice.text'), /inheritance/);
  assert.equal(ui.run('simState'), null);
  edit('inherits', '', 'select-one');
  edit('speed', '6', 'number');
  edit('retired', true, 'checkbox');
  ui.element('eng-del-item').onclick();
  assert.match(ui.run('studioNotice.text'), /Reassign/);
  ui.run('renderWavesStudio()');
  assert.doesNotMatch(ui.element('waves-editor').children[0].markup, /value="enemy\.bow"/);
  assert.equal(ui.run('effectivePrefab(engineData.prefabs,"enemy.bow_variant").speed'), 6);
  assert.equal(ui.run('effectivePrefab(engineData.prefabs,"enemy.bow_variant").baseHp'), 43);
  await ui.run('publishStudio("engine")');
  assert.equal(git.read('engine').prefabs['enemy.bow'].retired, true);
  assert.deepEqual(git.read('engine').waves, engine.waves);
});

test('bind a custom action, select a HUD preset, enable a quest and reopen the shared engine', async () => {
  const expected = JSON.parse(fs.readFileSync('test/fixtures/engine/gameplay.json', 'utf8'));
  const engine = structuredClone(expected);
  engine.skillBindings = {};
  engine.hudPreset = 'standard';
  delete engine.hudAnchors;
  delete engine.largeActionLabels;
  engine.quests[0].enabled = false;
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const git = fakeGit({engine, world});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('let arabic = false; mode = "prefabs"; engineSubTab = "skills"; selectedSkillId = "ice"; renderPrefabsStudio()');
  ui.element('skill-binding').onchange({target: {value: 'storm'}});
  assert.equal(ui.run('simSkillCfg("skill_storm", {}).damagePct'), 165);
  ui.element('eng-del-item').onclick();
  assert.equal(ui.run('engineData.skills.ice.cooldown'), 2);
  ui.run('engineSubTab = "hud"; renderPrefabsStudio()');
  ui.element('hud-preset').onchange({target: {value: 'reversed'}});
  ui.element('hud-large').onchange({target: {checked: true}});
  const canvas = ui.element('hud-stage');
  canvas.getBoundingClientRect = () => ({left: 0, top: 0, width: 844, height: 390});
  canvas.setPointerCapture = () => {};
  const stick = ui.run('hudPreview(844, 390, engineData)[0]');
  canvas.onpointerdown({clientX: stick.x, clientY: stick.y, pointerId: 1});
  canvas.onpointermove({clientX: stick.inset + 0.06 * (844 - stick.inset * 2),
    clientY: stick.inset + 0.95 * (390 - stick.inset * 2), pointerId: 1});
  canvas.onlostpointercapture({pointerId: 1});
  assert.throws(() => ui.run('validateHud({hudAnchors:{primary:[0,2]}})'), /HUD/);
  ui.run('mode = "quests"; selectedStoryTab = "quests"; renderQuestsStudio()');
  ui.element('quests-editor').children[0].oninput({target: {type: 'checkbox', checked: true, dataset: {qf: 'enabled'}}});
  assert.match(ui.element('quest-preview').textContent, /Explore/);
  for (const change of ['copy.quests[0].rewardGold = -1', 'copy.quests[0].requiresQuest = "road"',
    'copy.quests[1].id = "pass"', 'copy.skillBindings.slash = "ice"', 'copy.prefabs.guide.messageId = "gone"',
    'copy.systemMessages[0].rewardCrystals = -1', 'copy.systemMessages[0].metric = "missing"']) {
    assert.throws(() => ui.run(`{const copy = structuredClone(engineData); ${change}; validateEngineDraft(copy)}`));
  }
  await ui.run('publishStudio("engine")');
  const reopened = editor(git);
  await reopened.run('loadStudioDocuments()');
  const saved = JSON.parse(reopened.run('JSON.stringify(engineData)'));
  assert.deepEqual(saved, {...expected, revision: 9, waves: {}});
});

test('patrol rank counter survives a Builder edit and reopen against the isolated world', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const expected = read('engine');
  const engine = structuredClone(expected);
  engine.revision--;
  engine.quests[0].metric = 'clearGates';
  delete engine.quests[0].gateRank;
  const git = fakeGit({world: read('world'), engine, catalog: read('catalog')});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; mode = "quests"; selectedStoryTab = "quests"; renderQuestsStudio()');
  const edit = (qf, value) => ui.element('quests-editor').children[0].oninput({
    target: {dataset: {qf}, value, type: 'select-one'}
  });
  edit('metric', 'clearGateRank');
  assert.match(ui.element('quest-preview').textContent, /Rank E/);
  edit('gateRank', 's');
  assert.match(ui.element('quest-preview').textContent, /Rank S/);
  edit('gateRank', '');
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /gateRank/);
  edit('metric', 'clearGates');
  assert.equal(ui.run('Object.hasOwn(engineData.quests[0], "gateRank")'), false);
  edit('metric', 'clearGateRank');
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  assert.deepEqual(git.read('engine'), expected);
  const reopened = editor(git);
  await reopened.run('loadStudioDocuments()');
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(engineData.quests)')), expected.quests);
});

test('private dungeon creation, room editing, reporting and removal round trip through Scene and Waves', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const engine = read('engine');
  engine.waves.e.dungeon.future = {preserve: true};
  delete engine.waves.e.entrance.alternatives;
  delete engine.waves.e.entrance.guide;
  engine.waves.e.waves[0].future = 4;
  const git = fakeGit({world: read('world'), engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; globalThis.prompt = () => "sunken_pass"; globalThis.confirm = () => true');
  ui.element('add-dungeon-btn').onclick();
  assert.equal(ui.run('mapId'), 'sunken_pass');
  assert.equal(ui.run('active().dungeon'), true);
  assert.equal(ui.element('add-gate-btn').disabled, true);
  assert.equal(ui.run('active().doors'), undefined);
  ui.run('globalThis.prompt = () => "pass_copy"');
  ui.element('duplicate-map-btn').onclick();
  assert.equal(ui.run('mapId'), 'pass_copy');
  assert.equal(ui.run('deepEq(maps.pass_copy, maps.sunken_pass)'), true);
  ui.element('delete-map-btn').onclick();
  assert.equal(ui.run('maps.pass_copy'), undefined);
  const target = ui.element('door-linker-list').children[0].children[1].children[0];
  assert.ok(target.options.some(o => o.value === 'wilderness_north'));
  assert.ok(!target.options.some(o => o.value === 'sunken_pass'));
  ui.run('mode = "waves"; refreshEngineStudio()');
  const choose = value => ui.element('dungeon-map').onchange({target: {value}});
  const edit = (dataset, value) => ui.element('waves-editor').oninput({target: {dataset, value, type: 'select-one'}});
  choose('sunken_pass');
  edit({route: 'rescueId'}, 'rescue');
  edit({route: 'rescueMessageId'}, 'patrol.witness');
  assert.match(ui.element('dungeon-preview').textContent, /room_1 .*room_2 .*checkpoint .*boss .*exit .*Detour · rescue/);
  ui.element('waves-editor').onclick({target: {dataset: {copyRoom: '0'}}});
  assert.equal(ui.run('engineData.waves.e.waves[1].future'), 4);
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /distinct/);
  ui.element('waves-editor').onclick({target: {dataset: {delWave: '1'}}});
  edit({wi: '1', wf: 'spawnId'}, 'room_1');
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /distinct/);
  edit({wi: '1', wf: 'spawnId'}, 'room_2');
  ui.run('arabic = true; refreshEngineStudio()');
  assert.match(ui.element('dungeon-preview').textContent, /معاينة المسار/);
  ui.run('arabic = false; mode = "scene"; mapId = "sunken_pass"; selected = "room_1"; refresh()');
  ui.element('delete-spawn-btn').onclick();
  ui.element('delete-map-btn').onclick();
  assert.equal(ui.run('maps.sunken_pass.spawns.room_1[1]'), 14);
  const world = JSON.parse(ui.run('packageText(4)'));
  assert.equal(world.schemaVersion, 6);
  assert.equal(ui.element('github-publish').disabled, true);
  ui.run('mode = "waves"; refreshEngineStudio(); let exported; downloadJson = (_, value) => exported = value');
  choose('');
  assert.equal(ui.run('engineData.waves.e.dungeon.mapId'), 'sunken_pass');
  ui.element('engine-export').onclick();
  const exported = JSON.parse(ui.run('JSON.stringify(exported)'));
  assert.equal(exported.revision, engine.revision + 1);
  assert.equal(ui.run('engineData.revision'), engine.revision);
  assert.deepEqual(exported.waves.e.dungeon.future, {preserve: true});
  assert.equal(exported.waves.e.dungeon.rescueMessageId, 'patrol.witness');
  await assert.rejects(ui.run('commitStudioDocument("engine", studioBases.get("engine"))'), /mapId/);
  const reopened = editor(fakeGit({world, engine: exported}), {world: true});
  reopened.wire();
  await reopened.run('githubToken = "fake-token"; loadPublishedWorld()');
  await reopened.run('loadStudioDocuments()');
  reopened.run('validateEngineDraft(engineData)');
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(engineData.waves.e)')), exported.waves.e);
  reopened.run('mode = "quests"; selectedStoryTab = "quests"; selectedQuestIdx = 2; renderQuestsStudio()');
  const changeMetric = value => reopened.element('quests-editor').children[0].oninput({
    target: {dataset: {qf: 'metric'}, value, type: 'select-one'}
  });
  changeMetric('clearGates');
  changeMetric('reportDungeon');
  assert.equal(reopened.run('engineData.quests[2].gateRank'), 'e');
  reopened.run('validateEngineDraft(engineData)');
  changeMetric('clearGates');
  reopened.run('mode = "waves"; refreshEngineStudio()');
  reopened.element('dungeon-map').onchange({target: {value: ''}});
  assert.equal(reopened.run('engineData.waves.e.dungeon'), undefined);
  reopened.run('validateEngineDraft(engineData)');
});

test('roaming Gate and guide fare round trip with markers, preview and reference guards', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const engine = read('engine');
  const entry = engine.waves.e.entrance;
  entry.future = 1;
  delete entry.guide;
  delete entry.alternatives;
  const git = fakeGit({world: read('world'), engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; mode = "waves"; refreshEngineStudio()');
  const card = () => ui.element('waves-editor').children.find(c => c.markup?.includes('gate-add-spot'));
  const input = (id, value, dataset = {}, checked = false) => card().oninput({target: {dataset, id, value, checked}});
  const choose = (site, field, value) => input('', value, {site, field});
  const click = dataset => card().onclick({target: {dataset}});
  ui.element('gate-add-spot').onclick();
  assert.throws(() => ui.run('validateEngineDraft(engineData)'));
  choose('1', 'location', 'wilderness_north/stone_trail');
  choose('1', 'arrivalId', 'stone_landing');
  choose('1', 'weight', '7');
  click({copySite: '1'});
  choose('2', 'location', 'watch_pass/bridge');
  assert.equal(ui.run('engineData.waves.e.entrance.alternatives[1].weight'), 7);
  assert.equal(ui.run('locationInUse("watch_pass","bridge")'), true);
  assert.equal(ui.run('locationInUse("wilderness_north","stone_landing")'), true);
  assert.match(ui.element('gate-travel-preview').textContent, /stone_trail ×7.*bridge ×7/);
  input('gate-delay', '15');
  ui.element('gate-guide').onchange({target: {value: 'guild.guide'}});
  input('guide-price', '35');
  input('guide-currency', 'gold');
  input('guide-enabled', '', {}, false);
  assert.match(ui.element('gate-travel-preview').textContent, /Walking only/);
  input('guide-enabled', '', {}, true);
  assert.match(ui.element('gate-travel-preview').textContent, /15 s.*35 Gold/);
  for (const change of [
    'e.guide.price = -1', 'e.guide.currency = "keys"', 'e.guide.npcId = "patrol.survivor"',
    'e.alternatives[0].weight = 0', 'e.alternatives[0].arrivalId = "from_pass"',
    'e.alternatives[1].spawnId = "mill"', 'e.closedSeconds = 5', 'e.delaySeconds = -1'
  ]) {
    assert.throws(() => ui.run('{const c = structuredClone(engineData); const e = c.waves.e.entrance; ' +
      change + '; validateEngineDraft(c)}'), /roaming/);
  }
  ui.run('arabic = true; refreshEngineStudio()');
  assert.match(ui.element('gate-travel-preview').textContent, /35 ذهب/);
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  const reopened = editor(git, {world: true});
  await reopened.run('loadStudioDocuments()');
  const saved = JSON.parse(reopened.run('JSON.stringify(engineData.waves.e.entrance)'));
  assert.equal(saved.future, 1);
  assert.deepEqual(saved.guide, {enabled: true, npcId: 'guild.guide', currency: 'gold', price: 35});
  assert.equal(saved.alternatives[0].arrivalId, 'stone_landing');
  assert.equal(saved.alternatives[1].mapId, 'watch_pass');
  click({removeSite: '2'});
  click({removeSite: '1'});
  assert.equal(ui.run('engineData.waves.e.entrance.alternatives.length'), 1);
  ui.element('gate-guide').onchange({target: {value: ''}});
  click({removeSite: '1'});
  assert.equal(ui.run('engineData.waves.e.entrance.alternatives'), undefined);
  ui.run('validateEngineDraft(engineData)');
});

test('Tower rules author an arena, three bands and one exception through export and reopen', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const engine = read('engine');
  delete engine.towerBands;
  const git = fakeGit({world: read('world'), engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; globalThis.prompt = () => "spire"; globalThis.confirm = () => true');
  ui.element('add-dungeon-btn').onclick();
  ui.run('mode = "waves"; refreshEngineStudio()');
  ui.element('engine-sidebar-list').children.find(b => b.textContent.includes('Abyss Tower')).onclick();
  const edit = (tower, value, type = 'number', checked = false) => ui.element('waves-editor').oninput({
    target: {dataset: {tower}, type, value, checked}
  });
  const preview = () => ui.element('tower-preview').textContent;
  assert.match(preview(), /Default floors/);
  ui.element('engine-add-btn').onclick();
  edit('seed', '88');
  edit('arena', 'spire', 'select-one');
  edit('enemySpawns', 'room_2', 'checkbox', true);
  edit('bossSpawnId', 'room_2', 'select-one');
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /distinct/);
  edit('bossSpawnId', 'boss', 'select-one');
  assert.match(preview(), /spire · start · room_1 · room_2 · boss/);
  assert.equal(ui.run('locationInUse("spire", "room_2")'), true);
  ui.run('engineData.towerBands.band_1.future = {keep:true}');
  ui.element('tower-copy').onclick();
  edit('first', '5');
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /Overlaps/);
  edit('first', '6');
  edit('arena', '-', 'select-one');
  edit('rank', 'd', 'select-one');
  edit('layout', 'lanes', 'select-one');
  edit('healPercent', '0');
  assert.match(preview(), /Two rows · 6 pillars · #88/);
  ui.element('tower-copy').onclick();
  edit('last', '1000000');
  edit('difficultyCap', '60');
  edit('rewardCap', '80');
  edit('preview', '1000');
  assert.match(preview(), /Base HP ×17.60.*Heal 0%.*Gold 990/);
  ui.element('tower-exact').onclick();
  edit('gold', '0');
  assert.match(preview(), /band_11 → floor_1000.*Heal 0%.*Gold 0/);
  ui.element('tower-delete').onclick();
  assert.match(preview(), /Gold 990/);
  edit('preview', '30');
  ui.element('tower-exact').onclick();
  edit('rank', 's', 'select-one');
  edit('gold', '600');
  edit('hazards', 'false', 'select-one');
  assert.match(preview(), /signal.sovereign.*No hazards.*Gold 600/);
  ui.run('arabic = true; refreshEngineStudio(); let exported; downloadJson = (_, value) => exported = value');
  assert.match(preview(), /بلا مخاطر.*ذهب 600/);
  ui.element('engine-export').onclick();
  const exported = JSON.parse(ui.run('JSON.stringify(exported)'));
  assert.equal(exported.revision, engine.revision + 1);
  assert.equal(ui.run('engineData.revision'), engine.revision);
  assert.deepEqual(exported.towerBands.band_6.future, {keep: true});
  assert.equal(Object.keys(exported.towerBands).length, 4);
  await assert.rejects(ui.run('commitStudioDocument("engine", studioBases.get("engine"))'), /spire/);
  const world = JSON.parse(ui.run('packageText(8)'));
  const reopened = editor(fakeGit({world, engine: exported}), {world: true});
  reopened.wire();
  await reopened.run('githubToken = "fake-token"; loadPublishedWorld()');
  await reopened.run('loadStudioDocuments()');
  reopened.run('validateEngineDraft(engineData)');
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(engineData.towerBands)')), exported.towerBands);
  assert.equal(reopened.run('resolveTowerFloor(30).band.seed'), 88);
  assert.equal(reopened.run('resolveTowerFloor(30).band.gold'), 600);
  assert.equal(reopened.run('resolveTowerFloor(31).band.gold'), undefined);
});

test('story report alternatives require a report from the same Gate', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const git = fakeGit({world: read('world'), engine: read('engine')});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; mode = "waves"; selectedWaveGate = "s"; refreshEngineStudio()');
  const edit = (route, value) => ui.element('waves-editor').oninput({
    target: {dataset: {route}, type: 'select-one', value}
  });
  edit('trialCampId', '');
  assert.match(ui.element('dungeon-preview').textContent, /Trial RED · signals_lens · up to 8083154 XP/);
  edit('trialQuestId', 'road_chart');
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /report for this rank/);
  edit('trialQuestId', 'signals_lens');
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  assert.equal(git.read('engine').waves.s.dungeon.trialQuestId, 'signals_lens');
  edit('trialQuestId', '');
  assert.equal(ui.run('engineData.waves.s.dungeon.trialXp'), undefined);
});

test('field trial edits preserve unknown fields, block broken camps and round trip', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const engine = read('engine');
  engine.waves.e.dungeon.future = 'preserve';
  const git = fakeGit({world: read('world'), engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; mode = "waves"; refreshEngineStudio()');
  const edit = (route, value, type = 'select-one') => ui.element('waves-editor').oninput({
    target: {dataset: {route}, value, type}
  });
  edit('trialCampId', '');
  assert.equal(ui.run('engineData.waves.e.dungeon.trialXp'), undefined);
  edit('trialCampId', 'abandoned_kiln');
  edit('trialXp', '-1', 'number');
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /trialXp/);
  edit('trialXp', '1800', 'number');
  assert.match(ui.element('dungeon-preview').textContent, /Trial D · abandoned_kiln · up to 1800 XP/);
  assert.throws(() => ui.run(`{
    const copy = structuredClone(engineData);
    copy.waves.e.dungeon.trialCampId = 'missing';
    validateEngineDraft(copy);
  }`), /trial camp/);
  assert.throws(() => ui.run(`{
    const copy = structuredClone(engineData);
    copy.waves.b.entrance.alternatives[0].spawnId = 'shelter';
    validateEngineDraft(copy);
  }`), /roaming Gate b/);
  ui.run('arabic = true; refreshEngineStudio()');
  assert.match(ui.element('dungeon-preview').textContent, /اختبار D/);
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  const reopened = editor(git);
  await reopened.run('loadStudioDocuments()');
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(engineData.waves.e.dungeon)')), {
    ...engine.waves.e.dungeon, trialCampId: 'abandoned_kiln', trialXp: 1800
  });
});

test('dungeon rejects a blocked approach, unsafe door, hidden scout and broken rescue references', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const git = fakeGit({world: read('world'), engine: read('engine')});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false');
  assert.throws(() => ui.run(`{
    const copy = structuredClone(maps);
    copy.ridge_hollow.solids.push({type: 'wall', points: [[-4,-10],[4,-10]], radius: 0.5});
    validateEngineDraft(engineData, copy);
  }`), /Blocked path to warchief/);
  assert.match(ui.run(`{
    const copy = structuredClone(maps);
    placeGate(copy.city_main, 'shortcut', [10, 1], 'ridge_hollow', 'start');
    validateDelivery(copy, true);
  }`), /Door linker/);
  for (const change of [
    'd.survivorId = d.scoutId', 'd.rescueMessageId = "gone"', 'delete d.rescueId',
    'delete gate.entrance', 'd.exitId = d.checkpointId', 'd.mapId = "city_main"'
  ]) {
    assert.throws(() => ui.run('{const c = structuredClone(engineData); const gate = c.waves.e; ' +
      'const d = gate.dungeon; ' + change + '; validateEngineDraft(c)}'), /dungeon|survivor/);
  }
});

test('all eight modes link to bilingual manual chapters without changing a draft', () => {
  const manual = fs.readFileSync(dir + 'manual.html', 'utf8');
  const chapters = new Map();
  for (const [, id, body] of manual.matchAll(/<article id="([^"]+)">([\s\S]*?)<\/article>/g)) {
    assert.equal(chapters.has(id), false);
    assert.match(body, /<section lang="en" dir="ltr">/);
    assert.match(body, /<section lang="ar" dir="rtl">/);
    assert.equal(body.match(/class="check"/g).length, 2);
    chapters.set(id, body);
  }
  for (const [, id] of manual.matchAll(/href="#([^"]+)"/g)) assert.ok(chapters.has(id), id);
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  for (const lang of ['en', 'ar']) {
    ui.run('arabic = ' + (lang === 'ar'));
    for (const button of ui.modes) {
      button.onclick();
      const link = ui.element('workspace-manual').href;
      assert.ok(link.startsWith('manual.html?lang=' + lang + '#'));
      assert.ok(chapters.has(link.split('#')[1]), link);
    }
  }
  assert.equal(ui.run('hasEdits() || hasStudioEdits()'), false);
});

function exampleControls(ui, id) {
  const panel = ui.element(id).children.find(item => item.className === 'eng-card example-panel');
  const [row, preview] = panel.children;
  const [picker, random, use] = row.children;
  return {picker, random, use, preview};
}

test('previewing and shuffling presets is read-only, editable copies survive engine delivery', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const engine = read('engine');
  engine.camps.bell_camp.future = ['keep'];
  const git = fakeGit({world: read('world'), engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('mode = "prefabs"; refreshEngineStudio()');
  const monster = exampleControls(ui, 'prefab-examples');
  const before = monster.preview.textContent;
  monster.random.onclick();
  assert.notEqual(monster.preview.textContent, before);
  assert.equal(ui.run('hasStudioEdits()'), false);
  monster.picker.value = '1';
  monster.picker.onchange();
  assert.match(monster.preview.textContent, /archer.*65/);
  monster.use.onclick();
  const archer = ui.run('selectedPrefabId');
  const captain = exampleControls(ui, 'prefab-examples');
  captain.picker.value = '2';
  captain.use.onclick();
  const boss = ui.run('selectedPrefabId');
  ui.run('arabic = true; mode = "waves"; mapId = "wilderness_north"; refreshEngineStudio()');
  const camp = exampleControls(ui, 'camp-examples');
  assert.match(camp.random.textContent, /عشوائي/);
  camp.random.onclick();
  assert.equal(ui.run('Object.keys(engineData.camps).length'), Object.keys(engine.camps).length);
  camp.use.onclick();
  const id = ui.run('selectedCampId');
  assert.equal(ui.run('engineData.camps[selectedCampId].enabled'), false);
  ui.run('refreshWorkspaceActions()');
  assert.equal(ui.element('workspace-manual').href, 'manual.html?lang=ar#camps');
  assert.match(ui.element('workspace-guide').textContent, /بلا قائد/);
  const [settings, , firstWave] = ui.element('waves-editor').children;
  assert.match(settings.markup, /قائد الحجر/);
  assert.ok(!settings.markup.includes(archer));
  assert.match(firstWave.markup, /رامي الحافة/);
  assert.ok(!firstWave.markup.includes(boss));
  ui.element('wave-boss-id').oninput({target: {value: boss}});
  const edit = (dataset, value) => ui.element('waves-editor').oninput({target: {dataset, value}});
  edit({camp: 'spawnId'}, 'deep_wood');
  exampleControls(ui, 'waves-editor').use.onclick();
  edit({wi: '1', mi: '0', mf: 'id'}, archer);
  assert.ok(ui.element('wave-summary-1').textContent.includes(archer));
  assert.equal(ui.run('encounterExamples[0].enemies[0].id'), 'goblin');
  ui.element('wave-enabled').onchange({target: {checked: true}});
  ui.run('validateEngineDraft(engineData)');
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  const reopened = editor(git, {world: true});
  await reopened.run('loadStudioDocuments()');
  const result = JSON.parse(reopened.run('JSON.stringify(engineData)'));
  assert.deepEqual(result.camps.bell_camp, engine.camps.bell_camp);
  assert.equal(result.camps[id].bossId, boss);
  assert.equal(result.camps[id].waves[1].enemies[0].id, archer);
  assert.equal(result.prefabs[archer].behavior, 'archer');
});

test('an empty mapped rank can start with two rooms without overwriting authored waves', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run('globalThis.prompt = () => "ridge_tunnel"; selectedWaveGate = "c"; delete engineData.waves.c');
  ui.element('add-dungeon-btn').onclick();
  ui.run('mode = "waves"; refreshEngineStudio()');
  ui.element('dungeon-map').onchange({target: {value: 'ridge_tunnel'}});
  const starter = () => ui.element('waves-editor').children.find(item => item.textContent.startsWith('Add two rooms'));
  starter().onclick();
  assert.equal(starter(), undefined);
  assert.match(ui.element('dungeon-preview').textContent, /room_1 .*room_2 .*checkpoint .*boss .*exit/);
  const original = ui.run('JSON.stringify(engineData.waves.c.waves)');
  exampleControls(ui, 'waves-editor').use.onclick();
  assert.equal(ui.run('JSON.stringify(engineData.waves.c.waves.slice(0, 2))'), original);
  assert.equal(ui.run('engineData.waves.c.waves[2].spawnId'), undefined);
  ui.element('waves-editor').onclick({target: {dataset: {delWave: '2'}}});
  ui.run('maps.wilderness_north.spawns.trail = [8, 4]');
  ui.element('wave-entrance').onchange({target: {value: 'wilderness_north/trail'}});
  ui.element('wave-enabled').onchange({target: {checked: true}});
  ui.run('validateEngineDraft(engineData)');
  assert.equal(ui.run('guideTopic()'), 'dungeons');
  assert.equal(ui.run('JSON.parse(packageText(2)).schemaVersion'), 6);
});

test('No captain round-trips with the camp center, quest and saved boss settings', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const engine = read('engine');
  const git = fakeGit({world: read('world'), engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; mode = "waves"; selectedCampId = "bell_camp"; refreshEngineStudio()');
  const markup = () => ui.element('waves-editor').children[0].markup;
  assert.match(markup(), /Captain prefab/);
  ui.element('camp-no-captain').onchange({target: {checked: true}});
  assert.match(markup(), /Camp center/);
  assert.doesNotMatch(markup(), /wave-boss-id|wave-boss-phases/);
  assert.match(ui.element('camp-preview').textContent, /Camp clear/);
  assert.doesNotMatch(ui.element('camp-preview').textContent, /patrol.captain/);
  assert.throws(() => ui.run(`{
    const bad = structuredClone(engineData);
    bad.camps.bell_camp.captainEnabled = "false";
    validateEngineDraft(bad);
  }`), /camp settings/);
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  const saved = git.read('engine');
  assert.deepEqual(saved.camps.bell_camp, {...engine.camps.bell_camp, captainEnabled: false});
  assert.deepEqual(saved.quests, engine.quests);
  assert.deepEqual(saved.waves, engine.waves);
  const reopened = editor(git, {world: true});
  reopened.wire();
  await reopened.run('loadStudioDocuments()');
  reopened.run('arabic = true; mode = "waves"; selectedCampId = "bell_camp"; refreshEngineStudio()');
  assert.match(reopened.element('waves-editor').children[0].markup, /بلا قائد/);
  reopened.element('camp-no-captain').onchange({target: {checked: false}});
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(engineData.camps.bell_camp)')), engine.camps.bell_camp);
});

test('camp creation, pack controls, clues and quest survive a published round trip', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const engine = read('engine');
  engine.camps.bell_camp.futureField = {preserve: 1};
  engine.camps.bell_camp.waves[0].futureField = true;
  const git = fakeGit({world: read('world'), engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; mode = "waves"; refreshEngineStudio()');
  const buttons = () => ui.element('engine-sidebar-list').children;
  buttons().find(btn => btn.textContent.includes('New camp')).onclick();
  assert.equal(ui.run('engineData.camps[selectedCampId].enabled'), false);
  ui.element('engine-add-btn').onclick();
  assert.equal(ui.run('engineData.camps[selectedCampId].waves.length'), 2);
  ui.element('camp-delete').onclick();
  buttons().find(btn => btn.textContent === 'bell_camp').onclick();
  assert.match(ui.element('camp-preview').textContent, /Alarm \+2/);
  assert.match(ui.element('camp-preview').textContent, /bell_lookout ↔ bell_watch/);
  ui.element('camp-copy').onclick();
  assert.equal(ui.run('engineData.camps[selectedCampId].waves.length'), 3);
  assert.equal(ui.run('engineData.camps[selectedCampId].enabled'), false);
  ui.element('wave-enabled').onchange({target: {checked: true}});
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /camp/);
  ui.element('camp-delete').onclick();
  buttons().find(btn => btn.textContent === 'bell_camp').onclick();
  ui.element('camp-delete').onclick();
  assert.equal(ui.run('Object.hasOwn(engineData.camps,"bell_camp")'), true);
  const edit = (dataset, value, type = 'select-one', checked = false) =>
    ui.element('waves-editor').oninput({target: {dataset, value, type, checked}});
  edit({camp: 'respawnSeconds'}, '240', 'number');
  edit({camp: 'reinforcements'}, '3', 'number');
  edit({wf: 'patrolId', wi: '0'}, '');
  assert.equal(ui.run('engineData.camps.bell_camp.waves[0].patrolId'), undefined);
  edit({wf: 'patrolId', wi: '0'}, 'bell_watch');
  edit({clue: 'landmark_4'}, '', 'checkbox');
  assert.match(ui.element('camp-preview').textContent, /2 clues/);
  edit({clue: 'landmark_4'}, '', 'checkbox', true);
  assert.match(ui.element('camp-preview').textContent, /Alarm \+3/);
  assert.equal(ui.run('locationInUse("wilderness_north", "bell_watch")'), true);
  assert.equal(ui.run('locationInUse("wilderness_north")'), true);
  ui.run('mode = "quests"; selectedStoryTab = "quests"; selectedQuestIdx = 1; renderQuestsStudio()');
  const questEdit = (qf, value) => ui.element('quests-editor').children[0].oninput({
    target: {dataset: {qf}, value, type: 'select-one'}
  });
  questEdit('campId', '');
  assert.throws(() => ui.run('validateEngineDraft(engineData)'), /campId/);
  questEdit('campId', 'bell_camp');
  assert.match(ui.element('quest-preview').textContent, /bell_camp · 0\/4/);
  ui.run('arabic = true; mode = "waves"; refreshEngineStudio()');
  assert.match(ui.element('camp-preview').textContent, /معاينة المسار/);
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  engine.camps.bell_camp.respawnSeconds = 240;
  engine.camps.bell_camp.reinforcements = 3;
  engine.revision++;
  assert.deepEqual(git.read('engine'), engine);
  const reopened = editor(git, {world: true});
  await reopened.run('loadStudioDocuments()');
  assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(engineData.camps)')), engine.camps);
});

test('camp references are checked against the published scene in both directions', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const world = read('world');
  const engine = read('engine');
  const north = world.maps.wilderness_north;
  delete north.spawns.bell_watch;
  const git = fakeGit({world, engine});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('maps.wilderness_north.spawns.bell_watch = [12,22]; validateEngineDraft(engineData)');
  await assert.rejects(ui.run('commitStudioDocument("engine", studioBases.get("engine"))'), /bell_watch/);
  for (const change of [
    'delete map.landmarks.landmark_1', 'map.rules.combat = false',
    'map.spawns.bell_alarm = [32,18]', 'map.spawns.bell_watch = [0,46]',
    'map.solids = [{type:"circle", points:[[12,16]], radius:1, role:"no_combat", gameplay:true}]'
  ]) {
    assert.ok(ui.run('{const scenes = structuredClone(maps); const map = scenes.wilderness_north; ' +
      change + '; locationError(engineData, scenes)}'));
  }
  assert.deepEqual(git.read('engine'), engine);
});

test('quest shortcuts link to authored Scene gates and check the published route', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/portal_routes.json', 'utf8'));
  const engine = JSON.parse(fs.readFileSync('test/fixtures/engine/gameplay.json', 'utf8'));
  const git = fakeGit({engine, world});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('mode = "quests"; selectedStoryTab = "quests"; renderQuestsStudio()');
  const key = 'city_main/city_main_gate_1';
  ui.element('quests-editor').children[0].oninput({target: {dataset: {qf: 'revealGate'}, value: key}});
  assert.match(ui.element('quest-preview').textContent, /city_main_gate_1/);
  await ui.run('commitStudioDocument("engine", studioBases.get("engine"))');
  assert.equal(git.read('engine').quests[0].revealGate, key, ui.run('studioNotice?.text'));
  ui.run('engineData.quests[1].revealGate = engineData.quests[0].revealGate');
  assert.throws(() => ui.run(`validateEngineDraft(engineData, ${JSON.stringify(world.maps)})`), /shortcut/);
});

test('edit sparse forge recipes and shop costs without losing other fields', async () => {
  const catalog = {schemaVersion: 1, revision: 4, forge: {rare: {gold: 10, shards: 2}}};
  const git = fakeGit({catalog});
  const ui = editor(git);
  ui.run('wireStudioEvents()');
  await ui.run('loadStudioDocuments()');
  ui.element('catalog-forge-body').oninput({target: {dataset: {fg: 'rare', f: 'slot'}, value: 'weapon'}});
  ui.element('catalog-forge-body').oninput({target: {dataset: {fg: 'rare', f: 'qualityPct'}, value: '115'}});
  const skill = ui.element('catalog-skills-body').oninput;
  skill({target: {dataset: {sk: 'arcaneSurge', f: 'classCaps', hunter: 'battlemage'}, value: '14'}});
  skill({target: {dataset: {sk: 'arcaneSurge', f: 'requiresNode'}, value: 'ironVitality'}});
  assert.throws(() => ui.run('validateCatalogDraft({skills:{ironVitality:{requiresNode:"arcaneSurge"}}})'), /requiresNode/);
  ui.element('key-pack-cost').oninput({target: {value: '12'}});
  await ui.run('publishStudio("catalog")');
  assert.deepEqual(git.read('catalog'), JSON.parse(fs.readFileSync('test/fixtures/engine/economy.json', 'utf8')));
});

test('startup loads a published engine and binds the publish and preview controls', async () => {
  const engine = {schemaVersion: 1, revision: 7, prefabs: {}, skills: {}, waves: {}, systemMessages: [], quests: []};
  const git = fakeGit({engine});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  assert.equal(ui.run('engineData.revision'), 7);
  assert.equal(ui.run('hasStudioEdits()'), false);
  ui.wire();
  assert.equal(typeof ui.element('play-sim-btn').onclick, 'function');
  assert.equal(typeof ui.element('engine-publish').onclick, 'function');
  assert.equal(typeof ui.element('asset-export-file').onclick, 'function');
  assert.equal(typeof ui.element('locale-publish').onclick, 'function');
});

test('renaming maps publishes only translations and reopens with stable gates and background', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/three_maps.json', 'utf8'));
  const expected = JSON.parse(fs.readFileSync('test/fixtures/engine/map_names.json', 'utf8'));
  const locale = structuredClone(expected);
  locale.revision--;
  delete locale.strings.region_city_main;
  locale.strings.shadow_forest.en = 'Old name';
  const assets = {schemaVersion: 1, revision: 2, assets: {
    'world.shadow_forest.bg': {file: 'forest.png', bytes: 20}
  }};
  const git = fakeGit({world, locale, assets});
  async function load() {
    const ui = editor(git, {world: true});
    ui.wire();
    await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
    await ui.run('loadStudioDocuments()');
    return ui;
  }
  const ui = await load();
  const save = () => ui.element('map-name-form').onsubmit({preventDefault() {}});
  const rename = (id, key) => {
    ui.element('map').onchange({target: {value: id}});
    ui.element('rename-map-btn').onclick();
    assert.equal(ui.element('map-name-dialog').open, true);
    for (const lang of ['en', 'ar']) ui.element('map-name-' + lang).value = expected.strings[key][lang];
    save();
  };
  rename('city_main', 'region_city_main');
  rename('shadow_forest', 'shadow_forest');
  assert.equal(ui.run('hasEdits()'), false);
  assert.equal(ui.run('studioDocumentDirty("assets")'), false);
  assert.equal(ui.element('review-names-btn').hidden, false);
  assert.match(routeFields(ui, 'shadow_forest_gate').map.options.find(o => o.value === 'city_main').text, /Moon Citadel/);
  ui.element('review-names-btn').onclick();
  assert.equal(ui.element('locale-export').hidden, false);
  await ui.run('commitStudioDocument("locale", studioBases.get("locale"))');
  assert.deepEqual(git.read('locale'), expected);
  assert.deepEqual(git.read('world'), world);
  assert.deepEqual(git.read('assets'), assets);
  const fresh = await load();
  assert.equal(fresh.run('mapLabel("shadow_forest")'), 'Whispering Woods · shadow_forest');
  fresh.run('arabic = true; refresh()');
  assert.match(fresh.element('map').options.find(o => o.value === 'shadow_forest').text, /غابة الهمس/);
  assert.equal(routeFields(fresh, 'to_shadow_forest').map.value, 'shadow_forest');
  fresh.element('map').onchange({target: {value: 'shadow_forest'}});
  fresh.element('rename-map-btn').onclick();
  fresh.element('map-name-reset').onclick();
  fresh.element('map-name-form').onsubmit({preventDefault() {}});
  assert.deepEqual(structuredClone(fresh.run('localeData.strings.shadow_forest')), {note: 'forest'});
  assert.equal(fresh.run('mapLabel(mapId)'), 'shadow_forest');
});

test('first rename publishes a sparse locale and resetting produces a higher revision', async () => {
  const git = fakeGit();
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadStudioDocuments()');
  const publish = () => ui.run('commitStudioDocument("locale", studioBases.get("locale"))');
  const save = () => ui.element('map-name-form').onsubmit({preventDefault() {}});
  ui.element('rename-map-btn').onclick();
  ui.element('map-name-en').value = 'Sun City';
  ui.element('map-name-ar').value = 'مدينة الشمس';
  save();
  await publish();
  assert.deepEqual(git.read('locale'), {
    schemaVersion: 1, revision: 1, strings: {region_city_main: {en: 'Sun City', ar: 'مدينة الشمس'}}
  });
  ui.element('rename-map-btn').onclick();
  ui.element('map-name-reset').onclick();
  save();
  await publish();
  assert.deepEqual(git.read('locale'), {schemaVersion: 1, revision: 2, strings: {}});
  assert.equal(ui.run('mapLabel(mapId)'), 'Main City · city_main');
  ui.element('catalog-locale-body').oninput({
    target: {dataset: {loc: 'rank_c', lang: 'en'}, value: 'Test gate'}
  });
  assert.deepEqual(structuredClone(ui.run('localeData.strings')), {
    rank_c: {en: 'Test gate', ar: 'مستنقع الزواحف'}
  });
});

test('map names reject blanks and shared game keys, and cancel keeps the draft clean', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.element('rename-map-btn').onclick();
  ui.element('map-name-ar').value = '  ';
  ui.element('map-name-form').onsubmit({preventDefault() {}});
  assert.ok(ui.element('map-name-error').textContent);
  ui.element('map-name-cancel').onclick();
  assert.equal(ui.run('studioDocumentDirty("locale")'), false);
  ui.run('globalThis.prompt = () => "shop"');
  ui.element('add-map-btn').onclick();
  ui.element('rename-map-btn').onclick();
  assert.equal(ui.element('map-name-dialog').open, false);
  assert.match(ui.element('status').textContent, /shared with game text/);
});

test('reopened Studio draft retains its loaded revision and merges with newer online text', async () => {
  const indexedDB = draftDatabaseForTests();
  const locale = {schemaVersion: 1, revision: 4, strings: {city: {en: 'City', ar: 'مدينة'}}};
  const git = fakeGit({locale});
  const author = editor(git, {indexedDB});
  await author.run('loadStudioDocuments()');
  await author.run('localeData.strings.city.en = "Village"; saveStudioCopy("locale")');
  assert.equal(indexedDB.records.size, 1);
  assert.doesNotMatch(JSON.stringify([...indexedDB.records]), /fake-token/);
  git.put(paths.locale, {...locale, revision: 5, strings: {city: {en: 'Castle', ar: 'قلعة'}}});
  const reopened = editor(git, {indexedDB});
  await reopened.run('let arabic = false; wireStudioEvents(); mode = "catalogs"; catalogTab = "locale"; loadStudioDocuments()');
  assert.equal(reopened.element('studio-recovery').hidden, false);
  await reopened.element('studio-restore').onclick();
  assert.equal(reopened.element('merge-dialog').open, true);
  reopened.element('merge-conflicts-body').children[0].onchange({target: {value: 'local'}});
  reopened.element('merge-apply-btn').onclick();
  assert.deepEqual(git.writes, []);
  await reopened.run('publishStudio("locale")');
  assert.deepEqual(git.read('locale').strings.city, {en: 'Village', ar: 'قلعة'});
  assert.equal(indexedDB.records.size, 1);
});

test('recovered media retains exact bytes, protects edits and refuses stale or corrupt uploads', async () => {
  const indexedDB = draftDatabaseForTests();
  const assets = {schemaVersion: 1, revision: 2, assets: {}};
  const git = fakeGit({assets});
  async function open() {
    const ui = editor(git, {world: true, indexedDB});
    ui.wire();
    await ui.run('mode = "assets"; selectedAssetId = "prop.tree"; loadStudioDocuments()');
    return ui;
  }
  const author = await open();
  await stageLibraryFile(author);
  await author.run('saveStudioCopy("assets")');
  const reopened = await open();
  await reopened.element('studio-restore').onclick();
  assert.equal(reopened.run('pendingUploads.get("prop.tree").base64'), 'iVBORw0KGgo=');
  assert.deepEqual(git.writes, []);
  const copy = [...indexedDB.records.values()][0];
  copy.uploads[0][1].base64 = 'AAAA';
  const corrupted = await open();
  await corrupted.element('studio-restore').onclick();
  assert.equal(corrupted.run('pendingUploads.size'), 0);
  git.put(paths.assets, {...assets, revision: 3});
  const stale = await open();
  await stale.element('studio-restore').onclick();
  assert.match(stale.run('studioNotice.text'), /sources changed/);
  assert.equal(stale.run('pendingUploads.size'), 0);
  assert.deepEqual(git.writes, []);
});

test('stale locale write stays local until merge review and preserves dotted keys', async () => {
  const original = {schemaVersion: 1, revision: 4, strings: {'map.name': {en: 'Base', ar: 'الأصل'}}};
  const git = fakeGit({locale: original});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('localeData.strings["map.name"].en = "Draft"');
  git.put(paths.locale, {...original, revision: 5, strings: {'map.name': {en: 'Remote', ar: 'منشور'}}});
  await ui.run('publishStudio("locale")');
  assert.deepEqual(git.writes, []);
  assert.equal(ui.run('localeData.strings["map.name"].en'), 'Draft');
  assert.equal(ui.element('merge-dialog').open, true);
  const conflict = ui.element('merge-conflicts-body').children[0];
  conflict.onchange({target: {value: 'remote'}});
  ui.element('merge-apply-btn').onclick();
  await ui.run('publishStudio("locale")');
  assert.deepEqual(git.read('locale'), {
    schemaVersion: 1, revision: 6, strings: {'map.name': {en: 'Remote', ar: 'منشور'}}
  });
});

test('first publication loses cleanly to another author and cancel preserves the draft', async () => {
  const git = fakeGit();
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('catalogData.gates.d.waves = 7');
  git.put(paths.catalog, {schemaVersion: 1, revision: 1, gates: {d: {waves: 12}}});
  await ui.run('publishStudio("catalog")');
  ui.element('merge-close-btn').onclick();
  assert.deepEqual(git.writes, []);
  assert.equal(ui.run('catalogData.gates.d.waves'), 7);
  assert.equal(git.read('catalog').gates.d.waves, 12);
});

test('manifest and staged media appear together, including after a lost response', async () => {
  const git = fakeGit({assets: {schemaVersion: 1, revision: 9, assets: {}}});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  const selected = ui.run('activeSlotKey()');
  const bytes = Buffer.from('fixture bytes');
  const digest = createHash('sha256').update(bytes).digest('hex');
  ui.run(`pendingUploads.set(activeSlotKey(), {
    bytes: ${bytes.length}, ext: 'png', sha256: '${digest}', base64: '${bytes.toString('base64')}'
  })`);
  const oldHead = git.head;
  git.failBlob = 'base64';
  await ui.run('publishStudio("assets")');
  assert.equal(git.head, oldHead);
  assert.equal(ui.run('pendingUploads.size'), 1);
  git.failBlob = '';
  git.afterPatch = () => {
    ui.run('assetManifest.assets[activeSlotKey()] = {...ensureAssetEntry(activeSlotKey()), scale: 2}');
    throw Error('Response lost');
  };
  await ui.run('publishStudio("assets")');
  git.afterPatch = null;
  const file = git.read('assets').assets[selected].file;
  assert.equal(file, 'content/assets/files/' + selected + '.' + digest + '.png');
  assert.ok(git.files().has(file));
  const newHead = git.head;
  await ui.run('publishStudio("assets")');
  assert.equal(git.head, newHead);
  assert.equal(ui.run('pendingUploads.size'), 0);
  assert.equal(ui.run('assetManifest.assets[activeSlotKey()].scale'), 2);
  assert.equal(git.read('assets').revision, 10);
});

const submitForm = {preventDefault() {}};

async function openAssets(git) {
  const ui = editor(git);
  ui.run('globalThis.arabic = false; globalThis.confirm = () => true; wireStudioEvents(); mode = "assets"');
  await ui.run('loadStudioDocuments()');
  return ui;
}

function stageLibraryFile(ui, audio = false) {
  const bytes = audio ? fs.readFileSync('assets/sfx/slash.wav') : Buffer.from('89504e470d0a1a0a', 'hex');
  const file = Object.assign(new Blob([bytes]), {name: audio ? 'test.wav' : 'test.png'});
  return ui.element('asset-file').onchange({target: {files: [file]}});
}

test('a new map exposes its own background in Scene and Assets through publish and reopen', async () => {
  const git = fakeGit({assets: {schemaVersion: 1, revision: 53, assets: {}}});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadStudioDocuments()');
  ui.element('add-map-btn').onclick();
  ui.element('map-background').onclick();
  const key = 'world.shadow_forest.bg';
  assert.equal(ui.run('activeAssetKey()'), key);
  assert.equal(ui.run('hasStudioEdits()'), false);
  assert.equal(ui.element('asset-anchors').hidden, true);
  ui.element('asset-add').onclick();
  assert.equal(ui.element('asset-target').value, key);
  assert.match(ui.element('asset-binding').textContent, /14/);
  ui.element('asset-name').value = 'Night forest';
  ui.element('asset-form').onsubmit(submitForm);
  await stageLibraryFile(ui);
  assert.ok(ui.run('sceneBackground() === studioImgCache.get(activeAssetKey()).img'));
  await ui.run('commitStudioDocument("assets", studioBases.get("assets"))');
  assert.equal(git.read('assets').revision, 54);
  assert.deepEqual(Object.keys(git.read('assets').assets), [key]);
  assert.equal(git.read('assets').assets[key].builderName, 'Night forest');
  assert.equal(git.files().has(paths.world), false);
  const reopened = editor(git, {world: true});
  reopened.wire();
  reopened.element('file').files = [new Blob([ui.run('packageText(74)')])];
  await reopened.element('file').onchange();
  await reopened.run('loadStudioDocuments()');
  reopened.element('map').onchange({target: {value: 'shadow_forest'}});
  reopened.element('map-background').onclick();
  assert.equal(reopened.element('asset-title').textContent, 'Night forest');
  assert.equal(reopened.element('asset-support').hidden, true);
  assert.equal(reopened.run('hasStudioEdits()'), false);
});

test('all eight types support library add, edit, export, publish, reopen and delete', async () => {
  const git = fakeGit({assets: {schemaVersion: 1, revision: 8, assets: {}, future: true}});
  const ui = await openAssets(git);
  const types = ['maps', 'props', 'monsters', 'characters', 'shadows', 'vfx', 'hud', 'audio'];
  for (const type of types) {
    ui.element('asset-add').onclick();
    assert.equal(ui.element('asset-type').options.length, 8);
    ui.element('asset-type').value = type;
    ui.element('asset-type').onchange();
    ui.element('asset-target').value = 'library';
    ui.element('asset-target').onchange();
    ui.element('asset-slug').value = 'forest';
    ui.element('asset-form').onsubmit(submitForm);
    assert.equal(ui.run('activeAssetKey()'), 'library.' + type + '.forest');
    assert.equal(ui.element('asset-support').hidden, false);
    assert.equal(ui.element('asset-file').accept === '.wav', type === 'audio');
    await stageLibraryFile(ui, type === 'audio');
    ui.element('asset-edit').onclick();
    assert.equal(ui.element('asset-type').disabled, true);
    assert.equal(ui.element('asset-target').disabled, true);
    ui.element('asset-name').value = 'غابة <' + type + '>';
    ui.element('asset-form').onsubmit(submitForm);
    assert.ok(ui.element('asset-grid').children.some(card => card.markup.includes('&lt;' + type + '&gt;')));
    await ui.element('asset-publish').onclick();
    assert.equal(ui.run('hasStudioEdits()'), false);
  }
  ui.run('let exported; downloadJson = (_, data) => exported = data');
  ui.element('asset-export-manifest').onclick();
  assert.deepEqual(JSON.parse(ui.run('JSON.stringify(exported)')), git.read('assets'));
  assert.equal(Object.keys(git.read('assets').builderPreviews).length, 8);
  assert.deepEqual(git.read('assets').assets, {});
  const fresh = await openAssets(git);
  for (const type of types) {
    const key = 'library.' + type + '.forest';
    fresh.run(`selectAsset("${key}", "${type}"); renderAssetsStudio()`);
    assert.equal(fresh.element('asset-title').textContent, 'غابة <' + type + '>');
    fresh.element('asset-delete').onclick();
    await fresh.element('asset-removals').children[0].children[2].onclick();
    assert.equal(fresh.run(`allAssetSlots().some(slot => slot.id === "${key}")`), false);
  }
  assert.equal(git.read('assets').builderPreviews, undefined);
  assert.equal(git.read('assets').future, true);
});

test('adding an asset protects existing IDs and independent actor strips survive base deletion', async () => {
  const key = 'char.hunter.assassin.armor_rare';
  const file = 'content/assets/files/armor.png';
  const strip = key + '.walk';
  const git = fakeGit({assets: {schemaVersion: 1, revision: 3, assets: {
    [key]: {file, bytes: 4}, [strip]: {file, bytes: 4}
  }}});
  git.put(file, Buffer.alloc(4));
  const ui = await openAssets(git);
  ui.run(`selectAsset("${key}", "characters"); renderAssetsStudio()`);
  assert.equal(ui.element('asset-support').hidden, true);
  ui.element('asset-add').onclick();
  assert.equal(ui.element('asset-class').value, 'char.hunter.assassin');
  ui.element('asset-target').value = 'outfit';
  ui.element('asset-slug').value = 'armor_rare';
  ui.element('asset-form').onsubmit(submitForm);
  assert.match(ui.element('asset-error').textContent, /ID in use/);
  ui.element('asset-cancel').onclick();
  ui.run('confirm = () => false');
  ui.element('asset-delete').onclick();
  assert.equal(ui.run('hasStudioEdits()'), false);
  ui.run('confirm = () => true');
  ui.element('asset-delete').onclick();
  await ui.element('asset-removals').children[0].children[2].onclick();
  assert.deepEqual(Object.keys(git.read('assets').assets), [strip]);
  const fresh = await openAssets(git);
  fresh.run(`selectAsset("${key}", "characters"); renderAssetsStudio()`);
  fresh.element('asset-anim-state').onchange({target: {value: 'walk'}});
  assert.equal(fresh.run('activeAssetKey()'), strip);
  assert.equal(fresh.element('asset-delete').disabled, false);
});

test('categories keep stable membership across edits and ungroup without removing media', async () => {
  const file = 'content/assets/files/tree.png';
  const git = fakeGit({assets: {schemaVersion: 1, revision: 4, assets: {
    'prop.tree': {file, bytes: 4, extension: 'keep'}
  }}});
  git.put(file, Buffer.alloc(4));
  const ui = await openAssets(git);
  ui.element('category-add').onclick();
  ui.element('category-name').value = 'Forest';
  ui.element('category-form').onsubmit(submitForm);
  const id = ui.run('customCategory().id');
  assert.equal(ui.element('assets-inspector').hidden, true);
  await ui.element('category-publish').onclick();
  ui.run('selectAsset("prop.tree", "props"); renderAssetsStudio()');
  ui.element('asset-edit').onclick();
  ui.element('asset-group').value = id;
  ui.element('asset-name').value = 'Oak';
  ui.element('asset-form').onsubmit(submitForm);
  assert.equal(ui.element('asset-grid').children.length, 1);
  ui.element('category-edit').onclick();
  ui.element('category-name').value = 'Dark forest';
  ui.element('category-form').onsubmit(submitForm);
  await ui.element('asset-publish').onclick();
  assert.deepEqual(git.read('assets').builderCategories, [{id, name: 'Dark forest'}]);
  assert.equal(git.read('assets').assets['prop.tree'].builderCategory, id);
  const fresh = await openAssets(git);
  fresh.element('asset-categories').children[0].onclick();
  assert.equal(fresh.element('asset-title').textContent, 'Oak');
  fresh.element('category-delete').onclick();
  await fresh.element('category-publish').onclick();
  const tree = git.read('assets').assets['prop.tree'];
  assert.equal(tree.builderCategory, undefined);
  assert.equal(tree.builderName, 'Oak');
  assert.equal(tree.extension, 'keep');
  assert.equal(tree.file, file);
  assert.equal(fresh.run('hasStudioEdits()'), false);
});

test('duplicate a preview into a game cue, undo removal, retry a lost deletion and keep shared media', async () => {
  const key = 'library.audio.sword';
  const file = 'content/assets/files/sword.wav';
  const git = fakeGit({assets: {schemaVersion: 1, revision: 4, assets: {},
    builderPreviews: {[key]: {file, bytes: 50}}}});
  git.put(file, Buffer.alloc(50));
  const ui = await openAssets(git);
  ui.run('selectAsset("library.audio.sword", "audio"); renderAssetsStudio()');
  ui.element('asset-duplicate').onclick();
  assert.ok(ui.element('asset-target').options.some(option => option.value === 'sfx.slash'));
  ui.element('asset-target').value = 'sfx.slash';
  ui.element('asset-form').onsubmit(submitForm);
  await ui.element('asset-publish').onclick();
  assert.equal(git.read('assets').assets['sfx.slash'].file, file);
  ui.element('asset-delete').onclick();
  ui.element('asset-removals').children[0].children[1].onclick();
  assert.equal(ui.run('hasStudioEdits()'), false);
  ui.element('asset-delete').onclick();
  git.afterPatch = () => { throw Error('lost response'); };
  await ui.element('asset-removals').children[0].children[2].onclick();
  git.afterPatch = null;
  assert.equal(git.read('assets').assets['sfx.slash'], undefined);
  assert.equal(git.read('assets').builderPreviews[key].file, file);
  assert.equal(git.files().has(file), true);
  await ui.element('asset-removals').children[0].children[2].onclick();
  assert.equal(ui.element('asset-removals').children.length, 0);
  assert.equal(git.read('assets').revision, 6);
  assert.equal(ui.run('hasStudioEdits()'), false);
  assert.equal(ui.run('slotById("sfx.slash").id'), 'sfx.slash');
});

test('deleting a slot checks the loaded revision and keeps unrelated drafts and the undo file', async () => {
  const file = 'content/assets/files/tree.png';
  const assets = {schemaVersion: 1, revision: 7, assets: {'prop.tree': {file, bytes: 4}}};
  const git = fakeGit({assets});
  git.put(file, Buffer.alloc(4));
  const ui = await openAssets(git);
  ui.run('selectAsset("prop.rock", "props"); renderAssetsStudio()');
  await stageLibraryFile(ui);
  ui.run('selectAsset("prop.tree", "props"); renderAssetsStudio()');
  await stageLibraryFile(ui);
  ui.element('asset-delete').onclick();
  ui.run('let exported; downloadJson = (_, data) => exported = data');
  ui.element('asset-export-manifest').onclick();
  assert.deepEqual(Object.keys(ui.run('exported.assets')), ['prop.rock']);
  git.put(paths.assets, {...assets, revision: 8});
  await ui.element('asset-removals').children[0].children[2].onclick();
  assert.equal(git.writes.length, 0);
  assert.match(ui.run('studioNotice.text'), /GitHub changed/);
  ui.element('asset-removals').children[0].children[1].onclick();
  assert.equal(ui.run('pendingUploads.size'), 2);
  assert.equal(ui.run('activeAssetKey()'), 'prop.tree');
});

test('asset controls match manifest IDs, separate portraits and identify new Android bindings', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run('mode = "assets"; refresh()');
  const slots = ui.run('ASSET_SLOTS');
  for (const slot of slots) assert.match(slot.id, /^[a-z][a-z0-9_]*(\.[a-z0-9_]+){1,5}$/);
  for (const id of ['portrait.assassin', 'sfx.dash', 'world.city_main.bg']) {
    ui.run(`selectedAssetId = "${id}"; renderAssetInspector()`);
    assert.equal(ui.element('asset-anchors').hidden, true);
    assert.equal(ui.element('asset-anim-wrap').hidden, true);
  }
  for (const id of slots.filter(s => ['hud', 'vfx'].includes(s.cat) &&
      !['vfx.slash_arc', 'vfx.dagger_storm'].includes(s.id)).map(s => s.id)) {
    ui.run(`selectedAssetId = "${id}"; renderAssetInspector()`);
    assert.match(ui.element('asset-support').textContent, /Android build 16/);
    assert.equal(ui.element('asset-support').hidden, false);
  }
});

test('staging validates media, keeps a good upload and exports matching file metadata', async () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run('mode = "assets"; selectedAssetId = "prop.tree"; refresh()');
  const stage = blob => ui.element('asset-file').onchange({target: {files: [blob]}});
  const good = Object.assign(new Blob([Buffer.from('89504e470d0a1a0a', 'hex')]), {name: 'tree.png'});
  await stage(good);
  const original = ui.run('pendingUploads.get("prop.tree")');
  assert.equal(original.bytes, good.size);
  await stage(Object.assign(new Blob(['bad']), {name: 'invalid.png'}));
  assert.equal(ui.run('pendingUploads.get("prop.tree")'), original);
  ui.run('let exported; downloadJson = (_, data) => exported = data');
  ui.element('asset-export-manifest').onclick();
  const entry = ui.run('exported.assets["prop.tree"]');
  assert.equal(entry.file, 'content/assets/files/prop.tree.' + original.sha256 + '.png');
  assert.equal(entry.bytes, good.size);
  assert.equal(ui.run('pendingUploads.size'), 1);
  ui.run('selectedAssetId = "sfx.dash"; renderAssetInspector()');
  await stage(Object.assign(new Blob(['invalid wave']), {name: 'dash.wav'}));
  await stage({name: 'dash.wav', size: 2000001});
  assert.equal(ui.run('pendingUploads.size'), 1);
});

test('WAV slots stage and publish exact bytes, preserve a good draft and flag dev limits', async () => {
  const git = fakeGit({assets: {schemaVersion: 1, revision: 7, assets: {}}});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('loadStudioDocuments()');
  ui.element('asset-preview-audio').pause = () => {};
  ui.element('asset-style-lock').checked = true;
  ui.run('mode = "assets"; githubToken = "fake-token"; refresh()');
  const stage = bytes => ui.element('asset-file').onchange({
    target: {files: [Object.assign(new Blob([bytes]), {name: 'effect.wav'})]}
  });
  for (const clip of ['arise', 'crit', 'dash', 'domain', 'level_up', 'slash']) {
    ui.run(`selectedAssetId = 'sfx.${clip}'; renderAssetInspector()`);
    const bytes = fs.readFileSync('assets/sfx/' + clip + '.wav');
    await stage(bytes);
    const staged = ui.run('pendingUploads.get(activeAssetKey())');
    assert.equal(staged.bundleAudio, true);
    assert.equal(ui.element('asset-id').textContent, 'sfx.' + clip);
    assert.match(ui.element('asset-drop-hint').textContent, /2 MB.*PCM.*1 MiB/);
    assert.equal(ui.element('asset-style-lock-wrap').hidden, true);
    assert.equal(ui.element('asset-prompt').value, ui.run('slotById(selectedAssetId).prompt'));
    assert.equal(staged.sha256, createHash('sha256').update(bytes).digest('hex'));
    assert.equal(ui.element('asset-preview-audio').hidden, false);
  }
  const prior = ui.run('pendingUploads.get("sfx.slash")');
  const slash = fs.readFileSync('assets/sfx/slash.wav');
  await stage(slash.subarray(0, slash.length - 2));
  assert.equal(ui.run('pendingUploads.get("sfx.slash")'), prior);
  await ui.run('commitStudioDocument("assets", studioBases.get("assets"))');
  const entry = git.read('assets').assets['sfx.slash'];
  assert.equal(entry.sha256, prior.sha256);
  assert.equal(entry.bytes, slash.length);
  assert.equal(git.files().get(entry.file), createHash('sha1').update(slash).digest('hex'));
  const long = Buffer.alloc(44 + 1024 * 1024 + 2);
  slash.copy(long, 0, 0, 44);
  long.writeUInt32LE(long.length - 8, 4);
  long.writeUInt32LE(long.length - 44, 40);
  await stage(long);
  assert.match(ui.element('asset-support').textContent, /cannot be included/);
  ui.run('arabic = true; renderAssetInspector()');
  assert.match(ui.element('asset-support').textContent, /حزمة التطوير/);
  assert.match(ui.element('asset-drop-hint').textContent, /٢ ميغابايت.*PCM.*١ ميبيبايت/);
  ui.run('selectedAssetId = "portrait.assassin"; renderAssetInspector()');
  assert.equal(ui.element('asset-style-lock-wrap').hidden, false);
  assert.ok(ui.element('asset-prompt').value.startsWith(ui.run('STYLE_LOCK_PREFIX')));
});

test('the latest upload wins when decoding finishes out of order', async () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run('mode = "assets"; selectedAssetId = "prop.tree"; refresh()');
  const stage = file => ui.element('asset-file').onchange({target: {files: [file]}});
  const bytes = Buffer.from('89504e470d0a1a0a', 'hex');
  let release;
  const pending = stage({size: bytes.length, name: 'first.png', arrayBuffer: () => new Promise(resolve => {release = resolve;})});
  const latest = Object.assign(new Blob([bytes]), {name: 'second.png'});
  await stage(latest);
  release(await latest.arrayBuffer());
  await pending;
  assert.equal(ui.run('pendingUploads.get("prop.tree").file.name'), 'second.png');
});

test('a late upload repaints Scene at the correct scale after leaving Assets', async () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.element('scene-asset').onclick();
  const bytes = Buffer.from('89504e470d0a1a0a', 'hex');
  let release;
  const file = {name: 'arch.png', size: bytes.length, arrayBuffer: () => new Promise(resolve => { release = resolve; })};
  const pending = ui.element('asset-file').onchange({target: {files: [file]}});
  ui.modes.find(button => button.dataset.mode === 'scene').onclick();
  ui.run('const lateDraws = []; ctx.drawImage = (img, ...args) => lateDraws.push(args)');
  release(bytes);
  await pending;
  assert.equal(ui.run('mode'), 'scene');
  assert.equal(ui.run('lateDraws.length'), 1);
  assert.equal(ui.run('lateDraws[0][3]'), ui.run('projection().scale * 5 * 1.1'));
  assert.equal(ui.element('scene-art-source').textContent, 'Showing prop.north_gate');
  assert.equal(ui.run('hasEdits()'), false);
});

test('Scene and Assets follow portal skin changes without editing the bundled gate', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.run('arabic = true; gateArt.naturalWidth = 10; gateArt.naturalHeight = 20; refresh()');
  ui.element('skin').value = 'hub_portal';
  ui.element('skin').onchange();
  assert.match(ui.element('scene-art-source').textContent, /الصورة المعروضة prop.hub_portal/);
  ui.element('scene-asset').onclick();
  assert.equal(ui.run('activeAssetKey()'), 'prop.hub_portal');
  assert.equal(ui.element('asset-anchors').hidden, true);
  assert.match(ui.element('asset-support').textContent, /0\.96/);
  assert.equal(ui.run('hasStudioEdits()'), false);
  ui.modes.find(button => button.dataset.mode === 'scene').onclick();
  ui.element('undo').onclick();
  assert.equal(ui.element('skin').value, '');
  ui.element('scene-asset').onclick();
  assert.equal(ui.run('activeAssetKey()'), 'prop.north_gate');
  assert.equal(ui.run('hasEdits() || hasStudioEdits()'), false);
});

test('combat preview respects mapped frames, action start and non-looping playback', () => {
  const ui = editor(fakeGit());
  ui.run(`const actor = {
    action: 'skill_slash', actionStart: 10, actionDuration: 0.36, t: 10,
    sheet: {columns: 4, rows: 2, stateFrames: {idle: [1], walk: [2], attack: [4, 5]},
      stateConfig: {attack: {fps: 12, loop: false}}}
  }`);
  assert.equal(ui.run('simulatorPose(actor).index'), 4);
  assert.equal(ui.run('actor.t = 10.2; simulatorPose(actor).index'), 5);
  assert.equal(ui.run('actor.t = 11; simulatorPose(actor).index'), 1);
  assert.equal(ui.run('actor.moving = true; simulatorPose(actor).index'), 2);
  ui.run('Object.assign(actor.sheet.stateFrames, {walk_up: [3], walk_down: [5], walk_right: [6]})');
  assert.equal(ui.run('actor.fx = 0; actor.fy = -1; simulatorPose(actor).index'), 3);
  assert.equal(ui.run('actor.fy = 1; simulatorPose(actor).index'), 5);
  assert.equal(ui.run('actor.fx = -1; actor.fy = 0; simulatorPose(actor).flip'), true);
  assert.equal(ui.run('simulatorPose(actor).index'), 6);
  assert.equal(ui.run('actor.sheet.stateFrames.walk_left = [7]; simulatorPose(actor).flip'), false);
  assert.equal(ui.run('simulatorPose(actor).index'), 7);
});

test('invalid sheet dimensions and mappings stop before any publication', async () => {
  const file = 'content/assets/files/shadow.knight.png';
  const git = fakeGit({assets: {schemaVersion: 1, revision: 1, assets: {
    'shadow.knight': {file, bytes: 3, spriteSheet: {columns: 3, rows: 1, frameCount: 3, stateFrames: {walk: [0, 2]}}}
  }}});
  git.put(file, Buffer.from('png'));
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('globalThis.arabic = false; mode = "assets"; selectedAssetId = "shadow.knight"; wireStudioEvents(); renderAssetsStudio()');
  ui.element('asset-master-open').onclick();
  assert.equal(ui.element('atlas-rows').value, 1);
  ui.element('atlas-cols').value = 2;
  ui.element('atlas-apply-btn').onclick();
  assert.equal(ui.element('master-sheet-dialog').open, true);
  assert.match(ui.element('atlas-hint').textContent, /outside/);
  assert.equal(ui.run('hasStudioEdits()'), false);
  ui.run('assetManifest.assets["shadow.knight"].spriteSheet.columns = 1');
  const head = git.head;
  await ui.run('publishStudio("assets")');
  assert.equal(git.head, head);
  assert.equal(ui.run('hasStudioEdits()'), true);
});

test('master-sheet animation rows publish to the base slot and empty slots cannot publish', async () => {
  const file = 'content/assets/files/char.hunter.novice.abc.png';
  const manifest = {
    schemaVersion: 1, revision: 4,
    assets: {
      'char.hunter.novice': {
        file, bytes: 3, anchorX: 0.5, anchorY: 0.85, scale: 1,
        spriteSheet: {columns: 6, rows: 6, frameCount: 36, fps: 10, loop: true,
          stateFrames: {idle: [0, 1, 2], walk: [6, 7, 8]}}
      }
    }
  };
  const git = fakeGit({assets: manifest});
  git.put(file, Buffer.from('png'));
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('globalThis.arabic = false; mode = "assets"; wireStudioEvents(); selectedAssetId = "char.hunter.novice"; selectedAnimState = "idle"; renderAssetsStudio();');
  assert.equal(ui.run('activeAssetKey()'), 'char.hunter.novice');
  assert.equal(ui.element('asset-publish').disabled, false);
  // Inspector edits for a master-sheet row update the base entry, not a phantom strip.
  ui.element('asset-anchor-x').value = '0.4';
  ui.element('asset-anchor-x').oninput();
  ui.element('asset-fps').value = '14';
  ui.element('asset-fps').oninput();
  assert.equal(ui.run('assetManifest.assets["char.hunter.novice"].anchorX'), 0.4);
  assert.equal(ui.run('assetManifest.assets["char.hunter.novice.idle"]'), undefined);
  await ui.run('publishStudio("assets")');
  const published = git.read('assets');
  assert.equal(published.revision, 5);
  assert.equal(published.assets['char.hunter.novice'].anchorX, 0.4);
  assert.equal(published.assets['char.hunter.novice'].spriteSheet.stateConfig.idle.fps, 14);
  assert.equal(published.assets['char.hunter.novice'].file, file);
  assert.equal(published.assets['char.hunter.novice.idle'], undefined);

  ui.element('asset-master-open').onclick();
  ui.element('atlas-facing').value = 'up';
  ui.element('atlas-facing').onchange();
  ui.element('atlas-fill-row-idx').value = 3;
  ui.element('atlas-fill-row-btn').onclick();
  ui.element('atlas-facing').value = 'down';
  ui.element('atlas-facing').onchange();
  ui.element('atlas-fill-row-idx').value = 4;
  ui.element('atlas-fill-row-btn').onclick();
  ui.element('atlas-apply-btn').onclick();
  await ui.run('publishStudio("assets")');
  const mapped = git.read('assets').assets['char.hunter.novice'].spriteSheet.stateFrames;
  assert.deepEqual(mapped.idle_up, [12, 13, 14, 15, 16, 17]);
  assert.deepEqual(mapped.idle_down, [18, 19, 20, 21, 22, 23]);
  assert.deepEqual(mapped.idle, [0, 1, 2]);

  // A slot without a media file or staged upload keeps publish disabled after edits.
  ui.run('selectedAssetId = "prop.tree"; selectedAnimState = ""; renderAssetsStudio();');
  assert.equal(ui.element('asset-publish').disabled, true);
  ui.element('asset-scale').value = '1.5';
  ui.element('asset-scale').oninput();
  ui.run('renderAssetInspector()');
  assert.equal(ui.element('asset-publish').disabled, true);
});

test('remote styled objects survive load, export, deletion and undo', async () => {
  const world = JSON.parse(fs.readFileSync('test/fixtures/engine/world.json', 'utf8'));
  const gate = {rotation: -90, rotationX: 25, rotationY: -50, position: [-32.4, 35.9], kind: 'gateArch', radius: 8, height: 10, scale: 4};
  world.maps.wilderness_north.objects.wilderness_north_south_gate = gate;
  const git = fakeGit({world});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('loadPublishedWorld()');
  assert.equal(ui.run('hasEdits()'), false);
  assert.equal(ui.run('validate(maps)'), '');
  assert.deepEqual(JSON.parse(ui.run('packageText(46)')).maps, world.maps);
  ui.element('map').onchange({target: {value: 'wilderness_north'}});
  ui.run('selected = "wilderness_north_south_gate"; refresh(); $("delete-object").onclick()');
  assert.equal(ui.run('maps.wilderness_north.objects.wilderness_north_south_gate'), undefined);
  assert.ok(ui.run('maps.wilderness_north.objects.wilderness_north_pine_tree'));
  ui.element('undo').onclick();
  assert.deepEqual(ui.run('maps.wilderness_north.objects.wilderness_north_south_gate'), gate);
  assert.equal(ui.run('hasEdits()'), false);
  assert.equal(ui.run('validate(maps)'), '');
});

test('a branch race cannot replace a concurrent commit and sign-in resumes the Studio action', async () => {
  const git = fakeGit({catalog: {schemaVersion: 1, revision: 3, gates: {}}});
  const ui = editor(git);
  await ui.run('loadStudioDocuments()');
  ui.run('catalogData.gates.d = {waves: 6}; githubToken = "";');
  await ui.run('publishStudio("catalog")');
  assert.deepEqual(git.writes, []);
  git.beforePatch = () => git.put('content/maps/world.json', {revision: 90});
  await ui.grant();
  assert.equal(git.read('catalog').revision, 3);
  assert.ok(git.files().has('content/maps/world.json'));
  assert.equal(ui.run('catalogData.gates.d.waves'), 6);
  assert.equal(ui.run('studioPublishing'), false);
});

test('guided encounter authoring supports camp and dungeon drafts, preview-only shuffle, Scene return and AR/EN switch', async () => {
  const read = kind => JSON.parse(fs.readFileSync('test/fixtures/solo_campaign/' + paths[kind], 'utf8'));
  const git = fakeGit({world: read('world'), engine: read('engine')});
  const ui = editor(git, {world: true});
  ui.wire();
  await ui.run('githubToken = "fake-token"; loadPublishedWorld()');
  await ui.run('loadStudioDocuments()');
  ui.run('arabic = false; mode = "waves"; selectedCampId = null; selectedWaveGate = "e"; refreshEngineStudio();');
  assert.ok(ui.element('guided-encounter'), 'guided encounter container exists');
  assert.ok(ui.element('guided-type-camp'));
  assert.ok(ui.element('guided-type-dungeon'));
  assert.ok(ui.element('guided-shuffle'));
  assert.ok(ui.element('guided-create'));

  // Preview-only shuffle must not mutate engineData.
  const before = JSON.stringify(ui.run('engineData'));
  ui.run('guidedEncounterOpen = true; $("guided-shuffle").onclick()');
  assert.equal(JSON.stringify(ui.run('engineData')), before);

  // Explicit Camp draft creation stays disabled and uses existing createCamp() flow.
  ui.run('guidedEncounterType = "camp"; guidedEncounterPreset = "0"; renderWavesStudio(); $("guided-create").onclick()');
  const campId = ui.run('selectedCampId');
  assert.ok(campId && campId.startsWith('camp_'));
  assert.equal(ui.run(`engineData.camps["${campId}"].enabled`), false);
  assert.ok(ui.run(`engineData.camps["${campId}"].waves.length >= 1`));

  // Language switch preserves selected draft and open panel.
  ui.run('arabic = true; refreshEngineStudio()');
  assert.equal(ui.run('selectedCampId'), campId);
  assert.equal(ui.run('guidedEncounterOpen'), true);
  assert.equal(ui.run('arabic'), true);
  ui.run('arabic = false; refreshEngineStudio()');
  assert.equal(ui.run('arabic'), false);

  // Jumping to Scene displays the return bar and returns to the same draft.
  ui.run('engineData.camps[selectedCampId].mapId = "wilderness_north"; renderWavesStudio(); $("guided-open-scene").onclick()');
  assert.equal(ui.run('mode'), 'scene');
  assert.equal(ui.run('mapId'), 'wilderness_north');
  assert.equal(ui.element('encounter-return-bar').hidden, false);
  ui.run('$("encounter-return-btn").onclick()');
  assert.equal(ui.run('mode'), 'waves');
  assert.equal(ui.run('selectedCampId'), campId);

  // Walkable dungeon guided workflow stays disabled and appends preset only on explicit click.
  ui.run('$("guided-type-dungeon").onclick()');
  assert.equal(ui.run('selectedCampId'), null);
  const waveCountBefore = ui.run('engineData.waves.e.waves.length');
  ui.run('guidedEncounterPreset = "1"; renderWavesStudio(); $("guided-create").onclick()');
  assert.equal(ui.run('engineData.waves.e.enabled'), false);
  assert.equal(ui.run('engineData.waves.e.waves.length'), waveCountBefore + 1);
  assert.equal(ui.run('engineData.waves.e.waves.at(-1).enemies[0].id'), 'spider');
});
