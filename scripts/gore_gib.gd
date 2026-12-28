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


static func spawn_severed_limb(
	parent: Node,
	origin: Vector3,
	impact_dir: Vector3,
	limb_zone: String,
	is_cyber: bool = false,
	glow_color: Color = Color(1.0, 0.1, 0.05)
) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	_ensure_materials()
	_prune_active()

	var gib_script := load("res://scripts/gore_gib.gd") as GDScript
	var limb: Node3D = gib_script.new()
	limb.name = "SeveredLimb_" + limb_zone

	var mat_primary: StandardMaterial3D = _mat_cyber_metal if is_cyber else _mat_flesh
	if limb_zone == "head":
		# Разбитый череп/шлем с торчащим позвонком и тлеющим глазом
		var skull := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.115
		sm.height = 0.24
		skull.mesh = sm
		skull.material_override = _mat_cyber_metal if is_cyber else _mat_bone
		limb.add_child(skull)

		var jaw_flesh := MeshInstance3D.new()
		var jm := CylinderMesh.new()
		jm.top_radius = 0.065
		jm.bottom_radius = 0.045
		jm.height = 0.09
		jaw_flesh.mesh = jm
		jaw_flesh.position = Vector3(0.0, -0.11, 0.0)
		jaw_flesh.material_override = _mat_flesh
		limb.add_child(jaw_flesh)

		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.022
		em.height = 0.044
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = glow_color
		eye_mat.emission_enabled = true
		eye_mat.emission = glow_color
		eye_mat.emission_energy_multiplier = 1.8
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(0.04, 0.02, -0.095)
		limb.add_child(eye)
		limb.gib_radius = 0.13
	elif limb_zone == "arm_l" or limb_zone == "arm_r":
		var upper := MeshInstance3D.new()
		var um := CylinderMesh.new()
		um.top_radius = 0.055
		um.bottom_radius = 0.046
		um.height = 0.34
		upper.mesh = um
		upper.material_override = mat_primary
		limb.add_child(upper)

		var stump_cap := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.026
		bm.bottom_radius = 0.032
		bm.height = 0.09
		stump_cap.mesh = bm
		stump_cap.position = Vector3(0.0, 0.18, 0.0)
		stump_cap.material_override = _mat_cyber_rust if is_cyber else _mat_bone
		limb.add_child(stump_cap)

		var fist := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.08, 0.12, 0.07)
		fist.mesh = fm
		fist.position = Vector3(0.0, -0.20, 0.0)
		fist.material_override = _mat_cyber_rust if is_cyber else _mat_flesh
		limb.add_child(fist)
		limb.gib_radius = 0.10
	else:
		# Нога (бедро/голень + сапог или кибер-опора)
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.072
		lm.bottom_radius = 0.055
		lm.height = 0.48
		leg.mesh = lm
		leg.material_override = mat_primary
		limb.add_child(leg)

		var bone_end := MeshInstance3D.new()
		var bm2 := CylinderMesh.new()
		bm2.top_radius = 0.032
		bm2.bottom_radius = 0.042
		bm2.height = 0.10
		bone_end.mesh = bm2
		bone_end.position = Vector3(0.0, 0.25, 0.0)
		bone_end.material_override = _mat_cyber_rust if is_cyber else _mat_bone
		limb.add_child(bone_end)

		var boot := MeshInstance3D.new()
		var btm := BoxMesh.new()
		btm.size = Vector3(0.11, 0.11, 0.22)
		boot.mesh = btm
		boot.position = Vector3(0.0, -0.26, -0.05)
		boot.material_override = _mat_cyber_metal
		limb.add_child(boot)
		limb.gib_radius = 0.11

	# Короткий кровавый след GPUParticles3D в полёте
	var trail := GPUParticles3D.new()
	trail.name = "LimbBloodTrail"
	trail.amount = 14
	trail.lifetime = 0.45
	trail.one_shot = true
	trail.explosiveness = 0.15
	trail.local_coords = false
	trail.visibility_aabb = AABB(Vector3(-4.0, -4.0, -4.0), Vector3(8.0, 8.0, 8.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 40.0
	pmat.initial_velocity_min = 0.8
	pmat.initial_velocity_max = 2.4
	pmat.gravity = Vector3(0.0, -12.0, 0.0)
	pmat.scale_min = 0.6
	pmat.scale_max = 1.4
	trail.process_material = pmat
	var drop := SphereMesh.new()
	drop.radius = 0.025
	drop.height = 0.05
	drop.material = _mat_flesh
	trail.draw_pass_1 = drop
	limb.add_child(trail)

	var base_dir := impact_dir.normalized() if impact_dir.length_squared() > 0.01 else Vector3.UP
	var launch_dir := (base_dir * 0.55 + Vector3(randf_range(-0.65, 0.65), randf_range(0.45, 1.05), randf_range(-0.65, 0.65))).normalized()
	limb.vel = launch_dir * randf_range(4.8, 8.8)
	limb.ang_vel = Vector3(randf_range(-11.0, 11.0), randf_range(-11.0, 11.0), randf_range(-11.0, 11.0))
	limb.max_life = 13.5

	parent.add_child(limb)
	limb.global_position = origin
	trail.emitting = true
	_active_gibs.append(limb)
