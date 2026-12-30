## Base de interação persistente para portas e portões procedurais.
class_name ProceduralInteractable
extends Node3D

@export var interaction_offset: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var persistent_type: String = "interactable"
@export var persistent_uuid: String = ""
var is_open: bool = false
var is_locked: bool = false

func get_interaction_position() -> Vector3:
	return to_global(interaction_offset)

func set_locked(locked: bool) -> void:
	is_locked = locked
	set_meta("locked", is_locked)

func set_open(open: bool) -> bool:
	if open and is_locked:
		return false
	is_open = open
	set_meta("interactable_state", "open" if is_open else "closed")
	set_meta("locked", is_locked)
	return true

func toggle() -> bool:
	return set_open(not is_open)
