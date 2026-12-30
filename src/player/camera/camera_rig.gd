## CameraRig — rig de câmera 1ª/3ª pessoa (camada Apresentação/View).
##
## Calcula a posição da câmera relative ao jogador para os dois modos:
## - 1ª pessoa: câmera no ponto dos olhos
## - 3ª pessoa: câmera atrás e acima do corpo
##
## A transição entre modos usa lerp suave. Não renderiza nada — apenas
## calcula posições. A cena/visual é responsabilidade do nó de câmera
## que usa este rig.
##
## Contrato:
## - Entradas: PlayerState (posição, rotação), modo, parâmetros configurados
## - Saídas: posição da câmera (Vector2), modo atual
## - Dependências: nenhuma (sistema puro de cálculo)
class_name CameraRig
extends Resource

## Modos de câmera disponíveis.
enum Mode {
	FIRST_PERSON,
	THIRD_PERSON,
}

## Modo atual.
@export var mode: Mode = Mode.THIRD_PERSON

## Altura dos olhos do jogador em metros (ponto de visão 1ª pessoa).
@export var eye_height: float = 1.7

## Distância da câmera atrás do jogador em 3ª pessoa (metros).
@export var third_person_distance: float = 4.0

## Altura da câmera acima do solo em 3ª pessoa (metros).
@export var third_person_height: float = 2.0

## Velocidade do lerp de transição (quanto maior, mais rápida).
@export var transition_speed: float = 5.0

## Posição atual da câmera (atualizada por update_camera).
var camera_position: Vector2 = Vector2.ZERO

## Posição da câmera no modo 1ª pessoa (olhos do jogador).
var first_person_position: Vector2 = Vector2.ZERO

## Posição da câmera no modo 3ª pessoa (atrás do corpo).
var third_person_position: Vector2 = Vector2.ZERO

## Alterna o modo de câmera.
func set_mode(new_mode: Mode) -> void:
	if mode != new_mode:
		mode = new_mode

## Alterna entre 1ª e 3ª pessoa. Retorna o novo modo.
func toggle() -> Mode:
	if mode == Mode.FIRST_PERSON:
		set_mode(Mode.THIRD_PERSON)
	else:
		set_mode(Mode.FIRST_PERSON)
	return mode

## Calcula a posição da câmera para o modo especificado.
## player_pos: posição do jogador (centro do corpo no solo).
## player_rot: rotação do corpo em radianos (0 = olhando para +X).
## Retorna a posição da câmera no plano.
func compute_camera_position(player_pos: Vector2, player_rot: float) -> Vector2:
	if mode == Mode.FIRST_PERSON:
		return player_pos
	else:
		# Câmera atrás do corpo: inverte a direção de olhar
		var back_dir := Vector2(-cos(player_rot), -sin(player_rot))
		return player_pos + back_dir * third_person_distance

## Atualiza a posição da câmera com lerp suave em direção ao alvo.
## delta: tempo decorrido no tick atual (s).
func update_camera(player_pos: Vector2, player_rot: float, delta: float) -> Vector2:
	var target := compute_camera_position(player_pos, player_rot)
	if mode == Mode.FIRST_PERSON:
		first_person_position = target
	else:
		third_person_position = target
	# Lerp suave da posição atual para a posição alvo
	var t: float = minf(transition_speed * delta, 1.0)
	camera_position = camera_position.lerp(target, t)
	return camera_position

## True se o modo atual é 1ª pessoa.
func is_first_person() -> bool:
	return mode == Mode.FIRST_PERSON

## True se o modo atual é 3ª pessoa.
func is_third_person() -> bool:
	return mode == Mode.THIRD_PERSON
