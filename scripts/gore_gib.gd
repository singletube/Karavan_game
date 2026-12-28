extends Node3D
class_name GoreGib

## Физический 3D-ошмёток плоти, кости или кибер-брони в стиле DOOM 2016.
## Летит по параболе, отскакивает от песка, оставляет брызги крови и через ~11 с уходит в песок.

const MAX_ACTIVE_GIBS: int = 70
static var _active_gibs: Array[Node3D] = []

static var _mat_flesh: StandardMaterial3D = null
static var _mat_bone: StandardMaterial3D = null
static var _mat_cyber_metal: StandardMaterial3D = null
static var _mat_cyber_rust: StandardMaterial3D = null

var vel: Vector3 = Vector3.ZERO
var ang_vel: Vector3 = Vector3.ZERO
var age: float = 0.0
var max_life: float = 11.0
var bounced_once: bool = false
var settled: bool = false
var gib_radius: float = 0.09

static func _ensure_materials() -> void:
	if _mat_flesh != null:
		return

	_mat_flesh = StandardMaterial3D.new()
	_mat_flesh.albedo_color = Color(0.42, 0.018, 0.024)
	_mat_flesh.roughness = 0.14
	_mat_flesh.metallic = 0.08

	_mat_bone = StandardMaterial3D.new()
	_mat_bone.albedo_color = Color(0.66, 0.58, 0.48)
	_mat_bone.roughness = 0.72
	var tex_bone := PropModels3D._load_tex("skull_bone.png")
	if tex_bone:
		_mat_bone.albedo_texture = tex_bone
		_mat_bone.uv1_triplanar = true

	_mat_cyber_metal = StandardMaterial3D.new()
	_mat_cyber_metal.albedo_color = Color(0.28, 0.30, 0.34)
	_mat_cyber_metal.metallic = 0.88
	_mat_cyber_metal.roughness = 0.38
	var tex_metal := PropModels3D._load_tex("blued_metal.png")
	if tex_metal:
		_mat_cyber_metal.albedo_texture = tex_metal
		_mat_cyber_metal.uv1_triplanar = true

	_mat_cyber_rust = StandardMaterial3D.new()
	_mat_cyber_rust.albedo_color = Color(0.45, 0.28, 0.20)
	_mat_cyber_rust.metallic = 0.68
	_mat_cyber_rust.roughness = 0.64
	var tex_rust := PropModels3D._load_tex("corrugated_rust.png")
	if tex_rust:
		_mat_cyber_rust.albedo_texture = tex_rust
		_mat_cyber_rust.uv1_triplanar = true

static func _prune_active() -> void:
	var i := _active_gibs.size() - 1
	while i >= 0:
		if not is_instance_valid(_active_gibs[i]):
			_active_gibs.remove_at(i)
		i -= 1
	while _active_gibs.size() >= MAX_ACTIVE_GIBS:
		var oldest := _active_gibs[0]
		_active_gibs.remove_at(0)
		if is_instance_valid(oldest):
			oldest.queue_free()

static func spawn_burst(parent: Node, origin: Vector3, impact_dir: Vector3, count: int = 6, is_headshot: bool = false, is_explosive: bool = false) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	_ensure_materials()

	var gib_script := load("res://scripts/gore_gib.gd") as GDScript
	var base_dir := impact_dir.normalized() if impact_dir.length_squared() > 0.01 else Vector3.UP
	var spawn_count: int = clampi(count, 1, 16)
	for i in range(spawn_count):
		_prune_active()
		var gib: Node3D = gib_script.new()
		var kind: int = 0
		if is_headshot:
			kind = 1 if (i % 3 != 0) else 0 # Кость + плоть
		else:
			kind = i % 3 # Плоть / кость / кибер-обломок

		var mi := MeshInstance3D.new()
		if kind == 0:
			var sm := SphereMesh.new()
			var r := randf_range(0.055, 0.115)
			sm.radius = r
			sm.height = r * randf_range(1.6, 2.3)
			mi.mesh = sm
			mi.material_override = _mat_flesh
			gib.gib_radius = r
		elif kind == 1:
			var bm := BoxMesh.new()
			var s := randf_range(0.07, 0.14)
			bm.size = Vector3(s * 1.4, s * 0.7, s)
			mi.mesh = bm
			mi.material_override = _mat_bone
			gib.gib_radius = s * 0.6
		else:
			var cm := BoxMesh.new()
			var s2 := randf_range(0.08, 0.16)
			cm.size = Vector3(s2 * 1.6, s2 * 0.45, s2 * 1.1)
			mi.mesh = cm
			mi.material_override = _mat_cyber_metal if (i % 2 == 0) else _mat_cyber_rust
			gib.gib_radius = s2 * 0.6

		gib.add_child(mi)
		gib.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)

		var spread_dir := (base_dir * 0.45 + Vector3(randf_range(-1.0, 1.0), randf_range(0.25, 1.25), randf_range(-1.0, 1.0))).normalized()
		var spd: float = randf_range(5.5, 12.5) if is_explosive else randf_range(3.2, 8.5)
		gib.vel = spread_dir * spd
		gib.ang_vel = Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		gib.max_life = randf_range(9.5, 13.0)

		parent.add_child(gib)
		gib.global_position = origin + Vector3(randf_range(-0.18, 0.18), randf_range(-0.1, 0.2), randf_range(-0.18, 0.18))
		_active_gibs.append(gib)

func _physics_process(delta: float) -> void:
	age += delta
	if age >= max_life:
		queue_free()
		return

	if not settled:
		vel.y -= 18.5 * delta
		global_position += vel * delta
		rotation += ang_vel * delta

		var ground_y := DesertGenerator.get_height(global_position.x, global_position.z) + gib_radius
		if global_position.y <= ground_y:
			global_position.y = ground_y
			if not bounced_once:
				bounced_once = true
				if is_inside_tree():
					var s_fx := get_node_or_null("/root/SandEffects")
					if s_fx and s_fx.has_method("add_blood_splatter"):
						s_fx.add_blood_splatter(global_position, Vector3.ZERO, randf_range(0.45, 0.85))
			if absf(vel.y) > 1.8:
				vel.y = absf(vel.y) * 0.32
				vel.x *= 0.52
				vel.z *= 0.52
				ang_vel *= 0.45
			else:
				vel = Vector3.ZERO
				ang_vel = Vector3.ZERO
				settled = true
	else:
		# Плавное погружение в песок в последние 1.8 секунды
		if age > max_life - 1.8:
			global_position.y -= delta * 0.22
