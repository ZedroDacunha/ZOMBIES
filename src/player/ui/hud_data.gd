## HudData — dados prontos para renderização do HUD diegético.
##
## Resource puro de dados: contém valores normalizados e flags que a
## camada de apresentação consome. Não contém nós ou lógica visual.
class_name HudData
extends Resource

## Vida normalizada (0.0 = morto, 1.0 = pleno).
var health_percent: float = 1.0

## Estamina normalizada (0.0 = exausto, 1.0 = plena).
var stamina_percent: float = 1.0

## Fome normalizada (0.0 = saciado, 1.0 = fome extrema).
var hunger_percent: float = 0.0

## Sede normalizada (0.0 = saciado, 1.0 = sede extrema).
var thirst_percent: float = 0.0

## True se o jogador está vivo.
var is_alive: bool = true

## True se a vida está no limiar crítico.
var health_critical: bool = false

## True se a estamina está baixa.
var stamina_low: bool = false

## True quando a estamina chegou a zero.
var stamina_depleted: bool = false

## True se o inventário está aberto.
var inventory_open: bool = false

## Reseta todos os valores para estado inicial.
func reset() -> void:
	health_percent = 1.0
	stamina_percent = 1.0
	hunger_percent = 0.0
	thirst_percent = 0.0
	is_alive = true
	health_critical = false
	stamina_low = false
	stamina_depleted = false
	inventory_open = false
