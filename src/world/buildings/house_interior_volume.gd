## Volume físico que detecta entrada/saída do interior da casa.
class_name HouseInteriorVolume
extends Area3D

signal occupant_entered(body: Node3D)
signal occupant_exited(body: Node3D)

## Volumes individuais usam coordenadas locais do edifício na configuração.
var room_volumes: Array[HouseInteriorVolume] = []
var is_room_volume: bool = false
var room_name: String = ""
var _details_root: Node3D
var _configured: bool = false
var _ceiling_y: float = 0.0

## Configura o volume a partir do bounds lógico da âncora area_interior.
func configure(bounds: Dictionary, interior_height: float) -> bool:
	var x: float = float(bounds.get("x", 0.0))
	var z: float = float(bounds.get("z", 0.0))
	var width: float = float(bounds.get("w", 0.0))
	var depth: float = float(bounds.get("d", 0.0))
	var y: float = float(bounds.get("y", 0.0))
	var height: float = interior_height
	if width <= 0.1 or depth <= 0.1 or height <= 0.1:
		return false

	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	position = Vector3(x + width * 0.5, y + height * 0.5, z + depth * 0.5)
	_ceiling_y = y + height
	var previous := get_node_or_null("InteriorBounds") as CollisionShape3D
	if previous != null:
		remove_child(previous)
		previous.free()

	var box := BoxShape3D.new()
	box.size = Vector3(width, height, depth)
	var collision := CollisionShape3D.new()
	collision.name = "InteriorBounds"
	collision.shape = box
	add_child(collision)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_configured = true
	return true

func _ready() -> void:
	if not _configured or is_room_volume or not get_parent() is Node3D:
		return
	var house := get_parent() as Node3D
	_details_root = Node3D.new()
	_details_root.name = "InteriorDetails"
	# Os bounds da planta são relativos à casa. Compensa o centro da área.
	_details_root.position = -position
	add_child(_details_root)
	var rooms: Array[Dictionary] = InteriorGenerator.build_house_details(house, _details_root, _ceiling_y)
	for room: Dictionary in rooms:
		var bounds: AABB = room["bounds"]
		var volume := HouseInteriorVolume.new()
		volume.is_room_volume = true
		volume.room_name = str(room["name"])
		volume.name = "RoomVolume_%s" % volume.room_name
		if not volume.configure({"x": bounds.position.x, "y": bounds.position.y, "z": bounds.position.z,
			"w": bounds.size.x, "d": bounds.size.z}, bounds.size.y):
			volume.free()
			continue
		_details_root.add_child(volume)
		room_volumes.append(volume)

## Altera apenas o emissivo dos plafons, sem criar luzes dinâmicas.
func set_lighting_power(enabled: bool) -> void:
	if _details_root == null:
		return
	for node: Node in _details_root.get_children():
		if node.has_meta("ceiling_light_lens") and node is MeshInstance3D:
			var material := (node as MeshInstance3D).material_override as StandardMaterial3D
			if material != null:
				material.emission_enabled = enabled
				material.emission = Color(1.0, 0.88, 0.68)
				material.emission_energy_multiplier = 0.35

func _on_body_entered(body: Node3D) -> void:
	occupant_entered.emit(body)

func _on_body_exited(body: Node3D) -> void:
	occupant_exited.emit(body)
