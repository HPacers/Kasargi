extends RefCounted

const CityMapData = preload("res://scripts/city_map_data.gd")
const RoadGeometry = preload("res://scripts/road_geometry.gd")

const ROAD_MARGIN := 0.65
const BUILDING_MARGIN := 0.45
const WATER_MARGIN := 0.35

var roads: Array = []
var water: Array = []
var buildings: Array = []
var zones: Array = []
var obstacles: Array = []
var _zone_by_id: Dictionary = {}
var _road_bounds: Array[Rect2] = []
var _water_bounds: Array[Rect2] = []
var _building_bounds: Array[Rect2] = []

func _init() -> void:
	roads = CityMapData.get_roads()
	water = CityMapData.get_water_polygons()
	buildings = CityMapData.get_layout_buildings()
	zones = CityMapData.get_pedestrian_zones()
	obstacles = CityMapData.get_pedestrian_obstacles()
	for zone in zones:
		_zone_by_id[str(zone.get("id", ""))] = zone
	for road in roads:
		_road_bounds.append(_points_bounds(road.get("points", [])))
	for polygon in water:
		_water_bounds.append(_points_bounds(polygon))
	for building in buildings:
		_building_bounds.append(_points_bounds(building.get("footprint", [])))

func _points_bounds(points: Array) -> Rect2:
	if points.is_empty():
		return Rect2()
	var point: Vector2 = points[0]
	var minimum := point
	var maximum := point
	for value in points:
		var current: Vector2 = value
		minimum.x = minf(minimum.x, current.x)
		minimum.y = minf(minimum.y, current.y)
		maximum.x = maxf(maximum.x, current.x)
		maximum.y = maxf(maximum.y, current.y)
	return Rect2(minimum, maximum - minimum)

func _expanded_bounds(bounds: Rect2, margin: float) -> Rect2:
	return bounds.grow(margin)

func _segment_bounds(a: Vector2, b: Vector2) -> Rect2:
	var minimum := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var maximum := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
	return Rect2(minimum, maximum - minimum)

func nearest_zone_id(point: Vector3) -> String:
	var best := ""
	var best_distance := INF
	for zone in zones:
		var center: Vector2 = zone["center"]
		var current := Vector2(point.x, point.z).distance_to(center)
		if current < best_distance:
			best_distance = current
			best = str(zone.get("id", ""))
	return best

func get_zone(zone_id: String) -> Dictionary:
	return _zone_by_id.get(zone_id, {})

func is_point_in_zone(point: Vector3, zone_id: String) -> bool:
	var zone: Dictionary = get_zone(zone_id)
	if zone.is_empty():
		return false
	var center: Vector2 = zone["center"]
	return Vector2(point.x, point.z).distance_to(center) <= float(zone.get("radius", 0.0)) + 0.01

func is_point_safe(point: Vector3, zone_id: String = "") -> bool:
	if not zone_id.is_empty() and not is_point_in_zone(point, zone_id):
		return false
	var planar := Vector2(point.x, point.z)
	for road_index in range(roads.size()):
		var road: Dictionary = roads[road_index]
		var required := float(road.get("width", 10.0)) * 0.5 + ROAD_MARGIN
		if not _expanded_bounds(_road_bounds[road_index], required).has_point(planar):
			continue
		if RoadGeometry.distance_to_polyline(planar, road["points"]) < required:
			return false
	for polygon_index in range(water.size()):
		if not _expanded_bounds(_water_bounds[polygon_index], WATER_MARGIN).has_point(planar):
			continue
		if _point_polygon_distance(planar, water[polygon_index]) < WATER_MARGIN:
			return false
	for building_index in range(buildings.size()):
		if not _expanded_bounds(_building_bounds[building_index], BUILDING_MARGIN).has_point(planar):
			continue
		if _point_footprint_distance_value(planar, buildings[building_index].get("footprint", [])) < BUILDING_MARGIN:
			return false
	for obstacle in obstacles:
		var center: Vector2 = obstacle["center"]
		if planar.distance_to(center) < float(obstacle.get("radius", 0.0)) + 0.4:
			return false
	return true

func is_segment_safe(a: Vector3, b: Vector3, zone_id: String = "") -> bool:
	if not is_point_safe(a, zone_id) or not is_point_safe(b, zone_id):
		return false
	var planar_a := Vector2(a.x, a.z)
	var planar_b := Vector2(b.x, b.z)
	if not zone_id.is_empty():
		var samples := maxi(1, int(ceil(planar_a.distance_to(planar_b) / 0.5)))
		for index in range(1, samples):
			var point := planar_a.lerp(planar_b, float(index) / float(samples))
			if not is_point_in_zone(Vector3(point.x, 0.0, point.y), zone_id):
				return false
	var segment_bounds := _segment_bounds(planar_a, planar_b)
	for road_index in range(roads.size()):
		var road: Dictionary = roads[road_index]
		var required := float(road.get("width", 10.0)) * 0.5 + ROAD_MARGIN
		if not _expanded_bounds(_road_bounds[road_index], required).intersects(segment_bounds):
			continue
		var points: Array[Vector2] = road["points"]
		for point_index in range(points.size() - 1):
			if _segment_distance(planar_a, planar_b, points[point_index], points[point_index + 1]) < required:
				return false
	for polygon_index in range(water.size()):
		if not _expanded_bounds(_water_bounds[polygon_index], WATER_MARGIN).intersects(segment_bounds):
			continue
		var polygon: Array[Vector2] = water[polygon_index]
		for point_index in range(polygon.size()):
			if _segments_intersect(planar_a, planar_b, polygon[point_index], polygon[(point_index + 1) % polygon.size()]):
				return false
	for building_index in range(buildings.size()):
		if not _expanded_bounds(_building_bounds[building_index], BUILDING_MARGIN).intersects(segment_bounds):
			continue
		var footprint: Array[Vector2] = buildings[building_index].get("footprint", [])
		for point_index in range(footprint.size()):
			var c := footprint[point_index]
			var d := footprint[(point_index + 1) % footprint.size()]
			if _segment_distance(planar_a, planar_b, c, d) < BUILDING_MARGIN:
				return false
	for obstacle in obstacles:
		var center: Vector2 = obstacle["center"]
		if RoadGeometry.point_segment_distance(center, planar_a, planar_b) < float(obstacle.get("radius", 0.0)) + 0.4:
			return false
	return true

func nearest_safe_point(point: Vector3, zone_id: String = "") -> Vector3:
	var planar := Vector2(point.x, point.z)
	if is_point_safe(point, zone_id):
		return Vector3(planar.x, 0.0, planar.y)
	var zone: Dictionary = get_zone(zone_id)
	if not zone.is_empty():
		var center: Vector2 = zone["center"]
		var maximum_radius := int(ceil(float(zone.get("radius", 4.0))))
		for radius in range(1, maximum_radius + 1):
			for angle_index in range(24):
				var angle := TAU * float(angle_index) / 24.0
				var candidate := center + Vector2(cos(angle), sin(angle)) * float(radius)
				var candidate_point := Vector3(candidate.x, 0.0, candidate.y)
				if is_point_safe(candidate_point, zone_id):
					return candidate_point
		for route_point in zone.get("route", []):
			var candidate_point := Vector3(route_point.x, 0.0, route_point.y)
			if is_point_safe(candidate_point, zone_id):
				return candidate_point
	for candidate_zone in zones:
		for route_point in candidate_zone.get("route", []):
			var candidate_point := Vector3(route_point.x, 0.0, route_point.y)
			if is_point_safe(candidate_point, str(candidate_zone.get("id", ""))):
				return candidate_point
	return Vector3(planar.x, 0.0, planar.y)

func route_for_zone(zone_id: String) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var zone: Dictionary = get_zone(zone_id)
	for point in zone.get("route", []):
		result.append(Vector3(point.x, 0.0, point.y))
	return result

func sanitize_route(points: Array[Vector3], zone_id: String) -> Array[Vector3]:
	if points.is_empty():
		return route_for_zone(zone_id)
	var projected: Array[Vector3] = []
	for point in points:
		projected.append(nearest_safe_point(point, zone_id))
	for index in range(projected.size()):
		if not is_segment_safe(projected[index], projected[(index + 1) % projected.size()], zone_id):
			return route_for_zone(zone_id)
	return projected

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

func _point_polygon_distance(point: Vector2, polygon: Array[Vector2]) -> float:
	if _point_in_polygon(point, polygon):
		return 0.0
	var result := INF
	for index in range(polygon.size()):
		result = minf(result, RoadGeometry.point_segment_distance(point, polygon[index], polygon[(index + 1) % polygon.size()]))
	return result

func _point_footprint_distance_value(point: Vector2, footprint: Array) -> float:
	if footprint.is_empty():
		return INF
	var typed: Array[Vector2] = []
	for value in footprint:
		typed.append(value)
	if _point_in_polygon(point, typed):
		return 0.0
	var result := INF
	for index in range(typed.size()):
		result = minf(result, RoadGeometry.point_segment_distance(point, typed[index], typed[(index + 1) % typed.size()]))
	return result

func _cross(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x

func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var r := b - a
	var s := d - c
	var denominator := _cross(r, s)
	if absf(denominator) > 0.000001:
		var t := _cross(c - a, s) / denominator
		var u := _cross(c - a, r) / denominator
		return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0
	if RoadGeometry.point_segment_distance(c, a, b) > 0.0001 or RoadGeometry.point_segment_distance(d, a, b) > 0.0001:
		return false
	return true

func _segment_distance(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if _segments_intersect(a, b, c, d):
		return 0.0
	return minf(
		minf(RoadGeometry.point_segment_distance(a, c, d), RoadGeometry.point_segment_distance(b, c, d)),
		minf(RoadGeometry.point_segment_distance(c, a, b), RoadGeometry.point_segment_distance(d, a, b))
	)
