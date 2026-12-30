## Volume físico que detecta entrada/saída do interior da casa.
class_name HouseInteriorVolume
extends Area3D

signal occupant_entered(body: Node3D)
signal occupant_exited(body: Node3D)

## Configura o volume a partir do bounds lógico da âncora area_interior.
func configure(bounds: Dictionary, interior_height: float) -> bool:
	var x: float = float(bounds.get("x", 0.0))
	var z: float = float(bounds.get("z", 0.0))
	var width: float = float(bounds.get("w", 0.0))
	var depth: float = float(bounds.get("d", 0.0))
	var height: float = maxf(interior_height, 2.0)
	if width <= 0.1 or depth <= 0.1:
		return false

	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	position = Vector3(x + width * 0.5, height * 0.5, z + depth * 0.5)

	var box := BoxShape3D.new()
	box.size = Vector3(width, height, depth)
	var collision := CollisionShape3D.new()
	collision.name = "InteriorBounds"
	collision.shape = box
	add_child(collision)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	return true

func _on_body_entered(body: Node3D) -> void:
	occupant_entered.emit(body)

func _on_body_exited(body: Node3D) -> void:
	occupant_exited.emit(body)
