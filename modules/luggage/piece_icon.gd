class_name PieceIcon
extends TextureRect
## Bild eines Sammelstücks aus pieces.svg. Was noch fehlt, ist nur ein matter Schatten.

const ICONS := preload("res://modules/luggage/pieces.svg")


func _init(side: float) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = ICONS
	texture = atlas
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(side, side)


func show_piece(id: StringName, found: bool) -> void:
	(texture as AtlasTexture).region = region(id)
	self_modulate = Color.WHITE if found else Color(0.34, 0.27, 0.21, 0.5)
	tooltip_text = LuggageSim.PIECES[id] if found else "Fehlt noch"


static func region(id: StringName) -> Rect2:
	var side := float(ICONS.get_width())
	return Rect2(0, LuggageSim.PIECES.keys().find(id) * side, side, side)
