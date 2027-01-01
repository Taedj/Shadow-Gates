'use strict';

// Shadow Gates Game Builder Studio:
// 1. Assets Manager — attach PNG/WebP/JPG/WAV files to any stable game asset slot,
//    tune ground anchor & scale, compute SHA-256, copy AI generation prompts,
//    and commit the selected file and manifest together on GitHub.
// 2. Game Catalogs — view/edit Gate progression rules & all 11 monsters' stats,
//    export/import JSON, and publish content/gameplay/catalog.json to GitHub.

const STUDIO_GIT_API = 'https://api.github.com/repos/Taedj/Shadow-Gates/git/';
const STUDIO_PATHS = {
  assets: 'content/assets/manifest.json',
  catalog: 'content/gameplay/catalog.json',
  locale: 'content/locale/strings.json',
  engine: 'content/gameplay/engine.json'
};
const STUDIO_MAX_BYTES = 128 * 1024;
const STUDIO_ASSET_BYTES = 4 * 1024 * 1024;
const STUDIO_WAV_BYTES = 2000000;
const ASSET_RAW_BASE =
  'https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/';

const ASSET_SLOTS = [
  // Maps & Worlds
  {id: 'world.city_main.bg', cat: 'maps', type: 'image', size: '1024×1024', preview: 'images/city_main_bg.png', en: 'Main City Island', ar: 'جزيرة المدينة الرئيسية', prompt: 'Centered 2.5D oblique top-down circular floating dark-fantasy obsidian stone city island, cyan arcane rune plaza, gothic guild hall left, ember forge right, northern gate arch, transparent alpha background, no characters, no text'},
  {id: 'world.wilderness_north.bg', cat: 'maps', type: 'image', size: '1024×768', en: 'Northern Wilderness', ar: 'البرية الشمالية', prompt: 'Centered 2.5D oblique top-down oval dark-fantasy wilderness clearing, moss and ashen soil, dirt trail, ancient pines and standing stones, transparent alpha outside oval, no characters, no text'},
  // Props & Structures
  {id: 'prop.hub_portal', cat: 'props', type: 'image', size: '384×512', preview: 'images/dungeon_gate.png', en: 'Dungeon Gate Portal', ar: 'بوابة الزنازين', prompt: 'Centered 2.5D dark-fantasy obsidian stone arch portal with swirling violet and cyan energy vortex, floating rune shards, transparent alpha background, no text'},
  {id: 'prop.building', cat: 'props', type: 'image', size: '512×512', en: 'Building (Default)', ar: 'مبنى (افتراضي)', prompt: '2.5D oblique isometric dark-fantasy gothic stone building with slate roof and amber windows, transparent alpha background, no text'},
  {id: 'prop.gatearch', cat: 'props', type: 'image', size: '384×384', en: 'Gate Arch (Default)', ar: 'قوس بوابة (افتراضي)', prompt: '2.5D oblique dark-fantasy carved obsidian stone archway with glowing cyan runes, transparent alpha background, no text'},
  {id: 'prop.guild_hall', cat: 'props', type: 'image', size: '512×512', en: 'Guild Hall', ar: 'قاعة النقابة', prompt: '2.5D oblique isometric dark-fantasy gothic stone guild hall, amber windows, slate roof, transparent alpha background, no text'},
  {id: 'prop.north_gate', cat: 'props', type: 'image', size: '384×384', en: 'North Arch Gate', ar: 'البوابة الشمالية', prompt: '2.5D dark-fantasy carved stone exit archway with subtle glowing cyan runes, transparent alpha background, no text'},
  {id: 'prop.fountain', cat: 'props', type: 'image', size: '256×256', en: 'Plaza Fountain', ar: 'نافورة الساحة', prompt: '2.5D isometric dark-fantasy stone fountain with glowing cyan arcane water, transparent alpha background, no text'},
  {id: 'prop.tree', cat: 'props', type: 'image', size: '256×384', en: 'Ancient Tree', ar: 'شجرة قديمة', prompt: '2.5D dark-fantasy twisted ancient gnarled tree with dark moss canopy, transparent alpha background, no text'},
  {id: 'prop.pine', cat: 'props', type: 'image', size: '256×384', en: 'Pine Tree', ar: 'شجرة صنوبر', prompt: '2.5D dark-fantasy tall frost-dusted pine tree, transparent alpha background, no text'},
  {id: 'prop.rock', cat: 'props', type: 'image', size: '256×256', en: 'Boulder / Ruin Rock', ar: 'صخرة أثرية', prompt: '2.5D dark-fantasy cracked obsidian boulder with faint moss and rune etchings, transparent alpha background, no text'},
  {id: 'prop.banner', cat: 'props', type: 'image', size: '128×256', en: 'Trail Banner', ar: 'راية الدرب', prompt: '2.5D dark-fantasy tattered slate and gold hunter banner pole, transparent alpha background, no text'},
  // Monsters (all 11 real EnemyKind values)
  {id: 'enemy.goblin', cat: 'monsters', type: 'image', size: '256×256', en: 'Goblin Stalker (E)', ar: 'غوبلن متسلل (E)', prompt: '2.5D dark-fantasy crouched goblin stalker with pointed ears and dagger, emerald eyes, transparent alpha background, no text'},
  {id: 'enemy.archer', cat: 'monsters', type: 'image', size: '256×256', en: 'Ash Archer (E)', ar: 'رامي الرماد (E)', prompt: '2.5D dark-fantasy hooded skeleton/ash archer with glowing ember bow, transparent alpha background, no text'},
  {id: 'enemy.brute', cat: 'monsters', type: 'image', size: '320×320', en: 'Iron Brute (E)', ar: 'الوحش الحديدي (E)', prompt: '2.5D dark-fantasy massive armored iron brute with spiked pauldrons and heavy club, transparent alpha background, no text'},
  {id: 'enemy.spider', cat: 'monsters', type: 'image', size: '256×256', en: 'Web Skitterer (D)', ar: 'عنكبوت متسلل (D)', prompt: '2.5D dark-fantasy venomous shadow spider with glowing lime fangs and armored carapace, transparent alpha background, no text'},
  {id: 'enemy.serpent', cat: 'monsters', type: 'image', size: '256×256', en: 'Swamp Viper (C)', ar: 'أفعى المستنقع (C)', prompt: '2.5D dark-fantasy coiled emerald swamp viper with flared hood and venom glow, transparent alpha background, no text'},
  {id: 'enemy.frostelf', cat: 'monsters', type: 'image', size: '256×320', en: 'Frost Lancer (B)', ar: 'رمّاح الجليد (B)', prompt: '2.5D dark-fantasy tall pale ice elf warrior holding a glowing frost spear, transparent alpha background, no text'},
  {id: 'enemy.wisp', cat: 'monsters', type: 'image', size: '256×256', en: 'Frost Wisp (B)', ar: 'طيف الصقيع (B)', prompt: '2.5D dark-fantasy floating 6-point ice crystal spirit with orbiting snow shards, transparent alpha background, no text'},
  {id: 'enemy.wolf', cat: 'monsters', type: 'image', size: '320×256', en: 'Ice Wolf (B/A)', ar: 'ذئب الجليد (B/A)', prompt: '2.5D dark-fantasy sleek frost wolf with glowing cyan eyes and icy mane, transparent alpha background, no text'},
  {id: 'enemy.golem', cat: 'monsters', type: 'image', size: '384×384', en: 'Flame Golem (A/S)', ar: 'غولم اللهب (A/S)', prompt: '2.5D dark-fantasy massive obsidian golem with floating rock fists and molten magma core, transparent alpha background, no text'},
  {id: 'enemy.wraith', cat: 'monsters', type: 'image', size: '256×320', en: 'Abyss Wraith (A/S/RED)', ar: 'شبح الهاوية', prompt: '2.5D dark-fantasy floating tattered violet wraith cloak with glowing magenta eyes, transparent alpha background, no text'},
  {id: 'enemy.boss', cat: 'monsters', type: 'image', size: '512×512', en: 'Gate Sovereign (Boss)', ar: 'سيد البوابة (زعيم)', prompt: '2.5D dark-fantasy towering horned sovereign boss in obsidian armor with crimson-violet crown and sweeping cape, transparent alpha background, no text'},
  // Hunter Classes & Portraits
  {id: 'char.hunter.novice', cat: 'characters', type: 'image', size: '256×256', en: 'Hunter: Novice', ar: 'صياد: مبتدئ', prompt: '2.5D dark-fantasy young shadow hunter in dark coat with cyan rim light and iron dagger, transparent alpha background, no text'},
  {id: 'char.hunter.assassin', cat: 'characters', type: 'image', size: '256×256', en: 'Hunter: Assassin', ar: 'صياد: قاتل الظل', prompt: '2.5D dark-fantasy agile shadow assassin with twin glowing violet daggers and flowing scarf, transparent alpha background, no text'},
  {id: 'char.hunter.battlemage', cat: 'characters', type: 'image', size: '256×256', en: 'Hunter: Arcane Breaker', ar: 'صياد: محطم الأركان', prompt: '2.5D dark-fantasy battlemage wearing runic armor with glowing cyan arcane gauntlets, transparent alpha background, no text'},
  {id: 'char.hunter.monarch', cat: 'characters', type: 'image', size: '256×256', en: 'Hunter: Shadow Monarch', ar: 'صياد: ملك الظلال', prompt: '2.5D dark-fantasy sovereign monarch in black royal cloak with violet-cyan aura and twin rune blades, transparent alpha background, no text'},
  {id: 'portrait.monarch', cat: 'characters', type: 'image', size: '256×256', en: 'Portrait: Monarch', ar: 'صورة: ملك الظلال', prompt: 'Dark-fantasy anime-style portrait icon of a glowing-eyed shadow monarch hunter, obsidian & cyan lighting, clean square avatar framing, no text'},
  // Shadows
  {id: 'shadow.soldier', cat: 'shadows', type: 'image', size: '256×256', en: 'Shadow Soldier', ar: 'جندي ظل', prompt: '2.5D smoky black-and-violet shadow soldier warrior with glowing cyan eyes, transparent alpha background, no text'},
  {id: 'shadow.knight', cat: 'shadows', type: 'image', size: '256×256', en: 'Shadow Knight', ar: 'فارس ظل', prompt: '2.5D armored violet shadow knight holding a glowing dark blade, transparent alpha background, no text'},
  {id: 'shadow.commander', cat: 'shadows', type: 'image', size: '320×320', en: 'Shadow Commander', ar: 'قائد ظل', prompt: '2.5D towering horned shadow commander with golden-violet flame plume and greatsword, transparent alpha background, no text'},
  // HUD Frames
  {id: 'hud.primary_frame', cat: 'hud', type: 'image', size: '256×256', en: 'Primary Action Ring', ar: 'إطار الزر الرئيسي', prompt: 'Ornate circular dark-fantasy metal and glowing cyan arcane button frame, hollow transparent center, transparent alpha background, no text'},
  {id: 'hud.secondary_frame', cat: 'hud', type: 'image', size: '192×192', en: 'Secondary Action Ring', ar: 'إطار الأزرار الفرعية', prompt: 'Minimal circular obsidian and silver rune button frame, hollow transparent center, transparent alpha background, no text'},
  {id: 'hud.minimap_frame', cat: 'hud', type: 'image', size: '384×384', en: 'Minimap Frame', ar: 'إطار الخريطة المصغرة', prompt: 'Circular dark-fantasy brass and cyan compass minimap bezel ring, hollow transparent center, transparent alpha background, no text'},
  // Equipment, Currency & Portrait Icons (GB-4)
  {id: 'icon.slot.weapon', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Weapon Slot', ar: 'أيقونة: السلاح', prompt: 'Ornate dark-fantasy twin dagger weapon RPG inventory icon, glowing cyan edge, transparent alpha background, no text'},
  {id: 'icon.slot.armor', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Armor Slot', ar: 'أيقونة: الدرع', prompt: 'Ornate dark-fantasy obsidian chestplate RPG inventory icon, subtle silver trim, transparent alpha background, no text'},
  {id: 'icon.slot.cloak', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Cloak Slot', ar: 'أيقونة: العباءة', prompt: 'Dark-fantasy shadowed royal hunter cloak RPG inventory icon, violet rim light, transparent alpha background, no text'},
  {id: 'icon.slot.relic', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Relic Slot', ar: 'أيقونة: الأثر', prompt: 'Glowing arcane crystal runestone relic RPG icon, spectral cyan aura, transparent alpha background, no text'},
  {id: 'icon.slot.ring', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Ring Slot', ar: 'أيقونة: الخاتم', prompt: 'Dark-fantasy silver signet ring with glowing violet gem RPG icon, transparent alpha background, no text'},
  {id: 'icon.slot.amulet', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Amulet Slot', ar: 'أيقونة: التميمة', prompt: 'Ornate dark-fantasy pendant amulet with glowing cyan core RPG icon, transparent alpha background, no text'},
  {id: 'icon.currency.silver', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Silver Coin', ar: 'أيقونة: فضة', prompt: 'Shiny engraved dark-fantasy silver hunter coin RPG icon, transparent alpha background, no text'},
  {id: 'icon.currency.gold', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Gold Coin', ar: 'أيقونة: ذهب', prompt: 'Glowing embossed dark-fantasy gold coin RPG icon, warm ember glint, transparent alpha background, no text'},
  {id: 'icon.currency.crystal', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Mana Crystal', ar: 'أيقونة: كريستال مانا', prompt: 'Sharp glowing spectral cyan mana crystal diamond RPG icon, transparent alpha background, no text'},
  {id: 'icon.currency.key', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Gate Key', ar: 'أيقونة: مفتاح بوابة', prompt: 'Ornate glowing violet-cyan dimensional dungeon gate key RPG icon, transparent alpha background, no text'},
  {id: 'icon.currency.shard', cat: 'hud', type: 'image', size: '128×128', en: 'Icon: Shadow Shard', ar: 'أيقونة: شظية ظل', prompt: 'Jagged dark-violet glowing shadow energy shard RPG icon, transparent alpha background, no text'},
  {id: 'portrait.assassin', cat: 'characters', type: 'image', size: '256×256', en: 'Portrait: Assassin', ar: 'صورة: قاتل الظل', prompt: 'Dark-fantasy anime-style portrait icon of a hooded shadow assassin with glowing violet eyes, clean square avatar framing, no text'},
  {id: 'portrait.battlemage', cat: 'characters', type: 'image', size: '256×256', en: 'Portrait: Arcane Breaker', ar: 'صورة: محطم الأركان', prompt: 'Dark-fantasy anime-style portrait icon of an arcane battlemage with glowing cyan rune aura, clean square avatar framing, no text'},
  // VFX & Animated Effect Sprite Sheets
  {id: 'vfx.slash_arc', cat: 'vfx', type: 'image', size: '512×128 (4×1)', en: 'VFX: Ruler Slash Arc', ar: 'تأثير: ضربة السيف', prompt: '4-frame horizontal sprite sheet (4x1 grid) of a sweeping cyan-white dark-fantasy blade slash arc VFX, transparent alpha background, no text'},
  {id: 'vfx.dash_trail', cat: 'vfx', type: 'image', size: '512×128 (4×1)', en: 'VFX: Shadow Step Trail', ar: 'تأثير: أثر خطوة الظل', prompt: '4-frame horizontal sprite sheet (4x1 grid) of violet smoky shadow dash burst VFX, transparent alpha background, no text'},
  {id: 'vfx.dagger_storm', cat: 'vfx', type: 'image', size: '512×128 (4×1)', en: 'VFX: Dagger Storm', ar: 'تأثير: عاصفة الخناجر', prompt: '4-frame horizontal sprite sheet (4x1 grid) of glowing cyan-violet spinning phantom dagger projectile VFX, transparent alpha background, no text'},
  {id: 'vfx.monarch_domain', cat: 'vfx', type: 'image', size: '512×512 (2×2)', en: 'VFX: Monarch Domain', ar: 'تأثير: نطاق الملك', prompt: '4-frame 2x2 grid sprite sheet of expanding dark arcane violet-cyan shockwave rune ring burst, transparent alpha background, no text'},
  {id: 'vfx.arise_portal', cat: 'vfx', type: 'image', size: '512×512 (2×2)', en: 'VFX: ARISE Extraction', ar: 'تأثير: استخراج الظل', prompt: '4-frame 2x2 grid sprite sheet of rising smoky violet soul pillars emerging from a glowing ground rune, transparent alpha background, no text'},
  {id: 'vfx.level_up_burst', cat: 'vfx', type: 'image', size: '512×512 (2×2)', en: 'VFX: Level Up Burst', ar: 'تأثير: ترقية المستوى', prompt: '4-frame 2x2 grid sprite sheet of golden-cyan vertical light pillar and ascending sparkles, transparent alpha background, no text'},
  {id: 'vfx.hit_spark', cat: 'vfx', type: 'image', size: '512×128 (4×1)', en: 'VFX: Hit / Crit Spark', ar: 'تأثير: شرارة الضربة', prompt: '4-frame horizontal sprite sheet (4x1 grid) of sharp white-gold impact slash sparks, transparent alpha background, no text'},
  {id: 'vfx.boss_enrage', cat: 'vfx', type: 'image', size: '512×512 (2×2)', en: 'VFX: Boss Enrage Aura', ar: 'تأثير: هالة غضب الزعيم', prompt: '4-frame 2x2 grid sprite sheet of pulsing crimson-violet flame aura ring, transparent alpha background, no text'},
  // Audio SFX (all 6 bundled WAV clips)
  {id: 'sfx.slash', cat: 'audio', type: 'audio', en: 'SFX: Slash', ar: 'صوت: ضربة السيف', prompt: 'Crisp fast dark-fantasy blade slash whoosh WAV sound effect'},
  {id: 'sfx.crit', cat: 'audio', type: 'audio', en: 'SFX: Critical Hit', ar: 'صوت: ضربة حرجة', prompt: 'Sharp metallic critical hit impact chime WAV sound effect'},
  {id: 'sfx.dash', cat: 'audio', type: 'audio', en: 'SFX: Shadow Step', ar: 'صوت: خطوة الظل', prompt: 'Quick airy shadow dash teleport whoosh WAV sound effect'},
  {id: 'sfx.domain', cat: 'audio', type: 'audio', en: 'SFX: Monarch Domain', ar: 'صوت: نطاق الملك', prompt: 'Deep booming dark arcane shockwave burst WAV sound effect'},
  {id: 'sfx.arise', cat: 'audio', type: 'audio', en: 'SFX: ARISE', ar: 'صوت: انهض', prompt: 'Eerie rising spectral choir chord with bass swell WAV sound effect'},
  {id: 'sfx.level_up', cat: 'audio', type: 'audio', en: 'SFX: Level Up', ar: 'صوت: ترقية المستوى', prompt: 'Heroic crystalline level-up fanfare chime WAV sound effect'}
];

const DEFAULT_CATALOG = {
  schemaVersion: 1,
  revision: 1,
  gates: {
    e:   {label: 'E',   unlockLevel: 0,  prevClears: 0,  waves: 4, mythicPct: 0.00},
    d:   {label: 'D',   unlockLevel: 10, prevClears: 10, waves: 4, mythicPct: 0.00},
    c:   {label: 'C',   unlockLevel: 22, prevClears: 15, waves: 5, mythicPct: 0.05},
    b:   {label: 'B',   unlockLevel: 36, prevClears: 20, waves: 5, mythicPct: 0.20},
    a:   {label: 'A',   unlockLevel: 52, prevClears: 25, waves: 6, mythicPct: 0.70},
    s:   {label: 'S',   unlockLevel: 68, prevClears: 30, waves: 6, mythicPct: 3.00},
    red: {label: 'RED', unlockLevel: 85, prevClears: 25, waves: 7, mythicPct: 9.00}
  },
  enemies: {
    goblin:   {type: 'swarm',       baseHp: 58,  baseDmg: 11, speed: 2.45},
    archer:   {type: 'ranged',      baseHp: 48,  baseDmg: 14, speed: 2.10},
    brute:    {type: 'tank',        baseHp: 125, baseDmg: 20, speed: 1.75},
    spider:   {type: 'swarm',       baseHp: 68,  baseDmg: 13, speed: 2.95},
    serpent:  {type: 'assassin',    baseHp: 84,  baseDmg: 18, speed: 2.85},
    frostElf: {type: 'ranged',      baseHp: 145, baseDmg: 24, speed: 2.55},
    wisp:     {type: 'caster',      baseHp: 78,  baseDmg: 21, speed: 2.40},
    wolf:     {type: 'assassin',    baseHp: 110, baseDmg: 22, speed: 3.25},
    golem:    {type: 'tank',        baseHp: 230, baseDmg: 28, speed: 1.50},
    wraith:   {type: 'caster',      baseHp: 140, baseDmg: 30, speed: 2.50},
    boss:     {type: 'bruiserBoss', baseHp: 480, baseDmg: 34, speed: 2.05}
  },
  dropOdds: {
    e:   {common: 68.0, uncommon: 26.0, rare: 5.5,  epic: 0.48, legendary: 0.02,  mythic: 0.00},
    d:   {common: 54.0, uncommon: 32.0, rare: 12.0, epic: 1.90, legendary: 0.10,  mythic: 0.00},
    c:   {common: 38.0, uncommon: 36.0, rare: 20.0, epic: 5.40, legendary: 0.55,  mythic: 0.05},
    b:   {common: 24.0, uncommon: 32.0, rare: 29.0, epic: 12.5, legendary: 2.30,  mythic: 0.20},
    a:   {common: 14.0, uncommon: 24.0, rare: 32.0, epic: 22.5, legendary: 6.80,  mythic: 0.70},
    s:   {common: 6.0,  uncommon: 14.0, rare: 28.0, epic: 32.0, legendary: 17.0,  mythic: 3.00},
    red: {common: 0.0,  uncommon: 8.0,  rare: 20.0, epic: 36.0, legendary: 27.0,  mythic: 9.00}
  },
  forge: {
    rare:      {shards: 25,  gold: 600},
    epic:      {shards: 85,  gold: 2800},
    legendary: {shards: 280, gold: 11000},
    mythic:    {shards: 800, gold: 35000}
  },
  skills: {
    bladeMastery:    {maxRank: 10, perRankPct: 2.5},
    shadowSwiftness: {maxRank: 10, perRankPct: 1.5},
    ironVitality:    {maxRank: 10, perRankPct: 3.0},
    arcaneSurge:     {maxRank: 10, perRankPct: 3.0},
    monarchWill:     {maxRank: 10, perRankPct: 3.0},
    fortuneEye:      {maxRank: 10, perRankPct: 1.2}
  }
};

const DEFAULT_LOCALE = {
  schemaVersion: 1,
  revision: 1,
  strings: {
    region_city_main:        {en: 'Main City',         ar: 'المدينة الرئيسية'},
    region_wilderness_north: {en: 'Northern Wilderness', ar: 'البرية الشمالية'},
    rank_e:                  {en: 'Goblin Gate',       ar: 'بوابة الغوبلن'},
    rank_d:                  {en: 'Spider Cavern',     ar: 'كهف العناكب'},
    rank_c:                  {en: 'Lizardman Swamp',   ar: 'مستنقع الزواحف'},
    rank_b:                  {en: 'Ice Elf Tundra',    ar: 'تندرا الجان الجليدي'},
    rank_a:                  {en: 'Demon Castle',      ar: 'قلعة الشياطين'},
    rank_s:                  {en: 'Shadow Citadel',    ar: 'معقل الظل'},
    rank_red:                {en: 'Red Gate: Abyss',   ar: 'البوابة الحمراء: الهاوية'}
  }
};

let assetManifest = {schemaVersion: 1, revision: 1, assets: {}};
// A missing file has a verified null SHA. An absent base means loading failed.
const studioBases = new Map();
let selectedAssetId = ASSET_SLOTS[0].id;
let selectedAnimState = ''; // '' = static base sprite; or idle/walk/attack/dash/hit/death
let animPlaying = true;
let animFrame = 0;
let animLastTime = 0;
let animImage = null;
let animImageSrc = '';
let assetCategory = 'all';
let assetQuery = '';
const pendingUploads = new Map(); // slotKey -> {file, dataUrl, base64, sha256, bytes, ext}
const pendingReads = new Map();
const assetRemovals = new Map();
const assetTypes = new Set(ASSET_SLOTS.map(slot => slot.cat));
const assetPrefixes = new Map(ASSET_SLOTS.map(slot => [slot.id.split('.')[0], slot.cat]));

const ANIM_STATES = ['', 'idle', 'walk', 'attack', 'dash', 'hit', 'death'];
const isActorSlot = slot => slot.cat === 'monsters' || slot.cat === 'shadows' ||
  (slot.cat === 'characters' && !slot.id.startsWith('portrait.'));

function previewOnly(slot, state = '') {
  if (slot.unbound) return true;
  if (slot.custom && !/\.(armor|weapon)_(common|uncommon|rare|epic|legendary|mythic)$/.test(slot.id)) return true;
  if (!state || !isActorSlot(slot)) return false;
  if (slot.cat === 'characters') {
    return !['idle', 'walk', 'attack', 'dash', 'skill_slash', 'skill_storm', 'skill_domain', 'cast'].includes(state);
  }
  if (state === 'attack') return slot.cat !== 'shadows' && slot.id !== 'enemy.boss';
  return !['idle', 'walk', 'hit'].includes(state);
}
const activeSlotKey = () => {
  const slot = slotById(selectedAssetId);
  return isActorSlot(slot) && selectedAnimState ? `${slot.id}.${selectedAnimState}` : slot.id;
};
// A selected animation row backed by the base master sheet resolves to the base
// slot so manifest edits, staged media and the published entry stay together.
function activeAssetKey() {
  const slot = slotById(selectedAssetId);
  if (!isActorSlot(slot) || !selectedAnimState) return slot.id;
  const stripKey = `${slot.id}.${selectedAnimState}`;
  const frames = assetManifest.assets[slot.id]?.spriteSheet?.stateFrames?.[selectedAnimState];
  const masterState = Array.isArray(frames) && frames.length > 0 &&
    !(assetManifest.assets[stripKey]?.bytes > 0) && !pendingUploads.has(stripKey);
  return masterState ? slot.id : stripKey;
}

let catalogData = structuredClone(DEFAULT_CATALOG);
let catalogTab = 'gates';
// Only authored overrides belong in the optional Android feed.
const emptyLocale = {schemaVersion: 1, revision: 1, strings: {}};
let localeData = structuredClone(emptyLocale);

function bytesToHex(buffer) {
  return [...new Uint8Array(buffer)].map(b => b.toString(16).padStart(2, '0')).join('');
}

function arrayBufferToBase64(buf) {
  const bytes = new Uint8Array(buf);
  let bin = '';
  const chunk = 8192;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin);
}

const BASE_ANIM_SUFFIXES = new Set([...ANIM_STATES, 'cast', 'skill_slash', 'skill_storm', 'skill_domain', 'arise']);

function studioImageUrl(key) {
  const staged = pendingUploads.get(key);
  if (staged?.dataUrl) return staged.dataUrl;
  const entry = assetManifest.assets[key];
  return entry?.file && entry.bytes > 0 ? ASSET_RAW_BASE + entry.file : '';
}

function hasAssetDraft(key) {
  return Object.hasOwn(assetManifest.assets, key) || pendingUploads.has(key) || pendingReads.has(key);
}

// Prefer existing named slots. A new placement gets an independent override
// so editing its image never changes every tree or arch in the world.
function sceneAssetKey(regionId, id, style) {
  const skin = skinOf(id, style);
  if (skin === 'hub_portal') return 'prop.hub_portal';
  const full = 'prop.' + id;
  if (hasAssetDraft(full)) return full;
  const short = 'prop.' + shortPropId(regionId, id);
  if (hasAssetDraft(short) || ASSET_SLOTS.some(slot => slot.id === short)) return short;
  if (id === 'city_main_plaza_fountain') {
    if (skin === 'stone_fountain' && hasAssetDraft('prop.stone_fountain')) return 'prop.stone_fountain';
    return 'prop.fountain';
  }
  return full;
}

// Keep the card for actors with separate strips even if they have no base file.
function assetCardId(key) {
  const parts = key.split('.');
  if (!ANIM_STATES.includes(parts.at(-1))) return key;
  const [prefix, type] = parts;
  const strip = (['enemy', 'shadow'].includes(prefix) && parts.length === 3) ||
    (prefix === 'char' && type === 'hunter' && [4, 5].includes(parts.length)) ||
    (prefix === 'library' && ['characters', 'monsters', 'shadows'].includes(type) && parts.length === 4);
  return strip ? parts.slice(0, -1).join('.') : key;
}

function allAssetSlots() {
  const known = new Set(ASSET_SLOTS.map(s => s.id));
  const extra = [];
  const keys = new Set([...Object.keys(assetManifest.assets), ...pendingUploads.keys()]);
  const bindings = new Set();
  if (typeof maps !== 'undefined') {
    for (const [regionId, map] of Object.entries(maps)) {
      const background = 'world.' + regionId + '.bg';
      keys.add(background);
      bindings.add(background);
      for (const [id, value] of Object.entries(map.objects)) {
        const style = objectStyle(id, value);
        keys.add(sceneAssetKey(regionId, id, style));
        for (const key of propSlots(regionId, id, style)) bindings.add(key);
      }
    }
  }
  for (const key of keys) {
    const id = assetCardId(key);
    if (known.has(id)) continue;
    known.add(id);
    const parts = id.split('.');
    if (/^world\.[a-z0-9_]+\.bg$/.test(id)) {
      extra.push({id, cat: 'maps', type: 'image', en: parts[1], ar: parts[1],
        unbound: !bindings.has(id), prompt: '2.5D dark-fantasy map of ' + parts[1]});
    } else if (/^prop\.[a-z0-9_]+$/.test(id)) {
      const names = typeof labels !== 'undefined' && Object.hasOwn(labels, parts[1]) ? labels[parts[1]] : [parts[1], parts[1]];
      extra.push({id, cat: 'props', type: 'image', size: '512×512', unbound: !bindings.has(id),
        en: names[0], ar: names[1], prompt: '2.5D dark-fantasy ' + names[0] + ', transparent background, no text'});
    } else if (parts.length === 4 && parts[0] === 'char' && parts[1] === 'hunter') {
      if (BASE_ANIM_SUFFIXES.has(parts[3])) continue;
      extra.push({
        id,
        cat: 'characters',
        type: 'image',
        size: '256×256',
        en: `Outfit: ${parts[2]} / ${parts[3]}`,
        ar: `زي: ${parts[2]} / ${parts[3]}`,
        prompt: `2.5D dark-fantasy hunter (${parts[2]}) wearing ${parts[3].replace(/_/g, ' ')}, transparent alpha background, no text`,
        custom: true,
        unbound: !ASSET_SLOTS.some(slot => slot.id === 'char.hunter.' + parts[2])
      });
    } else {
      // Keep externally authored slots in their original namespace. A matching
      // prefix alone is not evidence of an Android consumer.
      const cat = isLibraryKey(id) ? parts[1] : assetPrefixes.get(parts[0]);
      if (!cat) continue;
      const name = parts.at(-1).replaceAll('_', ' ');
      extra.push({id, cat, type: cat === 'audio' ? 'audio' : 'image',
        en: name, ar: name, unbound: true, prompt: name});
    }
  }
  return [...ASSET_SLOTS, ...extra];
}

function slotById(id) {
  return ASSET_SLOTS.find(s => s.id === id) ?? allAssetSlots().find(s => s.id === id) ?? ASSET_SLOTS[0];
}

function slotName(slot) {
  const name = assetManifest.assets[slot.id]?.builderName;
  return typeof name === 'string' && name ? name : (arabic ? slot.ar : slot.en);
}

// Authored labels, IDs and translations must round-trip as text, including quotes.
function htmlText(value) {
  return String(value ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#39;');
}

function ensureAssetEntry(slotId) {
  return assetManifest.assets[slotId] ?? {
    file: '',
    bytes: 0,
    anchorX: 0.5,
    anchorY: 0.85,
    scale: 1.0
  };
}

function isStudioMode() {
  return mode === 'assets' || mode === 'catalogs' ||
    mode === 'prefabs' || mode === 'waves' || mode === 'quests';
}

function guideTopic() {
  if (mode === 'prefabs') return engineSubTab === 'prefabs' ? 'monsters' : 'skills';
  if (mode === 'quests') return selectedStoryTab === 'messages' ? 'messages' : 'story';
  if (mode === 'waves') {
    if (selectedCampId) return 'camps';
    if (selectedWaveGate === 'tower') return 'tower';
    return engineData.waves[selectedWaveGate]?.dungeon ? 'dungeons' : 'encounters';
  }
  return {gameplay: 'rules', catalogs: 'balance'}[mode] ?? mode;
}

function refreshWorkspaceActions() {
  if ($('delivery-revisions').open) renderRevisions();
  const studio = isStudioMode();
  const kind = mode === 'catalogs' ? (catalogTab === 'locale' ? 'locale' : 'catalog')
    : mode === 'assets' ? 'assets' : studio ? 'engine' : 'world';
  showRecoveryOptions(kind);
  $('map-settings').hidden = $('map-delivery').hidden = $('pointer').hidden = studio;
  $('open').hidden = $('export').hidden = studio;
  $('github-publish').hidden = studio || !gitEnabled;
  for (const [doc, exp, publish] of [
    ['assets', 'asset-export-manifest', 'asset-publish'],
    ['catalog', 'catalog-export', 'catalog-publish'],
    ['locale', 'locale-export', 'locale-publish'],
    ['engine', 'engine-export', 'engine-publish'],
  ]) {
    $(exp).hidden = kind !== doc;
    $(publish).hidden = kind !== doc || !gitEnabled;
  }
  const instructions = {
    scene: ['Select an object or spawn, then drag it on the map.', 'اختر عنصراً أو نقطة وصول ثم اسحبها على الخريطة.'],
    collision: ['Draw a boundary, attach it to the map or object, then use Test walk.', 'ارسم حداً واربطه بالخريطة أو بالعنصر ثم جرّب المشي.'],
    rules: ['Map rules affect this map. Check each gate and its arrival with Test walk.', 'تخص القواعد هذه الخريطة. تحقق من كل بوابة ونقطة وصول عبر اختبار المشي.'],
    assets: ['Choose a slot, stage its file and publish that slot. Recover other local drafts from the sidebar.', 'اختر خانة وجهّز ملفها ثم انشر الخانة. استعد المسودات المحلية الأخرى من القائمة الجانبية.'],
    catalog: ['Tune gate progression, monsters, loot or skill-tree ranks. Mythic drop odds are in Loot & Forge.', 'عدّل تقدم البوابات أو الوحوش أو الغنائم أو رتب شجرة المهارات. نسب سقوط الميثك في الغنائم والحدادة.'],
    locale: ['Edit an existing translation key, publish strings.json, then check that text in the game.', 'عدّل مفتاح ترجمة مستخدماً وانشر ملف الترجمة ثم تحقق من النص في اللعبة.'],
    monsters: ['Start with a monster or boss example. Edit its stats, then select it by name in Waves.', 'ابدأ بمثال لوحش أو زعيم. عدّل خصائصه ثم اختره بالاسم في الموجات.'],
    skills: ['Bind a skill to an action for build 16+. Check the controls in both HUD previews.', 'اربط المهارة بزر في البناء 16 فأحدث. افحص الأزرار في مقاسَي معاينة الواجهة.'],
    encounters: ['Choose a Gate rank for waves, or open Camp examples for an outdoor fight. Create walkable dungeons in Scene first.', 'اختر رتبة بوابة للموجات أو افتح أمثلة المعسكرات للقتال في الخارج. أنشئ خريطة الزنزانة القابلة للمشي في المشهد أولًا.'],
    camps: ['Choose the combat map and camp center. Check No captain for a pack-only fight. Review the route, then enable the camp.', 'اختر خريطة القتال ومركز المعسكر. فعّل بلا قائد لقتال المجموعات فقط. راجع المسار ثم فعّل المعسكر.'],
    dungeons: ['Choose the outdoor entrance. Assign one room per wave, check the route to the exit, then enable the encounter.', 'اختر المدخل الخارجي. عيّن غرفة لكل موجة وتحقّق من الطريق إلى المخرج ثم فعّل المواجهة.'],
    tower: ['Add a floor band, choose an arena and rewards, then preview the first and last floors.', 'أضف نطاق طوابق واختر الساحة والمكافآت ثم عاين الطابق الأول والأخير.'],
    messages: ['Write both translations. Link the message to an NPC or quest, or choose a one-time event.', 'اكتب النص باللغتين. اربط الرسالة بشخصية أو مهمة أو اختر حدثًا لمرة واحدة.'],
    story: ['Choose an objective and a reward. Link a message and enable the quest. Each ID pays once per save.', 'اختر الهدف والمكافأة. اربط رسالة وفعّل المهمة. تُمنح المكافأة مرة لكل معرّف في الحفظ.'],
  };
  const topic = guideTopic();
  const hint = tr(...instructions[studio && kind !== 'engine' ? kind : topic]);
  const file = studio ? STUDIO_PATHS[kind].split('/').pop() : 'world.json';
  $('workspace-guide').textContent = studio ? hint : file + ' · ' + hint;
  const manual = 'manual.html?lang=' + tr('en', 'ar');
  $('builder-manual').href = manual;
  $('workspace-manual').href = manual + '#' + topic;
  const source = $('workspace-source');
  source.hidden = !studio;
  if (studio) {
    const base = studioBases.get(kind);
    const state = !gitEnabled ? tr('Local revision ', 'الإصدار المحلي ') + studioDocument(kind).revision
      : !base ? tr('GitHub source unavailable', 'مصدر GitHub غير متاح')
      : base.sha ? tr('GitHub revision ', 'إصدار GitHub ') + base.data.revision
      : tr('First publication', 'النشر الأول');
    const dirty = studioDocumentDirty(kind);
    source.textContent = file + ' · ' + state +
      (dirty ? tr(' · Unpublished edits', ' · تعديلات غير منشورة') : '');
  }
}

function refreshStudio() {
  const studio = isStudioMode();
  const withoutInspector = studio && mode !== 'assets';
  $('workspace').classList.toggle('without-inspector', withoutInspector);
  $('inspector').hidden = withoutInspector;
  refreshWorkspaceActions();
  $('stage').hidden = studio;
  $('toolbar-world').hidden = studio;
  $('assets-panel').hidden = mode !== 'assets';
  $('catalogs-panel').hidden = mode !== 'catalogs';
  $('assets-tree').hidden = mode !== 'assets';
  $('assets-inspector').hidden = mode !== 'assets';
  $('catalogs-tree').hidden = mode !== 'catalogs';
  if (studio) {
    $('scene-tree').hidden = $('scene-inspector').hidden = true;
    $('zone-tree').hidden = $('zone-inspector').hidden = true;
    $('rules-tree').hidden = $('game-inspector').hidden = true;
    $('drawing-tools').hidden = true;
    $('walk-hint').hidden = true;
  }
  if (mode === 'assets') renderAssetsStudio();
  if (mode === 'catalogs') renderCatalogsStudio();
  if (typeof refreshEngineStudio === 'function') refreshEngineStudio();
}

function bundledPreview(slot) {
  if (!slot.preview) return '';
  return location.protocol === 'file:' ? '../../assets/' + slot.preview : slot.preview;
}

function customCategory() {
  return assetManifest.builderCategories?.find(category => category.id === assetCategory);
}

function categoriesChanged() {
  const base = studioBases.get('assets')?.data;
  return JSON.stringify(assetManifest.builderCategories ?? []) !== JSON.stringify(base?.builderCategories ?? []);
}

function showAssetCategory(category) {
  assetCategory = category;
  assetQuery = $('asset-search').value = '';
  renderAssetsStudio();
}

function renderLibraryActions() {
  for (const button of document.querySelectorAll('[data-asset-cat]')) {
    button.setAttribute('aria-pressed', button.dataset.assetCat === assetCategory);
  }
  const list = $('asset-categories');
  list.replaceChildren();
  for (const category of assetManifest.builderCategories ?? []) {
    const button = document.createElement('button');
    button.textContent = category.name;
    button.setAttribute('aria-pressed', category.id === assetCategory);
    button.onclick = () => showAssetCategory(category.id);
    list.append(button);
  }
  $('category-actions').hidden = !customCategory();
  $('category-publish').hidden = !gitEnabled || !categoriesChanged();
  const removals = $('asset-removals');
  removals.replaceChildren();
  for (const [key, removal] of assetRemovals) {
    const row = document.createElement('div');
    const label = document.createElement('code');
    label.textContent = tr('Removed · ', 'حُذف · ') + key;
    row.append(label);
    const undo = document.createElement('button');
    undo.textContent = tr('Undo', 'تراجع');
    undo.onclick = () => {
      if (removal.entry) assetManifest.assets[key] = removal.entry;
      if (removal.upload) pendingUploads.set(key, removal.upload);
      assetRemovals.delete(key);
      selectAsset(removal.slot.id, removal.slot.cat);
      selectedAnimState = removal.state;
      refreshAfterMediaChange();
    };
    row.append(undo);
    if (gitEnabled && studioBases.get('assets')?.data.assets[key]) {
      const publish = document.createElement('button');
      publish.textContent = tr('Publish deletion', 'نشر الحذف');
      publish.className = 'danger';
      publish.onclick = () => publishStudio('assets', {remove: key});
      row.append(publish);
    }
    removals.append(row);
  }
}

function renderAssetsStudio() {
  renderLibraryActions();
  const grid = $('asset-grid');
  const q = assetQuery.trim().toLowerCase();
  const category = customCategory();
  const filtered = allAssetSlots().filter(s => {
    if (category) {
      if (assetManifest.assets[s.id]?.builderCategory !== category.id) return false;
    } else if (assetCategory !== 'all' && s.cat !== assetCategory) return false;
    if (!q) return true;
    return s.id.toLowerCase().includes(q) ||
      slotName(s).toLowerCase().includes(q) ||
      s.en.toLowerCase().includes(q) ||
      s.ar.includes(q);
  });
  grid.replaceChildren();
  if (filtered.length && !filtered.some(slot => slot.id === selectedAssetId)) {
    selectedAssetId = filtered[0].id;
    selectedAnimState = '';
    animFrame = 0;
  }
  if (!filtered.length) {
    grid.textContent = tr('No matching assets.', 'لا توجد أصول مطابقة.');
    $('assets-inspector').hidden = true;
    $('asset-publish').disabled = true;
    $('asset-export-file').hidden = true;
    return;
  }
  $('assets-inspector').hidden = mode !== 'assets';
  for (const slot of filtered) {
    const card = document.createElement('button');
    card.type = 'button';
    card.className = 'asset-card';
    card.setAttribute('aria-pressed', slot.id === selectedAssetId);
    const pending = pendingUploads.get(slot.id);
    const attached = assetManifest.assets[slot.id];
    const hasFile = attached && typeof attached.file === 'string' && attached.file.length > 0 && (attached.bytes ?? 0) > 0;
    const thumbSrc = studioImageUrl(slot.id) || bundledPreview(slot);
    const media = slot.type === 'audio'
      ? `<div class="asset-audio-badge">♪</div>`
      : (thumbSrc
          ? `<img src="${htmlText(thumbSrc)}" alt="" loading="lazy">`
          : `<div class="asset-empty-badge">+</div>`);
    const edited = JSON.stringify(attached) !== JSON.stringify(studioBases.get('assets')?.data.assets[slot.id]);
    const badge = pending || (attached && edited)
      ? `<span class="asset-tag pending">${tr('Staged', 'جاهز')}</span>`
      : (hasFile
          ? `<span class="asset-tag live">GitHub</span>`
          : (slot.preview ? `<span class="asset-tag built">${tr('Built-in', 'مدمج')}</span>` : ''));
    const note = previewOnly(slot) ? tr('Preview only', 'للمعاينة فقط') : '';
    card.innerHTML = `<div class="asset-thumb checker">${media}${badge}</div>
      <div class="asset-meta"><strong>${htmlText(slotName(slot))}</strong><code>${htmlText(slot.id)}</code>${note}</div>`;
    card.onclick = () => {
      selectedAssetId = slot.id;
      selectedAnimState = '';
      animFrame = 0;
      animLastTime = 0;
      renderAssetsStudio();
    };
    grid.append(card);
  }
  renderAssetInspector();
}

const STYLE_LOCK_PREFIX =
  'Solo Leveling inspired dark-fantasy 2.5D mobile RPG art, cohesive obsidian slate & charcoal palette with crisp spectral cyan (#38BDF8), arcane violet (#A855F7), and ember gold (#F59E0B) rim lighting, clean game-ready painted cel-shading, zero UI, zero text, zero watermark. ';

function currentPromptFor(slot) {
  if (slot.type === 'audio') return slot.prompt;
  const entry = ensureAssetEntry(activeAssetKey());
  const parts = [slot.prompt];
  const scale = Number(entry.scale ?? 1.0);
  const cols = Math.max(1, Number($('asset-cols')?.value ?? entry.spriteSheet?.columns ?? 1));
  const rows = Math.max(1, Number($('asset-rows')?.value ?? entry.spriteSheet?.rows ?? 1));

  // Smart context injection from live Game Builder maps, weather, rules & catalogs.
  if (slot.cat === 'maps' && typeof maps === 'object') {
    const targetMapId = slot.id.replace(/^world\./, '').replace(/\.bg$/, '');
    const m = maps[targetMapId];
    if (m && Array.isArray(m.size)) {
      const [mw, mh] = m.size;
      const ratio = (mw / mh).toFixed(2);
      const area = mw * mh;
      const scaleDesc = area >= 16000
        ? 'vast sprawling expansive'
        : (area >= 7000 ? 'large detailed' : 'compact cozy');
      const shapeDesc = Math.abs(mw - mh) <= 4 ? 'circular' : `elliptical ${mw}:${mh} (ratio ${ratio})`;
      const r = m.rules ?? {};
      const weatherDesc = r.weather && r.weather !== 'none'
        ? `subtle ${r.weather.replace(/_/g, ' ')} atmosphere (density ${r.weatherDensity ?? 0.6})`
        : 'clear dark-fantasy air';
      parts.push(
        `ADAPTED TO LIVE MAP CONFIG: ${scaleDesc} ${shapeDesc} playable zone (${mw}×${mh} world units, terrain: ${r.terrain ?? (targetMapId === 'city_main' ? 'city' : 'grass')}, ${weatherDesc}). Frame the entire ${shapeDesc} landmass with generous open walkable center matching ${ratio} aspect ratio and pure transparent alpha outside the rim.`
      );
    }
  } else if (slot.cat === 'monsters') {
    const kind = slot.id.replace(/^enemy\./, '');
    const cfg = catalogData?.enemies?.[kind === 'frostelf' ? 'frostElf' : kind];
    if (cfg) {
      parts.push(
        `LIVE MONSTER CONFIG: archetype "${cfg.type}" (HP ${cfg.baseHp}, DMG ${cfg.baseDmg}, speed ${cfg.speed}), in-game display scale ${scale.toFixed(2)}x, ground anchor (${entry.anchorX ?? 0.5}, ${entry.anchorY ?? 0.85}).`
      );
    }
  } else if (isActorSlot(slot) || slot.cat === 'props') {
    const activeObj = typeof active === 'function' && typeof selected === 'string'
      ? active()?.objects?.[selected]
      : null;
    const appliesToSelection = slot.cat === 'props' && activeObj &&
      propSlots(mapId, selected, objectStyle(selected, activeObj)).includes(slot.id);
    const rotNote = appliesToSelection && (activeObj.rotation || activeObj.rotationX || activeObj.rotationY)
      ? `, scene orientation X ${activeObj.rotationX ?? 0}°, Y ${activeObj.rotationY ?? 0}°, Z ${activeObj.rotation ?? 0}°`
      : '';
    parts.push(
      `LIVE SIZE & ANCHOR: display scale ${scale.toFixed(2)}x, feet/base aligned at anchor (${entry.anchorX ?? 0.5}, ${entry.anchorY ?? 0.85})${rotNote}, ${slot.cat === 'props' ? '2.5D oblique angle matching isometric world' : 'face RIGHT (game mirrors left automatically)'}.`
    );
  }

  if (isActorSlot(slot) && selectedAnimState) {
    parts.push(
      `ANIMATION SHEET: ${selectedAnimState.toUpperCase()} action, exact ${cols}x${rows} uniform grid (${cols * rows} equal square cells, transparent alpha, consistent character height and boot baseline across every frame).`
    );
  } else if (slot.cat === 'vfx') {
    parts.push(
      `VFX SHEET: exact ${cols}x${rows} uniform grid, centered burst inside each cell, bright glowing core with clean alpha falloff.`
    );
  } else if (cols > 1 || rows > 1) {
    parts.push(
      `SPRITE SHEET: exact ${cols}x${rows} uniform grid (${cols * rows} equal cells, transparent alpha background, zero borders or grid lines, consistent anchor baseline across every cell for smooth animation).`
    );
  }

  const body = parts.join(' ');
  return $('asset-style-lock')?.checked ? STYLE_LOCK_PREFIX + body : body;
}

function updateAssetVisualTransform(entry) {
  const transforms = !$('asset-anchors').hidden;
  const s = transforms ? Math.max(0.1, Math.min(4, Number(entry.scale ?? 1.0))) : 1;
  const imgEl = $('asset-preview-img');
  const animCanvas = $('asset-anim-canvas');
  const cross = $('asset-crosshair');
  const handle = $('asset-scale-handle');
  const ref = $('asset-zone-ref');
  const frame = $('asset-frame');
  frame.hidden = imgEl.hidden && animCanvas.hidden;
  frame.style.transform = `scale(${s})`;
  // Keep the handle a constant touch target even at the smallest zoom.
  cross.style.transform = `translate(-50%, -50%) scale(${1 / s})`;
  if (cross) {
    cross.style.left = ((entry.anchorX ?? 0.5) * 100) + '%';
    cross.style.top = ((entry.anchorY ?? 0.85) * 100) + '%';
  }
  const showRef = transforms && (!imgEl?.hidden || !animCanvas?.hidden);
  cross.hidden = !showRef;
  if (handle) handle.hidden = !showRef;
  if (ref) ref.hidden = !showRef;
}

async function processStagedImage(modeKind) {
  const slot = slotById(selectedAssetId);
  const slotKey = activeAssetKey();
  const pending = pendingUploads.get(slotKey);
  if (!pending || slot.type === 'audio') {
    return status(tr('Stage an image file first.', 'اختر صورة أولاً.'), true);
  }
  const img = new Image();
  await new Promise((res, rej) => { img.onload = res; img.onerror = rej; img.src = pending.dataUrl; });
  const c = document.createElement('canvas');
  let w = img.naturalWidth, h = img.naturalHeight;
  if (modeKind === 'webp' && Math.max(w, h) > 1024) {
    const ratio = 1024 / Math.max(w, h);
    w = Math.round(w * ratio);
    h = Math.round(h * ratio);
  }
  c.width = w; c.height = h;
  const cx = c.getContext('2d', {willReadFrequently: true});
  cx.drawImage(img, 0, 0, w, h);

  if (modeKind === 'white' || modeKind === 'black') {
    const id = cx.getImageData(0, 0, w, h);
    const d = id.data;
    const isBg = (i) => modeKind === 'white'
      ? d[i] > 232 && d[i + 1] > 232 && d[i + 2] > 232 && Math.abs(d[i] - d[i + 1]) < 20
      : Math.max(d[i], d[i + 1], d[i + 2]) < 24;
    const seen = new Uint8Array(w * h);
    const stack = [];
    const push = (x, y) => {
      const k = y * w + x;
      if (seen[k]) return;
      if (isBg(k * 4)) { seen[k] = 1; stack.push(k); }
    };
    for (let x = 0; x < w; x++) { push(x, 0); push(x, h - 1); }
    for (let y = 0; y < h; y++) { push(0, y); push(w - 1, y); }
    while (stack.length) {
      const k = stack.pop();
      d[k * 4 + 3] = 0;
      const x = k % w, y = (k - x) / w;
      if (x > 0) push(x - 1, y);
      if (x < w - 1) push(x + 1, y);
      if (y > 0) push(x, y - 1);
      if (y < h - 1) push(x, y + 1);
    }
    cx.putImageData(id, 0, 0);
  }

  const outMime = modeKind === 'webp' ? 'image/webp' : 'image/png';
  const outExt = modeKind === 'webp' ? 'webp' : 'png';
  const blob = await new Promise(res => c.toBlob(res, outMime, 0.88));
  if (!blob) return status(tr('Image processing failed.', 'فشل معالجة الصورة.'), true);
  const buf = await blob.arrayBuffer();
  const sha256 = bytesToHex(await crypto.subtle.digest('SHA-256', buf));
  const base64 = arrayBufferToBase64(buf);
  const dataUrl = `data:${outMime};base64,${base64}`;
  if (pendingUploads.get(slotKey) !== pending) return;
  if (blob.size > STUDIO_ASSET_BYTES || blob.type !== outMime) {
    return status(tr('Conversion failed or exceeded 4 MiB.', 'تعذر التحويل أو تجاوز الحجم الحد المسموح.'), true);
  }
  pendingUploads.set(slotKey, {file: pending.file, dataUrl, base64, sha256, bytes: blob.size, ext: outExt});
  status(tr(
    `Updated ${slotKey} → ${(blob.size / 1024).toFixed(1)} KB (.${outExt})`,
    `تم تحسين ${slotKey} ← ${(blob.size / 1024).toFixed(1)} KB (.${outExt})`
  ));
  refreshAfterMediaChange();
}

function refreshAfterMediaChange() {
  queueStudioSave('assets');
  if (mode === 'assets') renderAssetsStudio();
  else if (!isStudioMode() && typeof draw === 'function') draw();
  refreshWorkspaceActions();
}

function renderAssetInspector() {
  const slot = slotById(selectedAssetId);
  const slotKey = activeAssetKey();
  const entry = ensureAssetEntry(slotKey);
  const sheet = entry.spriteSheet ?? {columns: 1, rows: 1, frameCount: 1, fps: 10, loop: true};
  const pending = pendingUploads.get(slotKey);
  const removed = assetRemovals.has(slotKey);
  const busy = pendingReads.has(slotKey);
  $('asset-edit').disabled = removed || !!selectedAnimState;
  $('asset-duplicate').disabled = removed || busy || !!selectedAnimState || !(pending || entry.bytes);
  $('asset-delete').disabled = removed || busy || !hasAssetDraft(slotKey) || (!!selectedAnimState && slotKey === slot.id);
  $('asset-settings').inert = removed;
  $('asset-publish').textContent = categoriesChanged()
    ? tr('Publish asset + categories', 'نشر الأصل والتصنيفات')
    : tr('Attach & Publish to GitHub', 'ربط ونشر على GitHub');
  const supportsAnim = isActorSlot(slot) || slot.cat === 'vfx' || slot.cat === 'props';
  const bundledGate = slotKey === 'prop.hub_portal' && !studioImageUrl(slotKey);
  const transforms = supportsAnim && !bundledGate;
  $('asset-anchors').hidden = $('asset-scale-wrap').hidden = !transforms;
  $('asset-file').accept = slot.type === 'audio' ? '.wav' : '.png,.webp,.jpg,.jpeg';
  $('asset-drop-hint').textContent = slot.type === 'audio'
    ? tr('WAV up to 2 MB. Dev bundles use mono or stereo PCM, 8/16-bit, 8–48 kHz, up to 1 MiB decoded.',
      'ملف WAV حتى ٢ ميغابايت. تدعم حزم التطوير PCM أحادي أو ثنائي القناة، ٨ أو ١٦ بت، ٨–٤٨ كيلوهرتز، حتى ١ ميبيبايت بعد فك الترميز.')
    : tr('PNG, WebP or JPEG up to 4 MiB', 'صورة PNG أو WebP أو JPEG حتى ٤ ميبيبايت');
  const support = $('asset-support');
  support.hidden = !bundledGate && !previewOnly(slot, selectedAnimState);
  support.textContent = bundledGate
    ? tr('Built-in portal anchor (0.5, 0.96). Upload an image to customize it.',
      'نقطة ارتكاز البوابة المدمجة (0.5، 0.96). ارفع صورة لتخصيصها.')
    : tr('Preview only. Android has no binding for this slot or action.',
      'للمعاينة فقط. هذه الخانة أو الحركة غير مرتبطة بلعبة أندرويد.');
  if (!slot.unbound && !previewOnly(slot, selectedAnimState) &&
      (slot.cat === 'hud' || (slot.cat === 'vfx' && !['vfx.slash_arc', 'vfx.dagger_storm'].includes(slot.id)))) {
    support.hidden = false;
    support.textContent = tr('Android build 16+', 'بناء أندرويد 16 فأحدث');
  }
  if (pending?.bundleAudio === false && !slot.unbound) {
    support.hidden = false;
    support.textContent = tr('This WAV cannot be included in a dev bundle. Convert it before publishing.',
      'لا يمكن تضمين هذا الصوت في حزمة التطوير. حوّله إلى التنسيق المطلوب قبل النشر.');
  }
  if (removed) {
    support.hidden = false;
    support.textContent = tr('Removed. Undo above to edit again.', 'حُذف الأصل. استخدم «تراجع» أعلاه لتعديله مجدداً.');
  }

  $('asset-title').textContent = slotName(slot);
  $('asset-id').textContent = slot.size ? `${slotKey} · ${slot.size}` : slotKey;
  $('asset-style-lock-wrap').hidden = slot.type === 'audio';
  $('asset-anim-wrap').hidden = !isActorSlot(slot);
  $('asset-anim-state').value = isActorSlot(slot) ? selectedAnimState : '';
  $('asset-sheet-wrap').hidden = !supportsAnim;
  $('asset-cols').value = sheet.columns ?? 1;
  $('asset-rows').value = sheet.rows ?? 1;
  $('asset-frames').value = sheet.frameCount ?? (sheet.columns ?? 1) * (sheet.rows ?? 1);
  $('asset-fps').value = sheet.fps ?? 10;
  $('asset-loop').checked = sheet.loop !== false;
  $('asset-anchor-x').value = entry.anchorX ?? 0.5;
  $('asset-anchor-y').value = entry.anchorY ?? 0.85;
  $('asset-scale').value = entry.scale ?? 1.0;
  $('asset-prompt').value = currentPromptFor(slot);
  $('asset-tools-wrap').hidden = slot.type === 'audio' || !pending;
  $('asset-sha').textContent = pending
    ? `SHA-256: ${pending.sha256.slice(0, 16)}… (${(pending.bytes / 1024).toFixed(1)} KB)`
    : (entry.sha256
        ? `SHA-256: ${entry.sha256.slice(0, 16)}… (${(entry.bytes / 1024).toFixed(1)} KB)`
        : tr('No remote override attached yet.', 'لم يُربط ملف خارجي بعد.'));
  const imgEl = $('asset-preview-img');
  const animCanvas = $('asset-anim-canvas');
  const cross = $('asset-crosshair');
  const audioEl = $('asset-preview-audio');
  const baseEntry = assetManifest.assets[slot.id];
  const baseHasMasterState = !!selectedAnimState &&
    isActorSlot(slot) &&
    slotKey === slot.id &&
    Array.isArray(baseEntry?.spriteSheet?.stateFrames?.[selectedAnimState]) &&
    baseEntry.spriteSheet.stateFrames[selectedAnimState].length > 0;
  const effectiveKey = slotKey;
  $('asset-frames').disabled = baseHasMasterState;
  const effectiveEntry = entry;
  const effectiveSheet = effectiveEntry.spriteSheet ?? sheet;
  const attached = assetManifest.assets[effectiveKey];
  const hasFile = attached && typeof attached.file === 'string' && attached.file.length > 0 && (attached.bytes ?? 0) > 0;
  const src = studioImageUrl(effectiveKey) || (selectedAnimState ? '' : bundledPreview(slot));
  const useAnimCanvas = supportsAnim && !!src && (effectiveSheet.frameCount > 1 || effectiveSheet.columns > 1 || effectiveSheet.rows > 1);
  if (baseHasMasterState) {
    $('asset-cols').value = effectiveSheet.columns ?? 1;
    $('asset-rows').value = effectiveSheet.rows ?? 1;
    $('asset-frames').value = effectiveSheet.stateFrames[selectedAnimState].length;
    const cfg = effectiveSheet.stateConfig?.[selectedAnimState];
    $('asset-fps').value = cfg?.fps ?? effectiveSheet.fps ?? 10;
    $('asset-loop').checked = cfg?.loop ?? (selectedAnimState === 'idle' || selectedAnimState === 'walk');
    $('asset-anchor-x').value = effectiveEntry.anchorX ?? 0.5;
    $('asset-anchor-y').value = effectiveEntry.anchorY ?? 0.85;
    $('asset-scale').value = effectiveEntry.scale ?? 1.0;
    $('asset-sha').textContent = tr(
      `Master sheet row: "${selectedAnimState}" (${effectiveSheet.stateFrames[selectedAnimState].length} frames from ${slot.id})`,
      `من لوحة الحركات الموحدة: "${selectedAnimState}" (${effectiveSheet.stateFrames[selectedAnimState].length} إطارات)`
    );
  }
  if (audioEl.src && audioEl.src !== src) audioEl.pause();
  if (slot.type === 'audio') {
    imgEl.hidden = true;
    animCanvas.hidden = true;
    cross.hidden = true;
    audioEl.hidden = !src;
    if (src) audioEl.src = src;
  } else if (useAnimCanvas) {
    audioEl.hidden = true;
    imgEl.hidden = true;
    animCanvas.hidden = false;
    cross.hidden = false;
    if (animImageSrc !== src) {
      animImageSrc = src;
      animCanvas.getContext('2d').clearRect(0, 0, animCanvas.width, animCanvas.height);
      animImage = new Image();
      animImage.crossOrigin = 'anonymous';
      animImage.src = src;
    }
    cross.style.left = ((entry.anchorX ?? 0.5) * 100) + '%';
    cross.style.top = ((entry.anchorY ?? 0.85) * 100) + '%';
  } else {
    audioEl.hidden = true;
    animCanvas.hidden = true;
    imgEl.hidden = !src;
    cross.hidden = !src;
    if (src) imgEl.src = src;
    cross.style.left = ((entry.anchorX ?? 0.5) * 100) + '%';
    cross.style.top = ((entry.anchorY ?? 0.85) * 100) + '%';
  }
  $('asset-play-btn').hidden = !useAnimCanvas;
  $('asset-play-btn').textContent = animPlaying ? tr('⏸ Pause', '⏸ إيقاف') : tr('▶ Play', '▶ تشغيل');
  $('asset-master-open').hidden = !supportsAnim;
  $('asset-publish').disabled = removed || busy || (!pending && !hasFile);
  $('asset-export-file').hidden = !pending;
  updateAssetVisualTransform(effectiveEntry);
}

function drawAnimPreview(now) {
  requestAnimationFrame(drawAnimPreview);
  if (mode !== 'assets') return;
  const canvasEl = $('asset-anim-canvas');
  if (!canvasEl || canvasEl.hidden || !animImage || !animImage.complete || !animImage.naturalWidth) return;
  const slot = slotById(selectedAssetId);
  const slotKey = activeAssetKey();
  const entry = ensureAssetEntry(slotKey);
  const masterFrames = (selectedAnimState &&
    isActorSlot(slot) &&
    slotKey === slot.id)
    ? entry.spriteSheet?.stateFrames?.[selectedAnimState]
    : null;
  const useMasterSlice = Array.isArray(masterFrames) && masterFrames.length > 0;
  const sheet = entry.spriteSheet ?? {columns: 1, rows: 1, frameCount: 1, fps: 10, loop: true};
  const cols = Math.max(1, Number(sheet.columns) || 1);
  const rows = Math.max(1, Number(sheet.rows) || 1);
  const total = useMasterSlice
    ? masterFrames.length
    : Math.max(1, Math.min(cols * rows, Number(sheet.frameCount ?? cols * rows) || 1));
  const stateCfg = useMasterSlice ? sheet.stateConfig?.[selectedAnimState] : null;
  const fps = Math.max(1, Math.min(60, Number(stateCfg?.fps ?? sheet.fps) || 10));
  const loop = stateCfg?.loop ?? (useMasterSlice ? (selectedAnimState === 'idle' || selectedAnimState === 'walk') : sheet.loop !== false);
  if (animPlaying) {
    if (!animLastTime) animLastTime = now;
    const elapsed = (now - animLastTime) / 1000;
    if (elapsed >= 1 / fps) {
      animLastTime = now;
      animFrame = loop
        ? (animFrame + 1) % total
        : Math.min(total - 1, animFrame + 1);
    }
  }
  const f = useMasterSlice ? masterFrames[animFrame % total] : (animFrame % total);
  const col = f % cols;
  const row = Math.floor(f / cols);
  const fw = animImage.naturalWidth / cols;
  const fh = animImage.naturalHeight / rows;
  const fit = Math.min(220 / fw, 160 / fh);
  const dw = Math.max(1, Math.round(fw * fit));
  const dh = Math.max(1, Math.round(fh * fit));
  if (canvasEl.width !== dw) canvasEl.width = dw;
  if (canvasEl.height !== dh) canvasEl.height = dh;
  const c2 = canvasEl.getContext('2d');
  c2.clearRect(0, 0, dw, dh);
  c2.drawImage(animImage, col * fw, row * fh, fw, fh, 0, 0, dw, dh);
}

// Reject broken containers before replacing a draft. Other valid WAV encodings
// can still use the independent feed. Match DevBundleAudio for the dev hint.
function checkBundleWav(buffer) {
  const view = new DataView(buffer);
  const word = at => view.getUint16(at, true);
  const number = at => view.getUint32(at, true);
  const tag = at => view.getUint32(at);
  if (view.byteLength < 44 || tag(0) !== 0x52494646 || tag(8) !== 0x57415645 ||
      number(4) + 8 !== view.byteLength) throw Error('WAV header');
  let offset = 12, format, dataSize;
  while (offset + 8 <= view.byteLength) {
    const length = number(offset + 4);
    const body = offset + 8;
    const next = body + length + (length & 1);
    if (next > view.byteLength) throw Error('WAV chunk');
    if (tag(offset) === 0x666d7420) {
      if (format || length < 16) throw Error('WAV format');
      format = body;
    } else if (tag(offset) === 0x64617461) {
      if (!format || dataSize !== undefined || !length) throw Error('WAV data');
      dataSize = length;
    }
    offset = next;
  }
  if (offset !== view.byteLength || !dataSize) throw Error('Incomplete WAV');
  const channels = word(format + 2), rate = number(format + 4), bits = word(format + 14);
  if (word(format) !== 1) return false;
  const frame = channels * bits / 8;
  if (!frame || !rate || word(format + 12) !== frame || number(format + 8) !== rate * frame ||
      dataSize % frame !== 0) throw Error('WAV frame');
  return [1, 2].includes(channels) && [8, 16].includes(bits) &&
    rate >= 8000 && rate <= 48000 && dataSize / frame * channels * 2 <= 1024 * 1024;
}

async function stageAssetFile(file, targetKey) {
  const slot = slotById(targetKey ?? selectedAssetId);
  const slotKey = targetKey ?? activeAssetKey();
  if (!file || assetRemovals.has(slotKey)) return;
  if (file.size < 1) {
    return status(tr('File is empty.', 'الملف فارغ.'), true);
  }
  if (slot.type === 'audio' && file.size > STUDIO_WAV_BYTES) {
    return status(tr('Android accepts WAV files up to 2 MB.', 'يدعم أندرويد ملفات WAV حتى ٢ ميغابايت.'), true);
  }
  if (file.size > STUDIO_ASSET_BYTES) {
    return status(tr('File exceeds 4 MiB limit.', 'الملف يتجاوز حد ٤ ميبيبايت.'), true);
  }
  const ext = (file.name.split('.').pop() || '').toLowerCase();
  const validExt = slot.type === 'audio' ? ['wav'] : ['png', 'webp', 'jpg', 'jpeg'];
  if (!validExt.includes(ext)) {
    return status(tr(`Expected ${validExt.join('/')} file.`, `المطلوب ملف ${validExt.join('/')}`), true);
  }
  const ticket = Symbol();
  pendingReads.set(slotKey, ticket);
  $('asset-publish').disabled = true;
  try {
    const buf = await file.arrayBuffer();
    const sha256 = bytesToHex(await crypto.subtle.digest('SHA-256', buf));
    const base64 = arrayBufferToBase64(buf);
    const mime = ext === 'wav' ? 'audio/wav' : 'image/' + (ext === 'jpg' ? 'jpeg' : ext);
    const dataUrl = `data:${mime};base64,${base64}`;
    let ratio = 0, probe, bundleAudio;
    if (ext === 'wav') {
      bundleAudio = checkBundleWav(buf);
    } else {
      probe = new Image();
      probe.src = dataUrl;
      await probe.decode();
      if (!probe.naturalWidth || !probe.naturalHeight) throw Error('image');
      ratio = probe.naturalWidth / probe.naturalHeight;
    }
    if (pendingReads.get(slotKey) !== ticket) return;
    if ((slot.cat === 'props' || slot.cat === 'maps') && typeof studioImgCache !== 'undefined') {
      studioImgCache.set(slotKey, {url: dataUrl, img: probe});
    }
    if ((isActorSlot(slot) || slot.cat === 'vfx') && ratio >= 2.5) {
      const entry = ensureAssetEntry(slotKey);
      if (!entry.spriteSheet) {
        const cols = Math.max(2, Math.min(12, Math.round(ratio)));
        entry.spriteSheet = {columns: cols, rows: 1, frameCount: cols, fps: 10, loop: true};
        assetManifest.assets[slotKey] = entry;
      }
    }
    pendingUploads.set(slotKey, {file, dataUrl, base64, sha256, bytes: file.size, ext, bundleAudio});
    animFrame = 0;
    status(tr(`Staged ${slotKey} (${(file.size / 1024).toFixed(1)} KB).`, `تم تجهيز ${slotKey}.`));
    return true;
  } catch {
    if (pendingReads.get(slotKey) === ticket) {
      status(tr('Cannot read this file. Check the media format.', 'تعذّرت قراءة الملف. تحقق من نوع الوسائط.'), true);
    }
  } finally {
    if (pendingReads.get(slotKey) === ticket) {
      pendingReads.delete(slotKey);
      refreshAfterMediaChange();
    }
  }
}

function studioDocument(kind) {
  if (kind === 'catalog') return catalogData;
  if (kind === 'locale') return localeData;
  if (kind === 'engine' && typeof engineData !== 'undefined') return engineData;
  return assetManifest;
}

let studioNotice = {text: '', error: false};

function studioMessage(text, error = false) {
  studioNotice = {text, error};
  status(text, error);
}

const studioDefaults = {
  assets: structuredClone(assetManifest),
  catalog: DEFAULT_CATALOG,
  locale: emptyLocale
};

function hasStudioEdits() {
  return Object.keys(STUDIO_PATHS).some(studioDocumentDirty);
}

function studioDocumentDirty(kind) {
  if (kind === 'assets' && pendingUploads.size) return true;
  const base = studioBases.get(kind)?.data ??
    (kind === 'engine' && typeof DEFAULT_ENGINE_DATA !== 'undefined' ? DEFAULT_ENGINE_DATA : studioDefaults[kind]);
  if (kind === 'assets') {
    // Undo puts a key back at the end of the object. Key order is not an edit.
    const entries = assetManifest.assets;
    return categoriesChanged() || Object.keys(entries).length !== Object.keys(base.assets).length ||
      Object.keys(entries).some(key => JSON.stringify(entries[key]) !== JSON.stringify(base.assets[key]));
  }
  return JSON.stringify(studioDocument(kind)) !== JSON.stringify(base);
}

// IndexedDB can hold staged media larger than the map draft storage quota.
// Each tab writes only its own keys. Recovery always creates a private copy.
const studioTabId = crypto.randomUUID?.() ?? Math.random().toString(36).slice(2);
let recoveryKeys = [];
let draftDatabase;
const draftTimers = new Map();
const savedDrafts = new Set();
const storageFailures = new Set();

function recoveryPrefix(kind) {
  return (gitEnabled ? 'Taedj/Shadow-Gates:main' : location.pathname) + ':' + kind + ':';
}

async function studioStorage(operation, key, record) {
  if (!draftDatabase) {
    draftDatabase = new Promise((resolve, reject) => {
      const request = window.indexedDB.open('shadow-gates-studio-v1', 1);
      request.onupgradeneeded = () => request.result.createObjectStore('drafts');
      request.onerror = () => reject(request.error);
      request.onsuccess = () => resolve(request.result);
    });
  }
  const database = await draftDatabase;
  return new Promise((resolve, reject) => {
    const write = operation === 'put' || operation === 'delete';
    const transaction = database.transaction('drafts', write ? 'readwrite' : 'readonly');
    const store = transaction.objectStore('drafts');
    const request = operation === 'put' ? store.put(record, key)
      : operation === 'getAllKeys' ? store.getAllKeys() : store[operation](key);
    transaction.oncomplete = () => resolve(request.result);
    transaction.onabort = () => reject(transaction.error);
  });
}

function showRecoveryOptions(kind) {
  const list = $('studio-recovery-list');
  const prefix = recoveryPrefix(kind);
  const keys = recoveryKeys.filter(key => key.startsWith(prefix) && !key.endsWith(studioTabId));
  $('studio-recovery').hidden = !keys.length;
  if (!keys.length || list.dataset.keys === keys.join(',')) return;
  list.dataset.keys = keys.join(',');
  list.replaceChildren();
  for (const key of keys) {
    const started = Number(key.slice(prefix.length).split('-')[0]);
    list.add(new Option(new Date(started).toLocaleString(), key));
  }
}

const draftStarted = Date.now();
function ownedDraftKey(kind) {
  return recoveryPrefix(kind) + draftStarted + '-' + studioTabId;
}

async function saveStudioCopy(kind) {
  const base = studioBases.get(kind);
  if (!base || (kind === 'assets' && pendingReads.size)) return;
  const key = ownedDraftKey(kind);
  try {
    if (!studioDocumentDirty(kind)) {
      await studioStorage('delete', key);
      savedDrafts.delete(kind);
    } else {
      const record = {kind, sha: base.sha, base: base.data, data: studioDocument(kind)};
      if (kind === 'assets') {
        record.uploads = [...pendingUploads];
        record.removals = [...assetRemovals];
        record.media = Object.values(base.data.assets)
          .filter(entry => entry.file).map(entry => [entry.file, base.files.get(entry.file)]);
      }
      await studioStorage('put', key, record);
      savedDrafts.add(kind);
    }
    storageFailures.delete(kind);
  } catch {
    storageFailures.add(kind);
    draftDatabase = null;
  }
  $('studio-storage-warning').hidden = !storageFailures.size;
}

function queueStudioSave(kind) {
  if (!studioBases.has(kind)) return;
  if (!window.indexedDB) {
    $('studio-storage-warning').hidden = false;
    return;
  }
  clearTimeout(draftTimers.get(kind));
  draftTimers.set(kind, setTimeout(() => {
    draftTimers.delete(kind);
    saveStudioCopy(kind);
  }, 250));
}

async function restoreStudioCopy() {
  const key = $('studio-recovery-list').value;
  const kind = Object.keys(STUDIO_PATHS).find(doc => key?.startsWith(recoveryPrefix(doc)));
  if (!kind || !recoveryKeys.includes(key) || key === ownedDraftKey(kind)) return;
  const base = studioBases.get(kind);
  const canRestore = () => base && studioBases.get(kind) === base && !studioPublishing &&
    !studioDocumentDirty(kind) && (kind !== 'assets' || !pendingReads.size);
  const busy = () => studioMessage(tr('Keep current edits open and restore in a clean tab.',
    'احتفظ بالتعديلات الحالية واستعد النسخة في صفحة جديدة.'), true);
  if (!canRestore()) return busy();
  try {
    const copy = await studioStorage('get', key);
    if (copy?.kind !== kind || !copy.data || !copy.base) throw Error();
    const apply = data => {
      if (!canRestore()) return busy();
      if (kind === 'assets') {
        pendingUploads.clear();
        assetRemovals.clear();
        for (const [id, upload] of copy.uploads) pendingUploads.set(id, upload);
        for (const [id, removal] of copy.removals) assetRemovals.set(id, removal);
        if (typeof studioImgCache !== 'undefined') studioImgCache.clear();
      }
      setStudioDocument(kind, data);
      queueStudioSave(kind);
      refreshStudio();
      studioMessage(tr('Restored a local copy. Review it before publishing.',
        'تمت استعادة نسخة محلية. راجعها قبل النشر.'));
    };
    if (kind === 'assets') {
      if (copy.sha !== base.sha || copy.media.some(([path, sha]) => base.files.get(path) !== sha)) {
        return studioMessage(tr('Asset sources changed. Re-stage media against the current manifest.',
          'تغيرت الأصول. أعد تجهيز الملفات وفق قائمة الأصول الحالية.'), true);
      }
      const uploads = [...copy.uploads, ...copy.removals.map(([id, item]) => [id, item.upload])];
      for (const [, upload] of uploads) {
        if (!upload) continue;
        const bytes = Uint8Array.from(atob(upload.base64), char => char.charCodeAt(0));
        if (bytes.length !== upload.bytes || bytes.length > STUDIO_ASSET_BYTES ||
            bytesToHex(await crypto.subtle.digest('SHA-256', bytes)) !== upload.sha256) throw Error();
      }
    } else if (copy.sha !== base.sha) {
      if (!canRestore()) return busy();
      return openMergeDialog(copy.base, copy.data, base.data, apply);
    }
    apply(copy.data);
  } catch {
    studioMessage(tr('Unable to read this draft. Your current work is intact.',
      'تعذرت قراءة المسودة. عملك الحالي محفوظ.'), true);
  }
}

function gitSha(value) {
  if (typeof value !== 'string' || !/^[a-f0-9]{40}$/.test(value)) {
    throw Error(tr('Invalid GitHub response.', 'رد غير صالح من GitHub.'));
  }
  return value;
}

async function studioGit(path, method = 'GET', body) {
  const headers = {Accept: 'application/vnd.github+json'};
  if (githubToken) headers.Authorization = 'Bearer ' + githubToken;
  if (body) {
    if (!githubToken) throw Error(tr('Reconnect to GitHub.', 'أعد الاتصال بـ GitHub.'));
    headers['Content-Type'] = 'application/json';
  }
  const res = await fetch(STUDIO_GIT_API + path, {
    method, headers, body: body && JSON.stringify(body),
    credentials: 'omit', redirect: 'error', cache: 'no-store',
    signal: AbortSignal.timeout(30000)
  });
  if (!res.ok) {
    if (res.status === 401 || res.status === 403) {
      githubToken = '';
      updateGitControls();
    }
    if (method === 'PATCH' && (res.status === 409 || res.status === 422)) throw studioConflict();
    throw Error('GitHub HTTP ' + res.status);
  }
  return res.json();
}

// Read by blob ID from one immutable tree. A truncated listing cannot prove absence.
async function readStudioTree(ref) {
  const tree = await studioGit('trees/' + ref + '?recursive=1');
  if (tree.truncated !== false || !Array.isArray(tree.tree)) {
    throw Error(tr('Incomplete GitHub tree.', 'قائمة ملفات GitHub غير مكتملة.'));
  }
  const files = new Map();
  let devSha = null;
  for (const item of tree.tree) {
    if (item.type === 'blob' && item.path === 'channels/dev.json') devSha = gitSha(item.sha);
    if (item.type === 'blob' && item.path.startsWith('content/')) {
      files.set(item.path, gitSha(item.sha));
    }
  }
  return {sha: gitSha(tree.sha), files, devSha};
}

async function readStudioJson(sha) {
  const blob = await studioGit('blobs/' + sha);
  if (blob.sha !== sha || blob.encoding !== 'base64' ||
      !Number.isInteger(blob.size) || blob.size < 1 || blob.size > STUDIO_MAX_BYTES) {
    throw Error(tr('Invalid content blob.', 'ملف المحتوى غير صالح.'));
  }
  const bytes = Uint8Array.from(atob(blob.content), c => c.charCodeAt(0));
  if (bytes.length !== blob.size) throw Error(tr('Incomplete download.', 'التنزيل غير مكتمل.'));
  return JSON.parse(new TextDecoder('utf-8', {fatal: true}).decode(bytes));
}

async function readStudioDocument(kind, sha) {
  const data = await readStudioJson(sha);
  const isRecord = value => value && typeof value === 'object' && !Array.isArray(value);
  if (kind === 'engine' && isRecord(data)) {
    // The Android schema allows sparse overrides. Empty sections keep compiled
    // defaults intact when editing a file created outside the Builder.
    for (const key of ['prefabs', 'skills', 'waves', 'systemMessages', 'quests']) {
      if (!Object.hasOwn(data, key)) data[key] = Array.isArray(DEFAULT_ENGINE_DATA[key]) ? [] : {};
    }
  }
  const invalidShape = (kind === 'assets' && !isRecord(data?.assets)) ||
    (kind === 'locale' && (!isRecord(data?.strings) || Object.values(data.strings).some(pair =>
      !isRecord(pair) || ['ar', 'en'].some(lang => pair[lang] != null && typeof pair[lang] !== 'string')))) ||
    (kind === 'engine' && (!isRecord(data?.prefabs) || !isRecord(data?.skills) ||
      (data.camps != null && (!isRecord(data.camps) || Object.values(data.camps).some(c => !isRecord(c)))) ||
      !isRecord(data?.waves) || !Array.isArray(data?.systemMessages) || !Array.isArray(data?.quests)));
  if (data?.schemaVersion !== 1 || !Number.isInteger(data.revision) ||
      data.revision < 1 || data.revision > 2147483647 ||
      invalidShape) {
    throw Error(tr('Unsupported content version.', 'إصدار محتوى غير مدعوم.'));
  }
  if (kind === 'assets') {
    const categories = data.builderCategories ?? [];
    const previews = data.builderPreviews ?? {};
    if (!Array.isArray(categories) || categories.some(c => !isRecord(c) || typeof c.name !== 'string' ||
        typeof c.id !== 'string' || !c.id || c.id === 'all' || assetTypes.has(c.id)) ||
        new Set(categories.map(c => c.id)).size !== categories.length || !isRecord(previews) ||
        Object.keys(previews).some(key => !isLibraryKey(key) || !isRecord(previews[key]) ||
          Object.hasOwn(data.assets, key))) {
      throw Error(tr('Invalid asset library.', 'مكتبة الأصول غير صالحة.'));
    }
    Object.assign(data.assets, previews);
    delete data.builderPreviews;
  }
  return data;
}

async function loadStudioDocuments() {
  const panels = [
    $('assets-tree'), $('assets-panel'), $('assets-inspector'),
    $('catalogs-tree'), $('catalogs-panel'), $('engine-tree'),
    $('prefabs-panel'), $('waves-panel'), $('quests-panel')
  ];
  for (const panel of panels) panel.inert = true;
  try {
    const {files} = await readStudioTree('main');
    const results = await Promise.allSettled(Object.entries(STUDIO_PATHS).map(async ([kind, path]) => {
      const sha = files.get(path) ?? null;
      const data = sha ? await readStudioDocument(kind, sha) : studioDocument(kind);
      studioBases.set(kind, {sha, files, data: structuredClone(data)});
      setStudioDocument(kind, data);
    }));
    if (mode === 'assets') renderAssetsStudio();
    if (mode === 'catalogs') renderCatalogsStudio();
    if (typeof isEngineMode === 'function' && isEngineMode()) refreshEngineStudio();
    if (typeof studioImgCache !== 'undefined') studioImgCache.clear();
    if (typeof draw === 'function') draw();
    for (const result of results) {
      if (result.status === 'rejected') throw result.reason;
    }
  } catch (err) {
    studioMessage(tr('Some files could not load. Export edits before refreshing. ',
      'تعذّر تحميل بعض الملفات. صدّر التعديلات قبل تحديث الصفحة. ') + err.message, true);
  } finally {
    if (window.indexedDB) {
      try {
        recoveryKeys = (await studioStorage('getAllKeys')).reverse();
      } catch {
        $('studio-storage-warning').hidden = false;
      }
    }
    for (const panel of panels) panel.inert = false;
    refreshWorkspaceActions();
  }
}

function isLibraryKey(key) {
  const [prefix, type] = key.split('.');
  return prefix === 'library' && assetTypes.has(type);
}

// Keep unbound library files in the same versioned document, outside the
// Android download list. In particular, the game only accepts six WAV cues.
function manifestForDelivery(draft) {
  validateAssetDraft(draft);
  const data = {...draft, assets: {}};
  for (const [key, entry] of Object.entries(draft.assets)) {
    if (isLibraryKey(key)) {
      data.builderPreviews ??= {};
      data.builderPreviews[key] = entry;
    } else {
      data.assets[key] = entry;
    }
  }
  return data;
}

function validateAssetDraft(data) {
  const fail = key => { throw Error(tr('Check asset settings for ', 'تحقق من إعدادات الأصل ') + key); };
  if (Object.keys(data.assets).length > 256) fail('manifest.json');
  for (const [key, entry] of Object.entries(data.assets)) {
    if (!/^[a-z][a-z0-9_]*(\.[a-z0-9_]+){1,5}$/.test(key) ||
        !entry.file || !Number.isInteger(entry.bytes) || entry.bytes < 1 ||
        entry.bytes > (key.startsWith('sfx.') || key.startsWith('library.audio.') ? STUDIO_WAV_BYTES : STUDIO_ASSET_BYTES)) fail(key);
    for (const [field, low, high] of [['anchorX', 0, 1], ['anchorY', 0, 1], ['scale', 0.1, 4]]) {
      const value = entry[field];
      if (value != null && (!Number.isFinite(value) || value < low || value > high)) fail(key + '.' + field);
    }
    if (!entry.spriteSheet) continue;
    const {columns = 1, rows = 1, frameCount = columns * rows, stateFrames = {}, stateConfig = {}} = entry.spriteSheet;
    if (![columns, rows, frameCount].every(Number.isInteger) ||
        columns < 1 || columns > 64 || rows < 1 || rows > 64 ||
        frameCount < 1 || frameCount > columns * rows) fail(key + '.spriteSheet');
    for (const [state, indices] of Object.entries(stateFrames)) {
      if (!/^[a-z_]{2,24}$/.test(state) || !Array.isArray(indices) ||
          indices.some(i => !Number.isInteger(i) || i < 0 || i >= columns * rows)) fail(key + '.' + state);
    }
    for (const {fps = 10, loop = true} of [entry.spriteSheet, ...Object.values(stateConfig)]) {
      if (!Number.isFinite(fps) || fps < 1 || fps > 60 || typeof loop !== 'boolean') fail(key + '.fps');
    }
  }
}

function assignStagedMedia(entry, key, pending) {
  entry.file = 'content/assets/files/' + key + '.' + pending.sha256 + '.' + pending.ext;
  entry.sha256 = pending.sha256;
  entry.bytes = pending.bytes;
}

function exportAssetManifest() {
  const draft = structuredClone(assetManifest);
  for (const [key, upload] of pendingUploads) {
    draft.assets[key] ??= structuredClone(ensureAssetEntry(key));
    assignStagedMedia(draft.assets[key], key, upload);
  }
  try {
    const manifest = manifestForDelivery(draft);
    if (new TextEncoder().encode(JSON.stringify(manifest, null, 2) + '\n').length > STUDIO_MAX_BYTES) {
      throw Error(tr('Manifest exceeds 128 KiB.', 'تجاوز ملف الأصول ١٢٨ كيبيبايت.'));
    }
    downloadJson('manifest.json', manifest);
  } catch (error) {
    status(error.message, true);
  }
}

function assetCandidate(base, slotKey, pending, draft) {
  // Publish only this slot and the strips superseded by its master sheet.
  const data = structuredClone(base.data);
  if (draft.removal) {
    delete data.assets[slotKey];
    return data;
  }
  if (draft.categories) {
    const removed = (data.builderCategories ?? []).filter(old => !draft.categories.some(c => c.id === old.id));
    data.builderCategories = draft.categories;
    for (const asset of Object.values(data.assets)) {
      if (removed.some(category => category.id === asset.builderCategory)) delete asset.builderCategory;
    }
  }
  if (!slotKey) return data;
  const {entry, retiredStrips} = draft;
  if (pending) {
    if (!/^[a-z][a-z0-9_]*(\.[a-z0-9_]+){1,5}$/.test(slotKey) ||
        !/^[a-f0-9]{64}$/.test(pending.sha256) ||
        !/^(png|webp|jpe?g|wav)$/.test(pending.ext) ||
        !Number.isInteger(pending.bytes) || pending.bytes < 1 || pending.bytes > STUDIO_ASSET_BYTES) {
      throw Error(tr('Invalid staged file.', 'الملف المجهّز غير صالح.'));
    }
    assignStagedMedia(entry, slotKey, pending);
  }
  if (!entry.file || !entry.bytes) {
    throw Error(tr('Stage a file first.', 'اختر ملفًا أولًا.'));
  }
  entry.updatedAt = new Date().toISOString();
  data.assets[slotKey] = entry;
  for (const strip of retiredStrips) delete data.assets[strip];
  return data;
}

function acceptStudioCommit(kind, attempt) {
  const {data, files, sha, slotKey, pending} = attempt;
  studioBases.set(kind, {data, files, sha});
  queueStudioSave(kind);
  const draft = studioDocument(kind);
  draft.revision = data.revision;
  if (kind === 'assets' && slotKey && !attempt.removal) {
    const entry = data.assets[slotKey];
    // Keep edits made during upload, including a newly staged replacement.
    const removed = assetRemovals.get(slotKey);
    const local = removed?.entry ?? draft.assets[slotKey] ?? structuredClone(entry);
    if (removed) removed.entry = local;
    else draft.assets[slotKey] = local;
    local.file = entry.file;
    local.bytes = entry.bytes;
    if (entry.sha256) local.sha256 = entry.sha256;
    local.updatedAt = entry.updatedAt;
    if (pendingUploads.get(slotKey) === pending) pendingUploads.delete(slotKey);
    if (removed && removed.upload === pending) delete removed.upload;
  }
  if (kind === 'assets') {
    if (attempt.removal && assetRemovals.get(slotKey) === attempt.removal) assetRemovals.delete(slotKey);
    if (typeof studioImgCache !== 'undefined') studioImgCache.delete(slotKey);
    if (typeof draw === 'function') draw();
    if (mode === 'assets') renderAssetsStudio();
  }
  const more = hasStudioEdits()
    ? tr(' More edits remain in this tab.', ' توجد تعديلات أخرى في هذه الصفحة.') : '';
  studioMessage(STUDIO_PATHS[kind].split('/').pop() + ' · ' +
    tr('Published revision ', 'تم نشر الإصدار ') + data.revision + '.' + more);
  refreshWorkspaceActions();
}

async function stageBlob(path, content, encoding) {
  const blob = await studioGit('blobs', 'POST', {content, encoding});
  return {path, type: 'blob', mode: '100644', sha: gitSha(blob.sha)};
}

function studioConflict() {
  const error = Error(tr(
    'GitHub changed. Your draft is here. Export it, then reopen and compare.',
    'تغيّر المحتوى في GitHub. مسودتك محفوظة هنا. صدّرها ثم افتح الصفحة وقارن التغييرات.'
  ));
  error.name = 'StudioConflict';
  return error;
}

function setStudioDocument(kind, data) {
  if (kind === 'assets') assetManifest = data;
  if (kind === 'locale') {
    localeData = data;
    if (typeof maps !== 'undefined') {
      refreshMapNames();
      if (mode === 'scene' || mode === 'gameplay') renderDoorLinker();
    }
  }
  if (kind === 'catalog') catalogData = data;
  if (kind === 'engine' && typeof engineData !== 'undefined') engineData = data;
}

async function offerStudioMerge(kind, base) {
  // Media bytes require side-by-side review and explicit re-staging.
  if (kind === 'assets' || typeof openMergeDialog !== 'function') return;
  const {files} = await readStudioTree('main');
  const sha = files.get(STUDIO_PATHS[kind]);
  if (!sha || sha === base.sha) return;
  const remote = await readStudioDocument(kind, sha);
  const local = structuredClone(studioDocument(kind));
  openMergeDialog(base.data, local, remote, merged => {
    if (studioPublishing || studioBases.get(kind) !== base ||
        JSON.stringify(studioDocument(kind)) !== JSON.stringify(local)) {
      studioMessage(tr('Draft changed. Retry to review the current draft.',
        'تغيّرت المسودة. أعد المحاولة لمراجعة المسودة الحالية.'), true);
      return;
    }
    studioBases.set(kind, {sha, files, data: remote});
    setStudioDocument(kind, merged);
    queueStudioSave(kind);
    if (mode === 'catalogs') renderCatalogsStudio();
    if (typeof isEngineMode === 'function' && isEngineMode()) refreshEngineStudio();
    studioMessage(tr('Merged draft ready. Click Publish to commit.',
      'المسودة المدمجة جاهزة. اضغط نشر لحفظها.'));
  });
}

const lootRarities = ['common', 'uncommon', 'rare', 'epic', 'legendary', 'mythic'];
const forgeSlots = {weapon: 'سلاح', armor: 'درع', cloak: 'عباءة', relic: 'أثر', ring: 'خاتم', amulet: 'تميمة'};

const designTitles = {
  classDesigns: ['Classes', 'الفئات'], gearSets: ['Equipment sets', 'مجموعات العتاد'],
  gearDesigns: ['Forge items', 'عناصر الحدادة']
};
const classBases = {assassin: 'قاتل', battlemage: 'ساحر قتال', monarch: 'ملك'};
const craftedRarities = {epic: 'ملحمي', legendary: 'أسطوري', mythic: 'خرافي'};

function validateDesigns(data, fail) {
  for (const section of Object.keys(designTitles)) {
    const rows = data[section] ?? {};
    if (typeof rows !== 'object' || Array.isArray(rows) || Object.keys(rows).length > 32) fail(section);
    for (const [id, row] of Object.entries(rows)) {
      const check = (field, min, max) => {
        const value = row[field] ?? min;
        if (!Number.isInteger(value) || value < min || value > max) fail(id + '.' + field);
      };
      if (!/^[a-z][a-z0-9_]{0,39}$/.test(id) || id === 'constructor' ||
          ['en', 'ar'].some(k => typeof row?.[k] !== 'string' || !row[k].trim() || row[k].length > 32)) fail(id);
      if (section === 'classDesigns') {
        if (!Object.hasOwn(classBases, row.base)) fail(id);
        check('unlockLevel', 10, 200);
        check('attackPct', 0, 100);
      } else if (section === 'gearSets') {
        check('pieces', 2, 6);
        check('defensePct', 0, 100);
      } else if (!Object.hasOwn(forgeSlots, row.slot) || !Object.hasOwn(craftedRarities, row.rarity) ||
          (row.setId != null && !Object.hasOwn(data.gearSets ?? {}, row.setId))) fail(id);
    }
  }
}

function renderDesigns() {
  const pane = $('cat-pane-designs');
  pane.replaceChildren();
  const defaults = {
    classDesigns: {base: 'assassin', unlockLevel: 10, attackPct: 0},
    gearSets: {pieces: 2, defensePct: 0},
    gearDesigns: {rarity: 'epic', slot: 'weapon'}
  };
  const hints = {
    classDesigns: ['Inherit abilities and class limits. Set the unlock level and attack bonus.',
      'ترث الفئة القدرات والحدود. حدّد مستوى الفتح ومكافأة الهجوم.'],
    gearSets: ['Equip different slots from the same set to gain defense.',
      'جهّز خانات مختلفة من المجموعة نفسها لرفع الدفاع.'],
    gearDesigns: ['Choose this item under Craft. Price and quality follow the rarity recipe.',
      'اختر العنصر عند التصنيع. تحدد وصفة الندرة السعر والجودة.']
  };
  function commit() {
    queueStudioSave('catalog');
    renderDesigns();
  }
  const setPreviews = [];
  for (const [section, title] of Object.entries(designTitles)) {
    const rows = catalogData[section] ?? {};
    function add(source) {
      const id = 'def_' + crypto.randomUUID().replaceAll('-', '');
      catalogData[section] ??= {};
      catalogData[section][id] = structuredClone(source);
      commit();
    }
    const header = document.createElement('div');
    header.innerHTML = '<h2>' + tr(...title) + ' · 16+</h2><p>' + tr(...hints[section]) + '</p>';
    const create = document.createElement('button');
    create.textContent = tr('+ Add', '+ إضافة');
    create.disabled = Object.keys(rows).length >= 32;
    create.onclick = () => add({...defaults[section], en: '', ar: ''});
    header.append(create);
    pane.append(header);
    for (const [id, row] of Object.entries(rows)) {
      const card = document.createElement('div');
      card.className = 'eng-card';
      const field = (key, label, options, min, max) => {
        const selected = row[key] ?? defaults[section][key] ?? '';
        const input = options
          ? '<select data-key="' + key + '">' + Object.entries(options).map(([value, text]) =>
              '<option value="' + htmlText(value) + '"' + (value === selected ? ' selected' : '') + '>' +
              htmlText(key === 'setId' ? text : tr(value, text)) + '</option>').join('') + '</select>'
          : '<input data-key="' + key + '" value="' + htmlText(selected) + '" ' +
            (min == null ? 'maxlength="32" dir="auto"' : 'type="number" min="' + min + '" max="' + max + '"') + '>';
        return '<label>' + label + input + '</label>';
      };
      let fields = field('en', 'English') + field('ar', 'العربية');
      if (section === 'classDesigns') {
        fields += field('base', tr('Base', 'الأساس'), classBases) +
          field('unlockLevel', tr('Level', 'المستوى'), null, 10, 200) +
          field('attackPct', tr('Attack %', 'الهجوم ٪'), null, 0, 100);
      } else if (section === 'gearSets') {
        fields += field('pieces', tr('Pieces', 'القطع'), null, 2, 6) +
          field('defensePct', tr('Defense %', 'الدفاع ٪'), null, 0, 100);
      } else {
        const sets = {'': tr('No set', 'بدون مجموعة')};
        for (const [key, set] of Object.entries(catalogData.gearSets ?? {})) sets[key] = (arabic ? set.ar : set.en) || key;
        fields += field('rarity', tr('Rarity', 'الندرة'), craftedRarities) +
          field('slot', tr('Slot', 'الخانة'), forgeSlots) + field('setId', tr('Set', 'المجموعة'), sets);
      }
      card.innerHTML = '<code>' + htmlText(id) + '</code><div class="eng-grid">' + fields + '</div>';
      const preview = document.createElement('output');
      const refresh = () => {
        const name = arabic ? row.ar : row.en;
        let details;
        if (section === 'classDesigns') details = tr(row.base, classBases[row.base]) + ' · ' +
          tr('Level ', 'المستوى ') + (row.unlockLevel ?? 10) + ' · +' + (row.attackPct ?? 0) + '%';
        else if (section === 'gearSets') {
          const slots = new Set(Object.values(catalogData.gearDesigns ?? {}).filter(g => g.setId === id).map(g => g.slot));
          details = slots.size + '/' + (row.pieces ?? 2) + tr(' slots', ' خانات') + ' · +' + (row.defensePct ?? 0) + '%';
        } else details = tr(row.rarity, craftedRarities[row.rarity]) + ' · ' + tr(row.slot, forgeSlots[row.slot]);
        preview.textContent = [name, details].join(' · ');
      };
      refresh();
      card.oninput = e => {
        const input = e.target;
        const key = input.dataset.key;
        if (!key) return;
        if (key === 'setId' && !input.value) delete row.setId;
        else row[key] = input.type === 'number' ? Number(input.value) : input.value;
        refresh();
      };
      const copy = document.createElement('button');
      copy.textContent = tr('Duplicate', 'نسخ');
      copy.disabled = create.disabled;
      copy.onclick = () => add(row);
      const remove = document.createElement('button');
      remove.textContent = tr('Delete', 'حذف');
      if (section === 'gearSets') {
        const update = () => {
          refresh();
          remove.disabled = Object.values(catalogData.gearDesigns ?? {}).some(g => g.setId === id);
        };
        setPreviews.push(update);
        update();
      }
      card.onchange = e => {
        if (section === 'gearDesigns') setPreviews.forEach(update => update());
        if (section !== 'gearSets' || !['en', 'ar'].includes(e.target.dataset.key)) return;
        for (const option of pane.querySelectorAll('select[data-key="setId"] option')) {
          if (option.value === id) option.textContent = (arabic ? row.ar : row.en) || id;
        }
      };
      remove.onclick = () => {
        delete rows[id];
        commit();
      };
      card.append(preview, copy, remove);
      pane.append(card);
    }
  }
}

function validateCatalogDraft(data) {
  const fail = path => { throw Error(tr('Check the value for ', 'تحقق من قيمة ') + path); };
  if (data.keyPackCost != null && (!Number.isInteger(data.keyPackCost) ||
      data.keyPackCost < 1 || data.keyPackCost > 1000000)) fail('keyPackCost');
  validateDesigns(data, fail);
  const limits = {
    gates: {unlockLevel: [0, 200, true], prevClears: [0, 1000, true], waves: [1, 20, true]},
    enemies: {baseHp: [1, 1e7], baseDmg: [0, 1e6], speed: [0.1, 25]},
    forge: {gold: [0, 1e8, true], shards: [0, 1e6, true], qualityPct: [80, 120, true]},
    skills: {maxRank: [1, 50, true], perRankPct: [0, 200]},
  };
  for (const [section, fields] of Object.entries(limits)) {
    for (const [id, row] of Object.entries(data[section] ?? {})) {
      if (section === 'gates' && !Object.hasOwn(DEFAULT_CATALOG.gates, id)) continue;
      if (section === 'forge' && !lootRarities.includes(id)) continue;
      if (section === 'forge' && row?.slot != null && !Object.hasOwn(forgeSlots, row.slot)) fail(id + '.slot');
      if (section === 'skills') {
        const order = Object.keys(DEFAULT_CATALOG.skills);
        const caps = row?.classCaps ?? {};
        if (typeof caps !== 'object' || Array.isArray(caps)) fail(id + '.classCaps');
        if (row?.requiresNode != null && (order.indexOf(row.requiresNode) < 0 ||
            order.indexOf(row.requiresNode) >= order.indexOf(id))) fail(id + '.requiresNode');
        for (const [hunter, limit] of Object.entries(caps)) {
          if (!order.includes(id) || !['novice', 'assassin', 'battlemage', 'monarch'].includes(hunter) ||
              !Number.isInteger(limit) || limit < 1 || limit > 50) fail(id + '.classCaps.' + hunter);
        }
      }
      for (const [field, [min, max, integer]] of Object.entries(fields)) {
        const value = row?.[field];
        if (value == null) continue;
        if (!Number.isFinite(value) || value < min || value > max ||
            (integer && !Number.isInteger(value))) fail(section + '.' + id + '.' + field);
      }
    }
  }
  if (Object.hasOwn(data, 'dropOdds') && (!data.dropOdds ||
      typeof data.dropOdds !== 'object' || Array.isArray(data.dropOdds))) fail('dropOdds');
  for (const [rank, row] of Object.entries(data.dropOdds ?? {})) {
    if (!Object.hasOwn(DEFAULT_CATALOG.gates, rank)) continue;
    let sum = 0;
    for (const rarity of lootRarities) {
      const value = row?.[rarity];
      if (!Number.isFinite(value) || value < 0 || value > 100) fail('dropOdds.' + rank + '.' + rarity);
      sum += value;
    }
    if (Math.abs(sum - 100) > 0.05) {
      throw Error(tr('Loot odds must total 100% for gate ', 'يجب أن تساوي نسب الغنائم 100٪ للبوابة ') +
        rank + ' (' + sum.toFixed(2) + '%).');
    }
  }
}

async function commitStudioDocument(kind, base, action = {}) {
  const path = STUDIO_PATHS[kind];
  const slotKey = kind === 'assets' && !action.categories ? (action.remove ?? activeAssetKey()) : null;
  const pending = pendingUploads.get(slotKey);
  let draft;
  if (kind === 'assets') {
    draft = {categories: categoriesChanged() ? structuredClone(assetManifest.builderCategories) : null};
    if (action.remove) {
      draft.removal = assetRemovals.get(slotKey);
      if (!draft.removal || !base.data.assets[slotKey]) return;
    } else if (slotKey) {
      if (assetRemovals.has(slotKey) || pendingReads.has(slotKey)) return;
      draft.entry = structuredClone(ensureAssetEntry(slotKey));
      draft.retiredStrips = Object.keys(draft.entry.spriteSheet?.stateFrames ?? {})
        .map(state => slotKey + '.' + state)
        .filter(strip => !hasAssetDraft(strip) && !assetRemovals.has(strip));
    }
  } else draft = structuredClone(studioDocument(kind));

  const ref = await studioGit('ref/heads/main');
  const parent = gitSha(ref.object?.sha);
  const head = await studioGit('commits/' + parent);
  const current = await readStudioTree(gitSha(head.tree?.sha));
  const remoteSha = current.files.get(path) ?? null;
  // A timeout can happen after GitHub advanced main. Confirm the exact writes
  // before retrying so a lost response never creates a second revision.
  if (base.attempt && base.attempt.changes.every(file => current.files.get(file.path) === file.sha)) {
    acceptStudioCommit(kind, base.attempt);
    return;
  }
  if (remoteSha !== base.sha) throw studioConflict();
  if (kind === 'assets') {
    // Legacy media paths can be overwritten without touching the manifest.
    for (const {file} of Object.values(base.data.assets)) {
      if (base.files.get(file) !== current.files.get(file)) throw studioConflict();
    }
  }
  const data = kind === 'assets' ? assetCandidate(base, slotKey, pending, draft) : draft;
  if (slotKey && !draft.removal && !pending && !current.files.has(data.assets[slotKey].file)) {
    throw Error(tr('The media file is missing. Stage a replacement.', 'ملف الوسائط مفقود. اختر ملفًا بديلًا.'));
  }
  data.revision = base.sha ? base.data.revision + 1 : 1;
  if (kind === 'engine') {
    const hasNpc = Object.values(data.prefabs).some(p => p.kind === 'npc' && p.interactive === true);
    const needsWorld = hasNpc || Object.values(data.camps ?? {}).some(c => c.enabled === true) ||
      Object.values(data.waves ?? {}).some(g => g?.entrance != null) ||
      data.systemMessages.some(m => m.eventTrigger === 'map') || data.quests.some(q => q?.enabled === true && q.revealGate != null);
    const worldSha = current.files.get('content/maps/world.json');
    if (needsWorld && !worldSha) {
      throw Error(tr('Publish the referenced map first.', 'انشر الخريطة المرتبطة أولاً.'));
    }
    const published = needsWorld ? await readStudioJson(worldSha) : null;
    validateEngineDraft(data, published?.maps);
  }
  if (kind === 'catalog') validateCatalogDraft(data);
  const json = JSON.stringify(kind === 'assets' ? manifestForDelivery(data) : data, null, 2) + '\n';
  if (data.revision > 2147483647 || new TextEncoder().encode(json).length > STUDIO_MAX_BYTES) {
    throw Error(tr('Content exceeds the revision or size limit.', 'تجاوز المحتوى حد الإصدار أو الحجم.'));
  }
  const manifest = await stageBlob(path, json, 'utf-8');
  const changes = [manifest];
  if (pending) {
    const media = await stageBlob(data.assets[slotKey].file, pending.base64, 'base64');
    const existing = current.files.get(media.path);
    if (existing && existing !== media.sha) throw studioConflict();
    changes.push(media);
  }
  const tree = await studioGit('trees', 'POST', {base_tree: current.sha, tree: changes});
  const commit = await studioGit('commits', 'POST', {
    message: (action.remove ? 'Remove ' : 'Publish ') + (slotKey ?? kind) + ' rev ' + data.revision,
    tree: gitSha(tree.sha), parents: [parent]
  });
  const sha = gitSha(commit.sha);
  for (const file of changes) current.files.set(file.path, file.sha);
  base.attempt = {changes, data, files: current.files, sha: manifest.sha, slotKey, pending, removal: draft.removal};
  // Only this fast-forward makes the staged blobs visible to the Android feed.
  const updated = await studioGit('refs/heads/main', 'PATCH', {sha, force: false});
  if (updated.object?.sha !== sha) throw Error(tr('Unconfirmed commit.', 'لم يتم تأكيد الحفظ.'));
  acceptStudioCommit(kind, base.attempt);
}

async function publishStudio(kind, action = {}) {
  if (!gitEnabled) {
    return status(tr('Open the hosted GitHub Game Builder to publish directly.', 'افتح منشئ اللعبة على GitHub للنشر المباشر.'), true);
  }
  if (studioPublishing || githubBusy) {
    return status(tr('A GitHub operation is in progress.', 'المزامنة مع GitHub قيد التنفيذ.'), true);
  }
  const base = studioBases.get(kind);
  if (!base) {
    return studioMessage(tr('Source unavailable. Export edits before refreshing.',
      'المصدر غير متاح. صدّر التعديلات قبل تحديث الصفحة.'), true);
  }
  if (!githubToken) return requestAccess(false, () => publishStudio(kind, action));
  studioPublishing = true;
  studioMessage(tr('Publishing to GitHub…', 'جارٍ النشر على GitHub…'));
  try {
    await commitStudioDocument(kind, base, action);
  } catch (err) {
    const retry = err.name === 'StudioConflict' ? '' : tr(' Draft kept. Retry to check GitHub.',
      ' بقيت المسودة. أعد المحاولة للتحقق من GitHub.');
    studioMessage(err.message + retry, true);
    if (err.name === 'StudioConflict') {
      try {
        await offerStudioMerge(kind, base);
      } catch (_) {
        // Keep draft untouched if conflict preview fetch fails.
      }
    }
  } finally {
    studioPublishing = false;
  }
}

function downloadJson(filename, obj) {
  const blob = new Blob([JSON.stringify(obj, null, 2) + '\n'], {type: 'application/json'});
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = filename;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1500);
}

function renderCatalogsStudio() {
  refreshWorkspaceActions();
  for (const btn of document.querySelectorAll('[data-cat-tab]')) {
    btn.setAttribute('aria-pressed', btn.dataset.catTab === catalogTab);
  }
  for (const name of ['gates', 'enemies', 'loot', 'designs', 'skills', 'locale']) {
    const pane = $('cat-pane-' + name);
    if (pane) pane.hidden = name !== catalogTab;
  }

  if (catalogTab === 'designs') renderDesigns();
  const gatesBody = $('catalog-gates-body');
  gatesBody.replaceChildren();
  for (const [key, g] of Object.entries(catalogData.gates ?? {})) {
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(g.label)}</strong></td>
      <td><input type="number" min="0" max="200" data-g="${htmlText(key)}" data-f="unlockLevel" value="${htmlText(g.unlockLevel)}"></td>
      <td><input type="number" min="0" max="500" data-g="${htmlText(key)}" data-f="prevClears" value="${htmlText(g.prevClears)}"></td>
      <td><input type="number" min="1" max="15" data-g="${htmlText(key)}" data-f="waves" value="${htmlText(g.waves)}"></td>`;
    gatesBody.append(trEl);
  }
  const enemiesBody = $('catalog-enemies-body');
  enemiesBody.replaceChildren();
  for (const [key, e] of Object.entries(catalogData.enemies ?? {})) {
    const slot = ASSET_SLOTS.find(s => s.id === 'enemy.' + key.toLowerCase());
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(slot ? slotName(slot) : key)}</strong><code>${htmlText(key)}</code></td>
      <td><select data-e="${htmlText(key)}" data-f="type" title="${tr('Metadata only — archetype is compiled in the runtime.', 'للعرض فقط — نوع القتال مدمج في النسخة الحالية.')}">
        ${['swarm', 'tank', 'ranged', 'caster', 'assassin', 'summoner', 'bruiserBoss']
          .map(t => `<option value="${t}" ${e.type === t ? 'selected' : ''}>${t}</option>`).join('')}
      </select></td>
      <td><input type="number" min="1" max="100000" data-e="${htmlText(key)}" data-f="baseHp" value="${htmlText(e.baseHp)}"></td>
      <td><input type="number" min="1" max="10000" data-e="${htmlText(key)}" data-f="baseDmg" value="${htmlText(e.baseDmg)}"></td>
      <td><input type="number" min="0.1" max="12" step="0.05" data-e="${htmlText(key)}" data-f="speed" value="${htmlText(e.speed)}"></td>`;
    enemiesBody.append(trEl);
  }
  const oddsBody = $('catalog-odds-body');
  const oddsMap = catalogData.dropOdds ?? DEFAULT_CATALOG.dropOdds;
  oddsBody.replaceChildren();
  const rarities = lootRarities;
  for (const [key, row] of Object.entries(oddsMap)) {
    const sum = rarities.reduce((acc, r) => acc + Number(row[r] ?? 0), 0);
    const ok = Math.abs(sum - 100) <= 0.05;
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(key.toUpperCase())}</strong></td>` +
      rarities.map(r => `<td><input type="number" min="0" max="100" step="0.01" data-o="${htmlText(key)}" data-r="${r}" value="${htmlText(row[r] ?? 0)}"></td>`).join('') +
      `<td data-valid="${ok}">${sum.toFixed(2)}%</td>`;
    oddsBody.append(trEl);
  }
  const forgeBody = $('catalog-forge-body');
  $('key-pack-cost').value = catalogData.keyPackCost ?? '';
  const forgeMap = {...DEFAULT_CATALOG.forge, ...catalogData.forge};
  forgeBody.replaceChildren();
  for (const [rarity, cost] of Object.entries(forgeMap)) {
    const trEl = document.createElement('tr');
    if (!lootRarities.includes(rarity)) continue;
    const defaults = DEFAULT_CATALOG.forge[rarity] ?? {shards: 12, gold: 120};
    trEl.innerHTML = `<td><strong>${htmlText(rarity)}</strong></td>
      <td><input type="number" min="0" max="1000000" data-fg="${rarity}" data-f="shards" value="${htmlText(cost.shards ?? defaults.shards)}"></td>
      <td><input type="number" min="0" max="100000000" data-fg="${rarity}" data-f="gold" value="${htmlText(cost.gold ?? defaults.gold)}"></td>
      <td><select data-fg="${rarity}" data-f="slot">
        <option value="">${tr('Random', 'عشوائي')}</option>
        ${Object.entries(forgeSlots).map(([id, ar]) =>
          `<option value="${id}" ${cost.slot === id ? 'selected' : ''}>${tr(id, ar)}</option>`).join('')}
      </select></td>
      <td><input type="number" min="80" max="120" data-fg="${rarity}" data-f="qualityPct"
        placeholder="${tr('Random', 'عشوائي')}" value="${htmlText(cost.qualityPct ?? '')}"></td>`;
    forgeBody.append(trEl);
  }
  const skillsBody = $('catalog-skills-body');
  const hunter = $('catalog-class').value || 'novice';
  const nodes = Object.keys(DEFAULT_CATALOG.skills);
  skillsBody.replaceChildren();
  for (const node of nodes) {
    const cfg = {...DEFAULT_CATALOG.skills[node], ...catalogData.skills?.[node]};
    const isMetaPerRank = node === 'monarchWill';
    const metaTitle = isMetaPerRank
      ? ` title="${tr('Metadata only — Monarch Will uses maxRank (+1 shadow per 3 ranks).', 'للعرض فقط — إرادة الملك تستخدم الحد الأقصى (+1 ظل لكل 3 رتب).')}"`
      : '';
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(node)}</strong>${isMetaPerRank ? ` <small class="mono-note">${tr('(per-rank meta)', '(بيانات فقط)')}</small>` : ''}</td>
      <td><input type="number" min="1" max="50" data-sk="${htmlText(node)}" data-f="maxRank" value="${htmlText(cfg.maxRank)}"></td>
      <td>${isMetaPerRank ? `<span${metaTitle}>${tr('+1 slot / 3 ranks', '+1 خانة لكل 3 رتب')}</span>` :
        `<input type="number" min="0" max="200" step="any" data-sk="${htmlText(node)}" data-f="perRankPct" value="${htmlText(cfg.perRankPct)}">`}</td>
      <td><input type="number" min="1" max="50" data-sk="${node}" data-f="classCaps" data-hunter="${hunter}"
        placeholder="${htmlText(cfg.maxRank)}" value="${htmlText(cfg.classCaps?.[hunter] ?? '')}"></td>
      <td><select data-sk="${node}" data-f="requiresNode">
        <option value="">${tr('None', 'لا شيء')}</option>
        ${nodes.slice(0, nodes.indexOf(node)).map(id => `<option ${id === cfg.requiresNode ? 'selected' : ''}>${id}</option>`).join('')}
      </select></td>`;
    skillsBody.append(trEl);
  }
  const localeBody = $('catalog-locale-body');
  localeBody.replaceChildren();
  const visibleStrings = {...DEFAULT_LOCALE.strings, ...localeData.strings};
  for (const [key, pair] of Object.entries(visibleStrings)) {
    const missing = !pair.en?.trim() || !pair.ar?.trim();
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td style="color:${missing ? '#fbbf24' : 'inherit'}"><code>${htmlText(key)}</code></td>
      <td><input type="text" dir="ltr" data-loc="${htmlText(key)}" data-lang="en" value="${htmlText(pair.en ?? '')}"></td>
      <td><input type="text" dir="rtl" data-loc="${htmlText(key)}" data-lang="ar" value="${htmlText(pair.ar ?? '')}"></td>`;
    localeBody.append(trEl);
  }
}

function selectAsset(id, category) {
  selectedAssetId = id;
  selectedAnimState = '';
  animFrame = animLastTime = 0;
  assetQuery = $('asset-search').value = '';
  assetCategory = category;
}

function openCategoryDialog(category) {
  $('category-title').textContent = category ? tr('Edit category', 'تعديل التصنيف') : tr('Add category', 'إضافة تصنيف');
  $('category-name').value = category?.name ?? '';
  $('category-error').textContent = '';
  $('category-form').onsubmit = event => {
    event.preventDefault();
    const name = $('category-name').value.trim();
    const categories = assetManifest.builderCategories ?? [];
    if (!name || categories.some(c => c !== category && c.name.toLowerCase() === name.toLowerCase())) {
      $('category-error').textContent = tr('Choose a unique category name.', 'اختر اسماً فريداً للتصنيف.');
      return;
    }
    if (category) category.name = name;
    else {
      category = {id: crypto.randomUUID(), name};
      categories.push(category);
      assetManifest.builderCategories = categories;
    }
    $('category-dialog').close();
    showAssetCategory(category.id);
    refreshWorkspaceActions();
  };
  $('category-dialog').showModal();
}

function deleteCategory() {
  const category = customCategory();
  if (!category || !confirm(tr(
    'Delete this category? Its assets will stay under their original types.',
    'حذف هذا التصنيف؟ ستبقى أصوله ضمن أنواعها الأصلية.') + '\n' + category.name)) return;
  assetManifest.builderCategories = assetManifest.builderCategories.filter(c => c !== category);
  const clear = entry => {
    if (entry?.builderCategory === category.id) delete entry.builderCategory;
  };
  Object.values(assetManifest.assets).forEach(clear);
  for (const removal of assetRemovals.values()) clear(removal.entry);
  showAssetCategory('all');
  refreshWorkspaceActions();
}

function assetDialogKey() {
  const target = $('asset-target').value;
  const slug = $('asset-slug').value.trim();
  if (target === 'library') return 'library.' + $('asset-type').value + '.' + slug;
  if (target === 'outfit') return $('asset-class').value + '.' + slug;
  return target;
}

function describeAssetTarget() {
  const target = $('asset-target').value;
  const key = assetDialogKey();
  $('asset-error').textContent = '';
  $('asset-class-wrap').hidden = target !== 'outfit';
  $('asset-slug-wrap').hidden = target !== 'library' && target !== 'outfit';
  $('asset-key').textContent = key;
  if (target === 'outfit') {
    $('asset-binding').textContent = tr(
      'Android uses armor_<rarity> and weapon_<rarity>, e.g. armor_rare. Other outfits are previews.',
      'يستخدم أندرويد armor_<rarity> و weapon_<rarity> مثل armor_rare. بقية الأزياء للمعاينة.');
  } else if (target === 'library' || previewOnly(slotById(key))) {
    $('asset-binding').textContent = tr(
      'Preview only. Use Duplicate to copy this file into an available game slot.',
      'للمعاينة فقط. استخدم «نسخ» لربط نسخة من الملف بخانة متاحة في اللعبة.');
  } else if ($('asset-type').value === 'maps') {
    $('asset-binding').textContent = tr(
      'Check the background in Scene. Publish a new map separately for Android build 14+.',
      'عاين الخلفية في المشهد. انشر الخريطة الجديدة بشكل منفصل لبناء اللعبة 14 فأحدث.');
  } else {
    $('asset-binding').textContent = tr('Android uses the selected game slot.', 'تستخدم اللعبة الخانة المحددة.');
  }
}

function openAssetDialog(action) {
  const editing = action === 'edit';
  const copying = action === 'duplicate';
  const source = slotById(selectedAssetId);
  const original = assetManifest.assets[source.id];
  const type = $('asset-type');
  const target = $('asset-target');
  const hunter = $('asset-class');
  const group = $('asset-group');
  const slots = allAssetSlots();
  const title = editing ? tr('Edit asset', 'تعديل الأصل') : copying
    ? tr('Duplicate asset', 'نسخ الأصل') : tr('Add asset', 'إضافة أصل');
  $('asset-dialog-title').textContent = title;
  $('asset-save').textContent = editing ? tr('Save', 'حفظ') : copying ? tr('Duplicate', 'نسخ') : tr('Continue', 'متابعة');
  type.replaceChildren();
  for (const button of document.querySelectorAll('[data-asset-cat]')) {
    if (assetTypes.has(button.dataset.assetCat)) type.add(new Option(button.textContent, button.dataset.assetCat));
  }
  type.value = action === 'add' && assetTypes.has(assetCategory) ? assetCategory : source.cat;
  type.disabled = copying || editing;
  target.disabled = editing;
  hunter.replaceChildren();
  for (const slot of ASSET_SLOTS.filter(slot => slot.id.startsWith('char.hunter.'))) {
    hunter.add(new Option(slotName(slot), slot.id));
    if (source.id === slot.id || source.id.startsWith(slot.id + '.')) hunter.value = slot.id;
  }
  group.replaceChildren();
  group.add(new Option(tr('Uncategorized', 'بلا تصنيف'), ''));
  for (const category of assetManifest.builderCategories ?? []) group.add(new Option(category.name, category.id));
  group.value = customCategory()?.id ?? (action === 'add' ? '' : original?.builderCategory ?? '');
  $('asset-name').value = editing ? original?.builderName ?? '' : '';
  $('asset-slug').value = '';

  function listTargets() {
    target.replaceChildren();
    for (const slot of slots) {
      if (slot.cat !== type.value || (editing && slot.id !== source.id)) continue;
      if (!editing && (slot.unbound || hasAssetDraft(slot.id) || assetRemovals.has(slot.id))) continue;
      if (copying && isActorSlot(source) !== isActorSlot(slot)) continue;
      target.add(new Option(slotName(slot) + ' · ' + slot.id, slot.id));
    }
    if (!editing) {
      if (type.value === 'characters' && (!copying || isActorSlot(source))) {
        target.add(new Option(tr('Outfit / Variant', 'زي / هيئة'), 'outfit'));
      }
      target.add(new Option(tr('New library asset · Preview only', 'أصل جديد في المكتبة · للمعاينة فقط'), 'library'));
      const background = typeof mapId === 'string' ? 'world.' + mapId + '.bg' : '';
      const preferred = type.value === 'maps' ? background : source.id;
      const usePreferred = !copying && [...target.options].some(option => option.value === preferred);
      target.value = usePreferred ? preferred : 'library';
    }
    describeAssetTarget();
  }
  type.onchange = listTargets;
  target.onchange = hunter.onchange = $('asset-slug').oninput = describeAssetTarget;
  listTargets();
  $('asset-form').onsubmit = event => {
    event.preventDefault();
    const id = assetDialogKey();
    const slug = $('asset-slug').value.trim();
    const custom = target.value === 'library' || target.value === 'outfit';
    const error = $('asset-error');
    if (custom && (!/^[a-z][a-z0-9_]{0,31}$/.test(slug) ||
        (target.value === 'outfit' && BASE_ANIM_SUFFIXES.has(slug)))) {
      error.textContent = tr('Start with a lowercase letter. Avoid action names.', 'ابدأ بحرف إنجليزي صغير وتجنب أسماء الحركات.');
      return;
    }
    if (assetRemovals.has(id) || pendingReads.has(id) || (!editing && hasAssetDraft(id))) {
      error.textContent = tr('ID in use. Choose another ID or edit the existing asset.', 'المعرّف مستخدم. اختر معرّفاً آخر أو عدّل الأصل الموجود.');
      return;
    }
    const entry = copying ? structuredClone(ensureAssetEntry(source.id)) : ensureAssetEntry(id);
    const name = $('asset-name').value.trim();
    if (name) entry.builderName = name;
    else delete entry.builderName;
    if (group.value) entry.builderCategory = group.value;
    else delete entry.builderCategory;
    if (copying && pendingUploads.has(source.id)) pendingUploads.set(id, pendingUploads.get(source.id));
    if (custom || copying || name || group.value) assetManifest.assets[id] = entry;
    $('asset-dialog').close();
    selectAsset(id, group.value || type.value);
    refreshAfterMediaChange();
    if (!editing && !copying) status(tr('Choose a file for ', 'اختر ملفاً لـ ') + id);
  };
  $('asset-dialog').showModal();
}

function removeAsset() {
  const key = activeAssetKey();
  if (pendingReads.has(key) || !hasAssetDraft(key) || (selectedAnimState && key === selectedAssetId)) return;
  const published = studioBases.get('assets')?.data.assets[key];
  const question = published
    ? tr('Stage removal? Publish deletion to remove the entry from GitHub. Shared files and other action strips are kept.',
      'تجهيز الحذف؟ اضغط «نشر الحذف» لإزالة الأصل من GitHub. تبقى الملفات المشتركة وشرائط الحركات الأخرى.')
    : tr('Remove this draft from the library?', 'إزالة هذه المسودة من المكتبة؟');
  if (!confirm(question + '\n' + key)) return;
  assetRemovals.set(key, {slot: slotById(selectedAssetId), state: selectedAnimState,
    entry: assetManifest.assets[key], upload: pendingUploads.get(key)});
  pendingUploads.delete(key);
  delete assetManifest.assets[key];
  if (typeof studioImgCache !== 'undefined') studioImgCache.delete(key);
  selectedAnimState = '';
  refreshAfterMediaChange();
}

// Mirror WorldMapPatch.nameKey. Travel and asset lookup always use the ID.
function mapNameKey(id) {
  return Object.hasOwn(templates, id) ? 'region_' + id : id;
}

function mapLabel(id) {
  const key = mapNameKey(id);
  const pair = localeData.strings[key];
  const fallback = Object.hasOwn(templates, id) ? DEFAULT_LOCALE.strings[key] : null;
  const en = pair?.en?.trim() || '';
  const name = tr(en, pair?.ar?.trim() || en) || tr(fallback?.en, fallback?.ar);
  return name && name !== id ? name + ' · ' + id : id;
}

function refreshMapNames() {
  const menu = $('map');
  menu.replaceChildren();
  for (const id of Object.keys(maps)) menu.add(new Option(mapLabel(id), id));
  menu.value = mapId;
  $('review-names-btn').hidden = !studioDocumentDirty('locale');
}

function editMapName() {
  if (gitEnabled && !studioBases.has('locale')) {
    return status(tr('Load translations from GitHub before renaming.',
      'حمّل الترجمة من GitHub قبل تغيير الاسم.'), true);
  }
  const id = mapId;
  const key = mapNameKey(id);
  const dialog = $('map-name-dialog');
  if (key === id && dialog.dataset.reservedKeys.split(' ').includes(id)) {
    return status(tr('This ID is shared with game text. Use a unique map ID.',
      'هذا المعرّف مستخدم في نصوص اللعبة. اختر معرّف خريطة فريدًا.'), true);
  }
  const original = localeData.strings[key];
  const defaults = DEFAULT_LOCALE.strings[key] ?? {en: id, ar: id};
  const en = $('map-name-en');
  const ar = $('map-name-ar');
  const error = $('map-name-error');
  $('map-name-id').textContent = id;
  error.textContent = '';
  const initialEn = original?.en ?? defaults.en;
  const initialAr = original?.ar ?? defaults.ar;
  en.value = initialEn;
  ar.value = initialAr;
  let reset = false;
  $('map-name-reset').onclick = () => {
    reset = true;
    en.value = defaults.en;
    ar.value = defaults.ar;
    error.textContent = '';
  };
  $('map-name-cancel').onclick = () => dialog.close();
  $('map-name-form').onsubmit = event => {
    event.preventDefault();
    if (mapId !== id || localeData.strings[key] !== original) {
      error.textContent = tr('The source changed. Reopen Rename map.', 'تغيّر المصدر. أعد فتح نافذة تغيير الاسم.');
      return;
    }
    const names = {en: en.value.trim(), ar: ar.value.trim()};
    if (!names.en || !names.ar) {
      error.textContent = tr('Enter both names.', 'أدخل الاسمين بالعربية والإنجليزية.');
      return;
    }
    if (!reset && en.value === initialEn && ar.value === initialAr) {
      dialog.close();
      return;
    }
    if (names.en === defaults.en && names.ar === defaults.ar) {
      // A reset removes only the name fields, preserving other authors' metadata.
      if (original) {
        delete original.en;
        delete original.ar;
        if (!Object.keys(original).length) delete localeData.strings[key];
      }
    } else {
      localeData.strings[key] = {...original, ...names};
    }
    dialog.close();
    refreshMapNames();
    renderDoorLinker();
    if (studioDocumentDirty('locale')) {
      status(gitEnabled
        ? tr('Name saved in draft. Review text → Publish strings.json.',
          'حُفظ الاسم في المسودة. راجع الترجمة ثم انشر ملف strings.json.')
        : tr('Name saved in draft. Review text → Export strings.json.',
          'حُفظ الاسم في المسودة. راجع الترجمة ثم صدّر ملف strings.json.'));
    }
  };
  dialog.showModal();
}

function wireStudioEvents() {
  $('studio-restore').onclick = restoreStudioCopy;
  $('rename-map-btn').onclick = editMapName;
  $('review-names-btn').onclick = () => {
    stopWalking();
    mode = 'catalogs';
    catalogTab = 'locale';
    refresh();
  };
  $('map-background').onclick = () => {
    selectAsset('world.' + mapId + '.bg', 'maps');
    stopWalking();
    mode = 'assets';
    refresh();
  };
  $('scene-asset').onclick = () => {
    if (group() !== 'objects') return;
    selectAsset(sceneAssetKey(mapId, selected, objectStyle(selected, active().objects[selected])), 'props');
    stopWalking();
    mode = 'assets';
    refresh();
  };
  $('asset-search').oninput = e => {
    assetQuery = e.target.value;
    renderAssetsStudio();
  };
  for (const btn of document.querySelectorAll('[data-asset-cat]')) {
    btn.onclick = () => showAssetCategory(btn.dataset.assetCat);
  }
  $('asset-add').onclick = () => openAssetDialog('add');
  $('asset-edit').onclick = () => openAssetDialog('edit');
  $('asset-duplicate').onclick = () => openAssetDialog('duplicate');
  $('asset-delete').onclick = removeAsset;
  $('asset-cancel').onclick = () => $('asset-dialog').close();
  $('category-add').onclick = () => openCategoryDialog();
  $('category-edit').onclick = () => openCategoryDialog(customCategory());
  $('category-delete').onclick = deleteCategory;
  $('category-cancel').onclick = () => $('category-dialog').close();
  $('category-publish').onclick = () => publishStudio('assets', {categories: true});
  $('asset-upload-btn').onclick = () => $('asset-file').click();
  $('asset-file').onchange = e => {
    const file = e.target.files?.[0];
    e.target.value = '';
    return stageAssetFile(file);
  };
  const drop = $('asset-dropzone');
  drop.ondragover = e => { e.preventDefault(); drop.classList.add('drag'); };
  drop.ondragleave = () => drop.classList.remove('drag');
  drop.ondrop = e => {
    e.preventDefault();
    drop.classList.remove('drag');
    stageAssetFile(e.dataTransfer?.files?.[0]);
  };
  for (const id of ['asset-anchor-x', 'asset-anchor-y', 'asset-scale']) {
    $(id).oninput = () => {
      const key = activeAssetKey();
      const entry = ensureAssetEntry(key);
      entry.anchorX = Number($('asset-anchor-x').value);
      entry.anchorY = Number($('asset-anchor-y').value);
      entry.scale = Number($('asset-scale').value);
      assetManifest.assets[key] = entry;
      updateAssetVisualTransform(entry);
      $('asset-prompt').value = currentPromptFor(slotById(selectedAssetId));
    };
  }
  // Interactive mouse drag for red Anchor crosshair inside preview dropzone.
  const crossEl = $('asset-crosshair');
  crossEl.onpointerdown = e => {
    e.preventDefault();
    e.stopPropagation();
    crossEl.setPointerCapture(e.pointerId);
    const rect = $('asset-frame').getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    const move = ev => {
      const ax = Math.max(0, Math.min(1, (ev.clientX - rect.left) / rect.width));
      const ay = Math.max(0, Math.min(1, (ev.clientY - rect.top) / rect.height));
      const key = activeAssetKey();
      const entry = ensureAssetEntry(key);
      entry.anchorX = Number(ax.toFixed(2));
      entry.anchorY = Number(ay.toFixed(2));
      $('asset-anchor-x').value = entry.anchorX;
      $('asset-anchor-y').value = entry.anchorY;
      assetManifest.assets[key] = entry;
      updateAssetVisualTransform(entry);
    };
    const up = () => {
      crossEl.onpointermove = null;
      crossEl.onpointerup = null;
      $('asset-prompt').value = currentPromptFor(slotById(selectedAssetId));
    };
    crossEl.onpointermove = move;
    crossEl.onpointerup = up;
    crossEl.onpointercancel = up;
  };
  // Interactive mouse drag for cyan corner Scale resize handle.
  const scaleHandle = $('asset-scale-handle');
  scaleHandle.onpointerdown = e => {
    e.preventDefault();
    e.stopPropagation();
    scaleHandle.setPointerCapture(e.pointerId);
    const startX = e.clientX, startY = e.clientY;
    const startScale = Number($('asset-scale').value) || 1.0;
    const move = ev => {
      const delta = ((ev.clientX - startX) + (ev.clientY - startY)) / 120;
      const next = Math.max(0.1, Math.min(4.0, Number((startScale + delta).toFixed(2))));
      const key = activeAssetKey();
      const entry = ensureAssetEntry(key);
      entry.scale = next;
      $('asset-scale').value = next;
      assetManifest.assets[key] = entry;
      updateAssetVisualTransform(entry);
    };
    const up = () => {
      scaleHandle.onpointermove = null;
      scaleHandle.onpointerup = null;
      $('asset-prompt').value = currentPromptFor(slotById(selectedAssetId));
    };
    scaleHandle.onpointermove = move;
    scaleHandle.onpointerup = up;
    scaleHandle.onpointercancel = up;
  };
  $('asset-anim-state').onchange = e => {
    selectedAnimState = e.target.value;
    animFrame = 0;
    renderAssetInspector();
  };
  for (const id of ['asset-cols', 'asset-rows', 'asset-frames', 'asset-fps', 'asset-loop']) {
    $(id).oninput = () => {
      const key = activeAssetKey();
      const entry = ensureAssetEntry(key);
      const masterState = !!selectedAnimState && isActorSlot(slotById(selectedAssetId)) &&
        key === slotById(selectedAssetId).id;
      if (masterState) {
        const sheet = entry.spriteSheet ?? {};
        if (id === 'asset-cols' || id === 'asset-rows') {
          entry.spriteSheet = {
            ...sheet,
            columns: Math.max(1, Number($('asset-cols').value) || 1),
            rows: Math.max(1, Number($('asset-rows').value) || 1)
          };
        } else if (id === 'asset-fps' || id === 'asset-loop') {
          entry.spriteSheet = {
            ...sheet,
            stateConfig: {
              ...(sheet.stateConfig ?? {}),
              [selectedAnimState]: {
                fps: Math.max(1, Math.min(60, Number($('asset-fps').value) || 10)),
                loop: $('asset-loop').checked
              }
            }
          };
        }
      } else {
        entry.spriteSheet = {
          ...entry.spriteSheet,
          columns: Math.max(1, Number($('asset-cols').value) || 1),
          rows: Math.max(1, Number($('asset-rows').value) || 1),
          frameCount: Math.max(1, Number($('asset-frames').value) || 1),
          fps: Math.max(1, Number($('asset-fps').value) || 10),
          loop: $('asset-loop').checked,
          ...(selectedAnimState ? {state: selectedAnimState} : {})
        };
      }
      assetManifest.assets[key] = entry;
      animFrame = 0;
      renderAssetInspector();
    };
  }
  $('asset-play-btn').onclick = () => {
    animPlaying = !animPlaying;
    animLastTime = 0;
    $('asset-play-btn').textContent = animPlaying ? tr('⏸ Pause', '⏸ إيقاف') : tr('▶ Play', '▶ تشغيل');
  };
  $('asset-style-lock').onchange = () => renderAssetInspector();
  $('asset-clean-white').onclick = () => processStagedImage('white');
  $('asset-clean-black').onclick = () => processStagedImage('black');
  $('asset-opt-webp').onclick = () => processStagedImage('webp');
  $('asset-copy-prompt').onclick = async () => {
    try {
      await navigator.clipboard.writeText($('asset-prompt').value);
      status(tr('AI prompt copied to clipboard!', 'تم نسخ وصف التوليد!'));
    } catch {
      $('asset-prompt').select();
      status(tr('Prompt selected — press Ctrl+C.', 'تم تحديد النص — اضغط Ctrl+C.'));
    }
  };
  $('asset-publish').onclick = () => publishStudio('assets');
  $('asset-export-file').onclick = () => {
    const key = activeAssetKey();
    const pending = pendingUploads.get(key);
    if (!pending) return;
    const link = document.createElement('a');
    link.download = key + '.' + pending.sha256 + '.' + pending.ext;
    link.href = pending.dataUrl;
    link.click();
  };
  $('asset-master-open').onclick = openMasterSheetPicker;
  $('atlas-close-btn').onclick = () => $('master-sheet-dialog').close();
  $('atlas-cols').oninput = renderMasterSheetGrid;
  $('atlas-rows').oninput = renderMasterSheetGrid;
  $('atlas-facing').onchange = () => {
    atlasFacing = $('atlas-facing').value;
    renderMasterSheetGrid();
  };
  $('atlas-add-state-btn').onclick = () => {
    const raw = prompt(
      tr(
        'New action name (lowercase a-z and _ — e.g. skill_storm, skill_domain, arise, cast):',
        'اسم الحركة الجديدة (أحرف صغيرة وشرطة سفلية مثل skill_storm أو arise):'
      ),
      'skill_storm'
    );
    if (!raw) return;
    const id = raw.trim().toLowerCase().replace(/[^a-z_]/g, '_');
    if (!/^[a-z_]{2,24}$/.test(id) || atlasFacingSuffix.test(id) || atlasStateKey(id).length > 24) {
      return status(tr('Use 2–24 lowercase letters or underscores. Choose facing separately.', 'استخدم 2–24 حرفاً إنجليزياً صغيراً أو شرطة سفلية. اختر الاتجاه بشكل مستقل.'), true);
    }
    if (!atlasStatesList().some(s => s.id === id)) {
      atlasCustomStates.push(id);
    }
    atlasActiveState = id;
    atlasStateConfig[atlasStateKey(id)] ??= {fps: 12, loop: false};
    renderMasterSheetGrid();
  };
  $('atlas-state-fps').oninput = () => {
    const fps = Math.max(1, Math.min(60, Number($('atlas-state-fps').value) || 10));
    atlasStateConfig[atlasStateKey(atlasActiveState)] = {
      fps,
      loop: $('atlas-state-loop').checked
    };
  };
  $('atlas-state-loop').onchange = () => {
    const fps = Math.max(1, Math.min(60, Number($('atlas-state-fps').value) || 10));
    atlasStateConfig[atlasStateKey(atlasActiveState)] = {
      fps,
      loop: $('atlas-state-loop').checked
    };
  };
  $('atlas-fill-row-btn').onclick = () => {
    const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
    const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
    const rowIdx = Math.max(1, Math.min(rows, Number($('atlas-fill-row-idx').value) || 1)) - 1;
    const list = [];
    for (let c = 0; c < cols; c++) list.push(rowIdx * cols + c);
    atlasStateFrames[atlasStateKey(atlasActiveState)] = list;
    renderMasterSheetGrid();
  };
  $('atlas-clear-state').onclick = () => {
    delete atlasStateFrames[atlasStateKey(atlasActiveState)];
    delete atlasStateConfig[atlasStateKey(atlasActiveState)];
    renderMasterSheetGrid();
  };
  $('atlas-clean-grid-btn').onclick = async () => {
    const slot = slotById(selectedAssetId);
    const img = $('atlas-img');
    if (!img || !img.complete || !img.naturalWidth) {
      return status(tr('Wait for the sprite sheet image to finish loading.', 'انتظر حتى يكتمل تحميل الصورة.'), true);
    }
    const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
    const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
    try {
      const c = document.createElement('canvas');
      c.width = img.naturalWidth;
      c.height = img.naturalHeight;
      const ctx = c.getContext('2d');
      ctx.drawImage(img, 0, 0);
      const fw = c.width / cols;
      const fh = c.height / rows;
      // Erase 5px seam centered on every row/column cell boundary to remove baked dashed grid lines.
      for (let r = 0; r <= rows; r++) {
        ctx.clearRect(0, Math.round(r * fh) - 2, c.width, 5);
      }
      for (let col = 0; col <= cols; col++) {
        ctx.clearRect(Math.round(col * fw) - 2, 0, 5, c.height);
      }
      const blob = await new Promise(resolve => c.toBlob(resolve, 'image/webp', 0.92));
      if (!blob) throw new Error('WebP encode failed');
      const file = new File([blob], `${slot.id}.webp`, {type: 'image/webp'});
      if (!await stageAssetFile(file, slot.id)) return;
      const p = pendingUploads.get(slot.id);
      if (p?.dataUrl) img.src = p.dataUrl;
      status(tr('Erased baked cell grid lines! Click Apply Mapping, then Attach & Publish.', 'تم مسح خطوط الشبكة المطبوعة! اضغط "حفظ التوزيع" ثم "ربط ونشر على GitHub".'));
    } catch (err) {
      status(tr('Clean grid failed (CORS or canvas): ', 'فشل مسح الخطوط: ') + err.message, true);
    }
  };
  $('atlas-prompt-btn').onclick = async () => {
    const slot = slotById(selectedAssetId);
    const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
    const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
    const states = atlasStatesList();
    const rowDesc = states.slice(0, rows).map((st, idx) => `Row ${idx + 1}: ${st.en.toUpperCase()} (${cols} frames)`).join('. ');
    const view = {
      up: 'Back view, looking away from the camera.',
      down: 'Front view, looking toward the camera.',
      left: 'Left profile.',
      right: 'Right profile.',
    }[atlasFacing] ?? 'Right profile.';
    const prompt = `${STYLE_LOCK_PREFIX}${slot.prompt}. ONE SINGLE MASTER SPRITE SHEET arranged in an invisible ${cols} columns × ${rows} rows layout (equal spacing, NO grid lines, NO borders, NO frames, NO boxes, NO dashed lines, pure transparent alpha background, consistent proportions & boot baseline). ${rowDesc}. ${view}`;
    try {
      await navigator.clipboard.writeText(prompt);
      status(tr('Master sheet AI prompt copied!', 'تم نسخ وصف لوحة الحركات الكاملة!'));
    } catch {
      status(tr('Could not copy automatically.', 'تعذر النسخ التلقائي.'), true);
    }
  };
  $('atlas-apply-btn').onclick = () => {
    const slot = slotById(selectedAssetId);
    const baseKey = slot.id;
    const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
    const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
    const entry = ensureAssetEntry(baseKey);
    const cleaned = {};
    const cleanedCfg = {};
    if (!Number.isInteger(cols) || !Number.isInteger(rows)) {
      $('atlas-hint').textContent = tr('Use whole numbers for the grid.', 'استخدم أعداداً صحيحة للشبكة.');
      return;
    }
    for (const [k, v] of Object.entries(atlasStateFrames)) {
      if (Array.isArray(v) && v.length > 0) {
        if (v.some(i => !Number.isInteger(i) || i < 0 || i >= cols * rows)) {
          $('atlas-hint').textContent = tr('Cells outside the grid for ', 'خلايا خارج الشبكة للحركة ') + k;
          return;
        }
        if (assetRemovals.has(baseKey + '.' + k)) {
          $('atlas-hint').textContent = tr('Publish or undo the strip deletion first: ',
            'انشر حذف الشريط أو تراجع عنه أولاً: ') + k;
          return;
        }
        if (pendingUploads.has(baseKey + '.' + k) || pendingReads.has(baseKey + '.' + k)) {
          $('atlas-hint').textContent = tr('A separate strip is staged. Clear this mapping first: ',
            'يوجد شريط مستقل مجهز. امسح تعيين هذه الحركة أولاً: ') + k;
          return;
        }
        cleaned[k] = v;
        if (atlasStateConfig[k]) cleanedCfg[k] = atlasStateConfig[k];
      }
    }
    entry.spriteSheet = {
      ...entry.spriteSheet,
      columns: cols,
      rows,
      frameCount: cols * rows,
      fps: entry.spriteSheet?.fps ?? 10,
      loop: entry.spriteSheet?.loop ?? true,
      stateFrames: cleaned,
      stateConfig: cleanedCfg
    };
    assetManifest.assets[baseKey] = entry;
    // Remove legacy per-action strips for any state now defined in the master sheet
    // so they never shadow the master sheet in-game or in the Inspector.
    const removed = [];
    for (const st of Object.keys(cleaned)) {
      const childKey = `${baseKey}.${st}`;
      if (assetManifest.assets[childKey]) {
        delete assetManifest.assets[childKey];
        removed.push(st);
      }
    }
    selectedAnimState = '';
    $('master-sheet-dialog').close();
    const extraMsg = removed.length
      ? tr(` Replaced old strips: ${removed.join(', ')}. Now click Attach & Publish to push to GitHub.`, ` وتم حذف الشرائط القديمة: ${removed.join(', ')}. اضغط "ربط ونشر على GitHub" لتفعيلها في اللعبة.`)
      : tr(' Now click Attach & Publish to push to GitHub.', ' اضغط الآن "ربط ونشر على GitHub" لتفعيلها في اللعبة.');
    status(tr(`Saved ${Object.keys(cleaned).length} actions on master sheet ${baseKey}.`, `تم حفظ ${Object.keys(cleaned).length} حركات في اللوحة الواحدة.`) + extraMsg);
    renderAssetInspector();
  };
  $('asset-export-manifest').onclick = exportAssetManifest;
  $('catalog-export').onclick = () => downloadJson('catalog.json', catalogData);
  $('catalog-publish').onclick = () => publishStudio('catalog');
  $('catalog-gates-body').oninput = e => {
    const t = e.target;
    if (t.dataset.g && t.dataset.f) catalogData.gates[t.dataset.g][t.dataset.f] = Number(t.value);
  };
  $('catalog-enemies-body').oninput = e => {
    const t = e.target;
    if (!t.dataset.e || !t.dataset.f) return;
    catalogData.enemies[t.dataset.e][t.dataset.f] =
      t.dataset.f === 'type' ? t.value : Number(t.value);
  };
  for (const btn of document.querySelectorAll('[data-cat-tab]')) {
    btn.onclick = () => {
      catalogTab = btn.dataset.catTab;
      renderCatalogsStudio();
    };
  }
  $('catalog-odds-body').oninput = e => {
    const t = e.target;
    if (!t.dataset.o || !t.dataset.r) return;
    catalogData.dropOdds ??= structuredClone(DEFAULT_CATALOG.dropOdds);
    catalogData.dropOdds[t.dataset.o][t.dataset.r] = Number(t.value);
    const sum = lootRarities
      .reduce((n, key) => n + Number(catalogData.dropOdds[t.dataset.o][key] ?? 0), 0);
    const cell = t.closest('tr').lastElementChild;
    cell.dataset.valid = String(Math.abs(sum - 100) <= 0.05);
    cell.textContent = sum.toFixed(2) + '%';
  };
  $('key-pack-cost').oninput = e => {
    if (e.target.value === '') delete catalogData.keyPackCost;
    else catalogData.keyPackCost = Number(e.target.value);
  };
  $('catalog-forge-body').oninput = e => {
    const t = e.target;
    if (!t.dataset.fg || !t.dataset.f) return;
    catalogData.forge ??= {};
    const recipe = catalogData.forge[t.dataset.fg] ??= {};
    if (t.value === '') delete recipe[t.dataset.f];
    else recipe[t.dataset.f] = t.dataset.f === 'slot' ? t.value : Number(t.value);
  };
  $('catalog-class').onchange = renderCatalogsStudio;
  $('catalog-skills-body').oninput = e => {
    const t = e.target;
    if (!t.dataset.sk || !t.dataset.f) return;
    catalogData.skills ??= {};
    const config = catalogData.skills[t.dataset.sk] ??= {};
    const field = t.dataset.f;
    if (field === 'classCaps') {
      config.classCaps ??= {};
      if (t.value === '') delete config.classCaps[t.dataset.hunter];
      else config.classCaps[t.dataset.hunter] = Number(t.value);
      if (!Object.keys(config.classCaps).length) delete config.classCaps;
    } else if (t.value === '') delete config[field];
    else config[field] = field === 'requiresNode' ? t.value : Number(t.value);
    if (field === 'maxRank') {
      const cap = t.closest?.('tr')?.querySelector('[data-f="classCaps"]');
      if (cap) cap.placeholder = t.value || DEFAULT_CATALOG.skills[t.dataset.sk].maxRank;
    }
  };
  $('catalog-locale-body').oninput = e => {
    const t = e.target;
    const {loc, lang} = t.dataset;
    if (!loc || !['en', 'ar'].includes(lang)) return;
    if (!Object.hasOwn(localeData.strings, loc)) {
      if (!Object.hasOwn(DEFAULT_LOCALE.strings, loc)) return;
      localeData.strings[loc] = {...DEFAULT_LOCALE.strings[loc]};
    }
    localeData.strings[loc][lang] = t.value;
  };
  $('locale-export').onclick = () => downloadJson('strings.json', localeData);
  $('locale-publish').onclick = () => publishStudio('locale');
}

// Master Sprite-Sheet Atlas cell picker (1 image -> built-in + custom actions, up to 64x64)
const ATLAS_STATES = [
  {id: 'idle',   color: '#38bdf8', en: 'Idle',   ar: 'سكون'},
  {id: 'walk',   color: '#4ade80', en: 'Walk',   ar: 'مشي'},
  {id: 'attack', color: '#f97316', en: 'Attack', ar: 'هجوم'},
  {id: 'dash',   color: '#a855f7', en: 'Dash',   ar: 'اندفاع'},
  {id: 'hit',    color: '#facc15', en: 'Hit',    ar: 'إصابة'},
  {id: 'death',  color: '#ef4444', en: 'Death',  ar: 'موت'}
];
const CUSTOM_STATE_COLORS = ['#2dd4bf', '#f472b6', '#818cf8', '#fb923c', '#34d399', '#e879f9', '#facc15'];
const atlasFacingSuffix = /_(up|down|left|right|ssw|sw|wsw|wnw|nw|nnw|nne|ne|ene|ese|se|sse)$/;
let atlasActiveState = 'idle';
let atlasFacing = '';

function atlasStateKey(action) {
  return atlasFacing ? action + '_' + atlasFacing : action;
}
let atlasStateFrames = {};
let atlasStateConfig = {};
let atlasCustomStates = [];

function atlasStatesList() {
  const known = new Set(ATLAS_STATES.map(s => s.id));
  const extraIds = new Set([
    ...atlasCustomStates,
    ...[...Object.keys(atlasStateFrames), ...Object.keys(atlasStateConfig)]
      .map(key => key.replace(atlasFacingSuffix, ''))
      .filter(key => !known.has(key))
  ]);
  const extras = [...extraIds].map((id, i) => ({
    id,
    color: CUSTOM_STATE_COLORS[i % CUSTOM_STATE_COLORS.length],
    en: id,
    ar: id,
    custom: true
  }));
  return [...ATLAS_STATES, ...extras];
}

function drawAtlasPreview(now) {
  requestAnimationFrame(drawAtlasPreview);
  const dlg = $('master-sheet-dialog');
  if (!dlg || !dlg.open) return;
  const canvasEl = $('atlas-preview');
  const img = $('atlas-img');
  if (!canvasEl || !img || !img.complete || !img.naturalWidth) return;
  const ctx = canvasEl.getContext('2d');
  ctx.clearRect(0, 0, canvasEl.width, canvasEl.height);
  const frames = atlasStateFrames[atlasStateKey(atlasActiveState)] ?? [];
  if (!frames.length) return;
  const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
  const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
  const cfg = atlasStateConfig[atlasStateKey(atlasActiveState)] ?? {
    fps: assetManifest.assets[selectedAssetId]?.spriteSheet?.fps ?? 10,
    loop: atlasActiveState === 'idle' || atlasActiveState === 'walk'
  };
  atlasStartTime ??= now;
  const elapsed = Math.floor((now - atlasStartTime) / 1000 * Math.max(1, cfg.fps));
  const pos = cfg.loop ? elapsed % frames.length : Math.min(elapsed, frames.length - 1);
  const idx = frames[pos];
  const col = idx % cols;
  const row = Math.floor(idx / cols);
  const fw = img.naturalWidth / cols;
  const fh = img.naturalHeight / rows;
  const scale = Math.min(canvasEl.width / fw, canvasEl.height / fh) * 0.9;
  const dw = fw * scale;
  const dh = fh * scale;
  ctx.drawImage(img, col * fw, row * fh, fw, fh, (canvasEl.width - dw) / 2, (canvasEl.height - dh) / 2, dw, dh);
}

function openMasterSheetPicker() {
  const slot = slotById(selectedAssetId);
  const baseKey = slot.id;
  const entry = ensureAssetEntry(baseKey);
  const src = studioImageUrl(activeAssetKey()) || studioImageUrl(baseKey) || bundledPreview(slot);
  if (!src) {
    return status(tr('Upload an image first to slice its sprite-sheet cells.', 'ارفع صورة أولاً لتقطيع خلايا لوحة الحركات.'), true);
  }
  $('atlas-img').src = src;
  $('atlas-cols').value = entry.spriteSheet?.columns ?? 4;
  $('atlas-rows').value = entry.spriteSheet?.rows ?? 6;
  atlasStateFrames = structuredClone(entry.spriteSheet?.stateFrames ?? {});
  atlasStateConfig = structuredClone(entry.spriteSheet?.stateConfig ?? {});
  atlasCustomStates = [];
  atlasActiveState = 'idle';
  atlasFacing = '';
  $('atlas-facing').value = atlasFacing;
  renderMasterSheetGrid();
  $('master-sheet-dialog').showModal();
}

let atlasStartTime;

function renderMasterSheetGrid() {
  atlasStartTime = undefined;
  const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
  const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
  const states = atlasStatesList();
  if (!states.some(s => s.id === atlasActiveState) || atlasStateKey(atlasActiveState).length > 24) {
    atlasActiveState = 'idle';
  }
  const statesWrap = $('atlas-states');
  statesWrap.replaceChildren();
  for (const st of states) {
    const count = (atlasStateFrames[atlasStateKey(st.id)] ?? []).length;
    const wrap = document.createElement('span');
    wrap.className = 'atlas-state-wrap';
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.disabled = atlasStateKey(st.id).length > 24;
    btn.className = 'atlas-state-btn';
    btn.style.borderColor = st.color;
    btn.setAttribute('aria-pressed', st.id === atlasActiveState);
    const note = previewOnly(slotById(selectedAssetId), st.id) ? tr(' · Preview only', ' · للمعاينة فقط') : '';
    btn.textContent = `${arabic ? st.ar : st.en} (${count})${note}`;
    btn.onclick = () => {
      atlasActiveState = st.id;
      renderMasterSheetGrid();
    };
    wrap.append(btn);
    if (st.custom) {
      const del = document.createElement('button');
      del.type = 'button';
      del.className = 'atlas-del-btn';
      del.textContent = '×';
      del.title = tr('Remove action', 'حذف الحركة');
      del.onclick = () => {
        atlasCustomStates = atlasCustomStates.filter(k => k !== st.id);
        delete atlasStateFrames[atlasStateKey(st.id)];
        delete atlasStateConfig[atlasStateKey(st.id)];
        if (atlasActiveState === st.id) atlasActiveState = 'idle';
        renderMasterSheetGrid();
      };
      wrap.append(del);
    }
    statesWrap.append(wrap);
  }
  const activeMeta = states.find(s => s.id === atlasActiveState) ?? states[0];
  const cfg = atlasStateConfig[atlasStateKey(atlasActiveState)] ?? {
    fps: Math.max(1, Number($('asset-fps').value) || 10),
    loop: atlasActiveState === 'idle' || atlasActiveState === 'walk'
  };
  $('atlas-state-fps').value = cfg.fps;
  $('atlas-state-loop').checked = !!cfg.loop;
  $('atlas-hint').textContent = tr(
    `Click cells to assign "${activeMeta.en}" frames in order.`,
    `انقر على الخلايا لترتيب إطارات "${activeMeta.ar}".`
  );

  const grid = $('atlas-grid');
  grid.style.gridTemplateColumns = `repeat(${cols}, 1fr)`;
  grid.style.gridTemplateRows = `repeat(${rows}, 1fr)`;
  grid.replaceChildren();

  const total = cols * rows;
  for (let i = 0; i < total; i++) {
    const cell = document.createElement('div');
    cell.className = 'atlas-cell';
    // Show badge for active state or any other assigned state.
    const activeList = atlasStateFrames[atlasStateKey(atlasActiveState)] ?? [];
    const activePos = activeList.indexOf(i);
    if (activePos >= 0) {
      cell.style.background = activeMeta.color + '40';
      cell.style.borderColor = activeMeta.color;
      cell.innerHTML = `<span class="atlas-cell-badge" style="background:${activeMeta.color}">${activeMeta.en[0].toUpperCase()}${activePos + 1}</span>`;
    } else {
      for (const st of states) {
        const list = atlasStateFrames[atlasStateKey(st.id)] ?? [];
        const p = list.indexOf(i);
        if (p >= 0) {
          cell.style.background = st.color + '24';
          cell.style.borderColor = st.color;
          cell.innerHTML = `<span class="atlas-cell-badge" style="background:${st.color}">${st.en[0].toUpperCase()}${p + 1}</span>`;
          break;
        }
      }
    }
    cell.onclick = () => {
      const list = atlasStateFrames[atlasStateKey(atlasActiveState)] ??= [];
      const existing = list.indexOf(i);
      if (existing >= 0) list.splice(existing, 1);
      else list.push(i);
      renderMasterSheetGrid();
    };
    grid.append(cell);
  }
}

// Hook cleanly after editor.js & builder.js initialize.
window.addEventListener('DOMContentLoaded', () => {
  wireStudioEvents();
  refreshWorkspaceActions();
  for (const event of ['input', 'change', 'click']) {
    window.addEventListener(event, () => {
      if (isStudioMode()) refreshWorkspaceActions();
      for (const kind of Object.keys(STUDIO_PATHS)) {
        if (studioDocumentDirty(kind) || draftTimers.has(kind) || savedDrafts.has(kind)) queueStudioSave(kind);
      }
    });
  }
  window.addEventListener('pagehide', () => {
    for (const [kind, timer] of draftTimers) {
      clearTimeout(timer);
      saveStudioCopy(kind);
    }
    draftTimers.clear();
  });
  requestAnimationFrame(drawAnimPreview);
  requestAnimationFrame(drawAtlasPreview);
  if (gitEnabled) loadStudioDocuments();
});
