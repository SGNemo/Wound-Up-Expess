extends Node3D
## Rechnet die Fahrt, nur beim Gastgeber. Kennt keine Bilder und keine Töne: Was zu sehen ist,
## steht in fill(), was einmal passiert, meldet happened. Chips und Flaschen sind echte Körper.
## Der Waggon steht still. Schief wird nur die Schwerkraft, die Kamera dreht sich mit.

signal happened(event: Array)

const Route := preload("route.gd")
const Perks := preload("perks.gd")
const Snapshot := preload("snapshot.gd")
const Actor := preload("actor.gd")
const Role := Actor.Role
const Item := Actor.Item

enum Game { RIDE, CHOOSE, OVER }
enum Phase { PAUSE, BET, ROLLS, RESULT }
enum Offer { NONE, PULL, GRAB, EJECT, DOUSE, TAKE_BUCKET, DRIVE, LEAVE, BALL, SERVE, TAKE_BOTTLE, REELS, MATE, CLIMB, TOSS, DROP_BUCKET }

const HALF := 8.5
const BACK := -2.2
const FRONT := 2.6
const NEAR := 2.3  ## weiter nach vorn läuft niemand
const DOOR := Vector2(0.0, 1.4)  ## offene Türen an beiden Enden, von z bis z
const TABLE := Vector3(-0.6, 0.95, -0.4)
const TABLE_RADIUS := 1.2
const TILL := Vector3(4.5, 0.0, -1.45)
const BAR := Vector3(-6.0, 0.0, -1.6)
const STOVE := Vector3(-3.65, 0.0, -1.65)
const REELS := Vector3(2.55, 0.0, -1.7)
const DRIVE := Vector3(7.3, 0.0, -1.55)
const BUCKET_HOME := Vector2(6.0, -1.55)
const PIANO_Z := 1.95
const PIANO_HALF := Vector2(0.75, 0.36)
const SEATS: Array[Vector3] = [Vector3(-2.45, 0, -0.75), Vector3(-1.85, 0, -1.6), Vector3(-0.6, 0, -1.9), Vector3(0.65, 0, -1.6), Vector3(1.25, 0, -0.75)]

const LEG_SECONDS := 110.0
const RATES: Array[int] = [200, 350, 520, 720, 950]
const MORE := 260  ## so viel teurer wird jede weitere Rate
const START_TILL := 60
const WORTH := 5  ## je Chip
const MOST_CHIPS := 140

const SLOW := 0.45
const FAST := 1.45
const SLIDES := 13.0  ## Grad, ab hier fällt, wer sich nicht festhält
const TOPPLES := 17.0  ## ab hier fallen die Gäste um
const PIANO_ROLLS := 6.0
const ROLL_SECONDS := 5.0  ## vom Wurf, bis die Kugel liegt
const CARRY := 20
const WALK := 4.6

var game := Game.RIDE
var phase := Phase.PAUSE
var number := 1  ## bestimmt die Strecken
var leg := 1
var route: Route
var way := 0.0
var speed := 0.8
var tilt := 0.0
var time := LEG_SECONDS
var till := START_TILL
var total := 0  ## abbezahlt
var mood := 1.0
var perks := 0
var actors: Array[Actor] = []
var driver: Actor
var chips: Array[RigidBody3D] = []
var bottles: Array[RigidBody3D] = []
var fires: Array[Vector3] = []  ## x, z, Größe
var bet_side := 1.0  ## worauf die Gäste setzen: -1 = Rot, 1 = Schwarz
var stake := 0
var badger := false  ## Herr Marder setzt mit, zum Zweieinhalbfachen
var ball_rest := 0.0
var bet_since := 0.0
var piano := false
var piano_x := -4.5
var piano_v := 0.0
var bucket := BUCKET_HOME
var bucket_with: Actor
var reels := 0.0
var wish: Actor
var offers: Array[int] = []
var choose_rest := 0.0
var random := RandomNumberGenerator.new()

var throws := 0
var wins := 0
var lost := 0
var foxes := 0
var broken := 0
var fallen := 0
var served := 0

var _next_id := 1
var _phase_rest := 0.0
var _ball := Vector2.ZERO
var _ball_speed := Vector2.ZERO
var _tick := 0.0
var _stops := 0
var _clack := 0.0
var _kurt: Actor
var _kurt_gas := 0.0
var _kurt_pause := 0.0
var _kurt_sneezes := 24.0
var _sneeze := 0.0
var _thief_in := 30.0
var _wish_in := 14.0
var _fire_in := 0.0
var _spread_in := 0.0
var _bottles_in := 0.0
var _badger_in := 2
var _bottle_kinds: Dictionary[int, int] = {}
var _flying_bottles: Dictionary[int, Actor] = {}


func _ready() -> void:
	_wall(Vector3(HALF * 2.0 + 0.2, 0.4, FRONT - BACK), Vector3(0, -0.2, (FRONT + BACK) / 2.0))
	_wall(Vector3(HALF * 2.0, 4.0, 0.4), Vector3(0, 2.0, BACK - 0.2))
	_wall(Vector3(HALF * 2.0, 0.24, 0.2), Vector3(0, 0.12, FRONT + 0.1))
	_wall(Vector3(HALF * 2.0, 6.0, 0.2), Vector3(0, 3.2, FRONT + 0.5))  # unsichtbar, damit nichts in die Kamera fliegt
	for end: float in [-1.0, 1.0]:
		_wall(Vector3(0.24, 4.0, DOOR.x - BACK), Vector3(end * HALF, 2.0, (DOOR.x + BACK) / 2.0))
		_wall(Vector3(0.24, 0.7, FRONT - DOOR.y), Vector3(end * HALF, 0.35, (FRONT + DOOR.y) / 2.0))
	_wall(Vector3(3.2, 1.05, 0.7), BAR + Vector3(0, 0.525, 0))
	_wall(Vector3(1.4, 0.95, 0.8), TILL + Vector3(0, 0.475, 0))
	_wall(Vector3(0.9, 1.9, 0.7), REELS + Vector3(0, 0.95, 0))
	_wall(Vector3(0.7, 1.0, 0.7), STOVE + Vector3(0, 0.5, 0))
	_wall(Vector3(0.9, 1.1, 0.7), DRIVE + Vector3(0, 0.55, 0))
	var foot := CylinderShape3D.new()
	foot.radius = 0.75
	foot.height = 0.95
	_wall_shape(foot, Vector3(TABLE.x, 0.475, TABLE.z))


## Neue Fahrt. crew: je Mitspieler ein Actor mit id und bot, der Rest kommt von hier.
func begin(crew: Array[Actor], seed_number: int, from_leg := 1) -> void:
	number = seed_number
	random.seed = seed_number
	leg = from_leg
	perks = 0
	total = 0
	till = START_TILL
	mood = 1.0
	actors.clear()
	_next_id = 10
	for i in crew.size():
		actors.append(crew[i])
		crew[i].place = Vector3(2.0 + i * 0.9, 0, 0.9)
	_kurt = _enter(Role.KURT, 0, DRIVE + Vector3(-0.1, 0, 0.75))
	_kurt.heading = PI
	for i in SEATS.size():
		var guest := _enter(Role.GUEST, i, SEATS[i])
		guest.heading = atan2(TABLE.x - guest.place.x, TABLE.z - guest.place.z)
	throws = 0
	wins = 0
	lost = 0
	foxes = 0
	broken = 0
	fallen = 0
	served = 0
	_start_leg()


func _start_leg() -> void:
	for body: Node in chips + bottles:
		body.queue_free()
	chips.clear()
	bottles.clear()
	_bottle_kinds.clear()
	_flying_bottles.clear()
	fires.clear()
	route = Route.new(number, leg)
	game = Game.RIDE
	phase = Phase.PAUSE
	way = 0.0
	speed = 0.8
	tilt = 0.0
	time = LEG_SECONDS
	ball_rest = 0.0
	reels = 0.0
	wish = null
	bucket = BUCKET_HOME
	bucket_with = null
	piano = leg >= 2
	piano_x = -4.5
	piano_v = 0.0
	driver = null
	_ball = Vector2.ZERO
	_ball_speed = Vector2.ZERO
	_stops = 0
	_phase_rest = 2.0
	_kurt_gas = 0.0
	_kurt_sneezes = random.randf_range(20.0, 28.0)
	_sneeze = 0.0
	_thief_in = 26.0 if leg == 1 else 15.0
	_wish_in = 12.0
	_fire_in = 0.0
	for actor in actors.duplicate():
		if actor.role in [Role.FOX, Role.BRAWLER]:
			actors.erase(actor)
			continue
		actor.lying = 0.0
		actor.flying = false
		actor.carrier = null
		actor.carries = null
		actor.hanging = 0.0
		actor.out = 0.0
		actor.load = 0
		actor.item = Item.NONE
		actor.place.y = 0.0
		if actor.role == Role.CREW and absf(actor.place.x) > HALF - 1.0:
			actor.place = Vector3(signf(actor.place.x) * (HALF - 1.5), 0, 0.7)
	for i in 8:
		_put_bottle(BAR + Vector3(-1.35 + i * 0.36, 1.28, 0.1 if i % 2 else -0.1), i)
	happened.emit([&"sound", &"whistle", 0.0, 1.0])
	_say("Etappe %d. Rate: %d" % [leg, rate()], 0)


func rate() -> int:
	return RATES[leg - 1] if leg <= RATES.size() else RATES[-1] + (leg - RATES.size()) * MORE


func has(perk: int) -> bool:
	return Perks.has(perks, perk)


func grip() -> float:
	return 0.8 if has(Perks.SANDBAGS) else 1.0


func crew() -> Array[Actor]:
	return actors.filter(func(actor: Actor) -> bool: return actor.role == Role.CREW)


func with_role(role: int) -> Array[Actor]:
	return actors.filter(func(actor: Actor) -> bool: return actor.role == role)


func thieves() -> Array[Actor]:
	return actors.filter(func(actor: Actor) -> bool: return actor.role in [Role.FOX, Role.BRAWLER])


func advance(delta: float) -> void:
	match game:
		Game.RIDE:
			_ride(delta)
		Game.CHOOSE:
			_choose(delta)
		Game.OVER:
			_drive(delta, -1.0, 0.0)
			for actor in actors.duplicate():
				_move(actor, delta)
			_loose_things()


func _ride(delta: float) -> void:
	for actor in actors:
		if actor.bot != null:
			actor.bot.think(actor, delta)
	time = maxf(0.0, time - delta)
	var gas := _kurt_drives(delta) if driver == null else clampf(-driver.move.y, -1.0, 1.0)
	_drive(delta, gas, SLOW)
	_pass_stops()
	_play_ball(delta)
	_play_reels(delta)
	_thieves_come(delta)
	_guests_want(delta)
	_burn(delta)
	if piano:
		_roll_piano(delta)
	for actor in actors.duplicate():
		_move(actor, delta)
		if actor.role == Role.CREW:
			_serve_player(actor)
		elif actor.role in [Role.FOX, Role.BRAWLER]:
			_steal(actor, delta)
	_loose_things()
	mood = clampf(mood + delta * 0.004, 0.0, 1.0)
	if time <= 0.0:
		_arrive()


## ---- Fahren ----

func _drive(delta: float, gas: float, slowest: float) -> void:
	speed = clampf(speed + gas * delta * 0.6, slowest, FAST)
	way += speed * delta
	tilt = lerpf(tilt, route.tilt(way, speed, grip()), 1.0 - exp(-6.0 * delta))
	var lean := deg_to_rad(tilt)
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3(sin(lean), -cos(lean), 0))


## Kurt fährt vorsichtig. Auf Zuruf gibt er kurz Gas, danach muss er durchatmen.
func _kurt_drives(delta: float) -> float:
	_kurt_gas = maxf(0.0, _kurt_gas - delta)
	_kurt_pause = maxf(0.0, _kurt_pause - delta)
	_kurt_sneezes -= delta
	_sneeze = maxf(0.0, _sneeze - delta)
	if _kurt_sneezes <= 0.0:
		_kurt_sneezes = random.randf_range(20.0, 32.0)
		_sneeze = 3.0
		happened.emit([&"sound", &"sneeze", 0.0, 1.0])
		happened.emit([&"act", _kurt.id, &"snort"])
		_say("Kurt niest auf den Regler!", 1)
	var goal := 1.3 if _kurt_gas > 0.0 else 1.25 if _sneeze > 0.0 else 0.84
	return clampf((goal - speed) * 5.0, -1.0, 1.0)


func _call_kurt() -> void:
	if driver != null or _kurt_pause > 0.0:
		return
	_kurt_gas = 3.5
	_kurt_pause = 7.0
	happened.emit([&"sound", &"whistle", -4.0, 1.1])
	_say("Kurt: „Festhalten!“", 0)


## Jeder Halt, an dem der Zug vorbeikommt, bringt Fahrgeld und frische Laune.
func _pass_stops() -> void:
	if way < (_stops + 1) * Route.STOP_EVERY:
		return
	_stops += 1
	var fare := 60 if has(Perks.FARE) else 30
	till += fare
	mood = minf(1.0, mood + 0.15)
	for i in range(bottles.size(), 6):
		_put_bottle(BAR + Vector3(-1.35 + i * 0.5, 1.28, 0.1 if i % 2 else -0.1), i)
	happened.emit([&"sound", &"whistle", -5.0, 0.9])
	_say("Halt %d: %d Fahrgeld" % [_stops, fare], 0)


## ---- Kugel ----

func _standing() -> int:
	return with_role(Role.GUEST).filter(func(guest: Actor) -> bool: return guest.lying <= 0.0).size()


func _play_ball(delta: float) -> void:
	_phase_rest -= delta
	match phase:
		Phase.PAUSE:
			if _phase_rest <= 0.0 and _standing() >= 3:
				phase = Phase.BET
				bet_since = 0.0
				bet_side = -1.0 if random.randf() < 0.5 else 1.0
				_badger_in -= 1
				badger = leg >= 3 and _badger_in <= 0
				if badger:
					_badger_in = 4
				stake = roundi((35.0 + 12.0 * leg) * (0.4 + 0.6 * mood) * (2.5 if badger else 1.0) / 10.0) * 10
				happened.emit([&"sound", &"chip", 0.0, 1.0])
				if badger:
					_say("Herr Marder setzt %d!" % stake, 1)
		Phase.BET:
			bet_since += delta
		Phase.ROLLS:
			ball_rest = maxf(0.0, ball_rest - delta)
			var pull := Vector2(sin(deg_to_rad(tilt)) * (24.0 if has(Perks.LOADED) else 14.0), 0) - _ball * 7.0 - _ball_speed * 1.3
			_ball_speed += pull * delta
			_ball += _ball_speed * delta
			var rim := TABLE_RADIUS - 0.16
			if _ball.length() > rim:
				_ball = _ball.limit_length(rim)
				var out := _ball.normalized()
				_ball_speed -= out * maxf(0.0, _ball_speed.dot(out)) * 1.4
			_tick -= delta * (1.0 + _ball_speed.length() * 2.0)
			if _tick <= 0.0:
				_tick = 0.55
				happened.emit([&"sound", &"tick", -6.0, 1.0])
			if ball_rest <= 0.0:
				_ball_lands()
		Phase.RESULT:
			if _phase_rest <= 0.0:
				phase = Phase.PAUSE
				_phase_rest = 0.8


func _throw_ball() -> void:
	phase = Phase.ROLLS
	ball_rest = ROLL_SECONDS
	throws += 1
	var angle := random.randf() * TAU
	_ball = Vector2.from_angle(angle)
	_ball_speed = Vector2.from_angle(angle + PI / 2.0 * (1.0 if random.randf() < 0.5 else -1.0)) * random.randf_range(3.0, 4.2)
	happened.emit([&"sound", &"throw", 0.0, 1.0])


func _ball_lands() -> void:
	phase = Phase.RESULT
	_phase_rest = 1.6
	var side := signf(_ball.x) if _ball.x != 0.0 else 1.0
	var won := side != bet_side
	for guest in with_role(Role.GUEST):
		happened.emit([&"act", guest.id, &"slump" if won else &"cheer"])
	if won:
		wins += 1
		happened.emit([&"sound", &"win", 0.0, 1.0])
		_say("%s! %d für euch" % [side_name(side), stake], 0)
		_scatter(stake / WORTH, TABLE + Vector3(0, 0.55, 0.3))
	else:
		var gone := mini(till, stake)
		till -= gone
		mood = minf(1.0, mood + 0.1)
		happened.emit([&"sound", &"lose", 0.0, 1.0])
		_say("%s. Die Gäste kassieren %d" % [side_name(side), gone], 2)


static func side_name(side: float) -> String:
	return "ROT" if side < 0.0 else "SCHWARZ"


## Der Automat lässt sich rütteln: Je schiefer der Zug beim Anhalten, desto eher spuckt er.
func _play_reels(delta: float) -> void:
	if reels <= 0.0:
		return
	reels = maxf(0.0, reels - delta)
	if reels > 0.0:
		return
	if random.randf() < 0.14 + 0.5 * smoothstep(3.0, 15.0, absf(tilt)):
		var amount: int = [60, 60, 90, 90, 150][random.randi() % 5]
		happened.emit([&"sound", &"jackpot", 0.0, 1.0])
		_say("Der Automat spuckt %d aus!" % amount, 0)
		_scatter(amount / WORTH, REELS + Vector3(0, 1.0, 0.6))
	else:
		happened.emit([&"sound", &"lose", 0.0, 1.0])
		_say("Niete. In der Kurve rüttelt es besser.", 2)


## ---- Gäste ----

func _guests_want(delta: float) -> void:
	if wish != null:
		return
	_wish_in -= delta
	if _wish_in > 0.0:
		return
	_wish_in = random.randf_range(13.0, 20.0)
	var thirsty := with_role(Role.GUEST).filter(func(guest: Actor) -> bool: return guest.lying <= 0.0)
	if not thirsty.is_empty():
		wish = thirsty[random.randi() % thirsty.size()]
		happened.emit([&"sound", &"glass_clink", -4.0, 1.0])


## ---- Feuer ----

func _burn(delta: float) -> void:
	_fire_in -= delta
	_spread_in -= delta
	if leg >= 2 and _fire_in <= 0.0 and absf(tilt) > SLIDES + 2.5 and fires.size() < 6:
		_fire_in = random.randf_range(16.0, 24.0)
		_spread_in = 6.0
		fires.append(Vector3(clampf(STOVE.x + signf(tilt) * random.randf_range(0.8, 2.2), -HALF + 1.0, HALF - 1.0), random.randf_range(0.9, 1.5), 0.35))
		happened.emit([&"sound", &"fire", 0.0, 1.0])
		_say("Der Ofen spuckt Glut. Es brennt!", 1)
	var damp := 0.35 if has(Perks.BUCKETS) else 1.0
	for i in fires.size():
		fires[i].z = minf(1.1, fires[i].z + 0.07 * damp * delta)
	if _spread_in <= 0.0 and not fires.is_empty():
		_spread_in = 6.0 / damp
		var from: Vector3 = fires[random.randi() % fires.size()]
		if from.z > 0.7 and fires.size() < 7:
			fires.append(Vector3(clampf(from.x + [-1.1, 1.1][random.randi() % 2], -HALF + 1.0, HALF - 1.0), clampf(from.y + random.randf_range(-0.6, 0.6), 0.7, 2.0), 0.3))
	mood = maxf(0.0, mood - fires.size() * 0.008 * delta)
	for fire in fires:
		for i in range(chips.size() - 1, -1, -1):
			var at := chips[i].position
			if at.y < 0.3 and Vector2(at.x - fire.x, at.z - fire.y).length() < fire.z * 0.6 and random.randf() < delta * 1.5:
				lost += WORTH
				chips[i].queue_free()
				chips.remove_at(i)
		for actor in actors:
			if actor.is_free() and actor.role != Role.GUEST and actor.flat().distance_to(Vector2(fire.x, fire.y)) < fire.z * 0.55 and actor.item != Item.BUCKET:
				happened.emit([&"sound", &"ouch", 0.0, random.randf_range(0.9, 1.2)])
				_drop_all(actor)
				_launch(actor, Vector3(random.randf_range(-2.5, 2.5), 5.0, 1.5 if actor.place.z < 1.0 else -1.5))


func _douse(actor: Actor) -> void:
	var before := fires.size()
	fires = fires.filter(func(fire: Vector3) -> bool: return actor.flat().distance_to(Vector2(fire.x, fire.y)) > 2.3)
	happened.emit([&"splash", actor.place + Vector3(sin(actor.heading), 0.6, cos(actor.heading))])
	happened.emit([&"sound", &"splash", 0.0, 1.0])
	if before > fires.size() and fires.is_empty():
		_say("Feuer aus!", 0)


## ---- Klavier ----

func _roll_piano(delta: float) -> void:
	var loose := 15.5 if has(Perks.BRAKE) else PIANO_ROLLS
	var pull := sin(deg_to_rad(tilt)) * 7.0 if absf(tilt) > loose or absf(piano_v) > 0.6 and not has(Perks.BRAKE) else 0.0
	for actor in crew():
		if actor.is_free() and actor.hold and actor != driver and absf(actor.place.x - piano_x) < PIANO_HALF.x + 0.9 and absf(actor.place.z - PIANO_Z) < 1.1:
			pull *= 0.25
			piano_v *= exp(-4.0 * delta)
	piano_v += pull * delta
	piano_v *= exp(-0.45 * delta)
	if absf(pull) < 0.01:
		piano_v = move_toward(piano_v, 0.0, 1.6 * delta)
	piano_x += piano_v * delta
	var end := HALF - PIANO_HALF.x - 0.15
	if absf(piano_x) > end:
		piano_x = clampf(piano_x, -end, end)
		if absf(piano_v) > 1.0:
			happened.emit([&"sound", &"piano", minf(0.0, absf(piano_v) * 2.0 - 8.0), random.randf_range(0.8, 1.2)])
			happened.emit([&"shake", minf(0.5, absf(piano_v) * 0.1)])
		piano_v *= -0.4
	if has(Perks.WALTZ) and absf(piano_v) > 1.0:
		mood = minf(1.0, mood + 0.05 * delta)
	for actor in actors:
		var gap := actor.place - Vector3(piano_x, 0, PIANO_Z)
		if not actor.is_free() or absf(gap.x) > PIANO_HALF.x + 0.32 or absf(gap.z) > PIANO_HALF.y + 0.3:
			continue
		if absf(piano_v) > 1.9 and signf(piano_v) == signf(gap.x):
			happened.emit([&"sound", &"piano", 0.0, random.randf_range(0.9, 1.3)])
			_drop_all(actor)
			_launch(actor, Vector3(piano_v * 1.25, 4.4, random.randf_range(-2.0, -0.6)))
			fallen += 1
			piano_v *= 0.7
	for chip in chips:
		var gap := chip.position - Vector3(piano_x, 0, PIANO_Z)
		if absf(gap.x) < PIANO_HALF.x + 0.1 and absf(gap.z) < PIANO_HALF.y + 0.05 and gap.y < 0.5:
			chip.linear_velocity = Vector3(piano_v * 1.3, 1.6, -1.8)


## ---- Diebe ----

func _thieves_come(delta: float) -> void:
	_thief_in -= delta
	if _thief_in > 0.0 or time < 15.0 or thieves().size() >= (1 if leg < 3 else 2):
		return
	var brawler := leg >= 2 and random.randf() < 0.35
	_thief_in = random.randf_range(24.0, 36.0) - minf(leg, 5) * 2.0
	var thief := _enter(Role.BRAWLER if brawler else Role.FOX, 0, Vector3(-HALF + 0.3, 0, 0.7))
	thief.heading = PI / 2.0
	happened.emit([&"sound", &"fox", 0.0, 0.7 if brawler else 1.0])
	_say("Ein Rüpel steigt ein. Werft ihn raus!" if brawler else "Der Fuchs will an die Kasse!", 1)


func _steal(thief: Actor, delta: float) -> void:
	if not thief.is_free():
		return
	if absf(tilt) > SLIDES + 1.5:
		_tumble(thief, 1.4)
		_scatter(thief.load, thief.place + Vector3(0, 0.8, 0))
		thief.load = 0
		return
	var pace := 2.1 * (0.5 if has(Perks.BELL) else 1.0)
	if thief.role == Role.BRAWLER:
		var prey: Actor
		for mate in crew():
			if mate.is_free() and mate != driver and (prey == null or mate.place.distance_to(thief.place) < prey.place.distance_to(thief.place)):
				prey = mate
		thief.wait -= delta
		if prey == null:
			return
		if thief.place.distance_to(prey.place) > 0.95:
			_walk(thief, prey.place, pace * 1.25, delta)
		elif thief.wait <= 0.0:
			thief.wait = 2.2
			var push := (prey.place - thief.place).normalized()
			_drop_all(prey)
			_launch(prey, Vector3(push.x * 5.0, 3.4, push.z * 2.0))
			happened.emit([&"sound", &"thud", 0.0, 0.8])
			_say("Umgeschubst!", 2)
		return
	match thief.plan:
		0:
			if _walk(thief, Vector3(TILL.x - 0.4, 0, -0.65), pace, delta):
				thief.plan = 1
		1:
			thief.heading = PI
			thief.wait -= delta
			if thief.wait <= 0.0:
				thief.wait = 0.4
				var grab := mini(1, till / WORTH)
				till -= grab * WORTH
				thief.load += grab
				happened.emit([&"sound", &"chip", -3.0, 0.8])
				if thief.load >= 8 + leg * 2 or grab == 0:
					thief.plan = 2
					_say("Er haut ab!", 1)
		2:
			if _walk(thief, Vector3(-HALF - 0.6, 0, 0.7), pace * 1.35, delta):
				lost += thief.load * WORTH
				_say("Der Fuchs ist weg, mit %d" % (thief.load * WORTH), 2)
				actors.erase(thief)


## Läuft vorn um den Tisch herum. true, wenn angekommen.
func _walk(actor: Actor, goal: Vector3, pace: float, delta: float) -> bool:
	var way_there := goal - actor.place
	if absf(way_there.x) > 1.0 and absf(actor.place.x - TABLE.x) < 3.2:
		way_there.z = 1.35 - actor.place.z
	actor.place += way_there.limit_length(1.0).normalized() * pace * delta
	actor.heading = lerp_angle(actor.heading, atan2(way_there.x, way_there.z), minf(1.0, delta * 9.0))
	return actor.flat().distance_to(Vector2(goal.x, goal.z)) < 0.25


## ---- Bewegung für alle ----

func _move(actor: Actor, delta: float) -> void:
	var lean := sin(deg_to_rad(tilt))
	if actor.out > 0.0:
		actor.out -= delta
		if actor.out <= 0.0:
			actor.place = Vector3(-signf(actor.place.x) * (HALF - 1.0), 0, 0.7)
			_say("Gerade noch aufgesprungen!", 0)
		return
	if actor.hanging > 0.0:
		actor.hanging -= delta
		actor.climbed = maxf(0.0, actor.climbed - delta * 0.12)
		if actor.hanging <= 0.0:
			actor.out = 6.0
			happened.emit([&"sound", &"ouch", 0.0, 0.7])
			_say("Abgerutscht! Kommt mit der Draisine nach.", 2)
		return
	if actor.carrier != null:
		var above := actor.carrier.place as Vector3
		actor.place = above + Vector3(0, 1.62, 0)
		actor.heading = actor.carrier.heading + PI / 2.0
		return
	if actor.flying:
		_fly(actor, delta)
		return
	if actor.lying > 0.0:
		actor.lying -= delta
		if absf(tilt) > 5.0 and actor.role != Role.GUEST:
			actor.place.x += lean * 14.0 * delta
	elif actor.role == Role.GUEST:
		if absf(tilt) > TOPPLES + actor.look * 0.5:
			_tumble(actor, 3.2 + actor.look * 0.3)
			mood = maxf(0.0, mood - 0.07)
			_scatter(1, actor.place + Vector3(0, 1.0, 0.5))
			if actor == wish:
				wish = null
	elif actor.role == Role.CREW and game == Game.RIDE:
		_steer(actor, lean, delta)
	if actor.role == Role.CREW or actor.lying > 0.0 and actor.role != Role.GUEST:
		_keep_inside(actor)


func _steer(actor: Actor, lean: float, delta: float) -> void:
	if actor == driver:
		actor.place = actor.place.lerp(DRIVE + Vector3(-0.1, 0, 0.75), minf(1.0, delta * 12.0))
		actor.heading = lerp_angle(actor.heading, PI, minf(1.0, delta * 12.0))
		return
	var limit := SLIDES + (5.0 if has(Perks.SHOES) else 0.0)
	var pace := WALK - 0.05 * actor.load
	if actor.carries != null:
		pace *= 0.72
	if actor.hold:
		actor.slipping = 0.0
		return
	var step := Vector3(actor.move.x, 0, actor.move.y) * pace
	step.x += lean * (3.0 if has(Perks.SHOES) else 7.0)
	actor.place += step * delta
	if actor.move.length() > 0.1:
		actor.heading = lerp_angle(actor.heading, atan2(actor.move.x, actor.move.y), minf(1.0, delta * 14.0))
	actor.slipping = actor.slipping + delta if absf(tilt) > limit else 0.0
	if actor.slipping > 0.12:
		actor.slipping = 0.0
		happened.emit([&"shake", 0.3])
		_drop_all(actor)
		_tumble(actor, 1.1)


## Tische, Wände und Möbel. Hinaus geht es nur durch die Türen, und nur, wer liegt.
func _keep_inside(actor: Actor) -> void:
	var at := actor.place
	at.z = clampf(at.z, -1.75, NEAR)
	var from_table := Vector2(at.x - TABLE.x, at.z - TABLE.z)
	if from_table.length() < TABLE_RADIUS + 0.35:
		from_table = (from_table if from_table.length() > 0.01 else Vector2(0, 1)).normalized() * (TABLE_RADIUS + 0.35)
		at = Vector3(TABLE.x + from_table.x, at.y, TABLE.z + from_table.y)
	for block: Array in [[BAR, 1.9, 0.65], [TILL, 0.95, 0.65], [REELS, 0.7, 0.6], [STOVE, 0.62, 0.62], [DRIVE, 0.7, 0.62]]:
		var gap: Vector3 = at - block[0]
		if absf(gap.x) < block[1] and gap.z < block[2]:
			var aside: float = block[1] - absf(gap.x)
			if block[2] - gap.z < aside:
				at.z = block[0].z + block[2]
			else:
				at.x += signf(gap.x) * aside
	if piano and actor.lying <= 0.0:
		var gap := at - Vector3(piano_x, 0, PIANO_Z)
		var room := PIANO_HALF + Vector2(0.28, 0.26)
		if absf(gap.x) < room.x and absf(gap.z) < room.y:
			if room.y - absf(gap.z) < room.x - absf(gap.x) and gap.z < 0.0:
				at.z = PIANO_Z - room.y
			else:
				at.x = piano_x + signf(gap.x) * room.x
	var in_door := at.z > DOOR.x and at.z < DOOR.y
	if not in_door or actor.lying <= 0.0:
		at.x = clampf(at.x, -HALF + 0.35, HALF - 0.35)
	actor.place = at
	if absf(at.x) > HALF + 0.25:
		_fall_out(actor)


func _fly(actor: Actor, delta: float) -> void:
	actor.speed.y -= 14.0 * delta
	actor.speed.x += sin(deg_to_rad(tilt)) * 9.0 * delta
	actor.place += actor.speed * delta
	var in_door := actor.place.z > DOOR.x - 0.1 and actor.place.z < DOOR.y + 0.1
	if absf(actor.place.x) > HALF - 0.35 and absf(actor.place.x) < HALF + 0.2 and not in_door:
		actor.place.x = signf(actor.place.x) * (HALF - 0.36)
		actor.speed.x *= -0.4
		happened.emit([&"sound", &"thud", -4.0, 1.2])
	if absf(actor.place.x) > HALF + 0.3:
		_fall_out(actor)
		return
	actor.place.z = clampf(actor.place.z, -1.7, NEAR)
	# Nur wer voraus steht, sonst reißt es den Werfer gleich mit
	if actor.place.y < 1.5:
		for other in actors:
			if other != actor and other.role != Role.GUEST and other.is_free() and other != driver and other.flat().distance_to(actor.flat()) < 0.65 and absf(actor.speed.x) > 2.0 and (other.place.x - actor.place.x) * actor.speed.x > 0.0 and not (other.role == Role.CREW and other.hold):
				_drop_all(other)
				_launch(other, Vector3(actor.speed.x * 0.7, 2.6, 0))
				happened.emit([&"sound", &"thud", 0.0, 1.0])
	if actor.place.y <= 0.0 and actor.speed.y < 0.0:
		actor.place.y = 0.0
		actor.flying = false
		actor.lying = 0.8 if actor.role == Role.CREW else 1.8
		actor.side = signf(actor.speed.x) if actor.speed.x != 0.0 else 1.0
		happened.emit([&"sound", &"thud", 0.0, 1.0])
		_keep_inside(actor)


func _fall_out(actor: Actor) -> void:
	actor.flying = false
	actor.lying = 0.0
	if actor.role == Role.CREW:
		actor.hanging = 7.0
		actor.climbed = 0.0
		actor.place = Vector3(signf(actor.place.x) * (HALF + 0.35), -0.9, clampf(actor.place.z, 0.3, 1.1))
		happened.emit([&"sound", &"ouch", 0.0, 1.0])
		_say("Da hängt einer an der Tür!", 1)
		return
	if actor.role in [Role.FOX, Role.BRAWLER]:
		foxes += 1
		happened.emit([&"gone", actor.role, actor.place, Vector3(signf(actor.place.x) * 6.0, 4.0, 0)])
		happened.emit([&"sound", &"win", -8.0, 1.0])
		if actor.role == Role.BRAWLER:
			till += 25
			_say("Raus mit dem Rüpel! 25 lässt er da.", 0)
		else:
			_say("Raus mit dem Fuchs!", 0)
		actors.erase(actor)
	else:
		actor.place = SEATS[actor.look]


func _tumble(actor: Actor, seconds: float) -> void:
	actor.lying = seconds
	actor.side = signf(tilt) if absf(tilt) > 1.0 else 1.0
	fallen += 1
	happened.emit([&"sound", &"thud", -4.0, random.randf_range(0.9, 1.3)])


func _launch(actor: Actor, push: Vector3) -> void:
	actor.flying = true
	actor.lying = 0.0
	actor.speed = push
	actor.side = signf(push.x) if push.x != 0.0 else 1.0
	actor.place.y = maxf(actor.place.y, 0.05)


## Wer fällt, verliert die Hälfte der Chips und lässt alles andere los.
func _drop_all(actor: Actor) -> void:
	if actor == driver:
		driver = null
	if actor.load > 0:
		var gone := actor.load / 2 + actor.load % 2 if actor.role == Role.CREW else actor.load
		actor.load -= gone
		_scatter(gone, actor.place + Vector3(0, 0.9, 0))
	if actor.carries != null:
		var other := actor.carries as Actor
		actor.carries = null
		other.carrier = null
		_launch(other, Vector3(signf(tilt) * 1.5, 1.5, 0))
	match actor.item:
		Item.BUCKET:
			_put_bucket(actor)
		Item.BOTTLE:
			actor.item = Item.NONE
			_put_bottle(actor.place + Vector3(0, 1.0, 0), 0)


func _put_bucket(actor: Actor) -> void:
	actor.item = Item.NONE
	bucket_with = null
	bucket = Vector2(clampf(actor.place.x, -HALF + 0.6, HALF - 0.6), actor.place.z)


## ---- Was E bedeutet ----

func _serve_player(actor: Actor) -> void:
	actor.offer = _offer(actor)
	if actor.calls != actor.done_calls:
		actor.done_calls = actor.calls
		_call_kurt()
	if actor.presses != actor.done_presses:
		actor.done_presses += 1
		_use(actor)


func _offer(actor: Actor) -> int:
	if actor.hanging > 0.0:
		return Offer.CLIMB
	if not actor.is_free():
		return Offer.NONE
	if actor == driver:
		return Offer.LEAVE
	if actor.carries != null:
		return Offer.EJECT
	var at := actor.flat()
	for mate in crew():
		if mate.hanging > 0.0 and at.distance_to(mate.flat()) < 2.0:
			return Offer.PULL
	if actor.item == Item.BUCKET:
		for fire in fires:
			if at.distance_to(Vector2(fire.x, fire.y)) < 2.3:
				return Offer.DOUSE
		return Offer.DROP_BUCKET
	if actor.item == Item.BOTTLE:
		return Offer.SERVE if wish != null and _near_wish(actor) else Offer.TOSS
	if _thief_near(actor) != null:
		return Offer.GRAB
	if not fires.is_empty() and bucket_with == null and at.distance_to(bucket) < 1.3:
		return Offer.TAKE_BUCKET
	if at.distance_to(Vector2(DRIVE.x, DRIVE.z + 0.75)) < 0.95 and driver == null:
		return Offer.DRIVE
	if wish != null and at.distance_to(Vector2(clampf(at.x, BAR.x - 1.5, BAR.x + 1.5), BAR.z + 0.7)) < 0.9 and not bottles.is_empty():
		return Offer.TAKE_BOTTLE
	if phase == Phase.BET and at.distance_to(Vector2(TABLE.x, TABLE.z)) < 2.4:
		return Offer.BALL
	if reels <= 0.0 and till >= 10 and at.distance_to(Vector2(REELS.x, REELS.z + 0.8)) < 0.9:
		return Offer.REELS
	if _mate_near(actor) != null:
		return Offer.MATE
	if bucket_with == null and at.distance_to(bucket) < 0.9:
		return Offer.TAKE_BUCKET
	return Offer.NONE


func _near_wish(actor: Actor) -> bool:
	return actor.flat().distance_to(wish.flat()) < 1.9 or actor.flat().distance_to(Vector2(TABLE.x, TABLE.z)) < 1.95 and absf(actor.place.x - wish.place.x) < 1.3


func _thief_near(actor: Actor) -> Actor:
	for thief in thieves():
		if thief.carrier == null and actor.flat().distance_to(thief.flat()) < 1.35 and thief.place.y < 1.0:
			return thief
	return null


func _mate_near(actor: Actor) -> Actor:
	for mate in crew():
		if mate != actor and mate.carrier == null and mate.carries != actor and mate != driver and mate.hanging <= 0.0 and mate.out <= 0.0 and actor.flat().distance_to(mate.flat()) < 1.1:
			return mate
	return null


func _use(actor: Actor) -> void:
	match actor.offer:
		Offer.CLIMB:
			actor.climbed += 0.2
			happened.emit([&"sound", &"tick", 0.0, 0.6 + actor.climbed])
			if actor.climbed >= 1.0:
				_pull_in(actor)
		Offer.PULL:
			for mate in crew():
				if mate.hanging > 0.0 and actor.flat().distance_to(mate.flat()) < 2.0:
					_pull_in(mate)
					_say("Gerettet!", 0)
		Offer.LEAVE:
			driver = null
		Offer.DRIVE:
			_scatter(actor.load, actor.place + Vector3(0, 0.9, 0.4))
			actor.load = 0
			driver = actor
			happened.emit([&"sound", &"whistle", -3.0, 1.2])
		Offer.EJECT:
			var other := actor.carries as Actor
			actor.carries = null
			other.carrier = null
			other.place = actor.place + Vector3(sin(actor.heading) * 0.5, 1.4, cos(actor.heading) * 0.5)
			_launch(other, Vector3(sin(actor.heading) * 7.5, 3.6, cos(actor.heading) * 3.0))
			happened.emit([&"sound", &"throw", 0.0, 0.7])
		Offer.GRAB, Offer.MATE:
			var other := _thief_near(actor) if actor.offer == Offer.GRAB else _mate_near(actor)
			if other == null:
				return
			_scatter(other.load, other.place + Vector3(0, 0.8, 0))
			other.load = 0
			if other.item != Item.NONE:
				_drop_all(other)
			if other.carries != null:
				_drop_all(other)
			other.flying = false
			other.lying = 0.0
			other.carrier = actor
			actor.carries = other
			_scatter(actor.load, actor.place + Vector3(0, 0.9, 0))
			actor.load = 0
			happened.emit([&"sound", &"ouch", -3.0, 1.4])
		Offer.TAKE_BUCKET:
			_scatter(actor.load, actor.place + Vector3(0, 0.9, 0))
			actor.load = 0
			actor.item = Item.BUCKET
			bucket_with = actor
		Offer.DROP_BUCKET:
			_put_bucket(actor)
		Offer.DOUSE:
			_douse(actor)
		Offer.TAKE_BOTTLE:
			var taken: RigidBody3D = bottles.pop_back()
			taken.queue_free()
			actor.item = Item.BOTTLE
			happened.emit([&"sound", &"glass_clink", 0.0, 1.0])
		Offer.SERVE:
			actor.item = Item.NONE
			var tip := 25 * (3 if has(Perks.TIPS) else 1)
			till += tip
			served += 1
			mood = minf(1.0, mood + 0.12)
			happened.emit([&"act", wish.id, &"drink"])
			happened.emit([&"sound", &"till", 0.0, 1.0])
			_say("Prost! %d Trinkgeld" % tip, 0)
			wish = null
		Offer.TOSS:
			actor.item = Item.NONE
			var ahead := Vector3(sin(actor.heading), 0, cos(actor.heading))
			var bottle := _put_bottle(actor.place + ahead * 0.5 + Vector3(0, 1.3, 0), 0)
			bottle.linear_velocity = ahead * 8.0 + Vector3(0, 1.5, 0)
			bottle.angular_velocity = Vector3(6, 0, 12)
			_flying_bottles[bottle.get_instance_id()] = actor
			happened.emit([&"sound", &"throw", 0.0, 1.3])
		Offer.BALL:
			_throw_ball()
		Offer.REELS:
			till -= 10
			reels = 2.6
			happened.emit([&"sound", &"lever", 0.0, 1.0])


func _pull_in(actor: Actor) -> void:
	actor.hanging = 0.0
	actor.climbed = 0.0
	actor.place = Vector3(signf(actor.place.x) * (HALF - 0.9), 0, 0.7)
	happened.emit([&"sound", &"till", -4.0, 0.7])


## ---- Chips und Flaschen ----

func _loose_things() -> void:
	var deep := HALF + 0.5
	for i in range(chips.size() - 1, -1, -1):
		var chip := chips[i]
		var at := chip.position
		if at.y < -0.6 or absf(at.x) > deep:
			lost += WORTH
			chip.queue_free()
			chips.remove_at(i)
			continue
		if has(Perks.SILLS) and absf(at.x) > HALF - 0.45 and at.y < 0.35 and chip.linear_velocity.x * at.x > 0.0 and chip.get_instance_id() % 4 != 0:
			chip.linear_velocity.x *= -0.6
		if game == Game.RIDE and _collect(chip):
			chips.remove_at(i)
			continue
		if Engine.get_physics_frames() % 80 == 0 and chip.linear_velocity.length() < 0.4 and _out_of_reach(at):
			chip.linear_velocity = Vector3(0, 2.5 if at.y > 0.5 else 4.5, 3.6)
	for i in range(bottles.size() - 1, -1, -1):
		var bottle := bottles[i]
		var thrower: Variant = _flying_bottles.get(bottle.get_instance_id())
		if thrower != null:
			for actor in actors:
				if actor != thrower and actor.role != Role.GUEST and actor.role != Role.KURT and actor.is_free() and bottle.position.distance_to(actor.place + Vector3(0, 1.0, 0)) < 0.75:
					_drop_all(actor)
					_launch(actor, Vector3(bottle.linear_velocity.x * 0.5, 2.4, 0))
					bottle.position.y = -1.0
					break
		if bottle.position.y < 0.45:
			broken += 1
			mood = maxf(0.0, mood - 0.02)
			happened.emit([&"sound", &"glass", -3.0, random.randf_range(0.85, 1.15)])
			happened.emit([&"shards", bottle.position])
			_flying_bottles.erase(bottle.get_instance_id())
			_bottle_kinds.erase(bottle.get_instance_id())
			bottle.queue_free()
			bottles.remove_at(i)
	for actor in crew():
		if game == Game.RIDE and actor.load > 0 and actor.is_free() and actor.flat().distance_to(Vector2(TILL.x, TILL.z + 0.7)) < 1.25:
			till += actor.load * WORTH
			happened.emit([&"sound", &"till", 0.0, 1.0])
			happened.emit([&"paid", actor.load * WORTH])
			actor.load = 0


func _collect(chip: RigidBody3D) -> bool:
	if chip.position.y > 1.0 or chip.get_meta(&"born") + 25 > Engine.get_physics_frames():
		return false
	var reach := 1.5 if has(Perks.MAGNET) else 0.75
	var most := CARRY * (2 if has(Perks.BASKET) else 1)
	for actor in crew():
		if actor.load < most and actor.is_free() and actor.carries == null and actor.item == Item.NONE and actor != driver and Vector2(chip.position.x, chip.position.z).distance_to(actor.flat()) < reach:
			actor.load += 1
			chip.queue_free()
			happened.emit([&"sound", &"chip", -8.0, 0.9 + actor.load * 0.02])
			return true
	return false


## Hinter dem Tisch und auf Möbeln kommt niemand heran. Von dort schubst es jemand nach vorn.
func _out_of_reach(at: Vector3) -> bool:
	return at.y > 0.7 or at.z < -0.9 or Vector2(at.x - TABLE.x, at.z - TABLE.z).length() < 1.1


func _scatter(amount: int, at: Vector3) -> void:
	for i in mini(amount, MOST_CHIPS - chips.size()):
		var shape := CylinderShape3D.new()
		shape.radius = 0.15
		shape.height = 0.06
		var chip := _body(shape, at + Vector3(random.randf_range(-0.3, 0.3), i * 0.04, random.randf_range(0.0, 0.3)), 0.15, 0.08)
		chip.linear_velocity = Vector3(random.randf_range(-2.4, 2.4), random.randf_range(2.0, 4.0), random.randf_range(0.8, 2.6))
		chip.angular_velocity = Vector3(random.randf_range(-6, 6), 0, random.randf_range(-6, 6))
		chips.append(chip)


func _put_bottle(at: Vector3, kind: int) -> RigidBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = 0.09
	shape.height = 0.42
	var bottle := _body(shape, at, 0.3, 0.6)
	_bottle_kinds[bottle.get_instance_id()] = kind
	bottles.append(bottle)
	return bottle


func _body(shape: Shape3D, at: Vector3, friction: float, mass: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = shape
	body.add_child(hull)
	body.mass = mass
	body.can_sleep = false  # die Schwerkraft dreht sich ständig
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = friction
	body.position = at
	_next_id = _next_id + 1 if _next_id < 65000 else 100
	body.set_meta(&"id", _next_id)
	body.set_meta(&"born", Engine.get_physics_frames())
	add_child(body)
	return body


func _wall(size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_wall_shape(box, at)


func _wall_shape(shape: Shape3D, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = shape
	body.add_child(hull)
	body.position = at
	add_child(body)


## ---- Etappen ----

func _arrive() -> void:
	for actor in crew():
		till += actor.load * WORTH
		actor.load = 0
	driver = null
	if till < rate():
		game = Game.OVER
		happened.emit([&"sound", &"lose", 0.0, 0.8])
		return
	till -= rate()
	total += rate()
	happened.emit([&"sound", &"jackpot", 0.0, 1.0])
	offers = Perks.offer(perks, random, leg)
	if offers.is_empty():
		leg += 1
		_start_leg()
		return
	game = Game.CHOOSE
	choose_rest = 20.0
	for actor in crew():
		actor.vote = -1


func votes(which: int) -> int:
	return crew().filter(func(actor: Actor) -> bool: return actor.vote == which).size()


## Die Mehrheit entscheidet, bei Gleichstand der Zufall. Wer nicht wählt, hält niemanden lange auf.
func _choose(delta: float) -> void:
	choose_rest -= delta
	_drive(delta, -1.0, 0.0)
	tilt = move_toward(tilt, 0.0, delta * 20.0)
	var humans := crew().filter(func(actor: Actor) -> bool: return actor.bot == null)
	var open := humans.filter(func(actor: Actor) -> bool: return actor.vote < 0)
	if humans.is_empty() and choose_rest < 19.0:
		crew()[0].vote = random.randi() % offers.size()
	elif open.is_empty() and choose_rest > 1.2:
		choose_rest = 1.2
	if choose_rest > 0.0 and not (humans.is_empty() and choose_rest < 18.0):
		return
	var best := 0
	for i in offers.size():
		if votes(i) > votes(best) or votes(i) == votes(best) and random.randf() < 0.5:
			best = i
	perks |= 1 << offers[best]
	leg += 1
	_start_leg()
	_say("%s an Bord. Rate: %d" % [Perks.ALL[offers[best]]["title"], rate()], 0)


func _enter(role: Role, look: int, at: Vector3) -> Actor:
	var actor := Actor.new()
	_next_id += 1
	actor.id = _next_id
	actor.role = role
	actor.look = look
	actor.place = at
	actors.append(actor)
	return actor


## tone: 0 gut, 1 Achtung, 2 schlecht
func _say(text: String, tone: int) -> void:
	happened.emit([&"say", text, tone])


## Schreibt den sichtbaren Stand.
func fill(state: Snapshot) -> void:
	var v := state.values
	v[&"game"] = game
	v[&"phase"] = phase
	v[&"time"] = time
	v[&"till"] = till
	v[&"rate"] = rate()
	v[&"mood"] = mood
	v[&"way"] = way
	v[&"speed"] = speed
	v[&"tilt"] = tilt
	v[&"leg"] = leg
	v[&"seed"] = number
	v[&"bet_side"] = bet_side
	v[&"stake"] = stake
	v[&"badger"] = float(badger)
	v[&"ball_x"] = _ball.x
	v[&"ball_y"] = _ball.y
	v[&"ball_rest"] = ball_rest
	v[&"dark"] = float(route.in_tunnel(way))
	v[&"driver"] = driver.id if driver != null else -1
	v[&"piano"] = float(piano)
	v[&"piano_x"] = piano_x
	v[&"piano_v"] = piano_v
	v[&"reels"] = reels
	v[&"wish_guest"] = wish.id if wish != null else -1
	v[&"bucket_x"] = bucket.x if bucket_with == null else INF
	v[&"bucket_z"] = bucket.y
	for i in 3:
		v[[&"offer_a", &"offer_b", &"offer_c"][i]] = offers[i] if game == Game.CHOOSE and i < offers.size() else -1
		v[[&"vote_a", &"vote_b", &"vote_c"][i]] = votes(i)
	v[&"perks"] = perks
	v[&"choose_rest"] = choose_rest
	v[&"throws"] = throws
	v[&"wins"] = wins
	v[&"lost"] = lost
	v[&"foxes"] = foxes
	v[&"broken"] = broken
	v[&"fallen"] = fallen
	v[&"served"] = served
	v[&"bottles"] = bottles.size()
	v[&"total"] = total
	state.figures = PackedFloat32Array()
	for actor in actors:
		var kind: int = actor.role * 10 + actor.look
		var down := 1.0 if actor.lying > 0.35 or actor.flying or actor.carrier != null else 0.0
		state.figures.append_array([actor.id, kind, actor.place.x, actor.place.y, actor.place.z, actor.heading, down, actor.side, actor.load, actor.item, actor.offer, actor.state(actor == driver)])
	state.things = PackedByteArray()
	for i in chips.size():
		var chip := chips[i]
		state.add_thing(chip.get_meta(&"id"), Snapshot.Thing.CHIP, chip.get_meta(&"id") % 3, chip.position, chip.quaternion)
	for bottle in bottles:
		state.add_thing(bottle.get_meta(&"id"), Snapshot.Thing.BOTTLE, _bottle_kinds.get(bottle.get_instance_id(), 0), bottle.position, bottle.quaternion)
	state.fires = PackedFloat32Array()
	for fire in fires:
		state.fires.append_array([fire.x, fire.y, fire.z])
