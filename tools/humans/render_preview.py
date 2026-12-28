# -*- coding: utf-8 -*-
"""Render front-facing visual verification image of all 5 Rocketbox humans."""

import math
import os
import bpy
from mathutils import Vector

OUT_IMG = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11\verify_humans_front.png"
MODELS_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\humans"
NAMES = ["human_courier.glb", "human_commander.glb", "human_mechanic.glb", "human_trader.glb", "human_traveler.glb"]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 640
    scene.render.filepath = OUT_IMG

    # World lighting
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.28, 0.25, 0.22, 1.0)
    bg.inputs["Strength"].default_value = 1.2

    for i, fname in enumerate(NAMES):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS_DIR, fname))
        new_objs = [o for o in bpy.data.objects if o not in before]
        roots = [o for o in new_objs if o.parent is None]
        x_off = (i - 2.0) * 1.15
        for r in roots:
            r.location.x = x_off
        # Play Idle frame 1
        for o in new_objs:
            if o.type == 'ARMATURE' and o.animation_data and o.animation_data.nla_tracks:
                for tr in o.animation_data.nla_tracks:
                    if tr.name == "Idle":
                        o.animation_data.action = tr.strips[0].action
                        break
    scene.frame_set(1)
    bpy.context.view_layer.update()

    # Key sun light from front-right (+Y in Blender is front, wait: glTF +Y up -> imported to Blender -Y front!)
    # Let's check: when glTF (-Z forward) is re-imported into Blender, -Z in glTF becomes +Y in Blender!
    # So front of characters is +Y in Blender; place camera at +Y looking toward (0,0,0.95)
    sun_data = bpy.data.lights.new("KeySun", type='SUN')
    sun_data.energy = 3.2
    sun_obj = bpy.data.objects.new("KeySun", sun_data)
    sun_obj.location = (3.0, 5.0, 5.0)
    sun_obj.rotation_euler = (math.radians(55), 0.0, math.radians(150))
    scene.collection.objects.link(sun_obj)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 38
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    cam_obj.location = (0.0, 6.4, 1.05)
    direction = Vector((0.0, 0.0, 0.92)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)
    print("RENDERED:", OUT_IMG)

    # Render side-view Walk + Run stride check for courier
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 640
    side_img = os.path.join(os.path.dirname(OUT_IMG), "verify_humans_walk_side.png")
    scene.render.filepath = side_img

    world = bpy.data.worlds.new("SideWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.28, 0.25, 0.22, 1.0)
    bg.inputs["Strength"].default_value = 1.2

    for idx, (anim_name, frame_num, y_off) in enumerate((("Walk", 9, -0.75), ("Run", 6, 0.75))):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS_DIR, "human_courier.glb"))
        new_objs = [o for o in bpy.data.objects if o not in before]
        for r in [o for o in new_objs if o.parent is None]:
            r.location.y = y_off
        for o in new_objs:
            if o.type == 'ARMATURE' and o.animation_data and o.animation_data.nla_tracks:
                for tr in o.animation_data.nla_tracks:
                    if tr.name == anim_name:
                        o.animation_data.action = tr.strips[0].action
                        break
        scene.frame_set(frame_num)
        bpy.context.view_layer.update()

    sun_data = bpy.data.lights.new("SideSun", type='SUN')
    sun_data.energy = 3.2
    sun_obj = bpy.data.objects.new("SideSun", sun_data)
    sun_obj.rotation_euler = (math.radians(45), 0.0, math.radians(-35))
    scene.collection.objects.link(sun_obj)

    cam_data = bpy.data.cameras.new("SideCam")
    cam_data.lens = 38
    cam_obj = bpy.data.objects.new("SideCam", cam_data)
    cam_obj.location = (4.2, 0.0, 1.0)
    cam_obj.rotation_euler = (Vector((0.0, 0.0, 0.92)) - cam_obj.location).to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    bpy.ops.render.render(write_still=True)
    print("RENDERED:", side_img)


if __name__ == "__main__":
    main()
