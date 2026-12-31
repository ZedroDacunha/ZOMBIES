## Detalhes construtivos brasileiros: embasamento, varanda, utilidades e soleira.
class_name HouseExteriorDetailBuilder
extends RefCounted

func build(
	root: Node3D,
	plan: HousePlan,
	concrete_material: StandardMaterial3D,
	wood_material: StandardMaterial3D,
	metal_material: StandardMaterial3D,
	soil_material: StandardMaterial3D
) -> void:
	_build_boundary_wall_caps_and_piers(root, plan, concrete_material, metal_material)
	_build_house_plinths(root, plan, concrete_material)
	_build_veranda(root, plan, concrete_material, wood_material)
	_build_service_panels(root, plan, metal_material, concrete_material)
	_build_facade_fixtures(root, plan, metal_material, concrete_material)
	_build_entry_approach(root, concrete_material)
	_build_front_yard_patches(root, soil_material)
	_build_water_tank_and_laundry(root, plan, concrete_material, metal_material)
	_build_social_approach(root, plan, concrete_material)

func _build_boundary_wall_caps_and_piers(root: Node3D, plan: HousePlan, material: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	# A montagem da planta cria o muro frontal antes dos detalhes externos.
	# Substituímos seus três trechos pelo mesmo muro com os dois vãos.
	var original := root.get_node_or_null("BoundaryWallLeft") as MeshInstance3D
	var wall_material: StandardMaterial3D = original.material_override as StandardMaterial3D if original != null else material
	for node_name: String in ["BoundaryWallLeft", "BoundaryWallRight", "GateLintel",
		"BoundaryWallLeftCollision", "BoundaryWallRightCollision", "GateLintelCollision"]:
		var old := root.get_node_or_null(node_name)
		if old != null:
			root.remove_child(old)
			old.free()
	for wall_index: int in plan.boundary_walls.size():
		var wall: Dictionary = plan.boundary_walls[wall_index]
		var x: float = float(wall.get("x", 0.0))
		var z: float = float(wall.get("z", 0.0))
		var width: float = float(wall.get("width", 1.0))
		var depth: float = float(wall.get("depth", 0.2))
		var height: float = float(wall.get("height", 2.2))
		var kind: String = str(wall.get("type", ""))
		if kind == "front_wall":
			var garage_center: float = plan.lot_width * 0.5
			var garage_width: float = 3.0
			var garage_height: float = 2.0
			for element: Dictionary in plan.interactive_elements:
				if str(element.get("type")) == "portao":
					var params: Dictionary = element.get("params", {})
					garage_center = float(element.get("x", garage_center))
					garage_width = float(params.get("width", garage_width))
					garage_height = float(params.get("height", garage_height))
					break
			var garage_left: float = garage_center - garage_width * 0.5
			var garage_right: float = garage_center + garage_width * 0.5
			var social_center: float = (x + garage_left) * 0.5
			var social_left: float = social_center - 0.45
			var social_right: float = social_center + 0.45
			var spans: Array[Vector2] = [Vector2(x, social_left), Vector2(social_right, garage_left), Vector2(garage_right, x + width)]
			for span: Vector2 in spans:
				_add_wall_span(root, span.x, span.y, -0.10, height, z, depth, wall_material)
			_add_wall_span(root, social_left, social_right, 2.10, height, z, depth, wall_material)
			_add_wall_span(root, garage_left, garage_right, garage_height, height, z, depth, wall_material)
			_build_social_gate(root, wall, social_left, social_right, metal)
			for span: Vector2 in spans:
				if span.y - span.x > 0.40:
					var px: float = (span.x + span.y) * 0.5
					_add_box(root, "PerimeterPier", Vector3(0.22, height + 0.10, depth + 0.036),
						Vector3(px, (height - 0.10) * 0.5, z + depth * 0.5), wall_material)
		else:
			_remove_boundary_wall_geometry(root, Vector3(x + width * 0.5, height * 0.5, z + depth * 0.5),
				Vector3(width, height, depth))
			var wall_z: float = z
			var wall_depth: float = depth
			if kind == "side_wall":
				wall_z += 0.20
				wall_depth -= 0.40
			_add_box_with_collision(root, "PerimeterWall_%d" % wall_index,
				Vector3(width, height + 0.10, wall_depth),
				Vector3(x + width * 0.5, (height - 0.10) * 0.5, wall_z + wall_depth * 0.5), wall_material)
			var run: float = wall_depth if kind == "side_wall" else width
			var pier_count: int = maxi(0, int(floor(run / 3.0)) - 1)
			for pier_index: int in pier_count:
				var u: float = run * float(pier_index + 1) / float(pier_count + 1)
				var pier_size := Vector3(width + 0.036, height + 0.10, 0.22) if kind == "side_wall" else Vector3(0.22, height + 0.10, depth + 0.036)
				var pier_position := Vector3(x + width * 0.5, (height - 0.10) * 0.5, wall_z + u) if kind == "side_wall" else Vector3(x + u, (height - 0.10) * 0.5, z + depth * 0.5)
				_add_box(root, "PerimeterPier", pier_size, pier_position, wall_material)
		# As peças laterais terminam nas pingadeiras frontal e traseira.
		var cap_width: float = width + 0.05
		var cap_depth: float = depth + 0.05
		if kind == "side_wall":
			cap_width = width + 0.05
			cap_depth = depth - 0.45
		_add_box(root, "WallCoping_%02d" % wall_index, Vector3(cap_width, 0.06, cap_depth),
			Vector3(x + width * 0.5, height + 0.03, z + depth * 0.5), material)
		# A seed escolhe um chapim simples ou com ressalto central.
		if posmod(plan.seed, 2) == 0:
			var crown_width: float = cap_width - 0.035
			var crown_depth: float = cap_depth - 0.035
			_add_box(root, "CopingCrown", Vector3(crown_width, 0.015, crown_depth),
				Vector3(x + width * 0.5, height + 0.0675, z + depth * 0.5), material)

## Os muros originais usam caixas centradas e corpos com a forma deslocada.
func _remove_boundary_wall_geometry(root: Node3D, center: Vector3, size: Vector3) -> void:
	for node: Node in root.get_children():
		var bounds: AABB
		var found: bool = false
		if node is MeshInstance3D and (node as Node3D).position.is_equal_approx(center):
			bounds = (node as Node3D).transform * (node as MeshInstance3D).get_aabb()
			found = true
		elif node is StaticBody3D:
			for child: Node in node.get_children():
				if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
					var shape_node := child as CollisionShape3D
					var box := shape_node.shape as BoxShape3D
					bounds = (node as Node3D).transform * shape_node.transform * AABB(-box.size * 0.5, box.size)
					found = true
					break
		if found and bounds.get_center().is_equal_approx(center) and bounds.size.is_equal_approx(size):
			root.remove_child(node)
			node.free()

func _add_wall_span(root: Node3D, left: float, right: float, bottom: float, top: float,
	z: float, depth: float, material: StandardMaterial3D) -> void:
	if right - left <= 0.001 or top - bottom <= 0.001:
		return
	_add_box_with_collision(root, "PerimeterWallSpan", Vector3(right - left, top - bottom, depth),
		Vector3((left + right) * 0.5, (bottom + top) * 0.5, z + depth * 0.5), material)

func _build_social_gate(root: Node3D, wall: Dictionary, left: float, right: float, metal: Material) -> void:
	var z: float = float(wall.get("z", 0.0))
	var depth: float = float(wall.get("depth", 0.2))
	var frame: float = 0.04
	for x: float in [left + frame * 0.5, right - frame * 0.5]:
		_add_box(root, "SocialGateJamb", Vector3(frame, 2.10 - frame, depth),
			Vector3(x, (2.10 - frame) * 0.5, z + depth * 0.5), metal)
	_add_box(root, "SocialGateHeader", Vector3(right - left, frame, depth),
		Vector3((left + right) * 0.5, 2.10 - frame * 0.5, z + depth * 0.5), metal)
	var gate := ProceduralGate.SocialGate.new()
	gate.name = "SocialGate"
	gate.persistent_type = "portao_social"
	gate.persistent_uuid = str(wall.get("uuid", "")).sha256_text().substr(0, 32)
	gate.position = Vector3(left + frame + 0.004, 0.0, z + depth * 0.5)
	var width: float = right - left - 2.0 * (frame + 0.004)
	gate.interaction_offset = Vector3(width * 0.5, 1.0, 0.0)
	for x: float in [0.018, width - 0.018]:
		_add_box(gate, "SocialStile", Vector3(0.036, 2.04, 0.045), Vector3(x, 1.03, 0.0), metal)
	for y: float in [0.04, 1.02, 2.03]:
		_add_box(gate, "SocialRail", Vector3(width - 0.072, 0.04, 0.045), Vector3(width * 0.5, y, 0.0), metal)
	for index: int in 5:
		var x: float = 0.12 + float(index) * (width - 0.24) / 4.0
		_add_box(gate, "SocialBar", Vector3(0.018, 1.95, 0.025), Vector3(x, 1.03, 0.0), metal)
	for y: float in [0.25, 1.05, 1.85]:
		var hinge := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.018
		cylinder.bottom_radius = 0.018
		cylinder.height = 0.10
		hinge.mesh = cylinder
		hinge.position = Vector3(0.0, y, 0.0)
		hinge.material_override = metal
		gate.add_child(hinge)
	_add_box(gate, "SocialLatch", Vector3(0.09, 0.16, 0.065), Vector3(width - 0.05, 1.0, -0.025), metal)
	var body := StaticBody3D.new()
	body.name = "SocialCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 2.04, 0.045)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = shape
	collision.position = Vector3(width * 0.5, 1.03, 0.0)
	body.add_child(collision)
	gate.add_child(body)
	root.add_child(gate)

func _build_house_plinths(root: Node3D, plan: HousePlan, material: StandardMaterial3D) -> void:
	var plinth_index: int = 0
	for wall: Dictionary in plan.interior_walls:
		if str(wall.get("type", "")) not in ["facade", "rear", "left", "right"]:
			continue
		var u_min: float = HouseWallGeometry.u_start(wall)
		var u_max: float = u_min + HouseWallGeometry.u_length(wall)
		var axis: int = HouseWallGeometry.wall_axis(wall)
		var coordinate: float = float(wall.get("z", 0.0)) if axis == 0 else float(wall.get("x", 0.0))
		var tolerance: float = HouseWallGeometry.wall_thickness(wall) * 0.5 + 0.025
		var openings: Array[Dictionary] = []
		for door: Dictionary in plan.doors:
			if int(door.get("axis", -1)) != axis:
				continue
			if absf(float(door.get("z" if axis == 0 else "x", 0.0)) - coordinate) > tolerance:
				continue
			var center_u: float = float(door.get("x", 0.0)) if axis == 0 else float(door.get("z", 0.0))
			var half_width: float = float(door.get("width", 0.9)) * 0.5
			openings.append({"start": center_u - half_width, "end": center_u + half_width})
		openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["start"]) < float(b["start"]))

		var cursor: float = u_min
		for opening: Dictionary in openings:
			var opening_start: float = clampf(float(opening["start"]), u_min, u_max)
			var opening_end: float = clampf(float(opening["end"]), u_min, u_max)
			if opening_end <= opening_start:
				continue
			if opening_start > cursor + 0.001:
				_add_plinth_segment(root, wall, cursor, opening_start, material, plinth_index)
				plinth_index += 1
			cursor = maxf(cursor, opening_end)
		if cursor < u_max - 0.001:
			_add_plinth_segment(root, wall, cursor, u_max, material, plinth_index)
			plinth_index += 1

func _add_plinth_segment(
	root: Node3D,
	wall: Dictionary,
	u_min: float,
	u_max: float,
	material: StandardMaterial3D,
	index: int
) -> void:
	var wall_t: float = HouseWallGeometry.wall_thickness(wall)
	HouseWallGeometry.place_box_from_bounds(
		root,
		"HouseDampProofPlinth_%03d" % index,
		wall,
		u_min,
		u_max,
		0.06,
		0.30,
		wall_t * 0.5 - 0.002,
		wall_t * 0.5 + 0.060,
		material,
		false,
		false
	)

func _build_veranda(root: Node3D, plan: HousePlan, concrete: StandardMaterial3D, wood: StandardMaterial3D) -> void:
	var veranda_width: float = plan.lot_width - 1.0
	var roof := MeshInstance3D.new()
	roof.name = "VerandaConcreteSlab"
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(veranda_width, 0.12, 2.55)
	roof.mesh = roof_mesh
	roof.position = Vector3(plan.lot_width * 0.5, 2.78, 1.65)
	roof.material_override = concrete
	root.add_child(roof)
	var beam := MeshInstance3D.new()
	beam.name = "VerandaFrontBeam"
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(veranda_width, 0.20, 0.20)
	beam.mesh = beam_mesh
	beam.position = Vector3(plan.lot_width * 0.5, 2.66, 2.78)
	beam.material_override = concrete
	root.add_child(beam)

	for x_index: int in 2:
		var x_position: float = 0.70 if x_index == 0 else plan.lot_width - 0.70
		for z_index: int in 2:
			var z_position: float = 0.65 if z_index == 0 else 2.78
			var suffix: String = "%d_%d" % [x_index, z_index]
			_add_box_with_collision(root, "VerandaFooting_%s" % suffix, Vector3(0.34, 0.19, 0.34),
				Vector3(x_position, 0.045, z_position), concrete)
			_add_box_with_collision(root, "VerandaColumnBase_%s" % suffix, Vector3(0.30, 0.12, 0.30), Vector3(x_position, 0.20, z_position), concrete)
			var top: float = 2.72 if z_index == 0 else 2.56
			_add_box_with_collision(root, "VerandaConcreteColumn_%s" % suffix, Vector3(0.20, top - 0.12 - 0.26, 0.20),
				Vector3(x_position, (0.26 + top - 0.12) * 0.5, z_position), concrete)
			_add_box(root, "VerandaColumnCapital_%s" % suffix, Vector3(0.28, 0.12, 0.28),
				Vector3(x_position, top - 0.06, z_position), concrete)

	for x_position: float in [2.0, 4.0, 6.0, 8.0, 10.0]:
		_add_box(root, "VerandaTimberRafter", Vector3(0.08, 0.13, 2.20), Vector3(x_position, 2.68, 1.55), wood)

func _build_service_panels(root: Node3D, plan: HousePlan, metal: StandardMaterial3D, concrete: StandardMaterial3D) -> void:
	var garage_right: float = plan.lot_width * 0.5 + 1.5
	var electric_x: float = lerpf(garage_right, plan.lot_width, 0.28)
	var water_x: float = lerpf(garage_right, plan.lot_width, 0.67)
	_add_box(root, "ElectricMeterHousing", Vector3(0.38, 0.52, 0.10), Vector3(electric_x, 1.40, -0.048), concrete)
	_add_box(root, "ElectricMeterGlass", Vector3(0.26, 0.32, 0.014), Vector3(electric_x, 1.42, -0.104), metal)
	_add_box(root, "ElectricMeterDisplay", Vector3(0.16, 0.055, 0.006), Vector3(electric_x, 1.48, -0.114), concrete)
	_add_box(root, "ElectricConduit", Vector3(0.026, 0.55, 0.026), Vector3(electric_x, 1.925, -0.013), metal)
	_add_box(root, "WaterMeterHousing", Vector3(0.40, 0.32, 0.10), Vector3(water_x, 0.72, -0.048), metal)
	var meter := MeshInstance3D.new()
	var dial := CylinderMesh.new()
	dial.top_radius = 0.075
	dial.bottom_radius = 0.075
	dial.height = 0.014
	meter.name = "WaterMeterDial"
	meter.mesh = dial
	meter.rotation.x = PI * 0.5
	meter.position = Vector3(water_x, 0.74, -0.105)
	meter.material_override = concrete
	root.add_child(meter)
	var social_center: float = (plan.lot_width * 0.5 - 1.5) * 0.5
	_add_box(root, "MailboxHousing", Vector3(0.28, 0.22, 0.10), Vector3(social_center + 1.15, 1.30, -0.048), metal)
	_add_box(root, "MailboxSlot", Vector3(0.20, 0.012, 0.008), Vector3(social_center + 1.15, 1.34, -0.10), concrete)
	_add_box(root, "IntercomHousing", Vector3(0.10, 0.18, 0.06), Vector3(social_center + 0.58, 1.35, -0.028), metal)
	_add_box(root, "IntercomButton", Vector3(0.035, 0.035, 0.012), Vector3(social_center + 0.58, 1.32, -0.062), concrete)

func _build_facade_fixtures(root: Node3D, plan: HousePlan, metal: StandardMaterial3D, concrete: StandardMaterial3D) -> void:
	_add_box(root, "PorchWallLightBase", Vector3(0.16, 0.24, 0.07), Vector3(plan.lot_width * 0.5, 2.12, 3.12), metal)
	var bulb := SphereMesh.new()
	bulb.radius = 0.055
	bulb.height = 0.11
	var lamp := MeshInstance3D.new()
	lamp.name = "PorchWallLightDiffuser"
	lamp.mesh = bulb
	lamp.position = Vector3(plan.lot_width * 0.5, 2.10, 3.075)
	lamp.material_override = _make_glass_diffuser()
	root.add_child(lamp)
	_add_box(root, "GardenTapWallPlate", Vector3(0.045, 0.16, 0.18), Vector3(plan.lot_width - 0.10, 0.68, 7.0), concrete)
	_add_box(root, "GardenTapSpout", Vector3(0.16, 0.035, 0.035), Vector3(plan.lot_width + 0.005, 0.68, 7.0), metal)
	_add_box(root, "GardenTapHandle", Vector3(0.035, 0.10, 0.035), Vector3(plan.lot_width - 0.02, 0.74, 7.0), metal)
	_add_box(root, "BathroomVentFrame", Vector3(0.04, 0.34, 0.48), Vector3(plan.lot_width - 0.08, 2.18, 9.15), concrete)
	for slat: int in 4:
		_add_box(root, "BathroomVentSlat", Vector3(0.055, 0.025, 0.40), Vector3(plan.lot_width - 0.04, 2.06 + float(slat) * 0.08, 9.15), metal)

func _build_entry_approach(root: Node3D, concrete: StandardMaterial3D) -> void:
	# Passeio externo contínuo; a soleira específica de cada vão é gerada
	# pelo HouseMeshBuilder com a mesma referência local u/y/n da parede.
	_add_box_with_collision(root, "FrontWalkway", Vector3(2.60, 0.08, 2.60), Vector3(6.0, 0.0, -1.10), concrete)
	var joint_material := StandardMaterial3D.new()
	joint_material.albedo_color = Color(0.25, 0.25, 0.23, 1.0)
	joint_material.roughness = 1.0
	for z_position: float in [-1.85, -1.10, -0.35]:
		_add_box(root, "WalkwayExpansionJoint", Vector3(2.60, 0.006, 0.012), Vector3(6.0, 0.044, z_position), joint_material)
	for x_position: float in [4.70, 7.30]:
		_add_box_with_collision(root, "WalkwayCurb", Vector3(0.10, 0.10, 2.60), Vector3(x_position, 0.05, -1.10), concrete)

	# Rampa termina no nível do piso elevado da varanda, sem degrau vertical.
	var ramp_angle: float = -atan(0.10 / 0.80)
	_add_rotated_box_with_collision(
		root,
		"VerandaAccessRamp",
		Vector3(1.80, 0.04, 0.80),
		Vector3(6.0, 0.07, 0.10),
		Vector3(ramp_angle, 0.0, 0.0),
		concrete
	)

func _build_front_yard_patches(root: Node3D, soil: StandardMaterial3D) -> void:
	for patch_index: int in 6:
		var local_index: int = patch_index % 3
		var x_position: float = 2.25 + float(local_index) * 0.68 if patch_index < 3 else 9.75 + float(local_index) * 0.62
		var z_position: float = 0.55 + float(local_index) * 0.68
		var patch := MeshInstance3D.new()
		patch.name = "FrontYardSoilPatch"
		var patch_mesh := PlaneMesh.new()
		patch_mesh.size = Vector2(0.58, 0.48)
		patch.mesh = patch_mesh
		patch.position = Vector3(x_position, 0.009, z_position)
		patch.material_override = soil
		root.add_child(patch)

func _build_social_approach(root: Node3D, plan: HousePlan, concrete: StandardMaterial3D) -> void:
	var x: float = (plan.lot_width * 0.5 - 1.5) * 0.5
	_add_box_with_collision(root, "SocialWalkwayBase", Vector3(1.15, 0.11, 2.90),
		Vector3(x, -0.045, -0.95), concrete)
	var angle: float = -atan(0.13 / 2.90)
	_add_rotated_box_with_collision(root, "SocialWalkwayRamp", Vector3(1.15, 0.06, 2.90),
		Vector3(x, 0.045, -0.95), Vector3(angle, 0.0, 0.0), concrete)

func _build_water_tank_and_laundry(root: Node3D, plan: HousePlan, concrete: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	# A laje da varanda termina em Y=2,84 m.
	var tank_x: float = plan.lot_width - 1.65
	var tank_z: float = 1.65
	_add_box(root, "WaterTankPlatform", Vector3(1.45, 0.12, 1.40), Vector3(tank_x, 2.90, tank_z), concrete)
	var tank_mesh := CylinderMesh.new()
	tank_mesh.top_radius = 0.62
	tank_mesh.bottom_radius = 0.49
	tank_mesh.height = 0.95
	tank_mesh.radial_segments = 32
	var tank_material := StandardMaterial3D.new()
	tank_material.albedo_color = Color(0.08, 0.24, 0.43, 1.0)
	tank_material.roughness = 0.58
	var tank := MeshInstance3D.new()
	tank.name = "BlueWaterTank"
	tank.mesh = tank_mesh
	tank.material_override = tank_material
	tank.position = Vector3(tank_x, 3.435, tank_z)
	root.add_child(tank)
	for band_y: float in [3.15, 3.68]:
		var band := MeshInstance3D.new()
		band.name = "WaterTankRib"
		var band_mesh := CylinderMesh.new()
		var radius: float = lerpf(0.49, 0.62, (band_y - 2.96) / 0.95) + 0.009
		band_mesh.top_radius = radius
		band_mesh.bottom_radius = radius
		band_mesh.height = 0.035
		band_mesh.radial_segments = 16
		band.mesh = band_mesh
		band.position = Vector3(tank_x, band_y, tank_z)
		band.material_override = tank_material
		root.add_child(band)
	var lid := MeshInstance3D.new()
	var lid_mesh := CylinderMesh.new()
	lid_mesh.top_radius = 0.58
	lid_mesh.bottom_radius = 0.64
	lid_mesh.height = 0.065
	lid_mesh.radial_segments = 32
	lid.mesh = lid_mesh
	lid.name = "WaterTankLid"
	lid.position = Vector3(tank_x, 3.9425, tank_z)
	lid.material_override = tank_material
	root.add_child(lid)
	_add_box(root, "WaterTankFlange", Vector3(0.10, 0.08, 0.10), Vector3(tank_x + 0.52, 3.06, tank_z), metal)
	_add_box(root, "WaterTankPipe", Vector3(0.035, 0.20, 0.035), Vector3(tank_x + 0.55, 2.97, tank_z), metal)
	var sink_x: float = 1.40
	var sink_z: float = 1.65
	_add_box_with_collision(root, "ConcreteLaundrySinkBody", Vector3(0.72, 0.67, 0.40),
		Vector3(sink_x, 0.475, sink_z), concrete)
	_add_box(root, "LaundryBasinBase", Vector3(0.90, 0.06, 0.50), Vector3(sink_x, 0.84, sink_z), concrete)
	for dx: float in [-0.425, 0.425]:
		_add_box(root, "LaundryBasinSide", Vector3(0.05, 0.15, 0.50), Vector3(sink_x + dx, 0.945, sink_z), concrete)
	for dz: float in [-0.225, 0.225]:
		_add_box(root, "LaundryBasinRim", Vector3(0.80, 0.15, 0.05), Vector3(sink_x, 0.945, sink_z + dz), concrete)
	_add_box(root, "LaundryTapStem", Vector3(0.028, 0.18, 0.028), Vector3(sink_x, 1.08, sink_z + 0.22), metal)
	_add_box(root, "LaundryTapSpout", Vector3(0.028, 0.028, 0.16), Vector3(sink_x, 1.16, sink_z + 0.15), metal)
	_add_box(root, "RainwaterDownpipe", Vector3(0.065, 2.85, 0.065),
		Vector3(plan.lot_width - 0.34, 1.325, 2.78), metal)
	_add_box(root, "VerandaGutter", Vector3(0.12, 0.055, 2.55),
		Vector3(plan.lot_width - 0.44, 2.78, 1.65), metal)
	_add_box(root, "DownpipeElbow", Vector3(0.22, 0.065, 0.065),
		Vector3(plan.lot_width - 0.39, 2.75, 2.78), metal)

func _add_box(root: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.position = position
	instance.material_override = material
	root.add_child(instance)
	return instance

func _add_box_with_collision(root: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> void:
	_add_rotated_box_with_collision(root, node_name, size, position, Vector3.ZERO, material)

func _add_rotated_box_with_collision(root: Node3D, node_name: String, size: Vector3, position: Vector3, rotation: Vector3, material: Material) -> void:
	var instance := _add_box(root, node_name, size, position, material)
	instance.rotation = rotation
	var body := StaticBody3D.new()
	body.name = "%sCollision" % node_name
	body.position = position
	body.rotation = rotation
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	root.add_child(body)

func _make_glass_diffuser() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.82, 0.48, 1.0)
	material.emission_enabled = true
	material.emission = Color(0.95, 0.58, 0.24, 1.0)
	material.emission_energy_multiplier = 0.35
	return material
