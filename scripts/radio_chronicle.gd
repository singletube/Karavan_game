extends Node
class_name RadioChronicle

## Хроника проигранной войны по радиоканалу каравана:
## воспроизводит сюжетные радиопереговоры по мере продвижения вглубь пустыни
## и при ключевых событиях (босс, доставка груза).

const MILESTONES: Array[Dictionary] = [
	{
		"dist": 35.0,
		"callsign": "ДИСПЕТЧЕР МИРА // «СОЛЯНЫЕ ВРАТА»",
		"text": "Курьер, приём. После Великой Ошибки города мертвы, но тракт жив, пока ходит караван. На твоей повозке крио-контейнер «ТИШИНА-0» — береги ослика!",
		"color": Color(0.35, 0.90, 1.0),
	},
	{
		"dist": 150.0,
		"callsign": "СТАРЫЙ КУРЬЕР ТАРИК // 142.8 МГц",
		"text": "Помни: большинство киборгов в песках уже ржавеют и экономят заряд. Тихий арбалет или мачете спасут тебе жизнь — выстрел слышно за полкилометра.",
		"color": Color(0.95, 0.80, 0.32),
	},
	{
		"dist": 290.0,
		"callsign": "ПЕРЕХВАТ СЕТИ «ЗАР-9» // ШУМ",
		"text": "...ДИРЕКТИВА 404... ПРИОРИТЕТ: КУРЬЕРСКИЙ КОНВОЙ... АКТИВАЦИЯ ДРОНОВ-РАЗВЕДЧИКОВ В СЕКТОРЕ...",
		"color": Color(1.0, 0.38, 0.28),
	},
	{
		"dist": 430.0,
		"callsign": "КОМАНДИР БАШИР // АВАНПОСТ",
		"text": "Разведчики доложили о старых завалах и токсичных бочках впереди. Не стреляй по бочкам, когда повозка рядом — осколки разнесут колёса!",
		"color": Color(0.98, 0.72, 0.28),
	},
	{
		"dist": 560.0,
		"callsign": "ДИСПЕТЧЕР МИРА // КРАСНЫЙ КАНЬОН",
		"text": "Ты входишь в Красный каньон. Сканеры фиксируют тяжёлую подпись — там всё ещё бродит «Колосс-04», один из последних Джаггернаутов старой войны.",
		"color": Color(1.0, 0.45, 0.20),
	},
	{
		"dist": 860.0,
		"callsign": "ЧАСТОТА БЕДСТВИЯ // СЕКТОР ЗАР-9",
		"text": "Машины тоже вымирают. Их заводы сгорели двадцать лет назад, но уцелевшие отряды всё ещё исполняют приказ на зачистку любого живого.",
		"color": Color(0.45, 0.88, 0.95),
	},
	{
		"dist": 1060.0,
		"callsign": "СТАРЫЙ КУРЬЕР ТАРИК // ЗАШИФРОВАНО",
		"text": "Говорят, код в твоём контейнере способен навсегда погасить ретрансляторы ЗАР-9. Если дотянешь до Тегерана — пустыня впервые вздохнёт спокойно.",
		"color": Color(0.92, 0.82, 0.40),
	},
	{
		"dist": 1260.0,
		"callsign": "ГИЛЬДИЯ КУРЬЕРОВ // ВЫЖЖЕННАЯ ПУСТОШЬ",
		"text": "Пепельная пустошь впереди! Здесь возможна красная ЭМИ-мгла — береги патроны и держи оптику чистой.",
		"color": Color(1.0, 0.58, 0.22),
	},
	{
		"dist": 1620.0,
		"callsign": "ДИСПЕТЧЕР МИРА // СРОЧНО",
		"text": "Мы засекли обломки прошлых караванов на тракте. Ищи упавшие капсулы и планшеты в развалинах — там всё ещё есть уцелевшие детали.",
		"color": Color(0.40, 0.92, 0.95),
	},
	{
		"dist": 1860.0,
		"callsign": "ФОРПОСТ «ВРАТА ТЕГЕРАНА» // ШЛЮЗ",
		"text": "Видим твой фонарь на Белом солончаке, курьер! Зачисти сектор и дотяни «ТИШИНУ-0» до наших ворот — мы открываем шлюз!",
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
