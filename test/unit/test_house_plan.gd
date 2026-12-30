## Testes do HousePlan, HousePlanBuilder e HouseMeshBuilder.
##
## Validação das regras métricas do prompt:
## - Escala 1:1 (1 unidade = 1m)
## - Pé-direito 2.80–3.00 m
## - Espessura paredes 0.15 (interna) / 0.20 (externa)
## - Vãos de porta 0.90×2.10 (internas/entrada), 0.80×2.10 (banheiro)
## - Corredores mínimos 1.10 m
## - Determinismo por seed
## - Separação Estado/Visual
extends "res://addons/gut/test.gd"

var builder: HousePlanBuilder
var generated_scenes: Array[Node3D] = []

func before_each() -> void:
	builder = HousePlanBuilder.new()

func after_each() -> void:
	for generated_scene in generated_scenes:
		if is_instance_valid(generated_scene):
			remove_child(generated_scene)
			generated_scene.free()
	generated_scenes.clear()
	builder = null

func _build_terrea(seed: int = 42, uuid: String = "house-uuid-1", lot_width: float = 12.0, lot_depth: float = 14.0) -> HousePlan:
	return builder.build_casa_terrea(seed, uuid, lot_width, lot_depth)

func test_build_casa_terrea_returns_house_plan() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan is HousePlan)
	assert_false(plan.is_empty())

func test_plan_sets_typology_and_seed() -> void:
	var plan: HousePlan = _build_terrea(100, "uuid-x")
	assert_eq(plan.typology, HousePlan.Typology.CASA_TERREA)
	assert_eq(plan.seed, 100)
	assert_eq(plan.building_uuid, "uuid-x")

func test_floor_height_in_range() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.floor_height >= 2.80)
	assert_true(plan.floor_height <= 3.00)

func test_wall_thickness_values() -> void:
	var plan: HousePlan = _build_terrea()
	assert_eq(plan.inner_wall_thickness, 0.15)
	assert_eq(plan.outer_wall_thickness, 0.20)

func test_scale_is_1to1() -> void:
	# lot_width/depth em metros — 1 unidade = 1m
	var plan: HousePlan = _build_terrea(42, "u", 12.0, 14.0)
	assert_eq(plan.lot_width, 12.0)
	assert_eq(plan.lot_depth, 14.0)

func test_boundary_walls_present() -> void:
	var plan: HousePlan = _build_terrea()
	assert_eq(plan.boundary_wall_count(), 4)  # front, esq, dir, back

func test_boundary_walls_have_uuids() -> void:
	var plan: HousePlan = _build_terrea()
	for wall in plan.boundary_walls:
		assert_true(wall.has("uuid"))
		assert_false(wall.get("uuid").is_empty())

func test_rooms_have_uuids_and_dimensions() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.room_count() >= 4)
	for room in plan.rooms:
		assert_true(room.has("uuid"))
		assert_true(room.get("width") > 0.0)
		assert_true(room.get("depth") > 0.0)

func test_room_names_brazilian_typology() -> void:
	var plan: HousePlan = _build_terrea()
	var names: PackedStringArray = []
	for room in plan.rooms:
		names.append(room.get("name"))
	assert_true(names.has("sala"))
	assert_true(names.has("cozinha"))
	assert_true(names.has("quarto_1"))

func test_doors_have_required_keys() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.door_count() >= 3)
	for door in plan.doors:
		assert_true(door.has("uuid"))
		assert_true(door.has("width"))
		assert_true(door.has("height"))
		assert_true(door.has("axis"))

func test_entrance_door_van_dimensions() -> void:
	# Vão de porta de entrada/internas: 0.90 × 2.10
	var plan: HousePlan = _build_terrea()
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	assert_eq(entrance.get("width"), 0.90)
	assert_eq(entrance.get("height"), 2.10)

func test_bathroom_door_van_dimensions() -> void:
	# Banheiro: 0.80 × 2.10
	var plan: HousePlan = _build_terrea()
	# Procura porta de interior com width 0.80 (banheiro)
	var found: bool = false
	for door in plan.doors:
		if door.get("width") == 0.80 and door.get("height") == 2.10:
			found = true
			break
	assert_true(found)

func test_interior_door_van_is_passable() -> void:
	# Vão de porta interna 0.90 ≥ 0.90, permitindo passagem
	var plan: HousePlan = _build_terrea()
	for door in plan.doors:
		if door.get("type") == "interior":
			assert_true(door.get("width") >= 0.80)

func test_windows_have_uuids_and_glass_breakable() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.window_count() >= 3)
	for win in plan.windows:
		assert_true(win.has("uuid"))
		assert_true(win.get("glass_breakable") == true)

func test_interactive_elements_present() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.interactive_count() >= 2)  # portão + interruptor

func test_anchors_present() -> void:
	var plan: HousePlan = _build_terrea()
	assert_true(plan.anchor_count() >= 2)

func test_deterministic_same_seed_same_plan() -> void:
	var p1: HousePlan = builder.build_casa_terrea(99, "u1", 12.0, 14.0)
	var p2: HousePlan = builder.build_casa_terrea(99, "u1", 12.0, 14.0)
	assert_eq(p1.rooms, p2.rooms)
	assert_eq(p1.doors, p2.doors)
	assert_eq(p1.windows, p2.windows)
	assert_eq(p1.boundary_walls, p2.boundary_walls)

func test_deterministic_uuids_stable() -> void:
	var p1: HousePlan = builder.build_casa_terrea(7, "u1", 12.0, 14.0)
	var p2: HousePlan = builder.build_casa_terrea(7, "u1", 12.0, 14.0)
	# UUIDs devem ser idênticos (derivados de seed)
	assert_eq(p1.rooms[0].get("uuid"), p2.rooms[0].get("uuid"))
	assert_eq(p1.doors[0].get("uuid"), p2.doors[0].get("uuid"))

func test_different_seeds_produce_different_layout() -> void:
	var p1: HousePlan = builder.build_casa_terrea(1, "u1", 12.0, 14.0)
	var p2: HousePlan = builder.build_casa_terrea(2, "u1", 12.0, 14.0)
	var same_rooms: bool = (p1.rooms == p2.rooms)
	assert_false(same_rooms)

func test_sobrado_layout_has_two_floors() -> void:
	var plan: HousePlan = builder.build_sobrado(42, "sob-1", 10.0, 12.0)
	assert_eq(plan.typology, HousePlan.Typology.SOBRADO_2_ANDARES)
	# Há cômodos em floor_level 0 (térreo) e floor_level > 0 (superior)
	var has_upper: bool = false
	for room in plan.rooms:
		if room.get("floor_level") > 0.0:
			has_upper = true
			break
	assert_true(has_upper)

func test_sobrado_has_garage_and_sacada() -> void:
	var plan: HousePlan = builder.build_sobrado(42, "sob-1", 10.0, 12.0)
	var names: PackedStringArray = []
	for room in plan.rooms:
		names.append(room.get("name"))
	assert_true(names.has("garagem"))
	assert_true(names.has("sacada"))

func test_get_room_by_name() -> void:
	var plan: HousePlan = _build_terrea()
	var sala: Variant = plan.get_room_by_name("sala")
	assert_true(typeof(sala) == TYPE_DICTIONARY)
	assert_eq(sala.get("name"), "sala")

func test_reset_clears_plan() -> void:
	var plan: HousePlan = _build_terrea()
	plan.reset()
	assert_true(plan.is_empty())
	assert_eq(plan.room_count(), 0)
	assert_eq(plan.door_count(), 0)

func test_mesh_builder_builds_node3d() -> void:
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	assert_true(scene is Node3D)
	assert_false(scene.get_children().is_empty())

func test_mesh_builder_scene_has_walls_and_doors() -> void:
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var has_wall: bool = false
	var has_door: bool = false
	for child in scene.get_children():
		if child is Node3D and child.name.begins_with("Door_"):
			has_door = true
		if child is StaticBody3D:
			has_wall = true
	assert_true(has_wall)
	assert_true(has_door)

func test_mesh_builder_anchors_are_markers() -> void:
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var has_marker: bool = false
	for child in scene.get_children():
		if child is Marker3D and child.name.begins_with("Anchor_"):
			has_marker = true
			break
	assert_true(has_marker)

func test_mesh_builder_does_not_mutate_plan() -> void:
	var plan: HousePlan = _build_terrea()
	var rooms_before: int = plan.room_count()
	var mesh_builder := HouseMeshBuilder.new()
	mesh_builder.build(plan)
	assert_eq(plan.room_count(), rooms_before)  # plano não alterado

func test_mesh_builder_floors_not_z_fighting() -> void:
	# Pisos erguidos acima do solo (Y>0) — não conflitam com o terreno (Y=0).
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var has_elevated_floor: bool = false
	for child in scene.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var box: BoxMesh = child.mesh as BoxMesh
			if box.size.y <= 0.05 and child.position.y > 0.0:
				has_elevated_floor = true
				break
	assert_true(has_elevated_floor)

func test_mesh_builder_doors_have_frame_elements() -> void:
	# Cada porta tem estrutura fixa de fachada: verga (acima) + batentes.
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	# Verga: boxes com altura pequena (<=0.2) e espessura fina em Z.
	var verga_count: int = 0
	for child in scene.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var box: BoxMesh = child.mesh as BoxMesh
			if box.size.y <= 0.2 and box.size.z <= 0.1:
				verga_count += 1
	# Verga para cada porta + cada janela.
	assert_true(verga_count >= plan.door_count() + plan.window_count())

func test_mesh_builder_doors_have_batentes() -> void:
	# Batentes: guides laterais finos (espessura <=0.1 em X) verticais.
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var batente_count: int = 0
	for child in scene.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var box: BoxMesh = child.mesh as BoxMesh
			if box.size.x <= 0.1 and box.size.z <= 0.1 and box.size.y > 1.0:
				batente_count += 1
	# 2 batentes por porta + 2 por janela.
	assert_true(batente_count >= (plan.door_count() + plan.window_count()) * 2)

func test_mesh_builder_windows_have_frame_elements() -> void:
	# Janelas também têm verga + batentes (estrutura de fachada fixa).
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	# Batentes de janela: altura ~1.4, espessura pequena, material wall.
	var has_window_batente: bool = false
	for child in scene.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var box: BoxMesh = child.mesh as BoxMesh
			if box.size.y >= 1.3 and box.size.y <= 1.5 and box.size.x <= 0.1:
				has_window_batente = true
				break
	assert_true(has_window_batente)

func test_mesh_builder_roof_seal_with_parapet() -> void:
	# A laje veda: slab + parapeito (bordas verticais) acima do teto.
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var roof_top: float = plan.floor_height + 0.1
	# Parapeito: boxes verticais (size.y == 0.15) posicionados acima do slab.
	var parapet_count: int = 0
	for child in scene.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var box: BoxMesh = child.mesh as BoxMesh
			if is_equal_approx(box.size.y, 0.15) and child.position.y > roof_top:
				parapet_count += 1
	# 4 bordas (frontal, posterior, esquerda, direita).
	assert_eq(parapet_count, 4)

func test_mesh_builder_roof_covers_lot_area() -> void:
	# Slab da laje cobre a área do lote (largura/profundidade do plano).
	var plan: HousePlan = _build_terrea(42, "u", 12.0, 14.0)
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var slab_found: bool = false
	for child in scene.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var box: BoxMesh = child.mesh as BoxMesh
			if is_equal_approx(box.size.x, 12.0) and is_equal_approx(box.size.z, 14.0):
				slab_found = true
				break
	assert_true(slab_found)

func test_mesh_builder_door_frame_above_door() -> void:
	# A verga fica acima da porta (posição Y > altura da porta).
	var plan: HousePlan = _build_terrea()
	var mesh_builder := HouseMeshBuilder.new()
	var scene: Node3D = mesh_builder.build(plan)
	add_child(scene)
	generated_scenes.append(scene)
	var entrance: Dictionary = plan.doors_of_type("entrance")[0]
	var door_h: float = entrance.get("height")
	var has_verga_above: bool = false
	for child in scene.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var box: BoxMesh = child.mesh as BoxMesh
			# Verga: altura pequena, posicionada acima da porta (Y > door_h).
			if box.size.y <= 0.2 and child.position.y > door_h:
				has_verga_above = true
				break
	assert_true(has_verga_above)
