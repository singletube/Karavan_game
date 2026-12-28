extends Node3D
class_name PlayerModel3D

# =========================================================================
# 3D МОДЕЛЬ ПЕРСОНАЖА (Постапокалиптический Курьер Пустыни - Modular Rig)
# =========================================================================

const MODEL_CHARACTER = preload("res://models/humans/human_survivor_template.glb")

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

var _crouch_blend      : float = 0.0
var _shoot_recoil      : float = 0.0
var _anim_cache        : Dictionary = {}

const FP_SHADOW_ONLY_NODES: Array[String] = [
	"Body_Head",
	"Body_Arm_L",
	"Body_Arm_R",
	"Slot_Hat_Cowboy",
	"Slot_Head_Shemagh",
	"Slot_Head_Beret",
	"Slot_Head_WeldingMask",
	"Slot_Face_Bandana",
	"Slot_Face_Beard",
	"Slot_Back_Rucksack",
	"Slot_Back_Rifle",
	"Slot_Back_Radio",
	"Slot_ArmL_BrassProsthetic",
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


func _build_model() -> void:
	char_instance = HumanSurvivorCustomizer.instantiate_customized("Courier")
	if char_instance == null:
		char_instance = MODEL_CHARACTER.instantiate()
	char_instance.name = "CourierCharacter"
	char_instance.scale = Vector3.ONE
	# В glTF/Blender персонаж смотрит вдоль +Z; поворачиваем на 180°, чтобы перед модели совпадал с -Z PlayerModel3D
	char_instance.rotation.y = PI
	add_child(char_instance)

	skeleton = char_instance.find_child("Skeleton3D", true, false) as Skeleton3D
	anim_player = char_instance.find_child("AnimationPlayer", true, false) as AnimationPlayer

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

	# Совместимые ссылки на части тела и слоты
	head = char_instance.find_child("Body_Head", true, false) as Node3D
	torso = char_instance.find_child("Body_Torso", true, false) as Node3D
	l_arm = char_instance.find_child("Body_Arm_L", true, false) as Node3D
	r_arm = char_instance.find_child("Body_Arm_R", true, false) as Node3D
	l_leg = char_instance.find_child("Body_Leg_L", true, false) as Node3D
	r_leg = char_instance.find_child("Body_Leg_R", true, false) as Node3D
	hat = char_instance.find_child("Slot_Hat_Cowboy", true, false) as Node3D
	bandana_mesh = char_instance.find_child("Slot_Face_Bandana", true, false) as MeshInstance3D

	_ensure_shadow_casting(char_instance)

	# Точка крепления оружия на правой кисти (BoneAttachment3D к Hand.R или WeaponMount)
	var att_weapon := char_instance.find_child("WeaponMount", true, false) as Node3D
	if att_weapon:
		weapon_holder = att_weapon
	elif skeleton and skeleton.find_bone("Hand.R") >= 0:
		var bone_att := BoneAttachment3D.new()
		bone_att.name = "WeaponMount"
		bone_att.bone_name = "Hand.R"
		skeleton.add_child(bone_att)
		weapon_holder = bone_att
	else:
		weapon_holder = Node3D.new()
		weapon_holder.name = "WeaponMount"
		weapon_holder.position = Vector3(-0.26, 0.98, -0.05)
		char_instance.add_child(weapon_holder)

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
# СКЕЛЕТНАЯ АНИМАЦИЯ (AnimationPlayer)
# =========================================================================
func update_animation(delta: float, moving: bool, velocity_length: float, is_crouching: bool = false) -> void:
	if not char_instance:
		return

	_shoot_recoil = maxf(0.0, _shoot_recoil - delta * 6.5)

	var target_crouch: float = 1.0 if is_crouching else 0.0
	_crouch_blend = lerpf(_crouch_blend, target_crouch, minf(delta * 12.0, 1.0))
	char_instance.position.y = -_crouch_blend * 0.28
	char_instance.position.z = 0.20 if is_first_person else 0.0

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
		char_instance.position.z = 0.20 if enabled else 0.0
		for node_name in FP_SHADOW_ONLY_NODES:
			var n: Node = char_instance.find_child(node_name, true, false)
			if n and n is GeometryInstance3D:
				(n as GeometryInstance3D).cast_shadow = (
					GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					if enabled
					else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				)
		for body_part_name in ["Body_Torso", "Slot_Cloth_BaseShirt", "Slot_Torso_DusterCoat", "Slot_Belt_Holster"]:
			var bp: Node = char_instance.find_child(body_part_name, true, false)
			if bp and bp is GeometryInstance3D:
				(bp as GeometryInstance3D).visible = true
				(bp as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_apply_first_person_bone_mask()

	if active_gun:
		active_gun.visible = not enabled
	if chest_light and enabled:
		chest_light.visible = false


func _apply_first_person_bone_mask() -> void:
	if skeleton:
		var spine_idx: int = skeleton.find_bone("Spine")
		if spine_idx >= 0:
			skeleton.set_bone_pose_scale(spine_idx, Vector3.ONE)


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
