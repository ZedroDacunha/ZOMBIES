## HouseMeshBuilder — converte um HousePlan em Node3D com geometria 3D.
##
## Separa claramente:
## - Casca estática (pisos, paredes, muros, laje/teto): meshes + colisões
##   simples (BoxShape3D) em StaticBody3D.
## - Elementos interativos independentes: portas, portões, janelas —
##   Node3D com seu próprio corpo/colisão, posicionados para dobradiça.
## - Âncoras lógicas: Marker3D apenas (sem geometria, só referência).
##
## Material PBR simples (albedo/roughness) para visual realista. A
## estética brasileira (muro desgastado, azulejo, laje) é aplicada via
## material base — refinamento de texturas virá com assets posteriores.
##
## A visualização é separada da simulação: este módulo consome o
## HousePlan (dados) e produz a apresentação. Não altera o plano.
class_name HouseMeshBuilder
extends Resource

## Matéria base para paredes (reboco/pintura desgastada).
var wall_material: StandardMaterial3D

## Matéria base para piso (cerâmica/lajota).
var floor_material: StandardMaterial3D

## Matéria base para telhado/laje.
var roof_material: StandardMaterial3D

## Matéria base para vidro das janelas (quebrável).
var glass_material: StandardMaterial3D

## Matéria base para elementos metálicos (portão, grade, guarda-corpo).
var metal_material: StandardMaterial3D

## Inicializa os materiais PBR com valores base.
func _init() -> void:
	_ensure_materials()

## Garante que os materiais estão criados.
func _ensure_materials() -> void:
	if wall_material == null:
		wall_material = StandardMaterial3D.new()
		wall_material.albedo_color = Color(0.82, 0.78, 0.72)  # reboco branco-encru
		wall_material.roughness = 0.95
	if floor_material == null:
		floor_material = StandardMaterial3D.new()
		floor_material.albedo_color = Color(0.6, 0.55, 0.5)  # cerâmica clara
		floor_material.roughness = 0.6
	if roof_material == null:
		roof_material = StandardMaterial3D.new()
		roof_material.albedo_color = Color(0.35, 0.25, 0.2)  # telha cerâmica
		roof_material.roughness = 0.8
	if glass_material == null:
		glass_material = StandardMaterial3D.new()
		glass_material.albedo_color = Color(0.6, 0.8, 0.9, 0.4)
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.roughness = 0.1
	if metal_material == null:
		metal_material = StandardMaterial3D.new()
		metal_material.albedo_color = Color(0.3, 0.3, 0.32)
		metal_material.metallic = 0.9
		metal_material.roughness = 0.4

## Constroi a cena 3D completa (Node3D) a partir do plano.
## Retorna um Node3D com casca estática, elementos interativos e
## âncoras. O nó raiz tem posição (0,0,0) = pivô na entrada frontal.
func build(plan: HousePlan) -> Node3D:
	_ensure_materials()
	var root := Node3D.new()
	root.name = "House_%s" % plan.building_uuid

	# Casca estática: pisos, muros, paredes, teto
	_build_floors(root, plan)
	_build_boundary_walls(root, plan)
	_build_interior_walls(root, plan)
	_build_roof(root, plan)

	# Elementos interativos
	_build_doors(root, plan)
	_build_windows(root, plan)
	_build_interactive_elements(root, plan)

	# Âncoras lógicas
	_build_anchors(root, plan)

	return root

## Constroi os pisos de cada cômodo (BoxMesh plano no chão).
func _build_floors(root: Node3D, plan: HousePlan) -> void:
	for room in plan.rooms:
		var w: float = room.get("width")
		var d: float = room.get("depth")
		var x: float = room.get("x") + w / 2.0
		var z: float = room.get("z") + d / 2.0
		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(w, 0.02, d)
		mesh_inst.mesh = box
		mesh_inst.position = Vector3(x, -0.01, z)
		mesh_inst.material_override = floor_material
		root.add_child(mesh_inst)

## Constroi os muros externos com colisão.
func _build_boundary_walls(root: Node3D, plan: HousePlan) -> void:
	for wall in plan.boundary_walls:
		_build_wall_box(root, wall, plan, wall_material)

## Constroi as paredes internas (sem aberturas, para a casca estática).
## Portas/janetas são elementos interativos separados que sobrepõem.
func _build_interior_walls(root: Node3D, plan: HousePlan) -> void:
	for wall in plan.interior_walls:
		_build_wall_box(root, wall, plan, wall_material)

## Constrói um único bloco de parede (BoxMesh + StaticBody3D).
## wall: dicionário com x, z, width, depth, height.
func _build_wall_box(root: Node3D, wall: Dictionary, plan: HousePlan, mat: StandardMaterial3D) -> void:
	var w: float = wall.get("width")
	var d: float = wall.get("depth")
	var h: float = wall.get("height")
	var x: float = wall.get("x") + w / 2.0
	var z: float = wall.get("z") + d / 2.0
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(w, h, d)
	mesh_inst.mesh = box
	mesh_inst.position = Vector3(x, h / 2.0, z)
	mesh_inst.material_override = mat
	root.add_child(mesh_inst)

	# Colisão estática limpa
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, h, d)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(x, h / 2.0, z)
	body.add_child(col)
	root.add_child(body)

## Constroi o telhado/laje (BoxMesh cobrindo a área construída).
func _build_roof(root: Node3D, plan: HousePlan) -> void:
	var roof_h: float = plan.floor_height + 0.1
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(plan.lot_width, 0.1, plan.lot_depth)
	mesh_inst.mesh = box
	mesh_inst.position = Vector3(plan.lot_width / 2.0, roof_h, plan.lot_depth / 2.0)
	mesh_inst.material_override = roof_material
	root.add_child(mesh_inst)

## Constroi portas como elementos interativos (corpo + colisão).
## Cada porta é um Node3D independente com pivot lateral para dobradiça.
func _build_doors(root: Node3D, plan: HousePlan) -> void:
	for door in plan.doors:
		var w: float = door.get("width")
		var h: float = door.get("height")
		var x: float = door.get("x")
		var z: float = door.get("z")
		var door_node := Node3D.new()
		door_node.name = "Door_%s" % door.get("uuid")
		# Pivô lateral (dobradiça) — a porta gira a partir da borda
		var off: float = w / 2.0
		var axis: int = door.get("axis")
		if axis == 1:
			door_node.position = Vector3(x, h / 2.0, z - off)
		else:
			door_node.position = Vector3(x - off, h / 2.0, z)

		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(w, h, 0.05)
		mesh_inst.mesh = box
		mesh_inst.material_override = wall_material
		door_node.add_child(mesh_inst)

		# Colisão da porta (fina, para bloquear passagem quando fechada)
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(w, h, 0.05)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3.ZERO
		body.add_child(col)
		door_node.add_child(body)
		root.add_child(door_node)

## Constroi janelas (estrutura + vidro quebrável).
func _build_windows(root: Node3D, plan: HousePlan) -> void:
	for win in plan.windows:
		var w: float = win.get("width")
		var h: float = win.get("height")
		var x: float = win.get("x")
		var z: float = win.get("z")
		var win_node := Node3D.new()
		win_node.name = "Window_%s" % win.get("uuid")
		win_node.position = Vector3(x, h / 2.0, z)

		# Vidraça (quebrável) — caixa fina
		var glass := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(w, h, 0.02)
		glass.mesh = box
		glass.material_override = glass_material
		win_node.add_child(glass)

		# Grade de proteção (metálica, separada da parede)
		var frame := MeshInstance3D.new()
		var frame_box := BoxMesh.new()
		frame_box.size = Vector3(w + 0.1, h + 0.1, 0.03)
		frame.mesh = frame_box
		frame.material_override = metal_material
		frame.position.z = -0.02
		win_node.add_child(frame)

		root.add_child(win_node)

## Constroi elementos interativos (portão, guarda-corpo, interruptores).
func _build_interactive_elements(root: Node3D, plan: HousePlan) -> void:
	for elem in plan.interactive_elements:
		var x: float = elem.get("x")
		var z: float = elem.get("z")
		var elem_node := Node3D.new()
		elem_node.name = "Elem_%s" % elem.get("uuid")
		elem_node.position = Vector3(x, 0.0, z)
		var elem_type: String = elem.get("type")
		if elem_type == "portao":
			_build_portao(elem_node, elem)
		elif elem_type == "guarda_corpo":
			_build_guarda_corpo(elem_node, elem)
		elif elem_type == "switch":
			# Interruptor: Marker3D só (representação lógica)
			var marker := Marker3D.new()
			marker.position = Vector3.ZERO
			elem_node.add_child(marker)
		root.add_child(elem_node)

## Constrói um portão de ferro (caixa metálica).
func _build_portao(node: Node3D, elem: Dictionary) -> void:
	var w: float = elem.get("params", {}).get("width", 3.0)
	var h: float = elem.get("params", {}).get("height", 2.0)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(w, h, 0.04)
	mesh.mesh = box
	mesh.material_override = metal_material
	mesh.position.y = h / 2.0
	node.add_child(mesh)

## Constrói um guarda-corpo de ferro (faixa metálica).
func _build_guarda_corpo(node: Node3D, elem: Dictionary) -> void:
	var w: float = elem.get("params", {}).get("width", 3.0)
	var h: float = elem.get("params", {}).get("height", 1.0)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(w, h, 0.03)
	mesh.mesh = box
	mesh.material_override = metal_material
	mesh.position.y = h / 2.0
	node.add_child(mesh)

## Constrói as âncoras lógicas como Marker3D (referências sem geometria).
func _build_anchors(root: Node3D, plan: HousePlan) -> void:
	for anchor in plan.anchors:
		var x: float = anchor.get("x")
		var z: float = anchor.get("z")
		var marker := Marker3D.new()
		marker.name = "Anchor_%s" % anchor.get("uuid")
		marker.position = Vector3(x, 0.0, z)
		marker.set_meta("anchor_type", anchor.get("type"))
		marker.set_meta("anchor_params", anchor.get("params", {}))
		root.add_child(marker)
