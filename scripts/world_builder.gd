extends Node3D

const ModelLibrary = preload("res://scripts/model_library.gd")
const CityMapData = preload("res://scripts/city_map_data.gd")
const RoadGeometry = preload("res://scripts/road_geometry.gd")
const PedestrianNetwork = preload("res://scripts/pedestrian_network.gd")
const MaterialLibrary = preload("res://scripts/material_library.gd")
const LodManager = preload("res://scripts/lod_manager.gd")
const WaterSystem = preload("res://scripts/water_system.gd")
const BuildingScene = preload("res://scenes/building.tscn")
const ROADS := "res://assets/kenney/city-kit-roads/Models/GLTF format/"
const HOUSES := "res://assets/kenney/city-kit-suburban/Models/GLTF format/"
const BUILDINGS := "res://assets/kenney/modular-buildings/Models/GLB format/"
const RETRO := "res://assets/kenney/retro-urban-kit/Models/GLB format/"
const CARS := "res://assets/kenney/car-kit/Models/GLB format/"
const TREES := "res://assets/kasargi-trees/"

var models := ModelLibrary.new()
var player: Node3D
var cullables: Array[Node3D] = []
var landmarks: Dictionary = {}
var interiors: Array[Dictionary] = []
var cull_timer := 0.0
var quality_range := 200.0
var pedestrian_network: RefCounted
var special_buildings: Dictionary = {}
var material_library := MaterialLibrary.new()
var lod_manager := LodManager.new()
var current_quality := "medium"
var lod_timer := 0.0
var water_system: Node3D
var terrain: Dictionary = {}
var terrain_heights := PackedFloat32Array()
var terrain_resolution := 0
var terrain_cell := 1.0
var terrain_minimum := -CityMapData.MAP_SIZE * 0.5

func height_at(point: Vector2) -> float:
	if terrain_heights.is_empty() or terrain_resolution < 2:
		return 0.0
	var grid_x := clampf((point.x - terrain_minimum) / terrain_cell, 0.0, float(terrain_resolution - 1))
	var grid_z := clampf((point.y - terrain_minimum) / terrain_cell, 0.0, float(terrain_resolution - 1))
	var x0 := int(floor(grid_x))
	var z0 := int(floor(grid_z))
	var x1 := mini(x0 + 1, terrain_resolution - 1)
	var z1 := mini(z0 + 1, terrain_resolution - 1)
	var tx := grid_x - float(x0)
	var tz := grid_z - float(z0)
	var h00 := terrain_heights[z0 * terrain_resolution + x0]
	var h10 := terrain_heights[z0 * terrain_resolution + x1]
	var h01 := terrain_heights[z1 * terrain_resolution + x0]
	var h11 := terrain_heights[z1 * terrain_resolution + x1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func _ready() -> void:
	build_world()

func _process(delta: float) -> void:
	lod_timer -= delta
	if player != null and lod_timer <= 0.0:
		lod_timer = 0.2
		lod_manager.update(player.global_position, current_quality)
	cull_timer -= delta
	if cull_timer > 0.0 or player == null:
		return
	cull_timer = 0.35
	for item in cullables:
		if not is_instance_valid(item):
			continue
		var should_show := item.global_position.distance_to(player.global_position) < quality_range
		if item.has_method("set_culled"):
			item.set_culled(not should_show)
		else:
			item.visible = should_show

func spawn_model(path: String, position: Vector3, scale_value: float = 1.0, yaw: float = 0.0, cull: bool = true) -> Node3D:
	var instance := models.instantiate(path, self, position, scale_value, yaw)
	if instance != null and cull:
		cullables.append(instance)
	return instance

func add_collision(position: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = position
	body.rotation.y = yaw
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)

func add_building(path: String, position: Vector3, scale_value: float, collision_size: Vector3, yaw: float = 0.0) -> Node3D:
	var building := BuildingScene.instantiate()
	building.configure(path, scale_value, collision_size, yaw)
	building.position = position
	add_child(building)
	cullables.append(building)
	return building

func add_original_building(record: Dictionary) -> Node3D:
	var building := BuildingScene.instantiate()
	building.configure_original(record)
	var point: Vector2 = record["position"]
	building.position = Vector3(point.x, height_at(point), point.y)
	add_child(building)
	lod_manager.register_building(building)
	cullables.append(building)
	var tag := str(record.get("tag", ""))
	if not tag.is_empty():
		special_buildings[tag] = record
	return building

func make_box(position: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	mesh_instance.material_override = material
	mesh_instance.position = position
	add_child(mesh_instance)
	return mesh_instance

func build_world() -> void:
	landmarks = CityMapData.get_landmarks()
	interiors.clear()
	special_buildings.clear()
	pedestrian_network = PedestrianNetwork.new()
	lod_manager = LodManager.new()
	build_ground()
	build_water()
	build_roads()
	build_layout_buildings()
	build_inner_shops()
	build_south_district()
	build_park()
	build_bus_station()
	build_gas_station()
	build_street_details()
	build_trees()
	build_map_labels()
	build_interiors()
	build_boundaries()

func build_ground() -> void:
	terrain = CityMapData.get_terrain()
	if terrain.is_empty():
		var ground := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(CityMapData.MAP_SIZE, CityMapData.MAP_SIZE)
		ground.mesh = plane
		ground.material_override = material_library.surface_material("ground")
		ground.position.y = -0.02
		add_child(ground)
		add_collision(Vector3(0.0, -0.12, 0.0), Vector3(CityMapData.MAP_SIZE, 0.2, CityMapData.MAP_SIZE))
		return
	terrain_resolution = int(terrain.get("resolution", 0))
	terrain_heights = terrain.get("heights", PackedFloat32Array())
	terrain_minimum = float(terrain.get("min_coordinate", -CityMapData.MAP_SIZE * 0.5))
	var map_size := float(terrain.get("map_size", CityMapData.MAP_SIZE))
	terrain_cell = map_size / float(maxi(1, terrain_resolution - 1))
	if terrain_resolution < 2 or terrain_heights.size() != terrain_resolution * terrain_resolution:
		push_error("Invalid terrain heightmap")
		return
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for z_index in range(terrain_resolution):
		var z := terrain_minimum + float(z_index) * terrain_cell
		for x_index in range(terrain_resolution):
			var x := terrain_minimum + float(x_index) * terrain_cell
			var height := terrain_heights[z_index * terrain_resolution + x_index]
			vertices.append(Vector3(x, height, z))
			uv.append(Vector2(float(x_index), float(z_index)) / float(terrain_resolution - 1))
			var left := terrain_heights[z_index * terrain_resolution + maxi(0, x_index - 1)]
			var right := terrain_heights[z_index * terrain_resolution + mini(terrain_resolution - 1, x_index + 1)]
			var down := terrain_heights[maxi(0, z_index - 1) * terrain_resolution + x_index]
			var up := terrain_heights[mini(terrain_resolution - 1, z_index + 1) * terrain_resolution + x_index]
			var dx := (right - left) / (2.0 * terrain_cell)
			var dz := (up - down) / (2.0 * terrain_cell)
			normals.append(Vector3(-dx, 1.0, -dz).normalized())
	for z_index in range(terrain_resolution - 1):
		for x_index in range(terrain_resolution - 1):
			var a := z_index * terrain_resolution + x_index
			var b := a + 1
			var c := a + terrain_resolution
			var d := c + 1
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := MeshInstance3D.new()
	ground.name = "Terrain"
	ground.mesh = mesh
	ground.material_override = material_library.surface_material("ground")
	ground.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(ground)
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(terrain_minimum + map_size * 0.5, 0.0, terrain_minimum + map_size * 0.5)
	body.scale = Vector3(terrain_cell, 1.0, terrain_cell)
	var shape := CollisionShape3D.new()
	var height_shape := HeightMapShape3D.new()
	height_shape.map_width = terrain_resolution
	height_shape.map_depth = terrain_resolution
	height_shape.map_data = terrain_heights
	shape.shape = height_shape
	body.add_child(shape)
	add_child(body)

func build_water() -> void:
	water_system = WaterSystem.new()
	water_system.name = "WaterSystem"
	add_child(water_system)
	water_system.configure(CityMapData.get_water_polygons())

func _add_road_mesh(points: Array[Vector2], width: float, height: float, color: Color) -> void:
	var mesh := RoadGeometry.build_ribbon_mesh(points, width, height, Callable(self, "height_at"))
	if mesh == null:
		return
	var road_mesh := MeshInstance3D.new()
	road_mesh.mesh = mesh
	var material := material_library.surface_material("sidewalk" if height < 0.01 else "asphalt")
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = material
	add_child(road_mesh)

func _add_road_dashes(points: Array[Vector2], width: float) -> void:
	if width < 12.0:
		return
	var total_length := RoadGeometry.polyline_length(points)
	var lane := StandardMaterial3D.new()
	lane.albedo_color = Color(0.92, 0.76, 0.30)
	lane.roughness = 0.8
	var distance := 7.0
	while distance < total_length - 3.0:
		var sample := RoadGeometry.sample_polyline(points, distance)
		var point: Vector2 = sample["position"]
		var tangent: Vector2 = sample["tangent"]
		var dash := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.18, 0.025, 3.0)
		dash.mesh = box
		dash.material_override = lane
		dash.position = Vector3(point.x, height_at(point) + 0.055, point.y)
		dash.rotation.y = atan2(-tangent.x, -tangent.y)
		add_child(dash)
		distance += 14.0

func build_roads() -> void:
	for road in CityMapData.get_roads():
		var points: Array[Vector2] = road.get("points", [])
		var width: float = road["width"]
		_add_road_mesh(points, width + 4.0, 0.005, Color(0.38, 0.40, 0.39))
		_add_road_mesh(points, width, 0.025, Color(0.12, 0.14, 0.16))
		_add_road_dashes(points, width)
	for intersection in CityMapData.get_intersections():
		var point: Vector2 = intersection["position"]
		var mesh := RoadGeometry.build_disc_mesh(point, float(intersection.get("radius", 7.0)), 0.03, 24, Callable(self, "height_at"))
		if mesh == null:
			continue
		var pad := MeshInstance3D.new()
		pad.mesh = mesh
		var material := material_library.surface_material("asphalt")
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		pad.material_override = material
		add_child(pad)

func build_layout_buildings() -> void:
	for record in CityMapData.get_layout_buildings():
		add_original_building(record)

func shop_definitions() -> Array:
	return [
		{"name": "Глебонтонов", "tag": "shop_gleb", "color": Color(0.20, 0.65, 0.35)},
		{"name": "БазХозТов", "tag": "shop_baz", "color": Color(0.85, 0.55, 0.18)},
		{"name": "Электрожизнь", "tag": "shop_electro", "color": Color(0.20, 0.45, 0.85)},
	]

func add_shop_sign(text_value: String, position: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text_value
	label.font_size = 48
	label.pixel_size = 0.025
	label.position = position + Vector3(0.0, 5.5, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 10
	label.outline_modulate = Color(0.02, 0.03, 0.05)
	label.modulate = color.lightened(0.35)
	add_child(label)
	cullables.append(label)

func build_inner_shops() -> void:
	for shop in shop_definitions():
		var tag := str(shop["tag"])
		var position: Vector3 = landmarks.get(tag, Vector3.ZERO)
		if special_buildings.has(tag):
			position = special_buildings[tag]["entrance"]
			landmarks[tag] = position
		add_shop_sign(str(shop["name"]), position, shop["color"])

func _safe_decoration_point(base: Vector3, zone_id: String) -> Vector3:
	var result := base
	if pedestrian_network != null and not pedestrian_network.is_point_safe(base):
		result = pedestrian_network.nearest_safe_point(base, zone_id)
	result.y = height_at(Vector2(result.x, result.z))
	return result

func build_south_district() -> void:
	var center: Vector3 = landmarks["south_villas"]
	for i in range(8):
		var angle := float(i) * TAU / 8.0
		var point := _safe_decoration_point(center + Vector3(cos(angle) * 24.0, 0.0, sin(angle) * 24.0), "south_villas")
		if pedestrian_network != null and not pedestrian_network.is_point_safe(point):
			continue
		var path: String = TREES + ("pine_detail.glb" if i % 2 == 0 else "broadleaf_detail.glb")
		spawn_model(path, point, 1.1 + float(i % 3) * 0.12, angle)
	for offset in [Vector3(-8, 0, 8), Vector3(8, 0, 8), Vector3(-8, 0, -8), Vector3(8, 0, -8)]:
		var point := _safe_decoration_point(center + offset, "south_villas")
		if pedestrian_network == null or pedestrian_network.is_point_safe(point):
			spawn_model(RETRO + "detail-bench.glb", point, 2.5)

func build_park() -> void:
	var fountain: Vector3 = landmarks["park"]
	var basin := MeshInstance3D.new()
	var basin_mesh := CylinderMesh.new()
	basin_mesh.top_radius = 5.0
	basin_mesh.bottom_radius = 5.0
	basin_mesh.height = 0.55
	basin.mesh = basin_mesh
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.55, 0.57, 0.54)
	stone.roughness = 0.85
	basin.material_override = stone
	basin.position = fountain + Vector3(0.0, 0.25, 0.0)
	add_child(basin)
	var water := MeshInstance3D.new()
	var water_mesh := CylinderMesh.new()
	water_mesh.top_radius = 4.3
	water_mesh.bottom_radius = 4.3
	water_mesh.height = 0.12
	water.mesh = water_mesh
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = Color(0.08, 0.48, 0.68)
	water_material.roughness = 0.12
	water_material.metallic = 0.3
	water.material_override = water_material
	water.position = fountain + Vector3(0.0, 0.58, 0.0)
	add_child(water)
	var column := MeshInstance3D.new()
	var column_mesh := CylinderMesh.new()
	column_mesh.top_radius = 0.65
	column_mesh.bottom_radius = 1.0
	column_mesh.height = 3.8
	column.mesh = column_mesh
	column.material_override = stone
	column.position = fountain + Vector3(0.0, 2.1, 0.0)
	add_child(column)
	var fountain_body := StaticBody3D.new()
	fountain_body.position = fountain + Vector3(0.0, 0.4, 0.0)
	fountain_body.collision_layer = 1
	var fountain_shape := CollisionShape3D.new()
	var fountain_collision := CylinderShape3D.new()
	fountain_collision.radius = 5.0
	fountain_collision.height = 0.8
	fountain_shape.shape = fountain_collision
	fountain_body.add_child(fountain_shape)
	add_child(fountain_body)
	var tree_positions := [Vector3(-20, 0, -12), Vector3(20, 0, -12), Vector3(-20, 0, 12), Vector3(20, 0, 12), Vector3(-25, 0, 0), Vector3(25, 0, 0), Vector3(0, 0, -17), Vector3(0, 0, 17)]
	for i in range(tree_positions.size()):
		var point := _safe_decoration_point(fountain + tree_positions[i], "park")
		if pedestrian_network != null and not pedestrian_network.is_point_safe(point):
			continue
		var path: String = TREES + ("pine_detail.glb" if i % 2 == 0 else "broadleaf_detail.glb")
		spawn_model(path, point, 1.1 + float(i % 3) * 0.12, float(i) * 0.7)
	for offset in [Vector3(-8, 0, 8), Vector3(8, 0, -8), Vector3(-8, 0, -8), Vector3(8, 0, 8)]:
		var point := _safe_decoration_point(fountain + offset, "park")
		if pedestrian_network == null or pedestrian_network.is_point_safe(point):
			spawn_model(RETRO + "detail-bench.glb", point, 2.5)

func build_bus_station() -> void:
	var center: Vector3 = landmarks["station"]
	if special_buildings.has("station"):
		var station_position: Vector2 = special_buildings["station"]["position"]
		center = Vector3(station_position.x, 0.0, station_position.y)
	add_shop_sign("Автовокзал Касарги", center, Color(0.75, 0.65, 1.0))
	var light_position := _safe_decoration_point(center + Vector3(12.0, 0.0, -12.0), "station")
	if pedestrian_network == null or pedestrian_network.is_point_safe(light_position):
		spawn_model(ROADS + "light_curved.glb", light_position, 4.0)

func build_gas_station() -> void:
	var center: Vector3 = landmarks["gas_station"]
	if special_buildings.has("gas_station"):
		var gas_position: Vector2 = special_buildings["gas_station"]["position"]
		center = Vector3(gas_position.x, 0.0, gas_position.y)
	add_shop_sign("Газпромнефть", center, Color(0.95, 0.75, 0.20))
	for offset in [Vector3(-4.0, 0.0, 5.0), Vector3(4.0, 0.0, 5.0)]:
		var point := _safe_decoration_point(center + offset, "gas_station")
		if pedestrian_network != null and not pedestrian_network.is_point_safe(point):
			continue
		make_box(point + Vector3(0.0, 1.0, 0.0), Vector3(1.0, 2.0, 1.0), Color(0.75, 0.78, 0.80))
		add_collision(point + Vector3(0.0, 1.0, 0.0), Vector3(1.0, 2.0, 1.0))

func build_street_details() -> void:
	var roads := CityMapData.get_roads()
	for road_index in range(roads.size()):
		if road_index % 2 != 0:
			continue
		var points: Array[Vector2] = roads[road_index].get("points", [])
		for i in range(1, points.size() - 1, 3):
			var point: Vector2 = points[i]
			var tangent := (points[i + 1] - points[i - 1]).normalized()
			var normal := Vector2(-tangent.y, tangent.x)
			var sidepoint := point + normal * (float(roads[road_index]["width"]) * 0.5 + 3.0)
			var zone_id: String = str(pedestrian_network.nearest_zone_id(Vector3(sidepoint.x, 0.0, sidepoint.y))) if pedestrian_network != null else ""
			var safe_point := _safe_decoration_point(Vector3(sidepoint.x, 0.0, sidepoint.y), zone_id)
			if pedestrian_network == null or pedestrian_network.is_point_safe(safe_point):
				spawn_model(ROADS + "light_square.glb", safe_point, 3.5)
	for position in [Vector3(-20, 0, -45), Vector3(35, 0, 5), Vector3(-75, 0, 55)]:
		var zone_id: String = str(pedestrian_network.nearest_zone_id(position)) if pedestrian_network != null else ""
		var safe_point := _safe_decoration_point(position, zone_id)
		if pedestrian_network == null or pedestrian_network.is_point_safe(safe_point):
			spawn_model(RETRO + "detail-light-traffic.glb", safe_point, 3.0)

func build_trees() -> void:
	for tree in CityMapData.get_trees():
		var point: Vector2 = tree["position"]
		var scale_value := float(tree.get("scale", 1.0))
		var variant := str(tree.get("variant", "broadleaf"))
		if variant not in ["broadleaf", "pine", "birch"]:
			variant = "broadleaf"
		var container := Node3D.new()
		container.name = "Tree"
		container.position = Vector3(point.x, height_at(point), point.y)
		add_child(container)
		var detail := models.instantiate(TREES + variant + "_detail.glb", container, Vector3.ZERO, scale_value, float(tree.get("yaw", 0.0)))
		if detail == null:
			container.queue_free()
			continue
		material_library.apply_tree(detail, variant)
		var proxy := models.instantiate(TREES + variant + "_lod.glb", container, Vector3.ZERO, scale_value, float(tree.get("yaw", 0.0)))
		if proxy == null:
			container.queue_free()
			continue
		proxy.name = "LODProxy"
		material_library.apply_tree(proxy, variant)
		proxy.visible = false
		lod_manager.register_tree(container, detail, proxy)
		cullables.append(container)

func build_map_labels() -> void:
	for entry in CityMapData.get_labels():
		var label := Label3D.new()
		var label_position: Vector2 = entry["position"]
		var kind := str(entry["kind"])
		label.text = str(entry["text"])
		label.font_size = 48 if kind == "district" else (42 if kind == "shop" else 36)
		label.pixel_size = 0.025
		label.position = Vector3(label_position.x, height_at(label_position) + (5.0 if kind == "shop" else (4.0 if kind == "district" else 1.0)), label_position.y)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.outline_size = 8
		label.outline_modulate = Color(0.02, 0.04, 0.07, 0.9)
		label.modulate = Color(0.65, 0.82, 1.0) if kind == "water" else Color(0.90, 0.94, 1.0)
		add_child(label)
		cullables.append(label)

func add_room(center: Vector3, title: String, accent: Color) -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.42, 0.31, 0.22)
	floor_mesh.material_override = floor_material
	floor_mesh.position = center + Vector3(0.0, -0.02, 0.0)
	add_child(floor_mesh)
	add_collision(center + Vector3(0.0, -0.12, 0.0), Vector3(20.0, 0.2, 20.0))
	for offset in [Vector3(0.0, 0.0, -10.0), Vector3(0.0, 0.0, 10.0), Vector3(-10.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0)]:
		var yaw := 0.0 if absf(offset.x) < 0.1 else PI * 0.5
		spawn_model(RETRO + "wall-a-flat-window.glb", center + offset, 5.0, yaw)
	add_collision(center + Vector3(0.0, 2.0, -10.0), Vector3(20.0, 4.0, 0.3))
	add_collision(center + Vector3(0.0, 2.0, 10.0), Vector3(20.0, 4.0, 0.3))
	add_collision(center + Vector3(-10.0, 2.0, 0.0), Vector3(0.3, 4.0, 20.0))
	add_collision(center + Vector3(10.0, 2.0, 0.0), Vector3(0.3, 4.0, 20.0))
	make_box(center + Vector3(0.0, 0.65, -4.0), Vector3(8.0, 1.3, 2.0), accent.darkened(0.25))
	add_collision(center + Vector3(0.0, 0.65, -4.0), Vector3(8.0, 1.3, 2.0))
	for i in range(3):
		make_box(center + Vector3(-6.0 + float(i) * 6.0, 1.5, -8.5), Vector3(4.0, 3.0, 0.8), accent.darkened(0.1 + float(i) * 0.08))
		for shelf in range(3):
			make_box(center + Vector3(-6.0 + float(i) * 6.0, 0.6 + float(shelf) * 0.8, -7.9), Vector3(3.6, 0.12, 1.2), Color(0.75, 0.68, 0.52))
	var label := Label3D.new()
	label.text = title
	label.font_size = 48
	label.pixel_size = 0.025
	label.position = center + Vector3(0.0, 4.0, -9.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = accent.lightened(0.35)
	label.outline_size = 8
	add_child(label)
	spawn_model(RETRO + "detail-bench.glb", center + Vector3(-4.0, 0.0, 4.0), 2.5)
	spawn_model(RETRO + "detail-bench.glb", center + Vector3(4.0, 0.0, 4.0), 2.5, PI)

func build_interiors() -> void:
	var cafe_center: Vector3 = landmarks["cafe_inside"]
	cafe_center.y = height_at(Vector2(cafe_center.x, cafe_center.z))
	add_room(cafe_center, "Кафе «Ташкент»", Color(0.65, 0.40, 0.20))
	interiors.append({"name": "Кафе «Ташкент»", "outside": landmarks["cafe_outside"], "inside": cafe_center})
	for i in range(shop_definitions().size()):
		var shop: Dictionary = shop_definitions()[i]
		var center := Vector3(300.0 + float(i) * 30.0, height_at(Vector2(300.0 + float(i) * 30.0, 300.0)), 300.0)
		add_room(center, str(shop["name"]), shop["color"])
		var outside: Vector3 = landmarks.get(str(shop["tag"]), Vector3.ZERO)
		interiors.append({"name": str(shop["name"]), "outside": outside, "inside": center})

func build_boundaries() -> void:
	var edge := CityMapData.MAP_SIZE * 0.5 - 2.0
	add_collision(Vector3(0.0, 2.0, -edge), Vector3(CityMapData.MAP_SIZE, 4.0, 1.0))
	add_collision(Vector3(0.0, 2.0, edge), Vector3(CityMapData.MAP_SIZE, 4.0, 1.0))
	add_collision(Vector3(-edge, 2.0, 0.0), Vector3(1.0, 4.0, CityMapData.MAP_SIZE))
	add_collision(Vector3(edge, 2.0, 0.0), Vector3(1.0, 4.0, CityMapData.MAP_SIZE))

func set_quality(quality: String) -> void:
	current_quality = quality
	quality_range = {"low": 240.0, "medium": 480.0, "high": 760.0}.get(quality, 480.0)
	if player != null:
		lod_manager.update(player.global_position, current_quality)
