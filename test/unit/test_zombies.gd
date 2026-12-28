extends "res://addons/gut/test.gd"

# Sample GUT tests for the ZOMBIES project.
# These tests are run by the "Godot testing" GitHub Actions workflow
# (croconut/godot-tester) on every push and pull request.

func test_addition():
	assert_eq(1 + 1, 2)

func test_string_length():
	assert_eq("zombies".length(), 7)

func test_array_contains():
	var enemies = ["zombie", "bat", "skeleton"]
	assert_true(enemies.has("zombie"))
	assert_false(enemies.has("ghost"))

func test_greater_than():
	assert_true(10 > 5)
