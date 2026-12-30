## InteriorGenerator — geração determinística de interiores por seed.
##
## Gera o layout de um interior de edifício (cômodos, posições de
## portas e janelas) a partir de um seed. Mesmo seed = mesmo interior,
## conforme o PLAN.md: essencial para persistência e multiplayer.
##
## A estratégia é modular: cada tipologia tem regras de composição
## (quantos cômodos, disposições) e o RNG seedado decide a variação.
## Os dados gerados são puros (Dictionary/Array) — a renderização
## é responsabilidade da View, não deste sistema.
##
## Contrato:
## - Entradas: seed (int), tipologia (String), dimensões do terreno
## - Saídas: InteriorLayout com cômodos, portas, janelas
## - Determinístico: mesmo seed + tipologia = mesmo layout
class_name InteriorGenerator
extends Resource

## Tipologias de edifícios suportadas.
enum Typology {
	CASA_MURADA,
	SOBRADINHO,
	PREDIO_BAIXO,
	LOJA_COMERCIAL,
	FARMACIA,
	PADARIA,
	MERCADO,
	OFICINA,
}

## RNG seedado para geração determinística.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Gera um layout de interior a partir do seed e tipologia.
## seed: valor inteiro para reprodução determinística.
## typology: tipologia do edifício (Typology).
## lot_width: largura do terreno em metros.
## lot_depth: profundidade do terreno em metros.
## Retorna um InteriorLayout com cômodos, portas e janelas.
func generate(seed: int, typology: Typology, lot_width: float = 10.0, lot_depth: float = 12.0) -> InteriorLayout:
	_rng.seed = seed
	var layout := InteriorLayout.new()
	layout.typology = typology
	layout.lot_width = lot_width
	layout.lot_depth = lot_depth
	layout.seed = seed

	# Define o número de cômodos baseado na tipologia
	var num_rooms := _room_count_for_typology(typology)
	layout.rooms = _generate_rooms(num_rooms, lot_width, lot_depth)

	# Gera portas (entrada principal + portas entre cômodos)
	layout.doors = _generate_doors(layout.rooms, typology)

	# Gera janelas (cada cômodo tem 1-2 janelas)
	layout.windows = _generate_windows(layout.rooms, lot_width, lot_depth)

	return layout

## Define o número de cômodos para cada tipologia.
func _room_count_for_typology(typology: Typology) -> int:
	match typology:
		Typology.CASA_MURADA:
			return _rng.randi_range(4, 6)
		Typology.SOBRADINHO:
			return _rng.randi_range(3, 5)
		Typology.PREDIO_BAIXO:
			return _rng.randi_range(6, 10)
		Typology.LOJA_COMERCIAL:
			return _rng.randi_range(2, 4)
		Typology.FARMACIA:
			return _rng.randi_range(2, 3)
		Typology.PADARIA:
			return _rng.randi_range(2, 3)
		Typology.MERCADO:
			return _rng.randi_range(3, 5)
		Typology.OFICINA:
			return _rng.randi_range(2, 4)
		_:
			return 3

## Gera os cômodos com posições e dimensões.
## Retorna Array de Dicionários: {name, x, y, width, depth}.
func _generate_rooms(count: int, lot_width: float, lot_depth: float) -> Array:
	var rooms: Array = []
	var room_names: Array = [
		"sala", "cozinha", "banheiro", "quarto_1", "quarto_2",
		"quarto_3", "garagem", "escritorio", "dispensa", "lavanderia",
	]
	# Divide o terreno em uma grade simples de cômodos
	var cols: int = 2
	var rows: int = maxi(ceil(count / cols), 1)
	var cell_w: float = lot_width / cols
	var cell_d: float = lot_depth / rows
	for i in count:
		var col: int = i % cols
		var row: int = floor(i / cols)
		var name: String = room_names[i] if i < room_names.size() else "cmo_%d" % i
		var room := {
			"name": name,
			"x": col * cell_w + cell_w * 0.1,
			"y": row * cell_d + cell_d * 0.1,
			"width": cell_w * 0.8,
			"depth": cell_d * 0.8,
		}
		rooms.append(room)
	return rooms

## Gera portas: entrada principal + portas entre cômodos adjacentes.
## Retorna Array de Dicionários: {x, y, type, connected_rooms}.
func _generate_doors(rooms: Array, typology: Typology) -> Array:
	var doors: Array = []
	# Porta de entrada principal (na fachada, centro)
	var entry_door := {
		"x": 0.0,
		"y": 0.0,
		"type": "entrance",
		"connected_rooms": [],
	}
	doors.append(entry_door)
	# Portas entre cômodos adjacentes (simples: cada cômodo conecta ao próximo)
	for i in rooms.size() - 1:
		var mid_x: float = (float(rooms[i].get("x", 0.0)) + float(rooms[i].get("width", 0.0)) + float(rooms[i + 1].get("x", 0.0))) / 2.0
		var mid_y: float = (float(rooms[i].get("y", 0.0)) + float(rooms[i].get("depth", 0.0)) + float(rooms[i + 1].get("y", 0.0))) / 2.0
		var door := {
			"x": mid_x,
			"y": mid_y,
			"type": "interior",
			"connected_rooms": [i, i + 1],
		}
		doors.append(door)
	return doors

## Gera janelas: 1-2 por cômodo nas paredes externas.
## Retorna Array de Dicionários: {x, y, room_index, wall}.
func _generate_windows(rooms: Array, lot_width: float, lot_depth: float) -> Array:
	var windows: Array = []
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var count: int = _rng.randi_range(1, 2)
		for j in count:
			# Janela na parede lateral (parede esquerda do cômodo)
			var wall := _rng.randi_range(0, 1)  # 0 = esquerda, 1 = direita
			var win_x: float = room.get("x") + room.get("width") * _rng.randf_range(0.2, 0.8)
			var win_y: float = room.get("y") + room.get("depth") * _rng.randf_range(0.2, 0.8)
			if wall == 0:
				win_x = room.get("x")
			else:
				win_x = room.get("x") + room.get("width")
			windows.append({
				"x": win_x,
				"y": win_y,
				"room_index": i,
				"wall": wall,
			})
	return windows
