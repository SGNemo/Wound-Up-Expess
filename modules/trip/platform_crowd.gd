class_name PlatformCrowd
extends Node3D
## Gäste auf den Bahnsteigen: wer wartet, steigt ein, wer genug hat, steigt aus und geht.
## Zeigt nur, was TripSim schon entschieden hat. Die Wege liegen in Bahnsteig-Koordinaten.

const SIZE := 0.28  ## Figuren im Maß des Waggons
const SPEED := 0.85
const DOORS: Array[float] = [2.95, 7.8]  ## Türen der beiden Waggons, so weit hinter dem Haltepunkt der Lok
const STALE_SECONDS := 4.0  ## ältere Ankünfte zeigt niemand mehr nach

var _trip: TripSim
var _simulation: Simulation
var _seen_revision := -1
var _aboard: Array[TripSim.Guest] = []
var _waiting: Array[Walker] = []
var _moving: Array[Walker] = []
var _clock := 0.0


func _init(simulation: Simulation) -> void:
	_simulation = simulation
	_trip = simulation.get_module(&"trip")
	_aboard = _trip.guests.duplicate()


func refresh(delta: float) -> void:
	_clock += delta
	if _simulation.revision != _seen_revision:
		_seen_revision = _simulation.revision
		_react()
	for walker: Walker in _moving.duplicate():
		if not _step(walker, delta):
			walker.figure.queue_free()
			_moving.erase(walker)


func _react() -> void:
	var stops := _trip.stops(_simulation)
	var here := stops[_trip.stop_index]
	var fresh := _simulation.now_usec - _trip.phase_start_usec < STALE_SECONDS * 1e6
	var boarded := _trip.guests.filter(func(guest: TripSim.Guest) -> bool: return not _aboard.has(guest))
	var left := _aboard.filter(func(guest: TripSim.Guest) -> bool: return not _trip.guests.has(guest))
	_aboard = _trip.guests.duplicate()
	if not boarded.is_empty() or not left.is_empty():
		var queue := _waiting
		_waiting = []
		if fresh:
			_swap(StationWorks.platform(here.name), here.track_position, queue, boarded, left)
		else:
			for walker in queue:
				walker.figure.queue_free()
	if _trip.phase == TripSim.Phase.AT_STOP:
		# Wer keinen Platz fand, geht wieder.
		for walker in _waiting:
			_send_home(walker, 0.0)
		_waiting.clear()
	elif _trip.phase == TripSim.Phase.DRIVING:
		_gather(StationWorks.platform(stops[(_trip.stop_index + 1) % stops.size()].name))


func _gather(plan: Dictionary) -> void:
	if plan.is_empty() or _waiting.size() == _trip.waiting.size() and (_waiting.is_empty() or _waiting[0].plan == plan):
		return
	for walker in _waiting:
		_send_home(walker, 0.0)
	_waiting.clear()
	for i in _trip.waiting.size():
		_waiting.append(_place(_trip.waiting[i], plan, _spot(plan, i)))


## Erst aussteigen lassen, dann einsteigen.
func _swap(plan: Dictionary, lead: float, queue: Array[Walker], boarded: Array, left: Array) -> void:
	if plan.is_empty():
		return
	var delay := 0.0
	for guest: TripSim.Guest in left:
		var walker := _place(guest.type, plan, _door(plan, lead, guest))
		_send_home(walker, delay)
		delay += 0.7
	for i in boarded.size():
		var guest: TripSim.Guest = boarded[i]
		var walker: Walker = null
		for candidate in queue:
			if candidate.type == guest.type:
				walker = candidate
				break
		if walker:
			queue.erase(walker)
		else:
			walker = _place(guest.type, plan, _spot(plan, i))
		var door := _door(plan, lead, guest)
		walker.path = [Vector3(door.x, door.y, door.z + 0.35), door]
		walker.delay = delay
		delay += 0.5
		_moving.append(walker)
	for walker in queue:
		_send_home(walker, delay)


func _door(plan: Dictionary, lead: float, guest: TripSim.Guest) -> Vector3:
	var wagon := 0 if guest.seat / TripSim.SEATS < TripSim.FRONT_SPOTS else 1
	var x: float = (lead - DOORS[wagon] - plan["s"]) * (-1.0 if plan["flip"] else 1.0)
	var half: float = plan["length"] / 2.0 - 0.2
	return Vector3(clampf(x, -half, half), StationWorks.TOP, StationWorks.NEAR + 0.05)


## Feste, aber ungleichmäßige Plätze, die ersten nah an der vorderen Tür.
func _spot(plan: Dictionary, i: int) -> Vector3:
	var half: float = plan["length"] / 2.0
	var ahead := -1.0 if plan["flip"] else 1.0
	return Vector3(ahead * (half - 1.3 - fposmod(i * 0.83, half * 1.4)), StationWorks.TOP, StationWorks.NEAR + 0.65 + 0.28 * fposmod(i * 1.7, 2.6))


func _place(type: StringName, plan: Dictionary, at: Vector3) -> Walker:
	var walker := Walker.new()
	walker.type = type
	walker.plan = plan
	walker.figure = Node3D.new()
	plan["node"].add_child(walker.figure)
	walker.figure.position = at
	walker.figure.rotation.y = PI + 1.1 * sin(at.x * 9.0)
	TinMesh.place_mesh(walker.figure, Figures.guest(type), Vector3.ZERO, 0.0, Patina.Use.HOUSE, SIZE)
	return walker


## Über die Treppe am Ende des Bahnsteigs hinaus auf die Dielen.
func _send_home(walker: Walker, delay: float) -> void:
	var half: float = walker.plan["length"] / 2.0
	var middle := StationWorks.NEAR + StationWorks.DEEP / 2.0
	walker.path = [Vector3(clampf(walker.figure.position.x, -half, half), StationWorks.TOP, middle), Vector3(-half, StationWorks.TOP, middle), Vector3(-half - 0.8, 0, middle), Vector3(-half - 1.8, 0, middle)]
	walker.delay = delay
	_moving.append(walker)


## Liefert false, sobald der Weg zu Ende ist.
func _step(walker: Walker, delta: float) -> bool:
	walker.delay -= delta
	if walker.delay > 0.0:
		return true
	var figure := walker.figure
	var way := walker.path[0] - figure.position
	figure.position = figure.position.move_toward(walker.path[0], SPEED * delta)
	if Vector2(way.x, way.z).length() > 0.01:
		figure.rotation = Vector3(0, atan2(way.x, way.z), sin(_clock * 14.0) * 0.08)
	if figure.position.is_equal_approx(walker.path[0]):
		walker.path.pop_front()
	return not walker.path.is_empty()


class Walker:
	extends RefCounted
	var type: StringName
	var plan: Dictionary
	var figure: Node3D
	var path: Array[Vector3] = []
	var delay := 0.0
