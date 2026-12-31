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
	var inner: float = plan.inner_wall_thickness
	var house_front: float = 3.2
	var house_back: float = lot_depth - 0.2
	var house_left: float = 0.2
	var house_right: float = lot_width - 0.2

	var room_specs: Array[Dictionary] = [
		{"name": "varanda", "x": 0.5, "z": 0.5, "width": lot_width - 1.0, "depth": 2.4},
		{"name": "sala", "x": 0.4, "z": 3.4, "width": 5.5, "depth": 4.8},
		{"name": "cozinha", "x": 6.1, "z": 3.4, "width": 5.4, "depth": 4.8},
		{"name": "banheiro", "x": 6.2, "z": 8.5, "width": 2.5, "depth": 2.2},
		{"name": "quarto_1", "x": 0.4, "z": 8.5, "width": 5.5, "depth": 4.8},
		{"name": "area_servico", "x": 8.9, "z": 8.5, "width": 2.5, "depth": 2.2},
	]
	for spec in room_specs:
		var room: Dictionary = spec.duplicate()
		room["uuid"] = _uuids.generate()
		room["floor_level"] = 0.0
		plan.rooms.append(room)

	# Paredes perimetrais da edificação: os vãos são recortados no mesh builder.
	_add_wall(plan, house_left, house_front, house_right - house_left, t, 0, h, "facade")
	_add_wall(plan, house_left, house_back - t, house_right - house_left, t, 0, h, "rear")
	_add_wall(plan, house_left, house_front, t, house_back - house_front, 1, h, "left")
	_add_wall(plan, house_right - t, house_front, t, house_back - house_front, 1, h, "right")

	# Divisórias internas com portas alinhadas às respectivas arestas.
	_add_wall(plan, 6.0 - inner / 2.0, house_front + t, inner, 5.0, 1, h, "partition")
	_add_wall(plan, 6.0, 8.2 - inner / 2.0, house_right - 6.0, inner, 0, h, "partition")
	_add_wall(plan, 8.7 - inner / 2.0, 8.2, inner, 2.4, 1, h, "partition")

	_add_door(plan, "entrada_principal", 4.2, house_front, 0.90, 2.10, "entrance", null, null, 0)
	_add_door(plan, "sala_cozinha", 6.0, 5.6, 0.90, 2.10, "interior", 1, 2, 1)
	_add_door(plan, "cozinha_banheiro", 7.6, 8.2, 0.80, 2.10, "interior", 2, 3, 0)
	_add_door(plan, "quarto_area", 8.7, 9.4, 0.90, 2.10, "interior", 4, 5, 1)

	_add_window(plan, "sala_frontal", 2.7, house_front, 1.2, 1.2, "front", 1, 0)
	_add_window(plan, "cozinha_lateral", house_right - t, 5.5, 1.0, 1.2, "right", 2, 1)
	_add_window(plan, "quarto_posterior", 3.0, house_back - t, 1.2, 1.2, "back", 4, 0)

	plan.interactive_elements.append({
		"uuid": _uuids.generate(), "type": "portao", "x": lot_width * 0.5, "z": 0.0,
		"params": {"width": 3.0, "height": 2.0, "slides": true},
	})
	plan.interactive_elements.append({
		"uuid": _uuids.generate(), "type": "switch", "x": 0.8, "z": 4.0,
		"params": {"room": "sala"},
	})
	plan.anchors.append({
		"uuid": _uuids.generate(), "type": "loot_container", "x": 9.8, "z": 5.0,
		"params": {"room": "cozinha"},
	})
	plan.anchors.append({
		"uuid": _uuids.generate(), "type": "zombie_entry", "x": 6.0, "z": house_front,
		"params": {"room": "sala"},
	})
	plan.anchors.append({
		"uuid": _uuids.generate(), "type": "area_interior", "x": 6.0, "z": 8.5,
		"params": {"bounds": {"x": house_left, "z": house_front, "w": house_right - house_left, "d": house_back - house_front}},
	})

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
