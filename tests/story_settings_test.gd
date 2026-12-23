extends SceneTree

const CityMapData = preload("res://scripts/city_map_data.gd")

var failures: Array[String] = []
var state: Variant

func _init() -> void:
	call_deferred("run")

func check_condition(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)
	else:
		print("PASS: " + message)

func finish_dialogue(main: Variant) -> void:
	var count: int = main.quest_manager.current_lines.size()
	for i in range(count):
		main.hud.advance_dialogue()

func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var result := find_skeleton(child)
		if result != null:
			return result
	return null

func upper_arm_pose(node: Node) -> Transform3D:
	var skeleton := find_skeleton(node)
	if skeleton == null:
		return Transform3D.IDENTITY
	var bone := skeleton.find_bone("upperarm_l")
	return skeleton.get_bone_pose(bone) if bone >= 0 else Transform3D.IDENTITY

func run() -> void:
	state = root.get_node("GameState")
	var main: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	check_condition(main.player.model.get_node_or_null("Outfit") != null and main.player.model.get_node_or_null("Hair") != null, "player has clothing and hair parts")
	var animation_players: Array = main.player.model.get_meta("human_animation_players", [])
	check_condition(animation_players.size() == 3, "base, outfit and hair have synchronized animators")
	var outfit_pose_before := upper_arm_pose(main.player.model.get_node("Outfit"))
	var hair_pose_before := upper_arm_pose(main.player.model.get_node("Hair"))
	var vehicle_models_valid := true
	var realistic_vehicle_count := 0
	var wheel_nodes_valid := true
	for vehicle in get_nodes_in_group("vehicle"):
		vehicle_models_valid = vehicle_models_valid and vehicle.model != null
		if vehicle.model_path.contains("Realistic Car Pack"):
			realistic_vehicle_count += 1
			wheel_nodes_valid = wheel_nodes_valid and not vehicle.wheels.is_empty()
	check_condition(vehicle_models_valid, "all spawned vehicle models load")
	check_condition(realistic_vehicle_count >= 6, "realistic car pack provides varied traffic")
	check_condition(wheel_nodes_valid, "realistic vehicles expose wheel nodes")
	check_condition(main.world.interiors.size() == 4, "cafe and three shop interiors exist")
	check_condition(get_nodes_in_group("door").size() == 8, "all interior entrances and exits exist")
	check_condition(CityMapData.get_buildings().size() >= 200, "OSM building dataset is densely populated")
	check_condition(CityMapData.get_attribution().contains("OpenStreetMap"), "OSM attribution is included")
	state.quest_index = 4
	state.branch_flags.clear()
	main.quest_manager.apply_saved_state()
	var branch_cases: Array = [
		{"id": "market", "npc": main.seller, "location": "shop_gleb"},
		{"id": "station", "npc": main.driver, "location": "golden_keys"},
		{"id": "park", "npc": main.aina, "location": "a_frame"},
		{"id": "electronics", "npc": main.shopkeeper, "location": "shop_baz"},
		{"id": "villa", "npc": main.villa_owner, "location": "gas_station"},
	]
	for branch_case in branch_cases:
		var branch_id := str(branch_case["id"])
		var npc: Node3D = branch_case["npc"]
		var location_id := str(branch_case["location"])
		main.player.global_position = npc.global_position + Vector3(0, 0, 2)
		await physics_frame
		check_condition(main.quest_manager.interact_with(npc), branch_id + " branch can be selected")
		finish_dialogue(main)
		check_condition(main.quest_manager.branch_active and main.quest_manager.branch_objective_active, branch_id + " branch becomes an active travel objective")
		check_condition(main.quest_manager.get_target_position().distance_to(main.world.landmarks[location_id]) < 0.1, branch_id + " branch marker points to the real destination")
		check_condition(main.quest_manager.get_location_ids().has(location_id), branch_id + " destination is checked by world proximity")
		main.player.global_position = main.world.landmarks[location_id]
		main.location_timer = 0.0
		main._process(0.0)
		check_condition(state.branch_flags.has(branch_id) and not main.quest_manager.branch_active, branch_id + " branch completes at its destination")
	var old_width: float = main.hud.interaction_button.size.x
	state.set_setting("hud_scale", 1.4)
	main.hud.layout_controls()
	check_condition(main.hud.interaction_button.size.x > old_width, "HUD scale enlarges action buttons")
	state.set_setting("invert_camera_x", true)
	main.camera_rig.yaw = 0.0
	main.camera_rig.rotate_view(Vector2(10, 0))
	check_condition(main.camera_rig.yaw > 0.0, "camera X inversion setting works")
	state.set_setting("npc_density", "low")
	main.apply_settings()
	check_condition(main.aina.visible, "quest NPC remains available at low density")
	var ambient_hidden := false
	for npc in get_nodes_in_group("npc"):
		if str(npc.get_meta("quest_id", "")).is_empty() and not npc.visible:
			ambient_hidden = true
	check_condition(ambient_hidden, "ambient NPC density setting works")
	state.set_setting("music_volume", 0.25)
	main.audio.apply_volume()
	var music_bus := AudioServer.get_bus_index("Music")
	check_condition(music_bus >= 0 and is_equal_approx(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.25)), "separate music volume works")
	main.player.touch_input = Vector2(0, -1)
	for i in range(10):
		await physics_frame
	var synchronized := true
	for animation_player in animation_players:
		synchronized = synchronized and animation_player.current_animation == "human/Walk"
	check_condition(synchronized, "clothing and hair follow walking animation")
	check_condition(outfit_pose_before != upper_arm_pose(main.player.model.get_node("Outfit")), "outfit skeleton animates during walking")
	check_condition(hair_pose_before != upper_arm_pose(main.player.model.get_node("Hair")), "hair skeleton animates during walking")
	main.player.touch_input = Vector2.ZERO
	state.reset_settings()
	state.quest_index = 0
	state.branch_flags.clear()
	main.apply_settings()
	print("STORY_SETTINGS_RESULT failures=", failures.size())
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
