extends Control

var player: Node3D
var world: Node3D
var quest_manager: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func map_point(point: Vector3) -> Vector2:
	return size * 0.5 + Vector2(point.x, point.z) * (size.x / 240.0)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.07, 0.10, 0.88))
	for coordinate in [-80, -40, 40, 80]:
		var vertical_start := map_point(Vector3(coordinate, 0.0, -110.0))
		var vertical_end := map_point(Vector3(coordinate, 0.0, 110.0))
		var horizontal_start := map_point(Vector3(-110.0, 0.0, coordinate))
		var horizontal_end := map_point(Vector3(110.0, 0.0, coordinate))
		draw_line(vertical_start, vertical_end, Color(0.35, 0.42, 0.46, 0.8), 3.0)
		draw_line(horizontal_start, horizontal_end, Color(0.35, 0.42, 0.46, 0.8), 3.0)
	if world != null:
		var districts := [
			["park", Color(0.20, 0.55, 0.30)],
			["market", Color(0.72, 0.48, 0.20)],
			["station", Color(0.45, 0.42, 0.65)],
			["business", Color(0.25, 0.45, 0.72)],
		]
		for entry in districts:
			if world.landmarks.has(entry[0]):
				var point := map_point(world.landmarks[entry[0]])
				draw_circle(point, 8.0, entry[1])
	if quest_manager != null:
		var target: Vector3 = quest_manager.get_target_position()
		if quest_manager.get_target() != null:
			draw_arc(map_point(target), 10.0, 0.0, TAU, 32, Color(1.0, 0.82, 0.25), 3.0, true)
	if player != null:
		draw_circle(map_point(player.global_position), 6.0, Color(0.95, 0.95, 1.0))
		draw_arc(map_point(player.global_position), 10.0, 0.0, TAU, 24, Color(0.95, 0.95, 1.0, 0.5), 1.5, true)
