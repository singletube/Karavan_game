class_name ZombieCyborgCustomizer
extends RefCounted

## Универсальный конфигуратор модульного шаблона Зомби-Киборга (`zombie_cyborg_template.glb`).
## Позволяет на лету (или из пресета / словаря / random seed) менять:
## - органические и кибернетические конечности (левая/правая рука, левая/правая нога);
## - импланты головы и челюсти (черепные пластины L/R, полный визор, рога-сирены, респиратор, кислотный распылитель);
## - импланты торса и спины (грудной реактор с рёбрами, тяжёлая броня, экзо-позвоночник, хим-баллоны);
## - оружие кибер-рук (клинки-рипперы L/R, осадный молот-крушитель, био-плазменная пушка);
## - одежду и экипировку (тактический жилет, плащ-капюшон кочевника, штаны-карго, пояс с батареями, ботинки);
## - цвета (свечение глаз/ядра, оттенок кожи, цвет металла брони, цвет жилета и штанов).

const TEMPLATE_SCENE_PATH := "res://models/zombies/zombie_cyborg_template.glb"

## Все доступные модульные слоты в `zombie_cyborg_template.glb`:
const ALL_SLOTS: Array[String] = [
	# Голова и челюсть (04_HeadImplants)
	"Slot_Head_CranialPlate_L",
	"Slot_Head_CranialPlate_R",
	"Slot_Head_Visor_Full",
	"Slot_Head_SirenHorns",
	"Slot_Jaw_Respirator",
	"Slot_Jaw_AcidSpitter",
	# Торс и спина (05_TorsoBackImplants)
	"Slot_Torso_ChestCore_R",
	"Slot_Torso_HeavyArmor",
	"Slot_Back_ExoSpine",
	"Slot_Back_ChemTanks",
	# Руки, наплечники и оружие (06_CyberArms)
	"Slot_Pauldron_L",
	"Slot_Pauldron_R",
	"Slot_ArmL_CyberClaw",
	"Slot_ArmL_Weapon_Blade",
	"Slot_ArmR_CyberClaw",
	"Slot_ArmR_Weapon_Blade",
	"Slot_ArmR_Weapon_Crusher",
	"Slot_ArmR_Weapon_Cannon",
	# Ноги и ботинки (07_CyberLegsBoots)
	"Slot_LegL_CyberStrut",
	"Slot_LegR_CyberStrut",
	"Slot_Boot_L",
	"Slot_Boot_R",
	# Одежда и ремни (03_Clothing)
	"Slot_Cloth_TacticalVest",
	"Slot_Cloth_RagsHood",
	"Slot_Cloth_CargoPants_Asym",
	"Slot_Cloth_CargoPants_Short",
	"Slot_Cloth_BeltHarness",
]

## Готовые пресеты под все игровые типы врагов (Walker, Runner, Brute, Spitter, Screamer, Exploder, Crawler)
const PRESETS: Dictionary = {
	# 1. WALKER: Стандартный штурмовой зомби-киборг
	"Walker": {
		"organic_limbs": {"arm_l": false, "arm_r": true, "leg_l": false, "leg_r": true},
		"slots": [
			"Slot_Head_CranialPlate_L", "Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R", "Slot_Back_ExoSpine",
			"Slot_Pauldron_L", "Slot_ArmL_CyberClaw", "Slot_ArmL_Weapon_Blade",
			"Slot_LegL_CyberStrut", "Slot_Boot_R",
			"Slot_Cloth_TacticalVest", "Slot_Cloth_CargoPants_Asym"
		],
		"colors": {
			"glow_color": Color(1.0, 0.08, 0.02),
			"skin_tint": Color(0.68, 0.64, 0.60),
			"armor_tint": Color(0.45, 0.46, 0.48),
			"shirt_tint": Color(0.46, 0.44, 0.38),
			"pants_tint": Color(0.40, 0.42, 0.45),
		}
	},
	"default_walker": {
		"organic_limbs": {"arm_l": false, "arm_r": true, "leg_l": false, "leg_r": true},
		"slots": [
			"Slot_Head_CranialPlate_L", "Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R", "Slot_Back_ExoSpine",
			"Slot_Pauldron_L", "Slot_ArmL_CyberClaw", "Slot_ArmL_Weapon_Blade",
			"Slot_LegL_CyberStrut", "Slot_Boot_R",
			"Slot_Cloth_TacticalVest", "Slot_Cloth_CargoPants_Asym"
		],
		"colors": {
			"glow_color": Color(1.0, 0.08, 0.02),
			"skin_tint": Color(0.68, 0.64, 0.60),
			"armor_tint": Color(0.45, 0.46, 0.48),
			"shirt_tint": Color(0.46, 0.44, 0.38),
			"pants_tint": Color(0.40, 0.42, 0.45),
		}
	},

	# 2. RUNNER: Скоростной преследователь-потрошитель (двойные клинки, визор, синее плазменное свечение)
	"Runner": {
		"organic_limbs": {"arm_l": false, "arm_r": false, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_Visor_Full", "Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R", "Slot_Back_ExoSpine",
			"Slot_ArmL_CyberClaw", "Slot_ArmL_Weapon_Blade",
			"Slot_ArmR_CyberClaw", "Slot_ArmR_Weapon_Blade",
			"Slot_LegL_CyberStrut", "Slot_LegR_CyberStrut",
			"Slot_Cloth_TacticalVest", "Slot_Cloth_CargoPants_Short", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(0.08, 0.65, 1.0),
			"skin_tint": Color(0.56, 0.56, 0.58),
			"armor_tint": Color(0.30, 0.33, 0.38),
			"shirt_tint": Color(0.28, 0.30, 0.34),
			"pants_tint": Color(0.24, 0.25, 0.28),
		}
	},
	"dual_blade_stalker": {
		"organic_limbs": {"arm_l": false, "arm_r": false, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_Visor_Full", "Slot_Head_SirenHorns",
			"Slot_Torso_ChestCore_R", "Slot_Back_ExoSpine",
			"Slot_ArmL_CyberClaw", "Slot_ArmL_Weapon_Blade",
			"Slot_ArmR_CyberClaw", "Slot_ArmR_Weapon_Blade",
			"Slot_LegL_CyberStrut", "Slot_LegR_CyberStrut",
			"Slot_Cloth_TacticalVest", "Slot_Cloth_CargoPants_Short", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(0.08, 0.65, 1.0),
			"skin_tint": Color(0.56, 0.56, 0.58),
			"armor_tint": Color(0.30, 0.33, 0.38),
			"shirt_tint": Color(0.28, 0.30, 0.34),
			"pants_tint": Color(0.24, 0.25, 0.28),
		}
	},

	# 3. BRUTE: Тяжелый киборг-танк (массивная броня, осадный молот, двойные наплечники, оранжевый свет)
	"Brute": {
		"organic_limbs": {"arm_l": false, "arm_r": false, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_CranialPlate_L", "Slot_Head_Visor_Full", "Slot_Jaw_Respirator",
			"Slot_Torso_HeavyArmor", "Slot_Back_ExoSpine",
			"Slot_Pauldron_L", "Slot_Pauldron_R",
			"Slot_ArmL_CyberClaw", "Slot_ArmR_CyberClaw", "Slot_ArmR_Weapon_Crusher",
			"Slot_LegL_CyberStrut", "Slot_LegR_CyberStrut",
			"Slot_Cloth_CargoPants_Short", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(1.0, 0.38, 0.02),
			"skin_tint": Color(0.78, 0.74, 0.72),
			"armor_tint": Color(0.55, 0.50, 0.45),
			"shirt_tint": Color(0.5, 0.5, 0.5),
			"pants_tint": Color(0.75, 0.68, 0.58),
		}
	},
	"heavy_siege_brute": {
		"organic_limbs": {"arm_l": false, "arm_r": false, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_CranialPlate_L", "Slot_Head_Visor_Full", "Slot_Jaw_Respirator",
			"Slot_Torso_HeavyArmor", "Slot_Back_ExoSpine",
			"Slot_Pauldron_L", "Slot_Pauldron_R",
			"Slot_ArmL_CyberClaw", "Slot_ArmR_CyberClaw", "Slot_ArmR_Weapon_Crusher",
			"Slot_LegL_CyberStrut", "Slot_LegR_CyberStrut",
			"Slot_Cloth_CargoPants_Short", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(1.0, 0.38, 0.02),
			"skin_tint": Color(0.78, 0.74, 0.72),
			"armor_tint": Color(0.55, 0.50, 0.45),
			"shirt_tint": Color(0.5, 0.5, 0.5),
			"pants_tint": Color(0.75, 0.68, 0.58),
		}
	},

	# 4. SPITTER: Био-химический плеватель (сопло в челюсти, мешок яда, хим-баллоны, пушка, кислотно-зеленый свет)
	"Spitter": {
		"organic_limbs": {"arm_l": true, "arm_r": false, "leg_l": true, "leg_r": false},
		"slots": [
			"Slot_Head_CranialPlate_R", "Slot_Jaw_AcidSpitter",
			"Slot_Torso_ChestCore_R", "Slot_Back_ChemTanks",
			"Slot_Pauldron_R", "Slot_ArmR_CyberClaw", "Slot_ArmR_Weapon_Cannon",
			"Slot_LegR_CyberStrut", "Slot_Boot_L",
			"Slot_Cloth_RagsHood", "Slot_Cloth_CargoPants_Asym"
		],
		"colors": {
			"glow_color": Color(0.20, 0.92, 0.10),
			"skin_tint": Color(0.52, 0.58, 0.48),
			"armor_tint": Color(0.35, 0.40, 0.34),
			"shirt_tint": Color(0.38, 0.42, 0.32),
			"pants_tint": Color(0.32, 0.35, 0.30),
		}
	},
	"toxic_bio_spitter": {
		"organic_limbs": {"arm_l": true, "arm_r": false, "leg_l": true, "leg_r": false},
		"slots": [
			"Slot_Head_CranialPlate_R", "Slot_Jaw_AcidSpitter",
			"Slot_Torso_ChestCore_R", "Slot_Back_ChemTanks",
			"Slot_Pauldron_R", "Slot_ArmR_CyberClaw", "Slot_ArmR_Weapon_Cannon",
			"Slot_LegR_CyberStrut", "Slot_Boot_L",
			"Slot_Cloth_RagsHood", "Slot_Cloth_CargoPants_Asym"
		],
		"colors": {
			"glow_color": Color(0.20, 0.92, 0.10),
			"skin_tint": Color(0.52, 0.58, 0.48),
			"armor_tint": Color(0.35, 0.40, 0.34),
			"shirt_tint": Color(0.38, 0.42, 0.32),
			"pants_tint": Color(0.32, 0.35, 0.30),
		}
	},

	# 5. SCREAMER: Акустическая сирена (височные рога-резонаторы, визор, открытый респиратор, пурпурный свет)
	"Screamer": {
		"organic_limbs": {"arm_l": false, "arm_r": true, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_SirenHorns", "Slot_Head_Visor_Full", "Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R", "Slot_Back_ExoSpine",
			"Slot_ArmL_CyberClaw", "Slot_ArmL_Weapon_Blade",
			"Slot_LegL_CyberStrut", "Slot_LegR_CyberStrut",
			"Slot_Cloth_TacticalVest", "Slot_Cloth_CargoPants_Short", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(0.85, 0.15, 1.0),
			"skin_tint": Color(0.58, 0.50, 0.56),
			"armor_tint": Color(0.36, 0.30, 0.38),
			"shirt_tint": Color(0.26, 0.22, 0.28),
			"pants_tint": Color(0.22, 0.18, 0.24),
		}
	},

	# 6. EXPLODER: Нестабильный киборг-камикадзе (открытое искрящееся ядро, батареи, баллоны, пульсирующее багрово-янтарное свечение)
	"Exploder": {
		"organic_limbs": {"arm_l": false, "arm_r": false, "leg_l": false, "leg_r": true},
		"slots": [
			"Slot_Head_CranialPlate_L", "Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R", "Slot_Back_ChemTanks",
			"Slot_Pauldron_L", "Slot_ArmL_CyberClaw", "Slot_ArmR_CyberClaw",
			"Slot_LegL_CyberStrut", "Slot_Boot_R",
			"Slot_Cloth_TacticalVest", "Slot_Cloth_CargoPants_Asym", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(1.0, 0.22, 0.04),
			"skin_tint": Color(0.85, 0.72, 0.65),
			"armor_tint": Color(0.48, 0.38, 0.32),
			"shirt_tint": Color(0.35, 0.25, 0.20),
			"pants_tint": Color(0.30, 0.22, 0.18),
		}
	},

	# 8. JUGGERNAUT (Мини-босс старой войны: тяжёлая броня, осадный молот и огненное ядро)
	"Juggernaut": {
		"organic_limbs": {"arm_l": false, "arm_r": false, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_Visor_Full", "Slot_Head_SirenHorns", "Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R", "Slot_Torso_HeavyArmor", "Slot_Back_ExoSpine", "Slot_Back_ChemTanks",
			"Slot_Pauldron_L", "Slot_Pauldron_R",
			"Slot_ArmL_CyberClaw", "Slot_ArmL_Weapon_Blade",
			"Slot_ArmR_CyberClaw", "Slot_ArmR_Weapon_Crusher",
			"Slot_LegL_CyberStrut", "Slot_LegR_CyberStrut",
			"Slot_Cloth_TacticalVest", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(1.8, 0.25, 0.04),
			"skin_tint": Color(0.32, 0.28, 0.26),
			"armor_tint": Color(0.18, 0.19, 0.22),
			"shirt_tint": Color(0.20, 0.18, 0.17),
			"pants_tint": Color(0.18, 0.18, 0.20),
		}
	},

	# 7. CRAWLER: Быстрый низкий механический разведчик (двойные бионические ноги, темный воронёный титан)
	"Crawler": {
		"organic_limbs": {"arm_l": false, "arm_r": true, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_Visor_Full", "Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R", "Slot_Back_ExoSpine",
			"Slot_ArmL_CyberClaw", "Slot_ArmL_Weapon_Blade",
			"Slot_LegL_CyberStrut", "Slot_LegR_CyberStrut",
			"Slot_Cloth_CargoPants_Short", "Slot_Cloth_BeltHarness"
		],
		"colors": {
			"glow_color": Color(1.0, 0.75, 0.10),
			"skin_tint": Color(0.70, 0.75, 0.72),
			"armor_tint": Color(0.32, 0.35, 0.40),
			"shirt_tint": Color(0.20, 0.22, 0.25),
			"pants_tint": Color(0.18, 0.20, 0.24),
		}
	},

	# 9. RIFLEMAN (Киборг-стрелок с автоматом: тактический жилет, оптический прицел в глазу, правая рука под автомат)
	"Rifleman": {
		"organic_limbs": {"arm_l": false, "arm_r": true, "leg_l": false, "leg_r": true},
		"slots": [
			"Slot_Head_CranialPlate_R",
			"Slot_Jaw_Respirator",
			"Slot_Torso_ChestCore_R",
			"Slot_Back_ExoSpine",
			"Slot_ArmL_CyberClaw",
			"Slot_Pauldron_L",
			"Slot_LegL_CyberStrut",
			"Slot_Boot_R",
			"Slot_Cloth_TacticalVest",
			"Slot_Cloth_CargoPants_Asym",
			"Slot_Cloth_BeltHarness",
		],
		"colors": {
			"glow_color": Color(1.0, 0.22, 0.04),
			"skin_tint": Color(0.84, 0.82, 0.76),
			"armor_tint": Color(0.54, 0.56, 0.52),
			"shirt_tint": Color(0.58, 0.56, 0.44),
			"pants_tint": Color(0.42, 0.45, 0.40),
		}
	},

	# 10. LASERGUNNER (Тяжёлый киборг с лазерной винтовкой: полный визор, батареи на спине, плазменный спектр)
	"Lasergunner": {
		"organic_limbs": {"arm_l": false, "arm_r": true, "leg_l": false, "leg_r": false},
		"slots": [
			"Slot_Head_Visor_Full",
			"Slot_Jaw_Respirator",
			"Slot_Torso_HeavyArmor",
			"Slot_Back_ChemTanks",
			"Slot_ArmL_CyberClaw",
			"Slot_Pauldron_L",
			"Slot_Pauldron_R",
			"Slot_LegL_CyberStrut",
			"Slot_LegR_CyberStrut",
			"Slot_Cloth_CargoPants_Short",
			"Slot_Cloth_BeltHarness",
		],
		"colors": {
			"glow_color": Color(0.08, 0.82, 1.0),
			"skin_tint": Color(0.76, 0.80, 0.84),
			"armor_tint": Color(0.46, 0.52, 0.62),
			"shirt_tint": Color(0.38, 0.42, 0.50),
			"pants_tint": Color(0.35, 0.38, 0.44),
		}
	},
}

const SKIN_PALETTES: Array[Color] = [
	Color(0.92, 0.88, 0.80), # Трупно-бледный
	Color(0.78, 0.72, 0.60), # Обожжённый солнцем пустыни
	Color(0.68, 0.74, 0.78), # Синюшный некроз
	Color(0.84, 0.86, 0.68), # Желтушное разложение
	Color(0.58, 0.54, 0.52), # Обугленный пепельный
	Color(0.82, 0.68, 0.64), # Кроваво-воспалённый
	Color(0.70, 0.78, 0.64), # Токсично-оливковый
	Color(0.86, 0.76, 0.62), # Мумифицированная охра
]

const CLOTH_PALETTES: Array[Color] = [
	Color(0.76, 0.68, 0.52), # Пустынный хаки
	Color(0.48, 0.54, 0.42), # Выцветшая олива
	Color(0.64, 0.42, 0.34), # Ржавые лохмотья
	Color(0.34, 0.36, 0.38), # Угольно-тактический
	Color(0.82, 0.78, 0.70), # Выгоревшая пыльная ткань
	Color(0.42, 0.48, 0.54), # Промасленный сланец
	Color(0.54, 0.30, 0.30), # Засохшая кровь / бордо
	Color(0.68, 0.58, 0.44), # Иранский песчаный камуфляж
]

const ARMOR_PALETTES: Array[Color] = [
	Color(0.62, 0.66, 0.72), # Воронёная сталь
	Color(0.72, 0.48, 0.38), # Проржавевший металл
	Color(0.76, 0.68, 0.54), # Пустынный окрас
	Color(0.48, 0.54, 0.46), # Армейский зелёный
	Color(0.38, 0.40, 0.44), # Закопчённый хром
	Color(0.78, 0.64, 0.40), # Индустриальная латунь
]

const GLOW_PALETTES: Array[Color] = [
	Color(1.0, 0.08, 0.03),  # Красный (агрессия)
	Color(1.0, 0.38, 0.04),  # Оранжевый (индустриальный)
	Color(0.18, 1.0, 0.12),  # Кислотно-зелёный
	Color(0.08, 0.78, 1.0),  # Плазменно-голубой
	Color(0.85, 0.16, 1.0),  # Нестабильный фиолетовый
	Color(0.85, 0.94, 1.0),  # Холодный белый сканер
]

const CLOTH_TEXTURES: Array[String] = [
	"res://models/zombies/textures/cloth_desert_camo.png",
	"res://models/zombies/textures/cloth_tactical_black.png",
	"res://models/zombies/textures/cloth_wasteland_rags.png",
	"res://models/zombies/textures/cloth_hazmat_rust.png",
	"res://models/zombies/textures/cloth_military_olive.png",
	"res://models/zombies/textures/cloth_crimson_nomad.png",
]

static var _cloth_tex_cache: Dictionary = {}

static func _get_cloth_tex(idx: int) -> Texture2D:
	if CLOTH_TEXTURES.is_empty():
		return null
	var i: int = posmod(idx, CLOTH_TEXTURES.size())
	var p: String = CLOTH_TEXTURES[i]
	if not _cloth_tex_cache.has(p):
		if ResourceLoader.exists(p):
			_cloth_tex_cache[p] = load(p) as Texture2D
		elif FileAccess.file_exists(p):
			var img := Image.load_from_file(ProjectSettings.globalize_path(p))
			if img and not img.is_empty():
				_cloth_tex_cache[p] = ImageTexture.create_from_image(img)
	return _cloth_tex_cache.get(p, null) as Texture2D

## Инстанцирует модульный шаблон и сразу применяет пресет или словарь конфигурации.
static func instantiate_customized(preset_or_config: Variant = "default_walker") -> Node3D:
	var packed: PackedScene = load(TEMPLATE_SCENE_PATH)
	if packed == null:
		push_error("ZombieCyborgCustomizer: Не найден шаблон " + TEMPLATE_SCENE_PATH)
		return null
	var instance: Node3D = packed.instantiate()
	if typeof(preset_or_config) == TYPE_STRING:
		apply_preset(instance, preset_or_config)
	elif typeof(preset_or_config) == TYPE_DICTIONARY:
		apply_config(instance, preset_or_config)
	return instance

## Применяет конфигурацию под конкретный игровой тип врага с поддержкой seed-рандомизации (для разнообразия пехоты)
static func apply_for_enemy_type(model_root: Node3D, type_name: String, seed_val: int = 0) -> void:
	var cfg := get_config_for_type(type_name, seed_val)
	apply_config(model_root, cfg)

## Возвращает конфигурационный словарь для типа врага
static func get_config_for_type(type_name: String, seed_val: int = 0) -> Dictionary:
	var actual_seed: int = seed_val
	if actual_seed == 0:
		actual_seed = randi()
	if type_name == "Walker":
		return generate_walker_variant(actual_seed)
	var matched_key: String = ""
	if PRESETS.has(type_name):
		matched_key = type_name
	else:
		var lower_name: String = type_name.to_lower()
		for k: String in PRESETS.keys():
			if k.to_lower() == lower_name:
				matched_key = k
				break
	if matched_key.is_empty():
		return generate_walker_variant(actual_seed)
	return _mutate_preset_variant(PRESETS[matched_key], matched_key, actual_seed)

static func _mutate_preset_variant(base_cfg: Dictionary, type_name: String, seed_val: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var organic: Dictionary = base_cfg.get("organic_limbs", {}).duplicate(true)
	var slots: Array[String] = []
	for s in base_cfg.get("slots", []):
		slots.append(str(s))
	var colors: Dictionary = base_cfg.get("colors", {}).duplicate(true)

	# 1. Вариативность цвета и текстур кожи, одежды и брони
	var skin_c: Color = SKIN_PALETTES[rng.randi() % SKIN_PALETTES.size()]
	var base_skin: Color = colors.get("skin_tint", skin_c)
	colors["skin_tint"] = base_skin.lerp(skin_c, rng.randf_range(0.45, 0.85))

	var armor_c: Color = ARMOR_PALETTES[rng.randi() % ARMOR_PALETTES.size()]
	colors["shirt_tex_idx"] = rng.randi() % CLOTH_TEXTURES.size()
	colors["pants_tex_idx"] = rng.randi() % CLOTH_TEXTURES.size()
	colors["shirt_tint"] = Color(rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0))
	colors["pants_tint"] = Color(rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0))
	colors["armor_tint"] = (colors.get("armor_tint", armor_c) as Color).lerp(armor_c, rng.randf_range(0.35, 0.80))

	# 2. Вариативность свечения глазных имплантов (сохраняем тематику спецклассов)
	var base_glow: Color = colors.get("glow_color", Color(1.0, 0.1, 0.04))
	match type_name:
		"Lasergunner":
			var lg_glows: Array[Color] = [Color(0.06, 0.84, 1.0), Color(0.18, 0.62, 1.0), Color(0.30, 0.96, 0.95)]
			colors["glow_color"] = lg_glows[rng.randi() % lg_glows.size()]
		"Spitter":
			var sp_glows: Array[Color] = [Color(0.18, 1.0, 0.10), Color(0.45, 1.0, 0.06), Color(0.08, 0.92, 0.38)]
			colors["glow_color"] = sp_glows[rng.randi() % sp_glows.size()]
		"Exploder":
			var ex_glows: Array[Color] = [Color(1.0, 0.36, 0.02), Color(1.0, 0.56, 0.05), Color(1.0, 0.18, 0.02)]
			colors["glow_color"] = ex_glows[rng.randi() % ex_glows.size()]
		"Rifleman":
			var rf_glows: Array[Color] = [Color(1.0, 0.18, 0.03), Color(1.0, 0.44, 0.05), Color(0.95, 0.08, 0.12), Color(0.85, 0.92, 1.0)]
			colors["glow_color"] = rf_glows[rng.randi() % rf_glows.size()]
		_:
			if rng.randf() < 0.42:
				colors["glow_color"] = GLOW_PALETTES[rng.randi() % GLOW_PALETTES.size()]
			else:
				colors["glow_color"] = Color(
					clampf(base_glow.r + rng.randf_range(-0.12, 0.12), 0.05, 1.0),
					clampf(base_glow.g + rng.randf_range(-0.12, 0.12), 0.02, 1.0),
					clampf(base_glow.b + rng.randf_range(-0.12, 0.12), 0.02, 1.0)
				)

	# 3. Вариативность глазных / головных имплантов (0, 1 или 2 светящихся глаза)
	var head_slots: Array[String] = ["Slot_Head_CranialPlate_L", "Slot_Head_CranialPlate_R", "Slot_Head_Visor_Full"]
	for hs in head_slots:
		slots.erase(hs)
	var h_roll: float = rng.randf()
	if type_name == "Lasergunner" or type_name == "Juggernaut":
		if h_roll < 0.65:
			slots.append("Slot_Head_Visor_Full")
		elif h_roll < 0.85:
			slots.append("Slot_Head_CranialPlate_R")
		else:
			slots.append("Slot_Head_CranialPlate_L")
	elif type_name == "Rifleman":
		if h_roll < 0.45:
			slots.append("Slot_Head_CranialPlate_R")
		elif h_roll < 0.72:
			slots.append("Slot_Head_CranialPlate_L")
		elif h_roll < 0.90:
			slots.append("Slot_Head_Visor_Full")
	else:
		if h_roll < 0.36:
			slots.append("Slot_Head_CranialPlate_L")
		elif h_roll < 0.68:
			slots.append("Slot_Head_CranialPlate_R")
		elif h_roll < 0.88:
			slots.append("Slot_Head_Visor_Full")

	# 4. Вариативность одежды и мелких обвесов
	if type_name != "Juggernaut" and type_name != "Brute" and not slots.has("Slot_Torso_HeavyArmor"):
		slots.erase("Slot_Cloth_TacticalVest")
		slots.erase("Slot_Cloth_RagsHood")
		var cloth_roll: float = rng.randf()
		if cloth_roll < 0.50:
			slots.append("Slot_Cloth_TacticalVest")
		elif cloth_roll < 0.82:
			slots.append("Slot_Cloth_RagsHood")

	if rng.randf() < 0.50:
		if not slots.has("Slot_Cloth_BeltHarness"):
			slots.append("Slot_Cloth_BeltHarness")
	elif type_name != "Juggernaut":
		slots.erase("Slot_Cloth_BeltHarness")

	if type_name != "Screamer" and rng.randf() < 0.14:
		if not slots.has("Slot_Head_SirenHorns"):
			slots.append("Slot_Head_SirenHorns")

	if rng.randf() < 0.50 and not slots.has("Slot_Pauldron_L"):
		slots.append("Slot_Pauldron_L")
	if type_name != "Rifleman" and rng.randf() < 0.40 and not slots.has("Slot_Pauldron_R"):
		slots.append("Slot_Pauldron_R")

	# Гарантируем чистую правую руку под винтовку у стрелков
	if type_name == "Rifleman" or type_name == "Lasergunner":
		organic["arm_r"] = true
		slots.erase("Slot_ArmR_CyberClaw")
		slots.erase("Slot_ArmR_Weapon_Blade")
		slots.erase("Slot_ArmR_Weapon_Crusher")
		slots.erase("Slot_ArmR_Weapon_Cannon")

	return {
		"organic_limbs": organic,
		"slots": slots,
		"colors": colors,
	}

## Применяет именованный пресет из `PRESETS`.
static func apply_preset(model_root: Node3D, preset_name: String) -> void:
	var cfg: Dictionary = get_config_for_type(preset_name, 0)
	apply_config(model_root, cfg)

## Применяет произвольный словарь конфигурации (`organic_limbs`, `slots`, `colors`).
static func apply_config(model_root: Node3D, cfg: Dictionary) -> void:
	if model_root == null:
		return

	var org: Dictionary = cfg.get("organic_limbs", {"arm_l": false, "arm_r": true, "leg_l": false, "leg_r": true})
	var active_slots: Array = cfg.get("slots", [])

	# 1. Переключаем видимость органических частей тела и модульных слотов
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)

	for mi in meshes:
		var n: String = mi.name
		if n == "Body_TorsoHead":
			mi.visible = true
		elif n == "Body_Arm_L":
			mi.visible = bool(org.get("arm_l", true))
		elif n == "Body_Arm_R":
			mi.visible = bool(org.get("arm_r", true))
		elif n == "Body_Leg_L":
			mi.visible = bool(org.get("leg_l", true))
		elif n == "Body_Leg_R":
			mi.visible = bool(org.get("leg_r", true))
		elif n.begins_with("Slot_"):
			mi.visible = active_slots.has(n)

	# 2. Применяем кастомные оттенки материалов (индивидуально для данного экземпляра)
	if cfg.has("colors"):
		var col_dict: Dictionary = cfg["colors"]
		apply_colors(model_root, col_dict)
		if col_dict.has("glow_color"):
			model_root.set_meta("glow_color", col_dict["glow_color"])

## Меняет цвета свечения, кожи, брони и одежды только на данном экземпляре модели.
static func apply_colors(model_root: Node3D, colors: Dictionary) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)

	var mat_Overrides: Dictionary = {}
	for mi in meshes:
		if not mi.visible or mi.mesh == null:
			continue
		var surf_count: int = mi.mesh.get_surface_count()
		for s_idx in range(surf_count):
			var base_mat: Material = mi.get_active_material(s_idx)
			if not (base_mat is BaseMaterial3D):
				continue
			var mname: String = base_mat.resource_name
			if not mat_Overrides.has(mname):
				var dup: BaseMaterial3D = base_mat.duplicate()
				if mname.contains("Glow") and colors.has("glow_color"):
					var gc: Color = colors["glow_color"]
					dup.albedo_color = gc
					dup.emission_enabled = true
					dup.emission = gc
					dup.emission_energy_multiplier = 2.1
				elif mname.contains("Skin") and colors.has("skin_tint"):
					dup.albedo_color = colors["skin_tint"]
				elif (mname.contains("Steel") or mname.contains("GunMetal")) and colors.has("armor_tint"):
					dup.albedo_color = colors["armor_tint"]
				elif mname.contains("Shirt"):
					var stex := _get_cloth_tex(int(colors.get("shirt_tex_idx", 0)))
					if stex:
						dup.albedo_texture = stex
					if colors.has("shirt_tint"):
						dup.albedo_color = colors["shirt_tint"]
				elif mname.contains("Pants"):
					var ptex := _get_cloth_tex(int(colors.get("pants_tex_idx", 1)))
					if ptex:
						dup.albedo_texture = ptex
					if colors.has("pants_tint"):
						dup.albedo_color = colors["pants_tint"]
				mat_Overrides[mname] = dup
			mi.set_surface_override_material(s_idx, mat_Overrides[mname])

## Создает интересные вариации для стандартных ходоков-зомби (Walker), чтобы толпа не выглядела клонами
static func generate_walker_variant(seed_val: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var cyber_left_arm: bool = rng.randf() < 0.72
	var cyber_right_arm: bool = rng.randf() < 0.34
	var cyber_left_leg: bool = rng.randf() < 0.66
	var cyber_right_leg: bool = rng.randf() < 0.28

	var slots: Array[String] = []

	# Голова: 1 глаз слева, 1 глаз справа, полный визор (2 глаза), или без глазного импланта (0 фонарей)
	var head_roll: float = rng.randf()
	if head_roll < 0.36:
		slots.append("Slot_Head_CranialPlate_L")
	elif head_roll < 0.66:
		slots.append("Slot_Head_CranialPlate_R")
	elif head_roll < 0.85:
		slots.append("Slot_Head_Visor_Full")
	if rng.randf() < 0.14:
		slots.append("Slot_Head_SirenHorns")
	if rng.randf() < 0.72:
		slots.append("Slot_Jaw_Respirator")

	# Торс
	var torso_roll: float = rng.randf()
	if torso_roll < 0.58:
		slots.append("Slot_Torso_ChestCore_R")
	elif torso_roll < 0.84:
		slots.append("Slot_Torso_HeavyArmor")
	if rng.randf() < 0.78:
		slots.append("Slot_Back_ExoSpine")
	elif rng.randf() < 0.35:
		slots.append("Slot_Back_ChemTanks")

	# Руки
	if cyber_left_arm:
		slots.append("Slot_ArmL_CyberClaw")
		if rng.randf() < 0.72:
			slots.append("Slot_ArmL_Weapon_Blade")
	if rng.randf() < 0.62:
		slots.append("Slot_Pauldron_L")

	if cyber_right_arm:
		slots.append("Slot_ArmR_CyberClaw")
		if rng.randf() < 0.50:
			slots.append("Slot_ArmR_Weapon_Blade")
		elif rng.randf() < 0.25:
			slots.append("Slot_ArmR_Weapon_Crusher")
	if rng.randf() < 0.38:
		slots.append("Slot_Pauldron_R")

	# Ноги
	if cyber_left_leg:
		slots.append("Slot_LegL_CyberStrut")
	else:
		slots.append("Slot_Boot_L")
	if cyber_right_leg:
		slots.append("Slot_LegR_CyberStrut")
	else:
		slots.append("Slot_Boot_R")

	# Одежда
	if not slots.has("Slot_Torso_HeavyArmor"):
		var vest_roll: float = rng.randf()
		if vest_roll < 0.52:
			slots.append("Slot_Cloth_TacticalVest")
		elif vest_roll < 0.84:
			slots.append("Slot_Cloth_RagsHood")
	slots.append("Slot_Cloth_CargoPants_Short" if (cyber_left_leg and cyber_right_leg) else "Slot_Cloth_CargoPants_Asym")
	if rng.randf() < 0.55:
		slots.append("Slot_Cloth_BeltHarness")

	var glow_c: Color = GLOW_PALETTES[rng.randi() % GLOW_PALETTES.size()]
	var skin_c: Color = SKIN_PALETTES[rng.randi() % SKIN_PALETTES.size()]
	var armor_c: Color = ARMOR_PALETTES[rng.randi() % ARMOR_PALETTES.size()]
	return {
		"organic_limbs": {
			"arm_l": not cyber_left_arm,
			"arm_r": not cyber_right_arm,
			"leg_l": not cyber_left_leg,
			"leg_r": not cyber_right_leg,
		},
		"slots": slots,
		"colors": {
			"glow_color": glow_c,
			"skin_tint": skin_c,
			"armor_tint": armor_c,
			"shirt_tex_idx": rng.randi() % CLOTH_TEXTURES.size(),
			"pants_tex_idx": rng.randi() % CLOTH_TEXTURES.size(),
			"shirt_tint": Color(rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0)),
			"pants_tint": Color(rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0), rng.randf_range(0.84, 1.0)),
		}
	}

## Генерирует случайную осмысленную конфигурацию зомби-киборга по `seed_val`.
static func generate_random_config(seed_val: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var cyber_arm_l: bool = rng.randf() < 0.70
	var cyber_arm_r: bool = rng.randf() < 0.45 or (not cyber_arm_l)
	var cyber_leg_l: bool = rng.randf() < 0.65
	var cyber_leg_r: bool = rng.randf() < 0.35

	var slots: Array[String] = []

	# Голова
	var head_roll: float = rng.randf()
	if head_roll < 0.45:
		slots.append("Slot_Head_CranialPlate_L")
	elif head_roll < 0.75:
		slots.append("Slot_Head_CranialPlate_R")
	else:
		slots.append("Slot_Head_Visor_Full")
	if rng.randf() < 0.25:
		slots.append("Slot_Head_SirenHorns")

	# Челюсть
	if rng.randf() < 0.70:
		slots.append("Slot_Jaw_Respirator")
	else:
		slots.append("Slot_Jaw_AcidSpitter")

	# Торс и спина
	if rng.randf() < 0.65:
		slots.append("Slot_Torso_ChestCore_R")
	else:
		slots.append("Slot_Torso_HeavyArmor")

	if rng.randf() < 0.70:
		slots.append("Slot_Back_ExoSpine")
	else:
		slots.append("Slot_Back_ChemTanks")

	# Руки и оружие
	if cyber_arm_l:
		slots.append("Slot_ArmL_CyberClaw")
		if rng.randf() < 0.65:
			slots.append("Slot_Pauldron_L")
		if rng.randf() < 0.75:
			slots.append("Slot_ArmL_Weapon_Blade")
	if cyber_arm_r:
		slots.append("Slot_ArmR_CyberClaw")
		if rng.randf() < 0.55:
			slots.append("Slot_Pauldron_R")
		var w_roll: float = rng.randf()
		if w_roll < 0.45:
			slots.append("Slot_ArmR_Weapon_Blade")
		elif w_roll < 0.75:
			slots.append("Slot_ArmR_Weapon_Crusher")
		else:
			slots.append("Slot_ArmR_Weapon_Cannon")

	# Ноги и ботинки
	if cyber_leg_l:
		slots.append("Slot_LegL_CyberStrut")
	else:
		slots.append("Slot_Boot_L")
	if cyber_leg_r:
		slots.append("Slot_LegR_CyberStrut")
	else:
		slots.append("Slot_Boot_R")

	# Одежда
	if not slots.has("Slot_Torso_HeavyArmor"):
		slots.append("Slot_Cloth_TacticalVest" if rng.randf() < 0.65 else "Slot_Cloth_RagsHood")
	if cyber_leg_l and cyber_leg_r:
		slots.append("Slot_Cloth_CargoPants_Short")
	else:
		slots.append("Slot_Cloth_CargoPants_Asym")
	if rng.randf() < 0.60:
		slots.append("Slot_Cloth_BeltHarness")

	var glow_palette: Array[Color] = [
		Color(1.0, 0.08, 0.02), # Красный (стандарт)
		Color(1.0, 0.38, 0.02), # Оранжевый (индустриальный)
		Color(0.15, 1.0, 0.08), # Кислотно-зелёный (био-хим)
		Color(0.08, 0.65, 1.0), # Плазменно-синий
		Color(0.75, 0.15, 1.0), # Фиолетовый (перегрузка ядра)
	]

	return {
		"organic_limbs": {
			"arm_l": not cyber_arm_l,
			"arm_r": not cyber_arm_r,
			"leg_l": not cyber_leg_l,
			"leg_r": not cyber_leg_r,
		},
		"slots": slots,
		"colors": {
			"glow_color": glow_palette[rng.randi() % glow_palette.size()],
			"skin_tint": Color(rng.randf_range(0.75, 1.0), rng.randf_range(0.78, 1.0), rng.randf_range(0.72, 0.96)),
			"armor_tint": Color(rng.randf_range(0.45, 0.90), rng.randf_range(0.45, 0.90), rng.randf_range(0.45, 0.95)),
			"shirt_tint": Color(rng.randf_range(0.55, 0.95), rng.randf_range(0.55, 0.95), rng.randf_range(0.50, 0.90)),
			"pants_tint": Color(rng.randf_range(0.50, 0.90), rng.randf_range(0.55, 0.90), rng.randf_range(0.55, 0.95)),
		}
	}

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)
