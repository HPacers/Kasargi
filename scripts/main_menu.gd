extends Control

var music: AudioStreamPlayer
var continue_button: Button
var audio_enabled := true
var settings_overlay: ColorRect
var settings_panel: PanelContainer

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
	continue_button = make_menu_button("Продолжить", Vector2(116.0, 350.0), continue_game)
	continue_button.disabled = GameState.read_save().is_empty()
	make_menu_button("Новая игра", Vector2(116.0, 422.0), start_new_game)
	make_menu_button("Настройки", Vector2(116.0, 494.0), show_settings)
	make_menu_button("Выйти", Vector2(116.0, 566.0), quit_game)
	var footer := Label.new()
	footer.text = "Godot 4.5.1  •  Android ARM64"
	footer.position = Vector2(116.0, 660.0)
	footer.add_theme_font_size_override("font_size", 16)
	footer.add_theme_color_override("font_color", Color(0.45, 0.58, 0.68))
	add_child(footer)
	music = AudioStreamPlayer.new()
	music.stream = load("res://assets/audio/menu_music.wav") as AudioStream
	music.volume_db = -20.0
	music.bus = "Music"
	add_child(music)
	GameState.settings_changed.connect(apply_menu_settings)
	apply_menu_settings()
	music.finished.connect(loop_music)
	if audio_enabled:
		music.play()

func make_menu_button(text_value: String, position_value: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = position_value
	button.size = Vector2(340.0, 66.0)
	button.add_theme_font_size_override("font_size", 25)
	button.pressed.connect(callback)
	add_child(button)
	return button

func loop_music() -> void:
	if audio_enabled and music != null:
		music.play()

func show_settings() -> void:
	if settings_overlay != null:
		settings_overlay.visible = true
		return
	settings_overlay = ColorRect.new()
	settings_overlay.color = Color(0.015, 0.025, 0.045, 0.94)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(settings_overlay)
	settings_panel = PanelContainer.new()
	settings_panel.anchor_left = 0.5
	settings_panel.anchor_right = 0.5
	settings_panel.anchor_top = 0.5
	settings_panel.anchor_bottom = 0.5
	settings_panel.offset_left = -310.0
	settings_panel.offset_right = 310.0
	settings_panel.offset_top = -300.0
	settings_panel.offset_bottom = 300.0
	settings_overlay.add_child(settings_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560.0, 0.0)
	scroll.add_child(box)
	var title := Label.new()
	title.text = "Настройки игры"
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)
	menu_option("Графика", "quality", ["Низкое", "Среднее", "Высокое"], ["low", "medium", "high"], box)
	menu_option("NPC", "npc_density", ["Мало", "Средне", "Много", "Все"], ["low", "medium", "high", "full"], box)
	menu_option("Транспорт", "traffic_density", ["Мало", "Средне", "Много", "Все"], ["low", "medium", "high", "full"], box)
	menu_option("Расположение кнопок", "button_layout", ["Справа", "Слева", "По центру"], ["right", "left", "center"], box)
	menu_slider("Размер кнопок", "button_scale", 0.8, 1.8, 0.05, box)
	menu_slider("Прозрачность кнопок", "button_opacity", 0.35, 1.0, 0.05, box)
	menu_check("Показывать кнопку паузы", "show_pause_button", box)
	menu_check("Показывать кнопку камеры", "show_camera_button", box)
	menu_check("Показывать спидометр", "speedometer_enabled", box)
	menu_slider("Чувствительность камеры", "camera_sensitivity", 0.2, 3.0, 0.1, box)
	menu_slider("Дистанция камеры", "camera_distance", 4.0, 16.0, 0.5, box)
	menu_slider("Чувствительность джойстика", "joystick_sensitivity", 0.5, 2.0, 0.1, box)
	menu_slider("Размер интерфейса", "hud_scale", 0.85, 1.5, 0.05, box)
	menu_slider("Общая громкость", "volume", 0.0, 1.0, 0.05, box)
	menu_slider("Музыка", "music_volume", 0.0, 1.0, 0.05, box)
	menu_slider("Городской фон", "ambient_volume", 0.0, 1.0, 0.05, box)
	menu_slider("Эффекты", "effects_volume", 0.0, 1.0, 0.05, box)
	menu_slider("Скорость времени суток", "time_speed", 0.0, 3.0, 0.1, box)
	menu_check("Инвертировать камеру по X", "invert_camera_x", box)
	menu_check("Инвертировать камеру по Y", "invert_camera_y", box)
	menu_check("Бег переключателем", "toggle_run", box)
	menu_check("Показывать мини-карту", "minimap_enabled", box)
	menu_check("Показывать маркеры заданий", "quest_markers", box)
	menu_check("Тени", "shadows", box)
	menu_check("Туман", "fog", box)
	menu_check("Ambient Occlusion", "ssao", box)
	menu_check("Вертикальная синхронизация", "vsync", box)
	var reset := Button.new()
	reset.text = "Сбросить настройки"
	reset.custom_minimum_size = Vector2(400.0, 50.0)
	reset.pressed.connect(func() -> void:
		GameState.reset_settings()
		settings_overlay.queue_free()
		settings_overlay = null
		show_settings()
		apply_menu_settings()
	)
	box.add_child(reset)
	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(400.0, 50.0)
	back.pressed.connect(func() -> void: settings_overlay.visible = false)
	box.add_child(back)

func menu_option(label_text: String, key: String, labels: Array, values: Array, parent: Node) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(280.0, 0.0)
	row.add_child(label)
	var option := OptionButton.new()
	for i in range(labels.size()):
		option.add_item(str(labels[i]), i)
	option.select(maxi(0, values.find(GameState.settings.get(key))))
	option.item_selected.connect(menu_option_selected.bind(key, values))
	row.add_child(option)
	parent.add_child(row)

func menu_slider(label_text: String, key: String, minimum: float, maximum: float, step: float, parent: Node) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(280.0, 0.0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.custom_minimum_size = Vector2(240.0, 0.0)
	slider.set_value_no_signal(float(GameState.settings.get(key)))
	slider.value_changed.connect(menu_slider_changed.bind(key))
	row.add_child(slider)
	parent.add_child(row)

func menu_check(label_text: String, key: String, parent: Node) -> void:
	var check := CheckBox.new()
	check.text = label_text
	check.set_pressed_no_signal(bool(GameState.settings.get(key)))
	check.toggled.connect(menu_check_changed.bind(key))
	parent.add_child(check)

func menu_option_selected(index: int, key: String, values: Array) -> void:
	GameState.set_setting(key, values[index])
	apply_menu_settings()

func menu_slider_changed(value: float, key: String) -> void:
	GameState.set_setting(key, value)
	apply_menu_settings()

func menu_check_changed(value: bool, key: String) -> void:
	GameState.set_setting(key, value)
	apply_menu_settings()

func apply_menu_settings() -> void:
	var master := float(GameState.settings.get("volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.001)))
	for entry in [["Music", "music_volume"], ["Ambient", "ambient_volume"], ["Effects", "effects_volume"]]:
		var bus_index := AudioServer.get_bus_index(str(entry[0]))
		if bus_index >= 0:
			var value := float(GameState.settings.get(str(entry[1]), 0.8))
			AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(value, 0.001)))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(GameState.settings.get("vsync", true)) else DisplayServer.VSYNC_DISABLED)

func start_new_game() -> void:
	GameState.quest_index = 0
	GameState.branch_flags.clear()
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
