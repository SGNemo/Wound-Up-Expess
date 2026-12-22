class_name GuestTable
extends Node3D
## Möbel eines Spiels auf einem Stellplatz, mit TripSim.SEATS Plätzen. Ursprung ist die
## Mitte des Stellplatzes auf dem Boden, +Z zeigt zur offenen Seite.

const WALL_Z := -1.55  ## davor beginnt der Platz für Möbel

var seats: Array[Vector3] = []  ## Sitzplätze, x und z
var turns: Array[float] = []  ## Blickrichtung je Platz in Grad, 0 = zur Kamera. Man sitzt zum Spiel hin.
var focuses: Array[Vector3] = []  ## worauf man an diesem Platz schaut
var ledges: Array[Vector2] = []  ## Tischkante je Platz, siehe Figure.ledge
var neighbours: Array[Vector2i] = []  ## Plätze, die nah genug für ein Gespräch sind

var _pair := Vector2i(-1, -1)  ## wer sich gerade unterhält
var _pair_until := 0.0
var _next_pair := randf_range(2.0, 12.0)
var _speaker := 0
var _speaks_until := 0.0


## variant: Nummer des Stellplatzes, damit nicht alles gleich aussieht.
func build(_variant: int) -> void:
	pass


## Läuft nur, solange man hineinsieht. players: ein Eintrag je Platz, null = niemand da oder
## noch unterwegs. Der Tisch sagt den Figuren, wohin sie greifen und worauf sie schauen.
func refresh(_clock: float, _players: Array[Figure]) -> void:
	pass


## Ist an diesem Platz gerade eine Pause im Spiel, in der man reden kann?
func _is_idle(_seat: int) -> bool:
	return true


## Spielt hier gerade jemand, der sein Spiel gefunden hat?
static func plays(player: Figure) -> bool:
	return player != null and player.is_settled() and not player.bored


func is_chatting(seat: int) -> bool:
	return _pair.x == seat or _pair.y == seat


## Ab und zu unterhalten sich zwei Nachbarn, höchstens ein Paar je Tisch. Die anderen spielen.
func mingle(clock: float, players: Array[Figure]) -> void:
	if _pair.x < 0:
		if clock < _next_pair or neighbours.is_empty():
			return
		_next_pair = clock + randf_range(2.0, 6.0)
		var pair: Vector2i = neighbours.pick_random()
		var one := players[pair.x]
		var two := players[pair.y]
		if one == null or two == null or not one.is_settled() or not two.is_settled():
			return
		if one.is_acting() or two.is_acting() or not _is_idle(pair.x) or not _is_idle(pair.y):
			return
		if randf() > 0.6 * one.chattiness() * two.chattiness():
			return
		_pair = pair
		_pair_until = clock + randf_range(7.0, 16.0)
		_speaker = randi() % 2
		_speaks_until = clock + randf_range(2.0, 4.5)
	var talkers: Array[Figure] = [players[_pair.x], players[_pair.y]]
	if clock >= _pair_until or null in talkers:
		_pair = Vector2i(-1, -1)
		_next_pair = clock + randf_range(8.0, 26.0)
		return
	if clock >= _speaks_until:
		var listener := talkers[1 - _speaker]
		if not listener.is_acting() and randf() < 0.45:
			listener.perform([&"laugh", &"nod", &"shrug"].pick_random())
		if randf() < 0.12 and not talkers[0].is_acting() and not talkers[1].is_acting():
			for talker in talkers:
				talker.perform(&"toast")
		_speaker = 1 - _speaker
		_speaks_until = clock + randf_range(1.6, 4.5)
	for i in 2:
		talkers[i].chat(talkers[1 - i].face(), i == _speaker)


## Ort auf diesem Tisch als Ort im Raum, wie ihn die Figuren verstehen.
func in_room(place: Vector3) -> Vector3:
	return transform * place
