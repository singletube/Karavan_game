extends Node3D
class_name PlayerModel3D

# =========================================================================
# 3D МОДЕЛЬ ПЕРСОНАЖА (Реалистичный тактический курьер + 2-bone Arm IK)
# =========================================================================

const MODEL_CHARACTER = preload("res://models/humans/human_survivor_template.glb")

const MODEL_REVOLVER = preload("res://models/weapons/Revolver.glb")
const MODEL_SHOTGUN  = preload("res://models/weapons/Shotgun.glb")
const MODEL_RIFLE    = preload("res://models/weapons/AssaultRifle.glb")
const MODEL_SNIPER   = preload("res://models/weapons/SniperRifle.glb")
const MODEL_ROCKET   = preload("res://models/weapons/RocketLauncher.glb")
const MODEL_SMG      = preload("res://models/weapons/SMG.glb")

var char_instance  : Node3D = null
var skeleton       : Skeleton3D = null
var anim_player    : AnimationPlayer = null
var weapon_holder  : Node3D = null
var active_gun     : Node3D = null
var muzzle_flash   : OmniLight3D = null
var shoot_sound    : AudioStreamPlayer3D = null
var chest_light    : SpotLight3D = null

# Анимационное состояние
var current_anim        : String = "Idle"
var current_weapon_name : String = "Pistol"
var is_first_person     : bool = false
var use_external_weapon : bool = false
var is_kicking          : bool = false
var kick_timer          : float = 0.0

var _crouch_blend       : float = 0.0
var _shoot_recoil       : float = 0.0
var _anim_cache         : Dictionary = {}

# Индексы костей для 2-bone IK рук
var _r_shoulder_idx : int = -1
var _r_arm_idx      : int = -1
var _r_forearm_idx  : int = -1
var _r_hand_idx     : int = -1
var _l_shoulder_idx : int = -1
var _l_arm_idx      : int = -1
var _l_forearm_idx  : int = -1
var _l_hand_idx     : int = -1
var _r_finger_idxs  : Array[int] = []
var _l_finger_idxs  : Array[int] = []

var snd_revolver : AudioStream
var snd_shotgun  : AudioStream
var snd_rifle    : AudioStream
var snd_rocket   : AudioStream

# В 1-м лице скрываем ТОЛЬКО голову и заплечные слоты (тело и обе руки видны!)
const FP_SHADOW_ONLY_NODES: Array[String] = [
	"Body_Head",
	"Slot_Head_Goggles",
	"Slot_Back_Rucksack",
	"Slot_Back_Rifle",
	"Slot_Back_Radio",
	"Slot_Prop_Wrench",
	"Slot_Prop_StaffLantern",
]


func _ready() -> void:
	_init_sounds()
	_build_model()
	set_weapon("Pistol")


func _init_sounds() -> void:
	if ResourceLoader.exists("res://assets/audio/shoot_revolver.wav"):
		snd_revolver = load("res://assets/audio/shoot_revolver.wav") as AudioStream
	elif ResourceLoader.exists("res://assets/audio/shoot_revolver.mp3"):
		snd_revolver = load("res://assets/audio/shoot_revolver.mp3") as AudioStream

	if ResourceLoader.exists("res://assets/audio/shoot_shotgun.wav"):
		snd_shotgun = load("res://assets/audio/shoot_shotgun.wav") as AudioStream
	elif ResourceLoader.exists("res://assets/audio/shoot_shotgun.mp3"):
		snd_shotgun = load("res://assets/audio/shoot_shotgun.mp3") as AudioStream

	if ResourceLoader.exists("res://assets/audio/shoot_rifle.wav"):
		snd_rifle = load("res://assets/audio/shoot_rifle.wav") as AudioStream
	elif ResourceLoader.exists("res://assets/audio/shoot_rifle.mp3"):
		snd_rifle = load("res://assets/audio/shoot_rifle.mp3") as AudioStream

	if ResourceLoader.exists("res://assets/audio/shoot_rocket.wav"):
		snd_rocket = load("res://assets/audio/shoot_rocket.wav") as AudioStream
	elif ResourceLoader.exists("res://assets/audio/shoot_rocket.mp3"):
		snd_rocket = load("res://assets/audio/shoot_rocket.mp3") as AudioStream


func _find_mixamo_bone(base_name: String) -> int:
	if not skeleton:
		return -1
	for prefix in ["mixamorig:", "mixamorig_", ""]:
		var idx := skeleton.find_bone(prefix + base_name)
		if idx >= 0:
			return idx
	var lower_b := base_name.to_lower()
	for i in range(skeleton.get_bone_count()):
		if skeleton.get_bone_name(i).to_lower().ends_with(lower_b):
			return i
	return -1


func _build_model() -> void:
	char_instance = HumanSurvivorCustomizer.instantiate_customized("Courier")
	if char_instance == null:
		char_instance = MODEL_CHARACTER.instantiate()
	char_instance.name = "CourierCharacter"
	char_instance.scale = Vector3.ONE
	# Soldier.glb уже ориентирован вперёд по -Z в glTF/Godot
	char_instance.rotation.y = 0.0
	add_child(char_instance)

	skeleton = char_instance.find_child("Skeleton3D", true, false) as Skeleton3D
	anim_player = char_instance.find_child("AnimationPlayer", true, false) as AnimationPlayer

	if skeleton:
		_r_shoulder_idx = _find_mixamo_bone("RightShoulder")
		_r_arm_idx = _find_mixamo_bone("RightArm")
		_r_forearm_idx = _find_mixamo_bone("RightForeArm")
		_r_hand_idx = _find_mixamo_bone("RightHand")
		_l_shoulder_idx = _find_mixamo_bone("LeftShoulder")
		_l_arm_idx = _find_mixamo_bone("LeftArm")
		_l_forearm_idx = _find_mixamo_bone("LeftForeArm")
		_l_hand_idx = _find_mixamo_bone("LeftHand")
		for fname in ["Index1", "Index2", "Middle1", "Middle2", "Ring1", "Ring2", "Pinky1", "Pinky2", "Thumb1"]:
			var ri := _find_mixamo_bone("RightHand" + fname)
			if ri >= 0:
				_r_finger_idxs.append(ri)
			var li := _find_mixamo_bone("LeftHand" + fname)
			if li >= 0:
				_l_finger_idxs.append(li)

	if anim_player:
		for key in ["Idle", "Walk", "Run", "Kick"]:
			var found: StringName = _find_anim_name(anim_player, key)
			if found != &"":
				_anim_cache[key] = found
				var anim_res: Animation = anim_player.get_animation(found)
				if anim_res:
					anim_res.loop_mode = Animation.LOOP_NONE if key == "Kick" else Animation.LOOP_LINEAR
		if _anim_cache.has("Idle"):
			anim_player.play(_anim_cache["Idle"])

	_ensure_shadow_casting(char_instance)

	# Точка крепления оружия для удалённых игроков в мультиплеере
	if skeleton and _r_hand_idx >= 0:
		var bone_att := BoneAttachment3D.new()
		bone_att.name = "WeaponMount"
		bone_att.bone_name = skeleton.get_bone_name(_r_hand_idx)
		skeleton.add_child(bone_att)
		weapon_holder = bone_att
	else:
		weapon_holder = Node3D.new()
		weapon_holder.name = "WeaponMount"
		weapon_holder.position = Vector3(-0.26, 0.98, -0.05)
		char_instance.add_child(weapon_holder)

	shoot_sound = AudioStreamPlayer3D.new()
	shoot_sound.name = "RemoteShootSound"
	shoot_sound.bus = "Master"
	shoot_sound.max_distance = 45.0
	shoot_sound.volume_db = 0.0
	weapon_holder.add_child(shoot_sound)

	muzzle_flash = OmniLight3D.new()
	muzzle_flash.name = "MuzzleFlash"
	muzzle_flash.light_color = Color(1.0, 0.85, 0.35)
	muzzle_flash.light_energy = 6.0
	muzzle_flash.omni_range = 5.0
	muzzle_flash.visible = false
	weapon_holder.add_child(muzzle_flash)

	chest_light = SpotLight3D.new()
	chest_light.name = "ChestFlashlight"
	chest_light.position = Vector3(0.0, 1.32, -0.22)
	chest_light.rotation_degrees = Vector3.ZERO
	chest_light.light_color = Color(0.96, 0.97, 1.0)
	chest_light.light_energy = 2.8
	chest_light.spot_range = 35.0
	chest_light.spot_angle = 36.0
	chest_light.shadow_enabled = true
	chest_light.visible = false
	add_child(chest_light)


func set_use_external_weapon(enabled: bool) -> void:
	use_external_weapon = enabled
	if active_gun:
		active_gun.visible = not enabled and not is_first_person


# =========================================================================
# СКЕЛЕТНАЯ АНИМАЦИЯ И 2-BONE IK ДЛЯ РУК
# =========================================================================
func update_animation(delta: float, moving: bool, velocity_length: float, is_crouching: bool = false) -> void:
	if not char_instance:
		return

	_shoot_recoil = maxf(0.0, _shoot_recoil - delta * 6.5)

	var target_crouch: float = 1.0 if is_crouching else 0.0
	_crouch_blend = lerpf(_crouch_blend, target_crouch, minf(delta * 12.0, 1.0))
	char_instance.position.y = -_crouch_blend * 0.28
	char_instance.position.z = 0.10 if is_first_person else 0.0

	if is_kicking:
		kick_timer -= delta
		if kick_timer <= 0.0:
			is_kicking = false
		else:
			current_anim = "Kick"
			_play_anim("Kick", 0.08, 1.0)
			return

	var target_anim: String = "Idle"
	var speed_scale: float = 1.0
	if moving and velocity_length > 0.15:
		var is_running: bool = velocity_length > 4.5
		target_anim = "Run" if is_running else "Walk"
		speed_scale = clampf(velocity_length / 6.2, 0.85, 1.5) if is_running else clampf(velocity_length / 3.2, 0.75, 1.45)

	current_anim = target_anim
	_play_anim(target_anim, 0.14, speed_scale)


func clear_weapon_hand_ik() -> void:
	if not skeleton:
		return
	skeleton.clear_bones_global_pose_override()
	for fi in _r_finger_idxs:
		skeleton.set_bone_pose_rotation(fi, Quaternion.IDENTITY)
	for fi in _l_finger_idxs:
		skeleton.set_bone_pose_rotation(fi, Quaternion.IDENTITY)


func solve_weapon_hand_ik(right_target: Transform3D, left_target: Transform3D, _aim_basis: Basis) -> void:
	if not skeleton:
		return
	# Сбрасываем предыдущий override, чтобы считать чистую анимированную позу плеча
	skeleton.clear_bones_global_pose_override()

	if _r_arm_idx >= 0 and _r_forearm_idx >= 0 and _r_hand_idx >= 0:
		_solve_two_bone_arm(_r_shoulder_idx, _r_arm_idx, _r_forearm_idx, _r_hand_idx, right_target, 1.0)
		for fi in _r_finger_idxs:
			skeleton.set_bone_pose_rotation(fi, Quaternion(Vector3(1, 0, 0), deg_to_rad(52.0)))

	if _l_arm_idx >= 0 and _l_forearm_idx >= 0 and _l_hand_idx >= 0:
		_solve_two_bone_arm(_l_shoulder_idx, _l_arm_idx, _l_forearm_idx, _l_hand_idx, left_target, -1.0)
		for fi in _l_finger_idxs:
			skeleton.set_bone_pose_rotation(fi, Quaternion(Vector3(1, 0, 0), deg_to_rad(48.0)))


func _solve_two_bone_arm(shoulder_idx: int, arm_idx: int, fore_idx: int, hand_idx: int, target_world: Transform3D, side_sign: float) -> void:
	var s_pose: Transform3D = skeleton.get_bone_global_pose(arm_idx)
	var e_pose: Transform3D = skeleton.get_bone_global_pose(fore_idx)
	var h_pose: Transform3D = skeleton.get_bone_global_pose(hand_idx)

	var s_pos: Vector3 = s_pose.origin
	var e0_pos: Vector3 = e_pose.origin
	var h0_pos: Vector3 = h_pose.origin

	var l1: float = s_pos.distance_to(e0_pos)
	var l2: float = e0_pos.distance_to(h0_pos)
	if l1 < 0.001 or l2 < 0.001:
		return

	# Переводим мировую цель в локальное пространство Skeleton3D
	var skel_inv: Transform3D = skeleton.global_transform.affine_inverse()
	var target_local: Vector3 = skel_inv * target_world.origin

	var max_d: float = (l1 + l2) - 0.012
	var raw_dist: float = s_pos.distance_to(target_local)

	# Если цель чуть дальше размаха руки, подаём ключицу (Shoulder) вперёд к цели
	if raw_dist > max_d and shoulder_idx >= 0:
		var cl_pose: Transform3D = skeleton.get_bone_global_pose(shoulder_idx)
		var cl_pos: Vector3 = cl_pose.origin
		var from_dir: Vector3 = (s_pos - cl_pos).normalized()
		var to_dir: Vector3 = (target_local - cl_pos).normalized()
		var ang: float = minf(from_dir.angle_to(to_dir), deg_to_rad(32.0))
		if ang > 0.001:
			var axis: Vector3 = from_dir.cross(to_dir)
			if axis.length_squared() > 0.0001:
				var q_cl := Quaternion(axis.normalized(), ang)
				var new_cl_basis := (Basis(q_cl) * cl_pose.basis).orthonormalized().scaled(cl_pose.basis.get_scale())
				skeleton.set_bone_global_pose_override(shoulder_idx, Transform3D(new_cl_basis, cl_pos), 1.0, true)
				s_pose = skeleton.get_bone_global_pose(arm_idx)
				e_pose = skeleton.get_bone_global_pose(fore_idx)
				h_pose = skeleton.get_bone_global_pose(hand_idx)
				s_pos = s_pose.origin
				e0_pos = e_pose.origin
				h0_pos = h_pose.origin

	var to_target: Vector3 = target_local - s_pos
	raw_dist = to_target.length()
	if raw_dist < 0.001:
		return

	# Если цель всё ещё дальше, мягко дотягиваем плечевой сустав к цели (в единицах скелета)
	if raw_dist > max_d:
		var extra: float = minf(raw_dist - max_d, (l1 + l2) * 0.45)
		s_pos += (to_target / raw_dist) * extra
		to_target = target_local - s_pos
		raw_dist = to_target.length()

	var min_d: float = absf(l1 - l2) + 0.02
	var d: float = clampf(raw_dist, min_d, max_d)
	var dir_st: Vector3 = to_target / raw_dist
	var t_pos: Vector3 = s_pos + dir_st * d

	# Направление сгиба локтя (вниз, в сторону и чуть назад от корпуса)
	var pole_dir_world: Vector3 = (global_transform.basis * Vector3(side_sign * 0.65, -0.85, 0.45)).normalized()
	var pole_local: Vector3 = (skel_inv.basis * pole_dir_world).normalized()
	var bend_vec: Vector3 = pole_local - dir_st * pole_local.dot(dir_st)
	if bend_vec.length_squared() < 0.0001:
		bend_vec = Vector3(side_sign, -1.0, 0.0).cross(dir_st)
	var bend_dir: Vector3 = bend_vec.normalized()

	var cos_a: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sin_a: float = sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var e_pos: Vector3 = s_pos + dir_st * (l1 * cos_a) + bend_dir * (l1 * sin_a)

	# Поворот плеча: от (e0 - s) к (e - s)
	var dir_arm_from: Vector3 = (e0_pos - s_pos).normalized()
	var dir_arm_to: Vector3 = (e_pos - s_pos).normalized()
	var q_arm: Quaternion = Quaternion(dir_arm_from, dir_arm_to)
	var new_arm_basis: Basis = (Basis(q_arm) * s_pose.basis).orthonormalized()
	var new_arm_scale: Vector3 = s_pose.basis.get_scale()
	new_arm_basis = new_arm_basis.scaled(new_arm_scale)
	skeleton.set_bone_global_pose_override(arm_idx, Transform3D(new_arm_basis, s_pos), 1.0, true)

	# Поворот предплечья: от (h0 - e0) к (t - e)
	var dir_fore_from: Vector3 = (h0_pos - e0_pos).normalized()
	var dir_fore_to: Vector3 = (t_pos - e_pos).normalized()
	var q_fore: Quaternion = Quaternion(dir_fore_from, dir_fore_to)
	var new_fore_basis: Basis = (Basis(q_fore) * e_pose.basis).orthonormalized()
	var new_fore_scale: Vector3 = e_pose.basis.get_scale()
	new_fore_basis = new_fore_basis.scaled(new_fore_scale)
	skeleton.set_bone_global_pose_override(fore_idx, Transform3D(new_fore_basis, e_pos), 1.0, true)

	# Кисть в целевой точке хвата
	var new_hand_basis: Basis = (Basis(q_fore) * h_pose.basis).orthonormalized()
	var new_hand_scale: Vector3 = h_pose.basis.get_scale()
	new_hand_basis = new_hand_basis.scaled(new_hand_scale)
	skeleton.set_bone_global_pose_override(hand_idx, Transform3D(new_hand_basis, t_pos), 1.0, true)


func _play_anim(anim_key: String, blend_sec: float, speed_scale: float) -> void:
	if not anim_player or not _anim_cache.has(anim_key):
		return
	var anim_name: StringName = _anim_cache[anim_key]
	anim_player.speed_scale = speed_scale
	if anim_player.current_animation != anim_name or not anim_player.is_playing():
		anim_player.play(anim_name, blend_sec)


func play_kick() -> void:
	is_kicking = true
	kick_timer = 0.65
	current_anim = "Kick"
	if anim_player and _anim_cache.has("Kick"):
		anim_player.stop()
		_play_anim("Kick", 0.05, 1.0)


func set_weapon(weapon_name: String) -> void:
	current_weapon_name = weapon_name
	if not weapon_holder:
		return

	if active_gun and is_instance_valid(active_gun):
		active_gun.queue_free()

	active_gun = Node3D.new()
	active_gun.name = "Gun_" + weapon_name
	active_gun.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	active_gun.visible = not is_first_person and not use_external_weapon
	weapon_holder.add_child(active_gun)

	match weapon_name:
		"Shotgun":
			var gun := MODEL_SHOTGUN.instantiate()
			gun.scale = Vector3.ONE * 0.16
			active_gun.add_child(gun)
			muzzle_flash.position = Vector3(0.0, 0.04, -0.56)
		"AssaultRifle":
			var gun := MODEL_RIFLE.instantiate()
			gun.scale = Vector3.ONE * 0.32
			active_gun.add_child(gun)
			muzzle_flash.position = Vector3(0.0, 0.05, -0.62)
		"SniperRifle":
			var gun := MODEL_SNIPER.instantiate()
			gun.scale = Vector3.ONE * 0.36
			active_gun.add_child(gun)
			muzzle_flash.position = Vector3(0.0, 0.05, -0.74)
		"RocketLauncher":
			var gun := MODEL_ROCKET.instantiate()
			gun.scale = Vector3.ONE * 0.40
			active_gun.add_child(gun)
			muzzle_flash.position = Vector3(0.0, 0.06, -0.68)
		"SMG":
			var gun := MODEL_SMG.instantiate()
			gun.scale = Vector3.ONE * 0.32
			active_gun.add_child(gun)
			muzzle_flash.position = Vector3(0.0, 0.04, -0.46)
		"Chainsaw":
			var mesh_inst := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.5, 0.15, 0.15)
			mesh_inst.mesh = box
			mesh_inst.scale = Vector3.ONE * 0.30
			mesh_inst.position = Vector3(0.18, 0.0, 0.0)
			active_gun.add_child(mesh_inst)
			muzzle_flash.position = Vector3(0.0, 0.04, -0.44)
		_:
			var gun := MODEL_REVOLVER.instantiate()
			gun.scale = Vector3.ONE * 0.20
			active_gun.add_child(gun)
			muzzle_flash.position = Vector3(0.0, 0.04, -0.36)


func play_shoot_effect(w_name: String = "") -> void:
	if not w_name.is_empty() and w_name != current_weapon_name:
		set_weapon(w_name)

	_shoot_recoil = 1.0

	if muzzle_flash:
		muzzle_flash.show()
		var tw := create_tween()
		tw.tween_interval(0.06)
		tw.tween_callback(muzzle_flash.hide)

	if shoot_sound:
		match current_weapon_name:
			"Shotgun":
				shoot_sound.stream = snd_shotgun if snd_shotgun else snd_revolver
			"AssaultRifle", "SniperRifle":
				shoot_sound.stream = snd_rifle if snd_rifle else snd_revolver
			"RocketLauncher":
				shoot_sound.stream = snd_rocket if snd_rocket else snd_revolver
			_:
				shoot_sound.stream = snd_revolver
		if shoot_sound.stream:
			shoot_sound.pitch_scale = randf_range(0.92, 1.08)
			shoot_sound.play()


func set_flashlight(is_on: bool) -> void:
	if chest_light and not is_first_person:
		chest_light.visible = is_on


func set_first_person_mode(enabled: bool) -> void:
	is_first_person = enabled
	if char_instance:
		char_instance.visible = true
		char_instance.position.z = 0.10 if enabled else 0.0
		for node_name in FP_SHADOW_ONLY_NODES:
			var n: Node = char_instance.find_child(node_name, true, false)
			if n and n is GeometryInstance3D:
				(n as GeometryInstance3D).cast_shadow = (
					GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					if enabled
					else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				)
		var main_body := char_instance.find_child("Body_Main", true, false) as GeometryInstance3D
		if main_body:
			main_body.visible = true
			main_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	if active_gun:
		active_gun.visible = not enabled and not use_external_weapon
	if chest_light and enabled:
		chest_light.visible = false


static func _find_anim_name(ap: AnimationPlayer, wanted: String) -> StringName:
	if ap.has_animation(wanted):
		return StringName(wanted)
	var lower_w: String = wanted.to_lower()
	for a_name in ap.get_animation_list():
		if String(a_name).to_lower().contains(lower_w):
			return a_name
	return &""


func _ensure_shadow_casting(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_ensure_shadow_casting(child)
