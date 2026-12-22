extends SceneTree
## Spielt den Anfang mit echten Klicks und Tasten durch, von der Geschichte bis zum
## Ende der ersten Fahrt. Braucht einen Bildschirm:
##   godot --script res://tests/play_test.gd -- [--bilder=ORDNER]

var _failures := 0
var _pictures := ""
var _main: Node3D
var _sim: Simulation
var _trip: TripSim
var _slot: SlotSim


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	_pictures = arguments[0].trim_prefix("--bilder=") if arguments else ""
	if _pictures == "":
		root.size = Vector2i(640, 360)  # weniger zu zeichnen, die Klicks rechnen mit
	_main = load("res://app/main.tscn").instantiate()
	_main.save_path = ""
	_main.simulation = ModuleRegistry.create_simulation(4)
	root.add_child(_main)
	_sim = _main.simulation
	_trip = _sim.get_module(&"trip")
	_slot = _sim.get_module(&"slot")
	var stage: Stage = _main.stage

	await _wait(1.0)
	await _picture("01-aufwachen")
	_check(stage.scripted, "Geschichte läuft nicht")
	await _click_button("Weiter")
	await _click_button("Weiter")
	await _wait(2.5)
	await _picture("02-sparschwein")
	await _click_button("Weiter")
	await _wait(2.5)
	_key(KEY_SPACE, true)
	await _wait(0.8)
	_check(_slot.ready_usec == 0, "Das letzte Weiter dreht gleich den Automaten")
	_key(KEY_SPACE, false)
	_check(not stage.scripted, "Geschichte endet nicht")

	await _wait(0.6)
	_check(stage.active != null and stage.active.title == "Automat", "Schaffner nicht am Automaten")
	await _click_button("30")
	await _picture("03-automat")
	_key(KEY_SPACE, true)
	await _wait(0.5)
	_key(KEY_SPACE, false)
	_check(_slot.last_stake == 30 and _slot.ready_usec > 0, "Leertaste dreht nicht mit Einsatz 30")
	await _picture("04-walzen")
	await _wait(7.0)
	var first_spin := _slot.ready_usec
	_mouse(MOUSE_BUTTON_LEFT, _center("Drehen"), true)
	await _wait(7.0)
	_mouse(MOUSE_BUTTON_LEFT, _center("Drehen"), false)
	_check(_slot.ready_usec > first_spin + SlotSim.SPIN_USEC * 3 / 2, "Taste halten dreht nicht weiter")
	await _wait(5.6)
	var guard := 0
	while _slot.last_payout < 2 * _slot.last_stake and guard < 60:
		guard += 1
		_main.skip(7.0)
		await process_frame
		await process_frame
		if _slot.free_left == 0:
			await _click_button("Drehen")
	await _wait(3.0)
	while _sim.now_usec < _slot.ready_usec:
		await process_frame
	await _wait(0.35)
	await _picture("05-gewinn")
	_check(_main.hud.hidden_buttons == 0, "Gewinn bleibt versteckt")

	# Den Rest des Anfangs vorspulen.
	while not _trip.can_depart(_sim):
		_sim.submit(&"mouse", &"collect")
		_sim.submit(&"slot", &"spin", {"stake": 30 if _sim.buttons >= 200 else 10})
		_main.skip(7.0)
		_sim.advance_to(_sim.now_usec + 7_000_000)
	await _wait(3.5)
	await _click_button("Bar")
	await _wait(2.5)
	await _picture("05b-bar")
	var before := _sim.buttons
	await _click_button("Einsammeln")
	_check(_sim.buttons > before, "Staubmaus liefert nichts ab")
	await _click(_card_center("mouse"))
	_check(UpgradeSim.level_of(_sim, &"mouse") == 1, "Verbesserung nicht gekauft")
	while not _trip.can_depart(_sim):
		_main.skip(60.0)
		await process_frame
		_sim.submit(&"mouse", &"collect")
	await _wait(3.0)
	print("Knöpfe %d nach %.1f Minuten" % [_sim.buttons, _sim.now_usec / 60e6])
	_check(_main.hud.visible_buttons() == _sim.buttons, "Anzeige %d statt %d" % [_main.hud.visible_buttons(), _sim.buttons])
	await _click_button("Sparschwein")
	await _wait(2.5)
	await _picture("06-schluessel")
	await _click_button("Schlüssel auslösen und losfahren")
	_check(_trip.phase == TripSim.Phase.DRIVING, "Zug fährt nicht los")
	await _wait(2.0)
	await _picture("07-abfahrt")
	await _wait(3.5)
	await _picture("08-anfahren")
	await _wait(5.0)
	await _picture("09-unterwegs")
	_scroll(MOUSE_BUTTON_WHEEL_DOWN, 4)
	await _wait(2.0)
	await _picture("10-dachboden")
	_scroll(MOUSE_BUTTON_WHEEL_UP, 2)
	await _wait(2.0)
	await _picture("11-halb")
	_scroll(MOUSE_BUTTON_WHEEL_UP, 2)
	_key(KEY_A, true)
	await _wait(1.0)
	_key(KEY_A, false)
	_check(stage.active == null, "Schaffner läuft nicht weg")

	await _skip_to(TripSim.Phase.AT_STOP)
	await _wait(1.2)
	await _picture("12-schaukelpferd")
	await _wait(3.0)
	await _picture("13-eingestiegen")
	await _skip_to(TripSim.Phase.DRIVING)
	await _skip_to(TripSim.Phase.AT_STOP)
	await _wait(1.5)
	await _picture("14-dachluke")
	await _skip_to(TripSim.Phase.DRIVING)
	_press(KEY_TAB)
	await _wait(1.5)
	await _picture("15-klein")
	_press(KEY_TAB)
	await _wait(0.5)
	await _skip_to(TripSim.Phase.WAITING)
	await _wait(1.5)
	await _picture("16-ende")
	_check(_trip.trips_done == 1, "Fahrt nicht beendet")
	await _wait(2.0)
	_check(_main.hud.visible_buttons() == _sim.buttons, "Ertrag nicht angezeigt")
	await _click_button("Sparschwein")
	await _wait(2.0)
	await _picture("17-wieder-aufziehen")
	_press(KEY_SPACE)
	await _wait(0.3)
	_check(_trip.phase == TripSim.Phase.DRIVING, "zweite Abfahrt per Leertaste geht nicht")
	print("FEHLGESCHLAGEN: %d" % _failures if _failures else "SPIELTEST OK")
	quit(1 if _failures else 0)


func _skip_to(phase: TripSim.Phase) -> void:
	_main.skip((_trip.next_event_usec - _sim.now_usec) / 1e6)
	await process_frame
	await process_frame
	_check(_trip.phase == phase, "Phase %s statt %s" % [_trip.phase, phase])


func _click_button(text: String) -> void:
	await process_frame
	await _click(_center(text))


func _card_center(id: String) -> Vector2:
	var card: Button = _main.find_children(id, "Button", true, false)[0]
	return root.get_final_transform() * card.get_global_rect().get_center()


## Mitte der sichtbaren Taste in Fensterpunkten.
func _center(text: String) -> Vector2:
	for button: Button in _main.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			_check(not button.disabled, "Taste gesperrt: %s" % text)
			return root.get_final_transform() * button.get_global_rect().get_center()
	_check(false, "Taste fehlt: %s" % text)
	return Vector2.ZERO


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		_mouse(MOUSE_BUTTON_LEFT, at, pressed)
		await process_frame
		await process_frame


func _scroll(direction: MouseButton, steps: int) -> void:
	for i in steps:
		_mouse(direction, Vector2(640, 400), true)
		_mouse(direction, Vector2(640, 400), false)


func _mouse(index: MouseButton, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.position = at
	event.global_position = at
	event.pressed = pressed
	Input.parse_input_event(event)


func _press(key: Key) -> void:
	_key(key, true)
	await process_frame
	await process_frame
	_key(key, false)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _picture(label: String) -> void:
	if _pictures == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_pictures.path_join(label + ".png"))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  Fehler: ", message)
