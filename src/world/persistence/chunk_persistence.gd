## ChunkPersistence — salva/carrega estado de chunks em arquivos JSON.
##
## Em Fase 0: mecanismo funcional com estado vazio. Nas fases seguintes
## persiste portas quebradas, barricadas, loot, sangue, cadáveres, etc.
## vinculados ao chunk/UUID único — mesmo após descarregar e recarregar.
##
## Arquivos: <save_dir>/chunks/<chunk_id>.json
## Estrutura: { "chunk_id": "...", "state": { "<uuid>": <valor>, ... } }
class_name ChunkPersistence
extends Resource

## Diretório base de save. Default: user://save/chunks
@export var save_dir: String = "user://save/chunks"

## UUID do gestor, usado para validar compatibilidade de save (Fase 0: "v1").
@export var save_version: String = "v1"

## Caminho do arquivo de um chunk.
func _chunk_path(chunk_id: String) -> String:
	return "%s/%s.json" % [save_dir, chunk_id]

## Garantia que o diretório de save existe.
func _ensure_dir() -> Error:
	var dir := DirAccess.open(save_dir)
	if dir == null:
		return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_dir))
	return OK

## Salva o estado de um chunk. Retorna OK ou erro.
func save_chunk(chunk_state: ChunkState) -> Error:
	if chunk_state.chunk_id.is_empty():
		return ERR_INVALID_PARAMETER
	var err: Error = _ensure_dir()
	if err != OK:
		return err
	var data := {
		"save_version": save_version,
		"chunk_id": chunk_state.chunk_id,
		"state": chunk_state.state,
	}
	var file := FileAccess.open(_chunk_path(chunk_state.chunk_id), FileAccess.WRITE)
	if file == null:
		return ERR_FILE_CANT_OPEN
	file.store_string(JSON.stringify(data))
	file.close()
	return OK

## Carrega o estado de um chunk. Retorna ChunkState vazio se ausente/inválido.
func load_chunk(chunk_id: String) -> ChunkState:
	var result := ChunkState.new()
	result.chunk_id = chunk_id
	var file := FileAccess.open(_chunk_path(chunk_id), FileAccess.READ)
	if file == null:
		return result
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return result
	var data_dict: Dictionary = parsed
	var state_dict: Dictionary = data_dict.get("state", {})
	if typeof(state_dict) == TYPE_DICTIONARY:
		result.state = state_dict
	return result

## Remove o arquivo de um chunk. Retorna true se removido ou inexistente.
func delete_chunk(chunk_id: String) -> bool:
	var dir := DirAccess.open(save_dir)
	if dir == null:
		return false
	return dir.remove_file("%s.json" % chunk_id) == OK

## Lista os IDs de chunk com save presente.
func list_chunk_ids() -> Array:
	var dir := DirAccess.open(save_dir)
	if dir == null:
		return []
	var ids: Array = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if fname.ends_with(".json"):
			ids.append(fname.get_basename())
		fname = dir.get_next()
	return ids
