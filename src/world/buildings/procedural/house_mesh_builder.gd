## Converte HousePlan em geometria opaca, colisões e elementos arquitetônicos.
class_name HouseMeshBuilder
extends Resource

var wall_material: StandardMaterial3D
var floor_material: StandardMaterial3D
var roof_material: StandardMaterial3D
var glass_material: StandardMaterial3D
var metal_material: StandardMaterial3D
var trim_material: StandardMaterial3D

func _init() -> void:
	_ensure_materials()

func _ensure_materials() -> void:
	if wall_material == null:
		wall_material = _make_material(Color(0.72, 0.68, 0.60), 0.94)
	if floor_material == null:
		floor_material = _make_material(Color(0.55, 0.43, 0.34), 0.72)
	if roof_material == null:
		roof_material = _make_material(Color(0.38, 0.19, 0.12), 0.86)
	if glass_material == null:
		glass_material = _make_material(Color(0.48, 0.68, 0.76, 0.32), 0.12)
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if metal_material == null:
		metal_material = _make_material(Color(0.16, 0.17, 0.18), 0.48)
		metal_material.metallic = 0.72
	if trim_material == null:
		trim_material = _make_material(Color(0.83, 0.79, 0.70), 0.82)

func _make_material(color: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	return material

func build(plan: HousePlan) -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "House_%s" % plan.building_uuid
	_build_floors(root, plan)
	_build_boundary_walls(root, plan)
	_build_interior_walls(root, plan)
	_build_roof(root, plan)
	_build_architectural_features(root, plan)
	_build_doors(root, plan)
	_build_windows(root, plan)
	_build_interactive_elements(root, plan)
	_build_anchors(root, plan)
	return root

func _build_floors(root: Node3D, plan: HousePlan) -> void:
	for room in plan.rooms:
		var width: float = float(room.get("width", 1.0))
		var depth: float = float(room.get("depth", 1.0))
		var level: float = float(room.get("floor_level", 0.0))
		var floor := MeshInstance3D.new()
		floor.name = "Floor_%s" % str(room.get("name", "room"))
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.12, depth)
		floor.mesh = box
		floor.position = Vector3(float(room.get("x", 0.0)) + width * 0.5, level + 0.06, float(room.get("z", 0.0)) + depth * 0.5)
		floor.material_override = floor_material
		root.add_child(floor)
		var body := StaticBody3D.new()
		body.name = "FloorCollision_%s" % str(room.get("name", "room"))
		var shape := BoxShape3D.new()
		shape.size = box.size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = floor.position
		body.add_child(collision)
		root.add_child(body)

func _build_boundary_walls(root: Node3D, plan: HousePlan) -> void:
	for wall in plan.boundary_walls:
		var x: float = float(wall.get("x", 0.0))
		var z: float = float(wall.get("z", 0.0))
		var width: float = float(wall.get("width", 1.0))
		var depth: float = float(wall.get("depth", 0.2))
		var height: float = float(wall.get("height", 2.4))
		if str(wall.get("type", "")) == "front_wall":
			var gate_width: float = 3.0
			var gate_start: float = x + width * 0.5 - gate_width * 0.5
			var gate_end: float = gate_start + gate_width
			_add_wall_box(root, x, z, gate_start - x, depth, height, 0.0, wall_material, "BoundaryWallLeft")
			_add_wall_box(root, gate_end, z, x + width - gate_end, depth, height, 0.0, wall_material, "BoundaryWallRight")
			_add_wall_box(root, gate_start, z, gate_width, depth, height - 2.0, 2.0, wall_material, "GateLintel")
		else:
			_add_wall_box(root, x, z, width, depth, height, 0.0, wall_material, "BoundaryWall")

func _build_interior_walls(root: Node3D, plan: HousePlan) -> void:
	for wall in plan.interior_walls:
		_build_wall_with_openings(root, wall, plan)

func _build_wall_with_openings(root: Node3D, wall: Dictionary, plan: HousePlan) -> void:
	var axis: int = int(wall.get("axis", 0))
	var horizontal: bool = axis == 0
	var start: float = float(wall.get("x", 0.0)) if horizontal else float(wall.get("z", 0.0))
	var length: float = float(wall.get("width", 1.0)) if horizontal else float(wall.get("depth", 1.0))
	var wall_position: float = float(wall.get("z", 0.0)) if horizontal else float(wall.get("x", 0.0))
	var thickness: float = float(wall.get("depth", 0.2)) if horizontal else float(wall.get("width", 0.2))
	var height: float = float(wall.get("height", plan.floor_height))
	var openings: Array[Dictionary] = []

	for door in plan.doors:
		if int(door.get("axis", -1)) != axis:
			continue
		var coordinate: float = float(door.get("z", 0.0)) if horizontal else float(door.get("x", 0.0))
		if absf(coordinate - wall_position) > thickness + 0.08:
			continue
		var center: float = float(door.get("x", 0.0)) if horizontal else float(door.get("z", 0.0))
		openings.append({"start": center - float(door.get("width", 0.9)) * 0.5, "end": center + float(door.get("width", 0.9)) * 0.5, "bottom": 0.0, "top": float(door.get("height", 2.1)), "kind": "door"})
	for window in plan.windows:
		if int(window.get("axis", -1)) != axis:
			continue
		var coordinate: float = float(window.get("z", 0.0)) if horizontal else float(window.get("x", 0.0))
		if absf(coordinate - wall_position) > thickness + 0.08:
			continue
		var center: float = float(window.get("x", 0.0)) if horizontal else float(window.get("z", 0.0))
		var sill: float = float(window.get("sill_height", 0.9))
		openings.append({"start": center - float(window.get("width", 1.0)) * 0.5, "end": center + float(window.get("width", 1.0)) * 0.5, "bottom": sill, "top": sill + float(window.get("height", 1.2)), "kind": "window"})
	openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["start"]) < float(b["start"]))

	var cursor: float = start
	for opening in openings:
		var opening_start: float = clampf(float(opening["start"]), start, start + length)
		var opening_end: float = clampf(float(opening["end"]), start, start + length)
		if opening_end <= opening_start or opening_start < cursor:
			continue
		if opening_start > cursor:
			_add_wall_segment(root, wall, axis, cursor, opening_start, 0.0, height, wall_material)
		var lower: float = float(opening["bottom"])
		var upper: float = float(opening["top"])
		if lower > 0.0:
			_add_wall_segment(root, wall, axis, opening_start, opening_end, 0.0, lower, wall_material)
		if upper < height:
			_add_wall_segment(root, wall, axis, opening_start, opening_end, upper, height, wall_material)
		cursor = opening_end
	if cursor < start + length:
		_add_wall_segment(root, wall, axis, cursor, start + length, 0.0, height, wall_material)

func _add_wall_segment(root: Node3D, wall: Dictionary, axis: int, start: float, finish: float, bottom: float, top: float, material: StandardMaterial3D) -> void:
	if finish - start <= 0.001 or top - bottom <= 0.001:
		return
	var horizontal: bool = axis == 0
	var x: float = (start + finish) * 0.5 if horizontal else float(wall.get("x", 0.0)) + float(wall.get("width", 0.2)) * 0.5
	var z: float = float(wall.get("z", 0.0)) + float(wall.get("depth", 0.2)) * 0.5 if horizontal else (start + finish) * 0.5
	var thickness: float = float(wall.get("depth", 0.2)) if horizontal else float(wall.get("width", 0.2))
	var size := Vector3(finish - start, top - bottom, thickness) if horizontal else Vector3(thickness, top - bottom, finish - start)
	_add_box_with_collision(root, size, Vector3(x, (top + bottom) * 0.5, z), material, "WallSegment")

func _add_wall_box(root: Node3D, x: float, z: float, width: float, depth: float, height: float, bottom: float, material: StandardMaterial3D, node_name: String) -> void:
	_add_box_with_collision(root, Vector3(width, height, depth), Vector3(x + width * 0.5, bottom + height * 0.5, z + depth * 0.5), material, node_name)

func _add_box_with_collision(root: Node3D, size: Vector3, position: Vector3, material: StandardMaterial3D, node_name: String) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = position
	mesh.material_override = material
	root.add_child(mesh)
	var body := StaticBody3D.new()
	body.name = "%sCollision" % node_name
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = position
	body.add_child(collision)
	root.add_child(body)

func _build_roof(root: Node3D, plan: HousePlan) -> void:
	var min_z: float = 3.0 if plan.typology == HousePlan.Typology.CASA_TERREA else 0.2
	var roof_depth: float = plan.lot_depth - min_z - 0.2
	var roof := MeshInstance3D.new()
	roof.name = "RoofSlab"
	var box := BoxMesh.new()
	box.size = Vector3(plan.lot_width - 0.4, 0.16, roof_depth)
	roof.mesh = box
	roof.position = Vector3(plan.lot_width * 0.5, plan.floor_height + 0.08, min_z + roof_depth * 0.5)
	roof.material_override = roof_material
	root.add_child(roof)
	var body := StaticBody3D.new()
	body.name = "RoofCollision"
	var shape := BoxShape3D.new()
	shape.size = box.size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = roof.position
	body.add_child(collision)
	root.add_child(body)

func _build_doors(root: Node3D, plan: HousePlan) -> void:
	for door in plan.doors:
		var width: float = float(door.get("width", 0.9))
		var height: float = float(door.get("height", 2.1))
		var axis: int = int(door.get("axis", 0))
		var pivot := ProceduralDoor.new()
		pivot.name = "Door_%s" % str(door.get("uuid", "unknown"))
		pivot.persistent_type = "porta"
		pivot.persistent_uuid = str(door.get("uuid", ""))
		pivot.set_locked(false)
		pivot.set_open(false)
		pivot.interaction_offset = (
			Vector3(width * 0.5, height * 0.5, 0.0)
			if axis == 0
			else Vector3(0.0, height * 0.5, width * 0.5)
		)
		if axis == 0:
			pivot.position = Vector3(float(door.get("x", 0.0)) - width * 0.5, 0.0, float(door.get("z", 0.0)))
		else:
			pivot.position = Vector3(float(door.get("x", 0.0)), 0.0, float(door.get("z", 0.0)) - width * 0.5)
		var leaf := MeshInstance3D.new()
		leaf.name = "DoorLeaf"
		var box := BoxMesh.new()
		box.size = Vector3(width, height, 0.045) if axis == 0 else Vector3(0.045, height, width)
		leaf.mesh = box
		leaf.material_override = trim_material
		leaf.position = Vector3(width * 0.5, height * 0.5, 0.0) if axis == 0 else Vector3(0.0, height * 0.5, width * 0.5)
		pivot.add_child(leaf)
		var frame := _make_door_frame(width, height, axis)
		pivot.add_child(frame)
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = leaf.position
		body.add_child(collision)
		pivot.add_child(body)
		root.add_child(pivot)

func _make_door_frame(width: float, height: float, axis: int) -> Node3D:
	var frame := Node3D.new()
	frame.name = "DoorFrame"
	var horizontal := axis == 0
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var post_box := BoxMesh.new()
		post_box.size = Vector3(0.07, height, 0.10) if horizontal else Vector3(0.10, height, 0.07)
		post.mesh = post_box
		post.material_override = metal_material
		post.position = Vector3(width * 0.5 + side * width * 0.5, height * 0.5, 0.0) if horizontal else Vector3(0.0, height * 0.5, width * 0.5 + side * width * 0.5)
		frame.add_child(post)
	var lintel := MeshInstance3D.new()
	var lintel_box := BoxMesh.new()
	lintel_box.size = Vector3(width + 0.07, 0.08, 0.10) if horizontal else Vector3(0.10, 0.08, width + 0.07)
	lintel.mesh = lintel_box
	lintel.material_override = metal_material
	lintel.position.y = height + 0.04
	frame.add_child(lintel)
	return frame

func _build_windows(root: Node3D, plan: HousePlan) -> void:
	for window in plan.windows:
		var width: float = float(window.get("width", 1.0))
		var height: float = float(window.get("height", 1.2))
		var sill: float = float(window.get("sill_height", 0.9))
		var axis: int = int(window.get("axis", 0))
		var node := Node3D.new()
		node.name = "Window_%s" % str(window.get("uuid", "unknown"))
		node.position = Vector3(float(window.get("x", 0.0)), sill + height * 0.5, float(window.get("z", 0.0)))
		if axis == 1:
			node.rotation.y = PI * 0.5
		var pane := MeshInstance3D.new()
		pane.name = "BreakableGlass"
		var pane_box := BoxMesh.new()
		pane_box.size = Vector3(width, height, 0.018)
		pane.mesh = pane_box
		pane.material_override = glass_material
		node.add_child(pane)
		for side in [-1.0, 1.0]:
			var bar := MeshInstance3D.new()
			var bar_box := BoxMesh.new()
			bar_box.size = Vector3(0.055, height + 0.10, 0.06)
			bar.mesh = bar_box
			bar.material_override = metal_material
			bar.position.x = side * (width * 0.5 + 0.025)
			node.add_child(bar)
		var sill_mesh := MeshInstance3D.new()
		var sill_box := BoxMesh.new()
		sill_box.size = Vector3(width + 0.1, 0.06, 0.08)
		sill_mesh.mesh = sill_box
		sill_mesh.material_override = trim_material
		sill_mesh.position.y = -height * 0.5
		node.add_child(sill_mesh)
		root.add_child(node)

func _build_interactive_elements(root: Node3D, plan: HousePlan) -> void:
	for element in plan.interactive_elements:
		var element_type: String = str(element.get("type", ""))
		var element_id: String = str(element.get("uuid", "unknown"))
		var element_position := Vector3(
			float(element.get("x", 0.0)),
			0.0,
			float(element.get("z", 0.0))
		)
		if element_type == "portao":
			var params: Dictionary = element.get("params", {})
			var width: float = float(params.get("width", 3.0))
			var height: float = float(params.get("height", 2.0))
			var gate := ProceduralGate.new()
			gate.name = "Gate_%s" % element_id
			gate.persistent_type = "portao"
			gate.persistent_uuid = element_id
			gate.position = element_position
			gate.slide_distance = width
			gate.interaction_offset = Vector3(0.0, height * 0.5, 0.0)

			var gate_mesh := MeshInstance3D.new()
			gate_mesh.name = "GateLeaf"
			var gate_box := BoxMesh.new()
			gate_box.size = Vector3(width, height, 0.06)
			gate_mesh.mesh = gate_box
			gate_mesh.material_override = metal_material
			gate_mesh.position.y = height * 0.5
			gate.add_child(gate_mesh)

			var gate_body := StaticBody3D.new()
			gate_body.name = "GateCollision"
			var gate_shape := BoxShape3D.new()
			gate_shape.size = gate_box.size
			var gate_collision := CollisionShape3D.new()
			gate_collision.shape = gate_shape
			gate_collision.position.y = height * 0.5
			gate_body.add_child(gate_collision)
			gate.add_child(gate_body)
			root.add_child(gate)
		elif element_type == "switch":
			var switch_node := Node3D.new()
			switch_node.name = "Elem_%s" % element_id
			switch_node.position = element_position
			switch_node.add_child(Marker3D.new())
			root.add_child(switch_node)
		elif element_type == "guarda_corpo":
			var guard_node := Node3D.new()
			guard_node.name = "Elem_%s" % element_id
			guard_node.position = element_position
			var guard := MeshInstance3D.new()
			var guard_box := BoxMesh.new()
			guard_box.size = Vector3(
				float(element.get("params", {}).get("width", 3.0)),
				1.0,
				0.04
			)
			guard.mesh = guard_box
			guard.material_override = metal_material
			guard.position.y = 0.5
			guard_node.add_child(guard)
			root.add_child(guard_node)

func _build_anchors(root: Node3D, plan: HousePlan) -> void:
	for anchor in plan.anchors:
		var marker := Marker3D.new()
		marker.name = "Anchor_%s" % str(anchor.get("uuid", "unknown"))
		marker.position = Vector3(float(anchor.get("x", 0.0)), 0.0, float(anchor.get("z", 0.0)))
		marker.set_meta("anchor_type", anchor.get("type"))
		marker.set_meta("anchor_params", anchor.get("params", {}))
		root.add_child(marker)

func _build_architectural_features(root: Node3D, plan: HousePlan) -> void:
	if plan.typology != HousePlan.Typology.CASA_TERREA:
		return
	# Varanda frontal coberta com pilares, sem sobrepor o terreno.
	var veranda_roof := MeshInstance3D.new()
	veranda_roof.name = "VerandaRoof"
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(plan.lot_width - 1.0, 0.12, 2.55)
	veranda_roof.mesh = roof_box
	veranda_roof.position = Vector3(plan.lot_width * 0.5, 2.72, 1.65)
	veranda_roof.material_override = roof_material
	veranda_roof.rotation.x = deg_to_rad(-2.0)
	root.add_child(veranda_roof)
	for x_position in [0.7, plan.lot_width - 0.7]:
		for z_position in [0.65, 2.65]:
			_add_box_with_collision(root, Vector3(0.18, 2.65, 0.18),
				Vector3(x_position, 1.325, z_position), trim_material, "VerandaPillar")

	# Caixa d'água azul sobre a laje e tanque de concreto na lavanderia.
	var tank := MeshInstance3D.new()
	tank.name = "BlueWaterTank"
	var tank_mesh := CylinderMesh.new()
	tank_mesh.top_radius = 0.62
	tank_mesh.bottom_radius = 0.62
	tank_mesh.height = 1.15
	tank.mesh = tank_mesh
	var tank_material := _make_material(Color(0.08, 0.27, 0.52), 0.42)
	tank.material_override = tank_material
	tank.position = Vector3(plan.lot_width - 2.0, plan.floor_height + 0.72, plan.lot_depth - 1.6)
	root.add_child(tank)

	var laundry_tank := MeshInstance3D.new()
	laundry_tank.name = "ConcreteLaundrySink"
	var sink_box := BoxMesh.new()
	sink_box.size = Vector3(0.9, 0.82, 0.48)
	laundry_tank.mesh = sink_box
	laundry_tank.position = Vector3(plan.lot_width - 1.8, 0.53, plan.lot_depth - 3.0)
	laundry_tank.material_override = _make_material(Color(0.48, 0.48, 0.44), 0.92)
	root.add_child(laundry_tank)
