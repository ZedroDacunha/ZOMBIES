## Testes do InteriorGenerator e InteriorLayout.
##
## Verifica: determinismo (mesmo seed = mesmo layout), variação por
## tipologia, e estrutura dos dados gerados (cômodos, portas, janelas).
extends "res://addons/gut/test.gd"

var generator: InteriorGenerator

func before_each() -> void:
	generator = InteriorGenerator.new()

func after_each() -> void:
	generator = null

func test_generate_returns_interior_layout() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.CASA_MURADA)
	assert_true(layout is InteriorLayout)
	assert_false(layout.is_empty())

func test_same_seed_produces_same_layout() -> void:
	var layout1: InteriorLayout = generator.generate(100, InteriorGenerator.Typology.CASA_MURADA)
	var layout2: InteriorLayout = generator.generate(100, InteriorGenerator.Typology.CASA_MURADA)
	assert_eq(layout1.rooms, layout2.rooms)
	assert_eq(layout1.doors, layout2.doors)
	assert_eq(layout1.windows, layout2.windows)

func test_different_seeds_produce_different_layouts() -> void:
	var layout1: InteriorLayout = generator.generate(1, InteriorGenerator.Typology.CASA_MURADA)
	var layout2: InteriorLayout = generator.generate(2, InteriorGenerator.Typology.CASA_MURADA)
	# Pelo menos um dos arrays deve diferir
	var same: bool = (layout1.rooms == layout2.rooms) and (layout1.doors == layout2.doors) and (layout1.windows == layout2.windows)
	assert_false(same)

func test_layout_has_rooms() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.CASA_MURADA)
	assert_true(layout.room_count() >= 1)

func test_layout_has_entry_door() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.CASA_MURADA)
	var has_entry: bool = false
	for door in layout.doors:
		if door.get("type") == "entrance":
			has_entry = true
			break
	assert_true(has_entry)

func test_layout_rooms_have_required_keys() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.SOBRADINHO)
	for room in layout.rooms:
		assert_true(room.has("name"))
		assert_true(room.has("x"))
		assert_true(room.has("y"))
		assert_true(room.has("width"))
		assert_true(room.has("depth"))

func test_layout_windows_have_room_index() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.PREDIO_BAIXO)
	for win in layout.windows:
		assert_true(win.has("room_index"))
		assert_true(win.has("x"))
		assert_true(win.has("y"))
		assert_true(win.has("wall"))

func test_layout_metadata_is_set() -> void:
	var layout: InteriorLayout = generator.generate(999, InteriorGenerator.Typology.LOJA_COMERCIAL, 15.0, 20.0)
	assert_eq(layout.seed, 999)
	assert_eq(layout.typology, InteriorGenerator.Typology.LOJA_COMERCIAL)
	assert_eq(layout.lot_width, 15.0)
	assert_eq(layout.lot_depth, 20.0)

func test_casa_murada_has_reasonable_room_count() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.CASA_MURADA)
	# CASA_MURADA gera 4-6 cômodos
	assert_true(layout.room_count() >= 4)
	assert_true(layout.room_count() <= 6)

func test_loja_comercial_has_fewer_rooms() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.LOJA_COMERCIAL)
	# LOJA_COMERCIAL gera 2-4 cômodos
	assert_true(layout.room_count() >= 2)
	assert_true(layout.room_count() <= 4)

func test_interior_doors_connect_adjacent_rooms() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.CASA_MURADA)
	for door in layout.doors:
		if door.get("type") == "interior":
			var connected: Array = door.get("connected_rooms")
			assert_eq(connected.size(), 2)

func test_layout_counts_are_consistent() -> void:
	var layout: InteriorLayout = generator.generate(42, InteriorGenerator.Typology.PADARIA)
	assert_eq(layout.room_count(), layout.rooms.size())
	assert_eq(layout.door_count(), layout.doors.size())
	assert_eq(layout.window_count(), layout.windows.size())

func test_empty_layout_when_no_rooms() -> void:
	var layout: InteriorLayout = InteriorLayout.new()
	assert_true(layout.is_empty())
	assert_eq(layout.room_count(), 0)
	assert_eq(layout.door_count(), 0)

func test_generated_room_bounds_and_corridor_are_disjoint() -> void:
	for seed: int in [1, 42, 100]:
		var layout: InteriorLayout = generator.generate(seed, InteriorGenerator.Typology.CASA_MURADA, 12.0, 14.0)
		assert_almost_eq(layout.circulation_bounds.size.x, 1.20, 0.001)
		assert_eq(layout.room_bounds.size(), layout.rooms.size())
		for bounds: AABB in layout.room_bounds:
			if not bounds.is_equal_approx(layout.circulation_bounds):
				assert_false(bounds.intersects(layout.circulation_bounds))
			assert_true(bounds.position.x >= 0.2 - 0.001)
			assert_true(bounds.end.x <= layout.lot_width - 0.2 + 0.001)
		for point: Dictionary in layout.electrical_points:
			assert_false(InteriorGenerator.opening_overlaps(int(point["axis"]), float(point["plane"]),
				float(point["u"]), float(point["y"]), 0.04, 0.06, layout.doors, layout.windows))
		for light: Dictionary in layout.ceiling_lights:
			var bounds: AABB = layout.room_bounds[int(light["room_index"])]
			assert_almost_eq((light["position"] as Vector3).y, bounds.end.y, 0.001)

func test_house_details_use_solid_wall_faces_and_ceiling() -> void:
	var plan := HousePlanBuilder.new().build_casa_terrea(42, "interior-check", 12.0, 14.0)
	var house := HouseMeshBuilder.new().build(plan)
	add_child(house)
	var area := HouseInteriorVolume.new()
	assert_true(area.configure({"x": 0.4, "z": 3.4, "w": 11.2, "d": 10.2}, plan.floor_height))
	house.add_child(area)
	assert_true(area.room_volumes.size() >= 4)
	var details := area.get_node("InteriorDetails") as Node3D
	var walls: Array[Dictionary] = []
	for child: Node in house.get_children():
		if child is MeshInstance3D and str(child.name).begins_with("WallSegment_"):
			var segment := child as MeshInstance3D
			walls.append({"bounds": segment.transform * segment.get_aabb(),
				"axis": int(segment.get_meta("wall_axis"))})
	var plates: int = 0
	var lights: int = 0
	var switches: int = 0
	for child: Node in details.get_children():
		if str(child.name).begins_with("SwitchPlate"):
			switches += 1
		if child.has_meta("wall_axis"):
			plates += 1
			var axis: int = int(child.get_meta("wall_axis"))
			var plane: float = float(child.get_meta("wall_plane"))
			var u: float = float(child.get_meta("u"))
			var y: float = float(child.get_meta("y"))
			var center := Vector3(u, y, plane) if axis == 0 else Vector3(plane, y, u)
			var room := AABB(center - Vector3(0.1, 0.1, 0.1), Vector3.ONE * 0.2)
			assert_true(InteriorGenerator._solid_at(walls, room, axis, plane, u, y, 0.04, 0.06))
		if str(child.name).begins_with("CeilingBase_"):
			lights += 1
			var base := child as MeshInstance3D
			var bounds: AABB = base.transform * base.get_aabb()
			assert_almost_eq(bounds.end.y, plan.floor_height, 0.001)
	assert_true(plates > 0)
	assert_true(switches > 0)
	assert_not_null(details.get_node_or_null("Ceramic_cozinha"))
	assert_not_null(details.get_node_or_null("Ceramic_banheiro"))
	assert_eq(lights, area.room_volumes.size())
	area.set_lighting_power(true)
	remove_child(house)
	house.free()

func test_residential_lights_are_centered_on_the_actual_floors() -> void:
	var plan := HousePlanBuilder.new().build_casa_terrea(42, "centers", 8.8, 12.35)
	var house := HouseMeshBuilder.new().build(plan)
	add_child(house)
	var area := HouseInteriorVolume.new()
	assert_true(area.configure({"x": 0.4, "z": 3.4, "w": 8.0, "d": 8.55}, plan.floor_height))
	house.add_child(area)
	var details := area.get_node("InteriorDetails")
	for room: Dictionary in plan.rooms:
		var name: String = str(room["name"])
		var base := details.get_node_or_null("CeilingBase_" + name) as MeshInstance3D
		assert_not_null(base)
		if base == null:
			continue
		assert_almost_eq(base.position.x, float(room["x"]) + float(room["width"]) * 0.5, 0.001)
		assert_almost_eq(base.position.z, float(room["z"]) + float(room["depth"]) * 0.5, 0.001)
		assert_almost_eq((base.transform * base.get_aabb()).end.y, plan.floor_height, 0.001)
	remove_child(house)
	house.free()
