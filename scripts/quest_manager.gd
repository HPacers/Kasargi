extends Node

signal quest_changed
signal dialogue_requested(speaker: String, lines: Array)
signal notice_requested(text: String)
signal side_quest_changed

var player: Node3D
var targets: Dictionary = {}
var location_positions: Dictionary = {}
var current_index := 0
var awaiting_dialogue := false
var current_speaker := ""
var current_lines: Array = []
var side_quest_active := false
var side_visited: Dictionary = {}
var side_locations: Array[String] = ["park", "market", "station"]
var branch_active := false
var branch_objective_active := false
var current_branch := ""
var pending_branch := ""
var quest_definitions: Array[Dictionary] = [
	{
		"id": "meet_aina",
		"title": "Поговори с Айной возле фонтана",
		"description": "Найди городской парк, подойди к Айне и нажми кнопку взаимодействия.",
		"npc": "aina",
		"lines": [
			"Айна: Здравствуй! Ты только что оказался в Касарги?",
			"Ты: Да. Где я нахожусь?",
			"Айна: Это городской парк Базазю. Сначала познакомимся с городом, а потом пойдём к рынку.",
		],
	},
	{
		"id": "deliver_package",
		"title": "Доставь посылку на рынок",
		"description": "Найди продавца на рынке и передай ему посылку от Айны.",
		"npc": "seller",
		"lines": [
			"Айна: Возьми эту посылку к продавцу на рынке. Не оставляй её без присмотра.",
			"Ты: Хорошо, сейчас отправлюсь туда.",
		],
	},
	{
		"id": "visit_station",
		"title": "Спроси водителя на автовокзале",
		"description": "Доберись до старого автовокзала и поговори с водителем.",
		"npc": "driver",
		"lines": [
			"Водитель: Автовокзал Касарги. Автобусы идут по расписанию, но город ждёт тех, кто просто идёт пешком.",
			"Ты: Тогда я продолжу пешком и осмотрю районы.",
		],
	},
	{
		"id": "return_aina",
		"title": "Вернись к Айне",
		"description": "Расскажи Айне о своих впечатлениях от города у фонтана.",
		"npc": "aina",
		"lines": [
			"Айна: ты увидел, как живёт Касарги?",
			"Ты: Да. Здесь есть свои истории в каждом районе.",
			"Айна: Отлично. Теперь город принадлежит и тебе. Исследуй его!",
		],
	},
]
var branch_definitions: Dictionary = {
	"market": {
		"npc": "seller", "location": "shop_gleb",
		"title": "Посылка для «Глебонтонова»",
		"description": "Поговори с продавцом на рынке и возьми посылку для «Глебонтонова».",
		"objective": "Доставь посылку в магазин «Глебонтонов».",
		"lines": ["Продавец: Эта посылка предназначена «Глебонтонову». Доставь её прямо в магазин.", "Ты: Я дойду до «Глебонтонова»."],
	},
	"station": {
		"npc": "driver", "location": "golden_keys",
		"title": "Маршрут на «Золотые Ключи»",
		"description": "Спроси водителя о северном маршруте.",
		"objective": "Проверь остановку на «Золотых Ключах».",
		"lines": ["Водитель: Северный маршрут проходит мимо «Золотых Ключей». Проверь, работает ли остановка.", "Ты: Обязательно проверю."],
	},
	"park": {
		"npc": "aina", "location": "a_frame",
		"title": "Встреча у А-фрейма",
		"description": "Поговори с Айной о встрече в центре.",
		"objective": "Встреться с Айной у А-фрейма.",
		"lines": ["Айна: Хочешь показать мне центр? Встретимся у А-фрейма.", "Ты: Договорились, буду там."],
	},
	"electronics": {
		"npc": "electronics", "location": "shop_baz",
		"title": "Техника для «БазХозТова»",
		"description": "Поговори с продавцом «Электрожизни».",
		"objective": "Передай технику в хозяйственный магазин «БазХозТов».",
		"lines": ["Продавец: Нам нужны батарейки и кабели для «БазХозТова». Поможешь доставить?", "Ты: Да, отвезу."],
	},
	"villa": {
		"npc": "villa", "location": "gas_station",
		"title": "Запасы для южной виллы",
		"description": "Поговори с хозяином виллы в южном районе.",
		"objective": "Купи запасы на АЗС «Газпромнефть» для виллы.",
		"lines": ["Хозяин: Готовлюсь к выходным на вилле. Заедь на АЗС за водой и продуктами.", "Ты: Сделаю это."],
	},
}

func setup(player_ref: Node3D, target_map: Dictionary, location_map: Dictionary = {}) -> void:
	player = player_ref
	targets = target_map
	location_positions = location_map
	current_index = clampi(GameState.quest_index, 0, quest_definitions.size())
	branch_active = false
	branch_objective_active = false
	current_branch = ""
	pending_branch = ""
	quest_changed.emit()

func apply_saved_state() -> void:
	current_index = clampi(GameState.quest_index, 0, quest_definitions.size())
	branch_active = false
	branch_objective_active = false
	current_branch = ""
	pending_branch = ""
	awaiting_dialogue = false
	current_lines.clear()
	quest_changed.emit()

func get_current_quest() -> Dictionary:
	if current_index < quest_definitions.size():
		return quest_definitions[current_index]
	if branch_active and branch_definitions.has(current_branch):
		var definition: Dictionary = branch_definitions[current_branch].duplicate(true)
		definition["description"] = str(definition["objective"]) if branch_objective_active else str(definition["description"])
		return definition
	return {
		"id": "branch_hub",
		"title": "Выбери историю Касарги",
		"description": "Поговори с продавцом, водителем, Айной, техником или хозяином виллы. Каждая ветка требует поездки к своей цели.",
		"npc": "seller",
		"lines": [],
	}

func get_target() -> Node3D:
	if branch_active and branch_objective_active:
		return null
	var quest := get_current_quest()
	var key := str(quest.get("npc", ""))
	if key.is_empty() or not targets.has(key):
		return null
	return targets[key] as Node3D

func get_target_position() -> Vector3:
	if branch_active and branch_objective_active and branch_definitions.has(current_branch):
		var location := str(branch_definitions[current_branch].get("location", ""))
		if location_positions.has(location):
			return location_positions[location]
	var target := get_target()
	if target == null:
		return Vector3.ZERO
	return target.global_position

func has_quest_marker() -> bool:
	return get_target() != null or (branch_active and branch_objective_active)

func get_location_ids() -> Array[String]:
	var ids: Array[String] = ["park", "market", "station", "business", "south_villas", "shop_gleb", "shop_baz", "shop_electro"]
	for branch_id in branch_definitions:
		var location := str(branch_definitions[branch_id].get("location", ""))
		if not location.is_empty() and not ids.has(location):
			ids.append(location)
	return ids

func get_distance_to_target() -> float:
	if player == null:
		return -1.0
	if branch_active and branch_objective_active:
		return player.global_position.distance_to(get_target_position())
	var target := get_target()
	if target == null:
		return -1.0
	return player.global_position.distance_to(target.global_position)

func interact_with(npc: Node3D) -> bool:
	if awaiting_dialogue or player == null:
		return false
	if current_index >= quest_definitions.size():
		return interact_with_branch(npc)
	var quest := get_current_quest()
	var expected := str(quest.get("npc", ""))
	var actual := str(npc.get_meta("quest_id", ""))
	if expected.is_empty():
		notice_requested.emit("С этим персонажем пока не нужно взаимодействовать.")
		return false
	if actual != expected:
		notice_requested.emit("С этим персонажем пока не нужно взаимодействовать.")
		return false
	if global_distance_to(npc) > 3.5:
		notice_requested.emit("Подойди ближе, чтобы начать диалог.")
		return false
	awaiting_dialogue = true
	current_speaker = npc.get_interaction_name()
	current_lines = quest.get("lines", [])
	dialogue_requested.emit(current_speaker, current_lines)
	return true

func interact_with_branch(npc: Node3D) -> bool:
	var actual := str(npc.get_meta("quest_id", ""))
	if global_distance_to(npc) > 3.5:
		notice_requested.emit("Подойди ближе, чтобы начать диалог.")
		return false
	if branch_active:
		if branch_objective_active:
			notice_requested.emit("Сначала выполните цель текущей ветки.")
			return false
		var definition: Dictionary = branch_definitions[current_branch]
		if actual != str(definition["npc"]):
			notice_requested.emit("С этим персонажем сейчас не нужно взаимодействовать.")
			return false
		awaiting_dialogue = true
		current_speaker = npc.get_interaction_name()
		current_lines = definition["lines"]
		pending_branch = current_branch
		dialogue_requested.emit(current_speaker, current_lines)
		return true
	for branch_id in branch_definitions:
		var definition: Dictionary = branch_definitions[branch_id]
		if str(definition["npc"]) != actual:
			continue
		if GameState.branch_flags.has(branch_id):
			notice_requested.emit("Эта история уже завершена. Выберите другую ветку.")
			return false
		current_branch = branch_id
		branch_active = true
		branch_objective_active = false
		pending_branch = branch_id
		awaiting_dialogue = true
		current_speaker = npc.get_interaction_name()
		current_lines = definition["lines"]
		dialogue_requested.emit(current_speaker, current_lines)
		quest_changed.emit()
		return true
	notice_requested.emit("С этим персонажем пока не нужно взаимодействовать.")
	return false

func global_distance_to(npc: Node3D) -> float:
	if player == null or npc == null:
		return 10000.0
	return player.global_position.distance_to(npc.global_position)

func finish_dialogue() -> void:
	if not awaiting_dialogue:
		return
	awaiting_dialogue = false
	current_lines.clear()
	if not pending_branch.is_empty():
		branch_objective_active = true
		notice_requested.emit("Новая цель: " + str(branch_definitions[current_branch]["objective"]))
		pending_branch = ""
		quest_changed.emit()
		return
	current_index += 1
	GameState.quest_index = current_index
	if current_index == 1 and not side_quest_active:
		side_quest_active = true
		notice_requested.emit("Побочное задание: посетите парк, рынок и автовокзал.")
		side_quest_changed.emit()
	quest_changed.emit()
	if current_index >= quest_definitions.size():
		notice_requested.emit("Основной маршрут пройден. Теперь можно выбрать одну из пяти сюжетных веток.")

func discover_location(location_id: String) -> void:
	if branch_active and branch_objective_active and branch_definitions.has(current_branch):
		var definition: Dictionary = branch_definitions[current_branch]
		if str(definition["location"]) == location_id:
			var completed_branch := current_branch
			branch_objective_active = false
			branch_active = false
			current_branch = ""
			GameState.branch_flags[completed_branch] = true
			notice_requested.emit("Ветка «" + str(definition["title"]) + "» завершена. Можно выбрать следующую историю.")
			quest_changed.emit()
			side_quest_changed.emit()
			return
	if not side_quest_active or side_visited.has(location_id) or not side_locations.has(location_id):
		return
	side_visited[location_id] = true
	side_quest_changed.emit()
	if side_visited.size() >= side_locations.size():
		notice_requested.emit("Побочное задание выполнено: ты познал три облика Касарги.")

func get_side_quest_text() -> String:
	var text := ""
	if side_quest_active:
		if side_visited.size() >= side_locations.size():
			text = "Побочное задание выполнено: 3/3 локаций"
		else:
			text = "Побочное задание «Три облика Касарги»: %d/3" % side_visited.size()
	if not GameState.branch_flags.is_empty():
		text += ("\n" if not text.is_empty() else "") + "Сюжетные ветки: %d/5" % GameState.branch_flags.size()
	return text
