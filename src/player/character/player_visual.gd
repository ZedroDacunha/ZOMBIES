## Rig humanoide procedural desacoplado do CharacterBody3D.
class_name PlayerVisual
extends Node3D

var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var walk_phase: float = 0.0
var speed_ratio: float = 0.0

func _ready() -> void:
	_build_humanoid()

func _make_part(parent: Node3D, part_name: String, mesh: PrimitiveMesh, material: Material, position: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.position = position
	parent.add_child(part)
	return part

func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh

func _material(color: Color, roughness: float = 0.82) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _build_humanoid() -> void:
	var olive := _material(Color(0.24, 0.29, 0.19))
	var denim := _material(Color(0.12, 0.18, 0.25))
	var skin := _material(Color(0.66, 0.48, 0.36))
	var dark := _material(Color(0.055, 0.05, 0.045))
	var hair := _material(Color(0.09, 0.065, 0.045))
	var backpack_mat := _material(Color(0.12, 0.16, 0.12))

	_make_part(self, "Pelvis", _capsule(0.19, 0.34), denim, Vector3(0.0, 0.77, 0.0))
	_make_part(self, "Torso", _capsule(0.25, 0.62), olive, Vector3(0.0, 1.12, 0.0))
	_make_part(self, "Backpack", BoxMesh.new(), backpack_mat, Vector3(0.0, 1.16, 0.19))
	var backpack_mesh := get_node("Backpack") as MeshInstance3D
	(backpack_mesh.mesh as BoxMesh).size = Vector3(0.34, 0.43, 0.16)

	left_leg = Node3D.new()
	left_leg.name = "LeftLeg"
	left_leg.position = Vector3(-0.105, 0.56, 0.0)
	add_child(left_leg)
	_make_part(left_leg, "ThighAndShin", _capsule(0.095, 0.68), denim, Vector3(0.0, -0.08, 0.0))
	_make_part(left_leg, "Boot", BoxMesh.new(), dark, Vector3(0.0, -0.50, -0.055))
	(left_leg.get_node("Boot").mesh as BoxMesh).size = Vector3(0.19, 0.12, 0.30)

	right_leg = Node3D.new()
	right_leg.name = "RightLeg"
	right_leg.position = Vector3(0.105, 0.56, 0.0)
	add_child(right_leg)
	_make_part(right_leg, "ThighAndShin", _capsule(0.095, 0.68), denim, Vector3(0.0, -0.08, 0.0))
	_make_part(right_leg, "Boot", BoxMesh.new(), dark, Vector3(0.0, -0.50, -0.055))
	(right_leg.get_node("Boot").mesh as BoxMesh).size = Vector3(0.19, 0.12, 0.30)

	left_arm = Node3D.new()
	left_arm.name = "LeftArm"
	left_arm.position = Vector3(-0.29, 1.28, 0.0)
	add_child(left_arm)
	_make_part(left_arm, "Sleeve", _capsule(0.085, 0.55), olive, Vector3(0.0, -0.22, 0.0))
	_make_part(left_arm, "Hand", _capsule(0.055, 0.13), skin, Vector3(0.0, -0.51, -0.01))

	right_arm = Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.29, 1.28, 0.0)
	add_child(right_arm)
	_make_part(right_arm, "Sleeve", _capsule(0.085, 0.55), olive, Vector3(0.0, -0.22, 0.0))
	_make_part(right_arm, "Hand", _capsule(0.055, 0.13), skin, Vector3(0.0, -0.51, -0.01))
	var hand_socket := Marker3D.new()
	hand_socket.name = "RightHandSocket"
	hand_socket.position = Vector3(0.0, -0.54, -0.06)
	right_arm.add_child(hand_socket)

	_make_part(self, "Neck", _capsule(0.07, 0.16), skin, Vector3(0.0, 1.45, 0.0))
	_make_part(self, "Head", _capsule(0.13, 0.27), skin, Vector3(0.0, 1.60, -0.015))
	_make_part(self, "Hair", _capsule(0.135, 0.12), hair, Vector3(0.0, 1.71, 0.015))
	_make_part(self, "Face", BoxMesh.new(), skin, Vector3(0.0, 1.59, -0.125))
	(get_node("Face").mesh as BoxMesh).size = Vector3(0.12, 0.09, 0.025)

func set_first_person_hidden(hidden: bool) -> void:
	# A malha local deixa de aparecer na lente, mas continua projetando sombra.
	visible = true
	var shadow_mode: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if hidden
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.cast_shadow = shadow_mode

func animate(delta: float, planar_speed: float, max_speed: float) -> void:
	speed_ratio = clampf(planar_speed / maxf(max_speed, 0.01), 0.0, 1.0)
	walk_phase += delta * lerpf(1.2, 9.0, speed_ratio)
	var swing: float = sin(walk_phase) * 0.62 * speed_ratio
	left_leg.rotation.x = swing
	right_leg.rotation.x = -swing
	left_arm.rotation.x = -swing * 0.72
	right_arm.rotation.x = swing * 0.72
	rotation.z = sin(walk_phase * 0.5) * 0.025 * speed_ratio
	var idle_breath: float = sin(walk_phase * 1.8) * 0.004 * (1.0 - speed_ratio)
	position.y = sin(walk_phase * 2.0) * 0.018 * speed_ratio + idle_breath
