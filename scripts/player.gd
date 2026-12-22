extends CharacterBody3D

const ModelLibrary = preload("res://scripts/model_library.gd")
const MODEL_PATH := "res://assets/quaternius/Universal Base Characters[Standard]/Base Characters/Godot - UE/Superhero_Female_FullBody.gltf"

var models := ModelLibrary.new()
var model: Node3D
var animation_player: AnimationPlayer
var touch_input := Vector2.ZERO
var touch_sprint := false
var touch_throttle := 0.0
var touch_brake := 0.0
var in_water := false
var camera_yaw := 0.0
var current_vehicle: Node3D = null
var input_enabled := true
var walk_speed := 4.2
var run_speed := 7.4
var _step_timer := 0.0

func _ready() -> void:
	name = "Player"
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.9, 0.0)
	add_child(shape)
	model = models.instantiate_human(MODEL_PATH, self, Vector3.ZERO, 1.0, PI, true, "Hair_Long.gltf")
	if model != null:
		animation_player = models.find_animation_player(model)
		models.play_human_animation(model, "idle")
	add_to_group("player")

func get_move_input() -> Vector2:
	if not input_enabled or current_vehicle != null:
		return Vector2.ZERO
	var keyboard := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		keyboard.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		keyboard.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		keyboard.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		keyboard.y += 1.0
	return (keyboard + touch_input).limit_length(1.0)

func is_running() -> bool:
	return touch_sprint or Input.is_key_pressed(KEY_SHIFT)

func get_move_direction(input: Vector2) -> Vector3:
	var direction := Vector3(input.x, 0.0, input.y)
	if direction.length_squared() <= 0.01:
		return Vector3.ZERO
	return direction.normalized().rotated(Vector3.UP, camera_yaw)

func _physics_process(delta: float) -> void:
	if current_vehicle != null:
		return
	var water_system: Node = get_tree().get_first_node_in_group("water_system")
	in_water = water_system != null and water_system.is_in_water(global_position)
	var input := get_move_input()
	var direction := get_move_direction(input)
	var speed := run_speed if is_running() and input.length_squared() > 0.01 else walk_speed
	if in_water:
		speed *= 0.55
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if in_water:
		velocity.y = move_toward(velocity.y, 0.6, 6.0 * delta)
		if global_position.y < water_system.surface_height(global_position):
			velocity.y += 14.0 * delta
	elif not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = -0.2
	move_and_slide()
	if direction.length_squared() > 0.01:
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 12.0))
		models.play_human_animation(model, "sprint" if speed > walk_speed else "walk")
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.42 if speed > walk_speed else 0.58
			if has_node("/root/Main/AudioManager"):
				get_node("/root/Main/AudioManager").play_footstep()
	else:
		models.play_human_animation(model, "idle")

func enter_vehicle(vehicle: Node3D) -> void:
	current_vehicle = vehicle
	input_enabled = false
	touch_throttle = 0.0
	touch_brake = 0.0
	velocity = Vector3.ZERO
	if model != null:
		model.visible = false
	set_physics_process(false)
	collision_layer = 0

func leave_vehicle(vehicle: Node3D) -> void:
	current_vehicle = null
	input_enabled = true
	touch_throttle = 0.0
	touch_brake = 0.0
	global_position = vehicle.global_position + vehicle.global_transform.basis.x * 2.2 + Vector3(0.0, 0.2, 0.0)
	if model != null:
		model.visible = true
	set_physics_process(true)
	collision_layer = 2
	models.play_human_animation(model, "idle")

func get_drive_input() -> Vector2:
	if current_vehicle == null:
		return Vector2.ZERO
	var keyboard := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		keyboard.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		keyboard.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		keyboard.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		keyboard.y += 1.0
	var touch := touch_input + Vector2(0.0, -touch_throttle + touch_brake)
	if Input.is_key_pressed(KEY_SPACE):
		touch.y += 1.0
	return (keyboard + touch).limit_length(1.0)
