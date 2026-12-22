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
const MAX_ACTING := 5
const UPPER_ARM := 0.288
const FORE_ARM := 0.256
const THIGH := 0.402
const SHIN := 0.392
const SEAT_DROP := 0.25  ## so viel tiefer sitzt die Hüfte
const HIDDEN := 0.001

enum { HIPS, TORSO, LOOK, HAND_L, HAND_R, FACE, HAT }  ## Ziele, FACE = Schultern, Lider, Ohren

## Weiter dreht niemand den Kopf gegen die Schultern (Bogenmaß), auch die Eule nicht.
const NECK := Vector2(0.55, 0.9)  ## nicken, drehen
const OWL_NECK := 1.2
const TWIST := 0.42  ## so weit helfen die Schultern mit

## Was eine Sorte ausmacht. acts = Gesten und wie gern sie die macht, pace = wie schnell sie
## sich bewegt, calm = Sekunden zwischen zwei Gesten, glance = Sekunden zwischen zwei Blicken,
## chatty = wie gern sie redet, down = wie schnell sie sich setzt, sit/stand = Ruhehaltungen,
## arms = was die Arme beim Gehen tun.
## gait: speed in m/s, step = Schrittlänge, sway = Wiegen, bob = Wippen, lean = Vorbeugen,
## swing = Armschwung, lift = Fußhöhe, wide = Spurbreite, peck = Kopfrucken.
const TRAITS: Dictionary[StringName, Dictionary] = {
	&"stoker": {"pace": 12.0, "calm": 9.0, "glance": 3.2, "chatty": 0.0, "down": 1.4,
		"acts": {&"smoke": 3, &"drink": 2, &"adjust_hat": 2, &"wipe_mask": 2, &"check_watch": 2, &"stretch": 1, &"rub_hands": 1, &"look_round": 1, &"read": 3, &"hum": 3, &"neck_roll": 2, &"tap_foot": 2, &"tie_shoe": 1, &"sigh": 1, &"scratch": 1},
		"sit": [&"lap"], "stand": [&"hang", &"hang", &"behind", &"hip"], "arms": [&"swing"],
		"gait": {"speed": 3.2, "step": 1.0, "sway": 1.0, "bob": 1.0, "lean": 0.09, "swing": 1.0, "lift": 1.0, "wide": 1.0, "peck": 0.0}},
	&"barkeeper": {"pace": 14.0, "calm": 6.0, "glance": 2.4, "chatty": 0.0, "down": 1.4,
		"acts": {&"polish": 5, &"wipe_bar": 3, &"flip_coin": 2, &"sniff": 3},
		"sit": [&"lap"], "stand": [&"hang"], "arms": [&"swing"],
		"gait": {"speed": 1.6, "step": 0.8, "sway": 1.0, "bob": 1.0, "lean": 0.1, "swing": 0.7, "lift": 1.0, "wide": 1.0, "peck": 0.0}},
	&"badger": {"pace": 9.0, "calm": 9.0, "glance": 3.8, "chatty": 0.0, "down": 1.1,
		"acts": {&"yawn": 4, &"scratch": 3, &"stretch": 2, &"sniff": 2, &"drink": 1, &"pat_belly": 1, &"smoke": 1, &"tinker": 6, &"hum": 3, &"neck_roll": 2, &"tap_foot": 2, &"sigh": 1},
		"sit": [&"belly", &"knees", &"lap"], "stand": [&"hip", &"belly"], "arms": [&"swing"],
		"gait": {"speed": 1.5, "step": 0.82, "sway": 2.0, "bob": 1.2, "lean": 0.14, "swing": 0.9, "lift": 0.8, "wide": 1.45, "peck": 0.0}},
	&"crow": {"pace": 14.0, "calm": 7.0, "glance": 1.9, "chatty": 0.8, "down": 1.7,
		"acts": {&"smoke": 4, &"drink": 1, &"flip_coin": 2, &"adjust_hat": 2, &"sniff": 2, &"count": 3, &"drum": 3, &"lean_in": 2, &"look_round": 2, &"shuffle": 4, &"tap_foot": 2, &"neck_roll": 1},
		"sit": [&"ledge", &"one", &"knees", &"lap"], "stand": [&"behind", &"pockets", &"ledge"], "arms": [&"pockets", &"swing", &"behind"],
		"gait": {"speed": 1.75, "step": 0.84, "sway": 0.6, "bob": 1.1, "lean": 0.17, "swing": 0.7, "lift": 1.25, "wide": 0.8, "peck": 1.0}},
	&"pig": {"pace": 8.5, "calm": 7.0, "glance": 4.0, "chatty": 1.0, "down": 1.05,
		"acts": {&"drink": 4, &"pat_belly": 3, &"smoke": 1, &"check_watch": 1, &"yawn": 2, &"knock": 3, &"scratch": 2, &"rub_hands": 2, &"eat": 5, &"doze": 1, &"hum": 2, &"sigh": 1},
		"sit": [&"knees", &"belly", &"ledge", &"one"], "stand": [&"belly", &"hip", &"ledge"], "arms": [&"swing", &"belly", &"swing"],
		"gait": {"speed": 1.25, "step": 0.86, "sway": 2.4, "bob": 1.35, "lean": -0.05, "swing": 0.85, "lift": 0.8, "wide": 1.55, "peck": 0.0}},
	&"goat": {"pace": 10.0, "calm": 8.0, "glance": 3.4, "chatty": 0.7, "down": 0.9,
		"acts": {&"smoke": 4, &"stroke_beard": 4, &"drink": 1, &"stretch": 1, &"yawn": 2, &"lean_in": 3, &"scratch": 1, &"count": 1, &"read": 3, &"doze": 2, &"sigh": 2, &"neck_roll": 1},
		"sit": [&"chin", &"one", &"lap", &"ledge"], "stand": [&"behind", &"ledge"], "arms": [&"behind", &"swing"],
		"gait": {"speed": 1.35, "step": 0.92, "sway": 0.8, "bob": 0.6, "lean": 0.24, "swing": 0.55, "lift": 0.65, "wide": 1.05, "peck": 0.0}},
	&"fox": {"pace": 11.5, "calm": 7.0, "glance": 2.8, "chatty": 0.9, "down": 1.35,
		"acts": {&"smoke": 4, &"flip_coin": 3, &"adjust_hat": 2, &"drink": 1, &"check_watch": 1, &"lean_in": 1, &"drum": 2, &"rub_hands": 2, &"look_round": 2, &"shuffle": 5, &"hum": 2, &"tap_foot": 2, &"tie_shoe": 1},
		"sit": [&"crossed", &"chin", &"one", &"lap"], "stand": [&"hip", &"crossed", &"pockets", &"ledge"], "arms": [&"pocket", &"swing", &"pockets"],
		"gait": {"speed": 1.65, "step": 1.08, "sway": 1.2, "bob": 0.75, "lean": 0.03, "swing": 0.9, "lift": 0.8, "wide": 0.75, "peck": 0.0}},
	&"owl": {"pace": 7.5, "calm": 8.0, "glance": 3.6, "chatty": 0.5, "down": 1.1,
		"acts": {&"turn_head": 3, &"drink": 3, &"smoke": 2, &"check_watch": 3, &"count": 2, &"yawn": 1, &"drum": 1, &"read": 4, &"doze": 2, &"neck_roll": 1, &"sigh": 1},
		"sit": [&"lap", &"belly", &"ledge", &"crossed"], "stand": [&"behind", &"belly", &"ledge"], "arms": [&"behind", &"belly"],
		"gait": {"speed": 1.2, "step": 0.74, "sway": 1.4, "bob": 0.5, "lean": -0.02, "swing": 0.5, "lift": 0.85, "wide": 1.15, "peck": 0.0}},
}
const LENGTHS: Dictionary[StringName, float] = {
	&"smoke": 8.6, &"drink": 5.6, &"adjust_hat": 2.4, &"wipe_mask": 3.4, &"check_watch": 3.6, &"stretch": 3.6, &"polish": 8.0,
	&"wipe_bar": 5.0, &"flip_coin": 5.2, &"sniff": 2.4, &"pat_belly": 3.2, &"stroke_beard": 4.2, &"turn_head": 5.6,
	&"cheer": 2.8, &"nod": 1.6, &"slump": 3.0, &"snort": 2.0, &"serve": 2.4, &"throw": 1.3,
	&"laugh": 2.6, &"shrug": 2.0, &"scratch": 2.8, &"yawn": 3.6, &"drum": 3.4, &"rub_hands": 2.8, &"warm": 4.6,
	&"lean_in": 3.8, &"look_round": 4.6, &"greet": 1.9, &"knock": 2.4, &"count": 4.4,
	&"doze": 9.0,
	&"read": 15.0, &"shuffle": 7.5, &"eat": 8.0, &"hum": 7.0, &"neck_roll": 4.0, &"tap_foot": 4.0, &"tie_shoe": 5.0, &"sigh": 3.2,
	&"tinker": 9.0, &"pour": 5.2, &"reach_shelf": 3.0, &"toast": 4.6, &"play_card": 4.6,
}
const BOTH_HANDS: Array[StringName] = [&"stretch", &"polish", &"shrug", &"rub_hands", &"warm", &"count", &"read", &"shuffle", &"tie_shoe", &"tinker", &"pour", &"play_card"]
## Wer etwas trägt, macht nur, was dazu passt oder die Hände frei lässt.
const CARRY_ACTS: Dictionary[StringName, Dictionary] = {
	&"food": {&"eat": 6, &"look_round": 1, &"sigh": 1},
	&"drink": {&"drink": 6, &"toast": 1, &"look_round": 1, &"hum": 1},
	&"cards": {&"play_card": 6, &"shuffle": 3, &"sigh": 1},
}
const ON_FEET: Array[StringName] = [&"tie_shoe"]  ## nur im Stehen
const AT_TABLE: Array[StringName] = [&"drum", &"lean_in", &"knock"]  ## nur wo man etwas vor sich hat
const ON_THE_WAY: Array[StringName] = [&"greet", &"adjust_hat", &"look_round", &"sniff"]  ## geht auch im Gehen

static var _acting: Array[Figure] = []
## Was die Fahrt mit allen im Zug macht, im Raum des Waggons: x längs, y quer. Etwa -1 bis 1.
static var ride := Vector2.ZERO

var type: StringName
var heading := 0.0  ## Grad, 0 = zur Kamera
var seated := false
var bored := false  ## vermisst sein Spiel: sieht sich um, statt zuzuschauen
var still := false  ## keine eigenen Gesten
var strides := 1.0  ## Schrittlänge, für kleinere Maßstäbe
var focus := Vector3.INF  ## worum es am Tisch geht, Ort im Raum
var carry := &""  ## Schlüssel aus CARRY_ACTS: Das hält sie auch beim Gehen in der Hand.
var loiters := false  ## dreht sich im Stehen auch mal weg, wenn lange nichts passiert
var ledge := Vector2.ZERO  ## Tischkante vor ihr: Abstand und Höhe, für aufgestützte Hände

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
var _spin := 0.0  ## Drehgeschwindigkeit
var _swivel := 0.0  ## so weit dreht sie sich auf ihrem Platz jemandem zu
var _gait: Dictionary
var _arms: StringName
var _own := 1.0  ## Eigenart: jede geht und sitzt ein wenig anders
var _seed := 0.0
var _posture := &"hang"
var _posture_side := 0
var _next_posture := 0.0
var _partner := Vector3.ZERO  ## Gesicht dessen, mit dem sie redet
var _chatting := 0.0
var _speaking := false
var _frame_seen := 0
var _quiet := 0.0  ## Sekunden, seit denen niemand etwas von ihr will
var _idle_turn := 0.0
var _extra_bone := Bone.EXTRA
var _tap := 0.0  ## Fußspitze oben, Bogenmaß
var _soft := PackedVector3Array()  ## geglättete Ziele, damit nichts ruckartig anfängt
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
var _prop := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## Größe: Rauchzeug, Getränk, Knopf, Eigenes
var _prop_goal := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _in_house := false
var _tip := 0.0  ## Neigung des Glases
var _coin := Vector3.ZERO
var _head := Transform3D.IDENTITY


## in_house: steht draußen im Haus statt im Waggon und bekommt dessen Licht.
func _init(new_type: StringName, in_house := false) -> void:
	type = new_type
	_in_house = in_house
	_body = Figures.body(type)
	_rests = _body.rests
	_traits = TRAITS.get(type, TRAITS[&"crow"])
	_wait = _random.randf_range(1.0, 1.0 + _traits["calm"])
	_clock = _random.randf() * 60.0
	_shift = 1.0 if _random.randf() < 0.5 else -1.0
	_seed = _random.randf() * 100.0
	_own = _random.randf_range(0.9, 1.12)
	_gait = _traits["gait"]
	_arms = _pick(_traits["arms"])
	for list: PackedVector3Array in [_goal, _soft, _now, _speed]:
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
	_spin = 0.0
	_choose_posture()
	_sit = float(seated)
	_last = position
	_walk = 0.0
	_rest()
	_now = _goal.duplicate()
	_soft = _goal.duplicate()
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


## Unterhält sich mit jemandem, dessen Gesicht dort ist. Gilt kurz, also jedes Bild rufen.
func chat(place: Vector3, speaking: bool) -> void:
	_partner = place
	_speaking = speaking
	_chatting = 0.3


## Wo ihr Gesicht gerade ist, Ort im Raum.
func face() -> Vector3:
	return transform * _head.origin


## Tempo, in dem genau diese Figur geht.
func cruise() -> float:
	return _gait["speed"] * _own * strides


## 0 = steht, 1 = sitzt.
func sit_share() -> float:
	return smoothstep(0.0, 1.0, _sit)


func chattiness() -> float:
	return _traits["chatty"]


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


func is_walking() -> bool:
	return _walk > 0.3


## Steht auf den Füßen und kann losgehen.
func is_up() -> bool:
	return _sit < 0.25


func is_acting() -> bool:
	return _act != &""


func is_dozing() -> bool:
	return _act == &"doze"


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
	if carry == &"":
		_act_side = 1 if _hold_goal[0] > 0.0 else 0 if _hold_goal[1] > 0.0 else _random.randi() % 2
	_frame_seen = Engine.get_process_frames()
	_acting.append(self)


## Wie viele gerade sichtbar gestikulieren. Wer hinter geschlossenem Dach steht, zählt nicht mit.
static func _busy() -> int:
	var now := Engine.get_process_frames()
	var count := 0
	for i in range(_acting.size() - 1, -1, -1):
		if not is_instance_valid(_acting[i]):
			_acting.remove_at(i)
		elif now - _acting[i]._frame_seen < 5 and _acting[i]._act != &"doze":
			count += 1
	return count


func _pick(list: Array) -> StringName:
	return list[_random.randi() % list.size()]


func _choose_posture() -> void:
	_posture = _pick(_traits["sit" if seated else "stand"])
	_posture_side = _random.randi() % 2
	_next_posture = _random.randf_range(7.0, 22.0)
	_idle_turn = 0.0 if _random.randf() < 0.35 else _random.randf_range(-1.7, 1.7)


func _stop() -> void:
	_act = &""
	_wait = _traits["calm"] * _random.randf_range(0.6, 1.5)
	_acting.erase(self)


func advance(delta: float) -> void:
	delta = minf(delta, 0.1)
	if delta <= 0.0:
		return
	_clock += delta
	_frame_seen = Engine.get_process_frames()
	_measure(delta)
	_think(delta)
	_rest()
	if _act != &"":
		_act_time += delta
		if _act_time >= LENGTHS[_act] or _walk > 0.5 and not _act in ON_THE_WAY:
			_stop()
		else:
			call("_do_%s" % _act, _act_time)
	if carry != &"":
		_hold_carried()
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
		_stride = lerpf(_stride, (0.62 + 0.27 * pace) * _gait["step"], 1.0 - exp(-8.0 * delta))
	# Drehen mit Anlauf und Auslauf statt mit einem Ruck.
	var turn := angle_difference(rotation.y, deg_to_rad(heading) + _swivel)
	var quick := lerpf(lerpf(6.5, 4.0, _sit), 9.0, _walk)
	_spin += (turn * quick * quick - 2.0 * quick * _spin) * minf(delta, 0.05)
	var step := _spin * delta
	rotation.y += step
	_turning = lerpf(_turning, clampf(absf(_spin) * 0.6, 0.0, 1.0) * (1.0 - _sit), 1.0 - exp(-10.0 * delta))
	# Wer anhält, setzt den letzten Schritt noch zu Ende.
	var closing := 0.8 * delta * _walk * (1.0 - clampf(pace / 0.5, 0.0, 1.0))
	_phase = fposmod(_phase + dist / maxf(_stride, 0.45) + absf(step) * 0.22 * (1.0 - _walk) + closing, 1.0)
	_sit = move_toward(_sit, float(seated), delta * _traits["down"] * (_own if seated else 1.15))


func _think(delta: float) -> void:
	_watching = maxf(0.0, _watching - delta)
	_chatting = maxf(0.0, _chatting - delta)
	_next_posture -= delta
	var wanted := _walk > 0.05 or _watching > 0.0 or _chatting > 0.0 or _hold_goal[0] + _hold_goal[1] > 0.0 or _clock < _stare_to
	_quiet = 0.0 if wanted else _quiet + delta
	if _next_posture <= 0.0 or not _posture in _traits["sit" if seated else "stand"]:
		_choose_posture()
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
	if _wait > 0.0 or _busy() >= MAX_ACTING:
		return
	var acts: Dictionary = CARRY_ACTS[carry] if carry != &"" else _traits["acts"]
	var sum := 0
	for weight: int in acts.values():
		sum += weight
	var pick := _random.randi_range(1, sum)
	for act: StringName in acts:
		pick -= acts[act]
		if pick <= 0:
			# Im Stehen nickt nur ein, wer schon lange herumsteht.
			if act == &"doze" and not seated and _quiet < 40.0 or act in ON_FEET and seated:
				_wait = 1.0
				return
			if act in BOTH_HANDS and _hold_goal[0] + _hold_goal[1] > 0.0 or act in AT_TABLE and (ledge == Vector2.ZERO or not focus.is_finite()):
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
	var sway: float = _gait["sway"]
	var drift := Vector3(_drift(0.19), _drift(0.13), _drift(0.23))  # niemand hält ganz still
	_goal[HIPS] = Vector3(0.028 * weight + 0.018 * swing * sway, -0.012 - SEAT_DROP * sit - 0.03 * _walk - 0.022 * bounce * _gait["bob"], -0.05 * rise)
	_goal[HIPS] += Vector3(0.012 * drift.z, 0.0, 0.006 * drift.x) * (1.0 - _walk)
	_goal[TORSO] = Vector3(0.05 * sit + 0.42 * rise + _gait["lean"] * lerpf(0.35, 1.0, _walk) * (1.0 - sit) + 0.012 * breath, -0.13 * swing * _gait["swing"], -0.045 * weight - 0.03 * swing * sway)
	_goal[TORSO] += Vector3(0.02 * drift.x, 0.05 * drift.y, -0.018 * drift.z) * (1.0 - 0.7 * _walk)
	var aim := Vector3(0.04 + _glance.y, _glance.x, _glance.x * -0.12) * (1.0 - 0.6 * _walk)
	if type == &"crow":
		aim.z += 0.22 * signf(_glance.x) * minf(absf(_glance.x) * 2.0, 1.0)
	# Beim Vogelgang bleibt der Kopf kurz stehen und ruckt dann nach.
	aim.x += 0.09 * _gait["peck"] * bounce
	if focus.is_finite() and not bored and _walk < 0.5:
		aim = aim * 0.4 + _aim_at(focus)
	if _clock > _stare_from and _clock < _stare_to:
		aim = _aim_at(_stare)
	elif _watching > 0.0:
		aim = _aim_at(_target) + aim * 0.08
	_swivel = 0.0
	if _chatting > 0.0 and _walk < 0.5:
		aim = _aim_at(_partner)
		var way := transform.origin.direction_to(_partner)
		_swivel = clampf(angle_difference(deg_to_rad(heading), atan2(way.x, way.z)) * 0.5, -0.75, 0.75)
		# Beim Reden schaut man immer wieder kurz weg.
		if _speaking and _drift(0.4) > 0.75:
			aim = Vector3(0.1, aim.y * 0.35, 0.0)
	elif loiters and not seated and _quiet > 7.0:
		_swivel = _idle_turn
	elif sit > 0.9 and absf(aim.y) > NECK.y + TWIST:
		_swivel = clampf(aim.y, -0.6, 0.6)
	aim += Vector3(0.012 * breath + 0.25 * rise + 0.02 * drift.y, 0.035 * drift.z, 0.03 * drift.x)
	_goal[LOOK] = aim
	_goal[TORSO].y += clampf(aim.y * 0.32, -TWIST, TWIST) * (1.0 - 0.8 * _walk)
	for side in 2:
		var out := side * 2.0 - 1.0
		var hand := Vector3.ZERO
		if sit < 1.0:
			hand = _hand(_posture if not seated else &"hang", side, 0.0)
			if _walk > 0.01:
				hand = hand.lerp(_hand(_arms, side, swing), _walk)
		if sit > 0.0:
			hand = hand.lerp(_hand(_posture if seated else &"knees", side, 0.0), sit)
			# Beim Setzen und Aufstehen stützt man sich auf die Knie.
			if sit < 1.0:
				hand = hand.lerp(_hand(&"knees", side, 0.0), 0.8 * rise)
		hand += Vector3(0.006 * drift.x, 0.004 * breath, 0.007 * (drift.y if side else drift.z))
		_goal[HAND_L + side] = hand + Vector3(0.0, 0.0, 0.02 * weight * out)
		# Wer weiter weg greift, beugt sich vor und nimmt die Schulter mit.
		if _hold_goal[side] > 0.0 and _walk < 0.5:
			var place := transform.affine_inverse() * _hold[side]
			var far := clampf(place.distance_to(Vector3(out * 0.18, 1.39 - SEAT_DROP * sit, 0.05)) - 0.46, 0.0, 0.3)
			_goal[TORSO] += Vector3(far * 1.3, -out * far * 1.2, 0.0)
	if _posture == &"chin" and seated:
		_goal[TORSO].x += 0.2 * sit
		_goal[LOOK].z += 0.1 * sit * (_posture_side * 2.0 - 1.0)
	elif _posture in [&"ledge", &"knees"]:
		_goal[TORSO].x += 0.11 * sit
	elif _posture in [&"crossed", &"belly"]:
		_goal[TORSO].x -= 0.06
	var lid := 1.0 if _blink > 0.0 else 0.08
	_goal[FACE] = Vector3(0.006 * breath, lid, 0.0)
	_goal[HAT] = Vector3.ZERO
	_at_mouth.fill(0.0)
	_prop_goal.fill(0.0)
	_tip = 0.0
	_tap = 0.0
	if not _in_house and ride != Vector2.ZERO:
		# Wer sitzt oder steht, schwankt mit, jeder ein wenig anders.
		var push := ride.rotated(rotation.y) * _own
		_goal[TORSO] += Vector3(0.12 * push.y, 0.0, -0.12 * push.x)
		_goal[LOOK] += Vector3(0.04 * push.y, 0.0, -0.05 * push.x)
		_goal[HIPS].x += 0.02 * push.x * (1.0 - sit)
	if _chatting > 0.0 and _walk < 0.5:
		_talk()


## Langsames, nie gleiches Schwanken um 0, etwa ±1.
func _drift(speed: float) -> float:
	return 0.6 * sin(_clock * speed * TAU + _seed) + 0.4 * sin(_clock * speed * 1.618 * TAU + _seed * 2.3)


## Wo eine Hand in dieser Haltung liegt. swing: Armschwung beim Gehen, -1 bis 1.
func _hand(posture: StringName, side: int, swing: float) -> Vector3:
	var out := side * 2.0 - 1.0
	var low := SEAT_DROP * float(seated)
	var mine := side == _posture_side
	if posture in [&"ledge", &"one", &"chin"] and ledge == Vector2.ZERO:
		posture = &"knees" if seated else &"hang"
	match posture:
		&"lap":
			return Vector3(out * 0.09, 0.80, 0.26)
		&"knees":
			return Vector3(out * 0.16, 0.79, 0.36)
		&"belly":
			return Vector3(out * 0.05, 1.05 - low + 0.03 * out, 0.27)
		&"crossed":
			return Vector3(out * -0.09, 1.17 - low + 0.035 * out, 0.24 + 0.02 * out)
		&"behind":
			return Vector3(out * 0.05, 0.97 + 0.015 * out, -0.2)
		&"pockets":
			return Vector3(out * 0.2, 0.96, 0.12 - out * 0.03 * swing)
		&"pocket":
			if mine:
				return Vector3(out * 0.2, 0.96, 0.12)
		&"hip":
			if mine:
				return Vector3(out * 0.2, 1.02, 0.07)
		&"ledge":
			return Vector3(out * 0.17, ledge.y + 0.03, ledge.x + 0.07)
		&"one":
			return Vector3(out * 0.18, ledge.y + 0.03, ledge.x + 0.08) if mine else Vector3(out * 0.13, 0.80, 0.29)
		&"chin":
			return _by_head(Vector3(out * 0.04, -0.2, 0.12)) if mine else Vector3(out * 0.1, ledge.y + 0.03, ledge.x + 0.06)
	var arc: float = swing * _gait["swing"]
	return Vector3(out * 0.285 - out * 0.03 * absf(swing), 0.875 + 0.05 * absf(arc), 0.07 - out * 0.24 * arc)


## Erzählen und zuhören. Laufende Gesten haben Vorrang.
func _talk() -> void:
	var out := _posture_side * 2.0 - 1.0
	var low := SEAT_DROP * _sit
	if not _speaking:
		_goal[LOOK].z += 0.09 * out
		_goal[LOOK].x += 0.11 * smoothstep(0.35, 0.8, _drift(0.17)) * absf(sin(_clock * 4.0))
		return
	var lively := 0.55 + 0.45 * _drift(0.11)
	_goal[TORSO].x += 0.05 + 0.03 * _drift(0.5)
	_goal[LOOK] += Vector3(0.07 * sin(_clock * 4.7) * lively, 0.0, 0.07 * _drift(0.35))
	var beat := Vector3(out * 0.07 * _drift(0.42), 0.07 * _drift(0.71), 0.05 * _drift(0.53))
	_bring(_posture_side, Vector3(out * 0.2, 1.16 - low, 0.34) + beat, smoothstep(0.1, 0.4, lively))
	_bring(1 - _posture_side, Vector3(-out * 0.2, 1.1 - low, 0.32) + Vector3(-out * 0.05 * _drift(0.38), 0.05 * _drift(0.63), 0.0), smoothstep(0.65, 0.9, lively))


func _aim_at(place: Vector3) -> Vector3:
	if not place.is_finite():
		return Vector3.ZERO
	var way := transform.affine_inverse() * place - _head.origin
	return Vector3(clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -0.6, 0.6), clampf(atan2(way.x, way.z), -1.9, 1.9), 0.0)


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


## Die Eule schaut sehr langsam erst zur einen, dann zur anderen Seite.
func _do_turn_head(t: float) -> void:
	var up := _span(t, 0.0, 5.4, 0.8)
	var side := _out() * (smoothstep(0.1, 1.6, t) - 2.0 * smoothstep(2.4, 4.0, t))
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.02, 1.25 * side, 0.14 * side), up)


func _do_look_round(t: float) -> void:
	var up := _span(t, 0.0, 4.4, 0.6)
	var side := _out() * (smoothstep(0.1, 1.1, t) - 2.0 * smoothstep(1.9, 3.0, t))
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(-0.08 + 0.05 * sin(t * 2.0), 1.0 * side, 0.05 * side), up)
	_goal[TORSO].y += 0.3 * side * up


func _do_laugh(t: float) -> void:
	var up := _span(t, 0.0, 2.4, 0.4)
	var shake := sin(t * 19.0) * _span(t, 0.2, 2.0, 0.4)
	_goal[TORSO].x += (-0.1 + 0.022 * shake) * up
	_goal[LOOK] += Vector3(-0.2 + 0.035 * shake, 0.0, 0.08 * _out()) * up
	_goal[FACE] += Vector3(0.02 + 0.012 * shake, 0.0, 0.2 * up)
	_goal[FACE].y *= 1.0 - 0.6 * up
	_bring(_act_side, Vector3(_out() * 0.06, 1.05 - SEAT_DROP * _sit, 0.26), up)


func _do_shrug(t: float) -> void:
	var up := _span(t, 0.0, 1.8, 0.45)
	for side in 2:
		_bring(side, Vector3((side * 2.0 - 1.0) * 0.33, 1.13 - SEAT_DROP * _sit, 0.24), up)
	_goal[FACE].x += 0.045 * up
	_goal[LOOK].z += 0.16 * _out() * up


func _do_scratch(t: float) -> void:
	var up := _span(t, 0.0, 2.6, 0.5)
	_bring(_act_side, _by_head(Vector3(_out() * 0.15, 0.03 + 0.018 * sin(t * 17.0), -0.03)), up)
	_goal[LOOK] += Vector3(0.1, 0.0, -0.13 * _out()) * up


func _do_yawn(t: float) -> void:
	var up := _span(t, 0.0, 3.3, 0.9)
	_bring(_act_side, _by_head(_body.mouth + Vector3(_out() * 0.02, -0.02, 0.05)), up)
	_goal[LOOK].x -= 0.26 * up
	_goal[TORSO].x -= 0.11 * up
	_goal[FACE].x += 0.03 * up
	_goal[FACE].y *= 1.0 - 0.9 * up


## Im Sitzen eingenickt: Der Kopf sinkt, zuckt einmal hoch und sinkt wieder. Lässt sich endlos wiederholen.
func _do_doze(t: float) -> void:
	var jolt := _span(t, 6.6, 1.5, 0.25)
	var breath := sin(t / 9.0 * TAU * 3.0)
	_goal[LOOK] = Vector3(0.5 + 0.05 * breath, 0.1 * _out(), 0.16 * _out()) * (1.0 - 0.6 * jolt)
	_goal[TORSO].x += 0.13 + 0.03 * breath - 0.08 * jolt
	_goal[FACE] = Vector3(0.012 * breath, 0.08 + 0.5 * jolt, 0.0)
	_puff(1, Vector3(0.0, 0.5, 0.25), 0.12, 0.22)


## Was sie gekauft hat, bleibt in der Hand, solange keine Geste es braucht.
func _hold_carried() -> void:
	var own := 1 if carry == &"drink" else 3
	if _act == &"" or not _act in CARRY_ACTS[carry]:
		_prop_goal[own] = 1.0
		_bring(_act_side, Vector3(_out() * 0.19, 1.17 - SEAT_DROP * _sit + 0.012 * sin(_phase * TAU * 2.0) * _walk, 0.33), 1.0)
	elif _act in [&"look_round", &"sigh", &"hum"]:
		_prop_goal[own] = 1.0
		_bring(_act_side, Vector3(_out() * 0.19, 1.17 - SEAT_DROP * _sit, 0.33), 1.0)
	else:
		_prop_goal[own] = 1.0


## Karte aussuchen, auf den Tisch legen, dem Mitspieler ins Gesicht sehen.
func _do_play_card(t: float) -> void:
	var up := _span(t, 0.0, 4.5, 0.45)
	_prop_goal[3] = float(t > 0.4 and t < 4.1)
	var low := 1.16 - SEAT_DROP * _sit
	var out := _out()
	_bring(_act_side, Vector3(out * 0.08, low + 0.05, 0.32), up)
	var pick := _span(t, 0.7, 2.1, 0.4)
	var down := _span(t, 1.8, 3.1, 0.35)
	_bring(1 - _act_side, Vector3(0.0, low + 0.15 + 0.012 * sin(t * 9.0), 0.36), pick)
	_bring(1 - _act_side, Vector3(-out * 0.12, low - 0.07, 0.52), down)
	_goal[TORSO].x += 0.1 * down
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.36, 0.05 * out, 0.08 * out), pick)
	_goal[LOOK].x -= 0.12 * _span(t, 2.9, 4.4, 0.3)


## Zeitung: lesen, umblättern, über den Rand schauen, weiterlesen.
func _do_read(t: float) -> void:
	var up := _span(t, 0.0, 14.8, 0.7)
	_prop_goal[3] = float(t > 0.55 and t < 14.2)
	var low := 1.13 - SEAT_DROP * _sit
	var peek := _span(t, 9.6, 11.8, 0.4)
	var leaf := _span(t, 5.6, 7.0, 0.4)
	var out := _out()
	_bring(_act_side, Vector3(out * 0.175, low - 0.07 * peek, 0.33), up)
	var over := Vector3(-out * 0.175, low - 0.07 * peek, 0.33).lerp(Vector3(out * 0.08, low + 0.2, 0.36), leaf)
	_bring(1 - _act_side, over, up)
	var line := fposmod(t * 0.75, 1.0)
	var eyes := Vector3(0.42 - 0.015 * t * 0.5, lerpf(-0.13, 0.13, smoothstep(0.0, 0.8, line)) * (1.0 - smoothstep(0.88, 1.0, line)), 0.03 * out)
	_goal[LOOK] = _goal[LOOK].lerp(eyes.lerp(Vector3(0.02, _glance.x, 0.0), peek), up)
	_goal[TORSO].x += 0.04 * up


## Karten mischen, auffächern, eine Weile ansehen, zusammenschieben.
func _do_shuffle(t: float) -> void:
	var up := _span(t, 0.0, 7.2, 0.5)
	_prop_goal[3] = float(t > 0.45 and t < 6.8)
	var low := 1.16 - SEAT_DROP * _sit
	var fan := _span(t, 3.4, 6.4, 0.5)
	var riffle := sin(t * 11.0) * _span(t, 0.8, 3.3, 0.3)
	var out := _out()
	_bring(_act_side, Vector3(out * 0.06, low + 0.03 * fan, 0.33), up)
	_bring(1 - _act_side, Vector3(-out * (0.045 + 0.02 * riffle), low + 0.03 + 0.045 * absf(riffle), 0.34).lerp(Vector3(-out * 0.03, low + 0.1 + 0.02 * sin(t * 3.0), 0.37), fan), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.34, 0.05 * out + 0.06 * sin(t * 2.2) * fan, 0.07 * out), up)


## Zweimal abbeißen, dazwischen gründlich kauen.
func _do_eat(t: float) -> void:
	var up := _span(t, 0.0, 7.7, 0.5)
	_prop_goal[3] = float(t > 0.5 and t < 7.2)
	_bring(_act_side, Vector3(_out() * 0.14, 1.16 - SEAT_DROP * _sit, 0.32), up)
	var bite := maxf(_span(t, 0.9, 1.9, 0.35), _span(t, 4.2, 5.2, 0.35))
	_at_mouth[_act_side] = bite
	_goal[LOOK].x += 0.12 * bite
	var chew := maxf(_span(t, 2.0, 4.1, 0.25), _span(t, 5.3, 7.4, 0.25))
	_goal[LOOK].x += 0.035 * sin(t * 13.0) * chew
	_goal[LOOK].z += 0.03 * sin(t * 6.5) * chew


## Summt vor sich hin: wiegen, nicken, mit dem Fuß den Takt.
func _do_hum(t: float) -> void:
	var up := _span(t, 0.0, 6.8, 0.9)
	var beat := t * TAU * 0.9
	_goal[TORSO].z += 0.05 * sin(beat * 0.5) * up
	_goal[LOOK] += Vector3(0.05 * sin(beat), 0.0, 0.1 * sin(beat * 0.5)) * up
	_goal[HIPS].x += 0.015 * sin(beat * 0.5) * up * (1.0 - _sit)
	_tap = 0.4 * maxf(0.0, sin(beat)) * up


func _do_tap_foot(t: float) -> void:
	var up := _span(t, 0.0, 3.8, 0.3)
	_tap = 0.45 * maxf(0.0, sin(t * 11.0)) * up
	_goal[TORSO].x -= 0.04 * up
	_goal[LOOK] += Vector3(-0.08, 0.3 * _out(), 0.0) * _span(t, 1.2, 3.0, 0.4)


## Den Kopf einmal langsam im Kreis, der Nacken ist steif.
func _do_neck_roll(t: float) -> void:
	var up := _span(t, 0.0, 3.8, 0.6)
	var round := t / 3.8 * TAU * 1.2
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.12 + 0.24 * cos(round), 0.12 * sin(round), 0.28 * sin(round) * _out()), up)
	_bring(_act_side, _by_head(Vector3(_out() * 0.07, -0.13, -0.1)), up)


func _do_sigh(t: float) -> void:
	var breathe := _span(t, 0.0, 1.5, 0.7)
	var out := _span(t, 1.3, 3.1, 0.6)
	_goal[FACE].x += 0.04 * breathe - 0.03 * out
	_goal[TORSO].x += -0.06 * breathe + 0.1 * out
	_goal[LOOK] += Vector3(-0.12 * breathe + 0.2 * out, 0.0, 0.06 * _out() * out)


## In die Hocke, beide Hände an den Schuh, wieder hoch.
func _do_tie_shoe(t: float) -> void:
	var down := _span(t, 0.0, 4.8, 1.0)
	_goal[HIPS] += Vector3(0.0, -0.36, -0.12) * down
	_goal[TORSO].x += 0.78 * down
	for side in 2:
		var out := side * 2.0 - 1.0
		var busy := 0.02 * sin(t * 9.0 + side * PI) * _span(t, 1.1, 3.7, 0.3)
		_bring(side, Vector3(_out() * 0.12 + out * (0.045 + busy), 0.3 + absf(busy), 0.3), down)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.95, _out() * 0.1, 0.0), down)


## Am Schraubenschlüssel herumreiben, gegen das Licht halten, weiterreiben.
func _do_tinker(t: float) -> void:
	var up := _span(t, 0.0, 8.7, 0.5)
	_prop_goal[3] = float(t > 0.45 and t < 8.3)
	var light := _span(t, 5.0, 6.8, 0.5)
	var place := Vector3(_out() * 0.1, 1.12 - SEAT_DROP * _sit, 0.33).lerp(Vector3(_out() * 0.2, 1.42 - SEAT_DROP * _sit, 0.4), light)
	_bring(_act_side, place, up)
	var rub := 0.06 * sin(t * 8.0)
	_bring(1 - _act_side, (place + Vector3(-_out() * (0.09 + rub), 0.05 + rub * 0.6, 0.03)).lerp(Vector3(-_out() * 0.15, 0.98 - SEAT_DROP * _sit, 0.3), light), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.42, 0.04 * _out(), 0.04).lerp(Vector3(-0.02, 0.22 * _out(), 0.14 * _out()), light), up)


## Glas in die eine Hand, Flasche in die andere, einschenken.
func _do_pour(t: float) -> void:
	var up := _span(t, 0.0, 5.0, 0.5)
	_prop_goal[1] = float(t > 0.35 and t < 4.7)
	_prop_goal[3] = float(t > 0.35 and t < 4.5)
	_tip = _span(t, 1.2, 3.8, 0.6)
	var out := _out()
	_bring(1 - _act_side, Vector3(-out * 0.08, 1.19, 0.36), up)
	_bring(_act_side, Vector3(out * 0.2, 1.24, 0.34).lerp(Vector3(out * 0.13, 1.42, 0.36), _tip), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.32, -out * 0.1, 0.08 * out), up)
	_goal[TORSO].x += 0.06 * up


## Nach oben ins Regal greifen, etwas zurechtrücken.
func _do_reach_shelf(t: float) -> void:
	var up := _span(t, 0.0, 2.8, 0.6)
	_bring(_act_side, Vector3(_out() * 0.18 + 0.03 * sin(t * 5.0), 1.68, 0.36), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(-0.3, _out() * 0.12, 0.0), up)
	_goal[TORSO] += Vector3(-0.03, 0.0, 0.07 * _out()) * up


## Zuprosten, dann einen Schluck.
func _do_toast(t: float) -> void:
	_prop_goal[1] = float(t > 0.35 and t < 4.3)
	_bring(_act_side, _pocket() + Vector3(_out() * 0.08, -0.12, 0), maxf(_span(t, 0.0, 0.8, 0.3), _span(t, 3.8, 4.5, 0.3)))
	_bring(_act_side, Vector3(_out() * 0.16, 1.36 - SEAT_DROP * _sit, 0.44), _span(t, 0.6, 2.2, 0.35))
	_bring(_act_side, Vector3(_out() * 0.2, 1.2 - SEAT_DROP * _sit, 0.33), _span(t, 1.9, 4.1, 0.35))
	var sip := _span(t, 2.1, 3.6, 0.4)
	_at_mouth[_act_side] = sip
	_tip = _span(t, 2.4, 3.4, 0.35)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(-0.4 * _tip, 0, 0), sip)


## Mit den Fingern auf die Tischkante trommeln.
func _do_drum(t: float) -> void:
	var up := _span(t, 0.0, 3.2, 0.4)
	var tap := 0.02 * maxf(0.0, sin(t * 21.0)) * float(fmod(t, 1.1) < 0.75)
	_bring(_act_side, Vector3(_out() * 0.19, ledge.y + 0.035 + tap, ledge.x + 0.09), up)


func _do_rub_hands(t: float) -> void:
	var up := _span(t, 0.0, 2.6, 0.45)
	var rub := 0.035 * sin(t * 13.0)
	for side in 2:
		var out := side * 2.0 - 1.0
		_bring(side, Vector3(out * 0.035, 1.12 - SEAT_DROP * _sit + out * rub * 0.4, 0.33 + out * rub), up)
	_goal[TORSO].x += 0.08 * up


## Hände ans Feuer halten.
func _do_warm(t: float) -> void:
	var up := _span(t, 0.0, 4.4, 0.7)
	for side in 2:
		var out := side * 2.0 - 1.0
		_bring(side, Vector3(out * (0.12 + 0.02 * sin(t * 2.7)), 1.02 + 0.02 * sin(t * 3.1 + side), 0.42), up)
	_goal[TORSO].x += 0.14 * up
	_goal[LOOK].x += 0.22 * up


## Ganz nah heran, um ja nichts zu verpassen.
func _do_lean_in(t: float) -> void:
	var up := _span(t, 0.0, 3.6, 0.8)
	_goal[TORSO].x += 0.3 * up
	_goal[LOOK] = _goal[LOOK].lerp(_aim_at(focus) + Vector3(0, 0, 0.1 * _out()), up)
	_bring(_act_side, Vector3(_out() * 0.2, ledge.y + 0.03, ledge.x + 0.1), up)


## Hut kurz anheben und nicken.
func _do_greet(t: float) -> void:
	var up := _span(t, 0.0, 1.7, 0.45)
	_bring(_act_side, _by_head(Vector3(_out() * 0.1, 0.23, 0.16)), up)
	var lift := _span(t, 0.5, 1.3, 0.25)
	_goal[HAT] = Vector3(-0.35 * lift, 0.05 * lift, 0)
	_goal[LOOK].x += 0.2 * lift


## Dem Glück zweimal nachhelfen.
func _do_knock(t: float) -> void:
	var up := _span(t, 0.0, 2.1, 0.4)
	var hit := maxf(_span(t, 0.55, 0.85, 0.13), _span(t, 1.0, 1.3, 0.13))
	_bring(_act_side, Vector3(_out() * 0.16, 1.24 - SEAT_DROP * _sit, 0.36 + 0.12 * hit), up)
	_goal[TORSO].x += 0.1 * up + 0.05 * hit


## Knöpfe in der Hand zählen.
func _do_count(t: float) -> void:
	var up := _span(t, 0.0, 4.1, 0.5)
	_prop_goal[2] = float(t > 0.4 and t < 3.9)
	_coin = Vector3(0, 0.045, 0.02)
	var palm := Vector3(_out() * 0.05, 1.17 - SEAT_DROP * _sit, 0.33)
	_bring(_act_side, palm, up)
	var poke := absf(sin(t * 4.6))
	_bring(1 - _act_side, palm + Vector3(-_out() * (0.05 + 0.03 * poke), 0.06 + 0.035 * poke, 0.03), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(0.45 + 0.05 * poke, _out() * 0.06, 0.05), up)
	_goal[LOOK] = _goal[LOOK].lerp(Vector3(-0.05, 0.0, 0.12 * _out()), _span(t, 3.1, 4.2, 0.4))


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
	# Ziele springen, Muskeln nicht: Jede Bewegung bekommt einen weichen Anfang.
	var settle_in := 1.0 - exp(-lerpf(pace * 1.1, 60.0, _walk) * delta)
	var quick := 1.0 - exp(-30.0 * delta)
	for i in _goal.size():
		_soft[i] = _soft[i].lerp(_goal[i], quick if i >= FACE else settle_in)
	for i in _goal.size():
		var stiff := pace
		var damp := 0.86
		match i:
			HIPS, TORSO:
				stiff = lerpf(pace * 0.75, 22.0, _walk)
				damp = 0.9
			HAND_L, HAND_R:
				stiff = lerpf(pace * 1.1, 24.0, _walk)
			LOOK:
				stiff = pace * 0.9
			FACE:
				stiff = 40.0
				damp = 1.0
			HAT:
				stiff = 26.0
		var now := _now[i]
		var speed := _speed[i]
		for step in steps:
			speed += ((_soft[i] - now) * stiff * stiff - speed * 2.0 * damp * stiff) * dt
			now += speed * dt
		_now[i] = now
		_speed[i] = speed
	for side in 2:
		_hold_weight[side] = move_toward(_hold_weight[side], _hold_goal[side] if _walk < 0.5 else 0.0, delta * (1.2 + pace * 0.08))
	var ease_prop := 1.0 - exp(-14.0 * delta)
	for i in _prop.size():
		_prop[i] = lerpf(_prop[i], _prop_goal[i], ease_prop)


func _pose() -> void:
	var torso := _now[TORSO]
	# Der Hals gibt nur so weit nach, wie ein Hals eben nachgibt.
	var look := _now[LOOK]
	var turn := OWL_NECK if type == &"owl" else NECK.y
	look.x = clampf(look.x, torso.x - NECK.x, torso.x + NECK.x)
	look.y = clampf(look.y, torso.y - turn, torso.y + turn)
	look.z = clampf(look.z, -0.35, 0.35)
	var hips_turn := Basis.from_euler(torso * Vector3(0.3, 0.35, 0.4))
	var hips := _rests[Bone.HIPS] + _now[HIPS]
	var chest_turn := Basis.from_euler(torso)
	var chest := hips + hips_turn * (_rests[Bone.CHEST] - _rests[Bone.HIPS])
	var neck := chest + chest_turn * (_rests[Bone.HEAD] - _rests[Bone.CHEST])
	var head_turn := Basis.from_euler(look)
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
	var sit := smoothstep(0.35, 1.0, _sit)  # die Füße bleiben am Boden, bis man fast sitzt
	var high: float = 0.13 * _gait["lift"]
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
				lift = 0.07 * (1.0 - part) + high * sin(part * PI)
				pitch = lerpf(0.75, -0.22, smoothstep(0.0, 0.85, part))
			stand.x = lerpf(stand.x, out * 0.085 * _gait["wide"], _walk)
			stand.z = lerpf(stand.z, along * reach, _walk)
			stand.y += lift * moving
			pitch *= moving * lerpf(0.4, 1.0, _walk)
		# Auf dem Hocker baumeln die Füße knapp über dem Boden, ab und zu wippt einer.
		var swing := maxf(0.0, sin(_clock * 0.31 + side * 2.4)) * sin(_clock * 5.2) * (0.05 if bored else 0.025)
		var foot := stand.lerp(Vector3(out * 0.135, 0.31, 0.4 + swing), sit)
		pitch = lerpf(pitch, 0.15 - swing * 4.0, sit)
		if side == _act_side:
			pitch -= _tap
		var fore := Vector3(out * 0.12, 0.25, 1.0)
		foot = _limb(Bone.LEG_L + side, Bone.SHIN_L + side, joint, foot, THIGH, SHIN, fore, _rests[Bone.FOOT_L + side])
		# Der Mantel folgt dem Schenkel nach vorn fast ganz, nach hinten nur halb. Im Sitzen liegt er darauf.
		var thigh := Basis(_skeleton.get_bone_pose_rotation(Bone.LEG_L + side))
		_place(Bone.SKIRT_L + side, turn.slerp(thigh, lerpf(1.02 if foot.z > joint.z else 0.5, 0.97, sit)) * Basis.from_scale(Vector3(1.0, lerpf(1.0, 0.86, sit), 1.0)), joint)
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
			var share := smoothstep(0.0, 1.0, taken)
			# Eine Hand greift im Bogen, nicht auf der Geraden.
			hand = hand.lerp(back * _hold[side], share) + Vector3(out * 0.03, 0.06, 0.0) * sin(share * PI)
		var sip := _at_mouth[side]
		var smoking := _prop_goal[1] <= 0.0 and _prop_goal[0] + _prop_goal[3] > 0.0
		if sip > 0.0:
			var grip := Vector3(out * 0.028, -0.035, 0.05) if smoking else _drink_basis() * Vector3(0, -_drink_length(), 0) + Vector3(out * 0.045, -0.02, 0.0)
			hand = hand.lerp(_head * (_body.mouth + grip), smoothstep(0.0, 1.0, sip))
		var pole := turn * Vector3(out * 0.55, -0.6, -0.75).lerp(Vector3(out * 0.9, -0.75, 0.1), sip)
		hand = _limb(Bone.ARM_L + side, Bone.FORE_L + side, joint, hand, UPPER_ARM, FORE_ARM, pole, _rests[Bone.HAND_L + side])
		var fore := _skeleton.get_bone_pose_rotation(Bone.FORE_L + side)
		_place(Bone.HAND_L + side, Basis(fore), hand)
		if side == _act_side:
			_pose_props(hand, Basis(fore), sip, smoking, out)
		elif type == &"barkeeper" and _act in [&"polish", &"pour"]:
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
		if not _act in [&"polish", &"pour"]:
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
	_set_extra(hand, fore, sip, out)
	_set_prop(Bone.COIN, Basis.from_euler(spin), hand + _coin, _prop[2])


## Zeitung, Karten, Brot, Flasche oder Schraubenschlüssel, je nachdem, was sie bei sich trägt.
func _set_extra(hand: Vector3, fore: Basis, sip: float, out: float) -> void:
	var bone := _extra_bone
	if carry == &"food" or _act == &"eat":
		bone = Bone.SNACK
	elif carry == &"cards" or _act in [&"shuffle", &"play_card"]:
		bone = Bone.CARDS
	elif _act != &"":
		bone = Bone.EXTRA
	if bone != _extra_bone:
		_set_prop(_extra_bone, Basis.IDENTITY, hand, 0.0)
		_extra_bone = bone
	if _prop[3] <= 0.02:
		_set_prop(bone, Basis.IDENTITY, hand, 0.0)
		return
	var turn := Basis.IDENTITY
	var place := hand + fore * Vector3(-out * 0.02, -0.06, 0.03)
	match _act:
		&"read":
			# Zwischen beiden Händen; die andere blättert, darum zählt nur die haltende.
			turn = Basis.from_euler(Vector3(-0.42, 0, out * 0.04))
			place = hand + Vector3(-out * 0.17, -0.03, 0.03)
		&"shuffle", &"play_card":
			turn = Basis.from_euler(Vector3(0.35, PI, 0.0))
			place = hand + Vector3(-out * 0.01, 0.03, 0.03)
		&"eat":
			var high := _head * Transform3D(Basis.IDENTITY, _body.mouth + Vector3(0, 0.0, 0.05))
			place = (hand + Vector3(-out * 0.01, 0.05, 0.03)).lerp(high.origin, smoothstep(0.0, 1.0, sip))
		&"pour":
			turn = Basis.from_euler(Vector3(0.0, 0.0, out * 2.0 * _tip))
			place = hand + Vector3(-out * 0.03, 0.02, 0.04)
		&"tinker":
			turn = Basis.from_euler(Vector3(-0.3, 0.0, out * 0.9))
			place = hand + Vector3(-out * 0.02, 0.0, 0.04)
		_:
			if bone == Bone.CARDS:
				turn = Basis.from_euler(Vector3(0.35, PI, 0.0))
				place = hand + Vector3(-out * 0.01, 0.03, 0.03)
			elif bone == Bone.SNACK:
				place = hand + Vector3(-out * 0.01, 0.05, 0.03)
	_set_prop(bone, turn, place, _prop[3])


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
