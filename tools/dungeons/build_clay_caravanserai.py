import sys
sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
from dungeon_common import (
    clear_scene, make_pbr_mat, make_beveled_block, make_sculpted_wall,
    make_arched_wall, make_dome_shell, make_rubble_pile, make_lathe_vessel, export_glb
)

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\dungeons\clay_caravanserai_ruins.glb"


def build():
    clear_scene()

    mat_adobe = make_pbr_mat("AdobeBrick", "adobe_brick.png", tint=(0.82, 0.68, 0.54), roughness=0.92)
    mat_adobe_dark = make_pbr_mat("AdobeDark", "red_canyon_rock.png", tint=(0.64, 0.44, 0.34), roughness=0.94)
    mat_wood = make_pbr_mat("CaravanWood", "walnut_wood.png", tint=(0.60, 0.45, 0.32), roughness=0.86)
    mat_planks = make_pbr_mat("CaravanPlanks", "caravan_wood_planks.png", tint=(0.70, 0.56, 0.40), roughness=0.84)
    mat_burlap = make_pbr_mat("GrainSacks", "sandbag_burlap.png", tint=(0.74, 0.64, 0.48), roughness=0.94)

    scorch = [(3.8, 0.5, -3.8, 2.0)]
    blood = [(-3.2, 0.2, -2.8, 1.5), (1.2, 0.2, 1.8, 1.3)]
    w_clay = {"base_tint": (0.86, 0.82, 0.76), "blood_spots": blood, "scorch_spots": scorch}

    # 1. Глинобитный фундамент (верх Y=0.3м)
    make_sculpted_wall("Clay_Floor", (11.6, 0.32, 11.6), (0.0, 0.14, 0.0), mat=mat_adobe, cuts=8, erode_amp=0.02, weathering=w_clay)

    # 2. Обветренные саманные стены
    make_sculpted_wall("Wall_Back", (11.4, 3.6, 0.95), (0.0, 1.8, -5.2), mat=mat_adobe, cuts=8, erode_amp=0.06, broken_top=True, battered=0.08, seed=11, weathering=w_clay)
    make_sculpted_wall("Wall_Left", (0.95, 3.2, 10.2), (-5.2, 1.6, -0.1), mat=mat_adobe, cuts=8, erode_amp=0.06, broken_top=True, battered=0.08, seed=12, weathering=w_clay)
    make_sculpted_wall("Wall_Right", (0.95, 2.8, 7.8), (5.2, 1.4, -1.3), mat=mat_adobe, cuts=7, erode_amp=0.06, broken_top=True, battered=0.08, seed=13, weathering=w_clay)

    # 3. Персидский стрельчатый айван и внутренняя арка + полуобрушенный купол
    make_arched_wall("Portal_Ayvan", 11.4, 3.8, 0.95, 3.2, 3.1, (0.0, 1.9, 4.8), mat=mat_adobe, pointed=True, broken_top=True, seed=14, weathering=w_clay)
    make_arched_wall("Inner_Partition", 5.8, 2.9, 0.72, 2.0, 2.2, (-2.3, 1.45, 0.0), mat=mat_adobe_dark, pointed=True, broken_top=True, seed=15, weathering=w_clay)
    make_dome_shell("Collapsed_Dome", 2.6, (-2.8, 2.9, -2.8), mat_adobe_dark, broken_angle_deg=120.0, segs=26, rings=10, weathering=w_clay)

    for i in range(5):
        bz = -4.2 + float(i) * 1.8
        make_beveled_block(f"DECOR_Viga_L_{i}", (2.3, 0.18, 0.18), (-5.1, 2.95, bz), mat=mat_wood, bevel=0.03)
        if i % 2 == 0:
            make_beveled_block(f"DECOR_Viga_R_{i}", (2.0, 0.18, 0.18), (5.1, 2.35, bz), mat=mat_wood, bevel=0.03)

    # 4. Колодец, тандыр, амфоры, стол и коновязь
    well_prof = [(0.75, 0.0), (0.78, 0.68), (0.62, 0.72), (0.58, 0.15)]
    make_lathe_vessel("Courtyard_Well", well_prof, (0.0, 0.28, -2.2), mat_adobe_dark, segs=22, weathering=w_clay)

    tandoor_prof = [(0.82, 0.0), (0.76, 0.55), (0.52, 0.85), (0.42, 0.85), (0.45, 0.25)]
    make_lathe_vessel("Tandoor_Oven", tandoor_prof, (3.8, 0.28, -3.8), mat_adobe_dark, segs=22, weathering=w_clay)

    amphora_prof = [(0.14, 0.0), (0.34, 0.35), (0.32, 0.65), (0.12, 0.88), (0.16, 1.0)]
    make_lathe_vessel("Amphora_1", amphora_prof, (-3.8, 0.28, 3.6), mat_adobe_dark, segs=18)
    make_lathe_vessel("Amphora_2", amphora_prof, (-4.3, 0.28, 3.0), mat_adobe_dark, segs=18)

    make_beveled_block("Dining_Table", (1.4, 0.75, 2.6), (2.5, 0.65, 0.0), mat=mat_planks, bevel=0.03, weathering=w_clay)
    make_beveled_block("Dining_Bench", (0.45, 0.45, 2.4), (3.5, 0.48, 0.0), mat=mat_wood, bevel=0.02)
    make_beveled_block("Grain_Sacks", (1.2, 0.52, 1.8), (4.0, 0.54, 2.4), mat=mat_burlap, bevel=0.10, segs=3, weathering=w_clay)

    make_sculpted_wall("Yard_Wall", (0.6, 1.25, 5.0), (-5.2, 0.62, 7.5), mat=mat_adobe, cuts=5, erode_amp=0.04, broken_top=True, seed=16, weathering=w_clay)
    make_beveled_block("Hitch_Post_1", (0.16, 1.4, 0.16), (-2.8, 0.70, 7.5), mat=mat_wood, bevel=0.02)
    make_beveled_block("Hitch_Post_2", (0.16, 1.4, 0.16), (-0.6, 0.70, 7.5), mat=mat_wood, bevel=0.02)
    make_beveled_block("Hitch_Rail", (2.5, 0.12, 0.12), (-1.7, 1.25, 7.5), mat=mat_wood, bevel=0.02)
    make_beveled_block("Water_Trough", (1.8, 0.45, 0.6), (-1.7, 0.23, 6.8), mat=mat_planks, bevel=0.03)

    make_rubble_pile("DECOR_ClayRubble", (4.5, 0.0, 6.8), 1.6, 10, mat_adobe, seed=17, weathering=w_clay)

    export_glb(OUT_PATH)


if __name__ == "__main__":
    build()
