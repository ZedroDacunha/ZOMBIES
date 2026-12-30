## Ícones vetoriais simples da HUD, independentes da fonte instalada.
class_name HudIcon
extends Control

enum Glyph { HEALTH, STAMINA, BACKPACK }

@export var glyph: Glyph = Glyph.HEALTH
@export var icon_color: Color = Color(0.82, 0.84, 0.81, 0.84)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(16.0, 16.0)
	queue_redraw()

func _draw() -> void:
	match glyph:
		Glyph.HEALTH:
			_draw_heart()
		Glyph.STAMINA:
			_draw_lightning()
		Glyph.BACKPACK:
			_draw_backpack()

func _draw_heart() -> void:
	var width: float = size.x
	var height: float = size.y
	var points := PackedVector2Array([
		Vector2(width * 0.50, height * 0.86),
		Vector2(width * 0.14, height * 0.52),
		Vector2(width * 0.10, height * 0.34),
		Vector2(width * 0.18, height * 0.17),
		Vector2(width * 0.34, height * 0.12),
		Vector2(width * 0.50, height * 0.30),
		Vector2(width * 0.66, height * 0.12),
		Vector2(width * 0.82, height * 0.17),
		Vector2(width * 0.90, height * 0.34),
		Vector2(width * 0.86, height * 0.52),
		Vector2(width * 0.50, height * 0.86)
	])
	draw_polyline(points, icon_color, 1.5, true)

func _draw_lightning() -> void:
	var width: float = size.x
	var height: float = size.y
	var points := PackedVector2Array([
		Vector2(width * 0.58, height * 0.06),
		Vector2(width * 0.24, height * 0.55),
		Vector2(width * 0.47, height * 0.55),
		Vector2(width * 0.38, height * 0.94),
		Vector2(width * 0.78, height * 0.40),
		Vector2(width * 0.55, height * 0.40)
	])
	draw_colored_polygon(points, icon_color)

func _draw_backpack() -> void:
	var width: float = size.x
	var height: float = size.y
	var outline_color: Color = icon_color
	draw_arc(
		Vector2(width * 0.50, height * 0.28),
		width * 0.19,
		PI,
		TAU,
		12,
		outline_color,
		1.4,
		true
	)
	draw_rect(
		Rect2(width * 0.23, height * 0.28, width * 0.54, height * 0.62),
		outline_color,
		false,
		1.4,
		true
	)
	draw_line(
		Vector2(width * 0.36, height * 0.36),
		Vector2(width * 0.36, height * 0.79),
		outline_color,
		1.2,
		true
	)
	draw_line(
		Vector2(width * 0.64, height * 0.36),
		Vector2(width * 0.64, height * 0.79),
		outline_color,
		1.2,
		true
	)
	draw_line(
		Vector2(width * 0.36, height * 0.62),
		Vector2(width * 0.64, height * 0.62),
		outline_color,
		1.2,
		true
	)
