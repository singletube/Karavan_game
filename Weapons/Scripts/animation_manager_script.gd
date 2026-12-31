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
var _machete_slash_dir : float = 1.0
var _machete_swing_t : float = 1.0
const MACHETE_SWING_DUR : float = 0.36
var _grenade_throw_t : float = 1.0
const GRENADE_THROW_DUR : float = 0.68
var _grenade_pin_pulled : bool = false
var _grenade_released : bool = false
var _grenade_release_cb : Callable = Callable()

var _pickup_grab_t : float = 1.0
const PICKUP_GRAB_DUR : float = 0.38

var _is_repairing : bool = false
var _repair_anim_kind : String = "caravan"
var _repair_blend : float = 0.0
var _repair_cycle_t : float = 0.0
const REPAIR_CYCLE_DUR : float = 0.62

@onready var camera_holder : CameraHolder = %CameraHolder
@onready var play_char : PlayerCharacter = $"../.."
@onready var weapon_manager : WeaponManager = %WeaponManager
@onready var reload_manager : Node3D = %ReloadManager

func get_current_weapon(current_weapon_ref : WeaponSlot) -> void:
	current_weapon = current_weapon_ref
	_recoil_pos = Vector3.ZERO
	_recoil_rot = Vector3.ZERO
	_moving_part_kick = 0.0
	_machete_swing_t = 1.0

func is_throwing_grenade() -> bool:
	return _grenade_throw_t < 1.0

func is_repairing() -> bool:
	return _is_repairing

func play_pickup_grab() -> void:
	_pickup_grab_t = 0.0
	if weapon_manager and weapon_manager.has_method("get_pickup_hand_rig"):
		var rig := weapon_manager.get_pickup_hand_rig() as Node3D
		if rig and is_instance_valid(rig):
			rig.visible = true

func start_repair(kind: String = "caravan") -> void:
	_is_repairing = true
	_repair_anim_kind = kind
	_repair_cycle_t = 0.0
	if weapon_manager and weapon_manager.has_method("get_repair_tool_rig"):
		var rig := weapon_manager.get_repair_tool_rig() as Node3D
		if rig and is_instance_valid(rig):
			rig.visible = true

func stop_repair() -> void:
	_is_repairing = false

func play_grenade_throw(on_release: Callable = Callable()) -> void:
	_grenade_throw_t = 0.0
	_grenade_pin_pulled = false
	_grenade_released = false
	_grenade_release_cb = on_release
	if weapon_manager:
		var rig := weapon_manager.get_grenade_throw_rig()
		if rig and is_instance_valid(rig):
			rig.visible = true
		var gm := weapon_manager.get_grenade_throw_mesh()
		if gm and is_instance_valid(gm):
			gm.visible = true
		var pr := weapon_manager.get_grenade_pull_ring()
		if pr and is_instance_valid(pr):
			pr.visible = true
			pr.position = Vector3(-0.042, 0.125, 0.0)

static func _ease(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

static func _bell(t: float) -> float:
	return sin(clampf(t, 0.0, 1.0) * PI)

func _compute_reload_pose(w_name: String, rp: float, pp: float, is_final_part: bool = true) -> Dictionary:
	var pos := Vector3.ZERO
	var rot := Vector3.ZERO
	var mp_off := Vector3.ZERO
	var mp_rot := Vector3.ZERO
	var arm_l_off := Vector3.ZERO
	var arm_l_rot := Vector3.ZERO
	var mag_off := Vector3.ZERO
	var mag_rot := Vector3.ZERO
	var mag_vis := true
	var shell_off := Vector3.ZERO
	var shell_rot := Vector3.ZERO
	var shell_vis := false

	match w_name:
		"AssaultRifle":
			# 0.00-0.16: наклон, 0.16-0.38: левая рука снимает магазин, 0.38-0.66: новый магазин,
			# 0.66-0.88: взвод затвора левой рукой, 0.88-1.00: возврат
			if rp < 0.16:
				var k := _ease(rp / 0.16)
				pos = Vector3(-0.032, -0.025, 0.022) * k
				rot = Vector3(0.20, 0.24, 0.48) * k
				arm_l_off = Vector3(0.02, -0.04, 0.07) * k
				arm_l_rot = Vector3(-0.18, 0.0, 0.18) * k
			elif rp < 0.38:
				var k := _ease((rp - 0.16) / 0.22)
				pos = Vector3(-0.032, -0.025 - 0.025 * sin(k * PI), 0.022)
				rot = Vector3(0.20 - 0.08 * sin(k * PI), 0.24, 0.48)
				arm_l_off = Vector3(0.02, -0.04 - 0.18 * k, 0.07 - 0.03 * k)
				arm_l_rot = Vector3(-0.18 - 0.20 * k, 0.0, 0.18)
				mag_off = Vector3(0.0, -0.22 * k, -0.04 * k)
				mag_rot = Vector3(0.28 * k, 0.0, 0.0)
				mag_vis = rp < 0.33
			elif rp < 0.66:
				var k := _ease((rp - 0.38) / 0.28)
				var bump := sin(clampf((k - 0.78) / 0.22, 0.0, 1.0) * PI)
				pos = Vector3(-0.032, -0.025 + 0.030 * bump, 0.022)
				rot = Vector3(0.20 + 0.10 * bump, 0.24, 0.48)
				arm_l_off = Vector3(0.02, -0.22 * (1.0 - k) - 0.03, 0.04 + 0.03 * k)
				arm_l_rot = Vector3(-0.38 * (1.0 - k) - 0.12, 0.0, 0.18)
				mag_off = Vector3(0.0, -0.20 * (1.0 - k), -0.03 * (1.0 - k))
				mag_rot = Vector3(0.22 * (1.0 - k), 0.0, 0.0)
				mag_vis = rp > 0.43
			elif rp < 0.88:
				var k := (rp - 0.66) / 0.22
				var rack := _bell(k)
				pos = Vector3(-0.024 * (1.0 - k * 0.4), -0.015, 0.032 * rack)
				rot = Vector3(0.14, 0.12 * (1.0 - k), 0.32 * (1.0 - k * 0.5))
				arm_l_off = Vector3(0.06 * rack, 0.04 * rack, 0.15 + 0.06 * rack)
				arm_l_rot = Vector3(-0.15, -0.25 * rack, 0.32 * rack)
				mp_off = Vector3(0.0, 0.0, 0.072 * rack)
			else:
				var k := 1.0 - _ease((rp - 0.88) / 0.12)
				pos = Vector3(-0.014, -0.015, 0.0) * k
				rot = Vector3(0.14, 0.0, 0.16) * k
				arm_l_off = Vector3(0.02, -0.02, 0.04) * k
		"Pistol":
			# 0.00-0.20: откидывание барабана влево, 0.20-0.46: ствол вверх + выброс гильз (MagPart),
			# 0.46-0.78: ствол вниз + спидлоадер левой рукой, 0.78-1.00: захлопывание кистью
			if rp < 0.20:
				var k := _ease(rp / 0.20)
				pos = Vector3(-0.045, -0.025, 0.035) * k
				rot = Vector3(0.28, 0.28, 0.72) * k
				mp_off = Vector3(-0.036 * k, 0.0, 0.0)
				mag_off = mp_off
				arm_l_off = Vector3(-0.05, 0.06, -0.04) * k
			elif rp < 0.46:
				var k := _ease((rp - 0.20) / 0.26)
				var eject := _bell((rp - 0.26) / 0.20)
				pos = Vector3(-0.045, -0.010 + 0.030 * eject, 0.040)
				rot = Vector3(0.28 + 0.58 * sin(k * PI * 0.5), 0.28, 0.72)
				mp_off = Vector3(-0.036, 0.0, 0.0)
				mag_off = Vector3(-0.036, 0.0, 0.08 * eject)
				mag_vis = rp < 0.36
				arm_l_off = Vector3(-0.04, 0.09, -0.08 + 0.05 * eject)
				arm_l_rot = Vector3(0.18 * eject, 0.0, 0.22)
			elif rp < 0.78:
				var k := _ease((rp - 0.46) / 0.32)
				var seat := sin(clampf((k - 0.65) / 0.35, 0.0, 1.0) * PI)
				pos = Vector3(-0.045, -0.020 - 0.020 * seat, 0.040)
				rot = Vector3(0.55 - 0.80 * k, 0.28, 0.68)
				mp_off = Vector3(-0.036, 0.0, 0.0)
				mp_rot = Vector3(0.0, 0.0, k * TAU * 0.6)
				mag_off = Vector3(-0.036, -0.08 * (1.0 - k), 0.06 * (1.0 - k))
				mag_rot = mp_rot
				mag_vis = rp > 0.52
				arm_l_off = Vector3(-0.04, -0.14 * (1.0 - k) + 0.04, -0.02)
			else:
				var k := _ease((rp - 0.78) / 0.22)
				var flick := sin(k * PI)
				pos = Vector3(-0.045 * (1.0 - k), -0.020 * (1.0 - k), 0.040 * (1.0 - k))
				rot = Vector3(-0.25 * (1.0 - k), 0.28 * (1.0 - k), 0.68 * (1.0 - k) - 0.38 * flick)
				mp_off = Vector3(-0.036 * (1.0 - k), 0.0, 0.0)
				mag_off = mp_off
		"Shotgun":
			# Поворот окна заряжания + подача красной гильзы ReloadShell левой рукой + помпа на последнем патроне
			var enter_k := minf(1.0, rp * 4.5)
			var exit_k := 1.0 if rp < 0.84 else (1.0 - _ease((rp - 0.84) / 0.16))
			var env := enter_k * exit_k
			var feed := _bell(pp / 0.75) if (is_final_part and pp < 0.75) else _bell(pp)
			pos = Vector3(-0.040 * env, -0.035 * env + 0.030 * feed, 0.028 * env)
			rot = Vector3(0.36 * env + 0.09 * feed, 0.20 * env, 0.52 * env)
			if is_final_part and pp >= 0.62:
				var rack := _bell((pp - 0.62) / 0.38)
				mp_off = Vector3(0.0, 0.0, 0.082 * rack)
				arm_l_off = Vector3(0.0, 0.0, 0.082 * rack)
				shell_vis = false
			else:
				arm_l_off = Vector3(-0.02 * env, -0.15 * (1.0 - feed) * env, 0.16 * feed * env)
				arm_l_rot = Vector3(-0.24 * feed * env, 0.0, 0.18 * env)
				shell_vis = env > 0.25 and pp < 0.86
				shell_off = arm_l_off + Vector3(0.0, 0.02 * feed, 0.03 * feed)
				shell_rot = Vector3(0.25 * feed, 0.0, 0.0)
		"SniperRifle":
			# 0.00-0.22: поворот и отвод затвора, 0.22-0.72: смена MagPart левой рукой, 0.72-1.00: досыл и запирание затвора
			if rp < 0.22:
				var k := _ease(rp / 0.22)
				var lift := clampf(k * 2.0, 0.0, 1.0)
				var pull := clampf((k - 0.35) / 0.65, 0.0, 1.0)
				pos = Vector3(-0.025, -0.030, 0.030) * k
				rot = Vector3(0.18, 0.20, 0.42) * k
				mp_off = Vector3(0.0, 0.0, 0.070 * pull)
				mp_rot = Vector3(0.0, 0.0, 0.85 * lift)
			elif rp < 0.72:
				var local_t := (rp - 0.22) / 0.50
				var dip := _bell(local_t)
				pos = Vector3(-0.025, -0.030 - 0.065 * dip, 0.030)
				rot = Vector3(0.18 - 0.18 * dip, 0.20, 0.42)
				mp_off = Vector3(0.0, 0.0, 0.070)
				mp_rot = Vector3(0.0, 0.0, 0.85)
				if local_t < 0.48:
					var mk := _ease(local_t / 0.48)
					mag_off = Vector3(0.0, -0.18 * mk, 0.0)
					arm_l_off = Vector3(0.0, -0.16 * mk - 0.03, 0.16)
					mag_vis = local_t < 0.42
				else:
					var mk := _ease((local_t - 0.48) / 0.52)
					mag_off = Vector3(0.0, -0.18 * (1.0 - mk), 0.0)
					arm_l_off = Vector3(0.0, -0.16 * (1.0 - mk) - 0.03, 0.16)
					mag_vis = local_t > 0.54
			else:
				var k := _ease((rp - 0.72) / 0.28)
				var push := clampf(k / 0.55, 0.0, 1.0)
				var lock := clampf((k - 0.55) / 0.45, 0.0, 1.0)
				pos = Vector3(-0.025, -0.030, 0.030) * (1.0 - k)
				rot = Vector3(0.18, 0.20, 0.42) * (1.0 - k)
				mp_off = Vector3(0.0, 0.0, 0.070 * (1.0 - push))
				mp_rot = Vector3(0.0, 0.0, 0.85 * (1.0 - lock))
				arm_l_off = Vector3(0.0, -0.03 * (1.0 - k), 0.16 * (1.0 - k))
		"RocketLauncher":
			# 0.00-0.30: опускание трубы вперёд, 0.30-0.80: левая рука вводит новую гранату (MovingPart), 0.80-1.00: возврат на плечо
			var dip := _bell(rp)
			pos = Vector3(0.03 * dip, -0.11 * dip, 0.05 * dip)
			rot = Vector3(-0.46 * dip, 0.26 * dip, -0.18 * dip)
			if rp < 0.30:
				mp_off = Vector3(0.0, 0.0, -0.28)
				arm_l_off = Vector3(-0.06, -0.12, -0.05) * _ease(rp / 0.30)
			elif rp < 0.82:
				var load_k := _ease((rp - 0.30) / 0.52)
				mp_off = Vector3(0.0, -0.06 * (1.0 - load_k), -0.32 * (1.0 - load_k))
				arm_l_off = Vector3(-0.04 * (1.0 - load_k), -0.08 * (1.0 - load_k), -0.18 * (1.0 - load_k))
			else:
				var k := 1.0 - _ease((rp - 0.82) / 0.18)
				pos += Vector3(0.0, 0.015 * k, 0.02 * k)
		"Crossbow":
			# 0.00-0.25: наклон арбалета, 0.25-0.65: левая рука взводит тетиву и болт MovingPart, 0.65-1.00: возврат
			if rp < 0.25:
				var k := _ease(rp / 0.25)
				pos = Vector3(-0.03, -0.04, 0.03) * k
				rot = Vector3(0.28, 0.18, 0.38) * k
				arm_l_off = Vector3(0.02, -0.02, 0.10) * k
				mp_off = Vector3(0.0, 0.0, 0.10)
			elif rp < 0.72:
				var k := _ease((rp - 0.25) / 0.47)
				pos = Vector3(-0.03, -0.04, 0.03)
				rot = Vector3(0.28 - 0.08 * sin(k * PI), 0.18, 0.38)
				arm_l_off = Vector3(0.02, -0.02, 0.10 + 0.14 * _bell(k))
				mp_off = Vector3(0.0, 0.0, 0.10 * (1.0 - k))
			else:
				var k := 1.0 - _ease((rp - 0.72) / 0.28)
				pos = Vector3(-0.03, -0.04, 0.03) * k
				rot = Vector3(0.28, 0.18, 0.38) * k
				arm_l_off = Vector3(0.02, -0.02, 0.10) * k

	return {
		"pos": pos,
		"rot": rot,
		"mp_off": mp_off,
		"mp_rot": mp_rot,
		"arm_l_off": arm_l_off,
		"arm_l_rot": arm_l_rot,
		"mag_off": mag_off,
		"mag_rot": mag_rot,
		"mag_vis": mag_vis,
		"shell_off": shell_off,
		"shell_rot": shell_rot,
		"shell_vis": shell_vis,
	}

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
	var reload_arm_l_off := Vector3.ZERO
	var reload_arm_l_rot := Vector3.ZERO
	var reload_mag_off := Vector3.ZERO
	var reload_mag_rot := Vector3.ZERO
	var reload_mag_vis := true
	var reload_shell_off := Vector3.ZERO
	var reload_shell_rot := Vector3.ZERO
	var reload_shell_vis := false
	if current_weapon.resources.is_reloading and reload_manager:
		var rp: float = float(reload_manager.get("reload_progress"))
		var pp: float = float(reload_manager.get("part_progress"))
		var is_fin: bool = reload_manager.is_final_part() if reload_manager.has_method("is_final_part") else true
		var r_pose := _compute_reload_pose(w_name, rp, pp, is_fin)
		reload_pos = r_pose["pos"]
		reload_rot = r_pose["rot"]
		reload_mp_off = r_pose["mp_off"]
		reload_mp_rot = r_pose["mp_rot"]
		reload_arm_l_off = r_pose["arm_l_off"]
		reload_arm_l_rot = r_pose["arm_l_rot"]
		reload_mag_off = r_pose["mag_off"]
		reload_mag_rot = r_pose["mag_rot"]
		reload_mag_vis = r_pose["mag_vis"]
		reload_shell_off = r_pose["shell_off"]
		reload_shell_rot = r_pose["shell_rot"]
		reload_shell_vis = r_pose["shell_vis"]

	var sprint_pos := Vector3(-0.06, -0.05, 0.03) * _sprint_blend
	var sprint_rot := Vector3(-0.18, 0.42, 0.16) * _sprint_blend

	var machete_pos := Vector3.ZERO
	var machete_rot := Vector3.ZERO
	if w_name == "Machete" and _machete_swing_t < 1.0:
		_machete_swing_t = minf(1.0, _machete_swing_t + delta / MACHETE_SWING_DUR)
		var d: float = _machete_slash_dir
		var wind_pos := Vector3(0.10 * d, 0.11, 0.05)
		var wind_rot := Vector3(0.45, -0.35 * d, -0.60 * d)
		var slash_pos := Vector3(-0.28 * d, -0.14, -0.14)
		var slash_rot := Vector3(-0.82, 0.92 * d, 1.18 * d)
		if _machete_swing_t < 0.22:
			var k := _ease(_machete_swing_t / 0.22)
			machete_pos = wind_pos * k
			machete_rot = wind_rot * k
		elif _machete_swing_t < 0.56:
			var k := _ease((_machete_swing_t - 0.22) / 0.34)
			var thrust := sin(k * PI) * -0.08
			machete_pos = wind_pos.lerp(slash_pos, k) + Vector3(0.0, 0.0, thrust)
			machete_rot = wind_rot.lerp(slash_rot, k)
		else:
			var k := _ease((_machete_swing_t - 0.56) / 0.44)
			machete_pos = slash_pos * (1.0 - k)
			machete_rot = slash_rot * (1.0 - k)

	var grenade_wpn_pos := Vector3.ZERO
	var grenade_wpn_rot := Vector3.ZERO
	if _grenade_throw_t < 1.0:
		_grenade_throw_t = minf(1.0, _grenade_throw_t + delta / GRENADE_THROW_DUR)
		var gt := _grenade_throw_t
		var dip_env: float = 0.0
		if gt < 0.22:
			dip_env = _ease(gt / 0.22)
		elif gt < 0.72:
			dip_env = 1.0
		else:
			dip_env = 1.0 - _ease((gt - 0.72) / 0.28)
		grenade_wpn_pos = Vector3(0.09, -0.25, 0.09) * dip_env
		grenade_wpn_rot = Vector3(-0.46, -0.24, -0.18) * dip_env

		if gt >= 0.14 and not _grenade_pin_pulled:
			_grenade_pin_pulled = true
			if is_inside_tree():
				SfxBank.play_2d(get_tree(), "grenade_pin", -2.5, 0.96, 1.06)
			if weapon_manager:
				var pr := weapon_manager.get_grenade_pull_ring()
				if pr and is_instance_valid(pr):
					pr.visible = false

		if gt >= 0.50 and not _grenade_released:
			_grenade_released = true
			if is_inside_tree():
				SfxBank.play_2d(get_tree(), "grenade_throw", -1.5, 0.94, 1.08)
			if weapon_manager:
				var gm := weapon_manager.get_grenade_throw_mesh()
				if gm and is_instance_valid(gm):
					gm.visible = false
			if _grenade_release_cb.is_valid():
				_grenade_release_cb.call()
			_grenade_release_cb = Callable()

		if weapon_manager:
			var rig := weapon_manager.get_grenade_throw_rig()
			var arm_p := weapon_manager.get_grenade_arm_pivot()
			var led_mat := weapon_manager.get_grenade_led_mat()
			if led_mat:
				var blink := sin(gt * TAU * 7.0) > 0.0
				led_mat.emission_energy_multiplier = 4.5 if (_grenade_pin_pulled and blink) else 0.8
			if rig and is_instance_valid(rig) and arm_p and is_instance_valid(arm_p):
				if gt >= 0.88:
					rig.visible = false
				else:
					rig.visible = true
					var p_raise := Vector3(-0.18, -0.36, -0.16)
					var p_ready := Vector3(-0.12, -0.06, -0.34)
					var p_wind := Vector3(-0.24, 0.14, -0.14)
					var p_throw := Vector3(-0.02, -0.02, -0.52)
					var p_exit := Vector3(-0.16, -0.44, -0.12)
					var r_ready := Vector3(0.18, 0.12, 0.10)
					var r_wind := Vector3(0.68, 0.30, 0.25)
					var r_throw := Vector3(-0.82, -0.22, -0.18)
					var r_exit := Vector3(-0.35, 0.0, 0.15)
					if gt < 0.26:
						var k := _ease(gt / 0.26)
						arm_p.position = p_raise.lerp(p_ready, k)
						arm_p.rotation = Vector3.ZERO.lerp(r_ready, k)
					elif gt < 0.44:
						var k := _ease((gt - 0.26) / 0.18)
						arm_p.position = p_ready.lerp(p_wind, k)
						arm_p.rotation = r_ready.lerp(r_wind, k)
					elif gt < 0.62:
						var k := _ease((gt - 0.44) / 0.18)
						arm_p.position = p_wind.lerp(p_throw, k)
						arm_p.rotation = r_wind.lerp(r_throw, k)
					else:
						var k := _ease((gt - 0.62) / 0.26)
						arm_p.position = p_throw.lerp(p_exit, k)
						arm_p.rotation = r_throw.lerp(r_exit, k)
	elif weapon_manager:
		var rig := weapon_manager.get_grenade_throw_rig()
		if rig and is_instance_valid(rig) and rig.visible:
			rig.visible = false

	# Анимация взятия предмета левой рукой
	var pickup_wpn_pos := Vector3.ZERO
	var pickup_wpn_rot := Vector3.ZERO
	if _pickup_grab_t < 1.0:
		_pickup_grab_t = minf(1.0, _pickup_grab_t + delta / PICKUP_GRAB_DUR)
		var pt: float = _pickup_grab_t
		var dip_p: float = _bell(pt)
		pickup_wpn_pos = Vector3(0.04, -0.055, 0.03) * dip_p
		pickup_wpn_rot = Vector3(-0.14, -0.10, -0.06) * dip_p
		if weapon_manager and weapon_manager.has_method("get_pickup_hand_rig"):
			var p_rig := weapon_manager.get_pickup_hand_rig() as Node3D
			var p_arm := weapon_manager.get_pickup_arm_pivot() as Node3D
			var p_fng := weapon_manager.get_pickup_finger_pivot() as Node3D
			if p_rig and is_instance_valid(p_rig) and p_arm and is_instance_valid(p_arm):
				if pt >= 0.96:
					p_rig.visible = false
				else:
					p_rig.visible = true
					var p_start := Vector3(-0.22, -0.34, -0.14)
					var p_reach := Vector3(-0.04, -0.14, -0.46)
					var p_pull  := Vector3(-0.16, -0.26, -0.20)
					var r_start := Vector3(0.18, 0.08, 0.06)
					var r_reach := Vector3(-0.28, 0.14, -0.10)
					var r_pull  := Vector3(0.24, -0.05, 0.14)
					var curl: float = 0.0
					if pt < 0.36:
						var k: float = _ease(pt / 0.36)
						p_arm.position = p_start.lerp(p_reach, k)
						p_arm.rotation = r_start.lerp(r_reach, k)
						curl = lerpf(0.05, -0.15, k)
					elif pt < 0.58:
						var k: float = _ease((pt - 0.36) / 0.22)
						p_arm.position = p_reach.lerp(p_reach + Vector3(0.01, 0.02, 0.03), k)
						p_arm.rotation = r_reach
						curl = lerpf(-0.15, -0.95, k)
					else:
						var k: float = _ease((pt - 0.58) / 0.42)
						p_arm.position = p_reach.lerp(p_pull, k)
						p_arm.rotation = r_reach.lerp(r_pull, k)
						curl = lerpf(-0.95, -0.55, k)
					if p_fng and is_instance_valid(p_fng):
						p_fng.rotation.x = curl
	elif weapon_manager and weapon_manager.has_method("get_pickup_hand_rig"):
		var p_rig := weapon_manager.get_pickup_hand_rig() as Node3D
		if p_rig and is_instance_valid(p_rig) and p_rig.visible:
			p_rig.visible = false

	# Анимация ремонта гаечным ключом (караван или текущее оружие)
	_repair_blend = lerpf(_repair_blend, 1.0 if _is_repairing else 0.0, minf(1.0, delta * 12.0))
	var repair_wpn_pos := Vector3.ZERO
	var repair_wpn_rot := Vector3.ZERO
	if _repair_blend > 0.01:
		if _is_repairing:
			_repair_cycle_t = fmod(_repair_cycle_t + delta / REPAIR_CYCLE_DUR, 1.0)
		var ct: float = _repair_cycle_t
		if _repair_anim_kind == "weapon":
			repair_wpn_pos = Vector3(-0.09, -0.04, 0.05) * _repair_blend
			repair_wpn_rot = Vector3(0.16, 0.62, 0.52) * _repair_blend
		else:
			repair_wpn_pos = Vector3(0.06, -0.44, 0.14) * _repair_blend
			repair_wpn_rot = Vector3(-0.62, -0.18, -0.12) * _repair_blend

		if weapon_manager and weapon_manager.has_method("get_repair_tool_rig"):
			var r_rig := weapon_manager.get_repair_tool_rig() as Node3D
			var r_arm := weapon_manager.get_repair_arm_pivot() as Node3D
			if r_rig and is_instance_valid(r_rig) and r_arm and is_instance_valid(r_arm):
				r_rig.visible = true
				var base_p := Vector3(0.18, -0.42, -0.10)
				var work_p := Vector3(0.02, -0.09, -0.34) if _repair_anim_kind == "weapon" else Vector3(0.10, -0.07, -0.38)
				var crank_ang: float = 0.0
				var thrust_z: float = 0.0
				if ct < 0.25:
					var k: float = _ease(ct / 0.25)
					crank_ang = lerpf(-0.15, 0.34, k)
					thrust_z = lerpf(0.02, -0.02, k)
				elif ct < 0.72:
					var k: float = _ease((ct - 0.25) / 0.47)
					crank_ang = lerpf(0.34, -0.78, k)
					thrust_z = -0.03 * sin(k * PI)
				else:
					var k: float = _ease((ct - 0.72) / 0.28)
					crank_ang = lerpf(-0.78, -0.15, k)
					thrust_z = lerpf(0.0, 0.02, k)
				var cur_p: Vector3 = base_p.lerp(work_p + Vector3(0.0, 0.0, thrust_z), _repair_blend)
				r_arm.position = cur_p
				r_arm.rotation = Vector3(-0.18 * _repair_blend, 0.14 * _repair_blend, crank_ang * _repair_blend)
	elif weapon_manager and weapon_manager.has_method("get_repair_tool_rig"):
		var r_rig := weapon_manager.get_repair_tool_rig() as Node3D
		if r_rig and is_instance_valid(r_rig) and r_rig.visible:
			r_rig.visible = false

	var base_pos: Vector3 = hip_pos.lerp(ads_pos, _ads_blend)
	current_weapon.model.position = (
		base_pos
		+ sway_values[0] * ads_scale
		+ bob_values * ads_scale
		+ _recoil_pos
		+ _equip_offset
		+ reload_pos
		+ sprint_pos
		+ machete_pos
		+ grenade_wpn_pos
		+ pickup_wpn_pos
		+ repair_wpn_pos
	)
	current_weapon.model.rotation = (
		sway_values[1] * ads_scale
		+ tilt_values * ads_scale
		+ _recoil_rot
		+ _equip_rot
		+ reload_rot
		+ sprint_rot
		+ machete_rot
		+ grenade_wpn_rot
		+ pickup_wpn_rot
		+ repair_wpn_rot
	)

	# Animate MovingPart, FP_Arm_L, MagPart, ReloadShell strictly relative to cached base transforms!
	if weapon_manager:
		var mp := weapon_manager.get_moving_part(current_weapon)
		if mp and is_instance_valid(mp):
			var mp_base: Vector3 = weapon_manager.get_moving_part_base_pos(current_weapon)
			var mp_base_rot: Vector3 = weapon_manager.get_moving_part_base_rot(current_weapon)
			if w_name == "Pistol":
				mp.position = mp_base + reload_mp_off
				if current_weapon.resources.is_reloading:
					mp.rotation = mp_base_rot + reload_mp_rot
				else:
					mp.rotation.z = lerpf(mp.rotation.z, _revolver_cyl_angle, minf(1.0, delta * 18.0))
			elif w_name == "Chainsaw":
				var vib: float = 0.004 if current_weapon.resources.is_shooting else 0.0008
				mp.position = mp_base + Vector3(sin(Time.get_ticks_msec() * 0.08) * vib, cos(Time.get_ticks_msec() * 0.09) * vib, 0.0)
			elif w_name == "Crossbow":
				mp.visible = current_weapon.resources.is_reloading or current_weapon.resources.total_ammo_in_mag > 0
				mp.position = mp_base + reload_mp_off
				mp.rotation = mp_base_rot + reload_mp_rot
			else:
				var kick_z: float = _moving_part_kick * 0.055
				mp.position = mp_base + Vector3(0.0, 0.0, kick_z) + reload_mp_off
				if w_name == "SniperRifle":
					mp.rotation = mp_base_rot + reload_mp_rot + Vector3(0.0, 0.0, _moving_part_kick * 0.55)
				else:
					mp.rotation = mp_base_rot + reload_mp_rot

		var arm_l := weapon_manager.get_left_arm(current_weapon)
		if arm_l and is_instance_valid(arm_l):
			var arm_l_base: Vector3 = weapon_manager.get_left_arm_base_pos(current_weapon)
			var arm_l_base_r: Vector3 = weapon_manager.get_left_arm_base_rot(current_weapon)
			var pump_follow: Vector3 = Vector3(0.0, 0.0, _moving_part_kick * 0.055) if (w_name == "Shotgun" and not current_weapon.resources.is_reloading) else Vector3.ZERO
			arm_l.position = arm_l_base + reload_arm_l_off + pump_follow
			arm_l.rotation = arm_l_base_r + reload_arm_l_rot

		var mag_p := weapon_manager.get_mag_part(current_weapon)
		if mag_p and is_instance_valid(mag_p):
			var mag_base: Vector3 = weapon_manager.get_mag_part_base_pos(current_weapon)
			var mag_base_r: Vector3 = weapon_manager.get_mag_part_base_rot(current_weapon)
			mag_p.visible = reload_mag_vis if current_weapon.resources.is_reloading else true
			mag_p.position = mag_base + reload_mag_off
			mag_p.rotation = mag_base_r + reload_mag_rot

		var sh_p := weapon_manager.get_reload_shell(current_weapon)
		if sh_p and is_instance_valid(sh_p):
			var sh_base: Vector3 = weapon_manager.get_reload_shell_base_pos(current_weapon)
			var sh_base_r: Vector3 = weapon_manager.get_reload_shell_base_rot(current_weapon)
			sh_p.visible = reload_shell_vis and current_weapon.resources.is_reloading
			sh_p.position = sh_base + reload_shell_off
			sh_p.rotation = sh_base_r + reload_shell_rot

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
		if anim_name == "ShootAnimMachete":
			_machete_slash_dir = -_machete_slash_dir
			_machete_swing_t = 0.0
			return
		var cfg: Dictionary = weapon_manager.get_weapon_config(current_weapon.resources.weapon_name) if weapon_manager else {}
		trigger_shoot_kick(cfg.get("kick_pos", Vector3(0, 0.012, 0.05)), cfg.get("kick_rot", Vector3(0.08, 0.02, 0.02)))
	elif anim_name.begins_with("EquipAnim"):
		_equip_offset = Vector3(0.0, -0.22, 0.10)
		_equip_rot = Vector3(-0.35, 0.15, 0.0)
	elif anim_name.begins_with("UnequipAnim"):
		_equip_offset = Vector3(0.0, -0.18, 0.08)
		_equip_rot = Vector3(-0.28, -0.12, 0.0)
