extends Node3D

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 shallow_color : source_color = vec4(0.10, 0.48, 0.58, 1.0);
uniform vec4 deep_color : source_color = vec4(0.025, 0.16, 0.25, 1.0);
varying float wave_height;
void vertex() {
	float first_wave = sin(VERTEX.x * 0.075 + TIME * 1.3);
	float second_wave = cos(VERTEX.z * 0.095 + TIME * 1.1);
	wave_height = (first_wave + second_wave) * 0.5;
	VERTEX.y += wave_height * 0.12;
}
void fragment() {
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, 0.5 + wave_height * 0.25);
	ROUGHNESS = 0.14;
	METALLIC = 0.32;
	SPECULAR = 0.65;
	EMISSION = deep_color.rgb * 0.025;
}
"""

var polygons: Array = []
var bodies: Array[Dictionary] = []
var time := 0.0
var surface_offset := 0.22

func _ready() -> void:
	add_to_group("water_system")

func configure(water_polygons: Array) -> void:
	polygons = water_polygons
	for polygon in polygons:
		var body := MeshInstance3D.new()
		body.name = "DynamicWater"
		body.mesh = _build_grid(polygon)
		var material := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = WATER_SHADER
		material.shader = shader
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
	var columns := clampi(int(ceil(width / 18.0)), 1, 32)
	var rows := clampi(int(ceil(depth / 18.0)), 1, 32)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for z_index in range(rows):
		for x_index in range(columns):
			var x0 := minimum.x + width * float(x_index) / float(columns)
			var x1 := minimum.x + width * float(x_index + 1) / float(columns)
			var z0 := minimum.y + depth * float(z_index) / float(rows)
			var z1 := minimum.y + depth * float(z_index + 1) / float(rows)
			if not _point_in_polygon(Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5), polygon):
				continue
			var base := vertices.size()
			vertices.append(Vector3(x0, 0.0, z0))
			vertices.append(Vector3(x1, 0.0, z0))
			vertices.append(Vector3(x1, 0.0, z1))
			vertices.append(Vector3(x0, 0.0, z1))
			for point in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
				normals.append(Vector3.UP)
				uv.append(point / 20.0)
			indices.append(base)
			indices.append(base + 1)
			indices.append(base + 2)
			indices.append(base)
			indices.append(base + 2)
			indices.append(base + 3)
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

func surface_height(point: Vector3) -> float:
	var wave := (sin(point.x * 0.075 + time * 1.3) + cos(point.z * 0.095 + time * 1.1)) * 0.06
	return surface_offset + wave

func is_in_water(point: Vector3) -> bool:
	var planar := Vector2(point.x, point.z)
	for body in bodies:
		var polygon: Array[Vector2] = body["polygon"]
		if _point_in_polygon(planar, polygon) and point.y <= surface_height(point) + 0.65:
			return true
	return false
