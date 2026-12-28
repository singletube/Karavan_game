import os
import math
import numpy as np
import bpy

PROPS_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\props"
TERRAIN_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\terrain"

NORMAL_TARGETS = {
    "bunker_concrete.png": 2.4,
    "ancient_temple_stone.png": 2.6,
    "adobe_brick.png": 2.5,
    "plane_rivets.png": 2.0,
    "corrugated_rust.png": 2.8,
    "red_canyon_rock.png": 3.0,
    "blued_metal.png": 1.6,
    "caravan_wood_planks.png": 2.2,
    "walnut_wood.png": 1.8,
    "scorched_earth.png": 2.6,
    "tire_tread.png": 2.8,
    "sandbag_burlap.png": 2.2,
    "skull_bone.png": 2.0,
    "palm_bark.png": 2.4,
    "palm_leaf.png": 1.6,
    "cyber_circuit.png": 1.8,
}


def _save_rgba_png(path: str, rgba: np.ndarray, colorspace: str = "sRGB") -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    h, w, _ = rgba.shape
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    # Blender expects bottom-to-top flat float32 RGBA
    flipped = np.flipud(rgba).astype(np.float32).ravel()
    img.pixels.foreach_set(flipped)
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def _height_to_normal(height: np.ndarray, strength: float = 2.5) -> np.ndarray:
    """Convert seamless 2D height map [0..1] to tangent-space normal RGBA [0..1]."""
    # Seamless Sobel using np.roll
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


def _smooth_wrap(arr: np.ndarray, iterations: int = 2) -> np.ndarray:
    """Seamless 3x3 box-blur smoothing pass for silky desert dunes."""
    out = arr.copy()
    for _ in range(iterations):
        acc = np.zeros_like(out)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                acc += np.roll(np.roll(out, dy, axis=0), dx, axis=1)
        out = acc / 9.0
    return out


def _tileable_fbm(res: int, seed: int = 42, octaves: int = 3) -> np.ndarray:
    """Fast seamless low-frequency value noise via periodic harmonics."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:res, 0:res]
    u = x * (2.0 * math.pi / res)
    v = y * (2.0 * math.pi / res)

    acc = np.zeros((res, res), dtype=np.float32)
    amp = 0.5
    for oct_i in range(octaves):
        freq = 2 ** oct_i
        for _ in range(3):
            kx = int(rng.integers(1, freq + 1))
            ky = int(rng.integers(1, freq + 1))
            ph = float(rng.uniform(0.0, math.tau))
            acc += amp * 0.33 * np.sin(u * kx + v * ky + ph)
        amp *= 0.5
    acc = (acc - acc.min()) / max(1e-5, float(acc.max() - acc.min()))
    return acc


def generate_desert_terrain_maps(res: int = 1024) -> None:
    y, x = np.mgrid[0:res, 0:res]
    u = x / float(res)
    v = y / float(res)

    fbm_low = _tileable_fbm(res, seed=101, octaves=3)

    # Broad, silky wind-groomed sand ripples (no noisy pixel grain or pebble static)
    warp = (fbm_low - 0.5) * 0.25
    rip1 = 0.5 + 0.5 * np.sin((u * 5.0 + v * 1.0 + warp * 1.6) * math.tau)
    rip2 = 0.5 + 0.5 * np.sin((u * 9.0 - v * 2.0 + warp * 2.2) * math.tau)
    ripples = rip1 * 0.68 + rip2 * 0.32

    height = _smooth_wrap(np.clip(ripples * 0.65 + fbm_low * 0.35, 0.0, 1.0), iterations=2)

    # Soft, low-contrast warm sandstone/ochre palette
    c_dark = np.array([0.64, 0.54, 0.41], dtype=np.float32)
    c_mid = np.array([0.73, 0.63, 0.49], dtype=np.float32)
    c_light = np.array([0.80, 0.70, 0.55], dtype=np.float32)

    t1 = np.clip(fbm_low * 0.55 + ripples * 0.45, 0.0, 1.0)[..., None]
    rgb = c_dark * (1.0 - t1) + c_mid * t1
    t2 = np.clip((ripples - 0.48) * 1.25, 0.0, 1.0)[..., None]
    rgb = rgb * (1.0 - t2 * 0.28) + c_light * (t2 * 0.28)
    rgb = np.clip(rgb, 0.0, 1.0)

    albedo = np.ones((res, res, 4), dtype=np.float32)
    albedo[..., :3] = rgb
    _save_rgba_png(os.path.join(TERRAIN_DIR, "desert_sand_albedo.png"), albedo, "sRGB")

    normal = _height_to_normal(height, strength=0.85)
    _save_rgba_png(os.path.join(TERRAIN_DIR, "desert_sand_normal.png"), normal, "Non-Color")

    rough_val = np.clip(0.84 - ripples * 0.06, 0.74, 0.92)
    rough = np.ones((res, res, 4), dtype=np.float32)
    rough[..., 0] = rough_val
    rough[..., 1] = rough_val
    rough[..., 2] = rough_val
    _save_rgba_png(os.path.join(TERRAIN_DIR, "desert_sand_roughness.png"), rough, "Non-Color")
    print("TERRAIN_MAPS_GENERATED")


def generate_prop_normals() -> None:
    count = 0
    for fname, strength in NORMAL_TARGETS.items():
        src = os.path.join(PROPS_DIR, fname)
        if not os.path.exists(src):
            print(f"SKIP_MISSING: {src}")
            continue
        stem = os.path.splitext(fname)[0]
        dst = os.path.join(PROPS_DIR, f"{stem}_normal.png")

        img = bpy.data.images.load(src, check_existing=False)
        w, h = img.size[0], img.size[1]
        arr = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(arr)
        bpy.data.images.remove(img)

        rgba = np.flipud(arr.reshape((h, w, 4)))
        lum = 0.299 * rgba[..., 0] + 0.587 * rgba[..., 1] + 0.114 * rgba[..., 2]
        n_rgba = _height_to_normal(lum, strength=strength)
        _save_rgba_png(dst, n_rgba, "Non-Color")
        count += 1
    print(f"PROP_NORMALS_GENERATED: {count}")


if __name__ == "__main__":
    generate_desert_terrain_maps(1024)
    generate_prop_normals()
