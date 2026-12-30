## CameraRig — estado independente de orientação e modos da câmera.
class_name CameraRig
extends Resource

enum Mode { FIRST_PERSON, THIRD_PERSON }

@export var mode: Mode = Mode.THIRD_PERSON
@export var eye_height: float = 1.68
@export var third_person_distance: float = 3.6
@export var third_person_height: float = 1.58
@export var shoulder_offset: float = 0.42
@export var transition_speed: float = 12.0
@export var mouse_sensitivity: float = 0.0025
@export var first_person_pitch_limit: float = 85.0
@export var third_person_pitch_limit: float = 75.0

## Bloqueia apenas o controle de orientação pelo mouse (ex.: UI aberta).
var mouse_look_enabled: bool = true

var yaw: float = 0.0
var pitch: float = 0.0
var camera_position: Vector2 = Vector2.ZERO
var first_person_position: Vector2 = Vector2.ZERO
var third_person_position: Vector2 = Vector2.ZERO

func apply_mouse_motion(relative: Vector2) -> void:
	if not mouse_look_enabled:
		return
	yaw = wrapf(yaw - relative.x * mouse_sensitivity, -PI, PI)
	pitch -= relative.y * mouse_sensitivity
	var limit_degrees: float = first_person_pitch_limit if is_first_person() else third_person_pitch_limit
	var limit_radians: float = deg_to_rad(limit_degrees)
	pitch = clampf(pitch, -limit_radians, limit_radians)

## Habilita ou bloqueia a rotação da câmera pelo mouse.
func set_mouse_look_enabled(enabled: bool) -> void:
	mouse_look_enabled = enabled

func set_mode(new_mode: Mode) -> void:
	# A troca de perspectiva não altera a orientação atual.
	mode = new_mode

func toggle() -> Mode:
	set_mode(Mode.FIRST_PERSON if mode == Mode.THIRD_PERSON else Mode.THIRD_PERSON)
	return mode

func get_forward_direction() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()

func get_right_direction() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()

func compute_camera_position(player_pos: Vector2, player_rot: float) -> Vector2:
	var back_dir := Vector2(-cos(player_rot), -sin(player_rot))
	return player_pos if is_first_person() else player_pos + back_dir * third_person_distance

func update_camera(player_pos: Vector2, player_rot: float, delta: float) -> Vector2:
	var target := compute_camera_position(player_pos, player_rot)
	if is_first_person():
		first_person_position = target
	else:
		third_person_position = target
	var weight: float = 1.0 - exp(-transition_speed * maxf(delta, 0.0))
	camera_position = camera_position.lerp(target, weight)
	return camera_position

func is_first_person() -> bool:
	return mode == Mode.FIRST_PERSON

func is_third_person() -> bool:
	return mode == Mode.THIRD_PERSON
