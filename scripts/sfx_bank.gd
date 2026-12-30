extends RefCounted
class_name SfxBank

## Центральный кэшируемый пул многовариантных CC0-звуков (sfx_v2).
## Исключает повторение одного и того же сэмпла подряд и не делает лишних аллокаций в _process.

const BASE_DIR := "res://assets/audio/sfx_v2/"

const POOLS: Dictionary = {
	# --- Оружие игрока (единый характерный звук на каждое огнестрельное оружие) ---
	"shot_ak": [
		BASE_DIR + "shot_ak_1.ogg",
	],
	"shot_revolver": [
		BASE_DIR + "shot_revolver_1.ogg",
	],
	"shot_shotgun": [
		BASE_DIR + "shot_shotgun_1.ogg",
	],
	"shot_sniper": [
		BASE_DIR + "shot_sniper_1.ogg",
	],
	"shot_rpg": [
		BASE_DIR + "shot_rpg_1.ogg",
	],
	"chainsaw_up": [
		BASE_DIR + "chainsaw_up.wav",
	],
	"chainsaw_idle": [
		BASE_DIR + "chainsaw_idle.wav",
	],
	"shot_chainsaw": [
		BASE_DIR + "chainsaw_rev.wav",
	],
	"chainsaw_hit": [
		BASE_DIR + "chainsaw_hit.wav",
	],
	"shot_crossbow": [
		BASE_DIR + "shot_crossbow_1.ogg",
		BASE_DIR + "shot_crossbow_2.ogg",
		BASE_DIR + "shot_crossbow_3.ogg",
	],
	"shot_machete": [
		BASE_DIR + "shot_machete_1.ogg",
		BASE_DIR + "shot_machete_2.ogg",
		BASE_DIR + "shot_machete_3.ogg",
		BASE_DIR + "shot_machete_4.ogg",
	],

	# --- Перезарядка (реальные звуки под каждое оружие), экипировка, гильзы ---
	"reload_ak": [
		BASE_DIR + "reload_ak_1.ogg",
		BASE_DIR + "reload_ak_2.ogg",
	],
	"reload_revolver": [
		BASE_DIR + "reload_revolver_1.ogg",
		BASE_DIR + "reload_revolver_2.ogg",
	],
	"reload_shotgun_shell": [
		BASE_DIR + "reload_shotgun_shell_1.ogg",
		BASE_DIR + "reload_shotgun_shell_2.ogg",
		BASE_DIR + "reload_shotgun_shell_3.ogg",
	],
	"reload_shotgun_pump": [
		BASE_DIR + "reload_shotgun_pump.ogg",
	],
	"reload_sniper": [
		BASE_DIR + "reload_sniper_1.ogg",
		BASE_DIR + "reload_sniper_2.ogg",
	],
	"reload_rpg": [
		BASE_DIR + "reload_rpg_1.ogg",
	],
	"reload_crossbow": [
		BASE_DIR + "reload_crossbow_1.ogg",
	],
	"weapon_equip": [
		BASE_DIR + "weapon_equip_1.ogg",
		BASE_DIR + "weapon_equip_2.ogg",
	],
	"weapon_dry_fire": [
		BASE_DIR + "weapon_dry_fire_1.ogg",
		BASE_DIR + "weapon_dry_fire_2.wav",
	],
	"shell_casing": [
		BASE_DIR + "shell_casing_1.ogg",
		BASE_DIR + "shell_casing_2.ogg",
		BASE_DIR + "shell_casing_3.ogg",
		BASE_DIR + "shell_casing_4.ogg",
	],
	"repair_wrench": [
		BASE_DIR + "reload_bolt_1.wav",
		BASE_DIR + "reload_mag_out_1.wav",
		BASE_DIR + "metal_clang_1.ogg",
	],

	# --- Попадания и импакт ---
	"hit_flesh": [
		BASE_DIR + "hit_flesh_1.ogg",
		BASE_DIR + "hit_flesh_2.ogg",
		BASE_DIR + "hit_flesh_3.ogg",
		BASE_DIR + "hit_flesh_4.ogg",
		BASE_DIR + "hit_flesh_5.ogg",
	],
	"hit_blade_flesh": [
		BASE_DIR + "hit_blade_flesh_1.ogg",
		BASE_DIR + "hit_blade_flesh_2.ogg",
		BASE_DIR + "hit_blade_flesh_3.ogg",
	],
	"hit_metal": [
		BASE_DIR + "hit_metal_1.ogg",
		BASE_DIR + "hit_metal_2.ogg",
		BASE_DIR + "hit_metal_3.ogg",
		BASE_DIR + "hit_metal_4.ogg",
		BASE_DIR + "hit_metal_5.ogg",
	],
	"hit_ricochet": [
		BASE_DIR + "hit_ricochet_1.ogg",
		BASE_DIR + "hit_ricochet_2.ogg",
		BASE_DIR + "hit_ricochet_3.ogg",
		BASE_DIR + "hit_ricochet_4.ogg",
	],
	"hit_wood": [
		BASE_DIR + "hit_wood_1.ogg",
		BASE_DIR + "hit_wood_2.ogg",
		BASE_DIR + "hit_wood_3.ogg",
	],
	"hit_arrow": [
		BASE_DIR + "hit_arrow_1.ogg",
		BASE_DIR + "hit_arrow_2.ogg",
		BASE_DIR + "hit_arrow_3.ogg",
	],

	# --- Взрывы и гранаты ---
	"explosion": [
		BASE_DIR + "explosion_1.ogg",
		BASE_DIR + "explosion_2.ogg",
		BASE_DIR + "explosion_3.ogg",
		BASE_DIR + "explosion_4.ogg",
		BASE_DIR + "explosion_5.ogg",
	],
	"grenade_pin": [
		BASE_DIR + "grenade_pin.ogg",
	],
	"grenade_throw": [
		BASE_DIR + "grenade_throw.ogg",
	],
	"grenade_bounce": [
		BASE_DIR + "grenade_bounce_1.ogg",
		BASE_DIR + "grenade_bounce_2.ogg",
	],

	# --- Зомби, киборги, вражеское оружие ---
	"zombie_groan": [
		BASE_DIR + "z_groan_01.ogg",
		BASE_DIR + "z_groan_02.ogg",
		BASE_DIR + "z_groan_03.ogg",
		BASE_DIR + "z_groan_04.ogg",
		BASE_DIR + "z_groan_05.ogg",
		BASE_DIR + "z_groan_06.ogg",
		BASE_DIR + "z_groan_07.ogg",
		BASE_DIR + "z_groan_08.ogg",
		BASE_DIR + "z_groan_09.ogg",
		BASE_DIR + "z_groan_10.ogg",
		BASE_DIR + "z_groan_11.wav",
		BASE_DIR + "z_groan_12.wav",
		BASE_DIR + "z_groan_13.wav",
		BASE_DIR + "z_groan_14.wav",
		BASE_DIR + "zombie_groan_1.ogg",
		BASE_DIR + "zombie_groan_2.ogg",
		BASE_DIR + "zombie_groan_3.ogg",
		BASE_DIR + "zombie_groan_4.ogg",
	],
	"zombie_bite": [
		BASE_DIR + "z_bite_01.ogg",
		BASE_DIR + "z_bite_02.ogg",
		BASE_DIR + "z_bite_03.ogg",
		BASE_DIR + "z_bite_04.ogg",
		BASE_DIR + "z_bite_05.ogg",
		BASE_DIR + "z_bite_06.wav",
		BASE_DIR + "z_bite_07.wav",
	],
	"zombie_hurt": [
		BASE_DIR + "z_hurt_01.ogg",
		BASE_DIR + "z_hurt_02.ogg",
		BASE_DIR + "z_hurt_03.ogg",
		BASE_DIR + "z_hurt_04.ogg",
		BASE_DIR + "z_hurt_05.ogg",
		BASE_DIR + "z_hurt_06.wav",
		BASE_DIR + "z_hurt_07.wav",
		BASE_DIR + "z_hurt_08.wav",
		BASE_DIR + "z_hurt_09.wav",
	],
	"zombie_die": [
		BASE_DIR + "z_die_01.ogg",
		BASE_DIR + "z_die_02.ogg",
		BASE_DIR + "z_die_03.ogg",
		BASE_DIR + "z_die_04.ogg",
		BASE_DIR + "z_die_05.wav",
		BASE_DIR + "z_die_06.wav",
		BASE_DIR + "z_die_07.wav",
		BASE_DIR + "z_die_08.wav",
		BASE_DIR + "z_die_09.wav",
		BASE_DIR + "z_die_10.wav",
	],
	"zombie_scream": [
		BASE_DIR + "z_scream_01.ogg",
		BASE_DIR + "z_scream_02.ogg",
		BASE_DIR + "z_scream_03.ogg",
		BASE_DIR + "z_scream_04.ogg",
		BASE_DIR + "z_scream_05.ogg",
		BASE_DIR + "z_scream_06.wav",
		BASE_DIR + "z_scream_07.wav",
		BASE_DIR + "z_scream_08.wav",
	],
	"cyber_hydraulic": [
		BASE_DIR + "cyber_hydraulic_1.ogg",
		BASE_DIR + "cyber_hydraulic_2.ogg",
		BASE_DIR + "cyber_hydraulic_3.ogg",
		BASE_DIR + "cyber_hydraulic_4.ogg",
	],
	"cyber_chatter": [
		BASE_DIR + "cyber_chatter_1.ogg",
		BASE_DIR + "cyber_chatter_2.ogg",
		BASE_DIR + "cyber_chatter_3.ogg",
		BASE_DIR + "cyber_chatter_4.ogg",
	],
	"metal_clang": [
		BASE_DIR + "metal_clang_1.ogg",
		BASE_DIR + "metal_clang_2.ogg",
		BASE_DIR + "metal_clang_3.ogg",
	],
	"metal_scrape": [
		BASE_DIR + "metal_scrape_1.wav",
		BASE_DIR + "metal_scrape_2.wav",
		BASE_DIR + "metal_scrape_3.wav",
	],
	"enemy_rifle": [
		BASE_DIR + "enemy_rifle_1.ogg",
		BASE_DIR + "enemy_rifle_2.ogg",
		BASE_DIR + "enemy_rifle_3.ogg",
		BASE_DIR + "enemy_rifle_4.ogg",
	],
	"enemy_laser": [
		BASE_DIR + "enemy_laser_1.ogg",
		BASE_DIR + "enemy_laser_2.ogg",
		BASE_DIR + "enemy_laser_3.ogg",
		BASE_DIR + "enemy_laser_4.ogg",
	],

	# --- Шаги, караван, лагерь, пустыня ---
	"step_sand": [
		BASE_DIR + "step_sand_1.ogg",
		BASE_DIR + "step_sand_2.ogg",
		BASE_DIR + "step_sand_3.ogg",
		BASE_DIR + "step_sand_4.ogg",
	],
	"wagon_creak": [
		BASE_DIR + "wagon_creak_1.ogg",
		BASE_DIR + "wagon_creak_2.ogg",
		BASE_DIR + "wagon_creak_3.ogg",
	],
	"campfire_loop": [
		BASE_DIR + "campfire_loop.ogg",
	],
	"generator_loop": [
		BASE_DIR + "generator_loop.ogg",
	],
	"desert_wind_loop": [
		BASE_DIR + "desert_wind_loop.ogg",
	],
	"desert_eerie_wind": [
		BASE_DIR + "desert_eerie_wind.ogg",
	],
	"desert_distant": [
		BASE_DIR + "desert_distant_1.ogg",
		BASE_DIR + "desert_distant_2.ogg",
		BASE_DIR + "desert_distant_3.ogg",
	],
}

static var _cache: Dictionary = {}
static var _last_idx: Dictionary = {}

static func _resolve_bus() -> StringName:
	if AudioServer.get_bus_index("Sfx") != -1:
		return &"Sfx"
	return &"Master"

static func get_pool(key: String) -> Array[AudioStream]:
	if _cache.has(key):
		return _cache[key] as Array[AudioStream]
	var arr: Array[AudioStream] = []
	var paths: Array = POOLS.get(key, [])
	for p in paths:
		var path_str: String = str(p)
		if ResourceLoader.exists(path_str):
			var st := load(path_str) as AudioStream
			if st:
				arr.append(st)
	_cache[key] = arr
	return arr

static func pick(key: String) -> AudioStream:
	var pool := get_pool(key)
	var n: int = pool.size()
	if n == 0:
		return null
	if n == 1:
		return pool[0]
	var prev: int = int(_last_idx.get(key, -1))
	var idx: int = randi() % n
	if idx == prev:
		idx = (idx + 1 + (randi() % (n - 1))) % n
	_last_idx[key] = idx
	return pool[idx]

static func get_loop(key: String) -> AudioStream:
	var pool := get_pool(key)
	if pool.is_empty():
		return null
	var st := pool[0]
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamWAV:
		var wav := st as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / 2)
	return st

static func play_3d(
	tree: SceneTree,
	key: String,
	pos: Vector3,
	volume_db: float = 0.0,
	pitch_min: float = 0.94,
	pitch_max: float = 1.06,
	max_dist: float = 35.0,
	unit_size: float = 6.0
) -> AudioStreamPlayer3D:
	if DisplayServer.get_name() == "headless" or tree == null or tree.root == null:
		return null
	var st := pick(key)
	if st == null:
		return null
	var ap := AudioStreamPlayer3D.new()
	ap.stream = st
	ap.bus = _resolve_bus()
	ap.volume_db = volume_db
	ap.pitch_scale = randf_range(pitch_min, pitch_max)
	ap.max_distance = max_dist
	ap.unit_size = unit_size
	tree.root.add_child(ap)
	ap.global_position = pos
	ap.play()
	ap.finished.connect(ap.queue_free)
	return ap

static func play_2d(
	tree: SceneTree,
	key: String,
	volume_db: float = 0.0,
	pitch_min: float = 0.95,
	pitch_max: float = 1.05
) -> AudioStreamPlayer:
	if DisplayServer.get_name() == "headless" or tree == null or tree.root == null:
		return null
	var st := pick(key)
	if st == null:
		return null
	var ap := AudioStreamPlayer.new()
	ap.stream = st
	ap.bus = _resolve_bus()
	ap.volume_db = volume_db
	ap.pitch_scale = randf_range(pitch_min, pitch_max)
	tree.root.add_child(ap)
	ap.play()
	ap.finished.connect(ap.queue_free)
	return ap
