# -*- coding: utf-8 -*-
"""
Build 8 high-poly, weathered post-apocalyptic outpost structures in models/outpost/:
  1. outpost_gatehouse.glb
  2. outpost_watchtower.glb
  3. outpost_wall_segment.glb
  4. outpost_bazaar_tent.glb
  5. outpost_workshop.glb
  6. outpost_water_tower.glb
  7. outpost_command_post.glb
  8. outpost_campfire_pit.glb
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
WEAP_DIR = os.path.join(ROOT_DIR, "tools", "weapons_v2")
if WEAP_DIR not in sys.path:
    sys.path.insert(0, WEAP_DIR)

from tools.dungeons import dungeon_common as dc
import weapon_common as wc

OUT_DIR = os.path.join(ROOT_DIR, "models", "outpost")
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"


def get_outpost_mats() -> dict:
    return {
        "sandstone": dc.make_pbr_mat("Mat_OutpostSandstone", "red_canyon_rock.png", tint=(0.88, 0.78, 0.64), roughness=0.90, metallic=0.0),
        "sandstone_dark": dc.make_pbr_mat("Mat_OutpostSandstoneDark", "red_canyon_rock.png", tint=(0.64, 0.56, 0.46), roughness=0.92, metallic=0.0),
        "concrete": dc.make_pbr_mat("Mat_OutpostConcrete", "scorched_earth.png", tint=(0.72, 0.69, 0.64), roughness=0.88, metallic=0.0),
        "steel": dc.make_pbr_mat("Mat_OutpostSteel", "blued_metal.png", tint=(0.56, 0.58, 0.62), roughness=0.44, metallic=0.84),
        "rivets": dc.make_pbr_mat("Mat_OutpostRivets", "plane_rivets.png", tint=(0.68, 0.66, 0.64), roughness=0.50, metallic=0.80),
        "rust": dc.make_pbr_mat("Mat_OutpostRust", "corrugated_rust.png", tint=(0.78, 0.56, 0.42), roughness=0.72, metallic=0.58),
        "wood": dc.make_pbr_mat("Mat_OutpostWood", "caravan_wood_planks.png", tint=(0.78, 0.64, 0.50), roughness=0.76, metallic=0.0),
        "walnut": dc.make_pbr_mat("Mat_OutpostWalnut", "walnut_wood.png", tint=(0.72, 0.56, 0.44), roughness=0.68, metallic=0.0),
        "canvas": dc.make_pbr_mat("Mat_OutpostCanvas", "canopy_canvas.png", tint=(0.84, 0.74, 0.56), roughness=0.88, metallic=0.0),
        "rug_red": dc.make_pbr_mat("Mat_OutpostRugRed", "canopy_canvas.png", tint=(0.74, 0.24, 0.18), roughness=0.90, metallic=0.0),
        "camo_green": dc.make_pbr_mat("Mat_OutpostCamoGreen", "canopy_canvas.png", tint=(0.42, 0.48, 0.32), roughness=0.86, metallic=0.0),
        "brass": dc.make_pbr_mat("Mat_OutpostBrass", "blued_metal.png", tint=(0.94, 0.74, 0.34), roughness=0.34, metallic=0.90),
        "hazard": dc.make_pbr_mat("Mat_OutpostHazard", "barrel_hazard.png", tint=(0.94, 0.76, 0.22), roughness=0.58, metallic=0.25),
        "beacon_red": dc.make_pbr_mat("Mat_OutpostBeaconRed", "", tint=(1.0, 0.18, 0.10), roughness=0.2, metallic=0.0, emission=(1.0, 0.16, 0.08), emission_strength=5.5),
        "amber_glow": dc.make_pbr_mat("Mat_OutpostAmberGlow", "", tint=(1.0, 0.62, 0.22), roughness=0.25, metallic=0.0, emission=(1.0, 0.55, 0.14), emission_strength=4.8),
        "cyan_screen": dc.make_pbr_mat("Mat_OutpostCyanScreen", "", tint=(0.18, 0.88, 1.0), roughness=0.2, metallic=0.0, emission=(0.15, 0.85, 1.0), emission_strength=3.6),
    }


def _barbed_wire(bm, p0, p1, radius=0.14, coils=14):
    pts = []
    v0 = Vector(p0)
    v1 = Vector(p1)
    steps = coils * 6
    d = (v1 - v0).normalized()
    up = Vector((0.0, 1.0, 0.0)) if abs(d.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = d.cross(up).normalized()
    v = d.cross(u).normalized()
    for i in range(steps + 1):
        t = float(i) / float(steps)
        ang = t * coils * math.tau
        c = v0.lerp(v1, t) + u * (math.cos(ang) * radius) + v * (math.sin(ang) * radius)
        pts.append(tuple(c))
    wc.add_tube_path(bm, pts, 0.014, segs=5)


def _sandbag_row(bm, center_g, length: float, rows: int = 3, axis_x: bool = True):
    cx, cy, cz = center_g
    bag_len = 0.62
    n = max(1, int(round(length / bag_len)))
    for r in range(rows):
        y = cy + 0.14 + r * 0.25
        for i in range(n):
            off = -length * 0.5 + (i + 0.5) * (length / n) + (0.14 if r % 2 else 0.0)
            if axis_x:
                wc.add_box(bm, (bag_len * 0.92, 0.24, 0.44), (cx + off, y, cz), bevel=0.06, bevel_segs=2)
            else:
                wc.add_box(bm, (0.44, 0.24, bag_len * 0.92), (cx, y, cz + off), bevel=0.06, bevel_segs=2)


def _export_asset(fname: str) -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, fname)
    dc.export_glb(out_path)
    tris = sum(sum(max(0, len(p.vertices) - 2) for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"[OUTPOST] {fname}: tris={tris}")
    return tris


def build_gatehouse():
    dc.clear_scene()
    m = get_outpost_mats()
    bm_stone, bm_dark, bm_steel, bm_rust, bm_rivet, bm_haz, bm_red = [bmesh.new() for _ in range(7)]

    for sx in (-1.0, 1.0):
        px = sx * 5.2
        # Stepped masonry bastion
        wc.add_box(bm_dark, (2.6, 0.7, 2.6), (px, 0.35, 0.0), bevel=0.08)
        wc.add_box(bm_stone, (2.2, 4.6, 2.2), (px, 2.9, 0.0), bevel=0.08)
        wc.add_box(bm_dark, (2.4, 0.55, 2.4), (px, 5.45, 0.0), bevel=0.06)
        # Riveted steel armor gussets & vertical bumper rails
        wc.add_box(bm_rivet, (2.32, 1.2, 0.20), (px, 1.6, 1.12), bevel=0.02)
        wc.add_box(bm_rivet, (2.32, 1.2, 0.20), (px, 1.6, -1.12), bevel=0.02)
        wc.add_box(bm_haz, (0.32, 2.6, 0.22), (px - sx * 1.05, 1.6, 1.08), bevel=0.02)
        wc.add_box(bm_haz, (0.32, 2.6, 0.22), (px - sx * 1.05, 1.6, -1.08), bevel=0.02)
        # Red beacon on bastion roof
        wc.add_cyl(bm_steel, 0.16, 0.18, 10, (px, 5.72, 0.0), (px, 6.05, 0.0))
        wc.add_sphere(bm_red, (px, 6.18, 0.0), (0.14, 0.16, 0.14), segs=10, rings=6)

    # Heavy I-beam overhead gantry & diagonal braces
    wc.add_box(bm_steel, (12.8, 0.92, 2.25), (0.0, 5.95, 0.0), bevel=0.05)
    wc.add_box(bm_rust, (10.4, 0.42, 2.38), (0.0, 5.95, 0.0), bevel=0.03)
    wc.add_bolt_row(bm_rivet, [(x, 5.95, 1.22) for x in range(-4, 5, 2)], 0.06, 0.05, (0, 0, 1))
    wc.add_bolt_row(bm_rivet, [(x, 5.95, -1.22) for x in range(-4, 5, 2)], 0.06, 0.05, (0, 0, -1))
    for sx in (-1.0, 1.0):
        wc.add_tube_path(bm_steel, [(sx * 4.1, 4.2, 0.0), (sx * 2.5, 5.7, 0.0)], 0.14, segs=8)
    _barbed_wire(bm_rust, (-6.2, 6.55, 0.7), (6.2, 6.55, 0.7), radius=0.18, coils=22)

    wc.finalize_part("Gate_Stone", bm_stone, m["sandstone"], smooth=False, uv_tile=1.8)
    wc.finalize_part("Gate_Dark", bm_dark, m["sandstone_dark"], smooth=False, uv_tile=1.8)
    wc.finalize_part("Gate_Steel", bm_steel, m["steel"], smooth=False, uv_tile=1.5)
    wc.finalize_part("Gate_Rust", bm_rust, m["rust"], smooth=True, uv_tile=1.2)
    wc.finalize_part("Gate_Rivets", bm_rivet, m["rivets"], smooth=False, uv_tile=1.2)
    wc.finalize_part("Gate_Hazard", bm_haz, m["hazard"], smooth=False, uv_tile=1.0)
    wc.finalize_part("Gate_Beacon", bm_red, m["beacon_red"], smooth=True, uv_tile=0.5)
    _export_asset("outpost_gatehouse.glb")


def build_watchtower():
    dc.clear_scene()
    m = get_outpost_mats()
    bm_dark, bm_steel, bm_rust, bm_wood, bm_canvas, bm_amber = [bmesh.new() for _ in range(6)]

    # 4 corner steel legs + diagonal cross braces
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            wc.add_tube_path(bm_steel, [(sx * 1.65, 0.0, sz * 1.65), (sx * 1.45, 6.3, sz * 1.45)], 0.13, segs=8)
            wc.add_box(bm_dark, (0.55, 0.35, 0.55), (sx * 1.65, 0.175, sz * 1.65), bevel=0.04)
    for y0, y1 in ((0.4, 3.2), (3.2, 6.1)):
        for sx in (-1.0, 1.0):
            wc.add_tube_path(bm_rust, [(sx * 1.6, y0, -1.55), (sx * 1.5, y1, 1.55)], 0.055, segs=6)
            wc.add_tube_path(bm_rust, [(sx * 1.6, y0, 1.55), (sx * 1.5, y1, -1.55)], 0.055, segs=6)
        for sz in (-1.0, 1.0):
            wc.add_tube_path(bm_rust, [(-1.55, y0, sz * 1.6), (1.55, y1, sz * 1.5)], 0.055, segs=6)

    # Central sandstone pier & wooden access ladder
    wc.add_cyl(bm_dark, 0.72, 0.92, 10, (0.0, 0.0, 0.0), (0.0, 6.2, 0.0))
    for sx in (-0.28, 0.28):
        wc.add_tube_path(bm_wood, [(sx, 0.0, -1.78), (sx, 6.5, -1.55)], 0.045, segs=6)
    for r_i in range(15):
        ry = 0.4 + r_i * 0.41
        rz = -1.76 + (ry / 6.5) * 0.22
        wc.add_cyl(bm_wood, 0.025, 0.025, 6, (-0.28, ry, rz), (0.28, ry, rz))

    # Platform + corrugated armored parapet + shade roof
    wc.add_box(bm_wood, (3.9, 0.26, 3.9), (0.0, 6.32, 0.0), bevel=0.04)
    wc.add_box(bm_steel, (4.05, 0.18, 4.05), (0.0, 6.18, 0.0), bevel=0.03)
    for sx in (-1.0, 1.0):
        wc.add_box(bm_rust, (0.14, 1.05, 3.85), (sx * 1.92, 6.95, 0.0), bevel=0.02)
        wc.add_tube_path(bm_steel, [(sx * 1.88, 6.45, -1.88), (sx * 1.88, 9.1, -1.88)], 0.07, segs=6)
        wc.add_tube_path(bm_steel, [(sx * 1.88, 6.45, 1.88), (sx * 1.88, 9.4, 1.88)], 0.07, segs=6)
    wc.add_box(bm_rust, (4.3, 0.10, 4.4), (0.0, 9.25, 0.0), rot_deg_g=(6.0, 0.0, 0.0), bevel=0.02)
    _sandbag_row(bm_canvas, (0.0, 6.45, 1.72), 3.4, rows=2, axis_x=True)
    _sandbag_row(bm_canvas, (0.0, 6.45, -1.72), 3.4, rows=2, axis_x=True)

    # Searchlight housing
    wc.add_cyl(bm_steel, 0.22, 0.18, 12, (0.0, 7.6, 1.75), (0.0, 7.5, 2.15))
    wc.add_sphere(bm_amber, (0.0, 7.50, 2.16), (0.17, 0.17, 0.06), segs=10, rings=6)

    wc.finalize_part("Tower_Stone", bm_dark, m["sandstone_dark"], smooth=False, uv_tile=1.6)
    wc.finalize_part("Tower_Steel", bm_steel, m["steel"], smooth=False, uv_tile=1.4)
    wc.finalize_part("Tower_Rust", bm_rust, m["rust"], smooth=False, uv_tile=1.4)
    wc.finalize_part("Tower_Wood", bm_wood, m["wood"], smooth=False, uv_tile=1.2)
    wc.finalize_part("Tower_Sandbags", bm_canvas, m["canvas"], smooth=True, uv_tile=0.8)
    wc.finalize_part("Tower_Lamp", bm_amber, m["amber_glow"], smooth=True, uv_tile=0.5)
    _export_asset("outpost_watchtower.glb")


def build_wall_segment():
    """10m fortified perimeter wall along Z (-5..+5) centered at 0."""
    dc.clear_scene()
    m = get_outpost_mats()
    bm_stone, bm_dark, bm_steel, bm_rust, bm_canvas = [bmesh.new() for _ in range(5)]

    wc.add_box(bm_dark, (1.85, 0.65, 10.0), (0.0, 0.325, 0.0), bevel=0.08)
    wc.add_box(bm_stone, (1.35, 3.10, 10.0), (0.0, 2.20, 0.0), bevel=0.08)
    # Buttresses every 3.3m
    for bz in (-3.3, 0.0, 3.3):
        wc.add_box(bm_dark, (2.15, 3.35, 0.68), (0.0, 1.68, bz), bevel=0.06)
        wc.add_tube_path(bm_steel, [(0.55, 3.7, bz), (0.95, 4.45, bz)], 0.05, segs=6)
        wc.add_tube_path(bm_steel, [(-0.55, 3.7, bz), (-0.95, 4.45, bz)], 0.05, segs=6)
    # Scrap sheet patches
    wc.add_box(bm_rust, (0.12, 1.45, 2.4), (0.72, 2.4, -1.6), rot_deg_g=(4.0, 0.0, 0.0), bevel=0.02)
    wc.add_box(bm_rust, (0.12, 1.35, 2.1), (-0.72, 2.1, 1.8), rot_deg_g=(-3.0, 0.0, 0.0), bevel=0.02)
    _sandbag_row(bm_canvas, (0.0, 3.75, 0.0), 9.4, rows=2, axis_x=False)
    _barbed_wire(bm_rust, (0.0, 4.35, -4.9), (0.0, 4.35, 4.9), radius=0.22, coils=18)

    wc.finalize_part("Wall_Stone", bm_stone, m["sandstone"], smooth=False, uv_tile=1.8)
    wc.finalize_part("Wall_Dark", bm_dark, m["sandstone_dark"], smooth=False, uv_tile=1.8)
    wc.finalize_part("Wall_Steel", bm_steel, m["steel"], smooth=False, uv_tile=1.4)
    wc.finalize_part("Wall_Rust", bm_rust, m["rust"], smooth=True, uv_tile=1.2)
    wc.finalize_part("Wall_Sandbags", bm_canvas, m["canvas"], smooth=True, uv_tile=0.8)
    _export_asset("outpost_wall_segment.glb")


def build_bazaar_tent():
    dc.clear_scene()
    m = get_outpost_mats()
    bm_wood, bm_walnut, bm_canvas, bm_rug, bm_brass, bm_amber, bm_rust = [bmesh.new() for _ in range(7)]

    # 6 lashed timber posts
    for px in (-2.4, 2.4):
        for pz in (-2.8, 0.0, 2.8):
            wc.add_cyl(bm_wood, 0.12, 0.14, 8, (px, 0.0, pz), (px, 3.45, pz))
    wc.add_cyl(bm_wood, 0.09, 0.09, 8, (-2.5, 3.4, -2.8), (2.5, 3.4, -2.8))
    wc.add_cyl(bm_wood, 0.09, 0.09, 8, (-2.5, 3.4, 2.8), (2.5, 3.4, 2.8))
    wc.add_cyl(bm_wood, 0.11, 0.11, 8, (0.0, 4.15, -3.0), (0.0, 4.15, 3.0))

    # Pitched canopy + scalloped side valances + Persian rugs
    wc.add_box(bm_rug, (2.95, 0.08, 6.2), (-1.32, 3.76, 0.0), rot_deg_g=(0.0, 0.0, 16.0), bevel=0.02)
    wc.add_box(bm_canvas, (2.95, 0.08, 6.2), (1.32, 3.76, 0.0), rot_deg_g=(0.0, 0.0, -16.0), bevel=0.02)
    wc.add_box(bm_rug, (0.05, 2.2, 5.2), (-2.34, 2.1, 0.0), bevel=0.01)
    _sandbag_row(bm_canvas, (-2.36, 0.0, 0.0), 5.2, rows=4, axis_x=False)

    # Market counter + shelving + crates + spice sacks + brass lantern
    wc.add_box(bm_walnut, (3.9, 0.92, 0.98), (0.0, 0.46, 1.4), bevel=0.03)
    wc.add_box(bm_rug, (4.05, 0.07, 1.08), (0.0, 0.95, 1.4), bevel=0.02)
    wc.add_box(bm_wood, (0.65, 0.55, 0.65), (-1.5, 0.275, -1.6), bevel=0.03)
    wc.add_box(bm_wood, (0.55, 0.45, 0.55), (-1.4, 0.78, -1.6), rot_deg_g=(0.0, 18.0, 0.0), bevel=0.03)
    wc.add_sphere(bm_canvas, (1.5, 0.28, -1.5), (0.34, 0.30, 0.34), segs=10, rings=6)
    wc.add_sphere(bm_canvas, (1.0, 0.24, -1.7), (0.28, 0.26, 0.28), segs=10, rings=6)
    wc.add_cyl(bm_brass, 0.16, 0.22, 10, (0.0, 2.65, 1.25), (0.0, 2.95, 1.25))
    wc.add_sphere(bm_amber, (0.0, 2.62, 1.25), (0.11, 0.14, 0.11), segs=10, rings=6)
    wc.add_cyl(bm_brass, 0.11, 0.14, 10, (1.45, 0.98, 1.4), (1.45, 1.34, 1.4))

    wc.finalize_part("Tent_Wood", bm_wood, m["wood"], smooth=False, uv_tile=1.2)
    wc.finalize_part("Tent_Counter", bm_walnut, m["walnut"], smooth=False, uv_tile=1.0)
    wc.finalize_part("Tent_Canvas", bm_canvas, m["canvas"], smooth=True, uv_tile=1.2)
    wc.finalize_part("Tent_Rugs", bm_rug, m["rug_red"], smooth=True, uv_tile=1.0)
    wc.finalize_part("Tent_Brass", bm_brass, m["brass"], smooth=True, uv_tile=0.6)
    wc.finalize_part("Tent_Lantern", bm_amber, m["amber_glow"], smooth=True, uv_tile=0.4)
    _export_asset("outpost_bazaar_tent.glb")


def build_workshop():
    dc.clear_scene()
    m = get_outpost_mats()
    bm_steel, bm_rust, bm_rivet, bm_wood, bm_haz, bm_camo = [bmesh.new() for _ in range(6)]

    # 4 steel I-beam columns + trusses + corrugated pitched roof + rear wall
    for sx in (-2.4, 2.4):
        for sz in (-2.8, 2.8):
            wc.add_box(bm_steel, (0.30, 3.85, 0.30), (sx, 1.925, sz), bevel=0.03)
            wc.add_box(bm_rust, (0.48, 0.20, 0.48), (sx, 0.10, sz), bevel=0.02)
    wc.add_box(bm_steel, (5.2, 0.26, 0.24), (0.0, 3.82, -2.8), bevel=0.02)
    wc.add_box(bm_steel, (5.2, 0.26, 0.24), (0.0, 3.82, 2.8), bevel=0.02)
    wc.add_box(bm_rust, (5.5, 0.12, 6.2), (0.0, 4.02, 0.0), rot_deg_g=(10.0, 0.0, 0.0), bevel=0.02)
    wc.add_box(bm_rivet, (0.18, 3.65, 5.65), (2.42, 1.825, 0.0), bevel=0.02)

    # Heavy workbench with vise & tool pegboard
    wc.add_box(bm_steel, (3.6, 0.90, 1.10), (0.0, 0.45, 1.5), bevel=0.03)
    wc.add_box(bm_wood, (3.5, 0.08, 1.04), (0.0, 0.92, 1.5), bevel=0.02)
    wc.add_box(bm_rust, (0.28, 0.22, 0.32), (-1.2, 1.04, 1.85), bevel=0.02)
    wc.add_box(bm_wood, (0.10, 1.75, 2.65), (2.26, 2.05, 0.0), bevel=0.02)

    # Anvil on oak stump
    wc.add_cyl(bm_wood, 0.34, 0.36, 10, (-1.2, 0.0, 0.2), (-1.2, 0.54, 0.2))
    wc.add_box(bm_steel, (0.64, 0.28, 0.32), (-1.2, 0.68, 0.2), bevel=0.03)
    wc.add_cyl(bm_steel, 0.12, 0.03, 8, (-1.52, 0.72, 0.2), (-1.78, 0.74, 0.2))

    # Diesel generator + exhaust + coiled power cable + welding tanks
    wc.add_box(bm_camo, (1.42, 1.08, 1.08), (1.55, 0.54, -1.8), bevel=0.04)
    wc.add_box(bm_haz, (1.46, 0.16, 1.10), (1.55, 0.22, -1.8), bevel=0.02)
    wc.add_cyl(bm_rust, 0.08, 0.08, 10, (1.92, 1.05, -2.0), (1.92, 2.35, -2.0))
    wc.add_cyl(bm_haz, 0.16, 0.16, 12, (-1.9, 0.0, -0.4), (-1.9, 1.35, -0.4))
    wc.add_cyl(bm_steel, 0.16, 0.16, 12, (-1.5, 0.0, -0.4), (-1.5, 1.35, -0.4))
    wc.add_tube_path(bm_steel, [(0.9, 0.06, -1.6), (0.3, 0.05, -0.8), (0.5, 0.05, 0.4), (0.2, 0.05, 1.1)], 0.032, segs=6)

    wc.finalize_part("Shop_Steel", bm_steel, m["steel"], smooth=False, uv_tile=1.4)
    wc.finalize_part("Shop_Rust", bm_rust, m["rust"], smooth=True, uv_tile=1.3)
    wc.finalize_part("Shop_Rivets", bm_rivet, m["rivets"], smooth=False, uv_tile=1.3)
    wc.finalize_part("Shop_Wood", bm_wood, m["wood"], smooth=False, uv_tile=1.0)
    wc.finalize_part("Shop_Hazard", bm_haz, m["hazard"], smooth=False, uv_tile=0.8)
    wc.finalize_part("Shop_Gen", bm_camo, m["camo_green"], smooth=False, uv_tile=1.0)
    _export_asset("outpost_workshop.glb")


def build_water_tower():
    dc.clear_scene()
    m = get_outpost_mats()
    bm_wood, bm_steel, bm_rust, bm_rivet, bm_red = [bmesh.new() for _ in range(5)]

    for wx in (-1.2, 1.2):
        for wz in (-1.2, 1.2):
            wc.add_tube_path(bm_wood, [(wx * 1.12, 0.0, wz * 1.12), (wx, 3.65, wz)], 0.13, segs=8)
    wc.add_tube_path(bm_wood, [(-1.25, 0.3, -1.25), (1.2, 3.4, -1.2)], 0.06, segs=6)
    wc.add_tube_path(bm_wood, [(1.25, 0.3, 1.25), (-1.2, 3.4, 1.2)], 0.06, segs=6)
    wc.add_box(bm_wood, (3.1, 0.25, 3.1), (0.0, 3.65, 0.0), bevel=0.03)

    # Riveted horizontal water cistern + straps + cradle
    wc.add_cyl(bm_rivet, 0.88, 0.88, 18, (-1.35, 4.65, 0.0), (1.35, 4.65, 0.0))
    for rx in (-0.85, 0.0, 0.85):
        wc.add_cyl(bm_rust, 0.93, 0.93, 18, (rx - 0.06, 4.65, 0.0), (rx + 0.06, 4.65, 0.0))
    # Feed pipe + red wheel valve + wooden trough
    wc.add_cyl(bm_steel, 0.065, 0.065, 10, (1.15, 0.0, 0.0), (1.15, 3.9, 0.0))
    wc.add_cyl(bm_red, 0.18, 0.18, 12, (1.26, 1.25, 0.0), (1.32, 1.25, 0.0))
    wc.add_box(bm_wood, (1.6, 0.45, 0.72), (1.55, 0.225, 0.9), bevel=0.03)

    wc.finalize_part("Water_Wood", bm_wood, m["wood"], smooth=False, uv_tile=1.2)
    wc.finalize_part("Water_Steel", bm_steel, m["steel"], smooth=False, uv_tile=1.0)
    wc.finalize_part("Water_Rust", bm_rust, m["rust"], smooth=True, uv_tile=1.0)
    wc.finalize_part("Water_Tank", bm_rivet, m["rivets"], smooth=True, uv_tile=1.4)
    wc.finalize_part("Water_Valve", bm_red, m["rug_red"], smooth=True, uv_tile=0.5)
    _export_asset("outpost_water_tower.glb")


def build_command_post():
    dc.clear_scene()
    m = get_outpost_mats()
    bm_conc, bm_canvas, bm_steel, bm_camo, bm_wood, bm_cyan, bm_red, bm_rust = [bmesh.new() for _ in range(8)]

    wc.add_box(bm_conc, (5.3, 0.24, 5.9), (0.0, 0.12, 0.0), bevel=0.04)
    _sandbag_row(bm_canvas, (0.0, 0.24, 2.65), 4.9, rows=3, axis_x=True)
    _sandbag_row(bm_canvas, (-2.42, 0.24, 0.0), 5.1, rows=3, axis_x=False)
    for cx in (-2.4, 2.4):
        for cz in (-2.6, 2.6):
            wc.add_box(bm_steel, (0.18, 2.8, 0.18), (cx, 1.4, cz), bevel=0.02)
    wc.add_box(bm_camo, (5.7, 0.10, 6.1), (0.0, 2.84, 0.0), bevel=0.02)

    # 7.5m Radio mast + parabolic dish + HDR beacon
    mx, mz = 2.2, -2.4
    wc.add_cyl(bm_steel, 0.24, 0.14, 10, (mx, 0.0, mz), (mx, 7.6, mz))
    wc.add_box(bm_steel, (1.9, 0.08, 0.08), (mx, 5.5, mz))
    wc.add_box(bm_steel, (1.2, 0.08, 0.08), (mx, 6.8, mz))
    wc.add_cyl(bm_rust, 0.68, 0.24, 14, (mx - 0.55, 5.8, mz), (mx - 0.30, 5.9, mz))
    wc.add_sphere(bm_red, (mx, 7.7, mz), (0.16, 0.18, 0.16), segs=10, rings=6)

    # Tactical map table + radio console
    wc.add_box(bm_wood, (2.4, 0.85, 1.6), (0.0, 0.24 + 0.425, 0.6), bevel=0.03)
    wc.add_box(bm_canvas, (1.8, 0.02, 1.2), (0.0, 0.24 + 0.86, 0.6), bevel=0.005)
    wc.add_box(bm_camo, (0.68, 0.36, 0.46), (-0.7, 0.24 + 1.05, 0.6), bevel=0.02)
    wc.add_box(bm_cyan, (0.28, 0.14, 0.04), (-0.7, 0.24 + 1.09, 0.84))

    wc.finalize_part("Cmd_Concrete", bm_conc, m["concrete"], smooth=False, uv_tile=1.8)
    wc.finalize_part("Cmd_Sandbags", bm_canvas, m["canvas"], smooth=True, uv_tile=0.8)
    wc.finalize_part("Cmd_Steel", bm_steel, m["steel"], smooth=False, uv_tile=1.2)
    wc.finalize_part("Cmd_Camo", bm_camo, m["camo_green"], smooth=False, uv_tile=1.2)
    wc.finalize_part("Cmd_Wood", bm_wood, m["wood"], smooth=False, uv_tile=1.0)
    wc.finalize_part("Cmd_Screen", bm_cyan, m["cyan_screen"], smooth=False, uv_tile=0.4)
    wc.finalize_part("Cmd_Beacon", bm_red, m["beacon_red"], smooth=True, uv_tile=0.4)
    wc.finalize_part("Cmd_Dish", bm_rust, m["rust"], smooth=True, uv_tile=1.0)
    _export_asset("outpost_command_post.glb")


def build_campfire_pit():
    dc.clear_scene()
    m = get_outpost_mats()
    bm_stone, bm_wood, bm_steel, bm_ember = [bmesh.new() for _ in range(4)]

    for i in range(12):
        ang = i * math.tau / 12.0
        wc.add_box(bm_stone, (0.42, 0.28, 0.38), (math.cos(ang) * 1.02, 0.14, math.sin(ang) * 1.02), rot_deg_g=(0.0, math.degrees(ang), 0.0), bevel=0.06)
    wc.add_cyl(bm_ember, 0.72, 0.78, 12, (0.0, 0.0, 0.0), (0.0, 0.12, 0.0))
    for ang_d in (15.0, 75.0, 140.0):
        a = math.radians(ang_d)
        wc.add_cyl(bm_wood, 0.07, 0.08, 8, (-math.cos(a) * 0.65, 0.12, -math.sin(a) * 0.65), (math.cos(a) * 0.65, 0.22, math.sin(a) * 0.65))
    # Forged tripod + hanging stew cauldron
    for p in ((-0.58, 0.0, -0.35), (0.58, 0.0, -0.35), (0.0, 0.0, 0.65)):
        wc.add_tube_path(bm_steel, [p, (0.0, 1.48, 0.0)], 0.032, segs=6)
    wc.add_cyl(bm_steel, 0.014, 0.014, 6, (0.0, 0.92, 0.0), (0.0, 1.46, 0.0))
    wc.add_cyl(bm_steel, 0.26, 0.32, 12, (0.0, 0.56, 0.0), (0.0, 0.94, 0.0))
    # Benches
    wc.add_box(bm_wood, (2.4, 0.44, 0.62), (0.0, 0.22, 2.0), bevel=0.03)
    wc.add_box(bm_wood, (2.4, 0.44, 0.62), (0.0, 0.22, -2.0), bevel=0.03)

    wc.finalize_part("Camp_Stone", bm_stone, m["sandstone_dark"], smooth=False, uv_tile=1.0)
    wc.finalize_part("Camp_Wood", bm_wood, m["wood"], smooth=False, uv_tile=1.0)
    wc.finalize_part("Camp_Steel", bm_steel, m["steel"], smooth=True, uv_tile=0.8)
    wc.finalize_part("Camp_Ember", bm_ember, m["amber_glow"], smooth=True, uv_tile=0.6)
    _export_asset("outpost_campfire_pit.glb")


def render_overview():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for fname, loc in [
        ("outpost_gatehouse.glb", (0.0, 0.0, 0.0)),
        ("outpost_watchtower.glb", (11.0, 0.0, 0.0)),
        ("outpost_bazaar_tent.glb", (-11.0, 0.0, 0.0)),
        ("outpost_workshop.glb", (-11.0, 10.0, 0.0)),
        ("outpost_command_post.glb", (11.0, 10.0, 0.0)),
        ("outpost_water_tower.glb", (0.0, 11.0, 0.0)),
        ("outpost_campfire_pit.glb", (0.0, 5.5, 0.0)),
    ]:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fname))
        for o in bpy.data.objects:
            if o not in before and o.parent is None:
                o.location += Vector(loc)

    bpy.ops.object.light_add(type="SUN", location=(12.0, -16.0, 22.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(48.0), 0.0, math.radians(30.0))

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.render.resolution_x = 960
    scene.render.resolution_y = 600
    world = bpy.data.worlds.new("OutpostW")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.38, 0.31, 0.23, 1.0)

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    scene.camera = cam
    cam.location = Vector((0.0, -24.0, 15.0))
    cam.rotation_euler = (Vector((0.0, 4.0, 2.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(ART_DIR, "verify_outpost_kit.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    build_gatehouse()
    build_watchtower()
    build_wall_segment()
    build_bazaar_tent()
    build_workshop()
    build_water_tower()
    build_command_post()
    build_campfire_pit()
    render_overview()
    print("OUTPOST_KIT_BUILT_OK")
