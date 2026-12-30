#!/usr/bin/env python3
"""
Скачивание и мастеринг расширенного CC0-аудиопака (sfx_v2) для «Идёт Караван из Ирана».
Использует curl.exe --http1.1 (так как Python urllib на этой машине зависает на TLS).
"""

import os
import sys
import wave
import subprocess
import urllib.parse
from concurrent.futures import ThreadPoolExecutor, as_completed

import numpy as np
from scipy import signal

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "audio", "sfx_v2")
TMP_DIR = os.path.join(REPO_ROOT, "tools", "audio", "_tmp_v2")

BASE_A = "https://raw.githubusercontent.com/buddingmonkey/FreeFirearmsSFXLibrary/master/Prepared%20SFX/"
BASE_B = "https://raw.githubusercontent.com/Robj1925/free-sfx-library/main/"

TARGET_SR = 44100


def make_url(base: str, rel_path: str) -> str:
    return base + urllib.parse.quote(rel_path, safe="/")


def download_file(url: str, dst_path: str) -> None:
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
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
        dst_path,
        url,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"Download failed ({res.returncode}): {url}\n{res.stderr.strip()}")
    if not os.path.exists(dst_path) or os.path.getsize(dst_path) < 500:
        raise RuntimeError(f"File too small or missing: {dst_path} <- {url}")
    with open(dst_path, "rb") as f:
        hdr = f.read(4)
    ext = os.path.splitext(dst_path)[1].lower()
    if ext == ".wav" and hdr != b"RIFF":
        raise RuntimeError(f"Invalid WAV header {hdr!r} for {url}")
    if ext == ".ogg" and hdr != b"OggS":
        raise RuntimeError(f"Invalid OGG header {hdr!r} for {url}")


def read_wav_mono(path: str) -> np.ndarray:
    with wave.open(path, "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)

    if sw == 1:
        data = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128.0) / 128.0
    elif sw == 2:
        data = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    elif sw == 3:
        b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3)
        ints = (b[:, 0].astype(np.int32)
                | (b[:, 1].astype(np.int32) << 8)
                | (b[:, 2].astype(np.int32) << 16))
        ints = np.where(ints & 0x800000, ints - 0x1000000, ints)
        data = ints.astype(np.float32) / 8388608.0
    elif sw == 4:
        data = np.frombuffer(raw, dtype=np.int32).astype(np.float32) / 2147483648.0
    else:
        raise RuntimeError(f"Unsupported sample width {sw} in {path}")

    if ch > 1:
        data = data.reshape(-1, ch).mean(axis=1)

    if sr != TARGET_SR and len(data) > 0:
        num = int(round(len(data) * (TARGET_SR / float(sr))))
        data = signal.resample(data, max(1, num)).astype(np.float32)

    return data


def write_wav_mono(path: str, samples: np.ndarray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = float(np.max(np.abs(samples))) if len(samples) > 0 else 0.0
    if peak > 1e-6:
        samples = samples * (0.90 / peak)
    samples = np.clip(samples, -1.0, 1.0)
    pcm = (samples * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(TARGET_SR)
        wf.writeframes(pcm.tobytes())


def master_wav(src_path: str, dst_path: str, heavy_body: bool = False, drive: float = 1.6, max_sec: float = 2.8) -> None:
    x = read_wav_mono(src_path)
    if len(x) == 0:
        raise RuntimeError(f"Empty audio: {src_path}")

    peak = float(np.max(np.abs(x)))
    if peak > 1e-6:
        x = x / peak

    # Trim leading & trailing silence
    mask = np.abs(x) > 0.008
    if np.any(mask):
        idx = np.where(mask)[0]
        start = max(0, int(idx[0]) - int(0.004 * TARGET_SR))
        end = min(len(x), int(idx[-1]) + int(0.080 * TARGET_SR))
        x = x[start:end]

    max_len = int(max_sec * TARGET_SR)
    if len(x) > max_len:
        x = x[:max_len]

    # Gentle low-shelf punch for heavy firearms
    if heavy_body and len(x) > 64:
        sos = signal.butter(2, 220.0, btype="lowpass", fs=TARGET_SR, output="sos")
        low = signal.sosfilt(sos, x)
        x = x + 0.35 * low

    # Warm soft-clipping
    if drive > 1.0:
        x = np.tanh(x * drive) / np.tanh(drive)

    # Smooth 80ms tail fade
    fade_len = min(len(x) // 4, int(0.080 * TARGET_SR))
    if fade_len > 8:
        x[-fade_len:] *= np.linspace(1.0, 0.0, fade_len, dtype=np.float32)

    write_wav_mono(dst_path, x.astype(np.float32))


def build_chainsaw_variant(src_rev_path: str, dst_path: str, base_hz: float) -> None:
    """Синтезирует агрессивный рёв 2-тактной бензопилы, смешивая реальный CC0 engine-rev с цепным скрежетом."""
    rev = read_wav_mono(src_rev_path)
    dur = 0.45
    n = int(dur * TARGET_SR)
    if len(rev) >= n:
        # Take the most energetic 0.45s slice
        win = n
        step = max(1, (len(rev) - win) // 10)
        best_i = 0
        best_e = -1.0
        for i in range(0, len(rev) - win + 1, step):
            e = float(np.mean(rev[i : i + win] ** 2))
            if e > best_e:
                best_e = e
                best_i = i
        rev_slice = rev[best_i : best_i + win]
    else:
        reps = int(np.ceil(n / max(1, len(rev))))
        rev_slice = np.tile(rev, reps)[:n]

    peak = float(np.max(np.abs(rev_slice)))
    if peak > 1e-6:
        rev_slice = rev_slice / peak

    t = np.linspace(0.0, dur, n, endpoint=False, dtype=np.float32)
    # 2-stroke sawtooth + harmonic rasp
    freq_mod = base_hz * (1.0 + 0.08 * np.sin(2.0 * np.pi * 14.0 * t))
    phase = np.cumsum(freq_mod / TARGET_SR)
    saw = 2.0 * (phase - np.floor(phase + 0.5))
    # Metallic chain teeth chatter
    rng = np.random.default_rng(int(base_hz * 100))
    noise = rng.normal(0.0, 1.0, n).astype(np.float32)
    sos_bp = signal.butter(2, [800.0, 4200.0], btype="bandpass", fs=TARGET_SR, output="sos")
    chain_fizz = signal.sosfilt(sos_bp, noise)
    chatter_env = 0.55 + 0.45 * np.sin(2.0 * np.pi * 42.0 * t)

    mix = 0.52 * rev_slice + 0.34 * saw + 0.28 * chain_fizz * chatter_env
    mix = np.tanh(mix * 2.2) / np.tanh(2.2)

    fade_in = int(0.015 * TARGET_SR)
    fade_out = int(0.050 * TARGET_SR)
    mix[:fade_in] *= np.linspace(0.0, 1.0, fade_in, dtype=np.float32)
    mix[-fade_out:] *= np.linspace(1.0, 0.0, fade_out, dtype=np.float32)

    write_wav_mono(dst_path, mix.astype(np.float32))


def main() -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(TMP_DIR, exist_ok=True)

    # (out_filename, url, mode, kwargs)
    # mode: 'direct_ogg', 'master_wav', 'chainsaw'
    manifest = [
        # 1. Firearms (Base A)
        ("shot_ak_1.wav", make_url(BASE_A, "AK-47/C_27P.wav"), "master_wav", {"heavy_body": True, "drive": 1.8}),
        ("shot_ak_2.wav", make_url(BASE_A, "AK-47/C_28P.wav"), "master_wav", {"heavy_body": True, "drive": 1.8}),
        ("shot_ak_3.wav", make_url(BASE_A, "AK-47/C_29P.wav"), "master_wav", {"heavy_body": True, "drive": 1.8}),
        ("shot_ak_4.wav", make_url(BASE_A, "AK-47/C_31P.wav"), "master_wav", {"heavy_body": True, "drive": 1.8}),

        ("shot_revolver_1.wav", make_url(BASE_A, "Smith & Wesson 642/V_22P.wav"), "master_wav", {"heavy_body": True, "drive": 1.9}),
        ("shot_revolver_2.wav", make_url(BASE_A, "Smith & Wesson 642/V_27P.wav"), "master_wav", {"heavy_body": True, "drive": 1.9}),
        ("shot_revolver_3.wav", make_url(BASE_A, "Ruger Single Six/S_11P.wav"), "master_wav", {"heavy_body": True, "drive": 1.8}),
        ("shot_revolver_4.wav", make_url(BASE_A, "Ruger Single Six/S_14P.wav"), "master_wav", {"heavy_body": True, "drive": 1.8}),

        ("shot_shotgun_1.wav", make_url(BASE_A, "Mossberg/N_26P.wav"), "master_wav", {"heavy_body": True, "drive": 2.1}),
        ("shot_shotgun_2.wav", make_url(BASE_A, "Mossberg/N_30P.wav"), "master_wav", {"heavy_body": True, "drive": 2.1}),
        ("shot_shotgun_3.wav", make_url(BASE_A, "Model 12/K_17P.wav"), "master_wav", {"heavy_body": True, "drive": 2.1}),
        ("shot_shotgun_4.wav", make_url(BASE_A, "Model 12/K_22P.wav"), "master_wav", {"heavy_body": True, "drive": 2.1}),

        ("shot_sniper_1.wav", make_url(BASE_A, "Mosin Nagant/M_21P.wav"), "master_wav", {"heavy_body": True, "drive": 2.0}),
        ("shot_sniper_2.wav", make_url(BASE_A, "Mosin Nagant/M_26P.wav"), "master_wav", {"heavy_body": True, "drive": 2.0}),
        ("shot_sniper_3.wav", make_url(BASE_A, "Savage 10 .300 Blackout/T_17P.wav"), "master_wav", {"heavy_body": True, "drive": 2.0}),
        ("shot_sniper_4.wav", make_url(BASE_A, "Savage 10 .300 Blackout/T_27P.wav"), "master_wav", {"heavy_body": True, "drive": 2.0}),

        # RPG / Chainsaw / Crossbow / Machete
        ("shot_rpg_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/rocket_fire_strong.ogg"), "direct_ogg", {}),
        ("shot_rpg_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/grenlaunch_strong.ogg"), "direct_ogg", {}),

        ("shot_chainsaw_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/30-cc0-sfx-loops/saw.ogg"), "direct_ogg", {}),
        ("shot_chainsaw_2.wav", make_url(BASE_B, "sounds/plinkfx/vehicle/engine-rev-1.wav"), "chainsaw", {"base_hz": 98.0}),
        ("shot_chainsaw_3.wav", make_url(BASE_B, "sounds/plinkfx/vehicle/engine-rev-2.wav"), "chainsaw", {"base_hz": 115.0}),
        ("shot_chainsaw_4.wav", make_url(BASE_B, "sounds/plinkfx/vehicle/engine-rev-3.wav"), "chainsaw", {"base_hz": 132.0}),

        ("shot_crossbow_1.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/bow-twang-1.ogg"), "direct_ogg", {}),
        ("shot_crossbow_2.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/bow-twang-2.ogg"), "direct_ogg", {}),
        ("shot_crossbow_3.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/bow-twang-3.ogg"), "direct_ogg", {}),

        ("shot_machete_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_strike1.ogg"), "direct_ogg", {}),
        ("shot_machete_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_strike2.ogg"), "direct_ogg", {}),
        ("shot_machete_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_strike3.ogg"), "direct_ogg", {}),
        ("shot_machete_4.wav", make_url(BASE_B, "sounds/soundkit/sfx/fast-metal-whoosh.wav"), "master_wav", {"heavy_body": False, "drive": 1.3}),

        # 2. Reloads, Equip, Dry fire, Shell casings
        ("reload_mag_out_1.wav", make_url(BASE_B, "sounds/sfx-kit/mechanical/mechanical-latch-heavy.wav"), "master_wav", {"heavy_body": False, "drive": 1.3}),
        ("reload_mag_out_2.wav", make_url(BASE_B, "sounds/sfx-kit/mechanical/mechanical-latch-light.wav"), "master_wav", {"heavy_body": False, "drive": 1.3}),
        ("reload_mag_in_1.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/reload-1.ogg"), "direct_ogg", {}),
        ("reload_mag_in_2.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/reload-2.ogg"), "direct_ogg", {}),
        ("reload_bolt_1.wav", make_url(BASE_B, "sounds/sfx-kit/mechanical/mechanical-lock-heavy.wav"), "master_wav", {"heavy_body": False, "drive": 1.3}),
        ("reload_bolt_2.wav", make_url(BASE_B, "sounds/sfx-kit/mechanical/mechanical-lock-light.wav"), "master_wav", {"heavy_body": False, "drive": 1.3}),
        ("reload_shell_1.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/reload-3.ogg"), "direct_ogg", {}),
        ("reload_shell_2.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/reload-4.ogg"), "direct_ogg", {}),

        ("weapon_equip_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/weapon_switch.ogg"), "direct_ogg", {}),
        ("weapon_equip_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/items/weapon_pickup.ogg"), "direct_ogg", {}),
        ("weapon_dry_fire_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/weapon_noammo.ogg"), "direct_ogg", {}),

        ("shell_casing_1.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/shell-casing-1.ogg"), "direct_ogg", {}),
        ("shell_casing_2.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/shell-casing-2.ogg"), "direct_ogg", {}),
        ("shell_casing_3.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/shell-casing-3.ogg"), "direct_ogg", {}),
        ("shell_casing_4.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/shell-casing-4.ogg"), "direct_ogg", {}),

        # 3. Impacts
        ("hit_flesh_1.ogg", make_url(BASE_B, "sounds/plinkfx/hit/squish-1.ogg"), "direct_ogg", {}),
        ("hit_flesh_2.ogg", make_url(BASE_B, "sounds/plinkfx/hit/squish-2.ogg"), "direct_ogg", {}),
        ("hit_flesh_3.ogg", make_url(BASE_B, "sounds/plinkfx/hit/squish-3.ogg"), "direct_ogg", {}),
        ("hit_flesh_4.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactPunch_heavy_000.ogg"), "direct_ogg", {}),
        ("hit_flesh_5.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactPunch_heavy_002.ogg"), "direct_ogg", {}),

        ("hit_blade_flesh_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_hitflsh1.ogg"), "direct_ogg", {}),
        ("hit_blade_flesh_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_hitflsh2.ogg"), "direct_ogg", {}),
        ("hit_blade_flesh_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_hitflsh3.ogg"), "direct_ogg", {}),

        ("hit_metal_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactMetal_heavy_000.ogg"), "direct_ogg", {}),
        ("hit_metal_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactMetal_heavy_002.ogg"), "direct_ogg", {}),
        ("hit_metal_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactMetal_medium_001.ogg"), "direct_ogg", {}),
        ("hit_metal_4.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_hitwall1.ogg"), "direct_ogg", {}),
        ("hit_metal_5.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/blade_hitwall2.ogg"), "direct_ogg", {}),

        ("hit_ricochet_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/ric1.ogg"), "direct_ogg", {}),
        ("hit_ricochet_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/ric2.ogg"), "direct_ogg", {}),
        ("hit_ricochet_3.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/ricochet-1.ogg"), "direct_ogg", {}),
        ("hit_ricochet_4.ogg", make_url(BASE_B, "sounds/plinkfx/shoot/ricochet-2.ogg"), "direct_ogg", {}),

        ("hit_wood_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactMining_000.ogg"), "direct_ogg", {}),
        ("hit_wood_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactMining_002.ogg"), "direct_ogg", {}),
        ("hit_wood_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_impactsounds/Audio/impactPunch_medium_001.ogg"), "direct_ogg", {}),

        ("hit_arrow_1.ogg", make_url(BASE_B, "sounds/plinkfx/hit/arrow-hit-1.ogg"), "direct_ogg", {}),
        ("hit_arrow_2.ogg", make_url(BASE_B, "sounds/plinkfx/hit/arrow-hit-2.ogg"), "direct_ogg", {}),
        ("hit_arrow_3.ogg", make_url(BASE_B, "sounds/plinkfx/hit/arrow-hit-3.ogg"), "direct_ogg", {}),

        # 4. Explosions & Grenades
        ("explosion_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/gren_strong_explosion1.ogg"), "direct_ogg", {}),
        ("explosion_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/gren_strong_explosion2.ogg"), "direct_ogg", {}),
        ("explosion_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/rocket_strong_explosion.ogg"), "direct_ogg", {}),
        ("explosion_4.ogg", make_url(BASE_B, "sounds/plinkfx/explosion/explosion-big-1.ogg"), "direct_ogg", {}),
        ("explosion_5.ogg", make_url(BASE_B, "sounds/plinkfx/explosion/explosion-big-2.ogg"), "direct_ogg", {}),

        ("grenade_bounce_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/gren_strong_bounce1.ogg"), "direct_ogg", {}),
        ("grenade_bounce_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/gren_strong_bounce2.ogg"), "direct_ogg", {}),

        # 5. Zombies, Cyborgs, Metal Scrapes, Enemy Weapons
        ("zombie_groan_1.ogg", make_url(BASE_B, "sounds/plinkfx/creature/zombie-groan-1.ogg"), "direct_ogg", {}),
        ("zombie_groan_2.ogg", make_url(BASE_B, "sounds/plinkfx/creature/zombie-groan-2.ogg"), "direct_ogg", {}),
        ("zombie_groan_3.ogg", make_url(BASE_B, "sounds/plinkfx/creature/zombie-groan-3.ogg"), "direct_ogg", {}),
        ("zombie_groan_4.ogg", make_url(BASE_B, "sounds/plinkfx/creature/zombie-groan-4.ogg"), "direct_ogg", {}),
        ("zombie_groan_5.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/80-CC0-creature-SFX/grunt_01.ogg"), "direct_ogg", {}),
        ("zombie_groan_6.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/80-CC0-creature-SFX/cough_01.ogg"), "direct_ogg", {}),

        ("zombie_bite_1.ogg", make_url(BASE_B, "sounds/plinkfx/creature/growl-small-1.ogg"), "direct_ogg", {}),
        ("zombie_bite_2.ogg", make_url(BASE_B, "sounds/plinkfx/creature/growl-small-2.ogg"), "direct_ogg", {}),
        ("zombie_bite_3.ogg", make_url(BASE_B, "sounds/plinkfx/creature/growl-small-3.ogg"), "direct_ogg", {}),

        ("zombie_hurt_1.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-hurt-1.ogg"), "direct_ogg", {}),
        ("zombie_hurt_2.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-hurt-2.ogg"), "direct_ogg", {}),
        ("zombie_hurt_3.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-hurt-3.ogg"), "direct_ogg", {}),
        ("zombie_hurt_4.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-hurt-4.ogg"), "direct_ogg", {}),

        ("zombie_die_1.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-die-1.ogg"), "direct_ogg", {}),
        ("zombie_die_2.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-die-2.ogg"), "direct_ogg", {}),
        ("zombie_die_3.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-die-3.ogg"), "direct_ogg", {}),
        ("zombie_die_4.ogg", make_url(BASE_B, "sounds/plinkfx/creature/creature-die-4.ogg"), "direct_ogg", {}),

        ("zombie_scream_1.ogg", make_url(BASE_B, "sounds/plinkfx/creature/roar-1.ogg"), "direct_ogg", {}),
        ("zombie_scream_2.ogg", make_url(BASE_B, "sounds/plinkfx/creature/roar-2.ogg"), "direct_ogg", {}),
        ("zombie_scream_3.ogg", make_url(BASE_B, "sounds/plinkfx/creature/roar-3.ogg"), "direct_ogg", {}),
        ("zombie_scream_4.ogg", make_url(BASE_B, "sounds/plinkfx/creature/roar-4.ogg"), "direct_ogg", {}),

        ("cyber_hydraulic_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/MMRetroArcadeSoundsPack1_0_5/Misc/ogg/Hydraulic1.ogg"), "direct_ogg", {}),
        ("cyber_hydraulic_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/MMRetroArcadeSoundsPack1_0_5/Misc/ogg/Hydraulic2.ogg"), "direct_ogg", {}),
        ("cyber_hydraulic_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/MMRetroArcadeSoundsPack1_0_5/Misc/ogg/Hydraulic3.ogg"), "direct_ogg", {}),
        ("cyber_hydraulic_4.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/MMRetroArcadeSoundsPack1_0_5/Misc/ogg/Hydraulic4.ogg"), "direct_ogg", {}),

        ("cyber_chatter_1.ogg", make_url(BASE_B, "sounds/plinkfx/scifi/robot-chatter-1.ogg"), "direct_ogg", {}),
        ("cyber_chatter_2.ogg", make_url(BASE_B, "sounds/plinkfx/scifi/robot-chatter-2.ogg"), "direct_ogg", {}),
        ("cyber_chatter_3.ogg", make_url(BASE_B, "sounds/plinkfx/scifi/robot-chatter-3.ogg"), "direct_ogg", {}),
        ("cyber_chatter_4.ogg", make_url(BASE_B, "sounds/plinkfx/scifi/robot-chatter-4.ogg"), "direct_ogg", {}),

        ("metal_clang_1.ogg", make_url(BASE_B, "sounds/plinkfx/world/metal-clang-1.ogg"), "direct_ogg", {}),
        ("metal_clang_2.ogg", make_url(BASE_B, "sounds/plinkfx/world/metal-clang-2.ogg"), "direct_ogg", {}),
        ("metal_clang_3.ogg", make_url(BASE_B, "sounds/plinkfx/world/metal-clang-3.ogg"), "direct_ogg", {}),

        ("metal_scrape_1.wav", make_url(BASE_B, "sounds/lavender-cc0-sounds/BB_Retail Therapy Sample Pack/Metal Clank 1.wav"), "master_wav", {"heavy_body": False, "drive": 1.3}),
        ("metal_scrape_2.wav", make_url(BASE_B, "sounds/stargate-sample-pack/fugue-state-audio/guitar-fx/stringscrape.wav"), "master_wav", {"heavy_body": False, "drive": 1.2, "max_sec": 2.2}),
        ("metal_scrape_3.wav", make_url(BASE_B, "sounds/sfx-kit/cinematic-hits/cinematic-metal-big.wav"), "master_wav", {"heavy_body": False, "drive": 1.3}),

        ("enemy_rifle_1.wav", make_url(BASE_A, "AR-15/D_24P.wav"), "master_wav", {"heavy_body": True, "drive": 1.6}),
        ("enemy_rifle_2.wav", make_url(BASE_A, "AR-15/D_32P.wav"), "master_wav", {"heavy_body": True, "drive": 1.6}),
        ("enemy_rifle_3.wav", make_url(BASE_A, "1911/A_34P.wav"), "master_wav", {"heavy_body": True, "drive": 1.6}),
        ("enemy_rifle_4.wav", make_url(BASE_A, "1911/A_42P.wav"), "master_wav", {"heavy_body": True, "drive": 1.6}),

        ("enemy_laser_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/laser_strong_fire.ogg"), "direct_ogg", {}),
        ("enemy_laser_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/plasmagun_strong1.ogg"), "direct_ogg", {}),
        ("enemy_laser_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/plasmagun_strong2.ogg"), "direct_ogg", {}),
        ("enemy_laser_4.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/electrobolt_strong.ogg"), "direct_ogg", {}),

        # 6. Footsteps, Caravan Creaks, Campfire, Generator, Desert Wind & Ambience
        ("step_sand_1.ogg", make_url(BASE_B, "sounds/plinkfx/footstep/step-sand-1.ogg"), "direct_ogg", {}),
        ("step_sand_2.ogg", make_url(BASE_B, "sounds/plinkfx/footstep/step-sand-2.ogg"), "direct_ogg", {}),
        ("step_sand_3.ogg", make_url(BASE_B, "sounds/plinkfx/footstep/step-sand-3.ogg"), "direct_ogg", {}),
        ("step_sand_4.ogg", make_url(BASE_B, "sounds/plinkfx/footstep/step-sand-4.ogg"), "direct_ogg", {}),

        ("wagon_creak_1.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_rpgaudio/Audio/creak1.ogg"), "direct_ogg", {}),
        ("wagon_creak_2.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_rpgaudio/Audio/creak2.ogg"), "direct_ogg", {}),
        ("wagon_creak_3.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/kenney_rpgaudio/Audio/creak3.ogg"), "direct_ogg", {}),

        ("campfire_loop.ogg", make_url(BASE_B, "sounds/redeclipse-ambience/fire_loop.ogg"), "direct_ogg", {}),
        ("generator_loop.ogg", make_url(BASE_B, "sounds/lavender-cc0-sounds/30-cc0-sfx-loops/machine_02.ogg"), "direct_ogg", {}),
        ("desert_wind_loop.ogg", make_url(BASE_B, "sounds/plinkfx/nature/wind-loop-1.ogg"), "direct_ogg", {}),
        ("desert_eerie_wind.ogg", make_url(BASE_B, "sounds/redeclipse-ambience/eerie_wind.ogg"), "direct_ogg", {}),
        ("desert_distant_1.ogg", make_url(BASE_B, "sounds/redeclipse-ambience/war_distant.ogg"), "direct_ogg", {}),
        ("desert_distant_2.ogg", make_url(BASE_B, "sounds/plinkfx/nature/thunder-crack-1.ogg"), "direct_ogg", {}),
        ("desert_distant_3.ogg", make_url(BASE_B, "sounds/plinkfx/nature/thunder-crack-2.ogg"), "direct_ogg", {}),
    ]

    def process_item(item):
        out_name, url, mode, kw = item
        dst = os.path.join(OUT_DIR, out_name)
        if os.path.exists(dst) and os.path.getsize(dst) >= 500:
            return out_name
        if mode == "direct_ogg":
            download_file(url, dst)
        elif mode == "master_wav":
            tmp = os.path.join(TMP_DIR, out_name)
            download_file(url, tmp)
            master_wav(tmp, dst, **kw)
        elif mode == "chainsaw":
            tmp = os.path.join(TMP_DIR, out_name)
            download_file(url, tmp)
            build_chainsaw_variant(tmp, dst, **kw)
        else:
            raise ValueError(f"Unknown mode: {mode}")
        return out_name

    print(f"Fetching and mastering {len(manifest)} CC0 SFX into {OUT_DIR} ...")
    failed = []
    done_count = 0
    with ThreadPoolExecutor(max_workers=4) as ex:
        futs = {ex.submit(process_item, it): it[0] for it in manifest}
        for fut in as_completed(futs):
            name = futs[fut]
            try:
                fut.result()
                done_count += 1
            except Exception as exc:
                failed.append((name, str(exc)))
                print(f"[FAIL] {name}: {exc}", file=sys.stderr)

    print(f"Completed: {done_count}/{len(manifest)} succeeded, {len(failed)} failed.")
    if failed:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
