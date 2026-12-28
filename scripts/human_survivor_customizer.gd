class_name HumanSurvivorCustomizer
extends RefCounted

## Универсальный конфигуратор реалистичной 3D-модели Выжившего (`human_survivor_template.glb`).
## Поддерживает пресеты: "Courier" (игрок), "Trader", "Mechanic", "Commander", "Traveler".

const TEMPLATE_SCENE_PATH := "res://models/humans/human_survivor_template.glb"

const ALL_SLOTS: Array[String] = [
	"Slot_Back_Rucksack",
	"Slot_Back_Rifle",
	"Slot_Back_Radio",
	"Slot_Head_Goggles",
	"Slot_Prop_Wrench",
	"Slot_Prop_StaffLantern",
]

const PRESETS: Dictionary = {
	"Courier": {
		"slots": [],
		"tint": Color(0.68, 0.70, 0.72),
	},
	"Trader": {
		"slots": ["Slot_Back_Rucksack", "Slot_Back_Rifle"],
		"tint": Color(0.76, 0.58, 0.54),
	},
	"Mechanic": {
		"slots": ["Slot_Head_Goggles", "Slot_Prop_Wrench"],
		"tint": Color(0.52, 0.60, 0.70),
	},
	"Commander": {
		"slots": ["Slot_Back_Radio", "Slot_Back_Rifle"],
		"tint": Color(0.56, 0.66, 0.50),
	},
	"Traveler": {
		"slots": ["Slot_Back_Rucksack", "Slot_Prop_StaffLantern"],
		"tint": Color(0.74, 0.66, 0.56),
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

	var active_slots: Array = cfg.get("slots", [])
	var tint: Color = cfg.get("tint", Color(0.68, 0.70, 0.72))

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)

	for mi in meshes:
		var n: String = mi.name
		if n == "Body_Main" or n == "Body_Head":
			mi.visible = true
			_apply_body_tint(mi, tint)
		elif n.begins_with("Slot_"):
			mi.visible = active_slots.has(n)

static func _apply_body_tint(mi: MeshInstance3D, tint: Color) -> void:
	if mi.mesh == null:
		return
	for s_idx in range(mi.mesh.get_surface_count()):
		var base_mat: Material = mi.get_active_material(s_idx)
		if not (base_mat is BaseMaterial3D):
			continue
		var mname: String = base_mat.resource_name
		if mname.contains("Visor"):
			continue
		var dup: BaseMaterial3D = base_mat.duplicate()
		dup.albedo_color = tint
		mi.set_surface_override_material(s_idx, dup)

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)
