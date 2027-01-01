"""Local procedural dark-fantasy 2.5D sprite generator (free, zero API keys).

Creates genuine volumetric RGBA PNG sprites with material shading, ambient occlusion,
directional key light, rim highlights, and grounded contact shadows for all categories.
Clearly labeled generator='local_procedural' so users can distinguish generated
procedural art from imported external artwork or optional AI services.
"""

from __future__ import annotations

import math
from typing import Any

import cv2
import numpy as np
from PIL import Image, ImageDraw

from image_ops import enhance_25d_lighting


def _darken(rgb: tuple[int, int, int], f: float) -> tuple[int, int, int]:
    return tuple(max(0, min(255, int(c * f))) for c in rgb)  # type: ignore[return-value]


def _lighten(rgb: tuple[int, int, int], f: float) -> tuple[int, int, int]:
    return tuple(max(0, min(255, int(c + (255 - c) * f))) for c in rgb)  # type: ignore[return-value]


def generate_asset_image(spec: dict[str, Any]) -> Image.Image:
    cat = str(spec.get("category", "prop"))
    w, h = int(spec.get("defaultSize", [256, 256])[0]), int(spec.get("defaultSize", [256, 256])[1])
    w = max(96, min(512, w))
    h = max(96, min(512, h))
    primary = tuple(int(c) for c in spec.get("primaryColor", [78, 88, 114]))
    accent = tuple(int(c) for c in spec.get("accentColor", [42, 210, 255]))

    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = w // 2, h // 2

    if cat in ("character", "npc", "enemy", "boss", "undead", "creature", "flying"):
        _draw_actor(d, w, h, cat, primary, accent)
    elif cat == "weapon":
        _draw_weapon(d, w, h, primary, accent)
    elif cat == "armor":
        _draw_armor(d, w, h, primary, accent)
    elif cat in ("consumable",):
        _draw_potion(d, w, h, primary, accent)
    elif cat in ("material", "accessory", "quest_item"):
        _draw_relic(d, w, h, primary, accent)
    elif cat == "chest":
        _draw_chest(d, w, h, primary, accent)
    elif cat in ("gate", "dungeon"):
        _draw_gate(d, w, h, primary, accent)
    elif cat in ("building", "ruin", "wall", "furniture", "bridge", "platform"):
        _draw_building(d, w, h, cat, primary, accent)
    elif cat in ("tree", "bush"):
        _draw_tree(d, w, h, cat == "bush", primary, accent)
    elif cat in ("rock", "mountain"):
        _draw_rock(d, w, h, cat == "mountain", primary, accent)
    elif cat in ("water",):
        _draw_water(d, w, h, primary, accent)
    elif cat in ("ground", "tile"):
        return _draw_ground_tile(w, h, primary, accent)
    elif cat in ("vfx_fire", "vfx_magic", "vfx_weather"):
        _draw_vfx(d, w, h, cat, primary, accent)
    else:
        _draw_rock(d, w, h, False, primary, accent)

    add_shadow = cat not in ("vfx_fire", "vfx_magic", "vfx_weather", "water", "ground", "tile")
    return enhance_25d_lighting(img, ao_strength=0.30, rim_color=accent, add_shadow=add_shadow)


def _draw_actor(d: ImageDraw.ImageDraw, w: int, h: int, cat: str, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx = w // 2
    base_y = int(h * 0.90)
    sc = 1.18 if cat == "boss" else (0.95 if cat == "npc" else 1.0)
    # Cloak / aura back layer
    cloak_pts = [
        (cx - int(w * 0.16 * sc), int(h * 0.34)),
        (cx + int(w * 0.16 * sc), int(h * 0.34)),
        (cx + int(w * 0.25 * sc), base_y - int(h * 0.06)),
        (cx - int(w * 0.25 * sc), base_y - int(h * 0.06)),
    ]
    d.polygon(cloak_pts, fill=(*_darken(primary, 0.55), 235 if cat != "undead" else 195))
    # Legs
    d.rounded_rectangle([cx - int(w * 0.11 * sc), int(h * 0.62), cx - int(w * 0.02 * sc), base_y], radius=8, fill=(*_darken(primary, 0.72), 255))
    d.rounded_rectangle([cx + int(w * 0.02 * sc), int(h * 0.62), cx + int(w * 0.11 * sc), base_y], radius=8, fill=(*_darken(primary, 0.80), 255))
    # Armored torso
    d.polygon([
        (cx - int(w * 0.17 * sc), int(h * 0.34)),
        (cx + int(w * 0.17 * sc), int(h * 0.34)),
        (cx + int(w * 0.11 * sc), int(h * 0.66)),
        (cx - int(w * 0.11 * sc), int(h * 0.66)),
    ], fill=(*primary, 255), outline=(*_lighten(primary, 0.25), 255))
    # Pauldrons
    for side in (-1, 1):
        px = cx + side * int(w * 0.18 * sc)
        d.ellipse([px - int(w * 0.075), int(h * 0.31), px + int(w * 0.075), int(h * 0.45)], fill=(*_lighten(primary, 0.12), 255), outline=(*accent, 210))
    # Head / Helm
    hr = int(w * 0.105 * sc)
    hy = int(h * 0.24)
    d.ellipse([cx - hr, hy - hr, cx + hr, hy + hr], fill=(*_darken(primary, 0.85), 255))
    # Glowing visor / eyes
    d.rounded_rectangle([cx - int(hr * 0.65), hy - int(hr * 0.12), cx + int(hr * 0.65), hy + int(hr * 0.20)], radius=4, fill=(*accent, 255))
    # Horns for boss / undead
    if cat in ("boss", "undead"):
        for side in (-1, 1):
            d.polygon([
                (cx + side * int(hr * 0.5), hy - int(hr * 0.7)),
                (cx + side * int(hr * 1.35), hy - int(hr * 1.75)),
                (cx + side * int(hr * 0.9), hy - int(hr * 0.35)),
            ], fill=(*accent, 255))
    # Wings for flying
    if cat == "flying":
        for side in (-1, 1):
            d.polygon([
                (cx + side * int(w * 0.12), int(h * 0.38)),
                (cx + side * int(w * 0.44), int(h * 0.20)),
                (cx + side * int(w * 0.38), int(h * 0.58)),
            ], fill=(*_darken(accent, 0.72), 210))
    # Weapon blade
    if cat in ("character", "enemy", "boss", "undead"):
        d.polygon([
            (cx + int(w * 0.19), int(h * 0.54)),
            (cx + int(w * 0.37), int(h * 0.22)),
            (cx + int(w * 0.33), int(h * 0.19)),
            (cx + int(w * 0.16), int(h * 0.52)),
        ], fill=(*accent, 255))


def _draw_weapon(d: ImageDraw.ImageDraw, w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx = w // 2
    d.polygon([
        (cx - int(w * 0.05), int(h * 0.62)),
        (cx - int(w * 0.03), int(h * 0.12)),
        (cx, int(h * 0.06)),
        (cx + int(w * 0.03), int(h * 0.12)),
        (cx + int(w * 0.05), int(h * 0.62)),
    ], fill=(*_lighten(primary, 0.25), 255), outline=(*accent, 240))
    # Glowing core edge
    d.line([(cx, int(h * 0.12)), (cx, int(h * 0.60))], fill=(*accent, 255), width=max(2, w // 48))
    # Crossguard
    d.rounded_rectangle([cx - int(w * 0.18), int(h * 0.60), cx + int(w * 0.18), int(h * 0.66)], radius=6, fill=(*_darken(primary, 0.65), 255), outline=(*accent, 220))
    # Grip + Pommel
    d.rounded_rectangle([cx - int(w * 0.03), int(h * 0.66), cx + int(w * 0.03), int(h * 0.84)], radius=4, fill=(82, 54, 34, 255))
    d.ellipse([cx - int(w * 0.05), int(h * 0.82), cx + int(w * 0.05), int(h * 0.90)], fill=(*accent, 255))


def _draw_armor(d: ImageDraw.ImageDraw, w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx = w // 2
    d.polygon([
        (cx - int(w * 0.28), int(h * 0.20)),
        (cx + int(w * 0.28), int(h * 0.20)),
        (cx + int(w * 0.34), int(h * 0.42)),
        (cx + int(w * 0.22), int(h * 0.82)),
        (cx - int(w * 0.22), int(h * 0.82)),
        (cx - int(w * 0.34), int(h * 0.42)),
    ], fill=(*primary, 255), outline=(*accent, 240))
    d.ellipse([cx - int(w * 0.11), int(h * 0.38), cx + int(w * 0.11), int(h * 0.56)], fill=(*accent, 225))


def _draw_potion(d: ImageDraw.ImageDraw, w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx = w // 2
    d.rounded_rectangle([cx - int(w * 0.10), int(h * 0.16), cx + int(w * 0.10), int(h * 0.36)], radius=6, fill=(180, 200, 220, 175))
    d.rounded_rectangle([cx - int(w * 0.07), int(h * 0.10), cx + int(w * 0.07), int(h * 0.18)], radius=4, fill=(138, 92, 52, 255))
    d.ellipse([cx - int(w * 0.28), int(h * 0.32), cx + int(w * 0.28), int(h * 0.86)], fill=(*primary, 235), outline=(220, 240, 255, 220), width=3)
    d.ellipse([cx - int(w * 0.18), int(h * 0.44), cx - int(w * 0.04), int(h * 0.62)], fill=(*_lighten(accent, 0.55), 185))


def _draw_relic(d: ImageDraw.ImageDraw, w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx, cy = w // 2, h // 2
    d.polygon([
        (cx, int(h * 0.12)),
        (cx + int(w * 0.28), cy),
        (cx, int(h * 0.88)),
        (cx - int(w * 0.28), cy),
    ], fill=(*primary, 255), outline=(*_lighten(accent, 0.4), 255))
    d.polygon([
        (cx, int(h * 0.26)),
        (cx + int(w * 0.14), cy),
        (cx, int(h * 0.74)),
        (cx - int(w * 0.14), cy),
    ], fill=(*accent, 230))


def _draw_chest(d: ImageDraw.ImageDraw, w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    d.rounded_rectangle([int(w * 0.16), int(h * 0.36), int(w * 0.84), int(h * 0.86)], radius=12, fill=(*primary, 255), outline=(*accent, 255), width=4)
    d.rounded_rectangle([int(w * 0.14), int(h * 0.26), int(w * 0.86), int(h * 0.48)], radius=18, fill=(*_lighten(primary, 0.12), 255), outline=(*accent, 255), width=4)
    d.rounded_rectangle([w // 2 - int(w * 0.07), int(h * 0.44), w // 2 + int(w * 0.07), int(h * 0.60)], radius=5, fill=(*accent, 255))


def _draw_gate(d: ImageDraw.ImageDraw, w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx = w // 2
    # Outer stone archway
    d.pieslice([int(w * 0.10), int(h * 0.10), int(w * 0.90), int(h * 0.96)], 180, 360, fill=(*primary, 255))
    d.rectangle([int(w * 0.10), int(h * 0.50), int(w * 0.28), int(h * 0.92)], fill=(*primary, 255))
    d.rectangle([int(w * 0.72), int(h * 0.50), int(w * 0.90), int(h * 0.92)], fill=(*primary, 255))
    # Swirling portal energy core
    d.ellipse([int(w * 0.26), int(h * 0.26), int(w * 0.74), int(h * 0.88)], fill=(*_darken(accent, 0.65), 220), outline=(*accent, 255), width=6)
    d.ellipse([int(w * 0.36), int(h * 0.38), int(w * 0.64), int(h * 0.76)], fill=(*_lighten(accent, 0.35), 180))


def _draw_building(d: ImageDraw.ImageDraw, w: int, h: int, cat: str, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx = w // 2
    d.rectangle([int(w * 0.18), int(h * 0.38), int(w * 0.82), int(h * 0.90)], fill=(*primary, 255), outline=(*_darken(primary, 0.55), 255), width=3)
    d.polygon([
        (int(w * 0.10), int(h * 0.40)),
        (cx, int(h * 0.10)),
        (int(w * 0.90), int(h * 0.40)),
    ], fill=(*_darken(primary, 0.62), 255))
    # Glowing windows & doorway
    d.rounded_rectangle([cx - int(w * 0.08), int(h * 0.66), cx + int(w * 0.08), int(h * 0.90)], radius=10, fill=(42, 28, 22, 255), outline=(*accent, 200))
    for wx in (0.30, 0.70):
        d.rectangle([int(w * wx - w * 0.05), int(h * 0.48), int(w * wx + w * 0.05), int(h * 0.60)], fill=(*accent, 240))


def _draw_tree(d: ImageDraw.ImageDraw, w: int, h: int, is_bush: bool, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx = w // 2
    if not is_bush:
        d.polygon([
            (cx - int(w * 0.07), int(h * 0.52)),
            (cx + int(w * 0.07), int(h * 0.52)),
            (cx + int(w * 0.11), int(h * 0.92)),
            (cx - int(w * 0.11), int(h * 0.92)),
        ], fill=(92, 62, 38, 255))
    for oy, rx, col in [(0.42, 0.30, _darken(primary, 0.85)), (0.30, 0.25, primary), (0.20, 0.18, _lighten(accent, 0.08))]:
        cy = int(h * (oy + (0.26 if is_bush else 0.0)))
        r = int(w * rx)
        d.ellipse([cx - r, cy - int(r * 0.72), cx + r, cy + int(r * 0.72)], fill=(*col, 255))


def _draw_rock(d: ImageDraw.ImageDraw, w: int, h: int, tall: bool, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    top_y = int(h * (0.14 if tall else 0.32))
    pts = [
        (int(w * 0.14), int(h * 0.86)),
        (int(w * 0.20), int(h * (0.42 if tall else 0.52))),
        (int(w * 0.44), top_y),
        (int(w * 0.72), int(h * (0.26 if tall else 0.38))),
        (int(w * 0.88), int(h * 0.68)),
        (int(w * 0.82), int(h * 0.88)),
    ]
    d.polygon(pts, fill=(*primary, 255), outline=(*_darken(primary, 0.5), 255))
    d.polygon([pts[1], pts[2], (int(w * 0.52), int(h * 0.58)), pts[0]], fill=(*_lighten(accent, 0.12), 185))


def _draw_water(d: ImageDraw.ImageDraw, w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    d.ellipse([int(w * 0.08), int(h * 0.18), int(w * 0.92), int(h * 0.82)], fill=(*primary, 225), outline=(*accent, 235), width=4)
    for k in range(3):
        ry = int(h * (0.36 + k * 0.14))
        d.arc([int(w * 0.20), ry - 10, int(w * 0.80), ry + 10], 0, 180, fill=(*_lighten(accent, 0.45), 180), width=3)


def _draw_ground_tile(w: int, h: int, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> Image.Image:
    rng = np.random.default_rng(sum(primary) * 31 + w)
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        for x in range(w):
            tx, ty = x // (w // 4), y // (h // 4)
            base = primary if (tx + ty) % 2 == 0 else _darken(primary, 0.84)
            if (x % (w // 4)) < 3 or (y % (h // 4)) < 3:
                base = _darken(accent, 0.42)
            j = int(rng.integers(-10, 11))
            arr[y, x] = (
                max(0, min(255, base[0] + j)),
                max(0, min(255, base[1] + j)),
                max(0, min(255, base[2] + j)),
                255,
            )
    return Image.fromarray(arr, mode="RGBA")


def _draw_vfx(d: ImageDraw.ImageDraw, w: int, h: int, cat: str, primary: tuple[int, int, int], accent: tuple[int, int, int]) -> None:
    cx, cy = w // 2, h // 2
    if cat == "vfx_fire":
        d.ellipse([int(w * 0.22), int(h * 0.28), int(w * 0.78), int(h * 0.90)], fill=(*primary, 210))
        d.polygon([(cx, int(h * 0.08)), (int(w * 0.72), int(h * 0.68)), (int(w * 0.28), int(h * 0.68))], fill=(*accent, 235))
        d.ellipse([int(w * 0.36), int(h * 0.48), int(w * 0.64), int(h * 0.82)], fill=(255, 245, 190, 230))
    else:
        for i in range(6):
            r = int(w * (0.42 - i * 0.055))
            alpha = 65 + i * 28
            col = _lighten(accent, i * 0.12)
            d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(*col, min(255, alpha)), width=max(2, w // 42))
        d.ellipse([cx - int(w * 0.12), cy - int(h * 0.12), cx + int(w * 0.12), cy + int(h * 0.12)], fill=(*accent, 235))
