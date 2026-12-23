extends SceneTree
## Jahrmarkt zu dritt über echtes Netz: dieser Prozess ist Gastgeber und startet zwei weitere Godot als Mitspieler.
## Der erste baut, fährt und trägt, der zweite steht nur da. Läuft in Echtzeit, knapp eine Minute.
## godot --headless --path demos --script res://coop_test.gd

const NOTE := "user://coop_test_%s.txt"

var game: Object
var coop: Coop
var failed := 0
var notes := PackedStringArray()
var guest_name := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--gast="):
			guest_name = argument.trim_prefix("--gast=")
	await process_frame
	seed(3)
	coop = Coop.new()
	coop.name = "Coop"
	root.add_child(coop)
	if guest_name == "":
		await _host()
	else:
		await _guest()


func check(good: bool, what: String) -> void:
	notes.append(("  gut     " if good else "  FEHLER  ") + what)
	print(notes[-1])
	if not good:
		failed += 1


func until(what: Callable, seconds := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await physics_frame
	return what.call()


func _start() -> void:
	game = (load("res://nachtzug.gd") as GDScript).new()
	root.add_child(game as Node)


func _host() -> void:
	for who: String in ["Ada", "Bo", "Ada_fahrt"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NOTE % who))
	if not coop.host():
		print("Coop: FEHLER, Port %d ist belegt" % Net.PORT)
		quit(1)
		return
	_start()
	game.unpack(game.cargo[0], Vector3(14.5, 0, -11))
	game.money = 40
	game.buy()
	game.capacity = 30
	game.officer_in = 999.0
	var pids: Array[int] = []
	for who: String in ["Ada", "Bo"]:
		pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://coop_test.gd", "--", "--gast=" + who]))
	check(await until(func() -> bool: return coop.playing().size() == 2, 40.0), "Zwei Mitspieler sind dabei")
	game.money = 5000
	game.charge = 9999.0
	for i in 3:
		game.buy()
	var own: Player = game.player
	check(await until(func() -> bool: return game.coaster.closed, 70.0), "Mitspielerin hat die Achterbahn gebaut")
	await until(func() -> bool: return FileAccess.file_exists(NOTE % "Ada_fahrt"), 60.0)
	check(game.player == own and game.acting == null, "Der Gastgeber blieb er selbst")
	for piece in game.cargo:
		if piece.out:
			game.pack(piece)
	await until(func() -> bool: return not game.cargo.any(func(piece: Object) -> bool: return piece.out or piece.busy))
	game.depart()
	game.travel = game.ACCELERATE + 6.0
	game.way = 170.0
	check(await until(func() -> bool: return FileAccess.file_exists(NOTE % "Ada") and FileAccess.file_exists(NOTE % "Bo"), 60.0), "Beide sind durch")
	for who: String in ["Ada", "Bo"]:
		var text := FileAccess.get_file_as_string(NOTE % who)
		print("-- %s\n%s" % [who, text])
		check(text.ends_with("0 Fehler") and not text.contains("FEHLER"), "%s hat alles gesehen" % who)
	check(await until(func() -> bool: return coop.mates.is_empty(), 15.0), "Beide sind wieder weg, das Spiel läuft weiter")
	check(coop.largest < 1350, "Der größte Stand hatte %d Byte" % coop.largest)
	for pid in pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	coop.quit()
	print("Coop: alles in Ordnung" if failed == 0 else "Coop: %d FEHLER" % failed)
	quit(0 if failed == 0 else 1)


func _write(which: String) -> void:
	var file := FileAccess.open(NOTE % which, FileAccess.WRITE)
	file.store_string("\n".join(notes) + "\n%d Fehler" % failed)
	file.close()


func look_at(target: Vector3, from: Vector3) -> void:
	var player: Player = game.player
	player.position = from
	player.velocity = Vector3.ZERO
	var gap := target - (from + Vector3(0, 1.6, 0))
	player.look(atan2(-gap.x, -gap.z), atan2(gap.y, Vector2(gap.x, gap.z).length()))
	for i in 12:  # der Gastgeber muss mitbekommen, wo man steht
		await physics_frame


func use_at(target: Vector3, from: Vector3) -> void:
	await look_at(target, from)
	game.player.use()


func _guest() -> void:
	coop.my_name = guest_name
	coop.failed.connect(func(why: String) -> void:
		print("Abbruch: " + why)
		quit(1))
	coop.net.join("127.0.0.1")
	await coop.joined
	_start()
	check(await until(func() -> bool: return coop.got > 5, 20.0), "Stände kommen an")
	check(await until(func() -> bool: return game.cargo[0].out), "Karussell steht auch hier")
	check(await until(func() -> bool: return coop.mates.size() == 2, 30.0), "Zwei andere zu sehen")
	check(await until(func() -> bool: return game.cargo[4].owned, 20.0), "Neue Wagen kommen an")
	if guest_name == "Ada":
		await _toys()
		await _play()
	else:
		await _watch()
	check(await until(func() -> bool: return game.driving, 120.0), "Der Zug fährt auch hier")
	check(game.player.position.y > 1.0 or await until(func() -> bool: return game.player.position.y > 1.0), "Mitgenommen")
	check(await until(func() -> bool: return not game.driving, 40.0), "Angekommen")
	check(game.place == 1 and game.halts == 2, "Am Wüstenrand")
	_write(guest_name)
	coop.quit()
	await create_timer(0.3).timeout
	quit(0 if failed == 0 else 1)


## Ada fährt das Motorsofa und nimmt sich eine Banane, Bo sieht zu und findet einen Zwerg.
func _toys() -> void:
	var player: Player = game.player
	var sofa: Cart = game.toys.carts[0]
	await use_at(sofa.position + Vector3(0, 0.5, 0), sofa.position + Vector3(-1.6, 0, 1.6))
	check(await until(func() -> bool: return player.seat == sofa.seats[0]), "Sitzt am Steuer vom Sofa")
	sofa.position = Vector3(-2, 0.2, -16)
	sofa.rotation = Vector3(0, PI / 2.0, 0)
	var start := sofa.position
	sofa.gas = 1.0
	check(await until(func() -> bool: return sofa.position.distance_to(start) > 5.0, 8.0), "Das Sofa fährt")
	sofa.gas = 0.0
	await create_timer(1.5).timeout
	check(sofa.position.distance_to(start) > 4.0, "Es bleibt, wo es ist (%.1f m)" % sofa.position.distance_to(start))
	game.on_seat_key(KEY_SPACE)
	check(await until(func() -> bool: return player.seat == null), "Vom Sofa abgestiegen")
	await until(func() -> bool: return player.is_on_floor())
	check(await until(func() -> bool: return game.toys.progress[-1] == 1, 20.0), "Bos Zwerg zählt auch bei Ada")


func _watch() -> void:
	var sofa: Cart = game.toys.carts[0]
	check(await until(func() -> bool: return absf(sofa.position.z + 16.0) < 2.0 and sofa.position.x > 1.0, 30.0), "Sofa fährt auch bei Bo")
	var dwarf: Vector3 = Booths.DWARVES[7]
	await use_at(dwarf + Vector3(0, 0.35, 0), dwarf + Vector3(1.5, 0, 0.3))
	check(await until(func() -> bool: return game.toys.progress[-1] == 1), "Zwerg gefunden")


func _play() -> void:
	var player: Player = game.player
	var bottle: Item
	for item: Item in game.items:
		if item.kind == &"flasche" and not item.held and item.global_position.distance_to(Vector3(14.5, 0, -11)) > 6.0:
			bottle = item
	await use_at(bottle.global_position, bottle.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 1.2))
	check(await until(func() -> bool: return player.hands.size() == 1), "Flasche in der Hand")
	var before: int = game.bottles
	await use_at(Vector3(19.4, 0.6, -24.4), Vector3(19.4, 0, -22.4))
	check(await until(func() -> bool: return player.hands.is_empty() and game.bottles == before + 1), "Flasche abgegeben")
	# Karussell mitfahren, bis es einen wirft
	var gate: Vector3 = game.rides[0].position + Vector3(3.2, 0.7, 3.4)
	await use_at(gate, gate + Vector3(0, -0.7, 1.5))
	check(await until(func() -> bool: return player.seat != null), "Eingestiegen")
	check(await until(func() -> bool: return player.seat == null, 25.0), "Rausgeflogen")
	check(game.guests.size() > 0, "%d Besucher zu sehen" % game.guests.size())
	# Achterbahn aufstellen und bauen
	var x: float = game._x_of(game.cargo[4].slot)
	await until(func() -> bool: return player.is_on_floor())
	await use_at(Vector3(x, 1.0, -25.1), Vector3(x, 0, -23.2))
	check(player.tool == game, "Achterbahn in der Hand")
	await look_at(Vector3(-5, 0, 0), Vector3(-5, 0, 7.8))
	game.set_down()
	check(await until(func() -> bool: return game.cargo[4].out), "Achterbahn steht")
	for spot: Vector3 in [Vector3(5, 6, -13), Vector3(17, 9, -13), Vector3(22, 6, -2), Vector3(14, 3, 12), Vector3(0, 0.9, 4.5)]:
		var count: int = game.coaster.pieces.size()
		game.coaster.plan(spot)
		game.coaster.place()
		check(await until(func() -> bool: return game.coaster.pieces.size() == count + 1), "Schiene %d liegt" % count)
	check(game.coaster.closed and game.coaster.thrill > 0.5, "Runde geschlossen, Nervenkitzel %.1f" % game.coaster.thrill)
	var post: Vector3 = game.coaster_ride.position + Vector3(-3.6, 0.7, 1.6)
	await until(func() -> bool: return not game.coaster.running, 40.0)
	await use_at(post, post + Vector3(-1.5, -0.7, 0))
	check(await until(func() -> bool: return player.seat != null), "Im Achterbahnzug")
	game.on_seat_key(KEY_W)
	var start := player.global_position
	check(await until(func() -> bool: return player.global_position.distance_to(start) > 15.0, 12.0), "Die Fahrt läuft")
	var rough := 0.0
	var last := player.global_position
	for i in 120:
		await physics_frame
		rough = maxf(rough, player.global_position.distance_to(last))
		last = player.global_position
	check(rough < 1.2, "Fahrt ohne Sprünge (%.2f m)" % rough)
	game.on_seat_key(KEY_SPACE)
	check(await until(func() -> bool: return player.seat == null), "Abgesprungen")
	_write("Ada_fahrt")
