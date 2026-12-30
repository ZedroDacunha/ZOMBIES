## Porta procedural com estado independente e dobradiça no nó raiz.
class_name ProceduralDoor
extends Node3D

@export var open_angle_degrees: float = 95.0
var is_open: bool = false
var is_locked: bool = false

func set_locked(locked: bool) -> void:
	is_locked = locked

func set_open(open: bool) -> bool:
	if open and is_locked:
		return false
	is_open = open
	rotation.y = deg_to_rad(open_angle_degrees if is_open else 0.0)
	set_meta("door_state", "open" if is_open else "closed")
	set_meta("locked", is_locked)
	return true

func toggle() -> bool:
	return set_open(not is_open)
