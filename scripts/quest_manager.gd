extends Node

signal quest_changed
signal dialogue_requested(speaker: String, lines: Array)
signal notice_requested(text: String)
signal side_quest_changed

var player: Node3D
var targets: Dictionary = {}
var current_index := 0
var awaiting_dialogue := false
var current_speaker := ""
var current_lines: Array = []
var side_quest_active := false
var side_visited: Dictionary = {}
var side_locations: Array[String] = ["park", "market", "station"]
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

func setup(player_ref: Node3D, target_map: Dictionary) -> void:
	player = player_ref
	targets = target_map
	current_index = clampi(GameState.quest_index, 0, quest_definitions.size())
	quest_changed.emit()

func get_current_quest() -> Dictionary:
	if current_index >= quest_definitions.size():
		return {
			"id": "completed",
			"title": "Кампания пройдена",
			"description": "Касарги открыт для свободного исследования.",
			"npc": "",
			"lines": [],
		}
	return quest_definitions[current_index]

func get_target() -> Node3D:
	var quest := get_current_quest()
	var key := str(quest.get("npc", ""))
	if key.is_empty() or not targets.has(key):
		return null
	return targets[key] as Node3D

func get_target_position() -> Vector3:
	var target := get_target()
	if target == null:
		return Vector3.ZERO
	return target.global_position

func get_distance_to_target() -> float:
	var target := get_target()
	if player == null or target == null:
		return -1.0
	return player.global_position.distance_to(target.global_position)

func interact_with(npc: Node3D) -> bool:
	if awaiting_dialogue or player == null:
		return false
	var quest := get_current_quest()
	var expected := str(quest.get("npc", ""))
	var actual := str(npc.get_meta("quest_id", ""))
	if expected.is_empty():
		notice_requested.emit("Кампания пройдена. Город открыт для исследования.")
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

func global_distance_to(npc: Node3D) -> float:
	if player == null or npc == null:
		return 10000.0
	return player.global_position.distance_to(npc.global_position)

func finish_dialogue() -> void:
	if not awaiting_dialogue:
		return
	awaiting_dialogue = false
	current_lines.clear()
	current_index += 1
	GameState.quest_index = current_index
	if current_index == 1 and not side_quest_active:
		side_quest_active = true
		notice_requested.emit("Побочное задание: посетите парк, рынок и автовокзал.")
		side_quest_changed.emit()
	quest_changed.emit()
	if current_index >= quest_definitions.size():
		notice_requested.emit("Новая возможность: свободное исследование Касарги.")

func discover_location(location_id: String) -> void:
	if not side_quest_active or side_visited.has(location_id) or not side_locations.has(location_id):
		return
	side_visited[location_id] = true
	side_quest_changed.emit()
	if side_visited.size() >= side_locations.size():
		notice_requested.emit("Побочное задание выполнено: ты познал три облика Касарги.")

func get_side_quest_text() -> String:
	if not side_quest_active:
		return ""
	if side_visited.size() >= side_locations.size():
		return "Побочное задание выполнено: 3/3 локаций"
	return "Побочное задание «Три облика Касарги»: %d/3" % side_visited.size()
