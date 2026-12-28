import os
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

TEX_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\props"


def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot (X, Y-up, Z) coordinates to Blender (X, Y-depth, Z-up) for export_yup=True."""
    return Vector((gx, -gz, gy))


def rot_g2b(rx_deg: float, ry_deg: float, rz_deg: float) -> Euler:
    """Convert Godot Euler angles (degrees) to Blender Euler via matrix conjugation."""
    # M_g2b maps Godot (x, y, z) -> Blender (x, -z, y)
    m_g2b = Matrix((
        (1.0,  0.0, 0.0),
        (0.0,  0.0, -1.0),
        (0.0,  1.0, 0.0),
    ))
    e_g = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), 'YXZ')
    m_b = m_g2b @ e_g.to_matrix() @ m_g2b.inverted()
    return m_b.to_euler('XYZ')


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(
    name: str,
    tex_filename: str = "",
    tint=(1.0, 1.0, 1.0),
    roughness: float = 0.85,
    metallic: float = 0.0,
    emission=None,
    emission_strength: float = 0.0,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    vcol_node = nt.nodes.new("ShaderNodeVertexColor")
    vcol_node.layer_name = "Col"
    vcol_node.location = (-350, -80)

    if tex_filename:
        tex_path = os.path.join(TEX_DIR, tex_filename)
        if os.path.exists(tex_path):
            img = bpy.data.images.load(tex_path, check_existing=True)
            tex_node = nt.nodes.new("ShaderNodeTexImage")
            tex_node.image = img
            tex_node.location = (-350, 140)

            src_color = tex_node.outputs["Color"]
            if tint != (1.0, 1.0, 1.0):
                mix_tint = nt.nodes.new("ShaderNodeMix")
                mix_tint.data_type = 'RGBA'
                mix_tint.blend_type = 'MULTIPLY'
                mix_tint.location = (-160, 140)
                mix_tint.inputs["Factor"].default_value = 1.0
                mix_tint.inputs["B"].default_value = (tint[0], tint[1], tint[2], 1.0)
                nt.links.new(src_color, mix_tint.inputs["A"])
                src_color = mix_tint.outputs["Result"]

            mix_vcol = nt.nodes.new("ShaderNodeMix")
            mix_vcol.data_type = 'RGBA'
            mix_vcol.blend_type = 'MULTIPLY'
            mix_vcol.location = (-20, 40)
            mix_vcol.inputs["Factor"].default_value = 1.0
            nt.links.new(src_color, mix_vcol.inputs["A"])
            nt.links.new(vcol_node.outputs["Color"], mix_vcol.inputs["B"])
            nt.links.new(mix_vcol.outputs["Result"], bsdf.inputs["Base Color"])

            # Автоматическое подключение PBR Normal Map (<name>_normal.png)
            stem = os.path.splitext(tex_filename)[0]
            norm_path = os.path.join(TEX_DIR, f"{stem}_normal.png")
            if os.path.exists(norm_path):
                n_img = bpy.data.images.load(norm_path, check_existing=True)
                n_img.colorspace_settings.name = 'Non-Color'
                n_tex = nt.nodes.new("ShaderNodeTexImage")
                n_tex.image = n_img
                n_tex.location = (-350, -300)
                n_map = nt.nodes.new("ShaderNodeNormalMap")
                n_map.location = (-100, -300)
                n_map.inputs["Strength"].default_value = 1.15
                nt.links.new(n_tex.outputs["Color"], n_map.inputs["Color"])
                nt.links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])
        else:
            mix_vcol = nt.nodes.new("ShaderNodeMix")
            mix_vcol.data_type = 'RGBA'
            mix_vcol.blend_type = 'MULTIPLY'
            mix_vcol.location = (-60, 40)
            mix_vcol.inputs["Factor"].default_value = 1.0
            mix_vcol.inputs["A"].default_value = (tint[0], tint[1], tint[2], 1.0)
            nt.links.new(vcol_node.outputs["Color"], mix_vcol.inputs["B"])
            nt.links.new(mix_vcol.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        mix_vcol = nt.nodes.new("ShaderNodeMix")
        mix_vcol.data_type = 'RGBA'
        mix_vcol.blend_type = 'MULTIPLY'
        mix_vcol.location = (-60, 40)
        mix_vcol.inputs["Factor"].default_value = 1.0
        mix_vcol.inputs["A"].default_value = (tint[0], tint[1], tint[2], 1.0)
        nt.links.new(vcol_node.outputs["Color"], mix_vcol.inputs["B"])
        nt.links.new(mix_vcol.outputs["Result"], bsdf.inputs["Base Color"])

    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def apply_box_uv(obj, meters_per_tile: float = 2.5) -> None:
    """Headless triplanar box UV projection in world/object meters."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    scale = 1.0 / max(meters_per_tile, 0.05)

    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)

    bm.to_mesh(mesh)
    bm.free()


def paint_weathering(
    obj,
    base_tint=(0.82, 0.80, 0.78),
    blood_spots=None,
    scorch_spots=None,
    ground_ao: bool = True,
) -> None:
    """Bake vertex-color weathering (tint, ground AO, scorch marks, dried blood) into attribute 'Col'."""
    mesh = obj.data
    if "Col" in mesh.color_attributes:
        col_attr = mesh.color_attributes["Col"]
    else:
        col_attr = mesh.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')

    blood_list = [g2b(p[0], p[1], p[2]) for p in (blood_spots or [])]
    blood_r = [p[3] for p in (blood_spots or [])]
    scorch_list = [g2b(p[0], p[1], p[2]) for p in (scorch_spots or [])]
    scorch_r = [p[3] for p in (scorch_spots or [])]

    mw = obj.matrix_world
    verts = mesh.vertices

    for poly in mesh.polygons:
        for li in poly.loop_indices:
            v_co = mw @ verts[mesh.loops[li].vertex_index].co
            r, g, b = base_tint[0], base_tint[1], base_tint[2]

            # Ground contact AO (Blender Z is Godot Y)
            if ground_ao and v_co.z < 0.75:
                ao = 0.56 + 0.44 * max(0.0, min(1.0, v_co.z / 0.75))
                r *= ao
                g *= ao
                b *= ao

            # Subtle height grime noise
            n_val = math.sin(v_co.x * 2.3 + v_co.y * 1.9) * math.cos(v_co.z * 3.1) * 0.06
            r = max(0.02, min(1.0, r + n_val))
            g = max(0.02, min(1.0, g + n_val))
            b = max(0.02, min(1.0, b + n_val))

            # Scorch marks
            for idx, sp in enumerate(scorch_list):
                d = (v_co - sp).length
                rad = scorch_r[idx]
                if d < rad:
                    w = (1.0 - d / rad) ** 1.5
                    r = r * (1.0 - w * 0.80) + 0.06 * w * 0.80
                    g = g * (1.0 - w * 0.82) + 0.05 * w * 0.82
                    b = b * (1.0 - w * 0.84) + 0.05 * w * 0.84

            # Dried arterial blood stains
            for idx, bp in enumerate(blood_list):
                d = (v_co - bp).length
                rad = blood_r[idx]
                if d < rad:
                    w = (1.0 - d / rad) ** 1.4
                    r = r * (1.0 - w * 0.65) + 0.36 * w * 0.65
                    g = g * (1.0 - w * 0.90) + 0.015 * w * 0.90
                    b = b * (1.0 - w * 0.90) + 0.015 * w * 0.90

            col_attr.data[li].color = (r, g, b, 1.0)


def _finalize_bmesh_obj(name: str, bm: bmesh.types.BMesh, center_g, rot_deg_g, mat, uv_tile=2.5, weathering=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Гарантированная триангуляция для 100% точного trimesh-коллайдера в Godot
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = g2b(center_g[0], center_g[1], center_g[2])
    if rot_deg_g != (0.0, 0.0, 0.0):
        obj.rotation_euler = rot_g2b(rot_deg_g[0], rot_deg_g[1], rot_deg_g[2])
    if mat:
        obj.data.materials.append(mat)

    apply_box_uv(obj, uv_tile)
    if weathering is not None:
        paint_weathering(obj, **weathering)
    else:
        paint_weathering(obj)
    return obj


def make_beveled_block(
    name: str,
    size_g,
    center_g,
    rot_deg_g=(0.0, 0.0, 0.0),
    mat=None,
    bevel: float = 0.05,
    segs: int = 2,
    broken_top: bool = False,
    seed: int = 0,
    uv_tile: float = 2.5,
    weathering=None,
):
    """Create a beveled stone/concrete/metal block in Godot dimensions (sx, sy, sz)."""
    rng = random.Random(seed)
    sx, sy, sz = size_g
    bm = bmesh.new()

    if broken_top:
        # Build subdivided top grid to sculpt jagged broken edges
        nx = max(4, int(sx / 0.8))
        ny = max(2, int(sz / 0.8))
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(sx, sz, sy), verts=bm.verts)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=max(2, min(5, nx // 2)), use_grid_fill=True)
        top_z = sy * 0.5
        for v in bm.verts:
            if v.co.z > top_z - 0.15:
                drop = rng.uniform(0.0, min(0.55, sy * 0.35))
                # Deeper cracks near center/random
                wave = 0.5 + 0.5 * math.sin(v.co.x * 1.4 + seed) * math.cos(v.co.y * 1.7 - seed)
                v.co.z -= drop * (0.35 + 0.65 * wave)
                v.co.x += rng.uniform(-0.06, 0.06)
                v.co.y += rng.uniform(-0.06, 0.06)
    else:
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(sx, sz, sy), verts=bm.verts)

    if bevel > 0.002:
        bmesh.ops.bevel(
            bm,
            geom=bm.edges[:],
            offset=min(bevel, min(sx, sy, sz) * 0.18),
            segments=segs,
            affect='EDGES',
            clamp_overlap=True,
        )

    return _finalize_bmesh_obj(name, bm, center_g, rot_deg_g, mat, uv_tile, weathering)


def make_arched_wall(
    name: str,
    width: float,
    height: float,
    thickness: float,
    arch_w: float,
    arch_h: float,
    center_g,
    rot_y_deg: float = 0.0,
    mat=None,
    pointed: bool = False,
    broken_top: bool = False,
    seed: int = 0,
    uv_tile: float = 2.5,
    weathering=None,
):
    """Build a thick masonry wall with a real semicircular or pointed Persian arch opening."""
    rng = random.Random(seed)
    bm = bmesh.new()

    hw = width * 0.5
    haw = min(arch_w * 0.5, hw - 0.35)
    spring_z = min(arch_h - haw * (1.25 if pointed else 1.0), height - 0.7)
    spring_z = max(0.5, spring_z)

    # Outer profile in XZ (Blender X=width, Z=height, extruded along Blender Y=thickness)
    arch_pts = []
    steps = 12
    # Right jamb bottom -> spring
    arch_pts.append(Vector((haw, 0.0, -height * 0.5)))
    arch_pts.append(Vector((haw, 0.0, -height * 0.5 + spring_z)))

    for i in range(1, steps):
        t = float(i) / float(steps)
        ang = t * math.pi
        ax = math.cos(ang) * haw
        if pointed:
            # Pointed Persian ogee/lancet arch
            az = math.sin(ang) * haw * 1.25 + (1.0 - abs(ax / haw)) * 0.28
        else:
            az = math.sin(ang) * haw
        arch_pts.append(Vector((ax, 0.0, -height * 0.5 + spring_z + az)))

    arch_pts.append(Vector((-haw, 0.0, -height * 0.5 + spring_z)))
    arch_pts.append(Vector((-haw, 0.0, -height * 0.5)))

    # Build front face polygon loop by connecting left pier, arch, right pier
    # Split into left pier + arch lintel + right pier quads for clean convex/watertight geometry
    v_bl_out = bm.verts.new((-hw, -thickness * 0.5, -height * 0.5))
    v_tl_out = bm.verts.new((-hw, -thickness * 0.5, height * 0.5))
    v_tr_out = bm.verts.new((hw, -thickness * 0.5, height * 0.5))
    v_br_out = bm.verts.new((hw, -thickness * 0.5, -height * 0.5))

    v_bl_in = bm.verts.new((-haw, -thickness * 0.5, -height * 0.5))
    v_br_in = bm.verts.new((haw, -thickness * 0.5, -height * 0.5))

    # Top edge points matching arch X
    arch_top_verts = []
    for pt in arch_pts[1:-1]:
        top_z = height * 0.5
        if broken_top:
            top_z -= rng.uniform(0.0, min(0.45, height * 0.14))
        va = bm.verts.new((pt.x, -thickness * 0.5, pt.z))
        vt = bm.verts.new((pt.x, -thickness * 0.5, top_z))
        arch_top_verts.append((va, vt))

    # Left pier face
    bm.faces.new([v_bl_out, v_bl_in, arch_top_verts[-1][0], arch_top_verts[-1][1], v_tl_out])
    # Right pier face
    bm.faces.new([v_br_in, v_br_out, v_tr_out, arch_top_verts[0][1], arch_top_verts[0][0]])

    # Arch ring segments above opening (from right spring to left spring)
    for i in range(len(arch_top_verts) - 1):
        va0, vt0 = arch_top_verts[i]
        va1, vt1 = arch_top_verts[i + 1]
        bm.faces.new([va0, vt0, vt1, va1])

    # Extrude entire front face along +Y by thickness
    geom_front = bm.faces[:]
    res = bmesh.ops.extrude_face_region(bm, geom=geom_front)
    extr_verts = [g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=extr_verts, vec=(0.0, thickness, 0.0))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.035, segments=1, affect='EDGES', clamp_overlap=True)

    return _finalize_bmesh_obj(name, bm, center_g, (0.0, rot_y_deg, 0.0), mat, uv_tile, weathering)


def make_fluted_column(
    name: str,
    radius: float,
    height: float,
    center_g,
    rot_deg_g=(0.0, 0.0, 0.0),
    mat_shaft=None,
    mat_cap=None,
    flutes: int = 16,
    broken_top: bool = False,
    seed: int = 0,
    weathering=None,
):
    """Create a classical fluted column with plinth, torus base, fluted shaft, and capital (or broken top)."""
    rng = random.Random(seed)
    created = []

    # 1. Square plinth + torus base
    plinth_h = 0.38
    p_obj = make_beveled_block(
        name + "_Plinth",
        (radius * 3.1, plinth_h, radius * 3.1),
        (center_g[0], center_g[1] + plinth_h * 0.5, center_g[2]),
        rot_deg_g,
        mat_cap or mat_shaft,
        bevel=0.04,
        weathering=weathering,
    )
    created.append(p_obj)

    # 2. Fluted shaft
    bm = bmesh.new()
    shaft_h = max(0.6, height - (0.38 if broken_top else 0.95))
    segs = flutes * 2
    rings = 7
    ring_verts = []
    for r_i in range(rings + 1):
        t = float(r_i) / float(rings)
        z = t * shaft_h
        # Slight entasis taper
        rad_base = radius * (1.0 - 0.12 * t)
        row = []
        for s_i in range(segs):
            ang = float(s_i) / float(segs) * TAU_VAL
            flute_indent = 0.91 if (s_i % 2 == 1 and 0.05 < t < 0.95) else 1.0
            rad = rad_base * flute_indent
            if broken_top and r_i == rings:
                z_v = z - rng.uniform(0.0, min(0.55, shaft_h * 0.3))
            else:
                z_v = z
            row.append(bm.verts.new((math.cos(ang) * rad, math.sin(ang) * rad, z_v)))
        ring_verts.append(row)

    for r_i in range(rings):
        for s_i in range(segs):
            ns = (s_i + 1) % segs
            bm.faces.new([
                ring_verts[r_i][s_i],
                ring_verts[r_i][ns],
                ring_verts[r_i + 1][ns],
                ring_verts[r_i + 1][s_i],
            ])
    bm.faces.new(list(reversed(ring_verts[0])))
    bm.faces.new(ring_verts[-1])

    shaft_obj = _finalize_bmesh_obj(
        name + "_Shaft",
        bm,
        (center_g[0], center_g[1] + plinth_h, center_g[2]),
        rot_deg_g,
        mat_shaft,
        uv_tile=2.0,
        weathering=weathering,
    )
    created.append(shaft_obj)

    # 3. Capital if intact
    if not broken_top:
        cap_y = center_g[1] + plinth_h + shaft_h
        cap_obj = make_beveled_block(
            name + "_Capital",
            (radius * 2.9, 0.42, radius * 2.9),
            (center_g[0], cap_y + 0.21, center_g[2]),
            rot_deg_g,
            mat_cap or mat_shaft,
            bevel=0.05,
            weathering=weathering,
        )
        created.append(cap_obj)

    return created


TAU_VAL = math.pi * 2.0


def make_rebar_cluster(name: str, origin_g, dir_g, count: int, mat, seed: int = 0):
    """Create bent rusted rebar rods protruding from shattered concrete."""
    rng = random.Random(seed)
    bm = bmesh.new()
    base_dir = g2b(dir_g[0], dir_g[1], dir_g[2]).normalized()

    for i in range(count):
        off = Vector((rng.uniform(-0.45, 0.45), rng.uniform(-0.45, 0.45), rng.uniform(-0.35, 0.35)))
        p0 = off
        d1 = (base_dir + Vector((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), rng.uniform(-0.3, 0.4)))).normalized()
        l1 = rng.uniform(0.45, 0.85)
        p1 = p0 + d1 * l1
        d2 = (d1 + Vector((rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(-0.5, 0.2)))).normalized()
        l2 = rng.uniform(0.35, 0.70)
        p2 = p1 + d2 * l2

        pts = [p0, p1, p2]
        rad = 0.018
        rings = []
        for idx, pt in enumerate(pts):
            tang = (pts[min(idx + 1, 2)] - pts[max(idx - 1, 0)]).normalized()
            up = Vector((0, 0, 1)) if abs(tang.z) < 0.9 else Vector((1, 0, 0))
            rx = tang.cross(up).normalized()
            ry = tang.cross(rx).normalized()
            ring = []
            for s in range(6):
                ang = float(s) / 6.0 * TAU_VAL
                ring.append(bm.verts.new(pt + (rx * math.cos(ang) + ry * math.sin(ang)) * rad))
            rings.append(ring)
        for r_i in range(2):
            for s in range(6):
                ns = (s + 1) % 6
                bm.faces.new([rings[r_i][s], rings[r_i][ns], rings[r_i + 1][ns], rings[r_i + 1][s]])
        bm.faces.new(rings[-1])

    return _finalize_bmesh_obj(name, bm, origin_g, (0.0, 0.0, 0.0), mat, uv_tile=1.0, weathering={"base_tint": (0.65, 0.55, 0.48), "ground_ao": False})


def make_rubble_pile(name: str, center_g, radius: float, count: int, mat, seed: int = 0, weathering=None):
    """Create chamfered irregular stone/concrete rubble chunks."""
    rng = random.Random(seed)
    bm = bmesh.new()
    for i in range(count):
        ang = rng.uniform(0.0, TAU_VAL)
        dist = rng.uniform(0.0, radius)
        sx = rng.uniform(0.28, 0.75)
        sy = rng.uniform(0.18, 0.45)
        sz = rng.uniform(0.26, 0.68)
        sub = bmesh.new()
        bmesh.ops.create_icosphere(sub, subdivisions=1, radius=0.5)
        for v in sub.verts:
            v.co.x *= sx * rng.uniform(0.8, 1.2)
            v.co.y *= sz * rng.uniform(0.8, 1.2)
            v.co.z *= sy * rng.uniform(0.8, 1.2)
        rot_m = Euler((rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3)), 'XYZ').to_matrix().to_4x4()
        bmesh.ops.transform(sub, matrix=rot_m, verts=sub.verts)
        bmesh.ops.translate(sub, vec=(math.cos(ang) * dist, math.sin(ang) * dist, sy * 0.35), verts=sub.verts)
        tmp_mesh = bpy.data.meshes.new("_tmp")
        sub.to_mesh(tmp_mesh)
        sub.free()
        bm.from_mesh(tmp_mesh)
        bpy.data.meshes.remove(tmp_mesh)

    return _finalize_bmesh_obj(name, bm, center_g, (0.0, 0.0, 0.0), mat, uv_tile=1.5, weathering=weathering)


def make_lathe_vessel(name: str, profile_rz, center_g, mat, segs: int = 16, weathering=None):
    """Create a lathe-revolved vessel from (radius, height_godot) points."""
    bm = bmesh.new()
    rings = []
    for r, y in profile_rz:
        row = []
        for s in range(segs):
            ang = float(s) / float(segs) * TAU_VAL
            row.append(bm.verts.new((math.cos(ang) * max(0.005, r), math.sin(ang) * max(0.005, r), y)))
        rings.append(row)

    for i in range(len(rings) - 1):
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new([rings[i][s], rings[i][ns], rings[i + 1][ns], rings[i + 1][s]])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

    return make_lathe_vessel_end() if False else _finalize_bmesh_obj(name, bm, center_g, (0.0, 0.0, 0.0), mat, uv_tile=1.2, weathering=weathering)


def make_sculpted_wall(
    name: str,
    size_g,
    center_g,
    rot_deg_g=(0.0, 0.0, 0.0),
    mat=None,
    cuts: int = 6,
    erode_amp: float = 0.045,
    broken_top: bool = False,
    panel_grooves: bool = False,
    battered: float = 0.0,
    seed: int = 0,
    uv_tile: float = 2.5,
    weathering=None,
):
    """High-poly subdivided wall with organic concrete/stone erosion, formwork grooves, battered slope, and broken top."""
    rng = random.Random(seed)
    sx, sy, sz = size_g
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sz, sy), verts=bm.verts)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=max(2, cuts), use_grid_fill=True)

    half_h = sy * 0.5
    for v in bm.verts:
        # Battered fortification slope (wider at bottom, narrower at top)
        if battered > 0.0:
            h_frac = (v.co.z + half_h) / max(0.01, sy)
            taper = 1.0 - battered * h_frac
            v.co.x *= taper
            v.co.y *= taper

        # Organic surface erosion
        n1 = math.sin(v.co.x * 2.1 + seed * 1.3) * math.cos(v.co.y * 2.3 - seed) * math.sin(v.co.z * 2.7)
        n2 = math.sin(v.co.x * 5.3 - v.co.z * 4.7 + seed) * 0.45
        disp = (n1 + n2) * erode_amp
        if abs(v.co.x) > sx * 0.35:
            v.co.x += disp * (1.0 if v.co.x > 0 else -1.0)
        if abs(v.co.y) > sz * 0.35:
            v.co.y += disp * (1.0 if v.co.y > 0 else -1.0)

        # Horizontal concrete formwork grooves
        if panel_grooves and abs(v.co.z) < half_h - 0.12:
            if abs((v.co.z + half_h) % 1.0 - 0.5) < 0.08:
                v.co.x *= 0.985
                v.co.y *= 0.985

        # Broken jagged top
        if broken_top and v.co.z > half_h - 0.18:
            wave = 0.5 + 0.5 * math.sin(v.co.x * 1.6 + seed) * math.cos(v.co.y * 1.8 - seed)
            v.co.z -= rng.uniform(0.05, min(0.65, sy * 0.32)) * (0.35 + 0.65 * wave)

    return _finalize_bmesh_obj(name, bm, center_g, rot_deg_g, mat, uv_tile, weathering)


def make_bolted_plate(
    name: str,
    size_g,
    center_g,
    rot_deg_g=(0.0, 0.0, 0.0),
    mat_plate=None,
    mat_bolts=None,
    bolts_x: int = 4,
    bolts_y: int = 2,
    weathering=None,
):
    """Beveled armor plate with protruding hexagonal/cylindrical bolt heads."""
    plate = make_beveled_block(name + "_Plate", size_g, center_g, rot_deg_g, mat=mat_plate, bevel=0.025, segs=2, weathering=weathering)
    sx, sy, sz = size_g
    bm = bmesh.new()
    for ix in range(max(2, bolts_x)):
        fx = -sx * 0.38 + (sx * 0.76) * (float(ix) / max(1, bolts_x - 1))
        for iy in range(max(2, bolts_y)):
            fy = -sy * 0.36 + (sy * 0.72) * (float(iy) / max(1, bolts_y - 1))
            for side in (-1.0, 1.0):
                sub = bmesh.new()
                bmesh.ops.create_cone(sub, cap_ends=True, cap_tris=False, segments=6, radius1=0.028, radius2=0.024, depth=0.03)
                bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=Euler((math.pi * 0.5, 0, 0)).to_matrix())
                bmesh.ops.translate(sub, verts=sub.verts, vec=(fx, side * (sz * 0.5 + 0.01), fy))
                tmp = bpy.data.meshes.new("_b")
                sub.to_mesh(tmp)
                sub.free()
                bm.from_mesh(tmp)
                bpy.data.meshes.remove(tmp)
    bolts = _finalize_bmesh_obj(name + "_Bolts", bm, center_g, rot_deg_g, mat_bolts or mat_plate, uv_tile=1.0, weathering=weathering)
    return [plate, bolts]


def make_spoked_wheel(name: str, radius: float, tube_r: float, spokes: int, center_g, rot_deg_g, mat):
    """Create a detailed spoked handwheel for bunker blast doors and hatches."""
    bm = bmesh.new()
    segs = 20
    ring_segs = 8
    # Outer torus ring in XY plane
    rings = []
    for i in range(segs):
        ang = float(i) / float(segs) * TAU_VAL
        c_pt = Vector((math.cos(ang) * radius, math.sin(ang) * radius, 0.0))
        rad_dir = Vector((math.cos(ang), math.sin(ang), 0.0))
        row = []
        for j in range(ring_segs):
            a2 = float(j) / float(ring_segs) * TAU_VAL
            pt = c_pt + rad_dir * (math.cos(a2) * tube_r) + Vector((0.0, 0.0, math.sin(a2) * tube_r))
            row.append(bm.verts.new(pt))
        rings.append(row)
    for i in range(segs):
        ni = (i + 1) % segs
        for j in range(ring_segs):
            nj = (j + 1) % ring_segs
            bm.faces.new([rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]])

    # Spokes + center hub
    for s in range(spokes):
        ang = float(s) / float(spokes) * TAU_VAL
        sub = bmesh.new()
        bmesh.ops.create_cone(sub, cap_ends=True, cap_tris=False, segments=6, radius1=tube_r * 0.65, radius2=tube_r * 0.65, depth=radius * 2.0)
        bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=Euler((math.pi * 0.5, 0, ang)).to_matrix())
        tmp = bpy.data.meshes.new("_sp")
        sub.to_mesh(tmp)
        sub.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)

    hub = bmesh.new()
    bmesh.ops.create_cone(hub, cap_ends=True, cap_tris=False, segments=10, radius1=tube_r * 2.2, radius2=tube_r * 2.2, depth=tube_r * 3.5)
    tmp_h = bpy.data.meshes.new("_hb")
    hub.to_mesh(tmp_h)
    hub.free()
    bm.from_mesh(tmp_h)
    bpy.data.meshes.remove(tmp_h)

    return _finalize_bmesh_obj(name, bm, center_g, rot_deg_g, mat, uv_tile=1.0)


def make_truss_tower(name: str, base_w: float, top_w: float, height: float, bays: int, center_g, mat):
    """Create a lattice steel communications mast with 4 corner legs and diagonal bracing."""
    bm = bmesh.new()

    def add_strut(p0: Vector, p1: Vector, rad: float):
        vec = p1 - p0
        ln = vec.length
        if ln < 0.01:
            return
        sub = bmesh.new()
        bmesh.ops.create_cone(sub, cap_ends=True, cap_tris=False, segments=6, radius1=rad, radius2=rad, depth=ln)
        mid = (p0 + p1) * 0.5
        quat = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=quat.to_matrix())
        bmesh.ops.translate(sub, verts=sub.verts, vec=mid)
        tmp = bpy.data.meshes.new("_st")
        sub.to_mesh(tmp)
        sub.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)

    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    # 4 legs
    for cx, cy in corners:
        p0 = Vector((cx * base_w * 0.5, cy * base_w * 0.5, 0.0))
        p1 = Vector((cx * top_w * 0.5, cy * top_w * 0.5, height))
        add_strut(p0, p1, 0.035)

    # Horizontal & diagonal braces per bay
    for b in range(bays):
        t0 = float(b) / float(bays)
        t1 = float(b + 1) / float(bays)
        w0 = (base_w + (top_w - base_w) * t0) * 0.5
        w1 = (base_w + (top_w - base_w) * t1) * 0.5
        z0 = t0 * height
        z1 = t1 * height
        for i in range(4):
            c0 = corners[i]
            c1 = corners[(i + 1) % 4]
            a0 = Vector((c0[0] * w0, c0[1] * w0, z0))
            b0 = Vector((c1[0] * w0, c1[1] * w0, z0))
            a1 = Vector((c0[0] * w1, c0[1] * w1, z1))
            b1 = Vector((c1[0] * w1, c1[1] * w1, z1))
            add_strut(a1, b1, 0.020)
            add_strut(a0, b1, 0.016)
            add_strut(b0, a1, 0.016)

    return _finalize_bmesh_obj(name, bm, center_g, (0.0, 0.0, 0.0), mat, uv_tile=1.5)


def make_flanged_pipe(name: str, pts_g, radius: float, mat_pipe, mat_flange=None, segs: int = 12):
    """Create a segmented pipe along Godot points with bolted flange rings at joints."""
    bm = bmesh.new()
    pts = [g2b(p[0], p[1], p[2]) for p in pts_g]
    for i in range(len(pts) - 1):
        p0, p1 = pts[i], pts[i + 1]
        vec = p1 - p0
        ln = vec.length
        if ln < 0.02:
            continue
        sub = bmesh.new()
        bmesh.ops.create_cone(sub, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius, depth=ln)
        quat = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=quat.to_matrix())
        bmesh.ops.translate(sub, verts=sub.verts, vec=(p0 + p1) * 0.5)
        tmp = bpy.data.meshes.new("_pp")
        sub.to_mesh(tmp)
        sub.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)

        # Flange collar
        fl = bmesh.new()
        bmesh.ops.create_cone(fl, cap_ends=True, cap_tris=False, segments=segs, radius1=radius * 1.28, radius2=radius * 1.28, depth=0.07)
        bmesh.ops.rotate(fl, verts=fl.verts, cent=(0, 0, 0), matrix=quat.to_matrix())
        bmesh.ops.translate(fl, verts=fl.verts, vec=p0)
        tmp_f = bpy.data.meshes.new("_fl")
        fl.to_mesh(tmp_f)
        fl.free()
        bm.from_mesh(tmp_f)
        bpy.data.meshes.remove(tmp_f)

    return _finalize_bmesh_obj(name, bm, (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), mat_pipe, uv_tile=1.5)


def make_dome_shell(name: str, radius: float, center_g, mat, broken_angle_deg: float = 115.0, segs: int = 24, rings: int = 10, weathering=None):
    """Create a thick-walled partially collapsed masonry dome."""
    bm = bmesh.new()
    thick = 0.34
    max_ang = math.radians(360.0 - broken_angle_deg)
    ang_steps = max(8, int(segs * (360.0 - broken_angle_deg) / 360.0))

    outer_r = []
    inner_r = []
    for r_i in range(rings + 1):
        phi = (float(r_i) / float(rings)) * (math.pi * 0.48)
        o_row = []
        i_row = []
        for s_i in range(ang_steps + 1):
            theta = (float(s_i) / float(ang_steps)) * max_ang
            ox = math.cos(phi) * math.cos(theta) * radius
            oy = math.cos(phi) * math.sin(theta) * radius
            oz = math.sin(phi) * radius
            ix = math.cos(phi) * math.cos(theta) * (radius - thick)
            iy = math.cos(phi) * math.sin(theta) * (radius - thick)
            iz = math.sin(phi) * (radius - thick)
            o_row.append(bm.verts.new((ox, oy, oz)))
            i_row.append(bm.verts.new((ix, iy, iz)))
        outer_r.append(o_row)
        inner_r.append(i_row)

    for r_i in range(rings):
        for s_i in range(ang_steps):
            bm.faces.new([outer_r[r_i][s_i], outer_r[r_i][s_i + 1], outer_r[r_i + 1][s_i + 1], outer_r[r_i + 1][s_i]])
            bm.faces.new([inner_r[r_i][s_i + 1], inner_r[r_i][s_i], inner_r[r_i + 1][s_i], inner_r[r_i + 1][s_i + 1]])

    # Cap cut edges
    for r_i in range(rings):
        bm.faces.new([outer_r[r_i][0], inner_r[r_i][0], inner_r[r_i + 1][0], outer_r[r_i + 1][0]])
        bm.faces.new([inner_r[r_i][-1], outer_r[r_i][-1], outer_r[r_i + 1][-1], inner_r[r_i + 1][-1]])

    return _finalize_bmesh_obj(name, bm, center_g, (0.0, 0.0, 0.0), mat, uv_tile=2.2, weathering=weathering)


def export_glb(export_path: str) -> None:
    os.makedirs(os.path.dirname(export_path), exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        export_yup=True,
        export_apply=True,
        export_materials='EXPORT',
        export_attributes=True,
        export_image_format='JPEG',
        export_jpeg_quality=85,
    )
    mesh_count = 0
    tri_count = 0
    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            mesh_count += 1
            tri_count += sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
    print(f"EXPORTED: {export_path} | meshes={mesh_count} | tris={tri_count} | mats={len(bpy.data.materials)}")
