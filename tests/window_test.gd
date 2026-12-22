extends SceneTree
## Braucht einen Bildschirm: godot --script res://tests/window_test.gd
## Schaltet das echte Fenster durch alle Zustände und prüft Drosselung und Zugposition.

const State := WindowStates.State

var _failures := 0
var _main: Node3D
var _states: WindowStates


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://app/main.tscn").instantiate()
	_main.save_path = ""
	root.add_child(_main)
	await process_frame
	_states = _main.window_states
	# Gleich nach dem Anfahren messen, dann reicht das gleichmäßige Tempo bis zum Bremsen.
	_main.simulation.buttons = TripSim.FIRST_DEPARTURE_PRICE
	_main.simulation.submit(&"trip", &"depart")
	_main.skip(10.0)
	await process_frame
	await _visit("gross", State.LARGE)
	var large_rect := Rect2i(root.position, root.size)
	_press(KEY_TAB)
	await _visit("klein", State.SMALL)
	_check(root.size == WindowStates.SMALL_SIZE and root.borderless, "klein: Größe %s, rahmenlos %s" % [root.size, root.borderless])
	_check(root.always_on_top, "klein: nicht im Vordergrund")
	_press(KEY_T)
	await _wait(0.3)
	_check(not root.always_on_top, "Vordergrund nicht abgeschaltet")
	_press(KEY_M)
	await _visit("minimiert", State.MINIMIZED)
	root.mode = Window.MODE_WINDOWED
	await _visit("zurück auf klein", State.SMALL)
	_check(root.size == WindowStates.SMALL_SIZE and root.borderless, "nach Minimieren: Größe %s" % root.size)
	_press(KEY_TAB)
	await _visit("zurück auf gross", State.LARGE)
	_check(root.size == large_rect.size and not root.borderless and not root.always_on_top, "gross nicht wiederhergestellt: %s" % root.size)
	_check((root.position - large_rect.position).length() < 60, "Position gross: %s statt %s" % [root.position, large_rect.position])
	print("FEHLGESCHLAGEN: %d" % _failures if _failures else "FENSTERTEST OK")
	quit(1 if _failures else 0)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


func _visit(label: String, expected: WindowStates.State) -> void:
	await _wait(1.0)
	var frames := Engine.get_process_frames()
	var drawn := Engine.get_frames_drawn()
	var ticks: int = _main._physics_ticks
	var sim: Simulation = _main.simulation
	var sim_from := sim.now_usec
	var train: TrainSim = sim.get_module(&"train")
	var distance_from := train.distance
	var wall_from := Time.get_ticks_usec()
	await _wait(3.0)
	var seconds := (Time.get_ticks_usec() - wall_from) / 1e6
	var speed := (train.distance - distance_from) / ((sim.now_usec - sim_from) / 1e6)
	var pictures := Engine.get_frames_drawn() - drawn
	print("%-18s %5.1f Durchläufe/s %5.1f Bilder/s %5.1f Physik/s  Tempo %.4f" % [
		label, (Engine.get_process_frames() - frames) / seconds, pictures / seconds,
		(_main._physics_ticks - ticks) / seconds, speed,
	])
	_check(_states.state == expected, "%s: Zustand ist %s" % [label, WindowStates.NAMES[_states.state]])
	_check((Engine.get_process_frames() - frames) / seconds < WindowStates.MAX_FPS[expected] * 1.15 + 0.5, "%s: Schleife zu schnell" % label)
	_check(absf(speed - train.speed) < 1e-6 and train.speed > 1.0, "%s: Tempo falsch" % label)
	var lag: float = (Time.get_ticks_usec() - _main._start_usec - sim.now_usec) / 1e6
	_check(lag < 0.6, "%s: Simulation hängt %.2f s nach" % [label, lag])
	if expected == State.MINIMIZED:
		_check(pictures == 0, "minimiert: %d Bilder gezeichnet" % pictures)
	else:
		_check(pictures > 0, "%s: nichts gezeichnet" % label)
		var shown: Vector3 = _main.stage.get_node("Train")._bodies[0].position
		var middle := (train.vehicles[0].front + train.vehicles[0].rear) / 2.0
		_check(Vector2(shown.x, shown.z).distance_to(middle) < 0.001, "%s: Lok steht nicht am berechneten Ort" % label)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  Fehler: ", message)
