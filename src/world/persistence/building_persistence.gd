## BuildingPersistence — persistência de alterações de um edifício.
##
## Usa o ChunkPersistence da Fase 0 para salvar e carregar o estado
## modificável de um edifício: portas quebradas, janelas quebradas,
## barricadas, itens marcados. Cada elemento destrutível tem um UUID
## único, e o estado é armazenado no arquivo de chunk via ChunkPersistence.
##
## A geração base do interior (InteriorLayout) nunca é armazenada —
## apenas o estado acumulado do jogador, que é aplicado sobre a
## geração determinística base ao recarregar.
##
## Contrato:
## - Entradas: ChunkPersistence, building_id, chunk_id
## - Saídas: estado modificável do edifício (Dictionary UUID → valor)
## - Dependências: ChunkPersistence, UuidManager
class_name BuildingPersistence
extends Resource

## ChunkPersistence usado para salvar/carregar o estado.
var chunk_persistence: ChunkPersistence

## UuidManager usado para gerar UUIDs para elementos destrutíveis.
var uuid_manager: UuidManager

## ID do edifício (ex: "casa_fronteiriça_01").
var building_id: String = ""

## Chunk ID usado para persistência (pode ser igual ao building_id).
var chunk_id: String = ""

## UUID do edifício para indexação no estado do chunk.
var building_uuid: String = ""

## Mapa UUID → estado do elemento destrutível.
## Ex: { "porta-abc123": {"broken": true}, "janela-xyz": {"broken": false} }
var modifications: Dictionary = {}

## Inicializa o sistema com os componentes necessários.
## persistence: ChunkPersistence, uuids: UuidManager,
## building: ID do edifício, chunk: ID do chunk para persistência,
## uuid: UUID estável opcional (ex: derivado do building_id). Se vazio,
## um UUID aleatório é gerado.
func setup(persistence: ChunkPersistence, uuids: UuidManager, building: String, chunk: String = "", uuid: String = "") -> void:
	chunk_persistence = persistence
	uuid_manager = uuids
	building_id = building
	chunk_id = chunk if not chunk.is_empty() else building
	building_uuid = uuid if not uuid.is_empty() else uuids.generate()

## Registra um elemento destrutível no edifício com um estado inicial.
## element_type: tipo do elemento (ex: "porta", "janela", "barricada").
## element_uuid: UUID específico do elemento (gerado externamente ou por este sistema).
## initial_state: estado inicial (Dictionary).
## Retorna o UUID do elemento.
func register_element(element_type: String, initial_state: Dictionary) -> String:
	var element_uuid: String = uuid_manager.generate()
	var key := "%s-%s" % [element_type, element_uuid]
	modifications[key] = {
		"type": element_type,
		"uuid": element_uuid,
		"state": initial_state,
	}
	return element_uuid

## Atualiza o estado de um elemento destrutível.
## element_key: chave do elemento (ex: "porta-<uuid>").
## new_state: novo estado (Dictionary).
## Retorna true se o elemento foi encontrado e atualizado.
func update_element(element_key: String, new_state: Dictionary) -> bool:
	if not modifications.has(element_key):
		return false
	var entry: Dictionary = modifications[element_key]
	entry["state"] = new_state
	modifications[element_key] = entry
	return true

## Marca um elemento como quebrado.
## element_key: chave do elemento.
## Retorna true se o elemento foi encontrado e marcado.
func break_element(element_key: String) -> bool:
	return update_element(element_key, {"broken": true})

## Marca um elemento como reparado.
## element_key: chave do elemento.
## Retorna true se o elemento foi encontrado e reparado.
func repair_element(element_key: String) -> bool:
	return update_element(element_key, {"broken": false})

## True se um elemento está quebrado.
func is_broken(element_key: String) -> bool:
	if not modifications.has(element_key):
		return false
	return modifications[element_key].get("state", {}).get("broken", false)

## Salva o estado do edifício no chunk via ChunkPersistence.
## Retorna OK se salvou com sucesso, erro caso contrário.
func save() -> Error:
	if chunk_persistence == null:
		return ERR_UNCONFIGURED
	if chunk_id.is_empty():
		return ERR_INVALID_PARAMETER
	var state := ChunkState.new()
	state.chunk_id = chunk_id
	state.set_entity_state(building_uuid, modifications)
	return chunk_persistence.save_chunk(state)

## Carrega o estado do edifício do chunk via ChunkPersistence.
## Aplica o estado carregado sobre o estado atual.
## Retorna true se encontrou estado salvo, false caso contrário.
func load() -> bool:
	if chunk_persistence == null:
		return false
	if chunk_id.is_empty():
		return false
	var state: ChunkState = chunk_persistence.load_chunk(chunk_id)
	if not state.has(building_uuid):
		return false
	var saved: Dictionary = state.get_entity_state(building_uuid)
	if typeof(saved) != TYPE_DICTIONARY:
		return false
	modifications = saved
	return true

## Reseta o estado do edifício (remove todas as modificações).
func reset() -> void:
	modifications.clear()

## Retorna o número de elementos registrados.
func element_count() -> int:
	return modifications.size()

## Retorna a lista de elementos de um tipo específico.
## element_type: tipo a filtrar (ex: "porta").
## Retorna Array de chaves de elementos do tipo especificado.
func elements_of_type(element_type: String) -> Array:
	var result: Array = []
	for key in modifications:
		if modifications[key].get("type") == element_type:
			result.append(key)
	return result
