## HouseSystem — geração, estado e ciclo de vida persistente de edifícios.
class_name HouseSystem
extends Resource

var plan_builder: HousePlanBuilder
var mesh_builder: HouseMeshBuilder
var interior_generator: InteriorGenerator
var chunk_persistence: ChunkPersistence
var uuid_manager: UuidManager
var _houses: Dictionary = {}

func setup(
	persistence: ChunkPersistence,
	uuids: UuidManager,
	plan: HousePlanBuilder = null,
	mesh: HouseMeshBuilder = null,
	generator: InteriorGenerator = null,
) -> void:
	chunk_persistence = persistence
	uuid_manager = uuids
	plan_builder = plan
	mesh_builder = mesh
	interior_generator = generator

## Gera e registra a casa; se houver save, restaura os estados após criar a geometria.
func create_house(descriptor: HouseDescriptor) -> HouseState:
	if descriptor == null or descriptor.building_id.is_empty():
		push_warning("HouseSystem: descriptor inválido")
		return null
	if _houses.has(descriptor.building_id):
		return _houses[descriptor.building_id]

	descriptor.building_uuid = HouseDescriptor.derive_uuid(descriptor.building_id)
	var state := HouseState.new()
	state.descriptor = descriptor

	var persistence := BuildingPersistence.new()
	persistence.setup(
		chunk_persistence,
		uuid_manager,
		descriptor.building_id,
		descriptor.chunk_id,
		descriptor.building_uuid
	)
	state.building_persistence = persistence

	if plan_builder != null:
		state.house_plan = _build_plan(descriptor)
		state.scene = _build_scene(state.house_plan)
		_register_destructibles_from_plan(persistence, state.house_plan)
	else:
		if interior_generator == null:
			return null
		state.interior_layout = interior_generator.generate(
			descriptor.seed,
			descriptor.typology,
			descriptor.lot_width,
			descriptor.lot_depth
		)
		state.scene = _load_scene(descriptor.glb_path)
		_register_destructibles(persistence, state.interior_layout)

	persistence.load()
	_apply_persisted_interactables(state)
	_houses[descriptor.building_id] = state
	return state

func _build_plan(descriptor: HouseDescriptor) -> HousePlan:
	var seed_value: int = descriptor.seed if descriptor.seed != 0 else descriptor.building_id.hash()
	if (
		descriptor.typology == InteriorGenerator.Typology.SOBRADINHO
		or descriptor.typology == HousePlan.Typology.SOBRADO_2_ANDARES
	):
		return plan_builder.build_sobrado(
			seed_value,
			descriptor.building_uuid,
			descriptor.lot_width,
			descriptor.lot_depth
		)
	return plan_builder.build_casa_terrea(
		seed_value,
		descriptor.building_uuid,
		descriptor.lot_width,
		descriptor.lot_depth
	)

func _build_scene(plan: HousePlan) -> Node3D:
	if mesh_builder == null:
		return null
	return mesh_builder.build(plan)

## Associa cada porta, janela e portão ao UUID já produzido pela planta.
func _register_destructibles_from_plan(bp: BuildingPersistence, plan: HousePlan) -> void:
	for door_data: Dictionary in plan.doors:
		bp.register_element_with_uuid(
			"porta",
			str(door_data.get("uuid", "")),
			{"broken": false, "open": false, "locked": false}
		)
	for window_data: Dictionary in plan.windows:
		bp.register_element_with_uuid(
			"janela",
			str(window_data.get("uuid", "")),
			{"broken": false}
		)
	for element_data: Dictionary in plan.interactive_elements:
		if str(element_data.get("type", "")) != "portao":
			continue
		bp.register_element_with_uuid(
			"portao",
			str(element_data.get("uuid", "")),
			{"open": false, "locked": false}
		)

func _register_destructibles(bp: BuildingPersistence, layout: InteriorLayout) -> void:
	for _door_data: Dictionary in layout.doors:
		bp.register_element("porta", {"broken": false})
	for _window_data: Dictionary in layout.windows:
		bp.register_element("janela", {"broken": false})

## Aplica os estados diferenciais aos nós gerados com UUID correspondente.
func _apply_persisted_interactables(state: HouseState) -> void:
	var root := state.scene as Node3D
	if root == null or state.building_persistence == null:
		return
	for candidate: Node in root.find_children("*", "Node3D", true, false):
		if candidate is ProceduralWindow:
			var window := candidate as ProceduralWindow
			var window_state: Dictionary = state.building_persistence.get_element_state(
				"janela",
				window.persistent_uuid
			)
			if not window_state.is_empty():
				window.set_broken(bool(window_state.get("broken", false)))
			continue
		if not candidate is ProceduralInteractable:
			continue
		var interactable := candidate as ProceduralInteractable
		var saved := state.building_persistence.get_element_state(
			interactable.persistent_type,
			interactable.persistent_uuid
		)
		if saved.is_empty():
			continue
		# A abertura vem antes do lock para permitir restaurar uma porta aberta e trancada.
		interactable.set_open(bool(saved.get("open", false)))
		interactable.set_locked(bool(saved.get("locked", false)))

## Captura o estado atual das portas/portões antes de salvar.
func _capture_interactable_states(state: HouseState) -> void:
	var root := state.scene as Node3D
	if root == null or state.building_persistence == null:
		return
	for candidate: Node in root.find_children("*", "Node3D", true, false):
		if candidate is ProceduralWindow:
			var window := candidate as ProceduralWindow
			state.building_persistence.update_element_by_uuid(
				"janela",
				window.persistent_uuid,
				{"broken": window.is_broken}
			)
			continue
		if not candidate is ProceduralInteractable:
			continue
		var interactable := candidate as ProceduralInteractable
		state.building_persistence.update_element_by_uuid(
			interactable.persistent_type,
			interactable.persistent_uuid,
			{"open": interactable.is_open, "locked": interactable.is_locked}
		)

func _load_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if not FileAccess.file_exists(path):
		push_warning("HouseSystem: GLB não encontrado em %s — casa sem modelo visual" % path)
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		push_error("HouseSystem: falha ao carregar GLB em %s" % path)
	return scene

func get_house(building_id: String) -> HouseState:
	return _houses.get(building_id, null)

## Salva o estado corrente do edifício e preserva as demais entidades do chunk.
func save_house(building_id: String) -> Error:
	var state := _houses.get(building_id, null) as HouseState
	if state == null or state.building_persistence == null:
		return ERR_INVALID_PARAMETER
	_capture_interactable_states(state)
	return state.building_persistence.save()

## Carrega do disco e aplica o estado aos nós já instanciados.
func load_house(building_id: String) -> bool:
	var state := _houses.get(building_id, null) as HouseState
	if state == null or state.building_persistence == null:
		return false
	if not state.building_persistence.load():
		return false
	_apply_persisted_interactables(state)
	return true

## Descarrega a cena após salvar; recriar o descriptor restaura os estados pelos UUIDs.
func unload_house(building_id: String) -> Error:
	var state := _houses.get(building_id, null) as HouseState
	if state == null:
		return ERR_DOES_NOT_EXIST
	var save_error: Error = save_house(building_id)
	if save_error != OK:
		return save_error
	var generated_scene := state.scene as Node
	if generated_scene != null and is_instance_valid(generated_scene):
		var parent := generated_scene.get_parent()
		if parent != null:
			parent.remove_child(generated_scene)
		generated_scene.free()
	_houses.erase(building_id)
	return OK

func clear() -> void:
	for state_value: Variant in _houses.values():
		var house := state_value as HouseState
		if house == null:
			continue
		var generated_scene := house.scene as Node
		if generated_scene == null or not is_instance_valid(generated_scene):
			continue
		var parent := generated_scene.get_parent()
		if parent != null:
			parent.remove_child(generated_scene)
		generated_scene.free()
	_houses.clear()

func house_count() -> int:
	return _houses.size()
