class_name Plate
extends StyleBox
## Tafeln und Tasten aus Blech, gemalt von tools/plates.py. Ein Bild für alles, darum fasst
## Godot sie in einem Zeichenaufruf zusammen. Die Kanten altern mit dem Zug: `tier`.

enum Kind {
	PANEL, HOT_PANEL,
	BUTTON, BUTTON_HOVER, BUTTON_DOWN, BUTTON_OFF,
	MAIN, MAIN_HOVER, MAIN_DOWN, MAIN_OFF,
	CHOSEN, NAME, WELL, EMBER,
}

const SHEET := preload("res://app/textures/plates.webp")
const SCALE := 3.0  ## Pixel je Punkt
const BLEED := 10.0  ## Schatten und Schein außerhalb der Fläche
const CORNER := 14.0
const MIDDLE := 8.0
const CELL := (BLEED + CORNER) * 2.0 + MIDDLE

static var tier := 0  ## 0 = Rost, 1 = geflickt, 2 = Messing
static var _made: Dictionary[Array, Plate] = {}

var kind := Kind.PANEL


## Gleiche Tafeln teilen sich ein Objekt. drop rückt den Inhalt nach unten, right gilt statt margin.x.
static func of(kind: Kind, margin: Vector2, drop := 0.0, right := -1.0) -> Plate:
	var key := [kind, margin, drop, right]
	if not _made.has(key):
		var plate := Plate.new()
		plate.kind = kind
		plate.content_margin_left = margin.x
		plate.content_margin_right = margin.x if right < 0.0 else right
		plate.content_margin_top = margin.y + drop
		plate.content_margin_bottom = margin.y - drop
		_made[key] = plate
	return _made[key]


static func set_tier(value: int) -> void:
	if value == tier:
		return
	tier = value
	for plate: Plate in _made.values():
		plate.emit_changed()


## Neun Teile: Ecken fest, Kanten und Mitte gedehnt. Schmale Flächen bekommen kleinere Ecken.
func _draw(to: RID, rect: Rect2) -> void:
	var corner := minf(CORNER, minf(rect.size.x, rect.size.y) / 2.0)
	if corner <= 0.0:
		return
	var at := Vector2(kind, tier) * CELL
	var from: Array[float] = [0.0, BLEED + corner, CELL - BLEED - corner, CELL]
	var down := from.duplicate()
	var tall := corner
	if kind == Kind.NAME:  # Die Nieten sitzen auf halber Höhe, darum wird das Schild als Ganzes gestaucht.
		tall = rect.size.y / 2.0
		down = [0.0, CELL / 2.0, CELL / 2.0, CELL]
	var x: Array[float] = [rect.position.x - BLEED, rect.position.x + corner, rect.end.x - corner, rect.end.x + BLEED]
	var y: Array[float] = [rect.position.y - BLEED, rect.position.y + tall, rect.end.y - tall, rect.end.y + BLEED]
	for row in 3:
		for column in 3:
			var target := Rect2(x[column], y[row], x[column + 1] - x[column], y[row + 1] - y[row])
			if target.size.x <= 0.0 or target.size.y <= 0.0:
				continue
			var source := Rect2(at + Vector2(from[column], down[row]), Vector2(from[column + 1] - from[column], down[row + 1] - down[row]))
			RenderingServer.canvas_item_add_texture_rect_region(to, target, SHEET.get_rid(), Rect2(source.position * SCALE, source.size * SCALE))
