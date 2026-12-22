extends CanvasLayer

const Joystick = preload("res://scripts/virtual_joystick.gd")
const Minimap = preload("res://scripts/minimap.gd")
const WorldMap = preload("res://scripts/world_map.gd")

var main: Node
var player: Node3D
var world: Node3D
var quest_manager: Node
var camera_rig: Node3D
var root: Control
var quest_panel: PanelContainer
var quest_title: Label
var quest_description: Label
var quest_distance: Label
var side_quest_label: Label
var minimap: Control
var joystick: Control
var run_button: Button
var interaction_button: Button
var vehicle_button: Button
var pause_button: Button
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
var full_map: Control
var full_map_open := false
var paused := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.resized.connect(layout_controls)
	build_quest_panel()
	build_minimap()
	build_controls()
	build_dialogue()
	build_notice()
	build_pause_menu()
	build_full_map()
	layout_controls()

func make_label(text_value: String, parent: Node, font_size: int = 20) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	parent.add_child(label)
	return label

func style_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.055, 0.10, 0.15, 0.88)
		if state == "hover":
			style.bg_color = Color(0.10, 0.20, 0.28, 0.94)
		elif state == "pressed":
			style.bg_color = Color(0.16, 0.32, 0.40, 0.96)
		style.corner_radius_top_left = 8
		style.corner_radius_top_right = 8
		style.corner_radius_bottom_left = 8
		style.corner_radius_bottom_right = 8
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))

func noop() -> void:
	pass

func make_button(text_value: String, parent: Node, position_value: Vector2, size_value: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = position_value
	button.size = size_value
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(callback)
	style_button(button)
	parent.add_child(button)
	return button

func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.055, 0.085, 0.82)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	return style

func build_quest_panel() -> void:
	quest_panel = PanelContainer.new()
	quest_panel.add_theme_stylebox_override("panel", panel_style())
	quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(quest_panel)
	var box := VBoxContainer.new()
	quest_panel.add_child(box)
	quest_title = make_label("KASARGI", box, 22)
	quest_description = make_label("", box, 16)
	quest_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_description.custom_minimum_size = Vector2(360.0, 40.0)
	quest_distance = make_label("", box, 15)
	quest_distance.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	side_quest_label = make_label("", box, 14)
	side_quest_label.add_theme_color_override("font_color", Color(0.65, 0.90, 0.75))

func build_minimap() -> void:
	minimap = Minimap.new()
	root.add_child(minimap)
	minimap.open_requested.connect(open_full_map)

func build_controls() -> void:
	joystick = Joystick.new()
	root.add_child(joystick)
	joystick.vector_changed.connect(func(value: Vector2) -> void:
		if player != null:
			player.touch_input = value
	)
	interaction_button = make_button("Действие", root, Vector2.ZERO, Vector2(230.0, 54.0), func() -> void:
		if main != null:
			main.interact()
	)
	run_button = make_button("Бег", root, Vector2.ZERO, Vector2(108.0, 50.0), noop)
	run_button.toggle_mode = true
	run_button.toggled.connect(func(value: bool) -> void:
		if player != null:
			player.touch_sprint = value
	)
	vehicle_button = make_button("Авто", root, Vector2.ZERO, Vector2(108.0, 50.0), func() -> void:
		if main != null:
			main.toggle_vehicle()
	)
	pause_button = make_button("Пауза", root, Vector2.ZERO, Vector2(230.0, 44.0), toggle_pause)

func build_dialogue() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.add_theme_stylebox_override("panel", panel_style())
	dialogue_panel.visible = false
	root.add_child(dialogue_panel)
	var box := VBoxContainer.new()
	dialogue_panel.add_child(box)
	dialogue_speaker = make_label("", box, 22)
	dialogue_speaker.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	dialogue_text = make_label("", box, 19)
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(600.0, 64.0)
	dialogue_next = Button.new()
	dialogue_next.text = "Далее"
	dialogue_next.custom_minimum_size = Vector2(130.0, 42.0)
	dialogue_next.pressed.connect(advance_dialogue)
	style_button(dialogue_next)
	box.add_child(dialogue_next)

func build_notice() -> void:
	notice_label = make_label("", root, 19)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_label.visible = false
	notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func build_pause_menu() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.color = Color(0.015, 0.025, 0.045, 0.90)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.visible = false
	root.add_child(pause_overlay)
	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", panel_style())
	pause_overlay.add_child(pause_panel)
	var box := VBoxContainer.new()
	pause_panel.add_child(box)
	make_label("KASARGI — Пауза", box, 28)
	for entry in [
		["Продолжить", resume_game],
		["Сохранить", save_game],
		["Загрузить", load_game],
		["Настройки", show_settings],
		["Выйти", quit_game],
	]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(400.0, 50.0)
		button.pressed.connect(entry[1])
		style_button(button)
		box.add_child(button)
	settings_panel = PanelContainer.new()
	settings_panel.add_theme_stylebox_override("panel", panel_style())
	settings_panel.visible = false
	pause_overlay.add_child(settings_panel)
	var settings_box := VBoxContainer.new()
	settings_panel.add_child(settings_box)
	make_label("Настройки", settings_box, 24)
	make_label("Качество графики", settings_box, 16)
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
	var back_button := Button.new()
	back_button.text = "Назад"
	back_button.custom_minimum_size = Vector2(400.0, 44.0)
	back_button.pressed.connect(show_settings)
	style_button(back_button)
	settings_box.add_child(back_button)

func build_full_map() -> void:
	full_map = WorldMap.new()
	full_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(full_map)
	full_map.closed.connect(close_full_map)

func layout_controls() -> void:
	if root == null:
		return
	var viewport := root.size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	var quest_width := minf(420.0, viewport.x * 0.38)
	quest_panel.position = Vector2(20.0, 20.0)
	quest_panel.size = Vector2(quest_width, 154.0)
	var map_size := clampf(minf(viewport.x, viewport.y) * 0.25, 150.0, 220.0)
	minimap.size = Vector2(map_size, map_size)
	minimap.position = Vector2(viewport.x - map_size - 20.0, 20.0)
	var joystick_size := clampf(viewport.y * 0.24, 130.0, 180.0)
	joystick.size = Vector2(joystick_size, joystick_size)
	joystick.position = Vector2(24.0, viewport.y - joystick_size - 24.0)
	interaction_button.position = Vector2(viewport.x - 254.0, viewport.y - 190.0)
	run_button.position = Vector2(viewport.x - 254.0, viewport.y - 128.0)
	vehicle_button.position = Vector2(viewport.x - 132.0, viewport.y - 128.0)
	pause_button.position = Vector2(viewport.x - 254.0, viewport.y - 66.0)
	var dialogue_width := minf(760.0, viewport.x - 360.0)
	dialogue_panel.size = Vector2(dialogue_width, 176.0)
	dialogue_panel.position = Vector2((viewport.x - dialogue_width) * 0.5, viewport.y - 200.0)
	notice_label.size = Vector2(minf(620.0, viewport.x - 80.0), 64.0)
	notice_label.position = Vector2((viewport.x - notice_label.size.x) * 0.5, 190.0)
	pause_panel.size = Vector2(460.0, 480.0)
	pause_panel.position = (viewport - pause_panel.size) * 0.5
	settings_panel.size = Vector2(460.0, 420.0)
	settings_panel.position = (viewport - settings_panel.size) * 0.5

func setup(main_ref: Node, player_ref: Node3D, world_ref: Node3D, quest_ref: Node, camera_ref: Node3D) -> void:
	main = main_ref
	player = player_ref
	world = world_ref
	quest_manager = quest_ref
	camera_rig = camera_ref
	minimap.player = player
	minimap.world = world
	minimap.quest_manager = quest_manager
	full_map.setup(player, world, quest_manager)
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
		var label: String = str(main.get_interaction_label())
		if label.begins_with("Сесть"):
			label = "Сесть"
		elif label.begins_with("Выйти"):
			label = "Выйти"
		elif label.begins_with("Войти"):
			label = "Войти"
		elif label == "Взаимодействие":
			label = "Действие"
		else:
			label = "Говорить"
		interaction_button.text = label

func open_full_map() -> void:
	if paused or full_map == null or dialogue_panel.visible:
		return
	full_map_open = true
	full_map.open_map()
	if player != null:
		player.input_enabled = false
	if camera_rig != null:
		camera_rig.enabled = false

func close_full_map() -> void:
	full_map_open = false
	if player != null and not dialogue_panel.visible:
		player.input_enabled = true
	if camera_rig != null:
		camera_rig.enabled = true

func show_dialogue(speaker: String, lines: Array) -> void:
	if full_map_open:
		full_map.close_map()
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
		if player != null and player.current_vehicle == null and not full_map_open:
			player.input_enabled = true
		if main != null and main.has_node("AudioManager"):
			main.get_node("AudioManager").play_interaction()

func show_notice(text_value: String) -> void:
	notice_label.text = text_value
	notice_label.visible = true
	notice_timer = 4.0

func toggle_pause() -> void:
	if full_map_open:
		full_map.close_map()
	paused = not paused
	get_tree().paused = paused
	pause_overlay.visible = paused
	settings_panel.visible = false
	pause_panel.visible = true
	if not paused and player != null and not dialogue_panel.visible and not full_map_open:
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
	pause_panel.visible = not settings_panel.visible

func change_quality(index: int) -> void:
	var qualities := ["low", "medium", "high"]
	var quality: String = qualities[clampi(index, 0, 2)]
	GameState.set_quality(quality)
	if main != null:
		main.apply_settings()

func quit_game() -> void:
	get_tree().quit()
