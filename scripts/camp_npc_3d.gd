extends Node3D

class_name CampNPC3D

# =========================================================================
# 3D МОДЕЛИ ПОВСТАНЦЕВ-ТОРГОВЦЕВ И ЗАЩИТНИКОВ ЛАГЕРЯ (HIGH-POLY BLENDER GLB)
# =========================================================================
# 1. Торговец Фарид: плащ-дастер, шемаг, патронташ, латунная кибер-рука, винтовка
# 2. Оружейник Гассан: фартук кузнеца, маска сварщика, кибер-глаз, разводной ключ, дробовик
# 3. Капитан Башир: тактический бронежилет, берет с кокардой, рация с антенной, снайперка
# 4. Путник-кочевник: терракотовое пончо, широкополая шляпа, рюкзак, посох с фонарём

enum NPCType { TRADER, MECHANIC, COMMANDER, TRAVELER }

const NPC_GLB_PATHS := {
	NPCType.TRADER: "res://models/npcs/npc_trader.glb",
	NPCType.MECHANIC: "res://models/npcs/npc_mechanic.glb",
	NPCType.COMMANDER: "res://models/npcs/npc_commander.glb",
	NPCType.TRAVELER: "res://models/npcs/npc_traveler.glb",
}

@export var npc_type: NPCType = NPCType.TRADER
@export var npc_name: String = "Торговец Фарид"

var torso_node: Node3D
var head_node: Node3D
var r_arm: Node3D
var l_arm: Node3D
var prop_tool: Node3D
var anim_phase: float = 0.0

var _torso_base_y: float = 0.96
var _head_base_y: float = 1.48


func _ready() -> void:
	_build_model()


func _process(delta: float) -> void:
	anim_phase += delta * 1.8

	# Живое дыхание
	if torso_node:
		torso_node.position.y = _torso_base_y + sin(anim_phase) * 0.012
	if head_node:
		head_node.position.y = _head_base_y + sin(anim_phase) * 0.014
		head_node.rotation.y = sin(anim_phase * 0.35) * 0.08

	if r_arm:
		if npc_type == NPCType.TRAVELER:
			# Путник приветственно приподнимает руку и помахивает каравану
			r_arm.rotation.x = -deg_to_rad(115.0) + sin(anim_phase * 1.4) * 0.14
			r_arm.rotation.z = deg_to_rad(18.0) + sin(anim_phase * 2.4) * 0.12
		else:
			r_arm.rotation.x = sin(anim_phase) * 0.04

	if l_arm:
		l_arm.rotation.x = -sin(anim_phase) * 0.035

	# Покачивание инструмента
	if prop_tool:
		prop_tool.rotation.z = deg_to_rad(15.0) + sin(anim_phase * 1.2) * 0.06


func _build_model() -> void:
	var glb_path: String = NPC_GLB_PATHS.get(npc_type, NPC_GLB_PATHS[NPCType.TRADER])
	var packed := ResourceLoader.load(glb_path) as PackedScene
	if packed == null:
		push_warning("CampNPC3D: failed to load NPC model: %s" % glb_path)
		return

	var model_root := packed.instantiate()
	add_child(model_root)
	_enable_shadows_recursive(model_root)

	torso_node = model_root.find_child("TorsoNode", true, false) as Node3D
	head_node = model_root.find_child("HeadNode", true, false) as Node3D
	l_arm = model_root.find_child("LeftArmNode", true, false) as Node3D
	r_arm = model_root.find_child("RightArmNode", true, false) as Node3D
	prop_tool = model_root.find_child("PropToolNode", true, false) as Node3D

	if torso_node:
		_torso_base_y = torso_node.position.y
	if head_node:
		_head_base_y = head_node.position.y

	if npc_type == NPCType.TRAVELER:
		var lantern_pt := model_root.find_child("LanternPoint", true, false) as Node3D
		if lantern_pt:
			var staff_light := OmniLight3D.new()
			staff_light.light_color = Color(1.0, 0.78, 0.35)
			staff_light.light_energy = 1.8
			staff_light.omni_range = 8.0
			lantern_pt.add_child(staff_light)


static func _enable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_enable_shadows_recursive(child)
