class_name Folk
extends Node3D
## Kleiner Knubbel, der herumwackelt. Läuft eine Liste von Punkten ab.

var path: Array[Vector3] = []
var pace := 2.0
var arms_up := false
var tint: Color
var hat: StringName
var data := {}

var _skull := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _body := Node3D.new()
var _beat := randf() * 6.0


func _init(color: Color, hat_worn := &"") -> void:
	tint = color
	hat = hat_worn
	add_child(_body)
	_body.add_child(_skull)
	_skull.position.y = 1.2
	var cloth := Kit.paint(color, 0.85)
	var flesh := Kit.paint([Color(0.95, 0.76, 0.6), Color(0.72, 0.5, 0.36), Color(0.45, 0.3, 0.22), Color(0.98, 0.84, 0.72)][randi() % 4], 0.7)
	var dark := Kit.paint(Color(0.07, 0.07, 0.09), 0.5)
	var trunk := CapsuleMesh.new()
	trunk.radius = 0.27
	trunk.height = 0.95
	Kit.show(_body, trunk, Vector3(0, 0.8, 0), cloth)
	Kit.ball(_skull, 0.27, Vector3(0, 0.20, 0), flesh, Vector3(1, 1.05, 1))
	Kit.ball(_skull, 0.06, Vector3(0, 0.16, 0.27), flesh)
	for side: float in [-1.0, 1.0]:
		Kit.ball(_skull, 0.075, Vector3(side * 0.1, 0.26, 0.21), Kit.paint(Color.WHITE, 0.3))
		Kit.ball(_skull, 0.038, Vector3(side * 0.09, 0.26, 0.275), dark)
		var limb := CapsuleMesh.new()
		limb.radius = 0.08
		limb.height = 0.5
		for part in 2:
			var joint := Node3D.new()
			joint.position = Vector3(side * (0.31 if part == 0 else 0.13), 1.08 if part == 0 else 0.42, 0)
			_body.add_child(joint)
			Kit.show(joint, limb, Vector3(0, -0.2, 0), cloth if part == 0 else dark)
			(_arms if part == 0 else _legs).append(joint)
	match hat:
		&"kappe":
			Kit.tube(_skull, 0.27, 0.13, Vector3(0, 0.42, 0), cloth, Vector3.ZERO, 0.24)
			Kit.box(_skull, Vector3(0.34, 0.03, 0.22), Vector3(0, 0.37, 0.27), dark)
		&"zylinder":
			Kit.tube(_skull, 0.36, 0.03, Vector3(0, 0.40, 0), dark)
			Kit.tube(_skull, 0.22, 0.34, Vector3(0, 0.57, 0), dark)
		&"muetze":
			Kit.ball(_skull, 0.28, Vector3(0, 0.32, -0.02), Kit.paint(color.lightened(0.3), 0.9), Vector3(1, 0.75, 1))
			Kit.ball(_skull, 0.07, Vector3(0, 0.56, 0), Kit.paint(Color.WHITE, 0.9))
		&"tolle":
			Kit.ball(_skull, 0.2, Vector3(0, 0.46, 0.06), dark, Vector3(1.1, 0.6, 1.3))


func big_head(size: float) -> void:
	_skull.scale = Vector3.ONE * size


## true, solange unterwegs.
func walk(delta: float) -> bool:
	_beat += delta * 9.0
	if path.is_empty():
		_body.position.y = absf(sin(_beat * 0.35)) * 0.02
		for i in 2:
			_legs[i].rotation.x = 0.0
			_arms[i].rotation.x = lerp_angle(_arms[i].rotation.x, -2.8 if arms_up else sin(_beat * 0.3 + i) * 0.12, delta * 8.0)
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
		_arms[i].rotation.x = -2.8 if arms_up else -sin(_beat + PI * i) * 0.7
	return true


## Beine nach dem Weg bewegen, den jemand anderes vorgibt.
func stride(delta: float, moved: float) -> void:
	_beat += moved * 3.6 + delta
	var swing := clampf(moved / maxf(delta, 0.001) / 4.0, 0.0, 1.0)
	_body.position.y = absf(sin(_beat)) * 0.07 * swing
	for i in 2:
		_legs[i].rotation.x = sin(_beat + PI * i) * 0.8 * swing
		_arms[i].rotation.x = lerp_angle(_arms[i].rotation.x, -2.8 if arms_up else -sin(_beat + PI * i) * 0.7 * swing, minf(delta * 12.0, 1.0))


func face(target: Vector3) -> void:
	rotation.y = atan2(target.x - position.x, target.z - position.z)
