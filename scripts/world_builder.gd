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
var interiors: Array[Dictionary] = []
var cull_timer := 0.0
var quality_range := 200.0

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
	build_ground()
	build_water()
	build_roads()
	build_osm_buildings()
	build_central_district()
	build_inner_shops()
	build_south_district()
	build_park()
	build_bus_station()
	build_gas_station()
	build_street_details()
	build_map_labels()
	build_interiors()
	build_boundaries()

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
	for corner in corners:
		vertices.append(Vector3(corner.x, 0.0, corner.y))
		normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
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

func add_road_dashes(a: Vector2, b: Vector2) -> void:
	var direction := (b - a).normalized()
	var direction3 := Vector3(direction.x, 0.0, direction.y)
	var length := a.distance_to(b)
	var dash_count := maxi(1, int(length / 14.0))
	var lane := StandardMaterial3D.new()
	lane.albedo_color = Color(0.92, 0.76, 0.30)
	lane.roughness = 0.8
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

func build_roads() -> void:
	var asphalt := Color(0.12, 0.14, 0.16)
	var sidewalk := Color(0.38, 0.40, 0.39)
	for road in CityMapData.get_roads():
		var points: Array = road.get("points", [])
		var width: float = road["width"]
		for i in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			if a.distance_to(b) < 0.2:
				continue
			make_strip(a, b, width + 4.0, 0.005, sidewalk)
			make_strip(a, b, width, 0.025, asphalt)
			add_road_dashes(a, b)

func build_osm_buildings() -> void:
	for record in CityMapData.get_buildings():
		var point: Vector2 = record["position"]
		var dimensions: Vector2 = record["size"]
		var variant := str(record.get("variant", "house"))
		var id := int(record.get("id", 1))
		var path := ""
		var scale_value := 1.0
		match variant:
			"tower":
				path = BUILDINGS + "building-sample-tower-" + ["a", "b", "c", "d"][id % 4] + ".glb"
				scale_value = maxf(dimensions.x / 1.1, dimensions.y / 1.25)
			"villa":
				path = HOUSES + "house_type" + str(15 + id % 6).pad_zeros(2) + ".glb"
				scale_value = maxf(dimensions.x / 1.3, dimensions.y / 0.916) * 1.2
			"shop":
				path = BUILDINGS + "building-sample-house-b.glb"
				scale_value = maxf(dimensions.x, dimensions.y) / 1.2
			_:
				path = HOUSES + "house_type" + str(id % 21 + 1).pad_zeros(2) + ".glb"
				scale_value = maxf(dimensions.x / 1.3, dimensions.y / 0.916)
		scale_value = clampf(scale_value, 1.0, 12.0)
		var height := float(record.get("height", 5.0))
		add_building(path, Vector3(point.x, 0.0, point.y), scale_value, Vector3(dimensions.x, height, dimensions.y), float(record.get("yaw", 0.0)))

func build_central_district() -> void:
	var center: Vector3 = landmarks["business"]
	for i in range(4):
		var position := center + Vector3(-24.0 + float(i % 2) * 42.0, 0.0, -12.0 + float(i / 2) * 30.0)
		var path: String = BUILDINGS + "building-sample-tower-" + str(["a", "b", "c", "d"][i]) + ".glb"
		add_building(path, position, 9.0 + float(i % 2) * 2.0, Vector3(12.0, 30.0 + float(i) * 4.0, 12.0), float(i) * PI * 0.5)
	for i in range(3):
		var position := center + Vector3(-48.0 + float(i) * 42.0, 0.0, 28.0)
		add_building(HOUSES + "house_type" + str(2 + i).pad_zeros(2) + ".glb", position, 11.0, Vector3(17.0, 12.0, 13.0), float(i % 2) * PI)

func shop_definitions() -> Array:
	return [
		{"name": "Глебонтонов", "position": Vector3(-65.0, 0.0, -20.0), "color": Color(0.20, 0.65, 0.35)},
		{"name": "БазХозТов", "position": Vector3(-90.0, 0.0, -5.0), "color": Color(0.85, 0.55, 0.18)},
		{"name": "Электрожизнь", "position": Vector3(-30.0, 0.0, -75.0), "color": Color(0.20, 0.45, 0.85)},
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
	var shop_ids := ["gleb", "baz", "electro"]
	for i in range(shop_definitions().size()):
		var shop: Dictionary = shop_definitions()[i]
		var position: Vector3 = shop["position"]
		landmarks["shop_" + shop_ids[i]] = position
		add_building(BUILDINGS + "building-sample-house-b.glb", position, 6.0, Vector3(10.0, 5.0, 8.0))
		spawn_model(BUILDINGS + "building-window-awnings.glb", position + Vector3(0.0, 2.5, 4.2), 4.0)
		add_shop_sign(str(shop["name"]), position, shop["color"])

func build_south_district() -> void:
	var center: Vector3 = landmarks["south_villas"]
	var positions := [Vector3(-30, 0, -20), Vector3(0, 0, -20), Vector3(30, 0, -20), Vector3(-30, 0, 15), Vector3(0, 0, 15), Vector3(30, 0, 15)]
	for i in range(positions.size()):
		var position: Vector3 = center + positions[i]
		add_building(HOUSES + "house_type" + str(15 + i % 6).pad_zeros(2) + ".glb", position, 9.0 + float(i % 2), Vector3(13.0, 7.0, 11.0), float(i % 2) * PI * 0.5)
		if i % 2 == 0:
			var pool := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 4.0
			cylinder.bottom_radius = 4.0
			cylinder.height = 0.18
			pool.mesh = cylinder
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(0.08, 0.48, 0.68)
			material.roughness = 0.15
			pool.material_override = material
			pool.position = position + Vector3(10.0, 0.15, 8.0)
			add_child(pool)
	for i in range(8):
		var angle := float(i) * TAU / 8.0
		spawn_model(RETRO + "tree-large.glb", center + Vector3(cos(angle) * 48.0, 0.0, sin(angle) * 42.0), 4.0, angle)
	for offset in [Vector3(-12, 0, 38), Vector3(0, 0, 38), Vector3(12, 0, 38)]:
		spawn_model(RETRO + "detail-bench.glb", center + offset, 3.0)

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
	var tree_positions := [Vector3(-20, 0, -12), Vector3(20, 0, -12), Vector3(-20, 0, 12), Vector3(20, 0, 12), Vector3(-25, 0, 0), Vector3(25, 0, 0), Vector3(0, 0, -17), Vector3(0, 0, 17)]
	for i in range(tree_positions.size()):
		var path: String = RETRO + ("tree-park-large.glb" if i % 2 == 0 else "tree-large.glb")
		spawn_model(path, fountain + tree_positions[i], 3.5 + float(i % 3) * 0.3, float(i) * 0.7)
	for offset in [Vector3(-8, 0, 8), Vector3(8, 0, -8), Vector3(-8, 0, -8), Vector3(8, 0, 8)]:
		spawn_model(RETRO + "detail-bench.glb", fountain + offset, 2.5)

func build_bus_station() -> void:
	var center: Vector3 = landmarks["station"]
	add_building(BUILDINGS + "building-sample-house-a.glb", center + Vector3(-10, 0, -8), 8.0, Vector3(11.0, 7.0, 11.0))
	spawn_model(ROADS + "road_end.glb", center + Vector3(18.0, 0.0, 12.0), 12.0, PI * 0.5, false)
	spawn_model(ROADS + "light_curved.glb", center + Vector3(12.0, 0.0, -12.0), 4.0)
	spawn_model(CARS + "truck.glb", center + Vector3(18.0, 0.0, 12.0), 1.8, PI * 0.5)
	add_shop_sign("Автовокзал Касарги", center, Color(0.75, 0.65, 1.0))

func build_gas_station() -> void:
	var center: Vector3 = landmarks["gas_station"]
	add_building(BUILDINGS + "building-sample-house-b.glb", center, 5.0, Vector3(8.0, 5.0, 7.0))
	spawn_model(BUILDINGS + "roof-flat-awning-a.glb", center + Vector3(0, 4.0, 9.0), 5.0)
	for x in [-6.0, 6.0]:
		make_box(center + Vector3(x, 1.0, 9.0), Vector3(1.0, 2.0, 1.0), Color(0.75, 0.78, 0.80))
		add_collision(center + Vector3(x, 1.0, 9.0), Vector3(1.0, 2.0, 1.0))
	add_shop_sign("Газпромнефть", center, Color(0.95, 0.75, 0.20))

func build_street_details() -> void:
	var roads := CityMapData.get_roads()
	for road_index in range(roads.size()):
		if road_index % 2 != 0:
			continue
		var points: Array = roads[road_index].get("points", [])
		for i in range(1, points.size() - 1, 3):
			var point: Vector2 = points[i]
			spawn_model(ROADS + "light_square.glb", Vector3(point.x + 7.0, 0.0, point.y), 3.5)
	for position in [Vector3(-20, 0, -45), Vector3(35, 0, 5), Vector3(-75, 0, 55)]:
		spawn_model(RETRO + "detail-light-traffic.glb", position, 3.0)

func build_map_labels() -> void:
	for entry in CityMapData.get_labels():
		var label := Label3D.new()
		var label_position: Vector2 = entry["position"]
		var kind := str(entry["kind"])
		label.text = str(entry["text"])
		label.font_size = 48 if kind == "district" else (42 if kind == "shop" else 36)
		label.pixel_size = 0.025
		label.position = Vector3(label_position.x, 5.0 if kind == "shop" else (4.0 if kind == "district" else 1.0), label_position.y)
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
	add_room(cafe_center, "Кафе «Ташкент»", Color(0.65, 0.40, 0.20))
	interiors.append({"name": "Кафе «Ташкент»", "outside": landmarks["cafe_outside"], "inside": cafe_center})
	for i in range(shop_definitions().size()):
		var shop: Dictionary = shop_definitions()[i]
		var center := Vector3(300.0 + float(i) * 30.0, 0.0, 300.0)
		add_room(center, str(shop["name"]), shop["color"])
		var outside: Vector3 = shop["position"] + Vector3(0.0, 0.0, 7.0)
		interiors.append({"name": str(shop["name"]), "outside": outside, "inside": center})

func build_boundaries() -> void:
	var edge := CityMapData.MAP_SIZE * 0.5 - 2.0
	add_collision(Vector3(0.0, 2.0, -edge), Vector3(CityMapData.MAP_SIZE, 4.0, 1.0))
	add_collision(Vector3(0.0, 2.0, edge), Vector3(CityMapData.MAP_SIZE, 4.0, 1.0))
	add_collision(Vector3(-edge, 2.0, 0.0), Vector3(1.0, 4.0, CityMapData.MAP_SIZE))
	add_collision(Vector3(edge, 2.0, 0.0), Vector3(1.0, 4.0, CityMapData.MAP_SIZE))

func set_quality(quality: String) -> void:
	quality_range = {"low": 120.0, "medium": 200.0, "high": 300.0}.get(quality, 200.0)
