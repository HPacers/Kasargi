extends RefCounted

var _normal_texture: NoiseTexture2D

func normal_texture() -> NoiseTexture2D:
	if _normal_texture != null:
		return _normal_texture
	var noise := FastNoiseLite.new()
	noise.frequency = 0.075
	noise.fractal_octaves = 3
	_normal_texture = NoiseTexture2D.new()
	_normal_texture.noise = noise
	_normal_texture.width = 128
	_normal_texture.height = 128
	_normal_texture.seamless = true
	_normal_texture.as_normal_map = true
	_normal_texture.bump_strength = 7.0
	return _normal_texture

func pbr(color: Color, roughness: float = 0.8, metallic: float = 0.0, normal_strength: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if normal_strength > 0.0:
		material.normal_enabled = true
		material.normal_texture = normal_texture()
		material.normal_scale = normal_strength
	return material

func surface_material(kind: String) -> StandardMaterial3D:
	match kind:
		"asphalt":
			return pbr(Color(0.12, 0.14, 0.16), 0.88, 0.04, 0.32)
		"sidewalk":
			return pbr(Color(0.42, 0.43, 0.40), 0.86, 0.0, 0.24)
		"water":
			return pbr(Color(0.035, 0.24, 0.34), 0.16, 0.28)
		"ground":
			return pbr(Color(0.20, 0.28, 0.18), 0.96, 0.0, 0.18)
	return pbr(Color(0.5, 0.5, 0.5), 0.8)

func building_material(part_name: String, variant: String) -> StandardMaterial3D:
	var part := part_name.to_lower()
	if part.contains("glass"):
		var glass := pbr(Color(0.24, 0.52, 0.68, 0.30), 0.12, 0.32)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		return glass
	if part.contains("roof"):
		return pbr(Color(0.16, 0.19, 0.22), 0.82, 0.08, 0.28)
	if part.contains("interior"):
		return pbr(Color(0.64, 0.53, 0.40), 0.88, 0.0, 0.12)
	if part.contains("detail"):
		return pbr(Color(0.30, 0.25, 0.20), 0.62, 0.18, 0.16)
	var wall_color := Color(0.68, 0.62, 0.52)
	if variant == "panel_a" or variant == "panel_c":
		wall_color = Color(0.62, 0.66, 0.68)
	elif variant == "panel_b":
		wall_color = Color(0.72, 0.62, 0.52)
	elif variant == "house_c":
		wall_color = Color(0.72, 0.40, 0.28)
	elif variant == "house_d":
		wall_color = Color(0.52, 0.62, 0.70)
	elif variant == "villa" or variant == "cottage":
		wall_color = Color(0.82, 0.72, 0.56)
	elif variant == "shop":
		wall_color = Color(0.56, 0.68, 0.62)
	return pbr(wall_color, 0.76 if variant.begins_with("panel") else 0.86, 0.04, 0.30)

func apply_building(node: Node, variant: String) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = building_material(node.name, variant)
	for child in node.get_children():
		apply_building(child, variant)

func _derived_material(source: Material, color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	if source is StandardMaterial3D:
		var standard := source as StandardMaterial3D
		material.albedo_color = standard.albedo_color
		material.albedo_texture = standard.albedo_texture
	else:
		material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func apply_vehicle(node: Node, paint: Color) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var source: Material = mesh_instance.get_active_material(0)
		var lower_name := node.name.to_lower()
		if lower_name.contains("wheel") or lower_name.contains("tire"):
			mesh_instance.material_override = _derived_material(source, Color(0.035, 0.04, 0.045), 0.88, 0.0)
		elif lower_name.contains("glass") or lower_name.contains("window"):
			var glass := _derived_material(source, Color(0.20, 0.42, 0.55, 0.42), 0.12, 0.35)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mesh_instance.material_override = glass
		elif lower_name.contains("light"):
			var light := _derived_material(source, Color(1.0, 0.82, 0.45), 0.25, 0.1)
			light.emission_enabled = true
			light.emission = Color(1.0, 0.72, 0.32)
			light.emission_energy_multiplier = 0.7
			mesh_instance.material_override = light
		else:
			mesh_instance.material_override = _derived_material(source, paint, 0.28, 0.58)
	for child in node.get_children():
		apply_vehicle(child, paint)

func apply_tree(node: Node, variant: String = "broadleaf") -> void:
	if node is MeshInstance3D:
		var lower_name := node.name.to_lower()
		var source: Material = (node as MeshInstance3D).get_active_material(0)
		if lower_name.contains("trunk") or lower_name.contains("wood"):
			var bark := Color(0.78, 0.80, 0.72) if variant == "birch" else Color(0.25, 0.16, 0.09)
			(node as MeshInstance3D).material_override = _derived_material(source, bark, 0.92, 0.0)
		else:
			var leaf := Color(0.16, 0.40, 0.14)
			if variant == "pine":
				leaf = Color(0.08, 0.27, 0.16)
			elif variant == "birch":
				leaf = Color(0.30, 0.48, 0.18)
			(node as MeshInstance3D).material_override = _derived_material(source, leaf, 0.90, 0.0)
	for child in node.get_children():
		apply_tree(child, variant)
