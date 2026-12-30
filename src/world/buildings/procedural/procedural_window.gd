## Nó persistente de uma janela com duas folhas de vidro independentes.
## A quebra desativa os colliders e oculta as duas folhas sem alterar o UUID.
class_name ProceduralWindow
extends Node3D

@export var persistent_uuid: String = ""
var is_broken: bool = false

func _ready() -> void:
	_apply_broken_state()

func set_broken(broken: bool) -> bool:
	is_broken = broken
	set_meta("broken", is_broken)
	_apply_broken_state()
	return true

func _apply_broken_state() -> void:
	for candidate: Node in find_children("BreakableGlass*", "MeshInstance3D", true, false):
		var pane := candidate as MeshInstance3D
		pane.visible = not is_broken

	for candidate: Node in find_children("BreakableGlass*Collision", "StaticBody3D", true, false):
		var body := candidate as StaticBody3D
		for shape_node: Node in body.find_children("*", "CollisionShape3D", true, false):
			var collision := shape_node as CollisionShape3D
			if is_inside_tree():
				collision.set_deferred("disabled", is_broken)
			else:
				collision.disabled = is_broken
