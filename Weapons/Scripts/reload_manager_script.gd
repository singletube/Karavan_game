extends Node3D

var reload_time : float = 0.0
var start_reload_timer : bool = false
var current_part_index : int = 0
var play_sound_and_anim : bool = false
var force_reload_stop : bool = false

# Exposed normalized progress (0..1) for procedural multi-phase reload animations
var reload_progress : float = 0.0
var part_progress : float = 0.0

var current_weapon : WeaponSlot
@onready var weapon_manager : Node3D = %WeaponManager
var _snd_click : AudioStream = preload("res://assets/audio/reload_click.wav")

func get_current_weapon(current_weapon_ref : WeaponSlot) -> void:
	current_weapon = current_weapon_ref
	reload_progress = 0.0
	part_progress = 0.0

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

func reload_follow(delta : float) -> void:
	var res := current_weapon.resources
	var per_part: float = maxf(0.05, res.reload_time_per_part)
	var total_parts: int = maxi(1, res.nb_parts_needed)

	if play_sound_and_anim:
		play_sound_and_anim = false
		if res.reload_sound:
			weapon_manager.weapon_sound_management(res.reload_sound, res.reload_sound_speed)
		else:
			weapon_manager.weapon_sound_management(_snd_click, 1.0 if current_part_index == 0 else 1.15)
		weapon_manager.anim_manager.play_animation("ReloadAnim%s" % res.weapon_name, res.reload_anim_speed, true)

	if reload_time > 0.0:
		reload_time -= delta
		part_progress = clampf(1.0 - (reload_time / per_part), 0.0, 1.0)
		reload_progress = clampf((float(current_part_index) + part_progress) / float(total_parts), 0.0, 1.0)
	else:
		if current_part_index < total_parts:
			if total_parts == 1:
				one_part_reload_calculus()
			else:
				multi_part_reload_calculus()
			weapon_manager.weapon_sound_management(_snd_click, 1.25)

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
