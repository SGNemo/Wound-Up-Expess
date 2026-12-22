class_name Hud
extends CanvasLayer
## Alles Flache auf dem Bildschirm. Maße gelten für 1280 x 720, Godot skaliert mit.
## Regel: Es gibt immer nur eine große Meldung.

const FONT := preload("res://app/fonts/Limelight.woff2")  ## Überschriften und Zahlen
const TEXT_FONT := preload("res://app/fonts/JosefinSans-SemiBold.woff2")
const SYMBOLS := preload("res://modules/slot/symbols.svg")
const BUTTON := 10  ## Platz des Knopfs in symbols.svg
const LOCOMOTIVE := 11
const GOLD := Color(1.0, 0.6, 0.24)  ## glimmende Zahlen
const CREAM := Color(0.95, 0.85, 0.71)
const DIM := Color(0.69, 0.57, 0.47)
const EDGE := Color(0.42, 0.29, 0.2)
const RED := Color(0.72, 0.24, 0.05)  ## Glut hinter der wichtigsten Taste
const GLOW := Color(0.92, 0.38, 0.08)  ## gefüllte Balken
const PLUM := Color(0.105, 0.085, 0.075)  ## übrige Tasten
const DARK := Color(0.055, 0.045, 0.04, 0.93)
const RUST := Color(0.5, 0.35, 0.23)  ## Rahmen der Tafeln
const SHADE := Color(0.05, 0.025, 0.015)
const MESSAGE_SECONDS := 4.5

## Knöpfe, die schon gewonnen, aber noch nicht gezeigt sind (Walzen laufen, Kugel rollt).
var hidden_buttons: int:
	get:
		var sum := 0
		for amount in _hidden.values():
			sum += amount
		return sum
var corner := VBoxContainer.new()  ## Platz oben rechts, für Ziel und Fahrplan

var _hidden: Dictionary[StringName, int] = {}  ## je Spiel
var _large := _layer()
var _shade := ColorRect.new()  ## verdunkelt alles hinter einem Blatt
var _small := _layer()
var _count := label("0", 38, GOLD, true)
var _small_count := label("0", 54, GOLD, true)
var _small_status := label("", 46, CREAM)
var _purse: PanelContainer
var _shown := -1.0
var _written := -1
var _bottom := CenterContainer.new()
var _station: Station
var _wayfinder := VBoxContainer.new()
var _way_buttons: Dictionary[Station, Button] = {}
var _message := VBoxContainer.new()
var _message_title := label("", 60, GOLD, true)
var _message_text := label("", 26, CREAM)
var _message_left := 0.0
var _message_seconds := MESSAGE_SECONDS
var _hint: Label
var _story: PanelContainer
var _story_speaker := label("", 24, GOLD, true)
var _story_text := label("", 25, CREAM)
var _story_next: Button


func _init() -> void:
	_build_vignette()
	_build_purse()
	_place(corner, Control.PRESET_TOP_RIGHT, Vector2(-18, 14))
	_large.add_child(corner)

	_message.alignment = BoxContainer.ALIGNMENT_CENTER
	for line: Label in [_message_title, _message_text]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_constant_override("outline_size", 14)
		line.add_theme_color_override("font_outline_color", SHADE)
		_message.add_child(line)
	_place(_message, Control.PRESET_CENTER_TOP, Vector2(0, 96))
	_message.modulate.a = 0.0
	_large.add_child(_message)

	_place(_bottom, Control.PRESET_CENTER_BOTTOM, Vector2(0, -18))
	_large.add_child(_bottom)

	_wayfinder.add_theme_constant_override("separation", 8)
	_place(_wayfinder, Control.PRESET_BOTTOM_LEFT, Vector2(18, -18))
	_large.add_child(_wayfinder)

	_hint = label("Klick oder WASD  laufen\nMausrad  Zoom\nTab  kleines Fenster", 15, DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", SHADE)
	_place(_hint, Control.PRESET_BOTTOM_RIGHT, Vector2(-18, -18))
	_large.add_child(_hint)

	_build_story()
	_shade.color = Color(0.02, 0.012, 0.008, 0.62)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	_large.add_child(_shade)
	_build_small()


## Dunkle Ränder. Liest das Bild nicht zurück, kostet also fast nichts.
func _build_vignette() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_offset(0, 0.55)
	gradient.set_color(1, Color(0.02, 0.01, 0.005, 0.72))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.08, 0.5)
	texture.width = 256
	texture.height = 144
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_large.add_child(shade)


func _build_purse() -> void:
	_purse = panel()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(symbol(BUTTON, 44))
	row.add_child(_count)
	_purse.add_child(row)
	_purse.position = Vector2(18, 14)
	_large.add_child(_purse)


func _build_small() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(symbol(BUTTON, 58))
	row.add_child(_small_count)
	var gap := Control.new()
	gap.custom_minimum_size.x = 26
	row.add_child(gap)
	row.add_child(_small_status)
	for line: Label in [_small_count, _small_status]:
		line.add_theme_constant_override("outline_size", 18)
		line.add_theme_color_override("font_outline_color", SHADE)
	_place(row, Control.PRESET_BOTTOM_LEFT, Vector2(26, -14))
	_small.add_child(row)
	_small.visible = false
	_ignore_mouse(_small)


func _build_story() -> void:
	_story = panel()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_story_text.custom_minimum_size = Vector2(760, 0)
	_story_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_next = button("Weiter", false)
	_story_next.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(_story_speaker)
	box.add_child(_story_text)
	box.add_child(_story_next)
	_story.add_child(box)
	_place(_story, Control.PRESET_CENTER_BOTTOM, Vector2(0, -24))
	_story.visible = false
	_large.add_child(_story)


func set_small(value: bool) -> void:
	_large.visible = not value
	_small.visible = value


func add_station(station: Station, go: Callable) -> void:
	station.panel.visible = false
	_bottom.add_child(station.panel)
	var sign := button(station.title, false)
	sign.alignment = HORIZONTAL_ALIGNMENT_LEFT
	sign.pressed.connect(go)
	_wayfinder.add_child(sign)
	_way_buttons[station] = sign


func set_station_open(station: Station, open: bool) -> void:
	_way_buttons[station].visible = open


func hide_buttons(game: StringName, amount: int) -> void:
	_hidden[game] = amount


## Hebt den Wegweiser hervor, wenn es dort etwas zu tun gibt.
func set_calling(station: Station, calling: bool) -> void:
	if _way_buttons.has(station):

		_paint(_way_buttons[station], RED if calling else PLUM, GOLD if calling else EDGE)


func set_wayfinder_visible(value: bool) -> void:
	_wayfinder.visible = value


func show_station(station: Station) -> void:
	if station == _station:
		return
	if _station:
		_station.panel.visible = false
	_station = station
	_hint.visible = station == null
	if _station:
		_station.panel.visible = true


## Die eine große Meldung. Eine neue ersetzt die alte.
func announce(title: String, text: String, seconds := MESSAGE_SECONDS) -> void:
	_message_title.text = title
	_message_text.text = text
	_message_left = seconds
	_message_seconds = seconds


func is_announcing() -> bool:
	return _message_left > 0.0


func set_small_status(text: String) -> void:
	if _small_status.text != text:
		_small_status.text = text


func tell(speaker: String, text: String, next: Callable, next_text: String) -> void:
	_story.visible = true
	_purse.visible = false
	corner.visible = false
	_story_speaker.visible = speaker != ""
	_story_speaker.text = speaker
	_story_text.text = text
	_story_next.text = next_text
	for connection in _story_next.pressed.get_connections():
		_story_next.pressed.disconnect(connection["callable"])
	_story_next.pressed.connect(next)


## Ein Blatt über allem, das man erst weglegen muss.
func show_sheet(sheet: Control) -> void:
	if sheet.get_parent() == null:
		var middle := CenterContainer.new()
		middle.set_anchors_preset(Control.PRESET_FULL_RECT)
		middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		middle.add_child(sheet)
		_large.add_child(middle)
	_shade.visible = true
	corner.visible = false
	sheet.visible = true
	_message_left = 0.0
	_message.modulate.a = 0.0


func close_sheet(sheet: Control) -> void:
	_shade.visible = false
	corner.visible = true
	sheet.visible = false


## Kleine Tasten unter dem Geldbeutel.
func add_menu(menu: Control) -> void:
	menu.position = Vector2(18, 92)
	_large.add_child(menu)
	_large.move_child(menu, _shade.get_index())


func end_story() -> void:
	_story.visible = false
	_purse.visible = true
	corner.visible = true


func refresh(delta: float, buttons: int) -> void:
	var goal := float(buttons - hidden_buttons)
	if _shown < 0.0:
		_shown = goal
	_shown = move_toward(_shown, goal, maxf(120.0, absf(goal - _shown) * 4.0) * delta)
	if roundi(_shown) != _written:
		_written = roundi(_shown)
		_count.text = number(_written)
		_small_count.text = _count.text
	_count.modulate = _count.modulate.lerp(Color(1.5, 1.4, 1.1) if goal > _shown else Color.WHITE, 1.0 - exp(-8.0 * delta))
	if _message_left > 0.0:
		_message_left = maxf(0.0, _message_left - delta)
		_message.modulate.a = minf(1.0, minf((_message_seconds - _message_left) * 5.0, _message_left * 2.0))


## So viele Knöpfe sieht der Spieler gerade.
func visible_buttons() -> int:
	return maxi(_written, 0)


static func label(text: String, size: int, color: Color, headline := false) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_override("font", FONT if headline else TEXT_FONT)
	if headline:
		glimmer(result)
	return result


## Schein um die Schrift, als käme sie aus der Glut.
static func glimmer(target: Label) -> void:
	target.add_theme_color_override("font_shadow_color", Color(1.0, 0.32, 0.04, 0.32))
	target.add_theme_constant_override("shadow_offset_x", 0)
	target.add_theme_constant_override("shadow_offset_y", 0)
	target.add_theme_constant_override("shadow_outline_size", 14)


## 12345 wird 12.345.
static func number(value: int) -> String:
	var digits := str(value)
	for at in range(digits.length() - 3, 0, -3):
		digits = digits.insert(at, ".")
	return digits


## Text mitten in ein Feld, für selbst gezeichnete Tafeln.
static func write(on: Control, text: String, area: Rect2, size: int, color := CREAM) -> void:
	on.draw_string(TEXT_FONT, Vector2(area.position.x, area.get_center().y + size * 0.34), text, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, size, color)


static func panel() -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", plate(DARK, RUST, 2, 1, Vector2(20, 12)))
	return result


## Blechtaste. Ohne Tastaturfokus, sonst schluckt sie Tab und Leertaste.
static func button(text: String, big: bool) -> Button:
	var result := Button.new()
	result.text = text
	result.focus_mode = Control.FOCUS_NONE
	result.add_theme_font_override("font", FONT if big else TEXT_FONT)
	result.add_theme_font_size_override("font_size", 28 if big else 20)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.add_theme_color_override(state, CREAM)
	result.add_theme_color_override("font_disabled_color", Color(0.5, 0.42, 0.35))
	_paint(result, RED if big else PLUM, GOLD if big else EDGE)
	return result


## Taste, die gedrückt bleibt.
static func toggle(text: String) -> Button:
	var result := button(text, false)
	style_toggle(result)
	return result


static func style_toggle(target: Button) -> void:
	target.toggle_mode = true
	_paint(target, PLUM, EDGE)
	for state: String in ["pressed", "hover_pressed"]:
		target.add_theme_stylebox_override(state, plate(Color(0.34, 0.12, 0.04), GOLD, 2, 1, Vector2(16, 9)))
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		target.add_theme_color_override(state, Color(1.0, 0.82, 0.55))


static func symbol(index: int, size: float) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = SYMBOLS
	atlas.region = symbol_region(index)
	var result := TextureRect.new()
	result.texture = atlas
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.custom_minimum_size = Vector2(size, size)
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func symbol_region(index: int) -> Rect2:
	var side := float(SYMBOLS.get_width())
	return Rect2(0, index * side, side, side)


static func _paint(target: Button, fill: Color, edge: Color) -> void:
	var margin := Vector2(16, 9)
	target.add_theme_stylebox_override("normal", plate(fill, edge, 2, 1, margin))
	target.add_theme_stylebox_override("hover", plate(fill.lightened(0.12), edge, 2, 1, margin))
	for state: String in ["pressed", "hover_pressed"]:
		target.add_theme_stylebox_override(state, plate(fill.darkened(0.25), GOLD, 3, 1, margin))
	target.add_theme_stylebox_override("disabled", plate(Color(0.07, 0.058, 0.05), Color(0.2, 0.15, 0.12), 2, 1, margin))


static func plate(fill: Color, edge: Color, border: int, corner: int, margin: Vector2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(corner)
	style.content_margin_left = margin.x
	style.content_margin_right = margin.x
	style.content_margin_top = margin.y
	style.content_margin_bottom = margin.y
	return style


func _layer() -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


## Hält ein Element am Rand, auch wenn sein Inhalt wächst.
static func _place(control: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = offset.x
	control.offset_right = offset.x
	control.offset_top = offset.y
	control.offset_bottom = offset.y
	control.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][int(control.anchor_left * 2.0)]
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN if control.anchor_top > 0.5 else Control.GROW_DIRECTION_END
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _ignore_mouse(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in control.get_children():
		if child is Control:
			_ignore_mouse(child)
