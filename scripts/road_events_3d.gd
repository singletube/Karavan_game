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

# =========================================================================
# 1. ДОРОЖНАЯ БАРРИКАДА С БОЧКАМИ (ROAD BARRICADE)
# =========================================================================
static func create_road_barricade() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "RoadBarricade"
	root.add_to_group("road_obstacle")
	root.add_to_group("interactive")

	# Параметры интерактивности
	root.set_meta("prompt_text", "РАЗОБРАТЬ ЗАВАЛ (Удерживайте [E])")
	root.set_meta("requires_hold", true)
	root.set_meta("hold_duration", 2.2)
	root.set_meta("health", 45) # Можно также взорвать/расстрелять

	# Скрипт-обработчик взаимодействия и взрыва
	var script_code := """
extends Node3D

var health: int = 45
var is_cleared: bool = false
var snd_explosion: AudioStream = preload("res://assets/audio/explosion.wav")

func on_interact_completed(player: Node) -> void:
	if is_cleared:
		return
	var obst_id: String = str(get_meta("obstacle_id", ""))
	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_clear_obstacle") and not obst_id.is_empty():
		net_mgr.request_clear_obstacle(obst_id, false)
	else:
		clear_local(false)

func hitscan_hit(damage: float, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(int(damage))

func projectile_hit(damage: float, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(int(damage))

func take_damage(amt: int, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	if is_cleared:
		return
	health -= amt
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
		# Звук мощного взрыва
		var ap := AudioStreamPlayer3D.new()
		ap.stream = snd_explosion
		ap.pitch_scale = randf_range(0.9, 1.1)
		ap.max_distance = 60.0
		get_parent().add_child(ap)
		ap.global_position = global_position
		ap.play()
		ap.finished.connect(ap.queue_free)

		# Сноп огня и искр
		_spawn_explosion_fx()

		# Урон всем врагам вокруг от взрыва бочек (радиус 7.5м, урон 130)
		var enemies := get_tree().get_nodes_in_group("Enemies")
		for e in enemies:
			if is_instance_valid(e) and e is CharacterBody3D:
				var dist: float = global_position.distance_to(e.global_position)
				if dist <= 7.5:
					var falloff: float = 1.0 - (dist / 7.5)
					var dmg: int = int(130.0 * falloff)
					if e.has_method("take_damage"):
						e.take_damage(dmg, (e.global_position - global_position).normalized(), global_position, "Explosion")

		# Уведомление игрокам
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

func _spawn_explosion_fx() -> void:
	var s_fx := get_node_or_null("/root/SandEffects")
	if s_fx and s_fx.has_method("add_explosion_crater"):
		s_fx.add_explosion_crater(global_position)
	var puff_tex: Texture2D = s_fx.get("tex_sand_puff") if s_fx else null

	var p := GPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = 42
	p.lifetime = 1.1
	p.visibility_aabb = AABB(Vector3(-5.0, -3.0, -5.0), Vector3(10.0, 10.0, 10.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3.UP
	pmat.spread = 82.0
	pmat.initial_velocity_min = 6.5
	pmat.initial_velocity_max = 14.5
	pmat.gravity = Vector3(0.0, -10.5, 0.0)
	p.process_material = pmat

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.50, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.35, 0.05)
	mat.emission_energy_multiplier = 4.2
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	sphere.material = mat
	p.draw_pass_1 = sphere

	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(func(): if is_instance_valid(p): p.queue_free())

	if puff_tex:
		var sm := GPUParticles3D.new()
		sm.emitting = false
		sm.one_shot = true
		sm.explosiveness = 0.9
		sm.amount = 18
		sm.lifetime = 1.8
		sm.visibility_aabb = AABB(Vector3(-6.0, -3.0, -6.0), Vector3(12.0, 12.0, 12.0))
		var sm_pmat := ParticleProcessMaterial.new()
		sm_pmat.direction = Vector3.UP
		sm_pmat.spread = 45.0
		sm_pmat.initial_velocity_min = 2.0
		sm_pmat.initial_velocity_max = 5.5
		sm_pmat.gravity = Vector3(0.0, 1.4, 0.0)
		sm_pmat.scale_min = 1.4
		sm_pmat.scale_max = 3.2
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0.08, 0.07, 0.06, 0.85), Color(0.14, 0.13, 0.12, 0.0)])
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
		qm.size = Vector2(1.5, 1.5)
		qm.material = sm_mat
		sm.draw_pass_1 = qm
		get_parent().add_child(sm)
		sm.global_position = global_position + Vector3(0.0, 0.9, 0.0)
		sm.emitting = true
		get_tree().create_timer(2.1).timeout.connect(func(): if is_instance_valid(sm): sm.queue_free())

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
	col_body.add_to_group("Enemies") # Чтобы принимать попадания пуль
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

	# Коллизия преграды поперек дороги
	var col_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(6.6, 1.35, 1.45)
	col_shape.shape = box_shape
	col_shape.position = Vector3(0.0, 0.68, 0.0)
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

	# Ремонт каравана (+150 HP) и снижение угрозы штурма (-30%) на сервере или локально
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		var ws = get_tree().get_first_node_in_group("wave_spawner")
		if ws and ws.has_method("reduce_threat"):
			ws.reduce_threat(30.0)
		var caravan = get_tree().get_first_node_in_group("caravan")
		if caravan and is_instance_valid(caravan) and not caravan.get("is_destroyed"):
			var cur_hp: int = int(caravan.get("health"))
			var max_hp: int = int(caravan.get("MAX_HEALTH"))
			caravan.health = mini(max_hp, cur_hp + 150)
			if caravan.has_signal("health_changed"):
				caravan.health_changed.emit(caravan.health, max_hp)
			if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				caravan.sync_caravan_state.rpc(caravan.global_position, caravan.health, caravan.is_blocked, caravan.is_destroyed, caravan.walk_phase)

	# Пополнение здоровья и патронов игроку, открывшему ящик, и уведомление остальным
	var my_id: int = 1
	if multiplayer.has_multiplayer_peer():
		my_id = multiplayer.get_unique_id()

	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if is_instance_valid(p):
			var pid: int = p.name.to_int() if p.name.is_valid_int() else 1
			if pid == looter_peer_id:
				p.health = 100
				if p.has_signal("health_changed"):
					p.health_changed.emit(100)
				var wm = p.get_node_or_null("WeaponManager")
				if wm and wm.get("ammo_manager"):
					var am = wm.ammo_manager
					if am.get("ammo_dict") and am.get("max_nb_per_ammo_dict"):
						for a_type in am.max_nb_per_ammo_dict:
							am.ammo_dict[a_type] = am.max_nb_per_ammo_dict[a_type]
				if p.has_method("notify_hud"):
					p.notify_hud("+150 ХП КАРАВАНА · БОЕЗАПАС ПОПОЛНЕН!", Color(0.25, 1.0, 0.45))
			elif pid == my_id:
				if p.has_method("notify_hud"):
					p.notify_hud("НАПАРНИК НАШЕЛ ПРИПАСЫ! КАРАВАН ОТРЕМОНТИРОВАН", Color(0.3, 0.85, 1.0))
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
# 4. АВТОЗАВАЛ ИЗ РАЗБИТЫХ МАШИН (WRECK BLOCKADE)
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
	root.set_meta("health", 65)

	var script_code := """
extends Node3D

var health: int = 65
var is_cleared: bool = false
var snd_explosion: AudioStream = preload("res://assets/audio/explosion.wav")

func on_interact_completed(player: Node) -> void:
	if is_cleared:
		return
	var obst_id: String = str(get_meta("obstacle_id", ""))
	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_clear_obstacle") and not obst_id.is_empty():
		net_mgr.request_clear_obstacle(obst_id, false)
	else:
		clear_local(false)

func hitscan_hit(damage: float, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(int(damage))

func projectile_hit(damage: float, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(int(damage))

func take_damage(amt: int, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	if is_cleared:
		return
	health -= amt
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
		var ap := AudioStreamPlayer3D.new()
		ap.stream = snd_explosion
		ap.pitch_scale = randf_range(0.85, 1.05)
		ap.max_distance = 65.0
		get_parent().add_child(ap)
		ap.global_position = global_position
		ap.play()
		ap.finished.connect(ap.queue_free)

		_spawn_explosion_fx()

		var enemies := get_tree().get_nodes_in_group("Enemies")
		for e in enemies:
			if is_instance_valid(e) and e is CharacterBody3D:
				var dist: float = global_position.distance_to(e.global_position)
				if dist <= 8.0:
					var dmg: int = int(140.0 * (1.0 - dist / 8.0))
					if e.has_method("take_damage"):
						e.take_damage(dmg, (e.global_position - global_position).normalized(), global_position, "Explosion")

		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if is_instance_valid(p) and p.has_method("notify_hud"):
				p.notify_hud("МАШИНЫ ВЗОРВАНЫ! ПРОЕЗД ОТКРЫТ", Color(1.0, 0.6, 0.2))
	else:
		_spawn_debris_particles()
		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if is_instance_valid(p) and p.has_method("notify_hud"):
				p.notify_hud("АВТОЗАВАЛ РАСЧИЩЕН! ПУТЬ СВОБОДЕН", Color(0.3, 1.0, 0.4))

	queue_free()

func _spawn_explosion_fx() -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 50
	p.lifetime = 1.3
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 18.0
	p.gravity = Vector3(0.0, -9.8, 0.0)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.4, 0.08)
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	sphere.material = mat
	p.mesh = sphere

	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.2, 0.0)
	p.emitting = true
	p.finished.connect(p.queue_free)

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

	# 3. Взрывоопасная бочка в эпицентре завала
	var barrel := _add_cyl(root, 0.95, 0.34, 0.34, mat_barrel_red, Vector3(0.0, 0.48, -0.1))
	_add_cyl(barrel, 0.12, 0.35, 0.35, mat_barrel_stripe, Vector3(0.0, 0.18, 0.0))
	_add_cyl(barrel, 0.12, 0.35, 0.35, mat_barrel_stripe, Vector3(0.0, -0.18, 0.0))

	# 4. Статичная коллизия перекрытия
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.2, 2.0, 2.4)
	col.shape = shape
	col.position = Vector3(0.0, 1.0, 0.0)
	body.add_child(col)
	root.add_child(body)

	return root

# =========================================================================
# 5. КАМЕННЫЙ ОБВАЛ (ROCKFALL BLOCKADE)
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
	root.set_meta("health", 50)

	var script_code := """
extends Node3D

var health: int = 50
var is_cleared: bool = false
var snd_explosion: AudioStream = preload("res://assets/audio/explosion.wav")

func on_interact_completed(player: Node) -> void:
	if is_cleared:
		return
	var obst_id: String = str(get_meta("obstacle_id", ""))
	var net_mgr = get_node_or_null("/root/NetworkManager")
	if net_mgr != null and net_mgr.has_method("request_clear_obstacle") and not obst_id.is_empty():
		net_mgr.request_clear_obstacle(obst_id, false)
	else:
		clear_local(false)

func hitscan_hit(damage: float, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(int(damage))

func projectile_hit(damage: float, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	take_damage(int(damage))

func take_damage(amt: int, _hit_dir: Vector3 = Vector3.ZERO, _hit_pos: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	if is_cleared:
		return
	health -= amt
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
		var ap := AudioStreamPlayer3D.new()
		ap.stream = snd_explosion
		ap.pitch_scale = randf_range(0.75, 0.95)
		ap.max_distance = 60.0
		get_parent().add_child(ap)
		ap.global_position = global_position
		ap.play()
		ap.finished.connect(ap.queue_free)

		_spawn_debris_particles()

		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if is_instance_valid(p) and p.has_method("notify_hud"):
				p.notify_hud("СКАЛЫ РАЗБИТЫ! КАРАВАН ИДЕТ ДАЛЬШЕ", Color(1.0, 0.8, 0.3))
	else:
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

	# --- 1. ПЕРИМЕТР И СТЕНЫ ЛАГЕРЯ ---
	# Лагерь размером 28м по ширине (X) и 46м по длине (Z: от +22 до -22)
	# Дорога каравана проходит ровно по центру (X=0) с юга (Z=+22) на север (Z=-22)

	# Левая стена (песчаник + металлические зубья)
	_add_collidable_box(body, root, Vector3(1.4, 3.8, 44.0), mat_sandstone, Vector3(-13.5, 1.9, 0.0))
	_add_collidable_box(body, root, Vector3(0.3, 0.6, 44.0), mat_steel_beam, Vector3(-13.5, 4.1, 0.0))

	# Правая стена
	_add_collidable_box(body, root, Vector3(1.4, 3.8, 44.0), mat_sandstone, Vector3(13.5, 1.9, 0.0))
	_add_collidable_box(body, root, Vector3(0.3, 0.6, 44.0), mat_steel_beam, Vector3(13.5, 4.1, 0.0))

	# Сторожевые башни по углам лагеря
	var tower_coords := [
		Vector3(-13.5, 0.0, 21.0),
		Vector3(13.5, 0.0, 21.0),
		Vector3(-13.5, 0.0, -21.0),
		Vector3(13.5, 0.0, -21.0)
	]
	for t_pos in tower_coords:
		# Опора башни
		_add_collidable_cyl(body, root, 6.2, 1.6, 1.8, mat_sandstone_dark, t_pos + Vector3(0.0, 3.1, 0.0))
		# Смотровая площадка
		_add_collidable_box(body, root, Vector3(3.8, 0.4, 3.8), mat_steel_beam, t_pos + Vector3(0.0, 6.4, 0.0))
		# Перила
		_add_box(root, Vector3(3.8, 0.9, 0.1), mat_steel_beam, t_pos + Vector3(0.0, 7.0, 1.85))
		_add_box(root, Vector3(3.8, 0.9, 0.1), mat_steel_beam, t_pos + Vector3(0.0, 7.0, -1.85))
		_add_box(root, Vector3(0.1, 0.9, 3.8), mat_steel_beam, t_pos + Vector3(1.85, 7.0, 0.0))
		_add_box(root, Vector3(0.1, 0.9, 3.8), mat_steel_beam, t_pos + Vector3(-1.85, 7.0, 0.0))
		# Прожектор на башне
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.92, 0.65)
		spot.light_energy = 3.5
		spot.spot_range = 38.0
		spot.spot_angle = 38.0
		spot.position = t_pos + Vector3(0.0, 7.2, 0.0)
		spot.rotation = Vector3(deg_to_rad(-25.0), deg_to_rad(180.0 if t_pos.z > 0.0 else 0.0), 0.0)
		root.add_child(spot)

		# Огневая позиция снайпера на башне (мешки с песком, винтовка, россыпь гильз, ящик патронов)
		var sandbags_f := PropModels3D.create_sandbag_wall(2.8, 2)
		sandbags_f.position = t_pos + Vector3(0.0, 6.6, 1.7 if t_pos.z > 0.0 else -1.7)
		root.add_child(sandbags_f)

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
	# Противотанковые ежи и колючая проволока на подступах к воротам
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

	# Устрашающие пики с насаженными светящимися головами киборгов
	var trophy_left := PropModels3D.create_cyborg_spike_trophy()
	trophy_left.position = Vector3(-6.8, 0.0, 23.5)
	root.add_child(trophy_left)

	var trophy_right := PropModels3D.create_cyborg_spike_trophy()
	trophy_right.position = Vector3(6.8, 0.0, 23.5)
	root.add_child(trophy_right)

	# Стопки шин вдоль наружных стен лагеря
	var wall_tires_l := PropModels3D.create_tire_stack(3)
	wall_tires_l.position = Vector3(-13.8, 0.0, 10.0)
	root.add_child(wall_tires_l)

	var wall_tires_r := PropModels3D.create_tire_stack(4)
	wall_tires_r.position = Vector3(13.8, 0.0, 10.0)
	root.add_child(wall_tires_r)

	# Пилоны ворот
	_add_collidable_box(body, root, Vector3(2.2, 5.5, 2.2), mat_sandstone, Vector3(-5.2, 2.75, 21.5))
	_add_collidable_box(body, root, Vector3(2.2, 5.5, 2.2), mat_sandstone, Vector3(5.2, 2.75, 21.5))
	# Верхняя перекладина ворот
	_add_collidable_box(body, root, Vector3(12.6, 0.9, 2.2), mat_steel_beam, Vector3(0.0, 5.95, 21.5))

	# Подвижная решетка входных ворот
	var entry_gate := Node3D.new()
	entry_gate.name = "EntryGate"
	entry_gate.position = Vector3(0.0, 6.5, 21.5) # Изначально подняты, чтобы караван заехал!
	root.add_child(entry_gate)
	root.entry_gate_node = entry_gate

	# Полотно решетки
	_add_box(entry_gate, Vector3(8.0, 4.4, 0.35), mat_burnt_metal, Vector3.ZERO)
	for gi in range(7):
		_add_cyl(entry_gate, 4.4, 0.06, 0.06, mat_steel_beam, Vector3(-3.0 + float(gi) * 1.0, 0.0, 0.0))

	# Коллизия решетки (по умолчанию выключена, пока поднята)
	var entry_col := CollisionShape3D.new()
	var entry_box := BoxShape3D.new()
	entry_box.size = Vector3(8.0, 4.4, 0.6)
	entry_col.shape = entry_box
	entry_col.position = Vector3(0.0, 2.2, 21.5)
	entry_col.disabled = true
	body.add_child(entry_col)
	root.entry_gate_col = entry_col

	# --- 3. ВЫХОДНЫЕ ВОРОТА (СЕВЕРНЫЙ ВЫЕЗД: Z = -21.5) ---
	# Пилоны
	_add_collidable_box(body, root, Vector3(2.2, 5.5, 2.2), mat_sandstone, Vector3(-5.2, 2.75, -21.5))
	_add_collidable_box(body, root, Vector3(2.2, 5.5, 2.2), mat_sandstone, Vector3(5.2, 2.75, -21.5))
	_add_collidable_box(body, root, Vector3(12.6, 0.9, 2.2), mat_steel_beam, Vector3(0.0, 5.95, -21.5))

	# Подвижная решетка выходных ворот (ИЗНАЧАЛЬНО ЗАКРЫТА: караван останавливается перед ней!)
	var exit_gate := Node3D.new()
	exit_gate.name = "ExitGate"
	exit_gate.position = Vector3(0.0, 2.2, -21.5)
	root.add_child(exit_gate)
	root.exit_gate_node = exit_gate

	_add_box(exit_gate, Vector3(8.0, 4.4, 0.35), mat_burnt_metal, Vector3.ZERO)
	for gi in range(7):
		_add_cyl(exit_gate, 4.4, 0.06, 0.06, mat_steel_beam, Vector3(-3.0 + float(gi) * 1.0, 0.0, 0.0))

	# Коллизия выходных ворот (препятствие каравану)
	var exit_col := CollisionShape3D.new()
	var exit_box := BoxShape3D.new()
	exit_box.size = Vector3(8.0, 4.4, 0.6)
	exit_col.shape = exit_box
	exit_col.position = Vector3(0.0, 2.2, -21.5)
	exit_col.disabled = false
	body.add_child(exit_col)
	root.exit_gate_col = exit_col

	# Механизм / лебёдка открытия выходных ворот [E]
	var gate_switch := Node3D.new()
	gate_switch.name = "ExitGateSwitch"
	gate_switch.position = Vector3(4.8, 1.2, -20.6)
	gate_switch.add_to_group("interactive")
	gate_switch.set_meta("prompt_text", "ОТКРЫТЬ ВОРОТА АВАНПОСТА [E]")
	gate_switch.set_meta("requires_hold", true)
	gate_switch.set_meta("hold_duration", 2.0)
	root.exit_gate_trigger = gate_switch

	# Визуальный пульт лебёдки
	_add_collidable_box(body, root, Vector3(0.8, 1.4, 0.6), mat_steel_beam, Vector3(4.8, 0.7, -20.6))
	_add_box(gate_switch, Vector3(0.2, 0.6, 0.2), mat_emergency_red, Vector3(0.0, 0.35, 0.0), Vector3(deg_to_rad(30.0), 0.0, 0.0))

	# Скрипт переключателя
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

	# --- 4. ЗОНА ОТДЫХА И ТОРГОВЛИ ВНУТРИ ЛАГЕРЯ ---
	# Костёр посередине лагеря с треногой и котлом
	var fire_center := Vector3(-4.5, 0.0, 1.5)
	for fi in range(10):
		var ang: float = float(fi) * (TAU / 10.0)
		_add_box(root, Vector3(0.35, 0.25, 0.35), mat_sandstone_dark, fire_center + Vector3(cos(ang) * 1.0, 0.12, sin(ang) * 1.0))
	# Тлеющие угли и кострище
	_add_cyl(root, 0.18, 0.70, 0.70, mat_burnt_metal, fire_center + Vector3(0.0, 0.08, 0.0))
	# Кованая железная тренога над костром
	_add_cyl(root, 1.6, 0.03, 0.03, mat_burnt_metal, fire_center + Vector3(-0.45, 0.75, -0.25), Vector3(deg_to_rad(15.0), 0.0, deg_to_rad(-18.0)))
	_add_cyl(root, 1.6, 0.03, 0.03, mat_burnt_metal, fire_center + Vector3(0.45, 0.75, -0.25), Vector3(deg_to_rad(15.0), 0.0, deg_to_rad(18.0)))
	_add_cyl(root, 1.6, 0.03, 0.03, mat_burnt_metal, fire_center + Vector3(0.0, 0.75, 0.48), Vector3(deg_to_rad(-20.0), 0.0, 0.0))
	# Подвесной котел для варки похлебки
	_add_cyl(root, 0.40, 0.28, 0.24, mat_burnt_metal, fire_center + Vector3(0.0, 0.65, 0.0))
	_add_cyl(root, 0.45, 0.015, 0.015, mat_steel_beam, fire_center + Vector3(0.0, 1.10, 0.0)) # цепь

	var fire_light := OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.58, 0.18)
	fire_light.light_energy = 3.2
	fire_light.omni_range = 16.0
	fire_light.position = fire_center + Vector3(0.0, 0.9, 0.0)
	root.add_child(fire_light)

	# Лавки, тюки и спальные мешки вокруг костра
	_add_collidable_box(body, root, Vector3(2.4, 0.45, 0.65), mat_beam_wood, fire_center + Vector3(0.0, 0.22, 2.0))
	_add_collidable_box(body, root, Vector3(2.4, 0.45, 0.65), mat_beam_wood, fire_center + Vector3(0.0, 0.22, -2.0))
	_add_box(root, Vector3(2.0, 0.12, 0.55), mat_cushion, fire_center + Vector3(0.0, 0.48, 2.0))
	_add_box(root, Vector3(2.0, 0.12, 0.55), mat_carpet, fire_center + Vector3(0.0, 0.48, -2.0))
	# Свернутый спальник
	_add_cyl(root, 0.75, 0.18, 0.18, mat_sandstone_dark, fire_center + Vector3(1.4, 0.22, 1.8), Vector3(0.0, deg_to_rad(45.0), deg_to_rad(90.0)))

	# --- ВОДОНАПОРНАЯ ВЫШКА С ЦИСТЕРНОЙ (СЛЕВА СПЕРЕДИ) ---
	var water_pos := Vector3(-9.2, 0.0, 9.5)
	# 4 деревянные опоры вышки
	for wx in [-1.2, 1.2]:
		for wz in [-1.2, 1.2]:
			_add_collidable_box(body, root, Vector3(0.24, 3.6, 0.24), mat_beam_wood, water_pos + Vector3(wx, 1.8, wz))
	# Настил платформы
	_add_collidable_box(body, root, Vector3(3.0, 0.25, 3.0), mat_beam_wood, water_pos + Vector3(0.0, 3.6, 0.0))
	# Горизонтальная цистерна с чистой водой
	var water_tank := _add_cyl(root, 2.6, 0.85, 0.85, mat_plane_metal, water_pos + Vector3(0.0, 4.6, 0.0))
	water_tank.rotation.z = deg_to_rad(90.0)
	# Обручи цистерны
	_add_cyl(water_tank, 0.10, 0.90, 0.90, mat_burnt_metal, Vector3(0.0, -0.8, 0.0))
	_add_cyl(water_tank, 0.10, 0.90, 0.90, mat_burnt_metal, Vector3(0.0, 0.8, 0.0))
	# Сливная труба с вентилем
	_add_cyl(root, 2.4, 0.06, 0.06, mat_steel_beam, water_pos + Vector3(1.2, 2.4, 0.0))
	_add_box(root, Vector3(0.25, 0.25, 0.25), mat_emergency_red, water_pos + Vector3(1.2, 1.2, 0.0)) # вентиль

	# Две детальные финиковые пальмы у оазисной цистерны
	var palm1 := PropModels3D.create_palm_tree(6.2, 0.16)
	palm1.position = water_pos + Vector3(-2.6, 0.0, 3.4)
	root.add_child(palm1)

	var palm2 := PropModels3D.create_palm_tree(5.2, -0.18)
	palm2.position = water_pos + Vector3(3.4, 0.0, 2.6)
	root.add_child(palm2)

	# Ребристый пустынный кактус у внутренней стены
	var cactus_camp := PropModels3D.create_cactus_detailed()
	cactus_camp.position = Vector3(-12.2, 0.0, 3.5)
	root.add_child(cactus_camp)

	# --- 1. ШАТЁР ТОРГОВЦА ФАРИДА (СЛЕВА У СТЕНЫ) ---
	# Открытый восточный базар на деревянных столбах с коврами и навесом
	var trader_pos := Vector3(-8.8, 0.0, -4.5)
	# 6 деревянных столбов-опор шатра
	var tent_posts := [
		Vector3(-2.4, 0.0, -2.8), Vector3(2.4, 0.0, -2.8),
		Vector3(-2.4, 0.0, 0.0),  Vector3(2.4, 0.0, 0.0),
		Vector3(-2.4, 0.0, 2.8),  Vector3(2.4, 0.0, 2.8)
	]
	for tp in tent_posts:
		_add_collidable_box(body, root, Vector3(0.22, 3.4, 0.22), mat_beam_wood, trader_pos + tp + Vector3(0.0, 1.7, 0.0))

	# Верхние балки каркаса шатра
	_add_box(root, Vector3(5.2, 0.20, 0.20), mat_beam_wood, trader_pos + Vector3(0.0, 3.4, -2.8))
	_add_box(root, Vector3(5.2, 0.20, 0.20), mat_beam_wood, trader_pos + Vector3(0.0, 3.4, 2.8))
	_add_box(root, Vector3(0.20, 0.20, 5.8), mat_beam_wood, trader_pos + Vector3(-2.4, 3.4, 0.0))
	_add_box(root, Vector3(0.20, 0.20, 5.8), mat_beam_wood, trader_pos + Vector3(2.4, 3.4, 0.0))

	# Текстильный тент шатра (двускатный с восточным орнаментом)
	var roof_l := _add_box(root, Vector3(2.8, 0.12, 6.0), mat_carpet, trader_pos + Vector3(-1.3, 3.7, 0.0))
	roof_l.rotation.z = deg_to_rad(15.0)
	var roof_r := _add_box(root, Vector3(2.8, 0.12, 6.0), mat_carpet, trader_pos + Vector3(1.3, 3.7, 0.0))
	roof_r.rotation.z = deg_to_rad(-15.0)
	# Конек крыши шатра
	_add_box(root, Vector3(0.35, 0.25, 6.1), mat_gold_treasure, trader_pos + Vector3(0.0, 4.05, 0.0))

	# Задняя защитная стенка из мешков с песком и ткань
	for sby in range(4):
		_add_collidable_box(body, root, Vector3(0.55, 0.28, 5.4), mat_sandbag, trader_pos + Vector3(-2.4, 0.14 + sby * 0.28, 0.0))
	# Персидский ковер на задней стене
	_add_box(root, Vector3(0.04, 2.0, 4.8), mat_carpet, trader_pos + Vector3(-2.3, 2.0, 0.0))

	# Длинный прилавок торговца
	_add_collidable_box(body, root, Vector3(3.8, 0.90, 0.95), mat_beam_wood, trader_pos + Vector3(0.0, 0.45, 1.4))
	_add_box(root, Vector3(4.0, 0.08, 1.05), mat_cushion, trader_pos + Vector3(0.0, 0.92, 1.4)) # коврик прилавка

	# ТОВАРЫ НА ПРИЛАВКЕ: детальное оружие, открытые ящики патронов, аптечки, золото
	var p_gun := PropModels3D.create_pistol_prop()
	p_gun.position = trader_pos + Vector3(-0.4, 0.98, 1.38)
	p_gun.rotation.y = deg_to_rad(30.0)
	root.add_child(p_gun)

	var p_ammo := PropModels3D.create_ammo_crate_open()
	p_ammo.position = trader_pos + Vector3(-1.3, 0.94, 1.35)
	p_ammo.scale = Vector3(0.65, 0.65, 0.65)
	root.add_child(p_ammo)

	# Склад ценного кибер-лута за прилавком (платы, батареи, рука киборга)
	var tech_salvage := PropModels3D.create_tech_salvage_pile()
	tech_salvage.position = trader_pos + Vector3(1.2, 0.0, -0.6)
	root.add_child(tech_salvage)

	_add_box(root, Vector3(0.38, 0.24, 0.28), mat_white_enamel, trader_pos + Vector3(0.9, 1.05, 1.4)) # армейская аптечка
	_add_box(root, Vector3(0.08, 0.08, 0.08), mat_emergency_red, trader_pos + Vector3(0.9, 1.05, 1.55)) # красный крест
	# Мешочки с монетами и золотой кувшин
	_add_box(root, Vector3(0.20, 0.18, 0.20), mat_gold_treasure, trader_pos + Vector3(0.1, 1.02, 1.4))
	_add_cyl(root, 0.35, 0.12, 0.14, mat_gold_treasure, trader_pos + Vector3(1.5, 1.10, 1.4)) # кувшин

	# Подвесной золотой фонарь над прилавком
	var trader_lamp := OmniLight3D.new()
	trader_lamp.light_color = Color(1.0, 0.88, 0.55)
	trader_lamp.light_energy = 3.2
	trader_lamp.omni_range = 10.0
	trader_lamp.distance_fade_enabled = true
	trader_lamp.position = trader_pos + Vector3(0.0, 2.7, 1.2)
	root.add_child(trader_lamp)
	_add_cyl(root, 0.28, 0.12, 0.12, mat_gold_treasure, trader_pos + Vector3(0.0, 2.8, 1.2))

	# NPC 1: ТОРГОВЕЦ ФАРИД (смотрит на центр лагеря/дорогу)
	var npc_trader := _create_interactive_npc(
		0,
		"Торговец Фарид",
		"ПОГОВОРИТЬ С ТОРГОВЦЕМ ФАРИДОМ [E]",
		trader_pos + Vector3(0.0, 0.0, 2.4),
		deg_to_rad(-65.0)
	)
	root.add_child(npc_trader)

	# --- 2. МАСТЕРСКАЯ ОРУЖЕЙНИКА ГАССАНА (СПРАВА У СТЕНЫ) ---
	# Индустриальный полуоткрытый ангар из стальных двутавров со сварочным постом
	var mechanic_pos := Vector3(8.5, 0.0, -3.5)
	# 4 массивные стальные опоры I-Beam
	for mx in [-2.4, 2.4]:
		for mz in [-2.8, 2.8]:
			_add_collidable_box(body, root, Vector3(0.30, 3.8, 0.30), mat_steel_beam, mechanic_pos + Vector3(mx, 1.9, mz))

	# Верхние фермы
	_add_box(root, Vector3(5.2, 0.30, 0.25), mat_steel_beam, mechanic_pos + Vector3(0.0, 3.8, -2.8))
	_add_box(root, Vector3(5.2, 0.30, 0.25), mat_steel_beam, mechanic_pos + Vector3(0.0, 3.8, 2.8))
	_add_box(root, Vector3(0.25, 0.30, 5.8), mat_steel_beam, mechanic_pos + Vector3(-2.4, 3.8, 0.0))
	_add_box(root, Vector3(0.25, 0.30, 5.8), mat_steel_beam, mechanic_pos + Vector3(2.4, 3.8, 0.0))

	# Односкатная крыша из ржавого профнастила с наклоном
	var mech_roof := _add_box(root, Vector3(5.4, 0.14, 6.2), mat_metal_rusty, mechanic_pos + Vector3(0.0, 4.0, 0.0))
	mech_roof.rotation.x = deg_to_rad(10.0)

	# Задняя стенка из рифленого металла
	_add_collidable_box(body, root, Vector3(0.20, 3.6, 5.6), mat_burnt_metal, mechanic_pos + Vector3(2.4, 1.8, 0.0))

	# Рабочий стальной верстак механика
	_add_collidable_box(body, root, Vector3(3.6, 0.90, 1.1), mat_steel_beam, mechanic_pos + Vector3(0.0, 0.45, 1.5))

	# На верстаке: разобранный череп киборга с оптическим глазом и ремонтируемый пистолет
	var cyb_bench := PropModels3D.create_skull_cyborg()
	cyb_bench.position = mechanic_pos + Vector3(-0.5, 0.92, 1.45)
	cyb_bench.scale = Vector3(0.85, 0.85, 0.85)
	cyb_bench.rotation.y = deg_to_rad(-25.0)
	root.add_child(cyb_bench)

	var mech_pistol := PropModels3D.create_pistol_prop()
	mech_pistol.position = mechanic_pos + Vector3(0.6, 0.92, 1.48)
	mech_pistol.rotation.y = deg_to_rad(40.0)
	root.add_child(mech_pistol)

	# Наковальня на деревянной колоде
	_add_cyl(root, 0.55, 0.35, 0.35, mat_beam_wood, mechanic_pos + Vector3(-1.2, 0.28, 0.2))
	_add_box(root, Vector3(0.65, 0.35, 0.35), mat_burnt_metal, mechanic_pos + Vector3(-1.2, 0.72, 0.2)) # наковальня

	# ДИЗЕЛЬНЫЙ ГЕНЕРАТОР В УГЛУ МАСТЕРСКОЙ
	var gen_pos := mechanic_pos + Vector3(1.6, 0.0, -1.8)
	_add_collidable_box(body, root, Vector3(1.4, 1.1, 1.1), mat_military_green, gen_pos + Vector3(0.0, 0.55, 0.0))
	_add_cyl(root, 1.8, 0.08, 0.08, mat_burnt_metal, gen_pos + Vector3(0.4, 1.5, -0.2)) # выхлопная труба
	# Кабели питания от генератора по земле
	_add_cyl(root, 2.5, 0.03, 0.03, mat_burnt_metal, mechanic_pos + Vector3(0.8, 0.03, 0.0)).rotation.y = deg_to_rad(45.0)

	# Оружейный стенд на стене с детализированными винтовками
	_add_box(root, Vector3(0.12, 1.8, 2.6), mat_beam_wood, mechanic_pos + Vector3(2.2, 2.0, 0.0))
	var wall_rifle1 := PropModels3D.create_rifle_prop()
	wall_rifle1.position = mechanic_pos + Vector3(2.1, 2.3, 0.0)
	wall_rifle1.rotation = Vector3(0, deg_to_rad(-90.0), 0)
	root.add_child(wall_rifle1)

	var wall_rifle2 := PropModels3D.create_rifle_prop()
	wall_rifle2.position = mechanic_pos + Vector3(2.1, 1.7, 0.0)
	wall_rifle2.rotation = Vector3(0, deg_to_rad(-90.0), 0)
	root.add_child(wall_rifle2)

	# Стопки шин и группа бочек с топливом и смазкой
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

	# Фонарь дневного света над верстаком
	var mech_lamp := OmniLight3D.new()
	mech_lamp.light_color = Color(0.85, 0.95, 1.0)
	mech_lamp.light_energy = 2.8
	mech_lamp.omni_range = 10.0
	mech_lamp.distance_fade_enabled = true
	mech_lamp.position = mechanic_pos + Vector3(0.0, 2.8, 1.2)
	root.add_child(mech_lamp)

	# NPC 2: ОРУЖЕЙНИК ГАССАН (смотрит на центр лагеря/дорогу)
	var npc_mechanic := _create_interactive_npc(
		1,
		"Оружейник Гассан",
		"УЛУЧШИТЬ КАРАВАН И ОРУЖИЕ У МАСТЕРА [E]",
		mechanic_pos + Vector3(0.0, 0.0, 2.6),
		deg_to_rad(65.0)
	)
	root.add_child(npc_mechanic)

	# --- 3. ШТАБ КАПИТАНА БАШИРА И РАДИОМАЧТА (СПРАВА СПЕРЕДИ) ---
	# Укрепленный бункер-блокпост с мешками песка, камуфляжной сеткой и 7-метровой антенной
	var commander_pos := Vector3(8.2, 0.0, 10.5)
	# Низкий бетонный цоколь бункера (0.24 м высотой, чтобы NPC и стол стояли НА полу)
	_add_collidable_box(body, root, Vector3(5.2, 0.24, 5.8), mat_bunker_wall, commander_pos + Vector3(0.0, 0.12, 0.0))
	# Дуговой бруствер из мешков с песком
	for sby in range(3):
		_add_collidable_box(body, root, Vector3(4.8, 0.28, 0.55), mat_sandbag, commander_pos + Vector3(0.0, 0.24 + 0.14 + sby * 0.28, 2.6))
		_add_collidable_box(body, root, Vector3(0.55, 0.28, 5.0), mat_sandbag, commander_pos + Vector3(-2.4, 0.24 + 0.14 + sby * 0.28, 0.0))

	# Стойки и камуфляжная армейская сетка
	for cx in [-2.4, 2.4]:
		for cz in [-2.6, 2.6]:
			_add_collidable_box(body, root, Vector3(0.18, 2.8, 0.18), mat_steel_beam, commander_pos + Vector3(cx, 1.4, cz))
	_add_box(root, Vector3(5.6, 0.10, 6.0), mat_military_green, commander_pos + Vector3(0.0, 2.8, 0.0)) # тент

	# 7-МЕТРОВАЯ ВЫСОКАЯ РАДИОМАЧТА С МИГАЮЩИМ КРАСНЫМ МАЯКОМ
	var mast_pos := commander_pos + Vector3(2.2, 0.0, -2.4)
	_add_collidable_cyl(body, root, 7.5, 0.18, 0.25, mat_steel_beam, mast_pos + Vector3(0.0, 3.75, 0.0))
	# Перекладины антенны
	_add_box(root, Vector3(1.8, 0.08, 0.08), mat_steel_beam, mast_pos + Vector3(0.0, 5.5, 0.0))
	_add_box(root, Vector3(1.2, 0.08, 0.08), mat_steel_beam, mast_pos + Vector3(0.0, 6.8, 0.0))
	# Параболическая антенна тарелки
	var dish := _add_cyl(root, 0.12, 0.65, 0.65, mat_burnt_metal, mast_pos + Vector3(-0.4, 5.8, 0.0))
	dish.rotation.z = deg_to_rad(65.0)
	# Красный проблесковый авиационный маяк на вершине мачты
	_add_sphere(root, 0.15, mat_emergency_red, mast_pos + Vector3(0.0, 7.6, 0.0))
	var beacon_light := OmniLight3D.new()
	beacon_light.light_color = Color(1.0, 0.2, 0.15)
	beacon_light.light_energy = 3.0
	beacon_light.omni_range = 14.0
	beacon_light.distance_fade_enabled = true
	beacon_light.position = mast_pos + Vector3(0.0, 7.6, 0.0)
	root.add_child(beacon_light)

	# Небесный маяк аванпоста (виден издалека на горизонте пустыни)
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

	# Большой оперативный стол с картой боевых действий (на цоколе +0.24)
	_add_collidable_box(body, root, Vector3(2.4, 0.85, 1.6), mat_beam_wood, commander_pos + Vector3(0.0, 0.24 + 0.425, 0.6))
	_add_box(root, Vector3(1.8, 0.02, 1.2), mat_paper, commander_pos + Vector3(0.0, 0.24 + 0.86, 0.6)) # карта

	# Табельный пистолет командира и бинокль на карте
	var c_gun := PropModels3D.create_pistol_prop()
	c_gun.position = commander_pos + Vector3(0.5, 0.24 + 0.87, 0.7)
	c_gun.rotation.y = deg_to_rad(-25.0)
	root.add_child(c_gun)

	# Россыпь стреляных гильз у бруствера из мешков
	var c_casings := PropModels3D.create_spent_casings_pile(0.55)
	c_casings.position = commander_pos + Vector3(-1.8, 0.24 + 0.02, 2.2)
	root.add_child(c_casings)

	# Полевая армейская рация со светящимся экраном
	_add_box(root, Vector3(0.65, 0.35, 0.45), mat_military_green, commander_pos + Vector3(-0.7, 0.24 + 1.04, 0.6))
	_add_box(root, Vector3(0.25, 0.12, 0.04), mat_neon_sign, commander_pos + Vector3(-0.7, 0.24 + 1.09, 0.84)) # экран

	# Фонарь штаба
	var cmd_lamp := OmniLight3D.new()
	cmd_lamp.light_color = Color(1.0, 0.90, 0.70)
	cmd_lamp.light_energy = 2.6
	cmd_lamp.omni_range = 9.0
	cmd_lamp.distance_fade_enabled = true
	cmd_lamp.position = commander_pos + Vector3(0.0, 2.2, 0.6)
	root.add_child(cmd_lamp)

	# NPC 3: КОМАНДИР КАПИТАН БАШИР (стоит ровно на бетонном цоколе +0.24, лицом к дороге)
	var npc_commander := _create_interactive_npc(
		2,
		"Капитан Башир",
		"ВЗЯТЬ ЗАДАНИЕ У КАПИТАНА БАШИРА [E]",
		commander_pos + Vector3(0.0, 0.24, 1.8),
		deg_to_rad(45.0)
	)
	root.add_child(npc_commander)

	# Главные фонари освещения лагеря
	var lamp1 := OmniLight3D.new()
	lamp1.light_color = Color(1.0, 0.88, 0.65)
	lamp1.light_energy = 2.4
	lamp1.omni_range = 18.0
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
