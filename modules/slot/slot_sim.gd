class_name SlotSim
extends SimModule
## Der alte Automat, an dem du selbst spielst. Drei Fahrscheine bringen
## Freifahrten; dort erhöht jeder Schlüssel den Faktor für den Rest der Freifahrt.
## Jede Niete heizt den Kessel. Ist er voll, gibt es die Freifahrt garantiert.

const HOARD := 20_000  ## vergessene Knöpfe; so lange zahlt er zu viel
const STAKES: Array[int] = [10, 20, 30, 50, 80, 120, 200]
const START_STAKES := 3  ## so viele Einsätze sind von Anfang an offen

const SPIN_USEC := 2_800_000  ## Walzen laufen, deckelt das Selbstspielen
const FASTER_USEC := 300_000  ## je Stufe
const SUSPENSE_USEC := 1_300_000  ## zwei Fahrscheine liegen, die letzten Walzen laufen länger
const SHOW_USEC := 1_400_000  ## Zeit, einen großen Gewinn auszukosten
const AWARD_USEC := 3_500_000  ## Zeit für die Meldung zu Freispielen
const BIG_WIN := 5  ## ab diesem Vielfachen des Einsatzes

const FREE_SPINS: Array[int] = [8, 12, 20]  ## für 3, 4, 5 Fahrscheine
const EXTRA_FREE_SPINS := 1  ## je Stufe
const MORE_FREE_SPINS := 4  ## drei Fahrscheine mitten in der Freifahrt
const MAX_FACTOR := 5
const PRESSURE_FULL := 45  ## Nieten bis zur garantierten Freifahrt
const PRESSURE_STEP := 2  ## weniger je Stufe

var hoard := HOARD
var ready_usec := 0  ## ab dann ist der nächste Dreh möglich
var pressure := 30  ## der erste Kessel ist schon heiß
var free_left := 0
var free_stake := 0
var free_factor := 1
var free_total := 0  ## Gewinn der laufenden oder letzten Freifahrt

## Letzter Dreh, nur zum Anzeigen, steht nicht im Spielstand.
var spin_usec := 0
var reels_usec := 0  ## dann stehen alle Walzen
var last_grid := PackedInt32Array()
var last_hits: Array[PackedInt32Array] = []
var last_stake := 0
var last_payout := 0
var last_factor := 1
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
	last_grid = game.draw_grid(rng, is_lucky())
	last_hits = SlotGame.hits(last_grid)
	last_stake = stake
	last_free = free
	if free:
		free_left -= 1
		free_factor = mini(free_factor + SlotGame.count(last_grid, SlotGame.WILD), MAX_FACTOR)
	last_factor = free_factor if free else 1
	var tenths := 0
	for hit in last_hits:
		tenths += hit[3]
	last_payout = tenths * stake / 10 * last_factor

	if not free:
		pressure = pressure + 1 if last_payout == 0 else pressure
	var tickets := SlotGame.count(last_grid, SlotGame.TICKET)
	last_award = 0
	if tickets >= SlotGame.TICKETS_NEEDED:
		last_award = MORE_FREE_SPINS if free else FREE_SPINS[tickets - SlotGame.TICKETS_NEEDED]
	elif not free and pressure >= pressure_full(simulation):
		last_award = FREE_SPINS[0]
	if last_award > 0:
		if not free:
			last_award += EXTRA_FREE_SPINS * UpgradeSim.level_of(simulation, &"tickets")
			free_stake = stake
			free_factor = 1
			free_total = 0
			pressure = 0
		free_left += last_award
	if free:
		free_total += last_payout

	hoard = clampi(hoard + paid - last_payout, 0, HOARD)
	simulation.buttons += last_payout - paid
	spin_usec = simulation.now_usec
	reels_usec = spin_usec + SPIN_USEC - FASTER_USEC * UpgradeSim.level_of(simulation, &"speed")
	if suspense_from(last_grid) < SlotGame.REELS:
		reels_usec += SUSPENSE_USEC
	ready_usec = reels_usec
	if last_award > 0:
		ready_usec += AWARD_USEC
	elif last_payout >= BIG_WIN * stake or (free and free_left == 0):
		ready_usec += SHOW_USEC


## Erste Walze, die nach zwei liegenden Fahrscheinen noch läuft. REELS = keine.
static func suspense_from(grid: PackedInt32Array) -> int:
	var tickets := 0
	for reel in SlotGame.REELS - 1:
		if grid.slice(reel * SlotGame.ROWS, (reel + 1) * SlotGame.ROWS).has(SlotGame.TICKET):
			tickets += 1
			if tickets == SlotGame.TICKETS_NEEDED - 1:
				return reel + 1
	return SlotGame.REELS


func save_state() -> Dictionary:
	return {
		"hoard": hoard, "ready_usec": ready_usec, "pressure": pressure, "free_left": free_left,
		"free_stake": free_stake, "free_factor": free_factor, "free_total": free_total,
	}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	hoard = int(data["hoard"])
	ready_usec = int(data["ready_usec"])
	pressure = int(data["pressure"])
	free_left = int(data["free_left"])
	free_stake = int(data["free_stake"])
	free_factor = int(data["free_factor"])
	free_total = int(data["free_total"])
