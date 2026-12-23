extends StaticBody3D

const ModelLibrary = preload("res://scripts/model_library.gd")
const MaterialLibrary = preload("res://scripts/material_library.gd")

var model_path := ""
var model_scale := Vector3.ONE
var native_size := Vector3.ONE
var collision_size := Vector3.ONE
var layout_id := ""
var variant := "house_a"
var footprint: Array[Vector2] = []
var models := ModelLibrary.new()
var material_library := MaterialLibrary.new()
var model: Node3D
var culled := false

func configure(path: String, scale_value: float, size: Vector3, yaw: float = 0.0) -> void:
	model_path = path
	model_scale = Vector3.ONE * scale_value
	native_size = size / scale_value
	collision_size = size
	rotation.y = yaw

func configure_original(record: Dictionary) -> void:
	model_path = str(record.get("asset", ""))
	layout_id = str(record.get("id", ""))
	variant = str(record.get("variant", "house_a"))
	native_size = record.get("native_size", Vector3.ONE)
	collision_size = record.get("collision_size", native_size)
	var scale := Vector3.ONE
	if native_size.x > 0.0 and native_size.y > 0.0 and native_size.z > 0.0:
		scale = Vector3(collision_size.x / native_size.x, collision_size.y / native_size.y, collision_size.z / native_size.z)
	model_scale = scale
	rotation.y = float(record.get("yaw", 0.0))
	footprint.clear()
	for point in record.get("footprint", []):
		footprint.append(point)
	set_meta("layout_id", layout_id)
	set_meta("footprint", footprint)

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = collision_size
	shape.shape = box
	shape.position = Vector3(0.0, collision_size.y * 0.5, 0.0)
	shape.name = "FootprintCollision"
	add_child(shape)
	model = models.instantiate_scaled(model_path, self, Vector3.ZERO, model_scale)
	if model != null:
		material_library.apply_building(model, variant)
		_prepare_parallax(model)
	add_to_group("buildings")

func _prepare_parallax(node: Node) -> void:
	if node is MeshInstance3D and "glass" in node.name.to_lower():
		var mesh_instance := node as MeshInstance3D
		var material: Material = mesh_instance.get_active_material(0)
		if material is StandardMaterial3D:
			var standard := material as StandardMaterial3D
			standard.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			standard.cull_mode = BaseMaterial3D.CULL_DISABLED
			if standard.albedo_color.a >= 0.99:
				standard.albedo_color.a = 0.32
	for child in node.get_children():
		_prepare_parallax(child)

func set_culled(value: bool) -> void:
	culled = value
	visible = not value
	collision_layer = 0 if value else 1
