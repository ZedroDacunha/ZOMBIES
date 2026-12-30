## HousePlanBuilder — gera um HousePlan determinístico por seed.
##
## Construtor da planta lógica (dados/simulação), antes da geometria.
## Respeita as regras métricas do projeto (escala 1:1, pé-direito,
## espessura de paredes, vãos de porta, corredores, muro frontal).
##
## Mesmo seed + tipologia + dimensões = mesmo plano. Os UUIDs são
## derivados deterministicamente para persistência estável.
##
## Este módulo é lógica pura, testável com GUT — sem Node3D/Mesh.
class_name HousePlanBuilder
extends Resource

## Gerador de números aleatórios seedado.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Gerador de UUIDs (para elementos persistentes).
var _uuids: UuidManager = UuidManager.new()

## Define a semente para geração determinística.
func set_seed(seed: int) -> void:
	_rng.seed = seed
	_uuids.set_seed(seed)

## Gera um plano de casa térrea (CASA_TERREA) a partir do seed.
## lot_width/lot_depth em metros. Retorna um HousePlan completo.
func build_casa_terrea(seed: int, building_uuid: String, lot_width: float = 12.0, lot_depth: float = 14.0) -> HousePlan:
	set_seed(seed)
	var plan := HousePlan.new()
	plan.typology = HousePlan.Typology.CASA_TERREA
	plan.seed = seed
	plan.building_uuid = building_uuid
	plan.lot_width = lot_width
	plan.lot_depth = lot_depth
	plan.floor_height = _rng.randf_range(2.80, 3.00)

	_build_boundary_walls(plan, lot_width, lot_depth)
	_build_casa_terrea_layout(plan, lot_width, lot_depth)
	return plan

## Gera um plano de sobrado de 2 andares (SOBRADINHO_2_ANDARES).
## Versão simplificada — planta térrea + marcação de andar superior.
func build_sobrado(seed: int, building_uuid: String, lot_width: float = 10.0, lot_depth: float = 12.0) -> HousePlan:
	set_seed(seed)
	var plan := HousePlan.new()
	plan.typology = HousePlan.Typology.SOBRADINHO_2_ANDARES
	plan.seed = seed
	plan.building_uuid = building_uuid
	plan.lot_width = lot_width
	plan.lot_depth = lot_depth
	plan.floor_height = _rng.randf_range(2.80, 3.00)

	_build_boundary_walls(plan, lot_width, lot_depth)
	_build_sobrado_layout(plan, lot_width, lot_depth)
	return plan

## Gera os muros externos (divisas do lote) com altura de muro frontal.
## Muro frontal alto (com portão), muros laterais e posterior.
func _build_boundary_walls(plan: HousePlan, lot_width: float, lot_depth: float) -> void:
	var t: float = plan.outer_wall_thickness
	var front_h: float = plan.front_wall_height
	var side_h: float = plan.floor_height  # muros laterais na altura da parede
	var back_h: float = plan.floor_height

	# Muro frontal (alto, com portão) — ao longo do eixo X na borda Z=0
	plan.boundary_walls.append({
		"uuid": _uuids.generate(),
		"x": 0.0,
		"z": 0.0,
		"width": lot_width,
		"depth": t,
		"height": front_h,
		"thickness": t,
		"type": "front_wall",
	})
	# Muro lateral esquerdo — eixo Z na borda X=0
	plan.boundary_walls.append({
		"uuid": _uuids.generate(),
		"x": 0.0,
		"z": 0.0,
		"width": t,
		"depth": lot_depth,
		"height": side_h,
		"thickness": t,
		"type": "side_wall",
	})
	# Muro lateral direito — eixo Z na borda X=lot_width
	plan.boundary_walls.append({
		"uuid": _uuids.generate(),
		"x": lot_width,
		"z": 0.0,
		"width": t,
		"depth": lot_depth,
		"height": side_h,
		"thickness": t,
		"type": "side_wall",
	})
	# Muro posterior — eixo X na borda Z=lot_depth
	plan.boundary_walls.append({
		"uuid": _uuids.generate(),
		"x": 0.0,
		"z": lot_depth,
		"width": lot_width,
		"depth": t,
		"height": back_h,
		"thickness": t,
		"type": "back_wall",
	})

## Gera o layout interno de uma casa térrea.
## Composição: varanda frontal, sala, cozinha, 1-2 quartos, banheiro,
## área de serviço nos fundos com quintal.
func _build_casa_terrea_layout(plan: HousePlan, lot_width: float, lot_depth: float) -> void:
	var inner_t: float = plan.inner_wall_thickness
	var fh: float = plan.floor_height

	# Reserva uma faixa frontal para a varanda/garagem (3.0 m)
	var front_strip: float = 3.0
	var build_depth: float = lot_depth - front_strip  # área construída

	# Divisão interna: 3 colunas (sala / cozinha / quartos) e 2 fileiras
	# Sala frontal, cozinha+banheiro no meio, quartos nos fundos
	var room_names: Array = ["varanda", "sala", "cozinha", "banheiro", "quarto_1", "area_servico"]
	var positions: Array = [
		# varanda (frontal, aberta)
		{"x": 0.5, "z": 0.5, "w": lot_width - 1.0, "d": front_strip - 0.5},
		# sala
		{"x": 0.5, "z": front_strip + 0.5, "w": lot_width * 0.45, "d": build_depth * 0.4},
		# cozinha
		{"x": lot_width * 0.5, "z": front_strip + 0.5, "w": lot_width * 0.45, "d": build_depth * 0.4},
		# banheiro
		{"x": lot_width * 0.5, "z": front_strip + build_depth * 0.45, "w": lot_width * 0.25, "d": build_depth * 0.25},
		# quarto_1
		{"x": 0.5, "z": front_strip + build_depth * 0.5, "w": lot_width * 0.45, "d": build_depth * 0.4},
		# area_servico
		{"x": lot_width * 0.25, "z": front_strip + build_depth * 0.75, "w": lot_width * 0.25, "d": build_depth * 0.2},
	]
	for i in room_names.size():
		var pos: Dictionary = positions[i]
		plan.rooms.append({
			"uuid": _uuids.generate(),
			"name": room_names[i],
			"x": pos["x"],
			"z": pos["z"],
			"width": pos["w"],
			"depth": pos["d"],
			"floor_level": 0.0,
		})

	# Portas internas (vãos 0.90 x 2.10)
	_add_door(plan, "entrada_principal", 0.0, front_strip * 0.5, 0.90, 2.10, "entrance", null, null, 1)
	_add_door(plan, "sala_cozinha", lot_width * 0.5, front_strip + build_depth * 0.2, 0.90, 2.10, "interior", 1, 2, 0)
	_add_door(plan, "cozinha_banheiro", lot_width * 0.5, front_strip + build_depth * 0.45, 0.80, 2.10, "interior", 2, 3, 1)
	_add_door(plan, "sala_quarto1", 0.5, front_strip + build_depth * 0.5, 0.90, 2.10, "interior", 1, 4, 1)

	# Janelas (alumínio/ferro com grade) — 1-2 por cômodo
	_add_window(plan, "varanda_frontal", lot_width * 0.5, 0.0, 1.2, 1.4, "front", 0)
	_add_window(plan, "sala_frontal", lot_width * 0.25, front_strip, 1.2, 1.4, "front", 1)
	_add_window(plan, "cozinha_lateral", lot_width, front_strip + build_depth * 0.2, 1.0, 1.4, "right", 2)
	_add_window(plan, "quarto1_posterior", 0.5, front_strip + build_depth * 0.5, 1.2, 1.4, "back", 4)

	# Elementos interativos: portão frontal (deslizante/basculante)
	plan.interactive_elements.append({
		"uuid": _uuids.generate(),
		"type": "portao",
		"x": lot_width * 0.5,
		"z": 0.0,
		"params": {"width": 3.0, "height": 2.0, "slides": true},
	})
	# Interruptor de luz (sala)
	plan.interactive_elements.append({
		"uuid": _uuids.generate(),
		"type": "switch",
		"x": lot_width * 0.1,
		"z": front_strip + build_depth * 0.1,
		"params": {"room": "sala"},
	})

	# Âncoras lógicas
	plan.anchors.append({
		"uuid": _uuids.generate(),
		"type": "loot_container",
		"x": lot_width * 0.8,
		"z": front_strip + build_depth * 0.2,
		"params": {"room": "cozinha"},
	})
	plan.anchors.append({
		"uuid": _uuids.generate(),
		"type": "zombie_entry",
		"x": lot_width * 0.5,
		"z": front_strip,
		"params": {"room": "sala"},
	})
	plan.anchors.append({
		"uuid": _uuids.generate(),
		"type": "area_interior",
		"x": lot_width * 0.5,
		"z": front_strip + build_depth * 0.5,
		"params": {"bounds": {"x": 0.5, "z": front_strip, "w": lot_width - 1.0, "d": build_depth}},
	})

## Gera o layout de um sobrado de 2 andares (plantas térrea + superior).
## Versão simplificada — misma de cômodos do térrea + marcação do andar.
func _build_sobrado_layout(plan: HousePlan, lot_width: float, lot_depth: float) -> void:
	var inner_t: float = plan.inner_wall_thickness
	var fh: float = plan.floor_height

	# Garagem coberta no térrea (frente), sala/cozinha/lavabo embaixo
	var garage_depth: float = 4.0
	var room_names: Array = ["garagem", "sala", "cozinha", "lavabo", "quarto_1", "quarto_2", "sacada"]
	var positions: Array = [
		{"x": 0.3, "z": 0.3, "w": lot_width - 0.6, "d": garage_depth},
		{"x": 0.3, "z": garage_depth + 0.3, "w": lot_width * 0.45, "d": lot_depth * 0.35},
		{"x": lot_width * 0.5, "z": garage_depth + 0.3, "w": lot_width * 0.45, "d": lot_depth * 0.35},
		{"x": lot_width * 0.5, "z": garage_depth + lot_depth * 0.4, "w": lot_width * 0.2, "d": 1.5},
		{"x": 0.3, "z": garage_depth + lot_depth * 0.5, "w": lot_width * 0.45, "d": lot_depth * 0.35},
		{"x": lot_width * 0.5, "z": garage_depth + lot_depth * 0.5, "w": lot_width * 0.45, "d": lot_depth * 0.35},
	{"x": lot_width * 0.5, "z": lot_depth - 1.5, "w": lot_width * 0.5, "d": 1.0},
	]
	for i in room_names.size():
		var pos: Dictionary = positions[i]
		var floor_level: float = 0.0
		if i >= 4:
			floor_level = plan.floor_height  # andar superior
		plan.rooms.append({
			"uuid": _uuids.generate(),
			"name": room_names[i],
			"x": pos["x"],
			"z": pos["z"],
			"width": pos["w"],
			"depth": pos["d"],
			"floor_level": floor_level,
		})

	# Portas
	_add_door(plan, "garagem_sala", lot_width * 0.5, garage_depth, 0.90, 2.10, "interior", 0, 1, 1)
	_add_door(plan, "sala_cozinha", lot_width * 0.5, garage_depth + lot_depth * 0.15, 0.90, 2.10, "interior", 1, 2, 0)
	_add_door(plan, "escada_superior", lot_width * 0.25, garage_depth + lot_depth * 0.5, 0.90, 2.10, "interior", 1, 4, 1)

	# Janelas
	_add_window(plan, "sala_frontal", lot_width * 0.25, garage_depth, 1.2, 1.4, "front", 1)
	_add_window(plan, "quarto1_lateral", 0.0, garage_depth + lot_depth * 0.5, 1.0, 1.4, "left", 4)
	_add_window(plan, "sacada", lot_width * 0.5, lot_depth, 2.0, 1.4, "back", 6)

	# Guarda-corpo de ferro na sacada (elemento interativo/visual)
	plan.interactive_elements.append({
		"uuid": _uuids.generate(),
		"type": "guarda_corpo",
		"x": lot_width * 0.5,
		"z": lot_depth - 1.0,
		"params": {"width": lot_width * 0.5, "height": 1.0},
	})

	# Âncoras
	plan.anchors.append({
		"uuid": _uuids.generate(),
		"type": "zombie_entry",
		"x": lot_width * 0.5,
		"z": garage_depth,
		"params": {"room": "sala"},
	})

## Adiciona uma porta ao plano.
## axis: 0 = abertura no eixo X (porta em parede paralela ao eixo Z),
##       1 = abertura no eixo Z (porta em parede paralela ao eixo X).
func _add_door(plan: HousePlan, name: String, x: float, z: float, width: float, height: float, door_type: String, room_a: Variant, room_b: Variant, axis: int) -> void:
	plan.doors.append({
		"uuid": _uuids.generate(),
		"name": name,
		"x": x,
		"z": z,
		"width": width,
		"height": height,
		"type": door_type,
		"room_a": room_a,
		"room_b": room_b,
		"axis": axis,
	})

## Adiciona uma janela ao plano.
## wall_side: "front", "back", "left", "right" — indica a parede onde está.
func _add_window(plan: HousePlan, name: String, x: float, z: float, width: float, height: float, wall_side: String, room_index: int) -> void:
	plan.windows.append({
		"uuid": _uuids.generate(),
		"name": name,
		"x": x,
		"z": z,
		"width": width,
		"height": height,
		"wall_side": wall_side,
		"room_index": room_index,
		"glass_breakable": true,
	})
