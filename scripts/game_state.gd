extends Node

signal settings_changed

const SAVE_FILE := "user://kasargi_save.json"
const SETTINGS_FILE := "user://kasargi_settings.json"

var settings: Dictionary = {
	"quality": "medium",
	"camera_sensitivity": 1.0,
	"volume": 0.8,
}
var quest_index: int = 0
var play_time: float = 0.0
var continue_requested := false

func _ready() -> void:
	load_settings()

func _process(delta: float) -> void:
	play_time += delta

func save_game(world_position: Vector3, quest: int) -> bool:
	quest_index = quest
	var data := {
		"version": 1,
		"position": [world_position.x, world_position.y, world_position.z],
		"quest_index": quest_index,
		"play_time": play_time,
		"settings": settings,
	}
	var file := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true

func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_FILE):
		return {}
	var file := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}

func apply_save(data: Dictionary) -> void:
	quest_index = int(data.get("quest_index", 0))
	play_time = float(data.get("play_time", 0.0))
	if data.get("settings") is Dictionary:
		settings.merge(data["settings"], true)
	settings_changed.emit()

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_FILE):
		return
	var file := FileAccess.open(SETTINGS_FILE, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		settings.merge(parsed, true)

func save_settings() -> void:
	var file := FileAccess.open(SETTINGS_FILE, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(settings, "\t"))
	settings_changed.emit()

func set_quality(value: String) -> void:
	settings["quality"] = value
	save_settings()

func set_camera_sensitivity(value: float) -> void:
	settings["camera_sensitivity"] = clampf(value, 0.2, 3.0)
	save_settings()

func set_volume(value: float) -> void:
	settings["volume"] = clampf(value, 0.0, 1.0)
	save_settings()
