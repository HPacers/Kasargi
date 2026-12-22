extends Node3D

const PLAYER_SCENE = preload("res://scenes/player.tscn")
const NPC_SCENE = preload("res://scenes/npc.tscn")
const VEHICLE_SCENE = preload("res://scenes/vehicle.tscn")
const HUD_SCENE = preload("res://scenes/hud.tscn")
const WorldBuilder = preload("res://scripts/world_builder.gd")
const QuestManager = preload("res://scripts/quest_manager.gd")
const ThirdPersonCamera = preload("res://scripts/third_person_camera.gd")
const AudioManager = preload("res://scripts/audio_manager.gd")
const Door = preload("res://scripts/door.gd")
const QuestMarker = preload("res://scripts/quest_marker.gd")
const CARS := "res://assets/kenney/car-kit/Models/GLB format/"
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
	spawn_door("Войти в кафе «Ташкент»", world.landmarks.get("cafe_outside", Vector3(-85.5, 0.0, -49.5)), world.landmarks.get("cafe_inside", Vector3(0.0, 0.2, 190.0)) + Vector3(0.0, 0.2, 8.0))
	spawn_door("Выйти из кафе", world.landmarks.get("cafe_inside", Vector3(0.0, 0.0, 190.0)) + Vector3(0.0, 0.0, -8.0), world.landmarks.get("cafe_outside", Vector3(-85.5, 0.2, -49.5)))
	quest_manager = QuestManager.new()
	quest_manager.name = "QuestManager"
	add_child(quest_manager)
	quest_manager.setup(player, {"aina": aina, "seller": seller, "driver": driver})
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
	var park: Vector3 = world.landmarks.get("park", Vector3(-47.5, 0.0, -67.5))
	var market: Vector3 = world.landmarks.get("market", Vector3(-97.5, 0.0, -67.5))
	var station: Vector3 = world.landmarks.get("station", Vector3(-97.5, 0.0, -20.0))
	var business: Vector3 = world.landmarks.get("business", Vector3(7.5, 0.0, -67.5))
	aina = spawn_npc("Айна", "aina", CHARACTERS + "Superhero_Female_FullBody.gltf", park + Vector3(0.0, 0.0, 8.0), [], true)
	seller = spawn_npc("Продавец", "seller", CHARACTERS + "Superhero_Male_FullBody.gltf", world.landmarks.get("market_seller", market + Vector3(0, 0, 8)), [], true)
	driver = spawn_npc("Водитель", "driver", CHARACTERS + "Superhero_Male_FullBody.gltf", world.landmarks.get("station_driver", station + Vector3(8, 0, 0)), [], true)
	spawn_npc("Гульнара", "", CHARACTERS + "Superhero_Female_FullBody.gltf", park + Vector3(-15, 0, 15), [park + Vector3(-15, 0, 15), park + Vector3(15, 0, 15), park + Vector3(15, 0, -15), park + Vector3(-15, 0, -15)])
	spawn_npc("Тимур", "", CHARACTERS + "Superhero_Male_FullBody.gltf", business + Vector3(20, 0, 20), [business + Vector3(20, 0, 20), business + Vector3(20, 0, -20), business + Vector3(-10, 0, -20), business + Vector3(-10, 0, 20)])
	spawn_npc("Медина", "", CHARACTERS + "Superhero_Female_FullBody.gltf", Vector3(-55, 0, 62), [Vector3(-55, 0, 62), Vector3(-35, 0, 62), Vector3(-35, 0, 100), Vector3(-55, 0, 100)])
	spawn_npc("Сапар", "", CHARACTERS + "Superhero_Male_FullBody.gltf", Vector3(45, 0, 62), [Vector3(45, 0, 62), Vector3(65, 0, 62), Vector3(65, 0, 100), Vector3(45, 0, 100)])
	spawn_npc("Рассул", "", CHARACTERS + "Superhero_Male_FullBody.gltf", market + Vector3(-15, 0, 15), [market + Vector3(-15, 0, 15), market + Vector3(15, 0, 15), market + Vector3(15, 0, -15), market + Vector3(-15, 0, -15)])
	spawn_npc("Вера", "", CHARACTERS + "Superhero_Female_FullBody.gltf", station + Vector3(-15, 0, 12), [], true)

func spawn_npc(npc_name: String, quest_id: String, path: String, position_value: Vector3, points: Array[Vector3] = [], stationary: bool = false) -> Node3D:
	var npc := NPC_SCENE.instantiate() as CharacterBody3D
	npc.configure(npc_name, path, points, stationary)
	npc.position = position_value
	npc.set_meta("quest_id", quest_id)
	add_child(npc)
	return npc

func spawn_vehicles() -> void:
	spawn_vehicle("Седан", CARS + "sedan.glb", Vector3(-20.0, 0.0, -60.0), [], false)
	var taxi_route: Array[Vector3] = [Vector3(-75, 0, -90), Vector3(-75, 0, 145), Vector3(-120, 0, 145), Vector3(-120, 0, -90)]
	spawn_vehicle("Такси", CARS + "taxi.glb", Vector3(-75.0, 0.0, -60.0), taxi_route, true)
	var delivery_route: Array[Vector3] = [Vector3(35, 0, 145), Vector3(35, 0, -90), Vector3(-20, 0, -90), Vector3(-20, 0, 145)]
	spawn_vehicle("Доставка", CARS + "delivery.glb", Vector3(35.0, 0.0, 60.0), delivery_route, true)
	spawn_vehicle("Грузовик", CARS + "truck.glb", Vector3(-75.0, 0.0, -20.0), [], false)

func spawn_door(interaction_name: String, position_value: Vector3, arrival: Vector3) -> Node3D:
	var door := Door.new()
	door.configure(interaction_name, arrival)
	door.position = position_value
	add_child(door)
	return door

func spawn_vehicle(vehicle_name: String, path: String, position_value: Vector3, route: Array[Vector3], autopilot: bool) -> Node3D:
	var vehicle := VEHICLE_SCENE.instantiate() as CharacterBody3D
	vehicle.configure(vehicle_name, path, route, autopilot)
	vehicle.position = position_value
	add_child(vehicle)
	return vehicle

func setup_lighting() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	scene_environment = environment
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.18, 0.42, 0.72)
	sky_material.sky_horizon_color = Color(0.72, 0.82, 0.90)
	sky_material.ground_bottom_color = Color(0.18, 0.22, 0.16)
	sky_material.ground_horizon_color = Color(0.62, 0.70, 0.62)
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
	world_environment.environment = environment
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.91, 0.76)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)

func _process(delta: float) -> void:
	if player == null or camera_rig == null:
		return
	player.camera_yaw = camera_rig.yaw
	var quest_target: Node3D = quest_manager.get_target()
	quest_marker.visible = quest_target != null
	if quest_target != null:
		quest_marker.position = quest_target.global_position + Vector3(0.0, 3.2, 0.0)
	if player.current_vehicle != null and is_instance_valid(player.current_vehicle):
		camera_rig.target = player.current_vehicle
	else:
		camera_rig.target = player
	audio.set_engine_active(player.current_vehicle != null)
	interaction_timer -= delta
	if interaction_timer <= 0.0:
		interaction_timer = 0.15
		nearest_interactable = find_nearest_interactable()
	location_timer -= delta
	if location_timer <= 0.0:
		location_timer = 0.5
		for location_id in ["park", "market", "station"]:
			if world.landmarks.has(location_id) and player.global_position.distance_to(world.landmarks[location_id]) < 14.0:
				quest_manager.discover_location(location_id)
	day_time = fmod(day_time + delta * 0.0008, 1.0)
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
			if not node is Node3D or not node.has_method("can_interact") or not node.can_interact():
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
	quest_manager.current_index = clampi(GameState.quest_index, 0, quest_manager.quest_definitions.size())
	var position_data: Variant = data.get("position", [])
	if position_data is Array and position_data.size() == 3:
		player.global_position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
	quest_manager.quest_changed.emit()

func apply_settings() -> void:
	var quality := str(GameState.settings.get("quality", "medium"))
	if world != null:
		world.set_quality(quality)
	if sun != null:
		sun.shadow_enabled = quality != "low"
		sun.directional_shadow_max_distance = {"low": 45.0, "medium": 110.0, "high": 180.0}.get(quality, 110.0)
	if scene_environment != null:
		scene_environment.ssao_enabled = quality != "low" and RenderingServer.get_current_rendering_method() == "forward_plus"
		scene_environment.fog_density = {"low": 0.002, "medium": 0.006, "high": 0.010}.get(quality, 0.006)
	if audio != null:
		audio.apply_volume()
