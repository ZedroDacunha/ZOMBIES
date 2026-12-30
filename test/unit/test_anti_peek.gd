## Testes do AntiPeekSystem (FOV, occlusão, exceção de proximidade).
extends "res://addons/gut/test.gd"

var anti_peek: AntiPeekSystem

func before_each() -> void:
	anti_peek = AntiPeekSystem.new()
	anti_peek.is_third_person = true

func after_each() -> void:
	anti_peek = null

## Callable que simula um obstáculo entre origin e target.
## Bloqueia se a target estiver em uma região específica (ex: x > 15).
func _make_blocker(blocked_x: float) -> Callable:
	return func(origin: Vector2, target: Vector2) -> bool:
		return target.x < blocked_x

func test_entity_in_fov_is_visible_in_first_person() -> void:
	anti_peek.is_third_person = false
	anti_peek.field_of_view = 3.14159
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(15.0, 10.0)  # à frente, no FOV
	assert_true(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_entity_behind_player_not_visible() -> void:
	anti_peek.is_third_person = false
	var player_pos := Vector2(10.0, 10.0)
	# Entidade atrás do jogador (na direção -X, rotação 0 = olhando +X)
	var entity_pos := Vector2(5.0, 10.0)
	assert_false(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_entity_in_fov_visible_with_clear_path() -> void:
	anti_peek.occlusion_checker = func(origin: Vector2, target: Vector2) -> bool:
		return true
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(20.0, 10.0)  # à frente, caminho livre
	assert_true(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_entity_in_fov_hidden_by_obstacle() -> void:
	anti_peek.occlusion_checker = _make_blocker(15.0)  # bloqueia targets com x >= 15
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(20.0, 10.0)  # à frente mas atrás do obstáculo
	assert_false(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_entity_outside_fov_not_visible() -> void:
	anti_peek.occlusion_checker = func(origin: Vector2, target: Vector2) -> bool:
		return true
	anti_peek.field_of_view = 1.5708  # 90° total
	var player_pos := Vector2(10.0, 10.0)
	# Entidade fora do FOV de 90° (rotação 0 = olhando +X, FOV de ±45°)
	var entity_pos := Vector2(10.0, 20.0)  # diretamente acima = 90° fora
	assert_false(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_near_entity_visible_even_with_obstacle() -> void:
	# O bloqueio deve falhar para entidades próximas (excepção anti-teletransporte)
	anti_peek.near_distance = 2.5
	anti_peek.occlusion_checker = _make_blocker(0.0)  # bloqueia tudo
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(11.5, 10.0)  # distância 1.5 < 2.5
	assert_true(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_far_entity_hidden_by_obstacle() -> void:
	anti_peek.near_distance = 2.5
	anti_peek.occlusion_checker = _make_blocker(0.0)  # bloqueia tudo
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(30.0, 10.0)  # distância 20 > 2.5, bloqueado
	assert_false(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_no_occlusion_checker_assumes_clear() -> void:
	anti_peek.occlusion_checker = Callable()
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(20.0, 10.0)
	assert_true(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_filter_visible_returns_only_visible() -> void:
	anti_peek.occlusion_checker = _make_blocker(15.0)
	var player_pos := Vector2(10.0, 10.0)
	var entities: Array = [
		Vector2(12.0, 10.0),   # visível (x < 15)
		Vector2(20.0, 10.0),   # bloqueado (x >= 15)
		Vector2(5.0, 10.0),    # fora do FOV (atrás)
		Vector2(13.0, 11.0),   # visível (x < 15, no FOV)
	]
	var visible: Array = anti_peek.filter_visible(player_pos, 0.0, entities)
	assert_eq(visible.size(), 2)
	assert_true(visible.has(Vector2(12.0, 10.0)))
	assert_true(visible.has(Vector2(13.0, 11.0)))

func test_first_person_ignores_occlusion() -> void:
	anti_peek.is_third_person = false
	anti_peek.occlusion_checker = _make_blocker(0.0)  # bloqueia tudo
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(20.0, 10.0)
	# Em 1ª pessoa, occlusão não se aplica — só FOV
	assert_true(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_entity_at_player_position_is_visible() -> void:
	var player_pos := Vector2(10.0, 10.0)
	var entity_pos := Vector2(10.0, 10.0)
	assert_true(anti_peek.is_visible(player_pos, 0.0, entity_pos))

func test_is_in_fov_direct() -> void:
	anti_peek.field_of_view = 3.14159  # 180°
	var player_pos := Vector2(10.0, 10.0)
	assert_true(anti_peek.is_in_fov(player_pos, 0.0, Vector2(20.0, 10.0)))
	assert_true(anti_peek.is_in_fov(player_pos, 0.0, Vector2(10.0, 15.0)))
	assert_false(anti_peek.is_in_fov(player_pos, 0.0, Vector2(5.0, 10.0)))
