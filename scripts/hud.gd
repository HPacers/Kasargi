extends CanvasLayer

const Joystick = preload("res://scripts/virtual_joystick.gd")
const Minimap = preload("res://scripts/minimap.gd")

var main: Node
var player: Node3D
var world: Node3D
var quest_manager: Node
var camera_rig: Node3D
var root: Control
var quest_title: Label
var quest_description: Label
var quest_distance: Label
var side_quest_label: Label
var minimap: Control
var joystick: Control
var run_button: Button
var interaction_button: Button
var vehicle_button: Button
var dialogue_panel: PanelContainer
var dialogue_speaker: Label
var dialogue_text: Label
var dialogue_next: Button
var dialogue_lines: Array = []
var dialogue_index := 0
var notice_label: Label
var notice_timer := 0.0
var pause_overlay: ColorRect
var pause_panel: PanelContainer
var settings_panel: PanelContainer
var quality_option: OptionButton
var sensitivity_slider: HSlider
var volume_slider: HSlider
var paused := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	build_quest_panel()
	build_minimap()
	build_controls()
	build_dialogue()
	build_notice()
	build_pause_menu()

func make_label(text_value: String, parent: Node, font_size: int = 20) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	parent.add_child(label)
	return label

func noop() -> void:
	pass

func make_button(text_value: String, parent: Node, position_value: Vector2, size_value: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = position_value
	button.size = size_value
	button.add_theme_font_size_override("font_size", 19)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func build_quest_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(24.0, 24.0)
	panel.size = Vector2(480.0, 142.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	quest_title = make_label("KASARGI", box, 24)
	quest_description = make_label("", box, 17)
	quest_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_description.custom_minimum_size = Vector2(450.0, 42.0)
	quest_distance = make_label("", box, 16)
	quest_distance.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	side_quest_label = make_label("", box, 15)
	side_quest_label.add_theme_color_override("font_color", Color(0.65, 0.90, 0.75))

func build_minimap() -> void:
	minimap = Minimap.new()
	minimap.position = Vector2(1030.0, 24.0)
	minimap.size = Vector2(220.0, 220.0)
	root.add_child(minimap)

func build_controls() -> void:
	joystick = Joystick.new()
	joystick.position = Vector2(38.0, 500.0)
	joystick.size = Vector2(160.0, 160.0)
	root.add_child(joystick)
	joystick.vector_changed.connect(func(value: Vector2) -> void:
		if player != null:
			player.touch_input = value
	)
	run_button = make_button("Бег", root, Vector2(890.0, 590.0), Vector2(150.0, 58.0), noop)
	run_button.toggle_mode = true
	run_button.toggled.connect(func(value: bool) -> void:
		if player != null:
			player.touch_sprint = value
	)
	interaction_button = make_button("Взаимодействие", root, Vector2(890.0, 510.0), Vector2(300.0, 62.0), func() -> void:
		if main != null:
			main.interact()
	)
	vehicle_button = make_button("Транспорт", root, Vector2(890.0, 650.0), Vector2(150.0, 52.0), func() -> void:
		if main != null:
			main.toggle_vehicle()
	)
	make_button("Пауза", root, Vector2(1060.0, 650.0), Vector2(130.0, 52.0), toggle_pause)

func build_dialogue() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.position = Vector2(250.0, 500.0)
	dialogue_panel.size = Vector2(780.0, 178.0)
	dialogue_panel.visible = false
	root.add_child(dialogue_panel)
	var box := VBoxContainer.new()
	dialogue_panel.add_child(box)
	dialogue_speaker = make_label("", box, 23)
	dialogue_speaker.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	dialogue_text = make_label("", box, 20)
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(730.0, 70.0)
	dialogue_next = Button.new()
	dialogue_next.text = "Далее"
	dialogue_next.custom_minimum_size = Vector2(130.0, 42.0)
	dialogue_next.pressed.connect(advance_dialogue)
	box.add_child(dialogue_next)

func build_notice() -> void:
	notice_label = make_label("", root, 20)
	notice_label.position = Vector2(350.0, 180.0)
	notice_label.size = Vector2(580.0, 60.0)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_label.visible = false

func build_pause_menu() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.color = Color(0.015, 0.025, 0.045, 0.88)
	pause_overlay.position = Vector2.ZERO
	pause_overlay.size = Vector2(1280.0, 720.0)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.visible = false
	root.add_child(pause_overlay)
	pause_panel = PanelContainer.new()
	pause_panel.position = Vector2(390.0, 105.0)
	pause_panel.size = Vector2(500.0, 500.0)
	pause_overlay.add_child(pause_panel)
	var box := VBoxContainer.new()
	pause_panel.add_child(box)
	make_label("KASARGI — Пауза", box, 30)
	for entry in [
		["Продолжить", resume_game],
		["Сохранить", save_game],
		["Загрузить", load_game],
		["Настройки", show_settings],
		["Выйти", quit_game],
	]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(420.0, 52.0)
		button.pressed.connect(entry[1])
		box.add_child(button)
	settings_panel = PanelContainer.new()
	settings_panel.position = Vector2(40.0, 250.0)
	settings_panel.size = Vector2(420.0, 230.0)
	settings_panel.visible = false
	pause_overlay.add_child(settings_panel)
	var settings_box := VBoxContainer.new()
	settings_panel.add_child(settings_box)
	make_label("Настройки графики и управления", settings_box, 20)
	quality_option = OptionButton.new()
	quality_option.add_item("Низкое", 0)
	quality_option.add_item("Среднее", 1)
	quality_option.add_item("Высокое", 2)
	quality_option.item_selected.connect(change_quality)
	settings_box.add_child(quality_option)
	make_label("Чувствительность камеры", settings_box, 16)
	sensitivity_slider = HSlider.new()
	sensitivity_slider.min_value = 0.2
	sensitivity_slider.max_value = 3.0
	sensitivity_slider.step = 0.1
	sensitivity_slider.value_changed.connect(func(value: float) -> void: GameState.set_camera_sensitivity(value))
	settings_box.add_child(sensitivity_slider)
	make_label("Громкость", settings_box, 16)
	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.value_changed.connect(func(value: float) -> void:
		GameState.set_volume(value)
		if main != null and main.has_node("AudioManager"):
			main.get_node("AudioManager").apply_volume()
	)
	settings_box.add_child(volume_slider)

func setup(main_ref: Node, player_ref: Node3D, world_ref: Node3D, quest_ref: Node, camera_ref: Node3D) -> void:
	main = main_ref
	player = player_ref
	world = world_ref
	quest_manager = quest_ref
	camera_rig = camera_ref
	minimap.player = player
	minimap.world = world
	minimap.quest_manager = quest_manager
	quest_manager.quest_changed.connect(refresh_quest)
	quest_manager.dialogue_requested.connect(show_dialogue)
	quest_manager.notice_requested.connect(show_notice)
	quest_manager.side_quest_changed.connect(refresh_quest)
	quality_option.select(maxi(0, ["low", "medium", "high"].find(str(GameState.settings.get("quality", "medium")))))
	sensitivity_slider.value = float(GameState.settings.get("camera_sensitivity", 1.0))
	volume_slider.value = float(GameState.settings.get("volume", 0.8))
	refresh_quest()

func refresh_quest() -> void:
	if quest_manager == null or quest_title == null:
		return
	var quest: Dictionary = quest_manager.get_current_quest()
	quest_title.text = str(quest.get("title", "KASARGI"))
	quest_description.text = str(quest.get("description", ""))
	side_quest_label.text = quest_manager.get_side_quest_text()

func _process(delta: float) -> void:
	if notice_timer > 0.0:
		notice_timer -= delta
		if notice_timer <= 0.0:
			notice_label.visible = false
	if quest_manager != null and quest_distance != null:
		var distance: float = quest_manager.get_distance_to_target()
		quest_distance.text = "До цели: %.0f м" % distance if distance >= 0.0 else "Свободное исследование"
	if minimap != null:
		minimap.queue_redraw()
	if interaction_button != null and main != null and main.has_method("get_interaction_label"):
		interaction_button.text = main.get_interaction_label()

func show_dialogue(speaker: String, lines: Array) -> void:
	dialogue_lines = lines
	dialogue_index = 0
	dialogue_speaker.text = speaker
	dialogue_panel.visible = true
	if player != null:
		player.input_enabled = false
	update_dialogue_line()

func update_dialogue_line() -> void:
	if dialogue_index < dialogue_lines.size():
		dialogue_text.text = str(dialogue_lines[dialogue_index])
		dialogue_next.text = "Далее" if dialogue_index + 1 < dialogue_lines.size() else "Завершить"

func advance_dialogue() -> void:
	dialogue_index += 1
	if dialogue_index < dialogue_lines.size():
		update_dialogue_line()
	else:
		dialogue_panel.visible = false
		if quest_manager != null:
			quest_manager.finish_dialogue()
		if player != null and player.current_vehicle == null:
			player.input_enabled = true
		if main != null and main.has_node("AudioManager"):
			main.get_node("AudioManager").play_interaction()

func show_notice(text_value: String) -> void:
	notice_label.text = text_value
	notice_label.visible = true
	notice_timer = 4.0

func toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused
	pause_overlay.visible = paused
	settings_panel.visible = false
	if not paused and player != null and dialogue_panel.visible == false:
		player.input_enabled = true

func resume_game() -> void:
	if paused:
		toggle_pause()

func save_game() -> void:
	if main != null:
		main.save_game()
		show_notice("Игра сохранена." if main.last_save_succeeded else "Не удалось сохранить игру.")

func load_game() -> void:
	if main != null:
		main.load_game()
		show_notice("Сохранение загружено." if main.last_load_succeeded else "Сохранение не найдено.")

func show_settings() -> void:
	settings_panel.visible = not settings_panel.visible

func change_quality(index: int) -> void:
	var qualities := ["low", "medium", "high"]
	var quality: String = qualities[clampi(index, 0, 2)]
	GameState.set_quality(quality)
	if main != null:
		main.apply_settings()

func quit_game() -> void:
	get_tree().quit()
