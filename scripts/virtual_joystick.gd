extends Control

signal vector_changed(value: Vector2)

var knob_offset := Vector2.ZERO
var active := false
var radius := 72.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(160.0, 160.0)

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, radius, Color(0.04, 0.08, 0.12, 0.42))
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.65, 0.85, 0.95, 0.65), 2.0, true)
	draw_circle(center + knob_offset, 30.0, Color(0.35, 0.75, 0.88, 0.85))
	draw_arc(center + knob_offset, 30.0, 0.0, TAU, 40, Color(0.85, 0.95, 1.0, 0.8), 2.0, true)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			active = true
			knob_offset = Vector2.ZERO
			vector_changed.emit(Vector2.ZERO)
		elif active:
			release_joystick()
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			active = true
			knob_offset = Vector2.ZERO
			vector_changed.emit(Vector2.ZERO)
		elif active:
			release_joystick()
		accept_event()
	elif (event is InputEventScreenDrag or event is InputEventMouseMotion) and active:
		apply_relative_drag(event.relative)
		accept_event()

func apply_relative_drag(relative: Vector2) -> void:
	knob_offset = (knob_offset + relative).limit_length(radius - 30.0)
	var sensitivity := float(GameState.settings.get("joystick_sensitivity", 1.0))
	vector_changed.emit((knob_offset / (radius - 30.0) * sensitivity).limit_length(1.0))
	queue_redraw()

func release_joystick() -> void:
	active = false
	knob_offset = Vector2.ZERO
	vector_changed.emit(Vector2.ZERO)
	queue_redraw()

func update_from_position(point: Vector2) -> void:
	var center := size * 0.5
	knob_offset = (point - center).limit_length(radius - 30.0)
	vector_changed.emit(knob_offset / (radius - 30.0))
	queue_redraw()
