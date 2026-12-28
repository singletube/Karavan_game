# -*- coding: utf-8 -*-
"""Render First-Person Camera previews of fp_revolver.glb and fp_wasteland_ak.glb."""

import math
import os
import bpy
from mathutils import Vector

OUT_DIR = r"C:\Users\user\.gemini\antigravity\brain\648db63a-c814-40a9-817a-7195fe9a5e11"
WEAP_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\weapons_v2"

TESTS = [
    ("fp_revolver.glb", (0.16, -0.13, -0.40), "verify_fp_revolver.png"),
    ("fp_wasteland_ak.glb", (0.17, -0.14, -0.34), "verify_fp_ak.png"),
    ("fp_scrap_shotgun.glb", (0.17, -0.14, -0.34), "verify_fp_shotgun.png"),
    ("fp_scrap_sniper.glb", (0.18, -0.14, -0.34), "verify_fp_sniper.png"),
    ("fp_scrap_rpg.glb", (0.20, -0.15, -0.34), "verify_fp_rpg.png"),
    ("fp_chainsaw.glb", (0.16, -0.18, -0.44), "verify_fp_chainsaw.png"),
]


def render_one(glb_name: str, hip_pos_g, out_name: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.filepath = os.path.join(OUT_DIR, out_name)

    world = bpy.data.worlds.new("FPWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.35, 0.28, 0.20, 1.0)
    bg.inputs["Strength"].default_value = 1.1

    bpy.ops.import_scene.gltf(filepath=os.path.join(WEAP_DIR, glb_name))
    # Convert Godot hip_pos (x, y_up, z) -> Blender (x, -z, y)
    off_b = Vector((hip_pos_g[0], -hip_pos_g[2], hip_pos_g[1]))
    for o in bpy.data.objects:
        if o.parent is None:
            o.location += off_b

    sun_data = bpy.data.lights.new("FPSun", type='SUN')
    sun_data.energy = 3.0
    sun_obj = bpy.data.objects.new("FPSun", sun_data)
    sun_obj.rotation_euler = (math.radians(48), 0.0, math.radians(-35))
    scene.collection.objects.link(sun_obj)

    cam_data = bpy.data.cameras.new("FPCam")
    cam_data.lens_unit = 'FOV'
    cam_data.angle = math.radians(75.0)
    cam_data.clip_start = 0.01
    cam_obj = bpy.data.objects.new("FPCam", cam_data)
    cam_obj.location = (0.0, 0.0, 0.0)
    # Look toward +Y in Blender (= -Z in Godot) with +Z up
    cam_obj.rotation_euler = Vector((0.0, 1.0, 0.0)).to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)
    print("RENDERED:", scene.render.filepath)


def main():
    for glb_name, hip_pos_g, out_name in TESTS:
        render_one(glb_name, hip_pos_g, out_name)


if __name__ == "__main__":
    main()
