extends CharacterBody3D

const ModelLibrary = preload("res://scripts/model_library.gd")

var display_name := "Житель"
var model_path := "res://assets/quaternius/Universal Base Characters[Standard]/Base Characters/Godot - UE/Superhero_Male_FullBody.gltf"
var patrol_points: Array[Vector3] = []
var patrol_index := 0
var stationary := false
var move_speed := 1.25
var player: Node3D
var models := ModelLibrary.new()
var model: Node3D
var animation_player: AnimationPlayer

func configure(npc_name: String, path: String, points: Array[Vector3] = [], is_stationary: bool = false) -> void:
	display_name = npc_name
	model_path = path
	patrol_points = points
	stationary = is_stationary

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.9, 0.0)
	add_child(shape)
	model = models.instantiate(model_path, self, Vector3.ZERO, 1.0, PI)
	if model != null:
		animation_player = models.setup_human_animation(model)
		models.play_animation(animation_player, "idle")
	add_to_group("npc")

func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var distance_to_player := global_position.distance_to(player.global_position)
	if distance_to_player > 55.0:
		models.play_animation(animation_player, "idle")
		return
	if distance_to_player < 3.2:
		var look_direction := player.global_position - global_position
		rotation.y = atan2(-look_direction.x, -look_direction.z)
		models.play_animation(animation_player, "idle")
		return
	if stationary or patrol_points.is_empty():
		models.play_animation(animation_player, "idle")
		return
	var destination := patrol_points[patrol_index]
	var direction := destination - global_position
	direction.y = 0.0
	if direction.length() < 0.6:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		return
	direction = direction.normalized()
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	velocity.y = -0.2 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 8.0))
	models.play_animation(animation_player, "walk")

func get_interaction_name() -> String:
	return display_name

func can_interact() -> bool:
	return true
