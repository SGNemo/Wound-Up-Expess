extends Node3D
## Schräglage: Einer fährt, die Kurven kippen das Casino, die anderen retten, was rutscht.
## Allein, zu zweit an einem PC oder zu viert übers Netz; wer fehlt, wird vom Rechner gespielt.
## Der Gastgeber rechnet (world.gd), alle zeichnen (view.gd), die Tasten gehen zum Gastgeber.
##
## Startparameter hinter "--": --bot spielt von allein, --leute=N Mannschaft, --etappe=N, --start=N
## Zufall, --bilder=ORDNER speichert alle paar Sekunden ein Bild, --dauer=SEKUNDEN beendet,
## --gastgeber wartet auf einen Freund, --bei=ADRESSE fährt mit.

const World := preload("world.gd")
const View := preload("view.gd")
const Snapshot := preload("snapshot.gd")
const Actor := preload("actor.gd")
const Bot := preload("crew_bot.gd")
const Net := preload("net.gd")
const Sounds := preload("sounds.gd")
const Overlay := preload("overlay.gd")

enum Screen { MENU, LOBBY, PLAY }

const VERSION := 3  ## Nur gleiche Versionen fahren zusammen.
const SEND_EVERY := 1.0 / 25.0
const SAVE := "user://schraeglage.json"
const BOT_NAMES: Array[String] = ["Schraube", "Niete", "Bolzen", "Mutter"]

var screen := Screen.MENU
var world: World
var view := View.new()
var state := Snapshot.new()
var net := Net.new()
var roster: Array[Dictionary] = []  ## id, name, peer (0 = Rechner)
var mine: Array[int] = []  ## meine Figuren, meist eine
var hosting := false
var online := false
var paused := false
var crew_size := 3
var player_name := "Heizer"
var best_leg := 0
var rides := 0
var problem := ""

var _sounds := Sounds.new()
var _overlay: Overlay
var _outbox: Array[Array] = []
var _send_in := 0.0
var _pads := {&"presses": [0, 0], &"calls": [0, 0]}
var _shift := [false, false]
var _vote := -1
var _numbers: Dictionary[int, Vector2i] = {}  ## je Mitspieler: zuletzt gehörte Zähler
var _auto := false
var _pictures := ""
var _picture_in := 2.0
var _picture := 0
var _quit_in := 0.0
var _wait_for_friend := false
var _start_leg := 1
var _seed := 0
var _keep := true
var _counted := false


func _ready() -> void:
	get_window().title = "Schräglage, Wound-Up Express"
	_load()
	add_child(net)
	add_child(view)
	add_child(_sounds)
	_overlay = Overlay.new()
	_overlay.main = self
	add_child(_overlay)
	add_child(Sound.new(_keep))
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _give_up("Keine Antwort. Stimmt die Adresse, und wartet dein Freund schon?"))
	multiplayer.server_disconnected.connect(func() -> void: _give_up("Die Verbindung zum Gastgeber ist weg."))
	multiplayer.peer_disconnected.connect(_on_left)
	net.address_found.connect(_overlay.show_address)
	var join_at := ""
	for word in OS.get_cmdline_user_args():
		var value := word.get_slice("=", 1)
		match word.get_slice("=", 0):
			"--bot": _auto = true
			"--leute": crew_size = clampi(value.to_int(), 1, 4)
			"--etappe": _start_leg = maxi(1, value.to_int())
			"--start": _seed = value.to_int()
			"--bilder": _pictures = word.trim_prefix("--bilder=")
			"--dauer": _quit_in = value.to_float()
			"--gastgeber": _wait_for_friend = true
			"--bei": join_at = value
	if _auto or _pictures != "" or _quit_in > 0.0:
		_keep = false
	_menu_world()
	if join_at != "":
		join(join_at)
	elif _wait_for_friend:
		host()
	elif _auto:
		play_here(1)


## ---- Ablauf ----

## Hinter dem Menü fährt der Zug mit einer Mannschaft vom Rechner.
func _menu_world() -> void:
	screen = Screen.MENU
	hosting = false
	online = false
	paused = false
	PhysicsServer3D.set_active(true)
	mine.clear()
	roster = [_entry(1, BOT_NAMES[0], 0), _entry(2, BOT_NAMES[1], 0), _entry(3, BOT_NAMES[2], 0)]
	_make_world(1, 2)
	_overlay.refresh()


func _entry(id: int, title: String, peer: int) -> Dictionary:
	return {"id": id, "name": title, "peer": peer}


func _make_world(number: int, leg: int) -> void:
	if world != null:
		world.queue_free()
	world = World.new()
	add_child(world)
	world.happened.connect(_on_happened)
	view.clear()
	_share_names()
	var crew: Array[Actor] = []
	for i in roster.size():
		var actor := Actor.new()
		actor.id = roster[i]["id"]
		actor.look = actor.id - 1
		if roster[i]["peer"] == 0 or _auto:
			actor.bot = Bot.new(world)
		crew.append(actor)
	world.begin(crew, number, leg)
	world.fill(state)
	_counted = false


## Allein (1) oder zu zweit an diesem PC (2), der Rechner füllt auf.
func play_here(humans: int) -> void:
	online = false
	hosting = true
	mine.assign(range(1, humans + 1))
	roster.clear()
	for i in humans:
		roster.append(_entry(i + 1, player_name if i == 0 else "Kumpel", 1))
	_fill_up()
	start()


func host() -> void:
	problem = ""
	if not net.host():
		problem = "Port %d ist belegt. Läuft Schräglage schon einmal?" % Net.PORT
		_overlay.refresh()
		return
	online = true
	hosting = true
	mine = [1]
	roster = [_entry(1, player_name, 1)]
	screen = Screen.LOBBY
	_overlay.refresh()


func join(address: String) -> void:
	problem = ""
	if not net.join(address):
		problem = "Das ist keine Adresse."
		_overlay.refresh()
		return
	online = true
	hosting = false
	mine.clear()
	roster.clear()
	screen = Screen.LOBBY
	_overlay.refresh()


func _fill_up() -> void:
	for id in range(1, 5):
		if roster.size() >= crew_size:
			break
		if not roster.any(func(entry: Dictionary) -> bool: return entry["id"] == id):
			roster.append(_entry(id, BOT_NAMES[id - 1], 0))


## Nur der Gastgeber: neue Fahrt mit allen, die da sind.
func start() -> void:
	if not hosting:
		return
	roster = roster.filter(func(entry: Dictionary) -> bool: return entry["peer"] != 0)
	_fill_up()
	screen = Screen.PLAY
	paused = false
	PhysicsServer3D.set_active(true)
	_pads = {&"presses": [0, 0], &"calls": [0, 0]}
	_numbers.clear()
	_vote = -1
	_make_world(_seed if _seed > 0 else randi_range(1, 9999), _start_leg)
	_send_roster()
	_overlay.refresh()


func to_menu() -> void:
	net.leave()
	_menu_world()


func _give_up(why: String) -> void:
	if screen == Screen.MENU:
		return
	to_menu()
	problem = why
	_overlay.refresh()


func toggle_pause() -> void:
	paused = not paused
	if not online:  # im Netz läuft die Fahrt für die anderen weiter
		PhysicsServer3D.set_active(not paused)
	_overlay.refresh()


func vote(which: int) -> void:
	_vote = which


## ---- Netz ----

func _on_connected() -> void:
	hello.rpc_id(1, VERSION, player_name)


@rpc("any_peer", "reliable")
func hello(version: int, title: String) -> void:
	if not hosting or not online:
		return
	var peer := multiplayer.get_remote_sender_id()
	if roster.any(func(entry: Dictionary) -> bool: return entry["peer"] == peer):
		return
	var humans := roster.filter(func(entry: Dictionary) -> bool: return entry["peer"] != 0).size()
	if version != VERSION or humans >= Net.MOST:
		refused.rpc_id(peer, "Ihr habt verschiedene Versionen. Beide einmal git pull." if version != VERSION else "Der Waggon ist voll.")
		return
	title = title.strip_edges().left(14)
	if title == "":
		title = "Freund"
	var wanted := title
	var number := 2
	while roster.any(func(entry: Dictionary) -> bool: return entry["name"] == title):
		title = "%s %d" % [wanted, number]
		number += 1
	var place: Dictionary = {}
	for entry in roster:  # fährt der Zug schon, übernimmt er einen Kollegen vom Rechner
		if entry["peer"] == 0:
			place = entry
			break
	if place.is_empty():
		var id := 1
		while roster.any(func(entry: Dictionary) -> bool: return entry["id"] == id):
			id += 1
		place = _entry(id, title, peer)
		roster.append(place)
		if screen == Screen.PLAY:
			var actor := Actor.new()
			actor.id = id
			actor.look = id - 1
			actor.place = Vector3(2.5, 0, 0.9)
			world.actors.append(actor)
	else:
		place["name"] = title
		place["peer"] = peer
		_take_over(place["id"], false)
	_numbers.erase(peer)
	_send_roster()
	_overlay.refresh()
	if _wait_for_friend:
		start()


## Eine Figur wechselt zwischen Mensch und Rechner.
func _take_over(id: int, by_bot: bool) -> void:
	if screen != Screen.PLAY:
		return
	for actor in world.crew():
		if actor.id == id:
			actor.bot = Bot.new(world) if by_bot else null
			actor.presses = 0
			actor.done_presses = 0
			actor.calls = 0
			actor.done_calls = 0
			actor.move = Vector2.ZERO
			actor.hold = false


func _on_left(peer: int) -> void:
	if not hosting:
		return
	for entry in roster.duplicate():
		if entry["peer"] == peer:
			if screen == Screen.PLAY:
				entry["peer"] = 0
				entry["name"] = BOT_NAMES[entry["id"] - 1]
				_take_over(entry["id"], true)
			else:
				roster.erase(entry)
	_numbers.erase(peer)
	_send_roster()
	_overlay.refresh()


@rpc("authority", "reliable")
func refused(why: String) -> void:
	_give_up(why.left(120))


func _send_roster() -> void:
	_share_names()
	if online:
		take_roster.rpc(roster, screen == Screen.PLAY)


@rpc("authority", "reliable")
func take_roster(list: Array, playing: bool) -> void:
	roster.assign(list)
	mine.clear()
	for entry in roster:
		if entry["peer"] == multiplayer.get_unique_id():
			mine.append(entry["id"])
	var began := playing and screen != Screen.PLAY
	screen = Screen.PLAY if playing else Screen.LOBBY
	if playing and world != null:  # was hinter dem Menü fuhr, wird nicht mehr gebraucht
		world.queue_free()
		world = null
	if began:
		view.clear()
		_pads = {&"presses": [0, 0], &"calls": [0, 0]}
	_share_names()
	_overlay.refresh()


func _share_names() -> void:
	view.names.clear()
	for entry in roster:
		view.names[entry["id"]] = entry["name"]
		if view.puppets.has(entry["id"]):
			view.puppets[entry["id"]].rename(entry["name"])


@rpc("authority", "unreliable_ordered", "call_remote", 1)
func take_state(bytes: PackedByteArray) -> void:
	var next: Variant = Snapshot.unpack(bytes)
	if next != null and screen == Screen.PLAY:
		state = next


@rpc("authority", "reliable")
func take_events(list: Array) -> void:
	for event: Array in list:
		_show(event)


@rpc("any_peer", "unreliable_ordered", "call_remote", 2)
func take_input(move: Vector2, hold: bool, presses: int, calls: int, choice: int) -> void:
	if not hosting or screen != Screen.PLAY:
		return
	var peer := multiplayer.get_remote_sender_id()
	for entry in roster:
		if entry["peer"] == peer:
			_apply(entry["id"], move, hold, presses, calls, choice)


func _apply(id: int, move: Vector2, hold: bool, presses: int, calls: int, choice: int) -> void:
	for actor in world.crew():
		if actor.id == id and actor.bot == null:
			actor.move = move.limit_length() if move.is_finite() else Vector2.ZERO
			actor.hold = hold
			var known: Vector2i = _numbers.get(id, Vector2i.ZERO)
			# Höchstens drei Drücke auf einmal, sonst hat jemand einen kaputten Zähler.
			actor.presses += clampi(presses - known.x, 0, 3)
			actor.calls += clampi(calls - known.y, 0, 1)
			_numbers[id] = Vector2i(presses, calls)
			if choice in [0, 1, 2]:
				actor.vote = choice


## ---- Jedes Bild ----

func _physics_process(delta: float) -> void:
	if world == null or paused and not online:
		return
	if hosting and screen == Screen.PLAY and not _auto:
		for i in mine.size():
			_apply(mine[i], _direction(i), _holds(i), _pads[&"presses"][i], _pads[&"calls"][i], _vote)
	world.advance(delta)
	world.fill(state)
	if screen == Screen.MENU and world.game != World.Game.RIDE:
		_make_world(randi_range(1, 9999), 2)
	if hosting and online and screen == Screen.PLAY:
		_send_in -= delta
		if _send_in <= 0.0:
			_send_in = SEND_EVERY
			take_state.rpc(state.pack())
		if not _outbox.is_empty():
			take_events.rpc(_outbox)
	_outbox.clear()


func _process(delta: float) -> void:
	if not hosting and screen == Screen.PLAY and not mine.is_empty():
		if _auto:
			_auto_input()
		else:
			take_input.rpc_id(1, _direction(0), _holds(0), _pads[&"presses"][0], _pads[&"calls"][0], _vote)
	var still := paused and not online
	view.show_state(state, 0.0001 if still else delta, not hosting and screen == Screen.PLAY, screen != Screen.PLAY)
	if screen == Screen.PLAY and not still and int(state.values[&"game"]) == World.Game.RIDE:
		_sounds.hold(state.values, state.fires.size() / 3)
	var game := int(state.values[&"game"])
	if game != World.Game.CHOOSE:
		_vote = -1
	if game == World.Game.OVER and screen == Screen.PLAY and not _counted:
		_counted = true
		rides += 1
		best_leg = maxi(best_leg, int(state.values[&"leg"]))
		_store()
	elif game == World.Game.RIDE:
		_counted = false
	_overlay.advance(delta)
	if _pictures != "":
		_picture_in -= delta
		if _picture_in <= 0.0:
			_picture_in = 3.0
			_take_picture()
	if _quit_in > 0.0:
		_quit_in -= delta
		if _quit_in <= 0.0:
			print("Schräglage beendet: Etappe %d, Kasse %d, %d Figuren, %s" % [state.values[&"leg"], state.values[&"till"], state.figures.size() / Snapshot.FIGURE, Screen.find_key(screen)])
			net.leave()
			get_tree().quit()


## Nur für Prüfläufe: Ein Mitfahrer ohne Mensch rennt hin und her und drückt E.
func _auto_input() -> void:
	var beat := Time.get_ticks_msec() / 1000.0
	take_input.rpc_id(1, Vector2(signf(sin(beat * 0.8)), 0.2), false, int(beat), 0, 0)


func _on_happened(event: Array) -> void:
	if screen == Screen.PLAY:
		_outbox.append(event)
	_show(event)


func _show(event: Array) -> void:
	if event.is_empty():
		return
	match event[0]:
		&"sound":
			if screen == Screen.PLAY:
				_sounds.play(event[1], event[2], event[3])
		&"say":
			if screen == Screen.PLAY:
				_overlay.say(event[1], event[2])
		&"paid":
			_overlay.pay(event[1])
		_:
			view.show_event(event)


## ---- Tasten ----

## Wer allein am PC sitzt, hat beide Tastenblöcke und das Gamepad für sich.
func _direction(which: int) -> Vector2:
	if paused:
		return Vector2.ZERO
	var way := Vector2.ZERO
	if which == 0:
		way += _keys(KEY_A, KEY_D, KEY_W, KEY_S)
	if which == 1 or mine.size() < 2:
		way += _keys(KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN)
		for device in Input.get_connected_joypads():
			var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
			if stick.length() > 0.25:
				way += stick
	return way.limit_length()


func _keys(left: Key, right: Key, up: Key, down: Key) -> Vector2:
	return Vector2(
		float(Input.is_physical_key_pressed(right)) - float(Input.is_physical_key_pressed(left)),
		float(Input.is_physical_key_pressed(down)) - float(Input.is_physical_key_pressed(up)))


func _holds(which: int) -> bool:
	if paused:
		return false
	var alone := mine.size() < 2
	var pad := Input.get_connected_joypads().any(func(device: int) -> bool: return Input.is_joy_button_pressed(device, JOY_BUTTON_B) or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.4)
	if which == 0:
		return _shift[0] or alone and (_shift[1] or pad)
	return _shift[1] or pad


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and screen == Screen.PLAY:
		var who := mini(1, mine.size() - 1)
		if who >= 0 and event.button_index in [JOY_BUTTON_A, JOY_BUTTON_Y] and not paused:
			_pads[&"presses" if event.button_index == JOY_BUTTON_A else &"calls"][who] += 1
		return
	if not event is InputEventKey or event.echo:
		return
	var key: Key = event.physical_keycode
	if key == KEY_SHIFT:
		_shift[1 if event.location == KEY_LOCATION_RIGHT else 0] = event.pressed
		return
	if not event.pressed:
		return
	if key == KEY_ESCAPE:
		match screen:
			Screen.PLAY: toggle_pause()
			Screen.LOBBY: to_menu()
		return
	if screen != Screen.PLAY or paused:
		return
	match int(state.values[&"game"]):
		World.Game.RIDE:
			if key in [KEY_E, KEY_SPACE]:
				_pads[&"presses"][0] += 1
			elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_KP_0]:
				_pads[&"presses"][mini(1, maxi(0, mine.size() - 1))] += 1
			elif key == KEY_Q:
				_pads[&"calls"][0] += 1
		World.Game.CHOOSE:
			if key in [KEY_1, KEY_2, KEY_3]:
				vote(key - KEY_1)
		World.Game.OVER:
			if key in [KEY_SPACE, KEY_ENTER] and hosting and _overlay.over_since > 1.2:
				start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_shift = [false, false]


## ---- Gemerktes ----

func set_name_of_mine(title: String) -> void:
	player_name = title.strip_edges().left(14)
	if player_name == "":
		player_name = "Heizer"
	_store()


func set_crew_size(count: int) -> void:
	crew_size = clampi(count, 1, 4)
	_store()


func _store() -> void:
	if not _keep:
		return
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"name": player_name, "crew": crew_size, "best": best_leg, "rides": rides}))


func _load() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if saved is Dictionary:
		player_name = str(saved.get("name", player_name)).left(14)
		crew_size = clampi(int(saved.get("crew", 3)), 1, 4)
		best_leg = int(saved.get("best", 0))
		rides = int(saved.get("rides", 0))


func _take_picture() -> void:
	await RenderingServer.frame_post_draw
	_picture += 1
	get_viewport().get_texture().get_image().save_png(_pictures.path_join("bild-%02d.png" % _picture))
