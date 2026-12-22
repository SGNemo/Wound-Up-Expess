class_name Figure
extends Node3D
## Eine bewegte Gestalt. Von außen kommen nur Ort (position), Blickrichtung (heading) und
## ob sie sitzt; advance() rechnet daraus Schritte, Übergänge und Ruheposen.
##
## Jede Haltung setzt nur Ziele: Hüfte, Oberkörper, Blick, Hände. Federn ziehen die Figur
## dorthin, darum geht jede Bewegung fließend in die nächste über. Arme und Beine folgen
## den Händen und Füßen. Alles hier ist Zierde: eigener Zufall, nichts davon kennt die Simulation.

const Bone := Figures.Bone

## So viele Figuren machen höchstens zugleich eine große Geste, die anderen atmen nur.
const MAX_ACTING := 2
const UPPER_ARM := 0.288
const FORE_ARM := 0.256
const THIGH := 0.402
const SHIN := 0.392
const SEAT_DROP := 0.25  ## so viel tiefer sitzt die Hüfte
const HIDDEN := 0.001

enum { HIPS, TORSO, LOOK, HAND_L, HAND_R, FACE, HAT }  ## Ziele, FACE = Schultern, Lider, Ohren

## Gesten und wie gern sie die Figur macht. pace = wie schnell sie sich bewegt, calm =
## Sekunden zwischen zwei Gesten, glance = Sekunden zwischen zwei Blicken.
const TRAITS: Dictionary[StringName, Dictionary] = {
	&"stoker": {"pace": 13.0, "calm": 9.0, "glance": 3.2, "acts": {&"smoke": 3, &"drink": 2, &"adjust_hat": 2, &"wipe_mask": 2, &"check_watch": 2, &"stretch": 1}},
	&"barkeeper": {"pace": 15.0, "calm": 6.0, "glance": 2.4, "acts": {&"polish": 5, &"wipe_bar": 3, &"flip_coin": 2, &"sniff": 3}},
	&"crow": {"pace": 21.0, "calm": 11.0, "glance": 1.5, "acts": {&"smoke": 4, &"drink": 1, &"flip_coin": 3, &"adjust_hat": 2, &"sniff": 2}},
	&"pig": {"pace": 9.0, "calm": 10.0, "glance": 4.5, "acts": {&"drink": 4, &"pat_belly": 3, &"smoke": 1, &"check_watch": 1, &"adjust_hat": 1}},
	&"goat": {"pace": 12.0, "calm": 11.0, "glance": 3.4, "acts": {&"smoke": 4, &"stroke_beard": 4, &"drink": 1, &"stretch": 1}},
	&"fox": {"pace": 14.0, "calm": 10.0, "glance": 2.6, "acts": {&"smoke": 4, &"flip_coin": 3, &"adjust_hat": 2, &"drink": 1, &"check_watch": 1}},
	&"owl": {"pace": 8.0, "calm": 11.0, "glance": 3.8, "acts": {&"turn_head": 4, &"drink": 3, &"smoke": 2, &"check_watch": 2}},
}
const LENGTHS: Dictionary[StringName, float] = {
	&"smoke": 8.6, &"drink": 5.6, &"adjust_hat": 2.4, &"wipe_mask": 3.4, &"check_watch": 3.6, &"stretch": 3.6, &"polish": 8.0,
	&"wipe_bar": 5.0, &"flip_coin": 5.2, &"sniff": 2.4, &"pat_belly": 3.2, &"stroke_beard": 4.2, &"turn_head": 4.6,
	&"cheer": 2.6, &"nod": 1.6, &"slump": 2.8, &"snort": 2.0, &"serve": 2.4, &"throw": 1.3,
}
const BOTH_HANDS: Array[StringName] = [&"stretch", &"polish"]

static var _acting: Array[Figure] = []

var type: StringName
var heading := 0.0  ## Grad, 0 = zur Kamera
var seated := false
var bored := false  ## vermisst sein Spiel: sieht sich um, statt zuzuschauen
var still := false  ## keine eigenen Gesten
var strides := 1.0  ## Schrittlänge, für kleinere Maßstäbe

var _body: Figures.Body
var _traits: Dictionary
var _skeleton := Skeleton3D.new()
var _rests: PackedVector3Array
var _random := RandomNumberGenerator.new()
var _clock := 0.0

var _goal := PackedVector3Array()
var _now := PackedVector3Array()
var _speed := PackedVector3Array()

var _last := Vector3.INF
var _walk := 0.0  ## 0 = steht, 1 = geht
var _stride := 0.0
var _phase := 0.0
var _turning := 0.0
var _sit := 0.0
var _shift := 0.0  ## Standbein

var _act := &""
var _act_time := 0.0
var _act_side := 1
var _wait := 0.0
var _puffed := 0
var _strength := 0.0

var _glance := Vector2.ZERO
var _next_glance := 0.0
var _blink := 0.0
var _target := Vector3.INF  ## worauf sie schaut, im Raum
var _watching := 0.0
var _stare := Vector3.ZERO
var _stare_from := 0.0
var _stare_to := 0.0
var _hold: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## im Raum
var _hold_goal := PackedFloat32Array([0.0, 0.0])
var _hold_weight := PackedFloat32Array([0.0, 0.0])
var _at_mouth := PackedFloat32Array([0.0, 0.0])  ## Anteil, je Hand
var _prop := PackedFloat32Array([0.0, 0.0, 0.0])  ## Größe: Rauchzeug, Getränk, Knopf
var _prop_goal := PackedFloat32Array([0.0, 0.0, 0.0])
var _tip := 0.0  ## Neigung des Glases
var _coin := Vector3.ZERO
var _head := Transform3D.IDENTITY


## in_house: steht draußen im Haus statt im Waggon und bekommt dessen Licht.
func _init(new_type: StringName, in_house := false) -> void:
	type = new_type
	_body = Figures.body(type)
	_rests = _body.rests
	_traits = TRAITS.get(type, TRAITS[&"crow"])
	_wait = _random.randf_range(1.0, 1.0 + _traits["calm"])
	_clock = _random.randf() * 60.0
	_shift = 1.0 if _random.randf() < 0.5 else -1.0
	for list: PackedVector3Array in [_goal, _now, _speed]:
		list.resize(HAT + 1)
	for bone in Bone.size():
		_skeleton.add_bone(Bone.find_key(bone))
		_skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, _rests[bone]))
	add_child(_skeleton)
	var instance := MeshInstance3D.new()
	instance.mesh = _body.mesh
	instance.skin = _body.skin
	instance.material_override = Patina.material(Patina.Use.FIGURE_HOUSE if in_house else Patina.Use.FIGURE)
	if not in_house:
		instance.layers = Patina.INSIDE_LAYER
	instance.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.6, 2))
	_skeleton.add_child(instance)
	instance.skeleton = ^".."
	settle()


func _exit_tree() -> void:
	_acting.erase(self)


## Springt ohne Übergang in die Haltung, die gerade gilt.
func settle() -> void:
	rotation.y = deg_to_rad(heading)
	_sit = float(seated)
	_last = position
	_walk = 0.0
	_rest()
	_now = _goal.duplicate()
	_speed.fill(Vector3.ZERO)
	_pose()


## Hand auf etwas legen, zum Beispiel einen Hebel: Ort im Raum, weight 0 lässt los.
## side: 0 = links aus Sicht der Kamera, 1 = rechts.
func hold(side: int, place: Vector3, weight := 1.0) -> void:
	_hold[side] = place
	_hold_goal[side] = weight


func release(side: int) -> void:
	_hold_goal[side] = 0.0


## Hinschauen, bis die Sekunden um sind. Ort im Raum.
func watch(place: Vector3, seconds := 0.3) -> void:
	_target = place
	_watching = seconds


## Dreht nach delay Sekunden den Kopf dorthin, egal was am Tisch gerade läuft.
func stare(place: Vector3, delay: float, seconds: float) -> void:
	_stare = place
	_stare_from = _clock + delay
	_stare_to = _stare_from + seconds


## Gewinn (über 0) oder Verlust (unter 0), ±1 ist ein großer.
func react(strength: float) -> void:
	if _walk > 0.3 or is_zero_approx(strength):
		return
	_strength = absf(strength)
	if strength > 0.0:
		perform(&"cheer" if strength > 0.45 else &"nod")
	else:
		perform(&"snort" if type in [&"pig", &"goat"] else &"slump")


## Steht oder sitzt, wo sie hin sollte.
func is_settled() -> bool:
	return _walk < 0.1 and absf(_sit - float(seated)) < 0.05


## Steht auf den Füßen und kann losgehen.
func is_up() -> bool:
	return _sit < 0.25


func is_acting() -> bool:
	return _act != &""


## Ort eines Gelenks in Figurmaßen.
func joint(bone: Bone) -> Vector3:
	return _skeleton.get_bone_pose_position(bone)


## Spielt eine Geste aus LENGTHS, was gerade läuft, bricht weich ab.
func perform(act: StringName) -> void:
	_stop()
	_act = act
	_act_time = 0.0
	_puffed = 0
	# Die Hand, die gerade nichts hält.
	_act_side = 1 if _hold_goal[0] > 0.0 else 0 if _hold_goal[1] > 0.0 else _random.randi() % 2
	_acting.append(self)


func _stop() -> void:
	_act = &""
	_wait = _traits["calm"] * _random.randf_range(0.6, 1.5)
	_acting.erase(self)


func advance(delta: float) -> void:
	delta = minf(delta, 0.1)
	if delta <= 0.0:
		return
	_clock += delta
	_measure(delta)
	_think(delta)
	_rest()
	if _act != &"":
		_act_time += delta
		if _act_time >= LENGTHS[_act] or _walk > 0.5:
			_stop()
		else:
			call("_do_%s" % _act, _act_time)
	_spring(delta)
	_pose()


## Schritte folgen aus dem Weg, den die Figur wirklich zurücklegt. So rutscht kein Fuß.
func _measure(delta: float) -> void:
	var way := position - _last if _last.is_finite() else Vector3.ZERO
	_last = position
	var dist := Vector2(way.x, way.z).length() / strides
	if dist > 0.6:
		dist = 0.0
	var pace := dist / delta
	_walk = lerpf(_walk, clampf(pace / 0.9, 0.0, 1.0), 1.0 - exp(-9.0 * delta))
	if pace > 0.1:
		_stride = lerpf(_stride, 0.62 + 0.27 * pace, 1.0 - exp(-8.0 * delta))
	var turn := angle_difference(rotation.y, deg_to_rad(heading))
	var step := turn * (1.0 - exp(-7.0 * delta))
	rotation.y += step
	_turning = lerpf(_turning, clampf(absf(step) / delta * 0.6, 0.0, 1.0) * (1.0 - _sit), 1.0 - exp(-10.0 * delta))
	_phase = fposmod(_phase + dist / maxf(_stride, 0.6) + absf(step) * 0.22 * (1.0 - _walk), 1.0)
	_sit = move_toward(_sit, float(seated), delta * (1.5 if seated else 1.9))


func _think(delta: float) -> void:
	_watching = maxf(0.0, _watching - delta)
	_next_glance -= delta
	if _next_glance <= 0.0:
		var every: float = _traits["glance"]
		_next_glance = every * _random.randf_range(0.5, 1.6)
		var wide := 1.0 if bored else 0.45
		_glance = Vector2(_random.randf_range(-0.9, 0.9) * wide, _random.randf_range(-0.12, 0.2))
		if _random.randf() < 0.35:
			_glance *= 0.2
		if _random.randf() < 0.3 and _act == &"" and _walk < 0.1:
			_shift = -_shift
	_blink -= delta
	if _blink < -0.13:
		_blink = _random.randf_range(1.8, 6.0)
	if _act != &"" or still or _walk > 0.05 or absf(_sit - float(seated)) > 0.01:
		return
	_wait -= delta
	if _wait > 0.0 or _acting.size() >= MAX_ACTING:
		return
	var acts: Dictionary = _traits["acts"]
	var sum := 0
	for weight: int in acts.values():
		sum += weight
	var pick := _random.randi_range(1, sum)
	for act: StringName in acts:
		pick -= acts[act]
		if pick <= 0:
			if act in BOTH_HANDS and _hold_goal[0] + _hold_goal[1] > 0.0:
				_wait = 1.0
				return
			perform(act)
			return


# --- Haltungen: setzen nur Ziele -------------------------------------------------


func _rest() -> void:
	var sit := smoothstep(0.0, 1.0, _sit)
	var rise := sin(_sit * PI)  # beim Hinsetzen und Aufstehen beugt man sich vor
	var breath := sin(_clock * 1.5)
	var weight := _shift * (1.0 - sit) * (1.0 - _walk)
	var swing := sin(_phase * TAU) * _walk
	var bounce := cos(_phase * TAU * 2.0) * _walk
	_goal[HIPS] = Vector3(0.028 * weight + 0.018 * swing, -0.012 - SEAT_DROP * sit - 0.03 * _walk - 0.022 * bounce, -0.05 * rise)
	_goal[TORSO] = Vector3(0.05 * sit + 0.42 * rise + 0.09 * _walk + 0.012 * breath, -0.13 * swing, -0.045 * weight - 0.03 * swing)
	var aim := Vector3(0.04 + _glance.y, _glance.x, _glance.x * -0.12) * (1.0 - 0.8 * _walk)
	if type == &"crow":
		aim.z += 0.22 * signf(_glance.x) * minf(absf(_glance.x) * 2.0, 1.0)
	# Wer mit dem Rücken zum Gang sitzt, schaut zwischendurch halb in den Waggon.
	aim.y += angle_difference(deg_to_rad(heading), 0.0) * 0.28 * sit
	if _clock > _stare_from and _clock < _stare_to:
		aim = _aim_at(_stare)
	elif _watching > 0.0:
		aim = _aim_at(_target)
	aim.x += 0.012 * breath + 0.25 * rise
	_goal[LOOK] = aim
	_goal[TORSO].y += aim.y * 0.22 * (1.0 - _walk)
	for side in 2:
		var out := side * 2.0 - 1.0
		var hang := Vector3(out * (0.285 + 0.01 * breath), 0.875 + 0.004 * breath, 0.07 + 0.02 * weight * out)
		hang += Vector3(-out * 0.03, 0.05 * absf(swing), -out * 0.24 * swing)
		var lap := Vector3(out * 0.15, 0.80, 0.27)
		_goal[HAND_L + side] = hang.lerp(lap, sit)
	var lid := 1.0 if _blink > 0.0 else 0.08
	_goal[FACE] = Vector3(0.006 * breath, lid, 0.0)
	_goal[HAT] = Vector3.ZERO
	_at_mouth.fill(0.0)
	_prop_goal.fill(0.0)
	_tip = 0.0


func _aim_at(place: Vector3) -> Vector3:
	var way := transform.affine_inverse() * place - _head.origin
	var limit := 2.4 if type == &"owl" else 1.25
	return Vector3(clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -0.6, 0.6), clampf(atan2(way.x, way.z), -limit, limit), 0.0)


## 0 → 1 → 0 zwischen from und to.
static func _span(t: float, from: float, to: float, fade := 0.4) -> float:
	return smoothstep(from, from + fade, t) * (1.0 - smoothstep(to - fade, to, t))


func _bring(side: int, place: Vector3, weight: float) -> void:
	_goal[HAND_L + side] = _goal[HAND_L + side].lerp(place, weight)


func _out() -> float:
	return _act_side * 2.0 - 1.0


## Ort am Kopf in Figurmaßen, folgt dem Kopf.
func _by_head(place: Vector3) -> Vector3:
	return _head * place


func _pocket() -> Vector3:
	return Vector3(_out() * 0.05, 1.2 - SEAT_DROP * _sit, 0.2)


func _puff(count: int, way: Vector3, size := 0.26, strength := 0.5) -> void:
	if _puffed >= count or not is_inside_tree():
		return
	_puffed += 1
	var room := get_parent_node_3d()
	var vent := _body.vents[_puffed % _body.vents.size()]
	var here := transform * _head
	if room != null:
		Breath.of(room).puff(here * vent, here.basis * (way + Vector3(signf(vent.x) * 0.1, 0, 0)), size * scale.x, 2.6, strength)


## Aus der Tasche, zwei Züge, dazwischen ausatmen, am Ende weggeschnippt.
func _do_smoke(t: float) -> void:
	var side := _act_side
	_prop_goal[0] = float(t > 0.5 and t < 8.2)
	_bring(side, _pocket(), _span(t, 0.0, 0.95, 0.35))
	var low := Vector3(_out() * 0.27, 1.13 - SEAT_DROP * _sit, 0.3)
	_bring(side, low, _span(t, 0.75, 8.5, 0.4))
	var drag := maxf(_span(t, 1.0, 2.6), _span(t, 5.0, 6.5))
	_at_mouth[side] = drag
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.08, -_out() * 0.05, 0), drag)
	_goal[FACE].x += 0.02 * drag
	_goal[FACE].y *= 1.0 - 0.45 * drag
	var blow := maxf(_span(t, 2.8, 4.4), _span(t, 6.7, 8.2))
	_goal[LOOK] += Vector3(-0.28, -_out() * 0.25, 0) * blow
	_goal[TORSO].x -= 0.05 * blow
	if t > 3.05:
		_puff(1 + int((t - 3.05) / 0.17) if t < 5.0 else 6, Vector3(0, 0.02, 0.42))
	if t > 6.95:
		_puff(6 + 1 + int((t - 6.95) / 0.17) if t < 7.9 else 12, Vector3(0, 0.02, 0.42))


func _do_drink(t: float) -> void:
	var side := _act_side
	_prop_goal[1] = float(t > 0.45 and t < 5.0)
	_bring(side, _pocket() + Vector3(_out() * 0.08, -0.12, 0), maxf(_span(t, 0.0, 0.95, 0.35), _span(t, 4.4, 5.5, 0.35)))
	_bring(side, Vector3(_out() * 0.2, 1.2 - SEAT_DROP * _sit, 0.33), _span(t, 0.75, 4.7, 0.35))
	var sip := _span(t, 1.2, 3.7, 0.5)
	_at_mouth[side] = sip
	_tip = _span(t, 1.6, 3.5, 0.5)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(-0.42 * _tip, 0, 0), sip)
	_goal[TORSO].x -= 0.09 * _tip
	_goal[LOOK].x += 0.16 * _span(t, 3.7, 4.6, 0.3)
	_goal[LOOK].z += 0.1 * sin(t * 16.0) * _span(t, 3.8, 4.5, 0.2)


func _do_adjust_hat(t: float) -> void:
	var up := _span(t, 0.1, 2.1, 0.5)
	_bring(_act_side, _by_head(Vector3(_out() * 0.1, 0.23, 0.16)), up)
	var lift := _span(t, 0.75, 1.6, 0.25)
	_goal[HAT] = Vector3(-0.3 * lift, 0.045 * lift, 0)
	_goal[LOOK].x += 0.2 * up


## Beschlagene Gläser: mit dem Ärmel darüber.
func _do_wipe_mask(t: float) -> void:
	var up := _span(t, 0.1, 3.1, 0.5)
	_bring(_act_side, _by_head(Vector3(0.06 * sin(t * 9.0) * _out(), 0.03, 0.2)), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.22, 0.1 * sin(t * 9.0), 0), up)


func _do_check_watch(t: float) -> void:
	var up := _span(t, 0.1, 3.0, 0.5)
	_bring(_act_side, Vector3(_out() * 0.07, 1.27 - SEAT_DROP * _sit, 0.34), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.5, _out() * 0.12, 0), up)
	_prop_goal[2] = float(t > 0.35 and t < 2.9)
	_coin = Vector3(0, 0.05, 0.02)
	_goal[LOOK].y += 0.2 * sin(t * 6.0) * _span(t, 2.4, 3.5, 0.2)


func _do_stretch(t: float) -> void:
	var up := _span(t, 0.1, 3.2, 0.9)
	for side in 2:
		_bring(side, Vector3((side * 2.0 - 1.0) * 0.3, 1.2 - SEAT_DROP * _sit, -0.16), up)
	_goal[TORSO].x -= 0.2 * up
	_goal[LOOK].x -= 0.35 * up
	_goal[FACE].x += 0.03 * up
	_goal[FACE].y *= 1.0 - 0.7 * up


## Knopf hochschnippen, hinterherschauen, fangen, nachsehen.
func _do_flip_coin(t: float) -> void:
	var up := _span(t, 0.1, 4.8, 0.45)
	var at := Vector3(_out() * 0.17, 1.14 - SEAT_DROP * _sit, 0.36)
	_bring(_act_side, at, up)
	_prop_goal[2] = float(t > 0.4 and t < 4.6)
	_coin = Vector3(0, 0.045, 0.02)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.32, _out() * 0.2, 0), up)
	for start: float in [1.0, 2.1]:
		var fly := (t - start) / 0.8
		if fly > -0.15 and fly < 1.15:
			_goal[HAND_L + _act_side].y += 0.09 * maxf(0.0, 1.0 - absf(fly * 6.0))
		if fly > 0.0 and fly < 1.0:
			var arc := 4.0 * fly * (1.0 - fly)
			_coin.y += 0.6 * arc
			_goal[LOOK].x -= 0.5 * arc
	_goal[LOOK].z += 0.14 * _span(t, 3.1, 4.4)


## Kurze, schnelle Rucke mit der Nase.
func _do_sniff(t: float) -> void:
	var up := _span(t, 0.0, 2.2, 0.3)
	_goal[LOOK] += Vector3(-0.12 + 0.07 * sin(t * 19.0), 0.35 * sin(t * 2.6), 0.08 * sin(t * 5.0)) * up
	_goal[TORSO].x += 0.12 * up
	_goal[FACE].z = 0.3 * up * sin(t * 23.0)


func _do_pat_belly(t: float) -> void:
	var up := _span(t, 0.1, 2.9, 0.5)
	_bring(_act_side, Vector3(_out() * 0.08, 1.0 - SEAT_DROP * _sit, 0.25 + 0.035 * absf(sin(t * 6.5))), up)
	_goal[TORSO].x -= 0.13 * up
	_goal[LOOK].x += 0.12 * up


func _do_stroke_beard(t: float) -> void:
	var up := _span(t, 0.1, 3.9, 0.5)
	_bring(_act_side, _by_head(Vector3(_out() * 0.02, -0.21 - 0.05 * sin(t * 4.2), 0.17)), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(-0.05, _out() * -0.22, 0.12 * _out()), up)
	_goal[FACE].y *= 1.0 - 0.5 * up


## Die Eule dreht den Kopf bis nach hinten, der Rest bleibt sitzen.
func _do_turn_head(t: float) -> void:
	var far := _span(t, 0.1, 4.2, 0.9)
	var torso := _goal[TORSO].y
	_goal[LOOK] = Vector3(0.02, _out() * 2.75 * far, 0.12 * _span(t, 1.6, 2.8, 0.3))
	_goal[TORSO].y = torso


func _do_cheer(t: float) -> void:
	var up := _span(t, 0.0, 2.3, 0.35)
	var pump := absf(sin(t * 7.0)) * _span(t, 0.3, 1.9, 0.3)
	var big := smoothstep(0.6, 0.95, _strength)
	for side in 2:
		var share := up if side == _act_side else up * big
		if _hold_goal[side] <= 0.0 or big > 0.5:
			_bring(side, Vector3((side * 2.0 - 1.0) * 0.3, 1.72 + 0.1 * pump - SEAT_DROP * _sit, 0.2), share)
	_goal[HIPS].y += (0.012 + 0.03 * big) * pump
	_goal[TORSO].x -= 0.1 * up
	_goal[LOOK].x -= 0.22 * up
	_goal[FACE].z = 0.25 * up


func _do_nod(t: float) -> void:
	var up := _span(t, 0.0, 1.5, 0.3)
	_goal[LOOK].x += 0.2 * absf(sin(t * 5.0)) * up
	_goal[FACE].x += 0.015 * up


func _do_slump(t: float) -> void:
	var down := _span(t, 0.0, 2.6, 0.6)
	_goal[TORSO].x += 0.17 * down * _strength
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.42, 0.22 * sin(t * 4.5) * _span(t, 0.5, 2.0), 0), down * _strength)
	_goal[FACE] += Vector3(-0.03, 0, -0.35) * down
	_goal[FACE].y *= 1.0 - 0.4 * down


## Schwein und Ziege schnauben, statt zu seufzen.
func _do_snort(t: float) -> void:
	var up := _span(t, 0.0, 1.8, 0.3)
	_goal[TORSO].x += 0.1 * up
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.25 - 0.2 * _span(t, 0.0, 0.6, 0.25), 0.16 * sin(t * 11.0), 0), up)
	_goal[FACE].x += 0.03 * up
	if t > 0.6:
		_puff(4, Vector3(0, -0.12, 0.3), 0.16, 0.4)


## Glas in der einen Hand, Lappen in der anderen, zum Schluss gegen das Licht halten.
func _do_polish(t: float) -> void:
	var up := _span(t, 0.0, 7.8, 0.5)
	var light := _span(t, 5.2, 7.2, 0.6)
	_prop_goal[0] = float(t > 0.35 and t < 7.5)
	_prop_goal[1] = _prop_goal[0]
	var glass := Vector3(_out() * -0.09, 1.2, 0.3).lerp(Vector3(_out() * -0.15, 1.56, 0.4), light)
	_bring(1 - _act_side, glass, up)
	var rub := Vector3(sin(t * 7.0) * 0.03, cos(t * 7.0) * 0.045 + 0.06, 0.02)
	_bring(_act_side, (glass + rub + Vector3(_out() * 0.07, 0, 0.04)).lerp(Vector3(_out() * 0.18, 1.1, 0.28), light), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.38, _out() * -0.12, 0.0), up * (1.0 - light))
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(-0.1, _out() * -0.28, 0.14 * _out()), light)


func _do_wipe_bar(t: float) -> void:
	var up := _span(t, 0.0, 4.7, 0.5)
	_prop_goal[0] = float(t > 0.3 and t < 4.5)
	_bring(_act_side, Vector3(_out() * 0.12 + 0.2 * sin(t * 3.4), 1.17, 0.42 + 0.04 * cos(t * 6.8)), up)
	_goal[TORSO] += Vector3(0.2, 0.12 * sin(t * 3.4), 0) * up
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.42, 0.25 * sin(t * 3.4), 0), up)


## Ausholen und die Kugel ins Rad schnippen.
func _do_throw(t: float) -> void:
	var up := _span(t, 0.0, 1.25, 0.25)
	var snap := smoothstep(0.38, 0.55, t)
	_bring(_act_side, Vector3(_out() * 0.3, 1.25, 0.12).lerp(Vector3(_out() * 0.12, 1.42, 0.5), snap), up)
	_goal[TORSO] += Vector3(0.16 * snap, _out() * 0.35 * (1.0 - 2.0 * snap), 0) * up


## Glas über die Theke schieben.
func _do_serve(t: float) -> void:
	_prop_goal[1] = float(t > 0.25 and t < 1.9)
	var push := smoothstep(0.7, 1.3, t)
	_bring(_act_side, Vector3(_out() * 0.12, 1.16, 0.26 + 0.24 * push), _span(t, 0.0, 2.2, 0.35))
	_goal[TORSO].x += 0.16 * push * (1.0 - smoothstep(1.7, 2.2, t))
	_goal[LOOK].x += 0.2 * _span(t, 1.3, 2.1, 0.25)


# --- Bewegung: Federn, dann Gelenke ----------------------------------------------


func _spring(delta: float) -> void:
	var pace: float = _traits["pace"]
	# Höchstens 1/60 je Schritt, damit es bei wenigen Bildern nicht aufschaukelt.
	var steps := maxi(1, ceili(delta * 60.0 - 0.1))
	var dt := delta / steps
	for i in _goal.size():
		var stiff := pace
		var damp := 0.86
		match i:
			HIPS, TORSO:
				stiff = lerpf(pace * 0.75, 22.0, _walk)
				damp = 0.9
			HAND_L, HAND_R:
				stiff = lerpf(pace, 24.0, _walk)
			LOOK:
				stiff = pace * 0.95
			FACE:
				stiff = 40.0
				damp = 1.0
			HAT:
				stiff = 26.0
		var now := _now[i]
		var speed := _speed[i]
		for step in steps:
			speed += ((_goal[i] - now) * stiff * stiff - speed * 2.0 * damp * stiff) * dt
			now += speed * dt
		_now[i] = now
		_speed[i] = speed
	var ease_hold := 1.0 - exp(-9.0 * delta)
	for side in 2:
		_hold_weight[side] = lerpf(_hold_weight[side], _hold_goal[side] if _walk < 0.5 else 0.0, ease_hold)
	var ease_prop := 1.0 - exp(-14.0 * delta)
	for i in 3:
		_prop[i] = lerpf(_prop[i], _prop_goal[i], ease_prop)


func _pose() -> void:
	var torso := _now[TORSO]
	var hips_turn := Basis.from_euler(torso * Vector3(0.3, 0.35, 0.4))
	var hips := _rests[Bone.HIPS] + _now[HIPS]
	var chest_turn := Basis.from_euler(torso)
	var chest := hips + hips_turn * (_rests[Bone.CHEST] - _rests[Bone.HIPS])
	var neck := chest + chest_turn * (_rests[Bone.HEAD] - _rests[Bone.CHEST])
	var head_turn := Basis.from_euler(_now[LOOK])
	_head = Transform3D(head_turn, neck + head_turn * (Figures.HEAD - _rests[Bone.HEAD]))
	var swell := 1.0 + 0.012 * sin(_clock * 1.5)
	_place(Bone.HIPS, hips_turn, hips)
	_place(Bone.CHEST, chest_turn * Basis.from_scale(Vector3(swell, 1.0, swell * swell)), chest)
	_place(Bone.HEAD, head_turn, neck)
	var face := _now[FACE]
	_place(Bone.EYES, head_turn * Basis.from_scale(Vector3(1.0, clampf(face.y, 0.08, 1.2), 1.0)), _on_head(neck, head_turn, Bone.EYES))
	for side in 2:
		var out := side * 2.0 - 1.0
		_place(Bone.EAR_L + side, head_turn * Basis.from_euler(Vector3(-face.z * 0.6, 0, out * face.z)), _on_head(neck, head_turn, Bone.EAR_L + side))
	_place(Bone.HAT, head_turn * Basis.from_euler(Vector3(_now[HAT].x, 0, 0)), _on_head(neck, head_turn, Bone.HAT) + head_turn * Vector3(0, _now[HAT].y, 0))
	_pose_legs(hips, hips_turn)
	_pose_arms(chest, chest_turn, face.x)


func _on_head(neck: Vector3, turn: Basis, bone: Bone) -> Vector3:
	return neck + turn * (_rests[bone] - _rests[Bone.HEAD])


func _pose_legs(hips: Vector3, turn: Basis) -> void:
	var sit := smoothstep(0.0, 1.0, _sit)
	var moving := maxf(_walk, _turning)
	var reach := _stride * 0.27 * _walk
	for side in 2:
		var out := side * 2.0 - 1.0
		var joint := hips + turn * (_rests[Bone.LEG_L + side] - _rests[Bone.HIPS])
		var stand := Vector3(out * 0.12, 0.09, 0.03 * out * _shift)
		var pitch := 0.0
		if moving > 0.01:
			var way := fposmod(_phase + 0.5 * side, 1.0)
			var lift := 0.0
			var along := 0.0
			if way < 0.54:  # Fuß steht, der Körper zieht darüber
				var part := way / 0.54
				along = lerpf(1.0, -1.0, part)
				lift = 0.07 * smoothstep(0.62, 1.0, part)
				pitch = 0.75 * smoothstep(0.55, 1.0, part) - 0.22 * smoothstep(0.2, 0.0, part)
			else:
				var part := (way - 0.54) / 0.46
				along = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, part))
				lift = 0.07 * (1.0 - part) + 0.13 * sin(part * PI)
				pitch = lerpf(0.75, -0.22, smoothstep(0.0, 0.85, part))
			stand.x = lerpf(stand.x, out * 0.085, _walk)
			stand.z = lerpf(stand.z, along * reach, _walk)
			stand.y += lift * moving
			pitch *= moving * lerpf(0.4, 1.0, _walk)
		# Auf dem Hocker baumeln die Füße knapp über dem Boden, ab und zu wippt einer.
		var swing := maxf(0.0, sin(_clock * 0.31 + side * 2.4)) * sin(_clock * 5.2) * (0.05 if bored else 0.025)
		var foot := stand.lerp(Vector3(out * 0.135, 0.31, 0.4 + swing), sit)
		pitch = lerpf(pitch, 0.15 - swing * 4.0, sit)
		var fore := Vector3(out * 0.12, 0.25, 1.0)
		foot = _limb(Bone.LEG_L + side, Bone.SHIN_L + side, joint, foot, THIGH, SHIN, fore, _rests[Bone.FOOT_L + side])
		# Der Mantel folgt dem Schenkel nach vorn fast ganz, nach hinten nur halb. Im Sitzen liegt er darauf.
		var thigh := Basis(_skeleton.get_bone_pose_rotation(Bone.LEG_L + side))
		_place(Bone.SKIRT_L + side, turn.slerp(thigh, lerpf(0.93 if foot.z > joint.z else 0.5, 0.97, sit)) * Basis.from_scale(Vector3(1.0, lerpf(1.0, 0.86, sit), 1.0)), joint)
		_place(Bone.FOOT_L + side, Basis.from_euler(Vector3(pitch, out * 0.06, 0)), foot)


func _pose_arms(chest: Vector3, turn: Basis, shrug: float) -> void:
	var back: Transform3D
	for side in 2:
		var out := side * 2.0 - 1.0
		var joint := chest + turn * (_rests[Bone.ARM_L + side] + Vector3(0, shrug, 0) - _rests[Bone.CHEST])
		var hand := _now[HAND_L + side]
		var taken := _hold_weight[side] * (1.0 - _at_mouth[side])
		if taken > 0.01:
			back = transform.affine_inverse()
			hand = hand.lerp(back * _hold[side], smoothstep(0.0, 1.0, taken))
		var sip := _at_mouth[side]
		var smoking := _prop_goal[0] > 0.0 and _prop_goal[1] <= 0.0
		if sip > 0.0:
			var grip := Vector3(out * 0.028, -0.035, 0.05) if smoking else _drink_basis() * Vector3(0, -_drink_length(), 0) + Vector3(out * 0.045, -0.02, 0.0)
			hand = hand.lerp(_head * (_body.mouth + grip), smoothstep(0.0, 1.0, sip))
		var pole := turn * Vector3(out * 0.55, -0.6, -0.75).lerp(Vector3(out * 0.9, -0.75, 0.1), sip)
		hand = _limb(Bone.ARM_L + side, Bone.FORE_L + side, joint, hand, UPPER_ARM, FORE_ARM, pole, _rests[Bone.HAND_L + side])
		var fore := _skeleton.get_bone_pose_rotation(Bone.FORE_L + side)
		_place(Bone.HAND_L + side, Basis(fore), hand)
		if side == _act_side:
			_pose_props(hand, Basis(fore), sip, smoking, out)
		elif type == &"barkeeper" and _act == &"polish":
			_set_prop(Bone.DRINK, Basis.from_euler(Vector3(0.1, 0, out * 0.2)), hand + Vector3(out * -0.05, 0.03, 0.05), _prop[1])


func _drink_length() -> float:
	return 0.165 if type == &"stoker" else 0.06 if type in [&"pig", &"owl"] else 0.105


## Lage des Getränks am Kopf, wenn es angesetzt ist: Öffnung zum Mund.
func _drink_basis() -> Basis:
	if type in [&"pig", &"owl"]:
		return Basis.from_euler(Vector3(lerpf(-0.3, -0.95, _tip), 0, 0))
	return Basis.from_euler(Vector3(lerpf(-0.9, -1.55, _tip), 0, 0))


func _pose_props(hand: Vector3, fore: Basis, sip: float, smoking: bool, out: float) -> void:
	var grip := hand + fore * Vector3(-out * 0.02, -0.06, 0.03)
	if type == &"barkeeper":
		_set_prop(Bone.SMOKE, Basis.from_euler(Vector3(-0.4, 0, 0)), grip, _prop[0])
		if _act != &"polish":
			_set_prop(Bone.DRINK, Basis.IDENTITY, hand + Vector3(-out * 0.04, 0.02, 0.05), _prop[1])
	else:
		var near := smoothstep(0.0, 1.0, sip)
		# Zigarette: unten zwischen den Fingern, oben gerade aus dem Mund.
		var low := Transform3D(Basis.from_euler(Vector3(-0.5, out * 0.5, 0)), grip)
		var high := _head * Transform3D(Basis.from_euler(Vector3(0.12, 0, 0)), _body.mouth + Vector3(0, 0, 0.045))
		var held := low.interpolate_with(high, near if smoking else 0.0)
		_set_prop(Bone.SMOKE, held.basis, held.origin, _prop[0])
		var turned := _drink_basis()
		low = Transform3D(Basis.from_euler(Vector3(0.05, 0, -out * 0.08)), hand + Vector3(-out * 0.045, 0.02, 0.045))
		high = _head * Transform3D(turned, _body.mouth - turned.y * _drink_length())
		held = low.interpolate_with(high, 0.0 if smoking else near)
		_set_prop(Bone.DRINK, held.basis, held.origin, _prop[1])
	var spin := Vector3(_clock * 17.0, 0, 0) if _coin.y > 0.08 else Vector3(-0.6, 0, 0)
	_set_prop(Bone.COIN, Basis.from_euler(spin), hand + _coin, _prop[2])


func _set_prop(bone: Bone, turn: Basis, at: Vector3, size: float) -> void:
	_place(bone, turn * Basis.from_scale(Vector3.ONE * maxf(size, HIDDEN)), at if size > 0.02 else _rests[Bone.CHEST])


## Zwei Knochen bis zum Ziel, das Gelenk dazwischen knickt Richtung pole. Liefert das Ende.
func _limb(upper: Bone, lower: Bone, joint: Vector3, goal: Vector3, a: float, b: float, pole: Vector3, end_rest: Vector3) -> Vector3:
	var way := goal - joint
	var dist := clampf(way.length(), absf(a - b) + 0.01, a + b - 0.002)
	var dir := way.normalized() if way.length_squared() > 1e-6 else Vector3.DOWN
	var side := (pole - dir * pole.dot(dir)).normalized()
	var along := (a * a - b * b + dist * dist) / (2.0 * dist)
	var middle := joint + dir * along + side * sqrt(maxf(0.0, a * a - along * along))
	var end := joint + dir * dist
	var hinge := dir.cross(side)
	var rest := _rest_frames(upper, lower, end_rest, pole)
	_place(upper, _frame(middle - joint, hinge) * rest[0], joint)
	_place(lower, _frame(end - middle, hinge) * rest[1], middle)
	return end


static func _frame(dir: Vector3, hinge: Vector3) -> Basis:
	var y := dir.normalized()
	return Basis(hinge, y, hinge.cross(y))


## Umkehrung der Rahmen in Ruhe, je Glied nur einmal gerechnet.
func _rest_frames(upper: Bone, lower: Bone, end: Vector3, pole: Vector3) -> Array:
	if not _body.frames.has(upper):
		var joint := _rests[upper]
		var middle := _rests[lower]
		var dir := (end - joint).normalized()
		var bent := middle - joint
		var side := (bent - dir * bent.dot(dir)).normalized()
		if side.dot(pole) < 0.0 and side.dot(pole.normalized()) < -0.5:
			side = -side
		var hinge := dir.cross(side)
		_body.frames[upper] = [_frame(middle - joint, hinge).inverse(), _frame(end - middle, hinge).inverse()]
	return _body.frames[upper]


func _place(bone: Bone, turn: Basis, at: Vector3) -> void:
	_skeleton.set_bone_pose(bone, Transform3D(turn, at))
