## PlayerSystem — sistema de simulação do jogador (camada Model).
##
## Opera sobre um PlayerState, consumindo comandos do CommandBus e
## emitindo eventos no EventBus. Não tem referência a câmera, animação
## ou UI — essas são responsabilidades da camada de apresentação (View).
##
## Contrato:
## - Entradas: CommandBus (move), métodos diretos (dano, repouso, consumo)
## - Saídas: PlayerState atualizado, eventos no canal PLAYER do EventBus
## - Dependências: EventBus, CommandBus, MoveCommand, PlayerState
class_name PlayerSystem
extends Resource

## EventBus usado para emitir eventos do jogador.
@export var event_bus: EventBus

## CommandBus usado para registrar handlers de comando do jogador.
@export var command_bus: CommandBus

## Estado do jogador gerado por este sistema.
var player_state: PlayerState

## Delta do último tick, usado pelo handler de movimento.
var _simulation_delta: float = 1.0 / 60.0

## Constante de movimento: velocidade máxima (m/s) do jogador.
const MAX_SPEED: float = 5.0

## Consumo de estamina por segundo ao se mover.
const STAMINA_DRAIN_PER_SEC: float = 8.0

## Restauração de estamina por segundo ao parar.
const STAMINA_REGEN_PER_SEC: float = 12.0

## Taxa de fome por segundo (aumenta com o tempo).
const HUNGER_RATE: float = 0.02

## Taxa de sede por segundo (aumenta com o tempo).
const THIRST_RATE: float = 0.03

func _init() -> void:
	player_state = PlayerState.new()

## Inicializa o sistema com os barramentos conectados.
## Chame antes de usar dispatch ou métodos que dependem dos barramentos.
func setup() -> void:
	if event_bus == null:
		event_bus = EventBus.new()
	if command_bus == null:
		command_bus = CommandBus.new()
	command_bus.register("move", _on_move_command)

## Registra o handler de comando "move" no CommandBus.
## Retorna true se o handler foi registrado com sucesso.
func register_move_handler() -> bool:
	return command_bus.register("move", _on_move_command)

## Processa um comando "move" do CommandBus.
## Atualiza posição, rotação, estamina e velocidade do jogador.
func _on_move_command(payload: Variant) -> void:
	var cmd: MoveCommand = payload as MoveCommand
	if cmd == null:
		return
	# Aplica rotação
	player_state.rotation = atan2(cmd.direction.y, cmd.direction.x)
	# Calcula velocidade baseada na intensidade
	var target_speed: float = MAX_SPEED * cmd.intensity
	if cmd.intensity > 0.0 and player_state.is_alive():
		if player_state.consume_stamina(STAMINA_DRAIN_PER_SEC * _simulation_delta):
			player_state.speed = target_speed
			# Move na direção do comando
			var move_dir := cmd.direction.normalized()
			player_state.position += move_dir * target_speed * _simulation_delta
			event_bus.emit(EventBus.Channel.PLAYER, {"type": "moved", "position": player_state.position})
	else:
		# Parado: restaura estamina
		player_state.restore_stamina(STAMINA_REGEN_PER_SEC * _simulation_delta)
		player_state.speed = 0.0

## Atualiza o estado do jogador a cada tick da simulação.
## Inclui degradação de fome/sede e eventos correspondentes.
func update(delta: float) -> void:
	_simulation_delta = delta
	if not player_state.is_alive():
		return
	# Degradação de fome e sede
	var prev_hunger: float = player_state.hunger
	var prev_thirst: float = player_state.thirst
	player_state.pass_time(HUNGER_RATE * delta, THIRST_RATE * delta)
	# Emite evento se algum nível cruzou um threshold
	if player_state.hunger >= 50.0 and prev_hunger < 50.0:
		event_bus.emit(EventBus.Channel.PLAYER, {"type": "hungry"})
	if player_state.thirst >= 50.0 and prev_thirst < 50.0:
		event_bus.emit(EventBus.Channel.PLAYER, {"type": "thirsty"})

## Aplica dano ao jogador e emite evento no EventBus.
func apply_damage(amount: float, source: String = "") -> float:
	if not player_state.is_alive():
		return player_state.health
	var remaining: float = player_state.take_damage(amount)
	event_bus.emit(EventBus.Channel.PLAYER, {
		"type": "damaged",
		"amount": amount,
		"source": source,
		"health": remaining,
	})
	if not player_state.is_alive():
		event_bus.emit(EventBus.Channel.PLAYER, {"type": "died"})
	return remaining

## Restaura vida do jogador e emite evento.
func heal(amount: float) -> float:
	var result: float = player_state.heal(amount)
	event_bus.emit(EventBus.Channel.PLAYER, {
		"type": "healed",
		"amount": amount,
		"health": result,
	})
	return result

## Consome alimento: reduz fome. Retorna o nível de fome resultante.
func eat(food_value: float) -> float:
	var result: float = player_state.consume_hunger(food_value)
	event_bus.emit(EventBus.Channel.PLAYER, {"type": "ate", "hunger": result})
	return result

## Consome água: reduz sede. Retorna o nível de sede resultante.
func drink(water_value: float) -> float:
	var result: float = player_state.consume_thirst(water_value)
	event_bus.emit(EventBus.Channel.PLAYER, {"type": "drank", "thirst": result})
	return result

## Reseta o estado do jogador para um novo jogo.
func reset() -> void:
	player_state.reset()
	event_bus.emit(EventBus.Channel.PLAYER, {"type": "reset"})
