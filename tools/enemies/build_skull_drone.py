import os
import sys
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import dungeon_common as dc

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\enemies\skull_drone.glb"


def _smooth_mesh_obj(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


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


def _sculpt_cranium(mat_bone):
    """Sculpt an anatomically detailed human cranium facing +Z in Godot coords."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=5, radius=0.40)

    # Analytical anatomical field sculpting in Godot coordinates (X=right, Y=up, Z=forward)
    for v in bm.verts:
        # Convert initial sphere from Blender to Godot for intuitive anatomical math
        gx = v.co.x
        gy = v.co.z
        gz = -v.co.y

        # 1. Cranial vault proportions (elongated front-to-back, parietal fullness, narrower jaw/face)
        gx *= 0.90
        gy *= 1.02
        gz *= 1.18

        # Narrow lower face / maxilla relative to parietal cranium
        if gz > 0.05 and gy < 0.06:
            t_face = min(1.0, (0.06 - gy) / 0.35)
            gx *= (1.0 - 0.30 * t_face)

        # Temporal fossae (hollowed temples on sides above zygomatic arch)
        if abs(gx) > 0.20 and -0.04 < gy < 0.24 and 0.02 < gz < 0.28:
            t_temp = math.sin(min(1.0, (gz - 0.02) / 0.26) * math.pi) * math.sin(min(1.0, (gy + 0.04) / 0.28) * math.pi)
            gx -= math.copysign(0.055 * t_temp, gx)

        # Occipital bun protrusion at back of skull
        if gz < -0.15 and -0.15 < gy < 0.16:
            occ = max(0.0, 1.0 - ((gy - 0.02) / 0.18) ** 2) * max(0.0, (-gz - 0.15) / 0.32)
            gz -= occ * 0.05

        # 2. Supraorbital brow ridge overhang
        if gz > 0.18 and 0.10 < gy < 0.21 and abs(gx) < 0.26:
            brow = math.cos((abs(gx) / 0.26) * (math.pi * 0.5)) * math.sin(min(1.0, (gy - 0.10) / 0.11) * math.pi)
            gz += brow * 0.055

        # 3. Deeply recessed twin orbital sockets (left x=-0.155, right x=+0.155, y=0.055)
        if gz > 0.15:
            for sx in (-0.155, 0.155):
                dx = (gx - sx) / 0.115
                dy = (gy - 0.055) / 0.095
                d2 = dx * dx + dy * dy
                if d2 < 1.0:
                    depth = (1.0 - d2) ** 1.25
                    gz -= depth * 0.155

        # 4. Prominent zygomatic arches (cheekbones) below & lateral to orbits
        if gz > 0.05 and -0.10 < gy < 0.03 and 0.12 < abs(gx) < 0.34:
            cheek = math.sin(min(1.0, (abs(gx) - 0.12) / 0.22) * math.pi) * math.sin(min(1.0, (gy + 0.10) / 0.13) * math.pi)
            gx += math.copysign(0.045 * cheek, gx)
            gz += 0.042 * cheek

        # 5. Sub-zygomatic hollow (under cheekbones)
        if gz > 0.02 and -0.22 < gy < -0.06 and 0.10 < abs(gx) < 0.28:
            sub_c = math.sin(min(1.0, (abs(gx) - 0.10) / 0.18) * math.pi) * math.sin(min(1.0, (gy + 0.22) / 0.16) * math.pi)
            gx -= math.copysign(0.05 * sub_c, gx)

        # 6. Nasal bridge & deeply carved piriform nasal aperture
        if gz > 0.22:
            # Nasal bridge
            if 0.01 < gy < 0.11 and abs(gx) < 0.045:
                nb = (1.0 - abs(gx) / 0.045) * math.sin(min(1.0, (gy - 0.01) / 0.10) * math.pi)
                gz += nb * 0.035
            # Piriform nasal cavity
            nx = gx / 0.062
            ny = (gy + 0.055) / 0.085
            nd2 = nx * nx + ny * ny
            if nd2 < 1.0 and gy < 0.03:
                # Thin central nasal septum ridge
                septum = max(0.0, 1.0 - abs(gx) / 0.014) * 0.45
                gz -= ((1.0 - nd2) * (1.0 - septum)) * 0.13

        # 7. Protruding maxilla / alveolar arch (upper jaw)
        if gz > 0.14 and -0.20 < gy < -0.08 and abs(gx) < 0.17:
            maxilla = math.cos((abs(gx) / 0.17) * (math.pi * 0.5)) * math.sin(min(1.0, (gy + 0.20) / 0.12) * math.pi)
            gz += maxilla * 0.075

        # 8. Flatten skull base (foramen magnum / bottom of cranium)
        if gy < -0.18:
            gy = -0.18 + (gy + 0.18) * 0.28

        # Subtle cranial suture / bone weathering relief
        suture = math.sin(gx * 26.0 + gz * 12.0) * math.cos(gy * 22.0) * 0.003
        gz += suture

        # Lift cranium slightly so center matches Godot SkullDrone (0, 0.12, 0)
        gy += 0.12
        v.co = dc.g2b(gx, gy, gz)

    # Add 10 individually sculpted curved upper teeth along alveolar arch
    for ti in range(10):
        ang = -0.58 + (float(ti) / 9.0) * 1.16
        tx = math.sin(ang) * 0.135
        tz = 0.255 + math.cos(ang) * 0.125
        ty = -0.095
        t_h = 0.042 if abs(ti - 4.5) < 2.0 else 0.036
        t_r = 0.015 if abs(ti - 4.5) < 1.5 else 0.013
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
    _smooth_mesh_obj(obj)
    dc.apply_box_uv(obj, 0.45)

    # Custom bone weathering vertex colors: dark soot inside orbits, nose, and hollows
    col_attr = mesh.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    verts = mesh.vertices
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            bco = verts[mesh.loops[li].vertex_index].co
            gx, gy, gz = bco.x, bco.z, -bco.y
            r, g, b = 0.84, 0.79, 0.69

            # Darken eye sockets
            for sx in (-0.155, 0.155):
                d_eye = math.sqrt(((gx - sx) / 0.115) ** 2 + ((gy - 0.175) / 0.095) ** 2)
                if d_eye < 1.0 and gz > 0.16:
                    w = (1.0 - d_eye) ** 0.9
                    r *= (1.0 - w * 0.78)
                    g *= (1.0 - w * 0.82)
                    b *= (1.0 - w * 0.82)

            # Darken nasal cavity
            d_nose = math.sqrt((gx / 0.062) ** 2 + ((gy - 0.065) / 0.085) ** 2)
            if d_nose < 1.0 and gz > 0.22:
                w = (1.0 - d_nose) ** 0.9
                r *= (1.0 - w * 0.85)
                g *= (1.0 - w * 0.88)
                b *= (1.0 - w * 0.88)

            # Subtle skull grime at base & rear
            if gy < 0.0:
                ao = max(0.35, 1.0 + gy * 1.4)
                r *= ao
                g *= ao
                b *= ao

            col_attr.data[li].color = (max(0.03, r), max(0.03, g), max(0.03, b), 1.0)
    return obj


def _build_jaw_node(mat_metal, mat_bone):
    """Articulated mechanical & bone mandible with origin at TMJ hinge (0, -0.02, 0.04)."""
    hinge_g = (0.0, -0.02, 0.04)
    bm_metal = bmesh.new()

    # U-shaped armored mandible arch (local coords relative to hinge)
    arch_pts = []
    for i in range(11):
        t = -1.0 + 2.0 * (float(i) / 10.0)
        ang = t * 1.25
        lx = math.sin(ang) * 0.145
        lz = 0.04 + math.cos(ang) * 0.24
        ly = -0.14 - math.cos(ang) * 0.035 + (abs(t) ** 2) * 0.09
        # Convert local Godot coords to Blender local
        arch_pts.append((lx, ly, lz))

    _add_tube(bm_metal, arch_pts, 0.032, 0.032, segs=8)

    # Chin armor plate
    m_chin = Matrix.Translation(dc.g2b(0.0, -0.175, 0.285)) @ Matrix.Diagonal((0.11, 0.06, 0.055, 1.0))
    bmesh.ops.create_icosphere(bm_metal, subdivisions=2, radius=1.0, matrix=m_chin)

    # Left & right cheek hydraulic pistons
    for side in (-1.0, 1.0):
        _add_tube(bm_metal, [(side * 0.155, -0.01, 0.01), (side * 0.14, -0.12, 0.16)], 0.018, 0.014, segs=8)

    # 8 metallic/bone lower teeth
    for ti in range(8):
        ang = -0.55 + (float(ti) / 7.0) * 1.10
        tx = math.sin(ang) * 0.12
        tz = 0.165 + math.cos(ang) * 0.12
        ty = -0.125
        m_tooth = Matrix.Translation(dc.g2b(tx, ty, tz)) @ Matrix.Diagonal((0.012, 0.011, 0.032, 1.0))
        bmesh.ops.create_icosphere(bm_metal, subdivisions=2, radius=1.0, matrix=m_tooth)

    bmesh.ops.recalc_face_normals(bm_metal, faces=bm_metal.faces)
    bmesh.ops.triangulate(bm_metal, faces=bm_metal.faces[:])
    mesh = bpy.data.meshes.new("JawNode_Mesh")
    bm_metal.to_mesh(mesh)
    bm_metal.free()

    jaw_obj = bpy.data.objects.new("JawNode", mesh)
    bpy.context.collection.objects.link(jaw_obj)
    jaw_obj.location = dc.g2b(*hinge_g)
    jaw_obj.data.materials.append(mat_metal)
    _smooth_mesh_obj(jaw_obj)
    dc.apply_box_uv(jaw_obj, 0.4)
    dc.paint_weathering(jaw_obj, base_tint=(0.76, 0.78, 0.80), ground_ao=False)
    return jaw_obj


def _build_cyber_implants(mat_rivets, mat_metal, mat_circuit, mat_brass, mat_eye_glow, mat_amber):
    """Occipital armor cowl, rivets, temple circuits, antennae, and ocular scanner."""
    # 1. Contoured occipital/parietal armor cowl
    bm_cowl = bmesh.new()
    bmesh.ops.create_icosphere(bm_cowl, subdivisions=3, radius=0.415)
    keep_faces = []
    for f in bm_cowl.faces:
        c = f.calc_center_median()
        gx, gy, gz = c.x, c.z, -c.y
        if gy > 0.14 and gz < 0.18:
            keep_faces.append(f)
    del_faces = [f for f in bm_cowl.faces if f not in keep_faces]
    bmesh.ops.delete(bm_cowl, geom=del_faces, context='FACES')
    for v in bm_cowl.verts:
        gx, gy, gz = v.co.x * 0.92, v.co.z * 1.03 + 0.12, -v.co.y * 1.19
        v.co = dc.g2b(gx, gy, gz)
    bmesh.ops.solidify(bm_cowl, geom=bm_cowl.faces[:], thickness=0.024)
    dc._finalize_bmesh_obj("CyberCowl", bm_cowl, (0, 0, 0), (0, 0, 0), mat_rivets, uv_tile=0.4, weathering={"base_tint": (0.72, 0.74, 0.76), "ground_ao": False})
    _smooth_mesh_obj(bpy.data.objects["CyberCowl"])

    # 2. Hex rivets along cowl rim + dorsal sensor spine + twin comms antennae
    bm_bits = bmesh.new()
    for ri in range(9):
        ang = -0.9 + float(ri) * (1.8 / 8.0)
        rx = math.sin(ang) * 0.34
        rz = -0.05 + math.cos(ang) * 0.22 - 0.15
        ry = 0.28 + math.cos(ang * 0.8) * 0.08
        m_r = Matrix.Translation(dc.g2b(rx, ry, rz)) @ Matrix.Scale(0.016, 4)
        bmesh.ops.create_icosphere(bm_bits, subdivisions=1, radius=1.0, matrix=m_r)

    # Dorsal ridge & twin whip antennae
    _add_tube(bm_bits, [(0.0, 0.54, -0.05), (0.0, 0.50, -0.24), (0.0, 0.36, -0.40)], 0.032, 0.022, segs=8)
    _add_tube(bm_bits, [(-0.10, 0.48, -0.18), (-0.14, 0.82, -0.26)], 0.014, 0.005, segs=6)
    _add_tube(bm_bits, [(0.10, 0.48, -0.18), (0.12, 0.70, -0.24)], 0.012, 0.005, segs=6)

    # Left ocular machined shutter bezel (at x=-0.155, y=0.175, z=0.335)
    m_bez = Matrix.Translation(dc.g2b(-0.155, 0.175, 0.325)) @ Matrix.Rotation(math.radians(90.0), 4, 'X')
    bmesh.ops.create_cone(bm_bits, cap_ends=True, cap_tris=False, segments=16, radius1=0.095, radius2=0.082, depth=0.11, matrix=m_bez)

    # Right ocular tactical rangefinder housing
    m_rng = Matrix.Translation(dc.g2b(0.155, 0.175, 0.31)) @ Matrix.Rotation(math.radians(90.0), 4, 'X')
    bmesh.ops.create_cone(bm_bits, cap_ends=True, cap_tris=False, segments=12, radius1=0.055, radius2=0.048, depth=0.10, matrix=m_rng)

    dc._finalize_bmesh_obj("CyberHardware", bm_bits, (0, 0, 0), (0, 0, 0), mat_metal, uv_tile=0.4, weathering={"base_tint": (0.78, 0.80, 0.84), "ground_ao": False})
    _smooth_mesh_obj(bpy.data.objects["CyberHardware"])

    # 3. Left EyeSensor (separate object so Godot drives its glowing crimson emission!)
    bm_eye = bmesh.new()
    m_eye = Matrix.Translation(dc.g2b(-0.155, 0.175, 0.375)) @ Matrix.Diagonal((0.062, 0.062, 0.045, 1.0))
    bmesh.ops.create_icosphere(bm_eye, subdivisions=3, radius=1.0, matrix=m_eye)
    dc._finalize_bmesh_obj("EyeSensor", bm_eye, (0, 0, 0), (0, 0, 0), mat_eye_glow, uv_tile=0.2, weathering={"base_tint": (1.0, 1.0, 1.0), "ground_ao": False})
    _smooth_mesh_obj(bpy.data.objects["EyeSensor"])

    # 4. Right eye amber laser diode
    bm_diode = bmesh.new()
    m_d = Matrix.Translation(dc.g2b(0.155, 0.175, 0.365))
    bmesh.ops.create_icosphere(bm_diode, subdivisions=2, radius=0.026, matrix=m_d)
    dc._finalize_bmesh_obj("RightDiode", bm_diode, (0, 0, 0), (0, 0, 0), mat_amber, uv_tile=0.2, weathering={"base_tint": (1.0, 1.0, 1.0), "ground_ao": False})

    # 5. Temple circuit plates
    bm_circ = bmesh.new()
    for sx in (-1.0, 1.0):
        m_c = Matrix.Translation(dc.g2b(sx * 0.325, 0.16, 0.06)) @ Matrix.Diagonal((0.035, 0.11, 0.075, 1.0))
        bmesh.ops.create_icosphere(bm_circ, subdivisions=2, radius=1.0, matrix=m_c)
    dc._finalize_bmesh_obj("TempleCircuits", bm_circ, (0, 0, 0), (0, 0, 0), mat_circuit, uv_tile=0.25, weathering={"base_tint": (0.85, 0.85, 0.88), "ground_ao": False})


def _build_spine_and_cables(mat_bone, mat_metal):
    """Dangling cervical spine vertebrae & frayed power cables beneath skull base."""
    bm_spine = bmesh.new()
    for vi in range(4):
        vy = -0.10 - float(vi) * 0.095
        vz = -0.06 - float(vi) * 0.022
        vr = 0.068 - float(vi) * 0.008
        m_v = Matrix.Translation(dc.g2b(0.0, vy, vz)) @ Matrix.Diagonal((vr, vr * 0.85, 0.042, 1.0))
        bmesh.ops.create_icosphere(bm_spine, subdivisions=2, radius=1.0, matrix=m_v)
        # Spinous process at back of vertebra
        m_sp = Matrix.Translation(dc.g2b(0.0, vy - 0.01, vz - vr * 0.9)) @ Matrix.Diagonal((0.018, 0.045, 0.022, 1.0))
        bmesh.ops.create_icosphere(bm_spine, subdivisions=1, radius=1.0, matrix=m_sp)
    dc._finalize_bmesh_obj("CervicalSpine", bm_spine, (0, 0, 0), (0, 0, 0), mat_bone, uv_tile=0.3, weathering={"base_tint": (0.68, 0.62, 0.54), "ground_ao": False})
    _smooth_mesh_obj(bpy.data.objects["CervicalSpine"])

    bm_cab = bmesh.new()
    cable_paths = [
        [(-0.08, -0.06, -0.08), (-0.12, -0.26, -0.12), (-0.15, -0.46, -0.18)],
        [(0.09, -0.06, -0.08), (0.14, -0.24, -0.11), (0.18, -0.42, -0.16)],
        [(-0.03, -0.08, -0.12), (-0.05, -0.32, -0.19), (-0.02, -0.52, -0.22)],
        [(0.04, -0.08, -0.12), (0.07, -0.28, -0.16), (0.05, -0.46, -0.21)],
    ]
    for cp in cable_paths:
        _add_tube(bm_cab, cp, 0.016, 0.010, segs=6)
    dc._finalize_bmesh_obj("DanglingCables", bm_cab, (0, 0, 0), (0, 0, 0), mat_metal, uv_tile=0.3, weathering={"base_tint": (0.55, 0.58, 0.62), "ground_ao": False})
    _smooth_mesh_obj(bpy.data.objects["DanglingCables"])


def _build_thruster_pod(side: float, mat_rust, mat_metal, mat_brass, mat_plasma):
    """Sculpted aerodynamic micro-turbine pod with cooling fins and plasma nozzle."""
    tag = "Left" if side < 0 else "Right"
    bm_body = bmesh.new()
    # Curved mounting pylon from skull temple to pod
    _add_tube(bm_body, [(side * 0.28, 0.12, -0.06), (side * 0.42, 0.08, -0.12), (side * 0.52, 0.04, -0.14)], 0.038, 0.030, segs=8)
    # Tapered turbine cowling (tilted slightly forward-down for hover thrust)
    _add_tube(bm_body, [(side * 0.52, 0.24, -0.06), (side * 0.52, 0.04, -0.14), (side * 0.52, -0.18, -0.23)], 0.115, 0.135, segs=16)

    # 6 radial cooling fins around pod
    for fi in range(6):
        ang = float(fi) * (math.tau / 6.0)
        fx = side * 0.52 + math.cos(ang) * 0.125
        fz = -0.14 + math.sin(ang) * 0.125
        _add_tube(bm_body, [(fx, 0.15, fz + 0.04), (fx, -0.08, fz - 0.05)], 0.012, 0.012, segs=4)

    dc._finalize_bmesh_obj(f"{tag}ThrusterBody", bm_body, (0, 0, 0), (0, 0, 0), mat_rust, uv_tile=0.45, weathering={"base_tint": (0.75, 0.72, 0.70), "ground_ao": False})
    _smooth_mesh_obj(bpy.data.objects[f"{tag}ThrusterBody"])

    # Brass intake ring
    bm_in = bmesh.new()
    _add_tube(bm_in, [(side * 0.52, 0.26, -0.05), (side * 0.52, 0.21, -0.07)], 0.128, 0.122, segs=16)
    dc._finalize_bmesh_obj(f"{tag}ThrusterIntake", bm_in, (0, 0, 0), (0, 0, 0), mat_brass, uv_tile=0.4, weathering={"base_tint": (0.92, 0.85, 0.65), "ground_ao": False})
    _smooth_mesh_obj(bpy.data.objects[f"{tag}ThrusterIntake"])

    # Glowing plasma exhaust nozzle
    bm_noz = bmesh.new()
    m_noz = Matrix.Translation(dc.g2b(side * 0.52, -0.19, -0.235)) @ Matrix.Rotation(math.radians(22.0), 4, 'X')
    bmesh.ops.create_cone(bm_noz, cap_ends=True, cap_tris=False, segments=14, radius1=0.095, radius2=0.085, depth=0.05, matrix=m_noz)
    dc._finalize_bmesh_obj(f"{tag}ThrusterNozzle", bm_noz, (0, 0, 0), (0, 0, 0), mat_plasma, uv_tile=0.2, weathering={"base_tint": (1.0, 1.0, 1.0), "ground_ao": False})


def build_skull_drone():
    dc.clear_scene()

    mat_bone = dc.make_pbr_mat("Skull_Bone", "skull_bone.png", tint=(0.82, 0.77, 0.67), roughness=0.72, metallic=0.08)
    mat_rivets = dc.make_pbr_mat("Cyber_Cowl", "plane_rivets.png", tint=(0.38, 0.40, 0.44), roughness=0.38, metallic=0.88)
    mat_metal = dc.make_pbr_mat("Cyber_Metal", "blued_metal.png", tint=(0.32, 0.34, 0.38), roughness=0.32, metallic=0.92)
    mat_rust = dc.make_pbr_mat("Thruster_Rust", "corrugated_rust.png", tint=(0.56, 0.50, 0.48), roughness=0.48, metallic=0.80)
    mat_circuit = dc.make_pbr_mat("Temple_Circuit", "cyber_circuit.png", tint=(0.34, 0.44, 0.48), roughness=0.30, metallic=0.75, emission=(0.9, 0.15, 0.10), emission_strength=0.6)
    mat_brass = dc.make_pbr_mat("Intake_Brass", "", tint=(0.82, 0.64, 0.26), roughness=0.28, metallic=0.92)
    mat_eye_glow = dc.make_pbr_mat("Eye_Scanner_Red", "", tint=(1.0, 0.10, 0.10), roughness=0.15, metallic=0.1, emission=(1.0, 0.12, 0.12), emission_strength=3.5)
    mat_amber = dc.make_pbr_mat("Diode_Amber", "", tint=(1.0, 0.70, 0.12), roughness=0.2, emission=(1.0, 0.72, 0.15), emission_strength=2.5)
    mat_plasma = dc.make_pbr_mat("Thruster_Plasma", "", tint=(0.25, 0.75, 1.0), roughness=0.2, emission=(0.35, 0.85, 1.0), emission_strength=3.2)

    _sculpt_cranium(mat_bone)
    _build_jaw_node(mat_metal, mat_bone)
    _build_cyber_implants(mat_rivets, mat_metal, mat_circuit, mat_brass, mat_eye_glow, mat_amber)
    _build_spine_and_cables(mat_bone, mat_metal)
    _build_thruster_pod(-1.0, mat_rust, mat_metal, mat_brass, mat_plasma)
    _build_thruster_pod(1.0, mat_rust, mat_metal, mat_brass, mat_plasma)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    dc.export_glb(OUT_PATH)
    print("SKULL_DRONE_BUILT_OK")


if __name__ == "__main__":
    build_skull_drone()
