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
	_build_boundary_wall_caps_and_piers(root, plan, concrete_material)
	_build_house_plinths(root, plan, concrete_material)
	_build_veranda(root, plan, concrete_material, wood_material)
	_build_service_panels(root, metal_material, concrete_material)
	_build_facade_fixtures(root, plan, metal_material, concrete_material)
	_build_entry_approach(root, concrete_material)
	_build_front_yard_patches(root, soil_material)
	_build_water_tank_and_laundry(root, plan, concrete_material, wood_material)

func _build_boundary_wall_caps_and_piers(root: Node3D, plan: HousePlan, material: StandardMaterial3D) -> void:
	var pier_index: int = 0
	for wall: Dictionary in plan.boundary_walls:
		var x: float = float(wall.get("x", 0.0))
		var z: float = float(wall.get("z", 0.0))
		var width: float = float(wall.get("width", 1.0))
		var depth: float = float(wall.get("depth", 0.2))
		var height: float = float(wall.get("height", 2.2))
		_add_box(root, "WallCoping", Vector3(width + 0.06, 0.06, depth + 0.06), Vector3(x + width * 0.5, height + 0.03, z + depth * 0.5), material)
		var wall_type: String = str(wall.get("type", ""))
		var centers: Array[float] = []
		if wall_type == "front_wall":
			centers.append(0.14)
			centers.append(4.34)
			centers.append(7.66)
			centers.append(plan.lot_width - 0.14)
		elif width > depth:
			centers.append(x + 0.14)
			centers.append(x + width * 0.33)
			centers.append(x + width * 0.66)
			centers.append(x + width - 0.14)
		else:
			centers.append(z + 0.14)
			centers.append(z + depth * 0.33)
			centers.append(z + depth * 0.66)
			centers.append(z + depth - 0.14)
		for center: float in centers:
			var pillar_position: Vector3
			var pillar_size: Vector3
			if width > depth:
				pillar_position = Vector3(center, height * 0.5, z + depth * 0.5)
				pillar_size = Vector3(0.28, height, 0.28)
			else:
				pillar_position = Vector3(x + width * 0.5, height * 0.5, center)
				pillar_size = Vector3(0.28, height, 0.28)
			_add_box(root, "MasonryPier_%02d" % pier_index, pillar_size, pillar_position, material)
			pier_index += 1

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
			var z_position: float = 0.65 if z_index == 0 else 2.65
			var suffix: String = "%d_%d" % [x_index, z_index]
			_add_box_with_collision(root, "VerandaColumnBase_%s" % suffix, Vector3(0.30, 0.12, 0.30), Vector3(x_position, 0.20, z_position), concrete)
			_add_box_with_collision(root, "VerandaConcreteColumn_%s" % suffix, Vector3(0.20, 2.42, 0.20), Vector3(x_position, 1.47, z_position), concrete)
			_add_box(root, "VerandaColumnCapital_%s" % suffix, Vector3(0.28, 0.12, 0.28), Vector3(x_position, 2.73, z_position), concrete)

	for x_position: float in [2.0, 4.0, 6.0, 8.0, 10.0]:
		_add_box(root, "VerandaTimberRafter", Vector3(0.08, 0.13, 2.20), Vector3(x_position, 2.68, 1.55), wood)

func _build_service_panels(root: Node3D, metal: StandardMaterial3D, concrete: StandardMaterial3D) -> void:
	_add_box(root, "ElectricMeterHousing", Vector3(0.34, 0.48, 0.12), Vector3(2.10, 1.24, -0.055), concrete)
	_add_box(root, "ElectricMeterGlass", Vector3(0.23, 0.30, 0.012), Vector3(2.10, 1.25, -0.122), metal)
	_add_box(root, "ElectricConduit", Vector3(0.025, 1.15, 0.025), Vector3(2.30, 1.22, -0.055), metal)
	for y_position: float in [0.82, 1.25, 1.68]:
		_add_box(root, "ConduitClamp", Vector3(0.065, 0.035, 0.045), Vector3(2.30, y_position, -0.075), metal)
	_add_box(root, "MailboxHousing", Vector3(0.34, 0.26, 0.11), Vector3(9.55, 1.28, -0.055), metal)
	_add_box(root, "MailboxSlot", Vector3(0.22, 0.018, 0.012), Vector3(9.55, 1.32, -0.116), concrete)
	_add_box(root, "IntercomHousing", Vector3(0.12, 0.22, 0.07), Vector3(9.82, 1.22, -0.055), concrete)
	_add_box(root, "IntercomButton", Vector3(0.035, 0.035, 0.012), Vector3(9.82, 1.26, -0.098), metal)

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

func _build_water_tank_and_laundry(root: Node3D, plan: HousePlan, concrete: StandardMaterial3D, wood: StandardMaterial3D) -> void:
	_add_box(root, "WaterTankPlatform", Vector3(1.55, 0.12, 1.45), Vector3(plan.lot_width - 2.0, plan.floor_height + 1.48, plan.lot_depth - 1.7), concrete)
	var tank_mesh := CylinderMesh.new()
	tank_mesh.top_radius = 0.62
	tank_mesh.bottom_radius = 0.62
	tank_mesh.height = 1.15
	tank_mesh.radial_segments = 16
	var tank_material := StandardMaterial3D.new()
	tank_material.albedo_color = Color(0.08, 0.24, 0.43, 1.0)
	tank_material.roughness = 0.58
	var tank := MeshInstance3D.new()
	tank.name = "BlueWaterTank"
	tank.mesh = tank_mesh
	tank.material_override = tank_material
	tank.position = Vector3(plan.lot_width - 2.0, plan.floor_height + 2.12, plan.lot_depth - 1.7)
	root.add_child(tank)
	for band_y: float in [plan.floor_height + 1.75, plan.floor_height + 2.42]:
		var band := MeshInstance3D.new()
		band.name = "WaterTankRib"
		var band_mesh := CylinderMesh.new()
		band_mesh.top_radius = 0.625
		band_mesh.bottom_radius = 0.625
		band_mesh.height = 0.035
		band_mesh.radial_segments = 16
		band.mesh = band_mesh
		band.position = Vector3(plan.lot_width - 2.0, band_y, plan.lot_depth - 1.7)
		band.material_override = tank_material
		root.add_child(band)
	_add_box(root, "ConcreteLaundrySinkBody", Vector3(0.90, 0.82, 0.48), Vector3(plan.lot_width - 1.80, 0.53, plan.lot_depth - 3.0), concrete)
	_add_box(root, "LaundrySinkBasin", Vector3(0.64, 0.06, 0.34), Vector3(plan.lot_width - 1.80, 0.96, plan.lot_depth - 3.0), wood)
	_add_box(root, "LaundrySinkTap", Vector3(0.045, 0.24, 0.045), Vector3(plan.lot_width - 2.15, 1.10, plan.lot_depth - 2.76), wood)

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
