"""
Procedural high-poly realistic prop & wreck generator for:
  1. models/props/wrecked_pickup.glb
  2. models/props/wreck_blockade.glb
  3. models/props/prop_skull_human.glb
  4. models/props/prop_skull_cyborg.glb
  5. models/props/oasis_tent.glb

Run via:
  & "E:\blender\blender.exe" --background --python tools/props/build_realistic_wrecks_and_skulls.py
"""

import os
import sys
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import dungeon_common as dc

OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\props"
PBR_CC0_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\pbr_cc0"


def make_cc0_pbr_mat(name: str, slug: str, tint=(1.0, 1.0, 1.0), roughness_mult: float = 1.0, metallic: float = 0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    vcol_node = nt.nodes.new("ShaderNodeVertexColor")
    vcol_node.layer_name = "Col"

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
        nt.links.new(vcol_node.outputs["Color"], mix_v.inputs["B"])
        nt.links.new(mix_v.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint[:3], 1.0)

    if os.path.exists(rough_p):
        r_img = bpy.data.images.load(rough_p, check_existing=True)
        r_img.colorspace_settings.name = 'Non-Color'
        r_tex = nt.nodes.new("ShaderNodeTexImage")
        r_tex.image = r_img
        if abs(roughness_mult - 1.0) > 0.01:
            m_node = nt.nodes.new("ShaderNodeMath")
            m_node.operation = 'MULTIPLY'
            m_node.use_clamp = True
            m_node.inputs[1].default_value = roughness_mult
            nt.links.new(r_tex.outputs["Color"], m_node.inputs[0])
            nt.links.new(m_node.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(r_tex.outputs["Color"], bsdf.inputs["Roughness"])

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


# ---------------------------------------------------------------------------
# Shared geometry helpers
# ---------------------------------------------------------------------------

def _smooth_obj(obj) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = True


def _make_xf(offset_g=(0.0, 0.0, 0.0), rot_deg_g=(0.0, 0.0, 0.0)) -> Matrix:
    """Build a Blender world Matrix from Godot translation and Euler (deg)."""
    loc = dc.g2b(*offset_g)
    rot = dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
    return Matrix.Translation(loc) @ rot


def _finalize_bm(
    name: str,
    bm: bmesh.types.BMesh,
    mat,
    uv_tile: float = 1.5,
    weathering=None,
    smooth: bool = True,
    xf: Matrix = None,
):
    if xf is not None:
        bmesh.ops.transform(bm, matrix=xf, verts=bm.verts)
    obj = dc._finalize_bmesh_obj(
        name,
        bm,
        (0.0, 0.0, 0.0),
        (0.0, 0.0, 0.0),
        mat,
        uv_tile=uv_tile,
        weathering=weathering,
    )
    if smooth:
        _smooth_obj(obj)
    return obj


def _add_tube(bm: bmesh.types.BMesh, pts_g, r_start: float, r_end: float, segs: int = 8, cap: bool = True):
    if len(pts_g) < 2:
        return
    pts = [dc.g2b(p[0], p[1], p[2]) for p in pts_g]
    rings = []
    prev_t = None
    side = Vector((1.0, 0.0, 0.0))
    ref_up = Vector((0.0, 0.0, 1.0))
    for i, pt in enumerate(pts):
        t = float(i) / float(len(pts) - 1)
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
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
        ring = []
        for s in range(segs):
            ang = float(s) * (math.tau / float(segs))
            ring.append(bm.verts.new(pt + (side * math.cos(ang) + up_n * math.sin(ang)) * rad))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
            except ValueError:
                pass
    if cap:
        try:
            bm.faces.new(list(reversed(rings[0])))
            bm.faces.new(rings[-1])
        except ValueError:
            pass


def _add_box(bm: bmesh.types.BMesh, center_g, size_g, rot_deg_g=(0.0, 0.0, 0.0), bevel: float = 0.0, segs: int = 1):
    sx, sy, sz = size_g
    sub = bmesh.new()
    bmesh.ops.create_cube(sub, size=1.0)
    bmesh.ops.scale(sub, vec=(sx, sz, sy), verts=sub.verts)
    if bevel > 0.001:
        bmesh.ops.bevel(
            sub,
            geom=sub.edges[:],
            offset=min(bevel, min(sx, sy, sz) * 0.22),
            segments=segs,
            affect='EDGES',
            clamp_overlap=True,
        )
    if rot_deg_g != (0.0, 0.0, 0.0):
        rm = dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
        bmesh.ops.transform(sub, matrix=rm, verts=sub.verts)
    bmesh.ops.translate(sub, verts=sub.verts, vec=dc.g2b(*center_g))
    tmp = bpy.data.meshes.new("_tmp_box")
    sub.to_mesh(tmp)
    sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def _add_cyl(bm: bmesh.types.BMesh, center_g, r1: float, r2: float, depth: float, segs: int = 12, axis='Y', rot_deg_g=(0.0, 0.0, 0.0)):
    sub = bmesh.new()
    bmesh.ops.create_cone(sub, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    if axis == 'X':
        bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90.0), 3, 'Y'))
    elif axis == 'Z':
        bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90.0), 3, 'X'))
    if rot_deg_g != (0.0, 0.0, 0.0):
        rm = dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
        bmesh.ops.transform(sub, matrix=rm, verts=sub.verts)
    bmesh.ops.translate(sub, verts=sub.verts, vec=dc.g2b(*center_g))
    tmp = bpy.data.meshes.new("_tmp_cyl")
    sub.to_mesh(tmp)
    sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


# ---------------------------------------------------------------------------
# 1. Realistic 4x4 Pickup Wreck Builder (reused by wrecked_pickup & blockade)
# ---------------------------------------------------------------------------

def _add_offroad_wheel(
    bm_tire: bmesh.types.BMesh,
    bm_rim: bmesh.types.BMesh,
    center_g,
    radius: float = 0.40,
    width: float = 0.25,
    camber_deg: float = 0.0,
    steer_deg: float = 0.0,
    rad_segs: int = 20,
    prof_segs: int = 8,
    add_treads: bool = True,
):
    """Build a profiled off-road tire with sidewall, tread lugs, and 5-spoke recessed rim."""
    rot_m = dc.rot_g2b(0.0, steer_deg, camber_deg).to_matrix().to_4x4()
    trans_m = Matrix.Translation(dc.g2b(*center_g))
    xf = trans_m @ rot_m

    r_rim = radius * 0.56
    r_mid = (radius + r_rim) * 0.5
    hw = width * 0.5

    # Profiled tire torus (local X = wheel axle)
    sub_t = bmesh.new()
    rings = []
    # Cross-section profile in (local_x, local_r)
    prof = [
        (-hw * 0.78, r_rim),
        (-hw * 1.00, r_mid * 0.96),
        (-hw * 0.92, radius * 0.97),
        (-hw * 0.55, radius),
        ( hw * 0.55, radius),
        ( hw * 0.92, radius * 0.97),
        ( hw * 1.00, r_mid * 0.96),
        ( hw * 0.78, r_rim),
    ]
    for i in range(rad_segs):
        ang = float(i) * (math.tau / float(rad_segs))
        ca, sa = math.cos(ang), math.sin(ang)
        ring = []
        for lx, lr in prof[:prof_segs]:
            # Blender local: X=axle, Y=-Z_g, Z=Y_g
            v = sub_t.verts.new(xf @ Vector((lx, lr * ca, lr * sa)))
            ring.append(v)
        rings.append(ring)

    n_p = len(rings[0])
    for i in range(rad_segs):
        inext = (i + 1) % rad_segs
        for j in range(n_p - 1):
            sub_t.faces.new((rings[i][j], rings[inext][j], rings[inext][j + 1], rings[i][j + 1]))

    # Aggressive off-road tread blocks
    if add_treads:
        n_lugs = max(10, rad_segs // 2)
        for li in range(n_lugs):
            ang = float(li) * (math.tau / float(n_lugs))
            for side_x in (-hw * 0.42, hw * 0.42):
                lug = bmesh.new()
                bmesh.ops.create_cube(lug, size=1.0)
                bmesh.ops.scale(lug, vec=(hw * 0.52, radius * 0.14, 0.026), verts=lug.verts)
                # Position at top of wheel rotated by ang
                m_lug = (
                    xf
                    @ Matrix.Rotation(ang, 4, 'X')
                    @ Matrix.Translation(Vector((side_x, 0.0, radius + 0.008)))
                )
                bmesh.ops.transform(lug, matrix=m_lug, verts=lug.verts)
                tmp_l = bpy.data.meshes.new("_lug")
                lug.to_mesh(tmp_l)
                lug.free()
                sub_t.from_mesh(tmp_l)
                bpy.data.meshes.remove(tmp_l)

    tmp_t = bpy.data.meshes.new("_tire")
    sub_t.to_mesh(tmp_t)
    sub_t.free()
    bm_tire.from_mesh(tmp_t)
    bpy.data.meshes.remove(tmp_t)

    # Recessed 5-spoke steel rim
    sub_r = bmesh.new()
    # Outer rim barrel
    bmesh.ops.create_cone(
        sub_r,
        cap_ends=True,
        cap_tris=False,
        segments=max(12, rad_segs - 4),
        radius1=r_rim * 1.02,
        radius2=r_rim * 1.02,
        depth=width * 0.70,
        matrix=Matrix.Rotation(math.radians(90.0), 4, 'Y'),
    )
    # Recessed inner hub
    bmesh.ops.create_cone(
        sub_r,
        cap_ends=True,
        cap_tris=False,
        segments=10,
        radius1=r_rim * 0.36,
        radius2=r_rim * 0.30,
        depth=width * 0.85,
        matrix=Matrix.Rotation(math.radians(90.0), 4, 'Y'),
    )
    # 5 spokes on outer face
    out_sign = 1.0 if center_g[0] >= 0.0 else -1.0
    for si in range(5):
        ang = float(si) * (math.tau / 5.0)
        sp = bmesh.new()
        bmesh.ops.create_cube(sp, size=1.0)
        bmesh.ops.scale(sp, vec=(0.032, 0.042, r_rim * 0.72), verts=sp.verts)
        m_sp = (
            Matrix.Rotation(ang, 4, 'X')
            @ Matrix.Translation(Vector((out_sign * hw * 0.48, 0.0, r_rim * 0.52)))
        )
        bmesh.ops.transform(sp, matrix=m_sp, verts=sp.verts)
        tmp_s = bpy.data.meshes.new("_sp")
        sp.to_mesh(tmp_s)
        sp.free()
        sub_r.from_mesh(tmp_s)
        bpy.data.meshes.remove(tmp_s)

    bmesh.ops.transform(sub_r, matrix=xf, verts=sub_r.verts)
    tmp_r = bpy.data.meshes.new("_rim")
    sub_r.to_mesh(tmp_r)
    sub_r.free()
    bm_rim.from_mesh(tmp_r)
    bpy.data.meshes.remove(tmp_r)


def _add_fender_arch_panel(
    bm: bmesh.types.BMesh,
    side: float,
    x_outer: float,
    z_start: float,
    z_end: float,
    y_bot: float,
    y_top: float,
    z_wheel: float,
    y_wheel: float,
    r_arch: float,
    thickness: float = 0.045,
    arch_segs: int = 10,
    flare_out: float = 0.055,
):
    """Build a solid side body panel with a clean semicircular wheel-arch cutout + flared lip."""
    # Inner x (towards center of vehicle)
    x_in = x_outer - side * thickness
    sub = bmesh.new()

    # Build a clean ring of quads around the wheel arch from theta=pi (rear) to theta=0 (front)
    # Outer boundary points interpolated smoothly along top/front/rear of panel
    outer_pts = []
    inner_pts = []
    flare_pts = []
    for i in range(arch_segs + 1):
        t = float(i) / float(arch_segs)
        ang = math.pi * (1.0 - t)  # pi -> 0 (back to front)
        ca, sa = math.cos(ang), math.sin(ang)
        az = z_wheel + ca * r_arch
        ay = y_wheel + sa * r_arch
        inner_pts.append((az, ay))

        # Project ray from wheel center to panel rectangle [z_start..z_end] x [y_bot..y_top]
        # Simple piecewise mapping for clean quad topology:
        if t < 0.25:
            u = t / 0.25
            oz = z_start
            oy = y_bot + (y_top - y_bot) * u
        elif t <= 0.75:
            u = (t - 0.25) / 0.50
            oz = z_start + (z_end - z_start) * u
            oy = y_top
        else:
            u = (t - 0.75) / 0.25
            oz = z_end
            oy = y_top - (y_top - y_bot) * u
        outer_pts.append((oz, oy))
        flare_pts.append((z_wheel + ca * (r_arch + 0.055), y_wheel + sa * (r_arch + 0.055)))

    # Create outer and inner face strips
    v_out_outer = [sub.verts.new(dc.g2b(x_outer, oy, oz)) for oz, oy in outer_pts]
    v_out_inner = [sub.verts.new(dc.g2b(x_outer, ay, az)) for az, ay in inner_pts]
    v_in_outer = [sub.verts.new(dc.g2b(x_in, oy, oz)) for oz, oy in outer_pts]
    v_in_inner = [sub.verts.new(dc.g2b(x_in, ay, az)) for az, ay in inner_pts]

    for i in range(arch_segs):
        # Outer skin
        sub.faces.new((v_out_inner[i], v_out_outer[i], v_out_outer[i + 1], v_out_inner[i + 1]))
        # Inner skin
        sub.faces.new((v_in_outer[i], v_in_inner[i], v_in_inner[i + 1], v_in_outer[i + 1]))
        # Arch rim thickness
        sub.faces.new((v_in_inner[i], v_out_inner[i], v_out_inner[i + 1], v_in_inner[i + 1]))
        # Top/outer edge thickness
        sub.faces.new((v_out_outer[i], v_in_outer[i], v_in_outer[i + 1], v_out_outer[i + 1]))

    # End caps at bottom front/rear
    sub.faces.new((v_out_inner[0], v_in_inner[0], v_in_outer[0], v_out_outer[0]))
    sub.faces.new((v_out_outer[-1], v_in_outer[-1], v_in_inner[-1], v_out_inner[-1]))

    # Flared fender arch lip
    v_fl_in = [sub.verts.new(dc.g2b(x_outer + side * flare_out, ay, az)) for az, ay in inner_pts]
    v_fl_out = [sub.verts.new(dc.g2b(x_outer, fy, fz)) for fz, fy in flare_pts]
    for i in range(arch_segs):
        sub.faces.new((v_fl_in[i], v_fl_out[i], v_fl_out[i + 1], v_fl_in[i + 1]))
        sub.faces.new((v_out_inner[i], v_fl_in[i], v_fl_in[i + 1], v_out_inner[i + 1]))

    tmp = bpy.data.meshes.new("_arch_p")
    sub.to_mesh(tmp)
    sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def _build_pickup_wreck(
    prefix: str,
    offset_g=(0.0, 0.0, 0.0),
    rot_deg_g=(0.0, 0.0, 0.0),
    detail: str = "high",
    mats=None,
    scorch_spots=None,
):
    """
    Build a genuinely realistic rusted 4x4 pickup wreck (~4.2m x 1.85m x 1.65m).
    Returns list of created Blender objects.
    """
    xf = _make_xf(offset_g, rot_deg_g)
    hi = (detail == "high")
    rad_segs = 28 if hi else 20
    arch_segs = 16 if hi else 12

    mat_body = mats["body"]
    mat_rust = mats["rust"]
    mat_metal = mats["metal"]
    mat_tire = mats["tire"]
    mat_rim = mats["rim"]
    mat_seat = mats["seat"]

    objs = []
    w_opts = {
        "base_tint": (0.86, 0.80, 0.76),
        "scorch_spots": scorch_spots or [(0.4, 0.9, 1.4, 0.9), (-0.5, 0.6, -1.3, 0.8)],
    }

    # --- A. Ladder chassis, axles, differential, leaf springs, exhaust ---
    bm_chassis = bmesh.new()
    for sx in (-0.42, 0.42):
        # Main longitudinal frame rail
        _add_box(bm_chassis, (sx, 0.34, 0.0), (0.075, 0.11, 3.98), bevel=0.01)
        # Leaf spring packs over rear axle
        _add_tube(bm_chassis, [(sx, 0.42, -1.70), (sx, 0.33, -1.25), (sx, 0.42, -0.80)], 0.028, 0.028, segs=6)
    for cz in (-1.85, -1.10, -0.30, 0.70, 1.85):
        _add_box(bm_chassis, (0.0, 0.34, cz), (0.82, 0.07, 0.07))
    # Rear solid axle & central differential pumpkin
    _add_cyl(bm_chassis, (0.0, 0.38, -1.25), 0.042, 0.042, 1.48, segs=10, axis='X')
    _add_cyl(bm_chassis, (0.0, 0.38, -1.25), 0.11, 0.11, 0.18, segs=10, axis='Z')
    # Front axle & skid plate
    _add_cyl(bm_chassis, (0.0, 0.38, 1.35), 0.038, 0.038, 1.44, segs=8, axis='X')
    _add_box(bm_chassis, (0.0, 0.30, 1.58), (0.68, 0.04, 0.45), rot_deg_g=(-20.0, 0.0, 0.0))
    # Exhaust pipe + muffler
    _add_tube(bm_chassis, [(0.26, 0.34, 0.85), (0.30, 0.28, -0.40), (0.34, 0.28, -1.85), (0.38, 0.24, -2.06)], 0.026, 0.024, segs=6)
    _add_cyl(bm_chassis, (0.30, 0.28, -0.55), 0.068, 0.068, 0.42, segs=10, axis='Z')
    # Engine block / radiator core glimpse under popped hood
    _add_box(bm_chassis, (0.0, 0.68, 1.38), (0.52, 0.36, 0.56), bevel=0.02)
    _add_box(bm_chassis, (0.0, 0.72, 1.88), (0.76, 0.38, 0.06))
    objs.append(_finalize_bm(f"{prefix}_Chassis", bm_chassis, mat_metal, uv_tile=1.4, weathering=w_opts, xf=xf))

    # --- B. 4 Off-road tires & recessed 5-spoke rims ---
    bm_tire = bmesh.new()
    bm_rim = bmesh.new()
    wheel_specs = [
        # (x, y, z, camber_deg, steer_deg, radius)
        (-0.78, 0.37,  1.35,  4.5, -14.0, 0.39),  # Front-left slightly flat & turned
        ( 0.78, 0.40,  1.35, -2.0, -10.0, 0.40),  # Front-right
        (-0.78, 0.40, -1.25,  1.5,   0.0, 0.40),  # Rear-left
        ( 0.78, 0.38, -1.25, -3.5,   2.0, 0.39),  # Rear-right
    ]
    for wx, wy, wz, camb, steer, wr in wheel_specs:
        _add_offroad_wheel(
            bm_tire, bm_rim, (wx, wy, wz),
            radius=wr, width=0.25, camber_deg=camb, steer_deg=steer,
            rad_segs=rad_segs, prof_segs=8, add_treads=hi,
        )
    objs.append(_finalize_bm(f"{prefix}_Tires", bm_tire, mat_tire, uv_tile=0.75, weathering={"base_tint": (0.78, 0.76, 0.74)}, xf=xf))
    objs.append(_finalize_bm(f"{prefix}_Rims", bm_rim, mat_rim, uv_tile=0.9, weathering={"base_tint": (0.72, 0.70, 0.68)}, xf=xf))

    # --- C. Sculpted front fenders, hood, grille, headlights, bumper & bullbar ---
    bm_body = bmesh.new()
    for side in (-1.0, 1.0):
        # Front fender with wheel arch around z=1.35, y=0.40
        _add_fender_arch_panel(
            bm_body, side, x_outer=side * 0.89,
            z_start=0.68, z_end=2.02, y_bot=0.44, y_top=1.04,
            z_wheel=1.35, y_wheel=0.40, r_arch=0.49,
            thickness=0.045, arch_segs=arch_segs, flare_out=0.055,
        )
        # Rear bed outer panel with wheel arch around z=-1.25, y=0.40
        _add_fender_arch_panel(
            bm_body, side, x_outer=side * 0.89,
            z_start=-2.02, z_end=-0.38, y_bot=0.44, y_top=1.06,
            z_wheel=-1.25, y_wheel=0.40, r_arch=0.49,
            thickness=0.045, arch_segs=arch_segs, flare_out=0.055,
        )
        # Rocker sill under doors
        _add_box(bm_body, (side * 0.84, 0.48, 0.16), (0.10, 0.12, 1.06), bevel=0.015)

    # Sculpted Hood (separate slightly popped/twisted panel with raised power bulge)
    bm_hood = bmesh.new()
    nx_h, nz_h = 10, 10
    hood_verts = []
    for iz in range(nz_h + 1):
        tz = float(iz) / float(nz_h)
        hz = 0.68 + tz * 1.32
        row = []
        for ix in range(nx_h + 1):
            tx = -1.0 + 2.0 * (float(ix) / float(nx_h))
            hx = tx * 0.84
            # Sloped forward + crown + central power bulge
            hy = 1.06 - tz * 0.09 + (1.0 - tx * tx) * 0.045
            if abs(tx) < 0.42 and 0.15 < tz < 0.85:
                bulge = math.cos((abs(tx) / 0.42) * math.pi * 0.5) * math.sin(((tz - 0.15) / 0.70) * math.pi)
                hy += bulge * 0.055
            # Slight wreck dent on front-right
            if tx > 0.2 and tz > 0.6:
                hy -= 0.035 * (tx - 0.2) * (tz - 0.6)
            row.append(bm_hood.verts.new(dc.g2b(hx, hy, hz)))
        hood_verts.append(row)
    for iz in range(nz_h):
        for ix in range(nx_h):
            bm_hood.faces.new((hood_verts[iz][ix], hood_verts[iz][ix + 1], hood_verts[iz + 1][ix + 1], hood_verts[iz + 1][ix]))
    bmesh.ops.solidify(bm_hood, geom=bm_hood.faces[:], thickness=0.032)
    # Pop hood slightly open & askew
    m_hood_pop = Matrix.Translation(dc.g2b(0.0, 0.04, 0.0)) @ dc.rot_g2b(-4.5, 1.5, 2.0).to_matrix().to_4x4()
    bmesh.ops.transform(bm_hood, matrix=m_hood_pop, verts=bm_hood.verts)
    tmp_h = bpy.data.meshes.new("_hood")
    bm_hood.to_mesh(tmp_h)
    bm_hood.free()
    bm_body.from_mesh(tmp_h)
    bpy.data.meshes.remove(tmp_h)

    # Front grille surround & headlight buckets
    _add_box(bm_body, (0.0, 0.58, 2.00), (1.72, 0.18, 0.08), bevel=0.015)  # Lower valence
    _add_box(bm_body, (0.0, 0.94, 2.00), (1.72, 0.07, 0.08), bevel=0.01)   # Upper header bar
    for side in (-1.0, 1.0):
        _add_box(bm_body, (side * 0.78, 0.76, 2.00), (0.18, 0.28, 0.08))   # Side headlight pods
        _add_box(bm_body, (side * 0.48, 0.76, 2.00), (0.06, 0.28, 0.08))   # Inner grille uprights

    # --- D. Hollow Passenger Cab (floor, firewall, rear wall, pillars, roof, doors) ---
    # Cab floor & rear wall
    _add_box(bm_body, (0.0, 0.46, 0.16), (1.58, 0.05, 1.02))
    _add_box(bm_body, (0.0, 0.76, 0.66), (1.56, 0.58, 0.06))  # Firewall
    _add_box(bm_body, (0.0, 0.74, -0.32), (1.68, 0.54, 0.06)) # Rear cab lower wall
    # Rear cab window frame pillars
    for side in (-1.0, 1.0):
        _add_box(bm_body, (side * 0.74, 1.24, -0.30), (0.16, 0.46, 0.08), bevel=0.01)
        # A-pillars (sloped windshield frame)
        _add_tube(bm_body, [(side * 0.80, 1.02, 0.64), (side * 0.73, 1.50, 0.34)], 0.042, 0.036, segs=6)
        # B-pillars
        _add_tube(bm_body, [(side * 0.80, 1.02, -0.28), (side * 0.74, 1.50, -0.28)], 0.045, 0.040, segs=6)
    # Windshield header & rear roof header
    _add_box(bm_body, (0.0, 1.50, 0.34), (1.50, 0.06, 0.08), bevel=0.01)
    # Dented cab roof
    _add_box(bm_body, (0.0, 1.53, 0.03), (1.52, 0.055, 0.68), rot_deg_g=(0.0, 0.0, -1.8), bevel=0.02)

    # Left & Right Sculpted Doors (left door ajar ~22 deg!)
    for side, ajar_deg in ((-1.0, 22.0), (1.0, -3.0)):
        bm_door = bmesh.new()
        # Door hinge at z = +0.62, x = side * 0.86
        _add_box(bm_door, (0.0, 0.76, -0.45), (0.065, 0.54, 0.90), bevel=0.018)
        # Upper window frame
        _add_tube(bm_door, [(0.0, 1.02, -0.04), (0.0, 1.47, -0.28)], 0.022, 0.020, segs=6)
        _add_tube(bm_door, [(0.0, 1.47, -0.28), (0.0, 1.47, -0.88), (0.0, 1.02, -0.88)], 0.020, 0.022, segs=6)
        # Side mirror
        _add_box(bm_door, (side * 0.14, 1.08, -0.14), (0.14, 0.10, 0.06), bevel=0.01)
        m_door = Matrix.Translation(dc.g2b(side * 0.86, 0.0, 0.62)) @ dc.rot_g2b(0.0, ajar_deg, 0.0).to_matrix().to_4x4()
        bmesh.ops.transform(bm_door, matrix=m_door, verts=bm_door.verts)
        tmp_d = bpy.data.meshes.new("_door")
        bm_door.to_mesh(tmp_d)
        bm_door.free()
        bm_body.from_mesh(tmp_d)
        bpy.data.meshes.remove(tmp_d)

    # --- E. Separate Open Pickup Bed (corrugated floor, inner wheel tubs, crooked tailgate) ---
    _add_box(bm_body, (0.0, 0.48, -1.20), (1.66, 0.05, 1.64))  # Bed floor
    _add_box(bm_body, (0.0, 0.78, -0.39), (1.66, 0.56, 0.05))  # Bed front bulkhead
    # Inner wheel tubs over rear tires
    for side in (-1.0, 1.0):
        _add_box(bm_body, (side * 0.68, 0.64, -1.25), (0.28, 0.28, 0.76), bevel=0.04, segs=2)
    # Corrugated bed floor ribs
    for ri in range(7):
        rx = -0.42 + float(ri) * 0.14
        _add_box(bm_body, (rx, 0.515, -1.20), (0.045, 0.025, 1.56))
    # Crooked half-dropped tailgate
    _add_box(bm_body, (0.0, 0.66, -2.22), (1.64, 0.48, 0.055), rot_deg_g=(52.0, 0.0, 4.0), bevel=0.015)

    objs.append(_finalize_bm(f"{prefix}_Body", bm_body, mat_body, uv_tile=1.6, weathering=w_opts, xf=xf))

    # --- F. Metal Hardware: slatted grille, headlight buckets, bumpers, bullbar, rollbar, roof rack ---
    bm_hw = bmesh.new()
    # Slatted grille bars
    for gi in range(5):
        gy = 0.68 + float(gi) * 0.045
        _add_box(bm_hw, (0.0, gy, 1.96), (0.76, 0.018, 0.03))
    # Dual circular headlight buckets
    for side in (-1.0, 1.0):
        _add_cyl(bm_hw, (side * 0.63, 0.78, 1.98), 0.105, 0.095, 0.08, segs=14, axis='Z')
    # Front bumper (slightly bent) + tubular bullbar
    _add_box(bm_hw, (0.0, 0.46, 2.11), (1.84, 0.14, 0.12), rot_deg_g=(0.0, -3.0, -2.0), bevel=0.015)
    _add_tube(bm_hw, [(-0.56, 0.50, 2.14), (-0.52, 0.94, 2.16), (0.52, 0.94, 2.16), (0.56, 0.50, 2.14)], 0.028, 0.028, segs=8)
    _add_tube(bm_hw, [(-0.52, 0.74, 2.15), (0.52, 0.74, 2.15)], 0.022, 0.022, segs=6)
    # Rear bumper
    _add_box(bm_hw, (0.0, 0.44, -2.08), (1.82, 0.14, 0.12), rot_deg_g=(0.0, 2.0, 1.5), bevel=0.015)
    # Roll bar in bed + 2 broken spotlight housings
    _add_tube(bm_hw, [(-0.70, 0.52, -0.52), (-0.64, 1.54, -0.52), (0.64, 1.54, -0.52), (0.70, 0.52, -0.52)], 0.036, 0.036, segs=8)
    for side in (-1.0, 1.0):
        _add_tube(bm_hw, [(side * 0.64, 1.48, -0.52), (side * 0.68, 0.96, -1.08)], 0.028, 0.028, segs=6)
        _add_cyl(bm_hw, (side * 0.32, 1.62, -0.50), 0.075, 0.055, 0.07, segs=10, axis='Z', rot_deg_g=(15.0 * side, 0.0, 10.0))
    # Roof rack
    _add_tube(bm_hw, [(-0.62, 1.59, 0.32), (0.62, 1.59, 0.32), (0.62, 1.59, -0.26), (-0.62, 1.59, -0.26), (-0.62, 1.59, 0.32)], 0.018, 0.018, segs=6)
    for rz in (0.16, 0.02, -0.12):
        _add_tube(bm_hw, [(-0.62, 1.59, rz), (0.62, 1.59, rz)], 0.014, 0.014, segs=6)
    # Rock sliders / side steps under cab doors
    for side in (-1.0, 1.0):
        _add_tube(bm_hw, [(side * 0.90, 0.36, 0.56), (side * 0.95, 0.36, 0.48), (side * 0.95, 0.36, -0.20), (side * 0.90, 0.36, -0.28)], 0.026, 0.026, segs=6)
    # Windshield wipers & door handles
    for wx in (-0.36, 0.24):
        _add_tube(bm_hw, [(wx, 1.03, 0.68), (wx + 0.34, 1.18, 0.56)], 0.008, 0.006, segs=4)
    # Tail-light housings & jerrycan in bed
    for side in (-1.0, 1.0):
        _add_box(bm_hw, (side * 0.85, 0.82, -2.01), (0.08, 0.22, 0.06), bevel=0.01)
    _add_box(bm_hw, (-0.44, 0.68, -0.68), (0.18, 0.36, 0.30), rot_deg_g=(0.0, 12.0, 8.0), bevel=0.02)

    objs.append(_finalize_bm(f"{prefix}_Hardware", bm_hw, mat_rust, uv_tile=1.2, weathering=w_opts, xf=xf))

    # --- G. Interior: Dashboard, Steering Wheel, Bucket Seats ---
    bm_int = bmesh.new()
    # Dashboard
    _add_box(bm_int, (0.0, 0.94, 0.52), (1.46, 0.20, 0.26), bevel=0.03)
    # Steering column + wheel
    _add_tube(bm_int, [(-0.38, 0.88, 0.52), (-0.38, 1.02, 0.34)], 0.025, 0.022, segs=6)
    # Steering wheel rim
    sw_pts = []
    for i in range(13):
        a = float(i) * (math.tau / 12.0)
        sw_pts.append((-0.38 + math.cos(a) * 0.16, 1.02 + math.sin(a) * 0.12, 0.33 - math.sin(a) * 0.10))
    _add_tube(bm_int, sw_pts, 0.016, 0.016, segs=6, cap=False)
    # 2 Contoured Bucket Seats
    for sx in (-0.38, 0.38):
        _add_box(bm_int, (sx, 0.60, 0.05), (0.46, 0.12, 0.46), bevel=0.04, segs=2)  # Cushion
        _add_box(bm_int, (sx, 0.90, -0.14), (0.44, 0.52, 0.11), rot_deg_g=(14.0, 0.0, 0.0), bevel=0.04, segs=2)  # Backrest
        _add_box(bm_int, (sx, 1.21, -0.20), (0.20, 0.15, 0.08), bevel=0.03)  # Headrest

    objs.append(_finalize_bm(f"{prefix}_Interior", bm_int, mat_seat, uv_tile=1.0, weathering={"base_tint": (0.65, 0.62, 0.58)}, xf=xf))
    return objs


def build_wrecked_pickup():
    dc.clear_scene()
    mats = {
        "body": make_cc0_pbr_mat("Pickup_Body_Rust", "rusty_painted_metal", tint=(0.95, 0.90, 0.85), roughness_mult=0.95, metallic=0.45),
        "rust": make_cc0_pbr_mat("Pickup_Hardware_Rust", "metal_plate_02", tint=(0.68, 0.62, 0.58), roughness_mult=0.88, metallic=0.80),
        "metal": make_cc0_pbr_mat("Pickup_Chassis_Metal", "rusty_metal_04", tint=(0.55, 0.52, 0.50), roughness_mult=0.85, metallic=0.85),
        "tire": dc.make_pbr_mat("Pickup_Tire_Rubber", "tire_tread.png", tint=(0.24, 0.24, 0.25), roughness=0.92, metallic=0.05),
        "rim": make_cc0_pbr_mat("Pickup_Rim_Steel", "metal_plate_02", tint=(0.70, 0.68, 0.66), roughness_mult=0.75, metallic=0.85),
        "seat": dc.make_pbr_mat("Pickup_Seat_Leather", "harness_leather.png", tint=(0.42, 0.30, 0.22), roughness=0.85, metallic=0.05),
    }
    _build_pickup_wreck("WreckedPickup", offset_g=(0.0, 0.0, 0.0), rot_deg_g=(0.0, 0.0, 0.0), detail="high", mats=mats)
    dc.export_glb(os.path.join(OUT_DIR, "wrecked_pickup.glb"))


# ---------------------------------------------------------------------------
# 2. Wreck Blockade (Mad-Max Roadblock)
# ---------------------------------------------------------------------------

def _add_jersey_barrier(bm_conc: bmesh.types.BMesh, bm_rebar: bmesh.types.BMesh, center_g, yaw_deg: float, seed: int = 0):
    """Authentic sloped Jersey concrete barrier with chipped top & exposed rebar."""
    rng = random.Random(seed)
    xf = _make_xf(center_g, (0.0, yaw_deg, 0.0))
    # Cross-section in (x, y) extruded along Z (-0.85 to +0.85)
    prof = [
        (-0.30, 0.00), (0.30, 0.00),
        ( 0.30, 0.10), (0.14, 0.32),
        ( 0.09, 0.86), (-0.09, 0.86),
        (-0.14, 0.32), (-0.30, 0.10),
    ]
    sub = bmesh.new()
    n_seg = 5
    rings = []
    for iz in range(n_seg + 1):
        tz = -0.82 + 1.64 * (float(iz) / float(n_seg))
        ring = []
        for px, py in prof:
            ny = py
            nx = px
            if py > 0.75 and rng.random() < 0.45:
                ny -= rng.uniform(0.03, 0.14)
                nx += rng.uniform(-0.02, 0.02)
            ring.append(sub.verts.new(xf @ dc.g2b(nx, ny, tz)))
        rings.append(ring)

    np = len(prof)
    for iz in range(n_seg):
        for ip in range(np):
            ipn = (ip + 1) % np
            sub.faces.new((rings[iz][ip], rings[iz][ipn], rings[iz + 1][ipn], rings[iz + 1][ip]))
    sub.faces.new(list(reversed(rings[0])))
    sub.faces.new(rings[-1])

    tmp = bpy.data.meshes.new("_jb")
    sub.to_mesh(tmp)
    sub.free()
    bm_conc.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)

    # Exposed bent rebar rods poking out of chipped top
    for ri in range(3):
        rz = -0.45 + float(ri) * 0.45 + rng.uniform(-0.1, 0.1)
        p0 = xf @ dc.g2b(rng.uniform(-0.04, 0.04), 0.74, rz)
        p1 = xf @ dc.g2b(rng.uniform(-0.12, 0.12), 1.02 + rng.uniform(0.0, 0.12), rz + rng.uniform(-0.08, 0.08))
        # Convert back to Godot for _add_tube
        _add_tube(bm_rebar, [(p0.x, p0.z, -p0.y), (p1.x, p1.z, -p1.y)], 0.014, 0.012, segs=5)


def _add_sandbag(bm: bmesh.types.BMesh, center_g, rot_deg_g=(0.0, 0.0, 0.0), scale=(0.24, 0.09, 0.38)):
    """Plump contoured burlap sandbag (NOT a flat box!)."""
    sub = bmesh.new()
    bmesh.ops.create_icosphere(sub, subdivisions=2, radius=1.0)
    sx, sy, sz = scale
    for v in sub.verts:
        # Flatten bottom, pinch ends slightly, bulge middle
        vx, vy, vz = v.co.x * sx, v.co.z * sy, -v.co.y * sz
        if vy < 0.0:
            vy *= 0.55
        pinch = max(0.35, 1.0 - (abs(vz) / sz) * 0.55)
        vy *= pinch
        v.co = dc.g2b(vx, vy, vz)
    xf = _make_xf(center_g, rot_deg_g)
    bmesh.ops.transform(sub, matrix=xf, verts=sub.verts)
    tmp = bpy.data.meshes.new("_sb")
    sub.to_mesh(tmp)
    sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def _add_oil_drum(bm: bmesh.types.BMesh, center_g, rot_deg_g=(0.0, 0.0, 0.0), dent: float = 0.0):
    """Realistic 55-gallon steel oil drum with rolling ribs."""
    sub = bmesh.new()
    segs = 14
    heights = [0.0, 0.04, 0.28, 0.30, 0.32, 0.58, 0.60, 0.62, 0.86, 0.90]
    radii =   [0.29, 0.285, 0.285, 0.305, 0.285, 0.285, 0.305, 0.285, 0.285, 0.295]
    rings = []
    for h, r in zip(heights, radii):
        ring = []
        for s in range(segs):
            ang = float(s) * (math.tau / float(segs))
            rr = r
            if dent > 0.0 and 0.2 < h < 0.7 and math.cos(ang) > 0.3:
                rr -= dent * (math.cos(ang) - 0.3) * math.sin((h - 0.2) / 0.5 * math.pi)
            ring.append(sub.verts.new(dc.g2b(math.cos(ang) * rr, h - 0.45, math.sin(ang) * rr)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            sub.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    sub.faces.new(list(reversed(rings[0])))
    sub.faces.new(rings[-1])
    bmesh.ops.transform(sub, matrix=_make_xf(center_g, rot_deg_g), verts=sub.verts)
    tmp = bpy.data.meshes.new("_drm")
    sub.to_mesh(tmp)
    sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def _add_barbed_wire_coil(bm: bmesh.types.BMesh, start_g, end_g, radius: float = 0.26, turns: int = 9):
    """Helical coil of concertina barbed wire."""
    pts = []
    steps = turns * 12
    p0 = Vector(start_g)
    p1 = Vector(end_g)
    axis = (p1 - p0).normalized()
    ref = Vector((0.0, 1.0, 0.0)) if abs(axis.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = axis.cross(ref).normalized()
    v = axis.cross(u).normalized()
    for i in range(steps + 1):
        t = float(i) / float(steps)
        ang = t * float(turns) * math.tau
        c = p0.lerp(p1, t) + (u * math.cos(ang) + v * math.sin(ang)) * radius
        pts.append((c.x, c.y, c.z))
    _add_tube(bm, pts, 0.011, 0.011, segs=5, cap=False)


def build_wreck_blockade():
    dc.clear_scene()
    mats = {
        "body": make_cc0_pbr_mat("Blockade_Pickup_Rust", "rusty_painted_metal", tint=(0.92, 0.88, 0.84), roughness_mult=0.95, metallic=0.45),
        "rust": make_cc0_pbr_mat("Blockade_Hardware_Rust", "metal_plate_02", tint=(0.64, 0.58, 0.54), roughness_mult=0.90, metallic=0.78),
        "metal": make_cc0_pbr_mat("Blockade_Chassis_Metal", "rusty_metal_04", tint=(0.52, 0.50, 0.48), roughness_mult=0.88, metallic=0.85),
        "tire": dc.make_pbr_mat("Blockade_Tire_Rubber", "tire_tread.png", tint=(0.22, 0.22, 0.24), roughness=0.92, metallic=0.05),
        "rim": make_cc0_pbr_mat("Blockade_Rim_Steel", "metal_plate_02", tint=(0.64, 0.62, 0.60), roughness_mult=0.78, metallic=0.85),
        "seat": dc.make_pbr_mat("Blockade_Seat_Leather", "harness_leather.png", tint=(0.38, 0.28, 0.20), roughness=0.85, metallic=0.05),
    }
    mat_conc = dc.make_pbr_mat("Blockade_Concrete", "bunker_concrete.png", tint=(0.76, 0.74, 0.70), roughness=0.92, metallic=0.02)
    mat_burlap = dc.make_pbr_mat("Blockade_Sandbag", "sandbag_burlap.png", tint=(0.78, 0.70, 0.56), roughness=0.95, metallic=0.0)
    mat_drum = make_cc0_pbr_mat("Blockade_OilDrum", "green_metal_rust", tint=(0.88, 0.84, 0.80), roughness_mult=0.92, metallic=0.55)
    mat_sedan = make_cc0_pbr_mat("Blockade_Sedan_Burned", "blue_metal_plate", tint=(0.74, 0.74, 0.78), roughness_mult=0.95, metallic=0.60)

    # 1. Left side: Crashed rusted pickup wreck angled across road
    _build_pickup_wreck(
        "BlockadePickup",
        offset_g=(-1.25, 0.0, 0.05),
        rot_deg_g=(-3.0, 34.0, -4.0),
        detail="high",
        mats=mats,
        scorch_spots=[(-1.0, 0.8, 1.0, 1.2)],
    )

    # 2. Right side: Overturned/crushed burned sedan chassis + welded armor scrap
    xf_sed = _make_xf((1.45, 0.68, -0.15), (8.0, -26.0, 118.0))
    bm_sed = bmesh.new()
    # Sedan body shell (hood, cabin, trunk)
    _add_box(bm_sed, (0.0, 0.52, 0.0), (1.72, 0.42, 3.85), bevel=0.06, segs=2)
    _add_box(bm_sed, (0.0, 0.98, -0.15), (1.46, 0.52, 1.65), bevel=0.06, segs=2)
    # Welded Mad-Max spiked armor plates on side
    _add_box(bm_sed, (-0.90, 0.62, 0.15), (0.05, 0.48, 1.55), rot_deg_g=(0.0, 0.0, 6.0))
    for si in range(5):
        _add_cyl(bm_sed, (-0.94, 0.62, -0.45 + float(si) * 0.30), 0.035, 0.005, 0.22, segs=6, axis='X')
    # Exposed chassis rails underneath
    for sx in (-0.42, 0.42):
        _add_box(bm_sed, (sx, 0.28, 0.0), (0.08, 0.09, 3.60))
    _finalize_bm("Blockade_Sedan", bm_sed, mat_sedan, uv_tile=1.6, weathering={"base_tint": (0.65, 0.60, 0.56), "scorch_spots": [(1.4, 0.7, -0.1, 1.8)]}, xf=xf_sed)

    bm_sed_t = bmesh.new()
    bm_sed_r = bmesh.new()
    for wx, wy, wz in [(-0.76, 0.34, 1.15), (0.76, 0.34, 1.15), (-0.76, 0.34, -1.15), (0.76, 0.34, -1.15)]:
        _add_offroad_wheel(bm_sed_t, bm_sed_r, (wx, wy, wz), radius=0.33, width=0.21, rad_segs=16, prof_segs=8, add_treads=True)
    _finalize_bm("Blockade_SedanTires", bm_sed_t, mats["tire"], uv_tile=0.7, xf=xf_sed)
    _finalize_bm("Blockade_SedanRims", bm_sed_r, mats["rim"], uv_tile=0.8, xf=xf_sed)

    # 3. 3 Cracked Concrete Jersey Barriers + Exposed Rebar
    bm_conc = bmesh.new()
    bm_rebar = bmesh.new()
    _add_jersey_barrier(bm_conc, bm_rebar, (-0.15, 0.0, 0.85), yaw_deg=12.0, seed=11)
    _add_jersey_barrier(bm_conc, bm_rebar, (1.55, 0.0, 0.72), yaw_deg=-18.0, seed=22)
    _add_jersey_barrier(bm_conc, bm_rebar, (-1.95, 0.0, -0.85), yaw_deg=42.0, seed=33)
    _finalize_bm("Blockade_JerseyBarriers", bm_conc, mat_conc, uv_tile=1.4, weathering={"base_tint": (0.85, 0.82, 0.78)})

    # 4. Stacked Burlap Sandbags
    bm_bags = bmesh.new()
    bag_locs = [
        (0.55, 0.09, 0.85, 8.0), (0.95, 0.09, 0.90, -12.0), (0.75, 0.25, 0.87, 3.0),
        (0.15, 0.90, 0.85, 18.0), (-0.35, 0.90, 0.82, -10.0),
        (1.35, 0.09, 1.05, 25.0), (1.75, 0.09, 1.00, -15.0), (1.55, 0.25, 1.02, 5.0),
        (-0.85, 0.09, -0.78, 32.0), (-1.25, 0.09, -0.92, 15.0), (-1.05, 0.25, -0.85, -8.0),
        (0.55, 0.09, 1.25, 4.0), (0.95, 0.09, 1.28, -6.0), (0.75, 0.25, 1.26, 12.0),
        (0.75, 0.41, 1.06, -4.0),
    ]
    for bx, by, bz, byaw in bag_locs:
        _add_sandbag(bm_bags, (bx, by, bz), (0.0, byaw, 0.0))
    _finalize_bm("Blockade_Sandbags", bm_bags, mat_burlap, uv_tile=0.7, weathering={"base_tint": (0.86, 0.82, 0.74)})

    # 5. Rusted Oil Drums
    bm_drums = bmesh.new()
    _add_oil_drum(bm_drums, (2.25, 0.45, 0.25), (0.0, 15.0, 0.0), dent=0.05)
    _add_oil_drum(bm_drums, (2.15, 0.29, -0.45), (90.0, 35.0, 0.0), dent=0.08)
    _add_oil_drum(bm_drums, (-2.35, 0.45, 0.40), (0.0, -25.0, 4.0), dent=0.04)
    _finalize_bm("Blockade_OilDrums", bm_drums, mat_drum, uv_tile=1.2, weathering={"base_tint": (0.78, 0.74, 0.70)})

    # 6. Coils of Barbed Wire (merged with rebar for efficiency)
    _add_barbed_wire_coil(bm_rebar, (-0.75, 1.05, 0.82), (0.75, 1.05, 0.92), radius=0.22, turns=9)
    _add_barbed_wire_coil(bm_rebar, (0.90, 1.02, 0.88), (2.20, 0.96, 0.55), radius=0.24, turns=9)
    _add_barbed_wire_coil(bm_rebar, (-2.30, 0.98, -0.95), (-1.20, 0.98, -0.45), radius=0.22, turns=7)
    _finalize_bm("Blockade_BarbedWire_Rebar", bm_rebar, mats["metal"], uv_tile=0.8, weathering={"base_tint": (0.68, 0.66, 0.64)})

    dc.export_glb(os.path.join(OUT_DIR, "wreck_blockade.glb"))


# ---------------------------------------------------------------------------
# 3 & 4. Anatomical Human Skull & Cyborg Skull
# ---------------------------------------------------------------------------

def _sculpt_anatomical_cranium(mat_bone, scale_f: float, y_lift: float, subdivs: int = 3):
    """High-res anatomical cranium adapted from build_skull_drone.py."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivs, radius=0.40)

    for v in bm.verts:
        gx, gy, gz = v.co.x, v.co.z, -v.co.y
        gx *= 0.90
        gy *= 1.02
        gz *= 1.18

        if gz > 0.05 and gy < 0.06:
            t_face = min(1.0, (0.06 - gy) / 0.35)
            gx *= (1.0 - 0.30 * t_face)

        if abs(gx) > 0.20 and -0.04 < gy < 0.24 and 0.02 < gz < 0.28:
            t_temp = math.sin(min(1.0, (gz - 0.02) / 0.26) * math.pi) * math.sin(min(1.0, (gy + 0.04) / 0.28) * math.pi)
            gx -= math.copysign(0.055 * t_temp, gx)

        if gz < -0.15 and -0.15 < gy < 0.16:
            occ = max(0.0, 1.0 - ((gy - 0.02) / 0.18) ** 2) * max(0.0, (-gz - 0.15) / 0.32)
            gz -= occ * 0.05

        if gz > 0.18 and 0.10 < gy < 0.21 and abs(gx) < 0.26:
            brow = math.cos((abs(gx) / 0.26) * (math.pi * 0.5)) * math.sin(min(1.0, (gy - 0.10) / 0.11) * math.pi)
            gz += brow * 0.055

        if gz > 0.15:
            for sx in (-0.155, 0.155):
                dx = (gx - sx) / 0.115
                dy = (gy - 0.055) / 0.095
                d2 = dx * dx + dy * dy
                if d2 < 1.0:
                    depth = (1.0 - d2) ** 1.25
                    gz -= depth * 0.155

        if gz > 0.05 and -0.10 < gy < 0.03 and 0.12 < abs(gx) < 0.34:
            cheek = math.sin(min(1.0, (abs(gx) - 0.12) / 0.22) * math.pi) * math.sin(min(1.0, (gy + 0.10) / 0.13) * math.pi)
            gx += math.copysign(0.045 * cheek, gx)
            gz += 0.042 * cheek

        if gz > 0.02 and -0.22 < gy < -0.06 and 0.10 < abs(gx) < 0.28:
            sub_c = math.sin(min(1.0, (abs(gx) - 0.10) / 0.18) * math.pi) * math.sin(min(1.0, (gy + 0.22) / 0.16) * math.pi)
            gx -= math.copysign(0.05 * sub_c, gx)

        if gz > 0.22:
            if 0.01 < gy < 0.11 and abs(gx) < 0.045:
                nb = (1.0 - abs(gx) / 0.045) * math.sin(min(1.0, (gy - 0.01) / 0.10) * math.pi)
                gz += nb * 0.035
            nx = gx / 0.062
            ny = (gy + 0.055) / 0.085
            nd2 = nx * nx + ny * ny
            if nd2 < 1.0 and gy < 0.03:
                septum = max(0.0, 1.0 - abs(gx) / 0.014) * 0.45
                gz -= ((1.0 - nd2) * (1.0 - septum)) * 0.13

        if gz > 0.14 and -0.20 < gy < -0.08 and abs(gx) < 0.17:
            maxilla = math.cos((abs(gx) / 0.17) * (math.pi * 0.5)) * math.sin(min(1.0, (gy + 0.20) / 0.12) * math.pi)
            gz += maxilla * 0.075

        if gy < -0.18:
            gy = -0.18 + (gy + 0.18) * 0.28

        suture = math.sin(gx * 26.0 + gz * 12.0) * math.cos(gy * 22.0) * 0.003
        gz += suture

        gy += 0.12
        v.co = dc.g2b(gx * scale_f, gy * scale_f + y_lift, gz * scale_f)

    # 10 Upper teeth along alveolar arch
    for ti in range(10):
        ang = -0.58 + (float(ti) / 9.0) * 1.16
        tx = math.sin(ang) * 0.135 * scale_f
        tz = (0.255 + math.cos(ang) * 0.125) * scale_f
        ty = -0.095 * scale_f + y_lift
        t_h = (0.042 if abs(ti - 4.5) < 2.0 else 0.036) * scale_f
        t_r = (0.015 if abs(ti - 4.5) < 1.5 else 0.013) * scale_f
        mat_t = Matrix.Translation(dc.g2b(tx, ty, tz)) @ Matrix.Diagonal((t_r, t_r * 0.85, t_h, 1.0))
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=mat_t)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("Cranium_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Cranium", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bone)
    _smooth_obj(obj)
    dc.apply_box_uv(obj, 0.15)

    # Anatomical vertex-color shading (orbits, nasal cavity, base AO)
    col_attr = mesh.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    verts = mesh.vertices
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            bco = verts[mesh.loops[li].vertex_index].co
            gx = bco.x / scale_f
            gy = (bco.z - y_lift) / scale_f
            gz = -bco.y / scale_f
            r, g, b = 0.85, 0.80, 0.70
            for sx in (-0.155, 0.155):
                d_eye = math.sqrt(((gx - sx) / 0.115) ** 2 + ((gy - 0.175) / 0.095) ** 2)
                if d_eye < 1.0 and gz > 0.16:
                    w = (1.0 - d_eye) ** 0.9
                    r *= (1.0 - w * 0.78)
                    g *= (1.0 - w * 0.82)
                    b *= (1.0 - w * 0.82)
            d_nose = math.sqrt((gx / 0.062) ** 2 + ((gy - 0.065) / 0.085) ** 2)
            if d_nose < 1.0 and gz > 0.22:
                w = (1.0 - d_nose) ** 0.9
                r *= (1.0 - w * 0.85)
                g *= (1.0 - w * 0.88)
                b *= (1.0 - w * 0.88)
            if gy < 0.0:
                ao = max(0.40, 1.0 + gy * 1.3)
                r *= ao
                g *= ao
                b *= ao
            col_attr.data[li].color = (max(0.03, r), max(0.03, g), max(0.03, b), 1.0)
    return obj


def _build_bone_mandible(mat_bone, scale_f: float, y_lift: float):
    """Anatomical human bone mandible with chin prominence, rami, and 8 lower teeth."""
    bm = bmesh.new()
    arch_pts = []
    for i in range(11):
        t = -1.0 + 2.0 * (float(i) / 10.0)
        ang = t * 1.25
        lx = math.sin(ang) * 0.145 * scale_f
        lz = (0.08 + math.cos(ang) * 0.24) * scale_f
        ly = (-0.16 - math.cos(ang) * 0.035 + (abs(t) ** 2) * 0.12) * scale_f + y_lift
        arch_pts.append((lx, ly, lz))
    _add_tube(bm, arch_pts, 0.028 * scale_f, 0.028 * scale_f, segs=8)

    # Chin mental protuberance
    m_chin = Matrix.Translation(dc.g2b(0.0, -0.195 * scale_f + y_lift, 0.32 * scale_f)) @ Matrix.Diagonal((0.085 * scale_f, 0.048 * scale_f, 0.045 * scale_f, 1.0))
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=m_chin)

    # Ascending rami up to TMJ
    for side in (-1.0, 1.0):
        _add_tube(bm, [(side * 0.155 * scale_f, -0.02 * scale_f + y_lift, 0.04 * scale_f), (side * 0.14 * scale_f, -0.14 * scale_f + y_lift, 0.16 * scale_f)], 0.024 * scale_f, 0.028 * scale_f, segs=6)

    # 8 Lower teeth
    for ti in range(8):
        ang = -0.55 + (float(ti) / 7.0) * 1.10
        tx = math.sin(ang) * 0.12 * scale_f
        tz = (0.205 + math.cos(ang) * 0.12) * scale_f
        ty = -0.145 * scale_f + y_lift
        m_tooth = Matrix.Translation(dc.g2b(tx, ty, tz)) @ Matrix.Diagonal((0.012 * scale_f, 0.011 * scale_f, 0.032 * scale_f, 1.0))
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=m_tooth)

    return _finalize_bm("Mandible", bm, mat_bone, uv_tile=0.15, weathering={"base_tint": (0.82, 0.77, 0.67), "ground_ao": False})


def build_prop_skull_human():
    dc.clear_scene()
    mat_bone = dc.make_pbr_mat("Human_Skull_Bone", "skull_bone.png", tint=(0.86, 0.80, 0.70), roughness=0.75, metallic=0.05)
    # ~0.22m tall resting on y=0
    scale_f = 0.295
    y_lift = 0.072
    _sculpt_anatomical_cranium(mat_bone, scale_f=scale_f, y_lift=y_lift, subdivs=4)
    _build_bone_mandible(mat_bone, scale_f=scale_f, y_lift=y_lift)
    dc.export_glb(os.path.join(OUT_DIR, "prop_skull_human.glb"))


def build_prop_skull_cyborg():
    dc.clear_scene()
    mat_bone = dc.make_pbr_mat("Cyborg_Skull_Bone", "skull_bone.png", tint=(0.82, 0.76, 0.66), roughness=0.72, metallic=0.08)
    mat_rivets = dc.make_pbr_mat("Cyborg_Cowl", "plane_rivets.png", tint=(0.40, 0.42, 0.46), roughness=0.38, metallic=0.88)
    mat_metal = dc.make_pbr_mat("Cyborg_Metal", "blued_metal.png", tint=(0.34, 0.36, 0.40), roughness=0.32, metallic=0.92)
    mat_circuit = dc.make_pbr_mat("Cyborg_Circuit", "cyber_circuit.png", tint=(0.36, 0.46, 0.50), roughness=0.30, metallic=0.75, emission=(0.9, 0.15, 0.10), emission_strength=0.6)
    mat_eye = dc.make_pbr_mat("Cyborg_Eye_Red", "", tint=(1.0, 0.10, 0.10), roughness=0.15, metallic=0.1, emission=(1.0, 0.12, 0.12), emission_strength=3.5)

    # ~0.24m tall resting on y=0
    scale_f = 0.32
    y_lift = 0.078
    _sculpt_anatomical_cranium(mat_bone, scale_f=scale_f, y_lift=y_lift, subdivs=4)
    _build_bone_mandible(mat_bone, scale_f=scale_f, y_lift=y_lift)

    # 1. Riveted Cranial Armor Cowl
    bm_cowl = bmesh.new()
    bmesh.ops.create_icosphere(bm_cowl, subdivisions=4, radius=0.415)
    keep_faces = []
    for f in bm_cowl.faces:
        c = f.calc_center_median()
        gx, gy, gz = c.x, c.z, -c.y
        if gy > 0.14 and gz < 0.18:
            keep_faces.append(f)
    del_faces = [f for f in bm_cowl.faces if f not in keep_faces]
    bmesh.ops.delete(bm_cowl, geom=del_faces, context='FACES')
    for v in bm_cowl.verts:
        gx = v.co.x * 0.92 * scale_f
        gy = (v.co.z * 1.03 + 0.12) * scale_f + y_lift
        gz = -v.co.y * 1.19 * scale_f
        v.co = dc.g2b(gx, gy, gz)
    bmesh.ops.solidify(bm_cowl, geom=bm_cowl.faces[:], thickness=0.022 * scale_f)
    _finalize_bm("Cyborg_Cowl", bm_cowl, mat_rivets, uv_tile=0.15, weathering={"base_tint": (0.74, 0.76, 0.78), "ground_ao": False})

    # 2. Hex rivets + Left Ocular Shutter Bezel
    bm_hw = bmesh.new()
    for ri in range(9):
        ang = -0.9 + float(ri) * (1.8 / 8.0)
        rx = math.sin(ang) * 0.34 * scale_f
        rz = (-0.05 + math.cos(ang) * 0.22 - 0.15) * scale_f
        ry = (0.28 + math.cos(ang * 0.8) * 0.08) * scale_f + y_lift
        m_r = Matrix.Translation(dc.g2b(rx, ry, rz)) @ Matrix.Scale(0.016 * scale_f, 4)
        bmesh.ops.create_icosphere(bm_hw, subdivisions=1, radius=1.0, matrix=m_r)

    m_bez = Matrix.Translation(dc.g2b(-0.155 * scale_f, 0.175 * scale_f + y_lift, 0.325 * scale_f)) @ Matrix.Rotation(math.radians(90.0), 4, 'X')
    bmesh.ops.create_cone(bm_hw, cap_ends=True, cap_tris=False, segments=14, radius1=0.095 * scale_f, radius2=0.082 * scale_f, depth=0.11 * scale_f, matrix=m_bez)
    _finalize_bm("Cyborg_Hardware", bm_hw, mat_metal, uv_tile=0.15, weathering={"base_tint": (0.78, 0.80, 0.84), "ground_ao": False})

    # 3. Temple circuit implants
    bm_circ = bmesh.new()
    for sx in (-1.0, 1.0):
        m_c = Matrix.Translation(dc.g2b(sx * 0.325 * scale_f, 0.16 * scale_f + y_lift, 0.06 * scale_f)) @ Matrix.Diagonal((0.035 * scale_f, 0.11 * scale_f, 0.075 * scale_f, 1.0))
        bmesh.ops.create_icosphere(bm_circ, subdivisions=2, radius=1.0, matrix=m_c)
    _finalize_bm("Cyborg_Circuits", bm_circ, mat_circuit, uv_tile=0.10, weathering={"base_tint": (0.85, 0.85, 0.88), "ground_ao": False})

    # 4. Glowing crimson ocular scanner lens
    bm_eye = bmesh.new()
    m_eye = Matrix.Translation(dc.g2b(-0.155 * scale_f, 0.175 * scale_f + y_lift, 0.375 * scale_f)) @ Matrix.Diagonal((0.062 * scale_f, 0.062 * scale_f, 0.045 * scale_f, 1.0))
    bmesh.ops.create_icosphere(bm_eye, subdivisions=2, radius=1.0, matrix=m_eye)
    _finalize_bm("Cyborg_EyeSensor", bm_eye, mat_eye, uv_tile=0.1, weathering={"base_tint": (1.0, 1.0, 1.0), "ground_ao": False})

    dc.export_glb(os.path.join(OUT_DIR, "prop_skull_cyborg.glb"))


# ---------------------------------------------------------------------------
# 5. Oasis Tent (Draped Bedouin Shade Tent + Rug + Samovar + Tea Table + Cushions)
# ---------------------------------------------------------------------------

def build_oasis_tent():
    dc.clear_scene()
    mat_pole = dc.make_pbr_mat("Tent_Poles", "palm_bark.png", tint=(0.68, 0.54, 0.40), roughness=0.90, metallic=0.0)
    mat_wood = dc.make_pbr_mat("Tent_TeaTable", "walnut_wood.png", tint=(0.72, 0.52, 0.36), roughness=0.58, metallic=0.05)
    mat_canvas = dc.make_pbr_mat("Tent_Canvas", "canopy_canvas.png", tint=(0.88, 0.80, 0.66), roughness=0.92, metallic=0.0)
    mat_rug = dc.make_pbr_mat("Tent_Rug", "sandbag_burlap.png", tint=(0.74, 0.26, 0.20), roughness=0.94, metallic=0.0)
    mat_cushion = dc.make_pbr_mat("Tent_Cushion", "harness_leather.png", tint=(0.72, 0.36, 0.24), roughness=0.82, metallic=0.0)
    mat_brass = dc.make_pbr_mat("Tent_Samovar_Brass", "", tint=(0.88, 0.68, 0.28), roughness=0.26, metallic=0.92)
    mat_rope = dc.make_pbr_mat("Tent_Rope", "sandbag_burlap.png", tint=(0.62, 0.54, 0.40), roughness=0.95, metallic=0.0)

    # 1. 4 Gnarled Timber Poles + Ridge Pole
    bm_poles = bmesh.new()
    # Corner poles slightly splayed outward with organic gnarl
    corners = [
        ((-1.65, 0.0, -1.35), (-1.45, 1.85, -1.18)),
        (( 1.65, 0.0, -1.35), ( 1.45, 1.85, -1.18)),
        ((-1.65, 0.0,  1.35), (-1.45, 1.85,  1.18)),
        (( 1.65, 0.0,  1.35), ( 1.45, 1.85,  1.18)),
    ]
    for (bx, by, bz), (tx, ty, tz) in corners:
        mx = (bx + tx) * 0.5 + 0.05 * math.sin(bx * 2.0)
        my = (by + ty) * 0.5
        mz = (bz + tz) * 0.5 + 0.04 * math.cos(bz * 2.0)
        _add_tube(bm_poles, [(bx, by, bz), (mx, my, mz), (tx, ty, tz)], 0.052, 0.040, segs=8)
    # Central ridge pole supported by 2 tall center posts
    _add_tube(bm_poles, [(-1.55, 0.0, 0.0), (-1.52, 2.38, 0.0)], 0.056, 0.044, segs=8)
    _add_tube(bm_poles, [( 1.55, 0.0, 0.0), ( 1.52, 2.38, 0.0)], 0.056, 0.044, segs=8)
    _add_tube(bm_poles, [(-1.75, 2.36, 0.0), (0.0, 2.39, 0.0), (1.75, 2.36, 0.0)], 0.046, 0.046, segs=8)
    _finalize_bm("Tent_Poles", bm_poles, mat_pole, uv_tile=0.8, weathering={"base_tint": (0.84, 0.78, 0.72)})

    # 2. Sagging Catenary Cloth Canopy + Draped Side Flaps
    bm_can = bmesh.new()
    nx_c, nz_c = 22, 18
    grid = []
    for iz in range(nz_c + 1):
        tz = -1.0 + 2.0 * (float(iz) / float(nz_c))  # -1 (back) to +1 (front)
        row = []
        for ix in range(nx_c + 1):
            tx = -1.0 + 2.0 * (float(ix) / float(nx_c))
            cx = tx * 1.58
            cz = tz * 1.32
            # Peak at ridge (cz=0) = 2.38, eaves (|cz|=1.32) = 1.85
            t_abs = abs(tz)
            base_y = 2.38 * (1.0 - t_abs) + 1.85 * t_abs
            # Catenary sag between ridge and eaves, plus subtle sag between end poles
            sag = math.sin(t_abs * math.pi) * 0.14
            end_sag = (1.0 - tx * tx) * 0.08 * t_abs
            cy = base_y - sag - end_sag + math.sin(tx * 6.0 + tz * 4.0) * 0.015
            row.append(bm_can.verts.new(dc.g2b(cx, cy, cz)))
        grid.append(row)

    for iz in range(nz_c):
        for ix in range(nx_c):
            bm_can.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))

    # Draped rear & side valance flaps hanging from eaves
    for flap_z, flap_dir in ((-1.32, -1.0), (1.32, 1.0)):
        n_rows = 4 if flap_dir < 0 else 2  # Deeper rear drape, shorter front valance
        drop_h = 0.85 if flap_dir < 0 else 0.34
        f_rows = []
        for ir in range(n_rows + 1):
            tr = float(ir) / float(n_rows)
            frow = []
            for ix in range(nx_c + 1):
                tx = -1.0 + 2.0 * (float(ix) / float(nx_c))
                fx = tx * 1.58
                fy = 1.85 - tr * drop_h + math.sin(tx * 9.0) * 0.03 * tr
                fz = flap_z + flap_dir * (0.06 * tr + math.sin(tx * 7.0) * 0.025 * tr)
                frow.append(bm_can.verts.new(dc.g2b(fx, fy, fz)))
            f_rows.append(frow)
        for ir in range(n_rows):
            for ix in range(nx_c):
                bm_can.faces.new((f_rows[ir][ix], f_rows[ir][ix + 1], f_rows[ir + 1][ix + 1], f_rows[ir + 1][ix]))

    bmesh.ops.solidify(bm_can, geom=bm_can.faces[:], thickness=0.018)
    _finalize_bm("Tent_Canopy", bm_can, mat_canvas, uv_tile=1.4, weathering={"base_tint": (0.92, 0.86, 0.76), "ground_ao": False})

    # 3. Guy-ropes & Ground Stakes
    bm_rope = bmesh.new()
    stakes = [
        ((-1.45, 1.85, -1.18), (-2.15, 0.0, -1.85)),
        (( 1.45, 1.85, -1.18), ( 2.15, 0.0, -1.85)),
        ((-1.45, 1.85,  1.18), (-2.15, 0.0,  1.85)),
        (( 1.45, 1.85,  1.18), ( 2.15, 0.0,  1.85)),
        ((-1.52, 2.38,  0.0),  (-2.35, 0.0,  0.0)),
        (( 1.52, 2.38,  0.0),  ( 2.35, 0.0,  0.0)),
    ]
    for p_top, p_bot in stakes:
        _add_tube(bm_rope, [p_top, p_bot], 0.010, 0.010, segs=5)
        _add_tube(bm_rope, [(p_bot[0], -0.02, p_bot[2]), (p_bot[0] * 1.03, 0.14, p_bot[2] * 1.03)], 0.022, 0.016, segs=5)
    _finalize_bm("Tent_RopesAndStakes", bm_rope, mat_rope, uv_tile=0.5, weathering={"base_tint": (0.78, 0.72, 0.60)})

    # 4. Woven Rug Underneath (contoured cloth sheet, NOT a flat box)
    bm_rug = bmesh.new()
    rx_n, rz_n = 10, 8
    r_grid = []
    for iz in range(rz_n + 1):
        tz = -1.0 + 2.0 * (float(iz) / float(rz_n))
        rrow = []
        for ix in range(rx_n + 1):
            tx = -1.0 + 2.0 * (float(ix) / float(rx_n))
            rx = tx * 1.25
            rz = tz * 0.95
            ry = 0.018 + 0.008 * math.sin(rx * 5.0 + rz * 4.0)
            rrow.append(bm_rug.verts.new(dc.g2b(rx, ry, rz)))
        r_grid.append(rrow)
    for iz in range(rz_n):
        for ix in range(rx_n):
            bm_rug.faces.new((r_grid[iz][ix], r_grid[iz][ix + 1], r_grid[iz + 1][ix + 1], r_grid[iz + 1][ix]))
    bmesh.ops.solidify(bm_rug, geom=bm_rug.faces[:], thickness=0.014)
    _finalize_bm("Tent_WovenRug", bm_rug, mat_rug, uv_tile=0.9, weathering={"base_tint": (0.90, 0.84, 0.78)})

    # 5. Low Wooden Tea Table
    bm_tbl = bmesh.new()
    _add_cyl(bm_tbl, (0.0, 0.30, 0.05), 0.38, 0.38, 0.035, segs=12, axis='Y')
    for li in range(4):
        ang = float(li) * (math.tau / 4.0) + 0.4
        lx = math.cos(ang) * 0.24
        lz = 0.05 + math.sin(ang) * 0.24
        _add_tube(bm_tbl, [(lx * 1.1, 0.0, lz * 1.1), (lx, 0.29, lz)], 0.024, 0.020, segs=6)
    _finalize_bm("Tent_TeaTable", bm_tbl, mat_wood, uv_tile=0.7, weathering={"base_tint": (0.86, 0.80, 0.74)})

    # 6. Brass Samovar / Teapot + 2 Tea Cups on Table
    bm_sam = bmesh.new()
    # Samovar lathe profile (center at (0.02, 0.32, 0.05))
    sam_prof = [
        (0.08, 0.00), (0.06, 0.03), (0.04, 0.06), (0.11, 0.14),
        (0.11, 0.22), (0.05, 0.29), (0.07, 0.32), (0.05, 0.35), (0.015, 0.40),
    ]
    segs_s = 14
    s_rings = []
    for sr, sh in sam_prof:
        ring = []
        for s in range(segs_s):
            a = float(s) * (math.tau / float(segs_s))
            ring.append(bm_sam.verts.new(dc.g2b(0.02 + math.cos(a) * sr, 0.32 + sh, 0.05 + math.sin(a) * sr)))
        s_rings.append(ring)
    for i in range(len(s_rings) - 1):
        for s in range(segs_s):
            sn = (s + 1) % segs_s
            bm_sam.faces.new((s_rings[i][s], s_rings[i][sn], s_rings[i + 1][sn], s_rings[i + 1][s]))
    bm_sam.faces.new(s_rings[-1])
    # Spout & curved handle
    _add_tube(bm_sam, [(0.11, 0.46, 0.05), (0.18, 0.51, 0.05), (0.21, 0.56, 0.05)], 0.016, 0.009, segs=6)
    _add_tube(bm_sam, [(-0.08, 0.55, 0.05), (-0.15, 0.52, 0.05), (-0.14, 0.43, 0.05), (-0.09, 0.42, 0.05)], 0.011, 0.011, segs=6)
    # 2 small brass tea cups + serving tray
    _add_cyl(bm_sam, (0.0, 0.322, 0.05), 0.24, 0.25, 0.012, segs=18, axis='Y')
    for cx, cz in [(-0.14, 0.22), (0.16, -0.10), (-0.12, -0.08)]:
        _add_cyl(bm_sam, (cx, 0.355, cz), 0.026, 0.034, 0.055, segs=10, axis='Y')
    _finalize_bm("Tent_BrassSamovar", bm_sam, mat_brass, uv_tile=0.4, weathering={"base_tint": (0.95, 0.88, 0.72), "ground_ao": False})

    # 7. Plump Contoured Cloth Cushions (ZERO flat boxes!)
    bm_cush = bmesh.new()
    cushions = [
        (-0.68, 0.08,  0.12,  18.0, 0.26, 0.11, 0.24),
        (-0.42, 0.08, -0.52, -28.0, 0.25, 0.10, 0.24),
        ( 0.65, 0.08, -0.22,  42.0, 0.27, 0.11, 0.25),
        ( 0.48, 0.08,  0.56, -15.0, 0.24, 0.10, 0.23),
        (-0.05, 0.08, -0.68,   6.0, 0.28, 0.11, 0.22),
    ]
    for cx, cy, cz, cyaw, sx, sy, sz in cushions:
        sub = bmesh.new()
        bmesh.ops.create_icosphere(sub, subdivisions=2, radius=1.0)
        for v in sub.verts:
            vx, vy, vz = v.co.x, v.co.z, -v.co.y
            # Pillow pinch at corners & central tuft dimple
            r2 = vx * vx + vz * vz
            tuft = 1.0 - 0.32 * math.exp(-r2 * 5.0)
            vy *= tuft
            if vy < 0.0:
                vy *= 0.65
            v.co = dc.g2b(vx * sx, vy * sy, vz * sz)
        bmesh.ops.transform(sub, matrix=_make_xf((cx, cy, cz), (0.0, cyaw, 0.0)), verts=sub.verts)
        tmp_c = bpy.data.meshes.new("_cush")
        sub.to_mesh(tmp_c)
        sub.free()
        bm_cush.from_mesh(tmp_c)
        bpy.data.meshes.remove(tmp_c)
    _finalize_bm("Tent_Cushions", bm_cush, mat_cushion, uv_tile=0.5, weathering={"base_tint": (0.90, 0.84, 0.78)})

    dc.export_glb(os.path.join(OUT_DIR, "oasis_tent.glb"))


# ---------------------------------------------------------------------------
# Main entry point
# ---------------------------------------------------------------------------

def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    wrecks_only = "--wrecks-only" in sys.argv
    build_wrecked_pickup()
    build_wreck_blockade()
    if not wrecks_only:
        build_prop_skull_human()
        build_prop_skull_cyborg()
        build_oasis_tent()
    print("WRECKS_BUILT_OK" if wrecks_only else "ALL_5_PROPS_BUILT_OK")


if __name__ == "__main__":
    main()
