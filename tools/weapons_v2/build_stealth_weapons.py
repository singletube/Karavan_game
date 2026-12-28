# -*- coding: utf-8 -*-
"""
Build 2 high-poly post-apocalyptic stealth weapons in models/weapons_v2/:
  - fp_crossbow.glb (Арбалет Пустоши)
  - fp_machete.glb (Мачете Курьера)
Imports already-textured FP_Arm_L / FP_Arm_R from existing fp_*.glb so Rocketbox
textures are preserved 100% without needing external FBX files.
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from tools.dungeons import dungeon_common as dc
import weapon_common as wc

OUT_DIR = os.path.join(ROOT_DIR, "models", "weapons_v2")
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"


def _import_fp_arms_from(src_glb: str, keep_left: bool = True, keep_right: bool = True):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, src_glb))
    new_objs = [o for o in bpy.data.objects if o not in before]
    arm_l = None
    arm_r = None
    for o in new_objs:
        if o.name == "FP_Arm_L" and keep_left:
            arm_l = o
        elif o.name == "FP_Arm_R" and keep_right:
            arm_r = o
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return arm_l, arm_r


def _verify_weapon(name: str, out_path: str) -> None:
    missing = [req for req in ("MuzzlePoint", "EjectPoint", "MovingPart", "RightGripPoint", "LeftGripPoint", "FP_Arm_R") if req not in bpy.data.objects]
    tri_count = sum(
        sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
        for obj in bpy.data.objects if obj.type == 'MESH'
    )
    print(f"[VERIFY] {name}: path={out_path} | tris={tri_count} | missing={missing}")
    if missing:
        raise RuntimeError(f"{name} missing required objects: {missing}")
    if tri_count <= 1200:
        raise RuntimeError(f"{name} triangle count too low: {tri_count} <= 1200")


def build_crossbow() -> str:
    dc.clear_scene()
    arm_l, arm_r = _import_fp_arms_from("fp_scrap_sniper.glb", keep_left=True, keep_right=True)
    mats = wc.get_weapon_mats()
    by = 0.048

    bm_steel = bmesh.new()
    bm_dark = bmesh.new()
    bm_rust = bmesh.new()
    bm_brass = bmesh.new()
    bm_wood = bmesh.new()
    bm_tape = bmesh.new()
    bm_trit = bmesh.new()
    bm_moving = bmesh.new()

    # Main rail trough & trigger housing
    wc.add_box(bm_steel, (0.036, 0.026, 0.480), (0, by, -0.175), bevel=0.002)
    wc.add_box(bm_dark, (0.012, 0.008, 0.450), (-0.014, by + 0.015, -0.170), bevel=0.001)
    wc.add_box(bm_dark, (0.012, 0.008, 0.450), (0.014, by + 0.015, -0.170), bevel=0.001)
    wc.add_bolt_row(bm_brass, [(0.019, by + 0.005, z) for z in (-0.36, -0.24, -0.12, 0.02)], 0.0026, 0.002, (1, 0, 0))
    wc.add_bolt_row(bm_brass, [(-0.019, by + 0.005, z) for z in (-0.36, -0.24, -0.12, 0.02)], 0.0026, 0.002, (-1, 0, 0))

    # Carved walnut stock, pistol grip & forend grip
    wc.add_tube_path(bm_wood, [(0, 0.014, 0.055), (0, -0.038, 0.072), (0, -0.078, 0.086)], [0.015, 0.017, 0.018], segs=10)
    wc.add_box(bm_wood, (0.032, 0.044, 0.190), (0, 0.024, 0.180), bevel=0.004)
    wc.add_box(bm_wood, (0.034, 0.028, 0.185), (0, 0.022, -0.240), bevel=0.004)
    wc.add_tape_wrap(bm_tape, (0, 0.022, -0.200), (0, 0.022, -0.295), r_base=0.024, turns=4, segs=12)
    wc.add_tape_wrap(bm_tape, (0, 0.032, 0.125), (0, 0.032, 0.225), r_base=0.024, turns=5, segs=12)
    wc.add_tube_path(bm_dark, [(0, 0.018, 0.025), (0, -0.015, 0.022), (0, -0.018, -0.015), (0, 0.018, -0.022)], 0.003, segs=8)

    # Bolted front prod mount + curved leaf-spring steel bow limbs + pulley cams + string
    wc.add_box(bm_rust, (0.075, 0.038, 0.044), (0, by + 0.002, -0.415), bevel=0.003)
    for sx in (-1.0, 1.0):
        wc.add_tube_path(
            bm_dark,
            [(sx * 0.030, by + 0.002, -0.415), (sx * 0.130, by + 0.002, -0.390), (sx * 0.225, by + 0.002, -0.335), (sx * 0.265, by + 0.002, -0.290)],
            [0.014, 0.012, 0.010, 0.008],
            segs=10,
        )
        wc.add_cyl(bm_brass, 0.018, 0.018, 12, (sx * 0.265, by - 0.010, -0.290), (sx * 0.265, by + 0.014, -0.290))
    # Cocked bowstring from left cam to trigger latch & back to right cam
    wc.add_tube_path(bm_tape, [(-0.265, by + 0.011, -0.290), (0.0, by + 0.014, -0.040), (0.265, by + 0.011, -0.290)], 0.0028, segs=8)

    # Open tritium sights aligned at gy = 0.085
    wc.add_box(bm_dark, (0.022, 0.014, 0.016), (0, 0.076, -0.010), bevel=0.001)
    wc.add_box(bm_dark, (0.004, 0.008, 0.012), (-0.006, 0.082, -0.010))
    wc.add_box(bm_dark, (0.004, 0.008, 0.012), (0.006, 0.082, -0.010))
    wc.add_box(bm_dark, (0.005, 0.014, 0.014), (0, 0.078, -0.415), bevel=0.001)
    wc.add_sphere(bm_trit, (0.0, 0.085, -0.414), (0.0024, 0.0024, 0.0024), segs=10, rings=6)

    # MovingPart: Steel-tipped feathered crossbow bolt sitting in the rail
    wc.add_cyl(bm_moving, 0.0048, 0.0048, 10, (0, by + 0.016, -0.045), (0, by + 0.016, -0.425))
    wc.add_cyl(bm_moving, 0.0095, 0.0012, 6, (0, by + 0.016, -0.425), (0, by + 0.016, -0.465))
    for ang_d in (0.0, 120.0, 240.0):
        a = math.radians(ang_d)
        wc.add_box(bm_moving, (0.002, 0.012, 0.052), (math.cos(a) * 0.007, by + 0.016 + math.sin(a) * 0.007, -0.080), rot_deg_g=(0, 0, ang_d))

    wc.finalize_part("Crossbow_Steel", bm_steel, mats["riveted_steel"], smooth=False, uv_tile=0.38)
    wc.finalize_part("Crossbow_Dark", bm_dark, mats["dark_steel"], smooth=True, uv_tile=0.35)
    wc.finalize_part("Crossbow_Rust", bm_rust, mats["rusted_steel"], smooth=True, uv_tile=0.35)
    wc.finalize_part("Crossbow_Brass", bm_brass, mats["brass"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Crossbow_Wood", bm_wood, mats["walnut"], smooth=True, uv_tile=0.35)
    wc.finalize_part("Crossbow_Tape", bm_tape, mats["cloth_tape"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Crossbow_Tritium", bm_trit, mats["tritium_green"], smooth=True, uv_tile=0.20)
    wc.finalize_part("MovingPart", bm_moving, mats["blued_steel"], smooth=True, uv_tile=0.28)

    wc.make_empty("MuzzlePoint", (0.0, by + 0.016, -0.470))
    wc.make_empty("EjectPoint", (0.02, by + 0.02, -0.05))
    wc.make_empty("RightGripPoint", (0.0, -0.034, 0.072))
    wc.make_empty("LeftGripPoint", (0.0, 0.020, -0.250))

    out_path = os.path.join(OUT_DIR, "fp_crossbow.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_crossbow", out_path)
    return out_path


def build_machete() -> str:
    dc.clear_scene()
    _, arm_r = _import_fp_arms_from("fp_revolver.glb", keep_left=False, keep_right=True)
    mats = wc.get_weapon_mats()

    bm_steel = bmesh.new()
    bm_dark = bmesh.new()
    bm_rust = bmesh.new()
    bm_wood = bmesh.new()
    bm_tape = bmesh.new()
    bm_brass = bmesh.new()
    bm_moving = bmesh.new()

    # Handle positioned right in the revolver right-hand grip (0.0, -0.035, 0.032) tilted forward!
    # Blade extends forward (-Z) and up (+Y) at ~32 deg
    # Handle
    wc.add_tube_path(
        bm_wood,
        [(0.0, -0.075, 0.048), (0.0, -0.022, 0.025), (0.0, 0.030, 0.002)],
        [0.019, 0.017, 0.018],
        segs=12,
    )
    wc.add_tape_wrap(bm_tape, (0.0, -0.060, 0.042), (0.0, 0.015, 0.008), r_base=0.020, turns=6, segs=14)
    # Crossguard + pommel cap
    wc.add_box(bm_rust, (0.036, 0.016, 0.056), (0.0, 0.038, -0.004), rot_deg_g=(-24, 0, 0), bevel=0.002)
    wc.add_cyl(bm_brass, 0.020, 0.018, 12, (0.0, -0.075, 0.048), (0.0, -0.086, 0.053))

    # Heavy forged machete blade with clipped tip & serrated spine
    blade_pts = [
        (0.0, 0.042, -0.010),
        (0.0, 0.115, -0.105),
        (0.0, 0.195, -0.215),
        (0.0, 0.275, -0.325),
        (0.0, 0.340, -0.410),
        (0.0, 0.365, -0.465),
    ]
    for i in range(len(blade_pts) - 1):
        p0, p1 = blade_pts[i], blade_pts[i + 1]
        mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
        w_h = 0.044 if i < 3 else (0.052 if i == 3 else 0.034)
        wc.add_box(bm_steel, (0.0045, w_h, 0.135), mid, rot_deg_g=(36, 0, 0), bevel=0.0012)
        # Sharpened bright edge strip along lower front
        wc.add_box(bm_dark, (0.0025, 0.010, 0.132), (0.0, mid[1] - w_h * 0.42, mid[2] - 0.010), rot_deg_g=(36, 0, 0), bevel=0.0008)

    # Serrated sawback teeth along spine
    for k in range(7):
        t = 0.18 + float(k) * 0.09
        py = 0.06 + t * 0.29
        pz = -0.03 - t * 0.38
        wc.add_box(bm_rust, (0.005, 0.011, 0.014), (0.0, py + 0.022, pz + 0.012), rot_deg_g=(16, 0, 0))

    # MovingPart: small brass lanyard ring at pommel
    wc.add_cyl(bm_moving, 0.012, 0.012, 10, (-0.012, -0.088, 0.054), (0.012, -0.088, 0.054))

    blood = [(0.0, 0.26, -0.30, 0.09), (0.0, 0.33, -0.40, 0.08)]
    wc.finalize_part("Machete_Blade", bm_steel, mats["riveted_steel"], smooth=False, uv_tile=0.35, blood_spots=blood)
    wc.finalize_part("Machete_Edge", bm_dark, mats["blued_steel"], smooth=True, uv_tile=0.30, blood_spots=blood)
    wc.finalize_part("Machete_Rust", bm_rust, mats["rusted_steel"], smooth=True, uv_tile=0.30)
    wc.finalize_part("Machete_Handle", bm_wood, mats["walnut"], smooth=True, uv_tile=0.30)
    wc.finalize_part("Machete_Tape", bm_tape, mats["cloth_tape"], smooth=True, uv_tile=0.25)
    wc.finalize_part("Machete_Brass", bm_brass, mats["brass"], smooth=True, uv_tile=0.25)
    wc.finalize_part("MovingPart", bm_moving, mats["brass"], smooth=True, uv_tile=0.25)

    wc.make_empty("MuzzlePoint", (0.0, 0.22, -0.32))
    wc.make_empty("EjectPoint", (0.03, 0.02, -0.05))
    wc.make_empty("RightGripPoint", (0.0, -0.032, 0.028))
    wc.make_empty("LeftGripPoint", (-0.018, -0.050, 0.042))

    out_path = os.path.join(OUT_DIR, "fp_machete.glb")
    dc.export_glb(out_path)
    _verify_weapon("fp_machete", out_path)
    return out_path


def render_preview(fname: str, out_png: str) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fname))

    bpy.ops.object.light_add(type='SUN', location=(2.0, -2.0, 3.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(40.0), 0.0, math.radians(25.0))

    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 20
    scene.render.resolution_x = 800
    scene.render.resolution_y = 520

    world = bpy.data.worlds.new("StealthPreviewW")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.28, 0.25, 0.22, 1.0)

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    scene.camera = cam
    cam.location = Vector((0.38, -0.36, 0.24))
    direction = Vector((0.0, 0.16, 0.08)) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    build_crossbow()
    build_machete()
    render_preview("fp_crossbow.glb", os.path.join(ART_DIR, "verify_fp_crossbow.png"))
    render_preview("fp_machete.glb", os.path.join(ART_DIR, "verify_fp_machete.png"))
    print("ALL_STEALTH_WEAPONS_BUILT_OK")
