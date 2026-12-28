# -*- coding: utf-8 -*-
"""Download CC0 / open-source Soldier.glb and 1K Poly Haven PBR metal/rust textures."""

import json
import os
import urllib.request

ROOT = r"c:\Users\user\Documents\идет-караван-из-ирана"
SOLDIER_URL = "https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/models/gltf/Soldier.glb"
SOLDIER_OUT = os.path.join(ROOT, "models", "humans", "soldier_base.glb")

PBR_DIR = os.path.join(ROOT, "assets", "textures", "pbr_cc0")
PBR_ASSETS = [
    "rusty_painted_metal",
    "blue_metal_plate",
    "green_metal_rust",
    "rusty_metal_04",
    "metal_plate_02",
]

HEADERS = {"User-Agent": "KaravanGameAssetFetcher/1.0"}


def download_file(url: str, out_path: str) -> int:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=45) as resp:
        data = resp.read()
    with open(out_path, "wb") as f:
        f.write(data)
    return len(data)


def fetch_polyhaven_1k(slug: str) -> None:
    api_url = f"https://api.polyhaven.com/files/{slug}"
    req = urllib.request.Request(api_url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=30) as resp:
        info = json.loads(resp.read().decode("utf-8"))

    for map_key, out_suffix in (("Diffuse", "diff"), ("nor_gl", "nor_gl"), ("Rough", "rough")):
        if map_key not in info:
            raise RuntimeError(f"Missing {map_key} in Poly Haven asset {slug}: keys={list(info.keys())}")
        res_dict = info[map_key].get("1k")
        if not res_dict:
            raise RuntimeError(f"Missing 1k resolution for {slug}.{map_key}")
        fmt = "png" if "png" in res_dict else ("jpg" if "jpg" in res_dict else next(iter(res_dict.keys())))
        url = res_dict[fmt]["url"]
        out_path = os.path.join(PBR_DIR, f"{slug}_{out_suffix}.{fmt}")
        if os.path.exists(out_path) and os.path.getsize(out_path) > 1024:
            print(f"[SKIP] {out_path} ({os.path.getsize(out_path)} bytes)")
            continue
        sz = download_file(url, out_path)
        print(f"[OK]   {out_path} ({sz} bytes)")


def main() -> None:
    os.makedirs(os.path.dirname(SOLDIER_OUT), exist_ok=True)
    os.makedirs(PBR_DIR, exist_ok=True)

    if os.path.exists(SOLDIER_OUT) and os.path.getsize(SOLDIER_OUT) > 1_500_000:
        print(f"[SKIP] {SOLDIER_OUT} ({os.path.getsize(SOLDIER_OUT)} bytes)")
    else:
        sz = download_file(SOLDIER_URL, SOLDIER_OUT)
        print(f"[OK]   {SOLDIER_OUT} ({sz} bytes)")
        if sz <= 1_500_000:
            raise RuntimeError(f"Soldier.glb too small: {sz} bytes")

    for slug in PBR_ASSETS:
        fetch_polyhaven_1k(slug)

    print("ALL CC0 ASSETS DOWNLOADED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
