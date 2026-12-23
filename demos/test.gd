extends SceneTree
## Spielt jede Demo ohne Fenster bis zum Ende, mit denselben Griffen wie ein Mensch (hinsehen, nehmen, werfen, bauen).
## godot --headless --fixed-fps 60 --path demos --script res://test.gd -- --nur=keller

var demo: Demo
var failed := 0


func _initialize() -> void:
	var only := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--nur="):
			only = argument.trim_prefix("--nur=")
	await process_frame
	for name_now: String in ["auswahl", "keller", "zug", "jahrmarkt", "nachtzug", "automat"]:
		if only != "" and only != name_now:
			continue
		seed(7)
		if name_now == "auswahl":
			await _selection()
			continue
		demo = (load("res://%s.gd" % name_now) as GDScript).new()
		root.add_child(demo)
		await ticks(5)
		await call("_play_" + name_now)
		check(demo.step == demo.steps.size(), "%s: Ziel erreicht (Schritt %d von %d, %s, %d s)" % [name_now, demo.step, demo.steps.size(), demo.goal(), int(demo.clock)])
		demo.queue_free()
		await ticks(3)
	print("alles in Ordnung" if failed == 0 else "%d FEHLER" % failed)
	quit(0 if failed == 0 else 1)


func check(good: bool, what: String) -> void:
	print(("  gut     " if good else "  FEHLER  ") + what)
	if not good:
		failed += 1


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


## Stellt sich vor etwas und sieht es an.
func look_at(target: Vector3, from: Vector3) -> void:
	var player := demo.player
	player.position = from
	player.velocity = Vector3.ZERO
	var gap := target - (from + Vector3(0, 1.6, 0))
	player.look(atan2(-gap.x, -gap.z), atan2(gap.y, Vector2(gap.x, gap.z).length()))
	await ticks(3)


func build(kind: StringName, cell: Vector2i, way: int, from: Vector3) -> void:
	var player := demo.player
	player.choose(kind)
	player.way = way
	await look_at(demo.factory.to_global(Vector3(cell.x, 0, cell.y)), from)
	var before := demo.factory.count(kind)
	player.build()
	check(demo.factory.count(kind) == before + 1, "%s gebaut bei %s" % [demo.factory.kinds[kind]["title"], cell])
	player.choose(&"")


## Baut ohne Hinsehen, aber gegen Geld.
func lay(kind: StringName, cell: Vector2i, way: int) -> bool:
	var cost: int = demo.factory.kinds[kind]["cost"]
	if demo.money < cost or not demo.factory.may_build(cell):
		return false
	demo.spend(cost)
	demo.factory.place(kind, cell, way)
	return true


func use_at(target: Vector3, from: Vector3) -> void:
	await look_at(target, from)
	demo.player.use()
	await ticks(2)


func take(item: Item, beside := Vector3(0, 0, 1.2)) -> bool:
	var at := item.global_position + beside
	at.y = demo.player.home.y
	await look_at(item.global_position, at)
	if is_instance_valid(item):
		demo.player.look(demo.player.rotation.y, demo.player._pitch)
		demo.player.use()
	await ticks(1)
	return is_instance_valid(item) and item in demo.player.hands


func throw_at(target: Vector3, from: Vector3) -> void:
	while not demo.player.hands.is_empty():
		await look_at(target + Vector3(0, 0.25, 0), from)
		demo.player.throw()
		await ticks(12)


func _selection() -> void:
	var scene: Node = (load("res://auswahl.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await ticks(3)
	check(scene.find_children("*", "Button", true, false).size() == 5, "Auswahl zeigt vier Karten und Beenden")
	for entry: Dictionary in scene.DEMOS:
		check(ResourceLoader.exists("res://bilder/%s.webp" % entry["id"]), "Bild für %s da" % entry["title"])
	scene.start(scene.DEMOS[1])
	await ticks(5)
	demo = scene.get_child(-1) as Demo
	check(demo != null and demo.title == "Schrottzug", "Karte startet ihre Demo")
	var before := demo.player.position
	key(KEY_W, true)
	await ticks(20)
	key(KEY_W, false)
	check(demo.player.position.distance_to(before) > 0.8, "W läuft los")
	key(KEY_2, true)
	await ticks(2)
	check(demo.player.building == &"ofen", "Taste 2 nimmt das zweite Bauteil")
	for wanted: bool in [false, true, false]:  # erst Bauteil weglegen, dann anhalten, dann weiter
		key(KEY_ESCAPE, true)
		await ticks(2)
		check(demo.paused == wanted and demo.player.building == &"", "Esc: %s" % ("angehalten" if wanted else "läuft"))
	demo.again()
	await ticks(3)
	demo = scene.get_child(-1) as Demo
	check(not paused and demo.clock < 1.0, "Von vorn")
	scene.queue_free()
	await ticks(2)


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _play_keller() -> void:
	var game := demo as Object
	await build(&"automat", Vector2i(3, -3), 1, Vector3(3, 0, 0))
	for i in 60:
		await ticks(30)
		for item in demo.items.duplicate():
			if is_instance_valid(item) and not item.held and demo.player.hands.size() < 4:
				await take(item, Vector3(0, 0, -0.1) if item.global_position.z < -3.6 else Vector3(0.9, 0, 0))
		if demo.player.hands.size() >= 4:
			break
	check(demo.player.hands.size() >= 4, "vier Münzen getragen")
	await throw_at(Vector3(7, 0.8, -4), Vector3(5.2, 0, -3.4))
	await ticks(30)
	check(game.stored >= 3, "Münzen im Tresor: %d" % game.stored)
	for x in range(3, 7):
		lay(&"band", Vector2i(x, -4), 0)
	check(demo.factory.count(&"band") == 4, "Band zum Tresor gelegt")
	for x in [1, -1, -3]:
		for i in 120:
			if demo.money >= 60 + 10:
				break
			await _keller_live()
		lay(&"automat", Vector2i(x, -3), 1)
		lay(&"band", Vector2i(x + 1, -4), 0)
		lay(&"band", Vector2i(x, -4), 0)
	var washer := false
	while demo.step < demo.steps.size() and demo.clock < 700.0:
		await _keller_live()
		if not washer and game.raids > 0 and not game.hidden and demo.money > 95:
			demo.factory.remove(demo.factory.cells[Vector2i(6, -4)])
			await ticks(1)
			washer = lay(&"waesche", Vector2i(6, -4), 0)
	check(game.raids > 0, "Razzia erlebt, %d €" % demo.money)


func _keller_live() -> void:
	var game := demo as Object
	await ticks(30)
	var danger: bool = game.raid_in < 5.0 or game.officer != null
	if danger != game.hidden:
		await use_at(Vector3(-7.6, 1.4, 0.5), Vector3(-6.2, 0, 0.5))
		check(danger == game.hidden, "Hebel umgelegt")
	for cell in demo.factory.cells:
		var piece := demo.factory.cells[cell]
		if not game.hidden and piece.kind == &"automat" and piece.data["jam"]:
			await use_at(piece.global_position + Vector3(0, 0.9, 0), piece.global_position + Vector3(0.4, 0, 1.6))
	for item in demo.items.duplicate():
		if is_instance_valid(item) and not item.held and item.visible and item.global_position.y < 0.4 and demo.player.hands.size() < 8:
			await take(item, Vector3(0, 0, 1.0))
	if not demo.player.hands.is_empty() and not game.hidden:
		await throw_at(Vector3(7, 0.8, -4), Vector3(5.6, 0, -2.6))


func _play_zug() -> void:
	var game := demo as Object
	while demo.player.hands.size() < 3 and demo.clock < 90.0:
		await _zug_grab(&"eisen")
	check(game.pulled >= 3, "Schrott von der Strecke geholt")
	await build(&"ofen", Vector2i(-5, 0), 0, Vector3(-5, 1.25, 1.9))
	await throw_at(Vector3(-5, 1.9, 0), Vector3(-6.6, 1.25, 0))
	while game.stored < 2 and demo.clock < 200.0:
		await ticks(20)
		for item in demo.items.duplicate():
			if is_instance_valid(item) and item.kind == &"platte" and not item.held and not item.wild:
				await take(item, Vector3(0.9, 0, 0))
		await throw_at(Vector3(-1, 1.7, 2), Vector3(-2.7, 1.25, 1.6))
	check(game.stored >= 2, "Platten ins Lager getragen")
	while game.burned < 2 and demo.clock < 300.0:
		await _zug_grab(&"kohle")
		await throw_at(Vector3(-1, 1.9, 0), Vector3(-2.9, 1.25, 0))
	check(game.burned >= 2, "Kessel gefüttert")
	# Straße: Kran, Band, Ofen, Band, Lager
	for part: Array in [[&"kran", Vector2i(-7, 2), 0], [&"ofen", Vector2i(-6, 2), 0], [&"band", Vector2i(-5, 2), 0], [&"band", Vector2i(-4, 2), 0], [&"band", Vector2i(-3, 2), 0], [&"band", Vector2i(-2, 2), 0]]:
		while not lay(part[0], part[1], part[2]) and demo.clock < 500.0:
			await _zug_hand()
	check(demo.factory.count(&"kran") == 1, "Schmelzstraße steht")
	while demo.step < demo.steps.size() and demo.clock < 900.0:
		if game.wagons <= 3 and demo.money >= game.PRICES[game.wagons - 1]:
			var before: int = game.wagons
			await use_at(Vector3(-1, 1.7, -2), Vector3(-2.6, 1.25, -1.6))
			await ticks(200)
			check(game.wagons == before + 1, "Wagen %d angehängt nach %d s" % [game.wagons, int(demo.clock)])
		else:
			await _zug_hand()
	await look_at(Vector3(-30, 1.5, 0), Vector3(-25, 1.3, 0))
	await ticks(60)
	check(demo.player.is_on_floor(), "Auf dem hinteren Wagen kann man stehen")
	demo.player.position = Vector3(-6, 1.3, 6)
	await ticks(120)
	check(demo.player.position.distance_to(demo.player.home) < 1.0, "Wer runterfällt, kommt zurück")


func _zug_hand() -> void:
	var game := demo as Object
	if game.fuel < 45.0:
		await _zug_grab(&"kohle")
		await throw_at(Vector3(-1, 1.9, 0), Vector3(-2.9, 1.25, 0))
		return
	await _zug_grab(&"eisen")
	await throw_at(Vector3(-5, 1.9, 0), Vector3(-6.6, 1.25, 0))
	for item in demo.items.duplicate():
		if is_instance_valid(item) and item.kind == &"platte" and not item.held and not item.wild and absf(item.position.z) < 1.4:
			await take(item, Vector3(0.9, 0, 0))
	await throw_at(Vector3(-1, 1.7, 2), Vector3(-2.7, 1.25, 1.6))


func _zug_grab(kind: StringName) -> void:
	for item in demo.items.duplicate():
		if is_instance_valid(item) and item.wild and item.kind == kind and absf(item.position.x + 5.0) < 9.0:
			await look_at(item.global_position + Vector3(-0.3, 0.1, 0), Vector3(-5, 1.25, 1.9 * signf(item.position.z)))
			demo.player.use()
			await ticks(20)
			return
	await ticks(10)


func _play_jahrmarkt() -> void:
	var game := demo as Object
	var coaster: Coaster = game.coaster
	await _repair(game.rides[0])
	await _cable(game.rides[0])
	# Mitfahren, bis es einen herauswirft
	await _gate_of(game.rides[0])
	check(demo.player.seat != null, "Im Karussell eingestiegen")
	for i in 2:
		demo.on_seat_key(KEY_W)
	check(game.rides[0].level == 3, "Selbst auf Stufe 3 gestellt")
	for i in 60:
		await ticks(20)
		if demo.player.seat == null:
			break
	check(demo.player.seat == null and demo.player.flying, "Rausgeflogen")
	await ticks(240)
	check(demo.player.is_on_floor() and not demo.player.flying, "Heil gelandet")
	# Achterbahn legen, das erste Stück mit der Maus gezielt
	await use_at(Vector3(26.2, 0.7, -3.6), Vector3(24.6, 0, -3.6))
	check(demo.player.tool == coaster, "Bautisch geöffnet")
	coaster.height = 4.0
	await look_at(Vector3(35, 0, -15), Vector3(27, 0, -4))
	check(coaster.aim.distance_to(Vector3(5, 4, -13)) < 2.5, "Schiene folgt dem Blick (%s)" % coaster.aim)
	coaster.place()
	coaster.stop_building()
	demo.money += 400
	for spot: Vector3 in [Vector3(17, 9, -15), Vector3(24, 11, -6), Vector3(24, 1, 8)]:
		coaster.plan(spot)
		coaster.place()
	check(coaster.pieces.size() == 5, "Vier Stücke gelegt")
	coaster.looping()
	var bank := demo.money
	coaster.undo()
	check(demo.money == bank + 45 and coaster.pieces.size() == 5, "Rückgängig gibt das Geld zurück")
	coaster.looping()
	for spot: Vector3 in [Vector3(14, 3, 15), Vector3(0, 0.9, 4.5)]:
		coaster.plan(spot)
		coaster.place()
	check(coaster.closed, "Runde geschlossen, Nervenkitzel %.1f, %s" % [coaster.thrill, coaster.facts])
	var worst := 0.0
	for i in coaster.spots.size() - 1:
		worst = maxf(worst, absf(coaster.spots[i].distance_to(coaster.spots[i + 1]) - Coaster.STEP))
	check(worst < 0.12, "Schienen ohne Lücke (Abweichung %.2f m)" % worst)
	await _cable(game.coaster_ride)
	for i in 40:  # warten, bis der Zug dasteht
		if not coaster.running:
			break
		await ticks(30)
	await _gate_of(game.coaster_ride)
	check(demo.player.seat != null, "Im Zug eingestiegen")
	demo.on_seat_key(KEY_W)
	var laps := coaster.laps
	var jump := 0.0
	var last := demo.player.camera.global_position
	for i in 3600:
		await ticks(1)
		if demo.player.seat != null:
			jump = maxf(jump, demo.player.camera.global_position.distance_to(last))
		last = demo.player.camera.global_position
		if coaster.laps > laps:
			break
	check(coaster.laps > laps, "Runde gefahren, bis %d km/h" % int(coaster.top_speed * 3.6))
	check(jump < 0.75, "Fahrt ohne Sprünge (%.2f m)" % jump)
	if demo.player.seat != null:
		demo.on_seat_key(KEY_SPACE)
	await ticks(60)
	# Kassen leeren und der Aufziehfigur dabei zeigen, wie es geht
	while game.rides[0].box < 40 and demo.clock < 300.0:
		await ticks(30)
	await _tour(game)
	check(game.banked >= 30, "Geld im Tresor: %d €" % game.banked)
	await use_at(game.helper.position + Vector3(0, 1, 0), game.helper.position + Vector3(0, 0, 1.6))
	check(game.helper.mode == Helper.Mode.WATCH, "Aufziehfigur sieht zu")
	await _tour(game)
	check(game.helper.mode == Helper.Mode.WORK, "Aufziehfigur hat es verstanden")
	var before: int = game.banked
	while game.helper.rounds < 2 and demo.clock < 500.0:
		await ticks(30)
	check(game.banked > before, "Sie bringt %d € von allein" % (game.banked - before))
	for which in 6:
		var ride: Node3D = game.rides[which]
		await _repair(ride)
		while game.load_now() + ride.power > game.capacity and demo.clock < 800.0:
			await ticks(30)
			if demo.money >= 45:
				await use_at(Vector3(2.4, 0.9, 5.2), Vector3(2.4, 0, 7))
		if not ride.wired:
			await _cable(ride)
	while demo.step < demo.steps.size() and demo.clock < 900.0:
		await ticks(30)
		for ride: Node3D in game.rides:
			if ride.broken:
				await _panel(ride)
	var limit := demo.clock + 150.0
	while game.grabbed == 0 and demo.clock < limit:
		await ticks(30)
	check(game.grabbed > 0, "Der Zug nahm %d € im Vorbeifahren mit" % game.grabbed)
	check(game.flown >= 3, "Geflogen sind bisher %d" % game.flown)
	for ride: Node3D in game.rides:
		for i in 3:
			if not game.blackout and ride.level < 3 and not ride.broken:
				await _panel(ride)
	check(game.blackout == (game.load_now() > game.capacity), "Zu viel Last wirft die Sicherung raus (%d von %d)" % [game.load_now(), game.capacity])
	var earned_before := demo.earned
	for i in 30:
		await use_at(Vector3(6.7, 1.3, 9.0), Vector3(7.0, 0, 10.4))
		await throw_at(Vector3(8 + randf_range(-0.3, 0.3), 1.35, 7), Vector3(8, 0, 10.2))
		if demo.earned > earned_before + 14:
			break
	check(demo.earned > earned_before, "Dosen abgeräumt")


func _repair(ride: Node3D) -> void:
	while ride.have < ride.need and demo.clock < 300.0:
		for item in demo.items.duplicate():
			if is_instance_valid(item) and item.kind == &"zahnrad" and not item.held and demo.player.hands.size() < ride.need:
				await take(item)
		await _panel(ride)
	check(ride.have >= ride.need, "%s repariert" % ride.title)


func _cable(ride: Node3D) -> void:
	await use_at(Vector3(0, 0.8, 5.6), Vector3(0, 0, 7.6))
	check((demo as Object).carrying, "Kabel genommen")
	await _panel(ride)
	check(ride.wired, "%s hat Strom" % ride.title)


func _gate_of(ride: Node3D) -> void:
	for post in ride.get_children():
		if post.has_meta(&"use") and demo.player.hint_of(post) == "mitfahren":
			await use_at(post.global_position + Vector3(0, 0.2, 0), post.global_position + (Vector3(-1.5, -0.5, 0) if ride == (demo as Object).coaster_ride else Vector3(0, -0.5, 1.5)))
			return


## Vom Karussell zum Tresor.
func _tour(game: Object) -> void:
	var till: Node3D = game.rides[0].till
	while game.rides[0].box == 0 and demo.clock < 400.0:
		await ticks(30)
	await use_at(till.global_position, till.global_position + Vector3(0, -0.4, 1.6))
	for i in 12:
		demo.player.position = (till.global_position + Vector3(0, -0.4, 1.6)).lerp(Vector3(-2.8, 0, 6.8), i / 11.0)
		await ticks(16)
	await use_at(Vector3(-2.8, 0.9, 5), Vector3(-2.8, 0, 6.8))


func _panel(ride: Node3D) -> void:
	for box in ride.get_children():
		if box.has_meta(&"ride"):
			await use_at(box.global_position + Vector3(0, 0.2, 0), box.global_position + Vector3(0, -0.65, 1.7))


## Der Jahrmarkt per Zug: ausklappen, tarnen, kaufen, einpacken, weiterfahren.
func _play_nachtzug() -> void:
	var game := demo as Object
	var spots: Array[Vector3] = [Vector3(12, 0, -8), Vector3(1, 0, 4), Vector3(-6, 0, -9), Vector3(24, 0, 3), Vector3(38, 0, -4), Vector3(-20, 0, -4), Vector3(-30, 0, -8)]
	check(demo.money == 0 and game.debt > 5000, "Fängt mit nichts an, außer Schulden")
	for i in 2:
		for item: Item in demo.items.duplicate():
			if item.kind == &"flasche" and demo.player.hands.size() < 3 and not item.held:
				await take(item)
		check(demo.player.hands.size() == 3, "Drei Flaschen in der Hand")
		if i == 0:
			await use_at(Vector3(19.4, 0.6, -24.4), Vector3(19.4, 0, -22.4))
		else:
			await look_at(Vector3(19.4, 1.6, -24.4), Vector3(19.4, 0, -22.4))
			while not demo.player.hands.is_empty():
				demo.player.throw()
				await ticks(15)
			await ticks(60)
	check(game.bottles >= 5 and demo.money == game.bottles, "%d Flaschen abgegeben" % game.bottles)
	await _unfold(0, spots[0])
	check(not game.is_on(game.rides[0]), "Ohne Motor steht das Karussell")
	var crank: Vector3 = spots[0] + Vector3(-4.3, 0.7, 3.0)
	await look_at(crank, crank + Vector3(-0.4, -0.7, 1.6))
	for i in 400:
		if game.charge < 26.0:
			demo.player.use()
		await ticks(6)
		if game.coins.size() > 2:
			break
	check(game.is_on(game.rides[0]) and game.rides[0].level == 3, "Von Hand auf Stufe 3 gekurbelt")
	check(game.coins.size() > 2, "Leute fliegen und verlieren Münzen")
	await ticks(90)
	var pocket: int = game.purse
	for coin: Dictionary in game.coins.duplicate():
		if game.coins.has(coin):
			demo.player.position = coin["node"].position * Vector3(1, 0, 1)
			await ticks(3)
	check(game.purse > pocket, "%d € aufgesammelt" % (game.purse - pocket))
	await _collect(game)
	demo.money += 200
	for ride: Node3D in [game.rides[0]]:
		await use_at(game.cargo[0].stars.global_position, game.cargo[0].stars.global_position + Vector3(0, -0.5, 1.5))
	check(game.cargo[0].grade == 1 and game.is_on(game.rides[0]), "Motor eingebaut, läuft von allein")
	demo.money = 400
	for i in 2:
		await use_at(Vector3(26.5, 1.0, -25.1), Vector3(26.5, 0, -23.2))
		await ticks(200)
	check(not game.fits(game.cargo[1], spots[0]), "Zwei Bahnen passen nicht auf denselben Fleck")
	await _unfold(2, spots[2])
	check(game.tent.out, "Zelt steht")
	while game.banked < 20 and demo.clock < 200.0:
		await ticks(120)
		await _collect(game)
	check(game.banked >= 20, "Tresor: %d € nach %d s" % [game.banked, int(demo.clock)])
	game.officer_in = 8.0
	# Erst erwischt werden, dann rechtzeitig tarnen
	while game.caught == 0 and demo.clock < 330.0:
		await ticks(20)
	check(game.caught == 1 and game.covered, "Ohne Tarnung erwischt")
	var rope: Vector3 = spots[2] + Vector3(-2.7, 0.9, 2.9)
	while game.officer != null:
		await ticks(20)
	await use_at(rope, rope + Vector3(-0.2, -0.9, 1.7))
	check(not game.covered, "Automaten wieder draußen")
	game.officer_in = 1.0
	while game.officer == null:
		await ticks(5)
	await use_at(rope, rope + Vector3(-0.2, -0.9, 1.7))
	while game.fooled == 0 and demo.clock < 420.0:
		await ticks(20)
	check(game.fooled == 1, "Mit Tarnung glaubt er es")
	await _unfold(1, spots[1])
	game.depart()
	check(not game.driving, "Ohne Einpacken keine Abfahrt")
	await _fold_all()
	check(game.guests.all(func(guest: Folk) -> bool: return guest.data["ride"] == null or not guest in guest.data["ride"].riders), "Niemand sitzt mehr in einer Bahn")
	await use_at(Vector3(30.0, 1.7, -27.6), Vector3(28.6, 1.25, -26.6))
	check(game.driving, "Der Zug fährt")
	var fastest := 0.0
	while game.driving and demo.clock < 700.0:
		await ticks(10)
		fastest = maxf(fastest, game.speed_now())
	check(game.place == 1 and fastest > 20.0, "Angekommen: %s, bis %d km/h" % [game.PLACES[game.place]["title"], int(fastest * 3.6)])
	check(demo.player.position.y > 1.0 and demo.player.position.z < -24.0, "Noch auf dem Zug (%s)" % demo.player.position)
	demo.money += 9000
	for i in 4:
		await use_at(Vector3(26.5, 1.0, -25.1), Vector3(26.5, 0, -23.2))
		await ticks(200)
	check(game._wagon_count == 8, "Alle Wagen am Zug")
	game.capacity += 20
	for i in 7:
		await _unfold(i, spots[i])
	for spot: Vector3 in [Vector3(5, 6, -13), Vector3(17, 9, -13), Vector3(22, 6, -2), Vector3(14, 3, 12), Vector3(0, 0.9, 4.5)]:
		game.coaster.plan(spot)
		game.coaster.place()
	check(game.coaster.closed, "Achterbahn steht am neuen Ort")
	if game.blackout:
		await use_at(Vector3(25.0, 1.0, -25.1), Vector3(25.0, 0, -23.2))
	check(not game.blackout, "Sicherung wieder drin")
	# Kanone: einsteigen, zünden, heil landen
	await _gate_of(game.cannon)
	check(demo.player.seat != null and game.is_on(game.cannon), "In der Kanone (Strom %d von %d, aus: %s, Morgen: %s)" % [game.load_now(), game.capacity, game.blackout, game.dawn])
	demo.on_seat_key(KEY_SPACE)
	var top := 0.0
	for i in 600:
		await ticks(1)
		top = maxf(top, demo.player.position.y)
		if i > 20 and demo.player.is_on_floor():
			break
	check(top > 5.0 and demo.player.is_on_floor(), "Geflogen bis %.0f m Höhe" % top)
	game.nonsense(&"mond")
	check(game.fun.is_empty(), "Unsinn erst nach den Schulden")
	demo.money = 9000
	await use_at(Vector3(22.0, 1.0, -25.1), Vector3(22.0, 0, -23.2))
	await ticks(5)
	check(game.debt == 0 and demo.done, "Schulden bezahlt, durchgespielt")
	for i in 3:
		await use_at(Vector3(22.2 + i * 1.5, 2.0, -28.4), Vector3(22.2 + i * 1.5, 1.25, -26.6))
	check(game.fun.size() == 3 and demo.player.gravity < 5.0 and game.rides[0].levels == 5, "Unsinn an")
	for i in 5:
		game.set_level(game.rides[0], i + 1)
	while game.coaster.running:
		await ticks(20)
	game.set_level(game.coaster_ride, 5)
	await ticks(2)
	game.coaster.go()
	await ticks(400)
	check(game.coaster.level == 5 and game.coaster.top_speed > 28.0, "Achterbahn auf Stufe 5: %d km/h" % int(game.coaster.top_speed * 3.6))
	for i in 3:
		await use_at(Vector3(22.2 + i * 1.5, 2.0, -28.4), Vector3(22.2 + i * 1.5, 1.25, -26.6))
	check(game.fun.is_empty() and game.rides[0].level == 3, "Unsinn wieder aus")
	game.night = game.NIGHT - 0.1
	await ticks(1500)
	check(game.dawn and game.guests.size() < 4, "Morgens ist der Platz leer (%d da)" % game.guests.size())
	await _fold_all()
	game.next_place = 2
	game.depart()
	while game.driving:
		await ticks(10)
	check(game.place == 2 and not game.dawn, "Dritter Ort: %s" % game.PLACES[game.place]["title"])
	await _unfold(4, Vector3(10, 0, -4))
	check(game.coaster.closed and game.cargo[4].out, "Die Achterbahn reist fertig gebaut mit")


func _collect(game: Object) -> void:
	for piece in game.cargo:
		if piece.out and piece.ride.box > 0:
			await use_at(piece.ride.till.global_position, piece.ride.till.global_position + Vector3(0, -0.4, 1.6))
	await _bank()


func _bank() -> void:
	await use_at(Vector3(23.5, 1.0, -25.1), Vector3(23.5, 0, -23.2))


func _unfold(which: int, at: Vector3) -> void:
	var game := demo as Object
	var x: float = game._x_of(game.cargo[which].slot)
	await use_at(Vector3(x, 1.0, -25.1), Vector3(x, 0, -23.2))
	check(demo.player.tool == game, "%s in der Hand" % game.cargo[which].ride.title)
	await look_at(at, at + Vector3(0, 0, game.cargo[which].reach + 1.5))
	game.set_down()
	await ticks(150)
	check(game.cargo[which].out and game.cargo[which].ride.position.distance_to(at) < 1.5, "%s ausgeklappt" % game.cargo[which].ride.title)
	var lost: Array = game.cargo[which].ride.find_children("*", "Node3D", true, false).filter(func(node: Node3D) -> bool: return node.global_position.distance_to(at) > 60.0 or node.global_position.y < -5.0)
	check(lost.is_empty(), "%s ist ganz angekommen (%d Teile fehlen)" % [game.cargo[which].ride.title, lost.size()])


func _fold_all() -> void:
	var game := demo as Object
	for piece in game.cargo:
		if piece.out:
			var x: float = game._x_of(piece.slot)
			await use_at(Vector3(x, 1.0, -25.1), Vector3(x, 0, -23.2))
	await ticks(150)
	check(not game.cargo.any(func(piece: Object) -> bool: return piece.out or piece.busy), "Alles eingepackt")


func _play_automat() -> void:
	var game := demo as Object
	while demo.step < demo.steps.size() and demo.clock < 700.0:
		await ticks(20)
		if game.served >= 5 and demo.factory.count(&"spender") == 0 and demo.money > 80:
			lay(&"spender", Vector2i(2, 3), 0)
			for x in range(3, 8):
				lay(&"band", Vector2i(x, 3), 0)
		if demo.factory.count(&"spender") == 1 and demo.factory.count(&"magnet") == 0 and demo.money > 60:
			lay(&"magnet", Vector2i(-7, 0), 3)
			lay(&"band", Vector2i(-7, -1), 3)
			lay(&"band", Vector2i(-7, -2), 3)
			lay(&"band", Vector2i(-7, -3), 2)
		for order: Dictionary in game.orders.duplicate():
			if order["sent"] > demo.clock or not demo.player.hands.is_empty():
				continue
			var shelf: int = game.ORDER.find(order["kind"])
			await use_at(Vector3(-4.8 + shelf * 3.2, 0.9, -4.7), Vector3(-4.8 + shelf * 3.2, 0, -2.8))
			await throw_at(Vector3(8, 0.6, 3), Vector3(6.2, 0, 1.6))
			break
		for item in demo.items.duplicate():
			if is_instance_valid(item) and item.kind == &"muenze" and not item.held and item.global_position.y < 0.5 and not item.has_meta(&"moved") and demo.player.hands.is_empty():
				await take(item)
				await throw_at(Vector3(-8, 0.9, -3), Vector3(-6.4, 0, -1.8))
	check(game.banked > 5, "Riesenmünzen in der Kasse: %d" % game.banked)
	var missed: int = game.missed
	var before := demo.clock
	while game.missed == missed and demo.clock < before + 80.0:
		await ticks(30)
	check(game.missed > missed, "Wer nicht liefert, bekommt einen Tritt")
