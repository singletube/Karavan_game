extends Node3D

class_name AnimationManager

var current_weapon : WeaponSlot

# Smooth procedural spring-damper states
var current_tilt_val : Vector3 = Vector3.ZERO
var current_sway_pos_val : Vector3 = Vector3.ZERO
var current_sway_rot_val : Vector3 = Vector3.ZERO
var current_bob_val : Vector3 = Vector3.ZERO

var _ads_blend : float = 0.0
var _sprint_blend : float = 0.0
var _recoil_pos : Vector3 = Vector3.ZERO
var _recoil_rot : Vector3 = Vector3.ZERO
var _equip_offset : Vector3 = Vector3.ZERO
var _equip_rot : Vector3 = Vector3.ZERO
var _moving_part_kick : float = 0.0
var _revolver_cyl_angle : float = 0.0

@onready var camera_holder : CameraHolder = %CameraHolder
@onready var play_char : PlayerCharacter = $"../.."
@onready var weapon_manager : WeaponManager = %WeaponManager
@onready var reload_manager : Node3D = %ReloadManager

func get_current_weapon(current_weapon_ref : WeaponSlot) -> void:
	current_weapon = current_weapon_ref
	_recoil_pos = Vector3.ZERO
	_recoil_rot = Vector3.ZERO
	_moving_part_kick = 0.0

func _compute_reload_pose(w_name: String, rp: float, pp: float) -> Dictionary:
	var pos := Vector3.ZERO
	var rot := Vector3.ZERO
	var mp_off := Vector3.ZERO
	var mp_rot := Vector3.ZERO

	match w_name:
		"AssaultRifle":
			if rp < 0.18:
				var k := rp / 0.18
				pos = Vector3(-0.03, -0.02, 0.02) * k
				rot = Vector3(0.20, 0.22, 0.48) * k
			elif rp < 0.42:
				var k := sin(((rp - 0.18) / 0.24) * PI)
				pos = Vector3(-0.03, -0.02 - 0.07 * k, 0.03)
				rot = Vector3(0.20 - 0.25 * k, 0.22, 0.48)
			elif rp < 0.68:
				var k := sin(((rp - 0.42) / 0.26) * PI)
				pos = Vector3(-0.03, -0.03 + 0.045 * k, 0.02)
				rot = Vector3(0.22 + 0.14 * k, 0.20, 0.45)
			elif rp < 0.90:
				var k := sin(((rp - 0.68) / 0.22) * PI)
				pos = Vector3(-0.015, -0.01, 0.04 * k)
				rot = Vector3(0.12, 0.08, 0.22 * (1.0 - k))
				mp_off = Vector3(0.0, 0.0, 0.068 * k)
			else:
				var k := 1.0 - (rp - 0.90) / 0.10
				pos = Vector3(-0.01, -0.01, 0.0) * k
				rot = Vector3(0.08, 0.05, 0.10) * k
		"Pistol":
			if rp < 0.22:
				var k := rp / 0.22
				pos = Vector3(-0.04, -0.02, 0.04) * k
				rot = Vector3(0.45, 0.25, 0.55) * k
				mp_off = Vector3(-0.034 * k, 0.0, 0.0)
			elif rp < 0.78:
				var pulse := absf(sin(((rp - 0.22) / 0.56) * PI * 3.0))
				pos = Vector3(-0.04, -0.02 - 0.025 * pulse, 0.04)
				rot = Vector3(0.45 + 0.12 * pulse, 0.25, 0.55)
				mp_off = Vector3(-0.034, 0.0, 0.0)
				mp_rot = Vector3(0.0, 0.0, rp * TAU * 1.5)
			else:
				var k := (rp - 0.78) / 0.22
				var snap := sin(k * PI)
				pos = Vector3(-0.04 * (1.0 - k), -0.02 * (1.0 - k), 0.04 * (1.0 - k))
				rot = Vector3(0.45 * (1.0 - k), 0.25 * (1.0 - k), 0.55 * (1.0 - k) - 0.28 * snap)
				mp_off = Vector3(-0.034 * (1.0 - k), 0.0, 0.0)
		"Shotgun":
			var enter_k := minf(1.0, rp * 4.5)
			var exit_k := 1.0 if rp < 0.82 else (1.0 - (rp - 0.82) / 0.18)
			var env := enter_k * exit_k
			var feed := sin(pp * PI)
			pos = Vector3(-0.035 * env, -0.035 * env + 0.032 * feed, 0.025 * env)
			rot = Vector3(0.34 * env + 0.08 * feed, 0.18 * env, 0.44 * env)
			if rp > 0.80:
				var rack := sin(((rp - 0.80) / 0.20) * PI)
				mp_off = Vector3(0.0, 0.0, 0.075 * rack)
		"SniperRifle":
			if rp < 0.25:
				var k := rp / 0.25
				pos = Vector3(-0.02, -0.03, 0.03) * k
				rot = Vector3(0.18, 0.20, 0.40) * k
				mp_off = Vector3(0.0, 0.0, 0.065 * k)
			elif rp < 0.72:
				var dip := sin(((rp - 0.25) / 0.47) * PI)
				pos = Vector3(-0.02, -0.03 - 0.08 * dip, 0.03)
				rot = Vector3(0.18 - 0.22 * dip, 0.20, 0.40)
				mp_off = Vector3(0.0, 0.0, 0.065)
			else:
				var k := 1.0 - (rp - 0.72) / 0.28
				pos = Vector3(-0.02, -0.03, 0.03) * k
				rot = Vector3(0.18, 0.20, 0.40) * k
				mp_off = Vector3(0.0, 0.0, 0.065 * k)
		"RocketLauncher":
			var dip := sin(rp * PI)
			pos = Vector3(0.02 * dip, -0.11 * dip, 0.05 * dip)
			rot = Vector3(-0.48 * dip, 0.22 * dip, -0.15 * dip)
			if rp > 0.35:
				var load_k := clampf((rp - 0.35) / 0.45, 0.0, 1.0)
				mp_off = Vector3(0.0, 0.0, -0.22 * (1.0 - load_k))

	return {"pos": pos, "rot": rot, "mp_off": mp_off, "mp_rot": mp_rot}

func _process(delta : float) -> void:
	if not current_weapon or not current_weapon.model or not current_weapon.resources:
		return

	var w_name: String = current_weapon.resources.weapon_name
	var cfg: Dictionary = weapon_manager.get_weapon_config(w_name) if weapon_manager else {}
	var hip_pos: Vector3 = cfg.get("hip_pos", Vector3(0.19, -0.19, -0.30))
	var ads_pos: Vector3 = cfg.get("ads_pos", Vector3(0.0, -0.085, -0.22))

	var aiming: bool = (weapon_manager != null and weapon_manager.is_aiming)
	_ads_blend = lerpf(_ads_blend, 1.0 if aiming else 0.0, minf(1.0, delta * 15.0))

	var is_sprinting: bool = (
		play_char != null
		and play_char.get("state_machine") != null
		and play_char.state_machine.curr_state_name == "Run"
		and not aiming
		and not current_weapon.resources.is_shooting
		and not current_weapon.resources.is_reloading
	)
	_sprint_blend = lerpf(_sprint_blend, 1.0 if is_sprinting else 0.0, minf(1.0, delta * 10.0))

	var tilt_values : Vector3 = weapon_tilt_calculus(play_char.input_direction, delta)
	var sway_values : Array[Vector3] = weapon_sway_calculus(camera_holder.mouse_input, delta)
	var bob_values : Vector3 = weapon_bob_calculus(play_char.velocity.length(), delta)

	var ads_scale: float = lerpf(1.0, 0.16, _ads_blend)

	_recoil_pos = _recoil_pos.lerp(Vector3.ZERO, minf(1.0, delta * 14.0))
	_recoil_rot = _recoil_rot.lerp(Vector3.ZERO, minf(1.0, delta * 13.0))
	_equip_offset = _equip_offset.lerp(Vector3.ZERO, minf(1.0, delta * 11.0))
	_equip_rot = _equip_rot.lerp(Vector3.ZERO, minf(1.0, delta * 11.0))
	_moving_part_kick = lerpf(_moving_part_kick, 0.0, minf(1.0, delta * 16.0))

	var reload_pos := Vector3.ZERO
	var reload_rot := Vector3.ZERO
	var reload_mp_off := Vector3.ZERO
	var reload_mp_rot := Vector3.ZERO
	if current_weapon.resources.is_reloading and reload_manager:
		var rp: float = float(reload_manager.get("reload_progress"))
		var pp: float = float(reload_manager.get("part_progress"))
		var r_pose := _compute_reload_pose(w_name, rp, pp)
		reload_pos = r_pose["pos"]
		reload_rot = r_pose["rot"]
		reload_mp_off = r_pose["mp_off"]
		reload_mp_rot = r_pose["mp_rot"]

	var sprint_pos := Vector3(-0.06, -0.05, 0.03) * _sprint_blend
	var sprint_rot := Vector3(-0.18, 0.42, 0.16) * _sprint_blend

	var base_pos: Vector3 = hip_pos.lerp(ads_pos, _ads_blend)
	current_weapon.model.position = (
		base_pos
		+ sway_values[0] * ads_scale
		+ bob_values * ads_scale
		+ _recoil_pos
		+ _equip_offset
		+ reload_pos
		+ sprint_pos
	)
	current_weapon.model.rotation = (
		sway_values[1] * ads_scale
		+ tilt_values * ads_scale
		+ _recoil_rot
		+ _equip_rot
		+ reload_rot
		+ sprint_rot
	)

	# Animate MovingPart strictly relative to its cached base position!
	if weapon_manager:
		var mp := weapon_manager.get_moving_part(current_weapon)
		if mp and is_instance_valid(mp):
			var mp_base: Vector3 = weapon_manager.get_moving_part_base_pos(current_weapon)
			if w_name == "Pistol":
				mp.position = mp_base + reload_mp_off
				if current_weapon.resources.is_reloading:
					mp.rotation = reload_mp_rot
				else:
					mp.rotation.z = lerpf(mp.rotation.z, _revolver_cyl_angle, minf(1.0, delta * 18.0))
			elif w_name == "Chainsaw":
				var vib: float = 0.004 if current_weapon.resources.is_shooting else 0.0008
				mp.position = mp_base + Vector3(sin(Time.get_ticks_msec() * 0.08) * vib, cos(Time.get_ticks_msec() * 0.09) * vib, 0.0)
			else:
				mp.position = mp_base + Vector3(0.0, 0.0, _moving_part_kick * 0.055) + reload_mp_off

func trigger_shoot_kick(kick_pos: Vector3, kick_rot: Vector3) -> void:
	_recoil_pos += kick_pos
	_recoil_rot += Vector3(kick_rot.x, randf_range(-kick_rot.y, kick_rot.y), randf_range(-absf(kick_rot.z), absf(kick_rot.z)))
	_moving_part_kick = 1.0
	_revolver_cyl_angle += TAU / 6.0

func weapon_tilt_calculus(play_char_input : Vector2, delta : float) -> Vector3:
	var tilt_target := Vector3(0.0, 0.0, -play_char_input.x * 0.06)
	current_tilt_val = current_tilt_val.lerp(tilt_target, minf(1.0, delta * 9.0))
	return current_tilt_val

func weapon_sway_calculus(mouse_input : Vector2, delta : float) -> Array[Vector3]:
	if mouse_input.length() <= 2.0:
		current_sway_pos_val = current_sway_pos_val.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))
		current_sway_rot_val = current_sway_rot_val.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))
	else:
		var mx: float = clampf(mouse_input.x, -40.0, 40.0)
		var my: float = clampf(mouse_input.y, -40.0, 40.0)
		var sway_pos_target := Vector3(-mx * 0.00045, my * 0.00045, 0.0)
		var sway_rot_target := Vector3(-my * 0.0008, -mx * 0.0010, mx * 0.0006)
		current_sway_pos_val = current_sway_pos_val.lerp(sway_pos_target, minf(1.0, delta * 9.0))
		current_sway_rot_val = current_sway_rot_val.lerp(sway_rot_target, minf(1.0, delta * 9.0))
	return [current_sway_pos_val, current_sway_rot_val]

func weapon_bob_calculus(vel : float, delta : float) -> Vector3:
	var bob_pos_target := Vector3.ZERO
	if vel > 0.3:
		var t: float = Time.get_ticks_msec() * 0.011
		var amp: float = clampf(vel * 0.0016, 0.0, 0.014)
		bob_pos_target.y = absf(sin(t)) * -amp
		bob_pos_target.x = cos(t * 0.5) * amp * 0.7
	current_bob_val = current_bob_val.lerp(bob_pos_target, minf(1.0, delta * 12.0))
	return current_bob_val

func play_animation(anim_name : String, _anim_speed : float, _has_to_restart_anim : bool) -> void:
	if not current_weapon or not current_weapon.resources:
		return
	if anim_name.begins_with("ShootAnim"):
		var cfg: Dictionary = weapon_manager.get_weapon_config(current_weapon.resources.weapon_name) if weapon_manager else {}
		trigger_shoot_kick(cfg.get("kick_pos", Vector3(0, 0.012, 0.05)), cfg.get("kick_rot", Vector3(0.08, 0.02, 0.02)))
	elif anim_name.begins_with("EquipAnim"):
		_equip_offset = Vector3(0.0, -0.22, 0.10)
		_equip_rot = Vector3(-0.35, 0.15, 0.0)
	elif anim_name.begins_with("UnequipAnim"):
		_equip_offset = Vector3(0.0, -0.18, 0.08)
		_equip_rot = Vector3(-0.28, -0.12, 0.0)
