# -*- coding: utf-8 -*-
"""
High-Poly Post-Apocalyptic Road Barricade Generator:
  - 3 angled battle-damaged New Jersey concrete barriers (with -0.22m ground skirt)
  - Bent exposed rusted rebar rods
  - Stacked burlap sandbag clusters
  - 2 welded steel Czech hedgehogs (I-beam tank traps) + coiled barbed/razor wire
  - Tilted weathered hazard roadblock sign + caged amber warning beacon
Exports: models/props/road_barricade.glb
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
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"


def make_cc0_mat(name: str, slug: str, tint=(1.0, 1.0, 1.0), metallic: float = 0.55, rough_mult: float = 1.0):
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

    return mat


def _add_jersey_barrier(bm: bmesh.types.BMesh, center_g, length: float, yaw_deg: float, seed: int) -> None:
    """Create a battle-damaged New Jersey concrete barrier with ground skirt and chipped corners."""
    rng = random.Random(seed)
    # Cross-section (z_local, y_local)
    prof = [
        (-0.32, -0.22),
        ( 0.32, -0.22),
        ( 0.32,  0.14),
        ( 0.20,  0.34),
        ( 0.11,  0.92),
        ( 0.08,  0.96),
        (-0.08,  0.96),
        (-0.11,  0.92),
        (-0.20,  0.34),
        (-0.32,  0.14),
    ]
    segs_x = 7
    rings = []
    rot_m = dc.rot_g2b(0.0, yaw_deg, 0.0).to_matrix().to_4x4()
    trans_m = Matrix.Translation(dc.g2b(*center_g))
    xf = trans_m @ rot_m

    for ix in range(segs_x + 1):
        t = float(ix) / float(segs_x)
        lx = -length * 0.5 + t * length
        ring = []
        for pz, py in prof:
            dx, dy, dz = lx, py, pz
            # Organic battle damage / chipped concrete at edges and top
            if py > 0.25 and (ix == 0 or ix == segs_x or rng.random() < 0.35):
                dy -= rng.uniform(0.0, 0.065)
                dz += rng.uniform(-0.025, 0.025)
                dx += rng.uniform(-0.03, 0.03)
            ring.append(bm.verts.new(xf @ dc.g2b(dx, dy, dz)))
        rings.append(ring)

    np = len(prof)
    for ix in range(segs_x):
        for ip in range(np):
            ipn = (ip + 1) % np
            bm.faces.new((rings[ix][ip], rings[ix][ipn], rings[ix + 1][ipn], rings[ix + 1][ip]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def _add_sandbag(bm: bmesh.types.BMesh, center_g, size_g=(0.56, 0.20, 0.34), rot_deg_g=(0.0, 0.0, 0.0), seed: int = 1) -> None:
    rng = random.Random(seed)
    sub = bmesh.new()
    bmesh.ops.create_icosphere(sub, subdivisions=2, radius=0.5)
    for v in sub.verts:
        nx, ny, nz = v.co.x * 2.0, v.co.z * 2.0, -v.co.y * 2.0
        # Flatten bottom & pinch ends like stitched burlap sack
        if ny < -0.2:
            ny = -0.2 + (ny + 0.2) * 0.35
        pinch = 1.0 - 0.16 * (nx * nx)
        sx = nx * 0.5 * size_g[0]
        sy = ny * 0.5 * size_g[1] * pinch + rng.uniform(-0.01, 0.01)
        sz = nz * 0.5 * size_g[2] * pinch
        v.co = dc.g2b(sx, sy, sz)
    xf = Matrix.Translation(dc.g2b(*center_g)) @ dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
    bmesh.ops.transform(sub, matrix=xf, verts=sub.verts)
    tmp = bpy.data.meshes.new("_sb")
    sub.to_mesh(tmp)
    sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def _add_hedgehog(bm: bmesh.types.BMesh, center_g, scale_val: float = 1.0, yaw_deg: float = 0.0) -> None:
    """Welded 3-beam steel Czech hedgehog tank trap."""
    sub = bmesh.new()
    beam_len = 1.55 * scale_val
    for rx, ry, rz in ((35.0, 0.0, 35.0), (-35.0, 55.0, -35.0), (0.0, -48.0, 52.0)):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.0)
        bmesh.ops.scale(b, vec=(0.11 * scale_val, 0.11 * scale_val, beam_len), verts=b.verts)
        bmesh.ops.bevel(b, geom=b.edges[:], offset=0.015, segments=1, affect='EDGES', clamp_overlap=True)
        bmesh.ops.transform(b, matrix=dc.rot_g2b(rx, ry, rz).to_matrix().to_4x4(), verts=b.verts)
        tmp_b = bpy.data.meshes.new("_hb")
        b.to_mesh(tmp_b)
        b.free()
        sub.from_mesh(tmp_b)
        bpy.data.meshes.remove(tmp_b)
    xf = Matrix.Translation(dc.g2b(*center_g)) @ dc.rot_g2b(0.0, yaw_deg, 0.0).to_matrix().to_4x4()
    bmesh.ops.transform(sub, matrix=xf, verts=sub.verts)
    tmp = bpy.data.meshes.new("_hh")
    sub.to_mesh(tmp)
    sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def _add_tube(bm: bmesh.types.BMesh, pts_g, r_start: float, r_end: float, segs: int = 6):
    pts = [dc.g2b(*p) for p in pts_g]
    rings = []
    prev_t = None
    side = Vector((1.0, 0.0, 0.0))
    ref_up = Vector((0.0, 0.0, 1.0))
    for i, pt in enumerate(pts):
        t = float(i) / float(len(pts) - 1)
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
        rad = r_start * (1.0 - t) + r_end * t
        rings.append([bm.verts.new(pt + (side * math.cos(float(s) * math.tau / segs) + up_n * math.sin(float(s) * math.tau / segs)) * rad) for s in range(segs)])
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def build_road_barricade() -> str:
    dc.clear_scene()
    mat_concrete = dc.make_pbr_mat("Barricade_Concrete", "bunker_concrete.png", tint=(0.74, 0.72, 0.68), roughness=0.92)
    mat_sandbag = dc.make_pbr_mat("Barricade_Sandbag", "sandbag_burlap.png", tint=(0.78, 0.68, 0.54), roughness=0.95)
    mat_steel = make_cc0_mat("Barricade_Steel", "rusty_metal_04", tint=(0.72, 0.66, 0.62), metallic=0.72, rough_mult=0.95)
    mat_wire = make_cc0_mat("Barricade_Wire", "metal_plate_02", tint=(0.45, 0.42, 0.40), metallic=0.85, rough_mult=0.70)
    mat_sign = dc.make_pbr_mat("Barricade_Sign", "barrel_hazard.png", tint=(0.92, 0.78, 0.25), roughness=0.62)

    # 1. 3 angled Jersey barriers spanning ~6.2m
    bm_conc = bmesh.new()
    _add_jersey_barrier(bm_conc, (-2.05, 0.0, 0.14), 2.15, yaw_deg=10.0, seed=11)
    _add_jersey_barrier(bm_conc, (0.02, 0.0, -0.04), 2.05, yaw_deg=-4.0, seed=22)
    _add_jersey_barrier(bm_conc, (2.10, 0.0, 0.18), 2.15, yaw_deg=-14.0, seed=33)
    obj_c = dc._finalize_bmesh_obj("Barricade_Concrete", bm_conc, (0, 0, 0), (0, 0, 0), mat_concrete, uv_tile=0.45, weathering={"base_tint": (0.86, 0.84, 0.80), "ground_ao": True})
    for p in obj_c.data.polygons:
        p.use_smooth = False

    # 2. Stacked sandbags at flanks and center gaps
    bm_sb = bmesh.new()
    sb_specs = [
        (-2.95, 0.04, 0.45, 8.0, 1), (-2.42, 0.04, 0.50, -5.0, 2), (-2.68, 0.22, 0.47, 3.0, 3),
        (-1.12, 0.04, 0.36, 14.0, 4), (-1.10, 0.21, 0.34, -8.0, 5),
        (1.05, 0.04, 0.38, -12.0, 6), (2.82, 0.04, 0.52, 6.0, 7), (2.35, 0.04, 0.48, -9.0, 8), (2.58, 0.22, 0.50, 4.0, 9),
    ]
    for sx, sy, sz, yaw, sd in sb_specs:
        _add_sandbag(bm_sb, (sx, sy, sz), size_g=(0.56, 0.20, 0.34), rot_deg_g=(0.0, yaw, 0.0), seed=sd)
    obj_sb = dc._finalize_bmesh_obj("Barricade_Sandbags", bm_sb, (0, 0, 0), (0, 0, 0), mat_sandbag, uv_tile=1.4, weathering={"base_tint": (0.88, 0.85, 0.80), "ground_ao": True})
    for p in obj_sb.data.polygons:
        p.use_smooth = True

    # 3. Welded steel hedgehogs, exposed rebar, and sign post
    bm_st = bmesh.new()
    _add_hedgehog(bm_st, (-2.55, 0.48, -0.52), scale_val=0.88, yaw_deg=18.0)
    _add_hedgehog(bm_st, (2.55, 0.48, -0.48), scale_val=0.88, yaw_deg=-24.0)
    # Bent exposed rebar rods poking from damaged concrete tops/ends
    rebar_paths = [
        [(-1.05, 0.86, 0.08), (-0.90, 1.06, 0.14), (-0.78, 1.18, 0.08)],
        [(-1.08, 0.72, -0.02), (-0.92, 0.84, -0.10)],
        [(1.08, 0.88, 0.02), (1.22, 1.10, -0.08)],
        [(0.02, 0.94, 0.0), (0.02, 1.38, 0.0)],  # Beacon post
        [(-1.55, 0.88, 0.05), (-1.52, 1.55, 0.08)],  # Sign post
    ]
    for rp in rebar_paths:
        _add_tube(bm_st, rp, 0.018, 0.014, segs=6)
    # Caged amber beacon housing on center post
    bmesh.ops.create_cone(bm_st, cap_ends=True, cap_tris=False, segments=10, radius1=0.09, radius2=0.075, depth=0.16, matrix=Matrix.Translation(dc.g2b(0.02, 1.44, 0.0)))
    obj_st = dc._finalize_bmesh_obj("Barricade_Steel", bm_st, (0, 0, 0), (0, 0, 0), mat_steel, uv_tile=0.9, weathering={"base_tint": (0.82, 0.78, 0.74), "ground_ao": True})
    for p in obj_st.data.polygons:
        p.use_smooth = True

    # 4. Coiled razor/barbed wire across the top
    bm_wire = bmesh.new()
    wire_pts = []
    for i in range(64):
        t = float(i) / 63.0
        wx = -2.4 + t * 4.8
        ang = t * math.tau * 7.5
        wy = 1.08 + math.sin(ang) * 0.16
        wz = 0.04 + math.cos(ang) * 0.16
        wire_pts.append((wx, wy, wz))
    _add_tube(bm_wire, wire_pts, 0.009, 0.009, segs=5)
    obj_w = dc._finalize_bmesh_obj("Barricade_Wire", bm_wire, (0, 0, 0), (0, 0, 0), mat_wire, uv_tile=1.0)
    for p in obj_w.data.polygons:
        p.use_smooth = True

    # 5. Tilted hazard roadblock sign
    bm_sign = bmesh.new()
    bmesh.ops.create_cube(bm_sign, size=1.0)
    bmesh.ops.scale(bm_sign, vec=(0.95, 0.035, 0.45), verts=bm_sign.verts)
    bmesh.ops.bevel(bm_sign, geom=bm_sign.edges[:], offset=0.008, segments=1, affect='EDGES', clamp_overlap=True)
    bmesh.ops.transform(bm_sign, matrix=Matrix.Translation(dc.g2b(-1.52, 1.44, 0.11)) @ dc.rot_g2b(4.0, 8.0, -7.0).to_matrix().to_4x4(), verts=bm_sign.verts)
    dc._finalize_bmesh_obj("Barricade_Sign", bm_sign, (0, 0, 0), (0, 0, 0), mat_sign, uv_tile=1.0)

    out_path = os.path.join(OUT_DIR, "road_barricade.glb")
    dc.export_glb(out_path)
    print(f"BARRICADE_EXPORTED: {out_path} ({os.path.getsize(out_path) / 1024.0:.1f} KB)")
    return out_path


def render_preview() -> None:
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 640
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.76, 0.64, 0.48, 1.0)
        bg.inputs[1].default_value = 1.15
    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = dc.g2b(2.2, 2.3, 5.2)
    direction = dc.g2b(0.0, 0.55, 0.0) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam

    sun_d = bpy.data.lights.new("Sun", type='SUN')
    sun_d.energy = 3.2
    sun = bpy.data.objects.new("Sun", sun_d)
    sun.rotation_euler = (math.radians(42.0), math.radians(15.0), math.radians(32.0))
    scene.collection.objects.link(sun)

    scene.render.filepath = os.path.join(ART_DIR, "verify_road_barricade.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    build_road_barricade()
    render_preview()
