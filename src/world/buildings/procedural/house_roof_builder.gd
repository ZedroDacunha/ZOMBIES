## Cobertura colonial com laje estanque e beirais independentes da área interna.
class_name HouseRoofBuilder
extends RefCounted

const EAVE_OVERHANG: float = 0.55
const TILE_WIDTH: float = 0.22
const TILE_LENGTH: float = 0.39
const COURSE_STEP: float = 0.33
const TILE_WAVE: float = 0.045
const TILE_THICKNESS: float = 0.009
const UNDERLAY_THICKNESS: float = 0.08

func build(
	root: Node3D, plan: HousePlan, tile_material: StandardMaterial3D,
	underlay_material: StandardMaterial3D, ceiling_material: StandardMaterial3D,
	fascia_material: StandardMaterial3D, wall_material: StandardMaterial3D
) -> void:
	var left: float = 0.2
	var right: float = plan.lot_width - 0.2
	var front: float = 3.2
	var back: float = plan.lot_depth - 0.2
	var wall_height: float = plan.floor_height
	for wall: Dictionary in plan.interior_walls:
		match str(wall.get("type", "")):
			"facade":
				front = float(wall.get("z", front))
				left = float(wall.get("x", left))
				right = left + float(wall.get("width", right - left))
			"rear":
				back = float(wall.get("z", back)) + float(wall.get("depth", 0.2))
		if str(wall.get("type", "")) in ["facade", "rear", "left", "right"]:
			wall_height = maxf(wall_height, float(wall.get("height", wall_height)))
	var eave_left: float = left - EAVE_OVERHANG
	var eave_right: float = right + EAVE_OVERHANG
	var roof_front: float = front - EAVE_OVERHANG
	var roof_back: float = back + EAVE_OVERHANG
	var middle: float = (left + right) * 0.5
	var pitch: float = deg_to_rad(18.0)
	var ridge_y: float = wall_height + (middle - eave_left) * tan(pitch)
	_build_sealed_ceiling(root, plan, front, back, ceiling_material, left, right, wall_height)
	_build_gable(root, left, right, wall_height, middle, ridge_y, front, true,
		plan.outer_wall_thickness, EAVE_OVERHANG * tan(pitch), wall_material)
	_build_gable(root, left, right, wall_height, middle, ridge_y, back, false,
		plan.outer_wall_thickness, EAVE_OVERHANG * tan(pitch), wall_material)
	_build_slab_edges(root, left, right, front, back, wall_height, wall_material)

	var roof_depth: float = roof_back - roof_front
	var center_z: float = (roof_front + roof_back) * 0.5
	for side: int in 2:
		var is_left: bool = side == 0
		var eave_x: float = eave_left if is_left else eave_right
		var slope: float = pitch if is_left else -pitch
		var normal: Vector3 = Vector3(-sin(slope), cos(slope), 0.0)
		var length: float = absf(middle - eave_x) / cos(pitch)
		var center := Vector3((eave_x + middle) * 0.5, (wall_height + ridge_y) * 0.5, center_z)
		# A face inferior segue a linha que define o topo dos oitões.
		_add_box(root, "RoofUnderlayLeft" if is_left else "RoofUnderlayRight",
			center + normal * UNDERLAY_THICKNESS * 0.5,
			Vector3(length, UNDERLAY_THICKNESS, roof_depth), fascia_material, slope)
		_build_tile_slope(root, "RoofTilesLeft" if is_left else "RoofTilesRight",
			tile_material, eave_x, wall_height, middle, ridge_y, roof_front, roof_depth, pitch, is_left, plan.seed + side)
		_build_eave_rafters(root, fascia_material, eave_x, left if is_left else right,
			middle, wall_height, pitch, roof_front, roof_back, front, back, is_left)
	_build_ridge_closure(root, middle, ridge_y, center_z, roof_depth, tile_material)
	_build_ridge_cap(root, tile_material, middle, ridge_y, center_z, roof_depth)
	_build_eave_fascia(root, fascia_material, underlay_material, eave_left, eave_right,
		wall_height, roof_front, roof_back, middle, ridge_y, pitch)

func _build_sealed_ceiling(root: Node3D, plan: HousePlan, front: float, back: float,
	material: StandardMaterial3D, left: float, right: float, height: float) -> void:
	var size := Vector3(right - left, 0.18, back - front)
	var center := Vector3((left + right) * 0.5, height + size.y * 0.5, (front + back) * 0.5)
	var ceiling := _add_box(root, "SealedCeiling", center, size, material)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	ceiling.set_meta("ceiling_bottom_y", height)
	ceiling.set_meta("ceiling_top_y", height + size.y)
	var body := StaticBody3D.new()
	body.name = "RoofCollision"
	body.position = center
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	root.add_child(body)

func _build_gable(root: Node3D, left: float, right: float, bottom: float,
	ridge_x: float, ridge_y: float, z: float, front: bool, thickness: float,
	edge_rise: float, material: Material) -> void:
	var inner_z: float = z + thickness if front else z - thickness
	var slab_top: float = bottom + 0.18
	# O contorno superior alcança a face inferior do plano inclinado.
	var outline: Array[Vector2] = [
		Vector2(left, slab_top), Vector2(right, slab_top),
		Vector2(right, maxf(slab_top + 0.002, bottom + edge_rise + 0.002)),
		Vector2(ridge_x, ridge_y + 0.002),
		Vector2(left, maxf(slab_top + 0.002, bottom + edge_rise + 0.002))
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_points: Array[Vector3] = []
	var inner_points: Array[Vector3] = []
	for point: Vector2 in outline:
		outer_points.append(Vector3(point.x, point.y, z))
		inner_points.append(Vector3(point.x, point.y, inner_z))
	_face(surface, outer_points, Vector3.FORWARD if front else Vector3.BACK)
	_face(surface, inner_points, Vector3.BACK if front else Vector3.FORWARD)
	for i: int in outline.size():
		if i == 0:
			continue
		var j: int = (i + 1) % outline.size()
		var edge: Vector2 = outline[j] - outline[i]
		var normal := Vector3(edge.y, -edge.x, 0.0).normalized()
		_face(surface, [outer_points[i], outer_points[j], inner_points[j], inner_points[i]], normal)
	var instance := MeshInstance3D.new()
	instance.name = "GableFront" if front else "GableRear"
	instance.mesh = surface.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.set_meta("gable_left_x", left)
	instance.set_meta("gable_right_x", right)
	instance.set_meta("gable_eave_y", bottom)
	instance.set_meta("gable_ridge_y", ridge_y)
	instance.set_meta("gable_plane_z", z)
	instance.set_meta("gable_inner_plane_z", inner_z)
	instance.set_meta("gable_depth", thickness)
	root.add_child(instance)

## Revestimento da borda da laje, contínuo com a face externa do oitão.
func _build_slab_edges(root: Node3D, left: float, right: float, front: float,
	back: float, height: float, material: Material) -> void:
	var thickness: float = 0.003
	var mid_y: float = height + 0.09
	for z: float in [front - thickness * 0.5, back + thickness * 0.5]:
		_add_box(root, "RoofSlabEdge", Vector3((left + right) * 0.5, mid_y, z),
			Vector3(right - left, 0.18, thickness), material)
	for x: float in [left - thickness * 0.5, right + thickness * 0.5]:
		_add_box(root, "RoofSlabEdge", Vector3(x, mid_y, (front + back) * 0.5),
			Vector3(thickness, 0.18, back - front), material)

func _tile_surface_basis(pitch: float, left: bool) -> Basis:
	var basis := Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, PI * 0.5)
	return basis if left else Basis(Vector3.UP, PI) * basis

func _build_tile_slope(root: Node3D, node_name: String, material: StandardMaterial3D,
	eave_x: float, eave_y: float, ridge_x: float, ridge_y: float, front: float,
	depth: float, pitch: float, left: bool, seed: int) -> void:
	var length: float = Vector2(ridge_x - eave_x, ridge_y - eave_y).length()
	var courses: int = maxi(1, int(ceil(maxf(0.0, length - TILE_LENGTH) / COURSE_STEP)) + 1)
	var columns: int = maxi(1, int(ceil(depth / TILE_WIDTH)) + 1)
	var transforms: Array[Transform3D] = []
	var tile_basis: Basis = _tile_surface_basis(pitch, left)
	var normal: Vector3 = tile_basis * Vector3.FORWARD
	var uphill: Vector3 = tile_basis * Vector3.RIGHT
	for row: int in courses:
		var distance: float = TILE_LENGTH * 0.5 + float(row) * maxf(0.0, length - TILE_LENGTH) / float(maxi(1, courses - 1))
		var shift: float = TILE_WIDTH * 0.5 if row % 2 == 1 else 0.0
		for col: int in columns:
			var start_z: float = front + float(col) * TILE_WIDTH - shift
			var end_z: float = minf(start_z + TILE_WIDTH, front + depth)
			start_z = maxf(start_z, front)
			if end_z - start_z < 0.005:
				continue
			var basis: Basis = tile_basis
			basis.y *= (end_z - start_z) / TILE_WIDTH
			var pos := Vector3(eave_x, eave_y, (start_z + end_z) * 0.5)
			pos += uphill * distance + normal * UNDERLAY_THICKNESS
			transforms.append(Transform3D(basis, pos))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _profile_mesh(TILE_LENGTH, TILE_WIDTH, false)
	multi.instance_count = transforms.size()
	var bounds := AABB()
	var has_bounds: bool = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for index: int in transforms.size():
		multi.set_instance_transform(index, transforms[index])
		var tile_bounds: AABB = transforms[index] * multi.mesh.get_aabb()
		bounds = bounds.merge(tile_bounds) if has_bounds else tile_bounds
		has_bounds = true
		var shade: float = rng.randf_range(0.91, 1.04)
		multi.set_instance_color(index, Color(shade, shade, shade, 1.0))
	var tile_surface := material.duplicate() as StandardMaterial3D
	tile_surface.vertex_color_use_as_albedo = true
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = tile_surface
	if has_bounds:
		multi.custom_aabb = bounds
		instance.set_meta("roof_geometry_bounds", bounds)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(instance)

## O eixo X local acompanha a água, Y atravessa a telha e -Z aponta para cima.
func _profile_mesh(length: float, width: float, ridge: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: int = 16
	var along: int = maxi(1, int(ceil(length / 0.10))) if ridge else 1
	for i: int in along:
		for j: int in across:
			var a: Vector3 = _profile_point(length, width, float(i) / along, float(j) / across, ridge)
			var b: Vector3 = _profile_point(length, width, float(i + 1) / along, float(j) / across, ridge)
			var c: Vector3 = _profile_point(length, width, float(i + 1) / along, float(j + 1) / across, ridge)
			var d: Vector3 = _profile_point(length, width, float(i) / along, float(j + 1) / across, ridge)
			_face(surface, [a, b, c, d], Vector3.FORWARD)
			var down := Vector3(0.0, 0.0, TILE_THICKNESS)
			_face(surface, [a + down, b + down, c + down, d + down], Vector3.BACK)
	for side: int in 2:
		var t: float = float(side)
		for i: int in along:
			var a: Vector3 = _profile_point(length, width, float(i) / along, t, ridge)
			var b: Vector3 = _profile_point(length, width, float(i + 1) / along, t, ridge)
			var down := Vector3(0.0, 0.0, TILE_THICKNESS)
			_face(surface, [a, b, b + down, a + down], Vector3.DOWN if side == 0 else Vector3.UP)
		for j: int in across:
			var a: Vector3 = _profile_point(length, width, t, float(j) / across, ridge)
			var b: Vector3 = _profile_point(length, width, t, float(j + 1) / across, ridge)
			var down := Vector3(0.0, 0.0, TILE_THICKNESS)
			_face(surface, [a, b, b + down, a + down], Vector3.LEFT if side == 0 else Vector3.RIGHT)
	return surface.commit()

func _profile_point(length: float, width: float, u: float, v: float, ridge: bool) -> Vector3:
	var h: float
	if ridge:
		h = 0.012 + 0.09 * sin(PI * v) - 0.002 * pow(sin(PI * u * length / 0.38), 8.0)
	else:
		h = 0.012 + TILE_WAVE * pow(sin(PI * v), 2.0) + 0.014 * (1.0 - u)
	return Vector3((u - 0.5) * length, (v - 0.5) * width, -h)

func _build_ridge_closure(root: Node3D, x: float, y: float, z: float, depth: float, material: Material) -> void:
	_add_box(root, "RoofRidgeClosure", Vector3(x, y + 0.075, z), Vector3(0.12, 0.115, depth), material)

func _build_ridge_cap(root: Node3D, material: Material, x: float, y: float, z: float, length: float) -> void:
	var ridge := MeshInstance3D.new()
	ridge.name = "RoofRidgeCap"
	ridge.mesh = _profile_mesh(length + 0.04, 0.32, true)
	ridge.basis = Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)
	ridge.position = Vector3(x, y + 0.055, z)
	ridge.material_override = material
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(ridge)

func _build_eave_rafters(root: Node3D, material: Material, eave_x: float, wall_x: float,
	middle: float, y: float, pitch: float, front: float, back: float,
	wall_front: float, wall_back: float, left: bool) -> void:
	var slope: float = pitch if left else -pitch
	var normal := Vector3(-sin(slope), cos(slope), 0.0)
	var span: float = absf(wall_x - eave_x) / cos(pitch)
	var center := Vector3((wall_x + eave_x) * 0.5, y + EAVE_OVERHANG * tan(pitch) * 0.5, 0.0)
	var count: int = maxi(2, int(ceil((back - front) / 0.55)))
	for i: int in count:
		var z: float = lerpf(front + 0.04, back - 0.04, float(i) / float(count - 1))
		# Os caibros ficam no beiral lateral, fora do volume habitável.
		var pos := Vector3(center.x, center.y, z) - normal * 0.035
		_add_box(root, "RoofRafter", pos, Vector3(span + 0.035, 0.074, 0.06), material, slope)
	# Ripas sob o avanço lateral, paralelas à testeira.
	var batten_x: float = lerpf(eave_x, wall_x, 0.34)
	var batten_y: float = y + absf(batten_x - eave_x) * tan(pitch) - 0.069
	_add_box(root, "RoofBatten", Vector3(batten_x, batten_y, (front + back) * 0.5),
		Vector3(0.035, 0.025, back - front - 0.04), material)
	# Caibros de borda acompanham as águas fora dos planos dos oitões.
	var length: float = absf(middle - eave_x) / cos(pitch)
	for z: float in [lerpf(front, wall_front, 0.45), lerpf(wall_back, back, 0.45)]:
		var pos := Vector3((eave_x + middle) * 0.5, y + absf(middle - eave_x) * tan(pitch) * 0.5, z)
		_add_box(root, "RoofBargeRafter", pos - normal * 0.034, Vector3(length, 0.07, 0.055), material, slope)

func _build_eave_fascia(root: Node3D, wood: Material, base: StandardMaterial3D,
	left: float, right: float, y: float, front: float, back: float, middle: float,
	ridge_y: float, pitch: float) -> void:
	var depth: float = back - front
	var metal := base.duplicate() as StandardMaterial3D
	metal.albedo_color = Color(0.37, 0.39, 0.40)
	metal.metallic = 0.75
	for x: float in [left, right]:
		var outward: float = -1.0 if x == left else 1.0
		_add_box(root, "RoofFascia", Vector3(x, y - 0.055, (front + back) * 0.5),
			Vector3(0.035, 0.16, depth), wood)
		var gx: float = x + outward * 0.085
		var gz: float = (front + back) * 0.5
		_add_box(root, "RoofGutterBottom", Vector3(gx, y - 0.145, gz), Vector3(0.13, 0.006, depth), metal)
		for edge: float in [-0.062, 0.062]:
			_add_box(root, "RoofGutterLip", Vector3(gx + edge, y - 0.109, gz),
				Vector3(0.006, 0.066, depth), metal)
		for z: float in [front, back]:
			_add_box(root, "RoofGutterEnd", Vector3(gx, y - 0.109, z), Vector3(0.118, 0.066, 0.006), metal)
		for i: int in maxi(2, int(depth / 0.8)):
			var z: float = front + 0.2 + float(i) * (depth - 0.4) / float(maxi(1, int(depth / 0.8) - 1))
			_add_box(root, "RoofGutterSupport", Vector3(gx, y - 0.153, z), Vector3(0.16, 0.01, 0.025), metal)
	# Tábuas de borda nas duas extremidades das águas.
	for z: float in [front, back]:
		for x: float in [left, right]:
			var slope: float = pitch if x == left else -pitch
			var length: float = absf(middle - x) / cos(pitch)
			_add_box(root, "RoofBargeFascia", Vector3((x + middle) * 0.5, (y + ridge_y) * 0.5, z),
				Vector3(length, 0.11, 0.035), wood, slope)

func _add_box(root: Node3D, node_name: String, center: Vector3, size: Vector3,
	material: Material, slope: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = _box_mesh(size)
	instance.position = center
	instance.rotation.z = slope
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(instance)
	return instance

func _box_mesh(size: Vector3) -> ArrayMesh:
	var h: Vector3 = size * 0.5
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-h.x, h.x]:
		_face(s, [Vector3(x, -h.y, -h.z), Vector3(x, h.y, -h.z), Vector3(x, h.y, h.z), Vector3(x, -h.y, h.z)],
			Vector3.LEFT if x < 0.0 else Vector3.RIGHT)
	for y: float in [-h.y, h.y]:
		_face(s, [Vector3(-h.x, y, -h.z), Vector3(h.x, y, -h.z), Vector3(h.x, y, h.z), Vector3(-h.x, y, h.z)],
			Vector3.DOWN if y < 0.0 else Vector3.UP)
	for z: float in [-h.z, h.z]:
		_face(s, [Vector3(-h.x, -h.y, z), Vector3(h.x, -h.y, z), Vector3(h.x, h.y, z), Vector3(-h.x, h.y, z)],
			Vector3.FORWARD if z < 0.0 else Vector3.BACK)
	return s.commit()

## Winding horário do Godot e UV em metros no plano dominante da face.
func _face(surface: SurfaceTool, points: Array, outward: Vector3) -> void:
	var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if normal.dot(outward) < 0.0:
		normal = -normal
	var reverse: bool = (points[1] - points[0]).cross(points[2] - points[0]).dot(normal) > 0.0
	for i: int in range(1, points.size() - 1):
		var order: Array = [0, i + 1, i] if reverse else [0, i, i + 1]
		for index: int in order:
			var point: Vector3 = points[index]
			var uv: Vector2
			if absf(normal.x) > absf(normal.y) and absf(normal.x) > absf(normal.z):
				uv = Vector2(point.z, point.y)
			elif absf(normal.y) > absf(normal.z):
				uv = Vector2(point.x, point.z)
			else:
				uv = Vector2(point.x, point.y)
			surface.set_normal(normal)
			surface.set_uv(uv)
			surface.add_vertex(point)
