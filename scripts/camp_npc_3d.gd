extends Node3D

class_name CampNPC3D

# =========================================================================
# 3D МОДЕЛИ ПОВСТАНЦЕВ-ТОРГОВЦЕВ И ЗАЩИТНИКОВ ЛАГЕРЯ (MODULAR HUMAN RIG)
# =========================================================================
# 1. Торговец Фарид: плащ-дастер, шемаг, борода, латунная кибер-рука, винтовка
# 2. Оружейник Гассан: фартук кузнеца, маска сварщика, борода, разводной ключ
# 3. Капитан Башир: тактический бронежилет, берет с кокардой, рация, винтовка
# 4. Путник-кочевник: терракотовое пончо, широкополая шляпа, рюкзак, посох с фонарём

enum NPCType { TRADER, MECHANIC, COMMANDER, TRAVELER }

const PRESET_NAMES := {
	NPCType.TRADER: "Trader",
	NPCType.MECHANIC: "Mechanic",
	NPCType.COMMANDER: "Commander",
	NPCType.TRAVELER: "Traveler",
}

@export var npc_type: NPCType = NPCType.TRADER
@export var npc_name: String = "Торговец Фарид"

var torso_node: Node3D
var head_node: Node3D
var r_arm: Node3D
var l_arm: Node3D
var prop_tool: Node3D
var anim_phase: float = 0.0
var anim_player: AnimationPlayer = null


func _ready() -> void:
	_build_model()


func _process(delta: float) -> void:
	anim_phase += delta * 1.8


func _build_model() -> void:
	var preset_name: String = PRESET_NAMES.get(npc_type, "Trader")
	var model_root := HumanSurvivorCustomizer.instantiate_customized(preset_name)
	if model_root == null:
		push_warning("CampNPC3D: failed to instantiate human_survivor_template.glb for %s" % preset_name)
		return

	add_child(model_root)
	_enable_shadows_recursive(model_root)

	anim_player = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player:
		var target_anim: String = "Idle_Friendly" if npc_type == NPCType.TRAVELER else "Idle"
		var anim_name: StringName = _find_anim_name(anim_player, target_anim)
		if anim_name == &"":
			anim_name = _find_anim_name(anim_player, "Idle")
		if anim_name != &"":
			var anim_res: Animation = anim_player.get_animation(anim_name)
			if anim_res:
				anim_res.loop_mode = Animation.LOOP_LINEAR
			anim_player.play(anim_name)
			anim_player.seek(randf() * 1.5, true)

	if npc_type == NPCType.TRAVELER:
		var lantern_pt := model_root.find_child("LanternPoint", true, false) as Node3D
		if lantern_pt:
			var staff_light := OmniLight3D.new()
			staff_light.light_color = Color(1.0, 0.78, 0.35)
			staff_light.light_energy = 1.8
			staff_light.omni_range = 8.0
			lantern_pt.add_child(staff_light)


static func _find_anim_name(ap: AnimationPlayer, wanted: String) -> StringName:
	if ap.has_animation(wanted):
		return StringName(wanted)
	var lower_w: String = wanted.to_lower()
	for a_name in ap.get_animation_list():
		if String(a_name).to_lower().contains(lower_w):
			return a_name
	return &""


static func _enable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_enable_shadows_recursive(child)
