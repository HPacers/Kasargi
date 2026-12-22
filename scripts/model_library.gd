extends RefCounted

const HUMAN_ANIMATION_LIBRARY := "res://assets/quaternius/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb"

var _cache: Dictionary = {}
var _human_animations: Dictionary = {}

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

func get_human_animations() -> Dictionary:
	if not _human_animations.is_empty():
		return _human_animations
	var packed := get_scene(HUMAN_ANIMATION_LIBRARY)
	if packed == null:
		return _human_animations
	var source := packed.instantiate()
	var source_player := find_animation_player(source)
	if source_player != null:
		for animation_name in source_player.get_animation_list():
			_human_animations[animation_name] = source_player.get_animation(animation_name).duplicate()
	source.free()
	return _human_animations

func setup_human_animation(model: Node3D) -> AnimationPlayer:
	var player := find_animation_player(model)
	if player == null:
		player = AnimationPlayer.new()
		player.name = "AnimationPlayer"
		model.add_child(player)
	var animations := get_human_animations()
	var library_name := "human"
	if not player.has_animation_library(library_name):
		var new_library := AnimationLibrary.new()
		player.add_animation_library(library_name, new_library)
	var library := player.get_animation_library(library_name)
	for animation_name in animations:
		if not player.has_animation(animation_name):
			library.add_animation(animation_name, animations[animation_name])
	return player

func play_animation(player: AnimationPlayer, animation_name: String) -> void:
	if player == null:
		return
	var aliases := {
		"idle": "Idle",
		"walk": "Walk",
		"sprint": "Sprint",
		"interact-left": "Interact",
		"interact-right": "Interact",
	}
	var candidates: Array[String] = [animation_name]
	if aliases.has(animation_name):
		candidates.append(str(aliases[animation_name]))
	var resolved := ""
	for candidate in candidates:
		if player.has_animation(candidate):
			resolved = candidate
			break
		for library_name in player.get_animation_library_list():
			var qualified := str(library_name) + "/" + candidate
			if player.has_animation(qualified):
				resolved = qualified
				break
		if not resolved.is_empty():
			break
	if resolved.is_empty():
		return
	if player.current_animation != resolved:
		player.play(resolved)
