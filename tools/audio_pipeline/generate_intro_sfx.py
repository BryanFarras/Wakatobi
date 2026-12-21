"""Synthesizes 5 lightweight 16-bit mono 22050 Hz WAV cues for the Wakatobi Intro cutscene."""

from __future__ import annotations

import json
import math
import random
import struct
import wave
from pathlib import Path

OUT_DIR = Path(r"C:\NewOS\Project\GameDev\Wakatobi\assets\audio\sfx\intro")
SAMPLE_RATE = 22050


def _write_wav(filename: str, samples: list[float]) -> str:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    path = OUT_DIR / filename
    peak = max((abs(s) for s in samples), default=1.0)
    scale = min(1.0, 0.9 / max(peak, 1e-6)) * 32767.0
    pcm = bytearray()
    for s in samples:
        val = max(-32767, min(32767, int(s * scale)))
        pcm.extend(struct.pack("<h", val))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))
    return str(path)


def _luggage_trunk() -> str:
    dur = 2.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(42)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        lp = lp * 0.88 + noise * 0.12
        val = 0.0
        # 0.0..1.35s suitcase wheels rolling with bumpy click cadence
        if t < 1.35:
            bump = 0.55 + 0.45 * abs(math.sin(2 * math.pi * 11.0 * t))
            env = min(1.0, t / 0.1) * min(1.0, (1.35 - t) / 0.15)
            val += lp * bump * env * 0.65
        # 1.45s trunk thump
        if 1.42 <= t < 1.85:
            dt = t - 1.42
            freq = 95.0 * math.exp(-dt * 12.0) + 38.0
            thump = math.sin(2 * math.pi * freq * dt) * math.exp(-dt * 14.0)
            val += (thump * 0.8 + lp * math.exp(-dt * 20.0) * 0.35)
        out.append(val)
    return _write_wav("luggage_trunk.wav", out)


def _car_door_engine() -> str:
    dur = 2.2
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(101)
    lp = 0.0
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        lp = lp * 0.90 + noise * 0.10
        val = 0.0
        # Soft footsteps at 0.1s and 0.38s
        for step_t in (0.08, 0.36):
            if step_t <= t < step_t + 0.08:
                dt = t - step_t
                val += lp * math.exp(-dt * 40.0) * 0.45
        # Heavy car door shut at 0.62s
        if 0.62 <= t < 0.95:
            dt = t - 0.62
            thud = math.sin(2 * math.pi * (82.0 * math.exp(-dt * 16.0) + 34.0) * dt)
            val += (thud * 0.9 + lp * 0.4) * math.exp(-dt * 18.0)
        # Starter crank (1.05..1.45) + warm idle hum (1.45..2.2)
        if t >= 1.05:
            dt = t - 1.05
            crank = 0.5 + 0.5 * math.sin(2 * math.pi * 8.5 * dt) if dt < 0.42 else 1.0
            rpm = 28.0 if dt < 0.42 else 36.0
            rumble = (
                math.sin(2 * math.pi * rpm * dt) * 0.45
                + math.sin(2 * math.pi * rpm * 2.0 * dt) * 0.25
                + lp * 0.25
            )
            env = min(1.0, dt / 0.08) * (1.0 if t < 1.95 else (2.2 - t) / 0.25)
            val += rumble * crank * max(0.0, env) * 0.65
        out.append(val)
    return _write_wav("car_door_engine.wav", out)


def _car_road_loop() -> str:
    dur = 3.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(202)
    lp = 0.0
    # Warm periodic low engine/road hum + softly filtered road noise that loops cleanly
    noise_buf: list[float] = []
    for _ in range(n):
        lp = lp * 0.94 + rng.uniform(-1.0, 1.0) * 0.06
        noise_buf.append(lp)
    out: list[float] = []
    xfade = int(0.15 * SAMPLE_RATE)
    for i in range(n):
        t = i / SAMPLE_RATE
        # Integer cycles over 3.0s -> exact loop boundary phase match
        engine = (
            math.sin(2 * math.pi * 34.0 * t) * 0.30
            + math.sin(2 * math.pi * 68.0 * t) * 0.16
            + math.sin(2 * math.pi * 102.0 * t) * 0.08
        )
        n_sample = noise_buf[i]
        if i < xfade:
            alpha = i / xfade
            n_sample = n_sample * alpha + noise_buf[n - xfade + i] * (1.0 - alpha)
        out.append((engine + n_sample * 0.55) * 0.35)
    return _write_wav("car_road_loop.wav", out)


def _phone_jingle() -> str:
    dur = 0.95
    n = int(SAMPLE_RATE * dur)
    notes = [(0.0, 523.25), (0.14, 659.25), (0.28, 783.99), (0.44, 1046.50)]
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for start, freq in notes:
            if t >= start:
                dt = t - start
                env = min(1.0, dt / 0.012) * math.exp(-dt * 6.5)
                val += (math.sin(2 * math.pi * freq * dt) * 0.75 + math.sin(2 * math.pi * freq * 2.0 * dt) * 0.25) * env
        out.append(val * 0.45)
    return _write_wav("phone_jingle.wav", out)


def _school_bell() -> str:
    dur = 2.2
    n = int(SAMPLE_RATE * dur)
    out: list[float] = []
    # Dual classic Indonesian school chime (G5 -> E5 -> C5 + shimmer harmonics)
    strikes = [(0.05, 783.99), (0.55, 659.25), (1.05, 523.25)]
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for start, freq in strikes:
            if t >= start:
                dt = t - start
                env = min(1.0, dt / 0.008) * math.exp(-dt * 2.8)
                bell = (
                    math.sin(2 * math.pi * freq * dt) * 0.65
                    + math.sin(2 * math.pi * freq * 2.0 * dt) * 0.22
                    + math.sin(2 * math.pi * freq * 3.01 * dt) * 0.13
                )
                val += bell * env
        out.append(val * 0.55)
    return _write_wav("school_bell.wav", out)


def main() -> None:
    files = [
        _luggage_trunk(),
        _car_door_engine(),
        _car_road_loop(),
        _phone_jingle(),
        _school_bell(),
    ]
    print(json.dumps({"generated": files}, indent=2))


if __name__ == "__main__":
    main()
