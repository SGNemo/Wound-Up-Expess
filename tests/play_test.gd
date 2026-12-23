extends SceneTree
## Spielt den Anfang mit echten Klicks und Tasten durch, von der Geschichte bis zum
## Ende der ersten Fahrt. Braucht einen Bildschirm:
##   godot --script res://tests/play_test.gd -- [--bilder=ORDNER] [--nur-waggon] [--nur-kurt] [--ohne-kurt]
## --nur-waggon springt gleich zum zweiten Waggon, --nur-kurt zum Aufzieher,
## --nur-koffer zu Schuldschein, Hausvorteil und Fundbüro.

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
	for argument in arguments:
		if argument.begins_with("--bilder="):
			_pictures = argument.trim_prefix("--bilder=")
	if _pictures == "":
		root.size = Vector2i(640, 360)  # weniger zu zeichnen, die Klicks rechnen mit
		root.scaling_3d_scale = 0.5  # der Prüfrechner hat keine Grafikkarte
	_main = load("res://app/main.tscn").instantiate()
	_main.save_path = ""
	_main.simulation = ModuleRegistry.create_simulation(4)
	_sim = _main.simulation
	_trip = _sim.get_module(&"trip")
	var only_kurt := "--nur-kurt" in arguments
	var short := only_kurt or "--nur-waggon" in arguments or "--nur-koffer" in arguments
	if short:
		_sim.buttons += TripSim.FIRST_DEPARTURE_PRICE
		_sim.submit(&"trip", &"depart")
		while _trip.phase != TripSim.Phase.WAITING:
			_sim.advance_to(_trip.phase_end_usec)
		_sim.submit(&"trip", &"report_read")
		if "--nur-koffer" not in arguments:
			_skip_story()
	root.add_child(_main)
	_slot = _sim.get_module(&"slot")
	var stage: Stage = _main.stage

	if short:
		if only_kurt:
			await _play_alone(stage)
		elif "--nur-koffer" in arguments:
			await _play_debt(stage)
		else:
			await _play_second_wagon(stage)
		_finish()
		return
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
	_check(stage.active != null and stage.active.title == "Automat", "Heizer nicht am Automaten")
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
	await _click_button("Gewinnchancen")
	await _wait(3.0)
	var boards := root.find_children("*", "SlotBoard", true, false)
	_check(boards.size() == 1 and boards[0].is_visible_in_tree() and not boards[0]._result.is_empty(), "Tafel mit den Gewinnchancen fehlt")
	await _picture("05a-gewinnchancen")
	await _click_button("Gewinnchancen")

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
	_check(_sim.buttons > before, "Ratte liefert nichts ab")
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
	await _wait(3.5)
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
	_check(stage.active == null, "Heizer läuft nicht weg")

	await _skip_to(TripSim.Phase.AT_STOP)
	await _wait(1.2)
	await _picture("12-alter-ofen")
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
	while _trip.phase != TripSim.Phase.WAITING:
		_main.skip((_trip.phase_end_usec - _sim.now_usec) / 1e6)
		await process_frame
		await process_frame
	await _wait(1.5)
	await _picture("16-ende")
	_check(_trip.trips_done == 1, "Fahrt nicht beendet")
	await _wait(2.0)
	_check(_main.hud.visible_buttons() == _sim.buttons, "Ertrag nicht angezeigt")
	await _listen(stage, "")
	_skip_story()
	await _click_button("Sparschwein")
	await _wait(2.0)
	await _picture("17-wieder-aufziehen")
	_press(KEY_SPACE)
	await _wait(0.3)
	_check(_trip.phase == TripSim.Phase.DRIVING, "zweite Abfahrt per Leertaste geht nicht")
	await _skip_to(TripSim.Phase.AT_STOP)
	await _pick_bonus()
	while _trip.phase != TripSim.Phase.WAITING:
		_main.skip((_trip.phase_end_usec - _sim.now_usec) / 1e6)
		await process_frame
		await process_frame
	await _play_second_wagon(stage)
	if "--ohne-kurt" not in arguments:
		await _play_alone(stage)
	_finish()


func _finish() -> void:
	print("Fertig nach %d Sekunden" % (Time.get_ticks_msec() / 1000))
	print("FEHLGESCHLAGEN: %d" % _failures if _failures else "SPIELTEST OK")
	quit(1 if _failures else 0)


## Zweiter Waggon: kaufen, umbauen, Strecke wählen, hinüberlaufen, in der Kurve werfen.
func _play_second_wagon(stage: Stage) -> void:
	print("Zweiter Waggon, Sekunde %d" % (Time.get_ticks_msec() / 1000))
	var wheel: RouletteSim = _sim.get_module(&"curve_roulette")
	var train: TrainSim = _sim.get_module(&"train")
	_sim.buttons += 40_000
	await _wait(4.0)
	# Nach dem Vorspulen kann die Kamera noch der letzten Abfahrt nachschauen.
	var patience := 0.0
	while not stage.is_inside() and patience < 20.0:
		await _wait(0.5)
		patience += 0.5
	await _click_button("Bar")
	await _wait(2.5)
	await _click(_card_center("wagon"))
	_check(UpgradeSim.level_of(_sim, &"wagon") == 1, "zweiter Waggon nicht gekauft")
	await _wait(2.0)
	await _picture("20-zweiter-waggon")
	await _wait(5.0)
	for i in 2:
		await _click(_card_center("spots"))
	_check(_trip.spots(_sim) == TripSim.MAX_SPOTS, "Stellplätze nicht gekauft")
	await _picture("21-bar")
	await _click_button("Tische hinten")
	await _wait(6.0)
	_check(stage.back_openness > 0.9 and stage.openness < 0.1, "zweiter Waggon nicht offen")
	await _picture("22-tische")
	var places := _buttons("Roulette").filter(func(button: Button) -> bool: return button.toggle_mode)
	await _click(_middle(places[1]))
	_check(_trip.tables[3] == &"curve_roulette", "Tisch nicht umgestellt")
	await _wait(0.5)
	await _picture("23-umgebaut")
	await _click_button("Sparschwein")
	await _wait(6.0)
	_check(stage.active != null and stage.active.title == "Sparschwein", "Heizer kommt nicht zurück")
	await _click(_middle(_main.find_children("moon", "Button", true, false)[0]))
	_check(_trip.route == &"moon", "Strecke nicht gewählt")
	await _wait(0.3)
	await _picture("24-strecke")
	await _click_button("Aufziehen und losfahren")
	_check(_trip.phase == TripSim.Phase.DRIVING, "Zug fährt mit zwei Waggons nicht los")
	await _wait(7.5)
	for button in _buttons("Roulette"):
		if not button.toggle_mode:
			await _click(_middle(button))
	await _wait(7.0)
	_check(stage.active != null and stage.active.title == "Roulette", "Heizer nicht am Roulette")
	await _picture("25-roulette")
	await _click_button("Auf Glut")
	# Bis kurz vor die nächste Kurve vorspulen, auch über Halte hinweg. Zwischen hier und
	# dem Wurf vergehen ein paar Bilder, auf langsamen Rechnern gut eine Sekunde.
	while not _curve_ahead(train):
		_main.skip(0.3)
		_sim.advance_to(_sim.now_usec + 300_000)
	await process_frame
	await _click_button("Werfen")
	_check(wheel.last_bets.size() == RouletteGame.SECTOR and wheel.last_lean > 0.8, "Wurf in der Kurve geht nicht")
	_check(_main.hud.hidden_buttons == wheel.last_payout, "Gewinn wird zu früh verraten")
	for moment: Array in [[1.8, "26-kugel-rollt"], [3.6, "27-kugel-faellt"], [5.6, "28-liegt"]]:
		while _sim.now_usec < wheel.throw_usec + moment[0] * 1e6:
			await process_frame
		await _picture(moment[1])
	_check(_main.hud.hidden_buttons == 0, "Gewinn beim Roulette bleibt versteckt")
	_key(KEY_SPACE, true)
	var guard := 0
	while wheel.jerk_gain(_sim) <= 0 and guard < 400:
		guard += 1
		_main.skip(1.4)
		await process_frame
		await process_frame
	_key(KEY_SPACE, false)
	await _wait(0.2)
	await _picture("29-ruck")
	if wheel.jerk_gain(_sim) > 0:
		await _click(_middle(_buttons("Ruck!  +%s" % Hud.number(wheel.jerk_gain(_sim)))[0]))
		_check(wheel.last_jerked, "Ruck geht nicht")
		await _wait(0.4)
		await _picture("30-geruckt")
	else:
		_check(false, "kein Ruck angeboten")
	await _skip_to(TripSim.Phase.AT_STOP)
	await _wait(6.0)
	await _click_button("Tische hinten")
	await _wait(3.0)
	await _picture("31-gaeste")
	_scroll(MOUSE_BUTTON_WHEEL_DOWN, 4)
	await _wait(2.0)
	await _picture("32-dachboden")
	_scroll(MOUSE_BUTTON_WHEEL_UP, 4)


## Liegt der Zug bei jedem Wurf in den nächsten zwei Sekunden in der Kurve?
func _curve_ahead(train: TrainSim) -> bool:
	for tenth in 21:
		if train.lean_at(_sim, _sim.now_usec + RouletteSim.ROLL_USEC + tenth * 100_000) < 0.9:
			return false
	return true


## Am Halt eine von drei Sachen mitnehmen, nicht die aus der Vorgabe.
func _pick_bonus() -> void:
	await _wait(0.5)
	_check(_trip.offer.size() == Boni.CHOICES, "kein Bonus angeboten")
	if _trip.offer.is_empty():
		return
	await _picture("18-bonus")
	var wanted := _trip.offer[0] if _trip.offer[0] != _trip.default_bonus() else _trip.offer[1]
	await _click(_bonus_center(wanted))
	_check(_trip.boni == ([wanted] as Array[StringName]), "Bonus nicht mitgenommen")


## Kurt einstellen, Zug allein fahren lassen, Bericht lesen, Spielstand sichern.
func _play_alone(stage: Stage) -> void:
	print("Aufzieher, Sekunde %d" % (Time.get_ticks_msec() / 1000))
	_scroll(MOUSE_BUTTON_WHEEL_UP, 4)
	await _run_to_end()
	_sim.buttons += 2_000
	var patience := 0.0
	while not stage.is_inside() and patience < 20.0:
		await _wait(0.5)
		patience += 0.5
	await _wait(2.0)
	await _click_button("Aufzieher")
	await _wait(6.0)
	_check(stage.active != null and stage.active.title == "Aufzieher", "Heizer nicht beim Aufzieher")
	await _picture("40-kurt")
	await _click_button("Kurt einstellen: 1.500 Knöpfe")
	_check(_trip.has_winder(_sim), "Kurt nicht eingestellt")
	await _click(_bonus_center(&"gramophone"))
	_check(_trip.wishes[0] == &"gramophone", "Vorgabe nicht geändert")
	await _wait(1.0)
	await _picture("41-eingestellt")
	var trips := _trip.trips_done
	if _trip.phase == TripSim.Phase.WAITING:
		await _skip_to(TripSim.Phase.DRIVING)
	_check(_trip.departed_usec > 0, "Kurt fährt nicht los")
	await _wait(3.0)
	await _picture("42-kurt-schlaeft")
	# Über Nacht minimiert: Der Zug fährt weiter, danach liegt die Zeitung da.
	_main.skip(8 * 3600.0)
	await _wait(1.0)
	_check(_trip.trips_done >= trips + 20, "nachts nur %d Fahrten" % (_trip.trips_done - trips))
	await _picture("43-nachtkurier")
	_check(stage.scripted and not _trip.report.seen, "Bericht kommt nicht von selbst")
	await _click_button("Weiter geht’s")
	_check(_trip.report.seen and not stage.scripted, "Bericht lässt sich nicht weglegen")
	await _click_button("Menü")
	await _picture("44-menue")
	_check(_buttons("Spielstand sichern").size() == 1 and _buttons("Spielstand laden").size() == 1, "Menü für den Spielstand fehlt")
	_check(stage.scripted, "Hinter dem Menü läuft der Heizer weiter")
	await _click_button("Weiterspielen")
	_check(not stage.scripted and _buttons("Menü").size() == 1, "Menü geht nicht zu")
	_press(KEY_ESCAPE)
	await _wait(0.3)
	_check(_buttons("Weiterspielen").size() == 1, "Esc öffnet das Menü nicht")
	_press(KEY_ESCAPE)
	await _wait(0.3)
	_check(_buttons("Weiterspielen").is_empty(), "Esc schließt das Menü nicht")
	_press(KEY_1)
	_check(await _until(func() -> bool: return stage.active != null and stage.active.title == "Automat", 15.0), "Ziffer 1 führt nicht zum Automaten")
	_main._export("user://spieltest-kopie.json")
	var copy := ModuleRegistry.create_simulation(1)
	_check(SaveFile.read("user://spieltest-kopie.json", copy, 0.0) == SaveFile.Result.OK and copy.buttons == _sim.buttons, "Kopie des Spielstands stimmt nicht")
	DirAccess.remove_absolute("user://spieltest-kopie.json")


## Ein Kapitel abwarten und durchklicken.
func _listen(stage: Stage, label: String) -> void:
	var patience := 0.0
	while not stage.scripted and patience < 25.0:
		await _wait(0.5)
		patience += 0.5
	_check(stage.scripted, "Kapitel %s kommt nicht" % label)
	await _wait(2.5)
	if label != "":
		await _picture(label)
	while stage.scripted:
		var next := _buttons("Weiter") + _buttons("Weiter geht’s")
		if next.is_empty():
			_check(false, "Kapitel ohne Taste")
			return
		await _click(_middle(next[0]))
		await _wait(0.2)


## Alle übrigen Kapitel gelten als erzählt.
func _skip_story() -> void:
	(_sim.get_module(&"story") as StorySim).told = StorySim.CHAPTERS.duplicate()


## Schuldschein, erste Rate, Hausvorteil, zweite Rate, Koffer ersteigern.
func _play_debt(stage: Stage) -> void:
	var debt: DebtSim = _sim.get_module(&"debt")
	var luggage: LuggageSim = _sim.get_module(&"luggage")
	_scroll(MOUSE_BUTTON_WHEEL_UP, 4)
	_sim.buttons = 400_000
	await _listen(stage, "50-kapitel")
	await _click_button("Schuldschein")
	await _wait(4.0)
	await _picture("51-schuldschein")
	await _click_button("Rate 1 zahlen: 2.000 Knöpfe")
	_check(debt.paid == 1, "erste Rate nicht bezahlt")
	await _listen(stage, "52-stellschrauben")
	await _wait(2.0)
	await _picture("53-hausvorteil")
	await _click(_middle(_buttons("18 %")[0]))
	_check(_trip.edges[0] == 2, "Hausvorteil nicht gestellt")
	var pantry: PantrySim = _sim.get_module(&"pantry")
	await _click_button("Vorräte")
	await _wait(4.0)
	await _picture("53b-vorraete")
	await _click(_card_center("weniger-cards"))
	await _click(_card_center("mehr-food"))
	_check(pantry.plan[&"cards"] == 3 and pantry.plan[&"food"] == 5, "Zettel nicht geändert: %s" % pantry.plan)
	await _click_button("Auffüllen: %s Knöpfe" % Hud.number(pantry.bill(_sim, pantry.missing(_sim))))
	_check(pantry.stock[&"food"] == 100 and pantry.stock[&"cards"] == 60, "Regal nicht aufgefüllt: %s" % pantry.stock)
	await _wait(0.5)
	await _picture("53c-aufgefuellt")
	(_sim.get_module(&"upgrades") as UpgradeSim).levels[&"wagon"] = 1
	(_sim.get_module(&"story") as StorySim).told.append(&"wagon")
	_sim.revision += 1
	await _wait(9.0)
	await _click_button("Schuldschein")
	await _wait(3.0)
	await _click_button("Rate 2 zahlen: 8.000 Knöpfe")
	_check(debt.paid == 2 and luggage.cases.size() == 2, "Fundbüro macht nicht auf")
	await _listen(stage, "")
	await _wait(4.0)
	_check(stage.active != null and stage.active.title == "Fundbüro", "Heizer nicht im Fundbüro")
	await _picture("54-fundbuero")
	var before := _sim.buttons
	await _click(_card_center("gebot3"))
	_check(luggage.sold == 1 and luggage.last.won, "Gebot kommt nicht an")
	_check(_main.hud.hidden_buttons == luggage.last.value, "Inhalt wird zu früh verraten")
	await _wait(2.0)
	await _picture("55-umschlaege")
	await _wait(3.5)
	_check(_main.hud.hidden_buttons == 0 and _sim.buttons == before - luggage.last.bid + luggage.last.value, "Koffer falsch abgerechnet")
	await _picture("56-offen")
	await _wait(5.0)
	# Volle Sammlung und offener Goldkoffer, fürs Auge.
	luggage.pieces.assign(LuggageSim.PIECES.keys().slice(0, 11))
	luggage._put(2)
	luggage._put(1)
	luggage.cases[1].load = 4
	_sim.revision += 1
	await _wait(0.5)
	await _click(_card_center("koffer1"))
	await _wait(1.0)
	await _picture("57-ueberseekoffer")
	await _click(_card_center("gebot3"))
	await _wait(5.5)
	await _picture("58-volltreffer")
	await _wait(5.0)
	await _click_button("Tische hinten")
	await _wait(3.0)
	await _picture("59-tische-hinten")


func _run_to_end() -> void:
	while _trip.phase != TripSim.Phase.WAITING:
		_main.skip((_trip.phase_end_usec - _sim.now_usec) / 1e6)
		await process_frame
		await process_frame


func _skip_to(phase: TripSim.Phase) -> void:
	# Langsame Rechner sind beim Warten manchmal von selbst schon dort.
	if _trip.phase != phase:
		_main.skip((_trip.phase_end_usec - _sim.now_usec) / 1e6)
	await process_frame
	await process_frame
	_check(_trip.phase == phase, "Phase %s statt %s" % [_trip.phase, phase])


func _click_button(text: String) -> void:
	await process_frame
	await _click(_center(text))


func _card_center(id: String) -> Vector2:
	var card: Button = _main.find_children(id, "Button", true, false)[0]
	return root.get_final_transform() * card.get_global_rect().get_center()


func _bonus_center(id: StringName) -> Vector2:
	for button: Button in _main.find_children("*", "Button", true, false):
		if button is BonusPanel.Card and button.id == id and button.is_visible_in_tree():
			return _middle(button)
	_check(false, "Bonus fehlt: %s" % id)
	return Vector2.ZERO


## Mitte der sichtbaren Taste in Fensterpunkten.
func _center(text: String) -> Vector2:
	var found := _buttons(text)
	_check(found.size() > 0, "Taste fehlt: %s" % text)
	if found.is_empty():
		return Vector2.ZERO
	_check(not found[0].disabled, "Taste gesperrt: %s" % text)
	return _middle(found[0])


func _middle(button: Control) -> Vector2:
	return root.get_final_transform() * button.get_global_rect().get_center()


func _buttons(text: String) -> Array[Button]:
	var found: Array[Button] = []
	for button: Button in _main.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			found.append(button)
	return found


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


## Wartet, bis etwas eingetreten ist. Für Wege, die auf einem langsamen Rechner länger dauern.
func _until(condition: Callable, seconds: float) -> bool:
	var limit := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > limit:
			return false
		await process_frame
	return true


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("  Fehler: ", message)
