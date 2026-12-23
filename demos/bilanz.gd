extends SceneTree
## Spielt den Jahrmarkt per Zug allein mit Laufwegen durch und meldet, wann was erreicht ist.
## godot --headless --fixed-fps 60 --path demos --script res://bilanz.gd [-- --minuten=60 --los=1]

const SPOTS: Array[Vector3] = [Vector3(16, 0, -12), Vector3(5, 0, -14), Vector3(-4, 0, -11), Vector3(27, 0, -12), Vector3(40, 0, -8), Vector3(-15, 0, -12), Vector3(-26, 0, -12)]
const TRACK: Array[Vector3] = [Vector3(3, 6, -11), Vector3(12, 8, -11), Vector3(17, 5, -2), Vector3(12, 3, 10), Vector3(0, 0.9, 4.5)]

var game: Object
var marks := {}


func _initialize() -> void:
	var minutes := 60.0
	seed(1)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--minuten="):
			minutes = float(argument.trim_prefix("--minuten="))
		if argument.begins_with("--los="):
			seed(int(argument.trim_prefix("--los=")))
	await process_frame
	game = (load("res://nachtzug.gd") as GDScript).new()
	root.add_child(game as Node)
	await physics_frame
	game.player.set_physics_process(false)  # läuft durch alles hindurch, nur der Weg zählt
	var next := 60.0
	while game.clock < minutes * 60.0 and game.debt > 0:
		await _turn()
		if game.clock > next:
			next += 120.0
			print("%5.1f min  %6d €  verdient %7d  Bahnen %d  Strom %d/%d  Gäste %d  Schritt %d  Halt %d" % [game.clock / 60.0, game.money + game.purse, game.earned, game.cargo.filter(func(piece: Object) -> bool: return piece.owned).size(), game.load_now(), game.capacity, game.guests.size(), game.step, game.halts])
	mark("Schulden weg" if game.debt <= 0 else "NICHT FERTIG")
	quit()


func mark(what: String) -> void:
	if not marks.has(what):
		marks[what] = true
		print("%5.1f min  * %s" % [game.clock / 60.0, what])


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


## Läuft mit 6,5 m/s hin und braucht einen Moment zum Greifen.
func go(to: Vector3) -> void:
	var player: Player = game.player
	to.y = 0.0
	while player.position.distance_to(to) > 0.3 and player.seat == null:
		player.position = player.position.move_toward(to, 6.5 / 60.0)
		player.velocity = Vector3.ZERO
		await physics_frame
	await wait(0.4)


func to_train(x: float) -> void:
	await go(Vector3(x, 0, -23.2))


func _turn() -> void:
	var out: Array = game.cargo.filter(func(piece: Object) -> bool: return piece.out)
	if game.dawn:
		for piece: Object in out:
			await to_train(game._x_of(piece.slot))
			game.pack(piece)
		await wait(3)
		await to_train(28)
		game.depart()
		mark("Abfahrt %d" % game.halts)
		while game.driving:
			await physics_frame
		return
	for i in game.cargo.size():
		var piece: Object = game.cargo[i]
		if piece.owned and not piece.out:
			await to_train(game._x_of(piece.slot))
			await go(SPOTS[i] + Vector3(0, 0, piece.reach + 1.5))
			game.unpack(piece, SPOTS[i])
			await wait(2.5)
			mark("%s steht" % piece.ride.title)
			if piece.ride == game.coaster_ride and not game.coaster.closed:
				for spot in TRACK:
					game.coaster.plan(spot)
					while game.money < 60:
						await _collect()
						await wait(1)
					game.coaster.place()
					await wait(3)
				mark("Achterbahn %s" % ("fertig" if game.coaster.closed else "OFFEN, %d €" % game.money))
			return
	if game.officer != null and game.tent.out and not game.covered and not game._looked:
		await go(SPOTS[2] + Vector3(-2.7, 0, 4.4))
		if not game.covered:
			game.cover(true)
		return
	if game.officer == null and game.covered:
		await go(SPOTS[2] + Vector3(-2.7, 0, 4.4))
		if game.covered:
			game.cover(false)
		return
	for piece: Object in out:
		if piece.ride.broken:
			await go(piece.ride.till.global_position + Vector3(0, 0, 1.2))
			game.work(piece.ride, game.player)
	if game.blackout:
		await to_train(25)
		for piece: Object in out:
			piece.ride.level = 1
		game.blackout = false
	var price := _wish()
	if price.cost <= game.money:
		await _buy(price)
		return
	var there := 0
	for piece: Object in out:
		there += piece.ride.box
	if there + game.purse >= mini(price.cost - game.money, maxi(12, game.earned / 6)):
		await _collect()
		return
	if game.cargo[0].grade == 0 and game.charge < 26.0:
		await go(SPOTS[0] + Vector3(-4.3, 0, 4.6))
		for i in 8:
			game.charge = minf(game.charge + 3.0, 32.0)
			await wait(0.3)
		return
	for coin: Dictionary in game.coins.duplicate():
		if game.coins.has(coin):
			await go(coin["node"].position)
	var near: Array = game.items.filter(func(item: Item) -> bool: return item.kind == &"flasche" and not item.held)
	if not near.is_empty() and game.money < 80:
		for item: Item in near.slice(0, 3):
			await go(item.global_position)
			if is_instance_valid(item):
				game.player.grab(item)
		await to_train(19.4)
		for item: Item in game.player.hands.duplicate():
			game._deposit(item)
		return
	await wait(1)


func _collect() -> void:
	for piece: Object in game.cargo:
		if piece.out and piece.ride.box > 0:
			await go(piece.ride.till.global_position + Vector3(0, 0, 1.2))
			game.work(piece.ride.till, game.player)
	await to_train(23.5)
	game.work(game._safe_body, game.player)


## Das Günstigste zuerst, Strom nur, wenn er fehlt.
func _wish() -> Dictionary:
	var best := {"what": &"schulden", "cost": game.debt}
	var next: Object = game._for_sale()
	if next != null and next.cost < best.cost:
		best = {"what": &"wagen", "cost": next.cost}
	for piece: Object in game.cargo:
		if piece.out and piece.grade < 4 and game.upgrade_cost(piece) < best.cost:
			best = {"what": &"ausbau", "cost": game.upgrade_cost(piece), "piece": piece}
	if game.load_now() + 3 > game.capacity:
		best = {"what": &"strom", "cost": game.dynamo_cost()}
	return best


func _buy(wish: Dictionary) -> void:
	match wish.what:
		&"wagen":
			await to_train(26.5)
			game.buy()
			await wait(3)
		&"strom":
			await to_train(25)
			game.spend(game.dynamo_cost())
			game.capacity += 3
		&"schulden":
			await to_train(22)
			game.pay_debt()
		&"ausbau":
			var piece: Object = wish.piece
			await go(piece.stars.global_position + Vector3(0, 0, 1.2))
			game.upgrade(piece)
			mark("%s Ausbau %d" % [piece.ride.title, piece.grade])
