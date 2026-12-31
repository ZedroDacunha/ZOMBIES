## Esqueleto no espaço de repouso do perfil humanoide do Godot.
class_name PlayerSkeletonFactory
extends RefCounted

static func create_skeleton() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = "HumanoidSkeleton"
	var profile := SkeletonProfileHumanoid.new()
	var positions: Dictionary = _joint_positions()
	for i: int in profile.bone_size:
		var bone: StringName = profile.get_bone_name(i)
		var parent: StringName = profile.get_bone_parent(i)
		var index: int = skeleton.add_bone(str(bone))
		var parent_index: int = skeleton.find_bone(str(parent)) if not parent.is_empty() else -1
		if parent_index >= 0:
			skeleton.set_bone_parent(index, parent_index)
		var origin: Vector3 = positions.get(str(bone), Vector3.ZERO)
		if not positions.has(str(bone)) and parent_index >= 0:
			var side: float = -1.0 if str(bone).begins_with("Left") else 1.0
			origin = positions.get(str(parent), Vector3.ZERO) + Vector3(side * 0.022, -0.012, -0.008)
			positions[str(bone)] = origin
		var parent_origin: Vector3 = positions.get(str(parent), Vector3.ZERO) if parent_index >= 0 else Vector3.ZERO
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, origin - parent_origin))
	skeleton.reset_bone_poses()
	attach_sockets(skeleton)
	return skeleton

static func _joint_positions() -> Dictionary:
	var points: Dictionary = {
		"Root": Vector3.ZERO, "Hips": Vector3(0, 0.96, 0),
		"Spine": Vector3(0, 1.10, 0), "Chest": Vector3(0, 1.29, 0),
		"UpperChest": Vector3(0, 1.42, 0), "Neck": Vector3(0, 1.49, 0),
		"Head": Vector3(0, 1.55, -0.01), "Jaw": Vector3(0, 1.59, -0.07),
	}
	for side: String in ["Left", "Right"]:
		var s: float = -1.0 if side == "Left" else 1.0
		points[side + "Eye"] = Vector3(s * 0.035, 1.66, -0.10)
		points[side + "Shoulder"] = Vector3(s * 0.10, 1.42, 0)
		points[side + "UpperArm"] = Vector3(s * 0.21, 1.42, 0)
		points[side + "LowerArm"] = Vector3(s * 0.26, 1.12, 0.01)
		points[side + "Hand"] = Vector3(s * 0.28, 0.86, -0.015)
		points[side + "UpperLeg"] = Vector3(s * 0.095, 0.94, 0)
		points[side + "LowerLeg"] = Vector3(s * 0.095, 0.51, -0.01)
		points[side + "Foot"] = Vector3(s * 0.095, 0.085, 0)
		points[side + "Toes"] = Vector3(s * 0.095, 0.035, -0.18)
	return points

## Funciona também em um esqueleto importado com os mesmos nomes de ossos.
static func attach_sockets(skeleton: Skeleton3D) -> void:
	var sockets: Dictionary = {
		"RightHandSocket": ["RightHand", Vector3(0, -0.06, -0.02)],
		"LeftHandSocket": ["LeftHand", Vector3(0, -0.06, -0.02)],
		"BackpackSocket": ["UpperChest", Vector3(0, -0.10, 0.14)],
		"WatchSocket": ["LeftLowerArm", Vector3(-0.01, -0.22, -0.035)],
		"EyeAnchor": ["Head", Vector3(0, 0.11, -0.10)],
	}
	for socket_name: String in sockets:
		var spec: Array = sockets[socket_name]
		if skeleton.find_bone(str(spec[0])) < 0 or skeleton.has_node(NodePath(socket_name + "Attachment")):
			continue
		var attachment := BoneAttachment3D.new()
		attachment.name = socket_name + "Attachment"
		skeleton.add_child(attachment)
		attachment.bone_name = str(spec[0])
		var marker := Marker3D.new()
		marker.name = socket_name
		marker.position = spec[1] as Vector3
		attachment.add_child(marker)
