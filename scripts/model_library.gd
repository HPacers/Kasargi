extends RefCounted

const HUMAN_ANIMATION_LIBRARY := "res://assets/quaternius/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb"
const FEMALE_OUTFIT := "res://assets/quaternius/Modular Character Outfits[Standard]/Outfits/Female_Peasant.gltf"
const MALE_OUTFIT := "res://assets/quaternius/Modular Character Outfits[Standard]/Outfits/Male_Peasant.gltf"
const HAIR_ROOT := "res://assets/quaternius/Universal Base Characters[Standard]/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/"
const BODY_MASK_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D base_color : source_color, filter_linear_mipmap;
uniform bool has_texture = false;
varying float local_height;
void vertex() {
	local_height = VERTEX.y;
}
void fragment() {
	if (local_height < 1.42) {
		discard;
	}
	if (has_texture) {
		ALBEDO = texture(base_color, UV).rgb;
	} else {
		ALBEDO = vec3(0.80, 0.60, 0.45);
	}
	ROUGHNESS = 0.8;
	METALLIC = 0.0;
}
"""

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

func instantiate_scaled(path: String, parent: Node, position: Vector3 = Vector3.ZERO, scale_value: Vector3 = Vector3.ONE, yaw: float = 0.0) -> Node3D:
	var packed := get_scene(path)
	if packed == null:
		push_warning("Missing model: " + path)
		return null
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return null
	instance.position = position
	instance.scale = scale_value
	instance.rotation.y = yaw
	parent.add_child(instance)
	return instance

func apply_body_mask(node: Node) -> void:
	if node is MeshInstance3D and "superhero" in node.name.to_lower():
		var mesh_instance := node as MeshInstance3D
		var source_material := mesh_instance.get_active_material(0)
		var base_texture: Texture2D = null
		if source_material is StandardMaterial3D:
			base_texture = source_material.albedo_texture
		var shader := Shader.new()
		shader.code = BODY_MASK_SHADER
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("base_color", base_texture)
		material.set_shader_parameter("has_texture", base_texture != null)
		mesh_instance.material_override = material
	for child in node.get_children():
		apply_body_mask(child)

func add_human_part(visual: Node3D, path: String, part_name: String) -> Node3D:
	var packed := get_scene(path)
	if packed == null:
		push_warning("Missing human part: " + path)
		return null
	var part := packed.instantiate() as Node3D
	if part == null:
		return null
	part.name = part_name
	part.position = Vector3.ZERO
	part.rotation = Vector3.ZERO
	part.scale = Vector3.ONE
	visual.add_child(part)
	if part_name == "Base":
		apply_body_mask(part)
	return part

func instantiate_human(base_path: String, parent: Node, position: Vector3 = Vector3.ZERO, scale_value: float = 1.0, yaw: float = 0.0, female: bool = true, hair_file: String = "") -> Node3D:
	var visual := Node3D.new()
	visual.name = "HumanVisual"
	visual.position = position
	visual.scale = Vector3.ONE * scale_value
	visual.rotation.y = yaw
	parent.add_child(visual)
	add_human_part(visual, base_path, "Base")
	add_human_part(visual, FEMALE_OUTFIT if female else MALE_OUTFIT, "Outfit")
	var selected_hair := hair_file
	if selected_hair.is_empty():
		selected_hair = "Hair_Long.gltf" if female else "Hair_SimpleParted.gltf"
	add_human_part(visual, HAIR_ROOT + selected_hair, "Hair")
	setup_human_character(visual)
	return visual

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
	if node is Node3D and fragment.to_lower() in node.name.to_lower():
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

func setup_animation_player(player: AnimationPlayer) -> void:
	var library_name := "human"
	if not player.has_animation_library(library_name):
		player.add_animation_library(library_name, AnimationLibrary.new())
	var library := player.get_animation_library(library_name)
	for animation_name in get_human_animations():
		if not player.has_animation(animation_name):
			library.add_animation(animation_name, get_human_animations()[animation_name])

func setup_human_animation(model: Node3D) -> AnimationPlayer:
	var player := find_animation_player(model)
	if player == null:
		player = AnimationPlayer.new()
		player.name = "AnimationPlayer"
		model.add_child(player)
	setup_animation_player(player)
	return player

func setup_human_character(visual: Node3D) -> void:
	var players: Array[AnimationPlayer] = []
	for part in visual.get_children():
		if not part is Node3D:
			continue
		var player := find_animation_player(part)
		if player == null:
			player = AnimationPlayer.new()
			player.name = "AnimationPlayer"
			part.add_child(player)
		setup_animation_player(player)
		players.append(player)
	visual.set_meta("human_animation_players", players)
	if not players.is_empty():
		visual.set_meta("primary_animation_player", players[0])

func resolve_animation_name(player: AnimationPlayer, animation_name: String) -> String:
	if player == null:
		return ""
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
	for candidate in candidates:
		if player.has_animation(candidate):
			return candidate
		for library_name in player.get_animation_library_list():
			var qualified := str(library_name) + "/" + candidate
			if player.has_animation(qualified):
				return qualified
	return ""

func play_animation(player: AnimationPlayer, animation_name: String) -> void:
	var resolved := resolve_animation_name(player, animation_name)
	if resolved.is_empty():
		return
	if player.current_animation != resolved:
		player.play(resolved)

func play_human_animation(visual: Node3D, animation_name: String) -> void:
	if visual == null:
		return
	var players: Array = visual.get_meta("human_animation_players", [])
	if players.is_empty():
		play_animation(find_animation_player(visual), animation_name)
		return
	var resolved := resolve_animation_name(players[0], animation_name)
	if resolved.is_empty():
		return
	for player in players:
		if player.has_animation(resolved) and player.current_animation != resolved:
			player.play(resolved)
