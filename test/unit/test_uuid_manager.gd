## Testes do UuidManager.
extends "res://addons/gut/test.gd"

var manager: UuidManager

func before_each() -> void:
	manager = UuidManager.new()

func after_each() -> void:
	manager = null

func test_generate_returns_valid_uuid_format() -> void:
	var uuid: String = manager.generate()
	assert_eq(uuid.length(), 36)
	assert_true(manager.is_valid_uuid(uuid))

func test_is_valid_uuid_rejects_garbage() -> void:
	assert_false(manager.is_valid_uuid("not-a-uuid"))
	assert_false(manager.is_valid_uuid(""))
