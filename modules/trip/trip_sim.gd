class_name TripSim
extends SimModule
## Eine Fahrt: abfahren, an Halten Gäste tauschen, am Ende abrechnen. Danach
## wartet der Zug, bis ihn wieder jemand aufzieht. Gerechnet wird nur bei Ankunft
## und Abfahrt.
##
## Der Platz ist knapp: Jeder Stellplatz trägt ein Spiel und SEATS Plätze. Wer dort sein
## Lieblingsspiel findet, bleibt und spielt. Wer es nicht findet, spielt lustlos, steigt
## bald aus und verdirbt den anderen die Laune.

enum Phase { WAITING, DRIVING, AT_STOP }

const FIRST_DEPARTURE_PRICE := 1000  ## einmalig, spätere Abfahrten kosten nichts
const SEAT_BONUS := 0.5  ## mehr Einnahmen je Stufe Samtsessel
const REGION := &"attic"

const SEATS := 3  ## je Stellplatz
const FRONT_SPOTS := 2  ## im ersten Waggon, der zweite bringt einen mit, dazu die gekauften
const MAX_SPOTS := 5
const GRUMBLE := 0.08  ## so viel langsamer spielen alle je gelangweiltem Gast
const WORST_MOOD := 0.5
const RUSH := 1.5  ## mehr Wartende auf der Strecke mit Andrang

## Spiel je Stellplatz, auch für die, die noch fehlen.
var tables: Array[StringName] = [&"slot", &"slot", &"curve_roulette", &"slot", &"slot"]
var route := &"grand"
var only_fitting := false  ## Einstiegsregel: nur wer einen Platz an seinem Spiel findet
var rush := &""  ## Strecke, auf der bei der nächsten Fahrt mehr los ist

var phase := Phase.WAITING
var stop_index := 0  ## letzter erreichter Halt
var phase_start_usec := 0  ## mit next_event_usec ergibt sich der Fortschritt
var guests: Array[Guest] = []
var till := 0  ## Fahrtkasse, kann unterwegs im Minus sein
var guests_carried := 0  ## Gäste auf dieser oder der letzten Fahrt
var trips_done := 0
var last_income := 0
var records: Dictionary[StringName, int] = {}  ## Ertrag der letzten Fahrt je Strecke
var missed: Dictionary[StringName, int] = {}  ## Spiel -> Gäste, die dort keinen Platz fanden
var unlocked := false  ## erste Abfahrt bezahlt

var _stops: Array[Region.Stop] = []
var _stops_of := &""  ## Strecke, zu der _stops gehört


func can_depart(simulation: Simulation) -> bool:
	return phase == Phase.WAITING and (unlocked or simulation.buttons >= FIRST_DEPARTURE_PRICE)


func spots(simulation: Simulation) -> int:
	if UpgradeSim.level_of(simulation, &"wagon") == 0:
		return FRONT_SPOTS
	return FRONT_SPOTS + 1 + UpgradeSim.level_of(simulation, &"spots")


func seats(simulation: Simulation) -> int:
	return spots(simulation) * SEATS


## Spiele, die auf einen Stellplatz dürfen. Roulette kommt mit dem zweiten Waggon.
func games(simulation: Simulation) -> Array[StringName]:
	if UpgradeSim.level_of(simulation, &"wagon") == 0:
		return [&"slot"]
	return simulation.games.keys()


## "depart": Zug aufziehen und losfahren. "route" mit {"id"} und "place" mit {"spot", "game"}
## gehen nur, solange er steht. "rule" mit {"only_fitting"} geht immer.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	match action:
		&"depart":
			return _depart(simulation)
		&"route":
			var id := StringName(str(args.get("id")))
			if phase != Phase.WAITING or not unlocked or _region(simulation).route(id) == null:
				return false
			route = id
			return true
		&"place":
			var spot: Variant = args.get("spot")
			var game := StringName(str(args.get("game")))
			if phase != Phase.WAITING or not spot is int or spot < 0 or spot >= spots(simulation) or not games(simulation).has(game):
				return false
			tables[spot] = game
			return true
		&"rule":
			if not args.get("only_fitting") is bool:
				return false
			only_fitting = args["only_fitting"]
			return true
	return false


func _depart(simulation: Simulation) -> bool:
	if not can_depart(simulation):
		return false
	if not unlocked:
		simulation.buttons -= FIRST_DEPARTURE_PRICE
		unlocked = true
	stop_index = 0
	till = 0
	guests_carried = 0
	missed.clear()
	_board(simulation)
	_leave_stop(simulation)
	return true


func on_event(simulation: Simulation) -> void:
	if phase == Phase.AT_STOP:
		_leave_stop(simulation)
	else:
		_arrive(simulation)


func _leave_stop(simulation: Simulation) -> void:
	_enter(Phase.DRIVING, simulation.now_usec, stops(simulation)[stop_index].leg_seconds)


func _arrive(simulation: Simulation) -> void:
	var here := stops(simulation)
	_settle_leg(simulation, here[stop_index].leg_seconds)
	stop_index = (stop_index + 1) % here.size()
	if stop_index == 0:
		_finish(simulation)
		return
	_board(simulation)
	_enter(Phase.AT_STOP, simulation.now_usec, here[stop_index].dwell_seconds)


## Eine Fahrt kostet nie Knöpfe, auch wenn die Gäste Glück hatten.
func _finish(simulation: Simulation) -> void:
	last_income = roundi(maxi(till, 0) * (1.0 + SEAT_BONUS * UpgradeSim.level_of(simulation, &"seats")))
	simulation.buttons += last_income
	records[route] = last_income
	_move_rush(simulation)
	trips_done += 1
	guests.clear()
	till = 0
	phase = Phase.WAITING
	phase_start_usec = simulation.now_usec
	next_event_usec = NEVER


## Der Andrang zieht nach jeder Fahrt auf eine andere Strecke.
func _move_rush(simulation: Simulation) -> void:
	var others: Array[StringName] = []
	for candidate in _region(simulation).routes:
		if candidate.id != rush:
			others.append(candidate.id)
	rush = others[rng.randi_range(0, others.size() - 1)]


func _enter(new_phase: Phase, now_usec: int, seconds: int) -> void:
	phase = new_phase
	phase_start_usec = now_usec
	next_event_usec = now_usec + seconds * 1_000_000


## Der Zug lädt nach der Einstiegsregel ein, solange Plätze frei sind.
func _board(simulation: Simulation) -> void:
	var types := _region(simulation).guest_types
	var stop := stops(simulation)[stop_index]
	var crowd := waiting_factor(simulation, route)
	var waiting := rng.randi_range(roundi(stop.guests_min * crowd), roundi(stop.guests_max * crowd))
	var taken := 0  # ein Bit je Platz
	for guest in guests:
		taken |= 1 << guest.seat
	var open := spots(simulation)
	var full := (1 << open * SEATS) - 1
	var last := stop.pool.size() - 1
	for i in waiting:
		var id := stop.pool[rng.randi_range(0, last)]
		var type := types[id]
		if taken == full:
			missed[type.favorite] = missed.get(type.favorite, 0) + 1
			continue
		var seat := _free_seat(taken, open, type.favorite)
		var happy := seat >= 0
		if not happy:
			missed[type.favorite] = missed.get(type.favorite, 0) + 1
			if not only_fitting:
				seat = _free_seat(taken, open, &"")
			if seat < 0:
				continue
		taken |= 1 << seat
		guests.append(Guest.new(id, type, type.purse, type.legs_happy if happy else type.legs_bored, seat, happy))
		guests_carried += 1


## Erster freier Platz an diesem Spiel, bei &"" an irgendeinem. -1 = keiner.
func _free_seat(taken: int, open: int, game: StringName) -> int:
	for spot in open:
		var here := (taken >> (spot * SEATS)) & 7
		if here != 7 and (game == &"" or tables[spot] == game):
			return spot * SEATS + (0 if not here & 1 else 1 if not here & 2 else 2)
	return -1


## Ein längerer Zug spricht sich herum.
func waiting_factor(simulation: Simulation, on_route: StringName) -> float:
	return float(spots(simulation)) / FRONT_SPOTS * (RUSH if on_route == rush else 1.0)


## Alle Runden eines Abschnitts in einem Rutsch, je Gast ein Zufallswert. Wer genug hat
## oder blank ist, steigt aus.
func _settle_leg(simulation: Simulation, seconds: int) -> void:
	var bored := 0
	for guest in guests:
		if not guest.happy:
			bored += 1
	var mood := maxf(1.0 - GRUMBLE * bored, WORST_MOOD)
	var odds: Array[PayTable] = []
	for spot in spots(simulation):
		odds.append(simulation.games[tables[spot]].guest_table)
	var lost := 0
	var staying := 0  # wer bleibt, rückt nach vorn auf
	for guest in guests:
		var type := guest.kind
		var rounds := int(seconds / type.round_seconds * (mood if guest.happy else type.bored_pace))
		var purse := guest.purse
		var left := maxi(purse + odds[guest.seat / SEATS].net_of_rounds(rounds, type.stake, rng), 0)
		var legs := guest.legs_left - 1
		guest.purse = left
		guest.legs_left = legs
		lost += purse - left
		if legs > 0 and left > 0:
			guests[staying] = guest
			staying += 1
	guests.resize(staying)
	till += lost


## Halte der gewählten Strecke.
func stops(simulation: Simulation) -> Array[Region.Stop]:
	if _stops_of != route:
		_stops_of = route
		_stops = _region(simulation).route(route).stops
	return _stops


func _region(simulation: Simulation) -> Region:
	return simulation.regions[REGION]


func save_state() -> Dictionary:
	var saved_guests := []
	for guest in guests:
		saved_guests.append([String(guest.type), guest.purse, guest.legs_left, guest.seat])
	var state := setup_state()
	state.merge({
		"phase": phase,
		"stop_index": stop_index,
		"phase_start_usec": phase_start_usec,
		"phase_end_usec": -1 if next_event_usec == NEVER else next_event_usec,
		"guests": saved_guests,
		"till": till,
		"guests_carried": guests_carried,
		"trips_done": trips_done,
		"last_income": last_income,
		"unlocked": unlocked,
	})
	return state


## Der Teil des Standes, der mit Strecken und Stellplätzen dazukam.
func setup_state() -> Dictionary:
	return {
		"tables": tables.map(func(game: StringName) -> String: return String(game)),
		"route": String(route),
		"only_fitting": only_fitting,
		"rush": String(rush),
		"records": _as_text(records),
		"missed": _as_text(missed),
	}


static func _as_text(counts: Dictionary[StringName, int]) -> Dictionary:
	var result := {}
	for id in counts:
		result[String(id)] = counts[id]
	return result


func load_state(data: Dictionary, simulation: Simulation) -> void:
	phase = int(data["phase"]) as Phase
	stop_index = int(data["stop_index"])
	phase_start_usec = int(data["phase_start_usec"])
	next_event_usec = NEVER if phase == Phase.WAITING else int(data["phase_end_usec"])
	till = int(data["till"])
	guests_carried = int(data["guests_carried"])
	trips_done = int(data["trips_done"])
	last_income = int(data["last_income"])
	unlocked = data["unlocked"]
	for i in tables.size():
		if simulation.games.has(StringName(data["tables"][i])):
			tables[i] = StringName(data["tables"][i])
	if _region(simulation).route(StringName(data["route"])) != null:
		route = StringName(data["route"])
	only_fitting = data["only_fitting"]
	rush = StringName(data["rush"])
	records.clear()
	for id: String in data["records"]:
		records[StringName(id)] = int(data["records"][id])
	missed.clear()
	for id: String in data["missed"]:
		missed[StringName(id)] = int(data["missed"][id])
	guests.clear()
	for entry: Array in data["guests"]:
		var type := StringName(entry[0])
		var seat := int(entry[3])
		var kind := _region(simulation).guest_types[type]
		var fits := tables[seat / SEATS] == kind.favorite
		guests.append(Guest.new(type, kind, int(entry[1]), int(entry[2]), seat, fits))


class Guest:
	extends RefCounted
	var type: StringName
	var kind: Region.GuestType
	var purse: int
	var legs_left: int  ## so viele Abschnitte bleibt der Gast noch
	var seat: int  ## Platz im Zug, seat / SEATS ist der Stellplatz
	var happy: bool  ## sitzt am Lieblingsspiel; während der Fahrt wird nicht umgebaut

	func _init(guest_type: StringName, new_kind: Region.GuestType, start_purse: int, legs: int, new_seat: int, fits: bool) -> void:
		type = guest_type
		kind = new_kind
		purse = start_purse
		legs_left = legs
		seat = new_seat
		happy = fits
