# -*- coding: utf-8 -*-
"""
Modular Realistic Human Survivor Template Builder
=================================================
Builds `models/humans/human_survivor_template.glb` using the 23-bone `HumanRig`
and modular `Slot_*` architecture for both `CampNPC3D` (Trader, Mechanic,
Commander, Traveler) and `PlayerModel3D` (Courier).

Animations on `HumanRig`:
- `Idle` (72f loop, upright heroic stance)
- `Walk` (36f loop, confident human stride)
- `Run`  (20f loop, athletic sprint)
- `Wave` (48f loop, friendly right-arm wave for Traveler)
- `Kick` (16f one-shot, forceful right-leg front kick for Player)
"""

import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix, Euler

# ─── PATHS ────────────────────────────────────────────────────────────────────
PROJECT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана"
ZOMBIE_FBX  = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11\scratch\zombie1_unzip\source\zombie1.fbx"

NPC_TEX_DIR    = os.path.join(PROJECT_DIR, "assets", "textures", "npcs")
PROP_TEX_DIR   = os.path.join(PROJECT_DIR, "assets", "textures", "props")
ZOMBIE_TEX_DIR = os.path.join(PROJECT_DIR, "models", "zombies", "textures")
ACC_DIR        = os.path.join(PROJECT_DIR, "models", "zombies", "accessories")
WEAP_DIR       = os.path.join(PROJECT_DIR, "models", "weapons")

OUT_DIR        = os.path.join(PROJECT_DIR, "models", "humans")
os.makedirs(OUT_DIR, exist_ok=True)
OUT_GLB        = os.path.join(OUT_DIR, "human_survivor_template.glb")

# ─── 1. SCENE RESET & COLLECTIONS ─────────────────────────────────────────────
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.render.fps = 24

COLLECTIONS = {}
for cname in (
    "01_Rig",
    "02_HumanBody",
    "03_BaseClothing",
    "04_HeadFaceSlots",
    "05_TorsoBackSlots",
    "06_GearPropSlots",
):
    col = bpy.data.collections.new(cname)
    scene.collection.children.link(col)
    COLLECTIONS[cname] = col

def move_to_col(obj, col_name):
    target_col = COLLECTIONS[col_name]
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    target_col.objects.link(obj)

# ─── 2. PBR MATERIALS ─────────────────────────────────────────────────────────
def find_tex(filename):
    if not filename:
        return None
    for d in (NPC_TEX_DIR, PROP_TEX_DIR, ZOMBIE_TEX_DIR):
        p = os.path.join(d, filename)
        if os.path.exists(p):
            return p
    return None

def load_image_cached(filename, non_color=False):
    path = find_tex(filename)
    if not path:
        return None
    for img in bpy.data.images:
        if img.filepath == path:
            return img
    img = bpy.data.images.load(path)
    if non_color:
        img.colorspace_settings.name = 'Non-Color'
    return img

def make_pbr_mat(name, base_color=(0.5, 0.5, 0.5, 1.0), metallic=0.0, roughness=0.5,
                 albedo_tex=None, normal_tex=None, rough_tex=None,
                 emission_color=None, emission_strength=0.0, normal_strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    if albedo_tex:
        img = load_image_cached(albedo_tex, non_color=False)
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.location = (-280, 220)
            tex.image = img
            links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if rough_tex:
        img = load_image_cached(rough_tex, non_color=True)
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.location = (-280, -40)
            tex.image = img
            links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_tex:
        img = load_image_cached(normal_tex, non_color=True)
        if img:
            tex = nodes.new("ShaderNodeTexImage")
            tex.location = (-320, -320)
            tex.image = img
            nmap = nodes.new("ShaderNodeNormalMap")
            nmap.location = (-60, -320)
            nmap.inputs["Strength"].default_value = normal_strength
            links.new(tex.outputs["Color"], nmap.inputs["Color"])
            links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_color and emission_strength > 0:
        for k in ("Emission Color", "Emission"):
            if k in bsdf.inputs:
                bsdf.inputs[k].default_value = (*emission_color[:3], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat

MAT = {
    "Skin": make_pbr_mat(
        "Mat_HumanSkin", base_color=(0.78, 0.62, 0.50, 1.0), metallic=0.0, roughness=0.56,
        albedo_tex="human_skin.png", normal_tex="human_skin_normal.png", normal_strength=0.85
    ),
    "EyeSclera": make_pbr_mat(
        "Mat_EyeSclera", base_color=(0.90, 0.88, 0.85, 1.0), metallic=0.0, roughness=0.14
    ),
    "EyeIris": make_pbr_mat(
        "Mat_EyeIris", base_color=(0.14, 0.08, 0.04, 1.0), metallic=0.0, roughness=0.08
    ),
    "Beard": make_pbr_mat(
        "Mat_HairBeard", base_color=(0.12, 0.09, 0.07, 1.0), metallic=0.0, roughness=0.78,
        normal_tex="desert_rags_normal.png", normal_strength=0.8
    ),
    "Shirt": make_pbr_mat(
        "Mat_BaseShirt", base_color=(0.48, 0.43, 0.36, 1.0), metallic=0.0, roughness=0.88,
        albedo_tex="shemagh_weave.png", normal_tex="shemagh_weave_normal.png", normal_strength=0.9
    ),
    "Pants": make_pbr_mat(
        "Mat_CargoPants", base_color=(0.30, 0.27, 0.22, 1.0), metallic=0.0, roughness=0.86,
        albedo_tex="zombie_pants_albedo.png", normal_tex="desert_rags_normal.png",
        rough_tex="desert_rags_roughness.png", normal_strength=1.0
    ),
    "Leather": make_pbr_mat(
        "Mat_CombatLeather", base_color=(0.14, 0.09, 0.06, 1.0), metallic=0.05, roughness=0.48,
        albedo_tex="leather_apron.png", normal_tex="leather_apron_normal.png", normal_strength=1.0
    ),
    "Duster": make_pbr_mat(
        "Mat_DusterCanvas", base_color=(0.42, 0.31, 0.21, 1.0), metallic=0.0, roughness=0.84,
        albedo_tex="duster_canvas.png", normal_tex="duster_canvas_normal.png", normal_strength=1.1
    ),
    "Kevlar": make_pbr_mat(
        "Mat_TacticalKevlar", base_color=(0.18, 0.21, 0.17, 1.0), metallic=0.05, roughness=0.68,
        albedo_tex="tactical_kevlar.png", normal_tex="tactical_kevlar_normal.png", normal_strength=1.1
    ),
    "Poncho": make_pbr_mat(
        "Mat_NomadPoncho", base_color=(0.62, 0.30, 0.18, 1.0), metallic=0.0, roughness=0.88,
        albedo_tex="nomad_cloak.png", normal_tex="nomad_cloak_normal.png", normal_strength=1.1
    ),
    "Shemagh": make_pbr_mat(
        "Mat_ShemaghWeave", base_color=(0.76, 0.68, 0.54, 1.0), metallic=0.0, roughness=0.86,
        albedo_tex="shemagh_weave.png", normal_tex="shemagh_weave_normal.png", normal_strength=1.0
    ),
    "Beret": make_pbr_mat(
        "Mat_CommanderBeret", base_color=(0.42, 0.08, 0.08, 1.0), metallic=0.0, roughness=0.82,
        normal_tex="desert_rags_normal.png", normal_strength=0.7
    ),
    "Steel": make_pbr_mat(
        "Mat_Steel", base_color=(0.56, 0.58, 0.62, 1.0), metallic=0.88, roughness=0.34,
        albedo_tex="cyber_steel.png", normal_tex="cyber_armor_normal.png",
        rough_tex="cyber_armor_roughness.png", normal_strength=1.0
    ),
    "GunMetal": make_pbr_mat(
        "Mat_GunMetal", base_color=(0.18, 0.19, 0.21, 1.0), metallic=0.90, roughness=0.32,
        albedo_tex="cyber_gunmetal.png", normal_tex="cyber_armor_normal.png",
        rough_tex="cyber_armor_roughness.png", normal_strength=0.9
    ),
    "Brass": make_pbr_mat(
        "Mat_BrassProsthetic", base_color=(0.78, 0.56, 0.24, 1.0), metallic=0.92, roughness=0.26,
        normal_tex="cyber_armor_normal.png", normal_strength=0.9
    ),
    "Wood": make_pbr_mat(
        "Mat_WalnutWood", base_color=(0.32, 0.18, 0.09, 1.0), metallic=0.0, roughness=0.64,
        albedo_tex="walnut_wood.png", normal_tex="walnut_wood_normal.png", normal_strength=1.0
    ),
    "Rubber": make_pbr_mat(
        "Mat_BootRubber", base_color=(0.06, 0.06, 0.07, 1.0), metallic=0.1, roughness=0.74,
        normal_tex="cyber_armor_normal.png", normal_strength=0.8
    ),
    "Glass": make_pbr_mat(
        "Mat_WeldingGlass", base_color=(0.08, 0.18, 0.14, 1.0), metallic=0.25, roughness=0.08
    ),
    "LanternGlow": make_pbr_mat(
        "Mat_LanternGlow", base_color=(1.0, 0.78, 0.35, 1.0), metallic=0.0, roughness=0.15,
        emission_color=(1.0, 0.72, 0.28), emission_strength=12.0
    ),
}

def assign_mat(obj, mat_key):
    mat = MAT[mat_key]
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    return obj

def smooth_shade(obj):
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj

# ─── 3. IMPORT HUMANOID BASE, SMOOTH ZOMBIE DEFORMATION, BUILD `HumanRig` ────
print("Importing humanoid base mesh...")
bpy.ops.import_scene.fbx(filepath=ZOMBIE_FBX)

orig_arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
orig_body = next(o for o in bpy.data.objects if o.type == 'MESH')
for o in list(bpy.data.objects):
    if o not in (orig_arm, orig_body):
        bpy.data.objects.remove(o, do_unlink=True)

orig_arm.animation_data_clear()
for pb in orig_arm.pose.bones:
    pb.matrix_basis.identity()
    for c in list(pb.constraints):
        pb.constraints.remove(c)

orig_arm.location = Vector((0.0, 0.118, 0.017))
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
orig_arm.select_set(True)
orig_body.select_set(True)
bpy.context.view_layer.objects.active = orig_arm
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

def rotate_pose_bone_world(arm_obj, bone_name, euler_xyz):
    pb = arm_obj.pose.bones[bone_name]
    R_world = Euler(euler_xyz, 'XYZ').to_matrix().to_3x3()
    R_bone = (arm_obj.matrix_world @ pb.bone.matrix_local).to_3x3()
    pb.matrix_basis = (R_bone.inverted() @ R_world @ R_bone).to_4x4()

# Natural relaxed human A-pose
rotate_pose_bone_world(orig_arm, "L_arm", (0.02, math.radians(30), math.radians(-4)))
rotate_pose_bone_world(orig_arm, "R_arm", (0.02, math.radians(-30), math.radians(4)))
rotate_pose_bone_world(orig_arm, "L_elbow", (math.radians(10), 0, math.radians(-6)))
rotate_pose_bone_world(orig_arm, "R_elbow", (math.radians(10), 0, math.radians(6)))
bpy.context.view_layer.update()

JOINT_POS = {}
for pb in orig_arm.pose.bones:
    JOINT_POS[pb.name] = (orig_arm.matrix_world @ pb.head).copy()
    JOINT_POS[pb.name + "_tail"] = (orig_arm.matrix_world @ pb.tail).copy()

bpy.ops.object.select_all(action='DESELECT')
orig_body.select_set(True)
bpy.context.view_layer.objects.active = orig_body
for mod in list(orig_body.modifiers):
    if mod.type == 'ARMATURE':
        bpy.ops.object.modifier_apply(modifier=mod.name)

bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.data.objects.remove(orig_arm, do_unlink=True)
for old_act in list(bpy.data.actions):
    bpy.data.actions.remove(old_act, do_unlink=True)

TARGET_UV_NAME = orig_body.data.uv_layers[0].name if orig_body.data.uv_layers else "UVMap"

# Smooth zombie facial deformation into realistic weathered human features
head_vg = orig_body.vertex_groups.new(name="_HeadSmoothMask")
head_verts = [v.index for v in orig_body.data.vertices if v.co.z >= 1.56]
if head_verts:
    head_vg.add(head_verts, 1.0, 'REPLACE')

lap = orig_body.modifiers.new("HumanFaceLaplacian", 'LAPLACIANSMOOTH')
lap.lambda_factor = 0.35
lap.iterations = 4
lap.vertex_group = "_HeadSmoothMask"
bpy.ops.object.modifier_apply(modifier=lap.name)

sm = orig_body.modifiers.new("HumanFaceSmooth", 'SMOOTH')
sm.factor = 0.45
sm.iterations = 4
sm.vertex_group = "_HeadSmoothMask"
bpy.ops.object.modifier_apply(modifier=sm.name)
if "_HeadSmoothMask" in orig_body.vertex_groups:
    orig_body.vertex_groups.remove(orig_body.vertex_groups["_HeadSmoothMask"])

# Build 23-bone `HumanRig`
arm_data = bpy.data.armatures.new("HumanRigData")
rig = bpy.data.objects.new("HumanRig", arm_data)
COLLECTIONS["01_Rig"].objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
eb = arm_data.edit_bones

def add_eb(name, head, tail, parent_name=None, connect=False):
    b = eb.new(name)
    b.head = Vector(head)
    b.tail = Vector(tail)
    if (b.tail - b.head).length < 0.01:
        b.tail = b.head + Vector((0, 0, 0.05))
    b.roll = 0.0
    if parent_name and parent_name in eb:
        b.parent = eb[parent_name]
        b.use_connect = connect
    return b

add_eb("Root",       (0.0, 0.0, 0.0),          (0.0, 0.0, 0.22), None, False)
add_eb("Hips",       JOINT_POS["hips"],        JOINT_POS["spine"], "Root", False)
add_eb("Spine",      JOINT_POS["spine"],       JOINT_POS["chest"], "Hips", True)
add_eb("Chest",      JOINT_POS["chest"],       JOINT_POS["neck"],  "Spine", True)
add_eb("Neck",       JOINT_POS["neck"],        JOINT_POS["head"],  "Chest", True)
add_eb("Head",       JOINT_POS["head"],        JOINT_POS["head"] + Vector((0, 0, 0.21)), "Neck", True)
add_eb("Jaw",        JOINT_POS["jaw"],         JOINT_POS["lip"],   "Head", False)

add_eb("Clavicle.L", JOINT_POS["L_shoulder"],  JOINT_POS["L_arm"],   "Chest", False)
add_eb("UpperArm.L", JOINT_POS["L_arm"],       JOINT_POS["L_elbow"], "Clavicle.L", True)
add_eb("Forearm.L",  JOINT_POS["L_elbow"],     JOINT_POS["L_wrist"], "UpperArm.L", True)
add_eb("Hand.L",     JOINT_POS["L_wrist"],     JOINT_POS["L_wrist"] + (JOINT_POS["L_wrist"] - JOINT_POS["L_elbow"]).normalized() * 0.14, "Forearm.L", True)

add_eb("Clavicle.R", JOINT_POS["R_shoulder"],  JOINT_POS["R_arm"],   "Chest", False)
add_eb("UpperArm.R", JOINT_POS["R_arm"],       JOINT_POS["R_elbow"], "Clavicle.R", True)
add_eb("Forearm.R",  JOINT_POS["R_elbow"],     JOINT_POS["R_wrist"], "UpperArm.R", True)
add_eb("Hand.R",     JOINT_POS["R_wrist"],     JOINT_POS["R_wrist"] + (JOINT_POS["R_wrist"] - JOINT_POS["R_elbow"]).normalized() * 0.14, "Forearm.R", True)

add_eb("Thigh.L",    JOINT_POS["L_leg"],       JOINT_POS["L_knee"],  "Hips", False)
add_eb("Shin.L",     JOINT_POS["L_knee"],      JOINT_POS["L_ankle"], "Thigh.L", True)
add_eb("Foot.L",     JOINT_POS["L_ankle"],     JOINT_POS["L_foot"],  "Shin.L", True)
add_eb("Toes.L",     JOINT_POS["L_foot"],      JOINT_POS["L_toes"],  "Foot.L", True)

add_eb("Thigh.R",    JOINT_POS["R_leg"],       JOINT_POS["R_knee"],  "Hips", False)
add_eb("Shin.R",     JOINT_POS["R_knee"],      JOINT_POS["R_ankle"], "Thigh.R", True)
add_eb("Foot.R",     JOINT_POS["R_ankle"],     JOINT_POS["R_foot"],  "Shin.R", True)
add_eb("Toes.R",     JOINT_POS["R_foot"],      JOINT_POS["R_toes"],  "Foot.R", True)

bpy.ops.object.mode_set(mode='OBJECT')

VG_MAP = {
    "hips": "Hips", "spine": "Spine", "chest": "Chest", "neck": "Neck", "head": "Head",
    "jaw": "Jaw", "lip": "Jaw", "L_eye": "Head", "R_eye": "Head",
    "L_shoulder": "Clavicle.L", "L_arm": "UpperArm.L", "L_elbow": "Forearm.L", "L_wrist": "Hand.L",
    "R_shoulder": "Clavicle.R", "R_arm": "UpperArm.R", "R_elbow": "Forearm.R", "R_wrist": "Hand.R",
    "L_leg": "Thigh.L", "L_knee": "Shin.L", "L_ankle": "Foot.L", "L_foot": "Foot.L", "L_toes": "Toes.L",
    "R_leg": "Thigh.R", "R_knee": "Shin.R", "R_ankle": "Foot.R", "R_foot": "Foot.R", "R_toes": "Toes.R",
}
for k in list(orig_body.vertex_groups.keys()):
    if k not in VG_MAP:
        if k.startswith("L_"):
            VG_MAP[k] = "Hand.L"
        elif k.startswith("R_"):
            VG_MAP[k] = "Hand.R"

def remap_mesh_vgroups_to_rig(mesh_obj):
    n_verts = len(mesh_obj.data.vertices)
    target_weights = {b.name: [0.0] * n_verts for b in rig.data.bones}
    idx_to_target = {}
    for vg in mesh_obj.vertex_groups:
        t_name = VG_MAP.get(vg.name, vg.name if vg.name in target_weights else None)
        if t_name:
            idx_to_target[vg.index] = t_name
    for v in mesh_obj.data.vertices:
        for g in v.groups:
            t_name = idx_to_target.get(g.group)
            if t_name:
                target_weights[t_name][v.index] += g.weight
    mesh_obj.vertex_groups.clear()
    for b_name, w_list in target_weights.items():
        vg = mesh_obj.vertex_groups.new(name=b_name)
        for vi, w in enumerate(w_list):
            if w > 0.0005:
                vg.add([vi], min(w, 1.0), 'REPLACE')

remap_mesh_vgroups_to_rig(orig_body)
assign_mat(orig_body, "Skin")
smooth_shade(orig_body)

def bind_to_rig(obj, col_name):
    obj.parent = rig
    has_arm = any(m.type == 'ARMATURE' for m in obj.modifiers)
    if not has_arm:
        m = obj.modifiers.new("Armature", 'ARMATURE')
        m.object = rig
    move_to_col(obj, col_name)
    return obj

def box_project_uv(obj, scale=2.6):
    bpy.context.view_layer.update()
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    mesh.uv_layers.new(name=TARGET_UV_NAME)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    mw = obj.matrix_world
    rot_mw = mw.to_3x3()
    for f in bm.faces:
        n = (rot_mw @ f.normal).normalized()
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = mw @ loop.vert.co
            if ax >= ay and ax >= az:
                u, v = co.y * scale + 0.5, co.z * scale - 0.2
            elif ay >= ax and ay >= az:
                u, v = co.x * scale + 0.5, co.z * scale - 0.2
            else:
                u, v = co.x * scale + 0.5, co.y * scale + 0.5
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()

# ─── 4. BASE CLOTHING SHELLS (`03_BaseClothing`) ──────────────────────────────
def extract_conforming_shell(src_obj, name, face_filter_fn, offset=0.0045, thickness=0.004,
                             mat_key="Shirt", col_name="03_BaseClothing", reproject_uv=False, ripple_amp=0.0008):
    bpy.ops.object.select_all(action='DESELECT')
    src_obj.select_set(True)
    bpy.context.view_layer.objects.active = src_obj
    bpy.ops.object.duplicate()
    shell = bpy.context.active_object
    shell.name = name

    bm = bmesh.new()
    bm.from_mesh(shell.data)
    bm.faces.ensure_lookup_table()
    to_del = [f for f in bm.faces if not face_filter_fn(f.calc_center_median(), f.normal)]
    bmesh.ops.delete(bm, geom=to_del, context='FACES')

    for v in bm.verts:
        co = v.co
        ripple = ripple_amp * math.sin(co.x * 24.0 + co.z * 16.0) * math.cos(co.y * 20.0)
        v.co += v.normal * (offset + ripple)

    bm.to_mesh(shell.data)
    bm.free()
    shell.data.update()

    if thickness > 0:
        sol = shell.modifiers.new("Solidify", 'SOLIDIFY')
        sol.thickness = thickness
        sol.offset = 1.0
        bpy.context.view_layer.objects.active = shell
        bpy.ops.object.modifier_apply(modifier=sol.name)

    if reproject_uv:
        box_project_uv(shell, scale=2.6)
    assign_mat(shell, mat_key)
    smooth_shade(shell)
    return bind_to_rig(shell, col_name)

# Clean base desert shirt (torso + upper sleeves)
extract_conforming_shell(
    orig_body, "Slot_Cloth_BaseShirt",
    lambda c, n: (1.03 <= c.z <= 1.56 and abs(c.x) <= 0.34),
    offset=0.0038, thickness=0.0035, mat_key="Shirt", col_name="03_BaseClothing", reproject_uv=True
)

# Clean full-length cargo pants
extract_conforming_shell(
    orig_body, "Slot_Cloth_CargoPants",
    lambda c, n: (0.20 <= c.z <= 1.05 and abs(c.x) <= 0.24),
    offset=0.0055, thickness=0.0045, mat_key="Pants", col_name="03_BaseClothing", reproject_uv=True
)

# Combat boots
boot_l = extract_conforming_shell(
    orig_body, "Slot_Boot_L",
    lambda c, n: (c.x > 0.04 and c.z < 0.26),
    offset=0.006, thickness=0.005, mat_key="Leather", col_name="03_BaseClothing", reproject_uv=True, ripple_amp=0.0
)
boot_r = extract_conforming_shell(
    orig_body, "Slot_Boot_R",
    lambda c, n: (c.x < -0.04 and c.z < 0.26),
    offset=0.006, thickness=0.005, mat_key="Leather", col_name="03_BaseClothing", reproject_uv=True, ripple_amp=0.0
)

# ─── 5. SPLIT HUMAN BODY ZONES (`02_HumanBody`) ───────────────────────────────
vg_name_to_idx = {vg.name: vg.index for vg in orig_body.vertex_groups}

def get_vert_group_sum(v, bone_names):
    total = 0.0
    for bname in bone_names:
        gi = vg_name_to_idx.get(bname, -1)
        if gi >= 0:
            for g in v.groups:
                if g.group == gi:
                    total += g.weight
    return total

VERT_ZONE = {}
for v in orig_body.data.vertices:
    co = v.co
    if get_vert_group_sum(v, ("Head", "Neck", "Jaw")) > 0.45 or co.z > 1.56:
        VERT_ZONE[v.index] = "Body_Head"
    elif get_vert_group_sum(v, ("UpperArm.L", "Forearm.L", "Hand.L")) > 0.35 or (co.x > 0.21 and co.z < 1.52 and co.z > 0.85):
        VERT_ZONE[v.index] = "Body_Arm_L"
    elif get_vert_group_sum(v, ("UpperArm.R", "Forearm.R", "Hand.R")) > 0.35 or (co.x < -0.21 and co.z < 1.52 and co.z > 0.85):
        VERT_ZONE[v.index] = "Body_Arm_R"
    elif get_vert_group_sum(v, ("Shin.L", "Foot.L", "Toes.L")) > 0.25 or (co.x > 0.02 and co.z < 0.64):
        VERT_ZONE[v.index] = "Body_Leg_L"
    elif get_vert_group_sum(v, ("Shin.R", "Foot.R", "Toes.R")) > 0.25 or (co.x < -0.02 and co.z < 0.64):
        VERT_ZONE[v.index] = "Body_Leg_R"
    else:
        VERT_ZONE[v.index] = "Body_Torso"

def classify_body_face_verts(bm_face):
    counts = {}
    for v in bm_face.verts:
        z = VERT_ZONE.get(v.index, "Body_Torso")
        counts[z] = counts.get(z, 0) + 1
    return max(counts.items(), key=lambda kv: kv[1])[0]

BODY_ZONES = {}
for zname in ("Body_Head", "Body_Torso", "Body_Arm_L", "Body_Arm_R", "Body_Leg_L", "Body_Leg_R"):
    bpy.ops.object.select_all(action='DESELECT')
    orig_body.select_set(True)
    bpy.context.view_layer.objects.active = orig_body
    bpy.ops.object.duplicate()
    zobj = bpy.context.active_object
    zobj.name = zname
    bm = bmesh.new()
    bm.from_mesh(zobj.data)
    bm.faces.ensure_lookup_table()
    to_del = [f for f in bm.faces if classify_body_face_verts(f) != zname]
    bmesh.ops.delete(bm, geom=to_del, context='FACES')
    bm.to_mesh(zobj.data)
    bm.free()
    zobj.data.update()
    BODY_ZONES[zname] = bind_to_rig(zobj, "02_HumanBody")

# Realistic human eyes (sclera + dark iris) joined into `Body_Head`
L_EYE = JOINT_POS["L_eye"]
R_EYE = JOINT_POS["R_eye"]
for eye_pos, ename in ((L_EYE, "Eye_L"), (R_EYE, "Eye_R")):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.0124, location=eye_pos + Vector((0, -0.004, 0)))
    eo = bpy.context.active_object
    eo.name = ename + "_Sclera"
    assign_mat(eo, "EyeSclera")
    smooth_shade(eo)
    eo.vertex_groups.new(name="Head").add(list(range(len(eo.data.vertices))), 1.0, 'REPLACE')

    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.0068, location=eye_pos + Vector((0, -0.011, 0)))
    iris = bpy.context.active_object
    iris.name = ename + "_Iris"
    assign_mat(iris, "EyeIris")
    smooth_shade(iris)
    iris.vertex_groups.new(name="Head").add(list(range(len(iris.data.vertices))), 1.0, 'REPLACE')

    bpy.ops.object.select_all(action='DESELECT')
    BODY_ZONES["Body_Head"].select_set(True)
    eo.select_set(True)
    iris.select_set(True)
    bpy.context.view_layer.objects.active = BODY_ZONES["Body_Head"]
    bpy.ops.object.join()

bpy.data.objects.remove(orig_body, do_unlink=True)

# ─── 6. GEOMETRY HELPERS ─────────────────────────────────────────────────────
def make_cyl_part(name, p1, p2, r1, r2=None, verts=16, mat_key="Steel", bone_name="Chest"):
    if r2 is None:
        r2 = r1
    p1 = Vector(p1)
    p2 = Vector(p2)
    vec = p2 - p1
    length = max(vec.length, 0.001)
    mid = (p1 + p2) * 0.5
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=length, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_mode = 'QUATERNION'
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(vec.normalized())
    obj.rotation_mode = 'XYZ'
    box_project_uv(obj, scale=2.6)
    assign_mat(obj, mat_key)
    smooth_shade(obj)
    obj.vertex_groups.new(name=bone_name).add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    return obj

def make_box_part(name, center, scale_xyz, rot_deg=(0, 0, 0), mat_key="Leather", bone_name="Chest"):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale_xyz
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    bpy.ops.object.transform_apply(scale=True)
    box_project_uv(obj, scale=2.6)
    assign_mat(obj, mat_key)
    smooth_shade(obj)
    obj.vertex_groups.new(name=bone_name).add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    return obj

def make_sphere_part(name, center, scale_xyz, mat_key="Leather", bone_name="Head", segs=18, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=center)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale_xyz
    bpy.ops.object.transform_apply(scale=True)
    box_project_uv(obj, scale=2.6)
    assign_mat(obj, mat_key)
    smooth_shade(obj)
    obj.vertex_groups.new(name=bone_name).add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    return obj

def join_slot_parts(slot_name, parts, col_name, base_obj=None):
    bpy.ops.object.select_all(action='DESELECT')
    all_p = ([base_obj] if base_obj else []) + parts
    for p in all_p:
        p.select_set(True)
    bpy.context.view_layer.objects.active = all_p[0]
    if len(all_p) > 1:
        bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = slot_name
    return bind_to_rig(joined, col_name)

def import_glb_mesh(glb_path, name, location, rot_deg, scale_xyz, mat_key=None, bone_name="Chest"):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new_objs if o.type == 'MESH']
    for o in new_objs:
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)
    if not meshes:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
    obj.location = Vector(location)
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.scale = Vector(scale_xyz)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if mat_key:
        assign_mat(obj, mat_key)
    smooth_shade(obj)
    obj.vertex_groups.clear()
    obj.vertex_groups.new(name=bone_name).add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    return obj

# Add rubber soles to boots
for side_s, tag, b_obj in ((1.0, "L", boot_l), (-1.0, "R", boot_r)):
    foot_p = JOINT_POS[f"{tag}_foot"]
    toe_p  = JOINT_POS[f"{tag}_toes"]
    sole = make_box_part(
        f"BootSole_{tag}",
        foot_p.lerp(toe_p, 0.42) + Vector((0, 0.022, -0.014)),
        (0.095, 0.25, 0.028),
        (0, 0, side_s * 6),
        "Rubber", f"Foot.{tag}"
    )
    join_slot_parts(f"Slot_Boot_{tag}", [sole], "03_BaseClothing", base_obj=b_obj)

# ─── 7. HEAD & FACE SLOTS (`04_HeadFaceSlots`) ───────────────────────────────
HEAD_C = JOINT_POS["head"] + Vector((0.0, -0.015, 0.105))

# 7.1 `Slot_Hat_Cowboy` (Wide-brim desert courier/traveler hat)
brim = make_cyl_part("HatBrim", HEAD_C + Vector((0, 0, 0.030)), HEAD_C + Vector((0, 0, 0.038)), 0.225, 0.215, 28, "Leather", "Head")
crown = make_cyl_part("HatCrown", HEAD_C + Vector((0, 0, 0.035)), HEAD_C + Vector((0, 0, 0.135)), 0.102, 0.084, 24, "Leather", "Head")
band = make_cyl_part("HatBand", HEAD_C + Vector((0, 0, 0.038)), HEAD_C + Vector((0, 0, 0.058)), 0.105, 0.102, 24, "Brass", "Head")
join_slot_parts("Slot_Hat_Cowboy", [brim, crown, band], "04_HeadFaceSlots")

# 7.2 `Slot_Head_Shemagh` (Desert keffiyeh headwrap + draped neck tail)
sh_top = make_sphere_part("ShemaghTop", HEAD_C + Vector((0, 0.008, 0.015)), (0.112, 0.125, 0.115), "Shemagh", "Head")
sh_cord = make_cyl_part("ShemaghAgal", HEAD_C + Vector((0, 0.005, 0.068)), HEAD_C + Vector((0, 0.005, 0.082)), 0.108, 0.106, 24, "Leather", "Head")
sh_tail = make_box_part("ShemaghDrape", JOINT_POS["neck"] + Vector((0, 0.065, -0.02)), (0.19, 0.05, 0.22), (12, 0, 0), "Shemagh", "Neck")
join_slot_parts("Slot_Head_Shemagh", [sh_top, sh_cord, sh_tail], "04_HeadFaceSlots")

# 7.3 `Slot_Head_Beret` (Commander beret + brass insignia)
beret_cap = make_sphere_part("BeretCap", HEAD_C + Vector((-0.022, 0.005, 0.055)), (0.115, 0.120, 0.058), "Beret", "Head")
beret_band = make_cyl_part("BeretBand", HEAD_C + Vector((0, 0.005, 0.028)), HEAD_C + Vector((0, 0.005, 0.044)), 0.100, 0.100, 24, "Leather", "Head")
beret_badge = make_cyl_part("BeretBadge", HEAD_C + Vector((-0.035, -0.095, 0.048)), HEAD_C + Vector((-0.038, -0.106, 0.048)), 0.014, 0.012, 12, "Brass", "Head")
join_slot_parts("Slot_Head_Beret", [beret_cap, beret_band, beret_badge], "04_HeadFaceSlots")

# 7.4 `Slot_Head_WeldingMask` (Industrial welding goggles / visor flipped on brow)
wm_strap = make_cyl_part("WeldStrap", HEAD_C + Vector((0, 0.01, 0.01)), HEAD_C + Vector((0, 0.01, 0.035)), 0.102, 0.102, 22, "Rubber", "Head")
wm_visor = make_box_part("WeldVisor", HEAD_C + Vector((0, -0.102, 0.035)), (0.155, 0.045, 0.068), (-18, 0, 0), "GunMetal", "Head")
wm_lens_l = make_cyl_part("WeldLensL", HEAD_C + Vector((0.034, -0.115, 0.038)), HEAD_C + Vector((0.034, -0.130, 0.042)), 0.022, 0.020, 16, "Glass", "Head")
wm_lens_r = make_cyl_part("WeldLensR", HEAD_C + Vector((-0.034, -0.115, 0.038)), HEAD_C + Vector((-0.034, -0.130, 0.042)), 0.022, 0.020, 16, "Glass", "Head")
join_slot_parts("Slot_Head_WeldingMask", [wm_strap, wm_visor, wm_lens_l, wm_lens_r], "04_HeadFaceSlots")

# 7.5 `Slot_Face_Bandana` (Lower-face dust bandana)
bd_mask = make_sphere_part("BandanaMask", JOINT_POS["jaw"] + Vector((0, -0.022, 0.012)), (0.088, 0.088, 0.068), "Shemagh", "Head")
bd_neck = make_cyl_part("BandanaNeck", JOINT_POS["neck"] + Vector((0, -0.008, -0.01)), JOINT_POS["neck"] + Vector((0, -0.008, 0.065)), 0.078, 0.084, 18, "Shemagh", "Neck")
join_slot_parts("Slot_Face_Bandana", [bd_mask, bd_neck], "04_HeadFaceSlots")

# 7.6 `Slot_Face_Beard` (Sculpted desert beard & mustache)
brd_chin = make_sphere_part("BeardChin", JOINT_POS["jaw"] + Vector((0, -0.032, -0.022)), (0.068, 0.065, 0.064), "Beard", "Jaw")
brd_stache = make_box_part("BeardMustache", JOINT_POS["lip"] + Vector((0, -0.018, 0.010)), (0.065, 0.026, 0.018), (0, 0, 0), "Beard", "Head")
join_slot_parts("Slot_Face_Beard", [brd_chin, brd_stache], "04_HeadFaceSlots")

# ─── 8. TORSO & BACK SLOTS (`05_TorsoBackSlots`) ──────────────────────────────
# 8.1 `Slot_Torso_DusterCoat` (Long desert duster coat; lower coat tails weighted to Hips for FP visibility!)
duster = extract_conforming_shell(
    BODY_ZONES["Body_Torso"], "Slot_Torso_DusterCoat_Shell",
    lambda c, n: (0.76 <= c.z <= 1.56 and abs(c.x) <= 0.25 and not (c.y < -0.05 and abs(c.x) < 0.045 and c.z < 1.38)),
    offset=0.011, thickness=0.0055, mat_key="Duster", col_name="05_TorsoBackSlots", reproject_uv=True
)
# Add coat tail skirt flared below hips weighted to Hips
coat_tail_l = make_box_part("CoatTailL", (0.11, 0.02, 0.72), (0.17, 0.24, 0.42), (4, 0, -4), "Duster", "Hips")
coat_tail_r = make_box_part("CoatTailR", (-0.11, 0.02, 0.72), (0.17, 0.24, 0.42), (4, 0, 4), "Duster", "Hips")
coat_collar = make_cyl_part("CoatCollar", (0, 0.01, 1.53), (0, 0.01, 1.60), 0.095, 0.105, 18, "Duster", "Chest")
join_slot_parts("Slot_Torso_DusterCoat", [coat_tail_l, coat_tail_r, coat_collar], "05_TorsoBackSlots", base_obj=duster)

# 8.2 `Slot_Torso_TacticalVest` (Kevlar plate carrier + mag pouches)
vest_shell = extract_conforming_shell(
    BODY_ZONES["Body_Torso"], "Slot_Torso_TacticalVest_Shell",
    lambda c, n: (1.14 <= c.z <= 1.54 and abs(c.x) <= 0.21),
    offset=0.012, thickness=0.008, mat_key="Kevlar", col_name="05_TorsoBackSlots", reproject_uv=True, ripple_amp=0.0
)
vest_parts = [
    make_box_part("VestPouchL", (0.075, -0.135, 1.22), (0.065, 0.042, 0.095), (0, 0, 0), "Kevlar", "Chest"),
    make_box_part("VestPouchR", (-0.075, -0.135, 1.22), (0.065, 0.042, 0.095), (0, 0, 0), "Kevlar", "Chest"),
    make_box_part("VestPlateF", (0.0, -0.125, 1.38), (0.18, 0.035, 0.20), (0, 0, 0), "Kevlar", "Chest"),
]
join_slot_parts("Slot_Torso_TacticalVest", vest_parts, "05_TorsoBackSlots", base_obj=vest_shell)

# 8.3 `Slot_Torso_LeatherApron` (Heavy mechanic blacksmith leather apron)
apron_shell = extract_conforming_shell(
    BODY_ZONES["Body_Torso"], "Slot_Torso_LeatherApron_Shell",
    lambda c, n: (0.85 <= c.z <= 1.50 and c.y < 0.03 and abs(c.x) <= 0.19),
    offset=0.010, thickness=0.006, mat_key="Leather", col_name="05_TorsoBackSlots", reproject_uv=True, ripple_amp=0.0005
)
apron_pocket = make_box_part("ApronPocket", (0.0, -0.140, 1.12), (0.16, 0.032, 0.11), (0, 0, 0), "Leather", "Spine")
join_slot_parts("Slot_Torso_LeatherApron", [apron_pocket], "05_TorsoBackSlots", base_obj=apron_shell)

# 8.4 `Slot_Torso_NomadPoncho` (Terracotta woven desert poncho)
poncho_shell = extract_conforming_shell(
    BODY_ZONES["Body_Torso"], "Slot_Torso_NomadPoncho_Shell",
    lambda c, n: (1.06 <= c.z <= 1.57 and abs(c.x) <= 0.28),
    offset=0.014, thickness=0.006, mat_key="Poncho", col_name="05_TorsoBackSlots", reproject_uv=True, ripple_amp=0.0018
)
poncho_hem_f = make_box_part("PonchoHemF", (0.0, -0.105, 1.02), (0.34, 0.05, 0.24), (-12, 0, 0), "Poncho", "Spine")
poncho_hem_b = make_box_part("PonchoHemB", (0.0, 0.115, 1.02), (0.34, 0.05, 0.24), (12, 0, 0), "Poncho", "Spine")
join_slot_parts("Slot_Torso_NomadPoncho", [poncho_hem_f, poncho_hem_b], "05_TorsoBackSlots", base_obj=poncho_shell)

# 8.5 `Slot_Back_Rucksack` (Reuse `Backpack.glb` + rolled bedroll)
ruck_parts = []
bp_path = os.path.join(ACC_DIR, "Backpack.glb")
if os.path.exists(bp_path):
    bp_obj = import_glb_mesh(bp_path, "RucksackMain", (0.0, 0.18, 1.32), (0, 0, 180), (0.28, 0.28, 0.28), "Leather", "Chest")
    if bp_obj:
        ruck_parts.append(bp_obj)
if not ruck_parts:
    ruck_parts.append(make_box_part("RucksackFallback", (0.0, 0.18, 1.32), (0.28, 0.16, 0.36), (0, 0, 0), "Leather", "Chest"))
ruck_parts.append(make_cyl_part("Bedroll", (-0.15, 0.19, 1.50), (0.15, 0.19, 1.50), 0.055, 0.055, 16, "Poncho", "Chest"))
join_slot_parts("Slot_Back_Rucksack", ruck_parts, "05_TorsoBackSlots")

# 8.6 `Slot_Back_Rifle` (Reuse `SniperRifle.glb` or `AssaultRifle.glb` slung across back)
rifle_parts = []
rifle_path = os.path.join(WEAP_DIR, "SniperRifle.glb")
if os.path.exists(rifle_path):
    r_obj = import_glb_mesh(rifle_path, "BackRifleMesh", (0.02, 0.155, 1.36), (0, 52, 90), (0.42, 0.42, 0.42), "GunMetal", "Chest")
    if r_obj:
        rifle_parts.append(r_obj)
if not rifle_parts:
    rifle_parts.append(make_cyl_part("RifleBarrelFB", (-0.18, 0.16, 1.12), (0.22, 0.16, 1.62), 0.018, 0.014, 12, "GunMetal", "Chest"))
join_slot_parts("Slot_Back_Rifle", rifle_parts, "05_TorsoBackSlots")

# 8.7 `Slot_Back_Radio` (Field radio pack + `Antenna_1.glb`)
radio_parts = [
    make_box_part("RadioPack", (0.0, 0.16, 1.32), (0.22, 0.10, 0.28), (0, 0, 0), "Kevlar", "Chest"),
    make_box_part("RadioFace", (0.0, 0.215, 1.36), (0.16, 0.02, 0.14), (0, 0, 0), "GunMetal", "Chest"),
]
ant_path = os.path.join(ACC_DIR, "Antenna_1.glb")
if os.path.exists(ant_path):
    ant_obj = import_glb_mesh(ant_path, "RadioAnt", (0.08, 0.18, 1.62), (0, 0, 0), (0.22, 0.22, 0.35), "Steel", "Chest")
    if ant_obj:
        radio_parts.append(ant_obj)
else:
    radio_parts.append(make_cyl_part("RadioWhip", (0.08, 0.18, 1.44), (0.10, 0.19, 1.92), 0.006, 0.003, 8, "Steel", "Chest"))
join_slot_parts("Slot_Back_Radio", radio_parts, "05_TorsoBackSlots")

# ─── 9. GEAR & PROP SLOTS (`06_GearPropSlots`) ────────────────────────────────
# 9.1 `Slot_ArmL_BrassProsthetic` (Ornate desert brass mechanical left arm)
sh_l = JOINT_POS["L_arm"]
el_l = JOINT_POS["L_elbow"]
wr_l = JOINT_POS["L_wrist"]
f_dir_l = (wr_l - el_l).normalized()
brass_parts = [
    make_cyl_part("BrassCuff", sh_l.lerp(el_l, 0.40), sh_l.lerp(el_l, 0.56), 0.056, 0.050, 18, "Leather", "UpperArm.L"),
    make_cyl_part("BrassHum", sh_l.lerp(el_l, 0.50), el_l, 0.036, 0.032, 16, "Brass", "UpperArm.L"),
    make_cyl_part("BrassElbow", el_l - Vector((0.04, 0, 0)), el_l + Vector((0.04, 0, 0)), 0.038, 0.038, 18, "Steel", "Forearm.L"),
    make_cyl_part("BrassFore", el_l, wr_l, 0.042, 0.032, 16, "Brass", "Forearm.L"),
    make_cyl_part("BrassPiston", el_l.lerp(wr_l, 0.15) + Vector((0.025, -0.015, 0)), el_l.lerp(wr_l, 0.85) + Vector((0.020, -0.015, 0)), 0.012, 0.010, 12, "Steel", "Forearm.L"),
    make_cyl_part("BrassPalm", wr_l, wr_l + f_dir_l * 0.068, 0.032, 0.026, 10, "Brass", "Hand.L"),
]
for idx, y_off in enumerate((-0.022, -0.007, 0.008, 0.023)):
    k_p = wr_l + f_dir_l * 0.068 + Vector((0, y_off, 0))
    t_p = k_p + f_dir_l * 0.055 + Vector((-0.015, 0, 0))
    brass_parts.append(make_cyl_part(f"BrassFing_{idx}", k_p, t_p, 0.008, 0.005, 8, "Steel", "Hand.L"))
join_slot_parts("Slot_ArmL_BrassProsthetic", brass_parts, "06_GearPropSlots")

# 9.2 `Slot_Belt_Holster` (Gun belt + brass buckle + right thigh holster)
belt_parts = [
    make_cyl_part("GunBelt", (0.0, -0.008, 1.01), (0.0, -0.008, 1.055), 0.170, 0.168, 24, "Leather", "Hips"),
    make_box_part("BeltBuckle", (0.0, -0.175, 1.032), (0.058, 0.022, 0.048), (0, 0, 0), "Brass", "Hips"),
    make_box_part("RightHolster", (-0.185, -0.025, 0.90), (0.058, 0.095, 0.19), (6, 0, -6), "Leather", "Thigh.R"),
    make_box_part("AmmoPouchL", (0.175, -0.035, 1.02), (0.052, 0.075, 0.085), (0, 0, 0), "Leather", "Hips"),
]
join_slot_parts("Slot_Belt_Holster", belt_parts, "06_GearPropSlots")

# 9.3 `Slot_Prop_Wrench` (Heavy pipe wrench in Hand.R for Mechanic)
wr_r = JOINT_POS["R_wrist"]
el_r = JOINT_POS["R_elbow"]
f_dir_r = (wr_r - el_r).normalized()
grip_r = wr_r + f_dir_r * 0.055
wrench_fwd = Vector((0.0, -1.0, 0.25)).normalized()
wrench_parts = [
    make_cyl_part("WrenchHandle", grip_r - wrench_fwd * 0.12, grip_r + wrench_fwd * 0.28, 0.016, 0.014, 10, "Steel", "Hand.R"),
    make_box_part("WrenchHead", grip_r + wrench_fwd * 0.30, (0.028, 0.085, 0.055), (0, 0, 0), "GunMetal", "Hand.R"),
    make_box_part("WrenchJaw", grip_r + wrench_fwd * 0.33 + Vector((0, 0, 0.03)), (0.024, 0.060, 0.024), (0, 0, 0), "Steel", "Hand.R"),
]
join_slot_parts("Slot_Prop_Wrench", wrench_parts, "06_GearPropSlots")

# 9.4 `Slot_Prop_StaffLantern` (Nomad wooden staff + brass lantern in Hand.L + `LanternPoint`)
grip_l = wr_l + f_dir_l * 0.055
staff_bot = Vector((grip_l.x + 0.03, grip_l.y - 0.02, 0.02))
staff_top = Vector((grip_l.x + 0.03, grip_l.y - 0.02, 1.88))
lantern_center = staff_top + Vector((0.0, -0.09, -0.10))
staff_parts = [
    make_cyl_part("StaffPole", staff_bot, staff_top, 0.018, 0.015, 12, "Wood", "Hand.L"),
    make_cyl_part("StaffHook", staff_top, lantern_center + Vector((0, 0, 0.08)), 0.010, 0.008, 10, "Brass", "Hand.L"),
    make_cyl_part("LanternCap", lantern_center + Vector((0, 0, 0.05)), lantern_center + Vector((0, 0, 0.085)), 0.052, 0.018, 12, "Brass", "Hand.L"),
    make_cyl_part("LanternGlass", lantern_center - Vector((0, 0, 0.045)), lantern_center + Vector((0, 0, 0.05)), 0.038, 0.044, 12, "LanternGlow", "Hand.L"),
    make_cyl_part("LanternBase", lantern_center - Vector((0, 0, 0.06)), lantern_center - Vector((0, 0, 0.045)), 0.045, 0.042, 12, "Brass", "Hand.L"),
]
join_slot_parts("Slot_Prop_StaffLantern", staff_parts, "06_GearPropSlots")

# Bone-attached `LanternPoint` on Hand.L and `WeaponMount` on Hand.R
def add_bone_empty(name, bone_name, world_pos):
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_type = 'PLAIN_AXES'
    empty.empty_display_size = 0.05
    COLLECTIONS["01_Rig"].objects.link(empty)
    empty.parent = rig
    empty.parent_type = 'BONE'
    empty.parent_bone = bone_name
    # Convert world_pos into bone-tail-relative space (Blender BONE parenting attaches to bone tail)
    pb = rig.pose.bones[bone_name]
    bone_tail_world = rig.matrix_world @ pb.bone.tail_local
    bone_rot_inv = (rig.matrix_world @ pb.bone.matrix_local).to_3x3().inverted()
    empty.location = bone_rot_inv @ (Vector(world_pos) - bone_tail_world)
    return empty

add_bone_empty("LanternPoint", "Hand.L", lantern_center)
add_bone_empty("WeaponMount", "Hand.R", grip_r)

# ─── 10. CREATE 5 HUMAN SKELETAL ANIMATIONS ON `HumanRig` ──────────────────────
print("Building 5 human skeletal animations on HumanRig...")
for pb in rig.pose.bones:
    pb.rotation_mode = 'XYZ'

BONE_REST_MAT = {pb.name: (rig.matrix_world @ pb.bone.matrix_local).to_3x3() for pb in rig.pose.bones}

def set_bone_world_pose(pb_name, rx=0.0, ry=0.0, rz=0.0, loc=None):
    pb = rig.pose.bones[pb_name]
    R_w = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ').to_matrix().to_3x3()
    R_b = BONE_REST_MAT[pb_name]
    pb.rotation_euler = (R_b.inverted() @ R_w @ R_b).to_euler('XYZ')
    pb.location = (R_b.inverted() @ Vector(loc)) if loc is not None else (0.0, 0.0, 0.0)

def key_all_bones(frame):
    scene.frame_set(frame)
    for pb in rig.pose.bones:
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)
        pb.keyframe_insert(data_path="location", frame=frame)

def reset_pose():
    for pb in rig.pose.bones:
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.location = (0.0, 0.0, 0.0)

def finalize_action(act):
    act.use_fake_user = True
    if not rig.animation_data:
        rig.animation_data_create()
    track = rig.animation_data.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, int(act.frame_range[0]), act)
    strip.name = act.name
    track.mute = True

# 1. Idle (Upright heroic posture, 72 frames)
act_idle = bpy.data.actions.new("Idle")
rig.animation_data_create()
rig.animation_data.action = act_idle
for f, ph in [(1, 0.0), (19, 0.5 * math.pi), (37, math.pi), (55, 1.5 * math.pi), (72, 2.0 * math.pi)]:
    reset_pose()
    s1, c1 = math.sin(ph), math.cos(ph)
    set_bone_world_pose("Hips", rx=0.5 * s1, ry=1.0 * c1, rz=1.0 * s1, loc=(0.006 * c1, 0, 0.004 * s1))
    set_bone_world_pose("Spine", rx=-1.5 + 1.0 * s1, ry=-0.8 * c1, rz=-0.8 * s1)
    set_bone_world_pose("Chest", rx=-1.0 + 1.5 * s1, ry=0.5 * s1, rz=1.0 * c1)
    set_bone_world_pose("Neck", rx=1.0 - 0.5 * s1, ry=1.5 * s1, rz=-1.5 * s1)
    set_bone_world_pose("Head", rx=1.5 - 1.0 * s1, ry=-2.0 * c1, rz=2.5 * s1)
    set_bone_world_pose("UpperArm.L", rx=4 + 2 * s1, ry=2, rz=-4)
    set_bone_world_pose("Forearm.L", rx=14 + 3 * c1, ry=0, rz=-4)
    set_bone_world_pose("UpperArm.R", rx=4 - 2 * s1, ry=-2, rz=4)
    set_bone_world_pose("Forearm.R", rx=14 - 3 * c1, ry=0, rz=4)
    set_bone_world_pose("Thigh.L", rx=2 - 0.5 * s1)
    set_bone_world_pose("Shin.L", rx=-4 + 1.0 * s1)
    set_bone_world_pose("Foot.L", rx=2 - 0.5 * s1)
    set_bone_world_pose("Thigh.R", rx=2 + 0.5 * s1)
    set_bone_world_pose("Shin.R", rx=-4 - 1.0 * s1)
    set_bone_world_pose("Foot.R", rx=2 + 0.5 * s1)
    key_all_bones(f)
finalize_action(act_idle)

# 2. Walk (Confident upright human stride, 36 frames)
act_walk = bpy.data.actions.new("Walk")
rig.animation_data.action = act_walk
for (f, lt, ls, lf, rt, rs, rf, hz, hroll, crz, al, ar) in [
    (1,   26, -10,  8,  -22, -16, -10, -0.018,  3.0, -6, -18,  22),
    (10,   4, -14,  0,    6, -38, -14,  0.008,  1.2, -2,   2,   4),
    (19, -22, -16, -10,  26, -10,   8, -0.018, -3.0,  6,  22, -18),
    (28,   6, -38, -14,   4, -14,   0,  0.008, -1.2,  2,   4,   2),
    (36,  26, -10,  8,  -22, -16, -10, -0.018,  3.0, -6, -18,  22),
]:
    reset_pose()
    set_bone_world_pose("Hips", rx=2, ry=hroll, rz=-crz * 0.6, loc=(hroll * 0.003, 0, hz))
    set_bone_world_pose("Spine", rx=2, ry=-hroll * 0.5, rz=crz * 0.5)
    set_bone_world_pose("Chest", rx=2, ry=-hroll * 0.3, rz=crz)
    set_bone_world_pose("Neck", rx=-2, ry=hroll * 0.5, rz=-crz * 0.4)
    set_bone_world_pose("Head", rx=-1, ry=-hroll * 0.6, rz=-crz * 0.3)
    set_bone_world_pose("UpperArm.L", rx=4 + al, ry=4, rz=-4)
    set_bone_world_pose("Forearm.L", rx=16 + max(0, al * 0.5), ry=0, rz=-4)
    set_bone_world_pose("UpperArm.R", rx=4 + ar, ry=-4, rz=4)
    set_bone_world_pose("Forearm.R", rx=16 + max(0, ar * 0.5), ry=0, rz=4)
    set_bone_world_pose("Thigh.L", rx=lt)
    set_bone_world_pose("Shin.L", rx=ls)
    set_bone_world_pose("Foot.L", rx=lf)
    set_bone_world_pose("Thigh.R", rx=rt)
    set_bone_world_pose("Shin.R", rx=rs)
    set_bone_world_pose("Foot.R", rx=rf)
    key_all_bones(f)
finalize_action(act_walk)

# 3. Run (Athletic sprint, 20 frames)
act_run = bpy.data.actions.new("Run")
rig.animation_data.action = act_run
for (f, lt, ls, lf, rt, rs, rf, hz, hroll, crz, al, ar) in [
    (1,   42, -16, 10,  -34, -26, -14, -0.03,  4.0, -11, -30,  36),
    (6,    6, -22,  0,   14, -62, -20,  0.025, 1.2,  -3,   4,   8),
    (11, -34, -26, -14,  42, -16,  10, -0.03, -4.0,  11,  36, -30),
    (16,  14, -62, -20,   6, -22,   0,  0.025,-1.2,   3,   8,   4),
    (20,  42, -16, 10,  -34, -26, -14, -0.03,  4.0, -11, -30,  36),
]:
    reset_pose()
    set_bone_world_pose("Hips", rx=8, ry=hroll, rz=-crz * 0.5, loc=(0, 0, hz))
    set_bone_world_pose("Spine", rx=8, ry=-hroll * 0.4, rz=crz * 0.5)
    set_bone_world_pose("Chest", rx=6, ry=0, rz=crz)
    set_bone_world_pose("Neck", rx=-8, ry=0, rz=-crz * 0.4)
    set_bone_world_pose("Head", rx=-8, ry=hroll * 0.5, rz=-crz * 0.3)
    set_bone_world_pose("UpperArm.L", rx=14 + al, ry=6, rz=-6)
    set_bone_world_pose("Forearm.L", rx=42 + max(0, al * 0.4), ry=0, rz=-8)
    set_bone_world_pose("UpperArm.R", rx=14 + ar, ry=-6, rz=6)
    set_bone_world_pose("Forearm.R", rx=42 + max(0, ar * 0.4), ry=0, rz=8)
    set_bone_world_pose("Thigh.L", rx=lt)
    set_bone_world_pose("Shin.L", rx=ls)
    set_bone_world_pose("Foot.L", rx=lf)
    set_bone_world_pose("Thigh.R", rx=rt)
    set_bone_world_pose("Shin.R", rx=rs)
    set_bone_world_pose("Foot.R", rx=rf)
    key_all_bones(f)
finalize_action(act_run)

# 4. Wave (Friendly right-arm wave for Traveler, left hand holds staff steady, 48 frames)
act_wave = bpy.data.actions.new("Wave")
rig.animation_data.action = act_wave
for f, ph in [(1, 0.0), (13, 0.5 * math.pi), (25, math.pi), (37, 1.5 * math.pi), (48, 2.0 * math.pi)]:
    reset_pose()
    s1, c1 = math.sin(ph), math.cos(ph)
    set_bone_world_pose("Hips", rx=0.5 * s1, ry=1.0 * c1, loc=(0, 0, 0.004 * s1))
    set_bone_world_pose("Spine", rx=-1.5 + 1.0 * s1, ry=-1.0 * c1)
    set_bone_world_pose("Chest", rx=-1.0 + 1.5 * s1, rz=-3.0)
    set_bone_world_pose("Head", rx=2.0, ry=4.0 * c1, rz=4.0)
    # Left arm holds staff calmly
    set_bone_world_pose("UpperArm.L", rx=18, ry=4, rz=-6)
    set_bone_world_pose("Forearm.L", rx=32, ry=0, rz=-4)
    # Right arm raised & waving warmly
    set_bone_world_pose("Clavicle.R", ry=-12)
    set_bone_world_pose("UpperArm.R", rx=105, ry=-25, rz=18 + 10 * s1)
    set_bone_world_pose("Forearm.R", rx=45 + 18 * s1, ry=14 * c1, rz=16)
    set_bone_world_pose("Hand.R", rz=12 * s1)
    key_all_bones(f)
finalize_action(act_wave)

# 5. Kick (Forceful right-leg front kick for Player, 16 frames)
act_kick = bpy.data.actions.new("Kick")
rig.animation_data.action = act_kick
reset_pose(); key_all_bones(1)
# Chamber knee
reset_pose()
set_bone_world_pose("Hips", rx=-6, rz=-8, loc=(0, 0.02, -0.02))
set_bone_world_pose("Spine", rx=-8, rz=-10); set_bone_world_pose("Chest", rx=-6, rz=-12)
set_bone_world_pose("Thigh.R", rx=72); set_bone_world_pose("Shin.R", rx=-85); set_bone_world_pose("Foot.R", rx=-10)
set_bone_world_pose("Thigh.L", rx=6); set_bone_world_pose("Shin.L", rx=-12); set_bone_world_pose("Foot.L", rx=6)
set_bone_world_pose("UpperArm.L", rx=35, rz=-12); set_bone_world_pose("Forearm.L", rx=45)
set_bone_world_pose("UpperArm.R", rx=-15, rz=12); set_bone_world_pose("Forearm.R", rx=35)
key_all_bones(5)
# Full snap kick forward
reset_pose()
set_bone_world_pose("Hips", rx=-12, rz=-14, loc=(0, 0.04, -0.03))
set_bone_world_pose("Spine", rx=-14, rz=-14); set_bone_world_pose("Chest", rx=-10, rz=-16)
set_bone_world_pose("Thigh.R", rx=84); set_bone_world_pose("Shin.R", rx=-6); set_bone_world_pose("Foot.R", rx=18)
set_bone_world_pose("Thigh.L", rx=8); set_bone_world_pose("Shin.L", rx=-14); set_bone_world_pose("Foot.L", rx=6)
set_bone_world_pose("UpperArm.L", rx=42, rz=-16); set_bone_world_pose("Forearm.L", rx=50)
set_bone_world_pose("UpperArm.R", rx=-22, rz=16); set_bone_world_pose("Forearm.R", rx=40)
key_all_bones(9)
# Return
reset_pose(); key_all_bones(16)
finalize_action(act_kick)

for tr in rig.animation_data.nla_tracks:
    tr.mute = False
rig.animation_data.action = act_idle
scene.frame_set(1)

# ─── 11. EXPORT `.GLB` ────────────────────────────────────────────────────────
print(f"Exporting {OUT_GLB}...")
bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format='GLB',
    export_animations=True,
    export_animation_mode='ACTIONS',
    export_nla_strips=True,
    export_apply=False,
    export_yup=True
)
print("HUMAN SURVIVOR TEMPLATE COMPLETED SUCCESSFULLY!")
