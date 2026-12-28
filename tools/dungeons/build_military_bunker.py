import sys
sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
from dungeon_common import (
    clear_scene, make_pbr_mat, make_beveled_block, make_sculpted_wall,
    make_bolted_plate, make_spoked_wheel, make_truss_tower, make_flanged_pipe,
    make_rebar_cluster, make_rubble_pile, make_lathe_vessel, export_glb
)

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\dungeons\military_bunker_ruins.glb"


def build():
    clear_scene()

    mat_conc = make_pbr_mat("BunkerConcrete", "bunker_concrete.png", tint=(0.74, 0.73, 0.70), roughness=0.90)
    mat_steel = make_pbr_mat("BunkerSteel", "blued_metal.png", tint=(0.36, 0.38, 0.42), roughness=0.38, metallic=0.88)
    mat_rust = make_pbr_mat("BunkerRust", "corrugated_rust.png", tint=(0.54, 0.38, 0.28), roughness=0.66, metallic=0.68)
    mat_hazard = make_pbr_mat("BunkerHazard", "barrel_hazard.png", tint=(0.72, 0.60, 0.20), roughness=0.62)
    mat_rivets = make_pbr_mat("BunkerDucts", "plane_rivets.png", tint=(0.52, 0.55, 0.58), roughness=0.42, metallic=0.78)
    mat_screen = make_pbr_mat("BunkerCRT", "cyber_circuit.png", tint=(0.20, 0.88, 0.35), roughness=0.25, emission=(0.10, 0.75, 0.28), emission_strength=1.5)

    scorch = [(5.6, 2.0, 2.2, 2.6), (0.0, 0.1, 1.0, 1.5), (0.0, 3.8, 5.4, 2.2)]
    blood = [(0.0, 0.1, -1.5, 2.0), (-2.5, 0.1, 2.5, 1.6), (3.2, 0.1, 0.0, 1.4)]
    w_conc = {"base_tint": (0.82, 0.80, 0.77), "blood_spots": blood, "scorch_spots": scorch}

    # 1. Бетонный пол и скошенные (battered) стены со швами опалубки и эрозией
    make_sculpted_wall("Bunker_Floor", (13.0, 0.28, 11.6), (0.0, -0.10, 0.2), mat=mat_conc, cuts=8, erode_amp=0.02, weathering=w_conc)
    make_sculpted_wall("Wall_Back", (12.6, 4.0, 1.5), (0.0, 2.0, -5.0), mat=mat_conc, cuts=8, erode_amp=0.05, panel_grooves=True, battered=0.12, seed=1, weathering=w_conc)
    make_sculpted_wall("Wall_Left", (1.5, 4.0, 10.6), (-5.6, 2.0, 0.2), mat=mat_conc, cuts=8, erode_amp=0.05, panel_grooves=True, battered=0.12, seed=2, weathering=w_conc)

    # Правая стена: рваный пролом от попадания снаряда
    make_sculpted_wall("Wall_Right_Back", (1.5, 4.0, 5.4), (5.6, 2.0, -2.3), mat=mat_conc, cuts=7, erode_amp=0.07, broken_top=True, panel_grooves=True, battered=0.10, seed=11, weathering=w_conc)
    make_sculpted_wall("Wall_Right_Front", (1.5, 4.0, 2.6), (5.6, 2.0, 4.1), mat=mat_conc, cuts=6, erode_amp=0.07, broken_top=True, panel_grooves=True, battered=0.10, seed=12, weathering=w_conc)
    make_sculpted_wall("Wall_Right_BreachSill", (1.5, 1.05, 2.7), (5.6, 0.52, 1.6), mat=mat_conc, cuts=6, erode_amp=0.08, broken_top=True, seed=13, weathering=w_conc)

    # Передняя стена (крылья + усиленная перемычка)
    make_sculpted_wall("Wall_Front_L", (4.4, 4.0, 1.5), (-4.0, 2.0, 5.4), mat=mat_conc, cuts=6, erode_amp=0.05, panel_grooves=True, battered=0.12, seed=14, weathering=w_conc)
    make_sculpted_wall("Wall_Front_R", (4.4, 4.0, 1.5), (4.0, 2.0, 5.4), mat=mat_conc, cuts=6, erode_amp=0.05, panel_grooves=True, battered=0.12, seed=15, weathering=w_conc)
    make_sculpted_wall("Wall_Front_Header", (3.8, 1.1, 1.5), (0.0, 3.45, 5.4), mat=mat_conc, cuts=5, erode_amp=0.04, panel_grooves=True, seed=16, weathering=w_conc)

    # Бронированная крыша-плита с парапетом и карнизом
    make_sculpted_wall("Bunker_Roof", (13.6, 0.78, 12.4), (0.0, 4.30, 0.2), mat=mat_conc, cuts=8, erode_amp=0.04, battered=0.05, seed=17, weathering=w_conc)
    make_beveled_block("Roof_Parapet_F", (12.8, 0.45, 0.45), (0.0, 4.88, 5.8), mat=mat_conc, bevel=0.05, weathering=w_conc)
    make_beveled_block("Roof_Parapet_B", (12.8, 0.45, 0.45), (0.0, 4.88, -5.4), mat=mat_conc, bevel=0.05, weathering=w_conc)

    # Угловые контрфорсы с болтовыми бронеплитами
    for idx, (cx, cz) in enumerate([(-6.1, -5.5), (6.1, -5.5), (-6.1, 5.8), (6.1, 5.8)]):
        make_sculpted_wall(f"Buttress_{idx}", (1.95, 4.1, 1.95), (cx, 2.05, cz), (0.0, 45.0, 0.0), mat=mat_conc, cuts=5, erode_amp=0.05, battered=0.16, seed=20 + idx, weathering=w_conc)
        make_bolted_plate(f"DECOR_ButtressArmor_{idx}", (1.2, 1.6, 0.14), (cx, 2.2, cz), (0.0, 45.0, 0.0), mat_steel, mat_rust, bolts_x=3, bolts_y=4)

    # Утопленные пулеметные амбразуры с болтовыми кожухами
    make_bolted_plate("DECOR_SlitHood_L", (0.32, 0.78, 1.9), (-5.85, 2.05, -1.5), (0.0, 0.0, 0.0), mat_steel, mat_rust, bolts_x=2, bolts_y=4)
    make_bolted_plate("DECOR_SlitHood_R", (0.32, 0.78, 1.9), (5.85, 2.05, -1.5), (0.0, 0.0, 0.0), mat_steel, mat_rust, bolts_x=2, bolts_y=4)

    # Арматура в проломе (16 гнутых прутьев) и высокая куча бетонного лома
    make_rebar_cluster("DECOR_BreachRebar_1", (5.6, 2.1, 1.4), (0.2, 0.25, 0.4), 9, mat_rust, seed=21)
    make_rebar_cluster("DECOR_BreachRebar_2", (5.6, 1.3, 2.0), (-0.15, 0.15, -0.35), 7, mat_rust, seed=22)
    make_rubble_pile("DECOR_BreachRubble_Out", (6.5, 0.0, 1.6), 1.9, 14, mat_conc, seed=23, weathering=w_conc)
    make_rubble_pile("DECOR_BreachRubble_In", (4.7, 0.0, 1.6), 1.3, 10, mat_conc, seed=24, weathering=w_conc)

    # 2. Входной бронешлюз, козырек и детализированная гермодверь со спицевым штурвалом
    make_sculpted_wall("Airlock_L", (0.95, 3.35, 3.5), (-2.4, 1.68, 7.2), mat=mat_conc, cuts=5, erode_amp=0.04, battered=0.08, seed=25, weathering=w_conc)
    make_sculpted_wall("Airlock_R", (0.95, 3.35, 3.5), (2.4, 1.68, 7.2), mat=mat_conc, cuts=5, erode_amp=0.04, battered=0.08, seed=26, weathering=w_conc)
    make_beveled_block("Airlock_Canopy", (5.8, 0.42, 3.4), (0.0, 3.55, 7.2), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Airlock_Threshold", (4.8, 0.16, 0.50), (0.0, 0.08, 8.6), mat=mat_hazard, bevel=0.03)

    make_bolted_plate("BlastDoor_Leaf", (0.28, 2.85, 2.2), (-1.9, 1.55, 6.2), (0.0, -55.0, 0.0), mat_steel, mat_rust, bolts_x=2, bolts_y=5)
    make_spoked_wheel("DECOR_BlastDoor_Wheel", 0.34, 0.032, 6, (-1.68, 1.55, 6.36), (0.0, 35.0, 0.0), mat_hazard)

    # 3. Крыша: решётчатая стальная мачта связи, параболическая тарелка, вытяжка с фланцами
    make_truss_tower("DECOR_CommMast", 0.85, 0.32, 4.4, 5, (4.2, 4.65, -2.5), mat_steel)
    dish_prof = [(0.04, 0.0), (0.48, 0.10), (0.95, 0.32), (1.02, 0.38)]
    make_lathe_vessel("DECOR_RadarDish", dish_prof, (4.2, 9.15, -2.5), mat_rivets, segs=24)

    make_bolted_plate("DECOR_RoofCupola", (2.4, 0.85, 2.4), (-3.0, 5.05, 1.0), mat_plate=mat_steel, mat_bolts=mat_rust, bolts_x=4, bolts_y=2)
    make_flanged_pipe("DECOR_RoofExhaust", [(-3.0, 5.2, -1.5), (-3.0, 5.9, -1.5), (-3.0, 5.9, -2.8)], 0.24, mat_rust, segs=12)

    # 4. Детальный интерьер командного пункта
    # Потолочные двутавры и изогнутые трубы с фланцами
    for gz in [-3.0, 0.0, 3.0]:
        make_beveled_block(f"DECOR_CeilingBeam_{gz}", (10.2, 0.28, 0.24), (0.0, 3.82, gz), mat=mat_steel, bevel=0.02)
    make_flanged_pipe("DECOR_VentPipe_L", [(-2.6, 3.55, -4.2), (-2.6, 3.55, 0.0), (-2.6, 3.55, 4.2)], 0.22, mat_rivets, segs=14)
    make_flanged_pipe("DECOR_VentPipe_R", [(2.6, 3.55, -4.2), (2.6, 3.55, 0.0), (2.6, 3.55, 4.2)], 0.22, mat_rivets, segs=14)

    # Тактическая консоль радара с двойными экранами и пультами
    make_beveled_block("CommandTable", (2.5, 0.92, 1.8), (0.0, 0.46, 1.0), mat=mat_steel, bevel=0.05, weathering=w_conc)
    make_beveled_block("DECOR_CommandCRT", (1.9, 0.06, 1.25), (0.0, 0.94, 1.0), mat=mat_screen, bevel=0.01)
    make_beveled_block("DECOR_CommandConsoleTop", (2.2, 0.52, 0.42), (0.0, 1.18, 0.25), (-18.0, 0.0, 0.0), mat=mat_rivets, bevel=0.03)

    # Двухъярусная койка, ребристый шкаф и поддон под лут
    make_beveled_block("Bunk_Frame", (1.2, 2.2, 2.6), (4.2, 1.1, -1.8), mat=mat_steel, bevel=0.03)
    make_bolted_plate("Locker_Unit", (1.8, 2.4, 0.72), (4.2, 1.2, 2.4), mat_plate=mat_rust, mat_bolts=mat_steel, bolts_x=3, bolts_y=4)
    make_beveled_block("LootPallet", (1.85, 0.22, 1.85), (0.0, 0.11, -2.5), mat=mat_rust, bevel=0.03)

    export_glb(OUT_PATH)


if __name__ == "__main__":
    build()
