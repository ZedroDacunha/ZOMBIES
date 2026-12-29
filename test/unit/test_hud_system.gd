## Testes do HudSystem e HudData.
##
## Verifica: atualização de dados do HUD, thresholds críticos,
## alternância de inventário e reset.
extends "res://addons/gut/test.gd"

var hud: HudSystem
var state: PlayerState
var event_bus: EventBus
var _events: Array = []

func before_each() -> void:
	state = PlayerState.new()
	event_bus = EventBus.new()
	hud = HudSystem.new()
	hud.setup(state, event_bus)
	_events = []
	event_bus.subscribe(EventBus.Channel.PLAYER, func(payload): _events.append(payload))

func after_each() -> void:
	hud = null
	state = null
	event_bus = null
	_events = []

func _find_event(event_type: String) -> Dictionary:
	for e in _events:
		if e.get("type") == event_type:
			return e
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
	assert_false(data.inventory_open)

func test_update_reads_player_state() -> void:
	state.health = 80.0
	state.stamina = 60.0
	state.hunger = 30.0
	state.thirst = 20.0
	hud.update()
	assert_eq(hud.hud_data.health_percent, 0.8)
	assert_eq(hud.hud_data.stamina_percent, 0.6)
	assert_eq(hud.hud_data.hunger_percent, 0.3)
	assert_eq(hud.hud_data.thirst_percent, 0.2)

func test_health_critical_flag() -> void:
	state.health = 25.0  # 25% < 30% threshold
	hud.update()
	assert_true(hud.hud_data.health_critical)
	assert_true(hud.is_health_critical())

func test_health_not_critical_at_normal() -> void:
	state.health = 70.0
	hud.update()
	assert_false(hud.hud_data.health_critical)
	assert_false(hud.is_health_critical())

func test_stamina_low_flag() -> void:
	state.stamina = 15.0  # 15% < 20% threshold
	hud.update()
	assert_true(hud.hud_data.stamina_low)
	assert_true(hud.is_stamina_low())

func test_stamina_not_low_when_healthy() -> void:
	state.stamina = 50.0
	hud.update()
	assert_false(hud.hud_data.stamina_low)

func test_stamina_low_false_when_dead() -> void:
	state.health = 0.0
	state.stamina = 10.0
	hud.update()
	assert_false(hud.hud_data.is_alive)
	assert_false(hud.hud_data.stamina_low)  # não avisa exaustão se morto

func test_toggle_inventory_opens_and_closes() -> void:
	assert_false(hud.inventory_open)
	var open: bool = hud.toggle_inventory()
	assert_true(open)
	assert_true(hud.inventory_open)
	assert_true(hud.hud_data.inventory_open)
	open = hud.toggle_inventory()
	assert_false(open)
	assert_false(hud.inventory_open)

func test_toggle_inventory_emits_event() -> void:
	hud.toggle_inventory()
	var e := _find_event("inventory_toggled")
	assert_true(e.is_empty() == false)
	assert_true(e.get("open"))

func test_set_inventory_open_explicit() -> void:
	hud.set_inventory_open(true)
	assert_true(hud.inventory_open)
	assert_true(hud.hud_data.inventory_open)
	hud.set_inventory_open(false)
	assert_false(hud.inventory_open)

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
	assert_false(hud.inventory_open)

func test_hud_data_reset() -> void:
	var data: HudData = HudData.new()
	data.health_percent = 0.3
	data.stamina_percent = 0.1
	data.hunger_percent = 0.8
	data.thirst_percent = 0.7
	data.health_critical = true
	data.stamina_low = true
	data.inventory_open = true
	data.reset()
	assert_eq(data.health_percent, 1.0)
	assert_eq(data.stamina_percent, 1.0)
	assert_eq(data.hunger_percent, 0.0)
	assert_eq(data.thirst_percent, 0.0)
	assert_false(data.health_critical)
	assert_false(data.stamina_low)
	assert_false(data.inventory_open)

func test_update_with_null_state_is_safe() -> void:
	hud.player_state = null
	hud.update()  # não deve crashar
	assert_eq(hud.hud_data.health_percent, 1.0)  # não alterado
