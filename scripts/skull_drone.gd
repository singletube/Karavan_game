extends CharacterBody3D
class_name SkullDrone

const SkullDroneModel3DClass = preload("res://scripts/skull_drone_model_3d.gd")

# --- Параметры здоровья и состояния ---
@export var max_health      : int   = 90
var health                  : int   = 90
var is_dead                 : bool  = false
var is_fleeing              : bool  = false
var is_scanning             : bool  = false
var is_crashing             : bool  = false
var flee_timer              : float = 0.0
var crash_timer             : float = 0.0
var crash_ang_vel           : Vector3 = Vector3.ZERO

# Безопасные свойства для сетевой синхронизации и проверок состояния
var attack_timer            : float = 0.0
var hurt_timer              : float = 0.0
var is_winding_up           : bool  = false
var zombie_type             : String = "drone"
var state                   : int   = 0

# --- Полет и кружение по орбите ---
var orbit_angle             : float = 0.0
var orbit_radius            : float = 13.5
var orbit_height            : float = 5.2
var orbit_speed             : float = 0.72 # Радианы в секунду (плавный облет)
var hover_time              : float = 0.0

# --- Сканирование и звуковые эффекты ---
var scan_sound_timer        : float = 0.0
var scan_check_timer        : float = 0.0
var scan_wake_timer         : float = 0.0
var _wake_toast_cd          : float = 0.0

# --- Узлы модели и аудио ---
var model                   : Node3D = null
var scan_audio              : AudioStreamPlayer3D = null
var flee_audio              : AudioStreamPlayer3D = null
var hit_audio               : AudioStreamPlayer3D = null
var spawner_ref             : Node = null

func _enter_tree() -> void:
	add_to_group("Enemies")
	add_to_group("enemy")
	add_to_group("skull_drone")

func _ready() -> void:
	health = max_health
	orbit_angle = randf() * TAU
	orbit_radius = randf_range(11.5, 15.5)

	# Настройка модели
	model = get_node_or_null("SkullDroneModel3D") as Node3D
	if not model:
		model = SkullDroneModel3DClass.new()
		model.name = "SkullDroneModel3D"
		add_child(model)

	# Аудио сканирования (электронные импульсы радара)
	scan_audio = AudioStreamPlayer3D.new()
	scan_audio.name = "ScanAudio"
	scan_audio.max_distance = 38.0
	scan_audio.volume_db = -2.0
	if ResourceLoader.exists("res://assets/audio/drone_scan.wav"):
		scan_audio.stream = load("res://assets/audio/drone_scan.wav")
	add_child(scan_audio)

	# Аудио бегства при старте волны (форсаж реактивных турбин)
	flee_audio = AudioStreamPlayer3D.new()
	flee_audio.name = "FleeAudio"
	flee_audio.max_distance = 60.0
	flee_audio.volume_db = 1.0
	if ResourceLoader.exists("res://assets/audio/drone_flee.wav"):
		flee_audio.stream = load("res://assets/audio/drone_flee.wav")
	add_child(flee_audio)

	# Аудио попадания по броне
	hit_audio = AudioStreamPlayer3D.new()
	hit_audio.name = "HitAudio"
	hit_audio.max_distance = 35.0
	hit_audio.volume_db = 0.0
	if ResourceLoader.exists("res://assets/audio/reload_click.wav"):
		hit_audio.stream = load("res://assets/audio/reload_click.wav")
	add_child(hit_audio)

	_find_spawner()

func _find_spawner() -> void:
	if not get_tree():
		return
	if get_tree().current_scene:
		spawner_ref = get_tree().current_scene.find_child("WaveSpawner", true, false)
	if not spawner_ref:
		spawner_ref = get_tree().get_first_node_in_group("wave_spawner")

func _physics_process(delta: float) -> void:
	if is_crashing:
		_process_crash(delta)
		return
	if is_dead:
		return

	hover_time += delta

	# Проверка: если началась волна врагов — дрон обязан немедленно улететь!
	if not is_fleeing and _check_should_flee():
		start_flee()

	# Режим бегства (дрон форсирует подъем в небо)
	if is_fleeing:
		_process_flee(delta)
		return

	# Нормальный режим: полет кругами вокруг каравана и игрока
	_process_orbit_and_scan(delta)

func _check_should_flee() -> bool:
	if spawner_ref and is_instance_valid(spawner_ref):
		if spawner_ref.get("wave_active") == true:
			return true
		if spawner_ref.get("current_phase") != null and int(spawner_ref.get("current_phase")) != 0: # Не CALM
			return true
	return false

func start_flee() -> void:
	if is_fleeing or is_dead or is_crashing:
		return
	is_fleeing = true
	_set_scanning(false)

	if flee_audio and flee_audio.stream:
		flee_audio.play()

	if model:
		model.is_fleeing = true

func _process_flee(delta: float) -> void:
	flee_timer += delta
	# Ускорение вверх и вперед в открытый космос / небо
	velocity.y = lerpf(velocity.y, 28.0, delta * 3.5)
	velocity.z = lerpf(velocity.z, -14.0, delta * 2.0)
	rotation_degrees.x = lerp_angle(deg_to_rad(rotation_degrees.x), deg_to_rad(-55.0), delta * 4.0)
	move_and_slide()

	# Когда улетел высоко в облака — удаляем
	if global_position.y >= 55.0 or flee_timer >= 3.0:
		queue_free()

func _process_orbit_and_scan(delta: float) -> void:
	var caravan := _get_caravan()
	var player  := _get_player()

	# Точка притяжения: центр масс между караваном и игроком
	var center_pos := Vector3.ZERO
	if caravan and player:
		center_pos = (caravan.global_position + player.global_position) * 0.5
	elif caravan:
		center_pos = caravan.global_position
	elif player:
		center_pos = player.global_position
	else:
		center_pos = global_position

	# Кружение по плавной орбите
	orbit_angle += orbit_speed * delta
	var target_x: float = center_pos.x + cos(orbit_angle) * orbit_radius
	var target_z: float = center_pos.z + sin(orbit_angle) * orbit_radius
	var target_y: float = center_pos.y + orbit_height + sin(hover_time * 2.2) * 0.45

	var target_pos := Vector3(target_x, target_y, target_z)
	var move_dir := (target_pos - global_position)
	var dist_to_target := move_dir.length()

	# Плавное движение к точке орбиты с легким покачиванием
	var fly_speed: float = clampf(dist_to_target * 2.4, 4.0, 14.0)
	velocity = velocity.lerp(move_dir.normalized() * fly_speed, delta * 4.5)
	move_and_slide()

	# Разворот лицом к цели наблюдения (к каравану или игроку)
	var look_target := center_pos + Vector3.UP * 1.2
	var dir_to_look := (look_target - global_position).normalized()
	if dir_to_look.length_squared() > 0.001:
		var target_yaw := atan2(-dir_to_look.x, -dir_to_look.z)
		rotation.y = lerp_angle(rotation.y, target_yaw + PI, delta * 4.0)
		rotation.x = lerp_angle(rotation.x, -dir_to_look.y * 0.75, delta * 3.5)
		# Легкий крен (roll) при поворотах по орбите
		rotation.z = lerp_angle(rotation.z, -sin(orbit_angle) * 0.18, delta * 3.0)

	# Логика сканирования: передаём цели в модель для наведения LiDAR-луча
	if model:
		var scan_pt := center_pos + Vector3(0.0, 0.8, 0.0)
		if caravan and player:
			var blend := 0.5 + 0.5 * sin(hover_time * 0.65)
			scan_pt = caravan.global_position.lerp(player.global_position, blend) + Vector3(0.0, 0.8, 0.0)
		model.scan_target_pos = scan_pt

	# Логика сканирования: если игрок или караван в зоне видимости (< 32м)
	scan_check_timer += delta
	if scan_check_timer >= 0.2:
		scan_check_timer = 0.0
		var dist_to_look: float = global_position.distance_to(center_pos)
		var can_scan: bool = dist_to_look <= 34.0 and not is_fleeing
		_set_scanning(can_scan)

	# Звуковое сопровождение и тактическое пробуждение спящих при активном сканировании
	_wake_toast_cd = maxf(0.0, _wake_toast_cd - delta)
	if is_scanning:
		scan_sound_timer += delta
		if scan_sound_timer >= 0.85:
			scan_sound_timer = 0.0
			if scan_audio and scan_audio.stream:
				scan_audio.pitch_scale = randf_range(0.96, 1.04)
				scan_audio.play()

		scan_wake_timer += delta
		if scan_wake_timer >= 2.4:
			scan_wake_timer = 0.0
			_pulse_wake_dormant_enemies(center_pos)
	else:
		scan_wake_timer = 0.0

func _pulse_wake_dormant_enemies(center_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var woke_any: bool = false
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and is_instance_valid(e) and e.get("is_dormant") == true:
			var en := e as Node3D
			if en.global_position.distance_to(center_pos) <= 30.0 or en.global_position.distance_to(global_position) <= 30.0:
				if e.has_method("wake_up"):
					e.wake_up(true)
					woke_any = true
	if woke_any and _wake_toast_cd <= 0.0:
		_wake_toast_cd = 8.0
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and p.has_method("notify_hud"):
				p.notify_hud("⚠️ ДРОН-ЧЕРЕП ПРОБУДИЛ СПЯЩИХ КИБОРГОВ!", Color(1.0, 0.35, 0.25))

func _set_scanning(val: bool) -> void:
	if is_scanning == val:
		return
	is_scanning = val

	if model:
		model.is_scanning = val

	# Сообщаем спавнеру волн об ускорении таймера
	if spawner_ref and is_instance_valid(spawner_ref):
		if spawner_ref.has_method("set_skull_drone_scanning"):
			spawner_ref.set_skull_drone_scanning(val)

func _get_caravan() -> Node3D:
	return get_tree().get_first_node_in_group("caravan") as Node3D

func _get_player() -> Node3D:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		return players[0] as Node3D
	return null

# =========================================================================
# УРОН, ХЭДШОТЫ И УНИЧТОЖЕНИЕ
# =========================================================================
func is_headshot_hit(hit_position: Vector3) -> bool:
	# Выстрел в лицо (оптический сенсор), лоб или верх черепа
	var local_hit: Vector3 = to_local(hit_position)
	if local_hit.y >= -0.05 and local_hit.z >= -0.15:
		return true
	return false

func take_damage(amount: int, hit_direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> bool:
	if is_dead:
		return false

	var is_headshot: bool = is_headshot_hit(hit_position)
	var final_amount: int = int(round(amount * 2.5)) if is_headshot else amount

	health -= final_amount

	# Звук попадания и импульс от пули
	if hit_audio and hit_audio.stream:
		hit_audio.pitch_scale = randf_range(0.9, 1.1)
		hit_audio.play()

	if hit_direction.length_squared() > 0.01:
		velocity += hit_direction.normalized() * 0.45

	if health <= 0:
		_die(hit_direction)
	return is_headshot

func hitscan_hit(damage: float, direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, weapon_name: String = "") -> bool:
	return take_damage(int(damage), direction, hit_position, weapon_name)

func projectile_hit(damage: float, direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, weapon_name: String = "") -> bool:
	return take_damage(int(damage), direction, hit_position, weapon_name)

func _die(hit_direction: Vector3 = Vector3.ZERO) -> void:
	if is_dead or is_crashing:
		return
	_start_crash(hit_direction)


func _start_crash(hit_direction: Vector3 = Vector3.ZERO) -> void:
	is_dead = true
	is_crashing = true
	crash_timer = 0.0
	_set_scanning(false)

	# Убираем из вражеских групп, но оставляем skull_drone до удара о землю
	remove_from_group("Enemies")
	remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 1 # Столкновение только с землёй/скалами

	# Снимаем ускорение с волн
	if spawner_ref and is_instance_valid(spawner_ref):
		if spawner_ref.has_method("set_skull_drone_scanning"):
			spawner_ref.set_skull_drone_scanning(false)

	# Награда курьеру: динары и 1 запчасть с корпуса дрона (без патронов!)
	if is_inside_tree() and (not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and not (p.get("is_dead") == true) and p.has_method("grant_combat_loot"):
				p.grant_combat_loot(10, 1)

	# Отбрасывает в сторону от выстрела и закручивает в падение
	var knock_dir := hit_direction.normalized() if hit_direction.length_squared() > 0.01 else Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	if knock_dir.length_squared() < 0.01:
		knock_dir = Vector3.RIGHT
	var side_dir := knock_dir.cross(Vector3.UP)
	if side_dir.length_squared() < 0.01:
		side_dir = Vector3.RIGHT
	else:
		side_dir = side_dir.normalized()
	side_dir *= (1.0 if randf() < 0.5 else -1.0)

	velocity = knock_dir * randf_range(9.5, 14.0) + side_dir * randf_range(4.5, 7.5) + Vector3.UP * randf_range(2.0, 3.8)
	crash_ang_vel = Vector3(randf_range(-8.5, 8.5), randf_range(-11.0, 11.0), randf_range(-9.5, 9.5))

	if model and model.has_method("start_crash"):
		model.start_crash()

	if hit_audio and hit_audio.stream:
		hit_audio.pitch_scale = 0.72
		hit_audio.play()
	if flee_audio and flee_audio.stream:
		flee_audio.pitch_scale = 1.1
		flee_audio.play()


func _process_crash(delta: float) -> void:
	crash_timer += delta
	velocity.y -= 15.5 * delta
	velocity.x = lerpf(velocity.x, 0.0, delta * 0.35)
	velocity.z = lerpf(velocity.z, 0.0, delta * 0.35)

	rotation += crash_ang_vel * delta
	if flee_audio and flee_audio.playing:
		flee_audio.pitch_scale = maxf(0.42, lerpf(flee_audio.pitch_scale, 0.42, delta * 1.4))

	move_and_slide()

	var floor_y := DesertGenerator.get_height(global_position.x, global_position.z) + 0.52
	if is_on_floor() or is_on_wall() or global_position.y <= floor_y or crash_timer >= 4.2:
		_detonate_on_impact()


func _detonate_on_impact() -> void:
	is_crashing = false
	var world_root: Node = get_tree().root if (is_inside_tree() and get_tree()) else get_parent()

	if model and model.has_method("detach_smoke_trail") and world_root:
		model.detach_smoke_trail(world_root)

	if is_inside_tree() and world_root:
		# 1. Звук взрыва при падении на песок
		var boom_audio := AudioStreamPlayer3D.new()
		boom_audio.name = "ExplosionAudio"
		boom_audio.max_distance = 55.0
		boom_audio.volume_db = 2.0
		if ResourceLoader.exists("res://assets/audio/explosion.wav"):
			boom_audio.stream = load("res://assets/audio/explosion.wav")
		elif ResourceLoader.exists("res://assets/audio/explosion.mp3"):
			boom_audio.stream = load("res://assets/audio/explosion.mp3")
		world_root.add_child(boom_audio)
		boom_audio.global_position = global_position
		boom_audio.play()
		boom_audio.finished.connect(boom_audio.queue_free)

		# 2. Кратер на песке и тряска камеры рядом
		var s_fx := get_node_or_null("/root/SandEffects")
		if s_fx and s_fx.has_method("add_explosion_crater"):
			s_fx.add_explosion_crater(global_position)
		for p in get_tree().get_nodes_in_group("player"):
			if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
				var p_dist: float = global_position.distance_to((p as Node3D).global_position)
				if p_dist <= 20.0 and p.has_method("add_camera_shake"):
					p.add_camera_shake(clampf(1.0 - p_dist / 20.0, 0.15, 1.0) * 0.25, 0.24)

		# 3. Огненный взрыв (GPUParticles3D) + разлёт обломков корпуса
		var exp_p := GPUParticles3D.new()
		exp_p.name = "DroneImpactExplosion"
		exp_p.emitting = false
		exp_p.one_shot = true
		exp_p.explosiveness = 0.96
		exp_p.amount = 42
		exp_p.lifetime = 0.85
		exp_p.visibility_aabb = AABB(Vector3(-4.0, -4.0, -4.0), Vector3(8.0, 8.0, 8.0))
		var e_pmat := ParticleProcessMaterial.new()
		e_pmat.direction = Vector3.UP
		e_pmat.spread = 180.0
		e_pmat.initial_velocity_min = 4.0
		e_pmat.initial_velocity_max = 10.5
		e_pmat.gravity = Vector3(0.0, -9.0, 0.0)
		exp_p.process_material = e_pmat
		var em := SphereMesh.new()
		em.radius = 0.08
		em.height = 0.16
		var e_mat := StandardMaterial3D.new()
		e_mat.albedo_color = Color(1.0, 0.50, 0.12)
		e_mat.emission_enabled = true
		e_mat.emission = Color(1.0, 0.35, 0.05)
		e_mat.emission_energy_multiplier = 4.2
		em.material = e_mat
		exp_p.draw_pass_1 = em
		world_root.add_child(exp_p)
		exp_p.global_position = global_position
		exp_p.emitting = true
		get_tree().create_timer(1.2).timeout.connect(func(): if is_instance_valid(exp_p): exp_p.queue_free())

		var gib_cls := load("res://scripts/gore_gib.gd")
		if gib_cls:
			gib_cls.spawn_burst(world_root, global_position + Vector3(0.0, 0.3, 0.0), Vector3.UP, 8, false, true)

	queue_free()
