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
const ASSET_RAW_BASE =
  'https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/content/assets/files/';

const ASSET_SLOTS = [
  // Maps & Worlds
  {id: 'world.city_main.bg', cat: 'maps', type: 'image', size: '1024×1024', preview: 'images/city_main_bg.png', en: 'Main City Island', ar: 'جزيرة المدينة الرئيسية', prompt: 'Centered 2.5D oblique top-down circular floating dark-fantasy obsidian stone city island, cyan arcane rune plaza, gothic guild hall left, ember forge right, northern gate arch, transparent alpha background, no characters, no text'},
  {id: 'world.wilderness_north.bg', cat: 'maps', type: 'image', size: '1024×768', en: 'Northern Wilderness', ar: 'البرية الشمالية', prompt: 'Centered 2.5D oblique top-down oval dark-fantasy wilderness clearing, moss and ashen soil, dirt trail, ancient pines and standing stones, transparent alpha outside oval, no characters, no text'},
  // Props & Structures
  {id: 'prop.hub_portal', cat: 'props', type: 'image', size: '384×512', preview: 'images/dungeon_gate.png', en: 'Dungeon Gate Portal', ar: 'بوابة الزنازين', prompt: 'Centered 2.5D dark-fantasy obsidian stone arch portal with swirling violet and cyan energy vortex, floating rune shards, transparent alpha background, no text'},
  {id: 'prop.building', cat: 'props', type: 'image', size: '512×512', en: 'Building (Default)', ar: 'مبنى (افتراضي)', prompt: '2.5D oblique isometric dark-fantasy gothic stone building with slate roof and amber windows, transparent alpha background, no text'},
  {id: 'prop.gateArch', cat: 'props', type: 'image', size: '384×384', en: 'Gate Arch (Default)', ar: 'قوس بوابة (افتراضي)', prompt: '2.5D oblique dark-fantasy carved obsidian stone archway with glowing cyan runes, transparent alpha background, no text'},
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
  {id: 'enemy.frostElf', cat: 'monsters', type: 'image', size: '256×320', en: 'Frost Lancer (B)', ar: 'رمّاح الجليد (B)', prompt: '2.5D dark-fantasy tall pale ice elf warrior holding a glowing frost spear, transparent alpha background, no text'},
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
  {id: 'sfx.slash', cat: 'audio', type: 'audio', size: 'WAV <200KB', en: 'SFX: Slash', ar: 'صوت: ضربة السيف', prompt: 'Crisp fast dark-fantasy blade slash whoosh WAV sound effect'},
  {id: 'sfx.crit', cat: 'audio', type: 'audio', size: 'WAV <200KB', en: 'SFX: Critical Hit', ar: 'صوت: ضربة حرجة', prompt: 'Sharp metallic critical hit impact chime WAV sound effect'},
  {id: 'sfx.dash', cat: 'audio', type: 'audio', size: 'WAV <200KB', en: 'SFX: Shadow Step', ar: 'صوت: خطوة الظل', prompt: 'Quick airy shadow dash teleport whoosh WAV sound effect'},
  {id: 'sfx.domain', cat: 'audio', type: 'audio', size: 'WAV <300KB', en: 'SFX: Monarch Domain', ar: 'صوت: نطاق الملك', prompt: 'Deep booming dark arcane shockwave burst WAV sound effect'},
  {id: 'sfx.arise', cat: 'audio', type: 'audio', size: 'WAV <400KB', en: 'SFX: ARISE', ar: 'صوت: انهض', prompt: 'Eerie rising spectral choir chord with bass swell WAV sound effect'},
  {id: 'sfx.level_up', cat: 'audio', type: 'audio', size: 'WAV <400KB', en: 'SFX: Level Up', ar: 'صوت: ترقية المستوى', prompt: 'Heroic crystalline level-up fanfare chime WAV sound effect'}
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
    rank_c:                  {en: 'Lizardman Swamp',   ar: 'مستنقع السحالي'},
    rank_b:                  {en: 'Ice Elf Tundra',    ar: 'تندرا الجان الجليدي'},
    rank_a:                  {en: 'Demon Castle',      ar: 'قلعة الشياطين'},
    rank_s:                  {en: 'Shadow Citadel',    ar: 'قلعة الظلال'},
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

const ANIM_STATES = ['', 'idle', 'walk', 'attack', 'dash', 'hit', 'death'];
const isActorSlot = slot => slot.cat === 'characters' || slot.cat === 'monsters' || slot.cat === 'shadows';
const activeSlotKey = () => {
  const slot = slotById(selectedAssetId);
  return isActorSlot(slot) && selectedAnimState ? `${slot.id}.${selectedAnimState}` : slot.id;
};

let catalogData = structuredClone(DEFAULT_CATALOG);
let catalogTab = 'gates';
let localeData = structuredClone(DEFAULT_LOCALE);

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

const BASE_ANIM_SUFFIXES = new Set(['idle', 'walk', 'attack', 'dash', 'hit', 'death', 'cast']);

function allAssetSlots() {
  const known = new Set(ASSET_SLOTS.map(s => s.id));
  const extra = [];
  for (const key of Object.keys(assetManifest.assets || {})) {
    if (known.has(key)) continue;
    const parts = key.split('.');
    if (parts.length === 4 && parts[0] === 'char' && parts[1] === 'hunter' && !BASE_ANIM_SUFFIXES.has(parts[3])) {
      extra.push({
        id: key,
        cat: 'characters',
        type: 'image',
        size: '256×256',
        en: `Outfit: ${parts[2]} / ${parts[3]}`,
        ar: `زي: ${parts[2]} / ${parts[3]}`,
        prompt: `2.5D dark-fantasy hunter (${parts[2]}) wearing ${parts[3].replace(/_/g, ' ')}, transparent alpha background, no text`,
        custom: true
      });
    }
  }
  return [...ASSET_SLOTS, ...extra];
}

function slotById(id) {
  return allAssetSlots().find(s => s.id === id) ?? ASSET_SLOTS[0];
}

function slotName(slot) {
  return arabic ? slot.ar : slot.en;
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

function refreshStudio() {
  const studio = isStudioMode();
  $('stage').hidden = studio;
  $('toolbar-world').hidden = studio;
  $('assets-panel').hidden = mode !== 'assets';
  $('catalogs-panel').hidden = mode !== 'catalogs';
  $('assets-tree').hidden = mode !== 'assets';
  $('assets-inspector').hidden = mode !== 'assets';
  $('catalogs-tree').hidden = mode !== 'catalogs';
  $('catalogs-inspector').hidden = mode !== 'catalogs';
  $('studio-state').hidden = !studio || !$('studio-state').textContent;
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

function renderAssetsStudio() {
  const grid = $('asset-grid');
  const q = assetQuery.trim().toLowerCase();
  const filtered = allAssetSlots().filter(s => {
    if (assetCategory !== 'all' && s.cat !== assetCategory) return false;
    if (!q) return true;
    return s.id.toLowerCase().includes(q) ||
      s.en.toLowerCase().includes(q) ||
      s.ar.includes(q);
  });
  grid.replaceChildren();
  for (const slot of filtered) {
    const card = document.createElement('button');
    card.type = 'button';
    card.className = 'asset-card';
    card.setAttribute('aria-pressed', slot.id === selectedAssetId);
    const pending = pendingUploads.get(slot.id);
    const attached = assetManifest.assets[slot.id];
    const hasFile = attached && typeof attached.file === 'string' && attached.file.length > 0 && (attached.bytes ?? 0) > 0;
    const thumbSrc = pending?.dataUrl ??
      (hasFile ? ASSET_RAW_BASE + attached.file.replace(/^content\/assets\/files\//, '') : slot.preview);
    const media = slot.type === 'audio'
      ? `<div class="asset-audio-badge">♪</div>`
      : (thumbSrc
          ? `<img src="${htmlText(thumbSrc)}" alt="" loading="lazy">`
          : `<div class="asset-empty-badge">+</div>`);
    const badge = pending
      ? `<span class="asset-tag pending">${tr('Staged', 'جاهز')}</span>`
      : (hasFile
          ? `<span class="asset-tag live">GitHub</span>`
          : (slot.preview ? `<span class="asset-tag built">${tr('Built-in', 'مدمج')}</span>` : ''));
    card.innerHTML = `<div class="asset-thumb checker">${media}${badge}</div>
      <div class="asset-meta"><strong>${htmlText(slotName(slot))}</strong><code>${htmlText(slot.id)}</code></div>`;
    card.onclick = () => {
      selectedAssetId = slot.id;
      renderAssetsStudio();
    };
    grid.append(card);
  }
  renderAssetInspector();
}

const STYLE_LOCK_PREFIX =
  'Solo Leveling inspired dark-fantasy 2.5D mobile RPG art, cohesive obsidian slate & charcoal palette with crisp spectral cyan (#38BDF8), arcane violet (#A855F7), and ember gold (#F59E0B) rim lighting, clean game-ready painted cel-shading, zero UI, zero text, zero watermark. ';

function currentPromptFor(slot) {
  const entry = ensureAssetEntry(activeSlotKey());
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
    const cfg = catalogData?.enemies?.[kind];
    if (cfg) {
      parts.push(
        `LIVE MONSTER CONFIG: archetype "${cfg.type}" (HP ${cfg.baseHp}, DMG ${cfg.baseDmg}, speed ${cfg.speed}), in-game display scale ${scale.toFixed(2)}x, ground anchor (${entry.anchorX ?? 0.5}, ${entry.anchorY ?? 0.85}).`
      );
    }
  } else if (isActorSlot(slot) || slot.cat === 'props') {
    const activeObj = typeof active === 'function' && typeof selected === 'string'
      ? active()?.objects?.[selected]
      : null;
    const objRot = activeObj && !Array.isArray(activeObj) ? Number(activeObj.rotation || 0) : 0;
    const rotNote = slot.cat === 'props' && objRot !== 0
      ? `, scene orientation ${objRot}°`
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
  }

  const body = parts.join(' ');
  return $('asset-style-lock')?.checked ? STYLE_LOCK_PREFIX + body : body;
}

function updateAssetVisualTransform(entry) {
  const s = Math.max(0.25, Math.min(2.2, Number(entry.scale ?? 1.0)));
  const imgEl = $('asset-preview-img');
  const animCanvas = $('asset-anim-canvas');
  const cross = $('asset-crosshair');
  const handle = $('asset-scale-handle');
  const ref = $('asset-zone-ref');
  if (imgEl) imgEl.style.transform = `scale(${s})`;
  if (animCanvas) animCanvas.style.transform = `scale(${s})`;
  if (cross) {
    cross.style.left = ((entry.anchorX ?? 0.5) * 100) + '%';
    cross.style.top = ((entry.anchorY ?? 0.85) * 100) + '%';
  }
  const showRef = !imgEl?.hidden || !animCanvas?.hidden;
  if (handle) handle.hidden = !showRef;
  if (ref) ref.hidden = !showRef;
}

async function processStagedImage(modeKind) {
  const slot = slotById(selectedAssetId);
  const slotKey = activeSlotKey();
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
  pendingUploads.set(slotKey, {file: pending.file, dataUrl, base64, sha256, bytes: blob.size, ext: outExt});
  status(tr(
    `Updated ${slotKey} → ${(blob.size / 1024).toFixed(1)} KB (.${outExt})`,
    `تم تحسين ${slotKey} ← ${(blob.size / 1024).toFixed(1)} KB (.${outExt})`
  ));
  renderAssetsStudio();
}

function renderAssetInspector() {
  const slot = slotById(selectedAssetId);
  const slotKey = activeSlotKey();
  const entry = ensureAssetEntry(slotKey);
  const sheet = entry.spriteSheet ?? {columns: 1, rows: 1, frameCount: 1, fps: 10, loop: true};
  const pending = pendingUploads.get(slotKey);
  const supportsAnim = isActorSlot(slot) || slot.cat === 'vfx';

  $('asset-title').textContent = slotName(slot);
  $('asset-id').textContent = `${slotKey} · ${slot.size}`;
  $('asset-anim-wrap').hidden = !isActorSlot(slot);
  $('asset-anim-state').value = isActorSlot(slot) ? selectedAnimState : '';
  $('asset-sheet-wrap').hidden = !supportsAnim;
  $('asset-cols').value = sheet.columns ?? 1;
  $('asset-rows').value = sheet.rows ?? 1;
  $('asset-frames').value = sheet.frameCount ?? 1;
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
    Array.isArray(baseEntry?.spriteSheet?.stateFrames?.[selectedAnimState]) &&
    baseEntry.spriteSheet.stateFrames[selectedAnimState].length > 0 &&
    !(assetManifest.assets[slotKey]?.bytes > 0) &&
    !pendingUploads.has(slotKey);
  const effectiveKey = baseHasMasterState ? slot.id : slotKey;
  const effectiveEntry = baseHasMasterState ? baseEntry : entry;
  const effectiveSheet = effectiveEntry.spriteSheet ?? sheet;
  const attached = assetManifest.assets[effectiveKey];
  const hasFile = attached && typeof attached.file === 'string' && attached.file.length > 0 && (attached.bytes ?? 0) > 0;
  const src = pending?.dataUrl ??
    (baseHasMasterState && pendingUploads.has(slot.id)
      ? pendingUploads.get(slot.id).dataUrl
      : (hasFile ? ASSET_RAW_BASE + attached.file.replace(/^content\/assets\/files\//, '') : (selectedAnimState ? '' : slot.preview)));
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
  $('asset-master-open').hidden = !isActorSlot(slot);
  $('asset-publish').disabled = !pending && !attached;
  $('asset-export-file').hidden = !pending;
  updateAssetVisualTransform(entry);
}

function drawAnimPreview(now) {
  requestAnimationFrame(drawAnimPreview);
  if (mode !== 'assets') return;
  const canvasEl = $('asset-anim-canvas');
  if (!canvasEl || canvasEl.hidden || !animImage || !animImage.complete || !animImage.naturalWidth) return;
  const slot = slotById(selectedAssetId);
  const slotKey = activeSlotKey();
  const baseEntry = assetManifest.assets[slot.id];
  const masterFrames = (selectedAnimState &&
    isActorSlot(slot) &&
    !(assetManifest.assets[slotKey]?.bytes > 0) &&
    !pendingUploads.has(slotKey))
    ? baseEntry?.spriteSheet?.stateFrames?.[selectedAnimState]
    : null;
  const useMasterSlice = Array.isArray(masterFrames) && masterFrames.length > 0;
  const entry = useMasterSlice ? baseEntry : ensureAssetEntry(slotKey);
  const sheet = entry.spriteSheet ?? {columns: 1, rows: 1, frameCount: 1, fps: 10, loop: true};
  const cols = Math.max(1, Number(sheet.columns) || 1);
  const rows = Math.max(1, Number(sheet.rows) || 1);
  const total = useMasterSlice
    ? masterFrames.length
    : Math.max(1, Math.min(cols * rows, Number(sheet.frameCount) || 1));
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
  const c2 = canvasEl.getContext('2d');
  c2.clearRect(0, 0, canvasEl.width, canvasEl.height);
  const fit = Math.min((canvasEl.width * 0.9) / fw, (canvasEl.height * 0.9) / fh);
  const dw = fw * fit, dh = fh * fit;
  c2.drawImage(animImage, col * fw, row * fh, fw, fh, (canvasEl.width - dw) / 2, (canvasEl.height - dh) / 2, dw, dh);
}

async function stageAssetFile(file) {
  const slot = slotById(selectedAssetId);
  const slotKey = activeSlotKey();
  if (!file) return;
  if (file.size < 1) {
    return status(tr('File is empty.', 'الملف فارغ.'), true);
  }
  if (file.size > STUDIO_ASSET_BYTES) {
    return status(tr('File exceeds 4 MB limit.', 'الملف يتجاوز حد 4 ميجابايت.'), true);
  }
  const ext = (file.name.split('.').pop() || '').toLowerCase();
  const validExt = slot.type === 'audio' ? ['wav'] : ['png', 'webp', 'jpg', 'jpeg'];
  if (!validExt.includes(ext)) {
    return status(tr(`Expected ${validExt.join('/')} file.`, `المطلوب ملف ${validExt.join('/')}`), true);
  }
  const buf = await file.arrayBuffer();
  const sha256 = bytesToHex(await crypto.subtle.digest('SHA-256', buf));
  const base64 = arrayBufferToBase64(buf);
  const dataUrl = `data:${file.type || (slot.type === 'audio' ? 'audio/wav' : 'image/png')};base64,${base64}`;
  pendingUploads.set(slotKey, {file, dataUrl, base64, sha256, bytes: file.size, ext});
  // Auto-detect horizontal sprite strips (e.g. 4x1) so users don't have to guess Cols/Frames.
  if (slot.type !== 'audio' && (isActorSlot(slot) || slot.cat === 'vfx')) {
    const probe = new Image();
    await new Promise(res => { probe.onload = res; probe.onerror = res; probe.src = dataUrl; });
    if (probe.naturalWidth > 0 && probe.naturalHeight > 0) {
      const ratio = probe.naturalWidth / probe.naturalHeight;
      const entry = ensureAssetEntry(slotKey);
      if (!entry.spriteSheet || (entry.spriteSheet.columns === 1 && entry.spriteSheet.rows === 1)) {
        if (ratio >= 2.5) {
          const cols = Math.max(2, Math.min(12, Math.round(ratio)));
          entry.spriteSheet = {columns: cols, rows: 1, frameCount: cols, fps: 10, loop: true};
          assetManifest.assets[slotKey] = entry;
          animFrame = 0;
        }
      }
    }
  }
  status(tr(`Staged ${slotKey} (${(file.size / 1024).toFixed(1)} KB). Ready to publish.`, `تم تجهيز ${slotKey}. جاهز للنشر.`));
  renderAssetsStudio();
}

function studioDocument(kind) {
  if (kind === 'catalog') return catalogData;
  if (kind === 'locale') return localeData;
  if (kind === 'engine' && typeof engineData !== 'undefined') return engineData;
  return assetManifest;
}

function studioMessage(text, error = false) {
  const state = $('studio-state');
  state.hidden = mode === 'scene' || mode === 'collision' || mode === 'gameplay';
  state.textContent = text;
  state.classList.toggle('error', error);
  status(text, error);
}

const studioDefaults = {
  assets: structuredClone(assetManifest),
  catalog: DEFAULT_CATALOG,
  locale: DEFAULT_LOCALE
};

function hasStudioEdits() {
  if (pendingUploads.size) return true;
  return Object.keys(STUDIO_PATHS).some(kind =>
    JSON.stringify(studioDocument(kind)) !== JSON.stringify(
      studioBases.get(kind)?.data ??
      (kind === 'engine' && typeof DEFAULT_ENGINE_DATA !== 'undefined' ? DEFAULT_ENGINE_DATA : studioDefaults[kind])
    ));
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
  for (const item of tree.tree) {
    if (item.type === 'blob' && item.path.startsWith('content/')) {
      files.set(item.path, gitSha(item.sha));
    }
  }
  return {sha: gitSha(tree.sha), files};
}

async function readStudioDocument(kind, sha) {
  const blob = await studioGit('blobs/' + sha);
  if (blob.sha !== sha || blob.encoding !== 'base64' ||
      !Number.isInteger(blob.size) || blob.size < 1 || blob.size > STUDIO_MAX_BYTES) {
    throw Error(tr('Invalid content blob.', 'ملف المحتوى غير صالح.'));
  }
  const bytes = Uint8Array.from(atob(blob.content), c => c.charCodeAt(0));
  if (bytes.length !== blob.size) throw Error(tr('Incomplete download.', 'التنزيل غير مكتمل.'));
  const data = JSON.parse(new TextDecoder('utf-8', {fatal: true}).decode(bytes));
  const isRecord = value => value && typeof value === 'object' && !Array.isArray(value);
  if (kind === 'engine' && isRecord(data)) {
    // The Android schema allows sparse overrides. Empty sections keep compiled
    // defaults intact when editing a file created outside the Builder.
    for (const key of ['prefabs', 'skills', 'waves', 'systemMessages', 'quests']) {
      if (!Object.hasOwn(data, key)) data[key] = Array.isArray(DEFAULT_ENGINE_DATA[key]) ? [] : {};
    }
  }
  const invalidShape = (kind === 'assets' && !isRecord(data?.assets)) ||
    (kind === 'locale' && !isRecord(data?.strings)) ||
    (kind === 'engine' && (!isRecord(data?.prefabs) || !isRecord(data?.skills) ||
      !isRecord(data?.waves) || !Array.isArray(data?.systemMessages) || !Array.isArray(data?.quests)));
  if (data?.schemaVersion !== 1 || !Number.isInteger(data.revision) ||
      data.revision < 1 || data.revision > 2147483647 ||
      invalidShape) {
    throw Error(tr('Unsupported content version.', 'إصدار محتوى غير مدعوم.'));
  }
  return data;
}

async function loadStudioDocuments() {
  const panels = ['assets', 'catalogs'].flatMap(name =>
    ['tree', 'panel', 'inspector'].map(area => $(name + '-' + area)));
  for (const id of ['engine-tree', 'engine-inspector', 'prefabs-panel', 'waves-panel', 'quests-panel']) {
    if ($(id)) panels.push($(id));
  }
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
    for (const panel of panels) panel.inert = false;
  }
}

function assetCandidate(base, slotKey, pending, draft) {
  // Publish only this slot and the strips superseded by its master sheet.
  const data = structuredClone(base.data);
  const {entry, retiredStrips} = draft;
  if (pending) {
    if (!/^[a-z][a-z0-9_]*(\.[a-z0-9_]+){1,5}$/.test(slotKey) ||
        !/^[a-f0-9]{64}$/.test(pending.sha256) ||
        !/^(png|webp|jpe?g|wav)$/.test(pending.ext) ||
        !Number.isInteger(pending.bytes) || pending.bytes < 1 || pending.bytes > STUDIO_ASSET_BYTES) {
      throw Error(tr('Invalid staged file.', 'الملف المجهّز غير صالح.'));
    }
    entry.file = 'content/assets/files/' + slotKey + '.' + pending.sha256 + '.' + pending.ext;
    entry.sha256 = pending.sha256;
    entry.bytes = pending.bytes;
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
  const draft = studioDocument(kind);
  draft.revision = data.revision;
  if (kind === 'assets') {
    const entry = data.assets[slotKey];
    // Keep edits made during upload, including a newly staged replacement.
    const local = draft.assets[slotKey] ??= structuredClone(entry);
    Object.assign(local, {file: entry.file, bytes: entry.bytes, updatedAt: entry.updatedAt});
    if (entry.sha256) local.sha256 = entry.sha256;
    if (pendingUploads.get(slotKey) === pending) pendingUploads.delete(slotKey);
    if (typeof studioImgCache !== 'undefined') studioImgCache.delete(slotKey);
    if (typeof draw === 'function') draw();
    if (mode === 'assets') renderAssetsStudio();
  } else if (kind === 'catalog') {
    $('catalog-rev').textContent = tr('Revision ', 'الإصدار ') + data.revision;
  } else if (kind === 'engine') {
    $('engine-rev').textContent = tr('Revision ', 'الإصدار ') + data.revision;
  }
  const more = hasStudioEdits()
    ? tr(' More edits remain in this tab.', ' توجد تعديلات أخرى في هذه الصفحة.') : '';
  studioMessage(tr('Published revision ', 'تم نشر الإصدار ') + data.revision + '.' + more);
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
  if (kind === 'locale') localeData = data;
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
    if (mode === 'catalogs') renderCatalogsStudio();
    if (typeof isEngineMode === 'function' && isEngineMode()) refreshEngineStudio();
    studioMessage(tr('Merged draft ready. Click Publish to commit.',
      'المسودة المدمجة جاهزة. اضغط نشر لحفظها.'));
  });
}

async function commitStudioDocument(kind, base) {
  const path = STUDIO_PATHS[kind];
  const slotKey = kind === 'assets' ? activeSlotKey() : null;
  const pending = pendingUploads.get(slotKey);
  let draft = structuredClone(studioDocument(kind));
  if (slotKey) {
    const entry = structuredClone(ensureAssetEntry(slotKey));
    const retiredStrips = Object.keys(entry.spriteSheet?.stateFrames ?? {})
      .map(state => slotKey + '.' + state)
      .filter(strip => !Object.hasOwn(assetManifest.assets, strip));
    draft = {entry, retiredStrips};
  }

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
  if (slotKey) {
    // Legacy media paths can be overwritten without touching the manifest.
    for (const {file} of Object.values(base.data.assets)) {
      if (base.files.get(file) !== current.files.get(file)) throw studioConflict();
    }
  }
  const data = slotKey ? assetCandidate(base, slotKey, pending, draft) : draft;
  if (slotKey && !pending && !current.files.has(data.assets[slotKey].file)) {
    throw Error(tr('The media file is missing. Stage a replacement.', 'ملف الوسائط مفقود. اختر ملفًا بديلًا.'));
  }
  data.revision = base.sha ? base.data.revision + 1 : 1;
  if (kind === 'engine') validateEngineDraft(data);
  const json = JSON.stringify(data, null, 2) + '\n';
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
    message: 'Publish ' + (slotKey ?? kind) + ' rev ' + data.revision,
    tree: gitSha(tree.sha), parents: [parent]
  });
  const sha = gitSha(commit.sha);
  for (const file of changes) current.files.set(file.path, file.sha);
  base.attempt = {changes, data, files: current.files, sha: manifest.sha, slotKey, pending};
  // Only this fast-forward makes the staged blobs visible to the Android feed.
  const updated = await studioGit('refs/heads/main', 'PATCH', {sha, force: false});
  if (updated.object?.sha !== sha) throw Error(tr('Unconfirmed commit.', 'لم يتم تأكيد الحفظ.'));
  acceptStudioCommit(kind, base.attempt);
}

async function publishStudio(kind) {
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
  if (!githubToken) return requestAccess(false, () => publishStudio(kind));
  studioPublishing = true;
  studioMessage(tr('Publishing to GitHub…', 'جارٍ النشر على GitHub…'));
  try {
    await commitStudioDocument(kind, base);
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
  for (const btn of document.querySelectorAll('[data-cat-tab]')) {
    btn.setAttribute('aria-pressed', btn.dataset.catTab === catalogTab);
  }
  for (const name of ['gates', 'enemies', 'loot', 'skills', 'locale']) {
    const pane = $('cat-pane-' + name);
    if (pane) pane.hidden = name !== catalogTab;
  }

  const gatesBody = $('catalog-gates-body');
  gatesBody.replaceChildren();
  for (const [key, g] of Object.entries(catalogData.gates ?? {})) {
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(g.label)}</strong></td>
      <td><input type="number" min="0" max="200" data-g="${htmlText(key)}" data-f="unlockLevel" value="${htmlText(g.unlockLevel)}"></td>
      <td><input type="number" min="0" max="500" data-g="${htmlText(key)}" data-f="prevClears" value="${htmlText(g.prevClears)}"></td>
      <td><input type="number" min="1" max="15" data-g="${htmlText(key)}" data-f="waves" value="${htmlText(g.waves)}"></td>
      <td><input type="number" min="0" max="100" step="0.01" data-g="${htmlText(key)}" data-f="mythicPct" value="${htmlText(g.mythicPct)}" title="${tr('Metadata only — live Mythic odds are in Loot & Forge.', 'للعرض فقط — نسب الميثك الفعلية في تبويب الغنائم والحدادة.')}"></td>`;
    gatesBody.append(trEl);
  }
  const enemiesBody = $('catalog-enemies-body');
  enemiesBody.replaceChildren();
  for (const [key, e] of Object.entries(catalogData.enemies ?? {})) {
    const slot = ASSET_SLOTS.find(s => s.id === 'enemy.' + key);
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
  const rarities = ['common', 'uncommon', 'rare', 'epic', 'legendary', 'mythic'];
  for (const [key, row] of Object.entries(oddsMap)) {
    const sum = rarities.reduce((acc, r) => acc + Number(row[r] ?? 0), 0);
    const ok = Math.abs(sum - 100) < 0.05;
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(key.toUpperCase())}</strong></td>` +
      rarities.map(r => `<td><input type="number" min="0" max="100" step="0.01" data-o="${htmlText(key)}" data-r="${r}" value="${htmlText(row[r] ?? 0)}"></td>`).join('') +
      `<td style="color:${ok ? '#4ade80' : '#f87171'};font-weight:700">${sum.toFixed(2)}%</td>`;
    oddsBody.append(trEl);
  }
  const forgeBody = $('catalog-forge-body');
  const forgeMap = catalogData.forge ?? DEFAULT_CATALOG.forge;
  forgeBody.replaceChildren();
  for (const [rarity, cost] of Object.entries(forgeMap)) {
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(rarity)}</strong></td>
      <td><input type="number" min="1" max="10000" data-fg="${htmlText(rarity)}" data-f="shards" value="${htmlText(cost.shards)}"></td>
      <td><input type="number" min="1" max="500000" data-fg="${htmlText(rarity)}" data-f="gold" value="${htmlText(cost.gold)}"></td>`;
    forgeBody.append(trEl);
  }
  const skillsBody = $('catalog-skills-body');
  const skillsMap = catalogData.skills ?? DEFAULT_CATALOG.skills;
  skillsBody.replaceChildren();
  for (const [node, cfg] of Object.entries(skillsMap)) {
    const isMetaPerRank = node === 'monarchWill';
    const metaTitle = isMetaPerRank
      ? ` title="${tr('Metadata only — Monarch Will uses maxRank (+1 shadow per 3 ranks).', 'للعرض فقط — إرادة الملك تستخدم الحد الأقصى (+1 ظل لكل 3 رتب).')}"`
      : '';
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td><strong>${htmlText(node)}</strong>${isMetaPerRank ? ` <small class="mono-note">${tr('(per-rank meta)', '(بيانات فقط)')}</small>` : ''}</td>
      <td><input type="number" min="1" max="50" data-sk="${htmlText(node)}" data-f="maxRank" value="${htmlText(cfg.maxRank)}"></td>
      <td><input type="number" min="0.1" max="100" step="0.1" data-sk="${htmlText(node)}" data-f="perRankPct" value="${htmlText(cfg.perRankPct)}"${metaTitle}></td>`;
    skillsBody.append(trEl);
  }
  const localeBody = $('catalog-locale-body');
  localeBody.replaceChildren();
  for (const [key, pair] of Object.entries(localeData.strings)) {
    const missing = !pair.en?.trim() || !pair.ar?.trim();
    const trEl = document.createElement('tr');
    trEl.innerHTML = `<td style="color:${missing ? '#fbbf24' : 'inherit'}"><code>${htmlText(key)}</code></td>
      <td><input type="text" dir="ltr" data-loc="${htmlText(key)}" data-lang="en" value="${htmlText(pair.en ?? '')}"></td>
      <td><input type="text" dir="rtl" data-loc="${htmlText(key)}" data-lang="ar" value="${htmlText(pair.ar ?? '')}"></td>`;
    localeBody.append(trEl);
  }
  $('catalog-rev').textContent = tr(`Revision ${catalogData.revision}`, `الإصدار ${catalogData.revision}`);
}

function wireStudioEvents() {
  $('asset-search').oninput = e => {
    assetQuery = e.target.value;
    renderAssetsStudio();
  };
  for (const btn of document.querySelectorAll('[data-asset-cat]')) {
    btn.onclick = () => {
      assetCategory = btn.dataset.assetCat;
      for (const b of document.querySelectorAll('[data-asset-cat]')) {
        b.setAttribute('aria-pressed', b === btn);
      }
      renderAssetsStudio();
    };
  }
  $('asset-upload-btn').onclick = () => $('asset-file').click();
  $('asset-file').onchange = e => stageAssetFile(e.target.files?.[0]);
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
      const key = activeSlotKey();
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
    const rect = $('asset-dropzone').getBoundingClientRect();
    const move = ev => {
      const ax = Math.max(0, Math.min(1, (ev.clientX - rect.left) / rect.width));
      const ay = Math.max(0, Math.min(1, (ev.clientY - rect.top) / rect.height));
      const key = activeSlotKey();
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
      const key = activeSlotKey();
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
  };
  $('asset-anim-state').onchange = e => {
    selectedAnimState = e.target.value;
    animFrame = 0;
    renderAssetInspector();
  };
  for (const id of ['asset-cols', 'asset-rows', 'asset-frames', 'asset-fps', 'asset-loop']) {
    $(id).oninput = () => {
      const key = activeSlotKey();
      const entry = ensureAssetEntry(key);
      entry.spriteSheet = {
        ...entry.spriteSheet,
        columns: Math.max(1, Number($('asset-cols').value) || 1),
        rows: Math.max(1, Number($('asset-rows').value) || 1),
        frameCount: Math.max(1, Number($('asset-frames').value) || 1),
        fps: Math.max(1, Number($('asset-fps').value) || 10),
        loop: $('asset-loop').checked,
        ...(selectedAnimState ? {state: selectedAnimState} : {})
      };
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
      status(tr('AI prompt copied to clipboard!', 'تم نسخ وصف توليد الصورة!'));
    } catch {
      $('asset-prompt').select();
      status(tr('Prompt selected — press Ctrl+C.', 'تم تحديد النص — اضغط Ctrl+C.'));
    }
  };
  $('asset-publish').onclick = () => publishStudio('assets');
  $('asset-export-file').onclick = () => {
    const key = activeSlotKey();
    const pending = pendingUploads.get(key);
    if (!pending) return;
    const link = document.createElement('a');
    link.download = key + '.' + pending.ext;
    link.href = pending.dataUrl;
    link.click();
  };
  $('asset-add-variant').onclick = () => {
    const cur = slotById(selectedAssetId);
    const cls = cur.id.startsWith('char.hunter.') ? cur.id.split('.')[2] : 'novice';
    const raw = prompt(
      tr(
        `Outfit / variant ID for "${cls}" (lowercase a-z, 0-9, _ — e.g. armor_mythic, weapon_legendary, shadow_suit):`,
        `معرّف الزي/الهيئة لـ "${cls}" (أحرف إنجليزية صغيرة وشرطة سفلية مثل armor_mythic أو shadow_suit):`
      ),
      'armor_rare'
    );
    if (!raw) return;
    const slug = raw.trim().toLowerCase().replace(/[^a-z0-9_]/g, '_');
    if (!/^[a-z][a-z0-9_]{1,23}$/.test(slug) || BASE_ANIM_SUFFIXES.has(slug)) {
      return status(tr('Invalid variant ID. Use 2–24 lowercase letters/numbers/underscore.', 'معرّف غير صالح. استخدم 2–24 حرفاً إنجليزياً صغيراً أو رقماً أو شرطة سفلية.'), true);
    }
    const newId = `char.hunter.${cls}.${slug}`;
    assetManifest.assets[newId] ??= {
      file: '',
      bytes: 0,
      anchorX: 0.5,
      anchorY: 0.85,
      scale: 1.0
    };
    selectedAssetId = newId;
    selectedAnimState = '';
    assetCategory = 'characters';
    renderAssetsStudio();
    status(tr(`Created outfit slot ${newId}. Upload its sheet & publish.`, `تم إنشاء خانة الزي ${newId}. ارفع صورته وانشره.`));
  };
  $('asset-master-open').onclick = openMasterSheetPicker;
  $('atlas-close-btn').onclick = () => $('master-sheet-dialog').close();
  $('atlas-cols').oninput = renderMasterSheetGrid;
  $('atlas-rows').oninput = renderMasterSheetGrid;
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
    if (!/^[a-z_]{2,24}$/.test(id)) {
      return status(tr('Use 2–24 lowercase letters and underscore only.', 'استخدم 2–24 حرفاً إنجليزياً صغيراً أو _ فقط.'), true);
    }
    if (!atlasStatesList().some(s => s.id === id)) {
      atlasCustomStates.push(id);
    }
    atlasActiveState = id;
    atlasStateFrames[id] ??= [];
    atlasStateConfig[id] ??= {fps: 12, loop: false};
    renderMasterSheetGrid();
  };
  $('atlas-state-fps').oninput = () => {
    const fps = Math.max(1, Math.min(60, Number($('atlas-state-fps').value) || 10));
    atlasStateConfig[atlasActiveState] = {
      fps,
      loop: $('atlas-state-loop').checked
    };
  };
  $('atlas-state-loop').onchange = () => {
    const fps = Math.max(1, Math.min(60, Number($('atlas-state-fps').value) || 10));
    atlasStateConfig[atlasActiveState] = {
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
    atlasStateFrames[atlasActiveState] = list;
    renderMasterSheetGrid();
  };
  $('atlas-clear-state').onclick = () => {
    delete atlasStateFrames[atlasActiveState];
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
      await stageAssetFile(file);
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
    const rowDesc = states.map((st, idx) => `Row ${idx + 1}: ${st.en.toUpperCase()} (${cols} frames)`).join('. ');
    const prompt = `${STYLE_LOCK_PREFIX}${slot.prompt}. ONE SINGLE MASTER SPRITE SHEET arranged in an invisible ${cols} columns × ${rows} rows layout (equal spacing, NO grid lines, NO borders, NO frames, NO boxes, NO dashed lines, pure transparent alpha background, consistent proportions & boot baseline). ${rowDesc}. Face RIGHT.`;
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
    for (const [k, v] of Object.entries(atlasStateFrames)) {
      if (Array.isArray(v) && v.length > 0) {
        cleaned[k] = v;
        if (atlasStateConfig[k]) cleanedCfg[k] = atlasStateConfig[k];
      }
    }
    entry.spriteSheet = {
      columns: cols,
      rows,
      frameCount: cols * rows,
      fps: Math.max(1, Number($('asset-fps').value) || 10),
      loop: true,
      stateFrames: cleaned,
      ...(Object.keys(cleanedCfg).length > 0 ? {stateConfig: cleanedCfg} : {})
    };
    assetManifest.assets[baseKey] = entry;
    // Remove legacy per-action strips for any state now defined in the master sheet
    // so they never shadow the master sheet in-game or in the Inspector.
    const removed = [];
    for (const st of Object.keys(cleaned)) {
      const childKey = `${baseKey}.${st}`;
      if (assetManifest.assets[childKey]) {
        delete assetManifest.assets[childKey];
        pendingUploads.delete(childKey);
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
  $('asset-export-manifest').onclick = () => downloadJson('manifest.json', assetManifest);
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
    renderCatalogsStudio();
  };
  $('catalog-forge-body').oninput = e => {
    const t = e.target;
    if (!t.dataset.fg || !t.dataset.f) return;
    catalogData.forge ??= structuredClone(DEFAULT_CATALOG.forge);
    catalogData.forge[t.dataset.fg][t.dataset.f] = Number(t.value);
  };
  $('catalog-skills-body').oninput = e => {
    const t = e.target;
    if (!t.dataset.sk || !t.dataset.f) return;
    catalogData.skills ??= structuredClone(DEFAULT_CATALOG.skills);
    catalogData.skills[t.dataset.sk][t.dataset.f] = Number(t.value);
  };
  $('catalog-locale-body').oninput = e => {
    const t = e.target;
    if (!t.dataset.loc || !t.dataset.lang) return;
    localeData.strings[t.dataset.loc][t.dataset.lang] = t.value;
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
let atlasActiveState = 'idle';
let atlasStateFrames = {};
let atlasStateConfig = {};
let atlasCustomStates = [];

function atlasStatesList() {
  const known = new Set(ATLAS_STATES.map(s => s.id));
  const extraIds = new Set([
    ...atlasCustomStates,
    ...Object.keys(atlasStateFrames || {}).filter(k => !known.has(k)),
    ...Object.keys(atlasStateConfig || {}).filter(k => !known.has(k))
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
  const frames = atlasStateFrames[atlasActiveState] ?? [];
  if (!frames.length) return;
  const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
  const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
  const cfg = atlasStateConfig[atlasActiveState] ?? {
    fps: 10,
    loop: atlasActiveState === 'idle' || atlasActiveState === 'walk'
  };
  const pos = Math.floor((now / 1000) * Math.max(1, cfg.fps)) % frames.length;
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
  const pending = pendingUploads.get(baseKey);
  const hasFile = entry.file && entry.bytes > 0;
  const src = pending?.dataUrl ??
    (hasFile ? ASSET_RAW_BASE + entry.file.replace(/^content\/assets\/files\//, '') : '');
  if (!src) {
    return status(tr('Upload the base master sprite sheet image first.', 'ارفع صورة لوحة الحركات أولاً في الخانة الأساسية (Static).'), true);
  }
  $('atlas-img').src = src;
  $('atlas-cols').value = entry.spriteSheet?.columns > 1 ? entry.spriteSheet.columns : 4;
  $('atlas-rows').value = entry.spriteSheet?.rows > 1 ? entry.spriteSheet.rows : 6;
  atlasStateFrames = structuredClone(entry.spriteSheet?.stateFrames ?? {});
  atlasStateConfig = structuredClone(entry.spriteSheet?.stateConfig ?? {});
  atlasCustomStates = [];
  atlasActiveState = 'idle';
  renderMasterSheetGrid();
  $('master-sheet-dialog').showModal();
}

function renderMasterSheetGrid() {
  const cols = Math.max(1, Math.min(64, Number($('atlas-cols').value) || 4));
  const rows = Math.max(1, Math.min(64, Number($('atlas-rows').value) || 6));
  const states = atlasStatesList();
  if (!states.some(s => s.id === atlasActiveState)) atlasActiveState = 'idle';
  const statesWrap = $('atlas-states');
  statesWrap.replaceChildren();
  for (const st of states) {
    const count = (atlasStateFrames[st.id] ?? []).length;
    const wrap = document.createElement('span');
    wrap.className = 'atlas-state-wrap';
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'atlas-state-btn';
    btn.style.borderColor = st.color;
    btn.setAttribute('aria-pressed', st.id === atlasActiveState);
    btn.textContent = `${arabic ? st.ar : st.en} (${count})`;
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
        delete atlasStateFrames[st.id];
        delete atlasStateConfig[st.id];
        if (atlasActiveState === st.id) atlasActiveState = 'idle';
        renderMasterSheetGrid();
      };
      wrap.append(del);
    }
    statesWrap.append(wrap);
  }
  const activeMeta = states.find(s => s.id === atlasActiveState) ?? states[0];
  const cfg = atlasStateConfig[atlasActiveState] ?? {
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
    const activeList = atlasStateFrames[atlasActiveState] ?? [];
    const activePos = activeList.indexOf(i);
    if (activePos >= 0) {
      cell.style.background = activeMeta.color + '40';
      cell.style.borderColor = activeMeta.color;
      cell.innerHTML = `<span class="atlas-cell-badge" style="background:${activeMeta.color}">${activeMeta.en[0].toUpperCase()}${activePos + 1}</span>`;
    } else {
      for (const st of states) {
        const list = atlasStateFrames[st.id] ?? [];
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
      const list = atlasStateFrames[atlasActiveState] ??= [];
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
  requestAnimationFrame(drawAnimPreview);
  requestAnimationFrame(drawAtlasPreview);
  if (gitEnabled) loadStudioDocuments();
});
