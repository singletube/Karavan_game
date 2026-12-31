extends RigidBody3D
class_name FragGrenade

## Осколочная граната курьера [G] с PBR-корпусом, мигающим запалом и брутальной детонацией.

const GoreGibClass = preload("res://scripts/gore_gib.gd")

var fuse_time: float = 2.2
var blast_radius: float = 8.5
var max_damage: int = 140
var thrower: Node = null

var _detonated: bool = false
var _blink_timer: float = 0.0
var _bounce_sfx_cd: float = 0.0
var _led_mat: StandardMaterial3D = null
var _led_light: OmniLight3D = null

func _ready() -> void:
	mass = 0.65
	continuous_cd = true
	collision_layer = 0
	collision_mask = 1

	var p_mat := PhysicsMaterial.new()
	p_mat.bounce = 0.35
	p_mat.friction = 0.65
	physics_material_override = p_mat

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.14
	col.shape = sph
	add_child(col)

	_build_model()

func _build_model() -> void:
	var tex_metal := PropModels3D._load_tex("blued_metal.png")
	var tex_rust := PropModels3D._load_tex("corrugated_rust.png")

	# Основной сегментированный стальной корпус
	var body_mi := MeshInstance3D.new()
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.095
	body_mesh.height = 0.21
	body_mi.mesh = body_mesh
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.28, 0.34, 0.26)
	body_mat.metallic = 0.78
	body_mat.roughness = 0.42
	if tex_metal:
		body_mat.albedo_texture = tex_metal
		body_mat.uv1_triplanar = true
	body_mi.material_override = body_mat
	add_child(body_mi)

	# 2 ребристых осколочных пояска
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.42, 0.34, 0.28)
	band_mat.metallic = 0.72
	band_mat.roughness = 0.52
	if tex_rust:
		band_mat.albedo_texture = tex_rust
		band_mat.uv1_triplanar = true

	for y_off in [-0.032, 0.032]:
		var band_mi := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.102
		bm.bottom_radius = 0.102
		bm.height = 0.022
		band_mi.mesh = bm
		band_mi.position = Vector3(0.0, y_off, 0.0)
		band_mi.material_override = band_mat
		add_child(band_mi)

	# Латунная запальная головка, скоба и кольцо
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
	add_child(head_mi)

	var lever_mi := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.022, 0.11, 0.026)
	lever_mi.mesh = lm
	lever_mi.position = Vector3(0.068, 0.075, 0.0)
	lever_mi.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	lever_mi.material_override = brass_mat
	add_child(lever_mi)

	var ring_mi := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.026
	rm.bottom_radius = 0.026
	rm.height = 0.008
	ring_mi.mesh = rm
	ring_mi.position = Vector3(-0.04, 0.125, 0.0)
	ring_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring_mi.material_override = brass_mat
	add_child(ring_mi)

	# Мигающий красный светодиод запала
	var led_mi := MeshInstance3D.new()
	var led_m := SphereMesh.new()
	led_m.radius = 0.024
	led_m.height = 0.048
	led_mi.mesh = led_m
	led_mi.position = Vector3(0.0, 0.148, 0.0)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(1.0, 0.12, 0.08)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.15, 0.10)
	_led_mat.emission_energy_multiplier = 3.5
	led_mi.material_override = _led_mat
	add_child(led_mi)

	_led_light = OmniLight3D.new()
	_led_light.light_color = Color(1.0, 0.15, 0.10)
	_led_light.light_energy = 1.6
	_led_light.omni_range = 2.6
	_led_light.position = Vector3(0.0, 0.16, 0.0)
	add_child(_led_light)

func _physics_process(delta: float) -> void:
	if _detonated:
		return

	fuse_time -= delta
	_blink_timer += delta * lerpf(6.0, 26.0, clampf(1.0 - fuse_time / 2.2, 0.0, 1.0))
	var blink_on: bool = sin(_blink_timer * TAU) > 0.0
	if _led_light:
		_led_light.visible = blink_on
	if _led_mat:
		_led_mat.emission_energy_multiplier = 4.5 if blink_on else 0.4

	if _bounce_sfx_cd > 0.0:
		_bounce_sfx_cd -= delta

	# Защита от провала под дюны
	var gh: float = DesertGenerator.get_height(global_position.x, global_position.z) + 0.14
	if global_position.y < gh:
		global_position.y = gh
		if linear_velocity.y < 0.0:
			if absf(linear_velocity.y) > 1.8 and _bounce_sfx_cd <= 0.0:
				_bounce_sfx_cd = 0.16
				SfxBank.play_3d(get_tree(), "grenade_bounce", global_position, -5.0, 0.90, 1.15, 22.0)
			linear_velocity.y = absf(linear_velocity.y) * 0.32
			linear_velocity.x *= 0.65
			linear_velocity.z *= 0.65

	if fuse_time <= 0.0:
		detonate()

func detonate() -> void:
	if _detonated:
		return
	_detonated = true

	var tree := get_tree()
	var root_node := tree.root if tree else null
	var pos := global_position

	# 1. Звук взрыва
	if tree:
		SfxBank.play_3d(tree, "explosion", pos, 4.5, 0.88, 1.06, 75.0, 12.0)

	# 2. Кратер и гарь на песке
	var s_fx := get_node_or_null("/root/SandEffects")
	if s_fx and s_fx.has_method("add_explosion_crater"):
		s_fx.add_explosion_crater(pos)

	# 3. Огненные частицы, дым и вспышка
	if root_node:
		_spawn_explosion_vfx(root_node, pos)

	# 4. Урон и отброс врагам + пробуждение спящих киборгов в радиусе 42м
	if tree:
		var seen: Dictionary = {}
		var targets: Array = []
		for e in tree.get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not seen.has(e.get_instance_id()):
				seen[e.get_instance_id()] = true
				targets.append(e)
		for e in tree.get_nodes_in_group("Enemies"):
			if is_instance_valid(e) and not seen.has(e.get_instance_id()):
				seen[e.get_instance_id()] = true
				targets.append(e)

		for e in targets:
			if not (e is Node3D):
				continue
			var en := e as Node3D
			var d: float = pos.distance_to(en.global_position)
			if d <= 55.0 and e.has_method("alert_to_sound"):
				e.alert_to_sound(pos, 55.0)
			if d <= 42.0 and e.get("is_dormant") == true and e.has_method("wake_up"):
				e.wake_up(true)
			if d <= blast_radius:
				var falloff: float = clampf(1.0 - (d / blast_radius) * 0.72, 0.28, 1.0)
				var dmg: int = maxi(10, int(round(float(max_damage) * falloff)))
				var dir: Vector3 = (en.global_position - pos)
				dir.y = 0.0
				dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
				var body_pt := en.global_position + Vector3(0.0, 0.85, 0.0)
				if e.has_method("take_damage"):
					e.take_damage(dmg, dir, body_pt)
				if e is CharacterBody3D and not (e.get("is_dead") == true):
					(e as CharacterBody3D).velocity += dir * 11.0 + Vector3.UP * 4.5

		# 5. Тряска камеры и близкий урон осколками игрокам
		for p in tree.get_nodes_in_group("player"):
			if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
				var pd: float = pos.distance_to((p as Node3D).global_position)
				if pd <= 26.0 and p.has_method("add_camera_shake"):
					p.add_camera_shake(clampf(1.0 - pd / 26.0, 0.15, 1.0) * 0.55, 0.42)
				if pd < 3.5 and p.has_method("take_damage"):
					var self_dmg: int = maxi(4, int(round(38.0 * (1.0 - pd / 3.5))))
					var p_dir := ((p as Node3D).global_position - pos).normalized()
					p.take_damage(self_dmg, p_dir, pos)

		# 6. Урон каравану вплотную и детонация бочек в радиусе взрыва
		for c in tree.get_nodes_in_group("caravan"):
			if c is Node3D and is_instance_valid(c) and not (c.get("is_destroyed") == true):
				var cd: float = pos.distance_to((c as Node3D).global_position)
				if cd <= 5.5 and c.has_method("take_damage"):
					var c_dmg: int = maxi(15, int(round(85.0 * (1.0 - cd / 5.5))))
					var c_dir := ((c as Node3D).global_position - pos).normalized()
					c.take_damage(c_dmg, c_dir, pos, "FragGrenade")

		for b in tree.get_nodes_in_group("explosive_barrel"):
			if b is Node3D and is_instance_valid(b) and pos.distance_to((b as Node3D).global_position) <= blast_radius and b.has_method("detonate"):
				var b_ref: WeakRef = weakref(b)
				tree.create_timer(0.08).timeout.connect(func():
					var tb: Variant = b_ref.get_ref()
					if tb and is_instance_valid(tb) and tb.has_method("detonate"):
						tb.detonate()
				)

	queue_free()

func _spawn_explosion_vfx(root_node: Node, pos: Vector3) -> void:
	var fire := CPUParticles3D.new()
	fire.name = "GrenadeFireBurst"
	fire.emitting = false
	fire.one_shot = true
	fire.explosiveness = 0.95
	fire.amount = 36
	fire.lifetime = 0.55
	fire.direction = Vector3.UP
	fire.spread = 180.0
	fire.initial_velocity_min = 4.0
	fire.initial_velocity_max = 11.0
	fire.gravity = Vector3(0.0, -4.5, 0.0)
	fire.color = Color(1.0, 0.52, 0.12, 0.95)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.60, 0.15)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.45, 0.08)
	fm.emission_energy_multiplier = 3.5
	var f_sph := SphereMesh.new()
	f_sph.radius = 0.14
	f_sph.height = 0.28
	f_sph.material = fm
	fire.mesh = f_sph
	root_node.add_child(fire)
	fire.global_position = pos + Vector3(0.0, 0.25, 0.0)
	fire.restart()
	fire.emitting = true
	fire.finished.connect(fire.queue_free)

	var smoke := CPUParticles3D.new()
	smoke.name = "GrenadeSmoke"
	smoke.emitting = false
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.amount = 20
	smoke.lifetime = 1.15
	smoke.direction = Vector3.UP
	smoke.spread = 120.0
	smoke.initial_velocity_min = 1.5
	smoke.initial_velocity_max = 4.5
	smoke.gravity = Vector3(0.0, 2.2, 0.0)
	var sm_mat := StandardMaterial3D.new()
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.albedo_color = Color(0.18, 0.16, 0.15, 0.72)
	var s_sph := SphereMesh.new()
	s_sph.radius = 0.35
	s_sph.height = 0.70
	s_sph.material = sm_mat
	smoke.mesh = s_sph
	root_node.add_child(smoke)
	smoke.global_position = pos + Vector3(0.0, 0.3, 0.0)
	smoke.restart()
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)

	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.58, 0.18)
	flash.light_energy = 9.0
	flash.omni_range = 16.0
	root_node.add_child(flash)
	flash.global_position = pos + Vector3(0.0, 0.6, 0.0)
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.22)
	tw.tween_callback(flash.queue_free)
