extends Node

# =========================================================================
# МЕНЕДЖЕР ПЕСЧАНЫХ ЭФФЕКТОВ, СЛЕДОВ, КРОВИ И БУРИ (Sand Effects Manager)
# Управляет:
# 1. Следами колес повозки каравана
# 2. Следами копыт осла и шагов игрока на песке + хруст песка
# 3. Следами и лужами крови на песке (от пуль, бензопилы и взрывов)
# 4. Летающими клубами песка (песчаная буря / поземка)
# 5. Песчаными завываниями ветра (атмосферный эмбиент)
# =========================================================================

# Текстуры
var tex_wheel_track: Texture2D
var tex_footprint_boot: Texture2D
var tex_footprint_hoof: Texture2D
var tex_blood_splatter: Texture2D
var tex_blood_pool: Texture2D
var tex_sand_puff: Texture2D

# Звуки
var snd_step: AudioStream
var snd_wind: AudioStream

# Аудио плееры
var local_step_player: AudioStreamPlayer = null
var wind_audio: AudioStreamPlayer = null
var step_players: Array[AudioStreamPlayer3D] = []
var step_player_idx: int = 0
const MAX_STEP_PLAYERS: int = 4

# Частицы летающего песка и бури
var sand_cloud_particles: GPUParticles3D
var storm_sand_particles: GPUParticles3D
var anim_time: float = 0.0

# Общие ресурсы для трассеров и попаданий пуль
var _tracer_mat: StandardMaterial3D = null
var _impact_sand_mesh: QuadMesh = null
var _impact_spark_mesh: SphereMesh = null

# Контейнеры декалей
var marks_root: Node3D
var active_decals: Array[Decal] = []
var decal_lifetimes: Array[float] = []
var decal_max_lifetimes: Array[float] = []

const MAX_ACTIVE_DECALS: int = 240

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_resources()
	_setup_containers()
	_setup_sand_clouds()
	_setup_step_audio()

func _init_resources() -> void:
	tex_wheel_track    = TextureGen.make_wheel_track()
	tex_footprint_boot = TextureGen.make_footprint_boot()
	tex_footprint_hoof = TextureGen.make_footprint_hoof()
	tex_blood_splatter = TextureGen.make_blood_splatter()
	tex_blood_pool     = TextureGen.make_blood_pool()
	tex_sand_puff      = TextureGen.make_sand_puff()

	if ResourceLoader.exists("res://assets/audio/step_sand.wav"):
		snd_step = load("res://assets/audio/step_sand.wav") as AudioStream
	snd_wind = SfxBank.get_loop("desert_wind_loop")
	if snd_wind == null and ResourceLoader.exists("res://assets/audio/sand_wind_howl.wav"):
		snd_wind = load("res://assets/audio/sand_wind_howl.wav") as AudioStream

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tracer_mat.albedo_color = Color(1.0, 0.84, 0.42, 0.85)
	_tracer_mat.no_depth_test = false

	var imp_mat := StandardMaterial3D.new()
	imp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	imp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imp_mat.vertex_color_use_as_albedo = true
	imp_mat.albedo_texture = tex_sand_puff
	imp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	imp_mat.billboard_keep_scale = true
	_impact_sand_mesh = QuadMesh.new()
	_impact_sand_mesh.size = Vector2(0.55, 0.55)
	_impact_sand_mesh.material = imp_mat

	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.albedo_color = Color(1.0, 0.82, 0.35, 1.0)
	_impact_spark_mesh = SphereMesh.new()
	_impact_spark_mesh.radius = 0.028
	_impact_spark_mesh.height = 0.056
	_impact_spark_mesh.material = sp_mat

func _setup_containers() -> void:
	marks_root = Node3D.new()
	marks_root.name = "SandMarksRoot"
	add_child(marks_root)

func _setup_step_audio() -> void:
	if not snd_step:
		return

	# Локальный плеер для шагов игрока (слышно прямо по центру в обоих наушниках)
	local_step_player = AudioStreamPlayer.new()
	local_step_player.name = "LocalSandStepAudio"
	local_step_player.stream = snd_step
	local_step_player.bus = "Master"
	local_step_player.volume_db = -14.0 # В 2 раза тише (было -7.0)
	add_child(local_step_player)

	for i in range(MAX_STEP_PLAYERS):
		var sp := AudioStreamPlayer3D.new()
		sp.name = "SandStepAudio_%d" % i
		sp.stream = snd_step
		sp.bus = "Master"
		sp.volume_db = -14.0 # В 2 раза тише (было -7.0)
		sp.max_distance = 25.0
		sp.panning_strength = 0.25 # Мягкое позиционирование без резкого перекоса в правое ухо
		sp.attenuation_filter_cutoff_hz = 5000.0
		add_child(sp)
		step_players.append(sp)

	if snd_wind and DisplayServer.get_name() != "headless":
		wind_audio = AudioStreamPlayer.new()
		wind_audio.name = "DesertWindAudio"
		wind_audio.stream = snd_wind
		wind_audio.bus = "Master"
		wind_audio.volume_db = -20.0
		wind_audio.finished.connect(func():
			if is_instance_valid(wind_audio) and wind_audio.stream:
				wind_audio.play()
		)
		add_child(wind_audio)
		wind_audio.play()

func _setup_sand_clouds() -> void:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.92, 0.78, 0.52, 0.0),
		Color(0.90, 0.75, 0.48, 0.38),
		Color(0.85, 0.68, 0.42, 0.35),
		Color(0.80, 0.62, 0.38, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.20, 0.75, 1.0])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad

	var p_mat := StandardMaterial3D.new()
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.vertex_color_use_as_albedo = true
	p_mat.albedo_texture = tex_sand_puff
	p_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	p_mat.billboard_keep_scale = true

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = p_mat

	sand_cloud_particles = GPUParticles3D.new()
	sand_cloud_particles.name = "FlyingSandClouds"
	sand_cloud_particles.amount = 48
	sand_cloud_particles.lifetime = 3.6
	sand_cloud_particles.preprocess = 2.0
	sand_cloud_particles.randomness = 0.5
	sand_cloud_particles.explosiveness = 0.0
	sand_cloud_particles.visibility_aabb = AABB(Vector3(-45.0, -8.0, -45.0), Vector3(90.0, 16.0, 90.0))

	var c_pmat := ParticleProcessMaterial.new()
	c_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	c_pmat.emission_box_extents = Vector3(36.0, 1.8, 36.0)
	c_pmat.direction = Vector3(-1.0, 0.04, -0.55).normalized()
	c_pmat.spread = 18.0
	c_pmat.initial_velocity_min = 9.0
	c_pmat.initial_velocity_max = 16.0
	c_pmat.gravity = Vector3(0.0, -0.3, 0.0)
	c_pmat.scale_min = 4.0
	c_pmat.scale_max = 8.5
	c_pmat.color_ramp = grad_tex
	sand_cloud_particles.process_material = c_pmat
	sand_cloud_particles.draw_pass_1 = quad
	add_child(sand_cloud_particles)

	# Дополнительный плотный поток песка для песчаных бурь
	storm_sand_particles = GPUParticles3D.new()
	storm_sand_particles.name = "SandstormParticles"
	storm_sand_particles.amount = 85
	storm_sand_particles.lifetime = 2.0
	storm_sand_particles.randomness = 0.45
	storm_sand_particles.emitting = false
	storm_sand_particles.visibility_aabb = AABB(Vector3(-40.0, -8.0, -40.0), Vector3(80.0, 16.0, 80.0))

	var s_pmat := ParticleProcessMaterial.new()
	s_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	s_pmat.emission_box_extents = Vector3(28.0, 2.8, 28.0)
	s_pmat.direction = Vector3(-1.0, -0.05, -0.45).normalized()
	s_pmat.spread = 14.0
	s_pmat.initial_velocity_min = 18.0
	s_pmat.initial_velocity_max = 28.0
	s_pmat.gravity = Vector3(0.0, -0.5, 0.0)
	s_pmat.scale_min = 4.5
	s_pmat.scale_max = 9.0
	s_pmat.color_ramp = grad_tex
	storm_sand_particles.process_material = s_pmat
	storm_sand_particles.draw_pass_1 = quad
	add_child(storm_sand_particles)

func _ground_y(pos: Vector3) -> float:
	if DesertGenerator.instance and is_instance_valid(DesertGenerator.instance):
		return DesertGenerator.get_height(pos.x, pos.z) + 0.05
	return pos.y + 0.05

func _get_sandstorm_strength() -> float:
	if not is_inside_tree():
		return 0.0
	var ws := get_tree().get_first_node_in_group("world_setup")
	if ws and ws.has_method("get_sandstorm_intensity"):
		return float(ws.get_sandstorm_intensity())
	return 0.0

func _process(delta: float) -> void:
	anim_time += delta
	var storm_s := _get_sandstorm_strength()

	# 1. Позиционирование летающих клубов песка рядом с игроком или караваном
	var fpos := _get_active_focus_position()
	var gy := _ground_y(fpos)
	if sand_cloud_particles:
		sand_cloud_particles.global_position = Vector3(fpos.x, gy + 1.6, fpos.z)
		sand_cloud_particles.speed_scale = lerpf(1.0, 2.3, storm_s)

	if storm_sand_particles:
		storm_sand_particles.global_position = Vector3(fpos.x, gy + 2.0, fpos.z)
		storm_sand_particles.emitting = (storm_s > 0.15)

	# 2. Динамический звук ветра (громче и выше во время бури)
	if wind_audio:
		wind_audio.volume_db = lerpf(-22.0, -5.5, storm_s)
		wind_audio.pitch_scale = lerpf(0.88, 1.18, storm_s)

	# 3. Плавное затухание декалей со временем
	_update_decals(delta)

func _get_active_focus_position() -> Vector3:
	var viewport := get_viewport()
	if viewport:
		var cam := viewport.get_camera_3d()
		if cam:
			return cam.global_position

	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if caravan and is_instance_valid(caravan):
		return caravan.global_position

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and is_instance_valid(player):
		return player.global_position

	return Vector3.ZERO

func _update_decals(delta: float) -> void:
	var i: int = active_decals.size() - 1
	while i >= 0:
		if i >= active_decals.size():
			i -= 1
			continue

		var dec: Decal = active_decals[i]
		if not is_instance_valid(dec):
			active_decals.remove_at(i)
			decal_lifetimes.remove_at(i)
			decal_max_lifetimes.remove_at(i)
			i -= 1
			continue

		decal_lifetimes[i] -= delta
		var cur_lt: float = decal_lifetimes[i]
		var max_lt: float = decal_max_lifetimes[i]

		# В последние 20% времени декаль плавно засыпается песчинками
		var fade_dur: float = max_lt * 0.25
		if cur_lt < fade_dur:
			var alpha: float = clampf(cur_lt / maxf(fade_dur, 0.01), 0.0, 1.0)
			dec.modulate = Color(1.0, 1.0, 1.0, alpha)

		if cur_lt <= 0.0:
			dec.queue_free()
			active_decals.remove_at(i)
			decal_lifetimes.remove_at(i)
			decal_max_lifetimes.remove_at(i)

		i -= 1

func _register_decal(dec: Decal, lifetime: float) -> void:
	if active_decals.size() >= MAX_ACTIVE_DECALS:
		var oldest: Decal = active_decals[0]
		if is_instance_valid(oldest):
			oldest.queue_free()
		active_decals.remove_at(0)
		decal_lifetimes.remove_at(0)
		decal_max_lifetimes.remove_at(0)

	active_decals.append(dec)
	decal_lifetimes.append(lifetime)
	decal_max_lifetimes.append(lifetime)

# =========================================================================
# 1. СЛЕДЫ КОЛЕС ПО ВОЗКИ КАРАВАНА
# =========================================================================
func add_caravan_wheel_tracks(caravan_pos: Vector3, forward_dir: Vector3) -> void:
	var fwd := forward_dir.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	# Колесная колея каравана: левые колеса (-1.18м) и правые колеса (+1.18м)
	var left_pos  := caravan_pos - right * 1.18
	var right_pos := caravan_pos + right * 1.18

	add_wheel_track(left_pos, fwd)
	add_wheel_track(right_pos, fwd)

func add_wheel_track(pos: Vector3, forward_dir: Vector3) -> void:
	var dec := Decal.new()
	dec.name = "WheelTrackDecal"
	# Длина 1.1м, ширина 0.40м, глубина проекции 2.0м (для барханов и холмов)
	dec.size = Vector3(0.40, 2.0, 1.1)
	dec.texture_albedo = tex_wheel_track
	dec.distance_fade_enabled = true
	dec.distance_fade_begin = 45.0
	dec.distance_fade_length = 20.0

	marks_root.add_child(dec)
	dec.global_position = Vector3(pos.x, _ground_y(pos), pos.z)
	_align_decal_forward(dec, forward_dir)

	_register_decal(dec, 36.0)

# =========================================================================
# 2. СЛЕДЫ ШАГОВ (КОПЫТА ОСЛА И БОТИНКИ ИГРОКА)
# =========================================================================
func add_hoofprint(pos: Vector3, forward_dir: Vector3) -> void:
	var dec := Decal.new()
	dec.name = "HoofDecal"
	dec.size = Vector3(0.24, 2.0, 0.24)
	dec.texture_albedo = tex_footprint_hoof
	dec.distance_fade_enabled = true
	dec.distance_fade_begin = 35.0
	dec.distance_fade_length = 15.0

	marks_root.add_child(dec)
	dec.global_position = Vector3(pos.x, _ground_y(pos), pos.z)
	_align_decal_forward(dec, forward_dir)

	_register_decal(dec, 24.0)

func add_bootprint(pos: Vector3, forward_dir: Vector3, is_left: bool) -> void:
	var dec := Decal.new()
	dec.name = "BootDecal"
	dec.size = Vector3(0.22, 2.0, 0.36)
	dec.texture_albedo = tex_footprint_boot
	dec.distance_fade_enabled = true
	dec.distance_fade_begin = 35.0
	dec.distance_fade_length = 15.0

	marks_root.add_child(dec)
	dec.global_position = Vector3(pos.x, _ground_y(pos), pos.z)
	_align_decal_forward(dec, forward_dir)

	# Левая стопа зеркалится по горизонтали
	if is_left:
		dec.rotate_y(PI)
		dec.scale.x = -1.0

	_register_decal(dec, 20.0)

func play_sand_step(pos: Vector3, is_local_player: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var step_snd := SfxBank.pick("step_sand")
	if step_snd == null:
		step_snd = snd_step
	if step_snd == null:
		return
	if is_local_player and local_step_player:
		local_step_player.stream = step_snd
		local_step_player.pitch_scale = randf_range(0.88, 1.14)
		local_step_player.play()
		return

	if step_players.is_empty():
		return
	var player: AudioStreamPlayer3D = step_players[step_player_idx]
	step_player_idx = (step_player_idx + 1) % step_players.size()
	if is_instance_valid(player):
		player.stream = step_snd
		player.global_position = pos
		player.pitch_scale = randf_range(0.88, 1.14)
		player.play()

# =========================================================================
# 3. СЛЕДЫ КРОВИ НА ПЕСКЕ
# =========================================================================
func add_blood_splatter(pos: Vector3, hit_direction: Vector3 = Vector3.ZERO, scale_mult: float = 1.0) -> void:
	var dec := Decal.new()
	dec.name = "BloodSplatterDecal"
	var sz: float = randf_range(0.9, 1.5) * scale_mult
	dec.size = Vector3(sz, 2.0, sz)
	dec.texture_albedo = tex_blood_splatter
	dec.modulate = Color(0.55, 0.04, 0.04, 0.94)
	dec.distance_fade_enabled = true
	dec.distance_fade_begin = 50.0
	dec.distance_fade_length = 20.0

	marks_root.add_child(dec)
	dec.global_position = Vector3(pos.x, _ground_y(pos), pos.z)
	# Случайный угол для органичности брызг
	dec.rotation.y = randf_range(0.0, TAU)

	_register_decal(dec, 45.0)

func add_blood_pool(pos: Vector3, max_scale: float = 1.8) -> void:
	var dec := Decal.new()
	dec.name = "BloodPoolDecal"
	dec.size = Vector3(0.2, 2.0, 0.2)
	dec.texture_albedo = tex_blood_pool
	dec.modulate = Color(0.52, 0.03, 0.03, 0.95)
	dec.distance_fade_enabled = true
	dec.distance_fade_begin = 50.0
	dec.distance_fade_length = 20.0

	marks_root.add_child(dec)
	dec.global_position = Vector3(pos.x, _ground_y(pos), pos.z)
	dec.rotation.y = randf_range(0.0, TAU)

	# Анимация растекания лужи крови по песку
	var tw := create_tween()
	var final_size := Vector3(max_scale, 2.0, max_scale)
	tw.tween_property(dec, "size", final_size, randf_range(2.0, 3.2)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_register_decal(dec, 60.0)

func add_explosion_crater(pos: Vector3) -> void:
	# Выжженный кратер гари + огромная лужа крови и брызги вокруг
	var scorch := Decal.new()
	scorch.name = "ExplosionScorchDecal"
	scorch.size = Vector3(4.5, 2.2, 4.5)
	scorch.texture_albedo = tex_blood_pool
	scorch.modulate = Color(0.08, 0.07, 0.06, 0.92)
	scorch.distance_fade_enabled = true
	scorch.distance_fade_begin = 55.0
	scorch.distance_fade_length = 20.0
	marks_root.add_child(scorch)
	scorch.global_position = Vector3(pos.x, _ground_y(pos), pos.z)
	scorch.rotation.y = randf_range(0.0, TAU)
	_register_decal(scorch, 65.0)

	add_blood_pool(pos, 4.2)
	for i in range(10):
		var ang := float(i) * (TAU / 10.0) + randf_range(-0.2, 0.2)
		var dist := randf_range(1.4, 3.8)
		var sp_pos := pos + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		add_blood_splatter(sp_pos, Vector3.ZERO, randf_range(1.3, 2.2))

# =========================================================================
# 4. ОБЛАЧКО ПЫЛИ / ПЕСКА
# =========================================================================
func spawn_dust_puff(pos: Vector3, scale_mult: float = 1.0) -> void:
	var p := GPUParticles3D.new()
	p.name = "SandDustPuff"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 8
	p.lifetime = 0.55
	p.visibility_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(randf_range(-0.4, 0.4), 0.8, randf_range(-0.4, 0.4)).normalized()
	pmat.spread = 40.0
	pmat.initial_velocity_min = 1.0 * scale_mult
	pmat.initial_velocity_max = 2.4 * scale_mult
	pmat.gravity = Vector3(-1.8, 0.2, -0.9)
	pmat.scale_min = 0.8 * scale_mult
	pmat.scale_max = 1.6 * scale_mult
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.90, 0.76, 0.52, 0.55),
		Color(0.85, 0.70, 0.46, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pmat.color_ramp = grad_tex
	p.process_material = pmat

	var p_mat := StandardMaterial3D.new()
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.vertex_color_use_as_albedo = true
	p_mat.albedo_texture = tex_sand_puff
	p_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	p_mat.billboard_keep_scale = true

	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	quad.material = p_mat
	p.draw_pass_1 = quad

	marks_root.add_child(p)
	p.global_position = pos
	p.restart()
	p.emitting = true

	var timer := get_tree().create_timer(p.lifetime + 0.15)
	timer.timeout.connect(func(): if is_instance_valid(p): p.queue_free())

# =========================================================================
# 5. ТРАССЕРЫ ПУЛЬ И ИСКРЫ ПОПАДАНИЙ
# =========================================================================
func spawn_bullet_tracer(from_pos: Vector3, to_pos: Vector3, is_heavy: bool = false) -> void:
	if not marks_root or not is_instance_valid(marks_root):
		return
	var diff := to_pos - from_pos
	var dist := diff.length()
	if dist < 0.6:
		return

	var tracer_len: float = minf(dist, 16.0 if is_heavy else 10.0)
	var thickness: float = 0.032 if is_heavy else 0.018

	var box := BoxMesh.new()
	box.size = Vector3(thickness, thickness, tracer_len)

	var mi := MeshInstance3D.new()
	mi.name = "BulletTracer"
	mi.mesh = box
	mi.material_override = _tracer_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks_root.add_child(mi)

	var dir := diff / dist
	var start_mid := from_pos + dir * (tracer_len * 0.5)
	var end_mid := to_pos - dir * (tracer_len * 0.5)
	mi.global_position = start_mid
	var up_vec := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.look_at(start_mid + dir, up_vec)

	var dur: float = 0.075 if is_heavy else 0.055
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "global_position", end_mid, dur)
	tw.tween_property(mi, "scale", Vector3(0.2, 0.2, 1.0), dur)
	tw.chain().tween_callback(mi.queue_free)

var _impact_dust_pmat: ParticleProcessMaterial = null
var _impact_spark_pmat: ParticleProcessMaterial = null

func spawn_bullet_impact(pos: Vector3, normal: Vector3, is_metal: bool = false) -> void:
	if not marks_root or not is_instance_valid(marks_root):
		return
	var n := normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP
	var up_ref := Vector3.RIGHT if absf(n.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var x_ax := up_ref.cross(n).normalized()
	var z_ax := x_ax.cross(n).normalized()
	var basis_n := Basis(x_ax, n, z_ax)

	# Фонтанчик песка / пыли (переиспользуем один кэшированный ParticleProcessMaterial)
	if _impact_sand_mesh:
		if _impact_dust_pmat == null:
			_impact_dust_pmat = ParticleProcessMaterial.new()
			_impact_dust_pmat.direction = Vector3.UP
			_impact_dust_pmat.spread = 38.0
			_impact_dust_pmat.initial_velocity_min = 1.6
			_impact_dust_pmat.initial_velocity_max = 3.8
			_impact_dust_pmat.gravity = Vector3(0.0, -7.5, 0.0)
			_impact_dust_pmat.scale_min = 0.65
			_impact_dust_pmat.scale_max = 1.25
			var grad := Gradient.new()
			grad.colors = PackedColorArray([Color(0.92, 0.78, 0.54, 0.75), Color(0.85, 0.70, 0.46, 0.0)])
			grad.offsets = PackedFloat32Array([0.0, 1.0])
			var grad_tex := GradientTexture1D.new()
			grad_tex.gradient = grad
			_impact_dust_pmat.color_ramp = grad_tex
		var p_dust := GPUParticles3D.new()
		p_dust.name = "BulletDustImpact"
		p_dust.emitting = false
		p_dust.one_shot = true
		p_dust.explosiveness = 0.95
		p_dust.amount = 7
		p_dust.lifetime = 0.42
		p_dust.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
		p_dust.process_material = _impact_dust_pmat
		p_dust.draw_pass_1 = _impact_sand_mesh
		marks_root.add_child(p_dust)
		p_dust.global_transform = Transform3D(basis_n, pos + n * 0.04)
		p_dust.restart()
		p_dust.emitting = true
		var t1 := get_tree().create_timer(p_dust.lifetime + 0.15)
		t1.timeout.connect(func(): if is_instance_valid(p_dust): p_dust.queue_free())

	# Яркие искры от рикошета (переиспользуем один кэшированный ParticleProcessMaterial)
	if _impact_spark_mesh:
		if _impact_spark_pmat == null:
			_impact_spark_pmat = ParticleProcessMaterial.new()
			_impact_spark_pmat.direction = Vector3.UP
			_impact_spark_pmat.spread = 55.0
			_impact_spark_pmat.initial_velocity_min = 3.5
			_impact_spark_pmat.initial_velocity_max = 7.5
			_impact_spark_pmat.gravity = Vector3(0.0, -12.0, 0.0)
			_impact_spark_pmat.scale_min = 0.5
			_impact_spark_pmat.scale_max = 1.0
		var p_sp := GPUParticles3D.new()
		p_sp.name = "BulletSparkImpact"
		p_sp.emitting = false
		p_sp.one_shot = true
		p_sp.explosiveness = 1.0
		p_sp.amount = 10 if is_metal else 5
		p_sp.lifetime = 0.24
		p_sp.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
		p_sp.process_material = _impact_spark_pmat
		p_sp.draw_pass_1 = _impact_spark_mesh
		marks_root.add_child(p_sp)
		p_sp.global_transform = Transform3D(basis_n, pos + n * 0.04)
		p_sp.restart()
		p_sp.emitting = true
		var t2 := get_tree().create_timer(p_sp.lifetime + 0.15)
		t2.timeout.connect(func(): if is_instance_valid(p_sp): p_sp.queue_free())

# Вспомогательный метод выравнивания декали по направлению движения
func _align_decal_forward(dec: Decal, forward_dir: Vector3) -> void:
	var f := forward_dir
	f.y = 0.0
	if f.length_squared() > 0.001:
		dec.rotation.y = atan2(f.x, f.z)
