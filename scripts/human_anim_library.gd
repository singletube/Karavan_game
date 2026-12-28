extends RefCounted
class_name HumanAnimLibrary

# Процедурный генератор дополнительных скелетных анимаций для людей Rocketbox
# поверх существующих клипов (Idle, Idle_Friendly, Walk, Run, Kick).
# Добавляет: Idle_ArmsCrossed, Idle_InspectWatch, Idle_Tinker, Idle_Lookout,
# Idle_WarmHands, Gesture_Wave, Gesture_Talk, Crouch_Idle, Crouch_Walk, Reload_3P.

static var _cached_anims: Dictionary = {}

static func install_on(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	if not anim_player or not skeleton:
		return
	var lib_name := StringName("")
	if not anim_player.has_animation_library(lib_name):
		return
	var lib := anim_player.get_animation_library(lib_name)
	if not lib:
		return

	if _cached_anims.is_empty():
		_build_all_cached(anim_player, skeleton)

	for anim_name: String in _cached_anims.keys():
		if not lib.has_animation(anim_name):
			lib.add_animation(anim_name, _cached_anims[anim_name])

static func _get_skel_path(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> String:
	var root_n := anim_player.get_node_or_null(anim_player.root_node)
	if root_n:
		return str(root_n.get_path_to(skeleton))
	return "Skeleton3D"

static func _find_base_anim(ap: AnimationPlayer, wanted: String) -> Animation:
	if ap.has_animation(wanted):
		return ap.get_animation(wanted)
	var lw := wanted.to_lower()
	for a_name in ap.get_animation_list():
		if String(a_name).to_lower().contains(lw):
			return ap.get_animation(a_name)
	return null

static func _sample_base_rot(base_anim: Animation, skel_path: String, bone_name: String, time_sec: float, fallback: Quaternion) -> Quaternion:
	if not base_anim:
		return fallback
	var full_path := NodePath("%s:%s" % [skel_path, bone_name])
	var tidx := base_anim.find_track(full_path, Animation.TYPE_ROTATION_3D)
	if tidx != -1:
		return base_anim.rotation_track_interpolate(tidx, time_sec).normalized()
	return fallback

static func _sample_base_pos(base_anim: Animation, skel_path: String, bone_name: String, time_sec: float, fallback: Vector3) -> Vector3:
	if not base_anim:
		return fallback
	var full_path := NodePath("%s:%s" % [skel_path, bone_name])
	var tidx := base_anim.find_track(full_path, Animation.TYPE_POSITION_3D)
	if tidx != -1:
		return base_anim.position_track_interpolate(tidx, time_sec)
	return fallback

static func _model_euler_to_local_delta(skeleton: Skeleton3D, bone_idx: int, deg_xyz: Vector3) -> Quaternion:
	var q_m := Quaternion.from_euler(Vector3(deg_to_rad(deg_xyz.x), deg_to_rad(deg_xyz.y), deg_to_rad(deg_xyz.z)))
	if bone_idx < 0:
		return q_m
	var rest_q := skeleton.get_bone_global_rest(bone_idx).basis.get_rotation_quaternion().normalized()
	return (rest_q.inverse() * q_m * rest_q).normalized()

static func _build_offset_clip(
	skeleton: Skeleton3D,
	skel_path: String,
	base_anim: Animation,
	length_sec: float,
	loop_mode: Animation.LoopMode,
	keyframes: Array
) -> Animation:
	var anim := Animation.new()
	anim.length = length_sec
	anim.loop_mode = loop_mode

	var all_bones := {}
	var pos_bone_set := {}
	if base_anim:
		for ti in range(base_anim.get_track_count()):
			var tp := str(base_anim.track_get_path(ti))
			var colon := tp.rfind(":")
			if colon != -1:
				var bn := tp.substr(colon + 1)
				if base_anim.track_get_type(ti) == Animation.TYPE_ROTATION_3D:
					all_bones[bn] = true
				elif base_anim.track_get_type(ti) == Animation.TYPE_POSITION_3D:
					pos_bone_set[bn] = true
	for kf in keyframes:
		for b in (kf.get("rot", {}) as Dictionary).keys():
			all_bones[b] = true
		for b in (kf.get("pos", {}) as Dictionary).keys():
			pos_bone_set[b] = true

	var base_len: float = base_anim.length if base_anim and base_anim.length > 0.01 else 1.0

	for bname: String in all_bones.keys():
		var bi := skeleton.find_bone(bname)
		if bi < 0:
			continue
		var tidx := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tidx, NodePath("%s:%s" % [skel_path, bname]))
		anim.track_set_interpolation_type(tidx, Animation.INTERPOLATION_LINEAR)
		var rest_local := skeleton.get_bone_rest(bi).basis.get_rotation_quaternion().normalized()
		for kf in keyframes:
			var t := float(kf.get("t", 0.0))
			var bt := fmod((t / maxf(0.01, length_sec)) * base_len, base_len)
			var base_q := _sample_base_rot(base_anim, skel_path, bname, bt, rest_local)
			var deg_off: Vector3 = (kf.get("rot", {}) as Dictionary).get(bname, Vector3.ZERO)
			var final_q := base_q
			if deg_off != Vector3.ZERO:
				var dq := _model_euler_to_local_delta(skeleton, bi, deg_off)
				final_q = (base_q * dq).normalized()
			anim.rotation_track_insert_key(tidx, t, final_q)

	for bname: String in pos_bone_set.keys():
		var bi := skeleton.find_bone(bname)
		if bi < 0:
			continue
		var tidx := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(tidx, NodePath("%s:%s" % [skel_path, bname]))
		anim.track_set_interpolation_type(tidx, Animation.INTERPOLATION_LINEAR)
		var rest_pos := skeleton.get_bone_rest(bi).origin
		for kf in keyframes:
			var t := float(kf.get("t", 0.0))
			var bt := fmod((t / maxf(0.01, length_sec)) * base_len, base_len)
			var base_p := _sample_base_pos(base_anim, skel_path, bname, bt, rest_pos)
			var p_off: Vector3 = (kf.get("pos", {}) as Dictionary).get(bname, Vector3.ZERO)
			anim.position_track_insert_key(tidx, t, base_p + p_off)

	return anim

static func _build_all_cached(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var skel_path := _get_skel_path(anim_player, skeleton)
	var idle_anim := _find_base_anim(anim_player, "Idle")
	var walk_anim := _find_base_anim(anim_player, "Walk")

	# 1. Idle_ArmsCrossed (3.6s loop) — уверенная стойка со скрещёнными руками
	var crossed := {
		"Bip01 L UpperArm": Vector3(-24, 18, -14),
		"Bip01 L Forearm": Vector3(-68, 42, 12),
		"Bip01 R UpperArm": Vector3(-24, -18, 14),
		"Bip01 R Forearm": Vector3(-68, -42, -12),
	}
	_cached_anims["Idle_ArmsCrossed"] = _build_offset_clip(skeleton, skel_path, idle_anim, 3.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": crossed},
		{"t": 1.8, "rot": {
			"Bip01 L UpperArm": Vector3(-26, 18, -14), "Bip01 L Forearm": Vector3(-70, 42, 12),
			"Bip01 R UpperArm": Vector3(-26, -18, 14), "Bip01 R Forearm": Vector3(-70, -42, -12),
			"Bip01 Spine1": Vector3(-2, 4, 0), "Bip01 Head": Vector3(3, 8, 0),
		}},
		{"t": 3.6, "rot": crossed},
	])

	# 2. Idle_InspectWatch (3.2s loop) — взгляд на запястье / датчик
	_cached_anims["Idle_InspectWatch"] = _build_offset_clip(skeleton, skel_path, idle_anim, 3.2, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {}},
		{"t": 0.7, "rot": {"Bip01 L UpperArm": Vector3(-38, 16, -8), "Bip01 L Forearm": Vector3(-76, 36, 10), "Bip01 Head": Vector3(18, -16, 0), "Bip01 Spine1": Vector3(4, -6, 0)}},
		{"t": 2.2, "rot": {"Bip01 L UpperArm": Vector3(-36, 16, -8), "Bip01 L Forearm": Vector3(-78, 34, 10), "Bip01 Head": Vector3(20, -14, 0), "Bip01 Spine1": Vector3(5, -6, 0)}},
		{"t": 3.2, "rot": {}},
	])

	# 3. Idle_Tinker (2.6s loop) — оружейник чинит/подкручивает деталь перед собой
	_cached_anims["Idle_Tinker"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 Spine1": Vector3(8, 0, 0), "Bip01 Head": Vector3(16, 0, 0), "Bip01 L UpperArm": Vector3(-34, 14, -8), "Bip01 L Forearm": Vector3(-60, 20, 0), "Bip01 R UpperArm": Vector3(-34, -14, 8), "Bip01 R Forearm": Vector3(-58, -20, 0)}},
		{"t": 0.65, "rot": {"Bip01 Spine1": Vector3(10, -4, 0), "Bip01 Head": Vector3(18, -4, 0), "Bip01 L UpperArm": Vector3(-34, 14, -8), "Bip01 L Forearm": Vector3(-62, 22, 0), "Bip01 R UpperArm": Vector3(-42, -12, 12), "Bip01 R Forearm": Vector3(-74, -24, 0)}},
		{"t": 1.30, "rot": {"Bip01 Spine1": Vector3(8, 4, 0), "Bip01 Head": Vector3(16, 4, 0), "Bip01 L UpperArm": Vector3(-36, 16, -8), "Bip01 L Forearm": Vector3(-64, 20, 0), "Bip01 R UpperArm": Vector3(-32, -16, 8), "Bip01 R Forearm": Vector3(-52, -18, 0)}},
		{"t": 1.95, "rot": {"Bip01 Spine1": Vector3(10, -3, 0), "Bip01 Head": Vector3(18, -3, 0), "Bip01 L UpperArm": Vector3(-34, 14, -8), "Bip01 L Forearm": Vector3(-62, 22, 0), "Bip01 R UpperArm": Vector3(-40, -12, 10), "Bip01 R Forearm": Vector3(-70, -22, 0)}},
		{"t": 2.60, "rot": {"Bip01 Spine1": Vector3(8, 0, 0), "Bip01 Head": Vector3(16, 0, 0), "Bip01 L UpperArm": Vector3(-34, 14, -8), "Bip01 L Forearm": Vector3(-60, 20, 0), "Bip01 R UpperArm": Vector3(-34, -14, 8), "Bip01 R Forearm": Vector3(-58, -20, 0)}},
	])

	# 4. Idle_Lookout (3.6s loop) — ладонь козырьком, высматривает горизонт пустыни
	_cached_anims["Idle_Lookout"] = _build_offset_clip(skeleton, skel_path, idle_anim, 3.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {}},
		{"t": 0.75, "rot": {"Bip01 R UpperArm": Vector3(-78, -22, 32), "Bip01 R Forearm": Vector3(-96, -24, -14), "Bip01 Head": Vector3(-6, 16, 0), "Bip01 Spine1": Vector3(-2, 8, 0)}},
		{"t": 2.30, "rot": {"Bip01 R UpperArm": Vector3(-78, -22, 32), "Bip01 R Forearm": Vector3(-96, -24, -14), "Bip01 Head": Vector3(-6, -18, 0), "Bip01 Spine1": Vector3(-2, -8, 0)}},
		{"t": 3.6, "rot": {}},
	])

	# 5. Idle_WarmHands (2.8s loop) — путник греет / потирает руки перед собой
	_cached_anims["Idle_WarmHands"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.8, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 L UpperArm": Vector3(-32, 16, -6), "Bip01 L Forearm": Vector3(-62, 24, 0), "Bip01 R UpperArm": Vector3(-32, -16, 6), "Bip01 R Forearm": Vector3(-62, -24, 0), "Bip01 Spine1": Vector3(6, 0, 0)}},
		{"t": 0.70, "rot": {"Bip01 L UpperArm": Vector3(-36, 18, -6), "Bip01 L Forearm": Vector3(-68, 26, 0), "Bip01 R UpperArm": Vector3(-28, -14, 6), "Bip01 R Forearm": Vector3(-56, -22, 0), "Bip01 Spine1": Vector3(8, 3, 0)}},
		{"t": 1.40, "rot": {"Bip01 L UpperArm": Vector3(-28, 14, -6), "Bip01 L Forearm": Vector3(-56, 22, 0), "Bip01 R UpperArm": Vector3(-36, -18, 6), "Bip01 R Forearm": Vector3(-68, -26, 0), "Bip01 Spine1": Vector3(8, -3, 0)}},
		{"t": 2.10, "rot": {"Bip01 L UpperArm": Vector3(-35, 17, -6), "Bip01 L Forearm": Vector3(-66, 25, 0), "Bip01 R UpperArm": Vector3(-30, -15, 6), "Bip01 R Forearm": Vector3(-58, -23, 0), "Bip01 Spine1": Vector3(6, 2, 0)}},
		{"t": 2.80, "rot": {"Bip01 L UpperArm": Vector3(-32, 16, -6), "Bip01 L Forearm": Vector3(-62, 24, 0), "Bip01 R UpperArm": Vector3(-32, -16, 6), "Bip01 R Forearm": Vector3(-62, -24, 0), "Bip01 Spine1": Vector3(6, 0, 0)}},
	])

	# 6. Gesture_Wave (1.5s one-shot) — приветственный взмах правой рукой
	_cached_anims["Gesture_Wave"] = _build_offset_clip(skeleton, skel_path, idle_anim, 1.5, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.35, "rot": {"Bip01 R UpperArm": Vector3(-86, -20, 48), "Bip01 R Forearm": Vector3(-64, 0, -18), "Bip01 Head": Vector3(-4, 6, 0)}},
		{"t": 0.65, "rot": {"Bip01 R UpperArm": Vector3(-88, -14, 62), "Bip01 R Forearm": Vector3(-52, 0, -28), "Bip01 Head": Vector3(-4, -4, 0)}},
		{"t": 0.95, "rot": {"Bip01 R UpperArm": Vector3(-86, -22, 42), "Bip01 R Forearm": Vector3(-68, 0, -12), "Bip01 Head": Vector3(-2, 4, 0)}},
		{"t": 1.5, "rot": {}},
	])

	# 7. Gesture_Talk (2.6s loop) — живая жестикуляция в диалоге
	_cached_anims["Gesture_Talk"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 L UpperArm": Vector3(-22, 10, -8), "Bip01 L Forearm": Vector3(-44, 14, 0), "Bip01 R UpperArm": Vector3(-26, -12, 8), "Bip01 R Forearm": Vector3(-48, -16, 0)}},
		{"t": 0.65, "rot": {"Bip01 Spine1": Vector3(4, 5, 0), "Bip01 Head": Vector3(5, 8, 0), "Bip01 L UpperArm": Vector3(-34, 18, -14), "Bip01 L Forearm": Vector3(-64, 22, 0), "Bip01 R UpperArm": Vector3(-20, -10, 6), "Bip01 R Forearm": Vector3(-36, -12, 0)}},
		{"t": 1.30, "rot": {"Bip01 Spine1": Vector3(3, -5, 0), "Bip01 Head": Vector3(-3, -6, 0), "Bip01 L UpperArm": Vector3(-20, 10, -6), "Bip01 L Forearm": Vector3(-38, 12, 0), "Bip01 R UpperArm": Vector3(-40, -20, 16), "Bip01 R Forearm": Vector3(-68, -24, 0)}},
		{"t": 1.95, "rot": {"Bip01 Spine1": Vector3(6, 2, 0), "Bip01 Head": Vector3(6, 4, 0), "Bip01 L UpperArm": Vector3(-30, 16, -12), "Bip01 L Forearm": Vector3(-56, 18, 0), "Bip01 R UpperArm": Vector3(-30, -16, 12), "Bip01 R Forearm": Vector3(-56, -18, 0)}},
		{"t": 2.60, "rot": {"Bip01 L UpperArm": Vector3(-22, 10, -8), "Bip01 L Forearm": Vector3(-44, 14, 0), "Bip01 R UpperArm": Vector3(-26, -12, 8), "Bip01 R Forearm": Vector3(-48, -16, 0)}},
	])

	# 8. Crouch_Idle (2.0s loop) — тактический присед с согнутыми коленями (для 3-го лица игрока)
	var crouch_legs := {
		"Bip01 Pelvis": Vector3(10, 0, 0),
		"Bip01 Spine": Vector3(8, 0, 0),
		"Bip01 Spine1": Vector3(8, 0, 0),
		"Bip01 Head": Vector3(-12, 0, 0),
		"Bip01 L Thigh": Vector3(-48, 0, 0),
		"Bip01 L Calf": Vector3(76, 0, 0),
		"Bip01 L Foot": Vector3(-28, 0, 0),
		"Bip01 R Thigh": Vector3(-42, 0, 0),
		"Bip01 R Calf": Vector3(70, 0, 0),
		"Bip01 R Foot": Vector3(-28, 0, 0),
	}
	_cached_anims["Crouch_Idle"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.0, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": crouch_legs, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.26, 0.0)}},
		{"t": 1.0, "rot": crouch_legs, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.275, 0.0)}},
		{"t": 2.0, "rot": crouch_legs, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.26, 0.0)}},
	])

	# 9. Crouch_Walk (1.2s loop) — движение в приседе поверх Walk
	var w_len := walk_anim.length if walk_anim else 1.33
	_cached_anims["Crouch_Walk"] = _build_offset_clip(skeleton, skel_path, walk_anim, w_len, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 Spine": Vector3(10, 0, 0), "Bip01 Spine1": Vector3(10, 0, 0), "Bip01 Head": Vector3(-14, 0, 0), "Bip01 L Thigh": Vector3(-34, 0, 0), "Bip01 L Calf": Vector3(54, 0, 0), "Bip01 R Thigh": Vector3(-34, 0, 0), "Bip01 R Calf": Vector3(54, 0, 0)}, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.24, 0.0)}},
		{"t": w_len * 0.5, "rot": {"Bip01 Spine": Vector3(12, 0, 0), "Bip01 Spine1": Vector3(12, 0, 0), "Bip01 Head": Vector3(-16, 0, 0), "Bip01 L Thigh": Vector3(-36, 0, 0), "Bip01 L Calf": Vector3(58, 0, 0), "Bip01 R Thigh": Vector3(-36, 0, 0), "Bip01 R Calf": Vector3(58, 0, 0)}, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.26, 0.0)}},
		{"t": w_len, "rot": {"Bip01 Spine": Vector3(10, 0, 0), "Bip01 Spine1": Vector3(10, 0, 0), "Bip01 Head": Vector3(-14, 0, 0), "Bip01 L Thigh": Vector3(-34, 0, 0), "Bip01 L Calf": Vector3(54, 0, 0), "Bip01 R Thigh": Vector3(-34, 0, 0), "Bip01 R Calf": Vector3(54, 0, 0)}, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.24, 0.0)}},
	])

	# 10. Reload_3P (1.25s one-shot) — перезарядка от 3-го лица для PlayerModel3D
	_cached_anims["Reload_3P"] = _build_offset_clip(skeleton, skel_path, idle_anim, 1.25, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.30, "rot": {"Bip01 R UpperArm": Vector3(-28, -14, 14), "Bip01 R Forearm": Vector3(-48, 0, 0), "Bip01 L UpperArm": Vector3(-18, 12, -16), "Bip01 L Forearm": Vector3(-32, 0, 0), "Bip01 Head": Vector3(12, 0, 0)}},
		{"t": 0.72, "rot": {"Bip01 R UpperArm": Vector3(-34, -18, 14), "Bip01 R Forearm": Vector3(-56, 0, 0), "Bip01 L UpperArm": Vector3(-42, 16, -8), "Bip01 L Forearm": Vector3(-72, 22, 0), "Bip01 Head": Vector3(10, 0, 0)}},
		{"t": 1.25, "rot": {}},
	])
