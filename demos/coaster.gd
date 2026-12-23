class_name Coaster
extends Node3D
## Selbst gelegte Achterbahn. Der Bauende zeigt, wohin die Schiene soll, den Bogen rechnet die Bahn.
## Die Strecke liegt als dichte Folge von Proben (Ort, oben, Krümmung) vor, der Zug läuft mit Schwerkraft darüber.

const LENGTH := 9.0  ## Bahnhof
const HEIGHT := 0.9
const STEP := 0.4
const NEAR := 5.0
const FAR := 15.0
const LOOP := 4.0
const GRAVITY := 9.8
const LAUNCH := [8.0, 13.0, 19.0, 26.0, 33.0]
const CARS := 3
const GAP := 2.3
const PARKED := 8.2

signal changed

var demo: Demo
var bulbs: Material  ## Lämpchen entlang der Schiene, leuchten mit dem Strom
var spots: Array[Vector3] = []
var ups: Array[Vector3] = []
var fixed: Array[bool] = []  ## „oben“ steht fest (Looping)
var bends: Array[Vector3] = []
var recipe: Array = []  ## Ziele der Stücke, null ist ein Looping; daraus baut jeder Mitspieler dieselbe Bahn
var pieces: Array[Dictionary] = []  ## je Stück: erste Probe, Kosten, Netz
var closed := false
var loops := 0
var height := 3.0

var head := PARKED
var speed := 0.0
var running := false
var level := 1
var laps := 0
var top_speed := 0.0
var thrill := 0.0
var facts := ""
var cars: Array[Node3D] = []
var seats: Array[Node3D] = []

var builder: Player
var aim := Vector3.ZERO
var closing := false

var _ghost := MeshInstance3D.new()
var _steel: StandardMaterial3D
var _wood: StandardMaterial3D
var _ghost_look: StandardMaterial3D
var _plan: Array = []
var _brake := false


func _init(lights: Material) -> void:
	bulbs = lights
	_steel = Kit.paint(Color(0.95, 0.25, 0.3), 0.35, 0.2, 0.12)
	_wood = Kit.skin("dielen", Color(0.75, 0.55, 0.45), 1.0)
	_ghost_look = Kit.paint(Color(0.5, 1.0, 0.7, 0.5), 0.5, 0.0, 0.8)
	add_child(_ghost)
	_ghost.material_override = _ghost_look
	_station()
	for i in CARS:
		_car(i)
	_straight()
	_place_cars()


func _straight() -> void:
	for i in int(LENGTH / STEP) + 1:
		spots.append(Vector3(0, HEIGHT, LENGTH / 2.0 - i * STEP))
		ups.append(Vector3.UP)
		fixed.append(true)
	_measure(0)
	pieces.append({"from": 0, "cost": 0, "mesh": _lay(0, spots.size() - 1)})


func _station() -> void:
	for side: float in [-1.0, 1.0]:
		Kit.block(self, Vector3(2.2, 0.7, LENGTH), Vector3(side * 2.0, 0.35, 0), _wood)
		for z: float in [-3.8, 0.0, 3.8]:
			Kit.box(self, Vector3(0.16, 3.4, 0.16), Vector3(side * 2.8, 1.9, z), _wood)
	for i in 9:
		Kit.box(self, Vector3(7.0, 0.08, 1.02), Vector3(0, 3.65, -4.1 + i * 1.02), Kit.paint(Color(0.85, 0.2, 0.3) if i % 2 == 0 else Color(0.95, 0.9, 0.8), 0.8))


func _car(which: int) -> void:
	var car := Node3D.new()
	add_child(car)
	cars.append(car)
	var paint := Kit.paint([Color(0.95, 0.75, 0.2), Color(0.25, 0.6, 0.9), Color(0.5, 0.85, 0.4)][which], 0.3, 0.3)
	var dark := Kit.paint(Color(0.1, 0.1, 0.12), 0.5, 0.4)
	Kit.box(car, Vector3(1.25, 0.16, 1.9), Vector3(0, 0.25, 0), dark)
	for side: float in [-1.0, 1.0]:
		Kit.box(car, Vector3(0.1, 0.45, 1.9), Vector3(side * 0.6, 0.5, 0), paint)
		for z: float in [-0.65, 0.65]:
			Kit.tube(car, 0.13, 0.12, Vector3(side * 0.45, 0.13, z), dark, Vector3(0, 0, 90))
	Kit.box(car, Vector3(1.25, 0.95, 0.12), Vector3(0, 0.75, -0.85), paint)
	Kit.box(car, Vector3(1.2, 0.26, 0.36), Vector3(0, 0.36, 0.9), paint, Vector3(-25, 0, 0))
	if which == 0:
		Kit.ball(car, 0.16, Vector3(0, 0.5, 1.08), Kit.paint(Color(1, 0.9, 0.6), 0.3, 0.0, 4.0))
		Kit.spot(car, Vector3(0, 0.6, 1.2), Vector3(0, -0.4, 8), Color(1.0, 0.92, 0.75), 6.0, 22.0, 32.0)
	for side: float in [0.32, -0.32]:
		var seat := Node3D.new()
		seat.position = Vector3(side, 0.05, -0.25)
		car.add_child(seat)
		seats.append(seat)


## ---- Strecke ----

func total() -> float:
	return (spots.size() - 1) * STEP


func _end_dir() -> Vector3:
	return (spots[-1] - spots[-2]).normalized()


func _entry() -> Vector3:
	return Vector3(0, HEIGHT, LENGTH / 2.0)


## Bogen vom Ende zum Ziel, gleichmäßig in Schritten von STEP. Leer, wenn es nicht passt.
func _curve(target: Vector3, end_dir := Vector3.ZERO) -> Array[Vector3]:
	var from := spots[-1]
	var start := (_end_dir() * Vector3(1, 0, 1)).normalized()
	var chord := (target - from) * Vector3(1, 0, 1)
	var far := chord.length()
	var way := chord / maxf(far, 0.01)
	var finish := end_dir
	if finish == Vector3.ZERO:
		finish = (way * 2.0 * way.dot(start) - start).normalized()
	var in_angle := minf(start.angle_to(way), 1.7)
	var out_angle := minf(way.angle_to(finish), 1.7)
	var pull_in := start * far / pow(cos(in_angle / 2.0), 2.0)
	var pull_out := finish * far / pow(cos(out_angle / 2.0), 2.0)
	var fine: Array[Vector3] = []
	var a := from * Vector3(1, 0, 1)
	var b := target * Vector3(1, 0, 1)
	for i in 161:
		var t := i / 160.0
		var t2 := t * t
		var t3 := t2 * t
		var spot := a * (2 * t3 - 3 * t2 + 1) + pull_in * (t3 - 2 * t2 + t) + b * (3 * t2 - 2 * t3) + pull_out * (t3 - t2)
		spot.y = lerpf(from.y, target.y, t * t * t * (t * (t * 6.0 - 15.0) + 10.0))
		fine.append(spot)
	return _even(fine)


## Gleiche Abstände. Der Rest am Ende wird verteilt, darum sind die Schritte nur fast STEP lang.
func _even(fine: Array[Vector3]) -> Array[Vector3]:
	var sum := 0.0
	for i in fine.size() - 1:
		sum += fine[i].distance_to(fine[i + 1])
	var count := maxi(2, roundi(sum / STEP))
	var step := sum / count
	var out: Array[Vector3] = []
	var gone := 0.0
	var next := step
	for i in fine.size() - 1:
		var piece := fine[i].distance_to(fine[i + 1])
		while next <= gone + piece + 0.0001 and out.size() < count:
			out.append(fine[i].lerp(fine[i + 1], clampf((next - gone) / maxf(piece, 0.0001), 0.0, 1.0)))
			next += step
		gone += piece
	while out.size() < count:
		out.append(fine[-1])
	return out


## Holt ein Ziel in den erlaubten Bereich: nicht zu nah, nicht zu weit, nicht zu scharf, nicht zu steil.
func fit(target: Vector3) -> Vector3:
	var from := spots[-1]
	var start := (_end_dir() * Vector3(1, 0, 1)).normalized()
	var chord := (target - from) * Vector3(1, 0, 1)
	if chord.length() < 0.1:
		chord = start
	var angle := clampf(start.signed_angle_to(chord.normalized(), Vector3.UP), -1.0, 1.0)
	var far := clampf(chord.length(), NEAR, FAR)
	var out := from + start.rotated(Vector3.UP, angle) * far
	var rise := far * 0.85
	out.y = clampf(target.y, maxf(0.7, from.y - rise), minf(16.0, from.y + rise))
	return out


func _can_close() -> bool:
	var gap := (_entry() - spots[-1]) * Vector3(1, 0, 1)
	var start := (_end_dir() * Vector3(1, 0, 1)).normalized()
	return pieces.size() > 2 and gap.length() > 4.0 and gap.length() < 22.0 and gap.normalized().dot(start) > 0.1 and gap.normalized().z < -0.1 \
		and absf(_entry().y - spots[-1].y) < gap.length() * 0.9


func plan(target: Vector3) -> void:
	closing = _can_close() and (target * Vector3(1, 0, 1)).distance_to(_entry() * Vector3(1, 0, 1)) < 3.5
	aim = _entry() if closing else fit(target)
	_plan = _curve(aim, Vector3(0, 0, -1) if closing else Vector3.ZERO)


func price() -> int:
	return ceili(_plan.size() * STEP)


func place() -> bool:
	if demo.elsewhere(&"schiene", aim):
		return false
	if closed or _plan.is_empty():
		return false
	if demo.money < price():
		demo.say("Die Schiene kostet %d €" % price())
		return false
	demo.spend(price())
	closed = closing
	recipe.append(aim)
	_add(_plan, [], price())
	if closing:
		_rate()
		demo.say("Runde geschlossen! Nervenkitzel %.1f" % thrill, 4.0)
		Kit.noise(demo, "swell_big")
		stop_building()
	_plan = []
	changed.emit()
	return true


func looping() -> bool:
	if demo.elsewhere(&"looping"):
		return false
	var cost := 45
	if closed or demo.money < cost:
		demo.say("Ein Looping kostet %d €" % cost)
		return false
	var from := spots[-1]
	var way := (_end_dir() * Vector3(1, 0, 1)).normalized()
	var side := way.cross(Vector3.UP)
	var middle := from + Vector3.UP * LOOP
	var fine: Array[Vector3] = []
	for i in 121:
		var share := i / 120.0
		fine.append(from + way * sin(share * TAU) * LOOP + Vector3.UP * (1.0 - cos(share * TAU)) * LOOP + side * 2.2 * smoothstep(0.0, 1.0, share))
	var line := _even(fine)
	var above: Array[Vector3] = []
	for i in line.size():
		var share := float(i + 1) / line.size()
		above.append((middle + side * 2.2 * smoothstep(0.0, 1.0, share) - line[i]).normalized())
	demo.spend(cost)
	recipe.append(null)
	_add(line, above, cost)
	pieces[-1]["loop"] = true
	loops += 1
	changed.emit()
	return true


func _add(line: Array, above: Array, cost: int) -> void:
	var from := spots.size() - 1
	for i in line.size():
		spots.append(line[i])
		ups.append(above[i] if not above.is_empty() else Vector3.UP)
		fixed.append(not above.is_empty())
	pieces.append({"from": from, "cost": cost, "mesh": null})
	_measure(maxi(0, from - 12))
	for i in range(maxi(0, pieces.size() - 2), pieces.size()):
		if pieces[i]["mesh"] != null:
			pieces[i]["mesh"].queue_free()
		pieces[i]["mesh"] = _lay(pieces[i]["from"], spots.size() - 1 if i == pieces.size() - 1 else pieces[i + 1]["from"])
	Kit.noise(demo, "hammer", -4.0, 1.2)


func undo() -> void:
	if pieces.size() < 2 or demo.elsewhere(&"zurueck"):
		return
	recipe.pop_back()
	var last: Dictionary = pieces.pop_back()
	demo.money += last["cost"]
	if last.has("loop"):
		loops -= 1
	last["mesh"].queue_free()
	for list: Array in [spots, ups, fixed, bends]:
		list.resize(last["from"] + 1)
	closed = false
	running = false
	_empty()
	head = PARKED
	speed = 0.0
	_place_cars()
	Kit.noise(demo, "scrap", -6.0)
	changed.emit()


func _empty() -> void:
	demo.clear_seats(seats)


## Krümmung und Schräglage ab einer Probe.
func _measure(from: int) -> void:
	bends.resize(spots.size())
	var count := spots.size()
	for i in range(from, count):
		var a := spots[maxi(i - 2, 0)]
		var b := spots[i]
		var c := spots[mini(i + 2, count - 1)]
		var one := (b - a).normalized() if i > 0 else (c - b).normalized()
		var two := (c - b).normalized() if i < count - 1 else one
		bends[i] = (two - one) / maxf((c - a).length() / 2.0, 0.1)
	for i in range(from, count):
		if fixed[i]:
			continue
		var way := (spots[mini(i + 1, count - 1)] - spots[maxi(i - 1, 0)]).normalized()
		var left := Vector3.UP.cross(way).normalized()
		var bend := 0.0
		var sum := 0
		for near in range(maxi(i - 7, 0), mini(i + 8, count)):
			bend += bends[near].dot(left)
			sum += 1
		ups[i] = (Vector3.UP + left * clampf(bend / sum * 9.0, -1.1, 1.1) * _freedom(i)).normalized()


## 0 neben Bahnhof und Looping, 1 ab gut 3 Metern Abstand. So kippt nichts ruckartig.
func _freedom(which: int) -> float:
	var free := 9
	for off in range(1, 9):
		if fixed[maxi(which - off, 0)] or which + off >= spots.size() and closed or which + off < spots.size() and fixed[which + off]:
			free = off
			break
	return smoothstep(0.0, 9.0, free)


func at(where: float) -> Transform3D:
	var length := total()
	if closed:
		where = fposmod(where, length)
	where = clampf(where, 0.0, length - 0.01)
	var which := int(where / STEP)
	var share := where / STEP - which
	var next := mini(which + 1, spots.size() - 1)
	var before := maxi(which - 1, 0)
	var after := mini(which + 2, spots.size() - 1)
	var way := (spots[next] - spots[before]).normalized().slerp((spots[after] - spots[which]).normalized(), share)
	var up := ups[which].lerp(ups[next], share)
	var side := up.cross(way).normalized()
	return Transform3D(Basis(side, way.cross(side), way), spots[which].lerp(spots[next], share))


func _lay(from: int, to: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	add_child(node)
	node.mesh = _rails(spots.slice(from, to + 1), ups.slice(from, to + 1))
	node.set_surface_override_material(0, _steel)
	node.set_surface_override_material(1, bulbs)
	var next := ceili(from / 9.0) * 9
	for i in range(next, to, 9):  # Stützen
		if i * STEP < LENGTH or ups[i].y < 0.35:
			continue
		var top := spots[i].y - 0.3
		if top > 0.3 and not _crossed(i):
			Kit.tube(node, 0.1, top, Vector3(spots[i].x, top / 2.0, spots[i].z), _wood)
			Kit.box(node, Vector3(0.5, 0.12, 0.5), Vector3(spots[i].x, 0.06, spots[i].z), _wood)
	return node


## Keine Stütze durch eine Schiene darunter.
func _crossed(which: int) -> bool:
	for i in spots.size():
		if absi(i - which) > 12 and spots[i].y < spots[which].y and (spots[i] - spots[which]).length_squared() < 400.0:
			if ((spots[i] - spots[which]) * Vector3(1, 0, 1)).length() < 1.4:
				return true
	return false


func _rails(line: Array, above: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frames: Array[Transform3D] = []
	for i in line.size():
		var way: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := (above[i] as Vector3).cross(way).normalized()
		frames.append(Transform3D(Basis(side, way.cross(side), way), line[i]))
	for rail: Array in [[-0.45, 0.0, 0.07], [0.45, 0.0, 0.07], [0.0, -0.28, 0.11]]:
		for i in frames.size() - 1:
			for corner in 6:
				var a := corner * TAU / 6.0
				var b := (corner + 1) * TAU / 6.0
				var quad: Array[Vector3] = []
				var out: Array[Vector3] = []
				for spot: Array in [[i, a], [i, b], [i + 1, b], [i + 1, a]]:
					var round_off := Vector3(cos(spot[1]), sin(spot[1]), 0)
					quad.append(frames[spot[0]] * (Vector3(rail[0], rail[1], 0) + round_off * rail[2]))
					out.append(frames[spot[0]].basis * round_off)
				for corner_of: int in [0, 2, 1, 0, 3, 2]:
					tool.set_normal(out[corner_of])
					tool.add_vertex(quad[corner_of])
	tool.index()  # sonst verwirft append_from alles ohne Verweise
	var tie := BoxMesh.new()
	tie.size = Vector3(0.95, 0.06, 0.1)
	var strut := BoxMesh.new()
	strut.size = Vector3(0.08, 0.3, 0.08)
	for i in range(0, frames.size(), 2):
		tool.append_from(tie, 0, frames[i] * Transform3D(Basis(), Vector3(0, -0.07, 0)))
		tool.append_from(strut, 0, frames[i] * Transform3D(Basis(), Vector3(0, -0.2, 0)))
	var mesh := tool.commit()
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.14
	ball.radial_segments = 8
	ball.rings = 4
	var lights := SurfaceTool.new()
	lights.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, frames.size(), 4):
		for side: float in [-0.62, 0.62]:
			lights.append_from(ball, 0, frames[i] * Transform3D(Basis(), Vector3(side, -0.02, 0)))
	return lights.commit(mesh)


## Baut nach, was der Gastgeber gebaut hat.
func follow(goal: Array) -> void:
	var same := 0
	while same < mini(goal.size(), recipe.size()) and is_same(goal[same], recipe[same]):
		same += 1
	while recipe.size() > same:
		undo()
	for i in range(same, goal.size()):
		if goal[i] == null:
			looping()
		else:
			plan(goal[i])
			place()
		if recipe.size() <= i:
			return


## ---- Bauen aus der Ich-Perspektive ----

func start_building(by: Player) -> void:
	builder = by
	by.tool = self
	height = maxf(1.0, roundf(spots[-1].y) + 1.0)


func stop_building() -> void:
	if builder != null:
		builder.tool = null
	builder = null
	_ghost.visible = false


func hint() -> String:
	if closed:
		return "Runde steht.   Rechtsklick letztes Stück weg   Esc fertig"
	return "Linksklick Schiene (%d €)%s   Mausrad Höhe %d m   R Looping (45 €)   Rechtsklick zurück   Esc fertig" % [price(), "  RUNDE SCHLIESSEN" if closing else "", int(height)]


## true, wenn die Taste hierher gehörte.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				place()
			MOUSE_BUTTON_RIGHT:
				undo()
			MOUSE_BUTTON_WHEEL_UP:
				height = minf(height + 1.0, 16.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				height = maxf(height - 1.0, 1.0)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R:
				looping()
				return true
			KEY_E:
				stop_building()
				return true
	return false


func _aim_from(view: Transform3D) -> void:
	var ahead := -view.basis.z
	var spot := view.origin + ahead * 16.0
	if ahead.y < -0.03:
		spot = view.origin + ahead * minf(view.origin.y / -ahead.y, 45.0)
	spot = to_local(spot)
	spot.y = height
	plan(spot)


## ---- Fahrt ----

func _physics_process(_delta: float) -> void:
	if builder == null:
		return
	if closed:
		_ghost.visible = false
		return
	_aim_from(builder.camera.global_transform)
	if _plan.size() > 1:
		var above: Array = []
		above.resize(_plan.size())
		above.fill(Vector3.UP)
		_ghost.mesh = _rails(_plan, above)
		_ghost.visible = true
		_ghost_look.albedo_color = Color(1.0, 0.85, 0.3, 0.6) if closing else (Color(0.5, 1.0, 0.7, 0.5) if demo.money >= price() else Color(1.0, 0.3, 0.2, 0.5))


func go() -> void:
	if closed and not running:
		running = true
		_brake = false
		speed = LAUNCH[level - 1]
		Kit.noise(self, "steam_burst", 0.0, 0.8)


## Bewegt den Zug. true, wenn er gerade wieder im Bahnhof steht.
func drive(delta: float) -> bool:
	if not running:
		return false
	var length := total()
	speed = _next_speed(head, speed, delta)
	var goal := length + PARKED
	if head > length - 3.0:
		_brake = true
	if _brake:
		speed = minf(speed, sqrt(maxf(goal - head, 0.0) * 2.0 * 22.0) + 0.35)
	head += speed * delta
	top_speed = maxf(top_speed, speed)
	if head >= goal - 0.05:
		head = PARKED
		speed = 0.0
		running = false
		_brake = false
		laps += 1
		_place_cars()
		return true
	_place_cars()
	return false


func _next_speed(where: float, now: float, delta: float) -> float:
	var slope := at(where - GAP).basis.z.y
	now += (-GRAVITY * slope - 0.012 * now - 0.0012 * now * now) * delta
	return clampf(now, 6.0 if slope > 0.05 else 2.5, 34.0)  # Kettenlift: Bergauf bleibt sie nie hängen


func _place_cars() -> void:
	for i in cars.size():
		var where := head - i * GAP
		cars[i].transform = at(where if closed else maxf(where, 0.0))


## Was die Fahrgäste spüren, in g: x zur Seite, y nach unten in den Sitz (unter 0 hebt es sie heraus).
func felt(where: float, now: float) -> Vector2:
	var frame := at(where)
	var which := clampi(int(fposmod(where, total()) / STEP), 0, bends.size() - 1)
	var push := bends[which] * now * now + Vector3.UP * GRAVITY
	return Vector2(push.dot(frame.basis.x), push.dot(frame.basis.y)) / GRAVITY


## Fährt einmal im Kopf und bewertet.
func _rate() -> void:
	var where := PARKED
	var now: float = LAUNCH[1]
	var best := 0.0
	var air := 0.0
	var side := 0.0
	var clock := 0.0
	while where < total() and clock < 200.0:
		now = _next_speed(where, now, 1.0 / 30.0)
		where += now / 30.0
		clock += 1.0 / 30.0
		best = maxf(best, now)
		var force := felt(where - GAP, now)
		if force.y < 0.3:
			air += 1.0 / 30.0
		side += absf(force.x) / 30.0
	thrill = clampf(best / 26.0 * 4.0 + minf(air, 4.0) * 0.6 + minf(loops, 3) * 1.1 + minf(side, 12.0) * 0.12 + minf(total(), 260.0) / 130.0, 0.5, 10.0)
	facts = "%d m   %d km/h" % [int(total()), int(best * 3.6)]
