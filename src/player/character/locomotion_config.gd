## Parâmetros de locomoção em metros, segundos e radianos.
class_name LocomotionConfig
extends Resource

enum MovementStyle { FREE, STRAFE }

@export var movement_style: MovementStyle = MovementStyle.FREE
@export_range(0.1, 5.0) var walk_speed: float = 1.35
@export_range(0.1, 8.0) var jog_speed: float = 2.65
@export_range(0.1, 12.0) var sprint_speed: float = 5.40
@export_range(0.1, 4.0) var crouch_speed: float = 1.55
@export var accel: float = 6.5
@export var decel: float = 7.5
@export var turn_decel: float = 24.0
@export var sprint_drain: float = 14.0
@export var stamina_recovery: float = 10.0
@export var exhausted_speed: float = 1.8
@export_range(0.01, 1.0) var recovery_threshold: float = 0.20
@export var turn_threshold: float = deg_to_rad(45.0)
@export var head_limit: float = deg_to_rad(70.0)
@export var chest_limit: float = deg_to_rad(25.0)
@export var turn_frequency: float = 9.0
@export var max_turn_rate: float = deg_to_rad(210.0)
@export var stride_length: float = 1.45
@export var standing_height: float = 1.78
@export var crouching_height: float = 1.55
@export var max_step_height: float = 0.16
@export_range(0.0, 0.015, 0.001) var first_person_bob: float = 0.004
