extends RigidBody3D

class_name Projectile

var is_explosive : bool = false
var direction : Vector3 = Vector3.FORWARD
var damage : float = 100.0
var time_before_vanish : float = 10.0
var bodies_list : Array = []
var shooter : Node = null
var _has_exploded : bool = false

@onready var mesh = %Mesh
@onready var hitbox : CollisionShape3D = %Hitbox

@export_group("Sound variables")
@onready var audio_manager : PackedScene = preload("../../Misc/AudioManager/audio_manager_scene.tscn")
@export var explosion_sound : AudioStream

@export_group("Particles variables")
@onready var explosion_particle_effect : PackedScene = preload("../../Misc/ParticlesEffects/ExplosionParticleEffect/explosion_particle_effect_scene.tscn")

func _ready() -> void:
	_set_layer_recursive(self, 1)
	if direction.length_squared() > 0.001:
		look_at(global_position + direction.normalized(), Vector3.UP)
	if is_explosive:
		_attach_rocket_trail()

func _set_layer_recursive(node: Node, layer_mask: int) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).layers = layer_mask
	for c in node.get_children():
		_set_layer_recursive(c, layer_mask)

static var _trail_pmat: ParticleProcessMaterial = null
static var _trail_mesh: SphereMesh = null
static var _blast_pmat: ParticleProcessMaterial = null
static var _blast_mesh: SphereMesh = null

func _attach_rocket_trail() -> void:
	var flame_light := OmniLight3D.new()
	flame_light.light_color = Color(1.0, 0.55, 0.16)
	flame_light.light_energy = 2.6
	flame_light.omni_range = 6.0
	flame_light.shadow_enabled = false
	flame_light.distance_fade_enabled = true
	flame_light.distance_fade_begin = 28.0
	flame_light.distance_fade_length = 12.0
	flame_light.position = Vector3(0.0, 0.0, 0.25)
	add_child(flame_light)

	if _trail_pmat == null:
		_trail_pmat = ParticleProcessMaterial.new()
		_trail_pmat.direction = Vector3(0.0, 0.1, 1.0)
		_trail_pmat.spread = 14.0
		_trail_pmat.initial_velocity_min = 2.5
		_trail_pmat.initial_velocity_max = 5.5
		_trail_pmat.gravity = Vector3(0.0, 0.8, 0.0)
		_trail_pmat.scale_min = 0.14
		_trail_pmat.scale_max = 0.42
		_trail_pmat.color = Color(1.0, 0.58, 0.22, 0.85)
	if _trail_mesh == null:
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(1.0, 0.65, 0.28, 0.78)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.48, 0.12)
		smat.emission_energy_multiplier = 2.2
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_trail_mesh = SphereMesh.new()
		_trail_mesh.radius = 0.16
		_trail_mesh.height = 0.32
		_trail_mesh.radial_segments = 8
		_trail_mesh.rings = 4
		_trail_mesh.material = smat

	var trail := GPUParticles3D.new()
	trail.name = "RocketExhaustTrail"
	trail.amount = 28
	trail.lifetime = 0.45
	trail.explosiveness = 0.0
	trail.visibility_aabb = AABB(Vector3(-8.0, -8.0, -8.0), Vector3(16.0, 16.0, 16.0))
	trail.position = Vector3(0.0, 0.0, 0.28)
	trail.process_material = _trail_pmat
	trail.draw_pass_1 = _trail_mesh
	add_child(trail)

func _physics_process(_delta : float) -> void:
	if linear_velocity.length_squared() > 1.0:
		look_at(global_position + linear_velocity.normalized(), Vector3.UP)

func _process(delta : float) -> void:
	if time_before_vanish > 0.0:
		time_before_vanish -= delta
	else:
		hit()

func _on_body_entered(body : Node3D) -> void:
	if body == self or body == get_parent() or body == shooter:
		return
	if shooter != null and shooter.is_ancestor_of(body):
		return
	if is_explosive:
		explode()
	else:
		apply_damage(body)
		hit()

func hit() -> void:
	if mesh:
		mesh.visible = false
	if hitbox:
		hitbox.set_deferred("disabled", true)
	if is_explosive:
		explode()

func apply_damage(body : Node3D) -> void:
	var target := _find_damage_target(body)
	if target == null:
		return
	var was_headshot: bool = false
	var hit_enemy: bool = false
	if target.has_method("take_damage"):
		if target.is_in_group("Enemies") or target.is_in_group("enemy"):
			hit_enemy = true
			var res = target.call("take_damage", maxi(1, roundi(damage)), direction, body.global_position + Vector3.UP * 0.7)
			if res is bool and res:
				was_headshot = true
		else:
			target.call("take_damage", maxi(1, roundi(damage)))
	elif target.has_method("projectile_hit"):
		hit_enemy = true
		var res = target.call("projectile_hit", damage, direction, body.global_position + Vector3.UP * 0.7)
		if res is bool and res:
			was_headshot = true

	if hit_enemy:
		var hud := get_tree().get_first_node_in_group("hud")
		if hud:
			if was_headshot and hud.has_method("show_headshot_feedback"):
				hud.show_headshot_feedback()
			elif hud.has_method("show_hit_feedback"):
				hud.show_hit_feedback()

func _find_damage_target(collider: Object) -> Node:
	var node := collider as Node
	while node != null:
		if node.is_in_group("Enemies") or node.is_in_group("enemy") or node.is_in_group("HitableObjects"):
			return node
		if node.has_method("take_damage") or node.has_method("projectile_hit"):
			return node
		node = node.get_parent()
	return null

func explode() -> void:
	if _has_exploded:
		return
	_has_exploded = true

	var blast_radius := 8.0
	for group_name in ["enemy", "player"]:
		for target in get_tree().get_nodes_in_group(group_name):
			if not target is Node3D or not is_instance_valid(target):
				continue
			if target == get_parent() or target.get("is_dead") == true:
				continue
			var distance: float = global_position.distance_to((target as Node3D).global_position)
			if target == shooter:
				if distance > 4.5:
					continue
				if target.has_method("take_damage"):
					var self_dmg := mini(35, roundi(damage * 0.20))
					target.call("take_damage", maxi(1, self_dmg), direction)
				continue
			if distance <= blast_radius and target.has_method("take_damage"):
				var falloff: float = maxf(0.25, 1.0 - distance / blast_radius)
				var blast_dir: Vector3 = ((target as Node3D).global_position - global_position).normalized()
				if blast_dir.length_squared() < 0.01:
					blast_dir = direction
				if target.is_in_group("enemy") or target.is_in_group("Enemies"):
					target.call("take_damage", maxi(1, roundi(damage * falloff)), blast_dir, (target as Node3D).global_position + Vector3.UP * 1.0, "RocketLauncher")
				else:
					target.call("take_damage", maxi(1, roundi(damage * falloff)), blast_dir)

	for b in get_tree().get_nodes_in_group("explosive_barrel"):
		if b is Node3D and is_instance_valid(b) and global_position.distance_to((b as Node3D).global_position) <= blast_radius and b.has_method("detonate"):
			var b_ref: WeakRef = weakref(b)
			get_tree().create_timer(0.08).timeout.connect(func():
				var tb: Variant = b_ref.get_ref()
				if tb and is_instance_valid(tb) and tb.has_method("detonate"):
					tb.detonate()
			)

	var exp_snd := SfxBank.pick("explosion")
	if exp_snd == null:
		exp_snd = explosion_sound
	sound_management(exp_snd)
	_spawn_blast_flash_and_sparks()

	if explosion_particle_effect:
		var particles_ins : ExplosionParticleEffect = explosion_particle_effect.instantiate()
		particles_ins.particle_to_emit = "Explosion"
		particles_ins.global_transform = global_transform
		get_tree().get_root().add_child.call_deferred(particles_ins)

	queue_free()

func _spawn_blast_flash_and_sparks() -> void:
	var root := get_tree().get_root()
	if not root:
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.62, 0.20)
	flash.light_energy = 7.5
	flash.omni_range = 14.0
	flash.shadow_enabled = false
	flash.global_position = global_position + Vector3(0.0, 0.4, 0.0)
	root.add_child(flash)
	var tw := root.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.25)
	tw.tween_callback(func(): if is_instance_valid(flash): flash.queue_free())

	if _blast_pmat == null:
		_blast_pmat = ParticleProcessMaterial.new()
		_blast_pmat.direction = Vector3(0.0, 1.0, 0.0)
		_blast_pmat.spread = 180.0
		_blast_pmat.initial_velocity_min = 6.0
		_blast_pmat.initial_velocity_max = 16.0
		_blast_pmat.gravity = Vector3(0.0, -14.0, 0.0)
		_blast_pmat.scale_min = 0.06
		_blast_pmat.scale_max = 0.16
	if _blast_mesh == null:
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(1.0, 0.72, 0.24)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.52, 0.12)
		smat.emission_energy_multiplier = 3.5
		_blast_mesh = SphereMesh.new()
		_blast_mesh.radius = 0.08
		_blast_mesh.height = 0.16
		_blast_mesh.material = smat

	var sparks := GPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.amount = 36
	sparks.lifetime = 0.65
	sparks.visibility_aabb = AABB(Vector3(-10.0, -10.0, -10.0), Vector3(20.0, 20.0, 20.0))
	sparks.global_position = global_position
	sparks.process_material = _blast_pmat
	sparks.draw_pass_1 = _blast_mesh
	root.add_child(sparks)
	sparks.emitting = true
	var t := root.get_tree().create_timer(0.85)
	t.timeout.connect(func(): if is_instance_valid(sparks): sparks.queue_free())

func sound_management(sound : AudioStream) -> void:
	if sound != null:
		var audio_ins : AudioStreamPlayer3D = audio_manager.instantiate()
		audio_ins.global_transform = global_transform
		get_tree().get_root().add_child(audio_ins)
		audio_ins.bus = &"Sfx" if AudioServer.get_bus_index("Sfx") != -1 else &"Master"
		audio_ins.volume_db = 5.0
		audio_ins.pitch_scale = randf_range(0.90, 1.06)
		audio_ins.stream = sound
		audio_ins.play()
