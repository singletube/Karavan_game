"""Build 6 high-poly post-apocalyptic first-person weapon .glb models in models/weapons_v2/."""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from tools.dungeons import dungeon_common as dc
import weapon_common as wc
import rocketbox_fp_arms as rfa

OUT_DIR = os.path.join(ROOT_DIR, "models", "weapons_v2")


def _verify_weapon(name: str, out_path: str) -> None:
    """Verify required objects and minimum triangle count."""
    missing = [req for req in ("MuzzlePoint", "EjectPoint", "MovingPart", "RightGripPoint", "LeftGripPoint") if req not in bpy.data.objects]
    tri_count = sum(
        sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
        for obj in bpy.data.objects if obj.type == 'MESH'
    )
    print(f"[VERIFY] {name}: path={out_path} | tris={tri_count} | missing={missing}")
    if missing:
        raise RuntimeError(f"{name} missing required objects: {missing}")
    if tri_count <= 1200:
        raise RuntimeError(f"{name} triangle count too low: {tri_count} <= 1200")


# ==============================================================================
# 1. fp_revolver.glb (Ржавый Револьвер .44)
# ==============================================================================
def build_revolver() -> str:
    dc.clear_scene()
    mats = wc.get_weapon_mats()
    by = 0.055  # barrel centerline Y

    bm_steel = bmesh.new()
    bm_dark = bmesh.new()
    bm_rust = bmesh.new()
    bm_brass = bmesh.new()
    bm_wood = bmesh.new()
    bm_tape = bmesh.new()
    bm_trit = bmesh.new()
    bm_moving = bmesh.new()

    # Heavy octagonal barrel + top ventilated rib + underlug
    wc.add_cyl(bm_dark, 0.0145, 0.0140, 8, (0, by, -0.090), (0, by, -0.265))
    # Bore recess
    wc.add_cyl(bm_steel, 0.0065, 0.0065, 12, (0, by, -0.265), (0, by, -0.286), cap_ends=False)
    # Top ventilated rib
    wc.add_box(bm_dark, (0.011, 0.005, 0.175), (0, by + 0.017, -0.178), bevel=0.001)
    for z_post in (-0.115, -0.155, -0.195, -0.235):
        wc.add_box(bm_steel, (0.009, 0.006, 0.012), (0, by + 0.012, z_post))
    # Underlug ejector housing
    wc.add_cyl(bm_dark, 0.0075, 0.0070, 10, (0, by - 0.017, -0.090), (0, by - 0.017, -0.235))
    wc.add_box(bm_dark, (0.012, 0.014, 0.140), (0, by - 0.011, -0.162), bevel=0.0015)

    # Welded compensator at muzzle
    wc.add_box(bm_rust, (0.024, 0.032, 0.032), (0, by + 0.002, -0.270), bevel=0.002)
    for slot_z in (-0.262, -0.276):
        wc.add_box(bm_steel, (0.026, 0.004, 0.005), (0, by + 0.016, slot_z))

    # Iron sights aligned to gy = 0.085
    wc.add_box(bm_dark, (0.005, 0.012, 0.016), (0, 0.078, -0.262), bevel=0.0008)
    wc.add_sphere(bm_trit, (0.0, 0.085, -0.260), (0.0022, 0.0022, 0.0022), segs=10, rings=6)
    # Rear notch sight
    wc.add_box(bm_dark, (0.014, 0.008, 0.012), (0, 0.077, 0.015), bevel=0.001)
    wc.add_box(bm_dark, (0.004, 0.006, 0.010), (-0.005, 0.082, 0.015))
    wc.add_box(bm_dark, (0.004, 0.006, 0.010), (0.005, 0.082, 0.015))

    # Riveted steel frame & cylinder window
    wc.add_box(bm_steel, (0.024, 0.012, 0.105), (0, by + 0.018, -0.045), bevel=0.0015)  # top strap
    wc.add_box(bm_steel, (0.024, 0.020, 0.110), (0, 0.018, -0.042), bevel=0.002)        # lower frame
    wc.add_box(bm_steel, (0.026, 0.056, 0.036), (0, 0.042, 0.004), bevel=0.002)         # recoil shield
    wc.add_box(bm_rust, (0.025, 0.048, 0.024), (0, 0.044, -0.095), bevel=0.002)         # front crane block
    # Side rivets
    wc.add_bolt_row(bm_brass, [(0.013, 0.022, -0.01), (0.013, 0.045, 0.012), (0.013, 0.016, -0.06)], 0.0025, 0.002, (1, 0, 0))
    wc.add_bolt_row(bm_brass, [(-0.013, 0.022, -0.01), (-0.013, 0.045, 0.012), (-0.013, 0.016, -0.06)], 0.0025, 0.002, (-1, 0, 0))

    # Exposed spur hammer & trigger
    wc.add_box(bm_rust, (0.007, 0.024, 0.018), (0, 0.062, 0.024), rot_deg_g=(-28, 0, 0), bevel=0.001)
    wc.add_box(bm_dark, (0.006, 0.008, 0.016), (0, 0.074, 0.034), rot_deg_g=(-15, 0, 0), bevel=0.001)
    wc.add_tube_path(
        bm_dark,
        [(0, 0.010, -0.015), (0, -0.014, -0.018), (0, -0.022, -0.034), (0, -0.012, -0.048), (0, 0.008, -0.052)],
        0.0032, segs=8,
    )
    wc.add_box(bm_brass, (0.005, 0.018, 0.006), (0, -0.004, -0.032), rot_deg_g=(25, 0, 0))

    # MovingPart: 6-chamber fluted cylinder centered at its own axis (0, cyl_y, -0.053)
    cyl_y = by - 0.004
    cyl_z = -0.053
    wc.add_cyl(bm_moving, 0.025, 0.025, 24, (0, 0, 0.031), (0, 0, -0.031))
    wc.add_cyl(bm_moving, 0.007, 0.007, 12, (0, 0, 0.037), (0, 0, -0.035))  # center pin
    for i in range(6):
        ang = math.radians(i * 60.0 + 30.0)
        cx = math.sin(ang) * 0.0155
        cy_off = math.cos(ang) * 0.0155
        # Brass cartridge rim at rear of chamber (stays at exact world pos)
        wc.add_cyl(bm_brass, 0.0062, 0.0062, 12, (cx, cyl_y + cy_off, -0.019), (cx, cyl_y + cy_off, -0.023))
        wc.add_cyl(bm_brass, 0.0052, 0.0052, 12, (cx, cyl_y + cy_off, -0.023), (cx, cyl_y + cy_off, -0.082))
        # Flute rib between chambers (local to MovingPart)
        fang = math.radians(i * 60.0)
        fx = math.sin(fang) * 0.0245
        fy = math.cos(fang) * 0.0245
        wc.add_cyl(bm_moving, 0.0032, 0.0032, 8, (fx, fy, 0.027), (fx, fy, -0.027))

    # Cloth-taped walnut grip
    wc.add_tube_path(
        bm_wood,
        [(0, 0.018, 0.012), (0, -0.025, 0.026), (0, -0.068, 0.042), (0, -0.098, 0.052)],
        [0.016, 0.018, 0.020, 0.021], segs=12,
    )
    wc.add_tape_wrap(bm_tape, (0, -0.012, 0.020), (0, -0.075, 0.044), r_base=0.021, turns=6, segs=14)
    wc.add_cyl(bm_brass, 0.021, 0.019, 12, (0, -0.098, 0.052), (0, -0.105, 0.055))  # butt cap

    wc.finalize_part("Revolver_Steel", bm_steel, mats["riveted_steel"], smooth=False, uv_tile=0.35)
    wc.finalize_part("Revolver_Dark", bm_dark, mats["dark_steel"], smooth=True, uv_tile=0.35, scorch_spots=[(0, by, -0.27, 0.06)])
    wc.finalize_part("Revolver_Rust", bm_rust, mats["rusted_steel"], smooth=False, uv_tile=0.35)
    wc.finalize_part("Revolver_Brass", bm_brass, mats["brass"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Revolver_Grip", bm_wood, mats["walnut"], smooth=True, uv_tile=0.30)
    wc.finalize_part("Revolver_Tape", bm_tape, mats["cloth_tape"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Revolver_Tritium", bm_trit, mats["tritium_green"], smooth=True, uv_tile=0.2)
    moving_obj = wc.finalize_part("MovingPart", bm_moving, mats["blued_steel"], smooth=True, uv_tile=0.30)
    moving_obj.location = dc.g2b(0.0, cyl_y, cyl_z)

    wc.make_empty("MuzzlePoint", (0.0, by, -0.286))
    wc.make_empty("EjectPoint", (0.04, 0.04, -0.05))
    wc.make_empty("RightGripPoint", (0.0, -0.032, 0.028))
    wc.make_empty("LeftGripPoint", (-0.018, -0.050, 0.042))
    rfa.add_rocketbox_fp_arms(
        right_grip_g=(0.008, -0.042, 0.036),
        right_hand_fwd_g=(0.0, -0.22, -0.98),
        right_palm_in_g=(-1.0, 0.0, 0.0),
        right_elbow_g=(0.14, -0.16, 0.35),
        left_grip_g=(-0.014, -0.098, 0.046),
        left_hand_fwd_g=(0.75, 0.12, -0.65),
        left_palm_in_g=(0.15, 0.94, 0.30),
        left_elbow_g=(-0.15, -0.22, 0.34),
        right_curl_deg=90.0,
        left_curl_deg=88.0,
        right_trigger_finger=True,
        right_thumb_curl_deg=72.0,
        right_thumb_inward_deg=62.0,
        left_thumb_curl_deg=60.0,
        left_thumb_inward_deg=46.0,
        right_index_curl_mults=(("", 0.65), ("1", 0.85), ("2", 0.60)),
    )

    out_path = os.path.join(OUT_DIR, "fp_revolver.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_revolver", out_path)
    return out_path


# ==============================================================================
# 2. fp_wasteland_ak.glb (Калаш Пустоши)
# ==============================================================================
def build_wasteland_ak() -> str:
    dc.clear_scene()
    mats = wc.get_weapon_mats()
    by = 0.045

    bm_steel = bmesh.new()
    bm_dark = bmesh.new()
    bm_rust = bmesh.new()
    bm_wood = bmesh.new()
    bm_tape = bmesh.new()
    bm_trit = bmesh.new()
    bm_moving = bmesh.new()

    # Stamped riveted receiver & ribbed dust cover
    wc.add_box(bm_steel, (0.034, 0.042, 0.215), (0, 0.030, -0.035), bevel=0.002)
    wc.add_cyl(bm_steel, 0.016, 0.016, 14, (0, 0.054, 0.068), (0, 0.054, -0.135))
    for r_z in (-0.11, -0.075, -0.04, -0.005, 0.03):
        wc.add_box(bm_steel, (0.031, 0.004, 0.008), (0, 0.068, r_z))
    # Rivets along receiver sides
    wc.add_bolt_row(bm_dark, [(0.018, 0.036, z) for z in (-0.12, -0.09, -0.02, 0.04, 0.06)], 0.0025, 0.002, (1, 0, 0))
    wc.add_bolt_row(bm_dark, [(-0.018, 0.036, z) for z in (-0.12, -0.09, -0.02, 0.04, 0.06)], 0.0025, 0.002, (-1, 0, 0))
    # Selector lever
    wc.add_box(bm_rust, (0.004, 0.012, 0.085), (0.019, 0.038, -0.025), rot_deg_g=(6, 0, 0))

    # MovingPart: Bolt carrier & curved side charging handle
    wc.add_cyl(bm_moving, 0.009, 0.009, 12, (0.013, 0.048, -0.01), (0.013, 0.048, -0.095))
    wc.add_tube_path(
        bm_moving,
        [(0.014, 0.048, -0.045), (0.030, 0.049, -0.045), (0.036, 0.052, -0.038)],
        [0.0045, 0.0042, 0.0055], segs=10,
    )

    # Barrel + gas tube + front sight hood + slant muzzle brake
    wc.add_cyl(bm_dark, 0.010, 0.0085, 16, (0, by, -0.140), (0, by, -0.495))
    wc.add_cyl(bm_dark, 0.008, 0.008, 12, (0, by + 0.022, -0.145), (0, by + 0.022, -0.345))  # gas tube
    wc.add_box(bm_rust, (0.016, 0.034, 0.024), (0, by + 0.012, -0.345), bevel=0.0015)          # gas block
    # Slant muzzle brake
    wc.add_cyl(bm_dark, 0.0115, 0.0105, 14, (0, by, -0.495), (0, by, -0.530))
    # Front sight hood + tritium dot at gy = 0.085
    wc.add_box(bm_dark, (0.014, 0.030, 0.022), (0, 0.068, -0.465), bevel=0.001)
    wc.add_box(bm_dark, (0.003, 0.018, 0.014), (-0.007, 0.082, -0.465))
    wc.add_box(bm_dark, (0.003, 0.018, 0.014), (0.007, 0.082, -0.465))
    wc.add_box(bm_dark, (0.003, 0.008, 0.006), (0.0, 0.080, -0.465))
    wc.add_sphere(bm_trit, (0.0, 0.085, -0.465), (0.0022, 0.0022, 0.0022), segs=10, rings=6)
    # Rear leaf sight at gy = 0.085
    wc.add_box(bm_dark, (0.016, 0.010, 0.036), (0, 0.078, -0.115), bevel=0.001)
    wc.add_box(bm_dark, (0.004, 0.005, 0.008), (-0.005, 0.085, -0.105))
    wc.add_box(bm_dark, (0.004, 0.005, 0.008), (0.005, 0.085, -0.105))

    # Scarred walnut handguard + steel hose clamps
    wc.add_box(bm_wood, (0.034, 0.026, 0.165), (0, by - 0.004, -0.225), bevel=0.005, bevel_segs=2)
    wc.add_box(bm_wood, (0.028, 0.018, 0.145), (0, by + 0.022, -0.225), bevel=0.004, bevel_segs=2)
    wc.add_hose_clamp(bm_rust, (0, by + 0.006, -0.175), 0.024, 0.010)
    wc.add_hose_clamp(bm_rust, (0, by + 0.006, -0.275), 0.024, 0.010)

    # Curved ribbed steel magazine wrapped with cloth tape
    mag_pts = [
        (0, 0.005, -0.095),
        (0, -0.045, -0.102),
        (0, -0.095, -0.118),
        (0, -0.142, -0.142),
        (0, -0.178, -0.172),
    ]
    for i in range(len(mag_pts) - 1):
        p0, p1 = mag_pts[i], mag_pts[i + 1]
        mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
        wc.add_box(bm_dark, (0.024, 0.052, 0.058), mid, rot_deg_g=(68 - i * 8, 0, 0), bevel=0.002)
    wc.add_tape_wrap(bm_tape, (0, -0.070, -0.108), (0, -0.135, -0.138), r_base=0.028, turns=5, segs=12)

    # Pistol grip + trigger guard
    wc.add_tube_path(bm_wood, [(0, 0.012, 0.025), (0, -0.035, 0.042), (0, -0.080, 0.058)], [0.015, 0.017, 0.018], segs=10)
    wc.add_tube_path(bm_dark, [(0, 0.010, -0.002), (0, -0.016, -0.005), (0, -0.018, -0.036), (0, 0.010, -0.044)], 0.003, segs=8)
    wc.add_box(bm_rust, (0.005, 0.018, 0.006), (0, -0.004, -0.022), rot_deg_g=(24, 0, 0))

    # Welded rebar skeleton stock
    wc.add_tube_path(bm_rust, [(0, 0.042, 0.072), (0, 0.038, 0.255)], 0.007, segs=8)
    wc.add_tube_path(bm_rust, [(0, 0.016, 0.072), (0, -0.048, 0.255)], 0.007, segs=8)
    wc.add_tube_path(bm_rust, [(0, 0.038, 0.255), (0, -0.048, 0.255)], 0.0085, segs=8)
    wc.add_tube_path(bm_rust, [(0, 0.040, 0.165), (0, -0.015, 0.165)], 0.005, segs=8)

    wc.finalize_part("AK_Receiver", bm_steel, mats["blued_steel"], smooth=False, uv_tile=0.38)
    wc.finalize_part("AK_Barrel", bm_dark, mats["dark_steel"], smooth=True, uv_tile=0.35, scorch_spots=[(0, by, -0.51, 0.06)])
    wc.finalize_part("AK_Rust", bm_rust, mats["rusted_steel"], smooth=True, uv_tile=0.35)
    wc.finalize_part("AK_Wood", bm_wood, mats["walnut"], smooth=True, uv_tile=0.32)
    wc.finalize_part("AK_Tape", bm_tape, mats["cloth_tape"], smooth=True, uv_tile=0.25)
    wc.finalize_part("AK_Tritium", bm_trit, mats["tritium_green"], smooth=True, uv_tile=0.2)
    wc.finalize_part("MovingPart", bm_moving, mats["blued_steel"], smooth=True, uv_tile=0.30)

    wc.make_empty("MuzzlePoint", (0.0, by, -0.530))
    wc.make_empty("EjectPoint", (0.04, 0.04, -0.05))
    wc.make_empty("RightGripPoint", (0.0, -0.035, 0.042))
    wc.make_empty("LeftGripPoint", (0.0, by - 0.006, -0.225))
    rfa.add_rocketbox_fp_arms(
        right_grip_g=(0.0, -0.032, 0.040),
        right_hand_fwd_g=(0.0, -0.15, -1.0),
        right_palm_in_g=(-1.0, 0.0, 0.0),
        right_elbow_g=(0.15, -0.15, 0.36),
        left_grip_g=(0.0, by - 0.012, -0.225),
        left_hand_fwd_g=(0.55, 0.28, -0.78),
        left_palm_in_g=(0.15, 0.96, 0.15),
        left_elbow_g=(-0.16, -0.16, 0.30),
        right_curl_deg=76.0,
        left_curl_deg=66.0,
        right_trigger_finger=True,
    )

    out_path = os.path.join(OUT_DIR, "fp_wasteland_ak.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_wasteland_ak", out_path)
    return out_path


# ==============================================================================
# 3. fp_scrap_shotgun.glb (Траншейный Дробовик)
# ==============================================================================
def build_scrap_shotgun() -> str:
    dc.clear_scene()
    mats = wc.get_weapon_mats()
    by = 0.058

    bm_steel = bmesh.new()
    bm_dark = bmesh.new()
    bm_rust = bmesh.new()
    bm_wood = bmesh.new()
    bm_tape = bmesh.new()
    bm_shell = bmesh.new()
    bm_brass = bmesh.new()
    bm_moving = bmesh.new()

    # Heavy dark-steel barrel + underbarrel mag tube
    wc.add_cyl(bm_dark, 0.0135, 0.0125, 18, (0, by, -0.100), (0, by, -0.520))
    wc.add_cyl(bm_dark, 0.0120, 0.0120, 16, (0, by - 0.029, -0.100), (0, by - 0.029, -0.475))
    wc.add_cyl(bm_rust, 0.0135, 0.0135, 14, (0, by - 0.029, -0.470), (0, by - 0.029, -0.492))  # mag cap
    wc.add_box(bm_rust, (0.018, 0.042, 0.018), (0, by - 0.015, -0.455), bevel=0.0015)          # barrel clamp

    # Perforated steel heat shield (arched ribs + bands)
    for hz in range(11):
        z0 = -0.130 - hz * 0.030
        wc.add_cyl(bm_steel, 0.017, 0.017, 14, (0, by + 0.002, z0), (0, by + 0.002, z0 - 0.014), cap_ends=False)
    wc.add_box(bm_steel, (0.004, 0.012, 0.330), (-0.016, by + 0.003, -0.285))
    wc.add_box(bm_steel, (0.004, 0.012, 0.330), (0.016, by + 0.003, -0.285))

    # Spiked breaching muzzle ring
    wc.add_cyl(bm_rust, 0.0165, 0.0165, 16, (0, by, -0.502), (0, by, -0.524))
    for i in range(6):
        ang = math.radians(i * 60.0)
        sx = math.sin(ang) * 0.0145
        sy = by + math.cos(ang) * 0.0145
        wc.add_cyl(bm_steel, 0.0035, 0.0005, 6, (sx, sy, -0.524), (sx, sy, -0.540))

    # Sights aligned at gy = 0.085
    wc.add_box(bm_dark, (0.006, 0.012, 0.014), (0, 0.079, -0.505))
    wc.add_sphere(bm_brass, (0, 0.085, -0.505), (0.0025, 0.0025, 0.0025), segs=10, rings=6)
    wc.add_box(bm_dark, (0.016, 0.010, 0.014), (0, 0.080, 0.025), bevel=0.001)
    wc.add_box(bm_dark, (0.004, 0.006, 0.010), (-0.006, 0.085, 0.025))
    wc.add_box(bm_dark, (0.004, 0.006, 0.010), (0.006, 0.085, 0.025))

    # Bolted steel receiver
    wc.add_box(bm_steel, (0.036, 0.056, 0.185), (0, 0.044, -0.010), bevel=0.003)
    wc.add_bolt_row(bm_dark, [(0.019, 0.055, z) for z in (-0.07, -0.02, 0.04)], 0.003, 0.002, (1, 0, 0))
    wc.add_bolt_row(bm_dark, [(-0.019, 0.055, z) for z in (-0.07, -0.02, 0.04)], 0.003, 0.002, (-1, 0, 0))
    # Trigger guard & trigger
    wc.add_tube_path(bm_dark, [(0, 0.016, 0.015), (0, -0.010, 0.012), (0, -0.014, -0.020), (0, 0.016, -0.032)], 0.0032, segs=8)
    wc.add_box(bm_brass, (0.005, 0.018, 0.006), (0, 0.002, -0.008), rot_deg_g=(24, 0, 0))

    # Side saddle on left holding 4 red-and-brass 12-gauge shells
    wc.add_box(bm_dark, (0.008, 0.034, 0.115), (-0.022, 0.044, -0.015), bevel=0.001)
    for i in range(4):
        sz = -0.055 + i * 0.026
        wc.add_cyl(bm_shell, 0.0092, 0.0092, 12, (-0.026, 0.064, sz), (-0.026, 0.024, sz))
        wc.add_cyl(bm_brass, 0.0098, 0.0098, 12, (-0.026, 0.024, sz), (-0.026, 0.012, sz))

    # MovingPart: Ribbed taped pump forend
    py = by - 0.029
    wc.add_cyl(bm_moving, 0.023, 0.022, 18, (0, py, -0.210), (0, py, -0.355))
    for rz in range(7):
        z0 = -0.222 - rz * 0.018
        wc.add_cyl(bm_moving, 0.025, 0.025, 16, (0, py, z0), (0, py, z0 - 0.008))
    wc.add_tape_wrap(bm_tape, (0, py, -0.235), (0, py, -0.320), r_base=0.0255, turns=4, segs=14)

    # Sawed-off wrapped walnut stock
    wc.add_tube_path(
        bm_wood,
        [(0, 0.035, 0.078), (0, 0.010, 0.125), (0, -0.035, 0.178), (0, -0.068, 0.215)],
        [0.018, 0.019, 0.022, 0.024], segs=12,
    )
    wc.add_tape_wrap(bm_tape, (0, 0.005, 0.130), (0, -0.048, 0.192), r_base=0.023, turns=5, segs=12)

    wc.finalize_part("Shotgun_Receiver", bm_steel, mats["riveted_steel"], smooth=False, uv_tile=0.38)
    wc.finalize_part("Shotgun_Barrel", bm_dark, mats["dark_steel"], smooth=True, uv_tile=0.35, scorch_spots=[(0, by, -0.52, 0.07)])
    wc.finalize_part("Shotgun_Rust", bm_rust, mats["rusted_steel"], smooth=True, uv_tile=0.35)
    wc.finalize_part("Shotgun_Wood", bm_wood, mats["walnut"], smooth=True, uv_tile=0.30)
    wc.finalize_part("Shotgun_Tape", bm_tape, mats["cloth_tape"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Shotgun_Shells", bm_shell, mats["shell_red"], smooth=True, uv_tile=0.20)
    wc.finalize_part("Shotgun_Brass", bm_brass, mats["brass"], smooth=True, uv_tile=0.20)
    wc.finalize_part("MovingPart", bm_moving, mats["scrap_wood"], smooth=True, uv_tile=0.30)

    wc.make_empty("MuzzlePoint", (0.0, by, -0.540))
    wc.make_empty("EjectPoint", (0.04, 0.04, -0.05))
    wc.make_empty("RightGripPoint", (0.0, 0.008, 0.125))
    wc.make_empty("LeftGripPoint", (0.0, py, -0.285))
    rfa.add_rocketbox_fp_arms(
        right_grip_g=(0.0, 0.008, 0.125),
        right_hand_fwd_g=(0.0, -0.15, -1.0),
        right_palm_in_g=(-1.0, 0.0, 0.0),
        right_elbow_g=(0.15, -0.15, 0.38),
        left_grip_g=(0.0, py - 0.008, -0.285),
        left_hand_fwd_g=(0.55, 0.28, -0.78),
        left_palm_in_g=(0.15, 0.96, 0.15),
        left_elbow_g=(-0.16, -0.16, 0.30),
        right_curl_deg=76.0,
        left_curl_deg=66.0,
        right_trigger_finger=True,
    )

    out_path = os.path.join(OUT_DIR, "fp_scrap_shotgun.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_scrap_shotgun", out_path)
    return out_path


# ==============================================================================
# 4. fp_scrap_sniper.glb (Винтовка «Вентиль»)
# ==============================================================================
def build_scrap_sniper() -> str:
    dc.clear_scene()
    mats = wc.get_weapon_mats()
    by = 0.048

    bm_steel = bmesh.new()
    bm_dark = bmesh.new()
    bm_rust = bmesh.new()
    bm_brass = bmesh.new()
    bm_wood = bmesh.new()
    bm_tape = bmesh.new()
    bm_rubber = bmesh.new()
    bm_lens = bmesh.new()
    bm_moving = bmesh.new()

    # Long fluted anti-materiel barrel + chunky twin-baffle muzzle brake
    wc.add_cyl(bm_dark, 0.0155, 0.0125, 18, (0, by, -0.130), (0, by, -0.680))
    for i in range(6):
        ang = math.radians(i * 60.0)
        fx, fy = math.sin(ang) * 0.0135, by + math.cos(ang) * 0.0135
        wc.add_cyl(bm_steel, 0.0022, 0.0020, 6, (fx, fy, -0.180), (fx, fy, -0.620))
    # Twin-baffle muzzle brake
    wc.add_box(bm_rust, (0.044, 0.032, 0.068), (0, by, -0.712), bevel=0.002)
    wc.add_box(bm_dark, (0.046, 0.016, 0.014), (0, by, -0.696))
    wc.add_box(bm_dark, (0.046, 0.016, 0.014), (0, by, -0.722))

    # Heavy welded receiver + top rail
    wc.add_box(bm_steel, (0.040, 0.050, 0.225), (0, 0.036, -0.020), bevel=0.0025)
    wc.add_box(bm_dark, (0.022, 0.010, 0.190), (0, 0.065, -0.025), bevel=0.001)
    wc.add_bolt_row(bm_brass, [(0.021, 0.045, z) for z in (-0.10, -0.05, 0.03, 0.07)], 0.003, 0.002, (1, 0, 0))

    # MovingPart: Oversized bolt handle & valve-style knob
    wc.add_cyl(bm_moving, 0.011, 0.011, 14, (0, 0.048, 0.045), (0, 0.048, -0.065))
    wc.add_tube_path(bm_moving, [(0.012, 0.048, 0.025), (0.034, 0.044, 0.030), (0.042, 0.030, 0.035)], 0.005, segs=10)
    wc.add_sphere(bm_moving, (0.044, 0.026, 0.036), (0.010, 0.010, 0.010), segs=12, rings=8)

    # Telescopic scope centered at gx=0, gy=0.086 (dead-center ADS)
    sy = 0.086
    wc.add_cyl(bm_brass, 0.015, 0.015, 20, (0, sy, 0.030), (0, sy, -0.155))   # main tube
    wc.add_cyl(bm_dark, 0.015, 0.024, 20, (0, sy, -0.155), (0, sy, -0.220))   # objective bell
    wc.add_cyl(bm_dark, 0.015, 0.021, 20, (0, sy, 0.030), (0, sy, 0.078))     # ocular bell
    wc.add_cyl(bm_rubber, 0.022, 0.023, 18, (0, sy, 0.078), (0, sy, 0.112))   # rubber eyecup
    wc.add_cyl(bm_lens, 0.021, 0.021, 18, (0, sy, -0.216), (0, sy, -0.221))   # front optic lens
    wc.add_cyl(bm_lens, 0.018, 0.018, 18, (0, sy, 0.074), (0, sy, 0.079))     # rear optic lens
    # Scope rings & turrets
    for rz in (-0.005, -0.110):
        wc.add_cyl(bm_dark, 0.019, 0.019, 14, (0, sy, rz + 0.010), (0, sy, rz - 0.010))
        wc.add_box(bm_dark, (0.024, 0.024, 0.020), (0, sy - 0.014, rz), bevel=0.001)
    wc.add_cyl(bm_brass, 0.007, 0.007, 10, (0, sy + 0.014, -0.058), (0, sy + 0.024, -0.058))
    wc.add_cyl(bm_brass, 0.007, 0.007, 10, (0.014, sy, -0.058), (0.024, sy, -0.058))

    # Handguard + folded front bipod legs
    wc.add_box(bm_wood, (0.038, 0.032, 0.240), (0, 0.026, -0.250), bevel=0.004)
    wc.add_hose_clamp(bm_rust, (0, 0.034, -0.195), 0.026, 0.010)
    wc.add_hose_clamp(bm_rust, (0, 0.034, -0.320), 0.026, 0.010)
    wc.add_box(bm_rust, (0.032, 0.020, 0.026), (0, 0.012, -0.450), bevel=0.002)
    wc.add_cyl(bm_dark, 0.006, 0.005, 10, (-0.022, 0.010, -0.450), (-0.024, 0.006, -0.250))
    wc.add_cyl(bm_dark, 0.006, 0.005, 10, (0.022, 0.010, -0.450), (0.024, 0.006, -0.250))

    # Magazine + pistol grip + wrapped cheek-rest stock
    wc.add_box(bm_dark, (0.026, 0.070, 0.078), (0, -0.018, -0.065), rot_deg_g=(8, 0, 0), bevel=0.002)
    wc.add_tube_path(bm_wood, [(0, 0.014, 0.055), (0, -0.038, 0.072), (0, -0.078, 0.086)], [0.015, 0.017, 0.018], segs=10)
    wc.add_box(bm_wood, (0.032, 0.048, 0.195), (0, 0.020, 0.185), bevel=0.004)
    wc.add_tape_wrap(bm_tape, (0, 0.032, 0.125), (0, 0.032, 0.235), r_base=0.024, turns=5, segs=12)
    wc.add_box(bm_rubber, (0.034, 0.056, 0.014), (0, 0.016, 0.285), bevel=0.002)

    wc.finalize_part("Sniper_Receiver", bm_steel, mats["riveted_steel"], smooth=False, uv_tile=0.40)
    wc.finalize_part("Sniper_Barrel", bm_dark, mats["dark_steel"], smooth=True, uv_tile=0.38, scorch_spots=[(0, by, -0.71, 0.08)])
    wc.finalize_part("Sniper_Rust", bm_rust, mats["rusted_steel"], smooth=True, uv_tile=0.35)
    wc.finalize_part("Sniper_Brass", bm_brass, mats["brass"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Sniper_Wood", bm_wood, mats["walnut"], smooth=True, uv_tile=0.35)
    wc.finalize_part("Sniper_Tape", bm_tape, mats["cloth_tape"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Sniper_Rubber", bm_rubber, mats["rubber"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Sniper_Optic", bm_lens, mats["optic_lens"], smooth=True, uv_tile=0.20)
    wc.finalize_part("MovingPart", bm_moving, mats["blued_steel"], smooth=True, uv_tile=0.28)

    wc.make_empty("MuzzlePoint", (0.0, by, -0.746))
    wc.make_empty("EjectPoint", (0.04, 0.04, -0.05))
    wc.make_empty("RightGripPoint", (0.0, -0.034, 0.072))
    wc.make_empty("LeftGripPoint", (0.0, 0.020, -0.250))
    rfa.add_rocketbox_fp_arms(
        right_grip_g=(0.0, -0.032, 0.070),
        right_hand_fwd_g=(0.0, -0.15, -1.0),
        right_palm_in_g=(-1.0, 0.0, 0.0),
        right_elbow_g=(0.15, -0.15, 0.38),
        left_grip_g=(0.0, 0.012, -0.250),
        left_hand_fwd_g=(0.55, 0.28, -0.78),
        left_palm_in_g=(0.15, 0.96, 0.15),
        left_elbow_g=(-0.16, -0.16, 0.30),
        right_curl_deg=76.0,
        left_curl_deg=66.0,
        right_trigger_finger=True,
    )

    out_path = os.path.join(OUT_DIR, "fp_scrap_sniper.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_scrap_sniper", out_path)
    return out_path


# ==============================================================================
# 5. fp_scrap_rpg.glb (Труба-Гранатомёт)
# ==============================================================================
def build_scrap_rpg() -> str:
    dc.clear_scene()
    mats = wc.get_weapon_mats()
    by = 0.048

    bm_rust = bmesh.new()
    bm_dark = bmesh.new()
    bm_hazard = bmesh.new()
    bm_brass = bmesh.new()
    bm_wood = bmesh.new()
    bm_tape = bmesh.new()
    bm_moving = bmesh.new()

    # Thick industrial launch tube + flared rear venturi exhaust bell
    wc.add_cyl(bm_rust, 0.034, 0.034, 24, (0, by, 0.280), (0, by, -0.435))
    wc.add_lathe(
        bm_dark,
        [(0.035, 0.0), (0.028, 0.03), (0.046, 0.10)],
        (0, by, 0.280), axis_g=(0, 0, 1), segs=24,
    )
    # Hazard-striped muzzle band & collar
    wc.add_cyl(bm_hazard, 0.0365, 0.0365, 24, (0, by, -0.320), (0, by, -0.395))
    wc.add_cyl(bm_dark, 0.038, 0.038, 24, (0, by, -0.415), (0, by, -0.440))

    # Welded heat-shield cage
    for cz in (-0.06, -0.14, -0.22, -0.29):
        wc.add_cyl(bm_dark, 0.042, 0.042, 18, (0, by, cz + 0.005), (0, by, cz - 0.005))
    for i in range(6):
        ang = math.radians(i * 60.0 + 15.0)
        rx, ry = math.sin(ang) * 0.041, by + math.cos(ang) * 0.041
        wc.add_cyl(bm_dark, 0.003, 0.003, 6, (rx, ry, -0.055), (rx, ry, -0.295))

    # Side pressure gauge
    wc.add_cyl(bm_brass, 0.016, 0.016, 16, (-0.038, by + 0.008, -0.110), (-0.050, by + 0.008, -0.110))
    wc.add_tube_path(bm_brass, [(-0.042, by - 0.006, -0.110), (-0.042, by - 0.024, -0.110), (-0.030, by - 0.024, -0.110)], 0.003, segs=8)

    # Flip-up iron leaf sight aligned at gy = 0.085
    wc.add_box(bm_dark, (0.016, 0.010, 0.018), (0, by + 0.034, -0.240), bevel=0.001)
    wc.add_box(bm_dark, (0.004, 0.016, 0.006), (-0.006, 0.080, -0.240))
    wc.add_box(bm_dark, (0.004, 0.016, 0.006), (0.006, 0.080, -0.240))
    wc.add_box(bm_dark, (0.004, 0.008, 0.006), (0.0, 0.085, 0.020))

    # Bolted twin grips
    wc.add_tube_path(bm_wood, [(0, 0.016, -0.020), (0, -0.036, -0.005), (0, -0.078, 0.008)], [0.015, 0.017, 0.018], segs=10)
    wc.add_tape_wrap(bm_tape, (0, -0.010, -0.012), (0, -0.065, 0.004), r_base=0.019, turns=4, segs=12)
    wc.add_tube_path(bm_dark, [(0, 0.016, -0.210), (0, -0.038, -0.205), (0, -0.080, -0.200)], [0.014, 0.016, 0.017], segs=10)

    # MovingPart: Protruding finned HE rocket warhead
    wc.add_lathe(
        bm_moving,
        [
            (0.018, -0.02), (0.022, 0.02), (0.038, 0.07),
            (0.040, 0.11), (0.028, 0.16), (0.010, 0.21), (0.004, 0.225),
        ],
        (0, by, -0.405), axis_g=(0, 0, -1), segs=22,
    )
    for i in range(4):
        ang = math.radians(i * 90.0 + 45.0)
        fx, fy = math.sin(ang) * 0.028, by + math.cos(ang) * 0.028
        wc.add_box(bm_moving, (0.003, 0.022, 0.038), (fx, fy, -0.415), rot_deg_g=(0, 0, -i * 90.0 - 45.0))

    wc.finalize_part("RPG_Tube", bm_rust, mats["rusted_steel"], smooth=True, uv_tile=0.45, scorch_spots=[(0, by, 0.35, 0.12)])
    wc.finalize_part("RPG_Dark", bm_dark, mats["dark_steel"], smooth=True, uv_tile=0.40)
    wc.finalize_part("RPG_Hazard", bm_hazard, mats["hazard"], smooth=True, uv_tile=0.35)
    wc.finalize_part("RPG_Brass", bm_brass, mats["brass"], smooth=True, uv_tile=0.25)
    wc.finalize_part("RPG_Grip", bm_wood, mats["walnut"], smooth=True, uv_tile=0.30)
    wc.finalize_part("RPG_Tape", bm_tape, mats["cloth_tape"], smooth=True, uv_tile=0.25)
    wc.finalize_part("MovingPart", bm_moving, mats["olive_ordnance"], smooth=True, uv_tile=0.35)

    wc.make_empty("MuzzlePoint", (0.0, by, -0.630))
    wc.make_empty("EjectPoint", (0.04, 0.04, -0.05))
    wc.make_empty("RightGripPoint", (0.0, -0.036, -0.005))
    wc.make_empty("LeftGripPoint", (0.0, -0.038, -0.205))
    rfa.add_rocketbox_fp_arms(
        right_grip_g=(0.0, -0.034, -0.005),
        right_hand_fwd_g=(0.0, -0.15, -1.0),
        right_palm_in_g=(-1.0, 0.0, 0.0),
        right_elbow_g=(0.15, -0.15, 0.34),
        left_grip_g=(0.0, -0.044, -0.205),
        left_hand_fwd_g=(0.25, -0.10, -0.96),
        left_palm_in_g=(0.92, 0.35, 0.15),
        left_elbow_g=(-0.18, -0.19, 0.28),
        right_curl_deg=76.0,
        left_curl_deg=76.0,
        right_trigger_finger=True,
    )

    out_path = os.path.join(OUT_DIR, "fp_scrap_rpg.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_scrap_rpg", out_path)
    return out_path


# ==============================================================================
# 6. fp_chainsaw.glb (Бензопила «Потрошитель»)
# ==============================================================================
def build_chainsaw() -> str:
    dc.clear_scene()
    mats = wc.get_weapon_mats()
    bar_x = 0.012
    bar_y = 0.035

    bm_orange = bmesh.new()
    bm_dark = bmesh.new()
    bm_steel = bmesh.new()
    bm_rust = bmesh.new()
    bm_rubber = bmesh.new()
    bm_moving = bmesh.new()

    # 2-stroke engine housing + cooling fins
    wc.add_box(bm_orange, (0.115, 0.095, 0.195), (0, 0.025, 0.035), bevel=0.008, bevel_segs=2)
    wc.add_box(bm_dark, (0.090, 0.030, 0.145), (0, 0.072, 0.045), bevel=0.004)
    for fz in range(6):
        wc.add_box(bm_steel, (0.076, 0.004, 0.008), (0, 0.088, -0.015 + fz * 0.022))

    # Side exhaust muffler with soot
    wc.add_box(bm_rust, (0.032, 0.052, 0.080), (0.068, 0.028, -0.025), bevel=0.004)
    wc.add_cyl(bm_dark, 0.008, 0.008, 10, (0.080, 0.038, -0.040), (0.092, 0.042, -0.052))

    # Pull-starter housing & T-handle on left
    wc.add_cyl(bm_dark, 0.042, 0.042, 16, (-0.056, 0.025, 0.040), (-0.068, 0.025, 0.040))
    wc.add_cyl(bm_rubber, 0.007, 0.007, 10, (-0.075, 0.055, 0.020), (-0.075, 0.055, 0.065))

    # Wraparound steel pipe top handle (left hand grip) + rear trigger handle
    wc.add_tube_path(
        bm_steel,
        [(-0.064, -0.010, 0.010), (-0.066, 0.098, 0.005), (0.0, 0.115, -0.030), (0.058, 0.095, -0.035), (0.060, 0.010, -0.020)],
        0.011, segs=12,
    )
    # Rear trigger handle
    wc.add_tube_path(
        bm_dark,
        [(0, 0.055, 0.125), (0, 0.055, 0.215), (0, -0.015, 0.225), (0, -0.015, 0.125)],
        0.014, segs=12,
    )
    # Front sight bead at gy = 0.085
    wc.add_box(bm_rust, (0.008, 0.014, 0.012), (0, 0.080, -0.075))

    # Long notched steel guide bar
    wc.add_box(bm_steel, (0.008, 0.048, 0.495), (bar_x, bar_y, -0.320), bevel=0.002)
    wc.add_cyl(bm_steel, 0.024, 0.024, 16, (bar_x - 0.004, bar_y, -0.568), (bar_x + 0.004, bar_y, -0.568))
    wc.add_box(bm_dark, (0.012, 0.024, 0.045), (bar_x, bar_y, -0.078), bevel=0.002)

    # MovingPart: Jagged ripper teeth chain looping around the guide bar
    # Top & bottom straight runs
    for i in range(16):
        tz = -0.095 - i * 0.030
        # Top tooth
        wc.add_box(bm_moving, (0.007, 0.011, 0.014), (bar_x, bar_y + 0.027, tz), rot_deg_g=(-18, 0, 0))
        # Bottom tooth
        wc.add_box(bm_moving, (0.007, 0.011, 0.014), (bar_x, bar_y - 0.027, tz), rot_deg_g=(18, 0, 0))
    # Nose curve teeth
    for i in range(7):
        ang = math.radians(-90 + i * 30)
        ny = bar_y + math.sin(ang) * 0.027
        nz = -0.568 - math.cos(ang) * 0.027
        wc.add_box(bm_moving, (0.007, 0.011, 0.014), (bar_x, ny, nz), rot_deg_g=(i * 30, 0, 0))

    blood = [(bar_x, bar_y, -0.45, 0.18), (bar_x, bar_y, -0.25, 0.14)]

    wc.finalize_part("Chainsaw_Housing", bm_orange, mats["rusted_orange"], smooth=False, uv_tile=0.40, blood_spots=blood, scorch_spots=[(0.07, 0.03, -0.03, 0.08)])
    wc.finalize_part("Chainsaw_Dark", bm_dark, mats["dark_steel"], smooth=True, uv_tile=0.35)
    wc.finalize_part("Chainsaw_Bar", bm_steel, mats["blued_steel"], smooth=True, uv_tile=0.35, blood_spots=blood)
    wc.finalize_part("Chainsaw_Rust", bm_rust, mats["rusted_steel"], smooth=True, uv_tile=0.35, scorch_spots=[(0.07, 0.03, -0.03, 0.09)])
    wc.finalize_part("Chainsaw_Rubber", bm_rubber, mats["rubber"], smooth=True, uv_tile=0.25)
    wc.finalize_part("MovingPart", bm_moving, mats["riveted_steel"], smooth=False, uv_tile=0.25, blood_spots=blood)

    wc.make_empty("MuzzlePoint", (0.0, bar_y, -0.595))
    wc.make_empty("EjectPoint", (0.04, 0.04, -0.05))
    wc.make_empty("RightGripPoint", (0.0, 0.055, 0.175))
    wc.make_empty("LeftGripPoint", (-0.035, 0.106, -0.012))
    rfa.add_rocketbox_fp_arms(
        right_grip_g=(0.0, 0.028, 0.175),
        right_hand_fwd_g=(0.0, -0.85, -0.52),
        right_palm_in_g=(-0.95, 0.15, 0.25),
        right_elbow_g=(0.18, -0.16, 0.38),
        left_grip_g=(-0.068, 0.048, -0.015),
        left_hand_fwd_g=(0.25, 0.65, -0.70),
        left_palm_in_g=(0.92, -0.25, 0.25),
        left_elbow_g=(-0.22, -0.18, 0.26),
        right_curl_deg=76.0,
        left_curl_deg=76.0,
        right_trigger_finger=True,
    )

    out_path = os.path.join(OUT_DIR, "fp_chainsaw.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_chainsaw", out_path)
    return out_path


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    only = None
    if "--" in sys.argv:
        idx = sys.argv.index("--")
        if idx + 1 < len(sys.argv):
            only = set(sys.argv[idx + 1:])
    builders = {
        "revolver": build_revolver,
        "ak": build_wasteland_ak,
        "shotgun": build_scrap_shotgun,
        "sniper": build_scrap_sniper,
        "rpg": build_scrap_rpg,
        "chainsaw": build_chainsaw,
    }
    results = []
    for k, fn in builders.items():
        if only and k not in only:
            continue
        results.append(fn())
    print(f"ALL {len(results)} WEAPONS EXPORTED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
