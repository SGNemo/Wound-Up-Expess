extends Demo
## Jahrmarkt bei Nacht: reparieren, Strom verlegen, alles selbst fahren, eine Achterbahn bauen.
## Einnahmen liegen in den Kassen, bis sie jemand holt: du, die Aufziehfigur oder der Achterbahnzug im Vorbeifahren.

class Ride extends Node3D:
	var title := ""
	var need := 2
	var have := 0
	var power := 1
	var price := 4
	var wired := false
	var level := 1
	var turn := 0.0
	var pace := 0.0
	var seats: Array[Node3D] = []
	var riders: Array[Folk] = []
	var glow: StandardMaterial3D
	var light: OmniLight3D
	var move: Callable
	var hum: AudioStreamPlayer3D
	var levels := 3
	var box := 0  ## noch nicht abgeholt
	var till: Node3D
	var till_text: Label3D
	var broken := false
	var wear := 60.0
	var worth := 1.0  ## Ausbau, vervielfacht den Fahrpreis

const PACES: Array[float] = [1.0, 1.9, 3.4, 5.5, 9.0]
const MAST := Vector3(0, 6.2, 4.6)

var rides: Array[Ride] = []
var capacity := 5
var blackout := false
var carrying := false
var found := 0
var guests: Array[Folk] = []
var flown := 0
var coaster: Coaster
var coaster_ride: Ride
var helper: Helper
var purse := 0
var banked := 0
var ridden := {}  ## womit der Spieler schon gefahren ist
var gravity := 13.0
var tin_prize := 15
var pay := 1.0  ## was die Leute hier zahlen
var loot := 0  ## Geld im Achterbahnzug
var grabbed := 0

var _wait := 6.0
var _seat_ride: Ride
var _scare := 0.0
var _screams := 0.0
var _train_hum: AudioStreamPlayer3D
var _board: Label3D

var _guest_in := 1.0
var _cable: Array[MeshInstance3D] = []
var _source := Vector3(0, 1.5, 5.4)
var _cans: Array[RigidBody3D] = []
var _can_home: Array[Vector3] = []
var _reset_in := 0.0
var _rocket_in := 0.0
var _motor: AudioStreamPlayer3D
var _music: AudioStreamPlayer3D
var _gen_light: OmniLight3D
var _bulb_glow: StandardMaterial3D
var _track_glow: StandardMaterial3D


func setup() -> void:
	title = "Jahrmarkt bei Nacht"
	accent = Color(0.85, 0.6, 1.0)
	money = 180
	player.capacity = 3
	player.home = Vector3(0, 0, 11)
	player.look(0.0, 0.05)
	_torch()
	_ground()
	_generator()
	_carousel(Vector3(-11, 0, 0))
	_wheel(Vector3(0, 0, -13))
	_ship(Vector3(12, 0, -3))
	_candy(Vector3(-7, 0, 9))
	_tins(Vector3(8, 0, 8))
	_coaster(Vector3(30, 0, -2))
	_safe(Vector3(-2.8, 0, 5))
	_helper(Vector3(-4.2, 0, 6.4))
	for i in 11:
		var angle := i * 2.4
		var far := 6.0 + (i * 37 % 11)
		_part(Vector3(cos(angle) * far, 0.5, sin(angle) * far - 1.0))
	for i in 18:
		_cable.append(Kit.box(self, Vector3(0.05, 0.05, 1.0), Vector3.ZERO, Kit.paint(Color(0.9, 0.5, 0.1), 0.6)))
		_cable[i].visible = false
	steps = [
		[func() -> String: return "Überall liegen goldene Zahnräder im Dunkeln. Heb zwei auf (%d von 2)" % found, func() -> bool: return found >= 2],
		["Setz sie am gelben Schaltkasten vom Karussell links ein.", func() -> bool: return rides[0].have >= rides[0].need],
		["Hol dir am Generator in der Mitte ein Kabel und steck es am Karussell ein.", func() -> bool: return rides[0].wired],
		["Steig am blauen Drehkreuz selbst ein. Mit W wird es schneller. Viel schneller.", func() -> bool: return ridden.has(rides[0]) and flown + int(player.flying) > 0],
		["Rechts ist Platz für deine eigene Achterbahn. Geh zum Bautisch am Bahnhof und leg die Schienen, wohin du willst.", func() -> bool: return coaster.pieces.size() > 3],
		["Zieh die Strecke zurück zur Einfahrt vom Bahnhof (goldener Ring), bis die Runde schließt.", func() -> bool: return coaster.closed],
		["Gib der Achterbahn Strom, steig ein und fahr mit W los.", func() -> bool: return ridden.has(coaster_ride) and coaster.laps > 0],
		[func() -> String: return "Besucher zahlen in die grünen Kassen. Leer sie und bring das Geld zum Tresor (%d von 30 €)" % banked, func() -> bool: return banked >= 30],
		["Sprich die Aufziehfigur am Tresor an und mach ihr die Runde einmal vor. Oder leg Schienen an einer Kasse vorbei, der Zug nimmt das Geld mit.", func() -> bool: return helper.rounds > 0 or grabbed > 0],
		[func() -> String: return "Bring alle sechs zugleich zum Laufen (%d von 6). Mehr Strom gibt es am Generator." % _running(), func() -> bool: return _running() >= 6],
	]


func _torch() -> void:
	var torch := SpotLight3D.new()
	torch.position = Vector3(0.25, -0.2, 0)
	torch.light_color = Color(1.0, 0.93, 0.8)
	torch.light_energy = 7.0
	torch.spot_range = 22.0
	torch.spot_angle = 27.0
	torch.shadow_enabled = true
	player.camera.add_child(torch)


func _running() -> int:
	return rides.filter(func(ride: Ride) -> bool: return is_on(ride)).size()


func is_on(ride: Ride) -> bool:
	return ride.wired and ride.have >= ride.need and not blackout and not ride.broken and (ride != coaster_ride or coaster.closed)


func load_now() -> int:
	var sum := 0
	for ride in rides:
		if ride.wired and ride.have >= ride.need and (ride != coaster_ride or coaster.closed):
			sum += ride.power + ride.level - 1
	return sum


func _part(at: Vector3) -> void:
	var item := Item.new(&"zahnrad", 0.17, "Zahnrad")
	var gold := Kit.paint(Color(1.0, 0.7, 0.2), 0.3, 0.8, 0.45)
	Kit.tube(item, 0.17, 0.07, Vector3.ZERO, gold)
	for i in 8:
		Kit.box(item, Vector3(0.08, 0.07, 0.07), Vector3(cos(i * PI / 4) * 0.2, 0, sin(i * PI / 4) * 0.2), gold, Vector3(0, -i * 45.0, 0))
	Kit.lamp(item, Vector3(0, 0.3, 0), Color(1.0, 0.7, 0.3), 0.5, 1.8)
	add_item(item, at)


func _ground() -> void:
	Kit.world(self, Color(0.015, 0.02, 0.06), Color(0.09, 0.09, 0.2), 0.8, 0.014, Color(0.65, 0.6, 0.9))
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.9
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-38, -150, 0)
	add_child(moon)
	Kit.block(self, Vector3(170, 1, 90), Vector3(20, -0.5, 0), Kit.skin("laub", Color(0.55, 0.55, 0.62), 4.0))
	var wood := Kit.skin("dielen", Color(0.6, 0.45, 0.42), 1.5)
	for i in 72:  # Zaun
		var side := i % 4
		var along := (i / 4) * 5.0 - 22.0
		if side > 1 and along > 20.0:
			continue
		var at: Vector3 = [Vector3(along, 0.8, -23), Vector3(along, 0.8, 19), Vector3(-24, 0.8, along - 1.0), Vector3(66, 0.8, along - 1.0)][side]
		if side == 1 and absf(along) < 4.0:
			continue
		Kit.box(self, Vector3(4.6, 1.5, 0.1), at, wood, Vector3(randf_range(-6, 6), 0.0 if side < 2 else 90.0, randf_range(-3, 3)))
	Kit.solid(self, Vector3(92, 6, 0.4), Vector3(21, 3, -23))
	Kit.solid(self, Vector3(92, 6, 0.4), Vector3(21, 3, 21))
	Kit.solid(self, Vector3(0.4, 6, 50), Vector3(-24, 3, 0))
	Kit.solid(self, Vector3(0.4, 6, 50), Vector3(66, 3, 0))
	var leaf := Kit.paint(Color(0.06, 0.1, 0.1), 1.0)
	for i in 70:
		var angle := i * TAU / 70.0
		var far := 32.0 + (i * 7 % 9)
		var tall := 7.0 + (i * 5 % 6)
		for level in 3:
			Kit.tube(self, tall * (0.32 - level * 0.08), tall * 0.45, Vector3(21.0 + cos(angle) * (far + 22.0), tall * (0.35 + level * 0.24), sin(angle) * far), leaf, Vector3.ZERO, 0.05)
	# Tor
	for x: float in [-3.4, 3.4]:
		Kit.box(self, Vector3(0.6, 5.0, 0.6), Vector3(x, 2.5, 18), wood)
	Kit.box(self, Vector3(8.0, 1.3, 0.3), Vector3(0, 5.2, 18), Kit.paint(Color(0.35, 0.1, 0.25), 0.7))
	Kit.sign(self, "JAHRMARKT", Vector3(0, 5.2, 17.82), 0.9, Color(1.0, 0.8, 0.5), Vector3(0, 180, 0), 1.2)


func _generator() -> void:
	var node := Kit.block(self, Vector3(2.4, 1.3, 1.4), Vector3(0, 0.65, 5), Kit.skin("rost", Color(0.75, 0.6, 0.4), 1.2, 0.4))
	Kit.tube(node, 0.12, 1.4, Vector3(-0.9, 1.2, 0), Kit.paint(Color(0.1, 0.1, 0.1), 0.6, 0.5))
	Kit.tube(self, 0.09, 6.4, MAST * Vector3(1, 0.5, 1), Kit.skin("dielen", Color(0.6, 0.45, 0.42), 1.0))
	Kit.ball(self, 0.28, MAST + Vector3(0, 0.2, 0), Kit.paint(Color(1.0, 0.8, 0.5), 0.5, 0.0, 3.0))
	Kit.ring(node, 0.25, 0.4, Vector3(0.4, 0.75, 0.3), Kit.paint(Color(0.9, 0.5, 0.1), 0.6))
	Kit.sign(node, "GENERATOR", Vector3(0, 0.3, 0.72), 0.3, Color(1, 0.85, 0.5))
	Kit.usable(node, func() -> String:
		if blackout:
			return "ankurbeln, die Sicherung ist raus"
		return "Kabel weglegen" if carrying else "Kabel nehmen", func(_player: Player) -> void:
		if blackout:
			if load_now() > capacity:
				say("Zu viel Last (%d von %d). Dreh etwas langsamer oder bau den Generator aus." % [load_now(), capacity], 5.0)
				Kit.noise(self, "summer", -8.0)
				return
			blackout = false
			Kit.noise(self, "winding", 2.0)
			say("Licht!")
		else:
			carrying = not carrying
			Kit.noise(self, "bolt"))
	var box := Kit.block(self, Vector3(0.7, 1.5, 0.5), Vector3(2.4, 0.75, 5), Kit.paint(Color(0.2, 0.45, 0.35), 0.5, 0.3))
	Kit.sign(box, "+3", Vector3(0, 0.35, 0.27), 0.34, Color(0.5, 1.0, 0.7))
	Kit.usable(box, func() -> String: return "stärkeren Motor einbauen (45 €)", func(_player: Player) -> void:
		if money < 45:
			say("Dafür fehlt dir Geld. Mehr Licht, mehr Besucher.")
			return
		spend(45)
		capacity += 3
		Kit.noise(self, "hammer")
		say("Der Generator schafft jetzt %d." % capacity))
	_gen_light = Kit.lamp(self, Vector3(0, 2.4, 6), Color(1.0, 0.75, 0.4), 2.0, 8.0)
	_motor = Kit.hum(node, "chuff", -8.0, 18.0) as AudioStreamPlayer3D
	_motor.play()
	_speaker(MAST)


## Musik und das gemeinsame Glühen der Lämpchen.
func _speaker(at: Vector3) -> void:
	for x: float in [-0.35, 0.35]:
		Kit.tube(self, 0.32, 0.4, at + Vector3(x, -0.6, 0.1), Kit.paint(Color(0.5, 0.52, 0.55), 0.4, 0.6), Vector3(90, 0, x * 60.0), 0.1)
	_music = AudioStreamPlayer3D.new()
	_music.stream = load("res://sounds/walzer.ogg")
	(_music.stream as AudioStreamOggVorbis).loop = true
	_music.position = at
	_music.volume_db = -3.0
	_music.unit_size = 14.0
	_music.max_distance = 90.0
	_music.attenuation_filter_cutoff_hz = 9000.0
	add_child(_music)
	_music.play()
	_bulb_glow = StandardMaterial3D.new()
	_bulb_glow.emission_enabled = true
	_bulb_glow.emission = Color(1.0, 0.75, 0.4)


func _ride(name_shown: String, at: Vector3, power: int, price: int, panel: Vector3, color: Color, need := 2) -> Ride:
	var ride := Ride.new()
	ride.title = name_shown
	ride.power = power
	ride.price = price
	ride.need = need
	ride.position = at
	add_child(ride)
	rides.append(ride)
	ride.glow = StandardMaterial3D.new()
	ride.glow.albedo_color = color.darkened(0.6)
	ride.glow.emission_enabled = true
	ride.glow.emission = color
	ride.light = Kit.lamp(ride, Vector3(0, 3.2, 2.0), color, 0.0, 13.0)
	ride.hum = Kit.hum(ride, "rail_quick", -14.0, 16.0) as AudioStreamPlayer3D
	var box := Kit.block(ride, Vector3(0.7, 1.3, 0.4), panel, Kit.paint(Color(0.9, 0.7, 0.15), 0.5, 0.0, 0.35))
	Kit.sign(box, "!", Vector3(0, 0.1, 0.22), 0.6, Color(0.15, 0.1, 0.05))
	box.set_meta(&"ride", ride)
	Kit.usable(box, _panel_hint.bind(ride), _panel_use.bind(ride))
	_till(ride, panel + Vector3(0.95, -panel.y, 0.0))
	return ride


func _panel_hint(ride: Ride) -> String:
	var gear := player.hands.any(func(item: Item) -> bool: return item.kind == &"zahnrad")
	if ride.have < ride.need:
		return "%s: %s (%d von %d)" % [ride.title, "Zahnrad einsetzen" if gear else "hier fehlen Zahnräder", ride.have, ride.need]
	if ride.broken:
		return "%s: klemmt, hau drauf" % ride.title
	if not ride.wired:
		return "%s: Kabel einstecken" % ride.title if carrying else "%s: braucht Strom, hol ein Kabel am Generator" % ride.title
	if blackout:
		return "%s: %s" % [ride.title, "langsamer stellen" if ride.level > 1 else "kein Strom"]
	return "%s: Stufe %d, umstellen auf %d" % [ride.title, ride.level, ride.level % ride.levels + 1]


func _panel_use(_player: Player, ride: Ride) -> void:
	if ride.have < ride.need:
		for item: Item in player.hands.duplicate():
			if item.kind == &"zahnrad" and ride.have < ride.need:
				drop(item)
				ride.have += 1
				Kit.noise(self, "hammer", 0.0, 1.0 + ride.have * 0.15)
	elif ride.broken:
		work(ride, player)
		if helper != null:
			helper.saw(ride, false)
	elif not ride.wired:
		if carrying:
			carrying = false
			ride.wired = true
			_garland(ride)
			Kit.noise(self, "swell_big")
			Kit.pop(self, player.position + Vector3.UP, Color(1, 0.8, 0.3), 30, 6.0)
	else:
		set_level(ride, 1 if blackout else ride.level % ride.levels + 1)
	_check_load()


func set_level(ride: Ride, to: int) -> void:
	to = clampi(to, 1, ride.levels)
	if to == ride.level:
		return
	ride.level = to
	Kit.noise(self, "lever_throw", 0.0, 0.8 + to * 0.15)
	if to == 3:
		say("Stufe 3. Das ist zu schnell.")
	_check_load()


func _check_load() -> void:
	if load_now() > capacity and not blackout:
		blackout = true
		Kit.noise(self, "door_slam", 4.0, 0.6)
		say("SICHERUNG RAUS! Last %d, der Generator schafft nur %d." % [load_now(), capacity], 5.0)


func _garland(ride: Ride) -> void:
	var toward := (MAST - ride.position) * Vector3(1, 0, 1)
	_string(self, MAST, ride.position + Vector3(0, 3.7, 0) + toward.normalized() * (4.0 if ride.seats.size() == 6 else 1.6))


## Durchhängendes Kabel mit Glühbirnen.
func _string(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var count := int(from.distance_to(to) / 0.9)
	var last := from
	for i in range(1, count + 1):
		var share := float(i) / count
		var at := from.lerp(to, share) + Vector3(0, -sin(share * PI) * 1.1, 0)
		_lay(Kit.box(parent, Vector3(0.05, 0.05, 1.0), Vector3.ZERO, Kit.paint(Color(0.05, 0.05, 0.05))), last, at)
		Kit.ball(parent, 0.085, at - Vector3(0, 0.12, 0), _bulb_glow)
		last = at


func _lay(piece: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var gap := to - from
	if gap.length() < 0.01:
		return
	piece.look_at_from_position((from + to) / 2.0, to, Vector3.UP if absf(gap.normalized().y) < 0.99 else Vector3.RIGHT)
	piece.scale = Vector3(1, 1, gap.length())


func _seat(parent: Node3D, at: Vector3, turn := 0.0) -> Node3D:
	var seat := Node3D.new()
	seat.position = at
	seat.rotation.y = turn
	parent.add_child(seat)
	return seat


func _carousel(at: Vector3) -> void:
	var ride := _ride("Karussell", at, 1, 4, Vector3(4.9, 0.65, 2.0), Color(1.0, 0.65, 0.3))
	var plate := AnimatableBody3D.new()
	plate.sync_to_physics = false  # sonst bleibt sie liegen, wenn die Bahn umzieht
	plate.position.y = 0.3
	ride.add_child(plate)
	var shape := CollisionShape3D.new()
	var form := CylinderShape3D.new()
	form.radius = 4.0
	form.height = 0.3
	shape.shape = form
	plate.add_child(shape)
	Kit.tube(plate, 4.0, 0.3, Vector3.ZERO, Kit.skin("dielen", Color(0.8, 0.5, 0.5), 1.5))
	Kit.ring(plate, 3.9, 4.1, Vector3(0, 0.1, 0), ride.glow)
	Kit.tube(plate, 0.7, 4.0, Vector3(0, 2.0, 0), Kit.paint(Color(0.85, 0.75, 0.55), 0.4, 0.3))
	for i in 12:
		var angle := i * TAU / 12.0
		var stripe := Kit.paint(Color(0.75, 0.12, 0.2) if i % 2 == 0 else Color(0.95, 0.9, 0.8), 0.7)
		var cloth := PrismMesh.new()
		cloth.size = Vector3(2.35, 4.4, 0.08)
		var panel := Kit.show(plate, cloth, Vector3(cos(angle) * 2.15, 4.55, sin(angle) * 2.15), stripe)
		panel.rotation = Vector3(-1.2, PI / 2.0 - angle, 0)
		panel.rotation_order = EULER_ORDER_YXZ
		Kit.ball(plate, 0.13, Vector3(cos(angle) * 4.2, 3.7, sin(angle) * 4.2), ride.glow)
	for i in 6:
		var angle := i * TAU / 6.0
		var horse := Node3D.new()
		horse.position = Vector3(cos(angle) * 2.9, 1.1, sin(angle) * 2.9)
		horse.rotation.y = -angle
		plate.add_child(horse)
		var coat := Kit.paint(Color.from_hsv(i / 6.0, 0.35, 0.9), 0.45)
		var belly := CapsuleMesh.new()
		belly.radius = 0.28
		belly.height = 1.2
		Kit.show(horse, belly, Vector3.ZERO, coat, Vector3(90, 0, 0))
		Kit.box(horse, Vector3(0.24, 0.65, 0.28), Vector3(0, 0.38, 0.5), coat, Vector3(25, 0, 0))
		Kit.box(horse, Vector3(0.22, 0.24, 0.5), Vector3(0, 0.68, 0.72), coat)
		for leg: Vector2 in [Vector2(-0.15, 0.4), Vector2(0.15, 0.4), Vector2(-0.15, -0.4), Vector2(0.15, -0.4)]:
			Kit.box(horse, Vector3(0.1, 0.55, 0.12), Vector3(leg.x, -0.45, leg.y), coat, Vector3(18 * signf(leg.y), 0, 0))
		Kit.tube(horse, 0.035, 5.0, Vector3(0, 1.0, 0), Kit.paint(Color(1.0, 0.8, 0.4), 0.2, 0.9))
		ride.seats.append(_seat(horse, Vector3(0, -0.25, 0)))
	Kit.sign(ride, "KARUSSELL", Vector3(0, 5.9, 0), 0.7, Color(1, 0.85, 0.6), Vector3.ZERO, 1.2).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_gate(ride, Vector3(3.2, 0, 3.4))
	ride.move = func(_delta: float) -> void:
		plate.rotation.y = ride.turn
		for i in 6:
			(ride.seats[i].get_parent() as Node3D).position.y = 1.25 + sin(ride.turn * 2.0 + i * 2.1) * 0.3


func _wheel(at: Vector3) -> void:
	var ride := _ride("Riesenrad", at, 2, 8, Vector3(3.6, 0.65, 3.0), Color(0.45, 0.7, 1.0))
	var white := Kit.paint(Color(0.8, 0.82, 0.88), 0.4, 0.5)
	var hub := Node3D.new()
	hub.position = Vector3(0, 7.4, 0)
	ride.add_child(hub)
	for z: float in [-0.8, 0.8]:
		Kit.ring(hub, 5.9, 6.1, Vector3(0, 0, z), ride.glow, Vector3(90, 0, 0))
		for i in 8:
			Kit.box(hub, Vector3(0.12, 6.0, 0.1), Vector3(sin(i * TAU / 8) * 3.0, cos(i * TAU / 8) * 3.0, z), white, Vector3(0, 0, -i * 45.0))
		for side: float in [-1.0, 1.0]:
			Kit.box(ride, Vector3(0.3, 8.2, 0.3), Vector3(side * 2.0, 3.6, z * 1.8), white, Vector3(0, 0, side * 28.0))
	Kit.tube(hub, 0.5, 2.8, Vector3.ZERO, white, Vector3(90, 0, 0))
	var cabins: Array[Node3D] = []
	for i in 8:
		var cabin := Node3D.new()
		ride.add_child(cabin)
		var paint := Kit.paint(Color.from_hsv(i / 8.0, 0.6, 0.8), 0.45)
		Kit.box(cabin, Vector3(1.2, 0.5, 1.2), Vector3(0, -1.2, 0), paint)
		Kit.box(cabin, Vector3(1.4, 0.1, 1.4), Vector3(0, 0.35, 0), paint)
		for x: float in [-0.55, 0.55]:
			Kit.box(cabin, Vector3(0.06, 1.4, 0.06), Vector3(x, -0.4, 0.5), white)
			Kit.box(cabin, Vector3(0.06, 1.4, 0.06), Vector3(x, -0.4, -0.5), white)
		cabins.append(cabin)
		ride.seats.append(_seat(cabin, Vector3(0, -1.35, 0)))
	Kit.solid(ride, Vector3(6, 3, 2.2), Vector3(0, 1.5, 0))
	Kit.sign(ride, "RIESENRAD", Vector3(0, 7.4, 1.6), 0.9, Color(0.7, 0.85, 1.0), Vector3.ZERO, 1.3)
	_gate(ride, Vector3(1.9, 0, 3.0))
	ride.move = func(_delta: float) -> void:
		var angle := ride.turn * 0.35
		hub.rotation.z = -angle
		for i in 8:
			cabins[i].position = Vector3(sin(angle + i * TAU / 8) * 6.0, 7.4 + cos(angle + i * TAU / 8) * 6.0, 0)
			cabins[i].rotation.z = sin(clock * 2.0 + i) * 0.06 * ride.pace
	ride.move.call(0.0)


func _ship(at: Vector3) -> void:
	var ride := _ride("Schiffschaukel", at, 2, 6, Vector3(-3.4, 0.65, 3.2), Color(0.4, 1.0, 0.7))
	var pole := Kit.paint(Color(0.55, 0.3, 0.6), 0.5, 0.3)
	for x: float in [-4.6, 4.6]:
		for z: float in [-1.5, 1.5]:
			Kit.box(ride, Vector3(0.3, 7.6, 0.3), Vector3(x * 0.55, 3.4, z), pole, Vector3(0, 0, signf(x) * 38.0))
	Kit.tube(ride, 0.2, 3.6, Vector3(0, 6.5, 0), pole, Vector3(90, 0, 0))
	var swing := Node3D.new()
	swing.position.y = 6.5
	ride.add_child(swing)
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.6, 1.6]:
			Kit.box(swing, Vector3(0.12, 5.0, 0.12), Vector3(x * 0.5, -2.4, z), pole, Vector3(0, 0, signf(x) * 18.0))
	var hull := Kit.skin("dielen", Color(0.9, 0.6, 0.35), 1.2)
	Kit.box(swing, Vector3(4.4, 0.8, 1.9), Vector3(0, -5.2, 0), hull)
	for side: float in [-1.0, 1.0]:
		Kit.box(swing, Vector3(1.8, 0.8, 1.7), Vector3(side * 2.7, -4.8, 0), hull, Vector3(0, 0, side * 32.0))
		Kit.ball(swing, 0.35, Vector3(side * 3.5, -4.1, 0), ride.glow)
		Kit.box(swing, Vector3(4.6, 0.12, 0.1), Vector3(0, -4.75, side * 0.98), ride.glow)
	for i in 6:
		ride.seats.append(_seat(swing, Vector3(-1.9 + i * 0.75, -5.0, 0.4 if i % 2 == 0 else -0.4), PI / 2.0))
	Kit.sign(ride, "SCHIFFSCHAUKEL", Vector3(0, 7.6, 0), 0.7, Color(0.6, 1.0, 0.8), Vector3.ZERO, 1.2).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_gate(ride, Vector3(-1.9, 0, 3.2))
	ride.move = func(_delta: float) -> void: swing.rotation.z = sin(ride.turn * 1.1) * clampf(ride.pace, 0.0, 3.0) * 0.45


## Blaues Drehkreuz zum Mitfahren.
func _gate(ride: Ride, at: Vector3) -> void:
	var post := Kit.block(ride, Vector3(0.4, 1.0, 0.4), at + Vector3(0, 0.5, 0), Kit.paint(Color(0.2, 0.5, 0.95), 0.4, 0.0, 0.3))
	for i in 3:
		Kit.tube(post, 0.03, 0.8, Vector3(0, 0.3, 0), Kit.paint(Color(0.85, 0.87, 0.9), 0.2, 0.8), Vector3(90, i * 60.0, 0))
	Kit.sign(post, "MITFAHREN", Vector3(0, 0.85, 0), 0.22, Color(0.6, 0.85, 1.0), Vector3.ZERO, 1.3).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(post, func() -> String: return "mitfahren", func(by: Player) -> void: board(ride, by))


## Sitzt hier schon ein Spieler?
func taken(seat: Node3D) -> bool:
	return player.seat == seat


func anyone_in(ride: Ride) -> bool:
	return player.seat != null and _seat_ride == ride


func board(ride: Ride, by: Player) -> void:
	for seat in ride.seats:
		if not taken(seat) and not ride.riders.any(func(other: Folk) -> bool: return is_same(other.data["seat"], seat)):
			if ride == coaster_ride and coaster.running:
				say("Der Zug ist unterwegs")
				return
			by.sit(seat)
			_seat_ride = ride
			_scare = 0.0
			if not is_on(ride):
				say("Dreht sich noch nichts, aber schöne Aussicht." if ride != coaster_ride else "Erst die Runde schließen und Strom anstecken.")
			return
	say("Alles besetzt")


func on_seat_key(code: Key) -> void:
	match code:
		KEY_W, KEY_UP:
			if _seat_ride == coaster_ride and not coaster.running:
				if is_on(coaster_ride):
					coaster.go()
			else:
				set_level(_seat_ride, _seat_ride.level + 1)
		KEY_S, KEY_DOWN:
			set_level(_seat_ride, _seat_ride.level - 1)
		KEY_SPACE, KEY_E:
			_leave_seat(Vector3(0, 3.0, 0))


func _leave_seat(push: Vector3) -> void:
	player.stand(push)
	if player.flying:
		Kit.noise(self, "grunt_1", 2.0, 0.9)
	elif player.position.y < 1.6:  # neben dem Gerät absetzen, nicht darin
		player.position = Vector3(player.position.x, 0.1, _seat_ride.position.z + 4.6) if _seat_ride != coaster_ride else coaster.position + Vector3(-2.2, 0.9, 0)


func _seat_check(delta: float) -> void:
	if player.seat == null or _seat_ride == null:
		return
	if _seat_ride == coaster_ride:
		if coaster.running:
			ridden[coaster_ride] = true
			var force := coaster.felt(coaster.head, coaster.speed)
			_scare = _scare + delta if force.y < -1.6 or absf(force.x) > 5.0 else 0.0
			if _scare > 0.25:
				say("RAUSGEFLOGEN!", 2.5)
				_leave_seat(Vector3(0, 5, 0))
		return
	if _seat_ride.pace > 0.5:
		ridden[_seat_ride] = true
	_scare = _scare + delta if _seat_ride.pace > 3.2 else 0.0
	player.shake = maxf(player.shake, _scare * 0.2)
	if _scare > 3.5:
		var out := (player.position - _seat_ride.position) * Vector3(1, 0, 1)
		say("WUUUUSCH!", 2.0)
		_leave_seat(out.normalized() * 9.0 + Vector3(0, 11, 0))
		flown += 1


## ---- Geld ----

func _till(ride: Ride, at: Vector3) -> void:
	var box := Kit.block(ride, Vector3(0.55, 0.8, 0.45), at + Vector3(0, 0.4, 0), Kit.paint(Color(0.15, 0.6, 0.35), 0.45, 0.2))
	Kit.box(box, Vector3(0.3, 0.03, 0.08), Vector3(0, 0.41, 0), Kit.paint(Color(0.02, 0.02, 0.02)))
	ride.till = box
	ride.till_text = Kit.sign(box, "", Vector3(0, 0.75, 0), 0.26, Color(0.6, 1.0, 0.7), Vector3.ZERO, 1.3)
	ride.till_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	box.set_meta(&"till", ride)
	Kit.usable(box, func() -> String: return "Kasse leeren (%d €)" % ride.box if ride.box > 0 else "", func(_by: Player) -> void:
		work(box, player)
		if helper != null:
			helper.saw(box, false))


func _pay(ride: Ride) -> void:
	ride.box += roundi(ride.price * ride.level * ride.worth * pay)
	ride.till_text.text = "%d €" % ride.box
	Kit.noise(self, "muenze", -18.0)


## Was Spieler und Aufziehfigur gleichermaßen können.
func work(what: Object, who: Object) -> void:
	if what is Ride:
		if what.broken:
			what.broken = false
			what.wear = randf_range(50, 100)
			what.till_text.modulate = Color(0.6, 1.0, 0.7)
			Kit.noise(self, "hammer", 0.0 if who == player else -10.0)
			Kit.pop(self, what.till.global_position + Vector3.UP, Color(1, 0.8, 0.3))
	elif what.has_meta(&"till"):
		var ride: Ride = what.get_meta(&"till")
		if ride.box > 0:
			if who == player:
				purse += ride.box
			else:
				who.purse += ride.box
			ride.box = 0
			ride.till_text.text = ""
			Kit.noise(self, "muenze", -4.0 if who == player else -14.0)
			Kit.pop(self, ride.till.global_position + Vector3.UP * 0.6, Color(1.0, 0.8, 0.3), 10, 2.5)
	elif what.has_meta(&"safe"):
		var sum: int = purse if who == player else who.purse
		if who == player:
			purse = 0
		else:
			who.purse = 0
		if sum > 0:
			banked += sum
			earn(sum, (what as Node3D).global_position + Vector3(0, 1.5, 0))
			Kit.noise(self, "swell" if who == player else "muenze", -6.0)


func _safe(at: Vector3) -> void:
	var safe := Kit.block(self, Vector3(1.0, 1.3, 0.9), at + Vector3(0, 0.65, 0), Kit.skin("stahl", Color(0.6, 0.65, 0.7), 1.0, 0.6))
	Kit.ring(safe, 0.2, 0.28, Vector3(0, 0.1, 0.47), Kit.paint(Color(1, 0.8, 0.35), 0.2, 0.9), Vector3(90, 0, 0))
	Kit.sign(safe, "TRESOR", Vector3(0, 1.0, 0), 0.3, Color(1, 0.85, 0.5), Vector3.ZERO, 1.3).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	safe.set_meta(&"safe", true)
	Kit.usable(safe, func() -> String: return "%d € einzahlen" % purse if purse > 0 else "", func(_by: Player) -> void:
		work(safe, player)
		if helper != null:
			helper.saw(safe, true))


func _helper(at: Vector3) -> void:
	helper = Helper.new()
	helper.demo = self
	add_child(helper)
	helper.position = at
	helper.home = at


func _wear(ride: Ride, delta: float) -> void:
	if not is_on(ride) or clock < 150.0 or ride == coaster_ride:
		return
	ride.wear -= delta * ride.level
	if ride.wear <= 0.0:
		ride.broken = true
		ride.till_text.modulate = Color(1.0, 0.4, 0.3)
		Kit.noise(self, "scrap", 0.0)
		say("%s klemmt! Hau auf den Schaltkasten." % ride.title)


## ---- Achterbahn ----

func _coaster(at: Vector3) -> void:
	_track_glow = _bulb_glow.duplicate()
	coaster = Coaster.new(_track_glow)
	coaster.demo = self
	coaster.position = at
	coaster_ride = _ride("Achterbahn", at, 2, 6, Vector3(-3.6, 0.65, 3.2), Color(1.0, 0.4, 0.45), 0)
	add_child(coaster)
	coaster_ride.seats = coaster.seats
	coaster_ride.move = func(_delta: float) -> void: pass
	_gate(coaster_ride, Vector3(-3.6, 0, 1.6))
	var table := Kit.block(coaster_ride, Vector3(1.3, 0.9, 0.7), Vector3(-3.8, 0.45, -1.6), Kit.skin("dielen", Color(0.9, 0.7, 0.55), 0.8))
	Kit.box(table, Vector3(1.1, 0.02, 0.55), Vector3(0, 0.47, 0), Kit.paint(Color(0.2, 0.4, 0.75), 0.8, 0.0, 0.3))
	Kit.sign(table, "BAUTISCH", Vector3(0, 1.0, 0), 0.28, Color(0.6, 0.8, 1.0), Vector3.ZERO, 1.3).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(table, func() -> String: return "Schienen legen", func(by: Player) -> void: coaster.start_building(by))
	table.set_meta(&"here", func() -> bool: return true)
	_board = Kit.sign(coaster_ride, "", Vector3(0, 5.0, 0), 0.6, Color(1, 0.75, 0.6), Vector3.ZERO, 1.3)
	_board.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	var ring := Kit.ring(coaster_ride, 0.9, 1.05, Vector3(0, 1.0, 4.7), Kit.paint(Color(1.0, 0.8, 0.3), 0.3, 0.5, 1.5), Vector3(90, 0, 0))
	coaster.changed.connect(func() -> void:
		ring.visible = not coaster.closed
		_board.text = "ACHTERBAHN" if not coaster.closed else "Nervenkitzel %.1f\n%s" % [coaster.thrill, coaster.facts]
		coaster_ride.price = 4 + int(coaster.thrill * 1.5)
		_check_load())
	coaster.changed.emit()
	_train_hum = Kit.hum(coaster.cars[0], "rail_fast", -4.0, 45.0) as AudioStreamPlayer3D


func _coaster_looks() -> void:
	coaster.level = coaster_ride.level
	_track_glow.emission_energy_multiplier = 3.0 if is_on(coaster_ride) else 0.25
	if coaster.running != _train_hum.playing:
		if coaster.running:
			_train_hum.play()
		else:
			_train_hum.stop()
	_train_hum.pitch_scale = clampf(0.4 + coaster.speed / 18.0, 0.4, 1.9)


func _drive_coaster(delta: float) -> void:
	_coaster_looks()
	if not coaster.running:
		if is_on(coaster_ride) and not anyone_in(coaster_ride):
			_wait -= delta
			if _wait <= 0.0:
				_wait = 7.0
				coaster.go()
		return
	if coaster.drive(delta):
		_wait = 7.0
		if loot > 0:
			banked += loot
			earn(loot, coaster.global_position + Vector3(0, 3, 0))
			Kit.noise(self, "swell", -6.0)
			loot = 0
		return
	var front := coaster.cars[0].global_position
	for ride in rides:  # Kassen am Gleis leert der Zug im Vorbeifahren
		if ride.box > 0 and ride.till.global_position.distance_to(front) < 5.0:
			loot += ride.box
			grabbed += ride.box
			ride.box = 0
			ride.till_text.text = ""
			Kit.pop(self, ride.till.global_position + Vector3.UP, Color(1.0, 0.8, 0.3), 26, 6.0)
			Kit.noise(self, "muenze", 0.0)
	_screams -= delta
	var force := coaster.felt(coaster.head - Coaster.GAP, coaster.speed)
	for guest: Folk in coaster_ride.riders.duplicate():
		guest.arms_up = force.y < 0.6 or coaster.speed > 14.0
		if (force.y < -0.7 or absf(force.x) > 3.6) and randf() < delta * 2.5:
			_throw(guest, coaster_ride, coaster.cars[0].global_basis.z * coaster.speed * 0.6 + Vector3(0, 5, 0))
	if _screams <= 0.0 and force.y < 0.3 and not coaster_ride.riders.is_empty():
		_screams = 1.4
		Kit.noise(self, ["grunt_1", "grunt_2"].pick_random(), -4.0, 1.7)


func _stall(ride: Ride, color: Color, sign_text: String) -> void:
	var wood := Kit.skin("dielen", Color(0.8, 0.6, 0.55), 1.2)
	Kit.block(ride, Vector3(3.6, 1.0, 0.6), Vector3(0, 0.5, 1.0), wood)
	Kit.block(ride, Vector3(3.8, 3.0, 0.15), Vector3(0, 1.5, -1.4), wood)
	for x: float in [-1.8, 1.8]:
		Kit.box(ride, Vector3(0.14, 3.0, 0.14), Vector3(x, 1.5, 1.2), wood)
	for i in 8:
		Kit.box(ride, Vector3(0.5, 0.06, 3.1), Vector3(-1.75 + i * 0.5, 3.1, 0.1), Kit.paint(color if i % 2 == 0 else Color(0.95, 0.92, 0.85), 0.8), Vector3(10, 0, 0))
		Kit.ball(ride, 0.09, Vector3(-1.75 + i * 0.5, 2.75, 1.65), ride.glow)
	Kit.sign(ride, sign_text, Vector3(0, 3.75, 1.3), 0.55, color.lightened(0.4), Vector3.ZERO, 1.3)
	for i in 3:
		ride.seats.append(_seat(ride, Vector3(-1.2 + i * 1.2, 0, 1.9), PI))
	ride.light.position = Vector3(0, 2.4, 0.6)
	ride.light.omni_range = 8.0


func _candy(at: Vector3) -> void:
	var ride := _ride("Zuckerwatte", at, 1, 3, Vector3(2.5, 0.65, 1.0), Color(1.0, 0.45, 0.75), 1)
	_stall(ride, Color(1.0, 0.4, 0.7), "ZUCKERWATTE")
	var fluff := Kit.ball(ride, 0.5, Vector3(0, 1.5, 0.2), Kit.paint(Color(1.0, 0.6, 0.8), 1.0), Vector3(1, 0.8, 1))
	Kit.tube(ride, 0.7, 0.4, Vector3(0, 1.1, 0.2), Kit.paint(Color(0.8, 0.82, 0.85), 0.25, 0.8))
	ride.move = func(_delta: float) -> void:
		fluff.rotation.y = ride.turn * 3.0
		fluff.scale = Vector3(1, 0.8, 1) * (0.7 + 0.3 * absf(sin(ride.turn))) * (1.0 + 0.4 * (ride.level - 1))


func make_item(_kind: StringName) -> Item:
	var item := Item.new(&"ball", 0.12, "Ball")
	Kit.ball(item, 0.13, Vector3.ZERO, Kit.paint(Color(0.9, 0.25, 0.2), 0.7))
	return item


func _tins(at: Vector3) -> void:
	var ride := _ride("Dosenwerfen", at, 1, 3, Vector3(2.5, 0.65, 1.0), Color(1.0, 0.85, 0.35), 1)
	_stall(ride, Color(0.95, 0.65, 0.15), "DOSENWERFEN")
	Kit.block(ride, Vector3(2.6, 1.1, 0.5), Vector3(0, 0.55, -1.0), Kit.paint(Color(0.3, 0.12, 0.2), 0.7))
	var basket := Kit.block(ride, Vector3(0.7, 0.35, 0.5), Vector3(-1.3, 1.17, 1.0), Kit.paint(Color(0.85, 0.3, 0.2), 0.7))
	Kit.usable(basket, "drei Bälle nehmen", func(by: Player) -> void:
		while by.hands.size() < by.capacity:
			var item := make_item(&"ball")
			add_item(item, by.camera.global_position)
			by.grab(item))
	for level in 3:
		for i in 3 - level:
			var can := RigidBody3D.new()
			can.mass = 0.25
			can.collision_layer = 2
			can.collision_mask = 3
			var shape := CollisionShape3D.new()
			var form := CylinderShape3D.new()
			form.radius = 0.15
			form.height = 0.36
			shape.shape = form
			can.add_child(shape)
			Kit.tube(can, 0.15, 0.36, Vector3.ZERO, Kit.paint([Color(0.8, 0.2, 0.2), Color(0.9, 0.9, 0.92), Color(0.2, 0.4, 0.8)][level], 0.25, 0.6))
			var home := at + Vector3(-0.34 * (2 - level) / 2.0 + i * 0.34, 1.29 + level * 0.365, -1.0)
			add_child(can)
			can.position = home
			_cans.append(can)
			_can_home.append(home)
	ride.move = func(_delta: float) -> void: pass


func status() -> String:
	return _lines()


func _lines() -> String:
	var lines := "Strom %d von %d%s   Besucher: %d" % [load_now(), capacity, "  AUS" if blackout else "", guests.size()]
	if purse > 0:
		lines += "\nIn der Tasche: %d €" % purse
	if loot > 0:
		lines += "\nIm Achterbahnzug: %d €" % loot
	if player.seat != null and _seat_ride == coaster_ride:
		lines += "\n%d km/h" % int(coaster.speed * 3.6)
	elif player.seat != null:
		lines += "\nStufe %d von %d" % [_seat_ride.level, _seat_ride.levels]
	return lines


## Licht und Musik nach dem Strom.
func _ambient(delta: float) -> void:
	_bulb_glow.emission_energy_multiplier = 0.0 if blackout else 3.0
	if _gen_light != null:
		_gen_light.light_energy = 0.3 if blackout else 2.0
	if _motor != null:
		_motor.stream_paused = blackout
	_music.pitch_scale = move_toward(_music.pitch_scale, 0.05 if blackout else 1.0, delta * 1.5)  # läuft aus wie eine Platte
	_music.stream_paused = _music.pitch_scale < 0.1


func _show_ride(ride: Ride, delta: float) -> void:
	var on := is_on(ride)
	ride.pace = move_toward(ride.pace, PACES[ride.level - 1] if on else 0.0, delta * 1.2)
	ride.turn += ride.pace * delta
	ride.glow.emission_energy_multiplier = lerpf(ride.glow.emission_energy_multiplier, (2.2 + sin(clock * 6.0 * ride.level) * 0.8) if on else 0.0, delta * 6.0)
	ride.light.light_energy = lerpf(ride.light.light_energy, 4.0 if on else 0.0, delta * 4.0)
	var turning := ride.pace > 0.05 and ride != coaster_ride
	if turning != ride.hum.playing:
		if turning:
			ride.hum.play()
		else:
			ride.hum.stop()
	ride.hum.pitch_scale = clampf(0.35 + ride.pace * 0.3, 0.3, 1.6)
	if ride != coaster_ride:
		ride.move.call(delta)


func tick(delta: float) -> void:
	found = maxi(found, player.hands.filter(func(item: Item) -> bool: return item.kind == &"zahnrad").size())
	var hand := player.camera.global_transform * Vector3(0.3, -0.5, -0.6)
	for i in _cable.size():
		_cable[i].visible = carrying
		if carrying:
			var a := float(i) / _cable.size()
			var b := float(i + 1) / _cable.size()
			_lay(_cable[i], _source.lerp(hand, a) - Vector3(0, sin(a * PI) * 0.9, 0), _source.lerp(hand, b) - Vector3(0, sin(b * PI) * 0.9, 0))
	_ambient(delta)
	if helper != null:
		helper.advance(delta)
	_drive_coaster(delta)
	_seat_check(delta)
	for ride in rides:
		_wear(ride, delta)
		_show_ride(ride, delta)
	_visitors(delta)
	_can_game(delta)
	_fireworks(delta)


func _fireworks(delta: float) -> void:
	if done:
		_rocket_in -= delta
		if _rocket_in <= 0.0:
			_rocket_in = randf_range(0.3, 1.1)
			var at := Vector3(randf_range(-18, 18), randf_range(16, 24), randf_range(-26, -10))
			Kit.pop(self, at, Color.from_hsv(randf(), 0.8, 1.0), 90, 13.0)
			Kit.noise(self, "rakete", -4.0)


func on_done() -> void:
	say("ALLES LÄUFT! Feuerwerk!", 6.0)


func _visitors(delta: float) -> void:
	var running := rides.filter(func(ride: Ride) -> bool: return is_on(ride) and ride.box < 80)
	_guest_in -= delta
	if _guest_in <= 0.0 and not running.is_empty() and guests.size() < 6 + running.size() * 4:
		_guest_in = 2.6 / running.size()
		var guest := Folk.new(Color.from_hsv(randf(), 0.6, 0.75), [&"", &"muetze", &"tolle", &"kappe"].pick_random())
		add_child(guest)
		guest.position = Vector3(randf_range(-2, 2), 0, 20)
		guest.path = [Vector3(randf_range(-2, 2), 0, 14)]
		guest.data = {"left": 2 + randi() % 3, "ride": null, "time": 0.0, "fly": null}
		guests.append(guest)
	for guest: Folk in guests.duplicate():
		if guest.data["fly"] != null:
			_fly(guest, delta)
			continue
		var ride: Ride = guest.data["ride"]
		if ride != null and guest in ride.riders:
			var seat: Node3D = guest.data["seat"]
			guest.global_transform = Transform3D(seat.global_basis.orthonormalized(), seat.global_position)
			guest.walk(delta)
			if ride == coaster_ride:  # bleibt sitzen, bis eine Runde vorbei ist
				if coaster.running:
					guest.data["rode"] = true
				elif guest.data.has("rode") or not is_on(ride):
					guest.data.erase("rode")
					_get_off(guest, ride)
				continue
			guest.data["time"] -= delta * (1.0 if is_on(ride) else 2.0)
			guest.arms_up = ride.pace > 1.5
			if guest.data["time"] <= 0.0 or ride.pace > 3.0 and ride.seats.size() > 3 and guest.data["time"] < 4.0:
				_get_off(guest, ride)
			continue
		if guest.walk(delta):
			continue
		if guest.data["left"] <= 0:
			if guest.position.z > 18.0:
				guests.erase(guest)
				guest.queue_free()
			else:
				guest.path = _around(guest.position, Vector3(randf_range(-2, 2), 0, 13)) + ([Vector3(randf_range(-2, 2), 0, 20)] as Array[Vector3])
			continue
		if ride != null and guest.data.has("arrived"):
			guest.data.erase("arrived")
			var free: Array[Node3D] = ride.seats.filter(func(seat: Node3D) -> bool: return not taken(seat) and not ride.riders.any(func(other: Folk) -> bool: return is_same(other.data["seat"], seat)))
			if is_on(ride) and not free.is_empty() and not (ride == coaster_ride and coaster.running):
				guest.data["seat"] = free.pick_random()
				guest.data["time"] = randf_range(7.0, 11.0)
				ride.riders.append(guest)
				_pay(ride)
			else:
				guest.data["ride"] = null
			continue
		if running.is_empty():
			guest.data["left"] = 0
			continue
		var pick: Ride = running.pick_random()
		guest.data["ride"] = pick
		guest.data["arrived"] = true
		guest.path = _around(guest.position, pick.position + Vector3(randf_range(-2, 2), 0, 5.0 if pick.seats.size() > 3 else 2.6))


## Außen um den Generator herum.
func _around(from: Vector3, to: Vector3) -> Array[Vector3]:
	var path: Array[Vector3] = []
	if to.x > 20.0 and from.x < 20.0:
		path.append(Vector3(20, 0, 14))
	elif from.x > 20.0 and to.x < 20.0:
		path.append(Vector3(20, 0, 14))
		if to.z < 5.0:
			path.append(Vector3(4.5, 0, 12))
	elif absf(from.x) < 3.5 and from.z > 5.0 and to.z < 5.0:
		path.append(Vector3(3.8 * (1.0 if to.x >= 0.0 else -1.0), 0, 7.0))
	path.append(to)
	return path


func _get_off(guest: Folk, ride: Ride) -> void:
	ride.riders.erase(guest)
	guest.data["left"] -= 1
	guest.data["ride"] = null
	guest.arms_up = false
	guest.rotation = Vector3(0, guest.rotation.y, 0)
	if ride == coaster_ride:
		guest.position = coaster.position + Vector3(-5.5, 0, 6.0)
	elif ride.pace > 3.0 and ride.seats.size() > 3:
		var out := guest.position - ride.position
		out.y = 0.0
		out = out.normalized() if out.length() > 0.5 else Vector3(0, 0, 1)
		var speed := (out + Vector3(0, 0, 0.7)).normalized() * randf_range(5, 9) + Vector3(0, randf_range(7, 11), 0)
		_throw(guest, null, speed)
	else:
		guest.position = Vector3(guest.position.x, 0, ride.position.z + (5.0 if ride.seats.size() > 3 else 3.0))


func _throw(guest: Folk, ride: Ride, speed: Vector3) -> void:
	if ride != null:
		ride.riders.erase(guest)
		guest.data["ride"] = null
	guest.data["fly"] = speed
	guest.data["left"] += 1
	flown += 1
	Kit.noise(self, ["grunt_1", "grunt_2"].pick_random(), 2.0, 1.6)


func _fly(guest: Folk, delta: float) -> void:
	var speed: Vector3 = guest.data["fly"]
	speed.y -= gravity * delta
	guest.data["fly"] = speed
	guest.position += speed * delta
	guest.position.x = clampf(guest.position.x, -22, 64)
	guest.position.z = clampf(guest.position.z, -21, 17)
	guest.arms_up = true
	guest.rotate_x(delta * 9.0)
	if guest.position.y <= 0.0:
		guest.position.y = 0.0
		guest.rotation = Vector3(0, randf() * TAU, 0)
		guest.data["fly"] = null
		guest.arms_up = false
		Kit.noise(self, "hammer", -4.0, 1.4)
		var shout := Kit.sign(guest, ["NOCHMAL!", "WUHUUU!", "Mein Hut!", "Schneller!"].pick_random(), Vector3(0, 2.2, 0), 0.32, Color(1, 0.9, 0.5))
		shout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		get_tree().create_timer(1.8, false).timeout.connect(shout.queue_free)


func _can_game(delta: float) -> void:
	if _reset_in > 0.0:
		_reset_in -= delta
		if _reset_in <= 0.0:
			for i in _cans.size():
				_cans[i].linear_velocity = Vector3.ZERO
				_cans[i].angular_velocity = Vector3.ZERO
				_cans[i].global_transform = Transform3D(Basis(), _can_home[i])
		return
	if _cans.is_empty() or _cans[0].freeze:
		return
	var down := 0
	for i in _cans.size():
		if _cans[i].global_position.distance_to(_can_home[i]) > 0.2 or _cans[i].global_basis.y.y < 0.7:
			down += 1
	if down == _cans.size():
		_reset_in = 2.0
		earn(tin_prize, _can_home[1] + Vector3.UP)
		say("ALLE NEUNE! Na gut, sechs. %d € für dich." % tin_prize)
		Kit.noise(self, "swell_big")


func pose() -> void:
	capacity = 20
	step = 4
	for i in rides.size():
		rides[i].have = rides[i].need
		rides[i].wired = true
		_garland(rides[i])
	rides[0].level = 3
	rides[2].level = 2
	money = 900
	for spot: Vector3 in [Vector3(5, 4, -13), Vector3(17, 9, -15), Vector3(24, 11, -6), Vector3(24, 1, 8), Vector3.ZERO, Vector3(14, 3, 15), Vector3(0, 0.9, 4.5)]:
		if spot == Vector3.ZERO:
			coaster.looping()
		else:
			coaster.plan(spot)
			coaster.place()
	coaster_ride.level = 3
	money = 240
	if "--fahrt" in OS.get_cmdline_user_args():
		board(coaster_ride, player)
		coaster.go()
	if "--bauen" in OS.get_cmdline_user_args():
		for i in 3:
			coaster.undo()
		coaster.start_building(player)
	done = "--feuerwerk" in OS.get_cmdline_user_args()
	for ride in rides:
		ride.pace = [1.0, 1.9, 3.4][ride.level - 1]
	for i in 12:
		_guest_in = 0.0
		_visitors(0.01)
	for i in guests.size():
		var ride: Ride = rides[i % 3]
		var free: Array[Node3D] = ride.seats.filter(func(seat: Node3D) -> bool: return not ride.riders.any(func(other: Folk) -> bool: return is_same(other.data["seat"], seat)))
		if free.is_empty():
			continue
		guests[i].data.merge({"ride": ride, "seat": free[0], "time": 5.0 + i}, true)
		ride.riders.append(guests[i])
