## Converte HousePlan em geometria opaca, colisões e elementos arquitetônicos.
class_name HouseMeshBuilder
extends Resource

var wall_material: StandardMaterial3D
var floor_material: StandardMaterial3D
var roof_material: StandardMaterial3D
var glass_material: StandardMaterial3D
var metal_material: StandardMaterial3D
var trim_material: StandardMaterial3D
var wood_material: StandardMaterial3D
var concrete_material: StandardMaterial3D
var ceiling_material: StandardMaterial3D

func _init() -> void:
	pass

func _ensure_materials(seed: int) -> void:
	if wall_material == null:
		wall_material = HouseSurfaceFactory.create_surface(seed, HouseSurfaceFactory.SurfaceKind.PLASTER)
	if floor_material == null:
		floor_material = HouseSurfaceFactory.create_surface(seed + 11, HouseSurfaceFactory.SurfaceKind.CERAMIC)
	if roof_material == null:
		roof_material = HouseSurfaceFactory.create_surface(seed + 23, HouseSurfaceFactory.SurfaceKind.TERRACOTTA)
	if glass_material == null:
		glass_material = _make_material(Color(0.48, 0.68, 0.76, 0.32), 0.12)
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if metal_material == null:
		metal_material = HouseSurfaceFactory.create_surface(seed + 37, HouseSurfaceFactory.SurfaceKind.METAL)
	if trim_material == null:
		trim_material = HouseSurfaceFactory.create_surface(seed + 41, HouseSurfaceFactory.SurfaceKind.CONCRETE)
	if wood_material == null:
		wood_material = HouseSurfaceFactory.create_surface(seed + 53, HouseSurfaceFactory.SurfaceKind.WOOD)
	if concrete_material == null:
		concrete_material = HouseSurfaceFactory.create_surface(seed + 67, HouseSurfaceFactory.SurfaceKind.CONCRETE)
	if ceiling_material == null:
		ceiling_material = HouseSurfaceFactory.create_surface(seed + 71, HouseSurfaceFactory.SurfaceKind.PLASTER)

func _make_material(color: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	return material

func build(plan: HousePlan) -> Node3D:
	_ensure_materials(plan.seed)
	var root := Node3D.new()
	root.name = "House_%s" % plan.building_uuid
	_build_floors(root, plan)
	_build_boundary_walls(root, plan)
	_build_interior_walls(root, plan)
	HouseRoofBuilder.new().build(root, plan, roof_material, concrete_material, ceiling_material, wood_material, wall_material)
	HouseExteriorDetailBuilder.new().build(root, plan, concrete_material, wood_material, metal_material, HouseSurfaceFactory.create_surface(plan.seed + 89, HouseSurfaceFactory.SurfaceKind.SOIL))
	_build_doors(root, plan)
	_build_windows(root, plan)
	_build_interactive_elements(root, plan)
	_build_anchors(root, plan)
	return root

func _build_floors(root: Node3D, plan: HousePlan) -> void:
	if plan.typology != HousePlan.Typology.CASA_TERREA:
		for room: Dictionary in plan.rooms:
			var width: float = float(room.get("width", 1.0))
			var depth: float = float(room.get("depth", 1.0))
			var level: float = float(room.get("floor_level", 0.0))
			_add_floor_box(root, str(room.get("name", "room")), Vector3(width, 0.12, depth), Vector3(float(room.get("x", 0.0)) + width * 0.5, level + 0.06, float(room.get("z", 0.0)) + depth * 0.5), floor_material, true)
		return

	var front_z: float = 3.2
	var back_z: float = plan.lot_depth - 0.2
	for wall: Dictionary in plan.interior_walls:
		var wall_type: String = str(wall.get("type", ""))
		if wall_type == "facade":
			front_z = float(wall.get("z", front_z))
		elif wall_type == "rear":
			back_z = float(wall.get("z", back_z)) + float(wall.get("depth", 0.2))
	var foundation_size := Vector3(plan.lot_width - 0.4, 0.19, back_z - front_z)
	var foundation_center := Vector3(plan.lot_width * 0.5, 0.045, (front_z + back_z) * 0.5)
	_add_floor_box(root, "HouseFoundation", foundation_size, foundation_center, concrete_material, true)

	for room: Dictionary in plan.rooms:
		var width: float = float(room.get("width", 1.0))
		var depth: float = float(room.get("depth", 1.0))
		var level: float = float(room.get("floor_level", 0.0))
		var room_name: String = str(room.get("name", "room"))
		var floor_size := Vector3(width, 0.012, depth)
		var floor_position := Vector3(float(room.get("x", 0.0)) + width * 0.5, level + 0.156, float(room.get("z", 0.0)) + depth * 0.5)
		_add_floor_box(root, room_name, floor_size, floor_position, floor_material, false)
		if room_name == "varanda":
			var porch_foundation := Vector3(width, 0.19, depth)
			_add_floor_box(root, "VerandaFoundation", porch_foundation, Vector3(floor_position.x, 0.045, floor_position.z), concrete_material, true)

func _add_floor_box(root: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material, with_collision: bool) -> void:
	var floor := MeshInstance3D.new()
	floor.name = "Floor_%s" % node_name
	var box := BoxMesh.new()
	box.size = size
	floor.mesh = box
	floor.position = position
	floor.material_override = material
	root.add_child(floor)
	if not with_collision:
		return
	var body := StaticBody3D.new()
	body.name = "FloorCollision_%s" % node_name
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.position = position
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
	var door_floor_offset: float = _door_floor_offset(plan)

	for door in plan.doors:
		if int(door.get("axis", -1)) != axis:
			continue
		var coordinate: float = float(door.get("z", 0.0)) if horizontal else float(door.get("x", 0.0))
		if absf(coordinate - wall_position) > thickness + 0.08:
			continue
		var center: float = float(door.get("x", 0.0)) if horizontal else float(door.get("z", 0.0))
		openings.append({"start": center - float(door.get("width", 0.9)) * 0.5, "end": center + float(door.get("width", 0.9)) * 0.5, "bottom": 0.0, "top": float(door.get("height", 2.1)) + door_floor_offset, "kind": "door"})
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



func _door_floor_offset(plan: HousePlan) -> float:
	return 0.14 if plan.typology == HousePlan.Typology.CASA_TERREA else 0.0

func _build_doors(root: Node3D, plan: HousePlan) -> void:
	var door_floor_offset: float = _door_floor_offset(plan)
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
		if str(door.get("type", "")) == "entrance":
			pivot.open_angle_degrees = -95.0
		pivot.interaction_offset = (
			Vector3(width * 0.5, height * 0.5, 0.0)
			if axis == 0
			else Vector3(0.0, height * 0.5, width * 0.5)
		)
		if axis == 0:
			pivot.position = Vector3(float(door.get("x", 0.0)) - width * 0.5, 0.0, float(door.get("z", 0.0)))
		else:
			pivot.position = Vector3(float(door.get("x", 0.0)), 0.0, float(door.get("z", 0.0)) - width * 0.5)
		# Aplica a elevação depois de definir X/Z; caso contrário o Vector3 acima
		# sobrescreve o deslocamento e deixa a folha enterrada no piso acabado.
		pivot.position.y = door_floor_offset
		var leaf := MeshInstance3D.new()
		leaf.name = "DoorLeaf"
		var box := BoxMesh.new()
		box.size = Vector3(width, height, 0.045) if axis == 0 else Vector3(0.045, height, width)
		leaf.mesh = box
		leaf.material_override = wood_material
		leaf.position = Vector3(width * 0.5, height * 0.5, 0.0) if axis == 0 else Vector3(0.0, height * 0.5, width * 0.5)
		pivot.add_child(leaf)
		var frame := _make_door_frame(width, height, axis)
		frame.position.y = door_floor_offset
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
		post.material_override = concrete_material
		post.position = Vector3(width * 0.5 + side * width * 0.5, height * 0.5, 0.0) if horizontal else Vector3(0.0, height * 0.5, width * 0.5 + side * width * 0.5)
		frame.add_child(post)
	var lintel := MeshInstance3D.new()
	var lintel_box := BoxMesh.new()
	lintel_box.size = Vector3(width + 0.07, 0.08, 0.10) if horizontal else Vector3(0.10, 0.08, width + 0.07)
	lintel.mesh = lintel_box
	lintel.material_override = concrete_material
	lintel.position.y = height - 0.04
	frame.add_child(lintel)
	return frame

func _build_windows(root: Node3D, plan: HousePlan) -> void:
	for window: Dictionary in plan.windows:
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
		for side: float in [-1.0, 1.0]:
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
		sill_mesh.material_override = concrete_material
		sill_mesh.position = Vector3(0.0, -height * 0.5, -0.025)
		node.add_child(sill_mesh)
		var drip_edge := MeshInstance3D.new()
		drip_edge.name = "WindowDripEdge"
		var drip_box := BoxMesh.new()
		drip_box.size = Vector3(width + 0.16, 0.025, 0.12)
		drip_edge.mesh = drip_box
		drip_edge.position = Vector3(0.0, -height * 0.5 - 0.045, -0.035)
		drip_edge.material_override = concrete_material
		node.add_child(drip_edge)
		for drip_index: int in 4:
			var streak_length: float = 0.16 + float((drip_index * 7 + int(window.get("room_index", 1))) % 4) * 0.07
			var streak := MeshInstance3D.new()
			streak.name = "RainStreak"
			var streak_box := BoxMesh.new()
			streak_box.size = Vector3(0.012, streak_length, 0.006)
			streak.mesh = streak_box
			streak.position = Vector3(-width * 0.36 + float(drip_index) * width * 0.24, -height * 0.5 - 0.06 - streak_length * 0.5, -0.082)
			streak.material_override = trim_material
			node.add_child(streak)
		root.add_child(node)

func _build_interactive_elements(root: Node3D, plan: HousePlan) -> void:
	for element: Dictionary in plan.interactive_elements:
		var element_type: String = str(element.get("type", ""))
		var element_id: String = str(element.get("uuid", "unknown"))
		var element_position := Vector3(float(element.get("x", 0.0)), 0.0, float(element.get("z", 0.0)))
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

			var gate_panel := MeshInstance3D.new()
			gate_panel.name = "GateLowerSheet"
			var panel_box := BoxMesh.new()
			panel_box.size = Vector3(width - 0.12, height * 0.46, 0.045)
			gate_panel.mesh = panel_box
			gate_panel.position.y = height * 0.23
			gate_panel.material_override = metal_material
			gate.add_child(gate_panel)

			for rail_y: float in [0.06, height - 0.06]:
				var rail := MeshInstance3D.new()
				rail.name = "GateHorizontalRail"
				var rail_box := BoxMesh.new()
				rail_box.size = Vector3(width, 0.085, 0.09)
				rail.mesh = rail_box
				rail.position.y = rail_y
				rail.material_override = metal_material
				gate.add_child(rail)
			var mid_rail := MeshInstance3D.new()
			mid_rail.name = "GateMidRail"
			var mid_box := BoxMesh.new()
			mid_box.size = Vector3(width, 0.055, 0.075)
			mid_rail.mesh = mid_box
			mid_rail.position.y = height * 0.48
			mid_rail.material_override = metal_material
			gate.add_child(mid_rail)

			var slat_count: int = maxi(5, int(floor(width / 0.24)))
			for slat_index: int in slat_count:
				var slat := MeshInstance3D.new()
				slat.name = "GateVerticalSlat"
				var slat_box := BoxMesh.new()
				slat_box.size = Vector3(0.035, height * 0.48, 0.055)
				slat.mesh = slat_box
				slat.position = Vector3(-width * 0.5 + 0.12 + float(slat_index) * (width - 0.24) / float(maxi(1, slat_count - 1)), height * 0.74, 0.0)
				slat.material_override = metal_material
				gate.add_child(slat)

			var latch := MeshInstance3D.new()
			latch.name = "GateLatch"
			var latch_box := BoxMesh.new()
			latch_box.size = Vector3(0.10, 0.18, 0.08)
			latch.mesh = latch_box
			latch.position = Vector3(width * 0.5 - 0.16, height * 0.52, -0.055)
			latch.material_override = trim_material
			gate.add_child(latch)

			var gate_body := StaticBody3D.new()
			gate_body.name = "GateCollision"
			var gate_shape := BoxShape3D.new()
			gate_shape.size = Vector3(width, height, 0.07)
			var gate_collision := CollisionShape3D.new()
			gate_collision.shape = gate_shape
			gate_collision.position.y = height * 0.5
			gate_body.add_child(gate_collision)
			gate.add_child(gate_body)
			root.add_child(gate)

			_add_simple_box(root, "GateUpperTrack", Vector3(width + 0.18, 0.055, 0.08), Vector3(element_position.x, height + 0.035, element_position.z), metal_material)
			_add_simple_box(root, "GateLowerTrack", Vector3(width + 0.18, 0.035, 0.10), Vector3(element_position.x, 0.018, element_position.z), concrete_material)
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
			guard_box.size = Vector3(float(element.get("params", {}).get("width", 3.0)), 1.0, 0.04)
			guard.mesh = guard_box
			guard.material_override = metal_material
			guard.position.y = 0.5
			guard_node.add_child(guard)
			root.add_child(guard_node)

func _add_simple_box(root: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.position = position
	instance.material_override = material
	root.add_child(instance)

func _build_anchors(root: Node3D, plan: HousePlan) -> void:
	for anchor in plan.anchors:
		var marker := Marker3D.new()
		marker.name = "Anchor_%s" % str(anchor.get("uuid", "unknown"))
		marker.position = Vector3(float(anchor.get("x", 0.0)), 0.0, float(anchor.get("z", 0.0)))
		marker.set_meta("anchor_type", anchor.get("type"))
		marker.set_meta("anchor_params", anchor.get("params", {}))
		root.add_child(marker)
