class_name TrackPath
extends RefCounted
## Gleis als Linienzug mit runden Ecken: Geraden und Bögen, darum exakt nach Bogenlänge.
## Punkte sind (x, z) in Szeneneinheiten (1 Einheit = 10 cm).

const CORNERS: Array[Vector3] = [  # x, z, Radius
	Vector3(15, 0, 6), Vector3(23, 9, 5), Vector3(21, 18, 5), Vector3(8, 20, 5), Vector3(1, 12.5, 4.5), Vector3(-13, 12.5, 5),
	Vector3(-19, 20, 5), Vector3(-31, 17, 5), Vector3(-31, -3, 6), Vector3(-23, -13, 6), Vector3(-13, -11, 6), Vector3(-9, 0, 6),
]

const RADIUS := 6.5  ## in so einem Bogen und in engeren zieht es die Roulettekugel ganz nach außen
const MIDDLE := Vector2(-4, 3.5)  ## Mitte der Anlage, für kleine Karten

## Je Teilstück: Anfang als Bogenlänge und Punkt, Richtung, Krümmung (0 = Gerade), Kreismitte
static var _starts := PackedFloat64Array()
static var _from := PackedVector2Array()
static var _way := PackedVector2Array()
static var _bends := PackedFloat64Array()
static var _middle := PackedVector2Array()
static var LENGTH := _build()


static func _build() -> float:
	var n := CORNERS.size()
	var starts: Array[Vector2] = []
	var ends: Array[Vector2] = []
	var arcs: Array[Dictionary] = []
	for i in n:
		var c := Vector2(CORNERS[i].x, CORNERS[i].y)
		var a := (Vector2(CORNERS[(i - 1 + n) % n].x, CORNERS[(i - 1 + n) % n].y) - c).normalized()
		var b := (Vector2(CORNERS[(i + 1) % n].x, CORNERS[(i + 1) % n].y) - c).normalized()
		var turn := PI - a.angle_to(b) if a.angle_to(b) > 0.0 else -PI - a.angle_to(b)
		var cut := CORNERS[i].z * tan(absf(turn) / 2.0)
		starts.append(c + a * cut)
		ends.append(c + b * cut)
		# turn > 0: Richtung dreht im Sinn von Vector2.rotated(-turn)
		arcs.append({"from": c + a * cut, "dir": -a, "radius": CORNERS[i].z, "turn": (-a).angle_to(b)})
	var at := 0.0
	for i in n:
		var line := starts[(i + 1) % n] - ends[i]
		assert(line.length() > 0.05 and line.normalized().dot((Vector2(CORNERS[(i + 1) % n].x, CORNERS[(i + 1) % n].y) - Vector2(CORNERS[i].x, CORNERS[i].y)).normalized()) > 0.9, "Ecke %d zu eng" % i)
		_append(at, ends[i], line.normalized(), 0.0)
		at += line.length()
		var arc := arcs[(i + 1) % n]
		var length: float = arc["radius"] * absf(arc["turn"])
		_append(at, arc["from"], arc["dir"], signf(arc["turn"]) / arc["radius"])
		at += length
	return at


static func _append(at: float, from: Vector2, way: Vector2, bend: float) -> void:
	_starts.append(at)
	_from.append(from)
	_way.append(way)
	_bends.append(bend)
	_middle.append(from + way.rotated(PI / 2.0) / bend if bend != 0.0 else Vector2.ZERO)


static func _find(distance: float) -> int:
	return _starts.bsearch(distance, false) - 1


static func point_at(distance: float) -> Vector2:
	var s := fposmod(distance, LENGTH)
	var i := _find(s)
	s -= _starts[i]
	if _bends[i] == 0.0:
		return _from[i] + _way[i] * s
	return _middle[i] + (_from[i] - _middle[i]).rotated(s * _bends[i])


static func direction_at(distance: float) -> Vector2:
	var s := fposmod(distance, LENGTH)
	var i := _find(s)
	return _way[i].rotated((s - _starts[i]) * _bends[i])


## Bogenlänge zum Punkt auf dem Gleis, der at am nächsten liegt.
static func nearest(at: Vector2) -> float:
	var best := 0.0
	var far := INF
	for i in 2000:
		var s := LENGTH * i / 2000.0
		var d := point_at(s).distance_squared_to(at)
		if d < far:
			far = d
			best = s
	return best


## Bogenlänge des Punkts hinter distance, der in Luftlinie genau chord entfernt liegt.
## So bleibt ein starres Fahrgestell in der Kurve gleich lang.
static func trail(distance: float, chord: float) -> float:
	var front := point_at(distance)
	var behind := distance - chord
	for i in 6:
		behind -= chord - front.distance_to(point_at(behind))
	return behind


static func is_curve(distance: float) -> bool:
	return _bends[_find(fposmod(distance, LENGTH))] != 0.0
