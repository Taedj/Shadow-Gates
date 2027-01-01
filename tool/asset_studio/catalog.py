"""Asset Catalog Manager & non-destructive manifest.json registrar.

Preserves existing Flutter 2.5D manifest.json entries and never silently overwrites
existing assets. Stores rich production metadata in content/assets/production_catalog.json.
"""

from __future__ import annotations

import json
import time
from pathlib import Path
from typing import Any

from image_ops import sha256_bytes

ROOT_DIR = Path(__file__).resolve().parents[2]
CONTENT_DIR = ROOT_DIR / "content"
ASSETS_DIR = CONTENT_DIR / "assets"
FILES_DIR = ASSETS_DIR / "files"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"
CATALOG_PATH = ASSETS_DIR / "production_catalog.json"


def _read_json(path: Path, default: dict[str, Any]) -> dict[str, Any]:
    if not path.exists():
        return dict(default)
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return dict(default)


def _write_json(path: Path, data: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")


def load_catalog() -> dict[str, Any]:
    return _read_json(CATALOG_PATH, {"schemaVersion": 1, "items": {}, "history": []})


def save_catalog(data: dict[str, Any]) -> None:
    _write_json(CATALOG_PATH, data)


def load_manifest() -> dict[str, Any]:
    return _read_json(MANIFEST_PATH, {"schemaVersion": 1, "revision": 1, "assets": {}})


def register_asset(
    slot_id: str,
    png_bytes: bytes,
    *,
    category: str,
    tags: list[str] | None = None,
    pivot_x: float = 0.5,
    pivot_y: float = 0.92,
    scale: float = 1.0,
    sprite_sheet: dict[str, Any] | None = None,
    dhash: str = "",
    source_kind: str = "imported",
    prompt: str = "",
    allow_overwrite: bool = False,
) -> dict[str, Any]:
    """Writes content-addressed PNG and registers into manifest.json + production_catalog.json."""
    FILES_DIR.mkdir(parents=True, exist_ok=True)
    manifest = load_manifest()
    assets = manifest.setdefault("assets", {})
    catalog = load_catalog()
    items = catalog.setdefault("items", {})

    if slot_id in assets and not allow_overwrite:
        return {"ok": False, "error": "asset_exists", "slotId": slot_id, "message": "Asset slot already exists; pass allowOverwrite=true to version/replace."}

    digest = sha256_bytes(png_bytes)
    rel_file = f"content/assets/files/{slot_id}.{digest}.png"
    dst = ROOT_DIR / rel_file
    dst.write_bytes(png_bytes)

    now_iso = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    entry: dict[str, Any] = {
        "file": rel_file,
        "bytes": len(png_bytes),
        "anchorX": round(float(pivot_x), 3),
        "anchorY": round(float(pivot_y), 3),
        "scale": round(float(scale), 3),
        "sha256": digest,
        "updatedAt": now_iso,
    }
    if sprite_sheet:
        entry["spriteSheet"] = {
            "columns": int(sprite_sheet.get("columns", 1)),
            "rows": int(sprite_sheet.get("rows", 1)),
            "frameCount": int(sprite_sheet.get("frameCount", 1)),
            "fps": int(sprite_sheet.get("fps", 10)),
            "loop": bool(sprite_sheet.get("loop", True)),
            "stateFrames": sprite_sheet.get("stateFrames", {}),
        }

    # Only update manifest when explicitly requested; preserve unknown fields
    assets[slot_id] = entry
    manifest["revision"] = int(manifest.get("revision", 1)) + 1
    _write_json(MANIFEST_PATH, manifest)

    prev_ver = int(items.get(slot_id, {}).get("version", 0))
    items[slot_id] = {
        "slotId": slot_id,
        "category": category,
        "tags": sorted(set(tags or [category])),
        "favorite": bool(items.get(slot_id, {}).get("favorite", False)),
        "version": prev_ver + 1,
        "sha256": digest,
        "dhash": dhash,
        "bytes": len(png_bytes),
        "file": rel_file,
        "sourceKind": source_kind,
        "prompt": prompt,
        "spriteSheet": sprite_sheet,
        "updatedAt": now_iso,
    }
    catalog.setdefault("history", []).insert(0, {
        "slotId": slot_id,
        "version": prev_ver + 1,
        "action": "replace" if prev_ver > 0 else source_kind,
        "category": category,
        "sha256": digest[:12],
        "at": now_iso,
    })
    catalog["history"] = catalog["history"][:200]
    save_catalog(catalog)
    return {"ok": True, "slotId": slot_id, "version": prev_ver + 1, "file": rel_file, "sha256": digest, "revision": manifest["revision"]}


def audit_catalog() -> dict[str, Any]:
    """Detects duplicates, missing files, unused assets, and dependency counts."""
    manifest = load_manifest()
    assets = manifest.get("assets", {})
    catalog = load_catalog()
    items = catalog.get("items", {})

    # Read live world/engine/catalog references
    ref_text = ""
    for rel in ["maps/world.json", "gameplay/engine.json", "gameplay/catalog.json"]:
        p = CONTENT_DIR / rel
        if p.exists():
            ref_text += p.read_text(encoding="utf-8", errors="ignore") + "\n"

    missing_files: list[str] = []
    unused_assets: list[str] = []
    by_sha: dict[str, list[str]] = {}
    deps: dict[str, int] = {}

    for slot_id, info in assets.items():
        fpath = info.get("file", "")
        if fpath and not (ROOT_DIR / fpath).exists():
            missing_files.append(slot_id)
        sha = info.get("sha256", "")
        if sha:
            by_sha.setdefault(sha, []).append(slot_id)
        count = ref_text.count(slot_id)
        deps[slot_id] = count
        if count == 0:
            unused_assets.append(slot_id)

    duplicates = [slots for slots in by_sha.values() if len(slots) > 1]
    return {
        "ok": True,
        "totalManifestAssets": len(assets),
        "totalCatalogItems": len(items),
        "missingFiles": missing_files,
        "duplicateGroups": duplicates,
        "unusedAssets": unused_assets,
        "dependencies": deps,
    }


def toggle_favorite(slot_id: str) -> dict[str, Any]:
    catalog = load_catalog()
    item = catalog.setdefault("items", {}).setdefault(slot_id, {"slotId": slot_id, "version": 1, "favorite": False})
    item["favorite"] = not bool(item.get("favorite", False))
    save_catalog(catalog)
    return {"ok": True, "slotId": slot_id, "favorite": item["favorite"]}
