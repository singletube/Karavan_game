extends CharacterBody3D

# --- Сигналы ---
signal enemy_died

# --- Тип зомби ---
@export_enum("Walker", "Runner", "Brute", "Crawler", "Spitter", "Screamer", "Exploder", "Juggernaut", "Rifleman", "Lasergunner") var zombie_type : String = "Walker":
	set(val):
		zombie_type = val
		if is_node_ready():
			_init_zombie_type()

# --- Параметры движения и боя ---
const GRAVITY       := 20.0
const CHASE_RANGE   := 150.0 # Дальний радиус обнаружения каравана для раннего марша
const GoreGibClass  := preload("res://scripts/gore_gib.gd")

var move_speed      : float = 3.2
var max_hp          : int   = 75
var attack_dmg      : int   = 15
var attack_cooldown : float = 1.1
var attack_reach    : float = 2.2

# --- Обход препятствий (Obstacle Avoidance & Steering) ---
var avoidance_dir          : Vector3 = Vector3.ZERO
var avoidance_timer        : float   = 0.0
var stuck_detect_timer     : float   = 0.0
var stuck_accum_time       : float   = 0.0
var last_check_pos         : Vector3 = Vector3.ZERO
var preferred_detour_sign  : float   = 1.0

# --- Ноды ---
@onready var sprite          : Sprite3D            = $Sprite3D
@onready var cyborg_model_3d : Node3D              = $CyborgModel3D
@onready var shape           : CollisionShape3D    = $CollisionShape3D
@onready var hit_sound       : AudioStreamPlayer3D = $HitSound
@onready var die_sound       : AudioStreamPlayer3D = $DieSound
@onready var nav_agent       : NavigationAgent3D   = $NavigationAgent3D

# --- Звуки зомби (основные пулы в SfxBank) ---
var snd_acid         : AudioStream = preload("res://assets/audio/zombie_acid.wav")
var _cyber_sfx_timer : float = randf_range(3.5, 9.5)
var _strafe_sign     : float = 1.0 if randf() < 0.5 else -1.0
var _ai_tick_timer   : float = randf_range(0.0, 0.22)
var _sep_vec         : Vector3 = Vector3.ZERO
var _patrol_origin   : Vector3 = Vector3.ZERO
var _patrol_target   : Vector3 = Vector3.ZERO
var _patrol_wait     : float = 0.0
var _investigate_pos : Vector3 = Vector3.ZERO
var _investigate_timer: float = 0.0
var _flank_sign      : float = 1.0 if randf() < 0.5 else -1.0
var _flank_enabled   : bool = false
var _aggro_target    : Node3D = null
var _aggro_timer     : float = 0.0
var _has_los         : bool = true
var _leap_cd         : float = 2.0
var _charge_cd       : float = 5.5
var _charge_windup   : float = 0.0
var _charge_time     : float = 0.0
var _charge_dir      : Vector3 = Vector3.ZERO
var _rally_timer     : float = 0.0
var _overheat_active : bool = false
var _overheat_fx_cd  : float = 0.0
var _juke_timer      : float = 0.0
var _dodge_cd        : float = 1.5
var _steer_dir       : Vector3 = Vector3.ZERO
var _cover_pos       : Vector3 = Vector3.ZERO
var _has_cover       : bool = false
var _cover_timer     : float = 0.0
var _cover_search_cd : float = 0.0
var _peek_timer      : float = 0.0
var _leap_windup     : float = 0.0
var _leap_dir        : Vector3 = Vector3.ZERO
var _walker_lunge_cd : float = 2.0
var _walker_lunge_t  : float = 0.0

# --- Кадры спрайт-листа (10 кадров) ---
const FRAME_IDLE       := 0
const FRAMES_WALK      := [1, 2, 3, 4]
const FRAMES_ATTACK    := [5, 6]
const FRAME_HURT       := 7
const FRAME_DIE1       := 8
const FRAME_DEAD       := 9

# --- Состояние ---
var health          := 75
var attack_timer    : float = 0.4 # Небольшая начальная пауза перед первой атакой
var is_winding_up   : bool  = false
var hurt_timer      := 0.0
var walk_timer      := 0.0
var _last_hit_was_headshot : bool    = false
var _last_hit_dir          : Vector3 = Vector3.ZERO
var _last_hit_pos          : Vector3 = Vector3.ZERO
var _last_hit_damage       : int     = 0
var _last_hit_zone         : String  = "torso"
var _last_hit_weapon       : String  = ""
var _limb_damage           : Dictionary = {"arm_l": 0, "arm_r": 0, "leg_l": 0, "leg_r": 0}
static var _hitstop_active : bool    = false
var walk_frame_i    := 0
var is_dead         := false
var is_dormant      : bool = false
var is_buried       : bool = false
var wake_up_timer   : float = 0.0
var _dormant_scan_timer: float = 0.0
var _laser_telegraph_mesh: MeshInstance3D = null
var _burst_active   : bool = false
var player          : Node3D = null

# --- Сетевая интерполяция для клиентов ---
var target_pos      : Vector3 = Vector3.ZERO
var target_rot_y    : float = 0.0
var remote_spd      : float = 0.0
var remote_is_atk   : bool = false
var remote_is_hurt  : bool = false
var remote_windup   : bool = false

enum EnemyState { IDLE, PATROL, INVESTIGATE, CHASE, FLANK, TAKE_COVER, PEEK_FIRE, RETREAT, ATTACK, DEAD, DORMANT }
var state : EnemyState = EnemyState.IDLE

func net_sync(pos: Vector3, rot_y: float, spd: float, is_atk: bool, is_hurt: bool, windup: bool = false) -> void:
	target_pos = pos
	target_rot_y = rot_y
	remote_spd = spd
	remote_is_atk = is_atk
	remote_is_hurt = is_hurt
	remote_windup = windup

func _ready() -> void:
	add_to_group("enemy")
	_patrol_origin = global_position
	_flank_enabled = (zombie_type in ["Runner", "Crawler"] or (zombie_type == "Walker" and randf() < 0.45))
	if cyborg_model_3d:
		cyborg_model_3d.hide()
	_init_zombie_type()

	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.pixel_size = 0.01
	sprite.hframes = 10
	sprite.vframes = 1
	sprite.frame = FRAME_IDLE
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.alpha_cut = Sprite3D.ALPHA_CUT_DISCARD

	if nav_agent and not nav_agent.velocity_computed.is_connected(_on_velocity_computed):
		nav_agent.velocity_computed.connect(_on_velocity_computed)
	if die_sound:
		die_sound.stream = SfxBank.pick("zombie_die")
	if hit_sound:
		hit_sound.stream = SfxBank.pick("zombie_bite")

func _init_zombie_type() -> void:
	if cyborg_model_3d:
		cyborg_model_3d.setup_type(zombie_type)
		cyborg_model_3d.show()
	if sprite:
		sprite.hide()

	match zombie_type:
		"Runner":
			move_speed = 5.6
			max_hp = 45
			attack_dmg = 10
			attack_cooldown = 0.65
			attack_reach = 2.0
			scale = Vector3(0.88, 0.88, 0.88)

		"Brute":
			move_speed = 1.8
			max_hp = 220
			attack_dmg = 35
			attack_cooldown = 1.6
			attack_reach = 2.6
			scale = Vector3(1.35, 1.35, 1.35)

		"Crawler":
			move_speed = 2.4
			max_hp = 55
			attack_dmg = 12
			attack_cooldown = 0.8
			attack_reach = 1.8
			scale = Vector3(0.75, 0.75, 0.75)

		"Spitter":
			move_speed = 2.0
			max_hp = 65
			attack_dmg = 20
			attack_cooldown = 2.5
			attack_reach = 15.0
			scale = Vector3(1.0, 1.0, 1.0)

		"Screamer":
			move_speed = 3.5
			max_hp = 40
			attack_dmg = 8
			attack_cooldown = 3.0
			attack_reach = 8.0
			scale = Vector3(1.1, 1.1, 1.1)

		"Exploder":
			move_speed = 4.2
			max_hp = 50
			attack_dmg = 80
			attack_cooldown = 999.0
			attack_reach = 2.5
			scale = Vector3(1.15, 1.15, 1.15)

		"Juggernaut":
			move_speed = 2.65
			max_hp = 560
			attack_dmg = 42
			attack_cooldown = 1.9
			attack_reach = 2.8
			scale = Vector3(1.68, 1.68, 1.68)

		"Rifleman":
			move_speed = 2.95
			max_hp = 85
			attack_dmg = 7
			attack_cooldown = 2.35
			attack_reach = 22.0
			scale = Vector3(1.0, 1.0, 1.0)

		"Lasergunner":
			move_speed = 2.55
			max_hp = 135
			attack_dmg = 22
			attack_cooldown = 3.2
			attack_reach = 28.0
			scale = Vector3(1.08, 1.08, 1.08)

		_: # Walker (Штурмовой Киборг)
			move_speed = 3.2
			max_hp = 75
			attack_dmg = 15
			attack_cooldown = 1.1
			attack_reach = 2.2
			scale = Vector3(1.0, 1.0, 1.0)

	health = max_hp
	_flank_enabled = (zombie_type in ["Runner", "Crawler"] or (zombie_type == "Walker" and randf() < 0.45))

func _physics_process(delta: float) -> void:
	if is_dead:
		if cyborg_model_3d and cyborg_model_3d.visible:
			cyborg_model_3d.update_animation(delta, false, 0.0, false, false, true)
		return

	# На клиентах мультиплеера врагами управляет сервер (интерполяция)
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		if target_pos != Vector3.ZERO:
			global_position = global_position.lerp(target_pos, minf(delta * 16.0, 1.0))
			rotation.y = lerp_angle(rotation.y, target_rot_y, minf(delta * 16.0, 1.0))

		if cyborg_model_3d and cyborg_model_3d.visible:
			cyborg_model_3d.update_animation(delta, remote_spd > 0.1, remote_spd, remote_is_atk, remote_is_hurt, false, remote_windup, is_dormant)

		return

	if is_dormant:
		_apply_gravity(delta)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if cyborg_model_3d and cyborg_model_3d.visible:
			cyborg_model_3d.update_animation(delta, false, 0.0, false, false, false, false, true)
		_dormant_scan_timer += delta
		if _dormant_scan_timer >= 0.25:
			_dormant_scan_timer = 0.0
			_check_dormant_proximity_wake()
		return

	if wake_up_timer > 0.0:
		wake_up_timer = maxf(0.0, wake_up_timer - delta)
		_apply_gravity(delta)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_update_target_and_state()
		if cyborg_model_3d and cyborg_model_3d.visible:
			cyborg_model_3d.update_animation(delta, false, 0.0, false, false, false, false, false)
			if player and is_instance_valid(player):
				var look_pos := Vector3(player.global_position.x, global_position.y, player.global_position.z)
				if global_position.distance_squared_to(look_pos) > 0.05:
					cyborg_model_3d.look_at(look_pos, Vector3.UP)
					cyborg_model_3d.rotate_y(PI)
		return

	# Кулдаун удара и тактические таймеры тикают каждый кадр
	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
	if _aggro_timer > 0.0:
		_aggro_timer = maxf(0.0, _aggro_timer - delta)
		if _aggro_timer <= 0.0:
			_aggro_target = null
	if _investigate_timer > 0.0:
		_investigate_timer = maxf(0.0, _investigate_timer - delta)
	if _leap_cd > 0.0:
		_leap_cd = maxf(0.0, _leap_cd - delta)
	if _charge_cd > 0.0:
		_charge_cd = maxf(0.0, _charge_cd - delta)
	if _rally_timer > 0.0:
		_rally_timer = maxf(0.0, _rally_timer - delta)
	if _juke_timer > 0.0:
		_juke_timer = maxf(0.0, _juke_timer - delta)
	if _dodge_cd > 0.0:
		_dodge_cd = maxf(0.0, _dodge_cd - delta)
	if _cover_search_cd > 0.0:
		_cover_search_cd = maxf(0.0, _cover_search_cd - delta)
	if _walker_lunge_cd > 0.0:
		_walker_lunge_cd = maxf(0.0, _walker_lunge_cd - delta)
	if _walker_lunge_t > 0.0:
		_walker_lunge_t = maxf(0.0, _walker_lunge_t - delta)

	_ai_tick_timer -= delta
	if _ai_tick_timer <= 0.0:
		_ai_tick_timer = 0.15
		_ai_tick()

	if zombie_type == "Exploder" and _overheat_active:
		_overheat_fx_cd -= delta
		if _overheat_fx_cd <= 0.0:
			_overheat_fx_cd = 0.28
			_spawn_exploder_overheat_sparks()

	# Периодические кибер-звуки сервоприводов, скрежета металла и роботизированной речи
	_cyber_sfx_timer -= delta
	if _cyber_sfx_timer <= 0.0:
		_cyber_sfx_timer = randf_range(4.5, 11.5)
		if hit_sound and not hit_sound.playing and player and is_instance_valid(player) and global_position.distance_squared_to(player.global_position) < 900.0:
			var roll_sfx: float = randf()
			var key_sfx: String = "zombie_groan"
			var is_voice: bool = (roll_sfx < 0.45)
			if not is_voice:
				var r2: float = randf()
				if r2 < 0.28:
					key_sfx = "cyber_hydraulic"
				elif r2 < 0.54:
					key_sfx = "cyber_chatter"
				elif r2 < 0.78:
					key_sfx = "metal_scrape"
				else:
					key_sfx = "metal_clang"
			var st_cyber := SfxBank.pick(key_sfx)
			if st_cyber:
				hit_sound.stream = st_cyber
				hit_sound.pitch_scale = _get_voice_pitch() if is_voice else randf_range(0.84, 1.12)
				hit_sound.volume_db = -8.0 if is_voice else -10.0
				hit_sound.play()

	_apply_gravity(delta)
	_update_target_and_state()
	_process_movement_and_animation(delta)

	# Поворот 3D модели: в бою/отступлении/выглядывании — лицом к цели, на марше — по движению
	if cyborg_model_3d and cyborg_model_3d.visible:
		var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
		var is_moving: bool = (horizontal_speed > 0.15)
		var is_atk: bool = (state == EnemyState.ATTACK and is_winding_up) or (_charge_windup > 0.0) or (_leap_windup > 0.0)
		var is_hurting: bool = (hurt_timer > 0.0)
		cyborg_model_3d.update_animation(delta, is_moving, horizontal_speed, is_atk, is_hurting, false, is_winding_up or _charge_windup > 0.0 or _leap_windup > 0.0)

		var face_target: bool = (
			state == EnemyState.ATTACK
			or state == EnemyState.RETREAT
			or state == EnemyState.PEEK_FIRE
			or ((zombie_type in ["Rifleman", "Lasergunner", "Spitter"]) and player != null and is_instance_valid(player) and _has_los)
		)
		var move_dir := velocity
		move_dir.y = 0.0
		if face_target and player and is_instance_valid(player):
			var raw_look: Vector3 = _get_caravan_hull_look_pos(player) if player.is_in_group("caravan") else player.global_position
			var look_pos: Vector3 = Vector3(raw_look.x, global_position.y, raw_look.z)
			if global_position.distance_squared_to(look_pos) > 0.05:
				cyborg_model_3d.look_at(look_pos, Vector3.UP)
				cyborg_model_3d.rotate_y(PI)
		elif move_dir.length_squared() > 0.15:
			var look_pos: Vector3 = global_position + move_dir.normalized()
			cyborg_model_3d.look_at(look_pos, Vector3.UP)
			cyborg_model_3d.rotate_y(PI) # Разворот лицом вперед
		elif player and is_instance_valid(player):
			var raw_look2: Vector3 = _get_caravan_hull_look_pos(player) if player.is_in_group("caravan") else player.global_position
			var look_pos: Vector3 = Vector3(raw_look2.x, global_position.y, raw_look2.z)
			if global_position.distance_squared_to(look_pos) > 0.05:
				cyborg_model_3d.look_at(look_pos, Vector3.UP)
				cyborg_model_3d.rotate_y(PI)

	move_and_slide()

	# Реакция на соприкосновения с препятствиями (баррикады, обломки, скалы): скольжение вокруг
	if (state == EnemyState.CHASE or state == EnemyState.FLANK or state == EnemyState.INVESTIGATE or state == EnemyState.PATROL) and is_on_wall():
		var col_count := get_slide_collision_count()
		for i in range(col_count):
			var col := get_slide_collision(i)
			var collider := col.get_collider()
			if collider == player:
				continue
			if collider is Node:
				var c_node := collider as Node
				if c_node.is_in_group("player"):
					continue
				if c_node.is_in_group("caravan") and player != null and player.is_in_group("caravan"):
					continue
			var n := col.get_normal()
			if n.y > 0.55:
				continue
			n.y = 0.0
			if n.length_squared() > 0.01:
				n = n.normalized()
				var direct := (player.global_position - global_position) if player else -n
				direct.y = 0.0
				var t1 := Vector3(-n.z, 0.0, n.x).normalized()
				var t2 := -t1
				var best_t := t1 if t1.dot(direct) >= t2.dot(direct) else t2
				avoidance_dir = (best_t * 0.85 + n * 0.20).normalized()
				avoidance_timer = 0.75
				break

	# Детекция застревания на месте: если зомби в погоне, но за 0.4с сдвинулся меньше 18см
	if (state == EnemyState.CHASE or state == EnemyState.FLANK or state == EnemyState.INVESTIGATE) and not is_dead and _charge_windup <= 0.0:
		stuck_detect_timer += delta
		if stuck_detect_timer >= 0.4:
			stuck_detect_timer = 0.0
			var dist_moved := global_position.distance_to(last_check_pos)
			last_check_pos = global_position
			if dist_moved < 0.18:
				stuck_accum_time += 0.4
				preferred_detour_sign = -preferred_detour_sign
				if player:
					var direct := (player.global_position - global_position)
					direct.y = 0.0
					if direct.length_squared() > 0.01:
						avoidance_dir = direct.normalized().rotated(Vector3.UP, deg_to_rad(75.0 * preferred_detour_sign))
				avoidance_timer = 0.95

				# Если зомби застрял суммарно на 2.4с — респавнимся вдалеке и идем к игроку
				if stuck_accum_time >= 2.4:
					stuck_accum_time = 0.0
					respawn_in_distance()
			else:
				stuck_accum_time = maxf(0.0, stuck_accum_time - 0.4)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

func _ai_tick() -> void:
	if not is_inside_tree() or is_dead or is_dormant:
		return

	# 1. Мягкое разделение толпы (Boids separation, до 12 проверок)
	var sep := Vector3.ZERO
	var checked: int = 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == self or not (e is Node3D) or not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		checked += 1
		if checked > 12:
			break
		var diff: Vector3 = global_position - (e as Node3D).global_position
		diff.y = 0.0
		var d2: float = diff.length_squared()
		if d2 > 0.001 and d2 < 2.72: # 1.65м^2
			var d: float = sqrt(d2)
			sep += (diff / d) * ((1.65 - d) / 1.65)
	_sep_vec = sep.limit_length(1.4)

	# 2. Проверка линии видимости (LOS) до цели
	_has_los = true
	if player and is_instance_valid(player):
		var space := get_world_3d().direct_space_state
		if space:
			var from_pt: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
			var to_pt: Vector3 = player.global_position + Vector3(0.0, 1.15, 0.0)
			var q := PhysicsRayQueryParameters3D.create(from_pt, to_pt)
			q.exclude = [get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var col: Object = hit.get("collider")
				if col != player and not (col is Node and ((col as Node).is_in_group("player") or (col as Node).is_in_group("caravan"))):
					_has_los = false

	# 3. Уклонение от прицела игрока (Aim-Dodge) для подвижных врагов и стрелков
	if _dodge_cd <= 0.0 and _juke_timer <= 0.0 and hurt_timer <= 0.0 and _charge_windup <= 0.0 and _leap_windup <= 0.0:
		if zombie_type in ["Runner", "Rifleman", "Lasergunner", "Spitter", "Screamer"]:
			if EnemySquadBrain.is_player_aiming_at(get_tree(), global_position, 34.0):
				_strafe_sign = -_strafe_sign
				_juke_timer = 0.42
				_dodge_cd = randf_range(2.6, 4.4)

	# 4. Поиск укрытия для стрелков и плевунов (раз в 1.2с)
	if (zombie_type in ["Rifleman", "Lasergunner", "Spitter"]) and player and is_instance_valid(player) and not player.is_in_group("caravan"):
		if _cover_search_cd <= 0.0:
			_cover_search_cd = 1.2
			var c_pt: Vector3 = _find_nearby_cover(player.global_position)
			if c_pt != Vector3.ZERO:
				_cover_pos = c_pt
				_has_cover = true
			else:
				_has_cover = false

	# 5. Кешированный 8-лучевой Context Steering по текущей цели
	var steer_goal: Vector3 = Vector3.ZERO
	if state == EnemyState.INVESTIGATE:
		steer_goal = _investigate_pos - global_position
	elif state == EnemyState.TAKE_COVER and _has_cover:
		steer_goal = _cover_pos - global_position
	elif player and is_instance_valid(player):
		steer_goal = player.global_position - global_position
	steer_goal.y = 0.0
	if steer_goal.length_squared() > 0.05:
		_steer_dir = _compute_context_steering(steer_goal.normalized())
	else:
		_steer_dir = Vector3.ZERO

	_update_ai_eye_visual()

func _update_ai_eye_visual() -> void:
	if not cyborg_model_3d or not cyborg_model_3d.visible or not cyborg_model_3d.has_method("set_ai_alert_visual"):
		return
	if is_dormant or state == EnemyState.PATROL or state == EnemyState.IDLE:
		cyborg_model_3d.set_ai_alert_visual("patrol")
	elif state == EnemyState.INVESTIGATE:
		cyborg_model_3d.set_ai_alert_visual("investigate")
	elif _charge_windup > 0.0 or _charge_time > 0.0 or _leap_windup > 0.0 or _rally_timer > 0.0 or _overheat_active:
		cyborg_model_3d.set_ai_alert_visual("frenzy")
	elif state == EnemyState.PEEK_FIRE or ((zombie_type in ["Rifleman", "Lasergunner"]) and state == EnemyState.ATTACK):
		cyborg_model_3d.set_ai_alert_visual("aiming")
	else:
		cyborg_model_3d.set_ai_alert_visual("combat")

func _compute_context_steering(desired_dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if not space:
		return desired_dir

	var origin: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
	var barrels: Array = [] if zombie_type == "Exploder" else get_tree().get_nodes_in_group("explosive_barrel")
	var best_dir: Vector3 = desired_dir
	var best_score: float = -999.0

	for i in range(8):
		var ang: float = float(i) * (TAU / 8.0)
		var dir_i: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var interest: float = maxf(0.0, dir_i.dot(desired_dir))
		var danger: float = 0.0

		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir_i * 2.6)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			var is_tgt: bool = (col == player)
			if not is_tgt and col is Node:
				var cn := col as Node
				if cn.is_in_group("player"):
					is_tgt = true
				elif cn.is_in_group("caravan") and player != null and player.is_in_group("caravan"):
					is_tgt = true
			if not is_tgt:
				var hd: float = origin.distance_to(hit.get("position", origin))
				danger += clampf(1.0 - hd / 2.6, 0.25, 1.0) * 1.35

		for b in barrels:
			if b is Node3D and is_instance_valid(b):
				var to_b: Vector3 = (b as Node3D).global_position - global_position
				to_b.y = 0.0
				var bd: float = to_b.length()
				if bd < 4.5 and bd > 0.1:
					var align: float = maxf(0.0, dir_i.dot(to_b / bd))
					danger += align * clampf(1.0 - bd / 4.5, 0.15, 1.0) * 0.95

		var sep_bonus: float = dir_i.dot(_sep_vec) * 0.42
		var score: float = interest - danger + sep_bonus
		if score > best_score:
			best_score = score
			best_dir = dir_i

	return best_dir

func _find_nearby_cover(target_pos: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if not space:
		return Vector3.ZERO
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var best_pt: Vector3 = Vector3.ZERO
	var best_dist: float = 999.0
	for i in range(6):
		var ang: float = float(i) * (TAU / 6.0)
		var ray_dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + ray_dir * 12.0)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			if col is StaticBody3D:
				var hit_pos: Vector3 = hit.get("position", origin)
				var away_from_target: Vector3 = hit_pos - target_pos
				away_from_target.y = 0.0
				if away_from_target.length_squared() < 0.05:
					continue
				away_from_target = away_from_target.normalized()
				var cand: Vector3 = hit_pos + away_from_target * 1.4
				cand.y = global_position.y
				var cd: float = global_position.distance_to(cand)
				if cd < best_dist and cand.distance_to(target_pos) >= 7.5:
					best_dist = cd
					best_pt = cand
	return best_pt

func react_to_ally_death(threat_pos: Vector3) -> void:
	if is_dead or is_dormant:
		return
	_strafe_sign = -_strafe_sign
	_juke_timer = 0.45
	if _cover_search_cd > 0.2:
		_cover_search_cd = 0.1
	if threat_pos != Vector3.ZERO:
		_investigate_pos = threat_pos
		_investigate_timer = 7.0

func alert_to_sound(sound_pos: Vector3, loudness: float = 28.0) -> void:
	if is_dead:
		return
	var dist: float = global_position.distance_to(sound_pos)
	if dist <= loudness * 0.58:
		if is_dormant or is_buried:
			wake_up(true)
		_investigate_pos = sound_pos
		_investigate_timer = 8.0
		if state == EnemyState.IDLE or state == EnemyState.PATROL:
			state = EnemyState.INVESTIGATE
	elif dist <= loudness:
		if (is_dormant or is_buried) and dist <= loudness * 0.78:
			wake_up(false)
		if state == EnemyState.IDLE or state == EnemyState.PATROL:
			_investigate_pos = sound_pos
			_investigate_timer = 7.0
			state = EnemyState.INVESTIGATE

func apply_rally_buff(duration: float = 6.0) -> void:
	_rally_timer = maxf(_rally_timer, duration)

func _get_caravan_velocity(c_node: Node3D) -> Vector3:
	if c_node == null or not is_instance_valid(c_node):
		return Vector3.ZERO
	if c_node.get("is_blocked") == true or c_node.get("is_destroyed") == true:
		return Vector3.ZERO
	var spd: float = float(c_node.get_effective_speed()) if c_node.has_method("get_effective_speed") else (float(c_node.get("move_speed")) if c_node.get("move_speed") != null else 2.25)
	var m_dir: Vector3 = (c_node.get("move_direction") as Vector3) if (c_node.get("move_direction") is Vector3) else Vector3(0.0, 0.0, -1.0)
	m_dir.y = 0.0
	if m_dir.length_squared() < 0.001:
		return Vector3.ZERO
	return m_dir.normalized() * spd

func _get_caravan_hull_look_pos(c_node: Node3D) -> Vector3:
	if c_node == null or not is_instance_valid(c_node):
		return Vector3.ZERO
	var local_pos: Vector3 = c_node.global_transform.affine_inverse() * global_position
	var clamped_local := Vector3(0.0, 0.0, clampf(local_pos.z, -4.3, 1.5))
	var world_pt: Vector3 = c_node.global_transform * clamped_local
	world_pt.y = c_node.global_position.y
	return world_pt

func _update_target_and_state() -> void:
	var players: Array = get_tree().get_nodes_in_group("player")
	var closest: Node3D = null
	var min_score: float = INF
	var min_dist: float = INF

	var prefer_player_bonus: float = -6.0 if (zombie_type in ["Runner", "Rifleman", "Lasergunner", "Spitter", "Screamer"]) else 0.0
	var prefer_caravan_bonus: float = -7.0 if (zombie_type in ["Brute", "Juggernaut", "Exploder"]) else 0.0

	for p in players:
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			var d: float = global_position.distance_to((p as Node3D).global_position)
			var sticky: float = -4.5 if p == player else 0.0
			var sc: float = d + prefer_player_bonus + sticky
			if sc < min_score:
				min_score = sc
				min_dist = d
				closest = p as Node3D

	var caravans: Array = get_tree().get_nodes_in_group("caravan")
	for c in caravans:
		if c is Node3D and is_instance_valid(c) and not (c.get("is_destroyed") == true):
			var d: float = global_position.distance_to((c as Node3D).global_position)
			var sticky: float = -4.5 if c == player else 0.0
			var sc: float = d + prefer_caravan_bonus + sticky
			if sc < min_score:
				min_score = sc
				min_dist = d
				closest = c as Node3D

	# Память аггро: если игрок выстрелил по зомби, фокус держится на нём 6.5с
	if _aggro_timer > 0.0 and _aggro_target and is_instance_valid(_aggro_target) and not (_aggro_target.get("is_dead") == true):
		var aggro_d: float = global_position.distance_to(_aggro_target.global_position)
		if aggro_d <= 55.0:
			closest = _aggro_target
			min_dist = aggro_d

	player = closest
	if not player or min_dist > CHASE_RANGE:
		is_winding_up = false
		if _investigate_timer > 0.0:
			state = EnemyState.INVESTIGATE
		else:
			state = EnemyState.PATROL
		return

	var is_caravan: bool = player.is_in_group("caravan")
	var is_ranged: bool = (zombie_type in ["Rifleman", "Lasergunner", "Spitter"])
	var eval_dist: float = global_position.distance_to(_get_caravan_hull_look_pos(player)) if is_caravan else min_dist
	var reach_threshold: float = attack_reach + (1.6 if is_caravan else 0.4)

	if zombie_type == "Exploder" and (eval_dist <= 9.0 or health <= int(max_hp * 0.45)):
		_overheat_active = true

	# Стрелки и плевуны: отступление вблизи, укрытия, выглядывание и огонь
	if is_ranged and not is_caravan:
		var retreat_dist: float = 10.0 if zombie_type == "Lasergunner" else (7.5 if zombie_type == "Rifleman" else 6.5)
		if min_dist < retreat_dist and not is_winding_up and not _burst_active:
			state = EnemyState.RETREAT
			return
		if state == EnemyState.TAKE_COVER:
			if _has_los:
				_has_cover = false
				state = EnemyState.ATTACK if min_dist <= reach_threshold else EnemyState.FLANK
			return
		if state == EnemyState.PEEK_FIRE:
			return
		if _has_cover and min_dist <= reach_threshold and attack_timer > 0.4 and not _burst_active and not is_winding_up:
			_cover_timer = randf_range(0.9, 1.4)
			state = EnemyState.TAKE_COVER
			return

	if state == EnemyState.ATTACK:
		var exit_threshold: float = reach_threshold + (2.2 if is_caravan else 0.9)
		if eval_dist > exit_threshold and not is_winding_up:
			state = EnemyState.FLANK if (_flank_enabled and eval_dist > 8.5 and eval_dist <= 28.0) else EnemyState.CHASE
	else:
		if eval_dist <= reach_threshold:
			if is_ranged and not _has_los and not is_caravan:
				state = EnemyState.FLANK
			else:
				state = EnemyState.ATTACK
		elif eval_dist <= CHASE_RANGE:
			is_winding_up = false
			if _flank_enabled and eval_dist >= 8.5 and eval_dist <= 28.0:
				state = EnemyState.FLANK
			else:
				state = EnemyState.CHASE
		else:
			state = EnemyState.PATROL
			is_winding_up = false

func _get_attack_cooldown(is_caravan: bool) -> float:
	if is_caravan:
		# Ощутимый честный кулдаун удара по каравану, чтобы враги не ломали повозку за секунду
		match zombie_type:
			"Runner":
				return 1.5
			"Crawler":
				return 1.6
			"Brute":
				return 2.5
			"Spitter":
				return 3.0
			"Screamer":
				return 3.5
			"Exploder":
				return 999.0
			"Juggernaut":
				return 2.8
			"Rifleman":
				return 2.6
			"Lasergunner":
				return 3.4
			_: # Walker
				return 1.8
	return attack_cooldown

func _process_movement_and_animation(delta: float) -> void:
	if hurt_timer > 0.0:
		hurt_timer -= delta
		sprite.frame = FRAME_HURT
		velocity.x = move_toward(velocity.x, 0.0, maxf(move_speed * 8.0, 16.0) * delta)
		velocity.z = move_toward(velocity.z, 0.0, maxf(move_speed * 8.0, 16.0) * delta)
		return

	var eff_speed: float = move_speed
	if _rally_timer > 0.0:
		eff_speed *= 1.28
	if _overheat_active:
		eff_speed *= 1.35
	if _walker_lunge_t > 0.0:
		eff_speed *= 1.35

	# Короткий телеграф приседа перед прыжком Runner (строго по _leap_dir)
	if _leap_windup > 0.0:
		_leap_windup = maxf(0.0, _leap_windup - delta)
		velocity.x = move_toward(velocity.x, 0.0, eff_speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, eff_speed * 8.0 * delta)
		if _leap_windup <= 0.0:
			velocity = _leap_dir * 9.8 + Vector3.UP * 3.8
			if hit_sound and not hit_sound.playing:
				var leap_snd := SfxBank.pick("zombie_scream")
				if leap_snd:
					hit_sound.stream = leap_snd
					hit_sound.pitch_scale = _get_voice_pitch()
					hit_sound.volume_db = -6.0
					hit_sound.play()
		return

	# Таранный рывок Brute / Juggernaut
	if _charge_windup > 0.0:
		_charge_windup = maxf(0.0, _charge_windup - delta)
		velocity.x = move_toward(velocity.x, 0.0, eff_speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, eff_speed * 8.0 * delta)
		if _charge_windup <= 0.0:
			_charge_time = 1.30
			if player and is_instance_valid(player):
				var cd: Vector3 = player.global_position - global_position
				cd.y = 0.0
				_charge_dir = cd.normalized() if cd.length_squared() > 0.01 else Vector3.FORWARD
		return

	if _charge_time > 0.0:
		_charge_time = maxf(0.0, _charge_time - delta)
		velocity.x = _charge_dir.x * (eff_speed * 2.25)
		velocity.z = _charge_dir.z * (eff_speed * 2.25)
		if player and is_instance_valid(player) and global_position.distance_to(player.global_position) <= 2.6:
			_charge_time = 0.0
			if player.has_method("take_damage"):
				player.take_damage(int(round(float(attack_dmg) * 1.35)), _charge_dir, global_position)
			if player is CharacterBody3D:
				(player as CharacterBody3D).velocity += _charge_dir * 9.5 + Vector3.UP * 3.5
			attack_timer = 1.4
		return

	# Боковой уклон стрелка при получении урона
	if _juke_timer > 0.0 and player and is_instance_valid(player):
		var to_p := player.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.05:
			var lat := Vector3(-to_p.z, 0.0, to_p.x).normalized() * _strafe_sign
			velocity.x = lat.x * (eff_speed * 1.45)
			velocity.z = lat.z * (eff_speed * 1.45)
			return

	match state:
		EnemyState.IDLE:
			velocity.x = move_toward(velocity.x, 0.0, eff_speed * 4.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, eff_speed * 4.0 * delta)
			sprite.frame = FRAME_IDLE

		EnemyState.PATROL:
			if _patrol_wait > 0.0:
				_patrol_wait -= delta
				velocity.x = move_toward(velocity.x, 0.0, eff_speed * 4.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, eff_speed * 4.0 * delta)
				sprite.frame = FRAME_IDLE
			else:
				if _patrol_target == Vector3.ZERO or global_position.distance_to(_patrol_target) < 1.6:
					var ang := randf() * TAU
					var r := randf_range(3.5, 10.0)
					_patrol_target = _patrol_origin + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
					_patrol_wait = randf_range(1.2, 2.8)
				var p_dir := (_patrol_target - global_position)
				p_dir.y = 0.0
				if p_dir.length_squared() > 0.05:
					p_dir = _compute_avoidance_steering(p_dir.normalized(), delta)
					velocity.x = p_dir.x * (eff_speed * 0.45)
					velocity.z = p_dir.z * (eff_speed * 0.45)

		EnemyState.INVESTIGATE:
			var inv_dir := (_investigate_pos - global_position)
			inv_dir.y = 0.0
			if inv_dir.length() < 2.2:
				_investigate_timer = minf(_investigate_timer, 1.5)
				velocity.x = move_toward(velocity.x, 0.0, eff_speed * 4.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, eff_speed * 4.0 * delta)
			else:
				inv_dir = _compute_avoidance_steering(inv_dir.normalized(), delta)
				var final_inv := (inv_dir + _sep_vec * 0.55).normalized()
				velocity.x = final_inv.x * (eff_speed * 0.80)
				velocity.z = final_inv.z * (eff_speed * 0.80)

		EnemyState.TAKE_COVER:
			_cover_timer -= delta
			var to_cov: Vector3 = _cover_pos - global_position
			to_cov.y = 0.0
			if to_cov.length() > 1.0:
				var cov_dir := to_cov.normalized()
				if _steer_dir.length_squared() > 0.05:
					cov_dir = _steer_dir
				velocity.x = cov_dir.x * (eff_speed * 1.10)
				velocity.z = cov_dir.z * (eff_speed * 1.10)
			else:
				velocity.x = move_toward(velocity.x, 0.0, eff_speed * 6.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, eff_speed * 6.0 * delta)
			if _cover_timer <= 0.0:
				_peek_timer = 1.15
				state = EnemyState.PEEK_FIRE

		EnemyState.PEEK_FIRE:
			_peek_timer -= delta
			if player and is_instance_valid(player):
				var to_t := player.global_position - global_position
				to_t.y = 0.0
				if to_t.length_squared() > 0.05:
					var lat := Vector3(-to_t.z, 0.0, to_t.x).normalized() * _strafe_sign
					velocity.x = lat.x * (eff_speed * 0.75)
					velocity.z = lat.z * (eff_speed * 0.75)
			if attack_timer <= 0.0 and _has_los and not _burst_active:
				_do_attack()
				attack_timer = _get_attack_cooldown(false)
			if _peek_timer <= 0.0:
				_strafe_sign = -_strafe_sign
				state = EnemyState.ATTACK if _has_los else EnemyState.FLANK

		EnemyState.CHASE, EnemyState.FLANK:
			var dir := Vector3.ZERO
			var dist_to_target: float = 999.0
			var lead_dir := Vector3.ZERO
			if player and is_instance_valid(player):
				var target_pt: Vector3 = player.global_position
				# Упреждение движущейся цели для быстрых охотников
				if zombie_type in ["Runner", "Exploder"] and player is CharacterBody3D:
					var t_vel: Vector3 = (player as CharacterBody3D).velocity
					t_vel.y = 0.0
					var d_now: float = global_position.distance_to(target_pt)
					target_pt += t_vel * clampf(d_now / 12.0, 0.1, 0.70)

				var direct: Vector3 = (target_pt - global_position)
				direct.y = 0.0
				dist_to_target = direct.length()
				if dist_to_target > 0.05:
					lead_dir = direct / dist_to_target

				var goal_pt: Vector3 = target_pt
				if state == EnemyState.FLANK and dist_to_target >= 8.5:
					var right_v := Vector3(-lead_dir.z, 0.0, lead_dir.x)
					goal_pt = target_pt + right_v * (_flank_sign * 7.5) + lead_dir * 2.5
				elif not (zombie_type in ["Rifleman", "Lasergunner", "Spitter"]) and dist_to_target <= 8.5:
					var slot_rad: float = 3.2 if player.is_in_group("caravan") else 1.85
					goal_pt = EnemySquadBrain.get_assigned_slot_pos(self, player, slot_rad)

				var to_goal: Vector3 = goal_pt - global_position
				to_goal.y = 0.0
				dir = to_goal.normalized() if to_goal.length_squared() > 0.05 else lead_dir

			# Прыжок Runner с коротким телеграфом СТРОГО на упреждённую цель
			if zombie_type == "Runner" and is_on_floor() and _has_los and _leap_cd <= 0.0 and dist_to_target >= 4.0 and dist_to_target <= 7.5 and lead_dir.length_squared() > 0.05:
				_leap_cd = randf_range(3.2, 5.2)
				_leap_windup = 0.24
				_leap_dir = lead_dir
				return

			# Выпад Walker на ближней дистанции
			if zombie_type == "Walker" and _walker_lunge_cd <= 0.0 and dist_to_target >= 2.6 and dist_to_target <= 4.4:
				_walker_lunge_cd = 3.5
				_walker_lunge_t = 0.60

			# Разбег и таранный рывок Brute / Juggernaut
			if (zombie_type == "Brute" or zombie_type == "Juggernaut") and is_on_floor() and _has_los and _charge_cd <= 0.0 and dist_to_target >= 7.0 and dist_to_target <= 17.0:
				_charge_cd = randf_range(6.0, 9.0)
				_charge_windup = 0.62
				if hit_sound:
					var r_snd := SfxBank.pick("zombie_scream")
					if r_snd:
						hit_sound.stream = r_snd
						hit_sound.pitch_scale = 0.65
						hit_sound.volume_db = -1.0
						hit_sound.play()
				return

			# 8-лучевой Context Steering + мягкое разделение толпы
			if _steer_dir.length_squared() > 0.05 and dir.dot(_steer_dir) > 0.2:
				dir = _steer_dir
			else:
				dir = _compute_avoidance_steering(dir, delta)
			if _sep_vec.length_squared() > 0.001:
				dir = (dir + _sep_vec * 0.55).normalized()

			velocity.x = dir.x * eff_speed
			velocity.z = dir.z * eff_speed

			# Скорость анимации зависит от скорости бега
			var step_interval: float = 0.18
			match zombie_type:
				"Runner":
					step_interval = 0.12
				"Brute":
					step_interval = 0.22
				"Crawler":
					step_interval = 0.20
				"Spitter":
					step_interval = 0.20
				"Screamer":
					step_interval = 0.14
				"Exploder":
					step_interval = 0.10
				_:
					step_interval = 0.18
			walk_timer += delta
			if walk_timer >= step_interval:
				walk_timer = 0.0
				walk_frame_i = (walk_frame_i + 1) % FRAMES_WALK.size()
				sprite.frame = FRAMES_WALK[walk_frame_i]

		EnemyState.RETREAT:
			if player and is_instance_valid(player):
				var away := (global_position - player.global_position)
				away.y = 0.0
				if away.length_squared() > 0.05:
					away = away.normalized().rotated(Vector3.UP, deg_to_rad(28.0 * _strafe_sign))
					away = _compute_avoidance_steering(away, delta)
					velocity.x = away.x * (eff_speed * 0.85)
					velocity.z = away.z * (eff_speed * 0.85)
			if attack_timer <= 0.0 and _has_los and not _burst_active:
				_do_attack()
				attack_timer = _get_attack_cooldown(false)

		EnemyState.ATTACK:
			var is_caravan: bool = (player != null and is_instance_valid(player) and player.is_in_group("caravan"))
			var is_ranged_gunner: bool = (zombie_type == "Rifleman" or zombie_type == "Lasergunner")
			if is_caravan and player and not is_ranged_gunner:
				# Стоим или идём параллельно внешнему слоту повозки, НЕ толкаясь внутрь борта
				var slot_pos: Vector3 = EnemySquadBrain.get_assigned_slot_pos(self, player, 2.1)
				var c_vel: Vector3 = _get_caravan_velocity(player)
				var to_slot: Vector3 = slot_pos - global_position
				to_slot.y = 0.0
				var slot_dist: float = to_slot.length()
				if slot_dist <= 0.45:
					if c_vel.length_squared() < 0.01:
						velocity.x = move_toward(velocity.x, 0.0, eff_speed * 8.0 * delta)
						velocity.z = move_toward(velocity.z, 0.0, eff_speed * 8.0 * delta)
					else:
						velocity.x = c_vel.x
						velocity.z = c_vel.z
				else:
					var max_spd: float = maxf(eff_speed, c_vel.length() + 1.1)
					var desired_v: Vector3 = c_vel + (to_slot / slot_dist) * clampf(slot_dist * 3.0, 0.0, eff_speed)
					if desired_v.length() > max_spd:
						desired_v = desired_v.normalized() * max_spd
					velocity.x = desired_v.x
					velocity.z = desired_v.z
				# Защита от вдавливания в борт повозки
				var rel_car: Vector3 = player.global_transform.affine_inverse() * global_position
				if absf(rel_car.x) < 1.55 and rel_car.z > -5.1 and rel_car.z < 2.1:
					var local_vel: Vector3 = player.global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
					if (rel_car.x >= 0.0 and local_vel.x < 0.0) or (rel_car.x < 0.0 and local_vel.x > 0.0):
						local_vel.x = 0.0
						var w_vel: Vector3 = player.global_transform.basis * local_vel
						velocity.x = w_vel.x
						velocity.z = w_vel.z
			elif is_ranged_gunner and player and not is_winding_up and not _burst_active:
				var to_t: Vector3 = player.global_position - global_position
				to_t.y = 0.0
				var dist_t: float = to_t.length()
				if dist_t > 12.0 and dist_t > 0.05:
					var adv_dir: Vector3 = to_t / dist_t
					velocity.x = adv_dir.x * (eff_speed * 0.55)
					velocity.z = adv_dir.z * (eff_speed * 0.55)
				elif dist_t > 0.05:
					var lat_dir: Vector3 = Vector3(-to_t.z, 0.0, to_t.x).normalized() * _strafe_sign
					velocity.x = lat_dir.x * (eff_speed * 0.40)
					velocity.z = lat_dir.z * (eff_speed * 0.40)
			else:
				velocity.x = move_toward(velocity.x, 0.0, eff_speed * 6.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, eff_speed * 6.0 * delta)

			if attack_timer <= 0.0:
				if not is_winding_up:
					# Замах перед ударом (0.35с) — анимация замаха перед нанесением урона
					is_winding_up = true
					attack_timer = 0.35
				else:
					# Нанесение удара и запуск полного честного кулдауна
					is_winding_up = false
					_do_attack()
					attack_timer = _get_attack_cooldown(is_caravan)

			if is_winding_up:
				sprite.frame = FRAMES_ATTACK[0]
			else:
				sprite.frame = FRAMES_ATTACK[1]

# Проактивный обход препятствий щупами-лучами (Raycast Obstacle Avoidance)
func _compute_avoidance_steering(base_dir: Vector3, delta: float) -> Vector3:
	if not player or not is_instance_valid(player) or base_dir.length_squared() < 0.01:
		return base_dir

	# 1. Если активен временный маневр обхода препятствия:
	if avoidance_timer > 0.0:
		avoidance_timer -= delta
		if avoidance_dir.length_squared() > 0.01:
			return (avoidance_dir * 0.75 + base_dir * 0.25).normalized()

	# 2. Детекция препятствий лучами-щупами (Feelers)
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if not space:
		return base_dir

	var origin := global_position + Vector3(0.0, 0.7, 0.0)

	# Проверка центрального луча (на 2.8м вперед)
	var center_end := origin + base_dir * 2.8
	var query_center := PhysicsRayQueryParameters3D.create(origin, center_end)
	query_center.exclude = [get_rid()]
	var hit_center := space.intersect_ray(query_center)

	if hit_center and not hit_center.is_empty():
		var col_obj = hit_center.get("collider")
		var is_target: bool = (col_obj == player)
		if not is_target and col_obj is Node:
			var node := col_obj as Node
			if node.is_in_group("player"):
				is_target = true
			elif node.is_in_group("caravan") and player != null and player.is_in_group("caravan"):
				is_target = true

		# Препятствие на пути (скала, баррикада, обломок, стена)
		if not is_target:
			var left_vec := base_dir.rotated(Vector3.UP, deg_to_rad(40.0))
			var right_vec := base_dir.rotated(Vector3.UP, deg_to_rad(-40.0))

			var q_left := PhysicsRayQueryParameters3D.create(origin, origin + left_vec * 2.2)
			q_left.exclude = [get_rid()]
			var hit_left := space.intersect_ray(q_left)

			var q_right := PhysicsRayQueryParameters3D.create(origin, origin + right_vec * 2.2)
			q_right.exclude = [get_rid()]
			var hit_right := space.intersect_ray(q_right)

			var left_free: bool = hit_left.is_empty()
			var right_free: bool = hit_right.is_empty()

			if left_free and not right_free:
				avoidance_dir = base_dir.rotated(Vector3.UP, deg_to_rad(55.0))
				avoidance_timer = 0.65
				preferred_detour_sign = -1.0
			elif right_free and not left_free:
				avoidance_dir = base_dir.rotated(Vector3.UP, deg_to_rad(-55.0))
				avoidance_timer = 0.65
				preferred_detour_sign = 1.0
			else:
				var norm: Vector3 = hit_center.get("normal", Vector3.ZERO)
				norm.y = 0.0
				if norm.length_squared() > 0.01:
					norm = norm.normalized()
					var t1 := Vector3(-norm.z, 0.0, norm.x).normalized()
					var t2 := -t1
					var best_t := t1 if t1.dot(base_dir) >= t2.dot(base_dir) else t2
					avoidance_dir = (best_t * 0.85 + norm * 0.25).normalized()
					avoidance_timer = 0.75
				else:
					avoidance_dir = base_dir.rotated(Vector3.UP, deg_to_rad(60.0 * preferred_detour_sign))
					avoidance_timer = 0.65

			return (avoidance_dir * 0.8 + base_dir * 0.2).normalized()

	return base_dir

func _on_velocity_computed(safe_vel: Vector3) -> void:
	if not is_dead and hurt_timer <= 0.0:
		velocity.x = safe_vel.x
		velocity.z = safe_vel.z

func _do_attack() -> void:
	match zombie_type:
		"Spitter":
			_attack_spitter()
		"Screamer":
			_attack_screamer()
		"Exploder":
			_attack_exploder()
		"Juggernaut":
			_attack_juggernaut()
		"Rifleman":
			_attack_rifleman()
		"Lasergunner":
			_attack_lasergunner()
		_:
			_attack_melee()

func _get_muzzle_origin() -> Vector3:
	if cyborg_model_3d and cyborg_model_3d.has_method("get_weapon_muzzle_pos"):
		return cyborg_model_3d.get_weapon_muzzle_pos()
	return global_position + Vector3(0.0, 1.35, 0.0)

func _spawn_beam_vfx(p_from: Vector3, p_to: Vector3, radius: float, col: Color, energy: float, life: float) -> MeshInstance3D:
	if not is_inside_tree() or not get_parent():
		return null
	var diff: Vector3 = p_to - p_from
	var dist: float = diff.length()
	if dist < 0.05:
		return null
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = dist
	cyl.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = energy
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyl.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	var mid: Vector3 = (p_from + p_to) * 0.5
	var dir_n: Vector3 = diff.normalized()
	var basis_y := _basis_from_dir(dir_n)
	mi.global_transform = Transform3D(basis_y, mid)
	if life > 0.0:
		get_tree().create_timer(life).timeout.connect(func(): if is_instance_valid(mi): mi.queue_free())
	return mi

func _attack_rifleman() -> void:
	if _burst_active or not player or not is_instance_valid(player):
		return
	_burst_active = true
	if cyborg_model_3d and cyborg_model_3d.has_method("play_ranged_attack_anim"):
		cyborg_model_3d.play_ranged_attack_anim()
	_run_rifle_burst()

func _run_rifle_burst() -> void:
	for shot_idx in range(3):
		if is_dead or not is_inside_tree() or not player or not is_instance_valid(player):
			break
		var target_pos: Vector3 = player.global_position + Vector3(0.0, 1.15, 0.0)
		var origin: Vector3 = _get_muzzle_origin()
		var dir: Vector3 = (target_pos - origin).normalized()
		# Небольшой разброс очереди
		dir = (dir + Vector3(randf_range(-0.045, 0.045), randf_range(-0.03, 0.03), randf_range(-0.045, 0.045))).normalized()
		if cyborg_model_3d and cyborg_model_3d.has_method("flash_weapon_muzzle"):
			cyborg_model_3d.flash_weapon_muzzle(Color(1.0, 0.65, 0.18), 4.2, 0.06)
		if hit_sound:
			var rifle_snd := SfxBank.pick("enemy_rifle")
			if rifle_snd:
				hit_sound.stream = rifle_snd
				hit_sound.pitch_scale = randf_range(0.92, 1.08)
				hit_sound.volume_db = -5.0
				hit_sound.play()

		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 32.0)
		query.exclude = [get_rid()]
		var res := space.intersect_ray(query)
		var end_pt: Vector3 = origin + dir * 30.0
		if not res.is_empty():
			end_pt = res["position"]
			var collider: Object = res.get("collider")
			if collider and is_instance_valid(collider):
				if (collider.is_in_group("player") or collider.is_in_group("caravan")) and collider.has_method("take_damage"):
					collider.take_damage(attack_dmg, dir, origin)
		_spawn_beam_vfx(origin, end_pt, 0.014, Color(1.0, 0.72, 0.25, 0.85), 3.6, 0.055)
		if shot_idx < 2:
			await get_tree().create_timer(0.13).timeout
	_burst_active = false

func _attack_lasergunner() -> void:
	if not player or not is_instance_valid(player):
		return
	if cyborg_model_3d and cyborg_model_3d.has_method("play_ranged_attack_anim"):
		cyborg_model_3d.play_ranged_attack_anim()
	var target_pos: Vector3 = player.global_position + Vector3(0.0, 1.15, 0.0)
	var origin: Vector3 = _get_muzzle_origin()
	var aim_dir: Vector3 = (target_pos - origin).normalized()
	if _laser_telegraph_mesh and is_instance_valid(_laser_telegraph_mesh):
		_laser_telegraph_mesh.queue_free()
	_laser_telegraph_mesh = _spawn_beam_vfx(origin, origin + aim_dir * 34.0, 0.012, Color(0.18, 0.88, 1.0, 0.45), 2.5, 0.0)
	_fire_laser_after_telegraph(target_pos)

func _fire_laser_after_telegraph(aim_point: Vector3) -> void:
	await get_tree().create_timer(0.55).timeout
	if _laser_telegraph_mesh and is_instance_valid(_laser_telegraph_mesh):
		_laser_telegraph_mesh.queue_free()
		_laser_telegraph_mesh = null
	if is_dead or not is_inside_tree():
		return
	var origin: Vector3 = _get_muzzle_origin()
	var dir: Vector3 = (aim_point - origin).normalized()
	if cyborg_model_3d and cyborg_model_3d.has_method("flash_weapon_muzzle"):
		cyborg_model_3d.flash_weapon_muzzle(Color(0.12, 0.88, 1.0), 6.2, 0.14)
	if hit_sound:
		var laser_snd := SfxBank.pick("enemy_laser")
		if laser_snd:
			hit_sound.stream = laser_snd
			hit_sound.pitch_scale = randf_range(0.92, 1.08)
			hit_sound.volume_db = -3.0
			hit_sound.play()

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 38.0)
	query.exclude = [get_rid()]
	var res := space.intersect_ray(query)
	var end_pt: Vector3 = origin + dir * 36.0
	if not res.is_empty():
		end_pt = res["position"]
		var collider: Object = res.get("collider")
		if collider and is_instance_valid(collider):
			if (collider.is_in_group("player") or collider.is_in_group("caravan")) and collider.has_method("take_damage"):
				collider.take_damage(attack_dmg, dir, origin)
		_spawn_laser_impact(end_pt)
	_spawn_beam_vfx(origin, end_pt, 0.042, Color(0.20, 0.92, 1.0, 0.95), 7.5, 0.15)

static var _laser_imp_pmat: ParticleProcessMaterial = null
static var _laser_imp_mesh: SphereMesh = null

func _spawn_laser_impact(pos: Vector3) -> void:
	if not is_inside_tree() or not get_parent():
		return
	if _laser_imp_pmat == null:
		_laser_imp_pmat = ParticleProcessMaterial.new()
		_laser_imp_pmat.direction = Vector3.UP
		_laser_imp_pmat.spread = 80.0
		_laser_imp_pmat.initial_velocity_min = 3.0
		_laser_imp_pmat.initial_velocity_max = 7.0
		_laser_imp_pmat.gravity = Vector3(0.0, -9.8, 0.0)
	if _laser_imp_mesh == null:
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.35, 0.95, 1.0)
		lmat.emission_enabled = true
		lmat.emission = Color(0.15, 0.85, 1.0)
		lmat.emission_energy_multiplier = 5.0
		_laser_imp_mesh = SphereMesh.new()
		_laser_imp_mesh.radius = 0.035
		_laser_imp_mesh.height = 0.07
		_laser_imp_mesh.material = lmat
	var gp := GPUParticles3D.new()
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.amount = 10
	gp.lifetime = 0.30
	gp.visibility_aabb = AABB(Vector3(-2.0, -2.0, -2.0), Vector3(4.0, 4.0, 4.0))
	gp.process_material = _laser_imp_pmat
	gp.draw_pass_1 = _laser_imp_mesh
	get_parent().add_child(gp)
	gp.global_position = pos
	gp.restart()
	gp.emitting = true
	get_tree().create_timer(0.45).timeout.connect(func(): if is_instance_valid(gp): gp.queue_free())

static var _jugg_slam_pmat: ParticleProcessMaterial = null
static var _jugg_slam_mesh: SphereMesh = null

func _attack_juggernaut() -> void:
	if hit_sound:
		var roar_snd := SfxBank.pick("zombie_scream")
		if roar_snd:
			hit_sound.stream = roar_snd
			hit_sound.pitch_scale = randf_range(0.55, 0.72)
			hit_sound.volume_db = 1.0
			hit_sound.play()
	var slam_r: float = 4.2
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			var dist: float = global_position.distance_to((p as Node3D).global_position)
			if dist <= 16.0 and p.has_method("add_camera_shake"):
				p.add_camera_shake(clampf(1.0 - dist / 16.0, 0.2, 1.0) * 0.38, 0.28)
			if dist <= slam_r and p.has_method("take_damage"):
				var h_dir := ((p as Node3D).global_position - global_position).normalized()
				p.take_damage(attack_dmg, h_dir, global_position)
	for c in get_tree().get_nodes_in_group("caravan"):
		if c is Node3D and is_instance_valid(c) and not (c.get("is_destroyed") == true):
			if global_position.distance_to((c as Node3D).global_position) <= slam_r + 2.8 and c.has_method("take_damage"):
				c.take_damage(attack_dmg)
	if is_inside_tree() and get_parent():
		if _jugg_slam_pmat == null:
			_jugg_slam_pmat = ParticleProcessMaterial.new()
			_jugg_slam_pmat.direction = Vector3.UP
			_jugg_slam_pmat.spread = 85.0
			_jugg_slam_pmat.initial_velocity_min = 4.5
			_jugg_slam_pmat.initial_velocity_max = 10.5
			_jugg_slam_pmat.gravity = Vector3(0.0, -10.0, 0.0)
			_jugg_slam_pmat.scale_min = 0.8
			_jugg_slam_pmat.scale_max = 1.8
		if _jugg_slam_mesh == null:
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(1.0, 0.45, 0.12)
			smat.emission_enabled = true
			smat.emission = Color(1.0, 0.32, 0.06)
			smat.emission_energy_multiplier = 2.8
			_jugg_slam_mesh = SphereMesh.new()
			_jugg_slam_mesh.radius = 0.06
			_jugg_slam_mesh.height = 0.12
			_jugg_slam_mesh.material = smat
		var gp := GPUParticles3D.new()
		gp.one_shot = true
		gp.explosiveness = 0.96
		gp.amount = 28
		gp.lifetime = 0.55
		gp.visibility_aabb = AABB(Vector3(-5.0, -2.0, -5.0), Vector3(10.0, 8.0, 10.0))
		gp.process_material = _jugg_slam_pmat
		gp.draw_pass_1 = _jugg_slam_mesh
		get_parent().add_child(gp)
		gp.global_position = global_position + Vector3(0.0, 0.25, 0.0)
		gp.restart()
		gp.emitting = true
		get_tree().create_timer(0.7).timeout.connect(func(): if is_instance_valid(gp): gp.queue_free())

func _get_voice_pitch() -> float:
	match zombie_type:
		"Juggernaut":
			return randf_range(0.62, 0.74)
		"Brute":
			return randf_range(0.72, 0.85)
		"Runner", "Crawler":
			return randf_range(1.08, 1.26)
		"Screamer":
			return randf_range(1.05, 1.22)
		_:
			return randf_range(0.86, 1.12)

func _attack_melee() -> void:
	if hit_sound:
		var bite_snd := SfxBank.pick("zombie_bite")
		if bite_snd:
			hit_sound.stream = bite_snd
			hit_sound.pitch_scale = _get_voice_pitch()
			hit_sound.volume_db = -2.0
			hit_sound.play()
	if player and is_instance_valid(player) and player.has_method("take_damage"):
		var is_car: bool = player.is_in_group("caravan")
		var reach_bonus: float = 1.8 if is_car else 0.8
		var tgt_pt: Vector3 = _get_caravan_hull_look_pos(player) if is_car else player.global_position
		var dist: float = global_position.distance_to(tgt_pt)
		if dist <= attack_reach + reach_bonus:
			var h_dir := (tgt_pt - global_position).normalized()
			player.take_damage(attack_dmg, h_dir, global_position)

func _attack_spitter() -> void:
	if hit_sound:
		hit_sound.stream = snd_acid
		hit_sound.play()
	if player and is_instance_valid(player):
		var is_car: bool = player.is_in_group("caravan")
		var tgt_pt: Vector3 = _get_caravan_hull_look_pos(player) if is_car else player.global_position
		var origin: Vector3 = global_position + Vector3(0.0, 1.4, 0.0)
		var target_pt: Vector3 = tgt_pt + Vector3(0.0, 1.0, 0.0)
		_spawn_acid_glob(origin, target_pt)
		if player.has_method("take_damage"):
			var reach_bonus: float = 2.4 if is_car else 2.2
			var dist: float = global_position.distance_to(tgt_pt)
			if dist <= attack_reach + reach_bonus:
				var h_dir := (tgt_pt - global_position).normalized()
				player.take_damage(attack_dmg, h_dir, global_position)

func _spawn_acid_glob(from_pos: Vector3, to_pos: Vector3) -> void:
	if not is_inside_tree() or not get_parent():
		return
	var glob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 1.0, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(0.32, 0.98, 0.12)
	mat.emission_energy_multiplier = 3.8
	sm.material = mat
	glob.mesh = sm
	glob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(glob)
	glob.global_position = from_pos
	var tw := glob.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(glob):
			return
		var p := from_pos.lerp(to_pos, u)
		p.y += sin(u * PI) * 1.15
		glob.global_position = p
	, 0.0, 1.0, 0.28)
	tw.tween_callback(func() -> void:
		if is_instance_valid(glob):
			glob.queue_free()
	)

func _spawn_exploder_overheat_sparks() -> void:
	if not is_inside_tree() or not get_parent():
		return
	var gp := GPUParticles3D.new()
	gp.one_shot = true
	gp.explosiveness = 0.9
	gp.amount = 8
	gp.lifetime = 0.35
	gp.visibility_aabb = AABB(Vector3(-2.0, -1.0, -2.0), Vector3(4.0, 4.0, 4.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3.UP
	pmat.spread = 120.0
	pmat.initial_velocity_min = 2.0
	pmat.initial_velocity_max = 5.0
	pmat.gravity = Vector3(0.0, -8.0, 0.0)
	gp.process_material = pmat
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.45, 0.08)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.38, 0.05)
	mat.emission_energy_multiplier = 4.0
	sm.material = mat
	gp.draw_pass_1 = sm
	get_parent().add_child(gp)
	gp.global_position = global_position + Vector3(0.0, 1.1, 0.0)
	gp.restart()
	gp.emitting = true
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if is_instance_valid(gp):
			gp.queue_free()
	)

func _attack_screamer() -> void:
	# АОЕ звуковая волна: урон, бафф скорости союзникам (22м) и пробуждение спящих (30м)
	if hit_sound:
		var scr_snd := SfxBank.pick("zombie_scream")
		if scr_snd:
			hit_sound.stream = scr_snd
			hit_sound.pitch_scale = randf_range(0.95, 1.12)
			hit_sound.volume_db = 0.0
			hit_sound.play()

	if is_inside_tree() and get_parent():
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.4
		tm.outer_radius = 0.58
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(1.0, 0.25, 0.14, 0.75)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.20, 0.10)
		rmat.emission_energy_multiplier = 3.5
		tm.material = rmat
		ring.mesh = tm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(ring)
		ring.global_position = global_position + Vector3(0.0, 1.1, 0.0)
		var tw := ring.create_tween()
		tw.tween_property(ring, "scale", Vector3(14.0, 1.0, 14.0), 0.42)
		tw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.42)
		tw.tween_callback(func() -> void:
			if is_instance_valid(ring):
				ring.queue_free()
		)

	for e in get_tree().get_nodes_in_group("enemy"):
		if e != self and e is Node3D and is_instance_valid(e) and not (e.get("is_dead") == true):
			var ed: float = global_position.distance_to((e as Node3D).global_position)
			if ed <= 30.0 and (e.get("is_dormant") == true or e.get("is_buried") == true) and e.has_method("wake_up"):
				e.wake_up(false)
			if ed <= 22.0 and e.has_method("apply_rally_buff"):
				e.apply_rally_buff(6.0)

	var players: Array = get_tree().get_nodes_in_group("player")
	for p: Node in players:
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			var dist: float = global_position.distance_to((p as Node3D).global_position)
			if dist <= attack_reach + 0.5:
				if p.has_method("take_damage"):
					var h_dir := ((p as Node3D).global_position - global_position).normalized()
					p.take_damage(attack_dmg, h_dir, global_position)

	var caravans: Array = get_tree().get_nodes_in_group("caravan")
	for c: Node in caravans:
		if c is Node3D and is_instance_valid(c) and not (c.get("is_destroyed") == true):
			var dist: float = global_position.distance_to((c as Node3D).global_position)
			if dist <= attack_reach + 3.2:
				if c.has_method("take_damage"):
					c.take_damage(attack_dmg)

func _get_sand_fx() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/SandEffects")

func _attack_exploder() -> void:
	# Самоубийственный взрыв: наносит урон всем игрокам, каравану и другим зомби в радиусе 6.0, затем погибает
	if is_inside_tree():
		SfxBank.play_3d(get_tree(), "explosion", global_position, 3.0, 0.88, 1.06, 65.0, 10.0)
	var exp_radius: float = 6.0
	var players: Array = get_tree().get_nodes_in_group("player")
	for p: Node in players:
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			var dist: float = global_position.distance_to((p as Node3D).global_position)
			if dist <= 22.0 and p.has_method("add_camera_shake"):
				p.add_camera_shake(clampf(1.0 - dist / 22.0, 0.2, 1.0) * 0.48, 0.38)
			if dist <= exp_radius:
				if p.has_method("take_damage"):
					var h_dir := ((p as Node3D).global_position - global_position).normalized()
					p.take_damage(attack_dmg, h_dir, global_position)

	var caravans: Array = get_tree().get_nodes_in_group("caravan")
	for c: Node in caravans:
		if c is Node3D and is_instance_valid(c) and not (c.get("is_destroyed") == true):
			var dist: float = global_position.distance_to((c as Node3D).global_position)
			if dist <= exp_radius + 1.5:
				if c.has_method("take_damage"):
					c.take_damage(attack_dmg)

	var enemies: Array = get_tree().get_nodes_in_group("enemy")
	for e: Node in enemies:
		if e != self and e is Node3D and is_instance_valid(e) and not (e.get("is_dead") == true):
			var dist: float = global_position.distance_to((e as Node3D).global_position)
			if dist <= exp_radius:
				if e.has_method("take_damage"):
					e.take_damage(attack_dmg)

	var s_fx := _get_sand_fx()
	if s_fx:
		s_fx.add_explosion_crater(global_position)
	_die()

func is_headshot_hit(hit_pos: Vector3) -> bool:
	if hit_pos == Vector3.ZERO:
		return false

	var sc_y: float = maxf(0.1, scale.y)
	var sc_xz: float = maxf(0.1, (scale.x + scale.z) * 0.5)

	# 1. Проверяем точное расстояние до кости Head скелета (радиус черепа ~18 см, исключая грудь на 34 см ниже)
	if is_inside_tree() and cyborg_model_3d and cyborg_model_3d.visible:
		var skel: Skeleton3D = cyborg_model_3d.find_child("GeneralSkeleton", true, false) as Skeleton3D
		if not skel:
			skel = cyborg_model_3d.find_child("Skeleton3D", true, false) as Skeleton3D
		if skel and skel.is_inside_tree():
			var head_idx := skel.find_bone("Head")
			if head_idx != -1:
				var head_world_pos: Vector3 = skel.global_transform * skel.get_bone_global_pose(head_idx).origin
				var dist_to_head := hit_pos.distance_to(head_world_pos)
				# Череп киборга: радиус 0.22м (совпадает с HeadHitbox на кости Head)
				if dist_to_head <= 0.22 * sc_y and hit_pos.y >= (head_world_pos.y - 0.14 * sc_y):
					return true

	# 2. Геометрическая высота: строго зона черепа выше шеи (от 1.58м) в пределах ширины головы (0.22м)
	var local_y: float = (hit_pos.y - global_position.y) / sc_y
	if local_y >= 1.58:
		var horiz_dist := Vector2(hit_pos.x - global_position.x, hit_pos.z - global_position.z).length() / sc_xz
		if horiz_dist <= 0.22:
			return true

	return false

func set_dormant(val: bool) -> void:
	is_dormant = val
	if not val:
		is_buried = false
	if val:
		state = EnemyState.DORMANT
		velocity = Vector3.ZERO
		is_winding_up = false
		if cyborg_model_3d and cyborg_model_3d.has_method("set_dormant"):
			cyborg_model_3d.set_dormant(true)
	else:
		state = EnemyState.IDLE
		if cyborg_model_3d and cyborg_model_3d.has_method("set_dormant"):
			cyborg_model_3d.set_dormant(false)

func set_buried(val: bool) -> void:
	set_dormant(val)
	is_buried = val
	if cyborg_model_3d and cyborg_model_3d.has_method("set_buried"):
		cyborg_model_3d.set_buried(val)

static var _sand_erupt_pmat: ParticleProcessMaterial = null

func _get_biome_sand_color() -> Color:
	var biome: String = DesertGenerator.instance.get_biome_at_z(global_position.z) if (DesertGenerator.instance and is_instance_valid(DesertGenerator.instance)) else "golden_dunes"
	match biome:
		"red_canyon":
			return Color(0.50, 0.24, 0.16)
		"ash_wasteland":
			return Color(0.24, 0.22, 0.22)
		"salt_flats":
			return Color(0.76, 0.78, 0.77)
		_:
			return Color(0.68, 0.57, 0.42)

func _spawn_sand_eruption() -> void:
	if not is_inside_tree() or not get_parent():
		return
	var biome_col: Color = _get_biome_sand_color()
	if _sand_erupt_pmat == null:
		_sand_erupt_pmat = ParticleProcessMaterial.new()
		_sand_erupt_pmat.direction = Vector3.UP
		_sand_erupt_pmat.spread = 58.0
		_sand_erupt_pmat.initial_velocity_min = 2.6
		_sand_erupt_pmat.initial_velocity_max = 6.2
		_sand_erupt_pmat.gravity = Vector3(0.0, -9.8, 0.0)

	# 1. Мелкие комки песка цвета текущего биома
	var clod_mat := StandardMaterial3D.new()
	clod_mat.albedo_color = biome_col.darkened(0.12)
	clod_mat.roughness = 0.94
	var clod_mesh := SphereMesh.new()
	clod_mesh.radius = 0.045
	clod_mesh.height = 0.075
	clod_mesh.radial_segments = 6
	clod_mesh.rings = 3
	clod_mesh.material = clod_mat

	var gp := GPUParticles3D.new()
	gp.one_shot = true
	gp.explosiveness = 0.92
	gp.amount = 22
	gp.lifetime = 0.60
	gp.visibility_aabb = AABB(Vector3(-3.0, -1.0, -3.0), Vector3(6.0, 5.0, 6.0))
	gp.process_material = _sand_erupt_pmat
	gp.draw_pass_1 = clod_mesh
	get_parent().add_child(gp)
	gp.global_position = global_position + Vector3(0.0, 0.16, 0.0)
	gp.restart()
	gp.emitting = true
	get_tree().create_timer(0.8).timeout.connect(func(): if is_instance_valid(gp): gp.queue_free())

	# 2. Объёмное облако пустынной пыли из SandEffects.tex_sand_puff
	var s_fx := _get_sand_fx()
	var puff_tex: Texture2D = s_fx.get("tex_sand_puff") if s_fx else null
	if puff_tex:
		var dust_pmat := ParticleProcessMaterial.new()
		dust_pmat.direction = Vector3.UP
		dust_pmat.spread = 65.0
		dust_pmat.initial_velocity_min = 1.4
		dust_pmat.initial_velocity_max = 3.8
		dust_pmat.gravity = Vector3(0.0, -1.2, 0.0)
		dust_pmat.scale_min = 0.85
		dust_pmat.scale_max = 1.75
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(biome_col.r, biome_col.g, biome_col.b, 0.72), Color(biome_col.r, biome_col.g, biome_col.b, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		var ramp := GradientTexture1D.new()
		ramp.gradient = grad
		dust_pmat.color_ramp = ramp

		var qmat := StandardMaterial3D.new()
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.vertex_color_use_as_albedo = true
		qmat.albedo_texture = puff_tex
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.billboard_keep_scale = true
		var quad := QuadMesh.new()
		quad.size = Vector2(0.95, 0.95)
		quad.material = qmat

		var dust := GPUParticles3D.new()
		dust.one_shot = true
		dust.explosiveness = 0.88
		dust.amount = 14
		dust.lifetime = 0.85
		dust.visibility_aabb = AABB(Vector3(-3.5, -1.0, -3.5), Vector3(7.0, 6.0, 7.0))
		dust.process_material = dust_pmat
		dust.draw_pass_1 = quad
		get_parent().add_child(dust)
		dust.global_position = global_position + Vector3(0.0, 0.25, 0.0)
		dust.restart()
		dust.emitting = true
		get_tree().create_timer(1.0).timeout.connect(func(): if is_instance_valid(dust): dust.queue_free())

func wake_up(alert_allies: bool = true) -> void:
	if is_dead or (not is_dormant and not is_buried):
		return
	var was_buried: bool = is_buried
	is_dormant = false
	is_buried = false
	state = EnemyState.CHASE
	wake_up_timer = 0.85 if was_buried else 0.65
	if was_buried:
		_spawn_sand_eruption()
	if cyborg_model_3d and cyborg_model_3d.has_method("play_wake_up"):
		cyborg_model_3d.play_wake_up()
	if hit_sound:
		var gr_snd := SfxBank.pick("zombie_groan")
		if gr_snd:
			hit_sound.stream = gr_snd
			hit_sound.pitch_scale = _get_voice_pitch()
			hit_sound.volume_db = -2.0
			hit_sound.play()
	if alert_allies and is_inside_tree():
		for e in get_tree().get_nodes_in_group("enemy"):
			if e != self and is_instance_valid(e) and (e.get("is_dormant") == true or e.get("is_buried") == true):
				if (e as Node3D).global_position.distance_to(global_position) <= 10.5 and e.has_method("wake_up"):
					e.wake_up(false)
	if is_inside_tree() and multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		rpc("sync_wake_up")

@rpc("authority", "reliable")
func sync_wake_up() -> void:
	if is_dormant or is_buried:
		var was_buried: bool = is_buried
		is_dormant = false
		is_buried = false
		state = EnemyState.CHASE
		wake_up_timer = 0.85 if was_buried else 0.65
		if was_buried:
			_spawn_sand_eruption()
		if cyborg_model_3d and cyborg_model_3d.has_method("play_wake_up"):
			cyborg_model_3d.play_wake_up()

func _check_dormant_proximity_wake() -> void:
	if not is_inside_tree():
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
			if global_position.distance_to((p as Node3D).global_position) <= 11.5:
				wake_up(true)
				return
	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if caravan and is_instance_valid(caravan) and not (caravan.get("is_destroyed") == true):
		if global_position.distance_to(caravan.global_position) <= 14.5:
			wake_up(true)
			return

func take_damage(amount: int, hit_direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, weapon_name: String = "") -> bool:
	if is_dead:
		return false
	if is_dormant:
		wake_up(true)

	var is_headshot := is_headshot_hit(hit_position)
	var final_amount: int = int(round(amount * 2.5)) if is_headshot else amount
	_last_hit_was_headshot = is_headshot
	_last_hit_dir = hit_direction
	_last_hit_pos = hit_position
	_last_hit_damage = final_amount
	_last_hit_weapon = weapon_name if weapon_name != "" else ("Exploder" if zombie_type == "Exploder" else "")
	if is_headshot:
		_last_hit_zone = "head"
	elif cyborg_model_3d and cyborg_model_3d.visible and cyborg_model_3d.has_method("get_hit_zone"):
		_last_hit_zone = cyborg_model_3d.get_hit_zone(hit_position)
	else:
		_last_hit_zone = "torso"

	# Если урон нанес клиент в мультиплеере, перенаправляем запрос на авторитетный сервер
	if is_inside_tree() and multiplayer and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		rpc_id(1, "request_take_damage", final_amount, hit_direction, hit_position, is_headshot)
		_play_hit_flinch(hit_direction, hit_position, is_headshot)
		return is_headshot

	health -= final_amount
	_play_hit_flinch(hit_direction, hit_position, is_headshot)
	if health > 0 and is_inside_tree():
		var best_p: Node3D = null
		var best_pd: float = INF
		for p in get_tree().get_nodes_in_group("player"):
			if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
				var pd: float = global_position.distance_to((p as Node3D).global_position)
				if pd < best_pd:
					best_pd = pd
					best_p = p as Node3D
		if best_p and best_pd <= 55.0:
			_aggro_target = best_p
			_aggro_timer = 6.5
		if zombie_type in ["Rifleman", "Lasergunner"]:
			_strafe_sign = -_strafe_sign
			_juke_timer = 0.36
		elif zombie_type == "Exploder" and health <= int(max_hp * 0.45):
			_overheat_active = true
	if zombie_type == "Juggernaut" and is_inside_tree():
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p):
				var hud_b := p.get_node_or_null("HUD")
				if hud_b and hud_b.has_method("update_boss_bar"):
					hud_b.update_boss_bar("ПОСЛЕДНИЙ ДЖАГГЕРНАУТ", maxi(0, health), max_hp)

	# Отстрел конечностей в бою при достаточном уроне по руке или ноге
	if health > 0 and _limb_damage.has(_last_hit_zone) and cyborg_model_3d and cyborg_model_3d.visible and cyborg_model_3d.has_method("sever_limb"):
		_limb_damage[_last_hit_zone] += final_amount
		var threshold: int = maxi(26, int(max_hp * 0.34)) if _last_hit_zone.begins_with("arm") else maxi(32, int(max_hp * 0.40))
		if int(_limb_damage[_last_hit_zone]) >= threshold:
			if cyborg_model_3d.sever_limb(_last_hit_zone, hit_direction, get_parent()):
				if _last_hit_zone.begins_with("arm"):
					attack_dmg = maxi(5, int(round(attack_dmg * 0.72)))
				elif _last_hit_zone.begins_with("leg"):
					move_speed *= 0.42
					var d_limbs: Dictionary = cyborg_model_3d.get("dismembered_limbs")
					if d_limbs.get("leg_l", false) and d_limbs.get("leg_r", false):
						health = 0

	if health <= 0:
		_die()
		if is_inside_tree() and multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			rpc("sync_die", hit_direction)
	else:
		if is_inside_tree() and multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			rpc("sync_hurt", hit_direction, hit_position, is_headshot)

	return is_headshot

@rpc("any_peer", "reliable")
func request_take_damage(amount: int, hit_direction: Vector3, hit_position: Vector3, is_headshot: bool = false) -> void:
	if multiplayer.is_server():
		take_damage(amount, hit_direction, hit_position)

@rpc("authority", "reliable")
func sync_die(hit_direction: Vector3) -> void:
	if not is_dead:
		if hit_direction.length_squared() > 0.01:
			velocity += hit_direction.normalized() * 0.7
		_die()

@rpc("authority", "unreliable")
func sync_hurt(hit_direction: Vector3, hit_position: Vector3, is_headshot: bool = false) -> void:
	if not is_dead:
		_play_hit_flinch(hit_direction, hit_position, is_headshot)

## Респавн вдалеке при застревании или отставании: переносит зомби на 32–48м от цели и отправляет в атаку
func respawn_in_distance() -> void:
	if is_dead:
		return
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return

	var target_node: Node3D = player
	if not target_node or not is_instance_valid(target_node):
		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
				target_node = p as Node3D
				break
	if not target_node or not is_instance_valid(target_node):
		var caravans := get_tree().get_nodes_in_group("caravan")
		if not caravans.is_empty() and is_instance_valid(caravans[0]):
			target_node = caravans[0] as Node3D

	if not target_node or not is_instance_valid(target_node):
		return

	var t_pos: Vector3 = target_node.global_position
	var spawn_dist: float = randf_range(32.0, 48.0)
	var angle: float = randf() * TAU

	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if caravan and is_instance_valid(caravan):
		# Сектор спереди каравана по пути (-Z)
		angle = randf_range(-PI * 0.85, -PI * 0.15) if randf() < 0.65 else randf() * TAU

	var rx: float = t_pos.x + cos(angle) * spawn_dist
	var rz: float = t_pos.z + sin(angle) * spawn_dist
	var ry: float = DesertGenerator.get_height(rx, rz) + 0.8
	var new_pos := Vector3(rx, ry, rz)

	_teleport_respawn(new_pos)
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		rpc("sync_teleport_respawn", new_pos)

func _teleport_respawn(new_pos: Vector3) -> void:
	global_position = new_pos
	velocity = Vector3.ZERO
	stuck_accum_time = 0.0
	stuck_detect_timer = 0.0
	avoidance_timer = 0.0
	last_check_pos = new_pos
	state = EnemyState.CHASE
	is_winding_up = false
	if cyborg_model_3d and cyborg_model_3d.visible:
		cyborg_model_3d.update_animation(0.0, true, move_speed, false, false, false)

@rpc("authority", "reliable")
func sync_teleport_respawn(new_pos: Vector3) -> void:
	_teleport_respawn(new_pos)

func _play_hit_flinch(hit_direction: Vector3, hit_position: Vector3, is_headshot: bool = false) -> void:
	hurt_timer = 0.25 if is_headshot else 0.16
	if cyborg_model_3d and cyborg_model_3d.visible:
		if cyborg_model_3d.has_method("set_injured"):
			cyborg_model_3d.set_injured(health < int(max_hp * 0.45))
		if cyborg_model_3d.has_method("play_hit_reaction"):
			cyborg_model_3d.play_hit_reaction(_last_hit_zone)
	if sprite:
		sprite.frame = FRAME_HURT
		var hit_tween: Tween = create_tween().set_parallel(true)
		var flash_color := Color(3.5, 1.8, 0.4, 1.0) if is_headshot else Color(2.5, 0.4, 0.3, 1.0)
		sprite.modulate = flash_color
		hit_tween.tween_property(sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)
		var punch_scale := Vector3(1.15, 0.90, 1.15) if is_headshot else Vector3(1.08, 0.94, 1.08)
		sprite.scale = punch_scale
		hit_tween.tween_property(sprite, "scale", Vector3(1.0, 1.0, 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Кинетический отброс (Knockback) назад: еле-еле заметное вздрагивание (микро-стан 5–10 см)
	var knock_force: float = 0.35 if is_headshot else 0.20
	match zombie_type:
		"Brute":
			knock_force *= 0.3
		"Juggernaut":
			knock_force *= 0.12
		"Crawler":
			knock_force *= 1.2
		"Runner":
			knock_force *= 0.7
	if hit_direction.length_squared() > 0.01:
		var kb_dir: Vector3 = hit_direction.normalized()
		kb_dir.y = 0.0
		if kb_dir.length_squared() > 0.001:
			velocity += kb_dir.normalized() * knock_force
	elif player:
		var away: Vector3 = (global_position - player.global_position).normalized()
		away.y = 0.0
		velocity += away * (knock_force * 0.9)

	# Кровь и искры в точке попадания
	var blood_position := hit_position
	if blood_position == Vector3.ZERO:
		blood_position = global_position + Vector3(0.0, 1.4 if is_headshot else 0.9, 0.0)

	if is_headshot:
		_spawn_headshot_blood(blood_position, hit_direction)
	else:
		_spawn_hit_blood(blood_position, hit_direction)

	var s_fx := _get_sand_fx()
	if s_fx:
		s_fx.add_blood_splatter(global_position, hit_direction)

	if hit_sound and not hit_sound.playing:
		var hurt_snd := SfxBank.pick("zombie_hurt")
		if hurt_snd:
			hit_sound.stream = hurt_snd
			hit_sound.pitch_scale = _get_voice_pitch()
			hit_sound.volume_db = -3.0
			hit_sound.play()
	if randf() < 0.45 and is_inside_tree():
		SfxBank.play_3d(get_tree(), "cyber_hydraulic" if randf() < 0.55 else "metal_clang", global_position + Vector3(0.0, 1.0, 0.0), -8.0, 0.90, 1.15, 22.0)

func hitscan_hit(damage: float, hit_direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, weapon_name: String = "") -> bool:
	return take_damage(int(damage), hit_direction, hit_position, weapon_name)

func projectile_hit(damage: float, hit_direction: Vector3 = Vector3.ZERO, hit_position: Vector3 = Vector3.ZERO, weapon_name: String = "") -> bool:
	return take_damage(int(damage), hit_direction, hit_position, weapon_name)

static var _hs_spark_pmat: ParticleProcessMaterial = null
static var _hs_spark_mesh: SphereMesh = null
static var _hit_blood_pmat: ParticleProcessMaterial = null
static var _hit_blood_mesh: SphereMesh = null
static var _blood_mist_pmat: ParticleProcessMaterial = null
static var _blood_mist_quad: QuadMesh = null

static func _basis_from_dir(dir: Vector3) -> Basis:
	var n := dir.normalized() if dir.length_squared() > 0.001 else Vector3.UP
	var up_ref := Vector3.RIGHT if absf(n.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var x_ax := up_ref.cross(n).normalized()
	var z_ax := x_ax.cross(n).normalized()
	return Basis(x_ax, n, z_ax)

func _spawn_headshot_blood(pos: Vector3, hit_direction: Vector3) -> void:
	if not is_inside_tree() or not get_tree() or not get_parent():
		return
	_spawn_hit_blood(pos, hit_direction, true)
	if _hs_spark_pmat == null:
		_hs_spark_pmat = ParticleProcessMaterial.new()
		_hs_spark_pmat.direction = Vector3.UP
		_hs_spark_pmat.spread = 58.0
		_hs_spark_pmat.initial_velocity_min = 4.5
		_hs_spark_pmat.initial_velocity_max = 9.2
		_hs_spark_pmat.gravity = Vector3(0.0, -13.0, 0.0)
		_hs_spark_pmat.scale_min = 1.2
		_hs_spark_pmat.scale_max = 2.2
	if _hs_spark_mesh == null:
		var spark_material := StandardMaterial3D.new()
		spark_material.albedo_color = Color(1.0, 0.78, 0.25, 1.0)
		spark_material.emission_enabled = true
		spark_material.emission = Color(1.0, 0.65, 0.15, 1.0)
		spark_material.emission_energy_multiplier = 4.5
		_hs_spark_mesh = SphereMesh.new()
		_hs_spark_mesh.radius = 0.025
		_hs_spark_mesh.height = 0.05
		_hs_spark_mesh.material = spark_material

	var spray_direction := Vector3.UP
	if hit_direction.length_squared() > 0.01:
		spray_direction += -hit_direction.normalized() * 0.6
	var p := GPUParticles3D.new()
	p.name = "HeadshotSparks"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 34
	p.lifetime = 0.55
	p.visibility_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))
	p.process_material = _hs_spark_pmat
	p.draw_pass_1 = _hs_spark_mesh

	get_parent().add_child(p)
	p.global_transform = Transform3D(_basis_from_dir(spray_direction), pos)
	p.restart()
	p.emitting = true
	var timer := get_tree().create_timer(p.lifetime + 0.15)
	timer.timeout.connect(func(): if is_instance_valid(p): p.queue_free())

func _spawn_hit_blood(pos: Vector3, hit_direction: Vector3, intense: bool = false) -> void:
	if not is_inside_tree() or not get_tree() or not get_parent():
		return
	if _hit_blood_pmat == null:
		_hit_blood_pmat = ParticleProcessMaterial.new()
		_hit_blood_pmat.direction = Vector3.UP
		_hit_blood_pmat.spread = 42.0
		_hit_blood_pmat.initial_velocity_min = 3.2
		_hit_blood_pmat.initial_velocity_max = 7.8
		_hit_blood_pmat.gravity = Vector3(0.0, -11.5, 0.0)
		_hit_blood_pmat.scale_min = 1.2
		_hit_blood_pmat.scale_max = 2.2
	if _hit_blood_mesh == null:
		var droplet_material := StandardMaterial3D.new()
		droplet_material.albedo_color = Color(0.42, 0.01, 0.015, 1.0)
		droplet_material.roughness = 0.12
		droplet_material.metallic = 0.08
		_hit_blood_mesh = SphereMesh.new()
		_hit_blood_mesh.radius = 0.032
		_hit_blood_mesh.height = 0.064
		_hit_blood_mesh.material = droplet_material

	var spray_direction := Vector3.UP * 0.45
	if hit_direction.length_squared() > 0.01:
		spray_direction += hit_direction.normalized() * 0.85
	var b_xf := Transform3D(_basis_from_dir(spray_direction), pos)

	var p := GPUParticles3D.new()
	p.name = "HitBlood"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 38 if intense else 26
	p.lifetime = 0.78 if intense else 0.65
	p.visibility_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))
	p.process_material = _hit_blood_pmat
	p.draw_pass_1 = _hit_blood_mesh

	get_parent().add_child(p)
	p.global_transform = b_xf
	p.restart()
	p.emitting = true
	var timer := get_tree().create_timer(p.lifetime + 0.15)
	timer.timeout.connect(func(): if is_instance_valid(p): p.queue_free())

	# Облачко тёмно-багрового кровавого аэрозоля
	var s_fx := _get_sand_fx()
	if s_fx and s_fx.get("tex_sand_puff"):
		if _blood_mist_pmat == null:
			_blood_mist_pmat = ParticleProcessMaterial.new()
			_blood_mist_pmat.direction = Vector3.UP
			_blood_mist_pmat.spread = 55.0
			_blood_mist_pmat.initial_velocity_min = 1.2
			_blood_mist_pmat.initial_velocity_max = 3.0
			_blood_mist_pmat.gravity = Vector3(0.0, -1.5, 0.0)
			_blood_mist_pmat.scale_min = 0.7
			_blood_mist_pmat.scale_max = 1.4
			var grad := Gradient.new()
			grad.colors = PackedColorArray([Color(0.45, 0.02, 0.03, 0.65), Color(0.28, 0.01, 0.015, 0.0)])
			grad.offsets = PackedFloat32Array([0.0, 1.0])
			var grad_tex := GradientTexture1D.new()
			grad_tex.gradient = grad
			_blood_mist_pmat.color_ramp = grad_tex
		if _blood_mist_quad == null:
			var m_mat := StandardMaterial3D.new()
			m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m_mat.vertex_color_use_as_albedo = true
			m_mat.albedo_texture = s_fx.tex_sand_puff
			m_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m_mat.billboard_keep_scale = true
			_blood_mist_quad = QuadMesh.new()
			_blood_mist_quad.size = Vector2(0.75, 0.75)
			_blood_mist_quad.material = m_mat

		var mist := GPUParticles3D.new()
		mist.name = "BloodMist"
		mist.emitting = false
		mist.one_shot = true
		mist.explosiveness = 0.95
		mist.amount = 8 if intense else 5
		mist.lifetime = 0.45
		mist.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
		mist.process_material = _blood_mist_pmat
		mist.draw_pass_1 = _blood_mist_quad
		get_parent().add_child(mist)
		mist.global_transform = b_xf
		mist.restart()
		mist.emitting = true
		var t_mist := get_tree().create_timer(mist.lifetime + 0.15)
		t_mist.timeout.connect(func(): if is_instance_valid(mist): mist.queue_free())

func _trigger_kill_hitstop() -> void:
	if _hitstop_active or not is_inside_tree() or get_tree().paused:
		return
	if multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty():
		return
	_hitstop_active = true
	Engine.time_scale = 0.28
	var t := get_tree().create_timer(0.038, true, false, true)
	t.timeout.connect(func():
		Engine.time_scale = 1.0
		_hitstop_active = false
	)

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	is_buried = false
	state = EnemyState.DEAD
	velocity = Vector3.ZERO
	shape.disabled = true
	if _laser_telegraph_mesh and is_instance_valid(_laser_telegraph_mesh):
		_laser_telegraph_mesh.queue_free()
		_laser_telegraph_mesh = null

	var is_overkill: bool = (health <= -30 or _last_hit_damage >= 55 or zombie_type == "Exploder")
	if cyborg_model_3d and cyborg_model_3d.visible:
		if _last_hit_was_headshot and cyborg_model_3d.has_method("sever_limb"):
			cyborg_model_3d.sever_limb("head", _last_hit_dir, get_parent())
		elif _last_hit_zone != "torso" and (_last_hit_damage >= 28 or is_overkill) and cyborg_model_3d.has_method("sever_limb"):
			cyborg_model_3d.sever_limb(_last_hit_zone, _last_hit_dir, get_parent())

		if is_overkill and cyborg_model_3d.has_method("sever_limb"):
			var extra_zones := ["arm_l", "arm_r", "leg_l", "leg_r"]
			extra_zones.shuffle()
			var extra_count := randi_range(1, 2)
			for k in range(extra_count):
				cyborg_model_3d.sever_limb(extra_zones[k], _last_hit_dir, get_parent())

		if cyborg_model_3d.has_method("start_ragdoll"):
			cyborg_model_3d.start_ragdoll(_last_hit_zone, _last_hit_dir, _last_hit_damage, scale.y, _last_hit_weapon)
		else:
			cyborg_model_3d.update_animation(0.0, false, 0.0, false, false, true)

	enemy_died.emit()
	if is_inside_tree():
		EnemySquadBrain.notify_ally_died(get_tree(), global_position, _last_hit_pos)

	if is_inside_tree() and get_parent():
		if _last_hit_was_headshot:
			var head_pt := _last_hit_pos if _last_hit_pos != Vector3.ZERO else global_position + Vector3(0.0, 1.65, 0.0)
			GoreGibClass.spawn_burst(get_parent(), head_pt, _last_hit_dir, 9, true, false)
			_spawn_headshot_blood(head_pt, _last_hit_dir)
			_trigger_kill_hitstop()
		elif is_overkill:
			GoreGibClass.spawn_burst(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), _last_hit_dir, 12, false, true)
			_trigger_kill_hitstop()
		else:
			GoreGibClass.spawn_burst(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), _last_hit_dir, 4, false, false)

	# Брызги крови на визор игрока при близком убийстве в стиле DOOM 2016
	if is_inside_tree():
		for p in get_tree().get_nodes_in_group("player"):
			if p is Node3D and is_instance_valid(p) and not (p.get("is_dead") == true):
				var p_dist: float = global_position.distance_to((p as Node3D).global_position)
				var threshold: float = 7.5 if (is_overkill or _last_hit_was_headshot) else 4.5
				if p_dist <= threshold:
					var hud_n := p.get_node_or_null("HUD")
					if hud_n and hud_n.has_method("add_screen_blood_splatter"):
						hud_n.add_screen_blood_splatter(randi_range(2, 5))
					if p.has_method("add_camera_shake"):
						p.add_camera_shake(0.18, 0.16)

	# Награда курьеру (динары и редкие запчасти) на сервере / в одиночке
	if is_inside_tree() and (not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
		var dinar_reward: int = 65 if zombie_type == "Juggernaut" else (8 if zombie_type == "Brute" else (5 if zombie_type in ["Spitter", "Screamer", "Exploder"] else 3))
		var part_reward: int = 5 if zombie_type == "Juggernaut" else (1 if (zombie_type == "Brute" or randf() < 0.30) else 0)
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and not (p.get("is_dead") == true):
				if p.get("enemies_killed_count") != null:
					p.set("enemies_killed_count", int(p.get("enemies_killed_count")) + 1)
				if _last_hit_was_headshot and p.get("headshots_count") != null:
					p.set("headshots_count", int(p.get("headshots_count")) + 1)
				if zombie_type == "Juggernaut" and p.get("juggernauts_killed_count") != null:
					p.set("juggernauts_killed_count", int(p.get("juggernauts_killed_count")) + 1)
				if p.has_method("grant_combat_loot"):
					p.grant_combat_loot(dinar_reward, part_reward)
				if (zombie_type == "Brute" and randf() < 0.50) or randf() < 0.14:
					if p.has_method("add_scavenged_ammo"):
						p.add_scavenged_ammo("drop")
					elif p.has_method("add_ammo"):
						p.add_ammo(10)
			if is_instance_valid(p) and zombie_type == "Juggernaut":
				var hud_b := p.get_node_or_null("HUD")
				if hud_b and hud_b.has_method("hide_boss_bar"):
					hud_b.hide_boss_bar()
		if zombie_type == "Juggernaut":
			var sd := get_tree().get_first_node_in_group("story_director")
			if sd and sd.has_method("on_boss_defeated"):
				sd.on_boss_defeated()
			var radio := get_tree().get_first_node_in_group("radio_chronicle")
			if radio and radio.has_method("trigger_event_transmission"):
				radio.trigger_event_transmission("АВАНПОСТ // СВОДКА", "Джаггернаут повержен! Забирай трофеи и двигай караван дальше.", Color(0.45, 1.0, 0.55))
			if get_parent():
				var drop_m := DungeonLoot3D.create_medkit_pickup(global_position + Vector3(-1.0, 0.0, 0.0))
				var drop_a := DungeonLoot3D.create_ammo_pickup(global_position + Vector3(1.0, 0.0, 0.0))
				var drop_s := DungeonLoot3D.create_scrap_parts_pickup(global_position + Vector3(0.0, 0.0, 1.0))
				get_parent().add_child(drop_m)
				get_parent().add_child(drop_a)
				get_parent().add_child(drop_s)

	# Растекающаяся лужа крови под телом поверженного киборга
	var pool_scale: float = 2.8 if zombie_type == "Brute" else 2.1
	var s_fx := _get_sand_fx()
	if s_fx:
		s_fx.add_blood_pool(global_position, pool_scale)
		if is_overkill:
			for k in range(3):
				var ang := float(k) * (TAU / 3.0) + randf_range(-0.3, 0.3)
				s_fx.add_blood_splatter(global_position + Vector3(cos(ang) * 1.4, 0.0, sin(ang) * 1.4), _last_hit_dir, 1.4)

	if die_sound:
		var d_snd := SfxBank.pick("zombie_die")
		if d_snd:
			die_sound.stream = d_snd
		die_sound.pitch_scale = _get_voice_pitch()
		die_sound.play()

	sprite.frame = FRAME_DIE1
	await get_tree().create_timer(0.35).timeout
	sprite.frame = FRAME_DEAD

	await get_tree().create_timer(12.0).timeout
	var fade_tween: Tween = create_tween().set_parallel(true)
	fade_tween.tween_property(sprite, "modulate:a", 0.0, 2.0)
	if cyborg_model_3d and cyborg_model_3d.visible:
		fade_tween.tween_property(self, "global_position:y", global_position.y - 1.2, 2.0)
	await fade_tween.finished
	queue_free()
