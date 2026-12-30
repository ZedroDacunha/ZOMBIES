## Ícones vetoriais simples da HUD, independentes da fonte instalada.
class_name HudIcon
extends Control

enum Glyph { HEALTH, STAMINA, BACKPACK }

@export var glyph: Glyph = Glyph.HEALTH
@export var icon_color: Color = Color(0.82, 0.84, 0.81, 0.84)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(18.0, 18.0)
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
	draw_polyline(points, icon_color, 1.9, true)

func _draw_lightning() -> void:
	var width: float = size.x
	var height: float = size.y
	var points := PackedVector2Array([
		Vector2(width * 0.61, height * 0.04),
		Vector2(width * 0.27, height * 0.53),
		Vector2(width * 0.48, height * 0.53),
		Vector2(width * 0.37, height * 0.96),
		Vector2(width * 0.77, height * 0.39),
		Vector2(width * 0.55, height * 0.39)
	])
	draw_colored_polygon(points, icon_color)

func _draw_backpack() -> void:
	var width: float = size.x
	var height: float = size.y
	var outline_color: Color = icon_color
	# Alça superior e corpo arredondado, com alças laterais visíveis.
	draw_arc(
		Vector2(width * 0.50, height * 0.27),
		width * 0.17,
		PI,
		TAU,
		16,
		outline_color,
		1.7,
		true
	)
	var body := PackedVector2Array([
		Vector2(width * 0.28, height * 0.30),
		Vector2(width * 0.72, height * 0.30),
		Vector2(width * 0.80, height * 0.39),
		Vector2(width * 0.80, height * 0.84),
		Vector2(width * 0.73, height * 0.92),
		Vector2(width * 0.27, height * 0.92),
		Vector2(width * 0.20, height * 0.84),
		Vector2(width * 0.20, height * 0.39),
		Vector2(width * 0.28, height * 0.30)
	])
	draw_polyline(body, outline_color, 1.7, true)
	# Bolso frontal e costuras laterais dão leitura de mochila em tamanho pequeno.
	draw_rect(
		Rect2(width * 0.32, height * 0.55, width * 0.36, height * 0.25),
		outline_color,
		false,
		1.5,
		true
	)
	draw_line(
		Vector2(width * 0.27, height * 0.43),
		Vector2(width * 0.27, height * 0.77),
		outline_color,
		1.3,
		true
	)
	draw_line(
		Vector2(width * 0.73, height * 0.43),
		Vector2(width * 0.73, height * 0.77),
		outline_color,
		1.3,
		true
	)
