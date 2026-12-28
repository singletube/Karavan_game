# -*- coding: utf-8 -*-
"""
High-Poly Industrial & Toxic Barrel Generator:
  1. models/props/barrel_toxic.glb
  2. models/props/barrel_rusty.glb
  3. models/props/barrel_explosive.glb
Uses real CC0 Poly Haven PBR maps (green_metal_rust, rusty_metal_04, rusty_painted_metal, metal_plate_02).
"""

import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import dungeon_common as dc

OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\props"
PBR_CC0_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\pbr_cc0"


def make_cc0_mat(name: str, slug: str, tint=(1.0, 1.0, 1.0), metallic: float = 0.55, rough_mult: float = 1.0, emission=None, emission_strength: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"

    diff_p = os.path.join(PBR_CC0_DIR, f"{slug}_diff.png")
    nor_p = os.path.join(PBR_CC0_DIR, f"{slug}_nor_gl.png")
    rough_p = os.path.join(PBR_CC0_DIR, f"{slug}_rough.png")

    if os.path.exists(diff_p):
        img = bpy.data.images.load(diff_p, check_existing=True)
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        src_col = tex.outputs["Color"]
        if tint != (1.0, 1.0, 1.0):
            mix_t = nt.nodes.new("ShaderNodeMix")
            mix_t.data_type = 'RGBA'
            mix_t.blend_type = 'MULTIPLY'
            mix_t.inputs["Factor"].default_value = 1.0
            mix_t.inputs["B"].default_value = (*tint[:3], 1.0)
            nt.links.new(src_col, mix_t.inputs["A"])
            src_col = mix_t.outputs["Result"]
        mix_v = nt.nodes.new("ShaderNodeMix")
        mix_v.data_type = 'RGBA'
        mix_v.blend_type = 'MULTIPLY'
        mix_v.inputs["Factor"].default_value = 1.0
        nt.links.new(src_col, mix_v.inputs["A"])
        nt.links.new(vcol.outputs["Color"], mix_v.inputs["B"])
        nt.links.new(mix_v.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint[:3], 1.0)

    if os.path.exists(rough_p):
        r_img = bpy.data.images.load(rough_p, check_existing=True)
        r_img.colorspace_settings.name = 'Non-Color'
        r_tex = nt.nodes.new("ShaderNodeTexImage")
        r_tex.image = r_img
        m_node = nt.nodes.new("ShaderNodeMath")
        m_node.operation = 'MULTIPLY'
        m_node.use_clamp = True
        m_node.inputs[1].default_value = rough_mult
        nt.links.new(r_tex.outputs["Color"], m_node.inputs[0])
        nt.links.new(m_node.outputs["Value"], bsdf.inputs["Roughness"])

    if os.path.exists(nor_p):
        n_img = bpy.data.images.load(nor_p, check_existing=True)
        n_img.colorspace_settings.name = 'Non-Color'
        n_tex = nt.nodes.new("ShaderNodeTexImage")
        n_tex.image = n_img
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 1.15
        nt.links.new(n_tex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission[:3], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
        bsdf.inputs["Roughness"].default_value = 0.12

    return mat


def build_drum_shell(bm: bmesh.types.BMesh, dent_strength: float = 0.035, seed: int = 1) -> None:
    """Build a 32-segment ribbed 200L steel drum with chimes, recessed lid, and organic dents."""
    rng = random.Random(seed)
    segs = 32
    r_base = 0.305
    # Profile (y_godot, radius)
    profile = [
        (0.00, r_base * 0.94),
        (0.02, r_base + 0.016),  # bottom chime
        (0.04, r_base),
        (0.28, r_base),
        (0.30, r_base + 0.019),  # lower rolling rib
        (0.32, r_base),
        (0.58, r_base),
        (0.60, r_base + 0.019),  # upper rolling rib
        (0.62, r_base),
        (0.88, r_base),
        (0.91, r_base + 0.017),  # top chime
        (0.93, r_base + 0.014),
        (0.93, r_base - 0.012),  # inner chime lip
        (0.895, r_base - 0.016), # recessed top lid
    ]

    dent_ang = rng.uniform(0.0, math.tau)
    dent_y = rng.uniform(0.35, 0.72)

    rings = []
    for py, pr in profile:
        ring = []
        for s in range(segs):
            ang = float(s) / float(segs) * math.tau
            r = pr
            if 0.06 < py < 0.86 and dent_strength > 0.0:
                da = abs((ang - dent_ang + math.pi) % math.tau - math.pi)
                dy = abs(py - dent_y)
                dent = math.exp(-(da * da) * 3.5 - (dy * dy) * 18.0)
                r -= dent_strength * dent
            ring.append(bm.verts.new(dc.g2b(math.cos(ang) * r, py, math.sin(ang) * r)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))

    # Bottom cap & top recessed lid cap
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def add_bung_caps_and_clamp(bm_hw: bmesh.types.BMesh, is_clamped: bool = True) -> None:
    """Add 2-inch and 3/4-inch threaded bung plugs + optional bolted lid clamp ring."""
    for bx, bz, rad in ((0.14, 0.02, 0.036), (-0.13, -0.07, 0.022)):
        bmesh.ops.create_cone(
            bm_hw,
            cap_ends=True,
            cap_tris=False,
            segments=10,
            radius1=rad,
            radius2=rad * 0.92,
            depth=0.032,
            matrix=Matrix.Translation(dc.g2b(bx, 0.905, bz)),
        )
    if is_clamped:
        # Bolted rim clamp lug
        sub = bmesh.new()
        bmesh.ops.create_cube(sub, size=1.0)
        bmesh.ops.scale(sub, vec=(0.05, 0.05, 0.045), verts=sub.verts)
        bmesh.ops.translate(sub, verts=sub.verts, vec=dc.g2b(0.325, 0.915, 0.0))
        tmp = bpy.data.meshes.new("_cl")
        sub.to_mesh(tmp)
        sub.free()
        bm_hw.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)


def finalize_obj(name: str, bm: bmesh.types.BMesh, mat, uv_tile: float = 0.85, base_tint=(0.88, 0.86, 0.84), scorch=None):
    obj = dc._finalize_bmesh_obj(
        name,
        bm,
        (0.0, 0.0, 0.0),
        (0.0, 0.0, 0.0),
        mat,
        uv_tile=uv_tile,
        weathering={"base_tint": base_tint, "scorch_spots": scorch, "ground_ao": True},
    )
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_toxic_barrel() -> str:
    dc.clear_scene()
    mat_body = make_cc0_mat("ToxicDrum_Green", "green_metal_rust", tint=(0.76, 0.82, 0.68), metallic=0.52, rough_mult=0.95)
    mat_hw = make_cc0_mat("ToxicDrum_Hardware", "metal_plate_02", tint=(0.55, 0.55, 0.58), metallic=0.85, rough_mult=0.80)
    mat_sludge = make_cc0_mat("ToxicDrum_Sludge", "rusty_metal_04", tint=(0.18, 1.0, 0.28), metallic=0.05, rough_mult=0.25, emission=(0.18, 1.0, 0.30), emission_strength=2.6)

    bm_body = bmesh.new()
    build_drum_shell(bm_body, dent_strength=0.045, seed=7)
    finalize_obj("Barrel_Toxic_Body", bm_body, mat_body, uv_tile=0.9, base_tint=(0.84, 0.86, 0.80), scorch=[(0.25, 0.55, 0.0, 0.28)])

    bm_hw = bmesh.new()
    add_bung_caps_and_clamp(bm_hw, is_clamped=True)
    finalize_obj("Barrel_Toxic_Hardware", bm_hw, mat_hw, uv_tile=0.5, base_tint=(0.78, 0.78, 0.78))

    # Viscous glowing green acid leak streams + skirted puddle (extends -0.18m below Y=0 so it never floats on slopes)
    bm_slime = bmesh.new()
    # Side breach rim
    bmesh.ops.create_icosphere(bm_slime, subdivisions=2, radius=0.065, matrix=Matrix.Translation(dc.g2b(0.295, 0.54, 0.05)) @ Matrix.Scale(0.45, 4, (1, 0, 0)))
    # Dripping slime streams down the barrel wall
    for z_off, r_str in ((0.03, 0.026), (0.075, 0.018), (-0.015, 0.015)):
        pts = [(0.302, 0.54, z_off), (0.312, 0.36, z_off + 0.01), (0.316, 0.16, z_off - 0.01), (0.335, 0.02, z_off)]
        for pi in range(len(pts) - 1):
            p0 = dc.g2b(*pts[pi])
            p1 = dc.g2b(*pts[pi + 1])
            dv = p1 - p0
            mid = (p0 + p1) * 0.5
            m = Matrix.Translation(mid) @ dv.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
            bmesh.ops.create_cone(bm_slime, cap_ends=True, cap_tris=False, segments=8, radius1=r_str, radius2=r_str * 1.15, depth=dv.length + 0.02, matrix=m)

    # Organic uneven toxic puddle around base with -0.18m ground-hugging skirt
    puddle_segs = 20
    top_ring = []
    bot_ring = []
    px, pz = 0.24, 0.08
    for s in range(puddle_segs):
        ang = float(s) / float(puddle_segs) * math.tau
        rad = 0.44 + 0.09 * math.sin(ang * 3.0 + 0.7) + 0.05 * math.cos(ang * 5.0)
        vx = px + math.cos(ang) * rad
        vz = pz + math.sin(ang) * rad
        top_ring.append(bm_slime.verts.new(dc.g2b(vx, 0.022, vz)))
        bot_ring.append(bm_slime.verts.new(dc.g2b(vx, -0.18, vz)))
    for s in range(puddle_segs):
        sn = (s + 1) % puddle_segs
        bm_slime.faces.new((bot_ring[s], bot_ring[sn], top_ring[sn], top_ring[s]))
    bm_slime.faces.new(top_ring)

    finalize_obj("Barrel_Toxic_Slime", bm_slime, mat_sludge, uv_tile=0.7, base_tint=(0.95, 1.0, 0.95))

    out_path = os.path.join(OUT_DIR, "barrel_toxic.glb")
    dc.export_glb(out_path)
    return out_path


def build_rusty_barrel() -> str:
    dc.clear_scene()
    mat_body = make_cc0_mat("RustyDrum_Body", "rusty_metal_04", tint=(0.86, 0.78, 0.72), metallic=0.62, rough_mult=1.0)
    mat_hw = make_cc0_mat("RustyDrum_Hardware", "metal_plate_02", tint=(0.55, 0.52, 0.50), metallic=0.82, rough_mult=0.85)

    bm_body = bmesh.new()
    build_drum_shell(bm_body, dent_strength=0.032, seed=19)
    finalize_obj("Barrel_Rusty_Body", bm_body, mat_body, uv_tile=0.9, base_tint=(0.82, 0.78, 0.74))

    bm_hw = bmesh.new()
    add_bung_caps_and_clamp(bm_hw, is_clamped=True)
    finalize_obj("Barrel_Rusty_Hardware", bm_hw, mat_hw, uv_tile=0.5, base_tint=(0.75, 0.72, 0.70))

    out_path = os.path.join(OUT_DIR, "barrel_rusty.glb")
    dc.export_glb(out_path)
    return out_path


def build_explosive_barrel() -> str:
    dc.clear_scene()
    mat_body = make_cc0_mat("ExplosiveDrum_Body", "rusty_painted_metal", tint=(0.92, 0.34, 0.24), metallic=0.48, rough_mult=0.92)
    mat_hw = make_cc0_mat("ExplosiveDrum_Hardware", "metal_plate_02", tint=(0.50, 0.50, 0.52), metallic=0.88, rough_mult=0.80)

    bm_body = bmesh.new()
    build_drum_shell(bm_body, dent_strength=0.022, seed=31)
    finalize_obj("Barrel_Explosive_Body", bm_body, mat_body, uv_tile=0.9, base_tint=(0.88, 0.84, 0.80))

    bm_hw = bmesh.new()
    add_bung_caps_and_clamp(bm_hw, is_clamped=False)
    finalize_obj("Barrel_Explosive_Hardware", bm_hw, mat_hw, uv_tile=0.5, base_tint=(0.78, 0.78, 0.78))

    out_path = os.path.join(OUT_DIR, "barrel_explosive.glb")
    dc.export_glb(out_path)
    return out_path


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    build_toxic_barrel()
    build_rusty_barrel()
    build_explosive_barrel()
    print("ALL_3_BARRELS_BUILT_OK")


if __name__ == "__main__":
    main()
