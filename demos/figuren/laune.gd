class_name Laune
extends RefCounted
## Was eine Figur macht, die gerade keiner steuert: bummeln, glotzen, sich kratzen, andere umrennen.
## Schaut man ihr in die Augen, merkt sie das.

const TICKS: Dictionary[String, Array] = {
	"lulatsch": [&"nase", &"nase", &"achseln", &"strecken"],
	"kugel": [&"winken", &"bauch", &"strecken"],
	"birne": [&"hintern", &"hintern", &"bauch", &"winken"],
	"schrank": [&"kopf", &"kopf", &"achseln", &"strecken"],
}
## Lust auf: bummeln, glotzen, Tick, hinterherlaufen, umrennen
const LUST: Dictionary[String, Array] = {
	"lulatsch": [3.0, 3.0, 3.0, 0.6, 0.0],
	"kugel": [2.0, 1.0, 1.0, 2.0, 2.6],
	"birne": [2.0, 2.0, 3.0, 3.0, 0.2],
	"schrank": [2.5, 3.5, 2.0, 0.6, 0.35],
}

var me: Puppe
var rng := RandomNumberGenerator.new()
var what := &"glotzen"
var left := 1.0
var target := Vector3.ZERO
var other: Puppe
var stared := 0.0  ## so lange schaut man ihr schon in die Augen
var shy := 0.0  ## guckt verlegen weg
var fright := 0.0


func _init(who: Puppe) -> void:
	me = who
	rng.seed = hash(who.kind) + randi()
	left = rng.randf_range(0.5, 2.5)


## `eye` ist der Ort, von dem aus ein Mensch ihr ins Gesicht sieht, sonst INF.
func think(delta: float, all: Array[Puppe], eye: Vector3) -> void:
	left -= delta
	shy = maxf(shy - delta, 0.0)
	fright = maxf(fright - delta, 0.0)
	me.open = 0.0
	me.talking = 0.0
	me.wish = Vector3.ZERO
	me.reach_l = Vector3.INF
	me.reach_r = Vector3.INF
	_look(delta, eye)
	if me.state != Puppe.State.UP:
		left = minf(left, 1.2)
		if what == &"umrennen":
			what = &"glotzen"
		return
	if stared > 0.3 and shy <= 0.0 and what != &"umrennen":
		me.face_to = _toward(eye)
		return
	if left <= 0.0 or not is_instance_valid(other):
		_choose(all)
	match what:
		&"bummeln":
			_go(target, 0.85, 0.35)
			me.gaze = target + Vector3.UP * me.joints["head"].y * 0.8 + (target - me.pos).normalized() * 2.0
		&"glotzen":
			me.gaze = other.points[Puppe.HEAD]
			if absf(angle_difference(me.yaw, _toward(other.pos))) > 0.9:
				me.face_to = _toward(other.pos)
			me.talking = 1.0 if me.kind == "kugel" and other.state == Puppe.State.UP else 0.0
			if other.state == Puppe.State.DOWN:  # auslachen
				me.open = 0.55 + 0.4 * sin(left * 24.0)
		&"tick":
			me.gaze = me.pos + Basis(Vector3.UP, me.yaw) * Vector3(1.4, me.joints["head"].y + 0.5, 2.0)
		&"folgen":
			me.gaze = other.points[Puppe.HEAD]
			_go(other.pos, 1.15 if me.pos.distance_to(other.pos) > 2.0 else 0.8, me.girth() + other.girth() + 0.45)
		&"umrennen":
			me.gaze = other.points[Puppe.HEAD]
			me.open = 0.9
			_go(other.pos, 2.0, 0.0)
			if other.state != Puppe.State.UP:
				left = 0.0


func _look(delta: float, eye: Vector3) -> void:
	var up := 0.0
	var low := 0.0
	var pupil := 0.42
	var tilt := 0.0
	var turn := Vector3.ZERO
	stared = stared + delta if eye != Vector3.INF and shy <= 0.0 else maxf(stared - delta * 2.0, 0.0)
	if fright > 0.0:
		up = 0.45
		pupil = 0.22
	elif stared > 0.3 and eye != Vector3.INF:
		me.gaze = eye
		var warm := smoothstep(0.9, 2.2, stared)
		match me.kind:
			"schrank":  # erst grimmig, dann unsicher
				tilt = lerpf(-0.5, 0.35, warm)
				pupil = lerpf(0.34, 0.6, warm)
				turn = Vector3(0.05, 0, -0.16) * warm
			"kugel":
				me.open = 0.75 * warm
				low = 0.25 * warm
				pupil = 0.55
			"lulatsch":
				up = -0.12 * warm
				turn = Vector3(-0.08, 0, 0.12) * warm
			_:
				pupil = 0.42 + 0.32 * warm
				low = 0.2 * warm
				turn = Vector3(-0.05, 0, 0.30) * warm
				me.open = 0.16 * warm
		if stared > 5.5:  # hält keiner lange aus
			shy = rng.randf_range(3.0, 5.0)
			stared = 0.0
			what = &"tick"
			left = 3.0
			me.act(TICKS[me.kind][0])
	var soft := 1.0 - exp(-9.0 * delta)
	for pair: Array in [["up", up], ["low", low], ["pupil", pupil], ["tilt", tilt], ["head", turn]]:
		me.mood[pair[0]] = lerp(me.mood[pair[0]], pair[1], soft)


func _choose(all: Array[Puppe]) -> void:
	var rest: Array[Puppe] = []
	for one in all:
		if one != me:
			rest.append(one)
	other = rest[rng.randi() % rest.size()]
	me.face_to = INF
	var chances := PackedFloat32Array(LUST[me.kind])
	if other.state != Puppe.State.UP:  # am Boden liegt jemand, das ist spannender als alles andere
		chances = PackedFloat32Array([0.3, 3.0, 0.0, 1.5, 0.0])
	what = [&"bummeln", &"glotzen", &"tick", &"folgen", &"umrennen"][rng.rand_weighted(chances)]
	left = rng.randf_range(2.5, 5.0)
	match what:
		&"bummeln":
			target = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * sqrt(rng.randf()) * (Raum.WIDE - 2.5)
			left = 7.0
		&"tick":
			var pick: StringName = TICKS[me.kind][rng.randi() % TICKS[me.kind].size()]
			me.act(pick)
			left = Puppe.ACTS[pick] + 0.3
		&"umrennen":
			left = 3.5


func scare(from: Vector3) -> void:
	fright = 1.3
	stared = 0.0
	me.gaze = from
	if me.state == Puppe.State.UP:
		me.hop(1.6)
		what = &"tick"
		left = 1.3


func _toward(at: Vector3) -> float:
	return atan2(at.x - me.pos.x, at.z - me.pos.z)


func _go(at: Vector3, pace: float, near: float) -> void:
	var way := (at - me.pos) * Vector3(1, 0, 1)
	if way.length() > near:
		me.wish = way.normalized() * pace
	elif what == &"bummeln":
		left = minf(left, 0.0)
