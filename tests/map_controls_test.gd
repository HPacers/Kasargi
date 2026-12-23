extends SceneTree

const CityMapData = preload("res://scripts/city_map_data.gd")

var failures: Array[String] = []

func _init() -> void:
	call_deferred("run")

func check_condition(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)
	else:
		print("PASS: " + message)

func run() -> void:
	var main: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	check_condition(is_equal_approx(main.player.model.rotation.y, PI) and is_equal_approx(main.aina.model.rotation.y, PI), "human models face the movement direction")
	check_condition(int(ProjectSettings.get_setting("display/window/handheld/orientation", 1)) == 0, "Android orientation is landscape")
	check_condition(str(ProjectSettings.get_setting("display/window/stretch/aspect", "")) == "expand", "stretch aspect expands without letterboxing")
	check_condition(CityMapData.get_water_polygons().size() >= 2, "reference-inspired water bodies exist")
	check_condition(main.hud.minimap.MINIMAP_SPAN < CityMapData.MAP_SIZE, "minimap uses a larger local map scale")
	var wide_roads := true
	for road in CityMapData.get_roads():
		wide_roads = wide_roads and float(road["width"]) >= 10.0
	check_condition(wide_roads, "road network uses wide roads")
	for location_id in ["park", "market", "station", "business"]:
		check_condition(main.world.landmarks[location_id].z < 0.0, location_id + " is in the northern activity area")
	main.player.camera_yaw = 0.0
	check_condition(main.player.get_move_direction(Vector2(0, -1)).is_equal_approx(Vector3.FORWARD), "W moves forward")
	check_condition(main.player.get_move_direction(Vector2(0, 1)).is_equal_approx(Vector3.BACK), "S moves backward")
	check_condition(main.player.get_move_direction(Vector2(-1, 0)).is_equal_approx(Vector3.LEFT), "A moves left")
	check_condition(main.player.get_move_direction(Vector2(1, 0)).is_equal_approx(Vector3.RIGHT), "D moves right")
	main.player.camera_yaw = PI * 0.5
	check_condition(main.player.get_move_direction(Vector2(0, -1)).is_equal_approx(Vector3.LEFT), "movement remains camera-relative after camera rotation")
	main.player.camera_yaw = 0.0
	main.hud.joystick.apply_relative_drag(Vector2(0, -40))
	check_condition(main.player.touch_input.y < 0.0, "joystick drag up produces forward input")
	main.hud.joystick.release_joystick()
	main.camera_rig.yaw = 0.0
	main.camera_rig.rotate_view(Vector2(10, 0))
	check_condition(main.camera_rig.yaw < 0.0, "swipe right looks right")
	main.hud.open_full_map()
	check_condition(main.hud.full_map.visible and not main.player.input_enabled, "minimap opens full-screen map and blocks player movement")
	var old_zoom: float = main.hud.full_map.zoom
	main.hud.full_map.zoom_by(1.25)
	check_condition(main.hud.full_map.zoom > old_zoom, "full-screen map zooms in")
	main.hud.full_map.dragging = true
	var old_center: Vector2 = main.hud.full_map.view_center
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(40, 0)
	main.hud.full_map._gui_input(motion)
	check_condition(main.hud.full_map.view_center.x < old_center.x, "full-screen map pans by drag")
	main.hud.full_map.close_map()
	check_condition(not main.hud.full_map.visible and main.player.input_enabled, "closing map restores player control")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	main.hud.minimap._gui_input(tap)
	check_condition(main.hud.full_map.visible, "tapping minimap opens full-screen map")
	main.hud.full_map.close_map()
	var vehicles := get_nodes_in_group("vehicle")
	if vehicles.size() > 0:
		var vehicle = vehicles[0]
		vehicle.global_position = Vector3(1, 0, -65)
		vehicle.rotation.y = 0.0
		vehicle.enter(main.player)
		var start_position: Vector3 = vehicle.global_position
		main.player.touch_input = Vector2(0, -1)
		for i in range(20):
			await physics_frame
		check_condition(vehicle.global_position.z < start_position.z - 0.1, "W drives vehicle forward")
		main.player.touch_input = Vector2(1, -1)
		for i in range(20):
			await physics_frame
		check_condition(vehicle.rotation.y < 0.0, "D steers vehicle right")
		main.player.touch_input = Vector2.ZERO
		vehicle.exit_vehicle()
	print("MAP_CONTROLS_RESULT failures=", failures.size())
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
