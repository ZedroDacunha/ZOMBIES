## Testes do UuidManager.
##
## Verifica: formato de UUID v4, validação de entrada, e reprodução
## determinística via seed.
extends "res://addons/gut/test.gd"

var manager: UuidManager

func before_each() -> void:
	manager = UuidManager.new()

func after_each() -> void:
	manager = null

func test_generate_returns_valid_uuid_format() -> void:
	var uuid: String = manager.generate()
	assert_eq(uuid.length(), 36)
	assert_true(uuid.contains("-"))
	assert_true(manager.is_valid_uuid(uuid))

func test_uuid_has_correct_grouping() -> void:
	var uuid: String = manager.generate()
	var parts: PackedStringArray = uuid.split("-")
	assert_eq(parts.size(), 5)
	assert_eq(parts[0].length(), 8)
	assert_eq(parts[1].length(), 4)
	assert_eq(parts[2].length(), 4)
	assert_eq(parts[3].length(), 4)
	assert_eq(parts[4].length(), 12)

func test_uuid_version_is_4() -> void:
	var uuid: String = manager.generate()
	var parts: PackedStringArray = uuid.split("-")
	assert_true(parts[2].begins_with("4"))

func test_is_valid_uuid_rejects_garbage() -> void:
	assert_false(manager.is_valid_uuid("not-a-uuid"))
	assert_false(manager.is_valid_uuid(""))
	assert_false(manager.is_valid_uuid("12345678-1234-1234-1234-12345678901"))
	assert_false(manager.is_valid_uuid("12345678-1234-1234-1234-12345678901z"))

func test_is_valid_uuid_rejects_wrong_version() -> void:
	# UUID v1 tem versão "1", não "4"
	assert_false(manager.is_valid_uuid("12345678-1234-1134-8234-123456789012"))

func test_is_valid_uuid_accepts_valid_v4() -> void:
	assert_true(manager.is_valid_uuid("12345678-1234-4234-8234-123456789012"))

func test_seed_produces_deterministic_sequence() -> void:
	var m1: UuidManager = UuidManager.new()
	m1.set_seed(42)
	var m2: UuidManager = UuidManager.new()
	m2.set_seed(42)
	assert_eq(m1.generate(), m2.generate())
	assert_eq(m1.generate(), m2.generate())

func test_different_seeds_produce_different_uuids() -> void:
	var m1: UuidManager = UuidManager.new()
	m1.set_seed(1)
	var m2: UuidManager = UuidManager.new()
	m2.set_seed(2)
	assert_false(m1.generate() == m2.generate())
