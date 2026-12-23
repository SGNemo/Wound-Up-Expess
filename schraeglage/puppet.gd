extends Node3D
## Eine Figur im Waggon: die Gestalt aus dem Spiel, dazu Schräglage, Fallen, Getragenwerden, Chips
## vor dem Bauch und bei der Mannschaft ein farbiger Ring. Liest nur, was im Stand steht.

const Actor := preload("actor.gd")
const Model := preload("wagon_model.gd")
const COLORS: Array[Color] = [Color(1.0, 0.28, 0.08), Color(0.2, 0.62, 0.85), Color(0.42, 0.75, 0.28), Color(0.86, 0.34, 0.62)]
const COATS: Array[Color] = [Color(0.6, 0.2, 0.07), Color(0.08, 0.26, 0.42), Color(0.17, 0.34, 0.12), Color(0.42, 0.12, 0.28)]
const GUESTS: Array[StringName] = [&"crow", &"goat", &"owl", &"barkeeper", &"crow"]

var figure: Figure
var kind := 0
var target := Vector3.ZERO
var state := 0
var _heading := 0.0
var _down := 0.0
var _side := 1.0
var _load := 0
var _item := 0
var _pivot := Node3D.new()
var _stack: Array[MeshInstance3D] = []
var _held: MeshInstance3D
var _held_item := 0
var _name: Label3D
var _bubble: Label3D
var _spin := 0.0


func _init(new_kind: int, title := "") -> void:
	kind = new_kind
	add_child(_pivot)
	var role := kind / 10
	var look := kind % 10
	var type := &"badger"
	match role:
		Actor.Role.CREW: type = _crew_body(look)
		Actor.Role.GUEST: type = GUESTS[look % GUESTS.size()]
		Actor.Role.FOX: type = &"fox"
		Actor.Role.BRAWLER: type = &"pig"
	figure = Figure.new(type)
	figure.still = role != Actor.Role.GUEST and role != Actor.Role.KURT
	_pivot.add_child(figure)
	if role == Actor.Role.CREW:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.36
		ring.outer_radius = 0.44
		ring.rings = 32
		ring.ring_segments = 4
		var disc := MeshInstance3D.new()
		disc.mesh = ring
		disc.material_override = Shapes.glowing(COLORS[look % 4], 0.7)
		disc.scale.y = 0.2
		disc.position.y = 0.02
		disc.layers = Patina.INSIDE_LAYER
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
		_name = _sign(26, COLORS[look % 4].lightened(0.35))
		_name.text = title
		_name.position.y = 2.25
	elif role == Actor.Role.GUEST:
		_bubble = _sign(40, Color(1.0, 0.82, 0.5))
		_bubble.position.y = 2.35


## Heizer in vier Farben. Alles andere ist der Heizer aus dem Spiel.
static func _crew_body(look: int) -> StringName:
	var type := StringName("crew_%d" % (look % 4))
	if not Figures._ready_made.has(type):
		var rig := Figures.Rig.new()
		var coat := COATS[look % 4]
		Figures._person(rig, coat, TinMesh.Finish.CLOTH, coat.lightened(0.35), 1.04)
		Figures._dress_stoker(rig)
		Figures._put_hat(rig, Figures.Hat.STOKER, coat.darkened(0.15), -5.0)
		Figures._put_props(rig, Figures.Smoke.CIGARETTE, Figures.Drink.OIL_CAN)
		Figures._put_mask(rig, &"gas")
		Figures._ready_made[type] = rig.finish()
	return type


func _sign(size: int, color: Color) -> Label3D:
	var sign := Label3D.new()
	sign.font = Hud.TEXT_FONT
	sign.font_size = size * 2
	sign.pixel_size = 0.004
	sign.outline_size = 18
	sign.outline_modulate = Color(0.04, 0.02, 0.01, 0.9)
	sign.modulate = color
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true
	sign.render_priority = 3
	sign.outline_render_priority = 2
	add_child(sign)
	return sign


func read(list: PackedFloat32Array, at: int, fresh: bool) -> void:
	target = Vector3(list[at + 2], list[at + 3], list[at + 4])
	_heading = list[at + 5]
	_down = list[at + 6]
	_side = list[at + 7]
	_load = int(list[at + 8])
	_item = int(list[at + 9])
	state = int(list[at + 11])
	if fresh:
		position = target
		figure.heading = rad_to_deg(_heading)
		figure.settle()


func rename(title: String) -> void:
	if _name != null:
		_name.text = title


func thirst(value: bool) -> void:
	if _bubble != null:
		_bubble.text = "Durst!" if value else ""


## pull = wie schnell die Figur dem Stand folgt, beim Gastgeber sofort.
func advance(delta: float, tilt: float, pull: float) -> void:
	var before := position
	position = target if position.distance_to(target) > 3.0 else position.lerp(target, pull)
	visible = state != Actor.State.OUT
	# Die Figur zählt ihre Schritte an ihrem eigenen Ort, darum wandert sie im Drehpunkt mit.
	var walked := position - before
	if state in [Actor.State.FLYING, Actor.State.CARRIED, Actor.State.HANGING] or _spin > 0.05:
		walked = Vector3.ZERO
	figure.position += Vector3(walked.x, 0, walked.z)
	figure.heading = rad_to_deg(_heading)
	figure.advance(delta)
	var flat := 1.0 if state == Actor.State.HANGING else _down
	_spin = lerpf(_spin, flat, 1.0 - exp(-11.0 * delta))
	var lean := deg_to_rad(tilt) * 0.85 * (1.0 - _spin)
	var angle := lean - _side * _spin * 1.45
	if state == Actor.State.HANGING:
		angle = signf(position.x) * 0.5
	elif state == Actor.State.CARRIED:
		angle = 1.45
	var basis := Basis(Vector3.BACK, angle)
	if state == Actor.State.FLYING:
		basis = Basis(Vector3.BACK, -_side * Time.get_ticks_msec() * 0.011)
	elif state == Actor.State.CARRIED:  # liegt quer über den Armen und strampelt
		basis = Basis(Vector3.RIGHT, -1.3 + 0.1 * sin(Time.get_ticks_msec() * 0.02))
	var middle := Vector3(0, 0.85 if state == Actor.State.FLYING else 0.0, 0)
	_pivot.basis = basis
	_pivot.position = middle - basis * (figure.position + middle) + Vector3(0, 0.22 * _spin if state != Actor.State.HANGING else 0.0, 0)
	_hands()
	_show_load()
	_show_item()


func _hands() -> void:
	var hold := PackedVector3Array()
	var way := figure.basis
	match state:
		Actor.State.HOLDING:
			hold = [Vector3(-0.16, 1.95, 0.1), Vector3(0.16, 1.95, 0.1)]
		Actor.State.HANGING, Actor.State.FLYING, Actor.State.CARRIED:
			hold = [Vector3(-0.3, 1.95, 0.12), Vector3(0.3, 1.95, 0.12)]
		Actor.State.CARRYING:
			hold = [Vector3(-0.3, 1.75, 0.15), Vector3(0.3, 1.75, 0.15)]
		Actor.State.DRIVING:
			hold = [Vector3(-0.2, 1.1, 0.45), Vector3(0.2, 1.15, 0.45)]
		_:
			if _load > 0:
				hold = [Vector3(-0.2, 0.95, 0.3), Vector3(0.2, 0.95, 0.3)]
			elif _item > 0:
				hold = [Vector3(-0.12, 1.0, 0.36), Vector3(0.14, 1.0, 0.36)]
	for side in 2:
		if hold.is_empty():
			figure.release(side)
		else:
			figure.hold(side, figure.position + way * hold[side])


func _show_load() -> void:
	var shown := mini(_load, 40)
	while _stack.size() < shown:
		var i := _stack.size()
		var chip := TinMesh.place_mesh(figure, _chip_mesh(i % 3), Vector3([-0.16, 0.16][i % 2], 0.86 + i / 2 * 0.062, 0.34 + 0.012 * (i % 3)))
		_stack.append(chip)
	for i in _stack.size():
		_stack[i].visible = i < shown


static var _chip_meshes: Array[Mesh] = []


static func _chip_mesh(which: int) -> Mesh:
	if _chip_meshes.is_empty():
		for color: Color in [Color(0.75, 0.16, 0.08), Color(0.12, 0.42, 0.4), Color(0.85, 0.52, 0.12)]:
			_chip_meshes.append(Model.chip(color).mesh())
	return _chip_meshes[which % 3]


func _show_item() -> void:
	if _held_item == _item:
		return
	_held_item = _item
	if _held != null:
		_held.queue_free()
		_held = null
	if _item == Actor.Item.BUCKET:
		_held = Model.bucket().build(figure, Vector3(0, 0.62, 0.4))
	elif _item == Actor.Item.BOTTLE:
		_held = Model.bottle(1).build(figure, Vector3(0, 1.12, 0.4))
