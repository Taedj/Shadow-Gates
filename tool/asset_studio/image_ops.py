"""Real local image processing pipeline (Pillow + NumPy + OpenCV + SciPy).

Handles universal formats (PNG/JPG/JPEG/WEBP/BMP/GIF/TIFF), ZIP bundles,
background removal, auto-cropping, normalization, 2.5D AO/lighting beveling,
perceptual duplicate hashing (dhash), and sprite-sheet row/column detection.
"""

from __future__ import annotations

import hashlib
import io
import zipfile
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage

SUPPORTED_IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif", ".tif", ".tiff"}
SOURCE_3D_EXTS = {".glb", ".gltf", ".fbx", ".obj", ".blend"}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def dhash_hex(img: Image.Image, hash_size: int = 8) -> str:
    gray = img.convert("L").resize((hash_size + 1, hash_size), Image.Resampling.LANCZOS)
    arr = np.asarray(gray, dtype=np.int16)
    diff = arr[:, 1:] > arr[:, :-1]
    bits = diff.flatten()
    val = 0
    for b in bits:
        val = (val << 1) | int(b)
    return f"{val:0{hash_size * hash_size // 4}x}"


def load_image_bytes(raw: bytes) -> tuple[Image.Image, list[Image.Image]]:
    """Loads an image (and extracts all frames if animated GIF/WEBP/TIFF)."""
    bio = io.BytesIO(raw)
    img = Image.open(bio)
    frames: list[Image.Image] = []
    n_frames = getattr(img, "n_frames", 1)
    for i in range(n_frames):
        img.seek(i)
        frames.append(img.convert("RGBA").copy())
    return frames[0], frames


def has_transparency(img: Image.Image) -> bool:
    rgba = np.asarray(img.convert("RGBA"))
    alpha = rgba[:, :, 3]
    return bool(np.any(alpha < 250))


def remove_background(img: Image.Image, tolerance: int = 34, feather: int = 1) -> Image.Image:
    """Removes solid/studio backgrounds via border-seeded flood-fill + edge feathering.

    If the image already contains meaningful transparency, preserves existing alpha.
    """
    rgba = np.asarray(img.convert("RGBA")).copy()
    h, w, _ = rgba.shape
    if np.mean(rgba[:, :, 3] < 20) > 0.08:
        return img.convert("RGBA")

    rgb = rgba[:, :, :3].astype(np.int16)
    # Sample corners & border strip to estimate background color.
    border_samples = np.concatenate([
        rgb[0, :, :],
        rgb[h - 1, :, :],
        rgb[:, 0, :],
        rgb[:, w - 1, :],
    ], axis=0)
    bg_color = np.median(border_samples, axis=0)

    # Distance from estimated background color.
    dist = np.linalg.norm(rgb - bg_color, axis=2)
    mask = (dist <= tolerance).astype(np.uint8)

    # Flood-fill from all 4 border edges so interior colors matching bg stay intact.
    ff = np.zeros((h + 2, w + 2), dtype=np.uint8)
    visited = mask.copy()
    bg_mask = np.zeros((h, w), dtype=bool)
    for x in range(w):
        if visited[0, x] == 1:
            cv2.floodFill(visited, ff, (x, 0), 2)
        if visited[h - 1, x] == 1:
            cv2.floodFill(visited, ff, (x, h - 1), 2)
    for y in range(h):
        if visited[y, 0] == 1:
            cv2.floodFill(visited, ff, (0, y), 2)
        if visited[y, w - 1] == 1:
            cv2.floodFill(visited, ff, (w - 1, y), 2)
    bg_mask = visited == 2

    # Clean tiny stray islands and feather alpha border slightly.
    alpha = np.where(bg_mask, 0, 255).astype(np.float32)
    if feather > 0:
        alpha = cv2.GaussianBlur(alpha, (feather * 2 + 1, feather * 2 + 1), 0)
        alpha = np.clip(alpha, 0, 255)
    rgba[:, :, 3] = np.minimum(rgba[:, :, 3].astype(np.float32), alpha).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def auto_crop_alpha(img: Image.Image, pad: int = 8) -> tuple[Image.Image, dict[str, int]]:
    rgba = img.convert("RGBA")
    arr = np.asarray(rgba)
    ys, xs = np.where(arr[:, :, 3] > 8)
    if len(xs) == 0:
        return rgba, {"x": 0, "y": 0, "w": rgba.width, "h": rgba.height}
    x0 = max(0, int(xs.min()) - pad)
    y0 = max(0, int(ys.min()) - pad)
    x1 = min(rgba.width, int(xs.max()) + 1 + pad)
    y1 = min(rgba.height, int(ys.max()) + 1 + pad)
    return rgba.crop((x0, y0, x1, y1)), {"x": x0, "y": y0, "w": x1 - x0, "h": y1 - y0}


def normalize_canvas(img: Image.Image, target_w: int, target_h: int, pivot_x: float = 0.5, pivot_y: float = 0.92) -> Image.Image:
    """Fits sprite inside (target_w, target_h) preserving aspect ratio and bottom/pivot alignment."""
    src = img.convert("RGBA")
    max_w = max(8, int(target_w * 0.88))
    max_h = max(8, int(target_h * 0.88))
    scale = min(max_w / max(1, src.width), max_h / max(1, src.height))
    nw = max(1, int(round(src.width * scale)))
    nh = max(1, int(round(src.height * scale)))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    px = int(round(target_w * pivot_x - nw * 0.5))
    py = int(round(target_h * pivot_y - nh)) if pivot_y >= 0.7 else int(round(target_h * pivot_y - nh * 0.5))
    px = max(0, min(target_w - nw, px))
    py = max(0, min(target_h - nh, py))
    canvas.alpha_composite(resized, (px, py))
    return canvas


def enhance_25d_lighting(img: Image.Image, ao_strength: float = 0.28, rim_color: tuple[int, int, int] = (120, 210, 255), add_shadow: bool = True) -> Image.Image:
    """Applies distance-transform ambient occlusion, directional bevel shading, and subtle rim light."""
    rgba = np.asarray(img.convert("RGBA"), dtype=np.float32)
    alpha = rgba[:, :, 3] / 255.0
    rgb = rgba[:, :, :3]
    if np.max(alpha) < 0.05:
        return img.convert("RGBA")

    solid = alpha > 0.25
    dist = ndimage.distance_transform_edt(solid)
    max_d = max(1.0, float(np.percentile(dist[solid], 92)) if np.any(solid) else 1.0)
    height = np.clip(dist / max_d, 0.0, 1.0)

    # Surface gradients for directional top-left key light
    gy, gx = np.gradient(height)
    light = np.clip(0.86 + (-gx * 0.45 - gy * 0.55) * 0.55, 0.62, 1.24)
    # Soft ambient occlusion near sprite silhouette edges
    ao = 1.0 - ao_strength * (1.0 - np.sqrt(height))
    shaded = rgb * (light * ao)[:, :, None]

    # Cool rim highlight along outer 2px edge
    edge = np.clip((1.0 - height) * 1.8, 0.0, 1.0) * alpha
    rim = np.array(rim_color, dtype=np.float32)
    shaded = shaded + edge[:, :, None] * rim * 0.14
    rgba[:, :, :3] = np.clip(shaded, 0, 255)
    out = Image.fromarray(rgba.astype(np.uint8), mode="RGBA")

    if add_shadow:
        ys, xs = np.where(solid)
        if len(xs) > 0:
            shadow_layer = Image.new("RGBA", out.size, (0, 0, 0, 0))
            sh = np.zeros((out.height, out.width, 4), dtype=np.uint8)
            cx = int(np.mean(xs))
            cy = min(out.height - 4, int(ys.max()) + 2)
            rx = max(6, int((xs.max() - xs.min()) * 0.42))
            ry = max(3, int(rx * 0.26))
            cv2.ellipse(sh, (cx, cy), (rx, ry), 0, 0, 360, (6, 8, 16, 115), -1)
            sh = cv2.GaussianBlur(sh, (7, 7), 0)
            shadow_layer = Image.fromarray(sh, mode="RGBA")
            shadow_layer.alpha_composite(out)
            out = shadow_layer
    return out


def detect_sprite_sheet_grid(img: Image.Image) -> dict[str, Any]:
    """Detects rows/columns via alpha/luminance gap projection profiles."""
    rgba = np.asarray(img.convert("RGBA"))
    alpha = rgba[:, :, 3]
    if np.mean(alpha < 20) < 0.03:
        # Opaque background sheet: compare against border color
        rgb = rgba[:, :, :3].astype(np.int16)
        bg = np.median(rgb[0, :, :], axis=0)
        occ = np.linalg.norm(rgb - bg, axis=2) > 24
    else:
        occ = alpha > 24

    def _count_bands(proj: np.ndarray) -> int:
        active = proj > max(1, int(proj.max() * 0.03))
        if not np.any(active):
            return 1
        bands = 0
        in_band = False
        for v in active:
            if v and not in_band:
                bands += 1
                in_band = True
            elif not v and in_band:
                in_band = False
        return max(1, bands)

    cols = _count_bands(occ.sum(axis=0))
    rows = _count_bands(occ.sum(axis=1))
    cols = min(cols, 16)
    rows = min(rows, 16)
    fw = img.width // cols
    fh = img.height // rows
    return {
        "columns": cols,
        "rows": rows,
        "frameCount": cols * rows,
        "frameWidth": fw,
        "frameHeight": fh,
        "detectedBy": "alpha_projection",
    }


def extract_zip_entries(raw: bytes) -> list[dict[str, Any]]:
    entries: list[dict[str, Any]] = []
    with zipfile.ZipFile(io.BytesIO(raw)) as zf:
        for info in zf.infolist():
            if info.is_dir():
                continue
            ext = Path(info.filename).suffix.lower()
            if ext in SUPPORTED_IMAGE_EXTS or ext in SOURCE_3D_EXTS or ext == ".json":
                entries.append({"name": info.filename, "ext": ext, "bytes": zf.read(info)})
    return entries


def image_to_png_bytes(img: Image.Image) -> bytes:
    bio = io.BytesIO()
    img.convert("RGBA").save(bio, format="PNG", optimize=True)
    return bio.getvalue()
