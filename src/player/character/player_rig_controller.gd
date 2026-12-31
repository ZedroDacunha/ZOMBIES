## Aplica a pose procedural a um Skeleton3D com nomes humanoides.
class_name PlayerRigController
extends RefCounted

var skeleton: Skeleton3D
var _idle_time: float = 0.0
var _pivot_phase: float = 0.0
var _crouch: float = 0.0

func _init(target: Skeleton3D = null) -> void:
	skeleton = target

func pose(state: PlayerState, delta: float) -> void:
	if skeleton == null:
		return
	var dt: float = maxf(delta, 0.0)
	_idle_time += dt * lerpf(1.3, 3.4, 1.0 - clampf(state.stamina / maxf(state.max_stamina, 1.0), 0.0, 1.0))
	if state.is_pivoting:
		_pivot_phase = fposmod(_pivot_phase + dt * 5.5, TAU)
	else:
		_pivot_phase = 0.0
	var amplitude: float = state.speed_ratio
	var swing: float = sin(state.stride_phase) * amplitude * 0.85
	var pivot: float = sin(_pivot_phase) * 0.15 if state.is_pivoting else 0.0
	_crouch = move_toward(_crouch, 1.0 if state.is_crouching else 0.0, dt * 5.0)
	var crouch: float = 0.72 * _crouch
	var gait: float = clampf(state.speed / 0.6, 0.0, 1.0)
	var hip_drop: float = lerpf(-0.13 * gait, -0.212, _crouch)
	for side: String in ["Left", "Right"]:
		var phase: float = fposmod(state.stride_phase / TAU + (0.5 if side == "Right" else 0.0), 1.0)
		var angles: Vector3 = _leg_angles(phase, state.stride_length, -state.move_dir_local.y, gait, hip_drop)
		angles = angles.lerp(Vector3(crouch, -2.0 * crouch, crouch), _crouch)
		var side_sign: float = 1.0 if side == "Left" else -1.0
		_rotate(side + "UpperLeg", angles.x + pivot * side_sign, 0, swing * state.move_dir_local.x * side_sign * 0.35)
		_rotate(side + "LowerLeg", angles.y, 0, 0)
		_rotate(side + "Foot", angles.z, 0, 0)
	_rotate("LeftUpperArm", -swing * 0.75, 0, -0.08)
	_rotate("RightUpperArm", swing * 0.75, 0, 0.08)
	_rotate("LeftLowerArm", 0.14, 0, 0)
	_rotate("RightLowerArm", 0.14, 0, 0)
	var lean: float = clampf(-state.acceleration_local.y * 0.018, -0.15, 0.15)
	var bank: float = clampf(-state.acceleration_local.x * 0.018, -0.14, 0.14)
	_rotate("Hips", 0, sin(state.stride_phase) * 0.035 * amplitude, bank * 0.25)
	_rotate("Spine", lean + crouch * 0.15, 0, bank * 0.75)
	_rotate("Chest", sin(_idle_time) * 0.012, state.chest_yaw * 0.65 - swing * 0.045, 0)
	_rotate("UpperChest", 0, state.chest_yaw * 0.35, 0)
	_rotate("Neck", 0, state.head_yaw * 0.25, 0)
	_rotate("Head", 0, state.head_yaw * 0.75, 0)
	var hips: int = skeleton.find_bone("Hips")
	if hips >= 0:
		var rest: Vector3 = skeleton.get_bone_rest(hips).origin
		var bob: float = -absf(sin(state.stride_phase)) * 0.018 * amplitude
		var hip_height: float = maxf(skeleton.get_bone_global_rest(hips).origin.y, 0.01)
		var parent: int = skeleton.get_bone_parent(hips)
		var parent_basis: Basis = skeleton.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
		var offset: Vector3 = parent_basis.inverse() * Vector3(0, (bob + hip_drop) * hip_height / 0.96, 0)
		skeleton.set_bone_pose_position(hips, rest + offset)

## Dois segmentos resolvem o apoio no plano sagital. No apoio, o pé percorre
## a distância inversa à do corpo; no balanço, retorna acima do piso.
func _leg_angles(phase: float, stride: float, forward: float, gait: float, hip_drop: float) -> Vector3:
	const UPPER: float = 0.43
	const LOWER: float = 0.425
	const STANCE: float = 0.60
	var z: float
	var lift: float = 0.0
	if phase < STANCE:
		z = (phase - STANCE * 0.5) * stride
	else:
		var t: float = (phase - STANCE) / (1.0 - STANCE)
		z = lerpf(STANCE * 0.5, -STANCE * 0.5, smoothstep(0.0, 1.0, t)) * stride
		lift = sin(t * PI) * 0.075 * gait
	z *= forward * gait
	var down: float = maxf(0.1, 0.94 + hip_drop - 0.085 - lift)
	var cosine: float = clampf((down * down + z * z - UPPER * UPPER - LOWER * LOWER) / (2.0 * UPPER * LOWER), -1.0, 1.0)
	var knee: float = -acos(cosine)
	var hip: float = atan2(-z, down) - atan2(LOWER * sin(knee), UPPER + LOWER * cos(knee))
	return Vector3(hip, knee, -hip - knee)

func _rotate(bone: String, x: float, y: float, z: float) -> void:
	var index: int = skeleton.find_bone(bone)
	if index >= 0:
		var rest: Quaternion = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
		var global_rest: Quaternion = skeleton.get_bone_global_rest(index).basis.orthonormalized().get_rotation_quaternion()
		var motion := Quaternion.from_euler(Vector3(x, y, z))
		skeleton.set_bone_pose_rotation(index, rest * global_rest.inverse() * motion * global_rest)
