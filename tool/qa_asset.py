#!/usr/bin/env python3
"""Pre-flight Asset QA checker for Shadow Gates (PNG, WebP, WAV).

Checks byte budgets (matching validate_content.dart 4 MB limit), PNG alpha &
dimensions, WebP container headers, and WAV sample rate / duration / clipping.
Uses Python standard library only.
"""

from __future__ import annotations

import os
import struct
import sys
import wave
from pathlib import Path

MAX_ASSET_BYTES = 4 * 1024 * 1024
ALLOWED_EXTS = {".png", ".webp", ".jpg", ".jpeg", ".wav"}
MAX_SFX_SECONDS = 5.0
SUPPORTED_WAV_RATES = {16000, 22050, 24000, 44100, 48000}


def check_png(path: Path) -> tuple[list[str], list[str], str]:
    errors, warnings = [], []
    data = path.read_bytes()
    if len(data) < 29 or data[:8] != b"\x89PNG\r\n\x1a\n":
        return ["Invalid PNG signature"], [], ""
    w, h, bit_depth, color_type = struct.unpack(">IIBB", data[16:26])
    has_alpha = color_type in (4, 6) or (b"tRNS" in data[:128])
    if w <= 0 or h <= 0:
        errors.append(f"Invalid PNG dimensions {w}x{h}")
    if w > 4096 or h > 4096:
        warnings.append(f"Large PNG {w}x{h} (>4096px); may hurt mobile RAM")
    if not has_alpha and "bg" not in path.name.lower():
        warnings.append("No alpha channel detected (color_type="
                        f"{color_type}); props/characters should use transparent alpha")
    return errors, warnings, f"{w}x{h} {bit_depth}bit alpha={has_alpha}"


def check_webp(path: Path) -> tuple[list[str], list[str], str]:
    errors, warnings = [], []
    data = path.read_bytes()
    if len(data) < 16 or data[:4] != b"RIFF" or data[8:12] != b"WEBP":
        return ["Invalid WebP RIFF header"], [], ""
    chunk = data[12:16].decode("ascii", errors="replace")
    return errors, warnings, f"container={chunk}"


def check_wav(path: Path) -> tuple[list[str], list[str], str]:
    errors, warnings = [], []
    try:
        with wave.open(str(path), "rb") as wf:
            ch = wf.getnchannels()
            sw = wf.getsampwidth()
            sr = wf.getframerate()
            frames = wf.getnframes()
            dur = frames / float(sr) if sr else 0.0
            raw = wf.readframes(min(frames, 48000 * 5))
    except wave.Error as exc:
        return [f"Unreadable WAV: {exc}"], [], ""

    if sw != 2:
        warnings.append(f"Sample width is {sw * 8}-bit (prefer 16-bit PCM)")
    if sr not in SUPPORTED_WAV_RATES:
        warnings.append(f"Unusual sample rate {sr} Hz (prefer 22050/44100/48000)")
    if dur > MAX_SFX_SECONDS:
        warnings.append(f"Duration {dur:.2f}s exceeds {MAX_SFX_SECONDS:.1f}s SoundPool SFX target")
    if dur <= 0.01:
        errors.append(f"Audio too short ({dur:.3f}s)")

    clipped = 0
    if sw == 2 and raw:
        samples = struct.unpack("<" + "h" * (len(raw) // 2), raw)
        clipped = sum(1 for s in samples if s <= -32767 or s >= 32767)
        if clipped > 0:
            warnings.append(f"{clipped} clipped peak samples (±32767)")

    return errors, warnings, f"{ch}ch {sr}Hz {sw*8}bit {dur:.2f}s clipped={clipped}"


def inspect_file(path: Path) -> tuple[int, int]:
    ext = path.suffix.lower()
    if ext not in ALLOWED_EXTS:
        return 0, 0
    size = path.stat().st_size
    errors, warnings, info = [], [], ""
    if size <= 0:
        errors.append("File is empty")
    elif size > MAX_ASSET_BYTES:
        errors.append(f"Exceeds 4 MB budget ({size} bytes)")

    if ext == ".png":
        e, w, info = check_png(path)
    elif ext == ".webp":
        e, w, info = check_webp(path)
    elif ext == ".wav":
        e, w, info = check_wav(path)
    else:
        e, w, info = [], [], "jpeg"

    errors.extend(e)
    warnings.extend(w)
    status = "FAIL" if errors else ("WARN" if warnings else "OK")
    print(f"[{status}] {path} ({size / 1024:.1f} KB) {info}")
    for msg in errors:
        print(f"  ERROR: {msg}")
    for msg in warnings:
        print(f"  WARN:  {msg}")
    return len(errors), len(warnings)


def main(argv: list[str]) -> int:
    targets = argv[1:] or ["assets"]
    files: list[Path] = []
    for raw in targets:
        p = Path(raw)
        if not p.exists():
            print(f"ERROR: path not found: {p}")
            return 2
        if p.is_file():
            files.append(p)
        else:
            files.extend(sorted(f for f in p.rglob("*") if f.is_file()))

    total_checked = 0
    total_errors = 0
    total_warnings = 0
    for f in files:
        if f.suffix.lower() not in ALLOWED_EXTS:
            continue
        total_checked += 1
        e, w = inspect_file(f)
        total_errors += e
        total_warnings += w

    print(
        f"QA summary: {total_checked} asset(s) checked, "
        f"{total_errors} error(s), {total_warnings} warning(s)."
    )
    return 1 if total_errors else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
