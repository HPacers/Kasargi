extends Node3D

const CHUNK_SIZE := 300.0
const MaterialLibrary = preload("res://scripts/material_library.gd")

var chunks: Array[Dictionary] = []
var pool_count := 0
var visible_chunk_count := 0
var material_library := MaterialLibrary.new()
var _templates: Dictionary = {}

func configure(tree_records: Array, asset_root: String, height_provider: Callable) -> void:
	for child in get_children():
		child.queue_free()
	chunks.clear()
	pool_count = 0
	var groups: Dictionary = {}
	for record in tree_records:
		var point: Vector2 = record["position"]
		var chunk_x := floori(point.x / CHUNK_SIZE)
		var chunk_z := floori(point.y / CHUNK_SIZE)
		var key := "%d_%d" % [chunk_x, chunk_z]
		if not groups.has(key):
			groups[key] = {
				"center": Vector3((float(chunk_x) + 0.5) * CHUNK_SIZE, 0.0, (float(chunk_z) + 0.5) * CHUNK_SIZE),
				"trees": [],
			}
		var variant := str(record.get("variant", "broadleaf"))
		if variant not in ["broadleaf", "pine", "birch"]:
			variant = "broadleaf"
		groups[key]["trees"].append({
			"position": Vector3(point.x, float(height_provider.call(point)), point.y),
			"scale": float(record.get("scale", 1.0)),
			"yaw": float(record.get("yaw", 0.0)),
			"variant": variant,
		})
	for key in groups:
		var group: Dictionary = groups[key]
		var center: Vector3 = group["center"]
		var root := Node3D.new()
		root.name = "ForestChunk"
		root.position = center
		add_child(root)
		var detail_root := Node3D.new()
		detail_root.name = "Detail"
		root.add_child(detail_root)
		var lod_root := Node3D.new()
		lod_root.name = "LOD"
		root.add_child(lod_root)
		var variants: Dictionary = {}
		for tree in group["trees"]:
			var variant: String = tree["variant"]
			if not variants.has(variant):
				variants[variant] = []
			variants[variant].append(tree)
		for variant in variants:
			_build_variant(detail_root, asset_root, variant, false, variants[variant], center)
			_build_variant(lod_root, asset_root, variant, true, variants[variant], center)
		chunks.append({"root": root, "detail": detail_root, "lod": lod_root, "center": center})
		detail_root.visible = false
		lod_root.visible = false

func _collect_parts(node: Node, parent_transform: Transform3D, result: Array) -> void:
	var current := parent_transform
	if node is Node3D:
		current *= (node as Node3D).transform
	if node is MeshInstance3D:
		result.append({"mesh": (node as MeshInstance3D).mesh, "name": node.name, "transform": current})
	for child in node.get_children():
		_collect_parts(child, current, result)

func _get_template(asset_root: String, variant: String, lod: bool) -> Array:
	var key := variant + ("_lod" if lod else "_detail")
	if _templates.has(key):
		return _templates[key]
	var packed := load(asset_root + key + ".glb") as PackedScene
	if packed == null:
		return []
	var instance := packed.instantiate()
	var parts: Array = []
	_collect_parts(instance, Transform3D.IDENTITY, parts)
	var template: Array = []
	for part in parts:
		var source := part["mesh"] as ArrayMesh
		if source == null:
			continue
		for surface_index in range(source.get_surface_count()):
			var arrays := source.surface_get_arrays(surface_index).duplicate(true)
			if arrays.is_empty():
				continue
			var surface_mesh := ArrayMesh.new()
			surface_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			template.append({
				"mesh": surface_mesh,
				"material": _tree_material(str(part["name"]), variant),
				"transform": part["transform"],
			})
	instance.free()
	_templates[key] = template
	return template

func _tree_material(part_name: String, variant: String) -> StandardMaterial3D:
	var lower_name := part_name.to_lower()
	if lower_name.contains("trunk") or lower_name.contains("wood"):
		var bark := Color(0.78, 0.80, 0.72) if variant == "birch" else Color(0.25, 0.16, 0.09)
		return material_library.pbr(bark, 0.92)
	var leaf := Color(0.16, 0.40, 0.14)
	if variant == "pine":
		leaf = Color(0.08, 0.27, 0.16)
	elif variant == "birch":
		leaf = Color(0.30, 0.48, 0.18)
	return material_library.pbr(leaf, 0.90)

func _build_variant(parent: Node3D, asset_root: String, variant: String, lod: bool, trees: Array, center: Vector3) -> void:
	var template := _get_template(asset_root, variant, lod)
	for part in template:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = part["mesh"]
		multimesh.instance_count = trees.size()
		for index in range(trees.size()):
			var tree: Dictionary = trees[index]
			var basis := Basis.from_euler(Vector3(0.0, float(tree["yaw"]), 0.0)).scaled(Vector3.ONE * float(tree["scale"]))
			var local_position: Vector3 = tree["position"] - center
			multimesh.set_instance_transform(index, Transform3D(basis, local_position) * part["transform"])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = part["material"]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.custom_aabb = AABB(Vector3(-CHUNK_SIZE * 0.5, -8.0, -CHUNK_SIZE * 0.5), Vector3(CHUNK_SIZE, 32.0, CHUNK_SIZE))
		parent.add_child(instance)
		pool_count += 1

func update(player_position: Vector3, quality: String, view_range: float) -> void:
	var factor: float = {"low": 0.55, "medium": 1.0, "high": 1.35}.get(quality, 1.0)
	var near_distance := 90.0 * factor
	visible_chunk_count = 0
	for chunk in chunks:
		var center: Vector3 = chunk["center"]
		var delta := Vector2(player_position.x - center.x, player_position.z - center.z)
		var nearest := Vector2(maxf(absf(delta.x) - CHUNK_SIZE * 0.5, 0.0), maxf(absf(delta.y) - CHUNK_SIZE * 0.5, 0.0))
		var distance := nearest.length()
		var detailed := distance < near_distance
		var visible := distance < view_range
		chunk["detail"].visible = detailed
		chunk["lod"].visible = visible and not detailed
		if visible:
			visible_chunk_count += 1

func get_debug_counts() -> Dictionary:
	return {"chunks": chunks.size(), "pools": pool_count, "visible_chunks": visible_chunk_count}
