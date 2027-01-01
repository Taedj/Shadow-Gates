"""Local HTTP server for the Shadow Gates 2.5D Asset Production System.

100% free & local-first (Python + Pillow + NumPy + OpenCV + SciPy).
Zero mandatory paid APIs. Preserves existing Flutter 2.5D manifest.json schema.
"""

from __future__ import annotations

import base64
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

from animator import assemble_sprite_sheet, generate_16dir_sheet, generate_animation_frames
from catalog import audit_catalog, load_catalog, load_manifest, register_asset, toggle_favorite
from classifier import classify_prompt, list_taxonomy
from image_ops import (
    SUPPORTED_IMAGE_EXTS,
    auto_crop_alpha,
    detect_sprite_sheet_grid,
    dhash_hex,
    enhance_25d_lighting,
    extract_zip_entries,
    has_transparency,
    image_to_png_bytes,
    load_image_bytes,
    normalize_canvas,
    remove_background,
    sha256_bytes,
)
from prompt_renderer import generate_asset_image

HOST = "127.0.0.1"
PORT = 8790


def _decode_b64(data_str: str) -> bytes:
    if "," in data_str:
        data_str = data_str.split(",", 1)[1]
    return base64.b64decode(data_str)


def _encode_png_data_url(png_bytes: bytes) -> str:
    return "data:image/png;base64," + base64.b64encode(png_bytes).decode("ascii")


class AssetStudioHandler(BaseHTTPRequestHandler):
    def _send_json(self, code: int, payload: dict[str, Any]) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _read_json(self) -> dict[str, Any]:
        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0:
            return {}
        return json.loads(self.rfile.read(length).decode("utf-8"))

    def do_OPTIONS(self) -> None:
        self._send_json(200, {"ok": True})

    def do_GET(self) -> None:
        if self.path.startswith("/api/health"):
            self._send_json(200, {
                "ok": True,
                "mode": "local_free",
                "libraries": ["Pillow", "NumPy", "OpenCV", "SciPy"],
                "taxonomyCount": len(list_taxonomy()),
            })
            return
        if self.path.startswith("/api/taxonomy"):
            self._send_json(200, {"ok": True, "taxonomy": list_taxonomy()})
            return
        if self.path.startswith("/api/catalog"):
            self._send_json(200, {"ok": True, "catalog": load_catalog(), "manifestRevision": load_manifest().get("revision", 1)})
            return
        if self.path.startswith("/api/audit"):
            self._send_json(200, audit_catalog())
            return
        self._send_json(404, {"ok": False, "error": "not_found"})

    def do_POST(self) -> None:
        try:
            body = self._read_json()
        except Exception as exc:
            self._send_json(400, {"ok": False, "error": f"bad_json: {exc}"})
            return

        if self.path == "/api/classify":
            spec = classify_prompt(str(body.get("prompt", "")), str(body.get("category", "")))
            self._send_json(200, {"ok": True, "spec": spec})
            return

        if self.path == "/api/generate":
            spec = classify_prompt(str(body.get("prompt", "")), str(body.get("category", "")))
            if body.get("size"):
                sz = int(body["size"])
                spec["defaultSize"] = [sz, sz]
            img = generate_asset_image(spec)
            png = image_to_png_bytes(img)
            self._send_json(200, {
                "ok": True,
                "generator": "local_procedural",
                "spec": spec,
                "dataUrl": _encode_png_data_url(png),
                "bytes": len(png),
                "sha256": sha256_bytes(png),
                "dhash": dhash_hex(img),
            })
            return

        if self.path == "/api/import":
            fname = str(body.get("filename", "asset.png"))
            ext = Path(fname).suffix.lower()
            raw = _decode_b64(str(body.get("dataBase64", "")))
            if ext == ".zip":
                entries = extract_zip_entries(raw)
                summary = [{"name": e["name"], "ext": e["ext"], "bytes": len(e["bytes"])} for e in entries]
                self._send_json(200, {"ok": True, "isZip": True, "entries": summary})
                return
            if ext not in SUPPORTED_IMAGE_EXTS:
                self._send_json(200, {
                    "ok": True,
                    "isSource3D": True,
                    "filename": fname,
                    "bytes": len(raw),
                    "message": "3D source stored as reference metadata; convert to 2.5D PNG sprite sheet for Flutter runtime.",
                })
                return

            first, all_frames = load_image_bytes(raw)
            had_alpha = has_transparency(first)
            processed = first
            if body.get("removeBg", True) and not had_alpha:
                processed = remove_background(processed, tolerance=int(body.get("bgTolerance", 34)))
            if body.get("autoCrop", True):
                processed, crop_box = auto_crop_alpha(processed, pad=6)
            else:
                crop_box = {"x": 0, "y": 0, "w": processed.width, "h": processed.height}
            tw = int(body.get("width", processed.width))
            th = int(body.get("height", processed.height))
            if body.get("normalize", False):
                processed = normalize_canvas(processed, tw, th, float(body.get("pivotX", 0.5)), float(body.get("pivotY", 0.92)))
            if body.get("enhance25d", False):
                processed = enhance_25d_lighting(processed)
            grid = detect_sprite_sheet_grid(processed) if body.get("detectGrid", False) else None
            png = image_to_png_bytes(processed)
            spec = classify_prompt(Path(fname).stem.replace("_", " ").replace("-", " "), str(body.get("category", "")))
            self._send_json(200, {
                "ok": True,
                "filename": fname,
                "originalSize": [first.width, first.height],
                "processedSize": [processed.width, processed.height],
                "cropBox": crop_box,
                "hadTransparency": had_alpha,
                "embeddedFrameCount": len(all_frames),
                "detectedGrid": grid,
                "spec": spec,
                "dataUrl": _encode_png_data_url(png),
                "bytes": len(png),
                "sha256": sha256_bytes(png),
                "dhash": dhash_hex(processed),
            })
            return

        if self.path == "/api/animate":
            raw = _decode_b64(str(body.get("dataBase64", "")))
            first, _ = load_image_bytes(raw)
            anims = body.get("animations") or ["idle", "walk", "attack"]
            frames_per = int(body.get("framesPerState", 6))
            fw = int(body.get("frameWidth", min(256, max(96, first.width))))
            fh = int(body.get("frameHeight", min(256, max(96, first.height))))
            fps = int(body.get("fps", 10))
            loop = bool(body.get("loop", True))
            norm_base = normalize_canvas(auto_crop_alpha(first, 6)[0], fw, fh)
            by_state = {str(a): generate_animation_frames(norm_base, str(a), frames_per) for a in anims}
            sheet, meta = assemble_sprite_sheet(by_state, fw, fh, fps=fps, loop=loop)
            png = image_to_png_bytes(sheet)
            self._send_json(200, {
                "ok": True,
                "dataUrl": _encode_png_data_url(png),
                "spriteSheet": meta,
                "bytes": len(png),
                "sha256": sha256_bytes(png),
                "dhash": dhash_hex(sheet),
            })
            return

        if self.path == "/api/assemble_frames":
            items = body.get("frames") or []
            if not items:
                self._send_json(400, {"ok": False, "error": "frames_required"})
                return
            items = sorted(items, key=lambda it: str(it.get("name", "")))
            fw = int(body.get("frameWidth", 192))
            fh = int(body.get("frameHeight", 192))
            state_name = str(body.get("stateName", "idle"))
            imgs = [load_image_bytes(_decode_b64(str(it["dataBase64"])))[0] for it in items]
            sheet, meta = assemble_sprite_sheet({state_name: imgs}, fw, fh, fps=int(body.get("fps", 10)), loop=bool(body.get("loop", True)))
            png = image_to_png_bytes(sheet)
            self._send_json(200, {
                "ok": True,
                "dataUrl": _encode_png_data_url(png),
                "spriteSheet": meta,
                "bytes": len(png),
                "sha256": sha256_bytes(png),
            })
            return

        if self.path == "/api/directions16":
            raw = _decode_b64(str(body.get("dataBase64", "")))
            first, _ = load_image_bytes(raw)
            fw = int(body.get("frameWidth", 192))
            fh = int(body.get("frameHeight", 192))
            directions = int(body.get("directions", 16))
            sheet, meta = generate_16dir_sheet(first, fw, fh, directions)
            png = image_to_png_bytes(sheet)
            self._send_json(200, {
                "ok": True,
                "dataUrl": _encode_png_data_url(png),
                "spriteSheet": meta,
                "bytes": len(png),
                "sha256": sha256_bytes(png),
            })
            return

        if self.path == "/api/register":
            raw = _decode_b64(str(body.get("dataBase64", "")))
            slot_id = str(body.get("slotId", "")).strip()
            if not slot_id:
                self._send_json(400, {"ok": False, "error": "slotId_required"})
                return
            img, _ = load_image_bytes(raw)
            res = register_asset(
                slot_id,
                image_to_png_bytes(img),
                category=str(body.get("category", "prop")),
                tags=body.get("tags") if isinstance(body.get("tags"), list) else None,
                pivot_x=float(body.get("pivotX", 0.5)),
                pivot_y=float(body.get("pivotY", 0.92)),
                scale=float(body.get("scale", 1.0)),
                sprite_sheet=body.get("spriteSheet") if isinstance(body.get("spriteSheet"), dict) else None,
                dhash=dhash_hex(img),
                source_kind=str(body.get("sourceKind", "imported")),
                prompt=str(body.get("prompt", "")),
                allow_overwrite=bool(body.get("allowOverwrite", False)),
            )
            self._send_json(200 if res.get("ok") else 409, res)
            return

        if self.path == "/api/favorite":
            self._send_json(200, toggle_favorite(str(body.get("slotId", ""))))
            return

        self._send_json(404, {"ok": False, "error": "not_found"})

    def log_message(self, fmt: str, *args: Any) -> None:
        sys.stdout.write(f"[asset_studio] {fmt % args}\n")


def main() -> None:
    server = HTTPServer((HOST, PORT), AssetStudioHandler)
    print(f"Shadow Gates Asset Production Studio listening on http://{HOST}:{PORT}")
    print("Mode: 100% Free & Local-First (Pillow + NumPy + OpenCV + SciPy — no API keys needed)")
    server.serve_forever()


if __name__ == "__main__":
    main()
