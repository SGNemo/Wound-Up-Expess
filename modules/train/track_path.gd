class_name TrackPath
extends RefCounted
## Gleis als Linienzug mit runden Ecken: Geraden und Bögen, darum exakt nach Bogenlänge.
## Punkte sind (x, z) in Szeneneinheiten (1 Einheit = 10 cm).

const CORNERS: Array[Vector3] = [  # x, z, Radius
	Vector3(15, 0, 6), Vector3(23, 9, 5), Vector3(21, 18, 5), Vector3(8, 20, 5), Vector3(1, 12.5, 4.5), Vector3(-13, 12.5, 5),
	Vector3(-19, 20, 5), Vector3(-31, 17, 5), Vector3(-31, -3, 6), Vector3(-23, -13, 6), Vector3(-13, -11, 6), Vector3(-9, 0, 6),
]

static var _parts: Array[Dictionary] = []
static var LENGTH := _build()


static func _build() -> float:
	_parts = []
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
		var first := {"s": at, "from": ends[i], "dir": line.normalized(), "length": line.length(), "turn": 0.0}
		_parts.append(first)
		at += line.length()
		var arc := arcs[(i + 1) % n]
		var length: float = arc["radius"] * absf(arc["turn"])
		_parts.append({"s": at, "from": arc["from"], "dir": arc["dir"], "length": length, "turn": arc["turn"]})
		at += length
	return at


static func _find(distance: float) -> Array:
	var s := fposmod(distance, LENGTH)
	for i in range(_parts.size() - 1, -1, -1):
		if s >= _parts[i]["s"]:
			return [_parts[i], s - _parts[i]["s"]]
	return [_parts[0], 0.0]


static func point_at(distance: float) -> Vector2:
	var found := _find(distance)
	var part: Dictionary = found[0]
	var s: float = found[1]
	var dir: Vector2 = part["dir"]
	if part["turn"] == 0.0:
		return part["from"] + dir * s
	var turn: float = part["turn"]
	var radius: float = part["length"] / absf(turn)
	var middle: Vector2 = part["from"] + dir.rotated(signf(turn) * PI / 2.0) * radius
	return middle + ((part["from"] as Vector2) - middle).rotated(s / radius * signf(turn))


static func direction_at(distance: float) -> Vector2:
	var found := _find(distance)
	var part: Dictionary = found[0]
	return (part["dir"] as Vector2).rotated(part["turn"] * (found[1] as float) / (part["length"] as float))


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
