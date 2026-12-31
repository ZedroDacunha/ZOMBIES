## Cobertura estanque com laje interna, telhado cerâmico inclinado e beirais.
## A geometria das telhas é instanciada em MultiMesh para manter o custo baixo.
class_name HouseRoofBuilder
extends RefCounted

const EAVE_OVERHANG: float = 0.55
const TILE_COURSE_STEP: float = 0.32
const TILE_ROW_STEP: float = 0.42
const TILE_LENGTH: float = 0.50
const TILE_RADIUS: float = 0.18

func build(
	root: Node3D,
	plan: HousePlan,
	tile_material: StandardMaterial3D,
	underlay_material: StandardMaterial3D,
	ceiling_material: StandardMaterial3D,
	fascia_material: StandardMaterial3D,
	wall_material: StandardMaterial3D
) -> void:
	var house_front: float = 3.2
	var house_back: float = plan.lot_depth - 0.2
	for wall: Dictionary in plan.interior_walls:
		var wall_type: String = str(wall.get("type", ""))
		if wall_type == "facade":
			house_front = float(wall.get("z", house_front))
		elif wall_type == "rear":
			house_back = float(wall.get("z", house_back)) + float(wall.get("depth", 0.2))

	var left_eave_x: float = 0.2 - EAVE_OVERHANG
	var right_eave_x: float = plan.lot_width - 0.2 + EAVE_OVERHANG
	var roof_front: float = house_front - EAVE_OVERHANG
	var roof_back: float = house_back + EAVE_OVERHANG
	var roof_depth: float = roof_back - roof_front
	var center_x: float = plan.lot_width * 0.5
	var eave_y: float = plan.floor_height
	var pitch_angle: float = deg_to_rad(18.0)
	var half_run: float = (right_eave_x - left_eave_x) * 0.5
	var rise: float = half_run * tan(pitch_angle)
	var ridge_y: float = eave_y + rise
	var slope_length: float = sqrt(half_run * half_run + rise * rise)
	var center_z: float = (roof_front + roof_back) * 0.5

	_build_sealed_ceiling(root, plan, house_front, house_back, ceiling_material)
	var ridge_overlap: float = 0.16
	var left_center := Vector3(
		(left_eave_x + center_x) * 0.5 + cos(pitch_angle) * ridge_overlap * 0.5,
		(eave_y + ridge_y) * 0.5 + sin(pitch_angle) * ridge_overlap * 0.5,
		center_z
	)
	var right_center := Vector3(
		(right_eave_x + center_x) * 0.5 - cos(pitch_angle) * ridge_overlap * 0.5,
		(eave_y + ridge_y) * 0.5 + sin(pitch_angle) * ridge_overlap * 0.5,
		center_z
	)
	_build_sloped_underlay(root, "RoofUnderlayLeft", left_center, Vector3(slope_length + ridge_overlap, 0.08, roof_depth), pitch_angle, underlay_material)
	_build_sloped_underlay(root, "RoofUnderlayRight", right_center, Vector3(slope_length + ridge_overlap, 0.08, roof_depth), -pitch_angle, underlay_material)
	_build_ridge_closure(root, center_x, ridge_y - 0.045, center_z, roof_depth, underlay_material)
	# O frontão fecha somente o vão entre as faces externas das paredes; o beiral continua independente.
	var wall_left_x: float = 0.2
	var wall_right_x: float = plan.lot_width - 0.2
	_build_gable(root, wall_left_x, wall_right_x, eave_y, center_x, ridge_y, house_front, true, plan.outer_wall_thickness, wall_material)
	_build_gable(root, wall_left_x, wall_right_x, eave_y, center_x, ridge_y, house_back, false, plan.outer_wall_thickness, wall_material)
	_build_tile_slope(root, "RoofTilesLeft", tile_material, left_eave_x, eave_y, center_x, ridge_y, roof_front, roof_depth, pitch_angle, true, plan.seed)
	_build_tile_slope(root, "RoofTilesRight", tile_material, right_eave_x, eave_y, center_x, ridge_y, roof_front, roof_depth, pitch_angle, false, plan.seed + 1)
	_build_ridge_cap(root, tile_material, center_x, ridge_y + 0.10, center_z, roof_depth)
	_build_eave_fascia(root, fascia_material, left_eave_x, right_eave_x, eave_y, roof_front, roof_back)

func _build_sealed_ceiling(root: Node3D, plan: HousePlan, front_z: float, back_z: float, material: StandardMaterial3D) -> void:
	var width: float = plan.lot_width - 0.4
	var depth: float = back_z - front_z
	# A face inferior da laje coincide com o topo das paredes; nenhum elemento
	# da cobertura pode descer para dentro do pé-direito útil.
	var center := Vector3(plan.lot_width * 0.5, plan.floor_height + 0.09, (front_z + back_z) * 0.5)
	var size := Vector3(width, 0.18, depth)
	var ceiling := MeshInstance3D.new()
	ceiling.name = "SealedCeiling"
	var mesh := BoxMesh.new()
	mesh.size = size
	ceiling.mesh = mesh
	ceiling.position = center
	ceiling.material_override = material
	ceiling.set_meta("ceiling_bottom_y", plan.floor_height)
	ceiling.set_meta("ceiling_top_y", plan.floor_height + 0.18)
	root.add_child(ceiling)

	var body := StaticBody3D.new()
	body.name = "RoofCollision"
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.position = center
	body.add_child(collision)
	root.add_child(body)

func _build_ridge_closure(root: Node3D, center_x: float, center_y: float, center_z: float, roof_depth: float, material: StandardMaterial3D) -> void:
	var closure := MeshInstance3D.new()
	closure.name = "RoofRidgeClosure"
	var box := BoxMesh.new()
	box.size = Vector3(0.30, 0.14, roof_depth)
	closure.mesh = box
	closure.position = Vector3(center_x, center_y, center_z)
	closure.material_override = material
	root.add_child(closure)

func _build_sloped_underlay(root: Node3D, node_name: String, position: Vector3, size: Vector3, slope: float, material: StandardMaterial3D) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.position = position
	mesh_instance.rotation.z = slope
	mesh_instance.material_override = material
	root.add_child(mesh_instance)

func _build_gable(
	root: Node3D,
	left_x: float,
	right_x: float,
	eave_y: float,
	ridge_x: float,
	ridge_y: float,
	z: float,
	front_face: bool,
	wall_thickness: float,
	material: StandardMaterial3D
) -> void:
	# O oitão é um prisma fechado com a mesma espessura da alvenaria,
	# não um triângulo plano com backface culling desativado.
	var inner_z: float = z + wall_thickness if front_face else z - wall_thickness
	var volume_center := Vector3(
		(left_x + right_x) * 0.5,
		(eave_y * 2.0 + ridge_y) / 3.0,
		(z + inner_z) * 0.5
	)
	var left_outer := Vector3(left_x, eave_y, z)
	var ridge_outer := Vector3(ridge_x, ridge_y, z)
	var right_outer := Vector3(right_x, eave_y, z)
	var left_inner := Vector3(left_x, eave_y, inner_z)
	var ridge_inner := Vector3(ridge_x, ridge_y, inner_z)
	var right_inner := Vector3(right_x, eave_y, inner_z)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_gable_face(surface, [left_outer, ridge_outer, right_outer], volume_center)
	_append_gable_face(surface, [right_inner, ridge_inner, left_inner], volume_center)
	_append_gable_face(surface, [left_outer, left_inner, ridge_inner, ridge_outer], volume_center)
	_append_gable_face(surface, [right_outer, ridge_outer, ridge_inner, right_inner], volume_center)
	_append_gable_face(surface, [left_outer, right_outer, right_inner, left_inner], volume_center)
	var mesh: ArrayMesh = surface.commit()
	if mesh == null:
		return
	mesh.surface_set_material(0, material)

	var instance := MeshInstance3D.new()
	instance.name = "GableFront" if front_face else "GableRear"
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.set_meta("gable_left_x", left_x)
	instance.set_meta("gable_right_x", right_x)
	instance.set_meta("gable_eave_y", eave_y)
	instance.set_meta("gable_ridge_y", ridge_y)
	instance.set_meta("gable_plane_z", z)
	instance.set_meta("gable_inner_plane_z", inner_z)
	instance.set_meta("gable_depth", wall_thickness)
	root.add_child(instance)


func _append_gable_face(surface: SurfaceTool, face_points: Array, volume_center: Vector3) -> void:
	if face_points.size() < 3:
		return
	var points: Array[Vector3] = []
	for face_point: Vector3 in face_points:
		points.append(face_point)
	var face_center := Vector3.ZERO
	for point: Vector3 in points:
		face_center += point
	face_center /= float(points.size())
	var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if normal.dot(face_center - volume_center) < 0.0:
		points.reverse()
		normal = -normal
	for triangle_index: int in range(1, points.size() - 1):
		for point_index: int in [0, triangle_index, triangle_index + 1]:
			var point: Vector3 = points[point_index]
			surface.set_normal(normal)
			surface.set_uv(Vector2(point.x, point.y))
			surface.add_vertex(point)

func _build_tile_slope(
	root: Node3D,
	node_name: String,
	material: StandardMaterial3D,
	eave_x: float,
	eave_y: float,
	ridge_x: float,
	ridge_y: float,
	roof_front: float,
	roof_depth: float,
	pitch_angle: float,
	left_side: bool,
	seed: int
) -> void:
	var run: float = absf(ridge_x - eave_x)
	var rise: float = ridge_y - eave_y
	var slope_length: float = sqrt(run * run + rise * rise)
	var courses: int = int(ceil(slope_length / TILE_COURSE_STEP))
	var columns: int = maxi(1, int(ceil((roof_depth - TILE_ROW_STEP * 0.5) / TILE_ROW_STEP)))
	# Telha canal: meia seção cilíndrica aberta por baixo, em vez de um tubo inteiro.
	var tile_mesh: ArrayMesh = _create_half_round_mesh(TILE_RADIUS, TILE_LENGTH, 12)

	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = tile_mesh
	multi.instance_count = courses * columns

	var tile_basis: Basis = _tile_surface_basis(pitch_angle, left_side)
	var normal_x: float = -sin(pitch_angle) if left_side else sin(pitch_angle)
	var normal_y: float = cos(pitch_angle)
	var normal_offset: float = TILE_RADIUS * 0.82
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var index: int = 0
	for course in courses:
		var distance: float = minf((float(course) + 0.5) * TILE_COURSE_STEP, slope_length - 0.08)
		var x: float
		var y: float = eave_y + (distance / slope_length) * rise + normal_y * normal_offset
		if left_side:
			x = eave_x + (distance / slope_length) * run + normal_x * normal_offset
		else:
			x = eave_x - (distance / slope_length) * run + normal_x * normal_offset
		var stagger: float = TILE_ROW_STEP * 0.5 if course % 2 == 1 else 0.0
		for column in columns:
			var z: float = roof_front + TILE_ROW_STEP * 0.5 + float(column) * TILE_ROW_STEP + stagger
			var transform := Transform3D(tile_basis, Vector3(x, y, z))
			multi.set_instance_transform(index, transform)
			var shade: float = rng.randf_range(0.88, 1.05)
			multi.set_instance_color(index, Color(shade, shade, shade, 1.0))
			index += 1

	material.vertex_color_use_as_albedo = true
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(instance)

func _tile_surface_basis(pitch_angle: float, left_side: bool) -> Basis:
	var slope_rotation: float = pitch_angle if left_side else -pitch_angle
	return Basis(Vector3.BACK, slope_rotation) * Basis(Vector3.RIGHT, PI * 0.5)

func _build_ridge_cap(root: Node3D, material: StandardMaterial3D, x: float, y: float, z: float, length: float) -> void:
	# Cumeeira também usa meia-cana; a base plana encosta no encontro das águas.
	var ridge_mesh: ArrayMesh = _create_half_round_mesh(0.11, length + 0.08, 16)
	var ridge := MeshInstance3D.new()
	ridge.name = "RoofRidgeCap"
	ridge.mesh = ridge_mesh
	ridge.rotation.x = PI * 0.5
	ridge.position = Vector3(x, y, z)
	ridge.material_override = material
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(ridge)

func _create_half_round_mesh(radius: float, length: float, segments: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_length: float = length * 0.5
	for segment: int in range(segments):
		var angle_a: float = PI * float(segment) / float(segments)
		var angle_b: float = PI * float(segment + 1) / float(segments)
		var x_a: float = cos(angle_a) * radius
		var z_a: float = -sin(angle_a) * radius
		var x_b: float = cos(angle_b) * radius
		var z_b: float = -sin(angle_b) * radius
		var a_front := Vector3(x_a, -half_length, z_a)
		var a_back := Vector3(x_a, half_length, z_a)
		var b_front := Vector3(x_b, -half_length, z_b)
		var b_back := Vector3(x_b, half_length, z_b)
		# Superfície curva externa.
		surface.set_uv(Vector2(float(segment) / segments, 0.0))
		surface.add_vertex(a_front)
		surface.set_uv(Vector2(float(segment + 1) / segments, 0.0))
		surface.add_vertex(b_front)
		surface.set_uv(Vector2(float(segment) / segments, 1.0))
		surface.add_vertex(a_back)
		surface.set_uv(Vector2(float(segment + 1) / segments, 0.0))
		surface.add_vertex(b_front)
		surface.set_uv(Vector2(float(segment + 1) / segments, 1.0))
		surface.add_vertex(b_back)
		surface.set_uv(Vector2(float(segment) / segments, 1.0))
		surface.add_vertex(a_back)
		# Tampas semicirculares nas duas extremidades.
		var center_front := Vector3(0.0, -half_length, 0.0)
		var center_back := Vector3(0.0, half_length, 0.0)
		surface.set_uv(Vector2(0.5, 0.5))
		surface.add_vertex(center_front)
		surface.set_uv(Vector2(0.5 + x_b / (2.0 * radius), 0.5 + z_b / (2.0 * radius)))
		surface.add_vertex(Vector3(x_b, -half_length, z_b))
		surface.set_uv(Vector2(0.5 + x_a / (2.0 * radius), 0.5 + z_a / (2.0 * radius)))
		surface.add_vertex(Vector3(x_a, -half_length, z_a))
		surface.set_uv(Vector2(0.5, 0.5))
		surface.add_vertex(center_back)
		surface.set_uv(Vector2(0.5 + x_a / (2.0 * radius), 0.5 + z_a / (2.0 * radius)))
		surface.add_vertex(Vector3(x_a, half_length, z_a))
		surface.set_uv(Vector2(0.5 + x_b / (2.0 * radius), 0.5 + z_b / (2.0 * radius)))
		surface.add_vertex(Vector3(x_b, half_length, z_b))
	# Face inferior plana que fecha a meia-cana sem criar volume cilíndrico inteiro.
	var left_front := Vector3(-radius, -half_length, 0.0)
	var right_front := Vector3(radius, -half_length, 0.0)
	var left_back := Vector3(-radius, half_length, 0.0)
	var right_back := Vector3(radius, half_length, 0.0)
	for point: Vector3 in [left_front, right_front, left_back, right_front, right_back, left_back]:
		surface.set_uv(Vector2(point.x / (2.0 * radius) + 0.5, point.y / length + 0.5))
		surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()

func _build_eave_fascia(root: Node3D, material: StandardMaterial3D, left_x: float, right_x: float, eave_y: float, front_z: float, back_z: float) -> void:
	var depth: float = back_z - front_z
	for x_position: float in [left_x, right_x]:
		var fascia := MeshInstance3D.new()
		fascia.name = "RoofFascia"
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 0.22, depth)
		fascia.mesh = box
		fascia.position = Vector3(x_position, eave_y - 0.02, (front_z + back_z) * 0.5)
		fascia.material_override = material
		root.add_child(fascia)
		var gutter_mesh := CylinderMesh.new()
		gutter_mesh.top_radius = 0.055
		gutter_mesh.bottom_radius = 0.055
		gutter_mesh.height = depth
		gutter_mesh.radial_segments = 8
		var gutter := MeshInstance3D.new()
		gutter.name = "RoofGutter"
		gutter.mesh = gutter_mesh
		gutter.rotation.x = PI * 0.5
		var side_offset: float = -0.07 if x_position < 0.0 else 0.07
		gutter.position = Vector3(x_position + side_offset, eave_y - 0.13, (front_z + back_z) * 0.5)
		gutter.material_override = material
		root.add_child(gutter)
