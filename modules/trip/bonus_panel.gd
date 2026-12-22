class_name BonusPanel
extends TinPanel
## Das Angebot an einem Halt: drei Sachen, eine darf mit. Wer nichts sagt, bekommt die Vorgabe.
## Drängelt nicht: Es ist nur eine Tafel unter dem Fahrplan, gespielt wird daneben weiter.

signal chosen(id: StringName)

const ICONS := preload("res://modules/trip/boni.svg")
const WIDE := 372.0

var _shown: Array[StringName] = []
var _rows := VBoxContainer.new()
var _cards: Array[Card] = []
var _left := Hud.bar(0, 7)
var _otherwise := Hud.label("", 16, Hud.DIM)


func _init() -> void:
	super("Eins darf mit", true)
	_rows.add_theme_constant_override("separation", 7)
	add_child(_rows)
	for i in Boni.CHOICES:
		var card := Card.new(Vector2(WIDE, 58))
		card.pressed.connect(func() -> void: chosen.emit(card.id))
		_cards.append(card)
		_rows.add_child(card)
	_left.max_value = 1.0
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
	title = "%s: Eins darf mit" % place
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
	extends TinCard
	var id: StringName

	func show_bonus(new_id: StringName, rank := 0) -> void:
		id = new_id
		show_picture(ICONS, BonusPanel.icon_region(id))
		show_text(Boni.ALL[id]["name"], Boni.ALL[id]["effect"])
		show_rank(rank)
