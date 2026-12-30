## Porta articulada com pivô na dobradiça e rotação interpolada.
## O UUID e o estado lógico continuam sob controle de HouseSystem.
class_name ProceduralDoor
extends ProceduralInteractable

@export_range(-180.0, -45.0, 1.0) var open_angle_degrees: float = -95.0
@export_range(0.5, 12.0, 0.1) var swing_speed: float = 6.5
@export var closed_rotation_y: float = 0.0

var target_rotation_y: float = 0.0
var _door_collision: AnimatableBody3D

func _ready() -> void:
	target_rotation_y = closed_rotation_y + (deg_to_rad(open_angle_degrees) if is_open else 0.0)
	if not is_open:
		rotation.y = closed_rotation_y
	_door_collision = get_node_or_null("DoorCollision") as AnimatableBody3D
	if _door_collision != null:
		# Corpos filhos de um Node3D animado não atualizam sempre o RID físico
		# apenas pela transformação herdada. Top-level + sync explícito evita
		# a folha visual abrir enquanto o collider permanece no plano fechado.
		_door_collision.top_level = true
		_sync_collision_transform()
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
		_sync_collision_transform()
		set_process(false)
		return
	rotation.y += clampf(difference, -swing_speed * delta, swing_speed * delta)
	_sync_collision_transform()

func _sync_collision_transform() -> void:
	if _door_collision == null or not is_instance_valid(_door_collision):
		return
	_door_collision.global_transform = global_transform
