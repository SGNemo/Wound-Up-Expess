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
	for name_now: String in ["auswahl", "keller", "zug", "jahrmarkt", "automat"]:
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
	for which in 5:
		var ride: Node3D = game.rides[which]
		while ride.have < ride.need and demo.clock < 300.0:
			for item in demo.items.duplicate():
				if is_instance_valid(item) and item.kind == &"zahnrad" and not item.held and demo.player.hands.size() < ride.need:
					await take(item)
			await _panel(ride)
		check(ride.have >= ride.need, "%s repariert" % ride.title)
		while game.load_now() + ride.power > game.capacity and demo.clock < 600.0:
			await ticks(30)
			if demo.money >= 45:
				await use_at(Vector3(2.4, 0.9, 5.2), Vector3(2.4, 0, 7))
		await use_at(Vector3(0, 0.8, 5.6), Vector3(0, 0, 7.6))
		check(game.carrying, "Kabel genommen")
		await _panel(ride)
		check(ride.wired, "%s hat Strom" % ride.title)
	await ticks(600)
	check(demo.earned > 40, "Besucher zahlen: %d €" % demo.earned)
	while game.capacity < game.load_now() + 3 and demo.clock < 800.0:
		await ticks(30)
		if demo.money >= 45:
			await use_at(Vector3(2.4, 0.9, 5.2), Vector3(2.4, 0, 7))
	await _panel(game.rides[0])
	await _panel(game.rides[0])
	check(game.rides[0].level == 3, "Karussell auf Stufe 3")
	while demo.step < demo.steps.size() and demo.clock < 900.0:
		await ticks(30)
	check(game.flown >= 3, "Besucher geflogen: %d" % game.flown)
	for ride: Node3D in game.rides:
		while ride.level < 3 and not game.blackout:
			await _panel(ride)
	check(game.blackout == (game.load_now() > game.capacity), "Zu viel Last wirft die Sicherung raus (%d von %d)" % [game.load_now(), game.capacity])
	# Dosenwerfen
	var earned_before := demo.earned
	for i in 30:
		await use_at(Vector3(6.7, 1.3, 9.0), Vector3(7.0, 0, 10.4))
		await throw_at(Vector3(8 + randf_range(-0.3, 0.3), 1.35, 7), Vector3(8, 0, 10.2))
		if demo.earned > earned_before + 14:
			break
	check(demo.earned > earned_before, "Dosen abgeräumt")


func _panel(ride: Node3D) -> void:
	for box in ride.get_children():
		if box.has_meta(&"ride"):
			await use_at(box.global_position + Vector3(0, 0.2, 0), box.global_position + Vector3(0, -0.65, 1.7))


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
