extends Node
class_name RadioChronicle

## Хроника проигранной войны по радиоканалу каравана:
## воспроизводит сюжетные радиопереговоры по мере продвижения вглубь пустыни
## и при ключевых событиях (босс, доставка груза).

const MILESTONES: Array[Dictionary] = [
	{
		"dist": 35.0,
		"callsign": "АВАНПОСТ «СОЛЯНЫЕ ВРАТА» // 142.8 МГц",
		"text": "Курьер, приём. После Великой Ошибки города мертвы, но тракт жив, пока ходит караван. Береги ослика и обходи спящих.",
		"color": Color(0.35, 0.90, 1.0),
	},
	{
		"dist": 260.0,
		"callsign": "ПЕРЕХВАТ // РАЗВЕДЧИК-7",
		"text": "Большинство киборгов в песках уже ржавеют и разряжаются. Не стреляй рядом с ними без нужды — выстрел будит весь сектор.",
		"color": Color(0.95, 0.80, 0.32),
	},
	{
		"dist": 540.0,
		"callsign": "АВАНПОСТ «СОЛЯНЫЕ ВРАТА» // ТРЕВОГА",
		"text": "Впереди Красный каньон. Сканеры фиксируют тяжёлую подпись — там всё ещё бродит один из последних Джаггернаутов старой войны.",
		"color": Color(1.0, 0.45, 0.20),
	},
	{
		"dist": 860.0,
		"callsign": "ЧАСТОТА БЕДСТВИЯ // СЕКТОР ЗАР-9",
		"text": "Если кто слышит... машины тоже вымирают. Их заводы сгорели двадцать лет назад, но уцелевшие отряды всё ещё исполняют приказ на зачистку.",
		"color": Color(0.45, 0.88, 0.95),
	},
	{
		"dist": 1240.0,
		"callsign": "ГИЛЬДИЯ КУРЬЕРОВ // КАНЬОН",
		"text": "Ты входишь в Выжженную пустошь. Кислотные воронки, пепел и плотные рейды. До Форпоста «Врата Тегерана» осталось немного — держись!",
		"color": Color(1.0, 0.68, 0.25),
	},
	{
		"dist": 1850.0,
		"callsign": "ФОРПОСТ «ВРАТА ТЕГЕРАНА» // ШЛЮЗ",
		"text": "Видим твой фонарь на горизонте, курьер! Зачисти сектор и дотяни груз до наших ворот — мы открываем шлюз!",
		"color": Color(0.40, 1.0, 0.55),
	},
]

var _triggered_indices: Dictionary = {}
var _check_timer: float = 0.0
var _click_player: AudioStreamPlayer = null


func _ready() -> void:
	add_to_group("radio_chronicle")
	_click_player = AudioStreamPlayer.new()
	_click_player.name = "RadioStaticPlayer"
	_click_player.volume_db = -10.0
	if ResourceLoader.exists("res://assets/audio/reload_click.wav"):
		_click_player.stream = load("res://assets/audio/reload_click.wav") as AudioStream
	add_child(_click_player)


func _process(delta: float) -> void:
	_check_timer += delta
	if _check_timer < 0.6:
		return
	_check_timer = 0.0
	if not is_inside_tree():
		return

	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if not caravan or not is_instance_valid(caravan) or caravan.get("is_destroyed") == true:
		return

	var dist := absf(caravan.global_position.z)
	for i in range(MILESTONES.size()):
		if _triggered_indices.has(i):
			continue
		var m := MILESTONES[i]
		if dist >= float(m["dist"]):
			_triggered_indices[i] = true
			trigger_event_transmission(str(m["callsign"]), str(m["text"]), m["color"] as Color)
			break


func trigger_event_transmission(callsign: String, text: String, accent: Color = Color(0.35, 0.90, 1.0)) -> void:
	if _click_player and _click_player.stream:
		_click_player.pitch_scale = randf_range(0.85, 1.05)
		_click_player.play()
	if not is_inside_tree():
		return
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p):
			var hud := p.get_node_or_null("HUD")
			if hud and hud.has_method("show_radio_transmission"):
				hud.show_radio_transmission(callsign, text, accent)
