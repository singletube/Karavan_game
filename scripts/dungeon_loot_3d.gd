class_name DungeonLoot3D
extends RefCounted

## Генератор отдельных 3D-предметов лута для подземелий и развалин:
## 1. Патроны (Ammo Box) — немного патронов 2 случайных калибров
## 2. Аптечка (Medkit) — восстанавливает +25 HP здоровья игрока
## 3. Отдых / корм для осла (Donkey Care) — лечит осла/караван на +70 HP и снимает угрозу роя

const SND_PICKUP_PATH := "res://assets/audio/item_pickup.wav"

enum LootType {
	AMMO,
	MEDKIT,
	DONKEY_CARE,
	SCRAP_PARTS,
	DINARS_CACHE,
	WEAPON_CACHE,
	LORE_DATAPAD
}

const LORE_ENTRIES: Array[Dictionary] = [
	{"title": "СВОДКА №14", "text": "Караван-сарай пал на третий день. Киборги не спят — они просто экономят заряд в песке."},
	{"title": "МАРШРУТ «СОЛЯНЫЕ ВРАТА»", "text": "Не глуши ослика в каньоне Шахдад: вибрация будит зарытых штурмовиков."},
	{"title": "ПРИКАЗ СЕКТОРА ЗАР-9", "text": "Дроны-черепа наводят орду по тепловому следу. Сбивать при первом визуальном контакте."},
	{"title": "ДНЕВНИК КУРЬЕРА", "text": "Война с машинами проиграна ещё до нас. Мы лишь возим воду и патроны между уцелевшими стенами."},
	{"title": "ТЕХНИЧЕСКИЙ БЮЛЛЕТЕНЬ", "text": "Соль пустыни разъедает стволы за сотню выстрелов. Держи запчасти при себе."},
	{"title": "ПЕРЕХВАТ «ТЕГЕРАН-0»", "text": "Протокол пробуждения: звук выстрела в радиусе 28 метров переводит спящие единицы в боевой режим."},
	{"title": "ЗАПИСКА МЕХАНИКА ГАССАНА", "text": "Бронелисты на бортах держат удар, но перегружают ось. Усиливайте колёса перед тяжёлым грузом."},
	{"title": "АРХИВ БУНКЕРА", "text": "Последняя рота заварила шлюз изнутри. Если вы читаете это — забирайте ящики и уходите до заката."},
	{"title": "КАРТА КОЧЕВНИКОВ", "text": "В оазисах вода чистая, но у костров лучше не задерживаться: буря скрывает подход мертвецов."},
	{"title": "ШИФРОВКА ГИЛЬДИИ", "text": "За каждый доставленный груз база платит динарами. Берегите осла — без него в пустыне не выжить."},
	{"title": "ПРОТОКОЛ «ТИШИНА-0»", "text": "Крио-ядро в повозке содержит мастер-ключ отключения всех ретрансляторов ЗАР-9. Доставить любой ценой."},
	{"title": "ЧЁРНЫЙ ЯЩИК БОРТА-12", "text": "Мы шли на малом ходу над Красным каньоном, когда ЭМИ-импульс погасил приборы. Выжившие ушли к башне РЛС."},
	{"title": "ПОСЛЕДНИЙ КАРАВАН", "text": "Засада накрыла нас на 900-м километре. Бегуны зашли с флангов, пока стрелки прижимали к дюнам. Прячусь в схроне."},
	{"title": "ЗАМЕТКИ ОРУЖЕЙНИКА", "text": "Старые калаши держат песок лучше всего, но без запчастей затвор клинит уже после пары магазинов."},
	{"title": "ОТЧЁТ ПО «КОЛОССУ-04»", "text": "Броня Джаггернаута держит дробь в упор. Бейте в оптику черепа или подрывайте бочки на его пути."},
	{"title": "МАЯК БЕЛОГО МОРЯ", "text": "За пепельной пустошью лежит солончак. Там уже виден маяк Врат Тегерана — последний рубеж людей."},
]

# -------------------------------------------------------------------------
# ФАБРИКА СЛУЧАЙНОГО НАБОРА ПРЕДМЕТОВ (ОТ 1 ДО 3 ШТУК В ДАНЖЕ)
# -------------------------------------------------------------------------
static func spawn_dungeon_loot_set(parent: Node3D, dungeon_type: String) -> Array[Node3D]:
	var items: Array[Node3D] = []
	var roll := randf()
	var count: int = 1 if roll < 0.30 else (2 if roll < 0.80 else 3)

	# Список доступных точек спавна в зависимости от архитектуры данжа
	var spawn_points: Array[Vector3] = _get_dungeon_spawn_points(dungeon_type)
	spawn_points.shuffle()

	# Пул типов лута с акцентом на дефицитное выживание
	var loot_pool: Array[LootType] = [
		LootType.AMMO,
		LootType.AMMO,
		LootType.MEDKIT,
		LootType.MEDKIT,
		LootType.DONKEY_CARE,
		LootType.SCRAP_PARTS,
		LootType.SCRAP_PARTS,
		LootType.SCRAP_PARTS,
		LootType.DINARS_CACHE,
		LootType.DINARS_CACHE,
		LootType.DINARS_CACHE,
		LootType.WEAPON_CACHE
	]

	var total_slots := mini(count, spawn_points.size())
	for i in range(total_slots):
		var l_type: LootType = LootType.AMMO if (i == 0 and randf() < 0.65) else loot_pool.pick_random()
		if i == total_slots - 1 and total_slots >= 2 and (spawn_points.size() > count or randf() < 0.6):
			l_type = LootType.LORE_DATAPAD
		var p_pos: Vector3 = spawn_points[i]
		var item: Node3D = null

		match l_type:
			LootType.AMMO:
				item = create_ammo_pickup(p_pos)
			LootType.MEDKIT:
				item = create_medkit_pickup(p_pos)
			LootType.DONKEY_CARE:
				item = create_donkey_care_pickup(p_pos)
			LootType.SCRAP_PARTS:
				item = create_scrap_parts_pickup(p_pos)
			LootType.DINARS_CACHE:
				item = create_dinars_cache_pickup(p_pos)
			LootType.WEAPON_CACHE:
				item = create_weapon_cache_pickup(p_pos)
			LootType.LORE_DATAPAD:
				item = create_lore_datapad_pickup(p_pos)

		if item:
			parent.add_child(item)
			items.append(item)

	return items

# Координаты укрытий, алтарей, столов и комнат внутри развалин
static func _get_dungeon_spawn_points(dungeon_type: String) -> Array[Vector3]:
	match dungeon_type:
		"ancient_ruins":
			# Внутри древнего храма: на постаменте алтаря, между колоннами и в тайных нишах
			return [
				Vector3(0.0, 2.15, 0.0),    # Центр алтаря
				Vector3(-3.2, 0.45, -2.5),  # Левый портик
				Vector3(3.2, 0.45, -2.5),   # Правый портик
				Vector3(0.0, 0.45, -6.8),   # Задняя стена святилища
				Vector3(-2.8, 0.45, 3.2),   # Входные ступени слева
				Vector3(2.8, 0.45, 3.2)     # Входные ступени справа
			]
		"bunker_ruins":
			# Внутри военного бункера: на командном столе, оружейных стеллажах и в шлюзе
			return [
				Vector3(0.0, 0.45, 0.0),     # Центр бункера
				Vector3(-4.5, 0.45, -3.2),   # Оружейный арсенал
				Vector3(4.5, 0.45, -3.2),    # Комната связи
				Vector3(-3.8, 0.45, 3.8),    # Склад провизии
				Vector3(0.0, 0.45, 5.5)      # Входной шлюз
			]
		"clay_ruins":
			# Караван-сарай: во внутреннем дворике, жилых кельях и у колодца
			return [
				Vector3(0.0, 0.45, -2.2),    # Рядом с колодцем во дворе
				Vector3(-4.2, 0.45, 1.5),    # Западная комната караванщиков
				Vector3(4.2, 0.45, 1.5),     # Восточная комната отдыха
				Vector3(-3.8, 0.45, -4.5),   # Угловой склад
				Vector3(3.8, 0.45, -4.5)     # Стойло для вьючных животных
			]
		"plane_wreck_ruins":
			# Упавший самолет: в грузовом отсеке, кабине пилотов и за крылом
			return [
				Vector3(0.0, 0.55, 0.0),     # Грузовой отсек
				Vector3(0.0, 0.65, -5.5),    # Кабина пилотов
				Vector3(-3.5, 0.35, 2.2),    # Обломки левого крыла
				Vector3(3.5, 0.35, 2.2),     # Обломки правого крыла
				Vector3(0.0, 0.45, 6.2)      # Хвостовой грузовой люк
			]
		"crawl_shelter":
			# Засыпанный схрон
			return [
				Vector3(0.0, 0.35, 0.0),
				Vector3(-1.8, 0.35, -1.5),
				Vector3(1.8, 0.35, -1.5),
				Vector3(0.0, 0.35, 2.2)
			]
		"radar_tower":
			return [
				Vector3(-2.4, 0.50, 1.8),
				Vector3(2.2, 0.50, 1.6),
				Vector3(0.0, 0.50, -2.5),
				Vector3(-3.0, 0.50, -2.2)
			]
		"convoy_ambush":
			return [
				Vector3(2.0, 0.40, 1.2),
				Vector3(-2.5, 0.40, -1.4),
				Vector3(0.4, 0.40, -2.4),
				Vector3(-1.8, 0.40, 2.2)
			]
		"solar_farm":
			return [
				Vector3(-4.2, 0.40, 2.2),
				Vector3(0.0, 0.40, -1.5),
				Vector3(3.0, 0.40, 2.2),
				Vector3(-2.2, 0.40, -3.5)
			]
		"missile_silo":
			return [
				Vector3(-3.2, 0.40, 1.8),
				Vector3(3.2, 0.40, -1.8),
				Vector3(0.0, 0.40, 3.6),
				Vector3(0.0, 0.40, -3.6)
			]
		_: # По умолчанию
			return [
				Vector3(-2.0, 0.40, -2.0),
				Vector3(2.0, 0.40, -2.0),
				Vector3(-2.0, 0.40, 2.0),
				Vector3(2.0, 0.40, 2.0)
			]

# =========================================================================
# 1. ПАТРОНЫ (AMMO BOX PICKUP)
# =========================================================================
static func create_ammo_pickup(pos: Vector3) -> Node3D:
	var root := _create_pickup_base("AmmoPickup", pos, LootType.AMMO, "[E] Взять патроны (немного)")

	# 3D Модель: металлический армейский ящик защитного цвета с желтой маркировкой
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.52, 0.32, 0.32)
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh
	mi.position = Vector3(0.0, 0.16, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.44, 0.26)
	mat.metallic = 0.85
	mat.roughness = 0.35
	var tex_metal := PropModels3D._load_tex("blued_metal.png")
	if tex_metal:
		mat.albedo_texture = tex_metal
		mat.uv1_triplanar = true
	mi.material_override = mat
	root.add_child(mi)

	# Желтая маркировочная полоса боеприпасов и ручка-защёлка
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.53, 0.06, 0.33)
	var mi_str := MeshInstance3D.new()
	mi_str.mesh = stripe_mesh
	mi_str.position = Vector3(0.0, 0.18, 0.0)
	var mat_str := StandardMaterial3D.new()
	mat_str.albedo_color = Color(0.95, 0.82, 0.22)
	var tex_hazard := PropModels3D._load_tex("barrel_hazard.png")
	if tex_hazard:
		mat_str.albedo_texture = tex_hazard
		mat_str.uv1_triplanar = true
	mat_str.emission_enabled = true
	mat_str.emission = Color(0.95, 0.82, 0.22) * 0.35
	mi_str.material_override = mat_str
	root.add_child(mi_str)

	# Крышка ящика, ручка и ряд латунных патронов сверху
	var lid := MeshInstance3D.new()
	var lid_m := BoxMesh.new()
	lid_m.size = Vector3(0.55, 0.04, 0.35)
	lid.mesh = lid_m
	lid.position = Vector3(0.0, 0.32, 0.0)
	lid.material_override = mat
	root.add_child(lid)

	var handle := MeshInstance3D.new()
	var h_m := BoxMesh.new()
	h_m.size = Vector3(0.18, 0.03, 0.04)
	handle.mesh = h_m
	handle.position = Vector3(0.0, 0.36, 0.0)
	handle.material_override = mat
	root.add_child(handle)

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.82, 0.65, 0.24)
	mat_brass.metallic = 0.92
	mat_brass.roughness = 0.28
	for bi in range(4):
		var shell := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.014
		sm.bottom_radius = 0.014
		sm.height = 0.08
		shell.mesh = sm
		shell.position = Vector3(-0.09 + float(bi) * 0.06, 0.35, 0.10)
		shell.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		shell.material_override = mat_brass
		root.add_child(shell)

	# Мягкий янтарный свет
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.3)
	light.light_energy = 1.4
	light.omni_range = 2.8
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 0.35, 0.0)
	root.add_child(light)

	return root

# =========================================================================
# 2. АПТЕЧКА (MEDKIT PICKUP)
# =========================================================================
static func create_medkit_pickup(pos: Vector3) -> Node3D:
	var root := _create_pickup_base("MedkitPickup", pos, LootType.MEDKIT, "[E] Взять аптечку (+25 HP)")

	# Белый полевой медицинский кейс
	var case_mesh := BoxMesh.new()
	case_mesh.size = Vector3(0.46, 0.34, 0.20)
	var mi := MeshInstance3D.new()
	mi.mesh = case_mesh
	mi.position = Vector3(0.0, 0.17, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.85, 0.88)
	mat.roughness = 0.35
	mat.metallic = 0.25
	var tex_riv := PropModels3D._load_tex("plane_rivets.png")
	if tex_riv:
		mat.albedo_texture = tex_riv
		mat.uv1_triplanar = true
	mi.material_override = mat
	root.add_child(mi)

	# Красный медицинский крест на крышке
	var cross_h := BoxMesh.new()
	cross_h.size = Vector3(0.22, 0.08, 0.21)
	var mi_ch := MeshInstance3D.new()
	mi_ch.mesh = cross_h
	mi_ch.position = Vector3(0.0, 0.17, 0.0)

	var cross_v := BoxMesh.new()
	cross_v.size = Vector3(0.08, 0.22, 0.21)
	var mi_cv := MeshInstance3D.new()
	mi_cv.mesh = cross_v
	mi_cv.position = Vector3(0.0, 0.17, 0.0)

	var mat_cross := StandardMaterial3D.new()
	mat_cross.albedo_color = Color(0.95, 0.08, 0.08)
	mat_cross.emission_enabled = true
	mat_cross.emission = Color(0.95, 0.08, 0.08) * 0.8
	mi_ch.material_override = mat_cross
	mi_cv.material_override = mat_cross
	root.add_child(mi_ch)
	root.add_child(mi_cv)

	# Ручка медицинского кейса
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.18, 0.05, 0.06)
	handle.mesh = hm
	handle.position = Vector3(0.0, 0.36, 0.0)
	handle.material_override = mat
	root.add_child(handle)

	# Зелено-изумрудный луч медицинской помощи
	var light := OmniLight3D.new()
	light.light_color = Color(0.2, 1.0, 0.4)
	light.light_energy = 1.6
	light.omni_range = 2.8
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 0.35, 0.0)
	root.add_child(light)

	return root

# =========================================================================
# 3. ОТДЫХ И КОРМ ДЛЯ ОСЛА (DONKEY CARE PICKUP)
# =========================================================================
static func create_donkey_care_pickup(pos: Vector3) -> Node3D:
	var root := _create_pickup_base("DonkeyCarePickup", pos, LootType.DONKEY_CARE, "[E] Отдых для осла (+70 HP каравану)")

	# Холщовый мешок отборного овса
	var sack_mesh := CylinderMesh.new()
	sack_mesh.top_radius = 0.20
	sack_mesh.bottom_radius = 0.26
	sack_mesh.height = 0.42
	var mi_sack := MeshInstance3D.new()
	mi_sack.mesh = sack_mesh
	mi_sack.position = Vector3(-0.12, 0.21, 0.0)

	var mat_sack := StandardMaterial3D.new()
	mat_sack.albedo_color = Color(0.66, 0.56, 0.40)
	mat_sack.roughness = 0.92
	var tex_burlap := PropModels3D._load_tex("sandbag_burlap.png")
	if tex_burlap:
		mat_sack.albedo_texture = tex_burlap
		mat_sack.uv1_triplanar = true
	mi_sack.material_override = mat_sack
	root.add_child(mi_sack)

	# Деревянное ведро с чистой родниковой водой
	var bucket_mesh := CylinderMesh.new()
	bucket_mesh.top_radius = 0.18
	bucket_mesh.bottom_radius = 0.14
	bucket_mesh.height = 0.34
	var mi_bucket := MeshInstance3D.new()
	mi_bucket.mesh = bucket_mesh
	mi_bucket.position = Vector3(0.18, 0.17, 0.0)

	var mat_bucket := StandardMaterial3D.new()
	mat_bucket.albedo_color = Color(0.55, 0.38, 0.24)
	mat_bucket.roughness = 0.78
	var tex_wood := PropModels3D._load_tex("caravan_wood_planks.png")
	if tex_wood:
		mat_bucket.albedo_texture = tex_wood
		mat_bucket.uv1_triplanar = true
	mi_bucket.material_override = mat_bucket
	root.add_child(mi_bucket)

	# Водная гладь внутри ведра
	var water_mesh := CylinderMesh.new()
	water_mesh.top_radius = 0.16
	water_mesh.bottom_radius = 0.16
	water_mesh.height = 0.04
	var mi_w := MeshInstance3D.new()
	mi_w.mesh = water_mesh
	mi_w.position = Vector3(0.18, 0.32, 0.0)
	var mat_w := StandardMaterial3D.new()
	mat_w.albedo_color = Color(0.2, 0.75, 0.95, 0.8)
	mat_w.roughness = 0.1
	mat_w.emission_enabled = true
	mat_w.emission = Color(0.1, 0.6, 0.9) * 0.5
	mi_w.material_override = mat_w
	root.add_child(mi_w)

	# Тёплое золотое свечение заботы
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.80, 0.35)
	light.light_energy = 1.8
	light.omni_range = 3.2
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 0.40, 0.0)
	root.add_child(light)

	return root

# =========================================================================
# 4. ЗАПЧАСТИ (SCRAP PARTS PICKUP)
# =========================================================================
static func create_scrap_parts_pickup(pos: Vector3) -> Node3D:
	var root := _create_pickup_base("ScrapPartsPickup", pos, LootType.SCRAP_PARTS, "[E] Взять запчасти (+1–2)")

	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.46, 0.28, 0.34)
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh
	mi.position = Vector3(0.0, 0.14, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.54, 0.46, 0.40)
	mat.metallic = 0.88
	mat.roughness = 0.42
	var tex_rust := PropModels3D._load_tex("corrugated_rust.png")
	if tex_rust:
		mat.albedo_texture = tex_rust
		mat.uv1_triplanar = true
	mi.material_override = mat
	root.add_child(mi)

	var gear_mesh := CylinderMesh.new()
	gear_mesh.top_radius = 0.14
	gear_mesh.bottom_radius = 0.14
	gear_mesh.height = 0.06
	var mi_g := MeshInstance3D.new()
	mi_g.mesh = gear_mesh
	mi_g.position = Vector3(0.0, 0.30, 0.0)
	var mat_g := StandardMaterial3D.new()
	mat_g.albedo_color = Color(1.0, 0.58, 0.18)
	mat_g.metallic = 0.75
	mat_g.emission_enabled = true
	mat_g.emission = Color(1.0, 0.52, 0.12) * 0.65
	mi_g.material_override = mat_g
	root.add_child(mi_g)

	# Гаечный ключ поверх ящика запчастей
	var wrench := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.30, 0.03, 0.05)
	wrench.mesh = wm
	wrench.position = Vector3(0.04, 0.30, 0.08)
	wrench.rotation_degrees = Vector3(0.0, 28.0, 0.0)
	wrench.material_override = mat
	root.add_child(wrench)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.58, 0.18)
	light.light_energy = 1.6
	light.omni_range = 2.8
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 0.38, 0.0)
	root.add_child(light)

	return root

# =========================================================================
# 5. ТАЙНИК С ДИНАРАМИ (DINARS CACHE PICKUP)
# =========================================================================
static func create_dinars_cache_pickup(pos: Vector3) -> Node3D:
	var root := _create_pickup_base("DinarsCachePickup", pos, LootType.DINARS_CACHE, "[E] Взять тайник с динарами")

	var case_mesh := BoxMesh.new()
	case_mesh.size = Vector3(0.36, 0.20, 0.26)
	var mi := MeshInstance3D.new()
	mi.mesh = case_mesh
	mi.position = Vector3(0.0, 0.10, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.60, 0.20)
	mat.metallic = 0.90
	mat.roughness = 0.28
	var tex_din := PropModels3D._load_tex("blued_metal.png")
	if tex_din:
		mat.albedo_texture = tex_din
		mat.uv1_triplanar = true
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.66, 0.20) * 0.25
	mi.material_override = mat
	root.add_child(mi)

	# Латунный замок и стопка динар на крышке
	var clasp := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.08, 0.06, 0.04)
	clasp.mesh = cm
	clasp.position = Vector3(0.0, 0.14, 0.14)
	clasp.material_override = mat
	root.add_child(clasp)

	var coins := MeshInstance3D.new()
	var com := CylinderMesh.new()
	com.top_radius = 0.045
	com.bottom_radius = 0.045
	com.height = 0.05
	coins.mesh = com
	coins.position = Vector3(0.08, 0.22, 0.0)
	coins.material_override = mat
	root.add_child(coins)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.25)
	light.light_energy = 1.8
	light.omni_range = 3.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 0.34, 0.0)
	root.add_child(light)

	return root

# =========================================================================
# 6. ОРУЖЕЙНЫЙ ТАЙНИК (WEAPON CACHE PICKUP)
# =========================================================================
static func create_weapon_cache_pickup(pos: Vector3) -> Node3D:
	var weapon_specs: Array[Dictionary] = [
		{"id": 1, "title": "РЕВОЛЬВЕР", "glb": "res://models/weapons/Revolver.glb", "scale": Vector3(1.15, 1.15, 1.15)},
		{"id": 2, "title": "ШТУРМОВОЙ КАРАБИН", "glb": "res://models/weapons/AssaultRifle_Heavy.glb", "scale": Vector3(0.95, 0.95, 0.95)},
		{"id": 3, "title": "ПОМПОВЫЙ ДРОБОВИК", "glb": "res://models/weapons/Shotgun_Pump.glb", "scale": Vector3(1.0, 1.0, 1.0)},
		{"id": 4, "title": "СНАЙПЕРСКАЯ ВИНТОВКА", "glb": "res://models/weapons/SniperRifle.glb", "scale": Vector3(0.90, 0.90, 0.90)},
		{"id": 5, "title": "ГРАНАТОМЁТ", "glb": "res://models/weapons/RocketLauncher.glb", "scale": Vector3(0.85, 0.85, 0.85)},
	]
	var spec: Dictionary = weapon_specs.pick_random()
	var prompt: String = "[E] Модифицированный %s (+урон, 100%% прочн., +1 💣)" % str(spec["title"])
	var root := _create_pickup_base("WeaponCachePickup", pos, LootType.WEAPON_CACHE, prompt)
	root.set_meta("weapon_id", int(spec["id"]))
	root.set_meta("weapon_title", str(spec["title"]))

	var case_mesh := BoxMesh.new()
	case_mesh.size = Vector3(0.68, 0.22, 0.34)
	var mi := MeshInstance3D.new()
	mi.mesh = case_mesh
	mi.position = Vector3(0.0, 0.11, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.34, 0.40)
	mat.metallic = 0.82
	mat.roughness = 0.38
	var tex_rivets := PropModels3D._load_tex("plane_rivets.png")
	if tex_rivets:
		mat.albedo_texture = tex_rivets
		mat.uv1_triplanar = true
	mi.material_override = mat
	root.add_child(mi)

	var strip := BoxMesh.new()
	strip.size = Vector3(0.69, 0.05, 0.35)
	var mi_s := MeshInstance3D.new()
	mi_s.mesh = strip
	mi_s.position = Vector3(0.0, 0.14, 0.0)
	var mat_s := StandardMaterial3D.new()
	mat_s.albedo_color = Color(0.25, 0.88, 1.0)
	var tex_circuit := PropModels3D._load_tex("cyber_circuit.png")
	if tex_circuit:
		mat_s.albedo_texture = tex_circuit
		mat_s.uv1_triplanar = true
	mat_s.emission_enabled = true
	mat_s.emission = Color(0.25, 0.88, 1.0) * 0.70
	mi_s.material_override = mat_s
	root.add_child(mi_s)

	# Реальная 3D-модель модифицированного ствола, парящая над кейсом
	var glb_path: String = str(spec["glb"])
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed:
			var gun := packed.instantiate() as Node3D
			if gun:
				gun.name = "FloatingWeaponGLB"
				gun.position = Vector3(0.0, 0.56, 0.0)
				gun.rotation_degrees = Vector3(8.0, 25.0, -6.0)
				gun.scale = spec["scale"]
				root.add_child(gun)

	var light := OmniLight3D.new()
	light.light_color = Color(0.25, 0.90, 1.0)
	light.light_energy = 1.9
	light.omni_range = 3.2
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 0.48, 0.0)
	root.add_child(light)

	return root

# =========================================================================
# 7. ПОЛЕВОЙ ПЛАНШЕТ С ЛОР-АРХИВОМ (LORE DATAPAD PICKUP)
# =========================================================================
static func create_lore_datapad_pickup(pos: Vector3) -> Node3D:
	var entry: Dictionary = LORE_ENTRIES.pick_random()
	var l_title: String = str(entry.get("title", "АРХИВ"))
	var l_text: String = str(entry.get("text", "Запись повреждена."))
	var root := _create_pickup_base("LoreDatapadPickup", pos, LootType.LORE_DATAPAD, "[E] Прочитать запись «%s» (+12 🪙)" % l_title)
	root.set_meta("lore_title", l_title)
	root.set_meta("lore_text", l_text)

	# Защищённый стальной корпус с резиновыми бамперами
	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_color = Color(0.20, 0.22, 0.25)
	mat_body.metallic = 0.78
	mat_body.roughness = 0.46
	var body_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.04, 0.22)
	body_mi.mesh = bm
	body_mi.position = Vector3(0.0, 0.14, 0.0)
	body_mi.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	body_mi.material_override = mat_body
	root.add_child(body_mi)

	# Светящийся CRT-экран (HDR Bloom)
	var mat_scr := StandardMaterial3D.new()
	mat_scr.albedo_color = Color(0.25, 0.95, 0.88)
	mat_scr.emission_enabled = true
	mat_scr.emission = Color(0.22, 0.95, 0.88)
	mat_scr.emission_energy_multiplier = 2.6
	var scr_mi := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.24, 0.015, 0.15)
	scr_mi.mesh = sm
	scr_mi.position = Vector3(0.0, 0.02, 0.0)
	scr_mi.material_override = mat_scr
	body_mi.add_child(scr_mi)

	# Антенна связи
	var ant_mi := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.008
	am.bottom_radius = 0.012
	am.height = 0.14
	ant_mi.mesh = am
	ant_mi.position = Vector3(0.12, 0.06, -0.09)
	ant_mi.material_override = mat_body
	body_mi.add_child(ant_mi)

	var light := OmniLight3D.new()
	light.light_color = Color(0.25, 0.95, 0.90)
	light.light_energy = 1.6
	light.omni_range = 2.8
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.position = Vector3(0.0, 0.34, 0.0)
	root.add_child(light)

	return root

# -------------------------------------------------------------------------
# ОБЩАЯ ЛОГИКА ПРЕДМЕТА (ПАРЯЩАЯ АНИМАЦИЯ, КОЛЛИЗИЯ И ПОДБОР)
# -------------------------------------------------------------------------
static func _create_pickup_base(p_name: String, pos: Vector3, l_type: LootType, prompt: String) -> Node3D:
	var root := Node3D.new()
	root.name = p_name
	root.position = pos
	root.add_to_group("interactive")
	root.add_to_group("pickup_item")
	root.set_meta("prompt_text", prompt)
	root.set_meta("loot_type", int(l_type))

	# Зона автоподбора при наступании
	var area := Area3D.new()
	area.name = "PickupArea"
	area.collision_layer = 0
	area.collision_mask = 2 # Слой игрока
	root.add_child(area)

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.4
	col.shape = sphere
	col.position = Vector3(0.0, 0.35, 0.0)
	area.add_child(col)

	# Скрипт поведения предмета
	var script_text := """
extends Node3D

var loot_type: int = 0
var base_y: float = 0.0
var anim_time: float = 0.0
var is_collected: bool = false
var snd_pickup: AudioStream = null

func _ready() -> void:
	base_y = position.y
	loot_type = int(get_meta("loot_type", 0))
	anim_time = randf() * TAU
	if ResourceLoader.exists("res://assets/audio/item_pickup.wav"):
		snd_pickup = load("res://assets/audio/item_pickup.wav")
	elif ResourceLoader.exists("res://assets/audio/wave_win.wav"):
		snd_pickup = load("res://assets/audio/wave_win.wav")

	var area = get_node_or_null("PickupArea") as Area3D
	if area:
		area.body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if is_collected:
		return
	anim_time += delta * 2.8
	# Плавное парение вверх-вниз и неторопливое вращение
	position.y = base_y + sin(anim_time) * 0.06
	rotate_y(delta * 1.2)

func _on_body_entered(body: Node3D) -> void:
	if is_collected:
		return
	if body.is_in_group("player"):
		collect(body)

func on_interact(player: Node) -> void:
	collect(player)

func collect(player: Node) -> void:
	if is_collected:
		return
	is_collected = true
	remove_from_group("interactive")
	remove_from_group("pickup_item")

	# Звук подбора
	if snd_pickup:
		var ap := AudioStreamPlayer.new()
		ap.stream = snd_pickup
		ap.volume_db = 0.5
		get_tree().root.add_child(ap)
		ap.play()
		ap.finished.connect(ap.queue_free)

	# Применение эффекта предмета
	match loot_type:
		0: # AMMO
			var ammo_summary: String = "+ПАТРОНЫ"
			if player and player.has_method("add_scavenged_ammo"):
				ammo_summary = str(player.add_scavenged_ammo("small"))
			elif player and player.has_method("add_ammo"):
				player.add_ammo(18)
			var got_gren: bool = false
			if randf() < 0.15 and player and player.has_method("add_grenades"):
				player.add_grenades(1)
				got_gren = true
			if player and player.has_method("notify_hud"):
				var msg := "📦 %s · +1 💣 ГРАНАТА" % ammo_summary if got_gren else "📦 НАЙДЕНЫ ПАТРОНЫ: %s" % ammo_summary
				player.notify_hud(msg, Color(1.0, 0.88, 0.25))

		1: # MEDKIT
			if player and player.has_method("heal"):
				player.heal(25)
			if player and player.has_method("notify_hud"):
				player.notify_hud("💊 +25 HP ЗДОРОВЬЕ ЧАСТИЧНО ВОССТАНОВЛЕНО", Color(0.3, 1.0, 0.45))

		2: # DONKEY CARE
			var caravan = get_tree().get_first_node_in_group("caravan")
			if caravan and is_instance_valid(caravan) and not caravan.get("is_destroyed"):
				if caravan.has_method("heal_caravan"):
					caravan.heal_caravan(70)
				else:
					var cur_hp: int = int(caravan.get("health"))
					var max_hp: int = int(caravan.get("MAX_HEALTH"))
					caravan.health = mini(max_hp, cur_hp + 70)
					if caravan.has_signal("health_changed"):
						caravan.health_changed.emit(caravan.health, max_hp)
					if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
						caravan.sync_caravan_state.rpc(caravan.global_position, caravan.health, caravan.is_blocked, caravan.is_destroyed, caravan.walk_phase)
			var ws = get_tree().get_first_node_in_group("wave_spawner")
			if ws and ws.has_method("reduce_threat"):
				ws.reduce_threat(12.0)
			if player and player.has_method("notify_hud"):
				player.notify_hud("🐴 ОСЁЛ НАКОРМЛЕН (+70 HP КАРАВАНА)", Color(1.0, 0.85, 0.35))

		3: # SCRAP_PARTS
			var pts := randi_range(1, 2)
			if player and player.has_method("add_parts"):
				player.add_parts(pts)
			if player and player.has_method("notify_hud"):
				player.notify_hud("⚙️ НАЙДЕНО +%d ЗАПЧ." % pts, Color(1.0, 0.65, 0.25))

		4: # DINARS_CACHE
			var d := randi_range(12, 24)
			if player and player.has_method("add_dinars"):
				player.add_dinars(d)
			if player and player.has_method("notify_hud"):
				player.notify_hud("🪙 НАЙДЕНО +%d ДИНАР" % d, Color(1.0, 0.88, 0.28))

		5: # WEAPON_CACHE
			if player:
				var w_id: int = int(get_meta("weapon_id", 1))
				var w_title: String = str(get_meta("weapon_title", "СТВОЛ"))
				var wm = player.get_node_or_null("WeaponManager")
				var upg_info: Dictionary = {}
				if wm and wm.has_method("upgrade_weapon_by_id"):
					upg_info = wm.upgrade_weapon_by_id(w_id)
				elif wm and wm.has_method("repair_current_weapon"):
					wm.repair_current_weapon(45.0)
				var got_gren_w: bool = false
				if randf() < 0.20 and player.has_method("add_grenades"):
					player.add_grenades(1)
					got_gren_w = true
				if player.has_method("add_parts"):
					player.add_parts(1)
				var was_max: bool = bool(upg_info.get("was_max", false))
				var new_lv: int = int(upg_info.get("upgrade_level", 1))
				if was_max and player.has_method("add_dinars"):
					player.add_dinars(20)
				if player.has_method("notify_hud"):
					var g_txt := " · +1 💣" if got_gren_w else ""
					if was_max:
						player.notify_hud("🔫 %s МАКС. УР.! +20 🪙 · +1 ⚙️ · РЕМОНТ +45%%%s" % [w_title, g_txt], Color(0.35, 0.92, 1.0))
					else:
						player.notify_hud("🔫 МОДИФИКАЦИЯ %s (УР. %d) · +1 ⚙️%s" % [w_title, new_lv, g_txt], Color(0.35, 0.92, 1.0))

		6: # LORE_DATAPAD
			var l_title: String = str(get_meta("lore_title", "АРХИВ"))
			var l_text: String = str(get_meta("lore_text", "Запись повреждена."))
			var dp_count: int = 1
			if player:
				if player.has_method("add_dinars"):
					player.add_dinars(12)
				if player.has_method("register_datapad"):
					dp_count = int(player.register_datapad(l_title))
				var hud_p := player.get_node_or_null("HUD")
				if hud_p and hud_p.has_method("show_datapad_entry"):
					hud_p.show_datapad_entry(l_title, l_text, dp_count, 16)
				elif player.has_method("notify_hud"):
					player.notify_hud("📡 [%s] %s (+12 🪙)" % [l_title, l_text], Color(0.35, 0.95, 0.92))
				var sd := get_tree().get_first_node_in_group("story_director")
				if sd and sd.has_method("on_datapad_collected"):
					sd.on_datapad_collected(dp_count)

	# Спавн золотистых искр подбора (GPUParticles3D)
	var p := GPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 18
	p.lifetime = 0.45
	p.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3.UP
	pmat.spread = 180.0
	pmat.initial_velocity_min = 1.5
	pmat.initial_velocity_max = 3.2
	pmat.gravity = Vector3(0.0, -4.0, 0.0)
	p.process_material = pmat
	var pm := SphereMesh.new()
	pm.radius = 0.024
	pm.height = 0.048
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(1.0, 0.85, 0.3)
	p_mat.emission_enabled = true
	p_mat.emission = Color(1.0, 0.78, 0.22)
	p_mat.emission_energy_multiplier = 2.8
	pm.material = p_mat
	p.draw_pass_1 = pm
	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 0.3, 0.0)
	p.restart()
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(func(): if is_instance_valid(p): p.queue_free())

	# Скрыть подсказку взаимодействия
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("hide_interaction_prompt"):
		hud.hide_interaction_prompt()

	queue_free()
"""
	var c_script := GDScript.new()
	c_script.source_code = script_text
	c_script.reload()
	root.set_script(c_script)

	return root
