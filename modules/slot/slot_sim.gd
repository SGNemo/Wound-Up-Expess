class_name SlotSim
extends SimModule
## Der alte Automat, an dem du selbst spielst. Drei Fahrscheine bringen Freispiele.
## Vorher zieht der Kessel ein Glutzeichen. Liegt es auf mindestens drei Walzen,
## füllt es sie ganz. Drei Fahrscheine in den Freispielen bringen ein weiteres dazu.
## Jede Niete heizt den Kessel. Ist er voll, gibt es die Freispiele garantiert.

const HOARD := 20_000  ## vergessene Knöpfe; so lange zahlt er zu viel
const STAKES: Array[int] = [10, 20, 30, 50, 80, 120, 200]
const START_STAKES := 3  ## so viele Einsätze sind von Anfang an offen

const SPIN_USEC := 2_600_000  ## Walzen laufen, deckelt das Selbstspielen
const FASTER_USEC := 300_000  ## je Stufe
const SUSPENSE_USEC := 1_300_000  ## zwei Fahrscheine oder Glutzeichen liegen, die letzten Walzen laufen länger
const SHOW_USEC := 1_400_000  ## Zeit, einen großen Gewinn auszukosten
const AWARD_USEC := 7_000_000  ## Meldung zu den Freispielen, dann wird das Glutzeichen gezogen
const HITS_USEC := 700_000  ## so lange steht jeder Gewinn, auch ein kleiner
const FILL_REEL_USEC := 380_000  ## je Walze, die sich füllt
const FILL_SHOW_USEC := 1_300_000  ## danach steht das gefüllte Bild
const BIG_WIN := 5  ## ab diesem Vielfachen des Einsatzes

const FREE_SPINS: Array[int] = [8, 12, 20]  ## für 3, 4, 5 Fahrscheine
const EXTRA_FREE_SPINS := 1  ## je Stufe
const MORE_FREE_SPINS := 4  ## drei Fahrscheine mitten in der Freifahrt
const MAX_GLOW := 3  ## so viele Glutzeichen zugleich
const PRESSURE_FULL := 40  ## Nieten bis zur garantierten Freifahrt
const PRESSURE_STEP := 2  ## weniger je Stufe

var hoard := HOARD
var ready_usec := 0  ## ab dann ist der nächste Dreh möglich
var pressure := 30  ## der erste Kessel ist schon heiß
var free_left := 0
var free_stake := 0
var glow := PackedInt32Array()  ## Glutzeichen der laufenden Freispiele
var free_total := 0  ## Gewinn der laufenden oder letzten Freifahrt

## Letzter Dreh, nur zum Anzeigen, steht nicht im Spielstand.
var spin_usec := 0
var reels_usec := 0  ## dann stehen alle Walzen
var filled_usec := 0  ## dann sind die Glutzeichen ausgebreitet und der Gewinn steht
var last_grid := PackedInt32Array()
var last_hits: Array[PackedInt32Array] = []
var last_stake := 0
var last_payout := 0
var last_fills: Array[PackedInt32Array] = []
var last_glow := PackedInt32Array()  ## damit wurde gedreht
var last_drawn := -1  ## neu gezogenes Glutzeichen
var last_free := false
var last_award := 0  ## neu gewonnene Freifahrten


func is_lucky() -> bool:
	return hoard > 0


func open_stakes(simulation: Simulation) -> int:
	return mini(START_STAKES + UpgradeSim.level_of(simulation, &"stake"), STAKES.size())


func pressure_full(simulation: Simulation) -> int:
	return PRESSURE_FULL - PRESSURE_STEP * UpgradeSim.level_of(simulation, &"pressure")


## Befehl "spin" mit {"stake": einer der offenen STAKES}. Während einer Freifahrt
## kostet er nichts und spielt mit dem Einsatz, der sie gewonnen hat. Wer zu wenig
## Knöpfe hat, dreht gratis um den kleinsten Einsatz und sitzt nie fest.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	if action != &"spin" or simulation.now_usec < ready_usec:
		return false
	var free := free_left > 0
	var stake: int = free_stake
	var paid := 0
	if not free:
		var wanted: Variant = args.get("stake")
		var index := STAKES.find(wanted) if wanted is int else -1
		if index < 0 or index >= open_stakes(simulation):
			return false
		stake = wanted
		if stake <= simulation.buttons:
			paid = stake
		elif index > 0:
			return false
	_play(simulation, stake, paid, free)
	return true


func _play(simulation: Simulation, stake: int, paid: int, free: bool) -> void:
	var game: SlotGame = simulation.games[&"slot"]
	last_glow = glow.duplicate() if free else PackedInt32Array()
	last_grid = game.draw_grid(rng, is_lucky(), last_glow)
	last_hits = SlotGame.hits(last_grid)
	last_fills = SlotGame.fills(last_grid, last_glow)
	last_stake = stake
	last_free = free
	var tenths := 0
	for win in last_hits + last_fills:
		tenths += win[1]
	last_payout = tenths * stake / 10
	if free:
		free_left -= 1
		free_total += last_payout
	elif last_payout == 0:
		pressure += 1
	_award(simulation, game, stake, free)

	hoard = clampi(hoard + paid - last_payout, 0, HOARD)
	simulation.buttons += last_payout - paid
	_set_times(simulation, stake, free)


## Neue Freispiele samt Glutzeichen, durch Fahrscheine oder den vollen Kessel.
func _award(simulation: Simulation, game: SlotGame, stake: int, free: bool) -> void:
	last_award = 0
	last_drawn = -1
	var tickets := last_grid.count(SlotGame.TICKET)
	if tickets >= SlotGame.TICKETS_NEEDED:
		last_award = MORE_FREE_SPINS if free else FREE_SPINS[tickets - SlotGame.TICKETS_NEEDED]
	elif not free and pressure >= pressure_full(simulation):
		last_award = FREE_SPINS[0]
	if last_award > 0:
		if not free:
			last_award += EXTRA_FREE_SPINS * UpgradeSim.level_of(simulation, &"tickets")
			free_stake = stake
			free_total = 0
			glow.clear()
			pressure = 0
		free_left += last_award
		if glow.size() < MAX_GLOW:
			last_drawn = game.draw_glow(rng, glow)
			glow.append(last_drawn)
	elif free_left == 0:
		glow.clear()


func _set_times(simulation: Simulation, stake: int, free: bool) -> void:
	spin_usec = simulation.now_usec
	reels_usec = spin_usec + SPIN_USEC - FASTER_USEC * UpgradeSim.level_of(simulation, &"speed")
	if suspense_from(last_grid, last_glow) < SlotGame.REELS:
		reels_usec += SUSPENSE_USEC
	filled_usec = reels_usec
	if not last_fills.is_empty():
		filled_usec += HITS_USEC if not last_hits.is_empty() else 0
		for fill in last_fills:
			filled_usec += fill_usec(fill)
	ready_usec = filled_usec
	if last_award > 0:
		ready_usec += AWARD_USEC if last_drawn >= 0 else SHOW_USEC
	elif last_payout >= BIG_WIN * stake or (free and free_left == 0):
		ready_usec += SHOW_USEC
	elif last_payout > 0:
		ready_usec += HITS_USEC


static func fill_usec(fill: PackedInt32Array) -> int:
	return FILL_REEL_USEC * (fill.size() - 2) + FILL_SHOW_USEC


## Erste Walze, die noch läuft, wenn schon zwei Fahrscheine oder zwei gleiche
## Glutzeichen liegen. REELS = keine.
static func suspense_from(grid: PackedInt32Array, glowing: PackedInt32Array) -> int:
	var first := SlotGame.REELS
	for symbol: int in [SlotGame.TICKET] + Array(glowing):
		var needed := SlotGame.TICKETS_NEEDED if symbol == SlotGame.TICKET else SlotGame.FILLS_NEEDED
		var seen := 0
		for reel in SlotGame.REELS - 1:
			if SlotGame.on_reel(grid, reel, symbol):
				seen += 1
				if seen == needed - 1:
					first = mini(first, reel + 1)
	return first


func save_state() -> Dictionary:
	return {
		"hoard": hoard, "ready_usec": ready_usec, "pressure": pressure, "free_left": free_left,
		"free_stake": free_stake, "free_total": free_total, "glow": Array(glow),
	}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	hoard = int(data["hoard"])
	ready_usec = int(data["ready_usec"])
	pressure = int(data["pressure"])
	free_left = int(data["free_left"])
	free_stake = int(data["free_stake"])
	free_total = int(data["free_total"])
	glow.clear()
	for symbol: float in data["glow"]:
		glow.append(int(symbol))
