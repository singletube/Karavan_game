# -*- coding: utf-8 -*-
"""Download 5 photorealistic human avatars (FBX + PBR textures) from Microsoft-Rocketbox."""

import argparse
import json
import os
import time
import urllib.request

ROOT = r"c:\Users\user\Documents\идет-караван-из-ирана"
CACHE_DIR = os.path.join(ROOT, "tools", "humans", "_rocketbox_cache")
HEADERS = {"User-Agent": "KaravanRocketboxFetcher/1.0"}

AVATARS = {
    "courier": "Professions/Military_Male_02",
    "commander": "Professions/Military_Male_01",
    "mechanic": "Professions/Construction_Male_01",
    "trader": "Professions/Security_Male_01",
    "traveler": "Professions/Wood_Male_01",
}


def fetch_json(url: str):
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=30) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as e:
            if attempt == 3:
                raise
            print(f"[RETRY] {url}: {e}")
            time.sleep(1.5)


def download_file(url: str, out_path: str) -> int:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    if os.path.exists(out_path) and os.path.getsize(out_path) > 1024:
        return os.path.getsize(out_path)
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=60) as resp:
                data = resp.read()
            with open(out_path, "wb") as f:
                f.write(data)
            return len(data)
        except Exception as e:
            if attempt == 3:
                raise
            print(f"[RETRY] {os.path.basename(out_path)}: {e}")
            time.sleep(1.5)
    return 0


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", nargs="*", default=None)
    args = parser.parse_args()
    os.makedirs(CACHE_DIR, exist_ok=True)
    for key, rel_path in AVATARS.items():
        if args.only and key not in args.only:
            continue
        av_dir = os.path.join(CACHE_DIR, key)
        tex_dir = os.path.join(av_dir, "Textures")
        os.makedirs(tex_dir, exist_ok=True)

        export_items = fetch_json(
            f"https://api.github.com/repos/microsoft/Microsoft-Rocketbox/contents/Assets/Avatars/{rel_path}/Export"
        )
        # Pick primary non-facial .fbx
        fbx_item = None
        for it in export_items:
            n = it["name"]
            if n.lower().endswith(".fbx") and not n.lower().endswith("_facial.fbx"):
                fbx_item = it
                break
        if not fbx_item:
            raise RuntimeError(f"No primary .fbx found for {rel_path}")

        fbx_out = os.path.join(av_dir, fbx_item["name"])
        sz = download_file(fbx_item["download_url"], fbx_out)
        print(f"[{key}] FBX: {fbx_item['name']} ({sz} bytes)")

        tex_items = fetch_json(
            f"https://api.github.com/repos/microsoft/Microsoft-Rocketbox/contents/Assets/Avatars/{rel_path}/Textures"
        )
        for tit in tex_items:
            tname = tit["name"]
            if not tname.lower().endswith((".tga", ".png", ".jpg")):
                continue
            tout = os.path.join(tex_dir, tname)
            tsz = download_file(tit["download_url"], tout)
            print(f"[{key}] TEX: {tname} ({tsz} bytes)")

    print("ALL 5 ROCKETBOX AVATARS DOWNLOADED.")


if __name__ == "__main__":
    main()
