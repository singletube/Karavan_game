extends Control

class_name CampDialogueUI

# =========================================================================
# ИНТЕРАКТИВНЫЙ ДИАЛОГОВЫЙ ИНТЕРФЕЙС ЖИТЕЛЕЙ ЛАГЕРЯ (DEAD CENTER UI)
# =========================================================================
# Точно центрированное диалоговое окно в стиле тактического постапокалипсиса:
# 1. Торговец Фарид: боеприпасы, аптечки, провизия для осла
# 2. Оружейник Гассан: укрепление бортов, смазка ходовой, калибровка оружия
# 3. Капитан Башир: тактические задания гарнизона, разведка, награды

signal ui_closed

var current_npc_type: int = 0
var current_npc_name: String = ""
var current_player: Node = null

var bg_overlay: ColorRect
var panel: PanelContainer
var role_badge: Label
var title_label: Label
var wallet_label: Label
var subtitle_label: Label
var content_container: VBoxContainer
var close_btn: Button
var _scout_reported_visit: bool = false
var _emergency_ration_used: bool = false

func _ready() -> void:
	# Растягиваем корневой контрол на весь экран
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_STOP

	_build_ui()
	hide()

func open_for_npc(npc_type: int, npc_name: String, player: Node) -> void:
	current_npc_type = npc_type
	current_npc_name = npc_name
	current_player = player
	_scout_reported_visit = false
	_emergency_ration_used = false

	if panel == null:
		_build_ui()

	# Включаем свободный курсор мыши
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	# Обновляем центрирование окна под актуальный размер вьюпорта
	_recenter_panel()

	title_label.text = npc_name.to_upper()
	_refresh_wallet_label()
	_populate_content(npc_type)
	show()

func _refresh_wallet_label() -> void:
	if not wallet_label:
		return
	var d: int = int(current_player.get("dinars")) if current_player and current_player.get("dinars") != null else 0
	var p: int = int(current_player.get("scrap_parts")) if current_player and current_player.get("scrap_parts") != null else 0
	var g: int = int(current_player.get("grenades")) if current_player and current_player.get("grenades") != null else 0
	var caravan := get_tree().get_first_node_in_group("caravan")
	var c_str: String = "Без груза"
	if caravan and caravan.get("active_contract") is Dictionary:
		var ct: Dictionary = caravan.get("active_contract")
		if not ct.is_empty() and not ct.get("completed", false):
			c_str = "%s (%d кг)" % [str(ct.get("title", "Груз")), int(ct.get("weight_kg", 0))]
		elif ct.get("completed", false):
			c_str = "Порожняком (груз сдан)"
	wallet_label.text = "🪙 %d ДИН  ·  ⚙️ %d ЗАП  ·  💣 %d  |  📦 %s" % [d, p, g, c_str]

func _recenter_panel() -> void:
	if not panel or not is_inside_tree():
		return
	var vp_size := get_viewport_rect().size
	if vp_size.x > 200.0 and vp_size.y > 200.0:
		var panel_w: float = mini(740.0, vp_size.x - 40.0)
		var panel_h: float = mini(540.0, vp_size.y - 40.0)
		panel.custom_minimum_size = Vector2(panel_w, panel_h)
		panel.offset_left = -panel_w * 0.5
		panel.offset_top = -panel_h * 0.5
		panel.offset_right = panel_w * 0.5
		panel.offset_bottom = panel_h * 0.5

func close_ui() -> void:
	hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	ui_closed.emit()

func _populate_content(type: int) -> void:
	for c in content_container.get_children():
		c.queue_free()
	_refresh_wallet_label()

	match type:
		0: # TRADER
			role_badge.text = "[ ТОРГОВЕЦ ПУСТОШЕЙ ]"
			role_badge.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
			subtitle_label.text = "«Возьми грузовой контракт до следующей базы или пополни припасы за динары, курьер!»"
			_add_trader_items()
		1: # MECHANIC
			role_badge.text = "[ МАСТЕР-ОРУЖЕЙНИК ]"
			role_badge.add_theme_color_override("font_color", Color(0.35, 0.85, 1.0))
			subtitle_label.text = "«Запчасти и динары творят чудеса: обошью повозку сталью, подкую осла и отладим стволы!»"
			_add_mechanic_items()
		2: # COMMANDER
			role_badge.text = "[ КОМАНДИР ГАРНИЗОНА ]"
			role_badge.add_theme_color_override("font_color", Color(0.95, 0.40, 0.30))
			subtitle_label.text = "«Старые боевые киборги ржавеют в песках, но рейдовые отряды всё ещё жмут на базы. Держи строй!»"
			_add_commander_quests()
		3: # TRAVELER
			role_badge.text = "[ КОЧЕВНИК ПУСТОШИ ]"
			role_badge.add_theme_color_override("font_color", Color(0.95, 0.65, 0.32))
			subtitle_label.text = "«Эй, курьер! Нечасто увидишь живого человека с целой повозкой. Перебросишь посылку впереди по тракту?»"
			_add_traveler_items()

func _try_spend(dinars_cost: int, parts_cost: int = 0) -> bool:
	if not current_player:
		return false
	var cur_d: int = int(current_player.get("dinars")) if current_player.get("dinars") != null else 0
	var cur_p: int = int(current_player.get("scrap_parts")) if current_player.get("scrap_parts") != null else 0
	if cur_d < dinars_cost:
		if current_player.has_method("notify_hud"):
			current_player.notify_hud("Недостаточно динар! Нужно %d 🪙" % dinars_cost, Color(1.0, 0.35, 0.25))
		return false
	if cur_p < parts_cost:
		if current_player.has_method("notify_hud"):
			current_player.notify_hud("Недостаточно запчастей! Нужно %d ⚙️" % parts_cost, Color(1.0, 0.35, 0.25))
		return false
	if dinars_cost > 0 and current_player.has_method("spend_dinars"):
		current_player.spend_dinars(dinars_cost)
	if parts_cost > 0 and current_player.has_method("spend_parts"):
		current_player.spend_parts(parts_cost)
	return true

func _add_trader_items() -> void:
	var caravan := get_tree().get_first_node_in_group("caravan")
	var next_z: float = float(caravan.get_next_camp_z()) if caravan and caravan.has_method("get_next_camp_z") else -720.0
	var dest_name: String = str(caravan.get_base_name_for_z(next_z)) if caravan and caravan.has_method("get_base_name_for_z") else "Следующая база"

	_create_action_card(
		"📦 КОНТРАКТ (Лёгкий · 120 кг · Скорость x1.18)",
		"Груз: «Медикаменты и микрочипы» → %s.\nНаграда по прибытии: +110 динар, +3 запчасти." % dest_name,
		"ВЗЯТЬ ЛЁГКИЙ ГРУЗ",
		Color(0.35, 0.90, 1.0),
		func():
			if caravan and caravan.has_method("accept_contract"):
				caravan.accept_contract({
					"title": "Медикаменты и чипы",
					"destination_name": dest_name,
					"target_z": next_z,
					"weight_tier": "light",
					"weight_kg": 120,
					"speed_mult": 1.18,
					"reward_dinars": 110,
					"reward_parts": 3
				})
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("📦 ПОГРУЖЕН ЛЁГКИЙ ГРУЗ → %s" % dest_name, Color(0.35, 0.90, 1.0))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"📦 КОНТРАКТ (Средний · 280 кг · Скорость x1.00)",
		"Груз: «Вода, провизия и гильзы» → %s.\nНаграда по прибытии: +170 динар, +5 запчастей." % dest_name,
		"ВЗЯТЬ СРЕДНИЙ ГРУЗ",
		Color(1.0, 0.85, 0.35),
		func():
			if caravan and caravan.has_method("accept_contract"):
				caravan.accept_contract({
					"title": "Вода и провизия",
					"destination_name": dest_name,
					"target_z": next_z,
					"weight_tier": "medium",
					"weight_kg": 280,
					"speed_mult": 1.00,
					"reward_dinars": 170,
					"reward_parts": 5
				})
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("📦 ПОГРУЖЕН СТАНДАРТНЫЙ ГРУЗ → %s" % dest_name, Color(1.0, 0.85, 0.35))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"📦 КОНТРАКТ (Тяжёлый · 520 кг · Скорость x0.72)",
		"Груз: «Бронеплиты и энергоячейки» → %s.\nКараван идёт медленнее, но награда: +290 динар, +8 запчастей!" % dest_name,
		"ВЗЯТЬ ТЯЖЁЛЫЙ ГРУЗ",
		Color(1.0, 0.45, 0.25),
		func():
			if caravan and caravan.has_method("accept_contract"):
				caravan.accept_contract({
					"title": "Броня и энергоблоки",
					"destination_name": dest_name,
					"target_z": next_z,
					"weight_tier": "heavy",
					"weight_kg": 520,
					"speed_mult": 0.72,
					"reward_dinars": 290,
					"reward_parts": 8
				})
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("📦 ПОГРУЖЕН ТЯЖЁЛЫЙ ГРУЗ → %s" % dest_name, Color(1.0, 0.55, 0.25))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"🔫 Ящик армейских патронов — 35 ДИН.",
		"Полное пополнение боекомплекта для всех видов оружия.",
		"КУПИТЬ (35 🪙)",
		Color(0.25, 0.85, 0.45),
		func():
			if not _try_spend(35):
				return
			if current_player:
				var wm = current_player.get_node_or_null("WeaponManager")
				if wm and wm.get("ammo_manager"):
					var am = wm.ammo_manager
					if am.get("ammo_dict") and am.get("max_nb_per_ammo_dict"):
						for a_type in am.max_nb_per_ammo_dict:
							am.ammo_dict[a_type] = am.max_nb_per_ammo_dict[a_type]
				if current_player.has_method("notify_hud"):
					current_player.notify_hud("БОЕПРИПАСЫ ПОЛНОСТЬЮ ПОПОЛНЕНЫ!", Color(0.3, 1.0, 0.45))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"🩹 Полевой стимулятор (100 HP) — 25 ДИН.",
		"Мгновенно восстанавливает здоровье стрелка до максимума (100 HP).",
		"КУПИТЬ (25 🪙)",
		Color(0.9, 0.35, 0.35),
		func():
			if not _try_spend(25):
				return
			if current_player:
				current_player.health = 100
				if current_player.has_signal("health_changed"):
					current_player.health_changed.emit(100)
				if current_player.has_method("notify_hud"):
					current_player.notify_hud("ЗДОРОВЬЕ ВОССТАНОВЛЕНО ДО 100 HP!", Color(0.3, 1.0, 0.45))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"💣 Связка осколочных гранат (+2) — 30 ДИН.",
		"Мощный взрыв по площади (8.5м) против толпы киборгов. Бросок на [G].",
		"КУПИТЬ (30 🪙)",
		Color(1.0, 0.42, 0.25),
		func():
			if not _try_spend(30):
				return
			if current_player and current_player.has_method("add_grenades"):
				current_player.add_grenades(2)
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("💣 КУПЛЕНО +2 ГРАНАТЫ! БРОСОК НА [G]", Color(1.0, 0.55, 0.25))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"⚙️ Набор запчастей (+3 ЗАП.) — 40 ДИН.",
		"Комплект для полевого ремонта оружия [T] и повозки [H].",
		"КУПИТЬ (40 🪙)",
		Color(1.0, 0.65, 0.25),
		func():
			if not _try_spend(40):
				return
			if current_player and current_player.has_method("add_parts"):
				current_player.add_parts(3)
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("⚙️ КУПЛЕНО +3 ЗАПЧАСТИ!", Color(1.0, 0.72, 0.28))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"🌾 Вода и финики для осла (+200 HP) — 30 ДИН.",
		"Снимает усталость вьючного животного и восстанавливает +200 HP каравана.",
		"КУПИТЬ (30 🪙)",
		Color(1.0, 0.85, 0.35),
		func():
			if not _try_spend(30):
				return
			if caravan and is_instance_valid(caravan):
				if caravan.has_method("heal_caravan"):
					caravan.heal_caravan(200)
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("ОСЁЛ НАКОРМЛЕН! +200 HP КАРАВАНА", Color(1.0, 0.85, 0.35))
			_populate_content(current_npc_type)
	)

func _add_mechanic_items() -> void:
	var caravan := get_tree().get_first_node_in_group("caravan")
	var a_lv: int = int(caravan.get("armor_level")) if caravan and caravan.get("armor_level") != null else 0
	var w_lv: int = int(caravan.get("wheels_level")) if caravan and caravan.get("wheels_level") != null else 0

	if a_lv < 3:
		var a_din: int = 60 + a_lv * 50
		var a_pts: int = 2 + a_lv
		_create_action_card(
			"🛡️ Бронелисты на повозку (Ур. %d → %d/3)" % [a_lv, a_lv + 1],
			"Устанавливает стальную броню на борта: +250 Max HP каравана и -15% входящего урона.",
			"УЛУЧШИТЬ (%d 🪙 + %d ⚙️)" % [a_din, a_pts],
			Color(0.3, 0.8, 1.0),
			func():
				if not _try_spend(a_din, a_pts):
					return
				if caravan and caravan.has_method("upgrade_armor"):
					caravan.upgrade_armor()
				if current_player and current_player.has_method("notify_hud"):
					current_player.notify_hud("🛡️ БРОНЯ ПОВОЗКИ ПОВЫШЕНА (УР. %d)!" % (a_lv + 1), Color(0.2, 0.9, 1.0))
				_populate_content(current_npc_type)
		)
	else:
		_create_action_card(
			"🛡️ Броня повозки (МАКС. УР. 3/3)",
			"Установлена максимальная круговая броня (-45% урона, +750 Max HP).",
			"МАКСИМУМ",
			Color(0.45, 0.85, 0.55),
			func(): pass
		)

	if w_lv < 3:
		var w_din: int = 55 + w_lv * 45
		var w_pts: int = 2 + w_lv
		_create_action_card(
			"⚙️ Усиленная ходовая и подковы (Ур. %d → %d/3)" % [w_lv, w_lv + 1],
			"Увеличивает скорость хода каравана (+12%) и уменьшает штраф от тяжёлого груза.",
			"УЛУЧШИТЬ (%d 🪙 + %d ⚙️)" % [w_din, w_pts],
			Color(1.0, 0.75, 0.25),
			func():
				if not _try_spend(w_din, w_pts):
					return
				if caravan and caravan.has_method("upgrade_wheels"):
					caravan.upgrade_wheels()
				if current_player and current_player.has_method("notify_hud"):
					current_player.notify_hud("⚙️ ХОДОВАЯ УСИЛЕНА (УР. %d)!" % (w_lv + 1), Color(1.0, 0.88, 0.35))
				_populate_content(current_npc_type)
		)
	else:
		_create_action_card(
			"⚙️ Ходовая каравана (МАКС. УР. 3/3)",
			"Оси и подковы доведены до совершенства.",
			"МАКСИМУМ",
			Color(0.45, 0.85, 0.55),
			func(): pass
		)

	var wm = current_player.get_node_or_null("WeaponManager") if current_player else null
	var cur_res: WeaponResource = wm.current_weapon.resources if wm and wm.get("current_weapon") else null
	var upg_lv: int = int(cur_res.upgrade_level) if cur_res else 0
	var w_name: String = cur_res.weapon_name if cur_res else "Оружие"
	if cur_res and upg_lv < 3:
		var g_din: int = 50 + upg_lv * 45
		var g_pts: int = 2 + upg_lv
		_create_action_card(
			"🔧 Калибровка %s (Ур. %d → %d/3)" % [w_name, upg_lv, upg_lv + 1],
			"+20% к урону ствола, -15% износа при выстреле и полный ремонт до 100%.",
			"УЛУЧШИТЬ (%d 🪙 + %d ⚙️)" % [g_din, g_pts],
			Color(0.95, 0.60, 0.20),
			func():
				if not _try_spend(g_din, g_pts):
					return
				cur_res.upgrade_level += 1
				cur_res.repair(cur_res.max_durability)
				if wm and wm.get("hud") and wm.hud.has_method("display_weapon_properties"):
					wm.hud.display_weapon_properties()
				if current_player and current_player.has_method("notify_hud"):
					current_player.notify_hud("🔫 %s ОТКАЛИБРОВАН (УР. %d)!" % [w_name.to_upper(), cur_res.upgrade_level], Color(1.0, 0.72, 0.25))
				_populate_content(current_npc_type)
		)

	_create_action_card(
		"🪚 Полное ТО всего арсенала (100%) — 20 ДИН.",
		"Чистка затворов, смазка и восстановление прочности всех стволов до 100%.",
		"ПОЧИНИТЬ ВСЁ (20 🪙)",
		Color(0.55, 0.90, 0.65),
		func():
			if not _try_spend(20):
				return
			if wm and wm.has_method("repair_all_weapons"):
				wm.repair_all_weapons()
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("🔧 ВЕСЬ АРСЕНАЛ ВОССТАНОВЛЕН ДО 100%!", Color(0.45, 0.95, 0.55))
			_populate_content(current_npc_type)
	)

func _add_commander_quests() -> void:
	_create_action_card(
		"🚩 Сигнальный залп поддержки — 45 ДИН.",
		"Гарнизон сбрасывает уровень угрозы роя до 0% и передаёт +40% боезапаса.",
		"ЗАПРОСИТЬ (45 🪙)",
		Color(0.95, 0.45, 0.35),
		func():
			if not _try_spend(45):
				return
			var ws := get_tree().get_first_node_in_group("wave_spawner")
			if ws and ws.has_method("reduce_threat"):
				ws.reduce_threat(100.0)
			if current_player and current_player.has_method("add_ammo"):
				current_player.add_ammo(40)
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("🚩 УГРОЗА СБРОШЕНА, БОЕЗАПАС ПОПОЛНЕН!", Color(0.9, 0.9, 1.0))
			_populate_content(current_npc_type)
	)

	if not _emergency_ration_used:
		_create_action_card(
			"🎒 Аварийный паёк гарнизона (Бесплатно)",
			"Помощь курьеру в тяжёлом положении: +2 запчасти и +30% патронов (если меньше 25 динар).",
			"ПОЛУЧИТЬ ПАЁК",
			Color(0.40, 0.90, 0.60),
			func():
				var cur_d: int = int(current_player.get("dinars")) if current_player and current_player.get("dinars") != null else 0
				if cur_d >= 25:
					if current_player and current_player.has_method("notify_hud"):
						current_player.notify_hud("Паёк положен только при нехватке средств (< 25 дин.)", Color(1.0, 0.78, 0.35))
					return
				_emergency_ration_used = true
				if current_player:
					if current_player.has_method("add_parts"):
						current_player.add_parts(2)
					if current_player.has_method("add_ammo"):
						current_player.add_ammo(30)
					if current_player.has_method("notify_hud"):
						current_player.notify_hud("🎒 ПОЛУЧЕН АВАРИЙНЫЙ ПАЁК: +2 ЗАПЧ. И ПАТРОНЫ!", Color(0.40, 0.95, 0.60))
				_populate_content(current_npc_type)
		)

	if not _scout_reported_visit:
		_create_action_card(
			"🗺️ Доклад разведки с тракта",
			"Передать Баширу данные о спящих киборгах на дороге и получить премию +20 динар.",
			"ПЕРЕДАТЬ СВОДКУ (+20 🪙)",
			Color(0.95, 0.75, 0.30),
			func():
				_scout_reported_visit = true
				if current_player:
					if current_player.has_method("add_dinars"):
						current_player.add_dinars(20)
					if current_player.has_method("notify_hud"):
						current_player.notify_hud("🗺️ ДАННЫЕ ПРИНЯТЫ! +20 ДИНАР", Color(1.0, 0.85, 0.35))
				_populate_content(current_npc_type)
		)

func _add_traveler_items() -> void:
	var caravan := get_tree().get_first_node_in_group("caravan")
	var cur_z: float = (caravan as Node3D).global_position.z if caravan and is_instance_valid(caravan) else 0.0
	var short_target_z: float = cur_z - 360.0
	var next_base_z: float = float(caravan.get_next_camp_z()) if caravan and caravan.has_method("get_next_camp_z") else -720.0
	var next_base_name: String = str(caravan.get_base_name_for_z(next_base_z)) if caravan and caravan.has_method("get_base_name_for_z") else "Следующая база"

	_create_action_card(
		"✉️ Попутная срочная посылка (Лёгкая · 110 кг · x1.18)",
		"Сбросить контейнер кочевников через 360 м по курсу тракта.\nНаграда: +85 динар, +2 запчасти.",
		"ВЗЯТЬ ПОСЫЛКУ",
		Color(0.35, 0.90, 1.0),
		func():
			if caravan and caravan.has_method("accept_contract"):
				caravan.accept_contract({
					"title": "Посылка кочевников",
					"destination_name": "Точка сброса (360 м)",
					"target_z": short_target_z,
					"weight_tier": "light",
					"weight_kg": 110,
					"speed_mult": 1.18,
					"reward_dinars": 85,
					"reward_parts": 2
				})
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("✉️ ВЗЯТА ПОПУТНАЯ ПОСЫЛКА (+скорость x1.18)", Color(0.35, 0.90, 1.0))
			close_ui()
	)

	_create_action_card(
		"📦 Тяжёлый ящик утиля → %s (480 кг · x0.74)" % next_base_name,
		"Путники не дотащат этот груз сами. Довезите до базы за +260 динар и +7 запчастей.",
		"ВЗЯТЬ ЯЩИК",
		Color(1.0, 0.55, 0.25),
		func():
			if caravan and caravan.has_method("accept_contract"):
				caravan.accept_contract({
					"title": "Тяжёлый утиль путников",
					"destination_name": next_base_name,
					"target_z": next_base_z,
					"weight_tier": "heavy",
					"weight_kg": 480,
					"speed_mult": 0.74,
					"reward_dinars": 260,
					"reward_parts": 7
				})
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("📦 ПОГРУЖЕН ТЯЖЁЛЫЙ УТИЛЬ → %s" % next_base_name, Color(1.0, 0.55, 0.25))
			close_ui()
	)

	_create_action_card(
		"⚙️ Полевой обмен: 3 запчасти — 35 ДИН.",
		"Снято с отключившихся киборгов на окраине каньона.",
		"ОБМЕНЯТЬ (35 🪙)",
		Color(1.0, 0.75, 0.30),
		func():
			if not _try_spend(35):
				return
			if current_player and current_player.has_method("add_parts"):
				current_player.add_parts(3)
			if current_player and current_player.has_method("notify_hud"):
				current_player.notify_hud("⚙️ ПОЛУЧЕНО +3 ЗАПЧАСТИ!", Color(1.0, 0.78, 0.30))
			_populate_content(current_npc_type)
	)

	_create_action_card(
		"💬 Расспросить о пустоши и войне",
		"Узнать последние слухи тракта о спящих киборгах и базах выживших.",
		"ПОГОВОРИТЬ",
		Color(0.80, 0.85, 0.95),
		func():
			var lore := [
				"«После падения последних мегаполисов киборги начали ржаветь без обслуживания. Многие просто засыпают в руинах, пока кто-то не потревожит их выстрелом».",
				"«Курьеры-ковбои — единственная нить между базами. Береги ствол от песка: заклинит в бою — придётся отбиваться ногами или бензопилой».",
				"«Если повозка идёт тяжело — сбрасывай скорость только ради жирного контракта, иначе стая догонит раньше, чем увидишь ворота лагеря»."
			]
			subtitle_label.text = lore[randi() % lore.size()]
	)

func _create_action_card(item_title: String, item_desc: String, btn_text: String, accent_col: Color, action: Callable) -> void:
	var card := PanelContainer.new()
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.06, 0.05, 0.045, 0.92)
	c_style.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.35)
	c_style.set_border_width_all(1)
	c_style.set_corner_radius_all(8)
	c_style.content_margin_left = 16
	c_style.content_margin_right = 16
	c_style.content_margin_top = 12
	c_style.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", c_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	card.add_child(hbox)

	var vbox_text := VBoxContainer.new()
	vbox_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_text.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox_text)

	var lbl_name := Label.new()
	lbl_name.text = item_title
	lbl_name.add_theme_font_size_override("font_size", 15)
	lbl_name.add_theme_color_override("font_color", Color(1.0, 0.94, 0.85))
	vbox_text.add_child(lbl_name)

	var lbl_desc := Label.new()
	lbl_desc.text = item_desc
	lbl_desc.add_theme_font_size_override("font_size", 12)
	lbl_desc.add_theme_color_override("font_color", Color(0.72, 0.70, 0.65))
	lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox_text.add_child(lbl_desc)

	var btn := Button.new()
	btn.text = btn_text
	btn.custom_minimum_size = Vector2(190, 44)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.16, 0.13, 0.09, 0.95)
	btn_normal.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.75)
	btn_normal.set_border_width_all(1)
	btn_normal.set_corner_radius_all(6)

	var btn_hover := StyleBoxFlat.new()
	btn_hover.bg_color = Color(0.24, 0.19, 0.12, 1.0)
	btn_hover.border_color = accent_col
	btn_hover.set_border_width_all(2)
	btn_hover.set_corner_radius_all(6)

	btn.add_theme_stylebox_override("normal", btn_normal)
	btn.add_theme_stylebox_override("hover", btn_hover)
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.90))
	btn.add_theme_font_size_override("font_size", 12)
	btn.pressed.connect(action)
	hbox.add_child(btn)

	content_container.add_child(card)

func _build_ui() -> void:
	# 1. Затемняющий фон-оверлей на весь экран
	bg_overlay = ColorRect.new()
	bg_overlay.name = "BackgroundOverlay"
	bg_overlay.anchor_left = 0.0
	bg_overlay.anchor_top = 0.0
	bg_overlay.anchor_right = 1.0
	bg_overlay.anchor_bottom = 1.0
	bg_overlay.offset_left = 0.0
	bg_overlay.offset_top = 0.0
	bg_overlay.offset_right = 0.0
	bg_overlay.offset_bottom = 0.0
	bg_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bg_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	bg_overlay.color = Color(0.02, 0.02, 0.02, 0.78)
	bg_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg_overlay)

	# 2. Главное центрированное окно
	panel = PanelContainer.new()
	panel.name = "CenterDialoguePanel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -370.0
	panel.offset_top = -270.0
	panel.offset_right = 370.0
	panel.offset_bottom = 270.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(740, 540)

	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.04, 0.035, 0.03, 0.96)
	p_style.border_color = Color(0.85, 0.70, 0.35, 0.75)
	p_style.set_border_width_all(2)
	p_style.set_corner_radius_all(12)
	p_style.content_margin_left = 24
	p_style.content_margin_right = 24
	p_style.content_margin_top = 20
	p_style.content_margin_bottom = 20
	p_style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	p_style.shadow_size = 16
	panel.add_theme_stylebox_override("panel", p_style)
	add_child(panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	panel.add_child(main_vbox)

	# Шапка: Бэйдж роли + Имя + Кнопка закрытия
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	main_vbox.add_child(top_bar)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 2)
	top_bar.add_child(title_vbox)

	role_badge = Label.new()
	role_badge.text = "[ АВАНПОСТ ВЫЖИВШИХ ]"
	role_badge.add_theme_font_size_override("font_size", 11)
	role_badge.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	title_vbox.add_child(role_badge)

	title_label = Label.new()
	title_label.text = "ТОРГОВЕЦ ФАРИД"
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.88))
	title_vbox.add_child(title_label)

	wallet_label = Label.new()
	wallet_label.text = "🪙 40 ДИН  ·  ⚙️ 4 ЗАП  |  📦 Без груза"
	wallet_label.add_theme_font_size_override("font_size", 12)
	wallet_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.50))
	title_vbox.add_child(wallet_label)

	close_btn = Button.new()
	close_btn.text = " ✕ ЗАКРЫТЬ [ESC] "
	close_btn.custom_minimum_size = Vector2(130, 36)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color(0.18, 0.06, 0.06, 0.9)
	close_style.border_color = Color(0.85, 0.3, 0.3, 0.8)
	close_style.set_border_width_all(1)
	close_style.set_corner_radius_all(6)
	close_btn.add_theme_stylebox_override("normal", close_style)
	close_btn.add_theme_color_override("font_color", Color(1.0, 0.8, 0.8))
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.pressed.connect(close_ui)
	top_bar.add_child(close_btn)

	# Реплика жителя лагеря
	subtitle_label = Label.new()
	subtitle_label.text = "«Добро пожаловать в аванпост!»"
	subtitle_label.add_theme_font_size_override("font_size", 13)
	subtitle_label.add_theme_color_override("font_color", Color(0.85, 0.80, 0.72))
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_vbox.add_child(subtitle_label)

	var sep := HSeparator.new()
	var sep_style := StyleBoxLine.new()
	sep_style.color = Color(0.85, 0.70, 0.35, 0.3)
	sep_style.thickness = 1
	sep.add_theme_stylebox_override("separator", sep_style)
	main_vbox.add_child(sep)

	# Скроллируемый список доступных услуг / товаров
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	content_container = VBoxContainer.new()
	content_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_container.add_theme_constant_override("separation", 10)
	scroll.add_child(content_container)

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_ui()
		get_viewport().set_input_as_handled()
