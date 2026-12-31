class_name MobileLookArea
extends Control
## Área transparente para girar a câmera com arrasto do polegar.

signal look_dragged(relative: Vector2)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		look_dragged.emit((event as InputEventScreenDrag).relative)
		accept_event()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		look_dragged.emit((event as InputEventMouseMotion).relative)
		accept_event()
