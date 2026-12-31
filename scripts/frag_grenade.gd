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
	if ResourceLoader.exists("res://models/weapons_v2/frag_grenade.glb"):
		var packed := load("res://models/weapons_v2/frag_grenade.glb") as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			if inst:
				inst.name = "FragGrenadeGLB"
				add_child(inst)
				var led_mi := inst.find_child("FuseLED", true, false) as MeshInstance3D
				if led_mi:
					_led_mat = StandardMaterial3D.new()
					_led_mat.albedo_color = Color(1.0, 0.12, 0.08)
					_led_mat.emission_enabled = true
					_led_mat.emission = Color(1.0, 0.15, 0.10)
					_led_mat.emission_energy_multiplier = 3.5
					led_mi.material_override = _led_mat

	_led_light = OmniLight3D.new()
	_led_light.light_color = Color(1.0, 0.15, 0.10)
	_led_light.light_energy = 1.6
	_led_light.omni_range = 2.6
	_led_light.shadow_enabled = false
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
	VfxLibrary.spawn_explosion(root_node, pos, 1.15, true)
