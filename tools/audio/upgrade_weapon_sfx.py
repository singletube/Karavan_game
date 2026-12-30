#!/usr/bin/env python3
"""
Замена глухих звуков выстрелов на качественные миксы из open-source FPS
(Red Eclipse, Xonotic, AssaultCube, Deases/GunLib) + переработка бензопилы (без низкочастотной каши).
"""

import os
import sys
import wave
import subprocess
from concurrent.futures import ThreadPoolExecutor, as_completed

import numpy as np
from scipy import signal

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "audio", "sfx_v2")
TMP_DIR = os.path.join(REPO_ROOT, "tools", "audio", "_tmp_weapons")

SR = 44100


def download_curl(url: str, dst: str) -> None:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    cmd = [
        "curl.exe",
        "--http1.1",
        "-fSL",
        "--max-time",
        "35",
        "--retry",
        "2",
        "-A",
        "Antigravity",
        "-o",
        dst,
        url,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"Download failed ({res.returncode}): {url}\n{res.stderr.strip()}")
    if not os.path.exists(dst) or os.path.getsize(dst) < 500:
        raise RuntimeError(f"File too small: {dst} <- {url}")
    with open(dst, "rb") as f:
        hdr = f.read(4)
    ext = os.path.splitext(dst)[1].lower()
    if ext == ".ogg" and hdr != b"OggS":
        raise RuntimeError(f"Invalid OGG header {hdr!r} <- {url}")
    if ext == ".wav" and hdr != b"RIFF":
        raise RuntimeError(f"Invalid WAV header {hdr!r} <- {url}")


def download_with_branch_fallback(urls: list[str], dst: str) -> None:
    last_err = None
    for u in urls:
        try:
            download_curl(u, dst)
            return
        except Exception as exc:
            last_err = exc
    raise RuntimeError(str(last_err))


def synthesize_crisp_chainsaw(dst_path: str, base_hz: float, dur: float = 0.85) -> None:
    """Генерирует резкий высокооборотный 2-тактный рёв бензопилы без бубнящего низа (180 Гц HPF)."""
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False, dtype=np.float32)

    # Небольшой подъём оборотов + быстрый 2-тактный треск
    rpm_hz = base_hz * (1.0 + 0.06 * np.sin(2.0 * np.pi * 11.0 * t) + 0.03 * np.sin(2.0 * np.pi * 29.0 * t))
    phase = np.cumsum(rpm_hz / SR)
    saw = 2.0 * (phase - np.floor(phase + 0.5))
    pulse = np.sign(np.sin(2.0 * np.pi * phase)) * 0.45

    # Металлический скрежет зубьев цепи (900-5500 Гц)
    rng = np.random.default_rng(int(base_hz * 1000))
    white = rng.normal(0.0, 1.0, n).astype(np.float32)
    sos_bp = signal.butter(3, [900.0, 5500.0], btype="bandpass", fs=SR, output="sos")
    teeth = signal.sosfilt(sos_bp, white)
    teeth_env = 0.60 + 0.40 * np.sin(2.0 * np.pi * 54.0 * t)

    # Убираем всю низкочастотную грязь ниже 240 Гц до и после сатурации
    mix = 0.35 * saw + 0.20 * pulse + 0.78 * teeth * teeth_env
    mix = np.tanh(mix * 2.0) / np.tanh(2.0)
    sos_hp = signal.butter(4, 240.0, btype="highpass", fs=SR, output="sos")
    mix = signal.sosfilt(sos_hp, mix).astype(np.float32)

    fade = int(0.035 * SR)
    mix[:fade] *= np.linspace(0.0, 1.0, fade, dtype=np.float32)
    mix[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

    peak = float(np.max(np.abs(mix)))
    if peak > 1e-6:
        mix *= 0.88 / peak

    pcm = np.clip(mix * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(dst_path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())

    # Проверка спектрального баланса
    fft = np.abs(np.fft.rfft(mix))
    freqs = np.fft.rfftfreq(len(mix), 1.0 / SR)
    e_low = float(np.mean(fft[(freqs >= 40) & (freqs < 180)] ** 2))
    e_mid = float(np.mean(fft[(freqs >= 180) & (freqs < 2000)] ** 2))
    e_hi = float(np.mean(fft[(freqs >= 2000) & (freqs < 10000)] ** 2))
    tot = e_low + e_mid + e_hi + 1e-9
    print(
        f"[CHAINSAW] {os.path.basename(dst_path)}: low={100*e_low/tot:.1f}% mid={100*e_mid/tot:.1f}% hi={100*e_hi/tot:.1f}%"
    )


def remove_stale_files() -> None:
    stale_prefixes = [
        "shot_ak_1.wav", "shot_ak_2.wav", "shot_ak_3.wav", "shot_ak_4.wav",
        "shot_revolver_1.wav", "shot_revolver_2.wav", "shot_revolver_3.wav", "shot_revolver_4.wav",
        "shot_shotgun_1.wav", "shot_shotgun_2.wav", "shot_shotgun_3.wav", "shot_shotgun_4.wav",
        "shot_sniper_1.wav", "shot_sniper_2.wav", "shot_sniper_3.wav", "shot_sniper_4.wav",
        "shot_chainsaw_4.wav",
        "shot_machete_4.wav",
        "enemy_rifle_1.wav", "enemy_rifle_2.wav", "enemy_rifle_3.wav", "enemy_rifle_4.wav",
    ]
    removed = 0
    for fn in stale_prefixes:
        for suffix in ("", ".import"):
            p = os.path.join(OUT_DIR, fn + suffix)
            if os.path.exists(p):
                os.remove(p)
                removed += 1
    print(f"Removed {removed} stale old audio/import files.")


def main() -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(TMP_DIR, exist_ok=True)
    remove_stale_files()

    RE = "https://raw.githubusercontent.com/redeclipse/sounds/master/"
    XO = "https://raw.githubusercontent.com/xonotic/xonotic-data.pk3dir/master/"
    AC = "https://raw.githubusercontent.com/assaultcube/AC/master/"
    GL_MAIN = "https://raw.githubusercontent.com/Deases/GunLib/main/"
    GL_MASTER = "https://raw.githubusercontent.com/Deases/GunLib/master/"

    def gl(rel: str) -> list[str]:
        return [GL_MAIN + rel, GL_MASTER + rel]

    downloads: list[tuple[str, list[str]]] = [
        # 1. AK / AssaultRifle
        ("shot_ak_1.ogg", gl("sounds/ak47_shot.ogg")),
        ("shot_ak_2.ogg", [AC + "packages/audio/weapon/auto.ogg"]),
        ("shot_ak_3.ogg", [RE + "weapons/smg/primary.ogg"]),
        ("shot_ak_4.ogg", [RE + "weapons/smg/primary2.ogg"]),
        ("shot_ak_5.ogg", [RE + "weapons/smg/primary3.ogg"]),

        # 2. Revolver .44
        ("shot_revolver_1.ogg", gl("sounds/deagle_shot.ogg")),
        ("shot_revolver_2.ogg", [RE + "weapons/pistol/primary.ogg"]),
        ("shot_revolver_3.ogg", [RE + "weapons/pistol/primary2.ogg"]),
        ("shot_revolver_4.ogg", [RE + "weapons/pistol/primary3.ogg"]),
        ("shot_revolver_5.ogg", [AC + "packages/audio/weapon/usp.ogg"]),

        # 3. Trench Shotgun
        ("shot_shotgun_1.ogg", gl("sounds/remington_shot.ogg")),
        ("shot_shotgun_2.ogg", [XO + "sound/weapons/shotgun_fire.ogg"]),
        ("shot_shotgun_3.ogg", [RE + "weapons/shotgun/primary.ogg"]),
        ("shot_shotgun_4.ogg", [RE + "weapons/shotgun/primary2.ogg"]),
        ("shot_shotgun_5.ogg", [AC + "packages/audio/weapon/shotgun.ogg"]),

        # 4. Sniper Rifle
        ("shot_sniper_1.ogg", gl("sounds/awp_shot.ogg")),
        ("shot_sniper_2.ogg", [AC + "packages/audio/weapon/sniper.ogg"]),
        ("shot_sniper_3.ogg", [XO + "sound/weapons/campingrifle_fire.ogg"]),
        ("shot_sniper_4.ogg", [XO + "sound/weapons/campingrifle_fire2.ogg"]),
        ("shot_sniper_5.ogg", [RE + "weapons/rifle/primary.ogg"]),

        # 5. Rocket Launcher
        ("shot_rpg_1.ogg", gl("sounds/rpg_shot.ogg")),
        ("shot_rpg_2.ogg", [XO + "sound/weapons/rocket_fire.ogg"]),
        ("shot_rpg_3.ogg", [RE + "weapons/rocket/primary.ogg"]),
        ("shot_rpg_4.ogg", [RE + "weapons/rocket/primary2.ogg"]),

        # 6. Machete
        ("shot_machete_1.ogg", [RE + "weapons/sword/primary.ogg"]),
        ("shot_machete_2.ogg", [RE + "weapons/sword/primary2.ogg"]),
        ("shot_machete_3.ogg", [RE + "weapons/sword/secondary.ogg"]),
        ("shot_machete_4.ogg", [AC + "packages/audio/weapon/knife.ogg"]),

        # 7. Enemy Rifleman & Lasergunner
        ("enemy_rifle_1.ogg", [AC + "packages/audio/weapon/carbine.ogg"]),
        ("enemy_rifle_2.ogg", [AC + "packages/audio/weapon/sub.ogg"]),
        ("enemy_rifle_3.ogg", gl("sounds/mp5_shot.ogg")),
        ("enemy_rifle_4.ogg", gl("sounds/tommy_shot.ogg")),

        ("enemy_laser_1.ogg", [XO + "sound/weapons/nexfire.ogg"]),
        ("enemy_laser_2.ogg", [XO + "sound/weapons/minstanexfire.ogg"]),
        ("enemy_laser_3.ogg", [XO + "sound/weapons/electro_fire.ogg"]),

        # 8. Brass casings, Dry fire, Explosions
        ("shell_casing_1.ogg", [XO + "sound/weapons/brass1.ogg"]),
        ("shell_casing_2.ogg", [XO + "sound/weapons/brass2.ogg"]),
        ("shell_casing_3.ogg", [XO + "sound/weapons/brass3.ogg"]),
        ("shell_casing_4.ogg", [XO + "sound/weapons/casings1.ogg"]),

        ("weapon_dry_fire_1.ogg", [AC + "packages/audio/weapon/clip_empty.ogg"]),
        ("weapon_dry_fire_2.wav", [XO + "sound/weapons/dryfire.wav"]),

        ("explosion_1.ogg", [RE + "weapons/bigblast.ogg"]),
        ("explosion_2.ogg", [RE + "weapons/bigblast2.ogg"]),
        ("explosion_3.ogg", [RE + "weapons/explode.ogg"]),
        ("explosion_4.ogg", [XO + "sound/weapons/rocket_impact.ogg"]),
        ("explosion_5.ogg", [AC + "packages/audio/weapon/grenade_exp.ogg"]),
    ]

    def task(item):
        fname, urls = item
        dst = os.path.join(OUT_DIR, fname)
        if os.path.exists(dst) and os.path.getsize(dst) >= 500:
            return
        download_with_branch_fallback(urls, dst)

    failed = []
    ok = 0
    with ThreadPoolExecutor(max_workers=2) as ex:
        futs = {ex.submit(task, it): it[0] for it in downloads}
        for fut in as_completed(futs):
            fname = futs[fut]
            try:
                fut.result()
                ok += 1
            except Exception as exc:
                failed.append((fname, str(exc)))
                print(f"[FAIL] {fname}: {exc}", file=sys.stderr)

    synthesize_crisp_chainsaw(os.path.join(OUT_DIR, "shot_chainsaw_2.wav"), base_hz=210.0)
    synthesize_crisp_chainsaw(os.path.join(OUT_DIR, "shot_chainsaw_3.wav"), base_hz=245.0)

    print(f"Upgraded FPS weapon SFX: {ok}/{len(downloads)} downloaded, {len(failed)} failed.")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
