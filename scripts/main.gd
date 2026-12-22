extends Node3D

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = "KASARGI"
	label.position = Vector2(40, 40)
	label.add_theme_font_size_override("font_size", 42)
	layer.add_child(label)
