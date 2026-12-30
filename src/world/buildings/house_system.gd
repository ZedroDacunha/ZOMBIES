## HouseSystem — orquestra criação/carregamento de edifícios.
##
## Integra os sistemas da Fase 1:
## - HousePlanBuilder + HouseMeshBuilder (item 5): casa procedural
##   determinística por seed, em escala 1:1, separação Estado/Visual
## - InteriorGenerator (item 6): interior genérico determinístico
## - BuildingPersistence (item 7): persiste portas/janetas quebradas
##
## Caminho primário: casa procedural (HousePlan → Node3D via
## HouseMeshBuilder). O GLB opcional é carregado como fallback visual
## se um caminho for configurado e o arquivo existir.
##
## Contrato:
## - Entradas: HouseDescriptor (dados do edifício), componentes de Fase 0
## - Saídas: HouseState com plano, interior, persistência e cena 3D
## - Dependências: HousePlanBuilder, HouseMeshBuilder, InteriorGenerator,
##   BuildingPersistence, ChunkPersistence, UuidManager
class_name HouseSystem
extends Resource

## Construtor de planta lógica (casa procedural, item 5).
var plan_builder: HousePlanBuilder

## Construtor de mesh 3D (casa procedural, item 5).
var mesh_builder: HouseMeshBuilder

## Gerador de interiores genéricos (item 6, fallback/compatibilidade).
var interior_generator: InteriorGenerator

## Persistência de chunks (Fase 0).
var chunk_persistence: ChunkPersistence

## Gerente de UUIDs (Fase 0).
var uuid_manager: UuidManager

## Casas geradas, indexadas por building_id.
var _houses: Dictionary = {}

## Inicializa o sistema com os componentes necessários.
## plan_builder/mesh_builder são o caminho primário (casa procedural);
## interior_generator é usado para o layout genérico do interior.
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

## Cria uma casa a partir de um descriptor.
## Caminho primário: gera HousePlan via plan_builder e constrói a
## cena 3D via mesh_builder. Registra elementos destrutíveis.
## Retorna o HouseState criado. Se o building_id já existir, retorna o existente.
func create_house(descriptor: HouseDescriptor) -> HouseState:
	if descriptor == null or descriptor.building_id.is_empty():
		push_warning("HouseSystem: descriptor inválido")
		return null
	if _houses.has(descriptor.building_id):
		return _houses[descriptor.building_id]

	# Garante o UUID estável derivado do building_id antes de usar
	descriptor.building_uuid = HouseDescriptor.derive_uuid(descriptor.building_id)

	var state := HouseState.new()
	state.descriptor = descriptor

	# Caminho primário: casa procedural
	if plan_builder != null:
		var plan: HousePlan = _build_plan(descriptor)
		state.house_plan = plan
		state.scene = _build_scene(plan, descriptor)
		# Registra elementos destrutíveis a partir do plano
		var bp := BuildingPersistence.new()
		bp.setup(chunk_persistence, uuid_manager, descriptor.building_id, descriptor.chunk_id, descriptor.building_uuid)
		_register_destructibles_from_plan(bp, plan)
		state.building_persistence = bp
	else:
		# Caminho fallback: interior genérico + GLB opcional
		var layout := interior_generator.generate(
			descriptor.seed,
			descriptor.typology,
			descriptor.lot_width,
			descriptor.lot_depth,
		)
		state.interior_layout = layout
		state.scene = _load_scene(descriptor.glb_path)
		var bp := BuildingPersistence.new()
		bp.setup(chunk_persistence, uuid_manager, descriptor.building_id, descriptor.chunk_id, descriptor.building_uuid)
		_register_destructibles(bp, layout)
		state.building_persistence = bp

	_houses[descriptor.building_id] = state
	return state

## Gera o HousePlan procedural a partir do descriptor.
func _build_plan(descriptor: HouseDescriptor) -> HousePlan:
	var seed: int = descriptor.seed
	if seed == 0:
		seed = descriptor.building_id.hash()
	if descriptor.typology == InteriorGenerator.Typology.SOBRADINHO or descriptor.typology == HousePlan.Typology.SOBRADO_2_ANDARES:
		return plan_builder.build_sobrado(seed, descriptor.building_uuid, descriptor.lot_width, descriptor.lot_depth)
	return plan_builder.build_casa_terrea(seed, descriptor.building_uuid, descriptor.lot_width, descriptor.lot_depth)

## Constrói a cena 3D procedural a partir do HousePlan.
## Se mesh_builder ausente, retorna null (sem visual, mas dados OK).
func _build_scene(plan: HousePlan, descriptor: HouseDescriptor) -> Node3D:
	if mesh_builder == null:
		return null
	return mesh_builder.build(plan)

## Registra portas e janelas do HousePlan como elementos destrutíveis.
func _register_destructibles_from_plan(bp: BuildingPersistence, plan: HousePlan) -> void:
	for door in plan.doors:
		bp.register_element("porta", {"broken": false, "uuid": door.get("uuid")})
	for win in plan.windows:
		bp.register_element("janela", {"broken": false, "uuid": win.get("uuid")})

## Registra portas e janelas do InteriorLayout como elementos destrutíveis.
func _register_destructibles(bp: BuildingPersistence, layout: InteriorLayout) -> void:
	for door in layout.doors:
		bp.register_element("porta", {"broken": false})
	for win in layout.windows:
		bp.register_element("janela", {"broken": false})

## Tenta carregar a cena 3D do GLB (fallback visual). Retorna PackedScene ou null.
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

## Obtém a casa gerada por building_id. Retorna null se não existir.
func get_house(building_id: String) -> HouseState:
	return _houses.get(building_id, null)

## Salva o estado do edifício via BuildingPersistence.
## Retorna OK se salvou, erro caso contrário.
func save_house(building_id: String) -> Error:
	var state := _houses.get(building_id, null) as HouseState
	if state == null or state.building_persistence == null:
		return ERR_INVALID_PARAMETER
	return state.building_persistence.save()

## Carrega o estado persistido do edifício e aplica sobre a casa existente.
## Retorna true se estado foi encontrado e aplicado.
func load_house(building_id: String) -> bool:
	var state := _houses.get(building_id, null) as HouseState
	if state == null:
		return false
	return state.building_persistence.load()

## Reseta todas as casas (remove do cache).
func clear() -> void:
	for house in _houses.values():
		if house == null or not is_instance_valid(house):
			continue
		var generated_scene: Variant = house.scene
		if generated_scene is Node and is_instance_valid(generated_scene):
			generated_scene.free()
	_houses.clear()

## Quantidade de casas geradas.
func house_count() -> int:
	return _houses.size()
