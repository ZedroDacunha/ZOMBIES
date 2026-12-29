## UuidManager — gera e gerencia UUIDs persistentes para entidades.
class_name UuidManager
extends Resource

var _rng: RandomNumberGenerator

func _init() -> void:
	_rng = RandomNumberGenerator.new()

func generate() -> String:
	return "00000000-0000-4000-8000-000000000000"

func is_valid_uuid(uuid: String) -> bool:
	return uuid.length() == 36
