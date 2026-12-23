extends Node3D

const ModelLibrary = preload("res://scripts/model_library.gd")
const DOOR_MODEL := "res://assets/kenney/modular-buildings/Models/GLB format/building-door.glb"

var display_name := "Войти"
var arrival_position := Vector3.ZERO
var models := ModelLibrary.new()

func configure(interaction_name: String, destination: Vector3) -> void:
	display_name = interaction_name
	arrival_position = destination

func _ready() -> void:
	models.instantiate(DOOR_MODEL, self, Vector3.ZERO, 4.0)
	add_to_group("door")

func get_interaction_name() -> String:
	return display_name

func can_interact() -> bool:
	return true

func interact(player: Node3D) -> void:
	player.global_position = arrival_position
