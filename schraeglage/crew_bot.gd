extends RefCounted
## Ein Kollege vom Rechner. Er springt ein, wenn Freunde fehlen: Er sammelt, rettet, löscht und
## wirft Diebe hinaus. Kugel und Regler lässt er den Menschen, wenn welche mitspielen.

const Actor := preload("actor.gd")

var _world: Node3D
var _pause := 0.0
var _goal := Vector2.ZERO
var _press := false
var _clumsy := 0.0  ## so spät reagiert er auf Kurven
var _aims := ""  ## woran er gerade ist, damit nicht alle dasselbe tun
var _stuck := 0.0


func _init(world: Node3D, clumsy := 0.35) -> void:
	_world = world
	_clumsy = clumsy


func think(me: Actor, delta: float) -> void:
	var w := _world
	me.move = Vector2.ZERO
	me.hold = false
	if me.hanging > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_pause = 0.4
			me.presses += 1
		return
	if not me.is_free():
		return
	var ahead: float = w.route.tilt(w.way + w.speed * (0.45 - _clumsy), w.speed, w.grip())
	if maxf(absf(ahead), absf(w.tilt)) > w.SLIDES - 1.0 + (5.0 if w.has(w.Perks.SHOES) else 0.0):
		me.hold = true
		return
	_pause -= delta
	if _pause <= 0.0:
		_pause = 0.2
		_press = false
		_decide(me)
		if _press:
			me.presses += 1
			_pause = 0.45
	var here := me.flat()
	var there := _goal
	var table := Vector2(w.TABLE.x, w.TABLE.z)
	if absf(there.x - here.x) > 1.2 and absf(here.x - table.x) < 3.0 and here.y < 1.35:  # vorn um den Tisch
		there = Vector2(there.x, 1.45)
	if w.piano and absf(w.piano_v) > 1.2 and absf(here.x - w.piano_x) < 3.5 and here.y > 1.1:
		there.y = 0.95
	for fire: Vector3 in w.fires:
		if me.item != Actor.Item.BUCKET and here.distance_to(Vector2(fire.x, fire.y)) < fire.z + 0.45:
			there = here + (here - Vector2(fire.x, fire.y)).normalized() + Vector2(0, 0.01)
	if here.distance_to(there) > 0.2:
		me.move = here.direction_to(there)


func _decide(me: Actor) -> void:
	var w := _world
	var here := me.flat()
	_goal = here
	_aims = ""
	if me.carries != null:
		if me.carries.role == Actor.Role.CREW:
			_press = true
			return
		var side := -1.0 if here.x < 0.0 else 1.0
		_goal = Vector2(side * (w.HALF - 1.2), 0.7)
		if here.distance_to(_goal) < 0.45:
			_goal = Vector2(side * (w.HALF - 0.5), 0.7)
			_press = absf(sin(me.heading) - side) < 0.25
		return
	for mate: Actor in w.crew():
		if mate.hanging > 0.0 and _is_mine(me, "pull"):
			_goal = Vector2(signf(mate.place.x) * (w.HALF - 0.7), 0.7)
			_press = me.offer == w.Offer.PULL
			return
	for thief: Actor in w.thieves():
		if thief.carrier == null and _is_mine(me, "thief%d" % thief.id):
			if me.item != Actor.Item.NONE:
				_press = true
				return
			_goal = thief.flat()
			_press = me.offer == w.Offer.GRAB
			return
	if not w.fires.is_empty() and (w.bucket_with == me or w.bucket_with == null and _is_mine(me, "fire")):
		if w.bucket_with == null:
			_goal = w.bucket
			_press = me.offer == w.Offer.TAKE_BUCKET
		else:
			_goal = Vector2(w.fires[0].x, w.fires[0].y)
			_press = me.offer == w.Offer.DOUSE
		return
	if me.item == Actor.Item.BUCKET:
		_press = true
		return
	if me.item == Actor.Item.BOTTLE:
		if w.wish == null:
			_goal = here
			me.heading = PI
			_press = true
			return
		_goal = Vector2(clampf(w.wish.place.x, w.TABLE.x - 1.7, w.TABLE.x + 1.7), 1.0)
		_press = me.offer == w.Offer.SERVE
		return
	var most := 8 if w.chips.size() < 12 else 14
	if me.load >= most or me.load > 0 and w.chips.is_empty():
		_goal = Vector2(w.TILL.x, w.TILL.z + 0.85)
		return
	if w.wish != null and me.load == 0 and not w.bottles.is_empty() and _is_mine(me, "wish"):
		_goal = Vector2(w.BAR.x, w.BAR.z + 0.8)
		_press = me.offer == w.Offer.TAKE_BOTTLE
		return
	if w.phase == w.Phase.BET and w.chips.size() < 6 and _may_throw() and _is_mine(me, "ball"):
		_goal = Vector2(w.TABLE.x + 0.5, w.TABLE.z + 1.7)
		if me.offer == w.Offer.BALL:
			var later: float = w.route.tilt(w.way + w.speed * (w.ROLL_SECONDS - 0.3), w.speed, w.grip())
			_press = later * -w.bet_side > 4.0
		return
	var nearest := INF
	for chip: Node3D in w.chips:
		var at := Vector2(chip.position.x, chip.position.z)
		var far := here.distance_to(at)
		if at.y < -0.8 or chip.position.y > 1.0:
			continue
		for mate: Actor in w.crew():  # die Chips dort drüben hat schon jemand
			if mate != me and mate.flat().distance_to(at) < far:
				far += 3.0
		if far < nearest:
			nearest = far
			_goal = at
	if nearest == INF:
		_goal = Vector2([-3.4, 1.8, 3.2, -5.0][me.look % 4], 1.1)


## Menschen dürfen immer zuerst. Nach einer Weile wirft doch der Kollege.
func _may_throw() -> bool:
	var humans: bool = _world.crew().any(func(mate: Actor) -> bool: return mate.bot == null)
	return not humans or _world.bet_since > 14.0


## Nur der Nächste kümmert sich, Menschen zählen nicht mit: Vielleicht tun sie gerade etwas anderes.
func _is_mine(me: Actor, what: String) -> bool:
	_aims = what
	for mate: Actor in _world.crew():
		if mate != me and mate.bot != null and mate.is_free() and mate.bot._aims == what:
			return false
	return true
