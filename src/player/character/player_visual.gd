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
	var backpack_mat := _material(Color(0.20, 0.24, 0.17))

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

	# Rosto: detalhes discretos que continuam legíveis na câmera aproximada.
	var eye_white := _material(Color(0.78, 0.72, 0.61), 0.55)
	var pupil := _material(Color(0.035, 0.03, 0.025), 0.45)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.018
	eye_mesh.height = 0.036
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.008
	pupil_mesh.height = 0.016
	for side: float in [-1.0, 1.0]:
		_make_part(self, "EarLeft" if side < 0.0 else "EarRight", _capsule(0.035, 0.07), skin, Vector3(side * 0.13, 1.60, -0.005))
		_make_part(self, "EyeLeft" if side < 0.0 else "EyeRight", eye_mesh, eye_white, Vector3(side * 0.045, 1.625, -0.151))
		_make_part(self, "PupilLeft" if side < 0.0 else "PupilRight", pupil_mesh, pupil, Vector3(side * 0.045, 1.625, -0.167))
		var brow_mesh := BoxMesh.new()
		brow_mesh.size = Vector3(0.052, 0.012, 0.014)
		var brow := _make_part(self, "BrowLeft" if side < 0.0 else "BrowRight", brow_mesh, hair, Vector3(side * 0.045, 1.658, -0.15))
		brow.rotation.z = deg_to_rad(side * -5.0)
	_make_part(self, "Nose", _capsule(0.018, 0.055), skin, Vector3(0.0, 1.585, -0.166))
	var mouth_mesh := BoxMesh.new()
	mouth_mesh.size = Vector3(0.035, 0.006, 0.008)
	_make_part(self, "Mouth", mouth_mesh, dark, Vector3(0.0, 1.548, -0.157))
	var fringe_mesh := BoxMesh.new()
	fringe_mesh.size = Vector3(0.18, 0.045, 0.06)
	_make_part(self, "HairFringe", fringe_mesh, hair, Vector3(0.0, 1.685, -0.155))

	# Jaqueta de sobrevivente: gola, zíper, bolsos e alças da mochila.
	var trim := _material(Color(0.16, 0.19, 0.13))
	var metal := _material(Color(0.34, 0.35, 0.31), 0.48)
	var collar := _make_part(self, "JacketCollar", _capsule(0.105, 0.09), trim, Vector3(0.0, 1.405, -0.015))
	collar.rotation.x = deg_to_rad(90.0)
	var zipper_mesh := BoxMesh.new()
	zipper_mesh.size = Vector3(0.012, 0.34, 0.012)
	_make_part(self, "JacketZipper", zipper_mesh, metal, Vector3(0.0, 1.12, -0.246))
	var pocket_mesh := BoxMesh.new()
	pocket_mesh.size = Vector3(0.105, 0.12, 0.025)
	_make_part(self, "ChestPocketLeft", pocket_mesh, trim, Vector3(-0.145, 1.22, -0.235))
	_make_part(self, "ChestPocketRight", pocket_mesh, trim, Vector3(0.145, 1.22, -0.235))
	var pocket_flap_mesh := BoxMesh.new()
	pocket_flap_mesh.size = Vector3(0.11, 0.025, 0.03)
	_make_part(self, "ChestPocketFlapLeft", pocket_flap_mesh, olive, Vector3(-0.145, 1.285, -0.238))
	_make_part(self, "ChestPocketFlapRight", pocket_flap_mesh, olive, Vector3(0.145, 1.285, -0.238))
	var strap_left := _make_part(self, "BackpackStrapLeft", _capsule(0.035, 0.42), backpack_mat, Vector3(-0.19, 1.27, -0.205))
	var strap_right := _make_part(self, "BackpackStrapRight", _capsule(0.035, 0.42), backpack_mat, Vector3(0.19, 1.27, -0.205))
	strap_left.rotation.z = deg_to_rad(-10.0)
	strap_right.rotation.z = deg_to_rad(10.0)

	# Mochila com tampa e bolsos laterais, mantendo o volume principal existente.
	var flap_mesh := BoxMesh.new()
	flap_mesh.size = Vector3(0.30, 0.075, 0.18)
	_make_part(self, "BackpackTopFlap", flap_mesh, trim, Vector3(0.0, 1.405, 0.205))
	var side_pocket_mesh := BoxMesh.new()
	side_pocket_mesh.size = Vector3(0.085, 0.22, 0.12)
	_make_part(self, "BackpackSidePocketLeft", side_pocket_mesh, trim, Vector3(-0.19, 1.12, 0.205))
	_make_part(self, "BackpackSidePocketRight", side_pocket_mesh, trim, Vector3(0.19, 1.12, 0.205))

	# Equipamento externo voltado para a câmera de terceira pessoa.
	var backpack_trim := _material(Color(0.075, 0.09, 0.07))
	var rear_strap_mesh := BoxMesh.new()
	rear_strap_mesh.size = Vector3(0.045, 0.36, 0.025)
	_make_part(self, "BackpackRearStrapLeft", rear_strap_mesh, backpack_trim, Vector3(-0.09, 1.16, 0.292))
	_make_part(self, "BackpackRearStrapRight", rear_strap_mesh, backpack_trim, Vector3(0.09, 1.16, 0.292))
	var rear_band_mesh := BoxMesh.new()
	rear_band_mesh.size = Vector3(0.34, 0.045, 0.025)
	_make_part(self, "BackpackCompressionBand", rear_band_mesh, backpack_trim, Vector3(0.0, 1.16, 0.30))
	var rear_buckle_mesh := BoxMesh.new()
	rear_buckle_mesh.size = Vector3(0.055, 0.05, 0.018)
	_make_part(self, "BackpackRearBuckle", rear_buckle_mesh, metal, Vector3(0.0, 1.16, 0.319))
	var bedroll_mesh := CylinderMesh.new()
	bedroll_mesh.top_radius = 0.065
	bedroll_mesh.bottom_radius = 0.065
	bedroll_mesh.height = 0.38
	bedroll_mesh.radial_segments = 10
	var bedroll := _make_part(self, "BackpackBedroll", bedroll_mesh, trim, Vector3(0.0, 1.43, 0.235))
	bedroll.rotation.z = PI * 0.5

	# Cinto, joelheiras e acabamento das botas.
	var belt_mesh := BoxMesh.new()
	belt_mesh.size = Vector3(0.34, 0.055, 0.22)
	_make_part(self, "Belt", belt_mesh, dark, Vector3(0.0, 0.785, -0.015))
	var buckle_mesh := BoxMesh.new()
	buckle_mesh.size = Vector3(0.055, 0.045, 0.018)
	_make_part(self, "BeltBuckle", buckle_mesh, metal, Vector3(0.0, 0.785, -0.132))
	var knee_mesh := BoxMesh.new()
	knee_mesh.size = Vector3(0.13, 0.13, 0.045)
	_make_part(left_leg, "KneePad", knee_mesh, dark, Vector3(0.0, -0.20, -0.095))
	_make_part(right_leg, "KneePad", knee_mesh, dark, Vector3(0.0, -0.20, -0.095))
	var toe_mesh := BoxMesh.new()
	toe_mesh.size = Vector3(0.17, 0.075, 0.09)
	_make_part(left_leg, "BootToe", toe_mesh, trim, Vector3(0.0, -0.505, -0.17))
	_make_part(right_leg, "BootToe", toe_mesh, trim, Vector3(0.0, -0.505, -0.17))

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
