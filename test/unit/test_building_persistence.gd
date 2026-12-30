## Testes do BuildingPersistence.
##
## Verifica: registro de elementos, atualização de estado, marcar
## quebrado/reparado, save/load via ChunkPersistence e filter por tipo.
extends "res://addons/gut/test.gd"

var persistence: BuildingPersistence
var chunk_persistence: ChunkPersistence
var uuid_manager: UuidManager

func before_each() -> void:
	chunk_persistence = ChunkPersistence.new()
	chunk_persistence.save_dir = "user://test_building_persist"
	uuid_manager = UuidManager.new()
	uuid_manager.set_seed(42)
	persistence = BuildingPersistence.new()
	persistence.setup(chunk_persistence, uuid_manager, "casa_fronteiriça_01", "chunk_casa_01")

func after_each() -> void:
	# Limpa o diretório de teste
	var dir := DirAccess.open("user://test_building_persist")
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir():
				dir.remove(file_name)
			file_name = dir.get_next()
		dir.list_dir_end()
	persistence = null
	chunk_persistence = null
	uuid_manager = null

func test_setup_assigns_building_uuid() -> void:
	assert_false(persistence.building_uuid.is_empty())
	assert_eq(persistence.building_id, "casa_fronteiriça_01")

func test_setup_accepts_stable_uuid() -> void:
	# Passar um UUID estável faz o sistema usá-lo (essencial para save/load)
	var p: BuildingPersistence = BuildingPersistence.new()
	p.setup(chunk_persistence, uuid_manager, "casa_X", "chunk_X", "stable-uuid-123")
	assert_eq(p.building_uuid, "stable-uuid-123")
	assert_eq(p.chunk_id, "chunk_X")

func test_register_element_returns_uuid() -> void:
	var uuid: String = persistence.register_element("porta", {"broken": false})
	assert_false(uuid.is_empty())
	assert_eq(persistence.element_count(), 1)

func test_register_multiple_elements() -> void:
	persistence.register_element("porta", {"broken": false})
	persistence.register_element("janela", {"broken": false})
	persistence.register_element("barricada", {"present": false})
	assert_eq(persistence.element_count(), 3)

func test_register_element_stores_type_and_state() -> void:
	var key: String = "porta-test"
	persistence.register_element("porta", {"broken": false})
	# O primeiro elemento registrado deve ter tipo "porta"
	var keys: Array = persistence.elements_of_type("porta")
	assert_eq(keys.size(), 1)

func test_update_element_changes_state() -> void:
	persistence.register_element("porta", {"broken": false})
	var key: String = persistence.elements_of_type("porta")[0]
	var ok: bool = persistence.update_element(key, {"broken": true, "reinforced": true})
	assert_true(ok)
	assert_true(persistence.is_broken(key))

func test_update_element_unknown_returns_false() -> void:
	assert_false(persistence.update_element("nao-existe", {"broken": true}))

func test_break_element() -> void:
	persistence.register_element("janela", {"broken": false})
	var key: String = persistence.elements_of_type("janela")[0]
	assert_true(persistence.break_element(key))
	assert_true(persistence.is_broken(key))

func test_repair_element() -> void:
	persistence.register_element("porta", {"broken": true})
	var key: String = persistence.elements_of_type("porta")[0]
	assert_true(persistence.repair_element(key))
	assert_false(persistence.is_broken(key))

func test_is_broken_unknown_returns_false() -> void:
	assert_false(persistence.is_broken("nao-existe"))

func test_save_and_load_roundtrip() -> void:
	persistence.register_element("porta", {"broken": false})
	persistence.register_element("janela", {"broken": false})
	var porta_key: String = persistence.elements_of_type("porta")[0]
	persistence.break_element(porta_key)

	var err: Error = persistence.save()
	assert_eq(err, OK)

	# Cria um novo sistema e carrega
	var persistence2: BuildingPersistence = BuildingPersistence.new()
	persistence2.setup(chunk_persistence, uuid_manager, "casa_fronteiriça_01", "chunk_casa_01")
	# O UUID do building será diferente (novo UUID), então precisamos
	# carregar usando o mesmo UUID
	persistence2.building_uuid = persistence.building_uuid

	var loaded: bool = persistence2.load()
	assert_true(loaded)
	assert_eq(persistence2.element_count(), 2)
	assert_true(persistence2.is_broken(porta_key))

func test_load_returns_false_when_no_saved_state() -> void:
	var persistence2: BuildingPersistence = BuildingPersistence.new()
	persistence2.setup(chunk_persistence, uuid_manager, "edificio_novo", "chunk_novo")
	persistence2.building_uuid = "uuid-que-nao-existe"
	assert_false(persistence2.load())

func test_elements_of_type_filters_correctly() -> void:
	persistence.register_element("porta", {"broken": false})
	persistence.register_element("porta", {"broken": false})
	persistence.register_element("janela", {"broken": false})
	var portas: Array = persistence.elements_of_type("porta")
	var janelas: Array = persistence.elements_of_type("janela")
	assert_eq(portas.size(), 2)
	assert_eq(janelas.size(), 1)

func test_reset_clears_modifications() -> void:
	persistence.register_element("porta", {"broken": false})
	persistence.register_element("janela", {"broken": false})
	assert_eq(persistence.element_count(), 2)
	persistence.reset()
	assert_eq(persistence.element_count(), 0)

func test_save_without_setup_returns_error() -> void:
	var p: BuildingPersistence = BuildingPersistence.new()
	var err: Error = p.save()
	assert_false(err == OK)

func test_load_without_setup_returns_false() -> void:
	var p: BuildingPersistence = BuildingPersistence.new()
	assert_false(p.load())

func test_register_element_with_stable_uuid_and_preserve_existing_state() -> void:
	var stable_uuid := "door-stable-uuid-01"
	assert_eq(
		persistence.register_element_with_uuid("porta", stable_uuid, {"open": false}),
		stable_uuid
	)
	assert_true(persistence.update_element_by_uuid("porta", stable_uuid, {"open": true}))
	persistence.register_element_with_uuid("porta", stable_uuid, {"open": false})
	assert_eq(persistence.get_element_state("porta", stable_uuid), {"open": true})
	assert_eq(persistence.element_count(), 1)

func test_save_merges_buildings_in_same_chunk_without_overwriting() -> void:
	var first := BuildingPersistence.new()
	first.setup(chunk_persistence, uuid_manager, "casa_a", "chunk_compartilhado", "building-a")
	var second := BuildingPersistence.new()
	second.setup(chunk_persistence, uuid_manager, "casa_b", "chunk_compartilhado", "building-b")
	first.register_element_with_uuid("porta", "door-a", {"open": true})
	second.register_element_with_uuid("porta", "door-b", {"open": false})
	assert_eq(first.save(), OK)
	assert_eq(second.save(), OK)
	var saved := chunk_persistence.load_chunk("chunk_compartilhado")
	assert_true(saved.has("building-a"))
	assert_true(saved.has("building-b"))
