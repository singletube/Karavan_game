import os
import sys
import math
import random
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import dungeon_common as dc

OUT_DIR = r"c:\Users\user\Documents\идет-караван-из-ирана\models\props"


def _fbm3(p: Vector, seed: float) -> float:
    """3-octave trigonometric fBM for organic rock surface micro-relief."""
    s = 0.0
    amp = 0.5
    freq = 1.0
    for i in range(3):
        px = p.x * freq + seed * (i + 1) * 1.37
        py = p.y * freq + seed * (i + 2) * 2.11
        pz = p.z * freq + seed * (i + 3) * 0.79
        val = math.sin(px * 1.7 + math.cos(py * 1.3)) * math.cos(pz * 1.5 + math.sin(px * 0.9))
        s += amp * val
        amp *= 0.5
        freq *= 2.07
    return s


def _sculpt_rock_bmesh(
    seed: int,
    radii_g=(2.1, 1.25, 1.7),
    subdivs: int = 4,
    num_planes: int = 12,
    strata_freq: float = 7.0,
    strata_amp: float = 0.055,
    flat_top: bool = False,
    bury_bottom_g: float = -0.45,
) -> bmesh.types.BMesh:
    """Sculpt an organic faceted sedimentary desert rock in Blender coords."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivs, radius=1.0)

    # Generate random cleavage planes for angular geological facets
    planes = []
    for i in range(num_planes):
        theta = rng.uniform(0.0, math.tau)
        # Bias planes away from pure bottom so base stays grounded
        z_dir = rng.uniform(-0.35, 0.95)
        r_xy = math.sqrt(max(0.0, 1.0 - z_dir * z_dir))
        n = Vector((math.cos(theta) * r_xy, math.sin(theta) * r_xy, z_dir)).normalized()
        d = rng.uniform(0.62, 0.88)
        planes.append((n, d))

    if flat_top:
        planes.append((Vector((0.0, 0.0, 1.0)), rng.uniform(0.58, 0.72)))

    rx, ry_g, rz = radii_g  # Godot X, Y(up), Z
    seed_f = float(seed) * 0.37

    for v in bm.verts:
        p = v.co.copy()  # unit sphere in Blender space (Z-up)

        # Soft cleavage plane cuts
        for n, d in planes:
            proj = p.dot(n)
            if proj > d:
                excess = proj - d
                # Smoothly flatten toward plane with slight bevel
                p -= n * (excess * 0.78)

        # Sedimentary strata horizontal grooves (Blender Z is vertical)
        strata_wave = math.sin(p.z * strata_freq + math.sin(p.x * 1.6 + p.y * 1.4) * 1.1)
        strata_indent = 1.0 - strata_amp * (0.5 + 0.5 * strata_wave)
        p.x *= strata_indent
        p.y *= strata_indent

        # Organic fBM craggy relief
        n_disp = _fbm3(p * 2.2, seed_f) * 0.14
        p += p.normalized() * n_disp

        # Scale to Godot dimensions mapped to Blender (X, Z_depth, Y_up)
        bx = p.x * rx
        by = p.y * rz
        bz = p.z * ry_g

        # Flare and bury base skirt so rock sits naturally in sand dunes
        if bz < 0.0:
            flare = 1.0 + min(0.32, abs(bz) * 0.28)
            bx *= flare
            by *= flare
            bz = max(bury_bottom_g, bz * 0.75 - 0.12)
        else:
            bz += 0.18 * ry_g * 0.3

        v.co = Vector((bx, by, bz))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    return bm


def _finalize_rock_obj(name: str, bm: bmesh.types.BMesh, center_g, rot_deg_g, mat, uv_tile: float = 2.4, dust_tint=(0.86, 0.74, 0.58)):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    # Smooth shading gives crisp normals with normal map + faceted geometry
    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = dc.g2b(center_g[0], center_g[1], center_g[2])
    if rot_deg_g != (0.0, 0.0, 0.0):
        obj.rotation_euler = dc.rot_g2b(rot_deg_g[0], rot_deg_g[1], rot_deg_g[2])
    obj.data.materials.append(mat)

    dc.apply_box_uv(obj, uv_tile)
    dc.paint_weathering(obj, base_tint=dust_tint, ground_ao=True)
    return obj


def build_desert_rock_1():
    """Wind-eroded layered sandstone outcrop (~4.2m wide x 2.3m tall)."""
    dc.clear_scene()
    mat = dc.make_pbr_mat("Sandstone_Outcrop", "red_canyon_rock.png", tint=(0.88, 0.74, 0.58), roughness=0.92)
    bm = _sculpt_rock_bmesh(seed=101, radii_g=(2.15, 1.35, 1.75), subdivs=4, num_planes=13, strata_freq=8.5, strata_amp=0.07)
    _finalize_rock_obj("DesertRock1", bm, (0.0, 0.55, 0.0), (0.0, 0.0, 0.0), mat, uv_tile=2.5, dust_tint=(0.88, 0.78, 0.64))
    dc.export_glb(os.path.join(OUT_DIR, "desert_rock_1.glb"))


def build_desert_rock_2():
    """Angular fractured red-canyon boulder cluster (main monolith + 2 side boulders)."""
    dc.clear_scene()
    mat_main = dc.make_pbr_mat("Canyon_Rock_Main", "red_canyon_rock.png", tint=(0.84, 0.60, 0.46), roughness=0.90)
    mat_sub = dc.make_pbr_mat("Canyon_Rock_Sub", "ancient_temple_stone.png", tint=(0.82, 0.68, 0.52), roughness=0.92)

    bm1 = _sculpt_rock_bmesh(seed=202, radii_g=(1.75, 1.65, 1.55), subdivs=4, num_planes=14, strata_freq=6.0, strata_amp=0.045)
    _finalize_rock_obj("BoulderMain", bm1, (0.0, 0.70, 0.0), (4.0, 15.0, -6.0), mat_main, uv_tile=2.3, dust_tint=(0.85, 0.70, 0.56))

    bm2 = _sculpt_rock_bmesh(seed=203, radii_g=(1.20, 0.95, 1.15), subdivs=3, num_planes=11, strata_freq=7.0, strata_amp=0.04)
    _finalize_rock_obj("BoulderSideA", bm2, (-1.45, 0.35, 0.55), (-8.0, 48.0, 10.0), mat_main, uv_tile=2.1, dust_tint=(0.82, 0.68, 0.55))

    bm3 = _sculpt_rock_bmesh(seed=204, radii_g=(0.95, 0.72, 0.88), subdivs=3, num_planes=10, strata_freq=5.5, strata_amp=0.04)
    _finalize_rock_obj("BoulderSideB", bm3, (1.30, 0.25, -0.60), (6.0, -35.0, -8.0), mat_sub, uv_tile=2.0, dust_tint=(0.84, 0.72, 0.58))

    dc.export_glb(os.path.join(OUT_DIR, "desert_rock_2.glb"))


def build_desert_rock_3():
    """Low flat-topped desert mesa slab with horizontal strata."""
    dc.clear_scene()
    mat = dc.make_pbr_mat("Mesa_Slab", "red_canyon_rock.png", tint=(0.86, 0.70, 0.52), roughness=0.93)
    bm = _sculpt_rock_bmesh(seed=305, radii_g=(2.40, 1.05, 1.95), subdivs=4, num_planes=11, strata_freq=10.5, strata_amp=0.08, flat_top=True)
    _finalize_rock_obj("MesaSlab", bm, (0.0, 0.42, 0.0), (0.0, 0.0, 0.0), mat, uv_tile=2.6, dust_tint=(0.88, 0.76, 0.62))
    dc.export_glb(os.path.join(OUT_DIR, "desert_rock_3.glb"))


def build_rockfall_cluster():
    """Natural roadblock rockfall (5 interlocking sculpted boulders + splintered timber beam)."""
    dc.clear_scene()
    mat_rock = dc.make_pbr_mat("Rockfall_Stone", "red_canyon_rock.png", tint=(0.80, 0.62, 0.48), roughness=0.92)
    mat_rock_alt = dc.make_pbr_mat("Rockfall_Alt", "ancient_temple_stone.png", tint=(0.76, 0.66, 0.54), roughness=0.92)
    mat_wood = dc.make_pbr_mat("Rockfall_Timber", "walnut_wood.png", tint=(0.68, 0.56, 0.44), roughness=0.90)

    specs = [
        (401, (1.45, 1.15, 1.15), (-1.25, 0.68, 0.05), (10.0, 22.0, -8.0), mat_rock),
        (402, (1.35, 1.05, 1.10), (1.30, 0.62, 0.18), (-8.0, -32.0, 12.0), mat_rock_alt),
        (403, (1.05, 0.85, 0.95), (0.05, 0.50, -0.25), (14.0, 12.0, 6.0), mat_rock),
        (404, (0.80, 0.62, 0.75), (-2.15, 0.34, -0.35), (-6.0, 60.0, -10.0), mat_rock_alt),
        (405, (0.75, 0.58, 0.70), (2.10, 0.32, -0.30), (8.0, -50.0, 8.0), mat_rock),
    ]
    for idx, (sd, rad, pos, rot, m) in enumerate(specs):
        bm = _sculpt_rock_bmesh(seed=sd, radii_g=rad, subdivs=3, num_planes=11, strata_freq=6.5, strata_amp=0.05, bury_bottom_g=-0.25)
        _finalize_rock_obj(f"RockfallBoulder_{idx}", bm, pos, rot, m, uv_tile=2.0, dust_tint=(0.82, 0.72, 0.60))

    # Wedged broken wooden pole across the rockfall
    bm_pole = bmesh.new()
    bmesh.ops.create_cone(bm_pole, cap_ends=True, cap_tris=False, segments=10, radius1=0.14, radius2=0.13, depth=3.9)
    _finalize_rock_obj("WedgedTimber", bm_pole, (0.0, 0.95, 0.10), (14.0, 72.0, 76.0), mat_wood, uv_tile=1.4)

    dc.export_glb(os.path.join(OUT_DIR, "rockfall_cluster.glb"))


def build_stone_cairn():
    """Natural stacked sandstone cairn (5 organically sculpted flat stones + 5 base pebbles)."""
    dc.clear_scene()
    mat = dc.make_pbr_mat("Cairn_Stone", "red_canyon_rock.png", tint=(0.82, 0.68, 0.54), roughness=0.92)

    layers = [
        (501, (0.58, 0.18, 0.52), (0.00, 0.15, 0.00), (2.0, 12.0, -2.0)),
        (502, (0.48, 0.16, 0.44), (0.03, 0.42, -0.02), (-3.0, -24.0, 4.0)),
        (503, (0.38, 0.14, 0.35), (-0.02, 0.66, 0.02), (3.0, 35.0, -3.0)),
        (504, (0.28, 0.12, 0.26), (0.02, 0.87, -0.01), (-2.0, -12.0, 3.0)),
        (505, (0.19, 0.12, 0.18), (-0.01, 1.07, 0.01), (4.0, 55.0, -2.0)),
    ]
    for idx, (sd, rad, pos, rot) in enumerate(layers):
        bm = _sculpt_rock_bmesh(seed=sd, radii_g=rad, subdivs=3, num_planes=9, strata_freq=5.0, strata_amp=0.03, flat_top=True, bury_bottom_g=-0.2)
        _finalize_rock_obj(f"CairnStone_{idx}", bm, pos, rot, mat, uv_tile=1.4, dust_tint=(0.86, 0.76, 0.64))

    for i in range(5):
        ang = float(i) * (math.tau / 5.0) + 0.35
        bm_p = _sculpt_rock_bmesh(seed=510 + i, radii_g=(0.18, 0.10, 0.15), subdivs=2, num_planes=8, strata_freq=4.0, strata_amp=0.02, bury_bottom_g=-0.12)
        _finalize_rock_obj(f"CairnPebble_{i}", bm_p, (math.cos(ang) * 0.68, 0.08, math.sin(ang) * 0.68), (5.0, math.degrees(ang), -5.0), mat, uv_tile=1.2)

    dc.export_glb(os.path.join(OUT_DIR, "stone_cairn.glb"))


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_desert_rock_1()
    build_desert_rock_2()
    build_desert_rock_3()
    build_rockfall_cluster()
    build_stone_cairn()
    print("DESERT_ROCKS_BUILT_OK")
