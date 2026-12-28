import sys
sys.path.insert(0, r"c:\Users\user\Documents\идет-караван-из-ирана\tools\dungeons")
from dungeon_common import (
    clear_scene, make_pbr_mat, make_beveled_block, make_rebar_cluster,
    make_rubble_pile, make_lathe_vessel, export_glb
)

OUT_PATH = r"c:\Users\user\Documents\идет-караван-из-ирана\models\dungeons\crawlspace_shelter_ruins.glb"


def build():
    clear_scene()

    mat_conc = make_pbr_mat("ShelterConcrete", "bunker_concrete.png", tint=(0.60, 0.59, 0.56), roughness=0.92)
    mat_sandstone = make_pbr_mat("ShelterStone", "red_canyon_rock.png", tint=(0.56, 0.42, 0.30), roughness=0.94)
    mat_steel = make_pbr_mat("ShelterSteel", "blued_metal.png", tint=(0.28, 0.30, 0.34), roughness=0.40, metallic=0.86)
    mat_rust = make_pbr_mat("ShelterRust", "corrugated_rust.png", tint=(0.48, 0.32, 0.24), roughness=0.70, metallic=0.62)
    mat_hazard = make_pbr_mat("ShelterHazard", "barrel_hazard.png", tint=(0.66, 0.54, 0.16), roughness=0.62)
    mat_wood = make_pbr_mat("ShelterWood", "caravan_wood_planks.png", tint=(0.58, 0.44, 0.32), roughness=0.86)
    mat_crt = make_pbr_mat("ShelterRadioCRT", "cyber_circuit.png", tint=(0.20, 0.85, 0.35), roughness=0.25, emission=(0.10, 0.72, 0.28), emission_strength=1.2)

    blood = [(0.0, 0.1, -3.5, 1.8), (0.0, 0.1, 1.8, 1.4)]
    w_conc = {"base_tint": (0.76, 0.74, 0.70), "blood_spots": blood}

    # 1. Основание пола заподлицо с песком (верх Y=0.0)
    make_beveled_block("Shelter_Floor", (14.0, 0.40, 16.0), (0.0, -0.20, 0.0), mat=mat_sandstone, bevel=0.04, weathering=w_conc)

    # 2. Подземная комната-схрон (Z: -6.5..-0.5, X: -4.4..+4.4, потолок 2.8м)
    make_beveled_block("Room_Wall_Back", (8.8, 3.2, 1.0), (0.0, 1.6, -6.5), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Room_Wall_Left", (1.0, 3.2, 6.0), (-4.4, 1.6, -3.5), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Room_Wall_Right", (1.0, 3.2, 6.0), (4.4, 1.6, -3.5), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Room_Ceiling", (8.8, 0.6, 6.0), (0.0, 2.9, -3.5), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Room_Front_L", (3.1, 3.2, 1.0), (-2.85, 1.6, -0.5), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Room_Front_R", (3.1, 3.2, 1.0), (2.85, 1.6, -0.5), mat=mat_conc, bevel=0.06, weathering=w_conc)

    # 3. Низкий тоннель-лаз (Z: -0.5..+4.2, ширина 2.6м, нижняя кромка балки на Y=1.48м!)
    make_beveled_block("Crawl_Wall_L", (1.6, 2.8, 4.7), (-2.1, 1.4, 1.85), mat=mat_conc, bevel=0.06, weathering=w_conc)
    make_beveled_block("Crawl_Wall_R", (1.6, 2.8, 4.7), (2.1, 1.4, 1.85), mat=mat_conc, bevel=0.06, weathering=w_conc)
    # Центр Y=1.88, высота 0.80 -> низ ровно 1.48м (чуть выше коллайдера 1.45м!)
    make_beveled_block("Crawl_Lintel", (2.6, 0.80, 4.7), (0.0, 1.88, 1.85), mat=mat_conc, bevel=0.05, weathering=w_conc)
    make_beveled_block("Crawl_HazardStripe", (2.6, 0.20, 0.10), (0.0, 1.58, 4.22), mat=mat_hazard, bevel=0.02)

    # Обваленные бетонные плиты, арматура и щебень над входом
    make_beveled_block("Collapsed_Slab1", (3.8, 1.1, 2.6), (0.0, 2.85, 2.8), (6.0, -12.0, 4.0), mat=mat_sandstone, bevel=0.08, broken_top=True, seed=31, weathering=w_conc)
    make_beveled_block("Collapsed_Slab2", (3.0, 0.75, 3.0), (0.3, 2.65, 1.0), (-4.0, 10.0, 0.0), mat=mat_conc, bevel=0.07, broken_top=True, seed=32, weathering=w_conc)
    make_rebar_cluster("DECOR_TunnelRebar", (0.0, 2.7, 4.3), (0.0, 0.3, 1.0), 6, mat_rust, seed=33)
    make_rubble_pile("DECOR_TunnelRubble", (2.6, 0.0, 4.8), 1.3, 6, mat_conc, seed=34, weathering=w_conc)

    # Полузасыпанный круглый бронелюк снаружи
    hatch_prof = [(0.0, 0.0), (1.1, 0.0), (1.1, 0.22), (0.35, 0.24), (0.35, 0.36), (0.0, 0.36)]
    hatch = make_lathe_vessel("Armored_Hatch", hatch_prof, (-3.2, 0.2, 5.2), mat_steel, segs=18)
    from dungeon_common import rot_g2b
    hatch.rotation_euler = rot_g2b(15.0, 0.0, -12.0)

    # Грибовидный вентиляционный дефлектор на крыше
    vent_prof = [(0.14, 0.0), (0.12, 1.5), (0.38, 1.65), (0.35, 1.82), (0.0, 1.92)]
    make_lathe_vessel("DECOR_RoofVent", vent_prof, (2.8, 2.9, -2.5), mat_rust, segs=12)

    # 4. Интерьер подземного схрона
    make_beveled_block("Bunk_Bed", (1.4, 0.42, 2.4), (-2.8, 0.21, -4.5), mat=mat_wood, bevel=0.03, weathering=w_conc)
    make_beveled_block("Radio_Desk", (1.8, 0.80, 0.9), (-2.8, 0.40, -1.8), mat=mat_steel, bevel=0.03, weathering=w_conc)
    make_beveled_block("DECOR_RadioUnit", (0.65, 0.35, 0.45), (-2.6, 0.98, -1.8), mat=mat_rust, bevel=0.02)
    make_beveled_block("DECOR_RadioDial", (0.28, 0.14, 0.05), (-2.6, 1.04, -1.55), mat=mat_crt, bevel=0.01)

    make_beveled_block("Supply_Rack", (0.72, 2.0, 2.8), (3.2, 1.0, -3.8), mat=mat_steel, bevel=0.03)
    barrel_prof = [(0.42, 0.0), (0.43, 0.55), (0.42, 1.1)]
    make_lathe_vessel("Water_Barrel", barrel_prof, (3.2, 0.0, -1.6), mat_steel, segs=14)

    export_glb(OUT_PATH)


if __name__ == "__main__":
    build()
