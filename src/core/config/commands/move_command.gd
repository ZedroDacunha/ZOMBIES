## MoveCommand — comando de exemplo do fluxo "comando → simulação → evento".
##
## Representa a intenção do jogador de mover o personagem. Em single-player
## o handler do CommandBus processa o comando e emite um evento no EventBus;
## em multiplayer o mesmo objeto seria serializado e enviado ao servidor.
class_name MoveCommand
extends Resource

## Direção do movimento (normalizada). Default: para frente (0, -1).
@export var direction: Vector2 = Vector2(0.0, -1.0)

## Intensidade do movimento (0.0 = parado, 1.0 = máximo).
@export var intensity: float = 1.0

## Intenções adicionais. A orientação da visão é somente leitura.
@export var sprint: bool = false
@export var walk: bool = false
@export var crouch: bool = false
@export var can_stand: bool = true
@export var view_yaw: float = 0.0
@export var face_view: bool = false
