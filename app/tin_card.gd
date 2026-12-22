class_name TinCard
extends Button
## Taste mit Bild, Titel und Wirkung. Dazu wahlweise Preis, Stufen oder eine Platznummer.
## Zeichnet alles selbst, statt je Zeile einen Knoten zu haben.

const SIDE := 12.0
const PIP := 7.0

var picture := 40.0:  ## Kantenlänge des Bilds
	set(value):
		picture = value
		queue_redraw()
var _atlas: Texture2D
var _region := Rect2()
var _tint := Color.WHITE
var _title := ""
var _effect := ""
var _price := -1
var _note := ""
var _note_color := Hud.DIM
var _level := 0
var _levels := 0
var _rank := 0
var _rich := true


func _init(new_size: Vector2) -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = new_size
	Hud.dress(self, false)


## tint: Einfarbige Symbole aus app/icons.svg brauchen eine Farbe, bunte Bilder nicht.
func show_picture(atlas: Texture2D, region: Rect2, tint := Color.WHITE) -> void:
	_atlas = atlas
	_region = region
	_tint = tint
	queue_redraw()


func show_text(title: String, effect: String) -> void:
	if title != _title or effect != _effect:
		_title = title
		_effect = effect
		queue_redraw()


## rich: Der Spieler kann es sich leisten.
func show_price(amount: int, rich: bool) -> void:
	if amount != _price or rich != _rich or _note:
		_price = amount
		_rich = rich
		_note = ""
		queue_redraw()


## Statt eines Preises, zum Beispiel „Fertig ausgebaut“.
func show_note(text: String, color := Hud.DIM) -> void:
	if text != _note or color != _note_color:
		_note = text
		_note_color = color
		_price = -1
		queue_redraw()


func show_level(level: int, levels: int) -> void:
	if level != _level or levels != _levels:
		_level = level
		_levels = levels
		queue_redraw()


## Platznummer rechts oben, 0 = keine.
func show_rank(rank: int) -> void:
	if rank != _rank:
		_rank = rank
		queue_redraw()


func _draw() -> void:
	var left := SIDE
	if _atlas:
		var tint := _tint if not disabled or _tint == Color.WHITE else _tint.darkened(0.35)
		draw_texture_rect_region(_atlas, Rect2(left, (size.y - picture) / 2.0, picture, picture), _region, tint)
		left += picture + 11.0
	var room := size.x - left - SIDE
	var lines := 3 if _price >= 0 or _note else 2
	var y := size.y / 2.0 - (13.0 if lines == 3 else 3.0)
	var corner := 0.0  # was rechts oben steht, nimmt dem Titel Platz
	if _levels > 1:
		corner = _levels * (PIP + 2.0) + 4.0
		for i in _levels:
			var pip := Rect2(size.x - SIDE - (_levels - i) * (PIP + 2.0) + 2.0, y - 10.0, PIP, PIP)
			draw_rect(pip, Hud.GOLD if i < _level else Hud.EDGE)  # nur volle Flächen, die fasst Godot zusammen
			draw_rect(pip.grow(-1.0), Hud.GLOW if i < _level else Hud.SHADE)
	elif _rank > 0:
		corner = 26.0
		draw_string(Hud.FONT, Vector2(size.x - SIDE - 30.0, y + 1.0), str(_rank), HORIZONTAL_ALIGNMENT_RIGHT, 30.0, 20, Hud.GOLD)
	Hud.fit(self, _title, Vector2(left, y), room - corner, 19, Hud.CREAM)
	Hud.fit(self, _effect, Vector2(left, y + 21.0), room, 16, Hud.DIM)
	if _note:
		Hud.fit(self, _note, Vector2(left, y + 43.0), room, 16, _note_color)
	elif _price >= 0:
		var faded := Color.WHITE if _rich else Color(0.62, 0.55, 0.5)
		draw_texture_rect_region(Hud.SYMBOLS, Rect2(left, y + 28.0, 18, 18), Hud.symbol_region(Hud.BUTTON), faded)
		draw_string(Hud.FONT, Vector2(left + 24.0, y + 43.0), Hud.number(_price), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Hud.GOLD * faded)
