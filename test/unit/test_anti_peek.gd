## Testes do AntiPeekSystem (FOV horizontal, raycast injetado e exceção de proximidade).
extends "res://addons/gut/test.gd"

var anti_peek: AntiPeekSystem
var generated_entities: Array[Node3D] = []

func before_each() -> void:
	anti_peek = AntiPeekSystem.new()
	anti_peek.is_third_person = true

func after_each() -> void:
	for entity in generated_entities:
		if is_instance_valid(entity):
			if entity.get_parent() == self:
				remove_child(entity)
			entity.free()
	generated_entities.clear()
	anti_peek = null

func _player_position() -> Vector3:
	return Vector3(0.0, 0.0, 0.0)

func _forward() -> Vector3:
	return Vector3(0.0, 0.0, -1.0)

func test_entity_in_front_is_visible_in_first_person() -> void:
	anti_peek.is_third_person = false
	var entity := Vector3(0.0, 1.0, -5.0)
	assert_true(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_entity_in_front_is_visible_when_path_is_clear() -> void:
	anti_peek.occlusion_checker = func(origin: Vector3, target: Vector3, target_rid: RID) -> bool:
		return true
	var entity := Vector3(0.0, 1.0, -10.0)
	assert_true(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_entity_behind_player_is_not_visible() -> void:
	var entity := Vector3(0.0, 1.0, 5.0)
	assert_false(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_entity_outside_horizontal_fov_is_not_visible() -> void:
	anti_peek.field_of_view = deg_to_rad(90.0)
	var entity := Vector3(5.0, 1.0, 0.0)
	assert_false(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_horizontal_fov_includes_boundary() -> void:
	anti_peek.field_of_view = PI * 0.5
	var boundary_direction := Vector3(sin(PI * 0.25), 0.0, -cos(PI * 0.25))
	var entity := boundary_direction * 10.0
	assert_true(anti_peek.is_in_fov(_player_position(), _forward(), entity))

func test_entity_hidden_when_3d_occlusion_checker_reports_blocked_path() -> void:
	anti_peek.occlusion_checker = func(origin: Vector3, target: Vector3, target_rid: RID) -> bool:
		return false
	var entity := Vector3(0.0, 1.0, -10.0)
	assert_false(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_near_entity_ignores_occlusion() -> void:
	anti_peek.near_distance = 2.5
	anti_peek.occlusion_checker = func(origin: Vector3, target: Vector3, target_rid: RID) -> bool:
		return false
	var entity := Vector3(0.0, 1.0, -2.0)
	assert_true(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_first_person_does_not_apply_anti_peek_occlusion() -> void:
	anti_peek.is_third_person = false
	anti_peek.occlusion_checker = func(origin: Vector3, target: Vector3, target_rid: RID) -> bool:
		return false
	var entity := Vector3(0.0, 1.0, -10.0)
	assert_true(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_missing_occlusion_checker_defaults_to_clear_path() -> void:
	anti_peek.occlusion_checker = Callable()
	var entity := Vector3(0.0, 1.0, -10.0)
	assert_true(anti_peek.is_visible(_player_position(), Vector3(0.0, 1.68, 0.0), _forward(), entity, RID()))

func test_zero_horizontal_direction_is_not_visible() -> void:
	assert_false(anti_peek.is_in_fov(_player_position(), Vector3.ZERO, Vector3(0.0, 1.0, -5.0)))

func test_filter_visible_returns_only_valid_visible_entities() -> void:
	var clear_target := Node3D.new()
	clear_target.position = Vector3(0.0, 1.0, -5.0)
	var rear_target := Node3D.new()
	rear_target.position = Vector3(0.0, 1.0, 5.0)
	add_child(clear_target)
	add_child(rear_target)
	generated_entities.append(clear_target)
	generated_entities.append(rear_target)
	var entities: Array[Node3D] = [clear_target, rear_target]
	anti_peek.occlusion_checker = func(origin: Vector3, target: Vector3, target_rid: RID) -> bool:
		return true
	var visible := anti_peek.filter_visible(
		_player_position(),
		Vector3(0.0, 1.68, 0.0),
		_forward(),
		entities
	)
	assert_eq(visible.size(), 1)
	assert_eq(visible[0], clear_target)

func test_filter_visible_skips_entities_not_in_scene_tree() -> void:
	var detached_target := Node3D.new()
	generated_entities.append(detached_target)
	var entities: Array[Node3D] = [detached_target]
	var visible := anti_peek.filter_visible(
		_player_position(),
		Vector3(0.0, 1.68, 0.0),
		_forward(),
		entities
	)
	assert_true(visible.is_empty())
