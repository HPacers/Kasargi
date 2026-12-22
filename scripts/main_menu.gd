extends Control

var music: AudioStreamPlayer
var continue_button: Button
var audio_enabled := true

func _ready() -> void:
	audio_enabled = DisplayServer.get_name() != "headless"
	var background := ColorRect.new()
	background.color = Color(0.025, 0.055, 0.09)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var accent := ColorRect.new()
	accent.color = Color(0.12, 0.55, 0.62)
	accent.position = Vector2(0.0, 0.0)
	accent.size = Vector2(1280.0, 8.0)
	add_child(accent)
	var title := Label.new()
	title.text = "KASARGI"
	title.position = Vector2(110.0, 145.0)
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Открытый город Базазю"
	subtitle.position = Vector2(116.0, 240.0)
	subtitle.add_theme_font_size_override("font_size", 28)
	subtitle.add_theme_color_override("font_color", Color(0.55, 0.85, 0.88))
	add_child(subtitle)
	var description := Label.new()
	description.text = "Исследуй Касарги. Встреться с Айной у фонтана."
	description.position = Vector2(116.0, 292.0)
	description.add_theme_font_size_override("font_size", 20)
	description.add_theme_color_override("font_color", Color(0.75, 0.82, 0.88))
	add_child(description)
	continue_button = make_menu_button("Продолжить", Vector2(116.0, 380.0), continue_game)
	continue_button.disabled = GameState.read_save().is_empty()
	make_menu_button("Новая игра", Vector2(116.0, 452.0), start_new_game)
	make_menu_button("Выйти", Vector2(116.0, 524.0), quit_game)
	var footer := Label.new()
	footer.text = "Godot 4.5.1  •  Android ARM64"
	footer.position = Vector2(116.0, 640.0)
	footer.add_theme_font_size_override("font_size", 16)
	footer.add_theme_color_override("font_color", Color(0.45, 0.58, 0.68))
	add_child(footer)
	music = AudioStreamPlayer.new()
	music.stream = load("res://assets/audio/menu_music.wav") as AudioStream
	music.volume_db = -20.0
	add_child(music)
	music.finished.connect(loop_music)
	if audio_enabled:
		music.play()

func make_menu_button(text_value: String, position_value: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = position_value
	button.size = Vector2(300.0, 58.0)
	button.add_theme_font_size_override("font_size", 23)
	button.pressed.connect(callback)
	add_child(button)
	return button

func loop_music() -> void:
	if audio_enabled and music != null:
		music.play()

func start_new_game() -> void:
	GameState.quest_index = 0
	GameState.play_time = 0.0
	GameState.continue_requested = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func continue_game() -> void:
	var data := GameState.read_save()
	if data.is_empty():
		return
	GameState.apply_save(data)
	GameState.continue_requested = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func quit_game() -> void:
	get_tree().quit()

func _exit_tree() -> void:
	if music != null:
		music.stop()
		music.stream = null
