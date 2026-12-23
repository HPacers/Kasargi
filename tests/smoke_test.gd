extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	call_deferred("run")

func check_condition(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)
	else:
		print("PASS: " + message)

func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var result := find_skeleton(child)
		if result != null:
			return result
	return null

func run() -> void:
	var main: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	check_condition(main.player != null, "player spawned")
	check_condition(main.player.animation_player != null and main.player.animation_player.has_animation("human/Walk") and main.player.animation_player.has_animation("human/Sprint") and main.player.animation_player.has_animation("human/Interact"), "human animation clips loaded")
	check_condition(main.world != null and main.world.get_child_count() > 20, "world generated")
	check_condition(main.aina != null, "Aina spawned")
	main.player.global_position = main.aina.global_position + Vector3(0.0, 0.0, 2.0)
	await physics_frame
	main.interact()
	check_condition(main.quest_manager.awaiting_dialogue, "Aina dialogue starts at close range")
	for i in range(3):
		main.hud.advance_dialogue()
	check_condition(main.quest_manager.current_index == 1, "first quest advances after dialogue")
	main.save_game()
	check_condition(main.last_save_succeeded, "save file writes")
	main.quest_manager.current_index = 0
	main.load_game()
	check_condition(main.quest_manager.current_index == 1, "save restores quest progress")
	for quest_npc in [main.seller, main.driver, main.aina]:
		main.player.global_position = quest_npc.global_position + Vector3(0.0, 0.0, 2.0)
		await physics_frame
		main.interact()
		var line_count: int = main.quest_manager.current_lines.size()
		for i in range(line_count):
			main.hud.advance_dialogue()
	check_condition(main.quest_manager.current_index == 4, "full campaign completes through world interactions")
	main.quest_manager.discover_location("park")
	main.quest_manager.discover_location("market")
	main.quest_manager.discover_location("station")
	check_condition(main.quest_manager.side_visited.size() == 3, "side quest tracks three real locations")
	var doors := get_nodes_in_group("door")
	check_condition(doors.size() >= 2, "cafe and shop entrances and exits exist")
	if doors.size() == 2:
		doors[0].interact(main.player)
		check_condition(main.player.global_position.distance_to(doors[0].arrival_position) < 0.1, "cafe entrance teleports player inside")
		doors[1].interact(main.player)
		check_condition(main.player.global_position.distance_to(doors[1].arrival_position) < 0.1, "cafe exit returns player outside")
	var vehicles := get_nodes_in_group("vehicle")
	check_condition(vehicles.size() >= 4, "traffic and player vehicles spawned")
	if vehicles.size() > 0:
		var vehicle = vehicles[0]
		vehicle.enter(main.player)
		check_condition(main.player.current_vehicle == vehicle, "player enters vehicle")
		var start_position: Vector3 = vehicle.global_position
		main.player.touch_input = Vector2(0.0, -1.0)
		for i in range(20):
			await physics_frame
		check_condition(vehicle.global_position.distance_to(start_position) > 0.1, "vehicle responds to drive input")
		main.player.touch_input = Vector2.ZERO
		vehicle.exit_vehicle()
		check_condition(main.player.current_vehicle == null, "player exits vehicle")
	var on_foot_start: Vector3 = main.player.global_position
	var skeleton: Skeleton3D = find_skeleton(main.player.model)
	var bone_index := -1
	var bone_before := Transform3D.IDENTITY
	if skeleton != null:
		bone_index = skeleton.find_bone("upperarm_l")
		if bone_index >= 0:
			bone_before = skeleton.get_bone_pose(bone_index)
	main.player.touch_input = Vector2(0.0, -1.0)
	for i in range(20):
		await physics_frame
	check_condition(main.player.global_position.distance_to(on_foot_start) > 0.1, "player responds to movement input")
	check_condition(main.player.animation_player.current_animation == "human/Walk", "walk clip is active")
	if skeleton != null and bone_index >= 0:
		check_condition(bone_before != skeleton.get_bone_pose(bone_index), "human skeleton animates during walk")
	main.player.touch_input = Vector2.ZERO
	print("SMOKE_RESULT failures=", failures.size())
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
