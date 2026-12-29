## Testes do EventBus (canais tipados).
## Isolado: instancia o EventBus e injeta entradas via subscribe/emit.
extends "res://addons/gut/test.gd"

var bus: EventBus

func before_each() -> void:
	bus = EventBus.new()

func after_each() -> void:
	bus = null

func test_emit_reaches_subscriber() -> void:
	var received: Array = []
	bus.subscribe(EventBus.Channel.PLAYER, func(payload): received.append(payload))
	bus.emit(EventBus.Channel.PLAYER, "move")
	assert_eq(received.size(), 1)
	assert_eq(received[0], "move")

func test_multiple_subscribers_receive_event() -> void:
	var hits: int = 0
	bus.subscribe(EventBus.Channel.ZOMBIE, func(_p): hits += 1)
	bus.subscribe(EventBus.Channel.ZOMBIE, func(_p): hits += 1)
	bus.emit(EventBus.Channel.ZOMBIE, 1)
	assert_eq(hits, 2)

func test_unsubscribe_stops_delivery() -> void:
	var hits: int = 0
	var callback: Callable = func(_p): hits += 1
	bus.subscribe(EventBus.Channel.WEATHER, callback)
	bus.emit(EventBus.Channel.WEATHER, "rain")
	bus.unsubscribe(EventBus.Channel.WEATHER, callback)
	bus.emit(EventBus.Channel.WEATHER, "rain")
	assert_eq(hits, 1)

func test_invalid_channel_emit_is_noop() -> void:
	var hits: int = 0
	# Canal inválido (fora do enum) não deve entregar nem warning fatal.
	bus.emit(999 as EventBus.Channel, "x")
	# Nenhum subscribe possível em canal inválido; apenas garantir não crasha.
	assert_eq(hits, 0)

func test_all_channels_are_valid() -> void:
	for channel in EventBus.Channel:
		assert_true(bus.is_valid_channel(channel))

func test_payload_can_be_any_variant() -> void:
	var received: Variant = null
	bus.subscribe(EventBus.Channel.INVENTORY, func(payload): received = payload)
	var payloads: Array = [42, "text", [1, 2, 3], {"a": 1}, Vector2(1, 2), true]
	for payload in payloads:
		bus.emit(EventBus.Channel.INVENTORY, payload)
	# O último payload enviado deve ser o recebido.
	assert_eq(received, true)
