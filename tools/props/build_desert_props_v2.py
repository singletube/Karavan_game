import os
import sys
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import dungeon_common as dc

OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\props"


def _add_tube(bm, pts_g, r_start: float, r_end: float, segs: int = 8):
    if len(pts_g) < 2:
        return
    pts = [dc.g2b(p[0], p[1], p[2]) for p in pts_g]
    rings = []
    prev_t = None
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
    try:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    except ValueError:
        pass


def _finalize_prop(name: str, bm: bmesh.types.BMesh, mat, uv_tile: float = 1.4, base_tint=(0.82, 0.78, 0.72), ground_ao: bool = True, smooth: bool = True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    dc.apply_box_uv(obj, uv_tile)
    dc.paint_weathering(obj, base_tint=base_tint, ground_ao=ground_ao)
    return obj


def build_desert_bush():
    """Organic gnarled woody desert scrub bush with curved sagebrush foliage blades (~2.4k tris)."""
    dc.clear_scene()
    mat_stem = dc.make_pbr_mat("Scrub_Stem", "walnut_wood.png", tint=(0.56, 0.46, 0.36), roughness=0.94)
    mat_leaf = dc.make_pbr_mat("Scrub_Foliage", "palm_leaf.png", tint=(0.56, 0.54, 0.34), roughness=0.88)

    bm_stem = bmesh.new()
    bm_leaf = bmesh.new()
    rng = random.Random(707)

    # 9 twisting woody stems radiating from root crown
    for si in range(9):
        ang = float(si) * (math.tau / 9.0) + rng.uniform(-0.2, 0.2)
        tilt = rng.uniform(0.35, 0.75)
        h = rng.uniform(0.65, 1.05)
        dx, dz = math.cos(ang), math.sin(ang)
        pts = [
            (0.0, -0.08, 0.0),
            (dx * 0.14, h * 0.30, dz * 0.14),
            (dx * (0.28 + tilt * 0.25), h * 0.68, dz * (0.28 + tilt * 0.25)),
            (dx * (0.42 + tilt * 0.35), h, dz * (0.42 + tilt * 0.35)),
        ]
        _add_tube(bm_stem, pts, 0.042, 0.010, segs=6)

        # Clusters of curved desert foliage blades along upper stem
        for bi in range(10):
            t_b = 0.38 + 0.60 * (float(bi) / 9.0)
            idx_f = t_b * 3.0
            i0 = min(2, int(idx_f))
            f = idx_f - float(i0)
            bx = pts[i0][0] + (pts[i0 + 1][0] - pts[i0][0]) * f
            by = pts[i0][1] + (pts[i0 + 1][1] - pts[i0][1]) * f
            bz = pts[i0][2] + (pts[i0 + 1][2] - pts[i0][2]) * f

            b_ang = ang + rng.uniform(-1.3, 1.3)
            b_len = rng.uniform(0.18, 0.32)
            b_w = rng.uniform(0.032, 0.055)
            fx, fz = math.cos(b_ang), math.sin(b_ang)
            rx, rz = -fz, fx

            p_b0 = dc.g2b(bx - rx * b_w * 0.3, by, bz - rz * b_w * 0.3)
            p_b1 = dc.g2b(bx + rx * b_w * 0.3, by, bz + rz * b_w * 0.3)
            p_m0 = dc.g2b(bx + fx * b_len * 0.5 - rx * b_w, by + b_len * 0.28, bz + fz * b_len * 0.5 - rz * b_w)
            p_m1 = dc.g2b(bx + fx * b_len * 0.5 + rx * b_w, by + b_len * 0.28, bz + fz * b_len * 0.5 + rz * b_w)
            p_tip = dc.g2b(bx + fx * b_len, by + b_len * 0.14, bz + fz * b_len)

            v0, v1, v2, v3, vt = bm_leaf.verts.new(p_b0), bm_leaf.verts.new(p_b1), bm_leaf.verts.new(p_m0), bm_leaf.verts.new(p_m1), bm_leaf.verts.new(p_tip)
            try:
                bm_leaf.faces.new((v0, v2, v3, v1))
                bm_leaf.faces.new((v2, vt, v3))
            except ValueError:
                pass

    _finalize_prop("BushStems", bm_stem, mat_stem, uv_tile=0.8, base_tint=(0.76, 0.72, 0.66))
    _finalize_prop("BushFoliage", bm_leaf, mat_leaf, uv_tile=0.6, base_tint=(0.86, 0.84, 0.74))
    dc.export_glb(os.path.join(OUT_DIR, "desert_bush.glb"))


def build_saguaro_cactus():
    """Organic fluted saguaro cactus (~2.8k tris) with sinusoidal vertical pleats and curved arms."""
    dc.clear_scene()
    mat_cact = dc.make_pbr_mat("Saguaro_Skin", "cactus_skin.png", tint=(0.64, 0.76, 0.52), roughness=0.78)
    bm = bmesh.new()

    def _add_fluted_column(pts_g, radii, ribs: int = 14):
        rings = []
        pts = [dc.g2b(*p) for p in pts_g]
        prev_t = None
        ref_up = Vector((1.0, 0.0, 0.0))
        for i, pt in enumerate(pts):
            if i == 0:
                tang = (pts[1] - pts[0]).normalized()
            elif i == len(pts) - 1:
                tang = (pts[-1] - pts[-2]).normalized()
            else:
                tang = (pts[i + 1] - pts[i - 1]).normalized()
            if prev_t is None:
                if abs(tang.dot(ref_up)) > 0.92:
                    ref_up = Vector((0.0, 1.0, 0.0))
                side = tang.cross(ref_up).normalized()
            else:
                side = (prev_t.rotation_difference(tang) @ side).normalized()
            up_n = side.cross(tang).normalized()
            prev_t = tang
            r_base = radii[i]
            ring = []
            segs = ribs * 2
            for s in range(segs):
                ang = float(s) * (math.tau / float(segs))
                # Deep sinusoidal saguaro ribs
                rib_mod = 1.0 + 0.14 * math.cos(float(s) * math.pi)
                r = r_base * rib_mod
                ring.append(bm.verts.new(pt + (side * math.cos(ang) + up_n * math.sin(ang)) * r))
            rings.append(ring)
        segs = ribs * 2
        for i in range(len(rings) - 1):
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
        # Rounded dome cap
        tip_pt = pts[-1] + (pts[-1] - pts[-2]).normalized() * (radii[-1] * 0.55)
        tip_v = bm.verts.new(tip_pt)
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[-1][s], rings[-1][sn], tip_v))

    # Main trunk (3.2m)
    trunk_pts = [(0.0, -0.20 + float(i) * 0.34, math.sin(float(i) * 0.3) * 0.03) for i in range(11)]
    trunk_r = [0.27, 0.25, 0.26, 0.27, 0.27, 0.26, 0.25, 0.24, 0.22, 0.18, 0.11]
    _add_fluted_column(trunk_pts, trunk_r, ribs=14)

    # Left curving arm
    arm_l = [
        (-0.18, 1.35, 0.0), (-0.42, 1.32, 0.02), (-0.64, 1.42, 0.04),
        (-0.74, 1.68, 0.04), (-0.75, 2.05, 0.03), (-0.74, 2.42, 0.02), (-0.73, 2.68, 0.01)
    ]
    arm_l_r = [0.14, 0.17, 0.19, 0.20, 0.19, 0.16, 0.10]
    _add_fluted_column(arm_l, arm_l_r, ribs=12)

    # Right curving arm (higher)
    arm_r = [
        (0.18, 1.75, 0.0), (0.40, 1.73, -0.02), (0.58, 1.84, -0.03),
        (0.66, 2.10, -0.03), (0.67, 2.45, -0.02), (0.66, 2.78, -0.01)
    ]
    arm_r_r = [0.13, 0.16, 0.18, 0.18, 0.15, 0.09]
    _add_fluted_column(arm_r, arm_r_r, ribs=12)

    _finalize_prop("SaguaroCactus", bm, mat_cact, uv_tile=1.4, base_tint=(0.86, 0.88, 0.80))
    dc.export_glb(os.path.join(OUT_DIR, "saguaro_cactus.glb"))


def build_wrecked_pickup():
    """Detailed rusted post-apocalyptic desert pickup truck wreck (~3.8m long, zero primitive boxes)."""
    dc.clear_scene()
    mat_rust = dc.make_pbr_mat("Wreck_Rust", "corrugated_rust.png", tint=(0.68, 0.44, 0.34), roughness=0.88, metallic=0.35)
    mat_metal = dc.make_pbr_mat("Wreck_Steel", "blued_metal.png", tint=(0.30, 0.32, 0.34), roughness=0.52, metallic=0.82)
    mat_tire = dc.make_pbr_mat("Wreck_Tire", "tire_tread.png", tint=(0.24, 0.24, 0.25), roughness=0.94, metallic=0.04)

    # 1. Contoured Truck Body (hood, cab pillars, roof, cargo bed) built from sculpted cross-sections
    bm_body = bmesh.new()

    def _loft_profile(sections):
        rings = []
        for x_g, prof in sections:
            ring = [bm_body.verts.new(dc.g2b(x_g, gy, gz)) for (gy, gz) in prof]
            rings.append(ring)
        n = len(rings[0])
        for i in range(len(rings) - 1):
            for s in range(n):
                sn = (s + 1) % n
                bm_body.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
        bm_body.faces.new(list(reversed(rings[0])))
        bm_body.faces.new(rings[-1])

    # Lower chassis/body shell (from front x=+1.85 to rear x=-1.85) with wheel-arch cutouts & dented hood
    lower_secs = [
        (1.82, [(0.36, -0.74), (0.78, -0.70), (0.84, -0.45), (0.86, 0.0), (0.84, 0.45), (0.78, 0.70), (0.36, 0.74)]),
        (1.35, [(0.34, -0.82), (0.86, -0.78), (0.94, -0.45), (0.96, 0.0), (0.94, 0.45), (0.86, 0.78), (0.34, 0.82)]),
        (0.62, [(0.34, -0.84), (0.94, -0.80), (0.98, -0.45), (0.99, 0.0), (0.98, 0.45), (0.94, 0.80), (0.34, 0.84)]),
        (-0.35, [(0.34, -0.84), (0.92, -0.80), (0.92, -0.45), (0.92, 0.0), (0.92, 0.45), (0.92, 0.80), (0.34, 0.84)]),
        (-1.82, [(0.36, -0.82), (0.90, -0.78), (0.52, -0.68), (0.50, 0.0), (0.52, 0.68), (0.90, 0.78), (0.36, 0.82)]),
    ]
    _loft_profile(lower_secs)

    # Dented cab roof + A/B pillars (open windshield & side windows)
    roof_secs = [
        (0.28, [(1.46, -0.66), (1.53, -0.45), (1.54, 0.0), (1.53, 0.45), (1.46, 0.66), (1.42, 0.64), (1.42, -0.64)]),
        (-0.32, [(1.48, -0.70), (1.56, -0.45), (1.57, 0.0), (1.56, 0.45), (1.48, 0.70), (1.44, 0.68), (1.44, -0.68)]),
    ]
    _loft_profile(roof_secs)

    # 4 Cab pillars (A-pillars slanted, B-pillars vertical)
    for sz in (-1.0, 1.0):
        _add_tube(bm_body, [(0.58, 0.94, sz * 0.76), (0.28, 1.48, sz * 0.64)], 0.042, 0.036, segs=6)
        _add_tube(bm_body, [(-0.30, 0.92, sz * 0.78), (-0.30, 1.49, sz * 0.68)], 0.048, 0.042, segs=6)

    # Crooked half-open rear tailgate
    _add_tube(bm_body, [(-1.82, 0.50, -0.74), (-2.12, 0.35, -0.72)], 0.055, 0.05, segs=6)
    _add_tube(bm_body, [(-1.82, 0.50, 0.74), (-2.12, 0.35, 0.72)], 0.055, 0.05, segs=6)
    _add_tube(bm_body, [(-2.12, 0.35, -0.72), (-2.12, 0.35, 0.72)], 0.05, 0.05, segs=6)

    _finalize_prop("PickupBody", bm_body, mat_rust, uv_tile=1.6, base_tint=(0.78, 0.74, 0.70))

    # 2. Steel Bumpers, Radiator Grille, Axles, Roll-bar & Wheel Hubs
    bm_steel = bmesh.new()
    # Curved front & rear steel bumpers
    _add_tube(bm_steel, [(1.88, 0.36, -0.82), (1.94, 0.36, 0.0), (1.88, 0.36, 0.82)], 0.075, 0.075, segs=8)
    _add_tube(bm_steel, [(-1.88, 0.36, -0.82), (-1.92, 0.36, 0.0), (-1.88, 0.36, 0.82)], 0.07, 0.07, segs=8)
    # Slatted radiator grille bars
    for gi in range(4):
        gy = 0.48 + float(gi) * 0.075
        _add_tube(bm_steel, [(1.83, gy, -0.52), (1.85, gy, 0.52)], 0.016, 0.016, segs=6)
    # Roll cage bar behind cab
    _add_tube(bm_steel, [(-0.42, 0.90, -0.74), (-0.42, 1.54, -0.62), (-0.42, 1.54, 0.62), (-0.42, 0.90, 0.74)], 0.04, 0.04, segs=8)
    # Axles & steering column
    _add_tube(bm_steel, [(1.12, 0.36, -0.88), (1.12, 0.36, 0.88)], 0.045, 0.045, segs=8)
    _add_tube(bm_steel, [(-1.12, 0.36, -0.88), (-1.12, 0.36, 0.88)], 0.045, 0.045, segs=8)
    _add_tube(bm_steel, [(0.45, 0.85, -0.35), (0.15, 1.08, -0.35)], 0.025, 0.022, segs=6)

    wheel_locs = [(1.12, 0.36, 0.88), (1.12, 0.36, -0.88), (-1.12, 0.36, 0.88), (-1.12, 0.36, -0.88)]
    for wx, wy, wz in wheel_locs:
        m_hub = Matrix.Translation(dc.g2b(wx, wy, wz)) @ Matrix.Rotation(math.radians(90.0), 4, 'X')
        bmesh.ops.create_cone(bm_steel, cap_ends=True, cap_tris=False, segments=12, radius1=0.20, radius2=0.18, depth=0.30, matrix=m_hub)

    _finalize_prop("PickupSteel", bm_steel, mat_metal, uv_tile=1.2, base_tint=(0.75, 0.76, 0.78))

    # 3. 4 Sculpted Beveled Rubber Tires
    bm_tires = bmesh.new()
    for wx, wy, wz in wheel_locs:
        m_t = Matrix.Translation(dc.g2b(wx, wy, wz)) @ Matrix.Rotation(math.radians(90.0), 4, 'X')
        res = bmesh.ops.create_cone(bm_tires, cap_ends=True, cap_tris=False, segments=18, radius1=0.37, radius2=0.37, depth=0.28, matrix=m_t)
        # Bevel tire edges so they look rounded and deflated, not sharp cylinders
        edges = [e for e in bm_tires.edges if all(v in res["verts"] for v in e.verts)]
        bmesh.ops.bevel(bm_tires, geom=edges, offset=0.055, segments=2, affect='EDGES')
    _finalize_prop("PickupTires", bm_tires, mat_tire, uv_tile=0.9, base_tint=(0.70, 0.70, 0.70))

    dc.export_glb(os.path.join(OUT_DIR, "wrecked_pickup.glb"))


def build_desert_bones():
    """High-poly anatomically sculpted sun-bleached desert bull skull with ribbed sweeping horns and half-buried ribcage."""
    dc.clear_scene()
    mat_bone = dc.make_pbr_mat("Desert_Bone", "skull_bone.png", tint=(0.90, 0.85, 0.76), roughness=0.78)
    mat_horn = dc.make_pbr_mat("Desert_Horn", "walnut_wood.png", tint=(0.36, 0.29, 0.23), roughness=0.58)

    bm_bone = bmesh.new()

    # 1. Sculpted Bovine Cranium + Nasal Bridge + Zygomatic Arches + Recessed Orbits
    bmesh.ops.create_icosphere(bm_bone, subdivisions=4, radius=0.22)
    for v in bm_bone.verts:
        gx, gy, gz = v.co.x, v.co.z, -v.co.y  # Blender -> Godot space
        if gz > 0.0:
            gz *= 2.45
            t_snout = min(1.0, gz / 0.54)
            gx *= (1.0 - 0.58 * (t_snout ** 1.15))
            gy *= (1.0 - 0.42 * (t_snout ** 1.1))
            gy -= 0.075 * (t_snout ** 1.6)
        else:
            gz *= 1.35
            gx *= 1.18

        if gy > 0.08 and gz < 0.14:
            gy = 0.08 + (gy - 0.08) * 0.42
        if abs(gx) < 0.03 and gy > 0.05 and gz < 0.28:
            gy -= 0.012 * (1.0 - abs(gx) / 0.03)

        for sx in (-1.0, 1.0):
            ex, ey, ez = sx * 0.17, 0.03, 0.04
            d_eye = math.sqrt(((gx - ex) / 0.068) ** 2 + ((gy - ey) / 0.062) ** 2 + ((gz - ez) / 0.075) ** 2)
            if d_eye < 1.0:
                depth = (1.0 - d_eye) ** 1.4
                gx -= sx * depth * 0.075
                gy -= depth * 0.025
            d_brow = math.sqrt(((gx - sx * 0.19) / 0.065) ** 2 + ((gy - 0.085) / 0.045) ** 2 + ((gz - 0.03) / 0.09) ** 2)
            if d_brow < 1.0:
                gx += sx * (1.0 - d_brow) * 0.045
                gy += (1.0 - d_brow) * 0.028

        if gz > 0.36:
            d_nose = math.sqrt((gx / 0.055) ** 2 + ((gy + 0.01) / 0.055) ** 2)
            if d_nose < 1.0 and gy > -0.04:
                gz -= (1.0 - d_nose) * 0.085
                gy -= (1.0 - d_nose) * 0.030

        if gy < -0.10:
            gy = -0.10 + (gy + 0.10) * 0.30

        v.co = dc.g2b(gx, gy + 0.14, gz + 0.08)

    for sx in (-1.0, 1.0):
        _add_tube(bm_bone, [(sx * 0.14, 0.21, -0.14), (sx * 0.24, 0.22, -0.15)], 0.068, 0.062, segs=12)

    for sx in (-1.0, 1.0):
        for ti in range(4):
            tz = 0.18 + float(ti) * 0.045
            bmesh.ops.create_cube(
                bm_bone,
                size=1.0,
                matrix=Matrix.Translation(dc.g2b(sx * (0.095 - ti * 0.008), 0.045, tz))
                @ Matrix.Diagonal((0.024, 0.022, 0.034, 1.0)),
            )

    skull_xf = dc.rot_g2b(12.0, 0.0, -9.0).to_matrix().to_4x4()
    bmesh.ops.transform(bm_bone, matrix=skull_xf, verts=bm_bone.verts)

    for vi in range(4):
        vz = -0.34 - float(vi) * 0.13
        bmesh.ops.create_cone(
            bm_bone,
            cap_ends=True,
            cap_tris=False,
            segments=10,
            radius1=0.052,
            radius2=0.048,
            depth=0.09,
            matrix=Matrix.Translation(dc.g2b(0.02 * math.sin(vi), 0.01, vz)) @ Matrix.Rotation(math.radians(90.0), 4, 'X'),
        )
        bmesh.ops.create_cube(
            bm_bone,
            size=1.0,
            matrix=Matrix.Translation(dc.g2b(0.02 * math.sin(vi), 0.085, vz)) @ Matrix.Diagonal((0.022, 0.028, 0.11, 1.0)),
        )

    for ri in range(5):
        rz = -0.30 - float(ri) * 0.15
        rw = 0.34 - abs(float(ri) - 2.0) * 0.045
        for side in (-1.0, 1.0):
            rib_pts = [
                (0.0, -0.14, rz),
                (side * rw * 0.55, 0.04, rz + 0.02),
                (side * rw * 0.98, 0.16, rz + 0.04),
                (side * rw * 0.85, 0.25, rz + 0.02),
                (side * rw * 0.52, 0.22, rz - 0.01),
            ]
            _add_tube(bm_bone, rib_pts, 0.026, 0.011, segs=8)

    _finalize_prop("DesertBones", bm_bone, mat_bone, uv_tile=0.75, base_tint=(0.88, 0.85, 0.78))

    bm_horn = bmesh.new()
    for side in (-1.0, 1.0):
        n_rings = 18
        rad_segs = 16
        horn_rings = []
        max_t = 0.90 if side > 0.0 else 1.0
        for i in range(n_rings):
            t = (float(i) / float(n_rings - 1)) * max_t
            hx = side * (0.20 + 0.44 * math.sin(t * math.pi * 0.62) + 0.10 * t)
            hy = 0.21 - 0.04 * math.sin(t * math.pi) + 0.28 * (t ** 1.75)
            hz = -0.15 + 0.30 * (t ** 1.35)
            pt = dc.g2b(hx, hy, hz)

            t2 = min(1.0, t + 0.04)
            nx = side * (0.20 + 0.44 * math.sin(t2 * math.pi * 0.62) + 0.10 * t2)
            ny = 0.21 - 0.04 * math.sin(t2 * math.pi) + 0.28 * (t2 ** 1.75)
            nz = -0.15 + 0.30 * (t2 ** 1.35)
            tang = (dc.g2b(nx, ny, nz) - pt)
            if tang.length_squared < 1e-8:
                tang = Vector((side, 0.3, 0.5))
            tang.normalize()
            ref_u = Vector((0.0, 0.0, 1.0)) if abs(tang.z) < 0.9 else Vector((0.0, 1.0, 0.0))
            s_ax = tang.cross(ref_u).normalized()
            u_ax = s_ax.cross(tang).normalized()

            base_r = 0.065 * ((1.0 - t) ** 0.78) + 0.008
            if t < 0.65:
                base_r *= (1.0 + 0.075 * math.sin(t * 42.0))
            ring = []
            for s in range(rad_segs):
                ang = float(s) / float(rad_segs) * math.tau
                ring.append(bm_horn.verts.new(pt + (s_ax * math.cos(ang) + u_ax * math.sin(ang)) * base_r))
            horn_rings.append(ring)

        for i in range(n_rings - 1):
            for s in range(rad_segs):
                sn = (s + 1) % rad_segs
                bm_horn.faces.new((horn_rings[i][s], horn_rings[i][sn], horn_rings[i + 1][sn], horn_rings[i + 1][s]))
        bm_horn.faces.new(list(reversed(horn_rings[0])))
        bm_horn.faces.new(horn_rings[-1])

    bmesh.ops.transform(bm_horn, matrix=skull_xf, verts=bm_horn.verts)
    _finalize_prop("DesertHorns", bm_horn, mat_horn, uv_tile=0.55, base_tint=(0.74, 0.70, 0.64))
    dc.export_glb(os.path.join(OUT_DIR, "desert_bones.glb"))
    print("BULL_SKULL_EXPORTED_OK")


def build_tumbleweed():
    """Organic tangled dry desert tumbleweed sphere of curved twigs (zero box core)."""
    dc.clear_scene()
    mat_straw = dc.make_pbr_mat("Tumbleweed_Straw", "sandbag_burlap.png", tint=(0.76, 0.62, 0.40), roughness=0.94)
    bm = bmesh.new()
    rng = random.Random(909)

    for i in range(18):
        # Random tilted great-circle arcs of dry twigs
        ax = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
        ref = Vector((1, 0, 0)) if abs(ax.x) < 0.8 else Vector((0, 1, 0))
        u = ax.cross(ref).normalized()
        v = ax.cross(u).normalized()
        r = rng.uniform(0.28, 0.44)
        pts = []
        steps = 10
        start_a = rng.uniform(0, math.tau)
        span = rng.uniform(math.pi * 1.1, math.tau * 0.95)
        for s in range(steps + 1):
            a = start_a + (float(s) / float(steps)) * span
            rw = r + rng.uniform(-0.04, 0.04)
            p = (u * math.cos(a) + v * math.sin(a)) * rw
            pts.append((p.x, p.y, p.z))
        _add_tube(bm, pts, 0.014, 0.008, segs=5)

    _finalize_prop("Tumbleweed", bm, mat_straw, uv_tile=0.6, base_tint=(0.86, 0.80, 0.68), ground_ao=False)
    dc.export_glb(os.path.join(OUT_DIR, "tumbleweed.glb"))


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    if "--" in sys.argv and "bones" in sys.argv[sys.argv.index("--") + 1:]:
        build_desert_bones()
    else:
        build_desert_bush()
        build_saguaro_cactus()
        build_wrecked_pickup()
        build_desert_bones()
        build_tumbleweed()
        print("DESERT_PROPS_V2_OK")
