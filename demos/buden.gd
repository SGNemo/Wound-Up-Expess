class_name Booths
extends Node3D
## Die Buden und Geräte auf der Waldlichtung. Jede besteht aus Bauen, Rechnen (run, nur Gastgeber) und Zeigen (animate, überall).
## Was dazwischen liegt, steht in Zahlen, die write/read zu den Mitspielern bringen.

const HILDE := Vector3(35.4, 0, 0.6)
const LUKAS := Vector3(18.2, 0, 1.6)
const TRACK := Vector3(-11.5, 0, 12.4)
const CASTLE := Vector3(40.2, 0, 11.6)
const SEESAW := Vector3(18.4, 0, 12.2)
const STAGE := Vector3(27, 0, 14.6)
const PHOTO := Vector3(30.6, 0, -6.6)
const LOOS: Array[Vector3] = [Vector3(44.4, 0, -3.2), Vector3(44.4, 0, -5.0)]
const ROD := Vector3(51.6, 0.42, 6.4)
const CHICKENS: Array[String] = ["Berta", "Gisela", "Heidi", "Uschi"]
const FEATHERS: Array[Color] = [Color(0.95, 0.93, 0.88), Color(0.6, 0.3, 0.14), Color(0.16, 0.14, 0.16), Color(0.9, 0.62, 0.22)]
const STAKES: Array[int] = [0, 2, 5, 20, 100]
const RUNWAY := 12.0
const DWARVES: Array[Vector3] = [Vector3(-39.9, 0, -9.9), Vector3(-36.2, 0, 15.4), Vector3(10.3, 0, 17.3), Vector3(45.7, 0, -23.6), Vector3(61.0, 0, 13.0), Vector3(48.3, 0, -8.8), Vector3(33.4, 0, 17.4), Vector3(-27.9, 0, -6.6), Vector3(56.6, 0, -23.0), Vector3(-19.4, 0, 18.0)]
const CALLS: Array[String] = [
	"„Zange Inkasso, WO IST MEIN GELD?“\nDu legst sehr langsam auf.",
	"„Pizzeria Vesuv?“ Du bestellst 40 Pizzen auf den Namen Zange.",
	"„Wachtmeister Krause?“ Du bellst.\nEr bellt zurück.",
	"„Hier ist die Zeitansage.“\nIhr unterhaltet euch eine Stunde.",
	"„Oma?“ „Welcher Oma-Tarif?“\nDu hast jetzt einen neuen Handyvertrag.",
	"Du atmest nur. Am anderen Ende atmet auch jemand.",
	"„Zoo, guten Abend.“ Du fragst nach Herrn Löwe.\nEr ist gerade zu Tisch.",
]

var fun: Fun
var game: Node3D
var playing := 0  ## so viele machen gerade Musik

var cooked := PackedFloat32Array([-1, -1, -1, -1, -1, -1])
var lukas := [0, 0.0, 0.0]  ## Schritt, Zeit, Kraft
var race := [0, 0.0]  ## 0 Wetten, 1 läuft, 2 vorbei; Zeit
var bets := PackedInt32Array([0, 0, 0, 0])
var steps := PackedFloat32Array([0, 0, 0, 0])
var winner := -1
var tilt := PackedFloat32Array([0, 0])
var seesaw := [0, 0.0]  ## 0 bereit, 1 Gewicht fällt gleich, 2 unten
var line := [0, 0.0]  ## Angel: 0 drin, 1 wartet, 2 beißt
var spook := 0.0
var found := 0  ## gefundene Zwerge als Bits
var flash := -1.0
var photos := 0
var band_seats: Array[Node3D] = []

var _meats: Array[Node3D] = []
var _shown := PackedInt32Array([-9, -9, -9, -9, -9, -9])
var _grill_smoke: CPUParticles3D
var _hilde: Folk
var _strip: Array[MeshInstance3D] = []
var _puck: Node3D
var _hammer: Node3D
var _bell: Node3D
var _birds: Array[Node3D] = []
var _bet_texts: Array[Label3D] = []
var _busy_until := PackedFloat32Array([0, 0, 0, 0])
var _pecked := {}
var _pace := PackedFloat32Array([0, 0, 0, 0])
var _huts: Array[Node3D] = []
var _hut_time := PackedFloat32Array([0, 0])
var _loo_spots: Array[Dictionary] = []
var _plank: Node3D
var _weight: Node3D
var _bob: Node3D
var _rod: Node3D
var _skull: Node3D
var _castle: Node3D
var _dwarves: Array[StaticBody3D] = []
var _tip_in := 5.0
var _stems: Array[AudioStreamPlayer3D] = []
var _rocket_in := 0.0
var _time := 0.0
var _view: SubViewport
var _lens: Camera3D
var _prints: Array[MeshInstance3D] = []
var _flash_light: OmniLight3D
var _seen_photos := 0

var wood := Kit.skin("dielen", Color(0.62, 0.47, 0.4), 1.5)
var dark := Kit.skin("dielen", Color(0.34, 0.25, 0.23), 1.5)
var pale := Kit.skin("dielen", Color(0.95, 0.85, 0.7), 1.4)
var red := Kit.skin("dielen", Color(0.85, 0.28, 0.22), 1.4)
var teal := Kit.skin("dielen", Color(0.25, 0.55, 0.55), 1.4)
var iron := Kit.skin("rost", Color(0.42, 0.38, 0.4), 1.4, 0.6)
var steel := Kit.paint(Color(0.62, 0.63, 0.66), 0.3, 0.9)
var black := Kit.paint(Color(0.04, 0.04, 0.05), 0.7)
var gold := Kit.paint(Color(0.95, 0.68, 0.2), 0.3, 0.8)
var on_ := Kit.paint(Color(1.0, 0.45, 0.12), 0.4, 0.0, 6.0)
var off_ := Kit.paint(Color(0.16, 0.08, 0.05), 0.5)


func _init(what: Fun) -> void:
	fun = what
	game = what.game


func build() -> void:
	for part: Callable in [_grill, _lukas_tower, _chicken_run, _bouncy_castle, _loo, _see_saw, _stage, _photo_wall, _fishing, _rockets, _phone, _ghost, _seats, _hidden]:
		part.call()


func _turned(at: Vector3, turn: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation_degrees.y = turn
	add_child(node)
	return node


func _keep(at: Vector3, far: float, wall := -1.0) -> void:
	(game.clearing as Clearing).block(at.x, at.z, far)
	fun.walls.append(Vector3(at.x, at.z, far if wall < 0.0 else wall))


func _stripes(mold: Mold, from: Vector3, to: Vector3, width: Vector3, count: int, a: Material, b: Material) -> void:
	for i in count:
		var share := width / count
		mold.sheet(PackedVector3Array([from + share * i, from + share * (i + 1), to + share * (i + 1), to + share * i]), a if i % 2 == 0 else b)


## ---- Heiße Hilde: Grill, Torten, Bananen ----

func _grill() -> void:
	var node := _turned(HILDE, -58)
	_keep(HILDE, 3.4, 2.7)
	var mold := Mold.new(node)
	mold.box(Vector3(4.2, 1.0, 0.7), Vector3(0, 0.5, 0.9), red)
	mold.box(Vector3(4.5, 0.08, 1.0), Vector3(0, 1.04, 0.95), pale)
	for i in 9:
		mold.box(Vector3(0.24, 0.86, 0.04), Vector3(-1.92 + i * 0.48, 0.5, 1.27), pale)
	mold.box(Vector3(4.4, 2.7, 0.12), Vector3(0, 1.35, -1.3), dark)
	for x: float in [-2.1, 2.1]:
		for z: float in [-1.25, 1.3]:
			mold.box(Vector3(0.13, 2.8, 0.13), Vector3(x, 1.4, z), dark)
		mold.box(Vector3(0.06, 1.2, 2.4), Vector3(x, 0.6, 0), red)
	_stripes(mold, Vector3(-2.5, 3.3, -1.5), Vector3(-2.5, 2.75, 2.0), Vector3(5, 0, 0), 10, Kit.cloth(Color(0.8, 0.13, 0.12)), Kit.cloth(Color(0.96, 0.9, 0.78)))
	_stripes(mold, Vector3(-2.5, 2.75, 2.0), Vector3(-2.5, 2.42, 2.02), Vector3(5, 0, 0), 10, Kit.cloth(Color(0.96, 0.9, 0.78)), Kit.cloth(Color(0.8, 0.13, 0.12)))
	for i in 3:
		mold.box(Vector3(3.6, 0.06, 0.32), Vector3(0, 1.2 + i * 0.5, -1.08), wood)
	for i in 22:  # Flaschen und Dosen im Regal
		var shelf := i % 3
		mold.tube(0.06 + (i % 4) * 0.01, 0.24 + (i % 5) * 0.03, Vector3(-1.65 + (i / 3) * 0.46 + (i % 2) * 0.1, 1.37 + shelf * 0.5, -1.06), Kit.paint(Color.from_hsv(fmod(i * 0.17, 1.0), 0.7, 0.7), 0.25, 0.1), Vector3.ZERO, 0.04)
	mold.bulbs(Vector3(-2.5, 2.4, 2.05), Vector3(2.5, 2.4, 2.05), black, fun.game.clearing.glow, 0.15, 0.5)
	# Riesenwurst auf dem Dach
	mold.rod(Vector3(-1.3, 3.75, 0.6), Vector3(1.3, 3.95, 0.6), 0.32, Fun.meat(9.0), 14)
	mold.ball(0.32, Vector3(-1.3, 3.75, 0.6), Fun.meat(9.0))
	mold.ball(0.32, Vector3(1.3, 3.95, 0.6), Fun.meat(9.0))
	for i in 7:
		mold.ball(0.13, Vector3(-1.05 + i * 0.35, 4.13 + i * 0.027, 0.66 + 0.1 * (i % 2)), Kit.paint(Color(1.0, 0.75, 0.05), 0.4), Vector3(1.6, 0.6, 1))
	# Grill
	mold.tube(0.05, 0.8, Vector3(2.95, 0.4, 1.5), iron, Vector3(0, 0, 8))
	mold.tube(0.05, 0.8, Vector3(3.75, 0.4, 1.5), iron, Vector3(0, 0, -8))
	mold.tube(0.05, 0.8, Vector3(3.35, 0.4, 1.1), iron, Vector3(8, 0, 0))
	mold.ball(0.62, Vector3(3.35, 0.95, 1.45), black, Vector3(1.1, 0.5, 0.9))
	mold.tube(0.62, 0.05, Vector3(3.35, 0.98, 1.45), Kit.paint(Color(1.0, 0.28, 0.05), 0.8, 0.0, 2.6), Vector3.ZERO, -1.0, 20)
	for i in 9:
		mold.box(Vector3(0.018, 0.018, 1.1), Vector3(2.87 + i * 0.12, 1.04, 1.45), steel)
	mold.done()
	Kit.solid(node, Vector3(4.4, 1.1, 0.9), Vector3(0, 0.55, 0.95))
	Kit.solid(node, Vector3(4.4, 2.8, 0.2), Vector3(0, 1.4, -1.3))
	for x: float in [-2.1, 2.1]:
		Kit.solid(node, Vector3(0.2, 2.8, 2.6), Vector3(x, 1.4, 0))
	Kit.sign(node, "HEISSE HILDE", Vector3(0, 2.62, 2.12), 0.42, Color(1.0, 0.85, 0.5), Vector3.ZERO, 1.4)
	Kit.lamp(node, Vector3(0, 2.3, 0.4), Color(1.0, 0.75, 0.45), 2.6, 6.0)
	Kit.lamp(node, Vector3(3.3, 1.5, 1.7), Color(1.0, 0.4, 0.15), 1.4, 3.5)
	_hilde = Folk.new(Color.from_hsv(0.93, 0.55, 0.75), &"koch")
	_hilde.scale = Vector3.ONE * 1.18
	node.add_child(_hilde)
	_hilde.position = Vector3(0.9, 0, 0.0)
	_hilde.pose = &"spielt"
	for i in 6:
		var slot := Node3D.new()
		slot.position = Vector3(3.0 + (i % 3) * 0.33, 1.08, 1.28 + (i / 3) * 0.34)
		node.add_child(slot)
		_meats.append(slot)
	_grill_smoke = CPUParticles3D.new()
	_grill_smoke.position = Vector3(3.35, 1.2, 1.45)
	_grill_smoke.amount = 18
	_grill_smoke.lifetime = 2.4
	_grill_smoke.direction = Vector3.UP
	_grill_smoke.gravity = Vector3(0.2, 0.7, 0)
	_grill_smoke.initial_velocity_min = 0.3
	_grill_smoke.initial_velocity_max = 0.7
	_grill_smoke.color = Color(0.7, 0.68, 0.66, 0.16)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.9
	_grill_smoke.mesh = quad
	_grill_smoke.material_override = Kit.puff()
	node.add_child(_grill_smoke)
	var grate := Kit.solid(node, Vector3(1.4, 1.05, 1.1), Vector3(3.35, 0.55, 1.45))
	Kit.usable(grate, func() -> String:
		var best := _best()
		return "" if best < 0 else "Wurst nehmen (%s)" % _state_of(cooked[best]), func(_by: Player) -> void:
			var best := _best()
			fun.give({"roh": &"wurst_roh", "goldbraun": &"wurst", "Kohle": &"wurst_schwarz"}[_state_of(cooked[best])])
			cooked[best] = -1.0)
	var crate := Kit.solid(node, Vector3(0.8, 0.35, 0.5), Vector3(1.6, 1.24, 1.05))
	Props.one(crate, &"korb", Vector3(0, -0.16, 0), Vector3.ZERO, 1.3)
	for i in 5:
		var link := Node3D.new()
		crate.add_child(link)
		link.position = Vector3(-0.16 + i * 0.08, 0.14, 0)
		Fun.sausage(link, 0.0)
	Kit.sign(node, "WÜRSTE", Vector3(1.6, 1.62, 1.1), 0.15, Color(1, 0.8, 0.6)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(crate, func() -> String: return "Wurst auf den Grill legen" if cooked.has(-1.0) else "", func(_by: Player) -> void:
		cooked[cooked.find(-1.0)] = 0.0
		Kit.noise(game, "zisch", -4.0, 1.0, HILDE))
	var cakes := Kit.solid(node, Vector3(0.8, 0.4, 0.6), Vector3(-0.2, 1.27, 1.05))
	Props.one(cakes, &"torte", Vector3(-0.16, -0.18, 0), Vector3.ZERO, 1.1)
	Props.one(cakes, &"torte", Vector3(0.2, -0.18, 0.06), Vector3(0, 60, 0), 1.0)
	Kit.sign(node, "TORTEN", Vector3(-0.2, 1.62, 1.1), 0.15, Color(1, 0.8, 0.9)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(cakes, "Torte nehmen (zum Werfen)", func(_by: Player) -> void: fun.give(&"torte"))
	var fruit := Kit.solid(node, Vector3(0.7, 0.4, 0.6), Vector3(-1.5, 1.27, 1.05))
	Props.one(fruit, &"bananen", Vector3(0, -0.18, 0), Vector3.ZERO, 1.2)
	Kit.sign(node, "BANANEN", Vector3(-1.5, 1.62, 1.1), 0.15, Color(1, 0.95, 0.5)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(fruit, "Banane nehmen (gehört auf den Boden)", func(_by: Player) -> void: fun.give(&"banane"))
	for i in 5:
		var at := node.transform * Vector3(-1.6 + i * 0.95, 0, 3.0 + (i % 2) * 0.8)
		fun.add_spot(at, HILDE, &"jubelt", ["HUNGER!", "Eine Wurst! Wirf!", "WURST!", "Hier rüber!", "Mund ist offen!"], &"hunger")
	fun.add_spot(node.transform * Vector3(-2.9, 0, 1.6), HILDE, &"isst", ["Hilde, noch eine!", "Früher war mehr Senf."])


func _best() -> int:
	var best := -1
	for i in cooked.size():
		if cooked[i] >= 0.0 and (best < 0 or absf(cooked[i] - 10.0) < absf(cooked[best] - 10.0)):
			best = i
	return best


static func _state_of(time: float) -> String:
	return "roh" if time < 7.0 else ("goldbraun" if time < 17.0 else "Kohle")


## ---- Hau den Lukas ----

func _lukas_tower() -> void:
	var node := _turned(LUKAS, 62)
	_keep(LUKAS, 2.4, 1.4)
	var mold := Mold.new(node)
	mold.box(Vector3(1.9, 0.24, 1.9), Vector3(0, 0.12, 0), dark)
	mold.box(Vector3(0.8, 5.4, 0.22), Vector3(0, 2.9, -0.5), red)
	for x: float in [-0.46, 0.46]:
		mold.box(Vector3(0.14, 5.6, 0.3), Vector3(x, 2.95, -0.5), pale)
	for i in 7:
		mold.box(Vector3(0.24, 0.05, 0.02), Vector3(0.2, 0.9 + i * 0.68, -0.37), Kit.paint(Color.from_hsv(0.33 - i * 0.055, 0.8, 0.9), 0.5, 0.0, 0.6))
	for i in 9:
		var angle := i * TAU / 9.0
		mold.box(Vector3(0.24, 0.9, 0.08), Vector3(sin(angle) * 0.62, 6.0 + cos(angle) * 0.62, -0.5), gold, Vector3(0, 0, -rad_to_deg(angle)))
	mold.ball(0.5, Vector3(0, 6.0, -0.46), red, Vector3(1, 1, 0.4), 18)
	mold.tube(0.34, 0.2, Vector3(0, 0.34, 0.35), steel, Vector3.ZERO, 0.3, 18)
	mold.done()
	Kit.solid(node, Vector3(1.1, 6, 0.4), Vector3(0, 3, -0.5))
	Kit.sign(node, "HAU DEN\nLUKAS", Vector3(0, 6.02, -0.22), 0.26, Color(1, 0.95, 0.7), Vector3.ZERO, 1.4)
	for i in 14:
		_strip.append(Kit.ball(node, 0.06, Vector3(-0.22, 0.75 + i * 0.35, -0.36), off_))
	_puck = Node3D.new()
	node.add_child(_puck)
	Kit.box(_puck, Vector3(0.2, 0.12, 0.14), Vector3(0.0, 0, 0), gold)
	_puck.position = Vector3(0, 0.6, -0.34)
	_bell = Node3D.new()
	node.add_child(_bell)
	_bell.position = Vector3(0, 5.5, -0.2)
	Kit.ball(_bell, 0.2, Vector3.ZERO, gold, Vector3(1, 0.9, 1))
	Kit.tube(_bell, 0.26, 0.06, Vector3(0, -0.12, 0), gold)
	_hammer = Node3D.new()
	node.add_child(_hammer)
	_hammer.position = Vector3(1.0, 0.25, 0.5)
	Kit.tube(_hammer, 0.045, 1.25, Vector3(0, 0.62, 0), wood)
	Kit.tube(_hammer, 0.19, 0.5, Vector3(0, 1.25, 0), Kit.skin("dielen", Color(0.8, 0.4, 0.3), 0.8), Vector3(90, 0, 0))
	for z: float in [-0.24, 0.24]:
		Kit.tube(_hammer, 0.2, 0.06, Vector3(0, 1.25, z), iron, Vector3(90, 0, 0))
	Kit.lamp(node, Vector3(0, 3.0, 1.2), Color(1.0, 0.6, 0.35), 1.8, 6.0)
	var foot := Kit.solid(node, Vector3(1.4, 0.7, 1.2), Vector3(0, 0.35, 0.4))
	Kit.usable(foot, func() -> String: return ["Hammer nehmen und ausholen", "ZUSCHLAGEN, wenn das Licht oben ist!", ""][lukas[0]], func(_by: Player) -> void:
		if lukas[0] == 0:
			lukas = [1, 0.0, 0.0]
			Kit.noise(game, "grunt_1", -6.0, 0.8, LUKAS)
		elif lukas[0] == 1 and lukas[1] > 0.25:
			lukas = [2, 0.0, swing()]
			Kit.noise(game, "hammer", 4.0, 0.7, LUKAS)
			Kit.pop(game, node.transform * Vector3(0, 0.5, 0.35), Color(1, 0.8, 0.4), 16, 4.0)
			game.player.shake = 0.5)
	for i in 4:
		var angle := deg_to_rad(20 + i * 28)
		fun.add_spot(LUKAS + Vector3(sin(angle), 0, cos(angle)) * 3.4, LUKAS, &"jubelt" if i % 2 == 0 else &"", ["Schwächling!", "HAU DRAUF!", "Meine Oma kann das besser.", "Fester!"])


## Wie hoch das Licht gerade steht, 0 bis 1.
func swing() -> float:
	return pow(absf(sin(float(lukas[1]) * 3.1)), 2.4)


func _run_lukas(delta: float) -> void:
	if lukas[0] == 0:
		return
	var before: float = lukas[1]
	lukas[1] += delta
	if lukas[0] == 1 and lukas[1] > 9.0:
		lukas = [0, 0.0, 0.0]
	elif lukas[0] == 2:
		if before < 0.45 and lukas[1] >= 0.45:
			if lukas[2] > 0.9:
				Kit.noise(game, "glocke", 5.0, 1.0, LUKAS)
				Kit.pop(game, LUKAS + Vector3(0, 5.6, 0), Color(1, 0.85, 0.3), 60, 8.0)
				game.earn(roundi(2 * game.pay), LUKAS + Vector3(0, 2.6, 0))
				game.say("DING! Der Lukas ist besiegt.", 2.5)
				fun.did(&"lukas")
			else:
				game.say(["Der Lukas lacht dich aus.", "Hat er überhaupt was gemerkt?", "Fast! Naja. Nicht fast.", "Knapp daneben, du Held."][mini(int(float(lukas[2]) * 4.0), 3)], 2.0)
				Kit.noise(game, "knock", -4.0, 1.0, LUKAS)
		if lukas[1] > 2.2:
			lukas = [0, 0.0, 0.0]


func _show_lukas(delta: float) -> void:
	var level := 0.0
	var up := 0.0
	if lukas[0] == 1:
		level = swing()
	elif lukas[0] == 2:
		level = lukas[2]
		var t: float = lukas[1]
		up = float(lukas[2]) * (sin(minf(t / 0.45, 1.0) * PI / 2.0) if t < 0.45 else maxf(0.0, 1.0 - pow((t - 0.45) * 1.6, 2.0)))
	for i in _strip.size():
		_strip[i].material_override = on_ if (i + 0.5) / _strip.size() < level else off_
	_puck.position.y = 0.6 + up * 4.85
	var goal := Vector3(0, 0, -14)
	if lukas[0] == 1:
		goal = Vector3(-55, 0, 0)
	elif lukas[0] == 2 and lukas[1] < 0.9:
		goal = Vector3(82, 0, 0)
	_hammer.position = _hammer.position.lerp(Vector3(0, 0.35, 1.55) if lukas[0] != 0 else Vector3(1.0, 0.25, 0.4), minf(delta * 10.0, 1.0))
	if lukas[0] != 0:
		goal.x = -goal.x
	_hammer.rotation_degrees = _hammer.rotation_degrees.lerp(goal, minf(delta * 16.0, 1.0))
	_bell.rotation.z = sin(_time * 30.0) * 0.3 * float(lukas[0] == 2 and lukas[1] > 0.45 and lukas[1] < 1.4 and lukas[2] > 0.9)


## ---- Hühnerrennen ----

func _chicken_run() -> void:
	var node := _turned(TRACK, 0)
	(game.clearing as Clearing).block(TRACK.x, TRACK.z, 5.0)
	(game.clearing as Clearing).block(TRACK.x - 5, TRACK.z, 4.0)
	(game.clearing as Clearing).block(TRACK.x + 5, TRACK.z, 4.0)
	for x: float in [-5.0, 0.0, 5.0]:
		fun.walls.append(Vector3(TRACK.x + x, TRACK.z, 3.0))
	var mold := Mold.new(node)
	var sand := Kit.skin("laub", Color(0.8, 0.62, 0.42), 2.0)
	mold.box(Vector3(14.4, 0.06, 4.4), Vector3(0, 0.03, 0), sand)
	for i in 5:
		var z := -2.0 + i * 1.0
		mold.box(Vector3(13.4, 0.12, 0.05), Vector3(0, 0.12, z), pale)
	for z: float in [-2.2, 2.2]:
		for i in 9:
			mold.box(Vector3(0.1, 0.62, 0.1), Vector3(-7.0 + i * 1.75, 0.31, z), wood)
		mold.box(Vector3(14.1, 0.1, 0.05), Vector3(0, 0.55, z), pale)
	for i in 8:  # Zielbogen
		for k in 2:
			mold.box(Vector3(0.14, 0.02, 0.5), Vector3(6.0 + k * 0.14, 0.075, -1.75 + i * 0.5), black if (i + k) % 2 == 0 else pale)
	for z: float in [-2.2, 2.2]:
		mold.box(Vector3(0.14, 2.3, 0.14), Vector3(6.1, 1.15, z), dark)
	mold.box(Vector3(0.12, 0.5, 4.6), Vector3(6.1, 2.35, 0), red)
	for i in 4:  # Startboxen
		mold.box(Vector3(0.9, 0.7, 0.05), Vector3(-6.6, 0.4, -2.0 + i), wood)
	mold.box(Vector3(0.06, 0.8, 4.2), Vector3(-7.0, 0.4, 0), wood)
	mold.flags(Vector3(-7.0, 2.2, -2.3), Vector3(6.1, 2.6, -2.3), black, fun.game.clearing.cloths, 0.5)
	mold.tube(0.05, 2.2, Vector3(-7.0, 1.1, -2.3), wood)
	mold.box(Vector3(5.6, 1.0, 0.12), Vector3(0, 3.35, 2.4), red)
	mold.box(Vector3(5.8, 0.12, 0.2), Vector3(0, 3.9, 2.4), pale)
	mold.bulbs(Vector3(-2.8, 2.85, 2.3), Vector3(2.8, 2.85, 2.3), black, fun.game.clearing.glow, 0.02, 0.4)
	for x: float in [-2.7, 2.7]:
		mold.box(Vector3(0.16, 3.9, 0.16), Vector3(x, 1.95, 2.5), dark)
	mold.box(Vector3(4.6, 0.9, 0.6), Vector3(0, 0.45, -3.3), red)  # Wetttisch
	for i in 5:
		mold.box(Vector3(0.44, 0.8, 0.03), Vector3(-1.84 + i * 0.92, 0.45, -3.61), pale)
	mold.box(Vector3(4.8, 0.07, 0.8), Vector3(0, 0.92, -3.3), pale)
	mold.done()
	Kit.sign(node, "ZIEL", Vector3(6.0, 2.35, 0), 0.38, Color(1, 0.95, 0.7), Vector3(0, -90, 0), 1.3)
	Kit.sign(node, "HÜHNERRENNEN", Vector3(0, 3.35, 2.3), 0.72, Color(1.0, 0.8, 0.35), Vector3(0, 180, 0), 1.4)
	Kit.solid(node, Vector3(4.7, 1.0, 0.7), Vector3(0, 0.5, -3.3))
	for z: float in [-2.2, 2.2]:
		Kit.solid(node, Vector3(14, 0.6, 0.1), Vector3(0, 0.3, z))
	Kit.lamp(node, Vector3(-3.5, 3.0, -1.6), Color(1.0, 0.78, 0.5), 2.2, 8.0)
	Kit.lamp(node, Vector3(4.0, 3.0, -1.6), Color(1.0, 0.78, 0.5), 2.2, 8.0)
	for i in 4:
		var bird := _chicken(FEATHERS[i])
		node.add_child(bird)
		bird.position = Vector3(-6.2, 0.06, -1.5 + i)
		_birds.append(bird)
		Kit.sign(node, CHICKENS[i], Vector3(-7.05, 0.85, -1.5 + i), 0.2, FEATHERS[i].lightened(0.35), Vector3(0, 90, 0)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		var box := Kit.block(node, Vector3(0.62, 0.22, 0.46), Vector3(1.6 - i * 0.95, 1.06, -3.35), dark)
		var statue := _chicken(FEATHERS[i])
		box.add_child(statue)
		statue.position = Vector3(0.05, 0.1, 0)
		statue.scale = Vector3.ONE * 0.75
		statue.rotation_degrees.y = 145
		var text := Kit.sign(box, CHICKENS[i], Vector3(0, 0.98, 0), 0.16, Color(1, 0.95, 0.8), Vector3(0, 180, 0), 1.2)
		text.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_bet_texts.append(text)
		Kit.usable(box, func() -> String: return "" if race[0] != 0 else "auf %s setzen" % CHICKENS[i] if bets[i] == 0 else "%s: %d € (E erhöht)" % [CHICKENS[i], bets[i]], func(_by: Player) -> void: _bet(i))
	var gun := Kit.block(node, Vector3(0.5, 0.36, 0.4), Vector3(-2.1, 1.14, -3.35), red)
	Kit.ball(gun, 0.14, Vector3(0, 0.22, 0), on_)
	Kit.usable(gun, func() -> String: return "Startschuss!" if race[0] == 0 else "", func(_by: Player) -> void:
		race = [1, 0.0]
		winner = -1
		_pecked.clear()
		for i in 4:
			_pace[i] = randf_range(1.15, 1.45)
			_busy_until[i] = 0.0
		Kit.noise(game, "bumm", -4.0, 1.7, TRACK)
		Kit.noise(game, "gacker_1", 2.0, 1.0, TRACK))
	for i in 5:
		fun.add_spot(TRACK + Vector3(-5.6 + i * 2.8 + (0.6 if i == 2 else 0.0), 0, 2.95), TRACK + Vector3(-3 + i * 1.5, 0, 0), &"jubelt" if i % 2 == 0 else &"", ["LAUF, GISELA!", "Schieber!", "Berta ist gedopt.", "Mein Haus auf Uschi!", "Das Huhn zwinkert."], &"huhn")


static func _chicken(color: Color) -> Node3D:
	var bird := Node3D.new()
	var plume := Kit.paint(color, 0.9)
	var red_ := Kit.paint(Color(0.85, 0.1, 0.08), 0.6)
	var beak := Kit.paint(Color(1.0, 0.6, 0.12), 0.5)
	var body := Node3D.new()
	bird.add_child(body)
	Kit.ball(body, 0.2, Vector3(0, 0.36, 0), plume, Vector3(1.25, 1.0, 0.95))
	Kit.ball(body, 0.13, Vector3(-0.2, 0.46, 0), plume, Vector3(1.0, 1.4, 0.7))
	for i in 3:
		Kit.box(body, Vector3(0.2, 0.22, 0.03), Vector3(-0.3, 0.56 + i * 0.03, (i - 1) * 0.06), plume, Vector3(0, (i - 1) * 20, 35))
	Kit.tube(body, 0.1, 0.3, Vector3(0.18, 0.56, 0), plume, Vector3(0, 0, -20), 0.07)
	Kit.ball(body, 0.1, Vector3(0.24, 0.72, 0), plume)
	Kit.box(body, Vector3(0.14, 0.09, 0.03), Vector3(0.23, 0.84, 0), red_)
	Kit.ball(body, 0.035, Vector3(0.31, 0.64, 0), red_, Vector3(1, 1.6, 1))
	Kit.tube(body, 0.035, 0.1, Vector3(0.36, 0.71, 0), beak, Vector3(0, 0, -90), 0.0)
	for side: float in [-1.0, 1.0]:
		Kit.ball(body, 0.024, Vector3(0.29, 0.75, side * 0.075), Kit.paint(Color.BLACK, 0.2))
		Kit.ball(body, 0.15, Vector3(-0.02, 0.38, side * 0.16), Kit.paint(color.darkened(0.2), 0.9), Vector3(1.2, 0.7, 0.4))
	Mold.tint(body)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0, 0.22, side * 0.08)
		bird.add_child(leg)
		Kit.tube(leg, 0.016, 0.2, Vector3(0, -0.1, 0), beak)
		Kit.box(leg, Vector3(0.14, 0.02, 0.09), Vector3(0.03, -0.2, 0), beak)
		Mold.tint(leg)
	return bird


func _bet(which: int) -> void:
	var next: int = STAKES[(STAKES.find(bets[which]) + 1) % STAKES.size()]
	var more := next - bets[which]
	if more > game.money + game.purse:
		more = -bets[which]
		next = 0
	game.take_money(more)
	bets[which] = next
	Kit.noise(game, "muenze", -2.0, 1.0 + next * 0.004, TRACK)


func _run_race(delta: float) -> void:
	if race[0] == 0:
		return
	race[1] += delta
	if race[0] == 2:
		if race[1] > 3.5:
			race = [0, 0.0]
			bets.fill(0)
			steps.fill(0.0)
		return
	for i in 4:
		if randf() < delta * 0.8:
			_pace[i] = randf_range(0.7, 2.0)
		var at := TRACK + Vector3(-6.2 + steps[i], 0.1, -1.5 + i)
		for item: Item in game.items:  # Futter und Krempel auf der Bahn halten auf
			if not item.held and item.position.distance_to(at) < 0.75 and not _pecked.has([i, item.get_instance_id()]):
				_pecked[[i, item.get_instance_id()]] = true
				_busy_until[i] = race[1] + 1.8
				Kit.noise(game, "gacker_2", 0.0, 1.1, at)
		if race[1] < _busy_until[i]:
			continue
		steps[i] += _pace[i] * delta
		if randf() < delta * 0.35:
			Kit.noise(game, ["gacker_1", "gacker_2"].pick_random(), -6.0, randf_range(0.9, 1.2), at)
		if steps[i] >= RUNWAY:
			winner = i
			race = [2, 0.0]
			var prize := roundi(bets[i] * 3.6)
			Kit.noise(game, "glocke", 0.0, 1.2, TRACK)
			Kit.pop(game, at + Vector3(0, 0.5, 0), FEATHERS[i], 40, 5.0)
			if prize > 0:
				game.earn(prize, TRACK + Vector3(0, 2.0, -3))
				game.say("%s gewinnt! %d € für dich." % [CHICKENS[i], prize], 3.5)
				fun.did(&"huhn")
			elif Array(bets).max() > 0:
				game.say("%s gewinnt. Dein Huhn ist jetzt Suppe." % CHICKENS[i], 3.5)
			else:
				game.say("%s gewinnt!" % CHICKENS[i], 2.5)
			return


func _show_race(delta: float) -> void:
	for i in 4:
		var bird := _birds[i]
		var goal := -6.2 + steps[i]
		var moved := goal - bird.position.x
		bird.position.x = lerpf(bird.position.x, goal, minf(delta * 12.0, 1.0)) if absf(moved) < 3.0 else goal
		var runs := absf(moved) > 0.004
		var body := bird.get_child(0) as Node3D
		var beat := _time * (22.0 if runs else 3.0) + i
		body.position.y = absf(sin(beat)) * (0.06 if runs else 0.0)
		body.rotation.z = sin(beat) * 0.12 if runs else (-0.55 * maxf(0.0, sin(_time * 1.7 + i * 1.9)))
		for k in 2:
			(bird.get_child(1 + k) as Node3D).rotation.z = sin(beat + PI * k) * 0.8 * float(runs)
		if race[0] == 2 and winner == i:
			body.position.y = absf(sin(_time * 9.0)) * 0.4
		_bet_texts[i].text = CHICKENS[i] + ("\n%d €" % bets[i] if bets[i] > 0 else "")


## ---- Hüpfburg ----

func _bouncy_castle() -> void:
	_castle = _turned(CASTLE, 0)
	_keep(CASTLE, 4.2, 3.5)
	var mold := Mold.new(_castle)
	var a := Kit.paint(Color(0.92, 0.2, 0.28), 0.35)
	var b := Kit.paint(Color(1.0, 0.78, 0.15), 0.35)
	var c := Kit.paint(Color(0.2, 0.5, 0.95), 0.35)
	for i in 7:
		mold.tube(0.42, 5.6, Vector3(0, 0.12, -2.4 + i * 0.8), b if i % 2 == 0 else a, Vector3(0, 0, 90), -1.0, 16)
	for level in 3:
		for side: float in [-1.0, 1.0]:
			mold.tube(0.32, 5.8, Vector3(0, 0.75 + level * 0.55, side * 2.95), [c, a, b][level], Vector3(0, 0, 90), -1.0, 16)
		mold.tube(0.32, 5.8, Vector3(2.95, 0.75 + level * 0.55, 0), [c, a, b][level], Vector3(90, 0, 0), -1.0, 16)
	for x: float in [-2.95, 2.95]:
		for z: float in [-2.95, 2.95]:
			mold.tube(0.55, 3.0, Vector3(x, 1.6, z), c, Vector3.ZERO, 0.5, 18)
			mold.ball(0.6, Vector3(x, 3.1, z), a, Vector3(1, 0.7, 1), 16)
			mold.tube(0.66, 1.2, Vector3(x, 3.75, z), b, Vector3.ZERO, 0.02, 18)
			mold.ball(0.12, Vector3(x, 4.4, z), a)
	mold.box(Vector3(0.14, 0.95, 4.4), Vector3(-2.9, 4.55, 0), Kit.paint(Color(0.55, 0.1, 0.3), 0.5))
	for side: float in [-1.0, 1.0]:
		mold.tube(0.07, 2.0, Vector3(-2.9, 3.9, side * 2.1), c)
	for i in 5:
		mold.ball(0.36, Vector3(2.95, 2.45, -2.0 + i * 1.0), b if i % 2 == 0 else c, Vector3(0.8, 1.1, 1), 14)
	mold.tube(0.3, 5.6, Vector3(-3.1, 0.25, 0), a, Vector3(90, 0, 0), -1.0, 16)
	mold.done()
	# Gesicht auf der Rückwand
	for side: float in [-1.0, 1.0]:
		Kit.ball(_castle, 0.34, Vector3(2.62, 1.75, side * 0.7), Kit.paint(Color.WHITE, 0.3), Vector3(0.4, 1, 1))
		Kit.ball(_castle, 0.16, Vector3(2.48, 1.7, side * 0.62), black, Vector3(0.4, 1, 1))
	Kit.solid(_castle, Vector3(5.6, 0.5, 5.6), Vector3(0, 0.25, 0))
	for side: float in [-1.0, 1.0]:
		Kit.solid(_castle, Vector3(6.4, 2.4, 0.6), Vector3(0, 1.2, side * 3.0))
	Kit.solid(_castle, Vector3(0.6, 2.4, 6.4), Vector3(3.0, 1.2, 0))
	Kit.solid(_castle, Vector3(1.0, 0.1, 4.6), Vector3(-3.3, 0.2, 0), Vector3(0, 0, 28))
	Kit.sign(_castle, "HÜPFBURG", Vector3(-3.0, 4.6, 0), 0.6, Color(1.0, 0.85, 0.4), Vector3(0, -90, 0), 1.3)
	Kit.lamp(_castle, Vector3(0, 3.0, 0), Color(1.0, 0.7, 0.6), 2.4, 7.0)
	for i in 3:
		fun.add_spot(CASTLE + Vector3(-1.2 + i * 1.2, 0.5, [-1.4, 1.3, -0.2][i]), CASTLE, &"jubelt", ["WUHU!", "Mir ist schlecht.", "NOCHMAL!", "Ich bin 47!"], &"burg")


## ---- Klohäuschen ----

func _loo() -> void:
	for i in LOOS.size():
		var hut := _turned(LOOS[i], -90)
		_keep(LOOS[i], 1.3, 1.1)
		var body := Node3D.new()
		hut.add_child(body)
		var mold := Mold.new(body)
		var paint := Kit.skin("dielen", [Color(0.3, 0.6, 0.65), Color(0.85, 0.5, 0.2)][i], 1.3)
		for x: float in [-0.6, 0.6]:
			mold.box(Vector3(0.08, 2.2, 1.2), Vector3(x, 1.1, 0), paint)
		mold.box(Vector3(1.24, 2.2, 0.08), Vector3(0, 1.1, -0.6), paint)
		mold.box(Vector3(1.05, 1.95, 0.07), Vector3(0, 1.02, 0.6), pale)
		for y: float in [0.4, 1.55]:
			mold.box(Vector3(1.0, 0.1, 0.03), Vector3(0, y, 0.65), paint)
		mold.box(Vector3(1.5, 0.1, 1.6), Vector3(0, 2.3, 0.05), dark, Vector3(8, 0, 0))
		mold.ball(0.1, Vector3(0, 1.75, 0.64), Kit.paint(Color(0.02, 0.02, 0.02)), Vector3(1, 1, 0.2))
		mold.ball(0.04, Vector3(0.4, 1.05, 0.67), gold)
		mold.tube(0.05, 1.0, Vector3(0.45, 2.7, -0.5), iron)
		mold.done()
		Kit.sign(body, ["WC", "WC (sauber)"][i], Vector3(0, 2.05, 0.66), 0.2, Color(1, 0.95, 0.8))
		var box := Kit.solid(hut, Vector3(1.3, 2.3, 1.3), Vector3(0, 1.15, 0))
		_huts.append(body)
		Kit.usable(box, func() -> String: return "" if tilt[i] > 0.0 else ("umkippen (BESETZT!)" if _loo_spots[i]["who"] != null else "umkippen"), func(_by: Player) -> void: tip_over(i))
		_loo_spots.append(fun.add_spot(LOOS[i] + Vector3(-1.1, 0, 0), LOOS[i], &"", [], &"klo"))
		fun.add_spot(LOOS[i] + Vector3(-2.6, 0, 0.2 - i * 0.6), LOOS[i], &"", ["Beeilung!", "Ich platze gleich.", "Seit 20 Minuten!", "Ich geh jetzt in den Wald."])
	Kit.lamp(self, LOOS[0] + Vector3(-1.0, 2.6, -0.9), Color(0.85, 0.95, 1.0), 1.4, 5.0)


func tip_over(which: int) -> void:
	if tilt[which] > 0.0:
		return
	tilt[which] = 0.01
	_hut_time[which] = 9.0
	Kit.noise(game, "scrap", 4.0, 0.8, LOOS[which])
	var guest: Folk = _loo_spots[which]["who"]
	if guest != null and guest.data.get("do") != null and guest.data["do"]["there"]:
		guest.position = LOOS[which] + Vector3(-1.4, 0.3, 0)
		fun.knock(guest, Vector3(-5, 7, randf_range(-2, 2)), ["ICH WAR NICHT FERTIG!", "BESETZT!!!", "MEINE HOSE!"])
		Kit.pop(game, LOOS[which] + Vector3(-0.6, 0.8, 0), Color(0.35, 0.22, 0.08), 50, 6.0)
		Kit.noise(game, "splash", 2.0, 0.6, LOOS[which])
		fun.did(&"klo")


## ---- Wippe ----

func _see_saw() -> void:
	var node := _turned(SEESAW, 0)
	_keep(SEESAW, 2.6, 1.6)
	var mold := Mold.new(node)
	mold.tube(0.4, 1.5, Vector3(0, 0.38, 0), red, Vector3(90, 0, 0), -1.0, 3)
	for z: float in [-0.7, 0.7]:
		mold.box(Vector3(0.14, 4.6, 0.14), Vector3(-2.3, 2.3, z), dark)
	mold.box(Vector3(0.18, 0.18, 1.8), Vector3(-2.3, 4.6, 0), dark)
	mold.box(Vector3(1.1, 0.06, 1.1), Vector3(2.35, 0.03, 0), Kit.paint(Color(1.0, 0.8, 0.1), 0.6, 0.0, 0.2))
	mold.done()
	_plank = Node3D.new()
	node.add_child(_plank)
	_plank.position.y = 0.72
	Kit.box(_plank, Vector3(5.2, 0.12, 0.8), Vector3.ZERO, pale)
	for x: float in [-2.3, 2.3]:
		Kit.box(_plank, Vector3(0.7, 0.03, 0.7), Vector3(x, 0.07, 0), red)
	_weight = Node3D.new()
	node.add_child(_weight)
	Kit.box(_weight, Vector3(0.8, 0.55, 0.6), Vector3(0, 0.27, 0), Kit.paint(Color(0.12, 0.12, 0.14), 0.4, 0.8))
	Kit.box(_weight, Vector3(1.1, 0.2, 0.7), Vector3(0, 0.6, 0), Kit.paint(Color(0.12, 0.12, 0.14), 0.4, 0.8))
	Kit.sign(_weight, "1 TONNE", Vector3(0, 0.3, 0.32), 0.18, Color(1, 1, 1))
	Kit.sign(_weight, "1 TONNE", Vector3(0, 0.3, -0.32), 0.18, Color(1, 1, 1), Vector3(0, 180, 0))
	Kit.sign(node, "HIER STEHEN", Vector3(2.35, 0.09, 0), 0.17, Color(0.1, 0.05, 0.02), Vector3(-90, 0, 0))
	Looks.board(node, "SCHLEUDERBRETT", Vector3(-2.3, 5.0, 0), 3.4, 0.6, Looks.navy, game.clearing.glow)
	Kit.lamp(node, Vector3(0, 3.0, -1.0), Color(1.0, 0.75, 0.5), 1.4, 5.0)
	var rope := Kit.solid(node, Vector3(0.4, 1.4, 0.4), Vector3(2.3, 0.9, 1.3))
	Kit.tube(rope, 0.05, 1.5, Vector3(0, -0.1, 0), wood)
	Kit.box(rope, Vector3(0.28, 0.28, 0.16), Vector3(0, 0.6, 0), Kit.paint(Color(0.9, 0.1, 0.08), 0.4, 0.0, 0.8))
	Kit.usable(rope, func() -> String: return "Gewicht fallen lassen (2 Sekunden!)" if seesaw[0] == 0 else "", func(_by: Player) -> void:
		seesaw = [1, 0.0]
		Kit.noise(game, "winding", 0.0, 0.8, SEESAW))


func _run_seesaw(delta: float) -> void:
	if seesaw[0] == 0:
		return
	var before: float = seesaw[1]
	seesaw[1] += delta
	if seesaw[0] == 1:
		if int(before * 2.0) != int(float(seesaw[1]) * 2.0):
			Kit.noise(game, "knock", -2.0, 1.4, SEESAW)
		if seesaw[1] >= 2.3:
			seesaw = [2, 0.0]
			Kit.noise(game, "hammer", 6.0, 0.5, SEESAW)
			var spot := SEESAW + Vector3(2.35, 0, 0)
			Kit.pop(game, SEESAW + Vector3(-2.3, 0.3, 0), Color(0.6, 0.5, 0.4), 30, 5.0)
			for who: Player in fun.everyone():
				if who.seat == null and Vector2(who.position.x - spot.x, who.position.z - spot.z).length() < 1.0 and who.position.y < 1.2:
					game.hurl(who, Vector3(-3.0, 16.0, -4.0))
					fun.did(&"wippe")
			for guest: Folk in game.guests:
				if fun._can_hit(guest) and guest.position.distance_to(spot) < 1.0:
					fun.knock(guest, Vector3(-3, 15, -4), ["ICH KANN FLIEGEN!", "MAMA!"])
			for item: Item in game.items:
				if not item.held and item.position.distance_to(spot) < 1.0:
					item.linear_velocity = Vector3(randf_range(-3, 1), 13, randf_range(-5, 0))
			for cart in fun.carts:
				if cart.position.distance_to(spot) < 1.7:
					cart.velocity.y = 10.0
	elif seesaw[1] > 3.0:
		seesaw = [0, 0.0]


func _show_seesaw(delta: float) -> void:
	var goal := -0.27 if seesaw[0] != 2 else 0.27  # links hoch, bis das Gewicht fällt
	_plank.rotation.z = lerpf(_plank.rotation.z, goal, minf(delta * 22.0, 1.0))
	var high := 3.6
	if seesaw[0] == 1:
		high = 3.6 - maxf(0.0, pow(maxf(float(seesaw[1]) - 1.9, 0.0) / 0.4, 2.0)) * 2.5
	elif seesaw[0] == 2:
		high = 0.2 if seesaw[1] < 1.4 else lerpf(0.2, 3.6, minf((float(seesaw[1]) - 1.4) / 1.5, 1.0))
	_weight.position = Vector3(-2.3, high, 0)


## ---- Bühne ----

func _stage() -> void:
	var node := _turned(STAGE, 180)
	_keep(STAGE, 4.0, 3.6)
	var mold := Mold.new(node)
	mold.box(Vector3(7.4, 0.12, 3.8), Vector3(0, 0.64, 0), wood)
	for i in 13:
		mold.box(Vector3(0.52, 0.6, 0.06), Vector3(-3.36 + i * 0.56, 0.31, 1.88), red if i % 2 == 0 else pale)
	for x: float in [-3.5, 3.5]:
		for z: float in [-1.7, 1.7]:
			mold.box(Vector3(0.2, 4.4, 0.2), Vector3(x, 2.2, z), dark)
	_stripes(mold, Vector3(-3.9, 4.9, -2.0), Vector3(-3.9, 4.2, 2.2), Vector3(7.8, 0, 0), 12, Kit.cloth(Color(0.35, 0.12, 0.45)), Kit.cloth(Color(0.95, 0.75, 0.3)))
	for i in 14:  # Vorhang
		var x := -3.4 + i * 0.52
		mold.tube(0.27, 3.6, Vector3(x, 2.5, -1.7), Kit.cloth(Color(0.5, 0.06, 0.12) if i % 2 == 0 else Color(0.4, 0.04, 0.09)), Vector3.ZERO, 0.24, 10)
	mold.bulbs(Vector3(-3.9, 4.2, 2.2), Vector3(3.9, 4.2, 2.2), black, fun.game.clearing.glow, 0.2, 0.42)
	mold.box(Vector3(6.0, 0.85, 0.1), Vector3(0, 4.62, 2.32), Kit.skin("dielen", Color(0.3, 0.12, 0.36), 1.4))
	mold.box(Vector3(6.2, 0.1, 0.16), Vector3(0, 5.08, 2.32), gold)
	mold.box(Vector3(6.2, 0.1, 0.16), Vector3(0, 4.16, 2.32), gold)
	for i in 3:
		mold.box(Vector3(1.4, 0.2, 0.36), Vector3(-2.6, 0.1 + i * 0.2, 2.62 - i * 0.3), pale)
	# Schlagzeug
	var skin := Kit.paint(Color(0.95, 0.92, 0.85), 0.6)
	var shell := Kit.paint(Color(0.75, 0.08, 0.1), 0.25, 0.3)
	mold.tube(0.42, 0.45, Vector3(1.9, 1.14, -0.55), shell, Vector3(90, 0, 0), -1.0, 22)
	mold.tube(0.4, 0.47, Vector3(1.9, 1.14, -0.55), skin, Vector3(90, 0, 0), -1.0, 22)
	for spot: Vector3 in [Vector3(1.4, 1.4, -0.75), Vector3(2.35, 1.4, -0.75), Vector3(1.6, 1.68, -0.45), Vector3(2.15, 1.68, -0.45)]:
		mold.tube(0.21, 0.24, spot, shell, Vector3(-12, 0, 0), -1.0, 18)
		mold.tube(0.2, 0.26, spot, skin, Vector3(-12, 0, 0), -1.0, 18)
		mold.tube(0.02, spot.y - 0.75, Vector3(spot.x, 0.35 + spot.y / 2.0, spot.z), steel)
	for spot: Vector3 in [Vector3(1.1, 2.0, -0.4), Vector3(2.75, 2.0, -0.4)]:
		mold.tube(0.3, 0.02, spot, gold, Vector3(14, 0, 0), -1.0, 20)
		mold.tube(0.018, 1.3, spot - Vector3(0, 0.65, 0), steel)
	# Verstärker und Boxen
	for x: float in [-3.0, 3.0]:
		mold.box(Vector3(0.75, 1.15, 0.55), Vector3(x, 1.28, 0.9), black)
		for y: float in [1.02, 1.5]:
			mold.tube(0.22, 0.05, Vector3(x, y, 1.19), iron, Vector3(90, 0, 0), 0.14, 18)
	mold.rod(Vector3(-0.2, 0.7, 1.3), Vector3(-0.2, 2.15, 1.3), 0.025, steel)
	mold.ball(0.09, Vector3(-0.2, 2.22, 1.34), black)
	mold.done()
	Kit.solid(node, Vector3(7.4, 0.7, 3.8), Vector3(0, 0.35, 0))
	Kit.solid(node, Vector3(1.4, 0.1, 1.2), Vector3(-2.6, 0.3, 2.35), Vector3(33, 0, 0))
	Kit.sign(node, "BÜHNE DER SCHANDE", Vector3(0, 4.62, 2.42), 0.5, Color(1.0, 0.85, 0.5), Vector3.ZERO, 1.4)
	Kit.spot(node, Vector3(-3.3, 4.0, 2.0), Vector3(0.6, 0.9, -0.4), Color(1.0, 0.35, 0.65), 9.0, 9.0, 34.0, false)
	Kit.spot(node, Vector3(3.3, 4.0, 2.0), Vector3(-0.6, 0.9, -0.4), Color(0.35, 0.65, 1.0), 9.0, 9.0, 34.0, false)
	Kit.lamp(node, Vector3(0, 3.3, 0.6), Color(1.0, 0.75, 0.5), 1.8, 6.0)
	# Vier Plätze: Schlagzeug, Bass, Gitarre, Akkordeon
	for i in 4:
		var place: Vector3 = [Vector3(1.9, 0.78, -1.2), Vector3(0.75, 0.7, 0.55), Vector3(-0.9, 0.7, 0.75), Vector3(-2.0, 0.7, -0.4)][i]
		var title: String = ["Schlagzeug", "Teekisten-Bass", "Gitarre", "Akkordeon"][i]
		var seat := Node3D.new()
		seat.position = place
		node.add_child(seat)
		seat.set_meta(&"musik", i)
		Kit.seats.append(seat)
		band_seats.append(seat)
		var body := Kit.solid(node, Vector3(0.7, 1.0, 0.5), place + Vector3(0, 0.55, 0.55 if i != 0 else 0.65))
		body.collision_layer = 2
		match i:
			0:
				Kit.tube(body, 0.2, 0.08, Vector3(0, -0.1, -0.65), black)
			1:
				Kit.box(body, Vector3(0.55, 0.5, 0.45), Vector3(0, -0.28, 0), pale)
				Kit.tube(body, 0.03, 1.5, Vector3(0.18, 0.6, 0), wood)
				Kit.tube(body, 0.008, 1.4, Vector3(0.06, 0.55, 0), steel, Vector3(0, 0, -9))
			2:
				Props.one(body, &"ukulele", Vector3(0, 0.0, 0), Vector3(0, 0, -62), 1.9)
			3:
				for k in 9:
					Kit.box(body, Vector3(0.05, 0.42 - 0.04 * (k % 2), 0.24), Vector3(-0.2 + k * 0.05, 0.05, 0), black if k % 2 == 0 else shell)
				for x: float in [-0.27, 0.27]:
					Kit.box(body, Vector3(0.12, 0.46, 0.28), Vector3(x, 0.05, 0), Kit.paint(Color(0.75, 0.1, 0.15), 0.25, 0.4))
		Kit.usable(body, func() -> String: return "" if game.taken(seat) else "%s spielen" % title, func(by: Player) -> void:
			if not game.taken(seat):
				game.sit_on(seat, by))
		var stem := AudioStreamPlayer3D.new()
		var path := "res://sounds/band_%d.wav" % i
		if ResourceLoader.exists(path):
			var sound := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
			sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
			sound.loop_end = int(sound.get_length() * sound.mix_rate)
			stem.stream = sound
		stem.unit_size = 14.0
		stem.max_distance = 70.0
		node.add_child(stem)
		stem.position = place + Vector3(0, 1.0, 0)
		_stems.append(stem)
	for i in 11:
		var row := i / 6
		var at := STAGE + Vector3(-3.4 + (i % 6) * 1.35 + row * 0.6, 0, -3.6 - row * 1.3)
		fun.add_spot(at, STAGE, &"tanzt", ["ZUGABE!", "WAHNSINN!", "Kennt ihr auch was Schönes?", "LAUTER!", "Ich liebe den Bass!"], &"buehne")


func _run_band(delta: float) -> void:
	playing = band_seats.filter(func(seat: Node3D) -> bool: return game.taken(seat)).size()
	if playing == 0:
		_tip_in = 5.0
		return
	var crowd := (game.guests as Array).filter(func(guest: Folk) -> bool: return guest.pose == &"tanzt" and guest.position.distance_to(STAGE) < 9.0)
	if randf() < delta * 1.4 and crowd.size() < 4 + playing * 3:
		var idle := (game.guests as Array).filter(func(guest: Folk) -> bool: return guest.data.get("ride") == null and guest.data.get("fly") == null and (guest.data.get("do") == null or guest.data["do"].get("there", false) and guest.data["do"]["spot"]["what"] != &"buehne" and guest.data["do"]["spot"]["what"] != &"klo"))
		var free := fun.spots.filter(func(spot: Dictionary) -> bool: return spot["what"] == &"buehne" and spot["who"] == null)
		if not idle.is_empty() and not free.is_empty():
			var guest: Folk = idle.pick_random()
			fun.leave_spot(guest)
			free[0]["who"] = guest
			guest.pace = 3.4
			guest.path = game._around(guest.position, free[0]["at"])
			guest.data["do"] = {"what": "hockt", "time": randf_range(25, 50), "spot": free[0], "there": false}
	if crowd.size() >= 6:
		fun.did(&"band")
	_tip_in -= delta * playing
	if _tip_in <= 0.0 and not crowd.is_empty():
		_tip_in = 5.0
		var guest: Folk = crowd.pick_random()
		game.lose_coin(guest.position + Vector3(0, 1.6, 0), (STAGE - guest.position).normalized() * 3.0 + Vector3(0, 4, 0), 1 + crowd.size() / 4)


func _show_band(delta: float) -> void:
	var any := false
	for seat in band_seats:
		any = any or game.taken(seat)
	for i in 4:
		var stem := _stems[i]
		if stem.stream == null:
			continue
		if any and not stem.playing:
			for other in _stems:
				other.volume_db = -70.0
				other.play()
		elif not any and stem.playing and stem.volume_db < -50.0:
			stem.stop()
		var loud := -3.0 if game.taken(band_seats[i]) else -70.0
		stem.volume_db = move_toward(stem.volume_db, loud, delta * 260.0)


## ---- Fotowand und Hüte ----

func _photo_wall() -> void:
	var node := _turned(PHOTO, 188)
	_keep(PHOTO, 3.0, 1.2)
	var mold := Mold.new(node)
	mold.box(Vector3(4.2, 2.9, 0.1), Vector3(0, 1.55, 0), Kit.paint(Color(0.12, 0.2, 0.42), 0.9))
	for x: float in [-2.15, 2.15]:
		mold.box(Vector3(0.14, 3.2, 0.14), Vector3(x, 1.6, 0), dark)
	for y: float in [0.1, 3.05]:
		mold.box(Vector3(4.4, 0.14, 0.14), Vector3(0, y, 0), dark)
	mold.ball(0.55, Vector3(1.35, 2.35, 0.02), Kit.paint(Color(1.0, 0.9, 0.6), 0.8, 0.0, 0.5), Vector3(1, 1, 0.12), 24)
	for i in 16:
		mold.ball(0.03, Vector3(-1.9 + fmod(i * 1.37, 3.7), 1.5 + fmod(i * 0.71, 1.4), 0.055), Kit.paint(Color.WHITE, 0.5, 0.0, 1.5), Vector3(1, 1, 0.3), 8)
	for i in 7:
		mold.tube(0.45 - (i % 3) * 0.08, 0.08, Vector3(-1.9 + i * 0.62, 0.45 + (i % 2) * 0.1, 0.05), Kit.paint(Color(0.05, 0.12, 0.1), 0.9), Vector3.ZERO, 0.0, 3)
	for i in 3:  # Achterbahn aus Pappe
		mold.tube(0.7, 0.05, Vector3(-1.2 + i * 0.95, 0.95 + i * 0.12, 0.06), Kit.paint(Color(0.85, 0.2, 0.2), 0.7), Vector3(90, 0, 0), -1.0, 24)
		mold.tube(0.6, 0.06, Vector3(-1.2 + i * 0.95, 0.95 + i * 0.12, 0.062), Kit.paint(Color(0.12, 0.2, 0.42), 0.9), Vector3(90, 0, 0), -1.0, 24)
	mold.box(Vector3(2.6, 0.4, 0.5), Vector3(0, 0.2, 0.75), pale)
	for i in 11:  # Rückseite: Bretter und Streben
		mold.box(Vector3(0.36, 2.9, 0.03), Vector3(-2.0 + i * 0.4, 1.55, -0.08), wood)
	for y: float in [0.6, 2.5]:
		mold.box(Vector3(4.3, 0.14, 0.06), Vector3(0, y, -0.12), dark)
	for x: float in [-1.6, 1.6]:
		mold.rod(Vector3(x, 2.5, -0.12), Vector3(x, 0.0, -1.3), 0.06, dark)
	# Kamera auf Beinen
	for i in 3:
		var angle := i * TAU / 3.0
		mold.rod(Vector3(cos(angle) * 0.5, 0, 4.3 + sin(angle) * 0.5), Vector3(0, 1.3, 4.3), 0.03, wood)
	mold.box(Vector3(0.42, 0.42, 0.4), Vector3(0, 1.5, 4.3), black)
	mold.tube(0.11, 0.2, Vector3(0, 1.5, 4.02), gold, Vector3(90, 0, 0), -1.0, 16)
	# Hutständer
	mold.at(Vector3(-3.4, 0, 0.6))
	mold.tube(0.05, 2.2, Vector3(0, 1.1, 0), dark)
	mold.tube(0.35, 0.06, Vector3(0, 0.03, 0), dark)
	mold.done()
	Kit.solid(node, Vector3(4.4, 3.2, 0.2), Vector3(0, 1.6, 0))
	Kit.sign(node, "NICHT VON HINTEN GUCKEN", Vector3(0, 1.6, -0.14), 0.2, Color(0.95, 0.9, 0.75), Vector3(0, 180, 3), 0.6)
	Kit.solid(node, Vector3(2.6, 0.4, 0.5), Vector3(0, 0.2, 0.75))
	var title := Kit.sign(node, "GRÜSSE VOM RUMMEL", Vector3(0, 2.72, 0.09), 0.36, Color(1.0, 0.85, 0.35), Vector3.ZERO, 1.1)
	title.outline_size = 20
	for i in 6:
		var angle := i * TAU / 6.0
		var peg := Node3D.new()
		node.add_child(peg)
		peg.position = Vector3(-3.4 + cos(angle) * 0.42, 1.05 + (i % 3) * 0.42, 0.6 + sin(angle) * 0.42)
		var model := Folk.hat_model(Fun.HATS[1 + i % 6], Color(0.3, 0.5, 0.7))
		peg.add_child(model)
		model.scale = Vector3.ONE * 0.8
		model.position.y = -0.3
	var rack := Kit.solid(node, Vector3(1.1, 2.2, 1.1), Vector3(-3.4, 1.1, 0.6))
	Kit.usable(rack, "Hut wechseln", func(_by: Player) -> void:
		game.next_hat()
		Kit.noise(game, "swish", -6.0, 1.5, PHOTO))
	Kit.sign(node, "HÜTE", Vector3(-3.4, 2.5, 0.6), 0.3, Color(1, 0.85, 0.5)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.lamp(node, Vector3(0, 3.4, 2.6), Color(1.0, 0.85, 0.65), 2.2, 7.0)
	_flash_light = Kit.lamp(node, Vector3(0, 1.9, 4.0), Color(1.0, 0.98, 0.95), 0.0, 14.0)
	var shutter := Kit.solid(node, Vector3(0.6, 1.0, 0.6), Vector3(0, 1.3, 4.35))
	Kit.usable(shutter, func() -> String: return "Selbstauslöser (4 Sekunden)" if flash < 0.0 else "", func(_by: Player) -> void:
		flash = 4.0)
	_view = SubViewport.new()
	_view.size = Vector2i(512, 384)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_lens = Camera3D.new()
	_lens.fov = 52
	_view.add_child(_lens)
	_lens.look_at_from_position(node.transform * Vector3(0, 1.55, 3.85), node.transform * Vector3(0, 1.35, 0))
	for i in 5:  # Abzüge hängen an der Leine daneben
		var frame := Kit.box(node, Vector3(0.62, 0.62, 0.02), Vector3(-4.6 - i * 0.7, 1.75 - 0.05 * sin(i * 0.8) , 0.1), Kit.paint(Color(0.95, 0.94, 0.9), 0.8), Vector3(0, 0, [3, -4, 2, -2, 4][i]))
		var paper := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.54, 0.42)
		paper.mesh = quad
		paper.position = Vector3(0, 0.05, 0.012)
		paper.material_override = Kit.paint(Color(0.07, 0.06, 0.07), 0.4)
		frame.add_child(paper)
		_prints.append(paper)
	Kit.box(node, Vector3(3.7, 0.015, 0.015), Vector3(-6.0, 2.08, 0.1), black)
	for x: float in [-4.15, -7.85]:
		Kit.tube(node, 0.05, 2.2, Vector3(x, 1.1, 0.1), wood)


func _run_photo(delta: float) -> void:
	if flash < 0.0:
		return
	var before := flash
	flash -= delta
	if flash > 0.0:
		if int(before) != int(flash):
			game.say("%d" % (int(flash) + 1), 0.9)
			Kit.noise(game, "ding", -6.0, 1.0, PHOTO)
		return
	flash = -1.0
	photos += 1
	Kit.noise(game, "klick", 4.0, 1.0, PHOTO)
	var front := basis_of(PHOTO, 188)
	for who: Player in fun.everyone():
		var spot := front.affine_inverse() * who.position
		if absf(spot.x) < 2.2 and spot.z > 0.1 and spot.z < 3.6:
			if game.hat_of(who) != &"":
				fun.did(&"foto")


static func basis_of(at: Vector3, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)


## Jeder Rechner macht sein eigenes Bild.
func _snap() -> void:
	_flash_light.light_energy = 14.0
	create_tween().tween_property(_flash_light, "light_energy", 0.0, 0.5)
	if DisplayServer.get_name() == "headless":
		return
	_lens.current = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture := ImageTexture.create_from_image(_view.get_texture().get_image())
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_texture = picture
	_prints[(photos - 1) % _prints.size()].material_override = look
	game.hud.polaroid(picture)


## ---- Angeln ----

func _fishing() -> void:
	var node := _turned(ROD, 90)
	_rod = Node3D.new()
	node.add_child(_rod)
	Kit.tube(_rod, 0.025, 2.6, Vector3(0, 0.75, 1.0), wood, Vector3(55, 0, 0), 0.008)
	Kit.tube(_rod, 0.07, 0.08, Vector3(0.05, 0.25, 0.2), gold, Vector3(0, 0, 90))
	_bob = Node3D.new()
	add_child(_bob)
	Kit.ball(_bob, 0.11, Vector3.ZERO, Kit.paint(Color(0.95, 0.12, 0.1), 0.3, 0.0, 0.8))
	Kit.ball(_bob, 0.112, Vector3(0, -0.02, 0), Kit.paint(Color.WHITE, 0.3), Vector3(1, 0.6, 1))
	var stand := Kit.solid(node, Vector3(0.5, 1.0, 0.8), Vector3(0, 0.5, 0.3))
	stand.collision_layer = 2
	Kit.sign(node, "ANGELN", Vector3(0, 1.75, 0.2), 0.22, Color(0.7, 0.9, 1.0)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(stand, func() -> String: return ["Angel auswerfen", "warten, bis der Schwimmer untergeht ...", "JETZT ZIEHEN!"][line[0]], func(_by: Player) -> void: _pull())


func _pull() -> void:
	match line[0]:
		0:
			line = [1, randf_range(2.5, 8.0)]
			Kit.noise(game, "swish", 0.0, 0.9, ROD)
			fun.splash.call_deferred(Clearing.POND + Vector3(1.2, 0, 0.6), 6)
		1:
			line = [0, 0.0]
			game.say("Zu früh. Der Wurm bedankt sich.")
		2:
			line = [0, 0.0]
			var luck := randf()
			var kind := &"fisch"
			for entry: Array in [[0.34, &"fisch"], [0.5, &"stiefel"], [0.62, &"dose"], [0.74, &"ente"], [0.82, &"zwerg"], [0.9, &"koffer"], [0.95, &"huhn"], [1.0, &"goldfisch"]]:
				if luck <= entry[0]:
					kind = entry[1]
					break
			var from := Clearing.POND + Vector3(1.2, 0.4, 0.6)
			var item := fun.throw_in(kind, from, Vector3(-4.6, 7.6, 0.2))
			item.angular_velocity = Vector3(3, 6, 2)
			fun.splash(from, 26)
			game.say({&"fisch": "Ein Fisch! Bring ihn zur Pfandkiste oder wirf ihn jemandem ins Gesicht.", &"goldfisch": "EIN GOLDFISCH! Der ist was wert!", &"koffer": "Ein Koffer! Da klimpert was. Ab in die Pfandkiste."}.get(kind, "Ein %s. Petri Heil." % item.title), 3.5)
			if kind != &"fisch" and kind != &"goldfisch":
				fun.did(&"angel")


func _run_line(delta: float) -> void:
	if line[0] == 0:
		return
	line[1] -= delta
	if line[0] == 1 and line[1] <= 0.0:
		line = [2, 1.5]
		Kit.noise(game, "splash", 0.0, 1.3, ROD)
		Kit.pop(game, Clearing.POND + Vector3(1.2, 0.1, 0.6), Color(0.6, 0.8, 1.0), 14, 3.0)
	elif line[0] == 2 and line[1] <= 0.0:
		line = [0, 0.0]


func _show_line(delta: float) -> void:
	_bob.visible = line[0] != 0
	_bob.position = Clearing.POND + Vector3(1.2, 0.08 + sin(_time * 2.0) * 0.03 - (0.16 if line[0] == 2 else 0.0), 0.6)
	_rod.rotation.x = lerpf(_rod.rotation.x, 0.25 + sin(_time * 30.0) * 0.05 if line[0] == 2 else (0.1 if line[0] == 1 else -0.35), minf(delta * 9.0, 1.0))


## ---- Kleineres ----

func _rockets() -> void:
	var at := Vector3(11.4, 0, 12.4)
	_keep(at, 1.2, 0.8)
	var box := Kit.block(self, Vector3(1.2, 0.7, 0.8), at + Vector3(0, 0.35, 0), red, Vector3(0, -30, 0))
	for i in 7:
		var stick := Fun.make(&"rakete")
		for child in stick.get_children():
			if child is MeshInstance3D:
				child.reparent(box, false)
				(child as Node3D).transform = Transform3D(Basis.from_euler(Vector3(-PI / 2.0 + 0.2 * sin(i * 2.0), 0, 0.2 * cos(i * 3.0))), Vector3(-0.45 + i * 0.15, 0.4, 0.1 * (i % 3 - 1))) * (child as Node3D).transform
		stick.free()
	Mold.bake(box)
	Kit.sign(box, "RAKETEN\nnicht auf Menschen zielen", Vector3(0, 0.0, 0.42), 0.13, Color(1, 0.95, 0.7))
	Kit.sign(box, "FEUERWERK", Vector3(0, 1.15, 0), 0.28, Color(1, 0.6, 0.4)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(box, func() -> String: return "Rakete nehmen, dann werfen" if _rocket_in <= 0.0 else "", func(_by: Player) -> void:
		_rocket_in = 0.6
		fun.give(&"rakete"))


func _phone() -> void:
	var box := Kit.solid(self, Vector3(0.7, 1.7, 0.7), Vector3(46.2, 0.85, -18.0))
	Kit.box(box, Vector3(0.1, 1.05, 0.1), Vector3(0, -0.33, -0.05), iron)
	Kit.box(box, Vector3(0.6, 0.05, 0.5), Vector3(0, 0.18, -0.05), wood)
	Kit.sign(box, "TELEFON", Vector3(0, 0.85, 0), 0.2, Color(1, 0.9, 0.6)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Kit.usable(box, "irgendwen anrufen", func(_by: Player) -> void:
		game.say(CALLS.pick_random(), 5.0)
		Kit.noise(game, "switch", 0.0, 0.8, Vector3(46.2, 1, -18))
		fun.did(&"streich"))


func _ghost() -> void:
	var node := _turned(Vector3(-38.2, 0, -14.4), 62)
	fun.walls.append(Vector3(-38.2, -14.4, 3.6))
	_skull = Node3D.new()
	node.add_child(_skull)
	var bone := Kit.paint(Color(0.9, 0.95, 0.8), 0.7, 0.0, 0.5)
	Kit.ball(_skull, 0.7, Vector3(0, 0, 0), bone, Vector3(0.9, 1.0, 0.9))
	Kit.box(_skull, Vector3(0.7, 0.4, 0.5), Vector3(0, -0.72, 0.15), bone)
	for x: float in [-0.27, 0.27]:
		Kit.ball(_skull, 0.2, Vector3(x, 0.02, 0.5), black)
		Kit.ball(_skull, 0.08, Vector3(x, 0.0, 0.66), Kit.paint(Color(1.0, 0.1, 0.05), 0.3, 0.0, 9.0))
	Kit.lamp(_skull, Vector3(0, 0, 1.4), Color(0.4, 1.0, 0.4), 4.0, 9.0)
	_skull.visible = false
	var knob := Kit.solid(node, Vector3(1.7, 2.2, 0.3), Vector3(0, 1.1, 0.12))
	Kit.usable(knob, func() -> String: return "anklopfen" if spook <= 0.0 else "", func(_by: Player) -> void:
		spook = 3.0
		game.player.shake = 0.8
		Kit.noise(game, "spuk", 5.0, 1.0, knob.global_position)
		for guest: Folk in game.guests:
			if fun._can_hit(guest) and guest.position.distance_to(knob.global_position) < 11.0:
				fun.flee(guest, knob.global_position)
				fun.speak(guest, ["AAAAAH!", "EIN SCHÄDEL!", "MAMA!", "NEIN NEIN NEIN"].pick_random())
				fun.did(&"spuk"))
	for i in 4:
		var at := node.transform * Vector3(-2.4 + i * 1.6, 0, 3.4 + (i % 2))
		fun.add_spot(at, node.position, &"", ["Ist da wer?", "Klopf du.", "Angeblich verflucht.", "Ich hab keine Angst."], &"geist")


func _show_ghost(delta: float) -> void:
	_skull.visible = spook > 0.0
	if spook <= 0.0:
		_skull.position = Vector3(0, 1.4, -0.6)
		_skull.scale = Vector3.ONE * 0.4
		return
	var out := minf((3.0 - spook) / 0.16, 1.0) if spook > 0.7 else spook / 0.7
	_skull.position = _skull.position.lerp(Vector3(sin(_time * 40.0) * 0.06, 1.75 + sin(_time * 5.0) * 0.12, 2.0 * out), minf(delta * 20.0, 1.0))
	_skull.scale = Vector3.ONE * lerpf(0.4, 1.25, out)


## Überall, wo man sich hinsetzen kann.
func _seats() -> void:
	for entry: Array in [
		[Vector3(-33.4, 0.42, 6.8), 98.0, 1.9, 3, "aufs Sofa setzen"], [Vector3(-29.2, 0.34, 3.0), 8.0, 2.4, 2, "ans Feuer setzen"],
		[Vector3(33.4, 0.5, -20.6), 180.0, 1.4, 2, "hinsetzen"], [Vector3(17.4, 0.5, -20.6), 180.0, 1.4, 2, "hinsetzen"],
		[Vector3(48.2, 0.58, -17.85), 0.0, 1.4, 2, "auf den nächsten Zug warten"], [Vector3(23.2, 0.42, 3.0), 12.0, 1.4, 2, "an den Tisch setzen"],
	]:
		var node := _turned(entry[0], entry[1])
		var places: Array[Node3D] = []
		for i in int(entry[3]):
			var seat := Node3D.new()
			seat.position = Vector3((i - (entry[3] - 1) / 2.0) * (entry[2] / entry[3]), -0.05, 0.05)
			node.add_child(seat)
			Kit.seats.append(seat)
			places.append(seat)
		var body := Kit.solid(node, Vector3(entry[2], 0.7, 0.8), Vector3(0, -0.1, -0.05))
		body.collision_layer = 2
		Kit.usable(body, func() -> String: return entry[4] if places.any(func(seat: Node3D) -> bool: return not game.taken(seat)) else "", func(by: Player) -> void:
			for seat in places:
				if not game.taken(seat):
					game.sit_on(seat, by)
					return)


func _hidden() -> void:
	for i in DWARVES.size():
		var body := Kit.solid(self, Vector3(0.5, 0.7, 0.5), DWARVES[i] + Vector3(0, 0.3, 0), Vector3(0, i * 77, 0))
		body.collision_layer = 2
		Props.one(body, &"zwerg", Vector3(0, -0.3, 0), Vector3.ZERO, 0.95)
		_dwarves.append(body)
		Kit.usable(body, func() -> String: return "Zwerg einsacken" if not found & 1 << i else "", func(_by: Player) -> void:
			found |= 1 << i
			Kit.pop(game, DWARVES[i] + Vector3(0, 0.5, 0), Color(1, 0.3, 0.2), 24, 3.5)
			Kit.noise(game, "ding", 2.0, 0.9 + i * 0.05, DWARVES[i])
			fun.did(&"zwerge"))


## ---- Laufend ----

## Tritt gegen Buden: Klos kippen, der Rest wackelt nur.
func shove(from: Vector3, ahead: Vector3) -> void:
	for i in LOOS.size():
		var gap := LOOS[i] - from
		if gap.length() < 2.6 and gap.normalized().dot(ahead) > 0.5:
			tip_over(i)
			return


func run(delta: float) -> void:
	_rocket_in -= delta
	spook = maxf(0.0, spook - delta)
	for i in cooked.size():
		if cooked[i] >= 0.0:
			cooked[i] += delta
			if cooked[i] > 60.0:
				cooked[i] = -1.0
	for i in tilt.size():
		if _hut_time[i] > 0.0:
			_hut_time[i] -= delta
			tilt[i] = minf(1.0, tilt[i] + delta * (1.0 + tilt[i] * 5.0)) if _hut_time[i] > 0.0 else tilt[i]
		elif tilt[i] > 0.0:
			tilt[i] = maxf(0.0, tilt[i] - delta * 0.7)
	_run_lukas(delta)
	_run_race(delta)
	_run_seesaw(delta)
	_run_band(delta)
	_run_photo(delta)
	_run_line(delta)
	for item: Item in game.items:  # die Burg wirft auch Krempel hoch
		var gap := item.position - CASTLE
		if not item.held and absf(gap.x) < 2.6 and absf(gap.z) < 2.6 and gap.y < 0.85 and item.linear_velocity.y < 0.5:
			item.linear_velocity.y = 5.5


func animate(delta: float) -> void:
	_time += delta
	_hilde.walk(delta)
	var smoky := false
	for i in cooked.size():
		var look := -9 if cooked[i] < 0.0 else clampi(int(cooked[i] / 2.5), 0, 9)
		smoky = smoky or cooked[i] > 14.0
		if look != _shown[i]:
			_shown[i] = look
			for child in _meats[i].get_children():
				child.queue_free()
			if look >= 0:
				Fun.sausage(_meats[i], look * 2.5)
	_grill_smoke.color = Color(0.2, 0.19, 0.19, 0.45) if smoky else Color(0.7, 0.68, 0.66, 0.16)
	for i in _huts.size():
		_huts[i].rotation.x = lerpf(_huts[i].rotation.x, tilt[i] * PI / 2.0, minf(delta * 14.0, 1.0))
		var who: Variant = _loo_spots[i]["who"]
		_huts[i].rotation.z = sin(_time * 26.0) * 0.012 * float(who != null and tilt[i] == 0.0)
	_show_lukas(delta)
	_show_race(delta)
	_show_seesaw(delta)
	_show_band(delta)
	_show_line(delta)
	_show_ghost(delta)
	_castle.scale = Vector3(1, 1.0 + 0.012 * sin(_time * 4.0), 1)
	for i in _dwarves.size():
		var gone := bool(found & 1 << i)
		if _dwarves[i].visible == gone:
			_dwarves[i].visible = not gone
			_dwarves[i].collision_layer = 0 if gone else 2
	if photos != _seen_photos:
		_seen_photos = photos
		_snap()


func write() -> Array:
	var loos := int(_loo_spots[0]["who"] != null) + 2 * int(_loo_spots[1]["who"] != null)
	return [PackedInt32Array([lukas[0], race[0], winner, seesaw[0], line[0], found, photos, loos, int(flash >= 0.0)] + Array(bets)),
		PackedFloat32Array([lukas[1], lukas[2], race[1], seesaw[1], line[1], spook] + Array(cooked) + Array(steps) + Array(tilt))]


func read(state: Array) -> void:
	var whole: PackedInt32Array = state[0]
	var part: PackedFloat32Array = state[1]
	lukas = [whole[0], part[0], part[1]]
	race = [whole[1], part[2]]
	winner = whole[2]
	seesaw = [whole[3], part[3]]
	line = [whole[4], part[4]]
	found = whole[5]
	photos = whole[6]
	for i in 2:
		_loo_spots[i]["who"] = self if whole[7] & 1 << i else null
	flash = 1.0 if whole[8] else -1.0
	bets = whole.slice(9, 13)
	spook = part[5]
	cooked = part.slice(6, 12)
	steps = part.slice(12, 16)
	tilt = part.slice(16, 18)
