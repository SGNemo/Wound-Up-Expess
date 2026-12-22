class_name WaySign
extends Button
## Wegweiser links unten: Symbol, Name und Zifferntaste. Eine Lampe glimmt, wenn es dort etwas
## zu tun gibt, und wer schon dort steht, sieht das Schild eingedrückt.

const SIZE := Vector2(174, 38)

var digit := 0:
	set(value):
		if value != digit:
			digit = value
			queue_redraw()
var here := false:
	set(value):
		if value != here:
			here = value
			_dress()
var calling := false:
	set(value):
		if value != calling:
			calling = value
			queue_redraw()
var _symbol := -1


func _init(title: String, symbol: int) -> void:
	text = title
	_symbol = symbol
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	Hud.dress(self, false)
	add_theme_font_size_override("font_size", 18)
	_dress()


func _dress() -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var kind := Plate.Kind.CHOSEN if here else Plate.Kind.BUTTON_HOVER if state == "hover" else Plate.Kind.BUTTON_DOWN if "pressed" in state else Plate.Kind.BUTTON
		var plate := Plate.of(kind, Vector2(42, 8), 0.0, 28.0)
		add_theme_stylebox_override(state, plate)
	add_theme_color_override("font_color", Hud.HOT if here else Hud.CREAM)
	queue_redraw()


func _draw() -> void:
	var middle := size.y / 2.0
	if _symbol >= 0:
		draw_texture_rect_region(Hud.ICONS, Rect2(11, middle - 12, 24, 24), Hud.icon_region(_symbol), Hud.GOLD if here or calling else Hud.DIM)
	if calling and not here:
		Hud.lamp(self, Vector2(size.x - 15, middle))
	elif digit > 0:
		Hud.write(self, str(digit % 10), Rect2(size.x - 26, 0, 22, size.y), 16, Hud.DIM if here else Hud.FAINT)
