extends "res://addons/gut/test.gd"

const ModelAdapter = preload("res://src/player/character/player_model_adapter.gd")
const SkeletonFactory = preload("res://src/player/character/player_skeleton_factory.gd")

func test_bone_map_template_uses_humanoid_profile() -> void:
	var mapping := load("res://src/player/character/humanoid_bone_map.tres") as BoneMap
	assert_not_null(mapping)
	if mapping != null:
		assert_true(mapping.profile is SkeletonProfileHumanoid)

func test_profile_and_sockets() -> void:
	var visual := PlayerVisual.new()
	add_child(visual)
	var skeleton: Skeleton3D = visual.skeleton
	assert_not_null(skeleton)
	var profile := SkeletonProfileHumanoid.new()
	for i: int in profile.bone_size:
		assert_true(skeleton.find_bone(str(profile.get_bone_name(i))) >= 0)
	for socket: String in ["RightHandSocket", "LeftHandSocket", "BackpackSocket", "WatchSocket", "EyeAnchor"]:
		assert_not_null(skeleton.find_child(socket, true, false))
	visual.free()

func test_rest_height_and_feet() -> void:
	var visual := PlayerVisual.new()
	add_child(visual)
	var skeleton: Skeleton3D = visual.skeleton
	var hips: int = skeleton.find_bone("Hips")
	assert_almost_eq(skeleton.get_bone_global_rest(hips).origin.y, 0.96, 0.01)
	for side: String in ["Left", "Right"]:
		var foot: int = skeleton.find_bone(side + "Foot")
		assert_almost_eq(skeleton.get_bone_global_rest(foot).origin.y - 0.085, 0.0, 0.01)
		var attachment := skeleton.get_node("Visual_" + side + "Foot") as BoneAttachment3D
		var lowest: float = INF
		for node: Node in attachment.get_children():
			var mesh := node as MeshInstance3D
			if mesh != null:
				var bounds: AABB = mesh.transform * mesh.get_aabb()
				lowest = minf(lowest, bounds.position.y + 0.085)
		assert_almost_eq(lowest, 0.0, 0.01)
	var eye := skeleton.find_child("EyeAnchor", true, false) as Marker3D
	assert_not_null(eye)
	assert_almost_eq(skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.y + eye.position.y, 1.66, 0.01)
	visual.free()

func test_first_person_preserves_head_shadow() -> void:
	var visual := PlayerVisual.new()
	add_child(visual)
	visual.set_first_person_hidden(true)
	var head := visual.skeleton.get_node("Visual_Head") as BoneAttachment3D
	for node: Node in head.get_children():
		assert_eq((node as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	visual.set_first_person_hidden(false)
	for node: Node in head.get_children():
		assert_eq((node as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	visual.free()

func test_wrapper_uses_imported_character_scene() -> void:
	var wrapper := load("res://src/player/character/player_model.tscn").instantiate() as PlayerVisual
	assert_not_null(wrapper.character_scene)
	add_child(wrapper)
	assert_not_null(wrapper.skeleton)
	assert_true(ModelAdapter.has_required_bones(wrapper.skeleton))
	wrapper.set_procedural_pose_enabled(false)
	assert_false(wrapper._procedural_enabled)
	wrapper.set_procedural_pose_enabled(true)
	assert_true(wrapper._procedural_enabled)
	wrapper.free()

func test_imported_character_mapping_and_first_person_cuts() -> void:
	var mapping := load("res://src/player/character/humanoid_bone_map.tres") as BoneMap
	var wrapper := load("res://src/player/character/player_model.tscn").instantiate() as PlayerVisual
	add_child(wrapper)
	assert_not_null(wrapper.skeleton)
	var profile := mapping.profile
	for i: int in profile.bone_size:
		var name: StringName = profile.get_bone_name(i)
		assert_true(wrapper.skeleton.find_bone(str(mapping.get_skeleton_bone_name(name))) >= 0)
	var meshes: Array[Node] = wrapper.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 0)
	wrapper.set_first_person_hidden(true)
	for node: Node in meshes:
		var mesh := node as MeshInstance3D
		assert_not_null(mesh.skin)
		var label: String = str(mesh.name).to_lower()
		var head_part: bool = false
		for keyword: String in ["head", "hair", "neck", "nose", "eye", "iris", "brow", "ear", "strap", "lip"]:
			head_part = head_part or label.contains(keyword)
		assert_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if head_part else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	wrapper.free()

func test_import_adapter_normalizes_a_synthetic_scene() -> void:
	var source := Node3D.new()
	var skeleton := SkeletonFactory.create_skeleton()
	source.add_child(skeleton)
	skeleton.owner = source
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.7, 3.56, 0.4)
	mesh.mesh = box
	mesh.position.y = 1.78
	source.add_child(mesh)
	mesh.owner = source
	var packed := PackedScene.new()
	assert_eq(packed.pack(source), OK)
	source.free()
	var visual := PlayerVisual.new()
	visual.character_scene = packed
	add_child(visual)
	assert_not_null(visual.skeleton)
	var space := visual.get_node("ModelSpace")
	var bounds: AABB = ModelAdapter.mesh_bounds(space, visual)
	assert_almost_eq(bounds.position.y, 0.0, 0.01)
	assert_almost_eq(bounds.size.y, 1.78, 0.01)
	assert_not_null(visual.skeleton.find_child("EyeAnchor", true, false))
	visual.free()
