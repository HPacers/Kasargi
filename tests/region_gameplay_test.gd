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

func run() -> void:
	state = root.get_node("GameState")
	var main: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	check_condition(CityMapData.MAP_SIZE >= 4500.0 and float(CityMapData.get_region().get("area_km2", 0.0)) >= 20.0, "playable region exceeds five square kilometers")
	var reference_roads := 0
	for road in CityMapData.get_roads():
		reference_roads += 1 if str(road.get("source", "")) == "kasargi_reference.png" else 0
	check_condition(reference_roads >= 200, "irregular reference road graph is present")
	check_condition(CityMapData.get_villages().size() == 5 and CityMapData.get_trees().size() >= 1000, "reference villages and dense forest are present")
	var central_panel_count := 0
	var variants: Dictionary = {}
	for record in CityMapData.get_layout_buildings():
		variants[str(record["variant"])] = true
		var point: Vector2 = record["position"]
		if point.y < -80.0 and absf(point.x) < 75.0 and str(record["variant"]).begins_with("panel"):
			central_panel_count += 1
	check_condition(central_panel_count >= 3, "central district uses high panel blocks")
	check_condition(variants.size() >= 8, "building variants are diversified")
	var water: Node = main.world.water_system
	check_condition(water != null and water.bodies.size() >= 5, "dynamic water bodies exist")
	if water != null:
		var shader_valid := true
		for body in water.bodies:
			shader_valid = shader_valid and body["mesh"].material_override is ShaderMaterial and body["mesh"].material_override.shader.code.contains("TIME")
		check_condition(shader_valid, "water uses animated shader surfaces")
		var lake_point: Vector3 = water.find_interior_point()
		check_condition(water.is_in_water(lake_point), "reference lake is traversable water without a barrier")
		var point_query := PhysicsPointQueryParameters3D.new()
		point_query.position = lake_point
		point_query.collision_mask = 1
		var lake_barrier: bool = not main.get_world_3d().direct_space_state.intersect_point(point_query).is_empty()
		check_condition(not lake_barrier, "no collision barrier exists inside the lake")
		var old_height: float = water.surface_height(lake_point)
		water.time += 1.0
		check_condition(not is_equal_approx(old_height, water.surface_height(lake_point)), "water surface height animates")
	var buildings := get_nodes_in_group("buildings")
	if not buildings.is_empty():
		var lod_building: Node3D = buildings[0]
		main.world.lod_manager.update(lod_building.global_position, "medium")
		var near_ok: bool = lod_building.model.visible and not lod_building.get_node("LODProxy").visible
		main.world.lod_manager.update(lod_building.global_position + Vector3(150.0, 0.0, 0.0), "medium")
		var far_ok: bool = not lod_building.model.visible and lod_building.get_node("LODProxy").visible
		check_condition(near_ok and far_ok, "buildings switch between detailed and LOD proxy geometry")
	var vehicles := get_nodes_in_group("vehicle")
	check_condition(vehicles.size() >= 64, "full density spawns a substantial road traffic population")
	if not vehicles.is_empty():
		var vehicle: Node3D = vehicles[0]
		var old_collision: Vector3 = vehicle.box_shape.size
		var body: MeshInstance3D = vehicle.body_mesh_instance
		var old_vertices := PackedVector3Array()
		var old_surface_count := 0
		if body != null and body.mesh != null:
			old_vertices = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			old_surface_count = body.mesh.get_surface_count()
		vehicle.apply_impact(14.0, Vector3.FORWARD)
		var mesh_changed := true
		var surfaces_preserved := true
		var impact_visual_ok := false
		if body != null and body.mesh != null:
			mesh_changed = old_vertices != body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			surfaces_preserved = body.mesh.get_surface_count() == old_surface_count
			if vehicle.soft_body_active:
				impact_visual_ok = vehicle.soft_body != null and vehicle.soft_body.mesh.get_surface_count() == 1 and vehicle.impact_rigid_parts.size() == old_surface_count - 1 and vehicle.model.visible
			else:
				impact_visual_ok = mesh_changed and surfaces_preserved and body.visible and vehicle.model.visible
		check_condition(vehicle.damage > 0.0 and vehicle.deformation > 0.0 and vehicle.box_shape.size != old_collision and impact_visual_ok, "vehicle impact uses soft body or lossless deformation without hiding parts")
		if vehicle.soft_body_active:
			for impact_frame in range(40):
				await physics_frame
			check_condition(not vehicle.soft_body_active and vehicle.body_mesh_instance.visible and vehicle.model.visible and vehicle.impact_rigid_parts.is_empty(), "soft body restores the complete vehicle after impact")
		vehicle.toggle_lights()
		check_condition(vehicle.lights_on and not vehicle.headlights.is_empty() and vehicle.headlights[0].light_energy > 0.0, "vehicle headlights work")
		vehicle.toggle_lights()
		vehicle.enter(main.player)
		vehicle.speed = 20.0
		main.hud._process(0.0)
		check_condition(main.hud.speedometer_panel.visible and main.hud.speed_label.text.contains("72"), "speedometer shows vehicle speed")
		vehicle.exit_vehicle()
		main.camera_rig.target = main.player
		main.camera_rig.set_mode("third_person")
		check_condition(main.camera_rig.cycle_mode() == "first_person", "on-foot first-person camera mode works")
		vehicle.enter(main.player)
		main.camera_rig.target = vehicle
		main.camera_rig.handle_target_changed()
		check_condition(main.camera_rig.mode == "vehicle_third", "vehicle third-person camera mode works")
		check_condition(main.camera_rig.cycle_mode() == "hood", "vehicle hood camera mode works")
		vehicle.exit_vehicle()
	main.hud._update_control_context()
	var old_button_width: float = main.hud.interaction_button.size.x
	state.set_setting("button_layout", "center")
	state.set_setting("button_scale", 1.2)
	main.hud.layout_controls()
	check_condition(main.hud.interaction_button.position.x > 0.0 and main.hud.interaction_button.size.x > old_button_width, "centered configurable button layout works")
	state.reset_settings()
	main.apply_settings()
	print("REGION_GAMEPLAY_RESULT failures=", failures.size())
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
