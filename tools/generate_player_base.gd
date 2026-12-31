## Gera o humanoide original. Execute com Godot --headless -s tools/generate_player_base.gd.
extends SceneTree

const Factory = preload("res://src/player/character/player_skeleton_factory.gd")
var skeleton: Skeleton3D
var skin: Skin
var materials: Dictionary = {}

func _initialize() -> void:
	var root_node := Node3D.new()
	root_node.name = "PlayerBase"
	root.add_child(root_node)
	skeleton = Factory.create_skeleton()
	root_node.add_child(skeleton)
	skeleton.owner = root_node
	for child: Node in skeleton.get_children():
		child.free()
	skin = Skin.new()
	for i: int in skeleton.get_bone_count():
		skin.add_bind(i, skeleton.get_bone_global_rest(i).affine_inverse())
	_make_material("Pele", Color(0.64, 0.43, 0.31), 0.57)
	_make_material("Jaqueta", Color(0.24, 0.29, 0.16), 0.88)
	_make_material("Jeans", Color(0.12, 0.17, 0.24), 0.92)
	_make_material("Couro", Color(0.14, 0.09, 0.055), 0.58)
	_make_material("Cabelo", Color(0.065, 0.044, 0.028), 0.85)
	_make_material("Mochila", Color(0.19, 0.23, 0.14), 0.91)
	_make_material("Ferragem", Color(0.32, 0.33, 0.30), 0.52, 0.65)
	_make_material("Olhos", Color(0.72, 0.66, 0.55), 0.42)
	_make_material("Labios", Color(0.43, 0.24, 0.19), 0.65)
	_loft("PantsWaist", "Jeans", [
		[0.83, 0, 0, 0.13, 0.08], [0.89, 0, 0.005, 0.17, 0.115],
		[0.96, 0, 0, 0.16, 0.11], [1.01, 0, 0, 0.145, 0.10]], [["Hips", 0.96]])
	_loft("JacketTorso", "Jaqueta", [
		[0.98, 0, 0, 0.155, 0.11], [1.03, 0, 0, 0.16, 0.11],
		[1.13, 0, 0, 0.15, 0.105], [1.25, 0, 0, 0.18, 0.12],
		[1.36, 0, 0, 0.205, 0.125], [1.42, 0, 0, 0.205, 0.105],
		[1.46, 0, 0, 0.11, 0.075], [1.47, 0, 0, 0.067, 0.063]],
		[["Hips", 0.99], ["Spine", 1.12], ["Chest", 1.30], ["UpperChest", 1.43]])
	_ribbon("Zipper", [Vector3(0, 1.00, -0.11), Vector3(0, 1.13, -0.105),
		Vector3(0, 1.25, -0.12), Vector3(0, 1.36, -0.125), Vector3(0, 1.42, -0.105),
		Vector3(0, 1.46, -0.08)], 0.008, "UpperChest", "Ferragem")
	_loft("Neck", "Pele", [[1.43, 0, 0, 0.064, 0.06], [1.51, 0, 0.006, 0.052, 0.052],
		[1.57, 0, 0.005, 0.055, 0.055]], [["Neck", 1.5]])
	_loft("Head", "Pele", [[1.54, 0, -0.025, 0.042, 0.046], [1.56, 0, -0.025, 0.061, 0.065],
		[1.61, 0, -0.014, 0.073, 0.079], [1.66, 0, -0.01, 0.080, 0.087],
		[1.71, 0, -0.005, 0.078, 0.086], [1.75, 0, 0, 0.063, 0.07],
		[1.77, 0, 0, 0.025, 0.03]], [["Head", 1.65]])
	_loft("Hair", "Cabelo", [[1.698, 0, 0.002, 0.080, 0.086], [1.72, 0, 0.002, 0.085, 0.093],
		[1.75, 0, 0.003, 0.073, 0.08], [1.77, 0, 0.004, 0.046, 0.051],
		[1.78, 0, 0.004, 0.006, 0.007]], [["Head", 1.65]])
	_oval("Head", "Nose", Vector3(0, 1.645, -0.094), Vector3(0.034, 0.057, 0.041), "Pele")
	_oval("Head", "Lip", Vector3(0, 1.603, -0.091), Vector3(0.044, 0.009, 0.009), "Labios")
	for side: String in ["Left", "Right"]:
		var s: float = -1.0 if side == "Left" else 1.0
		_oval("Head", side + "Ear", Vector3(s * 0.083, 1.65, 0), Vector3(0.033, 0.075, 0.045), "Pele")
		_oval("Head", side + "Eye", Vector3(s * 0.034, 1.665, -0.096), Vector3(0.043, 0.020, 0.016), "Olhos")
		_oval("Head", side + "Iris", Vector3(s * 0.034, 1.665, -0.105), Vector3(0.016, 0.016, 0.008), "Cabelo")
		_oval("Head", side + "Brow", Vector3(s * 0.034, 1.686, -0.093), Vector3(0.043, 0.009, 0.012), "Cabelo")
		_loft(side + "Sleeve", "Jaqueta", [[0.87, s * 0.28, -0.015, 0.045, 0.05],
			[0.92, s * 0.28, -0.01, 0.051, 0.057], [1.03, s * 0.275, 0, 0.062, 0.065],
			[1.12, s * 0.26, 0.01, 0.062, 0.066], [1.25, s * 0.245, 0.004, 0.073, 0.078],
			[1.37, s * 0.225, 0, 0.081, 0.084], [1.42, s * 0.205, 0, 0.062, 0.073],
			[1.45, s * 0.18, 0, 0.025, 0.04]], [[side + "LowerArm", 1.00], [side + "UpperArm", 1.32]])
		_oval(side + "Hand", side + "Palm", Vector3(s * 0.28, 0.81, -0.015), Vector3(0.09, 0.16, 0.06), "Pele")
		for finger: int in 4:
			_oval(side + "Hand", side + "Finger%d" % finger, Vector3(s * 0.28, 0.738, -0.047 + finger * 0.022), Vector3(0.023, 0.075, 0.021), "Pele")
		_loft(side + "Trouser", "Jeans", [[0.12, s * 0.095, 0, 0.055, 0.06],
			[0.19, s * 0.095, 0, 0.058, 0.068], [0.34, s * 0.095, 0.01, 0.065, 0.078],
			[0.50, s * 0.095, -0.01, 0.065, 0.075], [0.59, s * 0.095, -0.005, 0.075, 0.087],
			[0.75, s * 0.092, 0, 0.087, 0.105], [0.86, s * 0.085, 0, 0.083, 0.105],
			[0.92, s * 0.075, 0, 0.060, 0.075], [0.95, s * 0.07, 0, 0.045, 0.055]],
			[[side + "LowerLeg", 0.34], [side + "UpperLeg", 0.74]])
		_loft(side + "Boot", "Couro", [[0.022, s * 0.095, -0.065, 0.058, 0.135],
			[0.047, s * 0.095, -0.065, 0.058, 0.132], [0.080, s * 0.095, -0.040, 0.055, 0.105],
			[0.12, s * 0.095, -0.005, 0.051, 0.064], [0.16, s * 0.095, 0, 0.05, 0.055]], [[side + "Foot", 0.08]])
		_loft(side + "Sole", "Couro", [[0.001, s * 0.095, -0.065, 0.056, 0.132],
			[0.008, s * 0.095, -0.065, 0.061, 0.138], [0.026, s * 0.095, -0.065, 0.059, 0.136]], [[side + "Foot", 0.08]])
		_strap(side + "Strap", s)
		_box("Chest", side + "Pocket", Vector3(s * 0.10, 1.27, -0.102), Vector3(0.065, 0.075, 0.016), "Jaqueta")
	_loft("Backpack", "Mochila", [[1.04, 0, 0.17, 0.11, 0.05], [1.08, 0, 0.18, 0.15, 0.08],
		[1.34, 0, 0.18, 0.15, 0.085], [1.43, 0, 0.17, 0.12, 0.065],
		[1.46, 0, 0.16, 0.07, 0.04]], [["UpperChest", 1.35]])
	_box("UpperChest", "BackpackFlap", Vector3(0, 1.42, 0.18), Vector3(0.27, 0.07, 0.16), "Mochila")
	_box("UpperChest", "BackpackBuckle", Vector3(0, 1.33, 0.268), Vector3(0.055, 0.055, 0.018), "Ferragem")
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var result: Error = document.append_from_scene(root_node, state)
	if result == OK:
		result = document.write_to_filesystem(state, "res://assets/characters/player_base.glb")
	print("Exportação GLB: ", error_string(result))
	root_node.queue_free()
	quit(0 if result == OK else 1)

func _make_material(label: String, color: Color, roughness: float, metallic: float = 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	materials[label] = material

func _oval(bone: String, label: String, center: Vector3, size: Vector3, material: String) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 20
	sphere.rings = 12
	_part(bone, label, center, size, material, sphere)

func _box(bone: String, label: String, center: Vector3, size: Vector3, material: String) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_part(bone, label, center, size, material, box)

## Faixa da mochila acompanha a superfície do ombro.
func _strap(label: String, side: float) -> void:
	var path: Array[Vector3] = [Vector3(side * 0.12, 1.10, -0.087), Vector3(side * 0.14, 1.25, -0.081),
		Vector3(side * 0.145, 1.36, -0.094), Vector3(side * 0.15, 1.42, -0.075),
		Vector3(side * 0.16, 1.448, 0), Vector3(side * 0.15, 1.42, 0.075),
		Vector3(side * 0.13, 1.37, 0.13)]
	_ribbon(label, path, 0.038, "UpperChest", "Mochila")

func _ribbon(label: String, path: Array[Vector3], width: float, bone_name: String, material: String) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var bone: int = skeleton.find_bone(bone_name)
	for i: int in path.size():
		var tangent: Vector3 = path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var normal: Vector3 = tangent.cross(Vector3.RIGHT).normalized()
		for offset: Vector3 in [Vector3.LEFT * width * 0.5, Vector3.RIGHT * width * 0.5]:
			vertices.append(path[i] + offset + normal * 0.003)
			normals.append(normal)
			joints.append_array(PackedInt32Array([bone, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([1, 0, 0, 0]))
		if i < path.size() - 1:
			var a: int = i * 2
			indices.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	_add_mesh(label, material, arrays)

## Anéis em metros com pesos interpolados nas articulações.
func _loft(label: String, material: String, rings: Array, bones: Array) -> void:
	const SIDES: int = 24
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for r: int in rings.size():
		var ring: Array = rings[r]
		var lo: Array = rings[maxi(r - 1, 0)]
		var hi: Array = rings[mini(r + 1, rings.size() - 1)]
		var y: float = ring[0]
		var upper: int = 0
		while upper < bones.size() - 1 and y > float(bones[upper][1]):
			upper += 1
		var lower: int = maxi(upper - 1, 0)
		var blend: float = 1.0
		if upper != lower:
			blend = clampf((y - float(bones[lower][1])) / (float(bones[upper][1]) - float(bones[lower][1])), 0.0, 1.0)
		var bone_a: int = skeleton.find_bone(str(bones[lower][0]))
		var bone_b: int = skeleton.find_bone(str(bones[upper][0]))
		for j: int in SIDES + 1:
			var angle: float = TAU * float(j) / SIDES
			var c: float = cos(angle)
			var s: float = sin(angle)
			vertices.append(Vector3(float(ring[1]) + c * float(ring[3]), y, float(ring[2]) + s * float(ring[4])))
			var along := Vector3(float(hi[1]) - float(lo[1]) + c * (float(hi[3]) - float(lo[3])),
				float(hi[0]) - float(lo[0]), float(hi[2]) - float(lo[2]) + s * (float(hi[4]) - float(lo[4])))
			var around := Vector3(-s * float(ring[3]), 0, c * float(ring[4]))
			normals.append(along.cross(around).normalized())
			uvs.append(Vector2(float(j) / SIDES, y))
			joints.append_array(PackedInt32Array([bone_a, bone_b, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0 - blend, blend, 0, 0]))
			if r < rings.size() - 1 and j < SIDES:
				var a: int = r * (SIDES + 1) + j
				var b: int = a + SIDES + 1
				indices.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1]))
	# Tampas independentes preservam as normais planas nas extremidades.
	for end: int in [0, rings.size() - 1]:
		var ring: Array = rings[end]
		var normal: Vector3 = Vector3.DOWN if end == 0 else Vector3.UP
		var center: int = vertices.size()
		var original: int = end * (SIDES + 1)
		for j: int in SIDES + 2:
			vertices.append(Vector3(float(ring[1]), float(ring[0]), float(ring[2])) if j == 0 else vertices[original + j - 1])
			normals.append(normal)
			uvs.append(Vector2(vertices[vertices.size() - 1].x, vertices[vertices.size() - 1].z))
			for k: int in 4:
				joints.append(joints[original * 4 + k])
				weights.append(weights[original * 4 + k])
		for j: int in SIDES:
			var a: int = center + 1 + j
			if end == 0:
				indices.append_array(PackedInt32Array([center, a + 1, a]))
			else:
				indices.append_array(PackedInt32Array([center, a, a + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	_add_mesh(label, material, arrays)

## Cada peça recebe pesos de pele no osso correspondente, em coordenadas de repouso.
func _part(bone: String, label: String, center: Vector3, size: Vector3, material: String, primitive: Mesh) -> void:
	var source: Array = primitive.surface_get_arrays(0)
	var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index: int = skeleton.find_bone(bone)
	for i: int in vertices.size():
		vertices[i] = vertices[i] * size + center
		normals[i] = (normals[i] / size).normalized()
		joints.append_array(PackedInt32Array([index, 0, 0, 0]))
		weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	source[Mesh.ARRAY_VERTEX] = vertices
	source[Mesh.ARRAY_NORMAL] = normals
	source[Mesh.ARRAY_BONES] = joints
	source[Mesh.ARRAY_WEIGHTS] = weights
	_add_mesh(label, material, source)

func _add_mesh(label: String, material: String, source: Array) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source)
	mesh.surface_set_material(0, materials[material] as Material)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.skin = skin
	skeleton.get_parent().add_child(instance)
	instance.owner = skeleton.get_parent()
	instance.skeleton = NodePath("../HumanoidSkeleton")
