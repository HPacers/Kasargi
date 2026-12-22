extends RefCounted

var _cache: Dictionary = {}

func get_scene(path: String) -> PackedScene:
	if _cache.has(path):
		return _cache[path]
	var packed := load(path) as PackedScene
	if packed != null:
		_cache[path] = packed
	return packed

func instantiate(path: String, parent: Node, position: Vector3 = Vector3.ZERO, scale_value: float = 1.0, yaw: float = 0.0) -> Node3D:
	var packed := get_scene(path)
	if packed == null:
		push_warning("Missing model: " + path)
		return null
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return null
	instance.position = position
	instance.scale = Vector3.ONE * scale_value
	instance.rotation.y = yaw
	parent.add_child(instance)
	return instance

func find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var result := find_animation_player(child)
		if result != null:
			return result
	return null

func find_nodes_with_name(node: Node, fragment: String) -> Array[Node3D]:
	var result: Array[Node3D] = []
	collect_nodes_with_name(node, fragment, result)
	return result

func collect_nodes_with_name(node: Node, fragment: String, result: Array[Node3D]) -> void:
	if node is Node3D and fragment in node.name:
		result.append(node)
	for child in node.get_children():
		collect_nodes_with_name(child, fragment, result)

func play_animation(player: AnimationPlayer, animation_name: String) -> void:
	if player == null or not player.has_animation(animation_name):
		return
	if player.current_animation != animation_name:
		player.play(animation_name)
