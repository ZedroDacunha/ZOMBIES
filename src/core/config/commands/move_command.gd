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

## Delta do tick atual (s). A cena o preenche; se 0, o sistema usa get_delta().
@export var delta: float = 0.0
