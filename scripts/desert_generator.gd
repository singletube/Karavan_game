extends Node3D

class_name DesertGenerator

# Бесконечный процедурный генератор мира чанками (Infinite Chunk-Based Desert & Scenery)
# Генерирует бесшовные участки пустыни, песчаные дюны, мертвые деревья, кактусы Сагуаро,
# остовы ржавых машин, скалы, черепа и перекати-поле вокруг движущегося каравана и игрока.

# --- Параметры сетки чанков ---
@export var chunk_size       : float = 120.0  # Размер стороны чанка в метрах
@export var load_radius      : int   = 3      # Радиус видимости (7x7 = 49 активных чанков, 840м x 840м)
@export var unload_margin    : int   = 1      # Буферный зазор перед удалением далеких чанков
@export var road_clear_width : float = 4.8    # Ширина свободной центральной дороги каравана (X = 0)

const TUMBLEWEED_SCENE = preload("res://scenes/tumbleweed.tscn")
const RoadEvents3D = preload("res://scripts/road_events_3d.gd")
const PropModels3D = preload("res://scripts/prop_models_3d.gd")
const CampNPC3DClass = preload("res://scripts/camp_npc_3d.gd")

const ROCK_GLB_PATHS: Array[String] = [
	"res://models/props/desert_rock_1.glb",
	"res://models/props/desert_rock_2.glb",
	"res://models/props/desert_rock_3.glb",
]
var _rock_scenes_cache: Array[PackedScene] = []

# Уникальный сид мира для полной случайности каждой новой игры (и синхронизации в мультиплеере)
var world_seed            : int        = 0
var active_chunks         : Dictionary = {} # Vector2i -> Node3D
var current_center_coord  : Vector2i   = Vector2i(999999, 999999)
var update_timer          : float      = 0.0
const UPDATE_INTERVAL     : float      = 0.20 # Частота проверки положения цели (сек)

# История и параметры спавна редких точек интереса (POI) и развалин с лутом
var spawned_pois         : Dictionary = {} # Vector2i -> Dictionary { type, side_x, z, rot }
var spawned_gas_stations : Dictionary = {} # Vector2i -> Dictionary
var spawned_oases        : Dictionary = {} # Vector2i -> Dictionary
const MIN_POI_CHUNK_DIST : int   = 2       # Минимум 2 чанка между любыми постройками с лутом (~240м)

# Переиспользуемые ресурсы (Shared Meshes & Materials для максимальной производительности)
var shared_floor_mesh     : BoxMesh
var shared_floor_shape    : BoxShape3D
var sand_material         : ShaderMaterial
var mat_rock              : StandardMaterial3D
var mat_rock_dark         : StandardMaterial3D
var mat_canyon_terrain    : StandardMaterial3D
var mat_toxic_terrain     : StandardMaterial3D

const DesertScenery3D = preload("res://scripts/desert_scenery_3d.gd")
const DungeonLoot3D = preload("res://scripts/dungeon_loot_3d.gd")

static var instance: DesertGenerator = null

func _enter_tree() -> void:
	instance = self
	add_to_group("desert_generator")

func _exit_tree() -> void:
	if instance == self:
		instance = null

static func get_height(wx: float, wz: float) -> float:
	if instance and is_instance_valid(instance):
		return instance.get_terrain_height(wx, wz)
	return 0.0

static func is_camp_coord(coord: Vector2i) -> bool:
	if coord.x != 0 or coord.y >= 0:
		return false
	# Спавн лагеря в 2 раза реже (каждые 6 чанков: y = -6, -12, -18, ... Z = -720м, -1440м, ...)
	return (abs(coord.y) >= 6) and (abs(coord.y) % 6 == 0)

static func get_normal(wx: float, wz: float) -> Vector3:
	if instance and is_instance_valid(instance):
		return instance.get_terrain_normal(wx, wz)
	return Vector3.UP

func get_biome_at_z(wz: float) -> String:
	var cyc: float = wz if wz >= -2400.0 else -fposmod(-wz, 2400.0)
	if cyc <= -550.0 and cyc >= -1250.0:
		return "red_canyon"
	elif cyc < -1250.0 and cyc >= -1850.0:
		return "ash_wasteland"
	elif cyc < -1850.0:
		return "salt_flats"
	return "golden_dunes"

# =========================================================================
# ВЫСОТА И РЕЛЬЕФ ПУСТЫНИ (PROCEDURAL DUNES & ELEVATION)
# =========================================================================
func get_raw_terrain_height(wx: float, wz: float) -> float:
	var seed_f: float = float(world_seed % 10000) * 0.05

	# 1. Основной равномерный и пологий рельеф песчаных барханов (сид-вариативный угол ветра)
	var wind_deg: float = 15.0 + float(world_seed % 60)
	var ang: float = deg_to_rad(wind_deg)
	var wind_u: float = wx * cos(ang) + wz * sin(ang)
	var wind_v: float = -wx * sin(ang) + wz * cos(ang)

	# Выразительные плавные песчаные барханы (асимметричные волны пустыни ±2.8м)
	var swell1: float = sin(wind_u * 0.026 + seed_f) * 1.45 + sin(wind_u * 0.052 + seed_f) * 0.32
	var swell2: float = cos(wind_v * 0.038 + seed_f * 1.3) * 0.85
	var swell3: float = sin((wind_u * 0.085 + wind_v * 0.065) + seed_f * 0.7) * 0.24

	var gentle_dunes: float = swell1 + swell2 + swell3

	# Редкие песчаные гряды и далёкие столовые горы вдали от дороги
	var m1: float = sin(wx * 0.0082 + wz * 0.0056 + seed_f * 0.4)
	var m2: float = cos(wx * 0.0064 - wz * 0.0092 + seed_f * 0.8)
	var mount_sample: float = m1 * m2

	var big_mountain: float = 0.0
	if mount_sample > 0.38:
		var norm_peak: float = (mount_sample - 0.38) / 0.62
		norm_peak = norm_peak * norm_peak * (3.0 - 2.0 * norm_peak)
		big_mountain = pow(norm_peak, 1.65) * 11.5

	# Гряды плавно поднимаются вдали от дороги каравана (|wx| > 26м)
	var road_mount_mask: float = clampf((absf(wx) - 26.0) / 34.0, 0.0, 1.0)
	road_mount_mask = road_mount_mask * road_mount_mask * (3.0 - 2.0 * road_mount_mask)
	big_mountain *= road_mount_mask

	var wild_h: float = gentle_dunes + big_mountain

	# Пересохшие русла рек (вади / wadis), пересекающие пустыню
	var wadi_curve: float = sin(wz * 0.011 + seed_f * 1.4) * 32.0 + wx * 0.35
	var wadi_band: float = absf(sin(wadi_curve * 0.045 + seed_f))
	if wadi_band < 0.18 and absf(wx) > 8.0:
		var w_depth: float = (1.0 - wadi_band / 0.18)
		wild_h -= w_depth * w_depth * 1.85

	var cyc_z: float = wz if wz >= -2400.0 else -fposmod(-wz, 2400.0)

	# А. Красный Каньон (Z от -550м до -1250м): плавные естественные террасы без угловатых ступенек
	if cyc_z <= -550.0 and cyc_z >= -1250.0:
		var canyon_blend: float = clampf((-550.0 - cyc_z) / 80.0, 0.0, 1.0) * clampf((cyc_z - (-1250.0)) / 80.0, 0.0, 1.0)
		if absf(wx) > 9.0:
			var cliff_t: float = clampf((absf(wx) - 9.0) / 22.0, 0.0, 1.0)
			var smooth_terrace: float = cliff_t * cliff_t * (3.0 - 2.0 * cliff_t)
			var mesa_noise: float = sin(wz * 0.032 + seed_f * 2.1) * 1.4 + cos(wx * 0.022 + seed_f) * 1.1
			var canyon_wall: float = (smooth_terrace * 6.8 + mesa_noise * cliff_t) * canyon_blend
			wild_h += canyon_wall

	# Б. Токсичная Кибер-Пустошь (Z от -1250м до -1850м): кислотные провалы, радиоактивные кратеры
	if cyc_z <= -1250.0 and cyc_z >= -1850.0:
		var toxic_blend: float = clampf((-1250.0 - cyc_z) / 80.0, 0.0, 1.0) * clampf((cyc_z - (-1850.0)) / 80.0, 0.0, 1.0)
		if absf(wx) > 7.0:
			var crater_sample: float = sin(wx * 0.045 + wz * 0.032 + seed_f) * cos(wx * 0.034 - wz * 0.042 + seed_f * 1.7)
			var crater_h: float = crater_sample * 2.8 * toxic_blend
			wild_h += crater_h

	# В. Белое Море / Солончак (Z от -1850м до -2400м): плоские соляные плато с редкими останцами
	if cyc_z < -1850.0:
		var salt_blend: float = clampf((-1850.0 - cyc_z) / 90.0, 0.0, 1.0) * clampf((cyc_z - (-2400.0)) / 90.0, 0.0, 1.0)
		wild_h = lerpf(wild_h, gentle_dunes * 0.22, salt_blend * 0.85)

	# 3. Сглаженный тракт каравана по центру дороги (|wx| < 5.0м)
	# Дорога практически плоская и комфортная для каравана (перепад всего ±0.2м)
	var road_dist: float = absf(wx)
	var road_blend: float = clampf((road_dist - 3.5) / 10.0, 0.0, 1.0)
	road_blend = road_blend * road_blend * (3.0 - 2.0 * road_blend)

	var road_wave: float = sin(wz * 0.020 + seed_f) * 0.20

	var h: float = lerpf(road_wave, wild_h, road_blend)

	# 4. Стартовая площадка в точке высадки каравана (X=0, Z=0)
	var start_dist: float = sqrt(wx * wx + wz * wz)
	if start_dist < 28.0:
		var start_blend: float = clampf(start_dist / 28.0, 0.0, 1.0)
		start_blend = start_blend * start_blend * (3.0 - 2.0 * start_blend)
		h = lerpf(0.0, h, start_blend)

	return h

func get_terrain_height(wx: float, wz: float) -> float:
	var h: float = get_raw_terrain_height(wx, wz)

	# 1. Детерминированное выравнивание лагерей выживших по центру дороги (независимо от порядка стриминга)
	var camp_chunk_y: int = int(round(wz / chunk_size))
	if is_camp_coord(Vector2i(0, camp_chunk_y)):
		var camp_center_z: float = float(camp_chunk_y) * chunk_size
		var dx_c: float = wx
		var dz_c: float = wz - camp_center_z
		var d_c: float = sqrt(dx_c * dx_c + dz_c * dz_c)
		var camp_outer: float = 32.0
		var camp_inner: float = 18.0
		if d_c < camp_outer:
			var base_camp_h: float = get_raw_terrain_height(0.0, camp_center_z)
			var blend_c: float = clampf((d_c - camp_inner) / (camp_outer - camp_inner), 0.0, 1.0)
			blend_c = blend_c * blend_c * (3.0 - 2.0 * blend_c)
			h = lerpf(base_camp_h, h, blend_c)

	# 2. Выравнивание фундамента под постройки и лагеря из реестра (POI & Camp Foundation Leveling)
	for p_coord in spawned_pois.keys():
		var data: Dictionary = spawned_pois[p_coord]
		var c_world_x: float = float(p_coord.x) * chunk_size
		var c_world_z: float = float(p_coord.y) * chunk_size
		var p_x: float = c_world_x + data.get("side_x", data.get("x", 0.0))
		var p_z: float = c_world_z + data.get("z", 0.0)

		var dx: float = wx - p_x
		var dz: float = wz - p_z
		var d: float = sqrt(dx * dx + dz * dz)
		var poi_type: String = data.get("type", "")
		var level_radius: float = 30.0 if poi_type == "outpost_camp" else 28.0
		var inner_radius: float = 18.0 if poi_type == "outpost_camp" else 15.0
		if d < level_radius:
			var base_h: float = get_raw_terrain_height(p_x, p_z)
			var blend: float = clampf((d - inner_radius) / (level_radius - inner_radius), 0.0, 1.0)
			blend = blend * blend * (3.0 - 2.0 * blend)
			h = lerpf(base_h, h, blend)

	return h

func get_terrain_normal(wx: float, wz: float) -> Vector3:
	var eps: float = 0.5
	var h_l: float = get_terrain_height(wx - eps, wz)
	var h_r: float = get_terrain_height(wx + eps, wz)
	var h_d: float = get_terrain_height(wx, wz - eps)
	var h_u: float = get_terrain_height(wx, wz + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_d - h_u).normalized()

func get_footprint_min_height(wx: float, wz: float, radius: float) -> float:
	var min_h: float = get_terrain_height(wx, wz)
	if radius <= 0.05:
		return min_h
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0)
		var h: float = get_terrain_height(wx + cos(a) * radius, wz + sin(a) * radius)
		if h < min_h:
			min_h = h
	return min_h

func make_ground_basis(wx: float, wz: float, yaw: float, slope_blend: float = 1.0, max_tilt_deg: float = 26.0) -> Basis:
	var n: Vector3 = get_terrain_normal(wx, wz)
	var up: Vector3 = Vector3.UP.lerp(n, clampf(slope_blend, 0.0, 1.0)).normalized()
	var max_rad: float = deg_to_rad(max_tilt_deg)
	var ang: float = up.angle_to(Vector3.UP)
	if ang > max_rad and ang > 0.0001:
		var axis: Vector3 = Vector3.UP.cross(up).normalized()
		up = Vector3.UP.rotated(axis, max_rad).normalized()
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := fwd.cross(up).normalized()
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	var ortho_fwd := up.cross(right).normalized()
	return Basis(right, up, -ortho_fwd).orthonormalized()

func _ready() -> void:
	randomize()
	if world_seed == 0:
		world_seed = randi() & 0x7FFFFFFF
		if world_seed == 0:
			world_seed = 1337
	_cleanup_old_static_world()
	_init_shared_resources()
	# Мгновенная генерация начальных 49 чанков вокруг точки старта
	_update_chunks(true)

func send_full_sync_to_peer(peer_id: int) -> void:
	rpc_id(peer_id, "sync_world_seed", world_seed)

@rpc("authority", "reliable")
func sync_world_seed(new_seed: int) -> void:
	set_world_seed(new_seed)

func set_world_seed(new_seed: int) -> void:
	if world_seed == new_seed:
		return
	world_seed = new_seed
	# Полная перегенерация чанков под сид сервера
	for coord in active_chunks.keys():
		var c = active_chunks[coord]
		if is_instance_valid(c):
			c.queue_free()
	active_chunks.clear()
	spawned_pois.clear()
	spawned_gas_stations.clear()
	spawned_oases.clear()
	current_center_coord = Vector2i(999999, 999999)
	_update_chunks(true)

var _pending_chunk_queue: Array[Vector2i] = []
var _rock_shapes_cache: Dictionary = {}

func _process(delta: float) -> void:
	update_timer += delta
	if update_timer >= UPDATE_INTERVAL:
		update_timer = 0.0
		_update_chunks(false)
	if not _pending_chunk_queue.is_empty():
		var next_coord: Vector2i = _pending_chunk_queue.pop_front()
		if not active_chunks.has(next_coord):
			_spawn_chunk(next_coord)

# Удаление старых статичных объектов начальной сцены (чтобы не дублировать чанки и не вызывать Z-fighting)
func _cleanup_old_static_world() -> void:
	var old_floor := get_node_or_null("../Floor") as StaticBody3D
	if old_floor:
		old_floor.queue_free()

	for r_name in ["../RockDistant1", "../RockDistant2", "../RockDistant3"]:
		var r_node := get_node_or_null(r_name)
		if r_node:
			r_node.queue_free()

func _init_shared_resources() -> void:
	# Единый меш и форма коллизии пола для всех чанков
	shared_floor_mesh = BoxMesh.new()
	shared_floor_mesh.size = Vector3(chunk_size, 0.4, chunk_size)

	shared_floor_shape = BoxShape3D.new()
	shared_floor_shape.size = Vector3(chunk_size, 0.4, chunk_size)

	# Получение шейдера песка от WorldSetup или создание резервного
	var world_node : Node = null
	if get_tree():
		world_node = get_tree().current_scene
	if world_node and world_node.has_method("get_sand_material"):
		sand_material = world_node.get_sand_material()

	if sand_material == null:
		var shader := load("res://shaders/sand.gdshader") as Shader
		if shader:
			sand_material = ShaderMaterial.new()
			sand_material.shader = shader
			sand_material.set_shader_parameter("sand_light",      Color(0.96, 0.84, 0.58))
			sand_material.set_shader_parameter("sand_mid",        Color(0.82, 0.66, 0.38))
			sand_material.set_shader_parameter("sand_dark",       Color(0.62, 0.46, 0.22))
			sand_material.set_shader_parameter("texture_scale",   0.085)
			sand_material.set_shader_parameter("ripple_strength", 0.36)
			sand_material.set_shader_parameter("roughness_base",  0.86)
			sand_material.set_shader_parameter("specular_amt",    0.16)

	# Материалы для песчаных скал
	mat_rock = StandardMaterial3D.new()
	mat_rock.albedo_color = Color(0.58, 0.44, 0.28)
	mat_rock.roughness = 0.95

	mat_rock_dark = StandardMaterial3D.new()
	mat_rock_dark.albedo_color = Color(0.42, 0.32, 0.20)
	mat_rock_dark.roughness = 0.95

	# PBR-материал Красного Каньона (Red Canyon Badlands)
	mat_canyon_terrain = StandardMaterial3D.new()
	mat_canyon_terrain.albedo_color = Color(0.74, 0.40, 0.28)
	mat_canyon_terrain.roughness = 0.90
	var tex_canyon := PropModels3D._load_tex("red_canyon_rock.png")
	if tex_canyon:
		mat_canyon_terrain.albedo_texture = tex_canyon
		mat_canyon_terrain.uv1_scale = Vector3(0.08, 0.08, 0.08)
		mat_canyon_terrain.uv1_triplanar = true

	# Материал Выжженной Кибер-Пустоши (Scorched Wasteland - черная/пепельная растрескавшаяся земля без зелени)
	mat_toxic_terrain = StandardMaterial3D.new()
	mat_toxic_terrain.albedo_color = Color(0.85, 0.82, 0.80)
	mat_toxic_terrain.roughness = 0.88
	mat_toxic_terrain.emission_enabled = false
	var tex_scorched := PropModels3D._load_tex("scorched_earth.png")
	if tex_scorched:
		mat_toxic_terrain.albedo_texture = tex_scorched
		mat_toxic_terrain.uv1_scale = Vector3(0.08, 0.08, 0.08)
		mat_toxic_terrain.uv1_triplanar = true

	# Прогрев кэша сцен и коллизий скал/бочек при старте, чтобы не было фризов в пути
	PropModels3D._ensure_materials()
	PropModels3D._load_barrel_scene("rusty")
	PropModels3D._load_barrel_scene("toxic")
	PropModels3D._load_barrel_scene("red")
	for i in range(ROCK_GLB_PATHS.size()):
		_get_rock_scene(i)

# =========================================================================
# УПРАВЛЕНИЕ ЧАНКАМИ (СТРИМИНГ МИРА)
# =========================================================================
func _get_target_pos() -> Vector3:
	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if caravan and is_instance_valid(caravan):
		return caravan.global_position

	var players: Array = get_tree().get_nodes_in_group("player")
	for p: Node in players:
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			return (p as Node3D).global_position

	return Vector3.ZERO

func _update_chunks(force: bool) -> void:
	var target_pos := _get_target_pos()
	var center_cx: int = int(round(target_pos.x / chunk_size))
	var center_cz: int = int(round(target_pos.z / chunk_size))
	var new_center := Vector2i(center_cx, center_cz)

	if new_center == current_center_coord and not force:
		return

	current_center_coord = new_center

	# 1. Загрузка новых чанков в радиусе load_radius (тайм-слайсинг: при старте только 3x3 синхронно, остальные по 1 на кадр)
	var needed: Array[Vector2i] = []
	for dx in range(-load_radius, load_radius + 1):
		for dz in range(-load_radius, load_radius + 1):
			var coord := Vector2i(center_cx + dx, center_cz + dz)
			if not active_chunks.has(coord):
				if force and abs(dx) <= 1 and abs(dz) <= 1:
					_spawn_chunk(coord)
				elif not _pending_chunk_queue.has(coord):
					needed.append(coord)

	for c_q in needed:
		_pending_chunk_queue.append(c_q)

	var max_dist: int = load_radius + unload_margin
	# Убираем из очереди чанки, которые уже ушли за пределы видимости, и сортируем от ближайшего
	var q_i := _pending_chunk_queue.size() - 1
	while q_i >= 0:
		var qc := _pending_chunk_queue[q_i]
		if active_chunks.has(qc) or abs(qc.x - center_cx) > max_dist or abs(qc.y - center_cz) > max_dist:
			_pending_chunk_queue.remove_at(q_i)
		q_i -= 1
	if _pending_chunk_queue.size() > 1:
		_pending_chunk_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.distance_squared_to(new_center) < b.distance_squared_to(new_center)
		)

	# 2. Выгрузка устаревших чанков за пределами load_radius + unload_margin
	var to_remove: Array[Vector2i] = []
	for coord: Vector2i in active_chunks.keys():
		if abs(coord.x - center_cx) > max_dist or abs(coord.y - center_cz) > max_dist:
			to_remove.append(coord)

	for coord: Vector2i in to_remove:
		var c_node: Node3D = active_chunks[coord]
		if is_instance_valid(c_node):
			c_node.queue_free()
		active_chunks.erase(coord)

# =========================================================================
# ГЕНЕРАЦИЯ ОДНОГО ЧАНКА
# =========================================================================
func _get_chunk_seed(cx: int, cz: int) -> int:
	# Мультипликативное хеширование координат чанка с уникальным сидом мира
	var h: int = (cx * 73856093) ^ (cz * 19349663) ^ (world_seed * 83492791)
	return abs(h)

func _spawn_chunk(coord: Vector2i) -> void:
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d_%d" % [coord.x, coord.y]
	# Центр чанка в мировых координатах
	chunk.position = Vector3(float(coord.x) * chunk_size, 0.0, float(coord.y) * chunk_size)
	add_child(chunk)
	active_chunks[coord] = chunk

	# 1. Сначала размещаем постройки и регистрируем spawned_pois, чтобы рельеф выровнялся ДО генерации пола и коллайдера
	var rng := RandomNumberGenerator.new()
	rng.seed = _get_chunk_seed(coord.x, coord.y)

	_populate_chunk_scenery(chunk, coord, rng)

	# 2. Секция пола чанка (плотная сетка 44x44 с физической коллизией уже по выровненному рельефу)
	_build_chunk_floor(chunk, coord)

func _build_chunk_floor(chunk: Node3D, coord: Vector2i) -> void:
	var body := StaticBody3D.new()
	body.name = "ChunkFloor"

	var chunk_origin_x: float = float(coord.x) * chunk_size
	var chunk_origin_z: float = float(coord.y) * chunk_size

	# Единый бесшовный мульти-биомный шейдер для всех чанков; стандартные материалы — только как резерв
	var chosen_mat: Material = sand_material
	if chosen_mat == null:
		if chunk_origin_z <= -550.0 and chunk_origin_z >= -1250.0 and mat_canyon_terrain:
			chosen_mat = mat_canyon_terrain
		elif chunk_origin_z < -1250.0 and chunk_origin_z >= -1850.0 and mat_toxic_terrain:
			chosen_mat = mat_toxic_terrain

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if chosen_mat:
		st.set_material(chosen_mat)

	var steps: int = 32
	var step_sz: float = chunk_size / float(steps)
	var half: float = chunk_size * 0.5
	var grid_w: int = steps + 3
	var heights := PackedFloat32Array()
	heights.resize(grid_w * grid_w)

	# Сэмплируем высоту один раз в кэш-сетку (с каймой 1 ячейка для бесшовных нормалей на стыках чанков)
	for gz in range(grid_w):
		var local_z: float = float(gz - 1) * step_sz - half
		var world_z: float = chunk_origin_z + local_z
		var row_off: int = gz * grid_w
		for gx in range(grid_w):
			var local_x: float = float(gx - 1) * step_sz - half
			var world_x: float = chunk_origin_x + local_x
			heights[row_off + gx] = get_terrain_height(world_x, world_z)

	var inv_2step: float = 1.0 / (2.0 * step_sz)

	# 1. Генерация вершин песчаных дюн из кэша высот
	for iz in range(steps + 1):
		var local_z: float = float(iz) * step_sz - half
		var v: float = float(iz) / float(steps)
		var gz: int = iz + 1
		var row_c: int = gz * grid_w
		var row_m: int = (gz - 1) * grid_w
		var row_p: int = (gz + 1) * grid_w

		for ix in range(steps + 1):
			var local_x: float = float(ix) * step_sz - half
			var u: float = float(ix) / float(steps)
			var gx: int = ix + 1

			var h: float = heights[row_c + gx]
			var dx_h: float = (heights[row_c + gx + 1] - heights[row_c + gx - 1]) * inv_2step
			var dz_h: float = (heights[row_p + gx] - heights[row_m + gx]) * inv_2step
			var n: Vector3 = Vector3(-dx_h, 1.0, -dz_h).normalized()

			st.set_normal(n)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(local_x, h, local_z))

	# 2. Построение треугольников
	for iz in range(steps):
		var row_a: int = iz * (steps + 1)
		var row_b: int = (iz + 1) * (steps + 1)
		for ix in range(steps):
			var i0: int = row_a + ix
			var i1: int = row_a + ix + 1
			var i2: int = row_b + ix
			var i3: int = row_b + ix + 1

			# Треугольник 1
			st.add_index(i0)
			st.add_index(i1)
			st.add_index(i2)

			# Треугольник 2
			st.add_index(i1)
			st.add_index(i3)
			st.add_index(i2)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if chosen_mat:
		mi.material_override = chosen_mat
	body.add_child(mi)

	var col_shape := mesh.create_trimesh_shape()
	if col_shape:
		var col := CollisionShape3D.new()
		col.shape = col_shape
		body.add_child(col)

	chunk.add_child(body)

# Создание экземпляра постройки по типу
func _create_poi_node(p_type: String) -> Node3D:
	match p_type:
		"gas_station":
			return RoadEvents3D.create_gas_station()
		"oasis":
			return RoadEvents3D.create_oasis()
		"crawl_shelter":
			return RoadEvents3D.create_crawlspace_shelter_ruins()
		"ancient_ruins":
			return RoadEvents3D.create_ancient_ruins()
		"bunker_ruins":
			return RoadEvents3D.create_bunker_ruins()
		"plane_wreck":
			return RoadEvents3D.create_plane_wreck_ruins()
		"clay_ruins":
			return RoadEvents3D.create_clay_ruins()
		"radar_tower":
			return RoadEvents3D.create_radar_tower_ruins()
		"convoy_ambush":
			return RoadEvents3D.create_convoy_ambush_ruins()
		"solar_farm":
			return RoadEvents3D.create_solar_farm_ruins()
		"missile_silo":
			return RoadEvents3D.create_missile_silo_ruins()
		"outpost_camp":
			return RoadEvents3D.create_outpost_camp()
		_:
			return RoadEvents3D.create_gas_station()

# Проверка дистанции до любых уже размещенных построек/развалин с лутом (минимум min_dist чанков)
func _is_far_enough_from_pois(coord: Vector2i, min_dist: int = MIN_POI_CHUNK_DIST) -> bool:
	for p_coord: Vector2i in spawned_pois.keys():
		# На дороге (X=0) проверяем продольное расстояние по Z
		if coord.x == 0 and p_coord.x == 0:
			if abs(coord.y - p_coord.y) < min_dist:
				return false
		# В 2D пространстве чанков
		var d: float = Vector2(coord).distance_to(Vector2(p_coord))
		if d < float(min_dist):
			return false
	return true

# Выбор типа развалины / постройки
func _pick_random_poi_type(rng: RandomNumberGenerator, is_road: bool) -> String:
	var roll := rng.randf()
	if is_road:
		if roll < 0.13: return "gas_station"
		elif roll < 0.24: return "oasis"
		elif roll < 0.34: return "crawl_shelter"
		elif roll < 0.44: return "ancient_ruins"
		elif roll < 0.54: return "bunker_ruins"
		elif roll < 0.64: return "plane_wreck"
		elif roll < 0.73: return "clay_ruins"
		elif roll < 0.82: return "convoy_ambush"
		elif roll < 0.90: return "radar_tower"
		elif roll < 0.95: return "solar_farm"
		else: return "missile_silo"
	else:
		if roll < 0.14: return "crawl_shelter"
		elif roll < 0.27: return "ancient_ruins"
		elif roll < 0.39: return "plane_wreck"
		elif roll < 0.51: return "bunker_ruins"
		elif roll < 0.61: return "clay_ruins"
		elif roll < 0.72: return "radar_tower"
		elif roll < 0.82: return "solar_farm"
		elif roll < 0.91: return "missile_silo"
		elif roll < 0.96: return "convoy_ambush"
		else: return "oasis"

func _populate_starting_location(chunk: Node3D, coord: Vector2i, rng: RandomNumberGenerator, exclusion_zones: Array[Vector3]) -> void:
	# Безопасная зона спавна каравана, осла и игроков (радиус 10м вокруг центра X=0, Z=0)
	exclusion_zones.append(Vector3(0.0, 0.0, 10.0))

	if spawned_pois.has(coord):
		var data: Dictionary = spawned_pois[coord]
		var p_type: String = data.get("type", "gas_station")
		var node := _create_poi_node(p_type)
		node.rotation.y = data.get("rot", 0.0)
		var sx: float = data.get("side_x", 16.0)
		var sz: float = data.get("z", 0.0)
		var sy: float = get_terrain_height(chunk.position.x + sx, chunk.position.z + sz)
		node.position = Vector3(sx, sy - 0.06, sz)
		chunk.add_child(node)
		_setup_poi_loot_crate(node, coord, p_type)
		exclusion_zones.append(Vector3(sx, sz, 18.0))
		return

	# Случайная генерация стартовой локации:
	# 75% вероятность — старт каравана прямо возле полноценной постройки или развалин!
	# (Заброшенная заправка, цветущий оазис с пальмами, древний храм, бункер, упавший самолет, глиняный караван-сарай или тайник)
	var roll := rng.randf()
	if roll < 0.75:
		var p_type := _pick_random_poi_type(rng, true)
		var side_x: float = 16.0 if rng.randf() < 0.5 else -16.0
		var goodie_z: float = rng.randf_range(-12.0, 12.0)
		var rot_y: float = deg_to_rad(-90.0 if side_x > 0.0 else 90.0)
		if p_type == "oasis" or p_type == "ancient_ruins" or p_type == "clay_ruins" or p_type == "crawl_shelter":
			rot_y += deg_to_rad(rng.randf_range(-15.0, 15.0))

		spawned_pois[coord] = { "type": p_type, "side_x": side_x, "z": goodie_z, "rot": rot_y }
		var node := _create_poi_node(p_type)
		node.rotation.y = rot_y
		var sy: float = get_terrain_height(chunk.position.x + side_x, chunk.position.z + goodie_z)
		node.position = Vector3(side_x, sy - 0.10, goodie_z)
		chunk.add_child(node)
		_setup_poi_loot_crate(node, coord, p_type)
		exclusion_zones.append(Vector3(side_x, goodie_z, 18.0))
		if p_type == "gas_station":
			spawned_gas_stations[coord] = spawned_pois[coord]
		elif p_type == "oasis":
			spawned_oases[coord] = spawned_pois[coord]
	else:
		# 25% вероятность — аутентичный стартовый лагерь караванщиков в пустоши:
		# разбитые машины, склад горючего, дорожные знаки и стартовый ящик припасов
		var camp_side: float = 13.0 if rng.randf() < 0.5 else -13.0
		var camp_z: float = rng.randf_range(-10.0, 10.0)
		exclusion_zones.append(Vector3(camp_side, camp_z, 14.0))

		# Разбитая машина на обочине лагеря
		var car_y: float = get_terrain_height(chunk.position.x + camp_side, chunk.position.z + camp_z - 3.5)
		_create_car(chunk, Vector3(camp_side, car_y, camp_z - 3.5), rng.randf_range(0.95, 1.2), rng.randf_range(0.0, TAU))
		# Склад топливных бочек
		var drums_offset: float = -2.5 if camp_side > 0.0 else 2.5
		var drums_y: float = get_terrain_height(chunk.position.x + camp_side + drums_offset, chunk.position.z + camp_z + 2.5)
		_create_oil_drums(chunk, Vector3(camp_side + drums_offset, drums_y, camp_z + 2.5), 1.0, deg_to_rad(15.0))
		# Дорожный указатель
		var sign_y: float = get_terrain_height(chunk.position.x + camp_side * 0.65, chunk.position.z + camp_z)
		_create_road_sign(chunk, Vector3(camp_side * 0.65, sign_y, camp_z), 1.0, deg_to_rad(180.0 if camp_side > 0.0 else 0.0))
		# Каменный ориентир
		var cairn_y: float = get_terrain_height(chunk.position.x + camp_side, chunk.position.z + camp_z + 4.5)
		_create_cairn(chunk, Vector3(camp_side, cairn_y, camp_z + 4.5), 1.2, 0.0)

		# Стартовый ящик с припасами на привале караванщиков
		var starter_crate := RoadEvents3D._create_loot_crate("ЗАБРАТЬ СТАРТОВЫЕ ПРИПАСЫ [E]", true)
		var crate_y: float = get_terrain_height(chunk.position.x + camp_side, chunk.position.z + camp_z)
		starter_crate.position = Vector3(camp_side, crate_y - 0.06, camp_z)
		chunk.add_child(starter_crate)
		_setup_poi_loot_crate(starter_crate, coord)

func _populate_chunk_scenery(chunk: Node3D, coord: Vector2i, rng: RandomNumberGenerator) -> void:
	var is_spawn_center: bool = (coord == Vector2i(0, 0))
	var half: float = (chunk_size * 0.5) - 3.0
	var exclusion_zones: Array[Vector3] = [] # x, z, radius

	# 0. Процедурные события на центральном тракте каравана (coord.x == 0)
	if is_spawn_center:
		_populate_starting_location(chunk, coord, rng, exclusion_zones)
	elif coord.x == 0 and coord.y < 0:
		# Спавн укрепленного лагеря выживших в 3 раза чаще (каждые 3 чанка: -3, -6, -9, ...)
		var is_camp: bool = is_camp_coord(coord)

		if spawned_pois.has(coord):
			var data: Dictionary = spawned_pois[coord]
			var p_type: String = data.get("type", "gas_station")
			var node := _create_poi_node(p_type)
			node.rotation.y = data.get("rot", 0.0)
			var sx: float = data.get("side_x", data.get("x", 0.0))
			var sz: float = data.get("z", 0.0)
			var sy: float = get_terrain_height(chunk.position.x + sx, chunk.position.z + sz)
			node.position = Vector3(sx, sy - 0.06, sz)
			chunk.add_child(node)
			if node != null and ("camp_id" in node):
				node.set("camp_id", "%d_%d" % [coord.x, coord.y])
				# Синхронизация открытых ворот, если они уже открыты в сети
				var net_mgr := _get_net_mgr()
				if net_mgr != null and "opened_camp_gates" in net_mgr and net_mgr.opened_camp_gates.has(node.get("camp_id")):
					if node.has_method("apply_open_exit_gate"):
						node.apply_open_exit_gate()
			else:
				_setup_poi_loot_crate(node, coord)
			exclusion_zones.append(Vector3(sx, sz, 28.0 if p_type == "outpost_camp" else 18.0))

		elif is_camp:
			# Спавн укрепленного лагеря прямо на караванном тракте (X=0) с абсолютным приоритетом
			var camp_node := _create_poi_node("outpost_camp")
			if camp_node != null:
				camp_node.set("camp_id", "%d_%d" % [coord.x, coord.y])
				var camp_y: float = get_terrain_height(chunk.position.x, chunk.position.z)
				camp_node.position = Vector3(0.0, camp_y - 0.06, 0.0)
				chunk.add_child(camp_node)
				exclusion_zones.append(Vector3(0.0, 0.0, 28.0))
				spawned_pois[coord] = { "type": "outpost_camp", "side_x": 0.0, "x": 0.0, "z": 0.0, "rot": 0.0 }
				var net_mgr_c := _get_net_mgr()
				if net_mgr_c != null and "opened_camp_gates" in net_mgr_c and net_mgr_c.opened_camp_gates.has(camp_node.get("camp_id")):
					if camp_node.has_method("apply_open_exit_gate"):
						camp_node.apply_open_exit_gate()

		else:
			# Не спавним дорожные строения в чанках, вплотную примыкающих к лагерю (подступы чистые)
			var near_camp: bool = is_camp_coord(Vector2i(0, coord.y - 1)) or is_camp_coord(Vector2i(0, coord.y + 1))
			var can_poi: bool = (coord.y <= -1) and not near_camp and _is_far_enough_from_pois(coord, rng.randi_range(2, 3))

			# 85% вероятность наличия дорожного события в чанке
			if rng.randf() < 0.85:
				if can_poi and rng.randf() < 0.82:
					var p_type := _pick_random_poi_type(rng, true)
					var side_x: float = 14.5 if rng.randf() < 0.5 else -14.5
					var goodie_z: float = rng.randf_range(-22.0, 22.0)
					var rot_y: float = deg_to_rad(-90.0 if side_x > 0.0 else 90.0)
					if p_type == "oasis" or p_type == "ancient_ruins" or p_type == "clay_ruins" or p_type == "crawl_shelter":
						rot_y += deg_to_rad(randf_range(-15.0, 15.0))

					spawned_pois[coord] = { "type": p_type, "side_x": side_x, "z": goodie_z, "rot": rot_y }
					var node := _create_poi_node(p_type)
					node.rotation.y = rot_y
					var sy: float = get_terrain_height(chunk.position.x + side_x, chunk.position.z + goodie_z)
					node.position = Vector3(side_x, sy - 0.10, goodie_z)
					chunk.add_child(node)
					_setup_poi_loot_crate(node, coord, p_type)
					exclusion_zones.append(Vector3(side_x, goodie_z, 18.0))
					if p_type == "gas_station":
						spawned_gas_stations[coord] = spawned_pois[coord]
					elif p_type == "oasis":
						spawned_oases[coord] = spawned_pois[coord]

				else:
					# --- ДОРОЖНОЕ ПРЕПЯТСТВИЕ ---
					var obst_id: String = "%d_%d" % [coord.x, coord.y]
					var net_mgr_o := _get_net_mgr()
					if net_mgr_o == null or not ("cleared_obstacles" in net_mgr_o) or not net_mgr_o.cleared_obstacles.has(obst_id):
						var obst_type: int = rng.randi() % 3
						var obst_node: Node3D = null
						match obst_type:
							0:
								obst_node = RoadEvents3D.create_road_barricade()
							1:
								obst_node = RoadEvents3D.create_wreck_blockade()
							_:
								obst_node = RoadEvents3D.create_rockfall_blockade()

						obst_node.name = "RoadObstacle"
						obst_node.set_meta("obstacle_id", obst_id)
						var obst_z: float = rng.randf_range(-32.0, 32.0)
						var ox: float = chunk.position.x
						var oz: float = chunk.position.z + obst_z
						var obst_y: float = get_footprint_min_height(ox, oz, 2.2)
						obst_node.position = Vector3(0.0, obst_y - 0.14, obst_z)
						obst_node.basis = make_ground_basis(ox, oz, 0.0, 0.85, 20.0)
						chunk.add_child(obst_node)
						exclusion_zones.append(Vector3(0.0, obst_z, 14.0))

		if not is_camp_coord(coord) and coord.y <= -1 and abs(coord.y) % 3 == 1:
			_spawn_roadside_traveler(chunk, coord, rng, exclusion_zones)

	# В диких боковых чанках (coord.x != 0) развалины и постройки в глубине пустыни (шанс 6.8%)
	elif coord.x != 0 and abs(coord.y) > 0:
		if spawned_pois.has(coord):
			var data: Dictionary = spawned_pois[coord]
			var p_type: String = data.get("type", "ancient_ruins")
			var node := _create_poi_node(p_type)
			node.rotation.y = data.get("rot", 0.0)
			var wx: float = data.get("x", 0.0)
			var wz: float = data.get("z", 0.0)
			var wy: float = get_terrain_height(chunk.position.x + wx, chunk.position.z + wz)
			node.position = Vector3(wx, wy - 0.06, wz)
			chunk.add_child(node)
			_setup_poi_loot_crate(node, coord, p_type)
			exclusion_zones.append(Vector3(wx, wz, 18.0))

		elif rng.randf() < 0.115 and _is_far_enough_from_pois(coord, 2):
			# В дикой пустыне спавнятся развалины храмов, обломки самолетов, бункеры, караван-сараи, засыпанные схроны
			var p_type := _pick_random_poi_type(rng, false)
			var wild_z: float = rng.randf_range(-26.0, 26.0)
			var wild_x: float = rng.randf_range(-26.0, 26.0)
			var rot_y: float = rng.randf_range(0.0, TAU)

			spawned_pois[coord] = { "type": p_type, "x": wild_x, "z": wild_z, "rot": rot_y }
			var wild_node := _create_poi_node(p_type)
			wild_node.rotation.y = rot_y
			var wild_y: float = get_terrain_height(chunk.position.x + wild_x, chunk.position.z + wild_z)
			wild_node.position = Vector3(wild_x, wild_y - 0.10, wild_z)
			chunk.add_child(wild_node)
			_setup_poi_loot_crate(wild_node, coord, p_type)
			exclusion_zones.append(Vector3(wild_x, wild_z, 18.0))
			if p_type == "gas_station":
				spawned_gas_stations[coord] = spawned_pois[coord]
			elif p_type == "oasis":
				spawned_oases[coord] = spawned_pois[coord]

	# Вспомогательная лямбда проверки попадания в зону исключения
	var is_in_exclusion := func(p: Vector3) -> bool:
		for z: Vector3 in exclusion_zones:
			var dx: float = p.x - z.x
			var dz: float = p.z - z.y
			if (dx * dx + dz * dz) < (z.z * z.z):
				return true
		return false

	# 1. Засохшие деревья (1-3 на чанк)
	var tree_count: int = rng.randi_range(1, 3)
	for i in range(tree_count):
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true)
		if is_in_exclusion.call(pos):
			continue
		var s: float = rng.randf_range(0.85, 1.35)
		var rot_y: float = rng.randf_range(0.0, TAU)
		_create_tree(chunk, pos, s, rot_y)

	# 2. Кактусы Сагуаро (2-4 на чанк)
	var cactus_count: int = rng.randi_range(2, 4)
	for i in range(cactus_count):
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true)
		if is_in_exclusion.call(pos):
			continue
		var s: float = rng.randf_range(0.85, 1.35)
		var rot_y: float = rng.randf_range(0.0, TAU)
		_create_cactus(chunk, pos, s, rot_y)

	# 3. Разбитые ржавые машины на обочинах (35% шанс)
	if rng.randf() < 0.35:
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 2.0)
		if not is_in_exclusion.call(pos):
			var s: float = rng.randf_range(0.9, 1.25)
			var rot_y: float = rng.randf_range(0.0, TAU)
			_create_car(chunk, pos, s, rot_y)

	# 4. Скальные валуны (50% шанс — укрытия на склонах барханов)
	if rng.randf() < 0.50:
		var rock_count: int = rng.randi_range(1, 2)
		for i in range(rock_count):
			var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 4.0)
			if is_in_exclusion.call(pos):
				continue
			var s: float = rng.randf_range(0.85, 1.4)
			var rot_y: float = rng.randf_range(0.0, TAU)
			_create_rock(chunk, pos, s, rot_y, rng)

	# 5. Черепа и кости в песке (0-2 на чанк)
	var bones_count: int = rng.randi_range(0, 2)
	for i in range(bones_count):
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, false)
		if is_in_exclusion.call(pos):
			continue
		var s: float = rng.randf_range(0.9, 1.3)
		var rot_y: float = rng.randf_range(0.0, TAU)
		_create_bones(chunk, pos, s, rot_y)

	# 6. Перекати-поле (12% шанс на чанк)
	if rng.randf() < 0.12 and TUMBLEWEED_SCENE:
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, false)
		var tw := TUMBLEWEED_SCENE.instantiate() as Node3D
		if tw:
			tw.position = pos + Vector3(0.0, 0.5, 0.0)
			chunk.add_child(tw)

	# 7. Сухие пустынные кустарники (2-5 на чанк)
	var bush_count: int = rng.randi_range(2, 5)
	for i in range(bush_count):
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, false)
		if is_in_exclusion.call(pos):
			continue
		var s: float = rng.randf_range(0.8, 1.35)
		var rot_y: float = rng.randf_range(0.0, TAU)
		_create_bush(chunk, pos, s, rot_y)

	# 8. Каменные туры / ориентиры караванщиков (40% шанс на чанк)
	if rng.randf() < 0.40:
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 1.5)
		if not is_in_exclusion.call(pos):
			var s: float = rng.randf_range(0.9, 1.3)
			var rot_y: float = rng.randf_range(0.0, TAU)
			_create_cairn(chunk, pos, s, rot_y)

	# 9. Заброшенные телеграфные столбы вдоль обочины (35% шанс в придорожных чанках)
	if abs(coord.x) <= 1 and rng.randf() < 0.35:
		var pole_side: float = 7.0 if rng.randf() < 0.5 else -7.0
		var pole_z: float = rng.randf_range(-half * 0.8, half * 0.8)
		var pole_y: float = get_terrain_height(chunk.position.x + pole_side, chunk.position.z + pole_z)
		var pole_pos := Vector3(pole_side, pole_y, pole_z)
		if not is_in_exclusion.call(pole_pos):
			var s: float = rng.randf_range(0.95, 1.15)
			var rot_y: float = rng.randf_range(0.0, TAU)
			_create_telegraph_pole(chunk, pole_pos, s, rot_y)

	# 10. Ржавые дорожные знаки (28% шанс у обочин дороги)
	if abs(coord.x) <= 1 and rng.randf() < 0.28:
		var sign_side: float = 6.0 if rng.randf() < 0.5 else -6.0
		var sign_z: float = rng.randf_range(-half * 0.8, half * 0.8)
		var sign_y: float = get_terrain_height(chunk.position.x + sign_side, chunk.position.z + sign_z)
		var sign_pos := Vector3(sign_side, sign_y, sign_z)
		if not is_in_exclusion.call(sign_pos):
			var s: float = rng.randf_range(0.9, 1.2)
			var rot_y: float = deg_to_rad(90.0 if sign_side < 0.0 else -90.0) + rng.randf_range(-0.3, 0.3)
			_create_road_sign(chunk, sign_pos, s, rot_y)

	# 11. Скопления ржавых бочек и брошенных шин (25% шанс)
	if rng.randf() < 0.25:
		var pos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 2.0)
		if not is_in_exclusion.call(pos):
			var s: float = rng.randf_range(0.9, 1.25)
			var rot_y: float = rng.randf_range(0.0, TAU)
			_create_oil_drums(chunk, pos, s, rot_y)

	# 12. ДЕКОРАЦИИ КРАСНОГО КАНЬОНА (Z от -550м до -1250м)
	var chunk_wz: float = float(coord.y) * chunk_size
	if chunk_wz <= -550.0 and chunk_wz >= -1250.0:
		# Монументальная арка каньона прямо над дорогой в чанке Y = -8 (Z = -960м)
		if coord.x == 0 and coord.y == -8:
			var arch := PropModels3D.create_canyon_arch(16.0, 9.5)
			var arch_y: float = get_terrain_height(chunk.position.x, chunk.position.z)
			arch.position = Vector3(0.0, arch_y - 0.2, 0.0)
			chunk.add_child(arch)
			exclusion_zones.append(Vector3(0.0, 0.0, 15.0))

		# Предупреждающие знаки киборгов на скалах (40% шанс)
		if rng.randf() < 0.40:
			var sign_side: float = (8.5 + rng.randf_range(1.0, 4.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
			var sign_z: float = rng.randf_range(-half * 0.7, half * 0.7)
			var sign_y: float = get_terrain_height(chunk.position.x + sign_side, chunk.position.z + sign_z)
			var c_sign := PropModels3D.create_hazard_warning_sign_mesh(1 if rng.randf() < 0.5 else 0)
			c_sign.position = Vector3(sign_side, sign_y, sign_z)
			c_sign.rotation.y = deg_to_rad(-90.0 if sign_side > 0.0 else 90.0)
			chunk.add_child(c_sign)

	# 13. ДЕКОРАЦИИ ТОКСИЧНОЙ КИБЕР-ПУСТОШИ (Z от -1250м до -1850м)
	elif chunk_wz < -1250.0 and chunk_wz >= -1850.0:
		# Кислотные бассейны со светящейся жижей (50% шанс)
		if rng.randf() < 0.50:
			var pool_side: float = (12.0 + rng.randf_range(2.0, 16.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
			var pool_z: float = rng.randf_range(-half * 0.65, half * 0.65)
			var p_rad: float = rng.randf_range(2.8, 4.2)
			var p_wx: float = chunk.position.x + pool_side
			var p_wz: float = chunk.position.z + pool_z
			var pool_y: float = get_footprint_min_height(p_wx, p_wz, p_rad * 0.85)
			var pool := PropModels3D.create_toxic_pool(p_rad)
			pool.position = Vector3(pool_side, pool_y - 0.12, pool_z)
			pool.basis = make_ground_basis(p_wx, p_wz, rng.randf_range(0.0, TAU), 0.85, 22.0)
			chunk.add_child(pool)
			exclusion_zones.append(Vector3(pool_side, pool_z, 5.0))

		# Кучи электронного мусора и кибер-деталей (45% шанс)
		if rng.randf() < 0.45:
			var scrap_pos := _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 2.0)
			if not is_in_exclusion.call(scrap_pos):
				var scrap := PropModels3D.create_tech_salvage_pile()
				var s_wx: float = chunk.position.x + scrap_pos.x
				var s_wz: float = chunk.position.z + scrap_pos.z
				scrap.position = Vector3(scrap_pos.x, get_footprint_min_height(s_wx, s_wz, 1.1) - 0.10, scrap_pos.z)
				scrap.basis = make_ground_basis(s_wx, s_wz, rng.randf_range(0.0, TAU), 0.85, 24.0)
				chunk.add_child(scrap)
				exclusion_zones.append(Vector3(scrap_pos.x, scrap_pos.z, 2.5))

		# Пики с кибер-черепами (трофеи) вдоль обочины (35% шанс)
		if abs(coord.x) <= 1 and rng.randf() < 0.35:
			var trophy_side: float = 6.2 * (1.0 if rng.randf() < 0.5 else -1.0)
			var trophy_z: float = rng.randf_range(-half * 0.7, half * 0.7)
			var trophy_y: float = get_terrain_height(chunk.position.x + trophy_side, chunk.position.z + trophy_z)
			var trophy := PropModels3D.create_cyborg_spike_trophy()
			trophy.position = Vector3(trophy_side, trophy_y, trophy_z)
			trophy.rotation.y = rng.randf_range(0.0, TAU)
			chunk.add_child(trophy)

	# 14. ДЕКОРАЦИИ БЕЛОГО МОРЯ / СОЛОНЧАКА (salt_flats)
	if get_biome_at_z(chunk_wz) == "salt_flats":
		var salt_count: int = rng.randi_range(1, 3)
		for _si in range(salt_count):
			var spos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 1.5)
			if not is_in_exclusion.call(spos):
				var sp := DesertScenery3D.create_salt_pillar_3d()
				var swx: float = chunk.position.x + spos.x
				var swz: float = chunk.position.z + spos.z
				sp.position = Vector3(spos.x, get_footprint_min_height(swx, swz, 0.8) - 0.12, spos.z)
				sp.basis = make_ground_basis(swx, swz, rng.randf_range(0.0, TAU), 0.35, 16.0)
				chunk.add_child(sp)

	# 15. НОВЫЕ РАНДОМНЫЕ ОРИЕНТИРЫ ВОЙНЫ И ЖИВАЯ АТМОСФЕРА ПУСТЫНИ
	# Остов танка / БТР (16% шанс; в Каньоне и Пустоши чаще)
	var tank_chance: float = 0.24 if get_biome_at_z(chunk_wz) in ["red_canyon", "ash_wasteland"] else 0.14
	if rng.randf() < tank_chance:
		var tpos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 3.0)
		if not is_in_exclusion.call(tpos):
			var twx: float = chunk.position.x + tpos.x
			var twz: float = chunk.position.z + tpos.z
			var tank := DesertScenery3D.create_tank_husk_3d()
			tank.position = Vector3(tpos.x, get_footprint_min_height(twx, twz, 2.2) - 0.22, tpos.z)
			tank.basis = make_ground_basis(twx, twz, rng.randf_range(0.0, TAU), 0.85, 22.0)
			chunk.add_child(tank)
			exclusion_zones.append(Vector3(tpos.x, tpos.z, 4.5))

	# Поваленная ЛЭП-опора (14% шанс)
	if rng.randf() < 0.14:
		var ppos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 2.5)
		if not is_in_exclusion.call(ppos):
			var pwx: float = chunk.position.x + ppos.x
			var pwz: float = chunk.position.z + ppos.z
			var pylon := DesertScenery3D.create_fallen_pylon_3d()
			pylon.position = Vector3(ppos.x, get_footprint_min_height(pwx, pwz, 1.5) - 0.15, ppos.z)
			pylon.basis = make_ground_basis(pwx, pwz, rng.randf_range(0.0, TAU), 0.75, 20.0)
			chunk.add_child(pylon)

	# Упавшая спасательная капсула снабжения в диких чанках (5% шанс) с лутом!
	if coord.x != 0 and abs(coord.y) > 0 and rng.randf() < 0.05:
		var cpos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, true, 3.0)
		if not is_in_exclusion.call(cpos):
			var cwx: float = chunk.position.x + cpos.x
			var cwz: float = chunk.position.z + cpos.z
			var pod := DesertScenery3D.create_supply_pod_3d()
			pod.position = Vector3(cpos.x, get_footprint_min_height(cwx, cwz, 0.8) - 0.10, cpos.z)
			pod.basis = make_ground_basis(cwx, cwz, rng.randf_range(0.0, TAU), 0.45, 18.0)
			chunk.add_child(pod)
			var loot_a := DungeonLoot3D.create_ammo_pickup(Vector3(1.6, 0.25, 0.8))
			pod.add_child(loot_a)
			if rng.randf() < 0.55:
				var loot_b := DungeonLoot3D.create_scrap_parts_pickup(Vector3(-1.4, 0.25, -0.7))
				pod.add_child(loot_b)

	# Пылевой вихрь (12% шанс в диких чанках)
	if coord.x != 0 and rng.randf() < 0.12:
		var dpos: Vector3 = _get_prop_pos(chunk.position.x, chunk.position.z, half, rng, false)
		var devil := DesertScenery3D.create_dust_devil_3d()
		devil.position = dpos
		chunk.add_child(devil)

	# Падальщики высоко в небе над POI или развалинами
	if spawned_pois.has(coord) and rng.randf() < 0.65:
		var vult := DesertScenery3D.create_circling_vultures_3d()
		vult.position = Vector3(0.0, 26.0, 0.0)
		chunk.add_child(vult)

# Расчет позиции объекта с обязательной проверкой свободного коридора дороги каравана
func _get_prop_pos(chunk_wx: float, chunk_wz: float, half: float, rng: RandomNumberGenerator, is_obstacle: bool, extra_clearance: float = 0.0) -> Vector3:
	var lx: float = rng.randf_range(-half, half)
	var lz: float = rng.randf_range(-half, half)

	if is_obstacle:
		var world_x: float = chunk_wx + lx
		var required_clear: float = road_clear_width + extra_clearance
		if abs(world_x) < required_clear:
			var side_sign: float = 1.0 if world_x >= 0.0 else -1.0
			var shift: float = (required_clear + rng.randf_range(1.2, 5.0)) * side_sign
			lx = clampf(shift - chunk_wx, -half, half)

	var ly: float = get_terrain_height(chunk_wx + lx, chunk_wz + lz)
	return Vector3(lx, ly, lz)

# =========================================================================
# ФАБРИКИ 3D ДЕКОРАЦИЙ
# =========================================================================
func _create_tree(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var tree_body := StaticBody3D.new()
	tree_body.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.5 * s) - 0.42 * s, pos.z)
	tree_body.basis = make_ground_basis(wx, wz, rot_y, 0.18, 12.0)

	var model := DesertScenery3D.create_dead_tree_3d()
	model.scale = Vector3(s, s, s)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.height = 4.8 * s
	cyl.radius = 0.45 * s
	col.shape = cyl
	col.position.y = 2.4 * s

	tree_body.add_child(model)
	tree_body.add_child(col)
	parent.add_child(tree_body)

func _create_cactus(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var cact_body := StaticBody3D.new()
	cact_body.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.4 * s) - 0.36 * s, pos.z)
	cact_body.basis = make_ground_basis(wx, wz, rot_y, 0.18, 12.0)

	var model := DesertScenery3D.create_cactus_3d()
	model.scale = Vector3(s, s, s)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.height = 3.0 * s
	cyl.radius = 0.35 * s
	col.shape = cyl
	col.position.y = 1.5 * s

	cact_body.add_child(model)
	cact_body.add_child(col)
	parent.add_child(cact_body)

func _create_car(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var car_body := StaticBody3D.new()
	car_body.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 1.7 * s) - 0.16 * s, pos.z)
	car_body.basis = make_ground_basis(wx, wz, rot_y, 1.0, 26.0)

	var model := DesertScenery3D.create_wrecked_car_3d()
	model.scale = Vector3(s, s, s)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.8 * s, 1.8 * s, 2.2 * s)
	col.shape = box
	col.position.y = 0.9 * s

	car_body.add_child(model)
	car_body.add_child(col)
	parent.add_child(car_body)

func _get_rock_scene(idx: int) -> PackedScene:
	if _rock_scenes_cache.is_empty():
		for p: String in ROCK_GLB_PATHS:
			if ResourceLoader.exists(p):
				var sc := load(p) as PackedScene
				if sc:
					_rock_scenes_cache.append(sc)
	if _rock_scenes_cache.is_empty():
		return null
	return _rock_scenes_cache[idx % _rock_scenes_cache.size()]

func _attach_rock_collisions(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var cached_shape: Shape3D = _rock_shapes_cache.get(mi.mesh, null) as Shape3D
			if cached_shape == null:
				cached_shape = mi.mesh.create_convex_shape(true, true)
				if cached_shape != null:
					_rock_shapes_cache[mi.mesh] = cached_shape
			if cached_shape != null:
				var sb := StaticBody3D.new()
				var cs := CollisionShape3D.new()
				cs.shape = cached_shape
				sb.add_child(cs)
				mi.add_child(sb)
	for child: Node in node.get_children():
		_attach_rock_collisions(child)

func _create_rock(parent: Node3D, pos: Vector3, s: float, rot_y: float, rng: RandomNumberGenerator) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var rock_root := Node3D.new()
	var u_scale: float = rng.randf_range(0.75, 1.35) * s
	rock_root.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 1.0 * u_scale) - 0.24 * u_scale, pos.z)
	rock_root.basis = make_ground_basis(wx, wz, rot_y, 0.85, 28.0)
	rock_root.scale = Vector3(u_scale, u_scale, u_scale)

	var sc := _get_rock_scene(rng.randi())
	if sc:
		var inst := sc.instantiate() as Node3D
		if inst:
			rock_root.add_child(inst)
			_attach_rock_collisions(inst)

	parent.add_child(rock_root)

func _create_bones(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var model := DesertScenery3D.create_skull_bones_3d()
	model.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.55 * s) - 0.12 * s, pos.z)
	model.basis = make_ground_basis(wx, wz, rot_y, 1.0, 28.0)
	model.scale = Vector3(s, s, s)
	parent.add_child(model)

func _get_net_mgr() -> Node:
	return get_node_or_null("/root/NetworkManager")

func _setup_poi_loot_crate(poi_node: Node, coord: Vector2i, p_type: String = "") -> void:
	var crate := poi_node.find_child("LootCrate", true, false)
	var is_dungeon: bool = p_type in ["ancient_ruins", "bunker_ruins", "clay_ruins", "plane_wreck_ruins", "crawl_shelter", "gas_station", "radar_tower", "convoy_ambush", "solar_farm", "missile_silo"]

	if crate:
		if is_dungeon:
			# В подземельях и развалинах удаляем монолитный сундук в пользу отдельных предметов
			crate.queue_free()
		else:
			var crate_id: String = "%d_%d" % [coord.x, coord.y]
			crate.name = "LootCrate_%s" % crate_id
			crate.set_meta("crate_id", crate_id)
			var net_mgr := _get_net_mgr()
			if net_mgr != null and "looted_crates" in net_mgr and net_mgr.looted_crates.has(crate_id):
				if crate.has_method("mark_already_looted"):
					crate.mark_already_looted()

	# Спавн отдельных предметов (патроны, аптечки, отдых/корм для осла по 1-4 шт)
	if is_dungeon and poi_node is Node3D:
		DungeonLoot3D.spawn_dungeon_loot_set(poi_node as Node3D, p_type)

	# Стражи подземелий и развалин (спавнятся на сервере/одиночно)
	if p_type != "" and p_type != "oasis":
		var tree := get_tree()
		if tree:
			var ws = tree.get_first_node_in_group("wave_spawner")
			if ws and ws.has_method("spawn_dungeon_guardians"):
				var world_pos := (poi_node as Node3D).global_position if (poi_node is Node3D and poi_node.is_inside_tree()) else Vector3.ZERO
				if world_pos == Vector3.ZERO and poi_node is Node3D:
					world_pos = poi_node.position
				ws.spawn_dungeon_guardians(poi_node, p_type, world_pos)

func _create_bush(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var model := DesertScenery3D.create_desert_bush_3d()
	model.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.65 * s) - 0.16 * s, pos.z)
	model.basis = make_ground_basis(wx, wz, rot_y, 1.0, 28.0)
	model.scale = Vector3(s, s, s)
	parent.add_child(model)

func _create_cairn(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var cairn_body := StaticBody3D.new()
	cairn_body.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.6 * s) - 0.20 * s, pos.z)
	cairn_body.basis = make_ground_basis(wx, wz, rot_y, 1.0, 28.0)

	var model := DesertScenery3D.create_stone_cairn_3d()
	model.scale = Vector3(s, s, s)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.height = 1.4 * s
	cyl.radius = 0.55 * s
	col.shape = cyl
	col.position.y = 0.7 * s

	cairn_body.add_child(model)
	cairn_body.add_child(col)
	parent.add_child(cairn_body)

func _create_telegraph_pole(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var pole_body := StaticBody3D.new()
	pole_body.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.35 * s) - 0.42 * s, pos.z)
	pole_body.basis = make_ground_basis(wx, wz, rot_y, 0.18, 12.0)

	var model := DesertScenery3D.create_telegraph_pole_3d()
	model.scale = Vector3(s, s, s)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.height = 6.4 * s
	cyl.radius = 0.22 * s
	col.shape = cyl
	col.position.y = 3.2 * s

	pole_body.add_child(model)
	pole_body.add_child(col)
	parent.add_child(pole_body)

func _create_road_sign(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var sign_body := StaticBody3D.new()
	sign_body.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.25 * s) - 0.38 * s, pos.z)
	sign_body.basis = make_ground_basis(wx, wz, rot_y, 0.18, 12.0)

	var model := DesertScenery3D.create_road_sign_3d()
	model.scale = Vector3(s, s, s)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.height = 2.4 * s
	cyl.radius = 0.12 * s
	col.shape = cyl
	col.position.y = 1.2 * s

	sign_body.add_child(model)
	sign_body.add_child(col)
	parent.add_child(sign_body)

func _create_oil_drums(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var wx: float = parent.position.x + pos.x
	var wz: float = parent.position.z + pos.z
	var drums_body := StaticBody3D.new()
	drums_body.position = Vector3(pos.x, get_footprint_min_height(wx, wz, 0.9 * s) - 0.14 * s, pos.z)
	drums_body.basis = make_ground_basis(wx, wz, rot_y, 0.90, 24.0)

	var model := DesertScenery3D.create_oil_drums_cluster_3d()
	model.scale = Vector3(s, s, s)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6 * s, 1.0 * s, 1.4 * s)
	col.shape = box
	col.position.y = 0.5 * s

	drums_body.add_child(model)
	drums_body.add_child(col)
	parent.add_child(drums_body)

func _spawn_roadside_traveler(chunk: Node3D, _coord: Vector2i, rng: RandomNumberGenerator, exclusion_zones: Array[Vector3]) -> void:
	var side_x: float = 9.5 if rng.randf() < 0.5 else -9.5
	var tz: float = rng.randf_range(-28.0, 28.0)

	for z_info in exclusion_zones:
		var dx: float = side_x - z_info.x
		var dz: float = tz - z_info.y
		if (dx * dx + dz * dz) < (z_info.z * z_info.z):
			side_x = -side_x
			break

	var ty: float = get_footprint_min_height(chunk.position.x + side_x, chunk.position.z + tz, 1.0)
	var camp_root := Node3D.new()
	camp_root.name = "RoadsideTraveler"
	camp_root.position = Vector3(side_x, ty - 0.08, tz)
	camp_root.rotation.y = deg_to_rad(90.0 if side_x > 0.0 else -90.0)
	chunk.add_child(camp_root)

	var names := ["Странник Карим", "Разведчица Лейла", "Старый курьер Тарик", "Кочевник Дауд", "Следопыт Амина"]
	var npc_name: String = names[rng.randi() % names.size()]

	var exact_y: float = get_terrain_height(chunk.position.x + side_x, chunk.position.z + tz)
	var npc := CampNPC3DClass.new()
	npc.npc_type = CampNPC3DClass.NPCType.TRAVELER
	npc.npc_name = npc_name
	if npc_name.contains("Лейла"):
		npc.preset_override = "ScoutFemale"
	elif npc_name.contains("Амина"):
		npc.preset_override = "ScoutFemale2"
	npc.position.y = exact_y - camp_root.position.y
	camp_root.add_child(npc)

	# Маленький дорожный привал: костёр с углями и походный ящик
	var pit_mat := StandardMaterial3D.new()
	pit_mat.albedo_color = Color(0.28, 0.24, 0.20)
	pit_mat.roughness = 0.95
	var embers_mat := StandardMaterial3D.new()
	embers_mat.albedo_color = Color(1.0, 0.42, 0.12)
	embers_mat.emission_enabled = true
	embers_mat.emission = Color(1.0, 0.36, 0.08)
	embers_mat.emission_energy_multiplier = 3.2

	var fire_ring := MeshInstance3D.new()
	var ring_m := CylinderMesh.new()
	ring_m.top_radius = 0.42
	ring_m.bottom_radius = 0.48
	ring_m.height = 0.12
	fire_ring.mesh = ring_m
	fire_ring.material_override = pit_mat
	fire_ring.position = Vector3(0.85, 0.06, 0.65)
	camp_root.add_child(fire_ring)

	var embers := MeshInstance3D.new()
	var emb_m := CylinderMesh.new()
	emb_m.top_radius = 0.28
	emb_m.bottom_radius = 0.32
	emb_m.height = 0.14
	embers.mesh = emb_m
	embers.material_override = embers_mat
	embers.position = Vector3(0.85, 0.08, 0.65)
	camp_root.add_child(embers)

	var fire_light := OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.55, 0.20)
	fire_light.light_energy = 1.6
	fire_light.omni_range = 7.0
	fire_light.distance_fade_enabled = true
	fire_light.position = Vector3(0.85, 0.5, 0.65)
	camp_root.add_child(fire_light)
	RoadEvents3D._add_fire_fx(camp_root, Vector3(0.85, 0.16, 0.65), 0.24)

	var crate_mi := MeshInstance3D.new()
	var crate_box := BoxMesh.new()
	crate_box.size = Vector3(0.65, 0.45, 0.45)
	crate_mi.mesh = crate_box
	crate_mi.position = Vector3(-0.85, 0.22, -0.35)
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.75, 0.60, 0.42)
	var tex_wood := PropModels3D._load_tex("caravan_wood_planks.png")
	if tex_wood:
		crate_mat.albedo_texture = tex_wood
		crate_mat.uv1_triplanar = true
	crate_mi.material_override = crate_mat
	camp_root.add_child(crate_mi)

	# Интерактивная зона диалога с путником
	var inter := StaticBody3D.new()
	inter.name = "TravelerInteract"
	inter.add_to_group("interactive")
	inter.set_meta("prompt_text", "[E] Поговорить: %s" % npc_name)
	inter.set_meta("npc_name", npc_name)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.65
	cap.height = 1.9
	col.shape = cap
	col.position = Vector3(0.0, 0.95, 0.0)
	inter.add_child(col)

	var t_script := GDScript.new()
	t_script.source_code = """extends StaticBody3D
func on_interact(player: Node) -> void:
	var n: String = str(get_meta("npc_name", "Путник"))
	if player and player.has_method("open_camp_dialogue"):
		player.open_camp_dialogue(3, n)
"""
	t_script.reload()
	inter.set_script(t_script)
	camp_root.add_child(inter)

	exclusion_zones.append(Vector3(side_x, tz, 7.0))
