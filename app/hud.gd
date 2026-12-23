class_name Hud
extends CanvasLayer
## Alles Flache auf dem Bildschirm. Maße gelten für 1280 x 720, Godot skaliert mit.
## Regel: Es gibt immer nur eine große Meldung und je Tafel nur eine glühende Taste.
## Bausteine für alle Tafeln: panel, button, toggle, bar, rule, label, icon, dazu TinCard.

## Einfarbige Zeichen, gleiche Reihenfolge wie in app/icons.svg.
enum Icon {
	SLOT, WHEEL, PIGGY, BAR, TABLES, KEY, RAT, OIL, GAUGE, STAKE,
	TICKET, SEAT, WAGON, SPOTS, CHIP, MENU,
	GUEST, CLOCK, CASE, HOUSE, PAPER, SAVE, LOAD, SMALL, DOOR, HELP,
	PANTRY, DRINK, FOOD, CARDS,
}

const FONT := preload("res://app/fonts/Limelight.woff2")  ## Überschriften und Zahlen
const TEXT_FONT := preload("res://app/fonts/JosefinSans-SemiBold.woff2")
const SYMBOLS := preload("res://modules/slot/symbols.svg")
const ICONS := preload("res://app/icons.svg")
const BUTTON := 10  ## Platz des Knopfs in symbols.svg
const LOCOMOTIVE := 11
const GOLD := Color(1.0, 0.6, 0.24)  ## glimmende Zahlen
const CREAM := Color(0.95, 0.85, 0.71)
const DIM := Color(0.69, 0.57, 0.47)
const HOT := Color(1.0, 0.82, 0.55)  ## Schrift auf gewählten Tasten
const FAINT := Color(0.5, 0.41, 0.33)  ## nur für Beiwerk wie Zifferntasten
const EDGE := Color(0.42, 0.29, 0.2)
const RED := Color(0.72, 0.24, 0.05)  ## Glut, zum Beispiel auf Chips
const GLOW := Color(0.92, 0.38, 0.08)  ## gefüllte Balken
const RUST := Color(0.5, 0.35, 0.23)
const SHADE := Color(0.05, 0.025, 0.015)
const MESSAGE_SECONDS := 4.5
const HINT_SECONDS := 45.0  ## so lange stehen die Tasten rechts unten, danach nur noch im Menü

## Knöpfe, die schon gewonnen, aber noch nicht gezeigt sind (Walzen laufen, Kugel rollt).
var hidden_buttons: int:
	get:
		var sum := 0
		for amount in _hidden.values():
			sum += amount
		return sum
var corner := VBoxContainer.new()  ## Platz oben rechts, für Ziel und Fahrplan
var corner_taken := false  ## dort steht ein Angebot, alles andere wartet so lange

var _hidden: Dictionary[StringName, int] = {}  ## je Spiel
var _large := _layer()
var _shade := ColorRect.new()  ## verdunkelt alles hinter einem Blatt
var _small := _layer()
var _count := label("0", 38, GOLD, true)
var _small_count := label("0", 54, GOLD, true)
var _small_status := label("", 46, CREAM)
var _strip := Strip.new()
var _purse: PanelContainer
var _shown := -1.0
var _written := -1
var _next_clink := 0
var _bottom := CenterContainer.new()
var _station: Station
var _wayfinder := VBoxContainer.new()
var _signs: Dictionary[Station, WaySign] = {}
var _message := PanelContainer.new()
var _message_title := label("", 50, GOLD, true)
var _message_text := label("", 23, CREAM)
var _message_left := 0.0
var _message_seconds := MESSAGE_SECONDS
var _hint: Label
var _hint_left := HINT_SECONDS
var _menu: Control
var _story: TinPanel
var _story_text := label("", 25, CREAM)
var _story_next: Button


func _init() -> void:
	var theme := ThemeDB.get_default_theme()
	theme.set_stylebox("panel", "TooltipPanel", Plate.of(Plate.Kind.BUTTON, Vector2(12, 8)))
	theme.set_font("font", "TooltipLabel", TEXT_FONT)
	theme.set_font_size("font_size", "TooltipLabel", 16)
	theme.set_color("font_color", "TooltipLabel", CREAM)
	_build_vignette()
	_build_purse()
	_place(corner, Control.PRESET_TOP_RIGHT, Vector2(-18, 14))
	_large.add_child(corner)

	# Meldung und Tafel stehen übereinander, so verdeckt die Meldung weder Walzen noch Gesichter.
	var lower := VBoxContainer.new()
	lower.alignment = BoxContainer.ALIGNMENT_END
	lower.add_theme_constant_override("separation", 20)
	_build_message()
	lower.add_child(_message)
	lower.add_child(_bottom)
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(lower, Control.PRESET_CENTER_BOTTOM, Vector2(0, -18))
	_large.add_child(lower)

	_wayfinder.add_theme_constant_override("separation", 8)
	_place(_wayfinder, Control.PRESET_BOTTOM_LEFT, Vector2(18, -18))
	_large.add_child(_wayfinder)

	_hint = label("Klick oder WASD  laufen\nMausrad  Zoom\nEsc  Menü und alle Tasten", 16, DIM)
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


## Dunkles Band hinter der Meldung, damit sie auf jedem Bild zu lesen ist.
func _build_message() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.03, 0.015, 0.01, 0.0))
	gradient.set_color(1, Color(0.03, 0.015, 0.01, 0.0))
	gradient.add_point(0.17, Color(0.03, 0.015, 0.01, 0.86))
	gradient.add_point(0.83, Color(0.03, 0.015, 0.01, 0.86))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 4
	var band := StyleBoxTexture.new()
	band.texture = texture
	band.set_content_margin_all(10)
	band.content_margin_left = 150
	band.content_margin_right = 150
	_message.add_theme_stylebox_override("panel", band)
	_message.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.modulate.a = 0.0
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 0)
	_message.add_child(rows)
	for line: Label in [_message_title, _message_text]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(line)


func _build_purse() -> void:
	_purse = panel()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(symbol(BUTTON, 44))
	row.add_child(_count)
	_purse.add_child(row)
	_purse.position = Vector2(18, 14)
	_large.add_child(_purse)


## Das kleine Fenster ist 480 x 270, hier wird also alles mehr als halbiert.
func _build_small() -> void:
	_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_strip.offset_top = -Strip.TALL
	_small.add_child(_strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(symbol(BUTTON, 58))
	row.add_child(_small_count)
	_small_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_small_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_small_status)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_left = 30
	row.offset_right = -30
	row.offset_bottom = -22
	row.offset_top = -22
	_small.add_child(row)
	_small.visible = false
	_ignore_mouse(_small)


func _build_story() -> void:
	_story = panel()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_story_text.custom_minimum_size = Vector2(760, 0)
	_story_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_next = button("Weiter", true)
	_story_next.size_flags_horizontal = Control.SIZE_SHRINK_END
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
	var sign := WaySign.new(station.title, station.icon)
	sign.pressed.connect(go)
	sign.visible = station.open
	_wayfinder.add_child(sign)
	_signs[station] = sign
	_count_signs()


func set_station_open(station: Station, open: bool) -> void:
	if _signs[station].visible != open:
		_signs[station].visible = open
		_count_signs()


## Der wievielte sichtbare Platz, ab 1. null, wenn es ihn nicht gibt.
func station_at(digit: int) -> Station:
	for station in _signs:
		if _signs[station].visible and _signs[station].digit == digit:
			return station
	return null


func _count_signs() -> void:
	var digit := 0
	for sign: WaySign in _signs.values():
		if sign.visible:
			digit += 1
			sign.digit = digit


func hide_buttons(game: StringName, amount: int) -> void:
	_hidden[game] = amount


## Lässt am Wegweiser die Lampe glimmen, wenn es dort etwas zu tun gibt.
func set_calling(station: Station, calling: bool) -> void:
	if _signs.has(station):
		_signs[station].calling = calling


func set_wayfinder_visible(value: bool) -> void:
	_wayfinder.visible = value


func show_station(station: Station) -> void:
	if station == _station:
		return
	if _station:
		_station.panel.visible = false
		_signs[_station].here = false
	_station = station
	if _station:
		_station.panel.visible = true
		_signs[_station].here = true


## Die eine große Meldung. Eine neue ersetzt die alte.
func announce(title: String, text: String, seconds := MESSAGE_SECONDS) -> void:
	_message_title.text = title
	_message_text.text = text
	_message_left = seconds
	_message_seconds = seconds


func is_announcing() -> bool:
	return _message_left > 0.0


## share: wie weit der Zug bis dahin ist, unter 0 = kein Balken. wants: Der Spieler wird gebraucht.
func set_small_status(text: String, share := -1.0, wants := false) -> void:
	if _small_status.text != text:
		_small_status.text = text
	_small_status.modulate = HOT if wants else Color.WHITE
	_strip.show_share(share)


func tell(speaker: String, text: String, next: Callable, next_text: String) -> void:
	_story.visible = true
	_show_frame(false)
	_story.title = speaker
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
	_show_frame(false)
	sheet.visible = true
	_message_left = 0.0
	_message.modulate.a = 0.0


func close_sheet(sheet: Control) -> void:
	_shade.visible = false
	_show_frame(true)
	sheet.visible = false


## Taste unter dem Geldbeutel.
func add_menu(menu: Control) -> void:
	_menu = menu
	menu.visible = not _story.visible and not _shade.visible
	menu.position = Vector2(18, 90)
	_large.add_child(menu)
	_large.move_child(menu, _shade.get_index())


func end_story() -> void:
	_story.visible = false
	_show_frame(true)


## Geldbeutel, Menü und Fahrplan. Fehlen, solange jemand erzählt oder ein Blatt offen liegt.
func _show_frame(value: bool) -> void:
	_purse.visible = value
	corner.visible = value
	if _menu:
		_menu.visible = value


func refresh(delta: float, buttons: int) -> void:
	var goal := float(buttons - hidden_buttons)
	if _shown < 0.0:
		_shown = goal
	_shown = move_toward(_shown, goal, maxf(120.0, absf(goal - _shown) * 4.0) * delta)
	if roundi(_shown) != _written:
		if roundi(_shown) > _written and _written >= 0 and Time.get_ticks_msec() >= _next_clink:
			_next_clink = Time.get_ticks_msec() + randi_range(55, 95)
			Sound.play(&"button", -17.0, randf_range(0.85, 1.25))
		_written = roundi(_shown)
		_count.text = number(_written)
		_small_count.text = _count.text
	_count.modulate = _count.modulate.lerp(Color(1.5, 1.4, 1.1) if goal > _shown else Color.WHITE, 1.0 - exp(-8.0 * delta))
	if _hint_left > 0.0 and _station == null and _wayfinder.visible:
		_hint_left -= delta
		_hint.modulate.a = clampf(_hint_left, 0.0, 1.0)
	_hint.visible = _station == null and _hint_left > 0.0 and _purse.visible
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


## Wie write, aber linksbündig und auf der Grundlinie. Zu langer Text wird kleiner, bis er passt.
static func fit(on: Control, text: String, at: Vector2, room: float, size: int, color := CREAM) -> void:
	while size > 13 and TEXT_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		size -= 1
	on.draw_string(TEXT_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Glimmende Lampe: Hier gibt es etwas zu tun.
static func lamp(on: Control, at: Vector2) -> void:
	on.draw_style_box(Plate.of(Plate.Kind.EMBER, Vector2.ZERO), Rect2(at - Vector2(5, 5), Vector2(10, 10)))


## Tafel. Mit Titel bekommt sie ein Schild am oberen Rand.
static func panel(title := "", hot := false) -> TinPanel:
	return TinPanel.new(title, hot)


## Blechtaste. big: die eine glühende Haupttaste der Tafel.
static func button(text: String, big: bool, symbol := -1) -> Button:
	var result := Button.new()
	result.text = text
	dress(result, big)
	if symbol >= 0:
		var atlas := AtlasTexture.new()
		atlas.atlas = ICONS
		atlas.region = icon_region(symbol)
		result.icon = atlas
		result.expand_icon = false
		result.add_theme_constant_override("icon_max_width", 22)
		result.add_theme_constant_override("h_separation", 10)
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			result.add_theme_color_override("icon_%s_color" % state, HOT if big else GOLD)
	return result


## Kleidet eine Taste ein. Ohne Tastaturfokus, sonst schluckt sie Tab und Leertaste.
static func dress(target: Button, big: bool) -> void:
	target.focus_mode = Control.FOCUS_NONE
	if not target.has_meta(&"big"):
		target.pressed.connect(Sound.click.bind(target))
	target.set_meta(&"big", big)
	target.add_theme_font_override("font", FONT if big else TEXT_FONT)
	target.add_theme_font_size_override("font_size", 27 if big else 19)
	target.add_theme_color_override("font_color", Color(1.0, 0.92, 0.8) if big else CREAM)
	for state: String in ["hover", "pressed", "hover_pressed"]:
		target.add_theme_color_override("font_%s_color" % state, Color(1.0, 0.95, 0.86))
	target.add_theme_color_override("font_disabled_color", Color(0.5, 0.42, 0.35))
	var first := Plate.Kind.MAIN if big else Plate.Kind.BUTTON
	var margin := Vector2(22, 9) if big else Vector2(15, 9)
	var states: Array[String] = ["normal", "hover", "pressed", "disabled"]
	for i in states.size():  # gleiche Reihenfolge wie in Plate.Kind
		target.add_theme_stylebox_override(states[i], Plate.of(first + i, margin, 1.0 if i == 2 else 0.0))
	target.add_theme_stylebox_override("hover_pressed", Plate.of(first + 2, margin, 1.0))


## Taste, die gedrückt bleibt.
static func toggle(text: String, symbol := -1) -> Button:
	var result := button(text, false, symbol)
	style_toggle(result)
	return result


static func style_toggle(target: Button) -> void:
	dress(target, false)
	target.toggle_mode = true
	for state: String in ["pressed", "hover_pressed"]:
		target.add_theme_stylebox_override(state, Plate.of(Plate.Kind.CHOSEN, Vector2(15, 9), 1.0))
		target.add_theme_color_override("font_%s_color" % state, HOT)


## Füllbalken aus Glut. Breite und Höhe über custom_minimum_size.
static func bar(wide: float, tall := 12.0) -> ProgressBar:
	var result := ProgressBar.new()
	result.show_percentage = false
	result.step = 0.0
	result.custom_minimum_size = Vector2(wide, tall)
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_stylebox_override("background", Plate.of(Plate.Kind.WELL, Vector2.ZERO))
	result.add_theme_stylebox_override("fill", Plate.of(Plate.Kind.EMBER, Vector2.ZERO))
	return result


## Trennlinie.
static func rule() -> Control:
	var line := ColorRect.new()
	line.color = Color(EDGE, 0.8)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## Einfarbiges Zeichen aus Hud.Icon.
static func icon(which: int, size: float, color := DIM) -> TextureRect:
	var result := symbol(0, size)
	(result.texture as AtlasTexture).atlas = ICONS
	(result.texture as AtlasTexture).region = icon_region(which)
	result.modulate = color
	return result


static func icon_region(which: int) -> Rect2:
	var side := float(ICONS.get_width())
	return Rect2(0, which * side, side, side)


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


## Dunkler Streifen im kleinen Fenster, unten der Weg bis zum nächsten Halt.
class Strip:
	extends Control
	const TALL := 128.0
	const LINE := 9.0
	var _share := -1.0

	func show_share(value: float) -> void:
		if absf(value - _share) * size.x >= 3.0:  # ein Punkt im kleinen Fenster
			_share = value
			queue_redraw()

	func _draw() -> void:
		var top := Color(0.03, 0.015, 0.01, 0.0)
		var low := Color(0.03, 0.015, 0.01, 0.9)
		draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [top, top, low, low])
		if _share >= 0.0:
			draw_rect(Rect2(0, size.y - LINE, size.x, LINE), SHADE)
			draw_rect(Rect2(0, size.y - LINE, size.x * _share, LINE), GLOW)
