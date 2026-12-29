## UuidManager — gera e gerencia UUIDs persistentes para entidades
## (itens, zumbis, veículos, portas, edifícios).
##
## Essencial para persistência e multiplayer: cada entidade do mundo tem um
## UUID único e estável, usado como chave no estado persistido por chunk.
##
## Implementação: UUID v4 (random) via RandomNumberGenerator do Godot 4.
## O RNG é seedado opcionalmente para reprodutibilidade em testes.
class_name UuidManager
extends Resource

## RNG determinístico quando seed definido; aleatório quando 0.
var _rng: RandomNumberGenerator
var _seed: int = 0

func _init() -> void:
	_rng = RandomNumberGenerator.new()

## Define a seed do RNG para reprodutibilidade (0 = aleatório).
func set_seed(seed: int) -> void:
	_seed = seed
	_rng.seed = seed

## Gera um novo UUID v4 em formato string (8-4-4-4-12 hex).
func generate() -> String:
	var bytes: Array = []
	for i in 16:
		bytes.append(_rng.randi() & 0xFF)
	# Seta versão (4) e variant bits (10xx) conforme RFC 4122.
	bytes[6] = (bytes[6] & 0x0F) | 0x40
	bytes[8] = (bytes[8] & 0x3F) | 0x80
	return _format_uuid(bytes)

## Formata 16 bytes em string UUID 8-4-4-4-12.
func _format_uuid(bytes: Array) -> String:
	var hex_chars: Array = []
	for byte in bytes:
		hex_chars.append("%02x" % byte)
	return "%s-%s-%s-%s-%s" % [
		hex_chars.slice(0, 4).join(""),
		hex_chars.slice(4, 8).join(""),
		hex_chars.slice(8, 12).join(""),
		hex_chars.slice(12, 16).join(""),
		hex_chars.slice(16, 32).join(""),
	]

## Validação básica de formato de UUID v4.
func is_valid_uuid(uuid: String) -> bool:
	if uuid.length() != 36:
		return false
	var parts: PackedStringArray = uuid.split("-")
	if parts.size() != 5:
		return false
	if parts[0].length() != 8 or parts[1].length() != 4 or parts[2].length() != 4:
		return false
	if parts[3].length() != 4 or parts[4].length() != 12:
		return false
	# Versão nibble (primeiro char do 3º grupo) deve ser '4'.
	if not parts[2].begins_with("4"):
		return false
	# Todos os chars devem ser hex.
	for part in parts:
		for ch in part:
			if not _is_hex(ch):
				return false
	return true

func _is_hex(ch: String) -> bool:
	return ch in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"]
