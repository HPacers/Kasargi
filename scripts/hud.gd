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
var camera_button: Button
var brake_button: Button
var speedometer_panel: PanelContainer
var speed_label: Label
var gear_label: Label
var vehicle_controls_active := false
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
var setting_controls: Dictionary = {}
var setting_option_values: Dictionary = {}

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
	build_speedometer()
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
	interaction_button = make_button("Действие", root, Vector2.ZERO, Vector2(240.0, 66.0), func() -> void:
		if player != null and player.current_vehicle != null:
			player.current_vehicle.toggle_lights()
		elif main != null:
			main.interact()
	)
	run_button = make_button("Бег", root, Vector2.ZERO, Vector2(124.0, 62.0), noop)
	run_button.toggle_mode = true
	run_button.toggled.connect(func(value: bool) -> void:
		if player != null and player.current_vehicle == null and bool(GameState.settings.get("toggle_run", true)):
			player.touch_sprint = value
	)
	run_button.button_down.connect(func() -> void:
		if player == null:
			return
		if player.current_vehicle != null:
			player.touch_throttle = 1.0
		elif not bool(GameState.settings.get("toggle_run", true)):
			player.touch_sprint = true
	)
	run_button.button_up.connect(func() -> void:
		if player == null:
			return
		if player.current_vehicle != null:
			player.touch_throttle = 0.0
		elif not bool(GameState.settings.get("toggle_run", true)):
			player.touch_sprint = false
	)
	vehicle_button = make_button("Авто", root, Vector2.ZERO, Vector2(124.0, 62.0), func() -> void:
		if main != null:
			main.toggle_vehicle()
	)
	brake_button = make_button("Тормоз", root, Vector2.ZERO, Vector2(124.0, 62.0), noop)
	brake_button.button_down.connect(func() -> void:
		if player != null:
			player.touch_brake = 1.0
	)
	brake_button.button_up.connect(func() -> void:
		if player != null:
			player.touch_brake = 0.0
	)
	camera_button = make_button("Камера", root, Vector2.ZERO, Vector2(124.0, 62.0), cycle_camera)
	pause_button = make_button("Пауза", root, Vector2.ZERO, Vector2(240.0, 54.0), toggle_pause)

func build_speedometer() -> void:
	speedometer_panel = PanelContainer.new()
	speedometer_panel.add_theme_stylebox_override("panel", panel_style())
	speedometer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedometer_panel.visible = false
	root.add_child(speedometer_panel)
	var box := HBoxContainer.new()
	speedometer_panel.add_child(box)
	speed_label = make_label("0 км/ч", box, 28)
	speed_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	gear_label = make_label("N", box, 18)

func cycle_camera() -> void:
	if camera_rig == null:
		return
	camera_rig.cycle_mode()
	show_notice(camera_rig.get_mode_label())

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
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_panel.add_child(scroll)
	var settings_box := VBoxContainer.new()
	settings_box.custom_minimum_size = Vector2(560.0, 0.0)
	scroll.add_child(settings_box)
	make_label("Настройки игры", settings_box, 24)
	add_setting_option("Графика", "quality", ["Низкое", "Среднее", "Высокое"], ["low", "medium", "high"], settings_box)
	add_setting_option("NPC", "npc_density", ["Мало", "Средне", "Много", "Все"], ["low", "medium", "high", "full"], settings_box)
	add_setting_option("Транспорт", "traffic_density", ["Мало", "Средне", "Много", "Все"], ["low", "medium", "high", "full"], settings_box)
	add_setting_option("Расположение кнопок", "button_layout", ["Справа", "Слева", "По центру"], ["right", "left", "center"], settings_box)
	add_setting_slider("Размер кнопок", "button_scale", 0.8, 1.8, 0.05, settings_box)
	add_setting_slider("Прозрачность кнопок", "button_opacity", 0.35, 1.0, 0.05, settings_box)
	add_setting_check("Показывать кнопку паузы", "show_pause_button", settings_box)
	add_setting_check("Показывать кнопку камеры", "show_camera_button", settings_box)
	add_setting_check("Показывать спидометр", "speedometer_enabled", settings_box)
	add_setting_slider("Чувствительность камеры", "camera_sensitivity", 0.2, 3.0, 0.1, settings_box)
	add_setting_slider("Дистанция камеры", "camera_distance", 4.0, 16.0, 0.5, settings_box)
	add_setting_slider("Чувствительность джойстика", "joystick_sensitivity", 0.5, 2.0, 0.1, settings_box)
	add_setting_slider("Размер интерфейса", "hud_scale", 0.85, 1.5, 0.05, settings_box)
	add_setting_slider("Общая громкость", "volume", 0.0, 1.0, 0.05, settings_box)
	add_setting_slider("Музыка", "music_volume", 0.0, 1.0, 0.05, settings_box)
	add_setting_slider("Городской фон", "ambient_volume", 0.0, 1.0, 0.05, settings_box)
	add_setting_slider("Эффекты", "effects_volume", 0.0, 1.0, 0.05, settings_box)
	add_setting_slider("Скорость времени суток", "time_speed", 0.0, 3.0, 0.1, settings_box)
	add_setting_check("Инвертировать камеру по X", "invert_camera_x", settings_box)
	add_setting_check("Инвертировать камеру по Y", "invert_camera_y", settings_box)
	add_setting_check("Бег переключателем", "toggle_run", settings_box)
	add_setting_check("Показывать мини-карту", "minimap_enabled", settings_box)
	add_setting_check("Показывать маркеры заданий", "quest_markers", settings_box)
	add_setting_check("Тени", "shadows", settings_box)
	add_setting_check("Туман", "fog", settings_box)
	add_setting_check("Ambient Occlusion", "ssao", settings_box)
	add_setting_check("Вертикальная синхронизация", "vsync", settings_box)
	var reset_button := Button.new()
	reset_button.text = "Сбросить настройки"
	reset_button.custom_minimum_size = Vector2(400.0, 50.0)
	reset_button.pressed.connect(func() -> void:
		GameState.reset_settings()
		refresh_setting_controls()
		apply_settings_changes()
	)
	style_button(reset_button)
	settings_box.add_child(reset_button)
	var back_button := Button.new()
	back_button.text = "Назад"
	back_button.custom_minimum_size = Vector2(400.0, 50.0)
	back_button.pressed.connect(show_settings)
	style_button(back_button)
	settings_box.add_child(back_button)

func add_setting_option(label_text: String, key: String, labels: Array, values: Array, parent: Node) -> void:
	var row := HBoxContainer.new()
	var label := make_label(label_text, row, 16)
	label.custom_minimum_size = Vector2(280.0, 0.0)
	var option := OptionButton.new()
	for i in range(labels.size()):
		option.add_item(str(labels[i]), i)
	option.item_selected.connect(setting_option_selected.bind(key, values))
	row.add_child(option)
	parent.add_child(row)
	setting_controls[key] = option
	setting_option_values[key] = values
	if key == "quality":
		quality_option = option

func add_setting_slider(label_text: String, key: String, minimum: float, maximum: float, step: float, parent: Node) -> void:
	var row := HBoxContainer.new()
	var label := make_label(label_text, row, 16)
	label.custom_minimum_size = Vector2(280.0, 0.0)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.custom_minimum_size = Vector2(240.0, 0.0)
	slider.value_changed.connect(setting_slider_changed.bind(key))
	row.add_child(slider)
	parent.add_child(row)
	setting_controls[key] = slider
	if key == "camera_sensitivity":
		sensitivity_slider = slider
	elif key == "volume":
		volume_slider = slider

func add_setting_check(label_text: String, key: String, parent: Node) -> void:
	var check := CheckBox.new()
	check.text = label_text
	check.add_theme_font_size_override("font_size", 16)
	check.toggled.connect(setting_check_changed.bind(key))
	parent.add_child(check)
	setting_controls[key] = check

func setting_option_selected(index: int, key: String, values: Array) -> void:
	GameState.set_setting(key, values[index])
	apply_settings_changes()

func setting_slider_changed(value: float, key: String) -> void:
	GameState.set_setting(key, value)
	apply_settings_changes()

func setting_check_changed(value: bool, key: String) -> void:
	GameState.set_setting(key, value)
	apply_settings_changes()

func apply_settings_changes() -> void:
	if main != null and main.has_method("apply_settings"):
		main.apply_settings()
	if main != null and main.has_node("AudioManager"):
		main.get_node("AudioManager").apply_volume()
	layout_controls()
	_update_control_context()

func refresh_setting_controls() -> void:
	for key in setting_controls:
		var control: Control = setting_controls[key]
		var value: Variant = GameState.settings.get(key)
		if control is OptionButton:
			var values: Array = setting_option_values[key]
			control.select(maxi(0, values.find(value)))
		elif control is CheckBox:
			control.set_pressed_no_signal(bool(value))
		elif control is Range:
			control.set_value_no_signal(float(value))

func apply_run_mode() -> void:
	if run_button == null or player == null:
		return
	var toggle := bool(GameState.settings.get("toggle_run", true))
	run_button.toggle_mode = toggle
	if not toggle:
		player.touch_sprint = false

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
	var ui_scale := float(GameState.settings.get("hud_scale", 1.15))
	var quest_width := minf(420.0, viewport.x * 0.38)
	quest_panel.position = Vector2(20.0, 20.0)
	quest_panel.size = Vector2(quest_width, 154.0)
	var map_size := clampf(minf(viewport.x, viewport.y) * 0.25, 150.0, 220.0)
	minimap.size = Vector2(map_size, map_size)
	minimap.position = Vector2(viewport.x - map_size - 20.0, 20.0)
	var joystick_size := clampf(viewport.y * 0.27, 160.0, 210.0)
	joystick.size = Vector2(joystick_size, joystick_size)
	joystick.position = Vector2(24.0, viewport.y - joystick_size - 24.0)
	_layout_action_buttons(viewport, ui_scale)
	speedometer_panel.size = Vector2(190.0, 72.0) * ui_scale
	speedometer_panel.position = Vector2((viewport.x - speedometer_panel.size.x) * 0.5, viewport.y - 190.0 * ui_scale)
	var dialogue_width := minf(760.0, viewport.x - 360.0)
	dialogue_panel.size = Vector2(dialogue_width, 176.0)
	dialogue_panel.position = Vector2((viewport.x - dialogue_width) * 0.5, viewport.y - 200.0)
	notice_label.size = Vector2(minf(620.0, viewport.x - 80.0), 64.0)
	notice_label.position = Vector2((viewport.x - notice_label.size.x) * 0.5, 190.0)
	pause_panel.size = Vector2(500.0, 520.0)
	pause_panel.position = (viewport - pause_panel.size) * 0.5
	settings_panel.size = Vector2(minf(620.0, viewport.x - 40.0), minf(600.0, viewport.y - 40.0))
	settings_panel.position = (viewport - settings_panel.size) * 0.5

func _update_control_context() -> void:
	if player == null:
		return
	var in_vehicle := player.current_vehicle != null
	interaction_button.visible = not in_vehicle
	brake_button.visible = in_vehicle
	run_button.text = "Газ" if in_vehicle else "Бег"
	vehicle_button.text = "Выйти" if in_vehicle else "Авто"
	camera_button.visible = bool(GameState.settings.get("show_camera_button", true))
	pause_button.visible = bool(GameState.settings.get("show_pause_button", true))
	if in_vehicle:
		run_button.toggle_mode = false
		run_button.set_pressed_no_signal(false)
	else:
		apply_run_mode()
	vehicle_controls_active = in_vehicle
	_layout_action_buttons(root.size, float(GameState.settings.get("hud_scale", 1.15)))

func _layout_action_buttons(viewport: Vector2, ui_scale: float) -> void:
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	var button_scale := ui_scale * float(GameState.settings.get("button_scale", 1.0))
	var opacity := float(GameState.settings.get("button_opacity", 0.92))
	var all_buttons := [interaction_button, run_button, vehicle_button, brake_button, camera_button, pause_button]
	for button in all_buttons:
		button.modulate.a = opacity
	var action_width := 240.0 * button_scale
	var action_height := 66.0 * button_scale
	var small_width := 124.0 * button_scale
	var small_height := 62.0 * button_scale
	var pause_height := 54.0 * button_scale
	var cluster: Array[Button] = []
	for button in all_buttons:
		if button.visible:
			cluster.append(button)
	if cluster.is_empty():
		return
	var layout := str(GameState.settings.get("button_layout", "right"))
	if layout == "center":
		var total_width := 0.0
		var maximum_height := 0.0
		for button in cluster:
			var width := action_width if button == interaction_button or button == pause_button else small_width
			var height := action_height if button == interaction_button else (pause_height if button == pause_button else small_height)
			button.size = Vector2(width, height)
			total_width += width
			maximum_height = maxf(maximum_height, height)
		total_width += 8.0 * (cluster.size() - 1)
		var center_scale := minf(1.0, (viewport.x - 48.0) / maxf(total_width, 1.0))
		total_width *= center_scale
		var x := (viewport.x - total_width) * 0.5
		var y := viewport.y - maximum_height * center_scale - 28.0
		for button in cluster:
			button.size *= center_scale
			button.position = Vector2(x, y)
			x += button.size.x + 8.0 * center_scale
		return
	var cluster_height := 0.0
	for button in cluster:
		var height := action_height if button == interaction_button else (pause_height if button == pause_button else small_height)
		button.size = Vector2(action_width, height)
		cluster_height += height + 8.0
	cluster_height -= 8.0
	var vertical_scale := minf(1.0, (viewport.y - 100.0) / maxf(cluster_height, 1.0))
	var x := viewport.x - action_width * vertical_scale - 32.0 if layout == "right" else 32.0
	var y := maxf(80.0, (viewport.y - cluster_height * vertical_scale) * 0.5)
	for button in cluster:
		button.size *= vertical_scale
		button.position = Vector2(x, y)
		y += button.size.y + 8.0 * vertical_scale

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
	refresh_setting_controls()
	apply_run_mode()
	_update_control_context()
	minimap.visible = bool(GameState.settings.get("minimap_enabled", true))
	refresh_quest()

func refresh_quest() -> void:
	if quest_manager == null or quest_title == null:
		return
	var quest: Dictionary = quest_manager.get_current_quest()
	quest_title.text = str(quest.get("title", "KASARGI"))
	quest_description.text = str(quest.get("description", ""))
	side_quest_label.text = quest_manager.get_side_quest_text()

func _process(delta: float) -> void:
	if player != null:
		var in_vehicle := player.current_vehicle != null
		if in_vehicle != vehicle_controls_active:
			_update_control_context()
		if speedometer_panel != null:
			speedometer_panel.visible = in_vehicle and bool(GameState.settings.get("speedometer_enabled", true))
			if in_vehicle and player.current_vehicle != null:
				speed_label.text = "%.0f км/ч" % player.current_vehicle.get_speed_kmh()
				gear_label.text = "R" if player.current_vehicle.speed < -0.2 else ("D" if player.current_vehicle.speed > 0.2 else "N")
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
