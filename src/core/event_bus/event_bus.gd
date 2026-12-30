## EventBus — barramento de eventos central da simulação (Model layer).
##
## Sistemas se comunicam EXCLUSIVAMENTE através de canais tipados.
## Nenhum script importa outro sistema diretamente (governança: revisão de
## dependências). A IA programa contra estes contratos, não contra
## implementações alheias.
##
## Canais disponíveis: world, player, zombie, inventory, weather, economy, npc.
## Cada canal possui um Signal; `emit()` dispara no canal indicado.
class_name EventBus
extends Resource

## Canais tipados do barramento.
enum Channel {
	WORLD,
	PLAYER,
	ZOMBIE,
	INVENTORY,
	WEATHER,
	ECONOMY,
	NPC,
}

signal world_event(payload: Variant)
signal player_event(payload: Variant)
signal zombie_event(payload: Variant)
signal inventory_event(payload: Variant)
signal weather_event(payload: Variant)
signal economy_event(payload: Variant)
signal npc_event(payload: Variant)

## Mapa canal -> Signal, construído uma vez para dispatch genérico.
var _channel_signals: Dictionary = {}

func _init() -> void:
	_channel_signals = {
		Channel.WORLD: world_event,
		Channel.PLAYER: player_event,
		Channel.ZOMBIE: zombie_event,
		Channel.INVENTORY: inventory_event,
		Channel.WEATHER: weather_event,
		Channel.ECONOMY: economy_event,
		Channel.NPC: npc_event,
	}

## Subscribe um callback a um canal. Retorna true se a conexão foi feita.
func subscribe(channel: Channel, callback: Callable) -> bool:
	if not _channel_signals.has(channel):
		push_warning("EventBus: canal inválido %s" % channel)
		return false
	return _channel_signals[channel].connect(callback) == OK

## Unsubscribe um callback de um canal.
func unsubscribe(channel: Channel, callback: Callable) -> bool:
	if not _channel_signals.has(channel):
		return false
	var channel_signal: Signal = _channel_signals[channel]
	if not channel_signal.is_connected(callback):
		return false
	channel_signal.disconnect(callback)
	return true

## Emite um payload em um canal. No-op para canais inválidos.
func emit(channel: Channel, payload: Variant) -> void:
	if not _channel_signals.has(channel):
		push_warning("EventBus: emit em canal inválido %s" % channel)
		return
	_channel_signals[channel].emit(payload)

## True se o canal é válido.
func is_valid_channel(channel: Channel) -> bool:
	return _channel_signals.has(channel)
