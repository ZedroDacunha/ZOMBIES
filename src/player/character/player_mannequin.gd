## Malha provisória em peças presas aos ossos do esqueleto.
class_name PlayerMannequin
extends RefCounted

static func build(skeleton: Skeleton3D) -> void:
	var skin := _material(Color(0.62, 0.43, 0.31))
	var jacket := _material(Color(0.24, 0.28, 0.16))
	var denim := _material(Color(0.12, 0.17, 0.23))
	var boots := _material(Color(0.09, 0.075, 0.06))
	var hair := _material(Color(0.075, 0.052, 0.035))
	var pack := _material(Color(0.19, 0.22, 0.14))
	_ellipsoid(skeleton, "Hips", Vector3(0, 0.01, 0), Vector3(0.32, 0.23, 0.22), denim)
	_ellipsoid(skeleton, "Spine", Vector3(0, 0.04, 0), Vector3(0.29, 0.28, 0.19), jacket)
	_ellipsoid(skeleton, "Chest", Vector3(0, 0.04, 0), Vector3(0.39, 0.27, 0.23), jacket)
	_ellipsoid(skeleton, "UpperChest", Vector3(0, 0.01, 0), Vector3(0.41, 0.15, 0.22), jacket)
	_ellipsoid(skeleton, "Neck", Vector3(0, 0.025, 0), Vector3(0.12, 0.15, 0.12), skin)
	_ellipsoid(skeleton, "Head", Vector3(0, 0.105, -0.01), Vector3(0.165, 0.23, 0.19), skin)
	_ellipsoid(skeleton, "Head", Vector3(0, 0.175, 0.005), Vector3(0.17, 0.11, 0.19), hair)
	_ellipsoid(skeleton, "Head", Vector3(0, 0.095, -0.105), Vector3(0.04, 0.065, 0.05), skin)
	_ellipsoid(skeleton, "UpperChest", Vector3(0, -0.10, 0.15), Vector3(0.32, 0.43, 0.17), pack)
	for side: String in ["Left", "Right"]:
		var s: float = -1.0 if side == "Left" else 1.0
		_ellipsoid(skeleton, "Head", Vector3(s * 0.081, 0.105, 0), Vector3(0.035, 0.075, 0.045), skin)
		_ellipsoid(skeleton, "Head", Vector3(s * 0.035, 0.117, -0.095), Vector3(0.031, 0.015, 0.014), hair)
		_ellipsoid(skeleton, side + "UpperArm", Vector3(s * 0.025, -0.14, 0), Vector3(0.13, 0.34, 0.15), jacket)
		_ellipsoid(skeleton, side + "LowerArm", Vector3(s * 0.01, -0.12, 0), Vector3(0.105, 0.29, 0.12), jacket)
		_ellipsoid(skeleton, side + "Hand", Vector3(0, -0.065, 0), Vector3(0.085, 0.17, 0.055), skin)
		_ellipsoid(skeleton, side + "UpperLeg", Vector3(0, -0.20, 0), Vector3(0.175, 0.48, 0.21), denim)
		_ellipsoid(skeleton, side + "LowerLeg", Vector3(0, -0.19, 0), Vector3(0.125, 0.43, 0.145), denim)
		_ellipsoid(skeleton, side + "Foot", Vector3(0, -0.015, -0.065), Vector3(0.115, 0.13, 0.27), boots)
		var sole := BoxMesh.new()
		sole.size = Vector3(0.115, 0.025, 0.27)
		_part(skeleton, side + "Foot", sole, Vector3(0, -0.0725, -0.065), boots)

static func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.86
	return mat

static func _ellipsoid(skeleton: Skeleton3D, bone: String, offset: Vector3,
		size: Vector3, material: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 12
	sphere.rings = 8
	var part := _part(skeleton, bone, sphere, offset, material)
	part.scale = size

static func _part(skeleton: Skeleton3D, bone: String, mesh: PrimitiveMesh,
		offset: Vector3, material: Material) -> MeshInstance3D:
	var attachment := skeleton.get_node_or_null(NodePath("Visual_" + bone)) as BoneAttachment3D
	if attachment == null:
		attachment = BoneAttachment3D.new()
		attachment.name = "Visual_" + bone
		skeleton.add_child(attachment)
		attachment.bone_name = bone
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = offset
	part.material_override = material
	attachment.add_child(part)
	return part
