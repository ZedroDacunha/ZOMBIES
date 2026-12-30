## AntiPeekSystem — impede que a câmera em 3ª pessoa revele entidades fora da visão do personagem.
##
## FOV é calculado no plano XZ; a oclusão é consultada em 3D entre os olhos
## do jogador e o alvo. A cena injeta o Callable para manter o sistema testável.
class_name AntiPeekSystem
extends Resource

## Ângulo horizontal total em radianos (PI = 180°).
@export_range(0.0, TAU, 0.01) var field_of_view: float = PI

## Entidades abaixo desta distância são preservadas para evitar pop-in.
@export_range(0.0, 10.0, 0.1) var near_distance: float = 2.5

## Recebe (eye_position: Vector3, target_position: Vector3, target_rid: RID).
## Retorna true somente quando o caminho físico está livre.
var occlusion_checker: Callable

## A oclusão anti-peek só é aplicada na terceira pessoa.
var is_third_person: bool = true

## Verifica o FOV horizontal usando a direção real do olhar.
func is_in_fov(player_position: Vector3, player_forward: Vector3, entity_position: Vector3) -> bool:
	var to_entity := Vector2(
		entity_position.x - player_position.x,
		entity_position.z - player_position.z
	)
	if to_entity.length_squared() < 0.000001:
		return true

	var forward := Vector2(player_forward.x, player_forward.z)
	if forward.length_squared() < 0.000001:
		return false

	var half_fov: float = clampf(field_of_view, 0.0, TAU) * 0.5
	var minimum_dot: float = cos(half_fov)
	var direction_dot: float = forward.normalized().dot(to_entity.normalized())
	return direction_dot >= minimum_dot or is_equal_approx(direction_dot, minimum_dot)

## Retorna se o alvo pode ser revelado ao jogador.
## O RID do alvo é passado ao raycast para que a própria colisão da entidade
## não seja interpretada como uma parede à sua frente.
func is_visible(
	player_position: Vector3,
	eye_position: Vector3,
	player_forward: Vector3,
	entity_position: Vector3,
	entity_rid: RID
) -> bool:
	if not is_in_fov(player_position, player_forward, entity_position):
		return false

	if not is_third_person:
		return true

	if player_position.distance_to(entity_position) < near_distance:
		return true

	if occlusion_checker.is_valid():
		return bool(occlusion_checker.call(eye_position, entity_position, entity_rid))

	# Sem checker injetado (ex.: teste unitário isolado), não inventa oclusão.
	return true

## Filtra entidades Node3D mantendo apenas as que passam pelo FOV e pela oclusão.
func filter_visible(
	player_position: Vector3,
	eye_position: Vector3,
	player_forward: Vector3,
	entities: Array[Node3D]
) -> Array[Node3D]:
	var visible: Array[Node3D] = []
	for entity in entities:
		if not is_instance_valid(entity) or not entity.is_inside_tree():
			continue
		var entity_rid := RID()
		if entity is CollisionObject3D:
			entity_rid = (entity as CollisionObject3D).get_rid()
		if is_visible(player_position, eye_position, player_forward, entity.global_position, entity_rid):
			visible.append(entity)
	return visible
