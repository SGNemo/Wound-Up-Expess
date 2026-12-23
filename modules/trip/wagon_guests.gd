class_name WagonGuests
extends RefCounted
## Die Gäste im Waggon: einsteigen, sich einen Platz suchen, nach einer Weile weiterziehen,
## an der Bar etwas holen, aussteigen. Alles Zierde: Für die Simulation spielt jeder an dem
## Platz weiter, den TripSim ihm gegeben hat. Wer etwas kauft, steht in Guest.treat.
##
## Gelaufen wird nur im offenen Waggon. Im geschlossenen steht jeder gleich an seinem Ziel.

const AISLE_Z := 0.95
const AISLE := Vector2(0.45, 1.65)  ## Grenzen des Gangs in z
const DOOR := Vector3(10.5, 0, AISLE_Z)  ## Einstieg, vom zweiten Waggon aus auch der Weg nach vorn
const BACK_DOOR := Vector3(-10.5, 0, AISLE_Z)  ## vom ersten Waggon in den zweiten
const STOVE := Vector3(8.6, 0.75, -0.95)
const STOVE_STAND := Vector3(8.55, 0, -0.15)
const BIG_SLOT := Vector3(-4.8, 1.4, -1.0)
const SLOT_WATCH := Vector3(-3.55, 0, 0.45)  ## von hier sieht man dem Heizer am großen Automaten zu
const BAR_STANDS: Array[Vector3] = [Vector3(-1.15, 0, -0.08), Vector3(-2.3, 0, -0.08)]
const KEEPER := Vector3(-1.7, 1.45, -1.37)  ## da steht ungefähr die Ratte

const START_EVERY := Vector2(3.5, 8.0)  ## Sekunden, bis im selben Waggon der Nächste losgeht
const MAX_WALKING: Array[int] = [3, 2]  ## so viele sind je Waggon zugleich unterwegs, sonst wird es unruhig
const SCATTERED := 0.35  ## so viele sitzen oder stehen schon woanders, wenn man den Waggon öffnet
const STAY_BEFORE_STOP := 14.0  ## so kurz vor dem Halt geht keiner mehr los
## Wie lange man bleibt, je GuestSpot.Kind.
const STAYS: Array[Vector2] = [Vector2(35, 95), Vector2(30, 65), Vector2(20, 45)]
const MEALS := Vector2i(3, 5)  ## so oft beißt, trinkt oder legt man, bis das Gekaufte alle ist

var _trip: TripSim
var _simulation: Simulation
var _stage: Stage
var _tables: Array[GuestTable]
var _spots: Array[GuestSpot] = []  ## nur die der Spieltische
var _aboard: Array[Passenger] = []
var _leaving: Array[Passenger] = []
var _groups: Dictionary[int, Chatter] = {}
var _clock := 0.0
var _next_start: Array[float] = [4.0, 5.0]


func _init(simulation: Simulation, stage: Stage, tables: Array[GuestTable]) -> void:
	_simulation = simulation
	_trip = simulation.get_module(&"trip")
	_stage = stage
	_tables = tables


func _home(back: bool) -> Node3D:
	return _stage.back_interior if back else _stage.interior


func _is_open(back: bool) -> bool:
	return (_stage.back_openness if back else _stage.openness) > 0.0


## Nach jedem Umbau: die Plätze der Spieltische neu eintragen.
func refit() -> void:
	var old := _spots
	_spots = []
	for i in _tables.size():
		var table := _tables[i]
		if table == null:
			continue
		for number in TripSim.SEATS:
			var known := old.filter(func(one: GuestSpot) -> bool: return is_instance_valid(one.table) and one.table == table and one.number == number)
			if not known.is_empty():
				_spots.append(known[0])
				continue
			var spot := GuestSpot.new()
			spot.kind = GuestSpot.Kind.GAME
			spot.back = i >= TripSim.FRONT_SPOTS
			spot.table = table
			spot.number = number
			spot.group = i
			spot.place = table.position + table.seats[number]
			spot.turn = table.turns[number]
			spot.look = table.in_room(table.focuses[number])
			spot.ledge = table.ledges[number]
			spot.stool = spot.place.z > -1.2
			if not spot.stool:
				# Wer hinten am Tisch steht, geht außen herum.
				var side := spot.place.x + 1.32
				spot.way = [Vector3(side + 0.2, 0, AISLE_Z), Vector3(side, 0, -0.6), Vector3(side - 0.15, 0, spot.place.z)]
			_spots.append(spot)
	for one in _aboard:
		if one.spot != null and one.spot.kind == GuestSpot.Kind.GAME and not one.spot in _spots:
			one.spot = null
			_settle(one, _anywhere(one, one.back))


## Wie viele von denen, die man zuletzt sah, noch mitfahren.
func still_aboard() -> int:
	return _aboard.filter(func(one: Passenger) -> bool: return _trip.guests.has(one.guest)).size()


## Wer an diesem Tisch angekommen ist, null = Platz frei.
func players(table: int) -> Array[Figure]:
	var result: Array[Figure] = [null, null, null]
	for one in _aboard:
		if one.walk == null and one.spot != null and one.spot.kind == GuestSpot.Kind.GAME and one.spot.group == table:
			result[one.spot.number] = one.figure
	return result


## Gleicht die Figuren mit den Gästen der Simulation ab.
func sync() -> void:
	var delay := 0.0
	for one: Passenger in _aboard.duplicate():
		if _trip.guests.has(one.guest):
			continue
		_aboard.erase(one)
		if _is_open(one.back):
			_send_off(one, delay)
			delay += randf_range(0.2, 1.3)
		else:
			_free_spot(one)
			one.figure.queue_free()
	delay *= 0.4
	var fresh: Array[Passenger] = []
	for guest in _trip.guests:
		if _aboard.any(func(one: Passenger) -> bool: return one.guest == guest):
			continue
		var one := Passenger.new()
		one.guest = guest
		one.back = guest.seat / TripSim.SEATS >= TripSim.FRONT_SPOTS
		one.figure = Figure.new(guest.type)
		one.figure.still = false
		var spot := _own_seat(guest)
		if spot == null or not spot.is_free():
			spot = _anywhere(one, one.back)
		one.back = spot.back
		if not _is_open(one.back) and randf() < SCATTERED:
			# Wer später hineinschaut, soll nicht alle brav an ihren Spielen finden.
			var elsewhere := _choose(one, one.back, true)
			spot = elsewhere if elsewhere != null else spot
		_home(one.back).add_child(one.figure)
		_aboard.append(one)
		if _is_open(one.back):
			_take(one, spot)
			fresh.append(one)
		else:
			_settle(one, spot)
	fresh.shuffle()
	for i in fresh.size():
		# Manche kommen zu zweit, dazwischen reißt die Schlange ab.
		var mate := fresh[i - 1] if i > 0 and fresh[i - 1].mate == null and fresh[i - 1].back == fresh[i].back and randf() < 0.4 else null
		delay += 0.25 if mate else randf_range(0.7, 2.0) if i > 0 else 0.2
		_send_in(fresh[i], delay, mate)
	_note_treats()


func _own_seat(guest: TripSim.Guest) -> GuestSpot:
	for spot in _spots:
		if spot.group == guest.seat / TripSim.SEATS and spot.number == guest.seat % TripSim.SEATS:
			return spot
	return null


# --- Platz suchen ----------------------------------------------------------------


func _free_spot(one: Passenger) -> void:
	if one.spot != null and one.spot.user == one.figure:
		one.spot.user = null
	one.spot = null


func _take(one: Passenger, spot: GuestSpot) -> void:
	_free_spot(one)
	one.spot = spot
	spot.user = one.figure


## Einen freien Platz, je nachdem, was jemand gerade will. Gibt es keinen besseren, dann irgendeinen.
func _choose(one: Passenger, back: bool, lounge := false) -> GuestSpot:
	var spots: Array[GuestSpot] = []
	var weights: Array[float] = []
	var sum := 0.0
	var sat := one.spot.kind == GuestSpot.Kind.GAME if one.spot != null else false
	for list: Array[GuestSpot] in [_spots, _stage.guest_spots]:
		for spot in list:
			if spot.back != back or not spot.is_free() or lounge and spot.kind == GuestSpot.Kind.GAME:
				continue
			var weight := 1.0
			match spot.kind:
				GuestSpot.Kind.GAME:
					weight = 0.01 if one.figure.carry != &"" else 1.0 if _likes(one, spot) else 0.15
					if not sat:
						weight *= 3.0  # nach der Pause wieder ans Spiel
				GuestSpot.Kind.SIT:
					weight = 2.0 if one.figure.carry != &"" else 0.9
				GuestSpot.Kind.STAND:
					weight = 0.8 if one.figure.carry in [&"", &"drink"] else 0.05
			if one.figure.carry == &"cards" and spot.kind == GuestSpot.Kind.SIT and _company(spot) > 0:
				weight *= 4.0
			if spot.kind == GuestSpot.Kind.SIT and _plays_cards(spot.group):
				weight *= 3.0
			spots.append(spot)
			weights.append(weight)
			sum += weight
	var pick := randf() * sum
	for i in spots.size():
		pick -= weights[i]
		if pick <= 0.0:
			return spots[i]
	return spots.back() if not spots.is_empty() else null


## Ist der Waggon voll, dann im anderen. Plätze gibt es immer mindestens so viele wie Gäste.
func _anywhere(one: Passenger, back: bool) -> GuestSpot:
	var spot := _choose(one, back)
	return spot if spot != null or not _stage.has_back else _choose(one, not back)


func _likes(one: Passenger, spot: GuestSpot) -> bool:
	return _trip.tables[spot.group] == one.guest.kind.favorite


func _company(spot: GuestSpot) -> int:
	return _sitting(spot.group).size() if spot.group >= 0 else 0


## Wer an diesem Tisch der Lounge sitzt.
func _sitting(group: int) -> Array[Passenger]:
	return _aboard.filter(func(one: Passenger) -> bool:
		return one.walk == null and one.spot != null and one.spot.kind != GuestSpot.Kind.GAME and one.spot.group == group)


func _plays_cards(group: int) -> bool:
	return group >= 0 and _sitting(group).any(func(one: Passenger) -> bool: return one.figure.carry == &"cards")


# --- Ablauf ----------------------------------------------------------------------


func refresh(delta: float, clock: float) -> void:
	_clock = clock
	var others: Array[Figure] = [_stage.stoker]
	for list: Array[Passenger] in [_aboard, _leaving]:
		for one in list:
			others.append(one.figure)
	for one in _aboard:
		if not _is_open(one.back):
			if one.walk != null:
				_settle(one, one.next if one.next != null else one.spot)
			continue
		if one.walk != null and not _step(one, delta, others):
			one.walk = null
			if one.next != null:
				_change_wagon(one)
			else:
				_arrive(one)
		if one.walk == null:
			_sit_down(one)
			_spend_time(one)
	for one: Passenger in _leaving.duplicate():
		if not _is_open(one.back) or not _step(one, delta, others):
			one.figure.queue_free()
			_leaving.erase(one)
	for back: bool in [false, true]:
		if _is_open(back):
			_move_on(back)
			_let_talk(back)
	for list: Array[Passenger] in [_aboard, _leaving]:
		for one in list:
			if one.figure.visible and _is_open(one.back):
				one.figure.advance(delta)


## Ab und zu zieht jemand weiter. Wer etwas gekauft hat, ist zuerst dran.
func _move_on(back: bool) -> void:
	if _clock < _next_start[int(back)]:
		return
	_next_start[int(back)] = _clock + 1.0
	if _trip.phase != TripSim.Phase.DRIVING or _trip.phase_end_usec - _simulation.now_usec < STAY_BEFORE_STOP * 1e6:
		return
	var walking := _aboard.filter(func(one: Passenger) -> bool: return one.walk != null and one.back == back).size()
	if walking >= MAX_WALKING[int(back)]:
		return
	var due: Passenger = null
	for one in _aboard:
		if one.walk != null or one.figure.is_acting() and not one.figure.is_dozing() or _is_talking(one):
			continue
		if one.back != back:
			# Aus dem anderen Waggon kommt auch mal jemand herüber.
			if _clock > one.returns_at or _clock > one.stays_until + 30.0 and randf() < 0.1:
				due = one
				break
			continue
		if not one.figure.is_settled():
			continue
		if one.treat != &"":
			due = one
			break
		if _clock > one.stays_until and (due == null or one.stays_until < due.stays_until):
			due = one
	if due == null:
		return
	_next_start[int(back)] = _clock + randf_range(START_EVERY.x, START_EVERY.y)
	if due.back != back:
		_visit(due, back)
	elif due.treat != &"":
		_fetch(due)
	else:
		var wagon := back
		# Steht vorn und hinten verschiedenes, geht man seinem Spiel auch hinterher.
		if _stage.has_back and randf() < 0.18:
			wagon = not back
		var spot := _choose(due, wagon)
		if spot != null:
			_go(due, spot)
		else:
			due.stays_until = _clock + 15.0


## Kommt aus dem geschlossenen Waggon durch die Tür.
func _visit(one: Passenger, back: bool) -> void:
	var spot := _choose(one, back, one.figure.carry != &"")
	one.returns_at = INF
	if spot == null:
		one.stays_until = _clock + 20.0
		return
	one.next = spot
	_take(one, spot)
	_change_wagon(one)


func _go(one: Passenger, spot: GuestSpot) -> void:
	_leave_spot(one)
	var walk := _way_out(one)
	walk.hurry = randf_range(0.8, 1.05)
	_take(one, spot)
	if spot.back != one.back:
		one.next = spot
		walk.stops.append(Walk.Stop.new(_exit_to(one)))
	else:
		_dawdle(one, walk)
		_way_in(one, walk)
	one.walk = walk


func _exit_to(one: Passenger) -> Vector3:
	var door := DOOR if one.back else BACK_DOOR
	return door + Vector3(0, 0, one.lane - AISLE_Z)


func _change_wagon(one: Passenger) -> void:
	var spot := one.next
	one.next = null
	one.figure.reparent(_home(spot.back), false)
	one.back = spot.back
	if not _is_open(one.back):
		_settle(one, spot)
		return
	var door := BACK_DOOR if not one.back else DOOR
	one.figure.position = door + Vector3(0, 0, one.lane - AISLE_Z)
	one.figure.heading = 90.0 if not one.back else -90.0
	one.figure.seated = false
	one.figure.focus = Vector3.INF
	one.figure.ledge = Vector2.ZERO
	one.figure.visible = true
	one.figure.settle()
	if one.brings != &"":
		# Man hat inzwischen selbst den Waggon gewechselt, dann hat er es schon.
		_give(one, one.brings)
		one.brings = &""
	one.walk = Walk.new(one.figure)
	_way_in(one, one.walk)


## Was unterwegs so aufhält: der Ofen, ein fremder Tisch, die Schnürsenkel.
func _dawdle(one: Passenger, walk: Walk) -> void:
	var luck := randf()
	if not one.back and luck < 0.14 and not _aboard.any(func(other: Passenger) -> bool: return other.aim.is_equal_approx(STOVE_STAND)):
		one.aim = STOVE_STAND
		walk.pause(STOVE_STAND, randf_range(4.5, 6.5), STOVE, &"warm")
	elif not one.back and luck < 0.4 and _stage.active != null and _stage.active.title == "Automat" and not _aboard.any(func(other: Passenger) -> bool: return other.aim.is_equal_approx(SLOT_WATCH)):
		one.aim = SLOT_WATCH
		walk.pause(SLOT_WATCH, randf_range(6.0, 10.0), BIG_SLOT, &"" if one.figure.carry != &"" else &"lean_in")
	elif luck < 0.3:
		var others := _spots.filter(func(spot: GuestSpot) -> bool: return spot.back == one.back and spot.number == 1 and absf(spot.place.x - one.figure.position.x) > 1.3)
		if not others.is_empty():
			var x: float = others.pick_random().place.x + randf_range(-0.3, 0.3)
			walk.pause(Vector3(x, 0, 0.42), randf_range(4.0, 7.0), Vector3(x, 1.1, -1.0), [&"", &"nod", &"scratch", &"laugh"].pick_random() if one.figure.carry == &"" else &"")
	elif luck < 0.42 and one.figure.carry == &"":
		var x := clampf(one.figure.position.x + (1.0 if randf() < 0.5 else -1.0) * randf_range(1.6, 4.5), -8.5, 8.7)
		var there := Vector3(x, 0, one.lane)
		walk.pause(there, randf_range(3.8, 5.0), there + Vector3(randf_range(-1.0, 1.0), 1.4, 2.0), [&"stretch", &"tie_shoe", &"neck_roll", &"look_round"].pick_random())


# --- Einkaufen -------------------------------------------------------------------


## Wer für diesen Abschnitt etwas will, merkt es sich genau einmal.
func _note_treats() -> void:
	if _trip.phase != TripSim.Phase.DRIVING:
		return
	for one in _aboard:
		var wish: Variant = one.guest.get(&"treat")
		if wish == null or wish == &"" or one.guest.get(&"treat_stop") != _trip.stop_index:
			continue
		var number := _trip.trips_done * 1000 + _trip.stop_index
		if one.treat_seen == number:
			continue
		one.treat_seen = number
		wants(one, wish, one.guest.get(&"served"))


func wants(one: Passenger, item: StringName, served: bool) -> void:
	if one.figure.carry != &"" or one.treat != &"" or one.brings != &"":
		return  # erst eins nach dem anderen
	if not _is_open(one.back):
		# Dort sieht keiner zu, da hat er es eben schon.
		if served:
			_give(one, item)
		return
	one.treat = item
	one.served = served


func _give(one: Passenger, item: StringName) -> void:
	one.figure.carry = item
	one.meals = randi_range(MEALS.x, MEALS.y)
	if item == &"cards":
		one.meals *= 2


## An die Bar, warten, bis die Ratte fertig ist, dann mit dem Gekauften an einen freien Platz.
func _fetch(one: Passenger) -> void:
	var stands := BAR_STANDS.filter(func(place: Vector3) -> bool:
		return not _aboard.any(func(other: Passenger) -> bool: return other.aim.is_equal_approx(place)))
	if one.back or stands.is_empty():
		if not one.back:
			return
		# Die Bar ist vorn: hinaus, und mit dem Gekauften kommt er wieder.
		var item := one.treat
		var front := _choose(one, false, one.served)
		if front == null:
			return
		one.treat = &""
		if one.served:
			one.brings = item
			one.returns_at = _clock + randf_range(14.0, 24.0)
		_go(one, front)
		return
	var target := _choose(one, false, one.served)
	if target == null:
		target = one.spot
	_leave_spot(one)
	var walk := _way_out(one)
	walk.hurry = randf_range(0.85, 1.05)
	_take(one, target)
	one.aim = stands.pick_random()
	one.orders = true
	one.brings = one.treat if one.served else &""
	walk.pause(one.aim, randf_range(7.5, 8.5), KEEPER, &"nod")
	if not one.served:
		walk.pause(one.aim, 2.6, KEEPER, &"shrug")
	one.treat = &""
	_way_in(one, walk)
	one.walk = walk


# --- Am Platz --------------------------------------------------------------------


## Ohne Weg gleich hin. Für alles, was keiner sieht.
func _settle(one: Passenger, spot: GuestSpot) -> void:
	one.walk = null
	one.next = null
	if spot == null:
		return
	if one.spot != spot:
		_take(one, spot)
	if spot.back != one.back:
		one.back = spot.back
		one.figure.reparent(_home(one.back), false)
	if one.brings != &"":
		_give(one, one.brings)
	one.figure.visible = true
	_set_entry(one)
	_arrive(one, true)
	one.figure.position = spot.place
	one.figure.heading = spot.turn
	one.figure.seated = spot.stool
	one.figure.settle()


func _arrive(one: Passenger, unseen := false) -> void:
	var spot := one.spot
	var figure := one.figure
	one.aim = Vector3.INF
	one.orders = false
	one.brings = &""
	figure.focus = spot.look
	figure.ledge = spot.ledge
	figure.bored = spot.kind == GuestSpot.Kind.GAME and not _likes(one, spot)
	if spot.kind == GuestSpot.Kind.GAME:
		figure.carry = &""  # am Spiel braucht man beide Hände
	var stay := STAYS[spot.kind]
	one.stays_until = _clock + randf_range(stay.x, stay.y) * (0.5 if figure.bored else 1.0) * (randf() if unseen else 1.0)
	one.next_act = _clock + randf_range(1.5, 4.0)
	if unseen:
		return
	# Wer schon sitzt, schaut manchmal kurz auf.
	for other in _aboard:
		if other != one and other.walk == null and other.back == one.back and other.spot != null and other.spot.group == spot.group \
				and other.spot.kind == spot.kind and other.figure.is_settled() and randf() < 0.5:
			other.figure.stare(one.entry + Vector3(0, 1.4, 0), randf_range(0.0, 0.7), randf_range(0.8, 1.6))


## Abseits der Spiele: essen, trinken, Karten, im Stehen auch rauchen.
func _spend_time(one: Passenger) -> void:
	var figure := one.figure
	if one.spot == null or one.spot.kind == GuestSpot.Kind.GAME or _clock < one.next_act:
		return
	if figure.is_acting() or not figure.is_settled() or _is_talking(one):
		return
	one.next_act = _clock + randf_range(4.0, 10.0)
	if figure.carry != &"" and one.meals <= 0:
		# Aufgegessen, ausgetrunken, ausgespielt.
		figure.carry = &""
		one.stays_until = minf(one.stays_until, _clock + randf_range(4.0, 20.0))
		return
	if figure.carry != &"":
		one.stays_until = maxf(one.stays_until, _clock + 12.0)
	if figure.carry == &"cards" and one.spot.group >= 0:
		_deal(one)
	if figure.carry != &"":
		figure.perform({&"food": &"eat", &"drink": &"drink", &"cards": &"play_card" if randf() < 0.75 else &"shuffle"}[figure.carry])
		one.meals -= 1
	elif not one.spot.stool and randf() < 0.55:
		figure.perform(&"smoke" if randf() < 0.65 else &"drink")


## Wer mit am Tisch sitzt und nichts in der Hand hat, bekommt Karten.
func _deal(one: Passenger) -> void:
	for other in _sitting(one.spot.group):
		if other != one and other.figure.carry == &"" and other.spot.stool and not other.figure.is_acting() and not _is_talking(other):
			_give(other, &"cards")
			other.next_act = _clock + randf_range(2.0, 5.0)


func _is_talking(one: Passenger) -> bool:
	if one.walk != null or one.spot == null or one.spot.group < 0:
		return false
	if one.spot.kind == GuestSpot.Kind.GAME:
		return is_instance_valid(one.spot.table) and one.spot.table.is_chatting(one.spot.number)
	var chatter: Chatter = _groups.get(one.spot.group)
	return chatter != null and chatter.is_chatting(_seats_of(one.spot.group).find(one.spot))


func _seats_of(group: int) -> Array[GuestSpot]:
	return _stage.guest_spots.filter(func(spot: GuestSpot) -> bool: return spot.group == group)


## Wer zusammen an einem Tisch der Lounge sitzt, unterhält sich ab und zu.
func _let_talk(back: bool) -> void:
	var done: Array[int] = []
	for spot in _stage.guest_spots:
		if spot.back != back or spot.group < 0 or spot.group in done:
			continue
		done.append(spot.group)
		var here := _seats_of(spot.group)
		if not _groups.has(spot.group):
			var chatter := Chatter.new()
			for i in here.size():
				for k in range(i + 1, here.size()):
					chatter.neighbours.append(Vector2i(i, k))
			_groups[spot.group] = chatter
		var figures: Array[Figure] = []
		for seat in here:
			var there := _sitting(spot.group).filter(func(one: Passenger) -> bool: return one.spot == seat)
			figures.append(there[0].figure if not there.is_empty() else null)
		_groups[spot.group].mingle(_clock, figures)


# --- Wege ------------------------------------------------------------------------


func _set_entry(one: Passenger) -> void:
	var spot := one.spot
	one.entry = spot.place
	if spot.stool:
		# Man tritt schräg von hinten an den Hocker und setzt sich seitlich darauf.
		var front := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(spot.turn))
		one.entry += front * -0.3 + front.cross(Vector3.UP) * (0.27 if randf() < 0.5 else -0.27)
		if front.z > 0.7 and spot.place.z < -1.2:
			# Zwischen Tisch und Rückwand: außen um die Nachbarn herum, von der Seite an den Hocker.
			var side := signf(one.figure.position.x - spot.place.x)
			if absf(spot.place.x + side * 1.3) > 10.3:
				side = -side  # dort ist die Stirnwand
			one.entry = spot.place + Vector3(side * 0.42, 0, 0)
			spot.way = [Vector3(spot.place.x + side * 1.3, 0, AISLE_Z), Vector3(spot.place.x + side * 1.25, 0, spot.place.z)]
	one.place = spot.place
	one.stool = spot.stool


func _leave_spot(one: Passenger) -> void:
	var figure := one.figure
	for side in 2:
		figure.release(side)
	figure.focus = Vector3.INF
	figure.ledge = Vector2.ZERO
	figure.bored = false
	if one.meals <= 0:
		figure.carry = &""
	one.mate = null


## Vom Platz zurück in den Gang.
func _way_out(one: Passenger) -> Walk:
	one.lane = randf_range(0.7, 1.3)
	var walk := Walk.new(one.figure)
	if one.spot == null:
		return walk
	one.rises_from = [one.entry, one.place] if one.stool else []
	if one.stool:
		walk.stops.append(Walk.Stop.new(one.entry))
	if one.spot.way.is_empty():
		walk.stops.append(Walk.Stop.new(Vector3(one.entry.x + randf_range(-0.3, 0.3), 0, one.lane)))
	else:
		var back := one.spot.way.duplicate()
		back.reverse()
		for place: Vector3 in back:
			walk.stops.append(Walk.Stop.new(place))
	return walk


func _way_in(one: Passenger, walk: Walk) -> void:
	_set_entry(one)
	if one.spot.way.is_empty():
		walk.stops.append(Walk.Stop.new(Vector3(one.entry.x + randf_range(-0.35, 0.35), 0, one.lane)))
	for place in one.spot.way:
		walk.stops.append(Walk.Stop.new(place))
	walk.stops.append(Walk.Stop.new(one.entry))


## Vom Durchgang zum Platz. Jeder hat seine Spur, und mancher lässt sich unterwegs Zeit.
func _send_in(one: Passenger, delay: float, mate: Passenger) -> void:
	var figure := one.figure
	one.lane = randf_range(0.7, 1.3)
	if mate:
		one.lane = mate.lane - 0.42 if mate.lane > 1.0 else mate.lane + 0.42
		one.mate = mate.figure
		mate.mate = figure
	one.greets = randf() < 0.45
	figure.position = DOOR + Vector3(0, 0, one.lane - AISLE_Z)
	figure.heading = -90.0
	figure.visible = false
	figure.settle()
	var walk := Walk.new(figure, [], delay)
	var luck := randf()
	if mate:
		walk.hurry = mate.figure.cruise() / figure.cruise()
	elif luck < 0.2:
		# Bleibt hinter dem Durchgang stehen und schaut sich erst einmal um.
		walk.pause(Vector3(DOOR.x - randf_range(1.1, 2.1), 0, one.lane), randf_range(2.0, 4.0), Vector3(randf_range(4.0, 7.0), 1.5, -1.0), &"look_round")
	elif luck < 0.4:
		_dawdle(one, walk)
	else:
		walk.hurry = randf_range(0.92, 1.18)
	_way_in(one, walk)
	one.walk = walk


## Aufstehen, vom Hocker treten, hinaus.
func _send_off(one: Passenger, delay: float) -> void:
	var seated := one.walk == null and one.spot != null
	_leave_spot(one)
	one.figure.carry = &""
	one.next = null
	var walk := _way_out(one) if seated else Walk.new(one.figure)
	walk.delay = delay
	_free_spot(one)
	walk.stops.append(Walk.Stop.new(DOOR + Vector3(0, 0, one.lane - AISLE_Z)))
	walk.hurry = randf_range(0.95, 1.25)
	one.walk = walk
	_leaving.append(one)


## Großer Gewinn am großen Automaten: Alle schauen hin, einer nach dem anderen.
func turn_heads(place: Vector3, back: bool) -> void:
	for one in _aboard:
		if one.back == back and one.walk == null and one.figure.is_settled():
			one.figure.stare(place, randf_range(0.1, 0.9), randf_range(2.0, 3.5))


## Erst umdrehen, dann hinsetzen, dabei auf den Hocker rutschen.
func _sit_down(one: Passenger) -> void:
	var figure := one.figure
	if one.spot == null:
		return
	figure.heading = one.spot.turn
	if one.stool:
		if absf(angle_difference(figure.rotation.y, deg_to_rad(one.spot.turn))) < 0.4:
			figure.seated = true
		figure.position = one.entry.lerp(one.place, figure.sit_share())


## Liefert false, sobald der Weg zu Ende ist.
func _step(one: Passenger, delta: float, others: Array[Figure]) -> bool:
	var figure := one.figure
	if not one.rises_from.is_empty() and one.walk.delay <= 0.0:
		# Vom Hocker rutschen, bevor es losgeht.
		if figure.is_up():
			one.rises_from = []
		else:
			figure.position = (one.rises_from[0] as Vector3).lerp(one.rises_from[1], figure.sit_share())
	if not one.walk.advance(delta, others, AISLE):
		return false
	if one.walk.delay > 0.0:
		return true
	figure.visible = true
	if one.orders and figure.position.distance_to(one.aim) < 0.1:
		one.orders = false
		one.gets_at = _clock + 7.0
		_stage.ordered.emit(one.aim)
	if one.brings != &"" and one.gets_at > 0.0 and _clock >= one.gets_at:
		_give(one, one.brings)
		one.brings = &""
		one.gets_at = 0.0
	if one.greets and figure.is_walking() and _stage.stoker.get_parent() == figure.get_parent():
		var way := _stage.stoker.position - figure.position
		if way.length() < 1.7 and way.dot(Vector3.BACK.rotated(Vector3.UP, figure.rotation.y)) > 0.5:
			one.greets = false
			figure.perform(&"greet")
			figure.watch(_stage.stoker.face(), 1.3)
	if is_instance_valid(one.mate) and one.mate.is_walking() and figure.is_walking() and one.mate.position.distance_to(figure.position) < 1.3:
		# Zu zweit: einer erzählt, der andere hört zu, dann umgekehrt.
		if sin(_clock * 1.3 + one.lane * 9.0) > -0.2:
			figure.watch(one.mate.face(), 0.2)
	return true


class Passenger:
	extends RefCounted
	var guest: TripSim.Guest
	var figure: Figure
	var back := false  ## in welchem Waggon er gerade ist
	var spot: GuestSpot  ## wo er ist oder hinwill
	var next: GuestSpot  ## liegt im anderen Waggon, erst durch die Tür
	var place: Vector3
	var entry: Vector3  ## hier steht er neben dem Hocker
	var stool := false
	var rises_from := []  ## alter Hocker, solange er noch aufsteht: Eingang und Sitz
	var walk: Walk  ## null = am Platz
	var lane := 0.0
	var mate: Figure  ## mit wem er zusammen einsteigt
	var greets := false
	var aim := Vector3.INF  ## wo er unterwegs stehen bleibt, damit dort kein zweiter hingeht
	var orders := false  ## will an der Bar etwas
	var stays_until := 0.0
	var next_act := 0.0
	var treat := &""  ## hat etwas gekauft und muss es noch holen
	var served := false
	var treat_seen := -1
	var brings := &""  ## bekommt er gleich in die Hand
	var gets_at := 0.0
	var meals := 0
	var returns_at := INF  ## war nur kurz vorn an der Bar
