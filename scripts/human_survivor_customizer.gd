class_name HumanSurvivorCustomizer
extends RefCounted

## Конфигуратор фотореалистичных 3D-моделей людей Microsoft Rocketbox (`models/humans/human_*.glb`).
## Поддерживает пресеты: "Courier" (игрок), "Trader", "Mechanic", "Commander", "Traveler".

const PRESET_SCENES: Dictionary = {
	"Courier": "res://models/humans/human_courier.glb",
	"Commander": "res://models/humans/human_commander.glb",
	"Mechanic": "res://models/humans/human_mechanic.glb",
	"Trader": "res://models/humans/human_trader.glb",
	"Traveler": "res://models/humans/human_traveler.glb",
	"ScoutFemale": "res://models/humans/human_scout_f1.glb",
	"ScoutFemale2": "res://models/humans/human_scout_f2.glb",
}

const TEMPLATE_SCENE_PATH := "res://models/humans/human_courier.glb"

static func instantiate_customized(preset_or_config: Variant = "Courier") -> Node3D:
	var preset_name: String = "Courier"
	if typeof(preset_or_config) == TYPE_STRING:
		preset_name = preset_or_config
	elif typeof(preset_or_config) == TYPE_DICTIONARY:
		preset_name = str(preset_or_config.get("preset", "Courier"))

	var path: String = PRESET_SCENES.get(preset_name, "")
	if path.is_empty():
		var lower_name: String = preset_name.to_lower()
		for k: String in PRESET_SCENES.keys():
			if k.to_lower() == lower_name:
				path = PRESET_SCENES[k]
				break
	if path.is_empty():
		path = TEMPLATE_SCENE_PATH

	var packed: PackedScene = ResourceLoader.load(path) as PackedScene
	if packed == null:
		push_error("HumanSurvivorCustomizer: failed to load human model: " + path)
		return null
	return packed.instantiate() as Node3D
