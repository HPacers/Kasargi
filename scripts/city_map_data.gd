extends RefCounted

const MAP_SIZE := 320.0
const MIN_COORDINATE := -160.0
const MAX_COORDINATE := 160.0

static func get_water_polygons() -> Array:
	return [
		PackedVector2Array([
			Vector2(-20, -160), Vector2(160, -160), Vector2(160, -105),
			Vector2(120, -92), Vector2(85, -102), Vector2(50, -88), Vector2(15, -105),
		]),
		PackedVector2Array([
			Vector2(75, -80), Vector2(110, -92), Vector2(160, -60), Vector2(160, 95),
			Vector2(125, 115), Vector2(105, 90), Vector2(92, 50), Vector2(108, 15),
			Vector2(88, -12), Vector2(102, -42),
		]),
	]

static func get_roads() -> Array:
	return [
		{"name": "Западная", "a": Vector2(-120, -140), "b": Vector2(-120, 145), "width": 10.0},
		{"name": "Рыночная", "a": Vector2(-75, -140), "b": Vector2(-75, 145), "width": 12.0},
		{"name": "Сиреневая", "a": Vector2(-20, -90), "b": Vector2(-20, 145), "width": 14.0},
		{"name": "Центральная", "a": Vector2(35, -90), "b": Vector2(35, 145), "width": 12.0},
		{"name": "Набережная", "a": Vector2(75, -45), "b": Vector2(75, 105), "width": 10.0},
		{"name": "Северная", "a": Vector2(-150, -90), "b": Vector2(35, -90), "width": 14.0},
		{"name": "Рыночная площадь", "a": Vector2(-150, -45), "b": Vector2(75, -45), "width": 12.0},
		{"name": "Центральная площадь", "a": Vector2(-150, 5), "b": Vector2(75, 5), "width": 14.0},
		{"name": "Южная", "a": Vector2(-150, 55), "b": Vector2(75, 55), "width": 12.0},
		{"name": "Кладбищенская", "a": Vector2(-150, 105), "b": Vector2(60, 105), "width": 10.0},
		{"name": "Окраина", "a": Vector2(-150, 145), "b": Vector2(35, 145), "width": 10.0},
		{"name": "76К-007", "a": Vector2(-150, 125), "b": Vector2(75, 55), "width": 12.0},
	]

static func get_labels() -> Array:
	return [
		{"text": "Золотые Ключи", "position": Vector2(-98, -68), "kind": "district"},
		{"text": "Новые Касарги", "position": Vector2(8, -68), "kind": "district"},
		{"text": "Lenden", "position": Vector2(55, 30), "kind": "district"},
		{"text": "Касарги", "position": Vector2(-45, 30), "kind": "district"},
		{"text": "Кладбище", "position": Vector2(-98, 125), "kind": "district"},
		{"text": "Промзона", "position": Vector2(-75, -120), "kind": "district"},
		{"text": "Южные кварталы", "position": Vector2(-45, 125), "kind": "district"},
		{"text": "оз. Курги", "position": Vector2(55, -125), "kind": "water"},
		{"text": "оз. Касарги", "position": Vector2(125, 20), "kind": "water"},
		{"text": "Северная", "position": Vector2(-55, -90), "kind": "road"},
		{"text": "Сиреневая", "position": Vector2(-20, 30), "kind": "road"},
		{"text": "76К-007", "position": Vector2(-45, 100), "kind": "road"},
	]

static func get_landmarks() -> Dictionary:
	return {
		"player_spawn": Vector3(-47.5, 0.2, -50.0),
		"park": Vector3(-47.5, 0.0, -67.5),
		"market": Vector3(-97.5, 0.0, -67.5),
		"station": Vector3(-97.5, 0.0, -20.0),
		"business": Vector3(7.5, 0.0, -67.5),
		"lenden": Vector3(55.0, 0.0, 30.0),
		"cemetery": Vector3(-98.0, 0.0, 125.0),
	}
