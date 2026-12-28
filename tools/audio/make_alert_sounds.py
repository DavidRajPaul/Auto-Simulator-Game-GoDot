#!/usr/bin/env python3
"""Original alert sounds, synthesised from scratch (no samples, no licence to clear).

  assets/audio/ui/rating_drop.ogg       a dark two-note "uh-oh" when the driver's rating falls
  assets/audio/vehicle/police_siren.ogg a fast, harsh yelp that loops without a seam

The ambulance (TrafficVehicleAI._setup_emergency) is a smooth sine, 500-1000 Hz, one slow wave every
2 s. The police yelp is a buzzing horn tone, 700-1500 Hz, four quick whoops a second.
Run: python3 tools/audio/make_alert_sounds.py   (numpy, ffmpeg)
"""
import subprocess
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"


def save(path: Path, x: np.ndarray, peak: float) -> None:
    x = x / np.abs(x).max() * peak
    pcm = (x * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1", str(path)], input=pcm, check=True)


def smooth(x: np.ndarray, hz: float) -> np.ndarray:
    """Soft low-pass in the frequency domain (wraps round, so a loop stays a loop)."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / hz) ** 4), len(x))


def rating_drop() -> np.ndarray:
    n = int(SR * 1.7)
    t = np.arange(n) / SR
    out = np.zeros(n)

    def note(at: float, hz: float, length: float, level: float) -> None:
        u = np.clip(t - at, 0, None)
        on = t >= at
        env = np.minimum(u / 0.012, 1) * np.exp(-u / length) * on
        bend = hz * (1 - 0.03 * np.clip(u / 0.7, 0, 1))  # sags as it dies
        ph = 2 * np.pi * np.cumsum(bend * on) / SR
        tone = sum(np.sin(ph * k) / k ** 1.25 * np.exp(-u * k * 0.9) for k in range(1, 9))
        out[:] += level * env * (tone + 0.5 * np.sin(ph * 1.0595))  # a semitone rub: uneasy

    def drum(at: float, level: float) -> None:
        u = np.clip(t - at, 0, None)
        on = t >= at
        ph = 2 * np.pi * np.cumsum((58 + 70 * np.exp(-u / 0.035)) * on) / SR
        out[:] += level * np.sin(ph) * np.exp(-u / 0.22) * on

    drum(0.0, 1.5)
    note(0.0, 233.1, 0.34, 0.75)   # B flat
    drum(0.30, 1.8)
    note(0.30, 164.8, 0.62, 1.0)   # down to E: the tritone
    rng = np.random.default_rng(4)
    hit = smooth(rng.standard_normal(n), 1800)
    out += 0.5 * hit * (np.exp(-t / 0.02) + np.exp(-np.clip(t - 0.30, 0, None) / 0.02) * (t >= 0.30))
    # Phone speakers lose the lows: gentle saturation adds overtones they can play.
    out = np.tanh(out * 1.3)
    return out * np.minimum(1, (t[-1] - t) / 0.25)


def police_siren() -> np.ndarray:
    whoops, rate = 8, 4.0
    n = int(SR * whoops / rate)
    u = (np.arange(n) / SR * rate) % 1.0
    sweep = np.where(u < 0.72, u / 0.72, 1 - (u - 0.72) / 0.28)  # quick rise, quicker fall
    hz = 700 * (1500 / 700) ** (0.5 - 0.5 * np.cos(np.pi * sweep))
    cycles = np.cumsum(hz) / SR
    cycles *= round(cycles[-1]) / cycles[-1]  # whole cycles: the loop closes without a click
    ph = 2 * np.pi * cycles
    tone = sum(np.sin(ph * k) / k for k in (1, 3, 5, 7)) + 0.35 * np.sin(ph * 2)
    return smooth(np.tanh(tone * 1.6), 5200)


if __name__ == "__main__":
    save(OUT / "ui" / "rating_drop.ogg", rating_drop(), 0.89)
    save(OUT / "vehicle" / "police_siren.ogg", police_siren(), 0.7)
    print("ok")
