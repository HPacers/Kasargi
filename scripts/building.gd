extends StaticBody3D

const ModelLibrary = preload("res://scripts/model_library.gd")

var model_path := ""
var model_scale := 1.0
var collision_size := Vector3.ONE
var models := ModelLibrary.new()
var model: Node3D

func configure(path: String, scale_value: float, size: Vector3, yaw: float = 0.0) -> void:
	model_path = path
	model_scale = scale_value
	collision_size = size
	rotation.y = yaw

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = collision_size
	shape.shape = box
	shape.position = Vector3(0.0, collision_size.y * 0.5, 0.0)
	add_child(shape)
	model = models.instantiate(model_path, self, Vector3.ZERO, model_scale)
	add_to_group("buildings")
