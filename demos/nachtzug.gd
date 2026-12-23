extends "res://jahrmarkt.gd"
## Der Jahrmarkt kommt per Zug: ankommen, ausklappen, Nacht überstehen, einpacken, weiterfahren.
## Anfangs reicht es kaum: Pfandflaschen, Handkurbel, Kleingeld aus fremden Taschen. Am Ende ist der Zug abbezahlt.
## Der Zug steht immer am selben Fleck, beim Fahren zieht die Welt vorbei. Im Tunnel wird der Ort getauscht.

const RAIL := -27.0
const FLANK := -25.3
const DECK := 1.2
const FRONT := 31.0  ## Hinterkante der Lok, dahinter alle 10 m ein Wagen
const TOP_SPEED := 26.0
const ACCELERATE := 5.0
const CRUISE := 13.0
const BRAKE := 6.0
const TUNNEL := 300.0
const NIGHT := 260.0  ## Sekunden von 21 bis 6 Uhr
const DEBT := 6000
const GRADES: Array[float] = [1.0, 2.0, 4.0, 8.0, 16.0]
const BOTTLES := 16
## So passen alle sieben Bahnen auf jeden Platz, für Bilder und Rechnerspieler.
const SPOTS: Array[Vector3] = [Vector3(14.5, 0, -11), Vector3(7, 0, -2.5), Vector3(-19.5, 0, -12.5), Vector3(3.6, 0, -12.5), Vector3(-5, 0, 0), Vector3(-8.5, 0, -11.5), Vector3(-17, 0, -1)]
const PLACES: Array[Dictionary] = [
	{"title": "Waldlichtung", "ground": "laub", "tint": Color(0.55, 0.55, 0.62), "top": Color(0.015, 0.02, 0.06), "horizon": Color(0.09, 0.09, 0.2), "fog": Color(0.65, 0.6, 0.9), "thick": 0.014, "pay": 1.0, "police": 80.0},
	{"title": "Wüstenrand", "ground": "wueste", "tint": Color(0.75, 0.55, 0.5), "top": Color(0.05, 0.02, 0.09), "horizon": Color(0.34, 0.13, 0.12), "fog": Color(1.0, 0.65, 0.5), "thick": 0.008, "pay": 1.6, "police": 60.0},
	{"title": "Containerhafen", "ground": "beton", "tint": Color(0.5, 0.55, 0.6), "top": Color(0.01, 0.04, 0.06), "horizon": Color(0.08, 0.2, 0.22), "fog": Color(0.6, 0.9, 0.95), "thick": 0.012, "pay": 2.3, "police": 45.0},
]

class Cargo:
	var ride: Ride
	var cost := 0
	var grade := 0  ## Ausbau
	var step_cost := 20  ## der erste Ausbau, jeder weitere kostet dreimal so viel
	var stars: Node3D
	var reach := 4.0
	var owned := false
	var out := false
	var up := false  ## steht oder klappt gerade auf
	var spot := Vector3.ZERO
	var busy := false
	var slot := 0
	var bundle: Node3D
	var wall: CollisionShape3D  ## die Ladung, solange sie auf dem Wagen liegt
	var garland: Node3D

var cargo: Array[Cargo] = []
var debt := DEBT
var charge := 0.0  ## Schwung in der Handkurbel vom Karussell
var bottles := 0  ## abgegebene Pfandflaschen
var coins: Array[Dictionary] = []
var cannon: Ride
var fun := {}  ## eingeschalteter Unsinn
var place := 0
var clearing: Clearing  ## der erste Ort, bleibt immer geladen
var toys: Fun  ## alles zum Herumtrödeln
var my_hat := &""
var next_place := 1
var halts := 1
var driving := false
var way := 0.0
var travel := 0.0
var night := 0.0
var dawn := false
var tent: Cargo
var covered := false
var officer: Folk
var officer_in := 50.0
var fooled := 0
var caught := 0

var coop: Coop
var acting: Coop.Mate  ## für diesen Mitspieler rechnet der Gastgeber gerade
var wheel_texts: Array[Label3D] = []

var _scene: Node3D
var _world: WorldEnvironment
var _moon: DirectionalLight3D
var _ground_look: StandardMaterial3D
var _ground_mesh: MeshInstance3D
var _sleepers := MultiMeshInstance3D.new()
var _wheels: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _tunnel: Node3D
var _swapped := false
var _smoke: CPUParticles3D
var _rail: AudioStreamPlayer
var _chuff: AudioStreamPlayer
var _machines: Node3D
var _disguise: Node3D
var _placing: Cargo
var _spot := Vector3.ZERO
var _spot_good := false
var _ring: MeshInstance3D
var _ring_look: StandardMaterial3D
var _looked := false
var _wagon_count := 1
var _safe_body: Node3D


func setup() -> void:
	coop = get_tree().root.get_node_or_null(^"Coop") as Coop
	title = "Der Jahrmarkt kommt per Zug"
	accent = Color(0.85, 0.6, 1.0)
	money = 0
	capacity = 2
	tin_prize = 3
	player.capacity = 3
	player.home = Vector3(24, 0, -21)
	player.look(PI, 0.0)
	_torch()
	_land()
	_speaker(Vector3(21.4, 5.2, RAIL + 1.5))
	clearing = Clearing.new(_bulb_glow)
	add_child(clearing)
	_scene = _dress(place)
	_train()
	_office()
	var far := Vector3(0, -60, 0)
	_carousel(far)
	_add_cargo(rides[-1], 0, 5.2, 40)
	rides[-1].price = 1
	_crank(rides[-1])
	_tins(far)
	_add_cargo(rides[-1], 30, 3.4, 40)
	rides[-1].price = 2
	_tent(far)
	_add_cargo(rides[-1], 110, 4.4, 80)
	tent = cargo[-1]
	_ship(far)
	_add_cargo(rides[-1], 260, 5.4, 100)
	rides[-1].price = 4
	_coaster(far)
	_add_cargo(rides[-1], 450, 5.6, 130)
	_wheel(far)
	_add_cargo(rides[-1], 900, 6.4, 130)
	rides[-1].price = 7
	_cannon(far)
	_add_cargo(rides[-1], 1500, 4.0, 200)
	for ride in rides:
		ride.have = ride.need
	for can in _cans:
		can.freeze = true
	_own(cargo[0])
	if not guest():
		_litter()
	toys = Fun.new(self)
	clearing.add_child(toys)
	if not guest():
		toys.scatter()
		for i in 14:
			toys.tempt(new_guest(), true)
	_ring_look = Kit.paint(Color(0.5, 1.0, 0.7, 0.6), 0.5, 0.0, 1.5).duplicate()
	_ring = Kit.ring(self, 0.95, 1.0, Vector3.ZERO, _ring_look)
	_ring.visible = false
	steps = [
		[func() -> String: return "0 € und ein Zug auf Pump. Sammel Pfandflaschen und wirf sie in die Kiste am Zug (%d von 5)" % bottles, func() -> bool: return bottles >= 5],
		["Geh zum Karussell-Wagen, nimm es mit E und such ihm einen Platz.", func() -> bool: return cargo[0].out],
		["Für einen Motor fehlt das Geld. Kurbel selbst! Schnell genug, und die Leute verlieren ihr Kleingeld.", func() -> bool: return charge > 20.0],
		[func() -> String: return "Leer die grüne Kasse und bring das Geld zum Tresor am Zug (%d von 20 €)" % mini(banked, 20), func() -> bool: return banked >= 20],
		["Am goldenen Stern baust du eine Bahn aus. Das Karussell bekommt so einen Motor.", func() -> bool: return cargo.any(func(piece: Cargo) -> bool: return piece.grade > 0)],
		["Spar auf das Wahrsagerzelt. Drinnen sitzt, sagen wir, keine Wahrsagerin.", func() -> bool: return tent.out],
		["Bald schaut der Wachtmeister vorbei. Zieh dann am roten Seil am Zelt, damit er nichts findet.", func() -> bool: return fooled > 0],
		["Pack alles ein (E am Wagen), steig vorn auf den Zug und zieh den Hebel zur Abfahrt.", func() -> bool: return halts >= 2 and not driving],
		["Neuer Ort, reichere Leute, strengere Polizei. Spar auf die Achterbahn und bau eine Runde.", func() -> bool: return coaster.closed],
		[func() -> String: return "Zahl Frau Zange aus, dann gehört der Zug dir (noch %d €)" % debt, func() -> bool: return debt <= 0],
	]


## ---- Zu mehreren ----

func guest() -> bool:
	return coop != null and not coop.hosting


func _ready() -> void:
	super()
	if coop != null:
		coop.begin(self)


## Führt etwas so aus, als säße der Mitspieler hier.
func act_as(mate: Coop.Mate, what: Callable) -> void:
	var own := [player, purse, _seat_ride, _scare]
	player = mate.player
	purse = mate.purse
	_seat_ride = mate.seat_ride
	_scare = mate.scare
	acting = mate
	what.call()
	acting = null
	mate.purse = purse
	mate.seat_ride = _seat_ride
	mate.scare = _scare
	player = own[0]
	purse = own[1]
	_seat_ride = own[2]
	_scare = own[3]


func each_player(what: Callable) -> void:
	what.call()
	if coop != null and coop.hosting and acting == null:
		for mate: Coop.Mate in coop.playing():
			act_as(mate, what)


func elsewhere(what: StringName, target: Variant = null) -> bool:
	if not guest() or coop.applying:
		return false
	if what == &"nehmen":
		if target is Item:
			coop.ask(&"ding", target.no)
		elif Coop.here(target):
			return false
		else:
			coop.ask(&"griff", Kit.usables.find(target))
	else:
		coop.ask(what, target)
	return true


func frozen() -> bool:
	return paused and coop == null


func pause(on: bool) -> void:
	super(on)
	if coop != null:
		get_tree().paused = false


func again() -> void:
	if coop == null:
		super()


func leave() -> void:
	if coop != null:
		coop.quit()
	super()


func say(text: String, seconds := 3.0) -> void:
	if guest():
		return
	if acting != null:
		coop.happened.rpc_id(acting.id, &"sagen", [text, seconds])
		return
	super(text, seconds)
	if coop != null and coop.game != null:
		coop.tell(&"sagen", [text, seconds])


func show_money(amount: int, at: Vector3) -> void:
	super(amount, at)
	if coop != null and coop.hosting and at != Vector3.INF:
		coop.tell(&"geld", [amount, at])


func add_item(item: Item, at: Vector3) -> Item:
	if not guest():
		_numbers += 1
		item.no = _numbers
	return super(item, at)


var _numbers := 0


func make_item(kind: StringName) -> Item:
	if Fun.THINGS.has(kind):
		return Fun.make(kind)
	if kind != &"flasche":
		return super(kind)
	var item := Item.new(&"flasche", 0.13, "Pfandflasche")
	var glass := Kit.paint(Color(0.25, 0.9, 0.45), 0.1, 0.1, 0.9)
	Kit.tube(item, 0.09, 0.26, Vector3.ZERO, glass)
	Kit.tube(item, 0.035, 0.16, Vector3(0, 0.2, 0), glass)
	return item


func taken(seat: Node3D) -> bool:
	if coop != null and coop.playing().any(func(mate: Coop.Mate) -> bool: return mate.player.seat == seat):
		return true
	return super(seat)


func anyone_in(ride: Ride) -> bool:
	if coop != null and coop.playing().any(func(mate: Coop.Mate) -> bool: return mate.player.seat != null and mate.seat_ride == ride):
		return true
	return super(ride)


func clear_seats(seats: Array[Node3D]) -> void:
	each_player(func() -> void:
		if player.seat in seats and not guest():
			_leave_seat(Vector3.ZERO))


func board(ride: Ride, by: Player) -> void:
	super(ride, by)
	if acting != null and by.seat != null:
		acting.sits += 1


func _leave_seat(push: Vector3) -> void:
	super(push)
	if acting != null:
		coop.stood.rpc_id(acting.id, push, acting.sits)


## Setzt jemanden auf etwas, das keine Bahn ist.
func sit_on(seat: Node3D, by: Player) -> void:
	by.sit(seat)
	_seat_ride = null
	if acting != null:
		acting.sits += 1


func stand_up(push := Vector3(0, 1.5, 0)) -> void:
	_step_off(push)
	if acting != null:
		coop.stood.rpc_id(acting.id, push, acting.sits)


func _step_off(push: Vector3) -> void:
	var seat := player.seat
	var beside := seat.global_transform * Vector3(1.1 if seat.has_meta(&"cart") else 0.0, 0.25, 0.0 if seat.has_meta(&"cart") else 0.85)
	player.stand(push)
	player.position = beside
	player.flying = false


## Wirft eine Spielfigur durch die Gegend, egal an welchem Rechner sie sitzt.
func hurl(who: Player, push: Vector3) -> void:
	if coop != null:
		for mate: Coop.Mate in coop.playing():
			if mate.player == who:
				coop.shoved.rpc_id(mate.id, push)
				return
	fling(who, push)


func fling(who: Player, push: Vector3) -> void:
	if who.seat != null:
		return
	who.position.y += 0.15
	who.velocity = push
	who.flying = true
	Kit.noise(self, "grunt_1", 0.0, 0.9)


func cream(who: Player) -> void:
	if coop != null:
		for mate: Coop.Mate in coop.playing():
			if mate.player == who:
				coop.happened.rpc_id(mate.id, &"sahne", [])
				return
	hud.cream()


func hat_of(who: Player) -> StringName:
	if coop != null:
		for mate: Coop.Mate in coop.mates.values():
			if mate.player == who:
				return mate.hat
	return my_hat


func next_hat() -> void:
	var fresh := Fun.HATS[(Fun.HATS.find(acting.hat if acting != null else my_hat) + 1) % Fun.HATS.size()]
	if acting != null:
		acting.hat = fresh
	else:
		my_hat = fresh


func my_color() -> Color:
	return coop.my_color if coop != null else Coop.COLORS[0]


## Erst aus der Tasche, dann aus dem Tresor. Negativ heißt zurück.
func take_money(sum: int) -> void:
	if sum <= 0:
		money -= sum
		return
	var pocket := mini(purse, sum)
	purse -= pocket
	money -= sum - pocket


func fine(reason: String) -> void:
	var sum := mini(5, money + purse)
	take_money(sum)
	say("%s: %d € Bußgeld." % [reason, sum], 3.0)
	Kit.noise(self, "whistle", 0.0, 1.4)


func lose_coin(at: Vector3, speed: Vector3, value := 1) -> void:
	var node := _coin()
	node.position = at
	coins.append({"node": node, "value": maxi(1, roundi(value * pay)), "speed": speed * 0.6 + Vector3(randf_range(-1, 1), randf_range(1, 3), randf_range(-1, 1))})


func shove() -> void:
	toys.shove()


func sit_here(ride: Ride, seat: Node3D) -> void:
	_seat_ride = ride
	player.sit(seat)


func leave_seat_here(push: Vector3) -> void:
	if player.seat in Kit.seats:
		_step_off(push)
	else:
		_leave_seat(push)


func values() -> Array:
	return [money, earned, debt, capacity, blackout, night, dawn, next_place, halts, charge, bottles, banked, step, done, fooled]


## Zieht beim Mitspieler alles nach, was beim Gastgeber gilt.
func follow(state: Dictionary) -> void:
	var before := next_place
	var now: Array = state["werte"]
	earned = now[1]
	debt = now[2]
	capacity = now[3]
	blackout = now[4]
	night = now[5]
	dawn = now[6]
	next_place = now[7]
	halts = now[8]
	charge = now[9]
	bottles = now[10]
	banked = now[11]
	step = now[12]
	done = now[13]
	fooled = now[14]
	if next_place != before:
		(get_meta(&"write") as Callable).call()
	for i in cargo.size():
		var goal: Array = state["wagen"][i]
		var piece := cargo[i]
		if goal[0] and not piece.owned:
			_own(piece, coop.got > 0)
		while piece.grade < goal[2]:
			_grade_up(piece)
		if goal[1] != piece.up and not piece.busy:
			if goal[1]:
				unpack(piece, goal[3])
			else:
				pack(piece)
	money = 1000000  # für die Strecke zahlt der Gastgeber
	coaster.follow(state["strecke"])
	money = now[0]
	for i in rides.size():
		var goal: Array = state["bahnen"][i]
		var ride := rides[i]
		ride.level = goal[0]
		ride.box = goal[1]
		ride.till_text.text = "%d €" % ride.box if ride.box > 0 else ""
		ride.broken = goal[2]
		ride.till_text.modulate = Color(1.0, 0.4, 0.3) if ride.broken else Color(0.6, 1.0, 0.7)
		if cargo[_cargo_of(ride)].out:
			ride.wired = goal[3]
		var off: float = goal[4] - ride.turn
		ride.turn = goal[4] if absf(off) > 1.0 else ride.turn + off * 0.15
	var train: Array = state["zug"]
	coaster.running = train[2]
	coaster.speed = train[1]
	coaster.head = train[0] if absf(train[0] - coaster.head) > 6.0 else lerpf(coaster.head, train[0], 0.25)
	var places: Array = state["muenzen"]
	while coins.size() > places.size():
		(coins.pop_back()["node"] as Node3D).queue_free()
	while coins.size() < places.size():
		coins.append({"node": _coin()})
	for i in places.size():
		(coins[i]["node"] as Node3D).position = places[i]
	for i in (state["dosen"] as Array).size():
		_cans[i].freeze = true
		_cans[i].global_transform = state["dosen"][i]
	for i in wheel_texts.size():
		wheel_texts[i].text = state["walzen"][i]
	if state["tarnung"] != covered:
		cover(state["tarnung"])
	if state["quatsch"] != fun:
		fun = state["quatsch"]
		_apply_fun()
	var trip: Array = state["fahrt"]
	if trip[0]:
		if not driving:
			_roll()
		if absf(travel - trip[1]) > 0.25:
			travel = trip[1]
			way = trip[2]
	elif driving:
		_arrive()
	if not driving and place != state["ort"]:
		_scene.queue_free()
		place = state["ort"]
		_scene = _dress(place)


func _cargo_of(ride: Ride) -> int:
	for i in cargo.size():
		if cargo[i].ride == ride:
			return i
	return 0


func _physics_process(delta: float) -> void:
	if not guest():
		super(delta)
		return
	clock += delta
	if driving:
		_drive(delta)
	else:
		_smoke.speed_scale = 0.3
		_sky()
		_aim_ring()
	_ambient(delta)
	if coaster.running:
		coaster.head += coaster.speed * delta
	coaster._place_cars()
	_coaster_looks()
	for ride in rides:
		_show_ride(ride, delta)
	for coin in coins:
		(coin["node"] as Node3D).rotation.y += delta * 5.0


## ---- Welt ----

func _land() -> void:
	_moon = DirectionalLight3D.new()
	_moon.shadow_enabled = true
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_moon.directional_shadow_max_distance = 48.0
	_moon.rotation_degrees = Vector3(-38, 30, 0)
	add_child(_moon)
	var plane := PlaneMesh.new()
	plane.size = Vector2(500, 300)
	_ground_mesh = Kit.show(self, plane, Vector3(10, 0, 0), null)
	Kit.solid(self, Vector3(500, 1, 300), Vector3(10, -0.5, 0))
	Kit.solid(self, Vector3(130, 6, 0.4), Vector3(14, 3, -30.2))
	Kit.solid(self, Vector3(130, 6, 0.4), Vector3(14, 3, 21))
	Kit.solid(self, Vector3(0.4, 6, 60), Vector3(-46, 3, -5))
	Kit.solid(self, Vector3(0.4, 6, 60), Vector3(66, 3, -5))
	Kit.box(self, Vector3(500, 0.24, 3.4), Vector3(0, 0.08, RAIL), Kit.paint(Color(0.3, 0.27, 0.27), 1.0))
	for side: float in [-0.85, 0.85]:
		Kit.box(self, Vector3(500, 0.14, 0.1), Vector3(0, 0.36, RAIL + side), Kit.paint(Color(0.55, 0.5, 0.48), 0.25, 0.9))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Kit.box_mesh(Vector3(0.3, 0.14, 2.5))
	many.instance_count = 260
	for i in 260:
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(-90 + i * 0.8, 0.24, RAIL)))
	_sleepers.multimesh = many
	_sleepers.material_override = Kit.skin("dielen", Color(0.6, 0.45, 0.35), 1.0)
	add_child(_sleepers)
	for i in 8:
		var pole := Node3D.new()
		add_child(pole)
		pole.position = Vector3(-140 + i * 38, 0, -32.5)
		Kit.tube(pole, 0.12, 6.0, Vector3(0, 3, 0), Kit.skin("dielen", Color(0.6, 0.45, 0.35), 1.0))
		Kit.box(pole, Vector3(38, 0.03, 0.03), Vector3(19, 5.75, 0), Kit.paint(Color(0.05, 0.05, 0.05)))
		pole.set_meta(&"x", pole.position.x)
		_poles.append(pole)
	_tunnel = Node3D.new()
	add_child(_tunnel)
	_tunnel.visible = false
	var brick := Kit.skin("ziegel", Color(0.45, 0.38, 0.4), 2.2)
	for side: float in [-1.0, 1.0]:
		Kit.box(_tunnel, Vector3(TUNNEL, 9, 1), Vector3(TUNNEL / 2.0, 4.5, side * 4.2), brick)
		Kit.box(_tunnel, Vector3(3, 14, 16), Vector3(1.5, 7, side * 11.6), brick)
		Kit.box(_tunnel, Vector3(3, 14, 16), Vector3(TUNNEL - 1.5, 7, side * 11.6), brick)
	Kit.box(_tunnel, Vector3(TUNNEL, 1, 9.4), Vector3(TUNNEL / 2.0, 8.6, 0), brick)
	for i in 15:
		Kit.ball(_tunnel, 0.16, Vector3(10 + i * 20, 6, -3.5), Kit.paint(Color(1.0, 0.7, 0.4), 0.5, 0.0, 6.0))
		Kit.lamp(_tunnel, Vector3(10 + i * 20, 6, -3.0), Color(1.0, 0.7, 0.4), 2.0, 11.0)
	_rail = Kit.hum(self, "rail_fast", -15.0) as AudioStreamPlayer
	_chuff = Kit.hum(self, "chuff", -17.0) as AudioStreamPlayer


func _dress(which: int) -> Node3D:
	var theme := PLACES[which]
	if _world != null:
		_world.queue_free()
	_world = Kit.world(self, theme["top"], theme["horizon"], 0.85, theme["thick"], theme["fog"])
	if which == 0:
		var night_sky := ShaderMaterial.new()
		night_sky.shader = load("res://modelle/nacht.gdshader")
		night_sky.set_shader_parameter(&"oben", theme["top"])
		night_sky.set_shader_parameter(&"unten", theme["horizon"])
		_world.environment.sky.sky_material = night_sky
		_world.environment.volumetric_fog_sky_affect = 0.35
	_moon.light_color = Color(0.55, 0.65, 1.0)
	_moon.light_energy = 0.9
	_ground_look = Kit.skin(theme["ground"], theme["tint"], 4.0).duplicate()
	_ground_mesh.material_override = _ground_look
	pay = theme["pay"]
	var node := Node3D.new()
	add_child(node)
	clearing.visible = which == 0
	clearing.position = Vector3(0, 0.0 if which == 0 else -300.0, 0)
	if which != 0:
		var wood := Kit.skin("dielen", Color(0.6, 0.45, 0.42), 1.5)
		for x: float in [-3.4, 3.4]:
			Kit.box(node, Vector3(0.6, 5.0, 0.6), Vector3(x, 2.5, 18), wood)
		Kit.box(node, Vector3(9.0, 1.3, 0.3), Vector3(0, 5.2, 18), Kit.paint(Color(0.35, 0.1, 0.25), 0.7))
		Kit.sign(node, (theme["title"] as String).to_upper(), Vector3(0, 5.2, 17.82), 0.75, Color(1.0, 0.8, 0.5), Vector3(0, 180, 0), 1.2)
	match which:
		0:
			pass  # steht in Clearing
		1:
			var rock := Kit.skin("wueste", Color(0.55, 0.32, 0.3), 3.0)
			var green := Kit.paint(Color(0.16, 0.3, 0.2), 0.9)
			for i in 26:
				var angle := i * TAU / 26.0 + 0.1
				var far := 62.0 + (i * 13 % 23)
				var big := 7.0 + (i * 5 % 8)
				var at := Vector3(10.0 + cos(angle) * (far + 16.0), 0, sin(angle) * far)
				Kit.tube(node, big, big * 1.2, at + Vector3(0, big * 0.5, 0), rock, Vector3.ZERO, big * 0.7)
			for i in 34:
				var angle := i * TAU / 34.0
				var at := Vector3(10.0 + cos(angle) * 57.0, 0, sin(angle) * (26.0 + i % 5))
				if absf(at.z - RAIL) < 4.0 or absf(at.x) < 5.0 and at.z > 0.0:
					continue
				var stem := CapsuleMesh.new()
				stem.radius = 0.28
				stem.height = 2.4 + i % 3
				Kit.show(node, stem, at + Vector3(0, stem.height / 2.0, 0), green)
				Kit.tube(node, 0.16, 0.9, at + Vector3(0.6, 1.5, 0), green)
				Kit.tube(node, 0.13, 0.6, at + Vector3(0.35, 1.1, 0), green, Vector3(0, 0, 90))
		2:
			for i in 46:
				var side := i % 3
				var along := (i / 3) * 7.0 - 44.0
				var at: Vector3 = [Vector3(along, 0, 25.0), Vector3(along, 0, -38.0), Vector3(69.0, 0, -20.0 + (i / 3) * 3.4)][side]
				if side == 0 and absf(along) < 6.0 or side == 2 and i > 36:
					continue
				for level in 1 + (i * 5) % 3:
					var paint := Kit.paint(Color.from_hsv(fmod(i * 0.23 + level * 0.31, 1.0), 0.6, 0.45), 0.6, 0.3)
					Kit.box(node, Vector3(6.2, 2.6, 2.6), at + Vector3(0, 1.3 + level * 2.62, 0), paint, Vector3(0, 90.0 if side == 2 else 0.0, 0))
			var yellow := Kit.paint(Color(0.8, 0.6, 0.12), 0.5, 0.3)
			for x: float in [-30.0, 24.0, 58.0]:
				for leg: float in [-4.0, 4.0]:
					Kit.box(node, Vector3(0.8, 22, 0.8), Vector3(x + leg, 11, 36), yellow)
				Kit.box(node, Vector3(9, 1.0, 1.0), Vector3(x, 21, 36), yellow)
				Kit.box(node, Vector3(1.2, 1.2, 34), Vector3(x, 22.4, 32), yellow)
				Kit.ball(node, 0.4, Vector3(x, 23.6, 16), Kit.paint(Color(1, 0.15, 0.1), 0.4, 0.0, 6.0))
	return node


## ---- Zug ----

func _x_of(slot: int) -> float:
	return FRONT - 5.0 - slot * 10.0


func _train() -> void:
	var loco := Node3D.new()
	add_child(loco)
	loco.position = Vector3(FRONT, 0, RAIL)
	_smoke = TrainParts.loco(loco, _wheels)
	_wagon(0)


func _wagon(slot: int) -> Node3D:
	var node := AnimatableBody3D.new()
	node.sync_to_physics = false
	node.position = Vector3(_x_of(slot), 0, RAIL)
	add_child(node)
	var planks := Kit.skin("dielen", [Color(0.8, 0.55, 0.5), Color(0.95, 0.75, 0.55), Color(0.6, 0.5, 0.75), Color(0.6, 0.7, 0.6), Color(0.6, 0.65, 0.8), Color(0.9, 0.6, 0.45), Color(0.7, 0.7, 0.5)][slot % 7], 2.0)
	var steel := Kit.skin("rost", Color(0.5, 0.4, 0.38), 1.5, 0.5)
	for part: Array in [[Vector3(9.5, 0.2, 3.4), Vector3(0, DECK - 0.1, 0)], [Vector3(1.0, 0.12, 2.0), Vector3(-5.0, DECK - 0.07, 0)]]:
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = part[0]
		shape.shape = form
		shape.position = part[1]
		node.add_child(shape)
	Looks.wagon(node, DECK, slot, planks, steel)
	for x: float in [-3.4, -2.2, 2.2, 3.4]:
		for z: float in [-1.0, 1.0]:
			TrainParts.wheel(node, Vector3(x, 0.82, z), 0.42, _wheels)
	Kit.lamp(node, Vector3(-4.6, DECK + 3.2, 2.2), Color(1.0, 0.75, 0.45), 1.1, 8.0)
	return node


## Klappe an der Zugseite, vom Boden aus zu greifen.
func _hatch(at: Vector3, name_shown: String, color: Color, hint: Variant, use: Callable, parent: Node3D = null) -> StaticBody3D:
	var body := Kit.solid(self if parent == null else parent, Vector3(1.3, 0.85, 0.25), at)
	Looks.hatch(body, color)
	Kit.sign(body, name_shown, Vector3(0, 0.06, 0.12), 0.28 if name_shown.length() < 7 else (0.21 if name_shown.length() < 9 else 0.15), Color(1, 0.95, 0.85), Vector3.ZERO, 1.2)
	Kit.usable(body, hint, use)
	return body


func _office() -> void:
	var z := FLANK + 0.2
	_safe_body = _hatch(Vector3(23.5, 0.95, z), "TRESOR", Color(0.25, 0.3, 0.38), func() -> String: return "%d € einzahlen" % purse if purse > 0 else "", func(_by: Player) -> void: work(_safe_body, player))
	_safe_body.set_meta(&"safe", true)
	_hatch(Vector3(25.0, 0.95, z), "STROM", Color(0.5, 0.3, 0.1), func() -> String:
		return "Sicherung rein" if blackout else "stärkerer Dynamo, %d + 3 (%d €)" % [capacity, dynamo_cost()], func(_by: Player) -> void:
		if blackout:
			if load_now() > capacity:
				say("Zu viel Last (%d von %d). Stell etwas langsamer oder kauf mehr Strom." % [load_now(), capacity], 5.0)
				Kit.noise(self, "summer", -8.0)
				if money < dynamo_cost():
					return
				spend(dynamo_cost())
				capacity += 3
				if load_now() > capacity:
					return
			blackout = false
			Kit.noise(self, "winding", 2.0)
		elif money >= dynamo_cost():
			spend(dynamo_cost())
			capacity += 3
			Kit.noise(self, "hammer")
		else:
			say("Dafür fehlt dir Geld"))
	_hatch(Vector3(26.5, 0.95, z), "WAGEN", Color(0.2, 0.42, 0.3), func() -> String:
		var next := _for_sale()
		return "Der Zug ist komplett" if next == null else "%s anhängen (%d €)" % [next.ride.title, next.cost], func(_by: Player) -> void: buy())
	_hatch(Vector3(22.0, 0.95, z), "SCHULDEN", Color(0.45, 0.12, 0.15), func() -> String:
		return "" if debt <= 0 else "%d € abzahlen (noch %d €)" % [mini(money, debt), debt], func(_by: Player) -> void: pay_debt())
	var crate := Kit.solid(self, Vector3(1.5, 0.8, 1.1), Vector3(19.4, 0.4, FLANK + 0.9))
	Looks.bottle_crate(crate)
	Kit.sign(crate, "PFAND", Vector3(0, 0.85, 0), 0.32, Color(0.7, 1.0, 0.6), Vector3.ZERO, 1.3).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(crate, func() -> String: return "Flaschen abgeben" if player.hands.any(func(item: Item) -> bool: return item.kind == &"flasche") else "", func(_by: Player) -> void:
		for item: Item in player.hands.duplicate():
			if item.kind == &"flasche":
				_deposit(item))
	var toys := [[&"mond", "MONDLUFT"], [&"kopf", "DICKE KÖPFE"], [&"dreh", "ÜBERDREHEN"]]
	for i in toys.size():
		var toy: StringName = toys[i][0]
		_hatch(Vector3(22.2 + i * 1.5, DECK + 0.8, RAIL - 1.45), toys[i][1], Color(0.5, 0.2, 0.55), func() -> String:
			return "erst Frau Zange auszahlen" if debt > 0 else ("wieder normal" if fun.has(toy) else "an!"), func(_by: Player) -> void: nonsense(toy))
	# Rampe aufs Trittbrett
	Kit.block(self, Vector3(1.6, 0.14, 2.6), Vector3(29.0, 0.55, FLANK + 1.0), Kit.skin("dielen", Color(0.8, 0.6, 0.5), 1.0), Vector3(27.5, 0, 0))
	var lever := Kit.block(self, Vector3(0.5, 1.0, 0.5), Vector3(30.0, DECK + 0.5, RAIL - 0.6), Kit.paint(Color(0.9, 0.7, 0.1), 0.5))
	Kit.tube(lever, 0.04, 0.6, Vector3(0, 0.7, 0), Kit.paint(Color(0.2, 0.2, 0.2), 0.3, 0.8), Vector3(0, 0, -20))
	Kit.ball(lever, 0.1, Vector3(0.1, 1.0, 0), Kit.paint(Color(0.9, 0.1, 0.08), 0.3, 0.0, 0.5))
	Kit.sign(lever, "ABFAHRT", Vector3(0, 1.35, 0), 0.24, Color(1, 0.85, 0.4), Vector3.ZERO, 1.3).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(lever, func() -> String: return "" if driving else "abfahren: %s" % PLACES[next_place]["title"], func(_by: Player) -> void: depart())
	var map := Kit.block(self, Vector3(2.4, 1.4, 0.12), Vector3(28.0, DECK + 1.5, RAIL - 1.55), Kit.skin("dielen", Color(0.7, 0.5, 0.4), 0.8))
	Kit.box(map, Vector3(0.1, 0.9, 0.1), Vector3(0, -1.1, 0), Kit.paint(Color(0.3, 0.2, 0.15)))
	var label := Kit.sign(map, "", Vector3(0, 0, 0.08), 0.27, Color(1, 0.9, 0.7), Vector3.ZERO, 1.2)
	var write := func() -> void: label.text = "NÄCHSTER HALT\n%s\nzahlt x%.1f" % [PLACES[next_place]["title"], PLACES[next_place]["pay"]]
	write.call()
	Kit.usable(map, func() -> String: return "" if driving else "anderes Ziel wählen", func(_by: Player) -> void:
		if driving:
			return
		next_place = (next_place + 1) % PLACES.size()
		if next_place == place:
			next_place = (next_place + 1) % PLACES.size()
		write.call()
		Kit.noise(self, "switch"))
	set_meta(&"write", write)


func _add_cargo(ride: Ride, cost: int, reach: float, step_cost: int) -> void:
	var piece := Cargo.new()
	piece.step_cost = step_cost
	piece.ride = ride
	piece.cost = cost
	piece.reach = reach
	ride.visible = false
	cargo.append(piece)
	var post := Looks.workshop(ride, ride.till.position + Vector3(0.85, 0.1, 0))
	Kit.sign(post, "★", Vector3(0, 0.75, 0), 0.5, Color(1, 0.85, 0.3), Vector3.ZERO, 1.6).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	piece.stars = post
	Kit.usable(post, func() -> String:
		if piece.grade >= GRADES.size() - 1:
			return "%s ist voll ausgebaut" % ride.title
		return "%s, Preis verdoppeln (%d €)" % ["Motor einbauen" if ride == rides[0] and piece.grade == 0 else "ausbauen", upgrade_cost(piece)], func(_by: Player) -> void: upgrade(piece))


func upgrade_cost(piece: Cargo) -> int:
	return piece.step_cost * int(pow(3.0, piece.grade))


func dynamo_cost() -> int:
	return int(20.0 * pow(1.7, (capacity - 2) / 3.0))


func upgrade(piece: Cargo) -> void:
	if piece.grade >= GRADES.size() - 1:
		return
	if money < upgrade_cost(piece):
		say("Der Ausbau kostet %d €" % upgrade_cost(piece))
		return
	spend(upgrade_cost(piece))
	_grade_up(piece)
	_check_load()


func _grade_up(piece: Cargo) -> void:
	piece.grade += 1
	piece.ride.worth = GRADES[piece.grade]
	if piece.ride == rides[0] and piece.grade == 1:
		piece.ride.power = 1
		piece.ride.level = 1
	Kit.ball(piece.stars, 0.13, Vector3(0, 1.1 + piece.grade * 0.28, 0), Kit.paint(Color(1.0, 0.8, 0.3), 0.3, 0.3, 4.0))
	Kit.noise(self, "swell_big", -2.0)
	Kit.pop(self, piece.stars.global_position + Vector3.UP, Color(1, 0.8, 0.3), 40, 6.0)


func pay_debt() -> void:
	var sum := mini(money, debt)
	if sum <= 0:
		return
	spend(sum)
	debt -= sum
	Kit.noise(self, "muenze", 0.0)
	say("Noch %d €. „Ich komme wieder“, sagt Frau Zange." % debt if debt > 0 else "ABBEZAHLT! Der Zug gehört euch. Jetzt darf Quatsch gebaut werden.", 5.0)


func on_done() -> void:
	Kit.noise(self, "whistle", 6.0)


## Drei Schalter für die Zeit danach.
func nonsense(toy: StringName) -> void:
	if debt > 0:
		say("Erst die Schulden, dann das Vergnügen.")
		return
	if fun.has(toy):
		fun.erase(toy)
	else:
		fun[toy] = true
	_apply_fun()
	Kit.noise(self, "lever_throw", 2.0)
	Kit.noise(self, "swell", 0.0)


func _apply_fun() -> void:
	gravity = 2.5 if fun.has(&"mond") else 13.0
	player.gravity = 3.5 if fun.has(&"mond") else 14.0
	for someone in guests:
		someone.big_head(2.2 if fun.has(&"kopf") else 1.0)
	for ride in rides:
		ride.levels = 5 if fun.has(&"dreh") else 3
		ride.level = mini(ride.level, ride.levels)


## ---- Kleinvieh: Flaschen, Kurbel, Münzen ----

func _litter() -> void:
	for i in BOTTLES - 4:
		_bottle(Vector3(randf_range(-14, 40), 0.4, randf_range(-19, 14)))


func _bottle(at: Vector3) -> void:
	var item := make_item(&"flasche")
	add_item(item, at)
	item.rotation_degrees = Vector3(90, randf() * 360.0, 0)


func _deposit(item: Item) -> void:
	drop(item)
	if item.kind == &"flasche":
		bottles += 1
	earn(roundi(pay * (1 if item.kind == &"flasche" else item.value)), Vector3(19.4, 1.6, FLANK + 0.9))
	Kit.noise(self, "glass_1", -8.0)


func _crank(ride: Ride) -> void:
	ride.power = 0
	var post := Kit.block(ride, Vector3(0.6, 1.0, 0.6), Vector3(-4.3, 0.5, 3.0), Kit.skin("rost", Color(0.9, 0.6, 0.4), 0.8, 0.5))
	var arm := Node3D.new()
	post.add_child(arm)
	arm.position = Vector3(0, 0.2, 0.36)
	Kit.box(arm, Vector3(0.09, 0.6, 0.07), Vector3(0, 0.25, 0), Kit.paint(Color(0.6, 0.6, 0.62), 0.3, 0.9))
	Kit.tube(arm, 0.06, 0.3, Vector3(0, 0.5, 0.15), Kit.paint(Color(0.9, 0.15, 0.1), 0.5), Vector3(90, 0, 0))
	Kit.sign(post, "KURBEL", Vector3(0, 0.85, 0), 0.26, Color(1, 0.7, 0.4), Vector3.ZERO, 1.3).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(post, func() -> String: return "" if cargo[0].grade > 0 else "kurbeln!", func(_by: Player) -> void:
		if cargo[0].grade > 0 or not cargo[0].out:
			return
		charge = minf(charge + 3.0, 32.0)
		player.shake = maxf(player.shake, 0.12)
		create_tween().tween_property(arm, "rotation:z", arm.rotation.z - TAU * 0.5, 0.18)
		Kit.noise(self, "winding", -10.0, 0.9 + charge * 0.02))


## Wer fliegt, verliert Kleingeld.
func _throw(guest: Folk, ride: Ride, speed: Vector3) -> void:
	super(guest, ride, speed)
	var best := 1.0
	for piece in cargo:
		if piece.out:
			best = maxf(best, piece.ride.price * piece.ride.worth)
	for i in 1 + randi() % 3:
		var node := _coin()
		node.position = guest.position + Vector3(0, 1, 0)
		coins.append({"node": node, "value": maxi(1, roundi(best * pay * 0.3)), "speed": speed * 0.6 + Vector3(randf_range(-3, 3), randf_range(0, 3), randf_range(-3, 3))})


func _coin() -> Node3D:
	var node := Node3D.new()
	add_child(node)
	Kit.tube(node, 0.13, 0.04, Vector3.ZERO, Kit.paint(Color(1.0, 0.8, 0.25), 0.2, 0.8, 1.2), Vector3(90, 0, 0))
	return node


func _pick_up() -> void:
	if player.seat != null:
		return
	for coin: Dictionary in coins.duplicate():
		var node: Node3D = coin["node"]
		if node.position.distance_to(player.position + Vector3(0, 0.5, 0)) < 1.3:
			purse += coin["value"]
			Kit.noise(self, "muenze", -4.0, 1.2)
			coins.erase(coin)
			node.queue_free()


func _coins(delta: float) -> void:
	for coin: Dictionary in coins.duplicate():
		var node: Node3D = coin["node"]
		var speed: Vector3 = coin["speed"]
		node.rotation.y += delta * 5.0
		if speed != Vector3.ZERO:
			speed.y -= gravity * delta
			node.position += speed * delta
			node.position.x = clampf(node.position.x, -38, 60)
			node.position.z = clampf(node.position.z, -24, 18)
			if node.position.y < 0.2:
				node.position.y = 0.2
				speed = Vector3(speed.x * 0.5, -speed.y * 0.4, speed.z * 0.5) if speed.y < -1.5 else Vector3.ZERO
			coin["speed"] = speed


## ---- Menschenkanone ----

func _cannon(at: Vector3) -> void:
	cannon = _ride("Menschenkanone", at, 3, 12, Vector3(2.6, 0.65, 2.0), Color(1.0, 0.35, 0.2), 0)
	Looks.cannon_base(cannon, cannon.glow)
	var barrel := Node3D.new()
	cannon.add_child(barrel)
	barrel.position = Vector3(0, 1.3, -0.6)
	barrel.rotation_degrees.x = 40.0
	Looks.cannon_barrel(barrel, cannon.glow)
	cannon.seats.append(_seat(barrel, Vector3(0, 2.4, 0)))
	_gate(cannon, Vector3(-2.2, 0, 2.0))
	cannon.move = func(_delta: float) -> void: pass


func _bang() -> Vector3:
	var out := cannon.seats[0].global_basis.y.normalized()
	Kit.noise(self, "door_slam", 8.0, 0.5)
	Kit.noise(self, "steam_burst", 2.0)
	Kit.pop(self, cannon.seats[0].global_position + out, Color(1.0, 0.7, 0.4), 70, 12.0)
	return out * (10.0 + cannon.level * 5.0)


func on_seat_key(code: Key) -> void:
	if elsewhere(&"taste", code):
		return
	if player.seat in Kit.seats:
		toys.seat_key(code)
		return
	if _seat_ride == cannon and code in [KEY_SPACE, KEY_E]:
		if not is_on(cannon):
			_leave_seat(Vector3(0, 3, 0))
			return
		ridden[cannon] = true
		flown += 1
		player.shake = 1.0
		_leave_seat(_bang())
		return
	super(code)


func _get_off(guest: Folk, ride: Ride) -> void:
	if ride == cannon and is_on(cannon):
		guest.data["left"] -= 1
		_throw(guest, ride, _bang())
		return
	super(guest, ride)




func _for_sale() -> Cargo:
	for piece in cargo:
		if not piece.owned:
			return piece
	return null


func buy() -> void:
	var piece := _for_sale()
	if piece == null or driving:
		return
	if money < piece.cost:
		say("Der Wagen kostet %d €" % piece.cost)
		return
	spend(piece.cost)
	_own(piece, true)
	Kit.noise(self, "whistle")
	say("%s! Der Wagen kommt angerollt." % piece.ride.title)


func _own(piece: Cargo, rolling := false) -> void:
	piece.owned = true
	piece.slot = _wagon_count
	_wagon_count += 1
	var node := _wagon(piece.slot)
	var color := piece.ride.glow.emission
	piece.bundle = Node3D.new()
	node.add_child(piece.bundle)
	piece.bundle.position = Vector3(0.4, DECK, 0)
	piece.wall = CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = Vector3(7.2, 2.1, 2.7)
	piece.wall.shape = form
	piece.wall.position = piece.bundle.position + Vector3(0, 1.05, 0)
	node.add_child(piece.wall)
	Looks.bundle(piece.bundle, piece.ride.title.to_upper(), color, piece.ride.glow)
	_hatch(Vector3(0, 0.95, 1.9), piece.ride.title, color.darkened(0.55), func() -> String:
		if driving or piece.busy:
			return ""
		return "einpacken" if piece.out else "ausklappen", func(_by: Player) -> void:
		if driving or piece.busy:
			return
		if piece.out:
			pack(piece)
		else:
			_placing = piece
			player.tool = self
			Kit.noise(self, "winding"), node).set_meta(&"here", func() -> bool: return not piece.out)
	if rolling:
		var goal_x := node.position.x
		node.position.x -= 60.0
		var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(node, "position:x", goal_x, 3.0)
		tween.tween_callback(func() -> void:
			player.shake = 0.4
			Kit.noise(self, "coupling", 6.0))


## ---- Ausklappen: dieses Werkzeug zeigt einen Ring auf dem Boden ----

func hint() -> String:
	return "Linksklick %s hier aufstellen   Esc doch nicht" % _placing.ride.title


func stop_building() -> void:
	player.tool = null
	_placing = null
	_ring.visible = false


func handle(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			set_down()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			stop_building()
		return true
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_E:
		set_down()
		return true
	return false


func set_down() -> void:
	if not _spot_good:
		Kit.noise(self, "summer", -14.0)
		return
	var piece := _placing
	stop_building()
	if not elsewhere(&"stellen", [cargo.find(piece), _spot]):
		unpack(piece, _spot)


func fits(piece: Cargo, at: Vector3) -> bool:
	if at.x < -40.0 + piece.reach or at.x > 62.0 - piece.reach or at.z < -20.5 + piece.reach or at.z > 14.0 - piece.reach * 0.3:
		return false
	for other in cargo:
		if other != piece and (other.out or other.busy) and Vector2(at.x - other.ride.position.x, at.z - other.ride.position.z).length() < piece.reach + other.reach:
			return false
	if place == 0:
		for spot in clearing.blocks:
			if Vector2(at.x - spot.x, at.z - spot.y).length() < piece.reach + spot.z - 0.6:
				return false
	return Vector2(at.x - player.position.x, at.z - player.position.z).length() > piece.reach * 0.8


func _aim_ring() -> void:
	if _placing == null:
		return
	var from := player.camera.global_position
	var ahead := -player.camera.global_basis.z
	var far := minf(from.y / maxf(-ahead.y, 0.02), 45.0)
	_spot = (from + ahead * far) * Vector3(1, 0, 1)
	_spot_good = fits(_placing, _spot)
	_ring.visible = true
	_ring.position = _spot + Vector3(0, 0.1, 0)
	_ring.scale = Vector3(_placing.reach, 1, _placing.reach)
	var color := Color(0.4, 1.0, 0.6) if _spot_good else Color(1.0, 0.25, 0.15)
	_ring_look.albedo_color = color
	_ring_look.emission = color


func _crate(piece: Cargo, from: Vector3, to: Vector3, then: Callable) -> void:
	var crate := Node3D.new()
	add_child(crate)
	Kit.box(crate, Vector3(2.4, 2.0, 2.2), Vector3.ZERO, Kit.paint(piece.ride.glow.emission.darkened(0.2), 0.8))
	Kit.box(crate, Vector3(2.5, 0.3, 2.3), Vector3.ZERO, Kit.paint(Color(0.3, 0.2, 0.12), 0.9))
	Kit.noise(self, "swish", 0.0, 0.7)
	var tween := create_tween()
	tween.tween_method(func(share: float) -> void:
		crate.position = from.lerp(to, share) + Vector3(0, sin(share * PI) * 9.0, 0)
		crate.rotation = Vector3(share * TAU, share * 2.0, 0), 0.0, 1.0, 0.8)
	tween.tween_callback(func() -> void:
		crate.queue_free()
		Kit.noise(self, "door_slam", 4.0, 0.7)
		player.shake = maxf(player.shake, clampf(0.9 - player.position.distance_to(to) / 40.0, 0.1, 0.8))
		Kit.pop(self, to + Vector3(0, 0.5, 0), Color(0.6, 0.55, 0.5), 40, 7.0)
		then.call())


func unpack(piece: Cargo, at: Vector3) -> void:
	piece.busy = true
	piece.up = true
	piece.spot = at
	piece.bundle.visible = false
	piece.wall.disabled = true
	piece.ride.position = at + Vector3(0, -60, 0)
	_crate(piece, Vector3(_x_of(piece.slot), 2.5, RAIL), at, func() -> void:
		_move_to(piece, at + Vector3(0, -9, 0))
		piece.ride.visible = true
		var tween := create_tween()
		tween.tween_method(func(low: float) -> void: _move_to(piece, at + Vector3(0, low, 0)), -9.0, 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void:
			piece.busy = false
			piece.out = true
			piece.ride.wired = true
			_mow()
			piece.garland = Node3D.new()
			add_child(piece.garland)
			var toward := Vector3(_x_of(piece.slot) - at.x, 0, RAIL - at.z).normalized()
			_string(piece.garland, Vector3(_x_of(piece.slot) - 4.6, DECK + 3.5, RAIL + 1.5), at + (Vector3(0, 2.9, 0) + toward * 4.0 if piece.ride.title == "Wahrsagerzelt" else Vector3(0, 3.7, 0) + toward * minf(piece.reach - 1.2, 4.0)))
			if piece.ride.title == "Dosenwerfen":
				for i in _cans.size():
					_can_home[i] = at + _can_home[i] - _cans_at
					_cans[i].global_transform = Transform3D(Basis(), _can_home[i])
					_cans[i].freeze = guest()
				_cans_at = at
			Kit.noise(self, "swell_big", -4.0)
			_check_load()))


var _cans_at := Vector3(0, -60, 0)


func _mow() -> void:
	var rings: Array[Vector3] = []
	for piece in cargo:
		if piece.out and piece.ride != coaster_ride:
			rings.append(Vector3(piece.ride.position.x, piece.ride.position.z, piece.reach))
	clearing.mow(rings)


func _move_to(piece: Cargo, at: Vector3) -> void:
	piece.ride.position = at
	if piece.ride == coaster_ride:
		coaster.position = at


func pack(piece: Cargo) -> void:
	var ride := piece.ride
	piece.up = false
	each_player(func() -> void:
		if player.seat != null and _seat_ride == ride and not guest():
			_leave_seat(Vector3.ZERO))
	if ride == coaster_ride:
		coaster.stop_building()
		coaster.running = false
		coaster.head = Coaster.PARKED
		coaster.speed = 0.0
		coaster._place_cars()
	ride.pace = 0.0
	for guest: Folk in ride.riders.duplicate():
		_get_off(guest, ride)
	if ride.box > 0:
		purse += ride.box
		ride.box = 0
		ride.till_text.text = ""
	ride.broken = false
	ride.wired = false
	piece.out = false
	piece.busy = true
	_mow()
	if piece.garland != null:
		piece.garland.queue_free()
		piece.garland = null
	if ride.title == "Dosenwerfen":
		for can in _cans:
			can.freeze = true
			can.global_position.y = -60.0
	var at := ride.position
	Kit.noise(self, "scrap", 0.0)
	var tween := create_tween()
	tween.tween_method(func(low: float) -> void: _move_to(piece, at + Vector3(0, low, 0)), 0.0, -9.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		ride.visible = false
		_move_to(piece, Vector3(0, -60, 0))
		_crate(piece, at, Vector3(_x_of(piece.slot), 2.5, RAIL), func() -> void:
			piece.bundle.visible = true
			piece.wall.disabled = false
			piece.busy = false))


## Weg um alles herum, was gerade steht.
func _around(from: Vector3, to: Vector3) -> Array[Vector3]:
	var path: Array[Vector3] = []
	var hits: Array[Dictionary] = []
	var line := (to - from) * Vector3(1, 0, 1)
	var far := line.length()
	if far > 0.5:
		var ahead := line / far
		for piece in cargo:
			if not piece.out:
				continue
			var gap := (piece.ride.position - from) * Vector3(1, 0, 1)
			var along := gap.dot(ahead)
			if along < 0.5 or along > far - 0.5:
				continue
			var side := ahead.cross(Vector3.UP)
			var off := gap.dot(side)
			if absf(off) < piece.reach - 0.4:
				hits.append({"along": along, "at": piece.ride.position * Vector3(1, 0, 1) - side * (signf(off) if off != 0.0 else 1.0) * (piece.reach + 0.6)})
		if place == 0 and toys != null:
			for wall in toys.walls:
				var gap := Vector3(wall.x - from.x, 0, wall.y - from.z)
				var along := gap.dot(ahead)
				if along < 0.5 or along > far - 0.5:
					continue
				var side := ahead.cross(Vector3.UP)
				var off := gap.dot(side)
				if absf(off) < wall.z:
					hits.append({"along": along, "at": Vector3(wall.x, 0, wall.y) - side * (signf(off) if off != 0.0 else 1.0) * (wall.z + 0.5)})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["along"] < b["along"])
	for hit in hits:
		path.append(hit["at"])
	path.append(to)
	return path


## ---- Fahrt ----

func total_way() -> float:
	return TOP_SPEED * (ACCELERATE / 2.0 + CRUISE + BRAKE / 2.0)


func speed_now() -> float:
	if not driving:
		return 0.0
	if travel < ACCELERATE:
		return TOP_SPEED * travel / ACCELERATE
	if travel < ACCELERATE + CRUISE:
		return TOP_SPEED
	return maxf(0.0, TOP_SPEED * (1.0 - (travel - ACCELERATE - CRUISE) / BRAKE))


func depart() -> void:
	if driving:
		return
	var left := cargo.filter(func(piece: Cargo) -> bool: return piece.out or piece.busy)
	if not left.is_empty():
		say("Noch nicht eingepackt: %s" % ", ".join(left.map(func(piece: Cargo) -> String: return piece.ride.title)), 4.0)
		return
	each_player(func() -> void:
		if player.seat != null and player.seat in Kit.seats:
			stand_up()
		if purse > 0:
			work(_safe_body, player))
	for someone in guests:
		someone.queue_free()
	guests.clear()
	if officer != null:
		officer.queue_free()
		officer = null
	for coin in coins:
		(coin["node"] as Node3D).queue_free()
	coins.clear()
	for item: Item in items.duplicate():
		if not item.held:
			drop(item)
	_roll()
	say("Nächster Halt: %s" % PLACES[next_place]["title"], 4.0)


func _roll() -> void:
	driving = true
	travel = 0.0
	way = 0.0
	_swapped = false
	_tunnel.position = Vector3(FRONT + 60.0, 0, RAIL)
	_tunnel.visible = true
	Kit.noise(self, "whistle", 6.0, 0.8)
	Kit.noise(self, "steam_burst", 2.0)
	_rail.play()
	_chuff.play()


func _drive(delta: float) -> void:
	travel += delta
	var speed := speed_now()
	way = minf(way + speed * delta, total_way())
	_ground_look.uv1_offset.x = fmod(way / 4.0, 1.0)
	_sleepers.position.x = -fmod(way, 0.8)
	for wheel in _wheels:
		wheel.rotation.z -= speed * delta / float(wheel.get_meta(&"radius"))
	for pole in _poles:
		pole.position.x = wrapf(float(pole.get_meta(&"x")) - way, -140.0, 164.0)
	_smoke.speed_scale = 0.5 + speed / 14.0
	_rail.pitch_scale = clampf(speed / 20.0, 0.3, 1.4)
	_chuff.pitch_scale = clampf(speed / 18.0, 0.35, 1.5)
	_tunnel.position.x = FRONT + 60.0 - way
	if not _swapped:
		_scene.position.x = -way
		if place == 0:
			clearing.position.x = -way
		if way > 60.0 + 110.0:
			_swapped = true
			_scene.queue_free()
			place = next_place
			_scene = _dress(place)
	if _swapped:
		_scene.position.x = total_way() - way
		if place == 0:
			clearing.position.x = _scene.position.x
	if player.position.z > FLANK + 0.3 or player.position.y < 0.6:  # wer abspringt, wird eingesammelt
		player.position = Vector3(27.0, DECK + 0.1, RAIL)
		player.velocity = Vector3.ZERO
	if travel >= ACCELERATE + CRUISE + BRAKE and not guest():
		_arrive()


func _arrive() -> void:
	driving = false
	_scene.position.x = 0.0
	clearing.position.x = 0.0
	_tunnel.visible = false
	_rail.stop()
	_chuff.stop()
	if guest():
		return
	halts += 1
	night = 0.0
	dawn = false
	officer_in = 45.0
	next_place = (place + 1) % PLACES.size()
	(get_meta(&"write") as Callable).call()
	_litter()
	if place == 0:
		for cart in toys.carts:
			cart.reset()
		toys.scatter()
	Kit.noise(self, "coupling", 4.0)
	Kit.noise(self, "vent", 0.0)
	say("%s. Hier zahlen sie x%.1f." % [PLACES[place]["title"], pay], 5.0)


## ---- Nacht, Polizei, Zelt ----

func is_on(ride: Ride) -> bool:
	if ride == rides[0] and cargo[0].grade == 0 and charge <= 0.0:
		return false
	return super(ride) and not dawn and not (tent != null and ride == tent.ride and covered)


func _tent(at: Vector3) -> void:
	var ride := _ride("Wahrsagerzelt", at, 1, 4, Vector3(2.4, 0.65, 2.7), Color(0.75, 0.35, 1.0), 0)
	Looks.tent(ride, ride.glow)
	for i in 14:  # Wände, vorn offen
		var angle := deg_to_rad(38.0 + i * (284.0 / 13.0))
		Kit.solid(ride, Vector3(1.55, 2.7, 0.1), Vector3(sin(angle) * 3.4, 1.35, cos(angle) * 3.4), Vector3(0, rad_to_deg(angle), 0))
	ride.light.position = Vector3(0, 2.3, 0.4)
	ride.light.omni_range = 7.0
	_machines = Node3D.new()
	ride.add_child(_machines)
	_disguise = Node3D.new()
	ride.add_child(_disguise)
	_disguise.position.y = -3.0
	for i in 3:
		var stake: int = [2, 20, 200][i]
		var x := -1.55 + i * 1.55
		var body := Kit.solid(_machines, Vector3(0.9, 1.7, 0.7), Vector3(x, 0.93, -2.0))
		Looks.bandit(body, Color.from_hsv([0.95, 0.55, 0.12][i], 0.75, 0.7))
		var wheels := Kit.sign(body, "7 7 7", Vector3(0, 0.35, 0.39), 0.24, Color(1, 0.95, 0.8), Vector3.ZERO, 1.5)
		wheel_texts.append(wheels)
		var data := {"busy": false}
		Kit.usable(body, func() -> String: return "" if data["busy"] or covered else "selbst zocken (%d €)" % stake, func(_by: Player) -> void: _gamble(wheels, data, stake))
		Kit.sign(body, "%d €" % stake, Vector3(0, -0.42, 0.37), 0.24, Color(1, 0.9, 0.6), Vector3.ZERO, 1.2)
		ride.seats.append(_seat(ride, Vector3(x, 0.05, -1.1), PI))
	Looks.fortune(_disguise)
	var rope := Kit.block(ride, Vector3(0.3, 1.5, 0.3), Vector3(-2.7, 0.75, 2.9), Kit.paint(Color(0.9, 0.1, 0.1), 0.6, 0.0, 0.5))
	Kit.ball(rope, 0.22, Vector3(0, 0.85, 0), Kit.paint(Color(1.0, 0.75, 0.3), 0.3, 0.7))
	Kit.sign(rope, "SEIL", Vector3(0, 1.3, 0), 0.24, Color(1, 0.5, 0.4), Vector3.ZERO, 1.3).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(rope, func() -> String: return "Automaten wieder raus" if covered else "alles tarnen!", func(_by: Player) -> void: cover(not covered))
	ride.move = func(_delta: float) -> void: pass


func cover(on: bool) -> void:
	covered = on
	Kit.noise(self, "lever_throw", 2.0)
	Kit.noise(self, "door_slam", -4.0, 1.1)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_machines, "position:y", -3.0 if on else 0.0, 0.6)
	tween.tween_property(_disguise, "position:y", 0.0 if on else -3.0, 0.6)


func _gamble(wheels: Label3D, data: Dictionary, stake: int) -> void:
	if money < stake:
		say("Der Einsatz sind %d €" % stake)
		return
	spend(stake)
	data["busy"] = true
	var luck := randf()
	var times := 10 if luck < 0.01 else (4 if luck < 0.09 else (2 if luck < 0.36 else 0))
	Kit.noise(self, "reels", -4.0)
	var tween := create_tween()
	for i in 10:
		tween.tween_callback(func() -> void: wheels.text = "%d %d %d" % [randi() % 9 + 1, randi() % 9 + 1, randi() % 9 + 1]).set_delay(0.09)
	tween.tween_callback(func() -> void:
		data["busy"] = false
		if times > 0:
			var face := {2: "3 3 3", 4: "5 5 5", 10: "7 7 7"}[times] as String
			wheels.text = face
			earn(stake * times, wheels.global_position + Vector3(0, 0.8, 0.4))
			Kit.noise(self, "swell_big" if times > 2 else "swell")
		else:
			wheels.text = ["1 2 7", "4 4 9", "7 7 6", "2 8 3"].pick_random()
			Kit.noise(self, "hammer", -10.0, 0.6))


func make_officer() -> Folk:
	officer = Folk.new(Color(0.1, 0.16, 0.4), &"kappe")
	officer.scale = Vector3.ONE * 1.2
	officer.pace = 2.6
	add_child(officer)
	officer.position = Vector3(0, 0, 20)
	Kit.spot(officer, Vector3(0.3, 1.3, 0.4), Vector3(0.3, 0.2, 4), Color(0.95, 0.97, 1.0), 9.0, 11.0, 26.0)
	return officer


func _police(delta: float) -> void:
	if officer == null:
		if tent.out and night > 0.0 and not dawn:
			officer_in -= delta
			if officer_in <= 0.0:
				make_officer()
				var door := tent.ride.position + Vector3(0, 0, 4.6)
				officer.path = [Vector3(0, 0, 14)] as Array[Vector3]
				officer.path.append_array(_around(Vector3(0, 0, 14), door))
				officer.data = {"wait": 2.5, "left": false}
				_looked = false
				say("Der Wachtmeister ist am Tor! Zieh das Seil am Zelt!", 5.0)
				Kit.noise(self, "whistle", 2.0, 1.4)
		return
	if not officer.data["left"] and not _looked and tent.out and officer.position.distance_to(tent.ride.position) < 6.5:
		_looked = true
		if covered:
			fooled += 1
			say("„Aha. Eine Wahrsagerin.“ Er glaubt es.", 4.0)
		else:
			caught += 1
			var fine := maxi(mini(10, money + purse), (money + purse) / 3)
			var from_purse := mini(purse, fine)
			purse -= from_purse
			money -= fine - from_purse
			say("ERWISCHT! Das kostet %d €." % fine, 4.0)
			Kit.noise(self, "sirene", -4.0)
			cover(true)
	if officer.walk(delta):
		return
	if not officer.data["left"]:
		officer.data["wait"] -= delta
		if officer.data["wait"] <= 0.0 or not tent.out:
			officer.data["left"] = true
			officer.path = _around(officer.position, Vector3(0, 0, 14))
			officer.path.append(Vector3(0, 0, 21))
		return
	officer.queue_free()
	officer = null
	officer_in = PLACES[place]["police"] * randf_range(0.8, 1.2)


func _visitors(delta: float) -> void:
	if driving:
		return
	if dawn:
		_guest_in = 1.0
		for guest in guests:
			guest.data["left"] = mini(guest.data["left"], 0)
			guest.pace = 4.5
	elif place == 0:  # auch ohne Bahn hängen hier immer ein paar herum
		_loafers -= delta
		if _loafers <= 0.0 and guests.size() < 13:
			_loafers = 3.0
			new_guest()
	var before := guests.size()
	super(delta)
	if guests.size() > before and fun.has(&"kopf"):
		guests[-1].big_head(2.2)
	if not guests.is_empty() and randf() < delta * 0.12 and items.size() < BOTTLES:
		var guest: Folk = guests.pick_random()
		if guest.position.y < 0.1 and guest.position.z < 14.0:
			_bottle(guest.position + Vector3(0, 0.6, 0))


var _loafers := 3.0


func _busy(guest: Folk, delta: float) -> bool:
	return toys.busy(guest, delta)


func _loiter(guest: Folk, bored: bool) -> bool:
	return not dawn and place == 0 and (bored or randf() < 0.42) and toys.tempt(guest)


func _landed(guest: Folk) -> void:
	toys.landed(guest)


func goal() -> String:
	if blackout and not driving:
		return "Sicherung raus! Vorn am Zug unter STROM mehr Leistung kaufen oder am gelben Kasten langsamer stellen."
	if dawn and not driving:
		return "Morgen, die Leute sind weg. Alles einpacken und mit dem gelben Hebel vorn auf dem Zug weiterfahren."
	return "Nächster Halt: %s. Schau ruhig raus." % PLACES[next_place if not _swapped else place]["title"] if driving else super()


func _lines() -> String:
	var minutes := int(night / NIGHT * 540.0)
	var hour := (21 + minutes / 60) % 24
	var head := "%s   %02d:%02d Uhr" % [PLACES[place]["title"], hour, minutes % 60 / 10 * 10]
	if driving:
		head = "Unterwegs   %d km/h" % int(speed_now() * 3.6)
	if debt > 0:
		head += "\nSchulden: %d €" % debt
	if coop != null:
		var others: Array = coop.mates.values().map(func(mate: Coop.Mate) -> String: return mate.name)
		if coop.hosting and others.size() < Net.MOST - 1:
			head += "\nFreunde: Karte 3, Mitspielen. " + coop.where
		if not others.is_empty():
			head += "\nDabei: " + ", ".join(others)
	return head + "\n" + super()


func _sky() -> void:
	var light := smoothstep(NIGHT * 0.86, NIGHT * 1.0, night)
	_moon.light_color = Color(0.55, 0.65, 1.0).lerp(Color(1.0, 0.72, 0.5), light)
	_moon.light_energy = lerpf(0.9, 2.6, light)


## Die eigene Fahrt prüft der Gastgeber für jeden.
func _seat_check(delta: float) -> void:
	each_player(func() -> void: super._seat_check(delta))


func tick(delta: float) -> void:
	if driving:
		_drive(delta)
	else:
		_smoke.speed_scale = 0.3
		if cargo.any(func(piece: Cargo) -> bool: return piece.out) and night < NIGHT:
			night += delta
			if night >= NIGHT:
				dawn = true
				say("Morgen. Die Leute gehen heim. Einpacken und weiter!", 6.0)
		_sky()
		_police(delta)
		_coins(delta)
		each_player(_pick_up)
		if cargo[0].grade == 0:
			charge = maxf(0.0, charge - delta)
			rides[0].level = 1 + int(charge > 12.0) + int(charge > 20.0)
		for item: Item in items.duplicate():
			if (item.kind == &"flasche" or Fun.THINGS.has(item.kind) and Fun.THINGS[item.kind][6] > 0) and not item.held and absf(item.global_position.x - 19.4) < 1.1 and absf(item.global_position.z - FLANK - 0.9) < 0.9:
				_deposit(item)
		_aim_ring()
		toys.run(delta)
	super(delta)


func pose() -> void:
	money = 260
	capacity = 30
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--ort="):
			place = int(argument.trim_prefix("--ort="))
			_scene.queue_free()
			_scene = _dress(place)
	if guest():
		return
	while _for_sale() != null:
		_own(_for_sale())
	for piece in cargo:
		money += 200
		upgrade(piece)
	if "--packen" in OS.get_cmdline_user_args():
		return
	if "--fahrt" in OS.get_cmdline_user_args():
		player.position = Vector3(26, DECK, RAIL)
		depart.call_deferred()
		return
	for i in cargo.size():
		unpack(cargo[i], SPOTS[i])
	step = 8
	halts = 2
