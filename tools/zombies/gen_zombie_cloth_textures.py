# -*- coding: utf-8 -*-
"""
Generate 6 distinct seamless 512x512 weathered zombie clothing textures
in models/zombies/textures/ so zombies wear varied desert/tactical/hazmat/nomad outfits
instead of identical blue jeans.
"""

import os
import numpy as np
from PIL import Image

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT_DIR, "models", "zombies", "textures")
os.makedirs(OUT_DIR, exist_ok=True)
SIZE = 512


def _tile_noise(rng, scale: int, octaves: int = 3) -> np.ndarray:
    acc = np.zeros((SIZE, SIZE), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        gs = max(4, scale * (1 << o))
        grid = rng.uniform(0.0, 1.0, (gs, gs)).astype(np.float32)
        img = Image.fromarray((grid * 255.0).astype(np.uint8), mode="L")
        up = np.asarray(img.resize((SIZE, SIZE), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
        acc += up * amp
        norm += amp
        amp *= 0.5
    return acc / max(norm, 1e-5)


def _weave(strength: float = 0.06) -> np.ndarray:
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    w = (np.sin(x * (2.0 * np.pi / 4.0)) * 0.5 + np.sin(y * (2.0 * np.pi / 4.0)) * 0.5) * strength
    return w.astype(np.float32)


def _add_grime_and_seams(rgb: np.ndarray, rng, seam_col=(0.15, 0.14, 0.13), blood_prob=0.35) -> np.ndarray:
    n = _tile_noise(rng, 10, 4)
    dirt = np.clip((n - 0.52) * 2.2, 0.0, 1.0)[..., None]
    rgb = rgb * (1.0 - dirt * 0.35) + np.array([0.36, 0.29, 0.20], dtype=np.float32) * (dirt * 0.35)

    # Vertical / horizontal stitched cargo seams
    for sx in (128, 384):
        rgb[:, sx - 2 : sx + 2] = rgb[:, sx - 2 : sx + 2] * 0.65 + np.array(seam_col) * 0.35
    rgb[254:258, :] = rgb[254:258, :] * 0.70 + np.array(seam_col) * 0.30

    if rng.random() < blood_prob:
        bn = _tile_noise(rng, 8, 3)
        splat = np.clip((bn - 0.68) * 3.5, 0.0, 0.75)[..., None]
        rgb = rgb * (1.0 - splat) + np.array([0.24, 0.03, 0.025], dtype=np.float32) * splat

    w = _weave(0.055)[..., None]
    rgb = np.clip(rgb + w, 0.02, 0.98)
    return (rgb * 255.0).astype(np.uint8)


def save_tex(name: str, rgb_u8: np.ndarray) -> None:
    p = os.path.join(OUT_DIR, name)
    Image.fromarray(rgb_u8, mode="RGB").save(p)
    print("WROTE:", p)


def main():
    # 1. Desert splinter camo (tan / ochre / brown)
    rng = np.random.default_rng(101)
    n1 = _tile_noise(rng, 6, 3)
    n2 = _tile_noise(rng, 9, 2)
    rgb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    rgb[:] = np.array([0.62, 0.53, 0.37])
    rgb[n1 > 0.54] = np.array([0.46, 0.38, 0.26])
    rgb[n2 > 0.64] = np.array([0.74, 0.66, 0.48])
    rgb[n1 < 0.30] = np.array([0.33, 0.28, 0.21])
    save_tex("cloth_desert_camo.png", _add_grime_and_seams(rgb, rng, blood_prob=0.4))

    # 2. Tactical charcoal black ripstop
    rng = np.random.default_rng(202)
    n = _tile_noise(rng, 12, 3)
    rgb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    rgb[:] = np.array([0.16, 0.17, 0.19]) + (n[..., None] - 0.5) * 0.08
    # Ripstop grid
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    rip = ((x % 16 == 0) | (y % 16 == 0)).astype(np.float32)[..., None] * 0.05
    rgb += rip
    save_tex("cloth_tactical_black.png", _add_grime_and_seams(rgb, rng, seam_col=(0.08, 0.08, 0.09), blood_prob=0.3))

    # 3. Sun-bleached wasteland burlap rags
    rng = np.random.default_rng(303)
    n = _tile_noise(rng, 8, 4)
    rgb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    rgb[:] = np.array([0.58, 0.51, 0.39]) + (n[..., None] - 0.5) * 0.18
    # Coarse burlap fibers
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    burlap = (np.sin(x * 1.1) * 0.06 + np.sin(y * 1.1) * 0.06)[..., None]
    rgb += burlap
    save_tex("cloth_wasteland_rags.png", _add_grime_and_seams(rgb, rng, blood_prob=0.6))

    # 4. Industrial hazmat rust-orange jumpsuit
    rng = np.random.default_rng(404)
    n = _tile_noise(rng, 7, 3)
    rgb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    rgb[:] = np.array([0.66, 0.34, 0.15]) + (n[..., None] - 0.5) * 0.14
    # Oil grease patches
    oil = np.clip((_tile_noise(rng, 6, 3) - 0.58) * 2.8, 0.0, 0.75)[..., None]
    rgb = rgb * (1.0 - oil) + np.array([0.14, 0.13, 0.12]) * oil
    save_tex("cloth_hazmat_rust.png", _add_grime_and_seams(rgb, rng, blood_prob=0.25))

    # 5. Military drab olive fatigues
    rng = np.random.default_rng(505)
    n = _tile_noise(rng, 8, 3)
    rgb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    rgb[:] = np.array([0.30, 0.35, 0.22]) + (n[..., None] - 0.5) * 0.12
    save_tex("cloth_military_olive.png", _add_grime_and_seams(rgb, rng, blood_prob=0.5))

    # 6. Crimson desert nomad cloth
    rng = np.random.default_rng(606)
    n = _tile_noise(rng, 8, 3)
    rgb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    rgb[:] = np.array([0.44, 0.18, 0.15]) + (n[..., None] - 0.5) * 0.13
    save_tex("cloth_crimson_nomad.png", _add_grime_and_seams(rgb, rng, blood_prob=0.35))


if __name__ == "__main__":
    main()
