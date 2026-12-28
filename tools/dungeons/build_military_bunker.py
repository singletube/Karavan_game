import sys
sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
from dungeon_common import (
    clear_scene, make_pbr_mat, make_beveled_block, make_rebar_cluster,
    make_rubble_pile, make_lathe_vessel, export_glb
)

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\dungeons\military_bunker_ruins.glb"


def build():
    clear_scene()

    mat_conc = make_pbr_mat("BunkerConcrete", "bunker_concrete.png", tint=(0.62, 0.61, 0.58), roughness=0.92)
    mat_steel = make_pbr_mat("BunkerSteel", "blued_metal.png", tint=(0.30, 0.32, 0.35), roughness=0.38, metallic=0.88)
    mat_rust = make_pbr_mat("BunkerRust", "corrugated_rust.png", tint=(0.48, 0.32, 0.24), roughness=0.68, metallic=0.65)
    mat_hazard = make_pbr_mat("BunkerHazard", "barrel_hazard.png", tint=(0.68, 0.56, 0.18), roughness=0.65)
    mat_rivets = make_pbr_mat("BunkerDucts", "plane_rivets.png", tint=(0.45, 0.48, 0.50), roughness=0.45, metallic=0.75)
    mat_screen = make_pbr_mat("BunkerCRT", "cyber_circuit.png", tint=(0.20, 0.85, 0.35), roughness=0.25, emission=(0.10, 0.75, 0.28), emission_strength=1.4)

    scorch = [(5.6, 2.0, 2.2, 2.4), (0.0, 0.1, 1.0, 1.5)]
    blood = [(0.0, 0.1, -1.5, 2.0), (-2.5, 0.1, 2.5, 1.6), (3.2, 0.1, 0.0, 1.4)]
    w_conc = {"base_tint": (0.76, 0.75, 0.72), "blood_spots": blood, "scorch_spots": scorch}

    # 1. Бетонный пол и капонир
    make_beveled_block("Bunker_Floor", (12.8, 0.24, 11.4), (0.0, -0.10, 0.2), mat=mat_conc, bevel=0.04, weathering=w_conc)
    make_beveled_block("Wall_Back", (12.4, 3.9, 1.4), (0.0, 1.95, -5.0), mat=mat_conc, bevel=0.07, weathering=w_conc)
    make_beveled_block("Wall_Left", (1.4, 3.9, 10.4), (-5.6, 1.95, 0.2), mat=mat_conc, bevel=0.07, weathering=w_conc)
    # Правая стена расколота снарядом (две секции с проломом)
    make_beveled_block("Wall_Right_Back", (1.4, 3.9, 5.4), (5.6, 1.95, -2.3), mat=mat_conc, bevel=0.07, broken_top=True, seed=11, weathering=w_conc)
    make_beveled_block("Wall_Right_Front", (1.4, 3.9, 2.6), (5.6, 1.95, 4.1), mat=mat_conc, bevel=0.07, broken_top=True, seed=12, weathering=w_conc)
    make_beveled_block("Wall_Right_BreachSill", (1.4, 1.0, 2.6), (5.6, 0.50, 1.6), mat=mat_conc, bevel=0.06, broken_top=True, seed=13, weathering=w_conc)

    # Передняя стена (левое/правое крыло и перемычка над шлюзом)
    make_beveled_block("Wall_Front_L", (4.4, 3.9, 1.4), (-4.0, 1.95, 5.4), mat=mat_conc, bevel=0.07, weathering=w_conc)
    make_beveled_block("Wall_Front_R", (4.4, 3.9, 1.4), (4.0, 1.95, 5.4), mat=mat_conc, bevel=0.07, weathering=w_conc)
    make_beveled_block("Wall_Front_Header", (3.8, 1.05, 1.4), (0.0, 3.45, 5.4), mat=mat_conc, bevel=0.06, weathering=w_conc)

    # Бронированная крыша-плита с карнизом
    make_beveled_block("Bunker_Roof", (13.4, 0.72, 12.2), (0.0, 4.22, 0.2), mat=mat_conc, bevel=0.09, weathering=w_conc)

    # Угловые контрфорсы-волнорезы
    for cx in [-6.1, 6.1]:
        for cz in [-5.5, 5.8]:
            make_beveled_block(f"Buttress_{int(cx)}_{int(cz)}", (1.85, 4.0, 1.85), (cx, 2.0, cz), (0.0, 45.0, 0.0), mat=mat_conc, bevel=0.08, weathering=w_conc)

    # Пулеметные амбразуры с бронезаслонками
    make_beveled_block("DECOR_Slit_L", (0.25, 0.65, 1.7), (-5.7, 2.05, -1.5), mat=mat_steel, bevel=0.03)
    make_beveled_block("DECOR_Slit_R", (0.25, 0.65, 1.7), (5.7, 2.05, -1.5), mat=mat_steel, bevel=0.03)

    # Гнутая арматура в проломе правой стены и бетонный щебень
    make_rebar_cluster("DECOR_BreachRebar", (5.6, 1.9, 1.6), (0.2, 0.2, 0.4), 7, mat_rust, seed=21)
    make_rubble_pile("DECOR_BreachRubble", (6.2, 0.0, 1.6), 1.6, 8, mat_conc, seed=22, weathering=w_conc)

    # 2. Входной бронешлюз и распахнутая гермодверь со штурвалом
    make_beveled_block("Airlock_L", (0.9, 3.25, 3.4), (-2.4, 1.62, 7.2), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Airlock_R", (0.9, 3.25, 3.4), (2.4, 1.62, 7.2), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Airlock_Threshold", (4.8, 0.16, 0.45), (0.0, 0.08, 8.6), mat=mat_hazard, bevel=0.03)
    make_beveled_block("BlastDoor_Leaf", (0.26, 2.85, 2.2), (-1.9, 1.55, 6.2), (0.0, -55.0, 0.0), mat=mat_steel, bevel=0.04)
    make_beveled_block("DECOR_BlastDoor_Rib1", (0.32, 0.18, 2.0), (-1.9, 2.15, 6.2), (0.0, -55.0, 0.0), mat=mat_rust, bevel=0.02)
    make_beveled_block("DECOR_BlastDoor_Rib2", (0.32, 0.18, 2.0), (-1.9, 0.95, 6.2), (0.0, -55.0, 0.0), mat=mat_rust, bevel=0.02)

    # 3. Крыша: мачта связи, радарная тарелка и вытяжки
    make_beveled_block("DECOR_AntennaMast", (0.14, 3.8, 0.14), (4.2, 6.1, -2.5), mat=mat_steel, bevel=0.02)
    dish_prof = [(0.05, 0.0), (0.45, 0.10), (0.88, 0.30), (0.92, 0.34)]
    make_lathe_vessel("DECOR_RadarDish", dish_prof, (4.2, 7.6, -2.5), mat_rivets, segs=16)

    # 4. Интерьер командного пункта
    # Тактическая консоль с CRT-экраном
    make_beveled_block("CommandTable", (2.4, 0.9, 1.8), (0.0, 0.45, 1.0), mat=mat_steel, bevel=0.04, weathering=w_conc)
    make_beveled_block("DECOR_CommandCRT", (1.8, 0.06, 1.2), (0.0, 0.92, 1.0), mat=mat_screen, bevel=0.01)

    # Двухъярусная койка, локер и поддон под лут-контейнер
    make_beveled_block("Bunk_Frame", (1.2, 2.2, 2.6), (4.2, 1.1, -1.8), mat=mat_steel, bevel=0.03)
    make_beveled_block("Locker_Unit", (1.8, 2.4, 0.7), (4.2, 1.2, 2.4), mat=mat_rust, bevel=0.04)
    make_beveled_block("LootPallet", (1.8, 0.22, 1.8), (0.0, 0.11, -2.5), mat=mat_rust, bevel=0.03)

    # Потолочные вентиляционные короба
    make_beveled_block("DECOR_VentDuct_L", (0.45, 0.40, 10.2), (-2.4, 3.65, 0.0), mat=mat_rivets, bevel=0.03)
    make_beveled_block("DECOR_VentDuct_R", (0.45, 0.40, 10.2), (2.4, 3.65, 0.0), mat=mat_rivets, bevel=0.03)

    export_glb(OUT_PATH)


if __name__ == "__main__":
    build()
