## Valida o GLB importado e recria o BoneMap a partir dos nomes reais.
## Godot --headless -s tools/map_player_base.gd -- --save
extends SceneTree

func _initialize() -> void:
	var scene := load("res://assets/characters/player_base.glb") as PackedScene
	if scene == null:
		push_error("Não foi possível carregar o GLB importado.")
		quit(1)
		return
	var model: Node = scene.instantiate()
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if skeletons.size() != 1:
		push_error("Esperado exatamente um esqueleto, encontrados %d." % skeletons.size())
		model.free()
		quit(1)
		return
	var skeleton := skeletons[0] as Skeleton3D
	var profile := SkeletonProfileHumanoid.new()
	var mapping := BoneMap.new()
	mapping.profile = profile
	var missing := PackedStringArray()
	for i: int in profile.bone_size:
		var name: StringName = profile.get_bone_name(i)
		if skeleton.find_bone(str(name)) < 0:
			missing.append(str(name))
		else:
			mapping.set_skeleton_bone_name(name, name)
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	var skinned: int = 0
	for node: Node in meshes:
		if (node as MeshInstance3D).skin != null:
			skinned += 1
	print("Ossos: ", skeleton.get_bone_count(), "; malhas: ", meshes.size(), "; com skin: ", skinned, "; ausentes: ", missing)
	var result: Error = OK
	if missing.is_empty() and skinned == meshes.size() and not meshes.is_empty():
		if "--save" in OS.get_cmdline_user_args():
			result = ResourceSaver.save(mapping, "res://src/player/character/humanoid_bone_map.tres")
	else:
		result = ERR_INVALID_DATA
	model.free()
	quit(0 if result == OK else 1)
