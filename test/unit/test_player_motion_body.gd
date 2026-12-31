extends "res://addons/gut/test.gd"

const BodyMotion = preload("res://src/player/character/player_motion_body.gd")
const Settings = preload("res://src/player/character/locomotion_config.gd")
var fixture: Node3D

func before_each() -> void:
	fixture = Node3D.new()
	add_child(fixture)

func after_each() -> void:
	fixture.free()

func _box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.position = center
	body.add_child(collider)
	fixture.add_child(body)

func _player() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 1.78
	collider.name = "PlayerCollision"
	collider.shape = shape
	collider.position.y = shape.height * 0.5
	body.add_child(collider)
	fixture.add_child(body)
	body.position.y = 0.005
	return body

func test_step_raises_body_without_crossing_height_limit() -> void:
	_box(Vector3(0, -0.1, 0), Vector3(5, 0.2, 5))
	_box(Vector3(0, 0.06, -1), Vector3(3, 0.12, 1))
	var body := _player()
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i: int in 55:
		body.velocity = Vector3(0, -0.1, -1.8)
		if not BodyMotion.try_step(body, Vector3(0, 0, -0.03), 0.16):
			body.move_and_slide()
		await get_tree().physics_frame
	assert_true(body.position.z < -0.65, "Posição final %s" % body.position)
	assert_true(body.position.y <= 0.17)

func test_stand_requires_space_above_crouched_capsule() -> void:
	_box(Vector3(0, -0.1, 0), Vector3(5, 0.2, 5))
	_box(Vector3(0, 1.75, 0), Vector3(3, 0.2, 3))
	var body := _player()
	BodyMotion.set_crouching(body, true, Settings.new())
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(BodyMotion.can_stand(body, 1.78))
	body.position.x = 2.5
	await get_tree().physics_frame
	assert_true(BodyMotion.can_stand(body, 1.78))

func test_capsule_fits_both_door_widths() -> void:
	for index: int in 2:
		var width: float = 0.80 if index == 0 else 0.90
		var center_x: float = float(index) * 6.0
		_box(Vector3(center_x - width * 0.5 - 1.0, 1.1, 0), Vector3(2.0, 2.2, 0.2))
		_box(Vector3(center_x + width * 0.5 + 1.0, 1.1, 0), Vector3(2.0, 2.2, 0.2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for index: int in 2:
		var body := _player()
		body.position = Vector3(float(index) * 6.0, 0.01, 1.0)
		assert_false(body.test_move(body.global_transform, Vector3(0, 0, -2.0)))
