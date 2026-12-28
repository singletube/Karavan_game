extends Node3D

class_name CaravanModel3D

# --- Цвета и материалы ---
var mat_wood_dark: StandardMaterial3D
var mat_wood_light: StandardMaterial3D
var mat_iron: StandardMaterial3D
var mat_cloth: StandardMaterial3D
var mat_cargo_crate: StandardMaterial3D
var mat_cargo_sack: StandardMaterial3D

# Осёл
var mat_donkey_fur: StandardMaterial3D
var mat_donkey_muzzle: StandardMaterial3D
var mat_donkey_dark: StandardMaterial3D
var mat_leather: StandardMaterial3D
var mat_rim_cleat: StandardMaterial3D
var mat_spoke_band: StandardMaterial3D
var mat_armor_plate: StandardMaterial3D
var mat_armor_rust: StandardMaterial3D
var mat_cargo_hazard: StandardMaterial3D
var mat_cargo_circuit: StandardMaterial3D
var mat_wheel_brass: StandardMaterial3D

# Узлы для анимации и апгрейдов
var cargo_root: Node3D
var armor_root: Node3D
var wheels_upgrade_root: Node3D
var wheels: Array[Node3D] = []
var donkey_root: Node3D
var donkey_head: Node3D
var donkey_ears: Array[Node3D] = []
var donkey_legs: Array[Node3D] = [] # FL, FR, BL, BR
var donkey_tail: Node3D
var canopy_root: Node3D
var lantern_pivot: Node3D
var lantern_light: OmniLight3D
var donkey_lantern_light: OmniLight3D
var mat_lantern_glass: StandardMaterial3D
var mat_lantern_flame: StandardMaterial3D
var anim_timer: float = 0.0
var _world_setup: Node = null
var _env_check_timer: float = 0.0
var _cached_lantern_boost: float = 1.0
var _wheel_dust_l: GPUParticles3D = null
var _wheel_dust_r: GPUParticles3D = null
var _damage_smoke: GPUParticles3D = null
var _lantern_fog: FogVolume = null
var _lantern_fog_mat: FogMaterial = null

func _init() -> void:
	_init_materials()

func _ready() -> void:
	_build_carriage()
	_build_donkey()
	_build_living_fx()

func _init_materials() -> void:
	var tex_wood := PropModels3D._load_tex("caravan_wood_planks.png")
	var tex_fur := PropModels3D._load_tex("donkey_fur.png")
	var tex_canvas := PropModels3D._load_tex("canopy_canvas.png")
	var tex_leather := PropModels3D._load_tex("harness_leather.png")
	var tex_burlap := PropModels3D._load_tex("sandbag_burlap.png")
	var tex_iron := PropModels3D._load_tex("blued_metal.png")
	var tex_rust := PropModels3D._load_tex("corrugated_rust.png")
	var tex_rivets := PropModels3D._load_tex("plane_rivets.png")
	var tex_hazard := PropModels3D._load_tex("barrel_hazard.png")
	var tex_circuit := PropModels3D._load_tex("cyber_circuit.png")

	mat_wood_dark = StandardMaterial3D.new()
	mat_wood_dark.albedo_color = Color(0.42, 0.31, 0.22, 1.0)
	mat_wood_dark.roughness = 0.88
	if tex_wood:
		mat_wood_dark.albedo_texture = tex_wood
		mat_wood_dark.uv1_scale = Vector3(0.5, 0.5, 0.5)
		mat_wood_dark.uv1_triplanar = true

	mat_wood_light = StandardMaterial3D.new()
	mat_wood_light.albedo_color = Color(0.68, 0.56, 0.44, 1.0)
	mat_wood_light.roughness = 0.84
	if tex_wood:
		mat_wood_light.albedo_texture = tex_wood
		mat_wood_light.uv1_scale = Vector3(0.6, 0.6, 0.6)
		mat_wood_light.uv1_triplanar = true

	mat_iron = StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.36, 0.37, 0.40, 1.0)
	mat_iron.metallic = 0.85
	mat_iron.roughness = 0.40
	if tex_iron:
		mat_iron.albedo_texture = tex_iron
		mat_iron.uv1_scale = Vector3(1.2, 1.2, 1.2)
		mat_iron.uv1_triplanar = true

	mat_cloth = StandardMaterial3D.new()
	mat_cloth.albedo_color = Color(0.68, 0.63, 0.55, 1.0)
	mat_cloth.roughness = 0.94
	if tex_canvas:
		mat_cloth.albedo_texture = tex_canvas
		mat_cloth.uv1_scale = Vector3(0.8, 0.8, 0.8)
		mat_cloth.uv1_triplanar = true

	mat_cargo_crate = StandardMaterial3D.new()
	mat_cargo_crate.albedo_color = Color(0.90, 0.75, 0.58, 1.0)
	mat_cargo_crate.roughness = 0.75
	if tex_wood:
		mat_cargo_crate.albedo_texture = tex_wood
		mat_cargo_crate.uv1_scale = Vector3(0.7, 0.7, 0.7)
		mat_cargo_crate.uv1_triplanar = true

	mat_cargo_sack = StandardMaterial3D.new()
	mat_cargo_sack.albedo_color = Color(0.95, 0.88, 0.76, 1.0)
	mat_cargo_sack.roughness = 0.92
	if tex_burlap:
		mat_cargo_sack.albedo_texture = tex_burlap
		mat_cargo_sack.uv1_scale = Vector3(1.4, 1.4, 1.4)
		mat_cargo_sack.uv1_triplanar = true

	# Осёл - детальная шерсть и сбруя
	mat_donkey_fur = StandardMaterial3D.new()
	mat_donkey_fur.albedo_color = Color(0.62, 0.58, 0.54, 1.0)
	mat_donkey_fur.roughness = 0.90
	if tex_fur:
		mat_donkey_fur.albedo_texture = tex_fur
		mat_donkey_fur.uv1_scale = Vector3(0.9, 0.9, 0.9)
		mat_donkey_fur.uv1_triplanar = true

	mat_donkey_muzzle = StandardMaterial3D.new()
	mat_donkey_muzzle.albedo_color = Color(0.76, 0.72, 0.66, 1.0)
	mat_donkey_muzzle.roughness = 0.86
	if tex_fur:
		mat_donkey_muzzle.albedo_texture = tex_fur
		mat_donkey_muzzle.uv1_scale = Vector3(1.2, 1.2, 1.2)
		mat_donkey_muzzle.uv1_triplanar = true

	mat_donkey_dark = StandardMaterial3D.new()
	mat_donkey_dark.albedo_color = Color(0.40, 0.38, 0.36, 1.0)
	mat_donkey_dark.roughness = 0.7
	if tex_fur:
		mat_donkey_dark.albedo_texture = tex_fur
		mat_donkey_dark.uv1_scale = Vector3(1.0, 1.0, 1.0)
		mat_donkey_dark.uv1_triplanar = true

	mat_leather = StandardMaterial3D.new()
	mat_leather.albedo_color = Color(0.90, 0.75, 0.65, 1.0)
	mat_leather.roughness = 0.55
	if tex_leather:
		mat_leather.albedo_texture = tex_leather
		mat_leather.uv1_scale = Vector3(1.5, 1.5, 1.5)
		mat_leather.uv1_triplanar = true

	# Стекло фонаря с теплым янтарным свечением
	mat_lantern_glass = StandardMaterial3D.new()
	mat_lantern_glass.albedo_color = Color(1.0, 0.85, 0.45, 0.65)
	mat_lantern_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_lantern_glass.emission_enabled = true
	mat_lantern_glass.emission = Color(1.0, 0.76, 0.35)
	mat_lantern_glass.emission_energy_multiplier = 3.5
	mat_lantern_glass.roughness = 0.2

	# Керосиновое пламя внутри колбы
	mat_lantern_flame = StandardMaterial3D.new()
	mat_lantern_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_lantern_flame.albedo_color = Color(1.0, 0.95, 0.70)

	# Железные грунтозацепы и ободные болты колес
	mat_rim_cleat = StandardMaterial3D.new()
	mat_rim_cleat.albedo_color = Color(0.85, 0.85, 0.90, 1.0)
	mat_rim_cleat.metallic = 0.9
	mat_rim_cleat.roughness = 0.3
	if tex_iron:
		mat_rim_cleat.albedo_texture = tex_iron
		mat_rim_cleat.uv1_triplanar = true

	# Бандажи спиц и кольца ступицы
	mat_spoke_band = StandardMaterial3D.new()
	mat_spoke_band.albedo_color = Color(0.75, 0.60, 0.55, 1.0)
	mat_spoke_band.metallic = 0.7
	mat_spoke_band.roughness = 0.6
	if tex_rust:
		mat_spoke_band.albedo_texture = tex_rust
		mat_spoke_band.uv1_triplanar = true

	mat_armor_plate = StandardMaterial3D.new()
	mat_armor_plate.albedo_color = Color(0.56, 0.59, 0.63, 1.0)
	mat_armor_plate.metallic = 0.85
	mat_armor_plate.roughness = 0.36
	if tex_rivets:
		mat_armor_plate.albedo_texture = tex_rivets
		mat_armor_plate.uv1_scale = Vector3(0.45, 0.45, 0.45)
		mat_armor_plate.uv1_triplanar = true

	mat_armor_rust = StandardMaterial3D.new()
	mat_armor_rust.albedo_color = Color(0.65, 0.42, 0.30, 1.0)
	mat_armor_rust.metallic = 0.72
	mat_armor_rust.roughness = 0.55
	if tex_rust:
		mat_armor_rust.albedo_texture = tex_rust
		mat_armor_rust.uv1_scale = Vector3(0.6, 0.6, 0.6)
		mat_armor_rust.uv1_triplanar = true

	mat_cargo_hazard = StandardMaterial3D.new()
	mat_cargo_hazard.albedo_color = Color(0.92, 0.76, 0.22, 1.0)
	mat_cargo_hazard.metallic = 0.65
	mat_cargo_hazard.roughness = 0.40
	if tex_hazard:
		mat_cargo_hazard.albedo_texture = tex_hazard
		mat_cargo_hazard.uv1_scale = Vector3(1.2, 1.2, 1.2)
		mat_cargo_hazard.uv1_triplanar = true

	mat_cargo_circuit = StandardMaterial3D.new()
	mat_cargo_circuit.albedo_color = Color(0.22, 0.78, 0.88, 1.0)
	mat_cargo_circuit.metallic = 0.60
	mat_cargo_circuit.roughness = 0.32
	mat_cargo_circuit.emission_enabled = true
	mat_cargo_circuit.emission = Color(0.15, 0.75, 0.90) * 0.45
	if tex_circuit:
		mat_cargo_circuit.albedo_texture = tex_circuit
		mat_cargo_circuit.uv1_scale = Vector3(1.2, 1.2, 1.2)
		mat_cargo_circuit.uv1_triplanar = true

	mat_wheel_brass = StandardMaterial3D.new()
	mat_wheel_brass.albedo_color = Color(0.92, 0.75, 0.35, 1.0)
	mat_wheel_brass.metallic = 0.90
	mat_wheel_brass.roughness = 0.28
	if tex_iron:
		mat_wheel_brass.albedo_texture = tex_iron
		mat_wheel_brass.uv1_triplanar = true

func _create_box(parent: Node, size: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _create_cylinder(parent: Node, radius: float, height: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

# =========================================================================
# 1. КАРЕТА / ПОВОЗКА (КАРАВАН)
# =========================================================================
func _build_carriage() -> void:
	var carriage := Node3D.new()
	carriage.name = "Carriage"
	add_child(carriage)

	# Днище кузова (толстая деревянная платформа на высоте 0.65 над землей)
	# Длина 3.6м, ширина 2.2м, толщина 0.15м
	_create_box(carriage, Vector3(2.2, 0.15, 3.6), mat_wood_dark, Vector3(0.0, 0.65, 0.0))

	# Продольные и поперечные балки рамы снизу
	_create_box(carriage, Vector3(0.18, 0.18, 3.8), mat_wood_dark, Vector3(-0.9, 0.52, 0.0))
	_create_box(carriage, Vector3(0.18, 0.18, 3.8), mat_wood_dark, Vector3(0.9, 0.52, 0.0))
	_create_box(carriage, Vector3(2.1, 0.16, 0.16), mat_iron, Vector3(0.0, 0.48, -1.2)) # Передняя ось
	_create_box(carriage, Vector3(2.1, 0.16, 0.16), mat_iron, Vector3(0.0, 0.48, 1.2))  # Задняя ось

	# Борта кузова (деревянные доски):
	# Левый борт
	_create_box(carriage, Vector3(0.1, 0.7, 3.6), mat_wood_light, Vector3(-1.05, 1.05, 0.0))
	# Правый борт
	_create_box(carriage, Vector3(0.1, 0.7, 3.6), mat_wood_light, Vector3(1.05, 1.05, 0.0))
	# Передний борт
	_create_box(carriage, Vector3(2.2, 0.8, 0.1), mat_wood_light, Vector3(0.0, 1.1, -1.75))
	# Задний борт (низкий откидной бортик для удобного запрыгивания)
	_create_box(carriage, Vector3(2.2, 0.4, 0.1), mat_wood_light, Vector3(0.0, 0.9, 1.75))

	# Угловые вертикальные стойки
	var post_positions := [
		Vector3(-1.05, 1.1, -1.75), Vector3(1.05, 1.1, -1.75),
		Vector3(-1.05, 1.1, 0.0),    Vector3(1.05, 1.1, 0.0),
		Vector3(-1.05, 1.1, 1.75),  Vector3(1.05, 1.1, 1.75)
	]
	for p: Vector3 in post_positions:
		_create_box(carriage, Vector3(0.12, 0.85, 0.12), mat_wood_dark, p)

	# Высокие опорные стойки для просторной высокой крыши (высота до 3.4м)
	var canopy_posts := [
		Vector3(-1.05, 2.1, -1.6), Vector3(1.05, 2.1, -1.6),
		Vector3(-1.05, 2.1, 0.1),  Vector3(1.05, 2.1, 0.1),
		Vector3(-1.05, 2.1, 1.6),  Vector3(1.05, 2.1, 1.6)
	]
	for cp: Vector3 in canopy_posts:
		_create_box(carriage, Vector3(0.1, 2.1, 0.1), mat_wood_dark, cp)

	# Тент / высокий балдахин (просторная арочная крыша на высоте 3.5м над землей)
	canopy_root = Node3D.new()
	canopy_root.name = "Canopy"
	carriage.add_child(canopy_root)
	# Изогнутые поперечные дуги тента
	_create_box(canopy_root, Vector3(2.3, 0.08, 0.08), mat_wood_dark, Vector3(0.0, 3.42, -1.6))
	_create_box(canopy_root, Vector3(2.3, 0.08, 0.08), mat_wood_dark, Vector3(0.0, 3.42, 0.1))
	_create_box(canopy_root, Vector3(2.3, 0.08, 0.08), mat_wood_dark, Vector3(0.0, 3.42, 1.6))
	# Продольные перекладины конька крыши
	_create_box(canopy_root, Vector3(0.08, 0.08, 3.6), mat_wood_dark, Vector3(0.0, 3.46, 0.0))
	# Верхняя ткань тента
	_create_box(canopy_root, Vector3(2.35, 0.06, 3.6), mat_cloth, Vector3(0.0, 3.5, 0.0))
	# Свисающие края тента по бокам
	_create_box(canopy_root, Vector3(0.06, 0.65, 3.6), mat_cloth, Vector3(-1.18, 3.15, 0.0))
	_create_box(canopy_root, Vector3(0.06, 0.65, 3.6), mat_cloth, Vector3(1.18, 3.15, 0.0))

	# Динамические контейнеры груза, брони и усиления ходовой
	cargo_root = Node3D.new()
	cargo_root.name = "CargoVisualRoot"
	carriage.add_child(cargo_root)
	set_cargo_visual("medium")

	armor_root = Node3D.new()
	armor_root.name = "ArmorUpgradeRoot"
	carriage.add_child(armor_root)

	wheels_upgrade_root = Node3D.new()
	wheels_upgrade_root.name = "WheelsUpgradeRoot"
	carriage.add_child(wheels_upgrade_root)

	# Фонарь караванщика на передней правой стойке
	var lantern_bracket := _create_box(carriage, Vector3(0.24, 0.06, 0.06), mat_iron, Vector3(1.22, 1.85, -1.75))
	_create_cylinder(lantern_bracket, 0.02, 0.12, mat_iron, Vector3(0.10, -0.05, 0.0))

	# Узел подвеса (шарнир для раскачивания фонаря)
	lantern_pivot = Node3D.new()
	lantern_pivot.name = "LanternPivot"
	lantern_pivot.position = Vector3(1.32, 1.76, -1.75)
	carriage.add_child(lantern_pivot)

	# Корпус антикварного фонаря
	_create_cylinder(lantern_pivot, 0.11, 0.07, mat_iron, Vector3(0.0, -0.04, 0.0))
	_create_cylinder(lantern_pivot, 0.05, 0.05, mat_iron, Vector3(0.0, 0.02, 0.0))
	# 4 угловые железные стойки
	_create_box(lantern_pivot, Vector3(0.02, 0.26, 0.02), mat_iron, Vector3(-0.08, -0.18, -0.08))
	_create_box(lantern_pivot, Vector3(0.02, 0.26, 0.02), mat_iron, Vector3(0.08, -0.18, -0.08))
	_create_box(lantern_pivot, Vector3(0.02, 0.26, 0.02), mat_iron, Vector3(-0.08, -0.18, 0.08))
	_create_box(lantern_pivot, Vector3(0.02, 0.26, 0.02), mat_iron, Vector3(0.08, -0.18, 0.08))
	# Стеклянная колба с теплым свечением
	_create_cylinder(lantern_pivot, 0.085, 0.22, mat_lantern_glass, Vector3(0.0, -0.18, 0.0))
	# Яркое керосиновое пламя фитиля внутри
	_create_cylinder(lantern_pivot, 0.03, 0.07, mat_lantern_flame, Vector3(0.0, -0.18, 0.0))
	# Нижний резервуар для масла
	_create_cylinder(lantern_pivot, 0.12, 0.08, mat_iron, Vector3(0.0, -0.32, 0.0))

	# Основной источник теплого янтарного света
	lantern_light = OmniLight3D.new()
	lantern_light.name = "CaravanOmniLight"
	lantern_light.light_color = Color(1.0, 0.74, 0.32, 1.0)
	lantern_light.light_energy = 3.6
	lantern_light.omni_range = 16.0
	lantern_light.shadow_enabled = true
	lantern_light.position = Vector3(0.0, -0.18, 0.0)
	lantern_pivot.add_child(lantern_light)

	# 4 больших деревянных колеса со спицами и железными ободами
	var wheel_data := [
		Vector3(-1.18, 0.55, -1.2), # Переднее левое
		Vector3(1.18, 0.55, -1.2),  # Переднее правое
		Vector3(-1.18, 0.55, 1.2),  # Заднее левое
		Vector3(1.18, 0.55, 1.2)   # Заднее правое
	]
	for wpos: Vector3 in wheel_data:
		var wheel := _build_wheel()
		wheel.position = wpos
		carriage.add_child(wheel)
		wheels.append(wheel)

	# Дышло и упряжь (соединение повозки с ослом)
	_create_box(carriage, Vector3(0.12, 0.12, 2.2), mat_wood_dark, Vector3(-0.4, 0.55, -2.8))
	_create_box(carriage, Vector3(0.12, 0.12, 2.2), mat_wood_dark, Vector3(0.4, 0.55, -2.8))
	_create_box(carriage, Vector3(1.0, 0.1, 0.1), mat_wood_dark, Vector3(0.0, 0.55, -3.8))

func _build_wheel() -> Node3D:
	var w := Node3D.new()

	# 1. Железный обод (радиус 0.52, ширина 0.12)
	var rim := _create_cylinder(w, 0.52, 0.12, mat_iron)
	rim.rotation.z = PI * 0.5

	# 12 выступающих стальных грунтозацепов / накладок по всему ободу
	# Благодаря им вращение колеса видно С ЛЮБОЙ ДИСТАНЦИИ И УГЛА ОБЗОРА!
	for i in range(12):
		var angle := float(i) * (TAU / 12.0)
		var cleat_pos := Vector3(0.0, sin(angle) * 0.525, cos(angle) * 0.525)
		_create_box(w, Vector3(0.14, 0.04, 0.08), mat_rim_cleat, cleat_pos, Vector3(-angle, 0.0, 0.0))
		# Заклепка с внешней стороны обода
		_create_box(w, Vector3(0.04, 0.04, 0.04), mat_rim_cleat, Vector3(0.065, sin(angle) * 0.48, cos(angle) * 0.48))
		# Заклепка с внутренней стороны обода
		_create_box(w, Vector3(0.04, 0.04, 0.04), mat_rim_cleat, Vector3(-0.065, sin(angle) * 0.48, cos(angle) * 0.48))

	# 2. Деревянная ступица (радиус 0.16, ширина 0.20)
	var hub := _create_cylinder(w, 0.16, 0.20, mat_wood_dark)
	hub.rotation.z = PI * 0.5

	# Железное кольцо ступицы
	var hub_ring := _create_cylinder(w, 0.17, 0.06, mat_spoke_band)
	hub_ring.rotation.z = PI * 0.5

	# Внешняя массивная ступичная гайка с чекой (ярко крутится в самом центре)
	var axle_nut := _create_box(w, Vector3(0.08, 0.10, 0.10), mat_rim_cleat, Vector3(0.11, 0.0, 0.0))
	_create_box(axle_nut, Vector3(0.04, 0.24, 0.03), mat_spoke_band, Vector3(0.02, 0.0, 0.0), Vector3(deg_to_rad(45.0), 0.0, 0.0))

	# Внутренняя гайка ступицы
	var axle_nut_in := _create_box(w, Vector3(0.08, 0.10, 0.10), mat_rim_cleat, Vector3(-0.11, 0.0, 0.0))
	_create_box(axle_nut_in, Vector3(0.04, 0.24, 0.03), mat_spoke_band, Vector3(-0.02, 0.0, 0.0), Vector3(deg_to_rad(45.0), 0.0, 0.0))

	# 3. 8 деревянных спиц с железными бандажами
	for i in range(4):
		var ang := float(i) * (PI / 4.0)
		var spoke := _create_box(w, Vector3(0.06, 0.96, 0.06), mat_wood_light)
		spoke.rotation.x = ang

		# Металлические заклепки/бандажи на спицах ближе к ободу
		_create_box(spoke, Vector3(0.07, 0.06, 0.07), mat_spoke_band, Vector3(0.0, 0.34, 0.0))
		_create_box(spoke, Vector3(0.07, 0.06, 0.07), mat_spoke_band, Vector3(0.0, -0.34, 0.0))

	return w


# =========================================================================
# 2. ОСЁЛ (АНИМИРОВАННЫЙ 3D ПЕРСОНАЖ КАРАВАНА)
# =========================================================================
func _build_donkey() -> void:
	donkey_root = Node3D.new()
	donkey_root.name = "Donkey"
	# Осёл находится впереди повозки (Z = -4.2)
	donkey_root.position = Vector3(0.0, 0.0, -4.2)
	add_child(donkey_root)

	# Туловище осла (овальное, высота центра ~0.95)
	var body := _create_box(donkey_root, Vector3(0.65, 0.70, 1.45), mat_donkey_fur, Vector3(0.0, 0.95, 0.0))
	# Светлый живот
	_create_box(body, Vector3(0.55, 0.22, 1.35), mat_donkey_muzzle, Vector3(0.0, -0.26, 0.0))
	# Вьючное седло / упряжь на спине
	_create_box(body, Vector3(0.72, 0.25, 0.65), mat_leather, Vector3(0.0, 0.32, 0.0))

	# Шея (наклонена вперед и вверх)
	var neck := _create_box(donkey_root, Vector3(0.38, 0.65, 0.42), mat_donkey_fur, Vector3(0.0, 1.35, -0.65), Vector3(deg_to_rad(28.0), 0.0, 0.0))
	# Темная грива
	_create_box(neck, Vector3(0.12, 0.68, 0.18), mat_donkey_dark, Vector3(0.0, 0.02, 0.22))

	# Медный нагрудный фонарь осла (освещает путь перед копытами)
	var donkey_lantern := Node3D.new()
	donkey_lantern.name = "DonkeyLantern"
	donkey_lantern.position = Vector3(0.0, 0.88, -0.78)
	donkey_root.add_child(donkey_lantern)
	_create_box(donkey_lantern, Vector3(0.14, 0.06, 0.14), mat_iron, Vector3(0.0, 0.08, 0.0))
	_create_cylinder(donkey_lantern, 0.06, 0.12, mat_lantern_glass, Vector3.ZERO)
	_create_cylinder(donkey_lantern, 0.02, 0.05, mat_lantern_flame, Vector3.ZERO)
	_create_box(donkey_lantern, Vector3(0.14, 0.05, 0.14), mat_iron, Vector3(0.0, -0.07, 0.0))

	donkey_lantern_light = OmniLight3D.new()
	donkey_lantern_light.name = "DonkeyLanternLight"
	donkey_lantern_light.light_color = Color(1.0, 0.80, 0.40, 1.0)
	donkey_lantern_light.light_energy = 2.4
	donkey_lantern_light.omni_range = 10.0
	donkey_lantern_light.shadow_enabled = false
	donkey_lantern.add_child(donkey_lantern_light)

	# Голова осла
	donkey_head = Node3D.new()
	donkey_head.name = "DonkeyHead"
	donkey_head.position = Vector3(0.0, 1.62, -0.88)
	donkey_root.add_child(donkey_head)

	# Череп
	_create_box(donkey_head, Vector3(0.36, 0.38, 0.52), mat_donkey_fur, Vector3(0.0, 0.0, 0.0))
	# Морда (вытянутая вперед и вниз со светлым носом)
	_create_box(donkey_head, Vector3(0.30, 0.28, 0.42), mat_donkey_muzzle, Vector3(0.0, -0.12, -0.38))
	# Черный кончик носа / ноздри
	_create_box(donkey_head, Vector3(0.24, 0.14, 0.12), mat_donkey_dark, Vector3(0.0, -0.15, -0.58))
	# Глаза
	_create_box(donkey_head, Vector3(0.40, 0.09, 0.09), mat_donkey_dark, Vector3(0.0, 0.08, -0.08))

	# Длинные характерные уши осла!
	var ear_left := _create_box(donkey_head, Vector3(0.12, 0.45, 0.08), mat_donkey_fur, Vector3(-0.16, 0.38, 0.12), Vector3(deg_to_rad(-18.0), deg_to_rad(-15.0), deg_to_rad(-22.0)))
	_create_box(ear_left, Vector3(0.07, 0.38, 0.04), mat_donkey_muzzle, Vector3(0.0, 0.0, -0.03))
	donkey_ears.append(ear_left)

	var ear_right := _create_box(donkey_head, Vector3(0.12, 0.45, 0.08), mat_donkey_fur, Vector3(0.16, 0.38, 0.12), Vector3(deg_to_rad(-18.0), deg_to_rad(15.0), deg_to_rad(22.0)))
	_create_box(ear_right, Vector3(0.07, 0.38, 0.04), mat_donkey_muzzle, Vector3(0.0, 0.0, -0.03))
	donkey_ears.append(ear_right)

	# 4 ноги осла с копытами
	var leg_coords := [
		Vector3(-0.24, 0.72, -0.48), # Передняя левая
		Vector3(0.24, 0.72, -0.48),  # Передняя правая
		Vector3(-0.24, 0.72, 0.48),  # Задняя левая
		Vector3(0.24, 0.72, 0.48)   # Задняя правая
	]
	for lpos: Vector3 in leg_coords:
		var leg_pivot := Node3D.new()
		leg_pivot.position = lpos
		donkey_root.add_child(leg_pivot)

		# Верхняя часть ноги
		_create_box(leg_pivot, Vector3(0.16, 0.42, 0.18), mat_donkey_fur, Vector3(0.0, -0.21, 0.0))
		# Нижняя часть ноги
		_create_box(leg_pivot, Vector3(0.13, 0.35, 0.14), mat_donkey_fur, Vector3(0.0, -0.52, 0.0))
		# Темное копыто
		_create_box(leg_pivot, Vector3(0.15, 0.12, 0.17), mat_donkey_dark, Vector3(0.0, -0.71, 0.01))

		donkey_legs.append(leg_pivot)

	# Хвост с кисточкой
	donkey_tail = Node3D.new()
	donkey_tail.position = Vector3(0.0, 1.05, 0.72)
	donkey_root.add_child(donkey_tail)
	_create_cylinder(donkey_tail, 0.04, 0.45, mat_donkey_fur, Vector3(0.0, -0.22, 0.08), Vector3(deg_to_rad(15.0), 0.0, 0.0))
	_create_box(donkey_tail, Vector3(0.12, 0.18, 0.12), mat_donkey_dark, Vector3(0.0, -0.46, 0.14))

func _build_living_fx() -> void:
	var se := get_node_or_null("/root/SandEffects") if is_inside_tree() else null
	var puff_tex: Texture2D = se.get("tex_sand_puff") if se else null

	var dust_grad := Gradient.new()
	dust_grad.colors = PackedColorArray([Color(0.90, 0.76, 0.50, 0.45), Color(0.84, 0.68, 0.44, 0.0)])
	dust_grad.offsets = PackedFloat32Array([0.0, 1.0])
	var dust_ramp := GradientTexture1D.new()
	dust_ramp.gradient = dust_grad

	var dust_mat := StandardMaterial3D.new()
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.vertex_color_use_as_albedo = true
	if puff_tex:
		dust_mat.albedo_texture = puff_tex
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.billboard_keep_scale = true
	var dust_quad := QuadMesh.new()
	dust_quad.size = Vector2(0.85, 0.85)
	dust_quad.material = dust_mat

	for side_i in range(2):
		var wp := GPUParticles3D.new()
		wp.name = "WheelDust_L" if side_i == 0 else "WheelDust_R"
		wp.amount = 16
		wp.lifetime = 0.9
		wp.emitting = false
		wp.local_coords = false
		wp.visibility_aabb = AABB(Vector3(-4.0, -2.0, -4.0), Vector3(8.0, 6.0, 8.0))
		var wp_mat := ParticleProcessMaterial.new()
		wp_mat.direction = Vector3(0.0, 0.45, 1.0).normalized()
		wp_mat.spread = 28.0
		wp_mat.initial_velocity_min = 0.8
		wp_mat.initial_velocity_max = 2.0
		wp_mat.gravity = Vector3(0.0, 0.35, 0.0)
		wp_mat.scale_min = 0.75
		wp_mat.scale_max = 1.65
		wp_mat.color_ramp = dust_ramp
		wp.process_material = wp_mat
		wp.draw_pass_1 = dust_quad
		wp.position = Vector3(-1.18 if side_i == 0 else 1.18, 0.08, 1.25)
		add_child(wp)
		if side_i == 0:
			_wheel_dust_l = wp
		else:
			_wheel_dust_r = wp

	# Дым повреждений каравана (при HP < 55%)
	_damage_smoke = GPUParticles3D.new()
	_damage_smoke.name = "CaravanDamageSmoke"
	_damage_smoke.amount = 22
	_damage_smoke.lifetime = 1.6
	_damage_smoke.emitting = false
	_damage_smoke.local_coords = false
	_damage_smoke.visibility_aabb = AABB(Vector3(-5.0, -2.0, -5.0), Vector3(10.0, 10.0, 10.0))
	var sm_pmat := ParticleProcessMaterial.new()
	sm_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sm_pmat.emission_box_extents = Vector3(0.75, 0.25, 1.1)
	sm_pmat.direction = Vector3(0.0, 1.0, 0.0)
	sm_pmat.spread = 22.0
	sm_pmat.initial_velocity_min = 1.0
	sm_pmat.initial_velocity_max = 2.2
	sm_pmat.gravity = Vector3(0.0, 0.6, 0.0)
	sm_pmat.scale_min = 0.9
	sm_pmat.scale_max = 2.3
	var sm_grad := Gradient.new()
	sm_grad.colors = PackedColorArray([Color(0.08, 0.07, 0.07, 0.78), Color(0.14, 0.13, 0.12, 0.0)])
	sm_grad.offsets = PackedFloat32Array([0.0, 1.0])
	var sm_ramp := GradientTexture1D.new()
	sm_ramp.gradient = sm_grad
	sm_pmat.color_ramp = sm_ramp
	_damage_smoke.process_material = sm_pmat
	var sm_mat := StandardMaterial3D.new()
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_mat.vertex_color_use_as_albedo = true
	if puff_tex:
		sm_mat.albedo_texture = puff_tex
	sm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm_mat.billboard_keep_scale = true
	var sm_quad := QuadMesh.new()
	sm_quad.size = Vector2(1.2, 1.2)
	sm_quad.material = sm_mat
	_damage_smoke.draw_pass_1 = sm_quad
	_damage_smoke.position = Vector3(0.0, 1.35, -0.4)
	add_child(_damage_smoke)

	# Мягкий объёмный ореол вокруг фонаря повозки
	_lantern_fog = FogVolume.new()
	_lantern_fog.name = "CaravanLanternFog"
	_lantern_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	_lantern_fog.size = Vector3(3.2, 2.6, 3.2)
	_lantern_fog_mat = FogMaterial.new()
	_lantern_fog_mat.density = 0.045
	_lantern_fog_mat.albedo = Color(1.0, 0.78, 0.42)
	_lantern_fog_mat.emission = Color(0.28, 0.16, 0.04)
	_lantern_fog_mat.edge_fade = 0.55
	_lantern_fog.material = _lantern_fog_mat
	if lantern_pivot and is_instance_valid(lantern_pivot):
		lantern_pivot.add_child(_lantern_fog)
	else:
		_lantern_fog.position = Vector3(0.0, 2.2, -1.8)
		add_child(_lantern_fog)

	if lantern_light:
		lantern_light.distance_fade_enabled = true
	if donkey_lantern_light:
		donkey_lantern_light.shadow_enabled = false
		donkey_lantern_light.distance_fade_enabled = true


func set_damage_state(hp_ratio: float) -> void:
	if not _damage_smoke or not is_instance_valid(_damage_smoke):
		return
	if hp_ratio < 0.55:
		_damage_smoke.emitting = true
		_damage_smoke.amount_ratio = clampf((0.55 - hp_ratio) / 0.45, 0.25, 1.0)
	else:
		_damage_smoke.emitting = false


# =========================================================================
# 3. АНИМАЦИЯ ХОДЬБЫ И ДВИЖЕНИЯ
# =========================================================================
func update_animation(delta: float, is_moving: bool, move_speed: float, walk_phase: float) -> void:
	anim_timer += delta
	var dust_spd := clampf(move_speed / 2.25, 0.7, 2.2)
	if _wheel_dust_l:
		_wheel_dust_l.emitting = is_moving
		_wheel_dust_l.speed_scale = dust_spd
	if _wheel_dust_r:
		_wheel_dust_r.emitting = is_moving
		_wheel_dust_r.speed_scale = dust_spd

	if is_moving:
		# Вращение колес вперед в направлении движения (-Z) со скоростью каравана (радиус ~0.52)
		var wheel_rot: float = (move_speed / 0.52) * delta
		for w: Node3D in wheels:
			w.rotate_x(-wheel_rot)

		# Шаг осла: передние и задние ноги двигаются диагонально (FL-BR, FR-BL)
		var leg_angle: float = sin(walk_phase * 4.0) * deg_to_rad(28.0)
		if donkey_legs.size() >= 4:
			donkey_legs[0].rotation.x = leg_angle       # Передняя левая
			donkey_legs[1].rotation.x = -leg_angle      # Передняя правая
			donkey_legs[2].rotation.x = -leg_angle      # Задняя левая
			donkey_legs[3].rotation.x = leg_angle       # Задняя правая

		# Покачивание туловища и головы осла
		if donkey_root:
			donkey_root.position.y = abs(sin(walk_phase * 8.0)) * 0.04
		if donkey_head:
			donkey_head.rotation.x = sin(walk_phase * 4.0) * deg_to_rad(6.0)

		# Шевеление ушами осла
		if donkey_ears.size() >= 2:
			donkey_ears[0].rotation.z = deg_to_rad(-22.0) + sin(walk_phase * 3.0) * deg_to_rad(6.0)
			donkey_ears[1].rotation.z = deg_to_rad(22.0) - cos(walk_phase * 3.0) * deg_to_rad(6.0)

		# Виляние хвоста
		if donkey_tail:
			donkey_tail.rotation.z = sin(walk_phase * 5.0) * deg_to_rad(18.0)

		# Мягкое покачивание тента повозки на песчаных неровностях
		if canopy_root:
			canopy_root.rotation.z = sin(walk_phase * 2.0) * deg_to_rad(1.2)
			canopy_root.rotation.x = cos(walk_phase * 2.5) * deg_to_rad(1.0)

		# Динамическое раскачивание подвесного фонаря на крюке (инерция движения + ветер)
		if lantern_pivot:
			lantern_pivot.rotation.z = sin(walk_phase * 2.2) * deg_to_rad(14.0) + sin(anim_timer * 2.8) * deg_to_rad(3.5)
			lantern_pivot.rotation.x = cos(walk_phase * 2.0) * deg_to_rad(9.0)
	else:
		# Остановка — возврат ног в исходное положение
		for l: Node3D in donkey_legs:
			l.rotation.x = lerp_angle(l.rotation.x, 0.0, delta * 8.0)
		if donkey_tail:
			donkey_tail.rotation.z = sin(walk_phase * 1.5) * deg_to_rad(8.0)
		if lantern_pivot:
			lantern_pivot.rotation.z = sin(anim_timer * 2.2) * deg_to_rad(4.0)
			lantern_pivot.rotation.x = cos(anim_timer * 1.8) * deg_to_rad(2.5)

	# Периодически проверяем ночь/бурю, чтобы фонари служили маяком в темноте и пыли
	_env_check_timer += delta
	if _env_check_timer >= 0.3:
		_env_check_timer = 0.0
		if not _world_setup or not is_instance_valid(_world_setup):
			if is_inside_tree():
				_world_setup = get_tree().get_first_node_in_group("world_setup")
		var night_factor: float = 0.0
		var storm_factor: float = 0.0
		if _world_setup:
			if _world_setup.has_method("is_night") and _world_setup.is_night():
				night_factor = 1.0
			if _world_setup.has_method("get_sandstorm_intensity"):
				storm_factor = float(_world_setup.get_sandstorm_intensity())
		var boost_t: float = maxf(night_factor, storm_factor)
		_cached_lantern_boost = lerpf(1.0, 1.85, boost_t)

	# Живое мерцание керосинового пламени фонарей
	var flame_flicker: float = 1.0 + sin(anim_timer * 18.0) * 0.08 + cos(anim_timer * 34.0) * 0.05
	if lantern_light:
		lantern_light.light_energy = 3.6 * flame_flicker * _cached_lantern_boost
		lantern_light.omni_range = lerpf(14.0, 22.0, (_cached_lantern_boost - 1.0) / 0.85)
	if donkey_lantern_light:
		donkey_lantern_light.light_energy = 2.4 * flame_flicker * _cached_lantern_boost
		donkey_lantern_light.omni_range = lerpf(10.0, 16.0, (_cached_lantern_boost - 1.0) / 0.85)
	if _lantern_fog_mat:
		_lantern_fog_mat.density = 0.045 * _cached_lantern_boost

# =========================================================================
# 4. ДИНАМИЧЕСКИЙ ВИЗУАЛ ГРУЗА, БРОНИ И УСИЛЕНИЯ ХОДОВОЙ
# =========================================================================
func _clear_group(node: Node3D) -> void:
	if not node:
		return
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func set_cargo_visual(tier: String) -> void:
	if not cargo_root:
		return
	_clear_group(cargo_root)
	match tier:
		"empty":
			_create_box(cargo_root, Vector3(1.5, 0.04, 0.09), mat_leather, Vector3(0.0, 0.74, -1.35))
			_create_box(cargo_root, Vector3(1.5, 0.04, 0.09), mat_leather, Vector3(0.0, 0.74, -0.95))
		"light":
			var med_mat := StandardMaterial3D.new()
			med_mat.albedo_color = Color(0.92, 0.93, 0.95)
			med_mat.roughness = 0.30
			_create_box(cargo_root, Vector3(0.55, 0.32, 0.38), med_mat, Vector3(-0.58, 0.88, -1.32))
			_create_box(cargo_root, Vector3(0.24, 0.06, 0.39), mat_cargo_circuit, Vector3(-0.58, 0.88, -1.32))
			_create_box(cargo_root, Vector3(0.46, 0.28, 0.36), mat_leather, Vector3(0.52, 0.86, -1.30))
			_create_box(cargo_root, Vector3(0.48, 0.05, 0.08), mat_wheel_brass, Vector3(0.52, 1.01, -1.30))
		"heavy":
			_create_box(cargo_root, Vector3(0.82, 0.72, 0.78), mat_armor_plate, Vector3(-0.56, 1.08, -1.24))
			_create_box(cargo_root, Vector3(0.85, 0.08, 0.80), mat_cargo_hazard, Vector3(-0.56, 1.46, -1.24))
			_create_box(cargo_root, Vector3(0.76, 0.66, 0.74), mat_cargo_circuit, Vector3(0.54, 1.05, -1.26))
			_create_cylinder(cargo_root, 0.24, 0.68, mat_cargo_hazard, Vector3(0.0, 1.06, -1.32))
			_create_box(cargo_root, Vector3(1.85, 0.08, 0.10), mat_iron, Vector3(0.0, 1.45, -0.84))
		_: # "medium"
			_create_box(cargo_root, Vector3(0.65, 0.55, 0.65), mat_cargo_crate, Vector3(-0.65, 0.95, -1.2))
			_create_box(cargo_root, Vector3(0.55, 0.45, 0.55), mat_cargo_crate, Vector3(-0.65, 1.45, -1.2))
			_create_box(cargo_root, Vector3(0.7, 0.6, 0.5), mat_cargo_crate, Vector3(0.65, 0.98, -1.25))
			_create_box(cargo_root, Vector3(0.72, 0.06, 0.52), mat_iron, Vector3(0.65, 1.28, -1.25))
			_create_cylinder(cargo_root, 0.28, 0.65, mat_cargo_sack, Vector3(0.2, 1.0, -1.35))
			_create_cylinder(cargo_root, 0.25, 0.55, mat_cargo_sack, Vector3(-0.15, 0.95, -1.35))

func set_armor_level(lv: int) -> void:
	if not armor_root:
		return
	_clear_group(armor_root)
	if lv >= 1:
		# Бортовые клёпаные стальные бронелисты
		_create_box(armor_root, Vector3(0.06, 0.72, 3.45), mat_armor_plate, Vector3(-1.13, 1.08, 0.0))
		_create_box(armor_root, Vector3(0.06, 0.72, 3.45), mat_armor_plate, Vector3(1.13, 1.08, 0.0))
		for z_off in [-1.1, 0.0, 1.1]:
			_create_box(armor_root, Vector3(0.08, 0.74, 0.14), mat_iron, Vector3(-1.14, 1.08, z_off))
			_create_box(armor_root, Vector3(0.08, 0.74, 0.14), mat_iron, Vector3(1.14, 1.08, z_off))
	if lv >= 2:
		# Передний таранный щит и угловые броненакладки
		_create_box(armor_root, Vector3(2.34, 0.85, 0.08), mat_armor_rust, Vector3(0.0, 1.12, -1.83))
		_create_box(armor_root, Vector3(2.36, 0.14, 0.10), mat_armor_plate, Vector3(0.0, 1.48, -1.84))
		_create_box(armor_root, Vector3(0.16, 0.90, 0.16), mat_iron, Vector3(-1.14, 1.12, -1.80))
		_create_box(armor_root, Vector3(0.16, 0.90, 0.16), mat_iron, Vector3(1.14, 1.12, -1.80))
	if lv >= 3:
		# Верхние противоосколочные бортовые экраны и усиленная балка крыши
		_create_box(armor_root, Vector3(0.05, 0.42, 3.30), mat_armor_plate, Vector3(-1.12, 1.72, 0.0))
		_create_box(armor_root, Vector3(0.05, 0.42, 3.30), mat_armor_plate, Vector3(1.12, 1.72, 0.0))
		_create_box(armor_root, Vector3(2.32, 0.10, 0.14), mat_armor_plate, Vector3(0.0, 3.38, -1.68))

func set_wheels_level(lv: int) -> void:
	if not wheels_upgrade_root:
		return
	_clear_group(wheels_upgrade_root)
	if lv >= 1:
		# Латунно-стальные усилители осей и колпаки ступиц
		for z_ax in [-1.2, 1.2]:
			_create_box(wheels_upgrade_root, Vector3(2.28, 0.22, 0.22), mat_wheel_brass, Vector3(0.0, 0.48, z_ax))
			_create_cylinder(wheels_upgrade_root, 0.16, 0.16, mat_wheel_brass, Vector3(-1.24, 0.55, z_ax), Vector3(0.0, 0.0, PI * 0.5))
			_create_cylinder(wheels_upgrade_root, 0.16, 0.16, mat_wheel_brass, Vector3(1.24, 0.55, z_ax), Vector3(0.0, 0.0, PI * 0.5))
	if lv >= 2:
		# Усиленные амортизационные скобы на дышло и раму
		_create_box(wheels_upgrade_root, Vector3(0.18, 0.18, 2.24), mat_wheel_brass, Vector3(-0.4, 0.55, -2.8))
		_create_box(wheels_upgrade_root, Vector3(0.18, 0.18, 2.24), mat_wheel_brass, Vector3(0.4, 0.55, -2.8))
		_create_box(wheels_upgrade_root, Vector3(1.12, 0.16, 0.16), mat_armor_plate, Vector3(0.0, 0.55, -3.8))
