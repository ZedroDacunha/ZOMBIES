## Conversor geométrico comum para paredes ortogonais.
## Convenção: u acompanha a parede, y é altura absoluta e n aponta para fora.
## Os BoxMesh são centrados em seus bounds; a conversão para mundo é centralizada aqui.
class_name HouseWallGeometry
extends RefCounted

static func wall_axis(wall: Dictionary) -> int:
	return int(wall.get("axis", 0))

static func wall_thickness(wall: Dictionary) -> float:
	var wall_type: String = str(wall.get("type", ""))
	if wall_type == "partition":
		return 0.15
	if wall_type in ["facade", "rear", "left", "right"]:
		return 0.20
	return 0.20

## As paredes laterais terminam nas faces internas da fachada e dos fundos.
## Assim, as faces de canto pertencem a um único sólido.
static func wall_span(wall: Dictionary, walls: Array) -> Vector2:
	var start: float = u_start(wall)
	var finish: float = start + u_length(wall)
	if str(wall.get("type", "")) not in ["left", "right"]:
		return Vector2(start, finish)
	for other: Dictionary in walls:
		var kind: String = str(other.get("type", ""))
		if kind not in ["facade", "rear"] or wall_axis(other) != 0:
			continue
		var side_x: float = float(wall.get("x", 0.0))
		var other_x: float = float(other.get("x", 0.0))
		var other_end: float = other_x + float(other.get("width", 0.0))
		if side_x < other_x - 0.001 or side_x > other_end + 0.001:
			continue
		var plane: float = wall_plane(other)
		var half: float = wall_thickness(other) * 0.5
		if kind == "facade":
			start = maxf(start, plane + half)
		else:
			finish = minf(finish, plane - half)
	return Vector2(start, maxf(start, finish))

static func wall_plane(wall: Dictionary) -> float:
	if wall_axis(wall) == 0:
		return float(wall.get("z", 0.0)) + float(wall.get("depth", 0.2)) * 0.5
	return float(wall.get("x", 0.0)) + float(wall.get("width", 0.2)) * 0.5

static func outward_sign(wall: Dictionary) -> float:
	var wall_type: String = str(wall.get("type", ""))
	if wall_type in ["facade", "left"]:
		return -1.0
	if wall_type in ["rear", "right"]:
		return 1.0
	# Divisórias internas usam uma orientação determinística; a abertura continua
	# independente do lado visual escolhido.
	return 1.0

static func outward_normal(wall: Dictionary) -> Vector3:
	var sign_value: float = outward_sign(wall)
	if wall_axis(wall) == 0:
		return Vector3(0.0, 0.0, sign_value)
	return Vector3(sign_value, 0.0, 0.0)

static func u_direction(wall: Dictionary) -> Vector3:
	return Vector3.RIGHT if wall_axis(wall) == 0 else Vector3.BACK

static func local_u_sign(wall: Dictionary) -> float:
	# local Z aponta para dentro (-n), mantendo uma base direita em qualquer fachada.
	return -outward_sign(wall) if wall_axis(wall) == 0 else outward_sign(wall)

static func local_yaw(wall: Dictionary) -> float:
	if wall_axis(wall) == 0:
		return 0.0 if outward_sign(wall) < 0.0 else PI
	return -PI * 0.5 if outward_sign(wall) > 0.0 else PI * 0.5

static func u_start(wall: Dictionary) -> float:
	return float(wall.get("x", 0.0)) if wall_axis(wall) == 0 else float(wall.get("z", 0.0))

static func u_length(wall: Dictionary) -> float:
	return float(wall.get("width", 1.0)) if wall_axis(wall) == 0 else float(wall.get("depth", 1.0))

static func to_world(wall: Dictionary, u: float, y: float, n: float) -> Vector3:
	var plane: float = wall_plane(wall)
	var signed_n: float = outward_sign(wall) * n
	if wall_axis(wall) == 0:
		return Vector3(u, y, plane + signed_n)
	return Vector3(plane + signed_n, y, u)

static func orient_node(node: Node3D, wall: Dictionary, u_origin: float, y_origin: float, n_origin: float) -> void:
	node.position = to_world(wall, u_origin, y_origin, n_origin)
	node.rotation.y = local_yaw(wall)

static func place_box_from_bounds(
	parent: Node3D,
	node_name: String,
	wall: Dictionary,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	n_min: float,
	n_max: float,
	material: Material,
	with_collision: bool = false,
	metric_uv: bool = false,
	face_materials: Array = []
) -> MeshInstance3D:
	if u_max - u_min <= 0.001 or y_max - y_min <= 0.001 or n_max - n_min <= 0.001:
		return null
	var center_u: float = (u_min + u_max) * 0.5
	var center_y: float = (y_min + y_max) * 0.5
	var center_n: float = (n_min + n_max) * 0.5
	var center: Vector3 = to_world(wall, center_u, center_y, center_n)
	var size: Vector3 = _box_size(wall, u_max - u_min, y_max - y_min, n_max - n_min)

	var instance := MeshInstance3D.new()
	instance.name = node_name
	if metric_uv and face_materials.size() == 6:
		# As faces de fechamento pertencem à mesma alvenaria da face interna.
		var masonry_faces: Array = face_materials.duplicate()
		for face_index: int in range(2, 6):
			masonry_faces[face_index] = face_materials[1]
		instance.mesh = _create_metric_box_mesh_with_face_materials(
			wall, u_min, u_max, y_min, y_max, n_min, n_max, center, masonry_faces
		)
	elif metric_uv:
		instance.mesh = _create_metric_box_mesh(wall, u_min, u_max, y_min, y_max, n_min, n_max, center)
	else:
		var box := BoxMesh.new()
		box.size = size
		instance.mesh = box
	instance.position = center
	instance.material_override = material if not (metric_uv and face_materials.size() == 6) else null
	_set_bounds_metadata(instance, wall, u_min, u_max, y_min, y_max, n_min, n_max)
	parent.add_child(instance)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = "%sCollision" % node_name
		body.position = center
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)
	return instance

static func place_local_box_from_bounds(
	parent: Node3D,
	node_name: String,
	wall: Dictionary,
	u_origin: float,
	y_origin: float,
	n_origin: float,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	n_min: float,
	n_max: float,
	material: Material,
	with_collision: bool = false
) -> MeshInstance3D:
	if u_max - u_min <= 0.001 or y_max - y_min <= 0.001 or n_max - n_min <= 0.001:
		return null
	var center_u: float = (u_min + u_max) * 0.5
	var center_y: float = (y_min + y_max) * 0.5
	var center_n: float = (n_min + n_max) * 0.5
	# O pai tem local X=u, Y=altura e Z apontando para dentro (-n).
	var local_position := Vector3(
		local_u_sign(wall) * (center_u - u_origin),
		center_y - y_origin,
		-(center_n - n_origin)
	)
	var size := Vector3(u_max - u_min, y_max - y_min, n_max - n_min)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.position = local_position
	instance.material_override = material
	_set_bounds_metadata(instance, wall, u_min, u_max, y_min, y_max, n_min, n_max)
	parent.add_child(instance)

	if with_collision:
		var body := AnimatableBody3D.new()
		body.name = "%sCollision" % node_name
		body.sync_to_physics = true
		body.position = local_position
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)
	return instance

static func _box_size(wall: Dictionary, width_u: float, height: float, depth_n: float) -> Vector3:
	if wall_axis(wall) == 0:
		return Vector3(width_u, height, depth_n)
	return Vector3(depth_n, height, width_u)

static func _set_bounds_metadata(
	node: Node,
	wall: Dictionary,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	n_min: float,
	n_max: float
) -> void:
	node.set_meta("wall_type", str(wall.get("type", "")))
	node.set_meta("wall_axis", wall_axis(wall))
	node.set_meta("wall_u_min", u_min)
	node.set_meta("wall_u_max", u_max)
	node.set_meta("wall_y_min", y_min)
	node.set_meta("wall_y_max", y_max)
	node.set_meta("wall_n_min", n_min)
	node.set_meta("wall_n_max", n_max)

static func _create_metric_box_mesh_with_face_materials(
	wall: Dictionary,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	n_min: float,
	n_max: float,
	center: Vector3,
	face_materials: Array
) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var outward: Vector3 = outward_normal(wall)
	var u_normal: Vector3 = u_direction(wall)

	_append_metric_face(
		mesh, wall, center,
		[to_world(wall, u_min, y_min, n_max), to_world(wall, u_max, y_min, n_max), to_world(wall, u_max, y_max, n_max), to_world(wall, u_min, y_max, n_max)],
		[Vector2(u_min, y_min), Vector2(u_max, y_min), Vector2(u_max, y_max), Vector2(u_min, y_max)],
		outward, face_materials[0] as Material
	)
	_append_metric_face(
		mesh, wall, center,
		[to_world(wall, u_min, y_min, n_min), to_world(wall, u_max, y_min, n_min), to_world(wall, u_max, y_max, n_min), to_world(wall, u_min, y_max, n_min)],
		[Vector2(u_min, y_min), Vector2(u_max, y_min), Vector2(u_max, y_max), Vector2(u_min, y_max)],
		-outward, face_materials[1] as Material
	)
	_append_metric_face(
		mesh, wall, center,
		[to_world(wall, u_min, y_min, n_min), to_world(wall, u_min, y_min, n_max), to_world(wall, u_min, y_max, n_max), to_world(wall, u_min, y_max, n_min)],
		[Vector2(n_min, y_min), Vector2(n_max, y_min), Vector2(n_max, y_max), Vector2(n_min, y_max)],
		-u_normal, face_materials[2] as Material
	)
	_append_metric_face(
		mesh, wall, center,
		[to_world(wall, u_max, y_min, n_min), to_world(wall, u_max, y_min, n_max), to_world(wall, u_max, y_max, n_max), to_world(wall, u_max, y_max, n_min)],
		[Vector2(n_min, y_min), Vector2(n_max, y_min), Vector2(n_max, y_max), Vector2(n_min, y_max)],
		u_normal, face_materials[3] as Material
	)
	_append_metric_face(
		mesh, wall, center,
		[to_world(wall, u_min, y_min, n_min), to_world(wall, u_max, y_min, n_min), to_world(wall, u_max, y_min, n_max), to_world(wall, u_min, y_min, n_max)],
		[Vector2(u_min, n_min), Vector2(u_max, n_min), Vector2(u_max, n_max), Vector2(u_min, n_max)],
		Vector3.DOWN, face_materials[4] as Material
	)
	_append_metric_face(
		mesh, wall, center,
		[to_world(wall, u_min, y_max, n_min), to_world(wall, u_max, y_max, n_min), to_world(wall, u_max, y_max, n_max), to_world(wall, u_min, y_max, n_max)],
		[Vector2(u_min, n_min), Vector2(u_max, n_min), Vector2(u_max, n_max), Vector2(u_min, n_max)],
		Vector3.UP, face_materials[5] as Material
	)
	return mesh


static func _append_metric_face(
	mesh: ArrayMesh,
	wall: Dictionary,
	center: Vector3,
	points: Array[Vector3],
	uvs: Array[Vector2],
	desired_normal: Vector3,
	material: Material
) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_metric_quad(surface, wall, center, points, uvs, desired_normal)
	var face_mesh: ArrayMesh = surface.commit()
	if face_mesh == null or face_mesh.get_surface_count() == 0:
		return
	var surface_index: int = mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, face_mesh.surface_get_arrays(0))
	mesh.surface_set_material(surface_index, material)


static func _create_metric_box_mesh(
	wall: Dictionary,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	n_min: float,
	n_max: float,
	center: Vector3
) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outward: Vector3 = outward_normal(wall)
	var u_normal: Vector3 = u_direction(wall)

	_append_metric_quad(surface, wall, center,
		[to_world(wall, u_min, y_min, n_max), to_world(wall, u_max, y_min, n_max), to_world(wall, u_max, y_max, n_max), to_world(wall, u_min, y_max, n_max)],
		[Vector2(u_min, y_min), Vector2(u_max, y_min), Vector2(u_max, y_max), Vector2(u_min, y_max)], outward)
	_append_metric_quad(surface, wall, center,
		[to_world(wall, u_min, y_min, n_min), to_world(wall, u_max, y_min, n_min), to_world(wall, u_max, y_max, n_min), to_world(wall, u_min, y_max, n_min)],
		[Vector2(u_min, y_min), Vector2(u_max, y_min), Vector2(u_max, y_max), Vector2(u_min, y_max)], -outward)
	_append_metric_quad(surface, wall, center,
		[to_world(wall, u_min, y_min, n_min), to_world(wall, u_min, y_min, n_max), to_world(wall, u_min, y_max, n_max), to_world(wall, u_min, y_max, n_min)],
		[Vector2(n_min, y_min), Vector2(n_max, y_min), Vector2(n_max, y_max), Vector2(n_min, y_max)], -u_normal)
	_append_metric_quad(surface, wall, center,
		[to_world(wall, u_max, y_min, n_min), to_world(wall, u_max, y_min, n_max), to_world(wall, u_max, y_max, n_max), to_world(wall, u_max, y_max, n_min)],
		[Vector2(n_min, y_min), Vector2(n_max, y_min), Vector2(n_max, y_max), Vector2(n_min, y_max)], u_normal)
	_append_metric_quad(surface, wall, center,
		[to_world(wall, u_min, y_min, n_min), to_world(wall, u_max, y_min, n_min), to_world(wall, u_max, y_min, n_max), to_world(wall, u_min, y_min, n_max)],
		[Vector2(u_min, n_min), Vector2(u_max, n_min), Vector2(u_max, n_max), Vector2(u_min, n_max)], Vector3.DOWN)
	_append_metric_quad(surface, wall, center,
		[to_world(wall, u_min, y_max, n_min), to_world(wall, u_max, y_max, n_min), to_world(wall, u_max, y_max, n_max), to_world(wall, u_min, y_max, n_max)],
		[Vector2(u_min, n_min), Vector2(u_max, n_min), Vector2(u_max, n_max), Vector2(u_min, n_max)], Vector3.UP)
	return surface.commit()

static func _append_metric_quad(
	surface: SurfaceTool,
	_wall: Dictionary,
	center: Vector3,
	points: Array[Vector3],
	uvs: Array[Vector2],
	desired_normal: Vector3
) -> void:
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	var geometric_normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	# Godot considera a ordem horária como a face frontal.
	if geometric_normal.dot(desired_normal) > 0.0:
		order = [0, 3, 2, 0, 2, 1]
	for point_index: int in order:
		surface.set_normal(desired_normal)
		surface.set_uv(uvs[point_index])
		surface.add_vertex(points[point_index] - center)


static func add_collision_from_bounds(
	parent: Node3D,
	node_name: String,
	wall: Dictionary,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	n_min: float,
	n_max: float,
	collision_layer: int = 1,
	collision_mask: int = 1
) -> StaticBody3D:
	if u_max - u_min <= 0.001 or y_max - y_min <= 0.001 or n_max - n_min <= 0.001:
		return null
	var center_u: float = (u_min + u_max) * 0.5
	var center_y: float = (y_min + y_max) * 0.5
	var center_n: float = (n_min + n_max) * 0.5
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = collision_layer
	body.collision_mask = collision_mask
	body.position = to_world(wall, center_u, center_y, center_n)
	var shape := BoxShape3D.new()
	shape.size = _box_size(wall, u_max - u_min, y_max - y_min, n_max - n_min)
	var collision := CollisionShape3D.new()
	collision.name = "%sShape" % node_name
	collision.shape = shape
	body.add_child(collision)
	_set_bounds_metadata(body, wall, u_min, u_max, y_min, y_max, n_min, n_max)
	parent.add_child(body)
	return body
