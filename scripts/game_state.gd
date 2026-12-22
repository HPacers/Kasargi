extends Node

signal settings_changed

const SAVE_FILE := "user://kasargi_save.json"
const SETTINGS_FILE := "user://kasargi_settings.json"

var settings: Dictionary = {
	"quality": "medium",
	"camera_sensitivity": 1.0,
	"camera_distance": 7.5,
	"invert_camera_x": false,
	"invert_camera_y": false,
	"joystick_sensitivity": 1.0,
	"toggle_run": true,
	"hud_scale": 1.15,
	"button_layout": "right",
	"button_scale": 1.0,
	"button_opacity": 0.92,
	"show_pause_button": true,
	"show_camera_button": true,
	"speedometer_enabled": true,
	"minimap_enabled": true,
	"quest_markers": true,
	"npc_density": "full",
	"traffic_density": "full",
	"shadows": true,
	"fog": true,
	"ssao": true,
	"volume": 0.8,
	"music_volume": 0.8,
	"ambient_volume": 0.7,
	"effects_volume": 0.8,
	"time_speed": 1.0,
	"vsync": true,
}
var quest_index: int = 0
var play_time: float = 0.0
var continue_requested := false
var branch_flags: Dictionary = {}

func _ready() -> void:
	setup_audio_buses()
	load_settings()

func setup_audio_buses() -> void:
	for bus_name in ["Music", "Ambient", "Effects"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")

func _process(delta: float) -> void:
	play_time += delta

func save_game(world_position: Vector3, quest: int) -> bool:
	quest_index = quest
	var data := {
		"version": 2,
		"position": [world_position.x, world_position.y, world_position.z],
		"quest_index": quest_index,
		"play_time": play_time,
		"settings": settings,
		"branch_flags": branch_flags,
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
	if data.get("branch_flags") is Dictionary:
		branch_flags = data["branch_flags"].duplicate(true)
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

func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	save_settings()

func set_quality(value: String) -> void:
	set_setting("quality", value)

func set_camera_sensitivity(value: float) -> void:
	set_setting("camera_sensitivity", clampf(value, 0.2, 3.0))

func set_volume(value: float) -> void:
	set_setting("volume", clampf(value, 0.0, 1.0))

func reset_settings() -> void:
	settings = {
		"quality": "medium", "camera_sensitivity": 1.0, "camera_distance": 7.5,
		"invert_camera_x": false, "invert_camera_y": false, "joystick_sensitivity": 1.0,
		"toggle_run": true, "hud_scale": 1.15, "button_layout": "right", "button_scale": 1.0,
		"button_opacity": 0.92, "show_pause_button": true, "show_camera_button": true,
		"speedometer_enabled": true, "minimap_enabled": true, "quest_markers": true,
		"npc_density": "full", "traffic_density": "full", "shadows": true, "fog": true,
		"ssao": true, "volume": 0.8, "music_volume": 0.8, "ambient_volume": 0.7,
		"effects_volume": 0.8, "time_speed": 1.0, "vsync": true,
	}
	save_settings()
