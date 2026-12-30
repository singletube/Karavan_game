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

const HumanAnimLib = preload("res://scripts/human_anim_library.gd")

const PRESET_NAMES := {
	NPCType.TRADER: "Trader",
	NPCType.MECHANIC: "Mechanic",
	NPCType.COMMANDER: "Commander",
	NPCType.TRAVELER: "Traveler",
}

@export var npc_type: NPCType = NPCType.TRADER
@export var npc_name: String = "Торговец Фарид"
@export var preset_override: String = ""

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
var _last_applied_head_delta: Quaternion = Quaternion.IDENTITY
var _last_final_head_q: Quaternion = Quaternion.IDENTITY
var _base_rot_y: float = 0.0
var _collision_body: StaticBody3D = null
var _idle_playlist: Array[StringName] = []
var _idle_idx: int = 0
var _idle_switch_timer: float = 5.0
var _wave_cooldown: float = 0.0
var _is_waving: bool = false
var _wave_timer: float = 0.0
var _is_talking: bool = false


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
	_update_npc_behavior_anim(delta)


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
			target_yaw = clampf(atan2(-local_p.x, fwd_dist), -0.42, 0.42)
			target_pitch = clampf(atan2(local_p.y - 1.62, Vector2(local_p.x, fwd_dist).length()), -0.18, 0.18)
	else:
		rotation.y = lerp_angle(rotation.y, _base_rot_y, minf(delta * 2.0, 1.0))

	_head_yaw_cur = lerpf(_head_yaw_cur, target_yaw, minf(delta * 5.0, 1.0))
	_head_pitch_cur = lerpf(_head_pitch_cur, target_pitch, minf(delta * 5.0, 1.0))

	# Снимаем прошлое приращение, если анимация не перезаписала кость в этом кадре (иначе голова закрутится!)
	var cur_q: Quaternion = _skeleton.get_bone_pose_rotation(_head_bone_idx).normalized()
	if cur_q.is_equal_approx(_last_final_head_q):
		cur_q = (cur_q * _last_applied_head_delta.inverse()).normalized()

	var new_delta: Quaternion = Quaternion.IDENTITY
	if absf(_head_yaw_cur) > 0.004 or absf(_head_pitch_cur) > 0.004:
		var q_model := Quaternion.from_euler(Vector3(_head_pitch_cur, _head_yaw_cur, 0.0))
		var rest_q: Quaternion = _skeleton.get_bone_global_rest(_head_bone_idx).basis.get_rotation_quaternion().normalized()
		new_delta = (rest_q.inverse() * q_model * rest_q).normalized()

	var final_q: Quaternion = (cur_q * new_delta).normalized()
	_last_applied_head_delta = new_delta
	_last_final_head_q = final_q
	_skeleton.set_bone_pose_rotation(_head_bone_idx, final_q)


func _build_model() -> void:
	var preset_name: String = preset_override if not preset_override.is_empty() else PRESET_NAMES.get(npc_type, "Trader")
	if preset_override.is_empty() and npc_type == NPCType.TRAVELER:
		if npc_name.contains("Лейла"):
			preset_name = "ScoutFemale"
		elif npc_name.contains("Амина"):
			preset_name = "ScoutFemale2"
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
		if _skeleton:
			HumanAnimLib.install_on(anim_player, _skeleton, preset_name)
		_setup_npc_playlist()
		if not _idle_playlist.is_empty():
			anim_player.play(_idle_playlist[0])
			anim_player.seek(randf() * 2.5, true)

	if npc_type == NPCType.TRAVELER:
		var lantern_pt := model_root.find_child("LanternPoint", true, false) as Node3D
		if lantern_pt:
			var staff_light := OmniLight3D.new()
			staff_light.light_color = Color(1.0, 0.78, 0.35)
			staff_light.light_energy = 1.8
			staff_light.omni_range = 8.0
			lantern_pt.add_child(staff_light)


func _setup_npc_playlist() -> void:
	_idle_playlist.clear()
	var wanted: Array[String] = []
	match npc_type:
		NPCType.TRADER:
			wanted = ["Idle_Friendly", "Idle_ArmsCrossed", "Idle_InspectWatch"]
		NPCType.MECHANIC:
			wanted = ["Idle_Tinker", "Idle_InspectWatch", "Idle"]
		NPCType.COMMANDER:
			wanted = ["Idle_Lookout", "Idle_ArmsCrossed", "Idle"]
		NPCType.TRAVELER:
			wanted = ["Idle_WarmHands", "Idle_Lookout", "Idle_Friendly"]
		_:
			wanted = ["Idle", "Idle_ArmsCrossed"]
	for w_name in wanted:
		var found := _find_anim_name(anim_player, w_name)
		if found != &"":
			var a_res := anim_player.get_animation(found)
			if a_res:
				a_res.loop_mode = Animation.LOOP_LINEAR
			if not _idle_playlist.has(found):
				_idle_playlist.append(found)
	if _idle_playlist.is_empty():
		var fb := _find_anim_name(anim_player, "Idle")
		if fb != &"":
			_idle_playlist.append(fb)
	_idle_switch_timer = randf_range(4.5, 8.0)

func _update_npc_behavior_anim(delta: float) -> void:
	if not anim_player or not is_inside_tree():
		return
	if _wave_cooldown > 0.0:
		_wave_cooldown = maxf(0.0, _wave_cooldown - delta)

	if _is_waving:
		_wave_timer -= delta
		if _wave_timer <= 0.0:
			_is_waving = false
		else:
			return

	var min_d := INF
	var dialogue_open := false
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			var d := global_position.distance_to((p as Node3D).global_position)
			if d < min_d:
				min_d = d
			if d < 5.0:
				var hud_n := p.get_node_or_null("HUD")
				var dlg := hud_n.get("camp_dialogue_ui") as Control if hud_n else null
				if dlg and dlg.visible:
					dialogue_open = true

	if dialogue_open:
		var talk_anim := _find_anim_name(anim_player, "Gesture_Talk")
		if talk_anim != &"" and anim_player.current_animation != talk_anim:
			_is_talking = true
			anim_player.play(talk_anim, 0.35)
		return
	elif _is_talking:
		_is_talking = false
		if not _idle_playlist.is_empty():
			anim_player.play(_idle_playlist[_idle_idx % _idle_playlist.size()], 0.40)

	if min_d < 10.5 and min_d > 3.2 and _wave_cooldown <= 0.0:
		var wave_anim := _find_anim_name(anim_player, "Gesture_Wave")
		if wave_anim != &"":
			_is_waving = true
			_wave_timer = 1.45
			_wave_cooldown = 18.0
			anim_player.play(wave_anim, 0.25)
			return

	if _idle_playlist.size() > 1:
		_idle_switch_timer -= delta
		if _idle_switch_timer <= 0.0:
			_idle_switch_timer = randf_range(5.0, 8.5)
			_idle_idx = (_idle_idx + 1) % _idle_playlist.size()
			anim_player.play(_idle_playlist[_idle_idx], 0.45)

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
