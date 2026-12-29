## HousePlan — estrutura de dados da planta lógica de uma casa.
##
## Representa o plano arquitetônico em dados puros (simulação),
## separado da malha/visual. Contém lote, muros, cômodos, paredes
## com espessura, portas, janelas e elementos interativos — todos com
## UUID persistente. A mesh builder converte este plano em geometria.
##
## Escala real 1:1 (1 unidade = 1 metro). Pivô base na entrada frontal
## do lote (Y = 0).
##
## Este resource é o "Planta lógica em Resource" solicitada antes da
## geometria — pureza de dados, sem dependência de Node3D/Mesh.
class_name HousePlan
extends Resource

## Tipologia do edifício (HousePlanBuilder.Typology).
var typology: int = 0

## Seed usado para geração determinística.
var seed: int = 0

## UUID estável do edifício (derivado do building_id).
var building_uuid: String = ""

## Largura do lote em metros (X).
var lot_width: float = 12.0

## Profundidade do lote em metros (Z).
var lot_depth: float = 14.0

## Pé-direito interno em metros (2.80 a 3.00).
var floor_height: float = 2.90

## Espessura das paredes internas em metros (0.15).
var inner_wall_thickness: float = 0.15

## Espessura das paredes externas/muros em metros (0.20).
var outer_wall_thickness: float = 0.20

## Altura do muro frontal em metros (para casa térrea com muro alto).
var front_wall_height: float = 2.40

## Lista de muros externos (divisas do lote).
## Cada muro: {uuid, x, z, width(X), depth(Z), height, thickness, type}
var boundary_walls: Array = []

## Lista de paredes internas.
## Cada parede: {uuid, x, z, width(X), depth(Z), height, thickness}
var interior_walls: Array = []

## Lista de cômodos.
## Cada cômodo: {uuid, name, x, z, width(X), depth(Z), floor_level}
var rooms: Array = []

## Lista de portas.
## Cada porta: {uuid, x, z, width, height, type, room_a, room_b, axis}
## axis: 0 = abertura no eixo X, 1 = abertura no eixo Z
var doors: Array = []

## Lista de janelas.
## Cada janela: {uuid, x, z, width, height, wall_side, room_index, glass_breakable}
var windows: Array = []

## Lista de elementos interativos independentes (portões, barricadas,
## interruptores, etc.).
## Cada elemento: {uuid, type, x, z, params}
var interactive_elements: Array = []

## Lista de âncoras lógicas (posição de móveis, loot, pontos de
## entrada de zumbis, áreas internas/externas).
## Cada âncora: {uuid, type, x, z, params}
var anchors: Array = []

## Tipologias suportadas (alinhadas ao prompt).
enum Typology {
	CASA_TERREA,
	SOBRADO_2_ANDARES,
}

## Retorna o número de cômodos.
func room_count() -> int:
	return rooms.size()

## Retorna o número de portas.
func door_count() -> int:
	return doors.size()

## Retorna o número de janelas.
func window_count() -> int:
	return windows.size()

## Retorna o número de muros externos.
func boundary_wall_count() -> int:
	return boundary_walls.size()

## Retorna o número de elementos interativos.
func interactive_count() -> int:
	return interactive_elements.size()

## Retorna o número de âncoras.
func anchor_count() -> int:
	return anchors.size()

## True se o plano está vazio (nenhum cômodo).
func is_empty() -> bool:
	return rooms.is_empty()

## Obtém um cômodo pelo nome. Retorna null se ausente.
func get_room_by_name(name: String) -> Dictionary:
	for room in rooms:
		if room.get("name") == name:
			return room
	return null

## Obtém uma porta pelo tipo. Retorna Array de portas do tipo.
func doors_of_type(door_type: String) -> Array:
	var result: Array = []
	for door in doors:
		if door.get("type") == door_type:
			result.append(door)
	return result

## Reseta o plano (limpa todos os arrays, mantém métricas).
func reset() -> void:
	boundary_walls.clear()
	interior_walls.clear()
	rooms.clear()
	doors.clear()
	windows.clear()
	interactive_elements.clear()
	anchors.clear()
