import math
import os
import bpy
import bmesh
from mathutils import Matrix, Euler, Vector

REVOLVER_GLB = r"c:\Users\user\Documents\идет-караван-из-ирана\models\weapons_v2\fp_revolver.glb"
WRENCH_GLB = r"c:\Users\user\Documents\идет-караван-из-ирана\models\loot\fp_wrench.glb"
OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\weapons_v2"


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, color: tuple, metallic: float = 0.0, roughness: float = 0.5, emission: tuple | None = None, emission_str: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color[:3], 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission is not None and emission_str > 0.0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (*emission[:3], 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_str
    return mat


def bm_box(bm: bmesh.types.BMesh, size: tuple, center: tuple = (0, 0, 0), rot: tuple = (0, 0, 0)) -> None:
    m = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)


def bm_cyl(bm: bmesh.types.BMesh, r1: float, r2: float, depth: float, segs: int = 16, center: tuple = (0, 0, 0), rot: tuple = (0, 0, 0)) -> None:
    m = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth, matrix=m)


def add_mesh_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_detailed_grenade(parent_empty: bpy.types.Object | None = None, scale_f: float = 1.0) -> list:
    m_iron = make_mat("GrenadeIron", (0.20, 0.25, 0.18), 0.78, 0.44)
    m_band = make_mat("GrenadeBand", (0.34, 0.26, 0.20), 0.72, 0.52)
    m_brass = make_mat("GrenadeBrass", (0.78, 0.60, 0.22), 0.92, 0.28)
    m_led = make_mat("GrenadeFuseLED", (1.0, 0.12, 0.08), 0.1, 0.2, (1.0, 0.15, 0.10), 3.8)

    # Ribbed cast-iron pineapple body
    bm_b = bmesh.new()
    bmesh.ops.create_uvsphere(bm_b, u_segments=18, v_segments=12, radius=0.048)
    for v in bm_b.verts:
        v.co.z *= 1.18
        # Pineapple fragmentation grooves
        ang = math.atan2(v.co.y, v.co.x)
        rib = 1.0 + 0.075 * math.sin(ang * 8.0) * math.cos(v.co.z * 55.0)
        v.co.x *= rib
        v.co.y *= rib
    bm_cyl(bm_b, 0.046, 0.050, 0.012, 18, (0, 0, -0.022))
    bm_cyl(bm_b, 0.050, 0.046, 0.012, 18, (0, 0, 0.022))
    obj_body = add_mesh_obj("ThrowGrenade", bm_b, m_iron)

    # Brass fuse head + curved safety lever
    bm_f = bmesh.new()
    bm_cyl(bm_f, 0.020, 0.017, 0.032, 14, (0, 0, 0.068))
    bm_box(bm_f, (0.012, 0.016, 0.058), (0.035, 0, 0.040), (0, math.radians(-16), 0))
    bm_box(bm_f, (0.026, 0.016, 0.008), (0.014, 0, 0.076), (0, math.radians(10), 0))
    obj_fuse = add_mesh_obj("GrenadeFuse", bm_f, m_brass)

    # PullRing (separate object so AnimationManager can animate/hide it on pin pull)
    bm_r = bmesh.new()
    segs = 16
    ring_r = 0.016
    tube_r = 0.0028
    for i in range(segs):
        a = i * (2.0 * math.pi / segs)
        cx = math.cos(a) * ring_r
        cz = math.sin(a) * ring_r
        bm_cyl(bm_r, tube_r, tube_r, 0.008, 8, (cx, 0, cz), (0, a, 0))
    obj_ring = add_mesh_obj("PullRing", bm_r, m_brass)
    obj_ring.location = (-0.024, 0.0, 0.070)

    # FuseLED (separate object for blinking emission)
    bm_l = bmesh.new()
    bmesh.ops.create_uvsphere(bm_l, u_segments=10, v_segments=8, radius=0.010)
    obj_led = add_mesh_obj("FuseLED", bm_l, m_led)
    obj_led.location = (0.0, 0.0, 0.086)

    # Steel fragmentation collar
    bm_c = bmesh.new()
    bm_cyl(bm_c, 0.052, 0.052, 0.010, 18, (0, 0, 0.0))
    obj_col = add_mesh_obj("GrenadeCollar", bm_c, m_band)

    all_parts = [obj_body, obj_fuse, obj_ring, obj_led, obj_col]
    if parent_empty is not None:
        for p in all_parts:
            if p != obj_body:
                p.parent = obj_body
        obj_body.parent = parent_empty
        obj_body.scale = (scale_f, scale_f, scale_f)
    else:
        for p in all_parts:
            p.scale = (scale_f, scale_f, scale_f)
    return all_parts


def keep_only_arm(arm_name: str) -> bpy.types.Object:
    bpy.ops.import_scene.gltf(filepath=REVOLVER_GLB)
    arm_obj = None
    for obj in list(bpy.data.objects):
        if obj.name == arm_name:
            arm_obj = obj
        else:
            bpy.data.objects.remove(obj, do_unlink=True)
    if arm_obj is None:
        raise RuntimeError(f"{arm_name} not found in {REVOLVER_GLB}")
    # Apply existing transform to mesh data so origin is clean
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return arm_obj


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)

    # 1. Standalone frag_grenade.glb (scale 1.65x so world grenade is clearly visible)
    reset_scene()
    build_detailed_grenade(None, 1.65)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "frag_grenade.glb"),
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )

    # 2. fp_grenade_arm.glb (Textured FP_Arm_L cradling ThrowGrenade at origin)
    reset_scene()
    arm_l = keep_only_arm("FP_Arm_L")
    # Shift so palm/finger cradle sits right at (0, 0, 0)
    arm_l.location = (0.015, 0.018, 0.035)
    arm_l.rotation_euler = (math.radians(-6.0), math.radians(-10.0), math.radians(12.0))
    root_g = bpy.data.objects.new("GrenadeArmRoot", None)
    bpy.context.collection.objects.link(root_g)
    arm_l.parent = root_g
    parts = build_detailed_grenade(root_g, 1.05)
    parts[0].location = (-0.010, 0.010, 0.018)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "fp_grenade_arm.glb"),
        export_format="GLB",
        export_apply=False,
        export_materials="EXPORT",
    )

    # 3. fp_pickup_arm.glb (Textured FP_Arm_L reaching forward-down)
    reset_scene()
    arm_p = keep_only_arm("FP_Arm_L")
    arm_p.location = (0.012, 0.016, 0.030)
    arm_p.rotation_euler = (math.radians(8.0), math.radians(-8.0), math.radians(6.0))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "fp_pickup_arm.glb"),
        export_format="GLB",
        export_apply=False,
        export_materials="EXPORT",
    )

    # 4. fp_repair_arm.glb (Textured FP_Arm_R gripping fp_wrench.glb)
    reset_scene()
    arm_r = keep_only_arm("FP_Arm_R")
    arm_r.location = (-0.012, 0.022, 0.032)
    arm_r.rotation_euler = (math.radians(-4.0), math.radians(8.0), math.radians(-8.0))
    bpy.ops.import_scene.gltf(filepath=WRENCH_GLB)
    for obj in bpy.data.objects:
        if obj != arm_r and obj.type == "MESH":
            # Position wrench in right hand grip, jaws pointing forward
            obj.location = (-0.018, -0.020, 0.012)
            obj.rotation_euler = (math.radians(78.0), math.radians(0.0), math.radians(-8.0))
            obj.scale = (1.12, 1.12, 1.12)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "fp_repair_arm.glb"),
        export_format="GLB",
        export_apply=False,
        export_materials="EXPORT",
    )

    print("Built frag_grenade.glb, fp_grenade_arm.glb, fp_pickup_arm.glb, fp_repair_arm.glb!")


if __name__ == "__main__":
    main()
