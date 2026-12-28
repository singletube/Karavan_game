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
var _skeleton: Skeleton3D = null
var _head_bone_idx: int = -1
var _head_yaw_cur: float = 0.0
var _head_pitch_cur: float = 0.0
var _base_rot_y: float = 0.0
var _collision_body: StaticBody3D = null


func _ready() -> void:
	_base_rot_y = rotation.y
	_build_model()
	_build_collision()
	call_deferred("_snap_to_ground")
	if is_inside_tree():
		get_tree().create_timer(0.25).timeout.connect(_snap_to_ground)


func _process(delta: float) -> void:
	anim_phase += delta * 1.8
	_update_head_look(delta)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "NPCCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	body.add_child(col)
	add_child(body)
	_collision_body = body


func _snap_to_ground() -> void:
	if not is_inside_tree():
		return
	var gx: float = global_position.x
	var gz: float = global_position.z
	var terrain_y: float = DesertGenerator.get_height(gx, gz)
	var target_y: float = terrain_y

	var space := get_world_3d().direct_space_state if get_world_3d() else null
	if space:
		var excl: Array[RID] = []
		if _collision_body and is_instance_valid(_collision_body):
			excl.append(_collision_body.get_rid())
		var p_node := get_parent()
		if p_node and is_instance_valid(p_node):
			for sib in p_node.get_children():
				if sib is CollisionObject3D:
					excl.append((sib as CollisionObject3D).get_rid())

		var from_pt := Vector3(gx, terrain_y + 2.5, gz)
		var to_pt := Vector3(gx, terrain_y - 2.0, gz)
		var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt)
		query.collision_mask = 1
		query.collide_with_areas = false
		query.exclude = excl
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var n: Vector3 = hit.get("normal", Vector3.UP)
			var hit_y: float = (hit.get("position") as Vector3).y
			if n.y > 0.55 and hit_y <= terrain_y + 1.15 and hit_y >= terrain_y - 0.5:
				target_y = maxf(terrain_y, hit_y)

	global_position.y = target_y - 0.02


func _update_head_look(delta: float) -> void:
	if not _skeleton or _head_bone_idx == -1 or not is_inside_tree():
		return
	var nearest_p: Node3D = null
	var min_d2: float = 81.0 # 9.0 m
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			var d2: float = global_position.distance_squared_to((p as Node3D).global_position)
			if d2 < min_d2:
				min_d2 = d2
				nearest_p = p as Node3D

	var target_yaw: float = 0.0
	var target_pitch: float = 0.0
	if nearest_p:
		# Плавно поворачиваем тело NPC лицом к игроку (модель смотрит в -Z)
		var p_parent := get_parent() as Node3D
		if p_parent and is_instance_valid(p_parent):
			var to_p: Vector3 = p_parent.to_local(nearest_p.global_position) - position
			if Vector2(to_p.x, to_p.z).length_squared() > 0.25:
				var desired_body_yaw: float = atan2(-to_p.x, -to_p.z)
				rotation.y = lerp_angle(rotation.y, desired_body_yaw, minf(delta * 3.5, 1.0))

		var local_p: Vector3 = to_local(nearest_p.global_position + Vector3(0.0, 1.55, 0.0))
		# Модель смотрит в -Z в локальном пространстве
		var fwd_dist: float = -local_p.z
		if fwd_dist > 0.35:
			target_yaw = clampf(atan2(-local_p.x, fwd_dist), -0.65, 0.65)
			target_pitch = clampf(atan2(local_p.y - 1.62, Vector2(local_p.x, fwd_dist).length()), -0.25, 0.25)
	else:
		rotation.y = lerp_angle(rotation.y, _base_rot_y, minf(delta * 2.0, 1.0))

	_head_yaw_cur = lerpf(_head_yaw_cur, target_yaw, minf(delta * 5.0, 1.0))
	_head_pitch_cur = lerpf(_head_pitch_cur, target_pitch, minf(delta * 5.0, 1.0))
	if absf(_head_yaw_cur) > 0.004 or absf(_head_pitch_cur) > 0.004:
		var q_rot := Quaternion.from_euler(Vector3(_head_pitch_cur, _head_yaw_cur, 0.0))
		_skeleton.set_bone_pose_rotation(_head_bone_idx, _skeleton.get_bone_pose_rotation(_head_bone_idx) * q_rot)


func _build_model() -> void:
	var preset_name: String = PRESET_NAMES.get(npc_type, "Trader")
	var model_root := HumanSurvivorCustomizer.instantiate_customized(preset_name)
	if model_root == null:
		push_warning("CampNPC3D: failed to instantiate human model for %s" % preset_name)
		return

	add_child(model_root)
	_enable_shadows_recursive(model_root)

	_skeleton = model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton:
		_head_bone_idx = _skeleton.find_bone("Bip01 Head")

	anim_player = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player:
		var use_friendly: bool = (npc_type == NPCType.TRAVELER or npc_type == NPCType.TRADER)
		var target_anim: String = "Idle_Friendly" if use_friendly else "Idle"
		var anim_name: StringName = _find_anim_name(anim_player, target_anim)
		if anim_name == &"":
			anim_name = _find_anim_name(anim_player, "Idle")
		if anim_name != &"":
			var anim_res: Animation = anim_player.get_animation(anim_name)
			if anim_res:
				anim_res.loop_mode = Animation.LOOP_LINEAR
			anim_player.play(anim_name)
			anim_player.seek(randf() * 3.5, true)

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
