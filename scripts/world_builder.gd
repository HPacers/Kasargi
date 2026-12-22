extends Node3D

const ModelLibrary = preload("res://scripts/model_library.gd")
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
var quality_range := 125.0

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

func add_collision(position: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = position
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
	build_ground()
	build_roads()
	build_park()
	build_business_district()
	build_market()
	build_bus_station()
	build_residential_district()
	build_soviet_district()
	build_private_sector()
	build_industrial_zone()
	build_outskirts()
	build_street_details()
	build_interior()
	build_boundaries()
	landmarks["park"] = Vector3(0.0, 0.0, 0.0)
	landmarks["market"] = Vector3(-60.0, 0.0, -60.0)
	landmarks["station"] = Vector3(-60.0, 0.0, 0.0)
	landmarks["business"] = Vector3(60.0, 0.0, -60.0)

func build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(240.0, 240.0)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.24, 0.34, 0.20)
	material.roughness = 1.0
	ground.material_override = material
	ground.position.y = -0.09
	add_child(ground)
	add_collision(Vector3(0.0, -0.2, 0.0), Vector3(240.0, 0.2, 240.0))

func build_roads() -> void:
	var coordinates := [-80, -40, 40, 80]
	for x in coordinates:
		for z in coordinates:
			spawn_model(ROADS + "road_crossroad.glb", Vector3(x, -0.4, z), 20.0, 0.0, false)
	for x in coordinates:
		for z in range(-80, 81, 20):
			if z in coordinates:
				continue
			spawn_model(ROADS + "road_straight.glb", Vector3(x, -0.4, z), 20.0, 0.0, false)
	for z in coordinates:
		for x in range(-80, 81, 20):
			if x in coordinates:
				continue
			spawn_model(ROADS + "road_straight.glb", Vector3(x, -0.4, z), 20.0, PI * 0.5, false)

func build_park() -> void:
	var fountain := Vector3(0.0, 0.0, 0.0)
	spawn_model(ROADS + "road_roundabout.glb", fountain + Vector3(0.0, -0.12, 0.0), 8.0)
	var water := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 3.0
	cylinder.bottom_radius = 3.0
	cylinder.height = 0.22
	water.mesh = cylinder
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = Color(0.12, 0.55, 0.78, 0.82)
	water_material.roughness = 0.15
	water_material.metallic = 0.25
	water.material_override = water_material
	water.position = fountain + Vector3(0.0, 0.42, 0.0)
	add_child(water)
	spawn_model(BUILDINGS + "building-sample-tower-a.glb", fountain, 1.25)
	add_collision(fountain + Vector3(0.0, 0.45, 0.0), Vector3(7.0, 0.9, 7.0))
	for z in [-14.0, 14.0]:
		spawn_model(HOUSES + "path_long.glb", Vector3(0.0, 0.02, z), 8.0, 0.0)
	for x in [-14.0, 14.0]:
		spawn_model(HOUSES + "path_long.glb", Vector3(x, 0.02, 0.0), 8.0, PI * 0.5)
	var tree_positions := [
		Vector3(-24, 0, -24), Vector3(24, 0, -24), Vector3(-24, 0, 24), Vector3(24, 0, 24),
		Vector3(-30, 0, 0), Vector3(30, 0, 0), Vector3(0, 0, -30), Vector3(0, 0, 30),
		Vector3(-18, 0, 30), Vector3(18, 0, -30), Vector3(-32, 0, -12), Vector3(32, 0, 12),
	]
	for i in range(tree_positions.size()):
		var path: String = RETRO + ("tree-park-large.glb" if i % 2 == 0 else "tree-large.glb")
		spawn_model(path, tree_positions[i], 4.0 + float(i % 3) * 0.35, float(i) * 0.7)
	for position in [Vector3(-8, 0, 8), Vector3(8, 0, -8), Vector3(-8, 0, -8), Vector3(8, 0, 8)]:
		spawn_model(RETRO + "detail-bench.glb", position, 3.0, 0.0)
	for position in [Vector3(-36, 0, -36), Vector3(36, 0, 36), Vector3(-36, 0, 36), Vector3(36, 0, -36)]:
		spawn_model(ROADS + "light_square.glb", position, 4.0)

func build_business_district() -> void:
	var positions := [Vector3(60, 0, -60), Vector3(20, 0, -60), Vector3(60, 0, -20)]
	var names := ["a", "b", "c", "d"]
	for i in range(positions.size()):
		var path: String = BUILDINGS + "building-sample-tower-" + names[i % names.size()] + ".glb"
		add_building(path, positions[i], 8.0 + float(i % 2), Vector3(10.0, 22.0, 10.0), float(i) * PI * 0.5)
	spawn_model(BUILDINGS + "building-window-balcony.glb", Vector3(52, 8, -52), 5.0)
	spawn_model(ROADS + "light_curvedDouble.glb", Vector3(40, 0, -40), 5.0)

func build_market() -> void:
	var center := Vector3(-60, 0, -60)
	add_building(BUILDINGS + "building-sample-house-b.glb", center + Vector3(-8, 0, -8), 7.0, Vector3(9.0, 6.0, 9.0))
	for i in range(4):
		var position := center + Vector3(-10.0 + float(i % 2) * 20.0, 0.0, 8.0 + float(i / 2) * 8.0)
		spawn_model(BUILDINGS + "building-window-awnings.glb", position, 4.0, float(i) * PI * 0.5)
		spawn_model(CARS + "box.glb", position + Vector3(0.0, 0.2, 1.5), 2.0)
	spawn_model(RETRO + "detail-awning-wide.glb", center + Vector3(0.0, 3.0, 12.0), 5.0)
	landmarks["market_seller"] = center + Vector3(0.0, 0.0, 8.0)

func build_bus_station() -> void:
	var center := Vector3(-60, 0, 0)
	add_building(BUILDINGS + "building-sample-house-a.glb", center + Vector3(-8, 0, -8), 10.0, Vector3(12.0, 8.0, 12.0))
	spawn_model(ROADS + "road_end.glb", center + Vector3(12.0, -0.4, 10.0), 20.0, PI * 0.5, false)
	spawn_model(ROADS + "light_curved.glb", center + Vector3(10.0, 0.0, -10.0), 5.0)
	spawn_model(CARS + "truck.glb", center + Vector3(12.0, 0.0, 10.0), 2.0, PI * 0.5)
	landmarks["station_driver"] = center + Vector3(8.0, 0.0, 0.0)

func build_residential_district() -> void:
	var positions := [Vector3(-60, 0, 60), Vector3(-20, 0, 60), Vector3(20, 0, 60), Vector3(60, 0, 60), Vector3(-20, 0, 20)]
	for i in range(positions.size()):
		var path: String = HOUSES + "house_type" + str(i + 1).pad_zeros(2) + ".glb"
		add_building(path, positions[i], 8.0, Vector3(10.0, 6.0, 8.0), float(i % 2) * PI)
	for i in range(8):
		var position := Vector3(-32.0 + float(i % 4) * 20.0, 0.0, 32.0 + float(i / 4) * 40.0)
		spawn_model(HOUSES + ("tree_large.glb" if i % 2 == 0 else "tree_small.glb"), position, 4.0, float(i))

func build_soviet_district() -> void:
	var positions := [Vector3(-60, 0, 20), Vector3(-20, 0, 20), Vector3(-60, 0, -20)]
	for i in range(positions.size()):
		spawn_soviet_building(positions[i], i)

func spawn_soviet_building(center: Vector3, variant: int) -> void:
	var wall := RETRO + ("wall-a-door.glb" if variant == 0 else "wall-a.glb")
	var side := RETRO + ("wall-b-window.glb" if variant == 1 else "wall-b.glb")
	spawn_model(wall, center + Vector3(0.0, 0.0, -6.0), 12.0, 0.0)
	spawn_model(wall, center + Vector3(0.0, 0.0, 6.0), 12.0, PI)
	spawn_model(side, center + Vector3(-6.0, 0.0, 0.0), 12.0, PI * 0.5)
	spawn_model(side, center + Vector3(6.0, 0.0, 0.0), 12.0, -PI * 0.5)
	spawn_model((BUILDINGS + "roof-gable.glb") if variant % 2 == 0 else (RETRO + "roof-metal-type-a.glb"), center + Vector3(0.0, 4.8, 0.0), 12.0)
	add_collision(center + Vector3(0.0, 2.4, -6.0), Vector3(12.0, 4.8, 0.35))
	add_collision(center + Vector3(0.0, 2.4, 6.0), Vector3(12.0, 4.8, 0.35))
	add_collision(center + Vector3(-6.0, 2.4, 0.0), Vector3(0.35, 4.8, 12.0))
	add_collision(center + Vector3(6.0, 2.4, 0.0), Vector3(0.35, 4.8, 12.0))
	for offset in [Vector3(-3.0, 2.5, -6.2), Vector3(3.0, 2.5, -6.2)]:
		spawn_model(RETRO + "window-small-type-a.glb", center + offset, 4.0)

func build_private_sector() -> void:
	var positions := [Vector3(20, 0, 20), Vector3(60, 0, 20), Vector3(20, 0, 60), Vector3(60, 0, 60)]
	for i in range(positions.size()):
		var path: String = HOUSES + "house_type" + str(10 + i).pad_zeros(2) + ".glb"
		add_building(path, positions[i], 6.0 + float(i % 2), Vector3(8.0, 5.0, 7.0), float(i % 2) * PI * 0.5)
		spawn_model(HOUSES + "fence_medium.glb", positions[i] + Vector3(0.0, 0.0, 7.0), 5.0)
	for i in range(6):
		spawn_model(RETRO + "tree-small.glb", Vector3(12.0 + float(i % 3) * 24.0, 0.0, 32.0 + float(i / 3) * 32.0), 4.0)

func build_industrial_zone() -> void:
	var positions := [Vector3(-40, 0, -100), Vector3(0, 0, -100), Vector3(40, 0, -100)]
	for i in range(positions.size()):
		add_building(BUILDINGS + "building-sample-house-c.glb", positions[i], 10.0, Vector3(14.0, 8.0, 12.0), float(i % 2) * PI)
		spawn_model(CARS + ("truck-flat.glb" if i % 2 == 0 else "delivery.glb"), positions[i] + Vector3(10.0, 0.0, 8.0), 2.0, PI * 0.5)
	for i in range(4):
		spawn_model(RETRO + "pallet.glb", Vector3(-20.0 + float(i) * 14.0, 0.0, -88.0), 4.0)

func build_outskirts() -> void:
	var positions := [Vector3(-40, 0, 100), Vector3(0, 0, 100), Vector3(40, 0, 100)]
	for i in range(positions.size()):
		add_building(HOUSES + "house_type" + str(15 + i).pad_zeros(2) + ".glb", positions[i], 6.0, Vector3(8.0, 5.0, 7.0), float(i) * PI * 0.5)
	for i in range(12):
		var angle := float(i) * TAU / 12.0
		spawn_model(RETRO + ("tree-pine-large.glb" if i % 2 == 0 else "tree-large.glb"), Vector3(cos(angle) * 105.0, 0.0, sin(angle) * 105.0), 5.0, angle)

func build_street_details() -> void:
	for position in [Vector3(40, 0, 0), Vector3(-40, 0, 0), Vector3(0, 0, 40), Vector3(0, 0, -40)]:
		spawn_model(BUILDINGS + "roof-flat-awning-a.glb", position + Vector3(0.0, 5.0, 0.0), 7.0)
		spawn_model(BUILDINGS + "building-sample-house-b.glb", position + Vector3(8.0, 0.0, 8.0), 4.0)
		spawn_model(CARS + "sedan.glb", position + Vector3(-5.0, 0.0, 5.0), 2.0, PI * 0.5)
	for x in [-80, -40, 40, 80]:
		for z in [-60, -20, 20, 60]:
			spawn_model(ROADS + "light_square.glb", Vector3(x + 10.0, 0.0, z), 4.0)

func build_interior() -> void:
	var center := Vector3(0.0, 0.0, 150.0)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.42, 0.31, 0.22)
	floor_mesh.material_override = floor_material
	floor_mesh.position = center + Vector3(0.0, -0.08, 0.0)
	add_child(floor_mesh)
	add_collision(center + Vector3(0.0, -0.2, 0.0), Vector3(20.0, 0.2, 20.0))
	for offset in [Vector3(0.0, 0.0, -10.0), Vector3(0.0, 0.0, 10.0), Vector3(-10.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0)]:
		var yaw := 0.0 if absf(offset.x) < 0.1 else PI * 0.5
		spawn_model(RETRO + "wall-a-flat-window.glb", center + offset, 5.0, yaw)
	add_collision(center + Vector3(0.0, 2.0, -10.0), Vector3(20.0, 4.0, 0.3))
	add_collision(center + Vector3(0.0, 2.0, 10.0), Vector3(20.0, 4.0, 0.3))
	add_collision(center + Vector3(-10.0, 2.0, 0.0), Vector3(0.3, 4.0, 20.0))
	add_collision(center + Vector3(10.0, 2.0, 0.0), Vector3(0.3, 4.0, 20.0))
	spawn_model(RETRO + "detail-bench.glb", center + Vector3(-4.0, 0.0, 0.0), 3.0)
	spawn_model(RETRO + "detail-bench.glb", center + Vector3(4.0, 0.0, 0.0), 3.0, PI)
	landmarks["cafe_inside"] = center

func build_boundaries() -> void:
	add_collision(Vector3(0.0, 2.0, -118.0), Vector3(240.0, 4.0, 1.0))
	add_collision(Vector3(0.0, 2.0, 118.0), Vector3(240.0, 4.0, 1.0))
	add_collision(Vector3(-118.0, 2.0, 0.0), Vector3(1.0, 4.0, 240.0))
	add_collision(Vector3(118.0, 2.0, 0.0), Vector3(1.0, 4.0, 240.0))

func set_quality(quality: String) -> void:
	quality_range = {"low": 75.0, "medium": 125.0, "high": 180.0}.get(quality, 125.0)
