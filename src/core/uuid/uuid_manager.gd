## UuidManager — gera e gerencia UUIDs persistentes para entidades.
##
## Cada entidade persistente no jogo (porta, janela, barricada, loot, etc.)
## precisa de um identificador único e estável. O UuidManager gerencia a
## geração de UUIDs v4 e a validação de formato.
##
## A semente pode ser definida para reprodução determinística: o mesmo seed
## sempre produz a mesma sequência de UUIDs — essencial para tests e saves
## reproduzíveis.
class_name UuidManager
extends Resource

## Gerador de números aleatórios, seedável para reprodução determinística.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Define a semente do gerador. Mesmo seed = mesma sequência de UUIDs.
func set_seed(seed: int) -> void:
	_rng.seed = seed

## Gera um UUID v4 no formato canônico (8-4-4-4-12).
func generate() -> String:
	var bytes := PackedByteArray()
	bytes.resize(16)
	for i in 16:
		bytes[i] = _rng.randi() & 0xFF
	# RFC 4122: version 4 (bits 12-15 do byte 6)
	bytes[6] = (bytes[6] & 0x0F) | 0x40
	# RFC 4122: variant 10xx (bits 6-7 do byte 8)
	bytes[8] = (bytes[8] & 0x3F) | 0x80
	return _format_uuid(bytes)

## True se o string tem o formato de UUID v4 (8-4-4-4-12, versão 4).
func is_valid_uuid(uuid: String) -> bool:
	if uuid.length() != 36:
		return false
	var parts: PackedStringArray = uuid.split("-")
	if parts.size() != 5:
		return false
	for part in parts:
		if not _is_hex(part):
			return false
	# Versão: o terceiro grupo começa com "4" (UUID v4)
	if not parts[2].begins_with("4"):
		return false
	return true

## Formata 16 bytes hex em UUID canônico 8-4-4-4-12.
func _format_uuid(bytes: PackedByteArray) -> String:
	var hex_chars := PackedStringArray()
	for b in bytes:
		hex_chars.append(_byte_to_hex(b))
	return "%s-%s-%s-%s-%s" % [
		hex_chars.slice(0, 4).join(""),
		hex_chars.slice(4, 8).join(""),
		hex_chars.slice(8, 12).join(""),
		hex_chars.slice(12, 16).join(""),
		hex_chars.slice(16, 20).join(""),
	]

## Converte um byte para dois caracteres hex.
func _byte_to_hex(b: int) -> String:
	var hex := "0123456789abcdef"
	return hex[(b >> 4) & 0x0F] + hex[b & 0x0F]

## True se a string contém apenas caracteres hex.
func _is_hex(s: String) -> bool:
	for c in s:
		if not (c >= "0" and c <= "9") and not (c >= "a" and c <= "f") and not (c >= "A" and c <= "F"):
			return false
	return true
