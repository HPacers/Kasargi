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
	var state = root.get_node("GameState")
	state.reset_settings()
	var main: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var layout := CityMapData.get_layout_data()
	var terrain: Dictionary = layout.get("terrain", {})
	check_condition(int(terrain.get("resolution", 0)) >= 193 and (terrain.get("heights", []) as Array).size() == int(terrain.get("resolution", 0)) * int(terrain.get("resolution", 0)), "high-resolution terrain heightmap is generated")
	var terrain_body := main.world.get_node_or_null("TerrainCollision") as StaticBody3D
	check_condition(terrain_body != null and terrain_body.get_child(0) is CollisionShape3D and (terrain_body.get_child(0) as CollisionShape3D).shape is HeightMapShape3D, "terrain uses physical heightmap collision")
	check_condition(is_zero_approx(main.world.height_at(Vector2.ZERO)) and absf(main.world.height_at(Vector2(500.0, 500.0))) > 0.1, "terrain is flat in the core and relief exists outside")
	var reference_roads := 0
	var roads_wide := true
	for road in CityMapData.get_roads():
		reference_roads += 1 if str(road.get("source", "")) == "kasargi_reference.png" else 0
		roads_wide = roads_wide and float(road.get("width", 0.0)) >= 10.0
	check_condition(reference_roads >= 200 and roads_wide, "reference road graph replaces the ellipse with playable road widths")
	var tree_variants: Dictionary = {}
	var tree_node: Node3D = null
	for child in main.world.get_children():
		if child.name == "Tree":
			if tree_node == null:
				tree_node = child
	for tree in CityMapData.get_trees():
		tree_variants[str(tree.get("variant", ""))] = true
	check_condition(CityMapData.get_trees().size() >= 1000 and tree_variants.size() == 3, "dense forest contains all matched tree variants")
	if tree_node != null:
		var detail: Node3D = tree_node.get_child(0) as Node3D
		var proxy: Node3D = tree_node.get_node_or_null("LODProxy") as Node3D
		check_condition(detail != null and proxy != null and detail != proxy, "tree detail and LOD are real model instances")
		main.world.lod_manager.update(tree_node.global_position, "medium")
		var near_ok: bool = detail.visible and not proxy.visible
		main.world.lod_manager.update(tree_node.global_position + Vector3(100.0, 0.0, 0.0), "medium")
		var far_ok: bool = not detail.visible and proxy.visible
		check_condition(near_ok and far_ok, "tree LOD has no invisible transition gap")
	check_condition(get_nodes_in_group("npc").size() >= 64 and get_nodes_in_group("vehicle").size() >= 64, "full settings populate NPCs and vehicles")
	state.set_setting("npc_density", "low")
	state.set_setting("traffic_density", "low")
	main.apply_settings()
	var visible_npcs := 0
	var visible_vehicles := 0
	for npc in get_nodes_in_group("npc"):
		visible_npcs += 1 if npc.visible else 0
	for vehicle in get_nodes_in_group("vehicle"):
		visible_vehicles += 1 if vehicle.visible else 0
	check_condition(visible_npcs < 64 and visible_vehicles < 64 and main.aina.visible, "density settings reduce ambient population without removing quest NPCs")
	state.reset_settings()
	main.apply_settings()
	var water: Node = main.world.water_system
	var largest_water_vertices := 0
	for body in water.bodies:
		largest_water_vertices = maxi(largest_water_vertices, (body["mesh"].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	check_condition(largest_water_vertices > 1000, "large water bodies use dense tessellation")
	var lake_point := Vector3(313.59, 0.1, -454.59)
	check_condition(water.is_in_water(lake_point), "reference lake remains accessible")
	main.player.global_position = Vector3(500.0, 60.0, 500.0)
	main.player.velocity = Vector3.ZERO
	for index in range(240):
		await physics_frame
	check_condition(main.player.is_on_floor() and absf(main.player.global_position.y - main.world.height_at(Vector2(500.0, 500.0))) < 0.5, "player collides with real terrain relief")
	print("REFERENCE_WORLD_RESULT failures=", failures.size())
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
