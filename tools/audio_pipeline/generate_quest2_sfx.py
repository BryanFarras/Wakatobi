"""Synthesizes 3 lightweight 16-bit mono 22050 Hz WAV cues for Quest 2 (Kayak Chase & Imbu)."""

from __future__ import annotations

import json
import math
import random
import struct
import wave
from pathlib import Path

OUT_DIR = Path(r"C:\NewOS\Project\GameDev\Wakatobi\assets\audio\sfx\quest2")
SAMPLE_RATE = 22050


def _write_wav(filename: str, samples: list[float]) -> str:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    path = OUT_DIR / filename
    peak = max((abs(s) for s in samples), default=1.0)
    scale = min(1.0, 0.9 / max(peak, 1e-6)) * 32767.0
    pcm = bytearray()
    for s in samples:
        pcm.extend(struct.pack("<h", max(-32767, min(32767, int(s * scale)))))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))
    return str(path)


def _kayak_splash() -> str:
    dur = 0.36
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(301)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp * 0.72 + rng.uniform(-1.0, 1.0) * 0.28
        env = min(1.0, t / 0.025) * math.exp(-t * 9.5)
        scoop = math.sin(2 * math.pi * (220.0 - 110.0 * t) * t) * math.exp(-t * 14.0) * 0.35
        out.append((lp * 0.75 + scoop) * env)
    return _write_wav("kayak_splash.wav", out)


def _whirlpool_surge() -> str:
    dur = 2.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(302)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp * 0.90 + rng.uniform(-1.0, 1.0) * 0.10
        swirl = 0.55 + 0.45 * math.sin(2 * math.pi * (2.5 + t * 2.0) * t)
        drone = math.sin(2 * math.pi * (48.0 + t * 18.0) * t) * 0.40
        env = min(1.0, t / 0.3) * min(1.0, (dur - t) / 0.35)
        out.append((lp * swirl * 0.8 + drone) * env)
    return _write_wav("whirlpool_surge.wav", out)


def _imbu_wave_crash() -> str:
    dur = 2.4
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(303)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp * 0.84 + rng.uniform(-1.0, 1.0) * 0.16
        # Deep mythic low guardian chord (A1 + E2 + C3 shimmer) + ocean crash swell
        chord = (
            math.sin(2 * math.pi * 55.0 * t) * 0.45
            + math.sin(2 * math.pi * 82.41 * t) * 0.28
            + math.sin(2 * math.pi * 130.81 * t) * 0.16
        ) * math.exp(-t * 1.1)
        crash_env = min(1.0, t / 0.15) * math.exp(-max(0.0, t - 0.15) * 1.6)
        out.append((lp * crash_env * 0.85 + chord * 0.65))
    return _write_wav("imbu_wave_crash.wav", out)


if __name__ == "__main__":
    print(json.dumps({"generated": [_kayak_splash(), _whirlpool_surge(), _imbu_wave_crash()]}, indent=2))
