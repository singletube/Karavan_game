extends Node3D
class_name SkullDroneModel3D

const SKULL_DRONE_GLB = preload("res://models/enemies/skull_drone.glb")

# --- Ссылки на элементы модели для анимации ---
var glb_root           : Node3D = null
var eye_sensor         : MeshInstance3D = null
var eye_material       : StandardMaterial3D = null
var jaw_node           : Node3D = null
var _jaw_base_pos      : Vector3 = Vector3(0.0, -0.02, 0.04)
var thruster_particles : GPUParticles3D = null
var beacon_light       : OmniLight3D = null

# --- Реалистичный узел LiDAR-сканирования ---
var scan_rig           : Node3D = null
var scanner_light      : SpotLight3D = null
var scanner_cone       : MeshInstance3D = null
var scanner_cone_mat   : ShaderMaterial = null
var laser_sheet        : MeshInstance3D = null
var laser_sheet_mat    : StandardMaterial3D = null
var aperture_ring      : MeshInstance3D = null
var pulse_rings        : Array[MeshInstance3D] = []
var scan_reticle       : Node3D = null
var scan_reticle_mat   : StandardMaterial3D = null
var scan_motes         : GPUParticles3D = null

# --- Эффекты падения и чёрного дыма при сбитии ---
var crash_smoke_particles  : GPUParticles3D = null
var crash_sparks_particles : GPUParticles3D = null
var crash_fire_light       : OmniLight3D = null

var _anim_time         : float = 0.0
var _beacon_timer      : float = 0.0
var _crash_flicker_t   : float = 0.0
var is_scanning        : bool  = false
var is_fleeing         : bool  = false
var is_crashing        : bool  = false
var scan_target_pos    : Vector3 = Vector3.ZERO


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

	# Материал синего/голубого оптического LiDAR-сканера
	eye_material = StandardMaterial3D.new()
	eye_material.albedo_color = Color(0.12, 0.68, 1.0)
	eye_material.emission_enabled = true
	eye_material.emission = Color(0.18, 0.85, 2.0)
	eye_material.emission_energy_multiplier = 2.2
	if eye_sensor:
		eye_sensor.material_override = eye_material

	# 2. Частицы реактивных выхлопов из микротурбин (VfxLibrary GPU)
	thruster_particles = GPUParticles3D.new()
	thruster_particles.name = "ThrusterSparks"
	thruster_particles.amount = 18
	thruster_particles.lifetime = 0.35
	thruster_particles.speed_scale = 1.25
	thruster_particles.explosiveness = 0.05
	thruster_particles.randomness = 0.5
	thruster_particles.visibility_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))
	var th_pmat := ParticleProcessMaterial.new()
	th_pmat.direction = Vector3(0.0, -1.0, -0.4)
	th_pmat.spread = 22.0
	th_pmat.initial_velocity_min = 2.0
	th_pmat.initial_velocity_max = 4.5
	th_pmat.gravity = Vector3(0.0, 1.2, 0.0)
	th_pmat.scale_min = 0.16
	th_pmat.scale_max = 0.32
	var th_grad := Gradient.new()
	th_grad.colors = PackedColorArray([Color(0.55, 0.92, 1.0, 0.95), Color(0.20, 0.55, 1.0, 0.0)])
	th_grad.offsets = PackedFloat32Array([0.0, 1.0])
	var th_ramp := GradientTexture1D.new()
	th_ramp.gradient = th_grad
	th_pmat.color_ramp = th_ramp
	thruster_particles.process_material = th_pmat
	var p_mat := StandardMaterial3D.new()
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	p_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.vertex_color_use_as_albedo = true
	p_mat.albedo_texture = VfxLibrary.get_fire_tex()
	p_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	p_mat.billboard_keep_scale = true
	var th_quad := QuadMesh.new()
	th_quad.size = Vector2(0.45, 0.45)
	th_quad.material = p_mat
	thruster_particles.draw_pass_1 = th_quad
	thruster_particles.position = Vector3(0.0, -0.20, -0.24)
	add_child(thruster_particles)

	# 3. Сигнальный маячок на антенне
	beacon_light = OmniLight3D.new()
	beacon_light.light_color = Color(0.20, 0.72, 1.0)
	beacon_light.light_energy = 1.5
	beacon_light.omni_range = 3.5
	beacon_light.shadow_enabled = false
	beacon_light.distance_fade_enabled = true
	beacon_light.position = Vector3(-0.14, 0.84, -0.26)
	add_child(beacon_light)

	# 4. Узел LiDAR-сканирования на левом оптическом сенсоре (-Z направлен на цель)
	scan_rig = Node3D.new()
	scan_rig.name = "ScanRig"
	scan_rig.position = Vector3(-0.155, 0.175, 0.40)
	add_child(scan_rig)

	# Вращающееся кольцо апертуры на линзе глаза
	aperture_ring = MeshInstance3D.new()
	aperture_ring.name = "ApertureRing"
	var ap_torus := TorusMesh.new()
	ap_torus.inner_radius = 0.045
	ap_torus.outer_radius = 0.062
	aperture_ring.mesh = ap_torus
	aperture_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var ap_mat := StandardMaterial3D.new()
	ap_mat.albedo_color = Color(0.15, 0.72, 1.0)
	ap_mat.emission_enabled = true
	ap_mat.emission = Color(0.20, 0.90, 2.0)
	ap_mat.emission_energy_multiplier = 2.6
	aperture_ring.material_override = ap_mat
	scan_rig.add_child(aperture_ring)

	scanner_light = SpotLight3D.new()
	scanner_light.name = "ScannerLight"
	scanner_light.light_color = Color(0.18, 0.70, 1.0)
	scanner_light.light_energy = 2.8
	scanner_light.spot_range = 28.0
	scanner_light.spot_angle = 26.0
	scanner_light.spot_attenuation = 0.65
	scanner_light.shadow_enabled = false
	scanner_light.distance_fade_enabled = true
	scan_rig.add_child(scanner_light)

	# Волюметрический конус сканера (узкий край у глаза, широкий у цели)
	scanner_cone = MeshInstance3D.new()
	scanner_cone.name = "ScannerCone"
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.04
	cone_mesh.bottom_radius = 2.9
	cone_mesh.height = 17.0
	cone_mesh.radial_segments = 24
	cone_mesh.rings = 8
	scanner_cone.mesh = cone_mesh
	scanner_cone.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	scanner_cone.position = Vector3(0.0, 0.0, -8.5)

	var cone_shader := Shader.new()
	cone_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(0.14, 0.68, 1.0, 1.0);
uniform float intensity = 0.22;
uniform float scan_speed = 14.0;

void fragment() {
	float fresnel = pow(abs(dot(NORMAL, VIEW)), 1.45);
	float dist_fade = (1.0 - smoothstep(0.15, 1.0, UV.y)) * smoothstep(0.0, 0.06, UV.y);
	float scanline = 0.62 + 0.38 * sin(UV.y * 58.0 - TIME * scan_speed);
	float alpha = fresnel * dist_fade * scanline * intensity;
	ALBEDO = beam_color.rgb * (1.4 + 0.6 * scanline);
	ALPHA = clamp(alpha, 0.0, 0.85);
}
"""
	scanner_cone_mat = ShaderMaterial.new()
	scanner_cone_mat.shader = cone_shader
	scanner_cone.material_override = scanner_cone_mat
	scan_rig.add_child(scanner_cone)

	# Лазерная плоскость развёртки (Laser Sweep Sheet)
	laser_sheet = MeshInstance3D.new()
	laser_sheet.name = "LaserSweepSheet"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.8, 16.0)
	laser_sheet.mesh = qm
	laser_sheet.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	laser_sheet.position = Vector3(0.0, 0.0, -8.0)
	laser_sheet_mat = StandardMaterial3D.new()
	laser_sheet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	laser_sheet_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	laser_sheet_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	laser_sheet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	laser_sheet_mat.albedo_color = Color(0.18, 0.78, 1.0, 0.18)
	laser_sheet.material_override = laser_sheet_mat
	scan_rig.add_child(laser_sheet)

	# 3 бегущих кольца импульса сканирования
	for ri in range(3):
		var ring := MeshInstance3D.new()
		ring.name = "ScanPulseRing_%d" % ri
		var tm := TorusMesh.new()
		tm.inner_radius = 0.86
		tm.outer_radius = 0.98
		ring.mesh = tm
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = Color(0.20, 0.82, 1.0, 0.50)
		ring.material_override = rmat
		scan_rig.add_child(ring)
		pulse_rings.append(ring)

	# Пылевые частицы, подсвеченные лучом сканера
	scan_motes = GPUParticles3D.new()
	scan_motes.name = "ScanDustMotes"
	scan_motes.amount = 18
	scan_motes.lifetime = 1.1
	scan_motes.visibility_aabb = AABB(Vector3(-3.0, -3.0, -18.0), Vector3(6.0, 6.0, 18.0))
	var m_pmat := ParticleProcessMaterial.new()
	m_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m_pmat.emission_box_extents = Vector3(0.8, 0.8, 6.5)
	m_pmat.direction = Vector3(0.0, 0.3, -1.0)
	m_pmat.spread = 35.0
	m_pmat.initial_velocity_min = 0.4
	m_pmat.initial_velocity_max = 1.4
	m_pmat.gravity = Vector3(0.0, 0.15, 0.0)
	scan_motes.process_material = m_pmat
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.025
	mote_mesh.height = 0.05
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_color = Color(0.25, 0.85, 1.0)
	mote_mat.emission_enabled = true
	mote_mat.emission = Color(0.25, 0.95, 2.0)
	mote_mat.emission_energy_multiplier = 2.4
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mesh.material = mote_mat
	scan_motes.draw_pass_1 = mote_mesh
	scan_motes.position = Vector3(0.0, 0.0, -7.5)
	scan_rig.add_child(scan_motes)

	# Наземное кольцо-прицел LiDAR-сканера
	scan_reticle = Node3D.new()
	scan_reticle.name = "ScanGroundReticle"
	scan_reticle.top_level = true
	scan_reticle.visible = false
	scan_reticle_mat = StandardMaterial3D.new()
	scan_reticle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scan_reticle_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	scan_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scan_reticle_mat.albedo_color = Color(0.18, 0.78, 1.0, 0.60)

	var ret_ring := MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 1.35
	rt.outer_radius = 1.50
	ret_ring.mesh = rt
	ret_ring.material_override = scan_reticle_mat
	scan_reticle.add_child(ret_ring)

	var ret_line := MeshInstance3D.new()
	var rl := BoxMesh.new()
	rl.size = Vector3(2.8, 0.02, 0.07)
	ret_line.mesh = rl
	ret_line.material_override = scan_reticle_mat
	scan_reticle.add_child(ret_line)
	add_child(scan_reticle)

	# 5. Эффекты падения сбитого дрона: густой чёрный дым и горящие искры
	_build_crash_fx()


func _build_crash_fx() -> void:
	var puff_tex: Texture2D = VfxLibrary.get_smoke_tex()

	crash_smoke_particles = GPUParticles3D.new()
	crash_smoke_particles.name = "CrashBlackSmoke"
	crash_smoke_particles.emitting = false
	crash_smoke_particles.amount = 48
	crash_smoke_particles.lifetime = 1.9
	crash_smoke_particles.local_coords = false
	crash_smoke_particles.visibility_aabb = AABB(Vector3(-14.0, -14.0, -14.0), Vector3(28.0, 28.0, 28.0))

	var sm_pmat := ParticleProcessMaterial.new()
	sm_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sm_pmat.emission_sphere_radius = 0.22
	sm_pmat.direction = Vector3(0.0, 1.0, 0.0)
	sm_pmat.spread = 35.0
	sm_pmat.initial_velocity_min = 0.8
	sm_pmat.initial_velocity_max = 2.6
	sm_pmat.gravity = Vector3(0.0, 2.2, 0.0)
	sm_pmat.scale_min = 0.9
	sm_pmat.scale_max = 2.8
	var smoke_grad := Gradient.new()
	smoke_grad.colors = PackedColorArray([
		Color(0.05, 0.05, 0.06, 0.90),
		Color(0.08, 0.08, 0.09, 0.65),
		Color(0.12, 0.12, 0.13, 0.0),
	])
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var smoke_ramp := GradientTexture1D.new()
	smoke_ramp.gradient = smoke_grad
	sm_pmat.color_ramp = smoke_ramp
	crash_smoke_particles.process_material = sm_pmat

	var sm_mat := StandardMaterial3D.new()
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_mat.vertex_color_use_as_albedo = true
	if puff_tex:
		sm_mat.albedo_texture = puff_tex
	sm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm_mat.billboard_keep_scale = true
	var sm_quad := QuadMesh.new()
	sm_quad.size = Vector2(1.45, 1.45)
	sm_quad.material = sm_mat
	crash_smoke_particles.draw_pass_1 = sm_quad
	add_child(crash_smoke_particles)

	crash_sparks_particles = GPUParticles3D.new()
	crash_sparks_particles.name = "CrashFireSparks"
	crash_sparks_particles.emitting = false
	crash_sparks_particles.amount = 32
	crash_sparks_particles.lifetime = 0.65
	crash_sparks_particles.local_coords = false
	crash_sparks_particles.visibility_aabb = AABB(Vector3(-10.0, -10.0, -10.0), Vector3(20.0, 20.0, 20.0))

	var sp_pmat := ParticleProcessMaterial.new()
	sp_pmat.particle_flag_align_y = true
	sp_pmat.direction = Vector3(0.0, 1.0, 0.0)
	sp_pmat.spread = 180.0
	sp_pmat.initial_velocity_min = 2.4
	sp_pmat.initial_velocity_max = 6.8
	sp_pmat.gravity = Vector3(0.0, -12.0, 0.0)
	sp_pmat.color_ramp = VfxLibrary._make_ramp(
		PackedColorArray([Color(3.4, 2.6, 1.2, 1.0), Color(2.4, 0.9, 0.15, 0.9), Color(1.0, 0.2, 0.02, 0.0)]),
		PackedFloat32Array([0.0, 0.45, 1.0])
	)
	crash_sparks_particles.process_material = sp_pmat
	crash_sparks_particles.draw_pass_1 = VfxLibrary._get_spark_ribbon_mesh("hot")
	add_child(crash_sparks_particles)

	crash_fire_light = OmniLight3D.new()
	crash_fire_light.name = "CrashFireLight"
	crash_fire_light.light_color = Color(1.0, 0.45, 0.10)
	crash_fire_light.light_energy = 3.5
	crash_fire_light.omni_range = 8.0
	crash_fire_light.shadow_enabled = false
	crash_fire_light.distance_fade_enabled = true
	crash_fire_light.visible = false
	add_child(crash_fire_light)


func start_crash() -> void:
	is_crashing = true
	is_scanning = false
	_crash_flicker_t = 0.35
	if scan_rig:
		scan_rig.visible = false
	if scan_reticle:
		scan_reticle.visible = false
	if thruster_particles:
		thruster_particles.emitting = false
	if beacon_light:
		beacon_light.visible = false
	if crash_smoke_particles:
		crash_smoke_particles.emitting = true
	if crash_sparks_particles:
		crash_sparks_particles.emitting = true
	if crash_fire_light:
		crash_fire_light.visible = true


func detach_smoke_trail(world_parent: Node) -> void:
	if crash_smoke_particles and is_instance_valid(crash_smoke_particles) and world_parent and is_instance_valid(world_parent):
		var gpos := crash_smoke_particles.global_position
		if crash_smoke_particles.get_parent():
			crash_smoke_particles.get_parent().remove_child(crash_smoke_particles)
		world_parent.add_child(crash_smoke_particles)
		crash_smoke_particles.global_position = gpos
		crash_smoke_particles.emitting = false
		if world_parent.get_tree():
			world_parent.get_tree().create_timer(2.2).timeout.connect(func():
				if is_instance_valid(crash_smoke_particles):
					crash_smoke_particles.queue_free()
			)


func _process(delta: float) -> void:
	_anim_time += delta

	if is_crashing:
		_crash_flicker_t = maxf(0.0, _crash_flicker_t - delta)
		if eye_material:
			eye_material.emission_energy_multiplier = 3.0 * (_crash_flicker_t / 0.35) if (fmod(_anim_time, 0.09) < 0.045 and _crash_flicker_t > 0.0) else 0.0
		if crash_fire_light:
			crash_fire_light.light_energy = 2.6 + sin(_anim_time * 28.0) * 1.4
		return

	# 1. Мигание сигнального маячка на антенне
	_beacon_timer += delta
	if beacon_light:
		beacon_light.visible = fmod(_beacon_timer, 0.5) < 0.25

	# 2. Шарнирное движение нижней челюсти
	if jaw_node:
		var jaw_rot: float = 0.06 + sin(_anim_time * 2.2) * 0.04
		var jaw_y_off: float = 0.0
		if is_scanning:
			jaw_rot += 0.08 + sin(_anim_time * 12.0) * 0.08
			jaw_y_off = sin(_anim_time * 14.0) * 0.008
		jaw_node.rotation.x = jaw_rot
		jaw_node.position.y = _jaw_base_pos.y + jaw_y_off

	# 3. Реалистичное LiDAR-сканирование с развёрткой луча, кольцами и наземным прицелом
	if scan_rig and not is_fleeing:
		scan_rig.visible = true
		if scan_target_pos != Vector3.ZERO and scan_rig.is_inside_tree():
			var sweep_yaw := sin(_anim_time * 2.4) * 2.2
			var sweep_pitch := cos(_anim_time * 1.7) * 0.8
			var aim_pt := scan_target_pos + Vector3(sweep_yaw, sweep_pitch, sin(_anim_time * 1.9) * 1.6)
			if scan_rig.global_position.distance_squared_to(aim_pt) > 0.25:
				scan_rig.look_at(aim_pt, Vector3.UP)

		if aperture_ring:
			aperture_ring.rotation.y = _anim_time * (5.5 if is_scanning else 1.8)
		if laser_sheet:
			laser_sheet.rotation.z = sin(_anim_time * 4.2) * 0.65

		for i in range(pulse_rings.size()):
			var ring := pulse_rings[i]
			var t := fmod(_anim_time * (0.95 if is_scanning else 0.45) + float(i) * 0.333, 1.0)
			ring.position = Vector3(0.0, 0.0, -0.6 - t * 14.5)
			var sc := lerpf(0.09, 2.35, t)
			ring.scale = Vector3(sc, sc, sc)
			var rmat := ring.material_override as StandardMaterial3D
			if rmat:
				rmat.albedo_color.a = (1.0 - t) * (0.55 if is_scanning else 0.22)

		if scan_motes:
			scan_motes.emitting = is_scanning

		if scan_reticle:
			scan_reticle.visible = is_scanning and scan_target_pos != Vector3.ZERO
			if scan_reticle.visible:
				var gy := DesertGenerator.get_height(scan_target_pos.x, scan_target_pos.z) + 0.08
				scan_reticle.global_position = Vector3(scan_target_pos.x + sin(_anim_time * 2.4) * 1.6, gy, scan_target_pos.z + sin(_anim_time * 1.9) * 1.2)
				scan_reticle.rotation.y = _anim_time * 2.6
				var p_sc := 0.92 + 0.16 * sin(_anim_time * 8.0)
				scan_reticle.scale = Vector3(p_sc, 1.0, p_sc)

	if is_scanning:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 10.0)
		if scanner_light:
			scanner_light.light_energy = 2.6 + pulse * 2.6
			scanner_light.light_color = Color(0.14, 0.68 + pulse * 0.22, 1.0)
		if scanner_cone_mat:
			scanner_cone_mat.set_shader_parameter("intensity", 0.20 + pulse * 0.14)
		if laser_sheet_mat:
			laser_sheet_mat.albedo_color.a = 0.12 + pulse * 0.12
		if eye_material:
			eye_material.emission_energy_multiplier = 2.4 + pulse * 2.8
	else:
		if scanner_light:
			scanner_light.light_energy = 1.1
			scanner_light.light_color = Color(0.18, 0.60, 0.95)
		if scanner_cone_mat:
			scanner_cone_mat.set_shader_parameter("intensity", 0.08)
		if laser_sheet_mat:
			laser_sheet_mat.albedo_color.a = 0.04
		if eye_material:
			eye_material.emission_energy_multiplier = 1.6

	# 4. Форсаж турбин при бегстве
	if is_fleeing:
		if scan_rig:
			scan_rig.visible = false
		if scan_reticle:
			scan_reticle.visible = false
		if thruster_particles:
			thruster_particles.amount = 45
			thruster_particles.speed_scale = 2.4
			thruster_particles.initial_velocity_min = 6.0
			thruster_particles.initial_velocity_max = 12.0
