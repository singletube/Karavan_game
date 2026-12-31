import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector, Euler

OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\loot"


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(
    name: str,
    color: tuple,
    metallic: float = 0.0,
    roughness: float = 0.65,
    emission: tuple | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color[:3], 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission is not None and emission_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (*emission[:3], 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_bevel_modifier(obj: bpy.types.Object, width: float = 0.003, segments: int = 2) -> None:
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32.0)


def create_mesh_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def bm_box(bm: bmesh.types.BMesh, size: tuple, center: tuple = (0.0, 0.0, 0.0), rot: tuple = (0.0, 0.0, 0.0)) -> None:
    mat_t = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    mat_s = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_t @ mat_s)


def bm_cyl(
    bm: bmesh.types.BMesh,
    radius1: float,
    radius2: float,
    depth: float,
    segs: int = 16,
    center: tuple = (0.0, 0.0, 0.0),
    rot: tuple = (0.0, 0.0, 0.0),
) -> None:
    mat_t = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=mat_t,
    )


def build_cartridge(
    name: str,
    case_r: float,
    case_h: float,
    neck_r: float,
    neck_h: float,
    bullet_h: float,
    loc: tuple,
    rot: tuple,
    mat_brass: bpy.types.Material,
    mat_copper: bpy.types.Material,
    rimmed: bool = True,
) -> list:
    objs = []
    # Brass casing + rim + neck
    bm_c = bmesh.new()
    if rimmed:
        bm_cyl(bm_c, case_r * 1.14, case_r * 1.14, 0.004, 14, (0, 0, 0.002))
        bm_cyl(bm_c, case_r * 0.88, case_r, 0.003, 14, (0, 0, 0.0055))
    bm_cyl(bm_c, case_r, case_r * 0.98, case_h, 14, (0, 0, case_h * 0.5 + 0.006))
    if neck_h > 0.0:
        bm_cyl(bm_c, case_r * 0.98, neck_r, neck_h * 0.45, 14, (0, 0, case_h + 0.006 + neck_h * 0.225))
        bm_cyl(bm_c, neck_r, neck_r, neck_h * 0.55, 14, (0, 0, case_h + 0.006 + neck_h * 0.725))
    obj_c = create_mesh_obj(name + "_Case", bm_c, mat_brass)
    obj_c.location = loc
    obj_c.rotation_euler = rot
    objs.append(obj_c)

    # Copper projectile tip
    bm_b = bmesh.new()
    tip_z = case_h + 0.006 + neck_h
    r_base = neck_r * 0.92 if neck_h > 0.0 else case_r * 0.92
    bm_cyl(bm_b, r_base, r_base * 0.72, bullet_h * 0.55, 14, (0, 0, tip_z + bullet_h * 0.275))
    bm_cyl(bm_b, r_base * 0.72, r_base * 0.14, bullet_h * 0.45, 14, (0, 0, tip_z + bullet_h * 0.775))
    obj_b = create_mesh_obj(name + "_Tip", bm_b, mat_copper)
    obj_b.location = loc
    obj_b.rotation_euler = rot
    objs.append(obj_b)
    return objs


def export_glb(filename: str, ground_z: bool = True) -> None:
    bpy.ops.object.select_all(action="SELECT")
    for obj in bpy.context.selected_objects:
        if obj.type == "MESH":
            bpy.context.view_layer.objects.active = obj
            for mod in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)

    if ground_z:
        min_z = 9999.0
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                for v in obj.data.vertices:
                    wz = (obj.matrix_world @ v.co).z
                    if wz < min_z:
                        min_z = wz
        if min_z < 9000.0 and abs(min_z) > 1e-5:
            for obj in bpy.data.objects:
                if obj.type == "MESH":
                    obj.location.z -= min_z

    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Exported {out_path}")


# 1. REVOLVER .44 AMMO
def build_ammo_revolver() -> None:
    reset_scene()
    m_cardboard = make_pbr_mat("RevCardboard", (0.42, 0.30, 0.18), 0.0, 0.88)
    m_tray = make_pbr_mat("RevTray", (0.18, 0.16, 0.14), 0.05, 0.82)
    m_brass = make_pbr_mat("RevBrass", (0.78, 0.60, 0.24), 0.92, 0.28)
    m_copper = make_pbr_mat("RevCopper", (0.68, 0.34, 0.18), 0.88, 0.34)

    # Open beveled carton base
    bm_box_base = bmesh.new()
    # Bottom
    bm_box(bm_box_base, (0.16, 0.11, 0.014), (0, 0, 0.007))
    # 4 walls
    bm_box(bm_box_base, (0.16, 0.008, 0.052), (0, 0.051, 0.033))
    bm_box(bm_box_base, (0.16, 0.008, 0.052), (0, -0.051, 0.033))
    bm_box(bm_box_base, (0.008, 0.11, 0.052), (-0.076, 0, 0.033))
    bm_box(bm_box_base, (0.008, 0.11, 0.052), (0.076, 0, 0.033))
    # Folded open lid
    bm_box(bm_box_base, (0.162, 0.112, 0.007), (0, 0.095, 0.072), (math.radians(-68), 0, 0))
    obj_box = create_mesh_obj("RevolverBox", bm_box_base, m_cardboard)
    add_bevel_modifier(obj_box, 0.002, 2)

    # Internal perforated divider tray
    bm_tr = bmesh.new()
    bm_box(bm_tr, (0.142, 0.092, 0.020), (0, 0, 0.024))
    obj_tr = create_mesh_obj("RevolverTray", bm_tr, m_tray)
    add_bevel_modifier(obj_tr, 0.0015, 1)

    # 4 upright .44 cartridges in tray + 2 lying in front
    for ix in range(4):
        x = -0.045 + ix * 0.030
        build_cartridge(f"RevRound_{ix}", 0.011, 0.050, 0.0, 0.0, 0.020, (x, 0.012, 0.032), (0, 0, 0), m_brass, m_copper)
    build_cartridge("RevLoose_0", 0.011, 0.050, 0.0, 0.0, 0.020, (-0.03, -0.105, 0.012), (math.radians(90), 0, math.radians(24)), m_brass, m_copper)
    build_cartridge("RevLoose_1", 0.011, 0.050, 0.0, 0.0, 0.020, (0.04, -0.115, 0.012), (math.radians(90), 0, math.radians(-18)), m_brass, m_copper)
    export_glb("ammo_revolver.glb")


# 2. AK 7.62x39 MAGAZINE + ROUNDS
def build_ammo_ak() -> None:
    reset_scene()
    m_bakelite = make_pbr_mat("AKBakelite", (0.46, 0.19, 0.09), 0.12, 0.52)
    m_steel = make_pbr_mat("AKSteel", (0.16, 0.17, 0.18), 0.85, 0.42)
    m_brass = make_pbr_mat("AKBrass", (0.76, 0.58, 0.22), 0.90, 0.30)
    m_copper = make_pbr_mat("AKCopper", (0.66, 0.32, 0.16), 0.88, 0.34)

    # Curved ribbed AK mag built from 7 angled segments
    bm_mag = bmesh.new()
    segs = 7
    for i in range(segs):
        t = i / float(segs - 1)
        ang = math.radians(-6.0 + t * 30.0)
        z = 0.022 + i * 0.032
        x = -math.sin(ang * 0.55) * (i * 0.016)
        bm_box(bm_mag, (0.072, 0.028, 0.035), (x, 0, z), (0, ang, 0))
        if i % 2 == 1:
            # Reinforcing side rib
            bm_box(bm_mag, (0.066, 0.033, 0.009), (x, 0, z), (0, ang, 0))
    obj_mag = create_mesh_obj("AKMagBody", bm_mag, m_bakelite)
    add_bevel_modifier(obj_mag, 0.0025, 2)
    obj_mag.rotation_euler = (math.radians(78), 0, math.radians(-18))
    obj_mag.location = (-0.02, 0.02, 0.018)

    # Steel feed lips + floorplate
    bm_lip = bmesh.new()
    bm_box(bm_lip, (0.068, 0.030, 0.018), (0.002, 0, 0.012), (0, math.radians(-6), 0))
    obj_lip = create_mesh_obj("AKMagFeed", bm_lip, m_steel)
    add_bevel_modifier(obj_lip, 0.002, 1)
    obj_lip.rotation_euler = obj_mag.rotation_euler
    obj_lip.location = obj_mag.location

    # 3 loose 7.62x39 bottlenecked rounds beside magazine
    for idx, (lx, ly, rz) in enumerate([(0.06, -0.09, 0.35), (0.09, -0.06, 0.55), (0.03, -0.11, -0.20)]):
        build_cartridge(
            f"AKRound_{idx}",
            0.009, 0.044, 0.0068, 0.012, 0.024,
            (lx, ly, 0.010),
            (math.radians(90), 0, rz),
            m_brass, m_copper, rimmed=False,
        )
    export_glb("ammo_ak.glb")


# 3. SNIPER 7.62x54R STRIPPER CLIP + CASE
def build_ammo_sniper() -> None:
    reset_scene()
    m_olive = make_pbr_mat("SniperOlive", (0.20, 0.24, 0.16), 0.72, 0.48)
    m_clip = make_pbr_mat("SniperClip", (0.24, 0.25, 0.24), 0.88, 0.38)
    m_brass = make_pbr_mat("SniperBrass", (0.80, 0.62, 0.24), 0.92, 0.26)
    m_copper = make_pbr_mat("SniperCopper", (0.72, 0.36, 0.18), 0.90, 0.30)

    # Small stamped metal ammo tin
    bm_tin = bmesh.new()
    bm_box(bm_tin, (0.18, 0.11, 0.055), (0, 0.04, 0.0275))
    bm_box(bm_tin, (0.188, 0.118, 0.014), (0, 0.04, 0.056))
    bm_box(bm_tin, (0.045, 0.018, 0.018), (0, -0.022, 0.040))  # Latch
    obj_tin = create_mesh_obj("SniperTin", bm_tin, m_olive)
    add_bevel_modifier(obj_tin, 0.003, 2)

    # Stripper clip resting on top at slight angle
    bm_cl = bmesh.new()
    bm_box(bm_cl, (0.115, 0.024, 0.016), (0, 0, 0))
    bm_box(bm_cl, (0.118, 0.028, 0.004), (0, 0, -0.007))
    obj_cl = create_mesh_obj("StripperClip", bm_cl, m_clip)
    add_bevel_modifier(obj_cl, 0.0015, 1)
    obj_cl.location = (0.0, -0.06, 0.012)
    obj_cl.rotation_euler = (math.radians(82), 0, math.radians(14))

    for i in range(5):
        ox = -0.042 + i * 0.021
        build_cartridge(
            f"SniperRound_{i}",
            0.0095, 0.062, 0.0068, 0.015, 0.030,
            (ox * math.cos(math.radians(14)), -0.06 + ox * math.sin(math.radians(14)), 0.013),
            (math.radians(82), 0, math.radians(14)),
            m_brass, m_copper, rimmed=True,
        )
    export_glb("ammo_sniper.glb")


# 4. SHOTGUN 12G CARTON + RED SHELLS
def build_ammo_shotgun() -> None:
    reset_scene()
    m_carton = make_pbr_mat("ShotgunCarton", (0.36, 0.24, 0.16), 0.0, 0.88)
    m_red = make_pbr_mat("ShotgunRed", (0.58, 0.09, 0.08), 0.08, 0.44)
    m_brass = make_pbr_mat("ShotgunBrass", (0.82, 0.64, 0.26), 0.94, 0.26)

    bm_box_s = bmesh.new()
    bm_box(bm_box_s, (0.14, 0.095, 0.052), (0, 0.02, 0.026))
    bm_box(bm_box_s, (0.142, 0.095, 0.006), (0, 0.085, 0.068), (math.radians(-55), 0, 0))
    obj_c = create_mesh_obj("ShotgunCarton", bm_box_s, m_carton)
    add_bevel_modifier(obj_c, 0.002, 2)

    def make_shell(idx: int, pos: tuple, rot: tuple) -> None:
        bm_b = bmesh.new()
        bm_cyl(bm_b, 0.0155, 0.0155, 0.004, 16, (0, 0, 0.002))
        bm_cyl(bm_b, 0.0142, 0.0142, 0.022, 16, (0, 0, 0.013))
        ob = create_mesh_obj(f"ShellBrass_{idx}", bm_b, m_brass)
        ob.location = pos
        ob.rotation_euler = rot

        bm_p = bmesh.new()
        bm_cyl(bm_p, 0.0138, 0.0135, 0.058, 16, (0, 0, 0.051))
        op = create_mesh_obj(f"ShellHull_{idx}", bm_p, m_red)
        op.location = pos
        op.rotation_euler = rot

    for i in range(3):
        make_shell(i, (-0.036 + i * 0.036, 0.02, 0.022), (0, 0, 0))
    make_shell(3, (-0.04, -0.085, 0.015), (math.radians(90), 0, math.radians(28)))
    make_shell(4, (0.045, -0.092, 0.015), (math.radians(90), 0, math.radians(-22)))
    export_glb("ammo_shotgun.glb")


# 5. CROSSBOW BOLTS BUNDLE
def build_ammo_bolts() -> None:
    reset_scene()
    m_shaft = make_pbr_mat("BoltShaft", (0.28, 0.30, 0.32), 0.85, 0.36)
    m_tip = make_pbr_mat("BoltTip", (0.45, 0.48, 0.52), 0.92, 0.25)
    m_fletch = make_pbr_mat("BoltFletch", (0.62, 0.14, 0.10), 0.05, 0.65)
    m_leather = make_pbr_mat("BoltStrap", (0.24, 0.15, 0.09), 0.0, 0.85)

    offsets = [(-0.014, 0.0), (0.014, 0.0), (-0.007, 0.022), (0.009, 0.022)]
    for i, (ox, oz) in enumerate(offsets):
        bm_s = bmesh.new()
        bm_cyl(bm_s, 0.0055, 0.0055, 0.34, 10, (ox, 0, 0.012 + oz), (math.radians(90), 0, 0))
        create_mesh_obj(f"BoltShaft_{i}", bm_s, m_shaft)

        bm_t = bmesh.new()
        bm_cyl(bm_t, 0.012, 0.001, 0.046, 4, (ox, -0.19, 0.012 + oz), (math.radians(-90), 0, 0))
        create_mesh_obj(f"BoltTip_{i}", bm_t, m_tip)

        bm_f = bmesh.new()
        for f_ang in (0, 120, 240):
            bm_box(bm_f, (0.002, 0.048, 0.016), (ox, 0.135, 0.012 + oz), (0, math.radians(f_ang), 0))
        create_mesh_obj(f"BoltFletch_{i}", bm_f, m_fletch)

    # Leather straps binding the bundle
    bm_st = bmesh.new()
    bm_cyl(bm_st, 0.028, 0.028, 0.028, 16, (0, -0.05, 0.020), (math.radians(90), 0, 0))
    bm_cyl(bm_st, 0.028, 0.028, 0.028, 16, (0, 0.06, 0.020), (math.radians(90), 0, 0))
    obj_st = create_mesh_obj("BoltStraps", bm_st, m_leather)
    add_bevel_modifier(obj_st, 0.002, 1)
    export_glb("ammo_bolts.glb")


# 6. RPG WARHEAD
def build_ammo_rpg() -> None:
    reset_scene()
    m_olive = make_pbr_mat("RPGOlive", (0.22, 0.27, 0.17), 0.68, 0.48)
    m_steel = make_pbr_mat("RPGSteel", (0.28, 0.29, 0.30), 0.88, 0.36)
    m_yellow = make_pbr_mat("RPGHazard", (0.78, 0.58, 0.12), 0.25, 0.52)
    m_wood = make_pbr_mat("RPGCradle", (0.32, 0.22, 0.13), 0.0, 0.88)

    # Warhead body along Y
    bm_wh = bmesh.new()
    bm_cyl(bm_wh, 0.014, 0.048, 0.14, 18, (0, -0.14, 0.055), (math.radians(90), 0, 0))
    bm_cyl(bm_wh, 0.048, 0.026, 0.08, 18, (0, -0.03, 0.055), (math.radians(90), 0, 0))
    bm_cyl(bm_wh, 0.022, 0.022, 0.20, 14, (0, 0.11, 0.055), (math.radians(90), 0, 0))
    create_mesh_obj("RPGWarhead", bm_wh, m_olive)

    # Nose fuse & tail fins
    bm_st = bmesh.new()
    bm_cyl(bm_st, 0.012, 0.006, 0.045, 14, (0, -0.23, 0.055), (math.radians(90), 0, 0))
    for k in range(4):
        bm_box(bm_st, (0.003, 0.065, 0.036), (0, 0.185, 0.055), (0, math.radians(k * 45), 0))
    create_mesh_obj("RPGFuseFins", bm_st, m_steel)

    # Yellow hazard band
    bm_yb = bmesh.new()
    bm_cyl(bm_yb, 0.0495, 0.0495, 0.016, 18, (0, -0.075, 0.055), (math.radians(90), 0, 0))
    create_mesh_obj("RPGHazardRing", bm_yb, m_yellow)

    # Wooden cradle chock
    bm_cr = bmesh.new()
    bm_box(bm_cr, (0.12, 0.032, 0.028), (0, -0.06, 0.014))
    bm_box(bm_cr, (0.10, 0.032, 0.026), (0, 0.09, 0.013))
    obj_cr = create_mesh_obj("RPGCradle", bm_cr, m_wood)
    add_bevel_modifier(obj_cr, 0.002, 1)
    export_glb("ammo_rpg.glb")


# 7. FIELD MEDKIT + AUTO-INJECTOR + BANDAGE
def build_medkit_field() -> None:
    reset_scene()
    m_case = make_pbr_mat("MedCase", (0.24, 0.28, 0.22), 0.18, 0.62)
    m_red = make_pbr_mat("MedCross", (0.76, 0.10, 0.09), 0.08, 0.48)
    m_metal = make_pbr_mat("MedLatches", (0.52, 0.54, 0.56), 0.90, 0.35)
    m_gauze = make_pbr_mat("MedGauze", (0.82, 0.78, 0.70), 0.0, 0.90)
    m_inj = make_pbr_mat("MedInjector", (0.16, 0.18, 0.20), 0.75, 0.35)

    # Rugged beveled case
    bm_c = bmesh.new()
    bm_box(bm_c, (0.26, 0.19, 0.085), (0, 0, 0.0425))
    # Corner bumpers
    for sx in (-0.122, 0.122):
        for sy in (-0.087, 0.087):
            bm_box(bm_c, (0.026, 0.026, 0.090), (sx, sy, 0.045))
    # Carry handle
    bm_box(bm_c, (0.095, 0.016, 0.016), (0, -0.112, 0.045))
    bm_box(bm_c, (0.016, 0.024, 0.016), (-0.040, -0.100, 0.045))
    bm_box(bm_c, (0.016, 0.024, 0.016), (0.040, -0.100, 0.045))
    obj_c = create_mesh_obj("MedkitCase", bm_c, m_case)
    add_bevel_modifier(obj_c, 0.005, 2)

    # Latches
    bm_l = bmesh.new()
    bm_box(bm_l, (0.028, 0.014, 0.028), (-0.075, -0.096, 0.050))
    bm_box(bm_l, (0.028, 0.014, 0.028), (0.075, -0.096, 0.050))
    obj_l = create_mesh_obj("MedkitLatches", bm_l, m_metal)
    add_bevel_modifier(obj_l, 0.002, 1)

    # Embossed red cross on top
    bm_r = bmesh.new()
    bm_box(bm_r, (0.082, 0.024, 0.008), (-0.035, 0, 0.088))
    bm_box(bm_r, (0.024, 0.082, 0.008), (-0.035, 0, 0.088))
    obj_r = create_mesh_obj("MedkitCross", bm_r, m_red)
    add_bevel_modifier(obj_r, 0.0015, 1)

    # Rolled bandage & auto-injector strapped on right side
    bm_g = bmesh.new()
    bm_cyl(bm_g, 0.024, 0.024, 0.068, 16, (0.075, 0.03, 0.105), (math.radians(90), 0, math.radians(15)))
    create_mesh_obj("MedkitBandage", bm_g, m_gauze)

    bm_i = bmesh.new()
    bm_cyl(bm_i, 0.010, 0.010, 0.11, 12, (0.075, -0.04, 0.098), (0, math.radians(90), math.radians(-10)))
    create_mesh_obj("MedkitInjector", bm_i, m_inj)
    export_glb("medkit_field.glb")


# 8. SCRAP PARTS BUNDLE (GEAR + WRENCH + PLATE + SPRING + BOLTS)
def build_scrap_parts() -> None:
    reset_scene()
    m_rust = make_pbr_mat("ScrapRust", (0.34, 0.20, 0.13), 0.78, 0.68)
    m_steel = make_pbr_mat("ScrapSteel", (0.44, 0.46, 0.48), 0.90, 0.36)
    m_brass = make_pbr_mat("ScrapBrass", (0.64, 0.48, 0.20), 0.88, 0.38)

    # Rusted riveted steel base plate
    bm_p = bmesh.new()
    bm_box(bm_p, (0.24, 0.18, 0.016), (0, 0, 0.008))
    for sx in (-0.095, 0.095):
        for sy in (-0.065, 0.065):
            bm_cyl(bm_p, 0.008, 0.007, 0.008, 8, (sx, sy, 0.018))
    obj_p = create_mesh_obj("ScrapPlate", bm_p, m_rust)
    add_bevel_modifier(obj_p, 0.0025, 2)

    # Toothed spur gear on plate
    bm_g = bmesh.new()
    bm_cyl(bm_g, 0.056, 0.056, 0.020, 20, (-0.035, 0.015, 0.026))
    for t in range(12):
        ang = t * (TAU / 12.0) if hasattr(math, "TAU") else t * (2.0 * math.pi / 12.0)
        tx = -0.035 + math.cos(ang) * 0.062
        ty = 0.015 + math.sin(ang) * 0.062
        bm_box(bm_g, (0.016, 0.014, 0.018), (tx, ty, 0.026), (0, 0, ang))
    obj_g = create_mesh_obj("ScrapGear", bm_g, m_steel)
    add_bevel_modifier(obj_g, 0.0015, 1)

    # Small open-end wrench lying across gear
    bm_w = bmesh.new()
    bm_box(bm_w, (0.19, 0.022, 0.010), (0.02, -0.03, 0.041), (0, 0, math.radians(-22)))
    bm_cyl(bm_w, 0.022, 0.022, 0.011, 12, (-0.07, 0.006, 0.041))
    bm_cyl(bm_w, 0.020, 0.020, 0.011, 12, (0.11, -0.066, 0.041))
    obj_w = create_mesh_obj("ScrapWrench", bm_w, m_steel)
    add_bevel_modifier(obj_w, 0.0015, 1)

    # Brass valve & hex nuts
    bm_b = bmesh.new()
    bm_cyl(bm_b, 0.022, 0.022, 0.026, 6, (0.065, 0.045, 0.029))
    bm_cyl(bm_b, 0.012, 0.012, 0.012, 6, (0.075, -0.020, 0.022))
    bm_cyl(bm_b, 0.011, 0.011, 0.011, 6, (0.042, 0.010, 0.021))
    obj_b = create_mesh_obj("ScrapBrassNuts", bm_b, m_brass)
    add_bevel_modifier(obj_b, 0.001, 1)
    export_glb("scrap_parts.glb")


# 9. FIRST-PERSON REPAIR WRENCH (fp_wrench.glb)
# Oriented along -Y (which maps to -Z forward in Godot glTF) with grip centered near origin
def build_fp_wrench() -> None:
    reset_scene()
    m_forged = make_pbr_mat("WrenchForgedSteel", (0.48, 0.50, 0.53), 0.92, 0.34)
    m_grip = make_pbr_mat("WrenchGripTape", (0.14, 0.14, 0.13), 0.05, 0.86)
    m_grease = make_pbr_mat("WrenchGrease", (0.22, 0.18, 0.14), 0.65, 0.58)

    bm_s = bmesh.new()
    # Tapered forged handle spine along +Y/-Y (tip at -Y for Godot -Z forward)
    bm_box(bm_s, (0.024, 0.24, 0.010), (0, -0.02, 0))
    # Recessed I-beam side rails
    bm_box(bm_s, (0.028, 0.19, 0.003), (0, -0.02, 0.005))
    bm_box(bm_s, (0.028, 0.19, 0.003), (0, -0.02, -0.005))

    # Front open-end C-jaw (at y = -0.155)
    bm_box(bm_s, (0.052, 0.036, 0.014), (0, -0.148, 0))
    bm_box(bm_s, (0.016, 0.038, 0.014), (-0.018, -0.175, 0), (0, 0, math.radians(-12)))
    bm_box(bm_s, (0.016, 0.038, 0.014), (0.018, -0.175, 0), (0, 0, math.radians(12)))

    # Rear box ring head (at y = +0.115)
    bm_cyl(bm_s, 0.026, 0.026, 0.013, 14, (0, 0.115, 0))
    obj_s = create_mesh_obj("WrenchBody", bm_s, m_forged)
    add_bevel_modifier(obj_s, 0.0018, 2)

    # Dark grip wrap near handle base
    bm_g = bmesh.new()
    bm_box(bm_g, (0.030, 0.11, 0.016), (0, 0.03, 0))
    obj_g = create_mesh_obj("WrenchGrip", bm_g, m_grip)
    add_bevel_modifier(obj_g, 0.002, 1)

    # Grease/oil stain collar near jaws
    bm_gr = bmesh.new()
    bm_box(bm_gr, (0.028, 0.028, 0.015), (0, -0.115, 0))
    obj_gr = create_mesh_obj("WrenchGreaseBand", bm_gr, m_grease)
    add_bevel_modifier(obj_gr, 0.0015, 1)

    export_glb("fp_wrench.glb", ground_z=False)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    build_ammo_revolver()
    build_ammo_ak()
    build_ammo_sniper()
    build_ammo_shotgun()
    build_ammo_bolts()
    build_ammo_rpg()
    build_medkit_field()
    build_scrap_parts()
    build_fp_wrench()
    print("All 9 loot/wrench GLBs generated successfully!")


if __name__ == "__main__":
    main()
