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
			"end": 3.8,
			"pos_a": Vector3(-16.0, 8.2, -18.0),
			"pos_b": Vector3(-7.5, 3.6, -11.0),
			"look_a": Vector3(0.0, 1.4, -2.5),
			"look_b": Vector3(0.0, 1.4, -4.0),
			"fov_a": 58.0,
			"fov_b": 48.0,
			"roll_a": -1.5,
			"roll_b": 0.0,
			"sfx_key": "desert_distant",
			"fade_cut": false,
			"speaker": "[ХРОНИКА ТРАКТА]",
			"speaker_color": Color(0.95, 0.78, 0.35),
			"title": "ИДЁТ КАРАВАН ИЗ ИРАНА // ПРОЛОГ",
			"subtitle": "18 лет назад «Великий Сбой» превратил миллионы имплантов в оружие. Города вымерли — выжить можно только в движении.",
		},
		{
			"start": 3.8,
			"end": 7.6,
			"pos_a": Vector3(4.2, 1.8, -5.8),
			"pos_b": Vector3(3.4, 1.9, 1.8),
			"look_a": Vector3(0.0, 1.3, -1.8),
			"look_b": Vector3(0.0, 1.3, 0.2),
			"fov_a": 48.0,
			"fov_b": 44.0,
			"roll_a": 1.0,
			"roll_b": 0.0,
			"speaker": "[ДИСПЕТЧЕР МИРА // 142.8 МГц]",
			"speaker_color": Color(0.35, 0.90, 1.0),
			"title": "КОНТРАКТ: КРИО-ЯДРО «ТИШИНА-0»",
			"subtitle": "На твоей повозке — мастер-ключ отключения ретрансляторов ЗАР-9. Если повозку разобьют в песках, надежда угаснет.",
		},
		{
			"start": 7.6,
			"end": 11.4,
			"pos_a": Vector3(-3.8, 1.4, -7.2),
			"pos_b": Vector3(-5.2, 2.8, 3.2),
			"look_a": Vector3(0.0, 1.2, -4.0),
			"look_b": Vector3(0.0, 1.4, -10.0),
			"fov_a": 46.0,
			"fov_b": 54.0,
			"speaker": "[ДИСПЕТЧЕР МИРА // 142.8 МГц]",
			"speaker_color": Color(0.35, 0.90, 1.0),
			"title": "ПУТЬ НА ТЕГЕРАН — 2 160 МЕТРОВ",
			"subtitle": "Маршрут идёт через 4 сектора: Золотые дюны, Красный каньон, Выжженную пустошь и Белое море перед Вратами Тегерана.",
		},
		{
			"start": 11.4,
			"end": 15.2,
			"pos_a": Vector3(5.8, 2.4, 4.8),
			"pos_b": Vector3(1.8, 1.9, -2.4),
			"look_a": Vector3(0.0, 1.5, 0.5),
			"look_b": Vector3(-12.0, 1.8, -8.0),
			"fov_a": 50.0,
			"fov_b": 54.0,
			"speaker": "[СТАРЫЙ КУРЬЕР ТАРИК]",
			"speaker_color": Color(0.98, 0.72, 0.28),
			"title": "ПРАВИЛА ВЫЖИВАНИЯ НА ТРАКТЕ",
			"subtitle": "Патроны на вес золота: ставь караван на привал [X], обыскивай развалины и бей спящих киборгов тихим арбалетом или мачете.",
		},
		{
			"start": 15.2,
			"end": 18.5,
			"pos_a": Vector3(2.2, 2.6, 5.8),
			"pos_b": Vector3(0.0, 2.05, 1.4),
			"look_a": Vector3(0.0, 1.5, -2.5),
			"look_b": Vector3(0.0, 1.5, -6.0),
			"fov_a": 56.0,
			"fov_b": 72.0,
			"sfx_key": "weapon_equip",
			"speaker": "[ДИСПЕТЧЕР МИРА // 142.8 МГц]",
			"speaker_color": Color(0.35, 0.90, 1.0),
			"title": "ПЕРВАЯ ЦЕЛЬ: АВАНПОСТ «СОЛЯНЫЕ ВРАТА» (720м)",
			"subtitle": "Там ждут оружейник Гассан и командир Башир. Удачи, курьер — пока идёт караван, пустыня жива.",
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
			"end": 3.0,
			"pos_a": Vector3(5.6, 1.1, 6.2),
			"pos_b": Vector3(2.4, 0.3, 3.2),
			"look_a": Vector3(0.0, 0.0, 0.0),
			"look_b": Vector3(0.0, 0.0, 0.0),
			"fov_a": 54.0,
			"fov_b": 38.0,
			"roll_a": -2.5,
			"roll_b": 1.5,
			"time_scale": 0.55,
			"sfx_key": "cyber_chatter",
			"fade_cut": false,
			"speaker": "[СЕТЬ «ЗАР-9» // ПЕРЕХВАТ]",
			"speaker_color": Color(1.0, 0.32, 0.22),
			"title": "ОБНАРУЖЕН РАЗВЕДЧИК «ОКО ЗАР-9»",
			"subtitle": "...ТЕПЛОВАЯ ПОДПИСЬ ЗАФИКСИРОВАНА. ПЕРЕДАЧА КООРДИНАТ КОНВОЯ БЛИЖАЙШИМ ЗАРЫТЫМ ОТРЯДАМ...",
		},
		{
			"start": 3.0,
			"end": 6.0,
			"pos_a": Vector3(-3.8, 0.6, 3.6),
			"pos_b": Vector3(-4.2, -0.8, -2.5),
			"look_a": Vector3(0.0, -0.4, 0.0),
			"look_b": Vector3(0.0, -2.2, 0.0),
			"fov_a": 42.0,
			"fov_b": 52.0,
			"time_scale": 0.72,
			"speaker": "[ДИСПЕТЧЕР МИРА // СРОЧНО]",
			"speaker_color": Color(0.35, 0.90, 1.0),
			"title": "ТРЕВОГА: ЛУЧ СКАНИРОВАНИЯ",
			"subtitle": "Пока синий луч дрона держит караван на прицеле, время до следующего штурма течёт ВДВОЕ быстрее!",
		},
		{
			"start": 6.0,
			"end": 9.0,
			"pos_a": Vector3(2.8, 1.4, -3.5),
			"pos_b": Vector3(5.2, 2.6, 4.8),
			"look_a": Vector3(0.0, 0.0, 0.0),
			"look_b": Vector3(0.0, -1.0, 0.0),
			"fov_a": 48.0,
			"fov_b": 58.0,
			"time_scale": 0.95,
			"speaker": "[СТАРЫЙ КУРЬЕР ТАРИК]",
			"speaker_color": Color(0.98, 0.72, 0.28),
			"title": "СБЕЙ ЕГО ДО НАЧАЛА ВОЛНЫ",
			"subtitle": "Стреляй по корпусу черепа — без наводчика орда не успеет собраться так быстро.",
		},
	]
	_start_cutscene("skull_drone", drone_node, segs, Callable(), true)

func play_biome_cutscene(caravan: Node3D, biome_id: String) -> void:
	if _biome_cs_played.has(biome_id) or _active or not is_instance_valid(caravan):
		return
	_biome_cs_played[biome_id] = true
	var segs: Array[Dictionary] = []
	match biome_id:
		"red_canyon":
			segs = [
				{
					"start": 0.0,
					"end": 3.5,
					"pos_a": Vector3(-14.0, 8.2, -14.0),
					"pos_b": Vector3(-5.5, 4.4, -10.5),
					"look_a": Vector3(0.0, 1.4, -4.0),
					"look_b": Vector3(0.0, 1.5, -7.0),
					"fov_a": 58.0,
					"fov_b": 48.0,
					"roll_a": -1.5,
					"roll_b": 0.5,
					"sfx_key": "desert_distant",
					"fade_cut": false,
					"speaker": "[КОМАНДИР БАШИР]",
					"speaker_color": Color(0.98, 0.74, 0.28),
					"title": "АКТ II // КРАСНЫЙ КАНЬОН ШАХДАД",
					"subtitle": "Здесь пролегла линия последнего прорыва. Десятки конвоев полегли между этими красными скалами.",
				},
				{
					"start": 3.5,
					"end": 7.0,
					"pos_a": Vector3(6.2, 3.2, -8.5),
					"pos_b": Vector3(4.2, 2.2, 2.5),
					"look_a": Vector3(-3.0, 1.6, -5.0),
					"look_b": Vector3(0.0, 1.4, -2.0),
					"fov_a": 48.0,
					"fov_b": 52.0,
					"speaker": "[ДИСПЕТЧЕР МИРА // 142.8 МГц]",
					"speaker_color": Color(0.35, 0.90, 1.0),
					"title": "ОСТОРОЖНО: СТРЕЛКИ И ФЛАНГОВЫЕ ГРУППЫ",
					"subtitle": "Местные отряды киборгов занимают укрытия за валунами, а быстрые Бегуны заходят с флангов. Не подрывай бочки у повозки!",
				},
				{
					"start": 7.0,
					"end": 10.5,
					"pos_a": Vector3(-3.8, 2.4, 5.2),
					"pos_b": Vector3(0.0, 2.1, 1.6),
					"look_a": Vector3(0.0, 1.4, -3.5),
					"look_b": Vector3(0.0, 1.4, -6.0),
					"fov_a": 52.0,
					"fov_b": 64.0,
					"speaker": "[КОМАНДИР БАШИР]",
					"speaker_color": Color(0.98, 0.74, 0.28),
					"title": "ЦЕЛЬ: ПРОЙТИ КАНЬОН И ОХОТНИКА «КОЛОСС-04»",
					"subtitle": "Наши сканеры ловят тяжёлую подпись впереди. Держи бронебойные наготове!",
				},
			]
		"ash_wasteland":
			segs = [
				{
					"start": 0.0,
					"end": 3.5,
					"pos_a": Vector3(-13.5, 7.5, -13.0),
					"pos_b": Vector3(-5.0, 3.8, -9.0),
					"look_a": Vector3(0.0, 1.4, -4.0),
					"look_b": Vector3(0.0, 1.5, -7.0),
					"fov_a": 56.0,
					"fov_b": 48.0,
					"sfx_key": "cyber_hydraulic",
					"fade_cut": false,
					"speaker": "[СТАРЫЙ КУРЬЕР ТАРИК]",
					"speaker_color": Color(0.98, 0.72, 0.28),
					"title": "АКТ III // ВЫЖЖЕННАЯ ПУСТОШЬ",
					"subtitle": "Когда сгорели сборочные заводы, небо здесь почернело навеки. Всё вокруг пропитано кислотой и пеплом.",
				},
				{
					"start": 3.5,
					"end": 7.0,
					"pos_a": Vector3(5.8, 2.8, -8.0),
					"pos_b": Vector3(-4.2, 2.4, 2.0),
					"look_a": Vector3(0.0, 1.4, -3.5),
					"look_b": Vector3(0.0, 1.5, -3.5),
					"fov_a": 48.0,
					"fov_b": 54.0,
					"speaker": "[СЕТЬ «ЗАР-9» // ТРЕВОГА]",
					"speaker_color": Color(1.0, 0.32, 0.22),
					"title": "АКТИВАЦИЯ СПЕЦОТРЯДОВ СЕКТОРА",
					"subtitle": "...ВЫПУСТИТЬ КРИКУНОВ, ПОДРЫВНИКОВ И ЛАЗЕРНЫХ СТРЕЛКОВ. УНИЧТОЖИТЬ НОСИТЕЛЯ «ТИШИНЫ-0»...",
				},
				{
					"start": 7.0,
					"end": 10.5,
					"pos_a": Vector3(3.2, 2.2, 5.0),
					"pos_b": Vector3(0.0, 2.0, 1.6),
					"look_a": Vector3(0.0, 1.4, -4.0),
					"look_b": Vector3(0.0, 1.4, -6.0),
					"fov_a": 54.0,
					"fov_b": 64.0,
					"speaker": "[ДИСПЕТЧЕР МИРА // 142.8 МГц]",
					"speaker_color": Color(0.35, 0.90, 1.0),
					"title": "ОПАСНОСТЬ: КРАСНАЯ ЭМИ-МГЛА",
					"subtitle": "Если начнётся ЭМИ-буря, видимость упадёт до десяти шагов. Дотяни до Сектора Зар-9 и Белого моря!",
				},
			]
		_:
			segs = [
				{
					"start": 0.0,
					"end": 3.5,
					"pos_a": Vector3(-15.0, 8.8, -14.0),
					"pos_b": Vector3(-6.0, 4.2, -10.0),
					"look_a": Vector3(0.0, 1.4, -5.0),
					"look_b": Vector3(0.0, 1.5, -8.0),
					"fov_a": 60.0,
					"fov_b": 50.0,
					"sfx_key": "desert_distant",
					"fade_cut": false,
					"speaker": "[ФОРПОСТ «ВРАТА ТЕГЕРАНА»]",
					"speaker_color": Color(0.40, 1.0, 0.55),
					"title": "АКТ IV // БЕЛОЕ МОРЕ · СОЛОНЧАК",
					"subtitle": "Соляная пустыня перед последним рубежом человечества. На горизонте уже видны прожекторы Врат Тегерана!",
				},
				{
					"start": 3.5,
					"end": 7.0,
					"pos_a": Vector3(5.5, 2.6, -7.5),
					"pos_b": Vector3(3.8, 2.0, 3.0),
					"look_a": Vector3(0.0, 1.4, -2.5),
					"look_b": Vector3(0.0, 1.4, -4.0),
					"fov_a": 48.0,
					"fov_b": 54.0,
					"speaker": "[ДИСПЕТЧЕР МИРА // 142.8 МГц]",
					"speaker_color": Color(0.35, 0.90, 1.0),
					"title": "ТЕРМИНАЛ «ТИШИНА-0» ГОТОВ К ПРИЁМУ",
					"subtitle": "Машинная сеть бросит на тебя всё, что у неё осталось. Не жалей гранат и ракет — это последний рывок!",
				},
				{
					"start": 7.0,
					"end": 10.5,
					"pos_a": Vector3(-2.6, 2.2, 5.2),
					"pos_b": Vector3(0.0, 2.0, 1.6),
					"look_a": Vector3(0.0, 1.4, -3.5),
					"look_b": Vector3(0.0, 1.4, -6.5),
					"fov_a": 54.0,
					"fov_b": 66.0,
					"speaker": "[ФОРПОСТ «ВРАТА ТЕГЕРАНА»]",
					"speaker_color": Color(0.40, 1.0, 0.55),
					"title": "ДО ШЛЮЗА ОСТАЛОСЬ 300 МЕТРОВ",
					"subtitle": "Довези крио-контейнер до ворот — и мы навсегда заглушим заводы пустыни.",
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
			"end": 3.4,
			"pos_a": Vector3(-11.5, 5.8, 9.5),
			"pos_b": Vector3(-4.5, 3.4, 2.5),
			"look_a": Vector3(0.0, 1.8, -4.0),
			"look_b": Vector3(0.0, 1.8, -7.5),
			"fov_a": 56.0,
			"fov_b": 48.0,
			"sfx_key": "campfire_loop",
			"fade_cut": false,
			"speaker": "[КОМАНДИР БАШИР // ГАРНИЗОН]",
			"speaker_color": Color(0.40, 1.0, 0.55),
			"title": "%s // ЗЕЛЁНЫЙ ПЕРИМЕТР" % camp_title.to_upper(),
			"subtitle": "Закрыть ворота! Караван внутри — в пределах стен штурмы орды остановлены, можно перевести дух.",
		},
		{
			"start": 3.4,
			"end": 6.8,
			"pos_a": Vector3(6.8, 2.6, -2.5),
			"pos_b": Vector3(-5.8, 2.2, -9.5),
			"look_a": Vector3(-2.5, 1.5, -7.0),
			"look_b": Vector3(2.5, 1.5, -7.0),
			"fov_a": 48.0,
			"fov_b": 50.0,
			"speaker": "[ОРУЖЕЙНИК ГАССАН]",
			"speaker_color": Color(0.98, 0.72, 0.28),
			"title": "ЛАГЕРЬ ТОРГОВЛИ И РЕМОНТА",
			"subtitle": "У Фарида купишь патроны и гранаты, я починю повозку и улучшу броню с колёсами, а у Башира возьмёшь новый груз.",
		},
		{
			"start": 6.8,
			"end": 10.2,
			"pos_a": Vector3(4.5, 3.2, -12.5),
			"pos_b": Vector3(0.0, 4.2, -4.0),
			"look_a": Vector3(0.0, 2.0, -22.0),
			"look_b": Vector3(0.0, 1.8, -16.0),
			"fov_a": 50.0,
			"fov_b": 58.0,
			"speaker": "[КОМАНДИР БАШИР // ГАРНИЗОН]",
			"speaker_color": Color(0.40, 1.0, 0.55),
			"title": "ВЫХОД НА ТРАКТ [E]",
			"subtitle": "Когда будешь готов к следующему этапу пути — открой северные ворота. За стенами снова начнётся охота.",
		},
	]
	_start_cutscene("outpost_arrival", camp_node, segs, Callable(), true)

func play_boss_cutscene(boss_node: Node3D) -> void:
	if _active or not is_instance_valid(boss_node):
		return
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 3.2,
			"pos_a": Vector3(-6.2, 2.8, 10.5),
			"pos_b": Vector3(-2.6, 1.85, 5.4),
			"look_a": Vector3(0.0, 2.0, 0.0),
			"look_b": Vector3(0.0, 2.2, 0.0),
			"fov_a": 54.0,
			"fov_b": 40.0,
			"roll_a": -3.0,
			"roll_b": 1.5,
			"shake": 0.14,
			"time_scale": 0.45,
			"sfx_key": "zombie_scream",
			"fade_cut": false,
			"speaker": "[СЕТЬ «ЗАР-9» // ПРОТОКОЛ ОХОТНИКА]",
			"speaker_color": Color(1.0, 0.25, 0.18),
			"title": "БОСС СЕКТОРА // «КОЛОСС-04»",
			"subtitle": "Автономный Джаггернаут выведен из стазиса. Приказ: растоптать караван и изъять ядро «ТИШИНА-0».",
		},
		{
			"start": 3.2,
			"end": 6.2,
			"pos_a": Vector3(3.2, 1.7, 5.0),
			"pos_b": Vector3(-3.0, 2.4, 6.2),
			"look_a": Vector3(0.0, 2.1, 0.0),
			"look_b": Vector3(0.0, 1.8, 0.0),
			"fov_a": 42.0,
			"fov_b": 48.0,
			"time_scale": 0.65,
			"speaker": "[КОМАНДИР БАШИР]",
			"speaker_color": Color(0.98, 0.74, 0.28),
			"title": "СЛАБАЯ ТОЧКА: ОПТИКА ЧЕРЕПА",
			"subtitle": "Его бронеплиты держат пули, но голова уязвима! Когда он зарычит — уходи в сторону от таранного рывка и ударной волны.",
		},
		{
			"start": 6.2,
			"end": 9.2,
			"pos_a": Vector3(3.6, 2.2, 6.8),
			"pos_b": Vector3(5.2, 3.0, 9.2),
			"look_a": Vector3(0.0, 1.8, 0.0),
			"look_b": Vector3(0.0, 1.6, 1.8),
			"fov_a": 48.0,
			"fov_b": 58.0,
			"time_scale": 0.90,
			"speaker": "[ДИСПЕТЧЕР МИРА]",
			"speaker_color": Color(0.35, 0.90, 1.0),
			"title": "ОТВЕДИ УДАР ОТ ПОВОЗКИ",
			"subtitle": "Стреляй по нему, чтобы отвлечь от каравана! За победу над Колоссом получишь патроны, аптечку и редкие запчасти.",
		},
	]
	_start_cutscene("boss_juggernaut", boss_node, segs, Callable(), true)

func play_victory_cutscene(caravan: Node3D, on_done: Callable = Callable()) -> void:
	if _active:
		skip_cutscene()
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 4.0,
			"pos_a": Vector3(-7.2, 2.8, -8.5),
			"pos_b": Vector3(6.2, 3.4, -5.8),
			"look_a": Vector3(0.0, 1.6, -1.8),
			"look_b": Vector3(0.0, 1.8, -1.2),
			"fov_a": 52.0,
			"fov_b": 48.0,
			"sfx_key": "campfire_loop",
			"fade_cut": false,
			"speaker": "[ФОРПОСТ «ВРАТА ТЕГЕРАНА»]",
			"speaker_color": Color(0.40, 1.0, 0.55),
			"title": "ФИНАЛ // ВОРОТА ТЕГЕРАНА",
			"subtitle": "Крио-контейнер «ТИШИНА-0» подключён к главному передатчику. Маяк форпоста выдержал осаду!",
		},
		{
			"start": 4.0,
			"end": 8.0,
			"pos_a": Vector3(6.2, 3.4, -5.8),
			"pos_b": Vector3(-3.5, 5.2, 4.5),
			"look_a": Vector3(0.0, 1.8, -1.2),
			"look_b": Vector3(0.0, 2.0, -4.5),
			"fov_a": 48.0,
			"fov_b": 56.0,
			"speaker": "[ДИСПЕТЧЕР МИРА // 142.8 МГц]",
			"speaker_color": Color(0.35, 0.90, 1.0),
			"title": "ИМПУЛЬС «ТИШИНА-0» АКТИВИРОВАН",
			"subtitle": "Сигнал пошёл по всей пустыне! Ретрансляторы ЗАР-9 гаснут один за другим, а спящие легионы больше не проснутся.",
		},
		{
			"start": 8.0,
			"end": 12.0,
			"pos_a": Vector3(-3.5, 5.2, 4.5),
			"pos_b": Vector3(0.0, 8.8, 14.5),
			"look_a": Vector3(0.0, 2.0, -4.5),
			"look_b": Vector3(0.0, 2.2, -8.0),
			"fov_a": 56.0,
			"fov_b": 62.0,
			"speaker": "[ХРОНИКА ТРАКТА]",
			"speaker_color": Color(0.98, 0.78, 0.32),
			"title": "МАРШРУТ ПРОЙДЕН — ПУСТЫНЯ СВОБОДНА",
			"subtitle": "Пока такие курьеры ведут караваны сквозь пески, человечество не проиграет. Спасибо за службу.",
		},
	]
	_start_cutscene("victory", caravan, segs, on_done, false)

func play_defeat_cutscene(caravan: Node3D, on_done: Callable = Callable()) -> void:
	if _active:
		skip_cutscene()
	var segs: Array[Dictionary] = [
		{
			"start": 0.0,
			"end": 4.0,
			"pos_a": Vector3(-4.2, 1.8, 4.2),
			"pos_b": Vector3(3.5, 3.2, 6.5),
			"look_a": Vector3(0.0, 1.2, -0.8),
			"look_b": Vector3(0.0, 1.3, -1.2),
			"fov_a": 48.0,
			"fov_b": 54.0,
			"time_scale": 0.70,
			"fade_cut": false,
			"speaker": "[ДИСПЕТЧЕР МИРА // ПОТЕРЯ СИГНАЛА]",
			"speaker_color": Color(1.0, 0.35, 0.25),
			"title": "КАРАВАН ПОТЕРЯН",
			"subtitle": "Повозка разбита, крио-контейнер «ТИШИНА-0» разгерметизирован... Связь с форпостом обрывается.",
		},
		{
			"start": 4.0,
			"end": 8.2,
			"pos_a": Vector3(3.5, 3.2, 6.5),
			"pos_b": Vector3(8.8, 7.6, 13.5),
			"look_a": Vector3(0.0, 1.3, -1.2),
			"look_b": Vector3(0.0, 1.5, -2.0),
			"fov_a": 54.0,
			"fov_b": 62.0,
			"speaker": "[ХРОНИКА ТРАКТА]",
			"speaker_color": Color(0.85, 0.78, 0.65),
			"title": "РЕЙС ОКОНЧЕН",
			"subtitle": "Пески забирают ещё один караван. Но завтра на тракт выйдет новый курьер.",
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

func advance_to_next_segment() -> void:
	if not _active:
		return
	var next_idx: int = _active_seg_idx + 1
	if next_idx < _segments.size():
		_elapsed = float(_segments[next_idx].get("start", _elapsed)) + 0.002
		_apply_frame(_elapsed)
	else:
		_finish_cutscene()

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if _elapsed < _skip_guard:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			skip_cutscene()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_SPACE, KEY_ENTER]:
			advance_to_next_segment()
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
		var was_started: bool = (_active_seg_idx >= 0)
		_active_seg_idx = seg_idx
		var ts: float = clampf(float(seg.get("time_scale", 1.0)), 0.25, 1.0)
		Engine.time_scale = ts if (not multiplayer.has_multiplayer_peer() or multiplayer.get_peers().is_empty()) else 1.0
		var sfx_key: String = str(seg.get("sfx_key", ""))
		if not sfx_key.is_empty() and is_inside_tree() and DisplayServer.get_name() != "headless":
			SfxBank.play_2d(get_tree(), sfx_key, -5.0, 0.94, 1.06)
		if was_started and bool(seg.get("fade_cut", true)) and _locked_hud and is_instance_valid(_locked_hud) and _locked_hud.has_method("pulse_cutscene_fade"):
			_locked_hud.pulse_cutscene_fade(0.80, 0.10, 0.22)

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
		var prog: float = clampf(t_sec / maxf(0.01, _duration), 0.0, 1.0)
		var shot_lbl: String = "КАДР %d / %d" % [seg_idx + 1, _segments.size()]
		var spk: String = str(seg.get("speaker", ""))
		var spk_col: Color = seg.get("speaker_color", Color(0.98, 0.78, 0.32)) as Color
		_locked_hud.update_cutscene_text(str(seg.get("title", "")), str(seg.get("subtitle", "")), spk, spk_col, prog, shot_lbl)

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
		var first_spk := str(_segments[0].get("speaker", "")) if not _segments.is_empty() else ""
		var first_col := (_segments[0].get("speaker_color", Color(0.98, 0.78, 0.32)) as Color) if not _segments.is_empty() else Color(0.98, 0.78, 0.32)
		_locked_hud.show_cutscene_overlay(first_title, first_sub, first_spk, first_col)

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
