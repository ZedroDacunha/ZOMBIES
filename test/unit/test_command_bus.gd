## Testes do CommandBus e do comando MoveCommand.
extends "res://addons/gut/test.gd"

var bus: CommandBus

## Variáveis de instância: lambdas em GDScript capturam variáveis locais
## por valor, mas podem mutar variáveis de instância.
var _received: Variant = "unset"
var _moved_direction: Vector2 = Vector2.ZERO
var _event_hits: int = 0

func before_each() -> void:
	bus = CommandBus.new()
	_received = "unset"
	_moved_direction = Vector2.ZERO
	_event_hits = 0

func after_each() -> void:
	bus = null

func test_register_and_dispatch_calls_handler() -> void:
	var calls: Array = []
	bus.register("move", func(payload): calls.append(payload))
	var ok: bool = bus.dispatch("move", "forward")
	assert_true(ok)
	assert_eq(calls.size(), 1)
	assert_eq(calls[0], "forward")

func test_dispatch_unregistered_command_returns_false() -> void:
	assert_false(bus.dispatch("attack"))

func test_register_invalid_handler_returns_false() -> void:
	assert_false(bus.register("bad", Callable()))

func test_unregister_removes_command() -> void:
	bus.register("build", func(_p): pass)
	assert_true(bus.is_registered("build"))
	bus.unregister("build")
	assert_false(bus.is_registered("build"))

func test_is_registered_reflects_state() -> void:
	assert_false(bus.is_registered("equip"))
	bus.register("equip", func(_p): pass)
	assert_true(bus.is_registered("equip"))

func test_list_commands_returns_registered() -> void:
	bus.register("a", func(_p): pass)
	bus.register("b", func(_p): pass)
	var commands: Array = bus.list_commands()
	assert_true(commands.has("a"))
	assert_true(commands.has("b"))

func test_dispatch_without_payload_uses_null() -> void:
	bus.register("ping", func(payload): _received = payload)
	bus.dispatch("ping")
	assert_eq(_received, null)

func test_move_command_defaults() -> void:
	var cmd: MoveCommand = MoveCommand.new()
	assert_eq(cmd.direction, Vector2(0.0, -1.0))
	assert_eq(cmd.intensity, 1.0)

func test_move_command_custom_values() -> void:
	var cmd: MoveCommand = MoveCommand.new()
	cmd.direction = Vector2(1.0, 0.0)
	cmd.intensity = 0.5
	assert_eq(cmd.direction, Vector2(1.0, 0.0))
	assert_eq(cmd.intensity, 0.5)

func test_full_flow_command_to_event() -> void:
	# Fluxo completo: comando do jogador -> handler -> evento no EventBus.
	var event_bus: EventBus = EventBus.new()
	bus.register("move", func(payload: Variant) -> void:
		var cmd: MoveCommand = payload as MoveCommand
		if cmd != null:
			_moved_direction = cmd.direction
			event_bus.emit(EventBus.Channel.PLAYER, "moved")
	)
	var cmd: MoveCommand = MoveCommand.new()
	cmd.direction = Vector2(0.0, 1.0)
	bus.dispatch("move", cmd)
	assert_eq(_moved_direction, Vector2(0.0, 1.0))
	event_bus.subscribe(EventBus.Channel.PLAYER, func(_p): _event_hits += 1)
	bus.dispatch("move", cmd)
	assert_eq(_event_hits, 1)
