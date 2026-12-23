extends SceneTree

const CityMapData = preload("res://scripts/city_map_data.gd")
const RoadGeometry = preload("res://scripts/road_geometry.gd")

var failures: Array[String] = []

func _init() -> void:
	call_deferred("run")

func check_condition(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)
	else:
		print("PASS: " + message)

func find_named(node: Node, fragment: String) -> Node:
	if node.name.to_lower().contains(fragment.to_lower()):
		return node
	for child in node.get_children():
		var result := find_named(child, fragment)
		if result != null:
			return result
	return null

func collect_aabb(node: Node, parent_transform: Transform3D, result: Array) -> void:
	var current := parent_transform
	if node is Node3D:
		current = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		var box := (node as MeshInstance3D).get_aabb()
		box = current * box
		if not bool(result[1]):
			result[0] = box
			result[1] = true
		else:
			result[0] = (result[0] as AABB).merge(box)
	for child in node.get_children():
		collect_aabb(child, current, result)

func run() -> void:
	var main: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var layout := CityMapData.get_layout_data()
	check_condition(not layout.is_empty(), "road-first layout exists")
	check_condition(not bool(layout.get("validation", {}).get("original_osm_building_positions_reused", true)), "OSM building positions are not reused")
	var roads := CityMapData.get_roads()
	var raw_roads := CityMapData.get_osm_roads()
	check_condition(roads.size() >= raw_roads.size() and roads.size() >= 30, "core and regional road corridors are retained")
	check_condition(float(layout.get("region", {}).get("area_km2", 0.0)) >= 5.0, "regional map covers at least five square kilometers")
	var village_names: Array[String] = []
	for village in CityMapData.get_villages():
		village_names.append(str(village["name"]))
	check_condition(CityMapData.get_villages().size() == 5 and village_names.has("Абдырова") and village_names.has("Долгодеревенское"), "reference village names are present")
	check_condition(CityMapData.get_trees().size() >= 100, "regional trees are present on the map")
	var smoothing_matches := true
	for road_index in range(mini(roads.size(), raw_roads.size())):
		var expected := RoadGeometry.smooth_polyline(raw_roads[road_index]["points"], 8)
		var actual: Array[Vector2] = roads[road_index]["points"]
		if expected.size() != actual.size():
			smoothing_matches = false
			break
		for point_index in range(expected.size()):
			if expected[point_index].distance_to(actual[point_index]) > 0.02:
				smoothing_matches = false
				break
	check_condition(smoothing_matches, "layout uses the documented centripetal Catmull-Rom formula")
	var ribbon := RoadGeometry.build_ribbon_mesh(roads[0]["points"], float(roads[0]["width"]))
	var ribbon_arrays := ribbon.surface_get_arrays(0) if ribbon != null else []
	check_condition(not ribbon_arrays.is_empty() and ribbon_arrays[Mesh.ARRAY_VERTEX].size() == roads[0]["points"].size() * 2 and ribbon_arrays[Mesh.ARRAY_INDEX].size() == (roads[0]["points"].size() - 1) * 6, "road is one continuous indexed ribbon, not per-turn quads")
	var layout_buildings := CityMapData.get_layout_buildings()
	check_condition(layout_buildings.size() >= 100, "deterministic roadside layout contains a dense city")
	var original_assets := true
	var layout_metadata := true
	var records_by_id: Dictionary = {}
	for record in layout_buildings:
		records_by_id[str(record["id"])] = record
		original_assets = original_assets and str(record["asset"]).begins_with("res://assets/kasargi-original/")
		layout_metadata = layout_metadata and record["footprint"].size() == 4 and float(record["road_setback"]) >= 4.0 and float(record["minimum_gap"]) >= 2.0
		layout_metadata = layout_metadata and (record["collision_size"] as Vector3).is_equal_approx(Vector3(record["size"].x, float(record["height"]), record["size"].y))
	check_condition(original_assets, "all building shells use original KASARGI assets")
	check_condition(layout_metadata, "every lot stores its setback, gap, footprint and matching collision dimensions")
	var building_nodes := get_nodes_in_group("buildings")
	check_condition(building_nodes.size() == layout_buildings.size(), "every layout lot has exactly one building body")
	var collision_alignment := true
	var model_alignment := true
	for node in building_nodes:
		var record: Dictionary = records_by_id.get(str(node.get_meta("layout_id", "")), {})
		if record.is_empty():
			collision_alignment = false
			continue
		var shape := node.get_node_or_null("FootprintCollision") as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D or not (shape.shape as BoxShape3D).size.is_equal_approx(node.collision_size):
			collision_alignment = false
			continue
		var size: Vector3 = node.collision_size
		var local_corners := [
			Vector3(-size.x * 0.5, 0.0, -size.z * 0.5),
			Vector3(size.x * 0.5, 0.0, -size.z * 0.5),
			Vector3(size.x * 0.5, 0.0, size.z * 0.5),
			Vector3(-size.x * 0.5, 0.0, size.z * 0.5),
		]
		for expected_point in record["footprint"]:
			var found := false
			for local_corner in local_corners:
				var world_corner: Vector3 = node.global_transform * local_corner
				if Vector2(world_corner.x, world_corner.z).distance_to(expected_point) < 0.05:
					found = true
					break
			collision_alignment = collision_alignment and found
		if node.model != null:
			var native: Vector3 = record["native_size"]
			var expected_scale := Vector3(node.collision_size.x / native.x, node.collision_size.y / native.y, node.collision_size.z / native.z)
			model_alignment = model_alignment and node.model.scale.distance_to(expected_scale) < 0.001
	check_condition(collision_alignment, "collision boxes transform onto the exact layout footprints")
	check_condition(model_alignment, "visual model scales match native bounds and collision dimensions")
	if not building_nodes.is_empty():
		var culled_building: Node3D = building_nodes[0]
		culled_building.set_culled(true)
		check_condition(not culled_building.visible and culled_building.collision_layer == 0, "distance culling disables invisible building collision")
		culled_building.set_culled(false)
	var manifest_file := FileAccess.open("res://assets/kasargi-original/manifest.json", FileAccess.READ)
	var manifest: Dictionary = JSON.parse_string(manifest_file.get_as_text())
	var asset_structure := true
	var parallax_structure := true
	var native_bounds := true
	for entry in manifest["assets"]:
		var packed := load(str(entry["file"])) as PackedScene
		var instance := packed.instantiate()
		for part_name in ["Structure", "Interior", "Glass", "Roof", "Details"]:
			asset_structure = asset_structure and find_named(instance, part_name) != null
		var glass := find_named(instance, "Glass") as MeshInstance3D
		var interior := find_named(instance, "Interior") as MeshInstance3D
		if glass == null or interior == null:
			parallax_structure = false
		else:
			var material: Material = glass.get_active_material(0)
			parallax_structure = parallax_structure and material is StandardMaterial3D and (material as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and (material as StandardMaterial3D).albedo_color.a < 0.99
			var interior_bounds: Array = [AABB(), false]
			collect_aabb(interior, Transform3D.IDENTITY, interior_bounds)
			parallax_structure = parallax_structure and bool(interior_bounds[1]) and (interior_bounds[0] as AABB).size.y > 0.5 and maxf((interior_bounds[0] as AABB).size.x, (interior_bounds[0] as AABB).size.z) > 1.0
		var bounds: Array = [AABB(), false]
		collect_aabb(instance, Transform3D.IDENTITY, bounds)
		var expected_native := Vector3(float(entry["native_size"][0]), float(entry["native_size"][1]), float(entry["native_size"][2]))
		native_bounds = native_bounds and bool(bounds[1]) and (bounds[0] as AABB).size.distance_to(expected_native) < 0.05
		instance.free()
	check_condition(asset_structure, "all original assets expose structure, interior, glass, roof and details")
	check_condition(parallax_structure, "recessed transparent glass has real geometric interior depth")
	check_condition(native_bounds, "imported original asset AABBs match the layout native sizes")
	var network: RefCounted = main.world.pedestrian_network
	check_condition(network.zones.size() >= 10, "designated pedestrian zones exist")
	var npc_safety := true
	for npc in get_nodes_in_group("npc"):
		npc_safety = npc_safety and network.is_point_safe(npc.global_position, str(npc.zone_id))
		if not npc.stationary:
			npc_safety = npc_safety and npc.patrol_points.size() >= 3
			for point_index in range(npc.patrol_points.size()):
				npc_safety = npc_safety and network.is_segment_safe(npc.patrol_points[point_index], npc.patrol_points[(point_index + 1) % npc.patrol_points.size()], str(npc.zone_id))
	check_condition(npc_safety, "NPC spawns and complete patrol segments stay inside safe zones")
	var zone_routes_safe := true
	for zone in CityMapData.get_pedestrian_zones():
		var route: Array[Vector3] = []
		for point in zone["route"]:
			route.append(Vector3(point.x, 0.0, point.y))
		for point_index in range(route.size()):
			zone_routes_safe = zone_routes_safe and network.is_segment_safe(route[point_index], route[(point_index + 1) % route.size()], str(zone["id"]))
	check_condition(zone_routes_safe, "every generated pedestrian zone route passes runtime safety validation")
	var crossing_rejected := false
	if not roads.is_empty():
		var road: Dictionary = roads[0]
		var points: Array[Vector2] = road["points"]
		var sample := RoadGeometry.sample_polyline(points, RoadGeometry.polyline_length(points) * 0.5)
		var center: Vector2 = sample["position"]
		var tangent: Vector2 = sample["tangent"]
		var normal := Vector2(-tangent.y, tangent.x)
		var half_width := float(road["width"]) * 0.5 + 3.0
		var a := center - normal * half_width
		var b := center + normal * half_width
		crossing_rejected = not network.is_point_safe(Vector3(center.x, 0.0, center.y)) and not network.is_segment_safe(Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y))
	check_condition(crossing_rejected, "runtime rejects a synthetic pedestrian crossing through a road")
	print("CITY_LAYOUT_RESULT failures=", failures.size())
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
