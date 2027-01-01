"""Natural-language prompt analyzer and complete Shadow Gates asset taxonomy.

Supports all requested categories without forcing 16 directions onto static assets.
"""

from __future__ import annotations

import re
from typing import Any

ASSET_TAXONOMY: dict[str, dict[str, Any]] = {
    # Characters & Creatures
    "character": {"group": "Characters & Creatures", "manifest_prefix": "char", "default_size": [256, 256], "pivot": [0.5, 0.94], "default_anims": ["idle", "walk", "attack", "dash", "hit", "death"], "directions": 16, "supports_16dir": True},
    "npc": {"group": "Characters & Creatures", "manifest_prefix": "npc", "default_size": [256, 256], "pivot": [0.5, 0.94], "default_anims": ["idle", "walk"], "directions": 8, "supports_16dir": True},
    "enemy": {"group": "Characters & Creatures", "manifest_prefix": "enemy", "default_size": [256, 256], "pivot": [0.5, 0.94], "default_anims": ["idle", "walk", "attack", "hit", "death"], "directions": 16, "supports_16dir": True},
    "boss": {"group": "Characters & Creatures", "manifest_prefix": "enemy.boss", "default_size": [384, 384], "pivot": [0.5, 0.94], "default_anims": ["idle", "walk", "attack", "hit", "death"], "directions": 16, "supports_16dir": True},
    "creature": {"group": "Characters & Creatures", "manifest_prefix": "enemy", "default_size": [256, 256], "pivot": [0.5, 0.90], "default_anims": ["idle", "walk", "attack", "death"], "directions": 8, "supports_16dir": True},
    "undead": {"group": "Characters & Creatures", "manifest_prefix": "shadow", "default_size": [256, 256], "pivot": [0.5, 0.94], "default_anims": ["idle", "walk", "attack", "death"], "directions": 16, "supports_16dir": True},
    "flying": {"group": "Characters & Creatures", "manifest_prefix": "enemy", "default_size": [256, 256], "pivot": [0.5, 0.72], "default_anims": ["idle", "fly", "attack", "death"], "directions": 8, "supports_16dir": True},
    # Equipment & Inventory
    "weapon": {"group": "Equipment & Inventory", "manifest_prefix": "item.weapon", "default_size": [192, 192], "pivot": [0.5, 0.85], "default_anims": ["glow"], "directions": 1, "supports_16dir": False},
    "armor": {"group": "Equipment & Inventory", "manifest_prefix": "item.armor", "default_size": [192, 192], "pivot": [0.5, 0.50], "default_anims": [], "directions": 1, "supports_16dir": False},
    "accessory": {"group": "Equipment & Inventory", "manifest_prefix": "item.acc", "default_size": [128, 128], "pivot": [0.5, 0.50], "default_anims": ["pulse"], "directions": 1, "supports_16dir": False},
    "consumable": {"group": "Equipment & Inventory", "manifest_prefix": "item.pot", "default_size": [128, 128], "pivot": [0.5, 0.85], "default_anims": ["glow"], "directions": 1, "supports_16dir": False},
    "material": {"group": "Equipment & Inventory", "manifest_prefix": "item.mat", "default_size": [128, 128], "pivot": [0.5, 0.50], "default_anims": ["glow"], "directions": 1, "supports_16dir": False},
    "quest_item": {"group": "Equipment & Inventory", "manifest_prefix": "item.quest", "default_size": [128, 128], "pivot": [0.5, 0.50], "default_anims": ["pulse"], "directions": 1, "supports_16dir": False},
    "chest": {"group": "Equipment & Inventory", "manifest_prefix": "prop.chest", "default_size": [192, 192], "pivot": [0.5, 0.90], "default_anims": ["open_close", "glow"], "directions": 1, "supports_16dir": False},
    # Buildings & Architecture
    "building": {"group": "Buildings & Architecture", "manifest_prefix": "prop.bldg", "default_size": [512, 512], "pivot": [0.5, 0.92], "default_anims": [], "directions": 1, "supports_16dir": False},
    "dungeon": {"group": "Buildings & Architecture", "manifest_prefix": "prop.dungeon", "default_size": [512, 512], "pivot": [0.5, 0.92], "default_anims": ["glow"], "directions": 1, "supports_16dir": False},
    "ruin": {"group": "Buildings & Architecture", "manifest_prefix": "prop.ruin", "default_size": [384, 384], "pivot": [0.5, 0.90], "default_anims": [], "directions": 1, "supports_16dir": False},
    "bridge": {"group": "Buildings & Architecture", "manifest_prefix": "prop.bridge", "default_size": [512, 256], "pivot": [0.5, 0.70], "default_anims": [], "directions": 1, "supports_16dir": False},
    "gate": {"group": "Buildings & Architecture", "manifest_prefix": "prop.gate", "default_size": [384, 384], "pivot": [0.5, 0.92], "default_anims": ["pulse", "glow"], "directions": 1, "supports_16dir": False},
    "wall": {"group": "Buildings & Architecture", "manifest_prefix": "prop.wall", "default_size": [256, 256], "pivot": [0.5, 0.92], "default_anims": [], "directions": 1, "supports_16dir": False},
    "furniture": {"group": "Buildings & Architecture", "manifest_prefix": "prop.furn", "default_size": [192, 192], "pivot": [0.5, 0.88], "default_anims": [], "directions": 1, "supports_16dir": False},
    # Environment & Nature
    "tree": {"group": "Environment & Nature", "manifest_prefix": "prop.tree", "default_size": [384, 384], "pivot": [0.5, 0.94], "default_anims": ["sway"], "directions": 1, "supports_16dir": False},
    "bush": {"group": "Environment & Nature", "manifest_prefix": "prop.bush", "default_size": [192, 192], "pivot": [0.5, 0.90], "default_anims": ["sway"], "directions": 1, "supports_16dir": False},
    "rock": {"group": "Environment & Nature", "manifest_prefix": "prop.rock", "default_size": [256, 256], "pivot": [0.5, 0.88], "default_anims": [], "directions": 1, "supports_16dir": False},
    "mountain": {"group": "Environment & Nature", "manifest_prefix": "prop.cliff", "default_size": [512, 384], "pivot": [0.5, 0.92], "default_anims": [], "directions": 1, "supports_16dir": False},
    "water": {"group": "Environment & Nature", "manifest_prefix": "prop.water", "default_size": [256, 256], "pivot": [0.5, 0.50], "default_anims": ["water"], "directions": 1, "supports_16dir": False},
    "ground": {"group": "Environment & Nature", "manifest_prefix": "world.tile", "default_size": [512, 512], "pivot": [0.5, 0.50], "default_anims": [], "directions": 1, "supports_16dir": False},
    # Effects & Visual Elements
    "vfx_fire": {"group": "Effects & Visual Elements", "manifest_prefix": "vfx.fire", "default_size": [256, 256], "pivot": [0.5, 0.88], "default_anims": ["fire", "smoke"], "directions": 1, "supports_16dir": False},
    "vfx_magic": {"group": "Effects & Visual Elements", "manifest_prefix": "vfx.magic", "default_size": [256, 256], "pivot": [0.5, 0.50], "default_anims": ["pulse", "glow", "rotate"], "directions": 1, "supports_16dir": False},
    "vfx_weather": {"group": "Effects & Visual Elements", "manifest_prefix": "vfx.weather", "default_size": [256, 256], "pivot": [0.5, 0.50], "default_anims": ["float", "smoke"], "directions": 1, "supports_16dir": False},
    # Maps & World Components
    "tile": {"group": "Maps & World Components", "manifest_prefix": "world.tile", "default_size": [256, 256], "pivot": [0.5, 0.50], "default_anims": [], "directions": 1, "supports_16dir": False},
    "platform": {"group": "Maps & World Components", "manifest_prefix": "prop.plat", "default_size": [384, 256], "pivot": [0.5, 0.72], "default_anims": [], "directions": 1, "supports_16dir": False},
    "prop": {"group": "Maps & World Components", "manifest_prefix": "prop", "default_size": [256, 256], "pivot": [0.5, 0.90], "default_anims": [], "directions": 1, "supports_16dir": False},
}

KEYWORD_RULES: list[tuple[str, list[str]]] = [
    ("boss", ["boss", "sovereign", "monarch", "king", "lord", "overlord", "titan", "زعيم", "ملك"]),
    ("undead", ["shadow", "undead", "skeleton", "lich", "ghost", "wraith", "zombie", "ظل", "شبح"]),
    ("flying", ["dragon", "wyvern", "bat", "bird", "angel", "hawk", "wing", "flying", "تنين", "طائر"]),
    ("character", ["hunter", "hero", "player", "knight", "warrior", "assassin", "mage", "archer", "paladin", "صياد", "فارس", "بطل"]),
    ("npc", ["npc", "merchant", "villager", "blacksmith", "captain", "scout", "elder", "guard", "تاجر", "حداد"]),
    ("enemy", ["enemy", "monster", "goblin", "orc", "brute", "spider", "wolf", "serpent", "demon", "وحش", "غوبلن"]),
    ("creature", ["beast", "animal", "horse", "bear", "creature", "حيوان", "ذئب"]),
    ("weapon", ["sword", "blade", "axe", "bow", "dagger", "spear", "staff", "shield", "weapon", "سيف", "فأس", "قوس", "درع"]),
    ("armor", ["armor", "plate", "helmet", "helm", "boots", "cloak", "gauntlet", "درع", "خوذة"]),
    ("accessory", ["ring", "amulet", "necklace", "relic", "talisman", "crown", "خاتم", "تميمة"]),
    ("consumable", ["potion", "elixir", "flask", "scroll", "food", "heal", "mana", "جرعة"]),
    ("material", ["crystal", "ore", "gem", "stone", "rune", "essence", "shard", "جوهرة", "بلورة"]),
    ("quest_item", ["key", "letter", "artifact", "medallion", "relic", "مفتاح", "رسالة"]),
    ("chest", ["chest", "crate", "box", "coffer", "treasure", "صندوق", "كنز"]),
    ("gate", ["gate", "portal", "arch", "archway", "doorway", "بوابة", "قوس"]),
    ("dungeon", ["dungeon", "crypt", "vault", "keep", "citadel", "castle", "tower", "زنزانة", "برج", "قلعة"]),
    ("building", ["house", "hut", "shop", "tavern", "hall", "temple", "guild", "building", "بيت", "مبنى"]),
    ("ruin", ["ruin", "pillar", "column", "statue", "obelisk", "tomb", "أنقاض", "عمود", "تمثال"]),
    ("bridge", ["bridge", "dock", "pier", "جسر"]),
    ("wall", ["wall", "fence", "rampart", "stair", "جدار", "سور", "سلم"]),
    ("furniture", ["table", "chair", "bed", "shelf", "lamp", "torch", "brazier", "altar", "furniture", "طاولة", "كرسي"]),
    ("tree", ["tree", "pine", "oak", "willow", "palm", "forest", "شجرة", "نخلة"]),
    ("bush", ["bush", "grass", "flower", "herb", "vine", "shrub", "عشب", "زهرة", "شجيرة"]),
    ("mountain", ["mountain", "cliff", "peak", "ridge", "جبل", "منحدر"]),
    ("rock", ["rock", "boulder", "pebble", "crag", "صخرة", "حجر"]),
    ("water", ["water", "river", "waterfall", "lake", "pond", "fountain", "ماء", "نهر", "شلال", "نافورة"]),
    ("ground", ["ground", "road", "path", "sand", "snow", "lava", "mud", "ice", "cobblestone", "أرض", "طريق", "رمل", "ثلج", "حمم"]),
    ("vfx_fire", ["fire", "flame", "explosion", "ember", "inferno", "smoke", "نار", "انفجار", "دخان"]),
    ("vfx_magic", ["magic", "lightning", "spell", "aura", "slash", "beam", "poison", "healing", "blood", "سحر", "برق", "هالة"]),
    ("vfx_weather", ["fog", "mist", "rain", "storm", "snowfall", "wind", "ضباب", "مطر", "عاصفة"]),
    ("platform", ["platform", "ledge", "terrace", "منصة"]),
    ("tile", ["tile", "floor", "surface", "بلاطة"]),
]

PALETTE_KEYWORDS: dict[str, tuple[int, int, int]] = {
    "cyan": (42, 210, 255),
    "blue": (64, 138, 255),
    "ice": (118, 212, 255),
    "frost": (146, 224, 255),
    "violet": (162, 86, 255),
    "purple": (142, 68, 232),
    "shadow": (108, 52, 188),
    "crimson": (228, 42, 68),
    "red": (218, 48, 56),
    "fire": (255, 118, 36),
    "lava": (255, 88, 24),
    "gold": (244, 196, 68),
    "amber": (238, 158, 48),
    "green": (58, 178, 86),
    "poison": (112, 236, 72),
    "emerald": (44, 198, 132),
    "silver": (196, 206, 222),
    "obsidian": (38, 42, 58),
    "iron": (108, 118, 134),
    "stone": (118, 122, 132),
    "sand": (198, 162, 108),
    "wood": (122, 82, 48),
    "bone": (222, 214, 194),
    "white": (235, 240, 248),
    "dark": (48, 52, 72),
}

MATERIALS = ["obsidian", "steel", "iron", "gold", "silver", "stone", "wood", "crystal", "ice", "bone", "leather", "cloth", "magma", "energy"]


def classify_prompt(prompt: str, forced_category: str = "") -> dict[str, Any]:
    text = (prompt or "").strip()
    lower = text.lower()

    category = forced_category.strip().lower() if forced_category else ""
    if category not in ASSET_TAXONOMY:
        category = "prop"
        for cat, keywords in KEYWORD_RULES:
            if any(k in lower for k in keywords):
                category = cat
                break

    spec = ASSET_TAXONOMY[category]
    accent = (42, 210, 255)
    primary = (78, 88, 114)
    matched_colors: list[tuple[int, int, int]] = []
    for cname, rgb in PALETTE_KEYWORDS.items():
        if cname in lower:
            matched_colors.append(rgb)
    if matched_colors:
        primary = matched_colors[0]
        accent = matched_colors[1] if len(matched_colors) > 1 else matched_colors[0]
    elif category in ("tree", "bush"):
        primary, accent = (42, 112, 54), (92, 178, 84)
    elif category in ("vfx_fire",):
        primary, accent = (255, 112, 28), (255, 224, 96)
    elif category in ("undead", "boss"):
        primary, accent = (46, 36, 68), (168, 86, 255)
    elif category in ("rock", "mountain", "ruin", "wall"):
        primary, accent = (104, 108, 118), (146, 152, 168)
    elif category in ("consumable",):
        primary, accent = (212, 42, 68), (255, 148, 162)
    elif category in ("chest",):
        primary, accent = (128, 82, 42), (242, 196, 68)
    elif category in ("gate", "dungeon"):
        primary, accent = (58, 66, 86), (62, 214, 255)
    elif category in ("water",):
        primary, accent = (38, 128, 198), (138, 224, 255)

    materials = [m for m in MATERIALS if m in lower]
    if not materials:
        materials = ["obsidian", "steel"] if category in ("character", "weapon", "boss") else ["stone"]

    # Derive slug ID safe for manifest.json
    words = [w for w in re.split(r"[^a-z0-9]+", lower) if w and len(w) > 1][:4]
    slug = "_".join(words) if words else category
    suggested_id = f"{spec['manifest_prefix']}.{slug}"

    # Determine animation list from prompt or defaults
    anims = list(spec["default_anims"])
    for a in ["idle", "walk", "run", "attack", "jump", "fly", "float", "rotate", "glow", "pulse", "fire", "smoke", "water", "open_close", "sway"]:
        if a.replace("_", " ") in lower and a not in anims:
            anims.append(a)

    return {
        "prompt": text,
        "category": category,
        "group": spec["group"],
        "suggestedId": suggested_id,
        "defaultSize": list(spec["default_size"]),
        "pivot": list(spec["pivot"]),
        "primaryColor": list(primary),
        "accentColor": list(accent),
        "materials": materials,
        "style": "dark fantasy RPG 2.5D PBR-lit",
        "lighting": "directional top-left key light + cool rim + ambient occlusion",
        "transparency": category not in ("ground", "tile"),
        "recommendedDirections": spec["directions"],
        "supports16Dir": spec["supports_16dir"],
        "recommendedAnimations": anims,
    }


def list_taxonomy() -> dict[str, dict[str, Any]]:
    return ASSET_TAXONOMY
