## HudSystem — sistema de HUD diegético (camada Apresentação/View).
##
## Lê o PlayerState e expone os valores que a interface diegética precisa:
## vida, estamina, fome, sede, e estado do inventário. O HUD em si é
## mínimo — apenas indicadores discretos de vida/estamina e um botão
## de inventário, conforme o PLAN.md (tudo o resto é diegético).
##
## Contrato:
## - Entradas: PlayerState (via referência), eventos de estado
## - Saídas: HudData com valores prontos para renderização
## - Dependências: PlayerState, EventBus (canal PLAYER)
class_name HudSystem
extends Resource

## PlayerState monitorado pelo HUD.
var player_state: PlayerState

## EventBus usado para se registrar a mudanças de estado.
var event_bus: EventBus

## Dados de HUD prontos para a View consumir.
var hud_data: HudData

## True se o inventário está aberto.
var inventory_open: bool = false

## Limiar de vida para alerta crítico (0.0–1.0, 0.3 = 30%).
@export var critical_health_threshold: float = 0.3

## Limiar de estamina para alerta de exaustão.
@export var low_stamina_threshold: float = 0.2

func _init() -> void:
	hud_data = HudData.new()

## Inicializa o sistema com referências aos barramentos e estado.
func setup(state: PlayerState, bus: EventBus) -> void:
	player_state = state
	event_bus = bus
	update()

## Atualiza os dados do HUD a partir do PlayerState atual.
## Chame a cada tick ou após mudanças de estado.
func update() -> void:
	if player_state == null:
		return
	hud_data.health_percent = player_state.health / 100.0
	hud_data.stamina_percent = player_state.stamina / 100.0
	hud_data.hunger_percent = player_state.hunger / 100.0
	hud_data.thirst_percent = player_state.thirst / 100.0
	hud_data.is_alive = player_state.is_alive()
	hud_data.health_critical = hud_data.health_percent <= critical_health_threshold
	hud_data.stamina_low = hud_data.stamina_percent <= low_stamina_threshold and hud_data.is_alive

## Alterna o estado do inventário. Retorna o novo estado.
func toggle_inventory() -> bool:
	inventory_open = not inventory_open
	hud_data.inventory_open = inventory_open
	if event_bus != null:
		event_bus.emit(EventBus.Channel.PLAYER, {
			"type": "inventory_toggled",
			"open": inventory_open,
		})
	return inventory_open

## Define o estado do inventário explicitamente.
func set_inventory_open(open: bool) -> void:
	inventory_open = open
	hud_data.inventory_open = open

## True se a vida está no limiar crítico.
func is_health_critical() -> bool:
	return hud_data.health_critical

## True se a estamina está baixa.
func is_stamina_low() -> bool:
	return hud_data.stamina_low

## Reseta o HUD para estado inicial.
func reset() -> void:
	inventory_open = false
	hud_data.reset()
	update()
