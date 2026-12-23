class_name Helper
extends Folk
## Aufziehfigur. Sie sieht zu, wie jemand die Kassen leert, und macht den Rundgang danach selbst.

enum Mode { IDLE, WATCH, WORK }

var demo: Demo
var home := Vector3.ZERO
var mode := Mode.IDLE
var teacher: Player
var purse := 0
var tour: Array[Dictionary] = []  ## Punkte: {"at": Vector3, "body": Object oder null}
var next := 0
var rounds := 0

var _gap := 0.0
var _key := Node3D.new()
var _sack: MeshInstance3D
var _label: Label3D


func _init() -> void:
	super(Color(0.85, 0.6, 0.25), &"kappe")
	pace = 3.6
	var brass := Kit.paint(Color(1.0, 0.75, 0.35), 0.25, 0.8)
	_key.position = Vector3(0, 0.95, -0.35)
	add_child(_key)
	Kit.tube(_key, 0.03, 0.3, Vector3(0, 0, -0.05), brass, Vector3(90, 0, 0))
	for side: float in [-0.13, 0.13]:
		Kit.ring(_key, 0.07, 0.13, Vector3(side, 0, -0.2), brass, Vector3(90, 0, 0))
	_sack = Kit.ball(self, 0.3, Vector3(0, 1.0, 0.45), Kit.paint(Color(0.6, 0.45, 0.3), 0.9), Vector3(1, 0.9, 0.8))
	_sack.visible = false
	_label = Kit.sign(self, "", Vector3(0, 2.15, 0), 0.2, Color(1, 0.85, 0.5))
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 2  # ansprechbar, steht aber niemandem im Weg
	var shape := CollisionShape3D.new()
	var form := CapsuleShape3D.new()
	form.radius = 0.4
	form.height = 1.7
	shape.shape = form
	shape.position.y = 0.85
	body.add_child(shape)
	add_child(body)
	Kit.usable(body, func() -> String: return ["ihr etwas vormachen", "abbrechen", "neu anlernen"][mode], func(by: Player) -> void: talk(by))


func talk(by: Player) -> void:
	Kit.noise(demo, "winding")
	if mode == Mode.WATCH:
		mode = Mode.IDLE
		return
	mode = Mode.WATCH
	teacher = by
	tour.clear()
	path.clear()
	next = 0
	demo.say("Sie sieht dir zu. Leer die Kassen und bring das Geld zum Tresor.", 5.0)


## Meldung der Demo: Der Spieler hat etwas benutzt.
func saw(what: Object, last: bool) -> void:
	if mode != Mode.WATCH:
		return
	tour.append({"at": teacher.position * Vector3(1, 0, 1), "body": what})
	if last:
		mode = Mode.WORK
		next = 0
		Kit.noise(demo, "winding", 2.0, 1.3)
		demo.say("Hab's kapiert! Ab jetzt läuft die Runde von allein.", 4.0)


func advance(delta: float) -> void:
	_key.rotation.z += delta * (7.0 if mode == Mode.WORK else 0.0)
	_sack.visible = purse > 0
	_sack.scale = Vector3.ONE * clampf(0.5 + purse / 120.0, 0.5, 1.4) * Vector3(1, 0.9, 0.8)
	_label.text = ["Aufziehfigur", "schaut zu …", ""][mode]
	match mode:
		Mode.IDLE:
			walk(delta)
		Mode.WATCH:
			_gap -= delta
			if _gap <= 0.0 and teacher.seat == null:
				_gap = 0.25
				var at := teacher.position * Vector3(1, 0, 1)
				if tour.is_empty() or tour[-1]["at"].distance_to(at) > 0.6:
					tour.append({"at": at, "body": null})
			# Läuft mit etwas Abstand hinterher
			if position.distance_to(teacher.position) > 3.0:
				path = [teacher.position * Vector3(1, 0, 1)]
			else:
				path.clear()
				face(teacher.position)
			walk(delta)
		Mode.WORK:
			if walk(delta) or tour.is_empty():
				return
			if next > 0:
				var done: Dictionary = tour[next - 1]
				if done["body"] != null and is_instance_valid(done["body"]):
					demo.call(&"work", done["body"], self)
			if next >= tour.size():
				next = 0
				rounds += 1
			path = [tour[next]["at"]]
			next += 1
