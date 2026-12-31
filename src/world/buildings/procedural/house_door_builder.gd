## Montagem de portas no sistema local da dobradiça.
extends RefCounted

const FRAME_WIDTH: float = 0.045
const LEAF_DEPTH: float = 0.045
const CLEARANCE: float = 0.004

## u cresce para a direita local, y sobe e n aponta para fora da folha.
static func place_box_from_bounds(
	parent: Node3D, node_name: String,
	u_min: float, u_max: float, y_min: float, y_max: float,
	n_min: float, n_max: float, material: Material
) -> MeshInstance3D:
	if u_max <= u_min or y_max <= y_min or n_max <= n_min:
		return null
	var node := MeshInstance3D.new()
	node.name = node_name
	var box := BoxMesh.new()
	box.size = Vector3(u_max - u_min, y_max - y_min, n_max - n_min)
	node.mesh = box
	node.position = Vector3((u_min + u_max) * 0.5, (y_min + y_max) * 0.5, -(n_min + n_max) * 0.5)
	node.material_override = material
	node.set_meta("wall_n_min", n_min - LEAF_DEPTH * 0.5)
	node.set_meta("wall_n_max", n_max - LEAF_DEPTH * 0.5)
	parent.add_child(node)
	return node

func build(
	root: Node3D, plan: HousePlan, lookup: Callable, floor_y: float,
	wood: StandardMaterial3D, trim: StandardMaterial3D,
	metal: StandardMaterial3D, concrete: StandardMaterial3D
) -> void:
	var leaf_material := wood.duplicate() as StandardMaterial3D
	leaf_material.albedo_color = Color(0.55, 0.32, 0.16)
	leaf_material.roughness = 0.78
	for data: Dictionary in plan.doors:
		# Vãos de passagem são recortados na parede e permanecem livres.
		if str(data.get("type", "")) == "passage":
			continue
		var axis: int = int(data.get("axis", 0))
		var coordinate: float = float(data.get("z", 0.0)) if axis == 0 else float(data.get("x", 0.0))
		var wall: Dictionary = lookup.call(axis, coordinate)
		if wall.is_empty():
			push_warning("Parede da porta não encontrada: %s" % str(data.get("uuid", "")))
			continue
		var uuid: String = str(data.get("uuid", "unknown"))
		var center: float = float(data.get("x", 0.0)) if axis == 0 else float(data.get("z", 0.0))
		var width: float = float(data.get("width", 0.9))
		var height: float = float(data.get("height", 2.1))
		var left: float = center - width * 0.5
		var right: float = center + width * 0.5
		_build_frame(root, wall, uuid, left, right, floor_y, height, leaf_material, trim)
		var kind: String = str(data.get("type", ""))
		var bathroom: bool = str(data.get("name", "")).to_lower().contains("banheiro")
		if kind == "entrance" or bathroom:
			_build_threshold(root, wall, uuid, left, right, floor_y, kind == "entrance", concrete)
		var sign_u: float = HouseWallGeometry.local_u_sign(wall)
		var hinge: float = left + FRAME_WIDTH + CLEARANCE if sign_u > 0.0 else right - FRAME_WIDTH - CLEARANCE
		var leaf_width: float = width - 2.0 * (FRAME_WIDTH + CLEARANCE)
		var leaf_height: float = height - FRAME_WIDTH - 2.0 * CLEARANCE
		var pivot := ProceduralDoor.new()
		pivot.name = "Door_%s" % uuid
		pivot.persistent_type = "porta"
		pivot.persistent_uuid = uuid
		pivot.closed_rotation_y = HouseWallGeometry.local_yaw(wall)
		pivot.rotation.y = pivot.closed_rotation_y
		pivot.position = HouseWallGeometry.to_world(wall, hinge, floor_y, -LEAF_DEPTH * 0.5)
		pivot.interaction_offset = Vector3(leaf_width * 0.5, 1.0, -LEAF_DEPTH * 0.5)
		pivot.set_meta("door_uuid", uuid)
		pivot.set_meta("opening_u_min", left)
		pivot.set_meta("opening_u_max", right)
		pivot.set_meta("opening_y_min", floor_y)
		pivot.set_meta("opening_y_max", floor_y + height)
		pivot.set_meta("hinge_u", hinge)
		pivot.set_meta("leaf_u_min", minf(hinge, hinge + sign_u * leaf_width))
		pivot.set_meta("leaf_u_max", maxf(hinge, hinge + sign_u * leaf_width))
		pivot.set_meta("wall_axis", axis)
		pivot.set_meta("wall_type", str(wall.get("type", "")))
		pivot.set_locked(false)
		pivot.set_open(false)
		var leaf := place_box_from_bounds(pivot, "DoorLeaf", 0.0, leaf_width,
			CLEARANCE, CLEARANCE + leaf_height, 0.009, LEAF_DEPTH - 0.009, leaf_material)
		leaf.set_meta("door_uuid", uuid)
		leaf.set_meta("leaf_width", leaf_width)
		leaf.set_meta("leaf_height", leaf_height)
		_build_panels(pivot, leaf_width, leaf_height, kind == "entrance", leaf_material)
		_build_hardware(pivot, leaf_width, leaf_height, metal)
		var body := AnimatableBody3D.new()
		body.name = "DoorCollision"
		body.sync_to_physics = true
		var shape := BoxShape3D.new()
		shape.size = Vector3(leaf_width, leaf_height, LEAF_DEPTH)
		var collision := CollisionShape3D.new()
		collision.name = "DoorLeafCollisionShape"
		collision.shape = shape
		collision.position = Vector3(leaf_width * 0.5, CLEARANCE + leaf_height * 0.5, -LEAF_DEPTH * 0.5)
		body.add_child(collision)
		pivot.add_child(body)
		root.add_child(pivot)

func _build_frame(root: Node3D, wall: Dictionary, uuid: String, left: float, right: float,
	y: float, height: float, wood: Material, trim: Material) -> void:
	var half: float = HouseWallGeometry.wall_thickness(wall) * 0.5
	var top: float = y + height
	for side: int in 2:
		var a: float = left if side == 0 else right - FRAME_WIDTH
		var suffix: String = "Left" if side == 0 else "Right"
		var jamb := HouseWallGeometry.place_box_from_bounds(root, "DoorFrame%s_%s" % [suffix, uuid],
			wall, a, a + FRAME_WIDTH, y, top - FRAME_WIDTH, -half, half, wood)
		_remove_jamb_top(jamb)
	var header := HouseWallGeometry.place_box_from_bounds(root, "DoorFrameHeader_%s" % uuid,
		wall, left, right, top - FRAME_WIDTH, top, -half, half, wood)
	header.set_meta("opening_center_u", (left + right) * 0.5)
	header.set_meta("opening_width", right - left)
	for side: int in 2:
		var n_min: float = half + 0.003 if side == 0 else -half - 0.019
		var n_max: float = half + 0.019 if side == 0 else -half - 0.003
		var suffix: String = "Outer" if side == 0 else "Inner"
		for jamb_side: int in 2:
			var a: float = left - 0.06 if jamb_side == 0 else right
			HouseWallGeometry.place_box_from_bounds(root, "DoorArchitrave_%s_%s_%d" % [suffix, uuid, jamb_side],
				wall, a, a + 0.06, y, top, n_min, n_max, trim)
		HouseWallGeometry.place_box_from_bounds(root, "DoorArchitraveTop_%s_%s" % [suffix, uuid],
			wall, left - 0.06, right + 0.06, top, top + 0.06, n_min, n_max, trim)

## A face superior da ombreira encosta na travessa e é omitida.
func _remove_jamb_top(jamb: MeshInstance3D) -> void:
	var box := jamb.mesh as BoxMesh
	var source := SurfaceTool.new()
	source.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arrays: Array = box.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index: int in indices:
		if normals[index].y > 0.9:
			continue
		source.set_normal(normals[index])
		source.set_uv(uvs[index])
		source.add_vertex(vertices[index])
	jamb.mesh = source.commit()

func _build_threshold(root: Node3D, wall: Dictionary, uuid: String, left: float, right: float,
	y: float, exterior: bool, material: Material) -> void:
	var half: float = HouseWallGeometry.wall_thickness(wall) * 0.5
	var node_name: String = "EntryThreshold" if exterior else "DoorThreshold_%s" % uuid
	HouseWallGeometry.place_box_from_bounds(root, node_name, wall, left - 0.03, right + 0.03,
		y - 0.022, y, -half, half + (0.30 if exterior else 0.0), material)
	if not exterior:
		return
	HouseWallGeometry.place_box_from_bounds(root, "EntryThresholdBase", wall, left - 0.03, right + 0.03,
		-0.10, y - 0.006, half, half + 0.30, material)
	HouseWallGeometry.add_collision_from_bounds(root, "EntryThresholdCollision", wall,
		left - 0.03, right + 0.03, -0.10, y, half, half + 0.30)

func _build_panels(pivot: Node3D, width: float, height: float, exterior: bool, wood: Material) -> void:
	var rows: int = 2 if exterior else 3
	var columns: int = 2 if exterior else 1
	var rail: float = 0.065
	var stile: float = 0.065
	var bottom: float = CLEARANCE
	var top: float = bottom + height
	var panel_h: float = (height - rail * float(rows + 1)) / float(rows)
	var panel_w: float = (width - stile * float(columns + 1)) / float(columns)
	for face: int in 2:
		var n_min: float = LEAF_DEPTH - 0.009 if face == 0 else 0.0
		var n_max: float = LEAF_DEPTH if face == 0 else 0.009
		for row: int in rows + 1:
			var y: float = bottom + float(row) * (rail + panel_h)
			place_box_from_bounds(pivot, "DoorRail_%d_%d" % [face, row], 0.0, width, y, y + rail, n_min, n_max, wood)
		for row: int in rows:
			var y: float = bottom + rail + float(row) * (panel_h + rail)
			for col: int in columns + 1:
				var u: float = float(col) * (stile + panel_w)
				place_box_from_bounds(pivot, "DoorStile_%d_%d_%d" % [face, row, col],
					u, u + stile, y, y + panel_h, n_min, n_max, wood)
			for col: int in columns:
				var u: float = stile + float(col) * (stile + panel_w)
				var inset_min: float = LEAF_DEPTH - 0.008 if face == 0 else 0.001
				var inset_max: float = LEAF_DEPTH - 0.001 if face == 0 else 0.008
				place_box_from_bounds(pivot, "DoorPanel_%d_%d_%d" % [face, row, col],
					u + 0.008, u + panel_w - 0.008, y + 0.008, y + panel_h - 0.008,
					inset_min, inset_max, wood)
				for edge: int in 2:
					var edge_u: float = u if edge == 0 else u + panel_w - 0.008
					place_box_from_bounds(pivot, "DoorPanelTrimV_%d_%d_%d_%d" % [face, row, col, edge],
						edge_u, edge_u + 0.008, y, y + panel_h, n_min, n_max, wood)
					var edge_y: float = y if edge == 0 else y + panel_h - 0.008
					place_box_from_bounds(pivot, "DoorPanelTrimH_%d_%d_%d_%d" % [face, row, col, edge],
						u + 0.008, u + panel_w - 0.008, edge_y, edge_y + 0.008, n_min, n_max, wood)

func _build_hardware(pivot: Node3D, width: float, height: float, metal: Material) -> void:
	for index: int in 3:
		var barrel := MeshInstance3D.new()
		barrel.name = "DoorHingeBarrel_%d" % index
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.012
		cylinder.bottom_radius = 0.012
		cylinder.height = 0.10
		cylinder.radial_segments = 16
		barrel.mesh = cylinder
		barrel.position = Vector3(0.0, 0.20 + float(index) * (height - 0.40) * 0.5, 0.0)
		barrel.material_override = metal
		pivot.add_child(barrel)
	for face: int in 2:
		var surface: float = LEAF_DEPTH if face == 0 else 0.0
		var direction: float = 1.0 if face == 0 else -1.0
		var low: float = minf(surface + direction * 0.001, surface + direction * 0.009)
		var high: float = maxf(surface + direction * 0.001, surface + direction * 0.009)
		var handle_u: float = width - 0.085
		place_box_from_bounds(pivot, "DoorLockPlate_%d" % face, handle_u - 0.024, handle_u + 0.024,
			0.92, 1.08, low, high, metal)
		place_box_from_bounds(pivot, "DoorKeyCylinder_%d" % face, handle_u - 0.008, handle_u + 0.008,
			0.94, 0.958, low - 0.003, high + 0.003, metal)
		var lever := MeshInstance3D.new()
		lever.name = "DoorLever_%d" % face
		var rod := CylinderMesh.new()
		rod.top_radius = 0.009
		rod.bottom_radius = 0.009
		rod.height = 0.12
		rod.radial_segments = 12
		lever.mesh = rod
		lever.rotation.z = PI * 0.5
		lever.position = Vector3(handle_u - 0.045, 1.0, -(surface + direction * 0.045))
		lever.material_override = metal
		pivot.add_child(lever)
		place_box_from_bounds(pivot, "DoorHandleStem_%d" % face, handle_u - 0.009, handle_u + 0.009,
			0.991, 1.009, minf(surface + direction * 0.009, surface + direction * 0.045),
			maxf(surface + direction * 0.009, surface + direction * 0.045), metal)
