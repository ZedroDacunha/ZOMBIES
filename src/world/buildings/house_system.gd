## HouseSystem — orquestra criação/carregamento de edifícios.
##
## Integra os sistemas da Fase 1:
## - InteriorGenerator (item 6): gera o interior determinístico por seed
## - BuildingPersistence (item 7): persiste portas/janetas quebradas
## - Carrega o modelo 3D da fachada (GLB) para a View renderizar (item 5)
##
## O GLB é carregado de forma tolerante: se o arquivo não existir
## (asset ainda não baixado), a cena fica null e o interior/persistência
## continuam funcionando — o jogo não quebra sem o modelo visual.
##
## Contrato:
## - Entradas: HouseDescriptor (dados do edifício), componentes de Fase 0
## - Saídas: HouseState com interior, persistência e cena 3D
## - Dependências: InteriorGenerator, BuildingPersistence, ChunkPersistence, UuidManager
class_name HouseSystem
extends Resource

## Gerador de interiores.
var interior_generator: InteriorGenerator

## Persistência de chunks (Fase 0).
var chunk_persistence: ChunkPersistence

## Gerente de UUIDs (Fase 0).
var uuid_manager: UuidManager

## Casas geradas, indexadas por building_id.
var _houses: Dictionary = {}

## Inicializa o sistema com os componentes necessários.
func setup(generator: InteriorGenerator, persistence: ChunkPersistence, uuids: UuidManager) -> void:
	interior_generator = generator
	chunk_persistence = persistence
	uuid_manager = uuids

## Cria uma casa a partir de um descriptor: gera o interior, registra
## elementos destrutíveis e tenta carregar a cena 3D.
## Retorna o HouseState criado. Se o building_id já existir, retorna o existente.
func create_house(descriptor: HouseDescriptor) -> HouseState:
	if descriptor == null or not descriptor.is_valid():
		push_error("HouseSystem: descriptor inválido")
		return null
	if _houses.has(descriptor.building_id):
		return _houses[descriptor.building_id]

	# Garante o UUID estável derivado do building_id
	descriptor.building_uuid = HouseDescriptor.derive_uuid(descriptor.building_id)

	# Gera o interior determinístico
	var layout := interior_generator.generate(
		descriptor.seed,
		descriptor.typology,
		descriptor.lot_width,
		descriptor.lot_depth,
	)

	# Cria o sistema de persistência do edifício
	var bp := BuildingPersistence.new()
	bp.setup(chunk_persistence, uuid_manager, descriptor.building_id, descriptor.chunk_id, descriptor.building_uuid)
	_register_destructibles(bp, layout)

	var state := HouseState.new()
	state.descriptor = descriptor
	state.interior_layout = layout
	state.building_persistence = bp
	state.scene = _load_scene(descriptor.glb_path)

	_houses[descriptor.building_id] = state
	return state

## Registra portas e janelas como elementos destrutíveis na persistência.
func _register_destructibles(bp: BuildingPersistence, layout: InteriorLayout) -> void:
	for door in layout.doors:
		bp.register_element("porta", {"broken": false})
	for win in layout.windows:
		bp.register_element("janela", {"broken": false})

## Tenta carregar a cena 3D do GLB. Retorna PackedScene ou null se
## o arquivo não existir ou o carregamento falhar.
func _load_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	# FileAccess.file_exists aceita res:// e user://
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
	_houses.clear()

## Quantidade de casas geradas.
func house_count() -> int:
	return _houses.size()
