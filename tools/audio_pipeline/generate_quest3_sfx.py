"""Synthesizes 5 lightweight 16-bit mono 22050 Hz WAV cues for Quest 3 (Gerbang Walillah)."""

from __future__ import annotations

import json
import math
import random
import struct
import wave
from pathlib import Path

OUT_DIR = Path(r"C:\NewOS\Project\GameDev\Wakatobi\assets\audio\sfx\quest3")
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


def _walillah_whisper() -> str:
    dur = 2.2
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(401)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp * 0.88 + rng.uniform(-1.0, 1.0) * 0.12
        # Soft airy coastal breath + eerie harmonic female-choir formant sweep
        f1 = 520.0 + 95.0 * math.sin(2.0 * math.pi * 0.65 * t)
        f2 = 780.0 + 130.0 * math.cos(2.0 * math.pi * 0.45 * t)
        choir = (
            math.sin(2.0 * math.pi * f1 * t) * 0.36
            + math.sin(2.0 * math.pi * f2 * t) * 0.24
            + math.sin(2.0 * math.pi * 260.0 * t) * 0.18
        )
        env = min(1.0, t / 0.45) * min(1.0, (dur - t) / 0.55)
        vib = 0.85 + 0.15 * math.sin(2.0 * math.pi * 4.5 * t)
        out.append((lp * 0.45 + choir * vib * 0.65) * env)
    return _write_wav("walillah_whisper.wav", out)


def _walillah_ambient() -> str:
    dur = 3.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(402)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp * 0.93 + rng.uniform(-1.0, 1.0) * 0.07
        # Loop-friendly seamless harmonic drone (integer cycles in 3.0s)
        drone = (
            math.sin(2.0 * math.pi * 54.0 * t) * 0.44
            + math.sin(2.0 * math.pi * 81.0 * t) * 0.28
            + math.sin(2.0 * math.pi * 162.0 * t) * 0.14
            + math.sin(2.0 * math.pi * 324.0 * t) * (0.08 + 0.06 * math.sin(2.0 * math.pi * (1.0 / 3.0) * t))
        )
        out.append(drone * 0.72 + lp * 0.28)
    return _write_wav("walillah_ambient.wav", out)


def _relic_chime() -> str:
    dur = 1.4
    n = int(SAMPLE_RATE * dur)
    notes = [523.25, 659.25, 783.99, 1046.50]
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        sample = 0.0
        for idx, freq in enumerate(notes):
            onset = idx * 0.11
            if t >= onset:
                dt = t - onset
                env = min(1.0, dt / 0.012) * math.exp(-dt * 3.8)
                sample += (
                    math.sin(2.0 * math.pi * freq * dt) * 0.42
                    + math.sin(2.0 * math.pi * freq * 2.0 * dt) * 0.16 * math.exp(-dt * 6.0)
                ) * env
        out.append(sample)
    return _write_wav("relic_chime.wav", out)


def _gerbang_open() -> str:
    dur = 2.4
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(404)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp * 0.91 + rng.uniform(-1.0, 1.0) * 0.09
        rumble_env = min(1.0, t / 0.25) * math.exp(-max(0.0, t - 0.5) * 1.1)
        chord_env = min(1.0, max(0.0, t - 0.35) / 0.35) * min(1.0, (dur - t) / 0.5)
        chord = (
            math.sin(2.0 * math.pi * 65.41 * t) * 0.45
            + math.sin(2.0 * math.pi * 98.00 * t) * 0.30
            + math.sin(2.0 * math.pi * 146.83 * t) * 0.22
            + math.sin(2.0 * math.pi * 220.00 * t) * 0.14
        )
        out.append(lp * rumble_env * 0.85 + chord * chord_env * 0.7)
    return _write_wav("gerbang_open.wav", out)


def _walillah_restore() -> str:
    dur = 2.8
    n = int(SAMPLE_RATE * dur)
    # Warm ascending major-ninth shimmer chord (C4 - E4 - G4 - B4 - D5)
    freqs = [261.63, 329.63, 392.00, 493.88, 587.33]
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        sample = 0.0
        for idx, freq in enumerate(freqs):
            onset = idx * 0.16
            if t >= onset:
                dt = t - onset
                att = min(1.0, dt / 0.08)
                rel = min(1.0, (dur - t) / 0.65)
                shimmer = 1.0 + 0.12 * math.sin(2.0 * math.pi * 5.0 * dt)
                sample += (
                    math.sin(2.0 * math.pi * freq * dt) * 0.34
                    + math.sin(2.0 * math.pi * freq * 2.0 * dt) * 0.10
                ) * att * rel * shimmer
        out.append(sample)
    return _write_wav("walillah_restore.wav", out)


if __name__ == "__main__":
    generated = [
        _walillah_whisper(),
        _walillah_ambient(),
        _relic_chime(),
        _gerbang_open(),
        _walillah_restore(),
    ]
    print(json.dumps({"generated": generated}, indent=2))
