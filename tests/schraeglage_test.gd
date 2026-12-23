extends SceneTree
## Prüft Schräglage ohne Bild: Tasten vom Menü bis zur nächsten Etappe, Regeln einzeln,
## und eine Fahrt übers Netz mit einem zweiten Godot.
##   godot --headless --script res://tests/schraeglage_test.gd

const Actor := preload("res://schraeglage/actor.gd")
const World := preload("res://schraeglage/world.gd")
const Snapshot := preload("res://schraeglage/snapshot.gd")
const Perks := preload("res://schraeglage/perks.gd")

var _errors := 0
var _main: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://schraeglage/main.tscn").instantiate()
	_main._keep = false
	root.add_child(_main)
	_main.crew_size = 1
	_main._seed = 7
	await _wait(0.3)
	_check(_main.screen == _main.Screen.MENU, "beginnt nicht im Menü")
	await _test_keys()
	await _test_rules()
	_test_snapshot()
	_test_sounds()
	await _test_net()
	print("Schräglage: %s" % ("alles in Ordnung" if _errors == 0 else "%d Fehler" % _errors))
	quit(1 if _errors > 0 else 0)


func _test_keys() -> void:
	_main.play_here(1)
	var world: World = _main.world
	var me := world.crew()[0]
	_check(world.crew().size() == 1 and me.bot == null, "allein ist nicht allein")
	me.place = Vector3(3.0, 0, 1.0)
	_key(KEY_D, true)
	await _wait(0.4)
	_key(KEY_D, false)
	_check(me.place.x > 3.8, "D läuft nicht nach rechts")
	me.place = World.DRIVE + Vector3(0, 0, 0.8)
	await _tap(KEY_E)
	_check(world.driver == me, "E übernimmt den Regler nicht")
	var before := world.speed
	_key(KEY_W, true)
	await _wait(0.5)
	_key(KEY_W, false)
	_check(world.speed > before + 0.15, "W gibt kein Gas")
	await _tap(KEY_E)
	_check(world.driver == null, "E gibt den Regler nicht frei")
	world.phase = World.Phase.BET
	me.place = Vector3(World.TABLE.x, 0, 1.3)
	await _tap(KEY_E)
	_check(world.phase == World.Phase.ROLLS, "E wirft die Kugel nicht")
	await _tap(KEY_ESCAPE)
	var time := world.time
	await _wait(0.2)
	_check(_main.paused and world.time == time, "Esc hält nicht an")
	await _tap(KEY_ESCAPE)
	_check(not _main.paused, "Esc geht nicht weiter")
	# Etappe geschafft: Rate zahlen, wählen, weiter
	world.till = 700
	world.time = 0.01
	await _wait(0.2)
	_check(world.game == World.Game.CHOOSE and world.till == 700 - World.RATES[0], "Rate wird nicht bezahlt")
	var wanted := world.offers[1]
	await _tap(KEY_2)
	await _wait(1.6)
	_check(world.game == World.Game.RIDE and world.leg == 2 and world.has(wanted), "Wahl kommt nicht an Bord")
	world.till = 0
	world.time = 0.01
	await _wait(1.6)
	_check(world.game == World.Game.OVER, "ohne Rate geht es weiter")
	await _tap(KEY_SPACE)
	_check(_main.world.game == World.Game.RIDE and _main.world.leg == 1, "Leertaste startet keine neue Fahrt")


func _test_rules() -> void:
	_main.play_here(2)
	var world: World = _main.world
	_check(world.crew().size() == 2 and _main.mine.size() == 2, "zu zweit sind nicht zwei da")
	_main.set_physics_process(false)
	var a := world.crew()[0]
	var b := world.crew()[1]
	world._kurt_sneezes = 1e9
	# Kollegen packen und werfen
	a.place = Vector3(4.0, 0, 1.0)
	b.place = Vector3(4.6, 0, 1.0)
	a.heading = PI / 2.0
	_press(world, a)
	_check(a.carries == b and b.carrier == a, "Kollege lässt sich nicht packen")
	_press(world, a)
	_check(b.flying and b.speed.x > 3.0, "Kollege fliegt nicht")
	_steps(world, 90)
	_check(not a.flying and a.lying <= 0.0 and a.hanging <= 0.0, "der Werfer fliegt mit")
	# Hinausfallen und gerettet werden
	b.lying = 0.0
	b.flying = false
	b.place = Vector3(World.HALF + 0.4, 0, 0.7)
	world._fall_out(b)
	_check(b.hanging > 0.0, "wer hinausfällt, hängt nicht an der Tür")
	a.lying = 0.0
	a.flying = false
	a.place = Vector3(World.HALF - 0.6, 0, 0.7)
	_press(world, a)
	_check(b.hanging <= 0.0 and absf(b.place.x) < World.HALF, "niemand zieht ihn herein")
	# Fuchs packen und zur Tür hinauswerfen
	world._thief_in = 0.0
	world.time = 60.0
	world._thieves_come(0.1)
	var fox := world.thieves()[0]
	b.place = Vector3(3.0, 0, 1.0)
	a.place = Vector3(-World.HALF + 1.0, 0, 0.7)
	fox.place = a.place + Vector3(0.5, 0, 0)
	a.heading = -PI / 2.0
	_press(world, a)
	_check(a.carries == fox, "Fuchs lässt sich nicht packen")
	_press(world, a)
	_steps(world, 60)
	_check(world.foxes == 1 and world.thieves().is_empty(), "Fuchs fliegt nicht hinaus")
	# Feuer löschen
	a.place = Vector3(2.0, 0, 1.0)
	b.place = Vector3(6.0, 0, 1.0)
	world.fires.assign([Vector3(3.4, 1.2, 0.5)])
	world.bucket = Vector2(2.0, 1.2)
	_press(world, a)
	_check(a.item == Actor.Item.BUCKET, "Eimer lässt sich nicht nehmen")
	_press(world, a)
	_check(world.fires.is_empty(), "Feuer geht nicht aus")
	_press(world, a)
	# Klavier: rennt um, wer im Weg steht, und bleibt stehen, wenn man es hält
	world.piano = true
	world.piano_x = 0.0
	world.piano_v = 4.0
	b.place = Vector3(1.6, 0, World.PIANO_Z)
	b.hold = false
	var fallen := world.fallen
	_steps(world, 30)
	_check(world.fallen > fallen, "Klavier rennt niemanden um")
	# Chips zur Kasse
	a.lying = 0.0
	a.flying = false
	a.load = 6
	a.item = Actor.Item.NONE
	a.place = Vector3(World.TILL.x, 0, World.TILL.z + 0.7)
	var till := world.till
	_steps(world, 2)
	_check(a.load == 0 and world.till >= till + 30, "Kasse nimmt nichts an")
	# Jede Verbesserung kommt höchstens einmal
	var random := RandomNumberGenerator.new()
	var mask := 0
	for i in Perks.ALL.size():
		var offer := Perks.offer(mask, random, 5)
		_check(not offer.is_empty() and offer.all(func(perk: int) -> bool: return not Perks.has(mask, perk)), "Verbesserung doppelt angeboten")
		mask |= 1 << offer[0]
	_check(Perks.offer(mask, random, 5).is_empty(), "nach allen Verbesserungen gibt es noch eine")
	_main.set_physics_process(true)
	await process_frame


## Jedes Ereignis mit Ton braucht einen Eintrag, jeder Eintrag eine Datei.
func _test_sounds() -> void:
	var heard: Dictionary = preload("res://schraeglage/sounds.gd").HEARD
	var pattern := RegEx.create_from_string("&\"sound\", &\"(\\w+)\"")
	var found := pattern.search_all(FileAccess.get_file_as_string("res://schraeglage/world.gd"))
	_check(found.size() > 30, "keine Klänge gefunden")
	for sound in found:
		_check(heard.has(StringName(sound.get_string(1))), "Klang %s fehlt" % sound.get_string(1))
	for what: StringName in heard:
		for id: StringName in heard[what][0]:
			_check(ResourceLoader.exists(Sound.FOLDER + id + ".wav"), "Datei %s fehlt" % id)
			_check((load(Sound.FOLDER + id + ".wav") as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s hört nie auf" % id)


func _test_snapshot() -> void:
	var world: World = _main.world
	world._scatter(100, Vector3(0, 1, 1))
	var state := Snapshot.new()
	world.fill(state)
	var bytes := state.pack()
	_check(bytes.size() < 4000, "Stand ist zu groß fürs Netz: %d Bytes" % bytes.size())
	var other: Snapshot = Snapshot.unpack(bytes)
	_check(other != null and other.figures == state.figures and other.things == state.things and other.values[&"till"] == state.values[&"till"], "Stand kommt verändert an")
	_check(Snapshot.unpack(var_to_bytes("Unsinn")) == null, "Unsinn wird als Stand gelesen")


func _test_net() -> void:
	_main.to_menu()
	_main.crew_size = 3
	_main.host()
	_check(_main.screen == _main.Screen.LOBBY and _main.problem == "", "Gastgeber wartet nicht: %s" % _main.problem)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"), "res://schraeglage/main.tscn", "--", "--bei=127.0.0.1", "--bot", "--dauer=40"])
	for i in 200:
		if _main.roster.size() == 2:
			break
		await _wait(0.1)
	_check(_main.roster.size() == 2, "Freund kommt nicht an")
	_check(_main.roster[0]["name"] != _main.roster[1]["name"], "zwei heißen gleich")
	_main.start()
	var world: World = _main.world
	_check(world.crew().size() == 3 and world.crew()[1].bot == null and world.crew()[2].bot != null, "Mannschaft stimmt nicht")
	var friend := world.crew()[1]
	var most := 0.0
	var last := friend.place
	for i in 40:
		await _wait(0.1)
		most += friend.place.distance_to(last)
		last = friend.place
	_check(most > 1.0 and friend.done_presses > 0, "Tasten des Freundes kommen nicht an")
	OS.kill(pid)
	for i in 400:
		if friend.bot != null:
			break
		await _wait(0.1)
	_check(friend.bot != null, "wer geht, wird nicht vom Rechner ersetzt")
	_main.to_menu()


func _press(world: World, actor: Actor) -> void:
	actor.move = Vector2.ZERO
	actor.offer = world._offer(actor)
	world._use(actor)


func _steps(world: World, count: int) -> void:
	for i in count:
		world.tilt = 0.0
		for actor in world.actors.duplicate():
			world._move(actor, 1.0 / 60.0)
		if world.piano:
			world._roll_piano(1.0 / 60.0)
		world._loose_things()


func _tap(key: Key) -> void:
	_key(key, true)
	await _wait(0.06)
	_key(key, false)
	await _wait(0.06)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(good: bool, text: String) -> void:
	if not good:
		_errors += 1
		printerr("FEHLER: " + text)
