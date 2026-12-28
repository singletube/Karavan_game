# -*- coding: utf-8 -*-
"""
Build 5 Photorealistic Human `.glb` Models from Microsoft-Rocketbox FBX + TGA PBR Textures.
Outputs in `models/humans/`:
  - human_courier.glb   (split into Body_Head, Body_Arms, Body_Torso_Legs for clean FP/3P)
  - human_commander.glb
  - human_mechanic.glb
  - human_trader.glb
  - human_traveler.glb
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

ROOT = r"c:\Users\user\Documents\идет-караван-из-ирана"
CACHE_DIR = os.path.join(ROOT, "tools", "humans", "_rocketbox_cache")
OUT_DIR = os.path.join(ROOT, "models", "humans")

AVATARS = ["courier", "commander", "mechanic", "trader", "traveler"]


def find_fbx_and_texdir(key: str):
    av_dir = os.path.join(CACHE_DIR, key)
    tex_dir = os.path.join(av_dir, "Textures")
    fbx_file = next(
        os.path.join(av_dir, f)
        for f in os.listdir(av_dir)
        if f.lower().endswith(".fbx") and not f.lower().endswith("_facial.fbx")
    )
    return fbx_file, tex_dir


def _resize_image_if_large(img, max_dim: int = 1024):
    w, h = img.size[0], img.size[1]
    if w > max_dim or h > max_dim:
        scale = max_dim / float(max(w, h))
        img.scale(max(1, int(w * scale)), max(1, int(h * scale)))


def _match_texture(tex_files, mat_name: str, kind: str):
    """Find best matching texture filename in tex_dir for a material and map kind (color/normal/specular)."""
    m_low = mat_name.lower()
    # Extract key token from material name (e.g. 'body', 'head', 'helmet', 'equipment', 'tools', 'combat_knife', 'opacity')
    tokens = [t for t in ("combat_knife", "equipment", "helmet", "opacity", "tools", "head", "body") if t in m_low]
    candidates = [f for f in tex_files if f"_{kind}" in f.lower()]
    if tokens:
        for tok in tokens:
            for f in candidates:
                if tok in f.lower():
                    return f
    return candidates[0] if candidates else None


def setup_rocketbox_materials(tex_dir: str):
    tex_files = [f for f in os.listdir(tex_dir) if f.lower().endswith((".tga", ".png", ".jpg"))]
    for mat in bpy.data.materials:
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        col_f = _match_texture(tex_files, mat.name, "color")
        nor_f = _match_texture(tex_files, mat.name, "normal")
        spc_f = _match_texture(tex_files, mat.name, "specular")

        if col_f:
            img = bpy.data.images.load(os.path.join(tex_dir, col_f), check_existing=True)
            _resize_image_if_large(img, 1024)
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = img
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            if "opacity" in mat.name.lower():
                bsdf.inputs["Alpha"].default_value = 0.24
                bsdf.inputs["Roughness"].default_value = 0.15
                mat.blend_method = 'BLEND'
                continue

        if "specular ior level" in [inp.name.lower() for inp in bsdf.inputs]:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25

        if nor_f:
            n_img = bpy.data.images.load(os.path.join(tex_dir, nor_f), check_existing=True)
            n_img.colorspace_settings.name = 'Non-Color'
            _resize_image_if_large(n_img, 1024)
            n_tex = nt.nodes.new("ShaderNodeTexImage")
            n_tex.image = n_img
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.85
            nt.links.new(n_tex.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

        if spc_f:
            s_img = bpy.data.images.load(os.path.join(tex_dir, spc_f), check_existing=True)
            s_img.colorspace_settings.name = 'Non-Color'
            _resize_image_if_large(s_img, 512)
            s_tex = nt.nodes.new("ShaderNodeTexImage")
            s_tex.image = s_img
            inv = nt.nodes.new("ShaderNodeInvert")
            inv.inputs["Fac"].default_value = 1.0
            nt.links.new(s_tex.outputs["Color"], inv.inputs["Color"])
            clamp_r = nt.nodes.new("ShaderNodeMapRange")
            clamp_r.inputs["To Min"].default_value = 0.58
            clamp_r.inputs["To Max"].default_value = 0.96
            nt.links.new(inv.outputs["Color"], clamp_r.inputs["Value"])
            nt.links.new(clamp_r.outputs["Result"], bsdf.inputs["Roughness"])
        else:
            bsdf.inputs["Roughness"].default_value = 0.82


def split_courier_mesh(mesh_obj):
    """Split player mesh into Body_Head, Body_Arms, and Body_Torso_Legs by bone weights."""
    vg_names = {vg.index: vg.name for vg in mesh_obj.vertex_groups}

    def classify_vert(v) -> str:
        head_w = 0.0
        arm_w = 0.0
        for g in v.groups:
            bname = vg_names.get(g.group, "")
            if (
                bname in ("Bip01 Head", "Bip01 Neck")
                or any(k in bname for k in ("Eye", "Jaw", "Lip", "Tongue", "Mouth", "Masseter", "Caninus", "Cheek", "Eyebrow", "Nose"))
            ):
                head_w += g.weight
            elif any(k in bname for k in ("Clavicle", "UpperArm", "Forearm", "Hand", "Finger")):
                arm_w += g.weight
        if head_w > 0.45:
            return "Body_Head"
        if arm_w > 0.45:
            return "Body_Arms"
        return "Body_Torso_Legs"

    vert_zone = {v.index: classify_vert(v) for v in mesh_obj.data.vertices}

    def make_zone_copy(zone_name: str):
        bpy.ops.object.select_all(action='DESELECT')
        mesh_obj.select_set(True)
        bpy.context.view_layer.objects.active = mesh_obj
        bpy.ops.object.duplicate()
        cp = bpy.context.active_object
        cp.name = zone_name
        bm = bmesh.new()
        bm.from_mesh(cp.data)
        bm.verts.ensure_lookup_table()
        to_del = [v for v in bm.verts if vert_zone[v.index] != zone_name]
        bmesh.ops.delete(bm, geom=to_del, context='VERTS')
        bm.to_mesh(cp.data)
        bm.free()
        return cp

    make_zone_copy("Body_Head")
    make_zone_copy("Body_Arms")
    mesh_obj.name = "Body_Torso_Legs"
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bm.verts.ensure_lookup_table()
    to_del = [v for v in bm.verts if vert_zone[v.index] != "Body_Torso_Legs"]
    bmesh.ops.delete(bm, geom=to_del, context='VERTS')
    bm.to_mesh(mesh_obj.data)
    bm.free()


def build_animations(arm, include_friendly: bool = False):
    """Build natural humanoid Idle, Walk, Run, Kick (and Idle_Friendly) via world-space bone delta rotations."""
    if not arm.animation_data:
        arm.animation_data_create()

    # Clear existing actions
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)

    # Reset pose
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    def set_bone_world_rot(bname: str, rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0):
        pb = arm.pose.bones.get(bname)
        if not pb:
            return
        R_world = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), 'XYZ').to_matrix().to_3x3()
        R_bone = (arm.matrix_world @ pb.bone.matrix_local).to_3x3()
        pb.matrix_basis = (R_bone.inverted() @ R_world @ R_bone).to_4x4()

    def reset_pose():
        for pb in arm.pose.bones:
            pb.matrix_basis.identity()

    def key_all(frame: int):
        for pb in arm.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
            if pb.name == "Bip01 Pelvis":
                pb.keyframe_insert(data_path="location", frame=frame)

    def apply_relaxed_arms(arm_swing_l: float = 0.0, arm_swing_r: float = 0.0, elbow_bend: float = 14.0):
        # Left arm is on -X side in Blender: negative Y rotation lowers arm down toward -Z!
        # Right arm is on +X side in Blender: positive Y rotation lowers arm down toward -Z!
        set_bone_world_rot("Bip01 L UpperArm", rx_deg=arm_swing_l, ry_deg=-34.0, rz_deg=0.0)
        set_bone_world_rot("Bip01 R UpperArm", rx_deg=arm_swing_r, ry_deg=34.0, rz_deg=0.0)
        set_bone_world_rot("Bip01 L Forearm", rx_deg=-elbow_bend, ry_deg=0.0, rz_deg=0.0)
        set_bone_world_rot("Bip01 R Forearm", rx_deg=-elbow_bend, ry_deg=0.0, rz_deg=0.0)

    # 1. Idle (60 frames loop)
    act_idle = bpy.data.actions.new("Idle")
    arm.animation_data.action = act_idle
    for f, ph in ((1, 0.0), (16, 0.5 * math.pi), (31, math.pi), (46, 1.5 * math.pi), (60, 2.0 * math.pi)):
        reset_pose()
        s = math.sin(ph)
        set_bone_world_rot("Bip01 Spine", rx_deg=1.5 * s)
        set_bone_world_rot("Bip01 Spine1", rx_deg=1.2 * s)
        set_bone_world_rot("Bip01 Head", rx_deg=-1.5 * s, rz_deg=2.0 * math.cos(ph))
        apply_relaxed_arms(arm_swing_l=2.5 * s, arm_swing_r=-2.5 * s, elbow_bend=14.0 + 2.0 * s)
        key_all(f)

    # 2. Walk (32 frames loop)
    act_walk = bpy.data.actions.new("Walk")
    arm.animation_data.action = act_walk
    for f, ph in ((1, 0.0), (9, 0.5 * math.pi), (17, math.pi), (25, 1.5 * math.pi), (32, 2.0 * math.pi)):
        reset_pose()
        s = math.sin(ph)
        c = math.cos(ph)
        set_bone_world_rot("Bip01 Pelvis", rz_deg=4.0 * s)
        set_bone_world_rot("Bip01 Spine1", rx_deg=-4.0, rz_deg=-4.5 * s)
        # Legs: negative X swings leg forward (+Y)
        l_thigh = -26.0 * s
        r_thigh = 26.0 * s
        l_knee = max(0.0, 38.0 * c)
        r_knee = max(0.0, -38.0 * c)
        set_bone_world_rot("Bip01 L Thigh", rx_deg=l_thigh)
        set_bone_world_rot("Bip01 L Calf", rx_deg=l_knee)
        set_bone_world_rot("Bip01 L Foot", rx_deg=-0.35 * l_thigh)
        set_bone_world_rot("Bip01 R Thigh", rx_deg=r_thigh)
        set_bone_world_rot("Bip01 R Calf", rx_deg=r_knee)
        set_bone_world_rot("Bip01 R Foot", rx_deg=-0.35 * r_thigh)
        apply_relaxed_arms(arm_swing_l=18.0 * s, arm_swing_r=-18.0 * s, elbow_bend=18.0)
        key_all(f)

    # 3. Run (20 frames loop)
    act_run = bpy.data.actions.new("Run")
    arm.animation_data.action = act_run
    for f, ph in ((1, 0.0), (6, 0.5 * math.pi), (11, math.pi), (16, 1.5 * math.pi), (20, 2.0 * math.pi)):
        reset_pose()
        s = math.sin(ph)
        c = math.cos(ph)
        set_bone_world_rot("Bip01 Pelvis", rx_deg=-8.0, rz_deg=6.0 * s)
        set_bone_world_rot("Bip01 Spine1", rx_deg=-10.0, rz_deg=-7.0 * s)
        l_thigh = -42.0 * s
        r_thigh = 42.0 * s
        l_knee = max(0.0, 62.0 * c) + 12.0
        r_knee = max(0.0, -62.0 * c) + 12.0
        set_bone_world_rot("Bip01 L Thigh", rx_deg=l_thigh)
        set_bone_world_rot("Bip01 L Calf", rx_deg=l_knee)
        set_bone_world_rot("Bip01 R Thigh", rx_deg=r_thigh)
        set_bone_world_rot("Bip01 R Calf", rx_deg=r_knee)
        apply_relaxed_arms(arm_swing_l=34.0 * s, arm_swing_r=-34.0 * s, elbow_bend=68.0)
        key_all(f)

    # 4. Kick (16 frames one-shot)
    act_kick = bpy.data.actions.new("Kick")
    arm.animation_data.action = act_kick
    reset_pose(); apply_relaxed_arms(); key_all(1)
    reset_pose(); apply_relaxed_arms(-18.0, 14.0, 35.0)
    set_bone_world_rot("Bip01 R Thigh", rx_deg=-68.0); set_bone_world_rot("Bip01 R Calf", rx_deg=72.0)
    key_all(5)
    reset_pose(); apply_relaxed_arms(-25.0, 20.0, 40.0)
    set_bone_world_rot("Bip01 R Thigh", rx_deg=-82.0); set_bone_world_rot("Bip01 R Calf", rx_deg=8.0)
    key_all(9)
    reset_pose(); apply_relaxed_arms(); key_all(16)

    # 5. Idle_Friendly (for Traveler NPC — relaxed stance, no awkward raised arm!)
    if include_friendly:
        act_fr = bpy.data.actions.new("Idle_Friendly")
        arm.animation_data.action = act_fr
        for f, ph in ((1, 0.0), (16, 0.5 * math.pi), (31, math.pi), (46, 1.5 * math.pi), (60, 2.0 * math.pi)):
            reset_pose()
            s = math.sin(ph)
            set_bone_world_rot("Bip01 Spine1", rx_deg=1.5 * s, rz_deg=3.0 * math.cos(ph))
            set_bone_world_rot("Bip01 Head", rx_deg=-4.0 * s, rz_deg=6.0 * math.cos(ph))
            apply_relaxed_arms(arm_swing_l=-4.0 + 3.0 * s, arm_swing_r=-12.0 + 5.0 * s, elbow_bend=28.0 + 6.0 * s)
            key_all(f)

    # Register all actions as NLA tracks
    for act in bpy.data.actions:
        tr = arm.animation_data.nla_tracks.new()
        tr.name = act.name
        st = tr.strips.new(act.name, int(act.frame_range[0]), act)
        st.name = act.name
    arm.animation_data.action = act_idle
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()


def process_avatar(key: str) -> str:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fbx_path, tex_dir = find_fbx_and_texdir(key)
    bpy.ops.import_scene.fbx(filepath=fbx_path)

    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    # Rotate +180 deg around Z so character faces +Y in Blender (= -Z forward in Godot)
    arm.rotation_euler.z += math.pi
    bpy.context.view_layer.update()

    foot_w = arm.matrix_world @ arm.pose.bones["Bip01 L Foot"].head
    toe_w = arm.matrix_world @ arm.pose.bones["Bip01 L Toe0"].head
    print(f"[{key}] Facing check in Blender: foot_y={foot_w.y:.3f}, toe_y={toe_w.y:.3f} (toe > foot => -Z in Godot)")
    if toe_w.y <= foot_w.y:
        raise RuntimeError(f"{key} facing check failed! toe_y={toe_w.y} <= foot_y={foot_w.y}")

    setup_rocketbox_materials(tex_dir)

    if key == "courier":
        main_mesh = next(o for o in bpy.data.objects if o.type == 'MESH')
        split_courier_mesh(main_mesh)

    build_animations(arm, include_friendly=(key == "traveler"))

    out_glb = os.path.join(OUT_DIR, f"human_{key}.glb")
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format='GLB',
        export_animations=True,
        export_animation_mode='NLA_TRACKS',
        export_nla_strips=True,
        export_image_format='JPEG',
        export_jpeg_quality=88,
        export_yup=True,
    )
    sz_mb = os.path.getsize(out_glb) / (1024.0 * 1024.0)
    print(f"[EXPORTED] {out_glb} ({sz_mb:.2f} MB)")
    return out_glb


def main() -> None:
    for key in AVATARS:
        process_avatar(key)
    print("ALL_5_ROCKETBOX_HUMANS_BUILT_OK")


if __name__ == "__main__":
    main()
