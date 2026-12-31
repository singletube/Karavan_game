extends Node3D

class_name WeaponManager

const POSTAPOC_WEAPON_CONFIG: Dictionary = {
	"Pistol": {
		"glb": "res://models/weapons_v2/fp_revolver.glb",
		"display_name": "РЖАВЫЙ РЕВОЛЬВЕР .44",
		"hip_pos": Vector3(0.16, -0.13, -0.40),
		"ads_pos": Vector3(0.0, -0.085, -0.32),
		"kick_pos": Vector3(0.0, 0.018, 0.065),
		"kick_rot": Vector3(0.15, 0.02, -0.03),
		"fov_ads": 70.0,
		"shell_type": "none",
		"mag_size": 6,
		"damage": 44.0,
		"fire_rate": 0.30,
	},
	"AssaultRifle": {
		"glb": "res://models/weapons_v2/fp_wasteland_ak.glb",
		"display_name": "КАЛАШ ПУСТОШИ",
		"hip_pos": Vector3(0.17, -0.14, -0.34),
		"ads_pos": Vector3(0.0, -0.085, -0.26),
		"kick_pos": Vector3(0.004, 0.010, 0.048),
		"kick_rot": Vector3(0.065, 0.015, -0.02),
		"fov_ads": 64.0,
		"shell_type": "brass",
		"mag_size": 30,
		"damage": 28.0,
		"fire_rate": 0.115,
	},
	"Shotgun": {
		"glb": "res://models/weapons_v2/fp_scrap_shotgun.glb",
		"display_name": "ТРАНШЕЙНЫЙ ДРОБОВИК",
		"hip_pos": Vector3(0.17, -0.14, -0.34),
		"ads_pos": Vector3(0.0, -0.085, -0.26),
		"kick_pos": Vector3(0.008, 0.024, 0.085),
		"kick_rot": Vector3(0.18, 0.02, -0.04),
		"fov_ads": 72.0,
		"shell_type": "red_shell",
		"mag_size": 6,
		"damage": 18.0,
		"fire_rate": 0.62,
	},
	"SniperRifle": {
		"glb": "res://models/weapons_v2/fp_scrap_sniper.glb",
		"display_name": "ВИНТОВКА «ВЕНТИЛЬ»",
		"hip_pos": Vector3(0.18, -0.14, -0.34),
		"ads_pos": Vector3(0.0, -0.085, -0.24),
		"kick_pos": Vector3(0.0, 0.026, 0.095),
		"kick_rot": Vector3(0.20, 0.02, -0.03),
		"fov_ads": 20.0,
		"shell_type": "brass",
		"mag_size": 5,
		"damage": 125.0,
		"fire_rate": 0.85,
	},
	"RocketLauncher": {
		"glb": "res://models/weapons_v2/fp_scrap_rpg.glb",
		"display_name": "ТРУБА-ГРАНАТОМЁТ",
		"hip_pos": Vector3(0.20, -0.15, -0.34),
		"ads_pos": Vector3(0.04, -0.10, -0.26),
		"kick_pos": Vector3(0.01, 0.025, 0.11),
		"kick_rot": Vector3(0.16, 0.0, -0.03),
		"fov_ads": 74.0,
		"shell_type": "none",
		"mag_size": 1,
		"damage": 220.0,
		"fire_rate": 1.15,
	},
	"Chainsaw": {
		"glb": "res://models/weapons_v2/fp_chainsaw.glb",
		"display_name": "ПОТРОШИТЕЛЬ",
		"hip_pos": Vector3(0.16, -0.18, -0.44),
		"ads_pos": Vector3(0.16, -0.18, -0.44),
		"kick_pos": Vector3(0.005, 0.005, 0.015),
		"kick_rot": Vector3(0.02, 0.01, 0.02),
		"fov_ads": 90.0,
		"shell_type": "none",
		"mag_size": 9999,
		"damage": 24.0,
		"fire_rate": 0.08,
	},
	"Crossbow": {
		"glb": "res://models/weapons_v2/fp_crossbow.glb",
		"display_name": "АРБАЛЕТ ПУСТОШИ",
		"hip_pos": Vector3(0.16, -0.14, -0.34),
		"ads_pos": Vector3(0.0, -0.085, -0.26),
		"kick_pos": Vector3(0.0, 0.006, 0.025),
		"kick_rot": Vector3(0.04, 0.01, -0.01),
		"fov_ads": 66.0,
		"shell_type": "none",
		"mag_size": 1,
		"damage": 26.0,
		"fire_rate": 0.45,
	},
	"Machete": {
		"glb": "res://models/weapons_v2/fp_machete.glb",
		"display_name": "МАЧЕТЕ КУРЬЕРА",
		"hip_pos": Vector3(0.22, -0.17, -0.36),
		"ads_pos": Vector3(0.18, -0.15, -0.34),
		"kick_pos": Vector3(-0.04, -0.02, -0.08),
		"kick_rot": Vector3(-0.55, 0.25, 0.45),
		"fov_ads": 86.0,
		"shell_type": "none",
		"mag_size": 9999,
		"damage": 18.0,
		"fire_rate": 0.42,
	},
}

var weapon_stack : Array[int]
var weapon_list : Dictionary[int, WeaponSlot]
@export var start_weapons : Array[WeaponSlot]

var current_weapon : WeaponSlot = null
var weapon_index : int = 0

var can_change_weapons : bool = true
var can_use_weapon : bool = true
var is_aiming : bool = false

var _muzzle_lights: Dictionary = {} # WeaponSlot -> OmniLight3D
var _eject_points: Dictionary = {}  # WeaponSlot -> Node3D
var _moving_parts: Dictionary = {}  # WeaponSlot -> Node3D
var _moving_part_base_pos: Dictionary = {} # WeaponSlot -> Vector3
var _moving_part_base_rot: Dictionary = {} # WeaponSlot -> Vector3
var _left_arms: Dictionary = {}     # WeaponSlot -> Node3D
var _left_arm_base_pos: Dictionary = {} # WeaponSlot -> Vector3
var _left_arm_base_rot: Dictionary = {} # WeaponSlot -> Vector3
var _right_arms: Dictionary = {}    # WeaponSlot -> Node3D
var _mag_parts: Dictionary = {}     # WeaponSlot -> Node3D
var _mag_part_base_pos: Dictionary = {} # WeaponSlot -> Vector3
var _mag_part_base_rot: Dictionary = {} # WeaponSlot -> Vector3
var _reload_shells: Dictionary = {} # WeaponSlot -> Node3D
var _reload_shell_base_pos: Dictionary = {} # WeaponSlot -> Vector3
var _reload_shell_base_rot: Dictionary = {} # WeaponSlot -> Vector3
var _right_grips: Dictionary = {}   # WeaponSlot -> Node3D
var _left_grips: Dictionary = {}    # WeaponSlot -> Node3D
var _base_fov: float = 90.0
var _shell_sfx_cd: float = 0.0
var _chainsaw_audio: AudioStreamPlayer = null
var _chainsaw_idle_audio: AudioStreamPlayer = null
var _grenade_rig: Node3D = null
var _grenade_arm_pivot: Node3D = null
var _grenade_mesh: Node3D = null
var _grenade_pull_ring: Node3D = null
var _grenade_led_mat: StandardMaterial3D = null

var _pickup_rig: Node3D = null
var _pickup_arm_pivot: Node3D = null
var _pickup_finger_pivot: Node3D = null

var _repair_rig: Node3D = null
var _repair_arm_pivot: Node3D = null

@export_group("Keybind variables")
var shoot_action : StringName
var reload_action : StringName
var weapon_wheel_up_action : StringName
var weapon_wheel_down_action : StringName

@onready var camera_recoil_holder: CameraRecoilHolder = %CameraRecoilHolder
@onready var viewport_cam: ViewportCamera = %ViewportCam
@onready var main_cam: Camera3D = %Camera
@onready var weapon_container : Node3D = %WeaponContainer
@onready var shoot_manager : Node3D = %ShootManager
@onready var reload_manager : Node3D = %ReloadManager
@onready var ammo_manager : Node3D = %AmmunitionManager
@onready var anim_player : AnimationPlayer = %AnimationPlayer
@onready var anim_manager : Node3D = %AnimationManager
@onready var audio_manager : PackedScene = preload("../../Misc/AudioManager/audio_manager_scene.tscn")
@onready var bullet_decal : PackedScene = preload("../../Weapons/Scenes/bullet_decal_scene.tscn")
@onready var hud : HUD = %HUD
@onready var link_component : Node = %LinkComponent
@onready var input_management_component: InputManagementComponent = %InputManagementComponent

signal weapon_stack_updated

func _ready() -> void:
	if main_cam:
		_base_fov = main_cam.fov
	await initialize()
	_build_grenade_throw_rig()

func get_weapon_config(w_name: String) -> Dictionary:
	return POSTAPOC_WEAPON_CONFIG.get(w_name, POSTAPOC_WEAPON_CONFIG["AssaultRifle"])

func get_moving_part(slot: WeaponSlot) -> Node3D:
	return _moving_parts.get(slot, null) as Node3D

func get_moving_part_base_pos(slot: WeaponSlot) -> Vector3:
	return _moving_part_base_pos.get(slot, Vector3.ZERO)

func get_moving_part_base_rot(slot: WeaponSlot) -> Vector3:
	return _moving_part_base_rot.get(slot, Vector3.ZERO)

func get_left_arm(slot: WeaponSlot) -> Node3D:
	return _left_arms.get(slot, null) as Node3D

func get_left_arm_base_pos(slot: WeaponSlot) -> Vector3:
	return _left_arm_base_pos.get(slot, Vector3.ZERO)

func get_left_arm_base_rot(slot: WeaponSlot) -> Vector3:
	return _left_arm_base_rot.get(slot, Vector3.ZERO)

func get_mag_part(slot: WeaponSlot) -> Node3D:
	return _mag_parts.get(slot, null) as Node3D

func get_mag_part_base_pos(slot: WeaponSlot) -> Vector3:
	return _mag_part_base_pos.get(slot, Vector3.ZERO)

func get_mag_part_base_rot(slot: WeaponSlot) -> Vector3:
	return _mag_part_base_rot.get(slot, Vector3.ZERO)

func get_reload_shell(slot: WeaponSlot) -> Node3D:
	return _reload_shells.get(slot, null) as Node3D

func get_reload_shell_base_pos(slot: WeaponSlot) -> Vector3:
	return _reload_shell_base_pos.get(slot, Vector3.ZERO)

func get_reload_shell_base_rot(slot: WeaponSlot) -> Vector3:
	return _reload_shell_base_rot.get(slot, Vector3.ZERO)

func get_grenade_throw_rig() -> Node3D:
	return _grenade_rig

func get_grenade_arm_pivot() -> Node3D:
	return _grenade_arm_pivot

func get_grenade_throw_mesh() -> Node3D:
	return _grenade_mesh

func get_grenade_pull_ring() -> Node3D:
	return _grenade_pull_ring

func get_grenade_led_mat() -> StandardMaterial3D:
	return _grenade_led_mat

func is_throwing_grenade() -> bool:
	return anim_manager != null and anim_manager.has_method("is_throwing_grenade") and anim_manager.is_throwing_grenade()

func is_repairing() -> bool:
	return anim_manager != null and anim_manager.has_method("is_repairing") and anim_manager.is_repairing()

func is_action_busy() -> bool:
	return is_throwing_grenade() or is_repairing()

func get_pickup_hand_rig() -> Node3D:
	return _pickup_rig

func get_pickup_arm_pivot() -> Node3D:
	return _pickup_arm_pivot

func get_pickup_finger_pivot() -> Node3D:
	return _pickup_finger_pivot

func get_repair_tool_rig() -> Node3D:
	return _repair_rig

func get_repair_arm_pivot() -> Node3D:
	return _repair_arm_pivot

func start_pickup_grab() -> void:
	if is_action_busy():
		return
	if _pickup_rig == null or not is_instance_valid(_pickup_rig):
		_build_pickup_hand_rig()
	if anim_manager and anim_manager.has_method("play_pickup_grab"):
		anim_manager.play_pickup_grab()

func start_repair_anim(kind: String) -> void:
	is_aiming = false
	stop_chainsaw_sound()
	if _chainsaw_idle_audio and is_instance_valid(_chainsaw_idle_audio) and _chainsaw_idle_audio.playing:
		_chainsaw_idle_audio.stop()
	if current_weapon and current_weapon.resources:
		current_weapon.resources.is_shooting = false
		current_weapon.resources.is_reloading = false
	if _repair_rig == null or not is_instance_valid(_repair_rig):
		_build_repair_tool_rig()
	if anim_manager and anim_manager.has_method("start_repair"):
		anim_manager.start_repair(kind)

func stop_repair_anim() -> void:
	if anim_manager and anim_manager.has_method("stop_repair"):
		anim_manager.stop_repair()

func start_grenade_throw(on_release: Callable) -> bool:
	if is_throwing_grenade():
		return false
	if current_weapon and current_weapon.resources and current_weapon.resources.is_reloading:
		return false
	if _grenade_rig == null or not is_instance_valid(_grenade_rig):
		_build_grenade_throw_rig()
	if anim_manager and anim_manager.has_method("play_grenade_throw"):
		anim_manager.play_grenade_throw(on_release)
		return true
	return false

func _build_grenade_throw_rig() -> void:
	if weapon_container == null or not is_instance_valid(weapon_container):
		return
	if _grenade_rig != null and is_instance_valid(_grenade_rig):
		return

	_grenade_rig = Node3D.new()
	_grenade_rig.name = "FP_GrenadeThrowRig"
	_grenade_rig.visible = false
	weapon_container.add_child(_grenade_rig)

	_grenade_arm_pivot = Node3D.new()
	_grenade_arm_pivot.name = "ThrowArmPivot"
	_grenade_rig.add_child(_grenade_arm_pivot)

	var tex_metal := PropModels3D._load_tex("blued_metal.png")
	var tex_rust := PropModels3D._load_tex("corrugated_rust.png")

	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.42, 0.36, 0.27)
	sleeve_mat.roughness = 0.88

	var glove_mat := StandardMaterial3D.new()
	glove_mat.albedo_color = Color(0.14, 0.14, 0.15)
	glove_mat.roughness = 0.72
	glove_mat.metallic = 0.15

	# Предплечье в пустынном рукаве
	var sleeve_mi := MeshInstance3D.new()
	var sleeve_m := CylinderMesh.new()
	sleeve_m.top_radius = 0.044
	sleeve_m.bottom_radius = 0.052
	sleeve_m.height = 0.36
	sleeve_m.radial_segments = 12
	sleeve_mi.mesh = sleeve_m
	sleeve_mi.position = Vector3(-0.04, -0.16, 0.15)
	sleeve_mi.rotation_degrees = Vector3(68.0, -14.0, -10.0)
	sleeve_mi.material_override = sleeve_mat
	_grenade_arm_pivot.add_child(sleeve_mi)

	# Тактическая перчатка-ладонь
	var palm_mi := MeshInstance3D.new()
	var palm_m := BoxMesh.new()
	palm_m.size = Vector3(0.072, 0.048, 0.088)
	palm_mi.mesh = palm_m
	palm_mi.position = Vector3(0.0, -0.015, 0.012)
	palm_mi.material_override = glove_mat
	_grenade_arm_pivot.add_child(palm_mi)

	# Согнутые пальцы, охватывающие корпус гранаты
	for fi in range(4):
		var f_mi := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.015, 0.042, 0.046)
		f_mi.mesh = fm
		f_mi.position = Vector3(-0.026 + float(fi) * 0.017, 0.022, -0.018)
		f_mi.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
		f_mi.material_override = glove_mat
		_grenade_arm_pivot.add_child(f_mi)

	var thumb_mi := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.020, 0.036, 0.044)
	thumb_mi.mesh = tm
	thumb_mi.position = Vector3(0.040, 0.018, -0.008)
	thumb_mi.rotation_degrees = Vector3(-24.0, 0.0, 32.0)
	thumb_mi.material_override = glove_mat
	_grenade_arm_pivot.add_child(thumb_mi)

	# 3D-граната в ладони (идентична FragGrenade)
	_grenade_mesh = Node3D.new()
	_grenade_mesh.name = "ThrowGrenade"
	_grenade_mesh.position = Vector3(0.0, 0.032, -0.010)
	_grenade_mesh.scale = Vector3(0.72, 0.72, 0.72)
	_grenade_arm_pivot.add_child(_grenade_mesh)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.28, 0.34, 0.26)
	body_mat.metallic = 0.78
	body_mat.roughness = 0.42
	if tex_metal:
		body_mat.albedo_texture = tex_metal
		body_mat.uv1_triplanar = true

	var body_mi := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.092
	bm.height = 0.205
	body_mi.mesh = bm
	body_mi.material_override = body_mat
	_grenade_mesh.add_child(body_mi)

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.42, 0.34, 0.28)
	band_mat.metallic = 0.72
	band_mat.roughness = 0.52
	if tex_rust:
		band_mat.albedo_texture = tex_rust
		band_mat.uv1_triplanar = true
	for y_off in [-0.032, 0.032]:
		var b_mi := MeshInstance3D.new()
		var c_m := CylinderMesh.new()
		c_m.top_radius = 0.100
		c_m.bottom_radius = 0.100
		c_m.height = 0.022
		b_mi.mesh = c_m
		b_mi.position = Vector3(0.0, y_off, 0.0)
		b_mi.material_override = band_mat
		_grenade_mesh.add_child(b_mi)

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.60, 0.22)
	brass_mat.metallic = 0.90
	brass_mat.roughness = 0.28

	var head_mi := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.032
	hm.bottom_radius = 0.038
	hm.height = 0.055
	head_mi.mesh = hm
	head_mi.position = Vector3(0.0, 0.115, 0.0)
	head_mi.material_override = brass_mat
	_grenade_mesh.add_child(head_mi)

	var lever_mi := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.022, 0.11, 0.026)
	lever_mi.mesh = lm
	lever_mi.position = Vector3(0.068, 0.075, 0.0)
	lever_mi.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	lever_mi.material_override = brass_mat
	_grenade_mesh.add_child(lever_mi)

	_grenade_pull_ring = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.028
	rm.bottom_radius = 0.028
	rm.height = 0.008
	(_grenade_pull_ring as MeshInstance3D).mesh = rm
	_grenade_pull_ring.position = Vector3(-0.042, 0.125, 0.0)
	_grenade_pull_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	(_grenade_pull_ring as MeshInstance3D).material_override = brass_mat
	_grenade_mesh.add_child(_grenade_pull_ring)

	var led_mi := MeshInstance3D.new()
	var led_m := SphereMesh.new()
	led_m.radius = 0.022
	led_m.height = 0.044
	led_mi.mesh = led_m
	led_mi.position = Vector3(0.0, 0.148, 0.0)
	_grenade_led_mat = StandardMaterial3D.new()
	_grenade_led_mat.albedo_color = Color(1.0, 0.12, 0.08)
	_grenade_led_mat.emission_enabled = true
	_grenade_led_mat.emission = Color(1.0, 0.15, 0.10)
	_grenade_led_mat.emission_energy_multiplier = 1.2
	led_mi.material_override = _grenade_led_mat
	_grenade_mesh.add_child(led_mi)

	_set_viewmodel_layers_recursive(_grenade_rig)

func _set_viewmodel_layers_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c: Node in node.get_children():
		_set_viewmodel_layers_recursive(c)

func _build_pickup_hand_rig() -> void:
	if weapon_container == null or not is_instance_valid(weapon_container):
		return
	if _pickup_rig != null and is_instance_valid(_pickup_rig):
		return

	_pickup_rig = Node3D.new()
	_pickup_rig.name = "FP_PickupHandRig"
	_pickup_rig.visible = false
	weapon_container.add_child(_pickup_rig)

	_pickup_arm_pivot = Node3D.new()
	_pickup_arm_pivot.name = "PickupArmPivot"
	_pickup_rig.add_child(_pickup_arm_pivot)

	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.42, 0.36, 0.27)
	sleeve_mat.roughness = 0.88

	var glove_mat := StandardMaterial3D.new()
	glove_mat.albedo_color = Color(0.14, 0.14, 0.15)
	glove_mat.roughness = 0.72
	glove_mat.metallic = 0.15

	var sleeve_mi := MeshInstance3D.new()
	var sleeve_m := CylinderMesh.new()
	sleeve_m.top_radius = 0.042
	sleeve_m.bottom_radius = 0.050
	sleeve_m.height = 0.36
	sleeve_m.radial_segments = 12
	sleeve_mi.mesh = sleeve_m
	sleeve_mi.position = Vector3(-0.04, -0.15, 0.16)
	sleeve_mi.rotation_degrees = Vector3(68.0, -10.0, -8.0)
	sleeve_mi.material_override = sleeve_mat
	_pickup_arm_pivot.add_child(sleeve_mi)

	var palm_mi := MeshInstance3D.new()
	var palm_m := BoxMesh.new()
	palm_m.size = Vector3(0.072, 0.036, 0.088)
	palm_mi.mesh = palm_m
	palm_mi.position = Vector3(0.0, -0.010, -0.012)
	palm_mi.material_override = glove_mat
	_pickup_arm_pivot.add_child(palm_mi)

	_pickup_finger_pivot = Node3D.new()
	_pickup_finger_pivot.name = "FingerCurlPivot"
	_pickup_finger_pivot.position = Vector3(0.0, -0.008, -0.052)
	_pickup_arm_pivot.add_child(_pickup_finger_pivot)

	for fi in range(4):
		var f_mi := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.015, 0.020, 0.062)
		f_mi.mesh = fm
		f_mi.position = Vector3(-0.026 + float(fi) * 0.017, 0.0, -0.028)
		f_mi.material_override = glove_mat
		_pickup_finger_pivot.add_child(f_mi)

	var thumb_mi := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.018, 0.022, 0.048)
	thumb_mi.mesh = tm
	thumb_mi.position = Vector3(0.042, -0.006, -0.024)
	thumb_mi.rotation_degrees = Vector3(12.0, -28.0, 0.0)
	thumb_mi.material_override = glove_mat
	_pickup_arm_pivot.add_child(thumb_mi)

	_set_viewmodel_layers_recursive(_pickup_rig)

func _build_repair_tool_rig() -> void:
	if weapon_container == null or not is_instance_valid(weapon_container):
		return
	if _repair_rig != null and is_instance_valid(_repair_rig):
		return

	_repair_rig = Node3D.new()
	_repair_rig.name = "FP_RepairToolRig"
	_repair_rig.visible = false
	weapon_container.add_child(_repair_rig)

	_repair_arm_pivot = Node3D.new()
	_repair_arm_pivot.name = "RepairArmPivot"
	_repair_rig.add_child(_repair_arm_pivot)

	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.42, 0.36, 0.27)
	sleeve_mat.roughness = 0.88

	var glove_mat := StandardMaterial3D.new()
	glove_mat.albedo_color = Color(0.14, 0.14, 0.15)
	glove_mat.roughness = 0.72
	glove_mat.metallic = 0.15

	# Правое предплечье и кисть, сжимающая ключ
	var sleeve_mi := MeshInstance3D.new()
	var sleeve_m := CylinderMesh.new()
	sleeve_m.top_radius = 0.042
	sleeve_m.bottom_radius = 0.052
	sleeve_m.height = 0.38
	sleeve_m.radial_segments = 12
	sleeve_mi.mesh = sleeve_m
	sleeve_mi.position = Vector3(0.05, -0.15, 0.16)
	sleeve_mi.rotation_degrees = Vector3(68.0, 12.0, 10.0)
	sleeve_mi.material_override = sleeve_mat
	_repair_arm_pivot.add_child(sleeve_mi)

	var palm_mi := MeshInstance3D.new()
	var palm_m := BoxMesh.new()
	palm_m.size = Vector3(0.068, 0.052, 0.086)
	palm_mi.mesh = palm_m
	palm_mi.position = Vector3(0.0, -0.014, 0.005)
	palm_mi.material_override = glove_mat
	_repair_arm_pivot.add_child(palm_mi)

	for fi in range(4):
		var f_mi := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.015, 0.038, 0.044)
		f_mi.mesh = fm
		f_mi.position = Vector3(-0.024 + float(fi) * 0.016, 0.016, -0.022)
		f_mi.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
		f_mi.material_override = glove_mat
		_repair_arm_pivot.add_child(f_mi)

	# Загружаем детализированный ключ fp_wrench.glb
	var wrench_holder := Node3D.new()
	wrench_holder.name = "WrenchHolder"
	wrench_holder.position = Vector3(-0.005, 0.018, -0.095)
	wrench_holder.rotation_degrees = Vector3(12.0, 0.0, 90.0)
	_repair_arm_pivot.add_child(wrench_holder)

	var loaded_wrench: bool = false
	if ResourceLoader.exists("res://models/loot/fp_wrench.glb"):
		var packed := load("res://models/loot/fp_wrench.glb") as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			if inst:
				inst.scale = Vector3.ONE * 1.15
				wrench_holder.add_child(inst)
				loaded_wrench = true
	if not loaded_wrench:
		var w_mi := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.028, 0.014, 0.28)
		w_mi.mesh = wm
		var w_mat := StandardMaterial3D.new()
		w_mat.albedo_color = Color(0.55, 0.57, 0.60)
		w_mat.metallic = 0.90
		w_mat.roughness = 0.34
		w_mi.material_override = w_mat
		wrench_holder.add_child(w_mi)

	_set_viewmodel_layers_recursive(_repair_rig)

func set_viewmodel_shadows(cast_shadows: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for slot in weapon_list.values():
		if slot and slot.model:
			_apply_shadow_mode_recursive(slot.model, mode)

func _apply_shadow_mode_recursive(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = mode
	for c: Node in node.get_children():
		_apply_shadow_mode_recursive(c, mode)

func get_current_grip_targets() -> Dictionary:
	if not current_weapon:
		return {"valid": false}
	var rg := _right_grips.get(current_weapon, null) as Node3D
	var lg := _left_grips.get(current_weapon, null) as Node3D
	if rg == null or lg == null or not is_instance_valid(rg) or not is_instance_valid(lg):
		return {"valid": false}
	return {
		"valid": true,
		"right": rg.global_transform,
		"left": lg.global_transform,
	}

func _rebuild_slot_with_postapoc_glb(slot: WeaponSlot) -> void:
	if not slot or not slot.resources:
		return
	var w_name: String = slot.resources.weapon_name
	var cfg: Dictionary = get_weapon_config(w_name)

	# Tune post-apoc combat stats & clear legacy animation names
	slot.resources.damage_per_proj = float(cfg.get("damage", slot.resources.damage_per_proj))
	slot.resources.time_between_shots = float(cfg.get("fire_rate", slot.resources.time_between_shots))
	if w_name != "Chainsaw" and w_name != "Machete":
		var pellets: int = maxi(1, slot.resources.nb_proj_shots_at_same_time)
		var mag_shots: int = int(cfg.get("mag_size", 6))
		slot.resources.total_ammo_in_mag_ref = mag_shots * pellets
		var start_shots: int = mag_shots
		if w_name == "AssaultRifle":
			start_shots = mini(mag_shots, 15)
		elif w_name == "Shotgun":
			start_shots = mini(mag_shots, 3)
		elif w_name == "SniperRifle":
			start_shots = mini(mag_shots, 2)
		slot.resources.total_ammo_in_mag = start_shots * pellets
		if w_name == "Shotgun":
			slot.resources.nb_parts_needed = mag_shots
			slot.resources.reload_time_per_part = 0.36
		elif w_name == "AssaultRifle":
			slot.resources.nb_parts_needed = 1
			slot.resources.reload_time_per_part = 1.85
		elif w_name == "Pistol":
			slot.resources.nb_parts_needed = 1
			slot.resources.reload_time_per_part = 1.95
		elif w_name == "SniperRifle":
			slot.resources.nb_parts_needed = 1
			slot.resources.reload_time_per_part = 2.10
		elif w_name == "RocketLauncher":
			slot.resources.nb_parts_needed = 1
			slot.resources.reload_time_per_part = 2.05
		elif w_name == "Crossbow":
			slot.resources.nb_parts_needed = 1
			slot.resources.reload_time_per_part = 1.25
		else:
			slot.resources.nb_parts_needed = 1

	# Strip legacy cartoon FBX/ArrayMesh child nodes
	for child: Node in slot.get_children():
		child.queue_free()

	# Normalize slot transform if it is a Node3D in the scene
	slot.transform = Transform3D.IDENTITY

	# Dedicated Node3D rig inside WeaponSlot so slot.model is always a valid Node3D
	var rig := Node3D.new()
	rig.name = "PostApocRig"
	slot.add_child(rig)
	slot.model = rig

	var hip_pos: Vector3 = cfg.get("hip_pos", Vector3(0.19, -0.19, -0.30))
	rig.position = hip_pos
	rig.rotation = Vector3.ZERO
	slot.resources.pos_val = [hip_pos, Vector3.ZERO]

	# Instantiate high-poly post-apocalyptic Blender GLB
	var glb_path: String = str(cfg.get("glb", ""))
	var inst: Node3D = null
	if not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		var sc := load(glb_path) as PackedScene
		if sc:
			inst = sc.instantiate() as Node3D

	if inst:
		inst.name = "PostApocModel"
		rig.add_child(inst)
		_set_viewmodel_layers_recursive(inst)

		var muzzle_node := inst.find_child("MuzzlePoint", true, false) as Node3D
		var eject_node := inst.find_child("EjectPoint", true, false) as Node3D
		var moving_node := inst.find_child("MovingPart", true, false) as Node3D
		var arm_l_node := inst.find_child("FP_Arm_L", true, false) as Node3D
		var arm_r_node := inst.find_child("FP_Arm_R", true, false) as Node3D
		var mag_node := inst.find_child("MagPart", true, false) as Node3D
		var shell_node := inst.find_child("ReloadShell", true, false) as Node3D
		var r_grip_node := inst.find_child("RightGripPoint", true, false) as Node3D
		var l_grip_node := inst.find_child("LeftGripPoint", true, false) as Node3D

		var atk := Marker3D.new()
		atk.name = "AttackPoint"
		rig.add_child(atk)
		if muzzle_node:
			atk.position = muzzle_node.position
		else:
			atk.position = Vector3(0.0, 0.04, -0.45)
		slot.attack_point = atk
		slot.muzzle_flash_spawner = atk

		if eject_node:
			_eject_points[slot] = eject_node
		if moving_node:
			_moving_parts[slot] = moving_node
			_moving_part_base_pos[slot] = moving_node.position
			_moving_part_base_rot[slot] = moving_node.rotation
		if arm_l_node:
			_left_arms[slot] = arm_l_node
			_left_arm_base_pos[slot] = arm_l_node.position
			_left_arm_base_rot[slot] = arm_l_node.rotation
		if arm_r_node:
			_right_arms[slot] = arm_r_node
		if mag_node:
			_mag_parts[slot] = mag_node
			_mag_part_base_pos[slot] = mag_node.position
			_mag_part_base_rot[slot] = mag_node.rotation
		if shell_node:
			_reload_shells[slot] = shell_node
			_reload_shell_base_pos[slot] = shell_node.position
			_reload_shell_base_rot[slot] = shell_node.rotation
			shell_node.visible = false
		if r_grip_node:
			_right_grips[slot] = r_grip_node
		if l_grip_node:
			_left_grips[slot] = l_grip_node

		# Muzzle flash OmniLight3D (Layer 2)
		var m_light := OmniLight3D.new()
		m_light.name = "ViewmodelMuzzleLight"
		m_light.layers = 2
		m_light.light_color = Color(1.0, 0.68, 0.28)
		m_light.light_energy = 5.5
		m_light.omni_range = 3.2
		m_light.position = atk.position + Vector3(0.0, 0.02, -0.05)
		m_light.visible = false
		rig.add_child(m_light)
		_muzzle_lights[slot] = m_light
	else:
		var fallback_atk := Marker3D.new()
		fallback_atk.position = Vector3(0.0, 0.04, -0.45)
		rig.add_child(fallback_atk)
		slot.attack_point = fallback_atk
		slot.muzzle_flash_spawner = fallback_atk

func _ensure_stealth_weapon_slots() -> void:
	if not weapon_container:
		return
	var existing_names := {}
	for w in weapon_container.get_children():
		if w is WeaponSlot and w.resources:
			existing_names[w.resources.weapon_name] = true

	var crossbow_snd := load("res://assets/audio/sfx_crossbow.wav") as AudioStream
	var machete_snd := load("res://assets/audio/sfx_machete.wav") as AudioStream
	if not crossbow_snd:
		crossbow_snd = load("res://assets/audio/reload_click.wav") as AudioStream
	if not machete_snd:
		machete_snd = load("res://assets/audio/reload_click.wav") as AudioStream
	if not existing_names.has("Crossbow"):
		var cb_slot := WeaponSlot.new()
		cb_slot.name = "CrossbowWeaponSlot"
		var cb_res := WeaponResource.new()
		cb_res.weapon_name = "Crossbow"
		cb_res.weapon_id = 7
		cb_res.type = WeaponResource.TYPES.HITSCAN
		cb_res.ammo_type = WeaponResource.AMMO_TYPES.BOLTAMMO
		cb_res.total_ammo_in_mag = 1
		cb_res.total_ammo_in_mag_ref = 1
		cb_res.all_ammo_in_mag = false
		cb_res.has_to_reload = true
		cb_res.auto_reload = true
		cb_res.nb_parts_needed = 1
		cb_res.reload_time_per_part = 1.25
		cb_res.equip_time = 0.2
		cb_res.unequip_time = 0.2
		cb_res.max_range = 95.0
		cb_res.damage_per_proj = 26.0
		cb_res.headshot_damage_mult = 2.4
		cb_res.time_between_shots = 0.45
		cb_res.can_auto_shoot = false
		cb_res.show_muzzle_flash = false
		cb_res.shoot_sound = crossbow_snd
		cb_res.shoot_sound_speed = 1.0
		cb_res.recoil_val = Vector3(0.025, 0.008, 0.0)
		cb_res.base_rot_speed = 7.0
		cb_res.target_rot_speed = 8.0
		cb_slot.resources = cb_res
		weapon_container.add_child(cb_slot)
		start_weapons.append(cb_slot)

	if not existing_names.has("Machete"):
		var mc_slot := WeaponSlot.new()
		mc_slot.name = "MacheteWeaponSlot"
		var mc_res := WeaponResource.new()
		mc_res.weapon_name = "Machete"
		mc_res.weapon_id = 8
		mc_res.type = WeaponResource.TYPES.HITSCAN
		mc_res.ammo_type = WeaponResource.AMMO_TYPES.LIGHTAMMO
		mc_res.total_ammo_in_mag = 999
		mc_res.total_ammo_in_mag_ref = 999
		mc_res.all_ammo_in_mag = true
		mc_res.has_to_reload = false
		mc_res.auto_reload = false
		mc_res.nb_parts_needed = 1
		mc_res.reload_time_per_part = 0.1
		mc_res.equip_time = 0.16
		mc_res.unequip_time = 0.16
		mc_res.max_range = 2.65
		mc_res.damage_per_proj = 18.0
		mc_res.headshot_damage_mult = 1.65
		mc_res.time_between_shots = 0.42
		mc_res.can_auto_shoot = true
		mc_res.show_muzzle_flash = false
		mc_res.shoot_sound = machete_snd
		mc_res.shoot_sound_speed = 1.05
		mc_res.recoil_val = Vector3(0.015, 0.01, 0.0)
		mc_res.base_rot_speed = 8.0
		mc_res.target_rot_speed = 10.0
		mc_slot.resources = mc_res
		weapon_container.add_child(mc_slot)
		start_weapons.append(mc_slot)

func initialize() -> void:
	# Zero out container offset so ADS sights align dead-center with camera ray
	if weapon_container:
		weapon_container.position = Vector3.ZERO
		weapon_container.rotation = Vector3.ZERO
	_ensure_stealth_weapon_slots()

	for weapon in weapon_container.get_children():
		if weapon is WeaponSlot:
			if weapon.resources and weapon.resources.has_method("reset_runtime_state"):
				weapon.resources.reset_runtime_state()
			_rebuild_slot_with_postapoc_glb(weapon)
			if weapon.model:
				weapon.model.hide()
			weapon_list[weapon.resources.weapon_id] = weapon

	for weapon in start_weapons:
		weapon_stack.append(weapon.resources.weapon_id)
		if weapon.attack_point:
			force_attack_point_transform_values(weapon.attack_point)
	weapon_stack_updated.emit()

	if weapon_stack.size() > 0:
		await enter_weapon(weapon_stack[0])
	else:
		push_error("Player has no weapons in inventory")

func flash_muzzle_light() -> void:
	if not current_weapon:
		return
	var ml := _muzzle_lights.get(current_weapon, null) as OmniLight3D
	if ml and is_instance_valid(ml):
		ml.visible = true
		var tw := create_tween()
		tw.tween_interval(0.05)
		tw.tween_callback(func(): if is_instance_valid(ml): ml.visible = false)

func spawn_revolver_spent_shells() -> void:
	if not current_weapon or not is_inside_tree() or not weapon_container:
		return
	var eject_node := _eject_points.get(current_weapon, null) as Node3D
	var spawn_xform: Transform3D = eject_node.global_transform if (eject_node and is_instance_valid(eject_node)) else current_weapon.model.global_transform
	for i in range(6):
		var shell := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.0045
		cyl.bottom_radius = 0.0050
		cyl.height = 0.028
		cyl.radial_segments = 8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.84, 0.65, 0.24)
		mat.metallic = 0.90
		mat.roughness = 0.26
		cyl.material = mat
		shell.mesh = cyl
		shell.layers = 2
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		weapon_container.add_child(shell)
		shell.global_transform = spawn_xform
		shell.position += Vector3(randf_range(-0.02, 0.02), randf_range(-0.01, 0.01), randf_range(-0.02, 0.02))
		var vel := Vector3(randf_range(-0.35, 0.25), randf_range(-0.3, 0.25), randf_range(0.55, 1.05))
		var spin := Vector3(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))
		var elapsed := {"t": 0.0}
		var tw := create_tween()
		tw.tween_method(func(dt_norm: float):
			if not is_instance_valid(shell):
				return
			var t: float = dt_norm * 0.45
			var dt: float = maxf(0.0, t - elapsed["t"])
			elapsed["t"] = t
			vel.y -= 8.5 * dt
			shell.position += vel * dt
			shell.rotation += spin * dt
		, 0.0, 1.0, 0.45)
		tw.tween_callback(func(): if is_instance_valid(shell): shell.queue_free())
	_schedule_shell_casing_sfx(0.38)

func _schedule_shell_casing_sfx(delay_sec: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var now: float = Time.get_ticks_msec() * 0.001
	if now < _shell_sfx_cd:
		return
	_shell_sfx_cd = now + 0.11
	var t := get_tree().create_timer(delay_sec)
	t.timeout.connect(func():
		if is_inside_tree():
			SfxBank.play_2d(get_tree(), "shell_casing", -13.0, 0.92, 1.15)
	)

func spawn_ejected_shell() -> void:
	if not current_weapon or not current_weapon.resources:
		return
	var cfg: Dictionary = get_weapon_config(current_weapon.resources.weapon_name)
	var s_type: String = str(cfg.get("shell_type", "none"))
	if s_type == "none":
		return
	var eject_node := _eject_points.get(current_weapon, null) as Node3D
	if not eject_node or not is_instance_valid(eject_node):
		return

	var shell := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	if s_type == "red_shell":
		cyl.top_radius = 0.009
		cyl.bottom_radius = 0.009
		cyl.height = 0.048
	else:
		cyl.top_radius = 0.005
		cyl.bottom_radius = 0.0055
		cyl.height = 0.032
	cyl.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.14, 0.10) if s_type == "red_shell" else Color(0.86, 0.68, 0.25)
	mat.metallic = 0.25 if s_type == "red_shell" else 0.92
	mat.roughness = 0.45 if s_type == "red_shell" else 0.24
	cyl.material = mat
	shell.mesh = cyl
	shell.layers = 2
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	weapon_container.add_child(shell)
	shell.global_transform = eject_node.global_transform
	shell.rotation.z = PI * 0.5

	var vel := Vector3(randf_range(1.2, 2.0), randf_range(1.4, 2.2), randf_range(0.1, 0.5))
	var spin := Vector3(randf_range(-18.0, 18.0), randf_range(-14.0, 14.0), randf_range(-20.0, 20.0))
	var elapsed := {"t": 0.0}
	var tw := create_tween()
	tw.tween_method(func(dt_norm: float):
		if not is_instance_valid(shell):
			return
		var t: float = dt_norm * 0.52
		var dt: float = maxf(0.0, t - elapsed["t"])
		elapsed["t"] = t
		vel.y -= 9.8 * dt
		shell.position += vel * dt
		shell.rotation += spin * dt
	, 0.0, 1.0, 0.52)
	tw.chain().tween_callback(func(): if is_instance_valid(shell): shell.queue_free())
	_schedule_shell_casing_sfx(0.42)

func add_ammo(percent: float = 0.25) -> void:
	if ammo_manager and ammo_manager.has_method("refill_ammo"):
		ammo_manager.call("refill_ammo", percent)
	if hud and hud.has_method("display_weapon_properties"):
		hud.display_weapon_properties()

func add_scavenged_ammo(tier: String = "small") -> String:
	var summary: String = ""
	if ammo_manager and ammo_manager.has_method("add_scavenged_ammo"):
		var pref_type: int = -1
		if current_weapon and current_weapon.resources:
			var wn: String = current_weapon.resources.weapon_name
			if wn != "Chainsaw" and wn != "Machete":
				pref_type = int(current_weapon.resources.ammo_type)
		summary = str(ammo_manager.call("add_scavenged_ammo", tier, pref_type))
	if hud and hud.has_method("display_weapon_properties"):
		hud.display_weapon_properties()
	return summary

func add_single_ammo(ammo_type: int, count: int) -> Dictionary:
	var res: Dictionary = {"added": 0, "raw_added": 0, "label": "ПАТРОНЫ", "full": true}
	if ammo_manager and ammo_manager.has_method("add_single_ammo_type"):
		res = ammo_manager.call("add_single_ammo_type", ammo_type, count) as Dictionary
	if hud and hud.has_method("display_weapon_properties"):
		hud.display_weapon_properties()
	return res

func repair_current_weapon(amount: float = 55.0) -> bool:
	if current_weapon == null or current_weapon.resources == null:
		return false
	if current_weapon.resources.durability >= current_weapon.resources.max_durability - 0.5:
		return false
	current_weapon.resources.repair(amount)
	if hud and hud.has_method("display_weapon_properties"):
		hud.display_weapon_properties()
	return true

func repair_all_weapons() -> void:
	for w_id in weapon_list:
		var slot := weapon_list[w_id]
		if slot and slot.resources and slot.resources.has_method("repair"):
			slot.resources.repair(slot.resources.max_durability)
	if hud and hud.has_method("display_weapon_properties"):
		hud.display_weapon_properties()

func upgrade_weapon_by_id(w_id: int) -> Dictionary:
	var slot: WeaponSlot = weapon_list.get(w_id, current_weapon)
	if slot == null or slot.resources == null:
		return {"weapon_name": "Оружие", "upgrade_level": 0, "was_max": false}
	var res := slot.resources
	var was_max: bool = (res.upgrade_level >= 3)
	if not was_max:
		res.upgrade_level += 1
	if res.has_method("repair"):
		res.repair(45.0)
	if ammo_manager and ammo_manager.get("ammo_dict") and ammo_manager.get("max_nb_per_ammo_dict"):
		var a_type := res.ammo_type
		if ammo_manager.max_nb_per_ammo_dict.has(a_type):
			var max_a: int = int(ammo_manager.max_nb_per_ammo_dict[a_type])
			var cur_a: int = int(ammo_manager.ammo_dict.get(a_type, 0))
			var gain_a: int = 1 if a_type == 4 else int(ceil(float(max_a) * 0.15))
			if a_type == 3:
				gain_a = maxi(16, int(round(float(gain_a) / 8.0)) * 8)
			if a_type != 4 or cur_a == 0:
				ammo_manager.ammo_dict[a_type] = mini(max_a, cur_a + gain_a)
	if hud and hud.has_method("display_weapon_properties"):
		hud.display_weapon_properties()
	return {"weapon_name": res.weapon_name, "upgrade_level": res.upgrade_level, "was_max": was_max}

func exit_weapon(next_weapon : int) -> void:
	stop_chainsaw_sound()
	if _chainsaw_idle_audio and is_instance_valid(_chainsaw_idle_audio) and _chainsaw_idle_audio.playing:
		_chainsaw_idle_audio.stop()
	can_change_weapons = false
	can_use_weapon = false
	is_aiming = false
	if current_weapon.resources.is_shooting: current_weapon.resources.is_shooting = false
	if current_weapon.resources.is_reloading: current_weapon.resources.is_reloading = false

	anim_manager.play_animation("UnequipAnim%s" % current_weapon.resources.weapon_name, 1.0, false)
	await get_tree().create_timer(minf(0.16, current_weapon.resources.unequip_time)).timeout

	if current_weapon.model:
		current_weapon.model.hide()
	await enter_weapon(next_weapon)

func enter_weapon(next_weapon : int) -> void:
	current_weapon = weapon_list[next_weapon]
	if current_weapon.model:
		current_weapon.model.show()

	shoot_manager.get_current_weapon(current_weapon)
	reload_manager.get_current_weapon(current_weapon)
	anim_manager.get_current_weapon(current_weapon)

	if current_weapon.resources.weapon_name == "Chainsaw":
		var up_snd := SfxBank.pick("chainsaw_up")
		if up_snd:
			await weapon_sound_management(up_snd, 1.0, -3.0)
		_start_chainsaw_idle()
	else:
		var eq_snd := SfxBank.pick("weapon_equip")
		if eq_snd:
			await weapon_sound_management(eq_snd, randf_range(0.94, 1.08), -4.0)
		elif current_weapon.resources.equip_sound:
			await weapon_sound_management(current_weapon.resources.equip_sound, current_weapon.resources.equip_sound_speed)

	anim_manager.play_animation("EquipAnim%s" % current_weapon.resources.weapon_name, 1.0, false)
	await get_tree().create_timer(minf(0.18, current_weapon.resources.equip_time)).timeout

	if current_weapon.resources.is_shooting: current_weapon.resources.is_shooting = false
	if current_weapon.resources.is_reloading: current_weapon.resources.is_reloading = false
	can_use_weapon = true
	can_change_weapons = true
	weapon_stack_updated.emit()

func _process(delta : float) -> void:
	if current_weapon and current_weapon.resources and can_use_weapon:
		var can_ads: bool = (
			Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
			and not get_tree().paused
			and not current_weapon.resources.is_reloading
			and current_weapon.resources.weapon_name != "Chainsaw"
			and current_weapon.resources.weapon_name != "Machete"
		)
		is_aiming = can_ads and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		await weapon_inputs()
		reload_manager.auto_reload()
	else:
		is_aiming = false

	# Smooth ADS FOV zoom + hide 3D Sniper viewmodel when scoped
	if main_cam and viewport_cam:
		var target_fov: float = _base_fov
		var scoped_sniper: bool = false
		if is_aiming and current_weapon and current_weapon.resources:
			var cfg := get_weapon_config(current_weapon.resources.weapon_name)
			target_fov = float(cfg.get("fov_ads", 70.0))
			scoped_sniper = (current_weapon.resources.weapon_name == "SniperRifle")
		main_cam.fov = lerpf(main_cam.fov, target_fov, minf(1.0, delta * 14.0))
		viewport_cam.fov = lerpf(viewport_cam.fov, clampf(target_fov, 55.0, 75.0), minf(1.0, delta * 14.0))
		if current_weapon and current_weapon.model:
			current_weapon.model.visible = not (scoped_sniper and main_cam.fov < 45.0)

	rotate_relative_to_viewport_camera()

func weapon_inputs() -> void:
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return
	if Input.is_action_pressed(shoot_action): shoot_manager.shoot()
	if Input.is_action_just_pressed(reload_action) and not is_action_busy(): reload_manager.reload()

	if Input.is_action_just_pressed(weapon_wheel_up_action):
		if can_change_weapons and not is_action_busy() and !current_weapon.resources.is_shooting and !current_weapon.resources.is_reloading:
			weapon_index = min(weapon_index + 1, weapon_stack.size() - 1)
			await change_weapon(weapon_stack[weapon_index])

	if Input.is_action_just_pressed(weapon_wheel_down_action):
		if can_change_weapons and not is_action_busy() and !current_weapon.resources.is_shooting and !current_weapon.resources.is_reloading:
			weapon_index = max(weapon_index - 1, 0)
			await change_weapon(weapon_stack[weapon_index])

func change_weapon(next_weapon : int) -> void:
	if can_change_weapons and not is_action_busy() and !current_weapon.resources.is_shooting and !current_weapon.resources.is_reloading:
		await exit_weapon(next_weapon)

func rotate_relative_to_viewport_camera() -> void:
	if main_cam:
		global_transform = main_cam.global_transform
	elif viewport_cam:
		global_transform = viewport_cam.global_transform

func display_muzzle_flash() -> void:
	if current_weapon.resources.muzzle_flash_ref and current_weapon.muzzle_flash_spawner:
		var muzzle_flash_ins : GPUParticles3D = current_weapon.resources.muzzle_flash_ref.instantiate()
		add_child(muzzle_flash_ins)
		muzzle_flash_ins.global_position = current_weapon.muzzle_flash_spawner.global_position
		muzzle_flash_ins.emitting = true

func display_bullet_hole(collider_point : Vector3, collider_normal : Vector3) -> void:
	var bullet_decal_instance : Node3D = bullet_decal.instantiate()
	get_tree().get_root().add_child(bullet_decal_instance)
	bullet_decal_instance.global_position = collider_point
	bullet_decal_instance.look_at(collider_point - collider_normal, Vector3.UP)
	bullet_decal_instance.rotate_object_local(Vector3(1.0, 0.0, 0.0), 90)

func weapon_sound_management(sound_name : AudioStream, sound_speed : float, volume_db: float = 0.0) -> void:
	if not sound_name or DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var root_n := get_tree().get_root()
	if not root_n:
		return
	var ap := AudioStreamPlayer.new()
	ap.stream = sound_name
	ap.bus = &"Sfx" if AudioServer.get_bus_index("Sfx") != -1 else &"Master"
	ap.volume_db = volume_db
	ap.pitch_scale = sound_speed
	root_n.add_child(ap)
	ap.play()
	ap.finished.connect(ap.queue_free)

func _start_chainsaw_idle() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var idle_st := SfxBank.get_loop("chainsaw_idle")
	if not idle_st:
		return
	if _chainsaw_idle_audio == null or not is_instance_valid(_chainsaw_idle_audio):
		_chainsaw_idle_audio = AudioStreamPlayer.new()
		_chainsaw_idle_audio.name = "ChainsawIdlePlayer"
		_chainsaw_idle_audio.bus = &"Sfx" if AudioServer.get_bus_index("Sfx") != -1 else &"Master"
		add_child(_chainsaw_idle_audio)
	_chainsaw_idle_audio.stream = idle_st
	_chainsaw_idle_audio.volume_db = -14.0
	_chainsaw_idle_audio.pitch_scale = 1.0
	if not _chainsaw_idle_audio.playing:
		_chainsaw_idle_audio.play()

func play_chainsaw_sound(sound_name: AudioStream, sound_speed: float, volume_db: float = -3.0) -> void:
	if not sound_name or DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if _chainsaw_idle_audio and is_instance_valid(_chainsaw_idle_audio) and _chainsaw_idle_audio.playing:
		_chainsaw_idle_audio.stop()
	if sound_name is AudioStreamWAV:
		var wav := sound_name as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / 2)
	if _chainsaw_audio == null or not is_instance_valid(_chainsaw_audio):
		_chainsaw_audio = AudioStreamPlayer.new()
		_chainsaw_audio.name = "ChainsawLoopPlayer"
		_chainsaw_audio.bus = &"Sfx" if AudioServer.get_bus_index("Sfx") != -1 else &"Master"
		add_child(_chainsaw_audio)
	_chainsaw_audio.volume_db = volume_db
	if _chainsaw_audio.playing:
		if _chainsaw_audio.stream != sound_name:
			_chainsaw_audio.stream = sound_name
			_chainsaw_audio.play()
		else:
			_chainsaw_audio.pitch_scale = lerpf(_chainsaw_audio.pitch_scale, sound_speed, 0.35)
		return
	_chainsaw_audio.stream = sound_name
	_chainsaw_audio.pitch_scale = sound_speed
	_chainsaw_audio.play()

func stop_chainsaw_sound() -> void:
	if _chainsaw_audio and is_instance_valid(_chainsaw_audio) and _chainsaw_audio.playing:
		_chainsaw_audio.stop()
	if current_weapon and current_weapon.resources and current_weapon.resources.weapon_name == "Chainsaw":
		_start_chainsaw_idle()

func force_attack_point_transform_values(attack_point : Marker3D) -> void:
	if attack_point and attack_point.rotation != Vector3.ZERO:
		attack_point.rotation = Vector3.ZERO
