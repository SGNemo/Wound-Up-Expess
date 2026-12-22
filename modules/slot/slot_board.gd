class_name SlotBoard
extends PanelContainer
## Tafel neben dem Automaten: was jede Kette zahlt und wie oft sie kommt.
## Gilt immer für den nächsten Dreh, also anders, solange der Kasten klemmt oder
## Freispiele laufen. Gerechnet wird nebenher in SlotOdds, nur wenn sich etwas ändert.

const ORDER: Array[int] = [
	SlotGame.SEVEN, SlotGame.WATCH, SlotGame.BELL, SlotGame.LANTERN, SlotGame.OIL, SlotGame.GEAR, SlotGame.COAL, SlotGame.NUT,
]
const HOT := Color(1.0, 0.82, 0.55)
const FACTS := 5

var _wanted: Array = []  ## [klemmt, Glutzeichen, Freispiele extra, Nieten bis voll, Einsatz]
var _shown: Array = []
var _computing: Array = []
var _result: Dictionary = {}
var _task := -1
var _facts: Array[Array] = []  ## je Zeile Beschriftung und Wert
var _pays: Dictionary[int, Array] = {}
var _chances: Dictionary[int, Array] = {}
var _note := Hud.label("", 14, Hud.DIM)


func _init() -> void:
	add_theme_stylebox_override("panel", Hud.plate(Hud.DARK, Hud.RUST, 2, 1, Vector2(14, 9)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_END
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 372
	rows.add_theme_constant_override("separation", 1)
	add_child(rows)
	for i in FACTS:
		var row := HBoxContainer.new()
		var what := Hud.label("", 16, Hud.CREAM)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := Hud.label("", 18, Hud.GOLD)
		row.add_child(what)
		row.add_child(value)
		rows.add_child(row)
		_facts.append([what, value, row])
	var line := ColorRect.new()
	line.color = Hud.EDGE
	line.custom_minimum_size.y = 1
	rows.add_child(line)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 0)
	rows.add_child(grid)
	grid.add_child(Hud.label("Kette", 14, Hud.DIM))
	for length in 3:
		grid.add_child(Hud.label("     aus %d" % (length + 3), 14, Hud.DIM))
	for symbol in ORDER:
		grid.add_child(Hud.symbol(symbol, 30))
		_pays[symbol] = []
		_chances[symbol] = []
		for i in 3:
			var cell := HBoxContainer.new()
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_constant_override("separation", 5)
			var pay := Hud.label("", 17, Hud.CREAM)
			pay.custom_minimum_size.x = 30
			pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			var chance := Hud.label("", 14, Hud.DIM)
			cell.add_child(pay)
			cell.add_child(chance)
			grid.add_child(cell)
			_pays[symbol].append(pay)
			_chances[symbol].append(chance)
	rows.add_child(_note)


func want(lucky: bool, glow: PackedInt32Array, extra_free_spins: int, pressure_full: int, stake: int) -> void:
	_wanted = [lucky, glow.duplicate(), extra_free_spins, pressure_full, stake]


## Holt fertige Zahlen ab und stößt neue an. Kostet nichts, solange sich nichts ändert.
func refresh() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_finish()
		_show()
	if _wanted != _shown:
		_computing = _wanted
		_task = WorkerThreadPool.add_task(_compute)


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_shown = _computing


func _exit_tree() -> void:
	if _task >= 0:
		_finish()


## Läuft nebenher und fasst nur _result an.
func _compute() -> void:
	_result = numbers(_computing[0], _computing[1], _computing[2], _computing[3])


## chains, fills: Chancen je Symbol auf 3, 4, 5. average: Schnitt je Dreh ohne Freispiele.
static func numbers(lucky: bool, glow: PackedInt32Array, extra_free_spins: int, pressure_full: int) -> Dictionary:
	var weights := SlotGame.weights(lucky, glow)
	var chains := {}
	var fills := {}
	for symbol in ORDER:
		chains[symbol] = SlotOdds.chain_chances(symbol, weights)
	for symbol in glow:
		fills[symbol] = SlotOdds.fill_chances(symbol, weights)
	return {
		"chains": chains, "fills": fills, "average": SlotOdds.average_spin(lucky, glow),
		"payback": SlotOdds.payback(lucky, extra_free_spins, pressure_full) if glow.is_empty() else 0.0,
	}


func _show() -> void:
	var glow: PackedInt32Array = _shown[1]
	var tickets := one_in(SlotOdds.sum(SlotOdds.ticket_chances()))
	var facts: Array[Array] = []
	if glow.is_empty():
		var measured: Dictionary = SlotOdds.MEASURED[_shown[0]]
		facts = [
			["Irgendein Gewinn", "%d von 100" % roundi(measured["any"] * 100.0)],
			["Einsatz zurück oder mehr", "%d von 100" % roundi(measured["even"] * 100.0)],
			["3/4/5 Fahrscheine: %d/%d/%d Freispiele" % SlotSim.FREE_SPINS.map(func(spins: int) -> int: return spins + _shown[2]), tickets],
			["Von 100 Knöpfen kommen zurück", "im Schnitt %d" % roundi(_result["payback"] * 100.0)],
		]
		_note.text = "Mal Einsatz. Schlüssel ersetzen alles außer Fahrscheine."
	else:
		for symbol in glow:
			facts.append(["Glutzeichen %s füllt Walzen" % SlotGame.NAMES[symbol], one_in(SlotOdds.sum(_result["fills"][symbol]))])
		facts.append(["Drei Fahrscheine, +%d Freispiele" % SlotSim.MORE_FREE_SPINS, tickets])
		facts.append(["Ein Freispiel bringt im Schnitt", "%s Knöpfe" % Hud.number(roundi(_result["average"] * _shown[4]))])
		_note.text = "Mal Einsatz. Hell: Glutzeichen auf 3, 4 oder 5 Walzen."
	for i in FACTS:
		_facts[i][2].visible = i < facts.size()
		if i < facts.size():
			_facts[i][0].text = facts[i][0]
			_facts[i][1].text = facts[i][1]
	for symbol in ORDER:
		var hot := glow.has(symbol)
		var chances: PackedFloat64Array = _result["fills" if hot else "chains"][symbol]
		for i in 3:
			_pays[symbol][i].text = tenths(SlotGame.PAYS[symbol][i] * (SlotGame.FILL_TIMES if hot else 1))
			_pays[symbol][i].add_theme_color_override("font_color", HOT if hot else Hud.CREAM)
			_chances[symbol][i].text = one_in(chances[i])
			_chances[symbol][i].add_theme_color_override("font_color", Hud.GOLD if hot else Hud.DIM)


## 0,0072 wird „1 von 140“. Ab hundert zwei gültige Stellen, mehr merkt sich keiner.
static func one_in(chance: float) -> String:
	var count := roundi(1.0 / chance)
	var step := 1
	while count / step >= 100:
		step *= 10
	return "1 von %s" % Hud.number(roundi(1.0 / chance / step) * step)


static func tenths(value: int) -> String:
	return String.num(value / 10.0).trim_suffix(".0").replace(".", ",")
