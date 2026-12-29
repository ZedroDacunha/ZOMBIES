## Testes do HouseSystem, HouseDescriptor e HouseState.
##
## Verifica: derivação de UUID estável, geração de interior, registro
## de elementos destrutíveis, persistência save/load, e carregamento
## tolerante do GLB (asset ausente não quebra o sistema).
extends "res://addons/gut/test.gd"

var system: HouseSystem
var chunk_persistence: ChunkPersistence
var uuid_manager: UuidManager
var generator: InteriorGenerator

func before_each() -> void:
	chunk_persistence = ChunkPersistence.new()
	chunk_persistence.save_dir = "user://test_house_system"
	uuid_manager = UuidManager.new()
	uuid_manager.set_seed(7)
	generator = InteriorGenerator.new()
	system = HouseSystem.new()
	system.setup(generator, chunk_persistence, uuid_manager)

func after_each() -> void:
	var dir := DirAccess.open("user://test_house_system")
	if dir != null:
		dir.remove_tree("user://test_house_system")
	system = null
	chunk_persistence = null
	uuid_manager = null
	generator = null

func _make_descriptor(id: String = "casa_01") -> HouseDescriptor:
	var d := HouseDescriptor.new()
	d.building_id = id
	d.chunk_id = "chunk_%s" % id
	d.seed = 42
	d.typology = InteriorGenerator.Typology.CASA_MURADA
	return d

func test_setup_assigns_components() -> void:
	assert_is_inst(system.interior_generator, InteriorGenerator)
	assert_is_inst(system.chunk_persistence, ChunkPersistence)
	assert_is_inst(system.uuid_manager, UuidManager)

func test_derive_uuid_is_deterministic() -> void:
	var u1: String = HouseDescriptor.derive_uuid("casa_01")
	var u2: String = HouseDescriptor.derive_uuid("casa_01")
	assert_eq(u1, u2)
	assert_false(u1.is_empty())

func test_derive_uuid_differs_per_id() -> void:
	var u1: String = HouseDescriptor.derive_uuid("casa_01")
	var u2: String = HouseDescriptor.derive_uuid("casa_02")
	assert_false(u1 == u2)

func test_derive_uuid_empty_for_empty_id() -> void:
	assert_eq(HouseDescriptor.derive_uuid(""), "")

func test_create_house_returns_state() -> void:
	var d := _make_descriptor()
	var state: HouseState = system.create_house(d)
	assert_is_inst(state, HouseState)
	assert_true(state.is_generated())

func test_create_house_generates_interior() -> void:
	var d := _make_descriptor()
	var state: HouseState = system.create_house(d)
	assert_is_inst(state.interior_layout, InteriorLayout)
	assert_true(state.interior_layout.room_count() >= 1)

func test_create_house_sets_stable_uuid() -> void:
	var d := _make_descriptor("casa_01")
	var state: HouseState = system.create_house(d)
	var expected: String = HouseDescriptor.derive_uuid("casa_01")
	assert_eq(state.descriptor.building_uuid, expected)

func test_create_house_registers_destructibles() -> void:
	var d := _make_descriptor()
	var state: HouseState = system.create_house(d)
	# CASA_MURADA tem portas + janelas registradas como destrutíveis
	assert_true(state.destructible_count() >= 1)

func test_create_house_same_id_returns_cached() -> void:
	var d := _make_descriptor("casa_01")
	var s1: HouseState = system.create_house(d)
	var s2: HouseState = system.create_house(d)
	assert_eq(s1, s2)  # mesma instância, cache funciona

func test_create_house_invalid_descriptor_returns_null() -> void:
	var d := HouseDescriptor.new()
	d.building_id = ""  # inválido
	var state: HouseState = system.create_house(d)
	assert_null(state)

func test_create_house_null_descriptor_returns_null() -> void:
	assert_null(system.create_house(null))

func test_get_house_returns_created() -> void:
	var d := _make_descriptor("casa_09")
	system.create_house(d)
	var state: HouseState = system.get_house("casa_09")
	assert_is_inst(state, HouseState)

func test_get_house_unknown_returns_null() -> void:
	assert_null(system.get_house("nao_existe"))

func test_save_and_load_house_roundtrip() -> void:
	var d := _make_descriptor("casa_save")
	var state: HouseState = system.create_house(d)
	# Quebra uma porta
	var portas: Array = state.building_persistence.elements_of_type("porta")
	if portas.size() > 0:
		state.building_persistence.break_element(portas[0])
	# Salva
	var err: Error = system.save_house("casa_save")
	assert_eq(err, OK)
	# Cria sistema novo e carrega
	var system2 := HouseSystem.new()
	system2.setup(generator, chunk_persistence, uuid_manager)
	var d2 := _make_descriptor("casa_save")
	var state2: HouseState = system2.create_house(d2)
	var loaded: bool = system2.load_house("casa_save")
	assert_true(loaded)
	assert_true(state2.building_persistence.is_broken(portas[0]))

func test_save_house_unknown_returns_error() -> void:
	var err: Error = system.save_house("nao_existe")
	assert_false(err == OK)

func test_load_house_unknown_returns_false() -> void:
	assert_false(system.load_house("nao_existe"))

func test_glb_asset_absent_does_not_break() -> void:
	# Descriptor com caminho de GLB que não existe — deve carregar null sem crashar
	var d := _make_descriptor("casa_sem_glb")
	d.glb_path = "res://assets/buildings/nao_existe.glb"
	var state: HouseState = system.create_house(d)
	assert_null(state.scene)
	assert_true(state.is_generated())  # interior ainda funciona

func test_clear_removes_houses() -> void:
	system.create_house(_make_descriptor("casa_A"))
	system.create_house(_make_descriptor("casa_B"))
	assert_eq(system.house_count(), 2)
	system.clear()
	assert_eq(system.house_count(), 0)
	assert_null(system.get_house("casa_A"))

func test_house_state_helpers() -> void:
	var state := HouseState.new()
	assert_false(state.is_generated())
	assert_false(state.is_scene_loaded())
	assert_eq(state.destructible_count(), 0)

func test_create_house_different_seeds_produce_different_interiors() -> void:
	var d1 := _make_descriptor("casa_s1")
	d1.seed = 1
	var d2 := _make_descriptor("casa_s2")
	d2.seed = 2
	var s1: HouseState = system.create_house(d1)
	var s2: HouseState = system.create_house(d2)
	# Pelo menos um dos arrays deve diferir
	var same: bool = (s1.interior_layout.rooms == s2.interior_layout.rooms)
	assert_false(same)
