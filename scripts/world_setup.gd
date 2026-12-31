extends Node3D

# Настройка окружения пустыни: динамическая смена времени суток (День / Закат / Ночь / Рассвет),
# процедурное небо, солнце, луна, туман, bloom, SSAO и шейдер барханов песка.

const CutsceneManagerClass = preload("res://scripts/cutscene_manager.gd")
const StoryDirectorClass = preload("res://scripts/story_director.gd")

signal phase_changed(new_phase: String)
signal time_changed(time_norm: float, time_str: String, phase: String)
signal sandstorm_changed(intensity: float, active: bool)
signal sandstorm_warning()

# --- Настройки суточного цикла ---
@export var cycle_duration: float = 240.0   # Полный оборот суток в секундах (4 минуты)
@export var time_of_day: float = 0.28       # Старт в 06:45 (мягкий утренний свет)
@export var time_scale: float = 1.0         # Множитель скорости времени
@export var pause_time: bool = false        # Пауза течения времени

# --- Динамическая погода (песчаные бури) ---
@export var sandstorm_enabled: bool = true
var sandstorm_intensity: float = 0.0
var sandstorm_target: float = 0.0
var is_sandstorm: bool = false
var is_emp_haze: bool = false
var sandstorm_timer: float = 105.0
var sandstorm_duration: float = 0.0
var _storm_warned: bool = false

# Ссылки на окружение и светила
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var moon: DirectionalLight3D

var current_phase: String = "ДЕНЬ"
var _last_phase: String = ""
var _net_sync_timer: float = 0.0
var _wind_player: AudioStreamPlayer = null
var _creak_player: AudioStreamPlayer = null
var _creak_timer: float = 18.0

func _enter_tree() -> void:
	add_to_group("world_setup")

func _ready() -> void:
	TextureGen.preload_all_textures()
	_setup_environment()
	_setup_sun_and_moon()
	_setup_sand()
	_setup_desert_ambience()
	_update_lighting_and_sky()
	if get_node_or_null("CutsceneManager") == null:
		var cm := CutsceneManagerClass.new()
		cm.name = "CutsceneManager"
		add_child(cm)
	if get_node_or_null("StoryDirector") == null:
		var sd := StoryDirectorClass.new()
		sd.name = "StoryDirector"
		add_child(sd)
	call_deferred("_start_intro_cutscene_if_ready")

func _start_intro_cutscene_if_ready() -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree():
		return
	var cm := get_node_or_null("CutsceneManager")
	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if cm and caravan and cm.has_method("play_intro_cutscene"):
		cm.play_intro_cutscene(caravan)

func _process(delta: float) -> void:
	if not pause_time:
		time_of_day = fmod(time_of_day + (delta / cycle_duration) * time_scale, 1.0)
		if time_of_day < 0.0:
			time_of_day += 1.0

	_update_sandstorm(delta)
	_update_desert_ambience(delta)
	_update_lighting_and_sky()

	var new_phase := get_phase_name()
	if new_phase != _last_phase:
		_last_phase = new_phase
		current_phase = new_phase
		phase_changed.emit(new_phase)

	time_changed.emit(time_of_day, get_clock_time(), current_phase)

	# Сервер периодически синхронизирует время суток со всеми подключенными клиентами (каждые 2 сек)
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_net_sync_timer += delta
		if _net_sync_timer >= 2.0:
			_net_sync_timer = 0.0
			sync_time_of_day.rpc(time_of_day)

func send_full_sync_to_peer(peer_id: int) -> void:
	rpc_id(peer_id, "sync_full_time", time_of_day)
	rpc_id(peer_id, "sync_sandstorm_state", sandstorm_target, is_sandstorm)

@rpc("authority", "reliable")
func sync_full_time(server_time: float) -> void:
	time_of_day = server_time
	_update_lighting_and_sky()

@rpc("authority", "unreliable")
func sync_time_of_day(server_time: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		# Мягкая синхронизация времени суток
		time_of_day = server_time

@rpc("authority", "reliable")
func sync_sandstorm_state(target_val: float, active: bool) -> void:
	sandstorm_target = target_val
	is_sandstorm = active

@rpc("authority", "reliable")
func sync_sandstorm_warning() -> void:
	sandstorm_warning.emit()

func get_sandstorm_intensity() -> float:
	return sandstorm_intensity

func is_sandstorm_active() -> bool:
	return is_sandstorm or sandstorm_intensity > 0.1

func trigger_sandstorm(duration: float = 38.0) -> void:
	sandstorm_target = 1.0
	is_sandstorm = true
	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	var c_z: float = caravan.global_position.z if (caravan and is_instance_valid(caravan)) else 0.0
	is_emp_haze = (c_z < -900.0 and randf() < 0.35)
	sandstorm_duration = maxf(5.0, duration)
	_storm_warned = false
	if is_emp_haze:
		var radio := get_tree().get_first_node_in_group("radio_chronicle")
		if radio and radio.has_method("trigger_event_transmission"):
			radio.trigger_event_transmission("ЭМИ-АНОМАЛИЯ // СЕКТОР ЗАР-9", "Фиксируется красная ЭМИ-мгла! Сквозь помехи не видно и десяти шагов.", Color(1.0, 0.30, 0.18))
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		sync_sandstorm_state.rpc(sandstorm_target, is_sandstorm)

func _update_sandstorm(delta: float) -> void:
	var is_authority := (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if is_authority and sandstorm_enabled and not pause_time:
		var caravan := get_tree().get_first_node_in_group("caravan")
		var in_camp: bool = (caravan != null and is_instance_valid(caravan) and caravan.get("is_in_camp") == true)

		if is_sandstorm:
			sandstorm_duration -= delta
			sandstorm_target = 0.2 if in_camp else 1.0
			if sandstorm_duration <= 0.0:
				is_sandstorm = false
				is_emp_haze = false
				sandstorm_target = 0.0
				sandstorm_timer = randf_range(135.0, 195.0)
				_storm_warned = false
				if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
					sync_sandstorm_state.rpc(sandstorm_target, is_sandstorm)
		elif not in_camp:
			sandstorm_timer -= delta
			if sandstorm_timer <= 8.0 and not _storm_warned:
				_storm_warned = true
				sandstorm_warning.emit()
				if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
					sync_sandstorm_warning.rpc()
			if sandstorm_timer <= 0.0:
				trigger_sandstorm(randf_range(34.0, 46.0))

	var prev_i := sandstorm_intensity
	sandstorm_intensity = move_toward(sandstorm_intensity, sandstorm_target, delta * 0.14)
	if absf(sandstorm_intensity - prev_i) > 0.001:
		sandstorm_changed.emit(sandstorm_intensity, is_sandstorm)

func _setup_desert_ambience() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var wind_res: AudioStream = SfxBank.get_loop("desert_eerie_wind")
	if wind_res == null and ResourceLoader.exists("res://assets/audio/sfx_desert_wind_loop.wav"):
		wind_res = load("res://assets/audio/sfx_desert_wind_loop.wav") as AudioStream
	elif wind_res == null and ResourceLoader.exists("res://assets/audio/sand_wind_howl.wav"):
		wind_res = load("res://assets/audio/sand_wind_howl.wav") as AudioStream
	if wind_res is AudioStreamWAV:
		var wav := wind_res as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / 2)
	if wind_res:
		_wind_player = AudioStreamPlayer.new()
		_wind_player.name = "DesertWindAmbience"
		_wind_player.stream = wind_res
		_wind_player.bus = "Master"
		_wind_player.volume_db = -21.0
		add_child(_wind_player)
		_wind_player.play()

	_creak_player = AudioStreamPlayer.new()
	_creak_player.name = "DesertDistantCreak"
	_creak_player.bus = "Master"
	_creak_player.volume_db = -23.0
	add_child(_creak_player)

func _update_desert_ambience(delta: float) -> void:
	if _wind_player and is_instance_valid(_wind_player):
		var target_db: float = lerpf(-21.0, -6.5, sandstorm_intensity)
		_wind_player.volume_db = lerpf(_wind_player.volume_db, target_db, minf(1.0, delta * 2.5))
		_wind_player.pitch_scale = lerpf(0.92, 1.16, sandstorm_intensity)
	if _creak_player and is_instance_valid(_creak_player):
		_creak_timer -= delta
		if _creak_timer <= 0.0:
			_creak_timer = randf_range(20.0, 42.0)
			if not _creak_player.playing:
				var dist_key := "desert_distant" if randf() < 0.65 else "metal_scrape"
				var dist_snd := SfxBank.pick(dist_key)
				if dist_snd:
					_creak_player.stream = dist_snd
					_creak_player.pitch_scale = randf_range(0.68, 0.95)
					_creak_player.volume_db = randf_range(-24.0, -18.0)
					_creak_player.play()

# =====================================================================
# ПУБЛИЧНЫЕ МЕТОДЫ ДЛЯ HUD И ДРУГИХ СИСТЕМ
# =====================================================================
func get_phase_name() -> String:
	if time_of_day >= 0.22 and time_of_day < 0.70:
		return "ДЕНЬ"
	elif time_of_day >= 0.70 and time_of_day < 0.80:
		return "ЗАКАТ"
	elif time_of_day >= 0.80 or time_of_day < 0.18:
		return "НОЧЬ"
	else:
		return "РАССВЕТ"

func get_clock_time() -> String:
	var total_minutes: int = int(time_of_day * 24.0 * 60.0)
	var hours: int = (total_minutes / 60) % 24
	var mins: int = total_minutes % 60
	return "%02d:%02d" % [hours, mins]

func is_night() -> bool:
	return time_of_day >= 0.80 or time_of_day < 0.18

# =====================================================================
# ИНИЦИАЛИЗАЦИЯ ОКРУЖЕНИЯ
# =====================================================================
func _setup_environment() -> void:
	env = Environment.new()

	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.09
	sky_mat.ground_curve = 0.02
	sky_mat.sun_angle_max = 35.0
	sky_mat.sun_curve = 0.08
	sky_mat.energy_multiplier = 1.3

	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 1.2

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.50
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.background_energy_multiplier = 1.15

	# Туман и объёмная атмосфера (Volumetric Fog)
	env.fog_enabled = true
	env.fog_sun_scatter = 0.6
	env.fog_aerial_perspective = 0.25

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0028
	env.volumetric_fog_albedo = Color(0.92, 0.78, 0.58)
	env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 120.0
	env.volumetric_fog_sky_affect = 0.30

	# Реалистичный HDR-Bloom (огонь, искры, взрывы и демонические сенсоры)
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 2.0

	# Контактное затенение (SSAO) и непрямой свет (SSIL)
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.6
	env.ssao_power = 1.6
	env.ssao_detail = 0.55

	env.ssil_enabled = true
	env.ssil_radius = 3.5
	env.ssil_intensity = 0.45
	env.ssil_normal_rejection = 1.0

	# Кинематографичный ACES-рендер без излишнего затемнения
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.tonemap_white = 5.5

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.04
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 0.88

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

func _setup_sun_and_moon() -> void:
	sun = get_node_or_null("SunLight") as DirectionalLight3D
	if not sun:
		sun = DirectionalLight3D.new()
		sun.name = "SunLight"
		add_child(sun)

	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 300.0
	sun.directional_shadow_split_1 = 0.1
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.55

	moon = get_node_or_null("AmbientFill") as DirectionalLight3D
	if not moon:
		moon = DirectionalLight3D.new()
		moon.name = "MoonLight"
		add_child(moon)

	moon.light_color = Color(0.62, 0.76, 0.98, 1.0)
	moon.light_angular_distance = 0.5
	moon.shadow_enabled = true
	moon.shadow_blur = 1.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = 250.0

# =====================================================================
# ДИНАМИЧЕСКИЙ РАСЧЕТ ОСВЕЩЕНИЯ И НЕБА
# =====================================================================
func _update_lighting_and_sky() -> void:
	if not env or not sky_mat or not sun or not moon:
		return

	# Угол движения светил: 0.25 = восход (0 rad), 0.50 = зенит (PI/2), 0.75 = закат (PI), 0.0 = полночь
	var theta: float = (time_of_day - 0.25) * TAU

	# Траектория солнца с наклоном для длинных кинематографичных теней в пустыне
	var sun_dir := Vector3(
		-cos(theta) * 0.90,
		sin(theta),
		-cos(theta) * 0.40
	).normalized()

	var moon_dir := -sun_dir

	var p := _get_interpolated_palette(time_of_day)
	var s: float = sandstorm_intensity
	var day_factor: float = clampf((sun_dir.y + 0.1) / 0.4, 0.0, 1.0)
	var storm_color: Color = Color(0.14, 0.10, 0.08).lerp(Color(0.84, 0.58, 0.30), day_factor)
	if is_emp_haze:
		storm_color = storm_color.lerp(Color(0.68, 0.18, 0.14), 0.72)

	# Настройка неба
	sky_mat.sky_top_color = (p["sky_top"] as Color).lerp(storm_color * 0.75, s * 0.75)
	sky_mat.sky_horizon_color = (p["sky_horizon"] as Color).lerp(storm_color, s * 0.85)
	sky_mat.ground_bottom_color = (p["ground_bottom"] as Color).lerp(storm_color * 0.6, s * 0.7)
	sky_mat.ground_horizon_color = (p["ground_horizon"] as Color).lerp(storm_color, s * 0.85)
	sky_mat.energy_multiplier = (p["sky_energy"] as float) * lerpf(1.0, 0.72, s)

	# Настройка фонового освещения и тумана
	env.ambient_light_color = (p["ambient_color"] as Color).lerp(storm_color, s * 0.6)
	env.ambient_light_energy = p["ambient_energy"]
	env.fog_light_color = (p["fog_color"] as Color).lerp(storm_color, s * 0.88)
	env.fog_light_energy = p["fog_energy"]
	env.fog_density = (p["fog_density"] as float) * lerpf(1.0, 3.8, s)
	env.volumetric_fog_density = lerpf(0.0035, 0.028, s)
	env.volumetric_fog_albedo = (p["fog_color"] as Color).lerp(storm_color, 0.5 + 0.5 * s)

	if sand_material:
		sand_material.set_shader_parameter("sandstorm_intensity", s)

	# Положение и свет Солнца
	if sun_dir.y > -0.05:
		var sun_pos := sun_dir * 90.0
		sun.global_position = sun_pos
		sun.look_at(Vector3.ZERO, Vector3.UP)
		sun.visible = true
		sun.shadow_enabled = true
		var elev: float = clampf(sun_dir.y / 0.28, 0.0, 1.0)
		sun.light_energy = (p["sun_max_energy"] as float) * elev * lerpf(1.0, 0.38, s)
		sun.light_color = (p["sun_color"] as Color).lerp(storm_color, s * 0.45)
	else:
		sun.visible = false
		sun.shadow_enabled = false
		sun.light_energy = 0.0

	# Положение и свет Луны
	if moon_dir.y > -0.05:
		var moon_pos := moon_dir * 90.0
		moon.global_position = moon_pos
		moon.look_at(Vector3.ZERO, Vector3.UP)
		moon.visible = true
		moon.shadow_enabled = true
		var m_elev: float = clampf(moon_dir.y / 0.28, 0.0, 1.0)
		moon.light_energy = p["moon_max_energy"] * m_elev
		moon.light_color = Color(0.62, 0.76, 0.98, 1.0)
	else:
		moon.visible = false
		moon.shadow_enabled = false
		moon.light_energy = 0.0

# =====================================================================
# ИНТЕРПОЛЯЦИЯ ЦВЕТОВОЙ ПАЛИТРЫ (MIDNIGHT -> DAWN -> NOON -> DUSK)
# =====================================================================
func _get_interpolated_palette(t: float) -> Dictionary:
	# 4 ключевые точки: 0.0 (Полночь), 0.25 (Рассвет), 0.50 (Полдень), 0.75 (Закат)
	var p_midnight := {
		"sky_top": Color(0.02, 0.03, 0.06),
		"sky_horizon": Color(0.06, 0.08, 0.13),
		"ground_bottom": Color(0.02, 0.025, 0.04),
		"ground_horizon": Color(0.04, 0.05, 0.08),
		"sky_energy": 0.55,
		"ambient_color": Color(0.16, 0.20, 0.30),
		"ambient_energy": 0.20,
		"fog_color": Color(0.05, 0.07, 0.12),
		"fog_energy": 0.35,
		"fog_density": 0.0045,
		"sun_color": Color(1.0, 0.55, 0.28),
		"sun_max_energy": 0.0,
		"moon_max_energy": 0.72
	}

	var p_dawn := {
		"sky_top": Color(0.18, 0.24, 0.36),
		"sky_horizon": Color(0.84, 0.52, 0.34),
		"ground_bottom": Color(0.36, 0.26, 0.19),
		"ground_horizon": Color(0.64, 0.44, 0.30),
		"sky_energy": 1.25,
		"ambient_color": Color(0.58, 0.46, 0.36),
		"ambient_energy": 0.44,
		"fog_color": Color(0.72, 0.50, 0.36),
		"fog_energy": 0.55,
		"fog_density": 0.0036,
		"sun_color": Color(1.0, 0.74, 0.48),
		"sun_max_energy": 3.0,
		"moon_max_energy": 0.06
	}

	var p_noon := {
		"sky_top": Color(0.24, 0.32, 0.44),
		"sky_horizon": Color(0.84, 0.68, 0.52),
		"ground_bottom": Color(0.42, 0.34, 0.24),
		"ground_horizon": Color(0.70, 0.56, 0.40),
		"sky_energy": 1.45,
		"ambient_color": Color(0.64, 0.55, 0.44),
		"ambient_energy": 0.56,
		"fog_color": Color(0.80, 0.66, 0.50),
		"fog_energy": 0.60,
		"fog_density": 0.0028,
		"sun_color": Color(1.00, 0.94, 0.84),
		"sun_max_energy": 4.2,
		"moon_max_energy": 0.0
	}

	var p_dusk := {
		"sky_top": Color(0.14, 0.10, 0.18),
		"sky_horizon": Color(0.86, 0.34, 0.16),
		"ground_bottom": Color(0.28, 0.16, 0.11),
		"ground_horizon": Color(0.58, 0.26, 0.16),
		"sky_energy": 1.15,
		"ambient_color": Color(0.54, 0.30, 0.22),
		"ambient_energy": 0.40,
		"fog_color": Color(0.70, 0.30, 0.18),
		"fog_energy": 0.52,
		"fog_density": 0.0040,
		"sun_color": Color(1.0, 0.44, 0.18),
		"sun_max_energy": 3.2,
		"moon_max_energy": 0.08
	}

	var p_from: Dictionary
	var p_to: Dictionary
	var weight: float = 0.0

	if t < 0.25:
		p_from = p_midnight
		p_to = p_dawn
		weight = t / 0.25
	elif t < 0.50:
		p_from = p_dawn
		p_to = p_noon
		weight = (t - 0.25) / 0.25
	elif t < 0.75:
		p_from = p_noon
		p_to = p_dusk
		weight = (t - 0.50) / 0.25
	else:
		p_from = p_dusk
		p_to = p_midnight
		weight = (t - 0.75) / 0.25

	# Мягкое косинусное сглаживание переходов
	var smooth_w: float = 0.5 - 0.5 * cos(weight * PI)

	var result := {}
	for k: String in p_from.keys():
		var val_from = p_from[k]
		var val_to = p_to[k]
		if val_from is Color:
			result[k] = (val_from as Color).lerp(val_to as Color, smooth_w)
		elif val_from is float:
			result[k] = lerpf(val_from as float, val_to as float, smooth_w)
		else:
			result[k] = val_to
	return result

# =====================================================================
# ШЕЙДЕР ПЕСКА
# =====================================================================
var sand_material: ShaderMaterial

func get_sand_material() -> ShaderMaterial:
	if sand_material == null:
		_setup_sand()
	return sand_material

func _setup_sand() -> void:
	if sand_material != null:
		return

	var shader := load("res://shaders/sand.gdshader") as Shader
	if not shader:
		push_warning("sand.gdshader не найден!")
		return

	sand_material = ShaderMaterial.new()
	sand_material.shader = shader
	sand_material.set_shader_parameter("sand_light",       Color(0.82, 0.72, 0.56))
	sand_material.set_shader_parameter("sand_mid",         Color(0.68, 0.57, 0.42))
	sand_material.set_shader_parameter("sand_dark",        Color(0.48, 0.38, 0.27))
	sand_material.set_shader_parameter("texture_scale",    0.085)
	sand_material.set_shader_parameter("uv_offset",        Vector2(randf_range(-1000.0, 1000.0), randf_range(-1000.0, 1000.0)))
	sand_material.set_shader_parameter("ripple_strength",  0.36)
	sand_material.set_shader_parameter("roughness_base",   0.86)
	sand_material.set_shader_parameter("specular_amt",     0.16)

	var _load_t := func(p: String) -> Texture2D:
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(p):
			var img := Image.load_from_file(abs_p)
			if img and not img.is_empty():
				return ImageTexture.create_from_image(img)
		return null

	sand_material.set_shader_parameter("sand_albedo_tex", _load_t.call("res://assets/textures/terrain/desert_sand_albedo.png"))
	sand_material.set_shader_parameter("sand_normal_tex", _load_t.call("res://assets/textures/terrain/desert_sand_normal.png"))
	sand_material.set_shader_parameter("sand_rough_tex", _load_t.call("res://assets/textures/terrain/desert_sand_roughness.png"))
	sand_material.set_shader_parameter("rock_albedo_tex", _load_t.call("res://assets/textures/props/red_canyon_rock.png"))
	sand_material.set_shader_parameter("rock_normal_tex", _load_t.call("res://assets/textures/props/red_canyon_rock_normal.png"))
	sand_material.set_shader_parameter("ash_albedo_tex", _load_t.call("res://assets/textures/props/scorched_earth.png"))
	sand_material.set_shader_parameter("ash_normal_tex", _load_t.call("res://assets/textures/props/scorched_earth_normal.png"))

	var floor_node := get_node_or_null("Floor") as StaticBody3D
	if floor_node:
		var mesh_inst := floor_node.get_node_or_null("FloorMesh") as MeshInstance3D
		if mesh_inst:
			mesh_inst.material_override = sand_material
