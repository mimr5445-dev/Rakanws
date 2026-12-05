#!/usr/bin/env python3
"""Generate the placeholder WAV files referenced by the core_fx asset pack.

These are SYNTHESISED placeholders — recorded to prove the audio pipeline
(asset id -> media path -> AudioStreamPlayer -> timeline event), not to sound
good. Replace them with real assets later; the asset ids stay the same.

Usage:  python3 tools/asset_importers/generate_placeholder_audio.py
"""
from __future__ import annotations

import math
import os
import random
import struct
import wave

RATE = 22050
OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    "content", "asset_packs", "core_fx", "audio",
)


def write_wav(name: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = bytearray()
        for s in samples:
            clipped = max(-1.0, min(1.0, s))
            frames += struct.pack("<h", int(clipped * 32767))
        w.writeframes(bytes(frames))
    print(f"wrote {path} ({os.path.getsize(path)} bytes)")


def cannon_fire(duration_ms: int = 700) -> list[float]:
    n = int(RATE * duration_ms / 1000)
    rng = random.Random(7)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 9.0)
        noise = rng.uniform(-1, 1) * 0.75
        thump = math.sin(2 * math.pi * 62 * t) * 0.55 + math.sin(2 * math.pi * 41 * t) * 0.35
        crack = math.sin(2 * math.pi * 900 * t) * math.exp(-t * 60.0) * 0.4
        out.append((noise * 0.5 + thump + crack) * env)
    return out


def metal_hit(duration_ms: int = 400) -> list[float]:
    n = int(RATE * duration_ms / 1000)
    rng = random.Random(11)
    out = []
    partials = [(1180, 0.5), (1740, 0.32), (2590, 0.22), (3310, 0.14)]
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 12.0)
        s = sum(a * math.sin(2 * math.pi * f * t) for f, a in partials)
        s += rng.uniform(-1, 1) * math.exp(-t * 45.0) * 0.35
        out.append(s * env * 0.7)
    return out


def tank_idle(duration_ms: int = 2000) -> list[float]:
    n = int(RATE * duration_ms / 1000)
    rng = random.Random(3)
    out = []
    for i in range(n):
        t = i / RATE
        base = math.sin(2 * math.pi * 48 * t) * 0.4 + math.sin(2 * math.pi * 96 * t) * 0.18
        wobble = 1.0 + 0.15 * math.sin(2 * math.pi * 0.7 * t)
        grit = rng.uniform(-1, 1) * 0.06
        fade = min(1.0, t * 6.0) * min(1.0, (duration_ms / 1000 - t) * 6.0)
        out.append((base * wobble + grit) * 0.6 * fade)
    return out


def tense_drive(duration_ms: int = 6000, bpm: int = 96) -> list[float]:
    n = int(RATE * duration_ms / 1000)
    beat = 60.0 / bpm
    out = [0.0] * n
    # simple kick + bass pulse grid
    t_beat = 0
    while t_beat * beat < duration_ms / 1000:
        start = int(t_beat * beat * RATE)
        length = int(0.16 * RATE)
        for i in range(length):
            idx = start + i
            if idx >= n:
                break
            t = i / RATE
            out[idx] += math.exp(-t * 22.0) * math.sin(2 * math.pi * 58 * t) * 0.5
        t_beat += 1
    for i in range(n):
        t = i / RATE
        bass = math.sin(2 * math.pi * 73.4 * t) * 0.09
        pad = math.sin(2 * math.pi * 146.8 * t) * 0.04
        fade = min(1.0, t * 4.0) * min(1.0, (duration_ms / 1000 - t) * 4.0)
        out[i] = (out[i] + bass + pad) * fade
    return out


def main() -> None:
    write_wav("cannon_fire.wav", cannon_fire())
    write_wav("metal_hit.wav", metal_hit())
    write_wav("tank_idle.wav", tank_idle())
    write_wav("tense_drive.wav", tense_drive())


if __name__ == "__main__":
    main()
