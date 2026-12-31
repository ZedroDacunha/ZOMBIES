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

func test_house_wall_segments_have_six_closed_faces() -> void:
	var count: int = 0
	for candidate: Node in scene.house_node.find_children("WallSegment_*", "MeshInstance3D", true, false):
		var segment := candidate as MeshInstance3D
		assert_eq(segment.mesh.get_surface_count(), 6)
		count += 1
	assert_true(count > 0)

func before_each() -> void:
	scene = HouseTestScene.new()
	scene.house_seed = 42
	scene.building_id = "casa_teste_01"
	scene.player_start = Vector2(6.0, -2.5)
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
	assert_eq(scene.player_body.position.z, -2.5)
	assert_true(scene.player_body.position.z < 0.0)
	assert_true(scene.camera_rig.get_forward_direction().z > 0.99)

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
	scene._physics_process(0.016)
	# A câmera deve ter uma posição válida (não zero se 3ª pessoa)
	assert_false(scene.cam.position == Vector3.ZERO)

func test_process_with_no_movement_keeps_player_alive() -> void:
	scene._physics_process(0.016)
	assert_true(scene.player_system.player_state.is_alive())

func test_camera_third_person_uses_spring_arm_behind_player() -> void:
	scene.camera_rig.mode = CameraRig.Mode.THIRD_PERSON
	scene._update_camera_mode()
	# O SpringArm projeta a câmera no eixo local -Z e resolve colisões no tick físico.
	assert_true(scene.spring_arm.spring_length > 0.0)
	assert_eq(scene.cam.get_parent(), scene.spring_arm)
	assert_almost_eq(scene.camera_pivot.rotation.y, scene.camera_rig.yaw, 0.001)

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

func test_hud_view_is_created_with_minimal_controls() -> void:
	assert_true(scene.hud_system is HudSystem)
	assert_true(scene.hud_view is HudView)
	assert_true(scene.hud_view.health_bar is ProgressBar)
	assert_true(scene.hud_view.stamina_bar is ProgressBar)
	assert_true(scene.hud_view.inventory_button is Button)
	assert_true(scene.hud_view.health_icon is HudIcon)
	assert_true(scene.hud_view.stamina_icon is HudIcon)
	assert_true(scene.hud_view.backpack_icon is HudIcon)
	assert_true(scene.hud_view.crosshair is Label)
	assert_eq(scene.hud_view.health_bar.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(scene.hud_view.inventory_button.mouse_filter, Control.MOUSE_FILTER_STOP)

func test_interact_action_is_bound_to_e() -> void:
	assert_true(InputMap.has_action("interact"))
	var has_e: bool = false
	for input_event: InputEvent in InputMap.action_get_events("interact"):
		if input_event is InputEventKey:
			var key_event := input_event as InputEventKey
			has_e = has_e or key_event.physical_keycode == KEY_E
	assert_true(has_e)

func test_front_gate_is_a_sliding_interactable() -> void:
	var candidates: Array[Node] = scene.house_node.find_children("*", "Node3D", true, false)
	var gate: ProceduralGate
	for candidate in candidates:
		if candidate is ProceduralGate:
			gate = candidate as ProceduralGate
			break
	assert_not_null(gate)
	var closed_x: float = gate.position.x
	assert_true(gate.toggle())
	assert_true(gate.is_open)
	assert_almost_eq(gate.position.x, closed_x + gate.slide_distance, 0.001)
	assert_true(gate.toggle())
	assert_false(gate.is_open)
	assert_almost_eq(gate.position.x, closed_x, 0.001)

func test_main_door_is_interactable_and_toggles_hinge() -> void:
	var doors: Array[Node] = scene.house_node.find_children("*", "Node3D", true, false)
	var main_door: ProceduralDoor
	for candidate in doors:
		if candidate is ProceduralDoor:
			var door := candidate as ProceduralDoor
			if door.get_interaction_position().z < 4.0:
				main_door = door
				break
	assert_not_null(main_door)
	assert_true(main_door.toggle())
	assert_true(main_door.is_open)
	assert_true(main_door.target_rotation_y < main_door.closed_rotation_y)
	main_door._process(1.0)
	assert_true(main_door.rotation.y < 0.0)
	assert_true(main_door.toggle())
	assert_false(main_door.is_open)
	main_door._process(1.0)
	assert_almost_eq(main_door.rotation.y, main_door.closed_rotation_y, 0.001)

func test_interaction_ray_selects_front_gate_from_third_person_spawn() -> void:
	assert_true(scene.camera_rig.is_third_person())
	scene._update_camera_follow(1.0)
	await get_tree().physics_frame
	var target := scene._find_aimed_interactable()
	assert_true(target is ProceduralGate)

func test_interaction_command_opens_front_gate_from_third_person() -> void:
	assert_true(scene.camera_rig.is_third_person())
	scene._update_camera_follow(1.0)
	await get_tree().physics_frame
	var target := scene._find_aimed_interactable()
	assert_true(target is ProceduralGate)
	assert_true(scene._request_door_interaction())
	assert_true((target as ProceduralGate).is_open)

func test_e_key_dispatches_interaction_from_spawn() -> void:
	scene._update_camera_follow(1.0)
	await get_tree().physics_frame
	var target := scene._find_aimed_interactable()
	assert_true(target is ProceduralGate)
	var key_event := InputEventKey.new()
	key_event.physical_keycode = KEY_E
	key_event.keycode = KEY_E
	key_event.pressed = true
	scene._input(key_event)
	assert_true((target as ProceduralGate).is_open)

func test_hud_snapshot_updates_from_player_state() -> void:
	scene.player_system.player_state.health = 45.0
	scene.player_system.player_state.stamina = 30.0
	scene._physics_process(0.0)
	assert_almost_eq(scene.hud_system.hud_data.health_percent, 0.45, 0.0001)
	assert_almost_eq(scene.hud_system.hud_data.stamina_percent, 0.3, 0.0001)

func test_toggle_inventory_releases_mouse_and_blocks_camera_look() -> void:
	scene.hud_view.set_inventory_open(true)
	assert_true(scene.hud_system.inventory_open)
	assert_true(scene.hud_view.inventory_panel.visible)
	assert_false(scene.hud_view.crosshair.visible)
	assert_false(scene.hud_view.mouse_capture_requested)
	assert_false(scene.camera_rig.mouse_look_enabled)
	var yaw_before: float = scene.camera_rig.yaw
	var pitch_before: float = scene.camera_rig.pitch
	scene.camera_rig.apply_mouse_motion(Vector2(120.0, -60.0))
	assert_almost_eq(scene.camera_rig.yaw, yaw_before, 0.0001)
	assert_almost_eq(scene.camera_rig.pitch, pitch_before, 0.0001)
	assert_false(get_tree().paused)

func test_closing_inventory_restores_cursor_intent_and_camera_look() -> void:
	scene.hud_view.set_inventory_open(true)
	assert_true(scene.hud_view.handle_cancel())
	assert_false(scene.hud_system.inventory_open)
	assert_false(scene.hud_view.inventory_panel.visible)
	assert_true(scene.hud_view.crosshair.visible)
	assert_true(scene.hud_view.mouse_capture_requested)
	assert_true(scene.camera_rig.mouse_look_enabled)

func test_escape_precedence_closes_inventory_before_releasing_cursor() -> void:
	assert_false(scene.hud_view.handle_cancel())
	scene.hud_view.release_mouse_cursor()
	assert_false(scene.hud_view.mouse_capture_requested)
	scene.hud_view.set_inventory_open(true)
	assert_false(scene.hud_view.mouse_capture_requested)
	assert_true(scene.hud_view.handle_cancel())
	assert_true(scene.hud_view.mouse_capture_requested)
	assert_false(scene.hud_system.inventory_open)

func test_inventory_input_has_tab_and_i_bindings() -> void:
	assert_true(InputMap.has_action("toggle_inventory"))
	var has_tab: bool = false
	var has_i: bool = false
	for input_event: InputEvent in InputMap.action_get_events("toggle_inventory"):
		if input_event is InputEventKey:
			var key_event := input_event as InputEventKey
			has_tab = has_tab or key_event.physical_keycode == KEY_TAB
			has_i = has_i or key_event.physical_keycode == KEY_I
	assert_true(has_tab)
	assert_true(has_i)

func test_wasd_command_and_camera_toggle_remain_available_with_inventory_open() -> void:
	scene.hud_view.set_inventory_open(true)
	var yaw_before: float = scene.camera_rig.yaw
	var pitch_before: float = scene.camera_rig.pitch
	var command := MoveCommand.new()
	command.direction = Vector2.RIGHT
	command.intensity = 1.0
	assert_true(scene._command_bus.dispatch("move", command))
	assert_almost_eq(scene.camera_rig.yaw, yaw_before, 0.0001)
	assert_almost_eq(scene.camera_rig.pitch, pitch_before, 0.0001)
	var previous_mode: CameraRig.Mode = scene.camera_rig.mode
	scene.camera_rig.toggle()
	scene._update_camera_mode()
	assert_ne(scene.camera_rig.mode, previous_mode)
	assert_false(get_tree().paused)

func test_capsule_base_is_aligned_to_feet() -> void:
	var collision := scene.player_body.get_node("PlayerCollision") as CollisionShape3D
	assert_almost_eq(collision.position.y - (collision.shape as CapsuleShape3D).height * 0.5, 0.0, 0.001)

func test_player_visual_rig_exists_and_faces_camera_yaw() -> void:
	assert_true(scene.player_visual is PlayerVisual)
	scene.camera_rig.yaw = 1.1
	scene._physics_process(1.0)
	assert_almost_eq(scene.player_visual.rotation.y, 1.1, 0.001)
	assert_not_null(scene.player_visual.get_node("RightArm/RightHandSocket"))

func test_camera_mouse_orientation_survives_mode_toggle() -> void:
	scene.camera_rig.yaw = 0.45
	scene.camera_rig.pitch = deg_to_rad(20.0)
	var expected_yaw: float = scene.camera_rig.yaw
	var expected_pitch: float = scene.camera_rig.pitch
	scene.camera_rig.toggle()
	scene._update_camera_mode()
	assert_almost_eq(scene.camera_rig.yaw, expected_yaw, 0.0001)
	assert_almost_eq(scene.camera_rig.pitch, expected_pitch, 0.0001)

func test_first_person_hides_local_visual() -> void:
	scene.camera_rig.set_mode(CameraRig.Mode.FIRST_PERSON)
	scene._update_camera_mode()
	assert_true(scene.player_visual.visible)
	var head_mesh := scene.player_visual.get_node("Head") as MeshInstance3D
	assert_eq(head_mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(scene.spring_arm.spring_length, 0.0)

func test_move_command_does_not_rotate_camera_rig() -> void:
	var yaw_before: float = scene.camera_rig.yaw
	var pitch_before: float = scene.camera_rig.pitch
	var command := MoveCommand.new()
	command.direction = Vector2.RIGHT
	command.intensity = 1.0
	scene._command_bus.dispatch("move", command)
	assert_almost_eq(scene.camera_rig.yaw, yaw_before, 0.0001)
	assert_almost_eq(scene.camera_rig.pitch, pitch_before, 0.0001)

func test_visual_yaw_initialized_to_camera_yaw() -> void:
	# O corpo inicia com o yaw da câmera (alinhado ao olhar inicial).
	assert_almost_eq(scene._visual_yaw, scene.camera_rig.yaw, 0.001)

func test_lerp_angle_interpolates_shortest_path() -> void:
	# De 0 a PI: t=0.5 → PI/2 (caminho curto), não 3*PI/2.
	var result := scene._lerp_angle(0.0, PI, 0.5)
	assert_true(is_equal_approx(result, PI / 2.0))

func test_lerp_angle_identity_at_bounds() -> void:
	# t=0 → from; t=1 → to.
	assert_true(is_equal_approx(scene._lerp_angle(0.3, 1.2, 0.0), 0.3))
	assert_true(is_equal_approx(scene._lerp_angle(0.3, 1.2, 1.0), 1.2))

func test_body_yaw_maps_simulation_to_node3d_yaw() -> void:
	# Rotação de simulação 0 (frente = +X) → yaw Node3D = -PI/2 (-Z local → +X).
	assert_true(is_equal_approx(scene._body_yaw(0.0), -PI / 2.0))

func test_update_visual_yaw_converges_to_camera_yaw_when_idle() -> void:
	# Sem movimento, o corpo converge suavemente ao yaw da câmera.
	scene._visual_yaw = 0.0
	scene.camera_rig.yaw = 1.0
	scene._update_visual_yaw(false, 1.0)
	assert_true(is_equal_approx(scene.player_visual.rotation.y, 1.0))

func test_update_visual_yaw_follows_movement_rotation_when_moving() -> void:
	# Em movimento, o corpo gira para a rotação calculada pelo PlayerSystem.
	# player_state.rotation = 0 (frente = +X) → body_yaw = -PI/2.
	scene.player_system.player_state.rotation = 0.0
	scene._visual_yaw = -PI / 2.0
	scene._update_visual_yaw(true, 1.0)
	assert_true(is_equal_approx(scene.player_visual.rotation.y, -PI / 2.0))

func test_update_visual_yaw_is_smooth_over_ticks() -> void:
	# A convergência é gradual: após poucos ticks, aproxima-se do alvo.
	scene._visual_yaw = 0.0
	scene.camera_rig.yaw = 1.0
	for i in 30:
		scene._update_visual_yaw(false, 0.016)
	assert_true(absf(scene.player_visual.rotation.y - 1.0) < 0.05)

func test_visual_yaw_returns_to_camera_yaw_after_movement() -> void:
	# Após movimento, ao parar, o corpo volta ao yaw da câmera (wrap angular).
	scene.player_system.player_state.rotation = 0.0
	scene.camera_rig.yaw = 2.0
	scene._visual_yaw = scene._body_yaw(0.0)
	scene._update_visual_yaw(true, 1.0)  # em movimento → corpo na dir. movimento
	scene._update_visual_yaw(false, 1.0)  # parado → volta ao yaw da câmera
	var expected: float = wrapf(scene.camera_rig.yaw, -PI, PI)
	var actual: float = wrapf(scene.player_visual.rotation.y, -PI, PI)
	assert_true(is_equal_approx(actual, expected))

func test_visual_boots_touch_ground_at_y_zero() -> void:
	var left_boot := scene.player_visual.get_node("LeftLeg/Boot") as MeshInstance3D
	var right_boot := scene.player_visual.get_node("RightLeg/Boot") as MeshInstance3D
	var left_box := left_boot.mesh as BoxMesh
	var right_box := right_boot.mesh as BoxMesh
	var left_bottom: float = scene.player_visual.left_leg.position.y + left_boot.position.y - left_box.size.y * 0.5
	var right_bottom: float = scene.player_visual.right_leg.position.y + right_boot.position.y - right_box.size.y * 0.5
	assert_almost_eq(left_bottom, 0.0, 0.001)
	assert_almost_eq(right_bottom, 0.0, 0.001)

func test_first_person_camera_reaches_real_eye_height() -> void:
	scene.camera_rig.set_mode(CameraRig.Mode.FIRST_PERSON)
	scene._update_camera_mode()
	scene._update_camera_follow(1.0)
	assert_almost_eq(scene.camera_pivot.global_position.y, scene.player_body.global_position.y + 1.68, 0.001)

func _move_player_to_clear_test_area() -> void:
	scene.player_body.position = Vector3(30.0, 4.0, 30.0)
	scene.camera_rig.yaw = 0.0
	scene.camera_rig.pitch = 0.0
	scene._apply_camera_rotation()

func _make_anti_peek_target(position: Vector3) -> StaticBody3D:
	var target := StaticBody3D.new()
	target.name = "AntiPeekTarget"
	target.position = position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.8, 1.8, 0.8)
	collision.shape = shape
	target.add_child(collision)
	scene.add_child(target)
	return target

func _make_anti_peek_wall(position: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.name = "AntiPeekOccluder"
	wall.position = position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 4.0, 0.2)
	collision.shape = shape
	wall.add_child(collision)
	scene.add_child(wall)
	return wall

func test_anti_peek_3d_ray_accepts_clear_path_and_ignores_target_collider() -> void:
	_move_player_to_clear_test_area()
	var target := _make_anti_peek_target(Vector3(30.0, 5.0, 20.0))
	await get_tree().physics_frame
	assert_true(scene.is_entity_visible(target))

func test_anti_peek_3d_ray_blocks_entity_behind_physical_wall() -> void:
	_move_player_to_clear_test_area()
	_make_anti_peek_wall(Vector3(30.0, 5.5, 25.0))
	var target := _make_anti_peek_target(Vector3(30.0, 5.0, 20.0))
	await get_tree().physics_frame
	assert_false(scene.is_entity_visible(target))

func test_anti_peek_3d_ray_tracks_player_height() -> void:
	_move_player_to_clear_test_area()
	scene.player_body.position.y = 8.0
	_make_anti_peek_wall(Vector3(30.0, 9.5, 25.0))
	var target := _make_anti_peek_target(Vector3(30.0, 9.0, 20.0))
	await get_tree().physics_frame
	assert_false(scene.is_entity_visible(target))

func test_anti_peek_does_not_hide_occluded_entities_in_first_person() -> void:
	_move_player_to_clear_test_area()
	_make_anti_peek_wall(Vector3(30.0, 5.5, 25.0))
	var target := _make_anti_peek_target(Vector3(30.0, 5.0, 20.0))
	scene.camera_rig.set_mode(CameraRig.Mode.FIRST_PERSON)
	scene._update_camera_mode()
	await get_tree().physics_frame
	assert_true(scene.is_entity_visible(target))

func test_interior_volume_is_built_from_plan_anchor() -> void:
	assert_true(scene.interior_volume is HouseInteriorVolume)
	assert_eq(scene.interior_volume.collision_layer, 0)
	assert_true(scene.interior_volume.monitoring)
	assert_eq(scene.interior_volume.collision_mask & 1, 1)

func test_interior_volume_emits_enter_and_exit_world_events() -> void:
	var world_events: Array[Dictionary] = []
	scene._event_bus.subscribe(EventBus.Channel.WORLD, func(payload: Variant) -> void:
		if payload is Dictionary:
			world_events.append(payload)
	)
	scene._on_interior_occupant_entered(scene.player_body)
	assert_true(scene.is_player_inside_house)
	assert_eq(world_events.size(), 1)
	assert_eq(world_events[0].get("type"), "house_interior_entered")
	scene._on_interior_occupant_entered(scene.player_body)
	assert_eq(world_events.size(), 1)
	scene._on_interior_occupant_exited(scene.player_body)
	assert_false(scene.is_player_inside_house)
	assert_eq(world_events.size(), 2)
	assert_eq(world_events[1].get("type"), "house_interior_exited")

func test_house_scene_unload_reload_preserves_open_door() -> void:
	var door: ProceduralDoor
	for candidate: Node in scene.house_node.find_children("*", "Node3D", true, false):
		if candidate is ProceduralDoor:
			door = candidate as ProceduralDoor
			break
	assert_not_null(door)
	assert_true(door.set_open(true))
	var door_uuid: String = door.persistent_uuid
	assert_eq(scene.unload_house(), OK)
	assert_null(scene.house_node)
	assert_true(scene.reload_house())
	var restored: ProceduralDoor
	for candidate: Node in scene.house_node.find_children("*", "Node3D", true, false):
		if candidate is ProceduralDoor and (candidate as ProceduralDoor).persistent_uuid == door_uuid:
			restored = candidate as ProceduralDoor
			break
	assert_not_null(restored)
	assert_true(restored.is_open)



func test_entry_ramp_and_threshold_form_a_walkable_route() -> void:
	var ramp := scene.house_node.get_node("VerandaAccessRamp") as MeshInstance3D
	var walkway := scene.house_node.get_node("FrontWalkway") as MeshInstance3D
	var threshold := scene.house_node.get_node("EntryThreshold") as MeshInstance3D
	assert_not_null(ramp)
	assert_not_null(walkway)
	assert_not_null(threshold)
	assert_almost_eq(walkway.position.z, -1.10, 0.001)
	assert_almost_eq(ramp.position.z, 0.10, 0.001)
	assert_true(ramp.rotation.x < 0.0)
	var threshold_box := threshold.mesh as BoxMesh
	var threshold_base := scene.house_node.get_node("EntryThresholdBase") as MeshInstance3D
	var base_collision := scene.house_node.get_node("EntryThresholdCollision") as StaticBody3D
	assert_not_null(threshold_box)
	assert_not_null(threshold_base)
	assert_not_null(base_collision)
	assert_almost_eq(threshold.position.z, 3.15, 0.001)
	assert_almost_eq(threshold.position.y, 0.129, 0.001)
	assert_almost_eq(threshold_box.size.x, 0.96, 0.001)
	assert_almost_eq(threshold_box.size.y, 0.022, 0.001)
	assert_almost_eq(threshold_box.size.z, 0.50, 0.001)
	var base_box := threshold_base.mesh as BoxMesh
	assert_almost_eq(base_box.size.y, 0.234, 0.001)
	assert_almost_eq(threshold_base.position.y, 0.017, 0.001)
	assert_almost_eq(base_box.size.z, 0.30, 0.001)
	var base_shape := base_collision.get_child(0) as CollisionShape3D
	assert_almost_eq((base_shape.shape as BoxShape3D).size.y, 0.24, 0.001)
	assert_almost_eq(base_collision.position.y, 0.02, 0.001)
	assert_almost_eq((base_shape.shape as BoxShape3D).size.z, 0.30, 0.001)
	assert_almost_eq(threshold.position.x, 4.20, 0.001)

func test_front_door_is_lifted_to_the_finished_floor() -> void:
	var doors: Array[Node] = scene.house_node.find_children("*", "Node3D", true, false)
	var entrance: ProceduralDoor
	for candidate: Node in doors:
		if candidate is ProceduralDoor and (candidate as ProceduralDoor).get_interaction_position().z < 4.0:
			entrance = candidate as ProceduralDoor
			break
	assert_not_null(entrance)
	assert_almost_eq(entrance.position.y, 0.14, 0.001)
	assert_true(entrance.set_open(true))
	assert_true(entrance.target_rotation_y < entrance.closed_rotation_y)
	entrance._process(1.0)
	assert_true(entrance.rotation.y < entrance.closed_rotation_y)

func test_player_can_walk_from_front_ramp_through_open_house_door() -> void:
	var gate: ProceduralGate
	var entrance: ProceduralDoor
	for candidate: Node in scene.house_node.find_children("*", "Node3D", true, false):
		if candidate is ProceduralGate:
			gate = candidate as ProceduralGate
		elif candidate is ProceduralDoor:
			var door := candidate as ProceduralDoor
			if door.get_interaction_position().z < 4.0:
				entrance = door
	assert_not_null(gate)
	assert_not_null(entrance)
	assert_true(gate.set_open(true))
	assert_true(entrance.set_open(true))

	# Rua -> rampa -> varanda -> soleira -> sala, usando a física real do personagem.
	scene.set_physics_process(false)
	scene.player_body.global_position = Vector3(6.0, 0.0, -0.80)
	scene.player_body.velocity = Vector3.ZERO
	await get_tree().physics_frame
	for frame_index: int in 45:
		if not scene.player_body.is_on_floor():
			scene.player_body.velocity.y -= scene.gravity / 60.0
		else:
			scene.player_body.velocity.y = 0.0
		scene.player_body.velocity.x = 0.0
		scene.player_body.velocity.z = 2.0
		scene.player_body.move_and_slide()
		await get_tree().physics_frame
	for frame_index: int in 54:
		if not scene.player_body.is_on_floor():
			scene.player_body.velocity.y -= scene.gravity / 60.0
		else:
			scene.player_body.velocity.y = 0.0
		scene.player_body.velocity.x = -2.0
		scene.player_body.velocity.z = 0.0
		scene.player_body.move_and_slide()
		await get_tree().physics_frame
	for frame_index: int in 105:
		if not scene.player_body.is_on_floor():
			scene.player_body.velocity.y -= scene.gravity / 60.0
		else:
			scene.player_body.velocity.y = 0.0
		scene.player_body.velocity.x = 0.0
		scene.player_body.velocity.z = 2.0
		scene.player_body.move_and_slide()
		await get_tree().physics_frame
	scene.set_physics_process(true)
	var final_position: Vector3 = scene.player_body.global_position
	assert_true(final_position.x > 3.90, "Jogador saiu da faixa lateral do vão: %s" % final_position)
	assert_true(final_position.x < 4.50, "Jogador saiu da faixa lateral do vão: %s" % final_position)
	assert_true(final_position.z > 3.70, "Jogador ficou bloqueado antes de entrar: %s" % final_position)

func test_hud_icons_use_clear_glyphs_and_consistent_size() -> void:
	assert_eq(scene.hud_view.health_icon.glyph, HudIcon.Glyph.HEALTH)
	assert_eq(scene.hud_view.stamina_icon.glyph, HudIcon.Glyph.STAMINA)
	assert_eq(scene.hud_view.backpack_icon.glyph, HudIcon.Glyph.BACKPACK)
	assert_eq(scene.hud_view.health_icon.custom_minimum_size, Vector2(18.0, 18.0))
	assert_eq(scene.hud_view.stamina_icon.custom_minimum_size, Vector2(18.0, 18.0))
	assert_eq(scene.hud_view.backpack_icon.custom_minimum_size, Vector2(18.0, 18.0))
