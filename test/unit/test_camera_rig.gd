## Testes do CameraRig (1ª/3ª pessoa, transição, cálculo de posição).
extends "res://addons/gut/test.gd"

const LocomotionSettings = preload("res://src/player/character/locomotion_config.gd")

var rig: CameraRig

func before_each() -> void:
	rig = CameraRig.new()

func after_each() -> void:
	rig = null

func test_default_mode_is_third_person() -> void:
	assert_true(rig.is_third_person())
	assert_false(rig.is_first_person())

func test_toggle_switches_mode() -> void:
	var mode := rig.toggle()
	assert_eq(mode, CameraRig.Mode.FIRST_PERSON)
	assert_true(rig.is_first_person())
	mode = rig.toggle()
	assert_eq(mode, CameraRig.Mode.THIRD_PERSON)
	assert_true(rig.is_third_person())

func test_set_mode_explicit() -> void:
	rig.set_mode(CameraRig.Mode.FIRST_PERSON)
	assert_true(rig.is_first_person())
	rig.set_mode(CameraRig.Mode.THIRD_PERSON)
	assert_true(rig.is_third_person())

func test_first_person_camera_at_player_position() -> void:
	rig.set_mode(CameraRig.Mode.FIRST_PERSON)
	var pos: Vector2 = Vector2(10.0, 5.0)
	var result: Vector2 = rig.compute_camera_position(pos, 0.0)
	assert_eq(result, pos)

func test_third_person_camera_behind_player() -> void:
	rig.set_mode(CameraRig.Mode.THIRD_PERSON)
	# Jogador em (10, 5) olhando para +X (rot=0)
	# Câmera deve estar atrás, em (10 - distance, 5)
	var pos: Vector2 = Vector2(10.0, 5.0)
	var result: Vector2 = rig.compute_camera_position(pos, 0.0)
	assert_almost_eq(result.x, pos.x - rig.third_person_distance, 0.0001)
	assert_eq(result.y, pos.y)

func test_third_person_camera_direction_follows_rotation() -> void:
	rig.set_mode(CameraRig.Mode.THIRD_PERSON)
	# Jogador olhando para -Y (rot = -PI/2)
	# Câmera deve estar atrás, na direção +Y
	var pos: Vector2 = Vector2(10.0, 5.0)
	var rot: float = -1.5708
	var result: Vector2 = rig.compute_camera_position(pos, rot)
	assert_almost_eq(result.x, pos.x, 0.01)
	assert_true(result.y > pos.y)

func test_update_camera_lerps_to_target() -> void:
	rig.set_mode(CameraRig.Mode.THIRD_PERSON)
	var pos: Vector2 = Vector2(10.0, 5.0)
	# Primeiro update: posição inicial deve ser o alvo (lerp de 0 a 1)
	var result: Vector2 = rig.update_camera(pos, 0.0, 1.0)
	assert_almost_eq(result.x, pos.x - rig.third_person_distance, 0.01)
	assert_almost_eq(result.y, pos.y, 0.01)

func test_update_camera_smooth_transition() -> void:
	rig.set_mode(CameraRig.Mode.THIRD_PERSON)
	var pos: Vector2 = Vector2(10.0, 5.0)
	rig.update_camera(pos, 0.0, 1.0)
	# Move o jogador e dá um delta pequeno — a câmera deve se mover parcialmente
	var new_pos: Vector2 = Vector2(20.0, 5.0)
	var result: Vector2 = rig.update_camera(new_pos, 0.0, 0.1)
	# A câmera não deve ter chegado ainda ao novo alvo (lerp parcial)
	assert_true(result.x < new_pos.x - rig.third_person_distance)
	assert_true(result.x > pos.x - rig.third_person_distance)

func test_update_camera_completes_with_large_delta() -> void:
	rig.set_mode(CameraRig.Mode.THIRD_PERSON)
	var pos: Vector2 = Vector2(10.0, 5.0)
	rig.update_camera(pos, 0.0, 1.0)
	var new_pos: Vector2 = Vector2(20.0, 5.0)
	var result: Vector2 = rig.update_camera(new_pos, 0.0, 100.0)
	assert_almost_eq(result.x, new_pos.x - rig.third_person_distance, 0.01)

func test_mouse_motion_changes_yaw_and_pitch() -> void:
	var initial_yaw: float = rig.yaw
	var initial_pitch: float = rig.pitch
	rig.apply_mouse_motion(Vector2(120.0, -60.0))
	assert_true(not is_equal_approx(rig.yaw, initial_yaw))
	assert_true(not is_equal_approx(rig.pitch, initial_pitch))

func test_pitch_clamps_to_third_person_limit() -> void:
	rig.apply_mouse_motion(Vector2(0.0, -100000.0))
	assert_almost_eq(rig.pitch, deg_to_rad(75.0), 0.0001)

func test_pitch_clamps_to_first_person_limit() -> void:
	rig.set_mode(CameraRig.Mode.FIRST_PERSON)
	rig.apply_mouse_motion(Vector2(0.0, -100000.0))
	assert_almost_eq(rig.pitch, deg_to_rad(85.0), 0.0001)

func test_toggle_preserves_orientation() -> void:
	rig.yaw = 0.72
	rig.pitch = deg_to_rad(32.0)
	var expected_yaw: float = rig.yaw
	var expected_pitch: float = rig.pitch
	rig.toggle()
	assert_almost_eq(rig.yaw, expected_yaw, 0.0001)
	assert_almost_eq(rig.pitch, expected_pitch, 0.0001)
	rig.toggle()
	assert_almost_eq(rig.yaw, expected_yaw, 0.0001)
	assert_almost_eq(rig.pitch, expected_pitch, 0.0001)

func test_wasd_simulation_does_not_change_camera_orientation() -> void:
	var expected_yaw: float = rig.yaw
	var expected_pitch: float = rig.pitch
	# O movimento pertence ao PlayerSystem; CameraRig só muda pelo mouse.
	rig.get_forward_direction()
	rig.get_right_direction()
	assert_almost_eq(rig.yaw, expected_yaw, 0.0001)
	assert_almost_eq(rig.pitch, expected_pitch, 0.0001)

func test_locomotion_styles_leave_camera_orientation_unchanged() -> void:
	var system := PlayerSystem.new()
	system.setup()
	rig.yaw = 0.7
	rig.pitch = -0.2
	var cmd := MoveCommand.new()
	cmd.view_yaw = rig.yaw
	cmd.direction = Vector2.RIGHT
	for style: LocomotionSettings.MovementStyle in [LocomotionSettings.MovementStyle.FREE, LocomotionSettings.MovementStyle.STRAFE]:
		system.locomotion.movement_style = style
		for i: int in 20:
			system._on_move_command(cmd)
		assert_almost_eq(rig.yaw, 0.7, 0.0001)
		assert_almost_eq(rig.pitch, -0.2, 0.0001)
	rig.toggle()
	assert_almost_eq(rig.yaw, 0.7, 0.0001)
	assert_almost_eq(rig.pitch, -0.2, 0.0001)

func test_strafe_direction_is_perpendicular_to_view() -> void:
	rig.yaw = 0.63
	var forward: Vector3 = rig.get_forward_direction()
	var right: Vector3 = rig.get_right_direction()
	assert_almost_eq(forward.dot(right), 0.0, 0.0001)
	assert_almost_eq(right.length(), 1.0, 0.0001)

func test_toggle_keeps_pitch_even_when_modes_have_different_mouse_clamps() -> void:
	rig.set_mode(CameraRig.Mode.FIRST_PERSON)
	rig.apply_mouse_motion(Vector2(0.0, -100000.0))
	assert_almost_eq(rig.pitch, deg_to_rad(85.0), 0.0001)
	rig.toggle()
	assert_almost_eq(rig.pitch, deg_to_rad(85.0), 0.0001)
	rig.apply_mouse_motion(Vector2.ZERO)
	assert_almost_eq(rig.pitch, deg_to_rad(75.0), 0.0001)

func test_mouse_look_lock_ignores_motion_and_preserves_orientation() -> void:
	rig.yaw = 0.4
	rig.pitch = 0.2
	rig.set_mouse_look_enabled(false)
	rig.apply_mouse_motion(Vector2(120.0, -60.0))
	assert_almost_eq(rig.yaw, 0.4, 0.0001)
	assert_almost_eq(rig.pitch, 0.2, 0.0001)
	assert_false(rig.mouse_look_enabled)

func test_mouse_look_restores_after_unlock() -> void:
	rig.set_mouse_look_enabled(false)
	rig.set_mouse_look_enabled(true)
	rig.apply_mouse_motion(Vector2(120.0, -60.0))
	assert_true(rig.mouse_look_enabled)
	assert_true(not is_zero_approx(rig.yaw))
	assert_true(not is_zero_approx(rig.pitch))
