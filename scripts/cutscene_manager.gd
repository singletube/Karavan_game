extends Node
class_name CutsceneManager

# Управляет кинематографическими 3D-катсценами:
# 1. Вступление при старте рейса (Intro)
# 2. Первое появление дрона-черепа «ОКО ЗАР-9»
# 3. Вход в новые биомы (Красный Каньон, Выжженная Пустошь, Белое Море)
# 4. Первое прибытие в укреплённый аванпост
# 5. Выход мини-босса «Последний Джаггернаут»
# 6. Финал маршрута (Victory) и гибель каравана (Defeat)

signal cutscene_started(cutscene_id: String)
signal cutscene_finished(cutscene_id: String)

var _cam: Camera3D = null
var _active: bool = false
var _cutscene_id: String = ""
var _elapsed: float = 0.0
var _duration: float = 0.0
var _skip_guard: float = 0.35
var _segments: Array[Dictionary] = []
var _anchor: Node3D = null
var _anchor_fallback_pos: Vector3 = Vector3.ZERO
var _on_finished: Callable = Callable()
var _intro_played: bool = false
var _drone_cs_played: bool = false
var _first_camp_cs_played: bool = false
var _biome_cs_played: Dictionary = {}
var _active_seg_idx: int = -1

var _locked_player: Node = null
var _locked_hud: Node = null
var _prev_cam: Camera3D = null
var _restore_mouse_captured: bool = true

func _enter_tree() -> void:
	add_to_group("cutscene_manager")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_cam = Camera3D.new()
	_cam.name = "CutsceneCamera"
	_cam.fov = 52.0
	_cam.near = 0.12
	_cam.far = 650.0
	_cam.current = false
	add_child(_cam)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
func is_playing() -> bool:
	return _active

static func is_cutscene_active(tree: SceneTree) -> bool:
	if tree == null:
		return false
	var cm := tree.get_first_node_in_group("cutscene_manager")
	return cm != null and cm.has_method("is_playing") and cm.is_playing()

func play_intro_cutscene(caravan: Node3D) -> void:
	if _intro_played or _active or not is_instance_valid(caravan):
		return
	_intro_played = true
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 2.1,
			"pos_a": Vector3(-11.5, 5.2, -13.5),
			"pos_b": Vector3(-5.2, 2.3, -9.2),
			"look_a": Vector3(0.0, 1.3, -2.5),
			"look_b": Vector3(0.0, 1.2, -4.0),
			"fov_a": 54.0,
			"fov_b": 48.0,
			"roll_a": -1.5,
			"roll_b": 0.0,
			"time_scale": 1.0,
			"sfx_key": "desert_distant",
			"title": "ИДЁТ КАРАВАН ИЗ ИРАНА",
			"subtitle": "Война с машинами проиграна. На повозке — крио-контейнер «ТИШИНА-0».",
		},
		{
			"start": 2.1,
			"end": 4.0,
			"pos_a": Vector3(3.6, 1.35, -5.8),
			"pos_b": Vector3(3.3, 1.65, 1.6),
			"look_a": Vector3(0.0, 1.1, -3.8),
			"look_b": Vector3(0.0, 1.4, -0.4),
			"fov_a": 48.0,
			"fov_b": 52.0,
			"roll_a": 1.2,
			"roll_b": 0.0,
			"time_scale": 1.0,
			"title": "ТРАКТ ВЫЖИВШИХ",
			"subtitle": "Держи ствол чистым, обходи спящих киборгов и довези груз до Врат Тегерана.",
		},
		{
			"start": 4.0,
			"end": 5.6,
			"pos_a": Vector3(2.4, 2.8, 5.4),
			"pos_b": Vector3(0.0, 2.05, 1.4),
			"look_a": Vector3(0.0, 1.5, -2.2),
			"look_b": Vector3(0.0, 1.5, -5.0),
			"fov_a": 55.0,
			"fov_b": 70.0,
			"title": "РЕЙС НАЧАТ",
			"subtitle": "Пока идёт караван — люди живы. Удачи, курьер.",
		},
	]
	_start_cutscene("intro", caravan, segs, Callable(), true)

func play_skull_drone_cutscene(drone_node: Node3D) -> void:
	if _drone_cs_played or _active or not is_instance_valid(drone_node):
		return
	_drone_cs_played = true
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 2.6,
			"pos_a": Vector3(4.8, 0.8, 5.2),
			"pos_b": Vector3(-2.4, 0.4, 2.8),
			"look_a": Vector3(0.0, 0.0, 0.0),
			"look_b": Vector3(0.0, 0.0, 0.0),
			"fov_a": 52.0,
			"fov_b": 38.0,
			"roll_a": -2.5,
			"roll_b": 2.0,
			"time_scale": 0.55,
			"sfx_key": "cyber_chatter",
			"title": "РАЗВЕДЧИК «ОКО ЗАР-9»",
			"subtitle": "Дрон-череп наводит спящую орду по тепловому следу. Сбей его, пока не началась волна!",
		},
	]
	_start_cutscene("skull_drone", drone_node, segs, Callable(), true)

func play_biome_cutscene(caravan: Node3D, biome_id: String) -> void:
	if _biome_cs_played.has(biome_id) or _active or not is_instance_valid(caravan):
		return
	_biome_cs_played[biome_id] = true
	var title: String = "НОВЫЙ СЕКТОР"
	var sub: String = "Караван входит в неизведанные пески."
	var sfx: String = "desert_distant"
	match biome_id:
		"red_canyon":
			title = "АКТ II // КРАСНЫЙ КАНЬОН"
			sub = "Террасы красного песчаника. Здесь бродят охотники «Колосс-04»."
		"ash_wasteland":
			title = "АКТ III // ВЫЖЖЕННАЯ ПУСТОШЬ"
			sub = "Пепел старой войны и кислотные воронки. Сеть ЗАР-9 ещё слышит нас."
			sfx = "cyber_hydraulic"
		"salt_flats":
			title = "АКТ IV // БЕЛОЕ МОРЕ"
			sub = "Солончаковая пустыня перед Вратами Тегерана. Финальный прорыв!"
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 1.8,
			"pos_a": Vector3(-11.0, 6.2, -11.0),
			"pos_b": Vector3(-3.5, 3.6, -8.5),
			"look_a": Vector3(0.0, 1.4, -4.0),
			"look_b": Vector3(0.0, 1.5, -6.0),
			"fov_a": 56.0,
			"fov_b": 48.0,
			"roll_a": -1.5,
			"roll_b": 0.5,
			"sfx_key": sfx,
			"title": title,
			"subtitle": sub,
		},
		{
			"start": 1.8,
			"end": 3.5,
			"pos_a": Vector3(4.5, 3.2, -7.5),
			"pos_b": Vector3(2.8, 2.2, 4.2),
			"look_a": Vector3(0.0, 1.4, -3.5),
			"look_b": Vector3(0.0, 1.4, -4.0),
			"fov_a": 48.0,
			"fov_b": 60.0,
			"title": title,
			"subtitle": sub,
		},
	]
	_start_cutscene("biome_" + biome_id, caravan, segs, Callable(), true)

func play_outpost_arrival_cutscene(camp_node: Node3D, camp_title: String = "АВАНПОСТ ВЫЖИВШИХ") -> void:
	if _first_camp_cs_played or _active or not is_instance_valid(camp_node):
		return
	_first_camp_cs_played = true
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 3.2,
			"pos_a": Vector3(-10.5, 5.4, 8.5),
			"pos_b": Vector3(7.2, 3.0, -5.5),
			"look_a": Vector3(0.0, 1.8, -6.0),
			"look_b": Vector3(0.0, 1.6, -8.5),
			"fov_a": 54.0,
			"fov_b": 48.0,
			"sfx_key": "campfire_loop",
			"title": camp_title,
			"subtitle": "Ворота закрываются. Пополни патроны, почини стволы и возьми новый контракт.",
		},
	]
	_start_cutscene("outpost_arrival", camp_node, segs, Callable(), true)

func play_boss_cutscene(boss_node: Node3D) -> void:
	if _active or not is_instance_valid(boss_node):
		return
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 1.8,
			"pos_a": Vector3(-5.5, 2.6, 9.5),
			"pos_b": Vector3(-2.6, 1.75, 5.4),
			"look_a": Vector3(0.0, 1.9, 0.0),
			"look_b": Vector3(0.0, 2.1, 0.0),
			"fov_a": 52.0,
			"fov_b": 42.0,
			"roll_a": -3.0,
			"roll_b": 1.5,
			"shake": 0.14,
			"time_scale": 0.48,
			"sfx_key": "zombie_scream",
			"title": "КОЛОСС-04 // ПОСЛЕДНИЙ ДЖАГГЕРНАУТ",
			"subtitle": "Тяжёлый охотник старой войны! Целься в голову и берегись ударной волны.",
		},
		{
			"start": 1.8,
			"end": 3.2,
			"pos_a": Vector3(2.8, 1.65, 5.2),
			"pos_b": Vector3(4.2, 2.4, 8.2),
			"look_a": Vector3(0.0, 2.0, 0.0),
			"look_b": Vector3(0.0, 1.6, 1.5),
			"fov_a": 42.0,
			"fov_b": 56.0,
			"time_scale": 0.85,
			"title": "КОЛОСС-04 // ПОСЛЕДНИЙ ДЖАГГЕРНАУТ",
			"subtitle": "Не подпускай его к повозке!",
		},
	]
	_start_cutscene("boss_juggernaut", boss_node, segs, Callable(), true)

func play_victory_cutscene(caravan: Node3D, on_done: Callable = Callable()) -> void:
	if _active:
		skip_cutscene()
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 2.2,
			"pos_a": Vector3(-6.2, 2.4, -7.5),
			"pos_b": Vector3(5.8, 3.2, -5.2),
			"look_a": Vector3(0.0, 1.6, -1.8),
			"look_b": Vector3(0.0, 1.8, -1.2),
			"fov_a": 50.0,
			"fov_b": 54.0,
			"title": "ФОРПОСТ «ВРАТА ТЕГЕРАНА»",
			"subtitle": "Караван прорвался сквозь пустыню! Маяк встречает груз.",
		},
		{
			"start": 2.2,
			"end": 4.2,
			"pos_a": Vector3(5.8, 3.2, -5.2),
			"pos_b": Vector3(0.0, 7.2, 11.5),
			"look_a": Vector3(0.0, 1.8, -1.2),
			"look_b": Vector3(0.0, 2.2, -6.0),
			"fov_a": 54.0,
			"fov_b": 60.0,
			"title": "МАРШРУТ ПРОЙДЕН — КОД «ТИШИНА-0» АКТИВИРОВАН",
			"subtitle": "Заводы пустыни умолкают. Курьер выполнил контракт и спас сектор.",
		},
	]
	_start_cutscene("victory", caravan, segs, on_done, false)

func play_defeat_cutscene(caravan: Node3D, on_done: Callable = Callable()) -> void:
	if _active:
		skip_cutscene()
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 3.2,
			"pos_a": Vector3(-3.8, 1.7, 3.8),
			"pos_b": Vector3(7.5, 6.4, 11.0),
			"look_a": Vector3(0.0, 1.2, -0.8),
			"look_b": Vector3(0.0, 1.5, -1.5),
			"fov_a": 48.0,
			"fov_b": 60.0,
			"title": "КАРАВАН ПОТЕРЯН",
			"subtitle": "Повозка разбита. Пески забирают ещё один рейс...",
		},
	]
	_start_cutscene("defeat", caravan, segs, on_done, false)

func _start_cutscene(cs_id: String, anchor: Node3D, segs: Array[Dictionary], on_done: Callable, restore_mouse: bool) -> void:
	if DisplayServer.get_name() == "headless" and not get_meta("allow_headless_test", false):
		if on_done.is_valid():
			on_done.call()
		return
	if segs.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	_cutscene_id = cs_id
	_anchor = anchor
	_anchor_fallback_pos = anchor.global_position if is_instance_valid(anchor) else Vector3.ZERO
	_segments = segs
	_duration = float(segs[-1].get("end", 3.0))
	_elapsed = 0.0
	_active_seg_idx = -1
	_on_finished = on_done
	_restore_mouse_captured = restore_mouse
	_active = true

	_lock_local_player()
	_apply_frame(0.0)
	if _cam:
		_cam.current = true
	cutscene_started.emit(_cutscene_id)

func skip_cutscene() -> void:
	if not _active:
		return
	_finish_cutscene()

func _finish_cutscene() -> void:
	if not _active:
		return
	_active = false
	Engine.time_scale = 1.0
	_active_seg_idx = -1
	var finished_id := _cutscene_id
	var cb := _on_finished
	_on_finished = Callable()

	_unlock_local_player()
	cutscene_finished.emit(finished_id)
	if cb.is_valid():
		cb.call()

func _process(delta: float) -> void:
	if not _active:
		return
	var real_dt: float = delta / maxf(0.05, Engine.time_scale)
	_elapsed += real_dt
	if _elapsed >= _duration:
		_finish_cutscene()
		return
	_apply_frame(_elapsed)

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if _elapsed < _skip_guard:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			skip_cutscene()
			get_viewport().set_input_as_handled()

func _apply_frame(t_sec: float) -> void:
	if not _cam:
		return
	var base_pos: Vector3 = _anchor.global_position if (_anchor and is_instance_valid(_anchor)) else _anchor_fallback_pos
	if _anchor and is_instance_valid(_anchor):
		_anchor_fallback_pos = base_pos

	var seg: Dictionary = _segments[-1]
	var seg_idx: int = _segments.size() - 1
	for i in range(_segments.size()):
		var s: Dictionary = _segments[i]
		if t_sec <= float(s.get("end", 0.0)):
			seg = s
			seg_idx = i
			break

	if seg_idx != _active_seg_idx:
		_active_seg_idx = seg_idx
		var ts: float = clampf(float(seg.get("time_scale", 1.0)), 0.25, 1.0)
		Engine.time_scale = ts if (not multiplayer.has_multiplayer_peer() or multiplayer.get_peers().is_empty()) else 1.0
		var sfx_key: String = str(seg.get("sfx_key", ""))
		if not sfx_key.is_empty() and is_inside_tree() and DisplayServer.get_name() != "headless":
			SfxBank.play_2d(get_tree(), sfx_key, -5.0, 0.94, 1.06)

	var s_start := float(seg.get("start", 0.0))
	var s_end := maxf(s_start + 0.001, float(seg.get("end", 1.0)))
	var raw_t := clampf((t_sec - s_start) / (s_end - s_start), 0.0, 1.0)
	var u := raw_t * raw_t * (3.0 - 2.0 * raw_t)

	var pos_off: Vector3 = (seg.get("pos_a", Vector3.ZERO) as Vector3).lerp(seg.get("pos_b", Vector3.ZERO) as Vector3, u)
	var look_off: Vector3 = (seg.get("look_a", Vector3.ZERO) as Vector3).lerp(seg.get("look_b", Vector3.ZERO) as Vector3, u)
	var shake_amt: float = float(seg.get("shake", 0.0))
	var cam_pos := base_pos + pos_off
	if shake_amt > 0.001:
		cam_pos += Vector3(randf_range(-shake_amt, shake_amt), randf_range(-shake_amt, shake_amt), randf_range(-shake_amt, shake_amt))
	var min_ground_y := DesertGenerator.get_height(cam_pos.x, cam_pos.z) + 0.65
	if cam_pos.y < min_ground_y:
		cam_pos.y = min_ground_y
	var look_target := base_pos + look_off
	if cam_pos.distance_squared_to(look_target) < 0.01:
		look_target += Vector3(0.0, 0.0, -1.0)

	_cam.global_position = cam_pos
	_cam.look_at(look_target, Vector3.UP)
	var roll_deg: float = lerpf(float(seg.get("roll_a", 0.0)), float(seg.get("roll_b", 0.0)), u)
	if absf(roll_deg) > 0.01:
		_cam.rotate_object_local(Vector3.FORWARD, deg_to_rad(roll_deg))
	_cam.fov = lerpf(float(seg.get("fov_a", 52.0)), float(seg.get("fov_b", 52.0)), u)

	if _locked_hud and is_instance_valid(_locked_hud) and _locked_hud.has_method("update_cutscene_text"):
		_locked_hud.update_cutscene_text(str(seg.get("title", "")), str(seg.get("subtitle", "")))

func _lock_local_player() -> void:
	_locked_player = null
	_locked_hud = null
	_prev_cam = null
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and (not p.has_method("is_local") or p.is_local()):
			_locked_player = p
			break
	if not _locked_player:
		return

	_locked_player.set_meta("in_cutscene", true)
	_locked_player.set_process_input(false)
	_locked_player.set_process_unhandled_input(false)
	_locked_player.set_physics_process(false)

	var wm := _locked_player.get_node_or_null("WeaponManager")
	if wm:
		if wm is Node3D:
			(wm as Node3D).visible = false
		wm.set_process(false)
		wm.set_process_input(false)
		wm.set_process_unhandled_input(false)

	var p_cam := _locked_player.get("cam") as Camera3D
	if p_cam and is_instance_valid(p_cam):
		_prev_cam = p_cam
		p_cam.current = false

	_locked_hud = _locked_player.get_node_or_null("HUD")
	if _locked_hud and _locked_hud.has_method("show_cutscene_overlay"):
		var first_title := str(_segments[0].get("title", "")) if not _segments.is_empty() else ""
		var first_sub := str(_segments[0].get("subtitle", "")) if not _segments.is_empty() else ""
		_locked_hud.show_cutscene_overlay(first_title, first_sub)

func _unlock_local_player() -> void:
	if _cam:
		_cam.current = false

	if _locked_hud and is_instance_valid(_locked_hud) and _locked_hud.has_method("hide_cutscene_overlay"):
		_locked_hud.hide_cutscene_overlay()

	if _locked_player and is_instance_valid(_locked_player):
		_locked_player.set_meta("in_cutscene", false)
		_locked_player.set_process_input(true)
		_locked_player.set_process_unhandled_input(true)
		_locked_player.set_physics_process(true)

		var wm := _locked_player.get_node_or_null("WeaponManager")
		if wm:
			if wm is Node3D:
				(wm as Node3D).visible = true
			wm.set_process(true)
			wm.set_process_input(true)
			wm.set_process_unhandled_input(true)

		if _prev_cam and is_instance_valid(_prev_cam):
			_prev_cam.current = true

	if _restore_mouse_captured and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	_locked_player = null
	_locked_hud = null
	_prev_cam = null
