extends AnimatableBody3D

class_name Caravan

# --- Константы и настройки ---
const MAX_HEALTH: int = 1000 # Увеличенное здоровье каравана (1000 HP) для высокой живучести в пустыне
const BASE_SPEED: float = 2.25 # 1/4 скорости ходьбы игрока (9.0 / 4)

signal health_changed(current: int, max_hp: int)
signal caravan_destroyed
signal caravan_respawned
signal caravan_blocked_status(blocked: bool, reason: String)
signal contract_changed(contract: Dictionary)
signal contract_completed(contract: Dictionary)
signal upgrades_changed(armor_lv: int, wheels_lv: int)

@export var move_speed: float = BASE_SPEED
@export var move_direction: Vector3 = Vector3(0.0, 0.0, -1.0) # Идет вперед вглубь пустыни

var max_health: int = MAX_HEALTH
var health: int = MAX_HEALTH
var armor_level: int = 0
var wheels_level: int = 0
var active_contract: Dictionary = {}
var delivered_contracts_count: int = 0
var is_destroyed: bool = false
var is_blocked: bool = false
var is_in_camp: bool = false
var is_player_halted: bool = false
var is_boosted: bool = false
var walk_phase: float = 0.0
var _route_victory_shown: bool = false

var track_dist: float = 0.0
var wheel_dust_timer: float = 0.0
var last_hoof_cycle: int = -1

var _net_sync_timer: float = 0.0
var _remote_target_pos: Vector3 = Vector3.ZERO
var _has_remote_target: bool = false
var _hit_grace_timer: float = 0.0
const MIN_DAMAGE_INTERVAL: float = 0.18 # Кулдаун между тиками урона от толпы

@onready var model: CaravanModel3D = $CaravanModel3D
@onready var hit_sound: AudioStreamPlayer3D = $HitSound
@onready var break_sound: AudioStreamPlayer3D = $BreakSound

var _creak_audio: AudioStreamPlayer3D = null
var _wagon_creak_timer: float = randf_range(4.0, 8.0)

func _get_sand_effects() -> Node:
	return get_node_or_null("/root/SandEffects")

func _enter_tree() -> void:
	add_to_group("caravan")

func _ready() -> void:
	sync_to_physics = false
	max_health = MAX_HEALTH
	health = max_health

	active_contract = {
		"title": "Медикаменты и вода",
		"destination_name": "Аванпост «Соляные Врата»",
		"target_z": -720.0,
		"weight_tier": "medium",
		"weight_kg": 240,
		"speed_mult": 1.0,
		"reward_dinars": 120,
		"reward_parts": 4,
		"completed": false
	}

	if model and model.has_method("set_cargo_visual"):
		model.set_cargo_visual("medium")

	health_changed.emit(health, max_health)
	contract_changed.emit(active_contract)

	if DisplayServer.get_name() != "headless":
		_creak_audio = AudioStreamPlayer3D.new()
		_creak_audio.name = "WagonCreakAudio"
		_creak_audio.max_distance = 22.0
		_creak_audio.unit_size = 4.0
		_creak_audio.volume_db = -14.0
		add_child(_creak_audio)

func get_max_health() -> int:
	return max_health

func get_weight_speed_multiplier() -> float:
	if active_contract.is_empty() or active_contract.get("completed", false):
		return 1.22
	var base_mult: float = float(active_contract.get("speed_mult", 1.0))
	if base_mult < 1.0:
		base_mult = minf(1.0, base_mult + float(wheels_level) * 0.06)
	return base_mult

func get_effective_speed() -> float:
	var spd: float = move_speed * (1.0 + float(wheels_level) * 0.12) * get_weight_speed_multiplier()
	var gmm = get_node_or_null("/root/GodModeManager")
	if gmm:
		spd = BASE_SPEED * gmm.caravan_speed_mult * (1.0 + float(wheels_level) * 0.12) * get_weight_speed_multiplier()
	if is_boosted:
		spd *= 10.0
	return spd

func get_distance_to_destination() -> float:
	if active_contract.is_empty() or active_contract.get("completed", false):
		return 0.0
	return maxf(0.0, global_position.z - float(active_contract.get("target_z", -720.0)))

func get_next_camp_z() -> float:
	var idx: int = int(floor(absf(global_position.z) / 720.0)) + 1
	return -float(idx) * 720.0

func get_base_name_for_z(tz: float) -> String:
	var idx: int = maxi(1, int(round(absf(tz) / 720.0)))
	match idx:
		1:
			return "Аванпост «Соляные Врата»"
		2:
			return "База «Каньон Шахдад»"
		3:
			return "Укрепление «Сектор Зар-9»"
		4:
			return "Форпост «Врата Тегерана»"
		_:
			return "Дальний Форпост #%d" % idx

func accept_contract(contract: Dictionary) -> void:
	active_contract = contract.duplicate(true)
	active_contract["completed"] = false
	if model and model.has_method("set_cargo_visual"):
		model.set_cargo_visual(str(active_contract.get("weight_tier", "medium")))
	contract_changed.emit(active_contract)
	_broadcast_meta()

func _collect_route_stats() -> Dictionary:
	var kills := 0
	var headshots := 0
	var juggs := 0
	var datapads := 0
	var dinars_earned := 0
	var elapsed_sec := 0
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p):
			kills = maxi(kills, int(p.get("enemies_killed_count") if p.get("enemies_killed_count") != null else 0))
			headshots = maxi(headshots, int(p.get("headshots_count") if p.get("headshots_count") != null else 0))
			juggs = maxi(juggs, int(p.get("juggernauts_killed_count") if p.get("juggernauts_killed_count") != null else 0))
			datapads = maxi(datapads, int(p.get("datapads_collected") if p.get("datapads_collected") != null else 0))
			dinars_earned = maxi(dinars_earned, int(p.get("total_dinars_earned") if p.get("total_dinars_earned") != null else 0))
			var st := int(p.get("run_start_time_msec") if p.get("run_start_time_msec") != null else 0)
			if st > 0:
				elapsed_sec = maxi(elapsed_sec, int((Time.get_ticks_msec() - st) / 1000))
			break
	return {
		"distance_m": int(round(absf(global_position.z))),
		"contracts": delivered_contracts_count,
		"kills": kills,
		"headshots": headshots,
		"juggernauts": juggs,
		"datapads": datapads,
		"dinars_earned": dinars_earned,
		"elapsed_sec": elapsed_sec,
	}

func check_contract_delivery(force_in_camp: bool = false) -> void:
	if active_contract.is_empty() or active_contract.get("completed", false):
		return
	var target_z: float = float(active_contract.get("target_z", -720.0))
	if force_in_camp or global_position.z <= target_z + 24.0:
		active_contract["completed"] = true
		delivered_contracts_count += 1
		var r_dinars: int = int(active_contract.get("reward_dinars", 100))
		var r_parts: int = int(active_contract.get("reward_parts", 3))
		var dest_name: String = str(active_contract.get("destination_name", "База"))
		if is_inside_tree() and (not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
			for p in get_tree().get_nodes_in_group("player"):
				if is_instance_valid(p) and not (p.get("is_dead") == true):
					if p.has_method("add_dinars"):
						p.add_dinars(r_dinars)
					if p.has_method("add_parts"):
						p.add_parts(r_parts)
					if p.has_method("notify_hud"):
						p.notify_hud("📦 ГРУЗ ДОСТАВЛЕН (%s)! +%d ДИН., +%d ЗАПЧ." % [dest_name, r_dinars, r_parts], Color(1.0, 0.88, 0.30))
		if is_inside_tree() and ResourceLoader.exists("res://assets/audio/wave_win.wav"):
			var ap := AudioStreamPlayer.new()
			ap.stream = load("res://assets/audio/wave_win.wav")
			ap.volume_db = -3.0
			get_tree().root.add_child(ap)
			ap.play()
			ap.finished.connect(ap.queue_free)
		if model and model.has_method("set_cargo_visual"):
			model.set_cargo_visual("empty")
		contract_completed.emit(active_contract)
		contract_changed.emit(active_contract)
		_broadcast_meta()
		if not _route_victory_shown and (delivered_contracts_count >= 3 or absf(global_position.z) >= 2160.0):
			_route_victory_shown = true
			var stats := _collect_route_stats()
			var show_summary := func():
				for p in get_tree().get_nodes_in_group("player"):
					if is_instance_valid(p):
						var hud_v := p.get_node_or_null("HUD")
						if hud_v and hud_v.has_method("show_route_summary"):
							hud_v.show_route_summary(true, stats)
							break
			var cm := get_tree().get_first_node_in_group("cutscene_manager")
			if cm and cm.has_method("play_victory_cutscene"):
				cm.play_victory_cutscene(self, show_summary)
			else:
				show_summary.call()

func heal_caravan(amount: int) -> void:
	health = mini(max_health, health + amount)
	if model and model.has_method("set_damage_state"):
		model.set_damage_state(float(health) / float(maxi(1, max_health)))
	health_changed.emit(health, max_health)
	if is_inside_tree() and multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		sync_caravan_state.rpc(global_position, health, is_blocked, is_destroyed, walk_phase)

func upgrade_armor() -> bool:
	if armor_level >= 3:
		return false
	armor_level += 1
	max_health += 250
	health = mini(max_health, health + 250)
	if model and model.has_method("set_armor_level"):
		model.set_armor_level(armor_level)
	if model and model.has_method("set_damage_state"):
		model.set_damage_state(float(health) / float(maxi(1, max_health)))
	health_changed.emit(health, max_health)
	upgrades_changed.emit(armor_level, wheels_level)
	_broadcast_meta()
	return true

func upgrade_wheels() -> bool:
	if wheels_level >= 3:
		return false
	wheels_level += 1
	if model and model.has_method("set_wheels_level"):
		model.set_wheels_level(wheels_level)
	upgrades_changed.emit(armor_level, wheels_level)
	_broadcast_meta()
	return true

func _broadcast_meta() -> void:
	if is_inside_tree() and multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		sync_caravan_meta.rpc(max_health, armor_level, wheels_level, active_contract)

@rpc("authority", "reliable")
func sync_caravan_meta(s_max_hp: int, s_armor: int, s_wheels: int, s_contract: Dictionary) -> void:
	max_health = s_max_hp
	armor_level = s_armor
	wheels_level = s_wheels
	active_contract = s_contract.duplicate(true)
	if model:
		if model.has_method("set_armor_level"):
			model.set_armor_level(armor_level)
		if model.has_method("set_wheels_level"):
			model.set_wheels_level(wheels_level)
		if model.has_method("set_cargo_visual"):
			var tier: String = "empty" if active_contract.get("completed", false) else str(active_contract.get("weight_tier", "medium"))
			model.set_cargo_visual(tier)
		if model.has_method("set_damage_state"):
			model.set_damage_state(float(health) / float(maxi(1, max_health)))
	health_changed.emit(health, max_health)
	upgrades_changed.emit(armor_level, wheels_level)
	contract_changed.emit(active_contract)

func toggle_boost() -> void:
	set_boost(not is_boosted)

func set_boost(val: bool) -> void:
	is_boosted = val
	if is_inside_tree():
		var gmm = get_node_or_null("/root/GodModeManager")
		if gmm and gmm.has_method("show_toast"):
			gmm.show_toast("🐎 DEV: ОСЕЛ РАЗОГНАН В 10 РАЗ! (22.5 м/с)" if is_boosted else "🐪 DEV: ОСЕЛ ПЕРЕШЕЛ НА ШАГ (2.25 м/с)")
		if multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			sync_caravan_boost.rpc(is_boosted)

@rpc("authority", "reliable")
func sync_caravan_boost(boosted: bool) -> void:
	is_boosted = boosted

func _physics_process(delta: float) -> void:
	if _hit_grace_timer > 0.0:
		_hit_grace_timer = maxf(0.0, _hit_grace_timer - delta)

	# Если мы клиент в мультиплеере — интерполируем к координатам сервера
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		if _has_remote_target:
			var prev_pos := global_position
			var lerp_rate: float = 28.0 if is_boosted else 14.0
			global_position = global_position.lerp(_remote_target_pos, delta * lerp_rate)
			var moved_dist: float = global_position.distance_to(prev_pos)
			var is_moving: bool = (not is_destroyed and not is_blocked)

			if is_moving:
				var client_speed: float = move_speed * (10.0 if is_boosted else 1.0)
				walk_phase += delta * (client_speed * 1.5)
				track_dist += moved_dist
				if track_dist >= 0.85:
					track_dist = 0.0
					var se := _get_sand_effects()
					if se and se.has_method("add_caravan_wheel_tracks"):
						se.add_caravan_wheel_tracks(global_position, move_direction)

			var client_front_h := DesertGenerator.get_height(global_position.x, global_position.z - 2.5)
			var client_back_h := DesertGenerator.get_height(global_position.x, global_position.z + 2.5)
			var client_pitch := atan2(client_back_h - client_front_h, 5.0)
			rotation.x = lerp_angle(rotation.x, client_pitch, delta * 6.0)

			if model:
				model.update_animation(delta, is_moving, move_speed if is_moving else 0.0, walk_phase)
		return

	var was_blocked := is_blocked
	var road_blocked := _check_road_obstacles()
	is_blocked = road_blocked or is_in_camp or is_player_halted
	if is_blocked != was_blocked:
		var status_text := "ДОРОГА ЗАБЛОКИРОВАНА!"
		if is_in_camp:
			status_text = "ПРИВАЛ В ЛАГЕРЕ ВЫЖИВШИХ"
		elif is_player_halted:
			status_text = "ПОЛЕВОЙ ПРИВАЛ · [X] В ПУТЬ"
		caravan_blocked_status.emit(is_blocked, status_text if is_blocked else "")

	# Сетевая синхронизация состояния каравана (10 раз в сек)
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_net_sync_timer += delta
		if _net_sync_timer >= 0.1:
			_net_sync_timer = 0.0
			sync_caravan_state.rpc(global_position, health, is_blocked, is_destroyed, walk_phase)

	if is_destroyed or is_blocked:
		if model:
			model.update_animation(delta, false, 0.0, walk_phase)
		return

	var current_move_speed: float = get_effective_speed()

	var step := move_direction.normalized() * (current_move_speed * delta)
	global_position += step
	check_contract_delivery(false)

	# Следование рельефу песчаных дюн (высота и наклон повозки)
	var target_y := DesertGenerator.get_height(global_position.x, global_position.z)
	var y_lerp_spd: float = 24.0 if (is_boosted or current_move_speed > 5.0) else 12.0
	global_position.y = lerpf(global_position.y, target_y, minf(1.0, delta * y_lerp_spd))

	var front_h := DesertGenerator.get_height(global_position.x, global_position.z - 2.5)
	var back_h := DesertGenerator.get_height(global_position.x, global_position.z + 2.5)
	var target_pitch := atan2(back_h - front_h, 5.0)
	var pitch_lerp_spd: float = 16.0 if (is_boosted or current_move_speed > 5.0) else 6.0
	rotation.x = lerp_angle(rotation.x, target_pitch, minf(1.0, delta * pitch_lerp_spd))

	walk_phase += delta * (current_move_speed * 1.5)

	if _creak_audio and not _creak_audio.playing:
		_wagon_creak_timer -= delta
		if _wagon_creak_timer <= 0.0:
			_wagon_creak_timer = randf_range(5.5, 11.5)
			var creak_snd := SfxBank.pick("wagon_creak")
			if creak_snd:
				_creak_audio.stream = creak_snd
				_creak_audio.pitch_scale = randf_range(0.85, 1.08)
				_creak_audio.play()

	# 1. Следы колес повозки на песке (каждые 0.85м пути)
	track_dist += current_move_speed * delta
	var se := _get_sand_effects()
	if track_dist >= 0.85:
		track_dist = 0.0
		if se and se.has_method("add_caravan_wheel_tracks"):
			se.add_caravan_wheel_tracks(global_position, move_direction)

	# 2. Клубы пыли из-под катящихся по песку колес
	wheel_dust_timer += delta
	if wheel_dust_timer >= 0.35:
		wheel_dust_timer = 0.0
		var right := move_direction.normalized().cross(Vector3.UP).normalized()
		if se and se.has_method("spawn_dust_puff"):
			se.spawn_dust_puff(global_position - right * 1.18 + Vector3(0.0, 0.05, 1.2), 0.45)
			se.spawn_dust_puff(global_position + right * 1.18 + Vector3(0.0, 0.05, 1.2), 0.45)

	# 3. Следы копыт осла при шаге
	var hoof_cycle: int = int(floor((walk_phase * 4.0) / PI))
	if hoof_cycle != last_hoof_cycle:
		last_hoof_cycle = hoof_cycle
		var is_pair_a := (hoof_cycle % 2 == 0)
		if is_pair_a:
			var fl_pos: Vector3 = global_transform * Vector3(-0.24, 0.0, -4.68)
			var br_pos: Vector3 = global_transform * Vector3(0.24, 0.0, -3.72)
			if se:
				se.add_hoofprint(fl_pos, move_direction)
				se.add_hoofprint(br_pos, move_direction)
				se.spawn_dust_puff(fl_pos, 0.35)
		else:
			var fr_pos: Vector3 = global_transform * Vector3(0.24, 0.0, -4.68)
			var bl_pos: Vector3 = global_transform * Vector3(-0.24, 0.0, -3.72)
			if se:
				se.add_hoofprint(fr_pos, move_direction)
				se.add_hoofprint(bl_pos, move_direction)
				se.spawn_dust_puff(fr_pos, 0.35)

	if model:
		model.update_animation(delta, true, current_move_speed, walk_phase)


func _check_road_obstacles() -> bool:
	var obstacles := get_tree().get_nodes_in_group("road_obstacle")
	if obstacles.is_empty():
		return false

	var fwd := move_direction.normalized()
	for obs in obstacles:
		if is_instance_valid(obs) and obs is Node3D:
			var to_obs: Vector3 = (obs as Node3D).global_position - global_position
			var forward_dist: float = to_obs.dot(fwd)
			# Препятствие на расстоянии от 2.0 до 8.5м впереди и в пределах ширины дороги (< 3.8м)
			if forward_dist > 2.0 and forward_dist < 8.5:
				var side_dist: float = (to_obs - fwd * forward_dist).length()
				if side_dist < 3.8:
					return true
	return false

# Возвращает позицию спавна внутри кузова повозки (для игрока)
func get_cargo_spawn_position() -> Vector3:
	return global_transform * Vector3(0.0, 1.15, 0.3)

func set_in_camp(in_camp: bool) -> void:
	is_in_camp = in_camp
	if in_camp:
		is_player_halted = false
	var road_blocked := _check_road_obstacles()
	is_blocked = road_blocked or is_in_camp or is_player_halted
	var status_text := "ДОРОГА ЗАБЛОКИРОВАНА!"
	if is_in_camp:
		status_text = "ПРИВАЛ В ЛАГЕРЕ ВЫЖИВШИХ"
	elif is_player_halted:
		status_text = "ПОЛЕВОЙ ПРИВАЛ · [X] В ПУТЬ"
	caravan_blocked_status.emit(is_blocked, status_text if is_blocked else "")

func toggle_player_halt() -> bool:
	if is_destroyed or is_in_camp:
		return false
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		rpc_id(1, "request_toggle_player_halt")
		return not is_player_halted
	is_player_halted = not is_player_halted
	var road_blocked := _check_road_obstacles()
	is_blocked = road_blocked or is_in_camp or is_player_halted
	var status_text := "ДОРОГА ЗАБЛОКИРОВАНА!" if road_blocked else ("ПОЛЕВОЙ ПРИВАЛ · [X] В ПУТЬ" if is_player_halted else "")
	caravan_blocked_status.emit(is_blocked, status_text)
	return is_player_halted

@rpc("any_peer", "reliable")
func request_toggle_player_halt() -> void:
	if multiplayer.is_server():
		toggle_player_halt()

func take_damage(amount: int, hit_direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	if is_destroyed or CutsceneManager.is_cutscene_active(get_tree()):
		return
	if get_node_or_null("/root/GodModeManager") and get_node("/root/GodModeManager").caravan_god_mode:
		return

	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		rpc_id(1, "request_caravan_damage", amount, hit_direction, hit_position)
		return

	# Защита от спама одновременных тиков урона от толпы
	if _hit_grace_timer > 0.0:
		return
	_hit_grace_timer = MIN_DAMAGE_INTERVAL

	var dmg: int = maxi(1, int(round(float(amount) * maxf(0.55, 1.0 - float(armor_level) * 0.15))))
	health = maxi(0, health - dmg)
	if model and model.has_method("set_damage_state"):
		model.set_damage_state(float(health) / float(maxi(1, max_health)))
	health_changed.emit(health, max_health)

	_spawn_wood_splinters(hit_position if hit_position != Vector3.ZERO else global_position + Vector3(0.0, 1.0, 0.0), hit_direction)

	if hit_sound and not hit_sound.playing:
		var hit_snd := SfxBank.pick("hit_metal" if armor_level >= 1 else "hit_wood")
		if hit_snd:
			hit_sound.stream = hit_snd
		hit_sound.pitch_scale = randf_range(0.82, 1.04)
		hit_sound.play()

	if is_inside_tree():
		for p in get_tree().get_nodes_in_group("player"):
			if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
				if global_position.distance_to((p as Node3D).global_position) <= 12.0 and p.has_method("add_camera_shake"):
					p.add_camera_shake(0.16, 0.18)

	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		sync_caravan_state.rpc(global_position, health, is_blocked, is_destroyed, walk_phase)

	if health <= 0:
		_on_caravan_destroyed()

@rpc("any_peer", "reliable")
func request_caravan_damage(amount: int, hit_direction: Vector3, hit_position: Vector3) -> void:
	if multiplayer.is_server():
		take_damage(amount, hit_direction, hit_position)

func hitscan_hit(damage: float, hit_direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, weapon_name: String = "") -> void:
	take_damage(int(damage), hit_direction, hit_position, weapon_name)

func projectile_hit(damage: float, hit_direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, weapon_name: String = "") -> void:
	take_damage(int(damage), hit_direction, hit_position, weapon_name)

func _spawn_wood_splinters(pos: Vector3, hit_direction: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.name = "WoodSplinters"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 16
	p.lifetime = 0.6
	p.visibility_aabb = AABB(Vector3(-2.0, -2.0, -2.0), Vector3(4.0, 4.0, 4.0))

	var spray_dir := Vector3.UP
	if hit_direction.length_squared() > 0.01:
		spray_dir += -hit_direction.normalized() * 0.6
	p.direction = spray_dir.normalized()
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0.0, -9.8, 0.0)

	var splinter_mat := StandardMaterial3D.new()
	splinter_mat.albedo_color = Color(0.55, 0.38, 0.22, 1.0)
	splinter_mat.roughness = 0.9

	var splinter_mesh := BoxMesh.new()
	splinter_mesh.size = Vector3(0.05, 0.05, 0.12)
	splinter_mesh.material = splinter_mat
	p.mesh = splinter_mesh

	get_parent().add_child(p)
	p.global_position = pos
	p.restart()
	p.emitting = true

	var timer := get_tree().create_timer(p.lifetime + 0.1)
	timer.timeout.connect(func(): if is_instance_valid(p): p.queue_free())

func _on_caravan_destroyed() -> void:
	is_destroyed = true
	caravan_destroyed.emit()

	var stats := _collect_route_stats()
	# 1. Убиваем игроков
	var players: Array = get_tree().get_nodes_in_group("player")
	for p: Node in players:
		if is_instance_valid(p) and p.has_method("take_damage"):
			p.take_damage(9999)

	# 2. Сбрасываем игру до волны 0
	var spawner: Node = get_tree().current_scene.get_node_or_null("WaveSpawner")
	if spawner and spawner.has_method("reset_to_wave_zero"):
		spawner.reset_to_wave_zero()

	# 3. Показываем катсцену гибели каравана и итоговый экран рейса (поражение)
	var show_defeat := func():
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p):
				var hud_d := p.get_node_or_null("HUD")
				if hud_d and hud_d.has_method("show_route_summary"):
					hud_d.show_route_summary(false, stats)
					return
	var cm_def := get_tree().get_first_node_in_group("cutscene_manager")
	if cm_def and cm_def.has_method("play_defeat_cutscene"):
		cm_def.play_defeat_cutscene(self, show_defeat)
		return
	await get_tree().create_timer(1.5).timeout
	show_defeat.call()

	# Резервное восстановление каравана
	await get_tree().create_timer(1.5).timeout
	health = max_health
	is_destroyed = false
	if model and model.has_method("set_damage_state"):
		model.set_damage_state(1.0)
	health_changed.emit(health, max_health)
	caravan_respawned.emit()

# --- СЕТЕВАЯ СИНХРОНИЗАЦИЯ КАРАВАНА ---
func send_full_sync_to_peer(peer_id: int) -> void:
	rpc_id(peer_id, "sync_full_caravan_state", global_position, health, is_blocked, is_destroyed, walk_phase, is_boosted)
	rpc_id(peer_id, "sync_caravan_meta", max_health, armor_level, wheels_level, active_contract)

@rpc("authority", "reliable")
func sync_full_caravan_state(pos: Vector3, hp: int, blocked: bool, destroyed: bool, s_walk_phase: float = 0.0, boosted: bool = false) -> void:
	global_position = pos
	_remote_target_pos = pos
	_has_remote_target = true
	walk_phase = s_walk_phase
	health = hp
	set_boost(boosted)
	health_changed.emit(health, max_health)
	if is_blocked != blocked:
		is_blocked = blocked
		caravan_blocked_status.emit(is_blocked, "ДОРОГА ЗАБЛОКИРОВАНА!" if is_blocked else "")
	is_destroyed = destroyed

@rpc("authority", "unreliable")
func sync_caravan_state(pos: Vector3, hp: int, blocked: bool, destroyed: bool, s_walk_phase: float = 0.0) -> void:
	if multiplayer.is_server():
		return
	_remote_target_pos = pos
	_has_remote_target = true
	if absf(walk_phase - s_walk_phase) > 1.2:
		walk_phase = s_walk_phase
	if health != hp:
		health = hp
		health_changed.emit(health, max_health)
	if is_blocked != blocked:
		is_blocked = blocked
		caravan_blocked_status.emit(is_blocked, "ДОРОГА ЗАБЛОКИРОВАНА!" if is_blocked else "")
	if is_destroyed != destroyed:
		is_destroyed = destroyed
		if is_destroyed:
			caravan_destroyed.emit()
		else:
			caravan_respawned.emit()
