class_name Folk
extends Node3D
## Leute auf dem Platz. Laufen eine Liste von Punkten ab, sitzen, tanzen, essen, fliegen.
## Wie jemand aussieht, folgt aus Farbe und Hut, damit er auf allen Rechnern gleich aussieht.

const HATS: Array[StringName] = [&"", &"muetze", &"tolle", &"kappe", &"zylinder", &"party", &"cowboy", &"koch", &"krone", &"propeller", &"zopf", &"glatze"]
const POSES: Array[StringName] = [&"", &"sitzt", &"tanzt", &"liegt", &"isst", &"jubelt", &"angelt", &"spielt"]
const SKINS: Array[Color] = [Color(0.92, 0.72, 0.58), Color(0.7, 0.48, 0.34), Color(0.42, 0.27, 0.2), Color(0.97, 0.82, 0.7), Color(0.82, 0.6, 0.44)]
const HAIR: Array[Color] = [Color(0.12, 0.08, 0.06), Color(0.35, 0.2, 0.1), Color(0.75, 0.55, 0.25), Color(0.6, 0.22, 0.1), Color(0.6, 0.6, 0.62), Color(0.2, 0.55, 0.6)]

var path: Array[Vector3] = []
var pace := 2.0
var arms_up := false
var pose := &""
var tint: Color
var hat: StringName
var data := {}

var _skull := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _body := Node3D.new()
var _hat: Node3D
var _mess: Node3D
var _speech: Label3D
var _speech_for := 0.0
var _beat := randf() * 6.0
var _mix := RandomNumberGenerator.new()
var _hair: Color


func _init(color: Color, hat_worn := &"") -> void:
	tint = Color.from_hsv(int(color.h * 255.0) / 255.0, int(color.s * 255.0) / 255.0, int(color.v * 255.0) / 255.0)
	_mix.seed = hash([int(color.h * 255.0), int(color.s * 255.0), int(color.v * 255.0)])
	add_child(_body)
	_body.add_child(_skull)
	_skull.position.y = 1.2
	var cloth := Kit.paint(tint)
	var flesh := Kit.paint(SKINS[_mix.randi() % SKINS.size()])
	var dark := Kit.paint(Color(0.05, 0.05, 0.06))
	var pants := Kit.paint(Color.from_hsv(_mix.randf(), 0.35, _mix.randf_range(0.12, 0.4)))
	var trim := Kit.paint(Color.from_hsv(fposmod(tint.h + _mix.randf_range(0.3, 0.7), 1.0), 0.55, 0.8))
	_hair = HAIR[_mix.randi() % HAIR.size()]
	var hair := Kit.paint(_hair)
	var round_ := _mix.randf_range(0.9, 1.22)
	# Rumpf: Jacke mit Saum, Kragen, Knöpfen oder Streifen
	_ball(_body, 0.29, Vector3(0, 0.72, 0.01), cloth, Vector3(round_, 1.0, round_ * 0.95))
	_tube(_body, 0.27 * round_, 0.4, Vector3(0, 0.88, 0), cloth, 0.2)
	_tube(_body, 0.3 * round_, 0.07, Vector3(0, 0.56, 0), trim, 0.29 * round_)
	_ball(_body, 0.24, Vector3(0, 0.5, 0), pants, Vector3(round_, 0.6, 0.95))
	match _mix.randi() % 4:
		0:
			for i in 3:
				_ball(_body, 0.03, Vector3(0, 0.98 - i * 0.14, 0.24 * round_ + i * 0.022), trim)
		1:
			for y: float in [0.74, 0.88]:
				_tube(_body, 0.305 * round_ - (y - 0.7) * 0.25, 0.055, Vector3(0, y, 0.005), trim)
		2:  # Schal
			_tube(_body, 0.2, 0.11, Vector3(0, 1.11, 0), trim, 0.17)
			_box(_body, Vector3(0.11, 0.34, 0.05), Vector3(0.1, 0.94, 0.24), trim, Vector3(-8, 0, 8))
		3:  # Weste
			_box(_body, Vector3(0.17, 0.42, 0.04), Vector3(0, 0.86, 0.245 * round_), Kit.paint(Color(0.9, 0.87, 0.8)), Vector3(-9, 0, 0))
	# Kopf
	_ball(_skull, 0.27, Vector3(0, 0.21, 0), flesh, Vector3(1, 1.06, 0.98), 20)
	_ball(_skull, 0.055 * _mix.randf_range(0.8, 1.5), Vector3(0, 0.17, 0.27), flesh)
	for side: float in [-1.0, 1.0]:
		_ball(_skull, 0.06, Vector3(side * 0.27, 0.2, 0), flesh, Vector3(0.6, 1, 0.8))
		_ball(_skull, 0.072, Vector3(side * 0.1, 0.27, 0.21), Kit.paint(Color(0.97, 0.97, 0.95)))
		_ball(_skull, 0.036, Vector3(side * 0.092, 0.27, 0.27), dark)
		_box(_skull, Vector3(0.12, 0.028, 0.03), Vector3(side * 0.1, 0.375, 0.235), hair, Vector3(0, 0, side * _mix.randf_range(-16, 14)))
	_ball(_skull, 0.06, Vector3(0, 0.055, 0.225), Kit.paint(Color(0.35, 0.08, 0.08)), Vector3(1.2, 0.45, 0.5))
	match _mix.randi() % 7:
		0:  # Vollbart
			_ball(_skull, 0.2, Vector3(0, 0.03, 0.09), hair, Vector3(1.05, 0.85, 0.85))
		1:  # Schnauzer
			for side: float in [-1.0, 1.0]:
				_ball(_skull, 0.06, Vector3(side * 0.055, 0.115, 0.25), hair, Vector3(1.3, 0.5, 0.6))
		2:  # Brille
			for side: float in [-1.0, 1.0]:
				_tube(_skull, 0.095, 0.02, Vector3(side * 0.105, 0.265, 0.275), dark, -1.0, Vector3(90, 0, 0))
				_tube(_skull, 0.078, 0.024, Vector3(side * 0.105, 0.265, 0.276), Kit.paint(Color(0.75, 0.85, 0.9)), -1.0, Vector3(90, 0, 0))
				_ball(_skull, 0.03, Vector3(side * 0.1, 0.265, 0.288), dark, Vector3(1, 1, 0.3))
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.27 * round_, 1.04, 0)
		_body.add_child(arm)
		_ball(arm, 0.095, Vector3.ZERO, cloth)
		_tube(arm, 0.075, 0.36, Vector3(side * 0.03, -0.18, 0), cloth, 0.09)
		_tube(arm, 0.08, 0.05, Vector3(side * 0.03, -0.35, 0), trim)
		_ball(arm, 0.075, Vector3(side * 0.03, -0.42, 0), flesh)
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.13, 0.46, 0)
		_body.add_child(leg)
		_tube(leg, 0.085, 0.38, Vector3(0, -0.2, 0), pants, 0.11)
		_ball(leg, 0.1, Vector3(0, -0.39, 0.05), dark, Vector3(0.95, 0.65, 1.5))
		_legs.append(leg)
	for part: Node3D in [_body, _skull] + _arms + _legs:
		Mold.tint(part)
	wear(hat_worn)


static func _ball(parent: Node3D, radius: float, at: Vector3, look: Material, squash := Vector3.ONE, detail := 12) -> void:
	Kit.ball(parent, radius, at, look, squash).mesh = Mold.sphere(detail)
	(parent.get_child(-1) as Node3D).scale = squash * radius


static func _tube(parent: Node3D, radius: float, height: float, at: Vector3, look: Material, top := -1.0, turn := Vector3.ZERO) -> void:
	var piece := Kit.tube(parent, radius, height, at, look, turn, top)
	(piece.mesh as CylinderMesh).radial_segments = 14
	(piece.mesh as CylinderMesh).rings = 1


static func _box(parent: Node3D, size: Vector3, at: Vector3, look: Material, turn := Vector3.ZERO) -> void:
	Kit.box(parent, size, at, look, turn)


## Setzt einen Hut auf.
func wear(which: StringName) -> void:
	hat = which
	if _hat != null:
		_hat.free()
	_hat = hat_model(which, tint, _hair)
	_skull.add_child(_hat)


static func hat_model(which: StringName, color: Color, hair_color := Color(0.12, 0.08, 0.06)) -> Node3D:
	var node := Node3D.new()
	var dark := Kit.paint(Color(0.07, 0.06, 0.08))
	var hair := Kit.paint(hair_color)
	if which not in [&"glatze"]:
		_ball(node, 0.283, Vector3(0, 0.25, -0.035), hair, Vector3(1.02, 0.97, 1.0), 16)
		_ball(node, 0.13, Vector3(0.1, 0.42, 0.14), hair, Vector3(1.5, 0.6, 0.9))
	match which:
		&"kappe":
			_tube(node, 0.29, 0.14, Vector3(0, 0.43, -0.01), Kit.paint(color.lightened(0.15)), 0.24)
			_ball(node, 0.24, Vector3(0, 0.49, -0.01), Kit.paint(color.lightened(0.15)), Vector3(1, 0.4, 1))
			_box(node, Vector3(0.36, 0.03, 0.24), Vector3(0, 0.385, 0.3), dark, Vector3(8, 0, 0))
		&"zylinder":
			_tube(node, 0.4, 0.03, Vector3(0, 0.42, 0), dark)
			_tube(node, 0.23, 0.38, Vector3(0, 0.61, 0), dark, 0.26)
			_tube(node, 0.24, 0.08, Vector3(0, 0.48, 0), Kit.paint(Color(0.7, 0.1, 0.12)))
		&"muetze":
			_ball(node, 0.3, Vector3(0, 0.33, -0.02), Kit.paint(color.lightened(0.3)), Vector3(1, 0.85, 1))
			_tube(node, 0.3, 0.09, Vector3(0, 0.35, -0.01), Kit.paint(color.darkened(0.2)))
			_ball(node, 0.09, Vector3(0, 0.62, -0.02), Kit.paint(Color(0.95, 0.93, 0.9)))
		&"tolle":
			_ball(node, 0.2, Vector3(0, 0.47, 0.1), hair, Vector3(1.15, 0.75, 1.35))
			_ball(node, 0.12, Vector3(0.02, 0.56, 0.22), hair, Vector3(1.2, 0.9, 1.0))
		&"zopf":
			for side: float in [-1.0, 1.0]:
				_ball(node, 0.11, Vector3(side * 0.31, 0.3, -0.06), hair)
				_ball(node, 0.09, Vector3(side * 0.37, 0.16, -0.06), hair, Vector3(0.9, 1.4, 0.9))
				_ball(node, 0.045, Vector3(side * 0.3, 0.36, -0.03), Kit.paint(Color(0.95, 0.3, 0.45)))
		&"party":
			_tube(node, 0.19, 0.46, Vector3(0.03, 0.66, 0), Kit.paint(Color(0.95, 0.25, 0.5)), 0.01, Vector3(0, 0, -6))
			_tube(node, 0.15, 0.06, Vector3(0.02, 0.6, 0), Kit.paint(Color(1.0, 0.85, 0.2)), 0.13, Vector3(0, 0, -6))
			_ball(node, 0.06, Vector3(0.055, 0.89, 0), Kit.paint(Color(1.0, 0.9, 0.4)))
		&"cowboy":
			var tan := Kit.paint(Color(0.5, 0.3, 0.15))
			_ball(node, 0.46, Vector3(0, 0.43, 0), tan, Vector3(1.0, 0.1, 0.85), 18)
			_ball(node, 0.24, Vector3(0, 0.52, 0), tan, Vector3(0.95, 0.85, 1.1))
			_tube(node, 0.245, 0.06, Vector3(0, 0.47, 0), dark)
		&"koch":
			_tube(node, 0.25, 0.2, Vector3(0, 0.5, 0), Kit.paint(Color(0.95, 0.95, 0.93)))
			for i in 6:
				_ball(node, 0.16, Vector3(cos(i * 1.05) * 0.15, 0.68, sin(i * 1.05) * 0.15), Kit.paint(Color(0.95, 0.95, 0.93)))
		&"krone":
			var gold := Kit.paint(Color(1.0, 0.75, 0.2))
			_tube(node, 0.25, 0.14, Vector3(0, 0.48, 0), gold, 0.27)
			for i in 6:
				_tube(node, 0.07, 0.16, Vector3(cos(i * 1.05) * 0.25, 0.62, sin(i * 1.05) * 0.25), gold, 0.0)
				_ball(node, 0.035, Vector3(cos(i * 1.05) * 0.25, 0.71, sin(i * 1.05) * 0.25), Kit.paint(Color(0.85, 0.1, 0.2)))
		&"propeller":
			for i in 6:
				_ball(node, 0.29, Vector3(cos(i * 1.05) * 0.012, 0.36, sin(i * 1.05) * 0.012), Kit.paint([Color(0.9, 0.2, 0.2), Color(0.95, 0.8, 0.2), Color(0.2, 0.5, 0.9)][i % 3]), Vector3(1, 0.8, 1))
			_tube(node, 0.02, 0.14, Vector3(0, 0.65, 0), dark)
			_box(node, Vector3(0.5, 0.02, 0.07), Vector3(0, 0.72, 0), Kit.paint(Color(0.95, 0.8, 0.2)), Vector3(12, 30, 0))
	Mold.tint(node)
	return node


func big_head(size: float) -> void:
	_skull.scale = Vector3.ONE * size


## Sahne im Gesicht.
func splat(on: bool) -> void:
	if on == (_mess != null):
		return
	if not on:
		_mess.queue_free()
		_mess = null
		return
	_mess = Node3D.new()
	_skull.add_child(_mess)
	var cream := Kit.paint(Color(1.0, 0.96, 0.88))
	_ball(_mess, 0.2, Vector3(0, 0.2, 0.17), cream, Vector3(1.15, 1.1, 0.7))
	for i in 7:
		_ball(_mess, 0.08, Vector3(cos(i * 0.9) * 0.2, 0.2 + sin(i * 0.9) * 0.2, 0.2), cream)
	_ball(_mess, 0.045, Vector3(0.05, 0.3, 0.3), Kit.paint(Color(0.85, 0.05, 0.1)))
	Mold.tint(_mess)


func messy() -> bool:
	return _mess != null


## Sprechblase über dem Kopf.
func speak(text: String, seconds := 2.2, color := Color(1.0, 0.93, 0.75)) -> void:
	if _speech == null:
		_speech = Kit.sign(self, "", Vector3(0, 2.15, 0), 0.24, color, Vector3.ZERO, 1.25)
		_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_speech.outline_size = 26
	_speech.text = text
	_speech.modulate = color * 1.2
	_speech_for = seconds


func _process(delta: float) -> void:
	if _speech_for > 0.0:
		_speech_for -= delta
		if _speech_for <= 0.0:
			_speech.text = ""


## true, solange unterwegs.
func walk(delta: float) -> bool:
	_beat += delta * 9.0
	if path.is_empty():
		_still(delta)
		return false
	var way := path[0] - position
	way.y = 0.0
	if way.length() < 0.12:
		path.pop_front()
		return true
	position += way.normalized() * minf(pace * delta, way.length())
	position.y = move_toward(position.y, path[0].y, delta * 2.0)
	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), delta * 9.0)
	_body.position.y = absf(sin(_beat)) * 0.07
	_body.rotation.z = sin(_beat) * 0.07
	for i in 2:
		_legs[i].rotation.x = sin(_beat + PI * i) * 0.8
		_arms[i].rotation = Vector3(-2.8 if arms_up else -sin(_beat + PI * i) * 0.7, 0, 0)
	return true


func _still(delta: float) -> void:
	var fit := minf(delta * 9.0, 1.0)
	var low := absf(sin(_beat * 0.35)) * 0.02
	var lean := Vector3.ZERO
	var legs := [0.0, 0.0]
	var arms := [sin(_beat * 0.3) * 0.12, sin(_beat * 0.3 + 1.0) * 0.12]
	var nod := sin(_beat * 0.13) * 0.25
	match pose:
		&"sitzt":
			low = -0.42
			legs = [-1.45, -1.4]
			arms = [-0.7, -0.6]
		&"tanzt":
			low = absf(sin(_beat * 0.6)) * 0.16
			lean = Vector3(0, sin(_beat * 0.3) * 0.5, sin(_beat * 0.6) * 0.16)
			legs = [sin(_beat * 0.6) * 0.5, -sin(_beat * 0.6) * 0.5]
			arms = [-2.4 + sin(_beat * 0.6) * 0.6, -2.4 - sin(_beat * 0.6) * 0.6]
		&"isst":
			arms = [-1.9 + sin(_beat * 0.8) * 0.25, 0.1]
			nod = sin(_beat * 0.8) * 0.1
		&"jubelt":
			low = absf(sin(_beat * 0.7)) * 0.1
			arms = [-2.8 + sin(_beat) * 0.2, -2.8 - sin(_beat) * 0.2]
		&"spielt":
			lean = Vector3(0.08 * sin(_beat * 0.6), 0, 0.05 * sin(_beat * 0.3))
			arms = [-1.1 + sin(_beat * 1.2) * 0.35, -1.0 + cos(_beat * 1.2) * 0.35]
	if arms_up:
		arms = [-2.8, -2.8]
	_body.position.y = lerpf(_body.position.y, low, fit)
	_body.rotation = _body.rotation.lerp(lean, fit)
	_skull.rotation.y = lerpf(_skull.rotation.y, nod, fit)
	for i in 2:
		_legs[i].rotation.x = lerp_angle(_legs[i].rotation.x, legs[i], fit)
		_arms[i].rotation = Vector3(lerp_angle(_arms[i].rotation.x, arms[i], fit), 0, 0)


## Beine nach dem Weg bewegen, den jemand anderes vorgibt.
func stride(delta: float, moved: float) -> void:
	if moved < delta * 0.4:
		_beat += delta * 9.0
		_still(delta)
		return
	_beat += moved * 3.6 + delta
	var swing := clampf(moved / maxf(delta, 0.001) / 4.0, 0.0, 1.0)
	_body.position.y = absf(sin(_beat)) * 0.07 * swing
	_body.rotation = Vector3.ZERO
	for i in 2:
		_legs[i].rotation.x = sin(_beat + PI * i) * 0.8 * swing
		_arms[i].rotation = Vector3(lerp_angle(_arms[i].rotation.x, -2.8 if arms_up else -sin(_beat + PI * i) * 0.7 * swing, minf(delta * 12.0, 1.0)), 0, 0)


func face(target: Vector3) -> void:
	rotation.y = atan2(target.x - position.x, target.z - position.z)
