## CommandBus — roteia comandos/intenções do jogador para a simulação.
##
## Toda ação do jogador (mover, atacar, equipar, construir) é enviada como
## um comando, não como chamada direta. Em single-player o dispatch é local;
## em multiplayer os mesmos comandos viram RPCs para o servidor autoritativo,
## sem mudar o código do jogo — só a camada de transporte.
##
## Contrato: register(command_name, handler) e dispatch(command_name, payload).
class_name CommandBus
extends Resource

## Mapa comando -> Callable handler.
var _handlers: Dictionary = {}

## Registra um handler para um comando. Retorna true se o handler é válido.
func register(command_name: String, handler: Callable) -> bool:
	if not handler.is_valid():
		push_warning("CommandBus: handler inválido para comando '%s'" % command_name)
		return false
	_handlers[command_name] = handler
	return true

## Desregistra um comando.
func unregister(command_name: String) -> void:
	_handlers.erase(command_name)

## Executa um comando. Retorna true se o handler existia e foi chamado.
## O retorno do handler é ignorado (comandos são intenções, não valores).
func dispatch(command_name: String, payload: Variant = null) -> bool:
	if not _handlers.has(command_name):
		push_warning("CommandBus: comando não registrado '%s'" % command_name)
		return false
	_handlers[command_name].call(payload)
	return true

## True se o comando tem handler registrado.
func is_registered(command_name: String) -> bool:
	return _handlers.has(command_name)

## Lista de comandos registrados (cópia, para inspeção/testes).
func list_commands() -> Array:
	return _handlers.keys()
