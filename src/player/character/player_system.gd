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

const LocomotionSettings = preload("res://src/player/character/locomotion_config.gd")

## EventBus usado para emitir eventos do jogador.
@export var event_bus: EventBus

## CommandBus usado para registrar handlers de comando do jogador.
@export var command_bus: CommandBus

## Estado do jogador gerado por este sistema.
var player_state: PlayerState
@export var locomotion: LocomotionSettings = LocomotionSettings.new()
var _previous_position: Vector2 = Vector2.ZERO
var _phase_before_move: float = 0.0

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

## Aceleração da velocidade ao iniciar o movimento (1/s).
const ACCEL_RATE: float = 8.0

## Desaceleração da velocidade ao parar (1/s).
const DECEL_RATE: float = 10.0

## Suavidade da rotação do corpo (1/s). Quanto maior, mais rápido vira.
const ROTATION_SMOOTH: float = 12.0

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
## Atualiza posição, rotação, estamina e velocidade do jogador com
## aceleração/desaceleração e rotação suaves (movimento natural).
func _on_move_command(payload: Variant) -> void:
	var cmd: MoveCommand = payload as MoveCommand
	if cmd == null or _simulation_delta <= 0.0:
		return
	var has_intent: bool = cmd.intensity > 0.0
	if has_intent and cmd.direction.length_squared() <= 0.000001:
		return
	var dt: float = _simulation_delta
	var alive: bool = player_state.is_alive()
	if player_state.stamina <= 0.0:
		player_state.is_exhausted = true
	player_state.is_crouching = cmd.crouch or (player_state.is_crouching and not cmd.can_stand)
	var sprinting: bool = alive and has_intent and cmd.sprint and not player_state.is_crouching and not player_state.is_exhausted
	var target_speed: float = locomotion.jog_speed
	if cmd.walk:
		target_speed = locomotion.walk_speed
	if sprinting:
		target_speed = locomotion.sprint_speed
		player_state.stamina = maxf(0.0, player_state.stamina - locomotion.sprint_drain * dt)
	elif alive:
		player_state.restore_stamina(locomotion.stamina_recovery * dt)
		if player_state.stamina >= player_state.max_stamina * locomotion.recovery_threshold:
			player_state.is_exhausted = false
	if player_state.is_crouching:
		target_speed = locomotion.crouch_speed
	elif player_state.is_exhausted:
		target_speed = minf(target_speed, locomotion.exhausted_speed)
	var target := Vector2.ZERO
	if alive and has_intent:
		target = cmd.direction.normalized() * target_speed * clampf(cmd.intensity, 0.0, 1.0)
	var old_velocity: Vector2 = player_state.velocity
	var rate: float = locomotion.accel if target.length() > old_velocity.length() else locomotion.decel
	if target.length_squared() > 0.0 and old_velocity.dot(target) < 0.0:
		rate = locomotion.turn_decel
		# Primeiro freia até zero, evitando inverter a velocidade em um salto.
		player_state.velocity = old_velocity.move_toward(Vector2.ZERO, rate * dt)
	else:
		player_state.velocity = old_velocity.move_toward(target, maxf(rate, 0.01) * dt)
	player_state.speed = player_state.velocity.length()
	player_state.acceleration_local = ((player_state.velocity - old_velocity) / dt).rotated(player_state.body_yaw)
	_update_body_turn(cmd, dt)
	player_state.move_dir_local = player_state.velocity.rotated(player_state.body_yaw).normalized()
	player_state.speed_ratio = clampf(player_state.speed / maxf(locomotion.sprint_speed, 0.01), 0.0, 1.0)
	_previous_position = player_state.position
	_phase_before_move = player_state.stride_phase
	var displacement: Vector2 = player_state.velocity * dt
	player_state.position += displacement
	_advance_stride(displacement.length())
	if displacement.length_squared() > 0.0:
		event_bus.emit(EventBus.Channel.PLAYER, {"type": "moved", "position": player_state.position})

func _update_body_turn(cmd: MoveCommand, dt: float) -> void:
	var state: PlayerState = player_state
	var face_view: bool = cmd.face_view or locomotion.movement_style == LocomotionSettings.MovementStyle.STRAFE
	var target_yaw: float = state.body_yaw
	if face_view:
		target_yaw = cmd.view_yaw
	elif state.speed > 0.12:
		target_yaw = atan2(-state.velocity.x, -state.velocity.y)
	else:
		var look_delta: float = wrapf(cmd.view_yaw - state.body_yaw, -PI, PI)
		if absf(look_delta) > locomotion.turn_threshold:
			target_yaw = cmd.view_yaw - signf(look_delta) * locomotion.turn_threshold * 0.45
	var error: float = wrapf(target_yaw - state.body_yaw, -PI, PI)
	var frequency: float = maxf(locomotion.turn_frequency, 0.01)
	var acceleration: float = frequency * frequency * error - 2.0 * frequency * state.angular_velocity
	state.angular_velocity = clampf(state.angular_velocity + acceleration * dt, -locomotion.max_turn_rate, locomotion.max_turn_rate)
	var step: float = state.angular_velocity * dt
	if absf(step) > absf(error) and signf(step) == signf(error):
		step = error
		state.angular_velocity = 0.0
	state.body_yaw = wrapf(state.body_yaw + step, -PI, PI)
	var look: float = wrapf(cmd.view_yaw - state.body_yaw, -PI, PI)
	state.chest_yaw = clampf(look * 0.32, -locomotion.chest_limit, locomotion.chest_limit)
	state.head_yaw = clampf(look - state.chest_yaw, -locomotion.head_limit, locomotion.head_limit)
	state.is_pivoting = state.speed < 0.12 and absf(step) > 0.0001
	state.rotation = atan2(-cos(state.body_yaw), -sin(state.body_yaw))

func _advance_stride(distance: float) -> void:
	player_state.stride_length = maxf(locomotion.stride_length, 0.1)
	player_state.stride_phase = fposmod(_phase_before_move + distance * TAU / maxf(locomotion.stride_length, 0.1), TAU)

## Corrige a distância prevista com a posição efetiva após colisões.
func reconcile_motion(actual_position: Vector2, delta: float) -> void:
	var displacement: Vector2 = actual_position - _previous_position
	player_state.position = actual_position
	_advance_stride(displacement.length())
	if delta > 0.0:
		player_state.velocity = displacement / delta
		player_state.speed = player_state.velocity.length()
		player_state.speed_ratio = clampf(player_state.speed / maxf(locomotion.sprint_speed, 0.01), 0.0, 1.0)

## Lerp de ângulo (caminho curto). De `from` em direção a `to` por um fator `t` (0..1).
func _lerp_angle(from: float, to: float, t: float) -> float:
	var diff: float = to - from
	diff = wrapf(diff, -PI, PI)
	return from + diff * t

## Atualiza o estado do jogador a cada tick da simulação.
## Inclui degradação de fome/sede e eventos correspondentes.
func update(delta: float) -> void:
	var safe_delta: float = maxf(delta, 0.0)
	_simulation_delta = safe_delta
	if not player_state.is_alive():
		return
	# Degradação de fome e sede
	var prev_hunger: float = player_state.hunger
	var prev_thirst: float = player_state.thirst
	player_state.pass_time(HUNGER_RATE * safe_delta, THIRST_RATE * safe_delta)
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
