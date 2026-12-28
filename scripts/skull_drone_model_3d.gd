extends Node3D
class_name SkullDroneModel3D

const SKULL_DRONE_GLB = preload("res://models/enemies/skull_drone.glb")

# --- Ссылки на элементы модели для анимации ---
var glb_root           : Node3D = null
var eye_sensor         : MeshInstance3D = null
var eye_material       : StandardMaterial3D = null
var jaw_node           : Node3D = null
var _jaw_base_pos      : Vector3 = Vector3(0.0, -0.02, 0.04)
var thruster_particles : CPUParticles3D = null
var beacon_light       : OmniLight3D = null
var scanner_light      : SpotLight3D = null
var scanner_cone       : MeshInstance3D = null
var scanner_cone_mat   : StandardMaterial3D = null

var _anim_time         : float = 0.0
var _beacon_timer      : float = 0.0
var is_scanning        : bool  = false
var is_fleeing         : bool  = false

func _ready() -> void:
	_build_model()

func _enable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c: Node in node.get_children():
		_enable_shadows_recursive(c)

func _build_model() -> void:
	# 1. Загружаем высокополигональную скульптурную модель кибер-черепа из Blender
	if SKULL_DRONE_GLB:
		glb_root = SKULL_DRONE_GLB.instantiate() as Node3D
		if glb_root:
			glb_root.name = "SkullDroneGLB"
			_enable_shadows_recursive(glb_root)
			add_child(glb_root)

			jaw_node = glb_root.find_child("JawNode", true, false) as Node3D
			if jaw_node:
				_jaw_base_pos = jaw_node.position

			eye_sensor = glb_root.find_child("EyeSensor", true, false) as MeshInstance3D

	# Материал красного оптического сканера (для пульсации при обнаружении)
	eye_material = StandardMaterial3D.new()
	eye_material.albedo_color = Color(1.0, 0.10, 0.10)
	eye_material.emission_enabled = true
	eye_material.emission = Color(1.8, 0.14, 0.14)
	eye_material.emission_energy_multiplier = 2.2
	if eye_sensor:
		eye_sensor.material_override = eye_material

	# 2. Частицы реактивных выхлопов из микротурбин
	thruster_particles = CPUParticles3D.new()
	thruster_particles.name = "ThrusterSparks"
	thruster_particles.amount = 28
	thruster_particles.lifetime = 0.4
	thruster_particles.speed_scale = 1.2
	thruster_particles.explosiveness = 0.05
	thruster_particles.randomness = 0.5
	thruster_particles.direction = Vector3(0.0, -1.0, -0.4)
	thruster_particles.spread = 22.0
	thruster_particles.initial_velocity_min = 2.0
	thruster_particles.initial_velocity_max = 4.5
	thruster_particles.gravity = Vector3(0.0, 1.5, 0.0)
	thruster_particles.color = Color(0.3, 0.8, 1.0, 0.85)

	var p_mesh := SphereMesh.new()
	p_mesh.radius = 0.022
	p_mesh.height = 0.044
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.4, 0.85, 1.0)
	p_mat.emission_enabled = true
	p_mat.emission = Color(0.5, 1.2, 2.0)
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thruster_particles.mesh = p_mesh
	thruster_particles.material_override = p_mat
	thruster_particles.position = Vector3(0.0, -0.20, -0.24)
	add_child(thruster_particles)

	# 3. Сигнальный маячок на антенне
	beacon_light = OmniLight3D.new()
	beacon_light.light_color = Color(1.0, 0.15, 0.15)
	beacon_light.light_energy = 1.5
	beacon_light.omni_range = 3.5
	beacon_light.position = Vector3(-0.14, 0.84, -0.26)
	add_child(beacon_light)

	# 4. Сканирующий красный прожектор из левого оптического сенсора
	scanner_light = SpotLight3D.new()
	scanner_light.name = "ScannerLight"
	scanner_light.light_color = Color(1.0, 0.12, 0.12)
	scanner_light.light_energy = 2.6
	scanner_light.spot_range = 28.0
	scanner_light.spot_angle = 32.0
	scanner_light.spot_attenuation = 0.65
	scanner_light.position = Vector3(-0.155, 0.175, 0.40)
	scanner_light.rotation_degrees = Vector3(-25.0, 0.0, 0.0)
	add_child(scanner_light)

	# 5. Волюметрический конус сканера
	scanner_cone = MeshInstance3D.new()
	scanner_cone.name = "ScannerCone"
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.05
	cone_mesh.bottom_radius = 3.6
	cone_mesh.height = 18.0
	scanner_cone.mesh = cone_mesh
	scanner_cone.rotation_degrees = Vector3(-65.0, 0.0, 0.0)
	scanner_cone.position = Vector3(-0.155, -3.6, 8.2)

	scanner_cone_mat = StandardMaterial3D.new()
	scanner_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scanner_cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	scanner_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	scanner_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scanner_cone_mat.albedo_color = Color(1.0, 0.12, 0.12, 0.14)
	scanner_cone.material_override = scanner_cone_mat
	add_child(scanner_cone)

func _process(delta: float) -> void:
	_anim_time += delta

	# 1. Мигание сигнального маячка на антенне (2 раза в секунду)
	_beacon_timer += delta
	if beacon_light:
		beacon_light.visible = fmod(_beacon_timer, 0.5) < 0.25

	# 2. Реалистичное шарнирное движение нижней челюсти
	if jaw_node:
		var jaw_rot: float = 0.06 + sin(_anim_time * 2.2) * 0.04
		var jaw_y_off: float = 0.0
		if is_scanning:
			jaw_rot += 0.08 + sin(_anim_time * 12.0) * 0.08
			jaw_y_off = sin(_anim_time * 14.0) * 0.008
		jaw_node.rotation.x = jaw_rot
		jaw_node.position.y = _jaw_base_pos.y + jaw_y_off

	# 3. Пульсация красного луча сканера
	if is_scanning:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 10.0)
		if scanner_light:
			scanner_light.light_energy = 2.4 + pulse * 2.8
			scanner_light.light_color = Color(1.0, 0.15 + pulse * 0.25, 0.15)
		if scanner_cone_mat:
			scanner_cone_mat.albedo_color.a = 0.14 + pulse * 0.18
		if eye_material:
			eye_material.emission_energy_multiplier = 2.4 + pulse * 2.8
	else:
		if scanner_light:
			scanner_light.light_energy = 1.4
			scanner_light.light_color = Color(0.9, 0.2, 0.2)
		if scanner_cone_mat:
			scanner_cone_mat.albedo_color.a = 0.08
		if eye_material:
			eye_material.emission_energy_multiplier = 1.6

	# 4. Форсаж турбин при бегстве
	if is_fleeing and thruster_particles:
		thruster_particles.amount = 45
		thruster_particles.speed_scale = 2.4
		thruster_particles.initial_velocity_min = 6.0
		thruster_particles.initial_velocity_max = 12.0
		if scanner_cone:
			scanner_cone.visible = false
		if scanner_light:
			scanner_light.visible = false
