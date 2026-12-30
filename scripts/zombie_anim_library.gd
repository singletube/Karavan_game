extends RefCounted
class_name ZombieAnimLibrary

# Процедурный генератор дополнительных скелетных анимаций для ZombieRig
# поверх существующих базовых клипов (Idle, Walk, Run, Attack, Hit, Death, Roar).
# Анимации строятся и кэшируются один раз на процесс, затем регистрируются в AnimationPlayer.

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
	# keyframes: Array of { "t": float, "rot": {bone: Vector3_deg}, "pos": {bone: Vector3_m} }
	var anim := Animation.new()
	anim.length = length_sec
	anim.loop_mode = loop_mode

	var bone_set := {}
	var pos_bone_set := {}
	for kf in keyframes:
		var r_dict: Dictionary = kf.get("rot", {})
		for b in r_dict.keys():
			bone_set[b] = true
		var p_dict: Dictionary = kf.get("pos", {})
		for b in p_dict.keys():
			pos_bone_set[b] = true

	# Include all base bones from base_anim so legs/hips stay properly posed
	var all_bones := {}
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
	for b in bone_set.keys():
		all_bones[b] = true

	var base_len: float = base_anim.length if base_anim and base_anim.length > 0.01 else 1.0
	var sample_count: int = maxi(14, int(round(length_sec * 16.0)))
	var kf_sorted: Array = keyframes.duplicate()
	kf_sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("t", 0.0)) < float(b.get("t", 0.0))
	)

	var sample_times: Array[float] = []
	for si in range(sample_count + 1):
		sample_times.append((float(si) / float(sample_count)) * length_sec)

	var _interp_dict_vec3 := func(key: String, bname: String, t_sec: float) -> Vector3:
		if kf_sorted.is_empty():
			return Vector3.ZERO
		if t_sec <= float(kf_sorted[0].get("t", 0.0)):
			return (kf_sorted[0].get(key, {}) as Dictionary).get(bname, Vector3.ZERO)
		for idx in range(kf_sorted.size() - 1):
			var t0: float = float(kf_sorted[idx].get("t", 0.0))
			var t1: float = float(kf_sorted[idx + 1].get("t", 0.0))
			if t_sec <= t1:
				var span: float = maxf(0.0001, t1 - t0)
				var alpha: float = clampf((t_sec - t0) / span, 0.0, 1.0)
				var v0: Vector3 = (kf_sorted[idx].get(key, {}) as Dictionary).get(bname, Vector3.ZERO)
				var v1: Vector3 = (kf_sorted[idx + 1].get(key, {}) as Dictionary).get(bname, Vector3.ZERO)
				return v0.lerp(v1, alpha)
		return (kf_sorted[-1].get(key, {}) as Dictionary).get(bname, Vector3.ZERO)

	for bname: String in all_bones.keys():
		var bi := skeleton.find_bone(bname)
		if bi < 0:
			continue
		var tidx := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tidx, NodePath("%s:%s" % [skel_path, bname]))
		anim.track_set_interpolation_type(tidx, Animation.INTERPOLATION_LINEAR)
		var rest_local := skeleton.get_bone_rest(bi).basis.get_rotation_quaternion().normalized()
		for t in sample_times:
			var bt := fmod((t / maxf(0.01, length_sec)) * base_len, base_len)
			var base_q := _sample_base_rot(base_anim, skel_path, bname, bt, rest_local)
			var deg_off: Vector3 = _interp_dict_vec3.call("rot", bname, t)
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
		for t in sample_times:
			var bt := fmod((t / maxf(0.01, length_sec)) * base_len, base_len)
			var base_p := _sample_base_pos(base_anim, skel_path, bname, bt, rest_pos)
			var p_off: Vector3 = _interp_dict_vec3.call("pos", bname, t)
			anim.position_track_insert_key(tidx, t, base_p + p_off)

	return anim

static func _build_all_cached(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var skel_path := _get_skel_path(anim_player, skeleton)
	var idle_anim := anim_player.get_animation("Idle") if anim_player.has_animation("Idle") else null
	var walk_anim := anim_player.get_animation("Walk") if anim_player.has_animation("Walk") else null
	var run_anim := anim_player.get_animation("Run") if anim_player.has_animation("Run") else walk_anim
	var atk_anim := anim_player.get_animation("Attack") if anim_player.has_animation("Attack") else idle_anim
	var hit_anim := anim_player.get_animation("Hit") if anim_player.has_animation("Hit") else idle_anim

	# 1. Idle_Twitch (2.2s loop) — кибер-спазм головы и левой руки
	_cached_anims["Idle_Twitch"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.2, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {}},
		{"t": 0.55, "rot": {"Head": Vector3(-8, 12, -16), "Jaw": Vector3(14, 0, 0), "UpperArm.L": Vector3(-12, 0, -10)}},
		{"t": 0.68, "rot": {"Head": Vector3(10, -24, 22), "Jaw": Vector3(24, 0, 0), "UpperArm.L": Vector3(18, 8, 10), "Forearm.L": Vector3(-22, 0, 0)}},
		{"t": 0.85, "rot": {"Head": Vector3(-4, 14, -8), "Jaw": Vector3(6, 0, 0)}},
		{"t": 1.55, "rot": {"Chest": Vector3(5, -6, 0), "Head": Vector3(6, -12, 10)}},
		{"t": 2.2, "rot": {}},
	])

	# 2. Idle_Scan (2.8s loop) — радарный обзор по сторонам
	_cached_anims["Idle_Scan"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.8, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {}},
		{"t": 0.70, "rot": {"Spine": Vector3(4, 14, 0), "Chest": Vector3(2, 16, 4), "Head": Vector3(-6, 28, 6)}},
		{"t": 1.40, "rot": {"Spine": Vector3(2, 0, 0), "Head": Vector3(-2, 0, 0)}},
		{"t": 2.10, "rot": {"Spine": Vector3(4, -14, 0), "Chest": Vector3(2, -16, -4), "Head": Vector3(-6, -28, -6)}},
		{"t": 2.8, "rot": {}},
	])

	# 3. Dormant_Slump (2.4s loop) — разряженный спящий киборг
	var slump_pose := {
		"Spine": Vector3(26, 0, 0),
		"Chest": Vector3(22, 0, 4),
		"Neck": Vector3(18, 0, 0),
		"Head": Vector3(28, -6, 12),
		"UpperArm.L": Vector3(18, 0, 12),
		"Forearm.L": Vector3(-18, 0, 0),
		"UpperArm.R": Vector3(16, 0, -12),
		"Forearm.R": Vector3(-16, 0, 0),
	}
	_cached_anims["Dormant_Slump"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.4, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": slump_pose, "pos": {"Hips": Vector3(0.0, -0.06, 0.0)}},
		{"t": 1.2, "rot": {
			"Spine": Vector3(28, 0, 2), "Chest": Vector3(24, 0, 6), "Neck": Vector3(20, 0, 0),
			"Head": Vector3(31, 4, 14), "UpperArm.L": Vector3(20, 0, 12), "Forearm.L": Vector3(-18, 0, 0),
			"UpperArm.R": Vector3(18, 0, -12), "Forearm.R": Vector3(-16, 0, 0),
		}, "pos": {"Hips": Vector3(0.0, -0.07, 0.0)}},
		{"t": 2.4, "rot": slump_pose, "pos": {"Hips": Vector3(0.0, -0.06, 0.0)}},
	])

	# 4. WakeUp_Stand (0.95s one-shot) — рывок из спячки вверх с рыком
	_cached_anims["WakeUp_Stand"] = _build_offset_clip(skeleton, skel_path, idle_anim, 0.95, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": slump_pose, "pos": {"Hips": Vector3(0.0, -0.06, 0.0)}},
		{"t": 0.35, "rot": {"Spine": Vector3(12, 0, -8), "Chest": Vector3(8, 0, -6), "Head": Vector3(-14, 0, -10), "UpperArm.L": Vector3(-25, 0, -18), "UpperArm.R": Vector3(-25, 0, 18)}},
		{"t": 0.62, "rot": {"Spine": Vector3(-14, 0, 0), "Chest": Vector3(-16, 0, 0), "Head": Vector3(-26, 0, 0), "Jaw": Vector3(26, 0, 0), "UpperArm.L": Vector3(-36, 18, -28), "UpperArm.R": Vector3(-36, -18, 28)}},
		{"t": 0.95, "rot": {}},
	])

	# 5. Walk_Limp (1.2s loop) — хромающая асимметричная походка
	var w_len := walk_anim.length if walk_anim else 1.2
	_cached_anims["Walk_Limp"] = _build_offset_clip(skeleton, skel_path, walk_anim, w_len, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Hips": Vector3(4, 0, -9), "Spine": Vector3(10, 0, 10), "Chest": Vector3(8, -6, 8), "Head": Vector3(0, 6, -12), "Thigh.R": Vector3(-10, 0, 0), "Shin.R": Vector3(14, 0, 0)}},
		{"t": w_len * 0.5, "rot": {"Hips": Vector3(8, 0, -14), "Spine": Vector3(14, 0, 15), "Chest": Vector3(10, -8, 12), "Head": Vector3(4, 8, -15), "Thigh.R": Vector3(-14, 0, 0), "Shin.R": Vector3(18, 0, 0)}, "pos": {"Hips": Vector3(0.0, -0.04, 0.0)}},
		{"t": w_len, "rot": {"Hips": Vector3(4, 0, -9), "Spine": Vector3(10, 0, 10), "Chest": Vector3(8, -6, 8), "Head": Vector3(0, 6, -12), "Thigh.R": Vector3(-10, 0, 0), "Shin.R": Vector3(14, 0, 0)}},
	])

	# 6. Walk_Hunched (1.2s loop) — низкая хищная стойка с вытянутыми когтями
	_cached_anims["Walk_Hunched"] = _build_offset_clip(skeleton, skel_path, walk_anim, w_len, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Spine": Vector3(22, 0, 0), "Chest": Vector3(18, 0, 0), "Head": Vector3(-24, 0, 0), "UpperArm.L": Vector3(-28, 0, -8), "Forearm.L": Vector3(-25, 0, 0), "UpperArm.R": Vector3(-28, 0, 8), "Forearm.R": Vector3(-25, 0, 0)}, "pos": {"Hips": Vector3(0.0, -0.05, 0.0)}},
		{"t": w_len * 0.5, "rot": {"Spine": Vector3(24, 0, 4), "Chest": Vector3(20, 0, -4), "Head": Vector3(-26, 0, 0), "UpperArm.L": Vector3(-32, 0, -10), "Forearm.L": Vector3(-28, 0, 0), "UpperArm.R": Vector3(-26, 0, 10), "Forearm.R": Vector3(-22, 0, 0)}, "pos": {"Hips": Vector3(0.0, -0.06, 0.0)}},
		{"t": w_len, "rot": {"Spine": Vector3(22, 0, 0), "Chest": Vector3(18, 0, 0), "Head": Vector3(-24, 0, 0), "UpperArm.L": Vector3(-28, 0, -8), "Forearm.L": Vector3(-25, 0, 0), "UpperArm.R": Vector3(-28, 0, 8), "Forearm.R": Vector3(-25, 0, 0)}, "pos": {"Hips": Vector3(0.0, -0.05, 0.0)}},
	])

	# 7. Attack_RightSwipe (0.78s one-shot) — быстрый боковой удар правой рукой
	_cached_anims["Attack_RightSwipe"] = _build_offset_clip(skeleton, skel_path, idle_anim, 0.78, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.22, "rot": {"Spine": Vector3(-6, -18, 0), "Chest": Vector3(-8, -24, 0), "UpperArm.R": Vector3(-32, -38, 42), "Forearm.R": Vector3(-42, 0, 0), "Jaw": Vector3(18, 0, 0)}},
		{"t": 0.42, "rot": {"Spine": Vector3(18, 28, 0), "Chest": Vector3(20, 34, 0), "UpperArm.R": Vector3(-68, 36, -16), "Forearm.R": Vector3(-18, 0, 0), "Head": Vector3(-10, 16, 0), "Jaw": Vector3(24, 0, 0)}},
		{"t": 0.78, "rot": {}},
	])

	# 8. Attack_DoubleSlam (0.98s one-shot) — тяжёлый двуручный удар сверху (Brute / Juggernaut)
	_cached_anims["Attack_DoubleSlam"] = _build_offset_clip(skeleton, skel_path, idle_anim, 0.98, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.30, "rot": {"Spine": Vector3(-18, 0, 0), "Chest": Vector3(-20, 0, 0), "Head": Vector3(-22, 0, 0), "Jaw": Vector3(26, 0, 0), "UpperArm.L": Vector3(-115, 16, -24), "Forearm.L": Vector3(-28, 0, 0), "UpperArm.R": Vector3(-115, -16, 24), "Forearm.R": Vector3(-28, 0, 0)}, "pos": {"Hips": Vector3(0.0, 0.04, 0.0)}},
		{"t": 0.56, "rot": {"Spine": Vector3(32, 0, 0), "Chest": Vector3(30, 0, 0), "Head": Vector3(12, 0, 0), "UpperArm.L": Vector3(-28, -14, 16), "Forearm.L": Vector3(-14, 0, 0), "UpperArm.R": Vector3(-28, 14, -16), "Forearm.R": Vector3(-14, 0, 0)}, "pos": {"Hips": Vector3(0.0, -0.09, 0.0)}},
		{"t": 0.98, "rot": {}},
	])

	# 9. Attack_BiteLunge (0.72s one-shot) — бросок челюстями вперёд (Runner / Crawler)
	_cached_anims["Attack_BiteLunge"] = _build_offset_clip(skeleton, skel_path, atk_anim if atk_anim else idle_anim, 0.72, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.24, "rot": {"Spine": Vector3(16, 0, 0), "Chest": Vector3(18, 0, 0), "Head": Vector3(-28, 0, 0), "Jaw": Vector3(34, 0, 0), "UpperArm.L": Vector3(-20, 32, -32), "UpperArm.R": Vector3(-20, -32, 32)}},
		{"t": 0.44, "rot": {"Spine": Vector3(24, 0, 0), "Chest": Vector3(22, 0, 0), "Head": Vector3(10, 0, 0), "Jaw": Vector3(-4, 0, 0)}},
		{"t": 0.72, "rot": {}},
	])

	# 10. Attack_Spit (0.85s one-shot) — заброс назад и плевок кислотой (Spitter)
	_cached_anims["Attack_Spit"] = _build_offset_clip(skeleton, skel_path, idle_anim, 0.85, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.28, "rot": {"Spine": Vector3(-18, 0, 0), "Chest": Vector3(-22, 0, 0), "Head": Vector3(-34, 0, 0), "Jaw": Vector3(26, 0, 0), "UpperArm.L": Vector3(-18, 22, -22), "UpperArm.R": Vector3(-18, -22, 22)}},
		{"t": 0.50, "rot": {"Spine": Vector3(24, 0, 0), "Chest": Vector3(24, 0, 0), "Head": Vector3(14, 0, 0), "Jaw": Vector3(30, 0, 0)}},
		{"t": 0.85, "rot": {}},
	])

	# 11. Hit_Left / Hit_Right (0.55s one-shot) — направленный отброс корпуса
	_cached_anims["Hit_Left"] = _build_offset_clip(skeleton, skel_path, hit_anim, 0.55, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.18, "rot": {"Spine": Vector3(-12, 18, -16), "Chest": Vector3(-16, 22, -18), "Head": Vector3(-20, 26, -18), "UpperArm.L": Vector3(-32, 24, -28)}},
		{"t": 0.55, "rot": {}},
	])
	_cached_anims["Hit_Right"] = _build_offset_clip(skeleton, skel_path, hit_anim, 0.55, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.18, "rot": {"Spine": Vector3(-12, -18, 16), "Chest": Vector3(-16, -22, 18), "Head": Vector3(-20, -26, 18), "UpperArm.R": Vector3(-32, -24, 28)}},
		{"t": 0.55, "rot": {}},
	])

	# 12. Buried_Idle (2.2s loop) — полузакопанный спящий в песке киборг
	var buried_pose := {
		"Spine": Vector3(22, 0, 0),
		"Chest": Vector3(18, 0, 2),
		"Neck": Vector3(14, 0, 0),
		"Head": Vector3(24, -4, 8),
		"UpperArm.L": Vector3(-38, 14, -22),
		"Forearm.L": Vector3(-26, 0, 0),
		"UpperArm.R": Vector3(-36, -14, 22),
		"Forearm.R": Vector3(-26, 0, 0),
	}
	_cached_anims["Buried_Idle"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.2, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": buried_pose},
		{"t": 1.1, "rot": {
			"Spine": Vector3(24, 2, 2), "Chest": Vector3(20, 2, 4), "Neck": Vector3(16, 0, 0),
			"Head": Vector3(27, 6, 10), "UpperArm.L": Vector3(-42, 16, -24), "Forearm.L": Vector3(-28, 0, 0),
			"UpperArm.R": Vector3(-38, -16, 24), "Forearm.R": Vector3(-28, 0, 0),
		}},
		{"t": 2.2, "rot": buried_pose},
	])

	# 13. Emerge_From_Sand (1.05s one-shot) — яростный подъём из-под песка
	_cached_anims["Emerge_From_Sand"] = _build_offset_clip(skeleton, skel_path, idle_anim, 1.05, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": buried_pose, "pos": {"Hips": Vector3(0.0, -0.08, 0.0)}},
		{"t": 0.34, "rot": {"Spine": Vector3(10, -8, 0), "Chest": Vector3(12, -10, 0), "Head": Vector3(-12, 0, -8), "UpperArm.L": Vector3(-68, 26, -34), "Forearm.L": Vector3(-14, 0, 0), "UpperArm.R": Vector3(-64, -26, 34), "Forearm.R": Vector3(-14, 0, 0)}},
		{"t": 0.68, "rot": {"Spine": Vector3(-18, 0, 0), "Chest": Vector3(-20, 0, 0), "Head": Vector3(-30, 0, 0), "Jaw": Vector3(32, 0, 0), "UpperArm.L": Vector3(-42, 30, -36), "UpperArm.R": Vector3(-42, -30, 36)}},
		{"t": 1.05, "rot": {}},
	])

	# 14. Attack_RifleFire (0.72s one-shot) — стрельба очередью из автомата с отдачей
	var aim_rifle := {
		"Spine": Vector3(6, -16, 0),
		"Chest": Vector3(4, -22, 0),
		"Head": Vector3(-4, 18, 0),
		"UpperArm.R": Vector3(-76, 10, -8),
		"Forearm.R": Vector3(-22, 0, 0),
		"UpperArm.L": Vector3(-48, -32, 16),
		"Forearm.L": Vector3(-64, 0, 0),
	}
	_cached_anims["Attack_RifleFire"] = _build_offset_clip(skeleton, skel_path, idle_anim, 0.72, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": aim_rifle},
		{"t": 0.14, "rot": {"Spine": Vector3(2, -16, 0), "Chest": Vector3(-2, -22, 0), "Head": Vector3(-8, 18, 0), "UpperArm.R": Vector3(-86, 10, -8), "Forearm.R": Vector3(-26, 0, 0), "UpperArm.L": Vector3(-54, -32, 16), "Forearm.L": Vector3(-66, 0, 0)}},
		{"t": 0.28, "rot": aim_rifle},
		{"t": 0.40, "rot": {"Spine": Vector3(1, -16, 0), "Chest": Vector3(-3, -22, 0), "Head": Vector3(-8, 18, 0), "UpperArm.R": Vector3(-88, 10, -8), "Forearm.R": Vector3(-28, 0, 0), "UpperArm.L": Vector3(-55, -32, 16), "Forearm.L": Vector3(-66, 0, 0)}},
		{"t": 0.56, "rot": {"Spine": Vector3(2, -16, 0), "Chest": Vector3(-2, -22, 0), "Head": Vector3(-8, 18, 0), "UpperArm.R": Vector3(-86, 10, -8), "Forearm.R": Vector3(-25, 0, 0), "UpperArm.L": Vector3(-52, -32, 16), "Forearm.L": Vector3(-64, 0, 0)}},
		{"t": 0.72, "rot": aim_rifle},
	])

	# 15. Attack_LaserFire (1.05s one-shot) — прицеливание и мощный импульсный выстрел лазером
	var aim_laser := {
		"Spine": Vector3(8, -18, 0),
		"Chest": Vector3(6, -24, 0),
		"Head": Vector3(-4, 20, 0),
		"UpperArm.R": Vector3(-78, 12, -10),
		"Forearm.R": Vector3(-20, 0, 0),
		"UpperArm.L": Vector3(-44, -26, 18),
		"Forearm.L": Vector3(-58, 0, 0),
	}
	_cached_anims["Attack_LaserFire"] = _build_offset_clip(skeleton, skel_path, idle_anim, 1.05, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": aim_laser},
		{"t": 0.52, "rot": aim_laser},
		{"t": 0.66, "rot": {"Spine": Vector3(-8, -16, 0), "Chest": Vector3(-12, -20, 0), "Head": Vector3(-14, 18, 0), "UpperArm.R": Vector3(-96, 12, -10), "Forearm.R": Vector3(-34, 0, 0), "UpperArm.L": Vector3(-58, -26, 18), "Forearm.L": Vector3(-68, 0, 0)}},
		{"t": 1.05, "rot": aim_laser},
	])

	# 16. Walk_Stagger (loop) — шаткая перекошенная походка повреждённого киборга
	_cached_anims["Walk_Stagger"] = _build_offset_clip(skeleton, skel_path, walk_anim, w_len, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Spine": Vector3(12, 8, -12), "Chest": Vector3(14, 10, -14), "Head": Vector3(10, -14, 18), "UpperArm.L": Vector3(12, 0, 14), "UpperArm.R": Vector3(-26, 0, -12)}},
		{"t": w_len * 0.5, "rot": {"Spine": Vector3(18, -10, 12), "Chest": Vector3(18, -12, 14), "Head": Vector3(14, 14, -16), "UpperArm.L": Vector3(-22, 0, 16), "UpperArm.R": Vector3(10, 0, -14)}, "pos": {"Hips": Vector3(0.0, -0.05, 0.0)}},
		{"t": w_len, "rot": {"Spine": Vector3(12, 8, -12), "Chest": Vector3(14, 10, -14), "Head": Vector3(10, -14, 18), "UpperArm.L": Vector3(12, 0, 14), "UpperArm.R": Vector3(-26, 0, -12)}},
	])

	# 17. Run_Berserk (loop) — бешеный рывок с разинутой пастью и размахом рук
	var r_len := run_anim.length if run_anim else 0.85
	_cached_anims["Run_Berserk"] = _build_offset_clip(skeleton, skel_path, run_anim if run_anim else walk_anim, r_len, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Spine": Vector3(24, 0, 0), "Chest": Vector3(20, 8, 0), "Head": Vector3(-26, 0, 0), "Jaw": Vector3(28, 0, 0), "UpperArm.L": Vector3(-42, 22, -26), "UpperArm.R": Vector3(-16, -24, 24)}},
		{"t": r_len * 0.5, "rot": {"Spine": Vector3(26, 0, 0), "Chest": Vector3(22, -8, 0), "Head": Vector3(-28, 0, 0), "Jaw": Vector3(32, 0, 0), "UpperArm.L": Vector3(-16, 24, -24), "UpperArm.R": Vector3(-42, -22, 26)}},
		{"t": r_len, "rot": {"Spine": Vector3(24, 0, 0), "Chest": Vector3(20, 8, 0), "Head": Vector3(-26, 0, 0), "Jaw": Vector3(28, 0, 0), "UpperArm.L": Vector3(-42, 22, -26), "UpperArm.R": Vector3(-16, -24, 24)}},
	])

	# 18. Attack_Backhand (0.78s one-shot) — размашистый удар наотмашь
	_cached_anims["Attack_Backhand"] = _build_offset_clip(skeleton, skel_path, idle_anim, 0.78, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.22, "rot": {"Spine": Vector3(6, 24, 0), "Chest": Vector3(8, 30, 0), "UpperArm.L": Vector3(-52, 42, 24), "Forearm.L": Vector3(-44, 0, 0), "Jaw": Vector3(18, 0, 0)}},
		{"t": 0.44, "rot": {"Spine": Vector3(16, -30, 0), "Chest": Vector3(18, -36, 0), "UpperArm.L": Vector3(-66, -40, -34), "Forearm.L": Vector3(-14, 0, 0), "Head": Vector3(-8, -18, 0), "Jaw": Vector3(26, 0, 0)}},
		{"t": 0.78, "rot": {}},
	])

	# 19. Idle_RifleAim (2.4s loop) — боевая стойка стрелка с винтовкой наизготовку
	_cached_anims["Idle_RifleAim"] = _build_offset_clip(skeleton, skel_path, idle_anim, 2.4, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": aim_rifle},
		{"t": 1.2, "rot": {
			"Spine": Vector3(8, -16, 0), "Chest": Vector3(6, -22, 0), "Head": Vector3(-2, 18, 2),
			"UpperArm.R": Vector3(-74, 10, -8), "Forearm.R": Vector3(-22, 0, 0),
			"UpperArm.L": Vector3(-46, -32, 16), "Forearm.L": Vector3(-62, 0, 0),
		}},
		{"t": 2.4, "rot": aim_rifle},
	])

	# 20. Walk_RifleAim (loop) — шаг/стрейф стрелка с удержанием винтовки на цели
	_cached_anims["Walk_RifleAim"] = _build_offset_clip(skeleton, skel_path, walk_anim, w_len, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": aim_rifle},
		{"t": w_len * 0.5, "rot": {
			"Spine": Vector3(8, -14, 0), "Chest": Vector3(6, -20, 0), "Head": Vector3(-4, 16, 0),
			"UpperArm.R": Vector3(-75, 10, -8), "Forearm.R": Vector3(-22, 0, 0),
			"UpperArm.L": Vector3(-47, -30, 16), "Forearm.L": Vector3(-64, 0, 0),
		}},
		{"t": w_len, "rot": aim_rifle},
	])
