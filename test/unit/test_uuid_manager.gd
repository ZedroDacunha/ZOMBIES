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

func test_generated_uuid_has_version_nibble_4() -> void:
	var uuid: String = manager.generate()
	var parts: PackedStringArray = uuid.split("-")
	assert_eq(parts[2].char_at(0), "4")

func test_generate_is_unique_across_calls() -> void:
	var seen: Dictionary = {}
	var collisions: int = 0
	for i in 1000:
		var uuid: String = manager.generate()
		if seen.has(uuid):
			collisions += 1
		seen[uuid] = true
	assert_eq(collisions, 0)

func test_seeded_manager_is_deterministic() -> void:
	var a: UuidManager = UuidManager.new()
	var b: UuidManager = UuidManager.new()
	a.set_seed(12345)
	b.set_seed(12345)
	assert_eq(a.generate(), b.generate())
	assert_eq(a.generate(), b.generate())

func test_unseeded_managers_differ() -> void:
	var a: UuidManager = UuidManager.new()
	var b: UuidManager = UuidManager.new()
	assert_false(a.generate() == b.generate())

func test_is_valid_uuid_rejects_garbage() -> void:
	assert_false(manager.is_valid_uuid("not-a-uuid"))
	assert_false(manager.is_valid_uuid(""))
	assert_false(manager.is_valid_uuid("12345678-1234-1234-1234-1234567890ab-extra"))
	assert_false(manager.is_valid_uuid("12345678-1234-1234-1234-1234567890a"))
	# UUID v3 (versão 3) não é v4.
	assert_false(manager.is_valid_uuid("12345678-1234-3234-1234-1234567890ab"))

func test_is_valid_uuid_accepts_generated() -> void:
	for i in 100:
		assert_true(manager.is_valid_uuid(manager.generate()))
