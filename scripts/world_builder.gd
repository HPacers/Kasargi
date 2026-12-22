extends Node3D

const ModelLibrary = preload("res://scripts/model_library.gd")
const CityMapData = preload("res://scripts/city_map_data.gd")
const BuildingScene = preload("res://scenes/building.tscn")
const ROADS := "res://assets/kenney/city-kit-roads/Models/GLTF format/"
const HOUSES := "res://assets/kenney/city-kit-suburban/Models/GLTF format/"
const BUILDINGS := "res://assets/kenney/modular-buildings/Models/GLB format/"
const RETRO := "res://assets/kenney/retro-urban-kit/Models/GLB format/"
const CARS := "res://assets/kenney/car-kit/Models/GLB format/"

var models := ModelLibrary.new()
var player: Node3D
var cullables: Array[Node3D] = []
var landmarks: Dictionary = {}
var cull_timer := 0.0
var quality_range := 150.0

func _ready() -> void:
	build_world()

func _process(delta: float) -> void:
	cull_timer -= delta
	if cull_timer > 0.0 or player == null:
		return
	cull_timer = 0.35
	for item in cullables:
		if is_instance_valid(item):
			item.visible = item.global_position.distance_to(player.global_position) < quality_range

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

func build_world() -> void:
	landmarks = CityMapData.get_landmarks()
	build_ground()
	build_water()
	build_roads()
	build_park()
	build_business_district()
	build_market()
	build_bus_station()
	build_soviet_district()
	build_private_sector()
	build_residential_district()
	build_industrial_zone()
	build_outskirts()
	build_cemetery()
	build_gas_station()
	build_street_details()
	build_map_labels()
	landmarks["cafe_inside"] = Vector3(0.0, 0.0, 190.0)
	landmarks["cafe_outside"] = landmarks["market"] + Vector3(12.0, 0.0, 18.0)
	build_interior()
	build_boundaries()
	landmarks["market_seller"] = landmarks["market"] + Vector3(0.0, 0.0, 8.0)
	landmarks["station_driver"] = landmarks["station"] + Vector3(8.0, 0.0, 0.0)

func build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(CityMapData.MAP_SIZE, CityMapData.MAP_SIZE)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.20, 0.28, 0.18)
	material.roughness = 1.0
	ground.material_override = material
	ground.position.y = -0.02
	add_child(ground)
	add_collision(Vector3(0.0, -0.12, 0.0), Vector3(CityMapData.MAP_SIZE, 0.2, CityMapData.MAP_SIZE))

func build_water() -> void:
	for polygon in CityMapData.get_water_polygons():
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		for point in polygon:
			vertices.append(Vector3(point.x, 0.0, point.y))
			normals.append(Vector3.UP)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(polygon)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var water := MeshInstance3D.new()
		water.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.025, 0.20, 0.34)
		material.roughness = 0.18
		material.metallic = 0.35
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		water.material_override = material
		water.position.y = 0.01
		add_child(water)
		for i in range(polygon.size()):
			var a: Vector2 = polygon[i]
			var b: Vector2 = polygon[(i + 1) % polygon.size()]
			var delta := b - a
			if delta.length() < 0.1:
				continue
			var midpoint := (a + b) * 0.5
			add_collision(Vector3(midpoint.x, 1.5, midpoint.y), Vector3(delta.length(), 3.0, 0.8), -atan2(delta.y, delta.x))

func make_strip(a: Vector2, b: Vector2, width: float, height: float, color: Color) -> MeshInstance3D:
	var direction := (b - a).normalized()
	var side := Vector2(-direction.y, direction.x) * width * 0.5
	var corners := [a + side, a - side, b - side, b + side]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for corner in corners:
		vertices.append(Vector3(corner.x, 0.0, corner.y))
		normals.append(Vector3.UP)
	uvs = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var strip := MeshInstance3D.new()
	strip.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	strip.material_override = material
	strip.position.y = height
	add_child(strip)
	return strip

func build_roads() -> void:
	var asphalt := Color(0.12, 0.14, 0.16)
	var sidewalk := Color(0.38, 0.40, 0.39)
	var lane := StandardMaterial3D.new()
	lane.albedo_color = Color(0.92, 0.76, 0.30)
	lane.roughness = 0.8
	for road in CityMapData.get_roads():
		var a: Vector2 = road["a"]
		var b: Vector2 = road["b"]
		var width: float = road["width"]
		make_strip(a, b, width + 4.0, 0.005, sidewalk)
		make_strip(a, b, width, 0.025, asphalt)
		var direction := (b - a).normalized()
		var direction3 := Vector3(direction.x, 0.0, direction.y)
		var length := a.distance_to(b)
		var dash_count := maxi(1, int(length / 14.0))
		for i in range(dash_count):
			var point := a.lerp(b, (float(i) + 0.5) / float(dash_count))
			var dash := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.18, 0.025, 3.0)
			dash.mesh = box
			dash.material_override = lane
			dash.position = Vector3(point.x, 0.055, point.y)
			dash.rotation.y = atan2(-direction3.x, -direction3.z)
			add_child(dash)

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
	add_collision(fountain + Vector3(0.0, 0.4, 0.0), Vector3(9.0, 0.8, 9.0))
	for z in [-14.0, 14.0]:
		spawn_model(HOUSES + "path_long.glb", fountain + Vector3(0.0, 0.03, z), 7.0)
	for x in [-14.0, 14.0]:
		spawn_model(HOUSES + "path_long.glb", fountain + Vector3(x, 0.03, 0.0), 7.0, PI * 0.5)
	var tree_positions := [
		Vector3(-20, 0, -12), Vector3(20, 0, -12), Vector3(-20, 0, 12), Vector3(20, 0, 12),
		Vector3(-25, 0, 0), Vector3(25, 0, 0), Vector3(0, 0, -17), Vector3(0, 0, 17),
	]
	for i in range(tree_positions.size()):
		var path: String = RETRO + ("tree-park-large.glb" if i % 2 == 0 else "tree-large.glb")
		spawn_model(path, fountain + tree_positions[i], 3.5 + float(i % 3) * 0.3, float(i) * 0.7)
	for offset in [Vector3(-8, 0, 8), Vector3(8, 0, -8), Vector3(-8, 0, -8), Vector3(8, 0, 8)]:
		spawn_model(RETRO + "detail-bench.glb", fountain + offset, 2.5)
	for offset in [Vector3(-24, 0, -18), Vector3(24, 0, 18), Vector3(-24, 0, 18), Vector3(24, 0, -18)]:
		spawn_model(ROADS + "light_square.glb", fountain + offset, 3.5)

func build_business_district() -> void:
	var center: Vector3 = landmarks["business"]
	var positions := [center + Vector3(-5, 0, -5), center + Vector3(15, 0, -5), center + Vector3(-5, 0, 12)]
	for i in range(positions.size()):
		var path: String = BUILDINGS + "building-sample-tower-" + ["a", "b", "c"][i] + ".glb"
		add_building(path, positions[i], 7.0 + float(i % 2), Vector3(8.0, 20.0 + float(i) * 3.0, 8.0), float(i) * PI * 0.5)
	spawn_model(ROADS + "light_curvedDouble.glb", center + Vector3(20, 0, 18), 4.0)

func build_market() -> void:
	var center: Vector3 = landmarks["market"]
	add_building(BUILDINGS + "building-sample-house-b.glb", center + Vector3(-10, 0, -10), 6.0, Vector3(9.0, 6.0, 9.0))
	for i in range(4):
		var position := center + Vector3(-10.0 + float(i % 2) * 20.0, 0.0, 5.0 + float(i / 2) * 8.0)
		spawn_model(BUILDINGS + "building-window-awnings.glb", position, 3.5, float(i) * PI * 0.5)
		spawn_model(CARS + "box.glb", position + Vector3(0.0, 0.2, 1.5), 1.5)
	spawn_model(RETRO + "detail-awning-wide.glb", center + Vector3(0.0, 3.0, 12.0), 4.0)
	spawn_model(CARS + "sedan.glb", center + Vector3(18.0, 0.0, 12.0), 1.8, PI * 0.5)

func build_bus_station() -> void:
	var center: Vector3 = landmarks["station"]
	add_building(BUILDINGS + "building-sample-house-a.glb", center + Vector3(-10, 0, -8), 8.0, Vector3(11.0, 7.0, 11.0))
	spawn_model(ROADS + "road_end.glb", center + Vector3(22.0, 0.0, 12.0), 12.0, PI * 0.5, false)
	spawn_model(ROADS + "light_curved.glb", center + Vector3(12.0, 0.0, -12.0), 4.0)
	spawn_model(CARS + "truck.glb", center + Vector3(18.0, 0.0, 12.0), 1.8, PI * 0.5)

func spawn_soviet_building(center: Vector3, variant: int) -> void:
	var wall := RETRO + ("wall-a-door.glb" if variant == 0 else "wall-a.glb")
	var side := RETRO + ("wall-b-window.glb" if variant == 1 else "wall-b.glb")
	spawn_model(wall, center + Vector3(0.0, 0.0, -4.0), 8.0)
	spawn_model(wall, center + Vector3(0.0, 0.0, 4.0), 8.0, PI)
	spawn_model(side, center + Vector3(-4.0, 0.0, 0.0), 8.0, PI * 0.5)
	spawn_model(side, center + Vector3(4.0, 0.0, 0.0), 8.0, -PI * 0.5)
	spawn_model((BUILDINGS + "roof-gable.glb") if variant % 2 == 0 else (RETRO + "roof-metal-type-a.glb"), center + Vector3(0.0, 3.2, 0.0), 8.0)
	add_collision(center + Vector3(0.0, 1.6, -4.0), Vector3(8.0, 3.2, 0.35))
	add_collision(center + Vector3(0.0, 1.6, 4.0), Vector3(8.0, 3.2, 0.35))
	add_collision(center + Vector3(-4.0, 1.6, 0.0), Vector3(0.35, 3.2, 8.0))
	add_collision(center + Vector3(4.0, 1.6, 0.0), Vector3(0.35, 3.2, 8.0))
	for offset in [Vector3(-2.0, 1.7, -4.2), Vector3(2.0, 1.7, -4.2)]:
		spawn_model(RETRO + "window-small-type-a.glb", center + offset, 3.0)

func build_soviet_district() -> void:
	var positions := [Vector3(-60, 0, 20), Vector3(-35, 0, 20), Vector3(-60, 0, 42)]
	for i in range(positions.size()):
		spawn_soviet_building(positions[i], i)

func build_private_sector() -> void:
	var positions := [Vector3(-105, 0, 70), Vector3(-85, 0, 70), Vector3(-105, 0, 92), Vector3(-85, 0, 92)]
	for i in range(positions.size()):
		var path: String = HOUSES + "house_type" + str(10 + i).pad_zeros(2) + ".glb"
		add_building(path, positions[i], 5.0 + float(i % 2), Vector3(7.0, 5.0, 7.0), float(i % 2) * PI * 0.5)
		spawn_model(HOUSES + "fence_medium.glb", positions[i] + Vector3(0.0, 0.0, 5.0), 4.0)
	for i in range(5):
		spawn_model(RETRO + "tree-small.glb", Vector3(-112.0 + float(i) * 8.0, 0.0, 100.0), 3.0)

func build_residential_district() -> void:
	var positions := [
		Vector3(-55, 0, 70), Vector3(-35, 0, 70), Vector3(-55, 0, 92), Vector3(-35, 0, 92),
		Vector3(0, 0, 70), Vector3(20, 0, 70), Vector3(0, 0, 92), Vector3(20, 0, 92),
		Vector3(50, 0, 70), Vector3(50, 0, 92),
	]
	for i in range(positions.size()):
		var path: String = HOUSES + "house_type" + str((i % 8) + 1).pad_zeros(2) + ".glb"
		add_building(path, positions[i], 5.5, Vector3(7.0, 5.0, 7.0), float(i % 2) * PI)
	for i in range(8):
		var position := Vector3(-65.0 + float(i % 4) * 25.0, 0.0, 62.0 + float(i / 4) * 45.0)
		spawn_model(HOUSES + ("tree_large.glb" if i % 2 == 0 else "tree_small.glb"), position, 3.5, float(i))

func build_industrial_zone() -> void:
	var positions := [Vector3(-105, 0, -120), Vector3(-70, 0, -120), Vector3(-35, 0, -120)]
	for i in range(positions.size()):
		add_building(BUILDINGS + "building-sample-house-c.glb", positions[i], 8.0, Vector3(12.0, 7.0, 10.0), float(i % 2) * PI)
		spawn_model(CARS + ("truck-flat.glb" if i % 2 == 0 else "delivery.glb"), positions[i] + Vector3(9.0, 0.0, 7.0), 1.8, PI * 0.5)
	for i in range(4):
		spawn_model(RETRO + "pallet.glb", Vector3(-95.0 + float(i) * 18.0, 0.0, -103.0), 3.0)

func build_outskirts() -> void:
	var positions := [Vector3(-110, 0, 135), Vector3(-70, 0, 135), Vector3(-30, 0, 135), Vector3(10, 0, 135)]
	for i in range(positions.size()):
		add_building(HOUSES + "house_type" + str(15 + i).pad_zeros(2) + ".glb", positions[i], 5.0, Vector3(7.0, 5.0, 7.0), float(i) * PI * 0.5)
	for i in range(16):
		var angle := float(i) * TAU / 16.0
		spawn_model(RETRO + ("tree-pine-large.glb" if i % 2 == 0 else "tree-large.glb"), Vector3(cos(angle) * 145.0, 0.0, sin(angle) * 145.0), 4.0, angle)

func build_cemetery() -> void:
	var center: Vector3 = landmarks["cemetery"]
	for offset in [Vector3(-14, 0, -10), Vector3(14, 0, -10), Vector3(-14, 0, 10), Vector3(14, 0, 10)]:
		spawn_model(RETRO + "wall-fence.glb", center + offset, 4.0, PI * 0.5 if absf(offset.x) > 0.1 else 0.0)
	for i in range(6):
		spawn_model(RETRO + "detail-block.glb", center + Vector3(-9.0 + float(i % 3) * 9.0, 0.0, -4.0 + float(i / 3) * 8.0), 2.0)

func build_gas_station() -> void:
	var center: Vector3 = landmarks["lenden"]
	add_building(BUILDINGS + "building-sample-house-b.glb", center + Vector3(0, 0, -10), 5.0, Vector3(8.0, 5.0, 7.0))
	spawn_model(BUILDINGS + "roof-flat-awning-a.glb", center + Vector3(0, 4.0, 7.0), 5.0)
	for x in [-6.0, 6.0]:
		var pump := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, 2.0, 1.0)
		pump.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.75, 0.78, 0.80)
		pump.material_override = material
		pump.position = center + Vector3(x, 1.0, 7.0)
		add_child(pump)
		add_collision(center + Vector3(x, 1.0, 7.0), Vector3(1.0, 2.0, 1.0))

func build_street_details() -> void:
	for x in [-120.0, -75.0, -20.0, 35.0, 75.0]:
		for z in [-120.0, -60.0, 0.0, 60.0, 120.0]:
			spawn_model(ROADS + "light_square.glb", Vector3(x + 8.0, 0.0, z), 3.5)
	for position in [Vector3(-20, 0, -45), Vector3(35, 0, 5), Vector3(-75, 0, 55)]:
		spawn_model(RETRO + "detail-light-traffic.glb", position, 3.0)
	for position in [Vector3(-97, 0, -45), Vector3(-75, 0, -20), Vector3(35, 0, 30)]:
		spawn_model(CARS + "sedan.glb", position, 1.8, PI * 0.5)

func build_map_labels() -> void:
	for entry in CityMapData.get_labels():
		var label := Label3D.new()
		var label_position: Vector2 = entry["position"]
		label.text = str(entry["text"])
		label.font_size = 48 if entry["kind"] == "district" else 36
		label.pixel_size = 0.025
		label.position = Vector3(label_position.x, 4.0 if entry["kind"] == "district" else 1.0, label_position.y)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.outline_size = 8
		label.outline_modulate = Color(0.02, 0.04, 0.07, 0.9)
		label.modulate = Color(0.65, 0.82, 1.0) if entry["kind"] == "water" else Color(0.90, 0.94, 1.0)
		add_child(label)
		cullables.append(label)

func build_interior() -> void:
	var center: Vector3 = landmarks["cafe_inside"]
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
	spawn_model(RETRO + "detail-bench.glb", center + Vector3(-4.0, 0.0, 0.0), 2.5)
	spawn_model(RETRO + "detail-bench.glb", center + Vector3(4.0, 0.0, 0.0), 2.5, PI)

func build_boundaries() -> void:
	add_collision(Vector3(0.0, 2.0, -158.0), Vector3(320.0, 4.0, 1.0))
	add_collision(Vector3(0.0, 2.0, 158.0), Vector3(320.0, 4.0, 1.0))
	add_collision(Vector3(-158.0, 2.0, 0.0), Vector3(1.0, 4.0, 320.0))
	add_collision(Vector3(158.0, 2.0, 0.0), Vector3(1.0, 4.0, 320.0))

func set_quality(quality: String) -> void:
	quality_range = {"low": 90.0, "medium": 150.0, "high": 220.0}.get(quality, 150.0)
