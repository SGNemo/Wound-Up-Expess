class_name SlotGame
extends GameRules
## Regeln des Automaten: 5 Walzen, 3 Reihen, keine festen Linien. Eine Kette aus
## gleichen Symbolen, die sich auf Nachbarwalzen berühren (auch schräg), zahlt ab 3,
## egal auf welcher Walze sie anfängt. Je Symbol zählt die längste Kette.
## Gäste spielen im Schnelldurchlauf nach guest_table, du Bild für Bild.

enum { NUT, COAL, GEAR, OIL, LANTERN, BELL, WATCH, SEVEN, WILD, TICKET }

const REELS := 5
const ROWS := 3
const PAYING := 8  ## NUT bis SEVEN
const NAMES: Array[String] = [
	"Schraubenmutter", "Kohle", "Zahnrad", "Ölkanne", "Laterne", "Glocke", "Taschenuhr", "Sieben", "Schlüssel", "Fahrschein",
]

## Gewinn für Ketten aus 3, 4, 5, in Zehnteln des Einsatzes.
const PAYS: Array[Array] = [
	[2, 5, 15],
	[2, 5, 15],
	[3, 8, 20],
	[4, 10, 30],
	[5, 15, 50],
	[8, 25, 100],
	[12, 40, 200],
	[25, 100, 500],
]
const TICKETS_NEEDED := 3
const FILLS_NEEDED := 3  ## auf so vielen Walzen muss ein Glutzeichen liegen, damit es sie füllt
const FILL_TIMES := 6  ## volle Walzen zahlen so oft wie eine Kette

## Gewichte der Symbole Mutter bis Schlüssel. Solange vergessene Knöpfe im Kasten
## stecken, klemmt er zu deinen Gunsten: mehr Schlüssel.
const WEIGHTS: Array[int] = [18, 18, 16, 14, 12, 9, 7, 4, 2]
const WEIGHTS_LUCKY: Array[int] = [18, 18, 16, 14, 12, 9, 7, 4, 6]
const GLOW_WEIGHT := 13  ## so oft kommt ein Glutzeichen in den Freispielen mindestens
const TICKET_CHANCE := 0.11  ## je Walze

const GUESTS := {2: 200, 3: 80, 5: 30, 12: 5}  ## zahlt 85 % zurück


func _init() -> void:
	title = "Automaten"
	guest_table = PayTable.new(GUESTS)


## Gewichte der Symbole Mutter bis Schlüssel für diesen Dreh.
static func weights(lucky: bool, glow := PackedInt32Array()) -> Array[int]:
	var result: Array[int] = (WEIGHTS_LUCKY if lucky else WEIGHTS).duplicate()
	for symbol in glow:
		result[symbol] = maxi(result[symbol], GLOW_WEIGHT)
	return result


## Bild als 15 Symbole, Walze für Walze, je von oben nach unten.
func draw_grid(rng: RandomNumberGenerator, lucky: bool, glow := PackedInt32Array()) -> PackedInt32Array:
	var chances := weights(lucky, glow)
	var total := 0
	for weight in chances:
		total += weight
	var grid := PackedInt32Array()
	for reel in REELS:
		for row in ROWS:
			var roll := rng.randi_range(0, total - 1)
			var symbol := 0
			while roll >= chances[symbol]:
				roll -= chances[symbol]
				symbol += 1
			grid.append(symbol)
		if rng.randf() < TICKET_CHANCE:
			grid[reel * ROWS + rng.randi_range(0, ROWS - 1)] = TICKET
	return grid


## Alle Ketten, die teuerste zuerst: [Symbol, Zehntel des Einsatzes, erste Walze, Zeile je Walze ...].
static func hits(grid: PackedInt32Array) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for symbol in PAYING:
		var chain := _longest_chain(grid, symbol)
		if chain.size() >= 4:
			var hit := PackedInt32Array([symbol, PAYS[symbol][chain.size() - 4]])
			hit.append_array(chain)
			found.append(hit)
	found.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return a[1] > b[1])
	return found


static func hit_length(hit: PackedInt32Array) -> int:
	return hit.size() - 3


## [erste Walze, Zeile je Walze ...]. Schlüssel ersetzen, mindestens ein echtes
## Symbol muss dabei sein; reine Schlüsselketten zählen als Sieben.
static func _longest_chain(grid: PackedInt32Array, symbol: int) -> PackedInt32Array:
	var best := PackedInt32Array()
	if not grid.has(symbol) and symbol != SEVEN:
		return best
	# Längste Ketten, die in jeder Zeile der vorigen Walze enden: ohne und mit echtem Symbol.
	var before: Array[PackedInt32Array] = [[], [], [], [], [], []]
	for reel in REELS:
		var here: Array[PackedInt32Array] = [[], [], [], [], [], []]
		for row in ROWS:
			var cell := grid[reel * ROWS + row]
			if cell != symbol and cell != WILD:
				continue
			for genuine in 2:
				var longest := PackedInt32Array()
				if cell == symbol and genuine == 0:
					continue
				for from in range(maxi(row - 1, 0), mini(row + 2, ROWS)):
					var candidates: Array[PackedInt32Array] = [before[from * 2 + genuine]]
					if cell == symbol:
						candidates.append(before[from * 2])
					for candidate in candidates:
						# Bei Gleichstand lieber geradeaus.
						if candidate.size() > longest.size() or (candidate.size() == longest.size() and from == row):
							longest = candidate
				if longest.is_empty() and cell == WILD and genuine == 1:
					continue
				var chain := longest.duplicate() if longest.size() > 0 else PackedInt32Array([reel])
				chain.append(row)
				here[row * 2 + genuine] = chain
				if chain.size() > best.size() and (genuine == 1 or symbol == SEVEN):
					best = chain
		before = here
	return best


## Glutzeichen füllen ihre Walzen, wenn sie auf genug davon liegen:
## [Symbol, Zehntel des Einsatzes, Walze ...]. Die Walzen müssen nicht nebeneinander liegen.
static func fills(grid: PackedInt32Array, glow: PackedInt32Array) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for symbol in glow:
		var fill := PackedInt32Array([symbol, 0])
		for reel in REELS:
			if on_reel(grid, reel, symbol):
				fill.append(reel)
		var reels := fill.size() - 2
		if reels >= FILLS_NEEDED:
			fill[1] = PAYS[symbol][reels - 3] * FILL_TIMES
			found.append(fill)
	return found


static func on_reel(grid: PackedInt32Array, reel: int, symbol: int) -> bool:
	for row in ROWS:
		if grid[reel * ROWS + row] == symbol:
			return true
	return false


## Neues Glutzeichen für die Freispiele, keines doppelt.
func draw_glow(rng: RandomNumberGenerator, taken: PackedInt32Array) -> int:
	var left: Array[int] = []
	for symbol in PAYING:
		if not taken.has(symbol):
			left.append(symbol)
	return left[rng.randi_range(0, left.size() - 1)]
