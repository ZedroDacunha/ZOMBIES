## Normaliza uma cena importada sem modificar seus recursos de origem.
class_name PlayerModelAdapter
extends RefCounted

static func find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	var found: Array[Node] = root.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

static func has_required_bones(skeleton: Skeleton3D) -> bool:
	if skeleton == null:
		return false
	for bone: String in ["Root", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
		"LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm",
		"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand",
		"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
		"LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
		if skeleton.find_bone(bone) < 0:
			return false
	return true

## AABB das superfícies em repouso, nas coordenadas do nó de apresentação.
static func mesh_bounds(root: Node, reference: Node3D) -> AABB:
	var bounds := AABB()
	var initialized: bool = false
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	var inverse: Transform3D = reference.global_transform.affine_inverse()
	for node: Node in meshes:
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var box: AABB = (inverse * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(box) if initialized else box
		initialized = true
	return bounds

static func normalize_model(space: Node3D, reference: Node3D, height: float, yaw: float) -> bool:
	space.rotation.y = yaw
	var bounds: AABB = mesh_bounds(space, reference)
	if bounds.size.y < 0.001:
		return false
	space.scale *= height / bounds.size.y
	bounds = mesh_bounds(space, reference)
	space.position.y -= bounds.position.y
	return true

## Os offsets são medidos em metros no espaço do personagem.
static func align_sockets(skeleton: Skeleton3D, reference: Node3D) -> void:
	var offsets: Dictionary = {
		"RightHandSocket": ["RightHand", Vector3(0, -0.06, -0.02)],
		"LeftHandSocket": ["LeftHand", Vector3(0, -0.06, -0.02)],
		"BackpackSocket": ["UpperChest", Vector3(0, -0.10, 0.14)],
		"WatchSocket": ["LeftLowerArm", Vector3(0, -0.22, -0.035)],
		"EyeAnchor": ["Head", Vector3(0, 0.11, -0.10)],
	}
	for socket: String in offsets:
		var spec: Array = offsets[socket]
		var index: int = skeleton.find_bone(str(spec[0]))
		var marker := skeleton.find_child(socket, true, false) as Marker3D
		if index < 0 or marker == null:
			continue
		var bone_world: Transform3D = skeleton.global_transform * skeleton.get_bone_global_rest(index)
		var origin: Vector3 = reference.to_local(bone_world.origin)
		var target: Vector3 = origin + (spec[1] as Vector3)
		if socket == "EyeAnchor":
			target.y = 1.66
		marker.position = bone_world.affine_inverse() * reference.to_global(target)

## Overrides por superfície mantêm os materiais importados intactos.
static func apply_materials(root: Node) -> void:
	var cache: Dictionary = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if not cache.has(source):
				cache[source] = _adjust_material(source)
			mesh.set_surface_override_material(surface, cache[source] as Material)

static func _adjust_material(source: StandardMaterial3D) -> StandardMaterial3D:
	var material := source.duplicate() as StandardMaterial3D
	var label: String = source.resource_name.to_lower()
	var hair: bool = label.contains("hair") or label.contains("cabelo") or label.contains("lash")
	if not hair:
		material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	elif material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.5
	material.cull_mode = BaseMaterial3D.CULL_BACK
	if label.contains("skin") or label.contains("pele") or label.contains("face"):
		material.roughness = 0.57
	elif label.contains("boot") or label.contains("leather") or label.contains("metal") or label.contains("couro") or label.contains("ferragem"):
		material.roughness = 0.56
	else:
		material.roughness = 0.90
		material.metallic = 0.0
	return material
