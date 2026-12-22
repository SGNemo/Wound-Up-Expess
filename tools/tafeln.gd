extends SceneTree
## Bilder aller Tafeln, ohne das Spiel durchzuspielen. Für Arbeit an der Oberfläche:
##   godot --script res://tools/tafeln.gd -- --bilder=ORDNER [--nur=bar,menue] [--scharf]
## Der Hintergrund ist grob gerechnet, damit es auch ohne Grafikkarte schnell geht. --scharf lässt das weg.

var _folder := ""
var _only := PackedStringArray()
var _sharp := false
var _main: Node3D
var _sim: Simulation
var _trip: TripSim
var _stage: Stage


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--bilder="):
			_folder = argument.trim_prefix("--bilder=")
		elif argument.begins_with("--nur="):
			_only = argument.trim_prefix("--nur=").split(",")
		elif argument == "--scharf":
			_sharp = true
	if _wants(["geschichte", "anfang"]):
		await _open(func() -> void: pass)
		await _wait(0.5)
		await _picture("geschichte")
		for i in 2:
			_button("Weiter").pressed.emit()
			await _wait(0.2)
		await _wait(2.0)
		await _picture("geschichte-sparschwein")
		_button("Weiter").pressed.emit()
		_button("Los geht’s").pressed.emit()
		await _wait(1.0)
		await _picture("anfang")
	if _wants(["bruchbude", "fahrt", "klein-steht"]):
		await _open(func() -> void:
			_sim.buttons = 1_400
			_sim.submit(&"trip", &"depart")
			_finish_trip())
		await _go("Sparschwein")
		await _picture("bruchbude")
		_main.window_states.toggle_small()
		await _wait(1.0)
		await _picture("klein-steht")
		_main.window_states.toggle_small()
		_sim.submit(&"trip", &"depart")
		await _wait(1.0)
		await _picture("abfahrt")
	if _wants(["luxus"]):
		await _open(func() -> void:
			_sim.buttons = 5_000_000
			_sim.submit(&"trip", &"depart")
			_finish_trip()
			for id: StringName in UpgradeSim.ALL:
				for i: int in UpgradeSim.ALL[id]["levels"]:
					_sim.submit(&"upgrades", &"buy", {"id": String(id)})
			_sim.submit(&"trip", &"auto", {"on": false})
			_sim.buttons = 48_200)
		await _go("Sparschwein")
		await _picture("luxus")
	if _wants(["schuldschein", "stellschrauben", "fundbuero"]):
		await _open(func() -> void:
			_sim.buttons = 9_000_000
			_sim.submit(&"trip", &"depart")
			_finish_trip()
			for id: String in ["wagon", "winder", "spots"]:
				_sim.submit(&"upgrades", &"buy", {"id": id})
			_sim.submit(&"trip", &"auto", {"on": false})
			for i in 2:
				_sim.submit(&"debt", &"pay")
			for i in 4:
				_sim.submit(&"trip", &"depart")
				_finish_trip()
			_sim.buttons = 48_200)
		for place: Array in [["schuldschein", "Schuldschein"], ["stellschrauben", "Tische vorn"], ["fundbuero", "Fundbüro"]]:
			if _wants([place[0]]):
				await _go(place[1])
				await _picture(place[0])
	if not _wants(["automat", "chancen", "bar", "vorrat", "vorrat-voll", "sparschwein", "tische-vorn", "tische-hinten", "roulette", "aufzieher", "bonus", "meldung", "nachtkurier", "menue", "klein", "klein-bonus"]):
		quit()
		return
	await _open(func() -> void:
		_sim.buttons = 400_000
		_sim.submit(&"trip", &"depart")
		_finish_trip()
		for id: String in ["wagon", "winder", "spots", "chips", "mouse", "mouse", "mouse", "speed", "pressure", "stake", "stake", "seats", "seats", "seats", "seats", "seats", "tickets", "tickets"]:
			_sim.submit(&"upgrades", &"buy", {"id": id})
		_sim.submit(&"trip", &"place", {"spot": 1, "game": "curve_roulette"})
		_sim.submit(&"trip", &"auto", {"on": false})
		_sim.buttons = 4_820)
	for place: Array in [["automat", "Automat"], ["bar", "Bar"], ["vorrat", "Vorräte"], ["sparschwein", "Sparschwein"], ["tische-vorn", "Tische vorn"], ["aufzieher", "Aufzieher"], ["tische-hinten", "Tische hinten"], ["roulette", "Roulette"]]:
		if _wants([place[0]]):
			await _go(place[1])
			await _picture(place[0])
	if _wants(["vorrat-voll"]):
		var purse := _sim.buttons
		_sim.buttons = 400_000
		_sim.submit(&"pantry", &"fill")
		_sim.buttons = purse
		await _go("Vorräte")
		await _picture("vorrat-voll")
	if _wants(["chancen"]):
		await _go("Automat")
		_button("Gewinnchancen").button_pressed = true
		await _wait(2.0)
		await _picture("chancen")
	if _wants(["meldung"]):
		await _go("Automat")
		_main.hud.announce("Kessel voll: 8 Freispiele!", "Gleich zieht der Kessel dein Glutzeichen")
		await _wait(0.5)
		await _picture("meldung")
	if _wants(["bonus", "fahrt", "klein", "klein-bonus"]):
		await _go("Automat")
		_sim.submit(&"trip", &"depart")
		_skip_phase()
		await _wait(2.5)
		await _picture("bonus")
		_main.window_states.toggle_small()
		await _wait(1.0)
		await _picture("klein-bonus")
		_sim.submit(&"trip", &"bonus", {"id": String(_trip.offer[0])})
		_skip_phase()
		_main.skip(20.0)
		await _wait(1.0)
		await _picture("klein")
		_main.window_states.toggle_small()
		await _wait(1.0)
		await _picture("fahrt")
	if _wants(["menue"]):
		_button("Menü").pressed.emit()
		await _wait(0.5)
		await _picture("menue")
		_button("Weiterspielen").pressed.emit()
	if _wants(["nachtkurier"]):
		_sim.submit(&"trip", &"auto", {"on": true})
		_main.skip(8 * 3600.0)
		await _wait(1.5)
		await _picture("nachtkurier")
	quit()


func _wants(names: Array) -> bool:
	return _only.is_empty() or names.any(func(name: String) -> bool: return name in _only)


## Neues Spiel, vor dem ersten Bild in den gewünschten Zustand gebracht.
func _open(prepare: Callable) -> void:
	if _main:
		_main.free()
	_main = load("res://app/main.tscn").instantiate()
	_main.save_path = ""
	_main.simulation = ModuleRegistry.create_simulation(4)
	_sim = _main.simulation
	_trip = _sim.get_module(&"trip")
	prepare.call()
	var story: StorySim = _sim.get_module(&"story")
	while story.pending(_sim) != &"":  # sonst redet das nächste Kapitel ins Bild
		_sim.submit(&"story", &"told", {"id": String(story.pending(_sim))})
	if not _sharp:
		root.scaling_3d_scale = 0.35
	root.add_child(_main)
	_stage = _main.stage
	await _wait(1.0)


func _finish_trip() -> void:
	while _trip.phase != TripSim.Phase.WAITING:
		_sim.advance_to(_trip.phase_end_usec)
	_sim.submit(&"trip", &"report_read")


func _skip_phase() -> void:
	_main.skip((_trip.phase_end_usec - _sim.now_usec) / 1e6)


func _go(title: String) -> void:
	for station in _stage.stations:
		if station.title == title:
			_stage.zoom_goal = 1.0
			_stage.walk_to(station)
			var patience := 0.0
			while (_stage.active != station or not station.panel.is_visible_in_tree()) and patience < 25.0:
				await _wait(0.25)
				patience += 0.25
	await _wait(1.5)


func _button(text: String) -> Button:
	for button: Button in root.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			return button
	push_error("Taste fehlt: %s" % text)
	return Button.new()


func _picture(name: String) -> void:
	if not _wants([name]):
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))
	print("%-24s %d Zeichenaufrufe" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
