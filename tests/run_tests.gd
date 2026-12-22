extends SceneTree
## Headless: godot --headless --script res://tests/run_tests.gd

const HOUR_USEC := 3_600_000_000
const TRIP_USEC := 1_200_000_000

var _failures := 0


func _init() -> void:
	_test_position_depends_only_on_time()
	_test_train_follows_timetable()
	_test_track_is_closed_and_even()
	_test_vehicles_stay_rigid_and_on_track()
	_test_commands_reach_module()
	_test_game_depends_only_on_time()
	_test_trip_timetable()
	_test_first_departure()
	_test_departure_is_always_reachable()
	_test_slot_rules()
	_test_slot_odds()
	_test_upgrades_and_mouse()
	_test_guests_and_seats()
	_test_favorite_game_matters()
	_test_guest_mode_matches_single_rounds()
	_test_save_and_continue()
	_test_save_file()
	_test_old_save()
	_test_offline_month_is_fast()
	print("FEHLGESCHLAGEN: %d" % _failures if _failures else "ALLE TESTS OK")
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
	var simulation := _rich()
	var train: TrainSim = simulation.get_module(&"train")
	var stops := simulation.regions[&"attic"].stops
	simulation.advance_to(50_000_000)
	var waiting := train.distance
	simulation.advance_to(90_000_000)
	_check(train.distance == waiting, "Zug fährt ohne Abfahrt")
	for trip in 2:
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
			var second := step / 4.0
			var stop := 0 if second == 1200.0 else 1 if second >= 380.0 and second <= 410.0 else 2 if second >= 810.0 and second <= 840.0 else -1
			if stop >= 0:
				var off := train.vehicles[0].front.distance_to(TrackPath.point_at(stops[stop].track_position))
				_check(off < 1e-3 and train.speed < 1e-6, "Zug steht %.3f neben Halt %d bei %.2f s" % [off, stop, second])
		_check(absf(fastest / TrainSim.SPEED - 1.0) < 0.06, "Reisetempo %.3f" % fastest)


func _test_track_is_closed_and_even() -> void:
	print("Gleis ist geschlossen und gleichmäßig")
	var step := TrackPath.LENGTH / 2000.0
	for i in 2000:
		var here := TrackPath.point_at(i * step)
		var next := TrackPath.point_at((i + 1) * step)
		_check(absf(here.distance_to(next) - step) < 1e-4, "Sprung bei s=%f" % (i * step))
		_check((next - here).normalized().dot(TrackPath.direction_at((i + 0.5) * step)) > 0.9999, "Richtung bei s=%f" % (i * step))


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
		_check(absf(train.vehicles[0].rear.distance_to(train.vehicles[1].front) - TrainSim.COUPLING_DISTANCE) < 1e-3, "Kupplung gedehnt")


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


## Fahrplan von Hand: Ankunft 380 s, weiter 410 s, Ankunft 810 s, weiter 840 s, Ende 1200 s.
func _test_trip_timetable() -> void:
	print("Fahrplan stimmt")
	var simulation := _rich()
	var trip: TripSim = simulation.get_module(&"trip")
	simulation.advance_to(5_000_000)
	simulation.submit(&"trip", &"depart")
	var plan := [
		[379, TripSim.Phase.DRIVING, 0], [380, TripSim.Phase.AT_STOP, 1], [409, TripSim.Phase.AT_STOP, 1],
		[410, TripSim.Phase.DRIVING, 1], [810, TripSim.Phase.AT_STOP, 2], [840, TripSim.Phase.DRIVING, 2],
		[1199, TripSim.Phase.DRIVING, 2], [1200, TripSim.Phase.WAITING, 0],
	]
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
	simulation.buttons = 1_000_000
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
		for spin in 120_000:
			slot.hoard = SlotSim.HOARD if setup[0] else 0
			simulation.buttons = 1000
			simulation.advance_to(slot.ready_usec)
			simulation.submit(&"slot", &"spin", {"stake": 10})
			paid += 0 if slot.last_free else 10
			won += slot.last_payout
		var rate := float(won) / paid
		print("  Vorrat %s, Stufe %d: %.1f %%" % [setup[0], setup[1], rate * 100.0])
		_check(rate > setup[2] and rate < setup[3], "Rückzahlung %.3f" % rate)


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
		for second: int in [0, 380, 810, 1200]:
			simulation.advance_to(i * TRIP_USEC + second * 1_000_000)
			_check(trip.guests.size() <= trip.seats, "mehr Gäste als Plätze")
			for guest in trip.guests:
				_check(guest.purse > 0 and guest.legs_left > 0, "Gast hätte aussteigen müssen")
		_check(simulation.buttons == before - paid + trip.last_income, "Abrechnung stimmt nicht")


func _income(tables: Array[StringName], trips: int) -> int:
	var simulation := _rich()
	var trip: TripSim = simulation.get_module(&"trip")
	trip.tables = tables
	# Alle Gäste sind Krähen, Lieblingsspiel Automat.
	for stop in simulation.regions[&"attic"].stops:
		stop.guest_weights = {&"crow": 1}
	simulation.games[&"other"] = simulation.games[&"slot"]
	var before := simulation.buttons - TripSim.FIRST_DEPARTURE_PRICE
	_drive(simulation, trips)
	return simulation.buttons - before


## Gleiche Quoten, nur nicht das Lieblingsspiel: Der Unterschied kommt allein vom Verhalten.
func _test_favorite_game_matters() -> void:
	print("Passendes Spiel bringt deutlich mehr")
	var fitting := _income([&"slot"], 300)
	var wrong := _income([&"other"], 300)
	_check(fitting > wrong * 2, "passend %d, unpassend %d" % [fitting, wrong])


## Der Rutsch für Gäste muss im Schnitt und in der Streuung zu Einzelrunden passen.
func _test_guest_mode_matches_single_rounds() -> void:
	print("Beide Spielmodi nutzen dieselben Quoten")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for chances: Dictionary in [SlotGame.GUESTS, {2: 300, 3: 130, 5: 40, 12: 8}]:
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
		var original := _rich()
		_drive(original, 2)
		original.submit(&"trip", &"depart")
		original.submit(&"slot", &"spin", {"stake": 30})
		original.advance_to(original.now_usec + second * 1_000_000)
		var loaded := ModuleRegistry.create_simulation(99)
		loaded.load_state(JSON.parse_string(_state(original)))
		_check(_state(loaded) == _state(original), "geladen ungleich gespeichert bei %d s" % second)
		_check(_snapshot(loaded) == _snapshot(original), "Zug steht nach dem Laden woanders")
		for simulation: Simulation in [original, loaded]:
			simulation.advance_to(3 * TRIP_USEC + 200_000_000)
			_drive(simulation, 3)
			simulation.submit(&"slot", &"spin", {"stake": 30})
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
	_store(path, '{"version": 4, "now_us')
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
	_store(path, FileAccess.get_file_as_string(path).replace('"version": 4', '"version": 5'))
	_check(SaveFile.read(path, fresh, 0.0) == SaveFile.Result.TOO_NEW, "neuere Version nicht erkannt")
	_check(_state(fresh) == _state(ModuleRegistry.create_simulation()), "Fehlschlag verändert die Simulation")
	for old: String in [path, path + ".bak", path + ".vorher"]:
		DirAccess.remove_absolute(old)


func _store(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


## Ohne Aufzieher endet jede Fahrt im Wartezustand. Gemessen wird darum der
## spätere Dauerbetrieb: 30 Tage Fahrt an Fahrt. Ziel aus dem Konzept: unter 0,2 s.
func _test_offline_month_is_fast() -> void:
	var simulation := _rich()
	var started := Time.get_ticks_usec()
	_drive(simulation, 30 * 24 * 3)
	var milliseconds := (Time.get_ticks_usec() - started) / 1000.0
	print("30 Tage Dauerfahrt gerechnet in %.0f ms, Spielstand %d Bytes" % [milliseconds, _state(simulation).length()])
	_check(milliseconds < 200.0, "30 Tage dauern %.0f ms" % milliseconds)


class Probe:
	extends SimModule
	var received := 0

	func handle(_simulation: Simulation, action: StringName, args: Dictionary) -> bool:
		if action != &"ping":
			return false
		received = args["n"]
		return true
