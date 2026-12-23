extends Node3D

const PLAYER_SCENE = preload("res://scenes/player.tscn")
const NPC_SCENE = preload("res://scenes/npc.tscn")
const VEHICLE_SCENE = preload("res://scenes/vehicle.tscn")
const HUD_SCENE = preload("res://scenes/hud.tscn")
const WorldBuilder = preload("res://scripts/world_builder.gd")
const CityMapData = preload("res://scripts/city_map_data.gd")
const QuestManager = preload("res://scripts/quest_manager.gd")
const ThirdPersonCamera = preload("res://scripts/third_person_camera.gd")
const AudioManager = preload("res://scripts/audio_manager.gd")
const Door = preload("res://scripts/door.gd")
const QuestMarker = preload("res://scripts/quest_marker.gd")
const RoadGeometry = preload("res://scripts/road_geometry.gd")
const CARS := "res://assets/kenney/car-kit/Models/GLB format/"
const QCARS := "res://assets/quaternius/Realistic Car Pack/"
const CHARACTERS := "res://assets/quaternius/Universal Base Characters[Standard]/Base Characters/Godot - UE/"

var world: Node3D
var player: CharacterBody3D
var camera_rig: Node3D
var quest_manager: Node
var hud: CanvasLayer
var audio: Node
var aina: Node3D
var seller: Node3D
var driver: Node3D
var shopkeeper: Node3D
var villa_owner: Node3D
var nearest_interactable: Node3D
var last_save_succeeded := false
var last_load_succeeded := false
var interaction_timer := 0.0
var location_timer := 0.0
var day_time := 0.28
var sun: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var scene_environment: Environment
var quest_marker: Node3D

func _ready() -> void:
	world = WorldBuilder.new()
	world.name = "World"
	add_child(world)
	player = PLAYER_SCENE.instantiate() as CharacterBody3D
	player.position = world.landmarks.get("player_spawn", Vector3(-47.5, 0.2, -50.0))
	add_child(player)
	if GameState.continue_requested:
		var saved_data := GameState.read_save()
		if not saved_data.is_empty():
			GameState.apply_save(saved_data)
			var saved_position: Variant = saved_data.get("position", [])
			if saved_position is Array and saved_position.size() == 3:
				player.position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
		GameState.continue_requested = false
	camera_rig = ThirdPersonCamera.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.target = player
	audio = AudioManager.new()
	audio.name = "AudioManager"
	add_child(audio)
	spawn_npcs()
	spawn_vehicles()
	for interior in world.interiors:
		var inside: Vector3 = interior["inside"]
		var outside: Vector3 = interior["outside"]
		var interior_name := str(interior["name"])
		spawn_door("Войти: " + interior_name, outside, inside + Vector3(0.0, 0.2, 8.0))
		spawn_door("Выйти: " + interior_name, inside + Vector3(0.0, 0.0, -8.0), outside)
	quest_manager = QuestManager.new()
	quest_manager.name = "QuestManager"
	add_child(quest_manager)
	quest_manager.setup(player, {"aina": aina, "seller": seller, "driver": driver, "electronics": shopkeeper, "villa": villa_owner}, world.landmarks)
	quest_marker = QuestMarker.new()
	quest_marker.name = "QuestMarker"
	add_child(quest_marker)
	hud = HUD_SCENE.instantiate() as CanvasLayer
	hud.name = "HUD"
	add_child(hud)
	hud.setup(self, player, world, quest_manager, camera_rig)
	world.player = player
	setup_lighting()
	apply_settings()

func spawn_npcs() -> void:
	var park: Vector3 = world.landmarks.get("park", Vector3(-15, 0, -45))
	var market: Vector3 = world.landmarks.get("market", Vector3(-105, 0, -25))
	var station: Vector3 = world.landmarks.get("station", Vector3(25, 0, -145))
	var business: Vector3 = world.landmarks.get("business", Vector3(15, 0, -105))
	var south: Vector3 = world.landmarks.get("south_villas", Vector3(-80, 0, 110))
	aina = spawn_npc("Айна", "aina", CHARACTERS + "Superhero_Female_FullBody.gltf", park + Vector3(0.0, 0.0, 8.0), [], true)
	seller = spawn_npc("Продавец", "seller", CHARACTERS + "Superhero_Male_FullBody.gltf", world.landmarks.get("market_seller", market + Vector3(0, 0, 8)), [], true)
	driver = spawn_npc("Водитель", "driver", CHARACTERS + "Superhero_Male_FullBody.gltf", world.landmarks.get("station_driver", station + Vector3(8, 0, 0)), [], true)
	spawn_npc("Гульнара", "", CHARACTERS + "Superhero_Female_FullBody.gltf", park + Vector3(-15, 0, 15), [park + Vector3(-15, 0, 15), park + Vector3(15, 0, 15), park + Vector3(15, 0, -15), park + Vector3(-15, 0, -15)])
	spawn_npc("Тимур", "", CHARACTERS + "Superhero_Male_FullBody.gltf", business + Vector3(35, 0, 25), [business + Vector3(35, 0, 25), business + Vector3(35, 0, -25), business + Vector3(-35, 0, -25), business + Vector3(-35, 0, 25)])
	spawn_npc("Медина", "", CHARACTERS + "Superhero_Female_FullBody.gltf", market + Vector3(-15, 0, 15), [market + Vector3(-15, 0, 15), market + Vector3(15, 0, 15), market + Vector3(15, 0, -15), market + Vector3(-15, 0, -15)])
	spawn_npc("Сапар", "", CHARACTERS + "Superhero_Male_FullBody.gltf", station + Vector3(-15, 0, 12), [station + Vector3(-15, 0, 12), station + Vector3(15, 0, 12), station + Vector3(15, 0, -12), station + Vector3(-15, 0, -12)])
	spawn_npc("Рассул", "", CHARACTERS + "Superhero_Male_FullBody.gltf", south + Vector3(-30, 0, -20), [south + Vector3(-30, 0, -20), south + Vector3(30, 0, -20), south + Vector3(30, 0, 15), south + Vector3(-30, 0, 15)])
	spawn_npc("Вера", "", CHARACTERS + "Superhero_Female_FullBody.gltf", station + Vector3(-15, 0, 12), [], true)
	spawn_npc("Алина", "", CHARACTERS + "Superhero_Female_FullBody.gltf", Vector3(1, 0, -65), [Vector3(1, 0, -65), Vector3(-7, 0, -86), Vector3(0, 0, -111), Vector3(40, 0, -216)])
	spawn_npc("Даниил", "", CHARACTERS + "Superhero_Male_FullBody.gltf", Vector3(72, 0, -16), [Vector3(72, 0, -16), Vector3(8, 0, 68), Vector3(-6, 0, 78), Vector3(-75, 0, 118)])
	spawn_npc("Марина", "", CHARACTERS + "Superhero_Female_FullBody.gltf", Vector3(58, 0, -25), [Vector3(58, 0, -25), Vector3(39, 0, -19), Vector3(23, 0, -4), Vector3(-4, 0, 28), Vector3(-24, 0, 43)])
	shopkeeper = spawn_npc("Продавец «Электрожизни»", "electronics", CHARACTERS + "Superhero_Male_FullBody.gltf", world.landmarks.get("shop_electro", Vector3(-30, 0, -75)) + Vector3(0, 0, 6), [], true)
	villa_owner = spawn_npc("Хозяин виллы", "villa", CHARACTERS + "Superhero_Male_FullBody.gltf", south + Vector3(0, 0, 25), [], true)
	for village in CityMapData.get_villages():
		var center: Vector2 = village["center"]
		spawn_npc("Житель " + str(village["name"]), "", CHARACTERS + "Superhero_Female_FullBody.gltf" if village["id"].hash() % 2 == 0 else CHARACTERS + "Superhero_Male_FullBody.gltf", Vector3(center.x, 0.0, center.y), [], false)
	var zones: Array = world.pedestrian_network.zones
	var ambient_index := 0
	while get_tree().get_nodes_in_group("npc").size() < 64 and ambient_index < 256 and not zones.is_empty():
		var zone: Dictionary = zones[ambient_index % zones.size()]
		var route: Array[Vector3] = world.pedestrian_network.route_for_zone(str(zone["id"]))
		if route.size() >= 3:
			var point: Vector3 = route[(ambient_index * 3) % route.size()]
			var path := CHARACTERS + ("Superhero_Female_FullBody.gltf" if ambient_index % 2 == 0 else "Superhero_Male_FullBody.gltf")
			spawn_npc("Житель " + str(ambient_index + 1), "", path, point, route, false, str(zone["id"]))
		ambient_index += 1

func spawn_npc(npc_name: String, quest_id: String, path: String, position_value: Vector3, points: Array[Vector3] = [], stationary: bool = false, forced_zone: String = "") -> Node3D:
	var npc := NPC_SCENE.instantiate() as CharacterBody3D
	var network: RefCounted = world.pedestrian_network
	var zone_id: String = forced_zone if not forced_zone.is_empty() else str(network.nearest_zone_id(position_value))
	match quest_id:
		"aina":
			zone_id = "park"
		"seller":
			zone_id = "market"
		"driver":
			zone_id = "station"
		"electronics":
			zone_id = "shop_electro"
		"villa":
			zone_id = "south_villas"
	var safe_position: Vector3 = network.nearest_safe_point(position_value, zone_id)
	safe_position.y = world.height_at(Vector2(safe_position.x, safe_position.z))
	var safe_points: Array[Vector3] = []
	if not stationary:
		safe_points = network.sanitize_route(points, zone_id)
	npc.configure(npc_name, path, safe_points, stationary)
	npc.position = safe_position
	npc.zone_id = zone_id
	npc.pedestrian_network = network
	npc.set_meta("quest_id", quest_id)
	add_child(npc)
	npc.position.y = world.height_at(Vector2(npc.position.x, npc.position.z))
	return npc

func spawn_vehicles() -> void:
	spawn_vehicle("Седан", QCARS + "NormalCar1.fbx", Vector3(23.0, 0.0, -4.0), [], false)
	var taxi_route: Array[Vector3] = [Vector3(1, 0, -65), Vector3(-7, 0, -86), Vector3(0, 0, -111), Vector3(40, 0, -216), Vector3(0, 0, -111), Vector3(-7, 0, -86)]
	spawn_vehicle("Такси", QCARS + "Taxi.fbx", Vector3(1.0, 0.0, -65.0), taxi_route, true)
	var delivery_route: Array[Vector3] = [Vector3(58, 0, -25), Vector3(39, 0, -19), Vector3(23, 0, -4), Vector3(-4, 0, 28), Vector3(-24, 0, 43), Vector3(-4, 0, 28), Vector3(23, 0, -4)]
	spawn_vehicle("Доставка", QCARS + "NormalCar2.fbx", Vector3(58.0, 0.0, -25.0), delivery_route, true)
	var suv_route: Array[Vector3] = [Vector3(72, 0, -16), Vector3(8, 0, 68), Vector3(-6, 0, 78), Vector3(-75, 0, 118), Vector3(-6, 0, 78), Vector3(8, 0, 68)]
	spawn_vehicle("SUV", QCARS + "SUV.fbx", Vector3(72.0, 0.0, -16.0), suv_route, true)
	spawn_vehicle("Спорткар", QCARS + "SportsCar.fbx", Vector3(-4.0, 0.0, 28.0), [], false)
	spawn_vehicle("Люкс", CARS + "suv-luxury.glb", Vector3(-80.0, 0.0, 110.0), [], false)
	var police_route: Array[Vector3] = [Vector3(5, 0, -53), Vector3(0, 0, -42), Vector3(-7, 0, -32), Vector3(-30, 0, -8), Vector3(-42, 0, 4), Vector3(-30, 0, -8), Vector3(-7, 0, -32)]
	spawn_vehicle("Полиция", QCARS + "Cop.fbx", Vector3(5.0, 0.0, -53.0), police_route, true)
	spawn_vehicle("Скорая", CARS + "ambulance.glb", Vector3(-28.0, 0.0, -82.0), [], false)
	spawn_vehicle("Пожарная", CARS + "firetruck.glb", Vector3(25.0, 0.0, -145.0), [], false)
	spawn_vehicle("Грузовик", CARS + "truck.glb", Vector3(0.0, 0.0, -111.0), taxi_route, true)
	spawn_vehicle("Хэтчбек", CARS + "hatchback-sports.glb", Vector3(35.0, 0.0, 5.0), [], false)
	spawn_vehicle("Ван", CARS + "van.glb", Vector3(-45.0, 0.0, 20.0), [], false)
	spawn_vehicle("Гоночный", CARS + "race.glb", Vector3(65.0, 0.0, -40.0), [], false)
	spawn_vehicle("Спорткар 2", QCARS + "SportsCar2.fbx", Vector3(-20.0, 0.0, 35.0), [], false)
	spawn_vehicle("Трактор", CARS + "tractor.glb", Vector3(-90.0, 0.0, 105.0), [], false)
	_spawn_reference_traffic()

func _make_traffic_route(road: Dictionary) -> Array[Vector3]:
	var points: Array[Vector2] = road.get("points", [])
	var length := RoadGeometry.polyline_length(points)
	if length < 90.0:
		return []
	var forward: Array[Vector3] = []
	var distance := 0.0
	while distance < length:
		var sample := RoadGeometry.sample_polyline(points, distance)
		var point: Vector2 = sample["position"]
		forward.append(Vector3(point.x, world.height_at(point), point.y))
		distance += 32.0
	if forward.size() < 3:
		return []
	var route: Array[Vector3] = forward.duplicate()
	for index in range(forward.size() - 2, 0, -1):
		route.append(forward[index])
	return route

func _spawn_reference_traffic() -> void:
	var routes: Array[Array] = []
	for road in CityMapData.get_roads():
		var route := _make_traffic_route(road)
		if route.size() >= 4:
			routes.append(route)
	if routes.is_empty():
		return
	var occupied: Array[Vector3] = []
	for vehicle in get_tree().get_nodes_in_group("vehicle"):
		occupied.append(vehicle.global_position)
	var models := [QCARS + "NormalCar1.fbx", QCARS + "NormalCar2.fbx", QCARS + "Taxi.fbx", QCARS + "SUV.fbx", QCARS + "SportsCar.fbx", CARS + "sedan.glb", CARS + "hatchback-sports.glb", CARS + "van.glb"]
	var route_index := 0
	var attempts := 0
	while get_tree().get_nodes_in_group("vehicle").size() < 64 and attempts < 512 and not routes.is_empty():
		var route: Array[Vector3] = routes[route_index % routes.size()]
		var blocked := false
		for point in route:
			for occupied_point in occupied:
				if Vector2(point.x, point.z).distance_to(Vector2(occupied_point.x, occupied_point.z)) < 12.0:
					blocked = true
					break
			if blocked:
				break
		var start_index := 0
		var start := Vector3.ZERO
		if not blocked:
			start_index = (attempts * 5 + route_index * 3) % route.size()
			start = route[start_index]
			for vehicle in get_tree().get_nodes_in_group("vehicle"):
				if Vector2(start.x, start.z).distance_to(Vector2(vehicle.global_position.x, vehicle.global_position.z)) < 10.0:
					blocked = true
					break
		if not blocked:
			var ordered: Array[Vector3] = []
			for offset in range(1, route.size() + 1):
				ordered.append(route[(start_index + offset) % route.size()])
			var vehicle_name := "Трафик " + str(attempts + 1)
			spawn_vehicle(vehicle_name, models[attempts % models.size()], start, ordered, true)
		route_index += 1
		attempts += 1

func spawn_door(interaction_name: String, position_value: Vector3, arrival: Vector3) -> Node3D:
	var door := Door.new()
	door.configure(interaction_name, arrival)
	door.position = position_value
	add_child(door)
	return door

func spawn_vehicle(vehicle_name: String, path: String, position_value: Vector3, route: Array[Vector3], autopilot: bool) -> Node3D:
	var vehicle := VEHICLE_SCENE.instantiate() as CharacterBody3D
	vehicle.configure(vehicle_name, path, route, autopilot)
	vehicle.position = Vector3(position_value.x, world.height_at(Vector2(position_value.x, position_value.z)) + 0.08, position_value.z)
	add_child(vehicle)
	return vehicle

func setup_lighting() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	scene_environment = environment
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.34, 0.68)
	sky_material.sky_horizon_color = Color(0.68, 0.80, 0.92)
	sky_material.ground_bottom_color = Color(0.12, 0.18, 0.12)
	sky_material.ground_horizon_color = Color(0.52, 0.64, 0.54)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.55
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.62, 0.72, 0.82)
	environment.fog_light_energy = 0.45
	environment.fog_density = 0.006
	environment.fog_sky_affect = 0.15
	environment.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	environment.ssao_radius = 1.0
	environment.ssao_intensity = 1.4
	environment.ssao_power = 2.0
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_bloom = 0.05
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.05
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.12
	world_environment.environment = environment
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.91, 0.76)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)

func _process(delta: float) -> void:
	if player == null or camera_rig == null:
		return
	player.camera_yaw = camera_rig.yaw
	quest_marker.visible = quest_manager.has_quest_marker() and bool(GameState.settings.get("quest_markers", true))
	if quest_marker.visible:
		quest_marker.position = quest_manager.get_target_position() + Vector3(0.0, 3.2, 0.0)
	if player.current_vehicle != null and is_instance_valid(player.current_vehicle):
		camera_rig.target = player.current_vehicle
	else:
		camera_rig.target = player
	camera_rig.handle_target_changed()
	audio.set_engine_active(player.current_vehicle != null)
	interaction_timer -= delta
	if interaction_timer <= 0.0:
		interaction_timer = 0.15
		nearest_interactable = find_nearest_interactable()
	location_timer -= delta
	if location_timer <= 0.0:
		location_timer = 0.5
		for location_id in quest_manager.get_location_ids():
			if world.landmarks.has(location_id) and player.global_position.distance_to(world.landmarks[location_id]) < 14.0:
				quest_manager.discover_location(location_id)
	day_time = fmod(day_time + delta * 0.0008 * float(GameState.settings.get("time_speed", 1.0)), 1.0)
	var sun_height := sin(day_time * TAU)
	sun.rotation.y = day_time * TAU
	sun.light_energy = clampf(0.15 + sun_height * 0.95, 0.08, 1.15)
	if sky_material != null:
		sky_material.sky_top_color = Color(0.12 + maxf(sun_height, 0.0) * 0.10, 0.25 + maxf(sun_height, 0.0) * 0.22, 0.48 + maxf(sun_height, 0.0) * 0.30)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and hud != null:
			hud.toggle_pause()
		elif event.keycode == KEY_E or event.keycode == KEY_ENTER:
			interact()
		elif event.keycode == KEY_F:
			toggle_vehicle()
		elif event.keycode == KEY_C and camera_rig != null:
			camera_rig.cycle_mode()
			if hud != null:
				hud.show_notice(camera_rig.get_mode_label())
		elif event.keycode == KEY_F5:
			save_game()
		elif event.keycode == KEY_F9:
			load_game()

func find_nearest_interactable() -> Node3D:
	if player == null:
		return null
	if player.current_vehicle != null:
		return player.current_vehicle
	var best: Node3D = null
	var best_distance := 4.0
	for group_name in ["npc", "vehicle", "door"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not node is Node3D or not node.visible or not node.has_method("can_interact") or not node.can_interact():
				continue
			var distance := player.global_position.distance_to(node.global_position)
			if distance < best_distance:
				best_distance = distance
				best = node
	return best

func get_interaction_label() -> String:
	if player != null and player.current_vehicle != null:
		return "Выйти из транспорта"
	if nearest_interactable != null and is_instance_valid(nearest_interactable):
		return nearest_interactable.get_interaction_name()
	return "Взаимодействие"

func interact() -> void:
	if hud != null and hud.paused:
		return
	var target := find_nearest_interactable()
	if target == null:
		if hud != null:
			hud.show_notice("Рядом нет объекта взаимодействия.")
		return
	if target.is_in_group("vehicle"):
		toggle_vehicle()
		return
	if target.is_in_group("door"):
		target.interact(player)
		if audio != null:
			audio.play_interaction()
		return
	if target.is_in_group("npc"):
		var started: bool = quest_manager.interact_with(target)
		if not started and str(target.get_meta("quest_id", "")).is_empty() and hud != null:
			hud.show_dialogue(target.get_interaction_name(), ["Житель Касарги: Приятной прогулки по нашему городу!"])
		if audio != null:
			audio.play_interaction()

func toggle_vehicle() -> void:
	if player == null:
		return
	if player.current_vehicle != null:
		var vehicle: Node3D = player.current_vehicle
		vehicle.exit_vehicle()
		audio.set_engine_active(false)
		return
	var target := find_nearest_interactable()
	if target != null and target.is_in_group("vehicle"):
		target.enter(player)
		audio.set_engine_active(true)
	elif hud != null:
		hud.show_notice("Подойди к автомобилю, чтобы сесть в него.")

func save_game() -> void:
	var position_value := player.global_position
	if player.current_vehicle != null:
		position_value = player.current_vehicle.global_position
	last_save_succeeded = GameState.save_game(position_value, quest_manager.current_index)

func load_game() -> void:
	var data := GameState.read_save()
	last_load_succeeded = not data.is_empty()
	if not last_load_succeeded:
		return
	if player.current_vehicle != null:
		player.current_vehicle.exit_vehicle()
	GameState.apply_save(data)
	apply_settings()
	quest_manager.apply_saved_state()
	var position_data: Variant = data.get("position", [])
	if position_data is Array and position_data.size() == 3:
		player.global_position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
	quest_manager.quest_changed.emit()

func density_ratio(value: String) -> float:
	return {"low": 0.18, "medium": 0.38, "high": 0.65, "full": 1.0}.get(value, 1.0)

func apply_density(group_name: String, ratio: float) -> void:
	var nodes := get_tree().get_nodes_in_group(group_name)
	var visible_count := int(ceil(nodes.size() * ratio))
	for i in range(nodes.size()):
		var node := nodes[i]
		var enabled := i < visible_count
		if group_name == "npc" and not str(node.get_meta("quest_id", "")).is_empty():
			enabled = true
		if group_name == "vehicle" and i < 2:
			enabled = true
		if node is Node3D:
			node.visible = enabled
		if node is Node:
			node.set_physics_process(enabled)

func apply_settings() -> void:
	var quality := str(GameState.settings.get("quality", "medium"))
	if world != null:
		world.set_quality(quality)
	if sun != null:
		sun.shadow_enabled = bool(GameState.settings.get("shadows", true)) and quality != "low"
		sun.directional_shadow_max_distance = {"low": 70.0, "medium": 220.0, "high": 360.0}.get(quality, 220.0)
	if scene_environment != null:
		scene_environment.ssao_enabled = bool(GameState.settings.get("ssao", true)) and quality != "low" and RenderingServer.get_current_rendering_method() == "forward_plus"
		scene_environment.fog_enabled = bool(GameState.settings.get("fog", true))
		scene_environment.fog_density = {"low": 0.0008, "medium": 0.0018, "high": 0.0030}.get(quality, 0.0018)
	if audio != null:
		audio.apply_volume()
	apply_density("npc", density_ratio(str(GameState.settings.get("npc_density", "full"))))
	apply_density("vehicle", density_ratio(str(GameState.settings.get("traffic_density", "full"))))
	if hud != null:
		hud.refresh_setting_controls()
		hud.minimap.visible = bool(GameState.settings.get("minimap_enabled", true))
		hud.apply_run_mode()
		hud.layout_controls()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(GameState.settings.get("vsync", true)) else DisplayServer.VSYNC_DISABLED)
