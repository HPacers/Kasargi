extends RefCounted

const DATA_PATH := "res://assets/data/kasargi_map.json"
const MAP_SIZE := 480.0
const MIN_COORDINATE := -240.0
const MAX_COORDINATE := 240.0

static var _data: Dictionary = {}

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

static func get_water_polygons() -> Array:
	var result: Array = []
	for polygon in get_data().get("water", []):
		var points := PackedVector2Array()
		for point in polygon:
			points.append(Vector2(float(point[0]), float(point[1])))
		result.append(points)
	return result

static func get_roads() -> Array:
	var result: Array = []
	for road in get_data().get("roads", []):
		var copy: Dictionary = road.duplicate()
		var points: Array[Vector2] = []
		for point in road.get("points", []):
			points.append(Vector2(float(point[0]), float(point[1])))
		copy["points"] = points
		result.append(copy)
	return result

static func get_labels() -> Array:
	var result: Array = []
	for entry in get_data().get("labels", []):
		var copy: Dictionary = entry.duplicate()
		var point: Array = entry.get("position", [0.0, 0.0])
		copy["position"] = Vector2(float(point[0]), float(point[1]))
		result.append(copy)
	return result

static func get_landmarks() -> Dictionary:
	var result: Dictionary = {}
	for key in get_data().get("landmarks", {}):
		var point: Array = get_data()["landmarks"][key]
		result[key] = Vector3(float(point[0]), 0.0, float(point[1]))
	var park: Vector3 = result.get("park", Vector3(-15, 0, -45))
	var market: Vector3 = result.get("market", Vector3(-105, 0, -25))
	result["player_spawn"] = park + Vector3(0.0, 0.2, 18.0)
	result["market_seller"] = market + Vector3(0.0, 0.0, 8.0)
	var station: Vector3 = result.get("station", Vector3(25, 0, -145))
	result["station_driver"] = station + Vector3(8.0, 0.0, 0.0)
	result["cafe_inside"] = Vector3(0.0, 0.0, 300.0)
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

static func get_attribution() -> String:
	return str(get_data().get("attribution", "OpenStreetMap contributors"))
