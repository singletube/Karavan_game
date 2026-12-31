extends Node3D

# =========================================================================
# REALISTIC CYBORG ZOMBIE CONTROLLER
# Использует универсальный модульный шаблон zombie_cyborg_template.glb
# с высокодетализированной скульптурной 3D-анатомией, 2K PBR-текстурами
# и скелетными анимациями ZombieRig (Idle, Walk, Run, Attack, Hit, Death, Roar).
# =========================================================================

var current_type: String = "Walker"

# Ссылки на ноды
var _model_instance: Node3D = null
var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null
var eye_lights: Array[OmniLight3D] = []
var core_lights: Array[OmniLight3D] = []

# Состояние
var is_moving: bool = false
var is_attacking: bool = false
var is_hurt: bool = false
var is_dead: bool = false
var has_died: bool = false
var death_timer: float = 0.0
var overload_pulse_timer: float = 0.0
# Замах — это отдельный сигнал от enemy.gd: клип Attack должен проигрываться
# один раз за цикл атаки, а не перезапускаться на всём кулдауне.
var _attack_windup: bool = false
var _attack_pending: bool = false
# Одноразовый клип (Hit/Attack/Roar) блокирует смену анимаций до полного окончания
# (сигнал animation_finished), чтобы зомби не «каротили и не дёргались».
var _active_locked_anim: String = ""
var _hit_pending: bool = false
var is_dormant: bool = false
var _dormant_flicker_t: float = 0.0
var is_decapitated: bool = false
var _head_bone_idx: int = -1
var head_hitbox: Area3D = null
var _head_col_shape: CollisionShape3D = null

# --- Расчленение и рэгдолл ---
const ZombieRagdollClass = preload("res://scripts/zombie_ragdoll.gd")
const GoreGibClass = preload("res://scripts/gore_gib.gd")
const ZombieAnimLib = preload("res://scripts/zombie_anim_library.gd")
var dismembered_limbs: Dictionary = {}
var _walk_variant: String = "Walk"
var _idle_switch_timer: float = 4.2
var _current_idle_anim: String = "Idle"
var _last_attack_idx: int = 0
var _last_hit_zone: String = "torso"
var _is_injured: bool = false
var _bone_indices: Dictionary = {}
var _limb_meshes: Dictionary = {}
var _limb_is_cyber: Dictionary = {}
var _ragdoll_active: bool = false
var _ragdoll_ctrl: ZombieRagdoll = null
var _active_config: Dictionary = {}

# Короткое замыкание глазных имплантов (~42% зомби с глазами)
var _eye_short_circuit: bool = false
var _short_circuit_timer: float = 0.0
var _last_ai_visual_mode: String = ""
var _short_circuit_spark_cd: float = 1.5
static var _eye_spark_pmat: ParticleProcessMaterial = null
static var _eye_spark_mesh: BoxMesh = null

# Огнестрельное / лазерное оружие в правой руке (Rifleman / Lasergunner)
var _weapon_mount: Node3D = null
var _weapon_muzzle: Marker3D = null
var _muzzle_light: OmniLight3D = null
var _muzzle_flash_timer: float = 0.0

# Полузакопанное состояние в песке
var is_buried: bool = false
var _sand_mound: MeshInstance3D = null
var _emerge_tween: Tween = null
static var _sand_mound_mesh: ArrayMesh = null
static var _sand_mound_fallback_mat: StandardMaterial3D = null

# Базовый цвет свечения для данного киборга
var glow_color: Color = Color(1.0, 0.08, 0.02)

# Естественная скорость движения, заложенная в анимациях (м/с при масштабе 1.0).
# Walk/Run в шаблоне развёрнуты во времени и отсинхронизированы по длине шага,
# поэтому скорость воспроизведения подбирается под реальную скорость врага.
# Значения пересчитаны под текущий шаг: амплитуда замаха бедра ограничена, из-за
# чего шаг стал короче (Walk ~0.70, Run ~0.75 от исходного).
const WALK_NATURAL_SPEED := 2.1
const RUN_NATURAL_SPEED := 5.9
# Реакция на попадание (Hit) проигрывается целиком, но быстро: 0.9 с клипа
# укладываются примерно в окно стана 0.22–0.32 с.
const HIT_ANIM_SPEED := 2.0

func _ready() -> void:
	pass

func _process(delta: float) -> void:
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer -= delta
		if _muzzle_flash_timer <= 0.0 and _muzzle_light and is_instance_valid(_muzzle_light):
			_muzzle_light.light_energy = 0.0

	if not _eye_short_circuit or eye_lights.is_empty():
		return
	if is_dead or has_died or _ragdoll_active or is_decapitated:
		return

	_short_circuit_timer += delta
	var base_e: float = 0.03 if is_dormant else (0.12 if is_buried else 0.32)
	var s1: float = sin(_short_circuit_timer * 19.3)
	var s2: float = sin(_short_circuit_timer * 47.7 + 1.3)
	var glitch: float = 1.0
	if s1 * s2 > 0.42:
		glitch = 0.02 # Кратковременное отключение
	elif s1 + s2 > 1.35:
		glitch = 1.72 # Вспышка перегрузки

	for l in eye_lights:
		if is_instance_valid(l):
			l.light_energy = base_e * glitch

	if not is_dormant and not is_buried and glitch > 1.5:
		_short_circuit_spark_cd -= delta
		if _short_circuit_spark_cd <= 0.0:
			_short_circuit_spark_cd = randf_range(1.6, 3.8)
			_spawn_eye_spark()

func _spawn_eye_spark() -> void:
	if eye_lights.is_empty() or not is_inside_tree():
		return
	var l: OmniLight3D = eye_lights[randi() % eye_lights.size()]
	if not is_instance_valid(l) or not l.is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(l.global_position) > 784.0:
		return
	var parent_world := get_parent()
	if parent_world and parent_world.get_parent():
		parent_world = parent_world.get_parent()
	if not parent_world or not is_instance_valid(parent_world):
		return

	if _eye_spark_pmat == null:
		_eye_spark_pmat = ParticleProcessMaterial.new()
		_eye_spark_pmat.direction = Vector3(0.0, 0.4, -1.0)
		_eye_spark_pmat.spread = 65.0
		_eye_spark_pmat.initial_velocity_min = 1.6
		_eye_spark_pmat.initial_velocity_max = 4.2
		_eye_spark_pmat.gravity = Vector3(0.0, -9.8, 0.0)
	if _eye_spark_mesh == null:
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.75, 0.92, 1.0)
		smat.emission_enabled = true
		smat.emission = Color(0.55, 0.85, 1.0)
		smat.emission_energy_multiplier = 4.2
		_eye_spark_mesh = BoxMesh.new()
		_eye_spark_mesh.size = Vector3(0.022, 0.022, 0.045)
		_eye_spark_mesh.material = smat

	var gp := GPUParticles3D.new()
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.amount = 5
	gp.lifetime = 0.25
	gp.visibility_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3.0, 3.0, 3.0))
	gp.process_material = _eye_spark_pmat
	gp.draw_pass_1 = _eye_spark_mesh
	parent_world.add_child(gp)
	gp.global_position = l.global_position
	gp.restart()
	gp.emitting = true
	get_tree().create_timer(0.35).timeout.connect(func(): if is_instance_valid(gp): gp.queue_free())

func setup_type(type_name: String) -> void:
	current_type = type_name
	_clear_model()

	# Получаем конфигурацию под конкретный игровой тип (рандомные вариации для всех типов)
	var cfg: Dictionary = ZombieCyborgCustomizer.get_config_for_type(current_type, randi())
	_active_config = cfg
	if cfg.has("colors") and cfg["colors"].has("glow_color"):
		glow_color = cfg["colors"]["glow_color"]

	# Инстанцируем модульный шаблон и применяем конфигурацию слотов и материалов
	_model_instance = ZombieCyborgCustomizer.instantiate_customized(cfg)
	if not _model_instance:
		push_error("CyborgModel3D: Не удалось создать модель для типа " + current_type)
		return

	_model_instance.name = "RealZombieCyborgInstance"
	add_child(_model_instance)

	# Поиск AnimationPlayer внутри glb
	anim_player = _model_instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not anim_player:
		for c in _model_instance.find_children("*", "AnimationPlayer", true, false):
			anim_player = c as AnimationPlayer
			break

	if anim_player:
		_configure_animation_loops()
		if not anim_player.animation_finished.is_connected(_on_anim_finished):
			anim_player.animation_finished.connect(_on_anim_finished)

	# Поиск Skeleton3D
	skeleton = _model_instance.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skeleton:
		for c in _model_instance.find_children("*", "Skeleton3D", true, false):
			skeleton = c as Skeleton3D
			break

	if skeleton:
		_head_bone_idx = skeleton.find_bone("Head")
		_cache_dismember_data(cfg)
	else:
		_head_bone_idx = -1

	if anim_player and skeleton:
		ZombieAnimLib.install_on(anim_player, skeleton)
		_configure_animation_loops()

	if current_type == "Crawler" or current_type == "Spitter":
		_walk_variant = "Walk_Hunched"
	elif current_type == "Rifleman" or current_type == "Lasergunner":
		_walk_variant = "Walk_RifleAim"
	elif current_type == "Walker":
		var r := randf()
		_walk_variant = "Walk" if r < 0.50 else ("Walk_Limp" if r < 0.68 else ("Walk_Stagger" if r < 0.84 else "Walk_Hunched"))
	else:
		_walk_variant = "Walk" if randf() < 0.72 else "Walk_Stagger"
	_current_idle_anim = "Idle_RifleAim" if (current_type == "Rifleman" or current_type == "Lasergunner") else "Idle"
	_idle_switch_timer = randf_range(3.5, 6.5)

	# Настройка масштаба под анатомию и боевую роль
	_apply_type_customization()

	# Динамические источники света ТОЛЬКО на активных глазных имплантах + оружие в руке
	if skeleton:
		_setup_lights(cfg)
		_setup_held_weapon(current_type)

	# Запуск анимации покоя
	if anim_player and anim_player.has_animation(_current_idle_anim):
		anim_player.play(_current_idle_anim)
	elif anim_player and anim_player.has_animation("Idle"):
		anim_player.play("Idle")

func _clear_model() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_model_instance = null
	anim_player = null
	skeleton = null
	eye_lights.clear()
	core_lights.clear()
	is_dead = false
	has_died = false
	death_timer = 0.0
	is_hurt = false
	is_attacking = false
	is_moving = false
	overload_pulse_timer = 0.0
	_attack_windup = false
	_attack_pending = false
	_active_locked_anim = ""
	_hit_pending = false
	is_dormant = false
	_dormant_flicker_t = 0.0
	is_decapitated = false
	_head_bone_idx = -1
	head_hitbox = null
	_head_col_shape = null
	dismembered_limbs.clear()
	_bone_indices.clear()
	_limb_meshes.clear()
	_limb_is_cyber.clear()
	_ragdoll_active = false
	_ragdoll_ctrl = null
	_active_config.clear()
	_eye_short_circuit = false
	_short_circuit_timer = 0.0
	_weapon_mount = null
	_weapon_muzzle = null
	_muzzle_light = null
	_muzzle_flash_timer = 0.0
	is_buried = false
	if _emerge_tween and is_instance_valid(_emerge_tween):
		_emerge_tween.kill()
	_emerge_tween = null
	_sand_mound = null

func _configure_animation_loops() -> void:
	if not anim_player:
		return
	var looping_anims = ["Idle", "Idle_Twitch", "Idle_Scan", "Idle_RifleAim", "Dormant_Slump", "Buried_Idle", "Walk", "Walk_Limp", "Walk_Hunched", "Walk_Stagger", "Walk_RifleAim", "Run", "Run_Berserk"]
	for a_name in looping_anims:
		if anim_player.has_animation(a_name):
			anim_player.get_animation(a_name).loop_mode = Animation.LOOP_LINEAR

	var single_anims = ["Attack", "Attack_RightSwipe", "Attack_DoubleSlam", "Attack_BiteLunge", "Attack_Spit", "Attack_RifleFire", "Attack_LaserFire", "Attack_Backhand", "Death", "Hit", "Hit_Left", "Hit_Right", "Roar", "WakeUp_Stand", "Emerge_From_Sand"]
	for a_name in single_anims:
		if anim_player.has_animation(a_name):
			anim_player.get_animation(a_name).loop_mode = Animation.LOOP_NONE

func _apply_type_customization() -> void:
	# Общий размер врага задаётся масштабом корневого Enemy (enemy.gd), чтобы
	# визуальная модель и капсула столкновения совпадали. Здесь остаётся только
	# приседающая поза для низкого разведчика Crawler.
	match current_type:
		"Crawler":
			scale = Vector3(0.95, 0.75, 0.95)
		_:
			scale = Vector3.ONE

func _get_or_create_bone_att(bone_name: String) -> BoneAttachment3D:
	if not skeleton:
		return null
	for c in skeleton.get_children():
		if c is BoneAttachment3D and c.bone_name == bone_name:
			return c
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	att.name = "Att_" + bone_name
	skeleton.add_child(att)
	return att

func _setup_lights(cfg: Dictionary) -> void:
	# Свет идёт ТОЛЬКО из активных глазных имплантов на голове (0, 1 или 2 фонаря).
	var head_att := _get_or_create_bone_att("Head")
	if not head_att:
		return

	var active_slots: Array = cfg.get("slots", [])
	var has_visor: bool = active_slots.has("Slot_Head_Visor_Full")
	var has_l_eye: bool = has_visor or active_slots.has("Slot_Head_CranialPlate_L")
	var has_r_eye: bool = has_visor or active_slots.has("Slot_Head_CranialPlate_R")

	if has_l_eye:
		var eye_l := OmniLight3D.new()
		eye_l.name = "CyberEyeLight_L"
		eye_l.light_color = glow_color
		eye_l.light_energy = 0.32
		eye_l.omni_range = 0.62
		eye_l.omni_attenuation = 2.8
		eye_l.shadow_enabled = false
		eye_l.distance_fade_enabled = true
		eye_l.distance_fade_begin = 16.0
		eye_l.distance_fade_length = 6.0
		eye_l.position = Vector3(-0.036, 0.08, -0.095)
		head_att.add_child(eye_l)
		eye_lights.append(eye_l)

	if has_r_eye:
		var eye_r := OmniLight3D.new()
		eye_r.name = "CyberEyeLight_R"
		eye_r.light_color = glow_color
		eye_r.light_energy = 0.32
		eye_r.omni_range = 0.62
		eye_r.omni_attenuation = 2.8
		eye_r.shadow_enabled = false
		eye_r.distance_fade_enabled = true
		eye_r.distance_fade_begin = 16.0
		eye_r.distance_fade_length = 6.0
		eye_r.position = Vector3(0.036, 0.08, -0.095)
		head_att.add_child(eye_r)
		eye_lights.append(eye_r)

	_eye_short_circuit = (not eye_lights.is_empty()) and (randf() < 0.42)
	_short_circuit_timer = randf_range(0.0, 10.0)

	# Точный хитбокс головы, привязанный к кости Head (совпадает с 3D-черепом в любой анимации)
	head_hitbox = Area3D.new()
	head_hitbox.name = "HeadHitbox"
	head_hitbox.add_to_group("EnemiesHead")
	head_hitbox.collision_layer = 2
	head_hitbox.collision_mask = 0
	_head_col_shape = CollisionShape3D.new()
	var h_box := BoxShape3D.new()
	h_box.size = Vector3(0.36, 0.36, 0.36)
	_head_col_shape.shape = h_box
	_head_col_shape.position = Vector3(0.0, 0.08, 0.0)
	head_hitbox.add_child(_head_col_shape)
	head_att.add_child(head_hitbox)

func _setup_held_weapon(type_name: String) -> void:
	if type_name != "Rifleman" and type_name != "Lasergunner":
		return
	var hand_att := _get_or_create_bone_att("Hand.R")
	if not hand_att:
		return

	var glb_path: String = "res://models/weapons/AssaultRifle.glb" if type_name == "Rifleman" else "res://models/weapons/LaserGun.glb"
	var res := load(glb_path)
	if not (res is PackedScene):
		return

	_weapon_mount = Node3D.new()
	_weapon_mount.name = "HeldWeaponMount"
	hand_att.add_child(_weapon_mount)

	var weapon_inst := (res as PackedScene).instantiate() as Node3D
	if not weapon_inst:
		return
	_weapon_mount.add_child(weapon_inst)

	if type_name == "Rifleman":
		weapon_inst.scale = Vector3.ONE * 0.34
		weapon_inst.position = Vector3(0.02, 0.05, -0.04)
		weapon_inst.rotation_degrees = Vector3(82.0, 90.0, 0.0)
	else:
		weapon_inst.scale = Vector3.ONE * 0.92
		weapon_inst.position = Vector3(0.02, 0.06, -0.04)
		weapon_inst.rotation_degrees = Vector3(82.0, 0.0, 0.0)

	_weapon_muzzle = Marker3D.new()
	_weapon_muzzle.name = "MuzzleMarker"
	_weapon_muzzle.position = Vector3(0.0, 0.055, -0.54) if type_name == "Lasergunner" else Vector3(0.0, 0.14, -1.35)
	weapon_inst.add_child(_weapon_muzzle)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "WeaponMuzzleLight"
	_muzzle_light.light_color = Color(0.18, 0.88, 1.0) if type_name == "Lasergunner" else Color(1.0, 0.65, 0.22)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 4.5
	_muzzle_light.shadow_enabled = false
	_weapon_muzzle.add_child(_muzzle_light)

func get_weapon_muzzle_pos() -> Vector3:
	if _weapon_muzzle and is_instance_valid(_weapon_muzzle) and _weapon_muzzle.is_inside_tree():
		return _weapon_muzzle.global_position
	return global_position + Vector3(0.0, 1.35, 0.0)

func flash_weapon_muzzle(color: Color, energy: float = 4.5, duration: float = 0.08) -> void:
	if _muzzle_light and is_instance_valid(_muzzle_light):
		_muzzle_light.light_color = color
		_muzzle_light.light_energy = energy
		_muzzle_flash_timer = duration

func play_ranged_attack_anim() -> void:
	if not anim_player or is_dead or has_died:
		return
	var atk_anim: String = _pick_attack_anim()
	if anim_player.has_animation(atk_anim):
		_active_locked_anim = atk_anim
		_play_anim(atk_anim, 0.08, 1.0)
		if anim_player.current_animation == atk_anim:
			anim_player.seek(0.0, true)

# =========================================================================
# УПРАВЛЕНИЕ АНИМАЦИЯМИ (ВЫЗЫВАЕТСЯ ИЗ ENEMY.GD)
# =========================================================================
func _play_anim(p_name: String, blend: float = 0.1, custom_speed: float = 1.0) -> void:
	if not anim_player or not anim_player.has_animation(p_name):
		return
	if anim_player.current_animation != p_name or not anim_player.is_playing():
		anim_player.play(p_name, blend, 1.0)
	# speed_scale обновляем каждый кадр, чтобы шаг не «скользил» при смене
	# фактической скорости (обход препятствий, замедление, рывок).
	anim_player.speed_scale = custom_speed

## Вызывается из enemy.gd при каждом новом попадании.
func play_hit_reaction(hit_zone: String = "torso") -> void:
	_hit_pending = true
	_last_hit_zone = hit_zone

func set_injured(val: bool) -> void:
	_is_injured = val

func _pick_attack_anim() -> String:
	_last_attack_idx += 1
	var pool: Array[String] = ["Attack", "Attack_RightSwipe", "Attack_Backhand"]
	match current_type:
		"Screamer":
			pool = ["Roar"]
		"Runner":
			pool = ["Attack_BiteLunge", "Attack_RightSwipe", "Attack_Backhand"]
		"Crawler":
			pool = ["Attack_BiteLunge"]
		"Brute", "Juggernaut":
			pool = ["Attack_DoubleSlam", "Attack", "Attack_Backhand"]
		"Spitter":
			pool = ["Attack_Spit"]
		"Rifleman":
			pool = ["Attack_RifleFire"]
		"Lasergunner":
			pool = ["Attack_LaserFire"]
	var chosen: String = pool[_last_attack_idx % pool.size()]
	if anim_player and anim_player.has_animation(chosen):
		return chosen
	return "Roar" if current_type == "Screamer" else "Attack"

func _pick_hit_anim() -> String:
	var chosen := "Hit"
	if _last_hit_zone == "arm_l" or _last_hit_zone == "leg_l":
		chosen = "Hit_Left"
	elif _last_hit_zone == "arm_r" or _last_hit_zone == "leg_r":
		chosen = "Hit_Right"
	else:
		var opts := ["Hit", "Hit_Left", "Hit_Right"]
		chosen = opts[randi() % opts.size()]
	if anim_player and anim_player.has_animation(chosen):
		return chosen
	return "Hit"

func _pick_walk_anim() -> String:
	if current_type == "Runner":
		if anim_player and anim_player.has_animation("Run_Berserk") and _walk_variant == "Walk_Stagger":
			return "Run_Berserk"
		return "Run"
	if _is_injured or dismembered_limbs.get("leg_l", false) or dismembered_limbs.get("leg_r", false):
		if anim_player and anim_player.has_animation("Walk_Limp"):
			return "Walk_Limp"
	if anim_player and anim_player.has_animation(_walk_variant):
		return _walk_variant
	return "Walk"

func set_buried(val: bool) -> void:
	is_buried = val
	if _model_instance and is_instance_valid(_model_instance):
		_model_instance.position.y = -0.92 if val else 0.0
	if val:
		if not _sand_mound or not is_instance_valid(_sand_mound):
			_create_sand_mound()
		for l in eye_lights:
			if is_instance_valid(l):
				l.light_energy = 0.12
		if anim_player and anim_player.has_animation("Buried_Idle"):
			_play_anim("Buried_Idle", 0.12, 0.85)
	else:
		if _sand_mound and is_instance_valid(_sand_mound):
			_sand_mound.queue_free()
			_sand_mound = null

static func _get_or_build_sand_mound_mesh() -> ArrayMesh:
	if _sand_mound_mesh != null:
		return _sand_mound_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	const SEGS := 24
	const RINGS := 6
	# Предварительно вычисляем сетку вершин: центр (0) + RINGS колец по SEGS вершин
	var ring_verts: Array = []
	var center_pos := Vector3(0.0, 0.20, 0.0)
	for ri in range(1, RINGS + 1):
		var t_r: float = float(ri) / float(RINGS)
		var ring: Array[Vector3] = []
		for si in range(SEGS):
			var ang: float = (float(si) / float(SEGS)) * TAU
			var organic_r: float = 1.48 * t_r * (1.0 + 0.14 * sin(ang * 3.0 + 0.7) + 0.09 * cos(ang * 5.0 - 1.1))
			var px: float = cos(ang) * organic_r
			var pz: float = sin(ang) * organic_r
			# Купол с кратером в центре, буграми и плавным уходом под грунт (-0.18м) на внешнем краю
			var ridge: float = 0.032 * sin(ang * 4.0 + t_r * 5.0) + 0.020 * cos(px * 4.5 - pz * 3.8)
			var h: float
			if t_r <= 0.35:
				h = lerpf(0.20, 0.34, t_r / 0.35) + ridge
			elif t_r <= 0.75:
				var k: float = (t_r - 0.35) / 0.40
				h = lerpf(0.34, 0.08, k * k) + ridge
			else:
				var k2: float = (t_r - 0.75) / 0.25
				h = lerpf(0.08, -0.18, k2) + ridge * 0.4
			ring.append(Vector3(px, h, pz))
		ring_verts.append(ring)

	var _add_tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		st.set_uv(Vector2(a.x * 0.5 + 0.5, a.z * 0.5 + 0.5))
		st.add_vertex(a)
		st.set_uv(Vector2(b.x * 0.5 + 0.5, b.z * 0.5 + 0.5))
		st.add_vertex(b)
		st.set_uv(Vector2(c.x * 0.5 + 0.5, c.z * 0.5 + 0.5))
		st.add_vertex(c)

	# Внутренний веер от центра к первому кольцу
	var r0: Array = ring_verts[0]
	for si in range(SEGS):
		var next_si: int = (si + 1) % SEGS
		_add_tri.call(center_pos, r0[next_si], r0[si])

	# Соединяем кольца квадрами
	for ri in range(RINGS - 1):
		var cur_r: Array = ring_verts[ri]
		var nxt_r: Array = ring_verts[ri + 1]
		for si in range(SEGS):
			var next_si: int = (si + 1) % SEGS
			_add_tri.call(cur_r[si], cur_r[next_si], nxt_r[next_si])
			_add_tri.call(cur_r[si], nxt_r[next_si], nxt_r[si])

	# 6 мелких угловатых комков песка вокруг края в том же меше
	for ci in range(6):
		var c_ang: float = float(ci) * (TAU / 6.0) + 0.35
		var c_dist: float = 0.85 + 0.25 * sin(float(ci) * 2.1)
		var c_pos := Vector3(cos(c_ang) * c_dist, 0.04, sin(c_ang) * c_dist)
		var cr: float = 0.14 + 0.04 * cos(float(ci) * 1.7)
		var ch: float = 0.10 + 0.03 * sin(float(ci) * 3.1)
		var top_v := c_pos + Vector3(0.0, ch, 0.0)
		var base_pts: Array[Vector3] = []
		for k in range(5):
			var ka: float = float(k) * (TAU / 5.0) + c_ang
			var kr: float = cr * (0.85 + 0.25 * sin(ka * 2.0))
			base_pts.append(c_pos + Vector3(cos(ka) * kr, -0.05, sin(ka) * kr))
		for k in range(5):
			var nk: int = (k + 1) % 5
			_add_tri.call(top_v, base_pts[nk], base_pts[k])

	st.generate_normals()
	_sand_mound_mesh = st.commit()
	return _sand_mound_mesh

func _get_desert_sand_material() -> Material:
	if DesertGenerator.instance and is_instance_valid(DesertGenerator.instance) and DesertGenerator.instance.sand_material:
		return DesertGenerator.instance.sand_material
	if is_inside_tree():
		var ws := get_tree().get_first_node_in_group("world_setup")
		if ws and ws.has_method("get_sand_material"):
			var mat := ws.get_sand_material() as Material
			if mat:
				return mat
	if _sand_mound_fallback_mat == null:
		_sand_mound_fallback_mat = StandardMaterial3D.new()
		_sand_mound_fallback_mat.albedo_color = Color(0.68, 0.57, 0.42)
		_sand_mound_fallback_mat.roughness = 0.90
	return _sand_mound_fallback_mat

func _create_sand_mound() -> void:
	_sand_mound = MeshInstance3D.new()
	_sand_mound.name = "BuriedSandMound"
	_sand_mound.mesh = _get_or_build_sand_mound_mesh()
	_sand_mound.material_override = _get_desert_sand_material()
	_sand_mound.position = Vector3(0.0, 0.0, 0.0)
	_sand_mound.rotation.y = randf() * TAU
	if is_inside_tree():
		var gn: Vector3 = DesertGenerator.get_normal(global_position.x, global_position.z)
		if gn.y > 0.4:
			var up_rot := Quaternion(Vector3.UP, gn.normalized())
			_sand_mound.quaternion = up_rot * Quaternion(Vector3.UP, _sand_mound.rotation.y)
	add_child(_sand_mound)

func play_emerge_from_sand() -> void:
	is_buried = false
	is_dormant = false
	if _emerge_tween and is_instance_valid(_emerge_tween):
		_emerge_tween.kill()
	if _model_instance and is_instance_valid(_model_instance):
		_emerge_tween = create_tween()
		_emerge_tween.tween_property(_model_instance, "position:y", 0.0, 0.82).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _sand_mound and is_instance_valid(_sand_mound):
		var mound_ref := _sand_mound
		_sand_mound = null
		var mt := create_tween().set_parallel(true)
		mt.tween_property(mound_ref, "position:y", -0.35, 0.85)
		mt.tween_property(mound_ref, "scale", Vector3(1.18, 0.35, 1.18), 0.85)
		mt.chain().tween_callback(mound_ref.queue_free)
	for l in eye_lights:
		if is_instance_valid(l):
			l.light_energy = 0.32
	var emerge_clip := "Emerge_From_Sand" if (anim_player and anim_player.has_animation("Emerge_From_Sand")) else "WakeUp_Stand"
	if anim_player and anim_player.has_animation(emerge_clip):
		_active_locked_anim = emerge_clip
		_play_anim(emerge_clip, 0.08, 1.05)
		if anim_player.current_animation == emerge_clip:
			anim_player.seek(0.0, true)

func set_ai_alert_visual(mode: String) -> void:
	if _last_ai_visual_mode == mode or eye_lights.is_empty():
		return
	_last_ai_visual_mode = mode
	var col: Color = Color(1.0, 0.20, 0.12)
	var eng: float = 0.40
	match mode:
		"dormant", "patrol":
			col = Color(0.95, 0.72, 0.20)
			eng = 0.35
		"investigate":
			col = Color(1.0, 0.78, 0.18)
			eng = 0.85
		"combat":
			col = Color(1.0, 0.18, 0.10)
			eng = 1.15
		"frenzy", "charge":
			col = Color(1.0, 0.32, 0.05)
			eng = 2.0
		"aiming":
			col = Color(0.25, 0.95, 1.0)
			eng = 1.6
	for l in eye_lights:
		if l and is_instance_valid(l):
			l.light_color = col
			l.light_energy = eng

func set_dormant(val: bool) -> void:
	is_dormant = val
	for l in eye_lights:
		if is_instance_valid(l):
			l.light_energy = 0.03 if val else 0.32
	if val and anim_player:
		if is_buried and anim_player.has_animation("Buried_Idle"):
			_play_anim("Buried_Idle", 0.12, 0.85)
		elif anim_player.has_animation("Dormant_Slump"):
			_play_anim("Dormant_Slump", 0.12, 0.5)
		elif anim_player.has_animation("Idle"):
			_play_anim("Idle", 0.1, 0.06)

func play_wake_up() -> void:
	if is_buried:
		play_emerge_from_sand()
		return
	set_dormant(false)
	var wake_clip := "WakeUp_Stand" if (anim_player and anim_player.has_animation("WakeUp_Stand")) else "Roar"
	if anim_player and anim_player.has_animation(wake_clip):
		_active_locked_anim = wake_clip
		_play_anim(wake_clip, 0.12, 1.25)
		if anim_player.current_animation == wake_clip:
			anim_player.seek(0.0, true)

## Масштаб длины шага с учётом мирового масштаба модели (включая масштаб Enemy).
func _get_stride_scale() -> float:
	var s := global_transform.basis.get_scale()
	return maxf(0.1, (absf(s.x) + absf(s.z)) * 0.5)

func _disable_head_hitbox() -> void:
	if head_hitbox and is_instance_valid(head_hitbox):
		head_hitbox.monitoring = false
		head_hitbox.monitorable = false
	if _head_col_shape and is_instance_valid(_head_col_shape):
		_head_col_shape.disabled = true

func _cache_dismember_data(cfg: Dictionary) -> void:
	for bname in ["Head", "Neck", "Chest", "Hips", "Clavicle.L", "UpperArm.L", "Forearm.L", "Clavicle.R", "UpperArm.R", "Forearm.R", "Thigh.L", "Shin.L", "Thigh.R", "Shin.R"]:
		_bone_indices[bname] = skeleton.find_bone(bname)

	var org: Dictionary = cfg.get("organic_limbs", {})
	_limb_is_cyber = {
		"head": true,
		"arm_l": not bool(org.get("arm_l", true)),
		"arm_r": not bool(org.get("arm_r", true)),
		"leg_l": not bool(org.get("leg_l", true)),
		"leg_r": not bool(org.get("leg_r", true)),
	}
	_limb_meshes = {
		"head": [] as Array[MeshInstance3D],
		"arm_l": [] as Array[MeshInstance3D],
		"arm_r": [] as Array[MeshInstance3D],
		"leg_l": [] as Array[MeshInstance3D],
		"leg_r": [] as Array[MeshInstance3D],
	}
	for c in _model_instance.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var n := mi.name
		if n.begins_with("Slot_Head_") or n.begins_with("Slot_Jaw_"):
			(_limb_meshes["head"] as Array[MeshInstance3D]).append(mi)
		elif n == "Body_Arm_L" or n.begins_with("Slot_ArmL_") or n == "Slot_Pauldron_L":
			(_limb_meshes["arm_l"] as Array[MeshInstance3D]).append(mi)
		elif n == "Body_Arm_R" or n.begins_with("Slot_ArmR_") or n == "Slot_Pauldron_R":
			(_limb_meshes["arm_r"] as Array[MeshInstance3D]).append(mi)
		elif n == "Body_Leg_L" or n.begins_with("Slot_LegL_") or n == "Slot_Boot_L":
			(_limb_meshes["leg_l"] as Array[MeshInstance3D]).append(mi)
		elif n == "Body_Leg_R" or n.begins_with("Slot_LegR_") or n == "Slot_Boot_R":
			(_limb_meshes["leg_r"] as Array[MeshInstance3D]).append(mi)


func get_hit_zone(hit_pos: Vector3) -> String:
	if hit_pos == Vector3.ZERO or not skeleton or not skeleton.is_inside_tree():
		return "torso"
	var zones := [
		["head", "Head", 0.25],
		["arm_l", "UpperArm.L", 0.28],
		["arm_l", "Forearm.L", 0.28],
		["arm_r", "UpperArm.R", 0.28],
		["arm_r", "Forearm.R", 0.28],
		["leg_l", "Thigh.L", 0.30],
		["leg_l", "Shin.L", 0.30],
		["leg_r", "Thigh.R", 0.30],
		["leg_r", "Shin.R", 0.30],
	]
	var best_zone := "torso"
	var best_dist := INF
	for z in zones:
		var bi: int = _bone_indices.get(z[1], -1)
		if bi == -1:
			continue
		var wpos: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bi).origin
		var d: float = hit_pos.distance_to(wpos)
		if d <= float(z[2]) and d < best_dist:
			best_dist = d
			best_zone = z[0]
	return best_zone


func _hide_zone_meshes(zone: String) -> void:
	var list: Array = _limb_meshes.get(zone, [])
	for mi in list:
		if is_instance_valid(mi):
			(mi as MeshInstance3D).visible = false


func _attach_bloody_stump(parent_bone: String, is_cyber: bool) -> void:
	var att := _get_or_create_bone_att(parent_bone)
	if not att:
		return
	var stump := Node3D.new()
	stump.name = "BloodyStump_" + parent_bone

	var flesh_cap := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.068
	sm.height = 0.09
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.36, 0.015, 0.02)
	f_mat.roughness = 0.14
	flesh_cap.mesh = sm
	flesh_cap.material_override = f_mat
	stump.add_child(flesh_cap)

	var core_stub := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.024
	cm.bottom_radius = 0.030
	cm.height = 0.08
	var c_mat := StandardMaterial3D.new()
	if is_cyber:
		c_mat.albedo_color = Color(0.28, 0.30, 0.34)
		c_mat.metallic = 0.85
		c_mat.roughness = 0.38
		c_mat.emission_enabled = true
		c_mat.emission = glow_color
		c_mat.emission_energy_multiplier = 2.2
	else:
		c_mat.albedo_color = Color(0.72, 0.64, 0.54)
		c_mat.roughness = 0.72
	core_stub.mesh = cm
	core_stub.material_override = c_mat
	core_stub.position = Vector3(0.0, 0.035, 0.0)
	stump.add_child(core_stub)

	# Артериальный фонтан крови / искр (GPUParticles3D one_shot)
	var spurt := GPUParticles3D.new()
	spurt.name = "StumpSpurt"
	spurt.amount = 22
	spurt.lifetime = 0.65
	spurt.one_shot = true
	spurt.explosiveness = 0.35
	spurt.local_coords = false
	spurt.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 38.0
	pmat.initial_velocity_min = 2.8
	pmat.initial_velocity_max = 6.0
	pmat.gravity = Vector3(0.0, -13.0, 0.0)
	spurt.process_material = pmat
	var drop := SphereMesh.new()
	drop.radius = 0.022
	drop.height = 0.044
	var dmat := StandardMaterial3D.new()
	if is_cyber:
		dmat.albedo_color = Color(1.0, 0.75, 0.2)
		dmat.emission_enabled = true
		dmat.emission = Color(1.0, 0.65, 0.15)
		dmat.emission_energy_multiplier = 4.0
	else:
		dmat.albedo_color = Color(0.45, 0.01, 0.015)
		dmat.roughness = 0.15
	drop.material = dmat
	spurt.draw_pass_1 = drop
	stump.add_child(spurt)
	att.add_child(stump)
	spurt.emitting = true


func sever_limb(zone: String, hit_dir: Vector3, parent_world: Node) -> bool:
	if zone == "torso" or dismembered_limbs.get(zone, false):
		return false
	dismembered_limbs[zone] = true
	var is_cyber: bool = bool(_limb_is_cyber.get(zone, false))

	var origin := global_position + Vector3(0.0, 1.1, 0.0)
	var bone_for_origin := "Chest"
	var stump_parent := "Chest"
	var collapse_bone := ""

	match zone:
		"head":
			decapitate()
			bone_for_origin = "Head"
			stump_parent = "Neck"
		"arm_l":
			bone_for_origin = "UpperArm.L"
			stump_parent = "Clavicle.L"
			collapse_bone = "UpperArm.L"
		"arm_r":
			bone_for_origin = "UpperArm.R"
			stump_parent = "Clavicle.R"
			collapse_bone = "UpperArm.R"
		"leg_l":
			bone_for_origin = "Thigh.L"
			stump_parent = "Hips"
			collapse_bone = "Thigh.L"
		"leg_r":
			bone_for_origin = "Thigh.R"
			stump_parent = "Hips"
			collapse_bone = "Thigh.R"

	if skeleton and skeleton.is_inside_tree():
		var bi: int = _bone_indices.get(bone_for_origin, -1)
		if bi != -1:
			origin = skeleton.global_transform * skeleton.get_bone_global_pose(bi).origin
		if collapse_bone != "":
			var cbi: int = _bone_indices.get(collapse_bone, -1)
			if cbi != -1:
				skeleton.set_bone_pose_scale(cbi, Vector3(0.001, 0.001, 0.001))

	_hide_zone_meshes(zone)
	_attach_bloody_stump(stump_parent, is_cyber)
	if parent_world and is_instance_valid(parent_world):
		GoreGibClass.spawn_severed_limb(parent_world, origin, hit_dir, zone, is_cyber, glow_color)
	return true


func start_ragdoll(hit_zone: String, hit_dir: Vector3, hit_damage: int, body_scale: float = 1.0, weapon_name: String = "") -> void:
	if _ragdoll_active or not skeleton or not _model_instance:
		return
	_disable_head_hitbox()
	for light in eye_lights:
		if is_instance_valid(light):
			light.light_energy = 0.0
	for light in core_lights:
		if is_instance_valid(light):
			light.light_energy = 0.0
	_ragdoll_ctrl = ZombieRagdollClass.activate(
		_model_instance,
		skeleton,
		anim_player,
		dismembered_limbs,
		hit_zone,
		hit_dir,
		hit_damage,
		body_scale,
		weapon_name
	)
	if _ragdoll_ctrl != null:
		_ragdoll_active = true
		has_died = true
		is_dead = true


func decapitate() -> void:
	is_decapitated = true
	dismembered_limbs["head"] = true
	_hide_zone_meshes("head")
	_disable_head_hitbox()
	for l in eye_lights:
		if is_instance_valid(l):
			l.light_energy = 0.0
	if skeleton and _head_bone_idx != -1:
		skeleton.set_bone_pose_scale(_head_bone_idx, Vector3(0.001, 0.001, 0.001))

func update_animation(_delta: float, moving: bool, move_speed: float, attacking: bool, hurt: bool, dead: bool, attack_windup: bool = false, dormant: bool = false) -> void:
	if _ragdoll_active:
		return
	if not anim_player:
		return
	if skeleton:
		if is_decapitated and _head_bone_idx != -1:
			skeleton.set_bone_pose_scale(_head_bone_idx, Vector3(0.001, 0.001, 0.001))
		for pair in [["arm_l", "UpperArm.L"], ["arm_r", "UpperArm.R"], ["leg_l", "Thigh.L"], ["leg_r", "Thigh.R"]]:
			var z: String = pair[0]
			var bn: String = pair[1]
			if dismembered_limbs.get(z, false):
				var cbi: int = _bone_indices.get(bn, -1)
				if cbi != -1:
					skeleton.set_bone_pose_scale(cbi, Vector3(0.001, 0.001, 0.001))

	# Новый замах (фронт нарастания) запускает клип Attack один раз. Флаг
	# сохраняется, пока замах не будет реально проигран.
	if attack_windup and not _attack_windup:
		_attack_pending = true
	_attack_windup = attack_windup

	is_moving = moving
	is_attacking = attacking
	is_hurt = hurt
	is_dead = dead

	# 1. Смерть: фиксирует труп без дерганий и гасит сенсоры
	if is_dead:
		_disable_head_hitbox()
		_active_locked_anim = ""
		var death_anim = "Death"
		if not has_died:
			has_died = true
			death_timer = 0.0
			for light in eye_lights:
				if is_instance_valid(light):
					light.light_energy = 0.0
			for light in core_lights:
				if is_instance_valid(light):
					light.light_energy = 0.0
			_play_anim(death_anim, 0.1)
			return

		death_timer += _delta
		var d_len: float = anim_player.get_animation(death_anim).length if anim_player.has_animation(death_anim) else 1.75
		if death_timer >= (d_len - 0.05) or not anim_player.is_playing() or anim_player.current_animation != death_anim:
			anim_player.pause()
			if anim_player.has_animation(death_anim):
				anim_player.seek(anim_player.get_animation(death_anim).length, true)
		return

	if has_died:
		return

	# 1.2. Спящий (разряженный или полузакопанный) киборг
	if dormant or is_buried:
		_active_locked_anim = ""
		_dormant_flicker_t += _delta
		var pulse_e: float = 0.09 if fmod(_dormant_flicker_t, 3.5) < 0.12 else 0.02
		if not _eye_short_circuit:
			for l in eye_lights:
				if is_instance_valid(l):
					l.light_energy = (0.12 if is_buried else pulse_e)
		if is_buried and anim_player.has_animation("Buried_Idle"):
			_play_anim("Buried_Idle", 0.15, 0.85)
		elif anim_player.has_animation("Dormant_Slump"):
			_play_anim("Dormant_Slump", 0.15, 0.5)
		else:
			_play_anim("Idle", 0.15, 0.06)
		return

	# Пульсация ядра у Подрывника (Exploder) перед взрывом
	if current_type == "Exploder" and is_attacking:
		overload_pulse_timer += _delta * 14.0
		var pulse: float = 2.0 + 3.0 * sin(overload_pulse_timer)
		for l in core_lights + eye_lights:
			if is_instance_valid(l):
				l.light_energy = maxf(0.5, pulse)

	# 1.5. Одноразовый клип (Hit/Attack/Roar) ОБЯЗАН доиграть до конца!
	# Никакие внешние смены состояний (бег/стойка) не могут прерывать его посередине.
	if _active_locked_anim != "":
		if anim_player.is_playing() and anim_player.current_animation == _active_locked_anim:
			if _active_locked_anim == "Hit":
				_hit_pending = false
			return
		else:
			# Анимация завершилась естественным образом
			_active_locked_anim = ""

	# 2. Получение урона (Hit): запускается только если не заблокирован текущим клипом
	if is_hurt and _hit_pending and _active_locked_anim == "":
		_hit_pending = false
		var h_anim := _pick_hit_anim()
		_active_locked_anim = h_anim
		_play_anim(h_anim, 0.08, HIT_ANIM_SPEED)
		if anim_player.current_animation == h_anim:
			anim_player.seek(0.0, true)
		return
	_hit_pending = false

	# 3. Атака (Attack / Roar)
	if is_attacking or _attack_pending:
		var atk_anim: String = _pick_attack_anim()
		var atk_speed: float = 1.1
		if current_type == "Runner":
			atk_speed = 1.65
		elif current_type == "Brute" or current_type == "Juggernaut":
			atk_speed = 1.25
		elif current_type != "Screamer":
			atk_speed = 1.45

		_attack_pending = false
		_active_locked_anim = atk_anim
		_play_anim(atk_anim, 0.1, atk_speed)
		if anim_player.current_animation == atk_anim:
			anim_player.seek(0.0, true)
		return

	# 4. Движение: плавно и без дерганий
	if is_moving:
		var clip_name: String = _pick_walk_anim()
		var natural_speed: float = RUN_NATURAL_SPEED if (clip_name == "Run" or clip_name == "Run_Berserk") else WALK_NATURAL_SPEED
		var effective_natural_speed: float = natural_speed * _get_stride_scale()
		var playback_speed: float = clampf(
			move_speed / maxf(effective_natural_speed, 0.1), 0.35, 2.0
		)
		_play_anim(clip_name, 0.20, playback_speed)
		return

	# 5. Покой (Idle / Idle_Twitch / Idle_Scan / Idle_RifleAim)
	if current_type == "Rifleman" or current_type == "Lasergunner":
		_current_idle_anim = "Idle_RifleAim"
	else:
		_idle_switch_timer -= _delta
		if _idle_switch_timer <= 0.0:
			_idle_switch_timer = randf_range(3.5, 6.5)
			var idle_opts := ["Idle", "Idle_Twitch", "Idle_Scan"]
			var next_idle: String = idle_opts[randi() % idle_opts.size()]
			if anim_player.has_animation(next_idle):
				_current_idle_anim = next_idle
	if anim_player.current_animation != _current_idle_anim or not anim_player.is_playing():
		_play_anim(_current_idle_anim, 0.28)

func _on_anim_finished(anim_name: StringName) -> void:
	if anim_name == "Death":
		if anim_player:
			anim_player.pause()
			if anim_player.has_animation(anim_name):
				anim_player.seek(anim_player.get_animation(anim_name).length, true)
		return

	if anim_name == _active_locked_anim:
		_active_locked_anim = ""
		if _attack_pending:
			_attack_pending = false
			var atk_anim: String = _pick_attack_anim()
			var atk_speed: float = 1.1
			if current_type == "Runner":
				atk_speed = 1.65
			elif current_type == "Brute" or current_type == "Juggernaut":
				atk_speed = 1.25
			elif current_type != "Screamer":
				atk_speed = 1.45
			_active_locked_anim = atk_anim
			_play_anim(atk_anim, 0.1, atk_speed)
			if anim_player.current_animation == atk_anim:
				anim_player.seek(0.0, true)
			return

		if is_moving:
			_play_anim(_pick_walk_anim(), 0.2, 1.0)
		else:
			_play_anim(_current_idle_anim, 0.25, 1.0)
