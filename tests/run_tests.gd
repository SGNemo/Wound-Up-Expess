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
	_test_guests_and_seats()
	_test_favorite_game_matters()
	_test_guest_mode_matches_single_rounds()
	_test_save_and_continue()
	_test_save_file()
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
			_check(simulation.submit(&"slot", &"spin", {"stake": 2}), "Dreh abgelehnt")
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


## Schlechtestes Spiel (immer kleinster oder immer größter Einsatz): Man kommt trotzdem los.
func _test_departure_is_always_reachable() -> void:
	print("Niemand bleibt vor der ersten Abfahrt stecken")
	for game_seed in 60:
		var simulation := ModuleRegistry.create_simulation(game_seed)
		var trip: TripSim = simulation.get_module(&"trip")
		var slot: SlotSim = simulation.get_module(&"slot")
		var stake_limit := 1 if game_seed % 2 == 0 else SlotSim.MAX_STAKE
		for spin in 3000:
			if trip.can_depart(simulation):
				break
			var stake := clampi(simulation.buttons, 1, stake_limit)
			_check(simulation.submit(&"slot", &"spin", {"stake": stake}), "Dreh abgelehnt, Knöpfe %d" % simulation.buttons)
			_check(simulation.buttons >= 0, "Knöpfe im Minus")
			_check(simulation.buttons + slot.hoard == ModuleRegistry.START_BUTTONS + SlotSim.HOARD, "Knöpfe entstehen aus dem Nichts")
			simulation.advance_to(simulation.now_usec + SlotSim.SPIN_USEC)
		_check(trip.can_depart(simulation), "Startwert %d steckt fest" % game_seed)


func _test_slot_rules() -> void:
	print("Automat: Einsatzgrenze, Tempo, leer")
	var simulation := _rich()
	var slot: SlotSim = simulation.get_module(&"slot")
	var before := _state(simulation)
	for bad: Variant in [0, -5, SlotSim.MAX_STAKE + 1, 1.5, "1", null]:
		_check(not simulation.submit(&"slot", &"spin", {"stake": bad}), "Einsatz %s angenommen" % bad)
	_check(_state(simulation) == before, "abgelehnter Befehl ändert den Stand")
	_check(simulation.submit(&"slot", &"spin", {"stake": 1}), "Dreh abgelehnt")
	_check(not simulation.submit(&"slot", &"spin", {"stake": 1}), "zweiter Dreh bei laufenden Walzen")
	simulation.advance_to(SlotSim.SPIN_USEC)
	simulation.buttons = 1
	_check(not simulation.submit(&"slot", &"spin", {"stake": 2}), "mehr gesetzt als vorhanden")
	simulation.buttons = 100_000
	var full := simulation.buttons + slot.hoard
	for spin in 20_000:
		if slot.is_empty():
			break
		simulation.advance_to(slot.ready_usec)
		simulation.submit(&"slot", &"spin", {"stake": SlotSim.MAX_STAKE})
	_check(slot.hoard == 0 and simulation.buttons == full, "Automat gibt nicht genau seinen Vorrat her")
	simulation.advance_to(slot.ready_usec)
	_check(not simulation.submit(&"slot", &"spin", {"stake": 1}), "leerer Automat spielt weiter")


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
	# Alle Gäste sind Zinnsoldaten, Lieblingsspiel Automat.
	for stop in simulation.regions[&"attic"].stops:
		stop.guest_weights = {&"tin_soldier": 1}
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
	for chances: Dictionary in [SlotGame.NORMAL, SlotGame.LUCKY]:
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
		original.submit(&"slot", &"spin", {"stake": 3})
		original.advance_to(original.now_usec + second * 1_000_000)
		var loaded := ModuleRegistry.create_simulation(99)
		loaded.load_state(JSON.parse_string(_state(original)))
		_check(_state(loaded) == _state(original), "geladen ungleich gespeichert bei %d s" % second)
		_check(_snapshot(loaded) == _snapshot(original), "Zug steht nach dem Laden woanders")
		for simulation: Simulation in [original, loaded]:
			simulation.advance_to(3 * TRIP_USEC + 200_000_000)
			_drive(simulation, 3)
			simulation.submit(&"slot", &"spin", {"stake": 3})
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
	_store(path, '{"version": 1, "now_us')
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
	_store(path, FileAccess.get_file_as_string(path).replace('"version": 1', '"version": 2'))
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
