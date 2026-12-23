extends CharacterBody3D

const ModelLibrary = preload("res://scripts/model_library.gd")
const MaterialLibrary = preload("res://scripts/material_library.gd")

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
var material_library := MaterialLibrary.new()
var model: Node3D
var wheels: Array[Node3D] = []
var base_collision_size := Vector3(1.7, 1.5, 4.8)
var collision_shape: CollisionShape3D
var box_shape: BoxShape3D
var collision_offset := 0.12
var body_mesh_instance: MeshInstance3D
var original_mesh: ArrayMesh
var original_materials: Array[Material] = []
var damage := 0.0
var deformation := 0.0
var impact_cooldown := 0.0
var lod_proxy: MeshInstance3D
var lod_timer := 0.0
var paint_color := Color(0.55, 0.62, 0.68)
var headlights: Array[SpotLight3D] = []
var lights_on := false

func configure(vehicle_name: String, path: String, driving_route: Array[Vector3] = [], ai_driver: bool = false) -> void:
	display_name = vehicle_name
	model_path = path
	route = driving_route
	autopilot = ai_driver
	paint_color = _paint_for_name(vehicle_name)

func _paint_for_name(vehicle_name: String) -> Color:
	var colors := [Color(0.62, 0.68, 0.72), Color(0.72, 0.24, 0.18), Color(0.18, 0.38, 0.68), Color(0.82, 0.68, 0.20), Color(0.20, 0.52, 0.32)]
	return colors[absi(vehicle_name.hash()) % colors.size()]

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var realistic_car := model_path.contains("Realistic Car Pack")
	base_collision_size = Vector3(2.0, 1.4, 5.0) if realistic_car else Vector3(1.7, 1.5, 4.8)
	collision_shape = CollisionShape3D.new()
	box_shape = BoxShape3D.new()
	box_shape.size = base_collision_size
	collision_shape.shape = box_shape
	collision_shape.position = Vector3(0.0, base_collision_size.y * 0.5 + collision_offset, 0.0)
	add_child(collision_shape)
	model = models.instantiate(model_path, self, Vector3.ZERO, 1.2 if realistic_car else 2.0, PI)
	if model != null:
		model.position.y = collision_offset
		material_library.apply_vehicle(model, paint_color)
		wheels = models.find_nodes_with_name(model, "wheel")
		body_mesh_instance = _find_body_mesh(model)
	lod_proxy = MeshInstance3D.new()
	lod_proxy.name = "LODProxy"
	var proxy_mesh := BoxMesh.new()
	proxy_mesh.size = base_collision_size
	lod_proxy.mesh = proxy_mesh
	lod_proxy.position = Vector3(0.0, base_collision_size.y * 0.5 + collision_offset, 0.0)
	lod_proxy.material_override = material_library.pbr(paint_color, 0.32, 0.55)
	lod_proxy.visible = false
	add_child(lod_proxy)
	for x in [-0.65, 0.65]:
		var light := SpotLight3D.new()
		light.position = Vector3(x, 0.9, -2.0)
		light.spot_range = 38.0
		light.spot_angle = 32.0
		light.light_energy = 0.0
		light.shadow_enabled = false
		add_child(light)
		headlights.append(light)
	add_to_group("vehicle")

func _find_body_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		var lower_name := node.name.to_lower()
		if not lower_name.contains("wheel") and not lower_name.contains("tire") and not lower_name.contains("glass") and not lower_name.contains("light"):
			return node
	for child in node.get_children():
		var result := _find_body_mesh(child)
		if result != null:
			return result
	return null

func _physics_process(delta: float) -> void:
	impact_cooldown = maxf(0.0, impact_cooldown - delta)
	var water_system: Node = get_tree().get_first_node_in_group("water_system")
	var in_water: bool = water_system != null and water_system.is_in_water(global_position)
	if driver != null and is_instance_valid(driver):
		var input: Vector2 = driver.get_drive_input()
		var throttle := -input.y
		var speed_cap := max_speed * (1.0 - damage * 0.35) * (0.35 if in_water else 1.0)
		if input.y > 0.01 and speed > 0.5:
			speed = move_toward(speed, 0.0, 18.0 * delta)
		else:
			speed = move_toward(speed, throttle * speed_cap, 10.0 * delta)
		if absf(throttle) < 0.01 and input.y <= 0.01:
			speed = move_toward(speed, 0.0, 5.0 * delta)
		steering = move_toward(steering, input.x, delta * 2.5)
		var turn_strength := clampf(absf(speed) / 4.0, 0.0, 1.0)
		rotation.y -= steering * delta * 1.5 * turn_strength * signf(speed)
		velocity = -global_transform.basis.z * speed
		if in_water:
			velocity.y = move_toward(velocity.y, 0.4, 5.0 * delta)
		else:
			velocity.y -= 9.8 * delta
		var impact_speed := absf(speed)
		move_and_slide()
		_handle_collisions(impact_speed)
		driver.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	elif autopilot and route.size() > 1:
		var destination := route[route_index]
		var direction := destination - global_position
		direction.y = 0.0
		if direction.length() < 2.0:
			route_index = (route_index + 1) % route.size()
		else:
			direction = direction.normalized()
			var cruise := cruise_speed * (0.35 if in_water else 1.0)
			speed = move_toward(speed, cruise, 4.0 * delta)
			rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 2.0))
			velocity = -global_transform.basis.z * speed
			if in_water:
				velocity.y = move_toward(velocity.y, 0.4, 5.0 * delta)
			else:
				velocity.y -= 9.8 * delta
			var impact_speed := absf(speed)
			move_and_slide()
			_handle_collisions(impact_speed)
	else:
		speed = move_toward(speed, 0.0, 8.0 * delta)
		velocity = -global_transform.basis.z * speed
		velocity.y -= 9.8 * delta
		move_and_slide()
	for wheel in wheels:
		if is_instance_valid(wheel):
			wheel.rotate_object_local(Vector3.RIGHT, speed * delta * 1.8)
	lod_timer -= delta
	if lod_timer <= 0.0:
		lod_timer = 0.25
		_update_lod()

func _update_lod() -> void:
	if model == null or lod_proxy == null:
		return
	var viewer: Node3D = driver
	if viewer == null:
		viewer = get_tree().get_first_node_in_group("player") as Node3D
	if viewer == null:
		return
	var distance := global_position.distance_to(viewer.global_position)
	model.visible = distance < 95.0 or deformation > 0.0
	lod_proxy.visible = distance >= 95.0 and distance < 230.0 and deformation <= 0.0

func _handle_collisions(impact_speed: float) -> void:
	if impact_cooldown > 0.0 or impact_speed < 3.0:
		return
	for index in range(get_slide_collision_count()):
		var collision := get_slide_collision(index)
		if collision.get_normal().y > 0.65:
			continue
		apply_impact(impact_speed, collision.get_normal())
		impact_cooldown = 0.35
		break

func apply_impact(impact_speed: float, normal: Vector3) -> void:
	if impact_speed < 1.0:
		return
	var amount := clampf((impact_speed - 1.0) / 18.0, 0.05, 0.65)
	damage = clampf(damage + amount, 0.0, 1.0)
	deformation = clampf(deformation + amount * 0.8, 0.0, 1.0)
	if box_shape != null:
		box_shape.size = base_collision_size * Vector3(1.0 + deformation * 0.08, 1.0 - deformation * 0.12, 1.0 - deformation * 0.18)
		collision_shape.position.y = box_shape.size.y * 0.5 + collision_offset
	_deform_body(normal)

func _deform_body(normal: Vector3) -> void:
	if body_mesh_instance == null or body_mesh_instance.mesh == null:
		if model != null:
			model.scale = Vector3(1.0 + deformation * 0.04, 1.0 - deformation * 0.06, 1.0 - deformation * 0.08)
		return
	if original_mesh == null:
		original_mesh = body_mesh_instance.mesh.duplicate() as ArrayMesh
		if original_mesh == null:
			body_mesh_instance.scale = Vector3(1.0 + deformation * 0.05, 1.0 - deformation * 0.08, 1.0 - deformation * 0.12)
			return
		original_materials.clear()
		for surface_index in range(original_mesh.get_surface_count()):
			original_materials.append(body_mesh_instance.get_active_material(surface_index))
	var deformed := ArrayMesh.new()
	var local_normal := (body_mesh_instance.global_transform.basis.inverse() * normal).normalized()
	for surface_index in range(original_mesh.get_surface_count()):
		var arrays := original_mesh.surface_get_arrays(surface_index).duplicate(true)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in range(vertices.size()):
			var vertex := vertices[index]
			var weight := clampf(vertex.dot(local_normal) * 0.22 + 0.5, 0.0, 1.0)
			vertex -= local_normal * deformation * weight * 0.30
			vertex.x = clampf(vertex.x, -base_collision_size.x * 0.85, base_collision_size.x * 0.85)
			vertex.y = clampf(vertex.y, -0.15, base_collision_size.y * 1.5)
			vertex.z = clampf(vertex.z, -base_collision_size.z * 0.85, base_collision_size.z * 0.85)
			vertices[index] = vertex
		arrays[Mesh.ARRAY_VERTEX] = vertices
		deformed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material_index := deformed.get_surface_count() - 1
		if surface_index < original_materials.size() and original_materials[surface_index] != null:
			deformed.surface_set_material(material_index, original_materials[surface_index])
	body_mesh_instance.mesh = deformed
	body_mesh_instance.visible = true
	model.visible = true

func toggle_lights() -> void:
	lights_on = not lights_on
	for light in headlights:
		light.light_energy = 1.25 if lights_on else 0.0

func get_speed_kmh() -> float:
	return absf(speed) * 3.6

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
