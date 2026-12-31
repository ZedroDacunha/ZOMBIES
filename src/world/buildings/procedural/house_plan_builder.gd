## HousePlanBuilder — gera dados arquitetônicos determinísticos em escala 1:1.
class_name HousePlanBuilder
extends Resource

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _uuids: UuidManager = UuidManager.new()

func set_seed(seed: int) -> void:
	_rng.seed = seed
	_uuids.set_seed(seed)

func build_casa_terrea(seed: int, building_uuid: String, lot_width: float = 12.0, lot_depth: float = 14.0) -> HousePlan:
	set_seed(seed)
	var plan := HousePlan.new()
	plan.typology = HousePlan.Typology.CASA_TERREA
	plan.seed = seed
	plan.building_uuid = building_uuid
	plan.lot_width = lot_width
	plan.lot_depth = lot_depth
	plan.floor_height = _rng.randf_range(2.80, 3.00)
	# A topologia exige espaço para o hall e para as duas portas laterais.
	if lot_width < 7.0 or lot_depth < 11.0:
		return plan
	_build_boundary_walls(plan, lot_width, lot_depth)
	_build_casa_terrea_layout(plan, lot_width, lot_depth)
	return plan

func build_sobrado(seed: int, building_uuid: String, lot_width: float = 10.0, lot_depth: float = 12.0) -> HousePlan:
	set_seed(seed)
	var plan := HousePlan.new()
	plan.typology = HousePlan.Typology.SOBRADO_2_ANDARES
	plan.seed = seed
	plan.building_uuid = building_uuid
	plan.lot_width = lot_width
	plan.lot_depth = lot_depth
	plan.floor_height = _rng.randf_range(2.80, 3.00)
	_build_boundary_walls(plan, lot_width, lot_depth)
	_build_sobrado_layout(plan, lot_width, lot_depth)
	return plan

func _build_boundary_walls(plan: HousePlan, lot_width: float, lot_depth: float) -> void:
	var t: float = plan.outer_wall_thickness
	var front_h: float = plan.front_wall_height
	var side_h: float = 2.20
	for wall_data in [
		{"x": 0.0, "z": 0.0, "width": lot_width, "depth": t, "height": front_h, "type": "front_wall"},
		{"x": 0.0, "z": 0.0, "width": t, "depth": lot_depth, "height": side_h, "type": "side_wall"},
		{"x": lot_width - t, "z": 0.0, "width": t, "depth": lot_depth, "height": side_h, "type": "side_wall"},
		{"x": 0.0, "z": lot_depth - t, "width": lot_width, "depth": t, "height": side_h, "type": "back_wall"},
	]:
		var wall: Dictionary = wall_data.duplicate()
		wall["uuid"] = _uuids.generate()
		wall["thickness"] = t
		plan.boundary_walls.append(wall)

func _build_casa_terrea_layout(plan: HousePlan, lot_width: float, lot_depth: float) -> void:
	var h: float = plan.floor_height
	var t: float = plan.outer_wall_thickness
	var p: float = plan.inner_wall_thickness
	var front: float = 3.2
	var back: float = lot_depth - 0.2
	var left: float = 0.2
	var right: float = lot_width - 0.2
	var x0: float = left + t
	var x1: float = right - t
	var z0: float = front + t
	var z1: float = back - t
	var width: float = x1 - x0
	var depth: float = z1 - z0
	# Reserva a sequência antiga para preservar IDs de portas, janelas e portão.
	var legacy: Array[String] = []
	for i: int in 25:
		legacy.append(_uuids.generate())

	_add_wall(plan, left, front, right - left, t, 0, h, "facade")
	plan.interior_walls[-1]["uuid"] = legacy[6]
	_add_wall(plan, left, back - t, right - left, t, 0, h, "rear")
	plan.interior_walls[-1]["uuid"] = legacy[7]
	_add_wall(plan, left, front, t, back - front, 1, h, "left")
	plan.interior_walls[-1]["uuid"] = legacy[8]
	_add_wall(plan, right - t, front, t, back - front, 1, h, "right")
	plan.interior_walls[-1]["uuid"] = legacy[9]

	# O hall mantém 1,20 m livres. As demais medidas acompanham a casca.
	var usable_width: float = width - 1.20 - 2.0 * p
	var xl: float = x0 + usable_width * 3.30 / 6.50
	var hall_left: float = xl + p
	var hall_right: float = hall_left + 1.20
	var xr: float = hall_right + p
	var longitudinal: float = depth - 3.0 * p
	var sala_end: float = z0 + longitudinal * 3.55 / 8.10
	var quarto_end: float = maxf(z0 + longitudinal * 4.70 / 8.10 + p, sala_end + p + 1.10)
	var service_start: float = z0 + longitudinal * 6.40 / 8.10 + 2.0 * p

	# Bounds acabados, sem incluir a espessura das paredes.
	_add_room(plan, "sala", x0, z0, hall_right - x0, sala_end - z0, legacy[1])
	_add_room(plan, "cozinha", x0, sala_end + p, xl - x0, service_start - sala_end - p, legacy[2])
	_add_room(plan, "quarto_1", xr, z0, x1 - xr, quarto_end - z0, legacy[4])
	_add_room(plan, "banheiro", xr, quarto_end + p, x1 - xr, service_start - quarto_end - p, legacy[3])
	_add_room(plan, "lavanderia", x0, service_start + p, width, z1 - service_start - p, legacy[5])
	_add_room(plan, "hall", hall_left, sala_end, 1.20, service_start - sala_end, _uuids.generate())

	# Divisórias terminam na face da parede transversal, sem sobreposição.
	_add_wall(plan, x0, sala_end, xl - x0, p, 0, h, "partition")
	_add_wall(plan, xl, sala_end, p, service_start - sala_end, 1, h, "partition")
	_add_wall(plan, hall_right, z0, p, service_start - z0, 1, h, "partition")
	_add_wall(plan, xr, quarto_end, x1 - xr, p, 0, h, "partition")
	_add_wall(plan, x0, service_start, width, p, 0, h, "partition")

	_add_door(plan, "entrada_principal", clampf(lot_width * 0.35, x0 + 1.6, xl - 0.55), front + t * 0.5, 0.90, 2.10, "entrance", null, 0, 0)
	plan.doors[-1]["uuid"] = legacy[13]
	_add_door(plan, "sala_cozinha", x0 + (xl - x0) * 0.50, sala_end + p * 0.5, 1.60, 2.10, "passage", 0, 1, 0)
	plan.doors[-1]["uuid"] = legacy[14]
	_add_door(plan, "hall_quarto", hall_right + p * 0.5, (sala_end + p + quarto_end) * 0.5, 0.90, 2.10, "interior", 5, 2, 1)
	plan.doors[-1]["uuid"] = legacy[16]
	_add_door(plan, "hall_banheiro", hall_right + p * 0.5, (quarto_end + p + service_start) * 0.5, 0.80, 2.10, "interior", 5, 3, 1)
	plan.doors[-1]["uuid"] = legacy[15]
	_add_door(plan, "cozinha_lavanderia", (x0 + xl) * 0.5, service_start + p * 0.5, 0.90, 2.10, "interior", 1, 4, 0)
	_add_door(plan, "hall_lavanderia", (hall_left + hall_right) * 0.5, service_start + p * 0.5, 0.90, 2.10, "interior", 5, 4, 0)
	_add_door(plan, "saida_fundos", (xr + x1) * 0.5, back - t * 0.5, 0.90, 2.10, "exit", 4, null, 0)

	_add_window(plan, "sala_frontal", x0 + (xl - x0) * 0.27, front + t * 0.5, 1.50, 1.20, "front", 0, 0)
	plan.windows[-1]["uuid"] = legacy[17]
	_add_window(plan, "quarto_frontal", (xr + x1) * 0.5, front + t * 0.5, 1.20, 1.20, "front", 2, 0)
	plan.windows[-1]["uuid"] = legacy[19]
	_add_window(plan, "cozinha_lateral", left + t * 0.5, (sala_end + p + service_start) * 0.5, 1.00, 1.00, "left", 1, 1)
	plan.windows[-1]["uuid"] = legacy[18]
	_add_window(plan, "banheiro_lateral", right - t * 0.5, (quarto_end + p + service_start) * 0.5, 0.60, 0.50, "right", 3, 1)
	_add_window(plan, "lavanderia_fundos", x0 + width * 0.25, back - t * 0.5, 1.20, 0.80, "back", 4, 0)
	plan.windows[-1]["sill_height"] = 1.20

	plan.interactive_elements.append({
		"uuid": legacy[20], "type": "portao", "x": lot_width * 0.5, "z": 0.0,
		"params": {"width": 3.0, "height": 2.0, "slides": true},
	})
	plan.interactive_elements.append({
		"uuid": legacy[21], "type": "switch", "x": x0 + 0.2, "z": z0 + 0.6,
		"params": {"room": "sala"},
	})
	plan.anchors.append({
		"uuid": legacy[22], "type": "loot_container", "x": x0 + 0.4, "z": (sala_end + service_start) * 0.5,
		"params": {"room": "cozinha"},
	})
	plan.anchors.append({
		"uuid": legacy[23], "type": "zombie_entry", "x": x0 + (xl - x0) * 0.78, "z": front,
		"params": {"room": "sala"},
	})
	plan.anchors.append({
		"uuid": legacy[24], "type": "area_interior", "x": (x0 + x1) * 0.5, "z": (z0 + z1) * 0.5,
		"params": {"bounds": {"x": x0, "z": z0, "w": width, "d": depth}},
	})

func _add_room(plan: HousePlan, name: String, x: float, z: float, width: float, depth: float, uuid: String) -> void:
	plan.rooms.append({"uuid": uuid, "name": name, "x": x, "z": z,
		"width": width, "depth": depth, "floor_level": 0.0})
func _build_sobrado_layout(plan: HousePlan, lot_width: float, lot_depth: float) -> void:
	var h: float = plan.floor_height
	plan.rooms = [
		{"uuid": _uuids.generate(), "name": "garagem", "x": 0.3, "z": 0.3, "width": lot_width - 0.6, "depth": 4.0, "floor_level": 0.0},
		{"uuid": _uuids.generate(), "name": "sala", "x": 0.3, "z": 4.5, "width": lot_width * 0.45, "depth": 3.5, "floor_level": 0.0},
		{"uuid": _uuids.generate(), "name": "cozinha", "x": lot_width * 0.5, "z": 4.5, "width": lot_width * 0.45, "depth": 3.5, "floor_level": 0.0},
		{"uuid": _uuids.generate(), "name": "quarto_1", "x": 0.3, "z": 8.2, "width": lot_width * 0.45, "depth": 3.0, "floor_level": h},
		{"uuid": _uuids.generate(), "name": "sacada", "x": lot_width * 0.5, "z": lot_depth - 1.5, "width": lot_width * 0.5, "depth": 1.0, "floor_level": h},
	]
	_add_wall(plan, 0.2, 0.2, lot_width - 0.4, plan.outer_wall_thickness, 0, h * 2.0, "facade")
	_add_wall(plan, 0.2, lot_depth - 0.2 - plan.outer_wall_thickness, lot_width - 0.4, plan.outer_wall_thickness, 0, h * 2.0, "rear")
	_add_wall(plan, 0.2, 0.2, plan.outer_wall_thickness, lot_depth - 0.4, 1, h * 2.0, "left")
	_add_wall(plan, lot_width - 0.2 - plan.outer_wall_thickness, 0.2, plan.outer_wall_thickness, lot_depth - 0.4, 1, h * 2.0, "right")
	_add_door(plan, "garagem_sala", lot_width * 0.5, 4.0, 0.90, 2.10, "interior", 0, 1, 0)
	_add_window(plan, "sala_frontal", lot_width * 0.25, 0.2, 1.2, 1.2, "front", 1, 0)
	plan.interactive_elements.append({
		"uuid": _uuids.generate(), "type": "guarda_corpo", "x": lot_width * 0.75,
		"z": lot_depth - 1.0, "params": {"width": lot_width * 0.5, "height": 1.0},
	})
	plan.anchors.append({
		"uuid": _uuids.generate(), "type": "zombie_entry", "x": lot_width * 0.5,
		"z": 4.0, "params": {"room": "sala"},
	})

func _add_wall(plan: HousePlan, x: float, z: float, width: float, depth: float, axis: int, height: float, wall_type: String) -> void:
	plan.interior_walls.append({
		"uuid": _uuids.generate(), "x": x, "z": z, "width": width, "depth": depth,
		"axis": axis, "height": height, "type": wall_type,
	})

func _add_door(plan: HousePlan, name: String, x: float, z: float, width: float, height: float, door_type: String, room_a: Variant, room_b: Variant, axis: int) -> void:
	plan.doors.append({
		"uuid": _uuids.generate(), "name": name, "x": x, "z": z, "width": width,
		"height": height, "type": door_type, "room_a": room_a, "room_b": room_b, "axis": axis,
	})

func _add_window(plan: HousePlan, name: String, x: float, z: float, width: float, height: float, wall_side: String, room_index: int, axis: int) -> void:
	plan.windows.append({
		"uuid": _uuids.generate(), "name": name, "x": x, "z": z, "width": width,
		"height": height, "wall_side": wall_side, "room_index": room_index,
		"axis": axis, "sill_height": 0.90, "glass_breakable": true,
	})
