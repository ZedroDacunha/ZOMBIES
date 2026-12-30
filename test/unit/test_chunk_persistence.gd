## Testes do ChunkState e ChunkPersistence.
## Usa diretório de save temporário sob user:// e limpa antes/depois.
extends "res://addons/gut/test.gd"

var persistence: ChunkPersistence

func before_each() -> void:
	_cleanup()
	persistence = ChunkPersistence.new()
	persistence.save_dir = "user://test_save_chunks"

func after_each() -> void:
	_cleanup()
	persistence = null

func _cleanup() -> void:
	var dir := DirAccess.open("user://test_save_chunks")
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			dir.remove(file_name)
		file_name = dir.get_next()
	dir.list_dir_end()

func test_chunk_state_set_get_has_remove() -> void:
	var state := ChunkState.new()
	state.chunk_id = "chunk_x0_y0"
	state.set_entity_state("door-uuid-1", {"broken": true})
	assert_true(state.has("door-uuid-1"))
	var door_data: Dictionary = state.get_entity_state("door-uuid-1")
	assert_eq(door_data.get("broken"), true)
	state.remove("door-uuid-1")
	assert_false(state.has("door-uuid-1"))

func test_chunk_state_count_and_clear() -> void:
	var state := ChunkState.new()
	state.set_entity_state("a", 1)
	state.set_entity_state("b", 2)
	assert_eq(state.count(), 2)
	state.clear()
	assert_eq(state.count(), 0)

func test_save_and_load_roundtrip() -> void:
	var state := ChunkState.new()
	state.chunk_id = "chunk_x1_y2"
	state.set_entity_state("window-7", {"broken": true, "barricaded": false})
	state.set_entity_state("loot-3", {"item": "water", "taken": true})
	var err: Error = persistence.save_chunk(state)
	assert_eq(err, OK)
	var loaded := persistence.load_chunk("chunk_x1_y2")
	assert_eq(loaded.chunk_id, "chunk_x1_y2")
	var window_data: Dictionary = loaded.get_entity_state("window-7")
	assert_eq(window_data.get("broken"), true)
	var loot_data: Dictionary = loaded.get_entity_state("loot-3")
	assert_eq(loot_data.get("item"), "water")

func test_load_missing_chunk_returns_empty() -> void:
	var loaded := persistence.load_chunk("chunk_missing")
	assert_eq(loaded.chunk_id, "chunk_missing")
	assert_eq(loaded.count(), 0)

func test_save_empty_chunk_id_fails() -> void:
	var state := ChunkState.new()
	var err: Error = persistence.save_chunk(state)
	assert_false(err == OK)

func test_delete_chunk() -> void:
	var state := ChunkState.new()
	state.chunk_id = "chunk_del"
	persistence.save_chunk(state)
	assert_true(persistence.list_chunk_ids().has("chunk_del"))
	assert_true(persistence.delete_chunk("chunk_del"))
	assert_false(persistence.list_chunk_ids().has("chunk_del"))

func test_list_chunk_ids_reflects_saves() -> void:
	for id in ["chunk_a", "chunk_b", "chunk_c"]:
		var state := ChunkState.new()
		state.chunk_id = id
		persistence.save_chunk(state)
	var ids: Array = persistence.list_chunk_ids()
	assert_eq(ids.size(), 3)
	assert_true(ids.has("chunk_a"))
	assert_true(ids.has("chunk_b"))
	assert_true(ids.has("chunk_c"))

func test_overwrite_existing_chunk() -> void:
	var state := ChunkState.new()
	state.chunk_id = "chunk_ow"
	state.set_entity_state("k", 1)
	persistence.save_chunk(state)
	state.set_entity_state("k", 2)
	persistence.save_chunk(state)
	var loaded := persistence.load_chunk("chunk_ow")
	assert_eq(loaded.get_entity_state("k"), 2)

func test_rejects_chunk_ids_that_are_paths() -> void:
	for invalid_id: String in ["../escape", "..", "/tmp/escape", "chunk\\escape", "C:escape"]:
		var state := ChunkState.new()
		state.chunk_id = invalid_id
		assert_eq(persistence.save_chunk(state), ERR_INVALID_PARAMETER)
		assert_false(persistence.delete_chunk(invalid_id))
		assert_eq(persistence.load_chunk(invalid_id).chunk_id, "")
