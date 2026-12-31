extends PlayerCharacter

# Адаптер связывает готовый пакет FPS-оружия с игровыми правилами «Каравана».
# Движение, модели, стрельба, боеприпасы и перезарядка берутся из пакета;
# здесь остаются здоровье, респавн и минимальная синхронизация мультиплеера.

signal health_changed(value: int)
signal ammo_changed(current: int, total: int)
signal weapon_changed(w_name: String, tex: Texture2D, cur_ammo: int, tot_ammo: int)
signal player_died
signal flashlight_toggled(is_on: bool)
signal resources_changed(new_dinars: int, new_parts: int)

const LEGACY_FLASH_TEXTURE: Texture2D = preload("res://assets/textures/muzzle_flash.png")
const FragGrenadeClass = preload("res://scripts/frag_grenade.gd")

var health: int = 100
var is_dead: bool = false
var dinars: int = 25
var scrap_parts: int = 2
var grenades: int = 1
var datapads_collected: int = 0
var collected_datapad_titles: Array[String] = []
var enemies_killed_count: int = 0
var headshots_count: int = 0
var juggernauts_killed_count: int = 0
var total_dinars_earned: int = 0
var run_start_time_msec: int = 0
var _grenade_cooldown: float = 0.0
const GRENADE_COOLDOWN_TIME: float = 0.85
var target_pos: Vector3 = Vector3.ZERO
var target_rot_y: float = 0.0
var _last_weapon_id: int = -1
var _last_magazine: int = -1
var _last_reserve: int = -1
var _legacy_muzzle_flash: Node3D

var flashlight: SpotLight3D
var flashlight_halo: SpotLight3D
var flashlight_audio: AudioStreamPlayer
var flashlight_enabled: bool = false

var third_person_model: PlayerModel3D = null
var target_is_crouching: bool = false
var is_third_person: bool = false

var _kick_cooldown: float = 0.0
const KICK_COOLDOWN_TIME: float = 0.55
var _snd_kick_whoosh: AudioStream = null
var _snd_kick_hit: AudioStream = null
var _kick_audio_player: AudioStreamPlayer = null
var _kick_hit_audio_player: AudioStreamPlayer = null

var current_interactable: Node = null
var interact_hold_time: float = 0.0
var _e_was_pressed: bool = false
var _pickup_cooldown: float = 0.0

var _repair_active: bool = false
var _repair_kind: String = ""
var _repair_elapsed: float = 0.0
var _repair_duration: float = 3.0
var _repair_tick_timer: float = 0.0
var _repair_caravan_ref: WeakRef = null

var footstep_dist: float = 0.0
var footstep_left: bool = false

func _enter_tree() -> void:
	add_to_group("player")
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int())

func _ready() -> void:
	run_start_time_msec = Time.get_ticks_msec()
	super()
	_add_crouch_key()
	_build_legacy_muzzle_flash()
	_build_flashlight()
	_build_third_person_model()
	_build_kick_audio()
	if cam_holder:
		cam_holder.position.y = 0.56
	var wm: Node3D = get_node_or_null("WeaponManager") as Node3D
	if wm:
		wm.position.y = 0.56

	var caravan: Node = get_tree().current_scene.get_node_or_null("Caravan")
	if not caravan:
		caravan = get_tree().get_first_node_in_group("caravan")
	if caravan and caravan.has_method("get_cargo_spawn_position"):
		global_position = caravan.get_cargo_spawn_position()

	target_pos = global_position
	target_rot_y = rotation.y
	await get_tree().process_frame

	if is_local():
		cam.current = true
		_build_desert_dust_motes()
		cam.near = 0.03
		var listener := AudioListener3D.new()
		listener.name = "PlayerAudioListener"
		cam.add_child(listener)
		listener.make_current()
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		get_node_or_null("HUD").show()
		health_changed.emit(health)
		resources_changed.emit(dinars, scrap_parts)
		_publish_weapon_status(true)
	else:
		cam.current = false
		get_node_or_null("StateMachine").set_physics_process(false)
		get_node_or_null("CameraHolder").set_process(false)
		get_node_or_null("CameraHolder").set_process_unhandled_input(false)
		get_node_or_null("WeaponManager").hide()
		get_node_or_null("HUD").hide()
		var sub_vp := get_node_or_null("SubViewportContainer")
		if sub_vp and sub_vp is Control:
			(sub_vp as Control).hide()
		var input_comp := get_node_or_null("InputManagementComponent")
		if input_comp:
			input_comp.set_process(false)
			input_comp.set_process_unhandled_input(false)
		var link_comp := get_node_or_null("LinkComponent")
		if link_comp:
			link_comp.set_process(false)

func _build_third_person_model() -> void:
	third_person_model = PlayerModel3D.new()
	third_person_model.name = "ThirdPersonModel"
	third_person_model.position = Vector3(0.0, -1.0, 0.0)
	add_child(third_person_model)

	var default_model: Node = get_node_or_null("Model")
	if default_model and default_model is VisualInstance3D:
		(default_model as VisualInstance3D).visible = false

	if is_local():
		# Локальный игрок видит свое тело (торс/ноги) и отдельные FP-руки на оружии
		third_person_model.set_first_person_mode(true)
		third_person_model.visible = true
	else:
		# Удаленный напарник отображается полной 3D моделью с текстурами, головой, шляпой и оружием
		third_person_model.set_first_person_mode(false)
		third_person_model.visible = true

func is_local() -> bool:
	return multiplayer.multiplayer_peer == null or is_multiplayer_authority()

func _physics_process(delta: float) -> void:
	if not is_local():
		var prev_pos := global_position
		global_position = global_position.lerp(target_pos, minf(delta * 18.0, 1.0))
		rotation.y = lerp_angle(rotation.y, target_rot_y, minf(delta * 18.0, 1.0))
		var move_dist: float = (global_position - prev_pos).length()
		var spd: float = move_dist / maxf(delta, 0.001)
		if third_person_model:
			third_person_model.update_animation(delta, spd > 0.15, spd, target_is_crouching)
		return

	if is_dead:
		return

	super(delta)
	_process_player_footsteps(delta)

	if _kick_cooldown > 0.0:
		_kick_cooldown -= delta
	if _grenade_cooldown > 0.0:
		_grenade_cooldown -= delta

	var is_crouching: bool = (state_machine != null and (state_machine as StateMachine).curr_state_name == "Crouch")

	if third_person_model:
		var fwd := -cam.global_transform.basis.z if cam else -global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() > 0.001:
			fwd = fwd.normalized()
			var look_yaw: float = atan2(-fwd.x, -fwd.z)
			third_person_model.global_rotation.y = lerp_angle(third_person_model.global_rotation.y, look_yaw, minf(delta * 24.0, 1.0))

		var h_vel := Vector2(velocity.x, velocity.z)
		var spd := h_vel.length()
		third_person_model.update_animation(delta, spd > 0.15, spd, is_crouching)
		if cam and not is_third_person and third_person_model.has_method("set_fp_look_pitch"):
			third_person_model.set_fp_look_pitch(cam.rotation.x)

	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		var fwd := -cam.global_transform.basis.z if cam else -global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var look_yaw: float = atan2(-fwd.x, -fwd.z)
		rpc("sync_state", global_position, look_yaw, velocity.length(), is_crouching)

func _process_player_footsteps(delta: float) -> void:
	if not is_on_floor():
		return
	var h_vel := Vector2(velocity.x, velocity.z)
	var spd := h_vel.length()
	if spd < 0.6:
		return

	# Дистанция между следами шагов: 1.35м при ходьбе, 1.75м при беге
	footstep_dist += spd * delta
	var step_threshold: float = 1.35 if walk_or_run != "RunState" else 1.75
	if footstep_dist >= step_threshold:
		footstep_dist = 0.0
		footstep_left = !footstep_left

		var fwd_dir := Vector3(velocity.x, 0.0, velocity.z).normalized()
		var right_dir := fwd_dir.cross(Vector3.UP).normalized()
		var side_offset: float = -0.18 if footstep_left else 0.18
		var foot_pos: Vector3 = global_position + right_dir * side_offset

		# Оставляем отпечаток на песке только если игрок на уровне поверхности пустыни (а не внутри повозки)
		var ground_h: float = DesertGenerator.get_height(global_position.x, global_position.z)
		if absf((global_position.y - 1.0) - ground_h) <= 0.85:
			SandEffects.add_bootprint(foot_pos, fwd_dir, footstep_left)
			SandEffects.spawn_dust_puff(foot_pos, 0.35)

		SandEffects.play_sand_step(foot_pos, true)

func _process(delta: float) -> void:
	if is_local() and not is_dead:
		_publish_weapon_status(false)
		_process_repair(delta)
		_process_interaction(delta)

func _process_interaction(delta: float) -> void:
	if _pickup_cooldown > 0.0:
		_pickup_cooldown = maxf(0.0, _pickup_cooldown - delta)

	var is_e_pressed: bool = Input.is_key_pressed(KEY_E)
	if _repair_active:
		_e_was_pressed = is_e_pressed
		return

	var hud_node: HUD = get_node_or_null("HUD") as HUD
	var interactive_nodes := get_tree().get_nodes_in_group("interactive")

	var best_node: Node3D = null
	var best_score: float = 9999.0
	var cam_pos: Vector3 = cam.global_position if cam else global_position
	var cam_fwd: Vector3 = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()

	for node in interactive_nodes:
		if is_instance_valid(node) and node is Node3D:
			var n3 := node as Node3D
			var to_node: Vector3 = n3.global_position - cam_pos
			var dist: float = to_node.length()
			var is_pickup: bool = n3.is_in_group("pickup_item")
			var max_r: float = 3.6 if is_pickup else 4.2
			if dist > max_r:
				continue
			var dot: float = 1.0
			if dist > 0.05:
				dot = cam_fwd.dot(to_node / dist)
			if is_pickup and dist > 0.85 and dot < 0.25:
				continue
			var score: float = dist - dot * (2.2 if is_pickup else 0.8)
			if score < best_score:
				best_score = score
				best_node = n3

	current_interactable = best_node

	if current_interactable == null:
		interact_hold_time = 0.0
		_e_was_pressed = is_e_pressed
		if hud_node:
			hud_node.hide_interaction_prompt()
		return

	var prompt: String = str(current_interactable.get_meta("prompt_text", "[E] ВЗАИМОДЕЙСТВИЕ"))
	var requires_hold: bool = bool(current_interactable.get_meta("requires_hold", false))
	var hold_dur: float = float(current_interactable.get_meta("hold_duration", 2.2))

	if requires_hold:
		if is_e_pressed:
			interact_hold_time += delta
			var progress: float = clampf(interact_hold_time / hold_dur, 0.0, 1.0)
			if hud_node:
				hud_node.show_interaction_prompt("РАЗБОР ЗАВАЛА... %d%%" % int(progress * 100.0), progress, true)
			if progress >= 1.0:
				interact_hold_time = 0.0
				if current_interactable.has_method("on_interact_completed"):
					current_interactable.on_interact_completed(self)
				current_interactable = null
				if hud_node:
					hud_node.hide_interaction_prompt()
		else:
			interact_hold_time = 0.0
			if hud_node:
				hud_node.show_interaction_prompt(prompt, 0.0, false)
	else:
		if hud_node:
			hud_node.show_interaction_prompt(prompt, 0.0, false)
		if is_e_pressed and not _e_was_pressed and _pickup_cooldown <= 0.0:
			_pickup_cooldown = 0.28
			if current_interactable.has_method("on_interact"):
				current_interactable.on_interact(self)
			current_interactable = null
			if hud_node:
				hud_node.hide_interaction_prompt()

	_e_was_pressed = is_e_pressed

func notify_hud(msg: String, col: Color = Color.WHITE) -> void:
	var hud_node: HUD = get_node_or_null("HUD") as HUD
	if hud_node:
		hud_node.show_toast(msg, col)

func add_dinars(amount: int) -> void:
	dinars = maxi(0, dinars + amount)
	if amount > 0:
		total_dinars_earned += amount
	resources_changed.emit(dinars, scrap_parts)

func register_datapad(title: String) -> int:
	if not collected_datapad_titles.has(title):
		collected_datapad_titles.append(title)
		datapads_collected = collected_datapad_titles.size()
	return datapads_collected

func add_parts(amount: int) -> void:
	scrap_parts = maxi(0, scrap_parts + amount)
	resources_changed.emit(dinars, scrap_parts)

func add_grenades(amount: int) -> void:
	grenades = clampi(grenades + amount, 0, 12)
	resources_changed.emit(dinars, scrap_parts)

func add_camera_shake(intensity: float, duration: float = 0.25) -> void:
	if is_local() and cam_holder and cam_holder.has_method("add_camera_shake"):
		cam_holder.add_camera_shake(intensity, duration)

func try_throw_grenade() -> void:
	if is_dead or _grenade_cooldown > 0.0 or not is_local():
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return
	if grenades <= 0:
		notify_hud("💣 НЕТ ГРАНАТ! ИЩИТЕ В ДАНЖАХ ИЛИ У ФАРИДА", Color(1.0, 0.42, 0.28))
		return

	var wm: WeaponManager = get_node_or_null("%WeaponManager") as WeaponManager
	if wm and wm.has_method("is_throwing_grenade") and wm.is_throwing_grenade():
		return
	if wm and wm.current_weapon and wm.current_weapon.resources and wm.current_weapon.resources.is_reloading:
		return

	grenades -= 1
	_grenade_cooldown = maxf(GRENADE_COOLDOWN_TIME, 0.85)
	resources_changed.emit(dinars, scrap_parts)

	if wm and wm.has_method("start_grenade_throw") and wm.start_grenade_throw(Callable(self, "_execute_grenade_release")):
		return
	_execute_grenade_release()

func _execute_grenade_release() -> void:
	if is_dead or not is_inside_tree():
		return
	var fwd: Vector3 = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	var spawn_pos: Vector3 = (cam.global_position if cam else global_position + Vector3(0.0, 0.6, 0.0)) + fwd * 0.85 + Vector3.DOWN * 0.12
	var throw_vel: Vector3 = fwd * 17.5 + Vector3.UP * 4.8 + velocity * 0.35

	_spawn_frag_grenade(spawn_pos, throw_vel)
	add_camera_shake(0.10, 0.14)

	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		rpc("sync_throw_grenade", spawn_pos, throw_vel)

func _spawn_frag_grenade(spawn_pos: Vector3, throw_vel: Vector3) -> void:
	if not is_inside_tree():
		return
	var g := FragGrenadeClass.new()
	g.thrower = self
	var parent_node := get_tree().current_scene if get_tree().current_scene else get_tree().root
	parent_node.add_child(g)
	g.global_position = spawn_pos
	g.linear_velocity = throw_vel
	g.angular_velocity = Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))

@rpc("any_peer", "call_remote")
func sync_throw_grenade(spawn_pos: Vector3, throw_vel: Vector3) -> void:
	_spawn_frag_grenade(spawn_pos, throw_vel)

func spend_dinars(amount: int) -> bool:
	if dinars < amount:
		return false
	dinars -= amount
	resources_changed.emit(dinars, scrap_parts)
	return true

func spend_parts(amount: int) -> bool:
	if scrap_parts < amount:
		return false
	scrap_parts -= amount
	resources_changed.emit(dinars, scrap_parts)
	return true

func grant_combat_loot(dinar_amt: int, parts_amt: int) -> void:
	if dinar_amt > 0:
		dinars += dinar_amt
		total_dinars_earned += dinar_amt
	if parts_amt > 0:
		scrap_parts += parts_amt
	resources_changed.emit(dinars, scrap_parts)
	if parts_amt > 0:
		notify_hud("⚙️ +%d ЗАПЧАСТЬ, +%d ДИН." % [parts_amt, dinar_amt], Color(0.95, 0.80, 0.35))

func try_repair_current_weapon() -> void:
	if _repair_active:
		cancel_repair("🔧 РЕМОНТ ОТМЕНЁН")
		return
	var manager := get_node_or_null("WeaponManager") as WeaponManager
	if not manager or not manager.current_weapon or not manager.current_weapon.resources:
		return
	var res := manager.current_weapon.resources
	if res.durability >= res.max_durability - 0.5:
		notify_hud("Оружие не требует ремонта", Color(0.75, 0.85, 0.95))
		return
	if scrap_parts < 1:
		notify_hud("Нет запчастей! Ищите их в данжах", Color(1.0, 0.40, 0.30))
		return
	_start_repair("weapon", 2.2, null)

func try_repair_caravan_field() -> void:
	if _repair_active:
		cancel_repair("🔧 РЕМОНТ ОТМЕНЁН")
		return
	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if not caravan or not is_instance_valid(caravan) or caravan.get("is_destroyed") == true:
		return
	if global_position.distance_to(caravan.global_position) > 6.2:
		notify_hud("Подойдите ближе к повозке для ремонта", Color(1.0, 0.78, 0.35))
		return
	if not bool(caravan.get("is_blocked")):
		notify_hud("⚠️ ОСТАНОВИТЕ КАРАВАН [X] ДЛЯ РЕМОНТА!", Color(1.0, 0.55, 0.20))
		return
	var cur_hp: int = int(caravan.get("health"))
	var max_hp: int = int(caravan.get_max_health()) if caravan.has_method("get_max_health") else int(caravan.get("MAX_HEALTH"))
	if cur_hp >= max_hp:
		notify_hud("Караван в полном порядке", Color(0.75, 0.85, 0.95))
		return
	if scrap_parts < 2:
		notify_hud("Нужно 2 запчасти для ремонта каравана", Color(1.0, 0.40, 0.30))
		return
	_start_repair("caravan", 3.2, caravan)

func _start_repair(kind: String, duration: float, caravan_node: Node3D) -> void:
	_repair_active = true
	_repair_kind = kind
	_repair_duration = duration
	_repair_elapsed = 0.0
	_repair_tick_timer = 0.16
	_repair_caravan_ref = weakref(caravan_node) if caravan_node != null else null
	var wm := get_node_or_null("WeaponManager") as WeaponManager
	if wm and wm.has_method("start_repair_anim"):
		wm.start_repair_anim(kind)

func cancel_repair(reason: String = "") -> void:
	if not _repair_active:
		return
	_repair_active = false
	_repair_kind = ""
	_repair_elapsed = 0.0
	_repair_caravan_ref = null
	var wm := get_node_or_null("WeaponManager") as WeaponManager
	if wm and wm.has_method("stop_repair_anim"):
		wm.stop_repair_anim()
	var hud_node: HUD = get_node_or_null("HUD") as HUD
	if hud_node:
		hud_node.hide_interaction_prompt()
	if not reason.is_empty():
		notify_hud(reason, Color(1.0, 0.65, 0.30))

func _spawn_repair_sparks(world_pos: Vector3) -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	var p := GPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 14
	p.lifetime = 0.38
	p.visibility_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.5, 0.0)
	pmat.spread = 110.0
	pmat.initial_velocity_min = 2.0
	pmat.initial_velocity_max = 4.6
	pmat.gravity = Vector3(0.0, -9.8, 0.0)
	p.process_material = pmat
	var pm := SphereMesh.new()
	pm.radius = 0.016
	pm.height = 0.032
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(1.0, 0.72, 0.22)
	s_mat.emission_enabled = true
	s_mat.emission = Color(1.0, 0.58, 0.14)
	s_mat.emission_energy_multiplier = 4.2
	pm.material = s_mat
	p.draw_pass_1 = pm
	get_tree().current_scene.add_child(p)
	p.global_position = world_pos
	p.restart()
	p.emitting = true
	get_tree().create_timer(0.55).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)

func _process_repair(delta: float) -> void:
	if not _repair_active:
		return
	if is_dead:
		cancel_repair("")
		return

	var caravan_node: Node3D = null
	if _repair_kind == "caravan":
		caravan_node = _repair_caravan_ref.get_ref() as Node3D if _repair_caravan_ref != null else null
		if caravan_node == null or not is_instance_valid(caravan_node) or caravan_node.get("is_destroyed") == true:
			cancel_repair("⚠️ КАРАВАН НЕДОСТУПЕН ДЛЯ РЕМОНТА")
			return
		if not bool(caravan_node.get("is_blocked")):
			cancel_repair("⚠️ КАРАВАН ТРОНУЛСЯ — РЕМОНТ ПРЕРВАН!")
			return
		if global_position.distance_to(caravan_node.global_position) > 6.8:
			cancel_repair("⚠️ ВЫ ОТОШЛИ ОТ КАРАВАНА — РЕМОНТ ПРЕРВАН!")
			return

	_repair_elapsed += delta
	_repair_tick_timer -= delta
	var progress: float = clampf(_repair_elapsed / maxf(_repair_duration, 0.1), 0.0, 1.0)

	var hud_node: HUD = get_node_or_null("HUD") as HUD
	if hud_node:
		var lbl: String = "🔧 РЕМОНТ КАРАВАНА... %d%% [ПКМ отмена]" if _repair_kind == "caravan" else "🔧 РЕМОНТ ОРУЖИЯ... %d%% [ПКМ отмена]"
		hud_node.show_interaction_prompt(lbl % int(progress * 100.0), progress, true)

	if _repair_tick_timer <= 0.0:
		_repair_tick_timer = 0.62
		SfxBank.play_2d(get_tree(), "repair_wrench", -4.0, 0.86, 1.12)
		add_camera_shake(0.14, 0.10)
		var spark_pos: Vector3 = (global_position + (-cam.global_transform.basis.z * 0.9 if cam else Vector3.FORWARD * 0.9) + Vector3(0.0, -0.15, 0.0))
		if caravan_node != null:
			spark_pos = spark_pos.lerp(caravan_node.global_position + Vector3(0.0, 0.8, 0.0), 0.45)
		_spawn_repair_sparks(spark_pos)

	if progress >= 1.0:
		_finish_repair(caravan_node)

func _finish_repair(caravan_node: Node3D) -> void:
	var kind: String = _repair_kind
	_repair_active = false
	_repair_kind = ""
	_repair_elapsed = 0.0
	_repair_caravan_ref = null

	var wm := get_node_or_null("WeaponManager") as WeaponManager
	if wm and wm.has_method("stop_repair_anim"):
		wm.stop_repair_anim()
	var hud_node: HUD = get_node_or_null("HUD") as HUD
	if hud_node:
		hud_node.hide_interaction_prompt()

	if kind == "caravan":
		if caravan_node == null or not is_instance_valid(caravan_node) or caravan_node.get("is_destroyed") == true:
			return
		if not bool(caravan_node.get("is_blocked")):
			notify_hud("⚠️ ОСТАНОВИТЕ КАРАВАН [X] ДЛЯ РЕМОНТА!", Color(1.0, 0.55, 0.20))
			return
		if scrap_parts < 2:
			notify_hud("Нужно 2 запчасти для ремонта каравана", Color(1.0, 0.40, 0.30))
			return
		spend_parts(2)
		SfxBank.play_2d(get_tree(), "repair_wrench", -2.5, 0.95, 1.05)
		if caravan_node.has_method("heal_caravan"):
			caravan_node.heal_caravan(150)
		else:
			var cur_hp: int = int(caravan_node.get("health"))
			var max_hp: int = int(caravan_node.get_max_health()) if caravan_node.has_method("get_max_health") else int(caravan_node.get("MAX_HEALTH"))
			caravan_node.health = mini(max_hp, cur_hp + 150)
			if caravan_node.has_signal("health_changed"):
				caravan_node.health_changed.emit(caravan_node.health, max_hp)
			if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				caravan_node.sync_caravan_state.rpc(caravan_node.global_position, caravan_node.health, caravan_node.is_blocked, caravan_node.is_destroyed, caravan_node.walk_phase)
		notify_hud("🛠️ КАРАВАН ПОЧИНЕН В ПОЛЕ (+150 HP)", Color(0.45, 0.95, 0.55))
	elif kind == "weapon":
		if not wm or not wm.current_weapon or not wm.current_weapon.resources:
			return
		if scrap_parts < 1:
			notify_hud("Нет запчастей! Ищите их в данжах", Color(1.0, 0.40, 0.30))
			return
		var res := wm.current_weapon.resources
		if wm.repair_current_weapon(55.0):
			spend_parts(1)
			SfxBank.play_2d(get_tree(), "repair_wrench", -2.5, 0.95, 1.05)
			var pct := int(round(res.get_durability_ratio() * 100.0))
			notify_hud("🔧 ОРУЖИЕ ПОЧИНЕНО (%d%%)" % pct, Color(0.45, 0.95, 0.55))

func open_camp_dialogue(npc_type: int, npc_name: String) -> void:
	var hud_node: HUD = get_node_or_null("HUD") as HUD
	if hud_node and hud_node.has_method("open_camp_dialogue_ui"):
		hud_node.open_camp_dialogue_ui(npc_type, npc_name, self)

func toggle_third_person() -> void:
	is_third_person = not is_third_person
	if cam:
		cam.position = Vector3(0.0, 0.45, 2.5) if is_third_person else Vector3.ZERO
	if third_person_model:
		third_person_model.set_first_person_mode(not is_third_person)
		var manager := get_node_or_null("WeaponManager") as WeaponManager
		if manager and manager.current_weapon and manager.current_weapon.resources:
			third_person_model.set_weapon(manager.current_weapon.resources.weapon_name)
	var sub_vp := get_node_or_null("SubViewportContainer") as Control
	if sub_vp:
		sub_vp.visible = not is_third_person
	notify_hud("Вид от 3-го лица (F5)" if is_third_person else "Вид от 1-го лица (F5)", Color(0.35, 0.9, 1.0))

func _unhandled_input(event: InputEvent) -> void:
	if not is_local() or is_dead:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _repair_active:
			cancel_repair("🔧 РЕМОНТ ОТМЕНЁН")
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		if _repair_active:
			cancel_repair("🔧 РЕМОНТ ОТМЕНЁН")
		try_kick()
		get_viewport().set_input_as_handled()
		return

	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if event.keycode == KEY_V:
		if _repair_active:
			cancel_repair("🔧 РЕМОНТ ОТМЕНЁН")
		try_kick()
		get_viewport().set_input_as_handled()
		return

	var weapon_key_to_index := {
		KEY_1: 0,
		KEY_2: 1,
		KEY_3: 2,
		KEY_4: 3,
		KEY_5: 4,
		KEY_6: 5,
		KEY_7: 6,
		KEY_8: 7,
	}
	if event.keycode == KEY_X:
		var caravan := get_tree().get_first_node_in_group("caravan")
		if caravan and caravan.has_method("toggle_player_halt"):
			var halted: bool = caravan.toggle_player_halt()
			if halted:
				notify_hud("🐪 ПОЛЕВОЙ ПРИВАЛ! Караван ждёт ([X] продолжить путь)", Color(0.55, 0.92, 1.0))
			else:
				notify_hud("🐪 КАРАВАН СНОВА В ПУТИ!", Color(0.45, 0.95, 0.55))
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_F:
		toggle_flashlight()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_F5:
		toggle_third_person()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_T:
		try_repair_current_weapon()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_H:
		try_repair_caravan_field()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_G:
		if _repair_active:
			cancel_repair("🔧 РЕМОНТ ОТМЕНЁН")
		try_throw_grenade()
		get_viewport().set_input_as_handled()
		return

	if event.keycode in weapon_key_to_index:
		if _repair_active:
			cancel_repair("🔧 РЕМОНТ ОТМЕНЁН")
		var manager := get_node_or_null("WeaponManager") as WeaponManager
		var index: int = weapon_key_to_index[event.keycode]
		if manager and manager.can_change_weapons and index < manager.weapon_stack.size():
			manager.weapon_index = index
			manager.change_weapon(manager.weapon_stack[index])
		get_viewport().set_input_as_handled()

func _add_crouch_key() -> void:
	var crouch_event := InputEventKey.new()
	crouch_event.physical_keycode = KEY_C
	InputMap.action_add_event(&"crouch", crouch_event)

func _build_legacy_muzzle_flash() -> void:
	_legacy_muzzle_flash = Node3D.new()
	_legacy_muzzle_flash.name = "LegacyMuzzleFlash"
	_legacy_muzzle_flash.visible = false
	add_child(_legacy_muzzle_flash)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.3, 1.0)
	light.light_energy = 8.0
	light.omni_range = 3.0
	_legacy_muzzle_flash.add_child(light)

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.9, 0.3, 1.0)
	material.albedo_texture = LEGACY_FLASH_TEXTURE
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES

	var flash_mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	flash_mesh.mesh = quad
	flash_mesh.material_override = material
	_legacy_muzzle_flash.add_child(flash_mesh)

func play_legacy_muzzle_flash(muzzle_transform: Transform3D) -> void:
	if _legacy_muzzle_flash == null:
		return
	_legacy_muzzle_flash.global_transform = muzzle_transform
	_legacy_muzzle_flash.show()
	var timer := get_tree().create_timer(0.05)
	timer.timeout.connect(func():
		if is_instance_valid(_legacy_muzzle_flash):
			_legacy_muzzle_flash.hide()
	)

	var active_w_name: String = "Pistol"
	var manager := get_node_or_null("WeaponManager") as WeaponManager
	if manager and manager.current_weapon and manager.current_weapon.resources:
		active_w_name = manager.current_weapon.resources.weapon_name

	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		rpc("sync_remote_shoot", active_w_name)

	if is_third_person and third_person_model:
		third_person_model.play_shoot_effect(active_w_name)

@rpc("any_peer", "call_remote")
func sync_remote_shoot(w_name: String) -> void:
	if not is_local() and third_person_model:
		third_person_model.play_shoot_effect(w_name)

func _build_flashlight() -> void:
	if not is_local() or not cam:
		return

	# Тактический налобный/оружейный фонарик игрока
	flashlight = SpotLight3D.new()
	flashlight.name = "PlayerFlashlight"
	flashlight.position = Vector3(0.24, -0.22, -0.2)
	flashlight.light_color = Color(0.96, 0.97, 1.0)
	flashlight.light_energy = 3.4
	flashlight.spot_range = 42.0
	flashlight.spot_angle = 32.0
	flashlight.spot_attenuation = 1.25
	flashlight.shadow_enabled = true

	# Мягкий ореол подсветки периферийного зрения
	flashlight_halo = SpotLight3D.new()
	flashlight_halo.name = "FlashlightHalo"
	flashlight_halo.light_color = Color(0.90, 0.94, 1.0)
	flashlight_halo.light_energy = 0.55
	flashlight_halo.spot_range = 15.0
	flashlight_halo.spot_angle = 58.0
	flashlight_halo.spot_attenuation = 2.0
	flashlight_halo.shadow_enabled = false
	flashlight.add_child(flashlight_halo)

	flashlight.visible = false
	cam.add_child(flashlight)

	# Объёмный конус луча фонарика в пыльной пустыне
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.04
	beam_mesh.bottom_radius = 1.65
	beam_mesh.height = 10.5
	beam_mesh.radial_segments = 20
	beam_mesh.rings = 2
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false

	var beam_shader := Shader.new()
	beam_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

void fragment() {
	float fresnel = pow(abs(dot(NORMAL, VIEW)), 2.2);
	float axial = smoothstep(0.0, 0.14, UV.y) * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.8);
	ALBEDO = vec3(0.95, 0.92, 0.85);
	ALPHA = fresnel * axial * 0.075;
}
"""
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = beam_shader

	var beam_mi := MeshInstance3D.new()
	beam_mi.name = "FlashlightVolumetricBeam"
	beam_mi.mesh = beam_mesh
	beam_mi.material_override = beam_mat
	beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	beam_mi.rotation_degrees.x = -90.0
	beam_mi.position = Vector3(0.0, 0.0, -5.35)
	flashlight.add_child(beam_mi)

	# Звук механического щелчка переключателя
	flashlight_audio = AudioStreamPlayer.new()
	flashlight_audio.name = "FlashlightAudio"
	var click_res := load("res://assets/audio/reload_click.wav") as AudioStream
	if not click_res:
		click_res = load("res://assets/audio/reload_click.mp3") as AudioStream
	flashlight_audio.stream = click_res
	flashlight_audio.volume_db = -6.0
	flashlight_audio.pitch_scale = 1.75
	add_child(flashlight_audio)

func toggle_flashlight() -> void:
	if not is_local() or is_dead:
		return
	flashlight_enabled = not flashlight_enabled
	if flashlight:
		flashlight.visible = flashlight_enabled
	if flashlight_audio:
		flashlight_audio.play()
	flashlight_toggled.emit(flashlight_enabled)

	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		rpc("sync_flashlight", flashlight_enabled)

@rpc("any_peer", "call_remote")
func sync_flashlight(is_on: bool) -> void:
	flashlight_enabled = is_on
	if flashlight:
		flashlight.visible = is_on
	if third_person_model:
		third_person_model.set_flashlight(is_on)

@rpc("any_peer", "unreliable_ordered")
func sync_state(pos: Vector3, rot_y: float, _spd: float = 0.0, is_crouch: bool = false) -> void:
	if not is_local():
		target_pos = pos
		target_rot_y = rot_y
		target_is_crouching = is_crouch

func _publish_weapon_status(force: bool) -> void:
	var manager: WeaponManager = get_node_or_null("WeaponManager") as WeaponManager
	if manager == null or manager.current_weapon == null:
		return
	var resource: WeaponResource = manager.current_weapon.resources
	var ammo_per_shot: int = maxi(1, resource.nb_proj_shots_at_same_time)
	var magazine: int = floori(float(resource.total_ammo_in_mag) / ammo_per_shot)
	var reserve: int = floori(float(manager.ammo_manager.ammo_dict.get(resource.ammo_type, 0)) / ammo_per_shot)
	if force or resource.weapon_id != _last_weapon_id:
		_last_weapon_id = resource.weapon_id
		weapon_changed.emit(resource.weapon_name, null, magazine, reserve)
		if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
			rpc("sync_weapon_change", resource.weapon_name)
		if is_third_person and third_person_model:
			third_person_model.set_weapon(resource.weapon_name)
	if force or magazine != _last_magazine or reserve != _last_reserve:
		_last_magazine = magazine
		_last_reserve = reserve
		ammo_changed.emit(magazine, reserve)

@rpc("any_peer", "call_remote")
func sync_weapon_change(w_name: String) -> void:
	if not is_local() and third_person_model:
		third_person_model.set_weapon(w_name)

func get_combat_status() -> Dictionary:
	var manager := get_node_or_null("WeaponManager") as WeaponManager
	if manager == null or manager.current_weapon == null:
		return {"health": health}
	var resource: WeaponResource = manager.current_weapon.resources
	var ammo_per_shot: int = maxi(1, resource.nb_proj_shots_at_same_time)
	return {
		"health": health,
		"weapon_name": resource.weapon_name,
		"magazine": floori(float(resource.total_ammo_in_mag) / ammo_per_shot),
		"reserve": floori(float(manager.ammo_manager.ammo_dict.get(resource.ammo_type, 0)) / ammo_per_shot),
	}

func heal(amount: int) -> void:
	if is_dead:
		return
	health = mini(100, health + amount)
	health_changed.emit(health)

func add_ammo(amount: int = 30) -> void:
	var wm: WeaponManager = get_node_or_null("%WeaponManager") as WeaponManager
	if wm and wm.has_method("add_ammo"):
		wm.add_ammo(clampf(float(amount) / 100.0, 0.05, 1.0))

func add_scavenged_ammo(tier: String = "small") -> String:
	var wm: WeaponManager = get_node_or_null("%WeaponManager") as WeaponManager
	if wm and wm.has_method("add_scavenged_ammo"):
		return str(wm.add_scavenged_ammo(tier))
	return ""

func add_single_ammo(ammo_type: int, count: int) -> Dictionary:
	var wm: WeaponManager = get_node_or_null("%WeaponManager") as WeaponManager
	if wm and wm.has_method("add_single_ammo"):
		return wm.add_single_ammo(ammo_type, count)
	return {"added": 0, "raw_added": 0, "label": "ПАТРОНЫ", "full": true}

func play_pickup_anim() -> void:
	var wm: WeaponManager = get_node_or_null("%WeaponManager") as WeaponManager
	if wm and wm.has_method("start_pickup_grab"):
		wm.start_pickup_grab()

func take_damage(amount: int, _hit_direction: Vector3 = Vector3.ZERO, _hit_position: Vector3 = Vector3.ZERO, _weapon_name: String = "") -> void:
	if is_dead:
		return
	if amount < 9000 and (get_meta("in_cutscene", false) == true):
		return
	if get_node_or_null("/root/GodModeManager") and get_node("/root/GodModeManager").player_god_mode:
		return
	if not is_local():
		rpc_id(get_multiplayer_authority(), "apply_remote_damage", amount)
		return
	health = maxi(0, health - amount)
	health_changed.emit(health)
	add_camera_shake(clampf(float(amount) / 35.0, 0.14, 0.45), 0.24)
	if _hit_position != Vector3.ZERO:
		var hud_node := get_node_or_null("HUD")
		if hud_node and hud_node.has_method("show_damage_direction"):
			hud_node.show_damage_direction(_hit_position)
	if health <= 0:
		_die()

@rpc("any_peer", "reliable")
func apply_remote_damage(amount: int) -> void:
	if is_local():
		take_damage(amount)

func _die() -> void:
	is_dead = true
	player_died.emit()
	if third_person_model:
		third_person_model.visible = false
	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		rpc("sync_player_alive", false)

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	await get_tree().create_timer(3.0).timeout
	health = 100
	is_dead = false

	if third_person_model:
		third_person_model.visible = true
	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		rpc("sync_player_alive", true)

	var caravan: Node = get_tree().current_scene.get_node_or_null("Caravan")
	if not caravan:
		caravan = get_tree().get_first_node_in_group("caravan")
	if caravan and caravan.has_method("get_cargo_spawn_position"):
		global_position = caravan.get_cargo_spawn_position()
	else:
		global_position = Vector3(randf_range(-6.0, 6.0), 1.5, randf_range(-6.0, 6.0))

	health_changed.emit(health)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

@rpc("any_peer", "call_remote")
func sync_player_alive(alive: bool) -> void:
	is_dead = not alive
	if third_person_model:
		third_person_model.visible = alive

# =========================================================================
# МЕХАНИКА ПИНКА НОГОЙ (Spartan Kick & Knockback)
# =========================================================================

func try_kick() -> void:
	if is_dead or _kick_cooldown > 0.0:
		return
	_kick_cooldown = KICK_COOLDOWN_TIME

	if third_person_model:
		third_person_model.play_kick()

	_play_kick_whoosh()
	_camera_kick_punch()

	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		rpc("sync_remote_kick")

	# Удар наносится на пике взмаха ноги (через 0.11 секунды)
	get_tree().create_timer(0.11).timeout.connect(func():
		if is_instance_valid(self) and not is_dead:
			_execute_kick_hit()
	)

@rpc("any_peer", "call_remote")
func sync_remote_kick() -> void:
	if not is_local() and third_person_model:
		third_person_model.play_kick()
		_play_kick_whoosh()

func _execute_kick_hit() -> void:
	if not cam:
		return
	var kick_origin: Vector3 = cam.global_position
	var kick_dir: Vector3 = -cam.global_transform.basis.z.normalized()
	var kick_reach: float = 2.85
	var did_hit: bool = false

	# 1. Проверка врагов-зомби в секторе пинка
	var enemies := get_tree().get_nodes_in_group("enemy")
	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node3D):
			continue
		if enemy.has_method("is_dead_state") and enemy.is_dead_state():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue

		var enemy_pos: Vector3 = (enemy as Node3D).global_position
		var target_pt: Vector3 = enemy_pos + Vector3(0.0, 1.0, 0.0)
		var to_target: Vector3 = target_pt - kick_origin
		var dist: float = to_target.length()
		if dist <= kick_reach:
			var dot: float = kick_dir.dot(to_target.normalized())
			if dot >= 0.50:
				did_hit = true
				var hit_dir := (to_target.normalized() + kick_dir).normalized()
				var kick_dmg: int = randi_range(5, 10)
				if enemy.has_method("take_damage"):
					enemy.take_damage(kick_dmg, hit_dir, target_pt)
				elif enemy.has_method("hitscan_hit"):
					enemy.hitscan_hit(float(kick_dmg), hit_dir, target_pt)

				# Мощный отброс и сбивание атаки зомби
				if enemy is CharacterBody3D:
					(enemy as CharacterBody3D).velocity = hit_dir * 17.0 + Vector3.UP * 5.2
				if "hurt_timer" in enemy:
					enemy.hurt_timer = 0.65
				if "attack_timer" in enemy:
					enemy.attack_timer = 1.4
				if "is_winding_up" in enemy:
					enemy.is_winding_up = false

				SandEffects.spawn_dust_puff(target_pt, 0.75)

	# 2. Проверка интерактивных препятствий, бочек и завалов
	var interactives := get_tree().get_nodes_in_group("interactive")
	for obj in interactives:
		if not is_instance_valid(obj) or not (obj is Node3D):
			continue
		var obj_pos: Vector3 = (obj as Node3D).global_position
		var to_obj: Vector3 = obj_pos - kick_origin
		var dist: float = to_obj.length()
		if dist <= kick_reach and kick_dir.dot(to_obj.normalized()) >= 0.50:
			did_hit = true
			var kick_dmg: int = randi_range(5, 10)
			if obj.has_method("take_damage"):
				obj.take_damage(kick_dmg)
			if obj is RigidBody3D:
				(obj as RigidBody3D).apply_central_impulse(kick_dir * 32.0 + Vector3.UP * 4.5)

	# 3. Физический луч для отталкивания произвольных физ-объектов
	var space_state := get_world_3d().direct_space_state
	if space_state:
		var ray_query := PhysicsRayQueryParameters3D.create(kick_origin, kick_origin + kick_dir * kick_reach)
		ray_query.exclude = [self]
		var result := space_state.intersect_ray(ray_query)
		if not result.is_empty():
			var collider = result.collider
			if collider is RigidBody3D:
				did_hit = true
				collider.apply_impulse(kick_dir * 32.0 + Vector3.UP * 4.0, result.position - collider.global_position)
			elif collider and collider.has_method("take_damage"):
				did_hit = true
				collider.take_damage(randi_range(5, 10), kick_dir, result.position)

	if did_hit:
		_play_kick_hit()
		_camera_impact_shake()

func _camera_kick_punch() -> void:
	if not cam:
		return
	var punch_tween := create_tween()
	punch_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	punch_tween.tween_property(cam, "position:z", -0.06, 0.08)
	punch_tween.parallel().tween_property(cam, "rotation:z", deg_to_rad(-1.6), 0.08)
	punch_tween.tween_property(cam, "position:z", 0.0, 0.16)
	punch_tween.parallel().tween_property(cam, "rotation:z", 0.0, 0.16)

func _camera_impact_shake() -> void:
	if not cam:
		return
	var shake_tween := create_tween()
	shake_tween.tween_property(cam, "position:x", randf_range(-0.04, 0.04), 0.04)
	shake_tween.parallel().tween_property(cam, "position:y", -0.04, 0.04)
	shake_tween.tween_property(cam, "position:x", 0.0, 0.08)
	shake_tween.parallel().tween_property(cam, "position:y", 0.0, 0.08)

func _build_desert_dust_motes() -> void:
	var motes := GPUParticles3D.new()
	motes.name = "DesertDustMotes"
	motes.amount = 44
	motes.lifetime = 4.2
	motes.local_coords = false
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.visibility_aabb = AABB(Vector3(-12.0, -4.0, -12.0), Vector3(24.0, 10.0, 24.0))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(9.0, 3.2, 9.0)
	pmat.direction = Vector3(0.85, 0.08, 0.45)
	pmat.spread = 28.0
	pmat.initial_velocity_min = 0.65
	pmat.initial_velocity_max = 1.65
	pmat.gravity = Vector3(0.15, -0.04, 0.08)
	pmat.scale_min = 0.5
	pmat.scale_max = 1.35
	pmat.color = Color(0.98, 0.86, 0.64, 0.34)
	motes.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.vertex_color_use_as_albedo = true
	qmat.albedo_color = Color(1.0, 0.92, 0.78, 0.45)
	quad.material = qmat
	motes.draw_pass_1 = quad

	motes.position = Vector3(0.0, 1.4, 0.0)
	add_child(motes)

func _build_kick_audio() -> void:
	_snd_kick_whoosh = _create_kick_whoosh_stream()
	_snd_kick_hit = _create_kick_hit_stream()

	_kick_audio_player = AudioStreamPlayer.new()
	_kick_audio_player.name = "KickWhooshPlayer"
	_kick_audio_player.stream = _snd_kick_whoosh
	_kick_audio_player.volume_db = -2.0
	add_child(_kick_audio_player)

	_kick_hit_audio_player = AudioStreamPlayer.new()
	_kick_hit_audio_player.name = "KickHitPlayer"
	_kick_hit_audio_player.stream = _snd_kick_hit
	_kick_hit_audio_player.volume_db = 1.0
	add_child(_kick_hit_audio_player)

func _play_kick_whoosh() -> void:
	var w_snd := SfxBank.pick("shot_machete")
	if _kick_audio_player:
		if w_snd:
			_kick_audio_player.stream = w_snd
		_kick_audio_player.pitch_scale = randf_range(0.88, 1.04)
		_kick_audio_player.play()

func _play_kick_hit() -> void:
	var h_snd := SfxBank.pick("hit_flesh")
	if _kick_hit_audio_player:
		if h_snd:
			_kick_hit_audio_player.stream = h_snd
		_kick_hit_audio_player.pitch_scale = randf_range(0.86, 1.02)
		_kick_hit_audio_player.play()

static func _create_kick_whoosh_stream() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var samples_count := int(0.22 * 22050)
	var data := PackedByteArray()
	data.resize(samples_count * 2)
	for i in range(samples_count):
		var t: float = float(i) / 22050.0
		var env: float = sin(t / 0.22 * PI)
		var freq: float = lerpf(300.0, 85.0, t / 0.22)
		var s: float = sin(t * freq * TAU) * env * 0.70
		var val: int = clampi(int(s * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)
	wav.data = data
	return wav

static func _create_kick_hit_stream() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var samples_count := int(0.28 * 22050)
	var data := PackedByteArray()
	data.resize(samples_count * 2)
	for i in range(samples_count):
		var t: float = float(i) / 22050.0
		var env: float = exp(-t * 16.0)
		var low_thud: float = sin(t * lerpf(90.0, 35.0, minf(t * 12.0, 1.0)) * TAU)
		var pop: float = (randf() * 2.0 - 1.0) * exp(-t * 55.0) * 0.65
		var s: float = (low_thud * 0.85 + pop) * env
		var val: int = clampi(int(s * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)
	wav.data = data
	return wav

