extends Node
class_name StoryDirector

## Режиссёр сюжетной кампании «Идёт Караван из Ирана»:
## отслеживает продвижение каравана по 4 актам, запускает плашки глав,
## биомные катсцены, обновляет текущую цель на HUD и реакции радио/NPC.

var current_act: int = 1
var current_act_title: String = "АКТ I // ЗОЛОТЫЕ ДЮНЫ"
var current_objective: String = "Сопроводи крио-груз «ТИШИНА-0» к Аванпосту «Соляные Врата» (720м)"

var _triggered_acts: Dictionary = {1: true}
var _datapad_milestones: Dictionary = {}
var _check_timer: float = 0.0
var _hud_synced_once: bool = false

func _enter_tree() -> void:
	add_to_group("story_director")

func _ready() -> void:
	call_deferred("_sync_hud_objective")

func _process(delta: float) -> void:
	if not _hud_synced_once:
		_hud_synced_once = true
		_sync_hud_objective()

	_check_timer += delta
	if _check_timer < 0.45:
		return
	_check_timer = 0.0
	if not is_inside_tree():
		return

	var caravan := get_tree().get_first_node_in_group("caravan") as Node3D
	if not caravan or not is_instance_valid(caravan) or caravan.get("is_destroyed") == true:
		return

	var dist: float = absf(caravan.global_position.z)

	if dist >= 1850.0 and not _triggered_acts.has(4):
		_enter_act(4, "АКТ IV // БЕЛОЕ МОРЕ", "Солончак перед Вратами Тегерана", "Прорвись через соляную пустыню и доставь код «ТИШИНА-0» к форпосту!", "salt_flats", caravan)
	elif dist >= 1250.0 and not _triggered_acts.has(3):
		_enter_act(3, "АКТ III // ВЫЖЖЕННАЯ ПУСТОШЬ", "Пепел старой войны и сеть ЗАР-9", "Пройди токсичную зону пепла, избегай красной ЭМИ-мглы и дойди до Сектора Зар-9", "ash_wasteland", caravan)
	elif dist >= 550.0 and not _triggered_acts.has(2):
		_enter_act(2, "АКТ II // КРАСНЫЙ КАНЬОН", "Рубеж охотника «Колосс-04»", "Пересеки Красный каньон и будь готов к встрече с Последним Джаггернаутом", "red_canyon", caravan)

func _enter_act(act_num: int, title: String, subtitle: String, objective: String, biome_id: String, caravan: Node3D) -> void:
	_triggered_acts[act_num] = true
	current_act = act_num
	current_act_title = title
	current_objective = objective
	_sync_hud_objective()

	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p):
			var hud := p.get_node_or_null("HUD")
			if hud and hud.has_method("show_chapter_banner"):
				hud.show_chapter_banner(title, subtitle)

	var cm := get_tree().get_first_node_in_group("cutscene_manager")
	if cm and cm.has_method("play_biome_cutscene") and not CutsceneManager.is_cutscene_active(get_tree()):
		cm.play_biome_cutscene(caravan, biome_id)

func _sync_hud_objective() -> void:
	if not is_inside_tree():
		return
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p):
			var hud := p.get_node_or_null("HUD")
			if hud and hud.has_method("update_story_objective"):
				hud.update_story_objective(current_act_title, current_objective)

func on_datapad_collected(total_collected: int) -> void:
	if _datapad_milestones.has(total_collected):
		return
	var radio := get_tree().get_first_node_in_group("radio_chronicle")
	if not radio or not radio.has_method("trigger_event_transmission"):
		return
	match total_collected:
		3:
			_datapad_milestones[3] = true
			radio.trigger_event_transmission("РАСШИФРОВКА МИРЫ // 3 ПЛАНШЕТА", "Курьер, по твоим логам код «ТИШИНА-0» — это импульсный ключ отключения спящих заводов ЗАР-9. Береги повозку!", Color(0.95, 0.82, 0.30))
		6:
			_datapad_milestones[6] = true
			radio.trigger_event_transmission("РАСШИФРОВКА МИРЫ // 6 ПЛАНШЕТОВ", "Шесть архивов собрано! Мы видим старые ретрансляторы ЗАР-9 — они всё ещё пытаются разбудить спящие гарнизоны.", Color(0.95, 0.65, 0.25))
		10:
			_datapad_milestones[10] = true
			radio.trigger_event_transmission("СЕКРЕТНЫЙ КАНАЛ // ВРАТА ТЕГЕРАНА", "Полный архив тракта восстановлен! На Вратах Тегерана уже готовят приёмный шлюз для твоей повозки.", Color(0.35, 1.0, 0.60))

func on_boss_defeated() -> void:
	current_objective = "Путь через сектор открыт! Веди караван к следующему форпосту"
	_sync_hud_objective()

func get_story_context() -> Dictionary:
	return {
		"act": current_act,
		"act_title": current_act_title,
		"objective": current_objective,
	}
