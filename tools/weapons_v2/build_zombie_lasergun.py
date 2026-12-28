# -*- coding: utf-8 -*-
"""
Build high-poly post-apocalyptic cyber LaserGun.glb in models/weapons/LaserGun.glb
for the Lasergunner zombie-cyborg enemy.
"""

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

OUT_DIR = os.path.join(ROOT_DIR, "models", "weapons")
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"


def _make_plasma_mat() -> bpy.types.Material:
    mat = bpy.data.materials.new("Mat_LaserPlasma")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.15, 0.85, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.15
    bsdf.inputs["Emission Color"].default_value = (0.12, 0.82, 1.0, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 9.5
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def build_lasergun() -> str:
    dc.clear_scene()
    mats = wc.get_weapon_mats()
    mats["plasma"] = _make_plasma_mat()

    bm_dark = bmesh.new()
    bm_steel = bmesh.new()
    bm_rust = bmesh.new()
    bm_rivet = bmesh.new()
    bm_brass = bmesh.new()
    bm_rubber = bmesh.new()
    bm_tape = bmesh.new()
    bm_plasma = bmesh.new()

    by = 0.052

    # 1. Main upper & lower receiver + armored side plates
    wc.add_box(bm_dark, (0.048, 0.062, 0.340), (0.0, by, -0.060), bevel=0.004)
    wc.add_box(bm_rivet, (0.056, 0.042, 0.250), (0.0, by + 0.004, -0.050), bevel=0.003)
    wc.add_box(bm_rust, (0.052, 0.026, 0.140), (0.0, by - 0.022, 0.015), bevel=0.003)
    wc.add_bolt_row(bm_brass, [(0.029, by + 0.010, z) for z in (-0.15, -0.08, -0.01, 0.05)], 0.0032, 0.0025, (1, 0, 0))
    wc.add_bolt_row(bm_brass, [(-0.029, by + 0.010, z) for z in (-0.15, -0.08, -0.01, 0.05)], 0.0032, 0.0025, (-1, 0, 0))

    # 2. Skeletonized cyber buttstock + rubber pad
    wc.add_box(bm_dark, (0.032, 0.030, 0.170), (0.0, by + 0.006, 0.195), bevel=0.003)
    wc.add_tube_path(bm_steel, [(0.0, by - 0.012, 0.110), (0.0, by - 0.048, 0.185), (0.0, by - 0.058, 0.275)], [0.011, 0.010, 0.011], segs=10)
    wc.add_box(bm_rubber, (0.036, 0.105, 0.024), (0.0, by - 0.022, 0.285), bevel=0.004)

    # 3. Pistol grip + trigger guard + trigger
    wc.add_tube_path(bm_rubber, [(0.0, 0.014, 0.042), (0.0, -0.036, 0.062), (0.0, -0.082, 0.080)], [0.018, 0.019, 0.020], segs=10)
    wc.add_tape_wrap(bm_tape, (0.0, -0.012, 0.052), (0.0, -0.065, 0.072), r_base=0.022, turns=4, segs=10)
    wc.add_tube_path(bm_dark, [(0.0, 0.018, 0.022), (0.0, -0.016, 0.018), (0.0, -0.018, -0.024), (0.0, 0.018, -0.030)], 0.0035, segs=8)
    wc.add_box(bm_brass, (0.005, 0.022, 0.007), (0.0, 0.004, -0.004), bevel=0.001)

    # 4. Under-barrel plasma battery cell + brass contacts + braided power conduit
    wc.add_cyl(bm_rust, 0.026, 0.026, 14, (0.0, by - 0.046, -0.220), (0.0, by - 0.046, -0.070))
    wc.add_cyl(bm_brass, 0.028, 0.028, 14, (0.0, by - 0.046, -0.225), (0.0, by - 0.046, -0.205))
    wc.add_cyl(bm_brass, 0.028, 0.028, 14, (0.0, by - 0.046, -0.085), (0.0, by - 0.046, -0.065))
    wc.add_box(bm_plasma, (0.010, 0.012, 0.110), (0.024, by - 0.046, -0.145), bevel=0.001)
    wc.add_box(bm_plasma, (0.010, 0.012, 0.110), (-0.024, by - 0.046, -0.145), bevel=0.001)
    wc.add_tube_path(
        bm_rubber,
        [(-0.022, by - 0.046, -0.080), (-0.042, by - 0.028, -0.035), (-0.036, by + 0.004, 0.020), (-0.024, by + 0.008, 0.060)],
        [0.007, 0.006, 0.006, 0.006],
        segs=10,
    )

    # 5. Twin magnetic emitter rails + cooling fins + glowing plasma core barrel
    for sx in (-1.0, 1.0):
        wc.add_box(bm_steel, (0.013, 0.028, 0.300), (sx * 0.020, by + 0.004, -0.370), bevel=0.002)
        wc.add_box(bm_dark, (0.009, 0.014, 0.280), (sx * 0.024, by - 0.014, -0.365), bevel=0.001)

    for i in range(6):
        fz = -0.255 - i * 0.042
        wc.add_box(bm_dark, (0.056, 0.044, 0.012), (0.0, by + 0.002, fz), bevel=0.0015)

    # Glowing central plasma chamber & focus rings
    wc.add_cyl(bm_plasma, 0.013, 0.013, 14, (0.0, by + 0.004, -0.510), (0.0, by + 0.004, -0.220))
    wc.add_cyl(bm_brass, 0.019, 0.016, 16, (0.0, by + 0.004, -0.525), (0.0, by + 0.004, -0.495))
    wc.add_cyl(bm_steel, 0.021, 0.019, 16, (0.0, by + 0.004, -0.540), (0.0, by + 0.004, -0.522))

    # 6. Top tactical rail + capacitor optic
    wc.add_box(bm_dark, (0.024, 0.010, 0.240), (0.0, by + 0.036, -0.060), bevel=0.0015)
    wc.add_cyl(bm_steel, 0.015, 0.015, 14, (0.0, by + 0.055, -0.110), (0.0, by + 0.055, -0.010))
    wc.add_cyl(bm_plasma, 0.010, 0.010, 12, (0.0, by + 0.055, -0.114), (0.0, by + 0.055, -0.108))

    wc.finalize_part("LaserGun_Chassis", bm_dark, mats["dark_steel"])
    wc.finalize_part("LaserGun_Rails", bm_steel, mats["blued_steel"])
    wc.finalize_part("LaserGun_Rust", bm_rust, mats["rusted_steel"])
    wc.finalize_part("LaserGun_Rivets", bm_rivet, mats["riveted_steel"])
    wc.finalize_part("LaserGun_Brass", bm_brass, mats["brass"])
    wc.finalize_part("LaserGun_Rubber", bm_rubber, mats["rubber"])
    wc.finalize_part("LaserGun_Tape", bm_tape, mats["cloth_tape"])
    wc.finalize_part("LaserGun_Plasma", bm_plasma, mats["plasma"])

    wc.make_empty("MuzzlePoint", (0.0, by + 0.004, -0.542))

    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, "LaserGun.glb")
    dc.export_glb(out_path)

    tri_count = sum(
        sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
        for obj in bpy.data.objects if obj.type == 'MESH'
    )
    print(f"[VERIFY] LaserGun: path={out_path} | tris={tri_count}")
    if tri_count < 600:
        raise RuntimeError(f"LaserGun triangle count too low: {tri_count} < 600")
    return out_path


def render_preview(glb_path: str, out_png: str) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    bpy.ops.object.light_add(type='SUN', location=(2.0, -2.0, 3.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(40.0), 0.0, math.radians(25.0))

    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 20
    scene.render.resolution_x = 800
    scene.render.resolution_y = 520

    world = bpy.data.worlds.new("LaserGunPreviewW")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.14, 0.14, 0.16, 1.0)

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    scene.camera = cam
    cam.location = Vector((0.46, -0.34, 0.22))
    direction = Vector((0.0, 0.16, 0.04)) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    out_glb = build_lasergun()
    render_preview(out_glb, os.path.join(ART_DIR, "verify_zombie_lasergun.png"))
    print("LASERGUN_BUILT_OK")
