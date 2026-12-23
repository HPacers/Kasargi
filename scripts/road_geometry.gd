extends RefCounted

static func smooth_polyline(points: Array[Vector2], samples_per_segment: int = 8) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if points.size() < 2:
		return points
	for index in range(points.size() - 1):
		var p1 := points[index]
		var p2 := points[index + 1]
		var p0 := points[index - 1] if index > 0 else p1 + (p1 - p2)
		var p3 := points[index + 2] if index + 2 < points.size() else p2 + (p2 - p1)
		var t0 := 0.0
		var t1 := t0 + sqrt(maxf(p0.distance_to(p1), 0.0001))
		var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.0001))
		var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.0001))
		for step in range(samples_per_segment):
			var t := t1 + (t2 - t1) * float(step) / float(samples_per_segment)
			var a1 := p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
			var a2 := p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
			var a3 := p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
			var b1 := a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
			var b2 := a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
			var curve_point := b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1))
			result.append(curve_point)
	result.append(points[points.size() - 1])
	return result

static func polyline_length(points: Array[Vector2]) -> float:
	var result := 0.0
	for index in range(points.size() - 1):
		result += points[index].distance_to(points[index + 1])
	return result

static func sample_polyline(points: Array[Vector2], target_distance: float) -> Dictionary:
	if points.is_empty():
		return {"position": Vector2.ZERO, "tangent": Vector2.RIGHT}
	if points.size() == 1:
		return {"position": points[0], "tangent": Vector2.RIGHT}
	var traversed := 0.0
	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var segment_length := a.distance_to(b)
		if segment_length < 0.00001:
			continue
		if traversed + segment_length >= target_distance:
			var t := (target_distance - traversed) / segment_length
			return {"position": a.lerp(b, t), "tangent": (b - a).normalized()}
		traversed += segment_length
	return {"position": points[points.size() - 1], "tangent": (points[points.size() - 1] - points[points.size() - 2]).normalized()}

static func point_segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denominator := ab.length_squared()
	if denominator < 0.000001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / denominator, 0.0, 1.0)
	return point.distance_to(a + ab * t)

static func distance_to_polyline(point: Vector2, points: Array[Vector2]) -> float:
	var result := INF
	for index in range(points.size() - 1):
		result = minf(result, point_segment_distance(point, points[index], points[index + 1]))
	return result

static func build_ribbon_mesh(points: Array[Vector2], width: float, height: float = 0.025, height_provider: Callable = Callable()) -> ArrayMesh:
	if points.size() < 2 or width <= 0.0:
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var traversed := 0.0
	for index in range(points.size()):
		var previous := points[maxi(0, index - 1)]
		var next := points[mini(points.size() - 1, index + 1)]
		var tangent := (next - previous).normalized()
		if tangent.length_squared() < 0.00001:
			tangent = Vector2.RIGHT
		var normal := Vector2(-tangent.y, tangent.x)
		var offset := normal * width * 0.5
		var point := points[index]
		var base_height := height
		if height_provider.is_valid():
			base_height += float(height_provider.call(point))
		if index > 0:
			traversed += points[index - 1].distance_to(point)
		vertices.append(Vector3(point.x + offset.x, base_height, point.y + offset.y))
		vertices.append(Vector3(point.x - offset.x, base_height, point.y - offset.y))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uv.append(Vector2(0.0, traversed / 4.0))
		uv.append(Vector2(1.0, traversed / 4.0))
		if index > 0:
			var base := (index - 1) * 2
			indices.append(base)
			indices.append(base + 1)
			indices.append(base + 2)
			indices.append(base + 1)
			indices.append(base + 3)
			indices.append(base + 2)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func build_disc_mesh(center: Vector2, radius: float, height: float, segments: int = 24, height_provider: Callable = Callable()) -> ArrayMesh:
	if radius <= 0.0 or segments < 3:
		return null
	var base_height := height
	if height_provider.is_valid():
		base_height += float(height_provider.call(center))
	var vertices := PackedVector3Array([Vector3(center.x, base_height, center.y)])
	var normals := PackedVector3Array([Vector3.UP])
	var uv := PackedVector2Array([Vector2(0.5, 0.5)])
	var indices := PackedInt32Array()
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		var point := center + Vector2(cos(angle), sin(angle)) * radius
		vertices.append(Vector3(point.x, base_height, point.y))
		normals.append(Vector3.UP)
		uv.append(Vector2(0.5 + cos(angle) * 0.5, 0.5 + sin(angle) * 0.5))
	for index in range(segments):
		indices.append(0)
		indices.append(index + 1)
		indices.append((index + 1) % segments + 1)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
