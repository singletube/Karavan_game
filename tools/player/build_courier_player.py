import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

NPC_TEX_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\npcs"
PROP_TEX_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\props"
OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\player\courier_player.glb"


def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot (X, Y-up, Z; -Z is forward) to Blender (X, Y-depth, Z-up) for export_yup=True."""
    return Vector((gx, -gz, gy))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(
    name: str,
    tex_dir: str = "",
    tex_filename: str = "",
    tint=(1.0, 1.0, 1.0),
    roughness: float = 0.85,
    metallic: float = 0.0,
    normal_strength: float = 1.15,
    alpha: float = 1.0,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 1.0 and "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    vcol_node = nt.nodes.new("ShaderNodeVertexColor")
    vcol_node.layer_name = "Col"
    vcol_node.location = (-360, -80)

    tex_path = os.path.join(tex_dir, tex_filename) if (tex_dir and tex_filename) else ""
    if tex_path and os.path.exists(tex_path):
        img = bpy.data.images.load(tex_path, check_existing=True)
        tex_node = nt.nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        tex_node.location = (-360, 140)

        src_color = tex_node.outputs["Color"]
        if tint != (1.0, 1.0, 1.0):
            mix_tint = nt.nodes.new("ShaderNodeMix")
            mix_tint.data_type = "RGBA"
            mix_tint.blend_type = "MULTIPLY"
            mix_tint.location = (-160, 140)
            mix_tint.inputs["Factor"].default_value = 1.0
            mix_tint.inputs["B"].default_value = (tint[0], tint[1], tint[2], 1.0)
            nt.links.new(src_color, mix_tint.inputs["A"])
            src_color = mix_tint.outputs["Result"]

        mix_vcol = nt.nodes.new("ShaderNodeMix")
        mix_vcol.data_type = "RGBA"
        mix_vcol.blend_type = "MULTIPLY"
        mix_vcol.location = (-20, 40)
        mix_vcol.inputs["Factor"].default_value = 1.0
        nt.links.new(src_color, mix_vcol.inputs["A"])
        nt.links.new(vcol_node.outputs["Color"], mix_vcol.inputs["B"])
        nt.links.new(mix_vcol.outputs["Result"], bsdf.inputs["Base Color"])

        stem = os.path.splitext(tex_filename)[0]
        norm_path = os.path.join(tex_dir, f"{stem}_normal.png")
        if os.path.exists(norm_path):
            n_img = bpy.data.images.load(norm_path, check_existing=True)
            n_img.colorspace_settings.name = "Non-Color"
            n_tex = nt.nodes.new("ShaderNodeTexImage")
            n_tex.image = n_img
            n_tex.location = (-360, -300)
            n_map = nt.nodes.new("ShaderNodeNormalMap")
            n_map.location = (-100, -300)
            n_map.inputs["Strength"].default_value = normal_strength
            nt.links.new(n_tex.outputs["Color"], n_map.inputs["Color"])
            nt.links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])
    else:
        mix_vcol = nt.nodes.new("ShaderNodeMix")
        mix_vcol.data_type = "RGBA"
        mix_vcol.blend_type = "MULTIPLY"
        mix_vcol.location = (-60, 40)
        mix_vcol.inputs["Factor"].default_value = 1.0
        mix_vcol.inputs["A"].default_value = (tint[0], tint[1], tint[2], 1.0)
        nt.links.new(vcol_node.outputs["Color"], mix_vcol.inputs["B"])
        nt.links.new(mix_vcol.outputs["Result"], bsdf.inputs["Base Color"])

    return mat


def get_courier_materials() -> dict:
    return {
        "skin": make_pbr_mat("Mat_Skin", NPC_TEX_DIR, "human_skin.png", tint=(0.95, 0.90, 0.86), roughness=0.72, normal_strength=0.95),
        "eyeball": make_pbr_mat("Mat_Eyeball", "", "", tint=(0.86, 0.84, 0.80), roughness=0.15),
        "pupil": make_pbr_mat("Mat_Pupil", "", "", tint=(0.10, 0.08, 0.07), roughness=0.08),
        "hair": make_pbr_mat("Mat_Hair", "", "", tint=(0.16, 0.12, 0.09), roughness=0.90),
        "duster": make_pbr_mat("Mat_Duster", NPC_TEX_DIR, "duster_canvas.png", tint=(0.96, 0.90, 0.82), roughness=0.88, normal_strength=1.25),
        "leather": make_pbr_mat("Mat_Leather", NPC_TEX_DIR, "leather_apron.png", tint=(0.76, 0.60, 0.46), roughness=0.52, normal_strength=1.2),
        "dark_leather": make_pbr_mat("Mat_DarkLeather", NPC_TEX_DIR, "leather_apron.png", tint=(0.45, 0.34, 0.26), roughness=0.56, normal_strength=1.25),
        "kevlar": make_pbr_mat("Mat_Kevlar", NPC_TEX_DIR, "tactical_kevlar.png", tint=(0.92, 0.94, 0.90), roughness=0.76, normal_strength=1.25),
        "trousers": make_pbr_mat("Mat_Trousers", NPC_TEX_DIR, "tactical_kevlar.png", tint=(0.84, 0.78, 0.66), roughness=0.86, normal_strength=1.1),
        "shemagh": make_pbr_mat("Mat_Shemagh", NPC_TEX_DIR, "shemagh_weave.png", tint=(0.98, 0.94, 0.88), roughness=0.90, normal_strength=1.15),
        "blued_metal": make_pbr_mat("Mat_BluedMetal", PROP_TEX_DIR, "blued_metal.png", tint=(0.85, 0.88, 0.92), roughness=0.32, metallic=0.88, normal_strength=1.1),
        "rust_metal": make_pbr_mat("Mat_RustMetal", PROP_TEX_DIR, "corrugated_rust.png", tint=(0.88, 0.80, 0.74), roughness=0.65, metallic=0.55, normal_strength=1.2),
        "brass": make_pbr_mat("Mat_Brass", "", "", tint=(0.86, 0.68, 0.28), roughness=0.28, metallic=0.92),
        "goggle_glass": make_pbr_mat("Mat_GoggleGlass", "", "", tint=(0.76, 0.58, 0.26), roughness=0.08, metallic=0.25, alpha=0.75),
    }


# =========================================================================
# ORGANIC LOFTING & SCULPTING HELPERS
# =========================================================================

def _ellipse_ring(center_g, rx: float, rz: float, n_segs: int = 16,
                  rot_y_deg: float = 0.0, tilt_x_deg: float = 0.0, tilt_z_deg: float = 0.0,
                  profile_fn=None):
    cx, cy, cz = center_g
    rot = Euler((math.radians(tilt_x_deg), math.radians(rot_y_deg), math.radians(tilt_z_deg)), "YXZ").to_matrix()
    pts = []
    for i in range(n_segs):
        ang = (float(i) / float(n_segs)) * math.tau
        lx = math.cos(ang) * rx
        lz = math.sin(ang) * rz
        ly = 0.0
        if profile_fn is not None:
            lx, ly, lz = profile_fn(ang, lx, ly, lz)
        v = rot @ Vector((lx, ly, lz))
        pts.append((cx + v.x, cy + v.y, cz + v.z))
    return pts


def add_loft(bm: bmesh.types.BMesh, rings: list, mat_idx: int = 0,
             cap_start: bool = True, cap_end: bool = True, smooth: bool = True):
    if len(rings) < 2:
        return []
    n = len(rings[0])
    v_rings = [[bm.verts.new(g2b(p[0], p[1], p[2])) for p in ring] for ring in rings]

    faces = []
    for r_i in range(len(v_rings) - 1):
        r0 = v_rings[r_i]
        r1 = v_rings[r_i + 1]
        for i in range(n):
            ni = (i + 1) % n
            f = bm.faces.new([r0[i], r0[ni], r1[ni], r1[i]])
            f.material_index = mat_idx
            f.smooth = smooth
            faces.append(f)

    if cap_start:
        c0 = sum((v.co for v in v_rings[0]), Vector()) / float(n)
        vc0 = bm.verts.new(c0)
        for i in range(n):
            ni = (i + 1) % n
            f = bm.faces.new([vc0, v_rings[0][ni], v_rings[0][i]])
            f.material_index = mat_idx
            f.smooth = smooth
            faces.append(f)

    if cap_end:
        c1 = sum((v.co for v in v_rings[-1]), Vector()) / float(n)
        vc1 = bm.verts.new(c1)
        for i in range(n):
            ni = (i + 1) % n
            f = bm.faces.new([vc1, v_rings[-1][i], v_rings[-1][ni]])
            f.material_index = mat_idx
            f.smooth = smooth
            faces.append(f)

    return faces


def add_uv_sphere(bm: bmesh.types.BMesh, center_g, radius_xyz, mat_idx: int = 0,
                  u_segs: int = 14, v_segs: int = 9, rot_deg_g=(0.0, 0.0, 0.0), smooth: bool = True):
    rx, ry, rz = radius_xyz
    rot = Euler((math.radians(rot_deg_g[0]), math.radians(rot_deg_g[1]), math.radians(rot_deg_g[2])), "YXZ").to_matrix()
    cx, cy, cz = center_g

    rings = []
    for vi in range(1, v_segs):
        phi = -math.pi * 0.5 + (float(vi) / float(v_segs)) * math.pi
        cp = math.cos(phi)
        sp = math.sin(phi)
        ring = []
        for ui in range(u_segs):
            th = (float(ui) / float(u_segs)) * math.tau
            lv = rot @ Vector((math.cos(th) * cp * rx, sp * ry, math.sin(th) * cp * rz))
            ring.append(bm.verts.new(g2b(cx + lv.x, cy + lv.y, cz + lv.z)))
        rings.append(ring)

    v_bot = bm.verts.new(g2b(*(Vector(center_g) + rot @ Vector((0.0, -ry, 0.0)))))
    v_top = bm.verts.new(g2b(*(Vector(center_g) + rot @ Vector((0.0, ry, 0.0)))))

    for vi in range(len(rings) - 1):
        for ui in range(u_segs):
            nui = (ui + 1) % u_segs
            f = bm.faces.new([rings[vi][ui], rings[vi][nui], rings[vi + 1][nui], rings[vi + 1][ui]])
            f.material_index = mat_idx
            f.smooth = smooth

    for ui in range(u_segs):
        nui = (ui + 1) % u_segs
        fb = bm.faces.new([v_bot, rings[0][nui], rings[0][ui]])
        fb.material_index = mat_idx
        fb.smooth = smooth
        ft = bm.faces.new([v_top, rings[-1][ui], rings[-1][nui]])
        ft.material_index = mat_idx
        ft.smooth = smooth


def add_cylinder_g(bm: bmesh.types.BMesh, p0_g, p1_g, r0: float, r1: float,
                   mat_idx: int = 0, segs: int = 12, cap: bool = True, smooth: bool = True):
    a = Vector(p0_g)
    b = Vector(p1_g)
    axis = b - a
    if axis.length < 1e-5:
        return
    z_dir = axis.normalized()
    up = Vector((0.0, 1.0, 0.0)) if abs(z_dir.y) < 0.92 else Vector((1.0, 0.0, 0.0))
    x_dir = up.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    ring0, ring1 = [], []
    for i in range(segs):
        ang = (float(i) / float(segs)) * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        off0 = (x_dir * ca + y_dir * sa) * r0
        off1 = (x_dir * ca + y_dir * sa) * r1
        ring0.append(tuple(a + off0))
        ring1.append(tuple(b + off1))

    add_loft(bm, [ring0, ring1], mat_idx=mat_idx, cap_start=cap, cap_end=cap, smooth=smooth)


def add_curved_shell(bm: bmesh.types.BMesh, center_g, rx: float, rz: float,
                     y_bot: float, y_top: float, start_deg: float, end_deg: float,
                     thick: float, mat_idx: int, n_segs: int = 10, n_rows: int = 4):
    """Build a solid curved armor/leather/coat shell with thickness (zero boxes)."""
    cx, cy, cz = center_g
    start_r = math.radians(start_deg)
    end_r = math.radians(end_deg)

    outer_rows = []
    inner_rows = []
    for r_i in range(n_rows):
        t = float(r_i) / float(n_rows - 1)
        gy = cy + y_bot + t * (y_top - y_bot)
        row_o = []
        row_i = []
        for s_i in range(n_segs):
            u = float(s_i) / float(n_segs - 1)
            ang = start_r + u * (end_r - start_r)
            ca, sa = math.cos(ang), math.sin(ang)
            ox = cx + ca * rx
            oz = cz + sa * rz
            ix = cx + ca * max(0.005, rx - thick)
            iz = cz + sa * max(0.005, rz - thick)
            row_o.append(bm.verts.new(g2b(ox, gy, oz)))
            row_i.append(bm.verts.new(g2b(ix, gy, iz)))
        outer_rows.append(row_o)
        inner_rows.append(row_i)

    for r_i in range(n_rows - 1):
        for s_i in range(n_segs - 1):
            fo = bm.faces.new([outer_rows[r_i][s_i], outer_rows[r_i][s_i + 1],
                               outer_rows[r_i + 1][s_i + 1], outer_rows[r_i + 1][s_i]])
            fo.material_index = mat_idx
            fo.smooth = True
            fi = bm.faces.new([inner_rows[r_i][s_i + 1], inner_rows[r_i][s_i],
                               inner_rows[r_i + 1][s_i], inner_rows[r_i + 1][s_i + 1]])
            fi.material_index = mat_idx
            fi.smooth = True

    for s_i in range(n_segs - 1):
        fb = bm.faces.new([inner_rows[0][s_i], inner_rows[0][s_i + 1],
                           outer_rows[0][s_i + 1], outer_rows[0][s_i]])
        fb.material_index = mat_idx
        fb.smooth = True
        ft = bm.faces.new([outer_rows[-1][s_i], outer_rows[-1][s_i + 1],
                           inner_rows[-1][s_i + 1], inner_rows[-1][s_i]])
        ft.material_index = mat_idx
        ft.smooth = True

    for r_i in range(n_rows - 1):
        fl = bm.faces.new([outer_rows[r_i][0], outer_rows[r_i + 1][0],
                           inner_rows[r_i + 1][0], inner_rows[r_i][0]])
        fl.material_index = mat_idx
        fl.smooth = True
        fr = bm.faces.new([inner_rows[r_i][-1], inner_rows[r_i + 1][-1],
                           outer_rows[r_i + 1][-1], outer_rows[r_i][-1]])
        fr.material_index = mat_idx
        fr.smooth = True


# =========================================================================
# MESH FINALIZATION, UV & VERTEX COLOR WEATHERING
# =========================================================================

def finalize_mesh_obj(name: str, bm: bmesh.types.BMesh, origin_g, mats: list,
                      parent=None, uv_tile: float = 0.45, ground_ao: bool = True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    for m in mats:
        mesh.materials.append(m)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = g2b(origin_g[0], origin_g[1], origin_g[2])
    if parent is not None:
        obj.parent = parent

    bm_uv = bmesh.new()
    bm_uv.from_mesh(mesh)
    uv_layer = bm_uv.loops.layers.uv.verify()
    scale = 1.0 / max(uv_tile, 0.05)
    for face in bm_uv.faces:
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
    bm_uv.to_mesh(mesh)
    bm_uv.free()

    if "Col" in mesh.color_attributes:
        col_attr = mesh.color_attributes["Col"]
    else:
        col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")

    mw = obj.matrix_world
    verts = mesh.vertices
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            v_co = mw @ verts[mesh.loops[li].vertex_index].co
            r, g, b = 0.94, 0.92, 0.89
            # Subtle desert dust / ground AO near boots (Blender Z is Godot Y)
            if ground_ao and v_co.z < 0.55:
                ao = 0.70 + 0.30 * max(0.0, min(1.0, v_co.z / 0.55))
                r *= ao
                g *= ao * 0.98
                b *= ao * 0.93
            col_attr.data[li].color = (r, g, b, 1.0)

    return obj


# =========================================================================
# COURIER PLAYER ANATOMICAL PARTS (FRONT = -Z)
# =========================================================================

def build_leg_node(name: str, side: float, mats: list, idx: dict):
    """Build LeftLegNode (-0.11, 0.92, 0) or RightLegNode (+0.11, 0.92, 0) with boots at gy=0.0."""
    bm = bmesh.new()
    # Local coords relative to hip pivot (side*0.11, 0.92, 0): ground is gy_local = -0.92
    leg_specs = [
        ((0.0, -0.78, 0.000), 0.055, 0.060),  # ankle
        ((0.0, -0.68, 0.008), 0.066, 0.072),  # lower calf
        ((0.0, -0.57, 0.012), 0.074, 0.080),  # calf bulge (+Z back)
        ((0.0, -0.44, -0.008), 0.070, 0.076), # knee (-Z front)
        ((0.0, -0.30, -0.005), 0.086, 0.092), # lower thigh
        ((0.0, -0.14, -0.003), 0.100, 0.106), # upper thigh
        ((0.0,  0.00,  0.000), 0.104, 0.110), # hip join
    ]
    rings = [_ellipse_ring(c, rx, rz, n_segs=16) for c, rx, rz in leg_specs]
    add_loft(bm, rings, mat_idx=idx["trousers"], cap_start=True, cap_end=True, smooth=True)

    # Strapped leather/kevlar knee pad (curved shell on front -Z around gy_local = -0.44)
    # In Godot X-Z plane, angle -90 deg (270 deg) is -Z (front)
    add_curved_shell(
        bm, (0.0, -0.44, -0.008), rx=0.079, rz=0.086,
        y_bot=-0.055, y_top=0.055, start_deg=-130.0, end_deg=-50.0,
        thick=0.014, mat_idx=idx["kevlar"], n_segs=10, n_rows=4,
    )
    # Knee pad straps
    for sy in (-0.47, -0.41):
        strap_r = [
            _ellipse_ring((0.0, sy - 0.008, -0.004), 0.073, 0.079, n_segs=14),
            _ellipse_ring((0.0, sy + 0.008, -0.004), 0.073, 0.079, n_segs=14),
        ]
        add_loft(bm, strap_r, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)

    # Heavy laced desert combat boot: lugged sole (gy_local = -0.92 .. -0.875)
    sole_rings = [
        _ellipse_ring((0.0, -0.920, -0.045), 0.062, 0.140, n_segs=14),
        _ellipse_ring((0.0, -0.892, -0.047), 0.064, 0.142, n_segs=14),
        _ellipse_ring((0.0, -0.875, -0.045), 0.060, 0.136, n_segs=14),
    ]
    add_loft(bm, sole_rings, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)

    # Boot vamp + rounded toe cap (gy_local = -0.88 .. -0.82)
    vamp_rings = [
        _ellipse_ring((0.0, -0.880, -0.044), 0.058, 0.132, n_segs=14),
        _ellipse_ring((0.0, -0.848, -0.042), 0.055, 0.116, n_segs=14),
        _ellipse_ring((0.0, -0.822, -0.020), 0.054, 0.076, n_segs=14),
    ]
    add_loft(bm, vamp_rings, mat_idx=idx["leather"], cap_start=True, cap_end=True, smooth=True)

    # Boot ankle shaft + top cuff (gy_local = -0.83 .. -0.71)
    shaft_rings = [
        _ellipse_ring((0.0, -0.830, -0.002), 0.056, 0.065, n_segs=14),
        _ellipse_ring((0.0, -0.775,  0.000), 0.060, 0.068, n_segs=14),
        _ellipse_ring((0.0, -0.715,  0.002), 0.064, 0.072, n_segs=14),
    ]
    add_loft(bm, shaft_rings, mat_idx=idx["leather"], cap_start=True, cap_end=True, smooth=True)

    # Boot laces at front (-Z) & top ankle buckle strap
    for ly in (-0.815, -0.785, -0.755, -0.725):
        add_cylinder_g(bm, (-0.022, ly, -0.064), (0.022, ly, -0.064), 0.0035, 0.0035, mat_idx=idx["brass"], segs=6)
    cuff_strap = [
        _ellipse_ring((0.0, -0.735, 0.0), 0.067, 0.074, n_segs=14),
        _ellipse_ring((0.0, -0.718, 0.0), 0.067, 0.074, n_segs=14),
    ]
    add_loft(bm, cuff_strap, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)
    add_uv_sphere(bm, (side * 0.066, -0.726, -0.015), (0.008, 0.012, 0.014), mat_idx=idx["brass"], u_segs=8, v_segs=6)

    return finalize_mesh_obj(name, bm, (side * 0.11, 0.92, 0.0), mats)


def build_pelvis_node(mats: list, idx: dict):
    """Build PelvisNode at (0.0, 0.92, 0.0): hips, belt, brass buckle, thigh holster, open duster coat tails."""
    bm = bmesh.new()
    # Hips (gy_local = -0.10 .. +0.06 -> world 0.82 .. 0.98)
    pelvis_rings = [
        _ellipse_ring((0.0, -0.10, 0.000), 0.156, 0.106, n_segs=18),
        _ellipse_ring((0.0, -0.03, -0.004), 0.184, 0.120, n_segs=18),
        _ellipse_ring((0.0,  0.05, -0.005), 0.172, 0.115, n_segs=18),
    ]
    add_loft(bm, pelvis_rings, mat_idx=idx["trousers"], cap_start=True, cap_end=True, smooth=True)

    # Tactical leather belt (gy_local = -0.01 .. +0.05)
    belt_rings = [
        _ellipse_ring((0.0, -0.01, -0.004), 0.184, 0.125, n_segs=18),
        _ellipse_ring((0.0,  0.05, -0.004), 0.182, 0.124, n_segs=18),
    ]
    add_loft(bm, belt_rings, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)

    # Brass belt buckle at front (-Z)
    buckle_rings = [
        _ellipse_ring((0.0, -0.004, -0.122), 0.040, 0.014, n_segs=12),
        _ellipse_ring((0.0,  0.042, -0.122), 0.040, 0.014, n_segs=12),
    ]
    add_loft(bm, buckle_rings, mat_idx=idx["brass"], cap_start=True, cap_end=True, smooth=True)

    # Belt ammo pouches on left hip (-X)
    for pz in (-0.04, 0.03):
        add_uv_sphere(bm, (-0.188, 0.015, pz), (0.022, 0.038, 0.028), mat_idx=idx["leather"], u_segs=10, v_segs=8)

    # Right-thigh drop-leg holster (+X = +0.185, gy_local = -0.22 .. -0.06)
    holster_rings = [
        _ellipse_ring((0.185, -0.24, -0.01), 0.028, 0.042, n_segs=12),
        _ellipse_ring((0.192, -0.15, -0.01), 0.034, 0.052, n_segs=12),
        _ellipse_ring((0.195, -0.08, -0.01), 0.038, 0.056, n_segs=12),
    ]
    add_loft(bm, holster_rings, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)
    # Holster drop strap & thigh strap
    add_cylinder_g(bm, (0.182, 0.02, -0.01), (0.192, -0.08, -0.01), 0.012, 0.012, mat_idx=idx["leather"], segs=8)
    thigh_strap = [
        _ellipse_ring((0.110, -0.175, 0.0), 0.098, 0.104, n_segs=14),
        _ellipse_ring((0.110, -0.155, 0.0), 0.098, 0.104, n_segs=14),
    ]
    add_loft(bm, thigh_strap, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)

    # Open desert duster coat lower tails (gy_local = -0.56 .. +0.05, open at front -Z)
    # In Godot (x, z), front is -Z (angle -90 deg = 270 deg). Sweep from -72 deg around back (+Z) to +252 deg!
    n_segs = 20
    steps = 5
    rings = []
    start_ang = math.radians(-68.0)
    end_ang = math.radians(248.0)
    for s in range(steps + 1):
        t = float(s) / float(steps)
        gy = -0.56 + t * 0.61
        rx = 0.245 - t * 0.058
        rz = 0.182 - t * 0.052
        pts = []
        for i in range(n_segs):
            u = float(i) / float(n_segs - 1)
            ang = start_ang + u * (end_ang - start_ang)
            pleat = math.sin(ang * 7.0) * 0.013 * (1.0 - t * 0.7)
            px = math.cos(ang) * (rx + pleat)
            pz = math.sin(ang) * (rz + pleat)
            pts.append((px, gy, pz))
        rings.append(pts)

    thick = 0.011
    v_outer = [[bm.verts.new(g2b(*p)) for p in ring] for ring in rings]
    v_inner = []
    for ring in rings:
        iring = []
        for px, gy, pz in ring:
            r_len = max(1e-4, math.hypot(px, pz))
            iring.append(bm.verts.new(g2b(px - px / r_len * thick, gy, pz - pz / r_len * thick)))
        v_inner.append(iring)

    for r_i in range(len(rings) - 1):
        for i in range(n_segs - 1):
            fo = bm.faces.new([v_outer[r_i][i], v_outer[r_i][i + 1], v_outer[r_i + 1][i + 1], v_outer[r_i + 1][i]])
            fo.material_index = idx["duster"]
            fo.smooth = True
            fi = bm.faces.new([v_inner[r_i][i + 1], v_inner[r_i][i], v_inner[r_i + 1][i], v_inner[r_i + 1][i + 1]])
            fi.material_index = idx["duster"]
            fi.smooth = True

    for i in range(n_segs - 1):
        fb = bm.faces.new([v_inner[0][i], v_inner[0][i + 1], v_outer[0][i + 1], v_outer[0][i]])
        fb.material_index = idx["duster"]
        fb.smooth = True
        ft = bm.faces.new([v_outer[-1][i], v_outer[-1][i + 1], v_inner[-1][i + 1], v_inner[-1][i]])
        ft.material_index = idx["duster"]
        ft.smooth = True
    for r_i in range(len(rings) - 1):
        fl = bm.faces.new([v_outer[r_i][0], v_outer[r_i + 1][0], v_inner[r_i + 1][0], v_inner[r_i][0]])
        fl.material_index = idx["duster"]
        fl.smooth = True
        fr = bm.faces.new([v_inner[r_i][-1], v_inner[r_i + 1][-1], v_outer[r_i + 1][-1], v_outer[r_i][-1]])
        fr.material_index = idx["duster"]
        fr.smooth = True

    return finalize_mesh_obj("PelvisNode", bm, (0.0, 0.92, 0.0), mats)


def build_torso_node(mats: list, idx: dict):
    """Build TorsoNode at (0.0, 0.98, 0.0): duster jacket, pauldrons, bandolier, canteen, desert backpack."""
    bm = bmesh.new()

    def chest_profile(ang, lx, ly, lz):
        # Front is lz < 0
        if lz < 0.0:
            lz *= 1.08
        return lx, ly, lz

    # Under-shirt / tactical vest core (gy_local = -0.02 .. 0.50)
    torso_specs = [
        ((0.0, -0.02, -0.004), 0.165, 0.112, None),
        ((0.0,  0.10, -0.008), 0.174, 0.118, None),
        ((0.0,  0.24, -0.012), 0.205, 0.134, chest_profile),
        ((0.0,  0.37, -0.008), 0.222, 0.138, chest_profile),
        ((0.0,  0.45,  0.000), 0.175, 0.112, None),
        ((0.0,  0.50,  0.002), 0.088, 0.082, None),
    ]
    rings = [_ellipse_ring(c, rx, rz, n_segs=20, profile_fn=pfn) for c, rx, rz, pfn in torso_specs]
    add_loft(bm, rings, mat_idx=idx["kevlar"], cap_start=True, cap_end=True, smooth=True)

    # Duster jacket outer shell with front opening & upturned collar
    add_curved_shell(
        bm, (0.0, 0.0, -0.004), rx=0.228, rz=0.148,
        y_bot=-0.02, y_top=0.44, start_deg=-70.0, end_deg=250.0,
        thick=0.014, mat_idx=idx["duster"], n_segs=18, n_rows=5,
    )
    # High duster collar around neck
    add_curved_shell(
        bm, (0.0, 0.44, 0.002), rx=0.118, rz=0.108,
        y_bot=0.0, y_top=0.085, start_deg=-55.0, end_deg=235.0,
        thick=0.012, mat_idx=idx["leather"], n_segs=14, n_rows=3,
    )

    # Armored shoulder pauldrons (layered blued_metal + leather)
    for side in (-1.0, 1.0):
        add_uv_sphere(
            bm, (side * 0.235, 0.425, 0.0), (0.072, 0.048, 0.088),
            mat_idx=idx["blued_metal"], u_segs=12, v_segs=8, rot_deg_g=(0.0, 0.0, -side * 22.0),
        )
        add_uv_sphere(
            bm, (side * 0.242, 0.385, 0.0), (0.064, 0.036, 0.078),
            mat_idx=idx["leather"], u_segs=10, v_segs=6, rot_deg_g=(0.0, 0.0, -side * 28.0),
        )

    # Diagonal ammo bandolier across chest (left shoulder -> right hip)
    band_pts = []
    n_b = 12
    for i in range(n_b + 1):
        t = float(i) / float(n_b)
        bx = -0.15 + t * 0.31
        by = 0.44 - t * 0.42
        # Wrap around front (-Z)
        bz = -0.142 - math.sin(t * math.pi) * 0.022
        band_pts.append((bx, by, bz))
    for i in range(n_b):
        add_cylinder_g(bm, band_pts[i], band_pts[i + 1], 0.022, 0.022, mat_idx=idx["dark_leather"], segs=8)
        # Brass cartridge shells along bandolier
        if 1 <= i <= n_b - 2:
            px, py, pz = band_pts[i]
            add_cylinder_g(
                bm, (px - 0.008, py - 0.018, pz - 0.018),
                (px + 0.008, py + 0.018, pz - 0.018),
                0.0065, 0.0055, mat_idx=idx["brass"], segs=6,
            )

    # Desert canteen on back-right hip (+0.15, 0.05, +0.12)
    add_uv_sphere(bm, (0.15, 0.05, 0.125), (0.048, 0.062, 0.032), mat_idx=idx["rust_metal"], u_segs=12, v_segs=8)
    add_cylinder_g(bm, (0.15, 0.11, 0.125), (0.15, 0.132, 0.125), 0.014, 0.014, mat_idx=idx["brass"], segs=8)

    # Desert courier backpack on +Z back (sculpted rounded pack + bedroll + straps)
    pack_rings = [
        _ellipse_ring((0.0, 0.10, 0.175), 0.125, 0.068, n_segs=14),
        _ellipse_ring((0.0, 0.22, 0.195), 0.140, 0.078, n_segs=14),
        _ellipse_ring((0.0, 0.35, 0.190), 0.136, 0.074, n_segs=14),
        _ellipse_ring((0.0, 0.42, 0.172), 0.118, 0.058, n_segs=14),
    ]
    add_loft(bm, pack_rings, mat_idx=idx["leather"], cap_start=True, cap_end=True, smooth=True)
    # Rolled canvas bedroll strapped across top of backpack
    add_cylinder_g(bm, (-0.15, 0.44, 0.185), (0.15, 0.44, 0.185), 0.044, 0.044, mat_idx=idx["shemagh"], segs=12)
    for sx in (-0.09, 0.09):
        add_cylinder_g(bm, (sx, 0.40, 0.14), (sx, 0.44, 0.23), 0.008, 0.008, mat_idx=idx["dark_leather"], segs=6)

    return finalize_mesh_obj("TorsoNode", bm, (0.0, 0.98, 0.0), mats)


def build_head_node(mats: list, idx: dict):
    """Build HeadNode at (0.0, 1.48, 0.0): sculpted head, dust bandana, leather cowboy hat, desert goggles."""
    bm = bmesh.new()

    # Neck (gy_local = -0.02 .. +0.10)
    neck_rings = [
        _ellipse_ring((0.0, -0.02, 0.005), 0.066, 0.066, n_segs=14),
        _ellipse_ring((0.0,  0.04, -0.002), 0.058, 0.060, n_segs=14),
        _ellipse_ring((0.0,  0.095, -0.006), 0.060, 0.066, n_segs=14),
    ]
    add_loft(bm, neck_rings, mat_idx=idx["skin"], cap_start=True, cap_end=True, smooth=True)

    # Sculpted cranium + face (front is -Z)
    u_segs = 24
    v_segs = 14
    cx, cy, cz = 0.0, 0.185, -0.010
    rx, ry, rz = 0.090, 0.120, 0.110

    rings = []
    for vi in range(1, v_segs):
        phi = -math.pi * 0.5 + (float(vi) / float(v_segs)) * math.pi
        cp = math.cos(phi)
        sp = math.sin(phi)
        ring = []
        for ui in range(u_segs):
            th = (float(ui) / float(u_segs)) * math.tau
            nx = math.cos(th) * cp
            ny = sp
            nz = math.sin(th) * cp  # front is nz < 0

            px = nx * rx
            py = ny * ry
            pz = nz * rz

            if nz < -0.15:
                if ny < -0.35:
                    jaw_t = (-0.35 - ny) / 0.65
                    px *= (1.0 - 0.34 * jaw_t)
                    pz -= 0.015 * (1.0 - abs(nx)) * jaw_t
                if -0.15 < ny < 0.15 and 0.35 < abs(nx) < 0.78:
                    pz -= 0.010
                    px *= 1.04
                if 0.06 < ny < 0.32 and 0.18 < abs(nx) < 0.56 and nz < -0.55:
                    pz += 0.016  # recessed eye sockets
                if 0.28 < ny < 0.44 and abs(nx) < 0.60 and nz < -0.50:
                    pz -= 0.013  # brow ridge
                if -0.18 < ny < 0.26 and abs(nx) < 0.16 and nz < -0.70:
                    nose_t = max(0.0, 1.0 - abs(nx) / 0.16)
                    nose_v = math.sin(max(0.0, min(1.0, (0.26 - ny) / 0.44)) * math.pi * 0.85)
                    pz -= 0.026 * nose_t * nose_v
            else:
                if ny > 0.0:
                    pz += 0.012 * ny

            ring.append(bm.verts.new(g2b(cx + px, cy + py, cz + pz)))
        rings.append(ring)

    v_bot = bm.verts.new(g2b(cx, cy - ry * 0.92, cz - 0.014))
    v_top = bm.verts.new(g2b(cx, cy + ry * 1.02, cz + 0.005))

    for vi in range(len(rings) - 1):
        for ui in range(u_segs):
            nui = (ui + 1) % u_segs
            f = bm.faces.new([rings[vi][ui], rings[vi][nui], rings[vi + 1][nui], rings[vi + 1][ui]])
            f.material_index = idx["skin"]
            f.smooth = True

    for ui in range(u_segs):
        nui = (ui + 1) % u_segs
        fb = bm.faces.new([v_bot, rings[0][nui], rings[0][ui]])
        fb.material_index = idx["skin"]
        fb.smooth = True
        ft = bm.faces.new([v_top, rings[-1][ui], rings[-1][nui]])
        ft.material_index = idx["skin"]
        ft.smooth = True

    # Ears
    for side in (-1.0, 1.0):
        add_uv_sphere(bm, (side * 0.092, 0.185, -0.004), (0.015, 0.030, 0.018),
                      mat_idx=idx["skin"], u_segs=10, v_segs=6, rot_deg_g=(0.0, -side * 15.0, 0.0))

    # Eyes seated in sockets (front -Z)
    for ex in (-0.033, 0.033):
        add_uv_sphere(bm, (ex, 0.205, -0.096), (0.013, 0.013, 0.013), mat_idx=idx["eyeball"], u_segs=10, v_segs=6)
        add_uv_sphere(bm, (ex, 0.205, -0.107), (0.006, 0.006, 0.004), mat_idx=idx["pupil"], u_segs=8, v_segs=6)

    # Dust bandana (shemagh_weave) wrapped over nose, mouth, and neck
    bandana_rings = [
        _ellipse_ring((0.0, 0.04, -0.004), 0.088, 0.088, n_segs=16),
        _ellipse_ring((0.0, 0.09, -0.012), 0.094, 0.102, n_segs=16),
        _ellipse_ring((0.0, 0.145, -0.022), 0.092, 0.112, n_segs=16),
        _ellipse_ring((0.0, 0.182, -0.026), 0.080, 0.104, n_segs=16),
    ]
    add_loft(bm, bandana_rings, mat_idx=idx["shemagh"], cap_start=True, cap_end=True, smooth=True)

    # Battered leather courier cowboy hat (brim + pinched crown + brass band)
    def brim_profile(ang, lx, ly, lz):
        # Slight upward curl on left/right sides, slight dip at front (-Z) & back (+Z)
        side_curl = (abs(math.cos(ang)) ** 1.6) * 0.024
        front_dip = -0.012 if math.sin(ang) < 0 else 0.006
        return lx, ly + side_curl + front_dip, lz

    brim_rings = [
        _ellipse_ring((0.0, 0.264, -0.006), 0.098, 0.112, n_segs=22, profile_fn=brim_profile),
        _ellipse_ring((0.0, 0.266, -0.008), 0.168, 0.192, n_segs=22, profile_fn=brim_profile),
        _ellipse_ring((0.0, 0.258, -0.008), 0.172, 0.196, n_segs=22, profile_fn=brim_profile),
        _ellipse_ring((0.0, 0.254, -0.006), 0.098, 0.112, n_segs=22, profile_fn=brim_profile),
    ]
    add_loft(bm, brim_rings, mat_idx=idx["leather"], cap_start=False, cap_end=False, smooth=True)

    def crown_profile(ang, lx, ly, lz):
        # Subtle cowboy crown crease at front
        if math.sin(ang) < -0.3:
            lx *= 0.88
        return lx, ly, lz

    crown_rings = [
        _ellipse_ring((0.0, 0.262, -0.006), 0.098, 0.112, n_segs=20),
        _ellipse_ring((0.0, 0.328, -0.006), 0.088, 0.104, n_segs=20, profile_fn=crown_profile),
        _ellipse_ring((0.0, 0.368, -0.006), 0.072, 0.088, n_segs=20, profile_fn=crown_profile),
    ]
    add_loft(bm, crown_rings, mat_idx=idx["leather"], cap_start=True, cap_end=True, smooth=True)

    # Brass-studded leather hatband
    band_rings = [
        _ellipse_ring((0.0, 0.266, -0.006), 0.102, 0.116, n_segs=20),
        _ellipse_ring((0.0, 0.288, -0.006), 0.100, 0.114, n_segs=20),
    ]
    add_loft(bm, band_rings, mat_idx=idx["brass"], cap_start=True, cap_end=True, smooth=True)

    # Desert goggles resting on hat brim front (-Z)
    for gx in (-0.040, 0.040):
        add_cylinder_g(bm, (gx, 0.292, -0.102), (gx, 0.292, -0.130), 0.024, 0.022, mat_idx=idx["blued_metal"], segs=12)
        add_uv_sphere(bm, (gx, 0.292, -0.130), (0.019, 0.019, 0.008), mat_idx=idx["goggle_glass"], u_segs=10, v_segs=6)
    add_cylinder_g(bm, (-0.018, 0.292, -0.122), (0.018, 0.292, -0.122), 0.006, 0.006, mat_idx=idx["dark_leather"], segs=6)

    return finalize_mesh_obj("HeadNode", bm, (0.0, 1.48, 0.0), mats)


def build_arm_node(name: str, side: float, mats: list, idx: dict):
    """Build LeftArmNode (-0.22, 1.40, 0) or RightArmNode (+0.22, 1.40, 0) + WeaponMount on right hand."""
    bm = bmesh.new()
    sh = (0.0, 0.00, 0.00)
    bi = (side * 0.024, -0.14, -0.005)
    el = (side * 0.036, -0.27,  0.008)
    fa = (side * 0.042, -0.40, -0.015)
    wr = (side * 0.044, -0.52, -0.032)

    # Duster sleeve upper arm + forearm
    upper_rings = [
        _ellipse_ring(sh, 0.068, 0.066, n_segs=14),
        _ellipse_ring(bi, 0.062, 0.060, n_segs=14),
        _ellipse_ring(el, 0.052, 0.050, n_segs=14),
    ]
    add_loft(bm, upper_rings, mat_idx=idx["duster"], cap_start=True, cap_end=True, smooth=True)

    fore_rings = [
        _ellipse_ring(el, 0.050, 0.048, n_segs=14),
        _ellipse_ring(fa, 0.046, 0.042, n_segs=14),
        _ellipse_ring(wr, 0.036, 0.030, n_segs=14),
    ]
    add_loft(bm, fore_rings, mat_idx=idx["duster"], cap_start=True, cap_end=True, smooth=True)

    # Leather wrist bracer / cuff
    bracer_rings = [
        _ellipse_ring((side * 0.043, -0.44, -0.020), 0.047, 0.043, n_segs=12),
        _ellipse_ring((side * 0.044, -0.51, -0.030), 0.038, 0.032, n_segs=12),
    ]
    add_loft(bm, bracer_rings, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)

    # Sculpted gloved palm + exposed skin fingers
    kn = (wr[0], wr[1] - 0.072, wr[2] - 0.012)
    palm_rings = [
        _ellipse_ring(wr, 0.033, 0.024, n_segs=12),
        _ellipse_ring((wr[0], wr[1] - 0.036, wr[2] - 0.006), 0.038, 0.022, n_segs=12),
        _ellipse_ring(kn, 0.035, 0.018, n_segs=12),
    ]
    add_loft(bm, palm_rings, mat_idx=idx["dark_leather"], cap_start=True, cap_end=True, smooth=True)

    for f_i in range(4):
        fz_off = -0.022 + f_i * 0.015
        f_len = 0.064 - abs(f_i - 1.5) * 0.008
        p0 = (kn[0], kn[1], kn[2] + fz_off)
        p1 = (p0[0] - side * 0.008, p0[1] - f_len * 0.55, p0[2] - 0.004)
        p2 = (p1[0] - side * 0.012, p1[1] - f_len * 0.45, p1[2] - 0.002)
        f_rings = [
            _ellipse_ring(p0, 0.0085, 0.0080, n_segs=6),
            _ellipse_ring(p1, 0.0075, 0.0070, n_segs=6),
            _ellipse_ring(p2, 0.0060, 0.0055, n_segs=6),
        ]
        add_loft(bm, f_rings, mat_idx=idx["skin"], cap_start=True, cap_end=True, smooth=True)

    t0 = (wr[0] - side * 0.015, wr[1] - 0.024, wr[2] - 0.024)
    t1 = (t0[0] - side * 0.016, t0[1] - 0.026, t0[2] - 0.016)
    t2 = (t1[0] - side * 0.010, t1[1] - 0.020, t1[2] - 0.008)
    t_rings = [
        _ellipse_ring(t0, 0.010, 0.009, n_segs=6),
        _ellipse_ring(t1, 0.009, 0.008, n_segs=6),
        _ellipse_ring(t2, 0.007, 0.0065, n_segs=6),
    ]
    add_loft(bm, t_rings, mat_idx=idx["skin"], cap_start=True, cap_end=True, smooth=True)

    arm_obj = finalize_mesh_obj(name, bm, (side * 0.22, 1.40, 0.0), mats)

    if side > 0.0:
        wm = bpy.data.objects.new("WeaponMount", None)
        wm.empty_display_type = "PLAIN_AXES"
        wm.empty_display_size = 0.08
        wm.location = g2b(wr[0], wr[1] - 0.055, wr[2] - 0.025)
        wm.parent = arm_obj
        bpy.context.collection.objects.link(wm)

    return arm_obj


def build_courier_player() -> None:
    clear_scene()
    mat_dict = get_courier_materials()
    mat_names = list(mat_dict.keys())
    mats = [mat_dict[k] for k in mat_names]
    idx = {k: i for i, k in enumerate(mat_names)}

    build_pelvis_node(mats, idx)
    build_torso_node(mats, idx)
    build_head_node(mats, idx)
    build_leg_node("LeftLegNode", -1.0, mats, idx)
    build_leg_node("RightLegNode", +1.0, mats, idx)
    build_arm_node("LeftArmNode", -1.0, mats, idx)
    build_arm_node("RightArmNode", +1.0, mats, idx)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_attributes=True,
    )

    mesh_count = 0
    tri_count = 0
    min_z = 999.0
    max_z = -999.0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            mesh_count += 1
            tri_count += sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
            mw = obj.matrix_world
            for v in obj.data.vertices:
                wz = (mw @ v.co).z
                min_z = min(min_z, wz)
                max_z = max(max_z, wz)

    print(f"EXPORTED_PLAYER: {OUT_PATH} | meshes={mesh_count} | tris={tri_count} | mats={len(bpy.data.materials)} | height_m={max_z - min_z:.3f} (min_y={min_z:.3f}, max_y={max_z:.3f})")


if __name__ == "__main__":
    build_courier_player()
