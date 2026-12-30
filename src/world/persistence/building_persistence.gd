## BuildingPersistence — persistência diferencial por edifício dentro de um chunk.
##
## Usa UUIDs estáveis vindos da planta procedural. Cada save atualiza apenas
## a entrada do edifício no ChunkState existente, preservando as demais casas.
class_name BuildingPersistence
extends Resource

var chunk_persistence: ChunkPersistence
var uuid_manager: UuidManager
var building_id: String = ""
var chunk_id: String = ""
var building_uuid: String = ""
var modifications: Dictionary = {}

func setup(
	persistence: ChunkPersistence,
	uuids: UuidManager,
	building: String,
	chunk: String = "",
	uuid: String = ""
) -> void:
	chunk_persistence = persistence
	uuid_manager = uuids
	building_id = building
	chunk_id = chunk if not chunk.is_empty() else building
	building_uuid = uuid if not uuid.is_empty() else uuids.generate()

## Compatibilidade: registra um elemento com UUID novo gerado pelo UuidManager.
func register_element(element_type: String, initial_state: Dictionary) -> String:
	if uuid_manager == null:
		return ""
	return register_element_with_uuid(element_type, uuid_manager.generate(), initial_state)

## Registra pelo UUID determinístico do plano. Registro repetido não apaga save carregado.
func register_element_with_uuid(
	element_type: String,
	element_uuid: String,
	initial_state: Dictionary
) -> String:
	if element_type.is_empty() or element_uuid.is_empty():
		return ""
	var key: String = _element_key(element_type, element_uuid)
	if not modifications.has(key):
		modifications[key] = {
			"type": element_type,
			"uuid": element_uuid,
			"state": initial_state.duplicate(true),
		}
	return element_uuid

## Atualiza um elemento já registrado pela chave legada type-uuid.
func update_element(element_key: String, new_state: Dictionary) -> bool:
	if not modifications.has(element_key):
		return false
	var entry: Dictionary = modifications[element_key]
	var current_state: Dictionary = entry.get("state", {}).duplicate(true)
	for key: Variant in new_state:
		current_state[key] = new_state[key]
	entry["state"] = current_state
	modifications[element_key] = entry
	return true

## Atualiza estado usando o par estável tipo + UUID.
func update_element_by_uuid(element_type: String, element_uuid: String, new_state: Dictionary) -> bool:
	return update_element(_element_key(element_type, element_uuid), new_state)

## Retorna uma cópia do estado de um elemento, ou Dictionary vazio.
func get_element_state(element_type: String, element_uuid: String) -> Dictionary:
	var key: String = _element_key(element_type, element_uuid)
	if not modifications.has(key):
		return {}
	var entry: Dictionary = modifications[key]
	var value: Variant = entry.get("state", {})
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}

func break_element(element_key: String) -> bool:
	return update_element(element_key, {"broken": true})

func repair_element(element_key: String) -> bool:
	return update_element(element_key, {"broken": false})

func is_broken(element_key: String) -> bool:
	if not modifications.has(element_key):
		return false
	var entry: Dictionary = modifications[element_key]
	var state: Dictionary = entry.get("state", {})
	return bool(state.get("broken", false))

## Salva apenas a entrada deste edifício, preservando outros UUIDs do chunk.
func save() -> Error:
	if chunk_persistence == null:
		return ERR_UNCONFIGURED
	if chunk_id.is_empty() or building_uuid.is_empty():
		return ERR_INVALID_PARAMETER

	var chunk_state: ChunkState = chunk_persistence.load_chunk(chunk_id)
	chunk_state.set_entity_state(building_uuid, modifications.duplicate(true))
	return chunk_persistence.save_chunk(chunk_state)

## Faz merge com registros base para manter compatibilidade com novas versões de plantas.
func load() -> bool:
	if chunk_persistence == null or chunk_id.is_empty() or building_uuid.is_empty():
		return false
	var chunk_state: ChunkState = chunk_persistence.load_chunk(chunk_id)
	if not chunk_state.has(building_uuid):
		return false
	var saved: Variant = chunk_state.get_entity_state(building_uuid)
	if not saved is Dictionary:
		return false
	var merged: Dictionary = modifications.duplicate(true)
	for key: Variant in (saved as Dictionary):
		merged[key] = (saved as Dictionary)[key]
	modifications = merged
	return true

func reset() -> void:
	modifications.clear()

func element_count() -> int:
	return modifications.size()

func elements_of_type(element_type: String) -> Array:
	var result: Array = []
	for key: Variant in modifications:
		var entry: Dictionary = modifications[key]
		if entry.get("type") == element_type:
			result.append(key)
	return result

func _element_key(element_type: String, element_uuid: String) -> String:
	return "%s-%s" % [element_type, element_uuid]
