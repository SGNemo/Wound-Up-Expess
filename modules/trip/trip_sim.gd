class_name TripSim
extends SimModule
## Eine Fahrt: abfahren, an Halten Gäste tauschen, am Ende abrechnen. Danach
## wartet der Zug, bis ihn wieder jemand aufzieht. Ereignis ist nur das Ende der Fahrt. Die Halte
## dazwischen berühren sonst niemanden und werden nachgeholt, sobald jemand hinsieht.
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
var phase_start_usec := 0
var phase_end_usec := NEVER  ## Ankunft oder Weiterfahrt
var guests: Array[Guest] = []
var waiting: Array[StringName] = []  ## stehen schon am nächsten Halt, bevor der Zug kommt
var ridden := 0.0  ## Fahrsekunden seit der Abfahrt
var played := 0.0  ## dieselben, aber mit der Laune an Bord gewichtet
var till := 0  ## Fahrtkasse, kann unterwegs im Minus sein. Jeder Gast zahlt beim Aussteigen.
var guests_carried := 0  ## Gäste auf dieser oder der letzten Fahrt
var trips_done := 0
var last_income := 0
var records: Dictionary[StringName, int] = {}  ## Ertrag der letzten Fahrt je Strecke
var missed: Dictionary[StringName, int] = {}  ## Spiel -> Gäste, die dort keinen Platz fanden
var unlocked := false  ## erste Abfahrt bezahlt

var _taken := 0  ## ein Bit je besetztem Platz
var _bored := 0  ## so viele Gelangweilte sitzen im Zug
var _types: Dictionary[StringName, Region.GuestType] = {}
var _open := FRONT_SPOTS
var _crowd := 1.0
var _next_exit := 0  ## Halt, an dem frühestens jemand aussteigt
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
	ridden = 0.0
	played = 0.0
	guests_carried = 0
	missed.clear()
	_look_up(simulation)
	_gather(0)
	_board()
	phase_end_usec = simulation.now_usec
	_leave_stop()
	next_event_usec = _trip_end(simulation)
	return true


func on_event(simulation: Simulation) -> void:
	catch_up(simulation)


func advance_to(simulation: Simulation) -> void:
	catch_up(simulation)


## Holt alle Halte bis jetzt nach.
func catch_up(simulation: Simulation) -> void:
	if phase_end_usec > simulation.now_usec:
		return
	_look_up(simulation)
	var now := simulation.now_usec
	while phase_end_usec <= now:
		if phase == Phase.AT_STOP:
			_leave_stop()
		else:
			_arrive(simulation)
	simulation.revision += 1


## Was sich beim Nachholen nicht ändert, einmal nachschlagen: Umbauten sind Befehle, und die
## kommen erst, wenn alles nachgeholt ist.
func _look_up(simulation: Simulation) -> void:
	_types = _region(simulation).guest_types
	_open = spots(simulation)
	_crowd = waiting_factor(simulation, route)
	stops(simulation)


## Wann die laufende Fahrt endet.
func _trip_end(simulation: Simulation) -> int:
	var here := stops(simulation)
	var seconds := here[stop_index].leg_seconds if phase == Phase.AT_STOP else 0
	for i in range(stop_index + 1, here.size()):
		seconds += here[i].dwell_seconds + here[i].leg_seconds
	return phase_end_usec + seconds * 1_000_000


func _leave_stop() -> void:
	if stop_index + 1 < _stops.size():
		_gather(stop_index + 1)
	_enter(Phase.DRIVING, _stops[stop_index].leg_seconds)


func _arrive(simulation: Simulation) -> void:
	_ride(_stops[stop_index].leg_seconds)
	stop_index += 1
	if stop_index == _stops.size():
		stop_index = 0
		_let_out(simulation, true)
		_finish(simulation)
		return
	if _next_exit <= stop_index:
		_let_out(simulation, false)
	_board()
	_enter(Phase.AT_STOP, _stops[stop_index].dwell_seconds)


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
	phase_start_usec = phase_end_usec
	phase_end_usec = NEVER
	next_event_usec = NEVER


## Der Andrang zieht nach jeder Fahrt auf eine andere Strecke.
func _move_rush(simulation: Simulation) -> void:
	var others: Array[StringName] = []
	for candidate in _region(simulation).routes:
		if candidate.id != rush:
			others.append(candidate.id)
	rush = others[rng.randi_range(0, others.size() - 1)]


func _enter(new_phase: Phase, seconds: int) -> void:
	phase = new_phase
	phase_start_usec = phase_end_usec
	phase_end_usec += seconds * 1_000_000


## Wer am Halt wartet, steht fest, sobald der Zug am Halt davor abfährt.
func _gather(index: int) -> void:
	var stop := _stops[index]
	var crowd := rng.randi_range(int(stop.guests_min * _crowd + 0.5), int(stop.guests_max * _crowd + 0.5))
	if crowd == 0:
		return
	var pool := stop.pool
	var last := pool.size() - 1
	for i in crowd:
		waiting.append(pool[rng.randi_range(0, last)])


## Der Zug lädt nach der Einstiegsregel ein, solange Plätze frei sind.
func _board() -> void:
	if waiting.is_empty():
		return
	var full := (1 << _open * SEATS) - 1
	for id in waiting:
		var type := _types[id]
		if _taken == full:
			missed[type.favorite] = missed.get(type.favorite, 0) + 1
			continue
		var seat := _free_seat(type.favorite)
		var happy := seat >= 0
		if not happy:
			missed[type.favorite] = missed.get(type.favorite, 0) + 1
			if not only_fitting:
				seat = _free_seat(&"")
			if seat < 0:
				continue
		_taken |= 1 << seat
		var guest := Guest.new(id, type, type.purse, stop_index + (type.legs_happy if happy else type.legs_bored), seat, happy)
		guest.since = played if happy else ridden
		_bored += int(not happy)
		_next_exit = mini(_next_exit, guest.leaves_at) if not guests.is_empty() else guest.leaves_at
		guests.append(guest)
		guests_carried += 1
	waiting.clear()


## Erster freier Platz an diesem Spiel, bei &"" an irgendeinem. -1 = keiner.
func _free_seat(game: StringName) -> int:
	for spot in _open:
		var here := (_taken >> (spot * SEATS)) & 7
		if here != 7 and (game == &"" or tables[spot] == game):
			return spot * SEATS + (0 if not here & 1 else 1 if not here & 2 else 2)
	return -1


## Ein längerer Zug spricht sich herum.
func waiting_factor(simulation: Simulation, on_route: StringName) -> float:
	return float(spots(simulation)) / FRONT_SPOTS * (RUSH if on_route == rush else 1.0)


func _ride(seconds: int) -> void:
	ridden += seconds
	played += seconds * maxf(1.0 - GRUMBLE * _bored, WORST_MOOD)


## Wer lange genug mitgefahren ist, rechnet ab und steigt aus: alle Runden seit dem Einsteigen in
## einem Rutsch, je Gast ein Zufallswert. Mehr als den Geldbeutel verliert niemand.
func _let_out(simulation: Simulation, everyone: bool) -> void:
	var staying: Array[Guest] = []
	_next_exit = NEVER
	_bored = 0
	for guest in guests:
		if not everyone and guest.leaves_at > stop_index:
			staying.append(guest)
			_bored += int(not guest.happy)
			_next_exit = mini(_next_exit, guest.leaves_at)
			continue
		_taken &= ~(1 << guest.seat)
		var type := guest.kind
		var seconds := played - guest.since if guest.happy else (ridden - guest.since) * type.bored_pace
		var odds: PayTable = simulation.games[tables[guest.seat / SEATS]].guest_table
		till -= maxi(odds.net_of_rounds(int(seconds / type.round_seconds), type.stake, rng), -guest.purse)
	guests = staying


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
		saved_guests.append([String(guest.type), guest.purse, guest.leaves_at, guest.seat, guest.since])
	var state := setup_state()
	state.merge({
		"phase": phase,
		"stop_index": stop_index,
		"phase_start_usec": phase_start_usec,
		"phase_end_usec": -1 if phase_end_usec == NEVER else phase_end_usec,
		"guests": saved_guests,
		"waiting": waiting.map(func(id: StringName) -> String: return String(id)),
		"ridden": ridden,
		"played": played,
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
	phase_end_usec = NEVER if phase == Phase.WAITING else int(data["phase_end_usec"])
	ridden = data["ridden"]
	played = data["played"]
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
	_bored = 0
	_taken = 0
	waiting.clear()
	for id: String in data["waiting"]:
		waiting.append(StringName(id))
	guests.clear()
	for entry: Array in data["guests"]:
		var type := StringName(entry[0])
		var seat := int(entry[3])
		var kind := _region(simulation).guest_types[type]
		var fits := tables[seat / SEATS] == kind.favorite
		var guest := Guest.new(type, kind, int(entry[1]), int(entry[2]), seat, fits)
		guest.since = entry[4]
		_bored += int(not fits)
		_taken |= 1 << seat
		guests.append(guest)
	_next_exit = 0
	next_event_usec = NEVER if phase == Phase.WAITING else _trip_end(simulation)


class Guest:
	extends RefCounted
	var type: StringName
	var kind: Region.GuestType
	var purse: int
	var leaves_at: int  ## an diesem Halt der Fahrt steigt der Gast aus
	var since := 0.0  ## Stand von played oder ridden beim Einsteigen
	var seat: int  ## Platz im Zug, seat / SEATS ist der Stellplatz
	var happy: bool  ## sitzt am Lieblingsspiel; während der Fahrt wird nicht umgebaut

	func _init(guest_type: StringName, new_kind: Region.GuestType, start_purse: int, exit_stop: int, new_seat: int, fits: bool) -> void:
		type = guest_type
		kind = new_kind
		purse = start_purse
		leaves_at = exit_stop
		seat = new_seat
		happy = fits
