## Testes do CameraRig (1ª/3ª pessoa, transição, cálculo de posição).
extends "res://addons/gut/test.gd"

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
	assert_eq(result.x, pos.x - rig.third_person_distance)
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
