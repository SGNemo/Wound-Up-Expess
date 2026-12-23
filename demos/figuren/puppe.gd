class_name Puppe
extends Zottel
## Bewegt eine Figur ohne fertige Animationen: Eine Haltung gibt nur Ziele vor, der Körper ist
## ein Haufen Massepunkte an Federn und kommt mit Schwung hinterher. Lässt die Kraft nach
## (tone), bleibt eine Schlenkerpuppe übrig, die umfällt und sich wieder hochrappelt.

enum {HIP_L, HIP_R, SH_L, SH_R, CORE, HEAD, TOP, FACE, ELB_L, ELB_R, HAND_L, HAND_R, KNEE_L, KNEE_R, FOOT_L, FOOT_R, POINTS}
enum State {UP, DOWN, SIT, RISE}

const STEP := 1.0 / 120.0
const GRAVITY := 9.8

## Eigenart je Körper. Längen in Metern, Winkel in Bogenmaß.
const WAYS: Dictionary[String, Dictionary] = {
	"lulatsch": {"walk": 1.25, "run": 3.4, "stride": 1.45, "bounce": 0.045, "sway": 0.035, "roll": 0.05, "twist": 0.22, "swing": 0.42, "lift": 0.13, "peck": 0.11, "lean": 0.02, "wide": 0.075, "duty": 0.62,
		"arms": Vector3(0.10, -0.60, 0.05), "elbow": Vector3(0.10, 0.0, -0.10), "head": 2.4, "chest": 3.2, "hand": 1.7, "slouch": 0.09},
	"kugel": {"walk": 0.75, "run": 2.6, "stride": 0.40, "bounce": 0.022, "sway": 0.035, "roll": 0.20, "twist": 0.30, "swing": 0.10, "lift": 0.07, "peck": 0.0, "lean": 0.03, "wide": 0.12, "duty": 0.58,
		"arms": Vector3(0.15, -0.16, 0.05), "elbow": Vector3(0.08, 0.02, -0.03), "head": 4.5, "chest": 4.0, "hand": 2.6, "slouch": 0.0},
	"birne": {"walk": 0.95, "run": 2.7, "stride": 0.72, "bounce": 0.028, "sway": 0.075, "roll": 0.17, "twist": 0.34, "swing": 0.12, "lift": 0.09, "peck": 0.02, "lean": 0.03, "wide": 0.11, "duty": 0.62,
		"arms": Vector3(0.16, -0.24, 0.17), "elbow": Vector3(0.14, -0.08, -0.12), "head": 3.2, "chest": 3.6, "hand": 2.8, "slouch": 0.0},
	"schrank": {"walk": 0.95, "run": 2.9, "stride": 0.86, "bounce": 0.035, "sway": 0.055, "roll": 0.11, "twist": 0.40, "swing": 0.24, "lift": 0.10, "peck": 0.0, "lean": 0.10, "wide": 0.13, "duty": 0.66,
		"arms": Vector3(0.16, -0.74, 0.16), "elbow": Vector3(0.20, 0.0, -0.05), "head": 3.6, "chest": 3.0, "hand": 2.0, "slouch": 0.10},
}

## Was die Figur will. Setzen Spieler, Regie oder Rechner.
var wish := Vector3.ZERO  ## Richtung mal Tempo (0 bis 1 gehen, bis 2 rennen)
var face_to := INF  ## Blickrichtung des Körpers im Stand, INF = egal
var gaze := Vector3(0, 1.2, 5)  ## Ort, den die Augen ansehen
var open := 0.0  ## Mund 0 bis 1
var talking := 0.0  ## 0 bis 1, brabbelt
var mood := {"up": 0.0, "low": 0.0, "tilt": 0.0, "pupil": 0.42, "head": Vector3.ZERO, "cross": 0.0}  ## Zuschlag zur eigenen Miene
var reach_l := Vector3.INF  ## Hände greifen dorthin (Welt), INF = hängen lassen
var reach_r := Vector3.INF
var crouch := 0.0  ## 0 bis 1

## Kleine Ticks: Name und Dauer in Sekunden.
const ACTS: Dictionary[StringName, float] = {&"winken": 1.9, &"kopf": 2.2, &"hintern": 2.4, &"bauch": 1.8, &"nase": 3.0, &"achseln": 1.3, &"strecken": 2.6}
const WEIGHT: Dictionary[String, float] = {"lulatsch": 0.9, "kugel": 0.8, "birne": 1.4, "schrank": 3.0}

var act_name := &""
var _next_hit := 0.0
var act_time := 0.0
var state := State.UP
var tone := 1.0
var pos := Vector3.ZERO  ## Boden unter dem Becken
var vel := Vector3.ZERO
var yaw := 0.0
var points: Array[Vector3] = []
var speeds: Array[Vector3] = []
var way: Dictionary

var _rest: Array[Vector3] = []
var _radius: PackedFloat32Array = []
var _mass: PackedFloat32Array = []
var _links: Array[Array] = []  # a, b, Länge, Art (0 fest, 1 nur nicht näher, 2 weich), bei 2 die Stärke
var _goal: Array[Vector3] = []
var _stiff: PackedFloat32Array = []
var _phase := 0.0
var _clock := 0.0
var _in_state := 0.0
var _turn := 0.0
var _push := Vector3.ZERO
var _feet: Array[Dictionary] = []
var _leg := 1.0
var _thigh := 0.5
var _shin := 0.5
var _hip_height := 1.0
var _wobble: Dictionary[String, Dictionary] = {}
var _squash := {"x": 1.0, "v": 0.0}
var _eye := Vector3(0, 0, 1)  # wohin die Augen gerade zeigen (Welt, Ort)
var _eye_goal := Vector3(0, 0, 1)
var _next_jump := 0.0
var _blink := -1.0
var _next_blink := 1.0
var _dizzy := 0.0
var _jaw := 0.0
var _frames: Dictionary[String, Transform3D] = {}
var _accel := Vector3.ZERO
var _last_hip := 0.0
var _hop := 0.0
var _hop_v := 0.0
var rng := RandomNumberGenerator.new()


func _init(which: String) -> void:
	super(which)
	way = WAYS[which]
	rng.seed = hash(which)
	_clock = rng.randf() * 10.0
	_next_blink = rng.randf_range(0.5, 3.0)
	_shape()


func side_of(v: Vector3, s: float) -> Vector3:
	return Vector3(v.x * s, v.y, v.z)


func _shape() -> void:
	_rest.resize(POINTS)
	for i in 2:
		var s := 1.0 - 2.0 * i
		_rest[HIP_L + i] = side_of(joints["hip"], s)
		_rest[SH_L + i] = side_of(joints["shoulder"], s)
		_rest[ELB_L + i] = side_of(joints["elbow"], s)
		_rest[HAND_L + i] = side_of(joints["wrist"], s)
		_rest[KNEE_L + i] = side_of(joints["knee"], s)
		_rest[FOOT_L + i] = side_of(joints["ankle"], s)
	_rest[HEAD] = joints["head"]
	_rest[TOP] = joints["top"]
	_rest[FACE] = joints["head"] + Vector3(0, 0, 0.18)
	_rest[CORE] = (joints["hip"] + joints["shoulder"]) * Vector3(0, 0.5, 0.5)
	var round_ := {"lulatsch": [0.11, 0.07, 0.12, 0.10, 0.07, 0.06], "kugel": [0.16, 0.16, 0.30, 0.18, 0.10, 0.12], "birne": [0.20, 0.10, 0.22, 0.13, 0.10, 0.08], "schrank": [0.16, 0.18, 0.27, 0.10, 0.08, 0.09]}[kind] as Array
	_radius.resize(POINTS)
	_radius.fill(0.05)
	for i in 2:
		_radius[HIP_L + i] = round_[0]
		_radius[SH_L + i] = round_[1]
	_radius[CORE] = round_[2]
	_radius[HEAD] = round_[3]
	_radius[TOP] = round_[4]
	_radius[FACE] = round_[5]
	_mass.resize(POINTS)
	_mass.fill(1.0)
	for i: int in [HIP_L, HIP_R, SH_L, SH_R, CORE]:
		_mass[i] = 4.0
	for i: int in [ELB_L, ELB_R, HAND_L, HAND_R]:
		_mass[i] = 0.6
	for link: Array in [[HIP_L, HIP_R], [SH_L, SH_R], [HIP_L, SH_L], [HIP_R, SH_R], [HIP_L, SH_R], [HIP_R, SH_L],
			[CORE, HIP_L], [CORE, HIP_R], [CORE, SH_L], [CORE, SH_R], [SH_L, HEAD], [SH_R, HEAD], [HEAD, TOP], [HEAD, FACE], [TOP, FACE],
			[SH_L, ELB_L], [SH_R, ELB_R], [ELB_L, HAND_L], [ELB_R, HAND_R], [HIP_L, KNEE_L], [HIP_R, KNEE_R], [KNEE_L, FOOT_L], [KNEE_R, FOOT_R]]:
		_links.append([link[0], link[1], _rest[link[0]].distance_to(_rest[link[1]]), 0])
	for link: Array in [[TOP, SH_L, 0.8], [TOP, SH_R, 0.8], [FACE, SH_L, 0.72], [FACE, SH_R, 0.72], [HEAD, HIP_L, 0.8], [HEAD, HIP_R, 0.8], [KNEE_L, SH_L, 0.45], [KNEE_R, SH_R, 0.45], [KNEE_L, KNEE_R, 0.8], [FOOT_L, FOOT_R, 0.8], [HAND_L, CORE, 0.6], [HAND_R, CORE, 0.6], [FOOT_L, HIP_L, 0.45], [FOOT_R, HIP_R, 0.45]]:
		_links.append([link[0], link[1], _rest[link[0]].distance_to(_rest[link[1]]) * float(link[2]), 1])
	# Der Kopf dreht sich im Liegen nicht nach hinten. Bei der Kugel ist er der Körper und sitzt fest.
	var hold := 0.35 if kind == "kugel" else 0.03
	for a: int in [TOP, FACE]:
		for b: int in [SH_L, SH_R, HIP_L, HIP_R]:
			_links.append([a, b, _rest[a].distance_to(_rest[b]), 2, hold])
	_goal = _rest.duplicate()
	points = _rest.duplicate()
	speeds.resize(POINTS)
	speeds.fill(Vector3.ZERO)
	_stiff.resize(POINTS)
	_thigh = _rest[HIP_L].distance_to(_rest[KNEE_L])
	_shin = _rest[KNEE_L].distance_to(_rest[FOOT_L])
	_leg = _thigh + _shin
	_hip_height = _rest[HIP_L].y
	for i in 2:
		_feet.append({"at": _rest[FOOT_L + i], "from": _rest[FOOT_L + i], "t": -1.0, "pitch": 0.0, "yaw": 0.0, "from_yaw": 0.0, "long": 0.3})
	for key: String in ["belly", "butt", "tuft", "ear_l", "ear_r", "hand_l", "hand_r"]:
		_wobble[key] = {"at": Vector3.ZERO, "v": Vector3.ZERO, "set": false}
	_frames["hips"] = _frame(_mid(_rest, HIP_L), _rest[HIP_L] - _rest[HIP_R], _mid(_rest, SH_L) - _mid(_rest, HIP_L)).affine_inverse()
	_frames["chest"] = _frame(_mid(_rest, SH_L), _rest[SH_L] - _rest[SH_R], _mid(_rest, SH_L) - _mid(_rest, HIP_L)).affine_inverse()
	_frames["head"] = _head_frame(_rest).affine_inverse()


func place(at: Vector3, turn: float) -> void:
	state = State.UP
	tone = 1.0
	vel = Vector3.ZERO
	_push = Vector3.ZERO
	_dizzy = 0.0
	_hop = 0.0
	_hop_v = 0.0
	pos = at
	yaw = turn
	var t := Transform3D(Basis(Vector3.UP, turn), at)
	for i in POINTS:
		points[i] = t * _rest[i]
		speeds[i] = Vector3.ZERO
	for i in 2:
		_feet[i]["at"] = points[FOOT_L + i]
		_feet[i]["yaw"] = turn
		_feet[i]["t"] = -1.0


## Stoß gegen den Oberkörper, in m/s. Kleine Stöße lassen taumeln, große werfen um.
func shove(way_: Vector3, floor_him := false) -> void:
	for i: int in [SH_L, SH_R, HEAD, TOP, FACE, HAND_L, HAND_R, ELB_L, ELB_R]:
		speeds[i] += way_ * rng.randf_range(0.8, 1.15)
	for i: int in [HIP_L, HIP_R, CORE]:
		speeds[i] += way_ * 0.5
	if floor_him or way_.length() > 3.2:
		fall(way_ * 0.35)
	else:
		_push += way_ * 0.55


func fall(extra := Vector3.ZERO) -> void:
	if state == State.DOWN:
		return
	state = State.DOWN
	_in_state = 0.0
	tone = 0.0
	for i in POINTS:
		if i < KNEE_L:
			speeds[i] += extra + (vel if i >= ELB_L else Vector3.ZERO)
		else:
			speeds[i] = vel * 0.3
	_dizzy = 1.0


## Über die eigenen Füße: Die Füße bleiben, der Rest fliegt weiter.
func trip() -> void:
	var on := vel * 1.0
	fall()
	for i in POINTS:
		var high := clampf((points[i].y - pos.y) / joints["top"].y, 0.0, 1.0)
		speeds[i] = on * (0.25 + high * 1.5) + Vector3.UP * (1.6 if i < KNEE_L else 0.6)


func act(what: StringName) -> void:
	act_name = what
	act_time = 0.0


## Wie weit die Geste gerade da ist: blendet weich ein und aus.
func _acting(what: StringName) -> float:
	if act_name != what:
		return 0.0
	return smoothstep(0.0, 0.35, act_time) * (1.0 - smoothstep(ACTS[what] - 0.4, ACTS[what], act_time))


## Alle gegen alle: auseinanderschieben, und wer zu schnell kommt, wirft den Leichteren um.
static func mingle(all: Array[Puppe]) -> void:
	for i in all.size():
		for k in range(i + 1, all.size()):
			var a := all[i]
			var b := all[k]
			var gap := (b.pos - a.pos) * Vector3(1, 0, 1)
			var near := a.girth() + b.girth()
			if a.state != State.UP or b.state != State.UP:
				a._lean_on(b)
				b._lean_on(a)
				continue
			if gap.length() >= near or gap.length() < 0.001:
				continue
			var way_ := gap.normalized()
			var hit := (a.vel - b.vel).dot(way_)
			var share := WEIGHT[a.kind] / (WEIGHT[a.kind] + WEIGHT[b.kind])
			var deep := near - gap.length()
			a.pos -= way_ * deep * (1.0 - share)
			b.pos += way_ * deep * share
			if hit > 0.5 and a._clock > a._next_hit and b._clock > b._next_hit:
				a._next_hit = a._clock + 0.45
				b._next_hit = b._clock + 0.45
				var force := hit * 1.5
				a.shove(-way_ * force * (1.0 - share) * 1.5 + Vector3.UP * 0.5, hit > 1.7 and share < 0.6)
				b.shove(way_ * force * share * 1.5 + Vector3.UP * 0.5, hit > 1.7 and share > 0.4)
				a.vel -= way_ * hit * (1.0 - share)
				b.vel += way_ * hit * share
				a._wobble["belly"]["v"] -= way_ * hit * 0.9
				b._wobble["belly"]["v"] += way_ * hit * 0.9


func girth() -> float:
	return {"lulatsch": 0.24, "kugel": 0.40, "birne": 0.36, "schrank": 0.46}[kind]


## Wer fällt, prallt am Bauch des anderen ab statt hindurchzufallen.
func _lean_on(other: Puppe) -> void:
	if state != State.DOWN:
		return
	for i in POINTS:
		for at: Vector3 in [other.points[CORE], (other.points[HIP_L] + other.points[HIP_R]) * 0.5]:
			var gap := points[i] - at
			var near := other._radius[CORE] + _radius[i] * 0.7
			if gap.length() < near and gap.length() > 0.001:
				points[i] += gap.normalized() * (near - gap.length()) * 0.5
				var into := speeds[i].dot(gap.normalized())
				if into < 0.0:
					speeds[i] -= gap.normalized() * into * 1.3


func hop(strength := 2.4) -> void:
	if state == State.UP and _hop <= 0.0:
		_hop_v = strength


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	delta = minf(delta, 0.1)
	var n := maxi(1, ceili(delta / STEP))
	for i in n:
		_tick(delta / n)
	_show(delta)


# ------------------------------------------------------------------ Kraft und Schwung

func _tick(h: float) -> void:
	_clock += h
	_in_state += h
	if act_name != &"":
		act_time += h
		if act_time > ACTS[act_name]:
			act_name = &""
	match state:
		State.UP: _walk(h)
		State.DOWN: _lie(h)
		State.SIT: _sit(h)
		State.RISE: _rise(h)
	for i in POINTS:
		speeds[i] += Vector3.DOWN * GRAVITY * h
		var w := _stiff[i] * tone * TAU
		if w > 0.0:
			var damp := 2.0 * (0.55 if i >= ELB_L and i <= HAND_R else 0.62) * w
			if i >= KNEE_L or i <= SH_R and i < SH_L:
				damp = 2.0 * w
			speeds[i] = (speeds[i] + (_goal[i] - points[i]) * w * w * h + vel * damp * h) / (1.0 + damp * h + w * w * h * h)
	var before: Array[Vector3] = points.duplicate()
	for i in POINTS:
		points[i] += speeds[i] * h
	for round_ in 6:
		for link: Array in _links:
			var a: int = link[0]
			var b: int = link[1]
			var gap := points[b] - points[a]
			var long := gap.length()
			if long < 0.0001 or link[3] == 2 and state == State.UP or link[3] == 1 and long > float(link[2]):
				continue
			var pull := gap * ((long - float(link[2])) / long / (1.0 / _mass[a] + 1.0 / _mass[b])) * ([1.0, 0.5, link[-1]][link[3]] as float)
			points[a] += pull / _mass[a]
			points[b] -= pull / _mass[b]
		if state != State.UP:
			_bend()
		for i in POINTS:
			points[i].y = maxf(points[i].y, _radius[i])
	for i in POINTS:
		var now: Vector3 = (points[i] - before[i]) / h
		if points[i].y <= _radius[i] + 0.002 and i < KNEE_L:  # Reibung am Boden
			var drag := exp(-7.0 * h)
			now.x *= drag
			now.z *= drag
			if now.y > 0.0 and speeds[i].y < -1.2:
				now.y = -speeds[i].y * 0.22
		speeds[i] = now * (0.9992 if state == State.UP else 0.9965)


## Knie und Ellbogen knicken nur in ihre Richtung.
func _bend() -> void:
	var hips := _frame(_mid(points, HIP_L), points[HIP_L] - points[HIP_R], _mid(points, SH_L) - _mid(points, HIP_L))
	for i in 2:
		for limb: Array in [[HIP_L + i, KNEE_L + i, FOOT_L + i, 1.0], [SH_L + i, ELB_L + i, HAND_L + i, -1.0]]:
			var a := points[limb[0]]
			var c := points[limb[2]]
			var bow := (points[limb[1]] - (a + c) * 0.5).dot(hips.basis.z) * float(limb[3])
			if bow < 0.0:
				points[limb[1]] -= hips.basis.z * bow * float(limb[3]) * 0.4
				points[limb[2]] += hips.basis.z * bow * float(limb[3]) * 0.2


func _aim(i: int, at: Vector3, stiff: float) -> void:
	_goal[i] = at
	_stiff[i] = stiff


# ------------------------------------------------------------------ Haltungen

func _walk(h: float) -> void:
	tone = move_toward(tone, 1.0, h * 2.5)
	var pace := wish.length()
	var top: float = lerpf(0.0, way["walk"], minf(pace, 1.0)) + maxf(pace - 1.0, 0.0) * (float(way["run"]) - float(way["walk"]))
	var want := wish.normalized() * top if pace > 0.02 else Vector3.ZERO
	var old := vel
	vel = vel.lerp(want, 1.0 - exp(-(5.5 if want.length() > vel.length() else 7.0) * h))
	_push = _push.lerp(Vector3.ZERO, 1.0 - exp(-3.2 * h))
	_accel = _accel.lerp((vel - old) / h, 1.0 - exp(-14.0 * h))
	pos += (vel + _push) * h
	var speed := vel.length()
	var run := smoothstep(float(way["walk"]) * 1.15, float(way["run"]) * 0.85, speed)
	# Drehen: der Körper folgt mit Schwung
	var aim := yaw
	if speed > 0.15:
		aim = atan2(vel.x, vel.z)
	elif face_to != INF:
		aim = face_to
	var off := angle_difference(yaw, aim)
	_turn += (off * 38.0 - _turn * 9.5) * h
	yaw += _turn * h
	var move := vel + _push
	var going := smoothstep(0.08, 0.35, speed)
	var stride: float = float(way["stride"]) * lerpf(0.72, 1.25, clampf(speed / float(way["run"]), 0.0, 1.0))
	_phase = fposmod(_phase + speed / stride * h, 1.0)
	_steps(h, move, going, run, stride)
	# Hüpfen
	if _hop_v != 0.0 or _hop > 0.0:
		_hop += _hop_v * h
		_hop_v -= GRAVITY * h
		if _hop <= 0.0:
			_squash["v"] -= 3.2
			_hop = 0.0
			_hop_v = 0.0
	var turn := Basis(Vector3.UP, yaw)
	var beat := _phase * TAU
	var breath := sin(_clock * 1.7) * 0.5 + 0.5
	# Gewicht: im Stand wandert es langsam von Bein zu Bein
	var shift := sin(_clock * 0.55 + sin(_clock * 0.23) * 2.0) * (1.0 - going)
	var sway := (sin(beat) * going + shift * 0.55) * float(way["sway"])
	var roll := (sin(beat) * going * lerpf(1.0, 0.55, run) + shift * 0.35) * float(way["roll"])
	var bounce := -cos(beat * 2.0 + 0.5) * float(way["bounce"]) * going * lerpf(1.0, 1.9, run)
	var twist := cos(beat) * float(way["twist"]) * going
	var low := crouch * _hip_height * 0.35 + going * _leg * 0.045 + run * _leg * 0.05 + absf(shift) * 0.008
	# Neigung kommt vom Beschleunigen, darum kippt er beim Bremsen nach
	var tip := (_accel / GRAVITY * 0.55).limit_length(0.4) + turn.z * (float(way["lean"]) + run * 0.16 + crouch * 0.35) + _push * 0.10
	var hips := pos + turn.x * sway + Vector3.UP * (_hip_height - low + bounce + _hop) - tip * 0.10
	var hip_turn := Basis(Vector3.UP, yaw + twist * 0.5) * Basis(Vector3.BACK, roll)
	var hip_x := _rest[HIP_L].x
	_aim(HIP_L, hips + hip_turn.x * hip_x, 11.0)
	_aim(HIP_R, hips - hip_turn.x * hip_x, 11.0)
	var spine := (_mid(_rest, SH_L) - _mid(_rest, HIP_L)).length()
	var up := (Vector3.UP + tip - turn.x * roll * 0.55).normalized()
	var chest := hips + up * spine * (1.0 + breath * 0.012)
	var chest_turn := Basis(Vector3.UP, yaw - twist * 0.6 + _turn * 0.05) * Basis(Vector3.BACK, -roll * 0.5)
	var firm: float = way["chest"]
	_aim(SH_L, chest + chest_turn.x * _rest[SH_L].x + Vector3.UP * breath * 0.006, firm)
	_aim(SH_R, chest - chest_turn.x * _rest[SH_L].x + Vector3.UP * breath * 0.006, firm)
	_aim(CORE, (hips + chest) * 0.5, firm)
	_head_goals(h, chest, up, turn, beat, going, run)
	_arm_goals(chest, chest_turn, turn, beat, going, run)
	for i in 2:
		var foot: Dictionary = _feet[i]
		_aim(FOOT_L + i, (foot["show"] as Vector3) + Vector3.UP * _hop * 0.85, 26.0)
		_aim(KNEE_L + i, _knee(points[HIP_L + i], points[FOOT_L + i], turn, 1.0 - 2.0 * i), 22.0)


func _steps(h: float, move: Vector3, going: float, run: float, stride: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var speed := move.length()
	for i in 2:
		var s := 1.0 - 2.0 * i
		var foot: Dictionary = _feet[i]
		var other: Dictionary = _feet[1 - i]
		var home := pos + turn.x * s * maxf(float(way["wide"]), _rest[FOOT_L].x * 0.9) + Vector3.UP * _rest[FOOT_L].y
		var duty := lerpf(float(way["duty"]), 0.40, run)
		var cycle := stride / maxf(vel.length(), 0.2)
		if foot["t"] < 0.0:
			var due := false
			if going > 0.3:
				var mine := fposmod(_phase + (0.0 if i == 0 else 0.5), 1.0)
				due = mine > duty and mine < duty + 0.2
			else:
				var lost: float = (foot["at"] as Vector3).distance_to(home)
				var turned := absf(angle_difference(foot["yaw"], yaw + s * 0.22))
				due = other["t"] < 0.0 and (lost > _leg * 0.13 + 0.02 or turned > 0.45) or lost > _leg * 0.75
			if due:
				foot["t"] = 0.0
				foot["from"] = foot["at"]
				foot["from_yaw"] = foot["yaw"]
				foot["long"] = clampf(cycle * (1.0 - duty), 0.13, 0.55) if going > 0.3 else clampf(0.30 - speed * 0.08, 0.15, 0.30)
		if foot["t"] >= 0.0:
			foot["t"] += h / float(foot["long"])
			var t := minf(foot["t"], 1.0)
			var left: float = (1.0 - t) * float(foot["long"])
			var land := home + move * (left + (cycle * duty * 0.5 if going > 0.3 else 0.10))
			var glide := t * t * (3.0 - 2.0 * t)
			var at := (foot["from"] as Vector3).lerp(land, glide)
			var arc := sin(PI * pow(t, 0.8))
			at.y = _rest[FOOT_L].y + arc * float(way["lift"]) * (0.45 + 0.55 * going + 0.9 * run)
			foot["at"] = at
			foot["yaw"] = lerp_angle(foot["from_yaw"], yaw + s * 0.20, glide)
			foot["pitch"] = lerpf(0.75, -0.42, smoothstep(0.0, 0.75, t)) * going * (1.0 - smoothstep(0.85, 1.0, t) * 0.4) + (1.0 - going) * sin(PI * t) * 0.25
			if t >= 1.0:
				foot["t"] = -1.0
				foot["at"] = Vector3(at.x, _rest[FOOT_L].y, at.z)
				_squash["v"] -= 0.35 * float(way["roll"]) * 5.0 * going
		else:
			var behind := (pos - (foot["at"] as Vector3)).dot(move.normalized()) if going > 0.1 else 0.0
			foot["pitch"] = lerpf(foot["pitch"], clampf(behind / _leg * 1.5 - 0.12, 0.0, 0.8) * going, 1.0 - exp(-22.0 * h))
		# Auf den Zehen: Dreht der Fuß, hebt sich die Ferse mit
		var lift := maxf(sin(foot["pitch"]), 0.0) * _rest[FOOT_L].y * 1.6
		foot["show"] = (foot["at"] as Vector3) + Vector3.UP * lift
		var far := (foot["show"] as Vector3) - points[HIP_L + i]
		if far.length() > _leg * 0.995:  # Bein zu kurz: Ferse hoch, Fuß zieht nach
			foot["show"] = points[HIP_L + i] + far.normalized() * _leg * 0.995


func _knee(hip: Vector3, foot: Vector3, turn: Basis, s: float) -> Vector3:
	var gap := foot - hip
	var long := clampf(gap.length(), absf(_thigh - _shin) + 0.01, _leg * 0.999)
	var along := (_thigh * _thigh - _shin * _shin + long * long) / (2.0 * long)
	var out := sqrt(maxf(_thigh * _thigh - along * along, 0.0))
	var pole := turn.z + turn.x * s * 0.35
	var axis := gap.normalized()
	pole = (pole - axis * pole.dot(axis)).normalized()
	return hip + axis * along + pole * out


func _head_goals(h: float, chest: Vector3, up: Vector3, turn: Basis, beat: float, going: float, run: float) -> void:
	var neck := _rest[HEAD] - _mid(_rest, SH_L)
	var to := gaze - points[HEAD]
	var look_yaw := clampf(angle_difference(yaw, atan2(to.x, to.z)), -1.15, 1.15) * 0.75
	var look_pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.75, 0.7) * 0.6
	var tilt: Vector3 = mood["head"]
	tilt += Vector3(0.05, 0, -0.16) * _acting(&"kopf") + Vector3(-0.35, 0, 0) * _acting(&"strecken") + Vector3(0, 0, 0.18) * _acting(&"achseln") + Vector3(-0.10, 0, 0.05) * _acting(&"nase")
	var nod := sin(_clock * 0.8) * 0.02 + _dizzy * sin(_clock * 5.0) * 0.12
	var peck := 0.0
	if float(way["peck"]) > 0.0:  # Taubenkopf: vorschnellen, stehen bleiben
		var p := fposmod(_phase * 2.0 + 0.15, 1.0)
		peck = (smoothstep(0.0, 0.28, p) - smoothstep(0.28, 1.0, p) * 1.0 - 0.35) * float(way["peck"]) * going
	var stoop: float = way["slouch"]
	var base := chest + up * neck.y * (1.0 - stoop * 0.35) + turn.z * (neck.z + peck + stoop * neck.y * 0.8 + run * 0.05) + turn.x * sin(_clock * 0.41) * 0.012
	var babble := talking * _syllable()
	base += Vector3.UP * babble * 0.012
	var firm: float = way["head"]
	_aim(HEAD, base, firm)
	var facing := Basis(Vector3.UP, yaw + look_yaw + tilt.y + _dizzy * sin(_clock * 3.7) * 0.25) * Basis(Vector3.RIGHT, -look_pitch + tilt.x + nod - babble * 0.10 + stoop * 0.2) * Basis(Vector3.BACK, tilt.z + _dizzy * cos(_clock * 4.3) * 0.18 + sin(_clock * 0.47) * 0.03)
	_aim(TOP, base + facing * (_rest[TOP] - _rest[HEAD]), firm)
	_aim(FACE, base + facing * (_rest[FACE] - _rest[HEAD]), firm)


func _arm_goals(chest: Vector3, chest_turn: Basis, turn: Basis, beat: float, going: float, run: float) -> void:
	var hang: Vector3 = way["arms"]
	var bow: Vector3 = way["elbow"]
	var firm: float = way["hand"]
	for i in 2:
		var s := 1.0 - 2.0 * i
		var root := chest + chest_turn.x * s * _rest[SH_L].x
		var swing := -s * sin(beat + 0.35) * float(way["swing"]) * going * lerpf(1.0, 1.35, run)
		var hand := root + turn.x * s * (hang.x + run * 0.07) + Vector3.UP * (hang.y + absf(swing) * 0.22 + run * 0.10) + turn.z * (hang.z + swing + run * 0.05)
		hand += Vector3(sin(_clock * 0.9 + s), cos(_clock * 1.1 + s * 2.0), 0) * 0.012
		var elbow := (root + hand) * 0.5 + turn.x * s * bow.x + Vector3.UP * bow.y + turn.z * bow.z
		if act_name != &"":
			var from := hand
			var out := turn.x * s
			var top_ := points[TOP]
			var goal := hand
			var bent := elbow
			var much := 0.0
			var right := i == 1
			if right and _acting(&"winken") > 0.0:
				much = _acting(&"winken")
				goal = root + out * (0.20 + 0.10 * sin(act_time * 13.0)) + Vector3.UP * (_reach() * 0.75) + turn.z * 0.12
			elif right and _acting(&"kopf") > 0.0:
				much = _acting(&"kopf")
				var palm := joints["wrist"].distance_to(joints["tip"])
				goal = top_ + out * (0.05 + palm * 0.75 + 0.025 * sin(act_time * 19.0)) + Vector3.UP * (palm * 0.55 - 0.02 + 0.02 * cos(act_time * 19.0))
			elif right and _acting(&"hintern") > 0.0:
				much = _acting(&"hintern")
				goal = _mid(points, HIP_L) + out * 0.12 - turn.z * (_radius[HIP_L] + 0.10) + Vector3.UP * (0.02 + 0.05 * sin(act_time * 17.0))
			elif _acting(&"bauch") > 0.0:
				much = _acting(&"bauch")
				var clap := maxf(sin(act_time * 11.0 + i * PI), 0.0)
				goal = points[CORE] + turn.z * (_radius[CORE] + 0.10 + clap * 0.12) + out * 0.10
				if clap < 0.05:
					_wobble["belly"]["v"] -= turn.z * 0.05
			elif right and _acting(&"nase") > 0.0:
				much = _acting(&"nase")
# Der Finger steckt, auch wenn der Kopf sich dreht: vom Ellbogen her aufs Nasenloch zielen.
				var hole := nose() + _head_frame(points).basis * Vector3(-0.015, -0.045, -0.035)
				var finger: float = joints["wrist"].distance_to(joints["tip"]) * (1.0 + 0.08 * sin(act_time * 9.0))
				bent = _elbow(root, hole, _rest[SH_L].distance_to(_rest[ELB_L]), _rest[ELB_L].distance_to(_rest[HAND_L]) + finger, out + Vector3.DOWN * 0.9 + turn.z * 0.4)
				goal = hole - (hole - bent).normalized() * finger
			elif _acting(&"achseln") > 0.0:
				much = _acting(&"achseln")
				goal = root + out * 0.30 + Vector3.UP * (-_reach() * 0.30) + turn.z * 0.16
			elif _acting(&"strecken") > 0.0:
				much = _acting(&"strecken")
				goal = root + out * 0.22 + Vector3.UP * _reach() * 0.95 - turn.z * 0.05
			hand = from.lerp(goal, much) + turn.z * sin(PI * much) * 0.22 + out * sin(PI * much) * 0.10  # außen herum, nicht durch den Bauch
			elbow = elbow.lerp((root + hand) * 0.5 + out * bow.x * 1.4 + Vector3.DOWN * 0.05, much)
			if right and _acting(&"nase") > 0.0:
				elbow = elbow.lerp(bent, much)
			firm = lerpf(way["hand"], 5.0, much)
		var want: Vector3 = reach_l if i == 0 else reach_r
		var strong := firm
		if want != Vector3.INF:
			hand = want
			elbow = (root + hand) * 0.5 + turn.x * s * bow.x * 1.2 + Vector3.DOWN * 0.06
			strong = firm * 1.7
		_aim(HAND_L + i, hand, strong)
		_aim(ELB_L + i, elbow, strong * 0.8)


func _reach() -> float:
	return _rest[SH_L].distance_to(_rest[ELB_L]) + _rest[ELB_L].distance_to(_rest[HAND_L])


## Wo der Ellbogen sein muss, damit beide Teile genau von `from` bis `to` reichen; `pole` sagt, wohin er zeigt.
static func _elbow(from: Vector3, to: Vector3, upper: float, lower: float, pole: Vector3) -> Vector3:
	var way_ := to - from
	var far := clampf(way_.length(), absf(upper - lower) + 0.01, upper + lower - 0.01)
	var along := way_.normalized()
	var a := (upper * upper - lower * lower + far * far) / (2.0 * far)
	var side := (pole - along * pole.dot(along)).normalized()
	return from + along * a + side * sqrt(maxf(upper * upper - a * a, 0.0))


## Nasenspitze in der Welt.
func nose() -> Vector3:
	return _head_frame(points) * Vector3(0, {"lulatsch": 0.07, "kugel": 0.15, "birne": 0.08, "schrank": 0.085}[kind] as float, {"lulatsch": 0.22, "kugel": 0.35, "birne": 0.21, "schrank": 0.17}[kind] as float)


func _lie(h: float) -> void:
	tone = 0.0
	vel = Vector3.ZERO
	_push = Vector3.ZERO
	_hop = 0.0
	_hop_v = 0.0
	pos = _mid(points, HIP_L) * Vector3(1, 0, 1)
	var calm := 0.0
	for i: int in [HIP_L, SH_L, HEAD]:
		calm = maxf(calm, speeds[i].length())
	if _in_state > 1.1 and calm < 0.35 or _in_state > 4.0:
		state = State.SIT
		_in_state = 0.0
		var ahead := _mid(points, FOOT_L) - _mid(points, HIP_L)
		var body_front := _frame(Vector3.ZERO, points[SH_L] - points[SH_R], _mid(points, SH_L) - _mid(points, HIP_L)).basis.z
		if body_front.y < -0.3:  # liegt auf dem Bauch: dreht sich über die Knie herum
			ahead = _mid(points, SH_L) - _mid(points, HIP_L)
		if Vector2(ahead.x, ahead.z).length() > 0.05:
			yaw = atan2(ahead.x, ahead.z)
		_turn = 0.0


## Sitzt benommen da, Beine lang.
func _sit(h: float) -> void:
	var t := _in_state
	tone = smoothstep(0.0, 0.9, t) * 0.75
	var turn := Basis(Vector3.UP, yaw)
	var hips := pos + Vector3.UP * (_radius[HIP_L] + 0.01)
	var spine := (_mid(_rest, SH_L) - _mid(_rest, HIP_L)).length()
	var up := (Vector3.UP - turn.z * 0.16 + turn.x * sin(_clock * 2.1) * 0.10 * _dizzy).normalized()
	var chest := hips + up * spine
	_aim(HIP_L, hips + turn.x * _rest[HIP_L].x, 4.0)
	_aim(HIP_R, hips - turn.x * _rest[HIP_L].x, 4.0)
	_aim(SH_L, chest + turn.x * _rest[SH_L].x, 2.6)
	_aim(SH_R, chest - turn.x * _rest[SH_L].x, 2.6)
	_aim(CORE, (hips + chest) * 0.5, 2.6)
	_head_goals(h, chest, up, turn, 0.0, 0.0, 0.0)
	for i in 2:
		var s := 1.0 - 2.0 * i
		var prop := pos + turn.x * s * (_rest[SH_L].x + 0.12) - turn.z * 0.12 + Vector3.UP * 0.06
		_aim(HAND_L + i, prop, 2.2)
		_aim(ELB_L + i, (prop + chest) * 0.5 + turn.x * s * 0.12 - turn.z * 0.08, 2.0)
		var foot := pos + turn.z * _leg * 0.93 + turn.x * s * (_rest[HIP_L].x + 0.10) + Vector3.UP * _rest[FOOT_L].y
		_aim(FOOT_L + i, foot, 3.0)
		_aim(KNEE_L + i, (hips + turn.x * s * _rest[HIP_L].x + foot) * 0.5 + Vector3.UP * 0.05, 3.0)
	if t > 2.1:
		state = State.RISE
		_in_state = 0.0


## Hände auf den Boden, Hintern zuerst hoch, dann schnellt der Rest nach.
func _rise(h: float) -> void:
	var long := 0.75 + _leg * 0.45
	var t := clampf(_in_state / long, 0.0, 1.0)
	tone = lerpf(0.75, 1.0, t)
	var turn := Basis(Vector3.UP, yaw)
	var seat := _radius[HIP_L]
	var lift := smoothstep(0.18, 0.72, t)
	var bow := sin(PI * smoothstep(0.0, 0.95, t))  # Verbeugung nach vorn
	var straight := smoothstep(0.55, 1.0, t)
	var hips := pos + Vector3.UP * lerpf(seat, _hip_height, lift) - turn.z * bow * 0.10
	var up := (Vector3.UP * (1.0 - bow * 0.75) + turn.z * bow * 1.15).normalized()
	var spine := (_mid(_rest, SH_L) - _mid(_rest, HIP_L)).length()
	var chest := hips + up * spine
	_aim(HIP_L, hips + turn.x * _rest[HIP_L].x, 6.0)
	_aim(HIP_R, hips - turn.x * _rest[HIP_L].x, 6.0)
	_aim(SH_L, chest + turn.x * _rest[SH_L].x, 3.4)
	_aim(SH_R, chest - turn.x * _rest[SH_L].x, 3.4)
	_aim(CORE, (hips + chest) * 0.5, 3.4)
	_head_goals(h, chest, up.lerp(Vector3.UP, 0.4).normalized(), turn, 0.0, 0.0, 0.0)
	var hang: Vector3 = way["arms"]
	for i in 2:
		var s := 1.0 - 2.0 * i
		var prop := pos + turn.x * s * (_rest[SH_L].x + 0.05) + turn.z * 0.32 + Vector3.UP * 0.06
		var easy := chest + turn.x * s * (_rest[SH_L].x + hang.x) + Vector3.UP * hang.y + turn.z * hang.z
		var hand := prop.lerp(easy, straight)
		_aim(HAND_L + i, hand, 2.6)
		_aim(ELB_L + i, (hand + chest) * 0.5 + turn.x * s * 0.14, 2.2)
		var pull := smoothstep(0.05 + 0.10 * i, 0.38 + 0.10 * i, t)
		var out := pos + turn.z * _leg * 0.93 + turn.x * s * (_rest[HIP_L].x + 0.10)
		var home := pos + turn.x * s * maxf(float(way["wide"]), _rest[FOOT_L].x * 0.9)
		var foot := out.lerp(home, pull) + Vector3.UP * (_rest[FOOT_L].y + sin(PI * pull) * 0.05)
		_aim(FOOT_L + i, foot, 8.0)
		_aim(KNEE_L + i, _knee(points[HIP_L + i], points[FOOT_L + i], turn, s), 7.0)
		_feet[i]["at"] = foot
		_feet[i]["show"] = foot
		_feet[i]["yaw"] = yaw + s * 0.2
		_feet[i]["pitch"] = 0.0
		_feet[i]["t"] = -1.0
	if t >= 1.0:
		state = State.UP
		_in_state = 0.0
		_phase = 0.0


# ------------------------------------------------------------------ Zeigen

static func _mid(from: Array[Vector3], i: int) -> Vector3:
	return (from[i] + from[i + 1]) * 0.5


static func _frame(at: Vector3, x: Vector3, y: Vector3) -> Transform3D:
	y = y.normalized()
	x = (x - y * x.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)


static func _head_frame(from: Array[Vector3]) -> Transform3D:
	var y := (from[TOP] - from[HEAD]).normalized()
	var z := from[FACE] - from[HEAD]
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), from[HEAD])


static func _arc(from: Vector3, to: Vector3) -> Basis:
	from = from.normalized()
	to = to.normalized()
	var axis := from.cross(to)
	if axis.length() < 0.00001:
		return Basis()
	return Basis(axis.normalized(), from.angle_to(to))


## Weiches Anhängsel: Punkt an einer Feder, hängt der Welt hinterher. Gibt die Auslenkung zurück.
func _jelly(key: String, home: Vector3, hz: float, damping: float, limit: float, delta: float) -> Vector3:
	var one := _wobble[key]
	if not one["set"]:
		one["at"] = home
		one["set"] = true
	var left := delta
	while left > 0.0001:
		var h := minf(left, STEP)
		left -= h
		var w := hz * TAU
		one["v"] = ((one["v"] as Vector3) + (home - (one["at"] as Vector3)) * w * w * h) / (1.0 + 2.0 * damping * w * h + w * w * h * h)
		one["at"] = (one["at"] as Vector3) + (one["v"] as Vector3) * h
	var off := ((one["at"] as Vector3) - home).limit_length(limit)
	return off


func _bone(bone: StringName, turn: Basis, at: Vector3) -> void:
	var i := BONES.find(bone)
	skeleton.set_bone_pose(i, Transform3D(turn, at - pos))


func _syllable() -> float:
	var word := smoothstep(-0.25, 0.1, sin(_clock * 2.3) + 0.5 * sin(_clock * 5.1 + 1.0))
	return word * clampf(0.55 + 0.6 * sin(_clock * 23.0) + 0.35 * sin(_clock * 37.0 + 2.0), 0.0, 1.0)


func _show(delta: float) -> void:
	position = pos
	# Stauchen
	var spring: float = (1.0 - float(_squash["x"])) * 900.0 - float(_squash["v"]) * 16.0
	_squash["v"] += spring * delta
	_squash["x"] = clampf(float(_squash["x"]) + float(_squash["v"]) * delta, 0.72, 1.25)
	var tall: float = _squash["x"]
	skeleton.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))
	var size := joints["top"].y
	var hips := _frame(_mid(points, HIP_L), points[HIP_L] - points[HIP_R], _mid(points, SH_L) - _mid(points, HIP_L))
	var chest := _frame(_mid(points, SH_L), points[SH_L] - points[SH_R], _mid(points, SH_L) - _mid(points, HIP_L))
	var skull := _head_frame(points)
	var t_hips := hips * _frames["hips"]
	var t_chest := chest * _frames["chest"]
	var t_head := skull * _frames["head"]
	for part: StringName in swell:  # neue Teile ploppen auf und wackeln nach
		var now := swell[part]
		now.y += ((fit(part) - now.x) * 260.0 - now.y * 9.0) * minf(delta, 0.03)
		now.x = maxf(now.x + now.y * minf(delta, 0.03), 0.15)
		swell[part] = now
	var butt := _jelly("butt", t_hips * joints["hips"], 3.4, 0.16, 0.055, delta)
	_bone(&"hips", t_hips.basis, t_hips * joints["hips"] + butt)
	var home := (t_hips * joints["belly"]).lerp(t_chest * joints["belly"], 0.45)
	var belly := _jelly("belly", home, 2.9, 0.14, 0.07, delta)
	_bone(&"belly", t_hips.basis.slerp(t_chest.basis, 0.45), home + belly)
	_bone(&"chest", t_chest.basis, t_chest * joints["chest"])
	_bone(&"head", t_head.basis, t_head * joints["head"])
	head.transform = Transform3D(t_head.basis, t_head * joints["head"] - pos)
	for i in 2:
		var s := 1.0 - 2.0 * i
		var tail := "_l" if i == 0 else "_r"
		var arm := t_chest.basis * _arc(_rest[ELB_L + i] - _rest[SH_L + i], t_chest.basis.inverse() * (points[ELB_L + i] - points[SH_L + i]))
		_bone(StringName("arm" + tail), arm, points[SH_L + i])
		var fore := arm * _arc(_rest[HAND_L + i] - _rest[ELB_L + i], arm.inverse() * (points[HAND_L + i] - points[ELB_L + i]))
		_bone(StringName("fore" + tail), fore, points[ELB_L + i])
		var finger := side_of(joints["tip"] - joints["wrist"], s)
		var tip := points[HAND_L + i] + fore * finger * 1.3
		var flop := _jelly("hand" + tail, tip, 3.0, 0.3, finger.length() * 1.1, delta)
		var palm := fore * _arc(finger, fore.inverse() * (fore * finger * 1.3 + flop + Vector3.DOWN * finger.length() * 0.35))
		_bone(StringName("hand" + tail), palm * Basis.from_scale(Vector3.ONE * swell[&"haende"].x), points[HAND_L + i])
		var leg := t_hips.basis * _arc(_rest[KNEE_L + i] - _rest[HIP_L + i], t_hips.basis.inverse() * (points[KNEE_L + i] - points[HIP_L + i]))
		_bone(StringName("leg" + tail), leg, points[HIP_L + i])
		var shin := leg * _arc(_rest[FOOT_L + i] - _rest[KNEE_L + i], leg.inverse() * (points[FOOT_L + i] - points[KNEE_L + i]))
		_bone(StringName("shin" + tail), shin, points[KNEE_L + i])
		var foot := Basis(Vector3.UP, _feet[i]["yaw"]) * Basis(Vector3.RIGHT, _feet[i]["pitch"])
		var loose := 1.0 - smoothstep(0.75, 1.0, tone) if state != State.UP else 0.0
		_feet[i]["loose"] = lerpf(_feet[i].get("loose", 0.0), loose, 1.0 - exp(-12.0 * delta))
		_bone(StringName("foot" + tail), foot.orthonormalized().slerp(shin.orthonormalized(), _feet[i]["loose"]), points[FOOT_L + i])
		var ear := side_of(joints["ear"], s)
		var hang := Vector3(s * 0.12, -0.05, -0.02) if kind != "kugel" else Vector3(s * 0.08, 0.12, -0.03)
		var ear_tip := t_head * (ear + hang)
		var lag := _jelly("ear" + tail, ear_tip, 2.6 if kind == "birne" else 4.5, 0.16, 0.12 if kind == "birne" else 0.05, delta)
		_bone(StringName("ear" + tail), t_head.basis * _arc(hang, hang + t_head.basis.inverse() * lag) * Basis.from_scale(Vector3.ONE * swell[&"ohren"].x), t_head * ear)
	var crest := joints["tuft"]
	var bend := _jelly("tuft", t_head * (crest + Vector3.UP * 0.14), 3.0, 0.13, 0.12, delta)
	var tuft_turn := t_head.basis * _arc(Vector3.UP * 0.14, Vector3.UP * 0.14 + t_head.basis.inverse() * bend)
	_bone(&"tuft", tuft_turn, t_head * crest)
	tuft.transform = Transform3D(tuft_turn, t_head * crest - pos)
	fur.set_shader_parameter("wind", (belly * -6.0 - vel * 0.12).limit_length(0.9))
	_mouth(t_head, delta)
	_eyes(t_head, delta, size)
	_dizzy = move_toward(_dizzy, 0.0, delta * (0.0 if state == State.DOWN else 0.28))


func _mouth(t_head: Transform3D, delta: float) -> void:
	var want := maxf(maxf(open, talking * _syllable()), _acting(&"strecken") * 0.9)
	if state == State.DOWN:
		want = maxf(want, 0.8 - _in_state * 0.5)
	_jaw = lerpf(_jaw, want, 1.0 - exp(-32.0 * delta))
	var turn := t_head.basis * Basis(Vector3.RIGHT, _jaw * 0.62)
	_bone(&"jaw", turn, t_head * joints["jaw"])
	jaw.transform = Transform3D(turn, t_head * joints["jaw"] - pos)


func _eyes(t_head: Transform3D, delta: float, _size: float) -> void:
	# Augen springen, sie gleiten nicht. Bei großen Sprüngen wird geblinzelt.
	_next_jump -= delta
	if _next_jump <= 0.0 or _eye_goal.distance_to(gaze) > 0.6:
		if _eye_goal.distance_to(gaze) > 1.0 and _blink < 0.0 and rng.randf() < 0.6:
			_blink = 0.0
		var far := gaze.distance_to(points[HEAD])
		_eye_goal = gaze + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.025 * far
		_next_jump = rng.randf_range(0.35, 1.6)
	_eye = _eye.lerp(_eye_goal, 1.0 - exp(-38.0 * delta))
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.0
		_next_blink = rng.randf_range(1.6, 5.0) if rng.randf() > 0.18 else 0.28
	var shut := 0.0
	if _blink >= 0.0:
		_blink += delta / 0.17
		shut = sin(PI * clampf(_blink, 0.0, 1.0))
		shut = clampf(shut * 1.35, 0.0, 1.0)
		if _blink >= 1.0:
			_blink = -1.0
	var into := t_head.basis.inverse()
	for i in 2:
		var s := 1.0 - 2.0 * i
		var at := t_head * (joints["head"] + (head.get_child(i) as Node3D).position)
		var d := (into * (_eye - at)).normalized()
		if _dizzy > 0.25:
			d = (d.lerp(Vector3(sin(_clock * 7.0 + s * 1.3) * 0.5, cos(_clock * 7.0 + s) * 0.5, 1.0).normalized(), smoothstep(0.25, 0.6, _dizzy))).normalized()
		var side := clampf(atan2(d.x, maxf(d.z, 0.05)), -0.62, 0.62) - s * float(mood["cross"]) * 0.45 - s * 0.05
		var rise := clampf(asin(clampf(d.y, -1.0, 1.0)), -0.5, 0.5)
		eyes[i].basis = (Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, -rise)).scaled(Vector3.ONE * float(sheet["eyes"][0]["r"]))
		var lid := lids[i]
		var up: float = 0.98 - float(sheet["lid"]) * 1.35 + float(mood["up"]) + rise * 0.65 - _dizzy * 0.25 - _acting(&"strecken") * 1.0
		var low: float = 0.82 - float(mood["low"]) - rise * 0.35
		lid.set_shader_parameter("up", lerpf(up, -low * 0.55, shut))
		lid.set_shader_parameter("low", lerpf(low, low * 0.55, shut))
		lid.set_shader_parameter("tilt", mood["tilt"])
		irises[i].set_shader_parameter("pupil", mood["pupil"])
