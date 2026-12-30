#!/usr/bin/env python3
"""
Апгрейд v3:
1) Настоящая бензопила (Freedoom, пересемплированная в 44100 Гц 16-bit mono PCM).
2) Реальные звуки перезарядки под каждое оружие.
3) 48 разнообразных голосов зомби/демонов (Freedoom + 80-CC0-creature-SFX + 80-CC0-creature-sfx-2).
4) Удаление старых синтетических пищалок/трещоток бензопилы.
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
TMP_DIR = os.path.join(REPO_ROOT, "tools", "audio", "_tmp_v3")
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


def download_with_fallback(urls: list[str], dst: str) -> None:
    last_err = None
    for u in urls:
        try:
            download_curl(u, dst)
            return
        except Exception as exc:
            last_err = exc
    raise RuntimeError(str(last_err))


def convert_wav_to_44100_mono(src_path: str, dst_path: str) -> None:
    with wave.open(src_path, "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)

    if sw == 1:
        x = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128.0) / 128.0
    elif sw == 2:
        x = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    elif sw == 3:
        b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3)
        ints = (b[:, 0].astype(np.int32)
                | (b[:, 1].astype(np.int32) << 8)
                | (b[:, 2].astype(np.int32) << 16))
        ints = np.where(ints & 0x800000, ints - 0x1000000, ints)
        x = ints.astype(np.float32) / 8388608.0
    elif sw == 4:
        x = np.frombuffer(raw, dtype=np.int32).astype(np.float32) / 2147483648.0
    else:
        raise RuntimeError(f"Unsupported sample width {sw} in {src_path}")

    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)

    if sr != SR and len(x) > 0:
        num = max(1, int(round(len(x) * (SR / float(sr)))))
        x = signal.resample(x, num).astype(np.float32)

    peak = float(np.max(np.abs(x))) if len(x) > 0 else 0.0
    if peak > 1e-6:
        x = x * (0.88 / peak)
    x = np.clip(x, -1.0, 1.0)
    pcm = (x * 32767.0).astype(np.int16)

    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    with wave.open(dst_path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def remove_old_chainsaw_buzzers() -> None:
    removed = 0
    for fn in ("shot_chainsaw_2.wav", "shot_chainsaw_3.wav"):
        for suf in ("", ".import"):
            p = os.path.join(OUT_DIR, fn + suf)
            if os.path.exists(p):
                os.remove(p)
                removed += 1
    print(f"Removed {removed} old synthetic chainsaw files.")


def main() -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(TMP_DIR, exist_ok=True)
    remove_old_chainsaw_buzzers()

    RE = "https://raw.githubusercontent.com/redeclipse/sounds/master/"
    XO = "https://raw.githubusercontent.com/xonotic/xonotic-data.pk3dir/master/"
    AC = "https://raw.githubusercontent.com/assaultcube/AC/master/"
    GL_MAIN = "https://raw.githubusercontent.com/Deases/GunLib/main/"
    GL_MASTER = "https://raw.githubusercontent.com/Deases/GunLib/master/"
    FD = "https://raw.githubusercontent.com/freedoom/freedoom/master/sounds/"
    RJ = "https://raw.githubusercontent.com/Robj1925/free-sfx-library/main/sounds/lavender-cc0-sounds/"

    def gl(rel: str) -> list[str]:
        return [GL_MAIN + rel, GL_MASTER + rel]

    # (out_name, urls, convert_wav)
    items: list[tuple[str, list[str], bool]] = [
        # 1. Real Freedoom Gas Chainsaw
        ("chainsaw_up.wav", [FD + "dssawup.wav"], True),
        ("chainsaw_idle.wav", [FD + "dssawidl.wav"], True),
        ("chainsaw_rev.wav", [FD + "dssawful.wav"], True),
        ("chainsaw_hit.wav", [FD + "dssawhit.wav"], True),

        # 2. Weapon-specific real reloads
        ("reload_ak_1.ogg", gl("sounds/ak47_reload.ogg"), False),
        ("reload_ak_2.ogg", [AC + "packages/audio/weapon/auto_reload.ogg"], False),
        ("reload_revolver_1.ogg", gl("sounds/deagle_reload.ogg"), False),
        ("reload_revolver_2.ogg", [AC + "packages/audio/weapon/pistol_reload.ogg"], False),
        ("reload_shotgun_shell_1.ogg", [RE + "weapons/shotgun/reload.ogg"], False),
        ("reload_shotgun_shell_2.ogg", [RE + "weapons/shotgun/reload2.ogg"], False),
        ("reload_shotgun_shell_3.ogg", [RE + "weapons/shotgun/reload3.ogg"], False),
        ("reload_shotgun_pump.ogg", gl("sounds/remington_reload.ogg"), False),
        ("reload_sniper_1.ogg", gl("sounds/awp_reload.ogg"), False),
        ("reload_sniper_2.ogg", [AC + "packages/audio/weapon/sniper_reload.ogg"], False),
        ("reload_rpg_1.ogg", gl("sounds/rpg_reload.ogg"), False),
        ("reload_crossbow_1.ogg", [XO + "sound/weapons/reload.ogg"], False),

        # 3. Zombie Groans (14 new)
        ("z_groan_01.ogg", [RJ + "80-CC0-creature-SFX/monster_01.ogg"], False),
        ("z_groan_02.ogg", [RJ + "80-CC0-creature-SFX/monster_02.ogg"], False),
        ("z_groan_03.ogg", [RJ + "80-CC0-creature-SFX/monster_03.ogg"], False),
        ("z_groan_04.ogg", [RJ + "80-CC0-creature-SFX/monster_04.ogg"], False),
        ("z_groan_05.ogg", [RJ + "80-CC0-creature-SFX/monster_05.ogg"], False),
        ("z_groan_06.ogg", [RJ + "80-CC0-creature-SFX/monster_06.ogg"], False),
        ("z_groan_07.ogg", [RJ + "80-CC0-creature-SFX/monster_07.ogg"], False),
        ("z_groan_08.ogg", [RJ + "80-CC0-creature-SFX/grunt_02.ogg"], False),
        ("z_groan_09.ogg", [RJ + "80-CC0-creature-SFX/grunt_03.ogg"], False),
        ("z_groan_10.ogg", [RJ + "80-CC0-creature-SFX/grunt_04.ogg"], False),
        ("z_groan_11.wav", [FD + "dsposact.wav"], True),
        ("z_groan_12.wav", [FD + "dsbgact.wav"], True),
        ("z_groan_13.wav", [FD + "dsdmact.wav"], True),
        ("z_groan_14.wav", [FD + "dsposit1.wav"], True),

        # 4. Zombie Bite / Melee Attacks (7)
        ("z_bite_01.ogg", [RJ + "80-CC0-creature-sfx-2/attack_01.ogg"], False),
        ("z_bite_02.ogg", [RJ + "80-CC0-creature-sfx-2/attack_02.ogg"], False),
        ("z_bite_03.ogg", [RJ + "80-CC0-creature-sfx-2/attack_03.ogg"], False),
        ("z_bite_04.ogg", [RJ + "80-CC0-creature-sfx-2/attack_04.ogg"], False),
        ("z_bite_05.ogg", [RJ + "80-CC0-creature-sfx-2/attack_05.ogg"], False),
        ("z_bite_06.wav", [FD + "dssgtatk.wav"], True),
        ("z_bite_07.wav", [FD + "dsclaw.wav"], True),

        # 5. Zombie Hurt (9)
        ("z_hurt_01.ogg", [RJ + "80-CC0-creature-SFX/hurt_01.ogg"], False),
        ("z_hurt_02.ogg", [RJ + "80-CC0-creature-SFX/hurt_02.ogg"], False),
        ("z_hurt_03.ogg", [RJ + "80-CC0-creature-SFX/hurt_03.ogg"], False),
        ("z_hurt_04.ogg", [RJ + "80-CC0-creature-SFX/hurt_04.ogg"], False),
        ("z_hurt_05.ogg", [RJ + "80-CC0-creature-SFX/hurt_05.ogg"], False),
        ("z_hurt_06.wav", [FD + "dspopain.wav"], True),
        ("z_hurt_07.wav", [FD + "dsdmpain.wav"], True),
        ("z_hurt_08.wav", [FD + "dsmnpain.wav"], True),
        ("z_hurt_09.wav", [FD + "dsvipain.wav"], True),

        # 6. Zombie Deaths (10)
        ("z_die_01.ogg", [RJ + "80-CC0-creature-sfx-2/die_01.ogg"], False),
        ("z_die_02.ogg", [RJ + "80-CC0-creature-sfx-2/die_02.ogg"], False),
        ("z_die_03.ogg", [RJ + "80-CC0-creature-sfx-2/die_03.ogg"], False),
        ("z_die_04.ogg", [RJ + "80-CC0-creature-sfx-2/die_04.ogg"], False),
        ("z_die_05.wav", [FD + "dspodth1.wav"], True),
        ("z_die_06.wav", [FD + "dspodth2.wav"], True),
        ("z_die_07.wav", [FD + "dsbgdth1.wav"], True),
        ("z_die_08.wav", [FD + "dssgtdth.wav"], True),
        ("z_die_09.wav", [FD + "dsbrsdth.wav"], True),
        ("z_die_10.wav", [FD + "dscybdth.wav"], True),

        # 7. Zombie Screams / Roars (8)
        ("z_scream_01.ogg", [RJ + "80-CC0-creature-SFX/roar_01.ogg"], False),
        ("z_scream_02.ogg", [RJ + "80-CC0-creature-SFX/roar_02.ogg"], False),
        ("z_scream_03.ogg", [RJ + "80-CC0-creature-SFX/roar_03.ogg"], False),
        ("z_scream_04.ogg", [RJ + "80-CC0-creature-SFX/scream_01.ogg"], False),
        ("z_scream_05.ogg", [RJ + "80-CC0-creature-SFX/scream_02.ogg"], False),
        ("z_scream_06.wav", [FD + "dsbrssit.wav"], True),
        ("z_scream_07.wav", [FD + "dscybsit.wav"], True),
        ("z_scream_08.wav", [FD + "dsbossit.wav"], True),
    ]

    def process_item(it):
        fname, urls, conv = it
        dst = os.path.join(OUT_DIR, fname)
        if os.path.exists(dst) and os.path.getsize(dst) >= 500:
            return fname
        if conv:
            tmp = os.path.join(TMP_DIR, fname)
            download_with_fallback(urls, tmp)
            convert_wav_to_44100_mono(tmp, dst)
        else:
            download_with_fallback(urls, dst)
        return fname

    print(f"Downloading & mastering {len(items)} audio assets (v3) ...")
    failed = []
    ok = 0
    with ThreadPoolExecutor(max_workers=3) as ex:
        futs = {ex.submit(process_item, it): it[0] for it in items}
        for fut in as_completed(futs):
            fn = futs[fut]
            try:
                fut.result()
                ok += 1
            except Exception as exc:
                failed.append((fn, str(exc)))
                print(f"[FAIL] {fn}: {exc}", file=sys.stderr)

    print(f"Audio v3 complete: {ok}/{len(items)} succeeded, {len(failed)} failed.")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
