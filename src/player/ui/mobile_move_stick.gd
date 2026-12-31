class_name MobileMoveStick
extends Control
## Analógico virtual com zona morta e intensidade contínua.

signal stick_changed(value: Vector2)

@export_range(24.0, 110.0, 1.0) var radius: float = 82.0
@export_range(0.0, 0.35, 0.01) var deadzone: float = 0.08
@export_range(12.0, 48.0, 1.0) var knob_radius: float = 32.0

var _touch_index: int = -1
var _mouse_active: bool = false
var _value: Vector2 = Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(200.0, 200.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func calculate_stick_vector(offset: Vector2) -> Vector2:
	var normalized_offset: Vector2 = offset / maxf(radius, 1.0)
	var magnitude: float = minf(normalized_offset.length(), 1.0)
	if magnitude <= deadzone:
		return Vector2.ZERO
	var remapped_magnitude: float = (magnitude - deadzone) / (1.0 - deadzone)
	# Curva ligeiramente mais responsiva: pequenos deslocamentos já movem
	# o personagem, sem perder a precisão perto do centro.
	var response: float = pow(remapped_magnitude, 0.82)
	return normalized_offset.normalized() * response

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1 and not _mouse_active:
			_touch_index = touch.index
			_update_from_position(touch.position)
			accept_event()
		elif not touch.pressed and touch.index == _touch_index:
			_release_stick()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_from_position(drag.position)
			accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.pressed and _touch_index == -1:
			_mouse_active = true
			_update_from_position(mouse_button.position)
			accept_event()
		elif not mouse_button.pressed and _mouse_active:
			_release_stick()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		_update_from_position((event as InputEventMouseMotion).position)
		accept_event()

func _update_from_position(screen_position: Vector2) -> void:
	var local_position: Vector2 = get_global_transform_with_canvas().affine_inverse() * screen_position
	var center: Vector2 = size * 0.5
	_value = calculate_stick_vector(local_position - center)
	stick_changed.emit(_value)
	queue_redraw()

func _release_stick() -> void:
	_touch_index = -1
	_mouse_active = false
	_value = Vector2.ZERO
	stick_changed.emit(_value)
	queue_redraw()

func _draw() -> void:
	var center: Vector2 = size * 0.5
	draw_circle(center, radius, Color(0.025, 0.035, 0.03, 0.42))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.78, 0.84, 0.76, 0.34), 2.0, true)
	draw_circle(center, radius * deadzone, Color(0.7, 0.76, 0.68, 0.08))
	var knob_center: Vector2 = center + _value * radius
	draw_circle(knob_center, knob_radius, Color(0.18, 0.23, 0.18, 0.88))
	draw_arc(knob_center, knob_radius, 0.0, TAU, 36, Color(0.86, 0.9, 0.82, 0.62), 2.0, true)

func _exit_tree() -> void:
	if _value != Vector2.ZERO:
		stick_changed.emit(Vector2.ZERO)
