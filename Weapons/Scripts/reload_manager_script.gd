extends Node3D

var reload_time : float = 0.0
var start_reload_timer : bool = false
var current_part_index : int = 0
var play_sound_and_anim : bool = false
var force_reload_stop : bool = false

# Exposed normalized progress (0..1) for procedural multi-phase reload animations
var reload_progress : float = 0.0
var part_progress : float = 0.0
var _played_stage1 : bool = false
var _played_stage2 : bool = false
var _played_stage3 : bool = false

var current_weapon : WeaponSlot
@onready var weapon_manager : Node3D = %WeaponManager
var _snd_click : AudioStream = preload("res://assets/audio/reload_click.wav")

func is_final_part() -> bool:
	if not current_weapon or not current_weapon.resources:
		return true
	var res := current_weapon.resources
	var total_parts: int = maxi(1, res.nb_parts_needed)
	if current_part_index >= total_parts - 1:
		return true
	var per_part_ammo: int = maxi(1, res.total_ammo_in_mag_ref / total_parts)
	var reserve: int = int(weapon_manager.ammo_manager.ammo_dict.get(res.ammo_type, 0)) if weapon_manager and weapon_manager.ammo_manager else 0
	return reserve < per_part_ammo * 2

func get_current_weapon(current_weapon_ref : WeaponSlot) -> void:
	current_weapon = current_weapon_ref
	reload_progress = 0.0
	part_progress = 0.0
	_played_stage1 = false
	_played_stage2 = false
	_played_stage3 = false

func _process(delta : float) -> void:
	if current_weapon and current_weapon.resources:
		if current_weapon.resources.is_reloading and start_reload_timer and !force_reload_stop:
			# Allow canceling multi-shell shotgun reload by pressing shoot if >= 1 shell loaded
			if current_weapon.resources.nb_parts_needed > 1 \
				and current_weapon.resources.total_ammo_in_mag >= current_weapon.resources.nb_proj_shots_at_same_time \
				and Input.is_action_pressed(weapon_manager.shoot_action):
				force_reload_stop = true
			else:
				reload_follow(delta)
		elif force_reload_stop:
			current_weapon.resources.is_reloading = false
			start_reload_timer = false
			force_reload_stop = false
			reload_progress = 0.0
			part_progress = 0.0
			return
	else:
		reload_progress = 0.0
		part_progress = 0.0

func reload() -> void:
	reload_start()

func reload_start() -> void:
	if not current_weapon or not current_weapon.resources:
		return
	var res := current_weapon.resources
	if res.has_to_reload:
		var reserve: int = int(weapon_manager.ammo_manager.ammo_dict.get(res.ammo_type, 0))
		if (!res.is_reloading and \
			reserve >= res.nb_proj_shots_at_same_time and \
			res.total_ammo_in_mag < res.total_ammo_in_mag_ref and \
			!res.is_shooting):
			res.is_reloading = true
			if (res.total_ammo_in_mag_ref % res.nb_parts_needed) != 0:
				push_error("Invalid nb_parts_needed=%d for mag=%d" % [res.nb_parts_needed, res.total_ammo_in_mag_ref])
				res.is_reloading = false
			else:
				current_part_index = 0
				reload_time = res.reload_time_per_part
				force_reload_stop = false
				play_sound_and_anim = true
				start_reload_timer = true
				reload_progress = 0.0
				part_progress = 0.0
				_played_stage1 = false
				_played_stage2 = false
				_played_stage3 = false
				var p_node := weapon_manager.get_parent() if weapon_manager else null
				if p_node and p_node.get("third_person_model") and p_node.third_person_model.has_method("play_reload"):
					p_node.third_person_model.play_reload()

func reload_follow(delta : float) -> void:
	var res := current_weapon.resources
	var per_part: float = maxf(0.05, res.reload_time_per_part)
	var total_parts: int = maxi(1, res.nb_parts_needed)

	if play_sound_and_anim:
		play_sound_and_anim = false
		if current_part_index == 0:
			var start_snd := SfxBank.pick("reload_mag_out")
			weapon_manager.weapon_sound_management(start_snd if start_snd else _snd_click, randf_range(0.92, 1.05))
		else:
			var part_snd := SfxBank.pick("reload_shell")
			weapon_manager.weapon_sound_management(part_snd if part_snd else _snd_click, randf_range(0.96, 1.12))
		weapon_manager.anim_manager.play_animation("ReloadAnim%s" % res.weapon_name, res.reload_anim_speed, true)

	if reload_time > 0.0:
		reload_time -= delta
		part_progress = clampf(1.0 - (reload_time / per_part), 0.0, 1.0)
		reload_progress = clampf((float(current_part_index) + part_progress) / float(total_parts), 0.0, 1.0)
		_process_stage_cues(res.weapon_name)
	else:
		if current_part_index < total_parts:
			if total_parts == 1:
				one_part_reload_calculus()
			else:
				multi_part_reload_calculus()
			var end_key := "reload_bolt" if is_final_part() else "reload_shell"
			var end_snd := SfxBank.pick(end_key)
			weapon_manager.weapon_sound_management(end_snd if end_snd else _snd_click, randf_range(0.95, 1.08))

			current_part_index += 1
			if current_part_index < total_parts and not force_reload_stop:
				reload_time = per_part
				play_sound_and_anim = true
			else:
				res.is_reloading = false
				start_reload_timer = false
				reload_progress = 0.0
				part_progress = 0.0
		else:
			res.is_reloading = false
			start_reload_timer = false
			reload_progress = 0.0
			part_progress = 0.0

func _play_stage_sfx(key: String, pitch: float) -> void:
	var st := SfxBank.pick(key)
	weapon_manager.weapon_sound_management(st if st else _snd_click, pitch)

func _process_stage_cues(w_name: String) -> void:
	if w_name == "Pistol":
		if not _played_stage1 and reload_progress >= 0.24:
			_played_stage1 = true
			_play_stage_sfx("reload_mag_out", randf_range(0.90, 1.02))
			if weapon_manager.has_method("spawn_revolver_spent_shells"):
				weapon_manager.spawn_revolver_spent_shells()
		if not _played_stage2 and reload_progress >= 0.60:
			_played_stage2 = true
			_play_stage_sfx("reload_shell", randf_range(0.95, 1.08))
		if not _played_stage3 and reload_progress >= 0.84:
			_played_stage3 = true
			_play_stage_sfx("reload_bolt", randf_range(0.98, 1.10))
	elif w_name == "AssaultRifle" or w_name == "SniperRifle":
		if not _played_stage1 and reload_progress >= 0.22:
			_played_stage1 = true
			_play_stage_sfx("reload_mag_out", randf_range(0.88, 1.02))
		if not _played_stage2 and reload_progress >= 0.54:
			_played_stage2 = true
			_play_stage_sfx("reload_mag_in", randf_range(0.94, 1.06))
		if not _played_stage3 and reload_progress >= 0.78:
			_played_stage3 = true
			_play_stage_sfx("reload_bolt", randf_range(0.96, 1.08))
	elif w_name == "Shotgun":
		if is_final_part() and not _played_stage3 and part_progress >= 0.70:
			_played_stage3 = true
			_play_stage_sfx("reload_bolt", randf_range(0.88, 1.00))
	elif w_name == "RocketLauncher":
		if not _played_stage1 and reload_progress >= 0.45:
			_played_stage1 = true
			_play_stage_sfx("reload_mag_in", randf_range(0.82, 0.94))
		if not _played_stage2 and reload_progress >= 0.78:
			_played_stage2 = true
			_play_stage_sfx("reload_bolt", randf_range(0.85, 0.98))
	elif w_name == "Crossbow":
		if not _played_stage1 and reload_progress >= 0.35:
			_played_stage1 = true
			_play_stage_sfx("reload_mag_out", randf_range(0.80, 0.92))
		if not _played_stage2 and reload_progress >= 0.75:
			_played_stage2 = true
			_play_stage_sfx("reload_bolt", randf_range(1.04, 1.16))

func one_part_reload_calculus() -> void:
	var res := current_weapon.resources
	var nb_ammo_to_refill : int = min(res.total_ammo_in_mag_ref - res.total_ammo_in_mag, weapon_manager.ammo_manager.ammo_dict[res.ammo_type])
	if nb_ammo_to_refill <= res.total_ammo_in_mag_ref and nb_ammo_to_refill >= res.nb_proj_shots_at_same_time:
		res.total_ammo_in_mag += nb_ammo_to_refill
		weapon_manager.ammo_manager.ammo_dict[res.ammo_type] -= nb_ammo_to_refill

func multi_part_reload_calculus() -> void:
	var res := current_weapon.resources
	var nb_ammo_to_refill : int = res.total_ammo_in_mag_ref / res.nb_parts_needed
	if weapon_manager.ammo_manager.ammo_dict[res.ammo_type] >= nb_ammo_to_refill and \
		res.total_ammo_in_mag <= res.total_ammo_in_mag_ref - nb_ammo_to_refill:
		res.total_ammo_in_mag += nb_ammo_to_refill
		weapon_manager.ammo_manager.ammo_dict[res.ammo_type] -= nb_ammo_to_refill
	else:
		force_reload_stop = true

func auto_reload() -> void:
	if current_weapon.resources.auto_reload and !current_weapon.resources.is_reloading and \
		weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] >= current_weapon.resources.nb_proj_shots_at_same_time and \
		current_weapon.resources.total_ammo_in_mag < current_weapon.resources.nb_proj_shots_at_same_time:
		reload()
