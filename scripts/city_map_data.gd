extends RefCounted

const DATA_PATH := "res://assets/data/kasargi_map.json"
const LAYOUT_PATH := "res://assets/data/kasargi_layout.json"
const MAP_SIZE := 3000.0
const MIN_COORDINATE := -1500.0
const MAX_COORDINATE := 1500.0

static var _data: Dictionary = {}
static var _layout: Dictionary = {}

static func get_data() -> Dictionary:
	if not _data.is_empty():
		return _data
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Missing city map data: " + DATA_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_data = parsed
	return _data

static func get_layout_data() -> Dictionary:
	if not _layout.is_empty():
		return _layout
	var file := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_layout = parsed
	return _layout

static func has_layout() -> bool:
	return not get_layout_data().is_empty()

static func _vector2_array(values: Array) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point in values:
		result.append(Vector2(float(point[0]), float(point[1])))
	return result

static func _vector3_from_array(point: Array) -> Vector3:
	return Vector3(float(point[0]), 0.0, float(point[1]))

static func get_water_polygons() -> Array:
	var result: Array = []
	var polygons: Array = get_layout_data().get("water", []) if has_layout() else get_data().get("water", [])
	for polygon in polygons:
		result.append(_vector2_array(polygon))
	return result

static func get_osm_roads() -> Array:
	var result: Array = []
	for road in get_data().get("roads", []):
		var copy: Dictionary = road.duplicate()
		copy["points"] = _vector2_array(road.get("points", []))
		result.append(copy)
	return result

static func get_roads() -> Array:
	if not has_layout():
		return get_osm_roads()
	var result: Array = []
	for road in get_layout_data().get("roads", []):
		var copy: Dictionary = road.duplicate()
		copy["points"] = _vector2_array(road.get("points", []))
		result.append(copy)
	return result

static func get_labels() -> Array:
	var result: Array = []
	var source: Array = get_layout_data().get("labels", []) if has_layout() else get_data().get("labels", [])
	for entry in source:
		var copy: Dictionary = entry.duplicate()
		copy["position"] = Vector2(float(entry["position"][0]), float(entry["position"][1]))
		result.append(copy)
	return result

static func get_landmarks() -> Dictionary:
	var result: Dictionary = {}
	var raw_landmarks: Dictionary = get_data().get("landmarks", {})
	for key in raw_landmarks:
		result[key] = _vector3_from_array(raw_landmarks[key])
	if has_layout():
		for key in get_layout_data().get("landmarks", {}):
			result[key] = _vector3_from_array(get_layout_data()["landmarks"][key])
	var park: Vector3 = result.get("park", Vector3(-15, 0, -45))
	var market: Vector3 = result.get("market", Vector3(-105, 0, -25))
	var station: Vector3 = result.get("station", Vector3(25, 0, -145))
	if not result.has("player_spawn"):
		result["player_spawn"] = park + Vector3(0.0, 0.2, 18.0)
	if not result.has("market_seller"):
		result["market_seller"] = market + Vector3(0.0, 0.0, 8.0)
	if not result.has("station_driver"):
		result["station_driver"] = station + Vector3(8.0, 0.0, 0.0)
	result["cafe_inside"] = Vector3(0.0, 0.0, 300.0)
	if not result.has("cafe_outside"):
		result["cafe_outside"] = market + Vector3(12.0, 0.0, 15.0)
	return result

static func get_buildings() -> Array:
	var result: Array = []
	for building in get_data().get("buildings", []):
		var copy: Dictionary = building.duplicate()
		var position: Array = building.get("position", [0.0, 0.0])
		var dimensions: Array = building.get("size", [6.0, 6.0])
		copy["position"] = Vector2(float(position[0]), float(position[1]))
		copy["size"] = Vector2(float(dimensions[0]), float(dimensions[1]))
		result.append(copy)
	return result

static func get_layout_buildings() -> Array:
	var result: Array = []
	for building in get_layout_data().get("buildings", []):
		var copy: Dictionary = building.duplicate(true)
		var position: Array = building.get("position", [0.0, 0.0])
		var dimensions: Array = building.get("size", [6.0, 6.0])
		var native: Array = building.get("native_size", [dimensions[0], 6.0, dimensions[1]])
		copy["position"] = Vector2(float(position[0]), float(position[1]))
		copy["size"] = Vector2(float(dimensions[0]), float(dimensions[1]))
		copy["native_size"] = Vector3(float(native[0]), float(native[1]), float(native[2]))
		copy["collision_size"] = Vector3(float(dimensions[0]), float(building.get("height", native[1])), float(dimensions[1]))
		copy["footprint"] = _vector2_array(building.get("footprint", []))
		copy["entrance"] = _vector3_from_array(building.get("entrance", position))
		result.append(copy)
	return result

static func get_pedestrian_zones() -> Array:
	var result: Array = []
	for zone in get_layout_data().get("pedestrian_zones", []):
		var copy: Dictionary = zone.duplicate(true)
		copy["center"] = Vector2(float(zone["center"][0]), float(zone["center"][1]))
		copy["route"] = _vector2_array(zone.get("route", []))
		result.append(copy)
	return result

static func get_pedestrian_obstacles() -> Array:
	var result: Array = []
	for obstacle in get_layout_data().get("pedestrian_obstacles", []):
		var copy: Dictionary = obstacle.duplicate()
		copy["center"] = Vector2(float(obstacle["center"][0]), float(obstacle["center"][1]))
		result.append(copy)
	return result

static func get_intersections() -> Array:
	var result: Array = []
	for intersection in get_layout_data().get("intersections", []):
		var copy: Dictionary = intersection.duplicate()
		copy["position"] = Vector2(float(intersection["position"][0]), float(intersection["position"][1]))
		result.append(copy)
	return result

static func get_trees() -> Array:
	var result: Array = []
	for tree in get_layout_data().get("trees", []):
		var copy: Dictionary = tree.duplicate()
		copy["position"] = Vector2(float(tree["position"][0]), float(tree["position"][1]))
		result.append(copy)
	return result

static func get_villages() -> Array:
	var result: Array = []
	for village in get_layout_data().get("villages", []):
		var copy: Dictionary = village.duplicate(true)
		copy["center"] = Vector2(float(village["center"][0]), float(village["center"][1]))
		result.append(copy)
	return result

static func get_region() -> Dictionary:
	return get_layout_data().get("region", {}).duplicate(true)

static func get_terrain() -> Dictionary:
	var source: Dictionary = get_layout_data().get("terrain", {})
	if source.is_empty():
		return {}
	var result := source.duplicate(true)
	var heights := PackedFloat32Array()
	for value in source.get("heights", []):
		heights.append(float(value))
	result["heights"] = heights
	return result

static func get_attribution() -> String:
	return str(get_data().get("attribution", "OpenStreetMap contributors"))
