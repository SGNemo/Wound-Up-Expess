class_name ReelScreen
extends MeshInstance3D
## Walzenbild aus 5x3 Feldern samt Lampenrahmen, ein einziger Zeichenaufruf.
## Kennt keine Spielregeln: Jeder Automat gibt seine Symbole und Bilder hinein und
## sagt, wann welche Walze steht, was leuchtet und was sich füllt.

const REELS := 5
const ROWS := 3
const SIZE := Vector2(3.12, 1.98)
const OVERSHOOT := 0.4  ## Walzen federn beim Halten leicht nach

var _look := ShaderMaterial.new()
var _grid: PackedInt32Array


## symbols: Textur mit quadratischen Symbolen untereinander, die ersten "paying" laufen vorbei.
func _init(symbols: Texture2D, paying: int, grid: PackedInt32Array) -> void:
	var quad := QuadMesh.new()
	quad.size = SIZE
	mesh = quad
	_look.shader = preload("res://app/reel_screen.gdshader")
	material_override = _look
	_grid = grid
	_look.set_shader_parameter("symbols", symbols)
	_look.set_shader_parameter("symbol_count", float(symbols.get_height()) / symbols.get_width())
	_look.set_shader_parameter("paying", paying)
	_look.set_shader_parameter("surfaces", Patina.SURFACES)
	_look.set_shader_parameter("grid", _grid)
	rest()
	light(PackedFloat32Array())
	glow(PackedFloat32Array())
	clear_fill()


## Neues Bild, das alte läuft nach unten heraus.
func spin_to(grid: PackedInt32Array) -> void:
	_look.set_shader_parameter("old_grid", _grid)
	_grid = grid
	_look.set_shader_parameter("grid", _grid)


## stops: Sekunde je Walze, in der sie steht. hot_from: ab dieser Walze fiebert man mit.
func roll(now: float, stops: PackedFloat32Array, hot_from: int) -> void:
	var left_over := PackedFloat32Array()
	var blur := PackedFloat32Array()
	var heat := PackedFloat32Array()
	var travel := PackedInt32Array()
	for i in REELS:
		var stop := stops[i]
		travel.append(roundi(stop * 11.0) + 3)
		var left := clampf(now / stop, 0.0, 1.0) - 1.0
		left_over.append(-travel[i] * left * left * ((1.0 + OVERSHOOT) * left + OVERSHOOT))
		blur.append(clampf(travel[i] / stop * absf(3.0 * (1.0 + OVERSHOOT) * left * left + 2.0 * OVERSHOOT * left) * 0.02, 0.0, 0.9))
		heat.append(1.0 if i >= hot_from and now < stop and now >= stops[maxi(i - 1, 0)] else 0.0)
	_look.set_shader_parameter("travel", travel)
	_look.set_shader_parameter("rest", left_over)
	_look.set_shader_parameter("blur", blur)
	_look.set_shader_parameter("heat", heat)


func rest() -> void:
	var zero := PackedFloat32Array([0, 0, 0, 0, 0])
	_look.set_shader_parameter("travel", PackedInt32Array([99, 99, 99, 99, 99]))
	for key: String in ["rest", "blur", "heat"]:
		_look.set_shader_parameter(key, zero)


## Helligkeit je Feld, leer = nichts. dim dunkelt den Rest ab.
func light(cells: PackedFloat32Array, dim := 0.0) -> void:
	_look.set_shader_parameter("lit", _all_cells(cells))
	_look.set_shader_parameter("dim", dim)
	_look.set_shader_parameter("line_strength", 0.0)


## Beleuchtet eine Kette und verbindet sie: erste Walze, dann die Zeile je Walze.
func light_chain(first: int, rows: PackedInt32Array) -> void:
	var cells := _all_cells([])
	for i in rows.size():
		cells[(first + i) * ROWS + rows[i]] = 1.0
	light(cells, 1.0)
	var line := rows.duplicate()
	line.resize(REELS)
	_look.set_shader_parameter("line_rows", line)
	_look.set_shader_parameter("line_from", first)
	_look.set_shader_parameter("line_length", rows.size())
	_look.set_shader_parameter("line_strength", 1.0)


## Felder, die von innen glühen, zusätzlich zu light().
func glow(cells: PackedFloat32Array) -> void:
	_look.set_shader_parameter("ember", _all_cells(cells))


## Walzen, die sich von unten mit einem Symbol füllen, 0 bis 1.
func fill(amounts: PackedFloat32Array, symbols: PackedInt32Array) -> void:
	_look.set_shader_parameter("fill", amounts)
	_look.set_shader_parameter("fill_symbol", symbols)


func clear_fill() -> void:
	fill(PackedFloat32Array([0, 0, 0, 0, 0]), PackedInt32Array([0, 0, 0, 0, 0]))


## Großes Fenster, in dem ein Symbol gezogen wird. at: Symbol in der Mitte, läuft im Kreis.
func stamp(open: float, at := 0.0, blur := 0.0, shine := 0.0) -> void:
	_look.set_shader_parameter("stamp", open)
	_look.set_shader_parameter("stamp_at", at)
	_look.set_shader_parameter("stamp_blur", blur)
	_look.set_shader_parameter("stamp_shine", shine)


## pulse: Takt des Leuchtens, chase und festive: Lauflicht im Rahmen.
func animate(pulse: float, chase: float, festive: float, aged: float, tint: Color) -> void:
	_look.set_shader_parameter("pulse", pulse)
	_look.set_shader_parameter("chase", chase)
	_look.set_shader_parameter("festive", festive)
	_look.set_shader_parameter("aged", aged)
	_look.set_shader_parameter("tint", tint)


static func _all_cells(cells: PackedFloat32Array) -> PackedFloat32Array:
	var all := cells.duplicate()
	all.resize(REELS * ROWS)
	return all
