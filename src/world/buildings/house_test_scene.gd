## HouseTestScene — cena de teste jogável da casa procedural.
##
## Monta uma casa procedural completa (via HouseSystem + HouseMeshBuilder)
## com um jogador 3D (CharacterBody3D + colisão) e câmera 1ª/3ª pessoa
## (via CameraRig). Serve para validar escala real 1:1, passagem por
## portas (vãos) e comportamento da câmera 3ª pessoa sem travar.
##
## Esta cena é a validação prática do item 5 (casa procedural) —
## integra todos os sistemas da Fase 1 em um ambiente jogável.
##
## Controles:
## - Move: WASD / setas (envia MoveCommand no CommandBus)
## - Alterna câmera: tecla C
class_name HouseTestScene
extends Node3D

## HouseSystem que orquestra a casa.
var house_system: HouseSystem

## PlayerSystem que opera o jogador.
var player_system: PlayerSystem

## CameraRig que calcula a posição da câmera.
var camera_rig: CameraRig

## Nó da casa procedural (Node3D gerado pelo HouseMeshBuilder).
var house_node: Node3D

## Corpo 3D do jogador (visual + colisão).
var player_body: CharacterBody3D

## Câmera 3D.
var cam: Camera3D

## Estado da casa gerada.
var house_state: HouseState

## Semente da casa.
@export var house_seed: int = 42

## ID do edifício.
@export var building_id: String = "casa_fronteiriça_01"

## Posição inicial do jogador (no plano XZ, em metros).
@export var player_start: Vector2 = Vector2(6.0, 7.0)

## Sensitividade do mouse-look (radianos por pixel de deslocamento).
const MOUSE_SENSITIVITY: float = 0.0025

## Limite de pitch (radianos): 1ª pessoa (±85°) e 3ª pessoa (±75°).
const MAX_PITCH_FIRST: float = 85.0 * PI / 180.0
const MAX_PITCH_THIRD: float = 75.0 * PI / 180.0

## Suavidade da rotação do corpo na direção do movimento (1/s).
## Quanto maior, mais rápido o corpo vira para onde se move.
const BODY_ROTATION_SMOOTH: float = 10.0

## Orientação da câmera controlada exclusivamente pelo mouse (não pelo WASD).
## yaw = ângulo de olhar no plano XZ; pitch = inclinação vertical.
var yaw: float = 0.0
var pitch: float = 0.0

## True se o mouse está capturado (mouse-look ativo). Sincronizado com
## Input.get_mouse_mode() a cada tick e atualizado pelo clique esquerdo.
var _mouse_captured: bool = false

## Yaw atual do corpo visual (rotação suave na direção do movimento).
## Diferente do yaw da câmera (controlado pelo mouse): o corpo vira para
## onde se move, mas a câmera permanece no yaw do mouse.
var _body_rotation: float = 0.0

## Inicializa a cena: monta ambiente, casa, jogador e câmera.
func _ready() -> void:
	_setup_environment()
	_setup_systems()
	_build_house()
	_build_player()
	_build_camera()
	_setup_input()
	_build_hud()

## Monta o ambiente 3D (céu + iluminação + chão) programaticamente.
## Mais confiável que depender do default_env.tres no web export.
func _setup_environment() -> void:
	# Ambiente: céu azul claro
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.25, 0.5, 0.85)
	sky_material.sky_horizon_color = Color(0.7, 0.82, 0.92)
	sky_material.ground_bottom_color = Color(0.18, 0.22, 0.16)
	sky_material.ground_horizon_color = Color(0.55, 0.62, 0.48)
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Iluminação: luz solar direcional
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-45.0), deg_to_rad(30.0), 0.0)
	sun.light_energy = 1.2
	add_child(sun)

	# Luz ambiente é configurada no Environment (não existe nó AmbientLight3D).
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.74, 0.78)
	env.ambient_light_energy = 0.55

	# Chão: PlaneMesh já é horizontal no plano XZ por padrão.
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100.0, 100.0)
	ground.mesh = plane
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.3, 0.45, 0.25)  # verde gramado
	gmat.roughness = 0.9
	ground.material_override = gmat
	add_child(ground)

## Cria e configura os sistemas (HouseSystem, PlayerSystem, CameraRig).
func _setup_systems() -> void:
	# Barramentos
	var event_bus := EventBus.new()
	var command_bus := CommandBus.new()
	var uuid_manager := UuidManager.new()
	uuid_manager.set_seed(house_seed)
	var chunk_persistence := ChunkPersistence.new()
	chunk_persistence.save_dir = "user://test_house_scene"

	# HouseSystem com casa procedural
	house_system = HouseSystem.new()
	house_system.setup(
		chunk_persistence,
		uuid_manager,
		HousePlanBuilder.new(),
		HouseMeshBuilder.new(),
		InteriorGenerator.new(),
	)

	# PlayerSystem
	player_system = PlayerSystem.new()
	player_system.event_bus = event_bus
	player_system.command_bus = command_bus
	player_system.setup()
	# Posiciona o jogador no início
	player_system.player_state.position = player_start

	# CameraRig
	camera_rig = CameraRig.new()
	camera_rig.mode = CameraRig.Mode.THIRD_PERSON
	# Orientação inicial padrão (yaw=0 → olhando +X); o mouse ajusta a partir daí.
	yaw = 0.0
	pitch = 0.0
	# Inicializa a posição da câmera no alvo do 3ª pessoa (evita lerp do origin no 1º tick).
	camera_rig.camera_position = camera_rig.compute_camera_position(player_start, yaw)

	# Armazena para acesso dos métodos
	_event_bus = event_bus
	_command_bus = command_bus

## Cria a casa procedural e adiciona à cena.
func _build_house() -> void:
	var descriptor := HouseDescriptor.new()
	descriptor.building_id = building_id
	descriptor.chunk_id = "chunk_%s" % building_id
	descriptor.seed = house_seed
	descriptor.typology = InteriorGenerator.Typology.CASA_MURADA
	descriptor.lot_width = 12.0
	descriptor.lot_depth = 14.0

	house_state = house_system.create_house(descriptor)
	if house_state == null:
		push_error("HouseTestScene: falha ao criar casa")
		return
	house_node = house_state.scene as Node3D
	if house_node != null:
		add_child(house_node)

## Cria o corpo 3D do jogador (visual + colisão).
func _build_player() -> void:
	player_body = CharacterBody3D.new()
	# Visual: caixa simples representando o corpo
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 1.7, 0.5)
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.5, 0.9)
	mesh.material_override = mat
	mesh.position.y = 0.85  # centro da caixa
	player_body.add_child(mesh)

	# Colisão do jogador
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	col.shape = shape
	col.position.y = 0.85
	player_body.add_child(col)

	# Posiciona no início (plano XZ → Vector3)
	player_body.position = Vector3(player_start.x, 0.0, player_start.y)
	add_child(player_body)

## Cria a câmera 3D e a positiona via CameraRig.
func _build_camera() -> void:
	cam = Camera3D.new()
	cam.position = Vector3(player_start.x, 2.0, player_start.y + 4.0)
	cam.fov = 70.0
	add_child(cam)
	cam.make_current()

## Cria o HUD minimalista (Label de status) em CanvasLayer.
## Serve como indicador visual de que a cena está rodando, mesmo
## que o 3D tenha problemas de render no web export.
func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var label := Label.new()
	label.text = "ZOMBIES - Clique: mouse-look | WASD mover | C troca câmera"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# HouseTestScene é Node3D e não possui size; posiciona o HUD com margem fixa.
	label.position = Vector2(16.0, 20.0)
	label.add_theme_font_size_override("font_size", 20)
	canvas.add_child(label)

## Configura o input (movimento WASD + alternância de câmera).
## Em Godot 4, Input é um singleton; o mapeamento de ações é feito
## via InputMap (definido em project.godot ou em tempo de execução).
func _setup_input() -> void:
	# Garante que as ações de movimento existem no InputMap
	var actions: Array = ["move_forward", "move_backward", "move_left", "move_right", "toggle_camera"]
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	# Mapeia teclas (se não já mapeadas no project.godot)
	if not InputMap.action_has_event("move_forward", InputEventKey.new()):
		_map_key("move_forward", KEY_W)
	if not InputMap.action_has_event("move_backward", InputEventKey.new()):
		_map_key("move_backward", KEY_S)
	if not InputMap.action_has_event("move_left", InputEventKey.new()):
		_map_key("move_left", KEY_A)
	if not InputMap.action_has_event("move_right", InputEventKey.new()):
		_map_key("move_right", KEY_D)
	if not InputMap.action_has_event("toggle_camera", InputEventKey.new()):
		_map_key("toggle_camera", KEY_C)

## Mapeia uma tecla para uma ação no InputMap.
func _map_key(action: String, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	InputMap.action_add_event(action, ev)

## Processa input e atualiza jogador + câmera a cada tick.
##
## O yaw/pitch da câmera são controlados exclusivamente pelo mouse. O WASD
## apenas move o jogador na direção relativa ao olhar (yaw). A rotação do
## corpo visual segue o yaw do mouse, nunca a direção de movimento.
func _process(delta: float) -> void:
	if player_system == null or camera_rig == null:
		return
	# Sincroniza o flag de captura do mouse com o Input (Exc/clique externo).
	_mouse_captured = Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	# Atualiza o PlayerSystem primeiro: define _simulation_delta e processa fome/sede.
	player_system.update(delta)
	# Movimento: monta direção do input no espaço do jogador (W = frente -Z, D = direita +X).
	var dir := Vector2.ZERO
	if Input.is_action_pressed("move_forward"):
		dir.y -= 1.0
	if Input.is_action_pressed("move_backward"):
		dir.y += 1.0
	if Input.is_action_pressed("move_left"):
		dir.x -= 1.0
	if Input.is_action_pressed("move_right"):
		dir.x += 1.0
	var moving: bool = dir.length() > 0.0
	if moving:
		dir = dir.normalized()
	# Rotaciona a direção do input para o espaço mundial usando o yaw do mouse.
	var world_dir: Vector2 = Vector2.ZERO
	if moving:
		world_dir = _world_move_direction(dir)
	# Dispatch do comando a cada tick (mesmo parado, para desacelerar suavemente).
	var cmd := MoveCommand.new()
	cmd.direction = world_dir
	cmd.intensity = 1.0 if moving else 0.0
	_command_bus.dispatch("move", cmd)
	# Rotação do corpo: vira suavemente para a direção do movimento (moving)
	# ou volta ao yaw do mouse (parado). A câmera permanece no yaw do mouse.
	_update_body_rotation(moving, world_dir, delta)
	# Atualiza o corpo 3D com a posição do jogador e rotação alinhada ao corpo.
	player_body.position.x = player_system.player_state.position.x
	player_body.position.z = player_system.player_state.position.y
	player_body.rotation.y = _body_yaw(_body_rotation)
	# Atualiza a câmera via CameraRig (orientada pelo yaw do mouse).
	var cam_pos := camera_rig.update_camera(
		player_system.player_state.position,
		yaw,
		delta,
	)
	if camera_rig.is_third_person():
		# 3ª pessoa: atrás e acima do corpo, olhando para o peito do jogador.
		cam.position.x = cam_pos.x
		cam.position.z = cam_pos.y
		cam.position.y = camera_rig.third_person_height
		cam.look_at(Vector3(player_body.position.x, 1.0, player_body.position.z))
	else:
		# 1ª pessoa: câmera nos olhos, olhando na direção do olhar (yaw + pitch).
		cam.position.x = player_body.position.x
		cam.position.z = player_body.position.z
		cam.position.y = camera_rig.eye_height
		cam.look_at(cam.position + _look_direction(yaw, pitch))

## Converte a rotação de simulação (atan2(dir.y, dir.x)) para o yaw visual
## do Node3D, alinhando o -Z do corpo à direção de olhar.
func _body_yaw(sim_rotation: float) -> float:
	return atan2(-cos(sim_rotation), -sin(sim_rotation))

## Interpola dois ângulos no menor caminho (evitando voltas longas por PI).
## Retorna um valor entre from e to, aproximando-se com o fator t.
func _lerp_angle(from: float, to: float, t: float) -> float:
	var diff := atan2(sin(to - from), cos(to - from))
	return from + diff * t

## Atualiza a rotação do corpo visual com suavidade.
## Quando em movimento, o corpo vira para a direção do movimento; quando
## parado, volta ao yaw do mouse. A câmera permanece no yaw do mouse
## (yaw/pitch controlados exclusivamente pelo mouse).
func _update_body_rotation(moving: bool, world_dir: Vector2, delta: float) -> void:
	if moving:
		var move_yaw: float = atan2(world_dir.y, world_dir.x)
		_body_rotation = _lerp_angle(_body_rotation, move_yaw, minf(BODY_ROTATION_SMOOTH * delta, 1.0))
	else:
		_body_rotation = _lerp_angle(_body_rotation, yaw, minf(BODY_ROTATION_SMOOTH * delta, 1.0))
	player_system.player_state.rotation = _body_rotation

## Direção de olhar 3D a partir de yaw (plano XZ) e pitch (vertical).
## Para pitch=0, aponta para (cos(yaw), 0, sin(yaw)) no espaço 3D.
func _look_direction(yaw_angle: float, pitch_angle: float) -> Vector3:
	var cos_pitch: float = cos(pitch_angle)
	return Vector3(cos(yaw_angle) * cos_pitch, sin(pitch_angle), sin(yaw_angle) * cos_pitch)

## Rotaciona a direção de movimento do jogador (espaço local) para o
## espaço mundial usando o yaw do mouse.
## Frente = (cos(yaw), sin(yaw)); direita = (-sin(yaw), cos(yaw)) em (x, z).
func _world_move_direction(local_dir: Vector2) -> Vector2:
	var forward := Vector2(cos(yaw), sin(yaw))
	var right := Vector2(-sin(yaw), cos(yaw))
	return right * local_dir.x - forward * local_dir.y

## Aplica o deslocamento do mouse ao yaw/pitch, com clamp do pitch.
func _apply_mouse_motion(rel: Vector2) -> void:
	yaw -= rel.x * MOUSE_SENSITIVITY
	pitch -= rel.y * MOUSE_SENSITIVITY
	var limit: float = MAX_PITCH_FIRST
	if camera_rig.is_third_person():
		limit = MAX_PITCH_THIRD
	pitch = clampf(pitch, -limit, limit)

## Alterna a câmera entre 1ª e 3ª pessoa (acionado pela tecla C).
## Preserva a orientação (yaw/pitch) — apenas muda o modo.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		camera_rig.toggle()
		return
	# Clique esquerdo captura o mouse (mouse-look); clique/Esc libera.
	if event is InputEventMouseButton:
		var btn := event as InputEventMouseButton
		if btn.button_index == MouseButton.MOUSE_BUTTON_LEFT:
			_mouse_captured = btn.pressed
			if btn.pressed:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return
	# Mouse-look: apenas quando o mouse está capturado.
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _mouse_captured:
			_apply_mouse_motion(motion.relative)

## Variáveis de instância (não exportadas) para barramentos.
var _event_bus: EventBus
var _command_bus: CommandBus
