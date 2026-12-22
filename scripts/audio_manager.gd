extends Node

var ambient: AudioStreamPlayer
var music: AudioStreamPlayer
var footstep_player: AudioStreamPlayer
var engine_player: AudioStreamPlayer
var quest_player: AudioStreamPlayer
var interaction_player: AudioStreamPlayer
var engine_active := false
var audio_enabled := true

func _ready() -> void:
	audio_enabled = DisplayServer.get_name() != "headless"
	ambient = make_player("res://assets/audio/ambient_city.wav", -18.0)
	music = make_player("res://assets/audio/menu_music.wav", -24.0)
	footstep_player = make_player("res://assets/audio/footstep.wav", -12.0)
	engine_player = make_player("res://assets/audio/engine.wav", -16.0)
	quest_player = make_player("res://assets/audio/quest.wav", -10.0)
	interaction_player = make_player("res://assets/audio/interaction.wav", -14.0)
	if audio_enabled:
		ambient.play()
		music.play()
	apply_volume()

func make_player(path: String, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream := load(path) as AudioStream
	if stream != null:
		player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	return player

func _process(_delta: float) -> void:
	if not audio_enabled:
		return
	if ambient != null and not ambient.playing and ambient.stream != null:
		ambient.play()
	if music != null and not music.playing and music.stream != null:
		music.play()
	if engine_active and engine_player != null and not engine_player.playing and engine_player.stream != null:
		engine_player.play()
	if not engine_active and engine_player != null and engine_player.playing:
		engine_player.stop()

func apply_volume() -> void:
	var volume := float(GameState.settings.get("volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))

func play_footstep() -> void:
	if audio_enabled and footstep_player != null:
		footstep_player.play()

func play_interaction() -> void:
	if audio_enabled and interaction_player != null:
		interaction_player.play()

func play_quest() -> void:
	if audio_enabled and quest_player != null:
		quest_player.play()

func set_engine_active(value: bool) -> void:
	engine_active = value and audio_enabled
	if not value and engine_player != null:
		engine_player.stop()

func _exit_tree() -> void:
	var players: Array[AudioStreamPlayer] = [ambient, music, footstep_player, engine_player, quest_player, interaction_player]
	for player in players:
		if player != null:
			player.stop()
			player.stream = null
