class_name TinPanel
extends PanelContainer
## Tafel mit Schild am oberen Rand. Ohne Titel fehlt das Schild. Über Hud.panel() bauen.

const TALL := 28.0

var title := "":
	set(value):
		if value != title:
			title = value
			_dress()
var hot := false:  ## glühender Rand: Hier gibt es gerade etwas zu entscheiden
	set(value):
		if value != hot:
			hot = value
			_dress()


func _init(new_title := "", new_hot := false) -> void:
	title = new_title
	hot = new_hot
	_dress()


func _dress() -> void:
	var plate := Plate.of(Plate.Kind.HOT_PANEL if hot else Plate.Kind.PANEL, Vector2(20, 17) if title else Vector2(20, 12), 4.0 if title else 0.0)
	add_theme_stylebox_override("panel", plate)
	queue_redraw()


func _draw() -> void:
	if title == "":
		return
	var wide := Hud.FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 48.0
	var area := Rect2((size.x - wide) / 2.0, -TALL / 2.0, wide, TALL)
	draw_style_box(Plate.of(Plate.Kind.NAME, Vector2.ZERO), area)
	draw_string(Hud.FONT, Vector2(area.position.x, area.get_center().y + 6.0), title, HORIZONTAL_ALIGNMENT_CENTER, wide, 18, Hud.GOLD)
