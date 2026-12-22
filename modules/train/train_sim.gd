class_name TrainSim
extends SimModule
## Zug auf dem Oval. Der ganze Zustand folgt aus der Zeit, nichts wird aufsummiert.

const SPEED := 1.6  ## Einheiten pro Sekunde
const KEY_TURNS_PER_UNIT := 0.16  ## Schlüsselumdrehungen pro gefahrener Einheit

## Drehpunkt-Abstand je Fahrzeug: Lok, Waggon.
const WHEELBASES: Array[float] = [1.35, 1.8]
## Abstand vom hinteren Drehpunkt eines Fahrzeugs zum vorderen des nächsten.
const COUPLING_DISTANCE := 1.55

var distance: float = 0.0  ## seit Start gefahren, wächst unbegrenzt
var key_angle: float = 0.0
var vehicles: Array[Pose] = []


func _init() -> void:
	for wheelbase in WHEELBASES:
		vehicles.append(Pose.new())


func advance_to(now_usec: int) -> void:
	distance = SPEED * (now_usec / 1_000_000.0)
	key_angle = fposmod(distance * KEY_TURNS_PER_UNIT, 1.0) * TAU
	var s := fposmod(distance, TrackPath.LENGTH)
	for i in vehicles.size():
		if i > 0:
			s = TrackPath.trail(s, COUPLING_DISTANCE)
		var rear := TrackPath.trail(s, WHEELBASES[i])
		vehicles[i].place(s, rear)
		s = rear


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
