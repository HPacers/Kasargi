extends RefCounted

const MaterialLibrary = preload("res://scripts/material_library.gd")

var entries: Array[Dictionary] = []
var material_library := MaterialLibrary.new()

func register_building(building: Node3D) -> void:
	if building.model == null:
		return
	var proxy := Node3D.new()
	proxy.name = "LODProxy"
	var wall_height: float = building.collision_size.y
	var roof_height: float = 0.0
	if building.variant in ["house_a", "house_b", "house_c", "cottage", "villa"]:
		wall_height *= 0.72
		roof_height = building.collision_size.y - wall_height
	var base := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(building.collision_size.x, wall_height, building.collision_size.z)
	base.mesh = box
	base.position = Vector3(0.0, wall_height * 0.5, 0.0)
	base.material_override = material_library.building_material("Structure", building.variant)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proxy.add_child(base)
	if roof_height > 0.0:
		var roof := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(building.collision_size.x, roof_height, building.collision_size.z)
		roof.mesh = prism
		roof.position = Vector3(0.0, wall_height + roof_height * 0.5, 0.0)
		roof.material_override = material_library.building_material("Roof", building.variant)
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		proxy.add_child(roof)
	proxy.visible = false
	building.add_child(proxy)
	building.set_meta("lod_proxy", proxy)
	entries.append({
		"root": building,
		"detail": building.model,
		"proxy": proxy,
		"near": 115.0,
		"far": 260.0,
	})

func register_tree(container: Node3D, detail: Node3D, proxy: Node3D) -> void:
	entries.append({"root": container, "detail": detail, "proxy": proxy, "near": 70.0, "far": 300.0})

func update(player_position: Vector3, quality: String) -> void:
	var factor: float = {"low": 0.55, "medium": 1.0, "high": 1.35}.get(quality, 1.0)
	for entry in entries:
		var root: Node3D = entry["root"]
		if not is_instance_valid(root) or not root.is_inside_tree():
			continue
		var distance: float = root.global_position.distance_to(player_position)
		var detailed: bool = distance < float(entry["near"]) * factor
		var detail: Node3D = entry["detail"]
		var proxy: Node3D = entry["proxy"]
		if is_instance_valid(detail):
			detail.visible = detailed
		if is_instance_valid(proxy):
			proxy.visible = not detailed
