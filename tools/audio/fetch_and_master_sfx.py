# -*- coding: utf-8 -*-
"""
Fetch CC0 public domain sound effects from GitHub CC0 repositories:
  - buddingmonkey/FreeFirearmsSFXLibrary (CC0)
  - Robj1925/free-sfx-library (CC0 / Public Domain)
  - lavenderdotpet/CC0-Public-Domain-Sounds (CC0)
Normalize & master WAV assets into assets/audio/ and save OGG assets directly.
"""

import os
import shutil
import subprocess
import tempfile
import urllib.parse
import wave
import numpy as np

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AUDIO_DIR = os.path.join(ROOT_DIR, "assets", "audio")
os.makedirs(AUDIO_DIR, exist_ok=True)


def curl_download(url: str, dst: str) -> bool:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    res = subprocess.run(
        ["curl.exe", "--http1.1", "-fSL", "--max-time", "30", "-A", "Antigravity", "-o", dst, url],
        capture_output=True,
    )
    if res.returncode != 0 or not os.path.exists(dst) or os.path.getsize(dst) < 512:
        print(f"[WARN] Failed download: {url} (rc={res.returncode})")
        return False
    return True


def read_wav_mono_f32(path: str):
    with wave.open(path, "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        n = wf.getnframes()
        raw = wf.readframes(n)
    if sw == 2:
        arr = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    elif sw == 3:
        b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3)
        a32 = (b[:, 0].astype(np.int32) | (b[:, 1].astype(np.int32) << 8) | (b[:, 2].astype(np.int32) << 16))
        a32 = np.where(a32 & 0x800000, a32 - 0x1000000, a32)
        arr = a32.astype(np.float32) / 8388608.0
    elif sw == 4:
        arr = np.frombuffer(raw, dtype=np.int32).astype(np.float32) / 2147483648.0
    else:
        arr = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128.0) / 128.0
    if ch > 1:
        arr = arr.reshape(-1, ch).mean(axis=1)
    return arr, sr


def write_wav_mono_16(path: str, samples: np.ndarray, sr: int, peak: float = 0.90) -> None:
    if len(samples) == 0:
        return
    m = float(np.max(np.abs(samples)))
    if m > 1e-6:
        samples = samples * (peak / m)
    samples = np.clip(samples, -1.0, 1.0)
    pcm = (samples * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(int(sr))
        wf.writeframes(pcm.tobytes())


def trim_silence(samples: np.ndarray, sr: int, thresh: float = 0.012, max_sec: float = 4.0) -> np.ndarray:
    idx = np.where(np.abs(samples) > thresh)[0]
    if len(idx) == 0:
        return samples[: int(sr * max_sec)]
    start = max(0, int(idx[0]) - int(sr * 0.005))
    end = min(len(samples), int(idx[-1]) + int(sr * 0.08))
    out = samples[start:end]
    if len(out) > int(sr * max_sec):
        out = out[: int(sr * max_sec)]
    # 5ms fade out
    fade = min(len(out), int(sr * 0.015))
    if fade > 0:
        out = out.copy()
        out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return out


def resample_linear(samples: np.ndarray, sr_in: int, sr_out: int) -> np.ndarray:
    if sr_in == sr_out or len(samples) < 2:
        return samples
    n_out = max(2, int(round(len(samples) * float(sr_out) / float(sr_in))))
    x_old = np.linspace(0.0, 1.0, len(samples), dtype=np.float64)
    x_new = np.linspace(0.0, 1.0, n_out, dtype=np.float64)
    return np.interp(x_new, x_old, samples).astype(np.float32)


def main():
    tmp = tempfile.mkdtemp(prefix="karavan_sfx_")
    print("Staging SFX in:", tmp)

    FIREARMS_BASE = "https://raw.githubusercontent.com/buddingmonkey/FreeFirearmsSFXLibrary/master/Prepared%20SFX/"
    ROBJ_BASE = "https://raw.githubusercontent.com/Robj1925/free-sfx-library/main/"
    LAV_BASE = "https://raw.githubusercontent.com/lavenderdotpet/CC0-Public-Domain-Sounds/main/"

    # 1. Firearms (WAV -> trimmed, normalized 44.1kHz mono)
    gun_jobs = [
        (FIREARMS_BASE + urllib.parse.quote("Smith & Wesson 642/V_22P.wav"), "sfx_revolver.wav", 1.25),
        (FIREARMS_BASE + urllib.parse.quote("AK-47/C_27P.wav"), "sfx_ak47.wav", 1.15),
        (FIREARMS_BASE + urllib.parse.quote("Mossberg/N_26P.wav"), "sfx_shotgun.wav", 1.45),
        (FIREARMS_BASE + urllib.parse.quote("Mosin Nagant/M_21P.wav"), "sfx_sniper.wav", 1.55),
        (FIREARMS_BASE + urllib.parse.quote("AR-15/D_24P.wav"), "sfx_enemy_rifle.wav", 1.05),
    ]
    for url, out_name, max_s in gun_jobs:
        dl = os.path.join(tmp, out_name)
        if curl_download(url, dl):
            s, sr = read_wav_mono_f32(dl)
            s = trim_silence(s, sr, thresh=0.015, max_sec=max_s)
            s = resample_linear(s, sr, 44100)
            write_wav_mono_16(os.path.join(AUDIO_DIR, out_name), s, 44100, peak=0.92)
            print("OK WAV:", out_name, len(s) / 44100.0)

    # 2. Direct OGG CC0 downloads (Robj1925 & lavenderdotpet)
    ogg_jobs = [
        (ROBJ_BASE + "sounds/lavender-cc0-sounds/warfork-cc0/sounds/weapons/rocket_fire_strong.ogg", "sfx_rocket.ogg"),
        (ROBJ_BASE + "sounds/plinkfx/shoot/laser-1.ogg", "sfx_enemy_laser.ogg"),
        (ROBJ_BASE + "sounds/plinkfx/shoot/ricochet-1.ogg", "sfx_hit_metal.ogg"),
        (LAV_BASE + urllib.parse.quote("75-cc0-breaking-falling-hit-sfx/bfh1_falling_02.ogg"), "sfx_hit_flesh.ogg"),
        (LAV_BASE + urllib.parse.quote("25-CC0-bang-sfx/cannon_01.ogg"), "sfx_explosion_new.ogg"),
        (ROBJ_BASE + "sounds/plinkfx/creature/zombie-groan-1.ogg", "sfx_zombie_groan.ogg"),
        (ROBJ_BASE + "sounds/plinkfx/creature/roar-1.ogg", "sfx_zombie_screamer.ogg"),
        (LAV_BASE + urllib.parse.quote("80-CC0-creature-sfx-2/attack_01.ogg"), "sfx_zombie_bite.ogg"),
        (ROBJ_BASE + "sounds/lavender-cc0-sounds/80-CC0-RPG-SFX/creature_monster_01.ogg", "sfx_zombie_die.ogg"),
        (ROBJ_BASE + "sounds/plinkfx/scifi/robot-chatter-1.ogg", "sfx_robot_chatter.ogg"),
        (LAV_BASE + urllib.parse.quote("30-cc0-sfx-loops/ambient_01.ogg"), "sfx_desert_ambient_ogg.ogg"),
    ]
    for url, out_name in ogg_jobs:
        dst = os.path.join(AUDIO_DIR, out_name)
        if curl_download(url, dst):
            print("OK OGG:", out_name, os.path.getsize(dst))

    # 3. Machete & Crossbow (WAV from Slash.wav + bowstring twang)
    slash_dl = os.path.join(tmp, "slash.wav")
    if curl_download(ROBJ_BASE + urllib.parse.quote("sounds/lavender-cc0-sounds/Micro Pack - Organic Wooshes/Slash.wav"), slash_dl):
        s_slash, sr_s = read_wav_mono_f32(slash_dl)
        s_slash = resample_linear(trim_silence(s_slash, sr_s, 0.008, 0.45), sr_s, 44100)
        write_wav_mono_16(os.path.join(AUDIO_DIR, "sfx_machete.wav"), s_slash, 44100, peak=0.88)
        print("OK WAV: sfx_machete.wav")

        # Crossbow: tight mechanical latch + whoosh + damped string twang
        n_cb = int(44100 * 0.38)
        t_cb = np.arange(n_cb, dtype=np.float32) / 44100.0
        twang = np.sin(2.0 * np.pi * (145.0 * np.exp(-t_cb * 4.5) + 75.0) * t_cb) * np.exp(-t_cb * 11.0) * 0.55
        twang += np.sin(2.0 * np.pi * 290.0 * t_cb) * np.exp(-t_cb * 18.0) * 0.25
        whoosh = np.zeros(n_cb, dtype=np.float32)
        ln = min(n_cb, len(s_slash))
        whoosh[:ln] = s_slash[:ln] * 0.70
        cb_mix = twang + whoosh
        write_wav_mono_16(os.path.join(AUDIO_DIR, "sfx_crossbow.wav"), cb_mix, 44100, peak=0.88)
        print("OK WAV: sfx_crossbow.wav")

    # 4. Robotic / Cyber Metal Scrapes & Servos (WAV)
    servo_dl = os.path.join(tmp, "servo.wav")
    if curl_download(ROBJ_BASE + "sounds/soundkit/sfx/glitchy-robotic-whoosh.wav", servo_dl):
        s_srv, sr_v = read_wav_mono_f32(servo_dl)
        s_srv = resample_linear(trim_silence(s_srv, sr_v, 0.01, 0.95), sr_v, 44100)
        write_wav_mono_16(os.path.join(AUDIO_DIR, "sfx_cyber_servo.wav"), s_srv, 44100, peak=0.86)
        print("OK WAV: sfx_cyber_servo.wav")

    scrape_dl = os.path.join(tmp, "scrape.wav")
    if curl_download(ROBJ_BASE + "sounds/soundkit/sfx/cymbal-scrape.wav", scrape_dl):
        s_scr, sr_c = read_wav_mono_f32(scrape_dl)
        s_scr = resample_linear(trim_silence(s_scr, sr_c, 0.01, 1.45), sr_c, 44100)
        # Pitch down slightly by 0.68x for heavy rusted metal groan
        s_scr = resample_linear(s_scr, 44100, int(44100 / 0.68))
        s_scr = s_scr[: int(44100 * 1.45)]
        write_wav_mono_16(os.path.join(AUDIO_DIR, "sfx_metal_scrape.wav"), s_scr, 44100, peak=0.86)
        print("OK WAV: sfx_metal_scrape.wav")

    # 5. Chainsaw 2-stroke revving burst (WAV) - gritty industrial saw
    sr_cs = 44100
    dur_cs = 0.24
    t_cs = np.arange(int(sr_cs * dur_cs), dtype=np.float32) / sr_cs
    rng = np.random.default_rng(42)
    f_eng = 62.0 + 18.0 * np.sin(2.0 * np.pi * 11.0 * t_cs)
    phase = np.cumsum(2.0 * np.pi * f_eng / sr_cs)
    saw = 0.5 * ((phase / np.pi) % 2.0 - 1.0)
    pulse = np.tanh(3.2 * (np.sin(phase) + 0.5 * saw))
    bite_noise = rng.normal(0.0, 0.28, len(t_cs)).astype(np.float32)
    cs_wave = pulse * 0.68 + bite_noise * 0.32
    fade_n = int(sr_cs * 0.012)
    cs_wave[:fade_n] *= np.linspace(0.0, 1.0, fade_n, dtype=np.float32)
    cs_wave[-fade_n:] *= np.linspace(1.0, 0.0, fade_n, dtype=np.float32)
    write_wav_mono_16(os.path.join(AUDIO_DIR, "sfx_chainsaw.wav"), cs_wave, sr_cs, peak=0.85)
    print("OK WAV: sfx_chainsaw.wav")

    # 6. Seamless Desert Wind Loop (WAV) - 8-second stereo-feel/filtered desert wind
    sr_w = 22050
    dur_w = 8.0
    n_w = int(sr_w * dur_w)
    rng_w = np.random.default_rng(1337)
    white = rng_w.normal(0.0, 1.0, n_w).astype(np.float32)
    # Periodic FFT bandpass/lowpass for seamless looping wind
    freqs = np.fft.rfftfreq(n_w, 1.0 / sr_w)
    spec = np.fft.rfft(white)
    # Pink/brown wind rolloff + resonant canyon howl at 190Hz & 340Hz
    gain = 1.0 / np.maximum(freqs, 18.0) ** 0.78
    gain *= (1.0 + 0.85 * np.exp(-((freqs - 185.0) / 42.0) ** 2))
    gain *= (1.0 + 0.55 * np.exp(-((freqs - 360.0) / 65.0) ** 2))
    gain[freqs < 30.0] *= 0.2
    gain[freqs > 2400.0] *= 0.12
    wind_base = np.fft.irfft(spec * gain, n=n_w).astype(np.float32)
    t_w = np.arange(n_w, dtype=np.float32) / sr_w
    gust = 0.65 + 0.35 * np.sin(2.0 * np.pi * (1.0 / dur_w) * t_w) * np.cos(2.0 * np.pi * (2.0 / dur_w) * t_w + 0.7)
    wind_loop = wind_base * gust
    write_wav_mono_16(os.path.join(AUDIO_DIR, "sfx_desert_wind_loop.wav"), wind_loop, sr_w, peak=0.72)
    print("OK WAV: sfx_desert_wind_loop.wav")

    shutil.rmtree(tmp, ignore_errors=True)
    print("AUDIO_MASTERING_DONE")


if __name__ == "__main__":
    main()
