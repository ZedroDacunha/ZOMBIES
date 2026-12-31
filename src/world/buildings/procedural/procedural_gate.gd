## Portão de correr procedural para a entrada do lote.
class_name ProceduralGate
extends ProceduralInteractable

@export_range(0.5, 10.0, 0.1) var slide_distance: float = 3.0
var _guide_offset_applied: bool = false

func _ready() -> void:
	# A folha corre pelo lado interno do muro, livre da alvenaria.
	if _guide_offset_applied:
		return
	_guide_offset_applied = true
	var offset: float = 0.27
	for child: Node in get_children():
		if child is Node3D:
			(child as Node3D).position.z += offset
	var parent := get_parent()
	if parent == null:
		return
	for track_name: String in ["GateUpperTrack", "GateLowerTrack"]:
		var track := parent.get_node_or_null(track_name) as MeshInstance3D
		if track == null or not track.mesh is BoxMesh:
			continue
		var box := (track.mesh as BoxMesh).duplicate() as BoxMesh
		box.size.x = slide_distance * 2.0 + 0.18
		track.mesh = box
		track.position.x += slide_distance * 0.5
		track.position.z += offset

func set_open(open: bool) -> bool:
	if open == is_open:
		return true
	if not super.set_open(open):
		return false
	position.x += slide_distance if open else -slide_distance
	return true

## Portão social com pivô próprio. A identidade é independente da folha de correr.
class SocialGate extends ProceduralInteractable:
	var closed_y: float = 0.0
	var swing_angle: float = -PI * 0.5

	func set_open(open: bool) -> bool:
		if not super.set_open(open):
			return false
		rotation.y = closed_y + (swing_angle if open else 0.0)
		return true
