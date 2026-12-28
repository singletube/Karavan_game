# -*- coding: utf-8 -*-
"""
Realistic Sculpted & Skinned Desert Pack Donkey Generator:
Exports: models/caravan/donkey.glb
Features:
  - True donkey anatomy: broad forehead, cheek jowls, blunt velvety muzzle,
    recessed nostrils & lidded eyes, wide cupped leaf-shaped donkey ears,
    equine torso with shoulder cross & dorsal stripe, angled hocks & knees,
    fitted saddle blanket, panniers, bedroll, bridle & chest brass lantern.
  - Skinned Armature (`DonkeyRig`) with smooth joint weights.
  - Realistic 4-beat `Walk` (bending knees/hocks!) and `Idle` NLA animations.
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import dungeon_common as dc

OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\caravan"
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"


def _add_tube(bm: bmesh.types.BMesh, pts_g, radii, segs: int = 16, cap: bool = True):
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
        tang = (
            (pts[1] - pts[0]).normalized()
            if i == 0
            else ((pts[-1] - pts[-2]).normalized() if i == len(pts) - 1 else (pts[i + 1] - pts[i - 1]).normalized())
        )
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
            ring.append(bm.verts.new(p_w))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def _make_obj(name: str, bm: bmesh.types.BMesh, mat, subsurf: int = 0):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    if subsurf > 0:
        mod = obj.modifiers.new("SubSurf", 'SUBSURF')
        mod.levels = subsurf
        mod.render_levels = subsurf
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def _make_matte_fur_mat(name: str, base_rgb: tuple, roughness: float = 0.88):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _make_hardware_mat():
    mat = bpy.data.materials.new("Donkey_Brass")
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
    bsdf.inputs["Emission Strength"].default_value = 1.6
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _build_armature():
    arm_data = bpy.data.armatures.new("DonkeyRigData")
    arm_obj = bpy.data.objects.new("DonkeyRig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')

    eb = arm_data.edit_bones

    def add_bone(bname: str, head_g, tail_g, parent_b=None, connect: bool = False):
        b = eb.new(bname)
        b.head = dc.g2b(*head_g)
        b.tail = dc.g2b(*tail_g)
        if parent_b is not None:
            b.parent = parent_b
            b.use_connect = connect
        return b

    b_body = add_bone("Body", (0.0, 0.96, 0.10), (0.0, 0.98, -0.45))
    b_neck = add_bone("Neck", (0.0, 1.02, -0.46), (0.0, 1.44, -0.78), b_body)
    b_head = add_bone("Head", (0.0, 1.44, -0.78), (0.0, 1.24, -1.16), b_neck, True)
    add_bone("Ear_L", (-0.09, 1.54, -0.76), (-0.21, 1.88, -0.82), b_head)
    add_bone("Ear_R", ( 0.09, 1.54, -0.76), ( 0.21, 1.88, -0.82), b_head)

    b_t0 = add_bone("Tail_0", (0.0, 1.02, 0.68), (0.0, 0.78, 0.76), b_body)
    add_bone("Tail_1", (0.0, 0.78, 0.76), (0.0, 0.48, 0.80), b_t0, True)

    # Front legs: shoulder -> carpal knee (y=0.42) -> fetlock/hoof (y=0.08) -> tip
    for side, sx in (("FL", -0.19), ("FR", 0.19)):
        bu = add_bone(f"Leg_{side}_Upper", (sx, 0.84, -0.42), (sx, 0.42, -0.42), b_body)
        bl = add_bone(f"Leg_{side}_Lower", (sx, 0.42, -0.42), (sx, 0.10, -0.43), bu, True)
        add_bone(f"Leg_{side}_Hoof", (sx, 0.10, -0.43), (sx, 0.0, -0.47), bl, True)

    # Hind legs: hip -> stifle/hock (y=0.44, z=0.52) -> fetlock (y=0.10, z=0.45) -> tip
    for side, sx in (("BL", -0.19), ("BR", 0.19)):
        bu = add_bone(f"Leg_{side}_Upper", (sx, 0.88, 0.42), (sx, 0.44, 0.52), b_body)
        bl = add_bone(f"Leg_{side}_Lower", (sx, 0.44, 0.52), (sx, 0.10, 0.45), bu, True)
        add_bone(f"Leg_{side}_Hoof", (sx, 0.10, 0.45), (sx, 0.0, 0.41), bl, True)

    bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj


def _create_donkey_meshes(mat_fur, mat_muzzle, mat_dark, mat_leather, mat_blanket, mat_bag, mat_hw, mat_glass):
    parts = []

    # 1. Body + Neck + Legs (continuous SubSurf coat mesh)
    bm_coat = bmesh.new()
    # Barrel torso
    _add_tube(
        bm_coat,
        [(0.0, 0.94, -0.60), (0.0, 0.97, -0.42), (0.0, 0.94, -0.12), (0.0, 0.95, 0.22), (0.0, 0.97, 0.48), (0.0, 0.92, 0.68)],
        [(0.20, 0.22), (0.26, 0.30), (0.29, 0.32), (0.28, 0.31), (0.25, 0.28), (0.15, 0.17)],
        segs=20,
    )
    # Neck
    _add_tube(
        bm_coat,
        [(0.0, 1.02, -0.48), (0.0, 1.22, -0.64), (0.0, 1.42, -0.76), (0.0, 1.48, -0.80)],
        [(0.18, 0.22), (0.15, 0.19), (0.12, 0.15), (0.11, 0.13)],
        segs=16,
    )
    # Equine Head: broad cranium, rounded jowls, gentle nasal bridge, BLUNT soft muzzle (NOT anteater!)
    _add_tube(
        bm_coat,
        [(0.0, 1.50, -0.76), (0.0, 1.47, -0.88), (0.0, 1.38, -1.01), (0.0, 1.30, -1.12)],
        [(0.125, 0.130), (0.135, 0.140), (0.102, 0.112), (0.092, 0.100)],
        segs=18,
    )
    # Rounded cheek jowls (ganache) — gives true horse/donkey profile!
    _add_tube(
        bm_coat,
        [(0.0, 1.38, -0.80), (0.0, 1.33, -0.94), (0.0, 1.26, -1.09)],
        [(0.132, 0.110), (0.108, 0.095), (0.082, 0.078)],
        segs=14,
    )
    # 4 legs (continuous organic limbs down to pastern)
    for side, sx in (("FL", -0.19), ("FR", 0.19)):
        in_x = -0.04 if sx < 0 else 0.04
        _add_tube(
            bm_coat,
            [(sx - in_x, 0.88, -0.42), (sx, 0.64, -0.41), (sx, 0.42, -0.42), (sx, 0.24, -0.42), (sx, 0.10, -0.43)],
            [(0.092, 0.110), (0.070, 0.080), (0.056, 0.062), (0.042, 0.046), (0.046, 0.050)],
            segs=14,
        )
    for side, sx in (("BL", -0.19), ("BR", 0.19)):
        in_x = -0.04 if sx < 0 else 0.04
        _add_tube(
            bm_coat,
            [(sx - in_x, 0.90, 0.42), (sx, 0.66, 0.46), (sx, 0.44, 0.52), (sx, 0.24, 0.47), (sx, 0.10, 0.45)],
            [(0.105, 0.125), (0.078, 0.095), (0.058, 0.070), (0.042, 0.048), (0.046, 0.050)],
            segs=14,
        )
    # Long wide leaf-shaped donkey ears (outer coat)
    for side_s in (-1.0, 1.0):
        _add_tube(
            bm_coat,
            [(side_s * 0.09, 1.54, -0.76), (side_s * 0.14, 1.68, -0.78), (side_s * 0.19, 1.81, -0.80), (side_s * 0.21, 1.90, -0.81)],
            [(0.036, 0.026), (0.054, 0.024), (0.044, 0.018), (0.016, 0.010)],
            segs=12,
        )
    # Tail dock
    _add_tube(bm_coat, [(0.0, 1.02, 0.68), (0.0, 0.80, 0.76), (0.0, 0.58, 0.79)], [0.036, 0.026, 0.020], segs=10)
    parts.append((_make_obj("Donkey_Coat", bm_coat, mat_fur, subsurf=1), "coat"))

    # 2. Pale soft muzzle, eye rings, inner ears, belly
    bm_pale = bmesh.new()
    # Blunt velvety muzzle & rounded chin
    _add_tube(bm_pale, [(0.0, 1.31, -1.07), (0.0, 1.26, -1.16), (0.0, 1.24, -1.20)], [(0.094, 0.098), (0.090, 0.092), (0.068, 0.072)], segs=16)
    _add_tube(bm_pale, [(0.0, 1.23, -1.09), (0.0, 1.21, -1.17)], [(0.072, 0.055), (0.060, 0.048)], segs=12)
    # Pale belly
    _add_tube(bm_pale, [(0.0, 0.71, -0.36), (0.0, 0.67, -0.02), (0.0, 0.71, 0.30)], [(0.17, 0.07), (0.19, 0.08), (0.15, 0.06)], segs=12)
    # Inner ears & subtle pale eye rings
    for side_s in (-1.0, 1.0):
        _add_tube(bm_pale, [(side_s * 0.11, 1.60, -0.79), (side_s * 0.18, 1.82, -0.82)], [(0.032, 0.012), (0.022, 0.008)], segs=8)
        bmesh.ops.create_icosphere(bm_pale, subdivisions=2, radius=0.038, matrix=Matrix.Translation(dc.g2b(side_s * 0.105, 1.46, -0.88)) @ Matrix.Diagonal((0.7, 1.0, 0.9, 1.0)))
    parts.append((_make_obj("Donkey_Pale", bm_pale, mat_muzzle, subsurf=1), "pale"))

    # 3. Dark charcoal hooves, mane, dorsal stripe, ear tips, nostrils, eyes, tail tuft
    bm_dark = bmesh.new()
    # Hooves flat at Y=0
    for z_h in (-0.43,):
        for sx in (-0.19, 0.19):
            _add_tube(bm_dark, [(sx, 0.11, z_h), (sx, 0.0, z_h - 0.02)], [(0.050, 0.054), (0.065, 0.072)], segs=14)
    for z_h in (0.45,):
        for sx in (-0.19, 0.19):
            _add_tube(bm_dark, [(sx, 0.11, z_h), (sx, 0.0, z_h - 0.02)], [(0.050, 0.054), (0.065, 0.072)], segs=14)
    # Tufted mane along neck crest + dorsal stripe
    for mi in range(11):
        t = float(mi) / 10.0
        _add_tube(
            bm_dark,
            [(0.0, 1.15 + t * 0.42, -0.44 - t * 0.34), (0.0, 1.21 + t * 0.42, -0.40 - t * 0.34)],
            [(0.032, 0.032), (0.012, 0.022)],
            segs=8,
        )
    _add_tube(bm_dark, [(0.0, 1.26, -0.35), (0.0, 1.25, 0.45)], (0.028, 0.010), segs=8)
    # Tail brush
    _add_tube(bm_dark, [(0.0, 0.59, 0.79), (0.0, 0.46, 0.80), (0.0, 0.39, 0.80)], [0.024, 0.052, 0.012], segs=10)
    # Recessed eyes & flush nostrils (tucked into muzzle sides, NOT poking out front!)
    for side_s in (-1.0, 1.0):
        bmesh.ops.create_icosphere(bm_dark, subdivisions=2, radius=0.026, matrix=Matrix.Translation(dc.g2b(side_s * 0.118, 1.46, -0.88)))
        bmesh.ops.create_icosphere(bm_dark, subdivisions=2, radius=0.018, matrix=Matrix.Translation(dc.g2b(side_s * 0.056, 1.275, -1.175)) @ Matrix.Diagonal((0.7, 1.0, 1.2, 1.0)))
    parts.append((_make_obj("Donkey_Dark", bm_dark, mat_dark, subsurf=0), "dark"))

    # 4. Saddle blanket
    bm_bl = bmesh.new()
    nx_b, nz_b = 10, 8
    bl_verts = []
    for iz in range(nz_b + 1):
        bz = -0.32 + (float(iz) / float(nz_b)) * 0.64
        row = []
        for ix in range(nx_b + 1):
            t = -1.0 + 2.0 * (float(ix) / float(nx_b))
            row.append(bm_bl.verts.new(dc.g2b(t * 0.33, 1.285 - (t * t) * 0.28, bz)))
        bl_verts.append(row)
    for iz in range(nz_b):
        for ix in range(nx_b):
            bm_bl.faces.new((bl_verts[iz][ix], bl_verts[iz][ix + 1], bl_verts[iz + 1][ix + 1], bl_verts[iz + 1][ix]))
    bmesh.ops.solidify(bm_bl, geom=bm_bl.faces[:], thickness=0.022)
    parts.append((_make_obj("Donkey_Blanket", bm_bl, mat_blanket, subsurf=0), "body_gear"))

    # 5. Leather saddle, girth, breast collar, breeching & fitted bridle (NO stray flank pole!)
    bm_lt = bmesh.new()
    _add_tube(bm_lt, [(-0.30, 0.94, -0.02), (0.0, 0.60, -0.02), (0.30, 0.94, -0.02)], 0.028, segs=8)
    for arch_z in (-0.16, 0.16):
        _add_tube(bm_lt, [(-0.22, 1.18, arch_z), (0.0, 1.33, arch_z), (0.22, 1.18, arch_z)], 0.032, segs=8)
    # Breast collar & breeching
    _add_tube(bm_lt, [(-0.22, 1.00, -0.48), (0.0, 0.86, -0.70), (0.22, 1.00, -0.48)], 0.026, segs=8)
    _add_tube(bm_lt, [(-0.23, 0.98, 0.44), (0.0, 0.86, 0.66), (0.23, 0.98, 0.44)], 0.024, segs=8)
    for sx in (-1.0, 1.0):
        for bz in (-0.10, 0.14):
            _add_tube(bm_lt, [(sx * 0.28, 1.18, bz), (sx * 0.40, 1.05, bz), (sx * 0.38, 0.90, bz)], 0.016, segs=6)
    parts.append((_make_obj("Donkey_Harness", bm_lt, mat_leather, subsurf=0), "body_gear"))

    bm_br = bmesh.new()
    _add_tube(bm_br, [(-0.098, 1.32, -1.04), (0.0, 1.38, -1.06), (0.098, 1.32, -1.04), (0.0, 1.22, -1.04), (-0.098, 1.32, -1.04)], 0.014, segs=6)
    _add_tube(bm_br, [(-0.125, 1.48, -0.82), (0.0, 1.58, -0.82), (0.125, 1.48, -0.82)], 0.015, segs=6)
    for sx in (-1.0, 1.0):
        _add_tube(bm_br, [(sx * 0.125, 1.47, -0.82), (sx * 0.098, 1.32, -1.04)], 0.013, segs=6)
    parts.append((_make_obj("Donkey_Bridle", bm_br, mat_leather, subsurf=0), "head_gear"))

    # 6. Pannier bags & bedroll
    bm_bag = bmesh.new()
    for sx in (-1.0, 1.0):
        sub_b = bmesh.new()
        bmesh.ops.create_icosphere(sub_b, subdivisions=2, radius=0.5)
        for v in sub_b.verts:
            gx, gy, gz = v.co.x, v.co.z, -v.co.y
            v.co = dc.g2b(sx * 0.34 + gx * 0.14, 1.02 + gy * 0.24, 0.02 + gz * 0.38)
        tmp = bpy.data.meshes.new("_b")
        sub_b.to_mesh(tmp); sub_b.free()
        bm_bag.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    _add_tube(bm_bag, [(-0.26, 1.34, 0.22), (0.26, 1.34, 0.22)], 0.088, segs=12)
    parts.append((_make_obj("Donkey_Bags", bm_bag, mat_bag, subsurf=0), "body_gear"))

    # 7. Brass hardware, chest lantern & glass
    bm_hw = bmesh.new()
    for sx in (-1.0, 1.0):
        for bz in (-0.10, 0.14):
            bmesh.ops.create_cube(bm_hw, size=1.0, matrix=Matrix.Translation(dc.g2b(sx * 0.405, 0.99, bz)) @ Matrix.Diagonal((0.02, 0.04, 0.04, 1.0)))
    bmesh.ops.create_cone(bm_hw, cap_ends=True, segments=12, radius1=0.060, radius2=0.050, depth=0.036, matrix=Matrix.Translation(dc.g2b(0.0, 0.94, -0.74)))
    bmesh.ops.create_cone(bm_hw, cap_ends=True, segments=12, radius1=0.062, radius2=0.062, depth=0.036, matrix=Matrix.Translation(dc.g2b(0.0, 0.78, -0.74)))
    parts.append((_make_obj("Donkey_Hardware", bm_hw, mat_hw, subsurf=0), "body_gear"))

    bm_gl = bmesh.new()
    bmesh.ops.create_cone(bm_gl, cap_ends=True, segments=12, radius1=0.046, radius2=0.046, depth=0.12, matrix=Matrix.Translation(dc.g2b(0.0, 0.86, -0.74)))
    parts.append((_make_obj("Donkey_Lantern", bm_gl, mat_glass, subsurf=0), "body_gear"))

    return parts


def _assign_weights(arm_obj, obj, role: str) -> None:
    # Create vertex groups matching all deform bones
    vgs = {b.name: obj.vertex_groups.new(name=b.name) for b in arm_obj.data.bones}

    if role == "body_gear":
        vgs["Body"].add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    elif role == "head_gear":
        vgs["Head"].add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    elif role == "pale":
        for v in obj.data.vertices:
            gx, gy, gz = v.co.x, v.co.z, -v.co.y
            if gy > 1.54 and gz < -0.68 and abs(gx) > 0.06:
                vgs["Ear_L" if gx < 0 else "Ear_R"].add([v.index], 1.0, 'REPLACE')
            elif gz < -0.70 or gy > 1.35:
                vgs["Head"].add([v.index], 1.0, 'REPLACE')
            else:
                vgs["Body"].add([v.index], 1.0, 'REPLACE')
    else:
        for v in obj.data.vertices:
            # Convert Blender vertex back to Godot coords: gx = x, gy = z, gz = -y
            gx, gy, gz = v.co.x, v.co.z, -v.co.y

            # 1. Tail
            if gz > 0.62 and gy < 1.12 and abs(gx) < 0.14:
                if gy > 0.78:
                    vgs["Tail_0"].add([v.index], 1.0, 'REPLACE')
                else:
                    vgs["Tail_1"].add([v.index], 1.0, 'REPLACE')
                continue

            # 2. Ears (above head cranium)
            if gy > 1.54 and gz < -0.68 and abs(gx) > 0.06:
                vgs["Ear_L" if gx < 0 else "Ear_R"].add([v.index], 1.0, 'REPLACE')
                continue

            # 3. Head & Neck
            if gz < -0.58 and gy > 1.00:
                if gz < -0.78 or gy > 1.44:
                    vgs["Head"].add([v.index], 1.0, 'REPLACE')
                else:
                    t_n = max(0.0, min(1.0, (-gz - 0.58) / 0.22))
                    vgs["Neck"].add([v.index], max(0.2, t_n), 'REPLACE')
                    if t_n < 0.8:
                        vgs["Body"].add([v.index], 1.0 - max(0.2, t_n), 'REPLACE')
                continue

            # 4. Legs (below torso Y < 0.86)
            if gy < 0.86 and abs(gx) > 0.08:
                side_prefix = ("F" if gz < 0.0 else "B") + ("L" if gx < 0.0 else "R")
                if gy > 0.44:
                    w_u = min(1.0, max(0.3, (gy - 0.40) / 0.22))
                    vgs[f"Leg_{side_prefix}_Upper"].add([v.index], w_u, 'REPLACE')
                    if gy > 0.74:
                        vgs["Body"].add([v.index], max(0.0, (gy - 0.74) / 0.12), 'REPLACE')
                    elif w_u < 1.0:
                        vgs[f"Leg_{side_prefix}_Lower"].add([v.index], 1.0 - w_u, 'REPLACE')
                elif gy > 0.11:
                    w_l = min(1.0, max(0.3, (gy - 0.08) / 0.18))
                    vgs[f"Leg_{side_prefix}_Lower"].add([v.index], w_l, 'REPLACE')
                    if w_l < 1.0:
                        vgs[f"Leg_{side_prefix}_Hoof"].add([v.index], 1.0 - w_l, 'REPLACE')
                else:
                    vgs[f"Leg_{side_prefix}_Hoof"].add([v.index], 1.0, 'REPLACE')
                continue

            # 5. Torso / Body
            vgs["Body"].add([v.index], 1.0, 'REPLACE')

    mod = obj.modifiers.new("Armature", 'ARMATURE')
    mod.object = arm_obj
    obj.parent = arm_obj


def _build_animations(arm_obj) -> None:
    if not arm_obj.animation_data:
        arm_obj.animation_data_create()
    bpy.context.scene.render.fps = 24
    bpy.context.view_layer.objects.active = arm_obj

    bone_rest = {pb.name: (arm_obj.matrix_world @ pb.bone.matrix_local).to_3x3() for pb in arm_obj.pose.bones}

    def reset_pose():
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.location = (0.0, 0.0, 0.0)

    def rot_bone_g(bname: str, rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0):
        pb = arm_obj.pose.bones.get(bname)
        if not pb:
            return
        # Godot Euler (rx, ry, rz) -> Blender world rotation matrix
        r_g = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), 'XYZ').to_matrix()
        # Convert Godot basis to Blender basis via g2b permutation: (x, -z, y)
        P = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
        R_w = P @ r_g @ P.inverted()
        R_b = bone_rest[bname]
        pb.rotation_quaternion = (R_b.inverted() @ R_w @ R_b).to_quaternion()

    def loc_bone_g(bname: str, dx: float = 0.0, dy: float = 0.0, dz: float = 0.0):
        pb = arm_obj.pose.bones.get(bname)
        if not pb:
            return
        R_b = bone_rest[bname]
        pb.location = R_b.inverted() @ dc.g2b(dx, dy, dz)

    def key_all(frame: int):
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
            if pb.name == "Body":
                pb.keyframe_insert(data_path="location", frame=frame)

    # 1. WALK (32 frames = 1.33s loop) — True 4-beat donkey walk with bending knees & hocks!
    act_walk = bpy.data.actions.new("Walk")
    arm_obj.animation_data.action = act_walk

    # Phase offsets for 4-beat equine walk: BL=0.0, FL=0.25, BR=0.50, FR=0.75
    leg_phases = [("BL", 0.00), ("FL", 0.25), ("BR", 0.50), ("FR", 0.75)]
    for f in range(1, 34, 4):
        u_cyc = float(f - 1) / 32.0
        reset_pose()

        # Subtle body sway & vertical bounce (2x per stride)
        body_bob = -0.022 + 0.024 * abs(math.sin(u_cyc * math.tau * 2.0))
        loc_bone_g("Body", dx=0.008 * math.sin(u_cyc * math.tau), dy=body_bob, dz=0.0)
        rot_bone_g("Body", rx_deg=1.5 * math.cos(u_cyc * math.tau * 2.0), rz_deg=2.2 * math.sin(u_cyc * math.tau))

        # Characteristic gentle donkey head/neck nod with stride
        rot_bone_g("Neck", rx_deg=5.0 * math.sin(u_cyc * math.tau * 2.0), ry_deg=2.5 * math.cos(u_cyc * math.tau))
        rot_bone_g("Head", rx_deg=-4.0 * math.sin(u_cyc * math.tau * 2.0))
        rot_bone_g("Ear_L", rx_deg=6.0 * math.sin(u_cyc * math.tau * 2.0 + 0.4), rz_deg=4.0 * math.cos(u_cyc * math.tau))
        rot_bone_g("Ear_R", rx_deg=6.0 * math.sin(u_cyc * math.tau * 2.0 - 0.4), rz_deg=-4.0 * math.cos(u_cyc * math.tau))
        rot_bone_g("Tail_0", rz_deg=8.0 * math.sin(u_cyc * math.tau))
        rot_bone_g("Tail_1", rz_deg=12.0 * math.cos(u_cyc * math.tau))

        for side, p_off in leg_phases:
            p = (u_cyc + p_off) % 1.0
            is_front = side.startswith("F")
            # Stance (0.0..0.60): sweep smoothly from +20 deg forward to -20 deg backward
            # Swing  (0.60..1.00): lift & bend knee/hock while swinging from -20 deg back to +20 deg forward
            if p < 0.60:
                s_t = p / 0.60
                upper_rx = 20.0 - 40.0 * s_t
                lower_rx = 0.0
                hoof_rx = -upper_rx * 0.45
            else:
                w_t = (p - 0.60) / 0.40
                # Smooth ease for forward swing
                e_t = w_t * w_t * (3.0 - 2.0 * w_t)
                upper_rx = -20.0 + 40.0 * e_t
                lift = math.sin(w_t * math.pi)
                # Front knee bends backward (-rx in Godot), Hind hock flexes forward (+rx in Godot)!
                lower_rx = (-48.0 * lift) if is_front else (38.0 * lift)
                hoof_rx = (28.0 * lift) if is_front else (-22.0 * lift)

            rot_bone_g(f"Leg_{side}_Upper", rx_deg=upper_rx)
            rot_bone_g(f"Leg_{side}_Lower", rx_deg=lower_rx)
            rot_bone_g(f"Leg_{side}_Hoof", rx_deg=hoof_rx)

        key_all(f)

    # 2. IDLE (72 frames = 3.0s loop) — Calm breathing, head look & ear/tail flicks
    act_idle = bpy.data.actions.new("Idle")
    arm_obj.animation_data.action = act_idle
    for f in (1, 19, 37, 55, 73):
        u = float(f - 1) / 72.0
        ph = u * math.tau
        reset_pose()
        loc_bone_g("Body", dy=0.006 * math.sin(ph * 2.0))
        rot_bone_g("Neck", rx_deg=3.0 * math.sin(ph), ry_deg=5.0 * math.sin(ph * 0.5))
        rot_bone_g("Head", rx_deg=4.0 * math.cos(ph), ry_deg=8.0 * math.sin(ph))
        rot_bone_g("Ear_L", rx_deg=5.0 * math.sin(ph * 2.0), rz_deg=7.0 * math.cos(ph))
        rot_bone_g("Ear_R", rx_deg=-5.0 * math.sin(ph * 2.0), rz_deg=-7.0 * math.sin(ph))
        rot_bone_g("Tail_0", rz_deg=10.0 * math.sin(ph * 2.0))
        rot_bone_g("Tail_1", rz_deg=14.0 * math.cos(ph * 2.0))
        key_all(f)

    # Register NLA tracks
    for act in (act_walk, act_idle):
        tr = arm_obj.animation_data.nla_tracks.new()
        tr.name = act.name
        st = tr.strips.new(act.name, int(act.frame_range[0]), act)
        st.name = act.name

    arm_obj.animation_data.action = act_idle
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()


def build_donkey() -> str:
    dc.clear_scene()
    os.makedirs(OUT_DIR, exist_ok=True)

    mat_fur = _make_matte_fur_mat("Donkey_Coat", (0.35, 0.30, 0.25), roughness=0.90)
    mat_muzzle = _make_matte_fur_mat("Donkey_Muzzle", (0.70, 0.65, 0.59), roughness=0.88)
    mat_dark = _make_matte_fur_mat("Donkey_Dark", (0.14, 0.12, 0.11), roughness=0.62)
    mat_leather = _make_matte_fur_mat("Donkey_Leather", (0.28, 0.16, 0.09), roughness=0.58)
    mat_blanket = _make_matte_fur_mat("Donkey_Blanket", (0.58, 0.24, 0.14), roughness=0.92)
    mat_bag = _make_matte_fur_mat("Donkey_Bag", (0.56, 0.49, 0.38), roughness=0.90)
    mat_hw = _make_hardware_mat()
    mat_glass = _make_glass_mat()

    arm_obj = _build_armature()
    parts = _create_donkey_meshes(mat_fur, mat_muzzle, mat_dark, mat_leather, mat_blanket, mat_bag, mat_hw, mat_glass)
    for obj, role in parts:
        _assign_weights(arm_obj, obj, role)

    _build_animations(arm_obj)

    out_path = os.path.join(OUT_DIR, "donkey.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_animations=True,
        export_animation_mode='NLA_TRACKS',
        export_nla_strips=True,
        export_yup=True,
    )
    sz_kb = os.path.getsize(out_path) / 1024.0
    print(f"DONKEY_V2_EXPORTED: {out_path} ({sz_kb:.1f} KB)")
    return out_path, arm_obj


def render_previews(arm_obj) -> None:
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640

    world = bpy.data.worlds.new("DonkeyPreviewW")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.76, 0.64, 0.48, 1.0)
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

    # Idle views (pulled back so ears AND hooves are 100% in frame)
    arm_obj.animation_data.action = bpy.data.actions["Idle"]
    scene.frame_set(1)
    bpy.context.view_layer.update()

    cam.location = dc.g2b(2.9, 1.35, -3.5)
    cam.rotation_euler = (dc.g2b(0.0, 0.92, -0.22) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(ART_DIR, "verify_donkey_v2_front.png")
    bpy.ops.render.render(write_still=True)

    cam.location = dc.g2b(4.1, 1.05, -0.18)
    cam.rotation_euler = (dc.g2b(0.0, 0.92, -0.18) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(ART_DIR, "verify_donkey_v2_side.png")
    bpy.ops.render.render(write_still=True)

    # Mid-stride Walk frame showing bent knees/hocks!
    arm_obj.animation_data.action = bpy.data.actions["Walk"]
    scene.frame_set(9)
    bpy.context.view_layer.update()

    cam.location = dc.g2b(3.7, 1.15, -1.6)
    cam.rotation_euler = (dc.g2b(0.0, 0.88, -0.15) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(ART_DIR, "verify_donkey_v2_walk.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    _, arm = build_donkey()
    render_previews(arm)
