"""Generates crisp synthesized .wav SFX files for Shadow Gates into assets/sfx/."""
import math
import os
import struct
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")


def write_wav(name: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            clamped = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def sweep(dur: float, f0: float, f1: float, vol: float = 0.5) -> list[float]:
    n = int(SAMPLE_RATE * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = f0 + (f1 - f0) * t
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = (1.0 - t) ** 1.5
        out.append(math.sin(phase) * env * vol)
    return out


def chime(notes: list[float], step: float = 0.08, vol: float = 0.4) -> list[float]:
    out: list[float] = []
    for f in notes:
        out.extend(sweep(step + 0.08, f, f * 1.01, vol))
    return out


if __name__ == "__main__":
    write_wav("slash.wav", sweep(0.14, 900, 220, 0.45))
    write_wav("dash.wav", sweep(0.16, 420, 1200, 0.3))
    write_wav("arise.wav", sweep(0.55, 190, 58, 0.7))
    write_wav("domain.wav", sweep(0.42, 300, 75, 0.65))
    write_wav("crit.wav", sweep(0.18, 1400, 880, 0.5))
    write_wav("level_up.wav", chime([523.25, 659.25, 783.99, 1046.5], 0.07, 0.42))
    print(f"Generated 6 SFX files in {OUT_DIR}")
