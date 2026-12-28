import sys
sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
import math
import bpy
import bmesh
from dungeon_common import (
    clear_scene, make_pbr_mat, make_beveled_block, make_arched_wall,
    make_fluted_column, make_rubble_pile, make_lathe_vessel, export_glb,
    g2b, apply_box_uv, paint_weathering
)

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\dungeons\ancient_temple_ruins.glb"


def build():
    clear_scene()

    mat_stone = make_pbr_mat("TempleStone", "ancient_temple_stone.png", tint=(0.82, 0.75, 0.65), roughness=0.88)
    mat_stone_dark = make_pbr_mat("TempleStoneDark", "red_canyon_rock.png", tint=(0.68, 0.54, 0.44), roughness=0.92)
    mat_bronze = make_pbr_mat("TempleBronze", "blued_metal.png", tint=(0.62, 0.48, 0.24), roughness=0.45, metallic=0.82)
    mat_gold = make_pbr_mat("TempleGold", "blued_metal.png", tint=(0.85, 0.68, 0.22), roughness=0.30, metallic=0.92)
    mat_clay = make_pbr_mat("TempleUrn", "adobe_brick.png", tint=(0.56, 0.40, 0.30), roughness=0.90)

    blood_spots = [(0.0, 2.05, 0.0, 2.2), (-3.2, 1.9, -2.2, 1.4), (3.4, 1.2, -2.2, 1.2)]
    w_stone = {"base_tint": (0.85, 0.80, 0.74), "blood_spots": blood_spots}

    # 1. Трехъярусный стилобат (верх площадки ровно Y=1.0м)
    make_beveled_block("Stylobate_Tier1", (15.4, 0.36, 15.4), (0.0, 0.18, 0.0), mat=mat_stone_dark, bevel=0.05, weathering=w_stone)
    make_beveled_block("Stylobate_Tier2", (14.2, 0.34, 14.2), (0.0, 0.53, 0.0), mat=mat_stone, bevel=0.05, weathering=w_stone)
    make_beveled_block("Stylobate_Tier3", (12.8, 0.30, 12.8), (0.0, 0.85, 0.0), mat=mat_stone_dark, bevel=0.04, weathering=w_stone)

    # Парадные ступени со стороны +Z
    make_beveled_block("Stairs_Step1", (7.8, 0.28, 1.6), (0.0, 0.14, 8.2), mat=mat_stone_dark, bevel=0.04, weathering=w_stone)
    make_beveled_block("Stairs_Step2", (7.2, 0.28, 1.5), (0.0, 0.42, 7.3), mat=mat_stone, bevel=0.04, weathering=w_stone)
    make_beveled_block("Stairs_Step3", (6.6, 0.28, 1.4), (0.0, 0.70, 6.5), mat=mat_stone_dark, bevel=0.04, weathering=w_stone)

    # 2. Обелиск с пирамидионом
    make_beveled_block("Obelisk_Base", (1.65, 1.0, 1.65), (5.6, 0.50, 9.2), mat=mat_stone_dark, bevel=0.06, weathering=w_stone)
    make_beveled_block("Obelisk_Shaft", (0.95, 4.6, 0.95), (5.6, 3.30, 9.2), (0.0, 45.0, 0.0), mat=mat_stone, bevel=0.08, broken_top=False, weathering=w_stone)
    make_beveled_block("Obelisk_Tip", (0.62, 0.75, 0.62), (5.6, 5.85, 9.2), (0.0, 45.0, 0.0), mat=mat_gold, bevel=0.04)

    # 3. 4 каннелированные колонны фасада + архитрав и сломанный фронтон
    for idx, cx in enumerate([-4.8, -1.8, 1.8, 4.8]):
        make_fluted_column(f"FacadeCol_{idx}", 0.52, 5.9, (cx, 1.0, 4.6), mat_shaft=mat_stone, mat_cap=mat_stone_dark, flutes=16, seed=10 + idx, weathering=w_stone)

    make_beveled_block("Architrave", (12.2, 0.78, 1.55), (0.0, 7.28, 4.6), mat=mat_stone, bevel=0.06, broken_top=True, seed=21, weathering=w_stone)
    make_beveled_block("Pediment_Mid", (8.2, 0.68, 1.35), (-0.6, 8.00, 4.6), mat=mat_stone_dark, bevel=0.06, broken_top=True, seed=22, weathering=w_stone)
    make_beveled_block("Pediment_Peak", (4.4, 0.65, 1.15), (-1.2, 8.65, 4.6), mat=mat_stone, bevel=0.05, broken_top=True, seed=23, weathering=w_stone)

    # Задняя левая накренившаяся колонна
    make_fluted_column("RearCol_Lean", 0.52, 5.4, (-4.6, 1.0, -3.6), rot_deg_g=(9.0, 0.0, -7.0), mat_shaft=mat_stone, mat_cap=mat_stone_dark, broken_top=True, seed=31, weathering=w_stone)

    # Задняя правая обрушенная колонна и упавшие барабаны
    make_fluted_column("RearCol_Stub", 0.52, 2.1, (4.8, 1.0, -3.8), mat_shaft=mat_stone, mat_cap=mat_stone_dark, broken_top=True, seed=32, weathering=w_stone)
    make_fluted_column("FallenDrum_1", 0.48, 2.2, (3.2, 1.48, -2.0), rot_deg_g=(0.0, 35.0, 86.0), mat_shaft=mat_stone, mat_cap=mat_stone_dark, broken_top=True, seed=33, weathering=w_stone)

    # 4. Стены святилища с рваными разрушенными верхами и арочными нишами
    make_arched_wall("Sanctum_BackWall", 11.8, 4.5, 1.1, 2.6, 3.2, (0.0, 3.25, -4.8), mat=mat_stone_dark, pointed=True, broken_top=True, seed=41, weathering=w_stone)
    make_arched_wall("Sanctum_LeftWall", 7.8, 3.8, 1.0, 2.2, 2.6, (-5.8, 2.9, -0.8), rot_y_deg=90.0, mat=mat_stone_dark, pointed=False, broken_top=True, seed=42, weathering=w_stone)
    make_beveled_block("Sanctum_RightWall", (1.1, 2.8, 6.2), (5.8, 2.4, -1.6), mat=mat_stone_dark, bevel=0.06, broken_top=True, seed=43, weathering=w_stone)

    # Погребальные урны в нишах и на постаментах
    urn_prof = [(0.08, 0.0), (0.20, 0.18), (0.22, 0.36), (0.11, 0.54), (0.14, 0.64)]
    make_lathe_vessel("DECOR_Urn_1", urn_prof, (-4.9, 1.0, -2.5), mat_clay)
    make_lathe_vessel("DECOR_Urn_2", urn_prof, (-4.9, 1.0, 0.5), mat_clay)

    # 5. Приоткрытый каменный саркофаг
    make_beveled_block("Sarcophagus_Body", (1.6, 1.05, 3.0), (-3.4, 1.52, -2.2), mat=mat_stone_dark, bevel=0.06, weathering=w_stone)
    make_beveled_block("Sarcophagus_Lid", (1.75, 0.24, 3.15), (-3.15, 2.15, -2.1), (12.0, 0.0, 9.0), mat=mat_stone, bevel=0.05, weathering=w_stone)

    # 6. Центральный ступенчатый жертвенник (верх Y=2.05м под сундук и лут!)
    make_beveled_block("Altar_Base", (3.3, 0.72, 3.3), (0.0, 1.36, 0.0), mat=mat_stone_dark, bevel=0.05, weathering=w_stone)
    make_beveled_block("Altar_Top", (2.6, 0.34, 2.6), (0.0, 1.88, 0.0), mat=mat_stone, bevel=0.04, weathering=w_stone)

    # Бронзовые чаши огня по бокам алтаря
    brazier_prof = [(0.22, 0.0), (0.14, 0.25), (0.16, 1.05), (0.40, 1.25), (0.36, 1.32)]
    make_lathe_vessel("Brazier_Left", brazier_prof, (-2.5, 1.0, 0.0), mat_bronze)
    make_lathe_vessel("Brazier_Right", brazier_prof, (2.5, 1.0, 0.0), mat_bronze)

    # Декоративные обломки и щебень вокруг храма
    make_rubble_pile("DECOR_Rubble_L", (-7.6, 0.0, 4.0), 1.8, 7, mat_stone_dark, seed=51, weathering=w_stone)
    make_rubble_pile("DECOR_Rubble_R", (7.4, 0.0, -3.5), 1.6, 6, mat_stone, seed=52, weathering=w_stone)

    export_glb(OUT_PATH)


if __name__ == "__main__":
    build()
