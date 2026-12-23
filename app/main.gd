extends Node3D
## Verbindet Uhr, Simulation, Ansichten und Fensterzustand.

signal progressed(done: float)  ## Aufbau hinter dem Ladebild, 1 heißt fertig

const SAVE_INTERVAL_USEC := 5_000_000

static var _imported := false  ## diese Szene wurde nach einem Import neu geladen

var simulation := ModuleRegistry.create_simulation(randi())
## Steht noch das Ladebild davor? Solange zählen Messläufe und das Startbild nicht mit.
var loading := false
## Leer heißt: weder laden noch speichern.
var save_path := "user://spielstand.json"

var hud := Hud.new()
var stage := Stage.new(hud)
var sound: Sound

var _views: Array[ModuleView] = []
var _options: LaunchOptions
var _start_usec := 0  ## Uhrstand, zu dem die Spielzeit 0 war (nach dem Laden negativ)
var _session_start_usec := 0
var _saved_revision := 0
var _next_save_usec := 0
var _physics_ticks := 0
var _pacing := Pacing.new()

@onready var window_states: WindowStates = $WindowStates


func _ready() -> void:
	_options = LaunchOptions.parse(OS.get_cmdline_user_args())
	if _options.duration > 0.0 or _options.screenshot != "":
		save_path = ""  # Messläufe starten immer gleich und lassen den Spielstand in Ruhe
	if _options.fresh and save_path != "" and not _imported:
		SaveFile.set_aside(save_path)
	_load_game()
	if _options.riding:
		simulation.buttons += TripSim.FIRST_DEPARTURE_PRICE
		simulation.submit(&"trip", &"depart")
	sound = Sound.new(save_path != "")
	add_child(sound)
	add_child(hud)
	add_child(stage)
	if loading:
		set_process(false)  # erst rechnen und zeigen, wenn alle Ansichten stehen
		hide()
		_views = await ModuleRegistry.create_views(simulation, stage, func(done: float) -> void:
			progressed.emit(done * 0.99)
			await get_tree().process_frame)
		show()
		set_process(true)
	else:
		_views = await ModuleRegistry.create_views(simulation, stage)
	for view in _views:
		view.submitted.connect(simulation.submit)
	stage.start()
	var menu := GameMenu.new(sound)
	menu.opened.connect(func(sheet: Control) -> void:
		stage.scripted = true
		hud.show_sheet(sheet))
	menu.closed.connect(func(sheet: Control) -> void:
		stage.scripted = false
		hud.close_sheet(sheet))
	menu.small_wanted.connect(window_states.toggle_small)
	menu.quit_wanted.connect(func() -> void: get_tree().quit())
	menu.export_wanted.connect(_export)
	menu.import_wanted.connect(_import)
	hud.add_menu(menu)
	if _imported:
		_imported = false
		hud.announce("Spielstand geladen", "Der alte liegt als .vorher daneben.")
	print("renderer=%s treiber=%s grafik=%s" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(),
	])
	window_states.changed.connect(_on_state_changed)
	window_states.start(_options.state)
	_session_start_usec = Time.get_ticks_usec()
	_start_usec = _session_start_usec - simulation.now_usec
	progressed.emit(1.0)


func _process(delta: float) -> void:
	var ticks := Time.get_ticks_usec()
	simulation.advance_to(ticks - _start_usec)
	if ticks >= _next_save_usec:
		_save_game()
	if window_states.state != WindowStates.State.MINIMIZED:
		for view in _views:
			view.refresh(delta)
		stage.refresh(delta)
		hud.refresh(delta, simulation.buttons)
	if loading:
		_session_start_usec = ticks
		_physics_ticks = 0
		return
	if _options.duration > 0.0:
		_pacing.tick(ticks)
	var seconds := (ticks - _session_start_usec) / 1_000_000.0
	if _options.screenshot != "" and seconds >= LaunchOptions.SCREENSHOT_SECONDS:
		_save_screenshot(_options.screenshot)
		_options.screenshot = ""
	if _options.duration > 0.0 and seconds >= _options.duration:
		print(_pacing.summary())
		_print_summary(seconds)
		get_tree().quit()


## Spielzeit vorspulen, für Tests.
func skip(seconds: float) -> void:
	_start_usec -= int(seconds * 1e6)


func _exit_tree() -> void:
	_save_game()


func _load_game() -> void:
	if save_path == "":
		return
	match SaveFile.read(save_path, simulation, Time.get_unix_time_from_system()):
		SaveFile.Result.BROKEN:
			push_error("Spielstand ist beschädigt, die Dateien bleiben als .kaputt liegen")
			for path: String in [save_path, save_path + ".bak"]:
				if FileAccess.file_exists(path):
					DirAccess.rename_absolute(path, path + ".kaputt")
		SaveFile.Result.TOO_NEW:
			push_error("Spielstand stammt aus einer neueren Version, diese Sitzung wird nicht gespeichert")
			save_path = ""
	_saved_revision = simulation.revision


## Schreibt nur, wenn etwas passiert ist. Reine Wartezeit rechnet das Laden nach.
func _save_game() -> void:
	if save_path == "" or simulation.revision == _saved_revision:
		return
	_next_save_usec = Time.get_ticks_usec() + SAVE_INTERVAL_USEC
	var error := SaveFile.write(save_path, simulation, Time.get_unix_time_from_system())
	if error == OK:
		_saved_revision = simulation.revision
	else:
		push_error("Speichern fehlgeschlagen: %s" % error_string(error))


func _export(path: String) -> void:
	if not path.get_extension():
		path += ".json"
	var error := SaveFile.export_to(path, simulation, Time.get_unix_time_from_system())
	if error == OK:
		hud.announce("Gesichert", path.get_file())
	else:
		hud.announce("Das ging nicht", "Dorthin lässt sich nicht schreiben: %s" % error_string(error))


## Legt die Datei an die Stelle des Spielstands und fängt mit ihr neu an.
func _import(path: String) -> void:
	if save_path == "":
		return
	_save_game()
	match SaveFile.import_from(path, save_path):
		SaveFile.Result.OK:
			save_path = ""  # sonst überschreibt der alte Stand beim Verlassen den neuen
			_imported = true
			get_tree().reload_current_scene.call_deferred()
		SaveFile.Result.TOO_NEW:
			hud.announce("Zu neu", "Diese Datei stammt aus einer neueren Version des Spiels.")
		_:
			hud.announce("Das ist kein Spielstand", "Die Datei ist leer oder beschädigt. Es hat sich nichts geändert.")


func _physics_process(_delta: float) -> void:
	_physics_ticks += 1


func _on_state_changed(state: WindowStates.State) -> void:
	sound.set_window(state)
	if state != WindowStates.State.MINIMIZED:
		stage.set_small(state == WindowStates.State.SMALL)
		hud.set_small(state == WindowStates.State.SMALL)
	print("zustand=%s fenster=%s" % [WindowStates.NAMES[state], get_window().size])


func _save_screenshot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Screenshot fehlgeschlagen: %s" % error_string(error))


func _print_summary(seconds: float) -> void:
	print("ende sekunden=%.1f durchlaeufe=%d bilder=%d physik=%d strecke=%.3f" % [
		seconds, Engine.get_process_frames(), Engine.get_frames_drawn(), _physics_ticks,
		(simulation.get_module(&"train") as TrainSim).distance,
	])
