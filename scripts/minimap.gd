extends Control

signal open_requested

const CityMapData = preload("res://scripts/city_map_data.gd")
const MINIMAP_SPAN := 1800.0

var player: Node3D
var world: Node3D
var quest_manager: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Открыть карту"

func map_point(point: Vector3) -> Vector2:
	var scale_value := minf(size.x, size.y) / MINIMAP_SPAN
	var center := Vector2.ZERO
	if player != null:
		center = Vector2(player.global_position.x, player.global_position.z)
	return size * 0.5 + (Vector2(point.x, point.z) - center) * scale_value

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		open_requested.emit()
		accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.055, 0.085, 0.94))
	var scale_value := minf(size.x, size.y) / MINIMAP_SPAN
	for polygon in CityMapData.get_water_polygons():
		var points := PackedVector2Array()
		for point in polygon:
			points.append(map_point(Vector3(point.x, 0.0, point.y)))
		draw_colored_polygon(points, Color(0.025, 0.24, 0.42, 1.0))
	for road in CityMapData.get_roads():
		var points: Array = road.get("points", [])
		for i in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			draw_line(map_point(Vector3(a.x, 0.0, a.y)), map_point(Vector3(b.x, 0.0, b.y)), Color(0.42, 0.49, 0.54, 0.9), maxf(1.0, float(road["width"]) * scale_value), true)
	for tree in CityMapData.get_trees():
		var tree_point: Vector2 = tree["position"]
		draw_circle(map_point(Vector3(tree_point.x, 0.0, tree_point.y)), clampf(float(tree.get("scale", 3.0)) * scale_value * 0.45, 0.6, 2.5), Color(0.20, 0.48, 0.25, 0.85))
	for village in CityMapData.get_villages():
		var village_point: Vector2 = village["center"]
		draw_circle(map_point(Vector3(village_point.x, 0.0, village_point.y)), 2.5, Color(0.95, 0.82, 0.48))
	if world != null:
		for location_id in ["park", "market", "station", "business"]:
			if world.landmarks.has(location_id):
				var color := Color(0.35, 0.75, 0.45)
				if location_id == "market":
					color = Color(0.95, 0.65, 0.25)
				elif location_id == "station":
					color = Color(0.65, 0.55, 0.90)
				elif location_id == "business":
					color = Color(0.30, 0.60, 0.95)
				draw_circle(map_point(world.landmarks[location_id]), 4.0, color)
	if quest_manager != null and quest_manager.get_target() != null:
		draw_arc(map_point(quest_manager.get_target_position()), 8.0, 0.0, TAU, 32, Color(1.0, 0.82, 0.25), 2.0, true)
	if player != null:
		var point := map_point(player.global_position)
		point.x = clampf(point.x, 5.0, size.x - 5.0)
		point.y = clampf(point.y, 5.0, size.y - 5.0)
		draw_circle(point, 5.0, Color(0.95, 0.97, 1.0))
		draw_arc(point, 8.0, 0.0, TAU, 24, Color(0.95, 0.97, 1.0, 0.55), 1.5, true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.65, 0.82, 0.95, 0.65), false, 1.5)
