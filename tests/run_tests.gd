extends SceneTree
## Headless: godot --headless --script res://tests/run_tests.gd [-- --nur=winder,boni]

const HOUR_USEC := 3_600_000_000
const TRIP_USEC := 1_200_000_000

var _failures := 0


const TESTS: Array[StringName] = [
	&"_test_position_depends_only_on_time",
	&"_test_train_follows_timetable",
	&"_test_track_is_closed_and_even",
	&"_test_track_is_clear", &"_test_lounge_places",
	&"_test_vehicles_stay_rigid_and_on_track",
	&"_test_commands_reach_module",
	&"_test_train_stays_smooth",
	&"_test_game_depends_only_on_time",
	&"_test_trip_timetable",
	&"_test_first_departure",
	&"_test_departure_is_always_reachable",
	&"_test_slot_rules",
	&"_test_slot_odds",
	&"_test_upgrades_and_mouse",
	&"_test_guests_and_seats",
	&"_test_route_decides_the_tables",
	&"_test_spots_and_boarding",
	&"_test_roulette_rules",
	&"_test_curve_pulls_the_ball",
	&"_test_guest_mode_matches_single_rounds",
	&"_test_save_and_continue",
	&"_test_save_file",
	&"_test_old_save",
	&"_test_winder",
	&"_test_plans",
	&"_test_boni",
	&"_test_report",
	&"_test_export",
	&"_test_edges",
	&"_test_debt_and_story",
	&"_test_luggage",
	&"_test_version_7",
	&"_test_pantry",
	&"_test_version_8",
	&"_test_offline_month_is_fast",
	&"_test_pacing",
	&"_test_figures",
	&"_test_necks",
	&"_test_walks",
	&"_test_tables_face_the_game",
	&"_test_guest_reels_tell_the_truth",
	&"_test_sounds",
]


## Alle, oder mit "-- --nur=winder,boni" nur die, deren Name eins davon enthält.
func _init() -> void:
	var wanted := PackedStringArray([""])
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--nur="):
			wanted = argument.trim_prefix("--nur=").split(",")
	var ran := 0
	for test in TESTS:
		for part in wanted:
			# contains("") ist in Godot falsch, ohne Filter liefe sonst nichts.
			if part.is_empty() or String(test).contains(part):
				call(test)
				ran += 1
				break
	_check(ran > 0, "Kein Test passt zu --nur")
	print("%d von %d Tests gelaufen" % [ran, TESTS.size()])
	print("FEHLGESCHLAGEN: %d" % _failures if _failures else "ALLE TESTS OK" if ran == TESTS.size() else "DIESE TESTS OK")
	quit(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  Fehler: ", message)


func _snapshot(simulation: Simulation) -> Array:
	var train: TrainSim = simulation.get_module(&"train")
	var result: Array = [train.distance, train.key_angle]
	for pose in train.vehicles:
		result.append_array([pose.front, pose.rear, pose.front_direction, pose.rear_direction])
	return result


## Gleiche Zeit über völlig verschiedene Schrittfolgen: 60, 15, 4 FPS, zufällig
## ruckelnd und in einem Sprung. Der Zustand muss bitgenau gleich sein.
func _test_position_depends_only_on_time() -> void:
	print("Position hängt nur von der Zeit ab")
	var random := RandomNumberGenerator.new()
	random.seed = 1
	for end_usec: int in [1, 7_345_678, 61_000_001, 10 * 60_000_000 + 13]:
		var jump := _rich()
		jump.submit(&"trip", &"depart")
		jump.advance_to(end_usec)
		var expected := _snapshot(jump)
		for fps: int in [60, 15, 4, 0]:
			var simulation := _rich()
			simulation.submit(&"trip", &"depart")
			var now := 0
			while now < end_usec:
				now += random.randi_range(1, 700_000) if fps == 0 else 1_000_000 / fps
				simulation.advance_to(mini(now, end_usec))
			_check(_snapshot(simulation) == expected, "Abweichung bei fps=%d, t=%d" % [fps, end_usec])


## Der sichtbare Zug muss tun, was der Fahrplan sagt: stehen, wenn er steht, und
## pünktlich am richtigen Halt sein. Nie rückwärts, nie springen, nie rasen.
func _test_train_follows_timetable() -> void:
	print("Zug folgt dem Fahrplan")
	for route in ModuleRegistry.create_simulation().regions[&"attic"].routes:
		_follow_route(route.id)


func _follow_route(route: StringName) -> void:
	var simulation := _rich()
	var trip: TripSim = simulation.get_module(&"trip")
	var train: TrainSim = simulation.get_module(&"train")
	trip.unlocked = true
	_check(simulation.submit(&"trip", &"route", {"id": String(route)}), "Strecke %s abgelehnt" % route)
	var stops := trip.stops(simulation)
	var plan := {}  # Sekunde -> Halt
	var clock := 0
	for i in stops.size():
		clock += stops[i].leg_seconds
		var next := (i + 1) % stops.size()
		plan[clock] = next
		if next > 0:
			clock += stops[next].dwell_seconds
			plan[clock] = next
	_check(clock == 1200, "%s dauert %d s" % [route, clock])
	simulation.advance_to(50_000_000)
	var waiting := train.distance
	simulation.advance_to(90_000_000)
	_check(train.distance == waiting, "Zug fährt ohne Abfahrt")
	for round in 2:
		var start := simulation.now_usec
		simulation.submit(&"trip", &"depart")
		var previous := train.distance
		var fastest := 0.0
		for step in range(1, 1200 * 4 + 1):
			simulation.advance_to(start + step * 250_000)
			var moved := train.distance - previous
			_check(moved >= -1e-6 and moved < TrainSim.SPEED * 1.1 * 0.25, "Sprung um %.3f bei %.2f s" % [moved, step / 4.0])
			fastest = maxf(fastest, moved * 4.0)
			previous = train.distance
			if step % 4 == 0 and plan.has(step / 4):
				var stop := stops[plan[step / 4]]
				var off := train.vehicles[0].front.distance_to(TrackPath.point_at(stop.track_position))
				_check(off < 1e-3 and train.speed < 1e-6, "Zug steht %.3f neben %s" % [off, stop.name])
		_check(absf(fastest / TrainSim.SPEED - 1.0) < 0.06, "Reisetempo %.3f" % fastest)
	# Sonst springt der Zug, wenn man im Stand eine andere Strecke wählt.
	var before := fposmod(train.distance, TrackPath.LENGTH)
	for other in simulation.regions[&"attic"].routes:
		simulation.submit(&"trip", &"route", {"id": String(other.id)})
		simulation.advance_to(simulation.now_usec + 1)
		_check(absf(train.distance - trip.trips_done * train._round_trip - stops[0].track_position) < 1e-3, "falsch gezählt")
		_check(absf(fposmod(train.distance, TrackPath.LENGTH) - before) < 1e-3, "Zug springt beim Streckenwechsel")


func _test_track_is_closed_and_even() -> void:
	print("Gleis ist geschlossen und gleichmäßig")
	var step := TrackPath.LENGTH / 2000.0
	for i in 2000:
		var here := TrackPath.point_at(i * step)
		var next := TrackPath.point_at((i + 1) * step)
		_check(absf(here.distance_to(next) - step) < 1e-4, "Sprung bei s=%f" % (i * step))
		_check((next - here).normalized().dot(TrackPath.direction_at((i + 0.5) * step)) > 0.9999, "Richtung bei s=%f" % (i * step))


## Gerümpel, Masten und alles an den Halten lassen dem Zug Platz, auch in der Kurve.
func _test_track_is_clear() -> void:
	print("Nichts ragt in den Weg der Waggons")
	var bodies: Array[Array] = []  # Mitte und Richtung eines Waggons, alle 25 cm
	for i in int(TrackPath.LENGTH * 4.0):
		var front := TrackPath.point_at(i * 0.25)
		var rear := TrackPath.point_at(TrackPath.trail(i * 0.25, TrainSim.WHEELBASES[1]))
		bodies.append([(front + rear) / 2.0, (front - rear).normalized()])
	var stage := Node3D.new()
	var parts := Clutter.build(stage)
	parts.append_array(StationWorks.build(stage))
	for part in parts:
		# Die Szene läuft hier nicht, darum der Weg über den Elternknoten statt global_transform.
		var parent := part.get_parent() as Node3D
		var place := part.transform if parent == stage else parent.transform * part.transform
		var closest := INF
		var where := Vector3.ZERO
		var seen := {}
		for point: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			point = place * point
			var cell := Vector2i(roundi(point.x * 20.0), roundi(point.z * 20.0))
			if point.y < 0.2 or point.y > 2.9 or seen.has(cell):
				continue
			seen[cell] = true
			for body in bodies:
				var away: Vector2 = Vector2(point.x, point.z) - body[0]
				if away.length_squared() > 16.0:
					continue
				# Das Dach steht 6 cm über, am Ende stehen die Puffer vor.
				var gap := maxf(absf(away.dot(body[1])) - Works.LENGTH / 2.0 - 0.1, absf(away.cross(body[1])) - Works.WIDTH / 2.0 - 0.07)
				if gap < closest:
					closest = gap
					where = point
		_check(closest > 0.05, "Teil %d steht %.2f neben dem Waggon bei %s" % [parts.find(part), closest, where])
	stage.free()


func _test_lounge_places() -> void:
	print("Sitz- und Stehplätze liegen frei")
	for i in Lounge.PLACES.size():
		var place := Lounge.PLACES[i]
		var at: Vector3 = place["place"]
		_check(at.z < 0.0 or at.z > 1.95, "Platz %d steht im Gang" % i)
		_check(absf(at.x) < Works.LENGTH / 0.56 - 0.4, "Platz %d steht in der Wand" % i)
		var way: Vector3 = (place["look"] - at) * Vector3(1, 0, 1)
		_check(way.normalized().dot(Vector3.BACK.rotated(Vector3.UP, deg_to_rad(place["turn"]))) > 0.99, "Platz %d schaut nicht zum Tisch" % i)
		for k in i:
			var other := Lounge.PLACES[k]
			_check(other["back"] != place["back"] or at.distance_to(other["place"]) > 0.9, "Plätze %d und %d zu eng" % [k, i])


func _test_vehicles_stay_rigid_and_on_track() -> void:
	print("Fahrzeuge bleiben starr")
	var simulation := _rich()
	simulation.submit(&"trip", &"depart")
	var train: TrainSim = simulation.get_module(&"train")
	for i in 700:
		simulation.advance_to(i * 60_000)
		for v in train.vehicles.size():
			var pose := train.vehicles[v]
			_check(absf(pose.front.distance_to(pose.rear) - TrainSim.WHEELBASES[v]) < 1e-3, "Fahrzeug %d gedehnt" % v)
		for v in train.vehicles.size() - 1:
			_check(absf(train.vehicles[v].rear.distance_to(train.vehicles[v + 1].front) - TrainSim.COUPLING_DISTANCE) < 1e-3, "Kupplung %d gedehnt" % v)


func _test_commands_reach_module() -> void:
	print("Befehle laufen durch die Simulation")
	var simulation := Simulation.new()
	var probe := Probe.new()
	simulation.add_module(&"probe", probe)
	_check(simulation.submit(&"probe", &"ping", {"n": 3}), "Befehl nicht angenommen")
	_check(probe.received == 3, "Befehl kam nicht an")
	_check(not simulation.submit(&"probe", &"unbekannt"), "unbekannter Befehl angenommen")
	_check(not simulation.submit(&"fehlt", &"ping"), "fehlendes Modul angenommen")


## Ganzer Spielstand als Text, erfasst auch die Zufallsfolgen.
func _state(simulation: Simulation) -> String:
	return JSON.stringify(simulation.save_state())


func _rich(game_seed: int = 1) -> Simulation:
	var simulation := ModuleRegistry.create_simulation(game_seed)
	simulation.buttons = 100_000
	return simulation


## Fährt so oft hintereinander, wie trips angibt.
func _drive(simulation: Simulation, trips: int) -> void:
	for i in trips:
		_check(simulation.submit(&"trip", &"depart"), "Abfahrt %d abgelehnt" % i)
		simulation.advance_to(simulation.now_usec + TRIP_USEC)


## Auch nach Monaten rollt der Zug gleichmäßig, die Strecke wächst ja immer weiter.
func _test_train_stays_smooth() -> void:
	print("Zug rollt auch nach vielen Fahrten gleichmäßig")
	var simulation := _rich()
	_drive(simulation, 2000)
	simulation.submit(&"trip", &"depart")
	simulation.advance_to(simulation.now_usec + 30_000_000)
	var train: TrainSim = simulation.get_module(&"train")
	for i in 60:
		var before := train.distance
		simulation.advance_to(simulation.now_usec + 16_667)
		_check(absf((train.distance - before) / 0.016667 - train.speed) < 1e-3, "Schritt %d ungleichmäßig" % i)


## Dieselben Befehle zu denselben Zeiten, dazwischen beliebige Schritte.
func _test_game_depends_only_on_time() -> void:
	print("Fahrten und Knöpfe hängen nur von Zeit und Befehlen ab")
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var results: Array[String] = []
	for max_step: int in [2_000_000_000, 250_000, 17_000_000, TRIP_USEC / 2]:  # randi_range kann nur 32 Bit
		var simulation := _rich()
		for command in 6:
			var at := command * (TRIP_USEC + 5_000_001) + 1_234_567
			while simulation.now_usec < at:
				simulation.advance_to(mini(simulation.now_usec + random.randi_range(1, max_step), at))
			_check(simulation.submit(&"trip", &"depart"), "Abfahrt abgelehnt")
			_check(simulation.submit(&"slot", &"spin", {"stake": 20}), "Dreh abgelehnt")
		simulation.advance_to(simulation.now_usec + 500_000_000)
		results.append(_state(simulation))
	for result in results:
		_check(result == results[0], "Spielstand weicht ab")
	_check(_state(_rich(1)) != _state(_rich(2)), "Startwert ohne Wirkung")


## Fahrplan von Hand nach den Fahr- und Haltezeiten der Region, am Ende 1200 s.
func _test_trip_timetable() -> void:
	print("Fahrplan stimmt")
	var simulation := _rich()
	var trip: TripSim = simulation.get_module(&"trip")
	simulation.advance_to(5_000_000)
	simulation.submit(&"trip", &"depart")
	var stops := trip.stops(simulation)
	_check(stops.size() == AtticRegion.LAPS * 3, "%d Halte" % stops.size())
	var plan := []
	var clock := 0
	for i in stops.size() - 1:
		clock += stops[i].leg_seconds
		plan.append_array([[clock - 1, TripSim.Phase.DRIVING, i], [clock, TripSim.Phase.AT_STOP, i + 1]])
		clock += stops[i + 1].dwell_seconds
		plan.append_array([[clock - 1, TripSim.Phase.AT_STOP, i + 1], [clock, TripSim.Phase.DRIVING, i + 1]])
	plan.append_array([[1199, TripSim.Phase.DRIVING, stops.size() - 1], [1200, TripSim.Phase.WAITING, 0]])
	for entry: Array in plan:
		simulation.advance_to(5_000_000 + entry[0] * 1_000_000)
		_check(trip.phase == entry[1] and trip.stop_index == entry[2], "Fahrplan bei %d s" % entry[0])
		if entry[0] == 1199:
			_check(not simulation.submit(&"trip", &"depart"), "Abfahrt während der Fahrt")
	var after := simulation.buttons
	_check(trip.trips_done == 1 and trip.guests.is_empty(), "Fahrt nicht abgeschlossen")
	simulation.advance_to(5_000_000 + 100 * TRIP_USEC)
	_check(trip.trips_done == 1 and simulation.buttons == after, "Zug wartet nicht am Ende")


func _test_first_departure() -> void:
	print("Erste Abfahrt kostet einmalig")
	var simulation := ModuleRegistry.create_simulation()
	simulation.buttons = TripSim.FIRST_DEPARTURE_PRICE - 1
	_check(not simulation.submit(&"trip", &"depart"), "Abfahrt ohne genug Knöpfe")
	_check(simulation.buttons == TripSim.FIRST_DEPARTURE_PRICE - 1, "abgelehnt und trotzdem bezahlt")
	simulation.buttons += 1
	_check(simulation.submit(&"trip", &"depart") and simulation.buttons == 0, "Preis nicht abgezogen")
	simulation.advance_to(TRIP_USEC)
	simulation.buttons = 0
	_check(simulation.submit(&"trip", &"depart"), "zweite Abfahrt nicht kostenlos")


## Auch wer immer den kleinsten oder immer den größten Einsatz spielt und Pech hat,
## kommt los: Die Ratte sucht unabhängig vom Glück.
func _test_departure_is_always_reachable() -> void:
	print("Niemand bleibt vor der ersten Abfahrt stecken")
	for game_seed in 60:
		var simulation := ModuleRegistry.create_simulation(game_seed)
		var trip: TripSim = simulation.get_module(&"trip")
		var slot: SlotSim = simulation.get_module(&"slot")
		var found := 0
		while simulation.now_usec < HOUR_USEC and not trip.can_depart(simulation):
			var before := simulation.buttons
			simulation.submit(&"mouse", &"collect")
			found += simulation.buttons - before
			before = simulation.buttons
			var stake := 30 if game_seed % 2 == 1 and simulation.buttons >= 30 else 10
			_check(simulation.submit(&"slot", &"spin", {"stake": stake}), "Dreh abgelehnt, Knöpfe %d" % simulation.buttons)
			_check(simulation.buttons >= 0, "Knöpfe im Minus")
			simulation.advance_to(slot.ready_usec)
		_check(trip.can_depart(simulation), "Startwert %d steckt fest" % game_seed)
	# Ganz ohne Automat.
	var patient := ModuleRegistry.create_simulation(1)
	patient.advance_to(HOUR_USEC / 2)
	_check(patient.submit(&"mouse", &"collect") and patient.buttons >= TripSim.FIRST_DEPARTURE_PRICE, "Ratte allein reicht nicht")


func _test_slot_rules() -> void:
	print("Automat: Einsätze, Tempo, Freispiele")
	var simulation := _rich()
	var slot: SlotSim = simulation.get_module(&"slot")
	var before := _state(simulation)
	for bad: Variant in [0, -10, 15, SlotSim.STAKES[SlotSim.START_STAKES], 10.0, "10", null]:
		_check(not simulation.submit(&"slot", &"spin", {"stake": bad}), "Einsatz %s angenommen" % bad)
	_check(_state(simulation) == before, "abgelehnter Befehl ändert den Stand")
	_check(simulation.submit(&"slot", &"spin", {"stake": 10}), "Dreh abgelehnt")
	_check(not simulation.submit(&"slot", &"spin", {"stake": 10}), "zweiter Dreh bei laufenden Walzen")
	simulation.advance_to(slot.ready_usec)
	simulation.buttons = 9
	_check(not simulation.submit(&"slot", &"spin", {"stake": 20}), "mehr gesetzt als vorhanden")
	simulation.buttons = 10_000_000
	var bonus_rounds := 0
	for spin in 4000:
		var held := simulation.buttons
		var free := slot.free_left
		var losses := slot.pressure
		simulation.advance_to(slot.ready_usec)
		_check(simulation.submit(&"slot", &"spin", {"stake": 20}), "Dreh abgelehnt")
		_check(slot.last_free == (free > 0), "Freispiel nicht erkannt")
		_check(simulation.buttons == held + slot.last_payout - (0 if free > 0 else 20), "Abrechnung stimmt nicht")
		_check(slot.pressure < SlotSim.PRESSURE_FULL, "Kessel läuft über")
		if free == 0 and slot.last_award > 0:
			bonus_rounds += 1
			_check(slot.pressure == 0 and slot.free_left == slot.last_award, "Freispiele nicht gutgeschrieben")
			_check(slot.glow == PackedInt32Array([slot.last_drawn]), "kein Glutzeichen gezogen")
		_check(slot.glow.is_empty() == (slot.free_left == 0) and slot.glow.size() <= SlotSim.MAX_GLOW, "Glutzeichen %s bei %d Freispielen" % [slot.glow, slot.free_left])
		if free == 0 and slot.last_award == 0:
			_check(slot.pressure == losses + int(slot.last_payout == 0), "Kessel zählt falsch")
	_check(bonus_rounds > 40, "nur %d mal Freispiele" % bonus_rounds)

	print("Automat: Ketten und Glutzeichen")
	# Je Zeile eine Walze, von oben nach unten.
	var w := SlotGame.WILD
	var t := SlotGame.TICKET
	_check_chain([0, 3, 1,  1, w, 0,  4, 6, 3,  1, 1, 4,  0, 0, 5], [[3, 0, 1, 1, 2]], "schräg mit Joker")
	_check_chain([1, 2, 3,  4, 5, 6,  0, 7, 1,  7, 0, 2,  0, 3, 4], [[0, 2, 0, 1, 0]], "erst ab der dritten Walze")
	_check_chain([1, 2, 3,  0, 0, 0,  0, 0, 0,  1, 2, 3,  4, 5, 6], [], "nur zwei Walzen")
	_check_chain([0, 1, 1,  0, 2, 3,  4, 5, 0,  0, 2, 3,  0, 4, 5], [], "zwei Zeilen Abstand berühren sich nicht")
	_check_chain([0, 1, 2,  0, 3, 4,  0, 5, 6,  0, 7, 1,  0, 2, 3], [[0, 0, 0, 0, 0, 0, 0]], "ganze Reihe")
	_check_chain([w, w, w,  w, w, w,  w, w, w,  t, t, t,  t, t, t], [[SlotGame.SEVEN, 0, 0, 0, 0]], "nur Joker zählen als Sieben")
	_check_chain([t, t, t,  t, t, t,  t, t, t,  t, t, t,  t, t, t], [], "Fahrscheine zahlen nicht als Kette")
	var grid := PackedInt32Array([5, 1, 2, 0, 3, 4, 5, 5, 1, 0, 2, 3, 1, 2, 5])
	_check(SlotGame.fills(grid, [5]) == [PackedInt32Array([5, SlotGame.PAYS[5][0] * SlotGame.FILL_TIMES, 0, 2, 4])], "Glutzeichen füllt falsch: %s" % [SlotGame.fills(grid, [5])])
	_check(SlotGame.fills(grid, [4]).is_empty() and SlotGame.fills(grid, []).is_empty(), "füllt ohne Grund")
	_check(SlotSim.suspense_from(grid, [5]) == 3 and SlotSim.suspense_from(grid, []) == SlotGame.REELS, "Spannung an der falschen Stelle")


## chains: [Symbol, erste Walze, Zeile je Walze ...]
func _check_chain(grid: Array, chains: Array, what: String) -> void:
	var found: Array = []
	for hit in SlotGame.hits(PackedInt32Array(grid)):
		_check(hit[1] == SlotGame.PAYS[hit[0]][SlotGame.hit_length(hit) - 3], "%s: falscher Gewinn" % what)
		found.append([hit[0]] + Array(hit.slice(2)))
	_check(found == chains, "%s: %s statt %s" % [what, found, chains])


## Rückzahlung des Automaten: anfangs über 100 %, danach mit Hausvorteil, auch voll ausgebaut.
func _test_slot_odds() -> void:
	print("Automat zahlt, was er soll")
	for setup: Array in [[true, 0, 1.05, 1.45], [false, 0, 0.7, 0.87], [false, 9, 0.8, 0.99]]:
		var simulation := _rich(3)
		var slot: SlotSim = simulation.get_module(&"slot")
		var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
		for id: StringName in [&"pressure", &"tickets"]:
			upgrades.levels[id] = mini(setup[1], UpgradeSim.ALL[id]["levels"])
		var paid := 0
		var won := 0
		var paid_spins := 0.0
		var seen := {"any": 0, "even": 0, "dry": 0}
		var chains: Array[PackedInt32Array] = []
		for symbol in SlotGame.PAYING:
			chains.append(PackedInt32Array([0, 0, 0]))
		for spin in 120_000:
			slot.hoard = SlotSim.HOARD if setup[0] else 0
			simulation.buttons = 1000
			simulation.advance_to(slot.ready_usec)
			simulation.submit(&"slot", &"spin", {"stake": 10})
			paid += 0 if slot.last_free else 10
			won += slot.last_payout
			if slot.last_free:
				continue
			paid_spins += 1.0
			seen["any"] += int(slot.last_payout > 0)
			seen["even"] += int(slot.last_payout >= 10)
			seen["dry"] += int(slot.last_payout == 0 and slot.last_grid.count(SlotGame.TICKET) < SlotGame.TICKETS_NEEDED)
			for hit in slot.last_hits:
				chains[hit[0]][SlotGame.hit_length(hit) - 3] += 1
		var rate := float(won) / paid
		_check_board(setup[0], slot, simulation, seen, chains, paid_spins, rate)
		print("  Vorrat %s, Stufe %d: %.1f %%" % [setup[0], setup[1], rate * 100.0])
		_check(rate > setup[2] and rate < setup[3], "Rückzahlung %.3f" % rate)
	_check(absf(SlotOdds.free_spin_average(false, 1) - SlotOdds.FREE_SPIN[false][0]) < 1e-4, "SlotOdds.FREE_SPIN ist veraltet")
	var glow := PackedInt32Array([SlotGame.BELL, SlotGame.GEAR])
	var random := RandomNumberGenerator.new()
	random.seed = 9
	var filled := {SlotGame.BELL: 0, SlotGame.GEAR: 0}
	for spin in 40_000:
		for fill in SlotGame.fills(SlotGame.new().draw_grid(random, false, glow), glow):
			filled[fill[0]] += 1
	for symbol in glow:
		var told := SlotOdds.sum(SlotOdds.fill_chances(symbol, SlotGame.weights(false, glow)))
		_check(absf(filled[symbol] / 40_000.0 - told) < 0.01, "%s füllt %d mal statt %.4f" % [SlotGame.NAMES[symbol], filled[symbol], told])
	_check(SlotBoard.one_in(0.0072) == "1 von 140" and SlotBoard.one_in(0.125) == "1 von 8" and SlotBoard.one_in(5.28e-5) == "1 von 19.000", "Chancen falsch gerundet")


## Was die Tafel am Automaten verspricht, muss im Spiel auch passieren.
func _check_board(lucky: bool, slot: SlotSim, simulation: Simulation, seen: Dictionary, chains: Array[PackedInt32Array], spins: float, rate: float) -> void:
	for key: String in seen:
		_check(absf(seen[key] / spins - SlotOdds.MEASURED[lucky][key]) < 0.008, "%s: %.4f statt %.4f" % [key, seen[key] / spins, SlotOdds.MEASURED[lucky][key]])
	for symbol in SlotGame.PAYING:
		var told := SlotOdds.chain_chances(symbol, SlotGame.weights(lucky))
		for i in 3:
			var margin := 5.0 * sqrt(told[i] / spins) + 1.0 / spins
			_check(absf(chains[symbol][i] / spins - told[i]) < margin, "%d x %s: %.5f statt %.5f" % [i + 3, SlotGame.NAMES[symbol], chains[symbol][i] / spins, told[i]])
	var started := Time.get_ticks_usec()
	var told_rate := SlotOdds.payback(lucky, SlotSim.EXTRA_FREE_SPINS * UpgradeSim.level_of(simulation, &"tickets"), slot.pressure_full(simulation))
	print("  Tafel sagt %.1f %%, gerechnet in %.1f ms" % [told_rate * 100.0, (Time.get_ticks_usec() - started) / 1000.0])
	_check(absf(rate - told_rate) < 0.06, "Tafel verspricht %.3f, es kommen %.3f" % [told_rate, rate])


func _test_upgrades_and_mouse() -> void:
	print("Verbesserungen und Ratte")
	var simulation := _rich()
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	var mouse: MouseSim = simulation.get_module(&"mouse")
	_check(not simulation.submit(&"mouse", &"collect"), "leerer Beutel geleert")
	simulation.advance_to(600_000_000)
	_check(mouse.pouch(simulation) == roundi(MouseSim.PER_MINUTE * 10.0), "Beutel %d" % mouse.pouch(simulation))
	_check(simulation.submit(&"upgrades", &"buy", {"id": "mouse"}), "Kauf abgelehnt")
	_check(mouse.pouch(simulation) == roundi(MouseSim.PER_MINUTE * 10.0), "Kauf ändert den Beutel rückwirkend")
	simulation.advance_to(1000 * HOUR_USEC)
	var full := int(MouseSim.PER_MINUTE * MouseSim.GROWTH * 60.0 * MouseSim.POUCH_HOURS)
	_check(mouse.pouch(simulation) == full, "voller Beutel %d statt %d" % [mouse.pouch(simulation), full])
	for id: Variant in ["quatsch", "", null]:
		_check(not simulation.submit(&"upgrades", &"buy", {"id": id}), "%s gekauft" % id)
	simulation.buttons = upgrades.price(&"speed") - 1
	_check(not simulation.submit(&"upgrades", &"buy", {"id": "speed"}), "auf Pump gekauft")
	_check(not simulation.submit(&"upgrades", &"buy", {"id": "winder"}), "Aufzieher vor der ersten Abfahrt eingestellt")
	(simulation.get_module(&"trip") as TripSim).unlocked = true
	for id in UpgradeSim.ALL:
		var last := 0
		while not upgrades.is_full(id):
			_check(upgrades.price(id) > last, "%s wird nicht teurer" % id)
			last = upgrades.price(id)
			simulation.buttons = last
			_check(simulation.submit(&"upgrades", &"buy", {"id": String(id)}) and simulation.buttons == 0, "%s falsch bezahlt" % id)
		simulation.buttons = 100_000_000
		_check(not simulation.submit(&"upgrades", &"buy", {"id": String(id)}), "%s über das Ende hinaus" % id)
	var slot: SlotSim = simulation.get_module(&"slot")
	_check(upgrades.progress() == 1.0, "Vollausbau ist nicht der Luxuszug")
	_check(slot.open_stakes(simulation) == SlotSim.STAKES.size() and slot.pressure_full(simulation) > 0, "Vollausbau unstimmig")


## Stand aus Paket 3: zehnmal so viele Knöpfe, sonst bleibt alles.
func _test_old_save() -> void:
	print("Spielstand von Version 1 wird umgerechnet")
	var old := _rich()
	old.submit(&"trip", &"depart")
	old.advance_to(100_000_000)
	var data: Dictionary = JSON.parse_string(_state(old))
	data["version"] = 1
	data["buttons"] = 57
	data["modules"].erase("mouse")
	data["modules"].erase("upgrades")
	data["modules"]["slot"] = {"hoard": 300, "ready_usec": 5, "rng": "7"}
	data["modules"]["trip"]["guests"] = [["tin_soldier", 60, 3]]
	var loaded := ModuleRegistry.create_simulation(9)
	loaded.load_state(data)
	var trip: TripSim = loaded.get_module(&"trip")
	_check(loaded.buttons == 570 and trip.unlocked and trip.guests[0].purse == 600, "falsch umgerechnet")
	_check((loaded.get_module(&"mouse") as MouseSim).pouch(loaded) == 0, "Ratte hat rückwirkend gesucht")
	_check(loaded.submit(&"slot", &"spin", {"stake": 10}), "Automat klemmt nach dem Umrechnen")

	print("Spielstand von Version 2 bekommt die neuen Gäste")
	data = JSON.parse_string(_state(old))
	data["version"] = 2
	data["modules"]["trip"]["guests"] = [["tin_soldier", 600, 3], ["moth_lady", 800, 1]]
	loaded = ModuleRegistry.create_simulation(9)
	loaded.load_state(data)
	trip = loaded.get_module(&"trip")
	var kinds := trip.guests.map(func(guest: TripSim.Guest) -> StringName: return guest.type)
	_check(kinds == [&"crow", &"owl"] and trip.guests[0].purse == 600, "Gäste falsch umgerechnet: %s" % [kinds])
	loaded.advance_to(loaded.now_usec + 3_600_000_000)
	_check(trip.trips_done == 1, "Fahrt geht nach dem Umrechnen nicht zu Ende")

	print("Echter Spielstand von Version 3 fährt weiter")
	loaded = ModuleRegistry.create_simulation(9)
	_check(SaveFile.read("res://tests/spielstand-v3.json", loaded, 1000.0) == SaveFile.Result.OK, "Laden fehlgeschlagen")
	trip = loaded.get_module(&"trip")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/spielstand-v3.json"))
	_check(loaded.buttons == int(saved["buttons"]) and trip.phase == TripSim.Phase.AT_STOP and trip.stop_index == 6, "Fahrt ging verloren")
	_check(trip.route == &"grand" and trip.guests.size() == saved["modules"]["trip"]["guests"].size(), "Gäste gingen verloren")
	_check(UpgradeSim.level_of(loaded, &"seats") == 1 and trip.spots(loaded) == 2, "Ausbau stimmt nicht")
	loaded.advance_to(loaded.now_usec + 3_600_000_000)
	_check(trip.trips_done == 1 and loaded.submit(&"trip", &"depart"), "Fahrt geht nicht zu Ende")


	print("Spielstand von Version 3 behält laufende Freispiele")
	for left: int in [0, 5]:
		data = JSON.parse_string(_state(old))
		data["version"] = 3
		data["modules"]["slot"] = {
			"hoard": 300, "ready_usec": 5, "pressure": 44, "free_left": left, "free_stake": 50, "free_factor": 3, "free_total": 90, "rng": "7",
		}
		loaded = ModuleRegistry.create_simulation(9)
		loaded.load_state(data)
		var slot: SlotSim = loaded.get_module(&"slot")
		_check(slot.free_left == left and slot.glow.is_empty() == (left == 0), "Freispiele gehen verloren")
		_check(loaded.submit(&"slot", &"spin", {"stake": 10}) and slot.last_free == (left > 0), "Automat klemmt nach dem Umrechnen")
		_check(left > 0 or slot.last_award > 0 or slot.last_payout > 0, "übervoller Kessel zahlt nicht")


## Spielt mit Aufzieher, die Fahrten laufen von selbst.
func _alone(game_seed: int) -> Simulation:
	var simulation := _full_train(game_seed)
	_check(simulation.submit(&"upgrades", &"buy", {"id": "winder"}), "Aufzieher nicht eingestellt")
	return simulation


func _test_winder() -> void:
	print("Der Aufzieher lässt den Zug weiterfahren, auch über Nacht")
	const ROUND := TRIP_USEC + TripSim.WIND_SECONDS * 1_000_000
	var simulation := _alone(3)
	var trip: TripSim = simulation.get_module(&"trip")
	simulation.advance_to(TripSim.WIND_SECONDS * 1_000_000 - 1)
	_check(trip.phase == TripSim.Phase.WAITING, "fährt zu früh")
	simulation.advance_to(TripSim.WIND_SECONDS * 1_000_000)
	_check(trip.phase == TripSim.Phase.DRIVING, "fährt nicht von selbst")
	simulation.advance_to(10 * ROUND)
	_check(trip.trips_done == 10 and trip.phase == TripSim.Phase.WAITING, "%d statt 10 Fahrten" % trip.trips_done)

	_check(not simulation.submit(&"trip", &"auto", {"on": 1}), "auto 1 angenommen")
	_check(simulation.submit(&"trip", &"auto", {"on": false}), "Anhalten abgelehnt")
	simulation.advance_to(12 * ROUND)
	_check(trip.trips_done == 10, "fährt trotz Pause")
	_check(simulation.submit(&"trip", &"depart"), "Abfahrt von Hand geht nicht")
	simulation.advance_to(14 * ROUND)
	_check(trip.trips_done == 11 and trip.phase == TripSim.Phase.WAITING, "Pause gilt nicht nach der Fahrt")
	simulation.submit(&"trip", &"auto", {"on": true})
	simulation.advance_to(14 * ROUND + ROUND)
	_check(trip.trips_done == 12, "fährt nach der Pause nicht weiter")
	var without := _full_train(3)
	_check(not without.submit(&"trip", &"auto", {"on": true}), "auto ohne Aufzieher")

	# Eine Nacht am Stück, in Sekundenbruchteilen, und mit Speichern mittendrin: immer dasselbe.
	var night := 8 * HOUR_USEC
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var results: Array[String] = []
	for max_step: int in [0, 31_000_000, 700_000_000]:
		simulation = _alone(8)
		while simulation.now_usec < night:
			simulation.advance_to(night if max_step == 0 else mini(night, simulation.now_usec + random.randi_range(1, max_step)))
			if max_step > 100_000_000:
				var loaded := ModuleRegistry.create_simulation(99)
				loaded.load_state(JSON.parse_string(_state(simulation)))
				_check(_state(loaded) == _state(simulation), "geladen ungleich gespeichert")
				simulation = loaded
		results.append(_state(simulation))
	_check(results[0] == results[1], "Nacht hängt an der Bildrate")
	_check(results[0] == results[2], "Nacht hängt am Speichern")
	trip = simulation.get_module(&"trip")
	print("  8 Stunden: %d Fahrten, +%d Knöpfe" % [trip.trips_done, simulation.buttons - 100_000])
	_check(trip.trips_done == 23, "%d Fahrten in 8 Stunden" % trip.trips_done)

	# Auch die Spielstände von vorher finden einen, der weiterfährt.
	simulation = ModuleRegistry.create_simulation(9)
	_check(SaveFile.read("res://tests/spielstand-v6.json", simulation, 1000.0) == SaveFile.Result.OK, "Version 6 lädt nicht")
	trip = simulation.get_module(&"trip")
	_check(trip.route == &"moon" and trip.trips_done == 1 and trip.guests.size() > 3 and trip.report.seen, "Version 6 falsch umgerechnet")
	simulation.submit(&"upgrades", &"buy", {"id": "winder"})
	simulation.advance_to(simulation.now_usec + 5 * ROUND)
	_check(trip.trips_done >= 5, "Version 6 fährt nicht weiter")


func _test_plans() -> void:
	print("Strecke und Tische lassen sich unterwegs vormerken")
	var simulation := _alone(4)
	var trip: TripSim = simulation.get_module(&"trip")
	simulation.advance_to(200_000_000)
	var tables := trip.tables.duplicate()
	_check(simulation.submit(&"trip", &"route", {"id": "moon"}), "Strecke nicht vorgemerkt")
	_check(simulation.submit(&"trip", &"place", {"spot": 0, "game": "curve_roulette"}), "Tisch nicht vorgemerkt")
	_check(trip.route == &"grand" and trip.tables == tables, "Umbau während der Fahrt")
	_check(trip.next_route() == &"moon" and trip.next_tables()[0] == &"curve_roulette", "Vormerkung fehlt")
	var loaded := ModuleRegistry.create_simulation(1)
	loaded.load_state(JSON.parse_string(_state(simulation)))
	_check(_state(loaded) == _state(simulation), "Vormerkung geht beim Speichern verloren")
	simulation.submit(&"trip", &"place", {"spot": 0, "game": "slot"})
	_check(trip.planned_tables.is_empty(), "zurückgenommene Vormerkung bleibt stehen")
	simulation.submit(&"trip", &"place", {"spot": 1, "game": "curve_roulette"})
	simulation.advance_to(1_231_000_000)
	_check(trip.trips_done == 1 and trip.route == &"moon" and trip.tables[1] == &"curve_roulette" and trip.tables[0] == &"slot", "am Ziel nicht umgestellt")
	_check(trip.planned_route == &"" and trip.planned_tables.is_empty(), "Vormerkung bleibt nach dem Umstellen")


func _test_boni() -> void:
	print("Boni: Angebot, Vorgabe, Wirkung")
	var simulation := _full_train(6)
	var trip: TripSim = simulation.get_module(&"trip")
	_check(simulation.submit(&"trip", &"wish", {"id": "tips"}) and trip.wishes[0] == &"tips", "Vorgabe nicht geändert")
	_check(trip.wishes.size() == Boni.ALL.size(), "Vorgabe verliert Boni")
	_check(not simulation.submit(&"trip", &"wish", {"id": "quatsch"}), "unbekannter Bonus gewünscht")
	var offered := 0
	for i in 40:
		simulation.submit(&"trip", &"depart")
		_check(trip.boni.is_empty() and trip.offer.is_empty(), "Bonus überlebt die Fahrt")
		var end := simulation.now_usec + TRIP_USEC
		var before: Array[StringName] = []
		while simulation.now_usec < end - 5_000_000:
			simulation.advance_to(simulation.now_usec + 5_000_000)
			if not trip.offer.is_empty() and trip.offer != before:
				offered += 1
				before = trip.offer.duplicate()
				_check(before.size() == Boni.CHOICES, "%d statt 3 zur Wahl" % before.size())
				for id in before:
					_check(not trip.boni.has(id) and before.count(id) == 1, "%s doppelt" % id)
				_check(not simulation.submit(&"trip", &"bonus", {"id": "quatsch"}), "falscher Bonus genommen")
				if i % 2:
					var choice := before[2]
					_check(simulation.submit(&"trip", &"bonus", {"id": String(choice)}) and trip.boni.has(choice), "Bonus nicht genommen")
					_check(not simulation.submit(&"trip", &"bonus", {"id": String(before[0])}), "zwei Boni an einem Halt")
			elif trip.offer.is_empty() and not before.is_empty() and i % 2 == 0:
				if before.has(&"tips"):
					_check(trip.boni.has(&"tips"), "Vorgabe nicht beachtet")
				before = []
		_check(trip.boni.size() == 3, "%d Boni nach drei Angeboten" % trip.boni.size())
		simulation.advance_to(end)
	_check(offered == 120, "%d statt 120 Angebote" % offered)

	# Kein Roulette an Bord, also nützt auch keine schwere Kugel.
	var rng := RandomNumberGenerator.new()
	for i in 200:
		_check(not Boni.draw([], [&"slot"] as Array[StringName], rng).has(&"ball"), "Kugel ohne Roulettetisch")

	# Welcher sich lohnt, hängt an Strecke und Tischen.
	for entry: Array in [[&"stove", 0, &"grease", &"gramophone"], [&"moon", 4, &"ball", &"grease"], [&"moon", 0, &"gramophone", &"schnapps"]]:
		var good := _income_with(entry[0], entry[1], entry[2])
		var weak := _income_with(entry[0], entry[1], entry[3])
		print("  %s, %d x Roulette: %s %d, %s %d" % [entry[0], entry[1], entry[2], good, entry[3], weak])
		_check(good > weak * 1.05, "%s bringt %d, %s aber %d" % [entry[2], good, entry[3], weak])


## Ertrag im Schnitt, wenn dieser eine Bonus von Anfang an mitfährt und sonst keiner.
func _income_with(route: StringName, roulettes: int, bonus: StringName, trips := 150) -> int:
	var simulation := _full_train(2)
	var trip: TripSim = simulation.get_module(&"trip")
	trip.route = route
	for spot in TripSim.MAX_SPOTS:
		trip.tables[spot] = &"curve_roulette" if spot < roulettes else &"slot"
	var before := simulation.buttons
	for i in trips:
		simulation.submit(&"trip", &"depart")
		trip._take(bonus)
		var end := simulation.now_usec + TRIP_USEC
		while simulation.now_usec < end:
			simulation.advance_to(mini(end, trip.phase_end_usec))
			trip.offer.clear()
	return (simulation.buttons - before) / trips


func _test_report() -> void:
	print("Bericht zählt, was seit dem letzten Lesen war")
	var simulation := _alone(2)
	var trip: TripSim = simulation.get_module(&"trip")
	_check(not simulation.submit(&"trip", &"report_read"), "leerer Bericht gelesen")
	var before := simulation.buttons
	simulation.advance_to(6 * HOUR_USEC)
	var report := trip.report
	_check(not report.seen and report.trips == trip.trips_done and report.trips == 17, "%d Fahrten im Bericht" % report.trips)
	_check(report.income == simulation.buttons - before, "Ertrag im Bericht stimmt nicht")
	_check(report.last.size() == TripReport.SHOWN and report.last.max() <= report.best, "beste Fahrt stimmt nicht")
	_check(TripReport.total(report.boni) == 3 * report.trips and TripReport.total(report.guests) > 200, "Boni oder Gäste fehlen")
	_check(report.since_usec == TripSim.WIND_SECONDS * 1_000_000, "Beginn stimmt nicht")
	simulation.submit(&"trip", &"report_read")
	_check(trip.report == report and report.seen, "gelesener Bericht ist weg")
	simulation.advance_to(simulation.now_usec + TRIP_USEC + 60_000_000)
	_check(trip.report != report and trip.report.trips == 1, "neuer Bericht beginnt nicht von vorn")
	_check(trip.report.income == trip.last_income and trip.report.guests != report.guests, "neuer Bericht stimmt nicht")


func _test_export() -> void:
	print("Spielstand als Datei sichern und laden")
	var home := "user://test_import.json"
	var copy := "user://test_export.json"
	for old: String in [home, home + ".bak", home + ".vorher", copy]:
		DirAccess.remove_absolute(old)
	var original := _alone(7)
	original.advance_to(3 * HOUR_USEC)
	_check(SaveFile.export_to(copy, original, 5000.0) == OK, "Sichern fehlgeschlagen")
	var other := _rich(8)
	SaveFile.write(home, other, 5000.0)
	SaveFile.write(home, other, 5000.0)
	_check(SaveFile.import_from(copy, home) == SaveFile.Result.OK, "Laden fehlgeschlagen")
	var loaded := ModuleRegistry.create_simulation(1)
	_check(SaveFile.read(home, loaded, 5000.0) == SaveFile.Result.OK and _state(loaded) == _state(original), "geladenes Spiel ist ein anderes")
	var aside := ModuleRegistry.create_simulation(1)
	_check(SaveFile.read(home + ".vorher", aside, 5000.0) == SaveFile.Result.OK and _state(aside) == _state(other), "voriges Spiel ist weg")
	for bad: Array in [["{}", SaveFile.Result.BROKEN], ["Einkaufszettel", SaveFile.Result.BROKEN], [FileAccess.get_file_as_string(copy).replace('"version": %d' % Simulation.SAVE_VERSION, '"version": 999'), SaveFile.Result.TOO_NEW]]:
		_store(copy, bad[0])
		_check(SaveFile.import_from(copy, home) == bad[1], "%s nicht erkannt" % bad[0].left(20))
	_check(SaveFile.import_from("user://gibt_es_nicht.json", home) == SaveFile.Result.MISSING, "fehlende Datei nicht erkannt")
	loaded = ModuleRegistry.create_simulation(1)
	_check(SaveFile.read(home, loaded, 5000.0) == SaveFile.Result.OK and _state(loaded) == _state(original), "Fehlversuch verändert den Stand")
	for old: String in [home, home + ".bak", home + ".vorher", copy]:
		DirAccess.remove_absolute(old)


func _test_guests_and_seats() -> void:
	print("Gäste: Plätze, Geldbeutel, nie Verlust")
	var simulation := _rich()
	var trip: TripSim = simulation.get_module(&"trip")
	for i in 500:
		var before := simulation.buttons
		if i > 0:
			_check(trip.last_income >= 0, "Fahrt kostet Knöpfe")
		simulation.submit(&"trip", &"depart")
		var paid := before - simulation.buttons
		for second: int in [0, 110, 420, 800, 1200]:
			simulation.advance_to(i * TRIP_USEC + second * 1_000_000)
			_check(trip.guests.size() <= trip.seats(simulation), "mehr Gäste als Plätze")
			for guest in trip.guests:
				_check(guest.leaves_at > trip.stop_index, "Gast hätte aussteigen müssen")
		_check(simulation.buttons == before - paid + trip.last_income, "Abrechnung stimmt nicht")


## Ertrag vieler Fahrten auf einer Strecke mit so vielen Roulettetischen auf fünf Stellplätzen.
func _income(route: StringName, roulettes: int, only_fitting := false, trips := 150) -> int:
	var simulation := _full_train(2)
	var trip: TripSim = simulation.get_module(&"trip")
	trip.route = route
	trip.only_fitting = only_fitting
	for spot in TripSim.MAX_SPOTS:
		trip.tables[spot] = &"curve_roulette" if spot < roulettes else &"slot"
	var before := simulation.buttons
	_drive(simulation, trips)
	return (simulation.buttons - before) / trips


## Beide Waggons, alle Stellplätze.
func _full_train(game_seed: int) -> Simulation:
	var simulation := _rich(game_seed)
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	upgrades.levels[&"wagon"] = 1
	upgrades.levels[&"spots"] = 2
	(simulation.get_module(&"trip") as TripSim).unlocked = true
	return simulation


## Der Kern von Paket 4: Was am meisten bringt, hängt an der Strecke.
func _test_route_decides_the_tables() -> void:
	print("Die Strecke entscheidet, welche Tische sich lohnen")
	for entry: Array in [[&"stove", 0, 3], [&"grand", 2, 5], [&"moon", 4, 0]]:
		var fitting := _income(entry[0], entry[1])
		var wrong := _income(entry[0], entry[2])
		print("  %s: passend %d, unpassend %d Knöpfe je Fahrt" % [entry[0], fitting, wrong])
		_check(fitting > wrong * 1.3, "%s: passend %d, unpassend %d" % [entry[0], fitting, wrong])


func _test_spots_and_boarding() -> void:
	print("Stellplätze, Strecke und Einstiegsregel")
	var simulation := _rich()
	var trip: TripSim = simulation.get_module(&"trip")
	_check(not simulation.submit(&"trip", &"route", {"id": "moon"}), "Strecke vor der ersten Abfahrt gewählt")
	trip.unlocked = true
	_check(trip.seats(simulation) == 6, "%d Plätze am Anfang" % trip.seats(simulation))
	var before := _state(simulation)
	for bad: Dictionary in [{}, {"spot": 0, "game": "curve_roulette"}, {"spot": 2, "game": "slot"}, {"spot": -1, "game": "slot"}, {"spot": 0.0, "game": "slot"}, {"spot": 0, "game": "quatsch"}]:
		_check(not simulation.submit(&"trip", &"place", bad), "%s angenommen" % bad)
	for bad: Variant in ["nirgends", null, 3]:
		_check(not simulation.submit(&"trip", &"route", {"id": bad}), "Strecke %s angenommen" % bad)
	_check(not simulation.submit(&"trip", &"rule", {"only_fitting": 1}), "Regel 1 angenommen")
	_check(_state(simulation) == before, "abgelehnter Befehl ändert den Stand")

	simulation = _full_train(4)
	trip = simulation.get_module(&"trip")
	_check(trip.seats(simulation) == 15, "%d Plätze im vollen Zug" % trip.seats(simulation))
	_check(simulation.submit(&"trip", &"place", {"spot": 4, "game": "curve_roulette"}), "Tisch nicht aufgestellt")
	_check(simulation.submit(&"trip", &"rule", {"only_fitting": true}), "Regel abgelehnt")
	var turned_away := 0
	for i in 60:
		simulation.submit(&"trip", &"route", {"id": ["stove", "grand", "moon"][i % 3]})
		simulation.submit(&"trip", &"depart")
		_check(not simulation.submit(&"trip", &"route", {"id": "moon"}), "Strecke während der Fahrt gewechselt")
		_check(not simulation.submit(&"trip", &"place", {"spot": 0, "game": "slot"}), "Umbau während der Fahrt")
		for second: int in [0, 500, 900]:
			simulation.advance_to(i * TRIP_USEC + second * 1_000_000)
			var taken := {}
			for guest in trip.guests:
				_check(guest.happy, "Gelangweilter trotz Regel an Bord")
				_check(not taken.has(guest.seat) and guest.seat < 15, "Platz %d doppelt oder zu hoch" % guest.seat)
				taken[guest.seat] = true
		simulation.advance_to((i + 1) * TRIP_USEC)
		for count: int in trip.missed.values():
			turned_away += count
		_check(trip.rush != &"" and trip.records.has(trip.route), "Andrang oder Bilanz fehlt")
	_check(turned_away > 60, "Platz ist nicht knapp, nur %d fanden keinen" % turned_away)


func _test_roulette_rules() -> void:
	print("Roulette: Felder, Einsätze, Ruck")
	_check(RouletteGame.WHEEL.size() == RouletteGame.POCKETS and range(19).all(func(n: int) -> bool: return RouletteGame.WHEEL.has(n)), "Rad unvollständig")
	for i in range(1, 18):
		_check(RouletteGame.WHEEL[i] % 2 != RouletteGame.WHEEL[i + 1] % 2, "Farben wechseln nicht bei Fach %d" % i)
	for field in RouletteGame.FIELDS:
		var hits := range(19).filter(func(n: int) -> bool: return RouletteGame.covers(field, n)).size()
		_check(hits * RouletteGame.pays(field) == 18, "Feld %d zahlt unfair: %d Fächer" % [field, hits])
	var simulation := _rich()
	var roulette: RouletteSim = simulation.get_module(&"curve_roulette")
	_check(not simulation.submit(&"curve_roulette", &"throw", {"chip": 10, "bets": [[19, 1]]}), "Wurf ohne Waggon")
	simulation = _full_train(3)
	roulette = simulation.get_module(&"curve_roulette")
	var before := _state(simulation)
	for bad: Dictionary in [{}, {"chip": 10}, {"chip": 10, "bets": []}, {"chip": 15, "bets": [[19, 1]]}, {"chip": 80, "bets": [[19, 1]]},
			{"chip": 10, "bets": [[19, 6]]}, {"chip": 10, "bets": [[26, 1]]}, {"chip": 10, "bets": [[-1, 1]]}, {"chip": 10, "bets": [[3, 0]]},
			{"chip": 10, "bets": [[3, 1], [3, 1]]}, {"chip": 10, "bets": [3]}, {"chip": 10, "bets": [[3, -1], [4, 3]]}]:
		_check(not simulation.submit(&"curve_roulette", &"throw", bad), "%s angenommen" % bad)
	_check(_state(simulation) == before, "abgelehnter Wurf ändert den Stand")
	var jerks := 0
	for i in 3000:
		simulation.advance_to(roulette.ready_usec)
		var held := simulation.buttons
		_check(simulation.submit(&"curve_roulette", &"throw", {"chip": 20, "bets": [[RouletteGame.RED, 2], [8, 1]]}), "Wurf abgelehnt")
		_check(not simulation.submit(&"curve_roulette", &"throw", {"chip": 20, "bets": [[3, 1]]}), "zweiter Wurf bei rollender Kugel")
		_check(simulation.buttons == held - 60 + roulette.last_payout, "Abrechnung stimmt nicht")
		_check(not simulation.submit(&"curve_roulette", &"jerk"), "Ruck bei rollender Kugel")
		simulation.advance_to(roulette.fall_usec)
		var gain := roulette.jerk_gain(simulation)
		held = simulation.buttons
		var full := roulette.losses == RouletteSim.JERK_FULL
		_check(simulation.submit(&"curve_roulette", &"jerk") == (gain > 0) and simulation.buttons == held + gain, "Ruck falsch abgerechnet")
		if gain > 0:
			jerks += 1
			_check(full and roulette.losses == 0, "Ruck ohne vollen Hebel")
			_check(not simulation.submit(&"curve_roulette", &"jerk"), "zweimal geruckt")
	_check(jerks > 100, "nur %d Rucke" % jerks)
	simulation.advance_to(roulette.ready_usec)
	simulation.buttons = 5
	_check(not simulation.submit(&"curve_roulette", &"throw", {"chip": 10, "bets": [[19, 2]]}), "mehr gesetzt als vorhanden")
	_check(simulation.submit(&"curve_roulette", &"throw", {"chip": 10, "bets": [[19, 1]]}) and simulation.buttons >= 5, "Blanker sitzt fest")


## Der Zug-Dreh: Im Stand und auf der Geraden fair verteilt, in der Kurve zieht es zu den
## glühenden Fächern. Wer nur setzt, verliert langsam. Wer Kurve und Fächer nutzt, gewinnt knapp.
func _test_curve_pulls_the_ball() -> void:
	print("Die Kurve zieht die Kugel")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for lean: float in [0.0, 1.0]:
		var hits := 0
		for i in 200_000:
			hits += int(RouletteGame.in_sector(RouletteGame.draw(rng, 16, lean), 16))
		var back := hits / 200_000.0 * 18.0 / RouletteGame.SECTOR
		print("  Schräglage %.0f: glühende Fächer zahlen %.1f %% zurück" % [lean, back * 100.0])
		_check(back > (1.02 if lean > 0.0 else 0.92) and back < (1.09 if lean > 0.0 else 0.97), "Rückzahlung %.3f" % back)
	var simulation := _full_train(1)
	var train: TrainSim = simulation.get_module(&"train")
	var trip: TripSim = simulation.get_module(&"trip")
	_check(train.lean_at(simulation, 60_000_000) == 0.0, "Schräglage im Stand")
	simulation.submit(&"trip", &"depart")
	var straight := 0
	var curve := 0
	var longest := 0  # so lange am Stück hat der Spieler Zeit, in der Kurve zu werfen
	var row := 0
	for second in range(20, 1190):
		simulation.advance_to(second * 1_000_000)
		if trip.phase != TripSim.Phase.DRIVING:
			continue
		var ahead := train.lean_at(simulation, simulation.now_usec + RouletteSim.ROLL_USEC)
		straight += int(ahead < 0.05)
		curve += int(ahead > 0.8)
		row = row + 1 if ahead > 0.8 else 0
		longest = maxi(longest, row)
	print("  Fahrt: %d s gerade, %d s Kurve, längste Kurve %d s" % [straight, curve, longest])
	_check(straight > 100 and curve > 200 and longest >= 5, "Gerade %d s, Kurve %d s, längste %d s" % [straight, curve, longest])
	simulation = _full_train(1)
	train = simulation.get_module(&"train")
	trip = simulation.get_module(&"trip")
	simulation.submit(&"trip", &"depart")
	var bend := 20_000_000
	while train.lean_at(simulation, bend) < 0.5 and bend < trip.phase_end_usec:
		bend += 1_000_000
	var promised := train.lean_at(simulation, bend)
	simulation.advance_to(bend)
	_check(promised >= 0.5 and absf(promised - train.lean_at(simulation, bend)) < 1e-6, "Vorhersage stimmt nicht")
	_check(train.lean_at(simulation, 5000 * 1_000_000) == 0.0, "nach der Ankunft steht der Zug")


## Der Rutsch für Gäste muss im Schnitt und in der Streuung zu Einzelrunden passen.
func _test_guest_mode_matches_single_rounds() -> void:
	print("Beide Spielmodi nutzen dieselben Quoten")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for chances: Dictionary in [SlotGame.GUESTS, RouletteGame.GUESTS, {2: 300, 3: 130, 5: 40, 12: 8}]:
		var table := PayTable.new(chances)
		var single := Vector2.ZERO  # Summe, Summe der Quadrate
		var bulk := Vector2.ZERO
		const RUNS := 6000
		const ROUNDS := 50
		for run in RUNS:
			var net := 0
			for i in ROUNDS:
				net += table.draw(rng) * 2 - 2
			single += Vector2(net, net * net)
			var quick := table.net_of_rounds(ROUNDS, 2, rng)
			bulk += Vector2(quick, quick * quick)
		single /= RUNS
		bulk /= RUNS
		var expected := ROUNDS * 2 * (table.mean - 1.0)
		var spread := ROUNDS ** 0.5 * 2 * table.deviation
		_check(absf(single.x - expected) < 1.5 and absf(bulk.x - expected) < 1.5, "Mittel %.2f / %.2f, erwartet %.2f" % [single.x, bulk.x, expected])
		for result: Vector2 in [single, bulk]:
			var measured := sqrt(result.y - result.x * result.x)
			_check(absf(measured / spread - 1.0) < 0.05, "Streuung %.2f statt %.2f" % [measured, spread])


## An jeder Stelle einer Fahrt speichern, laden, weiterspielen: kein Unterschied.
func _test_save_and_continue() -> void:
	print("Speichern und Laden ändert den Verlauf nicht")
	for second: int in [0, 1, 200, 380, 395, 900, 1200, 1300]:
		var original := _full_train(1)
		_drive(original, 2)
		original.submit(&"trip", &"depart")
		original.submit(&"slot", &"spin", {"stake": 30})
		original.submit(&"curve_roulette", &"throw", {"chip": 50, "bets": [[RouletteGame.LOW, 3]]})
		original.advance_to(original.now_usec + second * 1_000_000)
		var loaded := ModuleRegistry.create_simulation(99)
		loaded.load_state(JSON.parse_string(_state(original)))
		_check(_state(loaded) == _state(original), "geladen ungleich gespeichert bei %d s" % second)
		_check(_snapshot(loaded) == _snapshot(original), "Zug steht nach dem Laden woanders")
		for simulation: Simulation in [original, loaded]:
			simulation.advance_to(3 * TRIP_USEC + 200_000_000)
			simulation.submit(&"trip", &"route", {"id": "moon"})
			_drive(simulation, 3)
			simulation.submit(&"slot", &"spin", {"stake": 30})
			simulation.submit(&"curve_roulette", &"throw", {"chip": 50, "bets": [[RouletteGame.LOW, 3]]})
		_check(_state(loaded) == _state(original), "Verlauf weicht ab nach Laden bei %d s" % second)


func _test_save_file() -> void:
	print("Spielstand-Datei: offline, Uhr, Sicherung, Version")
	var path := "user://test_spielstand.json"
	for old: String in [path, path + ".bak", path + ".vorher"]:
		DirAccess.remove_absolute(old)
	var fresh := ModuleRegistry.create_simulation()
	_check(SaveFile.read(path, fresh, 0.0) == SaveFile.Result.MISSING, "fehlende Datei nicht erkannt")

	var original := _rich()
	original.submit(&"trip", &"depart")
	original.advance_to(100_000_000)
	_check(SaveFile.write(path, original, 1000.0) == OK, "Schreiben fehlgeschlagen")
	var offline := ModuleRegistry.create_simulation(5)
	_check(SaveFile.read(path, offline, 1000.0 + 7200.0) == SaveFile.Result.OK, "Laden fehlgeschlagen")
	var turned_back := ModuleRegistry.create_simulation(5)
	SaveFile.read(path, turned_back, 10.0)
	_check(_state(turned_back) == _state(original), "zurückgestellte Uhr ändert den Stand")
	original.advance_to(100_000_000 + 7_200_000_000)
	_check(_state(offline) == _state(original), "zwei Stunden offline ungleich zwei Stunden an")
	_check((offline.get_module(&"trip") as TripSim).trips_done == 1, "Fahrt offline nicht beendet")

	_check(SaveFile.write(path, original, 9000.0) == OK, "Überschreiben fehlgeschlagen")
	_store(path, '{"version": 5, "now_us')
	var restored := ModuleRegistry.create_simulation()
	_check(SaveFile.read(path, restored, 1000.0) == SaveFile.Result.OK and restored.now_usec == 100_000_000, "Sicherung nicht benutzt")
	SaveFile.write(path, original, 9000.0)
	SaveFile.set_aside(path)
	_check(SaveFile.read(path, fresh, 0.0) == SaveFile.Result.MISSING, "Neuanfang lädt alten Stand")
	_check(SaveFile.read(path + ".vorher", ModuleRegistry.create_simulation(), 0.0) == SaveFile.Result.OK, "alter Stand ist weg")
	_store(path, "kaputt")
	_store(path + ".bak", "[]")
	_check(SaveFile.read(path, fresh, 0.0) == SaveFile.Result.BROKEN, "kaputte Dateien nicht erkannt")
	SaveFile.write(path, original, 9000.0)
	_store(path, FileAccess.get_file_as_string(path).replace('"version": %d' % Simulation.SAVE_VERSION, '"version": %d' % (Simulation.SAVE_VERSION + 1)))
	_check(SaveFile.read(path, fresh, 0.0) == SaveFile.Result.TOO_NEW, "neuere Version nicht erkannt")
	_check(_state(fresh) == _state(ModuleRegistry.create_simulation()), "Fehlschlag verändert die Simulation")
	for old: String in [path, path + ".bak", path + ".vorher"]:
		DirAccess.remove_absolute(old)


func _store(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


## Jede Figur kann jede ihrer Gesten, setzt die Füße fest auf und rutscht beim Gehen nicht.
func _test_figures() -> void:
	for type in Figure.TRAITS:
		var figure := Figure.new(type)
		figure.still = true
		var acts: Array = Figure.TRAITS[type]["acts"].keys() + [&"cheer", &"nod", &"slump", &"snort", &"serve", &"throw"]
		for act: StringName in acts:
			_check(figure.has_method("_do_%s" % act), "Geste %s fehlt" % act)
			figure.seated = not figure.seated
			figure.perform(act)
			for i in ceili(Figure.LENGTHS[act] * 30.0) + 1:
				figure.advance(1.0 / 30.0)
			_check(not figure.is_acting(), "%s: %s endet nicht" % [type, act])
			for bone in Figures.Bone.size():
				var place := figure.joint(bone)
				_check(place.is_finite() and place.length() < 3.0, "%s: Gelenk %d fliegt weg bei %s" % [type, bone, act])
		_check(Figure._acting.is_empty(), "%s blockiert die Gesten der anderen" % type)

		# Was sie gekauft haben, bleibt bei jeder Geste dazu und beim Gehen in der Hand.
		for item: StringName in Figure.CARRY_ACTS:
			figure.carry = item
			for act: StringName in Figure.CARRY_ACTS[item]:
				_check(figure.has_method("_do_%s" % act), "Geste %s fehlt" % act)
				figure.perform(act)
				for i in ceili(Figure.LENGTHS[act] * 30.0) + 1:
					figure.advance(1.0 / 30.0)
				_check(not figure.is_acting(), "%s: %s mit %s endet nicht" % [type, act, item])
		figure.carry = &""

		# Beim Anfahren kippt der Kopf nach hinten, beim Bremsen nach vorn.
		figure.seated = false
		figure.heading = 90.0
		var heads: Array[float] = []
		for push: float in [-1.0, 1.0]:
			Figure.ride = Vector2(push, 0.0)
			var middle := 0.0
			for i in 240:
				figure.advance(1.0 / 30.0)
				if i >= 90:
					middle += (figure.transform * figure.joint(Figures.Bone.HEAD)).x / 150.0
			heads.append(middle)
		Figure.ride = Vector2.ZERO
		_check(heads[1] > heads[0] + 0.05, "%s spürt das Anfahren nicht: %s" % [type, heads])

		figure.seated = false
		figure.heading = 90.0
		var slipped := 0.0
		var lowest := 1.0
		var before: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		for i in 240:
			figure.position.x += 1.9 / 60.0
			figure.advance(1.0 / 60.0)
			var feet: Array[Vector3] = []
			for side in 2:
				feet.append(figure.transform * figure.joint(Figures.Bone.FOOT_L + side))
			var down := 0 if feet[0].y < feet[1].y else 1
			if i > 120:
				slipped += absf(feet[down].x - before[down].x)
				lowest = minf(lowest, feet[down].y)
			before = feet
		_check(slipped < 0.25 * 1.9 * 2.0, "%s rutscht beim Gehen: %.2f" % [type, slipped])
		_check(lowest > 0.05, "%s versinkt im Boden: %.2f" % [type, lowest])
		figure.free()


## Ohne Aufzieher endet jede Fahrt im Wartezustand. Gemessen wird darum der
## spätere Dauerbetrieb: 30 Tage Fahrt an Fahrt mit 18 Halten je Fahrt, also rund 39000 Halte.
## Ziel aus dem Konzept: unter 0,2 s auf dem PC des Spielers, dort noch nicht gemessen. Die
## Grenzen hier sollen nur Ausreißer melden und lassen langsamen Prüfrechnern Luft.
## Niemand verdreht den Hals, und Kopf und Hände springen nie von Bild zu Bild.
func _test_necks() -> void:
	print("Hälse und Hände")
	for type in Figure.TRAITS:
		var figure := Figure.new(type)
		figure.seated = true
		figure.focus = Vector3(0, 1.2, 0.8)
		figure.ledge = Vector2(0.44, 0.8)
		figure.settle()
		var limit := rad_to_deg(Figure.OWL_NECK if type == &"owl" else Figure.NECK.y) + 2.0
		var widest := 0.0
		var fastest := 0.0
		var before := figure.joint(Figures.Bone.HAND_L)
		for i in 60 * 40:
			# Von allen Seiten passiert etwas, auch genau im Rücken.
			if i % 240 == 60:
				figure.stare(Vector3(3, 1.5, 0).rotated(Vector3.UP, i * 0.7), 0.0, 2.0)
			if i % 500 > 380:
				figure.chat(Vector3(0.8 if i % 1000 > 500 else -0.8, 1.4, 0), i % 200 > 100)
			figure.advance(1.0 / 60.0)
			var skeleton := figure._skeleton
			var head := skeleton.get_bone_pose(Figures.Bone.HEAD).basis.z
			var chest := skeleton.get_bone_pose(Figures.Bone.CHEST).basis.z
			widest = maxf(widest, absf(rad_to_deg(angle_difference(atan2(chest.x, chest.z), atan2(head.x, head.z)))))
			var hand := figure.joint(Figures.Bone.HAND_L)
			fastest = maxf(fastest, hand.distance_to(before) * 60.0)
			before = hand
		_check(widest < limit, "%s dreht den Kopf um %.0f Grad" % [type, widest])
		_check(fastest < 4.5, "%s reißt die Hand mit %.1f m/s herum" % [type, fastest])
		figure.free()


## Jeder kommt an, weicht dem Heizer aus und geht sein eigenes Tempo.
func _test_walks() -> void:
	for kind: Variant in [GuestSpot.Kind.STAND, &"stand", "STAND"]:
		var spot := GuestSpot.from({"kind": kind, "back": true, "place": Vector3.ONE, "turn": 90.0})
		_check(spot.kind == GuestSpot.Kind.STAND and not spot.stool and spot.back and spot.place == Vector3.ONE and spot.is_free(), "Stehplatz falsch gelesen")
	print("Wege durch den Gang")
	var room := Node3D.new()
	var stoker := Figure.new(&"stoker")
	stoker.position = Vector3(3, 0, 0.95)
	room.add_child(stoker)
	var paces: Array[float] = []
	for type: StringName in [&"crow", &"pig", &"goat", &"fox", &"owl"]:
		for lane: float in [0.6, 0.95, 1.4]:
			var figure := Figure.new(type)
			figure.position = Vector3(7, 0, lane)
			figure.heading = -90.0
			figure.settle()
			room.add_child(figure)
			var walk := Walk.new(figure, [Vector3(0.5, 0, lane), Vector3(0.2, 0, -0.6)])
			var others: Array[Figure] = [stoker]
			var nearest := INF
			var seconds := 0.0
			while walk.advance(1.0 / 30.0, others, Vector2(0.45, 1.5)) and seconds < 30.0:
				figure.advance(1.0 / 30.0)
				seconds += 1.0 / 30.0
				nearest = minf(nearest, figure.position.distance_to(stoker.position))
			_check(seconds < 15.0, "%s kommt auf Spur %.2f nicht an" % [type, lane])
			_check(nearest > 0.4, "%s läuft auf Spur %.2f durch den Heizer: %.2f" % [type, lane, nearest])
			if lane == 0.6:
				paces.append(figure.cruise())
			figure.free()
	_check(paces.max() - paces.min() > 0.15, "Alle gehen gleich schnell")

	# Steht jemand genau auf einem Wegpunkt oder am Ziel, kreist man nicht endlos um ihn herum.
	for type: StringName in [&"crow", &"pig", &"goat", &"fox", &"owl"]:
		for blocked: Vector3 in [Vector3(0.6, 0, 1.15), Vector3(0.7, 0, 1.25), Vector3(5, 0, 1.15)]:
			for from: Vector3 in [Vector3(0.35, 0, -0.3), Vector3(0.9, 0, 0.0), Vector3(-1.5, 0, 0.9)]:
				stoker.position = blocked
				var figure := Figure.new(type)
				figure.position = from
				figure.settle()
				room.add_child(figure)
				var walk := Walk.new(figure, [Vector3(0.6, 0, 1.15), Vector3(5, 0, 1.15)])
				var others: Array[Figure] = [stoker]
				var seconds := 0.0
				while walk.advance(1.0 / 30.0, others, Vector2(0.45, 1.65)) and seconds < 40.0:
					figure.advance(1.0 / 30.0)
					seconds += 1.0 / 30.0
				_check(seconds < 20.0, "%s kreist um den Heizer auf %s, von %s aus" % [type, blocked, from])
				figure.free()
	room.free()


## Man sitzt zum Spiel hin, nicht zum Nachbarn.
func _test_tables_face_the_game() -> void:
	print("Plätze zeigen zum Spiel")
	for game: StringName in [&"slot", &"curve_roulette"]:
		var table := ModuleRegistry.create_table(game)
		table.build(0)
		for i in TripSim.SEATS:
			var way := table.focuses[i] - table.seats[i]
			var off := absf(rad_to_deg(angle_difference(deg_to_rad(table.turns[i]), atan2(way.x, way.z))))
			_check(off < 25.0, "%s Platz %d sitzt %.0f Grad daneben" % [game, i, off])
		table.free()


## Die Gästeautomaten zeigen genau dann drei gleiche, wenn der Gast sich freut.
func _test_guest_reels_tell_the_truth() -> void:
	print("Walzen der Gästeautomaten")
	var bank: Variant = ModuleRegistry.create_table(&"slot")
	bank.build(0)
	var strip: Array = bank.STRIP
	for i in strip.size():
		_check(strip[i] != strip[(i + 1) % strip.size()], "Auf dem Walzenband stehen zwei gleiche nebeneinander")
	var wins := 0
	for i in 600:
		var seat := i % TripSim.SEATS
		bank._draw_symbols(seat)
		var shown := []
		for reel in 3:
			_check(bank._to[seat][reel] > bank._from[seat][reel], "Eine Walze läuft rückwärts")
			shown.append(strip[posmod(-int(bank._to[seat][reel]), strip.size())])
		bank._from[seat] = bank._to[seat]
		var same: bool = shown[0] == shown[1] and shown[1] == shown[2]
		_check(same == bank._wins[seat], "Walzen zeigen %s, Gewinn ist %s" % [shown, bank._wins[seat]])
		wins += int(same)
	_check(wins > 0 and wins < 600, "Gästeautomaten gewinnen immer oder nie")
	bank.free()


## Knöpfe je Fahrt mit diesem Hausvorteil an allen Automaten und Roulettetischen.
func _income_at(route: StringName, roulettes: int, slot_edge: int, wheel_edge: int, crowded := false) -> int:
	var simulation := _full_train(3)
	var trip: TripSim = simulation.get_module(&"trip")
	trip.route = route
	for spot in TripSim.MAX_SPOTS:
		trip.tables[spot] = &"curve_roulette" if spot < roulettes else &"slot"
		trip.edges[spot] = wheel_edge if spot < roulettes else slot_edge
	var before := simulation.buttons
	for i in 150:
		trip.rush = route if crowded else &""
		_drive(simulation, 1)
	return (simulation.buttons - before) / 150


func _test_edges() -> void:
	print("Hausvorteil: Stufen, Vormerken, und Gier lohnt sich nicht immer")
	var simulation := _full_train(2)
	var trip: TripSim = simulation.get_module(&"trip")
	_check(not simulation.submit(&"trip", &"edge", {"spot": 0, "level": 2}), "Stellschraube ohne erste Rate")
	(simulation.get_module(&"debt") as DebtSim).paid = 1
	var before := _state(simulation)
	for bad: Dictionary in [{}, {"spot": 0}, {"spot": 5, "level": 1}, {"spot": -1, "level": 1}, {"spot": 0, "level": 4}, {"spot": 0, "level": -1}, {"spot": 0, "level": 1.0}]:
		_check(not simulation.submit(&"trip", &"edge", bad), "%s angenommen" % bad)
	_check(_state(simulation) == before, "abgelehnter Befehl ändert den Stand")
	_check(simulation.submit(&"trip", &"edge", {"spot": 0, "level": 3}) and trip.edges[0] == 3, "Hausvorteil nicht gestellt")
	simulation.submit(&"trip", &"depart")
	_check(not simulation.submit(&"trip", &"edge", {"spot": 0, "level": 0}), "ohne Aufzieher während der Fahrt verstellt")
	(simulation.get_module(&"upgrades") as UpgradeSim).levels[&"winder"] = 1
	_check(simulation.submit(&"trip", &"edge", {"spot": 1, "level": 0}), "Vormerken geht nicht")
	_check(trip.edges[1] == TripSim.USUAL and trip.next_edges()[1] == 0, "gilt schon unterwegs")
	simulation.advance_to(simulation.now_usec + TRIP_USEC)
	_check(trip.edges[1] == 0 and trip.edges[0] == 3 and trip.planned_edges.is_empty(), "am Ziel nicht umgestellt")

	# Voll besetzte Automaten vertragen mehr, wenn viele nachrücken. Drei Automaten auf der
	# Mondscheinrunde finden kaum Gäste, da hält Großzügigkeit die wenigen.
	var calm := [_income_at(&"stove", 0, 1, 1), _income_at(&"stove", 0, 2, 1), _income_at(&"stove", 0, 3, 1)]
	var busy := [_income_at(&"stove", 0, 1, 1, true), _income_at(&"stove", 0, 2, 1, true), _income_at(&"stove", 0, 3, 1, true)]
	var empty := [_income_at(&"moon", 3, 0, 2), _income_at(&"moon", 3, 1, 2), _income_at(&"moon", 3, 3, 2)]
	print("  Ofenrunde üblich/gesalzen/unverschämt %s, mit Andrang %s" % [calm, busy])
	print("  leere Automaten großzügig/üblich/unverschämt %s" % [empty])
	_check(calm[1] > calm[0] and calm[2] < calm[0], "ruhige Fahrt: Gier lohnt sich")
	_check(busy[2] > busy[0], "Andrang: Gier lohnt sich nicht")
	_check(empty[0] > empty[2] and empty[1] > empty[2], "leere Tische: Gier lohnt sich")


func _test_debt_and_story() -> void:
	print("Schuldschein und Kapitel")
	var simulation := _rich()
	var debt: DebtSim = simulation.get_module(&"debt")
	var story: StorySim = simulation.get_module(&"story")
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	simulation.buttons = 10_000_000
	_check(story.pending(simulation) == &"" and not simulation.submit(&"debt", &"pay"), "Schuldschein vor der ersten Fahrt")
	_drive(simulation, 1)
	_check(story.pending(simulation) == &"note", "Kapitel zum Schuldschein fehlt")
	_check(not simulation.submit(&"story", &"told", {"id": "rate_1"}), "Kapitel vor der Zeit erzählt")
	_check(simulation.submit(&"story", &"told", {"id": "note"}) and story.pending(simulation) == &"", "Kapitel kommt noch einmal")
	var before := simulation.buttons
	_check(simulation.submit(&"debt", &"pay") and simulation.buttons == before - DebtSim.RATES[0]["price"], "erste Rate falsch abgezogen")
	_check(not simulation.submit(&"debt", &"pay"), "Fundbüro ohne zweiten Waggon")
	upgrades.levels[&"wagon"] = 1
	for i in 4:
		_check(simulation.submit(&"debt", &"pay"), "Rate %d geht nicht" % (i + 2))
	_check(debt.is_free() and debt.rest() == 0 and not simulation.submit(&"debt", &"pay"), "Schein nicht erledigt")
	var seen: Array[StringName] = [&"note"]
	upgrades.levels[&"mouse"] = UpgradeSim.FULL_SHINE
	(simulation.get_module(&"luggage") as LuggageSim).pieces.assign(LuggageSim.PIECES.keys())
	while story.pending(simulation) != &"" and seen.size() < 20:
		seen.append(story.pending(simulation))
		simulation.submit(&"story", &"told", {"id": String(seen[-1])})
	_check(seen == StorySim.CHAPTERS, "Kapitel in falscher Reihenfolge: %s" % [seen])
	var texts: Dictionary = load("res://modules/story/story_view.gd").get_script_constant_map()["CHAPTERS"]
	for id in StorySim.CHAPTERS:
		_check(texts.has(id) and not texts[id].is_empty(), "Text fehlt: %s" % id)


func _test_luggage() -> void:
	print("Fundbüro: Gebote, Sammelstücke, Hinweise")
	var simulation := _full_train(6)
	var luggage: LuggageSim = simulation.get_module(&"luggage")
	var debt: DebtSim = simulation.get_module(&"debt")
	_drive(simulation, 10)
	_check(luggage.cases.is_empty(), "Koffer ohne Fundbüro")
	debt.paid = 1
	simulation.buttons = 10_000_000
	simulation.submit(&"debt", &"pay")
	_check(luggage.cases.size() == LuggageSim.FIRST_CASES, "%d Koffer am Anfang" % luggage.cases.size())
	_drive(simulation, 30)
	_check(luggage.cases.size() == LuggageSim.SHELF, "Regal nicht voll oder übervoll")
	var state := _state(simulation)
	for bad: Dictionary in [{}, {"case": 3, "level": 0}, {"case": -1, "level": 0}, {"case": 0, "level": 4}, {"case": 0.0, "level": 1}]:
		_check(not simulation.submit(&"luggage", &"bid", bad), "%s angenommen" % bad)
	_check(_state(simulation) == state, "abgelehntes Gebot ändert den Stand")
	var copy := ModuleRegistry.create_simulation(77)
	copy.load_state(JSON.parse_string(state))
	_check(_state(copy) == state, "Koffer überleben das Laden nicht")
	for one: Simulation in [simulation, copy]:
		one.submit(&"luggage", &"bid", {"case": 1, "level": 3})
	_check(_state(copy) == _state(simulation), "Auktion nach dem Laden anders")
	simulation.buttons = 10
	_check(not simulation.submit(&"luggage", &"bid", {"case": 0, "level": 0}), "Gebot ohne Knöpfe")

	debt.paid = DebtSim.RATES.size()
	var sizes := {}
	var dry := 0
	var auctions := 0
	while luggage.pieces.size() < LuggageSim.PIECES.size() and auctions < 500:
		_drive(simulation, 1)
		while not luggage.cases.is_empty():
			auctions += 1
			simulation.buttons = 10_000_000
			var level := auctions % LuggageGame.BIDS.size()
			sizes[luggage.cases[0].size] = true
			simulation.submit(&"luggage", &"bid", {"case": 0, "level": level})
			var last := luggage.last
			_check(last.won == (last.bid >= last.case.rivals.max()), "falscher Zuschlag")
			_check(simulation.buttons == 10_000_000 + (last.value - last.bid if last.won else 0), "falsch abgerechnet")
			_check(level < 3 or last.won, "höchstes Gebot verliert")
			if last.won:
				dry = 0 if last.piece != &"" else dry + 1
				_check(dry < LuggageSim.PIECE_AFTER or luggage.pieces.size() == LuggageSim.PIECES.size(), "zu lange kein Sammelstück")
	print("  alle Sammelstücke nach %d Auktionen, %d gewonnen" % [auctions, luggage.opened])
	_check(luggage.pieces.size() == LuggageSim.PIECES.size() and sizes.size() == 3, "Sammlung oder Größen unvollständig")
	_check(luggage.shelf() == LuggageSim.SHELF + LuggageSim.MORE_SHELF, "Reisezeug wirkt nicht")
	_check(is_equal_approx((simulation.get_module(&"mouse") as MouseSim).per_minute(simulation), MouseSim.PER_MINUTE * LuggageSim.RAT), "Spielzeug wirkt nicht")
	_drive(simulation, 60)
	_check(luggage.cases.size() == luggage.shelf(), "größeres Regal bleibt leer")

	# Die Hinweise müssen das beste Gebot ändern, sonst ist es keine Entscheidung.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var gains := {}
	for i in 60_000:
		var inside := LuggageGame.draw_load(rng)
		var weight := LuggageGame.draw_hint(inside, "weights", rng)
		var sound := LuggageGame.draw_hint(inside, "sounds", rng)
		var rival := maxi(LuggageGame.rival_bid(0, weight, sound, rng), LuggageGame.rival_bid(0, weight, sound, rng))
		var gain: Array = gains.get_or_add(weight * 3 + sound, [0, 0, 0, 0])
		for level in 4:
			if LuggageGame.bid(0, level) >= rival:
				gain[level] += LuggageGame.value(0, inside) - LuggageGame.bid(0, level)
	var best := {}
	for key: int in gains:
		best[gains[key].find(gains[key].max())] = true
	_check(best.has(0) and best.has(1) and best.has(2), "bestes Gebot hängt nicht an den Hinweisen: %s" % best)


func _test_version_7() -> void:
	print("Spielstand von Version 7 bekommt Schuldschein und Fundbüro")
	var old := _full_train(5)
	(old.get_module(&"upgrades") as UpgradeSim).levels[&"mouse"] = 8
	_drive(old, 2)
	old.submit(&"trip", &"depart")
	old.advance_to(old.now_usec + 300_000_000)
	var data: Dictionary = JSON.parse_string(_state(old))
	data["version"] = 7
	for id: String in ["debt", "luggage", "story"]:
		data["modules"].erase(id)
	for key: String in ["edges", "planned_edges"]:
		data["modules"]["trip"].erase(key)
	var loaded := ModuleRegistry.create_simulation(9)
	loaded.load_state(data)
	var story: StorySim = loaded.get_module(&"story")
	_check(story.told == ([&"wagon"] as Array[StringName]) and story.pending(loaded) == &"note", "Kapitel nach dem Umrechnen falsch: %s" % [story.told])
	loaded.advance_to(loaded.now_usec + TRIP_USEC)
	var trip: TripSim = loaded.get_module(&"trip")
	_check(trip.trips_done == 3 and trip.edges.size() == TripSim.MAX_SPOTS, "Fahrt geht nach dem Umrechnen nicht zu Ende")


## Ertrag je Fahrt nach Abzug des Einkaufs, aufgefüllt alle so viele Fahrten.
func _income_stocked(route: StringName, roulettes: int, mix: Array, level: int, every: int, trips := 90) -> int:
	var simulation := _full_train(3)
	simulation.buttons = 50_000_000
	var pantry: PantrySim = simulation.get_module(&"pantry")
	var trip: TripSim = simulation.get_module(&"trip")
	trip.route = route
	for spot in TripSim.MAX_SPOTS:
		trip.tables[spot] = &"curve_roulette" if spot < roulettes else &"slot"
	pantry.price_level = level
	for i in 3:
		pantry.plan[PantrySim.GOODS.keys()[i]] = mix[i]
	var before := simulation.buttons
	for i in trips:
		if every > 0 and i % every == 0:
			simulation.submit(&"pantry", &"fill")
		_drive(simulation, 1)
	return (simulation.buttons + pantry.bill(simulation, pantry.stock) - before) / trips


func _test_pantry() -> void:
	print("Vorräte: Einkauf, Zettel, Preise, leeres Regal")
	var fresh := ModuleRegistry.create_simulation(1)
	_check(not fresh.submit(&"pantry", &"fill"), "Einkauf vor der ersten Abfahrt")
	var simulation := _full_train(3)
	var trip: TripSim = simulation.get_module(&"trip")
	var pantry: PantrySim = simulation.get_module(&"pantry")
	var before := _state(simulation)
	for bad: Array in [
		[&"plan", {}], [&"plan", {"good": "gold", "change": 1}], [&"plan", {"good": "food", "change": 1}], [&"plan", {"good": "food", "change": -2}],
		[&"plan", {"good": "food", "change": -1.0}], [&"price", {"level": 3}], [&"price", {"level": -1}], [&"price", {"level": null}], [&"quatsch", {}],
	]:
		_check(not simulation.submit(&"pantry", bad[0], bad[1]), "%s angenommen" % [bad])
	_check(_state(simulation) == before, "abgelehnter Befehl ändert den Stand")

	# Wenig Geld: So weit es reicht, nie ins Minus.
	simulation.buttons = 1000
	var bill := pantry.bill(simulation, pantry.delivery(simulation))
	_check(bill > 800 and bill <= 1000 and simulation.submit(&"pantry", &"fill") and simulation.buttons == 1000 - bill, "Einkauf mit wenig Geld stimmt nicht: %d" % bill)
	simulation.buttons = 1_000_000
	simulation.submit(&"pantry", &"fill")
	_check(pantry.stock == ({&"drink": 80, &"food": 80, &"cards": 80} as Dictionary[StringName, int]), "Regal nicht voll: %s" % pantry.stock)
	_check(not simulation.submit(&"pantry", &"fill"), "volles Regal kauft weiter ein")
	# Umgeplant: Was noch steht, nimmt weiter Platz weg.
	for i in 4:
		simulation.submit(&"pantry", &"plan", {"good": "food", "change": -1})
		simulation.submit(&"pantry", &"plan", {"good": "drink", "change": 1})
	_check(pantry.plan[&"drink"] == 8 and pantry.free_shelves() == 0, "Zettel stimmt nicht")
	_check(not simulation.submit(&"pantry", &"fill"), "mehr im Regal, als hineinpasst")

	# Jeder Kauf steht am Gast, geht vom Vorrat ab und landet am Ziel in der Kasse.
	var wishes := 0
	for i in 12:
		if i % 4 == 0:
			simulation.submit(&"pantry", &"fill")
		var stock := TripReport.total(pantry.stock)
		var seen := {}
		var served := 0
		simulation.submit(&"trip", &"depart")
		while trip.phase != TripSim.Phase.WAITING:
			if trip.phase == TripSim.Phase.DRIVING:
				for guest in trip.guests:
					if guest.treat_stop == trip.stop_index and guest.treat != &"":
						served += int(guest.served)
						wishes += 1
						_check(not seen.has([guest, guest.treat_stop]), "zwei Käufe in einem Abschnitt")
						seen[[guest, guest.treat_stop]] = true
			simulation.advance_to(trip.phase_end_usec)
		_check(stock - TripReport.total(pantry.stock) == served and TripReport.total(pantry.sold) == served, "Verkauft %d, gezeigt %d" % [TripReport.total(pantry.sold), served])
		_check(pantry.stock.values().min() >= 0, "Vorrat unter null")
		_check(trip.last_income >= trip.last_sales and (trip.last_sales > 0) == (served > 0), "Verkauf fehlt in der Kasse")
	_check(wishes > 12 * 20 and wishes < 12 * 90, "%d Wünsche in zwölf Fahrten" % wishes)

	# Ein leeres Regal kostet nur den Verkauf, die Spiele laufen genau gleich.
	var tills: Array[int] = []
	for full: bool in [true, false]:
		var other := _full_train(6)
		var shelf: PantrySim = other.get_module(&"pantry")
		for good in PantrySim.GOODS:
			shelf.stock[good] = 10_000 if full else 0
		_drive(other, 30)
		tills.append(other.buttons - (other.get_module(&"trip") as TripSim).report.sales)
	_check(tills[0] == tills[1], "leeres Regal verändert die Spiele: %s" % [tills])

	# Der Zettel muss zur Strecke passen, und kein Preis ist immer der beste.
	for entry: Array in [[&"stove", 0, [5, 6, 1], [2, 1, 9]], [&"moon", 4, [5, 1, 6], [2, 9, 1]]]:
		var empty := _income_stocked(entry[0], entry[1], [0, 0, 0], 0, 0)
		var fitting := _income_stocked(entry[0], entry[1], entry[2], 0, 6)
		var wrong := _income_stocked(entry[0], entry[1], entry[3], 0, 6)
		print("  %s: leer %d, passender Zettel %d, unpassender %d Knöpfe je Fahrt" % [entry[0], empty, fitting, wrong])
		_check(fitting - empty > (wrong - empty) * 1.2 and wrong > empty, "%s: Zettel macht keinen Unterschied" % entry[0])
		_check(fitting < empty * 1.45, "%s: Vorräte sind wichtiger als die Spiele" % entry[0])
	var often: Array[int] = []
	var seldom: Array[int] = []
	for level in PantrySim.PRICES.size():
		often.append(_income_stocked(&"grand", 2, [4, 4, 4], level, 3))
		seldom.append(_income_stocked(&"grand", 2, [4, 4, 4], level, 36))
	print("  fair/gepfeffert/Halsabschneider, oft aufgefüllt %s, selten %s" % [often, seldom])
	_check(often[0] > often[1] and often[1] > often[2], "fair lohnt sich nie")
	_check(seldom[2] > seldom[0], "teuer lohnt sich nie")


func _test_version_8() -> void:
	print("Spielstand von Version 8 bekommt das Vorratsregal")
	var old := _full_train(5)
	_drive(old, 2)
	old.submit(&"trip", &"depart")
	old.advance_to(old.now_usec + 300_000_000)
	var data: Dictionary = JSON.parse_string(_state(old))
	data["version"] = 8
	data["modules"].erase("pantry")
	data["modules"]["trip"].erase("last_sales")
	for key: String in ["sales", "sold", "short"]:
		data["modules"]["trip"]["report"].erase(key)
	for guest: Array in data["modules"]["trip"]["guests"]:
		guest.resize(5)
	var loaded := ModuleRegistry.create_simulation(9)
	loaded.load_state(data)
	var trip: TripSim = loaded.get_module(&"trip")
	var aboard := trip.guests.size()
	_check(aboard > 0 and aboard == (old.get_module(&"trip") as TripSim).guests.size(), "Gäste gingen verloren")
	loaded.advance_to(loaded.now_usec + TRIP_USEC)
	_check(trip.trips_done == 3 and (loaded.get_module(&"pantry") as PantrySim).stock.size() == 3, "Fahrt geht nach dem Umrechnen nicht zu Ende")


## Die Rechner bei GitHub sind verschieden schnell, fast um das Doppelte. Darum zählt nicht die Zeit
## allein, sondern wie lang derselbe Rechner im selben Moment für diese feste Arbeit braucht.
func _yardstick() -> float:
	var started := Time.get_ticks_usec()
	var dice := RandomNumberGenerator.new()
	dice.seed = 1
	var counts := {}
	var row: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	for i in 200_000:
		var roll := dice.randi_range(0, 7)
		row[roll] += i % 7
		counts[roll] = counts.get(roll, 0) + maxi(row[roll], 1)
	return (Time.get_ticks_usec() - started) / 1000.0


func _test_offline_month_is_fast() -> void:
	for entry: Array in [["kleiner Zug", _rich(), 45.0], ["voller Zug", _full_train(1), 80.0]]:
		var simulation: Simulation = entry[1]
		# Der schnellste von acht Monaten zählt, sonst misst der Test fremde Programme mit.
		var milliseconds := INF
		var yardstick := INF
		for i in 8:
			yardstick = minf(yardstick, _yardstick())
			var started := Time.get_ticks_usec()
			_drive(simulation, 30 * 24 * 3)
			milliseconds = minf(milliseconds, (Time.get_ticks_usec() - started) / 1000.0)
		print("30 Tage Dauerfahrt, %s: %.0f ms, das %.1f-fache vom Maßstab (%.0f ms), Spielstand %d Bytes" % [entry[0], milliseconds, milliseconds / yardstick, yardstick, _state(simulation).length()])
		_check(milliseconds < entry[2] * yardstick, "30 Tage dauern %.0f ms, das %.1f-fache vom Maßstab" % [milliseconds, milliseconds / yardstick])


func _test_pacing() -> void:
	print("Bildabstände für messen.ps1")
	var pacing := Pacing.new()
	_check(pacing.summary() == "ruckler keine", "leer: %s" % pacing.summary())
	var usec := 1_000_000
	for gap: int in range(98).map(func(_i: int) -> int: return 16_000) + [50_000, 80_000, 200_000]:
		pacing.tick(usec)
		usec += gap
	pacing.tick(usec)
	_check(pacing.summary() == "ruckler median=16.0 p99=80.0 max=200.0 ueber50=2", pacing.summary())


## Jeder Klang, den der Code nennt, muss in der Datei stecken, sonst bleibt er unbemerkt still.
func _test_sounds() -> void:
	print("Klänge")
	for id: String in ["chuff", "rail_slow", "rail_fast", "platform", "reels", "ball", "fire"]:
		_check((load(Sound.FOLDER + id + ".wav") as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s läuft nicht im Kreis" % id)
	var pattern := RegEx.create_from_string("(?:Sound\\.play|Sound\\.keep|_hear|\\bplay)\\(&\"(\\w+)\"")
	var named := 0
	for path in _scripts("res://app") + _scripts("res://modules"):
		for found in pattern.search_all(FileAccess.get_file_as_string(path)):
			named += 1
			_check(ResourceLoader.exists(Sound.FOLDER + found.get_string(1) + ".wav"), "%s: Klang %s fehlt" % [path, found.get_string(1)])
	var slot := load("res://modules/slot/slot_view.gd")
	for id: StringName in slot.REEL_STOPS + slot.SWALLOWS:
		_check(ResourceLoader.exists(Sound.FOLDER + id + ".wav"), "Klang %s fehlt" % id)
	_check(named > 30, "Nur %d Klänge im Code gefunden" % named)
	var sound := Sound.new(false)
	root.add_child(sound)
	Sound.play(&"gibt_es_nicht")
	sound.set_window(WindowStates.State.SMALL)
	_check(not sound.is_audible(), "Im kleinen Fenster ist von selbst Ton an")
	sound.set_in_small(true)
	_check(sound.is_audible(), "Ton im kleinen Fenster lässt sich nicht anschalten")
	sound.set_window(WindowStates.State.MINIMIZED)
	_check(not sound.is_audible(), "Minimiert ist noch Ton an")
	sound.free()
	Sound.play(&"tick")  # ohne Knoten bleibt es still


func _scripts(folder: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gd"):
			paths.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		paths.append_array(_scripts(folder.path_join(name)))
	return paths


class Probe:
	extends SimModule
	var received := 0

	func handle(_simulation: Simulation, action: StringName, args: Dictionary) -> bool:
		if action != &"ping":
			return false
		received = args["n"]
		return true
