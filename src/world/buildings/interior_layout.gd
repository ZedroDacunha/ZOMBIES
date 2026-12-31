## InteriorLayout — dados de um interior gerado (resultado do InteriorGenerator).
##
## Resource puro de dados: armazena o layout de cômodos, portas e
## janelas de um interior. A renderização é responsabilidade da
## camada de apresentação, não deste recurso.
class_name InteriorLayout
extends Resource

## Tipologia do edifício (corresponde a InteriorGenerator.Typology).
var typology: int = 0

## Seed usado para geração (para reprodução determinística).
var seed: int = 0

## Largura do terreno em metros.
var lot_width: float = 10.0

## Profundidade do terreno em metros.
var lot_depth: float = 12.0

## Cômodos: Array de Dicionários {name, x, y, width, depth}.
var rooms: Array = []

## Portas: Array de Dicionários {x, y, type, connected_rooms}.
var doors: Array = []

## Janelas: Array de Dicionários {x, y, room_index, wall}.
var windows: Array = []

## Bounds no espaço local do edifício, entre as faces acabadas.
var room_bounds: Array[AABB] = []
var circulation_bounds: AABB
var finishes: Array[Dictionary] = []
var electrical_points: Array[Dictionary] = []
var ceiling_lights: Array[Dictionary] = []
var furniture_anchors: Array[Dictionary] = []

## Retorna o número total de cômodos.
func room_count() -> int:
	return rooms.size()

## Retorna o número total de portas.
func door_count() -> int:
	return doors.size()

## Retorna o número total de janelas.
func window_count() -> int:
	return windows.size()

## True se o layout está vazio (nenhum cômodo gerado).
func is_empty() -> bool:
	return rooms.is_empty()
