class_name MobileLookArea
extends Control
## Área de toque dedicada à câmera; acompanha somente o dedo que iniciou o gesto.

signal look_dragged(relative: Vector2)

var _active_touch_index: int = -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _active_touch_index == -1:
			_active_touch_index = touch.index
			accept_event()
		elif not touch.pressed and touch.index == _active_touch_index:
			_active_touch_index = -1
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _active_touch_index == -1 or drag.index == _active_touch_index:
			look_dragged.emit(_limit_drag_delta(drag.relative))
			accept_event()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		look_dragged.emit(_limit_drag_delta((event as InputEventMouseMotion).relative))
		accept_event()

func _limit_drag_delta(relative: Vector2) -> Vector2:
	# Evita saltos grandes quando o sistema operacional agrupa eventos de toque.
	return relative.limit_length(120.0)
