extends CanvasLayer

class_name HUD

const CampDialogueUIClass = preload("res://scripts/camp_dialogue_ui.gd")

#player character reference variable
@onready var play_char: PlayerCharacter = $".."
@onready var weapon_manager: Node3D = %WeaponManager

#play char label references variables
@onready var current_state_label_text: Label = %CurrentStateLabelText
@onready var desired_move_speed_label_text: Label = %DesiredMoveSpeedLabelText
@onready var velocity_label_text: Label = %VelocityLabelText
@onready var velocity_vector_label_text : Label = %VelocityVectorLabelText
@onready var is_on_floor_label_text: Label = %IsOnFloorLabelText
@onready var ceiling_check_label_text: Label = %CeilingCheckLabelText
@onready var jump_buffer_label_text: Label = %JumpBufferLabelText
@onready var coyote_time_label_text: Label = %CoyoteTimeLabelText
@onready var nb_jumps_in_air_allowed_label_text: Label = %NbJumpsInAirAllowedLabelText
@onready var jump_cooldown_label_text: Label = %JumpCooldownLabelText
@onready var frames_per_second_label_text: Label = %FramesPerSecondLabelText
@onready var camera_rotation_label_text: Label = %CameraRotationLabelText
@onready var current_fov_label_text: Label = %CurrentFOVLabelText
@onready var camera_bob_vertical_offset_label_text: Label = %CameraBobVerticalOffsetLabelText
@onready var speed_lines_container: ColorRect = %SpeedLinesContainer

#weapon label references variables
@onready var weapon_stack_label_text: Label = %WeaponStackLabelText
@onready var weapon_name_label_text: Label = %WeaponNameLabelText
@onready var nb_ammo_in_mag_label_text: Label = %NbAmmoInMagLabelText
@onready var nb_ammo_total_label_text: Label = %NbAmmoTotalLabelText
@onready var weapon_properties: Control = $WeaponProperties

var health_panel: PanelContainer
var health_label: Label
var health_bar: ProgressBar
var health_seg_bar: Control = null
var _current_health_val: int = 100
var death_overlay: ColorRect
var wave_panel: PanelContainer = null
var wave_label: Label = null
var wave_sub_label: Label = null
var caravan_panel: PanelContainer
var caravan_label: Label
var caravan_bar: ProgressBar
var time_panel: PanelContainer
var time_label: Label
var flashlight_label: Label
var interact_box: PanelContainer
var interact_label: Label
var interact_bar: ProgressBar
var toast_label: Label
var camp_dialogue_ui: Control = null
var _is_caravan_blocked: bool = false

# --- Combat Feedback (Хэдшот и хитмаркер) ---
var headshot_container: Control = null
var headshot_icon: TextureRect = null
var headshot_label: Label = null
var hitmarker_ctrl: Control = null
var hitmarker_color: Color = Color.WHITE
var headshot_audio: AudioStreamPlayer = null

# --- Pause Menu (Пауза на ESC / F1) ---
var pause_overlay: Control = null
var pause_status_label: Label = null

# --- Out of Ammo Meme ---
var no_ammo_meme_panel: PanelContainer = null
var no_ammo_meme_texture: TextureRect = null
var _last_weapon_had_ammo: bool = true
var _meme_tween: Tween = null

# --- Предупреждение о сканировании дроном-черепом ---
var drone_scan_panel: PanelContainer = null
var drone_scan_label: Label = null
var _drone_scan_tween: Tween = null

var compass_panel: PanelContainer
var compass_tape: Control
var compass_caravan_label: Label
var caravan_ref: Node3D = null
var compass_pulse_timer: float = 0.0
var _caravan_last_health: int = -1
var _caravan_hurt_timer: float = 0.0

# --- Атмосферная виньетка (песчаная буря / критическое здоровье) ---
var atmosphere_vignette: TextureRect = null
var _world_setup_ref: Node = null
var _vignette_pulse: float = 0.0

# --- Снайперский оптический прицел ПСО-1 ---
var sniper_scope_ctrl: Control = null

# --- Новый безрамочный постапокалиптический HUD оружия и патронов ---
var postapoc_ammo_hud: VBoxContainer = null
var ammo_weapon_name_lbl: Label = null
var ammo_mag_lbl: Label = null
var ammo_slash_lbl: Label = null
var ammo_res_lbl: Label = null
var ammo_pips_ctrl: Control = null
var _pip_mag: int = 0
var _pip_max: int = 30
var _pip_is_chainsaw: bool = false
var _pip_low: bool = false

# --- Прочность оружия и ресурсы курьера ---
var weapon_durability_label: Label = null
var weapon_durability_bar: ProgressBar = null
var courier_res_panel: PanelContainer = null
var courier_res_label: Label = null
var contract_label: Label = null

# --- Динамический прицел, индикатор направления урона и серия хэдшотов ---
var dynamic_crosshair: Control = null
var _crosshair_gap: float = 6.0
var _crosshair_bloom: float = 0.0
var damage_dir_ctrl: Control = null
var _damage_indicators: Array[Dictionary] = []
var _headshot_streak: int = 0
var _headshot_streak_timer: float = 0.0

# --- Этап 5: Радиохроника, полоса здоровья босса и экран итогов рейса ---
var radio_panel: PanelContainer = null
var radio_callsign_label: Label = null
var radio_body_label: Label = null
var _radio_tween: Tween = null
var boss_bar_panel: PanelContainer = null
var boss_name_label: Label = null
var boss_hp_bar: ProgressBar = null
var boss_hp_text: Label = null
var route_summary_overlay: ColorRect = null

# --- Кинематографические катсцены (letterbox + субтитры) ---
var cutscene_layer: Control = null
var cutscene_top_bar: ColorRect = null
var cutscene_bottom_bar: ColorRect = null
var cutscene_title_lbl: Label = null
var cutscene_sub_lbl: Label = null
var cutscene_skip_lbl: Label = null
var cutscene_fade_rect: ColorRect = null
var cutscene_speaker_lbl: Label = null
var cutscene_progress_bar: ColorRect = null
var cutscene_shot_lbl: Label = null
var _cutscene_fade_tween: Tween = null
var _cutscene_hidden_controls: Array[Control] = []
var story_obj_panel: PanelContainer = null
var story_act_label: Label = null
var story_obj_label: Label = null
var chapter_banner_panel: PanelContainer = null
var chapter_title_lbl: Label = null
var chapter_sub_lbl: Label = null
var _chapter_tween: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	weapon_manager.weapon_stack_updated.connect(Callable(self, "update_weapon_stack_display"))
	$PlayerCharacterProperties.hide()
	$FPSProperties.hide()
	var crosshair := get_node_or_null("Crosshair") as Control
	if crosshair:
		crosshair.hide()
	_style_weapon_properties()
	_build_game_hud()
	if play_char.has_signal("health_changed"):
		play_char.connect("health_changed", _on_health_changed)
	if play_char.has_signal("player_died"):
		play_char.connect("player_died", _on_player_died)
	if play_char.has_signal("flashlight_toggled"):
		play_char.connect("flashlight_toggled", _on_flashlight_toggled)
	if play_char.has_signal("resources_changed"):
		play_char.connect("resources_changed", _on_resources_changed)
	_on_health_changed(int(play_char.get("health")))
	if play_char.get("dinars") != null and play_char.get("scrap_parts") != null:
		_on_resources_changed(int(play_char.get("dinars")), int(play_char.get("scrap_parts")))
	update_weapon_stack_display()
	_connect_wave_spawner()
	_connect_caravan()
	_connect_world_setup()

func _make_frameless_style() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()

func _make_visor_strip_style(accent_col: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.03, 0.035, 0.04, 0.58)
	s.border_color = accent_col
	s.border_width_left = 0
	s.border_width_right = 0
	s.border_width_top = 0
	s.border_width_bottom = 2
	s.set_corner_radius_all(0)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 5.0
	s.content_margin_bottom = 6.0
	return s

func _apply_text_shadow(lbl: Label, offset: int = 1, alpha: float = 0.88) -> void:
	if not lbl:
		return
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, alpha))
	lbl.add_theme_constant_override("shadow_offset_x", offset)
	lbl.add_theme_constant_override("shadow_offset_y", offset)

func _style_weapon_properties() -> void:
	# Полностью скрываем старую сцену WeaponProperties, у которой label_settings ломал верстку
	if weapon_properties:
		weapon_properties.hide()
	if weapon_stack_label_text:
		weapon_stack_label_text.hide()
	
func _process(delta : float) -> void:
	if get_tree().paused:
		return
	display_current_FPS()
	display_play_char_properties()
	display_weapon_properties()
	_update_time_display()
	_update_compass(delta)
	_update_atmosphere_vignette(delta)
	_update_contract_display()
	_update_dynamic_crosshair(delta)
	_update_damage_indicators(delta)
	if _headshot_streak_timer > 0.0:
		_headshot_streak_timer -= delta
		if _headshot_streak_timer <= 0.0:
			_headshot_streak = 0
	
func display_play_char_properties() -> void:
	#player character properties
	current_state_label_text.set_text(str(play_char.state_machine.curr_state_name))
	desired_move_speed_label_text.set_text(str(round_to_3_decimals(play_char.desired_move_speed)))
	velocity_label_text.set_text(str(round_to_3_decimals(play_char.velocity.length())))
	velocity_vector_label_text.set_text(str("[ ", round_to_3_decimals(play_char.velocity.x)," ", round_to_3_decimals(play_char.velocity.y)," ", round_to_3_decimals(play_char.velocity.z), " ]"))
	is_on_floor_label_text.set_text(str(play_char.is_on_floor()))
	ceiling_check_label_text.set_text(str(play_char.ceiling_check.is_colliding()))
	jump_buffer_label_text.set_text(str(play_char.jump_buff_on))
	coyote_time_label_text.set_text(str(round_to_3_decimals(play_char.coyote_jump_cooldown)))
	nb_jumps_in_air_allowed_label_text.set_text(str(play_char.nb_jumps_in_air_allowed))
	jump_cooldown_label_text.set_text(str(round_to_3_decimals(play_char.jump_cooldown)))
	
	#camera properties
	camera_rotation_label_text.set_text(str("[ ", round_to_3_decimals(play_char.cam.rotation.x)," ", round_to_3_decimals(play_char.cam.rotation.y)," ", round_to_3_decimals(play_char.cam.rotation.z), " ]"))
	current_fov_label_text.set_text(str(play_char.cam.fov))
	camera_bob_vertical_offset_label_text.set_text(str(round_to_3_decimals(play_char.cam.v_offset)))
	
func update_weapon_stack_display() -> void:
	weapon_stack_label_text.text = "[1-6] Оружие · [V] Пинок"
	
func display_weapon_properties() -> void:
	if not weapon_manager or not weapon_manager.current_weapon:
		return
	var resource: WeaponResource = weapon_manager.current_weapon.resources
	if not resource:
		return
	_update_durability_display(resource)

	var stars: String = ""
	if resource.upgrade_level > 0:
		stars = " " + "★".repeat(resource.upgrade_level)

	if resource.weapon_name == "Chainsaw" or resource.weapon_name == "Machete":
		_pip_is_chainsaw = true
		_pip_mag = 1
		_pip_max = 1
		_pip_low = false
		if ammo_weapon_name_lbl:
			ammo_weapon_name_lbl.text = ("МАЧЕТЕ КУРЬЕРА · [ТИХОЕ]" if resource.weapon_name == "Machete" else "ПОТРОШИТЕЛЬ") + stars
		if ammo_mag_lbl:
			ammo_mag_lbl.text = "∞"
			ammo_mag_lbl.add_theme_font_size_override("font_size", 44)
			ammo_mag_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.65, 1.0) if resource.weapon_name == "Machete" else Color(0.98, 0.78, 0.28, 1.0))
		if ammo_slash_lbl:
			ammo_slash_lbl.hide()
		if ammo_res_lbl:
			ammo_res_lbl.text = "БЛИЖНИЙ БОЙ" if resource.weapon_name == "Machete" else "ТОПЛИВО"
			ammo_res_lbl.show()
		if ammo_pips_ctrl:
			ammo_pips_ctrl.queue_redraw()
		return

	_pip_is_chainsaw = false
	var ammo_per_shot := maxi(1, resource.nb_proj_shots_at_same_time)
	var magazine := floori(float(resource.total_ammo_in_mag) / ammo_per_shot)
	var reserve := floori(float(weapon_manager.ammo_manager.ammo_dict.get(resource.ammo_type, 0)) / ammo_per_shot)
	if resource.all_ammo_in_mag:
		magazine = reserve
		reserve = 0

	var ref_mag := maxi(1, int(resource.total_ammo_in_mag_ref / ammo_per_shot)) if resource.total_ammo_in_mag_ref > 0 else 30
	_pip_mag = magazine
	_pip_max = ref_mag
	_pip_low = magazine <= maxi(1, int(ref_mag * 0.25))

	if ammo_weapon_name_lbl:
		ammo_weapon_name_lbl.text = _localized_weapon_name(resource.weapon_name) + stars

	if ammo_mag_lbl:
		if resource.is_reloading:
			ammo_mag_lbl.text = "ПЕРЕЗАРЯДКА"
			ammo_mag_lbl.add_theme_font_size_override("font_size", 22)
			ammo_mag_lbl.add_theme_color_override("font_color", Color(0.98, 0.76, 0.25, 1.0))
		else:
			ammo_mag_lbl.text = str(magazine)
			ammo_mag_lbl.add_theme_font_size_override("font_size", 46)
			if _pip_low:
				ammo_mag_lbl.add_theme_color_override("font_color", Color(0.96, 0.24, 0.18, 1.0))
			else:
				ammo_mag_lbl.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.98))

	if ammo_slash_lbl:
		ammo_slash_lbl.visible = not resource.is_reloading
	if ammo_res_lbl:
		ammo_res_lbl.visible = not resource.is_reloading
		ammo_res_lbl.text = str(reserve)
	if ammo_pips_ctrl:
		ammo_pips_ctrl.queue_redraw()

	var total_available := magazine + reserve
	if total_available == 0:
		if _last_weapon_had_ammo:
			_last_weapon_had_ammo = false
			show_out_of_ammo_meme()
	else:
		if not _last_weapon_had_ammo:
			_last_weapon_had_ammo = true
			hide_out_of_ammo_meme()

func _localized_weapon_name(weapon_name: String) -> String:
	var names := {
		"Pistol": "РЖАВЫЙ РЕВОЛЬВЕР .44",
		"Shotgun": "ТРАНШЕЙНЫЙ ДРОБОВИК",
		"AssaultRifle": "КАЛАШ ПУСТОШИ",
		"SniperRifle": "ВИНТОВКА «ВЕНТИЛЬ»",
		"RocketLauncher": "ТРУБА-ГРАНАТОМЁТ",
		"Chainsaw": "ПОТРОШИТЕЛЬ",
		"Crossbow": "АРБАЛЕТ ПУСТОШИ · [ТИХОЕ]",
		"Machete": "МАЧЕТЕ КУРЬЕРА · [ТИХОЕ]",
	}
	return names.get(weapon_name, weapon_name)

var blood_overlay: Control
var _blood_textures: Array[ImageTexture] = []

func _build_game_hud() -> void:
	_build_atmosphere_vignette()
	_init_blood_textures()
	blood_overlay = Control.new()
	blood_overlay.name = "ScreenBloodOverlay"
	blood_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blood_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(blood_overlay)

	# --- 1. БЕЗРАМОЧНЫЙ ВИЗОР ЗДОРОВЬЯ И РЕСУРСОВ (НИЖНИЙ ЛЕВЫЙ УГОЛ) ---
	var health_box := PanelContainer.new()
	health_box.name = "HealthPanel"
	health_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	health_box.offset_left = 30.0
	health_box.offset_top = -90.0
	health_box.offset_right = 320.0
	health_box.offset_bottom = -26.0
	health_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_box.add_theme_stylebox_override("panel", _make_frameless_style())

	var health_column := VBoxContainer.new()
	health_column.add_theme_constant_override("separation", 4)
	health_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_box.add_child(health_column)

	var hp_top_row := HBoxContainer.new()
	hp_top_row.add_theme_constant_override("separation", 12)
	hp_top_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	hp_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_column.add_child(hp_top_row)

	health_label = Label.new()
	health_label.text = "100"
	health_label.add_theme_font_size_override("font_size", 34)
	health_label.add_theme_color_override("font_color", Color(0.97, 0.96, 0.93))
	_apply_text_shadow(health_label, 2, 0.92)
	hp_top_row.add_child(health_label)

	health_seg_bar = Control.new()
	health_seg_bar.name = "HealthSegmentedBar"
	health_seg_bar.custom_minimum_size = Vector2(168.0, 26.0)
	health_seg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_seg_bar.draw.connect(_draw_health_segments)
	hp_top_row.add_child(health_seg_bar)

	# Скрытый ProgressBar для обратной совместимости
	health_bar = ProgressBar.new()
	health_bar.min_value = 0.0
	health_bar.max_value = 100.0
	health_bar.value = 100.0
	health_bar.visible = false
	health_column.add_child(health_bar)

	# --- 1.5 БЕЗРАМОЧНАЯ ТЕЛЕМЕТРИЯ КУРЬЕРА ---
	courier_res_panel = PanelContainer.new()
	courier_res_panel.name = "CourierResourcesPanel"
	courier_res_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	courier_res_panel.add_theme_stylebox_override("panel", _make_frameless_style())

	courier_res_label = Label.new()
	courier_res_label.text = "ДИНАРЫ 25  ·  ЗАПЧАСТИ 2  ·  ГРАНАТЫ [G] 1  ·  [H] РЕМОНТ  ·  [X] ПРИВАЛ"
	courier_res_label.add_theme_font_size_override("font_size", 11)
	courier_res_label.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72, 0.84))
	_apply_text_shadow(courier_res_label, 1, 0.88)
	courier_res_panel.add_child(courier_res_label)
	health_column.add_child(courier_res_panel)
	add_child(health_box)

	# --- 1.6 ПОСТАПОКАЛИПТИЧЕСКИЙ БЛОК ОРУЖИЯ И БОЕЗАПАСА (НИЖНИЙ ПРАВЫЙ УГОЛ) ---
	postapoc_ammo_hud = VBoxContainer.new()
	postapoc_ammo_hud.name = "PostApocAmmoHUD"
	postapoc_ammo_hud.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	postapoc_ammo_hud.offset_left = -330.0
	postapoc_ammo_hud.offset_top = -114.0
	postapoc_ammo_hud.offset_right = -30.0
	postapoc_ammo_hud.offset_bottom = -22.0
	postapoc_ammo_hud.alignment = BoxContainer.ALIGNMENT_END
	postapoc_ammo_hud.add_theme_constant_override("separation", 3)
	postapoc_ammo_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE

	ammo_weapon_name_lbl = Label.new()
	ammo_weapon_name_lbl.text = "КАЛАШ ПУСТОШИ"
	ammo_weapon_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_weapon_name_lbl.add_theme_font_size_override("font_size", 11)
	ammo_weapon_name_lbl.add_theme_color_override("font_color", Color(0.95, 0.72, 0.30, 0.94))
	_apply_text_shadow(ammo_weapon_name_lbl, 1, 0.90)
	postapoc_ammo_hud.add_child(ammo_weapon_name_lbl)

	var ammo_row := HBoxContainer.new()
	ammo_row.alignment = BoxContainer.ALIGNMENT_END
	ammo_row.add_theme_constant_override("separation", 6)
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	ammo_mag_lbl = Label.new()
	ammo_mag_lbl.text = "30"
	ammo_mag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ammo_mag_lbl.add_theme_font_size_override("font_size", 46)
	ammo_mag_lbl.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.98))
	_apply_text_shadow(ammo_mag_lbl, 2, 0.94)
	ammo_row.add_child(ammo_mag_lbl)

	ammo_slash_lbl = Label.new()
	ammo_slash_lbl.text = "/"
	ammo_slash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ammo_slash_lbl.add_theme_font_size_override("font_size", 22)
	ammo_slash_lbl.add_theme_color_override("font_color", Color(0.62, 0.60, 0.56, 0.78))
	_apply_text_shadow(ammo_slash_lbl, 1, 0.88)
	ammo_row.add_child(ammo_slash_lbl)

	ammo_res_lbl = Label.new()
	ammo_res_lbl.text = "90"
	ammo_res_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ammo_res_lbl.add_theme_font_size_override("font_size", 22)
	ammo_res_lbl.add_theme_color_override("font_color", Color(0.76, 0.74, 0.68, 0.88))
	_apply_text_shadow(ammo_res_lbl, 1, 0.88)
	ammo_row.add_child(ammo_res_lbl)
	postapoc_ammo_hud.add_child(ammo_row)

	ammo_pips_ctrl = Control.new()
	ammo_pips_ctrl.name = "AmmoCartridgePips"
	ammo_pips_ctrl.custom_minimum_size = Vector2(240.0, 10.0)
	ammo_pips_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_pips_ctrl.draw.connect(_draw_ammo_pips)
	postapoc_ammo_hud.add_child(ammo_pips_ctrl)

	weapon_durability_bar = ProgressBar.new()
	weapon_durability_bar.min_value = 0.0
	weapon_durability_bar.max_value = 100.0
	weapon_durability_bar.value = 100.0
	weapon_durability_bar.show_percentage = false
	weapon_durability_bar.custom_minimum_size = Vector2(240.0, 2.0)
	var d_bg := StyleBoxFlat.new()
	d_bg.bg_color = Color(0.08, 0.08, 0.08, 0.45)
	d_bg.set_corner_radius_all(0)
	var d_fill := StyleBoxFlat.new()
	d_fill.bg_color = Color(0.88, 0.68, 0.28, 0.90)
	d_fill.set_corner_radius_all(0)
	weapon_durability_bar.add_theme_stylebox_override("background", d_bg)
	weapon_durability_bar.add_theme_stylebox_override("fill", d_fill)
	postapoc_ammo_hud.add_child(weapon_durability_bar)

	weapon_durability_label = Label.new()
	weapon_durability_label.text = ""
	weapon_durability_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_durability_label.add_theme_font_size_override("font_size", 10)
	weapon_durability_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.24, 0.92))
	_apply_text_shadow(weapon_durability_label, 1, 0.90)
	postapoc_ammo_hud.add_child(weapon_durability_label)
	add_child(postapoc_ammo_hud)

	# --- 2. МИНИМАЛИСТИЧНАЯ ШКАЛА КАРАВАНА (ВЕРХНИЙ ЦЕНТР, ПОД КОМПАСОМ) ---
	caravan_panel = PanelContainer.new()
	caravan_panel.name = "CaravanPanel"
	caravan_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	caravan_panel.offset_left = -120.0
	caravan_panel.offset_top = 48.0
	caravan_panel.offset_right = 120.0
	caravan_panel.offset_bottom = 72.0
	caravan_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caravan_panel.add_theme_stylebox_override("panel", _make_frameless_style())

	var caravan_col := VBoxContainer.new()
	caravan_col.add_theme_constant_override("separation", 3)
	caravan_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caravan_panel.add_child(caravan_col)

	caravan_bar = ProgressBar.new()
	caravan_bar.min_value = 0.0
	caravan_bar.max_value = 500.0
	caravan_bar.value = 500.0
	caravan_bar.show_percentage = false
	caravan_bar.custom_minimum_size = Vector2(210.0, 2.0)

	var c_bar_bg := StyleBoxFlat.new()
	c_bar_bg.bg_color = Color(0.08, 0.08, 0.08, 0.45)
	c_bar_bg.set_corner_radius_all(0)

	var c_bar_fill := StyleBoxFlat.new()
	c_bar_fill.bg_color = Color(0.95, 0.78, 0.30, 0.95)
	c_bar_fill.set_corner_radius_all(0)

	caravan_bar.add_theme_stylebox_override("background", c_bar_bg)
	caravan_bar.add_theme_stylebox_override("fill", c_bar_fill)
	caravan_col.add_child(caravan_bar)

	caravan_label = Label.new()
	caravan_label.text = "КАРАВАН  500 / 500"
	caravan_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caravan_label.add_theme_font_size_override("font_size", 10)
	caravan_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78, 0.88))
	_apply_text_shadow(caravan_label, 1, 0.88)
	caravan_col.add_child(caravan_label)
	add_child(caravan_panel)

	contract_label = Label.new()
	contract_label.name = "ContractLabel"
	contract_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	contract_label.offset_left = -220.0
	contract_label.offset_top = 72.0
	contract_label.offset_right = 220.0
	contract_label.offset_bottom = 90.0
	contract_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contract_label.add_theme_font_size_override("font_size", 10)
	contract_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62, 0.88))
	_apply_text_shadow(contract_label, 1, 0.85)
	contract_label.hide()
	add_child(contract_label)

	# --- 3. СИСТЕМА БОЕВОЙ ОБРАТНОЙ СВЯЗИ (ХЭДШОТЫ И ХИТМАРКЕР) ---
	_build_combat_feedback_ui()
	_build_stage5_ui()

	# --- 4. БЕЗРАМОЧНЫЙ ИНДИКАТОР ВРЕМЕНИ И СВЕТА (ВЕРХНИЙ ПРАВЫЙ УГОЛ) ---
	var top_right_panel := PanelContainer.new()
	top_right_panel.name = "TopRightStatus"
	top_right_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_panel.offset_left = -240.0
	top_right_panel.offset_top = 14.0
	top_right_panel.offset_right = -24.0
	top_right_panel.offset_bottom = 36.0
	top_right_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_panel.add_theme_stylebox_override("panel", _make_frameless_style())

	var tr_hbox := HBoxContainer.new()
	tr_hbox.add_theme_constant_override("separation", 12)
	tr_hbox.alignment = BoxContainer.ALIGNMENT_END
	top_right_panel.add_child(tr_hbox)

	time_label = Label.new()
	time_label.name = "TimeLabel"
	time_label.text = "12:00 ДЕНЬ"
	time_label.add_theme_font_size_override("font_size", 11)
	time_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72, 0.88))
	_apply_text_shadow(time_label, 1, 0.88)
	tr_hbox.add_child(time_label)

	flashlight_label = Label.new()
	flashlight_label.name = "FlashlightLabel"
	flashlight_label.text = "[F] СВЕТ"
	flashlight_label.add_theme_font_size_override("font_size", 11)
	flashlight_label.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72, 0.78))
	_apply_text_shadow(flashlight_label, 1, 0.88)
	tr_hbox.add_child(flashlight_label)

	add_child(top_right_panel)

	# --- 5. ЧИСТАЯ ПОЛОСА ВЗАИМОДЕЙСТВИЯ [E] ПОД ПРИЦЕЛОМ ---
	interact_box = PanelContainer.new()
	interact_box.name = "InteractBox"
	interact_box.set_anchors_preset(Control.PRESET_CENTER)
	interact_box.offset_left = -160.0
	interact_box.offset_top = 42.0
	interact_box.offset_right = 160.0
	interact_box.offset_bottom = 80.0
	interact_box.add_theme_stylebox_override("panel", _make_visor_strip_style(Color(0.92, 0.64, 0.18, 0.90)))

	var interact_vbox := VBoxContainer.new()
	interact_vbox.add_theme_constant_override("separation", 4)
	interact_box.add_child(interact_vbox)

	interact_label = Label.new()
	interact_label.name = "InteractLabel"
	interact_label.text = "[E] ВЗАИМОДЕЙСТВИЕ"
	interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_label.add_theme_font_size_override("font_size", 12)
	interact_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85, 1.0))
	interact_vbox.add_child(interact_label)

	interact_bar = ProgressBar.new()
	interact_bar.name = "InteractProgressBar"
	interact_bar.min_value = 0.0
	interact_bar.max_value = 1.0
	interact_bar.value = 0.0
	interact_bar.show_percentage = false
	interact_bar.custom_minimum_size = Vector2(220.0, 4.0)

	var i_bg := StyleBoxFlat.new()
	i_bg.bg_color = Color(0.12, 0.10, 0.08, 0.85)
	i_bg.set_corner_radius_all(2)

	var i_fill := StyleBoxFlat.new()
	i_fill.bg_color = Color(0.35, 1.0, 0.45, 1.0)
	i_fill.set_corner_radius_all(2)

	interact_bar.add_theme_stylebox_override("background", i_bg)
	interact_bar.add_theme_stylebox_override("fill", i_fill)
	interact_vbox.add_child(interact_bar)

	interact_box.hide()
	add_child(interact_box)

	# --- 6. ТОСТ-УВЕДОМЛЕНИЯ ПО ЦЕНТРУ ---
	toast_label = Label.new()
	toast_label.name = "ToastLabel"
	toast_label.set_anchors_preset(Control.PRESET_CENTER)
	toast_label.offset_left = -300.0
	toast_label.offset_top = -100.0
	toast_label.offset_right = 300.0
	toast_label.offset_bottom = -68.0
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 16)
	toast_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.45, 1.0))
	toast_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	toast_label.add_theme_constant_override("shadow_offset_x", 1)
	toast_label.add_theme_constant_override("shadow_offset_y", 1)
	toast_label.hide()
	add_child(toast_label)

	_build_compass()

	# Диалоговое окно жителя лагеря (Торговля, Прокачка, Квесты)
	camp_dialogue_ui = CampDialogueUIClass.new()
	camp_dialogue_ui.name = "CampDialogueUI"
	add_child(camp_dialogue_ui)

	# Экран гибели
	death_overlay = ColorRect.new()
	death_overlay.name = "DeathOverlay"
	death_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_overlay.color = Color(0.08, 0.01, 0.01, 0.82)
	death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_overlay.hide()

	var death_text := Label.new()
	death_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_text.text = "ВЫ ПОГИБЛИ"
	death_text.add_theme_font_size_override("font_size", 48)
	death_text.add_theme_color_override("font_color", Color(1.0, 0.22, 0.16, 1.0))
	death_overlay.add_child(death_text)
	add_child(death_overlay)

	# Меню паузы (ESC / F1 с остановкой времени в одиночной игре)
	_build_pause_menu()

func _draw_health_segments() -> void:
	if not health_seg_bar:
		return
	var seg_count: int = 10
	var gap: float = 3.5
	var skew: float = 5.0
	var w: float = health_seg_bar.size.x
	var h: float = health_seg_bar.size.y
	var seg_w: float = (w - gap * float(seg_count - 1) - skew) / float(seg_count)
	var bar_y0: float = 9.0
	var bar_y1: float = h - 5.0
	var ratio: float = clampf(float(_current_health_val) / 100.0, 0.0, 1.0)
	var active_f: float = ratio * float(seg_count)
	var fill_col := Color(0.95, 0.22, 0.16, 0.95) if _current_health_val <= 35 else Color(0.94, 0.92, 0.86, 0.92)
	var empty_col := Color(0.10, 0.10, 0.10, 0.45)

	for i in range(seg_count):
		var x0: float = float(i) * (seg_w + gap)
		var poly := PackedVector2Array([
			Vector2(x0 + skew, bar_y0),
			Vector2(x0 + skew + seg_w, bar_y0),
			Vector2(x0 + seg_w, bar_y1),
			Vector2(x0, bar_y1),
		])
		var col := fill_col if float(i) < active_f else empty_col
		health_seg_bar.draw_colored_polygon(poly, col)

func _on_health_changed(value: int) -> void:
	var current_health := clampi(value, 0, 100)
	_current_health_val = current_health
	if health_bar:
		health_bar.value = current_health
	if health_label:
		health_label.text = "%d" % current_health
		var hp_col := Color(0.95, 0.22, 0.16, 1.0) if current_health <= 35 else Color(0.97, 0.96, 0.93, 1.0)
		health_label.add_theme_color_override("font_color", hp_col)
	if health_seg_bar:
		health_seg_bar.queue_redraw()
	death_overlay.visible = current_health <= 0

func _on_player_died() -> void:
	death_overlay.show()

func _connect_wave_spawner() -> void:
	var spawner := get_tree().current_scene.get_node_or_null("WaveSpawner")
	if spawner == null:
		return
	if spawner.has_signal("wave_started"):
		spawner.connect("wave_started", _on_wave_started)
	if spawner.has_signal("wave_completed"):
		spawner.connect("wave_completed", _on_wave_completed)
	if spawner.has_signal("enemies_remaining"):
		spawner.connect("enemies_remaining", _on_enemies_remaining)
	if spawner.has_signal("wave_countdown"):
		spawner.connect("wave_countdown", _on_wave_countdown)

func _build_combat_feedback_ui() -> void:
	# Звук хэдшота (новый звук от пользователя, мягкая комфортная громкость)
	headshot_audio = AudioStreamPlayer.new()
	headshot_audio.name = "HeadshotAudio"
	var hs_stream = load("res://assets/audio/headshot.mp3")
	if not hs_stream:
		hs_stream = load("res://assets/audio/headshot.wav")
	if hs_stream:
		headshot_audio.stream = hs_stream
	headshot_audio.volume_db = -8.0
	add_child(headshot_audio)

	# Оповещение хэдшота с картинкой-черепом над прицелом
	headshot_container = VBoxContainer.new()
	headshot_container.name = "HeadshotContainer"
	headshot_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	headshot_container.set_anchors_preset(Control.PRESET_CENTER)
	headshot_container.offset_left = -110.0
	headshot_container.offset_right = 110.0
	headshot_container.offset_top = -145.0
	headshot_container.offset_bottom = -25.0
	headshot_container.pivot_offset = Vector2(110.0, 60.0)
	headshot_container.add_theme_constant_override("separation", 2)
	headshot_container.alignment = BoxContainer.ALIGNMENT_CENTER

	# Картинка черепа с пулей (загруженная пользователем)
	headshot_icon = TextureRect.new()
	headshot_icon.name = "HeadshotIcon"
	headshot_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hs_tex = load("res://assets/textures/headshot_icon.png")
	if hs_tex:
		headshot_icon.texture = hs_tex
	headshot_icon.custom_minimum_size = Vector2(74.0, 74.0)
	headshot_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	headshot_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	headshot_container.add_child(headshot_icon)

	# Текст "⚡ В ГОЛОВУ! x2.5" под картинкой
	headshot_label = Label.new()
	headshot_label.name = "HeadshotLabel"
	headshot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	headshot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	headshot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	headshot_label.text = "⚡ В ГОЛОВУ! x2.5"
	headshot_label.add_theme_font_size_override("font_size", 19)
	headshot_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22, 1.0))
	headshot_label.add_theme_color_override("font_shadow_color", Color(0.85, 0.08, 0.08, 0.95))
	headshot_label.add_theme_constant_override("shadow_offset_x", 2)
	headshot_label.add_theme_constant_override("shadow_offset_y", 2)
	headshot_container.add_child(headshot_label)

	headshot_container.hide()
	add_child(headshot_container)

	# Хитмаркер (перекрестие попадания)
	hitmarker_ctrl = Control.new()
	hitmarker_ctrl.name = "Hitmarker"
	hitmarker_ctrl.set_anchors_preset(Control.PRESET_CENTER)
	hitmarker_ctrl.offset_left = -16.0
	hitmarker_ctrl.offset_top = -16.0
	hitmarker_ctrl.offset_right = 16.0
	hitmarker_ctrl.offset_bottom = 16.0
	hitmarker_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitmarker_ctrl.draw.connect(_draw_hitmarker)
	hitmarker_ctrl.hide()
	add_child(hitmarker_ctrl)

	# Снайперский оптический прицел (поверх виньетки, под индикаторами попаданий)
	sniper_scope_ctrl = Control.new()
	sniper_scope_ctrl.name = "SniperScopeOverlay"
	sniper_scope_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sniper_scope_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sniper_scope_ctrl.draw.connect(_draw_sniper_scope)
	sniper_scope_ctrl.hide()
	add_child(sniper_scope_ctrl)

	# Динамический прицел (реагирует на бег, прыжок, присед и отдачу)
	dynamic_crosshair = Control.new()
	dynamic_crosshair.name = "DynamicCrosshair"
	dynamic_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	dynamic_crosshair.offset_left = -60.0
	dynamic_crosshair.offset_top = -60.0
	dynamic_crosshair.offset_right = 60.0
	dynamic_crosshair.offset_bottom = 60.0
	dynamic_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dynamic_crosshair.draw.connect(_draw_dynamic_crosshair)
	add_child(dynamic_crosshair)

	# Индикатор направления урона (багровый шеврон вокруг центра)
	damage_dir_ctrl = Control.new()
	damage_dir_ctrl.name = "DamageDirectionIndicator"
	damage_dir_ctrl.set_anchors_preset(Control.PRESET_CENTER)
	damage_dir_ctrl.offset_left = -130.0
	damage_dir_ctrl.offset_top = -130.0
	damage_dir_ctrl.offset_right = 130.0
	damage_dir_ctrl.offset_bottom = 130.0
	damage_dir_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_dir_ctrl.draw.connect(_draw_damage_indicators)
	add_child(damage_dir_ctrl)

	# --- МЕМ "ТАК МНОГО ПИДРИЛ И ТАК МАЛО ПАТРОНОВ" ПРИ 0 ПАТРОНАХ ---
	no_ammo_meme_panel = PanelContainer.new()
	no_ammo_meme_panel.name = "NoAmmoMemePanel"
	no_ammo_meme_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	no_ammo_meme_panel.offset_left = -340.0
	no_ammo_meme_panel.offset_top = -290.0
	no_ammo_meme_panel.offset_right = -20.0
	no_ammo_meme_panel.offset_bottom = -105.0
	no_ammo_meme_panel.pivot_offset = Vector2(160.0, 92.0)
	no_ammo_meme_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var meme_style := StyleBoxFlat.new()
	meme_style.bg_color = Color(0.04, 0.03, 0.03, 0.92)
	meme_style.border_color = Color(0.95, 0.22, 0.18, 0.90)
	meme_style.set_border_width_all(2)
	meme_style.set_corner_radius_all(8)
	meme_style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	meme_style.shadow_size = 12
	no_ammo_meme_panel.add_theme_stylebox_override("panel", meme_style)

	no_ammo_meme_texture = TextureRect.new()
	no_ammo_meme_texture.name = "MemeImage"
	var meme_tex = load("res://assets/textures/out_of_ammo_meme.jpg")
	if meme_tex:
		no_ammo_meme_texture.texture = meme_tex
	no_ammo_meme_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	no_ammo_meme_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	no_ammo_meme_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	no_ammo_meme_panel.add_child(no_ammo_meme_texture)

	no_ammo_meme_panel.hide()
	add_child(no_ammo_meme_panel)

	# --- ПРЕДУПРЕЖДЕНИЕ О СКАНИРОВАНИИ ДРОНОМ-ЧЕРЕПОМ ---
	drone_scan_panel = PanelContainer.new()
	drone_scan_panel.name = "DroneScanPanel"
	drone_scan_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	drone_scan_panel.offset_left = -210.0
	drone_scan_panel.offset_top = 92.0
	drone_scan_panel.offset_right = 210.0
	drone_scan_panel.offset_bottom = 120.0
	drone_scan_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drone_scan_panel.add_theme_stylebox_override("panel", _make_visor_strip_style(Color(0.98, 0.22, 0.18, 0.95)))

	drone_scan_label = Label.new()
	drone_scan_label.name = "DroneScanLabel"
	drone_scan_label.text = "СКАНИРОВАНИЕ ДРОНОМ // УСКОРЕНИЕ ВОЛНЫ x2"
	drone_scan_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drone_scan_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	drone_scan_label.add_theme_font_size_override("font_size", 13)
	drone_scan_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3, 1.0))
	drone_scan_panel.add_child(drone_scan_label)

	drone_scan_panel.hide()
	add_child(drone_scan_panel)

func set_skull_drone_scanning(is_scanning: bool) -> void:
	if not drone_scan_panel:
		return
	if is_scanning:
		drone_scan_panel.show()
		if not _drone_scan_tween or not _drone_scan_tween.is_valid():
			_drone_scan_tween = create_tween().set_loops()
			_drone_scan_tween.tween_property(drone_scan_panel, "modulate:a", 0.45, 0.35)
			_drone_scan_tween.tween_property(drone_scan_panel, "modulate:a", 1.0, 0.35)
	else:
		if _drone_scan_tween and _drone_scan_tween.is_valid():
			_drone_scan_tween.kill()
		drone_scan_panel.modulate.a = 1.0
		drone_scan_panel.hide()

func _draw_hitmarker() -> void:
	if not hitmarker_ctrl:
		return
	var c := Vector2(16.0, 16.0)
	var col := hitmarker_color
	var d := 4.0
	var len := 7.0
	hitmarker_ctrl.draw_line(c + Vector2(-d, -d), c + Vector2(-d - len, -d - len), col, 2.0)
	hitmarker_ctrl.draw_line(c + Vector2(d, -d), c + Vector2(d + len, -d - len), col, 2.0)
	hitmarker_ctrl.draw_line(c + Vector2(-d, d), c + Vector2(-d - len, d + len), col, 2.0)
	hitmarker_ctrl.draw_line(c + Vector2(d, d), c + Vector2(d + len, d + len), col, 2.0)

func add_crosshair_bloom(amount: float) -> void:
	_crosshair_bloom = minf(_crosshair_bloom + amount, 28.0)

func _draw_ammo_pips() -> void:
	if not ammo_pips_ctrl:
		return
	var w: float = ammo_pips_ctrl.size.x
	var h: float = ammo_pips_ctrl.size.y
	if _pip_is_chainsaw:
		ammo_pips_ctrl.draw_rect(Rect2(0.0, 2.0, w, h - 4.0), Color(0.95, 0.62, 0.18, 0.88))
		return

	var count: int = clampi(_pip_max, 1, 30)
	var gap: float = 2.0 if count > 12 else 4.0
	var total_w: float = minf(w, float(count) * (14.0 if count <= 8 else 6.5) + float(count - 1) * gap)
	var pip_w: float = (total_w - gap * float(count - 1)) / float(count)
	var x_start: float = w - total_w
	var active_col := Color(0.96, 0.24, 0.18, 0.95) if _pip_low else Color(0.92, 0.74, 0.30, 0.92)
	var empty_col := Color(0.16, 0.15, 0.14, 0.45)

	for i in range(count):
		var x: float = x_start + float(i) * (pip_w + gap)
		var filled: bool = (count - 1 - i) < _pip_mag
		ammo_pips_ctrl.draw_rect(Rect2(x, 1.0, pip_w, h - 2.0), active_col if filled else empty_col)

func _update_dynamic_crosshair(delta: float) -> void:
	var is_scoped_sniper: bool = false
	if weapon_manager and weapon_manager.get("is_aiming") == true and weapon_manager.current_weapon and weapon_manager.current_weapon.resources:
		if weapon_manager.current_weapon.resources.weapon_name == "SniperRifle":
			var cam := play_char.get("cam") as Camera3D if play_char else null
			if cam and cam.fov < 45.0:
				is_scoped_sniper = true
	if sniper_scope_ctrl:
		sniper_scope_ctrl.visible = is_scoped_sniper
		if is_scoped_sniper:
			sniper_scope_ctrl.queue_redraw()

	if not dynamic_crosshair:
		return
	if weapon_manager and weapon_manager.get("is_aiming") == true:
		dynamic_crosshair.visible = false
		return
	dynamic_crosshair.visible = true
	var target_gap: float = 5.5
	if play_char:
		var spd: float = Vector2(play_char.velocity.x, play_char.velocity.z).length()
		target_gap += clampf(spd * 1.15, 0.0, 14.0)
		if not play_char.is_on_floor():
			target_gap += 10.0
		if play_char.get("state_machine") and play_char.state_machine.curr_state_name == "Crouch":
			target_gap = maxf(3.0, target_gap - 2.5)
	_crosshair_bloom = maxf(0.0, _crosshair_bloom - delta * 42.0)
	target_gap += _crosshair_bloom
	_crosshair_gap = lerpf(_crosshair_gap, target_gap, minf(1.0, delta * 18.0))
	dynamic_crosshair.queue_redraw()

func _draw_sniper_scope() -> void:
	if not sniper_scope_ctrl:
		return
	var sz: Vector2 = sniper_scope_ctrl.size
	var c := sz * 0.5
	var r: float = minf(sz.x, sz.y) * 0.43

	# Чёрная маска корпуса оптики за пределами линзы
	var mask_col := Color(0.01, 0.01, 0.012, 0.98)
	sniper_scope_ctrl.draw_rect(Rect2(0.0, 0.0, sz.x, maxf(0.0, c.y - r)), mask_col)
	sniper_scope_ctrl.draw_rect(Rect2(0.0, c.y + r, sz.x, maxf(0.0, sz.y - (c.y + r))), mask_col)
	sniper_scope_ctrl.draw_rect(Rect2(0.0, c.y - r, maxf(0.0, c.x - r), r * 2.0), mask_col)
	sniper_scope_ctrl.draw_rect(Rect2(c.x + r, c.y - r, maxf(0.0, sz.x - (c.x + r)), r * 2.0), mask_col)

	# Угловые скругления маски круга
	var segs: int = 64
	var outer_r: float = r * 1.45
	for i in range(segs):
		var a0: float = float(i) * (TAU / float(segs))
		var a1: float = float(i + 1) * (TAU / float(segs))
		var p0 := c + Vector2(cos(a0), sin(a0)) * r
		var p1 := c + Vector2(cos(a1), sin(a1)) * r
		var p2 := c + Vector2(cos(a1), sin(a1)) * outer_r
		var p3 := c + Vector2(cos(a0), sin(a0)) * outer_r
		sniper_scope_ctrl.draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), mask_col)

	# Металлическое кольцо объектива и лёгкая виньетка по краю линзы
	sniper_scope_ctrl.draw_arc(c, r, 0.0, TAU, 64, Color(0.12, 0.13, 0.14, 1.0), 6.0)
	sniper_scope_ctrl.draw_arc(c, r - 4.0, 0.0, TAU, 64, Color(0.0, 0.0, 0.0, 0.45), 8.0)

	# Сетка ПСО-1 (тёмная основа + подсвеченный центральный шеврон)
	var wire := Color(0.06, 0.06, 0.06, 0.86)
	var glow := Color(1.0, 0.22, 0.14, 0.96)
	# Горизонтальные нити с разрывом в центре
	sniper_scope_ctrl.draw_line(Vector2(c.x - r * 0.88, c.y), Vector2(c.x - 14.0, c.y), wire, 1.6)
	sniper_scope_ctrl.draw_line(Vector2(c.x + 14.0, c.y), Vector2(c.x + r * 0.88, c.y), wire, 1.6)
	# Боковые тысячные риски
	for ti in range(1, 5):
		var tx: float = 24.0 * float(ti)
		var th: float = 7.0 if (ti % 2 == 0) else 4.0
		sniper_scope_ctrl.draw_line(Vector2(c.x - tx, c.y - th), Vector2(c.x - tx, c.y + th), wire, 1.2)
		sniper_scope_ctrl.draw_line(Vector2(c.x + tx, c.y - th), Vector2(c.x + tx, c.y + th), wire, 1.2)

	# Главный светящийся шеврон прицеливания ровно в центре (c)
	sniper_scope_ctrl.draw_line(Vector2(c.x - 9.0, c.y + 9.0), c, glow, 2.2)
	sniper_scope_ctrl.draw_line(c, Vector2(c.x + 9.0, c.y + 9.0), glow, 2.2)
	# Дополнительные дальномерные угольники снизу
	for di in range(1, 4):
		var dy: float = float(di) * 26.0
		var dw: float = 6.5
		sniper_scope_ctrl.draw_line(Vector2(c.x - dw, c.y + dy + dw), Vector2(c.x, c.y + dy), wire, 1.5)
		sniper_scope_ctrl.draw_line(Vector2(c.x, c.y + dy), Vector2(c.x + dw, c.y + dy + dw), wire, 1.5)
	sniper_scope_ctrl.draw_line(Vector2(c.x, c.y + 105.0), Vector2(c.x, c.y + r * 0.88), wire, 2.0)

	# Дальномерная парабола в левом нижнем квадранте линзы
	var rf_base := c + Vector2(-r * 0.56, r * 0.42)
	sniper_scope_ctrl.draw_line(rf_base, rf_base + Vector2(90.0, 0.0), wire, 1.4)
	for ri in range(4):
		var rx: float = float(ri) * 26.0
		var rh: float = 36.0 / (1.0 + float(ri) * 0.45)
		sniper_scope_ctrl.draw_line(rf_base + Vector2(rx, 0.0), rf_base + Vector2(rx, -rh), wire, 1.2)

func _draw_dynamic_crosshair() -> void:
	if not dynamic_crosshair:
		return
	var c := Vector2(60.0, 60.0)
	var g: float = _crosshair_gap
	var ln: float = 7.5
	var outline := Color(0.0, 0.0, 0.0, 0.72)
	var col := Color(0.98, 0.96, 0.90, 0.90)
	var dirs := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	for d: Vector2 in dirs:
		var p1 := c + d * g
		var p2 := c + d * (g + ln)
		dynamic_crosshair.draw_line(p1, p2, outline, 3.2)
		dynamic_crosshair.draw_line(p1, p2, col, 1.5)
	dynamic_crosshair.draw_circle(c, 2.4, outline)
	dynamic_crosshair.draw_circle(c, 1.4, col)

func show_damage_direction(attacker_world_pos: Vector3) -> void:
	_damage_indicators.append({"pos": attacker_world_pos, "alpha": 1.0})
	if _damage_indicators.size() > 6:
		_damage_indicators.remove_at(0)
	if damage_dir_ctrl:
		damage_dir_ctrl.queue_redraw()

func _update_damage_indicators(delta: float) -> void:
	if not damage_dir_ctrl:
		return
	if _damage_indicators.is_empty():
		return
	var i := _damage_indicators.size() - 1
	while i >= 0:
		_damage_indicators[i]["alpha"] = float(_damage_indicators[i]["alpha"]) - delta * 1.15
		if float(_damage_indicators[i]["alpha"]) <= 0.0:
			_damage_indicators.remove_at(i)
		i -= 1
	damage_dir_ctrl.queue_redraw()

func _draw_damage_indicators() -> void:
	if not damage_dir_ctrl or _damage_indicators.is_empty() or not play_char:
		return
	var cam := play_char.get("cam") as Camera3D
	if not cam:
		return
	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001:
		cam_fwd = Vector3.FORWARD
	cam_fwd = cam_fwd.normalized()
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var center := Vector2(130.0, 130.0)
	var radius: float = 96.0
	for ind: Dictionary in _damage_indicators:
		var a_pos: Vector3 = ind["pos"]
		var alpha: float = clampf(float(ind["alpha"]), 0.0, 1.0)
		var to_att := a_pos - play_char.global_position
		to_att.y = 0.0
		if to_att.length_squared() < 0.001:
			continue
		to_att = to_att.normalized()
		var rel_fwd: float = cam_fwd.dot(to_att)
		var rel_right: float = cam_right.dot(to_att)
		# В экранных координатах: 0 rad = вверх (-Y)
		var screen_angle: float = atan2(rel_right, rel_fwd)
		var dir_2d := Vector2(sin(screen_angle), -cos(screen_angle))
		var perp := Vector2(-dir_2d.y, dir_2d.x)
		var tip := center + dir_2d * (radius + 14.0)
		var base_l := center + dir_2d * radius - perp * 16.0
		var base_r := center + dir_2d * radius + perp * 16.0
		var col := Color(0.88, 0.08, 0.08, alpha * 0.92)
		damage_dir_ctrl.draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), col)

func show_headshot_feedback() -> void:
	_headshot_streak += 1
	_headshot_streak_timer = 6.5
	if headshot_label:
		if _headshot_streak >= 2:
			headshot_label.text = "⚡ В ГОЛОВУ! СЕРИЯ x%d" % _headshot_streak
		else:
			headshot_label.text = "⚡ В ГОЛОВУ! x2.5"
	if _headshot_streak >= 3 and _headshot_streak % 3 == 0 and play_char:
		if play_char.has_method("add_dinars"):
			play_char.add_dinars(15)
		show_toast("🎯 СНАЙПЕРСКАЯ СЕРИЯ x%d! +15 ДИНАР" % _headshot_streak, Color(1.0, 0.85, 0.25), 2.2)

	if headshot_audio:
		headshot_audio.pitch_scale = randf_range(0.98, 1.02)
		headshot_audio.play()
	if hitmarker_ctrl:
		hitmarker_color = Color(1.0, 0.25, 0.25, 1.0)
		hitmarker_ctrl.queue_redraw()
		hitmarker_ctrl.modulate.a = 1.0
		hitmarker_ctrl.show()
		var tw_hm := create_tween()
		tw_hm.tween_interval(0.08)
		tw_hm.tween_property(hitmarker_ctrl, "modulate:a", 0.0, 0.14)
		tw_hm.chain().tween_callback(hitmarker_ctrl.hide)

	if headshot_container:
		headshot_container.scale = Vector2(1.45, 1.45)
		headshot_container.modulate.a = 1.0
		headshot_container.show()
		var tw := create_tween().set_parallel(true)
		tw.tween_property(headshot_container, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var seq := create_tween()
		seq.tween_interval(0.50)
		seq.tween_property(headshot_container, "modulate:a", 0.0, 0.25)
		seq.chain().tween_callback(headshot_container.hide)

func show_hit_feedback() -> void:
	if hitmarker_ctrl:
		hitmarker_color = Color(1.0, 1.0, 1.0, 0.9)
		hitmarker_ctrl.queue_redraw()
		hitmarker_ctrl.modulate.a = 1.0
		hitmarker_ctrl.show()
		var tw_hm := create_tween()
		tw_hm.tween_interval(0.05)
		tw_hm.tween_property(hitmarker_ctrl, "modulate:a", 0.0, 0.09)
		tw_hm.chain().tween_callback(hitmarker_ctrl.hide)

func show_out_of_ammo_meme() -> void:
	if not no_ammo_meme_panel:
		return
	if _meme_tween and _meme_tween.is_valid():
		_meme_tween.kill()

	no_ammo_meme_panel.scale = Vector2(0.65, 0.65)
	no_ammo_meme_panel.modulate.a = 1.0
	no_ammo_meme_panel.show()

	_meme_tween = create_tween()
	_meme_tween.tween_property(no_ammo_meme_panel, "scale", Vector2(1.0, 1.0), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_meme_tween.tween_interval(3.2)
	_meme_tween.tween_property(no_ammo_meme_panel, "modulate:a", 0.0, 0.5)
	_meme_tween.tween_callback(no_ammo_meme_panel.hide)

func hide_out_of_ammo_meme() -> void:
	if no_ammo_meme_panel and no_ammo_meme_panel.visible:
		if _meme_tween and _meme_tween.is_valid():
			_meme_tween.kill()
		_meme_tween = create_tween()
		_meme_tween.tween_property(no_ammo_meme_panel, "modulate:a", 0.0, 0.25)
		_meme_tween.tween_callback(no_ammo_meme_panel.hide)

func _on_wave_started(_wave_number: int, _wave_name: String) -> void:
	pass

func _on_wave_completed(_wave_number: int) -> void:
	pass

func _on_enemies_remaining(_count: int) -> void:
	pass

func _on_wave_countdown(_seconds: int) -> void:
	pass
		
func display_current_FPS() -> void:
	frames_per_second_label_text.set_text(str(Engine.get_frames_per_second()))
	
func display_speed_lines(value : bool) -> void:
	speed_lines_container.visible = value
	
func round_to_3_decimals(value: float) -> float:
	return round(value * 1000.0) / 1000.0

func _on_resources_changed(new_dinars: int, new_parts: int) -> void:
	if courier_res_label:
		var gren: int = int(play_char.get("grenades")) if play_char and play_char.get("grenades") != null else 0
		courier_res_label.text = "ДИНАРЫ %d  ·  ЗАПЧАСТИ %d  ·  ГРАНАТЫ [G] %d  ·  [H] РЕМОНТ  ·  [X] ПРИВАЛ" % [new_dinars, new_parts, gren]

func _update_durability_display(resource: WeaponResource) -> void:
	if not resource or not weapon_durability_label or not weapon_durability_bar:
		return
	var ratio: float = resource.get_durability_ratio() if resource.has_method("get_durability_ratio") else 1.0
	var pct: int = int(round(ratio * 100.0))
	weapon_durability_bar.value = float(pct)

	var col := Color(0.88, 0.68, 0.28, 0.90)
	if pct <= 0:
		col = Color(0.95, 0.22, 0.18, 1.0)
		weapon_durability_label.text = "СЛОМАНО · [T] РЕМОНТ"
	elif pct < 25:
		col = Color(0.96, 0.30, 0.20, 0.98)
		weapon_durability_label.text = "ИЗНОС %d%% · [T]" % pct
	elif pct < 75:
		col = Color(0.95, 0.72, 0.24, 0.90)
		weapon_durability_label.text = "%d%% · [T]" % pct
	else:
		weapon_durability_label.text = ""

	weapon_durability_label.add_theme_color_override("font_color", col)
	var fill_sb := weapon_durability_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill_sb:
		fill_sb.bg_color = col

func _build_atmosphere_vignette() -> void:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(size) * 0.5, float(size) * 0.5)
	var max_r := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(float(x), float(y)).distance_to(center) / max_r
			var a := clampf((d - 0.52) / 0.48, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex := ImageTexture.create_from_image(img)

	atmosphere_vignette = TextureRect.new()
	atmosphere_vignette.name = "AtmosphereVignette"
	atmosphere_vignette.texture = tex
	atmosphere_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	atmosphere_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	atmosphere_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmosphere_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere_vignette.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(atmosphere_vignette)

func _connect_world_setup() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_world_setup_ref = get_tree().get_first_node_in_group("world_setup")
	if _world_setup_ref and _world_setup_ref.has_signal("sandstorm_warning"):
		if not _world_setup_ref.is_connected("sandstorm_warning", Callable(self, "_on_sandstorm_warning")):
			_world_setup_ref.connect("sandstorm_warning", Callable(self, "_on_sandstorm_warning"))

func _on_sandstorm_warning() -> void:
	if has_method("show_toast"):
		call("show_toast", "🌪️ НАДВИГАЕТСЯ ПЕСЧАНАЯ БУРЯ! ДЕРЖИТЕСЬ БЛИЖЕ К КАРАВАНУ", Color(1.0, 0.72, 0.28))

func _update_atmosphere_vignette(delta: float) -> void:
	if not atmosphere_vignette:
		return
	if not _world_setup_ref or not is_instance_valid(_world_setup_ref):
		if is_inside_tree():
			_world_setup_ref = get_tree().get_first_node_in_group("world_setup")

	var storm_s: float = 0.0
	if _world_setup_ref and _world_setup_ref.has_method("get_sandstorm_intensity"):
		storm_s = float(_world_setup_ref.get_sandstorm_intensity())

	var hp: int = int(play_char.get("health")) if play_char else 100
	var low_hp_alpha: float = 0.0
	if hp <= 35 and hp > 0:
		_vignette_pulse += delta * 5.2
		var hp_ratio := clampf(float(35 - hp) / 35.0, 0.25, 1.0)
		low_hp_alpha = (0.30 + 0.16 * sin(_vignette_pulse)) * hp_ratio

	var storm_alpha: float = 0.48 * storm_s
	if low_hp_alpha > 0.05 and storm_alpha > 0.05:
		var mix_col := Color(0.85, 0.62, 0.30).lerp(Color(0.75, 0.06, 0.04), clampf(low_hp_alpha / (low_hp_alpha + storm_alpha), 0.3, 0.85))
		mix_col.a = clampf(maxf(low_hp_alpha, storm_alpha) + 0.12, 0.0, 0.72)
		atmosphere_vignette.modulate = mix_col
	elif low_hp_alpha > 0.02:
		atmosphere_vignette.modulate = Color(0.78, 0.05, 0.04, low_hp_alpha)
	elif storm_alpha > 0.02:
		atmosphere_vignette.modulate = Color(0.75, 0.50, 0.26, storm_alpha)
	else:
		# В ясном здоровом состоянии экран полностью чистый и светлый
		atmosphere_vignette.modulate = Color(1.0, 1.0, 1.0, 0.0)

func _connect_caravan() -> void:
	await get_tree().process_frame
	var caravan: Node = get_tree().current_scene.get_node_or_null("Caravan")
	if not caravan:
		caravan = get_tree().get_first_node_in_group("caravan")
	if caravan == null:
		return
	caravan_ref = caravan as Node3D
	if caravan.has_signal("health_changed"):
		caravan.connect("health_changed", _on_caravan_health_changed)
	if caravan.has_signal("caravan_destroyed"):
		caravan.connect("caravan_destroyed", _on_caravan_destroyed)
	if caravan.has_signal("caravan_respawned"):
		caravan.connect("caravan_respawned", _on_caravan_respawned)
	if caravan.has_signal("caravan_blocked_status"):
		caravan.connect("caravan_blocked_status", _on_caravan_blocked_status)
	var max_hp: int = int(caravan.get_max_health()) if caravan.has_method("get_max_health") else int(caravan.get("MAX_HEALTH"))
	_on_caravan_health_changed(int(caravan.get("health")), max_hp)
	_update_contract_display()

func _on_caravan_blocked_status(blocked: bool, reason: String) -> void:
	_is_caravan_blocked = blocked
	if caravan_label:
		if blocked:
			if reason.contains("ЛАГЕР"):
				caravan_label.text = "⛺ КАРАВАН В БЕЗОПАСНОСТИ: ЛАГЕРЬ ВЫЖИВШИХ"
				caravan_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.45, 1.0))
			else:
				caravan_label.text = "⚠️ КАРАВАН ОСТАНОВЛЕН: ЗАВАЛ НА ПУТИ!"
				caravan_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.2, 1.0))
		else:
			var caravan = get_tree().get_first_node_in_group("caravan")
			if caravan:
				var max_hp: int = int(caravan.get_max_health()) if caravan.has_method("get_max_health") else int(caravan.get("MAX_HEALTH"))
				_on_caravan_health_changed(int(caravan.get("health")), max_hp)
			caravan_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.75, 1.0))

func show_interaction_prompt(prompt_text: String, progress: float = 0.0, show_bar: bool = false) -> void:
	if not interact_box or not interact_label or not interact_bar:
		return
	interact_label.text = prompt_text
	interact_bar.visible = show_bar
	interact_bar.value = clampf(progress, 0.0, 1.0)
	interact_box.show()

func hide_interaction_prompt() -> void:
	if interact_box:
		interact_box.hide()

func open_camp_dialogue_ui(npc_type: int, npc_name: String, player: Node) -> void:
	if camp_dialogue_ui:
		camp_dialogue_ui.open_for_npc(npc_type, npc_name, player)

func show_toast(msg: String, col: Color = Color(0.3, 1.0, 0.45), duration: float = 2.8) -> void:
	if not toast_label:
		return
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", col)
	toast_label.modulate.a = 1.0
	toast_label.show()
	var tw := create_tween()
	tw.tween_interval(duration * 0.6)
	tw.tween_property(toast_label, "modulate:a", 0.0, duration * 0.4)
	tw.chain().tween_callback(toast_label.hide)

func _on_caravan_health_changed(current: int, max_hp: int) -> void:
	if _caravan_last_health > 0 and current < _caravan_last_health:
		_caravan_hurt_timer = 2.8
	_caravan_last_health = current

	if caravan_bar and caravan_label:
		caravan_bar.max_value = max_hp
		caravan_bar.value = current
		var armor_lv: int = int(caravan_ref.get("armor_level")) if caravan_ref and is_instance_valid(caravan_ref) and caravan_ref.get("armor_level") != null else 0
		if armor_lv > 0:
			caravan_label.text = "КАРАВАН [БРОНЯ %d]  %d / %d" % [armor_lv, current, max_hp]
		else:
			caravan_label.text = "КАРАВАН (ПОВОЗКА И ОСЁЛ): %d / %d" % [current, max_hp]
		var fill_style := caravan_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if fill_style and max_hp > 0:
			fill_style.bg_color = Color(0.95, 0.76, 0.22, 1.0).lerp(Color(0.95, 0.15, 0.1, 1.0), 1.0 - (float(current) / float(max_hp)))

func _update_contract_display() -> void:
	if not contract_label or not caravan_ref or not is_instance_valid(caravan_ref):
		return
	var ct = caravan_ref.get("active_contract")
	var spd_mult: float = float(caravan_ref.get_weight_speed_multiplier()) if caravan_ref.has_method("get_weight_speed_multiplier") else 1.0
	if ct is Dictionary and not ct.is_empty() and not ct.get("completed", false):
		var dist_m: int = int(round(caravan_ref.get_distance_to_destination())) if caravan_ref.has_method("get_distance_to_destination") else 0
		contract_label.text = "ГРУЗ: %s (%d КГ · x%.2f) · %s %d М" % [
			str(ct.get("title", "Груз")).to_upper(),
			int(ct.get("weight_kg", 0)),
			spd_mult,
			str(ct.get("destination_name", "База")).to_upper(),
			dist_m
		]
		contract_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62, 0.90))
		contract_label.show()
	else:
		contract_label.hide()

func _on_caravan_destroyed() -> void:
	if caravan_label:
		caravan_label.text = "КАРАВАН УНИЧТОЖЕН!"
	death_overlay.show()

func _on_caravan_respawned() -> void:
	death_overlay.hide()

# =========================================================================
# МИНИМАЛИСТИЧНЫЙ КОМПАС НАВИГАЦИИ БЕЗ РАМОК
# =========================================================================
func _build_compass() -> void:
	compass_panel = PanelContainer.new()
	compass_panel.name = "CompassPanel"
	compass_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass_panel.offset_left = -200.0
	compass_panel.offset_top = 8.0
	compass_panel.offset_right = 200.0
	compass_panel.offset_bottom = 46.0
	compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_panel.add_theme_stylebox_override("panel", _make_frameless_style())

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_panel.add_child(vbox)

	compass_tape = Control.new()
	compass_tape.name = "CompassTape"
	compass_tape.custom_minimum_size = Vector2(380.0, 22.0)
	compass_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_tape.draw.connect(_draw_compass)
	vbox.add_child(compass_tape)

	compass_caravan_label = Label.new()
	compass_caravan_label.name = "CompassCaravanLabel"
	compass_caravan_label.text = "КАРАВАН"
	compass_caravan_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_caravan_label.add_theme_font_size_override("font_size", 10)
	compass_caravan_label.add_theme_color_override("font_color", Color(0.95, 0.84, 0.45, 0.88))
	_apply_text_shadow(compass_caravan_label, 1, 0.88)
	vbox.add_child(compass_caravan_label)

	add_child(compass_panel)

func _update_compass(delta: float) -> void:
	if not compass_panel:
		return

	compass_pulse_timer += delta
	if _caravan_hurt_timer > 0.0:
		_caravan_hurt_timer = maxf(0.0, _caravan_hurt_timer - delta)

	if caravan_ref == null or not is_instance_valid(caravan_ref):
		caravan_ref = get_tree().get_first_node_in_group("caravan") as Node3D

	var caravan_str: String = "КАРАВАН · ПОИСК"
	var caravan_text_color: Color = Color(0.95, 0.84, 0.45, 0.90)

	if caravan_ref and is_instance_valid(caravan_ref) and play_char:
		var to_c: Vector3 = caravan_ref.global_position - play_char.global_position
		to_c.y = 0.0
		var dist: float = to_c.length()

		if _caravan_hurt_timer > 0.0:
			caravan_str = "КАРАВАН ПОД АТАКОЙ · %d М" % int(dist)
			caravan_text_color = Color(1.0, 0.28, 0.22, 1.0)
		elif _is_caravan_blocked:
			caravan_str = "ЗАВАЛ НА ПУТИ · %d М" % int(dist)
			caravan_text_color = Color(1.0, 0.50, 0.22, 1.0)
		elif dist < 4.5:
			caravan_str = "В КАРАВАНЕ"
			caravan_text_color = Color(0.50, 0.94, 0.56, 0.92)
		else:
			caravan_str = "КАРАВАН · %d М" % int(dist)
			caravan_text_color = Color(0.95, 0.84, 0.45, 0.88)

	# Поиск других игроков (напарников)
	var nearest_mate_dist: float = -1.0
	if play_char:
		var all_players: Array = get_tree().get_nodes_in_group("player")
		for p in all_players:
			if p != play_char and is_instance_valid(p) and p is Node3D and not (p.get("is_dead") == true):
				var to_m: Vector3 = (p as Node3D).global_position - play_char.global_position
				to_m.y = 0.0
				var m_dist: float = to_m.length()
				if nearest_mate_dist < 0.0 or m_dist < nearest_mate_dist:
					nearest_mate_dist = m_dist

	if compass_caravan_label:
		if nearest_mate_dist >= 0.0:
			compass_caravan_label.text = "%s  ·  НАПАРНИК %d М" % [caravan_str, int(nearest_mate_dist)]
		else:
			compass_caravan_label.text = caravan_str
		compass_caravan_label.add_theme_color_override("font_color", caravan_text_color)

	if compass_tape:
		compass_tape.queue_redraw()

func _draw_compass() -> void:
	if not compass_tape or not play_char or not play_char.cam:
		return

	var w: float = compass_tape.size.x
	var h: float = compass_tape.size.y
	var cx: float = w * 0.5

	var cam_fwd: Vector3 = -play_char.cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001:
		cam_fwd = Vector3(0.0, 0.0, -1.0)
	cam_fwd = cam_fwd.normalized()

	var cam_yaw_rad: float = atan2(cam_fwd.x, -cam_fwd.z)
	var cam_yaw_deg: float = wrapf(rad_to_deg(cam_yaw_rad), 0.0, 360.0)

	var fov_deg: float = 120.0
	var pixels_per_deg: float = w / fov_deg

	# Тонкая линия с плавным затуханием к краям
	var segs: int = 16
	for si in range(segs):
		var x0: float = 10.0 + (w - 20.0) * (float(si) / float(segs))
		var x1: float = 10.0 + (w - 20.0) * (float(si + 1) / float(segs))
		var mid_x: float = (x0 + x1) * 0.5
		var edge_a: float = clampf(1.0 - absf(mid_x - cx) / (w * 0.46), 0.0, 1.0)
		compass_tape.draw_line(Vector2(x0, h - 3.0), Vector2(x1, h - 3.0), Color(0.92, 0.88, 0.78, 0.28 * edge_a), 1.0)

	var font: Font = compass_tape.get_theme_default_font()
	var font_size: int = 10

	var start_deg: int = int(floor((cam_yaw_deg - 60.0) / 15.0)) * 15
	var end_deg: int = int(ceil((cam_yaw_deg + 60.0) / 15.0)) * 15

	for d_deg in range(start_deg, end_deg + 1, 15):
		var diff: float = float(d_deg) - cam_yaw_deg
		var x: float = cx + diff * pixels_per_deg
		if x < 8.0 or x > w - 8.0:
			continue

		var edge_fade: float = clampf(1.0 - absf(x - cx) / (w * 0.46), 0.0, 1.0)
		var norm_deg: int = int(round(wrapf(float(d_deg), 0.0, 360.0))) % 360
		var is_cardinal: bool = (norm_deg % 90 == 0)
		var is_subcardinal: bool = (norm_deg % 45 == 0) and not is_cardinal

		var tick_h: float = 7.0 if is_cardinal else (4.5 if is_subcardinal else 2.5)
		var tick_col := Color(0.95, 0.88, 0.65, 0.78 * edge_fade) if is_cardinal else Color(0.80, 0.76, 0.68, 0.42 * edge_fade)
		compass_tape.draw_line(Vector2(x, h - 3.0), Vector2(x, h - 3.0 - tick_h), tick_col, 1.2 if is_cardinal else 1.0)

		var label_str: String = ""
		match norm_deg:
			0:   label_str = "С"
			45:  label_str = "СВ"
			90:  label_str = "В"
			135: label_str = "ЮВ"
			180: label_str = "Ю"
			225: label_str = "ЮЗ"
			270: label_str = "З"
			315: label_str = "СЗ"

		if not label_str.is_empty() and font:
			var col := Color(0.98, 0.82, 0.35, edge_fade) if norm_deg == 0 else Color(0.94, 0.92, 0.86, 0.88 * edge_fade)
			var str_sz := font.get_string_size(label_str, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			compass_tape.draw_string(font, Vector2(x - str_sz.x * 0.5 + 1.0, 12.0), label_str, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color(0.0, 0.0, 0.0, 0.75 * edge_fade))
			compass_tape.draw_string(font, Vector2(x - str_sz.x * 0.5, 11.0), label_str, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, col)

	# Центральный тонкий визир (треугольник сверху)
	var arrow_pts := PackedVector2Array([
		Vector2(cx - 4.0, 0.0),
		Vector2(cx + 4.0, 0.0),
		Vector2(cx, 5.0)
	])
	compass_tape.draw_colored_polygon(arrow_pts, Color(0.98, 0.84, 0.32, 0.95))

	# 1. Геометрический ромб-маркер Каравана на компасе
	if caravan_ref and is_instance_valid(caravan_ref):
		var to_c: Vector3 = caravan_ref.global_position - play_char.global_position
		to_c.y = 0.0
		if to_c.length_squared() > 0.001:
			var c_fwd := to_c.normalized()
			var c_yaw_rad: float = atan2(c_fwd.x, -c_fwd.z)
			var c_diff_deg: float = wrapf(rad_to_deg(c_yaw_rad - cam_yaw_rad), -180.0, 180.0)

			var marker_col := Color(0.98, 0.80, 0.24, 1.0)
			if _is_caravan_blocked or _caravan_hurt_timer > 0.0:
				var pulse: float = 0.5 + 0.5 * sin(compass_pulse_timer * 9.0)
				marker_col = Color(1.0, 0.20, 0.14).lerp(Color(1.0, 0.85, 0.25), pulse)

			if abs(c_diff_deg) <= 56.0:
				var mx: float = cx + c_diff_deg * pixels_per_deg
				var my: float = h - 9.0
				var diamond := PackedVector2Array([
					Vector2(mx, my - 5.0),
					Vector2(mx + 4.5, my),
					Vector2(mx, my + 5.0),
					Vector2(mx - 4.5, my),
				])
				compass_tape.draw_colored_polygon(diamond, marker_col)
			elif c_diff_deg < -56.0:
				var l_tri := PackedVector2Array([Vector2(6.0, h - 9.0), Vector2(12.0, h - 13.0), Vector2(12.0, h - 5.0)])
				compass_tape.draw_colored_polygon(l_tri, marker_col)
			else:
				var r_tri := PackedVector2Array([Vector2(w - 6.0, h - 9.0), Vector2(w - 12.0, h - 13.0), Vector2(w - 12.0, h - 5.0)])
				compass_tape.draw_colored_polygon(r_tri, marker_col)

	# 2. Геометрический маркер напарников (бирюзовый треугольник)
	var all_players: Array = get_tree().get_nodes_in_group("player")
	for p in all_players:
		if p != play_char and is_instance_valid(p) and p is Node3D and not (p.get("is_dead") == true):
			var mate := p as Node3D
			var to_m: Vector3 = mate.global_position - play_char.global_position
			to_m.y = 0.0
			if to_m.length_squared() > 0.001:
				var m_fwd := to_m.normalized()
				var m_yaw_rad: float = atan2(m_fwd.x, -m_fwd.z)
				var m_diff_deg: float = wrapf(rad_to_deg(m_yaw_rad - cam_yaw_rad), -180.0, 180.0)
				var mate_col := Color(0.30, 0.92, 1.0, 0.95)

				if abs(m_diff_deg) <= 56.0:
					var mx: float = cx + m_diff_deg * pixels_per_deg
					var m_tri := PackedVector2Array([Vector2(mx, h - 14.0), Vector2(mx + 4.0, h - 6.0), Vector2(mx - 4.0, h - 6.0)])
					compass_tape.draw_colored_polygon(m_tri, mate_col)
				elif m_diff_deg < -56.0:
					var lm_tri := PackedVector2Array([Vector2(16.0, h - 9.0), Vector2(21.0, h - 12.0), Vector2(21.0, h - 6.0)])
					compass_tape.draw_colored_polygon(lm_tri, mate_col)
				else:
					var rm_tri := PackedVector2Array([Vector2(w - 16.0, h - 9.0), Vector2(w - 21.0, h - 12.0), Vector2(w - 21.0, h - 6.0)])
					compass_tape.draw_colored_polygon(rm_tri, mate_col)


func _init_blood_textures() -> void:
	_blood_textures.clear()
	for pattern: int in range(5):
		var size: int = 64
		var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.0, 0.0, 0.0, 0.0))
		var center := Vector2(32.0, 32.0)
		var base_radius: float = randf_range(11.0, 16.0)

		# Основное неровное органическое пятно крови
		for y: int in range(size):
			for x: int in range(size):
				var pos := Vector2(float(x), float(y))
				var d: float = pos.distance_to(center)
				var angle: float = (pos - center).angle()
				var noise_r: float = base_radius * (1.0 + 0.35 * sin(angle * 5.0 + float(pattern)) + 0.22 * cos(angle * 3.0))
				if d <= noise_r:
					var edge_alpha: float = clampf((noise_r - d) / 2.5, 0.0, 1.0)
					var col := Color(randf_range(0.32, 0.52), 0.012, 0.018, edge_alpha * 0.94)
					img.set_pixel(x, y, col)

		# Стекающая вниз струйка капли (на некоторых текстурах)
		if pattern % 2 == 1:
			var drip_len: int = randi_range(14, 24)
			var drip_w: float = 2.8
			for dy: int in range(drip_len):
				var py: int = clampi(int(center.y) + int(base_radius * 0.5) + dy, 0, size - 1)
				var px_center: int = int(center.x) + int(sin(float(dy) * 0.45) * 2.0)
				for dx: int in range(-int(drip_w), int(drip_w) + 1):
					var px: int = clampi(px_center + dx, 0, size - 1)
					var d_tail: float = absf(float(dx)) / drip_w
					if d_tail <= 1.0:
						var a: float = (1.0 - d_tail) * (1.0 - (float(dy) / float(drip_len)) * 0.45)
						img.set_pixel(px, py, Color(0.38, 0.012, 0.018, a * 0.92))

		# Мелкие сателлитные брызги вокруг
		for s: int in range(6):
			var sat_angle: float = randf() * TAU
			var sat_dist: float = base_radius + randf_range(5.0, 13.0)
			var sat_pos: Vector2 = center + Vector2(cos(sat_angle), sin(sat_angle)) * sat_dist
			var sat_r: float = randf_range(1.4, 3.2)
			for sy: int in range(maxi(0, int(sat_pos.y - sat_r)), mini(size, int(sat_pos.y + sat_r + 1))):
				for sx: int in range(maxi(0, int(sat_pos.x - sat_r)), mini(size, int(sat_pos.x + sat_r + 1))):
					if Vector2(float(sx), float(sy)).distance_to(sat_pos) <= sat_r:
						img.set_pixel(sx, sy, Color(0.42, 0.01, 0.015, 0.90))

		_blood_textures.append(ImageTexture.create_from_image(img))

func add_screen_blood_splatter(count: int = 3) -> void:
	if not blood_overlay or _blood_textures.is_empty():
		return

	# Ограничение максимального количества брызг на экране
	if blood_overlay.get_child_count() > 22:
		var oldest: Node = blood_overlay.get_child(0)
		if oldest:
			oldest.queue_free()

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size == Vector2.ZERO:
		vp_size = Vector2(1280.0, 720.0)

	for i in range(count):
		var tex: ImageTexture = _blood_textures[randi() % _blood_textures.size()]
		var splat := TextureRect.new()
		splat.texture = tex
		splat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		splat.pivot_offset = Vector2(32.0, 32.0)
		splat.rotation = randf() * TAU

		var s: float = randf_range(1.0, 2.2)
		splat.scale = Vector2(s, s)

		# Расположение на экране: чаще ближе к центру и разлетается по сторонам
		var rx: float = randf_range(vp_size.x * 0.15, vp_size.x * 0.85)
		var ry: float = randf_range(vp_size.y * 0.15, vp_size.y * 0.85)
		splat.position = Vector2(rx, ry)

		splat.modulate = Color(1.0, 1.0, 1.0, randf_range(0.85, 1.0))
		blood_overlay.add_child(splat)

		# Плавное стекание капель вниз и постепенное высыхание / исчезновение
		var fade_time: float = randf_range(2.0, 3.4)
		var drip_offset: float = randf_range(18.0, 45.0)
		var tween: Tween = create_tween().set_parallel(true)
		tween.tween_property(splat, "modulate:a", 0.0, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(splat, "position:y", splat.position.y + drip_offset, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.chain().tween_callback(Callable(splat, "queue_free"))

func _on_flashlight_toggled(is_on: bool) -> void:
	if flashlight_label:
		if is_on:
			flashlight_label.text = "[F] СВЕТ ВКЛ"
			flashlight_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.35, 1.0))
		else:
			flashlight_label.text = "[F] СВЕТ"
			flashlight_label.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72, 0.78))

func _update_time_display() -> void:
	if time_label == null:
		return
	var scene_root: Node = get_tree().current_scene
	if scene_root and scene_root.has_method("get_clock_time"):
		var clock_str: String = scene_root.get_clock_time()
		var phase_name: String = scene_root.get_phase_name()
		var col: Color = Color(0.95, 0.88, 0.70)
		match phase_name:
			"ДЕНЬ":
				col = Color(0.96, 0.90, 0.72)
			"ЗАКАТ":
				col = Color(0.98, 0.52, 0.25)
			"НОЧЬ":
				col = Color(0.65, 0.80, 0.98)
			"РАССВЕТ":
				col = Color(0.96, 0.72, 0.48)
		time_label.text = "%s %s" % [clock_str, phase_name]
		time_label.add_theme_color_override("font_color", col)

# =========================================================================
# МЕНЮ ПАУЗЫ (ESC / F1 С ПОЛНОЙ ОСТАНОВКОЙ ВРЕМЕНИ В ОДИНОЧНОЙ ИГРЕ)
# =========================================================================
func _build_pause_menu() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.color = Color(0.04, 0.035, 0.03, 0.85)
	pause_overlay.hide()

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(center_box)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380.0, 360.0)

	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.08, 0.065, 0.05, 0.95)
	p_style.border_color = Color(0.90, 0.75, 0.35, 0.70)
	p_style.set_border_width_all(2)
	p_style.set_corner_radius_all(12)
	p_style.content_margin_left = 28.0
	p_style.content_margin_right = 28.0
	p_style.content_margin_top = 24.0
	p_style.content_margin_bottom = 24.0
	p_style.shadow_color = Color(0.0, 0.0, 0.0, 0.75)
	p_style.shadow_size = 16
	panel.add_theme_stylebox_override("panel", p_style)
	center_box.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	# Заголовок
	var title := Label.new()
	title.text = "⏸  ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(title)

	pause_status_label = Label.new()
	pause_status_label.text = "ОДИНОЧНАЯ ИГРА · ВРЕМЯ ОСТАНОВЛЕНО"
	pause_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_status_label.add_theme_font_size_override("font_size", 11)
	pause_status_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55, 0.95))
	vbox.add_child(pause_status_label)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	# Кнопка: Продолжить
	var resume_btn := _create_menu_button("▶  ПРОДОЛЖИТЬ  [ESC / F1]")
	resume_btn.pressed.connect(resume_game)
	vbox.add_child(resume_btn)

	# Кнопка: Полный экран
	var fs_btn := _create_menu_button("⛶  ПОЛНЫЙ ЭКРАН / ОКНО")
	fs_btn.pressed.connect(toggle_fullscreen)
	vbox.add_child(fs_btn)

	# Кнопка: Сетевое меню / Сервер
	var net_btn := _create_menu_button("🌐  СЕТЕВОЕ МЕНЮ / СЕРВЕР")
	net_btn.pressed.connect(open_network_lobby)
	vbox.add_child(net_btn)

	# Кнопка: Выход
	var quit_btn := _create_menu_button("✕  ВЫХОД ИЗ ИГРЫ", Color(1.0, 0.4, 0.35))
	quit_btn.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_btn)

	add_child(pause_overlay)

func _create_menu_button(btn_text: String, text_col: Color = Color(1.0, 0.95, 0.85)) -> Button:
	var btn := Button.new()
	btn.text = btn_text
	btn.custom_minimum_size = Vector2(0.0, 42.0)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.4))
	btn.focus_mode = Control.FOCUS_NONE

	var normal_s := StyleBoxFlat.new()
	normal_s.bg_color = Color(0.14, 0.12, 0.10, 0.9)
	normal_s.border_color = Color(0.55, 0.45, 0.25, 0.5)
	normal_s.set_border_width_all(1)
	normal_s.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", normal_s)

	var hover_s := StyleBoxFlat.new()
	hover_s.bg_color = Color(0.24, 0.19, 0.14, 0.95)
	hover_s.border_color = Color(0.95, 0.80, 0.35, 0.9)
	hover_s.set_border_width_all(1)
	hover_s.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("hover", hover_s)

	var press_s := StyleBoxFlat.new()
	press_s.bg_color = Color(0.32, 0.25, 0.18, 1.0)
	press_s.border_color = Color(1.0, 0.88, 0.4, 1.0)
	press_s.set_border_width_all(1)
	press_s.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("pressed", press_s)

	return btn

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var cm := get_tree().get_first_node_in_group("cutscene_manager")
		if cm and cm.has_method("is_playing") and cm.is_playing():
			return
		if event.keycode == KEY_ESCAPE and camp_dialogue_ui and camp_dialogue_ui.visible:
			camp_dialogue_ui.close_ui()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_F1:
			toggle_pause()
			get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	if pause_overlay and pause_overlay.visible:
		resume_game()
	else:
		open_pause_menu()

func open_pause_menu() -> void:
	if not pause_overlay:
		return

	var is_singleplayer: bool = (not multiplayer.has_multiplayer_peer()) or (multiplayer.get_peers().is_empty())
	if is_singleplayer:
		get_tree().paused = true
		if pause_status_label:
			pause_status_label.text = "ОДИНОЧНАЯ ИГРА · ВРЕМЯ ОСТАНОВЛЕНО"
			pause_status_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5, 0.95))
	else:
		if pause_status_label:
			pause_status_label.text = "СЕТЕВАЯ ИГРА · МИР НЕ ОСТАНАВЛИВАЕТСЯ"
			pause_status_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.3, 0.95))

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	pause_overlay.show()

func resume_game() -> void:
	if pause_overlay:
		pause_overlay.hide()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func open_network_lobby() -> void:
	resume_game()
	var net_menu = get_tree().current_scene.find_child("NetworkMenu", true, false)
	if net_menu:
		var p = net_menu.get_node_or_null("Panel")
		if p:
			p.show()
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

# =========================================================================
# ЭТАП 5: РАДИОХРОНИКА, ПОЛОСА БОССА И ИТОГИ РЕЙСА
# =========================================================================
func _build_stage5_ui() -> void:
	# 1. Радиопередача / Датапад хроники (слева вверху)
	radio_panel = PanelContainer.new()
	radio_panel.name = "RadioChroniclePanel"
	radio_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	radio_panel.offset_left = 22.0
	radio_panel.offset_top = 88.0
	radio_panel.offset_right = 430.0
	radio_panel.offset_bottom = 178.0
	radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_panel.modulate.a = 0.0
	radio_panel.hide()
	var r_style := StyleBoxFlat.new()
	r_style.bg_color = Color(0.04, 0.05, 0.06, 0.82)
	r_style.border_color = Color(0.35, 0.90, 1.0, 0.85)
	r_style.border_width_left = 3
	r_style.border_width_top = 1
	r_style.border_width_right = 1
	r_style.border_width_bottom = 1
	r_style.content_margin_left = 12.0
	r_style.content_margin_right = 12.0
	r_style.content_margin_top = 8.0
	r_style.content_margin_bottom = 8.0
	radio_panel.add_theme_stylebox_override("panel", r_style)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 4)
	r_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_panel.add_child(r_vbox)

	radio_callsign_label = Label.new()
	radio_callsign_label.add_theme_font_size_override("font_size", 11)
	radio_callsign_label.add_theme_color_override("font_color", Color(0.35, 0.92, 1.0))
	_apply_text_shadow(radio_callsign_label, 1, 0.9)
	r_vbox.add_child(radio_callsign_label)

	radio_body_label = Label.new()
	radio_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radio_body_label.custom_minimum_size = Vector2(380.0, 0.0)
	radio_body_label.add_theme_font_size_override("font_size", 12)
	radio_body_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	_apply_text_shadow(radio_body_label, 1, 0.9)
	r_vbox.add_child(radio_body_label)
	add_child(radio_panel)

	# 2. Полоса здоровья мини-босса «Последний Джаггернаут»
	boss_bar_panel = PanelContainer.new()
	boss_bar_panel.name = "BossHealthPanel"
	boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar_panel.offset_left = -190.0
	boss_bar_panel.offset_top = 92.0
	boss_bar_panel.offset_right = 190.0
	boss_bar_panel.offset_bottom = 132.0
	boss_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_panel.hide()
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.08, 0.03, 0.03, 0.78)
	b_style.border_color = Color(1.0, 0.28, 0.14, 0.85)
	b_style.set_border_width_all(1)
	b_style.content_margin_left = 10.0
	b_style.content_margin_right = 10.0
	b_style.content_margin_top = 5.0
	b_style.content_margin_bottom = 5.0
	boss_bar_panel.add_theme_stylebox_override("panel", b_style)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 3)
	b_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_panel.add_child(b_vbox)

	var b_top := HBoxContainer.new()
	b_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_name_label = Label.new()
	boss_name_label.text = "ПОСЛЕДНИЙ ДЖАГГЕРНАУТ"
	boss_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_name_label.add_theme_font_size_override("font_size", 11)
	boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.22))
	_apply_text_shadow(boss_name_label, 1, 0.9)
	b_top.add_child(boss_name_label)

	boss_hp_text = Label.new()
	boss_hp_text.text = "560 / 560"
	boss_hp_text.add_theme_font_size_override("font_size", 11)
	boss_hp_text.add_theme_color_override("font_color", Color(0.95, 0.85, 0.80))
	_apply_text_shadow(boss_hp_text, 1, 0.9)
	b_top.add_child(boss_hp_text)
	b_vbox.add_child(b_top)

	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.show_percentage = false
	boss_hp_bar.custom_minimum_size = Vector2(360.0, 7.0)
	var b_bg := StyleBoxFlat.new()
	b_bg.bg_color = Color(0.15, 0.05, 0.05, 0.75)
	var b_fill := StyleBoxFlat.new()
	b_fill.bg_color = Color(0.98, 0.22, 0.12, 0.95)
	boss_hp_bar.add_theme_stylebox_override("background", b_bg)
	boss_hp_bar.add_theme_stylebox_override("fill", b_fill)
	b_vbox.add_child(boss_hp_bar)
	add_child(boss_bar_panel)

	# 3. Кинематографическая рамка (letterbox) и субтитры катсцен
	cutscene_layer = Control.new()
	cutscene_layer.name = "CutsceneOverlay"
	cutscene_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cutscene_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_layer.hide()

	cutscene_fade_rect = ColorRect.new()
	cutscene_fade_rect.name = "CutsceneFade"
	cutscene_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cutscene_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	cutscene_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_layer.add_child(cutscene_fade_rect)

	cutscene_top_bar = ColorRect.new()
	cutscene_top_bar.anchor_left = 0.0
	cutscene_top_bar.anchor_top = 0.0
	cutscene_top_bar.anchor_right = 1.0
	cutscene_top_bar.anchor_bottom = 0.11
	cutscene_top_bar.color = Color(0.02, 0.02, 0.02, 0.96)
	cutscene_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_layer.add_child(cutscene_top_bar)

	var top_line := ColorRect.new()
	top_line.anchor_left = 0.0
	top_line.anchor_top = 1.0
	top_line.anchor_right = 1.0
	top_line.anchor_bottom = 1.0
	top_line.offset_top = -1.5
	top_line.color = Color(0.88, 0.68, 0.30, 0.50)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_top_bar.add_child(top_line)

	cutscene_bottom_bar = ColorRect.new()
	cutscene_bottom_bar.anchor_left = 0.0
	cutscene_bottom_bar.anchor_top = 0.80
	cutscene_bottom_bar.anchor_right = 1.0
	cutscene_bottom_bar.anchor_bottom = 1.0
	cutscene_bottom_bar.color = Color(0.02, 0.02, 0.02, 0.96)
	cutscene_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_layer.add_child(cutscene_bottom_bar)

	var bot_line := ColorRect.new()
	bot_line.anchor_left = 0.0
	bot_line.anchor_top = 0.0
	bot_line.anchor_right = 1.0
	bot_line.anchor_bottom = 0.0
	bot_line.offset_bottom = 2.0
	bot_line.color = Color(0.88, 0.68, 0.30, 0.35)
	bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_bottom_bar.add_child(bot_line)

	cutscene_progress_bar = ColorRect.new()
	cutscene_progress_bar.anchor_left = 0.0
	cutscene_progress_bar.anchor_top = 0.0
	cutscene_progress_bar.anchor_right = 0.0
	cutscene_progress_bar.anchor_bottom = 0.0
	cutscene_progress_bar.offset_bottom = 2.5
	cutscene_progress_bar.color = Color(0.98, 0.78, 0.28, 0.95)
	cutscene_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_bottom_bar.add_child(cutscene_progress_bar)

	var c_vbox := VBoxContainer.new()
	c_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c_vbox.offset_left = 90.0
	c_vbox.offset_right = -90.0
	c_vbox.offset_top = 10.0
	c_vbox.offset_bottom = -28.0
	c_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	c_vbox.add_theme_constant_override("separation", 4)
	c_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_bottom_bar.add_child(c_vbox)

	cutscene_title_lbl = Label.new()
	cutscene_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cutscene_title_lbl.add_theme_font_size_override("font_size", 15)
	cutscene_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.32))
	_apply_text_shadow(cutscene_title_lbl, 1, 0.95)
	c_vbox.add_child(cutscene_title_lbl)

	cutscene_speaker_lbl = Label.new()
	cutscene_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cutscene_speaker_lbl.add_theme_font_size_override("font_size", 13)
	cutscene_speaker_lbl.add_theme_color_override("font_color", Color(0.40, 0.92, 1.0))
	_apply_text_shadow(cutscene_speaker_lbl, 1, 0.95)
	c_vbox.add_child(cutscene_speaker_lbl)

	cutscene_sub_lbl = Label.new()
	cutscene_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cutscene_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cutscene_sub_lbl.add_theme_font_size_override("font_size", 16)
	cutscene_sub_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	_apply_text_shadow(cutscene_sub_lbl, 1, 0.95)
	c_vbox.add_child(cutscene_sub_lbl)

	cutscene_shot_lbl = Label.new()
	cutscene_shot_lbl.text = ""
	cutscene_shot_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cutscene_shot_lbl.offset_left = 22.0
	cutscene_shot_lbl.offset_top = -28.0
	cutscene_shot_lbl.offset_right = 200.0
	cutscene_shot_lbl.offset_bottom = -8.0
	cutscene_shot_lbl.add_theme_font_size_override("font_size", 11)
	cutscene_shot_lbl.add_theme_color_override("font_color", Color(0.85, 0.76, 0.55, 0.85))
	cutscene_shot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_bottom_bar.add_child(cutscene_shot_lbl)

	cutscene_skip_lbl = Label.new()
	cutscene_skip_lbl.text = "[ПРОБЕЛ] СЛЕД. КАДР  ·  [ESC] ПРОПУСТИТЬ ВСЁ"
	cutscene_skip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cutscene_skip_lbl.offset_left = -380.0
	cutscene_skip_lbl.offset_top = -28.0
	cutscene_skip_lbl.offset_right = -20.0
	cutscene_skip_lbl.offset_bottom = -8.0
	cutscene_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cutscene_skip_lbl.add_theme_font_size_override("font_size", 11)
	cutscene_skip_lbl.add_theme_color_override("font_color", Color(0.75, 0.72, 0.65, 0.85))
	cutscene_skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_bottom_bar.add_child(cutscene_skip_lbl)
	add_child(cutscene_layer)

	# 4. Компактная плашка текущей сюжетной цели (сверху слева)
	story_obj_panel = PanelContainer.new()
	story_obj_panel.name = "StoryObjectivePanel"
	story_obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	story_obj_panel.offset_left = 18.0
	story_obj_panel.offset_top = 18.0
	story_obj_panel.offset_right = 370.0
	story_obj_panel.offset_bottom = 78.0
	var so_style := StyleBoxFlat.new()
	so_style.bg_color = Color(0.05, 0.045, 0.04, 0.72)
	so_style.border_width_left = 3
	so_style.border_color = Color(0.92, 0.70, 0.25, 0.90)
	so_style.corner_radius_top_right = 4
	so_style.corner_radius_bottom_right = 4
	so_style.content_margin_left = 10
	so_style.content_margin_right = 10
	so_style.content_margin_top = 6
	so_style.content_margin_bottom = 6
	story_obj_panel.add_theme_stylebox_override("panel", so_style)
	var so_vbox := VBoxContainer.new()
	so_vbox.add_theme_constant_override("separation", 2)
	so_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_obj_panel.add_child(so_vbox)
	story_act_label = Label.new()
	story_act_label.text = "АКТ I // ЗОЛОТЫЕ ДЮНЫ"
	story_act_label.add_theme_font_size_override("font_size", 11)
	story_act_label.add_theme_color_override("font_color", Color(0.98, 0.78, 0.30))
	_apply_text_shadow(story_act_label, 1, 0.9)
	so_vbox.add_child(story_act_label)
	story_obj_label = Label.new()
	story_obj_label.text = "Сопроводи груз «ТИШИНА-0» к Аванпосту"
	story_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_obj_label.add_theme_font_size_override("font_size", 12)
	story_obj_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.85))
	_apply_text_shadow(story_obj_label, 1, 0.9)
	so_vbox.add_child(story_obj_label)
	add_child(story_obj_panel)

	# 5. Кинематографичный баннер смены акта (центр сверху)
	chapter_banner_panel = PanelContainer.new()
	chapter_banner_panel.name = "ChapterBannerPanel"
	chapter_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	chapter_banner_panel.offset_left = -260.0
	chapter_banner_panel.offset_top = 128.0
	chapter_banner_panel.offset_right = 260.0
	chapter_banner_panel.offset_bottom = 204.0
	var cb_style := StyleBoxFlat.new()
	cb_style.bg_color = Color(0.04, 0.035, 0.03, 0.88)
	cb_style.border_width_top = 2
	cb_style.border_width_bottom = 2
	cb_style.border_color = Color(0.96, 0.72, 0.24, 0.95)
	cb_style.content_margin_left = 18
	cb_style.content_margin_right = 18
	cb_style.content_margin_top = 10
	cb_style.content_margin_bottom = 10
	chapter_banner_panel.add_theme_stylebox_override("panel", cb_style)
	var cb_vbox := VBoxContainer.new()
	cb_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cb_vbox.add_theme_constant_override("separation", 3)
	cb_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_banner_panel.add_child(cb_vbox)
	chapter_title_lbl = Label.new()
	chapter_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chapter_title_lbl.add_theme_font_size_override("font_size", 18)
	chapter_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.30))
	_apply_text_shadow(chapter_title_lbl, 2, 0.95)
	cb_vbox.add_child(chapter_title_lbl)
	chapter_sub_lbl = Label.new()
	chapter_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chapter_sub_lbl.add_theme_font_size_override("font_size", 13)
	chapter_sub_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
	_apply_text_shadow(chapter_sub_lbl, 1, 0.9)
	cb_vbox.add_child(chapter_sub_lbl)
	chapter_banner_panel.hide()
	add_child(chapter_banner_panel)

func show_radio_transmission(callsign: String, text: String, accent: Color = Color(0.35, 0.90, 1.0)) -> void:
	if not radio_panel:
		return
	var st := radio_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if st:
		st.border_color = accent
	radio_callsign_label.text = "📡 " + callsign
	radio_callsign_label.add_theme_color_override("font_color", accent)
	radio_body_label.text = text
	radio_panel.show()
	if _radio_tween and _radio_tween.is_valid():
		_radio_tween.kill()
	radio_panel.modulate.a = 0.0
	_radio_tween = create_tween()
	_radio_tween.tween_property(radio_panel, "modulate:a", 1.0, 0.22)
	_radio_tween.tween_interval(6.5)
	_radio_tween.tween_property(radio_panel, "modulate:a", 0.0, 0.45)
	_radio_tween.tween_callback(radio_panel.hide)

func show_datapad_entry(title: String, text: String, collected: int, total: int) -> void:
	show_radio_transmission("АРХИВ ВОЙНЫ [%d/%d] // %s (+12 🪙)" % [collected, total, title], text, Color(0.98, 0.80, 0.28))

func update_story_objective(act_title: String, obj_text: String) -> void:
	if story_act_label:
		story_act_label.text = act_title
	if story_obj_label:
		story_obj_label.text = obj_text

func show_chapter_banner(act_title: String, subtitle: String) -> void:
	if not chapter_banner_panel:
		return
	if chapter_title_lbl:
		chapter_title_lbl.text = act_title
	if chapter_sub_lbl:
		chapter_sub_lbl.text = subtitle
	chapter_banner_panel.show()
	if _chapter_tween and _chapter_tween.is_valid():
		_chapter_tween.kill()
	chapter_banner_panel.modulate.a = 0.0
	_chapter_tween = create_tween()
	_chapter_tween.tween_property(chapter_banner_panel, "modulate:a", 1.0, 0.30)
	_chapter_tween.tween_interval(3.4)
	_chapter_tween.tween_property(chapter_banner_panel, "modulate:a", 0.0, 0.45)
	_chapter_tween.tween_callback(chapter_banner_panel.hide)

func update_boss_bar(boss_name: String, hp: int, max_hp: int) -> void:
	if not boss_bar_panel:
		return
	boss_name_label.text = "☠ " + boss_name
	boss_hp_bar.max_value = float(maxi(1, max_hp))
	boss_hp_bar.value = float(maxi(0, hp))
	boss_hp_text.text = "%d / %d" % [maxi(0, hp), maxi(1, max_hp)]
	boss_bar_panel.show()

func hide_boss_bar() -> void:
	if boss_bar_panel:
		boss_bar_panel.hide()

func show_cutscene_overlay(title: String, subtitle: String, speaker: String = "", speaker_color: Color = Color(0.98, 0.78, 0.32)) -> void:
	if not cutscene_layer:
		return
	_cutscene_hidden_controls.clear()
	for node_ref in [health_panel, postapoc_ammo_hud, compass_panel, caravan_panel, contract_label, interact_box, dynamic_crosshair, courier_res_panel, boss_bar_panel, story_obj_panel]:
		if node_ref and is_instance_valid(node_ref) and node_ref is Control and (node_ref as Control).visible:
			(node_ref as Control).hide()
			_cutscene_hidden_controls.append(node_ref as Control)
	update_cutscene_text(title, subtitle, speaker, speaker_color, 0.0, "")
	cutscene_layer.show()
	pulse_cutscene_fade(0.90, 0.02, 0.32)

func update_cutscene_text(title: String, subtitle: String, speaker: String = "", speaker_color: Color = Color(0.98, 0.78, 0.32), progress: float = 0.0, shot_label: String = "") -> void:
	if cutscene_title_lbl:
		cutscene_title_lbl.text = title
		cutscene_title_lbl.visible = not title.is_empty()
	if cutscene_speaker_lbl:
		cutscene_speaker_lbl.text = speaker
		cutscene_speaker_lbl.visible = not speaker.is_empty()
		cutscene_speaker_lbl.add_theme_color_override("font_color", speaker_color)
	if cutscene_sub_lbl:
		cutscene_sub_lbl.text = subtitle
		cutscene_sub_lbl.visible = not subtitle.is_empty()
	if cutscene_progress_bar:
		cutscene_progress_bar.anchor_right = clampf(progress, 0.0, 1.0)
	if cutscene_shot_lbl:
		cutscene_shot_lbl.text = shot_label
		cutscene_shot_lbl.visible = not shot_label.is_empty()

func pulse_cutscene_fade(peak_alpha: float = 0.82, fade_in: float = 0.12, fade_out: float = 0.24) -> void:
	if not cutscene_fade_rect:
		return
	if _cutscene_fade_tween and _cutscene_fade_tween.is_valid():
		_cutscene_fade_tween.kill()
	_cutscene_fade_tween = create_tween()
	_cutscene_fade_tween.tween_property(cutscene_fade_rect, "color:a", peak_alpha, fade_in)
	_cutscene_fade_tween.tween_property(cutscene_fade_rect, "color:a", 0.0, fade_out)

func hide_cutscene_overlay() -> void:
	if cutscene_layer:
		cutscene_layer.hide()
	for c in _cutscene_hidden_controls:
		if c and is_instance_valid(c):
			c.show()
	_cutscene_hidden_controls.clear()

func show_route_summary(is_victory: bool, stats: Dictionary) -> void:
	if route_summary_overlay and is_instance_valid(route_summary_overlay):
		route_summary_overlay.queue_free()

	var is_singleplayer: bool = (not multiplayer.has_multiplayer_peer()) or (multiplayer.get_peers().is_empty())
	if is_singleplayer:
		get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	route_summary_overlay = ColorRect.new()
	route_summary_overlay.name = "RouteSummaryOverlay"
	route_summary_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	route_summary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	route_summary_overlay.color = Color(0.03, 0.035, 0.04, 0.88)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	route_summary_overlay.add_child(cc)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460.0, 400.0)
	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.07, 0.06, 0.05, 0.96)
	p_style.border_color = Color(0.40, 0.95, 0.55, 0.85) if is_victory else Color(0.95, 0.25, 0.20, 0.85)
	p_style.set_border_width_all(2)
	p_style.set_corner_radius_all(10)
	p_style.content_margin_left = 28.0
	p_style.content_margin_right = 28.0
	p_style.content_margin_top = 24.0
	p_style.content_margin_bottom = 24.0
	panel.add_theme_stylebox_override("panel", p_style)
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "ИТОГИ РЕЙСА: МАРШРУТ ПРОЙДЕН!" if is_victory else "ИТОГИ РЕЙСА: КАРАВАН ПОТЕРЯН"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color(0.42, 1.0, 0.55) if is_victory else Color(1.0, 0.35, 0.28))
	vb.add_child(hdr)

	var sub := Label.new()
	sub.text = "Форпост «Врата Тегерана» принял ваш груз!" if is_victory else "Пустыня и машины взяли своё на этот раз."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.85, 0.82, 0.76))
	vb.add_child(sub)

	var sec := int(stats.get("elapsed_sec", 0))
	var rows := [
		"Пройдено по тракту: %d м" % int(stats.get("distance_m", 0)),
		"Доставлено контрактов: %d" % int(stats.get("contracts", 0)),
		"Уничтожено киборгов: %d (хэдшотов: %d)" % [int(stats.get("kills", 0)), int(stats.get("headshots", 0))],
		"Сбито Джаггернаутов: %d" % int(stats.get("juggernauts", 0)),
		"Найдено датападов хроники: %d / 10" % int(stats.get("datapads", 0)),
		"Заработано динар: %d 🪙" % int(stats.get("dinars_earned", 0)),
		"Время рейса: %02d:%02d" % [sec / 60, sec % 60],
	]
	for r_txt in rows:
		var rl := Label.new()
		rl.text = "▸ " + r_txt
		rl.add_theme_font_size_override("font_size", 14)
		rl.add_theme_color_override("font_color", Color(0.94, 0.90, 0.80))
		vb.add_child(rl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	vb.add_child(btns)

	if is_victory:
		var btn_cont := Button.new()
		btn_cont.text = "ПРОДОЛЖИТЬ РЕЙС"
		btn_cont.custom_minimum_size = Vector2(180.0, 40.0)
		btn_cont.pressed.connect(func():
			if route_summary_overlay and is_instance_valid(route_summary_overlay):
				route_summary_overlay.queue_free()
				route_summary_overlay = null
			get_tree().paused = false
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		)
		btns.add_child(btn_cont)

	var btn_restart := Button.new()
	btn_restart.text = "НАЧАТЬ НОВЫЙ РЕЙС"
	btn_restart.custom_minimum_size = Vector2(190.0, 40.0)
	btn_restart.pressed.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	btns.add_child(btn_restart)
	add_child(route_summary_overlay)
	
	
	
	
	
	
