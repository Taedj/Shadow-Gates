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

function editor(git, {world = false, storage = draftStorage()} = {}) {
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
    append(child) { this.children.push(child); },
    querySelectorAll() { return [element(), element(), element()]; },
    showModal() { this.open = true; },
    close() { this.open = false; }
  });
  for (const [, id] of html.matchAll(/\bid="([^"]+)"/g)) elements.set(id, element());
  const modes = [...html.matchAll(/data-mode="([^"]+)"/g)].map(([, mode]) => ({
    ...element(), dataset: {mode}
  }));
  const catalogTabs = [...html.matchAll(/data-cat-tab="([^"]+)"/g)].map(([, catTab]) => ({
    ...element(), dataset: {catTab}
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
        return [];
      }
    },
    window: {localStorage: storage, addEventListener: (event, fn) => { if (event === 'DOMContentLoaded') ready.push(fn); }},
    requestAnimationFrame() {}, fetch: git.fetch, location: {protocol: 'file:', pathname: '/index.html'},
    crypto: webcrypto,
    Image: class {
      async decode() {
        if (!this.src.startsWith('data:image/png;base64,iVBOR')) throw Error('invalid image');
        this.naturalWidth = this.naturalHeight = 1;
      }
    },
    ResizeObserver: class { observe() {} },
    Option: class { constructor(text, value) { this.text = text; this.value = value; } },
    prompt: () => 'shadow_forest'
  });
  if (!world) Object.assign(ctx, {
    $: id => elements.get(id), mode: 'scene', gitEnabled: true, active: () => null,
    githubToken: 'fake-token', githubBusy: false, studioPublishing: false,
    requestAccess: (_auto, fn) => { ctx.resumeWithToken = fn; }, updateGitControls() {},
    status() {}, tr: en => en
  });
  const scripts = [...html.matchAll(/<script src="([^"?]+)/g)].map(match => match[1]);
  for (const name of world ? scripts : ['studio.js', 'engine_studio.js', 'play_and_merge.js']) {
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
  ui.element('asset-add-variant').onclick();
  assert.equal(ui.run('activeSlotKey()'), 'char.hunter.novice.shadow_forest');
});

test('balance sidebar switches the document and export action with the selected table', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  ui.modes.find(button => button.dataset.mode === 'catalogs').onclick();
  assert.equal(ui.catalogTabs.length, 5);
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

test('door and custom map previews stay outside ordinary world exports and history restores', () => {
  const ui = editor(fakeGit(), {world: true});
  ui.wire();
  const original = ui.run('packageText(4)');
  ui.run('mode = "gameplay"; refresh()');
  ui.element('add-door-btn').onclick();
  assert.equal(ui.element('door-linker-list').children.length, 1);
  ui.element('add-map-btn').onclick();
  assert.equal(ui.run('mapId'), 'shadow_forest');
  assert.equal(ui.run('JSON.stringify(active().size)'), '[96,96]');
  assert.equal(ui.element('export').disabled, true);
  ui.element('add-object').onclick();
  ui.element('undo').onclick();
  ui.element('map').onchange({target: {value: 'wilderness_north'}});
  ui.run('mode = "gameplay"; refresh()');
  assert.equal(ui.element('door-linker-list').children.length, 0);
  assert.equal(ui.run('packageText(4)'), original);
  assert.equal(ui.run('hasEdits()'), false);
  assert.equal(ui.run('validate(maps)'), '');
  assert.equal(ui.element('export').disabled, false);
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

test('asset controls match manifest IDs, separate portraits and label unused slots', () => {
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
  for (const id of ['hud.primary_frame', 'vfx.dash_trail']) {
    ui.run(`selectedAssetId = "${id}"; renderAssetInspector()`);
    assert.match(ui.element('asset-support').textContent, /Preview only/);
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
