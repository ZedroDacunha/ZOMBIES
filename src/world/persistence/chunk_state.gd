## ChunkState — estado mutável de um chunk, indexado por UUID.
##
## Em Fase 0 carrega estado vazio. Nas fases seguintes armazenará alterações
## do jogador: portas quebradas, barricadas, itens removidos, sangue,
## cadáveres, janelas quebradas, incêndios, construções.
##
## A geração determinística base do chunk NUNCA é armazenada aqui — só o
## estado acumulado, que é aplicado sobre a geração base ao recarregar.
class_name ChunkState
extends Resource

## ID do chunk (ex.: "chunk_x12_y-34").
@export var chunk_id: String = ""

## Mapa UUID -> estado persistido.
@export var state: Dictionary = {}

## Define/atualiza o estado de uma entidade UUID.
func set_entity_state(uuid: String, value: Variant) -> void:
	state[uuid] = value

## Obtém o estado de uma entidade UUID. Retorna null se ausente.
func get_entity_state(uuid: String) -> Variant:
	return state.get(uuid, null)

## True se a entidade UUID tem estado persistido.
func has(uuid: String) -> bool:
	return state.has(uuid)

## Remove o estado de uma entidade UUID.
func remove(uuid: String) -> void:
	state.erase(uuid)

## Número de entidades com estado persistido.
func count() -> int:
	return state.size()

## Limpa todo o estado (mantém chunk_id).
func clear() -> void:
	state.clear()
