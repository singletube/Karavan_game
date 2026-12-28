# -*- coding: utf-8 -*-
"""
High-Poly Procedural PBR Caravan Wagon, Spoked Wheel & Hanging Lantern Generator:
Exports:
  - models/caravan/wagon.glb
  - models/caravan/wagon_wheel.glb
  - models/caravan/wagon_lantern.glb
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
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"


def _add_box_bm(bm: bmesh.types.BMesh, center_g, size_g, rot_deg_g=(0.0, 0.0, 0.0), bevel_w: float = 0.008):
    sub = bmesh.new()
    bmesh.ops.create_cube(sub, size=1.0)
    sx, sy, sz = size_g
    bmesh.ops.scale(sub, vec=(sx, sz, sy), verts=sub.verts)
    if bevel_w > 0.0:
        bmesh.ops.bevel(
            sub,
            geom=list(sub.edges),
            offset=min(bevel_w, sx * 0.25, sy * 0.25, sz * 0.25),
            segments=2,
            affect='EDGES',
        )
    rot_m = dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
    trans_m = Matrix.Translation(dc.g2b(*center_g))
    bmesh.ops.transform(sub, matrix=trans_m @ rot_m, verts=sub.verts)
    _merge_bm(bm, sub)


def _add_cyl_bm(bm: bmesh.types.BMesh, center_g, r1: float, r2: float, height: float, segs: int = 16, rot_deg_g=(0.0, 0.0, 0.0)):
    sub = bmesh.new()
    bmesh.ops.create_cone(
        sub,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r1,
        radius2=r2,
        depth=height,
    )
    rot_m = dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
    trans_m = Matrix.Translation(dc.g2b(*center_g))
    bmesh.ops.transform(sub, matrix=trans_m @ rot_m, verts=sub.verts)
    _merge_bm(bm, sub)


def _add_tube_bm(bm: bmesh.types.BMesh, pts_g, radii, segs: int = 12, cap: bool = True):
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


def _merge_bm(dst: bmesh.types.BMesh, src: bmesh.types.BMesh):
    vert_map = {}
    for v in src.verts:
        vert_map[v] = dst.verts.new(v.co)
    for f in src.faces:
        try:
            dst.faces.new([vert_map[v] for v in f.verts])
        except ValueError:
            pass
    src.free()


def _finalize_joined(name: str, parts_bm_mat: list, uv_tile: float = 1.4):
    objs = []
    for idx, (bm, mat, tint) in enumerate(parts_bm_mat):
        if len(bm.verts) == 0:
            bm.free()
            continue
        sub_obj = dc._finalize_bmesh_obj(
            f"_{name}_p{idx}",
            bm,
            (0.0, 0.0, 0.0),
            (0.0, 0.0, 0.0),
            mat,
            uv_tile=uv_tile,
            weathering={"base_tint": tint, "ground_ao": False},
        )
        for p in sub_obj.data.polygons:
            p.use_smooth = True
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


def _make_brass_mat():
    mat = bpy.data.materials.new("Wagon_Brass")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.72, 0.54, 0.24, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.88
    bsdf.inputs["Roughness"].default_value = 0.34
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _make_lantern_glow_mat():
    mat = bpy.data.materials.new("Wagon_LanternGlow")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.82, 0.42, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.18
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.72, 0.26, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 2.2
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _hoop_point(t_norm: float, z_pos: float) -> tuple:
    """Arched hoop profile in Godot coords (X, Y, Z), keeping interior X: -0.96..0.96, Y <= 3.32 clear."""
    # t_norm in [0, 1] from left side (-1.14, 2.55) over crown (0, 3.56) to right side (+1.14, 2.55)
    ang = (1.0 - t_norm) * math.pi
    x = math.cos(ang) * 1.14
    y = 2.55 + math.sin(ang) * 1.02
    return (x, y, z_pos)


def build_wagon():
    dc.clear_scene()
    os.makedirs(OUT_DIR, exist_ok=True)

    mat_wood_dark = dc.make_pbr_mat("Wagon_WoodDark", "wood_planks.png", tint=(0.30, 0.20, 0.13), roughness=0.86)
    mat_wood_light = dc.make_pbr_mat("Wagon_WoodLight", "wood_planks.png", tint=(0.54, 0.38, 0.25), roughness=0.80)
    mat_iron = dc.make_pbr_mat("Wagon_Iron", "rusted_metal.png", tint=(0.24, 0.22, 0.21), metallic=0.84, roughness=0.52)
    mat_canvas = dc.make_pbr_mat("Wagon_Canvas", "canopy_canvas.png", tint=(0.82, 0.74, 0.60), roughness=0.92)
    mat_rope = dc.make_pbr_mat("Wagon_Rope", "sandbag_burlap.png", tint=(0.64, 0.54, 0.38), roughness=0.94)

    bm_wd = bmesh.new()
    bm_wl = bmesh.new()
    bm_ir = bmesh.new()
    bm_cv = bmesh.new()
    bm_rp = bmesh.new()

    # 1. Chassis rails, crossbeams & axles
    for sx in (-0.88, 0.88):
        _add_box_bm(bm_wd, (sx, 0.52, 0.0), (0.16, 0.16, 3.76), bevel_w=0.015)
    for cz in (-1.65, -0.85, 0.0, 0.85, 1.65):
        _add_box_bm(bm_wd, (0.0, 0.55, cz), (2.06, 0.10, 0.12), bevel_w=0.01)

    # Forged iron axles & leaf springs at Z = -1.2 and +1.2
    for az in (-1.2, 1.2):
        _add_cyl_bm(bm_ir, (0.0, 0.48, az), 0.065, 0.065, 2.48, segs=12, rot_deg_g=(0.0, 0.0, 90.0))
        for sx in (-0.88, 0.88):
            # Leaf spring arc
            _add_tube_bm(
                bm_ir,
                [(sx, 0.54, az - 0.36), (sx, 0.49, az), (sx, 0.54, az + 0.36)],
                (0.045, 0.025),
                segs=8,
            )
            # U-bolt clamp
            _add_box_bm(bm_ir, (sx, 0.50, az), (0.18, 0.14, 0.12), bevel_w=0.008)

    # 2. Individual beveled deck planks (Y = 0.65)
    num_planks = 9
    plank_w = 2.18 / num_planks
    for i in range(num_planks):
        px = -1.09 + (i + 0.5) * plank_w
        _add_box_bm(bm_wd, (px, 0.65, 0.0), (plank_w - 0.014, 0.09, 3.60), bevel_w=0.009)
        for bz in (-1.55, 0.0, 1.55):
            _add_cyl_bm(bm_ir, (px, 0.70, bz), 0.016, 0.016, 0.016, segs=6)

    # 3. Slatted wooden side walls & iron corner brackets
    for sx in (-1.05, 1.05):
        # 3 horizontal plank rails per side (Y: 0.76, 1.02, 1.28)
        for py in (0.78, 1.04, 1.30):
            _add_box_bm(bm_wl, (sx, py, 0.0), (0.085, 0.21, 3.58), bevel_w=0.008)
        # Top cap rail
        _add_box_bm(bm_wd, (sx, 1.44, 0.0), (0.12, 0.07, 3.64), bevel_w=0.01)
        # Vertical stakes & diagonal braces
        for pz in (-1.75, -0.88, 0.0, 0.88, 1.75):
            _add_box_bm(bm_wd, (sx, 1.08, pz), (0.12, 0.82, 0.11), bevel_w=0.01)
            # Iron strap on outer face
            out_x = sx + (0.062 if sx > 0 else -0.062)
            _add_box_bm(bm_ir, (out_x, 1.08, pz), (0.018, 0.76, 0.055), bevel_w=0.004)
            for ry in (0.80, 1.08, 1.35):
                _add_cyl_bm(bm_ir, (out_x + (0.012 if sx > 0 else -0.012), ry, pz), 0.014, 0.014, 0.015, segs=6, rot_deg_g=(0.0, 0.0, 90.0))

    # Front bulkhead (Z = -1.75) + driver footboard
    for py in (0.80, 1.06, 1.32):
        _add_box_bm(bm_wl, (0.0, py, -1.75), (2.06, 0.22, 0.09), bevel_w=0.008)
    _add_box_bm(bm_wd, (0.0, 1.47, -1.75), (2.22, 0.08, 0.12), bevel_w=0.01)
    # Iron corner plates on front
    for sx in (-1.06, 1.06):
        _add_box_bm(bm_ir, (sx, 1.08, -1.77), (0.14, 0.78, 0.06), bevel_w=0.005)

    # Low rear tailgate (Z = +1.75, Y: 0.72..1.08 — low for easy player boarding)
    _add_box_bm(bm_wl, (0.0, 0.82, 1.75), (2.04, 0.18, 0.085), bevel_w=0.008)
    _add_box_bm(bm_wl, (0.0, 1.02, 1.75), (2.04, 0.16, 0.085), bevel_w=0.008)
    for sx in (-0.75, 0.75):
        _add_box_bm(bm_ir, (sx, 0.92, 1.79), (0.06, 0.36, 0.025), bevel_w=0.004)

    # 4. Tall canopy posts (X = ±1.06, keeping interior X: -0.96..0.96 open)
    hoop_zs = (-1.65, -0.55, 0.55, 1.65)
    for hz in hoop_zs:
        for sx in (-1.06, 1.06):
            _add_box_bm(bm_wd, (sx, 1.98, hz), (0.095, 1.24, 0.095), bevel_w=0.01)
            _add_box_bm(bm_ir, (sx, 1.48, hz), (0.115, 0.12, 0.115), bevel_w=0.006)
        # Curved wooden hoop rib
        pts = [_hoop_point(float(k) / 14.0, hz) for k in range(15)]
        _add_tube_bm(bm_wd, pts, 0.042, segs=10, cap=True)

    # Longitudinal ridge & side purlins
    _add_tube_bm(bm_wd, [(0.0, 3.55, -1.72), (0.0, 3.55, 1.72)], 0.036, segs=8)
    for sx in (-1.12, 1.12):
        _add_tube_bm(bm_wd, [(sx, 2.55, -1.72), (sx, 2.55, 1.72)], 0.032, segs=8)

    # 5. Sculpted ribbed desert canvas canopy (with subtle sag between hoops & side valance)
    z_samples = []
    for seg_i in range(len(hoop_zs) - 1):
        z0, z1 = hoop_zs[seg_i], hoop_zs[seg_i + 1]
        for sub in range(5):
            t = float(sub) / 5.0
            z_samples.append((z0 + (z1 - z0) * t, math.sin(t * math.pi)))
    z_samples.append((hoop_zs[-1], 0.0))

    n_arc = 19
    outer_grid = []
    inner_grid = []
    for z_val, sag_fac in z_samples:
        row_out = []
        row_in = []
        for k in range(n_arc):
            u = float(k) / float(n_arc - 1)
            if k == 0:
                px, py = -1.19, 2.26 + 0.03 * math.sin(z_val * 4.5)
            elif k == n_arc - 1:
                px, py = 1.19, 2.26 + 0.03 * math.cos(z_val * 4.2)
            else:
                t_arch = float(k - 1) / float(n_arc - 3)
                px, py, _ = _hoop_point(t_arch, z_val)
                # Slight natural canvas sag between wooden hoops
                py -= 0.055 * sag_fac * (0.4 + 0.6 * math.sin(t_arch * math.pi))
                px *= 1.035
                py += 0.045
            v_out = bm_cv.verts.new(dc.g2b(px, py, z_val))
            # Inner surface offset slightly inward (still outside X=±1.0, Y>=3.40)
            v_in = bm_cv.verts.new(dc.g2b(px * 0.975, py - 0.035, z_val))
            row_out.append(v_out)
            row_in.append(v_in)
        outer_grid.append(row_out)
        inner_grid.append(row_in)

    for r in range(len(outer_grid) - 1):
        for c in range(n_arc - 1):
            bm_cv.faces.new((outer_grid[r][c], outer_grid[r + 1][c], outer_grid[r + 1][c + 1], outer_grid[r][c + 1]))
            bm_cv.faces.new((inner_grid[r][c], inner_grid[r][c + 1], inner_grid[r + 1][c + 1], inner_grid[r + 1][c]))

    # Rope lashings along side valance
    for hz in hoop_zs:
        for sx in (-1.18, 1.18):
            _add_tube_bm(bm_rp, [(sx, 2.30, hz), (sx * 0.96, 1.85, hz), (sx * 0.92, 1.44, hz)], 0.014, segs=6)

    # 6. Hitch shafts & yoke connecting to donkey (Z = -1.8..-3.85)
    for sx in (-0.42, 0.42):
        _add_tube_bm(
            bm_wd,
            [(sx, 0.56, -1.78), (sx, 0.58, -2.55), (sx * 0.94, 0.62, -3.35), (sx * 0.88, 0.66, -3.85)],
            0.052,
            segs=10,
        )
        _add_cyl_bm(bm_ir, (sx * 0.88, 0.66, -3.86), 0.06, 0.06, 0.08, segs=10, rot_deg_g=(90.0, 0.0, 0.0))
    _add_box_bm(bm_wd, (0.0, 0.62, -3.76), (0.98, 0.08, 0.10), bevel_w=0.01)
    _add_cyl_bm(bm_ir, (0.0, 0.62, -3.82), 0.045, 0.045, 0.04, segs=10)

    # 7. Lantern wall bracket on front right post (1.22, 1.85, -1.75)
    _add_box_bm(bm_ir, (1.20, 1.85, -1.75), (0.28, 0.05, 0.05), bevel_w=0.005)
    _add_tube_bm(bm_ir, [(1.08, 1.66, -1.75), (1.24, 1.84, -1.75)], 0.018, segs=8)
    _add_cyl_bm(bm_ir, (1.32, 1.80, -1.75), 0.022, 0.022, 0.11, segs=8)

    _finalize_joined(
        "CaravanWagon",
        [
            (bm_wd, mat_wood_dark, (0.86, 0.82, 0.76)),
            (bm_wl, mat_wood_light, (0.92, 0.88, 0.82)),
            (bm_ir, mat_iron, (0.85, 0.82, 0.78)),
            (bm_cv, mat_canvas, (0.95, 0.92, 0.86)),
            (bm_rp, mat_rope, (0.90, 0.86, 0.80)),
        ],
        uv_tile=1.4,
    )
    out_path = os.path.join(OUT_DIR, "wagon.glb")
    dc.export_glb(out_path)
    return out_path


def build_wagon_wheel():
    dc.clear_scene()
    mat_wood_dark = dc.make_pbr_mat("Wheel_WoodDark", "wood_planks.png", tint=(0.30, 0.20, 0.13), roughness=0.86)
    mat_wood_light = dc.make_pbr_mat("Wheel_WoodLight", "wood_planks.png", tint=(0.54, 0.38, 0.25), roughness=0.80)
    mat_iron = dc.make_pbr_mat("Wheel_Iron", "rusted_metal.png", tint=(0.24, 0.22, 0.21), metallic=0.84, roughness=0.50)

    bm_wd = bmesh.new()
    bm_wl = bmesh.new()
    bm_ir = bmesh.new()

    # Outer iron tire & wooden felloe ring (smooth continuous tubes in YZ plane, axle along X)
    segs_rim = 36
    tire_pts = []
    felloe_pts = []
    for i in range(segs_rim + 1):
        ang = float(i % segs_rim) / float(segs_rim) * math.tau
        tire_pts.append((0.0, math.sin(ang) * 0.505, math.cos(ang) * 0.505))
        felloe_pts.append((0.0, math.sin(ang) * 0.452, math.cos(ang) * 0.452))
    _add_tube_bm(bm_ir, tire_pts, (0.062, 0.024), segs=10, cap=False)
    _add_tube_bm(bm_wd, felloe_pts, (0.052, 0.036), segs=10, cap=False)

    # 12 radial spokes, iron spoke collars & low-profile tire cleats
    for i in range(12):
        ang = float(i) * (math.tau / 12.0)
        sy, sz = math.sin(ang), math.cos(ang)
        # Low-profile riveted cleat flush on outer tire
        _add_box_bm(
            bm_ir,
            (0.0, sy * 0.525, sz * 0.525),
            (0.125, 0.052, 0.020),
            rot_deg_g=(math.degrees(90.0 - ang), 0.0, 0.0),
            bevel_w=0.004,
        )
        # Radial tapered wooden spoke from hub (r=0.11) to felloe (r=0.44)
        _add_tube_bm(
            bm_wl,
            [(0.0, sy * 0.11, sz * 0.11), (0.0, sy * 0.28, sz * 0.28), (0.0, sy * 0.44, sz * 0.44)],
            [0.028, 0.024, 0.020],
            segs=8,
            cap=True,
        )
        # Iron collar near rim
        _add_tube_bm(
            bm_ir,
            [(0.0, sy * 0.39, sz * 0.39), (0.0, sy * 0.43, sz * 0.43)],
            0.026,
            segs=8,
            cap=True,
        )

    # Central hub + iron bands + hex axle cap
    _add_cyl_bm(bm_wd, (0.0, 0.0, 0.0), 0.145, 0.145, 0.22, segs=16, rot_deg_g=(0.0, 0.0, 90.0))
    _add_cyl_bm(bm_ir, (0.085, 0.0, 0.0), 0.154, 0.154, 0.042, segs=16, rot_deg_g=(0.0, 0.0, 90.0))
    _add_cyl_bm(bm_ir, (-0.085, 0.0, 0.0), 0.154, 0.154, 0.042, segs=16, rot_deg_g=(0.0, 0.0, 90.0))
    _add_cyl_bm(bm_ir, (0.125, 0.0, 0.0), 0.065, 0.065, 0.07, segs=6, rot_deg_g=(0.0, 0.0, 90.0))
    _add_cyl_bm(bm_ir, (-0.125, 0.0, 0.0), 0.065, 0.065, 0.07, segs=6, rot_deg_g=(0.0, 0.0, 90.0))

    _finalize_joined(
        "WagonWheel",
        [
            (bm_wd, mat_wood_dark, (0.86, 0.82, 0.76)),
            (bm_wl, mat_wood_light, (0.92, 0.88, 0.82)),
            (bm_ir, mat_iron, (0.85, 0.82, 0.78)),
        ],
        uv_tile=0.9,
    )
    out_path = os.path.join(OUT_DIR, "wagon_wheel.glb")
    dc.export_glb(out_path)
    return out_path


def build_wagon_lantern():
    dc.clear_scene()
    mat_iron = dc.make_pbr_mat("Lantern_Iron", "rusted_metal.png", tint=(0.35, 0.33, 0.32), metallic=0.86, roughness=0.48)
    mat_brass = _make_brass_mat()
    mat_glow = _make_lantern_glow_mat()

    bm_ir = bmesh.new()
    bm_br = bmesh.new()
    bm_gl = bmesh.new()

    # Hanging bail & stepped hood cap
    _add_cyl_bm(bm_ir, (0.0, 0.01, 0.0), 0.032, 0.032, 0.03, segs=12)
    _add_cyl_bm(bm_ir, (0.0, -0.045, 0.0), 0.115, 0.055, 0.065, segs=16)
    _add_cyl_bm(bm_br, (0.0, -0.08, 0.0), 0.11, 0.11, 0.02, segs=16)

    # Glowing amber glass globe
    _add_cyl_bm(bm_gl, (0.0, -0.18, 0.0), 0.082, 0.078, 0.18, segs=16)

    # 4 protective iron cage bars
    for ang_deg in (45.0, 135.0, 225.0, 315.0):
        a = math.radians(ang_deg)
        gx, gz = math.cos(a) * 0.105, math.sin(a) * 0.105
        _add_tube_bm(bm_ir, [(gx, -0.08, gz), (gx * 1.08, -0.18, gz * 1.08), (gx, -0.28, gz)], 0.011, segs=6)

    # Brass oil reservoir base
    _add_cyl_bm(bm_br, (0.0, -0.30, 0.0), 0.12, 0.105, 0.07, segs=16)
    _add_cyl_bm(bm_ir, (0.0, -0.345, 0.0), 0.09, 0.05, 0.025, segs=12)

    _finalize_joined(
        "WagonLantern",
        [
            (bm_ir, mat_iron, (0.85, 0.85, 0.85)),
            (bm_br, mat_brass, (1.0, 1.0, 1.0)),
            (bm_gl, mat_glow, (1.0, 1.0, 1.0)),
        ],
        uv_tile=0.6,
    )
    out_path = os.path.join(OUT_DIR, "wagon_lantern.glb")
    dc.export_glb(out_path)
    return out_path


def render_assembled_preview():
    """Load wagon + 4 wheels + lantern + donkey into one scene and render 2 verification views."""
    dc.clear_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, "wagon.glb"))
    wheel_path = os.path.join(OUT_DIR, "wagon_wheel.glb")
    for wp in [(-1.18, 0.55, -1.2), (1.18, 0.55, -1.2), (-1.18, 0.55, 1.2), (1.18, 0.55, 1.2)]:
        bpy.ops.import_scene.gltf(filepath=wheel_path)
        for obj in bpy.context.selected_objects:
            if obj.parent is None:
                obj.location = dc.g2b(*wp)

    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, "wagon_lantern.glb"))
    for obj in bpy.context.selected_objects:
        if obj.parent is None:
            obj.location = dc.g2b(1.32, 1.76, -1.75)

    donkey_path = os.path.join(OUT_DIR, "donkey.glb")
    if os.path.exists(donkey_path):
        bpy.ops.import_scene.gltf(filepath=donkey_path)
        for obj in bpy.context.selected_objects:
            if obj.parent is None:
                obj.location = dc.g2b(0.0, 0.0, -4.2)

    # Lighting + ground
    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    g_mat = bpy.data.materials.new("PreviewSand")
    g_mat.use_nodes = True
    g_mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.76, 0.60, 0.38, 1.0)
    ground.data.materials.append(g_mat)

    bpy.ops.object.light_add(type='SUN', location=(6.0, -8.0, 10.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(48.0), math.radians(15.0), math.radians(30.0))

    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 24
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640

    world = bpy.data.worlds.new("WagonPreviewWorld")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.72, 0.58, 0.42, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.7

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    scene.camera = cam

    views = [
        ("verify_wagon_front.png", (4.6, 2.2, -6.5), (0.0, 1.4, -1.6)),
        ("verify_wagon_side.png", (7.4, 2.1, -0.8), (0.0, 1.5, -1.0)),
    ]
    for fname, cam_g, tgt_g in views:
        cam.location = dc.g2b(*cam_g)
        direction = dc.g2b(*tgt_g) - cam.location
        cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
        scene.render.filepath = os.path.join(ART_DIR, fname)
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    w_p = build_wagon()
    wh_p = build_wagon_wheel()
    l_p = build_wagon_lantern()
    render_assembled_preview()
    print(f"BUILT: {w_p}, {wh_p}, {l_p}")
