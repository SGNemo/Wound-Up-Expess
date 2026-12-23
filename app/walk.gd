class_name Walk
extends RefCounted
## Der Weg einer Figur über mehrere Punkte. Jede geht in ihrem eigenen Tempo, läuft Bögen
## statt Ecken, weicht aus und bleibt unterwegs auch mal stehen. Reine Zierde.
##
## Gerechnet wird in den Koordinaten des Elternknotens, Maße wachsen mit Figure.strides.

const TURN := 5.0  ## Bogenmaß je Sekunde
const ROOM := 1.25  ## ab hier weicht man aus
const SHOULDERS := 0.62  ## so weit geht man seitlich aneinander vorbei
const PATIENCE := 5.0  ## Sekunden, bis man nicht mehr ausweicht

var figure: Figure
var stops: Array[Stop] = []
var delay := 0.0
var hurry := 1.0  ## Faktor aufs eigene Tempo

var _speed := 0.0
var _course := INF  ## Laufrichtung, Bogenmaß
var _pausing := 0.0
var _acted := false
var _beside: Figure  ## wem sie gerade ausweicht
var _side := 1.0
var _near_for := 0.0  ## Sekunden, die sie schon um den nächsten Punkt herumläuft


func _init(who: Figure, places: Array[Vector3] = [], wait := 0.0) -> void:
	figure = who
	delay = wait
	for place in places:
		stops.append(Stop.new(place))


## Unterwegs stehen bleiben: seconds lang nach look schauen und dabei act machen.
func pause(place: Vector3, seconds: float, look: Vector3, act := &"") -> void:
	var stop := Stop.new(place)
	stop.seconds = seconds
	stop.look = look
	stop.act = act
	stops.append(stop)


## Liefert false, sobald der Weg zu Ende ist. edge: Grenzen des Gangs in z, others: alle, die im Weg stehen können.
func advance(delta: float, others: Array[Figure] = [], edge := Vector2(-INF, INF)) -> bool:
	if stops.is_empty():
		return false
	delay -= delta
	if delay > 0.0:
		return true
	figure.seated = false
	if not figure.is_up():
		return true
	if _pausing > 0.0:
		_linger(delta)
		return true

	var size := figure.strides
	var stop := stops[0]
	var way := stop.place - figure.position
	var flat := Vector3(way.x, 0, way.z)
	var dist := flat.length()
	var halt := stops.size() == 1 or stop.seconds > 0.0
	# Steht jemand mitten auf einem Wegpunkt, geht es gleich zum nächsten.
	if dist < (0.015 if halt else 0.3) * size or not halt and dist < ROOM * size and _is_taken(stop.place, others, size):
		_arrive(stop, halt)
		return not stops.is_empty()

	if _course == INF:
		_course = figure.rotation.y
	var ahead := Vector3(sin(_course), 0, cos(_course))
	var pace := figure.cruise() * hurry
	if halt:
		pace = minf(pace, sqrt(2.4 * dist * size) + 0.1 * size)
	var want := flat / dist
	if dist > 0.5 * size:
		var press := _press(ahead, others, edge, size)
		# Kommt man so nicht ans Ziel, drängelt man sich nach einer Weile vorbei.
		_near_for += delta if dist < 1.6 * ROOM * size else 0.0
		var patience := clampf((PATIENCE - _near_for) / 1.5, 0.0, 1.0)
		press = Vector3(press.x * patience, press.y * patience, lerpf(1.0, press.z, patience))
		want = (want + Vector3(press.x, 0, press.y)).normalized()
		pace *= press.z
	# Kurz vor dem Ziel geradewegs hin, sonst liefe man darum herum.
	var near := smoothstep(0.6 * size, 0.15 * size, dist)
	_course = rotate_toward(_course, atan2(want.x, want.z), delta * lerpf(TURN, 14.0, near))
	ahead = Vector3(sin(_course), 0, cos(_course))
	pace *= clampf(0.3 + 0.7 * ahead.dot(want), 0.3, 1.0)
	_speed = move_toward(_speed, pace, delta * 3.0 * size)
	var step := minf(_speed * delta, dist)
	var move := ahead.lerp(flat / dist, near) * step
	move.y = way.y * step / dist
	figure.position += move
	figure.heading = rad_to_deg(_course)
	return true


func _is_taken(place: Vector3, others: Array[Figure], size: float) -> bool:
	return others.any(func(other: Figure) -> bool:
		return other != figure and other.visible and other.get_parent() == figure.get_parent() and not other.is_walking() and other.position.distance_to(place) < SHOULDERS * size)


func _arrive(stop: Stop, halt: bool) -> void:
	_near_for = 0.0
	if halt:
		_speed = 0.0
		_course = INF
	if stop.seconds > 0.0:
		_pausing = stop.seconds
		_acted = false
	else:
		stops.pop_front()


func _linger(delta: float) -> void:
	var stop := stops[0]
	_pausing -= delta
	if stop.look.is_finite():
		var way := stop.look - figure.position
		figure.heading = rad_to_deg(atan2(way.x, way.z))
		figure.watch(stop.look)
	if not _acted and figure.is_settled():
		_acted = true
		if stop.act != &"":
			figure.perform(stop.act)
	if _pausing <= 0.0:
		stops.pop_front()


## Wohin die anderen einen drängen (x, z) und wie viel vom Tempo bleibt.
func _press(ahead: Vector3, others: Array[Figure], edge: Vector2, size: float) -> Vector3:
	var press := Vector3(0, 0, 1)
	var right := Vector3(ahead.z, 0, -ahead.x)
	var nearest := ROOM * size
	for other in others:
		if other == figure or not other.visible or other.get_parent() != figure.get_parent() or other.sit_share() > 0.5:
			continue
		var way := other.position - figure.position
		var dist := Vector2(way.x, way.z).length()
		var front := way.dot(ahead)
		var aside := way.dot(right)
		if dist >= ROOM * size or front < -0.1 * size or absf(aside) > SHOULDERS * size:
			continue
		var close := 1.0 - dist / (ROOM * size)
		if other.is_walking() and Vector3(sin(other.rotation.y), 0, cos(other.rotation.y)).dot(ahead) > 0.5:
			# Vor einem geht jemand in dieselbe Richtung: Abstand halten.
			press.z = minf(press.z, clampf((front / size - 0.45) / 0.5, 0.25, 1.0))
			if dist < 0.6 * size:
				press.x -= signf(aside) * right.x * 0.8
				press.y -= signf(aside) * right.z * 0.8
			continue
		if dist < nearest:
			nearest = dist
			if other != _beside:
				_beside = other
				_side = _roomier(right, aside, other.position.z, edge, size)
			var push := right * _side * (0.6 + 2.2 * close)
			press.x = push.x
			press.y = push.z
	return press


## Auf welcher Seite man vorbeigeht: wo schon Platz ist, aber nicht gegen die Wand.
func _roomier(right: Vector3, aside: float, z: float, edge: Vector2, size: float) -> float:
	var side := 1.0 if absf(aside) < 0.08 * size else -signf(aside)
	var beside := z + right.z * side * SHOULDERS * size
	return -side if beside < edge.x or beside > edge.y else side


class Stop:
	extends RefCounted
	var place: Vector3
	var seconds := 0.0
	var look := Vector3.INF
	var act := &""

	func _init(where: Vector3) -> void:
		place = where
