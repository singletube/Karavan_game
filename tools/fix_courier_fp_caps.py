import os
import bpy
import bmesh
from mathutils import Vector

GLB_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\humans\human_courier.glb"


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GLB_PATH)

    # Remove stray unused Icosphere if present
    for obj in list(bpy.data.objects):
        if obj.name == "Icosphere" and obj.type == "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)
            print("Removed stray Icosphere")

    torso_obj = bpy.data.objects.get("Body_Torso_Legs")
    if torso_obj is None or torso_obj.type != "MESH":
        raise RuntimeError("Body_Torso_Legs mesh not found in human_courier.glb")

    # Create or get matte dark inner fabric material for neck/shoulder caps
    cap_mat = bpy.data.materials.get("NeckCapMat")
    if cap_mat is None:
        cap_mat = bpy.data.materials.new("NeckCapMat")
        cap_mat.use_nodes = True
        nodes = cap_mat.node_tree.nodes
        bsdf = nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.08, 0.075, 0.07, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.96
            bsdf.inputs["Metallic"].default_value = 0.0

    mat_idx = len(torso_obj.data.materials)
    torso_obj.data.materials.append(cap_mat)

    # Ensure Bip01 Spine2 vertex group exists
    spine2_vg = torso_obj.vertex_groups.get("Bip01 Spine2")
    if spine2_vg is None:
        for vg in torso_obj.vertex_groups:
            if "spine2" in vg.name.lower() or "spine1" in vg.name.lower():
                spine2_vg = vg
                break

    bm = bmesh.new()
    bm.from_mesh(torso_obj.data)
    bm.verts.ensure_lookup_table()
    bm.edges.ensure_lookup_table()

    # Find boundary edges in the neck collar (z > 1.46) and arm sockets (z > 1.20 and |x| > 0.13)
    visited_edges = set()
    loops = []

    def is_cap_vert(v: bmesh.types.BMVert) -> bool:
        wco = torso_obj.matrix_world @ v.co
        if wco.z > 1.44:
            return True
        if wco.z > 1.18 and abs(wco.x) > 0.125:
            return True
        return False

    for e in bm.edges:
        if not e.is_boundary or e in visited_edges:
            continue
        if not (is_cap_vert(e.verts[0]) and is_cap_vert(e.verts[1])):
            continue

        # Walk boundary loop
        loop_edges = []
        loop_verts = []
        curr_e = e
        curr_v = e.verts[0]
        safety = 0
        while curr_e is not None and curr_e not in visited_edges and safety < 256:
            safety += 1
            visited_edges.add(curr_e)
            loop_edges.append(curr_e)
            loop_verts.append(curr_v)
            next_v = curr_e.other_vert(curr_v)
            next_e = None
            for cand_e in next_v.link_edges:
                if cand_e.is_boundary and cand_e != curr_e and cand_e not in visited_edges:
                    if is_cap_vert(cand_e.verts[0]) and is_cap_vert(cand_e.verts[1]):
                        next_e = cand_e
                        break
            curr_e = next_e
            curr_v = next_v

        if len(loop_verts) >= 4:
            loops.append(loop_verts)

    print(f"Found {len(loops)} open collar/socket boundary loops to cap")

    new_vert_indices = []
    inv_world = torso_obj.matrix_world.inverted()

    for lv in loops:
        # Compute world-space centroid of the boundary loop
        center_w = Vector((0.0, 0.0, 0.0))
        for v in lv:
            center_w += torso_obj.matrix_world @ v.co
        center_w /= float(len(lv))

        # Offset slightly inward/downward so the cap sits recessed inside the collar/socket
        inward_w = Vector((0.0, 0.0, -0.014))
        if abs(center_w.x) > 0.125 and center_w.z <= 1.44:
            inward_w = Vector((-0.014 if center_w.x > 0 else 0.014, 0.0, -0.008))

        ring_verts = []
        for v in lv:
            v_w = torso_obj.matrix_world @ v.co
            inner_w = v_w.lerp(center_w, 0.25) + inward_w * 0.65
            nv = bm.verts.new(inv_world @ inner_w)
            ring_verts.append(nv)

        center_v = bm.verts.new(inv_world @ (center_w + inward_w))

        n = len(lv)
        for i in range(n):
            v0 = lv[i]
            v1 = lv[(i + 1) % n]
            r0 = ring_verts[i]
            r1 = ring_verts[(i + 1) % n]
            try:
                f_rim = bm.faces.new((v0, v1, r1, r0))
                f_rim.material_index = mat_idx
            except ValueError:
                pass
            try:
                f_cap = bm.faces.new((r0, r1, center_v))
                f_cap.material_index = mat_idx
            except ValueError:
                pass

    bm.verts.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(torso_obj.data)
    bm.free()

    # Assign Bip01 Spine2 weight 1.0 to newly added cap vertices (those without any group weights)
    if spine2_vg is not None:
        assigned = 0
        for v in torso_obj.data.vertices:
            if len(v.groups) == 0:
                spine2_vg.add([v.index], 1.0, "REPLACE")
                assigned += 1
        print(f"Assigned {assigned} cap vertices to {spine2_vg.name}")

    torso_obj.data.update()

    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        export_apply=False,
        export_animations=True,
        export_skins=True,
        export_materials="EXPORT",
    )
    print(f"Exported capped courier GLB to {GLB_PATH}")


if __name__ == "__main__":
    main()
