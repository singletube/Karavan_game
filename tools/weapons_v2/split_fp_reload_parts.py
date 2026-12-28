# -*- coding: utf-8 -*-
"""
Split Courier_FP_Arms into FP_Arm_L / FP_Arm_R and separate movable reload
meshes (MagPart on AK/Sniper/Revolver, ReloadShell on Shotgun) inside all 6
models/weapons_v2/fp_*.glb while preserving all baked Rocketbox & weapon PBR textures.
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT = r"c:\Users\user\Documents\идет-караван-из-ирана"
WEAPONS_DIR = os.path.join(ROOT, "models", "weapons_v2")
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"

sys.path.insert(0, os.path.join(ROOT, "tools", "dungeons"))
import dungeon_common as dc


def _set_origin_world(obj, world_pos: Vector) -> None:
    """Shift mesh vertices so object.location sits at world_pos without moving geometry in world space."""
    if obj.type != 'MESH':
        return
    mw_inv = obj.matrix_world.inverted()
    local_target = mw_inv @ world_pos
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.translate(bm, vec=-local_target, verts=bm.verts)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    obj.location = obj.matrix_world @ local_target


def _split_arms(arms_obj, left_grip: Vector, right_grip: Vector):
    """Split Courier_FP_Arms by connected mesh islands into FP_Arm_L and FP_Arm_R."""
    bm = bmesh.new()
    bm.from_mesh(arms_obj.data)
    bm.verts.ensure_lookup_table()

    visited = set()
    islands = []
    for v in bm.verts:
        if v.index in visited:
            continue
        stack = [v]
        visited.add(v.index)
        isl = []
        while stack:
            cur = stack.pop()
            isl.append(cur)
            for e in cur.link_edges:
                ov = e.other_vert(cur)
                if ov.index not in visited:
                    visited.add(ov.index)
                    stack.append(ov)
        islands.append(isl)

    mw = arms_obj.matrix_world
    left_indices = set()
    right_indices = set()
    for isl in islands:
        center = Vector((0.0, 0.0, 0.0))
        for v in isl:
            center += mw @ v.co
        center /= float(max(1, len(isl)))
        # Combine proximity to grip points with X side (left arm is X <= 0.01 & closer to left grip)
        d_l = (center - left_grip).length
        d_r = (center - right_grip).length
        is_left = (center.x < -0.04) or (center.x <= 0.03 and d_l < d_r)
        target_set = left_indices if is_left else right_indices
        for v in isl:
            target_set.add(v.index)
    bm.free()

    def _make_arm_copy(name: str, keep_set: set, origin_pt: Vector):
        bpy.ops.object.select_all(action='DESELECT')
        arms_obj.select_set(True)
        bpy.context.view_layer.objects.active = arms_obj
        bpy.ops.object.duplicate()
        cp = bpy.context.active_object
        cp.name = name
        bm_c = bmesh.new()
        bm_c.from_mesh(cp.data)
        bm_c.verts.ensure_lookup_table()
        to_del = [v for v in bm_c.verts if v.index not in keep_set]
        bmesh.ops.delete(bm_c, geom=to_del, context='VERTS')
        bm_c.to_mesh(cp.data)
        bm_c.free()
        cp.data.update()
        _set_origin_world(cp, origin_pt)
        return cp

    arm_l = _make_arm_copy("FP_Arm_L", left_indices, left_grip)
    arm_r = _make_arm_copy("FP_Arm_R", right_indices, right_grip)
    if len(arm_l.data.vertices) < 50 or len(arm_r.data.vertices) < 50:
        raise RuntimeError(f"Arm split failed: L={len(arm_l.data.vertices)}, R={len(arm_r.data.vertices)}")
    bpy.data.objects.remove(arms_obj, do_unlink=True)
    return arm_l, arm_r


def _extract_faces_to_new_obj(src_objs: list, pred_fn, new_name: str, origin_world: Vector):
    """Extract faces matching pred_fn(face_center_world) from src_objs and join them into new_name."""
    extracted = []
    for obj in src_objs:
        if obj is None or obj.type != 'MESH':
            continue
        mw = obj.matrix_world
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        sel_faces = [f for f in bm.faces if pred_fn(mw @ f.calc_center_median())]
        if not sel_faces:
            bm.free()
            continue

        # Build extracted mesh copy
        bm_ext = bmesh.new()
        uv_layer_src = bm.loops.layers.uv.active
        uv_layer_dst = bm_ext.loops.layers.uv.new("UVMap") if uv_layer_src else None
        vmap = {}
        for f in sel_faces:
            new_verts = []
            for v in f.verts:
                if v.index not in vmap:
                    vmap[v.index] = bm_ext.verts.new(v.co)
                new_verts.append(vmap[v.index])
            try:
                nf = bm_ext.faces.new(new_verts)
                nf.material_index = f.material_index
                nf.smooth = f.smooth
                if uv_layer_src and uv_layer_dst:
                    for ls, ld in zip(f.loops, nf.loops):
                        ld[uv_layer_dst].uv = ls[uv_layer_src].uv
            except ValueError:
                pass

        # Delete extracted faces from source
        bmesh.ops.delete(bm, geom=sel_faces, context='FACES')
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()

        ext_mesh = bpy.data.meshes.new(f"_{new_name}_mesh_{len(extracted)}")
        for mat in obj.data.materials:
            ext_mesh.materials.append(mat)
        bm_ext.to_mesh(ext_mesh)
        bm_ext.free()
        ext_obj = bpy.data.objects.new(f"_{new_name}_part_{len(extracted)}", ext_mesh)
        ext_obj.matrix_world = mw.copy()
        bpy.context.collection.objects.link(ext_obj)
        extracted.append(ext_obj)

    if not extracted:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in extracted:
        o.select_set(True)
    bpy.context.view_layer.objects.active = extracted[0]
    if len(extracted) > 1:
        bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = new_name
    _set_origin_world(res, origin_world)
    return res


def _add_reload_shell(left_grip: Vector):
    """Create a 12-gauge shotgun shell mesh at LeftGripPoint for Shotgun reload animation."""
    bm = bmesh.new()
    # Red hull + brass rim
    bm_hull = bmesh.new()
    bmesh.ops.create_cone(bm_hull, cap_ends=True, segments=14, radius1=0.0092, radius2=0.0092, depth=0.040)
    bmesh.ops.translate(bm_hull, vec=(0.0, 0.0, 0.006), verts=bm_hull.verts)
    bm_brass = bmesh.new()
    bmesh.ops.create_cone(bm_brass, cap_ends=True, segments=14, radius1=0.0098, radius2=0.0098, depth=0.013)
    bmesh.ops.translate(bm_brass, vec=(0.0, 0.0, -0.020), verts=bm_brass.verts)

    mesh = bpy.data.meshes.new("ReloadShell_Mesh")
    mat_red = bpy.data.objects.get("Shotgun_Shells")
    mat_brs = bpy.data.objects.get("Shotgun_Brass")
    if mat_red and mat_red.data.materials:
        mesh.materials.append(mat_red.data.materials[0])
    if mat_brs and mat_brs.data.materials:
        mesh.materials.append(mat_brs.data.materials[0])

    for f in bm_hull.faces:
        f.material_index = 0
        f.smooth = True
    for f in bm_brass.faces:
        f.material_index = 1 if len(mesh.materials) > 1 else 0
        f.smooth = True

    for src_bm in (bm_hull, bm_brass):
        vm = {v: bm.verts.new(v.co) for v in src_bm.verts}
        for f in src_bm.faces:
            nf = bm.faces.new([vm[v] for v in f.verts])
            nf.material_index = f.material_index
            nf.smooth = f.smooth
        src_bm.free()

    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("ReloadShell", mesh)
    obj.location = left_grip
    obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.collection.objects.link(obj)
    return obj


def process_weapon_glb(fname: str) -> None:
    path = os.path.join(WEAPONS_DIR, fname)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)

    # Remove dummy animation if present
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)
    for o in bpy.data.objects:
        if o.animation_data:
            o.animation_data_clear()

    lg_obj = bpy.data.objects.get("LeftGripPoint")
    rg_obj = bpy.data.objects.get("RightGripPoint")
    arms_obj = bpy.data.objects.get("Courier_FP_Arms")
    if not (lg_obj and rg_obj and arms_obj):
        raise RuntimeError(f"{fname}: missing grip points or Courier_FP_Arms")

    arm_l, arm_r = _split_arms(arms_obj, lg_obj.matrix_world.translation.copy(), rg_obj.matrix_world.translation.copy())

    mag_obj = None
    shell_obj = None
    if fname == "fp_wasteland_ak.glb":
        srcs = [bpy.data.objects.get("AK_Barrel"), bpy.data.objects.get("AK_Tape")]
        # In Blender world space after glTF import: X=gx, Y=-gz, Z=gy
        mag_obj = _extract_faces_to_new_obj(
            srcs,
            lambda p: p.z < 0.015 and 0.060 <= p.y <= 0.210,
            "MagPart",
            Vector((0.0, 0.100, 0.008)),
        )
    elif fname == "fp_scrap_sniper.glb":
        srcs = [bpy.data.objects.get("Sniper_Barrel")]
        mag_obj = _extract_faces_to_new_obj(
            srcs,
            lambda p: p.z < 0.018 and 0.015 <= p.y <= 0.115,
            "MagPart",
            Vector((0.0, 0.065, 0.015)),
        )
    elif fname == "fp_revolver.glb":
        srcs = [bpy.data.objects.get("Revolver_Brass")]
        mp = bpy.data.objects.get("MovingPart")
        mp_pos = mp.matrix_world.translation.copy() if mp else Vector((0.0, 0.053, 0.051))
        mag_obj = _extract_faces_to_new_obj(
            srcs,
            lambda p: abs(p.x) < 0.025 and 0.015 <= p.y <= 0.090 and 0.025 <= p.z <= 0.075,
            "MagPart",
            mp_pos,
        )
    elif fname == "fp_scrap_shotgun.glb":
        shell_obj = _add_reload_shell(lg_obj.matrix_world.translation.copy())

    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        export_materials='EXPORT',
        export_image_format='AUTO',
        export_yup=True,
        export_animations=False,
    )
    print(
        f"[SPLIT_OK] {fname} | L_verts={len(arm_l.data.vertices)} R_verts={len(arm_r.data.vertices)} "
        f"| MagPart={mag_obj is not None} ReloadShell={shell_obj is not None}"
    )


def render_split_preview(fname: str, out_png: str) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(WEAPONS_DIR, fname))

    bpy.ops.object.light_add(type='SUN', location=(2.0, -2.0, 3.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(40.0), 0.0, math.radians(25.0))

    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 20
    scene.render.resolution_x = 800
    scene.render.resolution_y = 520

    world = bpy.data.worlds.new("WeaponSplitWorld")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.28, 0.25, 0.22, 1.0)

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    scene.camera = cam
    cam.location = Vector((0.36, -0.34, 0.20))
    direction = Vector((0.0, 0.14, 0.02)) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    for f in (
        "fp_revolver.glb",
        "fp_wasteland_ak.glb",
        "fp_scrap_shotgun.glb",
        "fp_scrap_sniper.glb",
        "fp_scrap_rpg.glb",
        "fp_chainsaw.glb",
    ):
        process_weapon_glb(f)

    render_split_preview("fp_wasteland_ak.glb", os.path.join(ART_DIR, "verify_fp_ak_split.png"))
    render_split_preview("fp_revolver.glb", os.path.join(ART_DIR, "verify_fp_revolver_split.png"))
    print("ALL_FP_WEAPONS_SPLIT_OK")
