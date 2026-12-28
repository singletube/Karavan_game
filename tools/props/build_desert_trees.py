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


def _sweep_branch(
    bm: bmesh.types.BMesh,
    pts_g: list,
    r_start: float,
    r_end: float,
    radial_segs: int = 8,
    bark_amp: float = 0.06,
    seed: float = 0.0,
    cap_end: bool = True,
):
    """Sweep a smooth organic tapered tube along Godot-space points into bm."""
    if len(pts_g) < 2:
        return
    pts = [dc.g2b(p[0], p[1], p[2]) for p in pts_g]
    rings = []
    n_pts = len(pts)

    prev_tangent = None
    ref_up = Vector((0.0, 0.0, 1.0))

    for i, pt in enumerate(pts):
        t = float(i) / float(n_pts - 1)
        if i == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif i == n_pts - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()

        if tangent.length_squared < 1e-8:
            tangent = Vector((0.0, 0.0, 1.0))

        # Parallel transport frame to avoid twisting
        if prev_tangent is None:
            if abs(tangent.dot(ref_up)) > 0.92:
                ref_up = Vector((1.0, 0.0, 0.0))
            side = tangent.cross(ref_up).normalized()
        else:
            rot_q = prev_tangent.rotation_difference(tangent)
            side = (rot_q @ side).normalized()
        up_n = side.cross(tangent).normalized()
        prev_tangent = tangent

        radius = r_start * (1.0 - t) + r_end * t
        ring = []
        for s in range(radial_segs):
            ang = (float(s) / float(radial_segs)) * math.tau
            # Organic bark ridge / knot wobble
            wobble = 1.0 + bark_amp * math.sin(ang * 3.0 + t * 8.0 + seed) * (1.0 - 0.5 * t)
            offset = (side * math.cos(ang) + up_n * math.sin(ang)) * (radius * wobble)
            v = bm.verts.new(pt + offset)
            ring.append(v)
        rings.append(ring)

    # Bridge rings
    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(radial_segs):
            sn = (s + 1) % radial_segs
            try:
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            except ValueError:
                pass

    # Cap start and end
    if cap_end and len(rings) > 0:
        try:
            bm.faces.new(list(reversed(rings[0])))
        except ValueError:
            pass
        end_pt = pts[-1] + (pts[-1] - pts[-2]).normalized() * (r_end * 0.8)
        tip_v = bm.verts.new(end_pt)
        last_r = rings[-1]
        for s in range(radial_segs):
            sn = (s + 1) % radial_segs
            try:
                bm.faces.new((last_r[s], last_r[sn], tip_v))
            except ValueError:
                pass


def _bezier3(p0, p1, p2, p3, steps: int = 8):
    out = []
    for i in range(steps + 1):
        t = float(i) / float(steps)
        u = 1.0 - t
        x = u*u*u*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t*t*t*p3[0]
        y = u*u*u*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t*t*t*p3[1]
        z = u*u*u*p0[2] + 3*u*u*t*p1[2] + 3*u*t*t*p2[2] + t*t*t*p3[2]
        out.append((x, y, z))
    return out


def _add_twig_cluster(bm, base_pt, dir_vec, length: float, r_base: float, seed: float):
    rng = random.Random(int(seed * 1000))
    d = Vector(dir_vec).normalized()
    mid = (
        base_pt[0] + d.x * length * 0.5 + rng.uniform(-0.15, 0.15),
        base_pt[1] + d.y * length * 0.5 + rng.uniform(0.02, 0.18),
        base_pt[2] + d.z * length * 0.5 + rng.uniform(-0.15, 0.15),
    )
    end = (
        base_pt[0] + d.x * length + rng.uniform(-0.22, 0.22),
        base_pt[1] + d.y * length + rng.uniform(-0.05, 0.24),
        base_pt[2] + d.z * length + rng.uniform(-0.22, 0.22),
    )
    pts = _bezier3(base_pt, mid, mid, end, steps=5)
    _sweep_branch(bm, pts, r_base, max(0.012, r_base * 0.22), radial_segs=6, bark_amp=0.05, seed=seed)


def _finalize_tree_obj(name: str, bm: bmesh.types.BMesh, mat, uv_tile: float = 1.6, base_tint=(0.82, 0.78, 0.72), sun_bleach: bool = True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)

    dc.apply_box_uv(obj, uv_tile)
    dc.paint_weathering(obj, base_tint=base_tint, ground_ao=True)

    # Sun-bleach upper branches slightly silvery-tan
    if sun_bleach and "Col" in mesh.color_attributes:
        col_attr = mesh.color_attributes["Col"]
        verts = mesh.vertices
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                vz = verts[mesh.loops[li].vertex_index].co.z  # Blender Z = Godot Y
                if vz > 1.8:
                    w = min(0.28, (vz - 1.8) * 0.08)
                    c = col_attr.data[li].color
                    col_attr.data[li].color = (
                        min(1.0, c[0] + w * 0.9),
                        min(1.0, c[1] + w * 0.85),
                        min(1.0, c[2] + w * 0.75),
                        1.0,
                    )
    return obj


def build_dead_tree_1():
    """Gnarled wind-twisted dead desert acacia/saxaul (~4.8m tall)."""
    dc.clear_scene()
    mat_wood = dc.make_pbr_mat("DeadWood_1", "walnut_wood.png", tint=(0.62, 0.54, 0.45), roughness=0.93)
    bm = bmesh.new()

    # Main S-curve trunk
    trunk_pts = _bezier3((0.0, -0.35, 0.0), (0.28, 1.1, 0.14), (-0.18, 2.3, -0.10), (0.14, 3.35, 0.08), steps=10)
    _sweep_branch(bm, trunk_pts, 0.34, 0.15, radial_segs=10, bark_amp=0.09, seed=1.1)

    # 5 exposed twisting surface roots gripping sand
    for ri in range(5):
        ang = float(ri) * (math.tau / 5.0) + 0.25
        cx, cz = math.cos(ang), math.sin(ang)
        root_pts = _bezier3(
            (cx * 0.12, 0.25, cz * 0.12),
            (cx * 0.55, 0.12, cz * 0.55),
            (cx * 0.95, -0.05, cz * 0.95),
            (cx * 1.28, -0.32, cz * 1.28),
            steps=6,
        )
        _sweep_branch(bm, root_pts, 0.16, 0.025, radial_segs=7, bark_amp=0.08, seed=2.0 + ri)

    # 4 primary limbs + crooked secondary branches + dry twigs
    limbs = [
        ((0.06, 2.65, 0.04), (1.15, 3.75, 0.65), (1.65, 4.45, 0.92), 0.14),
        ((0.10, 2.95, 0.06), (-1.10, 3.85, 0.55), (-1.55, 4.65, 0.80), 0.13),
        ((0.12, 3.15, 0.08), (0.45, 4.05, -1.05), (0.68, 4.75, -1.45), 0.12),
        ((-0.02, 2.25, -0.04), (-0.85, 2.85, -0.95), (-1.30, 3.35, -1.35), 0.11),
    ]
    for idx, (p0, p2, p3, r0) in enumerate(limbs):
        p1 = ((p0[0] + p2[0]) * 0.5 + 0.15 * (1 if idx % 2 == 0 else -1), (p0[1] + p2[1]) * 0.5 + 0.15, (p0[2] + p2[2]) * 0.5)
        l_pts = _bezier3(p0, p1, p2, p3, steps=7)
        _sweep_branch(bm, l_pts, r0, 0.022, radial_segs=7, bark_amp=0.07, seed=10.0 + idx)

        # Secondary crooked branches off midpoints
        for sub_i in (3, 5):
            bp = l_pts[sub_i]
            ang = idx * 1.7 + sub_i * 1.1
            _add_twig_cluster(bm, bp, (math.cos(ang), 0.85, math.sin(ang)), 1.05, r0 * 0.45, seed=30.0 + idx * 5 + sub_i)
            _add_twig_cluster(bm, bp, (-math.sin(ang), 0.65, math.cos(ang)), 0.78, r0 * 0.35, seed=50.0 + idx * 5 + sub_i)

    _finalize_tree_obj("DeadTree1", bm, mat_wood, uv_tile=1.5, base_tint=(0.80, 0.75, 0.68))
    dc.export_glb(os.path.join(OUT_DIR, "dead_tree_1.glb"))


def build_dead_tree_2():
    """Sun-bleached split-trunk desert snag (~4.2m tall)."""
    dc.clear_scene()
    mat_wood = dc.make_pbr_mat("DeadWood_2", "walnut_wood.png", tint=(0.66, 0.58, 0.50), roughness=0.94)
    bm = bmesh.new()

    # Leaning base trunk
    base_pts = _bezier3((0.0, -0.35, 0.0), (-0.15, 0.65, 0.05), (-0.25, 1.35, 0.10), (-0.18, 1.95, 0.05), steps=7)
    _sweep_branch(bm, base_pts, 0.36, 0.22, radial_segs=10, bark_amp=0.10, seed=4.2)

    for ri in range(4):
        ang = float(ri) * (math.tau / 4.0) + 0.5
        cx, cz = math.cos(ang), math.sin(ang)
        _sweep_branch(bm, _bezier3((cx*0.1, 0.2, cz*0.1), (cx*0.5, 0.08, cz*0.5), (cx*0.85, -0.1, cz*0.85), (cx*1.15, -0.32, cz*1.15), 5), 0.15, 0.025, 7, 0.09, 5.0 + ri)

    # Fork A (tall jagged snag)
    fork_a = _bezier3((-0.18, 1.90, 0.05), (0.25, 2.75, -0.15), (0.55, 3.55, -0.25), (0.42, 4.25, -0.12), steps=7)
    _sweep_branch(bm, fork_a, 0.18, 0.032, radial_segs=8, bark_amp=0.08, seed=7.1)

    # Fork B (wider crooked arm)
    fork_b = _bezier3((-0.18, 1.90, 0.05), (-0.75, 2.45, 0.35), (-1.25, 3.05, 0.62), (-1.55, 3.45, 0.85), steps=7)
    _sweep_branch(bm, fork_b, 0.16, 0.025, radial_segs=7, bark_amp=0.08, seed=8.3)

    for idx, pts in enumerate((fork_a, fork_b)):
        for k in (2, 4, 5):
            bp = pts[k]
            ang = idx * 2.1 + k * 1.4
            _add_twig_cluster(bm, bp, (math.cos(ang), 0.75, math.sin(ang)), 0.92, 0.065, seed=70.0 + idx * 9 + k)

    _finalize_tree_obj("DeadTree2", bm, mat_wood, uv_tile=1.5, base_tint=(0.82, 0.78, 0.72))
    dc.export_glb(os.path.join(OUT_DIR, "dead_tree_2.glb"))


def _add_palm_frond(
    bm_rachis: bmesh.types.BMesh,
    bm_leaf: bmesh.types.BMesh,
    origin_g: tuple,
    yaw_rad: float,
    pitch_deg: float,
    length: float,
    droop: float,
    num_pairs: int = 16,
):
    """Build one gracefully arching 3D palm frond with curved rachis and V-folded leaflet blades."""
    cy, sy = math.cos(yaw_rad), math.sin(yaw_rad)
    fwd = Vector((sy, 0.0, cy))  # Godot horizontal dir
    right = Vector((cy, 0.0, -sy))

    pitch_rad = math.radians(pitch_deg)
    steps = 10
    spine_pts = []
    for i in range(steps + 1):
        t = float(i) / float(steps)
        dist = length * t
        # Parabolic arch up then droop down
        y_off = math.sin(pitch_rad) * dist - droop * (t * t) * length
        x_off = math.cos(pitch_rad) * dist
        p = (
            origin_g[0] + fwd.x * x_off,
            origin_g[1] + y_off,
            origin_g[2] + fwd.z * x_off,
        )
        spine_pts.append(p)

    _sweep_branch(bm_rachis, spine_pts, 0.042, 0.008, radial_segs=5, bark_amp=0.0, seed=yaw_rad)

    # Individual V-folded tapered leaflet blades along the spine
    for pi in range(2, num_pairs):
        t = float(pi) / float(num_pairs)
        idx_f = t * float(steps)
        i0 = min(steps - 1, int(idx_f))
        frac = idx_f - float(i0)
        p0 = spine_pts[i0]
        p1 = spine_pts[i0 + 1]
        base = Vector((
            p0[0] + (p1[0] - p0[0]) * frac,
            p0[1] + (p1[1] - p0[1]) * frac,
            p0[2] + (p1[2] - p0[2]) * frac,
        ))
        tang = Vector((p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2])).normalized()

        # Leaflet length peaks in middle of frond
        env = math.sin(t * math.pi) ** 0.65
        leaf_len = (0.35 + 0.62 * env) * (length / 3.1)
        leaf_w = 0.042 * (0.65 + 0.45 * env)

        for side in (-1.0, 1.0):
            # Angle outward, slightly forward, and droop toward tip
            dir_l = (right * side * 0.85 + tang * 0.42 + Vector((0.0, 0.14 - 0.35 * t, 0.0))).normalized()
            mid_pt = base + dir_l * (leaf_len * 0.52) + Vector((0.0, 0.04, 0.0))
            tip_pt = base + dir_l * leaf_len + Vector((0.0, -0.18 * leaf_len, 0.0))

            # Cross-vector for V-blade width
            w_dir = tang * leaf_w
            v_b0 = bm_leaf.verts.new(dc.g2b(base.x - w_dir.x * 0.4, base.y, base.z - w_dir.z * 0.4))
            v_b1 = bm_leaf.verts.new(dc.g2b(base.x + w_dir.x * 0.4, base.y, base.z + w_dir.z * 0.4))
            v_m0 = bm_leaf.verts.new(dc.g2b(mid_pt.x - w_dir.x, mid_pt.y - 0.015, mid_pt.z - w_dir.z))
            v_mc = bm_leaf.verts.new(dc.g2b(mid_pt.x, mid_pt.y + 0.018, mid_pt.z))
            v_m1 = bm_leaf.verts.new(dc.g2b(mid_pt.x + w_dir.x, mid_pt.y - 0.015, mid_pt.z + w_dir.z))
            v_tip = bm_leaf.verts.new(dc.g2b(tip_pt.x, tip_pt.y, tip_pt.z))

            try:
                bm_leaf.faces.new((v_b0, v_m0, v_mc, v_b1))
                bm_leaf.faces.new((v_b1, v_mc, v_m1))
                bm_leaf.faces.new((v_m0, v_tip, v_mc))
                bm_leaf.faces.new((v_mc, v_tip, v_m1))
            except ValueError:
                pass


def build_desert_palm():
    """Realistic wind-curved desert date palm (~6.8m tall) with ringed trunk and 18 arching fronds."""
    dc.clear_scene()
    mat_trunk = dc.make_pbr_mat("Palm_Trunk", "palm_bark.png", tint=(0.68, 0.56, 0.44), roughness=0.92)
    mat_leaf_green = dc.make_pbr_mat("Palm_Frond_Green", "palm_leaf.png", tint=(0.64, 0.74, 0.45), roughness=0.82)
    mat_leaf_dry = dc.make_pbr_mat("Palm_Frond_Dry", "palm_leaf.png", tint=(0.82, 0.68, 0.40), roughness=0.88)
    mat_dates = dc.make_pbr_mat("Palm_Dates", "walnut_wood.png", tint=(0.45, 0.28, 0.14), roughness=0.65)

    # 1. Curved ringed trunk (28 overlapping tapered rings)
    bm_trunk = bmesh.new()
    trunk_h = 6.2
    segs = 28
    prev_ring = None
    crown_pos = (0.0, trunk_h, 0.0)
    for i in range(segs + 1):
        t = float(i) / float(segs)
        # Graceful wind curve
        gx = math.sin(t * 1.45) * 0.55
        gz = math.sin(t * 0.9) * 0.28
        gy = -0.25 + t * (trunk_h + 0.25)
        if i == segs:
            crown_pos = (gx, gy, gz)

        # Base flare + ringed leaf scars
        base_r = 0.36 * (1.0 - t * 0.52)
        if t < 0.08:
            base_r *= 1.0 + (0.08 - t) * 3.5
        scar = 1.0 + (0.08 if i % 2 == 1 else -0.03)
        r = base_r * scar
        pt_b = dc.g2b(gx, gy, gz)

        ring = []
        for s in range(10):
            ang = float(s) * (math.tau / 10.0)
            v = bm_trunk.verts.new(pt_b + Vector((math.cos(ang) * r, math.sin(ang) * r, 0.0)))
            ring.append(v)
        if prev_ring is not None:
            for s in range(10):
                sn = (s + 1) % 10
                bm_trunk.faces.new((prev_ring[s], prev_ring[sn], ring[sn], ring[s]))
        prev_ring = ring

    _finalize_tree_obj("PalmTrunk", bm_trunk, mat_trunk, uv_tile=1.2, base_tint=(0.82, 0.76, 0.70), sun_bleach=False)

    # 2. Hanging date clusters under crown
    bm_dates = bmesh.new()
    for ci in range(4):
        ca = float(ci) * (math.tau / 4.0) + 0.4
        for di in range(5):
            da = ca + (di - 2) * 0.14
            dp = dc.g2b(
                crown_pos[0] + math.cos(da) * 0.28,
                crown_pos[1] - 0.22 - (di % 3) * 0.11,
                crown_pos[2] + math.sin(da) * 0.28,
            )
            m = Matrix.Translation(dp) @ Matrix.Scale(0.085, 4)
            bmesh.ops.create_icosphere(bm_dates, subdivisions=2, radius=1.0, matrix=m)
    _finalize_tree_obj("PalmDates", bm_dates, mat_dates, uv_tile=0.8, base_tint=(0.85, 0.80, 0.75), sun_bleach=False)

    # 3. 18 arching 3D palm fronds in 3 phyllotaxis tiers
    bm_rachis = bmesh.new()
    bm_green = bmesh.new()
    bm_dry = bmesh.new()

    # Lower 4 sun-dried drooping fronds
    for fi in range(4):
        yaw = float(fi) * (math.tau / 4.0) + 0.35
        _add_palm_frond(bm_rachis, bm_dry, (crown_pos[0], crown_pos[1] - 0.08, crown_pos[2]), yaw, pitch_deg=-12.0, length=2.65, droop=0.45, num_pairs=14)

    # Middle 8 wide arching fronds
    for fi in range(8):
        yaw = float(fi) * (math.tau / 8.0) + 0.18
        _add_palm_frond(bm_rachis, bm_green, crown_pos, yaw, pitch_deg=18.0, length=3.15, droop=0.38, num_pairs=16)

    # Upper 6 ascending crown fronds
    for fi in range(6):
        yaw = float(fi) * (math.tau / 6.0) + 0.52
        _add_palm_frond(bm_rachis, bm_green, (crown_pos[0], crown_pos[1] + 0.12, crown_pos[2]), yaw, pitch_deg=44.0, length=2.55, droop=0.28, num_pairs=14)

    _finalize_tree_obj("PalmRachis", bm_rachis, mat_trunk, uv_tile=1.0, base_tint=(0.85, 0.80, 0.72), sun_bleach=False)
    _finalize_tree_obj("PalmLeavesGreen", bm_green, mat_leaf_green, uv_tile=0.8, base_tint=(0.88, 0.90, 0.84), sun_bleach=False)
    _finalize_tree_obj("PalmLeavesDry", bm_dry, mat_leaf_dry, uv_tile=0.8, base_tint=(0.90, 0.86, 0.78), sun_bleach=False)

    dc.export_glb(os.path.join(OUT_DIR, "desert_palm.glb"))


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_dead_tree_1()
    build_dead_tree_2()
    build_desert_palm()
    print("DESERT_TREES_BUILT_OK")
