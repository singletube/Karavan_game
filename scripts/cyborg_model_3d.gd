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

func setup_type(type_name: String) -> void:
	current_type = type_name
	_clear_model()

	# Получаем конфигурацию под конкретный игровой тип (с вариацией для ходоков)
	var seed_val: int = randi() if current_type == "Walker" else 0
	var cfg: Dictionary = ZombieCyborgCustomizer.get_config_for_type(current_type, seed_val)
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
	else:
		_head_bone_idx = -1

	# Настройка масштаба под анатомию и боевую роль
	_apply_type_customization()

	# Динамические источники света на глазах и реакторе
	if skeleton:
		_setup_lights(cfg)

	# Запуск анимации покоя
	if anim_player and anim_player.has_animation("Idle"):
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

func _configure_animation_loops() -> void:
	if not anim_player:
		return
	var looping_anims = ["Idle", "Walk", "Run"]
	for a_name in looping_anims:
		if anim_player.has_animation(a_name):
			anim_player.get_animation(a_name).loop_mode = Animation.LOOP_LINEAR

	var single_anims = ["Attack", "Death", "Hit", "Roar"]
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
	# 1. Свет оптического глаза / визора на голове (кость "Head")
	var head_att := _get_or_create_bone_att("Head")
	if head_att:
		var eye_light := OmniLight3D.new()
		eye_light.name = "CyberEyeLight"
		eye_light.light_color = glow_color
		eye_light.light_energy = 2.4
		eye_light.omni_range = 4.2
		eye_light.omni_attenuation = 1.2
		eye_light.shadow_enabled = false
		# Позиция оптического глаза относительно кости Head (Z вперед, Y вверх)
		eye_light.position = Vector3(0.035, 0.08, -0.09)
		head_att.add_child(eye_light)
		eye_lights.append(eye_light)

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

	# 2. Свет грудного реакторного ядра (кость "Chest")
	var active_slots: Array = cfg.get("slots", [])
	if active_slots.has("Slot_Torso_ChestCore_R") or active_slots.has("Slot_Torso_HeavyArmor"):
		var chest_att := _get_or_create_bone_att("Chest")
		if chest_att:
			var core_light := OmniLight3D.new()
			core_light.name = "CyberCoreLight"
			core_light.light_color = glow_color
			core_light.light_energy = 2.0
			core_light.omni_range = 3.5
			core_light.omni_attenuation = 1.3
			core_light.shadow_enabled = false
			core_light.position = Vector3(-0.065, 0.02, -0.095)
			chest_att.add_child(core_light)
			core_lights.append(core_light)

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
func play_hit_reaction() -> void:
	_hit_pending = true

func set_dormant(val: bool) -> void:
	is_dormant = val
	for l in eye_lights:
		if is_instance_valid(l):
			l.light_energy = 0.06 if val else 2.4
	for l in core_lights:
		if is_instance_valid(l):
			l.light_energy = 0.06 if val else 2.0
	if val and anim_player and anim_player.has_animation("Idle"):
		_play_anim("Idle", 0.1, 0.06)

func play_wake_up() -> void:
	set_dormant(false)
	if anim_player and anim_player.has_animation("Roar"):
		_active_locked_anim = "Roar"
		_play_anim("Roar", 0.12, 1.35)
		if anim_player.current_animation == "Roar":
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

func decapitate() -> void:
	is_decapitated = true
	_disable_head_hitbox()
	for l in eye_lights:
		if is_instance_valid(l):
			l.light_energy = 0.0
	if skeleton and _head_bone_idx != -1:
		skeleton.set_bone_pose_scale(_head_bone_idx, Vector3(0.01, 0.01, 0.01))

func update_animation(_delta: float, moving: bool, move_speed: float, attacking: bool, hurt: bool, dead: bool, attack_windup: bool = false, dormant: bool = false) -> void:
	if not anim_player:
		return
	if is_decapitated and skeleton and _head_bone_idx != -1:
		skeleton.set_bone_pose_scale(_head_bone_idx, Vector3(0.01, 0.01, 0.01))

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

	# 1.2. Спящий (разряженный) киборг: почти застывшая поза и тусклое тление сенсоров
	if dormant:
		_active_locked_anim = ""
		_dormant_flicker_t += _delta
		var pulse_e: float = 0.28 if fmod(_dormant_flicker_t, 3.5) < 0.12 else 0.04
		for l in eye_lights:
			if is_instance_valid(l):
				l.light_energy = pulse_e
		for l in core_lights:
			if is_instance_valid(l):
				l.light_energy = 0.05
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
		_active_locked_anim = "Hit"
		_play_anim("Hit", 0.08, HIT_ANIM_SPEED)
		if anim_player.current_animation == "Hit":
			anim_player.seek(0.0, true)
		return
	_hit_pending = false

	# 3. Атака (Attack / Roar)
	if is_attacking or _attack_pending:
		var atk_anim: String = "Roar" if current_type == "Screamer" else "Attack"
		var atk_speed: float = 1.1
		if current_type == "Runner":
			atk_speed = 1.8
		elif current_type == "Brute":
			atk_speed = 1.35
		elif current_type != "Screamer":
			atk_speed = 1.6

		_attack_pending = false
		_active_locked_anim = atk_anim
		_play_anim(atk_anim, 0.1, atk_speed)
		if anim_player.current_animation == atk_anim:
			anim_player.seek(0.0, true)
		return

	# 4. Движение: плавно и без дерганий
	if is_moving:
		var clip_name: String = "Walk"
		var natural_speed: float = WALK_NATURAL_SPEED
		if current_type == "Runner":
			clip_name = "Run"
			natural_speed = RUN_NATURAL_SPEED

		var effective_natural_speed: float = natural_speed * _get_stride_scale()
		var playback_speed: float = clampf(
			move_speed / maxf(effective_natural_speed, 0.1), 0.35, 2.0
		)
		_play_anim(clip_name, 0.20, playback_speed)
		return

	# 5. Покой (Idle)
	if anim_player.current_animation != "Idle" or not anim_player.is_playing():
		_play_anim("Idle", 0.25)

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
			var atk_anim: String = "Roar" if current_type == "Screamer" else "Attack"
			var atk_speed: float = 1.1
			if current_type == "Runner":
				atk_speed = 1.8
			elif current_type == "Brute":
				atk_speed = 1.35
			elif current_type != "Screamer":
				atk_speed = 1.6
			_active_locked_anim = atk_anim
			_play_anim(atk_anim, 0.1, atk_speed)
			if anim_player.current_animation == atk_anim:
				anim_player.seek(0.0, true)
			return

		if is_moving:
			var clip: String = "Run" if current_type == "Runner" else "Walk"
			_play_anim(clip, 0.2, 1.0)
		else:
			_play_anim("Idle", 0.25, 1.0)
