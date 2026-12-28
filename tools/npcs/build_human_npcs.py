import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

NPC_TEX_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\assets\textures\npcs"
NPC_OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\npcs"


def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot (X, Y-up, Z) coordinates to Blender (X, Y-depth, Z-up) for export_yup=True."""
    return Vector((gx, -gz, gy))


def rot_g2b(rx_deg: float, ry_deg: float, rz_deg: float) -> Euler:
    """Convert Godot Euler angles (degrees) to Blender Euler via matrix conjugation."""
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


def make_npc_mat(
    name: str,
    tex_filename: str = "",
    tint=(1.0, 1.0, 1.0),
    roughness: float = 0.85,
    metallic: float = 0.0,
    emission=None,
    emission_strength: float = 0.0,
    normal_strength: float = 1.1,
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
        mat.blend_method = 'BLEND' if hasattr(mat, 'blend_method') else 'OPAQUE'
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    vcol_node = nt.nodes.new("ShaderNodeVertexColor")
    vcol_node.layer_name = "Col"
    vcol_node.location = (-360, -80)

    tex_path = os.path.join(NPC_TEX_DIR, tex_filename) if tex_filename else ""
    if tex_filename and os.path.exists(tex_path):
        img = bpy.data.images.load(tex_path, check_existing=True)
        tex_node = nt.nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        tex_node.location = (-360, 140)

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

        stem = os.path.splitext(tex_filename)[0]
        norm_path = os.path.join(NPC_TEX_DIR, f"{stem}_normal.png")
        if os.path.exists(norm_path):
            n_img = bpy.data.images.load(norm_path, check_existing=True)
            n_img.colorspace_settings.name = 'Non-Color'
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


def get_npc_materials() -> dict:
    return {
        "skin": make_npc_mat("Mat_Skin", "human_skin.png", tint=(1.0, 0.96, 0.92), roughness=0.72, normal_strength=0.95),
        "skin_scar": make_npc_mat("Mat_SkinScar", "human_skin.png", tint=(0.62, 0.38, 0.34), roughness=0.65, normal_strength=1.2),
        "eyeball": make_npc_mat("Mat_Eyeball", "", tint=(0.86, 0.84, 0.80), roughness=0.15),
        "pupil": make_npc_mat("Mat_Pupil", "", tint=(0.10, 0.08, 0.07), roughness=0.08),
        "hair": make_npc_mat("Mat_Hair", "", tint=(0.14, 0.11, 0.09), roughness=0.90),
        "duster": make_npc_mat("Mat_Duster", "duster_canvas.png", tint=(1.0, 0.96, 0.90), roughness=0.88, normal_strength=1.2),
        "shemagh": make_npc_mat("Mat_Shemagh", "shemagh_weave.png", tint=(1.0, 0.98, 0.95), roughness=0.90, normal_strength=1.1),
        "apron": make_npc_mat("Mat_Apron", "leather_apron.png", tint=(0.95, 0.90, 0.85), roughness=0.58, normal_strength=1.35),
        "leather": make_npc_mat("Mat_Leather", "leather_apron.png", tint=(0.72, 0.56, 0.44), roughness=0.52, normal_strength=1.1),
        "kevlar": make_npc_mat("Mat_Kevlar", "tactical_kevlar.png", tint=(0.96, 0.98, 0.94), roughness=0.78, normal_strength=1.25),
        "fatigues": make_npc_mat("Mat_Fatigues", "tactical_kevlar.png", tint=(1.18, 1.15, 0.96), roughness=0.85, normal_strength=1.0),
        "cloak": make_npc_mat("Mat_Cloak", "nomad_cloak.png", tint=(1.0, 0.96, 0.92), roughness=0.92, normal_strength=1.3),
        "beret": make_npc_mat("Mat_Beret", "nomad_cloak.png", tint=(0.78, 0.16, 0.14), roughness=0.84, normal_strength=0.8),
        "brass": make_npc_mat("Mat_Brass", "", tint=(0.86, 0.68, 0.28), roughness=0.28, metallic=0.92),
        "steel": make_npc_mat("Mat_Steel", "", tint=(0.64, 0.67, 0.72), roughness=0.26, metallic=0.94),
        "dark_iron": make_npc_mat("Mat_DarkIron", "", tint=(0.24, 0.26, 0.28), roughness=0.45, metallic=0.85),
        "wood": make_npc_mat("Mat_Wood", "leather_apron.png", tint=(0.56, 0.38, 0.24), roughness=0.82, normal_strength=0.9),
        "goggle_glass": make_npc_mat("Mat_GoggleGlass", "", tint=(0.72, 0.65, 0.42), roughness=0.08, metallic=0.25, alpha=0.65),
        "optic_cyan": make_npc_mat("Mat_OpticCyan", "", tint=(0.10, 0.88, 1.0), roughness=0.10, emission=(0.12, 0.92, 1.0), emission_strength=4.2),
        "led_green": make_npc_mat("Mat_LedGreen", "", tint=(0.15, 1.0, 0.30), roughness=0.15, emission=(0.18, 1.0, 0.32), emission_strength=4.0),
        "lantern_flame": make_npc_mat("Mat_LanternFlame", "", tint=(1.0, 0.82, 0.38), roughness=0.10, emission=(1.0, 0.72, 0.22), emission_strength=4.5),
    }


# =========================================================================
# ORGANIC LOFTING & ANATOMICAL GEOMETRY PRIMITIVES
# =========================================================================

def _ellipse_ring(center_g, rx: float, rz: float, n_segs: int = 16, rot_y_deg: float = 0.0,
                  tilt_x_deg: float = 0.0, tilt_z_deg: float = 0.0, profile_fn=None):
    """Create a 3D ring of points in Godot space around center_g."""
    cx, cy, cz = center_g
    rot = Euler((math.radians(tilt_x_deg), math.radians(rot_y_deg), math.radians(tilt_z_deg)), 'YXZ').to_matrix()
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
    """Loft a list of equal-length point rings in Godot space into smooth quad strips."""
    if len(rings) < 2:
        return []
    n = len(rings[0])
    v_rings = []
    for ring in rings:
        v_rings.append([bm.verts.new(g2b(p[0], p[1], p[2])) for p in ring])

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
                  u_segs: int = 16, v_segs: int = 10, rot_deg_g=(0.0, 0.0, 0.0), smooth: bool = True):
    """Add an organic ellipsoid in Godot space."""
    rx, ry, rz = radius_xyz
    rot = Euler((math.radians(rot_deg_g[0]), math.radians(rot_deg_g[1]), math.radians(rot_deg_g[2])), 'YXZ').to_matrix()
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
                   mat_idx: int = 0, segs: int = 14, cap: bool = True, smooth: bool = True):
    """Add a smooth tapered cylinder between two Godot points."""
    a = Vector(p0_g)
    b = Vector(p1_g)
    axis = b - a
    length = axis.length
    if length < 1e-5:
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


# =========================================================================
# ANATOMICAL HUMAN PARTS
# =========================================================================

def build_leg_and_boot(bm: bmesh.types.BMesh, side: float, leg_mat_idx: int,
                       boot_mat_idx: int, metal_mat_idx: int):
    """Build sculpted leg (thigh, knee, calf, ankle) + lace-up combat boot (feet at gy=0.0)."""
    hx = side * 0.105
    kx = side * 0.108
    ax = side * 0.108

    # Sculpted trouser/leg loft from ankle (gy=0.14) up to hip (gy=0.92)
    leg_specs = [
        ((ax, 0.14, 0.00), 0.056, 0.062),
        ((ax, 0.24, -0.008), 0.068, 0.074),
        ((ax, 0.35, -0.012), 0.076, 0.082),  # calf bulge
        ((kx, 0.48, 0.008), 0.072, 0.078),   # knee
        ((kx, 0.62, 0.006), 0.088, 0.094),   # lower thigh
        ((hx, 0.78, 0.004), 0.102, 0.108),   # upper thigh
        ((hx, 0.92, 0.000), 0.106, 0.112),   # hip join
    ]
    rings = [_ellipse_ring(c, rx, rz, n_segs=18) for c, rx, rz in leg_specs]
    add_loft(bm, rings, mat_idx=leg_mat_idx, cap_start=True, cap_end=True, smooth=True)

    # Combat boot: thick lugged sole + heel (gy = 0.00 .. 0.045)
    sole_rings = [
        _ellipse_ring((ax, 0.000, 0.048), 0.062, 0.142, n_segs=16),
        _ellipse_ring((ax, 0.028, 0.050), 0.064, 0.144, n_segs=16),
        _ellipse_ring((ax, 0.045, 0.048), 0.060, 0.138, n_segs=16),
    ]
    add_loft(bm, sole_rings, mat_idx=boot_mat_idx, cap_start=True, cap_end=True, smooth=True)

    # Boot vamp + rounded toe cap (gy = 0.04 .. 0.10)
    vamp_rings = [
        _ellipse_ring((ax, 0.040, 0.046), 0.058, 0.134, n_segs=16),
        _ellipse_ring((ax, 0.072, 0.044), 0.055, 0.118, n_segs=16),
        _ellipse_ring((ax, 0.098, 0.022), 0.054, 0.078, n_segs=16),
    ]
    add_loft(bm, vamp_rings, mat_idx=boot_mat_idx, cap_start=True, cap_end=True, smooth=True)

    # Boot ankle shaft + top cuff (gy = 0.09 .. 0.21)
    shaft_rings = [
        _ellipse_ring((ax, 0.090, 0.002), 0.056, 0.066, n_segs=16),
        _ellipse_ring((ax, 0.145, 0.000), 0.060, 0.068, n_segs=16),
        _ellipse_ring((ax, 0.205, -0.002), 0.064, 0.072, n_segs=16),
    ]
    add_loft(bm, shaft_rings, mat_idx=boot_mat_idx, cap_start=True, cap_end=True, smooth=True)

    # Boot laces & buckle strap
    for ly in (0.105, 0.135, 0.165):
        add_cylinder_g(bm, (ax - 0.022, ly, 0.064), (ax + 0.022, ly, 0.064), 0.004, 0.004, mat_idx=metal_mat_idx, segs=6)
    strap_rings = [
        _ellipse_ring((ax, 0.180, 0.000), 0.067, 0.074, n_segs=14),
        _ellipse_ring((ax, 0.198, 0.000), 0.067, 0.074, n_segs=14),
    ]
    add_loft(bm, strap_rings, mat_idx=metal_mat_idx, cap_start=True, cap_end=True, smooth=True)


def build_pelvis_and_belt(bm: bmesh.types.BMesh, leg_mat_idx: int, belt_mat_idx: int, buckle_mat_idx: int):
    """Sculpted pelvis/hips (gy = 0.82 .. 0.98) + waist belt & buckle."""
    pelvis_rings = [
        _ellipse_ring((0.0, 0.81, 0.0), 0.155, 0.105, n_segs=18),
        _ellipse_ring((0.0, 0.88, 0.004), 0.186, 0.122, n_segs=18),
        _ellipse_ring((0.0, 0.96, 0.005), 0.172, 0.116, n_segs=18),
    ]
    add_loft(bm, pelvis_rings, mat_idx=leg_mat_idx, cap_start=True, cap_end=True, smooth=True)

    belt_rings = [
        _ellipse_ring((0.0, 0.91, 0.004), 0.184, 0.126, n_segs=18),
        _ellipse_ring((0.0, 0.965, 0.004), 0.182, 0.125, n_segs=18),
    ]
    add_loft(bm, belt_rings, mat_idx=belt_mat_idx, cap_start=True, cap_end=True, smooth=True)

    # Sculpted curved brass belt buckle at front
    buckle_rings = [
        _ellipse_ring((0.0, 0.915, 0.122), 0.042, 0.016, n_segs=12),
        _ellipse_ring((0.0, 0.960, 0.122), 0.042, 0.016, n_segs=12),
    ]
    add_loft(bm, buckle_rings, mat_idx=buckle_mat_idx, cap_start=True, cap_end=True, smooth=True)


def build_coat_tails(bm: bmesh.types.BMesh, mat_idx: int, bottom_y: float = 0.36, top_y: float = 0.96):
    """Draped coat tails with organic pleats and front opening."""
    n_segs = 22
    # Open at front (gz > 0, angle around +pi/2)
    rings = []
    steps = 5
    for s in range(steps + 1):
        t = float(s) / float(steps)
        gy = bottom_y + t * (top_y - bottom_y)
        rx = 0.255 - t * 0.068
        rz = 0.185 - t * 0.055
        pts = []
        # Sweep from front-right (+68 deg) around back to front-left (+112 deg) -> 316 deg arc
        start_ang = math.radians(108.0)
        end_ang = math.radians(432.0)
        for i in range(n_segs):
            u = float(i) / float(n_segs - 1)
            ang = start_ang + u * (end_ang - start_ang)
            pleat = math.sin(ang * 7.0) * 0.014 * (1.0 - t * 0.7)
            px = math.cos(ang) * (rx + pleat)
            pz = math.sin(ang) * (rz + pleat)
            pts.append((px, gy, pz))
        rings.append(pts)

    # Give coat thickness by creating outer + inner shell strip
    thick = 0.012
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
            fo.material_index = mat_idx
            fo.smooth = True
            fi = bm.faces.new([v_inner[r_i][i + 1], v_inner[r_i][i], v_inner[r_i + 1][i], v_inner[r_i + 1][i + 1]])
            fi.material_index = mat_idx
            fi.smooth = True

    # Stitch hem, top, and front edges
    for i in range(n_segs - 1):
        fb = bm.faces.new([v_inner[0][i], v_inner[0][i + 1], v_outer[0][i + 1], v_outer[0][i]])
        fb.material_index = mat_idx
        fb.smooth = True
        ft = bm.faces.new([v_outer[-1][i], v_outer[-1][i + 1], v_inner[-1][i + 1], v_inner[-1][i]])
        ft.material_index = mat_idx
        ft.smooth = True
    for r_i in range(len(rings) - 1):
        fl = bm.faces.new([v_outer[r_i][0], v_outer[r_i + 1][0], v_inner[r_i + 1][0], v_inner[r_i][0]])
        fl.material_index = mat_idx
        fl.smooth = True
        fr = bm.faces.new([v_inner[r_i][-1], v_inner[r_i + 1][-1], v_outer[r_i + 1][-1], v_outer[r_i][-1]])
        fr.material_index = mat_idx
        fr.smooth = True


def build_anatomical_torso(bm: bmesh.types.BMesh, mat_idx: int, bulk: float = 1.0):
    """Build anatomical torso relative to TorsoNode origin (0, 0.96, 0). Covers gy_local 0.00 .. 0.52."""
    def chest_profile(ang, lx, ly, lz):
        # Pectoral / ribcage forward curve (lz > 0 is front)
        if lz > 0:
            lz *= 1.08
        return lx, ly, lz

    torso_specs = [
        ((0.0, 0.00, 0.004), 0.165 * bulk, 0.112 * bulk, None),       # waist
        ((0.0, 0.12, 0.008), 0.174 * bulk, 0.118 * bulk, None),       # lower ribs
        ((0.0, 0.26, 0.012), 0.205 * bulk, 0.134 * bulk, chest_profile),  # mid chest
        ((0.0, 0.39, 0.008), 0.224 * bulk, 0.138 * bulk, chest_profile),  # upper chest / pecs
        ((0.0, 0.47, 0.000), 0.175 * bulk, 0.112 * bulk, None),       # trapezius / collar
        ((0.0, 0.52, -0.002), 0.088, 0.082, None),                    # neck base
    ]
    rings = [_ellipse_ring(c, rx, rz, n_segs=24, profile_fn=pfn) for c, rx, rz, pfn in torso_specs]
    add_loft(bm, rings, mat_idx=mat_idx, cap_start=True, cap_end=True, smooth=True)


def build_anatomical_arm(bm: bmesh.types.BMesh, side: float, sleeve_mat_idx: int,
                         forearm_mat_idx: int, hand_mat_idx: int,
                         short_sleeve: bool = False, cyber_forearm: bool = False,
                         metal_mat_idx: int = 0, iron_mat_idx: int = 0):
    """Build sculpted arm & hand relative to shoulder origin g2b(side*0.22, 1.40, 0)."""
    # Slight natural outward & forward hang
    sh = (0.0, 0.00, 0.00)
    bi = (side * 0.025, -0.14, 0.005)
    el = (side * 0.038, -0.27, -0.008)
    fa = (side * 0.044, -0.40, 0.015)
    wr = (side * 0.046, -0.52, 0.032)

    # Upper arm (deltoid -> bicep -> elbow)
    upper_rings = [
        _ellipse_ring(sh, 0.068, 0.066, n_segs=16),
        _ellipse_ring(bi, 0.062, 0.060, n_segs=16),
        _ellipse_ring(el, 0.052, 0.050, n_segs=16),
    ]
    add_loft(bm, upper_rings, mat_idx=sleeve_mat_idx, cap_start=True, cap_end=True, smooth=True)

    # Rolled sleeve cuff if short_sleeve
    if short_sleeve:
        cuff_rings = [
            _ellipse_ring((side * 0.034, -0.22, -0.002), 0.064, 0.062, n_segs=14),
            _ellipse_ring((side * 0.037, -0.255, -0.006), 0.062, 0.060, n_segs=14),
        ]
        add_loft(bm, cuff_rings, mat_idx=sleeve_mat_idx, cap_start=True, cap_end=True, smooth=True)

    if cyber_forearm:
        # Machined dark-iron elbow ball joint + brass prosthetic forearm + piston rods
        add_uv_sphere(bm, el, (0.054, 0.054, 0.054), mat_idx=iron_mat_idx, u_segs=14, v_segs=8)
        fore_rings = [
            _ellipse_ring(el, 0.046, 0.046, n_segs=14),
            _ellipse_ring(fa, 0.048, 0.044, n_segs=14),
            _ellipse_ring(wr, 0.036, 0.030, n_segs=14),
        ]
        add_loft(bm, fore_rings, mat_idx=metal_mat_idx, cap_start=True, cap_end=True, smooth=True)
        # External hydraulic piston rod & gear collar
        add_cylinder_g(bm, (el[0] + side * 0.042, el[1] - 0.02, el[2]),
                       (wr[0] + side * 0.032, wr[1] + 0.03, wr[2]), 0.010, 0.008, mat_idx=iron_mat_idx, segs=10)
        add_cylinder_g(bm, (fa[0], fa[1] + 0.02, fa[2]), (fa[0], fa[1] - 0.02, fa[2]), 0.052, 0.052,
                       mat_idx=iron_mat_idx, segs=14)
        palm_mat = metal_mat_idx
    else:
        fore_rings = [
            _ellipse_ring(el, 0.050, 0.048, n_segs=16),
            _ellipse_ring(fa, 0.046, 0.042, n_segs=16),
            _ellipse_ring(wr, 0.034, 0.028, n_segs=16),
        ]
        add_loft(bm, fore_rings, mat_idx=forearm_mat_idx, cap_start=True, cap_end=True, smooth=True)
        palm_mat = hand_mat_idx

    # Sculpted palm (wrist -> knuckles)
    kn = (wr[0], wr[1] - 0.075, wr[2] + 0.012)
    palm_rings = [
        _ellipse_ring(wr, 0.033, 0.024, n_segs=12),
        _ellipse_ring((wr[0], wr[1] - 0.038, wr[2] + 0.006), 0.038, 0.022, n_segs=12),
        _ellipse_ring(kn, 0.036, 0.018, n_segs=12),
    ]
    add_loft(bm, palm_rings, mat_idx=palm_mat, cap_start=True, cap_end=True, smooth=True)

    # 4 slightly curled articulated fingers
    for f_i in range(4):
        fz_off = -0.022 + f_i * 0.015
        f_len = 0.068 - abs(f_i - 1.5) * 0.008
        p0 = (kn[0], kn[1], kn[2] + fz_off)
        p1 = (p0[0] - side * 0.008, p0[1] - f_len * 0.55, p0[2] + 0.004)
        p2 = (p1[0] - side * 0.012, p1[1] - f_len * 0.45, p1[2] + 0.002)
        f_rings = [
            _ellipse_ring(p0, 0.0085, 0.0080, n_segs=8),
            _ellipse_ring(p1, 0.0075, 0.0070, n_segs=8),
            _ellipse_ring(p2, 0.0060, 0.0055, n_segs=8),
        ]
        add_loft(bm, f_rings, mat_idx=palm_mat, cap_start=True, cap_end=True, smooth=True)

    # Opposable thumb
    t0 = (wr[0] - side * 0.015, wr[1] - 0.025, wr[2] + 0.026)
    t1 = (t0[0] - side * 0.018, t0[1] - 0.028, t0[2] + 0.018)
    t2 = (t1[0] - side * 0.010, t1[1] - 0.022, t1[2] + 0.008)
    t_rings = [
        _ellipse_ring(t0, 0.010, 0.009, n_segs=8),
        _ellipse_ring(t1, 0.009, 0.008, n_segs=8),
        _ellipse_ring(t2, 0.007, 0.0065, n_segs=8),
    ]
    add_loft(bm, t_rings, mat_idx=palm_mat, cap_start=True, cap_end=True, smooth=True)


def build_anatomical_head(bm: bmesh.types.BMesh, skin_mat_idx: int, eyeball_mat_idx: int,
                          pupil_mat_idx: int, cyber_right_eye: bool = False,
                          optic_mat_idx: int = 0, iron_mat_idx: int = 0,
                          scar_mat_idx: int = -1):
    """Build sculpted anatomical neck & head relative to HeadNode origin g2b(0, 1.48, 0)."""
    # Neck (gy_local = -0.02 .. +0.10)
    neck_rings = [
        _ellipse_ring((0.0, -0.02, -0.005), 0.068, 0.068, n_segs=16),
        _ellipse_ring((0.0, 0.04, 0.002), 0.060, 0.062, n_segs=16),
        _ellipse_ring((0.0, 0.095, 0.008), 0.062, 0.068, n_segs=16),
    ]
    add_loft(bm, neck_rings, mat_idx=skin_mat_idx, cap_start=True, cap_end=True, smooth=True)

    # Sculpted cranium + face using deformed UV sphere (28x16)
    u_segs = 28
    v_segs = 16
    cx, cy, cz = 0.0, 0.185, 0.012
    rx, ry, rz = 0.092, 0.122, 0.112

    rings = []
    for vi in range(1, v_segs):
        phi = -math.pi * 0.5 + (float(vi) / float(v_segs)) * math.pi
        cp = math.cos(phi)
        sp = math.sin(phi)
        ring = []
        for ui in range(u_segs):
            th = (float(ui) / float(u_segs)) * math.tau
            # In Godot coords: x = cos(th)*cp, z = sin(th)*cp (front is sin(th) > 0)
            nx = math.cos(th) * cp
            ny = sp
            nz = math.sin(th) * cp

            px = nx * rx
            py = ny * ry
            pz = nz * rz

            # Anatomical sculpting deformations:
            if nz > 0.15:
                # Jawline & chin taper at bottom
                if ny < -0.35:
                    jaw_t = (-0.35 - ny) / 0.65
                    px *= (1.0 - 0.34 * jaw_t)
                    pz += 0.016 * (1.0 - abs(nx)) * jaw_t
                # Cheekbones
                if -0.15 < ny < 0.15 and 0.35 < abs(nx) < 0.78:
                    pz += 0.010
                    px *= 1.04
                # Recessed eye sockets
                if 0.06 < ny < 0.32 and 0.18 < abs(nx) < 0.56 and nz > 0.55:
                    pz -= 0.016
                # Prominent brow ridge
                if 0.28 < ny < 0.44 and abs(nx) < 0.60 and nz > 0.50:
                    pz += 0.013
                # Nose bridge & tip
                if -0.18 < ny < 0.26 and abs(nx) < 0.16 and nz > 0.70:
                    nose_t = max(0.0, 1.0 - abs(nx) / 0.16)
                    nose_v = math.sin(max(0.0, min(1.0, (0.26 - ny) / 0.44)) * math.pi * 0.85)
                    pz += 0.028 * nose_t * nose_v
                # Sculpted lips
                if -0.36 < ny < -0.20 and abs(nx) < 0.28 and nz > 0.70:
                    lip_t = max(0.0, 1.0 - abs(nx) / 0.28)
                    pz += 0.011 * lip_t
            else:
                # Back of cranium fullness
                if ny > 0.0:
                    pz -= 0.012 * ny

            ring.append(bm.verts.new(g2b(cx + px, cy + py, cz + pz)))
        rings.append(ring)

    v_bot = bm.verts.new(g2b(cx, cy - ry * 0.92, cz + 0.015))
    v_top = bm.verts.new(g2b(cx, cy + ry * 1.02, cz - 0.005))

    for vi in range(len(rings) - 1):
        for ui in range(u_segs):
            nui = (ui + 1) % u_segs
            f = bm.faces.new([rings[vi][ui], rings[vi][nui], rings[vi + 1][nui], rings[vi + 1][ui]])
            f.material_index = skin_mat_idx
            f.smooth = True

    for ui in range(u_segs):
        nui = (ui + 1) % u_segs
        fb = bm.faces.new([v_bot, rings[0][nui], rings[0][ui]])
        fb.material_index = skin_mat_idx
        fb.smooth = True
        ft = bm.faces.new([v_top, rings[-1][ui], rings[-1][nui]])
        ft.material_index = skin_mat_idx
        ft.smooth = True

    # Sculpted ears
    for side in (-1.0, 1.0):
        add_uv_sphere(bm, (side * 0.094, 0.185, 0.004), (0.016, 0.032, 0.020),
                      mat_idx=skin_mat_idx, u_segs=10, v_segs=8, rot_deg_g=(0.0, side * 15.0, 0.0))

    # Eyeballs seated in eye sockets
    # Left eye (-0.034, 0.205, 0.098)
    add_uv_sphere(bm, (-0.034, 0.205, 0.098), (0.014, 0.014, 0.014), mat_idx=eyeball_mat_idx, u_segs=12, v_segs=8)
    add_uv_sphere(bm, (-0.034, 0.205, 0.109), (0.006, 0.006, 0.004), mat_idx=pupil_mat_idx, u_segs=10, v_segs=6)

    # Right eye (+0.034, 0.205, 0.098)
    if cyber_right_eye:
        # Machined steel ocular housing + glowing cyan lens
        add_cylinder_g(bm, (0.034, 0.205, 0.088), (0.034, 0.205, 0.118), 0.019, 0.017, mat_idx=iron_mat_idx, segs=14)
        add_uv_sphere(bm, (0.034, 0.205, 0.116), (0.012, 0.012, 0.009), mat_idx=optic_mat_idx, u_segs=12, v_segs=8)
    else:
        add_uv_sphere(bm, (0.034, 0.205, 0.098), (0.014, 0.014, 0.014), mat_idx=eyeball_mat_idx, u_segs=12, v_segs=8)
        add_uv_sphere(bm, (0.034, 0.205, 0.109), (0.006, 0.006, 0.004), mat_idx=pupil_mat_idx, u_segs=10, v_segs=6)

    # Optional facial scar ridge (Commander)
    if scar_mat_idx >= 0:
        add_cylinder_g(bm, (-0.048, 0.235, 0.102), (-0.032, 0.132, 0.106), 0.0045, 0.0035,
                       mat_idx=scar_mat_idx, segs=8)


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

    # Triplanar UV projection in meters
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

    # Vertex color 'Col' weathering & subtle AO
    if "Col" in mesh.color_attributes:
        col_attr = mesh.color_attributes["Col"]
    else:
        col_attr = mesh.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')

    mw = obj.matrix_world
    verts = mesh.vertices
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            v_co = mw @ verts[mesh.loops[li].vertex_index].co
            r, g, b = 0.92, 0.90, 0.88
            if ground_ao and v_co.z < 0.55:
                ao = 0.64 + 0.36 * max(0.0, min(1.0, v_co.z / 0.55))
                r *= ao
                g *= ao
                b *= ao
            n_val = math.sin(v_co.x * 5.1 + v_co.y * 4.3) * math.cos(v_co.z * 6.2) * 0.04
            r = max(0.05, min(1.0, r + n_val))
            g = max(0.05, min(1.0, g + n_val))
            b = max(0.05, min(1.0, b + n_val))
            col_attr.data[li].color = (r, g, b, 1.0)

    return obj


# =========================================================================
# SHARED WEAPON / GEAR HELPERS
# =========================================================================

def add_slung_rifle(bm: bmesh.types.BMesh, center_g, tilt_deg: float, barrel_len: float,
                    stock_mat: int, steel_mat: int, iron_mat: int,
                    has_scope: bool = False, optic_mat: int = 0):
    """Build a contoured rifle/shotgun slung diagonally across the back (relative to TorsoNode)."""
    rot = Euler((0.0, 0.0, math.radians(tilt_deg)), 'YXZ').to_matrix()
    cx, cy, cz = center_g

    def pt(lx, ly, lz):
        v = rot @ Vector((lx, ly, lz))
        return (cx + v.x, cy + v.y, cz + v.z)

    # Stock & receiver
    stock_rings = [
        _ellipse_ring(pt(0.0, -0.36, 0.0), 0.022, 0.052, n_segs=10, tilt_z_deg=tilt_deg),
        _ellipse_ring(pt(0.0, -0.14, 0.0), 0.020, 0.036, n_segs=10, tilt_z_deg=tilt_deg),
        _ellipse_ring(pt(0.0, 0.14, 0.0), 0.024, 0.042, n_segs=10, tilt_z_deg=tilt_deg),
        _ellipse_ring(pt(0.0, 0.28, 0.0), 0.018, 0.028, n_segs=10, tilt_z_deg=tilt_deg),
    ]
    add_loft(bm, stock_rings, mat_idx=stock_mat, cap_start=True, cap_end=True, smooth=True)

    # Barrel
    add_cylinder_g(bm, pt(0.0, 0.24, -0.01), pt(0.0, 0.24 + barrel_len, -0.01),
                   0.013, 0.011, mat_idx=steel_mat, segs=10)

    if has_scope:
        add_cylinder_g(bm, pt(0.0, -0.04, -0.045), pt(0.0, 0.20, -0.045),
                       0.019, 0.022, mat_idx=iron_mat, segs=12)
        add_uv_sphere(bm, pt(0.0, 0.205, -0.045), (0.018, 0.008, 0.018), mat_idx=optic_mat, u_segs=10, v_segs=6)


# =========================================================================
# 4 CHARACTER BUILDERS
# =========================================================================

def build_trader():
    clear_scene()
    m = get_npc_materials()
    mats = [m["leather"], m["duster"], m["brass"], m["skin"], m["shemagh"],
            m["eyeball"], m["pupil"], m["dark_iron"], m["steel"], m["goggle_glass"]]
    idx = {k: i for i, k in enumerate(["leather", "duster", "brass", "skin", "shemagh",
                                       "eyeball", "pupil", "dark_iron", "steel", "goggle_glass"])}

    # 1. LowerBody
    bm_low = bmesh.new()
    for s in (-1.0, 1.0):
        build_leg_and_boot(bm_low, s, idx["leather"], idx["leather"], idx["brass"])
    build_pelvis_and_belt(bm_low, idx["leather"], idx["leather"], idx["brass"])
    build_coat_tails(bm_low, idx["duster"], bottom_y=0.35, top_y=0.96)
    # Belt pouches
    add_uv_sphere(bm_low, (0.20, 0.89, 0.04), (0.048, 0.068, 0.042), mat_idx=idx["leather"], u_segs=12, v_segs=8)
    add_uv_sphere(bm_low, (-0.20, 0.89, 0.04), (0.042, 0.058, 0.036), mat_idx=idx["brass"], u_segs=12, v_segs=8)
    finalize_mesh_obj("LowerBody", bm_low, (0.0, 0.0, 0.0), mats)

    # 2. TorsoNode (origin at g2b(0, 0.96, 0))
    bm_torso = bmesh.new()
    build_anatomical_torso(bm_torso, idx["duster"], bulk=1.03)
    # Upturned duster collar
    collar_rings = [
        _ellipse_ring((0.0, 0.45, -0.005), 0.115, 0.105, n_segs=18),
        _ellipse_ring((0.0, 0.53, -0.010), 0.125, 0.112, n_segs=18),
    ]
    add_loft(bm_torso, collar_rings, mat_idx=idx["duster"], cap_start=True, cap_end=True, smooth=True)
    # Diagonal leather bandolier + brass cartridges
    for t_i in range(7):
        u = -0.75 + t_i * 0.25
        bx = u * 0.18
        by = 0.26 + u * 0.16
        add_uv_sphere(bm_torso, (bx, by, 0.132), (0.022, 0.036, 0.016), mat_idx=idx["leather"],
                      u_segs=8, v_segs=6, rot_deg_g=(0.0, 0.0, -36.0))
        add_cylinder_g(bm_torso, (bx - 0.008, by - 0.024, 0.146), (bx + 0.008, by + 0.024, 0.146),
                       0.008, 0.006, mat_idx=idx["brass"], segs=8)
    # Rifle slung across back
    add_slung_rifle(bm_torso, (0.0, 0.28, -0.155), tilt_deg=-34.0, barrel_len=0.38,
                    stock_mat=idx["leather"], steel_mat=idx["steel"], iron_mat=idx["dark_iron"])
    finalize_mesh_obj("TorsoNode", bm_torso, (0.0, 0.96, 0.0), mats)

    # 3. HeadNode (origin at g2b(0, 1.48, 0))
    bm_head = bmesh.new()
    build_anatomical_head(bm_head, idx["skin"], idx["eyeball"], idx["pupil"])
    # Lower face shemagh wrap
    wrap_rings = [
        _ellipse_ring((0.0, 0.04, 0.010), 0.088, 0.095, n_segs=18),
        _ellipse_ring((0.0, 0.11, 0.016), 0.098, 0.112, n_segs=18),
        _ellipse_ring((0.0, 0.175, 0.018), 0.096, 0.114, n_segs=18),
    ]
    add_loft(bm_head, wrap_rings, mat_idx=idx["shemagh"], cap_start=True, cap_end=True, smooth=True)
    # Wrapped shemagh turban on crown
    turban_rings = [
        _ellipse_ring((0.0, 0.235, 0.006), 0.108, 0.120, n_segs=20),
        _ellipse_ring((0.0, 0.290, 0.002), 0.114, 0.124, n_segs=20),
        _ellipse_ring((0.0, 0.335, -0.002), 0.092, 0.100, n_segs=20),
    ]
    add_loft(bm_head, turban_rings, mat_idx=idx["shemagh"], cap_start=True, cap_end=True, smooth=True)
    # Round brass aviator goggles on brow
    for side in (-1.0, 1.0):
        add_cylinder_g(bm_head, (side * 0.042, 0.250, 0.095), (side * 0.042, 0.250, 0.128),
                       0.028, 0.028, mat_idx=idx["brass"], segs=14)
        add_uv_sphere(bm_head, (side * 0.042, 0.250, 0.126), (0.022, 0.022, 0.008),
                      mat_idx=idx["goggle_glass"], u_segs=12, v_segs=6)
    finalize_mesh_obj("HeadNode", bm_head, (0.0, 1.48, 0.0), mats)

    # 4. LeftArmNode (cybernetic brass-and-iron prosthetic forearm)
    bm_larm = bmesh.new()
    build_anatomical_arm(bm_larm, -1.0, idx["duster"], idx["duster"], idx["skin"],
                         cyber_forearm=True, metal_mat_idx=idx["brass"], iron_mat_idx=idx["dark_iron"])
    finalize_mesh_obj("LeftArmNode", bm_larm, (-0.22, 1.40, 0.0), mats)

    # 5. RightArmNode
    bm_rarm = bmesh.new()
    build_anatomical_arm(bm_rarm, +1.0, idx["duster"], idx["duster"], idx["skin"])
    finalize_mesh_obj("RightArmNode", bm_rarm, (0.22, 1.40, 0.0), mats)

    export_npc_glb("npc_trader.glb")


def build_mechanic():
    clear_scene()
    m = get_npc_materials()
    mats = [m["fatigues"], m["apron"], m["leather"], m["skin"], m["hair"], m["eyeball"],
            m["pupil"], m["optic_cyan"], m["dark_iron"], m["steel"], m["goggle_glass"], m["brass"]]
    idx = {k: i for i, k in enumerate(["fatigues", "apron", "leather", "skin", "hair", "eyeball",
                                       "pupil", "optic_cyan", "dark_iron", "steel", "goggle_glass", "brass"])}

    # 1. LowerBody
    bm_low = bmesh.new()
    for s in (-1.0, 1.0):
        build_leg_and_boot(bm_low, s, idx["fatigues"], idx["leather"], idx["steel"])
    build_pelvis_and_belt(bm_low, idx["fatigues"], idx["leather"], idx["steel"])
    # Lower leather apron flap
    apron_low = [
        _ellipse_ring((0.0, 0.44, 0.055), 0.195, 0.095, n_segs=16),
        _ellipse_ring((0.0, 0.72, 0.062), 0.185, 0.095, n_segs=16),
        _ellipse_ring((0.0, 0.96, 0.065), 0.175, 0.090, n_segs=16),
    ]
    add_loft(bm_low, apron_low, mat_idx=idx["apron"], cap_start=True, cap_end=True, smooth=True)
    finalize_mesh_obj("LowerBody", bm_low, (0.0, 0.0, 0.0), mats)

    # 2. TorsoNode
    bm_torso = bmesh.new()
    build_anatomical_torso(bm_torso, idx["fatigues"], bulk=1.08)
    # Contoured oiled leather welding apron bib + chest pocket + straps
    bib_rings = [
        _ellipse_ring((0.0, 0.00, 0.065), 0.176, 0.072, n_segs=16),
        _ellipse_ring((0.0, 0.22, 0.082), 0.168, 0.070, n_segs=16),
        _ellipse_ring((0.0, 0.40, 0.084), 0.132, 0.062, n_segs=16),
    ]
    add_loft(bm_torso, bib_rings, mat_idx=idx["apron"], cap_start=True, cap_end=True, smooth=True)
    add_uv_sphere(bm_torso, (0.0, 0.24, 0.148), (0.072, 0.065, 0.018), mat_idx=idx["leather"], u_segs=10, v_segs=6)
    # Pump shotgun slung diagonally on back
    add_slung_rifle(bm_torso, (0.0, 0.28, -0.155), tilt_deg=30.0, barrel_len=0.28,
                    stock_mat=idx["apron"], steel_mat=idx["steel"], iron_mat=idx["dark_iron"])
    finalize_mesh_obj("TorsoNode", bm_torso, (0.0, 0.96, 0.0), mats)

    # 3. HeadNode
    bm_head = bmesh.new()
    build_anatomical_head(bm_head, idx["skin"], idx["eyeball"], idx["pupil"],
                          cyber_right_eye=True, optic_mat_idx=idx["optic_cyan"], iron_mat_idx=idx["dark_iron"])
    # Sculpted full beard + mustache
    beard_rings = [
        _ellipse_ring((0.0, 0.04, 0.065), 0.042, 0.040, n_segs=14),
        _ellipse_ring((0.0, 0.09, 0.058), 0.076, 0.066, n_segs=14),
        _ellipse_ring((0.0, 0.145, 0.052), 0.086, 0.072, n_segs=14),
    ]
    add_loft(bm_head, beard_rings, mat_idx=idx["hair"], cap_start=True, cap_end=True, smooth=True)
    # Flipped-up riveted steel welding mask on forehead
    mask_rings = [
        _ellipse_ring((0.0, 0.275, 0.058), 0.112, 0.095, n_segs=16, tilt_x_deg=-28.0),
        _ellipse_ring((0.0, 0.350, 0.015), 0.115, 0.100, n_segs=16, tilt_x_deg=-28.0),
    ]
    add_loft(bm_head, mask_rings, mat_idx=idx["dark_iron"], cap_start=True, cap_end=True, smooth=True)
    add_uv_sphere(bm_head, (0.0, 0.315, 0.105), (0.068, 0.024, 0.014),
                  mat_idx=idx["goggle_glass"], u_segs=12, v_segs=6, rot_deg_g=(-28.0, 0.0, 0.0))
    finalize_mesh_obj("HeadNode", bm_head, (0.0, 1.48, 0.0), mats)

    # 4. LeftArmNode (rolled sleeves, muscular forearm, leather work glove)
    bm_larm = bmesh.new()
    build_anatomical_arm(bm_larm, -1.0, idx["fatigues"], idx["skin"], idx["leather"], short_sleeve=True)
    finalize_mesh_obj("LeftArmNode", bm_larm, (-0.22, 1.40, 0.0), mats)

    # 5. RightArmNode + PropToolNode (heavy contoured steel adjustable wrench)
    bm_rarm = bmesh.new()
    build_anatomical_arm(bm_rarm, +1.0, idx["fatigues"], idx["skin"], idx["leather"], short_sleeve=True)
    rarm_obj = finalize_mesh_obj("RightArmNode", bm_rarm, (0.22, 1.40, 0.0), mats)

    bm_tool = bmesh.new()
    # Handle & jaw relative to hand grip (0.046, -0.56, 0.045)
    add_cylinder_g(bm_tool, (0.0, -0.14, -0.04), (0.0, 0.24, 0.06), 0.016, 0.019, mat_idx=idx["steel"], segs=12)
    add_uv_sphere(bm_tool, (0.0, 0.26, 0.07), (0.042, 0.048, 0.016), mat_idx=idx["steel"], u_segs=12, v_segs=8)
    add_uv_sphere(bm_tool, (0.022, 0.28, 0.075), (0.018, 0.028, 0.015), mat_idx=idx["dark_iron"], u_segs=10, v_segs=6)
    finalize_mesh_obj("PropToolNode", bm_tool, (0.046, -0.56, 0.045), mats, parent=rarm_obj, ground_ao=False)

    export_npc_glb("npc_mechanic.glb")


def build_commander():
    clear_scene()
    m = get_npc_materials()
    mats = [m["fatigues"], m["kevlar"], m["leather"], m["skin"], m["skin_scar"], m["eyeball"],
            m["pupil"], m["beret"], m["brass"], m["dark_iron"], m["steel"], m["led_green"], m["optic_cyan"]]
    idx = {k: i for i, k in enumerate(["fatigues", "kevlar", "leather", "skin", "skin_scar", "eyeball",
                                       "pupil", "beret", "brass", "dark_iron", "steel", "led_green", "optic_cyan"])}

    # 1. LowerBody
    bm_low = bmesh.new()
    for s in (-1.0, 1.0):
        build_leg_and_boot(bm_low, s, idx["fatigues"], idx["leather"], idx["dark_iron"])
    build_pelvis_and_belt(bm_low, idx["fatigues"], idx["leather"], idx["brass"])
    # Holstered revolver on right thigh
    add_uv_sphere(bm_low, (0.195, 0.78, 0.02), (0.036, 0.095, 0.048), mat_idx=idx["leather"], u_segs=12, v_segs=8)
    add_cylinder_g(bm_low, (0.20, 0.84, 0.01), (0.20, 0.89, 0.04), 0.016, 0.014, mat_idx=idx["dark_iron"], segs=10)
    finalize_mesh_obj("LowerBody", bm_low, (0.0, 0.0, 0.0), mats)

    # 2. TorsoNode
    bm_torso = bmesh.new()
    build_anatomical_torso(bm_torso, idx["fatigues"], bulk=1.02)
    # Contoured ceramic-plate tactical vest + shoulder pads + pouches
    vest_rings = [
        _ellipse_ring((0.0, 0.06, 0.008), 0.192, 0.136, n_segs=18),
        _ellipse_ring((0.0, 0.24, 0.014), 0.214, 0.148, n_segs=18),
        _ellipse_ring((0.0, 0.40, 0.010), 0.210, 0.144, n_segs=18),
    ]
    add_loft(bm_torso, vest_rings, mat_idx=idx["kevlar"], cap_start=True, cap_end=True, smooth=True)
    # MOLLE pouches + rebel crimson chevron
    for px in (-0.08, 0.0, 0.08):
        add_uv_sphere(bm_torso, (px, 0.14, 0.150), (0.034, 0.048, 0.022), mat_idx=idx["kevlar"], u_segs=10, v_segs=6)
    add_uv_sphere(bm_torso, (0.0, 0.34, 0.152), (0.052, 0.022, 0.012), mat_idx=idx["beret"], u_segs=10, v_segs=6)
    # Shoulder tactical radio on left shoulder with whip antenna & green LED
    add_uv_sphere(bm_torso, (-0.17, 0.44, 0.075), (0.036, 0.062, 0.032), mat_idx=idx["dark_iron"], u_segs=10, v_segs=8)
    add_cylinder_g(bm_torso, (-0.175, 0.49, 0.075), (-0.185, 0.78, 0.065), 0.005, 0.003, mat_idx=idx["dark_iron"], segs=8)
    add_uv_sphere(bm_torso, (-0.165, 0.47, 0.104), (0.010, 0.010, 0.010), mat_idx=idx["led_green"], u_segs=8, v_segs=6)
    # Scoped sniper rifle slung across back
    add_slung_rifle(bm_torso, (0.0, 0.30, -0.165), tilt_deg=-26.0, barrel_len=0.46,
                    stock_mat=idx["dark_iron"], steel_mat=idx["steel"], iron_mat=idx["dark_iron"],
                    has_scope=True, optic_mat=idx["optic_cyan"])
    finalize_mesh_obj("TorsoNode", bm_torso, (0.0, 0.96, 0.0), mats)

    # 3. HeadNode
    bm_head = bmesh.new()
    build_anatomical_head(bm_head, idx["skin"], idx["eyeball"], idx["pupil"], scar_mat_idx=idx["skin_scar"])
    # Tilted crimson military beret with folded leather brim & brass insignia
    beret_rings = [
        _ellipse_ring((0.008, 0.255, 0.004), 0.098, 0.114, n_segs=20, tilt_z_deg=-14.0),
        _ellipse_ring((0.024, 0.305, 0.000), 0.118, 0.128, n_segs=20, tilt_z_deg=-14.0),
        _ellipse_ring((0.028, 0.335, -0.004), 0.088, 0.098, n_segs=20, tilt_z_deg=-14.0),
    ]
    add_loft(bm_head, beret_rings, mat_idx=idx["beret"], cap_start=True, cap_end=True, smooth=True)
    # Brim band + brass insignia
    brim_rings = [
        _ellipse_ring((0.005, 0.245, 0.005), 0.098, 0.114, n_segs=20, tilt_z_deg=-14.0),
        _ellipse_ring((0.008, 0.260, 0.005), 0.099, 0.115, n_segs=20, tilt_z_deg=-14.0),
    ]
    add_loft(bm_head, brim_rings, mat_idx=idx["leather"], cap_start=True, cap_end=True, smooth=True)
    add_uv_sphere(bm_head, (0.055, 0.285, 0.105), (0.020, 0.022, 0.010), mat_idx=idx["brass"], u_segs=10, v_segs=6)
    finalize_mesh_obj("HeadNode", bm_head, (0.0, 1.48, 0.0), mats)

    # 4. LeftArmNode & 5. RightArmNode
    bm_larm = bmesh.new()
    build_anatomical_arm(bm_larm, -1.0, idx["fatigues"], idx["fatigues"], idx["leather"])
    finalize_mesh_obj("LeftArmNode", bm_larm, (-0.22, 1.40, 0.0), mats)

    bm_rarm = bmesh.new()
    build_anatomical_arm(bm_rarm, +1.0, idx["fatigues"], idx["fatigues"], idx["leather"])
    finalize_mesh_obj("RightArmNode", bm_rarm, (0.22, 1.40, 0.0), mats)

    export_npc_glb("npc_commander.glb")


def build_traveler():
    clear_scene()
    m = get_npc_materials()
    mats = [m["leather"], m["cloak"], m["duster"], m["shemagh"], m["skin"], m["eyeball"],
            m["pupil"], m["brass"], m["wood"], m["dark_iron"], m["lantern_flame"]]
    idx = {k: i for i, k in enumerate(["leather", "cloak", "duster", "shemagh", "skin", "eyeball",
                                       "pupil", "brass", "wood", "dark_iron", "lantern_flame"])}

    # 1. LowerBody
    bm_low = bmesh.new()
    for s in (-1.0, 1.0):
        build_leg_and_boot(bm_low, s, idx["leather"], idx["leather"], idx["brass"])
    build_pelvis_and_belt(bm_low, idx["leather"], idx["leather"], idx["brass"])
    build_coat_tails(bm_low, idx["cloak"], bottom_y=0.40, top_y=0.96)
    finalize_mesh_obj("LowerBody", bm_low, (0.0, 0.0, 0.0), mats)

    # 2. TorsoNode
    bm_torso = bmesh.new()
    build_anatomical_torso(bm_torso, idx["cloak"], bulk=1.06)
    # Draped terracotta poncho shoulder mantle
    poncho_rings = [
        _ellipse_ring((0.0, 0.16, 0.004), 0.255, 0.185, n_segs=20),
        _ellipse_ring((0.0, 0.34, 0.006), 0.252, 0.165, n_segs=20),
        _ellipse_ring((0.0, 0.48, 0.000), 0.145, 0.115, n_segs=20),
    ]
    add_loft(bm_torso, poncho_rings, mat_idx=idx["cloak"], cap_start=True, cap_end=True, smooth=True)
    # Layered neck scarf
    scarf_rings = [
        _ellipse_ring((0.0, 0.44, 0.008), 0.132, 0.118, n_segs=18),
        _ellipse_ring((0.0, 0.52, 0.008), 0.115, 0.105, n_segs=18),
    ]
    add_loft(bm_torso, scarf_rings, mat_idx=idx["shemagh"], cap_start=True, cap_end=True, smooth=True)
    # Bulky canvas rucksack + rolled blanket + brass canteen on back
    add_uv_sphere(bm_torso, (0.0, 0.26, -0.22), (0.165, 0.215, 0.105), mat_idx=idx["duster"], u_segs=14, v_segs=10)
    add_cylinder_g(bm_torso, (-0.18, 0.48, -0.22), (0.18, 0.48, -0.22), 0.068, 0.068, mat_idx=idx["shemagh"], segs=14)
    add_uv_sphere(bm_torso, (0.18, 0.16, -0.19), (0.052, 0.072, 0.042), mat_idx=idx["brass"], u_segs=12, v_segs=8)
    finalize_mesh_obj("TorsoNode", bm_torso, (0.0, 0.96, 0.0), mats)

    # 3. HeadNode
    bm_head = bmesh.new()
    build_anatomical_head(bm_head, idx["skin"], idx["eyeball"], idx["pupil"])
    # Wide-brimmed battered leather nomad hat + brass hatband
    brim_rings = [
        _ellipse_ring((0.0, 0.255, 0.004), 0.225, 0.235, n_segs=24),
        _ellipse_ring((0.0, 0.268, 0.004), 0.102, 0.114, n_segs=24),
    ]
    add_loft(bm_head, brim_rings, mat_idx=idx["leather"], cap_start=True, cap_end=True, smooth=True)
    crown_rings = [
        _ellipse_ring((0.0, 0.268, 0.004), 0.102, 0.114, n_segs=20),
        _ellipse_ring((0.0, 0.340, 0.004), 0.092, 0.104, n_segs=20),
        _ellipse_ring((0.0, 0.375, 0.004), 0.074, 0.088, n_segs=20),
    ]
    add_loft(bm_head, crown_rings, mat_idx=idx["leather"], cap_start=True, cap_end=True, smooth=True)
    band_rings = [
        _ellipse_ring((0.0, 0.270, 0.004), 0.105, 0.117, n_segs=20),
        _ellipse_ring((0.0, 0.292, 0.004), 0.104, 0.116, n_segs=20),
    ]
    add_loft(bm_head, band_rings, mat_idx=idx["brass"], cap_start=True, cap_end=True, smooth=True)
    finalize_mesh_obj("HeadNode", bm_head, (0.0, 1.48, 0.0), mats)

    # 4. LeftArmNode + carved wooden walking staff + hanging iron oil lantern + LanternPoint
    bm_larm = bmesh.new()
    build_anatomical_arm(bm_larm, -1.0, idx["cloak"], idx["cloak"], idx["skin"])
    # Staff relative to LeftArmNode (-0.22, 1.40, 0): ground is gy_local = -1.40, top is +0.48
    st_x, st_z = -0.048, 0.055
    add_cylinder_g(bm_larm, (st_x, -1.40, st_z), (st_x, 0.44, st_z + 0.02), 0.022, 0.026, mat_idx=idx["wood"], segs=12)
    add_uv_sphere(bm_larm, (st_x, 0.46, st_z + 0.02), (0.036, 0.042, 0.036), mat_idx=idx["wood"], u_segs=10, v_segs=8)
    # Iron lantern hook bracket
    add_cylinder_g(bm_larm, (st_x, 0.36, st_z + 0.02), (st_x, 0.34, st_z + 0.16), 0.010, 0.008, mat_idx=idx["dark_iron"], segs=8)
    # Hanging iron oil lantern cage + glowing flame core
    lx, ly, lz = st_x, 0.23, st_z + 0.16
    add_cylinder_g(bm_larm, (lx, ly + 0.07, lz), (lx, ly + 0.10, lz), 0.055, 0.022, mat_idx=idx["dark_iron"], segs=12)
    add_cylinder_g(bm_larm, (lx, ly - 0.06, lz), (lx, ly - 0.03, lz), 0.048, 0.055, mat_idx=idx["dark_iron"], segs=12)
    for bi in range(4):
        ang = bi * math.pi * 0.5 + 0.35
        bx, bz = lx + math.cos(ang) * 0.046, lz + math.sin(ang) * 0.046
        add_cylinder_g(bm_larm, (bx, ly - 0.03, bz), (bx, ly + 0.07, bz), 0.004, 0.004, mat_idx=idx["dark_iron"], segs=6)
    add_uv_sphere(bm_larm, (lx, ly + 0.02, lz), (0.036, 0.048, 0.036), mat_idx=idx["lantern_flame"], u_segs=12, v_segs=8)
    larm_obj = finalize_mesh_obj("LeftArmNode", bm_larm, (-0.22, 1.40, 0.0), mats)

    # LanternPoint Empty child on LeftArmNode
    lantern_pt = bpy.data.objects.new("LanternPoint", None)
    lantern_pt.empty_display_type = 'PLAIN_AXES'
    lantern_pt.empty_display_size = 0.08
    lantern_pt.location = g2b(lx, ly + 0.02, lz)
    lantern_pt.parent = larm_obj
    bpy.context.collection.objects.link(lantern_pt)

    # 5. RightArmNode (free for waving)
    bm_rarm = bmesh.new()
    build_anatomical_arm(bm_rarm, +1.0, idx["cloak"], idx["cloak"], idx["skin"])
    finalize_mesh_obj("RightArmNode", bm_rarm, (0.22, 1.40, 0.0), mats)

    export_npc_glb("npc_traveler.glb")


def export_npc_glb(filename: str) -> None:
    os.makedirs(NPC_OUT_DIR, exist_ok=True)
    export_path = os.path.join(NPC_OUT_DIR, filename)
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        export_yup=True,
        export_apply=True,
        export_materials='EXPORT',
        export_attributes=True,
    )
    mesh_count = 0
    tri_count = 0
    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            mesh_count += 1
            tri_count += sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
    print(f"EXPORTED_NPC: {filename} | meshes={mesh_count} | tris={tri_count} | mats={len(bpy.data.materials)}")


if __name__ == "__main__":
    build_trader()
    build_mechanic()
    build_commander()
    build_traveler()
    print("ALL_4_NPCS_BUILT")
