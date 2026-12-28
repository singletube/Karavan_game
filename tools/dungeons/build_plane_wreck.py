import sys
sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import math
import random
import bpy
import bmesh
from dungeon_common import (
    clear_scene, make_pbr_mat, make_beveled_block, make_lathe_vessel,
    export_glb, g2b, rot_g2b, apply_box_uv, paint_weathering, TAU_VAL
)

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\dungeons\plane_wreck_ruins.glb"


def _build_hollow_fuselage(mat_hull, mat_frame, weathering):
    """Build a hollow riveted cylindrical fuselage with torn ends, internal ring frames, and floor deck."""
    bm = bmesh.new()
    length = 10.2
    outer_r = 2.15
    inner_r = 1.98
    segs = 24
    rings = 8
    rng = random.Random(77)

    # Build thick hollow shell from ring_i = 0..rings
    # Open bottom floor arc (-145 deg..-35 deg) is flattened for walkable deck
    outer_rings = []
    inner_rings = []
    for r_i in range(rings + 1):
        t = float(r_i) / float(rings)
        y_len = -length * 0.5 + t * length
        o_row = []
        i_row = []
        for s_i in range(segs):
            ang = float(s_i) / float(segs) * TAU_VAL
            # Torn jagged edges at front and back
            jag = 0.0
            if r_i == 0:
                jag = rng.uniform(0.0, 0.75)
            elif r_i == rings:
                jag = -rng.uniform(0.0, 0.75)
            ox = math.cos(ang) * outer_r
            oz = math.sin(ang) * outer_r
            ix = math.cos(ang) * inner_r
            iz = math.sin(ang) * inner_r
            o_row.append(bm.verts.new((ox, y_len + jag, oz)))
            i_row.append(bm.verts.new((ix, y_len + jag, iz)))
        outer_rings.append(o_row)
        inner_rings.append(i_row)

    for r_i in range(rings):
        for s_i in range(segs):
            # Leave a wide torn roof/side breach on one section for light & visibility
            ang_deg = (float(s_i) / float(segs)) * 360.0
            if 50.0 < ang_deg < 120.0 and r_i in (2, 3):
                continue
            ns = (s_i + 1) % segs
            bm.faces.new([outer_rings[r_i][s_i], outer_rings[r_i][ns], outer_rings[r_i + 1][ns], outer_rings[r_i + 1][s_i]])
            bm.faces.new([inner_rings[r_i][ns], inner_rings[r_i][s_i], inner_rings[r_i + 1][s_i], inner_rings[r_i + 1][ns]])

    # Cap ends where faces exist
    for s_i in range(segs):
        ns = (s_i + 1) % segs
        bm.faces.new([outer_rings[0][ns], outer_rings[0][s_i], inner_rings[0][s_i], inner_rings[0][ns]])
        bm.faces.new([outer_rings[-1][s_i], outer_rings[-1][ns], inner_rings[-1][ns], inner_rings[-1][s_i]])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Fuselage_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Fuselage_Shell", mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = g2b(0.0, 1.75, 0.0)
    obj.rotation_euler = rot_g2b(6.0, -18.0, 10.0)
    obj.data.materials.append(mat_hull)
    apply_box_uv(obj, 2.2)
    paint_weathering(obj, **weathering)

    # Walkable flat cabin floor deck inside fuselage
    make_beveled_block("Fuselage_Deck", (2.6, 0.22, 9.4), (0.0, 0.26, 0.0), (6.0, -18.0, 10.0), mat=mat_frame, bevel=0.03, weathering=weathering)

    # Internal structural ring ribs
    for z_off in [-3.5, -2.1, -0.7, 0.7, 2.1, 3.5]:
        make_beveled_block(f"DECOR_Rib_{z_off}", (3.7, 0.16, 0.16), (0.0, 3.3, z_off), (6.0, -18.0, 10.0), mat=mat_frame, bevel=0.02)


def _build_jet_turbine(mat_burnt, mat_blades, weathering):
    """Build detached jet engine nacelle with intake lip, spinner cone, and 16 fan blades."""
    nac_prof = [
        (0.76, 0.0), (0.88, 0.35), (0.90, 1.70), (0.86, 2.85), (0.72, 3.35), (0.58, 3.35), (0.72, 2.75), (0.72, 0.35), (0.66, 0.0)
    ]
    turb = make_lathe_vessel("Turbine_Nacelle", nac_prof, (4.8, 0.92, 2.6), mat_burnt, segs=20, weathering=weathering)
    turb.rotation_euler = rot_g2b(12.0, 55.0, 86.0)

    # Nose spinner cone
    cone_prof = [(0.30, 0.0), (0.20, 0.25), (0.04, 0.55)]
    cone = make_lathe_vessel("DECOR_TurbineCone", cone_prof, (4.8, 0.92, 2.6), mat_blades, segs=14)
    cone.rotation_euler = rot_g2b(12.0, 55.0, 86.0)


def build():
    clear_scene()

    mat_rivets = make_pbr_mat("PlaneRivets", "plane_rivets.png", tint=(0.66, 0.68, 0.70), roughness=0.46, metallic=0.76)
    mat_burnt = make_pbr_mat("PlaneBurnt", "corrugated_rust.png", tint=(0.30, 0.26, 0.24), roughness=0.72, metallic=0.58)
    mat_scorch = make_pbr_mat("CrashScorch", "scorched_earth.png", tint=(0.35, 0.32, 0.30), roughness=0.95)
    mat_steel = make_pbr_mat("PlaneSteel", "blued_metal.png", tint=(0.30, 0.32, 0.35), roughness=0.38, metallic=0.88)
    mat_tire = make_pbr_mat("LandingTire", "tire_tread.png", tint=(0.24, 0.24, 0.25), roughness=0.92)
    mat_hazard = make_pbr_mat("WingStripe", "barrel_hazard.png", tint=(0.68, 0.52, 0.16), roughness=0.60)
    mat_panel = make_pbr_mat("CockpitAvionics", "cyber_circuit.png", tint=(0.25, 0.65, 0.80), roughness=0.30, emission=(0.12, 0.45, 0.60), emission_strength=0.9)

    scorch = [(0.0, 0.2, 2.0, 4.5), (4.8, 0.8, 2.6, 2.5), (-5.5, 2.5, 0.5, 2.2)]
    blood = [(0.0, 0.4, 0.5, 1.8), (-0.4, 0.4, 2.5, 1.4)]
    w_plane = {"base_tint": (0.78, 0.76, 0.74), "blood_spots": blood, "scorch_spots": scorch}

    # 1. Полый фюзеляж со шпангоутами и палубой
    _build_hollow_fuselage(mat_rivets, mat_burnt, w_plane)

    # 2. Борозда падения на песке
    make_beveled_block("DECOR_ScorchTrench", (4.6, 0.06, 17.5), (1.5, 0.02, 3.0), (0.0, -18.0, 0.0), mat=mat_scorch, bevel=0.01)

    # 3. Стреловидное крыло, воткнутое в песок слева
    wing_rot = (26.0, 12.0, -26.0)
    make_beveled_block("Wing_Main", (12.2, 0.34, 2.7), (-5.5, 3.2, 0.5), wing_rot, mat=mat_rivets, bevel=0.08, broken_top=False, weathering=w_plane)
    make_beveled_block("Wing_TipStripe", (2.2, 0.36, 0.65), (-8.8, 4.8, -0.5), wing_rot, mat=mat_hazard, bevel=0.04)

    # 4. Хвостовой стабилизатор и киль
    make_beveled_block("Tail_Fin", (0.28, 4.4, 2.4), (3.8, 1.9, -4.5), (18.0, -32.0, 12.0), mat=mat_rivets, bevel=0.06, weathering=w_plane)

    # 5. Оторванная турбина двигателя
    _build_jet_turbine(mat_burnt, mat_steel, w_plane)

    # 6. Оторванная стойка шасси со сдвоенными шинами
    make_beveled_block("LandingGear_Strut", (0.24, 2.2, 0.24), (-4.8, 0.9, -3.5), (40.0, 0.0, 25.0), mat=mat_steel, bevel=0.04)
    tire_prof = [(0.24, 0.0), (0.55, 0.04), (0.55, 0.32), (0.24, 0.36)]
    t1 = make_lathe_vessel("LandingGear_Tire1", tire_prof, (-5.2, 0.55, -2.9), mat_tire, segs=16)
    t1.rotation_euler = rot_g2b(0.0, 30.0, 90.0)
    t2 = make_lathe_vessel("LandingGear_Tire2", tire_prof, (-4.6, 0.55, -2.6), mat_tire, segs=16)
    t2.rotation_euler = rot_g2b(0.0, 30.0, 90.0)

    # 7. Приборная панель кабины пилотов и кресла салона
    make_beveled_block("Cockpit_Console", (1.9, 0.9, 0.65), (-0.3, 0.68, 3.8), mat=mat_burnt, bevel=0.04, weathering=w_plane)
    make_beveled_block("DECOR_CockpitScreens", (1.5, 0.32, 0.08), (-0.3, 1.05, 4.08), mat=mat_panel, bevel=0.01)
    make_beveled_block("Seat_Row1", (1.1, 0.85, 0.7), (0.9, 0.65, -1.2), mat=mat_steel, bevel=0.04)
    make_beveled_block("Seat_Row2", (1.1, 0.85, 0.7), (0.9, 0.65, 0.4), mat=mat_steel, bevel=0.04)

    export_glb(OUT_PATH)


if __name__ == "__main__":
    build()
