## Testes do HudSystem e HudData.
##
## Verifica: normalização segura de vitais, thresholds críticos,
## intenções de inventário, idempotência, cancelamento e reset.
extends "res://addons/gut/test.gd"

var hud: HudSystem
var state: PlayerState
var event_bus: EventBus
var _events: Array = []
var _inventory_events: Array = []

func before_each() -> void:
	state = PlayerState.new()
	event_bus = EventBus.new()
	hud = HudSystem.new()
	hud.setup(state, event_bus)
	_events = []
	_inventory_events = []
	event_bus.subscribe(EventBus.Channel.PLAYER, func(payload): _events.append(payload))
	event_bus.subscribe(EventBus.Channel.INVENTORY, func(payload): _inventory_events.append(payload))

func after_each() -> void:
	hud = null
	state = null
	event_bus = null
	_events = []
	_inventory_events = []

func _find_event(event_type: String) -> Dictionary:
	for event_payload in _events:
		if event_payload.get("type") == event_type:
			return event_payload
	return {}

func _find_inventory_event(event_type: String) -> Dictionary:
	for event_payload in _inventory_events:
		if event_payload.get("type") == event_type:
			return event_payload
	return {}

func test_hud_data_initial_values() -> void:
	var data: HudData = HudData.new()
	assert_eq(data.health_percent, 1.0)
	assert_eq(data.stamina_percent, 1.0)
	assert_eq(data.hunger_percent, 0.0)
	assert_eq(data.thirst_percent, 0.0)
	assert_true(data.is_alive)
	assert_false(data.health_critical)
	assert_false(data.stamina_low)
	assert_false(data.stamina_depleted)
	assert_false(data.inventory_open)

func test_update_reads_player_state_as_normalized_snapshot() -> void:
	state.health = 80.0
	state.stamina = 60.0
	state.hunger = 30.0
	state.thirst = 20.0
	hud.update()
	assert_almost_eq(hud.hud_data.health_percent, 0.8, 0.0001)
	assert_almost_eq(hud.hud_data.stamina_percent, 0.6, 0.0001)
	assert_almost_eq(hud.hud_data.hunger_percent, 0.3, 0.0001)
	assert_almost_eq(hud.hud_data.thirst_percent, 0.2, 0.0001)

func test_update_clamps_negative_vitals_to_zero() -> void:
	state.health = -20.0
	state.stamina = -5.0
	hud.update()
	assert_eq(hud.hud_data.health_percent, 0.0)
	assert_eq(hud.hud_data.stamina_percent, 0.0)

func test_update_clamps_vitals_above_maximum_to_one() -> void:
	state.health = 180.0
	state.stamina = 140.0
	hud.update()
	assert_eq(hud.hud_data.health_percent, 1.0)
	assert_eq(hud.hud_data.stamina_percent, 1.0)

func test_update_supports_custom_player_vital_maximums() -> void:
	state.max_health = 200.0
	state.max_stamina = 150.0
	state.health = 100.0
	state.stamina = 75.0
	hud.update()
	assert_eq(hud.hud_data.health_percent, 0.5)
	assert_eq(hud.hud_data.stamina_percent, 0.5)

func test_zero_vitals_are_normalized_without_division_errors() -> void:
	state.max_health = 0.0
	state.max_stamina = 0.0
	state.health = 20.0
	state.stamina = 20.0
	hud.update()
	assert_eq(hud.hud_data.health_percent, 0.0)
	assert_eq(hud.hud_data.stamina_percent, 0.0)

func test_health_critical_flag() -> void:
	state.health = 25.0
	hud.update()
	assert_true(hud.hud_data.health_critical)
	assert_true(hud.is_health_critical())

func test_health_not_critical_at_normal() -> void:
	state.health = 70.0
	hud.update()
	assert_false(hud.hud_data.health_critical)
	assert_false(hud.is_health_critical())

func test_stamina_low_flag() -> void:
	state.stamina = 15.0
	hud.update()
	assert_true(hud.hud_data.stamina_low)
	assert_true(hud.is_stamina_low())

func test_stamina_depleted_flag() -> void:
	state.stamina = 0.0
	hud.update()
	assert_true(hud.hud_data.stamina_low)
	assert_true(hud.hud_data.stamina_depleted)

func test_stamina_not_low_when_healthy() -> void:
	state.stamina = 50.0
	hud.update()
	assert_false(hud.hud_data.stamina_low)
	assert_false(hud.hud_data.stamina_depleted)

func test_stamina_low_false_when_dead() -> void:
	state.health = 0.0
	state.stamina = 10.0
	hud.update()
	assert_false(hud.hud_data.is_alive)
	assert_false(hud.hud_data.stamina_low)
	assert_false(hud.hud_data.stamina_depleted)

func test_toggle_inventory_opens_and_closes() -> void:
	assert_false(hud.inventory_open)
	var is_open: bool = hud.toggle_inventory()
	assert_true(is_open)
	assert_true(hud.inventory_open)
	assert_true(hud.hud_data.inventory_open)
	is_open = hud.toggle_inventory()
	assert_false(is_open)
	assert_false(hud.inventory_open)

func test_toggle_inventory_emits_legacy_and_inventory_events() -> void:
	hud.toggle_inventory()
	var player_event: Dictionary = _find_event("inventory_toggled")
	var inventory_event: Dictionary = _find_inventory_event("inventory_visibility_changed")
	assert_false(player_event.is_empty())
	assert_true(player_event.get("open"))
	assert_false(inventory_event.is_empty())
	assert_true(inventory_event.get("open"))

func test_set_inventory_open_is_idempotent() -> void:
	hud.set_inventory_open(true)
	hud.set_inventory_open(true)
	assert_eq(_events.size(), 1)
	assert_eq(_inventory_events.size(), 1)
	hud.set_inventory_open(false)
	hud.set_inventory_open(false)
	assert_eq(_events.size(), 2)
	assert_eq(_inventory_events.size(), 2)

func test_set_inventory_open_explicit() -> void:
	hud.set_inventory_open(true)
	assert_true(hud.inventory_open)
	assert_true(hud.hud_data.inventory_open)
	hud.set_inventory_open(false)
	assert_false(hud.inventory_open)

func test_handle_cancel_closes_only_an_open_inventory() -> void:
	assert_false(hud.handle_cancel())
	assert_false(hud.inventory_open)
	hud.set_inventory_open(true)
	assert_true(hud.handle_cancel())
	assert_false(hud.inventory_open)
	assert_false(hud.hud_data.inventory_open)

func test_reset_clears_hud() -> void:
	state.health = 30.0
	state.stamina = 10.0
	hud.update()
	hud.toggle_inventory()
	hud.reset()
	assert_eq(hud.hud_data.health_percent, 1.0)
	assert_eq(hud.hud_data.stamina_percent, 1.0)
	assert_false(hud.hud_data.health_critical)
	assert_false(hud.hud_data.stamina_low)
	assert_false(hud.hud_data.stamina_depleted)
	assert_false(hud.inventory_open)

func test_hud_data_reset() -> void:
	var data: HudData = HudData.new()
	data.health_percent = 0.3
	data.stamina_percent = 0.1
	data.hunger_percent = 0.8
	data.thirst_percent = 0.7
	data.health_critical = true
	data.stamina_low = true
	data.stamina_depleted = true
	data.inventory_open = true
	data.reset()
	assert_eq(data.health_percent, 1.0)
	assert_eq(data.stamina_percent, 1.0)
	assert_eq(data.hunger_percent, 0.0)
	assert_eq(data.thirst_percent, 0.0)
	assert_false(data.health_critical)
	assert_false(data.stamina_low)
	assert_false(data.stamina_depleted)
	assert_false(data.inventory_open)

func test_update_with_null_state_is_safe() -> void:
	hud.player_state = null
	hud.update()
	assert_eq(hud.hud_data.health_percent, 1.0)
