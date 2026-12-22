class_name TripSim
extends SimModule
## Eine Fahrt: abfahren, an Halten Gäste tauschen, am Ende abrechnen. Danach
## wartet der Zug, bis ihn wieder jemand aufzieht: der Spieler, oder nach WIND_SECONDS der Aufzieher,
## wenn er eingestellt ist. Ereignis ist nur das Ende der Fahrt. Die Halte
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
const WIND_SECONDS := 30  ## so lange braucht der Aufzieher am Schlüssel

## Hausvorteil je Stellplatz: Name, Faktor auf den üblichen Vorteil des Spiels und wie viele Halte
## ein Gast an seinem Lieblingsspiel bleibt, gemessen am Üblichen. Bei Andrang rücken Neue nach,
## dann lohnt sich Gier. Bleiben Plätze leer, hält Großzügigkeit die Gäste am Tisch.
const EDGES: Array[Dictionary] = [
	{"name": "Großzügig", "factor": 0.9, "stay": 1.5},
	{"name": "Üblich", "factor": 1.0, "stay": 1.0},
	{"name": "Gesalzen", "factor": 1.2, "stay": 0.6},
	{"name": "Unverschämt", "factor": 1.5, "stay": 0.25},
]
const USUAL := 1

## Spiel je Stellplatz, auch für die, die noch fehlen.
var tables: Array[StringName] = [&"slot", &"slot", &"curve_roulette", &"slot", &"slot"]
var edges: Array[int] = [USUAL, USUAL, USUAL, USUAL, USUAL]  ## je Stellplatz, Platz in EDGES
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
var last_sales := 0  ## der Teil davon, den die Vorräte gebracht haben
var records: Dictionary[StringName, int] = {}  ## Ertrag der letzten Fahrt je Strecke
var missed: Dictionary[StringName, int] = {}  ## Spiel -> Gäste, die dort keinen Platz fanden
var unlocked := false  ## erste Abfahrt bezahlt

var auto := true  ## der Aufzieher zieht nach jeder Fahrt wieder auf; ohne ihn ohne Wirkung
## Was der Aufzieher am Ziel umstellt, leer = alles bleibt.
var planned_route := &""
var planned_tables: Array[StringName] = []
var planned_edges: Array[int] = []

var boni: Array[StringName] = []  ## fahren bis zum Ziel mit
var offer: Array[StringName] = []  ## stehen gerade zur Wahl, bis zum nächsten Halt
## Vorgabe: Sagt niemand etwas, kommt das Angebot mit, das hier am weitesten vorn steht.
var wishes: Array[StringName] = Boni.ALL.keys()
var carried: Dictionary[StringName, int] = {}  ## Gäste dieser Fahrt je Sorte
var departed_usec := 0
var report := TripReport.new()

var _taken := 0  ## ein Bit je besetztem Platz
var _bored := 0  ## so viele Gelangweilte sitzen im Zug
var _types: Dictionary[StringName, Region.GuestType] = {}
var _open := FRONT_SPOTS
var _crowd := 1.0
var _wants: Array = []  ## je Halt die Gäste, die beim Losfahren etwas kaufen wollen, nach Platz sortiert
var _pantry: PantrySim
var _next_exit := 0  ## Halt, an dem frühestens jemand aussteigt
var _stops: Array[Region.Stop] = []
var _stops_of := &""  ## Strecke, zu der _stops gehört

# Was die Boni gerade ausmachen.
var _pace := 1.0
var _grumble := GRUMBLE
var _awake := 1.0
var _tip := 0
var _bolder: Dictionary[StringName, float] = {}  ## je Spiel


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


func has_winder(simulation: Simulation) -> bool:
	return UpgradeSim.level_of(simulation, &"winder") > 0


## Umbauen geht nur im Stand. Der Aufzieher merkt sich Wünsche und erledigt sie am Ziel.
func can_plan(simulation: Simulation) -> bool:
	return phase == Phase.WAITING or has_winder(simulation)


## Strecke und Tische, mit denen die nächste Fahrt beginnt.
func next_route() -> StringName:
	return route if planned_route == &"" else planned_route


func next_tables() -> Array[StringName]:
	return tables if planned_tables.is_empty() else planned_tables


func next_edges() -> Array[int]:
	return edges if planned_edges.is_empty() else planned_edges


## Die Stellschrauben gibt das Sparschwein für die erste Rate heraus.
static func has_edges(simulation: Simulation) -> bool:
	return DebtSim.paid_of(simulation) >= DebtSim.EDGES


## So viele Halte bleibt ein Gast, der sein Spiel an einem Tisch mit diesem Hausvorteil findet.
static func stay(type: Region.GuestType, edge: int) -> int:
	return maxi(1, roundi(type.legs_happy * EDGES[edge]["stay"]))


## "depart": Zug aufziehen und losfahren. "route" mit {"id"} "place" mit {"spot", "game"}
## und "edge" mit {"spot", "level"} (Platz in EDGES) gelten sofort, wenn er steht, sonst ab der nächsten Fahrt (siehe can_plan).
## "rule" mit {"only_fitting"}, "auto" mit {"on"}: ob der Aufzieher weitermacht, "bonus" mit {"id"}:
## eins aus offer, "wish" mit {"id"}: setzt einen Bonus an die Spitze der Vorgabe,
## "report_read": Bericht gelesen.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	match action:
		&"depart":
			return _depart(simulation)
		&"route":
			var id := StringName(str(args.get("id")))
			if not can_plan(simulation) or not unlocked or _region(simulation).route(id) == null:
				return false
			if phase == Phase.WAITING:
				route = id
			else:
				planned_route = id if id != route else &""
			return true
		&"place":
			var spot: Variant = args.get("spot")
			var game := StringName(str(args.get("game")))
			if not can_plan(simulation) or not spot is int or spot < 0 or spot >= spots(simulation) or not games(simulation).has(game):
				return false
			if phase == Phase.WAITING:
				tables[spot] = game
				return true
			var wanted := next_tables().duplicate()
			wanted[spot] = game
			planned_tables = wanted if wanted != tables else ([] as Array[StringName])
			return true
		&"edge":
			var spot: Variant = args.get("spot")
			var level: Variant = args.get("level")
			if not has_edges(simulation) or not can_plan(simulation) or not spot is int or spot < 0 or spot >= spots(simulation) \
					or not level is int or level < 0 or level >= EDGES.size():
				return false
			if phase == Phase.WAITING:
				edges[spot] = level
				return true
			var wanted := next_edges().duplicate()
			wanted[spot] = level
			planned_edges = wanted if wanted != edges else ([] as Array[int])
			return true
		&"rule":
			if not args.get("only_fitting") is bool:
				return false
			only_fitting = args["only_fitting"]
			return true
		&"auto":
			if not args.get("on") is bool or not has_winder(simulation):
				return false
			auto = args["on"]
			start_winding(simulation)
			return true
		&"bonus":
			var id := StringName(str(args.get("id")))
			if not offer.has(id):
				return false
			_take(id)
			return true
		&"wish":
			var id := StringName(str(args.get("id")))
			if not wishes.has(id):
				return false
			wishes.erase(id)
			wishes.push_front(id)
			return true
		&"report_read":
			if report.seen:
				return false
			report.seen = true
			return true
	return false


## Nach dem Einstellen und nach jedem "auto": Steht der Zug, fängt der Aufzieher jetzt an oder hört auf.
func start_winding(simulation: Simulation) -> void:
	if phase != Phase.WAITING:
		return
	phase_end_usec = NEVER
	if auto and unlocked and has_winder(simulation):
		phase_end_usec = simulation.now_usec + WIND_SECONDS * 1_000_000
	_set_next_event(simulation)


func _depart(simulation: Simulation) -> bool:
	if not can_depart(simulation):
		return false
	if not unlocked:
		simulation.buttons -= FIRST_DEPARTURE_PRICE
		unlocked = true
	phase_end_usec = simulation.now_usec
	_set_off(simulation)
	_set_next_event(simulation)
	return true


## Los geht es genau zu phase_end_usec.
func _set_off(simulation: Simulation) -> void:
	departed_usec = phase_end_usec
	stop_index = 0
	till = 0
	ridden = 0.0
	played = 0.0
	guests_carried = 0
	missed.clear()
	carried.clear()
	_look_up(simulation)
	_pantry.start_trip()
	_clear_wants()
	_gather(0)
	_board()
	_leave_stop()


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
		if phase == Phase.DRIVING:
			_arrive(simulation)
		elif phase == Phase.AT_STOP:
			_leave_stop()
		else:
			_set_off(simulation)
	simulation.revision += 1


## Was sich während einer Fahrt nicht ändert, einmal nachschlagen: Umgebaut wird nur im Stand, und
## Befehle kommen erst, wenn alles nachgeholt ist.
func _look_up(simulation: Simulation) -> void:
	_types = _region(simulation).guest_types
	_pantry = simulation.get_module(&"pantry")
	_open = spots(simulation)
	_crowd = waiting_factor(simulation, route) * (Boni.CROWD if boni.has(&"whistle") else 1.0)
	stops(simulation)


## Das Ende der laufenden Fahrt, oder der nächsten, wenn der Aufzieher schon am Schlüssel dreht.
func _set_next_event(simulation: Simulation) -> void:
	next_event_usec = NEVER if phase_end_usec == NEVER else _trip_end(simulation)


func _trip_end(simulation: Simulation) -> int:
	var here := stops(simulation)
	var seconds := 0 if phase == Phase.DRIVING else here[stop_index].leg_seconds
	for i in range(stop_index + 1, here.size()):
		seconds += here[i].dwell_seconds + here[i].leg_seconds
	return phase_end_usec + seconds * 1_000_000


func _leave_stop() -> void:
	for guest: Guest in _wants[stop_index]:
		_plan_want(guest, stop_index + _pantry.serve(guest, stop_index))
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
	if not offer.is_empty():
		_take(default_bonus())
	if stop_index % Boni.EVERY == 1:
		offer = Boni.draw(boni, tables.slice(0, _open), rng)
	_enter(Phase.AT_STOP, _stops[stop_index].dwell_seconds)


## Was die Vorgabe aus dem Angebot nimmt.
func default_bonus() -> StringName:
	for id in wishes:
		if offer.has(id):
			return id
	return offer[0]


func _take(id: StringName) -> void:
	boni.append(id)
	offer.clear()
	if id == &"whistle":
		_crowd *= Boni.CROWD
	_weigh_boni()


func _weigh_boni() -> void:
	_pace = Boni.FASTER if boni.has(&"schnapps") else 1.0
	_grumble = GRUMBLE * (Boni.CHEERED if boni.has(&"gramophone") else 1.0)
	_awake = Boni.AWAKE if boni.has(&"gramophone") else 1.0
	_tip = Boni.TIP if boni.has(&"tips") else 0
	_bolder.clear()
	for id: StringName in [&"grease", &"ball"]:
		if boni.has(id):
			_bolder[Boni.ALL[id]["game"]] = Boni.BOLDER


## Was am Ziel aus einem Knopf in der Fahrtkasse wird.
static func share(simulation: Simulation) -> float:
	return (1.0 + SEAT_BONUS * UpgradeSim.level_of(simulation, &"seats")) * DebtSim.income_factor(simulation) * LuggageSim.income_factor(simulation)


## Eine Fahrt kostet nie Knöpfe, auch wenn die Gäste Glück hatten.
func _finish(simulation: Simulation) -> void:
	var factor := share(simulation)
	_pantry.finish_trip()
	last_sales = roundi(_pantry.takings * factor)
	last_income = roundi(maxi(till, 0) * factor) + last_sales
	simulation.buttons += last_income
	records[route] = last_income
	_write_report()
	_move_rush(simulation)
	trips_done += 1
	guests.clear()
	boni.clear()
	offer.clear()
	_weigh_boni()
	till = 0
	if planned_route != &"":
		route = planned_route
		planned_route = &""
	if not planned_tables.is_empty():
		tables = planned_tables
		planned_tables = []
	if not planned_edges.is_empty():
		edges = planned_edges
		planned_edges = []
	var luggage: LuggageSim = simulation.get_module(&"luggage")
	if luggage:
		luggage.collect(simulation)
	phase = Phase.WAITING
	phase_start_usec = phase_end_usec
	phase_end_usec = phase_end_usec + WIND_SECONDS * 1_000_000 if auto and has_winder(simulation) else NEVER
	_set_next_event(simulation)


func _write_report() -> void:
	if report.seen:
		report = TripReport.new()
		report.seen = false
		report.since_usec = departed_usec
	report.add(route, last_income, phase_end_usec)
	report.sales += last_sales
	TripReport.count(report.sold, _pantry.sold)
	TripReport.count(report.short, _pantry.short)
	TripReport.count(report.guests, carried)
	TripReport.count(report.missed, missed)
	for id in boni:
		report.boni[id] = report.boni.get(id, 0) + 1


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
		var guest := Guest.new(id, type, type.purse, stop_index + (stay(type, edges[seat / SEATS]) if happy else type.legs_bored), seat, happy)
		guest.since = played if happy else ridden
		_bored += int(not happy)
		_next_exit = mini(_next_exit, guest.leaves_at) if not guests.is_empty() else guest.leaves_at
		guests.append(guest)
		_plan_want(guest, stop_index + _pantry.first_want())
		guests_carried += 1
		carried[id] = carried.get(id, 0) + 1
	waiting.clear()


## Merkt vor, an welchem Halt dieser Gast das nächste Mal etwas will. Wer vorher aussteigt, will nichts mehr.
func _plan_want(guest: Guest, stop: int) -> void:
	guest.next_want = stop
	if stop >= guest.leaves_at or stop >= _wants.size():
		return
	# Nach Platz sortiert, damit ein geladener Stand in derselben Reihenfolge verkauft.
	var others: Array = _wants[stop]
	var at := others.size()
	while at > 0 and others[at - 1].seat > guest.seat:
		at -= 1
	others.insert(at, guest)


func _clear_wants() -> void:
	_wants.clear()
	for i in _stops.size():
		_wants.append([])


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
	played += seconds * maxf(1.0 - _grumble * _bored, WORST_MOOD) * _pace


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
		var seconds := played - guest.since if guest.happy else (ridden - guest.since) * type.bored_pace * _awake * _pace
		var game := tables[guest.seat / SEATS]
		var edge: float = EDGES[edges[guest.seat / SEATS]]["factor"]
		var odds: PayTable = simulation.games[game].guest_table
		var stake := roundi(type.stake * _bolder.get(game, 1.0))
		till -= maxi(odds.net_of_rounds(int(seconds / type.round_seconds), stake, rng, edge), -guest.purse) - _tip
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
		saved_guests.append([String(guest.type), guest.purse, guest.leaves_at, guest.seat, guest.since, guest.next_want, String(guest.treat), guest.treat_stop, guest.served])
	var state := setup_state()
	state.merge({
		"phase": phase,
		"stop_index": stop_index,
		"phase_start_usec": phase_start_usec,
		"phase_end_usec": -1 if phase_end_usec == NEVER else phase_end_usec,
		"guests": saved_guests,
		"waiting": _names(waiting),
		"ridden": ridden,
		"played": played,
		"till": till,
		"guests_carried": guests_carried,
		"trips_done": trips_done,
		"last_income": last_income,
		"last_sales": last_sales,
		"unlocked": unlocked,
	})
	state.merge(solo_state())
	state.merge(edge_state())
	return state


## Der Teil, der mit dem Hausvorteil dazukam.
func edge_state() -> Dictionary:
	return {"edges": edges.duplicate(), "planned_edges": planned_edges.duplicate()}


## Der Teil des Standes, der mit Strecken und Stellplätzen dazukam.
func setup_state() -> Dictionary:
	return {
		"tables": _names(tables),
		"route": String(route),
		"only_fitting": only_fitting,
		"rush": String(rush),
		"records": TripReport.to_text(records),
		"missed": TripReport.to_text(missed),
	}


## Der Teil, der mit Aufzieher, Boni und Bericht dazukam.
func solo_state() -> Dictionary:
	return {
		"auto": auto,
		"planned_route": String(planned_route),
		"planned_tables": _names(planned_tables),
		"boni": _names(boni),
		"offer": _names(offer),
		"wishes": _names(wishes),
		"carried": TripReport.to_text(carried),
		"departed_usec": departed_usec,
		"report": report.save_state(),
	}


static func _names(ids: Array[StringName]) -> Array:
	return ids.map(func(id: StringName) -> String: return String(id))


static func _known(names: Array, ids: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for name: String in names:
		if ids.has(StringName(name)):
			result.append(StringName(name))
	return result


func load_state(data: Dictionary, simulation: Simulation) -> void:
	phase = int(data["phase"]) as Phase
	stop_index = int(data["stop_index"])
	phase_start_usec = int(data["phase_start_usec"])
	phase_end_usec = int(data["phase_end_usec"])
	if phase_end_usec < 0:
		phase_end_usec = NEVER
	ridden = data["ridden"]
	played = data["played"]
	till = int(data["till"])
	guests_carried = int(data["guests_carried"])
	trips_done = int(data["trips_done"])
	last_income = int(data["last_income"])
	last_sales = int(data["last_sales"])
	unlocked = data["unlocked"]
	for i in tables.size():
		if simulation.games.has(StringName(data["tables"][i])):
			tables[i] = StringName(data["tables"][i])
	if _region(simulation).route(StringName(data["route"])) != null:
		route = StringName(data["route"])
	only_fitting = data["only_fitting"]
	rush = StringName(data["rush"])
	records = TripReport.from_text(data["records"])
	missed = TripReport.from_text(data["missed"])
	_load_solo(data, simulation)
	edges = _levels(data["edges"])
	planned_edges = _levels(data["planned_edges"]) if not data["planned_edges"].is_empty() else ([] as Array[int])
	_bored = 0
	_taken = 0
	stops(simulation)
	_clear_wants()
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
		guest.treat = StringName(entry[6])
		guest.treat_stop = int(entry[7])
		guest.served = entry[8]
		_plan_want(guest, int(entry[5]))
		_bored += int(not fits)
		_taken |= 1 << seat
		guests.append(guest)
	_next_exit = 0
	_set_next_event(simulation)


static func _levels(saved: Array) -> Array[int]:
	var result: Array[int] = []
	for spot in MAX_SPOTS:
		result.append(clampi(int(saved[spot]), 0, EDGES.size() - 1) if spot < saved.size() else USUAL)
	return result


func _load_solo(data: Dictionary, simulation: Simulation) -> void:
	auto = data["auto"]
	planned_route = StringName(data["planned_route"])
	if _region(simulation).route(planned_route) == null:
		planned_route = &""
	planned_tables = _known(data["planned_tables"], simulation.games.keys())
	if planned_tables.size() != MAX_SPOTS:
		planned_tables = []
	boni = _known(data["boni"], Boni.ALL.keys())
	offer = _known(data["offer"], Boni.ALL.keys())
	# Neue Boni stehen hinten an, bis jemand sie nach vorn holt.
	wishes = _known(data["wishes"], Boni.ALL.keys())
	for id in Boni.ALL:
		if not wishes.has(id):
			wishes.append(id)
	carried = TripReport.from_text(data["carried"])
	departed_usec = int(data["departed_usec"])
	report = TripReport.new()
	report.load_state(data["report"])
	_weigh_boni()


class Guest:
	extends RefCounted
	var type: StringName
	var kind: Region.GuestType
	var purse: int
	var leaves_at: int  ## an diesem Halt der Fahrt steigt der Gast aus
	var since := 0.0  ## Stand von played oder ridden beim Einsteigen
	var seat: int  ## Platz im Zug, seat / SEATS ist der Stellplatz
	var next_want := 0  ## an diesem Halt will der Gast etwas kaufen, siehe PantrySim
	## Der letzte Kaufwunsch, für die Ansicht: Ware, Abschnitt (nach diesem Halt) und ob sie da war.
	var treat := &""
	var treat_stop := -1
	var served := false
	var happy: bool  ## sitzt am Lieblingsspiel; während der Fahrt wird nicht umgebaut

	func _init(guest_type: StringName, new_kind: Region.GuestType, start_purse: int, exit_stop: int, new_seat: int, fits: bool) -> void:
		type = guest_type
		kind = new_kind
		purse = start_purse
		leaves_at = exit_stop
		seat = new_seat
		happy = fits
