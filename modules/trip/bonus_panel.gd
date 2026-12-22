class_name BonusPanel
extends PanelContainer
## Das Angebot an einem Halt: drei Sachen, eine darf mit. Wer nichts sagt, bekommt die Vorgabe.
## Drängelt nicht: Es ist nur eine Tafel unter dem Fahrplan, gespielt wird daneben weiter.

signal chosen(id: StringName)

const ICONS := preload("res://modules/trip/boni.svg")
const WIDE := 372.0

var _shown: Array[StringName] = []
var _title := Hud.label("", 20, Hud.CREAM)
var _rows := VBoxContainer.new()
var _cards: Array[Card] = []
var _left := ProgressBar.new()
var _otherwise := Hud.label("", 15, Hud.DIM)


func _init() -> void:
	add_theme_stylebox_override("panel", Hud.plate(Hud.DARK, Hud.GOLD, 2, 1, Vector2(14, 10)))
	_rows.add_theme_constant_override("separation", 7)
	add_child(_rows)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(_title)
	for i in Boni.CHOICES:
		var card := Card.new(Vector2(WIDE, 58))
		card.pressed.connect(func() -> void: chosen.emit(card.id))
		_cards.append(card)
		_rows.add_child(card)
	_left.show_percentage = false
	_left.max_value = 1.0
	_left.step = 0.0
	_left.custom_minimum_size.y = 5
	_left.add_theme_stylebox_override("background", Hud.plate(Hud.SHADE, Hud.EDGE, 0, 1, Vector2.ZERO))
	_left.add_theme_stylebox_override("fill", Hud.plate(Hud.GLOW, Hud.GOLD, 0, 1, Vector2.ZERO))
	_rows.add_child(_left)
	_otherwise.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(_otherwise)
	visible = false


func show_offer(offer: Array[StringName], otherwise: StringName, place: String) -> void:
	visible = not offer.is_empty()
	if offer.is_empty():
		_shown = []
		return
	_otherwise.text = "Sonst nimmt der Zug: %s" % Boni.ALL[otherwise]["name"]
	if offer == _shown:
		return
	_shown = offer.duplicate()
	_title.text = "%s: Eins darf mit" % place
	for i in _cards.size():
		_cards[i].visible = i < offer.size()
		if i < offer.size():
			_cards[i].show_bonus(offer[i])


## 1 = gerade angekommen, 0 = Zeit um.
func show_left(share: float) -> void:
	if absf(_left.value - share) > 0.004:
		_left.value = share


static func icon_region(id: StringName) -> Rect2:
	var side := float(ICONS.get_width())
	return Rect2(0, Boni.ALL.keys().find(id) * side, side, side)


static func icon(id: StringName, size: float) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = ICONS
	atlas.region = icon_region(id)
	var result := TextureRect.new()
	result.texture = atlas
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.custom_minimum_size = Vector2(size, size)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Bild, Name und Wirkung eines Bonus. rank steht rechts, 0 = keiner.
class Card:
	extends Button
	var id: StringName
	var _name := Hud.label("", 18, Hud.CREAM)
	var _effect := Hud.label("", 14, Hud.DIM)
	var _rank := Hud.label("", 20, Hud.GOLD, true)

	func _init(size: Vector2) -> void:
		var plain := Hud.button("", false)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, plain.get_theme_stylebox(state))
		plain.free()
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = size
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_name.position = Vector2(size.y + 6, size.y / 2.0 - 23)
		_effect.position = Vector2(size.y + 6, size.y / 2.0 + 1)
		_rank.position.y = 3
		_rank.size = Vector2(size.x - 12, size.y / 2.0)
		_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for line: Label in [_name, _effect, _rank]:
			add_child(line)

	func show_bonus(new_id: StringName, rank := 0) -> void:
		id = new_id
		_name.text = Boni.ALL[id]["name"]
		_effect.text = Boni.ALL[id]["effect"]
		_rank.text = str(rank) if rank > 0 else ""
		queue_redraw()

	func _draw() -> void:
		if id != &"":
			var side := size.y - 14.0
			draw_texture_rect_region(ICONS, Rect2(9, 7, side, side), BonusPanel.icon_region(id))
