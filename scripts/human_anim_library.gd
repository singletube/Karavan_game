extends RefCounted
class_name HumanAnimLibrary

# Процедурный генератор дополнительных скелетных анимаций для людей Rocketbox
# поверх существующих клипов (Idle, Idle_Friendly, Walk, Run, Kick).
# Использует per-skeleton кэш и точный топологический пересчёт в пространстве модели Godot (+X право, +Y верх, -Z вперёд).

static var _cached_anims: Dictionary = {} # cache_key -> Dictionary[String, Animation]

static func install_on(anim_player: AnimationPlayer, skeleton: Skeleton3D, model_key: String = "") -> void:
	if not anim_player or not skeleton:
		return
	var lib_name := StringName("")
	if not anim_player.has_animation_library(lib_name):
		return
	var lib := anim_player.get_animation_library(lib_name)
	if not lib:
		return

	var cache_key := _make_cache_key(anim_player, skeleton, model_key)
	if not _cached_anims.has(cache_key):
		_cached_anims[cache_key] = _build_all_for_skeleton(anim_player, skeleton)

	var anims: Dictionary = _cached_anims[cache_key]
	for anim_name: String in anims.keys():
		if not lib.has_animation(anim_name):
			lib.add_animation(anim_name, anims[anim_name])

static func _make_cache_key(anim_player: AnimationPlayer, skeleton: Skeleton3D, model_key: String) -> String:
	if not model_key.is_empty():
		return model_key
	var ua := skeleton.find_bone("Bip01 L UpperArm")
	var ua_q := skeleton.get_bone_rest(ua).basis.get_rotation_quaternion() if ua >= 0 else Quaternion.IDENTITY
	var idle_a := _find_base_anim(anim_player, "Idle")
	var rp := idle_a.resource_path if idle_a else ""
	return "%d_%.2f_%.2f_%.2f_%.2f_%s" % [skeleton.get_bone_count(), ua_q.x, ua_q.y, ua_q.z, ua_q.w, rp]

static func _get_skel_path(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> String:
	var root_n := anim_player.get_node_or_null(anim_player.root_node)
	if root_n:
		return str(root_n.get_path_to(skeleton))
	return "Skeleton3D"

static func _get_skel_to_model_q(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> Quaternion:
	var root_n := anim_player.get_node_or_null(anim_player.root_node)
	var q := Quaternion.IDENTITY
	var cur: Node = skeleton
	while cur != null and cur != root_n:
		if cur is Node3D:
			q = ((cur as Node3D).transform.basis.get_rotation_quaternion().normalized() * q).normalized()
		cur = cur.get_parent()
	return q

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

static func _ensure_bone_final(
	bi: int,
	skeleton: Skeleton3D,
	skel_to_model_q: Quaternion,
	base_local_q: Array[Quaternion],
	rot_map: Dictionary,
	local_final: Array[Quaternion],
	g_final: Array[Quaternion],
	computed: Array[bool]
) -> Quaternion:
	if computed[bi]:
		return g_final[bi]
	var p_idx: int = skeleton.get_bone_parent(bi)
	var g_parent: Quaternion = skel_to_model_q if p_idx < 0 else _ensure_bone_final(
		p_idx, skeleton, skel_to_model_q, base_local_q, rot_map, local_final, g_final, computed
	)
	var bname: String = skeleton.get_bone_name(bi)
	var deg_off: Vector3 = rot_map.get(bname, Vector3.ZERO)
	var loc_q: Quaternion = base_local_q[bi]
	if deg_off != Vector3.ZERO:
		var q_m := Quaternion.from_euler(Vector3(deg_to_rad(deg_off.x), deg_to_rad(deg_off.y), deg_to_rad(deg_off.z)))
		loc_q = (g_parent.inverse() * q_m * g_parent * loc_q).normalized()
	local_final[bi] = loc_q
	g_final[bi] = (g_parent * loc_q).normalized()
	computed[bi] = true
	return g_final[bi]

static func _build_offset_clip(
	skeleton: Skeleton3D,
	skel_path: String,
	skel_to_model_q: Quaternion,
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

	var bone_count := skeleton.get_bone_count()
	var base_len: float = base_anim.length if base_anim and base_anim.length > 0.01 else 1.0

	var rot_tracks: Dictionary = {}
	for bname: String in all_bones.keys():
		var bi := skeleton.find_bone(bname)
		if bi < 0:
			continue
		var tidx := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tidx, NodePath("%s:%s" % [skel_path, bname]))
		anim.track_set_interpolation_type(tidx, Animation.INTERPOLATION_LINEAR)
		rot_tracks[bi] = tidx

	var pos_tracks: Dictionary = {}
	for bname: String in pos_bone_set.keys():
		var bi := skeleton.find_bone(bname)
		if bi < 0:
			continue
		var tidx := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(tidx, NodePath("%s:%s" % [skel_path, bname]))
		anim.track_set_interpolation_type(tidx, Animation.INTERPOLATION_LINEAR)
		pos_tracks[bi] = tidx

	for kf in keyframes:
		var t := float(kf.get("t", 0.0))
		var bt := fmod((t / maxf(0.01, length_sec)) * base_len, base_len)
		var rot_map: Dictionary = kf.get("rot", {})
		var pos_map: Dictionary = kf.get("pos", {})

		var base_local_q: Array[Quaternion] = []
		var local_final: Array[Quaternion] = []
		var g_final: Array[Quaternion] = []
		var computed: Array[bool] = []
		base_local_q.resize(bone_count)
		local_final.resize(bone_count)
		g_final.resize(bone_count)
		computed.resize(bone_count)

		for bi in range(bone_count):
			var rest_local := skeleton.get_bone_rest(bi).basis.get_rotation_quaternion().normalized()
			var bname := skeleton.get_bone_name(bi)
			base_local_q[bi] = _sample_base_rot(base_anim, skel_path, bname, bt, rest_local)
			computed[bi] = false

		for bi in range(bone_count):
			_ensure_bone_final(bi, skeleton, skel_to_model_q, base_local_q, rot_map, local_final, g_final, computed)

		for bi: int in rot_tracks.keys():
			anim.rotation_track_insert_key(rot_tracks[bi], t, local_final[bi])

		for bi: int in pos_tracks.keys():
			var bname := skeleton.get_bone_name(bi)
			var rest_pos := skeleton.get_bone_rest(bi).origin
			var base_p := _sample_base_pos(base_anim, skel_path, bname, bt, rest_pos)
			var p_off: Vector3 = pos_map.get(bname, Vector3.ZERO)
			if p_off != Vector3.ZERO:
				var p_idx := skeleton.get_bone_parent(bi)
				var g_parent: Quaternion = skel_to_model_q if p_idx < 0 else g_final[p_idx]
				p_off = g_parent.inverse() * p_off
			anim.position_track_insert_key(pos_tracks[bi], t, base_p + p_off)

	return anim

static func _build_all_for_skeleton(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> Dictionary:
	var result: Dictionary = {}
	var skel_path := _get_skel_path(anim_player, skeleton)
	var skel_to_model_q := _get_skel_to_model_q(anim_player, skeleton)
	var idle_anim := _find_base_anim(anim_player, "Idle")
	var walk_anim := _find_base_anim(anim_player, "Walk")

	# Оси модели в Godot (+X право, +Y верх, -Z вперёд):
	# - Поднять руку/бедро вперёд (-Z): +X
	# - Согнуть локоть вперёд/вверх: +X; колено назад (+Z): -X
	# - Левую руку свести внутрь к груди (+X): -Y; правую руку внутрь (-X): +Y
	# - Левую руку отвести наружу (-X): -Z; правую руку наружу (+X): +Z
	# - Наклон корпуса/головы вперёд/вниз: -X; взгляд вверх: +X

	# 1. Idle_ArmsCrossed (3.6s loop) — уверенная стойка со скрещёнными руками перед грудью
	var crossed := {
		"Bip01 L UpperArm": Vector3(26, -16, -8),
		"Bip01 L Forearm": Vector3(62, -46, 0),
		"Bip01 R UpperArm": Vector3(26, 16, 8),
		"Bip01 R Forearm": Vector3(62, 46, 0),
	}
	result["Idle_ArmsCrossed"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 3.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": crossed},
		{"t": 1.8, "rot": {
			"Bip01 L UpperArm": Vector3(28, -16, -8), "Bip01 L Forearm": Vector3(64, -46, 0),
			"Bip01 R UpperArm": Vector3(28, 16, 8), "Bip01 R Forearm": Vector3(64, 46, 0),
			"Bip01 Spine1": Vector3(2, 4, 0), "Bip01 Head": Vector3(-3, 8, 0),
		}},
		{"t": 3.6, "rot": crossed},
	])

	# 2. Idle_InspectWatch (3.2s loop) — взгляд на запястье / датчик
	result["Idle_InspectWatch"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 3.2, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {}},
		{"t": 0.7, "rot": {"Bip01 L UpperArm": Vector3(36, -14, -6), "Bip01 L Forearm": Vector3(68, -32, 0), "Bip01 Head": Vector3(-16, 14, 0), "Bip01 Spine1": Vector3(-4, 6, 0)}},
		{"t": 2.2, "rot": {"Bip01 L UpperArm": Vector3(34, -14, -6), "Bip01 L Forearm": Vector3(70, -30, 0), "Bip01 Head": Vector3(-18, 12, 0), "Bip01 Spine1": Vector3(-5, 6, 0)}},
		{"t": 3.2, "rot": {}},
	])

	# 3. Idle_Tinker (2.6s loop) — оружейник чинит/подкручивает деталь перед собой
	result["Idle_Tinker"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 2.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 Spine1": Vector3(-6, 0, 0), "Bip01 Head": Vector3(-14, 0, 0), "Bip01 L UpperArm": Vector3(30, -14, -6), "Bip01 L Forearm": Vector3(54, -22, 0), "Bip01 R UpperArm": Vector3(32, 14, 6), "Bip01 R Forearm": Vector3(54, 22, 0)}},
		{"t": 0.65, "rot": {"Bip01 Spine1": Vector3(-8, -4, 0), "Bip01 Head": Vector3(-16, -4, 0), "Bip01 L UpperArm": Vector3(30, -14, -6), "Bip01 L Forearm": Vector3(56, -22, 0), "Bip01 R UpperArm": Vector3(40, 12, 8), "Bip01 R Forearm": Vector3(66, 24, 0)}},
		{"t": 1.30, "rot": {"Bip01 Spine1": Vector3(-6, 4, 0), "Bip01 Head": Vector3(-14, 4, 0), "Bip01 L UpperArm": Vector3(32, -16, -6), "Bip01 L Forearm": Vector3(58, -20, 0), "Bip01 R UpperArm": Vector3(28, 16, 6), "Bip01 R Forearm": Vector3(48, 18, 0)}},
		{"t": 1.95, "rot": {"Bip01 Spine1": Vector3(-8, -3, 0), "Bip01 Head": Vector3(-16, -3, 0), "Bip01 L UpperArm": Vector3(30, -14, -6), "Bip01 L Forearm": Vector3(56, -22, 0), "Bip01 R UpperArm": Vector3(38, 12, 8), "Bip01 R Forearm": Vector3(64, 22, 0)}},
		{"t": 2.60, "rot": {"Bip01 Spine1": Vector3(-6, 0, 0), "Bip01 Head": Vector3(-14, 0, 0), "Bip01 L UpperArm": Vector3(30, -14, -6), "Bip01 L Forearm": Vector3(54, -22, 0), "Bip01 R UpperArm": Vector3(32, 14, 6), "Bip01 R Forearm": Vector3(54, 22, 0)}},
	])

	# 4. Idle_Lookout (3.6s loop) — ладонь козырьком, высматривает горизонт пустыни
	result["Idle_Lookout"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 3.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {}},
		{"t": 0.75, "rot": {"Bip01 R UpperArm": Vector3(78, 12, 22), "Bip01 R Forearm": Vector3(86, 24, 0), "Bip01 Head": Vector3(4, 16, 0), "Bip01 Spine1": Vector3(2, 6, 0)}},
		{"t": 2.30, "rot": {"Bip01 R UpperArm": Vector3(78, 12, 22), "Bip01 R Forearm": Vector3(86, 24, 0), "Bip01 Head": Vector3(4, -16, 0), "Bip01 Spine1": Vector3(2, -6, 0)}},
		{"t": 3.6, "rot": {}},
	])

	# 5. Idle_WarmHands (2.8s loop) — путник греет / потирает руки перед собой
	result["Idle_WarmHands"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 2.8, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 L UpperArm": Vector3(30, -14, -6), "Bip01 L Forearm": Vector3(54, -24, 0), "Bip01 R UpperArm": Vector3(30, 14, 6), "Bip01 R Forearm": Vector3(54, 24, 0), "Bip01 Spine1": Vector3(-5, 0, 0)}},
		{"t": 0.70, "rot": {"Bip01 L UpperArm": Vector3(34, -16, -6), "Bip01 L Forearm": Vector3(60, -26, 0), "Bip01 R UpperArm": Vector3(26, 12, 6), "Bip01 R Forearm": Vector3(48, 22, 0), "Bip01 Spine1": Vector3(-6, 3, 0)}},
		{"t": 1.40, "rot": {"Bip01 L UpperArm": Vector3(26, -12, -6), "Bip01 L Forearm": Vector3(48, -22, 0), "Bip01 R UpperArm": Vector3(34, 16, 6), "Bip01 R Forearm": Vector3(60, 26, 0), "Bip01 Spine1": Vector3(-6, -3, 0)}},
		{"t": 2.10, "rot": {"Bip01 L UpperArm": Vector3(33, -15, -6), "Bip01 L Forearm": Vector3(58, -25, 0), "Bip01 R UpperArm": Vector3(28, 13, 6), "Bip01 R Forearm": Vector3(50, 23, 0), "Bip01 Spine1": Vector3(-5, 2, 0)}},
		{"t": 2.80, "rot": {"Bip01 L UpperArm": Vector3(30, -14, -6), "Bip01 L Forearm": Vector3(54, -24, 0), "Bip01 R UpperArm": Vector3(30, 14, 6), "Bip01 R Forearm": Vector3(54, 24, 0), "Bip01 Spine1": Vector3(-5, 0, 0)}},
	])

	# 6. Gesture_Wave (1.5s one-shot) — приветственный взмах правой рукой
	result["Gesture_Wave"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 1.5, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.35, "rot": {"Bip01 R UpperArm": Vector3(86, 8, 28), "Bip01 R Forearm": Vector3(64, 6, 8), "Bip01 Head": Vector3(4, 5, 0)}},
		{"t": 0.65, "rot": {"Bip01 R UpperArm": Vector3(86, 8, 36), "Bip01 R Forearm": Vector3(58, 6, 14), "Bip01 Head": Vector3(4, -4, 0)}},
		{"t": 0.95, "rot": {"Bip01 R UpperArm": Vector3(86, 8, 26), "Bip01 R Forearm": Vector3(68, 6, 6), "Bip01 Head": Vector3(2, 4, 0)}},
		{"t": 1.5, "rot": {}},
	])

	# 7. Gesture_Talk (2.6s loop) — живая жестикуляция на уровне груди/пояса
	result["Gesture_Talk"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 2.6, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 L UpperArm": Vector3(20, -12, -6), "Bip01 L Forearm": Vector3(40, -14, 0), "Bip01 R UpperArm": Vector3(24, 12, 6), "Bip01 R Forearm": Vector3(44, 16, 0)}},
		{"t": 0.65, "rot": {"Bip01 Spine1": Vector3(-3, 4, 0), "Bip01 Head": Vector3(-4, 6, 0), "Bip01 L UpperArm": Vector3(32, -18, -10), "Bip01 L Forearm": Vector3(58, -20, 0), "Bip01 R UpperArm": Vector3(18, 10, 6), "Bip01 R Forearm": Vector3(34, 12, 0)}},
		{"t": 1.30, "rot": {"Bip01 Spine1": Vector3(-2, -4, 0), "Bip01 Head": Vector3(3, -5, 0), "Bip01 L UpperArm": Vector3(18, -10, -6), "Bip01 L Forearm": Vector3(34, -12, 0), "Bip01 R UpperArm": Vector3(34, 18, 10), "Bip01 R Forearm": Vector3(58, 22, 0)}},
		{"t": 1.95, "rot": {"Bip01 Spine1": Vector3(-4, 2, 0), "Bip01 Head": Vector3(-5, 3, 0), "Bip01 L UpperArm": Vector3(28, -14, -8), "Bip01 L Forearm": Vector3(50, -18, 0), "Bip01 R UpperArm": Vector3(28, 14, 8), "Bip01 R Forearm": Vector3(50, 18, 0)}},
		{"t": 2.60, "rot": {"Bip01 L UpperArm": Vector3(20, -12, -6), "Bip01 L Forearm": Vector3(40, -14, 0), "Bip01 R UpperArm": Vector3(24, 12, 6), "Bip01 R Forearm": Vector3(44, 16, 0)}},
	])

	# 8. Crouch_Idle (2.0s loop) — тактический присед с коленями вперёд (+X)
	var crouch_legs := {
		"Bip01 Pelvis": Vector3(-8, 0, 0),
		"Bip01 Spine": Vector3(-6, 0, 0),
		"Bip01 Spine1": Vector3(-6, 0, 0),
		"Bip01 Head": Vector3(10, 0, 0),
		"Bip01 L Thigh": Vector3(46, 0, 0),
		"Bip01 L Calf": Vector3(-74, 0, 0),
		"Bip01 L Foot": Vector3(28, 0, 0),
		"Bip01 R Thigh": Vector3(40, 0, 0),
		"Bip01 R Calf": Vector3(-68, 0, 0),
		"Bip01 R Foot": Vector3(28, 0, 0),
	}
	result["Crouch_Idle"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 2.0, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": crouch_legs, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.24, 0.0)}},
		{"t": 1.0, "rot": crouch_legs, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.255, 0.0)}},
		{"t": 2.0, "rot": crouch_legs, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.24, 0.0)}},
	])

	# 9. Crouch_Walk (loop) — движение в приседе поверх Walk
	var w_len := walk_anim.length if walk_anim else 1.33
	result["Crouch_Walk"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, walk_anim, w_len, Animation.LOOP_LINEAR, [
		{"t": 0.0, "rot": {"Bip01 Spine": Vector3(-6, 0, 0), "Bip01 Spine1": Vector3(-6, 0, 0), "Bip01 Head": Vector3(10, 0, 0), "Bip01 L Thigh": Vector3(32, 0, 0), "Bip01 L Calf": Vector3(-52, 0, 0), "Bip01 R Thigh": Vector3(32, 0, 0), "Bip01 R Calf": Vector3(-52, 0, 0)}, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.22, 0.0)}},
		{"t": w_len * 0.5, "rot": {"Bip01 Spine": Vector3(-8, 0, 0), "Bip01 Spine1": Vector3(-8, 0, 0), "Bip01 Head": Vector3(12, 0, 0), "Bip01 L Thigh": Vector3(34, 0, 0), "Bip01 L Calf": Vector3(-56, 0, 0), "Bip01 R Thigh": Vector3(34, 0, 0), "Bip01 R Calf": Vector3(-56, 0, 0)}, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.24, 0.0)}},
		{"t": w_len, "rot": {"Bip01 Spine": Vector3(-6, 0, 0), "Bip01 Spine1": Vector3(-6, 0, 0), "Bip01 Head": Vector3(10, 0, 0), "Bip01 L Thigh": Vector3(32, 0, 0), "Bip01 L Calf": Vector3(-52, 0, 0), "Bip01 R Thigh": Vector3(32, 0, 0), "Bip01 R Calf": Vector3(-52, 0, 0)}, "pos": {"Bip01 Pelvis": Vector3(0.0, -0.22, 0.0)}},
	])

	# 10. Reload_3P (1.25s one-shot) — перезарядка от 3-го лица для PlayerModel3D
	result["Reload_3P"] = _build_offset_clip(skeleton, skel_path, skel_to_model_q, idle_anim, 1.25, Animation.LOOP_NONE, [
		{"t": 0.0, "rot": {}},
		{"t": 0.30, "rot": {"Bip01 R UpperArm": Vector3(28, 12, 6), "Bip01 R Forearm": Vector3(48, 16, 0), "Bip01 L UpperArm": Vector3(20, -14, -6), "Bip01 L Forearm": Vector3(36, -16, 0), "Bip01 Head": Vector3(-10, 0, 0)}},
		{"t": 0.72, "rot": {"Bip01 R UpperArm": Vector3(34, 14, 6), "Bip01 R Forearm": Vector3(56, 18, 0), "Bip01 L UpperArm": Vector3(38, -16, -6), "Bip01 L Forearm": Vector3(68, -24, 0), "Bip01 Head": Vector3(-10, 0, 0)}},
		{"t": 1.25, "rot": {}},
	])

	return result
