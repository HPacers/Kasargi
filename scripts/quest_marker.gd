extends Node3D

var label: Label3D

func _ready() -> void:
	label = Label3D.new()
	label.text = "!"
	label.font_size = 64
	label.pixel_size = 0.01
	label.modulate = Color(1.0, 0.82, 0.25)
	label.outline_modulate = Color(0.08, 0.06, 0.02)
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func _process(_delta: float) -> void:
	if label != null:
		label.position.y = sin(Time.get_ticks_msec() * 0.003) * 0.25
