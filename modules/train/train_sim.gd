class_name TrainSim
extends SimModule
## Zug auf dem Gleis. Er folgt dem Fahrplan aus TripSim: Er bremst vor jedem Halt der
## Strecke, steht dort pünktlich und fährt an den übrigen Bahnsteigen durch. Der Zustand folgt aus der Zeit,
## nichts wird aufsummiert.

const SPEED := 1.1  ## Einheiten pro Sekunde, danach richten sich die Fahrzeiten in der Region
const RAMP_SECONDS := 5.0  ## so lange dauert Anfahren und Bremsen
const BOARDING_SECONDS := 4.0  ## nach dem Aufziehen steigen erst die Gäste ein
const KEY_TURNS_PER_UNIT := 0.16  ## Schlüsselumdrehungen pro gefahrener Einheit

## Drehpunkt-Abstand je Fahrzeug: Lok, Casino-Waggon, Roulette-Waggon. Den letzten zeigt die
## Ansicht erst, wenn er gekauft ist.
const WHEELBASES: Array[float] = [1.62, 2.9, 2.9]
## Abstand vom hinteren Drehpunkt eines Fahrzeugs zum vorderen des nächsten.
const COUPLING_DISTANCE := 1.95
const ROULETTE_WAGON := 2

var distance: float = 0.0  ## seit Start gefahren, wächst unbegrenzt
var speed: float = 0.0
var key_angle: float = 0.0
## Lage der Fahrzeuge. Erst gerechnet, wenn jemand hinsieht, nicht beim Nachholen langer Pausen.
var vehicles: Array[Pose]:
	get:
		_place_vehicles(distance)
		return _vehicles

var _vehicles: Array[Pose] = []
var _planned: Array[Region.Stop] = []
var _legs: Array[float] = []  ## gefahrene Strecke von Halt i zum nächsten
var _round_trip := 0.0
var _placed_at := -1.0  ## Ort der Lok auf dem Gleis, für den _vehicles stimmt


func _init() -> void:
	for wheelbase in WHEELBASES:
		_vehicles.append(Pose.new())


func advance_to(simulation: Simulation) -> void:
	var trip: TripSim = simulation.get_module(&"trip")
	if trip:
		trip.catch_up(simulation)
		var motion := _motion_at(trip, simulation, simulation.now_usec)
		distance = motion[0]
		speed = motion[1]
	key_angle = fposmod(distance * KEY_TURNS_PER_UNIT, 1.0) * TAU


## Steht der Zug, stehen auch die Fahrzeuge schon richtig.
func _place_vehicles(lead: float) -> void:
	var s := fposmod(lead, TrackPath.LENGTH)
	if s == _placed_at:
		return
	_placed_at = s
	for i in _vehicles.size():
		if i > 0:
			s = TrackPath.trail(s, COUPLING_DISTANCE)
		var rear := TrackPath.trail(s, WHEELBASES[i])
		_vehicles[i].place(s, rear)
		s = rear


## Wie stark der Roulette-Waggon zu einem Zeitpunkt in der Kurve liegt: 0 = gerade oder
## im Stand, 1 = ganz im Bogen bei vollem Tempo. Rechnet nur bis zum nächsten Ereignis
## voraus, danach steht der Zug.
func lean_at(simulation: Simulation, usec: int) -> float:
	var trip: TripSim = simulation.get_module(&"trip")
	if trip == null or trip.phase != TripSim.Phase.DRIVING:
		return 0.0
	var motion := _motion_at(trip, simulation, usec)
	var s := _roulette_front(motion[0])
	var turn := TrackPath.direction_at(s).angle_to(TrackPath.direction_at(TrackPath.trail(s, WHEELBASES[ROULETTE_WAGON])))
	var full := 2.0 * asin(WHEELBASES[ROULETTE_WAGON] / 2.0 / TrackPath.RADIUS)
	return clampf(absf(turn) / full * minf(motion[1] / (SPEED * 0.9), 1.0) ** 2, 0.0, 1.0)


## Mitte des Roulette-Waggons auf dem Gleis zu einem Zeitpunkt im laufenden Abschnitt.
func roulette_place(simulation: Simulation, usec: int) -> Vector2:
	var s := _roulette_front(_motion_at(simulation.get_module(&"trip"), simulation, usec)[0])
	return (TrackPath.point_at(s) + TrackPath.point_at(TrackPath.trail(s, WHEELBASES[ROULETTE_WAGON]))) / 2.0


func _roulette_front(lead: float) -> float:
	var s := fposmod(lead, TrackPath.LENGTH)
	for i in ROULETTE_WAGON:
		s = TrackPath.trail(TrackPath.trail(s, WHEELBASES[i]), COUPLING_DISTANCE)
	return s


## Gefahrene Strecke und Tempo zu einem Zeitpunkt im laufenden Abschnitt.
## Kein Vector2: der rechnet nur mit 32 Bit, und die Strecke wächst unbegrenzt.
func _motion_at(trip: TripSim, simulation: Simulation, usec: int) -> PackedFloat64Array:
	var stops := trip.stops(simulation)
	_plan_legs(stops)
	var reached := stops[0].track_position + trip.trips_done * _round_trip
	for i in trip.stop_index:
		reached += _legs[i]
	if trip.phase != TripSim.Phase.DRIVING:
		return [reached, 0.0]
	var hold := _hold(trip.stop_index)
	var seconds := stops[trip.stop_index].leg_seconds - hold
	var t := clampf((usec - trip.phase_start_usec) / 1e6 - hold, 0.0, seconds)
	var length := _legs[trip.stop_index]
	var cruise := length / (seconds - RAMP_SECONDS)
	if t < RAMP_SECONDS:
		return [reached + cruise * t * t / RAMP_SECONDS / 2.0, cruise * t / RAMP_SECONDS]
	if t < seconds - RAMP_SECONDS:
		return [reached + cruise * (t - RAMP_SECONDS / 2.0), cruise]
	var slow := cruise * (seconds - t) / RAMP_SECONDS
	return [reached + length - slow * (seconds - t) / 2.0, slow]


## Länge jedes Abschnitts: bis zum nächsten Halt plus so viele ganze Runden, dass
## das Tempo möglichst nah an SPEED liegt.
func _plan_legs(stops: Array[Region.Stop]) -> void:
	if stops == _planned:
		return
	_planned = stops
	_legs.clear()
	_round_trip = 0.0
	for i in stops.size():
		var direct := fposmod(stops[(i + 1) % stops.size()].track_position - stops[i].track_position, TrackPath.LENGTH)
		var wanted := SPEED * (stops[i].leg_seconds - _hold(i) - RAMP_SECONDS)
		_legs.append(direct + maxi(0, roundi((wanted - direct) / TrackPath.LENGTH)) * TrackPath.LENGTH)
		_round_trip += _legs[i]


func _hold(stop_index: int) -> float:
	return BOARDING_SECONDS if stop_index == 0 else 0.0


## Lage eines Fahrzeugs: beide Drehpunkte liegen auf dem Gleis, der Aufbau auf der Sehne.
class Pose:
	extends RefCounted

	var front: Vector2
	var rear: Vector2
	var front_direction: Vector2
	var rear_direction: Vector2

	func place(front_distance: float, rear_distance: float) -> void:
		front = TrackPath.point_at(front_distance)
		rear = TrackPath.point_at(rear_distance)
		front_direction = TrackPath.direction_at(front_distance)
		rear_direction = TrackPath.direction_at(rear_distance)
