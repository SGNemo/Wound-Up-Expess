extends SceneTree
## Headless: godot --headless --script res://tests/run_tests.gd

const HOUR_USEC := 3_600_000_000

var _failures := 0


func _init() -> void:
	_test_position_depends_only_on_time()
	_test_position_matches_formula()
	_test_track_is_closed_and_even()
	_test_vehicles_stay_rigid_and_on_track()
	_test_commands_reach_module()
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
		var jump := ModuleRegistry.create_simulation()
		jump.advance_to(end_usec)
		var expected := _snapshot(jump)
		for fps: int in [60, 15, 4, 0]:
			var simulation := ModuleRegistry.create_simulation()
			var now := 0
			while now < end_usec:
				now += random.randi_range(1, 700_000) if fps == 0 else 1_000_000 / fps
				simulation.advance_to(mini(now, end_usec))
			_check(_snapshot(simulation) == expected, "Abweichung bei fps=%d, t=%d" % [fps, end_usec])


## Unabhängig nachgerechnet, auch nach 24 Stunden.
func _test_position_matches_formula() -> void:
	print("Position entspricht Geschwindigkeit mal Zeit")
	for usec: int in [0, 1_000_000, HOUR_USEC, 24 * HOUR_USEC]:
		var simulation := ModuleRegistry.create_simulation()
		simulation.advance_to(usec)
		var train: TrainSim = simulation.get_module(&"train")
		var driven := 1.6 * usec / 1e6
		_check(absf(train.distance - driven) < 1e-6, "Strecke bei t=%d" % usec)
		_check(train.vehicles[0].front.distance_to(TrackPath.point_at(driven)) < 1e-4, "Ort bei t=%d" % usec)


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
	var simulation := ModuleRegistry.create_simulation()
	var train: TrainSim = simulation.get_module(&"train")
	for i in 400:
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


class Probe:
	extends SimModule
	var received := 0

	func handle(action: StringName, args: Dictionary) -> bool:
		if action != &"ping":
			return false
		received = args["n"]
		return true
