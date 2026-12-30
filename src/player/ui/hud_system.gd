## HudSystem — contrato de dados e intenções da HUD (camada View).
##
## Lê PlayerState fora dos nós visuais e publica um snapshot normalizado
## para HudView. Mantém o estado do inventário desacoplado do backend de itens.
class_name HudSystem
extends Resource

## PlayerState monitorado pelo HUD.
var player_state: PlayerState

## EventBus usado para publicar intenções de inventário.
var event_bus: EventBus

## Dados normalizados prontos para a View consumir.
var hud_data: HudData

## True se o inventário está aberto.
var inventory_open: bool = false

## Limiar de vida crítica (0.0–1.0).
@export_range(0.0, 1.0, 0.01) var critical_health_threshold: float = 0.25

## Limiar de estamina baixa (0.0–1.0).
@export_range(0.0, 1.0, 0.01) var low_stamina_threshold: float = 0.2

func _init() -> void:
	hud_data = HudData.new()

## Inicializa com o estado de simulação e o barramento de eventos.
func setup(state: PlayerState, bus: EventBus) -> void:
	player_state = state
	event_bus = bus
	update()

## Atualiza o snapshot a partir do PlayerState; não acessa corpo físico.
func update() -> void:
	if player_state == null:
		return

	var max_health: float = maxf(player_state.max_health, 0.0)
	var max_stamina: float = maxf(player_state.max_stamina, 0.0)
	hud_data.health_percent = _normalized_percent(player_state.health, max_health)
	hud_data.stamina_percent = _normalized_percent(player_state.stamina, max_stamina)
	hud_data.hunger_percent = _normalized_percent(player_state.hunger, 100.0)
	hud_data.thirst_percent = _normalized_percent(player_state.thirst, 100.0)
	hud_data.is_alive = player_state.is_alive()
	hud_data.health_critical = (
		hud_data.is_alive
		and hud_data.health_percent > 0.0
		and hud_data.health_percent <= critical_health_threshold
	)
	hud_data.stamina_low = (
		hud_data.is_alive
		and hud_data.stamina_percent <= low_stamina_threshold
	)
	hud_data.stamina_depleted = hud_data.is_alive and hud_data.stamina_percent <= 0.0
	hud_data.inventory_open = inventory_open

## Normaliza um valor sem permitir NaN, divisão por zero ou percentuais inválidos.
func _normalized_percent(value: float, maximum: float) -> float:
	if maximum <= 0.0:
		return 0.0
	return clampf(value / maximum, 0.0, 1.0)

## Alterna o inventário e retorna o novo estado.
func toggle_inventory() -> bool:
	set_inventory_open(not inventory_open)
	return inventory_open

## Define a visibilidade do inventário; repetições do mesmo estado são no-op.
func set_inventory_open(open: bool) -> void:
	if inventory_open == open:
		hud_data.inventory_open = open
		return

	inventory_open = open
	hud_data.inventory_open = open
	if event_bus == null:
		return

	# Mantém o contrato legado do canal PLAYER.
	event_bus.emit(EventBus.Channel.PLAYER, {
		"type": "inventory_toggled",
		"open": inventory_open,
	})
	# Canal próprio para o futuro sistema de inventário, sem backend de itens.
	event_bus.emit(EventBus.Channel.INVENTORY, {
		"type": "inventory_visibility_changed",
		"open": inventory_open,
	})

## Fecha apenas o inventário. Retorna true quando consumiu a intenção de cancelar.
func handle_cancel() -> bool:
	if not inventory_open:
		return false
	set_inventory_open(false)
	return true

## True se a vida está no limiar crítico.
func is_health_critical() -> bool:
	return hud_data.health_critical

## True se a estamina está baixa.
func is_stamina_low() -> bool:
	return hud_data.stamina_low

## Reseta o HUD e publica o fechamento se o inventário estava aberto.
func reset() -> void:
	set_inventory_open(false)
	hud_data.reset()
