import sys
sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import math
import random
import bpy
import bmesh
from mathutils import Vector
from dungeon_common import (
    clear_scene, make_pbr_mat, make_beveled_block, make_flanged_pipe,
    make_rebar_cluster, make_lathe_vessel, export_glb, g2b, rot_g2b,
    apply_box_uv, paint_weathering, TAU_VAL
)

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\dungeons\plane_wreck_ruins.glb"


def _build_highpoly_fuselage(mat_hull, mat_frame, weathering):
    """36-segment double-walled fuselage with window cutouts, 8 ring ribs, stringers, and deck."""
    bm = bmesh.new()
    length = 10.4
    outer_r = 2.18
    inner_r = 1.98
    segs = 36
    rings = 14
    rng = random.Random(77)

    outer_rings = []
    inner_rings = []
    for r_i in range(rings + 1):
        t = float(r_i) / float(rings)
        y_len = -length * 0.5 + t * length
        o_row = []
        i_row = []
        for s_i in range(segs):
            ang = float(s_i) / float(segs) * TAU_VAL
            jag = 0.0
            if r_i == 0:
                jag = rng.uniform(0.0, 0.72)
            elif r_i == rings:
                jag = -rng.uniform(0.0, 0.72)
            o_row.append(bm.verts.new((math.cos(ang) * outer_r, y_len + jag, math.sin(ang) * outer_r)))
            i_row.append(bm.verts.new((math.cos(ang) * inner_r, y_len + jag, math.sin(ang) * inner_r)))
        outer_rings.append(o_row)
        inner_rings.append(i_row)

    for r_i in range(rings):
        for s_i in range(segs):
            ang_deg = (float(s_i) / float(segs)) * 360.0
            # Torn roof/side breach
            if 55.0 < ang_deg < 125.0 and r_i in (3, 4, 5):
                continue
            # Cabin window cutouts along both sides
            if r_i in (2, 4, 6, 8, 10) and ((160.0 < ang_deg < 176.0) or (340.0 < ang_deg < 356.0)):
                continue
            ns = (s_i + 1) % segs
            bm.faces.new([outer_rings[r_i][s_i], outer_rings[r_i][ns], outer_rings[r_i + 1][ns], outer_rings[r_i + 1][s_i]])
            bm.faces.new([inner_rings[r_i][ns], inner_rings[r_i][s_i], inner_rings[r_i + 1][s_i], inner_rings[r_i + 1][ns]])

    for s_i in range(segs):
        ns = (s_i + 1) % segs
        bm.faces.new([outer_rings[0][ns], outer_rings[0][s_i], inner_rings[0][s_i], inner_rings[0][ns]])
        bm.faces.new([outer_rings[-1][s_i], outer_rings[-1][ns], inner_rings[-1][ns], inner_rings[-1][s_i]])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("Fuselage_HighPoly_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Fuselage_Shell", mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = g2b(0.0, 1.75, 0.0)
    obj.rotation_euler = rot_g2b(6.0, -18.0, 10.0)
    obj.data.materials.append(mat_hull)
    apply_box_uv(obj, 2.2)
    paint_weathering(obj, **weathering)

    make_beveled_block("Fuselage_Deck", (2.6, 0.24, 9.6), (0.0, 0.26, 0.0), (6.0, -18.0, 10.0), mat=mat_frame, bevel=0.03, weathering=weathering)

    # Ring ribs
    for z_off in [-3.8, -2.7, -1.6, -0.5, 0.6, 1.7, 2.8, 3.9]:
        make_beveled_block(f"DECOR_Rib_{z_off}", (3.75, 0.14, 0.14), (0.0, 3.35, z_off), (6.0, -18.0, 10.0), mat=mat_frame, bevel=0.02)


def _build_airfoil_wing(mat_hull, mat_hazard, mat_steel, weathering):
    """Build a true NACA-profile swept wing with torn root spars."""
    bm = bmesh.new()
    span = 12.2
    chord = 2.8
    spans = 10
    prof_pts = 16

    rings = []
    for i in range(spans + 1):
        t = float(i) / float(spans)
        x = -span * 0.5 + t * span
        # Taper chord toward tip
        c = chord * (1.0 - 0.35 * max(0.0, -x / (span * 0.5)))
        thick = 0.24 * (c / chord)
        row = []
        for j in range(prof_pts):
            ang = float(j) / float(prof_pts) * TAU_VAL
            u = 0.5 * (1.0 - math.cos(ang)) # 0=leading edge, 1=trailing edge
            yt = thick * (0.2969 * math.sqrt(max(0.0, u)) - 0.1260 * u - 0.3516 * u * u + 0.2843 * u ** 3 - 0.1015 * u ** 4) * 3.2
            z_off = yt if j < prof_pts // 2 else -yt
            y_off = (u - 0.4) * c
            row.append(bm.verts.new((x, y_off, z_off)))
        rings.append(row)

    for i in range(spans):
        for j in range(prof_pts):
            nj = (j + 1) % prof_pts
            bm.faces.new([rings[i][j], rings[i + 1][j], rings[i + 1][nj], rings[i][nj]])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("Wing_Airfoil_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Wing_Main", mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = g2b(-5.5, 3.2, 0.5)
    obj.rotation_euler = rot_g2b(26.0, 12.0, -26.0)
    obj.data.materials.append(mat_hull)
    apply_box_uv(obj, 2.2)
    paint_weathering(obj, **weathering)

    make_beveled_block("Wing_TipStripe", (2.2, 0.22, 0.65), (-8.8, 4.8, -0.5), (26.0, 12.0, -26.0), mat=mat_hazard, bevel=0.03)
    make_rebar_cluster("DECOR_WingSpars", (0.2, 1.4, 0.4), (1.0, 0.1, 0.1), 5, mat_steel, seed=88)


def _build_jet_turbine(mat_burnt, mat_blades, weathering):
    """32-segment jet nacelle with spinner cone and 18 angled fan blades."""
    nac_prof = [
        (0.78, 0.0), (0.90, 0.35), (0.92, 1.70), (0.88, 2.85), (0.72, 3.35),
        (0.58, 3.35), (0.72, 2.75), (0.72, 0.35), (0.68, 0.0)
    ]
    turb = make_lathe_vessel("Turbine_Nacelle", nac_prof, (4.8, 0.92, 2.6), mat_burnt, segs=32, weathering=weathering)
    turb.rotation_euler = rot_g2b(12.0, 55.0, 86.0)

    cone_prof = [(0.30, 0.0), (0.20, 0.25), (0.04, 0.55)]
    cone = make_lathe_vessel("DECOR_TurbineCone", cone_prof, (4.8, 0.92, 2.6), mat_blades, segs=20)
    cone.rotation_euler = rot_g2b(12.0, 55.0, 86.0)

    # 18 fan blades inside intake
    bm = bmesh.new()
    for b in range(18):
        ang = float(b) / 18.0 * TAU_VAL
        sub = bmesh.new()
        bmesh.ops.create_cube(sub, size=1.0)
        bmesh.ops.scale(sub, vec=(0.42, 0.14, 0.025), verts=sub.verts)
        bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=rot_g2b(28.0, 0.0, 0.0).to_matrix())
        bmesh.ops.translate(sub, verts=sub.verts, vec=(0.46, 0.0, 0.0))
        bmesh.ops.rotate(sub, verts=sub.verts, cent=(0, 0, 0), matrix=rot_g2b(0.0, 0.0, math.degrees(ang)).to_matrix())
        tmp = bpy.data.meshes.new("_fb")
        sub.to_mesh(tmp)
        sub.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm_mesh = bpy.data.meshes.new("TurbineBlades_Mesh")
    bm.to_mesh(bm_mesh)
    bm.free()
    b_obj = bpy.data.objects.new("DECOR_TurbineBlades", bm_mesh)
    bpy.context.collection.objects.link(b_obj)
    b_obj.location = g2b(4.8, 0.92, 2.6)
    b_obj.rotation_euler = rot_g2b(12.0, 55.0, 86.0)
    b_obj.data.materials.append(mat_blades)
    apply_box_uv(b_obj, 1.0)
    paint_weathering(b_obj)


def build():
    clear_scene()

    mat_rivets = make_pbr_mat("PlaneRivets", "plane_rivets.png", tint=(0.72, 0.74, 0.76), roughness=0.45, metallic=0.78)
    mat_burnt = make_pbr_mat("PlaneBurnt", "corrugated_rust.png", tint=(0.34, 0.30, 0.28), roughness=0.70, metallic=0.60)
    mat_scorch = make_pbr_mat("CrashScorch", "scorched_earth.png", tint=(0.40, 0.37, 0.34), roughness=0.95)
    mat_steel = make_pbr_mat("PlaneSteel", "blued_metal.png", tint=(0.34, 0.36, 0.40), roughness=0.36, metallic=0.88)
    mat_tire = make_pbr_mat("LandingTire", "tire_tread.png", tint=(0.28, 0.28, 0.30), roughness=0.92)
    mat_hazard = make_pbr_mat("WingStripe", "barrel_hazard.png", tint=(0.72, 0.56, 0.18), roughness=0.58)
    mat_panel = make_pbr_mat("CockpitAvionics", "cyber_circuit.png", tint=(0.25, 0.68, 0.82), roughness=0.30, emission=(0.12, 0.45, 0.60), emission_strength=1.0)

    scorch = [(0.0, 0.2, 2.0, 4.5), (4.8, 0.8, 2.6, 2.5), (-5.5, 2.5, 0.5, 2.2)]
    blood = [(0.0, 0.4, 0.5, 1.8), (-0.4, 0.4, 2.5, 1.4)]
    w_plane = {"base_tint": (0.82, 0.80, 0.78), "blood_spots": blood, "scorch_spots": scorch}

    _build_highpoly_fuselage(mat_rivets, mat_burnt, w_plane)
    make_beveled_block("DECOR_ScorchTrench", (4.6, 0.06, 17.5), (1.5, 0.02, 3.0), (0.0, -18.0, 0.0), mat=mat_scorch, bevel=0.01)
    _build_airfoil_wing(mat_rivets, mat_hazard, mat_steel, w_plane)
    make_beveled_block("Tail_Fin", (0.28, 4.4, 2.4), (3.8, 1.9, -4.5), (18.0, -32.0, 12.0), mat=mat_rivets, bevel=0.08, segs=3, weathering=w_plane)
    _build_jet_turbine(mat_burnt, mat_steel, w_plane)

    make_beveled_block("LandingGear_Strut", (0.24, 2.2, 0.24), (-4.8, 0.9, -3.5), (40.0, 0.0, 25.0), mat=mat_steel, bevel=0.04)
    tire_prof = [(0.24, 0.0), (0.55, 0.04), (0.55, 0.32), (0.24, 0.36)]
    t1 = make_lathe_vessel("LandingGear_Tire1", tire_prof, (-5.2, 0.55, -2.9), mat_tire, segs=24)
    t1.rotation_euler = rot_g2b(0.0, 30.0, 90.0)
    t2 = make_lathe_vessel("LandingGear_Tire2", tire_prof, (-4.6, 0.55, -2.6), mat_tire, segs=24)
    t2.rotation_euler = rot_g2b(0.0, 30.0, 90.0)

    make_beveled_block("Cockpit_Console", (1.9, 0.9, 0.65), (-0.3, 0.68, 3.8), mat=mat_burnt, bevel=0.04, weathering=w_plane)
    make_beveled_block("DECOR_CockpitScreens", (1.5, 0.32, 0.08), (-0.3, 1.05, 4.08), mat=mat_panel, bevel=0.01)
    make_beveled_block("Seat_Row1", (1.1, 0.85, 0.7), (0.9, 0.65, -1.2), mat=mat_steel, bevel=0.04)
    make_beveled_block("Seat_Row2", (1.1, 0.85, 0.7), (0.9, 0.65, 0.4), mat=mat_steel, bevel=0.04)
    make_flanged_pipe("DECOR_Hydraulics", [(-1.4, 2.2, -1.5), (-1.4, 2.5, 0.5), (-1.4, 2.1, 2.5)], 0.07, mat_steel, segs=10)

    export_glb(OUT_PATH)


if __name__ == "__main__":
    build()
