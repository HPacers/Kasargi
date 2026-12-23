extends Control

signal closed

const CityMapData = preload("res://scripts/city_map_data.gd")

var player: Node3D
var world: Node3D
var quest_manager: Node
var view_center := Vector2.ZERO
var zoom := 2.0
var initialized := false
var dragging := false
var active_touches: Dictionary = {}
var previous_pinch_distance := 0.0
var previous_pinch_center := Vector2.ZERO
var close_button: Button
var zoom_in_button: Button
var zoom_out_button: Button
var center_button: Button
var title_label: Label
var hint_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	visible = false
	close_button = make_button("Закрыть", close_map)
	zoom_in_button = make_button("+", func() -> void: zoom_by(1.25))
	zoom_out_button = make_button("−", func() -> void: zoom_by(0.8))
	center_button = make_button("К игроку", recenter)
	title_label = make_label("КАРТА КАСАРГИ", 22)
	hint_label = make_label("Перетащите карту · колесо или щипок для зума", 15)
	resized.connect(layout_buttons)
	layout_buttons()

func make_button(text_value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(callback)
	add_child(button)
	return button

func make_label(text_value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.90, 0.95, 1.0))
	add_child(label)
	return label

func setup(player_ref: Node3D, world_ref: Node3D, quest_ref: Node) -> void:
	player = player_ref
	world = world_ref
	quest_manager = quest_ref
	if not initialized:
		initialized = true
		reset_view()

func open_map() -> void:
	visible = true
	layout_buttons()
	queue_redraw()

func close_map() -> void:
	visible = false
	dragging = false
	active_touches.clear()
	closed.emit()

func reset_view() -> void:
	view_center = Vector2.ZERO
	zoom = clampf(minf(size.x, size.y) / CityMapData.MAP_SIZE * 0.92, 0.12, 8.0)
	queue_redraw()

func recenter() -> void:
	reset_view()
	if player != null:
		view_center = Vector2(player.global_position.x, player.global_position.z)
		view_center.x = clampf(view_center.x, CityMapData.MIN_COORDINATE + 100.0, CityMapData.MAX_COORDINATE - 100.0)
		view_center.y = clampf(view_center.y, CityMapData.MIN_COORDINATE + 100.0, CityMapData.MAX_COORDINATE - 100.0)
		queue_redraw()

func layout_buttons() -> void:
	if close_button == null:
		return
	close_button.position = Vector2(size.x - 116.0, 20.0)
	close_button.size = Vector2(96.0, 44.0)
	zoom_in_button.position = Vector2(size.x - 62.0, size.y * 0.5 - 58.0)
	zoom_in_button.size = Vector2(46.0, 46.0)
	zoom_out_button.position = Vector2(size.x - 62.0, size.y * 0.5 + 8.0)
	zoom_out_button.size = Vector2(46.0, 46.0)
	center_button.position = Vector2(size.x - 142.0, size.y - 66.0)
	center_button.size = Vector2(122.0, 44.0)
	title_label.position = Vector2(24.0, 20.0)
	hint_label.position = Vector2(24.0, 52.0)

func zoom_by(factor: float) -> void:
	zoom_at(size * 0.5, factor)

func zoom_at(screen_position: Vector2, factor: float) -> void:
	var old_zoom := zoom
	zoom = clampf(zoom * factor, 0.12, 8.0)
	if is_equal_approx(old_zoom, zoom):
		return
	var offset := (screen_position - size * 0.5) / old_zoom
	var world_point := view_center + offset
	view_center = world_point - (screen_position - size * 0.5) / zoom
	clamp_view()
	queue_redraw()

func clamp_view() -> void:
	view_center.x = clampf(view_center.x, CityMapData.MIN_COORDINATE + 100.0, CityMapData.MAX_COORDINATE - 100.0)
	view_center.y = clampf(view_center.y, CityMapData.MIN_COORDINATE + 100.0, CityMapData.MAX_COORDINATE - 100.0)

func map_point(point: Vector3) -> Vector2:
	return size * 0.5 + (Vector2(point.x, point.z) - view_center) * zoom

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(event.position, 1.2)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(event.position, 0.8)
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		view_center -= event.relative / zoom
		clamp_view()
		queue_redraw()
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			active_touches[event.index] = event.position
		else:
			active_touches.erase(event.index)
		dragging = active_touches.size() == 1
		if active_touches.size() >= 2:
			var points := active_touches.values()
			previous_pinch_distance = points[0].distance_to(points[1])
			previous_pinch_center = (points[0] + points[1]) * 0.5
		accept_event()
	elif event is InputEventScreenDrag:
		active_touches[event.index] = event.position
		if active_touches.size() >= 2:
			var points := active_touches.values()
			var distance: float = points[0].distance_to(points[1])
			var center: Vector2 = (points[0] + points[1]) * 0.5
			if previous_pinch_distance > 0.0:
				zoom_at(center, distance / previous_pinch_distance)
			view_center -= (center - previous_pinch_center) / zoom
			previous_pinch_distance = distance
			previous_pinch_center = center
		elif active_touches.size() == 1:
			view_center -= event.relative / zoom
		clamp_view()
		queue_redraw()
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_map()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func draw_map_label(text_value: String, point: Vector2, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string(font, point + Vector2(-80.0, -8.0), text_value, HORIZONTAL_ALIGNMENT_CENTER, 160.0, font_size, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.035, 0.060, 0.98))
	for polygon in CityMapData.get_water_polygons():
		var points := PackedVector2Array()
		for point in polygon:
			points.append(map_point(Vector3(point.x, 0.0, point.y)))
		draw_colored_polygon(points, Color(0.025, 0.25, 0.43, 1.0))
	for road in CityMapData.get_roads():
		var points: Array = road.get("points", [])
		for i in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			draw_line(map_point(Vector3(a.x, 0.0, a.y)), map_point(Vector3(b.x, 0.0, b.y)), Color(0.12, 0.15, 0.18), maxf(2.0, float(road["width"]) * zoom + 3.0), true)
			draw_line(map_point(Vector3(a.x, 0.0, a.y)), map_point(Vector3(b.x, 0.0, b.y)), Color(0.48, 0.55, 0.60), maxf(1.0, float(road["width"]) * zoom), true)
	for tree in CityMapData.get_trees():
		var tree_point: Vector2 = tree["position"]
		var screen_point := map_point(Vector3(tree_point.x, 0.0, tree_point.y))
		if Rect2(Vector2.ZERO, size).has_point(screen_point):
			draw_circle(screen_point, clampf(float(tree.get("scale", 3.0)) * zoom * 0.35, 1.0, 5.0), Color(0.20, 0.48, 0.25, 0.85))
	for entry in CityMapData.get_labels():
		var point: Vector2 = entry["position"]
		var color := Color(0.55, 0.78, 1.0) if entry["kind"] == "water" else Color(0.88, 0.93, 1.0)
		var font_size := 20 if entry["kind"] == "district" else 15
		draw_map_label(str(entry["text"]), map_point(Vector3(point.x, 0.0, point.y)), font_size, color)
	for village in CityMapData.get_villages():
		var village_point: Vector2 = village["center"]
		draw_map_label(str(village["name"]), map_point(Vector3(village_point.x, 0.0, village_point.y)), 18, Color(0.95, 0.82, 0.48))
	if world != null:
		for location_id in ["park", "market", "station", "business", "lenden"]:
			if world.landmarks.has(location_id):
				draw_circle(map_point(world.landmarks[location_id]), 6.0, Color(0.40, 0.85, 0.55))
	if quest_manager != null and quest_manager.get_target() != null:
		draw_arc(map_point(quest_manager.get_target_position()), 13.0, 0.0, TAU, 40, Color(1.0, 0.82, 0.25), 3.0, true)
	if player != null:
		var point := map_point(player.global_position)
		draw_circle(point, 8.0, Color(0.95, 0.97, 1.0))
		draw_arc(point, 13.0, 0.0, TAU, 32, Color(0.95, 0.97, 1.0, 0.6), 2.0, true)
		var forward := Vector3.FORWARD.rotated(Vector3.UP, player.rotation.y)
		draw_line(point, point + Vector2(forward.x, forward.z) * 22.0, Color(0.95, 0.97, 1.0), 2.0, true)
