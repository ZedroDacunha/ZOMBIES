## Testes do HousePlan, HousePlanBuilder e HouseMeshBuilder.
##
## Validação das regras métricas do prompt:
## - Escala 1:1 (1 unidade = 1m)
## - Pé-direito 2.80–3.00 m
## - Espessura paredes 0.15 (interna) / 0.20 (externa)
## - Vãos de porta 0.90×2.10 (internas/entrada), 0.80×2.10 (banheiro)
## - Corredores mínimos 1.10 m
## - Determinismo por seed
## - Separação Estado/Visual
extends "res://addons/gut/test.gd"

var builder: HousePlanBuilder
var generated_scenes: Array[Node3D] = []

func before_each() -> void:
	builder = HousePlanBuilder.new()

func after_each() -> void:
	for generated_scene in generated_scenes:
		if is_instance_valid(generated_scene):
			remove_child(generated_scene)
			generated_scene.free()
	generated_scenes.clear()
	builder = null

func _build_terrea(seed: int = 42, uuid: String = "house-uuid-1", lot_width: float = 12.0, lot_depth: float = 14.0) -> HousePlan:
	return builder.build_casa_terrea(seed, uuid, lot_width, lot_depth)

func test_build_casa_terrea_returns_house_plan() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan is HousePlan)
	assert_false(plan.is_empty())

func test_plan_sets_typology_and_seed() -> void:
	var plan: HousePlan = _build_terrea(100, "uuid-x")
	assert_eq(plan.typology, HousePlan.Typology.CASA_TERREA)
	assert_eq(plan.seed, 100)
	assert_eq(plan.building_uuid, "uuid-x")

func test_floor_height_in_range() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.floor_height >= 2.80)
	assert_true(plan.floor_height <= 3.00)

func test_wall_thickness_values() -> void:
	var plan: HousePlan = _build_terrea()
	assert_eq(plan.inner_wall_thickness, 0.15)
	assert_eq(plan.outer_wall_thickness, 0.20)

func test_wall_spans_and_opening_faces_match_masonry() -> void:
	var plan: HousePlan = _build_terrea()
	var builder_mesh := HouseMeshBuilder.new()
	var scene: Node3D = builder_mesh.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for wall: Dictionary in plan.interior_walls:
		var span: Vector2 = HouseWallGeometry.wall_span(wall, plan.interior_walls)
		var intervals: Array[Vector2] = []
		for candidate: Node in scene.get_children():
			if not candidate.name.begins_with("WallSegment_"):
				continue
			if str(candidate.get_meta("wall_type", "")) != str(wall.get("type")):
				continue
			var axis: int = HouseWallGeometry.wall_axis(wall)
			var node := candidate as MeshInstance3D
			var plane: float = node.position.z if axis == 0 else node.position.x
			if absf(plane - HouseWallGeometry.wall_plane(wall)) > 0.001:
				continue
			var n_min: float = float(node.get_meta("wall_n_min"))
			var n_max: float = float(node.get_meta("wall_n_max"))
			assert_almost_eq(n_max - n_min, HouseWallGeometry.wall_thickness(wall), 0.002)
			assert_almost_eq(n_max + n_min, 0.0, 0.002)
			assert_eq(node.mesh.get_surface_count(), 6)
			var y_min: float = float(node.get_meta("wall_y_min"))
			var y_max: float = float(node.get_meta("wall_y_max"))
			if is_zero_approx(y_min) and is_equal_approx(y_max, float(wall.get("height"))):
				intervals.append(Vector2(float(node.get_meta("wall_u_min")), float(node.get_meta("wall_u_max"))))
		for opening: Dictionary in plan.doors + plan.windows:
			if int(opening.get("axis")) != HouseWallGeometry.wall_axis(wall):
				continue
			var axis: int = HouseWallGeometry.wall_axis(wall)
			var coordinate: float = float(opening.get("z")) if axis == 0 else float(opening.get("x"))
			if absf(coordinate - HouseWallGeometry.wall_plane(wall)) > HouseWallGeometry.wall_thickness(wall) * 0.5 + 0.025:
				continue
			var center: float = float(opening.get("x")) if axis == 0 else float(opening.get("z"))
			var half_width: float = float(opening.get("width")) * 0.5
			intervals.append(Vector2(center - half_width, center + half_width))
			_assert_opening_reveals(scene, wall, center - half_width, center + half_width,
				float(opening.get("sill_height", 0.0)), float(opening.get("height")), opening.has("sill_height"))
		intervals.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var cursor: float = span.x
		var total: float = 0.0
		for interval: Vector2 in intervals:
			assert_almost_eq(interval.x, cursor, 0.002)
			total += interval.y - interval.x
			cursor = interval.y
		assert_almost_eq(total, span.y - span.x, 0.002)

func _assert_opening_reveals(scene: Node3D, wall: Dictionary, left: float, right: float, sill: float, height: float, window: bool) -> void:
	# CASA_TERREA usa piso acabado a 0,14 m.
	var bottom: float = sill + 0.14 if window else 0.0
	var top: float = sill + 0.14 + height
	var found_left: bool = false
	var found_right: bool = false
	var found_bottom: bool = false
	var found_top: bool = false
	for candidate: Node in scene.get_children():
		if not candidate.name.begins_with("WallSegment_") or str(candidate.get_meta("wall_type", "")) != str(wall.get("type")):
			continue
		var node := candidate as MeshInstance3D
		var plane: float = node.position.z if HouseWallGeometry.wall_axis(wall) == 0 else node.position.x
		if absf(plane - HouseWallGeometry.wall_plane(wall)) > 0.001:
			continue
		var u_min: float = float(node.get_meta("wall_u_min"))
		var u_max: float = float(node.get_meta("wall_u_max"))
		var y_min: float = float(node.get_meta("wall_y_min"))
		var y_max: float = float(node.get_meta("wall_y_max"))
		found_left = found_left or (absf(u_max - left) < 0.001 and y_min <= bottom and y_max >= top)
		found_right = found_right or (absf(u_min - right) < 0.001 and y_min <= bottom and y_max >= top)
		if absf(u_min - left) < 0.001 and absf(u_max - right) < 0.001:
			found_bottom = found_bottom or absf(y_max - bottom) < 0.001
			found_top = found_top or absf(y_min - top) < 0.001
	assert_true(found_left)
	assert_true(found_right)
	assert_true(found_top)
	if window:
		assert_true(found_bottom)

func test_scale_is_1to1() -> void:
	# lot_width/depth em metros — 1 unidade = 1m
	var plan: HousePlan = _build_terrea(42, "u", 12.0, 14.0)
	assert_eq(plan.lot_width, 12.0)
	assert_eq(plan.lot_depth, 14.0)

func test_boundary_walls_present() -> void:
	var plan: HousePlan = _build_terrea()
	assert_eq(plan.boundary_wall_count(), 4)  # front, esq, dir, back

func test_boundary_walls_have_uuids() -> void:
	var plan: HousePlan = _build_terrea()
	for wall in plan.boundary_walls:
		assert_true(wall.has("uuid"))
		assert_false(wall.get("uuid").is_empty())

func test_rooms_have_uuids_and_dimensions() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.room_count() >= 4)
	for room in plan.rooms:
		assert_true(room.has("uuid"))
		assert_true(room.get("width") > 0.0)
		assert_true(room.get("depth") > 0.0)

func test_room_names_brazilian_typology() -> void:
	var plan: HousePlan = _build_terrea()
	var names: PackedStringArray = []
	for room in plan.rooms:
		names.append(room.get("name"))
	assert_true(names.has("sala"))
	assert_true(names.has("cozinha"))
	assert_true(names.has("quarto_1"))
	assert_true(names.has("banheiro"))
	assert_true(names.has("lavanderia"))
	assert_true(names.has("hall"))
	assert_eq(names.size(), 6)

func test_terrea_rooms_do_not_overlap_walls_or_each_other() -> void:
	for dimensions: Vector2 in [Vector2(8.8, 12.35), Vector2(12.0, 14.0), Vector2(7.0, 11.0)]:
		var plan: HousePlan = _build_terrea(42, "topology", dimensions.x, dimensions.y)
		var hall: Dictionary = plan.get_room_by_name("hall")
		assert_almost_eq(float(hall["width"]), 1.20, 0.001)
		var bounds: Array[AABB] = []
		for room: Dictionary in plan.rooms:
			var inner := AABB(Vector3(float(room["x"]), 0.0, float(room["z"])),
				Vector3(float(room["width"]), plan.floor_height, float(room["depth"]))).grow(-0.001)
			for other: AABB in bounds:
				assert_false(inner.intersects(other))
			bounds.append(inner)
			for wall: Dictionary in plan.interior_walls:
				var solid := AABB(Vector3(float(wall["x"]), 0.0, float(wall["z"])),
					Vector3(float(wall["width"]), float(wall["height"]), float(wall["depth"])))
				assert_false(inner.intersects(solid), "Parede invade " + str(room["name"]))
		var bathroom_has_hall_access: bool = false
		var bedroom_has_hall_access: bool = false
		for door: Dictionary in plan.doors:
			var a: Variant = door.get("room_a")
			var b: Variant = door.get("room_b")
			if a == 5 and b == 3:
				bathroom_has_hall_access = true
			if a == 5 and b == 2:
				bedroom_has_hall_access = true
		assert_true(bathroom_has_hall_access)
		assert_true(bedroom_has_hall_access)

func test_doors_have_required_keys() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.door_count() >= 3)
	for door in plan.doors:
		assert_true(door.has("uuid"))
		assert_true(door.has("width"))
		assert_true(door.has("height"))
		assert_true(door.has("axis"))

func test_entrance_door_van_dimensions() -> void:
	# Vão de porta de entrada/internas: 0.90 × 2.10
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	assert_eq(entrance.get("width"), 0.90)
	assert_eq(entrance.get("height"), 2.10)

func test_bathroom_door_van_dimensions() -> void:
	# Banheiro: 0.80 × 2.10
	var plan: HousePlan = _build_terrea()
	# Procura porta de interior com width 0.80 (banheiro)
	var found: bool = false
	for door in plan.doors:
		if door.get("width") == 0.80 and door.get("height") == 2.10:
			found = true
			break
	assert_true(found)

func test_interior_door_van_is_passable() -> void:
	# Vão de porta interna 0.90 ≥ 0.90, permitindo passagem
	var plan: HousePlan = _build_terrea()
	for door in plan.doors:
		if door.get("type") == "interior":
			assert_true(door.get("width") >= 0.80)

func test_windows_have_uuids_and_glass_breakable() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.window_count() >= 3)
	for win in plan.windows:
		assert_true(win.has("uuid"))
		assert_true(win.get("glass_breakable") == true)

func test_interactive_elements_present() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.interactive_count() >= 2)  # portão + interruptor

func test_anchors_present() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.anchor_count() >= 2)

func test_deterministic_same_seed_same_plan() -> void:
	var p1: HousePlan = builder.build_casa_terrea(99, "u1", 12.0, 14.0)
	var p2: HousePlan = builder.build_casa_terrea(99, "u1", 12.0, 14.0)
	assert_eq(p1.rooms, p2.rooms)
	assert_eq(p1.doors, p2.doors)
	assert_eq(p1.windows, p2.windows)
	assert_eq(p1.boundary_walls, p2.boundary_walls)

func test_deterministic_uuids_stable() -> void:
	var p1: HousePlan = builder.build_casa_terrea(7, "u1", 12.0, 14.0)
	var p2: HousePlan = builder.build_casa_terrea(7, "u1", 12.0, 14.0)
	# UUIDs devem ser idênticos (derivados de seed)
	assert_eq(p1.rooms[0].get("uuid"), p2.rooms[0].get("uuid"))
	assert_eq(p1.doors[0].get("uuid"), p2.doors[0].get("uuid"))

func test_different_seeds_produce_different_layout() -> void:
	var p1: HousePlan = builder.build_casa_terrea(1, "u1", 12.0, 14.0)
	var p2: HousePlan = builder.build_casa_terrea(2, "u1", 12.0, 14.0)
	var same_rooms: bool = (p1.rooms == p2.rooms)
	assert_false(same_rooms)

func test_sobrado_layout_has_two_floors() -> void:
	var plan: HousePlan = builder.build_sobrado(42, "sob-1", 10.0, 12.0)
	assert_eq(plan.typology, HousePlan.Typology.SOBRADO_2_ANDARES)
	# Há cômodos em floor_level 0 (térreo) e floor_level > 0 (superior)
	var has_upper: bool = false
	for room in plan.rooms:
		if room.get("floor_level") > 0.0:
			has_upper = true
			break
	assert_true(has_upper)

func test_sobrado_has_garage_and_sacada() -> void:
	var plan: HousePlan = builder.build_sobrado(42, "sob-1", 10.0, 12.0)
	var names: PackedStringArray = []
	for room in plan.rooms:
		names.append(room.get("name"))
	assert_true(names.has("garagem"))
	assert_true(names.has("sacada"))

func test_get_room_by_name() -> void:
	var plan: HousePlan = _build_terrea()
	var sala: Variant = plan.get_room_by_name("sala")
	assert_true(typeof(sala) == TYPE_DICTIONARY)
	assert_eq(sala.get("name"), "sala")

func test_reset_clears_plan() -> void:
	var plan: HousePlan = _build_terrea()
	plan.reset()
	assert_true(plan.is_empty())
	assert_eq(plan.room_count(), 0)
	assert_eq(plan.door_count(), 0)

func test_mesh_builder_builds_node3d() -> void:
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	assert_true(scene is Node3D)
	assert_false(scene.get_children().is_empty())

func test_mesh_builder_scene_has_walls_and_doors() -> void:
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var has_wall: bool = false
	var has_door: bool = false
	for child in scene.get_children():
		if child is Node3D and child.name.begins_with("Door_"):
			has_door = true
		if child is StaticBody3D:
			has_wall = true
	assert_true(has_wall)
	assert_true(has_door)

func test_mesh_builder_anchors_are_markers() -> void:
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var has_marker: bool = false
	for child in scene.get_children():
		if child is Marker3D and child.name.begins_with("Anchor_"):
			has_marker = true
			break
	assert_true(has_marker)

func test_mesh_builder_does_not_mutate_plan() -> void:
	var plan: HousePlan = _build_terrea()
	var rooms_before: int = plan.room_count()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	assert_eq(plan.room_count(), rooms_before)  # plano não alterado

func test_plan_generates_structural_interior_walls() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.interior_walls.size() >= 7)
	for wall in plan.interior_walls:
		assert_true(float(wall.get("height", 0.0)) >= 2.8)
		assert_true(float(wall.get("width", 0.0)) > 0.0)
		assert_true(float(wall.get("depth", 0.0)) > 0.0)

func test_all_doors_have_lintel_clearance() -> void:
	var plan: HousePlan = _build_terrea()
	for door in plan.doors:
		assert_true(float(door.get("height", 0.0)) == 2.10)
		assert_true(plan.floor_height > float(door.get("height", 0.0)))

func test_mesh_builder_creates_floor_and_roof_collisions() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var floor_collision: bool = false
	var roof_collision: bool = false
	for child in scene.get_children():
		if child is StaticBody3D and child.name.begins_with("FloorCollision_"):
			floor_collision = true
		if child is StaticBody3D and child.name == "RoofCollision":
			roof_collision = true
	assert_true(floor_collision)
	assert_true(roof_collision)

func test_mesh_builder_recognizes_door_openings() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var door_count: int = 0
	for child in scene.get_children():
		if child.name.begins_with("Door_"):
			door_count += 1
	var physical_doors: int = 0
	for door: Dictionary in plan.doors:
		if str(door.get("type")) != "passage":
			physical_doors += 1
	assert_eq(door_count, physical_doors)

func test_procedural_door_has_independent_lock_and_open_state() -> void:
	var door := ProceduralDoor.new()
	door.set_locked(true)
	assert_false(door.toggle())
	assert_false(door.is_open)
	door.set_locked(false)
	assert_true(door.toggle())
	assert_true(door.is_open)
	assert_true(door.toggle())
	assert_false(door.is_open)
	door.free()


func test_boundary_wall_height_matches_brazilian_residential_wall() -> void:
	var plan: HousePlan = _build_terrea()
	for wall: Dictionary in plan.boundary_walls:
		assert_almost_eq(float(wall.get("height", 0.0)), 2.20, 0.001)

func test_mesh_builder_creates_continuous_foundation_and_sealed_gable_roof() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	assert_not_null(scene.get_node_or_null("Floor_HouseFoundation"))
	assert_not_null(scene.get_node_or_null("RoofCollision"))
	assert_not_null(scene.get_node_or_null("SealedCeiling"))
	assert_not_null(scene.get_node_or_null("RoofTilesLeft"))
	assert_not_null(scene.get_node_or_null("RoofTilesRight"))

func test_mesh_builder_adds_weathered_architectural_details() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var masonry_piers: int = 0
	for child: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if child.name.begins_with("MasonryPier_"):
			masonry_piers += 1
	assert_eq(masonry_piers, 0, "Muros devem permanecer planos, sem pilares salientes")
	var veranda_columns: int = 0
	for child: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if child.name.begins_with("VerandaConcreteColumn_"):
			veranda_columns += 1
	assert_eq(veranda_columns, 4)
	assert_not_null(scene.get_node_or_null("ElectricMeterHousing"))
	assert_not_null(scene.get_node_or_null("MailboxHousing"))
	assert_not_null(scene.get_node_or_null("FrontWalkway"))

func test_surface_factory_creates_pbr_maps() -> void:
	var material := HouseSurfaceFactory.create_surface(42, HouseSurfaceFactory.SurfaceKind.PLASTER)
	assert_not_null(material.albedo_texture)
	assert_not_null(material.roughness_texture)
	assert_true(material.normal_enabled)
	assert_not_null(material.normal_texture)


func test_roof_tiles_face_outward_on_both_slopes() -> void:
	var roof_builder := HouseRoofBuilder.new()
	var pitch: float = deg_to_rad(18.0)
	var left_normal: Vector3 = (roof_builder._tile_surface_basis(pitch, true) * Vector3.FORWARD).normalized()
	var right_normal: Vector3 = (roof_builder._tile_surface_basis(pitch, false) * Vector3.FORWARD).normalized()
	var expected_left := Vector3(-sin(pitch), cos(pitch), 0.0)
	var expected_right := Vector3(sin(pitch), cos(pitch), 0.0)
	assert_true(left_normal.dot(expected_left) > 0.999)
	assert_true(right_normal.dot(expected_right) > 0.999)

func test_mesh_builder_closes_roof_ridge() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	assert_not_null(scene.get_node_or_null("RoofRidgeClosure"))


func test_front_entrance_does_not_open_into_room_partition() -> void:
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary
	for door: Dictionary in plan.doors:
		if str(door.get("type", "")) == "entrance":
			entrance = door
			break
	assert_false(entrance.is_empty())
	for wall: Dictionary in plan.interior_walls:
		if str(wall.get("type", "")) == "partition" and int(wall.get("axis", -1)) == 1:
			var partition_x: float = float(wall.get("x", 0.0)) + float(wall.get("width", 0.0)) * 0.5
			assert_true(absf(float(entrance.get("x", 0.0)) - partition_x) > 0.60)

func test_front_window_has_a_masonry_pier_between_it_and_entrance() -> void:
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary
	var front_window: Dictionary
	for door: Dictionary in plan.doors:
		if str(door.get("type", "")) == "entrance":
			entrance = door
	for window: Dictionary in plan.windows:
		if str(window.get("name", "")) == "sala_frontal":
			front_window = window
	assert_false(entrance.is_empty())
	assert_false(front_window.is_empty())
	var window_end: float = float(front_window.get("x", 0.0)) + float(front_window.get("width", 0.0)) * 0.5
	var door_start: float = float(entrance.get("x", 0.0)) - float(entrance.get("width", 0.0)) * 0.5
	assert_true(door_start - window_end >= 0.30)


func _world_aabb(mesh_instance: MeshInstance3D) -> AABB:
	var local_bounds: AABB = mesh_instance.get_aabb()
	var transform: Transform3D = mesh_instance.global_transform
	var corners: Array[Vector3] = [
		local_bounds.position,
		local_bounds.position + Vector3(local_bounds.size.x, 0.0, 0.0),
		local_bounds.position + Vector3(0.0, local_bounds.size.y, 0.0),
		local_bounds.position + Vector3(0.0, 0.0, local_bounds.size.z),
		local_bounds.position + Vector3(local_bounds.size.x, local_bounds.size.y, 0.0),
		local_bounds.position + Vector3(local_bounds.size.x, 0.0, local_bounds.size.z),
		local_bounds.position + Vector3(0.0, local_bounds.size.y, local_bounds.size.z),
		local_bounds.position + local_bounds.size,
	]
	var world_bounds := AABB(transform * corners[0], Vector3.ZERO)
	for corner_index: int in range(1, corners.size()):
		world_bounds = world_bounds.expand(transform * corners[corner_index])
	return world_bounds

func test_door_frame_header_is_centered_on_opening_and_stops_at_lintel_height() -> void:
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	var uuid: String = str(entrance.get("uuid", ""))
	var opening_width: float = float(entrance.get("width", 0.9))
	var opening_height: float = float(entrance.get("height", 2.1))
	var opening_center: float = float(entrance.get("x", 0.0))
	var floor_offset: float = 0.14
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)

	var header := scene.get_node("DoorFrameHeader_%s" % uuid) as MeshInstance3D
	assert_not_null(header)
	var bounds: AABB = _world_aabb(header)
	assert_almost_eq(bounds.size.x, opening_width, 0.001)
	assert_almost_eq(float(header.get_meta("wall_n_min")), -0.10, 0.001)
	assert_almost_eq(float(header.get_meta("wall_n_max")), 0.10, 0.001)
	assert_almost_eq(bounds.position.x + bounds.size.x * 0.5, opening_center, 0.001)
	assert_almost_eq(bounds.position.y, floor_offset + opening_height - 0.045, 0.001)
	assert_almost_eq(bounds.position.y + bounds.size.y, floor_offset + opening_height, 0.001)

	var left_jamb := scene.get_node("DoorFrameLeft_%s" % uuid) as MeshInstance3D
	var right_jamb := scene.get_node("DoorFrameRight_%s" % uuid) as MeshInstance3D
	assert_not_null(left_jamb)
	assert_not_null(right_jamb)
	assert_almost_eq(_world_aabb(left_jamb).position.y, floor_offset, 0.001)
	assert_almost_eq(_world_aabb(left_jamb).end.y, floor_offset + opening_height - 0.045, 0.001)
	assert_almost_eq(_world_aabb(right_jamb).position.y, floor_offset, 0.001)
	assert_almost_eq(_world_aabb(right_jamb).end.y, floor_offset + opening_height - 0.045, 0.001)

func test_residential_doors_have_embedded_frames_and_three_hinges() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for data: Dictionary in plan.doors:
		if str(data.get("type")) == "passage":
			continue
		var uuid: String = str(data.get("uuid"))
		var pivot := scene.get_node("Door_%s" % uuid) as ProceduralDoor
		var header := scene.get_node("DoorFrameHeader_%s" % uuid) as MeshInstance3D
		var expected: float = 0.15 if str(pivot.get_meta("wall_type")) == "partition" else 0.20
		assert_almost_eq(float(header.get_meta("wall_n_max")) - float(header.get_meta("wall_n_min")), expected, 0.002)
		assert_almost_eq(float(header.get_meta("opening_center_u")),
			(float(pivot.get_meta("opening_u_min")) + float(pivot.get_meta("opening_u_max"))) * 0.5, 0.001)
		for side: String in ["Left", "Right"]:
			var jamb := scene.get_node("DoorFrame%s_%s" % [side, uuid]) as MeshInstance3D
			var arrays: Array = jamb.mesh.surface_get_arrays(0)
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for normal: Vector3 in normals:
				assert_true(normal.y < 0.9, "Face de contato da ombreira duplicada")
		for index: int in 3:
			var hinge := pivot.get_node("DoorHingeBarrel_%d" % index) as MeshInstance3D
			assert_almost_eq(hinge.position.x, 0.0, 0.001)
			assert_almost_eq(hinge.position.z, 0.0, 0.001)
		assert_not_null(pivot.get_node_or_null("DoorLever_0"))
		assert_not_null(pivot.get_node_or_null("DoorLever_1"))

func test_door_leaf_pivot_is_at_hinge_and_leaf_fits_inside_jambs() -> void:
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	var uuid: String = str(entrance.get("uuid", ""))
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)

	var pivot := scene.get_node("Door_%s" % uuid) as ProceduralDoor
	var leaf := pivot.get_node("DoorLeaf") as MeshInstance3D
	var collision := pivot.get_node("DoorCollision") as AnimatableBody3D
	assert_not_null(pivot)
	assert_not_null(leaf)
	assert_not_null(collision)
	assert_true(collision.sync_to_physics)
	var leaf_bounds: AABB = _world_aabb(leaf)
	assert_almost_eq(leaf_bounds.position.y, 0.144, 0.001)
	assert_almost_eq(leaf_bounds.end.y, 0.14 + 2.10 - 0.045 - 0.004, 0.001)
	assert_almost_eq(leaf_bounds.position.x, float(pivot.get_meta("hinge_u")), 0.001)
	assert_true(leaf_bounds.position.x > float(entrance.get("x", 0.0)) - float(entrance.get("width", 0.9)) * 0.5)
	assert_true(leaf_bounds.end.x < float(entrance.get("x", 0.0)) + float(entrance.get("width", 0.9)) * 0.5)
	var front_panel := pivot.get_node("DoorPanel_0_0_0") as MeshInstance3D
	var rear_panel := pivot.get_node("DoorPanel_1_0_0") as MeshInstance3D
	assert_not_null(front_panel)
	assert_not_null(rear_panel)
	assert_true(float(front_panel.get_meta("wall_n_max")) < 0.045 * 0.5)
	assert_true(float(rear_panel.get_meta("wall_n_min")) > -0.045 * 0.5)
	assert_true(pivot.set_open(true))
	assert_true(pivot.target_rotation_y < pivot.closed_rotation_y)
	pivot._process(1.0)
	await get_tree().physics_frame
	assert_almost_eq(pivot.rotation.y, pivot.target_rotation_y, 0.001)
	assert_true(collision.top_level)
	assert_true(collision.global_transform.origin.distance_to(pivot.global_transform.origin) <= 0.001)
	assert_true(pivot.set_open(false))
	pivot._process(1.0)
	await get_tree().physics_frame
	assert_almost_eq(pivot.rotation.y, pivot.closed_rotation_y, 0.001)

func test_house_plinth_is_split_at_every_exterior_door_opening() -> void:
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	var entrance_min: float = float(entrance.get("x", 0.0)) - float(entrance.get("width", 0.9)) * 0.5
	var entrance_max: float = float(entrance.get("x", 0.0)) + float(entrance.get("width", 0.9)) * 0.5
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if not candidate.name.begins_with("HouseDampProofPlinth_"):
			continue
		if str(candidate.get_meta("wall_type", "")) != "facade":
			continue
		var segment_min: float = float(candidate.get_meta("wall_u_min"))
		var segment_max: float = float(candidate.get_meta("wall_u_max"))
		var overlaps_opening: bool = segment_min < entrance_max - 0.001 and segment_max > entrance_min + 0.001
		assert_false(overlaps_opening, "Rodapé cruzando o vão da porta: %s" % candidate.name)

func test_window_has_four_aligned_frame_sides_and_two_sliding_glass_leaves() -> void:
	var plan: HousePlan = _build_terrea()
	var front_window: Dictionary
	for window: Dictionary in plan.windows:
		if str(window.get("wall_side", "")) == "front":
			front_window = window
			break
	var uuid: String = str(front_window.get("uuid", ""))
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var window_node := scene.get_node("Window_%s" % uuid) as Node3D
	assert_not_null(window_node)
	for frame_name: String in ["WindowFrameTop", "WindowFrameBottom", "WindowFrameLeft", "WindowFrameRight"]:
		assert_not_null(window_node.get_node_or_null(frame_name))
	var left_bounds: AABB = _world_aabb(window_node.get_node("WindowFrameLeft") as MeshInstance3D)
	var right_bounds: AABB = _world_aabb(window_node.get_node("WindowFrameRight") as MeshInstance3D)
	var bottom_bounds: AABB = _world_aabb(window_node.get_node("WindowFrameBottom") as MeshInstance3D)
	var top_bounds: AABB = _world_aabb(window_node.get_node("WindowFrameTop") as MeshInstance3D)
	var sill_y: float = float(front_window.get("sill_height", 0.9)) + 0.14
	var height: float = float(front_window.get("height", 1.2))
	var width: float = float(front_window.get("width", 1.2))
	var center_x: float = float(front_window.get("x", 0.0))
	assert_almost_eq(top_bounds.end.y, sill_y + height, 0.001)
	assert_almost_eq(top_bounds.position.y, sill_y + height - 0.045, 0.001)
	assert_almost_eq(bottom_bounds.position.y, sill_y, 0.001)
	assert_almost_eq(bottom_bounds.size.y, 0.045, 0.001)
	assert_almost_eq(left_bounds.position.x, center_x - width * 0.5, 0.001)
	assert_almost_eq(left_bounds.size.x, 0.045, 0.001)
	assert_almost_eq(right_bounds.end.x, center_x + width * 0.5, 0.001)
	assert_almost_eq(right_bounds.size.x, 0.045, 0.001)
	var pane_front := window_node.get_node("BreakableGlass") as MeshInstance3D
	var pane_rear := window_node.get_node("BreakableGlassRear") as MeshInstance3D
	assert_not_null(pane_front)
	assert_not_null(pane_rear)
	assert_true(bool(pane_front.get_meta("breakable", false)))
	assert_true(bool(pane_rear.get_meta("breakable", false)))
	assert_true((pane_front.material_override as StandardMaterial3D).roughness <= 0.12)
	assert_null(window_node.find_child("RainStreak", true, false))

func test_window_security_grille_vertical_bars_never_extend_below_sill() -> void:
	var plan: HousePlan = _build_terrea()
	var front_window: Dictionary
	for window: Dictionary in plan.windows:
		if str(window.get("wall_side", "")) == "front":
			front_window = window
			break
	var uuid: String = str(front_window.get("uuid", ""))
	var sill_y: float = float(front_window.get("sill_height", 0.9)) + 0.14
	var window_top: float = sill_y + float(front_window.get("height", 1.2))
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var grille := scene.get_node("WindowSecurityGrille_%s" % uuid) as Node3D
	assert_not_null(grille)
	var vertical_lengths: Array[float] = []
	var vertical_count: int = 0
	for candidate: Node in grille.find_children("*", "MeshInstance3D", true, false):
		if not bool(candidate.get_meta("vertical_bar", false)):
			continue
		vertical_count += 1
		var min_y: float = float(candidate.get_meta("wall_y_min"))
		var max_y: float = float(candidate.get_meta("wall_y_max"))
		assert_true(min_y >= sill_y)
		assert_true(max_y <= window_top)
		assert_true(float(candidate.get_meta("wall_n_min")) >= 0.10)
		vertical_lengths.append(float(candidate.get_meta("bar_length")))
		var bounds: AABB = _world_aabb(candidate as MeshInstance3D)
		assert_true(bounds.position.y >= sill_y - 0.001)
		assert_true(bounds.end.y <= window_top + 0.001)
	assert_true(vertical_count >= 5)
	for length_index: int in range(1, vertical_lengths.size()):
		assert_almost_eq(vertical_lengths[length_index], vertical_lengths[0], 0.001)

func test_metric_wall_segments_keep_world_meter_uvs() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var selected: MeshInstance3D
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if candidate.name.begins_with("WallSegment_"):
			selected = candidate as MeshInstance3D
			break
	assert_not_null(selected)
	assert_true(selected.mesh is ArrayMesh)
	var mesh: ArrayMesh = selected.mesh as ArrayMesh
	var total_uv_count: int = 0
	for surface_index: int in mesh.get_surface_count():
		var surface_arrays: Array = mesh.surface_get_arrays(surface_index)
		var surface_uvs: PackedVector2Array = surface_arrays[Mesh.ARRAY_TEX_UV]
		total_uv_count += surface_uvs.size()
	assert_true(total_uv_count >= 24)
	var min_u: float = INF
	var max_u: float = -INF
	for surface_index: int in mesh.get_surface_count():
		var surface_arrays: Array = mesh.surface_get_arrays(surface_index)
		var surface_uvs: PackedVector2Array = surface_arrays[Mesh.ARRAY_TEX_UV]
		for uv: Vector2 in surface_uvs:
			min_u = minf(min_u, uv.x)
			max_u = maxf(max_u, uv.x)
	assert_true(max_u - min_u > 0.25)


func test_every_window_uuid_builds_an_independent_complete_rig() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var observed_uuids: Dictionary = {}
	for window: Dictionary in plan.windows:
		var uuid: String = str(window.get("uuid", ""))
		assert_false(uuid.is_empty())
		assert_false(observed_uuids.has(uuid))
		observed_uuids[uuid] = true
		var window_node := scene.get_node_or_null("Window_%s" % uuid) as Node3D
		assert_not_null(window_node)
		for required_name: String in ["WindowFrameTop", "WindowFrameBottom", "WindowFrameLeft", "WindowFrameRight", "WindowCentralLatch"]:
			assert_not_null(window_node.get_node_or_null(required_name))
		assert_not_null(window_node.get_node_or_null("BreakableGlass"))
		assert_not_null(window_node.get_node_or_null("BreakableGlassRear"))
		assert_not_null(window_node.get_node_or_null("BreakableGlassCollision"))
		assert_not_null(window_node.get_node_or_null("BreakableGlassRearCollision"))
		assert_not_null(scene.get_node_or_null("WindowSecurityGrille_%s" % uuid))
		var persistent_window := window_node as ProceduralWindow
		assert_not_null(persistent_window)
		assert_true(persistent_window.set_broken(true))
		assert_true(persistent_window.is_broken)
		assert_false((window_node.get_node("BreakableGlass") as MeshInstance3D).visible)
		var glass_body := window_node.get_node("BreakableGlassCollision") as StaticBody3D
		var glass_shape := glass_body.get_child(0) as CollisionShape3D
		await get_tree().physics_frame
		assert_true(glass_shape.disabled)
		assert_true(persistent_window.set_broken(false))
		assert_true((window_node.get_node("BreakableGlass") as MeshInstance3D).visible)
		await get_tree().physics_frame


func test_finished_floor_mesh_is_level_with_foundation_collision_without_coplanar_faces() -> void:
	var plan_data: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan_data)
	add_child(scene)
	generated_scenes.append(scene)
	var tile := scene.get_node("Floor_sala") as MeshInstance3D
	var foundation_visual := scene.get_node("Floor_HouseFoundation") as MeshInstance3D
	var foundation_collision := scene.get_node("FloorCollision_HouseFoundation") as StaticBody3D
	assert_not_null(tile)
	assert_not_null(foundation_visual)
	assert_not_null(foundation_collision)
	var tile_bounds: AABB = _world_aabb(tile)
	var foundation_bounds: AABB = _world_aabb(foundation_visual)
	var collider := foundation_collision.get_child(0) as CollisionShape3D
	var collision_top: float = foundation_collision.position.y + (collider.shape as BoxShape3D).size.y * 0.5
	assert_almost_eq(tile_bounds.end.y, 0.14, 0.001)
	assert_almost_eq(collision_top, 0.14, 0.001)
	assert_almost_eq(foundation_bounds.end.y, 0.134, 0.001)
	assert_almost_eq(foundation_bounds.position.y, -0.10, 0.001)
	assert_true(foundation_bounds.end.y < tile_bounds.end.y)


func test_gables_are_flush_with_outer_wall_faces_and_cast_double_sided_shadows() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var front := scene.get_node("GableFront") as MeshInstance3D
	var rear := scene.get_node("GableRear") as MeshInstance3D
	assert_not_null(front)
	assert_not_null(rear)
	assert_almost_eq(float(front.get_meta("gable_left_x")), 0.2, 0.001)
	assert_almost_eq(float(front.get_meta("gable_right_x")), plan.lot_width - 0.2, 0.001)
	assert_almost_eq(float(front.get_meta("gable_plane_z")), 3.2, 0.001)
	assert_almost_eq(float(rear.get_meta("gable_plane_z")), plan.lot_depth - 0.2, 0.001)
	assert_almost_eq(float(front.get_meta("gable_eave_y")), plan.floor_height, 0.001)
	assert_eq(front.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	assert_eq(rear.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	assert_almost_eq(float(front.get_meta("gable_depth")), 0.20, 0.001)
	assert_almost_eq(float(rear.get_meta("gable_depth")), 0.20, 0.001)
	assert_almost_eq(float(front.get_meta("gable_inner_plane_z")) - float(front.get_meta("gable_plane_z")), 0.20, 0.001)
	assert_almost_eq(float(rear.get_meta("gable_plane_z")) - float(rear.get_meta("gable_inner_plane_z")), 0.20, 0.001)
	assert_eq((front.material_override as StandardMaterial3D).cull_mode, BaseMaterial3D.CULL_BACK)
	assert_eq((rear.material_override as StandardMaterial3D).cull_mode, BaseMaterial3D.CULL_BACK)

func test_procedural_pbr_surfaces_use_512_textures_mipmaps_and_anisotropic_filtering() -> void:
	var material: StandardMaterial3D = HouseSurfaceFactory.create_surface(9182, HouseSurfaceFactory.SurfaceKind.PLASTER)
	assert_not_null(material.albedo_texture)
	assert_not_null(material.normal_texture)
	assert_not_null(material.roughness_texture)
	assert_eq(material.albedo_texture.get_width(), 512)
	assert_eq(material.normal_texture.get_width(), 512)
	assert_eq(material.roughness_texture.get_width(), 512)
	assert_true(material.albedo_texture.get_image().has_mipmaps())
	assert_true(material.normal_texture.get_image().has_mipmaps())
	assert_true(material.roughness_texture.get_image().has_mipmaps())
	assert_eq(material.texture_filter, BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC)


func test_generated_wall_meshes_respect_outer_and_inner_metric_thickness() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var outer_count: int = 0
	var inner_count: int = 0
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if not candidate.name.begins_with("WallSegment_"):
			continue
		var wall_type: String = str(candidate.get_meta("wall_type", ""))
		var n_min: float = float(candidate.get_meta("wall_n_min", 0.0))
		var n_max: float = float(candidate.get_meta("wall_n_max", 0.0))
		var actual_thickness: float = n_max - n_min
		if wall_type in ["facade", "rear", "left", "right"]:
			outer_count += 1
			assert_almost_eq(actual_thickness, 0.20, 0.001, "Parede externa fora da espessura de 20 cm")
		elif wall_type == "partition":
			inner_count += 1
			assert_almost_eq(actual_thickness, 0.15, 0.001, "Divisória interna fora da espessura de 15 cm")
	assert_true(outer_count >= 4)
	assert_true(inner_count >= 3)


func test_boundary_walls_have_flush_coping_without_masonry_piers() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var coping_count: int = 0
	var pier_count: int = 0
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if candidate.name.begins_with("WallCoping"):
			coping_count += 1
			var box := (candidate as MeshInstance3D).mesh as BoxMesh
			assert_not_null(box)
			assert_almost_eq(box.size.y, 0.06, 0.001)
		if candidate.name.begins_with("MasonryPier_"):
			pier_count += 1
	assert_eq(coping_count, plan.boundary_walls.size())
	assert_eq(pier_count, 0)


func test_roof_tiles_and_ridge_use_open_half_round_profiles() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var tiles := scene.get_node("RoofTilesLeft") as MultiMeshInstance3D
	assert_not_null(tiles)
	assert_not_null(tiles.multimesh)
	var tile_mesh := tiles.multimesh.mesh as ArrayMesh
	assert_not_null(tile_mesh)
	assert_eq(tile_mesh.get_surface_count(), 1)
	var tile_arrays: Array = tile_mesh.surface_get_arrays(0)
	var tile_vertices: PackedVector3Array = tile_arrays[Mesh.ARRAY_VERTEX]
	assert_true(tile_vertices.size() > 0)
	for vertex: Vector3 in tile_vertices:
		assert_true(vertex.z <= 0.001, "Telha deve ter perfil de meia-cana aberto para baixo")

	var ridge := scene.get_node("RoofRidgeCap") as MeshInstance3D
	assert_not_null(ridge)
	var ridge_mesh := ridge.mesh as ArrayMesh
	assert_not_null(ridge_mesh)
	var ridge_arrays: Array = ridge_mesh.surface_get_arrays(0)
	var ridge_vertices: PackedVector3Array = ridge_arrays[Mesh.ARRAY_VERTEX]
	assert_true(ridge_vertices.size() > 0)
	for vertex: Vector3 in ridge_vertices:
		assert_true(vertex.z <= 0.001, "Cumeeira deve usar perfil de meia-cana, não cilindro fechado")
	assert_eq(ridge.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func _find_window_wall(plan: HousePlan, window: Dictionary) -> Dictionary:
	var axis: int = int(window.get("axis", 0))
	var wall_coordinate: float = float(window.get("z", 0.0)) if axis == 0 else float(window.get("x", 0.0))
	for wall: Dictionary in plan.interior_walls:
		if HouseWallGeometry.wall_axis(wall) != axis:
			continue
		var tolerance: float = HouseWallGeometry.wall_thickness(wall) * 0.5 + 0.025
		if absf(wall_coordinate - HouseWallGeometry.wall_plane(wall)) <= tolerance:
			return wall
	return {}


func _world_vertex_n(vertex: Vector3, wall: Dictionary) -> float:
	var axis: int = HouseWallGeometry.wall_axis(wall)
	var plane: float = HouseWallGeometry.wall_plane(wall)
	var sign_value: float = HouseWallGeometry.outward_sign(wall)
	return (vertex.z - plane) / sign_value if axis == 0 else (vertex.x - plane) / sign_value


func test_wall_segments_are_closed_six_face_meshes_with_outward_winding() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var selected: MeshInstance3D
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if candidate.name.begins_with("WallSegment_") and str(candidate.get_meta("wall_type", "")) == "facade":
			selected = candidate as MeshInstance3D
			break
	assert_not_null(selected)
	var mesh: ArrayMesh = selected.mesh as ArrayMesh
	assert_not_null(mesh)
	assert_eq(mesh.get_surface_count(), 6)
	for surface_index: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		assert_eq(vertices.size(), 6)
		assert_eq(normals.size(), 6)
		assert_not_null(mesh.surface_get_material(surface_index))
		for triangle_start: int in range(0, vertices.size(), 3):
			var geometric_normal: Vector3 = (
				(vertices[triangle_start + 1] - vertices[triangle_start])
				.cross(vertices[triangle_start + 2] - vertices[triangle_start])
			).normalized()
			assert_true(geometric_normal.dot(normals[triangle_start]) < -0.99)
	assert_ne(mesh.surface_get_material(0), mesh.surface_get_material(1))


func test_window_frames_and_sliding_glass_are_embedded_inside_twenty_centimeter_wall() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for window: Dictionary in plan.windows:
		var uuid: String = str(window.get("uuid", ""))
		var window_node := scene.get_node("Window_%s" % uuid) as Node3D
		var wall: Dictionary = _find_window_wall(plan, window)
		assert_false(wall.is_empty())
		var wall_t: float = HouseWallGeometry.wall_thickness(wall)
		for frame_name: String in ["WindowFrameLeft", "WindowFrameRight", "WindowFrameBottom", "WindowFrameTop"]:
			var frame := window_node.get_node(frame_name) as MeshInstance3D
			var n_min: float = float(frame.get_meta("wall_n_min"))
			var n_max: float = float(frame.get_meta("wall_n_max"))
			assert_true(n_min >= -wall_t * 0.5)
			assert_true(n_max <= wall_t * 0.5)
			assert_almost_eq(n_min, -0.02, 0.001)
			assert_almost_eq(n_max, 0.06, 0.001)
		for component_name: String in [
			"WindowTrackBottom_0", "WindowTrackBottom_1",
			"WindowTrackTop_0", "WindowTrackTop_1",
			"BreakableGlass", "BreakableGlassRear"
		]:
			var component := window_node.get_node(component_name) as MeshInstance3D
			assert_true(float(component.get_meta("wall_n_min")) >= -0.02 - 0.001)
			assert_true(float(component.get_meta("wall_n_max")) <= 0.06 + 0.001)


func test_grille_bars_and_anchors_never_cross_the_interior_face_for_all_windows() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for window: Dictionary in plan.windows:
		var uuid: String = str(window.get("uuid", ""))
		var wall: Dictionary = _find_window_wall(plan, window)
		var wall_t: float = HouseWallGeometry.wall_thickness(wall)
		var minimum_allowed_n: float = wall_t * 0.5 - 0.045
		var grille := scene.get_node("WindowSecurityGrille_%s" % uuid) as Node3D
		assert_not_null(grille)
		var anchor_count: int = 0
		var bar_count: int = 0
		for candidate: Node in grille.find_children("*", "MeshInstance3D", true, false):
			var component := candidate as MeshInstance3D
			var is_anchor: bool = component.name.begins_with("GrilleWallAnchor_")
			var is_bar: bool = component.name.begins_with("GrilleVerticalBar_")
			if is_anchor:
				anchor_count += 1
				assert_true(float(component.get_meta("wall_n_min")) >= minimum_allowed_n - 0.001)
			if is_bar:
				bar_count += 1
			var component_mesh: Mesh = component.mesh
			for surface_index: int in component_mesh.get_surface_count():
				var arrays: Array = component_mesh.surface_get_arrays(surface_index)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for local_vertex: Vector3 in vertices:
					var world_vertex: Vector3 = component.global_transform * local_vertex
					var vertex_n: float = _world_vertex_n(world_vertex, wall)
					assert_true(
						vertex_n >= minimum_allowed_n - 0.001,
						"Grade/suporte entrou além do limite externo: %s n=%s" % [component.name, vertex_n]
					)
		assert_eq(anchor_count, 4)
		assert_true(bar_count >= 5)


func test_window_reveals_close_all_four_sides_without_endpoint_overlap() -> void:
	var plan: HousePlan = _build_terrea()
	var front_window: Dictionary
	for window: Dictionary in plan.windows:
		if str(window.get("wall_side", "")) == "front":
			front_window = window
			break
	assert_false(front_window.is_empty())
	var opening_min: float = float(front_window.get("x", 0.0)) - float(front_window.get("width", 1.0)) * 0.5
	var opening_max: float = float(front_window.get("x", 0.0)) + float(front_window.get("width", 1.0)) * 0.5
	var sill_y: float = float(front_window.get("sill_height", 0.9)) + 0.14
	var top_y: float = sill_y + float(front_window.get("height", 1.2))
	var plan_height: float = plan.floor_height
	var left_reveal: bool = false
	var right_reveal: bool = false
	var sill_reveal: bool = false
	var lintel_reveal: bool = false
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if not candidate.name.begins_with("WallSegment_") or str(candidate.get_meta("wall_type", "")) != "facade":
			continue
		var u_min: float = float(candidate.get_meta("wall_u_min"))
		var u_max: float = float(candidate.get_meta("wall_u_max"))
		var y_min: float = float(candidate.get_meta("wall_y_min"))
		var y_max: float = float(candidate.get_meta("wall_y_max"))
		var exact_left_edge: bool = is_equal_approx(u_max, opening_min)
		var exact_right_edge: bool = is_equal_approx(u_min, opening_max)
		if exact_left_edge and is_equal_approx(y_min, 0.0) and is_equal_approx(y_max, plan_height):
			left_reveal = true
		if exact_right_edge and is_equal_approx(y_min, 0.0) and is_equal_approx(y_max, plan_height):
			right_reveal = true
		if is_equal_approx(u_min, opening_min) and is_equal_approx(u_max, opening_max) and is_equal_approx(y_min, 0.0) and is_equal_approx(y_max, sill_y):
			sill_reveal = true
		if is_equal_approx(u_min, opening_min) and is_equal_approx(u_max, opening_max) and is_equal_approx(y_min, top_y) and is_equal_approx(y_max, plan_height):
			lintel_reveal = true
		if exact_left_edge or exact_right_edge or sill_reveal or lintel_reveal:
			assert_eq((candidate as MeshInstance3D).mesh.get_surface_count(), 6)
	assert_true(left_reveal, "Falta requadro lateral esquerdo fechado")
	assert_true(right_reveal, "Falta requadro lateral direito fechado")
	assert_true(sill_reveal, "Falta requadro inferior/peitoril interno fechado")
	assert_true(lintel_reveal, "Falta requadro superior/verga fechado")


func test_door_frame_and_thin_architraves_match_wall_depth() -> void:
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	var uuid: String = str(entrance.get("uuid", ""))
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for frame_name: String in ["DoorFrameLeft_%s" % uuid, "DoorFrameRight_%s" % uuid, "DoorFrameHeader_%s" % uuid]:
		var frame := scene.get_node(frame_name) as MeshInstance3D
		assert_almost_eq(float(frame.get_meta("wall_n_min")), -0.10, 0.001)
		assert_almost_eq(float(frame.get_meta("wall_n_max")), 0.10, 0.001)
	for casing_name: String in [
		"DoorArchitrave_Inner_%s_0" % uuid,
		"DoorArchitrave_Outer_%s_0" % uuid,
		"DoorArchitraveTop_Inner_%s" % uuid,
		"DoorArchitraveTop_Outer_%s" % uuid
	]:
		var casing := scene.get_node(casing_name) as MeshInstance3D
		assert_not_null(casing)
		var depth: float = float(casing.get_meta("wall_n_max")) - float(casing.get_meta("wall_n_min"))
		assert_almost_eq(depth, 0.016, 0.001)


func test_interior_baseboards_are_ninety_millimeter_high_and_stop_at_door_casing() -> void:
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	var door_min: float = float(entrance.get("x", 0.0)) - float(entrance.get("width", 0.9)) * 0.5
	var door_max: float = float(entrance.get("x", 0.0)) + float(entrance.get("width", 0.9)) * 0.5
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var facade_segments: Array[MeshInstance3D] = []
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if not candidate.name.begins_with("InteriorBaseboard_"):
			continue
		var baseboard := candidate as MeshInstance3D
		if str(baseboard.get_meta("wall_type", "")) != "facade":
			continue
		facade_segments.append(baseboard)
		assert_almost_eq(float(baseboard.get_meta("wall_y_min")), 0.14, 0.001)
		assert_almost_eq(float(baseboard.get_meta("wall_y_max")), 0.23, 0.001)
		assert_almost_eq(float(baseboard.get_meta("wall_n_max")) - float(baseboard.get_meta("wall_n_min")), 0.015, 0.001)
		var min_u: float = float(baseboard.get_meta("wall_u_min"))
		var max_u: float = float(baseboard.get_meta("wall_u_max"))
		var overlaps_door_casing: bool = min_u < door_max - 0.001 and max_u > door_min + 0.001
		assert_false(overlaps_door_casing, "Rodapé não terminou no limite do alisar")
	assert_true(facade_segments.size() >= 2)


func test_foundation_plinth_and_ceiling_cover_external_wall_bounds() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var ceiling := scene.get_node("SealedCeiling") as MeshInstance3D
	var ceiling_bounds: AABB = _world_aabb(ceiling)
	assert_eq(ceiling.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED)
	var count: int = 0
	for node: Node in scene.get_children():
		if node.has_meta("perimeter_plinth"):
			count += 1
			assert_true(_world_aabb(node as MeshInstance3D).position.y <= -0.05)
		if not node.name.begins_with("WallSegment_"):
			continue
		if str(node.get_meta("wall_type", "")) not in ["facade", "rear", "left", "right"]:
			continue
		var wall_bounds: AABB = _world_aabb(node as MeshInstance3D)
		assert_true(ceiling_bounds.position.x <= wall_bounds.position.x + 0.001)
		assert_true(ceiling_bounds.position.z <= wall_bounds.position.z + 0.001)
		assert_true(ceiling_bounds.end.x >= wall_bounds.end.x - 0.001)
		assert_true(ceiling_bounds.end.z >= wall_bounds.end.z - 0.001)
	assert_true(count >= 4)

func test_plinth_and_baseboards_stop_at_all_door_openings() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	for node: Node in scene.get_children():
		if not (node.name.begins_with("InteriorBaseboard_") or node.has_meta("perimeter_plinth")):
			continue
		for door: Dictionary in plan.doors:
			var axis: int = int(door.get("axis", -1))
			if axis != int(node.get_meta("wall_axis", -2)):
				continue
			var bounds: AABB = _world_aabb(node as MeshInstance3D)
			var coordinate: float = float(door.get("z", 0.0)) if axis == 0 else float(door.get("x", 0.0))
			var plane: float = bounds.get_center().z if axis == 0 else bounds.get_center().x
			if absf(coordinate - plane) > 0.20:
				continue
			var start: float = float(door.get("x", 0.0)) if axis == 0 else float(door.get("z", 0.0))
			var half: float = float(door.get("width", 0.9)) * 0.5
			var low: float = bounds.position.x if axis == 0 else bounds.position.z
			var high: float = bounds.end.x if axis == 0 else bounds.end.z
			assert_true(high <= start - half + 0.001 or low >= start + half - 0.001)

func test_sealed_ceiling_and_closed_gables_do_not_intrude_below_wall_top() -> void:
	var plan: HousePlan = _build_terrea()
	var scene: Node3D = HouseMeshBuilder.new().build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var ceiling := scene.get_node("SealedCeiling") as MeshInstance3D
	assert_not_null(ceiling)
	var ceiling_bounds: AABB = _world_aabb(ceiling)
	assert_almost_eq(ceiling_bounds.position.y, plan.floor_height, 0.001)
	assert_almost_eq(float(ceiling.get_meta("ceiling_bottom_y")), plan.floor_height, 0.001)
	assert_almost_eq(float(ceiling.get_meta("ceiling_top_y")), plan.floor_height + 0.18, 0.001)
	for gable_name: String in ["GableFront", "GableRear"]:
		var gable := scene.get_node(gable_name) as MeshInstance3D
		assert_not_null(gable)
		var gable_mesh: ArrayMesh = gable.mesh as ArrayMesh
		assert_true(gable_mesh.get_surface_count() >= 1)
		var arrays: Array = gable_mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		assert_true(vertices.size() >= 24)
		assert_eq(vertices.size(), normals.size())
		for triangle_start: int in range(0, vertices.size(), 3):
			var geometric_normal: Vector3 = (
				(vertices[triangle_start + 1] - vertices[triangle_start])
				.cross(vertices[triangle_start + 2] - vertices[triangle_start])
			).normalized()
			# Godot usa winding horário para a face frontal.
			assert_true(geometric_normal.dot(normals[triangle_start]) < -0.99)
		for vertex: Vector3 in vertices:
			var world_vertex: Vector3 = gable.global_transform * vertex
			assert_true(world_vertex.y >= plan.floor_height - 0.001)

	# Verifica os vértices reais dos elementos de cobertura, incluindo as
	# instâncias de telhas, somente quando estão dentro do volume útil interno.
	var interior_min_x: float = 0.4
	var interior_max_x: float = plan.lot_width - 0.4
	var interior_min_z: float = 3.4
	var interior_max_z: float = plan.lot_depth - 0.4
	for candidate: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var roof_mesh_instance := candidate as MeshInstance3D
		if not (
			roof_mesh_instance.name.begins_with("RoofUnderlay")
			or roof_mesh_instance.name.begins_with("RoofRidge")
			or roof_mesh_instance.name.begins_with("RoofFascia")
			or roof_mesh_instance.name.begins_with("RoofGutter")
		):
			continue
		var roof_mesh: Mesh = roof_mesh_instance.mesh
		for surface_index: int in roof_mesh.get_surface_count():
			var roof_arrays: Array = roof_mesh.surface_get_arrays(surface_index)
			var roof_vertices: PackedVector3Array = roof_arrays[Mesh.ARRAY_VERTEX]
			for local_vertex: Vector3 in roof_vertices:
				var world_vertex: Vector3 = roof_mesh_instance.global_transform * local_vertex
				if (
					world_vertex.x >= interior_min_x and world_vertex.x <= interior_max_x
					and world_vertex.z >= interior_min_z and world_vertex.z <= interior_max_z
				):
					assert_true(world_vertex.y >= plan.floor_height - 0.001, "Cobertura invadiu o pé-direito: %s" % roof_mesh_instance.name)
	var tile_instances := scene.get_node("RoofTilesLeft") as MultiMeshInstance3D
	assert_not_null(tile_instances)
	var tile_multimesh: MultiMesh = tile_instances.multimesh
	var tile_arrays: Array = tile_multimesh.mesh.surface_get_arrays(0)
	var tile_vertices: PackedVector3Array = tile_arrays[Mesh.ARRAY_VERTEX]
	for instance_index: int in tile_multimesh.instance_count:
		var instance_transform: Transform3D = tile_multimesh.get_instance_transform(instance_index)
		for tile_vertex: Vector3 in tile_vertices:
			var world_tile_vertex: Vector3 = tile_instances.global_transform * instance_transform * tile_vertex
			if (
				world_tile_vertex.x >= interior_min_x and world_tile_vertex.x <= interior_max_x
				and world_tile_vertex.z >= interior_min_z and world_tile_vertex.z <= interior_max_z
			):
				assert_true(world_tile_vertex.y >= plan.floor_height - 0.001, "Telha invadiu o pé-direito")


func test_all_exterior_and_boundary_walls_use_twenty_centimeter_thickness() -> void:
	var plan: HousePlan = _build_terrea()
	for wall: Dictionary in plan.interior_walls:
		var wall_type: String = str(wall.get("type", ""))
		if wall_type in ["facade", "rear", "left", "right"]:
			assert_almost_eq(HouseWallGeometry.wall_thickness(wall), 0.20, 0.001)
		elif wall_type == "partition":
			assert_almost_eq(HouseWallGeometry.wall_thickness(wall), 0.15, 0.001)
	for wall: Dictionary in plan.boundary_walls:
		var thickness: float = float(wall.get("depth", 0.0)) if float(wall.get("width", 0.0)) > float(wall.get("depth", 0.0)) else float(wall.get("width", 0.0))
		assert_almost_eq(thickness, 0.20, 0.001)


