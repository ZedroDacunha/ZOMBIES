extends "res://addons/gut/test.gd"

func test_stick_returns_zero_inside_deadzone() -> void:
	var stick := MobileMoveStick.new()
	assert_eq(stick.calculate_stick_vector(Vector2(3.0, 3.0)), Vector2.ZERO)
	stick.free()

func test_stick_returns_full_intensity_at_radius() -> void:
	var stick := MobileMoveStick.new()
	var value: Vector2 = stick.calculate_stick_vector(Vector2(stick.radius, 0.0))
	assert_almost_eq(value.x, 1.0, 0.001)
	assert_almost_eq(value.y, 0.0, 0.001)
	stick.free()

func test_stick_preserves_diagonal_direction_and_normalizes_length() -> void:
	var stick := MobileMoveStick.new()
	var value: Vector2 = stick.calculate_stick_vector(Vector2(100.0, 100.0))
	assert_almost_eq(value.length(), 1.0, 0.001)
	assert_almost_eq(value.x, value.y, 0.001)
	stick.free()

func test_stick_clamps_input_outside_radius() -> void:
	var stick := MobileMoveStick.new()
	var value: Vector2 = stick.calculate_stick_vector(Vector2(500.0, 0.0))
	assert_almost_eq(value.length(), 1.0, 0.001)
	stick.free()
