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
	assert_is_inst(layout, InteriorLayout)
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
