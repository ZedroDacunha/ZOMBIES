## Converte HousePlan em geometria opaca, colisões e elementos arquitetônicos.
class_name HouseMeshBuilder
extends Resource

var wall_material: StandardMaterial3D
var floor_material: StandardMaterial3D
var roof_material: StandardMaterial3D
var glass_material: StandardMaterial3D
var metal_material: StandardMaterial3D
var trim_material: StandardMaterial3D
var wood_material: StandardMaterial3D
var concrete_material: StandardMaterial3D
var ceiling_material: StandardMaterial3D
var interior_wall_material: StandardMaterial3D
var reveal_wall_material: StandardMaterial3D
var baseboard_material: StandardMaterial3D

func _init() -> void:
	pass

func _ensure_materials(seed: int) -> void:
	if wall_material == null:
		wall_material = HouseSurfaceFactory.create_surface(seed, HouseSurfaceFactory.SurfaceKind.PLASTER)
	# A escala de amostragem fica contínua em metros; 0.125 evita repetir a
	# textura não tileável dentro do trecho principal da fachada (8 m por tile).
	wall_material.uv1_scale = Vector3(0.125, 0.125, 1.0)
	if interior_wall_material == null:
		interior_wall_material = wall_material.duplicate() as StandardMaterial3D
		interior_wall_material.albedo_color = Color(0.92, 0.90, 0.84, 1.0)
	if reveal_wall_material == null:
		reveal_wall_material = wall_material.duplicate() as StandardMaterial3D
		reveal_wall_material.albedo_color = Color(0.86, 0.82, 0.74, 1.0)
	if baseboard_material == null:
		baseboard_material = _make_material(Color(0.43, 0.41, 0.37, 1.0), 0.90)
	if floor_material == null:
		floor_material = HouseSurfaceFactory.create_surface(seed + 11, HouseSurfaceFactory.SurfaceKind.CERAMIC)
	if roof_material == null:
		roof_material = HouseSurfaceFactory.create_surface(seed + 23, HouseSurfaceFactory.SurfaceKind.TERRACOTTA)
	if glass_material == null:
		glass_material = _make_material(Color(0.66, 0.82, 0.88, 0.24), 0.08)
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.metallic = 0.12
		glass_material.clearcoat_enabled = true
		glass_material.clearcoat = 0.65
		glass_material.clearcoat_roughness = 0.07
		glass_material.rim_enabled = true
		glass_material.rim = 0.28
		glass_material.rim_tint = 0.82
	if metal_material == null:
		metal_material = HouseSurfaceFactory.create_surface(seed + 37, HouseSurfaceFactory.SurfaceKind.METAL)
	if trim_material == null:
		trim_material = HouseSurfaceFactory.create_surface(seed + 41, HouseSurfaceFactory.SurfaceKind.CONCRETE)
	if wood_material == null:
		wood_material = HouseSurfaceFactory.create_surface(seed + 53, HouseSurfaceFactory.SurfaceKind.WOOD)
	if concrete_material == null:
		concrete_material = HouseSurfaceFactory.create_surface(seed + 67, HouseSurfaceFactory.SurfaceKind.CONCRETE)
	if ceiling_material == null:
		ceiling_material = HouseSurfaceFactory.create_surface(seed + 71, HouseSurfaceFactory.SurfaceKind.PLASTER)

func _make_material(color: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	return material

func build(plan: HousePlan) -> Node3D:
	_ensure_materials(plan.seed)
	var root := Node3D.new()
	root.name = "House_%s" % plan.building_uuid
	_build_floors(root, plan)
	_build_boundary_walls(root, plan)
	_build_interior_walls(root, plan)
	_build_interior_baseboards(root, plan)
	HouseRoofBuilder.new().build(root, plan, roof_material, concrete_material, ceiling_material, wood_material, wall_material)
	_finish_ceiling(root, plan)
	HouseExteriorDetailBuilder.new().build(root, plan, concrete_material, wood_material, metal_material, HouseSurfaceFactory.create_surface(plan.seed + 89, HouseSurfaceFactory.SurfaceKind.SOIL))
	_build_doors(root, plan)
	_build_windows(root, plan)
	_build_interactive_elements(root, plan)
	_build_anchors(root, plan)
	return root

func _build_floors(root: Node3D, plan: HousePlan) -> void:
	if plan.typology != HousePlan.Typology.CASA_TERREA:
		_build_perimeter_plinth(root, plan)
		for room: Dictionary in plan.rooms:
			var width: float = float(room.get("width", 1.0))
			var depth: float = float(room.get("depth", 1.0))
			var level: float = float(room.get("floor_level", 0.0))
			_add_floor_box(root, str(room.get("name", "room")), Vector3(width, 0.12, depth), Vector3(float(room.get("x", 0.0)) + width * 0.5, level + 0.06, float(room.get("z", 0.0)) + depth * 0.5), floor_material, true)
		return

	var front_z: float = 3.2
	var back_z: float = plan.lot_depth - 0.2
	for wall: Dictionary in plan.interior_walls:
		var wall_type: String = str(wall.get("type", ""))
		if wall_type == "facade":
			front_z = float(wall.get("z", front_z))
		elif wall_type == "rear":
			back_z = float(wall.get("z", back_z)) + float(wall.get("depth", 0.2))
	var foundation_width: float = plan.lot_width - 0.8
	var foundation_depth: float = back_z - front_z - 0.4
	var foundation_center_x: float = plan.lot_width * 0.5
	var foundation_center_z: float = (front_z + back_z) * 0.5
	_add_floor_box_with_separate_collision(
		root,
		"HouseFoundation",
		Vector3(foundation_width, 0.234, foundation_depth),
		Vector3(foundation_center_x, 0.017, foundation_center_z),
		Vector3(foundation_width, 0.24, foundation_depth),
		Vector3(foundation_center_x, 0.02, foundation_center_z),
		concrete_material
	)
	_build_perimeter_plinth(root, plan)
	# A camada cerâmica contínua cobre os intervalos entre cômodos.
	_add_floor_box(root, "InteriorCeramicUnderlay",
		Vector3(foundation_width, 0.003, foundation_depth),
		Vector3(foundation_center_x, 0.1355, foundation_center_z), floor_material, false)

	for room: Dictionary in plan.rooms:
		var width: float = float(room.get("width", 1.0))
		var depth: float = float(room.get("depth", 1.0))
		var level: float = float(room.get("floor_level", 0.0))
		var room_name: String = str(room.get("name", "room"))
		var floor_size := Vector3(width, 0.003, depth)
		var floor_position := Vector3(float(room.get("x", 0.0)) + width * 0.5, level + 0.1385, float(room.get("z", 0.0)) + depth * 0.5)
		if room_name == "varanda":
			floor_position.y = 0.137
		_add_floor_box(root, room_name, floor_size, floor_position, floor_material, false)
		if room_name == "varanda":
			_add_floor_box_with_separate_collision(
				root,
				"VerandaFoundation",
				Vector3(width, 0.234, depth),
				Vector3(floor_position.x, 0.017, floor_position.z),
				Vector3(width, 0.24, depth),
				Vector3(floor_position.x, 0.02, floor_position.z),
				concrete_material
			)

func _build_perimeter_plinth(root: Node3D, plan: HousePlan) -> void:
	for wall: Dictionary in plan.interior_walls:
		if str(wall.get("type", "")) not in ["facade", "rear", "left", "right"]:
			continue
		var span: Vector2 = HouseWallGeometry.wall_span(wall, plan.interior_walls)
		var axis: int = HouseWallGeometry.wall_axis(wall)
		var openings: Array[Vector2] = []
		for door: Dictionary in plan.doors:
			if int(door.get("axis", -1)) != axis:
				continue
			var coordinate: float = float(door.get("z", 0.0)) if axis == 0 else float(door.get("x", 0.0))
			if absf(coordinate - HouseWallGeometry.wall_plane(wall)) > 0.125:
				continue
			var center: float = float(door.get("x", 0.0)) if axis == 0 else float(door.get("z", 0.0))
			var half: float = float(door.get("width", 0.9)) * 0.5
			openings.append(Vector2(center - half, center + half))
			# Apoio da soleira dentro do vão, ligado ao núcleo da fundação.
			var threshold_support := HouseWallGeometry.place_box_from_bounds(
				root, "ThresholdSupport_%s" % str(door.get("uuid", "")), wall,
				center - half, center + half, -0.10, _door_floor_offset(plan) - 0.022,
				-0.10, 0.10, concrete_material, true, true)
			threshold_support.set_meta("threshold_support", true)
		openings.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var cursor: float = span.x
		for opening: Vector2 in openings:
			var stop: float = clampf(opening.x, span.x, span.y)
			_add_plinth_segment(root, wall, cursor, stop)
			cursor = maxf(cursor, clampf(opening.y, span.x, span.y))
		_add_plinth_segment(root, wall, cursor, span.y)

func _add_plinth_segment(root: Node3D, wall: Dictionary, start: float, finish: float) -> void:
	if finish - start <= 0.001:
		return
	var segment := HouseWallGeometry.place_box_from_bounds(root, "PerimeterPlinth_%03d" % root.get_child_count(),
		wall, start, finish, -0.10, 0.0, -0.10, 0.10, concrete_material, true, true)
	segment.set_meta("perimeter_plinth", true)

func _metric_box_mesh(size: Vector3, center: Vector3) -> ArrayMesh:
	var half: Vector3 = size * 0.5
	var reference: Dictionary = {"axis": 0, "z": 0.0, "depth": 0.0, "type": "rear"}
	return HouseWallGeometry._create_metric_box_mesh(reference,
		center.x - half.x, center.x + half.x, center.y - half.y, center.y + half.y,
		center.z - half.z, center.z + half.z, center)

func _finish_ceiling(root: Node3D, plan: HousePlan) -> void:
	var ceiling := root.get_node_or_null("SealedCeiling") as MeshInstance3D
	if ceiling == null:
		return
	var bounds: AABB
	var initialized: bool = false
	for wall: Dictionary in plan.interior_walls:
		if str(wall.get("type", "")) not in ["facade", "rear", "left", "right"]:
			continue
		var wall_bounds := AABB(Vector3(float(wall.get("x", 0.0)), 0.0, float(wall.get("z", 0.0))),
			Vector3(float(wall.get("width", 0.2)), 0.0, float(wall.get("depth", 0.2))))
		bounds = bounds.merge(wall_bounds) if initialized else wall_bounds
		initialized = true
	if not initialized:
		return
	var size := Vector3(bounds.size.x, 0.18, bounds.size.z)
	var wall_height: float = plan.floor_height
	for wall: Dictionary in plan.interior_walls:
		wall_height = maxf(wall_height, float(wall.get("height", wall_height)))
	var center := Vector3(bounds.get_center().x, wall_height + size.y * 0.5, bounds.get_center().z)
	ceiling.mesh = _metric_box_mesh(size, center)
	ceiling.position = center
	ceiling.set_meta("ceiling_bottom_y", wall_height)
	ceiling.set_meta("ceiling_top_y", wall_height + size.y)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var collision := root.get_node_or_null("RoofCollision") as StaticBody3D
	if collision != null:
		collision.position = center
		var shape_node := collision.get_child(0) as CollisionShape3D
		if shape_node != null and shape_node.shape is BoxShape3D:
			(shape_node.shape as BoxShape3D).size = size

func _add_floor_box_with_separate_collision(
	root: Node3D,
	node_name: String,
	visual_size: Vector3,
	visual_position: Vector3,
	collision_size: Vector3,
	collision_position: Vector3,
	material: Material
) -> void:
	var floor := MeshInstance3D.new()
	floor.name = "Floor_%s" % node_name
	floor.mesh = _metric_box_mesh(visual_size, visual_position)
	floor.position = visual_position
	floor.material_override = material
	root.add_child(floor)

	var body := StaticBody3D.new()
	body.name = "FloorCollision_%s" % node_name
	var shape := BoxShape3D.new()
	shape.size = collision_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.position = collision_position
	body.add_child(collision)
	root.add_child(body)

func _add_floor_box(root: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material, with_collision: bool) -> void:
	var floor := MeshInstance3D.new()
	floor.name = "Floor_%s" % node_name
	floor.mesh = _metric_box_mesh(size, position)
	floor.position = position
	floor.material_override = material
	root.add_child(floor)
	if not with_collision:
		return
	var body := StaticBody3D.new()
	body.name = "FloorCollision_%s" % node_name
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.position = position
	body.add_child(collision)
	root.add_child(body)

func _build_boundary_walls(root: Node3D, plan: HousePlan) -> void:
	for wall in plan.boundary_walls:
		var x: float = float(wall.get("x", 0.0))
		var z: float = float(wall.get("z", 0.0))
		var width: float = float(wall.get("width", 1.0))
		var depth: float = float(wall.get("depth", 0.2))
		var height: float = float(wall.get("height", 2.4))
		if str(wall.get("type", "")) == "front_wall":
			var gate_width: float = 3.0
			var gate_start: float = x + width * 0.5 - gate_width * 0.5
			var gate_end: float = gate_start + gate_width
			_add_wall_box(root, x, z, gate_start - x, depth, height, 0.0, wall_material, "BoundaryWallLeft")
			_add_wall_box(root, gate_end, z, x + width - gate_end, depth, height, 0.0, wall_material, "BoundaryWallRight")
			_add_wall_box(root, gate_start, z, gate_width, depth, height - 2.0, 2.0, wall_material, "GateLintel")
		else:
			_add_wall_box(root, x, z, width, depth, height, 0.0, wall_material, "BoundaryWall")

func _build_interior_walls(root: Node3D, plan: HousePlan) -> void:
	for wall: Dictionary in plan.interior_walls:
		_build_wall_with_openings(root, wall, plan)


func _wall_face_materials(wall: Dictionary) -> Array:
	var wall_type: String = str(wall.get("type", ""))
	var positive_n_material: Material = wall_material
	var negative_n_material: Material = interior_wall_material
	if wall_type == "partition":
		positive_n_material = interior_wall_material
	return [
		positive_n_material,
		negative_n_material,
		reveal_wall_material,
		reveal_wall_material,
		reveal_wall_material,
		reveal_wall_material
	]


func _build_wall_with_openings(root: Node3D, wall: Dictionary, plan: HousePlan) -> void:
	var axis: int = int(wall.get("axis", 0))
	var horizontal: bool = axis == 0
	var span: Vector2 = HouseWallGeometry.wall_span(wall, plan.interior_walls)
	var start: float = span.x
	var length: float = span.y - span.x
	var wall_position: float = float(wall.get("z", 0.0)) if horizontal else float(wall.get("x", 0.0))
	var height: float = float(wall.get("height", plan.floor_height))
	var wall_finish: float = start + length
	var openings: Array[Dictionary] = []
	var door_floor_offset: float = _door_floor_offset(plan)

	for door: Dictionary in plan.doors:
		if int(door.get("axis", -1)) != axis:
			continue
		var coordinate: float = float(door.get("z", 0.0)) if horizontal else float(door.get("x", 0.0))
		if absf(coordinate - wall_position) > HouseWallGeometry.wall_thickness(wall) + 0.08:
			continue
		var center: float = float(door.get("x", 0.0)) if horizontal else float(door.get("z", 0.0))
		openings.append({
			"start": center - float(door.get("width", 0.9)) * 0.5,
			"end": center + float(door.get("width", 0.9)) * 0.5,
			"bottom": 0.0,
			"top": float(door.get("height", 2.1)) + door_floor_offset,
			"kind": "door"
		})
	for window: Dictionary in plan.windows:
		if int(window.get("axis", -1)) != axis:
			continue
		var coordinate: float = float(window.get("z", 0.0)) if horizontal else float(window.get("x", 0.0))
		if absf(coordinate - wall_position) > HouseWallGeometry.wall_thickness(wall) + 0.08:
			continue
		var center: float = float(window.get("x", 0.0)) if horizontal else float(window.get("z", 0.0))
		var sill: float = float(window.get("sill_height", 0.9)) + door_floor_offset
		openings.append({
			"start": center - float(window.get("width", 1.0)) * 0.5,
			"end": center + float(window.get("width", 1.0)) * 0.5,
			"bottom": sill,
			"top": sill + float(window.get("height", 1.2)),
			"kind": "window"
		})
	openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["start"]) < float(b["start"]))

	var cursor: float = start
	var face_materials: Array = _wall_face_materials(wall)
	# Faixas auxiliares não pertencem ao volume da alvenaria; o sólido chega
	# continuamente ao topo definido pela planta sem segmentos sobrepostos.
	for opening: Dictionary in openings:
		var opening_start: float = clampf(float(opening["start"]), start, wall_finish)
		var opening_end: float = clampf(float(opening["end"]), start, wall_finish)
		if opening_end <= opening_start or opening_start < cursor:
			continue
		if opening_start > cursor:
			_add_wall_segment(
				root, wall, axis, cursor, opening_start, 0.0, height,
				face_materials
			)
		var lower: float = float(opening["bottom"])
		var upper: float = float(opening["top"])
		if lower > 0.0:
			_add_wall_segment(root, wall, axis, opening_start, opening_end, 0.0, lower, face_materials)
		if upper < height:
			_add_wall_segment(root, wall, axis, opening_start, opening_end, upper, height, face_materials)
		cursor = opening_end
	if cursor < wall_finish:
		_add_wall_segment(
			root, wall, axis, cursor, wall_finish, 0.0, height,
			face_materials
		)


func _add_wall_segment(
	root: Node3D,
	wall: Dictionary,
	_axis: int,
	start: float,
	finish: float,
	bottom: float,
	top: float,
	face_materials: Array
) -> void:
	if finish - start <= 0.001 or top - bottom <= 0.001:
		return
	var thickness: float = HouseWallGeometry.wall_thickness(wall)
	HouseWallGeometry.place_box_from_bounds(
		root,
		"WallSegment_%03d" % root.get_child_count(),
		wall,
		start,
		finish,
		bottom,
		top,
		-thickness * 0.5,
		thickness * 0.5,
		wall_material,
		true,
		true,
		face_materials
	)


func _build_interior_baseboards(root: Node3D, plan: HousePlan) -> void:
	var baseboard_index: int = 0
	for wall: Dictionary in plan.interior_walls:
		var wall_type: String = str(wall.get("type", ""))
		if wall_type not in ["facade", "rear", "left", "right", "partition"]:
			continue
		var axis: int = HouseWallGeometry.wall_axis(wall)
		var wall_t: float = HouseWallGeometry.wall_thickness(wall)
		var span: Vector2 = HouseWallGeometry.wall_span(wall, plan.interior_walls)
		var wall_start: float = span.x
		var wall_finish: float = span.y
		var wall_coordinate: float = float(wall.get("z", 0.0)) if axis == 0 else float(wall.get("x", 0.0))
		var floor_y: float = _door_floor_offset(plan)
		var face_bounds: Array[Vector2] = []
		if wall_type == "partition":
			face_bounds.append(Vector2(-wall_t * 0.5 - 0.0155, -wall_t * 0.5 - 0.0005))
			face_bounds.append(Vector2(wall_t * 0.5 + 0.0005, wall_t * 0.5 + 0.0155))
		else:
			face_bounds.append(Vector2(-wall_t * 0.5 - 0.0155, -wall_t * 0.5 - 0.0005))

		var door_openings: Array[Dictionary] = []
		for door: Dictionary in plan.doors:
			if int(door.get("axis", -1)) != axis:
				continue
			var door_coordinate: float = float(door.get("z", 0.0)) if axis == 0 else float(door.get("x", 0.0))
			if absf(door_coordinate - wall_coordinate) > wall_t + 0.08:
				continue
			var center_u: float = float(door.get("x", 0.0)) if axis == 0 else float(door.get("z", 0.0))
			var half_width: float = float(door.get("width", 0.9)) * 0.5
			door_openings.append({
				"start": center_u - half_width,
				"end": center_u + half_width
			})
		door_openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["start"]) < float(b["start"]))

		for side_index: int in range(face_bounds.size()):
			var n_bounds: Vector2 = face_bounds[side_index]
			var cursor: float = wall_start
			for opening: Dictionary in door_openings:
				var opening_start: float = clampf(float(opening["start"]), wall_start, wall_finish)
				var opening_end: float = clampf(float(opening["end"]), wall_start, wall_finish)
				if opening_end <= opening_start:
					continue
				if opening_start > cursor + 0.001:
					HouseWallGeometry.place_box_from_bounds(
						root, "InteriorBaseboard_%03d" % baseboard_index, wall,
						cursor, opening_start, floor_y, floor_y + 0.09,
						n_bounds.x, n_bounds.y, baseboard_material, false, true
					)
					baseboard_index += 1
				cursor = maxf(cursor, opening_end)
			if cursor < wall_finish - 0.001:
				HouseWallGeometry.place_box_from_bounds(
					root, "InteriorBaseboard_%03d" % baseboard_index, wall,
					cursor, wall_finish, floor_y, floor_y + 0.09,
					n_bounds.x, n_bounds.y, baseboard_material, false, true
				)
				baseboard_index += 1


func _add_wall_box(root: Node3D, x: float, z: float, width: float, depth: float, height: float, bottom: float, material: StandardMaterial3D, node_name: String) -> void:
	_add_box_with_collision(root, Vector3(width, height, depth), Vector3(x + width * 0.5, bottom + height * 0.5, z + depth * 0.5), material, node_name)

func _add_box_with_collision(root: Node3D, size: Vector3, position: Vector3, material: StandardMaterial3D, node_name: String) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = position
	mesh.material_override = material
	root.add_child(mesh)
	var body := StaticBody3D.new()
	body.name = "%sCollision" % node_name
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = position
	body.add_child(collision)
	root.add_child(body)



func _door_floor_offset(plan: HousePlan) -> float:
	return 0.14 if plan.typology == HousePlan.Typology.CASA_TERREA else 0.0

func _find_wall_for_opening(plan: HousePlan, axis: int, wall_coordinate: float) -> Dictionary:
	for wall: Dictionary in plan.interior_walls:
		if HouseWallGeometry.wall_axis(wall) != axis:
			continue
		var tolerance: float = HouseWallGeometry.wall_thickness(wall) * 0.5 + 0.025
		if absf(wall_coordinate - HouseWallGeometry.wall_plane(wall)) <= tolerance:
			return wall
	return {}

func _build_doors(root: Node3D, plan: HousePlan) -> void:
	var floor_offset: float = _door_floor_offset(plan)
	for door: Dictionary in plan.doors:
		var width: float = float(door.get("width", 0.9))
		var height: float = float(door.get("height", 2.1))
		var axis: int = int(door.get("axis", 0))
		var coordinate: float = float(door.get("z", 0.0)) if axis == 0 else float(door.get("x", 0.0))
		var wall: Dictionary = _find_wall_for_opening(plan, axis, coordinate)
		if wall.is_empty():
			push_warning("HouseMeshBuilder: parede da porta %s não encontrada" % str(door.get("uuid", "")))
			continue

		var uuid: String = str(door.get("uuid", "unknown"))
		var u_center: float = float(door.get("x", 0.0)) if axis == 0 else float(door.get("z", 0.0))
		var u_min: float = u_center - width * 0.5
		var u_max: float = u_center + width * 0.5
		var wall_t: float = HouseWallGeometry.wall_thickness(wall)
		var frame_width: float = 0.045
		var leaf_top_clearance: float = 0.004
		var leaf_base_clearance: float = 0.004
		var leaf_side_clearance: float = 0.004
		var leaf_height: float = height - frame_width - leaf_top_clearance - leaf_base_clearance
		var leaf_width: float = width - 2.0 * (frame_width + leaf_side_clearance)
		var u_sign: float = HouseWallGeometry.local_u_sign(wall)
		var hinge_u: float = u_min + frame_width + leaf_side_clearance if u_sign > 0.0 else u_max - frame_width - leaf_side_clearance
		var far_u: float = hinge_u + u_sign * leaf_width
		var leaf_u_min: float = minf(hinge_u, far_u)
		var leaf_u_max: float = maxf(hinge_u, far_u)
		var leaf_y_min: float = floor_offset + leaf_base_clearance
		var leaf_y_max: float = floor_offset + height - frame_width - leaf_top_clearance
		var inward_depth: float = 0.045

		# A folha e o corpo físico compartilham exatamente o mesmo pivô de dobradiça.
		var pivot := ProceduralDoor.new()
		pivot.name = "Door_%s" % uuid
		pivot.persistent_type = "porta"
		pivot.persistent_uuid = uuid
		pivot.closed_rotation_y = HouseWallGeometry.local_yaw(wall)
		pivot.rotation.y = pivot.closed_rotation_y
		pivot.open_angle_degrees = -95.0
		pivot.interaction_offset = Vector3(
			leaf_width * 0.5,
			(leaf_y_min + leaf_y_max) * 0.5 - floor_offset,
			0.0
		)
		pivot.position = HouseWallGeometry.to_world(wall, hinge_u, floor_offset, 0.0)
		pivot.set_meta("door_uuid", uuid)
		pivot.set_meta("opening_u_min", u_min)
		pivot.set_meta("opening_u_max", u_max)
		pivot.set_meta("opening_y_min", floor_offset)
		pivot.set_meta("opening_y_max", floor_offset + height)
		pivot.set_meta("hinge_u", hinge_u)
		pivot.set_meta("leaf_u_min", leaf_u_min)
		pivot.set_meta("leaf_u_max", leaf_u_max)
		pivot.set_meta("wall_axis", axis)
		pivot.set_meta("wall_type", str(wall.get("type", "")))
		pivot.set_locked(false)
		pivot.set_open(false)

		# Madeira de nogueira escurecida; mantém a textura procedural da madeira.
		var door_surface_material := wood_material.duplicate() as StandardMaterial3D
		door_surface_material.albedo_color = Color(0.24, 0.115, 0.050, 1.0)
		door_surface_material.roughness = 0.82

		# Folha de madeira com folga de 4 mm, encaixada entre os montantes.
		var leaf := HouseWallGeometry.place_local_box_from_bounds(
			pivot, "DoorLeaf", wall, hinge_u, floor_offset, 0.0,
			leaf_u_min, leaf_u_max, leaf_y_min, leaf_y_max,
			-inward_depth * 0.5, inward_depth * 0.5, door_surface_material
		)
		if leaf != null:
			leaf.set_meta("door_uuid", uuid)
			leaf.set_meta("leaf_width", leaf_width)
			leaf.set_meta("leaf_height", leaf_height)

		_build_door_panels(pivot, wall, hinge_u, floor_offset, leaf_u_min, leaf_u_max, leaf_y_min, leaf_y_max, inward_depth, door_surface_material)
		_build_door_hardware(pivot, wall, hinge_u, floor_offset, leaf_u_min, leaf_u_max, leaf_y_min, leaf_y_max, inward_depth)

		var door_body := AnimatableBody3D.new()
		door_body.name = "DoorCollision"
		door_body.sync_to_physics = true
		door_body.collision_layer = 1
		door_body.collision_mask = 1
		var actual_leaf_height: float = leaf_y_max - leaf_y_min
		var door_shape := BoxShape3D.new()
		door_shape.size = Vector3(leaf_width, actual_leaf_height, inward_depth)
		var door_collision := CollisionShape3D.new()
		door_collision.name = "DoorLeafCollisionShape"
		door_collision.shape = door_shape
		door_collision.position = Vector3(
			leaf_width * 0.5,
			(leaf_y_min + leaf_y_max) * 0.5 - floor_offset,
			0.0
		)
		door_body.add_child(door_collision)
		pivot.add_child(door_body)
		root.add_child(pivot)

		_build_door_static_frame(root, wall, uuid, u_min, u_max, floor_offset, height, frame_width)
		var threshold_name: String = "EntryThreshold" if str(door.get("type", "")) == "entrance" else "DoorThreshold_%s" % uuid
		# Soleira visível flush com o piso acabado: 22 mm sobre a cota da fundação.
		HouseWallGeometry.place_box_from_bounds(
			root, threshold_name, wall,
			u_min - 0.03, u_max + 0.03,
			floor_offset - 0.022, floor_offset,
			-wall_t * 0.5, wall_t * 0.5 + 0.30,
			concrete_material, false, false
		)
		if str(door.get("type", "")) == "entrance":
			# A soleira prolonga a fundação por 30 cm, ligando a varanda à parede.
			# A superfície superior coincide com Y=floor_offset; o collider
			# encosta na fundação interna e na plataforma da varanda.
			HouseWallGeometry.place_box_from_bounds(
				root, "EntryThresholdBase", wall,
				u_min - 0.03, u_max + 0.03,
				-0.10, floor_offset - 0.006,
				wall_t * 0.5, wall_t * 0.5 + 0.30,
				concrete_material, false, false
			)
			HouseWallGeometry.add_collision_from_bounds(
				root, "EntryThresholdCollision", wall,
				u_min - 0.03, u_max + 0.03,
				-0.10, floor_offset,
				wall_t * 0.5, wall_t * 0.5 + 0.30
			)

func _build_door_static_frame(
	root: Node3D,
	wall: Dictionary,
	uuid: String,
	u_min: float,
	u_max: float,
	floor_y: float,
	height: float,
	frame_width: float
) -> void:
	var wall_t: float = HouseWallGeometry.wall_thickness(wall)
	var frame_material := wood_material.duplicate() as StandardMaterial3D
	frame_material.albedo_color = Color(0.19, 0.085, 0.038, 1.0)
	frame_material.roughness = 0.84
	var frame_n_min: float = -wall_t * 0.5
	var frame_n_max: float = wall_t * 0.5
	HouseWallGeometry.place_box_from_bounds(
		root, "DoorFrameLeft_%s" % uuid, wall,
		u_min, u_min + frame_width, floor_y, floor_y + height - frame_width,
		frame_n_min, frame_n_max, frame_material
	)
	HouseWallGeometry.place_box_from_bounds(
		root, "DoorFrameRight_%s" % uuid, wall,
		u_max - frame_width, u_max, floor_y, floor_y + height - frame_width,
		frame_n_min, frame_n_max, frame_material
	)
	# Verga simétrica: centralizada e prolongada pela largura do frame em cada lado.
	var header := HouseWallGeometry.place_box_from_bounds(
		root, "DoorFrameHeader_%s" % uuid, wall,
		u_min, u_max, floor_y + height - frame_width, floor_y + height,
		frame_n_min, frame_n_max, frame_material
	)
	if header != null:
		header.set_meta("opening_center_u", (u_min + u_max) * 0.5)
		header.set_meta("opening_width", u_max - u_min)

	# Alisares em relevo, com offset explícito nas duas faces da alvenaria.
	var casing_width: float = 0.06
	var casing_depth: float = 0.016
	for face_index: int in 2:
		var face_n: float = wall_t * 0.5 + 0.002 if face_index == 0 else -wall_t * 0.5 - 0.002
		var casing_n_min: float = face_n - casing_depth * 0.5
		var casing_n_max: float = face_n + casing_depth * 0.5
		var side_suffix: String = "Outer" if face_index == 0 else "Inner"
		for side_index: int in 2:
			var casing_u_min: float = u_min - casing_width if side_index == 0 else u_max
			var casing_u_max: float = u_min if side_index == 0 else u_max + casing_width
			HouseWallGeometry.place_box_from_bounds(
				root, "DoorArchitrave_%s_%s_%d" % [side_suffix, uuid, side_index], wall,
				casing_u_min, casing_u_max, floor_y, floor_y + height,
				casing_n_min, casing_n_max, trim_material
			)
		HouseWallGeometry.place_box_from_bounds(
			root, "DoorArchitraveTop_%s_%s" % [side_suffix, uuid], wall,
			u_min - casing_width, u_max + casing_width,
			floor_y + height, floor_y + height + casing_width,
			casing_n_min, casing_n_max, trim_material
		)

func _build_door_panels(
	pivot: ProceduralDoor,
	wall: Dictionary,
	hinge_u: float,
	floor_y: float,
	leaf_u_min: float,
	leaf_u_max: float,
	leaf_y_min: float,
	leaf_y_max: float,
	leaf_depth: float,
	door_surface_material: StandardMaterial3D
) -> void:
	# Painéis com duas tonalidades e bordas mais escuras para simular rebaixo.
	var panel_material := door_surface_material.duplicate() as StandardMaterial3D
	panel_material.albedo_color = Color(0.31, 0.155, 0.070, 1.0)
	panel_material.roughness = 0.78
	var panel_inset_material := door_surface_material.duplicate() as StandardMaterial3D
	panel_inset_material.albedo_color = Color(0.36, 0.19, 0.088, 1.0)
	panel_inset_material.roughness = 0.86
	var panel_trim_material := door_surface_material.duplicate() as StandardMaterial3D
	panel_trim_material.albedo_color = Color(0.15, 0.065, 0.028, 1.0)
	panel_trim_material.roughness = 0.88

	var panel_count_columns: int = 2
	var panel_count_rows: int = 3
	var horizontal_margin: float = 0.075
	var vertical_margin: float = 0.075
	var column_gap: float = 0.055
	var row_gap: float = 0.055
	var usable_width: float = leaf_u_max - leaf_u_min - horizontal_margin * 2.0 - column_gap
	var usable_height: float = leaf_y_max - leaf_y_min - vertical_margin * 2.0 - row_gap * 2.0
	var panel_width: float = usable_width / float(panel_count_columns)
	var panel_height: float = usable_height / float(panel_count_rows)
	var local_u_sign: float = HouseWallGeometry.local_u_sign(wall)

	for face_index: int in 2:
		var face_sign: float = 1.0 if face_index == 0 else -1.0
		var face_n: float = face_sign * (leaf_depth * 0.5 + 0.005)
		var face_n_min: float = face_n - 0.003
		var face_n_max: float = face_n + 0.003
		for row_index: int in panel_count_rows:
			for column_index: int in panel_count_columns:
				var panel_u_min: float = leaf_u_min + horizontal_margin + float(column_index) * (panel_width + column_gap)
				var panel_u_max: float = panel_u_min + panel_width
				var panel_bottom: float = leaf_y_min + vertical_margin + float(row_index) * (panel_height + row_gap)
				var panel_top: float = panel_bottom + panel_height
				HouseWallGeometry.place_local_box_from_bounds(
					pivot,
					"DoorPanel_%d_%d_%d" % [face_index, row_index, column_index],
					wall, hinge_u, floor_y, 0.0,
					panel_u_min + 0.012, panel_u_max - 0.012,
					panel_bottom + 0.012, panel_top - 0.012,
					face_n_min, face_n_max, panel_material
				)
				# Face central ligeiramente avançada: cria leitura de painel entalhado.
				HouseWallGeometry.place_local_box_from_bounds(
					pivot,
					"DoorPanelInset_%d_%d_%d" % [face_index, row_index, column_index],
					wall, hinge_u, floor_y, 0.0,
					panel_u_min + 0.045, panel_u_max - 0.045,
					panel_bottom + 0.045, panel_top - 0.045,
					face_n_min + face_sign * 0.004, face_n_max + face_sign * 0.004,
					panel_inset_material
				)
				_add_door_panel_moulding(
					pivot, wall, hinge_u, floor_y,
					panel_u_min, panel_u_max, panel_bottom, panel_top,
					face_n_min, face_n_max,
					"DoorPanelTrim_%d_%d_%d" % [face_index, row_index, column_index],
					panel_trim_material
				)

	# Chapa metálica inferior com quatro parafusos redondos.
	var kickplate_material := metal_material.duplicate() as StandardMaterial3D
	kickplate_material.albedo_color = Color(0.24, 0.25, 0.26, 1.0)
	kickplate_material.metallic = 0.72
	kickplate_material.roughness = 0.48
	var kickplate_width: float = minf(leaf_u_max - leaf_u_min - 0.16, 0.68)
	var kickplate_center: float = (leaf_u_min + leaf_u_max) * 0.5
	var rivet_mesh := CylinderMesh.new()
	rivet_mesh.top_radius = 0.006
	rivet_mesh.bottom_radius = 0.006
	rivet_mesh.height = 0.004
	rivet_mesh.radial_segments = 10
	for face_index: int in 2:
		var face_sign: float = 1.0 if face_index == 0 else -1.0
		var face_n: float = face_sign * (leaf_depth * 0.5 + 0.010)
		HouseWallGeometry.place_local_box_from_bounds(
			pivot, "DoorKickPlate_%d" % face_index, wall, hinge_u, floor_y, 0.0,
			kickplate_center - kickplate_width * 0.5, kickplate_center + kickplate_width * 0.5,
			leaf_y_min + 0.035, leaf_y_min + 0.145,
			face_n - 0.003, face_n + 0.003, kickplate_material
		)
		for rivet_index: int in 4:
			var rivet_u: float = kickplate_center + (-1.0 if rivet_index % 2 == 0 else 1.0) * (kickplate_width * 0.5 - 0.025)
			var rivet_y: float = leaf_y_min + (0.055 if rivet_index < 2 else 0.125)
			var rivet := MeshInstance3D.new()
			rivet.name = "DoorKickPlateRivet_%d_%d" % [face_index, rivet_index]
			rivet.mesh = rivet_mesh
			rivet.rotation.x = PI * 0.5
			rivet.position = Vector3(
				local_u_sign * (rivet_u - hinge_u),
				rivet_y - floor_y,
				-face_n - face_sign * 0.005
			)
			rivet.material_override = metal_material
			pivot.add_child(rivet)

	# Olho mágico circular em metal escovado, com lente escura nas duas faces.
	var viewer_u: float = (leaf_u_min + leaf_u_max) * 0.5
	var viewer_y: float = minf(leaf_y_max - 0.22, floor_y + 1.52)
	var viewer_ring_mesh := CylinderMesh.new()
	viewer_ring_mesh.top_radius = 0.026
	viewer_ring_mesh.bottom_radius = 0.026
	viewer_ring_mesh.height = 0.008
	viewer_ring_mesh.radial_segments = 20
	var viewer_lens_mesh := CylinderMesh.new()
	viewer_lens_mesh.top_radius = 0.014
	viewer_lens_mesh.bottom_radius = 0.014
	viewer_lens_mesh.height = 0.004
	viewer_lens_mesh.radial_segments = 20
	var viewer_lens_material := _make_material(Color(0.012, 0.020, 0.028, 1.0), 0.16)
	viewer_lens_material.metallic = 0.18
	for face_index: int in 2:
		var face_sign: float = 1.0 if face_index == 0 else -1.0
		var face_n: float = face_sign * (leaf_depth * 0.5 + 0.010)
		var viewer_ring := MeshInstance3D.new()
		viewer_ring.name = "DoorViewerBezel_%d" % face_index
		viewer_ring.mesh = viewer_ring_mesh
		viewer_ring.rotation.x = PI * 0.5
		viewer_ring.position = Vector3(
			local_u_sign * (viewer_u - hinge_u),
			viewer_y - floor_y,
			-face_n - face_sign * 0.004
		)
		viewer_ring.material_override = metal_material
		pivot.add_child(viewer_ring)
		var viewer_lens := MeshInstance3D.new()
		viewer_lens.name = "DoorViewerLens_%d" % face_index
		viewer_lens.mesh = viewer_lens_mesh
		viewer_lens.rotation.x = PI * 0.5
		viewer_lens.position = Vector3(
			local_u_sign * (viewer_u - hinge_u),
			viewer_y - floor_y,
			-face_n - face_sign * 0.010
		)
		viewer_lens.material_override = viewer_lens_material
		pivot.add_child(viewer_lens)

func _add_door_panel_moulding(
	pivot: ProceduralDoor,
	wall: Dictionary,
	hinge_u: float,
	floor_y: float,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	n_min: float,
	n_max: float,
	prefix: String,
	moulding_material: Material
) -> void:
	var moulding_width: float = 0.012
	for side_index: int in 2:
		var side_u: float = u_min if side_index == 0 else u_max - moulding_width
		var depth_offset: float = 0.002 if n_min > 0.0 else -0.002
		HouseWallGeometry.place_local_box_from_bounds(
			pivot, "%s_V_%d" % [prefix, side_index], wall, hinge_u, floor_y, 0.0,
			side_u, side_u + moulding_width, y_min, y_max, n_min + depth_offset, n_max + depth_offset, moulding_material
		)
	for side_index: int in 2:
		var side_y: float = y_min if side_index == 0 else y_max - moulding_width
		var depth_offset: float = 0.002 if n_min > 0.0 else -0.002
		HouseWallGeometry.place_local_box_from_bounds(
			pivot, "%s_H_%d" % [prefix, side_index], wall, hinge_u, floor_y, 0.0,
			u_min, u_max, side_y, side_y + moulding_width, n_min + depth_offset, n_max + depth_offset, moulding_material
		)

func _build_door_hardware(
	pivot: ProceduralDoor,
	wall: Dictionary,
	hinge_u: float,
	floor_y: float,
	leaf_u_min: float,
	leaf_u_max: float,
	leaf_y_min: float,
	leaf_y_max: float,
	leaf_depth: float
) -> void:
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.012
	barrel_mesh.bottom_radius = 0.012
	barrel_mesh.height = 0.11
	barrel_mesh.radial_segments = 10
	var hinge_heights: Array[float] = [floor_y + 0.20, floor_y + 1.05, floor_y + 1.90]
	for hinge_index: int in hinge_heights.size():
		var hinge_y: float = hinge_heights[hinge_index]
		var barrel := MeshInstance3D.new()
		barrel.name = "DoorHingeBarrel_%d" % hinge_index
		barrel.mesh = barrel_mesh
		barrel.position = Vector3(0.0, hinge_y - floor_y, 0.0)
		barrel.material_override = metal_material
		pivot.add_child(barrel)
		for face_index: int in 2:
			var face_n: float = leaf_depth * 0.5 + 0.004 if face_index == 0 else -leaf_depth * 0.5 - 0.004
			var face_n_min: float = face_n - 0.003
			var face_n_max: float = face_n + 0.003
			HouseWallGeometry.place_local_box_from_bounds(
				pivot, "DoorHingePlate_%d_%d" % [hinge_index, face_index],
				wall, hinge_u, floor_y, 0.0,
				hinge_u - 0.020, hinge_u + 0.020,
				hinge_y - 0.050, hinge_y + 0.050,
				face_n_min, face_n_max, metal_material
			)

	var u_sign: float = HouseWallGeometry.local_u_sign(wall)
	var handle_u: float = leaf_u_max - 0.085 if u_sign > 0.0 else leaf_u_min + 0.085
	var handle_y: float = floor_y + 1.00
	var handle_rosette_mesh := CylinderMesh.new()
	handle_rosette_mesh.top_radius = 0.028
	handle_rosette_mesh.bottom_radius = 0.028
	handle_rosette_mesh.height = 0.008
	handle_rosette_mesh.radial_segments = 16
	for face_index: int in 2:
		var face_n: float = leaf_depth * 0.5 + 0.006 if face_index == 0 else -leaf_depth * 0.5 - 0.006
		HouseWallGeometry.place_local_box_from_bounds(
			pivot, "DoorLockPlate_%d" % face_index,
			wall, hinge_u, floor_y, 0.0,
			handle_u - 0.025, handle_u + 0.025,
			handle_y - 0.085, handle_y + 0.085,
			face_n - 0.004, face_n + 0.004, metal_material
		)
		var handle_rosette := MeshInstance3D.new()
		handle_rosette.name = "DoorHandleRosette_%d" % face_index
		handle_rosette.mesh = handle_rosette_mesh
		handle_rosette.rotation.x = PI * 0.5
		handle_rosette.position = Vector3(
			HouseWallGeometry.local_u_sign(wall) * (handle_u - hinge_u),
			handle_y - floor_y,
			-face_n - (1.0 if face_index == 0 else -1.0) * 0.004
		)
		handle_rosette.material_override = metal_material
		pivot.add_child(handle_rosette)
		var lever_mesh := CylinderMesh.new()
		lever_mesh.top_radius = 0.009
		lever_mesh.bottom_radius = 0.009
		lever_mesh.height = 0.12
		lever_mesh.radial_segments = 10
		var lever := MeshInstance3D.new()
		lever.name = "DoorLever_%d" % face_index
		lever.mesh = lever_mesh
		lever.rotation.z = PI * 0.5
		lever.position = Vector3(
			HouseWallGeometry.local_u_sign(wall) * (handle_u - hinge_u),
			handle_y - floor_y,
			-face_n
		)
		lever.material_override = metal_material
		pivot.add_child(lever)
		var key_mesh := CylinderMesh.new()
		key_mesh.top_radius = 0.006
		key_mesh.bottom_radius = 0.006
		key_mesh.height = 0.006
		key_mesh.radial_segments = 8
		var keyhole := MeshInstance3D.new()
		keyhole.name = "DoorKeyCylinder_%d" % face_index
		keyhole.mesh = key_mesh
		keyhole.rotation.x = PI * 0.5
		keyhole.position = Vector3(
			HouseWallGeometry.local_u_sign(wall) * (handle_u - hinge_u),
			handle_y - floor_y - 0.035,
			-face_n
		)
		keyhole.material_override = metal_material
		pivot.add_child(keyhole)

func _build_windows(root: Node3D, plan: HousePlan) -> void:
	for window: Dictionary in plan.windows:
		var width: float = float(window.get("width", 1.0))
		var height: float = float(window.get("height", 1.2))
		var sill: float = float(window.get("sill_height", 0.9))
		var axis: int = int(window.get("axis", 0))
		var wall_coordinate: float = float(window.get("z", 0.0)) if axis == 0 else float(window.get("x", 0.0))
		var wall: Dictionary = _find_wall_for_opening(plan, axis, wall_coordinate)
		if wall.is_empty():
			push_warning("HouseMeshBuilder: parede da janela %s não encontrada" % str(window.get("uuid", "")))
			continue
		var uuid: String = str(window.get("uuid", "unknown"))
		var u_center: float = float(window.get("x", 0.0)) if axis == 0 else float(window.get("z", 0.0))
		var u_min: float = u_center - width * 0.5
		var u_max: float = u_center + width * 0.5
		var floor_offset: float = _door_floor_offset(plan)
		var y_min: float = sill + floor_offset
		var y_max: float = y_min + height
		var wall_t: float = HouseWallGeometry.wall_thickness(wall)
		var frame_width: float = 0.045
		# A esquadria fica deslocada para a face externa: restam 8 cm de
		# alvenaria/requadro entre seu plano interno e a face interna da parede.
		var frame_n_min: float = maxf(-0.02, -wall_t * 0.5 + 0.01)
		var frame_n_max: float = minf(0.06, wall_t * 0.5 - 0.01)
		var window_node := ProceduralWindow.new()
		window_node.name = "Window_%s" % uuid
		HouseWallGeometry.orient_node(window_node, wall, u_center, (y_min + y_max) * 0.5, 0.0)
		window_node.persistent_uuid = uuid
		window_node.set_meta("persistent_type", "janela")
		window_node.set_meta("persistent_uuid", uuid)
		window_node.set_meta("window_sill_y", y_min)
		window_node.set_meta("window_top_y", y_max)
		window_node.set_meta("opening_u_min", u_min)
		window_node.set_meta("opening_u_max", u_max)
		root.add_child(window_node)

		# Marco de quatro lados: todos os bounds terminam exatamente no vão.
		HouseWallGeometry.place_local_box_from_bounds(
			window_node, "WindowFrameLeft", wall, u_center, (y_min + y_max) * 0.5, 0.0,
			u_min, u_min + frame_width, y_min, y_max, frame_n_min, frame_n_max, metal_material
		)
		HouseWallGeometry.place_local_box_from_bounds(
			window_node, "WindowFrameRight", wall, u_center, (y_min + y_max) * 0.5, 0.0,
			u_max - frame_width, u_max, y_min, y_max, frame_n_min, frame_n_max, metal_material
		)
		HouseWallGeometry.place_local_box_from_bounds(
			window_node, "WindowFrameBottom", wall, u_center, (y_min + y_max) * 0.5, 0.0,
			u_min + frame_width, u_max - frame_width, y_min, y_min + frame_width, frame_n_min, frame_n_max, metal_material
		)
		HouseWallGeometry.place_local_box_from_bounds(
			window_node, "WindowFrameTop", wall, u_center, (y_min + y_max) * 0.5, 0.0,
			u_min + frame_width, u_max - frame_width, y_max - frame_width, y_max, frame_n_min, frame_n_max, metal_material
		)

		# Trilhos inferior e superior em duas pistas separadas.
		for track_index: int in 2:
			var track_n: float = -0.006 if track_index == 0 else 0.034
			HouseWallGeometry.place_local_box_from_bounds(
				window_node, "WindowTrackBottom_%d" % track_index, wall, u_center, (y_min + y_max) * 0.5, 0.0,
				u_min + frame_width, u_max - frame_width,
				y_min + 0.012, y_min + 0.035,
				track_n - 0.012, track_n + 0.012, metal_material
			)
			HouseWallGeometry.place_local_box_from_bounds(
				window_node, "WindowTrackTop_%d" % track_index, wall, u_center, (y_min + y_max) * 0.5, 0.0,
				u_min + frame_width, u_max - frame_width,
				y_max - 0.035, y_max - 0.012,
				track_n - 0.012, track_n + 0.012, metal_material
			)

		var center_u: float = (u_min + u_max) * 0.5
		_build_window_sliding_leaf(
			window_node, wall, uuid, "Front",
			u_center, (y_min + y_max) * 0.5,
			u_min + frame_width, center_u + 0.018, y_min + frame_width, y_max - frame_width,
			0.036
		)
		_build_window_sliding_leaf(
			window_node, wall, uuid, "Rear",
			u_center, (y_min + y_max) * 0.5,
			center_u - 0.018, u_max - frame_width, y_min + frame_width, y_max - frame_width,
			-0.004
		)
		HouseWallGeometry.place_local_box_from_bounds(
			window_node, "WindowCentralLatch", wall, u_center, (y_min + y_max) * 0.5, 0.0,
			center_u - 0.018, center_u + 0.018,
			(y_min + y_max) * 0.5 - 0.055, (y_min + y_max) * 0.5 + 0.055,
			0.028, 0.042, metal_material
		)

		# Peitoril maciço; a pingadeira avança 5 cm para fora e 3 cm nas laterais.
		HouseWallGeometry.place_box_from_bounds(
			root, "WindowSill_%s" % uuid, wall,
			u_min - 0.03, u_max + 0.03,
			y_min - 0.060, y_min + 0.004,
			wall_t * 0.5 - 0.004, wall_t * 0.5 + 0.050,
			concrete_material, false, false
		)
		HouseWallGeometry.place_box_from_bounds(
			root, "WindowSillDripEdge_%s" % uuid, wall,
			u_min - 0.03, u_max + 0.03,
			y_min - 0.060, y_min - 0.044,
			wall_t * 0.5 + 0.045, wall_t * 0.5 + 0.058,
			trim_material
		)

		_build_window_security_grille(root, wall, uuid, u_center, u_min, u_max, y_min, y_max, wall_t)

func _build_window_sliding_leaf(
	window_node: Node3D,
	wall: Dictionary,
	uuid: String,
	leaf_suffix: String,
	u_origin: float,
	y_origin: float,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	leaf_n: float
) -> void:
	var leaf_frame: float = 0.022
	var n_min: float = leaf_n - 0.006
	var n_max: float = leaf_n + 0.006
	var prefix: String = "WindowLeaf%s" % leaf_suffix
	for side_index: int in 2:
		var side_u_min: float = u_min if side_index == 0 else u_max - leaf_frame
		HouseWallGeometry.place_local_box_from_bounds(
			window_node, "%sFrameSide_%d" % [prefix, side_index], wall, u_origin, y_origin, 0.0,
			side_u_min, side_u_min + leaf_frame, y_min, y_max, n_min, n_max, metal_material
		)
	for side_index: int in 2:
		var side_y_min: float = y_min if side_index == 0 else y_max - leaf_frame
		HouseWallGeometry.place_local_box_from_bounds(
			window_node, "%sFrameRail_%d" % [prefix, side_index], wall, u_origin, y_origin, 0.0,
			u_min, u_max, side_y_min, side_y_min + leaf_frame, n_min, n_max, metal_material
		)
	var glass_u_min: float = u_min + leaf_frame
	var glass_u_max: float = u_max - leaf_frame
	var glass_y_min: float = y_min + leaf_frame
	var glass_y_max: float = y_max - leaf_frame
	var glass_name: String = "BreakableGlass" if leaf_suffix == "Front" else "BreakableGlassRear"
	var pane := HouseWallGeometry.place_local_box_from_bounds(
		window_node, glass_name, wall, u_origin, y_origin, 0.0,
		glass_u_min, glass_u_max, glass_y_min, glass_y_max,
		leaf_n - 0.004, leaf_n + 0.004, glass_material
	)
	if pane != null:
		pane.set_meta("window_uuid", uuid)
		pane.set_meta("breakable", true)
		pane.set_meta("sliding_leaf", leaf_suffix)

		# O vidro mantém um collider independente, que pode ser desativado
		# quando o estado persistente da janela marcar a folha como quebrada.
		var glass_body := StaticBody3D.new()
		glass_body.name = "%sCollision" % glass_name
		glass_body.collision_layer = 1
		glass_body.collision_mask = 1
		glass_body.set_meta("window_uuid", uuid)
		glass_body.set_meta("breakable", true)
		var glass_shape := BoxShape3D.new()
		glass_shape.size = Vector3(glass_u_max - glass_u_min, glass_y_max - glass_y_min, 0.008)
		var glass_collision := CollisionShape3D.new()
		glass_collision.name = "%sCollisionShape" % glass_name
		glass_collision.shape = glass_shape
		glass_collision.position = pane.position
		glass_body.add_child(glass_collision)
		window_node.add_child(glass_body)

func _build_window_security_grille(
	root: Node3D,
	wall: Dictionary,
	uuid: String,
	u_center: float,
	u_min: float,
	u_max: float,
	y_min: float,
	y_max: float,
	wall_t: float
) -> void:
	var grille_plane_n: float = wall_t * 0.5 + 0.045
	var grille := Node3D.new()
	grille.name = "WindowSecurityGrille_%s" % uuid
	HouseWallGeometry.orient_node(grille, wall, u_center, (y_min + y_max) * 0.5, grille_plane_n)
	grille.set_meta("window_uuid", uuid)
	grille.set_meta("barricadable", true)
	root.add_child(grille)

	var bar_n_min: float = grille_plane_n - 0.010
	var bar_n_max: float = grille_plane_n + 0.010
	var anchor_n_min: float = maxf(0.05, wall_t * 0.5 - 0.045)
	var anchor_n_max: float = wall_t * 0.5 + 0.055
	var frame_t: float = 0.025
	HouseWallGeometry.place_local_box_from_bounds(
		grille, "GrilleFrameLeft", wall, u_center, (y_min + y_max) * 0.5, grille_plane_n,
		u_min, u_min + frame_t, y_min, y_max, bar_n_min, bar_n_max, metal_material
	)
	HouseWallGeometry.place_local_box_from_bounds(
		grille, "GrilleFrameRight", wall, u_center, (y_min + y_max) * 0.5, grille_plane_n,
		u_max - frame_t, u_max, y_min, y_max, bar_n_min, bar_n_max, metal_material
	)
	HouseWallGeometry.place_local_box_from_bounds(
		grille, "GrilleFrameBottom", wall, u_center, (y_min + y_max) * 0.5, grille_plane_n,
		u_min + frame_t, u_max - frame_t, y_min, y_min + frame_t, bar_n_min, bar_n_max, metal_material
	)
	HouseWallGeometry.place_local_box_from_bounds(
		grille, "GrilleFrameTop", wall, u_center, (y_min + y_max) * 0.5, grille_plane_n,
		u_min + frame_t, u_max - frame_t, y_max - frame_t, y_max, bar_n_min, bar_n_max, metal_material
	)

	var bar_bottom: float = y_min + frame_t
	var bar_top: float = y_max - frame_t
	var bar_count: int = maxi(5, int(round((u_max - u_min) / 0.12)) + 1)
	for bar_index: int in bar_count:
		var bar_u: float = lerpf(u_min + frame_t, u_max - frame_t, float(bar_index) / float(bar_count - 1))
		var bar := HouseWallGeometry.place_local_box_from_bounds(
			grille, "GrilleVerticalBar_%02d" % bar_index,
			wall, u_center, (y_min + y_max) * 0.5, grille_plane_n,
			bar_u - 0.009, bar_u + 0.009,
			bar_bottom, bar_top, bar_n_min, bar_n_max, metal_material
		)
		if bar != null:
			bar.set_meta("vertical_bar", true)
			bar.set_meta("bar_length", bar_top - bar_bottom)
			bar.set_meta("window_sill_y", y_min)

	for rail_index: int in 2:
		var rail_y: float = lerpf(y_min + frame_t + 0.01, y_max - frame_t - 0.01, float(rail_index + 1) / 3.0)
		HouseWallGeometry.place_local_box_from_bounds(
			grille, "GrilleHorizontalBar_%d" % rail_index,
			wall, u_center, (y_min + y_max) * 0.5, grille_plane_n,
			u_min + frame_t, u_max - frame_t,
			rail_y - 0.010, rail_y + 0.010,
			bar_n_min - 0.002, bar_n_max + 0.002, metal_material
		)

	for anchor_index: int in 4:
		var anchor_u: float = u_min + 0.025 if anchor_index % 2 == 0 else u_max - 0.025
		var anchor_y: float = y_min + 0.10 if anchor_index < 2 else y_max - 0.10
		var anchor := HouseWallGeometry.place_local_box_from_bounds(
			grille, "GrilleWallAnchor_%d" % anchor_index,
			wall, u_center, (y_min + y_max) * 0.5, grille_plane_n,
			anchor_u - 0.025, anchor_u + 0.025,
			anchor_y - 0.018, anchor_y + 0.018,
			anchor_n_min, anchor_n_max, metal_material
		)
		if anchor != null:
			anchor.set_meta("anchored_into_masonry", true)


func _build_interactive_elements(root: Node3D, plan: HousePlan) -> void:
	for element: Dictionary in plan.interactive_elements:
		var element_type: String = str(element.get("type", ""))
		var element_id: String = str(element.get("uuid", "unknown"))
		var element_position := Vector3(float(element.get("x", 0.0)), 0.0, float(element.get("z", 0.0)))
		if element_type == "portao":
			var params: Dictionary = element.get("params", {})
			var width: float = float(params.get("width", 3.0))
			var height: float = float(params.get("height", 2.0))
			var gate := ProceduralGate.new()
			gate.name = "Gate_%s" % element_id
			gate.persistent_type = "portao"
			gate.persistent_uuid = element_id
			gate.position = element_position
			gate.slide_distance = width
			gate.interaction_offset = Vector3(0.0, height * 0.5, 0.0)

			var gate_panel := MeshInstance3D.new()
			gate_panel.name = "GateLowerSheet"
			var panel_box := BoxMesh.new()
			panel_box.size = Vector3(width - 0.12, height * 0.46, 0.045)
			gate_panel.mesh = panel_box
			gate_panel.position.y = height * 0.23
			gate_panel.material_override = metal_material
			gate.add_child(gate_panel)

			for rail_y: float in [0.06, height - 0.06]:
				var rail := MeshInstance3D.new()
				rail.name = "GateHorizontalRail"
				var rail_box := BoxMesh.new()
				rail_box.size = Vector3(width, 0.085, 0.09)
				rail.mesh = rail_box
				rail.position.y = rail_y
				rail.material_override = metal_material
				gate.add_child(rail)
			var mid_rail := MeshInstance3D.new()
			mid_rail.name = "GateMidRail"
			var mid_box := BoxMesh.new()
			mid_box.size = Vector3(width, 0.055, 0.075)
			mid_rail.mesh = mid_box
			mid_rail.position.y = height * 0.48
			mid_rail.material_override = metal_material
			gate.add_child(mid_rail)

			var slat_count: int = maxi(5, int(floor(width / 0.24)))
			for slat_index: int in slat_count:
				var slat := MeshInstance3D.new()
				slat.name = "GateVerticalSlat"
				var slat_box := BoxMesh.new()
				slat_box.size = Vector3(0.035, height * 0.48, 0.055)
				slat.mesh = slat_box
				slat.position = Vector3(-width * 0.5 + 0.12 + float(slat_index) * (width - 0.24) / float(maxi(1, slat_count - 1)), height * 0.74, 0.0)
				slat.material_override = metal_material
				gate.add_child(slat)

			var latch := MeshInstance3D.new()
			latch.name = "GateLatch"
			var latch_box := BoxMesh.new()
			latch_box.size = Vector3(0.10, 0.18, 0.08)
			latch.mesh = latch_box
			latch.position = Vector3(width * 0.5 - 0.16, height * 0.52, -0.055)
			latch.material_override = trim_material
			gate.add_child(latch)

			var gate_body := StaticBody3D.new()
			gate_body.name = "GateCollision"
			var gate_shape := BoxShape3D.new()
			gate_shape.size = Vector3(width, height, 0.07)
			var gate_collision := CollisionShape3D.new()
			gate_collision.shape = gate_shape
			gate_collision.position.y = height * 0.5
			gate_body.add_child(gate_collision)
			gate.add_child(gate_body)
			root.add_child(gate)

			_add_simple_box(root, "GateUpperTrack", Vector3(width + 0.18, 0.055, 0.08), Vector3(element_position.x, height + 0.035, element_position.z), metal_material)
			_add_simple_box(root, "GateLowerTrack", Vector3(width + 0.18, 0.035, 0.10), Vector3(element_position.x, 0.018, element_position.z), concrete_material)
		elif element_type == "switch":
			var switch_node := Node3D.new()
			switch_node.name = "Elem_%s" % element_id
			switch_node.position = element_position
			switch_node.add_child(Marker3D.new())
			root.add_child(switch_node)
		elif element_type == "guarda_corpo":
			var guard_node := Node3D.new()
			guard_node.name = "Elem_%s" % element_id
			guard_node.position = element_position
			var guard := MeshInstance3D.new()
			var guard_box := BoxMesh.new()
			guard_box.size = Vector3(float(element.get("params", {}).get("width", 3.0)), 1.0, 0.04)
			guard.mesh = guard_box
			guard.material_override = metal_material
			guard.position.y = 0.5
			guard_node.add_child(guard)
			root.add_child(guard_node)

func _add_simple_box(root: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.position = position
	instance.material_override = material
	root.add_child(instance)

func _build_anchors(root: Node3D, plan: HousePlan) -> void:
	for anchor in plan.anchors:
		var marker := Marker3D.new()
		marker.name = "Anchor_%s" % str(anchor.get("uuid", "unknown"))
		marker.position = Vector3(float(anchor.get("x", 0.0)), 0.0, float(anchor.get("z", 0.0)))
		marker.set_meta("anchor_type", anchor.get("type"))
		marker.set_meta("anchor_params", anchor.get("params", {}))
		root.add_child(marker)
