class_name SlotGame
extends GameRules
## Regeln des Automaten: 5 Walzen, 3 Reihen, 10 Linien von links nach rechts.
## Gäste spielen im Schnelldurchlauf nach guest_table, du Bild für Bild.

enum { SPADE, HEART, CHERRY, BELL, DIAMOND, SEVEN, WILD, TICKET }

const REELS := 5
const ROWS := 3
const NAMES: Array[String] = ["Pik", "Herz", "Kirsche", "Glocke", "Diamant", "Sieben", "Schlüssel", "Fahrschein"]

## Gewinn für 3, 4, 5 gleiche auf einer Linie, in Zehnteln des Einsatzes.
const PAYS: Array[Array] = [
	[5, 10, 25],
	[5, 10, 25],
	[6, 18, 50],
	[10, 30, 100],
	[15, 60, 200],
	[30, 150, 1000],
	[30, 150, 1000],
]
## Zeile je Walze, 0 = oben.
const LINES: Array[Array] = [
	[1, 1, 1, 1, 1], [0, 0, 0, 0, 0], [2, 2, 2, 2, 2], [0, 1, 2, 1, 0], [2, 1, 0, 1, 2],
	[0, 0, 1, 2, 2], [2, 2, 1, 0, 0], [1, 0, 0, 0, 1], [1, 2, 2, 2, 1], [0, 1, 1, 1, 0],
]
const TICKETS_NEEDED := 3

## Gewichte der Symbole Pik bis Schlüssel. Solange vergessene Knöpfe im Kasten
## stecken, klemmt er zu deinen Gunsten: mehr Schlüssel.
const WEIGHTS: Array[int] = [24, 24, 20, 14, 9, 5, 3]
const WEIGHTS_LUCKY: Array[int] = [24, 24, 20, 14, 9, 5, 6]
const TICKET_CHANCE := 0.11  ## je Walze

const GUESTS := {2: 200, 3: 80, 5: 30, 12: 5}  ## zahlt 85 % zurück


func _init() -> void:
	title = "Automaten"
	guest_table = PayTable.new(GUESTS)


## Bild als 15 Symbole, Walze für Walze, je von oben nach unten.
func draw_grid(rng: RandomNumberGenerator, lucky: bool) -> PackedInt32Array:
	var weights := WEIGHTS_LUCKY if lucky else WEIGHTS
	var total := 0
	for weight in weights:
		total += weight
	var grid := PackedInt32Array()
	for reel in REELS:
		for row in ROWS:
			var roll := rng.randi_range(0, total - 1)
			var symbol := 0
			while roll >= weights[symbol]:
				roll -= weights[symbol]
				symbol += 1
			grid.append(symbol)
		if rng.randf() < TICKET_CHANCE:
			grid[reel * ROWS + rng.randi_range(0, ROWS - 1)] = TICKET
	return grid


## Alle Treffer: [Linie, Symbol, Anzahl, Zehntel des Einsatzes].
static func hits(grid: PackedInt32Array) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for line in LINES.size():
		var symbol := WILD
		var count := 0
		for reel in REELS:
			var here := grid[reel * ROWS + LINES[line][reel]]
			if here == TICKET or (here != WILD and symbol != WILD and here != symbol):
				break
			if here != WILD:
				symbol = here
			count += 1
		if count >= 3:
			found.append(PackedInt32Array([line, symbol, count, PAYS[symbol][count - 3]]))
	return found


static func count(grid: PackedInt32Array, symbol: int) -> int:
	return grid.count(symbol)
