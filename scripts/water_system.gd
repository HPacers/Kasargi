extends Node3D

const WAVE_AMPLITUDE := 0.38
const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 shallow_color : source_color = vec4(0.10, 0.48, 0.58, 1.0);
uniform vec4 deep_color : source_color = vec4(0.025, 0.16, 0.25, 1.0);
uniform sampler2D ripple_normal : hint_default_white, filter_linear_mipmap;
varying float wave_height;
varying vec3 world_position;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float first_wave = sin(world.x * 0.16 + TIME * 1.4);
	float second_wave = sin(world.z * 0.23 - TIME * 1.15);
	float third_wave = sin((world.x + world.z) * 0.41 + TIME * 2.0);
	wave_height = (first_wave + second_wave + third_wave) / 3.0;
	VERTEX.y += wave_height * 0.38;
	world_position = world;
}
void fragment() {
	vec2 ripple_uv = world_position.xz * 0.075 + vec2(TIME * 0.018, -TIME * 0.014);
	vec3 ripple = texture(ripple_normal, ripple_uv).rgb * 2.0 - 1.0;
	NORMAL_MAP = ripple;
	NORMAL_MAP_DEPTH = 0.55;
	float bands = sin(world_position.x * 1.8 + world_position.z * 1.1 + TIME * 2.2) * 0.5 + 0.5;
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, 0.48 + wave_height * 0.22 + bands * 0.08);
	ROUGHNESS = 0.12 + bands * 0.05;
	METALLIC = 0.28;
	SPECULAR = 0.70;
	EMISSION = deep_color.rgb * 0.018;
}
"""

var polygons: Array = []
var bodies: Array[Dictionary] = []
var time := 0.0
var surface_offset := 0.22
var ripple_texture: NoiseTexture2D

func _ready() -> void:
	add_to_group("water_system")

func configure(water_polygons: Array) -> void:
	polygons = water_polygons
	for body in bodies:
		if is_instance_valid(body["mesh"]):
			body["mesh"].queue_free()
	bodies.clear()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.12
	noise.fractal_octaves = 3
	ripple_texture = NoiseTexture2D.new()
	ripple_texture.noise = noise
	ripple_texture.width = 128
	ripple_texture.height = 128
	ripple_texture.seamless = true
	ripple_texture.as_normal_map = true
	ripple_texture.bump_strength = 5.0
	for polygon in polygons:
		var mesh := _build_grid(polygon)
		if mesh == null:
			continue
		var body := MeshInstance3D.new()
		body.name = "DynamicWater"
		body.mesh = mesh
		var material := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = WATER_SHADER
		material.shader = shader
		material.set_shader_parameter("ripple_normal", ripple_texture)
		body.material_override = material
		body.position.y = surface_offset
		add_child(body)
		bodies.append({"polygon": polygon, "mesh": body})

func _process(delta: float) -> void:
	time += delta

func _point_in_polygon(point: Vector2, polygon: Array[Vector2]) -> bool:
	var inside := false
	for index in range(polygon.size()):
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		if (a.y > point.y) != (b.y > point.y):
			var crossing_x := (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x
			if point.x < crossing_x:
				inside = not inside
	return inside

func _build_grid(polygon: Array[Vector2]) -> ArrayMesh:
	if polygon.size() < 3:
		return null
	var minimum := polygon[0]
	var maximum := polygon[0]
	for point in polygon:
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	var width := maximum.x - minimum.x
	var depth := maximum.y - minimum.y
	var columns := clampi(int(ceil(width / 5.0)), 1, 160)
	var rows := clampi(int(ceil(depth / 5.0)), 1, 160)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var vertex_map: Dictionary = {}
	for z_index in range(rows):
		for x_index in range(columns):
			var x0 := minimum.x + width * float(x_index) / float(columns)
			var x1 := minimum.x + width * float(x_index + 1) / float(columns)
			var z0 := minimum.y + depth * float(z_index) / float(rows)
			var z1 := minimum.y + depth * float(z_index + 1) / float(rows)
			if not _point_in_polygon(Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5), polygon):
				continue
			var corners := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
			var cell_indices: Array[int] = []
			for corner_index in range(4):
				var grid_key := (z_index + (1 if corner_index >= 2 else 0)) * (columns + 1) + x_index + (1 if corner_index in [1, 2] else 0)
				if not vertex_map.has(grid_key):
					var point: Vector2 = corners[corner_index]
					vertex_map[grid_key] = vertices.size()
					vertices.append(Vector3(point.x, 0.0, point.y))
					normals.append(Vector3.UP)
					uv.append(point / 20.0)
				cell_indices.append(int(vertex_map[grid_key]))
			indices.append_array(PackedInt32Array([cell_indices[0], cell_indices[2], cell_indices[1], cell_indices[0], cell_indices[3], cell_indices[2]]))
	if vertices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func find_interior_point() -> Vector3:
	for body in bodies:
		var polygon: Array[Vector2] = body["polygon"]
		if polygon.is_empty():
			continue
		var center := Vector2.ZERO
		var minimum := polygon[0]
		var maximum := polygon[0]
		for point in polygon:
			center += point
			minimum.x = minf(minimum.x, point.x)
			minimum.y = minf(minimum.y, point.y)
			maximum.x = maxf(maximum.x, point.x)
			maximum.y = maxf(maximum.y, point.y)
		center /= float(polygon.size())
		if _point_in_polygon(center, polygon):
			return Vector3(center.x, 0.1, center.y)
		for x_step in range(1, 10):
			for z_step in range(1, 10):
				var candidate := Vector2(lerpf(minimum.x, maximum.x, float(x_step) / 10.0), lerpf(minimum.y, maximum.y, float(z_step) / 10.0))
				if _point_in_polygon(candidate, polygon):
					return Vector3(candidate.x, 0.1, candidate.y)
	return Vector3.ZERO

func surface_height(point: Vector3) -> float:
	var first_wave := sin(point.x * 0.16 + time * 1.4)
	var second_wave := sin(point.z * 0.23 - time * 1.15)
	var third_wave := sin((point.x + point.z) * 0.41 + time * 2.0)
	return surface_offset + (first_wave + second_wave + third_wave) / 3.0 * WAVE_AMPLITUDE

func is_in_water(point: Vector3) -> bool:
	var planar := Vector2(point.x, point.z)
	for body in bodies:
		var polygon: Array[Vector2] = body["polygon"]
		if _point_in_polygon(planar, polygon) and point.y <= surface_height(point) + 0.65:
			return true
	return false
