class_name Fun
extends Node3D
## Alles, womit man herumtrödeln kann, ohne dass es muss: Dinge zum Werfen, Schubsen, Fahren, die Unfugliste.
## Die Buden selbst stehen in Booths. Der Gastgeber rechnet, was im Stand steckt (write/read), sehen alle.

## Art -> Name, Modell, Größe, Halbmesser, Gewicht, Sprungkraft, Pfandwert
const THINGS: Dictionary[StringName, Array] = {
	&"wurst_roh": ["rohe Wurst", &"", 1.0, 0.09, 0.3, 0.2, 0],
	&"wurst": ["Bratwurst", &"", 1.0, 0.09, 0.3, 0.2, 0],
	&"wurst_schwarz": ["schwarze Wurst", &"", 1.0, 0.09, 0.3, 0.2, 0],
	&"torte": ["Sahnetorte", &"torte", 1.0, 0.13, 0.4, 0.0, 0],
	&"banane": ["Banane", &"bananen", 0.8, 0.08, 0.2, 0.1, 0],
	&"rakete": ["Rakete", &"", 1.0, 0.09, 0.4, 0.1, 0],
	&"ente": ["Quietscheente", &"ente", 1.6, 0.16, 0.2, 0.75, 1],
	&"huhn": ["Gummihuhn", &"", 1.0, 0.13, 0.3, 0.6, 1],
	&"zwerg": ["Gartenzwerg", &"zwerg", 1.0, 0.17, 1.2, 0.1, 2],
	&"fisch": ["Fisch", &"", 1.0, 0.13, 0.6, 0.35, 2],
	&"goldfisch": ["GOLDFISCH", &"", 1.0, 0.13, 0.6, 0.35, 15],
	&"stiefel": ["alter Stiefel", &"stiefel", 1.0, 0.15, 0.6, 0.2, 1],
	&"dose": ["Blechdose", &"dose", 1.2, 0.09, 0.2, 0.4, 1],
	&"koffer": ["nasser Koffer", &"koffer", 0.7, 0.2, 1.5, 0.1, 8],
	&"wecker": ["Megafon", &"megafon", 1.1, 0.16, 0.5, 0.2, 2],
	&"boxball": ["Riesenball", &"ball", 2.4, 0.3, 0.3, 0.85, 0],
}
const KINDS: Array[StringName] = [&"flasche", &"ball", &"wurst_roh", &"wurst", &"wurst_schwarz", &"torte", &"banane", &"rakete", &"ente", &"huhn", &"zwerg", &"fisch", &"goldfisch", &"stiefel", &"dose", &"koffer", &"wecker", &"boxball"]
const MOST := 44  ## so viel liegt höchstens herum

## Name, Aufgabe, wie oft, Belohnung
const PRANKS: Array[Array] = [
	[&"schubs", "Schubs jemanden um (F)", 1, 3],
	[&"wurst", "Wirf 5 Hungrigen eine Bratwurst in den Mund", 5, 12],
	[&"lukas", "Lass beim Lukas die Glocke läuten", 1, 8],
	[&"torte", "Triff drei Gesichter mit Torte", 3, 10],
	[&"sofa", "Fahr mit dem Motorsofa 5 Leute um", 5, 12],
	[&"klo", "Kipp ein Klo um, in dem jemand sitzt", 1, 10],
	[&"huhn", "Gewinn eine Hühnerwette", 1, 10],
	[&"banane", "Lass jemanden auf einer Banane ausrutschen", 1, 8],
	[&"wippe", "Lass dich von der Wippe in die Luft werfen", 1, 6],
	[&"burg", "Hüpf 12-mal am Stück in der Hüpfburg", 1, 8],
	[&"rakete", "Triff jemanden mit einer Rakete", 1, 10],
	[&"angel", "Angel etwas, das kein Fisch ist", 1, 8],
	[&"band", "Mach Musik, bis 6 Leute tanzen", 1, 15],
	[&"foto", "Mach ein Foto mit Hut", 1, 6],
	[&"spuk", "Erschreck 3 Leute an der Geisterbahn", 3, 10],
	[&"streich", "Ruf vom Bahnhof aus jemanden an", 1, 5],
	[&"teich", "Fahr etwas in den Teich", 1, 12],
	[&"zwerge", "Finde alle 10 Gartenzwerge", 10, 60],
]
const HATS: Array[StringName] = [&"", &"party", &"cowboy", &"koch", &"krone", &"propeller", &"zylinder", &"zopf", &"glatze"]

var game: Node3D
var booths: Booths
var carts: Array[Cart] = []
var progress := PackedInt32Array()
var spots: Array[Dictionary] = []  ## wo Leute herumhängen
var walls: Array[Vector3] = []  ## x, z, Halbmesser: außen herum laufen
var panel: Unfug

var _hits := {}  ## Gegenstand -> schon getroffen
var _anger := 0.0
var _combo := 0
var _was_wet := false
var _wet_things := {}
var _body: Folk
var _last := Vector3.ZERO
static var _meats: Dictionary[StringName, StandardMaterial3D] = {}


func _init(what: Node3D) -> void:
	game = what
	name = "Unfug"
	process_physics_priority = -1
	progress.resize(PRANKS.size())


func _ready() -> void:
	booths = Booths.new(self)
	add_child(booths)
	_cart_sofa()
	_cart_chair()
	booths.build()
	for entry: Array in (game.clearing as Clearing).spots:
		add_spot(entry[0], entry[1], entry[2], ["Schön hier.", "Prost!", "Ach ja.", "Kalt heute."])
	walls.append_array((game.clearing as Clearing).walls)
	panel = Unfug.new(self)
	game.hud.add_child(panel)


## ---- Dinge ----

static func make(kind: StringName) -> Item:
	var facts: Array = THINGS[kind]
	var item := Item.new(kind, facts[3], facts[0], facts[6])
	item.mass = facts[4]
	item.physics_material_override.bounce = facts[5]
	match kind:
		&"wurst_roh", &"wurst", &"wurst_schwarz":
			sausage(item, {&"wurst_roh": 0.0, &"wurst": 10.0, &"wurst_schwarz": 25.0}[kind])
		&"fisch", &"goldfisch":
			var scales := Kit.paint(Color(0.45, 0.55, 0.62) if kind == &"fisch" else Color(1.0, 0.65, 0.1), 0.25, 0.5, 0.0 if kind == &"fisch" else 0.5)
			Kit.ball(item, 0.13, Vector3.ZERO, scales, Vector3(0.55, 0.95, 2.0))
			for part in 2:
				Kit.box(item, Vector3(0.03, 0.2, 0.13), Vector3(0, (part - 0.5) * 0.12, -0.31), scales, Vector3(40 - part * 80, 0, 0))
			Kit.box(item, Vector3(0.02, 0.1, 0.16), Vector3(0, 0.14, 0), scales, Vector3(-20, 0, 0))
			for side: float in [-1.0, 1.0]:
				Kit.ball(item, 0.03, Vector3(side * 0.055, 0.03, 0.17), Kit.paint(Color.WHITE, 0.3))
				Kit.ball(item, 0.015, Vector3(side * 0.078, 0.03, 0.185), Kit.paint(Color.BLACK, 0.3))
		&"huhn":
			var skin := Kit.paint(Color(0.95, 0.75, 0.3), 0.45)
			var red := Kit.paint(Color(0.85, 0.12, 0.1), 0.5)
			Kit.ball(item, 0.13, Vector3.ZERO, skin, Vector3(0.9, 0.9, 1.5))
			Kit.tube(item, 0.045, 0.3, Vector3(0, 0.08, 0.26), skin, Vector3(65, 0, 0))
			Kit.ball(item, 0.065, Vector3(0, 0.15, 0.4), skin)
			Kit.box(item, Vector3(0.02, 0.07, 0.1), Vector3(0, 0.22, 0.4), red)
			Kit.tube(item, 0.03, 0.08, Vector3(0, 0.14, 0.48), Kit.paint(Color(1, 0.5, 0.1), 0.5), Vector3(90, 0, 0), 0.0)
			for side: float in [-1.0, 1.0]:
				Kit.tube(item, 0.02, 0.24, Vector3(side * 0.06, -0.06, -0.26), Kit.paint(Color(1, 0.5, 0.1), 0.5), Vector3(75, 0, 0))
		&"rakete":
			Kit.tube(item, 0.06, 0.34, Vector3.ZERO, Kit.paint(Color(0.85, 0.12, 0.15), 0.4), Vector3(90, 0, 0))
			Kit.tube(item, 0.062, 0.06, Vector3(0, 0, 0.05), Kit.paint(Color(1.0, 0.85, 0.3), 0.4), Vector3(90, 0, 0))
			Kit.tube(item, 0.085, 0.16, Vector3(0, 0, 0.24), Kit.paint(Color(0.2, 0.4, 0.9), 0.4), Vector3(90, 0, 0), 0.0)
			Kit.tube(item, 0.012, 0.8, Vector3(0, -0.06, -0.3), Kit.skin("dielen", Color(0.8, 0.6, 0.4)), Vector3(90, 0, 0))
			var trail := CPUParticles3D.new()
			trail.name = "Schweif"
			trail.emitting = false
			trail.amount = 60
			trail.lifetime = 0.7
			trail.local_coords = false
			trail.spread = 25
			trail.gravity = Vector3(0, -1, 0)
			trail.initial_velocity_max = 1.4
			trail.color = Color(1.0, 0.65, 0.25)
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * 0.22
			trail.mesh = quad
			trail.material_override = Kit.puff(true)
			item.add_child(trail)
		_:
			Props.one(item, facts[1], Vector3(0, -float(facts[3]), 0), Vector3.ZERO, facts[2])
	return item


## Von roh (0) über goldbraun (10) bis Kohle (25).
static func meat(cooked: float) -> StandardMaterial3D:
	var step := clampi(int(cooked / 2.5), 0, 9)
	var raw := Color(0.9, 0.55, 0.5)
	var good := Color(0.55, 0.24, 0.08)
	return Kit.paint(raw.lerp(good, step / 4.0) if step < 5 else good.lerp(Color(0.03, 0.025, 0.02), (step - 4) / 5.0), 0.35)


static func sausage(parent: Node3D, cooked: float) -> void:
	var look := meat(cooked)
	Kit.tube(parent, 0.05, 0.26, Vector3.ZERO, look, Vector3(90, 0, 0))
	Kit.ball(parent, 0.05, Vector3(0, 0, 0.13), look)
	Kit.ball(parent, 0.05, Vector3(0, 0, -0.13), look)


func give(kind: StringName) -> void:
	var who: Player = game.player
	if who.hands.size() >= who.capacity:
		game.say("Hände voll")
		return
	var item := throw_in(kind, who.position + Vector3(0, 1, 0))
	who.grab(item)


func throw_in(kind: StringName, at: Vector3, speed := Vector3.ZERO) -> Item:
	var loose := (game.items as Array).filter(func(item: Item) -> bool: return not item.held and item.kind != &"flasche")
	if loose.size() >= MOST:
		game.drop(loose[0])
	var item: Item = game.make_item(kind)
	game.add_item(item, at)
	item.linear_velocity = speed
	return item


## Was am Anfang herumliegt.
func scatter() -> void:
	if game.place != 0:
		return
	for entry: Array in [[&"ente", 14.2, -6.0], [&"ente", 45.6, 7.6], [&"boxball", 26.0, -8.0], [&"boxball", -24.5, 1.5], [&"huhn", 21.6, 7.4], [&"huhn", -9.0, 8.6], [&"zwerg", 16.4, -20.3], [&"wecker", 25.0, 11.6], [&"banane", 34.2, 5.4], [&"dose", 23.0, 9.6], [&"dose", -27.6, 8.4], [&"stiefel", -34.0, 13.0], [&"ente", 47.0, -14.6], [&"boxball", 31.0, 16.8]]:
		throw_in(entry[0], Vector3(entry[1], 0.8, entry[2]))


## ---- Rechnen (nur beim Gastgeber) ----

func run(delta: float) -> void:
	_anger = maxf(0.0, _anger - delta * 0.12)
	if game.place == 0:
		_drive_carts(delta)
		booths.run(delta)
	_fly_items(delta)
	_ram(delta)
	_slip()


func _drive_carts(delta: float) -> void:
	for cart in carts:
		var driver := driver_of(cart)
		if driver == 0:
			cart.idle(delta)
			cart.goal = cart.transform
		elif driver > 1:
			cart.chase(delta)
		if in_water(cart.position) and cart.position.y < 0.3:
			if cart.wet_for == 0.0:
				splash(cart.position, 40)
				did(&"teich")
			cart.wet_for += delta
			if cart.wet_for > 2.2:
				game.say("Blubb. %s steht wieder am Start." % cart.title)
				if driver > 1:
					game.coop.cart_home.rpc_id(driver, carts.find(cart))
				cart.reset()
				cart.wet_for = 0.0
		else:
			cart.wet_for = 0.0


## 0 niemand, 1 der Gastgeber, sonst die Nummer des Mitspielers.
func driver_of(cart: Cart) -> int:
	if game.player.seat == cart.seats[0]:
		return 1 if game.coop == null else game.coop.me()
	if game.coop != null:
		for mate: Coop.Mate in game.coop.mates.values():
			if (mate.player.seat if mate.player != null else mate.seat) == cart.seats[0]:
				return mate.id
	return 0


func manned(cart: Cart) -> bool:
	return cart.seats.any(func(seat: Node3D) -> bool: return game.taken(seat))


func _ram(_delta: float) -> void:
	for cart in carts:
		if absf(cart.speed) < 3.0:
			continue
		for guest: Folk in game.guests:
			if _can_hit(guest) and guest.position.distance_to(cart.position) < 1.75:
				var out := (guest.position - cart.position).normalized()
				knock(guest, cart.global_basis.z * cart.speed * 0.9 + out * 3.0 + Vector3(0, 5.0 + absf(cart.speed) * 0.35, 0), ["MEIN BEIN!", "GEISTERSOFA!", "HEY!", "FÜHRERSCHEIN?!"])
				did(&"sofa")


func _can_hit(guest: Folk) -> bool:
	if guest.data.get("fly") != null or guest.position.y < -0.5:
		return false
	var ride: Object = guest.data.get("ride")
	return ride == null or not guest in ride.riders


## Fliegendes trifft Leute.
func _fly_items(delta: float) -> void:
	for item: Item in (game.items as Array).duplicate():
		if item.held or not is_instance_valid(item):
			_hits.erase(item)
			_wet_things.erase(item)
			continue
		var speed := item.linear_velocity.length()
		if item.kind == &"rakete" and (item.has_meta(&"an") or speed > 5.0):
			_rocket(item, delta)
			continue
		if item.position.y < 0.35 and in_water(item.position):
			if not _wet_things.has(item):
				_wet_things[item] = true
				splash(item.position, 12)
			item.linear_velocity *= 1.0 - delta * 2.0
		if speed < 3.4 or _hits.has(item):
			continue
		var meal := String(item.kind).begins_with("wurst")
		for guest: Folk in game.guests:
			var gap := item.position - guest.position
			if _can_hit(guest) and Vector2(gap.x, gap.z).length() < (0.62 if meal else 0.5) and gap.y > 0.2 and gap.y < 2.0:
				_hits[item] = true
				_struck(guest, item)
				break
		if item.kind == &"torte" and not _hits.has(item):
			for who: Player in everyone():
				if item.position.distance_to(who.position + Vector3(0, 1.3, 0)) < 0.6 and item.position.distance_to(game.player.position) < 60.0 and speed > 4.0 and item.has_meta(&"alt"):
					_hits[item] = true
					game.cream(who)
					Kit.pop(game, item.position, Color(1.0, 0.95, 0.88), 26, 4.0)
					game.drop.call_deferred(item)
			item.set_meta(&"alt", true)


func _struck(guest: Folk, item: Item) -> void:
	var push := item.linear_velocity * 0.45 + Vector3(0, 3.2, 0)
	match item.kind:
		&"wurst", &"wurst_roh", &"wurst_schwarz":
			game.drop(item)
			Kit.noise(game, "schmatz", 2.0, 1.0, guest.position)
			var good := item.kind == &"wurst"
			game.earn(roundi((2 if good else 1) * game.pay), guest.position + Vector3(0, 2.2, 0))
			speak(guest, ["MJAM!", "Mmmh!", "LECKER!", "Nochmal!"].pick_random() if good else (["BÄH, ROH!", "Die lebt noch!"].pick_random() if item.kind == &"wurst_roh" else ["Knusprig.", "Schmeckt nach Kohle."].pick_random()))
			did(&"wurst")
			leave_spot(guest)
			if item.kind == &"wurst_roh":
				flee(guest, guest.position - Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
			else:
				guest.path.clear()
				guest.data["do"] = {"what": "isst", "time": 3.0}
		&"torte":
			game.drop(item)
			guest.splat(true)
			Kit.pop(game, guest.position + Vector3(0, 1.5, 0), Color(1.0, 0.95, 0.88), 26, 4.0)
			Kit.noise(game, "schmatz", 3.0, 0.7, guest.position)
			speak(guest, ["Pfffft!", "SAHNE!", "Ist das Erdbeer?", "NA WARTE!"].pick_random())
			did(&"torte")
		&"boxball", &"zwerg", &"koffer", &"ball":
			knock(guest, push + Vector3(0, 1.5, 0), ["AUA!", "Foul!", "Wer war das?"])
		_:
			Kit.noise(game, "quietsch" if item.kind in [&"ente", &"huhn"] else "knock", 0.0, 1.0, guest.position)
			speak(guest, ["Aua!", "Hey!", "Ein %s?!" % item.title, "Lass das!"].pick_random())


func _rocket(item: Item, delta: float) -> void:
	if not item.has_meta(&"an"):
		item.set_meta(&"an", 0.0)
		item.gravity_scale = 0.0
		item.linear_velocity = item.linear_velocity.normalized() * 15.0
		item.angular_velocity = Vector3.ZERO
		Kit.noise(game, "rakete", 0.0, 1.3, item.position)
	var age: float = item.get_meta(&"an") + delta
	item.set_meta(&"an", age)
	var way := item.linear_velocity
	if way.length() > 1.0:
		item.linear_velocity = way.normalized() * 17.0 + Vector3(sin(age * 23.0), cos(age * 19.0), 0) * 0.8
		item.look_at(item.global_position - way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)
	var near := age > 0.12 and (game.guests as Array).any(func(guest: Folk) -> bool: return _can_hit(guest) and Vector2(guest.position.x - item.position.x, guest.position.z - item.position.z).length() < 0.8 and item.position.y - guest.position.y < 2.4)
	if age > 1.5 or near or age > 0.1 and way.length() < 9.0:
		var at := item.position
		game.drop(item)
		boom(at)


func boom(at: Vector3, hard := 1.0) -> void:
	for color: Color in [Color(1.0, 0.4, 0.3), Color(1.0, 0.85, 0.35), Color(0.4, 0.8, 1.0)]:
		Kit.pop(game, at, color, 34, 11.0)
	Kit.noise(game, "bumm", 5.0, 1.0, at)
	for guest: Folk in game.guests:
		if _can_hit(guest) and guest.position.distance_to(at) < 3.6:
			var out := (guest.position + Vector3(0, 0.6, 0) - at).normalized()
			knock(guest, out * 6.5 * hard + Vector3(0, 6.5, 0), ["WUUUSCH!", "FEUERWERK!", "MEINE HAARE!"])
			did(&"rakete")
	for who: Player in everyone():
		if who.seat == null and who.position.distance_to(at) < 3.2:
			game.hurl(who, (who.position + Vector3(0, 0.8, 0) - at).normalized() * 7.0 + Vector3(0, 6, 0))


## Bananen am Boden.
func _slip() -> void:
	for item: Item in (game.items as Array).duplicate():
		if item.kind != &"banane" or item.held or item.linear_velocity.length() > 1.0 or item.position.y > 0.5:
			continue
		var slipped := false
		for guest: Folk in game.guests:
			if not slipped and _can_hit(guest) and not guest.path.is_empty() and guest.position.distance_to(item.position) < 0.55:
				knock(guest, guest.global_basis.z * 4.0 + Vector3(0, 5.5, 0), ["HUIII!", "BANANE!", "Klischee!"])
				did(&"banane")
				slipped = true
		for who: Player in everyone():
			if not slipped and who.seat == null and who.position.distance_to(item.position) < 0.5 and Vector2(who.velocity.x, who.velocity.z).length() > 3.0:
				game.hurl(who, Vector3(who.velocity.x, 6.0, who.velocity.z) * 1.1)
				slipped = true
		for cart in carts:
			if not slipped and absf(cart.speed) > 3.0 and cart.position.distance_to(item.position) < 1.2:
				Kit.noise(game, "quietsch", 0.0, 0.6, item.position)
				cart.rotation.y += PI
				slipped = true
		if slipped:
			game.drop(item)


func everyone() -> Array[Player]:
	var list: Array[Player] = [game.player]
	if game.coop != null:
		for mate: Coop.Mate in game.coop.playing():
			if mate.player != game.player:
				list.append(mate.player)
	return list


## ---- Leute ----

func knock(guest: Folk, push: Vector3, shouts: Array) -> void:
	leave_spot(guest)
	guest.pose = &""
	guest.path.clear()
	if guest.data.get("ride") != null:
		guest.data["ride"] = null
		guest.data.erase("arrived")
	guest.data["fly"] = push
	guest.data["shout"] = shouts.pick_random()
	if not guest.data.has("leer"):  # wer einmal lag, hat nichts mehr in den Taschen
		guest.data["leer"] = true
		game.lose_coin(guest.position + Vector3(0, 1, 0), push)
	Kit.noise(game, ["grunt_1", "grunt_2"].pick_random(), 0.0, 1.6, guest.position)


## Nach dem Aufprall.
func landed(guest: Folk) -> void:
	if in_water(guest.position):
		splash(guest.position, 30)
		speak(guest, ["KALT!", "BLUBB!", "Ich hab nichts an... trocken!"].pick_random())
		var out := (guest.position - Clearing.POND) * Vector3(1, 0, 1)
		out = out.normalized() if out.length() > 0.2 else Vector3(-1, 0, 0)
		guest.path = [Clearing.POND + Vector3(out.x * (Clearing.POND_SIZE.x + 1.4), 0, out.z * (Clearing.POND_SIZE.y + 1.4))] as Array[Vector3]
		guest.data["do"] = {"what": "schwimmt", "time": 0.5}
		return
	guest.data["do"] = {"what": "liegt", "time": randf_range(0.9, 1.7)}
	speak(guest, guest.data.get("shout", ["NOCHMAL!", "WUHUUU!", "Mein Hut!", "Schneller!"].pick_random()))
	guest.data.erase("shout")


func flee(guest: Folk, from: Vector3) -> void:
	leave_spot(guest)
	var away := (guest.position - from) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0)
	var to := guest.position + away * 9.0
	guest.path = [Vector3(clampf(to.x, -38, 58), 0, clampf(to.z, -18, 15))] as Array[Vector3]
	guest.pace = 5.5
	guest.arms_up = true
	guest.data["do"] = {"what": "flieht", "time": 0.4}


func speak(guest: Folk, text: String) -> void:
	guest.speak(text)
	if game.coop != null and game.coop.hosting:
		game.coop.tell(&"blase", [guest.data.get("no", 0), text])


func add_spot(at: Vector3, focus: Vector3, pose: StringName, says: Array, what := &"") -> Dictionary:
	var spot := {"at": at, "look": focus, "pose": pose, "says": says, "who": null, "what": what}
	spots.append(spot)
	return spot


func leave_spot(guest: Folk) -> void:
	var act: Variant = guest.data.get("do")
	if act != null and act.get("spot") != null:
		act["spot"]["who"] = null
		guest.position.y = 0.0
	guest.data.erase("do")
	guest.pose = &""
	guest.arms_up = false
	guest.pace = 2.0


## Schickt jemanden irgendwohin, wo es etwas zu sehen gibt.
func tempt(guest: Folk, at_once := false) -> bool:
	if game.place != 0:
		return false
	var free := spots.filter(func(spot: Dictionary) -> bool: return spot["who"] == null and (spot["what"] != &"buehne" or booths.playing > 0))
	if free.is_empty():
		return false
	var spot: Dictionary = free.pick_random()
	for i in 2:  # lieber dahin, wo was los ist
		var other: Dictionary = free.pick_random()
		if other["what"] in [&"buehne", &"hunger"]:
			spot = other
	spot["who"] = guest
	guest.data["do"] = {"what": "hockt", "time": randf_range(9.0, 26.0), "spot": spot, "there": false}
	if at_once:
		guest.position = spot["at"]
		guest.path.clear()
	else:
		var goal: Vector3 = spot["at"] * Vector3(1, 0, 1)
		guest.path = game._around(guest.position, goal)
	return true


## true: Jemand ist mit Unfug beschäftigt und fährt gerade nichts.
func busy(guest: Folk, delta: float) -> bool:
	var act: Variant = guest.data.get("do")
	if act == null:
		return false
	match act["what"]:
		"liegt":
			act["time"] -= delta
			guest.rotation.x = -PI / 2.0
			guest.position.y = 0.25
			if act["time"] <= 0.0:
				guest.rotation.x = 0.0
				guest.position.y = 0.0
				leave_spot(guest)
			return true
		"schwimmt":
			guest.pace = 1.6
			guest.arms_up = true
			guest.position.y = -0.75 if in_water(guest.position) else 0.0
			var on := guest.walk(delta)
			guest.position.y = -0.75 if in_water(guest.position) else 0.0
			if not on:
				guest.splat(false)
				leave_spot(guest)
			return true
		"isst":
			guest.pose = &"isst"
			guest.walk(delta)
			act["time"] -= delta
			if act["time"] <= 0.0:
				leave_spot(guest)
			return true
		"flieht":
			if not guest.walk(delta):
				act["time"] -= delta
				if act["time"] <= 0.0:
					leave_spot(guest)
			return true
	var spot: Dictionary = act["spot"]
	if game.dawn:
		leave_spot(guest)
		return false
	if guest.walk(delta):
		return true
	if not act["there"]:
		act["there"] = true
		guest.position = spot["at"]
		guest.face(spot["look"])
		guest.pose = spot["pose"]
		if spot["what"] == &"klo":
			guest.position.y = -4.0
	act["time"] -= delta
	if spot["what"] == &"burg":
		guest.position.y = 0.5 + absf(sin(act["time"] * 3.2)) * 0.9
		guest.arms_up = sin(act["time"] * 1.3) > 0.0
	elif spot["what"] == &"buehne" and booths.playing == 0:
		act["time"] = 0.0
	if randf() < delta * 0.09 and not spot["says"].is_empty():
		speak(guest, spot["says"].pick_random())
	if act["time"] <= 0.0:
		if spot["pose"] == &"sitzt" or spot["what"] == &"klo":  # aufstehen heißt: neben den Sitz treten
			var out: Vector3 = (spot["look"] - spot["at"]) * Vector3(1, 0, 1)
			guest.position += out.normalized() * 0.5
		leave_spot(guest)
		guest.data["left"] -= int(randf() < 0.35)
		return false
	return true


func shove() -> void:
	var who: Player = game.player
	if who.seat != null:
		return
	var ahead := -who.global_basis.z
	var from := who.position
	var best: Folk = null
	for guest: Folk in game.guests + ([game.officer] if game.officer != null else []):
		var gap := (guest.position - from) * Vector3(1, 0, 1)
		if (guest == game.officer or _can_hit(guest)) and gap.length() < 2.3 and gap.normalized().dot(ahead) > 0.55 and (best == null or gap.length() < best.position.distance_to(from)):
			best = guest
	if best != null and best == game.officer:
		speak(best, "DAS WAR EIN TÄTLICHER ANGRIFF!")
		game.fine("Beamtenschubsen")
		return
	if best != null:
		_anger += 1.0
		if _anger > 6.0:
			_anger = 2.0
			speak(best, "JETZT REICHT'S!")
			game.hurl(who, -ahead * 9.0 + Vector3(0, 8, 0))
			return
		knock(best, ahead * 7.0 + Vector3(0, 4.5, 0), ["HEY!", "Unverschämt!", "Mein Rücken!", "Das sag ich Mama!", "HILFE!"])
		did(&"schubs")
		return
	for other: Player in everyone():
		var gap := other.position - from
		if other != who and other.seat == null and gap.length() < 2.4 and gap.normalized().dot(ahead) > 0.5:
			game.hurl(other, ahead * 8.0 + Vector3(0, 5, 0))
			Kit.noise(game, "grunt_1", 0.0, 0.9, other.position)
			return
	for cart in carts:
		if cart.position.distance_to(from) < 2.6 and driver_of(cart) == 0:
			cart.velocity = ahead * 6.0 + Vector3(0, 2, 0)
			cart.speed = ahead.dot(cart.global_basis.z) * 7.0
			return
	booths.shove(from, ahead)


## ---- Unfugliste ----

func did(what: StringName, count := 1) -> void:
	for i in PRANKS.size():
		if PRANKS[i][0] != what or progress[i] >= PRANKS[i][2]:
			continue
		progress[i] = mini(progress[i] + count, PRANKS[i][2])
		if progress[i] >= PRANKS[i][2]:
			game.earn(PRANKS[i][3], game.player.position + Vector3(0, 2.2, 0) - game.player.global_basis.z)
			Kit.noise(game, "swell", 2.0)
			if done() == PRANKS.size():
				game.say("UNFUGLISTE VOLL. Ihr seid offiziell eine Plage.", 7.0)
				for k in 6:
					boom(game.player.position + Vector3(randf_range(-9, 9), 12, randf_range(-9, 9)))
			else:
				game.say("UNFUG ERLEDIGT!  +%d €" % PRANKS[i][3], 3.0)


func done() -> int:
	var count := 0
	for i in PRANKS.size():
		count += int(progress[i] >= PRANKS[i][2])
	return count


## ---- Wasser ----

func in_water(at: Vector3) -> bool:
	return game.place == 0 and at.y < 0.36 and Vector2((at.x - Clearing.POND.x) / Clearing.POND_SIZE.x, (at.z - Clearing.POND.z) / Clearing.POND_SIZE.y).length() < 0.97


func splash(at: Vector3, count: int) -> void:
	Kit.pop(game, Vector3(at.x, 0.15, at.z), Color(0.55, 0.75, 0.95), count, 5.0)
	Kit.noise(game, "splash", 0.0, 1.0, at)


## ---- Auf jedem Rechner ----

func _physics_process(delta: float) -> void:
	_mirror(delta)
	if game.place != 0 or game.frozen():
		return
	var me: Player = game.player
	var key: bool = not game.paused
	for cart in carts:
		if me.seat == cart.seats[0] and game.acting == null:
			if key and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				cart.gas = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
				cart.steer = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
			cart.drive(delta)
		elif game.guest():
			cart.chase(delta)
		cart.show_motion(delta, manned(cart))
	booths.animate(delta)
	for item: Item in game.items:
		if item.kind == &"rakete":
			(item.get_node(^"Schweif") as CPUParticles3D).emitting = not item.held and (item.has_meta(&"an") or game.guest() and item.position.y > 0.4)
	_wade(me, delta)
	_bounce(me)


## Der eigene Körper: für Fotos und als Schatten am Boden, durch die eigenen Augen unsichtbar.
func _mirror(delta: float) -> void:
	var me: Player = game.player
	if game.acting != null:
		return
	if _body == null or _body.hat != game.my_hat:
		if _body == null:
			_body = Folk.new(game.my_color(), &"")
			game.add_child(_body)
			_body.scale = Vector3.ONE * 1.12
			_last = me.position
			me.camera.cull_mask &= ~(1 << 10)
		_body.wear(game.my_hat)
		for part: Node in _body.find_children("*", "VisualInstance3D", true, false):
			(part as VisualInstance3D).layers = 1 << 10
	_body.pose = &"sitzt" if me.seat != null else &""
	if me.seat != null:
		_body.global_transform = Transform3D(me.seat.global_basis.orthonormalized(), me.seat.global_position)
		_body.pose = &"spielt" if me.seat.has_meta(&"musik") else &"sitzt"
	else:
		_body.position = me.position
		_body.rotation = Vector3(0, me.rotation.y + PI, 0)
	_body.stride(delta, ((me.position - _last) * Vector3(1, 0, 1)).length() if me.seat == null else 0.0)
	_last = me.position


func _wade(me: Player, delta: float) -> void:
	var wet := me.seat == null and in_water(me.position)
	if wet and not _was_wet:
		Kit.noise(game, "splash", 0.0, 1.0, me.position)
		Kit.pop(game, me.position, Color(0.55, 0.75, 0.95), 24, 4.5)
	_was_wet = wet
	me.wade = move_toward(me.wade, float(wet), delta * 4.0)


func _bounce(me: Player) -> void:
	var gap := me.position - Booths.CASTLE
	var inside := me.seat == null and absf(gap.x) < 2.7 and absf(gap.z) < 2.7
	if inside and me.is_on_floor() and me.position.y > 0.3:
		_combo += 1
		me.velocity.y = minf(6.0 + _combo * 0.45, 11.0)
		me.shake = 0.0
		Kit.noise(game, "plopp", -2.0, 0.55 + _combo * 0.02, me.position)
		if _combo == 12:
			if game.guest():
				game.coop.ask(&"unfug", &"burg")
			else:
				did(&"burg")
	elif not inside and me.is_on_floor():
		_combo = 0


func write() -> Array:
	var places := PackedFloat32Array()
	for cart in carts:
		var turn := cart.goal.basis.get_euler()
		places.append_array([cart.goal.origin.x, cart.goal.origin.y, cart.goal.origin.z, turn.x, turn.y, cart.speed])
	return [progress, places, booths.write()]


func read(state: Array) -> void:
	progress = state[0]
	var places: PackedFloat32Array = state[1]
	for i in carts.size():
		if game.player.seat == carts[i].seats[0]:
			continue
		var k := i * 6
		carts[i].goal = Transform3D(Basis.from_euler(Vector3(places[k + 3], places[k + 4], 0)), Vector3(places[k], places[k + 1], places[k + 2]))
		carts[i].speed = places[k + 5]
	booths.read(state[2])


## ---- Fahrzeuge ----

func _enter(cart: Cart) -> Callable:
	return func(by: Player) -> void:
		for seat in cart.seats:
			if not game.taken(seat):
				game.sit_on(seat, by)
				return
		game.say("Alles besetzt")


func _cart_sofa() -> void:
	var sofa := Cart.new("Motorsofa", Vector3(2.0, 0.55, 1.0), [Vector3(0.5, 0.42, 0.1), Vector3(-0.5, 0.42, 0.1), Vector3(0, 0.95, -0.42)] as Array[Vector3])
	sofa.home = Vector3(10.4, 0.1, 8.0)
	sofa.home_yaw = deg_to_rad(125)
	var body := sofa.look()
	Props.one(body, &"sofa2", Vector3(0, 0.2, 0))
	var mold := Mold.new(body)
	var iron := Kit.skin("rost", Color(0.5, 0.45, 0.45), 1.0, 0.6)
	var black := Kit.paint(Color(0.05, 0.05, 0.05), 0.8)
	mold.box(Vector3(2.1, 0.1, 1.0), Vector3(0, 0.22, 0), iron)
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.42, 0.42]:
			mold.tube(0.2, 0.16, Vector3(x, 0.2, z), black, Vector3(0, 0, 90))
			mold.tube(0.09, 0.18, Vector3(x, 0.2, z), Kit.paint(Color(0.9, 0.7, 0.2), 0.3, 0.7), Vector3(0, 0, 90))
	mold.box(Vector3(0.7, 0.4, 0.4), Vector3(0, 0.5, -0.72), iron)  # Motor
	for i in 5:  # Flammen auf der Rückseite, macht schneller
		mold.box(Vector3(0.4, 0.5, 0.04), Vector3(-0.8 + i * 0.4, 0.78, -0.53), Looks.red if i % 2 == 0 else Looks.cream)
		mold.tube(0.13, 0.45, Vector3(-0.8 + i * 0.4, 0.86, -0.555), Looks.gold, Vector3.ZERO, 0.0, 3)
	mold.box(Vector3(2.04, 0.06, 0.08), Vector3(0, 1.04, -0.53), Looks.gold)
	mold.box(Vector3(2.04, 0.06, 0.08), Vector3(0, 0.52, -0.53), Looks.gold)
	for x: float in [-0.9, 0.9]:
		mold.ball(0.08, Vector3(x, 0.38, -0.56), Kit.paint(Color(1.0, 0.12, 0.08), 0.3, 0.0, 4.0), Vector3(1.2, 1, 0.6), 10)
	mold.box(Vector3(1.9, 0.03, 0.8), Vector3(0, 0.16, 0), Kit.paint(Color(0.2, 1.0, 0.9), 0.5, 0.0, 3.0))  # Unterbodenlicht
	for i in 3:
		mold.tube(0.07, 0.34, Vector3(-0.2 + i * 0.2, 0.82, -0.72), Kit.paint(Color(0.6, 0.6, 0.62), 0.25, 0.9))
	mold.rod(Vector3(0.45, 0.5, -0.8), Vector3(0.85, 0.75, -1.05), 0.05, iron)
	mold.rod(Vector3(0.5, 0.25, 0.5), Vector3(0.5, 0.95, 0.75), 0.03, iron)  # Lenkrad
	mold.done()
	var wheel := Kit.ring(body, 0.15, 0.19, Vector3(0.5, 0.97, 0.76), black, Vector3(55, 0, 0))
	wheel.name = "Lenkrad"
	for x: float in [-0.85, 0.85]:
		Kit.ball(body, 0.1, Vector3(x, 0.42, 0.52), Kit.paint(Color(1.0, 0.92, 0.7), 0.2, 0.0, 5.0), Vector3(1, 1, 0.5))
	Kit.spot(body, Vector3(0, 0.6, 0.6), Vector3(0, 0.1, 6), Color(1.0, 0.92, 0.75), 4.0, 14.0, 32.0, false)
	Kit.lamp(body, Vector3(0, 0.12, 0), Color(0.2, 1.0, 0.9), 1.6, 2.6)
	Kit.lamp(body, Vector3(0, 1.5, -1.5), Color(1.0, 0.75, 0.5), 0.7, 2.6)
	Kit.sign(body, "RUM 1", Vector3(0, 0.36, -0.94), 0.16, Color(1, 1, 0.9), Vector3(0, 180, 0))
	sofa.exhaust(Vector3(0.85, 0.78, -1.1))
	_add_cart(sofa)


func _cart_chair() -> void:
	var chair := Cart.new("Raketenstuhl", Vector3(0.75, 0.6, 1.0), [Vector3(0, 0.42, 0.0)] as Array[Vector3])
	chair.top = 15.0
	chair.push = 11.0
	chair.turning = 2.6
	chair.home = Vector3(-21.5, 0.1, 7.6)
	chair.home_yaw = deg_to_rad(150)
	var body := chair.look()
	Props.one(body, &"rollstuhl", Vector3.ZERO, Vector3(0, 0, 0))
	for x: float in [-0.22, 0.22]:
		Kit.tube(body, 0.11, 0.7, Vector3(x, 0.62, -0.52), Kit.paint(Color(0.85, 0.12, 0.12), 0.35), Vector3(82, 0, 0))
		Kit.tube(body, 0.115, 0.22, Vector3(x, 0.67, -0.1), Kit.paint(Color(0.95, 0.9, 0.8), 0.35), Vector3(82, 0, 0), 0.0)
		Kit.tube(body, 0.09, 0.14, Vector3(x, 0.57, -0.92), Kit.paint(Color(0.1, 0.1, 0.1), 0.5), Vector3(82, 0, 0), 0.13)
	chair.exhaust(Vector3(0, 0.58, -1.05), true)
	_add_cart(chair)


func _add_cart(cart: Cart) -> void:
	add_child(cart)
	carts.append(cart)
	cart.set_meta(&"hinsetzen", true)
	Kit.usable(cart, func() -> String: return "" if game.player.seat != null else "%s fahren" % cart.title if not game.taken(cart.seats[0]) else "mitfahren", _enter(cart))


## Tasten, solange jemand auf etwas sitzt, das keine Bahn ist.
func seat_key(code: Key) -> void:
	var who: Player = game.player
	var seat := who.seat
	match code:
		KEY_SPACE:
			game.stand_up()
		KEY_E:
			if seat.has_meta(&"cart"):
				Kit.noise(game, "hupe", 2.0, 1.0, who.position)
				for guest: Folk in game.guests:
					if _can_hit(guest) and guest.position.distance_to(who.position) < 5.0 and guest.data.get("do") == null and randf() < 0.5:
						speak(guest, "RUHE!")
			else:
				game.stand_up()


## Die Liste am rechten Rand.
class Unfug extends PanelContainer:
	var fun: Fun
	var all := false
	var _text := Hud.text("", 18)
	var _head := Hud.text("UNFUG", 22, Color(1.0, 0.75, 0.3))
	var _shown := ""

	func _init(what: Fun) -> void:
		fun = what
		add_theme_stylebox_override("panel", Hud.plate(Color(0.05, 0.035, 0.06, 0.74), Color(1.0, 0.7, 0.3, 0.35)))
		set_anchors_preset(Control.PRESET_TOP_RIGHT)
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
		offset_right = -18
		offset_top = 16
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var column := VBoxContainer.new()
		add_child(column)
		column.add_child(_head)
		column.add_child(_text)
		_text.add_theme_constant_override("line_spacing", 4)

	func _unhandled_key_input(event: InputEvent) -> void:
		if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_U:
			all = not all

	func _process(_delta: float) -> void:
		visible = fun.game.place == 0 and not fun.game.driving and not fun.game.paused
		var lines := PackedStringArray()
		var open := 0
		for i in Fun.PRANKS.size():
			var prank: Array = Fun.PRANKS[i]
			var ready_: bool = fun.progress[i] >= prank[2]
			if not ready_:
				open += 1
			if not all and (ready_ or open > 3):
				continue
			var text: String = prank[1]
			if all:
				text = ("✓ " if ready_ else "○ ") + text
			if not ready_ and prank[2] > 1:
				text += "  %d/%d" % [fun.progress[i], prank[2]]
			lines.append(_wrap(text))
		_head.text = "UNFUG  %d von %d" % [fun.done(), Fun.PRANKS.size()]
		var joined := "\n".join(lines) + ("\n\nU  zuklappen" if all else "\nU  ganze Liste")
		if joined != _shown:
			_shown = joined
			_text.text = joined
			reset_size.call_deferred()

	func _wrap(text: String) -> String:
		if text.length() < 34:
			return text
		var cut := text.rfind(" ", 33)
		return text.substr(0, cut) + "\n   " + text.substr(cut + 1)
