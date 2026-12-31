## Testes do PlayerState e PlayerSystem.
##
## Verifica: estado inicial, movimento via comando, dano/cura,
## consumo de estamina, fome/sede e eventos emitidos no EventBus.
extends "res://addons/gut/test.gd"

var system: PlayerSystem
var event_bus: EventBus
var command_bus: CommandBus
var _received_events: Array = []

func before_each() -> void:
	event_bus = EventBus.new()
	command_bus = CommandBus.new()
	system = PlayerSystem.new()
	system.event_bus = event_bus
	system.command_bus = command_bus
	system.setup()
	_received_events = []
	event_bus.subscribe(EventBus.Channel.PLAYER, func(payload): _received_events.append(payload))

func after_each() -> void:
	system = null
	event_bus = null
	command_bus = null
	_received_events = []

func _find_event(event_type: String) -> Dictionary:
	for e in _received_events:
		if e.get("type") == event_type:
			return e
	return {}

func test_player_state_initial_values() -> void:
	var state: PlayerState = PlayerState.new()
	assert_eq(state.health, 100.0)
	assert_eq(state.stamina, 100.0)
	assert_eq(state.hunger, 0.0)
	assert_eq(state.thirst, 0.0)
	assert_eq(state.speed, 0.0)
	assert_true(state.is_alive())

func test_take_damage_reduces_health() -> void:
	var state: PlayerState = PlayerState.new()
	var result: float = state.take_damage(30.0)
	assert_eq(result, 70.0)
	assert_false(state.is_alive() and state.health <= 0.0)

func test_take_damage_clamps_to_zero() -> void:
	var state: PlayerState = PlayerState.new()
	state.take_damage(150.0)
	assert_eq(state.health, 0.0)
	assert_false(state.is_alive())

func test_heal_restores_health() -> void:
	var state: PlayerState = PlayerState.new()
	state.take_damage(40.0)
	var result: float = state.heal(20.0)
	assert_eq(result, 80.0)

func test_heal_clamps_to_max() -> void:
	var state: PlayerState = PlayerState.new()
	state.take_damage(30.0)
	var result: float = state.heal(200.0)
	assert_eq(result, 100.0)

func test_consume_stamina_succeeds_when_enough() -> void:
	var state: PlayerState = PlayerState.new()
	assert_true(state.consume_stamina(50.0))
	assert_eq(state.stamina, 50.0)

func test_consume_stamina_fails_when_insufficient() -> void:
	var state: PlayerState = PlayerState.new()
	state.consume_stamina(80.0)
	assert_false(state.consume_stamina(50.0))
	assert_eq(state.stamina, 20.0)

func test_move_command_updates_position() -> void:
	var cmd: MoveCommand = MoveCommand.new()
	cmd.direction = Vector2(1.0, 0.0)
	cmd.intensity = 1.0
	# Simula um tick com delta
	system._on_move_command(cmd)
	assert_true(system.player_state.position.x > 0.0)

func test_move_command_registered_on_command_bus() -> void:
	assert_true(command_bus.is_registered("move"))

func test_dispatch_move_command_moves_player() -> void:
	var cmd: MoveCommand = MoveCommand.new()
	cmd.direction = Vector2(0.0, -1.0)
	cmd.intensity = 1.0
	var ok: bool = command_bus.dispatch("move", cmd)
	assert_true(ok)
	assert_true(system.player_state.position.y < 0.0)

func test_sprint_falls_back_to_jog_when_stamina_is_empty() -> void:
	system.player_state.stamina = 0.0
	system.player_state.velocity = Vector2.RIGHT * 5.4
	system.player_state.speed = 5.4
	system.player_state.position = Vector2.ZERO
	system._simulation_delta = 1.0
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.RIGHT
	cmd.intensity = 1.0
	cmd.sprint = true
	system._on_move_command(cmd)
	assert_almost_eq(system.player_state.speed, system.locomotion.exhausted_speed, 0.001)
	assert_true(system.player_state.stamina > 0.0)

func test_move_command_does_not_move_dead_player() -> void:
	system.player_state.health = 0.0
	system.player_state.speed = 2.0
	system.player_state.position = Vector2.ZERO
	system._simulation_delta = 1.0
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.RIGHT
	cmd.intensity = 1.0
	system._on_move_command(cmd)
	assert_eq(system.player_state.speed, 0.0)
	assert_eq(system.player_state.position, Vector2.ZERO)
	assert_eq(system.player_state.stamina, 100.0)

func test_stamina_regenerates_after_move_input_is_released() -> void:
	system.player_state.stamina = 20.0
	system._simulation_delta = 1.0
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.RIGHT
	cmd.intensity = 0.0
	system._on_move_command(cmd)
	assert_eq(system.player_state.stamina, 30.0)

func test_apply_damage_emits_event() -> void:
	system.apply_damage(25.0, "zombie")
	var e := _find_event("damaged")
	assert_true(e.is_empty() == false)
	assert_eq(e.get("amount"), 25.0)
	assert_eq(e.get("source"), "zombie")

func test_apply_damage_death_emits_died_event() -> void:
	system.apply_damage(100.0)
	assert_false(system.player_state.is_alive())
	assert_true(_find_event("died").is_empty() == false)

func test_heal_emits_event() -> void:
	system.player_state.take_damage(30.0)
	system.heal(10.0)
	var e := _find_event("healed")
	assert_true(e.is_empty() == false)
	assert_eq(e.get("amount"), 10.0)

func test_eat_reduces_hunger() -> void:
	system.player_state.hunger = 80.0
	var result: float = system.eat(30.0)
	assert_eq(result, 50.0)
	assert_true(_find_event("ate").is_empty() == false)

func test_drink_reduces_thirst() -> void:
	system.player_state.thirst = 90.0
	var result: float = system.drink(40.0)
	assert_eq(result, 50.0)
	assert_true(_find_event("drank").is_empty() == false)

func test_update_increases_hunger_and_thirst() -> void:
	system.update(10.0)
	assert_true(system.player_state.hunger > 0.0)
	assert_true(system.player_state.thirst > 0.0)

func test_update_emits_hungry_event_at_threshold() -> void:
	system.player_state.hunger = 49.0
	system.update(100.0)
	assert_true(_find_event("hungry").is_empty() == false)

func test_reset_clears_state() -> void:
	system.player_state.take_damage(50.0)
	system.player_state.hunger = 50.0
	system.reset()
	assert_eq(system.player_state.health, 100.0)
	assert_eq(system.player_state.hunger, 0.0)
	assert_true(_find_event("reset").is_empty() == false)

func test_negative_food_and_water_values_do_not_increase_vitals() -> void:
	system.player_state.hunger = 40.0
	system.player_state.thirst = 55.0
	assert_eq(system.eat(-25.0), 40.0)
	assert_eq(system.drink(-35.0), 55.0)

func test_pass_time_clamps_negative_rates_and_existing_vital_bounds() -> void:
	var state := PlayerState.new()
	state.hunger = 10.0
	state.thirst = 20.0
	state.pass_time(-5.0, -8.0)
	assert_eq(state.hunger, 10.0)
	assert_eq(state.thirst, 20.0)
	state.hunger = 120.0
	state.thirst = -10.0
	state.pass_time(0.0, 0.0)
	assert_eq(state.hunger, 100.0)
	assert_eq(state.thirst, 0.0)

func test_negative_simulation_delta_does_not_reverse_movement_or_drain_stamina() -> void:
	system.player_state.position = Vector2(3.0, 4.0)
	system.player_state.speed = 2.0
	system.player_state.stamina = 50.0
	system.player_state.hunger = 20.0
	system.player_state.thirst = 30.0
	system.update(-1.0)
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.RIGHT
	cmd.intensity = 1.0
	system._on_move_command(cmd)
	assert_eq(system.player_state.position, Vector2(3.0, 4.0))
	assert_eq(system.player_state.speed, 2.0)
	assert_eq(system.player_state.stamina, 50.0)
	assert_eq(system.player_state.hunger, 20.0)
	assert_eq(system.player_state.thirst, 30.0)
	assert_true(_find_event("moved").is_empty())

func test_zero_direction_move_command_is_ignored_without_stamina_cost() -> void:
	system.player_state.position = Vector2(2.0, 3.0)
	system.player_state.speed = 1.5
	system.player_state.stamina = 50.0
	system._simulation_delta = 1.0
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.ZERO
	cmd.intensity = 1.0
	system._on_move_command(cmd)
	assert_eq(system.player_state.position, Vector2(2.0, 3.0))
	assert_eq(system.player_state.speed, 1.5)
	assert_eq(system.player_state.stamina, 50.0)
	assert_true(_find_event("moved").is_empty())

func test_acceleration_braking_and_sprint_reversal_are_gradual() -> void:
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.UP
	cmd.sprint = true
	system._simulation_delta = 1.0 / 60.0
	system._on_move_command(cmd)
	assert_true(system.player_state.speed > 0.0)
	assert_true(system.player_state.speed < system.locomotion.sprint_speed)
	for i: int in 90:
		system._on_move_command(cmd)
	var peak: float = system.player_state.speed
	cmd.direction = Vector2.DOWN
	system._on_move_command(cmd)
	assert_true(system.player_state.speed < peak)
	assert_true(system.player_state.velocity.y < 0.0)
	for i: int in 60:
		system._on_move_command(cmd)
	assert_true(system.player_state.velocity.y > 0.0)
	cmd.intensity = 0.0
	system._on_move_command(cmd)
	assert_true(system.player_state.speed > 0.0)

func test_stride_uses_distance_and_stops_at_rest() -> void:
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.UP
	system._on_move_command(cmd)
	var phase: float = system.player_state.stride_phase
	var distance: float = system.player_state.position.length()
	assert_almost_eq(phase, distance * TAU / system.locomotion.stride_length, 0.0001)
	cmd.intensity = 0.0
	for i: int in 60:
		system._on_move_command(cmd)
	phase = system.player_state.stride_phase
	system._on_move_command(cmd)
	assert_almost_eq(system.player_state.stride_phase, phase, 0.0001)

func test_head_turn_precedes_pelvis_and_large_turn_rotates_body() -> void:
	var cmd := MoveCommand.new()
	cmd.intensity = 0.0
	cmd.view_yaw = 0.35
	for i: int in 20:
		system._on_move_command(cmd)
	assert_almost_eq(system.player_state.body_yaw, 0.0, 0.001)
	assert_true(system.player_state.head_yaw > 0.0)
	assert_true(system.player_state.chest_yaw > 0.0)
	cmd.view_yaw = 1.6
	for i: int in 30:
		system._on_move_command(cmd)
	assert_true(system.player_state.body_yaw > 0.3)
	assert_true(absf(system.player_state.head_yaw) <= system.locomotion.head_limit + 0.001)

func test_sprint_drains_and_release_recovers_within_bounds() -> void:
	var cmd := MoveCommand.new()
	cmd.direction = Vector2.UP
	cmd.sprint = true
	system._on_move_command(cmd)
	var drained: float = system.player_state.stamina
	assert_true(drained < system.player_state.max_stamina)
	cmd.sprint = false
	cmd.intensity = 0.0
	for i: int in 120:
		system._on_move_command(cmd)
	assert_true(system.player_state.stamina > drained)
	assert_true(system.player_state.stamina <= system.player_state.max_stamina)

func test_crouch_requires_clearance_to_stand() -> void:
	var cmd := MoveCommand.new()
	cmd.crouch = true
	system._on_move_command(cmd)
	assert_true(system.player_state.is_crouching)
	cmd.crouch = false
	cmd.can_stand = false
	system._on_move_command(cmd)
	assert_true(system.player_state.is_crouching)
	cmd.can_stand = true
	system._on_move_command(cmd)
	assert_false(system.player_state.is_crouching)
