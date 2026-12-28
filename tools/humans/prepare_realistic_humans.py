# -*- coding: utf-8 -*-
"""
Prepare Realistic Human Survivor Template from `models/humans/soldier_base.glb` (Mixamo Soldier).
Outputs `models/humans/human_survivor_template.glb` with:
- `Body_Main` (torso, arms, hands, legs, boots — preserving original PBR textures & weights)
- `Body_Head` (head + helmet + visor — hidden/shadow-only in 1st-person)
- Real mocap `Idle`, `Walk`, `Run` animations + synthesized `Wave` and `Kick`
- Modular tactical/post-apoc attachment slots (`Slot_Back_Rucksack`, `Slot_Back_Rifle`,
  `Slot_Back_Radio`, `Slot_Head_Goggles`, `Slot_Prop_Wrench`, `Slot_Prop_StaffLantern`)
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

ROOT = r"c:\Users\user\Documents\идет-караван-из-ирана"
SOLDIER_GLB = os.path.join(ROOT, "models", "humans", "soldier_base.glb")
OUT_GLB = os.path.join(ROOT, "models", "humans", "human_survivor_template.glb")
PBR_DIR = os.path.join(ROOT, "assets", "textures", "pbr_cc0")
WEAP_DIR = os.path.join(ROOT, "models", "weapons")


def make_cc0_mat(name: str, slug: str, tint=(1.0, 1.0, 1.0), metallic: float = 0.25, rough_mult: float = 1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    diff_p = os.path.join(PBR_DIR, f"{slug}_diff.png")
    nor_p = os.path.join(PBR_DIR, f"{slug}_nor_gl.png")
    rough_p = os.path.join(PBR_DIR, f"{slug}_rough.png")

    if os.path.exists(diff_p):
        img = bpy.data.images.load(diff_p, check_existing=True)
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        if tint != (1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = 'RGBA'
            mix.blend_type = 'MULTIPLY'
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = (*tint[:3], 1.0)
            nt.links.new(tex.outputs["Color"], mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint[:3], 1.0)

    if os.path.exists(rough_p):
        r_img = bpy.data.images.load(rough_p, check_existing=True)
        r_img.colorspace_settings.name = 'Non-Color'
        r_tex = nt.nodes.new("ShaderNodeTexImage")
        r_tex.image = r_img
        if abs(rough_mult - 1.0) > 0.01:
            math_n = nt.nodes.new("ShaderNodeMath")
            math_n.operation = 'MULTIPLY'
            math_n.use_clamp = True
            math_n.inputs[1].default_value = rough_mult
            nt.links.new(r_tex.outputs["Color"], math_n.inputs[0])
            nt.links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(r_tex.outputs["Color"], bsdf.inputs["Roughness"])

    if os.path.exists(nor_p):
        n_img = bpy.data.images.load(nor_p, check_existing=True)
        n_img.colorspace_settings.name = 'Non-Color'
        n_tex = nt.nodes.new("ShaderNodeTexImage")
        n_tex.image = n_img
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 1.0
        nt.links.new(n_tex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def box_uv(obj, scale: float = 2.0):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x * scale, co.y * scale)
            elif ax >= ay and ax >= az:
                loop[uv_layer].uv = (co.y * scale, co.z * scale)
            else:
                loop[uv_layer].uv = (co.x * scale, co.z * scale)
    bm.to_mesh(mesh)
    bm.free()


def bind_slot_to_armature(obj, rig_obj, bone_name: str):
    obj.parent = rig_obj
    obj.matrix_parent_inverse = rig_obj.matrix_world.inverted()
    obj.vertex_groups.clear()
    vg = obj.vertex_groups.new(name=bone_name)
    vg.add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    mod = obj.modifiers.new("Armature", 'ARMATURE')
    mod.object = rig_obj
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def make_slot_box(name: str, center_w, size_w, rot_deg, mat, rig_obj, bone_name: str):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center_w)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size_w
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    box_uv(obj, 2.5)
    obj.data.materials.append(mat)
    return bind_slot_to_armature(obj, rig_obj, bone_name)


def make_slot_cyl(name: str, p0, p1, r0: float, r1: float, segs: int, mat, rig_obj, bone_name: str):
    v0, v1 = Vector(p0), Vector(p1)
    dv = v1 - v0
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r0, radius2=r1, depth=dv.length, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = dv.normalized().to_track_quat('Z', 'Y').to_euler()
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    box_uv(obj, 2.5)
    obj.data.materials.append(mat)
    return bind_slot_to_armature(obj, rig_obj, bone_name)


def join_parts(slot_name: str, parts, rig_obj, bone_name: str):
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = slot_name
    joined.parent = rig_obj
    joined.matrix_parent_inverse = rig_obj.matrix_world.inverted()
    if not any(m.type == 'ARMATURE' for m in joined.modifiers):
        mod = joined.modifiers.new("Armature", 'ARMATURE')
        mod.object = rig_obj
    return joined


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SOLDIER_GLB)

    # Remove stray Icosphere from Three.js Soldier.glb
    for obj in list(bpy.data.objects):
        if obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)

    rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    body_src = bpy.data.objects.get("vanguard_Mesh")
    visor_src = bpy.data.objects.get("vanguard_visor")

    # Verify facing direction in Idle frame 1
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()
    foot_b = rig.pose.bones["mixamorig:LeftFoot"]
    toe_b = rig.pose.bones["mixamorig:LeftToeBase"]
    foot_w = rig.matrix_world @ foot_b.head
    toe_w = rig.matrix_world @ toe_b.head
    print(f"[CHECK] Soldier Blender world: foot_y={foot_w.y:.3f}, toe_y={toe_w.y:.3f} (toe < foot means -Y Blender -> +Z glTF)")

    # Split vanguard_Mesh into Body_Head and Body_Main by Head/Neck bone weights
    head_vg_names = {"mixamorig:Head", "mixamorig:Neck"}
    vg_idx_to_name = {vg.index: vg.name for vg in body_src.vertex_groups}

    def is_head_vert(v) -> bool:
        hw = 0.0
        for g in v.groups:
            if vg_idx_to_name.get(g.group, "") in head_vg_names:
                hw += g.weight
        return hw > 0.45

    head_v_indices = {v.index for v in body_src.data.vertices if is_head_vert(v)}

    # Duplicate for Body_Head
    bpy.ops.object.select_all(action='DESELECT')
    body_src.select_set(True)
    bpy.context.view_layer.objects.active = body_src
    bpy.ops.object.duplicate()
    head_obj = bpy.context.active_object
    head_obj.name = "Body_Head"

    bm_h = bmesh.new()
    bm_h.from_mesh(head_obj.data)
    bm_h.verts.ensure_lookup_table()
    del_verts_h = [v for v in bm_h.verts if v.index not in head_v_indices]
    bmesh.ops.delete(bm_h, geom=del_verts_h, context='VERTS')
    bm_h.to_mesh(head_obj.data)
    bm_h.free()

    # Merge vanguard_visor into Body_Head so helmet+visor hide together in FP
    if visor_src:
        bpy.ops.object.select_all(action='DESELECT')
        head_obj.select_set(True)
        visor_src.select_set(True)
        bpy.context.view_layer.objects.active = head_obj
        bpy.ops.object.join()

    # Keep non-head vertices in Body_Main
    body_src.name = "Body_Main"
    bm_m = bmesh.new()
    bm_m.from_mesh(body_src.data)
    bm_m.verts.ensure_lookup_table()
    del_verts_m = [v for v in bm_m.verts if v.index in head_v_indices]
    bmesh.ops.delete(bm_m, geom=del_verts_m, context='VERTS')
    bm_m.to_mesh(body_src.data)
    bm_m.free()

    # Ensure Idle is non-TPose and check joint world positions in Idle
    if "Idle" in bpy.data.actions:
        rig.animation_data.action = bpy.data.actions["Idle"]
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    # Synthesize Kick (16f) and Wave (48f) actions from Idle frame-1 pose
    if "Idle" in bpy.data.actions:
        rig.animation_data.action = bpy.data.actions["Idle"]
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    idle_pose_basis = {pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones}

    def create_action_from_idle(new_name: str):
        act = bpy.data.actions.new(new_name)
        rig.animation_data.action = act
        for pb in rig.pose.bones:
            pb.matrix_basis = idle_pose_basis[pb.name].copy()
            pb.keyframe_insert(data_path="rotation_quaternion", frame=1)
        return act

    def key_bone_rot(bname: str, frame: int, euler_deg=(0.0, 0.0, 0.0)):
        pb = rig.pose.bones.get(bname)
        if not pb:
            return
        base_m = idle_pose_basis[bname]
        delta_q = Euler(tuple(math.radians(a) for a in euler_deg), 'XYZ').to_quaternion()
        pb.matrix_basis = base_m.copy()
        pb.rotation_quaternion = pb.rotation_quaternion @ delta_q
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        pb.matrix_basis = base_m.copy()

    # Wave action for Traveler NPC
    act_wave = create_action_from_idle("Wave")
    for f, s1 in ((12, 1.0), (24, 0.0), (36, -1.0), (48, 0.0)):
        key_bone_rot("mixamorig:RightArm", f, (-25.0, 0.0, -75.0 + 12.0 * s1))
        key_bone_rot("mixamorig:RightForeArm", f, (-45.0, 0.0, -25.0 + 22.0 * s1))
        key_bone_rot("mixamorig:Head", f, (0.0, 8.0 * s1, 0.0))

    # Kick action for Player melee
    act_kick = create_action_from_idle("Kick")
    for f, thigh_x, shin_x in ((5, -65.0, 75.0), (9, -85.0, 8.0), (16, 0.0, 0.0)):
        key_bone_rot("mixamorig:RightUpLeg", f, (thigh_x, 0.0, 0.0))
        key_bone_rot("mixamorig:RightLeg", f, (shin_x, 0.0, 0.0))

    # Remove TPose so it never gets picked accidentally
    if "TPose" in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions["TPose"], do_unlink=True)

    # Restore Idle as active action
    if "Idle" in bpy.data.actions:
        rig.animation_data.action = bpy.data.actions["Idle"]
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    # Compute Spine2, Head, RightHand world positions in Idle for attachment slots
    spine2_w = rig.matrix_world @ rig.pose.bones["mixamorig:Spine2"].head
    head_w = rig.matrix_world @ rig.pose.bones["mixamorig:Head"].head
    rhand_w = rig.matrix_world @ rig.pose.bones["mixamorig:RightHand"].head

    mat_pack = make_cc0_mat("Slot_Mat_Pack", "green_metal_rust", tint=(0.45, 0.44, 0.36), metallic=0.15, rough_mult=1.15)
    mat_steel = make_cc0_mat("Slot_Mat_Steel", "metal_plate_02", tint=(0.55, 0.56, 0.58), metallic=0.85, rough_mult=0.85)
    mat_rust = make_cc0_mat("Slot_Mat_Rust", "rusty_metal_04", tint=(0.65, 0.52, 0.45), metallic=0.65, rough_mult=0.95)
    mat_glow = bpy.data.materials.new("Slot_Mat_LanternGlow")
    mat_glow.use_nodes = True
    bsdf_g = mat_glow.node_tree.nodes["Principled BSDF"]
    bsdf_g.inputs["Base Color"].default_value = (1.0, 0.78, 0.35, 1.0)
    bsdf_g.inputs["Emission Color"].default_value = (1.0, 0.72, 0.25, 1.0)
    bsdf_g.inputs["Emission Strength"].default_value = 3.5

    # Slot_Back_Rucksack
    ruck_main = make_slot_box("RuckMain", spine2_w + Vector((0.0, 0.18, 0.04)), (0.28, 0.15, 0.36), (0, 0, 0), mat_pack, rig, "mixamorig:Spine2")
    ruck_flap = make_slot_box("RuckFlap", spine2_w + Vector((0.0, 0.20, 0.19)), (0.29, 0.16, 0.09), (0, 0, 0), mat_rust, rig, "mixamorig:Spine2")
    ruck_roll = make_slot_cyl("RuckRoll", spine2_w + Vector((-0.15, 0.20, 0.25)), spine2_w + Vector((0.15, 0.20, 0.25)), 0.055, 0.055, 12, mat_pack, rig, "mixamorig:Spine2")
    join_parts("Slot_Back_Rucksack", [ruck_main, ruck_flap, ruck_roll], rig, "mixamorig:Spine2")

    # Slot_Back_Radio
    rad_box = make_slot_box("RadBox", spine2_w + Vector((0.0, 0.17, 0.05)), (0.22, 0.11, 0.28), (0, 0, 0), mat_steel, rig, "mixamorig:Spine2")
    rad_ant = make_slot_cyl("RadAnt", spine2_w + Vector((0.08, 0.18, 0.18)), spine2_w + Vector((0.10, 0.20, 0.72)), 0.006, 0.003, 8, mat_steel, rig, "mixamorig:Spine2")
    join_parts("Slot_Back_Radio", [rad_box, rad_ant], rig, "mixamorig:Spine2")

    # Slot_Back_Rifle
    rif_body = make_slot_box("RifBody", spine2_w + Vector((0.02, 0.15, 0.06)), (0.04, 0.08, 0.44), (0, 48, 0), mat_steel, rig, "mixamorig:Spine2")
    rif_bar = make_slot_cyl("RifBar", spine2_w + Vector((-0.14, 0.15, -0.06)), spine2_w + Vector((0.22, 0.15, 0.34)), 0.015, 0.012, 8, mat_rust, rig, "mixamorig:Spine2")
    join_parts("Slot_Back_Rifle", [rif_body, rif_bar], rig, "mixamorig:Spine2")

    # Slot_Head_Goggles
    gog_l = make_slot_cyl("GogL", head_w + Vector((0.036, -0.10, 0.14)), head_w + Vector((0.036, -0.125, 0.14)), 0.022, 0.020, 12, mat_steel, rig, "mixamorig:Head")
    gog_r = make_slot_cyl("GogR", head_w + Vector((-0.036, -0.10, 0.14)), head_w + Vector((-0.036, -0.125, 0.14)), 0.022, 0.020, 12, mat_steel, rig, "mixamorig:Head")
    gog_strap = make_slot_box("GogStrap", head_w + Vector((0.0, 0.0, 0.14)), (0.18, 0.20, 0.028), (0, 0, 0), mat_pack, rig, "mixamorig:Head")
    join_parts("Slot_Head_Goggles", [gog_l, gog_r, gog_strap], rig, "mixamorig:Head")

    # Slot_Prop_Wrench
    wr_handle = make_slot_cyl("WrenchHandle", rhand_w + Vector((0.0, -0.04, -0.06)), rhand_w + Vector((0.0, -0.34, 0.18)), 0.016, 0.014, 8, mat_rust, rig, "mixamorig:RightHand")
    wr_jaw = make_slot_box("WrenchJaw", rhand_w + Vector((0.0, -0.35, 0.20)), (0.04, 0.08, 0.05), (30, 0, 0), mat_steel, rig, "mixamorig:RightHand")
    join_parts("Slot_Prop_Wrench", [wr_handle, wr_jaw], rig, "mixamorig:RightHand")

    # Slot_Prop_StaffLantern
    lhand_w = rig.matrix_world @ rig.pose.bones["mixamorig:LeftHand"].head
    st_pole = make_slot_cyl("StaffPole", lhand_w + Vector((0.02, -0.06, -0.82)), lhand_w + Vector((0.02, -0.06, 0.72)), 0.018, 0.016, 8, mat_rust, rig, "mixamorig:LeftHand")
    st_lamp = make_slot_cyl("StaffLamp", lhand_w + Vector((0.02, -0.14, 0.56)), lhand_w + Vector((0.02, -0.14, 0.72)), 0.048, 0.040, 8, mat_glow, rig, "mixamorig:LeftHand")
    join_parts("Slot_Prop_StaffLantern", [st_pole, st_lamp], rig, "mixamorig:LeftHand")

    # Export GLB with NLA strips
    for act in bpy.data.actions:
        tr = rig.animation_data.nla_tracks.new()
        tr.name = act.name
        st = tr.strips.new(act.name, int(act.frame_range[0]), act)
        st.name = act.name
    rig.animation_data.action = None

    print(f"Exporting {OUT_GLB} (actions={[a.name for a in bpy.data.actions]})...")
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format='GLB',
        export_animations=True,
        export_animation_mode='NLA_TRACKS',
        export_nla_strips=True,
        export_yup=True,
    )
    print("REALISTIC HUMAN TEMPLATE EXPORTED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
