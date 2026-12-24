"""Generates custom Shadow Gates Android launcher icons using pure Python stdlib."""
import math
import os
import struct
import zlib

RES_DIR = os.path.join(os.path.dirname(__file__), "..", "android", "app", "src", "main", "res")
DENSITIES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def render_icon(size: int) -> bytes:
    raw = bytearray()
    cx = cy = (size - 1) / 2.0
    r_max = size * 0.48
    for y in range(size):
        raw.append(0)  # filter byte
        for x in range(size):
            nx = (x - cx) / r_max
            ny = (y - cy) / r_max
            dist = math.sqrt(nx * nx + ny * ny)
            el_dist = math.sqrt((nx * 1.18) ** 2 + (ny * 0.88) ** 2)

            # Deep obsidian background gradient
            r, g, b = 6, 10, 24

            # Outer violet ambient glow
            if dist < 1.0:
                glow = max(0.0, 1.0 - dist) ** 2.2
                r += int(95 * glow)
                g += int(30 * glow)
                b += int(165 * glow)

            # Outer glowing Gate ring (cyan/violet split)
            ring_outer = abs(el_dist - 0.68)
            if ring_outer < 0.10:
                t = 1.0 - (ring_outer / 0.10)
                angle = math.atan2(ny, nx)
                mix = 0.5 + 0.5 * math.sin(angle * 2.0)
                r = min(255, int(r + (56 * mix + 168 * (1 - mix)) * t))
                g = min(255, int(g + (189 * mix + 85 * (1 - mix)) * t))
                b = min(255, int(b + (248 * mix + 247 * (1 - mix)) * t))

            # Inner sharp cyan core ring
            ring_inner = abs(el_dist - 0.42)
            if ring_inner < 0.06:
                t = 1.0 - (ring_inner / 0.06)
                r = min(255, int(r + 120 * t))
                g = min(255, int(g + 225 * t))
                b = min(255, int(b + 255 * t))

            # Center diamond blade silhouette
            diamond = abs(nx) * 2.4 + abs(ny) * 1.15
            if diamond < 0.34:
                t = 1.0 - (diamond / 0.34)
                r = min(255, int(200 + 55 * t))
                g = min(255, int(235 + 20 * t))
                b = 255

            raw.extend((min(255, r), min(255, g), min(255, b), 255))

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    return b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", ihdr) + png_chunk(b"IDAT", idat) + png_chunk(b"IEND", b"")


if __name__ == "__main__":
    for folder, px in DENSITIES.items():
        out_path = os.path.join(RES_DIR, folder, "ic_launcher.png")
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        with open(out_path, "wb") as f:
            f.write(render_icon(px))
    print("Generated Shadow Gates launcher icons for all 5 Android densities.")
