extends RefCounted
## Die Strecke einer Etappe: gerade Stücke, Kurven und Tunnel. Wege sind in Sekunden bei Tempo 1
## angegeben. Biegung +1 heißt: alles rutscht nach rechts, -1: alles rutscht nach links.
## Aus demselben Zufall wird überall dieselbe Strecke, darum geht sie nie übers Netz.

const DEGREES := 16.0  ## Schräglage der schärfsten Kurve bei Tempo 1
const MOST := 25.0
const STOP_EVERY := 24.0  ## so weit liegen die Halte auseinander
const LENGTH := 240.0

var tunnels: Array[Vector2] = []  ## Anfang, Ende
var _curves: Array[Vector3] = []  ## Anfang, Länge, Biegung


func _init(number: int, leg: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = number * 100 + leg
	var hard := clampf((leg - 1) / 4.0, 0.0, 1.0)
	var way := 5.0
	var side := 1.0 if random.randf() < 0.5 else -1.0
	while way < LENGTH:
		var length := random.randf_range(4.0, 6.5)
		if random.randf() < 0.7:
			side = -side
		_curves.append(Vector3(way, length, side * random.randf_range(0.55 + 0.1 * hard, 0.85 + 0.15 * hard)))
		way += length + random.randf_range(1.8, 4.5 - hard)
	if leg >= 3:
		way = random.randf_range(18.0, 34.0)
		while way < LENGTH:
			tunnels.append(Vector2(way, way + 8.0))
			way += random.randf_range(34.0, 52.0)


func bend(way: float) -> float:
	for curve in _curves:
		if way < curve.x:
			return 0.0
		if way < curve.x + curve.y:
			return curve.z * minf(1.0, sin((way - curve.x) / curve.y * PI) * 1.5)
	return 0.0


## Schräglage in Grad an dieser Stelle bei diesem Tempo. grip < 1 dämpft sie (Sandsäcke).
func tilt(way: float, speed: float, grip := 1.0) -> float:
	return clampf(bend(way) * speed * speed * DEGREES * grip, -MOST, MOST)


func in_tunnel(way: float) -> bool:
	for tunnel in tunnels:
		if way > tunnel.x and way < tunnel.y:
			return true
	return false
