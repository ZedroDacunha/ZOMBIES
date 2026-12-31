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
const WALL_THICKNESS: float = 0.15
const EXTERIOR_THICKNESS: float = 0.20
const CORRIDOR_WIDTH: float = 1.10
const TILE_OFFSET: float = 0.0035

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
	if lot_width < 5.0 or lot_depth < 5.0:
		return layout
	if typology == Typology.CASA_MURADA:
		if lot_width < 7.0 or lot_depth < 11.0:
			return layout
		_describe_residential(layout, HousePlanBuilder.new().build_casa_terrea(seed, "", lot_width, lot_depth))
		return layout

	# Define o número de cômodos baseado na tipologia
	var num_rooms := _room_count_for_typology(typology)
	layout.rooms = _generate_rooms(num_rooms, lot_width, lot_depth)

	# Gera portas (entrada principal + portas entre cômodos)
	layout.doors = _generate_doors(layout.rooms, typology)

	# Gera janelas (cada cômodo tem 1-2 janelas)
	layout.windows = _generate_windows(layout.rooms, lot_width, lot_depth)
	_describe_finishes(layout)

	return layout

## A casa térrea usa a mesma planta da montagem física.
func _describe_residential(layout: InteriorLayout, plan: HousePlan) -> void:
	for room: Dictionary in plan.rooms:
		var rect := {
			"uuid": room["uuid"], "name": room["name"], "x": room["x"],
			"y": room["z"], "width": room["width"], "depth": room["depth"],
		}
		layout.rooms.append(rect)
		var bounds := AABB(Vector3(float(room["x"]), 0.0, float(room["z"])),
			Vector3(float(room["width"]), plan.floor_height, float(room["depth"])))
		layout.room_bounds.append(bounds)
		if str(room["name"]) == "hall":
			layout.circulation_bounds = bounds
	for door: Dictionary in plan.doors:
		var converted: Dictionary = door.duplicate()
		converted["y"] = door["z"]
		var connected: Array = []
		for key: String in ["room_a", "room_b"]:
			if door.get(key) != null:
				connected.append(door[key])
		converted["connected_rooms"] = connected
		layout.doors.append(converted)
	for window: Dictionary in plan.windows:
		var converted: Dictionary = window.duplicate()
		converted["y"] = window["z"]
		converted["wall"] = window["wall_side"]
		layout.windows.append(converted)
	for index: int in layout.rooms.size():
		var room: Dictionary = layout.rooms[index]
		var bounds: AABB = layout.room_bounds[index]
		var room_name: String = str(room["name"])
		if room_name == "hall":
			continue
		layout.ceiling_lights.append({"room_index": index,
			"position": Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)})
		layout.furniture_anchors.append({"room_index": index, "room": room_name,
			"position": Vector3(bounds.position.x + 0.35, 0.0, bounds.position.z + 0.35)})
		if room_name in ["cozinha", "banheiro"]:
			layout.finishes.append({"room_index": index, "axis": 1, "plane": bounds.end.x,
				"u_min": bounds.position.z, "u_max": bounds.end.z, "y_min": 0.0,
				"y_max": 1.5 if room_name == "cozinha" else 1.8, "offset": TILE_OFFSET})
		for y: float in ([0.30, 1.15] if room_name == "cozinha" else [0.30]):
			for plane: float in [bounds.position.x, bounds.end.x]:
				var placed: bool = false
				for fraction: float in [0.25, 0.75, 0.5]:
					var u: float = lerpf(bounds.position.z, bounds.end.z, fraction)
					if not opening_overlaps(1, plane, u, y, 0.04, 0.06, layout.doors, layout.windows):
						layout.electrical_points.append({"room_index": index, "kind": "outlet",
							"axis": 1, "plane": plane, "u": u, "y": y})
						placed = true
						break
				if placed:
					break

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
	var cell_w: float = (lot_width - 2.0 * EXTERIOR_THICKNESS - CORRIDOR_WIDTH - 2.0 * WALL_THICKNESS) * 0.5
	var cell_d: float = (lot_depth - 2.0 * EXTERIOR_THICKNESS - float(rows - 1) * WALL_THICKNESS) / float(rows)
	for i in count:
		var col: int = i % cols
		var row: int = floor(i / cols)
		var name: String = room_names[i] if i < room_names.size() else "cmo_%d" % i
		var room := {
			"name": name,
			"x": EXTERIOR_THICKNESS if col == 0 else lot_width - EXTERIOR_THICKNESS - cell_w,
			"y": EXTERIOR_THICKNESS + float(row) * (cell_d + WALL_THICKNESS),
			"width": cell_w,
			"depth": cell_d,
		}
		rooms.append(room)
	return rooms

## Gera portas: entrada principal + portas entre cômodos adjacentes.
## Retorna Array de Dicionários: {x, y, type, connected_rooms}.
func _generate_doors(rooms: Array, typology: Typology) -> Array:
	var doors: Array = []
	# Porta de entrada principal (na fachada, centro)
	var entry_door := {
		"x": lot_width_for_rooms(rooms) * 0.5,
		"y": EXTERIOR_THICKNESS * 0.5,
		"axis": 0,
		"width": 0.90,
		"height": 2.10,
		"type": "entrance",
		"connected_rooms": [],
	}
	doors.append(entry_door)
	# Portas entre cômodos adjacentes (simples: cada cômodo conecta ao próximo)
	# -1 representa a circulação central.
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var left: bool = i % 2 == 0
		var mid_x: float = float(room["x"]) + (float(room["width"]) + WALL_THICKNESS * 0.5 if left else -WALL_THICKNESS * 0.5)
		var mid_y: float = float(room["y"]) + float(room["depth"]) * 0.5
		var door := {
			"x": mid_x,
			"y": mid_y,
			"type": "interior",
			"axis": 1,
			"width": 0.90,
			"height": 2.10,
			"connected_rooms": [i, -1],
		}
		doors.append(door)
	return doors

func lot_width_for_rooms(rooms: Array) -> float:
	if rooms.size() < 2:
		return 0.0
	return float(rooms[0]["x"]) + float(rooms[1]["x"]) + float(rooms[1]["width"])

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
			wall = 0 if float(room.get("x")) <= EXTERIOR_THICKNESS + 0.001 else 1
			win_x = EXTERIOR_THICKNESS * 0.5 if wall == 0 else lot_width - EXTERIOR_THICKNESS * 0.5
			windows.append({
				"x": win_x,
				"y": win_y,
				"room_index": i,
				"wall": wall,
			"axis": 1,
			"width": 1.0,
			"height": 1.2,
			"sill_height": 0.9,
			})
	return windows

func _describe_finishes(layout: InteriorLayout) -> void:
	var corridor_x: float = (layout.lot_width - CORRIDOR_WIDTH) * 0.5
	layout.circulation_bounds = AABB(Vector3(corridor_x, 0.0, EXTERIOR_THICKNESS),
		Vector3(CORRIDOR_WIDTH, 2.9, layout.lot_depth - 2.0 * EXTERIOR_THICKNESS))
	for index: int in layout.rooms.size():
		var room: Dictionary = layout.rooms[index]
		var bounds := AABB(Vector3(float(room["x"]), 0.0, float(room["y"])),
			Vector3(float(room["width"]), 2.9, float(room["depth"])))
		layout.room_bounds.append(bounds)
		var room_name: String = str(room["name"])
		var left: bool = index % 2 == 0
		var outer_x: float = bounds.position.x if left else bounds.end.x
		var wet: bool = room_name in ["cozinha", "banheiro", "lavanderia"]
		if wet:
			var tile_bottom: float = 0.9 if room_name == "cozinha" else 0.0
			var tile_top: float = 1.5 if room_name == "cozinha" else 1.8
			layout.finishes.append({"room_index": index, "axis": 1, "plane": outer_x,
				"u_min": bounds.position.z, "u_max": bounds.end.z, "y_min": tile_bottom,
				"y_max": tile_top, "offset": TILE_OFFSET})
		layout.ceiling_lights.append({"room_index": index,
			"position": Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)})
		# Âncoras pequenas ficam junto à parede externa, fora da circulação.
		var anchor_x: float = bounds.position.x + 0.35 if left else bounds.end.x - 0.35
		layout.furniture_anchors.append({"room_index": index, "room": room_name,
			"position": Vector3(anchor_x, bounds.position.y, bounds.end.z - 0.35)})
		for y: float in ([0.30, 1.15] if room_name == "cozinha" else [0.30]):
			for fraction: float in [0.20, 0.80, 0.50]:
				var u: float = lerpf(bounds.position.z, bounds.end.z, fraction)
				if not opening_overlaps(1, outer_x, u, y, 0.04, 0.06, layout.doors, layout.windows):
					layout.electrical_points.append({"room_index": index, "kind": "outlet",
						"axis": 1, "plane": outer_x, "u": u, "y": y})
					break
		var door: Dictionary = layout.doors[index + 1]
		var switch_u: float = float(door["y"]) + float(door["width"]) * 0.5 + 0.06 + 0.15 + 0.04
		if switch_u + 0.04 < bounds.end.z and not opening_overlaps(
			1, float(door["x"]), switch_u, 1.1, 0.04, 0.06, layout.doors, layout.windows):
			layout.electrical_points.append({"room_index": index, "kind": "switch", "axis": 1,
				"plane": float(door["x"]), "u": switch_u, "y": 1.1})

## As coordenadas y dos vãos legados representam Z no plano da planta.
static func opening_overlaps(axis: int, plane: float, u: float, y: float,
		half_u: float, half_y: float, doors: Array, windows: Array) -> bool:
	for opening: Dictionary in doors + windows:
		if int(opening.get("axis", 0)) != axis:
			continue
		var p: float = float(opening.get("y", 0.0)) if axis == 0 else float(opening.get("x", 0.0))
		if absf(p - plane) > 0.21:
			continue
		var center: float = float(opening.get("x", 0.0)) if axis == 0 else float(opening.get("y", 0.0))
		var half_width: float = float(opening.get("width", 0.9)) * 0.5
		var bottom: float = float(opening.get("sill_height", 0.0))
		var top: float = bottom + float(opening.get("height", 2.1))
		if absf(u - center) < half_u + half_width and y + half_y > bottom and y - half_y < top:
			return true
	return false

## Usa a geometria existente da casa como referência para os acabamentos.
## Os segmentos sólidos já recortam portas e janelas.
static func build_house_details(house: Node3D, parent: Node3D, ceiling_y: float) -> Array[Dictionary]:
	var walls: Array[Dictionary] = []
	var floors: Array[MeshInstance3D] = []
	var doors: Array[Node3D] = []
	for child: Node in house.get_children():
		if child is MeshInstance3D and str(child.name).begins_with("WallSegment_"):
			var segment := child as MeshInstance3D
			walls.append({"bounds": segment.transform * segment.get_aabb(),
				"axis": int(segment.get_meta("wall_axis")), "type": str(segment.get_meta("wall_type"))})
		elif child is MeshInstance3D and str(child.name).begins_with("Floor_"):
			var floor_name: String = str(child.name).trim_prefix("Floor_")
			if floor_name not in ["HouseFoundation", "InteriorCeramicUnderlay", "VerandaFoundation", "varanda"]:
				floors.append(child as MeshInstance3D)
		elif child is ProceduralDoor:
			doors.append(child as Node3D)
	var rooms: Array[Dictionary] = []
	if walls.is_empty():
		return rooms
	var tile := _tile_material()
	var plate := StandardMaterial3D.new()
	plate.albedo_color = Color(0.82, 0.81, 0.76)
	plate.roughness = 0.55
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.38, 0.38, 0.36)
	metal.metallic = 0.65
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.88, 0.86, 0.76)
	lamp.roughness = 0.45
	for floor_node: MeshInstance3D in floors:
		var floor_bounds: AABB = floor_node.transform * floor_node.get_aabb()
		var room_name: String = str(floor_node.name).trim_prefix("Floor_")
		var bounds: AABB = _fit_room_bounds(floor_bounds, walls, ceiling_y)
		if bounds.size.x < 0.5 or bounds.size.z < 0.5 or bounds.size.y < 2.0:
			continue
		rooms.append({"name": room_name, "bounds": bounds})
		if room_name.contains("cozinha") or room_name.contains("banheiro") or room_name.contains("lavanderia"):
			_build_tiles(parent, bounds, walls, room_name, tile)
		_build_electrical(parent, bounds, walls, doors, room_name, plate, metal)
		_build_ceiling_light(parent, bounds, room_name, lamp, plate)
		var marker := Marker3D.new()
		marker.name = "FurnitureAnchor_%s" % room_name
		marker.position = Vector3(bounds.position.x + 0.35, bounds.position.y, bounds.position.z + 0.35)
		marker.set_meta("room", room_name)
		parent.add_child(marker)
	return rooms

static func _fit_room_bounds(floor_bounds: AABB, walls: Array[Dictionary], ceiling_y: float) -> AABB:
	var low: Vector3 = floor_bounds.position
	var high: Vector3 = floor_bounds.end
	var center: Vector3 = floor_bounds.get_center()
	var distances: Array[float] = [0.33, 0.33, 0.33, 0.33]
	for wall: Dictionary in walls:
		var b: AABB = wall["bounds"]
		if b.end.y < floor_bounds.end.y + 0.01 or b.position.y > floor_bounds.end.y + 0.1:
			continue
		var axis: int = int(wall["axis"])
		if axis == 1 and b.end.z > low.z + 0.05 and b.position.z < high.z - 0.05:
			var left: bool = b.get_center().x < center.x
			var face: float = b.end.x if left else b.position.x
			var distance: float = absf(face - (low.x if left else high.x))
			var side: int = 0 if left else 1
			if distance < distances[side]:
				distances[side] = distance
				if left:
					low.x = face
				else:
					high.x = face
		elif axis == 0 and b.end.x > low.x + 0.05 and b.position.x < high.x - 0.05:
			var front: bool = b.get_center().z < center.z
			var face: float = b.end.z if front else b.position.z
			var distance: float = absf(face - (low.z if front else high.z))
			var side: int = 2 if front else 3
			if distance < distances[side]:
				distances[side] = distance
				if front:
					low.z = face
				else:
					high.z = face
	low.y = floor_bounds.end.y
	high.y = ceiling_y
	return AABB(low, high - low)

static func _tile_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	float u = abs(world_normal.x) > abs(world_normal.z) ? world_pos.z : world_pos.x;
	vec2 cell = fract(vec2(u, world_pos.y) / 0.20);
	vec2 edge = min(cell, 1.0 - cell);
	float grout = 1.0 - smoothstep(0.007, 0.020, min(edge.x, edge.y));
	ALBEDO = mix(vec3(0.72, 0.77, 0.74), vec3(0.40, 0.43, 0.40), grout);
	ROUGHNESS = mix(0.31, 0.85, grout);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

static func _build_tiles(parent: Node3D, room: AABB, walls: Array[Dictionary],
		room_name: String, material: Material) -> void:
	# Cozinha recebe a parede hidráulica. Banheiro recebe as quatro faces.
	if room_name.contains("banheiro"):
		_tile_on_edge(parent, room, walls, room_name, material, 0, room.position.z, 1.80)
		_tile_on_edge(parent, room, walls, room_name, material, 0, room.end.z, 1.80)
		_tile_on_edge(parent, room, walls, room_name, material, 1, room.position.x, 1.80)
		_tile_on_edge(parent, room, walls, room_name, material, 1, room.end.x, 1.80)
	else:
		_tile_on_edge(parent, room, walls, room_name, material, 1, room.end.x, 1.50)

static func _tile_on_edge(parent: Node3D, room: AABB, walls: Array[Dictionary],
		room_name: String, material: Material, axis: int, plane: float, height: float) -> void:
	var center_plane: float = room.get_center().z if axis == 0 else room.get_center().x
	var direction: float = 1.0 if center_plane > plane else -1.0
	for wall: Dictionary in walls:
		if int(wall["axis"]) != axis:
			continue
		var b: AABB = wall["bounds"]
		if absf(_facing_plane(b, axis, room.get_center()) - plane) > 0.002:
			continue
		var u_min: float = maxf(b.position.x, room.position.x) if axis == 0 else maxf(b.position.z, room.position.z)
		var u_max: float = minf(b.end.x, room.end.x) if axis == 0 else minf(b.end.z, room.end.z)
		var y_min: float = maxf(room.position.y, b.position.y)
		var y_max: float = minf(room.position.y + height, b.end.y)
		if u_max - u_min < 0.01 or y_max - y_min < 0.01:
			continue
		var size := Vector3(u_max - u_min, y_max - y_min, 0.004) if axis == 0 else Vector3(0.004, y_max - y_min, u_max - u_min)
		var n: float = plane + direction * (TILE_OFFSET + 0.002)
		var center := Vector3((u_min + u_max) * 0.5, (y_min + y_max) * 0.5, n) if axis == 0 else Vector3(n, (y_min + y_max) * 0.5, (u_min + u_max) * 0.5)
		_detail_box(parent, "Ceramic_%s" % room_name, size, center, material)
static func _facing_plane(bounds: AABB, axis: int, center: Vector3) -> float:
	if axis == 0:
		return bounds.end.z if center.z > bounds.get_center().z else bounds.position.z
	return bounds.end.x if center.x > bounds.get_center().x else bounds.position.x

static func _wall_overlap_length(wall: AABB, room: AABB, axis: int) -> float:
	if axis == 0:
		return maxf(0.0, minf(wall.end.x, room.end.x) - maxf(wall.position.x, room.position.x))
	return maxf(0.0, minf(wall.end.z, room.end.z) - maxf(wall.position.z, room.position.z))

static func _detail_box(parent: Node3D, label: String, size: Vector3, center: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.position = center
	node.material_override = material
	parent.add_child(node)
	return node

static func _build_electrical(parent: Node3D, room: AABB, walls: Array[Dictionary],
	doors: Array[Node3D], room_name: String, plate: Material, metal: Material) -> void:
	# Procura uma região sólida da face, com espaço para todo o espelho.
	for y_offset: float in ([0.30, 1.15] if room_name.contains("cozinha") else [0.30]):
		var placed: bool = false
		for wall: Dictionary in walls:
			if placed or str(wall["type"]) == "partition":
				continue
			var b: AABB = wall["bounds"]
			var axis: int = int(wall["axis"])
			var plane: float = _facing_plane(b, axis, room.get_center())
			if not _on_room_edge(room, axis, plane):
				continue
			for fraction: float in [0.25, 0.75, 0.5, 0.12, 0.88]:
				var u: float = lerpf(room.position.x, room.end.x, fraction) if axis == 0 else lerpf(room.position.z, room.end.z, fraction)
				var y: float = room.position.y + y_offset
				if _solid_at(walls, room, axis, plane, u, y, 0.04, 0.06):
					_place_plate(parent, axis, plane, u, y, room.get_center(), false, plate, metal)
					placed = true
					break
	for door: Node3D in doors:
		var axis: int = int(door.get_meta("wall_axis", -1))
		if axis not in [0, 1]:
			continue
		var left: float = float(door.get_meta("opening_u_min"))
		var right: float = float(door.get_meta("opening_u_max"))
		var hinge: float = float(door.get_meta("hinge_u"))
		var u: float = right + 0.06 + 0.15 + 0.04 if hinge < (left + right) * 0.5 else left - 0.06 - 0.15 - 0.04
		var y: float = room.position.y + 1.10
		for wall: Dictionary in walls:
			if int(wall["axis"]) != axis:
				continue
			var b: AABB = wall["bounds"]
			var plane: float = _facing_plane(b, axis, room.get_center())
			var door_plane: float = door.position.z if axis == 0 else door.position.x
			if absf(plane - door_plane) > 0.15 or not _on_room_edge(room, axis, plane):
				continue
			if _solid_at(walls, room, axis, plane, u, y, 0.04, 0.06):
				_place_plate(parent, axis, plane, u, y, room.get_center(), true, plate, metal)
				break

static func _on_room_edge(room: AABB, axis: int, plane: float) -> bool:
	var low: float = room.position.z if axis == 0 else room.position.x
	var high: float = room.end.z if axis == 0 else room.end.x
	return minf(absf(plane - low), absf(plane - high)) < 0.015

static func _solid_at(walls: Array[Dictionary], room: AABB, axis: int, plane: float,
	u: float, y: float, half_u: float, half_y: float) -> bool:
	var low: float = room.position.x if axis == 0 else room.position.z
	var high: float = room.end.x if axis == 0 else room.end.z
	if u - half_u < low or u + half_u > high:
		return false
	for wall: Dictionary in walls:
		if int(wall["axis"]) != axis:
			continue
		var b: AABB = wall["bounds"]
		if absf(_facing_plane(b, axis, room.get_center()) - plane) > 0.002:
			continue
		var a: float = b.position.x if axis == 0 else b.position.z
		var c: float = b.end.x if axis == 0 else b.end.z
		if u - half_u >= a and u + half_u <= c and y - half_y >= b.position.y and y + half_y <= b.end.y:
			return true
	return false

static func _place_plate(parent: Node3D, axis: int, plane: float, u: float, y: float,
	center: Vector3, is_switch: bool, plate: Material, metal: Material) -> void:
	var center_plane: float = center.z if axis == 0 else center.x
	var sign_value: float = 1.0 if center_plane > plane else -1.0
	var pos := Vector3(u, y, plane + sign_value * 0.006) if axis == 0 else Vector3(plane + sign_value * 0.006, y, u)
	var size := Vector3(0.08, 0.12, 0.012) if axis == 0 else Vector3(0.012, 0.12, 0.08)
	var node := _detail_box(parent, "SwitchPlate" if is_switch else "OutletPlate", size, pos, plate)
	node.set_meta("wall_axis", axis)
	node.set_meta("wall_plane", plane)
	node.set_meta("u", u)
	node.set_meta("y", y)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var face := pos + (Vector3(0, 0, sign_value * 0.008) if axis == 0 else Vector3(sign_value * 0.008, 0, 0))
	var key_size := Vector3(0.035, 0.048, 0.005) if axis == 0 else Vector3(0.005, 0.048, 0.035)
	_detail_box(parent, "Rocker" if is_switch else "SocketInsert", key_size, face, plate).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for dy: float in [-0.047, 0.047]:
		var screw := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.003
		disc.bottom_radius = 0.003
		disc.height = 0.002
		disc.radial_segments = 8
		screw.mesh = disc
		screw.position = face + Vector3(0.0, dy, 0.0)
		if axis == 0:
			screw.rotation.x = PI * 0.5
		else:
			screw.rotation.z = PI * 0.5
		screw.material_override = metal
		screw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(screw)

static func _build_ceiling_light(parent: Node3D, room: AABB, room_name: String,
	lamp: StandardMaterial3D, plate: Material) -> void:
	var center := Vector3(room.get_center().x, room.end.y, room.get_center().z)
	for part: int in 2:
		var node := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.095 if part == 0 else 0.075
		cylinder.bottom_radius = 0.095 if part == 0 else 0.065
		cylinder.height = 0.025 if part == 0 else 0.035
		cylinder.radial_segments = 16
		node.name = "CeilingBase_%s" % room_name if part == 0 else "CeilingLens_%s" % room_name
		node.mesh = cylinder
		node.position = center - Vector3.UP * (0.0125 if part == 0 else 0.0425)
		node.material_override = plate if part == 0 else lamp
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part == 1:
			node.set_meta("ceiling_light_lens", true)
		parent.add_child(node)
