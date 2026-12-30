## Porta articulada com pivô na dobradiça e rotação interpolada.
## O UUID e o estado lógico continuam sob controle de HouseSystem.
class_name ProceduralDoor
extends ProceduralInteractable

@export_range(-180.0, -45.0, 1.0) var open_angle_degrees: float = -95.0
@export_range(0.5, 12.0, 0.1) var swing_speed: float = 6.5
@export var closed_rotation_y: float = 0.0

var target_rotation_y: float = 0.0

func _ready() -> void:
	target_rotation_y = closed_rotation_y + (deg_to_rad(open_angle_degrees) if is_open else 0.0)
	if not is_open:
		rotation.y = closed_rotation_y
	set_process(not is_equal_approx(rotation.y, target_rotation_y))

func set_open(open: bool) -> bool:
	if not super.set_open(open):
		return false
	var angle: float = deg_to_rad(open_angle_degrees) if is_open else 0.0
	target_rotation_y = closed_rotation_y + angle
	set_process(true)
	return true

func _process(delta: float) -> void:
	var difference: float = wrapf(target_rotation_y - rotation.y, -PI, PI)
	if absf(difference) <= 0.001:
		rotation.y = target_rotation_y
		set_process(false)
		return
	rotation.y += clampf(difference, -swing_speed * delta, swing_speed * delta)
