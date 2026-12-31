#!/usr/bin/env python3
"""Procedural tiling plaster normal map for the facade shader:
assets/textures/pbr_detail.png (RG = normal x, y; BA flat)."""
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
OUT = Path(__file__).resolve().parents[2] / "assets" / "textures" / "pbr_detail.png"


def noise(rng, lo: float, hi: float) -> np.ndarray:
    """Seamless band-limited noise: features between N/hi and N/lo pixels."""
    f = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(f, f))
    band = np.exp(-((r - (lo + hi) / 2) / ((hi - lo) / 2)) ** 2)
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * band).real
    return a / a.std()


def normals(height: np.ndarray, strength: float):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * strength
    length = np.sqrt(dx * dx + dy * dy + 1.0)
    return -dx / length, -dy / length


def main() -> None:
    rng = np.random.default_rng(3112)
    plaster = noise(rng, 2, 8) * 1.6 + noise(rng, 20, 60) * 0.5 + noise(rng, 70, 140) * 0.25
    flat = np.zeros_like(plaster)
    channels = [*normals(plaster, 0.55), flat, flat]
    img = np.stack([(c * 0.5 + 0.5) * 255.0 for c in channels], axis=-1)
    Image.fromarray(np.clip(img + 0.5, 0, 255).astype(np.uint8), "RGBA").save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
