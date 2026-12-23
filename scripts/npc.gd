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
var pedestrian_network: RefCounted
var zone_id := ""
var simulation_timer := 0.0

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
	var female := model_path.contains("Female")
	var hair_file := "Hair_Long.gltf" if female else "Hair_SimpleParted.gltf"
	if display_name.length() % 2 == 0:
		hair_file = "Hair_Buns.gltf" if female else "Hair_Beard.gltf"
	model = models.instantiate_human(model_path, self, Vector3.ZERO, 1.0, PI, female, hair_file)
	if model != null:
		if str(get_meta("quest_id", "")).is_empty():
			_set_shadows(model, false)
		animation_player = models.find_animation_player(model)
		models.play_human_animation(model, "idle")
	add_to_group("npc")
	if pedestrian_network != null:
		position = pedestrian_network.nearest_safe_point(position, zone_id)

func _set_shadows(node: Node, enabled: bool) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_set_shadows(child, enabled)

func _set_animation_active(active: bool) -> void:
	if model == null:
		return
	for animation_player in model.get_meta("human_animation_players", []):
		animation_player.active = active

func _physics_process(delta: float) -> void:
	simulation_timer -= delta
	if simulation_timer > 0.0:
		return
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var distance_to_player := global_position.distance_to(player.global_position)
	if model != null:
		model.visible = distance_to_player < 100.0
	if distance_to_player > 40.0:
		simulation_timer = 0.35
		_set_animation_active(false)
		return
	simulation_timer = 0.0
	_set_animation_active(true)
	if distance_to_player < 3.2:
		var look_direction := player.global_position - global_position
		rotation.y = atan2(-look_direction.x, -look_direction.z)
		models.play_human_animation(model, "idle")
		return
	if stationary or patrol_points.is_empty():
		models.play_human_animation(model, "idle")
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
	var previous_position := global_position
	var proposed_position := global_position + Vector3(velocity.x * delta, 0.0, velocity.z * delta)
	if pedestrian_network != null and not pedestrian_network.is_segment_safe(global_position, proposed_position, zone_id):
		velocity = Vector3.ZERO
		patrol_index = (patrol_index + 1) % patrol_points.size()
		models.play_human_animation(model, "idle")
		return
	move_and_slide()
	if pedestrian_network != null and not pedestrian_network.is_point_safe(global_position, zone_id):
		global_position = previous_position
		velocity = Vector3.ZERO
		models.play_human_animation(model, "idle")
		return
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 8.0))
	models.play_human_animation(model, "walk")

func get_interaction_name() -> String:
	return display_name

func can_interact() -> bool:
	return true
