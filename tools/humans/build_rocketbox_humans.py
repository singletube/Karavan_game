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
from mathutils import Vector, Matrix, Euler, Quaternion

ROOT = r"c:\Users\user\Documents\идет-караван-из-ирана"
CACHE_DIR = os.path.join(ROOT, "tools", "humans", "_rocketbox_cache")
OUT_DIR = os.path.join(ROOT, "models", "humans")

AVATARS = ["courier", "commander", "mechanic", "trader", "traveler", "scout_f1", "scout_f2"]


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


def _set_fcurves_bezier(arm):
    if not arm.animation_data or not arm.animation_data.action:
        return
    act = arm.animation_data.action
    fcurves = getattr(act, "fcurves", None)
    if fcurves is None and hasattr(act, "layers"):
        fcurves = [
            fc
            for layer in act.layers
            for strip in getattr(layer, "strips", [])
            for bag in getattr(strip, "channelbags", [])
            for fc in getattr(bag, "fcurves", [])
        ]
    if not fcurves:
        return
    for fc in fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = 'BEZIER'
            kp.handle_left_type = 'AUTO_CLAMPED'
            kp.handle_right_type = 'AUTO_CLAMPED'


def build_animations(arm, include_friendly: bool = False):
    """Build anatomically accurate humanoid Idle, Idle_Friendly, Walk, Run, Kick."""
    if not arm.animation_data:
        arm.animation_data_create()

    bpy.context.scene.render.fps = 24

    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)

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

    def set_pelvis_world_offset(dx: float = 0.0, dy: float = 0.0, dz: float = 0.0):
        pb = arm.pose.bones.get("Bip01 Pelvis")
        if not pb:
            return
        R_bone = (arm.matrix_world @ pb.bone.matrix_local).to_3x3()
        pb.location = R_bone.inverted() @ Vector((dx, dy, dz))

    def curl_relaxed_fingers(side_tag: str, deg: float = 20.0):
        mw = arm.matrix_world
        hand_pb = arm.pose.bones.get(f"Bip01 {side_tag} Hand")
        f2_pb = arm.pose.bones.get(f"Bip01 {side_tag} Finger2")
        f4_pb = arm.pose.bones.get(f"Bip01 {side_tag} Finger4")
        if not (hand_pb and f2_pb and f4_pb):
            return
        h_pos = mw @ hand_pb.head
        f2_pos = mw @ f2_pb.head
        f4_pos = mw @ f4_pb.head
        cur_fwd = (f2_pos - h_pos).normalized()
        cur_pinky = (f4_pos - f2_pos).normalized()
        cur_palm = (cur_fwd.cross(cur_pinky) if side_tag == "R" else cur_pinky.cross(cur_fwd)).normalized()
        curl_axis_w = cur_fwd.cross(cur_palm).normalized()
        for f_idx in (1, 2, 3, 4):
            for seg, mult in (("", 0.7), ("1", 1.0), ("2", 0.7)):
                pb = arm.pose.bones.get(f"Bip01 {side_tag} Finger{f_idx}{seg}")
                if not pb:
                    continue
                R_b = (mw @ pb.matrix).to_3x3()
                local_axis = (R_b.inverted() @ curl_axis_w).normalized()
                pb.rotation_mode = 'QUATERNION'
                pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(local_axis, math.radians(deg * mult))

    def reset_pose():
        for pb in arm.pose.bones:
            pb.matrix_basis.identity()

    def key_all(frame: int):
        for pb in arm.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
            if pb.name == "Bip01 Pelvis":
                pb.keyframe_insert(data_path="location", frame=frame)

    def apply_relaxed_arms(arm_swing_l: float = 0.0, arm_swing_r: float = 0.0, elbow_l: float = 16.0, elbow_r: float = 16.0, spread: float = -30.0):
        # Rocketbox rest pose is an A-pose (~38 deg out). -30 deg around Y on L (+30 on R) lowers arms cleanly to sides!
        # +rx swings arm forward (+Y) and bends forearm forward (+Y)
        set_bone_world_rot("Bip01 L UpperArm", rx_deg=arm_swing_l, ry_deg=spread, rz_deg=4.0)
        set_bone_world_rot("Bip01 R UpperArm", rx_deg=arm_swing_r, ry_deg=-spread, rz_deg=-4.0)
        set_bone_world_rot("Bip01 L Forearm", rx_deg=elbow_l, ry_deg=0.0, rz_deg=0.0)
        set_bone_world_rot("Bip01 R Forearm", rx_deg=elbow_r, ry_deg=0.0, rz_deg=0.0)
        bpy.context.view_layer.update()
        curl_relaxed_fingers("L", 22.0)
        curl_relaxed_fingers("R", 22.0)

    # 1. Idle (96 frames = 4.0s loop) — natural breathing, weight shift & horizon look
    act_idle = bpy.data.actions.new("Idle")
    arm.animation_data.action = act_idle
    for f in (1, 17, 33, 49, 65, 81, 96):
        ph = ((f - 1) / 95.0) * (2.0 * math.pi)
        reset_pose()
        s = math.sin(ph)
        c = math.cos(ph)
        s2 = math.sin(ph * 2.0)
        set_pelvis_world_offset(dx=0.012 * s, dy=0.0, dz=0.004 * abs(c))
        set_bone_world_rot("Bip01 Pelvis", ry_deg=1.8 * s)
        set_bone_world_rot("Bip01 Spine", rx_deg=-1.8 + 1.4 * s2)
        set_bone_world_rot("Bip01 Spine1", rx_deg=-1.2 + 1.6 * s2, ry_deg=-1.4 * s)
        set_bone_world_rot("Bip01 Head", rx_deg=2.5 * math.sin(ph + 0.6), rz_deg=7.5 * s)
        apply_relaxed_arms(arm_swing_l=2.0 * s, arm_swing_r=-2.0 * s, elbow_l=15.0 + 2.5 * s2, elbow_r=15.0 + 2.5 * s2)
        key_all(f)
    _set_fcurves_bezier(arm)

    # 2. Idle_Friendly (96 frames = 4.0s loop) — warm attentive NPC stance with natural waist-level hand gesture
    if include_friendly:
        act_fr = bpy.data.actions.new("Idle_Friendly")
        arm.animation_data.action = act_fr
        for f in (1, 17, 33, 49, 65, 81, 96):
            ph = ((f - 1) / 95.0) * (2.0 * math.pi)
            reset_pose()
            s = math.sin(ph)
            c = math.cos(ph)
            # Smooth conversational gesture peaking around frames 33..49
            gest = max(0.0, math.sin(ph - 0.35))
            set_pelvis_world_offset(dx=0.015 * s, dy=0.0, dz=0.005 * abs(c))
            set_bone_world_rot("Bip01 Pelvis", ry_deg=2.0 * s)
            set_bone_world_rot("Bip01 Spine", rx_deg=-2.0 + 1.2 * s)
            set_bone_world_rot("Bip01 Spine1", rx_deg=-2.5 * gest, rz_deg=3.5 * c)
            set_bone_world_rot("Bip01 Head", rx_deg=-3.5 * gest + 2.0 * s, rz_deg=6.0 * c)
            apply_relaxed_arms(
                arm_swing_l=3.0 * s,
                arm_swing_r=4.0 + 14.0 * gest,
                elbow_l=18.0 + 3.0 * s,
                elbow_r=22.0 + 34.0 * gest,
                spread=-30.0,
            )
            key_all(f)
        _set_fcurves_bezier(arm)

    # 3. Walk (32 frames = 1.33s loop) — +rx swings thigh/arm forward, -rx bends knee backward!
    act_walk = bpy.data.actions.new("Walk")
    arm.animation_data.action = act_walk
    for f, ph in ((1, 0.0), (5, 0.25 * math.pi), (9, 0.5 * math.pi), (13, 0.75 * math.pi), (17, math.pi), (21, 1.25 * math.pi), (25, 1.5 * math.pi), (29, 1.75 * math.pi), (32, 2.0 * math.pi)):
        reset_pose()
        s = math.sin(ph)
        c = math.cos(ph)
        bob = 0.022 * max(0.0, abs(c) - 0.15)
        set_pelvis_world_offset(dx=0.016 * s, dy=0.0, dz=bob)
        set_bone_world_rot("Bip01 Pelvis", rz_deg=4.5 * s, ry_deg=2.2 * c)
        set_bone_world_rot("Bip01 Spine", rx_deg=-2.5)
        set_bone_world_rot("Bip01 Spine1", rx_deg=-3.0, rz_deg=-5.0 * s)
        set_bone_world_rot("Bip01 Head", rx_deg=2.5, rz_deg=1.5 * s)
        l_thigh = 28.0 * s
        r_thigh = -28.0 * s
        # Knee bends strictly backward (-rx)!
        l_knee = -max(0.0, 46.0 * (-c)) - 6.0
        r_knee = -max(0.0, 46.0 * c) - 6.0
        set_bone_world_rot("Bip01 L Thigh", rx_deg=l_thigh)
        set_bone_world_rot("Bip01 L Calf", rx_deg=l_knee)
        set_bone_world_rot("Bip01 L Foot", rx_deg=-0.35 * l_thigh)
        set_bone_world_rot("Bip01 R Thigh", rx_deg=r_thigh)
        set_bone_world_rot("Bip01 R Calf", rx_deg=r_knee)
        set_bone_world_rot("Bip01 R Foot", rx_deg=-0.35 * r_thigh)
        # Opposite arm swing (+rx forward) & forward elbow bend (+rx)
        apply_relaxed_arms(
            arm_swing_l=-20.0 * s,
            arm_swing_r=20.0 * s,
            elbow_l=20.0 + 8.0 * max(0.0, -s),
            elbow_r=20.0 + 8.0 * max(0.0, s),
            spread=-30.0,
        )
        key_all(f)
    _set_fcurves_bezier(arm)

    # 4. Run (20 frames = 0.83s loop)
    act_run = bpy.data.actions.new("Run")
    arm.animation_data.action = act_run
    for f, ph in ((1, 0.0), (4, 0.3 * math.pi), (6, 0.5 * math.pi), (8, 0.7 * math.pi), (11, math.pi), (14, 1.3 * math.pi), (16, 1.5 * math.pi), (18, 1.7 * math.pi), (20, 2.0 * math.pi)):
        reset_pose()
        s = math.sin(ph)
        c = math.cos(ph)
        bob = 0.038 * max(0.0, abs(c) - 0.1)
        set_pelvis_world_offset(dx=0.014 * s, dy=0.0, dz=bob)
        set_bone_world_rot("Bip01 Pelvis", rx_deg=-8.0, rz_deg=6.5 * s)
        set_bone_world_rot("Bip01 Spine", rx_deg=-5.0)
        set_bone_world_rot("Bip01 Spine1", rx_deg=-8.0, rz_deg=-7.5 * s)
        set_bone_world_rot("Bip01 Head", rx_deg=8.0, rz_deg=2.0 * s)
        l_thigh = 46.0 * s
        r_thigh = -46.0 * s
        l_knee = -max(0.0, 72.0 * (-c)) - 14.0
        r_knee = -max(0.0, 72.0 * c) - 14.0
        set_bone_world_rot("Bip01 L Thigh", rx_deg=l_thigh)
        set_bone_world_rot("Bip01 L Calf", rx_deg=l_knee)
        set_bone_world_rot("Bip01 L Foot", rx_deg=-0.30 * l_thigh)
        set_bone_world_rot("Bip01 R Thigh", rx_deg=r_thigh)
        set_bone_world_rot("Bip01 R Calf", rx_deg=r_knee)
        set_bone_world_rot("Bip01 R Foot", rx_deg=-0.30 * r_thigh)
        apply_relaxed_arms(arm_swing_l=-36.0 * s, arm_swing_r=36.0 * s, elbow_l=74.0, elbow_r=74.0, spread=-26.0)
        key_all(f)
    _set_fcurves_bezier(arm)

    # 5. Kick (18 frames one-shot) — chamber R leg (+thigh, -knee) then snap forward (+thigh)
    act_kick = bpy.data.actions.new("Kick")
    arm.animation_data.action = act_kick
    reset_pose(); apply_relaxed_arms(); key_all(1)
    reset_pose(); apply_relaxed_arms(18.0, -14.0, 35.0, 35.0)
    set_bone_world_rot("Bip01 Spine1", rx_deg=6.0)
    set_bone_world_rot("Bip01 R Thigh", rx_deg=62.0); set_bone_world_rot("Bip01 R Calf", rx_deg=-75.0)
    key_all(6)
    reset_pose(); apply_relaxed_arms(25.0, -20.0, 42.0, 42.0)
    set_bone_world_rot("Bip01 Spine1", rx_deg=10.0)
    set_bone_world_rot("Bip01 R Thigh", rx_deg=82.0); set_bone_world_rot("Bip01 R Calf", rx_deg=-8.0)
    key_all(10)
    reset_pose(); apply_relaxed_arms(); key_all(18)
    _set_fcurves_bezier(arm)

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

    build_animations(arm, include_friendly=True)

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
