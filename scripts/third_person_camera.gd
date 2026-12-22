extends Node3D

var target: Node3D
var yaw: float = 0.0
var pitch: float = 0.32
var distance: float = 7.5
var camera: Camera3D
var enabled: bool = true

func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 65.0
	camera.near = 0.08
	camera.far = 650.0
	add_child(camera)
	camera.current = true

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or target == null:
		return
	if event is InputEventMouseMotion:
		rotate_view(event.relative * 0.003)
	elif event is InputEventScreenDrag:
		rotate_view(event.relative * 0.006)

func rotate_view(delta: Vector2) -> void:
	var sensitivity := float(GameState.settings.get("camera_sensitivity", 1.0))
	var horizontal := delta.x * (-1.0 if bool(GameState.settings.get("invert_camera_x", false)) else 1.0)
	var vertical := delta.y * (-1.0 if bool(GameState.settings.get("invert_camera_y", false)) else 1.0)
	yaw -= horizontal * sensitivity
	pitch = clampf(pitch + vertical * sensitivity, -0.12, 0.85)

func _process(_delta: float) -> void:
	distance = clampf(float(GameState.settings.get("camera_distance", 7.5)), 4.0, 12.0)
	if camera == null:
		return
	if target == null or not is_instance_valid(target):
		return
	var focus := target.global_position + Vector3(0.0, 1.35, 0.0)
	var horizontal := cos(pitch) * distance
	var desired := focus + Vector3(sin(yaw) * horizontal, sin(pitch) * distance + 0.5, cos(yaw) * horizontal)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(focus, desired, 1)
	query.exclude = [target.get_rid()] if target is CollisionObject3D else []
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		desired = hit["position"] - (desired - focus).normalized() * 0.25
	camera.global_position = desired
	camera.look_at(focus, Vector3.UP)
