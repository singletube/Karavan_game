# -*- coding: utf-8 -*-
"""
Import real photorealistic Rocketbox `Military_Male_02` forearms + hands,
pose them into a tight weapon grip via exact Blender 2-bone IK + finger curl,
and bake them as clean textured meshes onto first-person weapons.
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion, Euler

ROOT = r"c:\Users\user\Documents\идет-караван-из-ирана"
FBX_PATH = os.path.join(ROOT, "tools", "humans", "_rocketbox_cache", "courier", "Military_Male_02.fbx")
TEX_DIR = os.path.join(ROOT, "tools", "humans", "_rocketbox_cache", "courier", "Textures")

sys.path.insert(0, os.path.join(ROOT, "tools", "dungeons"))
import dungeon_common as dc

sys.path.insert(0, os.path.join(ROOT, "tools", "humans"))
import build_rocketbox_humans as brh


def _solve_2bone_blender(arm_obj, upper_name: str, fore_name: str, hand_name: str, target_g, elbow_pole_g, hand_fwd_g, palm_in_g):
    """Pose upper arm, forearm, and hand in Blender world space using exact 2-bone IK + anatomical hand basis."""
    pb_u = arm_obj.pose.bones[upper_name]
    pb_f = arm_obj.pose.bones[fore_name]
    pb_h = arm_obj.pose.bones[hand_name]

    bpy.context.view_layer.update()
    mw = arm_obj.matrix_world
    S = mw @ pb_u.head
    E0 = mw @ pb_f.head
    H0 = mw @ pb_h.head

    L1 = (E0 - S).length
    L2 = (H0 - E0).length
    T_raw = dc.g2b(*target_g)
    P = dc.g2b(*elbow_pole_g)

    # Shift shoulder base smoothly if target is slightly outside arm length so hand hits exact grip
    to_t = T_raw - S
    dist = to_t.length
    max_d = (L1 + L2) - 0.008
    if dist > max_d:
        S_eff = S + to_t.normalized() * (dist - max_d)
    else:
        S_eff = S

    if (S_eff - S).length > 0.001:
        delta_w = S_eff - S
        pb_u.location = (mw @ pb_u.bone.matrix_local).to_3x3().inverted() @ delta_w

    d = max(abs(L1 - L2) + 0.01, min((T_raw - S_eff).length, max_d))
    dir_st = (T_raw - S_eff).normalized()
    T = S_eff + dir_st * d

    pole_vec = (P - S_eff)
    bend_vec = pole_vec - dir_st * pole_vec.dot(dir_st)
    if bend_vec.length_squared < 1e-6:
        bend_vec = Vector((0.0, 0.0, -1.0))
    bend_dir = bend_vec.normalized()

    cos_a = max(-1.0, min(1.0, (L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    E = S_eff + dir_st * (L1 * cos_a) + bend_dir * (L1 * sin_a)

    # Rotate UpperArm: (E0 - S) -> (E - S_eff)
    q_u = (E0 - S).normalized().rotation_difference((E - S_eff).normalized())
    R_u_bone = (mw @ pb_u.bone.matrix_local).to_3x3()
    pb_u.rotation_mode = 'QUATERNION'
    pb_u.rotation_quaternion = (R_u_bone.inverted() @ q_u.to_matrix() @ R_u_bone).to_quaternion()

    bpy.context.view_layer.update()

    # Rotate Forearm: current (H_cur - E_cur) -> (T - E_cur)
    E_cur = mw @ pb_f.head
    H_cur = mw @ pb_h.head
    q_f = (H_cur - E_cur).normalized().rotation_difference((T - E_cur).normalized())
    R_f_cur = (mw @ pb_f.matrix).to_3x3()
    pb_f.rotation_mode = 'QUATERNION'
    pb_f.rotation_quaternion = pb_f.rotation_quaternion @ (R_f_cur.inverted() @ q_f.to_matrix() @ R_f_cur).to_quaternion()

    bpy.context.view_layer.update()

    # Align hand orientation using explicit anatomical hand_fwd and palm_in vectors
    side_tag = "L" if "L " in hand_name else "R"
    H_cur = mw @ pb_h.head
    f2_pos = mw @ arm_obj.pose.bones[f"Bip01 {side_tag} Finger2"].head
    f4_pos = mw @ arm_obj.pose.bones[f"Bip01 {side_tag} Finger4"].head

    cur_fwd = (f2_pos - H_cur).normalized()
    cur_pinky = (f4_pos - f2_pos).normalized()
    if side_tag == "R":
        cur_palm = cur_fwd.cross(cur_pinky).normalized()
        cur_pinky = cur_palm.cross(cur_fwd).normalized()
    else:
        cur_palm = cur_pinky.cross(cur_fwd).normalized()
        cur_pinky = cur_fwd.cross(cur_palm).normalized()

    des_fwd = dc.g2b(*hand_fwd_g).normalized()
    des_palm = dc.g2b(*palm_in_g).normalized()
    des_palm = (des_palm - des_fwd * des_palm.dot(des_fwd))
    if des_palm.length_squared < 1e-6:
        des_palm = Vector((0.0, 0.0, 1.0))
    des_palm.normalize()
    des_pinky = (des_palm.cross(des_fwd) if side_tag == "R" else des_fwd.cross(des_palm)).normalized()

    M_cur = Matrix((cur_fwd, cur_palm, cur_pinky)).transposed()
    M_des = Matrix((des_fwd, des_palm, des_pinky)).transposed()
    q_h = (M_des @ M_cur.inverted()).to_quaternion()

    R_h_cur = (mw @ pb_h.matrix).to_3x3()
    pb_h.rotation_mode = 'QUATERNION'
    pb_h.rotation_quaternion = pb_h.rotation_quaternion @ (R_h_cur.inverted() @ q_h.to_matrix() @ R_h_cur).to_quaternion()


def _curl_fingers(
    arm_obj,
    side_tag: str,
    curl_deg: float = 78.0,
    trigger_finger: bool = False,
    thumb_curl_deg: float = 44.0,
    thumb_inward_deg: float = 28.0,
    index_curl_mults=None,
):
    """Curl fingers naturally INWARD toward the palm (never backward!)."""
    bpy.context.view_layer.update()
    mw = arm_obj.matrix_world
    hand_pb = arm_obj.pose.bones[f"Bip01 {side_tag} Hand"]
    f2_pb = arm_obj.pose.bones[f"Bip01 {side_tag} Finger2"]
    f4_pb = arm_obj.pose.bones[f"Bip01 {side_tag} Finger4"]
    f0_pb = arm_obj.pose.bones[f"Bip01 {side_tag} Finger0"]

    h_pos = mw @ hand_pb.head
    f2_pos = mw @ f2_pb.head
    f4_pos = mw @ f4_pb.head
    f0_pos = mw @ f0_pb.head

    cur_fwd = (f2_pos - h_pos).normalized()
    cur_pinky = (f4_pos - f2_pos).normalized()
    cur_palm = (cur_fwd.cross(cur_pinky) if side_tag == "R" else cur_pinky.cross(cur_fwd)).normalized()
    # Positive rotation around (cur_fwd x cur_palm) curls cur_fwd directly INTO cur_palm for BOTH hands!
    curl_axis_w = cur_fwd.cross(cur_palm).normalized()

    for f_idx in (1, 2, 3, 4):
        if trigger_finger and f_idx == 1:
            mults = index_curl_mults if index_curl_mults is not None else (("", 0.50), ("1", 0.68), ("2", 0.45))
        else:
            mults = (("", 0.76), ("1", 0.96), ("2", 0.70))
        for seg, deg_mult in mults:
            bname = f"Bip01 {side_tag} Finger{f_idx}{seg}"
            pb = arm_obj.pose.bones.get(bname)
            if not pb:
                continue
            R_b = (mw @ pb.matrix).to_3x3()
            local_axis = (R_b.inverted() @ curl_axis_w).normalized()
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(local_axis, math.radians(curl_deg * deg_mult))

    # Thumb: tuck inward across palm/frame instead of sticking out into midair
    opp_vec = (f2_pos - f0_pos).normalized()
    inward_axis_w = (cur_fwd * 0.55 + opp_vec.cross(cur_palm).normalized() * 0.45).normalized()
    if side_tag == "L":
        inward_axis_w = -inward_axis_w
    thumb_curl_axis_w = curl_axis_w
    for seg, c_mult, i_mult in (("", 0.36, 0.55), ("1", 0.42, 0.35), ("2", 0.28, 0.15)):
        bname = f"Bip01 {side_tag} Finger0{seg}"
        pb = arm_obj.pose.bones.get(bname)
        if not pb:
            continue
        R_b = (mw @ pb.matrix).to_3x3()
        q_c = Quaternion((R_b.inverted() @ thumb_curl_axis_w).normalized(), math.radians(thumb_curl_deg * c_mult))
        q_i = Quaternion((R_b.inverted() @ inward_axis_w).normalized(), math.radians(thumb_inward_deg * i_mult))
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = pb.rotation_quaternion @ q_i @ q_c


def add_rocketbox_fp_arms(
    right_grip_g,
    right_hand_fwd_g,
    right_palm_in_g,
    right_elbow_g,
    left_grip_g,
    left_hand_fwd_g,
    left_palm_in_g,
    left_elbow_g,
    right_curl_deg: float = 78.0,
    left_curl_deg: float = 68.0,
    right_trigger_finger: bool = True,
    right_thumb_curl_deg: float = 44.0,
    right_thumb_inward_deg: float = 28.0,
    left_thumb_curl_deg: float = 48.0,
    left_thumb_inward_deg: float = 32.0,
    right_index_curl_mults=None,
):
    """Import Rocketbox courier arms, pose hands tightly on grips, strip body, and bake meshes."""
    before_objs = set(bpy.data.objects)
    before_mats = set(bpy.data.materials)

    bpy.ops.import_scene.fbx(filepath=FBX_PATH)
    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    new_mats = [m for m in bpy.data.materials if m not in before_mats]

    arm = next(o for o in new_objs if o.type == 'ARMATURE')
    mesh_obj = next(o for o in new_objs if o.type == 'MESH')

    # Rotate +180 deg around Z so character faces +Y in Blender (= -Z in Godot)
    # Shift character down & back so shoulders sit naturally below/behind weapon origin
    arm.rotation_euler.z += math.pi
    arm.location = dc.g2b(0.0, -1.48, 0.20)
    bpy.context.view_layer.update()

    # Setup matte PBR materials only for newly imported Rocketbox materials
    tex_files = [f for f in os.listdir(TEX_DIR) if f.lower().endswith((".tga", ".png", ".jpg"))]
    for mat in new_mats:
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Roughness"].default_value = 0.78
        if "specular ior level" in [inp.name.lower() for inp in bsdf.inputs]:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        col_f = brh._match_texture(tex_files, mat.name, "color")
        nor_f = brh._match_texture(tex_files, mat.name, "normal")
        if col_f:
            img = bpy.data.images.load(os.path.join(TEX_DIR, col_f), check_existing=True)
            brh._resize_image_if_large(img, 1024)
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = img
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if nor_f:
            n_img = bpy.data.images.load(os.path.join(TEX_DIR, nor_f), check_existing=True)
            n_img.colorspace_settings.name = 'Non-Color'
            brh._resize_image_if_large(n_img, 1024)
            n_tex = nt.nodes.new("ShaderNodeTexImage")
            n_tex.image = n_img
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.80
            nt.links.new(n_tex.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    # Keep forearm + hand + finger + lower-upper-arm vertices so sleeve extends cleanly off-screen
    vg_names = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    keep_v_indices = set()
    for v in mesh_obj.data.vertices:
        arm_w = 0.0
        for g in v.groups:
            bn = vg_names.get(g.group, "")
            if any(k in bn for k in ("UpperArm", "Forearm", "Hand", "Finger")):
                arm_w += g.weight
        if arm_w > 0.45:
            keep_v_indices.add(v.index)

    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bm.verts.ensure_lookup_table()
    to_del = [v for v in bm.verts if v.index not in keep_v_indices]
    bmesh.ops.delete(bm, geom=to_del, context='VERTS')
    bm.to_mesh(mesh_obj.data)
    bm.free()

    # Pose arms and curl fingers tightly!
    # Offset grip target slightly outward/back along palm normal so palm cups around grip
    pn_r = Vector(right_palm_in_g).normalized()
    pn_l = Vector(left_palm_in_g).normalized()
    fwd_r = Vector(right_hand_fwd_g).normalized()
    fwd_l = Vector(left_hand_fwd_g).normalized()
    r_target = (
        right_grip_g[0] - pn_r.x * 0.024 - fwd_r.x * 0.026,
        right_grip_g[1] - pn_r.y * 0.024 - fwd_r.y * 0.026,
        right_grip_g[2] - pn_r.z * 0.024 - fwd_r.z * 0.026,
    )
    l_target = (
        left_grip_g[0] - pn_l.x * 0.026 - fwd_l.x * 0.024,
        left_grip_g[1] - pn_l.y * 0.026 - fwd_l.y * 0.024,
        left_grip_g[2] - pn_l.z * 0.026 - fwd_l.z * 0.024,
    )
    _solve_2bone_blender(arm, "Bip01 R UpperArm", "Bip01 R Forearm", "Bip01 R Hand", r_target, right_elbow_g, right_hand_fwd_g, right_palm_in_g)
    _solve_2bone_blender(arm, "Bip01 L UpperArm", "Bip01 L Forearm", "Bip01 L Hand", l_target, left_elbow_g, left_hand_fwd_g, left_palm_in_g)
    _curl_fingers(
        arm,
        "R",
        curl_deg=right_curl_deg,
        trigger_finger=right_trigger_finger,
        thumb_curl_deg=right_thumb_curl_deg,
        thumb_inward_deg=right_thumb_inward_deg,
        index_curl_mults=right_index_curl_mults,
    )
    _curl_fingers(
        arm,
        "L",
        curl_deg=left_curl_deg,
        trigger_finger=False,
        thumb_curl_deg=left_thumb_curl_deg,
        thumb_inward_deg=left_thumb_inward_deg,
    )
    bpy.context.view_layer.update()

    # Bake Armature modifier and clean up rig
    bpy.ops.object.select_all(action='DESELECT')
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    for mod in list(mesh_obj.modifiers):
        if mod.type == 'ARMATURE':
            bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
    mesh_obj.name = "Courier_FP_Arms"
    bpy.data.objects.remove(arm, do_unlink=True)
    return mesh_obj
