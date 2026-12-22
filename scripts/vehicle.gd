extends CharacterBody3D

const ModelLibrary = preload("res://scripts/model_library.gd")

var display_name := "Автомобиль"
var model_path := "res://assets/kenney/car-kit/Models/GLB format/sedan.glb"
var driver: Node3D = null
var route: Array[Vector3] = []
var route_index := 0
var autopilot := false
var max_speed := 18.0
var cruise_speed := 6.0
var speed := 0.0
var steering := 0.0
var models := ModelLibrary.new()
var model: Node3D
var wheels: Array[Node3D] = []

func configure(vehicle_name: String, path: String, driving_route: Array[Vector3] = [], ai_driver: bool = false) -> void:
	display_name = vehicle_name
	model_path = path
	route = driving_route
	autopilot = ai_driver

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var realistic_car := model_path.contains("Realistic Car Pack")
	box.size = Vector3(2.0, 1.4, 5.0) if realistic_car else Vector3(1.7, 1.5, 4.8)
	shape.shape = box
	shape.position = Vector3(0.0, 0.85, 0.0)
	add_child(shape)
	model = models.instantiate(model_path, self, Vector3.ZERO, 1.2 if realistic_car else 2.0, PI)
	if model != null:
		wheels = models.find_nodes_with_name(model, "wheel")
	add_to_group("vehicle")

func _physics_process(delta: float) -> void:
	if driver != null and is_instance_valid(driver):
		var input: Vector2 = driver.get_drive_input()
		var throttle: float = -input.y
		speed = move_toward(speed, throttle * max_speed, 10.0 * delta)
		if absf(throttle) < 0.01:
			speed = move_toward(speed, 0.0, 5.0 * delta)
		steering = move_toward(steering, input.x, delta * 2.5)
		var turn_strength := clampf(absf(speed) / 4.0, 0.0, 1.0)
		rotation.y -= steering * delta * 1.5 * turn_strength * signf(speed)
		velocity = -global_transform.basis.z * speed
		velocity.y -= 9.8 * delta
		move_and_slide()
		driver.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	elif autopilot and route.size() > 1:
		var destination := route[route_index]
		var direction := destination - global_position
		direction.y = 0.0
		if direction.length() < 2.0:
			route_index = (route_index + 1) % route.size()
		else:
			direction = direction.normalized()
			speed = move_toward(speed, cruise_speed, 4.0 * delta)
			rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 2.0))
			velocity = -global_transform.basis.z * speed
			velocity.y -= 9.8 * delta
			move_and_slide()
	else:
		speed = move_toward(speed, 0.0, 8.0 * delta)
		velocity = -global_transform.basis.z * speed
		velocity.y -= 9.8 * delta
		move_and_slide()
	for wheel in wheels:
		if is_instance_valid(wheel):
			wheel.rotate_object_local(Vector3.RIGHT, speed * delta * 1.8)

func get_interaction_name() -> String:
	if driver != null:
		return "Выйти из " + display_name
	return "Сесть в " + display_name

func can_interact() -> bool:
	return driver == null or driver == get_tree().get_first_node_in_group("player")

func enter(player: Node3D) -> void:
	if driver != null:
		return
	driver = player
	speed = 0.0
	player.enter_vehicle(self)

func exit_vehicle() -> void:
	if driver == null:
		return
	var player := driver
	driver = null
	speed = 0.0
	player.leave_vehicle(self)
