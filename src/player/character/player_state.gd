## PlayerState — estado mutável do jogador (camada Simulação/Model).
##
## Armazena a posição, rotação e os status vitais do jogador. É um
## Resource puro: não tem lógica de movimento nem referência a câmera,
## animação ou UI. O PlayerSystem é que opera sobre este estado via
## comandos e eventos — mantendo a separação Model/View do PLAN.
##
## Contrato:
## - Entradas: comandos via PlayerSystem (mover, dano, repouso, consumo)
## - Saídas: estado atual acessível para sistemas e apresentação
## - Eventos: emitidos via EventBus (canal PLAYER) pelo PlayerSystem
class_name PlayerState
extends Resource

## Limites máximos configuráveis dos atributos vitais.
@export_range(1.0, 1000.0, 1.0) var max_health: float = 100.0
@export_range(1.0, 1000.0, 1.0) var max_stamina: float = 100.0

## Posição atual do jogador no mundo (em metros, plano XZ).
@export var position: Vector2 = Vector2.ZERO

## Rotação do corpo em radianos (0 = olhando para +X).
@export var rotation: float = 0.0

## Vida (0.0 = morto, max_health = pleno).
@export var health: float = 100.0

## Estamina (0.0 = exausto, max_stamina = pleno).
@export var stamina: float = 100.0

## Fome (0.0 = saciado, 100.0 = fome extrema).
@export var hunger: float = 0.0

## Sede (0.0 = saciado, 100.0 = sede extrema).
@export var thirst: float = 0.0

## Velocidade de movimento atual (m/s). 0 quando parado.
@export var speed: float = 0.0

var velocity: Vector2 = Vector2.ZERO
var body_yaw: float = 0.0
var head_yaw: float = 0.0
var chest_yaw: float = 0.0
var angular_velocity: float = 0.0
var is_pivoting: bool = false
var speed_ratio: float = 0.0
var move_dir_local: Vector2 = Vector2.ZERO
var acceleration_local: Vector2 = Vector2.ZERO
var stride_phase: float = 0.0
var is_crouching: bool = false
var is_exhausted: bool = false
var stride_length: float = 1.45

## True se o jogador está vivo.
func is_alive() -> bool:
	return health > 0.0

## Aplica dano à vida. Retorna a vida resultante (não negativa).
func take_damage(amount: float) -> float:
	health = clampf(health - maxf(amount, 0.0), 0.0, maxf(max_health, 0.0))
	return health

## Restaura vida. Retorna a vida resultante (não acima do máximo).
func heal(amount: float) -> float:
	health = clampf(health + maxf(amount, 0.0), 0.0, maxf(max_health, 0.0))
	return health

## Consome estamina. Retorna false se não houver estamina suficiente.
func consume_stamina(amount: float) -> bool:
	var safe_amount: float = maxf(amount, 0.0)
	stamina = clampf(stamina, 0.0, maxf(max_stamina, 0.0))
	if stamina < safe_amount:
		return false
	stamina = maxf(stamina - safe_amount, 0.0)
	return true

## Restaura estamina. Retorna a estamina resultante (não acima do máximo).
func restore_stamina(amount: float) -> float:
	stamina = clampf(stamina + maxf(amount, 0.0), 0.0, maxf(max_stamina, 0.0))
	return stamina

## Consume fome (ao comer). Retorna o nível de fome resultante.
func consume_hunger(amount: float) -> float:
	hunger = clampf(hunger - maxf(amount, 0.0), 0.0, 100.0)
	return hunger

## Consume sede (ao beber). Retorna o nível de sede resultante.
func consume_thirst(amount: float) -> float:
	thirst = clampf(thirst - maxf(amount, 0.0), 0.0, 100.0)
	return thirst

## Aumenta fome e sede (passa o tempo sem comer/beber).
func pass_time(hunger_rate: float, thirst_rate: float) -> void:
	hunger = clampf(hunger + maxf(hunger_rate, 0.0), 0.0, 100.0)
	thirst = clampf(thirst + maxf(thirst_rate, 0.0), 0.0, 100.0)

## Reseta o estado para valores iniciais (usado em novo jogo/save).
func reset() -> void:
	position = Vector2.ZERO
	rotation = 0.0
	health = maxf(max_health, 0.0)
	stamina = maxf(max_stamina, 0.0)
	hunger = 0.0
	thirst = 0.0
	speed = 0.0
	velocity = Vector2.ZERO
	body_yaw = 0.0
	head_yaw = 0.0
	chest_yaw = 0.0
	angular_velocity = 0.0
	is_pivoting = false
	speed_ratio = 0.0
	move_dir_local = Vector2.ZERO
	acceleration_local = Vector2.ZERO
	stride_phase = 0.0
	is_crouching = false
	is_exhausted = false
	stride_length = 1.45
