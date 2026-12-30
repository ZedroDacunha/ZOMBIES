## Porta procedural articulada por dobradiça.
class_name ProceduralDoor
extends ProceduralInteractable

@export_range(45.0, 180.0, 1.0) var open_angle_degrees: float = 95.0

func set_open(open: bool) -> bool:
	if open == is_open:
		return true
	if not super.set_open(open):
		return false
	rotation.y = deg_to_rad(open_angle_degrees if is_open else 0.0)
	return true
