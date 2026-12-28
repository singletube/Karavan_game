import os
import math
import numpy as np
import bpy

NPC_TEX_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\npcs"


def _save_rgba_png(path: str, rgba: np.ndarray, colorspace: str = "sRGB") -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    h, w, _ = rgba.shape
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    flipped = np.flipud(rgba).astype(np.float32).ravel()
    img.pixels.foreach_set(flipped)
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def _height_to_normal(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
    """Convert seamless 2D height map [0..1] to tangent-space normal RGBA [0..1]."""
    tl = np.roll(np.roll(height, 1, axis=0), 1, axis=1)
    t  = np.roll(height, 1, axis=0)
    tr = np.roll(np.roll(height, 1, axis=0), -1, axis=1)
    l  = np.roll(height, 1, axis=1)
    r  = np.roll(height, -1, axis=1)
    bl = np.roll(np.roll(height, -1, axis=0), 1, axis=1)
    b  = np.roll(height, -1, axis=0)
    br = np.roll(np.roll(height, -1, axis=0), -1, axis=1)

    dx = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl)
    dy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr)

    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)

    rgba = np.empty((height.shape[0], height.shape[1], 4), dtype=np.float32)
    rgba[..., 0] = nx * inv_len * 0.5 + 0.5
    rgba[..., 1] = ny * inv_len * 0.5 + 0.5
    rgba[..., 2] = nz * inv_len * 0.5 + 0.5
    rgba[..., 3] = 1.0
    return np.clip(rgba, 0.0, 1.0)


def _tileable_fbm(res: int, seed: int = 42, octaves: int = 5, base_freq: int = 2) -> np.ndarray:
    """Seamless periodic harmonic FBM noise [0..1]."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:res, 0:res]
    u = x * (2.0 * math.pi / res)
    v = y * (2.0 * math.pi / res)

    acc = np.zeros((res, res), dtype=np.float32)
    amp = 0.5
    for oct_i in range(octaves):
        freq = base_freq * (2 ** oct_i)
        for _ in range(4):
            kx = int(rng.integers(1, freq + 1))
            ky = int(rng.integers(1, freq + 1))
            if rng.random() < 0.5:
                kx = -kx
            ph = float(rng.uniform(0.0, math.tau))
            acc += amp * 0.25 * np.sin(u * kx + v * ky + ph)
        amp *= 0.5
    lo, hi = float(acc.min()), float(acc.max())
    return (acc - lo) / max(1e-5, hi - lo)


def _tileable_voronoi(res: int, cells: int, seed: int = 11) -> tuple[np.ndarray, np.ndarray]:
    """Seamless tileable Worley/Voronoi distance (F1, F2-F1) on a jittered grid."""
    rng = np.random.default_rng(seed)
    pts_x = (np.arange(cells)[:, None] + rng.uniform(0.15, 0.85, (cells, cells))) / cells
    pts_y = (np.arange(cells)[None, :] + rng.uniform(0.15, 0.85, (cells, cells))) / cells

    y, x = np.mgrid[0:res, 0:res]
    u = x / float(res)
    v = y / float(res)

    d1 = np.full((res, res), 10.0, dtype=np.float32)
    d2 = np.full((res, res), 10.0, dtype=np.float32)

    gx = np.floor(u * cells).astype(np.int32)
    gy = np.floor(v * cells).astype(np.int32)

    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            nx = (gx + dx) % cells
            ny = (gy + dy) % cells
            px = pts_x[nx, ny] + (gx + dx - nx) / float(cells)
            py = pts_y[nx, ny] + (gy + dy - ny) / float(cells)
            dist = np.sqrt((u - px) ** 2 + (v - py) ** 2) * cells
            mask1 = dist < d1
            d2 = np.where(mask1, d1, np.minimum(d2, dist))
            d1 = np.where(mask1, dist, d1)

    return np.clip(d1, 0.0, 1.5), np.clip(d2 - d1, 0.0, 1.5)


def _save_pair(stem: str, rgb: np.ndarray, height: np.ndarray, normal_strength: float) -> None:
    albedo = np.ones((rgb.shape[0], rgb.shape[1], 4), dtype=np.float32)
    albedo[..., :3] = np.clip(rgb, 0.0, 1.0)
    _save_rgba_png(os.path.join(NPC_TEX_DIR, f"{stem}.png"), albedo, "sRGB")
    normal = _height_to_normal(np.clip(height, 0.0, 1.0), strength=normal_strength)
    _save_rgba_png(os.path.join(NPC_TEX_DIR, f"{stem}_normal.png"), normal, "Non-Color")
    print(f"GENERATED_TEX: {stem}.png + {stem}_normal.png")


def gen_human_skin(res: int = 1024) -> None:
    fbm_broad = _tileable_fbm(res, seed=101, octaves=4, base_freq=2)
    fbm_fine = _tileable_fbm(res, seed=102, octaves=5, base_freq=12)
    f1_pores, edge_pores = _tileable_voronoi(res, cells=64, seed=103)
    _, edge_micro = _tileable_voronoi(res, cells=28, seed=104)

    # Pores are small dimples; micro-creases are subtle skin lines
    pores = np.clip(1.0 - np.exp(-f1_pores * 3.5), 0.0, 1.0)
    creases = np.clip(edge_micro * 4.5, 0.0, 1.0)

    base = np.array([0.74, 0.54, 0.39], dtype=np.float32)
    sunburn = np.array([0.66, 0.44, 0.31], dtype=np.float32)
    grime = np.array([0.48, 0.37, 0.27], dtype=np.float32)

    t_mottle = fbm_broad[..., None]
    rgb = base * (1.0 - t_mottle * 0.38) + sunburn * (t_mottle * 0.38)
    # Subtle desert grime in creases & pores
    grime_mask = np.clip((1.0 - creases) * 0.35 + (1.0 - pores) * 0.25 + (fbm_fine - 0.5) * 0.2, 0.0, 0.45)[..., None]
    rgb = rgb * (1.0 - grime_mask) + grime * grime_mask

    height = np.clip(0.55 + pores * 0.20 + creases * 0.12 + (fbm_fine - 0.5) * 0.15, 0.0, 1.0)
    _save_pair("human_skin", rgb, height, normal_strength=1.35)


def gen_shemagh_weave(res: int = 1024) -> None:
    y, x = np.mgrid[0:res, 0:res]
    u = x / float(res)
    v = y / float(res)
    fbm = _tileable_fbm(res, seed=201, octaves=4, base_freq=3)

    # Authentic cotton warp/weft weave
    warp = 0.5 + 0.5 * np.sin(u * 128.0 * math.tau)
    weft = 0.5 + 0.5 * np.sin(v * 128.0 * math.tau)
    checker = ((np.floor(u * 128.0) + np.floor(v * 128.0)) % 2.0)
    weave = warp * checker + weft * (1.0 - checker)

    # Traditional keffiyeh houndstooth/grid pattern
    gx = (u * 16.0) % 1.0
    gy = (v * 16.0) % 1.0
    band_x = (np.sin(u * 8.0 * math.tau) > 0.35).astype(np.float32)
    band_y = (np.sin(v * 8.0 * math.tau) > 0.35).astype(np.float32)
    hound = (((gx < 0.5) ^ (gy < 0.5)) & ((gx < 0.25) | (gy < 0.25))).astype(np.float32)
    pattern = np.clip(np.maximum(band_x * band_y, hound * 0.75), 0.0, 1.0)

    c_cream = np.array([0.86, 0.80, 0.70], dtype=np.float32)
    c_crimson = np.array([0.48, 0.16, 0.13], dtype=np.float32)
    c_dust = np.array([0.66, 0.56, 0.44], dtype=np.float32)

    rgb = c_cream * (1.0 - pattern[..., None] * 0.78) + c_crimson * (pattern[..., None] * 0.78)
    rgb = rgb * (0.88 + 0.16 * weave[..., None])
    dust_m = np.clip((fbm - 0.35) * 0.45, 0.0, 0.35)[..., None]
    rgb = rgb * (1.0 - dust_m) + c_dust * dust_m

    height = np.clip(weave * 0.65 + fbm * 0.35, 0.0, 1.0)
    _save_pair("shemagh_weave", rgb, height, normal_strength=1.8)


def gen_duster_canvas(res: int = 1024) -> None:
    y, x = np.mgrid[0:res, 0:res]
    u = x / float(res)
    v = y / float(res)
    fbm_low = _tileable_fbm(res, seed=301, octaves=4, base_freq=2)
    fbm_hi = _tileable_fbm(res, seed=302, octaves=5, base_freq=10)

    warp = 0.5 + 0.5 * np.sin(u * 160.0 * math.tau + (fbm_hi - 0.5) * 0.6)
    weft = 0.5 + 0.5 * np.sin(v * 160.0 * math.tau + (fbm_hi - 0.5) * 0.6)
    canvas = (warp * 0.52 + weft * 0.48)

    c_ochre = np.array([0.68, 0.55, 0.38], dtype=np.float32)
    c_bleached = np.array([0.78, 0.67, 0.50], dtype=np.float32)
    c_weathered = np.array([0.50, 0.39, 0.27], dtype=np.float32)

    rgb = c_ochre * (1.0 - fbm_low[..., None] * 0.4) + c_bleached * (fbm_low[..., None] * 0.4)
    wear = np.clip((fbm_hi - 0.45) * 0.55, 0.0, 0.45)[..., None]
    rgb = rgb * (1.0 - wear) + c_weathered * wear
    rgb *= (0.90 + 0.14 * canvas[..., None])

    height = np.clip(canvas * 0.55 + fbm_hi * 0.30 + fbm_low * 0.15, 0.0, 1.0)
    _save_pair("duster_canvas", rgb, height, normal_strength=1.9)


def gen_leather_apron(res: int = 1024) -> None:
    fbm_low = _tileable_fbm(res, seed=401, octaves=4, base_freq=2)
    fbm_hi = _tileable_fbm(res, seed=402, octaves=5, base_freq=14)
    f1_grain, edge_cracks = _tileable_voronoi(res, cells=48, seed=403)
    _, big_cracks = _tileable_voronoi(res, cells=14, seed=404)

    pebble = np.clip(1.0 - f1_grain * 0.85, 0.0, 1.0)
    cracks = np.clip(big_cracks * 6.0, 0.0, 1.0)

    c_leather = np.array([0.36, 0.22, 0.14], dtype=np.float32)
    c_worn = np.array([0.48, 0.32, 0.20], dtype=np.float32)
    c_grease = np.array([0.14, 0.10, 0.08], dtype=np.float32)

    rgb = c_leather * (1.0 - fbm_low[..., None] * 0.35) + c_worn * (fbm_low[..., None] * 0.35)
    grease_mask = np.clip((fbm_hi - 0.52) * 1.4, 0.0, 0.72)[..., None]
    rgb = rgb * (1.0 - grease_mask) + c_grease * grease_mask
    # Lighter wear along crack edges, darker inside cracks
    rgb *= (0.72 + 0.28 * creases_or_cracks(cracks)[..., None])

    height = np.clip(pebble * 0.35 + cracks * 0.45 + fbm_hi * 0.20, 0.0, 1.0)
    _save_pair("leather_apron", rgb, height, normal_strength=2.4)


def creases_or_cracks(arr: np.ndarray) -> np.ndarray:
    return np.clip(arr, 0.0, 1.0)


def gen_tactical_kevlar(res: int = 1024) -> None:
    y, x = np.mgrid[0:res, 0:res]
    u = x / float(res)
    v = y / float(res)
    fbm = _tileable_fbm(res, seed=501, octaves=4, base_freq=3)

    # Fine cordura weave
    cord_u = 0.5 + 0.5 * np.sin(u * 180.0 * math.tau)
    cord_v = 0.5 + 0.5 * np.sin(v * 180.0 * math.tau)
    cordura = cord_u * 0.5 + cord_v * 0.5

    # Ripstop reinforcement grid
    rip_u = ((u * 24.0) % 1.0 < 0.09).astype(np.float32)
    rip_v = ((v * 24.0) % 1.0 < 0.09).astype(np.float32)
    ripstop = np.maximum(rip_u, rip_v)

    c_olive = np.array([0.25, 0.30, 0.21], dtype=np.float32)
    c_olive_hi = np.array([0.33, 0.38, 0.27], dtype=np.float32)
    c_dust = np.array([0.46, 0.43, 0.33], dtype=np.float32)

    rgb = c_olive * (1.0 - ripstop[..., None] * 0.35) + c_olive_hi * (ripstop[..., None] * 0.35)
    rgb *= (0.88 + 0.16 * cordura[..., None])
    dust_m = np.clip((fbm - 0.48) * 0.65, 0.0, 0.35)[..., None]
    rgb = rgb * (1.0 - dust_m) + c_dust * dust_m

    height = np.clip(cordura * 0.45 + ripstop * 0.40 + fbm * 0.15, 0.0, 1.0)
    _save_pair("tactical_kevlar", rgb, height, normal_strength=2.1)


def gen_nomad_cloak(res: int = 1024) -> None:
    y, x = np.mgrid[0:res, 0:res]
    u = x / float(res)
    v = y / float(res)
    fbm_low = _tileable_fbm(res, seed=601, octaves=4, base_freq=2)
    fbm_hi = _tileable_fbm(res, seed=602, octaves=5, base_freq=8)

    # Coarse slubbed wool weave
    warp = 0.5 + 0.5 * np.sin(u * 96.0 * math.tau + (fbm_hi - 0.5) * 1.1)
    weft = 0.5 + 0.5 * np.sin(v * 96.0 * math.tau + (fbm_hi - 0.5) * 1.1)
    wool = warp * 0.55 + weft * 0.45

    # Subtle woven desert stripe accent
    stripe = np.exp(-(((v * 4.0) % 1.0 - 0.5) / 0.045) ** 2)

    c_terra = np.array([0.60, 0.34, 0.21], dtype=np.float32)
    c_ochre = np.array([0.74, 0.50, 0.30], dtype=np.float32)
    c_dark = np.array([0.32, 0.20, 0.14], dtype=np.float32)

    rgb = c_terra * (1.0 - fbm_low[..., None] * 0.35) + c_ochre * (fbm_low[..., None] * 0.35)
    rgb = rgb * (1.0 - stripe[..., None] * 0.45) + c_dark * (stripe[..., None] * 0.45)
    rgb *= (0.85 + 0.22 * wool[..., None])

    height = np.clip(wool * 0.65 + fbm_hi * 0.35, 0.0, 1.0)
    _save_pair("nomad_cloak", rgb, height, normal_strength=2.3)


if __name__ == "__main__":
    gen_human_skin(1024)
    gen_shemagh_weave(1024)
    gen_duster_canvas(1024)
    gen_leather_apron(1024)
    gen_tactical_kevlar(1024)
    gen_nomad_cloak(1024)
    print("ALL_NPC_TEXTURES_GENERATED")
