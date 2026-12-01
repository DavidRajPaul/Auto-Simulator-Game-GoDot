#!/usr/bin/env python3
"""Bakes assets/audio/ambience/rain_storm_loop.ogg: a heavy downpour bed, seamless loop.

Dec 1 owner report: "the rain sounds are not natural or realistic" in a thunderstorm. The only
rain recording is a car-roof drum (rain_roof_loop.ogg), which is the sound of rain on one
surface. A real downpour is a wide hiss of millions of small impacts, thousands of individual
drops with a bright "tick", and a low body from rain on roofs and tarmac. The three layers here
are mixed to match that and are layered UNDER the roof loop by AmbienceAudio while it storms.

The file is generated (not recorded), so there is no licence to track: it is ours.

    python3 tools/assets/make_storm_rain.py          # writes the ogg (needs numpy, scipy, ffmpeg)
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
LOOP_S = 28.0
XFADE_S = 2.5
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio" / "ambience" / "rain_storm_loop.ogg"
TARGET_RMS_DB = -21.0


def band(x: np.ndarray, lo: float, hi: float, order: int = 3) -> np.ndarray:
    sos = butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return sosfilt(sos, x)


def lowpass(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    return sosfilt(butter(order, hz, btype="low", fs=SR, output="sos"), x)


def slow_wobble(rng: np.random.Generator, n: int, depth: float, hz: float) -> np.ndarray:
    """Gusts: a slowly drifting gain around 1."""
    k = max(int(SR / hz / 4), 1)
    pts = rng.normal(0.0, 1.0, n // k + 3)
    env = np.interp(np.arange(n), np.arange(len(pts)) * k, pts)
    env = lowpass(env, hz)
    env /= max(np.abs(env).max(), 1e-6)
    return 1.0 + depth * env


def channel(rng: np.random.Generator, n: int) -> np.ndarray:
    white = rng.normal(0.0, 1.0, n)
    # Layer 1: the hiss. Dense impacts: 700 Hz - 9 kHz, tilted so the top is softer.
    hiss = band(white, 700, 9000) * 0.55 + band(rng.normal(0, 1, n), 2500, 7500) * 0.45
    hiss *= slow_wobble(rng, n, 0.12, 0.35)
    # Layer 2: the body. Rain on roofs, tarmac and the canvas hood: 90 - 450 Hz.
    body = band(rng.normal(0, 1, n), 90, 450) * 0.9
    body *= slow_wobble(rng, n, 0.2, 0.2)
    # Layer 3: single drops. A few hundred per second, each a 1-5 ms ringing tick at 2-8 kHz.
    drops = np.zeros(n + 2000)
    rate = 520.0
    count = int(rate * n / SR)
    pos = rng.integers(0, n, count)
    amp = rng.pareto(3.0, count) * 0.35 + 0.08
    freq = rng.uniform(2200, 8200, count)
    dur = rng.uniform(0.0012, 0.0050, count)
    for p, a, f, d in zip(pos, amp, freq, dur):
        m = int(d * SR)
        t = np.arange(m) / SR
        drops[p:p + m] += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / (d * 0.35))
    drops = drops[:n]
    # The harder, nearer drops that hit a hood or a puddle: a short low "plop" beside the tick.
    heavy = np.zeros(n + 4000)
    for p in rng.integers(0, n, int(34 * n / SR)):
        m = int(0.035 * SR)
        t = np.arange(m) / SR
        f = rng.uniform(260, 640)
        heavy[p:p + m] += rng.uniform(0.25, 0.7) * np.sin(2 * np.pi * f * t * (1.0 + 0.8 * t * 30)) * np.exp(-t / 0.009)
    heavy = heavy[:n]
    mix = hiss * 1.0 + body * 0.75 + drops * 0.9 + heavy * 0.45
    return mix


def main() -> int:
    rng = np.random.default_rng(20261201)
    n = int((LOOP_S + XFADE_S) * SR)
    left, right = channel(rng, n), channel(rng, n)
    stereo = np.stack([left, right], axis=1)
    # Seamless loop: the tail fades into the head with an equal-power cross-fade.
    x = int(XFADE_S * SR)
    out_len = n - x
    t = np.linspace(0.0, np.pi / 2, x)[:, None]
    loop = stereo[:out_len].copy()
    loop[:x] = stereo[:x] * np.sin(t) + stereo[out_len:out_len + x] * np.cos(t)
    # Level: constant RMS, peaks well under 0 dBFS.
    rms = np.sqrt((loop ** 2).mean())
    loop *= 10 ** (TARGET_RMS_DB / 20.0) / rms
    peak = np.abs(loop).max()
    if peak > 0.89:
        loop *= 0.89 / peak
    pcm = (np.clip(loop, -1.0, 1.0) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "rain.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        OUT.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "4", str(OUT)], check=True)
    print(f"wrote {OUT} ({OUT.stat().st_size // 1024} KB, {out_len / SR:.1f} s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
