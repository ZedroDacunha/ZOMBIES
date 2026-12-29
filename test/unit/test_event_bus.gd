## Testes do EventBus (canais tipados).
## Isolado: instancia o EventBus e injeta entradas via subscribe/emit.
extends "res://addons/gut/test.gd"

var bus: EventBus

## Contadores de instância: lambdas em GDScript capturam variáveis locais
## por valor, mas podem mutar variáveis de instância.
var _hits: int = 0
var _received: Array = []
var _payload: Variant = null

func before_each() -> void:
	bus = EventBus.new()
	_hits = 0
	_received = []
	_payload = null

func after_each() -> void:
	bus = null

func test_emit_reaches_subscriber() -> void:
	bus.subscribe(EventBus.Channel.PLAYER, func(payload): _received.append(payload))
	bus.emit(EventBus.Channel.PLAYER, "move")
	assert_eq(_received.size(), 1)
	assert_eq(_received[0], "move")

func test_multiple_subscribers_receive_event() -> void:
	bus.subscribe(EventBus.Channel.ZOMBIE, func(_p): _hits += 1)
	bus.subscribe(EventBus.Channel.ZOMBIE, func(_p): _hits += 1)
	bus.emit(EventBus.Channel.ZOMBIE, 1)
	assert_eq(_hits, 2)

func test_unsubscribe_stops_delivery() -> void:
	bus.subscribe(EventBus.Channel.WEATHER, _inc_hits)
	bus.emit(EventBus.Channel.WEATHER, "rain")
	bus.unsubscribe(EventBus.Channel.WEATHER, _inc_hits)
	bus.emit(EventBus.Channel.WEATHER, "rain")
	assert_eq(_hits, 1)

func _inc_hits(_p: Variant) -> void:
	_hits += 1

func test_invalid_channel_emit_is_noop() -> void:
	# Canal inválido (fora do enum) não deve entregar nem crashar.
	bus.emit(999 as EventBus.Channel, "x")
	assert_eq(_hits, 0)

func test_all_channels_are_valid() -> void:
	var channels: Array = [
		EventBus.Channel.WORLD,
		EventBus.Channel.PLAYER,
		EventBus.Channel.ZOMBIE,
		EventBus.Channel.INVENTORY,
		EventBus.Channel.WEATHER,
		EventBus.Channel.ECONOMY,
		EventBus.Channel.NPC,
	]
	for channel in channels:
		assert_true(bus.is_valid_channel(channel))

func test_payload_can_be_any_variant() -> void:
	bus.subscribe(EventBus.Channel.INVENTORY, func(payload): _payload = payload)
	var payloads: Array = [42, "text", [1, 2, 3], {"a": 1}, Vector2(1, 2), true]
	for payload in payloads:
		bus.emit(EventBus.Channel.INVENTORY, payload)
	# O último payload enviado deve ser o recebido.
	assert_eq(_payload, true)
