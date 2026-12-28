"""Shared AAA post-apocalyptic first-person weapon geometry & material helpers."""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

from tools.dungeons import dungeon_common as dc


def make_empty(name: str, pos_g) -> bpy.types.Object:
    """Create a named Empty object at Godot coordinates."""
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = 'PLAIN_AXES'
    obj.empty_display_size = 0.025
    bpy.context.collection.objects.link(obj)
    obj.location = dc.g2b(pos_g[0], pos_g[1], pos_g[2])
    return obj


def get_weapon_mats() -> dict:
    """Create and cache the shared post-apocalyptic weapon & courier arm PBR materials."""
    return {
        "blued_steel": dc.make_pbr_mat(
            "Mat_BluedSteel", "blued_metal.png",
            tint=(0.68, 0.70, 0.74), roughness=0.38, metallic=0.88,
        ),
        "dark_steel": dc.make_pbr_mat(
            "Mat_DarkSteel", "blued_metal.png",
            tint=(0.42, 0.44, 0.48), roughness=0.45, metallic=0.85,
        ),
        "rusted_steel": dc.make_pbr_mat(
            "Mat_RustedSteel", "corrugated_rust.png",
            tint=(0.75, 0.56, 0.46), roughness=0.72, metallic=0.65,
        ),
        "riveted_steel": dc.make_pbr_mat(
            "Mat_RivetedSteel", "plane_rivets.png",
            tint=(0.72, 0.70, 0.68), roughness=0.48, metallic=0.82,
        ),
        "brass": dc.make_pbr_mat(
            "Mat_Brass", "blued_metal.png",
            tint=(0.95, 0.74, 0.34), roughness=0.32, metallic=0.92,
        ),
        "walnut": dc.make_pbr_mat(
            "Mat_Walnut", "walnut_wood.png",
            tint=(0.78, 0.62, 0.50), roughness=0.62, metallic=0.0,
        ),
        "scrap_wood": dc.make_pbr_mat(
            "Mat_ScrapWood", "caravan_wood_planks.png",
            tint=(0.76, 0.65, 0.54), roughness=0.70, metallic=0.0,
        ),
        "cloth_tape": dc.make_pbr_mat(
            "Mat_ClothTape", "canopy_canvas.png",
            tint=(0.82, 0.78, 0.68), roughness=0.88, metallic=0.0,
        ),
        "bandage": dc.make_pbr_mat(
            "Mat_Bandage", os.path.join("..", "npcs", "shemagh_weave.png"),
            tint=(0.78, 0.72, 0.62), roughness=0.90, metallic=0.0,
        ),
        "duster": dc.make_pbr_mat(
            "Mat_Duster", os.path.join("..", "npcs", "duster_canvas.png"),
            tint=(0.72, 0.62, 0.50), roughness=0.86, metallic=0.0,
        ),
        "glove_leather": dc.make_pbr_mat(
            "Mat_GloveLeather", os.path.join("..", "npcs", "leather_apron.png"),
            tint=(0.45, 0.38, 0.34), roughness=0.58, metallic=0.05,
        ),
        "skin": dc.make_pbr_mat(
            "Mat_Skin", os.path.join("..", "npcs", "human_skin.png"),
            tint=(0.88, 0.74, 0.64), roughness=0.68, metallic=0.0,
        ),
        "rubber": dc.make_pbr_mat(
            "Mat_Rubber", "tire_tread.png",
            tint=(0.35, 0.35, 0.36), roughness=0.78, metallic=0.0,
        ),
        "shell_red": dc.make_pbr_mat(
            "Mat_ShellRed", "barrel_red.png",
            tint=(0.88, 0.25, 0.20), roughness=0.42, metallic=0.05,
        ),
        "hazard": dc.make_pbr_mat(
            "Mat_Hazard", "barrel_hazard.png",
            tint=(0.95, 0.78, 0.24), roughness=0.58, metallic=0.25,
        ),
        "rusted_orange": dc.make_pbr_mat(
            "Mat_RustedOrange", "barrel_red.png",
            tint=(0.86, 0.42, 0.16), roughness=0.56, metallic=0.35,
        ),
        "olive_ordnance": dc.make_pbr_mat(
            "Mat_OliveOrdnance", "corrugated_rust.png",
            tint=(0.46, 0.52, 0.34), roughness=0.62, metallic=0.45,
        ),
        "optic_lens": dc.make_pbr_mat(
            "Mat_OpticLens", "",
            tint=(0.12, 0.38, 0.42), roughness=0.08, metallic=0.15,
            emission=(0.10, 0.55, 0.60), emission_strength=0.65,
        ),
        "tritium_green": dc.make_pbr_mat(
            "Mat_TritiumGreen", "",
            tint=(0.25, 1.0, 0.35), roughness=0.2, metallic=0.0,
            emission=(0.20, 1.0, 0.30), emission_strength=3.5,
        ),
    }


def _ortho_frame(axis_b: Vector):
    """Return orthonormal (u, v, w) basis where w == axis_b.normalized()."""
    w = axis_b.normalized()
    ref = Vector((0.0, 0.0, 1.0)) if abs(w.z) < 0.92 else Vector((1.0, 0.0, 0.0))
    u = ref.cross(w).normalized()
    v = w.cross(u).normalized()
    return u, v, w


def add_box(bm: bmesh.types.BMesh, size_g, center_g, rot_deg_g=(0.0, 0.0, 0.0), bevel: float = 0.0, bevel_segs: int = 2):
    """Append a box (optionally beveled) in Godot coordinates into bm."""
    sx, sy, sz = size_g[0], size_g[2], size_g[1]  # Godot (X, Y, Z) -> Blender (X, Z_depth, Y_up)
    mat_rot = dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
    mat_loc = Matrix.Translation(dc.g2b(*center_g))
    mat_scale = Matrix.Diagonal((sx, sy, sz, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat_loc @ mat_rot @ mat_scale)
    if bevel > 0.0:
        verts = ret["verts"]
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(
            bm, geom=edges, offset=bevel, offset_type='OFFSET',
            segments=bevel_segs, profile=0.5, affect='EDGES',
        )


def add_cyl(bm: bmesh.types.BMesh, r1: float, r2: float, segs: int, p0_g, p1_g, cap_ends: bool = True):
    """Append a tapered cylinder from Godot p0_g to p1_g into bm."""
    p0 = dc.g2b(*p0_g)
    p1 = dc.g2b(*p1_g)
    vec = p1 - p0
    if vec.length < 1e-6:
        return
    u, v, w = _ortho_frame(vec)
    ring0 = []
    ring1 = []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        ca, sa = math.cos(ang), math.sin(ang)
        d = u * ca + v * sa
        ring0.append(bm.verts.new(p0 + d * r1))
        ring1.append(bm.verts.new(p1 + d * r2))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new([ring0[i], ring0[ni], ring1[ni], ring1[i]])
    if cap_ends:
        bm.faces.new(ring0[::-1])
        bm.faces.new(ring1)


def add_tube_path(bm: bmesh.types.BMesh, pts_g, radii, segs: int = 12, cap_ends: bool = True):
    """Sweep a circular tube along a 3D polyline in Godot coordinates."""
    if len(pts_g) < 2:
        return
    pts = [dc.g2b(*p) for p in pts_g]
    if isinstance(radii, (int, float)):
        r_list = [float(radii)] * len(pts)
    else:
        r_list = list(radii)

    rings = []
    prev_u = None
    for idx, p in enumerate(pts):
        if idx == 0:
            tangent = pts[1] - pts[0]
        elif idx == len(pts) - 1:
            tangent = pts[-1] - pts[-2]
        else:
            tangent = pts[idx + 1] - pts[idx - 1]
        if tangent.length < 1e-6:
            tangent = Vector((0.0, 1.0, 0.0))
        w = tangent.normalized()
        if prev_u is None:
            u, v, _ = _ortho_frame(w)
        else:
            u = (prev_u - w * prev_u.dot(w))
            if u.length < 1e-5:
                u, v, _ = _ortho_frame(w)
            else:
                u.normalize()
                v = w.cross(u).normalized()
        prev_u = u
        r = r_list[idx]
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            ring.append(bm.verts.new(p + (u * math.cos(ang) + v * math.sin(ang)) * r))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new([r0[s], r0[ns], r1[ns], r1[s]])

    if cap_ends:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])


def add_lathe(bm: bmesh.types.BMesh, profile_rz, origin_g, axis_g=(0.0, 0.0, -1.0), segs: int = 24, cap_start: bool = True, cap_end: bool = True):
    """Revolve a (radius, axial_offset) profile around axis_g starting at origin_g."""
    orig = dc.g2b(*origin_g)
    ax = dc.g2b(*axis_g).normalized()
    u, v, w = _ortho_frame(ax)
    rings = []
    for r, z_off in profile_rz:
        center = orig + w * z_off
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            ring.append(bm.verts.new(center + (u * math.cos(ang) + v * math.sin(ang)) * max(r, 1e-4)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new([r0[s], r0[ns], r1[ns], r1[s]])
    if cap_start and profile_rz[0][0] > 1e-4:
        bm.faces.new(rings[0][::-1])
    if cap_end and profile_rz[-1][0] > 1e-4:
        bm.faces.new(rings[-1])


def add_sphere(bm: bmesh.types.BMesh, center_g, radius_xyz_g, segs: int = 12, rings: int = 8, rot_deg_g=(0.0, 0.0, 0.0)):
    """Append an ellipsoid at Godot center_g."""
    mat_rot = dc.rot_g2b(*rot_deg_g).to_matrix().to_4x4()
    mat_loc = Matrix.Translation(dc.g2b(*center_g))
    mat_scale = Matrix.Diagonal((radius_xyz_g[0], radius_xyz_g[2], radius_xyz_g[1], 1.0))
    bmesh.ops.create_uvsphere(
        bm, u_segments=segs, v_segments=rings, radius=1.0,
        matrix=mat_loc @ mat_rot @ mat_scale,
    )


def add_bolt_row(bm: bmesh.types.BMesh, pts_g, radius: float = 0.0035, height: float = 0.003, axis_g=(1.0, 0.0, 0.0)):
    """Add hexagonal bolt/rivet heads at given Godot positions."""
    ax = Vector(axis_g).normalized()
    for p in pts_g:
        p1 = (p[0] + ax.x * height, p[1] + ax.y * height, p[2] + ax.z * height)
        add_cyl(bm, radius, radius * 0.85, 6, p, p1, cap_ends=True)


def add_hose_clamp(bm_metal: bmesh.types.BMesh, center_g, radius: float, width: float = 0.010, segs: int = 20):
    """Add a steel hose clamp ring with screw housing around Z axis."""
    cx, cy, cz = center_g
    add_cyl(bm_metal, radius, radius, segs, (cx, cy, cz + width * 0.5), (cx, cy, cz - width * 0.5), cap_ends=False)
    add_cyl(bm_metal, radius * 1.06, radius * 1.06, segs, (cx, cy, cz + width * 0.45), (cx, cy, cz - width * 0.45), cap_ends=True)
    # Screw block on right side
    add_box(bm_metal, (0.010, 0.010, 0.014), (cx + radius + 0.003, cy + 0.003, cz), bevel=0.0015)


def add_tape_wrap(bm_cloth: bmesh.types.BMesh, p0_g, p1_g, r_base: float, turns: int = 5, segs: int = 16):
    """Add overlapping helical cloth/electrical tape wraps along p0_g -> p1_g."""
    p0 = Vector(p0_g)
    p1 = Vector(p1_g)
    for i in range(turns):
        t0 = i / turns
        t1 = (i + 0.82) / turns
        a = p0.lerp(p1, t0)
        b = p0.lerp(p1, t1)
        r = r_base * (1.0 + 0.06 * ((i % 2) * 2 - 1))
        add_cyl(bm_cloth, r, r * 1.03, segs, tuple(a), tuple(b), cap_ends=True)


def finalize_part(
    name: str,
    bm: bmesh.types.BMesh,
    mat,
    smooth: bool = True,
    uv_tile: float = 0.45,
    tint=(0.88, 0.86, 0.84),
    blood_spots=None,
    scorch_spots=None,
) -> bpy.types.Object:
    """Finalize bmesh into a triangulated, UV-mapped, weathered Blender mesh object."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True

    dc.apply_box_uv(obj, uv_tile)
    dc.paint_weathering(
        obj,
        base_tint=tint,
        blood_spots=blood_spots,
        scorch_spots=scorch_spots,
        ground_ao=False,
    )
    return obj


def _build_hand_and_arm(
    prefix: str,
    is_right: bool,
    grip_center_g,
    grip_dir_g,
    palm_normal_g,
    elbow_g,
    grip_radius: float = 0.022,
    finger_spread: float = 0.015,
    mats: dict = None,
    blood_spots=None,
):
    """Build a sculpted courier forearm (duster sleeve, wrist bandage, fingerless glove, fingers)."""
    bm_duster = bmesh.new()
    bm_bandage = bmesh.new()
    bm_glove = bmesh.new()
    bm_skin = bmesh.new()

    gc = Vector(grip_center_g)
    gd = Vector(grip_dir_g).normalized()   # axis along grip (e.g. down/forward)
    pn = Vector(palm_normal_g).normalized() # normal from palm toward weapon grip
    side = 1.0 if is_right else -1.0

    # Wrist sits behind and slightly outward from grip center
    wrist_g = gc - pn * (grip_radius + 0.022) + Vector((side * 0.018, -0.010, 0.045))
    elbow = Vector(elbow_g)
    arm_back_dir = (elbow - wrist_g).normalized()
    elbow_ext = elbow + arm_back_dir * 0.14

    # 1. Duster sleeve from extended elbow to wrist*0.76 (no cut-off stump during recoil/reload)
    sleeve_end = elbow.lerp(wrist_g, 0.76)
    sleeve_mid = elbow.lerp(wrist_g, 0.36) + Vector((side * 0.008, -0.006, 0.0))
    add_tube_path(
        bm_duster,
        [tuple(elbow_ext), tuple(elbow), tuple(sleeve_mid), tuple(sleeve_end)],
        [0.062, 0.058, 0.053, 0.047],
        segs=14,
    )
    # Sleeve fabric fold rings + rolled cuff
    for fold_t, fold_r in ((0.48, 0.054), (0.64, 0.050)):
        fp = elbow.lerp(wrist_g, fold_t)
        add_cyl(bm_duster, fold_r, fold_r * 1.04, 14, tuple(fp - arm_back_dir * 0.010), tuple(fp + arm_back_dir * 0.010), cap_ends=True)
    cuff_a = sleeve_end + arm_back_dir * 0.020
    add_cyl(bm_duster, 0.051, 0.050, 14, tuple(cuff_a), tuple(sleeve_end), cap_ends=True)

    # 2. Wrapped wrist cloth bandages + stitched leather glove cuff
    band_start = elbow.lerp(wrist_g, 0.72)
    band_end = wrist_g + (wrist_g - elbow).normalized() * 0.012
    add_tape_wrap(bm_bandage, tuple(band_start), tuple(band_end), r_base=0.037, turns=5, segs=12)
    glove_cuff_a = band_end - (wrist_g - elbow).normalized() * 0.022
    add_cyl(bm_glove, 0.039, 0.041, 12, tuple(glove_cuff_a), tuple(band_end), cap_ends=True)

    # 3. Sculpted gloved palm, broad anatomical back-of-hand & knuckle ridge
    palm_c = gc - pn * (grip_radius + 0.014) + Vector((side * 0.008, 0.0, 0.010))
    add_sphere(bm_glove, tuple(palm_c), (0.030, 0.032, 0.038), segs=12, rings=8)
    knuckle_base = gc - pn * (grip_radius + 0.006) + Vector((side * 0.004, 0.012, -0.014))
    add_sphere(bm_glove, tuple(knuckle_base), (0.025, 0.018, 0.028), segs=10, rings=6)

    # 4. Articulated fingers wrapping around the grip + distinct knuckle guards
    # Local basis on grip: gd (along grip), pn (into grip), lat (around)
    lat = gd.cross(pn).normalized()
    for f_idx in range(4):
        off = (f_idx - 1.5) * finger_spread
        f_root = knuckle_base + gd * off
        add_sphere(bm_glove, tuple(f_root), (0.0105, 0.0095, 0.0105), segs=8, rings=6)
        # Proximal phalanx (gloved)
        p1 = f_root + pn * (grip_radius * 1.15) - lat * (side * grip_radius * 0.75)
        add_tube_path(bm_glove, [tuple(f_root), tuple(p1)], [0.0098, 0.0088], segs=8)
        # Middle & distal phalanx (exposed skin in fingerless glove)
        p2 = p1 + pn * (grip_radius * 0.70) + lat * (side * grip_radius * 0.65)
        p3 = p2 - pn * (grip_radius * 0.65) + lat * (side * grip_radius * 0.85)
        add_tube_path(bm_skin, [tuple(p1), tuple(p2), tuple(p3)], [0.0084, 0.0076, 0.0064], segs=8)

    # 5. Thumb saddle & thumb wrapping opposite side
    t_saddle = palm_c + gd * (finger_spread * 1.2) + Vector((0.0, 0.006, 0.002))
    add_sphere(bm_glove, tuple(t_saddle), (0.016, 0.015, 0.018), segs=8, rings=6)
    t_root = palm_c + gd * (finger_spread * 1.6) + Vector((0.0, 0.012, -0.008))
    t_mid = t_root + pn * (grip_radius * 0.85) + lat * (side * grip_radius * 0.95)
    t_tip = t_mid + pn * (grip_radius * 0.55) - lat * (side * grip_radius * 0.45)
    add_tube_path(bm_glove, [tuple(t_root), tuple(t_mid)], [0.0115, 0.0098], segs=8)
    add_tube_path(bm_skin, [tuple(t_mid), tuple(t_tip)], [0.0094, 0.0076], segs=8)

    objs = [
        finalize_part(f"{prefix}_Duster", bm_duster, mats["duster"], smooth=True, uv_tile=0.35, blood_spots=blood_spots),
        finalize_part(f"{prefix}_Bandage", bm_bandage, mats["bandage"], smooth=True, uv_tile=0.28, blood_spots=blood_spots),
        finalize_part(f"{prefix}_Glove", bm_glove, mats["glove_leather"], smooth=True, uv_tile=0.28, blood_spots=blood_spots),
        finalize_part(f"{prefix}_Fingers", bm_skin, mats["skin"], smooth=True, uv_tile=0.22, blood_spots=blood_spots),
    ]
    return objs


def add_courier_arms(
    mats: dict,
    right_grip_g=(0.0, -0.035, 0.015),
    right_grip_dir_g=(0.0, -0.92, 0.38),
    right_palm_normal_g=(-0.45, 0.15, -0.88),
    right_elbow_g=(0.14, -0.14, 0.36),
    left_grip_g=(0.0, 0.010, -0.22),
    left_grip_dir_g=(0.0, 0.0, -1.0),
    left_palm_normal_g=(0.35, 0.85, -0.15),
    left_elbow_g=(-0.16, -0.16, 0.32),
    right_radius: float = 0.020,
    left_radius: float = 0.024,
    blood_spots=None,
):
    """Build both right (pistol grip) and left (forend/support) courier arms."""
    _build_hand_and_arm(
        "CourierArm_R", True,
        right_grip_g, right_grip_dir_g, right_palm_normal_g, right_elbow_g,
        grip_radius=right_radius, finger_spread=0.014, mats=mats, blood_spots=blood_spots,
    )
    _build_hand_and_arm(
        "CourierArm_L", False,
        left_grip_g, left_grip_dir_g, left_palm_normal_g, left_elbow_g,
        grip_radius=left_radius, finger_spread=0.016, mats=mats, blood_spots=blood_spots,
    )
