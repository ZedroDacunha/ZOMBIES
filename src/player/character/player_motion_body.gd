## Adaptador físico do CharacterBody3D para agachamento e degraus baixos.
class_name PlayerMotionBody
extends RefCounted

const LocomotionSettings = preload("res://src/player/character/locomotion_config.gd")

static func can_stand(body: CharacterBody3D, height: float) -> bool:
	var collider := body.get_node_or_null("PlayerCollision") as CollisionShape3D
	if collider == null or not collider.shape is CapsuleShape3D or not body.is_inside_tree():
		return false
	var capsule := (collider.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	capsule.height = maxf(height, capsule.radius * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = body.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, capsule.height * 0.5 + 0.003, 0))
	query.exclude = [body.get_rid()]
	query.collision_mask = body.collision_mask
	return body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

static func set_crouching(body: CharacterBody3D, crouching: bool, config: LocomotionSettings) -> void:
	var collider := body.get_node_or_null("PlayerCollision") as CollisionShape3D
	if collider == null or not collider.shape is CapsuleShape3D:
		return
	var capsule := collider.shape as CapsuleShape3D
	var height: float = config.crouching_height if crouching else config.standing_height
	if is_equal_approx(capsule.height, height):
		return
	capsule.height = maxf(height, capsule.radius * 2.0)
	collider.position.y = capsule.height * 0.5

## Tenta elevar o corpo apenas quando o percurso horizontal está bloqueado.
static func try_step(body: CharacterBody3D, horizontal: Vector3, height: float) -> bool:
	if not body.is_on_floor() or horizontal.length_squared() < 0.000001 or height <= 0.0:
		return false
	var start: Transform3D = body.global_transform
	if not body.test_move(start, horizontal):
		return false
	var raised: Transform3D = start
	raised.origin.y += height
	if body.test_move(start, Vector3.UP * height) or body.test_move(raised, horizontal):
		return false
	raised.origin += horizontal
	var landing := KinematicCollision3D.new()
	if not body.test_move(raised, Vector3.DOWN * (height + 0.025), landing):
		return false
	# A borda arredondada da cápsula pode tocar a quina antes do topo plano.
	if landing.get_normal().dot(Vector3.UP) < 0.10:
		return false
	raised.origin += landing.get_travel()
	var rise: float = raised.origin.y - start.origin.y
	if rise <= 0.005 or rise > height + 0.001:
		return false
	body.global_transform = raised
	body.velocity.y = 0.0
	return true
