extends Node3D
class_name PlayerModel3D

# =========================================================================
# 3D МОДЕЛЬ ПЕРСОНАЖА (Постапокалиптический Курьер Пустыни)
# =========================================================================

const MODEL_CHARACTER = preload("res://models/player/courier_player.glb")

const MODEL_REVOLVER = preload("res://models/weapons/Revolver.glb")
const MODEL_SHOTGUN  = preload("res://models/weapons/Shotgun.glb")
const MODEL_RIFLE    = preload("res://models/weapons/AssaultRifle.glb")
const MODEL_SNIPER   = preload("res://models/weapons/SniperRifle.glb")
const MODEL_ROCKET   = preload("res://models/weapons/RocketLauncher.glb")
const MODEL_SMG      = preload("res://models/weapons/SMG.glb")

# Экземпляр персонажа и точки крепления
var char_instance  : Node3D = null
var skeleton       : Skeleton3D = null
var anim_player    : AnimationPlayer = null
var weapon_holder  : Node3D = null
var active_gun     : Node3D = null
var muzzle_flash   : OmniLight3D = null
var shoot_sound    : AudioStreamPlayer3D = null
var chest_light    : SpotLight3D = null

# Артикулированные узлы модели (и совместимые ссылки)
var pelvis         : Node3D = null
var torso          : Node3D = null
var head           : Node3D = null
var hat            : Node3D = null
var face_mesh      : MeshInstance3D = null
var neck_mesh      : MeshInstance3D = null
var bandana_mesh   : MeshInstance3D = null
var l_leg          : Node3D = null
var r_leg          : Node3D = null
var l_arm          : Node3D = null
var r_arm          : Node3D = null

# Базовые позиции узлов покоя
var _base_pelvis_pos : Vector3 = Vector3(0.0, 0.92, 0.0)
var _base_torso_pos  : Vector3 = Vector3(0.0, 0.98, 0.0)
var _base_head_pos   : Vector3 = Vector3(0.0, 1.48, 0.0)
var _base_l_leg_pos  : Vector3 = Vector3(-0.11, 0.92, 0.0)
var _base_r_leg_pos  : Vector3 = Vector3(0.11, 0.92, 0.0)
var _base_l_arm_pos  : Vector3 = Vector3(-0.22, 1.40, 0.0)
var _base_r_arm_pos  : Vector3 = Vector3(0.22, 1.40, 0.0)

# Звуки выстрелов для 3D отображения
var snd_revolver : AudioStream
var snd_shotgun  : AudioStream
var snd_rifle    : AudioStream
var snd_rocket   : AudioStream

# Анимационное состояние
var current_anim       : String = "Idle"
var current_weapon_name: String = "Pistol"
var is_first_person    : bool = false
var is_kicking         : bool = false
var kick_timer         : float = 0.0

var _walk_phase        : float = 0.0
var _idle_time         : float = 0.0
var _crouch_blend      : float = 0.0
var _shoot_recoil      : float = 0.0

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

func _find_part(part_name: String, fallback_pos: Vector3) -> Node3D:
	var found: Node = char_instance.find_child(part_name, true, false)
	if found and found is Node3D:
		return found as Node3D
	var dummy := Node3D.new()
	dummy.name = part_name
	dummy.position = fallback_pos
	char_instance.add_child(dummy)
	return dummy

func _build_model() -> void:
	char_instance = MODEL_CHARACTER.instantiate()
	char_instance.name = "CourierCharacter"
	char_instance.scale = Vector3.ONE
	add_child(char_instance)

	pelvis = _find_part("PelvisNode", _base_pelvis_pos)
	torso  = _find_part("TorsoNode", _base_torso_pos)
	head   = _find_part("HeadNode", _base_head_pos)
	l_leg  = _find_part("LeftLegNode", _base_l_leg_pos)
	r_leg  = _find_part("RightLegNode", _base_r_leg_pos)
	l_arm  = _find_part("LeftArmNode", _base_l_arm_pos)
	r_arm  = _find_part("RightArmNode", _base_r_arm_pos)

	_base_pelvis_pos = pelvis.position
	_base_torso_pos  = torso.position
	_base_head_pos   = head.position
	_base_l_leg_pos  = l_leg.position
	_base_r_leg_pos  = r_leg.position
	_base_l_arm_pos  = l_arm.position
	_base_r_arm_pos  = r_arm.position

	_ensure_shadow_casting(char_instance)

	# Находим точку крепления оружия на правой кисти (WeaponMount)
	var att_weapon := char_instance.find_child("WeaponMount", true, false)
	if att_weapon and att_weapon is Node3D:
		weapon_holder = att_weapon as Node3D
	else:
		weapon_holder = Node3D.new()
		weapon_holder.name = "WeaponMount"
		weapon_holder.position = Vector3(0.044, -0.575, -0.057)
		r_arm.add_child(weapon_holder)

	# 3D звук выстрела
	shoot_sound = AudioStreamPlayer3D.new()
	shoot_sound.name = "RemoteShootSound"
	shoot_sound.bus = "Master"
	shoot_sound.max_distance = 45.0
	shoot_sound.volume_db = 0.0
	weapon_holder.add_child(shoot_sound)

	# Вспышка выстрела
	muzzle_flash = OmniLight3D.new()
	muzzle_flash.name = "MuzzleFlash"
	muzzle_flash.light_color = Color(1.0, 0.85, 0.35)
	muzzle_flash.light_energy = 6.0
	muzzle_flash.omni_range = 5.0
	muzzle_flash.visible = false
	weapon_holder.add_child(muzzle_flash)

	# Тактический нагрудный фонарь (смотрит вперед по -Z)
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

# =========================================================================
# ПРОЦЕДУРНАЯ АНИМАЦИЯ
# =========================================================================
func update_animation(delta: float, moving: bool, velocity_length: float, is_crouching: bool = false) -> void:
	if not char_instance:
		return

	_idle_time += delta
	_shoot_recoil = maxf(0.0, _shoot_recoil - delta * 6.5)

	var target_crouch: float = 1.0 if is_crouching else 0.0
	_crouch_blend = lerpf(_crouch_blend, target_crouch, minf(delta * 12.0, 1.0))

	var body_drop: float = _crouch_blend * 0.34
	var leg_drop: float = _crouch_blend * 0.22
	var lerp_w: float = minf(delta * 14.0, 1.0)

	# 1. Анимация пинка ногой имеет наивысший приоритет
	if is_kicking:
		kick_timer -= delta
		if kick_timer <= 0.0:
			is_kicking = false
		else:
			current_anim = "Kick"
			var t: float = 1.0 - clampf(kick_timer / 0.55, 0.0, 1.0)
			var kick_arc: float = sin(t * PI)
			r_leg.rotation.x = lerpf(r_leg.rotation.x, 1.35 * kick_arc, minf(delta * 24.0, 1.0))
			l_leg.rotation.x = lerpf(l_leg.rotation.x, -0.18 * kick_arc, lerp_w)
			torso.rotation.x = lerpf(torso.rotation.x, -0.18 * kick_arc, lerp_w)
			l_arm.rotation.x = lerpf(l_arm.rotation.x, 0.45 * kick_arc, lerp_w)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, 0.35, lerp_w)
			return

	var bob_y: float = 0.0
	var torso_yaw: float = 0.0
	var pelvis_yaw: float = 0.0
	var l_leg_rx: float = _crouch_blend * 0.42
	var r_leg_rx: float = _crouch_blend * 0.42
	var l_arm_rx: float = 0.06
	var r_arm_rx: float = 0.65 + _shoot_recoil * 0.28
	var torso_rx: float = _crouch_blend * 0.16

	# 2. Ходьба или спринт
	if moving and velocity_length > 0.15:
		var is_running: bool = velocity_length > 4.5
		current_anim = "Run" if is_running else "Walk"
		var freq: float = clampf(velocity_length * 1.95, 5.5, 13.5)
		_walk_phase += delta * freq

		var stride_amp: float = 0.78 if is_running else 0.50
		if is_crouching:
			stride_amp *= 0.68
		var arm_amp: float = 0.55 if is_running else 0.35
		var bob_amp: float = 0.045 if is_running else 0.025

		var s: float = sin(_walk_phase)
		l_leg_rx += s * stride_amp
		r_leg_rx -= s * stride_amp
		l_arm_rx = -s * arm_amp
		r_arm_rx = (0.58 if is_running else 0.65) + s * (arm_amp * 0.25) + _shoot_recoil * 0.28

		bob_y = absf(cos(_walk_phase)) * bob_amp
		torso_yaw = s * 0.08
		pelvis_yaw = -s * 0.05
		torso_rx += 0.10 if is_running else 0.04
	else:
		# 3. Стойка готовности с оружием
		current_anim = "Idle"
		var breath: float = sin(_idle_time * 2.1) * 0.008
		bob_y = breath
		torso_rx += breath * 0.8

	pelvis.position = pelvis.position.lerp(_base_pelvis_pos + Vector3(0.0, bob_y - body_drop, 0.0), lerp_w)
	torso.position  = torso.position.lerp(_base_torso_pos + Vector3(0.0, bob_y - body_drop, 0.0), lerp_w)
	head.position   = head.position.lerp(_base_head_pos + Vector3(0.0, bob_y - body_drop, 0.0), lerp_w)
	l_leg.position  = l_leg.position.lerp(_base_l_leg_pos + Vector3(0.0, bob_y * 0.3 - leg_drop, 0.0), lerp_w)
	r_leg.position  = r_leg.position.lerp(_base_r_leg_pos + Vector3(0.0, bob_y * 0.3 - leg_drop, 0.0), lerp_w)
	l_arm.position  = l_arm.position.lerp(_base_l_arm_pos + Vector3(0.0, bob_y - body_drop, 0.0), lerp_w)
	r_arm.position  = r_arm.position.lerp(_base_r_arm_pos + Vector3(0.0, bob_y - body_drop, 0.0), lerp_w)

	pelvis.rotation.y = lerp_angle(pelvis.rotation.y, pelvis_yaw, lerp_w)
	torso.rotation.x  = lerpf(torso.rotation.x, torso_rx, lerp_w)
	torso.rotation.y  = lerp_angle(torso.rotation.y, torso_yaw, lerp_w)
	l_leg.rotation.x  = lerpf(l_leg.rotation.x, l_leg_rx, lerp_w)
	r_leg.rotation.x  = lerpf(r_leg.rotation.x, r_leg_rx, lerp_w)
	l_arm.rotation.x  = lerpf(l_arm.rotation.x, l_arm_rx, lerp_w)
	l_arm.rotation.z  = lerpf(l_arm.rotation.z, -0.06, lerp_w)
	r_arm.rotation.x  = lerpf(r_arm.rotation.x, r_arm_rx, lerp_w)
	r_arm.rotation.y  = lerpf(r_arm.rotation.y, 0.08, lerp_w)
	r_arm.rotation.z  = lerpf(r_arm.rotation.z, 0.04, lerp_w)

func play_kick() -> void:
	is_kicking = true
	kick_timer = 0.55
	current_anim = "Kick"

# =========================================================================
# ПЕРЕКЛЮЧЕНИЕ 3D ОРУЖИЯ В РУКАХ
# =========================================================================
func set_weapon(weapon_name: String) -> void:
	current_weapon_name = weapon_name
	if not weapon_holder:
		return

	if active_gun and is_instance_valid(active_gun):
		active_gun.queue_free()

	active_gun = Node3D.new()
	active_gun.name = "Gun_" + weapon_name
	# Модели оружия ориентированы вдоль +X; поворот +90° по Y направляет ствол вперед по -Z
	active_gun.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	active_gun.visible = not is_first_person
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
		_: # Pistol / Revolver
			var gun := MODEL_REVOLVER.instantiate()
			gun.scale = Vector3.ONE * 0.20
			active_gun.add_child(gun)
			muzzle_flash.position = Vector3(0.0, 0.04, -0.36)

func play_shoot_effect(w_name: String = "") -> void:
	if not w_name.is_empty() and w_name != current_weapon_name:
		set_weapon(w_name)

	_shoot_recoil = 1.0

	# 1. Вспышка выстрела
	if muzzle_flash:
		muzzle_flash.show()
		var tw := create_tween()
		tw.tween_interval(0.06)
		tw.tween_callback(muzzle_flash.hide)

	# 2. Звук выстрела в 3D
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

	# В режиме 1-го лица скрываем голову, руки, оружие и верхний торс,
	# оставляя PelvisNode (пояс, кобура, полы плаща) и ноги с ботинками
	if head:
		head.visible = not enabled
	if torso:
		torso.visible = not enabled
	if l_arm:
		l_arm.visible = not enabled
	if r_arm:
		r_arm.visible = not enabled
	if pelvis:
		pelvis.visible = true
	if l_leg:
		l_leg.visible = true
	if r_leg:
		r_leg.visible = true
	if active_gun:
		active_gun.visible = not enabled
	if chest_light and enabled:
		chest_light.visible = false

func _ensure_shadow_casting(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_ensure_shadow_casting(child)
