## Testes do HouseSystem, HouseDescriptor e HouseState.
##
## Verifica: derivação de UUID estável, geração da casa procedural
## (HousePlan + Node3D), registro de elementos destrutíveis, persistência
## save/load, e carregamento tolerante (asset ausente não quebra).
extends "res://addons/gut/test.gd"

var system: HouseSystem
var chunk_persistence: ChunkPersistence
var uuid_manager: UuidManager
var generator: InteriorGenerator
var plan_builder: HousePlanBuilder
var mesh_builder: HouseMeshBuilder

func test_wall_geometry_uses_fixed_masonry_thickness() -> void:
	var plan: HousePlan = plan_builder.build_casa_terrea(42, "wall-thickness", 12.0, 14.0)
	for wall: Dictionary in plan.interior_walls:
		var expected: float = 0.15 if str(wall.get("type")) == "partition" else 0.20
		assert_almost_eq(HouseWallGeometry.wall_thickness(wall), expected, 0.002)

func before_each() -> void:
	chunk_persistence = ChunkPersistence.new()
	chunk_persistence.save_dir = "user://test_house_system"
	uuid_manager = UuidManager.new()
	uuid_manager.set_seed(7)
	generator = InteriorGenerator.new()
	plan_builder = HousePlanBuilder.new()
	mesh_builder = HouseMeshBuilder.new()
	system = HouseSystem.new()
	system.setup(chunk_persistence, uuid_manager, plan_builder, mesh_builder, generator)

func after_each() -> void:
	if system != null:
		system.clear()
	var dir := DirAccess.open("user://test_house_system")
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir():
				dir.remove(file_name)
			file_name = dir.get_next()
		dir.list_dir_end()
	system = null
	chunk_persistence = null
	uuid_manager = null
	generator = null
	plan_builder = null
	mesh_builder = null

func _make_descriptor(id: String = "casa_01") -> HouseDescriptor:
	var d := HouseDescriptor.new()
	d.building_id = id
	d.chunk_id = "chunk_%s" % id
	d.seed = 42
	d.typology = InteriorGenerator.Typology.CASA_MURADA
	return d

func test_setup_assigns_components() -> void:
	assert_true(system.plan_builder is HousePlanBuilder)
	assert_true(system.mesh_builder is HouseMeshBuilder)
	assert_true(system.chunk_persistence is ChunkPersistence)
	assert_true(system.uuid_manager is UuidManager)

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
	assert_true(state is HouseState)
	assert_true(state.is_plan_generated())

func test_create_house_generates_house_plan() -> void:
	var d := _make_descriptor()
	var state: HouseState = system.create_house(d)
	assert_true(state.house_plan is HousePlan)
	assert_true(state.house_plan.room_count() >= 4)

func test_create_house_builds_node3d_scene() -> void:
	var d := _make_descriptor()
	var state: HouseState = system.create_house(d)
	assert_true(state.scene is Node3D)
	assert_false(state.scene.get_children().is_empty())

func test_create_house_sets_stable_uuid() -> void:
	var d := _make_descriptor("casa_01")
	var state: HouseState = system.create_house(d)
	var expected: String = HouseDescriptor.derive_uuid("casa_01")
	assert_eq(state.descriptor.building_uuid, expected)

func test_create_house_registers_destructibles() -> void:
	var d := _make_descriptor()
	var state: HouseState = system.create_house(d)
	# Casa térrea tem portas + janelas registradas como destrutíveis
	assert_true(state.destructible_count() >= 4)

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
	assert_true(state is HouseState)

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
	system2.setup(chunk_persistence, uuid_manager, plan_builder, mesh_builder, generator)
	var d2 := _make_descriptor("casa_save")
	var state2: HouseState = system2.create_house(d2)
	var loaded: bool = system2.load_house("casa_save")
	assert_true(loaded)
	assert_true(state2.building_persistence.is_broken(portas[0]))
	system2.clear()

func test_save_house_unknown_returns_error() -> void:
	var err: Error = system.save_house("nao_existe")
	assert_false(err == OK)

func test_load_house_unknown_returns_false() -> void:
	assert_false(system.load_house("nao_existe"))

func test_glb_asset_absent_does_not_break() -> void:
	# Sem mesh_builder, GLB ausente — cena null mas plano/interior funcionam
	var sys := HouseSystem.new()
	sys.setup(chunk_persistence, uuid_manager, null, null, generator)
	var d := _make_descriptor("casa_sem_glb")
	d.glb_path = "res://assets/buildings/nao_existe.glb"
	var state: HouseState = sys.create_house(d)
	assert_null(state.scene)
	assert_true(state.is_interior_generated())

func test_clear_removes_houses() -> void:
	system.create_house(_make_descriptor("casa_A"))
	system.create_house(_make_descriptor("casa_B"))
	assert_eq(system.house_count(), 2)
	system.clear()
	assert_eq(system.house_count(), 0)
	assert_null(system.get_house("casa_A"))

func test_house_state_helpers() -> void:
	var state := HouseState.new()
	assert_false(state.is_plan_generated())
	assert_false(state.is_interior_generated())
	assert_false(state.is_scene_loaded())
	assert_eq(state.destructible_count(), 0)

func test_create_house_different_seeds_produce_different_plans() -> void:
	var d1 := _make_descriptor("casa_s1")
	d1.seed = 1
	var d2 := _make_descriptor("casa_s2")
	d2.seed = 2
	var s1: HouseState = system.create_house(d1)
	var s2: HouseState = system.create_house(d2)
	var same: bool = (s1.house_plan.rooms == s2.house_plan.rooms)
	assert_false(same)

func test_create_house_sobrado_uses_sobrado_plan() -> void:
	var d := _make_descriptor("sobrado_1")
	d.typology = InteriorGenerator.Typology.SOBRADINHO
	var state: HouseState = system.create_house(d)
	assert_eq(state.house_plan.typology, HousePlan.Typology.SOBRADO_2_ANDARES)

func test_house_plan_elements_have_uuids() -> void:
	var d := _make_descriptor()
	var state: HouseState = system.create_house(d)
	for door in state.house_plan.doors:
		assert_true(door.has("uuid"))
	for win in state.house_plan.windows:
		assert_true(win.has("uuid"))
		var window_uuid: String = str(win.get("uuid", ""))
		assert_false(window_uuid.is_empty())
		assert_false(state.building_persistence.get_element_state("janela", window_uuid).is_empty())

func _find_interactable(root: Node, persistent_type: String) -> ProceduralInteractable:
	for candidate: Node in root.find_children("*", "Node3D", true, false):
		if candidate is ProceduralInteractable:
			var interactable := candidate as ProceduralInteractable
			if interactable.persistent_type == persistent_type:
				return interactable
	return null

func test_persisted_registration_uses_plan_uuids() -> void:
	var state := system.create_house(_make_descriptor("casa_uuids"))
	for door_data: Dictionary in state.house_plan.doors:
		var uuid: String = str(door_data.get("uuid", ""))
		assert_false(uuid.is_empty())
		assert_false(state.building_persistence.get_element_state("porta", uuid).is_empty())
	for element_data: Dictionary in state.house_plan.interactive_elements:
		if str(element_data.get("type", "")) == "portao":
			var uuid: String = str(element_data.get("uuid", ""))
			assert_false(state.building_persistence.get_element_state("portao", uuid).is_empty())

func test_unload_and_recreate_restores_open_door_and_gate_by_uuid() -> void:
	var descriptor := _make_descriptor("casa_reload")
	var first := system.create_house(descriptor)
	var door := _find_interactable(first.scene as Node, "porta") as ProceduralDoor
	var gate := _find_interactable(first.scene as Node, "portao") as ProceduralGate
	assert_not_null(door)
	assert_not_null(gate)
	assert_true(door.set_open(true))
	door.set_locked(true)
	assert_true(gate.set_open(true))
	var door_uuid: String = door.persistent_uuid
	var gate_uuid: String = gate.persistent_uuid

	assert_eq(system.unload_house("casa_reload"), OK)
	assert_null(system.get_house("casa_reload"))
	assert_eq(system.house_count(), 0)

	var recreated := system.create_house(_make_descriptor("casa_reload"))
	var restored_door := _find_interactable(recreated.scene as Node, "porta") as ProceduralDoor
	var restored_gate := _find_interactable(recreated.scene as Node, "portao") as ProceduralGate
	assert_eq(restored_door.persistent_uuid, door_uuid)
	assert_eq(restored_gate.persistent_uuid, gate_uuid)
	assert_true(restored_door.is_open)
	assert_true(restored_door.is_locked)
	assert_true(restored_gate.is_open)

func test_two_buildings_share_one_chunk_save_without_data_loss() -> void:
	var first_descriptor := _make_descriptor("casa_compartilhada_a")
	first_descriptor.chunk_id = "chunk_duas_casas"
	var second_descriptor := _make_descriptor("casa_compartilhada_b")
	second_descriptor.chunk_id = "chunk_duas_casas"
	var first := system.create_house(first_descriptor)
	var first_door := _find_interactable(first.scene as Node, "porta") as ProceduralDoor
	assert_true(first_door.set_open(true))
	assert_eq(system.save_house("casa_compartilhada_a"), OK)

	var second := system.create_house(second_descriptor)
	var second_gate := _find_interactable(second.scene as Node, "portao") as ProceduralGate
	assert_true(second_gate.set_open(true))
	assert_eq(system.save_house("casa_compartilhada_b"), OK)

	var saved := chunk_persistence.load_chunk("chunk_duas_casas")
	assert_true(saved.has(first.descriptor.building_uuid))
	assert_true(saved.has(second.descriptor.building_uuid))


func test_broken_window_state_survives_save_unload_and_rebuild() -> void:
	var first_state := system.create_house(_make_descriptor("casa_janela_persistente"))
	var first_window: ProceduralWindow
	for candidate: Node in (first_state.scene as Node).find_children("*", "Node3D", true, false):
		if candidate is ProceduralWindow:
			first_window = candidate as ProceduralWindow
			break
	assert_not_null(first_window)
	var stable_uuid: String = first_window.persistent_uuid
	assert_false(stable_uuid.is_empty())
	assert_true(first_window.set_broken(true))
	assert_false((first_window.get_node("BreakableGlass") as MeshInstance3D).visible)
	assert_eq(system.save_house("casa_janela_persistente"), OK)
	assert_eq(system.unload_house("casa_janela_persistente"), OK)

	var restored_state := system.create_house(_make_descriptor("casa_janela_persistente"))
	var restored_window: ProceduralWindow
	for candidate: Node in (restored_state.scene as Node).find_children("*", "Node3D", true, false):
		if candidate is ProceduralWindow:
			restored_window = candidate as ProceduralWindow
			break
	assert_not_null(restored_window)
	assert_eq(restored_window.persistent_uuid, stable_uuid)
	assert_true(restored_window.is_broken)
	assert_false((restored_window.get_node("BreakableGlass") as MeshInstance3D).visible)
	var restored_collision := restored_window.get_node("BreakableGlassCollision") as StaticBody3D
	assert_true((restored_collision.get_child(0) as CollisionShape3D).disabled)
