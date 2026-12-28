# -*- coding: utf-8 -*-
"""
High-Poly Sculpted & Articulated Desert Pack Donkey Generator:
Exports: models/caravan/donkey.glb
Articulated objects (pivots in Godot local space, facing -Z, hooves at Y=0):
  - DonkeyBody (torso, neck, mane, saddle blanket, pack saddle, pannier bags, bedroll, harness, chest lantern)
  - DonkeyHead (pivot (0, 1.46, -0.82))
  - DonkeyEar_L (pivot (-0.12, 1.62, -0.78))
  - DonkeyEar_R (pivot (0.12, 1.62, -0.78))
  - DonkeyLeg_FL (pivot (-0.22, 0.84, -0.44))
  - DonkeyLeg_FR (pivot (0.22, 0.84, -0.44))
  - DonkeyLeg_BL (pivot (-0.22, 0.86, 0.44))
  - DonkeyLeg_BR (pivot (0.22, 0.86, 0.44))
  - DonkeyTail (pivot (0, 1.06, 0.72))
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import dungeon_common as dc

OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\caravan"
PBR_CC0_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\pbr_cc0"
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"


def _add_tube(bm: bmesh.types.BMesh, pts_g, radii, segs: int = 12, cap: bool = True, xf_inv: Matrix = None):
    pts = [dc.g2b(*p) for p in pts_g]
    if isinstance(radii, (int, float, tuple)):
        rads = [radii] * len(pts)
    else:
        rads = list(radii)
    rings = []
    prev_t = None
    side = Vector((1.0, 0.0, 0.0))
    ref_up = Vector((0.0, 0.0, 1.0))
    for i, pt in enumerate(pts):
        tang = (pts[1] - pts[0]).normalized() if i == 0 else ((pts[-1] - pts[-2]).normalized() if i == len(pts) - 1 else (pts[i + 1] - pts[i - 1]).normalized())
        if tang.length_squared < 1e-8:
            tang = Vector((0.0, 0.0, 1.0))
        if prev_t is None:
            if abs(tang.dot(ref_up)) > 0.92:
                ref_up = Vector((1.0, 0.0, 0.0))
            side = tang.cross(ref_up).normalized()
        else:
            side = (prev_t.rotation_difference(tang) @ side).normalized()
        up_n = side.cross(tang).normalized()
        prev_t = tang
        rx, ry = rads[i] if isinstance(rads[i], tuple) else (rads[i], rads[i])
        ring = []
        for s in range(segs):
            ang = float(s) / float(segs) * math.tau
            p_w = pt + side * (math.cos(ang) * rx) + up_n * (math.sin(ang) * ry)
            if xf_inv is not None:
                p_w = xf_inv @ p_w
            ring.append(bm.verts.new(p_w))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def _finalize_part(name: str, bm: bmesh.types.BMesh, pivot_g, mat, uv_tile: float = 0.8, base_tint=(0.90, 0.88, 0.85)):
    obj = dc._finalize_bmesh_obj(
        name,
        bm,
        pivot_g,
        (0.0, 0.0, 0.0),
        mat,
        uv_tile=uv_tile,
        weathering={"base_tint": base_tint, "ground_ao": False},
    )
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def _make_joined_obj(name: str, pivot_g, parts_bm_mat: list, uv_tile: float = 0.8):
    """Create a multi-material Blender object at pivot_g from [(bm, mat, base_tint), ...]."""
    objs = []
    for idx, (bm, mat, tint) in enumerate(parts_bm_mat):
        sub_obj = _finalize_part(f"_{name}_p{idx}", bm, pivot_g, mat, uv_tile=uv_tile, base_tint=tint)
        objs.append(sub_obj)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = name
    return res


def _make_hardware_mat():
    mat = bpy.data.materials.new("Donkey_Hardware")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.72, 0.56, 0.28, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.88
    bsdf.inputs["Roughness"].default_value = 0.34
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _make_glass_mat():
    mat = bpy.data.materials.new("Donkey_LanternGlass")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.82, 0.42, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.18
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.72, 0.28, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 1.4
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def build_donkey() -> str:
    dc.clear_scene()
    os.makedirs(OUT_DIR, exist_ok=True)

    mat_fur = dc.make_pbr_mat("Donkey_Fur", "donkey_fur.png", tint=(0.74, 0.70, 0.64), roughness=0.88)
    mat_muzzle = dc.make_pbr_mat("Donkey_Muzzle", "donkey_fur.png", tint=(0.92, 0.87, 0.79), roughness=0.86)
    mat_dark = dc.make_pbr_mat("Donkey_Dark", "donkey_fur.png", tint=(0.24, 0.21, 0.19), roughness=0.48)
    mat_leather = dc.make_pbr_mat("Donkey_Leather", "harness_leather.png", tint=(0.68, 0.50, 0.36), roughness=0.56)
    mat_blanket = dc.make_pbr_mat("Donkey_Blanket", "sandbag_burlap.png", tint=(0.68, 0.34, 0.22), roughness=0.92)
    mat_bag = dc.make_pbr_mat("Donkey_Bag", "canopy_canvas.png", tint=(0.72, 0.65, 0.52), roughness=0.90)
    mat_hw = _make_hardware_mat()
    mat_glass = _make_glass_mat()

    # =========================================================================
    # 1. DONKEY BODY + NECK + MANE + PACK SADDLE + HARNESS + CHEST LANTERN
    # =========================================================================
    bm_fur = bmesh.new()
    bm_belly = bmesh.new()
    bm_dark = bmesh.new()
    bm_leather = bmesh.new()
    bm_blanket = bmesh.new()
    bm_bag = bmesh.new()
    bm_hw = bmesh.new()
    bm_glass = bmesh.new()

    # Sculpted barrel torso along Z (-0.70 chest to +0.72 rump)
    torso_spine = [
        (0.0, 0.94, -0.68),  # chest brisket
        (0.0, 0.98, -0.46),  # shoulders / withers
        (0.0, 0.96, -0.14),  # mid-back dip
        (0.0, 0.97,  0.22),  # loin
        (0.0, 0.98,  0.52),  # croup / rump
        (0.0, 0.93,  0.72),  # tail dock
    ]
    torso_radii = [
        (0.22, 0.24),
        (0.29, 0.33),
        (0.32, 0.35),
        (0.31, 0.34),
        (0.29, 0.31),
        (0.18, 0.20),
    ]
    _add_tube(bm_fur, torso_spine, torso_radii, segs=20, cap=True)

    # Lighter underbelly strip
    belly_pts = [(0.0, 0.72, -0.42), (0.0, 0.68, -0.05), (0.0, 0.72, 0.34)]
    _add_tube(bm_belly, belly_pts, [(0.19, 0.08), (0.21, 0.09), (0.17, 0.07)], segs=12, cap=True)

    # Muscular arched neck
    neck_pts = [
        (0.0, 1.04, -0.52),
        (0.0, 1.24, -0.68),
        (0.0, 1.44, -0.80),
        (0.0, 1.50, -0.84),
    ]
    neck_rads = [(0.20, 0.24), (0.17, 0.21), (0.14, 0.17), (0.13, 0.15)]
    _add_tube(bm_fur, neck_pts, neck_rads, segs=16, cap=True)

    # Bristled dark donkey mane along neck crest + dorsal stripe
    for mi in range(9):
        t = float(mi) / 8.0
        mx = 0.0
        my = 1.18 + t * 0.42
        mz = -0.42 - t * 0.36
        bmesh.ops.create_cube(
            bm_dark,
            size=1.0,
            matrix=Matrix.Translation(dc.g2b(mx, my, mz))
            @ dc.rot_g2b(32.0, 0.0, 0.0).to_matrix().to_4x4()
            @ Matrix.Diagonal((0.055, 0.06, 0.13, 1.0)),
        )

    # Draped desert saddle blanket (curved grid hugging the back cleanly)
    nx_b, nz_b = 10, 8
    bl_verts = []
    for iz in range(nz_b + 1):
        bz = -0.34 + (float(iz) / float(nz_b)) * 0.68
        row = []
        for ix in range(nx_b + 1):
            t = -1.0 + 2.0 * (float(ix) / float(nx_b))
            bx = t * 0.36
            by = 1.335 - (t * t) * 0.32
            row.append(bm_blanket.verts.new(dc.g2b(bx, by, bz)))
        bl_verts.append(row)
    for iz in range(nz_b):
        for ix in range(nx_b):
            bm_blanket.faces.new((bl_verts[iz][ix], bl_verts[iz][ix + 1], bl_verts[iz + 1][ix + 1], bl_verts[iz + 1][ix]))
    bmesh.ops.solidify(bm_blanket, geom=bm_blanket.faces[:], thickness=0.024)

    # Pack saddle frame & belly girth strap
    _add_tube(bm_leather, [(-0.33, 0.96, -0.02), (0.0, 0.61, -0.02), (0.33, 0.96, -0.02)], 0.032, segs=8)
    for arch_z in (-0.18, 0.16):
        _add_tube(bm_leather, [(-0.24, 1.22, arch_z), (0.0, 1.38, arch_z), (0.24, 1.22, arch_z)], 0.035, segs=8)

    # Twin weathered pannier saddlebags on flanks
    for sx in (-1.0, 1.0):
        sub_b = bmesh.new()
        bmesh.ops.create_icosphere(sub_b, subdivisions=2, radius=0.5)
        for v in sub_b.verts:
            gx, gy, gz = v.co.x, v.co.z, -v.co.y
            v.co = dc.g2b(sx * 0.37 + gx * 0.16, 1.06 + gy * 0.26, 0.02 + gz * 0.42)
        tmp = bpy.data.meshes.new("_bag")
        sub_b.to_mesh(tmp); sub_b.free()
        bm_bag.from_mesh(tmp); bpy.data.meshes.remove(tmp)
        # Leather bag straps & brass buckles
        for bz in (-0.10, 0.14):
            _add_tube(bm_leather, [(sx * 0.32, 1.22, bz), (sx * 0.45, 1.08, bz), (sx * 0.43, 0.92, bz)], 0.018, segs=6)
            bmesh.ops.create_cube(bm_hw, size=1.0, matrix=Matrix.Translation(dc.g2b(sx * 0.455, 1.02, bz)) @ Matrix.Diagonal((0.02, 0.04, 0.04, 1.0)))

    # Rolled bedroll strapped across saddle top
    _add_tube(bm_bag, [(-0.28, 1.39, 0.22), (0.28, 1.39, 0.22)], 0.095, segs=12)
    # Metal desert canteen hanging flat against right flank
    bmesh.ops.create_cone(bm_hw, cap_ends=True, cap_tris=False, segments=12, radius1=0.085, radius2=0.085, depth=0.055, matrix=Matrix.Translation(dc.g2b(0.36, 0.98, -0.26)) @ Matrix.Rotation(math.radians(90), 4, 'Y'))

    # Breast collar & rear breeching harness + tug straps toward carriage shafts
    _add_tube(bm_leather, [(-0.26, 1.04, -0.50), (0.0, 0.88, -0.74), (0.26, 1.04, -0.50)], 0.028, segs=8)
    _add_tube(bm_leather, [(-0.28, 1.02, 0.48), (0.0, 0.88, 0.72), (0.28, 1.02, 0.48)], 0.025, segs=8)
    for sx in (-0.30, 0.30):
        _add_tube(bm_leather, [(sx * 0.9, 0.98, -0.48), (sx * 1.1, 0.74, 0.0), (sx * 1.25, 0.58, 0.44)], 0.020, segs=6)
        bmesh.ops.create_cone(bm_hw, cap_ends=True, cap_tris=False, segments=10, radius1=0.036, radius2=0.036, depth=0.018, matrix=Matrix.Translation(dc.g2b(sx * 0.88, 0.98, -0.52)))

    # Brass chest lantern at (0, 0.86, -0.78)
    bmesh.ops.create_cone(bm_hw, cap_ends=True, cap_tris=False, segments=12, radius1=0.065, radius2=0.055, depth=0.04, matrix=Matrix.Translation(dc.g2b(0.0, 0.94, -0.78)))
    bmesh.ops.create_cone(bm_hw, cap_ends=True, cap_tris=False, segments=12, radius1=0.068, radius2=0.068, depth=0.04, matrix=Matrix.Translation(dc.g2b(0.0, 0.78, -0.78)))
    bmesh.ops.create_cone(bm_glass, cap_ends=True, cap_tris=False, segments=12, radius1=0.052, radius2=0.052, depth=0.12, matrix=Matrix.Translation(dc.g2b(0.0, 0.86, -0.78)))

    _make_joined_obj(
        "DonkeyBody",
        (0.0, 0.0, 0.0),
        [
            (bm_fur, mat_fur, (0.90, 0.88, 0.85)),
            (bm_belly, mat_muzzle, (0.94, 0.92, 0.88)),
            (bm_dark, mat_dark, (0.85, 0.85, 0.85)),
            (bm_leather, mat_leather, (0.90, 0.86, 0.82)),
            (bm_blanket, mat_blanket, (0.92, 0.86, 0.82)),
            (bm_bag, mat_bag, (0.90, 0.88, 0.84)),
            (bm_hw, mat_hw, (0.95, 0.92, 0.86)),
            (bm_glass, mat_glass, (1.0, 1.0, 1.0)),
        ],
        uv_tile=0.75,
    )

    # =========================================================================
    # 2. DONKEY HEAD (pivot at (0, 1.46, -0.82))
    # =========================================================================
    head_piv = (0.0, 1.46, -0.82)
    bm_h_fur = bmesh.new()
    bm_h_muz = bmesh.new()
    bm_h_dark = bmesh.new()
    bm_h_leath = bmesh.new()
    bm_h_hw = bmesh.new()

    # Head cranium + tapering nose bridge (local to head_piv)
    head_pts = [
        (0.0,  0.04,  0.04),   # poll / cranium back
        (0.0,  0.06, -0.10),   # forehead / eyes
        (0.0, -0.04, -0.26),   # nose bridge
        (0.0, -0.14, -0.40),   # upper muzzle
    ]
    _add_tube(bm_h_fur, head_pts, [(0.13, 0.14), (0.145, 0.155), (0.105, 0.115), (0.09, 0.095)], segs=16, cap=True, xf_inv=Matrix.Translation(-dc.g2b(*head_piv)))
    # Note: _add_tube already took world pts if we pass head_piv-relative pts directly:
    bm_h_fur.clear()
    head_local_pts = [
        (0.0,  0.04,  0.04),
        (0.0,  0.06, -0.10),
        (0.0, -0.04, -0.26),
        (0.0, -0.14, -0.40),
    ]
    _add_tube(bm_h_fur, head_local_pts, [(0.13, 0.14), (0.145, 0.155), (0.105, 0.115), (0.09, 0.095)], segs=16, cap=True)
    # Jaw / cheek jowls
    _add_tube(bm_h_fur, [(0.0, -0.05, 0.00), (0.0, -0.10, -0.18), (0.0, -0.17, -0.34)], [(0.125, 0.10), (0.105, 0.09), (0.075, 0.065)], segs=12)

    # Soft lighter muzzle + chin
    _add_tube(bm_h_muz, [(0.0, -0.12, -0.34), (0.0, -0.17, -0.47)], [(0.095, 0.095), (0.082, 0.078)], segs=14)
    # Nostrils & glossy dark eyes
    for sx in (-1.0, 1.0):
        bmesh.ops.create_icosphere(bm_h_dark, subdivisions=2, radius=0.022, matrix=Matrix.Translation(dc.g2b(sx * 0.048, -0.155, -0.485)))
        bmesh.ops.create_icosphere(bm_h_dark, subdivisions=2, radius=0.032, matrix=Matrix.Translation(dc.g2b(sx * 0.122, 0.07, -0.12)))

    # Leather halter / bridle straps + brass cheek rings
    _add_tube(bm_h_leath, [(-0.11, -0.08, -0.28), (0.0, -0.02, -0.31), (0.11, -0.08, -0.28), (0.0, -0.18, -0.28), (-0.11, -0.08, -0.28)], 0.015, segs=6)
    _add_tube(bm_h_leath, [(-0.13, 0.06, -0.02), (0.0, 0.16, -0.02), (0.13, 0.06, -0.02)], 0.016, segs=6)
    for sx in (-1.0, 1.0):
        _add_tube(bm_h_leath, [(sx * 0.13, 0.05, -0.02), (sx * 0.11, -0.08, -0.28)], 0.014, segs=6)
        bmesh.ops.create_cone(bm_h_hw, cap_ends=True, cap_tris=False, segments=10, radius1=0.026, radius2=0.026, depth=0.014, matrix=Matrix.Translation(dc.g2b(sx * 0.115, -0.08, -0.28)) @ Matrix.Rotation(math.radians(90), 4, 'Y'))

    _make_joined_obj(
        "DonkeyHead",
        head_piv,
        [
            (bm_h_fur, mat_fur, (0.90, 0.88, 0.85)),
            (bm_h_muz, mat_muzzle, (0.94, 0.92, 0.88)),
            (bm_h_dark, mat_dark, (0.85, 0.85, 0.85)),
            (bm_h_leath, mat_leather, (0.90, 0.86, 0.82)),
            (bm_h_hw, mat_hw, (0.95, 0.92, 0.86)),
        ],
        uv_tile=0.5,
    )

    # =========================================================================
    # 3. LONG SCULPTED DONKEY EARS (L & R)
    # =========================================================================
    for side_s, ename, piv in ((-1.0, "DonkeyEar_L", (-0.11, 1.56, -0.78)), (1.0, "DonkeyEar_R", (0.11, 1.56, -0.78))):
        bm_ef = bmesh.new()
        bm_ei = bmesh.new()
        ear_pts = [
            (0.0, 0.0, 0.0),
            (side_s * 0.03, 0.12, -0.02),
            (side_s * 0.06, 0.25, -0.04),
            (side_s * 0.08, 0.36, -0.05),
        ]
        _add_tube(bm_ef, ear_pts, [(0.048, 0.035), (0.054, 0.030), (0.040, 0.022), (0.015, 0.012)], segs=10)
        _add_tube(bm_ei, [(side_s * 0.01, 0.06, -0.025), (side_s * 0.05, 0.22, -0.045)], [(0.026, 0.012), (0.018, 0.010)], segs=8)
        _make_joined_obj(ename, piv, [(bm_ef, mat_fur, (0.90, 0.88, 0.85)), (bm_ei, mat_muzzle, (0.94, 0.92, 0.88))], uv_tile=0.4)

    # =========================================================================
    # 4. 4 ARTICULATED LEGS WITH JOINTS & FLARED HOOVES (touching Y=0)
    # =========================================================================
    leg_specs = [
        ("DonkeyLeg_FL", (-0.22, 0.84, -0.44)),
        ("DonkeyLeg_FR", ( 0.22, 0.84, -0.44)),
        ("DonkeyLeg_BL", (-0.22, 0.86,  0.44)),
        ("DonkeyLeg_BR", ( 0.22, 0.86,  0.44)),
    ]
    for lname, piv in leg_specs:
        is_back = "_B" in lname
        side_in = 0.04 if piv[0] < 0.0 else -0.04
        py = piv[1]
        bm_lf = bmesh.new()
        bm_lh = bmesh.new()
        # Local coordinates relative to pivot (hoof bottom at local -py)
        knee_z = 0.05 if is_back else -0.01
        leg_pts = [
            (side_in,  0.05, 0.0),      # Shoulder/hip cap tucked cleanly into torso
            (0.0, -0.18, 0.01),         # Forearm / gaskin
            (0.0, -0.40, knee_z),       # Knee / hock joint
            (0.0, -0.64, 0.0),          # Cannon bone
            (0.0, -py + 0.09, -0.02),   # Fetlock / pastern
        ]
        leg_rads = [(0.085, 0.105), (0.072, 0.082), (0.060, 0.066), (0.046, 0.050), (0.050, 0.054)]
        _add_tube(bm_lf, leg_pts, leg_rads, segs=12)
        # Flared beveled hoof resting cleanly at local -py (world Y = 0)
        _add_tube(bm_lh, [(0.0, -py + 0.09, -0.02), (0.0, -py + 0.0, -0.03)], [(0.054, 0.058), (0.068, 0.074)], segs=12)
        _make_joined_obj(lname, piv, [(bm_lf, mat_fur, (0.86, 0.84, 0.80)), (bm_lh, mat_dark, (0.85, 0.85, 0.85))], uv_tile=0.5)

    # =========================================================================
    # 5. DONKEY TAIL (pivot at (0, 1.06, 0.72))
    # =========================================================================
    bm_tf = bmesh.new()
    bm_td = bmesh.new()
    _add_tube(bm_tf, [(0.0, 0.0, 0.0), (0.0, -0.22, 0.07), (0.0, -0.42, 0.10)], [0.038, 0.026, 0.020], segs=8)
    _add_tube(bm_td, [(0.0, -0.40, 0.10), (0.0, -0.54, 0.11), (0.0, -0.60, 0.11)], [0.026, 0.058, 0.014], segs=10)
    _make_joined_obj("DonkeyTail", (0.0, 1.06, 0.72), [(bm_tf, mat_fur, (0.88, 0.86, 0.82)), (bm_td, mat_dark, (0.85, 0.85, 0.85))], uv_tile=0.4)

    out_path = os.path.join(OUT_DIR, "donkey.glb")
    dc.export_glb(out_path)
    sz_kb = os.path.getsize(out_path) / 1024.0
    print(f"DONKEY_EXPORTED: {out_path} ({sz_kb:.1f} KB)")
    return out_path


def render_previews() -> None:
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.78, 0.66, 0.50, 1.0)
        bg.inputs[1].default_value = 1.2

    sun_d = bpy.data.lights.new("Sun", type='SUN')
    sun_d.energy = 3.0
    sun = bpy.data.objects.new("Sun", sun_d)
    sun.rotation_euler = (math.radians(42.0), math.radians(15.0), math.radians(32.0))
    scene.collection.objects.link(sun)

    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    # 3/4 Front-Side view (full body + ears + hooves)
    cam.location = dc.g2b(2.55, 1.45, -3.15)
    cam.rotation_euler = (dc.g2b(0.0, 0.92, -0.25) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(ART_DIR, "verify_donkey_front.png")
    bpy.ops.render.render(write_still=True)

    # Pure Side profile (full body + ears + hooves)
    cam.location = dc.g2b(3.75, 1.05, -0.18)
    cam.rotation_euler = (dc.g2b(0.0, 0.92, -0.18) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(ART_DIR, "verify_donkey_side.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    build_donkey()
    render_previews()
