class_name HumanSurvivorCustomizer
extends RefCounted

## Универсальный конфигуратор модульного шаблона Выжившего (`human_survivor_template.glb`).
## Поддерживает пресеты: "Courier" (игрок), "Trader", "Mechanic", "Commander", "Traveler".

const TEMPLATE_SCENE_PATH := "res://models/humans/human_survivor_template.glb"

const ALL_SLOTS: Array[String] = [
	# Базовая одежда
	"Slot_Cloth_BaseShirt",
	"Slot_Cloth_CargoPants",
	"Slot_Boot_L",
	"Slot_Boot_R",
	# Голова и лицо
	"Slot_Hat_Cowboy",
	"Slot_Head_Shemagh",
	"Slot_Head_Beret",
	"Slot_Head_WeldingMask",
	"Slot_Face_Bandana",
	"Slot_Face_Beard",
	# Торс и спина
	"Slot_Torso_DusterCoat",
	"Slot_Torso_TacticalVest",
	"Slot_Torso_LeatherApron",
	"Slot_Torso_NomadPoncho",
	"Slot_Back_Rucksack",
	"Slot_Back_Rifle",
	"Slot_Back_Radio",
	# Снаряжение и инструменты
	"Slot_ArmL_BrassProsthetic",
	"Slot_Belt_Holster",
	"Slot_Prop_Wrench",
	"Slot_Prop_StaffLantern",
]

const PRESETS: Dictionary = {
	"Courier": {
		"organic_limbs": {"arm_l": true, "arm_r": true, "leg_l": true, "leg_r": true},
		"slots": [
			"Slot_Cloth_BaseShirt", "Slot_Cloth_CargoPants", "Slot_Boot_L", "Slot_Boot_R",
			"Slot_Hat_Cowboy", "Slot_Face_Bandana",
			"Slot_Torso_DusterCoat", "Slot_Belt_Holster"
		],
		"colors": {
			"skin_tint": Color(0.95, 0.88, 0.82),
			"duster_tint": Color(0.72, 0.56, 0.42),
			"shirt_tint": Color(0.65, 0.58, 0.48),
			"pants_tint": Color(0.45, 0.42, 0.36),
			"shemagh_tint": Color(0.78, 0.32, 0.22),
		}
	},
	"Trader": {
		"organic_limbs": {"arm_l": false, "arm_r": true, "leg_l": true, "leg_r": true},
		"slots": [
			"Slot_Cloth_BaseShirt", "Slot_Cloth_CargoPants", "Slot_Boot_L", "Slot_Boot_R",
			"Slot_Head_Shemagh", "Slot_Face_Beard",
			"Slot_Torso_DusterCoat", "Slot_ArmL_BrassProsthetic",
			"Slot_Back_Rifle", "Slot_Belt_Holster"
		],
		"colors": {
			"skin_tint": Color(0.88, 0.78, 0.68),
			"duster_tint": Color(0.58, 0.42, 0.30),
			"shirt_tint": Color(0.72, 0.64, 0.52),
			"pants_tint": Color(0.38, 0.34, 0.28),
			"shemagh_tint": Color(0.86, 0.76, 0.60),
		}
	},
	"Mechanic": {
		"organic_limbs": {"arm_l": true, "arm_r": true, "leg_l": true, "leg_r": true},
		"slots": [
			"Slot_Cloth_BaseShirt", "Slot_Cloth_CargoPants", "Slot_Boot_L", "Slot_Boot_R",
			"Slot_Head_WeldingMask", "Slot_Face_Beard",
			"Slot_Torso_LeatherApron", "Slot_Prop_Wrench"
		],
		"colors": {
			"skin_tint": Color(0.86, 0.74, 0.64),
			"shirt_tint": Color(0.44, 0.42, 0.38),
			"pants_tint": Color(0.32, 0.34, 0.36),
			"leather_tint": Color(0.36, 0.24, 0.16),
		}
	},
	"Commander": {
		"organic_limbs": {"arm_l": true, "arm_r": true, "leg_l": true, "leg_r": true},
		"slots": [
			"Slot_Cloth_BaseShirt", "Slot_Cloth_CargoPants", "Slot_Boot_L", "Slot_Boot_R",
			"Slot_Head_Beret", "Slot_Face_Beard",
			"Slot_Torso_TacticalVest", "Slot_Back_Radio", "Slot_Back_Rifle", "Slot_Belt_Holster"
		],
		"colors": {
			"skin_tint": Color(0.88, 0.78, 0.68),
			"shirt_tint": Color(0.38, 0.42, 0.34),
			"pants_tint": Color(0.34, 0.36, 0.30),
			"kevlar_tint": Color(0.32, 0.36, 0.28),
			"beret_tint": Color(0.58, 0.12, 0.12),
		}
	},
	"Traveler": {
		"organic_limbs": {"arm_l": true, "arm_r": true, "leg_l": true, "leg_r": true},
		"slots": [
			"Slot_Cloth_BaseShirt", "Slot_Cloth_CargoPants", "Slot_Boot_L", "Slot_Boot_R",
			"Slot_Hat_Cowboy", "Slot_Face_Bandana",
			"Slot_Torso_NomadPoncho", "Slot_Back_Rucksack", "Slot_Prop_StaffLantern"
		],
		"colors": {
			"skin_tint": Color(0.84, 0.72, 0.62),
			"shirt_tint": Color(0.58, 0.50, 0.40),
			"pants_tint": Color(0.40, 0.35, 0.28),
			"poncho_tint": Color(0.76, 0.38, 0.24),
			"shemagh_tint": Color(0.72, 0.58, 0.44),
		}
	},
}

static func instantiate_customized(preset_or_config: Variant = "Courier") -> Node3D:
	var packed: PackedScene = ResourceLoader.load(TEMPLATE_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("HumanSurvivorCustomizer: failed to load template: " + TEMPLATE_SCENE_PATH)
		return null
	var instance: Node3D = packed.instantiate()
	if typeof(preset_or_config) == TYPE_STRING:
		apply_preset(instance, preset_or_config)
	elif typeof(preset_or_config) == TYPE_DICTIONARY:
		apply_config(instance, preset_or_config)
	return instance

static func apply_preset(model_root: Node3D, preset_name: String) -> void:
	var cfg: Dictionary = PRESETS.get(preset_name, {})
	if cfg.is_empty():
		var lower_name: String = preset_name.to_lower()
		for k: String in PRESETS.keys():
			if k.to_lower() == lower_name:
				cfg = PRESETS[k]
				break
	if cfg.is_empty():
		cfg = PRESETS["Courier"]
	apply_config(model_root, cfg)

static func apply_config(model_root: Node3D, cfg: Dictionary) -> void:
	if model_root == null:
		return

	var org: Dictionary = cfg.get("organic_limbs", {"arm_l": true, "arm_r": true, "leg_l": true, "leg_r": true})
	var active_slots: Array = cfg.get("slots", [])

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)

	for mi in meshes:
		var n: String = mi.name
		if n == "Body_Head" or n == "Body_Torso" or n == "Body_TorsoHead":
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

	if cfg.has("colors"):
		apply_colors(model_root, cfg["colors"])

static func apply_colors(model_root: Node3D, colors: Dictionary) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)

	var mat_overrides: Dictionary = {}
	for mi in meshes:
		if not mi.visible or mi.mesh == null:
			continue
		var surf_count: int = mi.mesh.get_surface_count()
		for s_idx in range(surf_count):
			var base_mat: Material = mi.get_active_material(s_idx)
			if not (base_mat is BaseMaterial3D):
				continue
			var mname: String = base_mat.resource_name
			if not mat_overrides.has(mname):
				var dup: BaseMaterial3D = base_mat.duplicate()
				if mname.contains("HumanSkin") and colors.has("skin_tint"):
					dup.albedo_color = colors["skin_tint"]
				elif mname.contains("Duster") and colors.has("duster_tint"):
					dup.albedo_color = colors["duster_tint"]
				elif mname.contains("BaseShirt") and colors.has("shirt_tint"):
					dup.albedo_color = colors["shirt_tint"]
				elif mname.contains("CargoPants") and colors.has("pants_tint"):
					dup.albedo_color = colors["pants_tint"]
				elif mname.contains("Shemagh") and colors.has("shemagh_tint"):
					dup.albedo_color = colors["shemagh_tint"]
				elif mname.contains("Poncho") and colors.has("poncho_tint"):
					dup.albedo_color = colors["poncho_tint"]
				elif mname.contains("Kevlar") and colors.has("kevlar_tint"):
					dup.albedo_color = colors["kevlar_tint"]
				elif mname.contains("Beret") and colors.has("beret_tint"):
					dup.albedo_color = colors["beret_tint"]
				elif mname.contains("Leather") and colors.has("leather_tint"):
					dup.albedo_color = colors["leather_tint"]
				mat_overrides[mname] = dup
			mi.set_surface_override_material(s_idx, mat_overrides[mname])

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)
