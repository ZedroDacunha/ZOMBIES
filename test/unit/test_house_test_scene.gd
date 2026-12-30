## Testes da HouseTestScene — cena de teste jogável da casa procedural.
##
## Validação da montagem prática: casa procedural (HouseSystem +
## HouseMeshBuilder), jogador 3D (CharacterBody3D + colisão) e câmera
## (CameraRig). Verifica que todos os sistemas da Fase 1 se integram
## sem quebrar e que a cena é montada corretamente.
##
## Nota: testa a montagem lógica (instâncias, conexões, estrutura),
## não o render visível — GUT roda headless.
extends "res://addons/gut/test.gd"

var scene: HouseTestScene

func before_each() -> void:
	scene = HouseTestScene.new()
	scene.house_seed = 42
	scene.building_id = "casa_teste_01"
	scene.player_start = Vector2(6.0, 7.0)
	add_child(scene)

func after_each() -> void:
	if scene != null and is_instance_valid(scene):
		remove_child(scene)
		scene.free()
	scene = null
	# Limpa saves de teste
	var dir := DirAccess.open("user://test_house_scene")
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir():
				dir.remove(file_name)
			file_name = dir.get_next()
		dir.list_dir_end()

func test_scene_is_node3d() -> void:
	assert_true(scene is Node3D)

func test_house_system_created() -> void:
	assert_true(scene.house_system is HouseSystem)

func test_player_system_created() -> void:
	assert_true(scene.player_system is PlayerSystem)

func test_camera_rig_created() -> void:
	assert_true(scene.camera_rig is CameraRig)

func test_house_node_built() -> void:
	assert_true(scene.house_node is Node3D)
	assert_false(scene.house_node.get_children().is_empty())

func test_house_state_generated() -> void:
	assert_true(scene.house_state is HouseState)
	assert_true(scene.house_state.is_plan_generated())

func test_player_body_created() -> void:
	assert_true(scene.player_body is CharacterBody3D)

func test_player_body_has_collision() -> void:
	var has_collision: bool = false
	for child in scene.player_body.get_children():
		if child is CollisionShape3D:
			has_collision = true
			break
	assert_true(has_collision)

func test_player_body_positioned_at_start() -> void:
	# Posição inicial do jogador (plano XZ → Vector3)
	assert_eq(scene.player_body.position.x, 6.0)
	assert_eq(scene.player_body.position.z, 7.0)

func test_camera_created_and_current() -> void:
	assert_true(scene.cam is Camera3D)
	# A câmera é a atual da cena
	assert_true(scene.cam.is_current())

func test_house_has_doors_as_children() -> void:
	# A casa procedural tem elementos de portas como filhos
	var has_door: bool = false
	for child in scene.house_node.get_children():
		if child.name.begins_with("Door_"):
			has_door = true
			break
	assert_true(has_door)

func test_house_has_anchors_as_markers() -> void:
	var has_anchor: bool = false
	for child in scene.house_node.get_children():
		if child is Marker3D and child.name.begins_with("Anchor_"):
			has_anchor = true
			break
	assert_true(has_anchor)

func test_house_has_walls_with_collision() -> void:
	var has_static_body: bool = false
	for child in scene.house_node.get_children():
		if child is StaticBody3D:
			has_static_body = true
			break
	assert_true(has_static_body)

func test_camera_toggle_works() -> void:
	var initial_mode := scene.camera_rig.mode
	scene.camera_rig.toggle()
	assert_false(scene.camera_rig.mode == initial_mode)
	# Alterna de volta
	scene.camera_rig.toggle()
	assert_eq(scene.camera_rig.mode, initial_mode)

func test_process_updates_camera_position() -> void:
	# Simula um tick de process — a câmera deve se atualizar
	scene._process(0.016)
	# A câmera deve ter uma posição válida (não zero se 3ª pessoa)
	assert_false(scene.cam.position == Vector3.ZERO)

func test_process_with_no_movement_keeps_player_alive() -> void:
	scene._process(0.016)
	assert_true(scene.player_system.player_state.is_alive())

func test_camera_third_person_positioned_behind_player() -> void:
	scene.camera_rig.mode = CameraRig.Mode.THIRD_PERSON
	scene._process(0.1)
	# Em 3ª pessoa, a câmera deve estar atrás do jogador (rot=0 → costas em -X).
	var cam_x := scene.cam.position.x
	var player_x := scene.player_body.position.x
	assert_true(absf(cam_x - player_x) > 0.5)

func test_all_phase1_systems_integrated() -> void:
	# Todos os sistemas da Fase 1 estão presentes na cena
	assert_not_null(scene.house_system)
	assert_not_null(scene.player_system)
	assert_not_null(scene.camera_rig)
	assert_not_null(scene.house_node)
	assert_not_null(scene.player_body)
	assert_not_null(scene.cam)

func test_environment_is_set_up() -> void:
	# Deve ter WorldEnvironment com céu + iluminação + chão
	var has_env: bool = false
	var has_light: bool = false
	var has_ground: bool = false
	for child in scene.get_children():
		if child is WorldEnvironment:
			has_env = true
		if child is DirectionalLight3D:
			has_light = true
		if child is MeshInstance3D and child.mesh is PlaneMesh:
			has_ground = true
	assert_true(has_env)
	assert_true(has_light)
	assert_true(has_ground)

func test_hud_label_exists() -> void:
	# Deve ter um Label de status no CanvasLayer (indicador visual)
	var has_label: bool = false
	for child in scene.get_children():
		if child is CanvasLayer:
			for sub in child.get_children():
				if sub is Label:
					has_label = true
					break
	assert_true(has_label)

# --- Mouse-look (câmera controlada exclusivamente pelo mouse) ---

func test_yaw_and_pitch_initialized() -> void:
	assert_eq(scene.yaw, 0.0)
	assert_eq(scene.pitch, 0.0)

func test_apply_mouse_motion_updates_yaw_and_pitch() -> void:
	var yaw_before: float = scene.yaw
	var pitch_before: float = scene.pitch
	# Deslocamento do mouse: +X gira yaw; +Y altera pitch.
	scene._apply_mouse_motion(Vector2(100.0, 0.0))
	assert_true(scene.yaw < yaw_before)  # yaw -= rel.x * sens
	scene._apply_mouse_motion(Vector2(0.0, -50.0))
	assert_true(scene.pitch > pitch_before)  # pitch -= rel.y * sens → rel.y negativo aumenta pitch

func test_apply_mouse_motion_clamps_pitch_third_person() -> void:
	scene.camera_rig.mode = CameraRig.Mode.THIRD_PERSON
	scene.pitch = 0.0
	# Deslocamento enorme para cima deve ser clampado ao limite do 3ª pessoa.
	scene._apply_mouse_motion(Vector2(0.0, -100000.0))
	assert_true(scene.pitch <= scene.MAX_PITCH_THIRD + 0.001)
	assert_true(scene.pitch >= -scene.MAX_PITCH_THIRD - 0.001)

func test_apply_mouse_motion_clamps_pitch_first_person() -> void:
	scene.camera_rig.mode = CameraRig.Mode.FIRST_PERSON
	scene.pitch = 0.0
	scene._apply_mouse_motion(Vector2(0.0, -100000.0))
	assert_true(scene.pitch <= scene.MAX_PITCH_FIRST + 0.001)
	assert_true(scene.pitch >= -scene.MAX_PITCH_FIRST - 0.001)

func test_mouse_look_only_when_mouse_captured() -> void:
	# Mouse não capturado: _unhandled_input de motion não altera yaw.
	scene._mouse_captured = false
	var yaw_before: float = scene.yaw
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100.0, 0.0)
	scene._unhandled_input(motion)
	assert_eq(scene.yaw, yaw_before)

func test_mouse_button_left_captures_and_releases_mouse() -> void:
	scene._mouse_captured = false
	var btn := InputEventMouseButton.new()
	btn.button_index = MouseButton.MOUSE_BUTTON_LEFT
	btn.pressed = true
	scene._unhandled_input(btn)
	assert_true(scene._mouse_captured)
	btn.pressed = false
	scene._unhandled_input(btn)
	assert_false(scene._mouse_captured)

func test_camera_toggle_preserves_orientation() -> void:
	# Alternar câmera deve preservar yaw/pitch (apenas muda o modo).
	scene.yaw = 1.234
	scene.pitch = 0.5
	scene.camera_rig.mode = CameraRig.Mode.THIRD_PERSON
	scene.camera_rig.toggle()
	assert_eq(scene.yaw, 1.234)
	assert_eq(scene.pitch, 0.5)
	assert_true(scene.camera_rig.is_first_person())
	scene.camera_rig.toggle()
	assert_eq(scene.yaw, 1.234)
	assert_eq(scene.pitch, 0.5)

func test_world_move_direction_forward_aligns_with_yaw() -> void:
	scene.yaw = 0.0
	# W (frente local = -Y) deve mapear para +X (frente = cos(yaw)).
	var fwd := scene._world_move_direction(Vector2(0.0, -1.0))
	assert_true(fwd.x > 0.0)
	assert_true(is_equal_approx(fwd.length(), 1.0))

func test_world_move_direction_strafe_perpendicular() -> void:
	scene.yaw = 0.0
	# D (direita local = +X) deve mapear para +Z (direita = (-sin, cos)).
	var right := scene._world_move_direction(Vector2(1.0, 0.0))
	assert_true(right.y > 0.0)
	assert_true(is_equal_approx(right.length(), 1.0))

func test_world_move_direction_rotates_with_yaw() -> void:
	scene.yaw = PI / 2.0  # olhando +Z
	# Frente local (-Y) deve mapear para +Z.
	var fwd := scene._world_move_direction(Vector2(0.0, -1.0))
	assert_true(fwd.y > 0.0)
	assert_true(absf(fwd.x) < 0.001)

func test_look_direction_first_person_uses_pitch() -> void:
	scene.yaw = 0.0
	scene.pitch = PI / 2.0  # olhando para cima
	var dir := scene._look_direction(scene.yaw, scene.pitch)
	assert_true(dir.y > 0.0)  # inclinação vertical positiva

func test_process_body_yaw_converges_to_mouse_yaw_when_idle() -> void:
	# O corpo visual deve girar suavemente para o yaw do mouse quando parado.
	# Com delta suficiente para convergir (t=1), o corpo atinge o yaw do mouse.
	scene.yaw = 0.7
	scene._process(1.0)
	assert_true(is_equal_approx(scene._body_rotation, 0.7, 0.01))
	assert_true(is_equal_approx(scene.player_body.rotation.y, scene._body_yaw(0.7)))

func test_wasd_movement_does_not_alter_camera_yaw() -> void:
	# WASD move, mas o yaw/pitch não são tocados pelo movimento.
	scene.yaw = 0.3
	scene.pitch = 0.1
	var yaw_before: float = scene.yaw
	var pitch_before: float = scene.pitch
	# Simula um tick com input de movimento via _process (sem mouse capturado,
	# o mouse não altera orientação).
	scene._process(0.016)
	assert_eq(scene.yaw, yaw_before)
	assert_eq(scene.pitch, pitch_before)

func test_lerp_angle_interpolates_shortest_path() -> void:
	# _lerp_angle deve seguir o menor caminho entre dois ângulos.
	# De 0 a PI: t=0.5 → PI/2 (curto), não 3*PI/2.
	var result := scene._lerp_angle(0.0, PI, 0.5)
	assert_true(is_equal_approx(result, PI / 2.0))

func test_lerp_angle_identity_at_bounds() -> void:
	# t=0 → from; t=1 → to.
	assert_true(is_equal_approx(scene._lerp_angle(0.3, 1.2, 0.0), 0.3))
	assert_true(is_equal_approx(scene._lerp_angle(0.3, 1.2, 1.0), 1.2))

func test_body_rotation_initialized_to_zero() -> void:
	# O corpo começa com rotação 0, igual ao yaw inicial do mouse.
	assert_eq(scene._body_rotation, 0.0)

func test_body_rotation_follows_movement_direction() -> void:
	# Com WASD pressed, o corpo deve virar suavemente na direção do movimento.
	# Simula input de "right" (D) e um tick: o corpo_rotation deve se mover
	# na direção do yaw de movimento, enquanto o yaw da câmera permanece igual.
	scene.yaw = 0.0
	scene._body_rotation = 0.0
	_set_move_action("move_right", true)
	scene._process(0.5)
	_set_move_action("move_right", false)
	# D com yaw=0 → direção mundial +Z → yaw de movimento PI/2. O corpo deve
	# ter virado para PI/2, enquanto o yaw da câmera permanece 0.
	assert_true(is_equal_approx(scene._body_rotation, PI / 2.0, 0.01))
	assert_eq(scene.yaw, 0.0)

func test_body_rotation_returns_to_mouse_yaw_when_idle() -> void:
	# Sem input de movimento, o corpo volta a girar para o yaw do mouse.
	scene.yaw = 0.0
	scene._body_rotation = 1.0
	_set_all_move_actions(false)
	scene._process(1.0)
	assert_true(is_equal_approx(scene._body_rotation, 0.0, 0.01))

func _set_move_action(action: StringName, pressed: bool) -> void:
	# Ajuda: define estado de ação de movimento para o teste (sem depender do Input real).
	Input.set_action_pressed(action, pressed)

func _set_all_move_actions(pressed: bool) -> void:
	Input.set_action_pressed("move_forward", pressed)
	Input.set_action_pressed("move_backward", pressed)
	Input.set_action_pressed("move_left", pressed)
	Input.set_action_pressed("move_right", pressed)
