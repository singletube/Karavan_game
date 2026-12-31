extends Node

class_name RoadEvents3D

const OutpostCamp3DClass = preload("res://scripts/outpost_camp_3d.gd")
const CampNPC3DClass = preload("res://scripts/camp_npc_3d.gd")
const PropModels3D = preload("res://scripts/prop_models_3d.gd")
static var _road_barricade_scene: PackedScene = null

# Фабрика дорожных событий: баррикады с взрывоопасными бочками, заброшенные заправки и оазисы

# --- Материалы ---
static var mat_barrel_red   : StandardMaterial3D
static var mat_barrel_stripe: StandardMaterial3D
static var mat_concrete     : StandardMaterial3D
static var mat_beam_wood    : StandardMaterial3D
static var mat_metal_rusty  : StandardMaterial3D
static var mat_crate_supply : StandardMaterial3D
static var mat_water_oasis  : StandardMaterial3D
static var mat_palm_trunk   : StandardMaterial3D
static var mat_palm_frond   : StandardMaterial3D

# Новые материалы для развалин и построек
static var mat_sandstone    : StandardMaterial3D
static var mat_sandstone_dark: StandardMaterial3D
static var mat_bunker_wall  : StandardMaterial3D
static var mat_military_green: StandardMaterial3D
static var mat_plane_metal  : StandardMaterial3D
static var mat_burnt_metal  : StandardMaterial3D
static var mat_adobe_clay   : StandardMaterial3D
static var mat_clay_dark    : StandardMaterial3D
static var mat_sandbag      : StandardMaterial3D
static var mat_glass_broken : StandardMaterial3D
static var mat_carpet       : StandardMaterial3D
static var mat_neon_sign    : StandardMaterial3D
static var mat_emergency_red: StandardMaterial3D
static var mat_steel_beam   : StandardMaterial3D
static var mat_cardboard    : StandardMaterial3D
static var mat_blue_plastic : StandardMaterial3D
static var mat_white_enamel : StandardMaterial3D
static var mat_gold_treasure: StandardMaterial3D
static var mat_green_screen : StandardMaterial3D
static var mat_paper        : StandardMaterial3D
static var mat_cushion      : StandardMaterial3D

static func _load_tex(filename: String) -> Texture2D:
	return PropModels3D._load_tex(filename)

static func _ensure_materials() -> void:
	if mat_barrel_red != null:
		return

	# Загрузка фотореалистичных PBR текстур
	var tex_bunker := _load_tex("bunker_concrete.png")
	var tex_temple := _load_tex("ancient_temple_stone.png")
	var tex_plane := _load_tex("plane_rivets.png")
	var tex_adobe := _load_tex("adobe_brick.png")
	var tex_wood := _load_tex("walnut_wood.png")
	var tex_burlap := _load_tex("sandbag_burlap.png")
	var tex_rust := _load_tex("corrugated_rust.png")
	var tex_metal := _load_tex("blued_metal.png")
	var tex_hazard := _load_tex("barrel_hazard.png")
	var tex_red_barrel := _load_tex("barrel_red.png")
	var tex_palm_trunk := _load_tex("palm_bark.png")
	var tex_palm_frond := _load_tex("palm_leaf.png")

	mat_barrel_red = StandardMaterial3D.new()
	mat_barrel_red.albedo_color = Color(0.54, 0.15, 0.11)
	mat_barrel_red.metallic = 0.45
	mat_barrel_red.roughness = 0.62
	if tex_red_barrel:
		mat_barrel_red.albedo_texture = tex_red_barrel

	mat_barrel_stripe = StandardMaterial3D.new()
	mat_barrel_stripe.albedo_color = Color(0.64, 0.50, 0.16)
	mat_barrel_stripe.roughness = 0.65
	if tex_hazard:
		mat_barrel_stripe.albedo_texture = tex_hazard

	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.65, 0.64, 0.60)
	mat_concrete.roughness = 0.92
	if tex_bunker:
		mat_concrete.albedo_texture = tex_bunker
		mat_concrete.uv1_scale = Vector3(0.3, 0.3, 0.3)
		mat_concrete.uv1_triplanar = true

	mat_beam_wood = StandardMaterial3D.new()
	mat_beam_wood.albedo_color = Color(0.45, 0.32, 0.22)
	mat_beam_wood.roughness = 0.88
	if tex_wood:
		mat_beam_wood.albedo_texture = tex_wood
		mat_beam_wood.uv1_scale = Vector3(1.0, 2.5, 1.0)

	mat_metal_rusty = StandardMaterial3D.new()
	mat_metal_rusty.albedo_color = Color(0.55, 0.38, 0.28)
	mat_metal_rusty.metallic = 0.55
	mat_metal_rusty.roughness = 0.75
	if tex_rust:
		mat_metal_rusty.albedo_texture = tex_rust
		mat_metal_rusty.uv1_scale = Vector3(1.5, 1.5, 1.5)

	mat_crate_supply = StandardMaterial3D.new()
	mat_crate_supply.albedo_color = Color(0.28, 0.38, 0.22)
	mat_crate_supply.metallic = 0.3
	mat_crate_supply.roughness = 0.55

	mat_water_oasis = StandardMaterial3D.new()
	mat_water_oasis.albedo_color = Color(0.10, 0.52, 0.62, 0.85)
	mat_water_oasis.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_water_oasis.roughness = 0.08
	mat_water_oasis.metallic = 0.1

	mat_palm_trunk = StandardMaterial3D.new()
	mat_palm_trunk.albedo_color = Color(0.45, 0.35, 0.25)
	mat_palm_trunk.roughness = 0.92
	if tex_palm_trunk:
		mat_palm_trunk.albedo_texture = tex_palm_trunk
		mat_palm_trunk.uv1_scale = Vector3(1.0, 3.0, 1.0)

	mat_palm_frond = StandardMaterial3D.new()
	mat_palm_frond.albedo_color = Color(0.28, 0.62, 0.20)
	mat_palm_frond.roughness = 0.65
	if tex_palm_frond:
		mat_palm_frond.albedo_texture = tex_palm_frond

	# Песчаник для древних руин
	mat_sandstone = StandardMaterial3D.new()
	mat_sandstone.albedo_color = Color(0.62, 0.54, 0.42)
	mat_sandstone.roughness = 0.92
	if tex_temple:
		mat_sandstone.albedo_texture = tex_temple
		mat_sandstone.uv1_scale = Vector3(0.25, 0.25, 0.25)
		mat_sandstone.uv1_triplanar = true

	mat_sandstone_dark = StandardMaterial3D.new()
	mat_sandstone_dark.albedo_color = Color(0.46, 0.38, 0.28)
	mat_sandstone_dark.roughness = 0.94
	if tex_temple:
		mat_sandstone_dark.albedo_texture = tex_temple
		mat_sandstone_dark.uv1_scale = Vector3(0.22, 0.22, 0.22)
		mat_sandstone_dark.uv1_triplanar = true

	# Броня и фортификационный бетон военного бункера
	mat_bunker_wall = StandardMaterial3D.new()
	mat_bunker_wall.albedo_color = Color(0.62, 0.64, 0.60)
	mat_bunker_wall.roughness = 0.88
	if tex_bunker:
		mat_bunker_wall.albedo_texture = tex_bunker
		mat_bunker_wall.uv1_scale = Vector3(0.26, 0.26, 0.26)
		mat_bunker_wall.uv1_triplanar = true

	mat_military_green = StandardMaterial3D.new()
	mat_military_green.albedo_color = Color(0.24, 0.30, 0.18)
	mat_military_green.metallic = 0.35
	mat_military_green.roughness = 0.70

	mat_sandbag = StandardMaterial3D.new()
	mat_sandbag.albedo_color = Color(0.68, 0.58, 0.42)
	mat_sandbag.roughness = 0.95
	if tex_burlap:
		mat_sandbag.albedo_texture = tex_burlap
		mat_sandbag.uv1_scale = Vector3(2.0, 2.0, 2.0)

	# Металл разбитого самолета
	mat_plane_metal = StandardMaterial3D.new()
	mat_plane_metal.albedo_color = Color(0.78, 0.80, 0.82)
	mat_plane_metal.metallic = 0.75
	mat_plane_metal.roughness = 0.40
	if tex_plane:
		mat_plane_metal.albedo_texture = tex_plane
		mat_plane_metal.uv1_scale = Vector3(0.38, 0.38, 0.38)
		mat_plane_metal.uv1_triplanar = true

	mat_burnt_metal = StandardMaterial3D.new()
	mat_burnt_metal.albedo_color = Color(0.18, 0.16, 0.15)
	mat_burnt_metal.roughness = 0.92

	# Саманный глиняный кирпич для развалин пустынных хижин
	mat_adobe_clay = StandardMaterial3D.new()
	mat_adobe_clay.albedo_color = Color(0.75, 0.54, 0.36)
	mat_adobe_clay.roughness = 0.95
	if tex_adobe:
		mat_adobe_clay.albedo_texture = tex_adobe
		mat_adobe_clay.uv1_scale = Vector3(0.35, 0.35, 0.35)
		mat_adobe_clay.uv1_triplanar = true

	mat_clay_dark = StandardMaterial3D.new()
	mat_clay_dark.albedo_color = Color(0.58, 0.40, 0.26)
	mat_clay_dark.roughness = 0.95
	if tex_adobe:
		mat_clay_dark.albedo_texture = tex_adobe
		mat_clay_dark.uv1_scale = Vector3(0.30, 0.30, 0.30)
		mat_clay_dark.uv1_triplanar = true

	# Осколки стекла витрин
	mat_glass_broken = StandardMaterial3D.new()
	mat_glass_broken.albedo_color = Color(0.65, 0.82, 0.88, 0.45)
	mat_glass_broken.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass_broken.roughness = 0.15

	# Ткань шатра и ковры
	mat_carpet = StandardMaterial3D.new()
	mat_carpet.albedo_color = Color(0.68, 0.22, 0.16)
	mat_carpet.roughness = 0.95

	# Светящийся неон вывесок и светодиодов
	mat_neon_sign = StandardMaterial3D.new()
	mat_neon_sign.albedo_color = Color(1.0, 0.80, 0.25)
	mat_neon_sign.emission_enabled = true
	mat_neon_sign.emission = Color(1.0, 0.75, 0.20)
	mat_neon_sign.emission_energy_multiplier = 2.5

	# Аварийный красный маяк
	mat_emergency_red = StandardMaterial3D.new()
	mat_emergency_red.albedo_color = Color(0.95, 0.15, 0.10)
	mat_emergency_red.emission_enabled = true
	mat_emergency_red.emission = Color(0.95, 0.15, 0.10)
	mat_emergency_red.emission_energy_multiplier = 3.0

	# Темные конструкционные балки и стеллажи
	mat_steel_beam = StandardMaterial3D.new()
	mat_steel_beam.albedo_color = Color(0.30, 0.32, 0.35)
	mat_steel_beam.metallic = 0.75
	mat_steel_beam.roughness = 0.45
	if tex_metal:
		mat_steel_beam.albedo_texture = tex_metal
	mat_steel_beam.roughness = 0.45

	# Картон коробок и упаковок
	mat_cardboard = StandardMaterial3D.new()
	mat_cardboard.albedo_color = Color(0.64, 0.50, 0.34)
	mat_cardboard.roughness = 0.92

	# Синий пластик автоматов напитков и тентов
	mat_blue_plastic = StandardMaterial3D.new()
	mat_blue_plastic.albedo_color = Color(0.18, 0.42, 0.72)
	mat_blue_plastic.roughness = 0.50

	# Белая эмаль морозильника и бытовой техники
	mat_white_enamel = StandardMaterial3D.new()
	mat_white_enamel.albedo_color = Color(0.85, 0.85, 0.82)
	mat_white_enamel.roughness = 0.35

	# Золотые реликвии и чаши
	mat_gold_treasure = StandardMaterial3D.new()
	mat_gold_treasure.albedo_color = Color(0.95, 0.78, 0.22)
	mat_gold_treasure.metallic = 0.92
	mat_gold_treasure.roughness = 0.25

	# Зеленый светящийся радарный экран
	mat_green_screen = StandardMaterial3D.new()
	mat_green_screen.albedo_color = Color(0.12, 0.95, 0.35)
	mat_green_screen.emission_enabled = true
	mat_green_screen.emission = Color(0.10, 0.95, 0.30)
	mat_green_screen.emission_energy_multiplier = 2.8

	# Бумага документов, карт и записок
	mat_paper = StandardMaterial3D.new()
	mat_paper.albedo_color = Color(0.90, 0.88, 0.80)
	mat_paper.roughness = 0.90

	# Подушки и тюфяки
	mat_cushion = StandardMaterial3D.new()
	mat_cushion.albedo_color = Color(0.32, 0.55, 0.62)
	mat_cushion.roughness = 0.85

static func trigger_barrel_blast(tree: SceneTree, origin: Vector3, blast_radius: float = 9.5, source_node: Node = null) -> void:
	if tree == null:
		return
	var host: Node = tree.current_scene if tree.current_scene else tree.root
	if host == null:
		return

	# 1. Звук мощного взрыва бочек
	SfxBank.play_3d(tree, "explosion", origin, 5.0, 0.85, 1.05, 85.0, 14.0)

	# 2. Кратер и GPU-эффекты (огонь, дым, искры, вспышка без теней)
	var s_fx := host.get_node_or_null("/root/SandEffects")
	if s_fx and s_fx.has_method("add_explosion_crater"):
		s_fx.add_explosion_crater(origin)
	var puff_tex: Texture2D = s_fx.get("tex_sand_puff") if s_fx else null

	var fire := GPUParticles3D.new()
	fire.emitting = false
	fire.one_shot = true
	fire.explosiveness = 0.96
	fire.amount = 48
	fire.lifetime = 0.85
	fire.visibility_aabb = AABB(Vector3(-6.0, -3.0, -6.0), Vector3(12.0, 12.0, 12.0))
	var f_pmat := ParticleProcessMaterial.new()
	f_pmat.direction = Vector3.UP
	f_pmat.spread = 88.0
	f_pmat.initial_velocity_min = 7.0
	f_pmat.initial_velocity_max = 16.5
	f_pmat.gravity = Vector3(0.0, -10.0, 0.0)
	fire.process_material = f_pmat
	var f_mat := StandardMaterial3D.new()
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.albedo_color = Color(1.0, 0.52, 0.14)
	f_mat.emission_enabled = true
	f_mat.emission = Color(1.0, 0.38, 0.06)
	f_mat.emission_energy_multiplier = 4.5
	var f_sph := SphereMesh.new()
	f_sph.radius = 0.18
	f_sph.height = 0.36
	f_sph.material = f_mat
	fire.draw_pass_1 = f_sph
	host.add_child(fire)
	fire.global_position = origin + Vector3(0.0, 0.8, 0.0)
	fire.restart()
	fire.emitting = true
	tree.create_timer(1.1).timeout.connect(func(): if is_instance_valid(fire): fire.queue_free())

	var sparks := GPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.98
	sparks.amount = 34
	sparks.lifetime = 0.70
	sparks.visibility_aabb = AABB(Vector3(-7.0, -3.0, -7.0), Vector3(14.0, 14.0, 14.0))
	var sp_pmat := ParticleProcessMaterial.new()
	sp_pmat.direction = Vector3.UP
	sp_pmat.spread = 110.0
	sp_pmat.initial_velocity_min = 9.0
	sp_pmat.initial_velocity_max = 20.0
	sp_pmat.gravity = Vector3(0.0, -14.0, 0.0)
	sparks.process_material = sp_pmat
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.albedo_color = Color(1.0, 0.78, 0.28)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(1.0, 0.60, 0.15)
	sp_mat.emission_energy_multiplier = 4.2
	var sp_box := BoxMesh.new()
	sp_box.size = Vector3(0.05, 0.05, 0.18)
	sp_box.material = sp_mat
	sparks.draw_pass_1 = sp_box
	host.add_child(sparks)
	sparks.global_position = origin + Vector3(0.0, 0.8, 0.0)
	sparks.restart()
	sparks.emitting = true
	tree.create_timer(0.9).timeout.connect(func(): if is_instance_valid(sparks): sparks.queue_free())

	if puff_tex:
		var sm := GPUParticles3D.new()
		sm.emitting = false
		sm.one_shot = true
		sm.explosiveness = 0.90
		sm.amount = 20
		sm.lifetime = 1.9
		sm.visibility_aabb = AABB(Vector3(-7.0, -3.0, -7.0), Vector3(14.0, 14.0, 14.0))
		var sm_pmat := ParticleProcessMaterial.new()
		sm_pmat.direction = Vector3.UP
		sm_pmat.spread = 52.0
		sm_pmat.initial_velocity_min = 2.2
		sm_pmat.initial_velocity_max = 5.8
		sm_pmat.gravity = Vector3(0.0, 1.5, 0.0)
		sm_pmat.scale_min = 1.5
		sm_pmat.scale_max = 3.4
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0.09, 0.08, 0.07, 0.86), Color(0.14, 0.13, 0.12, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		var ramp := GradientTexture1D.new()
		ramp.gradient = grad
		sm_pmat.color_ramp = ramp
		sm.process_material = sm_pmat
		var sm_mat := StandardMaterial3D.new()
		sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm_mat.vertex_color_use_as_albedo = true
		sm_mat.albedo_texture = puff_tex
		sm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm_mat.billboard_keep_scale = true
		var qm := QuadMesh.new()
		qm.size = Vector2(1.6, 1.6)
		qm.material = sm_mat
		sm.draw_pass_1 = qm
		host.add_child(sm)
		sm.global_position = origin + Vector3(0.0, 0.9, 0.0)
		sm.restart()
		sm.emitting = true
		tree.create_timer(2.2).timeout.connect(func(): if is_instance_valid(sm): sm.queue_free())

	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.56, 0.16)
	flash.light_energy = 11.0
	flash.omni_range = 18.0
	flash.shadow_enabled = false
	host.add_child(flash)
	flash.global_position = origin + Vector3(0.0, 1.1, 0.0)
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.28)
	tw.tween_callback(func(): if is_instance_valid(flash): flash.queue_free())

	# 3. Урон и пробуждение врагов
	var seen_enemies: Dictionary = {}
	var enemy_list: Array = []
	for grp in ["enemy", "Enemies"]:
		for e in tree.get_nodes_in_group(grp):
			if is_instance_valid(e) and e is Node3D and not seen_enemies.has(e.get_instance_id()):
				seen_enemies[e.get_instance_id()] = true
				enemy_list.append(e)

	for e in enemy_list:
		var en := e as Node3D
		var dist: float = origin.distance_to(en.global_position)
		if dist <= 55.0 and e.has_method("alert_to_sound"):
			e.alert_to_sound(origin, 55.0)
		if dist <= 48.0 and e.get("is_dormant") == true and e.has_method("wake_up"):
			e.wake_up(true)
		if dist <= blast_radius and e.has_method("take_damage"):
			var falloff: float = clampf(1.0 - (dist / blast_radius) * 0.72, 0.25, 1.0)
			var dmg: int = maxi(15, roundi(185.0 * falloff))
			var dir: Vector3 = (en.global_position - origin)
			dir.y = 0.0
			dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
			e.take_damage(dmg, dir, en.global_position + Vector3(0.0, 0.85, 0.0), "Explosion")
			if e is CharacterBody3D and not (e.get("is_dead") == true):
				(e as CharacterBody3D).velocity += dir * 12.0 + Vector3.UP * 5.0

	# 4. Урон и тряска игрокам в радиусе взрыва
	for p in tree.get_nodes_in_group("player"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("is_dead") == true:
			continue
		var p_node := p as Node3D
		var pd: float = origin.distance_to(p_node.global_position)
		if pd <= 28.0 and p.has_method("add_camera_shake"):
			p.add_camera_shake(clampf(1.0 - pd / 28.0, 0.15, 1.0) * 0.65, 0.45)
		if pd <= blast_radius and p.has_method("take_damage"):
			var falloff: float = clampf(1.0 - (pd / blast_radius) * 0.80, 0.18, 1.0)
			var p_dmg: int = maxi(8, roundi(75.0 * falloff))
			var p_dir: Vector3 = (p_node.global_position - origin)
			p_dir.y = 0.0
			p_dir = p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector3.FORWARD
			p.take_damage(p_dmg, p_dir, origin, "Explosion")
			if p is CharacterBody3D:
				(p as CharacterBody3D).velocity += p_dir * (8.5 * falloff) + Vector3.UP * 3.5

	# 5. Урон каравану, если он оказался рядом со взрывом бочек
	var is_auth: bool = (not tree.get_multiplayer().has_multiplayer_peer()) or tree.get_multiplayer().is_server()
	if is_auth:
		var caravan_radius: float = blast_radius + 1.5
		for c in tree.get_nodes_in_group("caravan"):
			if not (c is Node3D) or not is_instance_valid(c) or c.get("is_destroyed") == true:
				continue
			var c_node := c as Node3D
			var cd: float = origin.distance_to(c_node.global_position)
			if cd <= caravan_radius and c.has_method("take_damage"):
				var falloff: float = clampf(1.0 - (cd / caravan_radius) * 0.75, 0.22, 1.0)
				var c_dmg: int = maxi(35, roundi(220.0 * falloff))
				var c_dir: Vector3 = (c_node.global_position - origin)
				c_dir.y = 0.0
				c_dir = c_dir.normalized() if c_dir.length_squared() > 0.001 else Vector3.FORWARD
				c.take_damage(c_dmg, c_dir, origin, "Explosion")
				for p in tree.get_nodes_in_group("player"):
					if is_instance_valid(p) and p.has_method("notify_hud"):
						p.notify_hud("⚠️ КАРАВАН ЗАДЕТ ВЗРЫВОМ БОЧЕК! (-%d HP)" % c_dmg, Color(1.0, 0.30, 0.18))

	# 6. Цепная детонация соседних взрывоопасных бочек
	var chain_radius: float = blast_radius * 0.85
	for b in tree.get_nodes_in_group("explosive_barrel"):
		if not is_instance_valid(b) or b == source_node or not (b is Node3D):
			continue
		if origin.distance_to((b as Node3D).global_position) <= chain_radius and b.has_method("detonate"):
			var b_ref: WeakRef = weakref(b)
			tree.create_timer(randf_range(0.10, 0.22)).timeout.connect(func():
				var target_b: Variant = b_ref.get_ref()
				if target_b and is_instance_valid(target_b) and target_b.has_method("detonate"):
					target_b.detonate()
			)

static func make_barrel_explosive(drum: Node3D, hp: int = 25) -> void:
	if drum == null or not is_instance_valid(drum):
		return
	drum.add_to_group("explosive_barrel")
	var body := StaticBody3D.new()
	body.name = "BarrelCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.34
	cyl.height = 0.92
	col.shape = cyl
	col.position = Vector3(0.0, 0.46, 0.0)
	body.add_child(col)
	drum.add_child(body)

	var b_script := GDScript.new()
	b_script.source_code = """
extends Node3D

var health: int = %d
var is_detonated: bool = false

func hitscan_hit(damage: float, hit_dir: Vector3 = Vector3.ZERO, hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(maxi(1, roundi(damage)), hit_dir, hit_pos)

func projectile_hit(damage: float, hit_dir: Vector3 = Vector3.ZERO, hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(maxi(1, roundi(damage)), hit_dir, hit_pos)

func take_damage(amt: int, _hit_dir: Vector3 = Vector3.ZERO, hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	if is_detonated:
		return
	health -= amt
	if health > 0 and is_inside_tree():
		var fx_pos := hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0.0, 0.5, 0.0)
		SfxBank.play_3d(get_tree(), "hit_metal", fx_pos, -4.0, 0.92, 1.15, 28.0)
	if health <= 0:
		detonate()

func detonate() -> void:
	if is_detonated:
		return
	is_detonated = true
	if is_inside_tree():
		RoadEvents3D.trigger_barrel_blast(get_tree(), global_position, 8.5, self)
	queue_free()
""" % hp
	b_script.reload()
	drum.set_script(b_script)

# =========================================================================
# 1. ДОРОЖНАЯ БАРРИКАДА С БОЧКАМИ (ROAD BARRICADE)
# =========================================================================
static func create_road_barricade() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "RoadBarricade"
	root.add_to_group("road_obstacle")
	root.add_to_group("interactive")
	root.add_to_group("explosive_barrel")

	# Параметры интерактивности
	root.set_meta("prompt_text", "РАЗОБРАТЬ ЗАВАЛ [E] ИЛИ РАССТРЕЛЯТЬ БОЧКИ")
	root.set_meta("requires_hold", true)
	root.set_meta("hold_duration", 2.2)
	root.set_meta("health", 40) # Расстреливаются 1-2 выстрелами

	# Скрипт-обработчик взаимодействия и взрыва
	var script_code := """
extends Node3D

var health: int = 40
var is_cleared: bool = false

func on_interact_completed(player: Node) -> void:
	if is_cleared:
		return
	var obst_id: String = str(get_meta("obstacle_id", ""))
	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_clear_obstacle") and not obst_id.is_empty():
		net_mgr.request_clear_obstacle(obst_id, false)
	else:
		clear_local(false)

func hitscan_hit(damage: float, hit_dir: Vector3 = Vector3.ZERO, hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(maxi(1, roundi(damage)), hit_dir, hit_pos)

func projectile_hit(damage: float, hit_dir: Vector3 = Vector3.ZERO, hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(maxi(1, roundi(damage)), hit_dir, hit_pos)

func take_damage(amt: int, _hit_dir: Vector3 = Vector3.ZERO, hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	if is_cleared:
		return
	health -= amt
	if health > 0 and is_inside_tree():
		var fx_pos := hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0.0, 0.7, -0.5)
		SfxBank.play_3d(get_tree(), "hit_metal", fx_pos, -3.5, 0.90, 1.12, 32.0)
	if health <= 0:
		detonate()

func detonate() -> void:
	if is_cleared:
		return
	var obst_id: String = str(get_meta("obstacle_id", ""))
	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_clear_obstacle") and not obst_id.is_empty():
		net_mgr.request_clear_obstacle(obst_id, true)
	else:
		clear_local(true)

func clear_local(is_detonation: bool) -> void:
	if is_cleared:
		return
	is_cleared = true

	if is_detonation:
		if is_inside_tree():
			RoadEvents3D.trigger_barrel_blast(get_tree(), global_position, 9.5, self)
		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if is_instance_valid(p) and p.has_method("notify_hud"):
				p.notify_hud("БОЧКИ ВЗОРВАНЫ! ДОРОГА РАСЧИЩЕНА", Color(1.0, 0.6, 0.2))
	else:
		_spawn_debris_particles()
		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if is_instance_valid(p) and p.has_method("notify_hud"):
				p.notify_hud("ЗАВАЛ РАЗОБРАН! ПУТЬ СВОБОДЕН", Color(0.3, 1.0, 0.4))

	queue_free()

func _spawn_debris_particles() -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 25
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0.0, -9.8, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.3, 0.2)
	var box := BoxMesh.new()
	box.size = Vector3(0.15, 0.15, 0.25)
	box.material = mat
	p.mesh = box

	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 0.8, 0.0)
	p.emitting = true
	p.finished.connect(p.queue_free)
"""
	var custom_script := GDScript.new()
	custom_script.source_code = script_code
	custom_script.reload()
	root.set_script(custom_script)

	# --- 3D геометрия баррикады (высокополигональная модель из Blender GLB) ---
	var col_body := StaticBody3D.new()
	col_body.name = "BarricadeCollision"
	root.add_child(col_body)

	if _road_barricade_scene == null and ResourceLoader.exists("res://models/props/road_barricade.glb"):
		_road_barricade_scene = load("res://models/props/road_barricade.glb") as PackedScene
	if _road_barricade_scene:
		var bar_inst := _road_barricade_scene.instantiate() as Node3D
		if bar_inst:
			PropModels3D._setup_prop_visibility(bar_inst, 140.0)
			root.add_child(bar_inst)
	else:
		_add_box(col_body, Vector3(6.5, 0.9, 0.8), mat_concrete, Vector3(0.0, 0.45, 0.0))

	# Коллизия преграды поперек дороги (захватывает и передние бочки на z=-0.64)
	var col_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(6.6, 1.35, 1.75)
	col_shape.shape = box_shape
	col_shape.position = Vector3(0.0, 0.68, -0.12)
	col_body.add_child(col_shape)

	# 3. Высокополигональные взрывоопасные бочки (из Blender GLB) перед блоками
	var b1 := PropModels3D.create_oil_drum("red")
	b1.position = Vector3(-1.15, 0.0, -0.58)
	root.add_child(b1)

	var b2 := PropModels3D.create_oil_drum("hazard")
	b2.position = Vector3(1.22, 0.0, -0.58)
	root.add_child(b2)

	var b3 := PropModels3D.create_oil_drum("red")
	b3.position = Vector3(0.08, 0.0, -0.64)
	b3.rotation.x = deg_to_rad(10.0)
	root.add_child(b3)

	# Желтый сигнальный маячок в клетке на центральной стойке
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1.0, 0.72, 0.14)
	beacon.light_energy = 2.0
	beacon.omni_range = 8.0
	beacon.distance_fade_enabled = true
	beacon.position = Vector3(0.02, 1.48, 0.0)
	root.add_child(beacon)

	return root

# =========================================================================
# 2. ЗАБРОШЕННАЯ ЗАПРАВКА С ПРИПАСАМИ (ABANDONED GAS STATION)
# =========================================================================
static func create_gas_station() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "AbandonedGasStation"

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	root.add_child(body)

	# 1. Бетонное возвышение островка заправки
	_add_collidable_box(body, root, Vector3(9.5, 0.35, 14.0), mat_concrete, Vector3(0.0, 0.18, 0.0))
	# Желто-черный предупреждающий бордюр по краям островка
	_add_box(root, Vector3(9.6, 0.36, 0.25), mat_barrel_stripe, Vector3(0.0, 0.18, 7.0))
	_add_box(root, Vector3(9.6, 0.36, 0.25), mat_barrel_stripe, Vector3(0.0, 0.18, -7.0))

	# 2. 4 массивные стальные опорные колонны навеса
	var pillar_coords := [
		Vector3(-3.5, 2.3, -5.2),
		Vector3(3.5, 2.3, -5.2),
		Vector3(-3.5, 2.3, 5.2),
		Vector3(3.5, 2.3, 5.2)
	]
	for p in pillar_coords:
		_add_collidable_box(body, root, Vector3(0.5, 4.4, 0.5), mat_metal_rusty, p)
		_add_box(root, Vector3(0.8, 0.3, 0.8), mat_steel_beam, Vector3(p.x, 0.35, p.z))

	# 3. Навес из ржавого профилированного металла с фермами
	_add_collidable_box(body, root, Vector3(10.2, 0.45, 15.0), mat_metal_rusty, Vector3(0.0, 4.6, 0.0), Vector3(deg_to_rad(-2.0), 0.0, deg_to_rad(1.0)))
	_add_box(root, Vector3(9.8, 0.25, 0.3), mat_steel_beam, Vector3(0.0, 4.25, 0.0))
	_add_box(root, Vector3(9.8, 0.25, 0.3), mat_steel_beam, Vector3(0.0, 4.25, 4.8))
	_add_box(root, Vector3(9.8, 0.25, 0.3), mat_steel_beam, Vector3(0.0, 4.25, -4.8))

	# 4. Вывеска заправки на козырьке навеса с мерцающим неоновым светом
	_add_box(root, Vector3(4.8, 1.1, 0.25), mat_neon_sign, Vector3(0.0, 5.4, 7.5))
	var sign_light := OmniLight3D.new()
	sign_light.light_color = Color(1.0, 0.72, 0.2)
	sign_light.light_energy = 2.4
	sign_light.omni_range = 10.0
	sign_light.distance_fade_enabled = true
	sign_light.position = Vector3(0.0, 5.4, 7.8)
	root.add_child(sign_light)

	# 5. Две винтажные бензоколонки с жесткой коллизией, шлангами, пистолетами и масляными пятнами
	var p1_pos := Vector3(-1.6, 1.25, 0.0)
	var p2_pos := Vector3(1.6, 1.25, 0.0)
	for p_pos in [p1_pos, p2_pos]:
		_add_collidable_box(body, root, Vector3(1.0, 1.9, 0.8), mat_barrel_red, p_pos)
		_add_box(root, Vector3(0.8, 0.45, 0.84), mat_concrete, p_pos + Vector3(0.0, 0.4, 0.0))
		_add_cyl(root, 0.3, 0.25, 0.25, mat_barrel_stripe, p_pos + Vector3(0.0, 1.1, 0.0))
		_add_cyl(root, 1.4, 0.04, 0.04, mat_steel_beam, p_pos + Vector3(0.48, -0.1, 0.0), Vector3(0.0, 0.0, deg_to_rad(12.0)))
		# Масляные лужи под колонками
		_add_cyl(root, 0.02, 0.85, 0.85, mat_burnt_metal, Vector3(p_pos.x, 0.36, p_pos.z + 0.3))
		# Канистры для бензина рядом
		_add_box(root, Vector3(0.35, 0.45, 0.25), mat_barrel_red, p_pos + Vector3(-0.65, -0.65, 0.3), Vector3(0.0, deg_to_rad(15.0), 0.0))

	# 6. СНАРУЖИ: Высокая дорожная стела-тотем с ценами на бензин (8м)
	_add_collidable_cyl(body, root, 7.5, 0.16, 0.18, mat_steel_beam, Vector3(-6.2, 3.75, 7.2))
	_add_collidable_cyl(body, root, 7.5, 0.16, 0.18, mat_steel_beam, Vector3(-4.8, 3.75, 7.2))
	_add_collidable_box(body, root, Vector3(2.4, 2.6, 0.35), mat_barrel_stripe, Vector3(-5.5, 6.8, 7.2))
	_add_box(root, Vector3(1.8, 0.9, 0.38), mat_neon_sign, Vector3(-5.5, 7.0, 7.2))
	var totem_light := OmniLight3D.new()
	totem_light.light_color = Color(1.0, 0.85, 0.3)
	totem_light.light_energy = 2.0
	totem_light.omni_range = 8.0
	totem_light.distance_fade_enabled = true
	totem_light.position = Vector3(-5.5, 6.8, 7.6)
	root.add_child(totem_light)

	# Склад старых шин на деревянном поддоне сбоку
	_add_collidable_box(body, root, Vector3(1.4, 0.15, 1.4), mat_beam_wood, Vector3(-4.8, 0.42, -5.2))
	for ti in range(3):
		_add_collidable_cyl(body, root, 0.28, 0.45, 0.45, mat_burnt_metal, Vector3(-4.8, 0.65 + float(ti) * 0.29, -5.2))
	_add_collidable_cyl(body, root, 0.28, 0.45, 0.45, mat_burnt_metal, Vector3(-4.2, 0.48, -4.5), Vector3(deg_to_rad(80.0), 0.0, deg_to_rad(20.0)))

	# 7. ЗДАНИЕ ОПЕРАТОРСКОЙ / МАГАЗИН ПРИ ДОРОГЕ (Cashier / Convenience Kiosk)
	var k_center := Vector3(8.5, 0.0, 0.0)
	_add_collidable_box(body, root, Vector3(6.2, 0.35, 9.2), mat_concrete, k_center + Vector3(0.0, 0.18, 0.0))
	_add_collidable_box(body, root, Vector3(6.2, 3.4, 0.5), mat_concrete, k_center + Vector3(0.0, 1.7, -4.35))
	_add_collidable_box(body, root, Vector3(6.2, 3.4, 0.5), mat_concrete, k_center + Vector3(0.0, 1.7, 4.35))
	_add_collidable_box(body, root, Vector3(0.5, 3.4, 9.2), mat_concrete, k_center + Vector3(3.0, 1.7, 0.0))
	# Фасадная стена с дверным проемом:
	_add_collidable_box(body, root, Vector3(0.5, 3.4, 3.2), mat_concrete, k_center + Vector3(-3.0, 1.7, -2.8))
	_add_collidable_box(body, root, Vector3(0.5, 3.4, 3.2), mat_concrete, k_center + Vector3(-3.0, 1.7, 2.8))
	_add_collidable_box(body, root, Vector3(0.5, 1.0, 2.8), mat_concrete, k_center + Vector3(-3.0, 2.9, 0.0))
	_add_collidable_box(body, root, Vector3(6.6, 0.4, 9.6), mat_metal_rusty, k_center + Vector3(0.0, 3.5, 0.0))

	# Осколки стекол на витринах магазина
	_add_box(root, Vector3(0.08, 1.6, 2.0), mat_glass_broken, k_center + Vector3(-3.0, 1.6, 2.6))
	_add_box(root, Vector3(0.08, 1.6, 2.0), mat_glass_broken, k_center + Vector3(-3.0, 1.6, -2.6))

	# СНАРУЖИ МАГАЗИНА: Морозильный ларь для льда (ICE freezer chest)
	_add_collidable_box(body, root, Vector3(1.6, 1.1, 0.9), mat_white_enamel, k_center + Vector3(-2.8, 0.9, -3.2))
	_add_box(root, Vector3(1.62, 0.1, 0.92), mat_blue_plastic, k_center + Vector3(-2.8, 1.48, -3.2), Vector3(deg_to_rad(15.0), 0.0, 0.0))

	# Автомат с газировкой (Soda Vending Machine)
	_add_collidable_box(body, root, Vector3(0.9, 2.1, 1.0), mat_blue_plastic, k_center + Vector3(-2.8, 1.4, 3.2))
	_add_box(root, Vector3(0.1, 1.3, 0.8), mat_neon_sign, k_center + Vector3(-3.26, 1.5, 3.2))

	# Мусорный контейнер и бочка снаружи магазина
	_add_collidable_box(body, root, Vector3(1.2, 1.3, 1.8), mat_military_green, k_center + Vector3(-1.8, 0.65, 5.5))
	var gas_drum := PropModels3D.create_oil_drum("red")
	gas_drum.position = k_center + Vector3(0.5, 0.0, 5.5)
	RoadEvents3D.make_barrel_explosive(gas_drum, 25)
	root.add_child(gas_drum)
	# Выброшенные картонные коробки около контейнера
	_add_box(root, Vector3(0.65, 0.55, 0.65), mat_cardboard, k_center + Vector3(-0.6, 0.62, 5.4), Vector3(0.0, deg_to_rad(18.0), 0.0))
	_add_box(root, Vector3(0.50, 0.40, 0.50), mat_cardboard, k_center + Vector3(-0.5, 1.05, 5.3), Vector3(0.0, deg_to_rad(-25.0), 0.0))

	# 8. ВНУТРИ МАГАЗИНА:
	# Кассовый деревянный прилавок
	_add_collidable_box(body, root, Vector3(2.6, 1.0, 0.8), mat_beam_wood, k_center + Vector3(0.5, 0.85, -1.8))
	# Кассовый аппарат на прилавке
	_add_box(root, Vector3(0.45, 0.35, 0.42), mat_steel_beam, k_center + Vector3(0.2, 1.52, -1.8))
	_add_box(root, Vector3(0.22, 0.12, 0.20), mat_paper, k_center + Vector3(0.2, 1.72, -1.75)) # Чековая лента
	# Барный табурет кассира
	_add_cyl(root, 0.75, 0.22, 0.22, mat_burnt_metal, k_center + Vector3(0.5, 0.72, -2.5))
	_add_cyl(root, 0.08, 0.26, 0.26, mat_cushion, k_center + Vector3(0.5, 1.12, -2.5))

	# Металлический стеллаж с товарами
	_add_collidable_box(body, root, Vector3(0.6, 2.4, 3.4), mat_steel_beam, k_center + Vector3(2.4, 1.55, 1.2))
	# Продукты на полках стеллажа (банки, пачки, коробки)
	for si in range(4):
		var shelf_z: float = -0.3 + float(si) * 0.8
		# Консервные банки
		_add_cyl(root, 0.18, 0.08, 0.08, mat_barrel_red, k_center + Vector3(2.35, 1.45, shelf_z))
		_add_cyl(root, 0.18, 0.08, 0.08, mat_blue_plastic, k_center + Vector3(2.35, 1.45, shelf_z + 0.18))
		# Пачки сухпайков
		_add_box(root, Vector3(0.25, 0.30, 0.15), mat_cardboard, k_center + Vector3(2.35, 2.15, shelf_z))

	# Разбросанные коробки и упаковки на полу магазина
	_add_box(root, Vector3(0.55, 0.45, 0.55), mat_cardboard, k_center + Vector3(1.2, 0.58, 2.4), Vector3(0.0, deg_to_rad(32.0), 0.0))
	_add_box(root, Vector3(0.40, 0.30, 0.40), mat_cardboard, k_center + Vector3(0.2, 0.50, 1.5), Vector3(0.0, deg_to_rad(-14.0), 0.0))
	_add_cyl(root, 0.18, 0.06, 0.06, mat_blue_plastic, k_center + Vector3(0.6, 0.44, 0.8), Vector3(PI * 0.5, 0.0, deg_to_rad(45.0)))

	# Дорожная карта на стене
	_add_box(root, Vector3(0.02, 0.90, 1.40), mat_paper, k_center + Vector3(2.74, 2.2, -1.8))

	# Подвесной светильник под потолком магазина с мягким светом
	_add_box(root, Vector3(0.2, 0.1, 1.8), mat_steel_beam, k_center + Vector3(0.0, 3.2, 0.0))
	_add_box(root, Vector3(0.12, 0.06, 1.6), mat_neon_sign, k_center + Vector3(0.0, 3.12, 0.0))
	var shop_light := OmniLight3D.new()
	shop_light.light_color = Color(1.0, 0.92, 0.70)
	shop_light.light_energy = 2.2
	shop_light.omni_range = 7.5
	shop_light.distance_fade_enabled = true
	shop_light.position = k_center + Vector3(0.0, 3.0, 0.0)
	root.add_child(shop_light)
	_add_dungeon_fog(root, Vector3(5.6, 3.0, 8.4), k_center + Vector3(0.0, 1.6, 0.0), Color(0.85, 0.74, 0.56), 0.045)

	# Ящик с припасами (Loot Crate) внутри магазина за кассой
	var crate := _create_loot_crate("ЗАБРАТЬ ПРИПАСЫ И ТОПЛИВО [E]", true)
	crate.position = k_center + Vector3(0.5, 0.45, -2.8)
	root.add_child(crate)

	return root

# =========================================================================
# 3. ПУСТЫННЫЙ ОАЗИС (DESERT OASIS)
# =========================================================================
static func create_oasis() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "DesertOasis"

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	root.add_child(body)

	# 1. Бирюзовое зеркало воды оазиса
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 6.8
	disc.bottom_radius = 6.8
	disc.height = 0.12
	disc.material = mat_water_oasis
	water.mesh = disc
	water.position = Vector3(0.0, 0.06, 0.0)
	root.add_child(water)

	_add_cyl(root, 0.22, 7.4, 7.8, mat_sandstone, Vector3(0.0, 0.10, 0.0))

	# Камни по кромке водоема (скульптурные скалы с коллизией)
	var oasis_rocks := [
		"res://models/props/desert_rock_1.glb",
		"res://models/props/desert_rock_2.glb",
		"res://models/props/desert_rock_3.glb",
	]
	for i in range(10):
		var stone_ang: float = float(i) * (TAU / 10.0) + 0.15
		var sx: float = cos(stone_ang) * 7.2
		var sz: float = sin(stone_ang) * 7.2
		var s_sc: float = randf_range(0.24, 0.36)
		var r_holder := Node3D.new()
		r_holder.position = Vector3(sx, -0.05, sz)
		r_holder.rotation = Vector3(deg_to_rad(randf_range(-8.0, 8.0)), randf_range(0.0, TAU), 0.0)
		r_holder.scale = Vector3(s_sc, s_sc, s_sc)
		root.add_child(r_holder)
		_attach_dungeon_glb(r_holder, oasis_rocks[i % oasis_rocks.size()], false)
		var r_col := CollisionShape3D.new()
		var r_shp := BoxShape3D.new()
		r_shp.size = Vector3(s_sc * 3.2, s_sc * 2.0, s_sc * 2.8)
		r_col.shape = r_shp
		r_col.position = Vector3(sx, s_sc * 0.75, sz)
		body.add_child(r_col)

	# Пошаговые плоские камни в мелкой воде оазиса (Stepping Stones)
	var step_stones := [Vector3(1.2, 0.14, -2.4), Vector3(2.4, 0.14, -1.2), Vector3(3.2, 0.14, 0.4)]
	for st_pos in step_stones:
		_add_cyl(root, 0.16, 0.45, 0.52, mat_sandstone_dark, st_pos)

	# Заросли прибрежного камыша и тростника у кромки воды (Bulrushes / Reeds)
	var reed_clusters := [
		Vector3(-3.8, 0.0, -5.2), Vector3(-4.4, 0.0, -4.6),
		Vector3(4.8, 0.0, 2.2), Vector3(5.2, 0.0, 1.4),
		Vector3(-1.8, 0.0, -6.2)
	]
	for rc in reed_clusters:
		for ri in range(4):
			var r_ang: float = float(ri) * (TAU / 4.0) + randf_range(-0.2, 0.2)
			var roff := Vector3(cos(r_ang) * 0.25, 0.0, sin(r_ang) * 0.25)
			# Стебель
			_add_cyl(root, 1.6, 0.02, 0.02, mat_palm_frond, rc + roff + Vector3(0.0, 0.8, 0.0), Vector3(deg_to_rad(randf_range(-6.0, 6.0)), 0.0, deg_to_rad(randf_range(-6.0, 6.0))))
			# Коричневая головка камыша
			_add_cyl(root, 0.35, 0.04, 0.04, mat_beam_wood, rc + roff + Vector3(0.0, 1.5, 0.0))

	# Упавший замшелый ствол пальмы на берегу (Fallen Palm Log)
	_add_collidable_cyl(body, root, 4.2, 0.35, 0.45, mat_palm_trunk, Vector3(2.8, 0.35, -5.4), Vector3(0.0, deg_to_rad(35.0), PI * 0.5))

	# 2. 4 пальмы вокруг водоема с непроходимыми стволами
	var palm_positions := [
		Vector3(-5.8, 0.0, -3.8),
		Vector3(5.2, 0.0, -4.6),
		Vector3(3.2, 0.0, 5.8),
		Vector3(-4.8, 0.0, 4.6)
	]
	for pp in palm_positions:
		_create_palm_tree(root, pp)

	# 3. Бедуинский шатер кочевников (скульптурный шатёр с ковром и самоваром из Blender GLB)
	var tent_center := Vector3(-2.2, 0.0, 5.2)
	var tent_holder := Node3D.new()
	tent_holder.position = tent_center
	root.add_child(tent_holder)
	_attach_dungeon_glb(tent_holder, "res://models/props/oasis_tent.glb", false)

	var lantern_light := OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.82, 0.40)
	lantern_light.light_energy = 2.4
	lantern_light.omni_range = 6.5
	lantern_light.distance_fade_enabled = true
	lantern_light.position = tent_center + Vector3(0.0, 2.0, 0.0)
	root.add_child(lantern_light)

	# Дорожные тюки / седельные мешки, прислоненные к опоре шатра
	_add_box(root, Vector3(0.55, 0.65, 0.45), mat_sandbag, tent_center + Vector3(1.8, 0.32, -1.5), Vector3(deg_to_rad(-15.0), deg_to_rad(25.0), 0.0))

	# Кострище с углями и каменным кольцом из скульптурных камней
	var fire_pos := tent_center + Vector3(2.8, 0.0, 0.8)
	for i in range(7):
		var fa: float = float(i) * (TAU / 7.0)
		var f_stone := Node3D.new()
		f_stone.position = fire_pos + Vector3(cos(fa) * 0.8, -0.02, sin(fa) * 0.8)
		f_stone.rotation.y = fa + 0.5
		f_stone.scale = Vector3(0.11, 0.11, 0.11)
		root.add_child(f_stone)
		_attach_dungeon_glb(f_stone, oasis_rocks[i % oasis_rocks.size()], false)
	_add_cyl(root, 0.8, 0.08, 0.08, mat_burnt_metal, fire_pos + Vector3(0.0, 0.12, 0.0), Vector3(0.0, deg_to_rad(35.0), PI * 0.5))
	_add_cyl(root, 0.8, 0.08, 0.08, mat_burnt_metal, fire_pos + Vector3(0.0, 0.14, 0.0), Vector3(0.0, deg_to_rad(-45.0), PI * 0.5))
	var fire_light := OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.55, 0.12)
	fire_light.light_energy = 2.8
	fire_light.omni_range = 8.5
	fire_light.distance_fade_enabled = true
	fire_light.position = fire_pos + Vector3(0.0, 0.6, 0.0)
	root.add_child(fire_light)
	_add_fire_fx(root, fire_pos + Vector3(0.0, 0.16, 0.0), 0.38)

	# Поленница наколотых дров рядом с кострищем
	for di in range(4):
		_add_cyl(root, 0.75, 0.08, 0.08, mat_beam_wood, fire_pos + Vector3(0.9, 0.08, -0.6 + float(di) * 0.22), Vector3(0.0, 0.0, PI * 0.5))
	for di in range(3):
		_add_cyl(root, 0.70, 0.08, 0.08, mat_beam_wood, fire_pos + Vector3(0.9, 0.22, -0.5 + float(di) * 0.22), Vector3(0.0, 0.0, PI * 0.5))

	# Глиняные сосуды
	_add_collidable_cyl(body, root, 0.95, 0.26, 0.16, mat_clay_dark, tent_center + Vector3(-1.4, 0.48, 1.2))
	_add_collidable_cyl(body, root, 0.75, 0.22, 0.14, mat_clay_dark, tent_center + Vector3(-1.8, 0.38, 0.8))

	# Сундук оазиса внутри шатра
	var chest := _create_loot_crate("ОТКРЫТЬ СУНДУК ОАЗИСА [E]", false)
	chest.position = tent_center + Vector3(0.7, 0.15, 0.0)
	root.add_child(chest)

	return root

# =========================================================================
# ВСПОМОГАТЕЛЬНЫЕ ЭЛЕМЕНТЫ: ПАЛЬМА И СУНДУК С ПРИПАСАМИ
# =========================================================================
static func _create_palm_tree(parent: Node3D, pos: Vector3) -> void:
	var palm := PropModels3D.create_palm_tree(randf_range(5.8, 7.2))
	palm.position = pos
	palm.rotation.y = randf_range(0.0, TAU)
	parent.add_child(palm)

	# Твердая статическая коллизия ствола пальмы (невозможно пройти сквозь)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	palm.add_child(body)
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.height = 4.8
	cyl.radius = 0.48
	col.shape = cyl
	col.position = Vector3(0.0, 2.4, 0.0)
	body.add_child(col)

static func _create_loot_crate(prompt: String, is_gas_station: bool) -> Node3D:
	var crate_root := Node3D.new()
	crate_root.name = "LootCrate"
	crate_root.add_to_group("interactive")
	crate_root.add_to_group("loot_crate")
	crate_root.set_meta("prompt_text", prompt)
	crate_root.set_meta("requires_hold", false)

	# Скрипт подбора лута
	var script_text := """
extends Node3D

var is_looted: bool = false
var snd_pickup: AudioStream = preload("res://assets/audio/wave_win.wav")

func on_interact(player: Node) -> void:
	if is_looted:
		return
	var crate_id: String = str(get_meta("crate_id", ""))
	var p_id: int = 1
	if player and player.name.is_valid_int():
		p_id = player.name.to_int()
	elif multiplayer.has_multiplayer_peer():
		p_id = multiplayer.get_unique_id()

	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_loot_crate") and not crate_id.is_empty():
		net_mgr.request_loot_crate(crate_id, p_id)
	else:
		apply_loot_local(p_id)

func mark_already_looted() -> void:
	is_looted = true
	remove_from_group("interactive")
	var glow = get_node_or_null("CrateGlow")
	if glow:
		glow.light_energy = 0.3
	var lid = get_node_or_null("Lid")
	if lid:
		lid.rotation.x = deg_to_rad(-65.0)

func apply_loot_local(looter_peer_id: int) -> void:
	if is_looted:
		return
	mark_already_looted()

	# Звук подбора припасов для всех
	var ap := AudioStreamPlayer.new()
	ap.stream = snd_pickup
	ap.volume_db = -4.0
	get_tree().root.add_child(ap)
	ap.play()
	ap.finished.connect(ap.queue_free)

	# Ремонт каравана (+55 HP) и небольшое снижение угрозы (-12%) на сервере или локально
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		var ws = get_tree().get_first_node_in_group("wave_spawner")
		if ws and ws.has_method("reduce_threat"):
			ws.reduce_threat(12.0)
		var caravan = get_tree().get_first_node_in_group("caravan")
		if caravan and is_instance_valid(caravan) and not caravan.get("is_destroyed"):
			var cur_hp: int = int(caravan.get("health"))
			var max_hp: int = int(caravan.get("MAX_HEALTH"))
			caravan.health = mini(max_hp, cur_hp + 55)
			if caravan.has_signal("health_changed"):
				caravan.health_changed.emit(caravan.health, max_hp)
			if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				caravan.sync_caravan_state.rpc(caravan.global_position, caravan.health, caravan.is_blocked, caravan.is_destroyed, caravan.walk_phase)

	# Скудное выживальческое пополнение припасов игроку, открывшему ящик
	var my_id: int = 1
	if multiplayer.has_multiplayer_peer():
		my_id = multiplayer.get_unique_id()

	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if is_instance_valid(p):
			var pid: int = p.name.to_int() if p.name.is_valid_int() else 1
			if pid == looter_peer_id:
				if p.has_method("heal"):
					p.heal(22)
				var ammo_summary: String = ""
				if p.has_method("add_scavenged_ammo"):
					ammo_summary = str(p.add_scavenged_ammo("stash"))
				elif p.has_method("add_ammo"):
					p.add_ammo(20)
					ammo_summary = "+20% ПАТРОНОВ"
				var dinar_gain: int = randi_range(10, 18)
				if p.has_method("add_dinars"):
					p.add_dinars(dinar_gain)
				var got_part: bool = randf() < 0.55
				if got_part and p.has_method("add_parts"):
					p.add_parts(1)
				var got_gren: bool = randf() < 0.18
				if got_gren and p.has_method("add_grenades"):
					p.add_grenades(1)
				if p.has_method("notify_hud"):
					var extras: String = "+%d 🪙" % dinar_gain
					if got_part:
						extras += " · +1 ⚙️"
					if got_gren:
						extras += " · +1 💣"
					p.notify_hud("ТАЙНИК: %s · %s · +22 HP · +55 КАРАВАН" % [ammo_summary, extras], Color(0.95, 0.80, 0.32))
			elif pid == my_id:
				if p.has_method("notify_hud"):
					p.notify_hud("НАПАРНИК НАШЕЛ ТАЙНИК! (+55 HP КАРАВАНА)", Color(0.3, 0.85, 1.0))
"""
	var c_script := GDScript.new()
	c_script.source_code = script_text
	c_script.reload()
	crate_root.set_script(c_script)

	# Модель ящика
	var box_col := Color(0.28, 0.42, 0.22) if is_gas_station else Color(0.55, 0.38, 0.20)
	var mat_c := StandardMaterial3D.new()
	mat_c.albedo_color = box_col
	mat_c.roughness = 0.7

	_add_box(crate_root, Vector3(1.1, 0.55, 0.75), mat_c, Vector3(0.0, 0.28, 0.0))
	var lid := _add_box(crate_root, Vector3(1.14, 0.12, 0.78), mat_metal_rusty, Vector3(0.0, 0.58, 0.0))
	lid.name = "Lid"

	# Зеленый маячок лута
	var light := OmniLight3D.new()
	light.name = "CrateGlow"
	light.light_color = Color(0.3, 1.0, 0.4) if is_gas_station else Color(1.0, 0.85, 0.3)
	light.light_energy = 2.4
	light.omni_range = 6.0
	light.position = Vector3(0.0, 0.75, 0.0)
	crate_root.add_child(light)

	return crate_root

# =========================================================================
# 4. АВТОЗАВАЛ ИЗ РАЗБИТЫХ МАШИН (WRECK BLOCKADE — РАЗБИРАЕТСЯ НА [E], НЕ ПУЛЯМИ)
# =========================================================================
static func create_wreck_blockade() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "WreckBlockade"
	root.add_to_group("road_obstacle")
	root.add_to_group("interactive")

	root.set_meta("prompt_text", "РАЗОБРАТЬ АВТОЗАВАЛ (Удерживайте [E])")
	root.set_meta("requires_hold", true)
	root.set_meta("hold_duration", 2.4)

	var script_code := """
extends Node3D

var is_cleared: bool = false

func on_interact_completed(player: Node) -> void:
	if is_cleared:
		return
	var obst_id: String = str(get_meta("obstacle_id", ""))
	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_clear_obstacle") and not obst_id.is_empty():
		net_mgr.request_clear_obstacle(obst_id, false)
	else:
		clear_local(false)

func clear_local(_is_detonation: bool) -> void:
	if is_cleared:
		return
	is_cleared = true
	_spawn_debris_particles()
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if is_instance_valid(p) and p.has_method("notify_hud"):
			p.notify_hud("АВТОЗАВАЛ РАСЧИЩЕН! ПУТЬ СВОБОДЕН", Color(0.3, 1.0, 0.4))
	queue_free()

func _spawn_debris_particles() -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 30
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 8.0
	p.gravity = Vector3(0.0, -12.0, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.25, 0.18)
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.18, 0.18)
	box.material = mat
	p.mesh = box

	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	p.emitting = true
	p.finished.connect(p.queue_free)
"""
	var c_script := GDScript.new()
	c_script.source_code = script_code
	c_script.reload()
	root.set_script(c_script)

	# Реалистичная баррикада из разбитых машин, бетонных блоков и мешков с песком (Blender GLB)
	_attach_dungeon_glb(root, "res://models/props/wreck_blockade.glb", false)

	# Статичная металлическая коллизия перекрытия (пули рикошетят с искрами, не ломают)
	var body := StaticBody3D.new()
	body.add_to_group("metal_surface")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.2, 2.0, 2.4)
	col.shape = shape
	col.position = Vector3(0.0, 1.0, 0.0)
	body.add_child(col)
	root.add_child(body)

	return root

# =========================================================================
# 5. КАМЕННЫЙ ОБВАЛ (ROCKFALL BLOCKADE — РАЗБИРАЕТСЯ НА [E], НЕ ПУЛЯМИ)
# =========================================================================
static func create_rockfall_blockade() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "RockfallBlockade"
	root.add_to_group("road_obstacle")
	root.add_to_group("interactive")

	root.set_meta("prompt_text", "РАЗОБРАТЬ КАМЕННЫЙ ЗАВАЛ (Удерживайте [E])")
	root.set_meta("requires_hold", true)
	root.set_meta("hold_duration", 2.2)

	var script_code := """
extends Node3D

var is_cleared: bool = false

func on_interact_completed(player: Node) -> void:
	if is_cleared:
		return
	var obst_id: String = str(get_meta("obstacle_id", ""))
	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_clear_obstacle") and not obst_id.is_empty():
		net_mgr.request_clear_obstacle(obst_id, false)
	else:
		clear_local(false)

func clear_local(_is_detonation: bool) -> void:
	if is_cleared:
		return
	is_cleared = true
	_spawn_debris_particles()
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if is_instance_valid(p) and p.has_method("notify_hud"):
			p.notify_hud("КАМНИ РАЗОБРАНЫ! ПУТЬ СВОБОДЕН", Color(0.3, 1.0, 0.4))
	queue_free()

func _spawn_debris_particles() -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 35
	p.lifetime = 0.85
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 10.0
	p.gravity = Vector3(0.0, -14.0, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.42, 0.28)
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.24, 0.24)
	box.material = mat
	p.mesh = box

	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	p.emitting = true
	p.finished.connect(p.queue_free)
"""
	var c_script := GDScript.new()
	c_script.source_code = script_code
	c_script.reload()
	root.set_script(c_script)

	# Натуральный скальный завал из Blender GLB
	_attach_dungeon_glb(root, "res://models/props/rockfall_cluster.glb", false)

	# Статичная коллизия
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.0, 1.8, 2.2)
	col.shape = shape
	col.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(col)
	root.add_child(body)

	return root

# =========================================================================
# 6. ДРЕВНИЕ КАМЕННЫЕ РУИНЫ ХРАМА (ANCIENT TEMPLE RUINS — BLENDER GLB)
# =========================================================================
static func create_ancient_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "AncientTempleRuins"

	_attach_dungeon_glb(root, "res://models/dungeons/ancient_temple_ruins.glb", true)
	_add_dungeon_fog(root, Vector3(11.0, 5.0, 12.0), Vector3(0.0, 2.5, -0.5), Color(0.95, 0.78, 0.48), 0.055, Color(0.06, 0.04, 0.01))

	# Золотое сияние из приоткрытого саркофага
	var sarc_light := OmniLight3D.new()
	sarc_light.light_color = Color(1.0, 0.72, 0.22)
	sarc_light.light_energy = 2.0
	sarc_light.omni_range = 4.5
	sarc_light.distance_fade_enabled = true
	sarc_light.position = Vector3(-3.2, 2.2, -2.2)
	root.add_child(sarc_light)

	# Настенные факельные огни на задней стене
	for tx in [-2.8, 2.8]:
		var wl := OmniLight3D.new()
		wl.light_color = Color(1.0, 0.52, 0.14)
		wl.light_energy = 2.4
		wl.omni_range = 7.5
		wl.distance_fade_enabled = true
		wl.position = Vector3(tx, 3.5, -3.9)
		root.add_child(wl)

	# Человеческий череп и 2 факельные чаши по бокам алтаря
	var skull := PropModels3D.create_skull_human()
	skull.position = Vector3(-0.7, 2.15, 0.6)
	skull.rotation.y = deg_to_rad(35.0)
	root.add_child(skull)

	for sx in [-2.5, 2.5]:
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.56, 0.16)
		fl.light_energy = 2.4
		fl.omni_range = 8.0
		fl.distance_fade_enabled = true
		fl.position = Vector3(sx, 2.45, 0.0)
		root.add_child(fl)
		_add_fire_fx(root, Vector3(sx, 2.2, 0.0), 0.25)

	# Древний сундук на алтаре
	var chest := _create_loot_crate("ОТКРЫТЬ ДРЕВНИЙ СУНДУК [E]", false)
	chest.position = Vector3(0.0, 2.08, 0.0)
	root.add_child(chest)

	return root

# =========================================================================
# 7. РАЗРУШЕННЫЙ ВОЕННЫЙ БУНКЕР (MILITARY BUNKER RUINS — BLENDER GLB)
# =========================================================================
static func create_bunker_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "MilitaryBunkerRuins"

	_attach_dungeon_glb(root, "res://models/dungeons/military_bunker_ruins.glb", true)

	# Наружный укрепрайон: мешки с песком, патроны, ежи, знак и бочки
	var sandbags := PropModels3D.create_sandbag_wall(3.2, 3)
	sandbags.position = Vector3(-3.2, 0.0, 8.2)
	root.add_child(sandbags)

	var casings := PropModels3D.create_spent_casings_pile(0.7)
	casings.position = Vector3(-2.2, 0.02, 7.6)
	root.add_child(casings)

	var ammo_crate := PropModels3D.create_ammo_crate_open()
	ammo_crate.position = Vector3(-1.2, 0.0, 8.0)
	ammo_crate.rotation.y = deg_to_rad(-25.0)
	root.add_child(ammo_crate)

	var hedge1 := PropModels3D.create_tank_trap_hedgehog()
	hedge1.position = Vector3(-4.8, 0.0, 9.8)
	root.add_child(hedge1)
	var hedge2 := PropModels3D.create_tank_trap_hedgehog()
	hedge2.position = Vector3(4.8, 0.0, 9.8)
	root.add_child(hedge2)

	var sign_prop := PropModels3D.create_hazard_warning_sign_mesh(1)
	sign_prop.position = Vector3(3.6, 0.0, 8.6)
	sign_prop.rotation.y = deg_to_rad(-30.0)
	root.add_child(sign_prop)

	var drum1 := PropModels3D.create_oil_drum("hazard")
	drum1.position = Vector3(4.2, 0.0, 7.2)
	root.add_child(drum1)
	var drum2 := PropModels3D.create_oil_drum("rusty")
	drum2.position = Vector3(4.8, 0.0, 6.8)
	root.add_child(drum2)

	# Свет радара и аварийный красный маяк внутри бункера
	var radar_light := OmniLight3D.new()
	radar_light.name = "RadarCRT"
	radar_light.light_color = Color(0.15, 0.95, 0.35)
	radar_light.light_energy = 2.0
	radar_light.omni_range = 5.0
	radar_light.distance_fade_enabled = true
	radar_light.position = Vector3(0.0, 1.2, 1.0)
	root.add_child(radar_light)
	_add_electrical_sparks_fx(root, Vector3(0.0, 1.35, 1.0))
	_add_dungeon_fog(root, Vector3(12.0, 3.8, 12.0), Vector3(0.0, 1.9, -0.5), Color(0.55, 0.62, 0.52), 0.075, Color(0.02, 0.04, 0.02))

	var tech_pile := PropModels3D.create_tech_salvage_pile()
	tech_pile.position = Vector3(-3.8, 0.0, -3.8)
	root.add_child(tech_pile)

	var red_beacon := OmniLight3D.new()
	red_beacon.name = "BunkerAlarm"
	red_beacon.light_color = Color(1.0, 0.14, 0.08)
	red_beacon.light_energy = 3.2
	red_beacon.omni_range = 10.0
	red_beacon.distance_fade_enabled = true
	red_beacon.position = Vector3(0.0, 3.4, -1.5)
	root.add_child(red_beacon)

	var crate := _create_loot_crate("ОТКРЫТЬ ВОЕННЫЙ КОНТЕЙНЕР [E]", true)
	crate.position = Vector3(0.0, 0.35, -2.5)
	root.add_child(crate)

	return root

# =========================================================================
# 8. ОБЛОМКИ ГРУЗОВОГО САМОЛЕТА (CRASHED PLANE WRECK — BLENDER GLB)
# =========================================================================
static func create_plane_wreck_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "PlaneWreckRuins"

	_attach_dungeon_glb(root, "res://models/dungeons/plane_wreck_ruins.glb", true)

	# Электронный бортовой самописец («черный ящик») и аварийная бочка
	var plane_tech := PropModels3D.create_tech_salvage_pile()
	plane_tech.position = Vector3(3.2, 0.0, -0.8)
	plane_tech.rotation.y = deg_to_rad(45.0)
	root.add_child(plane_tech)

	var plane_drum := PropModels3D.create_oil_drum("hazard")
	plane_drum.position = Vector3(3.6, 0.0, 2.8)
	root.add_child(plane_drum)

	var cockpit_light := OmniLight3D.new()
	cockpit_light.light_color = Color(0.95, 0.35, 0.15)
	cockpit_light.light_energy = 1.8
	cockpit_light.omni_range = 6.0
	cockpit_light.distance_fade_enabled = true
	cockpit_light.position = Vector3(-0.3, 1.6, 3.6)
	root.add_child(cockpit_light)
	_add_dungeon_fog(root, Vector3(8.5, 3.4, 13.0), Vector3(0.0, 1.7, 0.5), Color(0.32, 0.28, 0.24), 0.075)
	_add_fire_fx(root, Vector3(2.8, 0.25, -1.6), 0.45)
	_add_electrical_sparks_fx(root, Vector3(-0.3, 1.4, 3.6))

	# Авиационный грузовой контейнер с ценным лутом
	var crate := _create_loot_crate("ОТКРЫТЬ АВИАЦИОННЫЙ ГРУЗ [E]", true)
	crate.position = Vector3(-0.4, 0.42, 2.2)
	crate.rotation.y = deg_to_rad(20.0)
	root.add_child(crate)

	return root

# =========================================================================
# 9. РАЗВАЛИНЫ ГЛИНЯНОГО КАРАВАН-САРАЯ (CLAY RUINS — BLENDER GLB)
# =========================================================================
static func create_clay_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "ClayCaravanseraiRuins"

	_attach_dungeon_glb(root, "res://models/dungeons/clay_caravanserai_ruins.glb", true)

	# Финиковая пальма, дающая тень во внутреннем дворе караван-сарая
	var clay_palm := PropModels3D.create_palm_tree(5.6, 0.12)
	clay_palm.position = Vector3(4.5, 0.0, 4.0)
	root.add_child(clay_palm)

	var hearth_light := OmniLight3D.new()
	hearth_light.light_color = Color(1.0, 0.50, 0.12)
	hearth_light.light_energy = 2.0
	hearth_light.omni_range = 6.0
	hearth_light.distance_fade_enabled = true
	hearth_light.position = Vector3(3.8, 1.15, -3.8)
	root.add_child(hearth_light)
	_add_fire_fx(root, Vector3(3.8, 0.85, -3.8), 0.30)
	_add_dungeon_fog(root, Vector3(11.0, 3.4, 11.0), Vector3(0.0, 1.7, -0.5), Color(0.84, 0.68, 0.46), 0.045)

	var niche_light := OmniLight3D.new()
	niche_light.light_color = Color(1.0, 0.65, 0.22)
	niche_light.light_energy = 1.6
	niche_light.omni_range = 5.5
	niche_light.distance_fade_enabled = true
	niche_light.position = Vector3(-4.8, 1.8, -2.8)
	root.add_child(niche_light)

	# Тайник контрабандиста во внутренней комнате
	var stash := _create_loot_crate("ОБЫСКАТЬ ТАЙНИК КОНТРАБАНДИСТА [E]", false)
	stash.position = Vector3(-3.2, 0.32, -2.8)
	root.add_child(stash)

	return root

# =========================================================================
# 10. ЗАСЫПАННЫЙ БУНКЕР ВЫЖИВШИХ (CRAWLSPACE FALLOUT SHELTER — BLENDER GLB)
# Пролезть внутрь можно ТОЛЬКО ПРИСЕВ (просвет ровно 1.45м)!
# =========================================================================
static func create_crawlspace_shelter_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "CrawlspaceShelterRuins"

	_attach_dungeon_glb(root, "res://models/dungeons/crawlspace_shelter_ruins.glb", false)

	# Точные невидимые коллайдеры для гарантии пролезания на корточках без зацепов
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	root.add_child(body)

	_add_invisible_box_col(body, Vector3(14.0, 0.4, 16.0), Vector3(0.0, -0.2, 0.0))
	_add_invisible_box_col(body, Vector3(8.8, 3.2, 1.0), Vector3(0.0, 1.6, -6.5))
	_add_invisible_box_col(body, Vector3(1.0, 3.2, 6.0), Vector3(-4.4, 1.6, -3.5))
	_add_invisible_box_col(body, Vector3(1.0, 3.2, 6.0), Vector3(4.4, 1.6, -3.5))
	_add_invisible_box_col(body, Vector3(8.8, 0.6, 6.0), Vector3(0.0, 2.9, -3.5))
	_add_invisible_box_col(body, Vector3(3.1, 3.2, 1.0), Vector3(-2.85, 1.6, -0.5))
	_add_invisible_box_col(body, Vector3(3.1, 3.2, 1.0), Vector3(2.85, 1.6, -0.5))
	_add_invisible_box_col(body, Vector3(1.6, 2.8, 4.7), Vector3(-2.1, 1.4, 1.85))
	_add_invisible_box_col(body, Vector3(1.6, 2.8, 4.7), Vector3(2.1, 1.4, 1.85))
	# Ключевая коллизия низкого лаза: просвет ровно 1.45м от земли!
	_add_invisible_box_col(body, Vector3(2.6, 0.8, 4.7), Vector3(0.0, 1.85, 1.85))
	# Интерьерные коллайдеры мебели внутри схрона
	_add_invisible_box_col(body, Vector3(1.4, 0.42, 2.4), Vector3(-2.8, 0.21, -4.5))
	_add_invisible_box_col(body, Vector3(1.8, 0.80, 0.9), Vector3(-2.8, 0.40, -1.8))
	_add_invisible_box_col(body, Vector3(0.72, 2.0, 2.8), Vector3(3.2, 1.0, -3.8))
	_add_invisible_box_col(body, Vector3(0.86, 1.1, 0.86), Vector3(3.2, 0.55, -1.6))

	var tunnel_light := OmniLight3D.new()
	tunnel_light.light_color = Color(1.0, 0.68, 0.24)
	tunnel_light.light_energy = 1.8
	tunnel_light.omni_range = 4.5
	tunnel_light.distance_fade_enabled = true
	tunnel_light.position = Vector3(0.0, 1.15, 1.85)
	root.add_child(tunnel_light)

	var lantern_light := OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.58, 0.18)
	lantern_light.light_energy = 3.0
	lantern_light.omni_range = 9.0
	lantern_light.distance_fade_enabled = true
	lantern_light.position = Vector3(0.0, 1.9, -3.5)
	root.add_child(lantern_light)
	_add_dungeon_fog(root, Vector3(8.2, 2.6, 5.8), Vector3(0.0, 1.3, -3.5), Color(0.76, 0.66, 0.50), 0.08)

	var crate := _create_loot_crate("ОБЫСКАТЬ СЕКРЕТНЫЙ ТАЙНИК ВЫЖИВШИХ [E]", true)
	crate.position = Vector3(0.0, 0.35, -3.8)
	root.add_child(crate)

	return root

static func _spawn_outpost_glb(parent: Node3D, glb_name: String, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	var path := "res://models/outpost/" + glb_name
	if not ResourceLoader.exists(path):
		return null
	var sc := load(path) as PackedScene
	if not sc:
		return null
	var inst := sc.instantiate() as Node3D
	if not inst:
		return null
	inst.position = pos
	inst.rotation.y = rot_y
	parent.add_child(inst)
	return inst

# =========================================================================
# УКРЕПЛЕННЫЙ АВАНПОСТ / ЛАГЕРЬ ВЫЖИВШИХ НА ДОРОГЕ (OUTPOST SURVIVOR CAMP)
# =========================================================================
static func create_outpost_camp() -> Node3D:
	_ensure_materials()
	var root: Node3D = OutpostCamp3DClass.new()
	root.name = "OutpostCamp3D"

	var body := StaticBody3D.new()
	body.name = "CampStaticBody"
	root.add_child(body)

	# --- 1. ДЕТАЛИЗИРОВАННЫЙ ПЕРИМЕТР И СТОРОЖЕВЫЕ БАШНИ ---
	for wz in [-15.0, -5.0, 5.0, 15.0]:
		_spawn_outpost_glb(root, "outpost_wall_segment.glb", Vector3(-13.5, 0.0, wz), 0.0)
		_spawn_outpost_glb(root, "outpost_wall_segment.glb", Vector3(13.5, 0.0, wz), PI)

	var wall_col_l := CollisionShape3D.new()
	var wall_box_l := BoxShape3D.new()
	wall_box_l.size = Vector3(1.6, 4.0, 42.0)
	wall_col_l.shape = wall_box_l
	wall_col_l.position = Vector3(-13.5, 2.0, 0.0)
	body.add_child(wall_col_l)

	var wall_col_r := CollisionShape3D.new()
	var wall_box_r := BoxShape3D.new()
	wall_box_r.size = Vector3(1.6, 4.0, 42.0)
	wall_col_r.shape = wall_box_r
	wall_col_r.position = Vector3(13.5, 2.0, 0.0)
	body.add_child(wall_col_r)

	var tower_coords := [
		Vector3(-13.5, 0.0, 21.0),
		Vector3(13.5, 0.0, 21.0),
		Vector3(-13.5, 0.0, -21.0),
		Vector3(13.5, 0.0, -21.0)
	]
	for t_pos in tower_coords:
		var rot_t: float = PI if t_pos.z < 0.0 else 0.0
		_spawn_outpost_glb(root, "outpost_watchtower.glb", t_pos, rot_t)

		var t_col := CollisionShape3D.new()
		var t_box := BoxShape3D.new()
		t_box.size = Vector3(3.6, 6.6, 3.6)
		t_col.shape = t_box
		t_col.position = t_pos + Vector3(0.0, 3.3, 0.0)
		body.add_child(t_col)

		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.92, 0.65)
		spot.light_energy = 3.2
		spot.spot_range = 38.0
		spot.spot_angle = 38.0
		spot.shadow_enabled = false
		spot.distance_fade_enabled = true
		spot.position = t_pos + Vector3(0.0, 7.2, 0.0)
		spot.rotation = Vector3(deg_to_rad(-25.0), deg_to_rad(180.0 if t_pos.z > 0.0 else 0.0), 0.0)
		root.add_child(spot)

		var rifle := PropModels3D.create_rifle_prop()
		rifle.position = t_pos + Vector3(0.6, 7.1, 1.6 if t_pos.z > 0.0 else -1.6)
		rifle.rotation = Vector3(deg_to_rad(20.0), deg_to_rad(180.0 if t_pos.z > 0.0 else 0.0), deg_to_rad(-15.0))
		root.add_child(rifle)

		var casings := PropModels3D.create_spent_casings_pile(0.65)
		casings.position = t_pos + Vector3(0.2, 6.6, 0.4 if t_pos.z > 0.0 else -0.4)
		root.add_child(casings)

		var ammo_bx := PropModels3D.create_ammo_crate_open()
		ammo_bx.position = t_pos + Vector3(-0.9, 6.6, 0.3 if t_pos.z > 0.0 else -0.3)
		ammo_bx.scale = Vector3(0.7, 0.7, 0.7)
		root.add_child(ammo_bx)

	# --- 2. ВХОДНЫЕ ВОРОТА (ЮЖНЫЙ ВЪЕЗД: Z = +21.5) ---
	var hedge_positions := [
		Vector3(-8.5, 0.0, 25.5),
		Vector3(-4.8, 0.0, 27.5),
		Vector3(4.8, 0.0, 27.5),
		Vector3(8.5, 0.0, 25.5),
	]
	for hp in hedge_positions:
		var hedgehog := PropModels3D.create_tank_trap_hedgehog()
		hedgehog.position = hp
		root.add_child(hedgehog)

	var trophy_left := PropModels3D.create_cyborg_spike_trophy()
	trophy_left.position = Vector3(-6.8, 0.0, 23.5)
	root.add_child(trophy_left)

	var trophy_right := PropModels3D.create_cyborg_spike_trophy()
	trophy_right.position = Vector3(6.8, 0.0, 23.5)
	root.add_child(trophy_right)

	var wall_tires_l := PropModels3D.create_tire_stack(3)
	wall_tires_l.position = Vector3(-13.8, 0.0, 10.0)
	root.add_child(wall_tires_l)

	var wall_tires_r := PropModels3D.create_tire_stack(4)
	wall_tires_r.position = Vector3(13.8, 0.0, 10.0)
	root.add_child(wall_tires_r)

	_spawn_outpost_glb(root, "outpost_gatehouse.glb", Vector3(0.0, 0.0, 21.5), 0.0)
	for gx in [-5.2, 5.2]:
		var g_col := CollisionShape3D.new()
		var g_box := BoxShape3D.new()
		g_box.size = Vector3(2.4, 5.8, 2.4)
		g_col.shape = g_box
		g_col.position = Vector3(gx, 2.9, 21.5)
		body.add_child(g_col)

	var entry_gate := Node3D.new()
	entry_gate.name = "EntryGate"
	entry_gate.position = Vector3(0.0, 6.5, 21.5)
	root.add_child(entry_gate)
	root.entry_gate_node = entry_gate

	_add_box(entry_gate, Vector3(8.0, 4.4, 0.35), mat_burnt_metal, Vector3.ZERO)
	for gi in range(7):
		_add_cyl(entry_gate, 4.4, 0.06, 0.06, mat_steel_beam, Vector3(-3.0 + float(gi) * 1.0, 0.0, 0.0))

	var entry_col := CollisionShape3D.new()
	var entry_box := BoxShape3D.new()
	entry_box.size = Vector3(8.0, 4.4, 0.6)
	entry_col.shape = entry_box
	entry_col.position = Vector3(0.0, 2.2, 21.5)
	entry_col.disabled = true
	body.add_child(entry_col)
	root.entry_gate_col = entry_col

	# --- 3. ВЫХОДНЫЕ ВОРОТА (СЕВЕРНЫЙ ВЫЕЗД: Z = -21.5) ---
	_spawn_outpost_glb(root, "outpost_gatehouse.glb", Vector3(0.0, 0.0, -21.5), PI)
	for gx in [-5.2, 5.2]:
		var g_col := CollisionShape3D.new()
		var g_box := BoxShape3D.new()
		g_box.size = Vector3(2.4, 5.8, 2.4)
		g_col.shape = g_box
		g_col.position = Vector3(gx, 2.9, -21.5)
		body.add_child(g_col)

	var exit_gate := Node3D.new()
	exit_gate.name = "ExitGate"
	exit_gate.position = Vector3(0.0, 2.2, -21.5)
	root.add_child(exit_gate)
	root.exit_gate_node = exit_gate

	_add_box(exit_gate, Vector3(8.0, 4.4, 0.35), mat_burnt_metal, Vector3.ZERO)
	for gi in range(7):
		_add_cyl(exit_gate, 4.4, 0.06, 0.06, mat_steel_beam, Vector3(-3.0 + float(gi) * 1.0, 0.0, 0.0))

	var exit_col := CollisionShape3D.new()
	var exit_box := BoxShape3D.new()
	exit_box.size = Vector3(8.0, 4.4, 0.6)
	exit_col.shape = exit_box
	exit_col.position = Vector3(0.0, 2.2, -21.5)
	exit_col.disabled = false
	body.add_child(exit_col)
	root.exit_gate_col = exit_col

	var gate_switch := Node3D.new()
	gate_switch.name = "ExitGateSwitch"
	gate_switch.position = Vector3(4.8, 1.2, -20.6)
	gate_switch.add_to_group("interactive")
	gate_switch.set_meta("prompt_text", "ОТКРЫТЬ ВОРОТА АВАНПОСТА [E]")
	gate_switch.set_meta("requires_hold", true)
	gate_switch.set_meta("hold_duration", 2.0)
	root.exit_gate_trigger = gate_switch

	_add_collidable_box(body, root, Vector3(0.8, 1.4, 0.6), mat_steel_beam, Vector3(4.8, 0.7, -20.6))
	_add_box(gate_switch, Vector3(0.2, 0.6, 0.2), mat_emergency_red, Vector3(0.0, 0.35, 0.0), Vector3(deg_to_rad(30.0), 0.0, 0.0))

	var sw_script := GDScript.new()
	sw_script.source_code = """
extends Node3D

func on_interact_completed(player: Node) -> void:
	var camp := get_parent() as OutpostCamp3D
	if camp:
		camp.open_exit_gate_by_player(player)
"""
	sw_script.reload()
	gate_switch.set_script(sw_script)
	root.add_child(gate_switch)

	# --- 4. ЦЕНТРАЛЬНЫЙ КОСТЁР И ОАЗИСНАЯ ВЫШКА ---
	var fire_center := Vector3(-4.5, 0.0, 1.5)
	_spawn_outpost_glb(root, "outpost_campfire_pit.glb", fire_center, 0.0)
	_add_fire_fx(root, fire_center + Vector3(0.0, 0.35, 0.0), 0.45)
	_add_dungeon_fog(root, Vector3(7.0, 3.5, 7.0), fire_center + Vector3(0.0, 1.6, 0.0), Color(0.95, 0.72, 0.46), 0.032, Color(0.25, 0.12, 0.04))

	var fire_light := OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.58, 0.18)
	fire_light.light_energy = 3.2
	fire_light.omni_range = 16.0
	fire_light.shadow_enabled = false
	fire_light.distance_fade_enabled = true
	fire_light.position = fire_center + Vector3(0.0, 1.1, 0.0)
	root.add_child(fire_light)

	for bz in [-2.0, 2.0]:
		var b_col := CollisionShape3D.new()
		var b_box := BoxShape3D.new()
		b_box.size = Vector3(2.4, 0.45, 0.65)
		b_col.shape = b_box
		b_col.position = fire_center + Vector3(0.0, 0.22, bz)
		body.add_child(b_col)

	var water_pos := Vector3(-9.2, 0.0, 9.5)
	_spawn_outpost_glb(root, "outpost_water_tower.glb", water_pos, 0.0)
	var wt_col := CollisionShape3D.new()
	var wt_box := BoxShape3D.new()
	wt_box.size = Vector3(2.8, 3.8, 2.8)
	wt_col.shape = wt_box
	wt_col.position = water_pos + Vector3(0.0, 1.9, 0.0)
	body.add_child(wt_col)

	var palm1 := PropModels3D.create_palm_tree(6.2, 0.16)
	palm1.position = water_pos + Vector3(-2.6, 0.0, 3.4)
	root.add_child(palm1)

	var palm2 := PropModels3D.create_palm_tree(5.2, -0.18)
	palm2.position = water_pos + Vector3(3.4, 0.0, 2.6)
	root.add_child(palm2)

	var cactus_camp := PropModels3D.create_cactus_detailed()
	cactus_camp.position = Vector3(-12.2, 0.0, 3.5)
	root.add_child(cactus_camp)

	# --- 5. ШАТЁР ТОРГОВЦА ФАРИДА ---
	var trader_pos := Vector3(-8.8, 0.0, -4.5)
	_spawn_outpost_glb(root, "outpost_bazaar_tent.glb", trader_pos, 0.0)
	var tc_col := CollisionShape3D.new()
	var tc_box := BoxShape3D.new()
	tc_box.size = Vector3(3.9, 0.95, 1.0)
	tc_col.shape = tc_box
	tc_col.position = trader_pos + Vector3(0.0, 0.47, 1.4)
	body.add_child(tc_col)

	var p_gun := PropModels3D.create_pistol_prop()
	p_gun.position = trader_pos + Vector3(-0.4, 0.98, 1.38)
	p_gun.rotation.y = deg_to_rad(30.0)
	root.add_child(p_gun)

	var p_ammo := PropModels3D.create_ammo_crate_open()
	p_ammo.position = trader_pos + Vector3(-1.3, 0.96, 1.35)
	p_ammo.scale = Vector3(0.65, 0.65, 0.65)
	root.add_child(p_ammo)

	var tech_salvage := PropModels3D.create_tech_salvage_pile()
	tech_salvage.position = trader_pos + Vector3(1.2, 0.0, -0.6)
	root.add_child(tech_salvage)

	var trader_lamp := OmniLight3D.new()
	trader_lamp.light_color = Color(1.0, 0.88, 0.55)
	trader_lamp.light_energy = 3.0
	trader_lamp.omni_range = 10.0
	trader_lamp.shadow_enabled = false
	trader_lamp.distance_fade_enabled = true
	trader_lamp.position = trader_pos + Vector3(0.0, 2.55, 1.2)
	root.add_child(trader_lamp)

	var npc_trader := _create_interactive_npc(
		0,
		"Торговец Фарид",
		"ПОГОВОРИТЬ С ТОРГОВЦЕМ ФАРИДОМ [E]",
		trader_pos + Vector3(0.0, 0.0, 2.4),
		deg_to_rad(-65.0)
	)
	root.add_child(npc_trader)

	# --- 6. МАСТЕРСКАЯ ОРУЖЕЙНИКА ГАССАНА ---
	var mechanic_pos := Vector3(8.5, 0.0, -3.5)
	_spawn_outpost_glb(root, "outpost_workshop.glb", mechanic_pos, 0.0)
	if DisplayServer.get_name() != "headless":
		var gen_strm := SfxBank.get_loop("generator_loop")
		if gen_strm:
			var gen_audio := AudioStreamPlayer3D.new()
			gen_audio.name = "WorkshopGeneratorAudio"
			gen_audio.stream = gen_strm
			gen_audio.max_distance = 15.0
			gen_audio.unit_size = 3.0
			gen_audio.volume_db = -16.0
			gen_audio.autoplay = true
			gen_audio.position = mechanic_pos + Vector3(2.2, 0.8, 0.0)
			root.add_child(gen_audio)
	var mc_col := CollisionShape3D.new()
	var mc_box := BoxShape3D.new()
	mc_box.size = Vector3(3.6, 0.95, 1.1)
	mc_col.shape = mc_box
	mc_col.position = mechanic_pos + Vector3(0.0, 0.47, 1.5)
	body.add_child(mc_col)

	var mw_col := CollisionShape3D.new()
	var mw_box := BoxShape3D.new()
	mw_box.size = Vector3(0.3, 3.6, 5.6)
	mw_col.shape = mw_box
	mw_col.position = mechanic_pos + Vector3(2.4, 1.8, 0.0)
	body.add_child(mw_col)

	var cyb_bench := PropModels3D.create_skull_cyborg()
	cyb_bench.position = mechanic_pos + Vector3(-0.5, 0.96, 1.45)
	cyb_bench.scale = Vector3(0.85, 0.85, 0.85)
	cyb_bench.rotation.y = deg_to_rad(-25.0)
	root.add_child(cyb_bench)

	var mech_pistol := PropModels3D.create_pistol_prop()
	mech_pistol.position = mechanic_pos + Vector3(0.6, 0.96, 1.48)
	mech_pistol.rotation.y = deg_to_rad(40.0)
	root.add_child(mech_pistol)

	var tires1 := PropModels3D.create_tire_stack(4)
	tires1.position = mechanic_pos + Vector3(-1.8, 0.0, -2.2)
	root.add_child(tires1)

	var tires2 := PropModels3D.create_tire_stack(3)
	tires2.position = mechanic_pos + Vector3(1.8, 0.0, 2.0)
	root.add_child(tires2)

	var drum1 := PropModels3D.create_oil_drum("red")
	drum1.position = mechanic_pos + Vector3(-1.8, 0.0, -0.8)
	root.add_child(drum1)

	var drum2 := PropModels3D.create_oil_drum("hazard")
	drum2.position = mechanic_pos + Vector3(-1.2, 0.0, -1.2)
	root.add_child(drum2)

	var drum3 := PropModels3D.create_oil_drum("toxic")
	drum3.position = mechanic_pos + Vector3(1.8, 0.0, -0.6)
	root.add_child(drum3)

	var mech_lamp := OmniLight3D.new()
	mech_lamp.light_color = Color(0.85, 0.95, 1.0)
	mech_lamp.light_energy = 2.6
	mech_lamp.omni_range = 10.0
	mech_lamp.shadow_enabled = false
	mech_lamp.distance_fade_enabled = true
	mech_lamp.position = mechanic_pos + Vector3(0.0, 2.8, 1.2)
	root.add_child(mech_lamp)

	var npc_mechanic := _create_interactive_npc(
		1,
		"Оружейник Гассан",
		"УЛУЧШИТЬ КАРАВАН И ОРУЖИЕ У МАСТЕРА [E]",
		mechanic_pos + Vector3(0.0, 0.0, 2.6),
		deg_to_rad(65.0)
	)
	root.add_child(npc_mechanic)

	# --- 7. ШТАБ КАПИТАНА БАШИРА ---
	var commander_pos := Vector3(8.2, 0.0, 10.5)
	_spawn_outpost_glb(root, "outpost_command_post.glb", commander_pos, 0.0)
	var cmd_pad_col := CollisionShape3D.new()
	var cmd_pad_box := BoxShape3D.new()
	cmd_pad_box.size = Vector3(5.3, 0.24, 5.9)
	cmd_pad_col.shape = cmd_pad_box
	cmd_pad_col.position = commander_pos + Vector3(0.0, 0.12, 0.0)
	body.add_child(cmd_pad_col)

	var cmd_tbl_col := CollisionShape3D.new()
	var cmd_tbl_box := BoxShape3D.new()
	cmd_tbl_box.size = Vector3(2.4, 0.85, 1.6)
	cmd_tbl_col.shape = cmd_tbl_box
	cmd_tbl_col.position = commander_pos + Vector3(0.0, 0.24 + 0.425, 0.6)
	body.add_child(cmd_tbl_col)

	var mast_pos := commander_pos + Vector3(2.2, 0.0, -2.4)
	var beacon_light := OmniLight3D.new()
	beacon_light.light_color = Color(1.0, 0.2, 0.15)
	beacon_light.light_energy = 2.6
	beacon_light.omni_range = 14.0
	beacon_light.shadow_enabled = false
	beacon_light.distance_fade_enabled = true
	beacon_light.position = mast_pos + Vector3(0.0, 7.7, 0.0)
	root.add_child(beacon_light)

	var sky_beam := MeshInstance3D.new()
	sky_beam.name = "OutpostHorizonBeacon"
	var beam_c := CylinderMesh.new()
	beam_c.top_radius = 1.6
	beam_c.bottom_radius = 0.22
	beam_c.height = 22.0
	beam_c.radial_segments = 12
	sky_beam.mesh = beam_c
	sky_beam.position = mast_pos + Vector3(0.0, 18.6, 0.0)
	sky_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky_beam.visibility_range_end = 420.0
	var b_mat := StandardMaterial3D.new()
	b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	b_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b_mat.albedo_color = Color(1.0, 0.58, 0.18, 0.14)
	sky_beam.material_override = b_mat
	root.add_child(sky_beam)

	var c_gun := PropModels3D.create_pistol_prop()
	c_gun.position = commander_pos + Vector3(0.5, 0.24 + 0.87, 0.7)
	c_gun.rotation.y = deg_to_rad(-25.0)
	root.add_child(c_gun)

	var c_casings := PropModels3D.create_spent_casings_pile(0.55)
	c_casings.position = commander_pos + Vector3(-1.8, 0.24 + 0.02, 2.2)
	root.add_child(c_casings)

	var cmd_lamp := OmniLight3D.new()
	cmd_lamp.light_color = Color(1.0, 0.90, 0.70)
	cmd_lamp.light_energy = 2.4
	cmd_lamp.omni_range = 9.0
	cmd_lamp.shadow_enabled = false
	cmd_lamp.distance_fade_enabled = true
	cmd_lamp.position = commander_pos + Vector3(0.0, 2.2, 0.6)
	root.add_child(cmd_lamp)

	var npc_commander := _create_interactive_npc(
		2,
		"Капитан Башир",
		"ВЗЯТЬ ЗАДАНИЕ У КАПИТАНА БАШИРА [E]",
		commander_pos + Vector3(0.0, 0.24, 1.8),
		deg_to_rad(45.0)
	)
	root.add_child(npc_commander)

	var lamp1 := OmniLight3D.new()
	lamp1.light_color = Color(1.0, 0.88, 0.65)
	lamp1.light_energy = 2.2
	lamp1.omni_range = 18.0
	lamp1.shadow_enabled = false
	lamp1.distance_fade_enabled = true
	lamp1.position = Vector3(0.0, 4.2, 0.0)
	root.add_child(lamp1)

	return root

static func _create_interactive_npc(npc_type: int, npc_name: String, prompt_text: String, pos: Vector3, rot_y: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = "NPC_%s" % npc_name.replace(" ", "_")
	holder.position = pos
	holder.rotation.y = rot_y

	# 3D Модель NPC
	var model: Node3D = CampNPC3DClass.new()
	model.set("npc_type", npc_type)
	model.set("npc_name", npc_name)
	holder.add_child(model)

	# Настройка интерактивной группы и метаданных
	holder.add_to_group("interactive")
	holder.set_meta("prompt_text", prompt_text)
	holder.set_meta("requires_hold", false)
	holder.set_meta("npc_type", npc_type)
	holder.set_meta("npc_name", npc_name)

	# Скрипт взаимодействия: открывает диалоговый UI у игрока
	var npc_script := GDScript.new()
	npc_script.source_code = """
extends Node3D

func on_interact(player: Node) -> void:
	var n_type: int = int(get_meta("npc_type", 0))
	var n_name: String = str(get_meta("npc_name", "Житель лагеря"))
	if player and player.has_method("open_camp_dialogue"):
		player.open_camp_dialogue(n_type, n_name)
"""
	npc_script.reload()
	holder.set_script(npc_script)

	return holder

# =========================================================================
# ВСПОМОГАТЕЛЬНЫЕ МЕШ-ФУНКЦИИ И АТМОСФЕРНЫЕ ЭФФЕКТЫ
# =========================================================================

static func _add_dungeon_fog(parent: Node3D, sz: Vector3, pos: Vector3, albedo: Color, density: float, emission: Color = Color.BLACK) -> FogVolume:
	var fv := FogVolume.new()
	fv.name = "DungeonFog"
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = sz
	fv.position = pos
	var fm := FogMaterial.new()
	fm.density = density
	fm.albedo = albedo
	fm.emission = emission
	fm.edge_fade = 0.45
	fv.material = fm
	parent.add_child(fv)
	return fv

static func _add_fire_fx(parent: Node3D, pos: Vector3, radius: float = 0.35) -> void:
	var embers := GPUParticles3D.new()
	embers.name = "FireEmbers"
	embers.amount = 14
	embers.lifetime = 1.4
	embers.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 5.5, 5.0))
	var e_pmat := ParticleProcessMaterial.new()
	e_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	e_pmat.emission_sphere_radius = radius
	e_pmat.direction = Vector3(0.0, 1.0, 0.0)
	e_pmat.spread = 22.0
	e_pmat.initial_velocity_min = 0.8
	e_pmat.initial_velocity_max = 2.2
	e_pmat.gravity = Vector3(0.0, 0.45, 0.0)
	embers.process_material = e_pmat
	var em := SphereMesh.new()
	em.radius = 0.018
	em.height = 0.036
	var e_mat := StandardMaterial3D.new()
	e_mat.albedo_color = Color(1.0, 0.62, 0.14)
	e_mat.emission_enabled = true
	e_mat.emission = Color(1.0, 0.45, 0.08)
	e_mat.emission_energy_multiplier = 3.5
	em.material = e_mat
	embers.draw_pass_1 = em
	embers.position = pos
	parent.add_child(embers)

	var puff_tex: Texture2D = null
	if parent.is_inside_tree():
		var s_fx := parent.get_node_or_null("/root/SandEffects")
		if s_fx:
			puff_tex = s_fx.get("tex_sand_puff")
	var smoke := GPUParticles3D.new()
	smoke.name = "FireSmoke"
	smoke.amount = 10
	smoke.lifetime = 2.0
	smoke.visibility_aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 6.5, 6.0))
	var sm_pmat := ParticleProcessMaterial.new()
	sm_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sm_pmat.emission_sphere_radius = radius * 0.8
	sm_pmat.direction = Vector3(0.0, 1.0, 0.0)
	sm_pmat.spread = 18.0
	sm_pmat.initial_velocity_min = 0.6
	sm_pmat.initial_velocity_max = 1.4
	sm_pmat.gravity = Vector3(0.0, 0.35, 0.0)
	sm_pmat.scale_min = 0.7
	sm_pmat.scale_max = 1.8
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.22, 0.20, 0.19, 0.38), Color(0.16, 0.15, 0.15, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	sm_pmat.color_ramp = ramp
	smoke.process_material = sm_pmat
	var sm_mat := StandardMaterial3D.new()
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_mat.vertex_color_use_as_albedo = true
	if puff_tex:
		sm_mat.albedo_texture = puff_tex
	sm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm_mat.billboard_keep_scale = true
	var qm := QuadMesh.new()
	qm.size = Vector2(0.85, 0.85)
	qm.material = sm_mat
	smoke.draw_pass_1 = qm
	smoke.position = pos + Vector3(0.0, 0.25, 0.0)
	parent.add_child(smoke)

	if DisplayServer.get_name() != "headless":
		var fire_strm := SfxBank.get_loop("campfire_loop")
		if fire_strm:
			var fire_audio := AudioStreamPlayer3D.new()
			fire_audio.name = "CampfireAudio"
			fire_audio.stream = fire_strm
			fire_audio.max_distance = 16.0
			fire_audio.unit_size = 3.5
			fire_audio.volume_db = -10.0
			fire_audio.autoplay = true
			fire_audio.position = pos
			parent.add_child(fire_audio)

static func _add_electrical_sparks_fx(parent: Node3D, pos: Vector3) -> void:
	var sp := GPUParticles3D.new()
	sp.name = "ElectricalSparks"
	sp.amount = 10
	sp.lifetime = 0.55
	sp.explosiveness = 0.75
	sp.randomness = 0.6
	sp.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
	var s_pmat := ParticleProcessMaterial.new()
	s_pmat.direction = Vector3(0.0, 0.6, 0.8).normalized()
	s_pmat.spread = 65.0
	s_pmat.initial_velocity_min = 2.0
	s_pmat.initial_velocity_max = 5.2
	s_pmat.gravity = Vector3(0.0, -11.0, 0.0)
	sp.process_material = s_pmat
	var sm := SphereMesh.new()
	sm.radius = 0.016
	sm.height = 0.032
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.75, 0.92, 1.0)
	s_mat.emission_enabled = true
	s_mat.emission = Color(0.65, 0.88, 1.0)
	s_mat.emission_energy_multiplier = 4.5
	sm.material = s_mat
	sp.draw_pass_1 = sm
	sp.position = pos
	parent.add_child(sp)

static func _add_box(parent: Node3D, sz: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	box.material = mat
	mi.mesh = box
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _add_cyl(parent: Node3D, height: float, top_r: float, bot_r: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, radial_segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = height
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.radial_segments = radial_segments
	cyl.material = mat
	mi.mesh = cyl
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _add_sphere(parent: Node3D, radius: float, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.material = mat
	mi.mesh = sph
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _add_collidable_box(body: StaticBody3D, parent_visual: Node3D, sz: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := _add_box(parent_visual, sz, mat, pos, rot)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	col.shape = box
	col.position = pos
	col.rotation = rot
	body.add_child(col)
	return mi

static func _add_collidable_cyl(body: StaticBody3D, parent_visual: Node3D, height: float, top_r: float, bot_r: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, radial_segments: int = 16) -> MeshInstance3D:
	var mi := _add_cyl(parent_visual, height, top_r, bot_r, mat, pos, rot, radial_segments)
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.height = height
	cyl.radius = maxf(top_r, bot_r)
	col.shape = cyl
	col.position = pos
	col.rotation = rot
	body.add_child(col)
	return mi

# =========================================================================
# 11. СТАНЦИЯ РЛС «ЗАР-9» (RADAR TOWER RUINS)
# =========================================================================
static func create_radar_tower_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "RadarTowerRuins"
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	root.add_child(body)

	# Бетонная платформа и аппаратная будка
	_add_collidable_box(body, root, Vector3(9.5, 0.45, 9.5), mat_concrete, Vector3(0.0, 0.22, 0.0))
	_add_collidable_box(body, root, Vector3(3.4, 2.5, 3.0), mat_military_green, Vector3(-2.4, 1.45, 2.0))
	_add_box(root, Vector3(3.6, 0.16, 3.2), mat_metal_rusty, Vector3(-2.4, 2.75, 2.0))
	# Консоль и мигающий монитор внутри/снаружи будки
	_add_collidable_box(body, root, Vector3(1.4, 1.0, 0.7), mat_steel_beam, Vector3(-2.4, 0.95, 0.15))
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(1.0, 0.18, 0.12)
	led_mat.emission_enabled = true
	led_mat.emission = Color(1.0, 0.16, 0.10)
	led_mat.emission_energy_multiplier = 3.8
	_add_box(root, Vector3(0.45, 0.28, 0.06), led_mat, Vector3(-2.4, 1.65, 0.48))

	# Накренившаяся решётчатая башня РЛС (4 стойки + перекладины)
	var tower := Node3D.new()
	tower.position = Vector3(1.8, 0.45, -1.2)
	tower.rotation = Vector3(deg_to_rad(5.5), deg_to_rad(18.0), deg_to_rad(-4.0))
	root.add_child(tower)
	for lx in [-0.75, 0.75]:
		for lz in [-0.75, 0.75]:
			_add_collidable_cyl(body, tower, 9.2, 0.10, 0.15, mat_metal_rusty, Vector3(lx, 4.6, lz), Vector3.ZERO, 8)
	for hy in [2.0, 4.2, 6.4, 8.6]:
		_add_box(tower, Vector3(1.65, 0.12, 0.12), mat_steel_beam, Vector3(0.0, hy, -0.75))
		_add_box(tower, Vector3(1.65, 0.12, 0.12), mat_steel_beam, Vector3(0.0, hy, 0.75))
		_add_box(tower, Vector3(0.12, 0.12, 1.65), mat_steel_beam, Vector3(-0.75, hy, 0.0))
		_add_box(tower, Vector3(0.12, 0.12, 1.65), mat_steel_beam, Vector3(0.75, hy, 0.0))

	# Параболическая антенна и красный HDR-маяк на вершине
	var dish := _add_cyl(tower, 0.24, 1.75, 0.45, mat_steel_beam, Vector3(0.0, 9.4, 0.35), Vector3(deg_to_rad(58.0), 0.0, 0.0), 16)
	_add_cyl(dish, 1.1, 0.05, 0.08, mat_metal_rusty, Vector3(0.0, 0.55, 0.0), Vector3.ZERO, 8)
	_add_sphere(tower, 0.18, led_mat, Vector3(0.0, 10.6, 0.0))

	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1.0, 0.20, 0.12)
	beacon.light_energy = 2.6
	beacon.omni_range = 10.0
	beacon.shadow_enabled = false
	beacon.distance_fade_enabled = true
	beacon.position = Vector3(1.8, 10.8, -1.2)
	root.add_child(beacon)

	_add_dungeon_fog(root, Vector3(9.0, 4.0, 9.0), Vector3(0.0, 2.0, 0.0), Color(0.76, 0.62, 0.48), 0.045)
	return root

# =========================================================================
# 12. РАЗГРОМЛЕННЫЙ КАРАВАН (CONVOY AMBUSH RUINS)
# =========================================================================
static func create_convoy_ambush_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "ConvoyAmbushRuins"
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	root.add_child(body)

	# Перевёрнутый обгоревший каркас повозки
	var wreck := Node3D.new()
	wreck.position = Vector3(-0.6, 0.55, 0.0)
	wreck.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(22.0), deg_to_rad(118.0))
	root.add_child(wreck)
	_add_collidable_box(body, wreck, Vector3(2.2, 0.22, 4.2), mat_burnt_metal, Vector3(0.0, 0.0, 0.0))
	_add_collidable_box(body, wreck, Vector3(0.18, 1.1, 4.0), mat_beam_wood, Vector3(-1.05, 0.6, 0.0))
	_add_collidable_box(body, wreck, Vector3(0.18, 1.1, 4.0), mat_beam_wood, Vector3(1.05, 0.6, 0.0))
	for wx in [-1.2, 1.2]:
		for wz in [-1.4, 1.4]:
			_add_cyl(wreck, 0.22, 0.55, 0.55, mat_burnt_metal, Vector3(wx, -0.25, wz), Vector3(0.0, 0.0, PI * 0.5), 12)

	# Разбросанные деревянные ящики и взрывная бочка
	_add_collidable_box(body, root, Vector3(1.1, 0.65, 0.85), mat_beam_wood, Vector3(2.4, 0.32, 1.5), Vector3(0.0, 0.4, 0.0))
	_add_collidable_box(body, root, Vector3(0.85, 0.55, 0.85), mat_cardboard, Vector3(-2.8, 0.28, -1.6), Vector3(0.0, -0.5, 0.0))
	var drum := PropModels3D.create_oil_drum("red")
	drum.position = Vector3(2.9, 0.0, -1.2)
	make_barrel_explosive(drum, 25)
	root.add_child(drum)

	# Очаг огня с высоким дымовым шлейфом-ориентиром
	_add_fire_fx(root, Vector3(-0.2, 0.35, 0.4), 0.45)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.48, 0.14)
	fl.light_energy = 2.8
	fl.omni_range = 9.0
	fl.shadow_enabled = false
	fl.distance_fade_enabled = true
	fl.position = Vector3(-0.2, 1.4, 0.4)
	root.add_child(fl)
	return root

# =========================================================================
# 13. СОЛНЕЧНАЯ ЭЛЕКТРОСТАНЦИЯ (SOLAR FARM RUINS)
# =========================================================================
static func create_solar_farm_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "SolarFarmRuins"
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	root.add_child(body)

	var mat_panel := StandardMaterial3D.new()
	mat_panel.albedo_color = Color(0.08, 0.14, 0.26)
	mat_panel.metallic = 0.72
	mat_panel.roughness = 0.28

	for row_z in [-3.4, 0.6]:
		for col_x in [-3.2, 0.0, 3.2]:
			var tilt := deg_to_rad(28.0) if (int(col_x) != 0) else deg_to_rad(14.0)
			_add_collidable_cyl(body, root, 1.5, 0.10, 0.12, mat_metal_rusty, Vector3(col_x, 0.75, row_z), Vector3.ZERO, 8)
			_add_collidable_box(body, root, Vector3(2.4, 0.10, 1.6), mat_steel_beam, Vector3(col_x, 1.45, row_z), Vector3(tilt, 0.0, 0.0))
			_add_box(root, Vector3(2.2, 0.04, 1.42), mat_panel, Vector3(col_x, 1.51, row_z), Vector3(tilt, 0.0, 0.0))

	# Трансформаторная будка
	_add_collidable_box(body, root, Vector3(2.6, 2.2, 2.0), mat_concrete, Vector3(-4.5, 1.1, 3.8))
	var arc_mat := StandardMaterial3D.new()
	arc_mat.albedo_color = Color(0.25, 0.85, 1.0)
	arc_mat.emission_enabled = true
	arc_mat.emission = Color(0.20, 0.82, 1.0)
	arc_mat.emission_energy_multiplier = 3.2
	_add_box(root, Vector3(0.45, 0.45, 0.08), arc_mat, Vector3(-4.5, 1.35, 2.78))
	var tl := OmniLight3D.new()
	tl.light_color = Color(0.28, 0.82, 1.0)
	tl.light_energy = 1.8
	tl.omni_range = 6.5
	tl.shadow_enabled = false
	tl.distance_fade_enabled = true
	tl.position = Vector3(-4.5, 1.6, 2.5)
	root.add_child(tl)
	return root

# =========================================================================
# 14. ЗАКОНСЕРВИРОВАННАЯ РАКЕТНАЯ ШАХТА (MISSILE SILO RUINS)
# =========================================================================
static func create_missile_silo_ruins() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "MissileSiloRuins"
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	root.add_child(body)

	# Восьмиугольное бетонное кольцо вокруг шахты
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0)
		var seg_pos := Vector3(cos(a) * 4.2, 0.75, sin(a) * 4.2)
		_add_collidable_box(body, root, Vector3(3.6, 1.5, 1.2), mat_concrete, seg_pos, Vector3(0.0, -a + PI * 0.5, 0.0))

	# Приоткрытая тяжёлая бронестворка шахты
	_add_collidable_box(body, root, Vector3(6.8, 0.45, 4.4), mat_metal_rusty, Vector3(1.6, 1.65, 0.0), Vector3(0.0, 0.0, deg_to_rad(-24.0)))
	# Тёмный зев шахты внизу
	_add_cyl(root, 0.3, 3.6, 3.6, mat_burnt_metal, Vector3(0.0, 0.12, 0.0), Vector3.ZERO, 16)
	# Предупреждающий оранжевый прожектор
	var warn_mat := StandardMaterial3D.new()
	warn_mat.albedo_color = Color(1.0, 0.55, 0.12)
	warn_mat.emission_enabled = true
	warn_mat.emission = Color(1.0, 0.45, 0.08)
	warn_mat.emission_energy_multiplier = 3.6
	_add_box(root, Vector3(0.35, 0.25, 0.35), warn_mat, Vector3(-3.8, 1.65, 1.5))
	var sl := OmniLight3D.new()
	sl.light_color = Color(1.0, 0.55, 0.15)
	sl.light_energy = 2.4
	sl.omni_range = 8.5
	sl.shadow_enabled = false
	sl.distance_fade_enabled = true
	sl.position = Vector3(-3.8, 2.0, 1.5)
	root.add_child(sl)

	_add_dungeon_fog(root, Vector3(7.5, 3.5, 7.5), Vector3(0.0, 1.6, 0.0), Color(0.65, 0.58, 0.46), 0.075)
	return root

static func _add_invisible_box_col(body: StaticBody3D, sz: Vector3, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	col.shape = box
	col.position = pos
	col.rotation = rot
	body.add_child(col)

static func _attach_dungeon_glb(root: Node3D, glb_path: String, use_trimesh_collision: bool = true) -> Node3D:
	if not ResourceLoader.exists(glb_path):
		push_warning("Dungeon GLB not found: " + glb_path)
		return null
	var packed := load(glb_path) as PackedScene
	if not packed:
		push_warning("Failed to load Dungeon GLB: " + glb_path)
		return null
	var inst := packed.instantiate() as Node3D
	if not inst:
		return null
	inst.name = "DungeonModelGLB"
	root.add_child(inst)
	_apply_glb_meshes_recursive(inst, use_trimesh_collision)
	return inst

static func _apply_glb_meshes_recursive(node: Node, use_trimesh: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if use_trimesh and not mi.name.begins_with("DECOR_") and not mi.name.begins_with("FX_") and mi.mesh:
			mi.create_trimesh_collision()
			for c in mi.get_children():
				if c is StaticBody3D:
					(c as StaticBody3D).collision_layer = 1
					(c as StaticBody3D).collision_mask = 1
	for child in node.get_children():
		_apply_glb_meshes_recursive(child, use_trimesh)
