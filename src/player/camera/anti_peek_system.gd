## AntiPeekSystem — limita a visibilidade de entidades em 3ª pessoa.
##
## Problema: em 3ª pessoa, a câmera atrás do corpo pode ver entidades
## (zumbis, NPCs, veículos) que o personagem não vê — ao virar uma
## esquina ou atrás de uma parede.
##
## Solução:
## 1. Para cada entidade, verifica se está dentro do ângulo de visão do
##    personagem (FOV).
## 2. Se estiver, faz um raycast da posição dos olhos até a entidade.
## 3. Se o raio for bloqueado por obstáculo, a entidade NÃO é visível.
## 4. Exceção: entidades muito próximas (< near_distance) são visíveis
##    mesmo com raio bloqueado, para não parecer teletransporte.
##
## O occlusion checker é injetável via Callable — em produção usa
## raycast do Godot; nos testes usa uma função mock que simula obstáculos.
##
## Contrato:
## - Entradas: posição/rotação do jogador, lista de entidades, occlusion_checker
## - Saídas: lista de entidades visíveis
## - Dependências: CameraRig (para saber se está em 3ª pessoa)
class_name AntiPeekSystem
extends Resource

## Ângulo total de visão do personagem em radianos (ex: PI = 180°).
## Entidades fora deste ângulo não são visíveis.
@export var field_of_view: float = 3.14159

## Distância mínima para a exceção anti-teletransporte (metros).
## Entidades mais próximas que esta distância são sempre visíveis.
@export var near_distance: float = 2.5

## Callable que verifica occlusão. Recebe (origin: Vector2, target: Vector2)
## e retorna true se o caminho está livre, false se bloqueado.
## Se null, assume caminho livre (nenhuma oclusão).
var occlusion_checker: Callable

## True se está em 3ª pessoa (o anti-peek só se aplica em 3ª pessoa).
var is_third_person: bool = true

## Retorna true se a entidade está dentro do campo de visão do jogador.
## player_pos: posição do jogador.
## player_rot: rotação do corpo em radianos.
## entity_pos: posição da entidade.
func is_in_fov(player_pos: Vector2, player_rot: float, entity_pos: Vector2) -> bool:
	var to_entity: Vector2 = entity_pos - player_pos
	if to_entity.length() < 0.001:
		return true
	var entity_angle: float = to_entity.angle()
	var angle_diff: float = abs(_angle_difference(player_rot, entity_angle))
	return angle_diff <= field_of_view / 2.0 or is_equal_approx(angle_diff, field_of_view / 2.0)

## Verifica se uma entidade é visível para o jogador.
## Em 1ª pessoa, todas as entidades dentro do FOV são visíveis
## (sem restrição de occlusão pela câmera).
## Em 3ª pessoa, aplica raycast anti-peek.
## Retorna true se a entidade deve ser renderizada.
func is_visible(player_pos: Vector2, player_rot: float, entity_pos: Vector2) -> bool:
	if not is_third_person:
		return is_in_fov(player_pos, player_rot, entity_pos)
	if not is_in_fov(player_pos, player_rot, entity_pos):
		return false
	# Exceção: entidade muito próxima é sempre visível
	var dist: float = (entity_pos - player_pos).length()
	if dist < near_distance:
		return true
	# Verifica occlusão
	if occlusion_checker.is_valid():
		var is_clear: bool = occlusion_checker.call(player_pos, entity_pos)
		return is_clear
	return true

## Filtra uma lista de entidades, retornando apenas as visíveis.
## player_pos: posição do jogador.
## player_rot: rotação do corpo.
## entities: array de posições Vector2 das entidades.
## Retorna array de Vector2 com as entidades visíveis.
func filter_visible(player_pos: Vector2, player_rot: float, entities: Array) -> Array:
	var visible: Array = []
	for entity_pos in entities:
		if is_visible(player_pos, player_rot, entity_pos):
			visible.append(entity_pos)
	return visible

## Calcula a diferença angular entre dois ângulos, normalizada para [-PI, PI].
func _angle_difference(a: float, b: float) -> float:
	var diff: float = b - a
	# Normaliza para [-PI, PI]
	while diff > 3.14159:
		diff -= 6.28318
	while diff < -3.14159:
		diff += 6.28318
	return diff
