class_name TrainSim
extends SimModule
## Zug auf dem Oval. Er folgt dem Fahrplan aus TripSim: Zwischen zwei Halten dreht er
## ganze Runden und steht pünktlich am nächsten. Der Zustand folgt aus der Zeit,
## nichts wird aufsummiert.

const SPEED := 1.1  ## Einheiten pro Sekunde, auf ganze Runden je Abschnitt gerundet
const RAMP_SECONDS := 5.0  ## so lange dauert Anfahren und Bremsen
const BOARDING_SECONDS := 4.0  ## nach dem Aufziehen steigen erst die Gäste ein
const KEY_TURNS_PER_UNIT := 0.16  ## Schlüsselumdrehungen pro gefahrener Einheit

## Drehpunkt-Abstand je Fahrzeug: Lok, Waggon.
const WHEELBASES: Array[float] = [1.35, 1.8]
## Abstand vom hinteren Drehpunkt eines Fahrzeugs zum vorderen des nächsten.
const COUPLING_DISTANCE := 1.55

var distance: float = 0.0  ## seit Start gefahren, wächst unbegrenzt
var speed: float = 0.0
var key_angle: float = 0.0
var vehicles: Array[Pose] = []

var _legs: Array[float] = []  ## gefahrene Strecke von Halt i zum nächsten
var _round_trip := 0.0


func _init() -> void:
	for wheelbase in WHEELBASES:
		vehicles.append(Pose.new())


func advance_to(simulation: Simulation) -> void:
	_follow(simulation.get_module(&"trip"), simulation)
	key_angle = fposmod(distance * KEY_TURNS_PER_UNIT, 1.0) * TAU
	var s := fposmod(distance, TrackPath.LENGTH)
	for i in vehicles.size():
		if i > 0:
			s = TrackPath.trail(s, COUPLING_DISTANCE)
		var rear := TrackPath.trail(s, WHEELBASES[i])
		vehicles[i].place(s, rear)
		s = rear


func _follow(trip: TripSim, simulation: Simulation) -> void:
	speed = 0.0
	if trip == null:
		return
	var stops := simulation.regions[TripSim.REGION].stops
	if _legs.is_empty():
		_plan_legs(stops)
	distance = stops[0].track_position + trip.trips_done * _round_trip
	for i in trip.stop_index:
		distance += _legs[i]
	if trip.phase != TripSim.Phase.DRIVING:
		return
	var hold := _hold(trip.stop_index)
	var seconds := stops[trip.stop_index].leg_seconds - hold
	var t := clampf((simulation.now_usec - trip.phase_start_usec) / 1e6 - hold, 0.0, seconds)
	var length := _legs[trip.stop_index]
	var cruise := length / (seconds - RAMP_SECONDS)
	if t < RAMP_SECONDS:
		speed = cruise * t / RAMP_SECONDS
		distance += speed * t / 2.0
	elif t < seconds - RAMP_SECONDS:
		speed = cruise
		distance += cruise * (t - RAMP_SECONDS / 2.0)
	else:
		speed = cruise * (seconds - t) / RAMP_SECONDS
		distance += length - speed * (seconds - t) / 2.0


## Länge jedes Abschnitts: bis zum nächsten Halt plus so viele ganze Runden, dass
## das Tempo möglichst nah an SPEED liegt.
func _plan_legs(stops: Array[Region.Stop]) -> void:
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
