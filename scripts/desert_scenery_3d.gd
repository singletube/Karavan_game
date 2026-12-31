extends Node
class_name DesertScenery3D

const PropModels3D = preload("res://scripts/prop_models_3d.gd")

# --- Фабрика процедурных 3D моделей окружения пустыни ---
# Заменяет все 2D билборды на детализированные 3D меши с PBR-материалами и тенями

static var mat_bark     : StandardMaterial3D
static var mat_cactus   : StandardMaterial3D
static var mat_rust     : StandardMaterial3D
static var mat_metal    : StandardMaterial3D
static var mat_tire     : StandardMaterial3D
static var mat_bone     : StandardMaterial3D
static var mat_horn     : StandardMaterial3D
static var mat_straw    : StandardMaterial3D
static var mat_sign_yellow : StandardMaterial3D
static var mat_stone_cairn : StandardMaterial3D
static var mat_scrub_bush  : StandardMaterial3D
static var mat_insulator   : StandardMaterial3D

static func _load_tex(filename: String) -> Texture2D:
	var path := "res://assets/textures/props/" + filename
	if ResourceLoader.exists(path):
		var res = ResourceLoader.load(path)
		if res is Texture2D:
			return res
	var os_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(os_path)
		if img and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

static func _ensure_materials() -> void:
	if mat_bark != null:
		return

	# Высушенная растрескавшаяся кора мертвого дерева
	mat_bark = StandardMaterial3D.new()
	mat_bark.albedo_color = Color(0.24, 0.20, 0.17)
	mat_bark.roughness = 0.95
	var tex_bark := _load_tex("palm_bark.png")
	if tex_bark:
		mat_bark.albedo_texture = tex_bark
		mat_bark.uv1_scale = Vector3(1.0, 3.0, 1.0)

	# Пустынный кактус Сагуаро (ребристый зеленый с восковым налетом)
	mat_cactus = StandardMaterial3D.new()
	mat_cactus.albedo_color = Color(0.22, 0.46, 0.20)
	mat_cactus.roughness = 0.80
	var tex_cactus := _load_tex("cactus_skin.png")
	if tex_cactus:
		mat_cactus.albedo_texture = tex_cactus
		mat_cactus.uv1_scale = Vector3(2.0, 4.0, 2.0)

	# Ржавый металл остова машины
	mat_rust = StandardMaterial3D.new()
	mat_rust.albedo_color = Color(0.38, 0.22, 0.15)
	mat_rust.metallic = 0.35
	mat_rust.roughness = 0.88
	var tex_rust := _load_tex("corrugated_rust.png")
	if tex_rust:
		mat_rust.albedo_texture = tex_rust
		mat_rust.uv1_scale = Vector3(1.5, 1.5, 1.5)

	# Темный обгоревший каркас и детали
	mat_metal = StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.18, 0.18, 0.19)
	mat_metal.metallic = 0.8
	mat_metal.roughness = 0.45
	var tex_metal := _load_tex("blued_metal.png")
	if tex_metal:
		mat_metal.albedo_texture = tex_metal

	# Резина полуспущенных колес
	mat_tire = StandardMaterial3D.new()
	mat_tire.albedo_color = Color(0.10, 0.10, 0.10)
	mat_tire.roughness = 0.95
	var tex_tire := _load_tex("tire_tread.png")
	if tex_tire:
		mat_tire.albedo_texture = tex_tire
		mat_tire.uv1_scale = Vector3(3.0, 1.0, 1.0)

	# Выбеленный солнцем череп и кости
	mat_bone = StandardMaterial3D.new()
	mat_bone.albedo_color = Color(0.85, 0.82, 0.74)
	mat_bone.roughness = 0.70
	var tex_bone := _load_tex("skull_bone.png")
	if tex_bone:
		mat_bone.albedo_texture = tex_bone

	# Рога буйвола
	mat_horn = StandardMaterial3D.new()
	mat_horn.albedo_color = Color(0.30, 0.26, 0.22)
	mat_horn.roughness = 0.65

	# Сухие ветви перекати-поле
	mat_straw = StandardMaterial3D.new()
	mat_straw.albedo_color = Color(0.68, 0.54, 0.35)
	mat_straw.roughness = 0.95

	# Выцветший желтый дорожный знак
	mat_sign_yellow = StandardMaterial3D.new()
	mat_sign_yellow.albedo_color = Color(0.85, 0.68, 0.15)
	mat_sign_yellow.roughness = 0.60
	var tex_sign := _load_tex("warning_sign_cyborg.png")
	if tex_sign:
		mat_sign_yellow.albedo_texture = tex_sign

	# Каменные плиты тура караванщиков
	mat_stone_cairn = StandardMaterial3D.new()
	mat_stone_cairn.albedo_color = Color(0.55, 0.45, 0.34)
	mat_stone_cairn.roughness = 0.92
	var tex_cairn := _load_tex("red_canyon_rock.png")
	if tex_cairn:
		mat_stone_cairn.albedo_texture = tex_cairn
		mat_stone_cairn.uv1_scale = Vector3(1.2, 1.2, 1.2)

	# Сухой пустынный кустарник
	mat_scrub_bush = StandardMaterial3D.new()
	mat_scrub_bush.albedo_color = Color(0.48, 0.44, 0.24)
	mat_scrub_bush.roughness = 0.90

	# Белый керамический изолятор столба
	mat_insulator = StandardMaterial3D.new()
	mat_insulator.albedo_color = Color(0.88, 0.90, 0.92)
	mat_insulator.roughness = 0.25

# -------------------------------------------------------------------------
# Вспомогательные функции построения
# -------------------------------------------------------------------------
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

static func _add_cyl(parent: Node3D, height: float, top_r: float, bot_r: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = height
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.radial_segments = segs
	cyl.material = mat
	mi.mesh = cyl
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static var _dead_tree_scenes: Array[PackedScene] = []
static var _stone_cairn_scene: PackedScene = null
static var _wrecked_pickup_scene: PackedScene = null
static var _desert_bush_scene: PackedScene = null
static var _desert_bones_scene: PackedScene = null
static var _tumbleweed_scene: PackedScene = null

static func _load_glb_scene(path: String) -> PackedScene:
	if ResourceLoader.exists(path):
		return load(path) as PackedScene
	return null

static func _enable_glb_shadows(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c: Node in node.get_children():
		_enable_glb_shadows(c)

# =========================================================================
# 1. 3D МЕРТВОЕ ДЕРЕВО (Скульптурная органика из Blender GLB)
# =========================================================================
static func create_dead_tree_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "DeadTree3D"

	if _dead_tree_scenes.is_empty():
		for p: String in ["res://models/props/dead_tree_1.glb", "res://models/props/dead_tree_2.glb"]:
			var sc := _load_glb_scene(p)
			if sc:
				_dead_tree_scenes.append(sc)

	if not _dead_tree_scenes.is_empty():
		var chosen := _dead_tree_scenes[randi() % _dead_tree_scenes.size()]
		var inst := chosen.instantiate() as Node3D
		if inst:
			_enable_glb_shadows(inst)
			root.add_child(inst)
			return root

	_ensure_materials()
	_add_cyl(root, 2.5, 0.32, 0.45, mat_bark, Vector3(0, 1.25, 0))
	return root

# =========================================================================
# 2. 3D РАЗБИТАЯ РЖАВАЯ МАШИНА (BLENDER GLB)
# =========================================================================
static func create_wrecked_car_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "WreckedCar3D"

	if _wrecked_pickup_scene == null:
		_wrecked_pickup_scene = _load_glb_scene("res://models/props/wrecked_pickup.glb")
	if _wrecked_pickup_scene:
		var inst := _wrecked_pickup_scene.instantiate() as Node3D
		if inst:
			_enable_glb_shadows(inst)
			root.add_child(inst)
			return root

	_ensure_materials()
	_add_box(root, Vector3(3.6, 0.35, 1.7), mat_metal, Vector3(0, 0.35, 0))
	return root

# =========================================================================
# 3. 3D КАКТУС САГУАРО (ВЫСОКОДЕТАЛИЗИРОВАННЫЙ ИЗ БИБЛИОТЕКИ ПРОПОВ)
# =========================================================================
static func create_cactus_3d() -> Node3D:
	return PropModels3D.create_cactus_detailed()

# =========================================================================
# 4. 3D ЧЕРЕП И КОСТИ В ПЕСКЕ (BLENDER GLB)
# =========================================================================
static func create_skull_bones_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "Bones3D"

	if _desert_bones_scene == null:
		_desert_bones_scene = _load_glb_scene("res://models/props/desert_bones.glb")
	if _desert_bones_scene:
		var inst := _desert_bones_scene.instantiate() as Node3D
		if inst:
			_enable_glb_shadows(inst)
			root.add_child(inst)
			return root

	_ensure_materials()
	_add_cyl(root, 0.45, 0.04, 0.04, mat_bone, Vector3(0.0, 0.06, 0.0))
	return root

# =========================================================================
# 5. 3D ПЕРЕКАТИ-ПОЛЕ (BLENDER GLB)
# =========================================================================
static func create_tumbleweed_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "Tumbleweed3D"

	if _tumbleweed_scene == null:
		_tumbleweed_scene = _load_glb_scene("res://models/props/tumbleweed.glb")
	if _tumbleweed_scene:
		var inst := _tumbleweed_scene.instantiate() as Node3D
		if inst:
			_enable_glb_shadows(inst)
			root.add_child(inst)
			return root

	_ensure_materials()
	_add_cyl(root, 0.4, 0.02, 0.02, mat_straw, Vector3.ZERO)
	return root

# =========================================================================
# 6. КАМЕННЫЙ ТУР / ПИРАМИДКА ИЗ КАМНЕЙ (STONE CAIRN)
# Древний каменный ориентир караванщиков в песках
# =========================================================================
static func create_stone_cairn_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "StoneCairn3D"

	if _stone_cairn_scene == null:
		_stone_cairn_scene = _load_glb_scene("res://models/props/stone_cairn.glb")
	if _stone_cairn_scene:
		var inst := _stone_cairn_scene.instantiate() as Node3D
		if inst:
			_enable_glb_shadows(inst)
			root.add_child(inst)
			return root

	_ensure_materials()
	_add_box(root, Vector3(1.1, 0.32, 1.0), mat_stone_cairn, Vector3(0.0, 0.16, 0.0))
	return root

# =========================================================================
# 7. ТЕЛЕГРАФНЫЙ СТОЛБ С ОБОРВАННЫМИ ПРОВОДАМИ (TELEGRAPH POLE)
# =========================================================================
static func create_telegraph_pole_3d() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "TelegraphPole3D"

	# Наклон столба от пустынного ветра
	var pole_lean := Vector3(deg_to_rad(randf_range(-6.0, 6.0)), 0.0, deg_to_rad(randf_range(-6.0, 6.0)))
	var pole := Node3D.new()
	pole.rotation = pole_lean
	root.add_child(pole)

	# Деревянный ствол столба
	_add_cyl(pole, 6.4, 0.11, 0.15, mat_bark, Vector3(0.0, 3.2, 0.0))

	# Поперечина перекладины (траверса)
	_add_box(pole, Vector3(1.8, 0.12, 0.12), mat_bark, Vector3(0.0, 5.8, 0.0))

	# 4 керамических изолятора на траверсе
	var ins_x: Array[float] = [-0.75, -0.25, 0.25, 0.75]
	for ix in ins_x:
		_add_cyl(pole, 0.16, 0.04, 0.05, mat_insulator, Vector3(ix, 5.94, 0.0))

	# Оборванные свисающие провода
	_add_cyl(pole, 2.8, 0.01, 0.01, mat_metal, Vector3(-0.75, 4.4, 0.25), Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(-8.0)))
	_add_cyl(pole, 3.6, 0.01, 0.01, mat_metal, Vector3(0.75, 4.0, -0.2), Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(14.0)))

	return root

# =========================================================================
# 8. СУХОЙ ПУСТЫННЫЙ КУСТАРНИК (BLENDER GLB)
# =========================================================================
static func create_desert_bush_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "DesertBush3D"

	if _desert_bush_scene == null:
		_desert_bush_scene = _load_glb_scene("res://models/props/desert_bush.glb")
	if _desert_bush_scene:
		var inst := _desert_bush_scene.instantiate() as Node3D
		if inst:
			_enable_glb_shadows(inst)
			root.add_child(inst)
			return root

	_ensure_materials()
	_add_cyl(root, 0.4, 0.05, 0.08, mat_bark, Vector3(0.0, 0.2, 0.0))
	return root

# =========================================================================
# 9. РЖАВЫЙ ДОРОЖНЫЙ ЗНАК / УКАЗАТЕЛЬ (RUSTY ROAD SIGN)
# =========================================================================
static func create_road_sign_3d() -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "RoadSign3D"

	var lean := Vector3(deg_to_rad(randf_range(-7.0, 7.0)), randf_range(0.0, TAU), deg_to_rad(randf_range(-5.0, 5.0)))
	var holder := Node3D.new()
	holder.rotation = lean
	root.add_child(holder)

	# Стальной оцинкованный шест
	_add_cyl(holder, 2.6, 0.035, 0.04, mat_metal, Vector3(0.0, 1.3, 0.0))

	# Ромбовидный дорожный знак предупреждения
	_add_box(holder, Vector3(0.85, 0.85, 0.03), mat_sign_yellow, Vector3(0.0, 2.2, 0.02), Vector3(0.0, 0.0, deg_to_rad(45.0)))
	# Черная предупреждающая полоса в центре знака
	_add_box(holder, Vector3(0.16, 0.75, 0.035), mat_rust, Vector3(0.0, 2.2, 0.025), Vector3(0.0, 0.0, deg_to_rad(45.0)))

	return root

# =========================================================================
# 10. ГРУППА РЖАВЫХ БОЧЕК И БРОШЕННЫХ ШИН (OIL DRUMS & TIRES CLUSTER)
# =========================================================================
static func create_oil_drums_cluster_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "OilDrumsCluster3D"

	# Стоящая ржавая бочка
	var d1 := PropModels3D.create_oil_drum("rusty")
	d1.position = Vector3(-0.35, 0.0, 0.0)
	d1.rotation = Vector3(deg_to_rad(6.0), 0.0, deg_to_rad(4.0))
	root.add_child(d1)

	# Поваленная аварийная или токсичная бочка (взрывается от выстрелов/гранат)
	var is_toxic: bool = randf() >= 0.5
	var d2 := PropModels3D.create_oil_drum("toxic" if is_toxic else "hazard")
	d2.position = Vector3(0.42, 0.31, -0.15)
	d2.rotation = Vector3(0.0, deg_to_rad(35.0), PI * 0.5 - deg_to_rad(8.0))
	RoadEvents3D.make_barrel_explosive(d2, 25)
	root.add_child(d2)

	if is_toxic:
		PropModels3D._ensure_materials()
		var spill := MeshInstance3D.new()
		spill.name = "ToxicGroundSpill"
		var sm := CylinderMesh.new()
		sm.top_radius = 0.52
		sm.bottom_radius = 0.58
		sm.height = 0.025
		sm.radial_segments = 16
		spill.mesh = sm
		spill.material_override = PropModels3D.mat_toxic_sludge
		spill.position = Vector3(0.95, 0.012, -0.32)
		spill.scale = Vector3(1.15, 1.0, 0.85)
		spill.rotation.y = deg_to_rad(25.0)
		root.add_child(spill)

	# Детализированная шина с диском, прислоненная к бочке
	var tire := PropModels3D.create_tire(true, false)
	tire.position = Vector3(-0.08, 0.32, 0.45)
	tire.rotation = Vector3(deg_to_rad(22.0), deg_to_rad(-18.0), PI * 0.5)
	root.add_child(tire)

	return root

# =========================================================================
# 11. ОСТОВ ТАНКА / БТР СТАРОЙ ВОЙНЫ (TANK HUSK)
# =========================================================================
static func create_tank_husk_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "TankHusk3D"
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.28, 0.25, 0.21)
	hull_mat.metallic = 0.65
	hull_mat.roughness = 0.68
	var tex_rust := PropModels3D._load_tex("corrugated_rust.png")
	if tex_rust:
		hull_mat.albedo_texture = tex_rust
		hull_mat.uv1_triplanar = true

	var track_mat := StandardMaterial3D.new()
	track_mat.albedo_color = Color(0.14, 0.13, 0.12)
	track_mat.metallic = 0.45
	track_mat.roughness = 0.85

	# Корпус и гусеницы
	_add_box(root, Vector3(2.8, 1.05, 5.2), hull_mat, Vector3(0.0, 0.65, 0.0))
	_add_box(root, Vector3(2.5, 0.55, 1.4), hull_mat, Vector3(0.0, 0.72, -2.7), Vector3(deg_to_rad(24.0), 0.0, 0.0))
	_add_box(root, Vector3(0.65, 0.85, 5.4), track_mat, Vector3(-1.45, 0.42, 0.0))
	_add_box(root, Vector3(0.65, 0.85, 5.4), track_mat, Vector3(1.45, 0.42, 0.0))

	# Свёрнутая набок башня и ствол орудия
	var turret := Node3D.new()
	turret.position = Vector3(0.0, 1.45, -0.25)
	turret.rotation = Vector3(deg_to_rad(5.0), deg_to_rad(32.0), deg_to_rad(-6.0))
	root.add_child(turret)
	_add_cyl(turret, 0.72, 1.05, 1.25, hull_mat, Vector3.ZERO, Vector3.ZERO, 8)
	_add_cyl(turret, 3.2, 0.08, 0.11, hull_mat, Vector3(0.0, 0.08, -2.1), Vector3(deg_to_rad(98.0), 0.0, 0.0), 10)
	PropModels3D._setup_prop_visibility(root, 150.0)
	return root

# =========================================================================
# 12. ПОВАЛЕННАЯ ОПОРА ЛЭП (FALLEN PYLON)
# =========================================================================
static func create_fallen_pylon_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "FallenPylon3D"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.27, 0.22)
	mat.metallic = 0.70
	mat.roughness = 0.62

	_add_cyl(root, 7.5, 0.12, 0.22, mat, Vector3(0.0, 0.28, 0.0), Vector3(deg_to_rad(84.0), 0.0, deg_to_rad(10.0)), 8)
	_add_box(root, Vector3(3.4, 0.14, 0.14), mat, Vector3(0.0, 0.45, -2.4), Vector3(0.0, deg_to_rad(12.0), deg_to_rad(18.0)))
	_add_box(root, Vector3(2.4, 0.12, 0.12), mat, Vector3(0.0, 0.38, -1.1), Vector3(0.0, deg_to_rad(-8.0), deg_to_rad(14.0)))
	PropModels3D._setup_prop_visibility(root, 130.0)
	return root

# =========================================================================
# 13. УПАВШАЯ СПАСАТЕЛЬНАЯ КАПСУЛА СНАБЖЕНИЯ (SUPPLY POD)
# =========================================================================
static func create_supply_pod_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "SupplyPod3D"
	var pod_mat := StandardMaterial3D.new()
	pod_mat.albedo_color = Color(0.36, 0.34, 0.30)
	pod_mat.metallic = 0.78
	pod_mat.roughness = 0.42

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.68, 0.16)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.62, 0.12)
	beacon_mat.emission_energy_multiplier = 4.0

	var pod := Node3D.new()
	pod.rotation = Vector3(deg_to_rad(16.0), 0.0, deg_to_rad(-18.0))
	root.add_child(pod)
	_add_cyl(pod, 1.85, 0.55, 0.72, pod_mat, Vector3(0.0, 0.85, 0.0), Vector3.ZERO, 12)
	_add_cyl(pod, 0.32, 0.25, 0.55, pod_mat, Vector3(0.0, 1.92, 0.0), Vector3.ZERO, 12)
	_add_cyl(pod, 0.14, 0.16, 0.16, beacon_mat, Vector3(0.0, 2.12, 0.0), Vector3.ZERO, 10)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.20)
	light.light_energy = 2.4
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 2.3, 0.0)
	root.add_child(light)

	PropModels3D._setup_prop_visibility(root, 150.0)
	return root

# =========================================================================
# 14. СОЛЯНЫЕ ОСТАНЦЫ (SALT PILLARS) ДЛЯ БЕЛОГО МОРЯ
# =========================================================================
static func create_salt_pillar_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "SaltPillar3D"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.86, 0.85)
	mat.roughness = 0.42
	mat.metallic = 0.08
	_add_cyl(root, 2.8, 0.22, 0.85, mat, Vector3(0.0, 1.4, 0.0), Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(-3.0)), 6)
	_add_cyl(root, 1.7, 0.14, 0.52, mat, Vector3(0.65, 0.85, 0.25), Vector3(deg_to_rad(-6.0), 0.0, deg_to_rad(14.0)), 6)
	PropModels3D._setup_prop_visibility(root, 140.0)
	return root

# =========================================================================
# 15. КРУЖАЩИЕ В НЕБЕ ПУСТЫННЫЕ ПТИЦЫ-ПАДАЛЬЩИКИ (без физики, 0 draw cost)
# =========================================================================
static func create_circling_vultures_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "CirclingVultures3D"
	var script_code := """
extends Node3D
var _t: float = randf() * TAU
func _process(delta: float) -> void:
	_t += delta * 0.42
	rotation.y = _t
	for i in range(get_child_count()):
		var b := get_child(i) as Node3D
		if b:
			b.position.y = sin(_t * 2.2 + float(i) * 1.9) * 0.8
"""
	var sc := GDScript.new()
	sc.source_code = script_code
	sc.reload()
	root.set_script(sc)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.07, 0.07)
	mat.roughness = 0.9
	for i in range(3):
		var bird := Node3D.new()
		var ang := float(i) * (TAU / 3.0)
		var rad := 6.5 + float(i) * 1.8
		bird.position = Vector3(cos(ang) * rad, float(i) * 1.2, sin(ang) * rad)
		bird.rotation.y = -ang
		_add_box(bird, Vector3(1.15, 0.04, 0.24), mat, Vector3.ZERO)
		_add_box(bird, Vector3(0.22, 0.08, 0.62), mat, Vector3.ZERO)
		root.add_child(bird)
	PropModels3D._setup_prop_visibility(root, 180.0)
	return root

# =========================================================================
# 16. ПЫЛЕВОЙ ВИХРЬ (DUST DEVIL GPU PARTICLES)
# =========================================================================
static func create_dust_devil_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "DustDevil3D"
	var gp := GPUParticles3D.new()
	gp.amount = 18
	gp.lifetime = 1.8
	gp.visibility_aabb = AABB(Vector3(-4.0, -1.0, -4.0), Vector3(8.0, 10.0, 8.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3.UP
	pmat.spread = 22.0
	pmat.initial_velocity_min = 2.8
	pmat.initial_velocity_max = 5.2
	pmat.angular_velocity_min = 45.0
	pmat.angular_velocity_max = 120.0
	pmat.gravity = Vector3(0.0, 0.6, 0.0)
	pmat.scale_min = 0.9
	pmat.scale_max = 2.1
	gp.process_material = pmat

	var qmat := StandardMaterial3D.new()
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.albedo_color = Color(0.76, 0.64, 0.46, 0.36)
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.billboard_keep_scale = true
	var qm := QuadMesh.new()
	qm.size = Vector2(1.4, 1.4)
	qm.material = qmat
	gp.draw_pass_1 = qm
	root.add_child(gp)
	PropModels3D._setup_prop_visibility(root, 130.0)
	return root
