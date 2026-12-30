## Portão de correr procedural para a entrada do lote.
class_name ProceduralGate
extends ProceduralInteractable

@export_range(0.5, 10.0, 0.1) var slide_distance: float = 3.0

func set_open(open: bool) -> bool:
	if open == is_open:
		return true
	if not super.set_open(open):
		return false
	position.x += slide_distance if open else -slide_distance
	return true
