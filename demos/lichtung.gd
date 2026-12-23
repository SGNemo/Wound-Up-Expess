class_name Clearing
extends Node3D
## Der erste Ort: ein vergessener Rummelplatz an einem Waldbahnhof.
## Hier steht alles, was fest ist. Womit man spielen kann, steckt in Fun.

const FIRE := Vector3(-30, 0, 6)
const PLAZA := Vector3(27.5, 0, 6)
const POND := Vector3(54, 0, 6)
const POND_SIZE := Vector2(7.2, 7.4)
const HOUSE := Vector3(51, 0, -20.6)

## Hier darf keine Bahn stehen: x, z, Halbmesser.
var blocks: Array[Vector3] = []
## Hier läuft man außen herum: x, z, Halbmesser.
var walls: Array[Vector3] = []
## Hier halten sich Leute auf: [Ort, Blick auf, Haltung]
var spots: Array[Array] = []
var glow: StandardMaterial3D
var fire_light: OmniLight3D
var flames: Array[CPUParticles3D] = []
var _beams: Array[Node3D] = []

var wood := Kit.skin("dielen", Color(0.62, 0.47, 0.4), 1.5)
var dark := Kit.skin("dielen", Color(0.34, 0.25, 0.23), 1.5)
var pale := Kit.skin("dielen", Color(0.95, 0.85, 0.7), 1.4)
var red := Kit.skin("dielen", Color(0.85, 0.28, 0.22), 1.4)
var teal := Kit.skin("dielen", Color(0.25, 0.55, 0.55), 1.4)
var iron := Kit.skin("rost", Color(0.42, 0.38, 0.4), 1.4, 0.6)
var black := Kit.paint(Color(0.04, 0.04, 0.05), 0.7)
var brass := Kit.paint(Color(0.85, 0.6, 0.25), 0.3, 0.8)
var pane := Kit.paint(Color(1.0, 0.72, 0.36), 0.4, 0.0, 1.9)
var cloths: Array[Material] = []

var _green_map: Image
var _tufts: Array[MultiMeshInstance3D] = []
var _tuft_spots: Array[PackedVector3Array] = []
var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _init(bulb_glow: StandardMaterial3D) -> void:
	glow = bulb_glow
	_rng.seed = 11
	for color: Color in [Color(0.8, 0.16, 0.14), Color(0.95, 0.88, 0.7), Color(0.15, 0.45, 0.55), Color(0.95, 0.65, 0.15), Color(0.4, 0.2, 0.5)]:
		cloths.append(Kit.cloth(color))


func _ready() -> void:
	for part: Callable in [_ground, _forest, _undergrowth, _station, _arch, _camp, _plaza, _pond, _border, _lot, _far_side, _fireflies]:
		var start := Time.get_ticks_msec()
		part.call()
		if "--zeiten" in OS.get_cmdline_user_args():
			print("%s %d ms" % [part.get_method(), Time.get_ticks_msec() - start])


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for i in _beams.size():
		_beams[i].rotation = Vector3(0.45 * sin(_time * 0.21 + i * 2.0), 0, 0.5 * sin(_time * 0.17 + i * 3.1))
	if fire_light != null:
		fire_light.light_energy = 3.2 + sin(_time * 11.0) * 0.35 + sin(_time * 23.0 + 1.0) * 0.3


func block(x: float, z: float, far: float) -> void:
	blocks.append(Vector3(x, z, far))


func wall(x: float, z: float, far: float) -> void:
	walls.append(Vector3(x, z, far))


func _pick(list: Array) -> Variant:
	return list[_rng.randi() % list.size()]


## ---- Boden, Wald, Unterholz ----

func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(136, 76)
	var look := ShaderMaterial.new()
	look.shader = load("res://modelle/boden.gdshader")
	look.set_shader_parameter(&"karte", load("res://modelle/boden.webp"))
	for part: String in ["laub", "weg", "wiese"]:
		look.set_shader_parameter(part, load("res://textures/%s_farbe.webp" % part))
		look.set_shader_parameter(part + "_n", load("res://textures/%s_normal.webp" % part))
	Kit.show(self, plane, Vector3(12, 0.012, 0), look).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_green_map = (load("res://modelle/boden.webp") as Texture2D).get_image()
	if _green_map.is_compressed():
		_green_map.decompress()


func ground_at(x: float, z: float) -> Color:
	var px := clampi(int((x + 56.0) / 136.0 * _green_map.get_width()), 0, _green_map.get_width() - 1)
	var pz := clampi(int((z + 38.0) / 76.0 * _green_map.get_height()), 0, _green_map.get_height() - 1)
	return _green_map.get_pixel(px, pz)


func _place(x: float, z: float, scale := 1.0, sink := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1, _rng.randf_range(0.9, 1.15), 1) * scale), Vector3(x, -sink, z))


func _forest() -> void:
	var near: Array = [[], [], []]
	var far: Array = [[], [], []]
	var taken := {}
	for i in 2000:
		var x := _rng.randf_range(-78, 100)
		var z := _rng.randf_range(-66, 62)
		if absf(z + 27.0) < 5.6 or (x > -44.5 and x < 65.5 and z > -30.0 and z < 21.0) or (x > -36.0 and x < 44.0 and z >= 20.0 and z < 36.0):
			continue
		var edge := maxf(maxf(-44.5 - x, x - 65.5), maxf(-33.0 - z, z - 21.0))
		var room := 2.4 if edge < 12.0 else 4.9
		var cell := Vector2i(int(floorf(x / room)), int(floorf(z / room)))
		var tight := false
		for k in 9:
			var other: Vector2 = taken.get(cell + Vector2i(k % 3 - 1, k / 3 - 1), Vector2.INF)
			tight = tight or other.distance_squared_to(Vector2(x, z)) < room * room
		if tight:
			continue
		taken[cell] = Vector2(x, z)
		var kind := _rng.randi() % 3
		(near if edge < 10.0 else far)[kind].append(_place(x, z, _rng.randf_range(0.8, 1.35), 0.1))
	# Einzelne Tannen auf dem Gelände, zwischen den Ecken
	for spot: Vector3 in [Vector3(-41, 0, -17), Vector3(-42, 0, -9), Vector3(-20, 0, 15.6), Vector3(-39.5, 2, 15), Vector3(8.5, 2, 15.8), Vector3(12, 0, 15.5), Vector3(47, 1, 15.5), Vector3(61.5, 0, 15), Vector3(63, 1, 2), Vector3(62.5, 0, -7), Vector3(60, 2, -13), Vector3(63, 1, -20), Vector3(45.5, 2, -13.5), Vector3(-43, 2, 1), Vector3(-19, 2, 17), Vector3(62, 2, 9)]:
		near[int(spot.y)].append(_place(spot.x, spot.z, _rng.randf_range(0.7, 1.0), 0.1))
		Kit.solid(self, Vector3(0.5, 5, 0.5), Vector3(spot.x, 2.5, spot.z))
		block(spot.x, spot.z, 1.6)
		wall(spot.x, spot.z, 0.8)
	for kind in 3:
		for ring: Array in [near[kind], far[kind]]:
			var list: Array[Transform3D] = []
			list.assign(ring)
			var shadow := is_same(ring, near[kind])
			Props.many(self, StringName("tanne%d" % kind), list, Props.green(), 0.0, shadow)
			Props.many(self, StringName("stamm%d" % kind), list, Props.look(), 0.0, false)


func _undergrowth() -> void:
	var tufts: Array = [[], [], [], [], [], [], [], []]
	var count := 0
	for i in 16000:
		var x := _rng.randf_range(-46, 67)
		var z := _rng.randf_range(-24.5, 24)
		var map := ground_at(x, z)
		if map.r > 0.25 or map.b > 0.3 or map.g < 0.25 + _rng.randf() * 0.5 or _inside(x, z):
			continue
		count += 1
		tufts[mini(3, int((x + 46.0) / 28.3)) * 2 + int(z > 0.0)].append(_place(x, z, _rng.randf_range(0.6, 1.25)))
		if count > 4200:
			break
	for i in tufts.size():
		if tufts[i].is_empty():
			continue
		for kind in 3:
			var list: Array[Transform3D] = []
			var points := PackedVector3Array()
			for j in range(kind, tufts[i].size(), 3):
				list.append(tufts[i][j])
				points.append(tufts[i][j].origin)
			_tufts.append(Props.many(self, StringName("gras%d" % (kind + i % 2)), list, Props.green(), 48.0, false))
			_tuft_spots.append(points)
	for part: Array in [[&"farn", 190, 1.3], [&"farn2", 120, 1.5], [&"strauch", 170, 2.4], [&"strauch2", 120, 2.4], [&"nessel", 160, 3.0], [&"kraut", 220, 2.0]]:
		var chunks: Array = [[], [], [], []]  # in Streifen, damit Fernes wegfällt
		var count_now := 0
		while count_now < part[1]:
			var x := _rng.randf_range(-54, 74)
			var z := _rng.randf_range(-40, 38)
			var inside := x > -40.0 and x < 61.0 and z > -30.0 and z < 15.0
			if absf(z + 27.0) < 3.4 or (x > -34.0 and x < 42.0 and z > 18.0) or ground_at(x, z).r > 0.2 or inside and (_rng.randf() < 0.86 or _inside(x, z)) or Vector2((x - POND.x) / POND_SIZE.x, (z - POND.z) / POND_SIZE.y).length() < 1.0:
				continue
			chunks[clampi(int((x + 54.0) / 32.0), 0, 3)].append(_place(x, z, part[2] * _rng.randf_range(0.7, 1.3)))
			count_now += 1
		for chunk: Array in chunks:
			var list: Array[Transform3D] = []
			list.assign(chunk)
			if not list.is_empty():
				Props.many(self, part[0], list, Props.green(), 52.0, false)
	var bunch := Props.Bunch.new(self)
	for i in 70:
		var x := _rng.randf_range(-50, 70)
		var z: float = _pick([_rng.randf_range(-40, -33), _rng.randf_range(16.5, 20.5)])
		if absf(x) < 6.0 and z > 0.0:
			continue
		bunch.put(_pick([&"stein", &"stein2", &"stein3", &"felsen", &"stumpf", &"stumpf2", &"ast", &"aeste", &"stamm", &"wurzel"]), Vector3(x, -0.05, z), _rng.randf() * 360.0, _rng.randf_range(0.7, 1.4))
	for spot: Array in [[&"stein3", Vector3(-41, 0, -13)], [&"felsen", Vector3(-39.6, 0, -11.4)], [&"stamm", Vector3(-38, 0.1, -18.6)], [&"stein", Vector3(61.4, 0, -3.6)], [&"stumpf2", Vector3(46.5, 0, -10.6)], [&"stumpf", Vector3(-20.4, 0, 13.4)], [&"stein2", Vector3(11, 0, 14.4)], [&"felsen", Vector3(62, 0, 12)]]:
		bunch.put(spot[0], spot[1], _rng.randf() * 360.0, 1.1, Vector3(1.4, 0.9, 1.2))
	bunch.done()
	# Pilze
	var mold := Mold.new(self)
	var stem := Kit.paint(Color(0.9, 0.85, 0.75), 0.9)
	var cap := Kit.paint(Color(0.75, 0.1, 0.07), 0.45)
	for i in 34:
		var middle: Vector3 = _pick([Vector3(-41, 0, -12), Vector3(46, 0, -12), Vector3(62, 0, -9), Vector3(-20, 0, 15), Vector3(12, 0, 14.8), Vector3(48, 0, 14.6), Vector3(-41, 0, 12)])
		var spot := middle + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-1.6, 1.6))
		var big := _rng.randf_range(0.6, 1.5)
		mold.tube(0.035 * big, 0.16 * big, spot + Vector3(0, 0.08 * big, 0), stem, Vector3.ZERO, 0.025 * big, 8)
		mold.ball(0.1 * big, spot + Vector3(0, 0.16 * big, 0), cap, Vector3(1, 0.6, 1), 8)
		for k in 4:
			mold.ball(0.016 * big, spot + Vector3(cos(k * 1.7) * 0.06, 0.205 - (k % 2) * 0.015, sin(k * 1.7) * 0.06) * Vector3(big, big, big), stem, Vector3.ONE, 8)
	mold.done(false)


func _inside(x: float, z: float) -> bool:
	return Vector2(x - FIRE.x, z - FIRE.z).length() < 5.5 or Vector2((x - PLAZA.x) / 14.5, (z - PLAZA.z) / 9.0).length() < 1.0 or absf(x - HOUSE.x) < 5.0 and absf(z - HOUSE.z) < 3.4 or z < -22.0 and x > -40.0


## Unter einer Bahn wächst kein Gras.
func mow(rings: Array[Vector3]) -> void:
	for i in _tufts.size():
		var crowd := _tufts[i].multimesh
		for j in _tuft_spots[i].size():
			var at := _tuft_spots[i][j]
			var gone := rings.any(func(ring: Vector3) -> bool: return Vector2(at.x - ring.x, at.z - ring.y).length_squared() < ring.z * ring.z)
			var place := crowd.get_instance_transform(j)
			var low := -5.0 if gone else 0.0
			if place.origin.y != low:
				place.origin.y = low
				crowd.set_instance_transform(j, place)


## ---- Bahnhof ----

func _station() -> void:
	var mold := Mold.new(self)
	var brick := Kit.skin("ziegel", Color(0.7, 0.5, 0.45), 2.0)
	var plaster := Kit.skin("putz", Color(0.8, 0.72, 0.58), 2.4)
	var tiles := Kit.skin("ziegel", Color(0.32, 0.2, 0.2), 1.1)
	mold.at(HOUSE)
	mold.box(Vector3(8.2, 1.1, 4.6), Vector3(0, 0.55, 0), brick)
	mold.box(Vector3(8.0, 2.3, 4.4), Vector3(0, 2.2, 0), plaster)
	for x: float in [-4.0, -1.4, 1.4, 4.0]:
		for z: float in [-2.2, 2.2]:
			mold.box(Vector3(0.18, 2.4, 0.14), Vector3(x, 2.25, z), dark)
	mold.box(Vector3(8.3, 0.18, 4.7), Vector3(0, 3.4, 0), dark)
	for side: float in [-1.0, 1.0]:
		mold.box(Vector3(9.4, 0.14, 3.5), Vector3(0, 4.3, side * 1.35), tiles, Vector3(side * 36.0, 0, 0))
		mold.sheet(PackedVector3Array([Vector3(side * 4.05, 3.4, -2.2), Vector3(side * 4.05, 3.4, 2.2), Vector3(side * 4.05, 5.0, 0)]), Kit.cloth(Color(0.6, 0.5, 0.4)))
		mold.box(Vector3(9.5, 0.2, 0.12), Vector3(0, 3.28, side * 2.78), dark)
	mold.tube(0.09, 9.4, Vector3(0, 5.33, 0), dark, Vector3(0, 0, 90))
	mold.box(Vector3(0.6, 1.6, 0.6), Vector3(2.6, 5.2, -0.7), brick)
	mold.box(Vector3(0.75, 0.14, 0.75), Vector3(2.6, 6.0, -0.7), dark)
	# Vorn: Tür, Schalter, Fenster
	for window: Vector3 in [Vector3(-2.7, 2.1, 2.23), Vector3(2.7, 2.1, 2.23), Vector3(-2.7, 2.1, -2.23), Vector3(0, 2.1, -2.23), Vector3(2.7, 2.1, -2.23)]:
		var out := signf(window.z)
		mold.box(Vector3(1.25, 1.25, 0.06), window, pane)
		mold.box(Vector3(0.07, 1.25, 0.09), window, dark)
		mold.box(Vector3(1.25, 0.07, 0.09), window, dark)
		mold.box(Vector3(1.55, 0.13, 0.3), window + Vector3(0, -0.7, out * 0.08), pale)
		mold.box(Vector3(1.5, 0.13, 0.12), window + Vector3(0, 0.7, 0), dark)
		for side: float in [-1.0, 1.0]:
			mold.box(Vector3(0.5, 1.3, 0.06), window + Vector3(side * 0.95, 0, out * 0.03), teal)
			for i in 6:
				mold.box(Vector3(0.42, 0.05, 0.05), window + Vector3(side * 0.95, -0.5 + i * 0.2, out * 0.07), dark, Vector3(25, 0, 0))
	mold.box(Vector3(1.1, 2.15, 0.1), Vector3(0, 1.1, 2.27), red)
	mold.box(Vector3(0.7, 0.7, 0.12), Vector3(0, 1.6, 2.28), pane)
	mold.ball(0.05, Vector3(0.42, 1.05, 2.36), brass)
	for i in 3:
		mold.box(Vector3(1.6, 0.12, 0.35), Vector3(0, 0.06, 2.5 + i * 0.3), pale)
	# Vordach mit Pfosten
	mold.box(Vector3(9.4, 0.1, 2.3), Vector3(0, 3.0, 3.35), tiles, Vector3(10, 0, 0))
	for x: float in [-4.2, -1.4, 1.4, 4.2]:
		mold.box(Vector3(0.16, 2.8, 0.16), Vector3(x, 1.4, 4.25), dark)
		mold.box(Vector3(0.08, 0.8, 0.08), Vector3(x + 0.28, 2.55, 4.25), dark, Vector3(0, 0, -42))
		mold.box(Vector3(0.08, 0.8, 0.08), Vector3(x - 0.28, 2.55, 4.25), dark, Vector3(0, 0, 42))
	mold.box(Vector3(9.2, 0.08, 3.4), Vector3(0, 0.04, 3.4), pale)
	mold.bulbs(Vector3(-4.6, 2.7, 4.5), Vector3(4.6, 2.7, 4.5), black, glow, 0.25, 0.7)
	# Uhr
	mold.tube(0.5, 0.12, Vector3(0, 3.95, 2.62), dark, Vector3(90, 0, 0), -1.0, 24)
	mold.tube(0.43, 0.13, Vector3(0, 3.95, 2.63), Kit.paint(Color(1.0, 0.93, 0.75), 0.5, 0.0, 1.2), Vector3(90, 0, 0), -1.0, 24)
	mold.box(Vector3(0.05, 0.3, 0.02), Vector3(-0.08, 4.05, 2.72), black, Vector3(0, 0, 30))
	mold.box(Vector3(0.04, 0.38, 0.02), Vector3(0, 4.13, 2.72), black)
	# Wasserturm hinter dem Gleis
	mold.at(Vector3(46, 0, -33.6))
	for i in 6:
		var angle := i * TAU / 6.0
		mold.rod(Vector3(cos(angle) * 1.9, 0, sin(angle) * 1.9), Vector3(cos(angle) * 1.4, 5.2, sin(angle) * 1.4), 0.13, dark)
		mold.rod(Vector3(cos(angle) * 1.8, 1.0, sin(angle) * 1.8), Vector3(cos(angle + 1.05) * 1.45, 4.6, sin(angle + 1.05) * 1.45), 0.05, iron)
	mold.tube(2.1, 0.18, Vector3(0, 5.25, 0), dark, Vector3.ZERO, -1.0, 20)
	mold.tube(1.8, 2.7, Vector3(0, 6.7, 0), wood, Vector3.ZERO, 1.7, 20)
	for y: float in [5.7, 6.7, 7.7]:
		mold.tube(1.84, 0.1, Vector3(0, y, 0), iron, Vector3.ZERO, -1.0, 20)
	mold.tube(2.1, 1.0, Vector3(0, 8.5, 0), tiles, Vector3.ZERO, 0.1, 20)
	mold.rod(Vector3(-1.4, 5.6, 1.2), Vector3(-3.2, 4.4, 3.4), 0.16, iron, 10)
	# Signal
	mold.at(Vector3(43.5, 0, -24.4))
	mold.tube(0.09, 5.4, Vector3(0, 2.7, 0), iron)
	mold.box(Vector3(1.5, 0.28, 0.06), Vector3(-0.75, 4.9, 0.12), red, Vector3(0, 0, -38))
	mold.ball(0.13, Vector3(0.05, 4.6, 0.16), Kit.paint(Color(0.2, 1.0, 0.4), 0.3, 0.0, 5.0))
	mold.done()
	var body := Node3D.new()
	add_child(body)
	Kit.solid(body, Vector3(8.2, 4, 4.6), HOUSE + Vector3(0, 2, 0))
	for x: float in [-4.2, -1.4, 1.4, 4.2]:
		Kit.solid(body, Vector3(0.2, 3, 0.2), HOUSE + Vector3(x, 1.5, 4.25))
	Kit.sign(self, "WALDLICHTUNG", HOUSE + Vector3(0, 3.2, 4.62), 0.5, Color(1.0, 0.86, 0.6), Vector3.ZERO, 1.2)
	Kit.lamp(self, HOUSE + Vector3(-2.6, 2.5, 3.6), Color(1.0, 0.72, 0.42), 2.0, 7.0)
	Kit.lamp(self, HOUSE + Vector3(2.6, 2.5, 3.6), Color(1.0, 0.72, 0.42), 2.0, 7.0)
	var bunch := Props.Bunch.new(self, HOUSE)
	bunch.put(&"bank", Vector3(-2.8, 0.08, 2.75), 0, 1.2, Vector3(1.4, 0.9, 0.5))
	bunch.put(&"koffer", Vector3(-1.75, 0.08, 2.9), 20, 1.1).put(&"koffer2", Vector3(-1.5, 0.08, 3.3), -35, 1.0).put(&"koffer2", Vector3(3.6, 0.08, 2.7), 80, 1.0)
	bunch.put(&"sackkarre", Vector3(4.5, 0.05, 3.2), -110, 1.0).put(&"kiste", Vector3(5.3, 0, 1.6), 15, 1.0, Vector3(0.7, 0.5, 1.2)).put(&"kiste", Vector3(5.35, 0.46, 1.5), -8, 0.95).put(&"soldatenkiste", Vector3(5.6, 0, -0.2), 80, 1.1, Vector3(0.6, 0.4, 1.0))
	bunch.put(&"fass", Vector3(-4.8, 0, 1.2), 0, 1.0, Vector3(0.7, 0.9, 0.7)).put(&"fass2", Vector3(-4.75, 0, 0.35), 90, 1.0, Vector3(0.7, 0.9, 0.7)).put(&"eimer", Vector3(-4.7, 0.92, 1.1), 0, 1.0)
	bunch.put(&"blumenkasten", Vector3(-2.7, 1.42, 2.42), 0, 1.2).put(&"blumenkasten", Vector3(2.7, 1.42, 2.42), 0, 1.2).put(&"tafel", Vector3(1.5, 0.08, 4.8), 12, 1.0, Vector3(0.7, 1.3, 0.5))
	bunch.put(&"strassenlampe", Vector3(-6.5, 0, 5.6), 0, 1.0, Vector3(0.4, 3.8, 0.4))
	bunch.done()
	Kit.lamp(self, HOUSE + Vector3(-6.5, 3.4, 5.6), Color(1.0, 0.8, 0.5), 3.0, 9.0)
	block(HOUSE.x, HOUSE.z, 7.5)
	wall(HOUSE.x, HOUSE.z, 5.5)
	spots.append([HOUSE + Vector3(-2.8, 0.55, 2.8), Vector3(48, 0, 0), &"sitzt"])
	# Bahnsteig entlang des Zuges
	var walk := Props.Bunch.new(self)
	for i in 8:
		var x := 41.0 - i * 11.0
		walk.put(&"strassenlampe", Vector3(x, 0, -20.7), 90, 0.95, Vector3(0.35, 3.6, 0.35))
		block(x, -20.7, 0.5)
		if i % 2 == 0:
			Kit.lamp(self, Vector3(x, 3.2, -20.7), Color(1.0, 0.78, 0.48), 2.4, 9.0)
		else:
			Kit.ball(self, 0.11, Vector3(x, 3.1, -20.7), Kit.paint(Color(1.0, 0.8, 0.5), 0.4, 0.0, 4.0))
	walk.put(&"bank", Vector3(33.4, 0, -20.6), 180, 1.2, Vector3(1.4, 0.9, 0.5)).put(&"bank", Vector3(17.4, 0, -20.6), 180, 1.2, Vector3(1.4, 0.9, 0.5)).put(&"tonne2", Vector3(15.9, 0, -20.7), 0, 1.0, Vector3(0.6, 0.9, 0.6)).put(&"tonne", Vector3(35.0, 0, -20.7), 40, 1.0, Vector3(0.6, 0.9, 0.6))
	walk.put(&"koffer", Vector3(32.2, 0, -20.4), 100, 1.0).put(&"kiste", Vector3(37.4, 0, -20.6), 90, 1.0, Vector3(1.2, 0.5, 0.6)).put(&"muellsack", Vector3(15.2, 0, -20.5), 30, 1.1)
	walk.put(&"fass", Vector3(21.0, 0, -24.4), 0, 0.9).put(&"soldatenkiste_offen", Vector3(17.7, 0, -24.4), 10, 1.0, Vector3(0.9, 0.35, 0.5)).put(&"stromer", Vector3(26.2, 0, -24.3), 12, 1.1, Vector3(0.9, 0.6, 0.7)).put(&"kanister", Vector3(27.1, 0, -24.35), 60, 1.0).put(&"kanister", Vector3(27.4, 0, -24.1), 10, 1.0)
	walk.put(&"leiter", Vector3(40.4, 0, -23.6), 30, 1.3).put(&"reifen", Vector3(39.2, 0.08, -23.8), 0, 1.0, Vector3.ZERO, Vector3(90, 0, 0)).put(&"reifen", Vector3(39.25, 0.24, -23.75), 40, 1.0, Vector3.ZERO, Vector3(90, 0, 0))
	walk.done()
	spots.append([Vector3(33.6, 0.5, -20.6), Vector3(33, 0, -30), &"sitzt"])


## Altes Tor zwischen Zug und Platz, das erste, was man sieht.
func _arch() -> void:
	var mold := Mold.new(self)
	mold.at(Vector3(24, 0, -12.4))
	for side: float in [-1.0, 1.0]:
		mold.box(Vector3(0.7, 0.5, 0.7), Vector3(side * 3.1, 0.25, 0), Kit.skin("ziegel", Color(0.6, 0.45, 0.42), 1.4))
		mold.box(Vector3(0.36, 4.4, 0.36), Vector3(side * 3.1, 2.4, 0), wood)
		for i in 5:
			mold.box(Vector3(0.42, 0.34, 0.42), Vector3(side * 3.1, 0.9 + i * 0.8, 0), red if i % 2 == 0 else pale)
		mold.rod(Vector3(side * 3.1, 3.4, 0), Vector3(side * 4.9, 0, 0), 0.05, black)
		mold.box(Vector3(1.0, 0.24, 0.2), Vector3(side * 2.75, 4.0, 0), dark, Vector3(0, 0, side * -40))
	for i in 13:
		var share := (i - 6) / 6.0
		mold.box(Vector3(0.62, 1.25, 0.16), Vector3(share * 3.55, 5.15 - share * share * 0.75, 0), red if i % 2 == 0 else Kit.skin("dielen", Color(0.45, 0.13, 0.2), 1.4), Vector3(0, 0, -share * 13.0))
		for y: float in [0.68, -0.68]:
			if (i * 7 + int(y * 3.0)) % 5 != 0:
				mold.ball(0.09, Vector3(share * 3.6, 5.15 - share * share * 0.75 + y, 0.0), glow, Vector3.ONE, 8)
	mold.flags(Vector3(-3.1, 3.8, 0.1), Vector3(-7.4, 3.4, -4.4), black, cloths, 0.6)
	mold.flags(Vector3(3.1, 3.8, 0.1), Vector3(8.6, 3.4, -4.4), black, cloths, 0.6)
	mold.done()
	_promenade()
	for side: float in [1.0, -1.0]:
		var label := Kit.sign(self, "RUMMELPLATZ", Vector3(24, 5.02, -12.4 + side * 0.12), 0.78, Color(1.0, 0.86, 0.55), Vector3(0, 0 if side > 0.0 else 180, 0), 1.3)
		label.outline_size = 22
	Kit.lamp(self, Vector3(24, 4.0, -13.6), Color(1.0, 0.7, 0.4), 2.2, 8.0)
	Kit.lamp(self, Vector3(24, 4.0, -11.2), Color(1.0, 0.7, 0.4), 2.2, 8.0)
	for side: float in [-1.0, 1.0]:
		Kit.solid(self, Vector3(0.6, 5, 0.6), Vector3(24 + side * 3.1, 2.5, -12.4))
		block(24 + side * 3.1, -12.4, 0.6)
	var bunch := Props.Bunch.new(self, Vector3(24, 0, -12.4))
	bunch.put(&"loewe", Vector3(-3.1, 2.1, 0.24), 0, 1.3).put(&"loewe", Vector3(3.1, 2.1, 0.24), 0, 1.3).put(&"loewe", Vector3(-3.1, 2.1, -0.24), 180, 1.3).put(&"loewe", Vector3(3.1, 2.1, -0.24), 180, 1.3)
	bunch.put(&"fass2", Vector3(3.95, 0, 0.3), 0, 0.9, Vector3(0.6, 0.8, 0.6)).put(&"stein3", Vector3(-4.2, -0.1, 0.4), 40, 0.5).put(&"tafel", Vector3(-1.9, 0, 1.7), 24, 1.05, Vector3(0.6, 1.2, 0.4))
	bunch.done()


## Allee vom Eingang zum Festplatz: Masten mit Bannern, Lichterketten darüber, Laternen am Boden.
func _promenade() -> void:
	var mold := Mold.new(self)
	var banner: Array = [Kit.cloth(Color(0.62, 0.08, 0.14)), Kit.cloth(Color(0.12, 0.2, 0.45))]
	var last: Array[Vector3] = [Vector3(20.9, 3.9, -12.3), Vector3(27.1, 3.9, -12.3)]
	for row in 3:
		var z := -9.4 + row * 3.4
		var tops: Array[Vector3] = [Vector3(21.3, 4.5, z), Vector3(26.7, 4.5, z)]
		for k in 2:
			var foot := Vector3(tops[k].x, 0, z)
			var out := -1.0 if k == 0 else 1.0
			for i in 9:
				mold.tube(0.07, 0.5, foot + Vector3(0, 0.25 + i * 0.5, 0), red if i % 2 == 0 else pale, Vector3.ZERO, -1.0, 10)
			mold.ball(0.13, foot + Vector3(0, 4.62, 0), brass)
			mold.rod(foot + Vector3(0, 3.9, 0), foot + Vector3(-out * 0.85, 3.9, 0), 0.03, brass)
			# Banner mit Stern, unten spitz
			var edge := foot + Vector3(-out * 0.1, 3.88, 0)
			var wide := Vector3(-out * 0.7, 0, 0)
			mold.sheet(PackedVector3Array([edge, edge + wide, edge + wide - Vector3(0, 1.75, 0), edge + wide * 0.5 - Vector3(0, 2.15, 0), edge - Vector3(0, 1.75, 0)]), banner[(row + k) % 2])
			for face: float in [-1.0, 1.0]:
				mold.tube(0.2, 0.015, edge + wide * 0.5 + Vector3(0, -0.75, face * 0.015), brass, Vector3(90, 0, 0), -1.0, 5)
				mold.box(Vector3(0.7, 0.05, 0.01), edge + wide * 0.5 + Vector3(0, -0.2, face * 0.01), brass)
				mold.box(Vector3(0.7, 0.05, 0.01), edge + wide * 0.5 + Vector3(0, -1.5, face * 0.01), brass)
			mold.bulbs(last[k], tops[k], black, glow, 0.5, 0.5)
			# Laterne am Weg
			var low := foot + Vector3(-out * 0.45, 0, 1.6)
			mold.box(Vector3(0.24, 0.06, 0.24), low + Vector3(0, 0.03, 0), black)
			mold.box(Vector3(0.16, 0.26, 0.16), low + Vector3(0, 0.2, 0), glow)
			mold.tube(0.2, 0.14, low + Vector3(0, 0.4, 0), black, Vector3(0, 45, 0), 0.03, 4)
			for x: float in [-0.09, 0.09]:
				for depth: float in [-0.09, 0.09]:
					mold.rod(low + Vector3(x, 0.05, depth), low + Vector3(x, 0.35, depth), 0.012, black, 4)
			Kit.solid(self, Vector3(0.2, 4, 0.2), foot + Vector3(0, 2, 0))
			block(foot.x, foot.z, 0.2)
			wall(foot.x, foot.z, 0.35)
		mold.bulbs(tops[0], tops[1], black, glow, 0.7, 0.5)
		if row > 0:
			mold.flags(tops[0] - Vector3(0, 0.1, 3.4), tops[1] - Vector3(0, 0.1, 0), black, cloths, 0.5)
		Kit.lamp(self, Vector3(24, 3.6, z), Color(1.0, 0.72, 0.42), 2.0, 7.0)
		last = tops
	mold.done()


## ---- Lager der Schausteller ----

func _camp() -> void:
	var bunch := Props.Bunch.new(self, FIRE)
	bunch.put(&"feuerstelle", Vector3.ZERO, 0, 1.25, Vector3(1.5, 0.45, 1.5))
	bunch.put(&"sofa", Vector3(-3.4, 0, 0.8), 98, 1.0, Vector3(1.9, 0.5, 0.8)).put(&"stuhl", Vector3(-1.4, 0, 3.1), 160, 1.0).put(&"stuhl", Vector3(-2.7, 0, 2.7), 130, 1.0).put(&"stuhl", Vector3(3.0, 0.32, 2.5), 60, 1.0, Vector3.ZERO, Vector3(0, 0, 90))
	bunch.put(&"stamm", Vector3(0.8, 0.12, -3.0), 8, 0.95, Vector3(2.8, 0.4, 0.4)).put(&"stumpf", Vector3(3.2, -0.05, -1.4), 0, 0.7)
	bunch.put(&"ukulele", Vector3(-3.6, 0.52, -0.3), 90, 1.4, Vector3.ZERO, Vector3(-60, 0, 0)).put(&"kiste", Vector3(-4.0, 0, 2.5), 60, 1.0, Vector3(0.9, 0.5, 0.9)).put(&"dose", Vector3(-4.0, 0.46, 2.4), 0, 1.0).put(&"dose", Vector3(-3.85, 0.46, 2.7), 40, 1.0)
	bunch.put(&"axt", Vector3(4.05, 0.62, 1.1), 0, 1.3, Vector3.ZERO, Vector3(0, 0, 150)).put(&"stumpf2", Vector3(4.2, 0, 1.2), 30, 0.75)
	bunch.put(&"fernseher", Vector3(-6.7, 0.92, 3.2), 120, 1.1).put(&"fass", Vector3(-6.7, 0, 3.2), 0, 1.0, Vector3(0.7, 0.9, 0.7)).put(&"ofen", Vector3(3.4, 0, 7.6), 0, 1.0, Vector3(0.6, 0.9, 0.6))
	bunch.put(&"gasflasche", Vector3(-8.6, 0, -3.3), 0, 1.0, Vector3(0.4, 0.6, 0.4)).put(&"gasflasche", Vector3(-8.2, 0, -3.0), 50, 1.0).put(&"kanister", Vector3(-5.7, 0, -4.2), 30, 1.0).put(&"eimer", Vector3(-5.2, 0, -4.4), 0, 1.0).put(&"tisch", Vector3(-3.6, 0, -4.6), 5, 1.1, Vector3(1.2, 0.8, 0.7)).put(&"pfanne", Vector3(-3.4, 0.88, -4.6), 70, 1.2).put(&"torte", Vector3(-3.95, 0.88, -4.5), 0, 1.2).put(&"hocker", Vector3(-3.5, 0, -3.6), 0, 1.0)
	bunch.put(&"auto", Vector3(-1.2, 0, -9.6), 78, 1.0, Vector3(1.8, 1.4, 4.4)).put(&"reifen", Vector3(1.9, 0.3, -9.0), 70, 1.0, Vector3.ZERO, Vector3(14, 0, 0)).put(&"reifen", Vector3(2.6, 0.08, -9.8), 0, 1.0, Vector3.ZERO, Vector3(90, 0, 0))
	bunch.put(&"muellsack", Vector3(-9.9, 0, 4.9), 0, 1.2).put(&"muellsack", Vector3(-9.6, 0, 5.6), 100, 1.0).put(&"karton", Vector3(-9.3, 0, 4.2), 30, 1.2).put(&"stiefel", Vector3(-4.6, 0, 6.9), 30, 1.0).put(&"stiefel", Vector3(-4.35, 0, 7.05), 190, 1.0).put(&"katze", Vector3(-7.9, 2.86, -4.8), 30, 1.3).put(&"bueste", Vector3(4.35, 0, 5.5), -70, 1.4, Vector3(0.4, 0.7, 0.4))
	bunch.done()
	for i in 4:
		var angle := i * 2.39
		spots.append([FIRE + Vector3(cos(angle), 0, sin(angle)) * 2.5, FIRE, &"steht"])
	spots.append([FIRE + Vector3(-3.2, 0.42, 0.3), FIRE, &"sitzt"])
	spots.append([FIRE + Vector3(-3.3, 0.42, 1.3), FIRE, &"sitzt"])
	spots.append([FIRE + Vector3(0.2, 0.32, -2.95), FIRE, &"sitzt"])
	spots.append([FIRE + Vector3(1.4, 0.32, -2.9), FIRE, &"sitzt"])
	# Feuer
	var logs := Mold.new(self)
	logs.at(FIRE)
	for i in 6:
		var angle := i * TAU / 6.0
		logs.rod(Vector3(cos(angle) * 0.55, 0.12, sin(angle) * 0.55), Vector3(-cos(angle) * 0.08, 0.6, -sin(angle) * 0.08), 0.07, dark, 8)
	logs.ball(0.36, Vector3(0, 0.18, 0), Kit.paint(Color(1.0, 0.32, 0.06), 0.8, 0.0, 3.0), Vector3(1, 0.4, 1))
	logs.done()
	flame(FIRE + Vector3(0, 0.3, 0), 0.4, 42)
	fire_light = Kit.lamp(self, FIRE + Vector3(0, 1.3, 0), Color(1.0, 0.5, 0.2), 3.4, 13.0, true)
	_caravan(Vector3(-38.0, 0, -1.6), 68, Color(0.85, 0.78, 0.6), Color(0.65, 0.2, 0.16), true)
	_caravan(Vector3(-37.4, 0, 12.4), 118, Color(0.45, 0.62, 0.6), Color(0.92, 0.85, 0.68), true)
	_caravan(Vector3(-26.2, 0, 14.0), 188, Color(0.75, 0.45, 0.2), Color(0.25, 0.2, 0.32), false)
	block(FIRE.x, FIRE.z, 7.5)
	wall(FIRE.x, FIRE.z, 1.4)
	wall(FIRE.x - 3.4, FIRE.z + 0.8, 1.2)
	block(-38, -1.6, 4.2)
	wall(-38, -1.6, 3.2)
	block(-37.4, 12.4, 4.2)
	wall(-37.4, 12.4, 3.2)
	block(-26.2, 14, 4.2)
	wall(-26.2, 14, 3.2)
	block(-31.4, -3.8, 2.8)
	wall(-31.4, -3.8, 1.7999999999999998)
	# Wäscheleine
	var mold := Mold.new(self)
	for spot: Vector3 in [Vector3(-34.4, 0, 10.2), Vector3(-28.8, 0, 11.4)]:
		mold.tube(0.05, 2.3, spot + Vector3(0, 1.15, 0), wood)
	mold.rod(Vector3(-34.4, 2.2, 10.2), Vector3(-28.8, 2.2, 11.4), 0.012, black, 4)
	for i in 7:
		var spot := Vector3(-34.4, 2.2, 10.2).lerp(Vector3(-28.8, 2.2, 11.4), 0.1 + i * 0.13)
		var ahead := Vector3(5.6, 0, 1.2).normalized() * (0.28 if i % 3 != 0 else 0.36)
		var low := Vector3(0, -0.62 - 0.16 * (i % 2), 0.03)
		mold.sheet(PackedVector3Array([spot - ahead, spot + ahead, spot + ahead * 0.9 + low, spot - ahead * 1.05 + low]), cloths[(i * 3 + 1) % 5])
	for i in 4:
		var angle := 0.5 + i * 1.6
		var post := FIRE + Vector3(cos(angle) * 6.4, 0, sin(angle) * 6.0)
		mold.tube(0.06, 3.3, post + Vector3(0, 1.65, 0), wood)
		var next := FIRE + Vector3(cos(angle + 1.6) * 6.4, 0, sin(angle + 1.6) * 6.0)
		if i < 3:
			mold.bulbs(post + Vector3(0, 3.25, 0), next + Vector3(0, 3.25, 0), black, glow, 0.7, 0.8)
	mold.done()


func flame(at: Vector3, wide: float, amount: int) -> CPUParticles3D:
	var fire := CPUParticles3D.new()
	fire.position = at
	fire.amount = amount
	fire.lifetime = 0.75
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = wide * 0.7
	fire.direction = Vector3.UP
	fire.spread = 8
	fire.gravity = Vector3(0, 2.6, 0)
	fire.initial_velocity_min = 0.7
	fire.initial_velocity_max = 1.7
	fire.scale_amount_min = 0.7
	fire.scale_amount_max = 1.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.6))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.05))
	fire.scale_amount_curve = shrink
	var colors := Gradient.new()
	colors.set_color(0, Color(1.0, 0.85, 0.4, 0.9))
	colors.add_point(0.4, Color(1.0, 0.42, 0.08, 0.8))
	colors.set_color(colors.get_point_count() - 1, Color(0.5, 0.05, 0.02, 0.0))
	fire.color_ramp = colors
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide * 1.5
	fire.mesh = quad
	fire.material_override = Kit.puff(true)
	add_child(fire)
	flames.append(fire)
	return fire


func _caravan(at: Vector3, turn: float, color: Color, stripe: Color, lit: bool) -> void:
	var mold := Mold.new(self)
	mold.at(at, turn)
	var tin := Kit.skin("stahl", color * 2.4, 1.6, 0.0)
	var band := Kit.skin("stahl", stripe * 2.0, 1.6, 0.0)
	mold.box(Vector3(4.6, 1.5, 2.2), Vector3(0, 1.4, 0), tin)
	mold.box(Vector3(4.62, 0.36, 2.23), Vector3(0, 1.0, 0), band)
	mold.box(Vector3(4.2, 0.42, 2.0), Vector3(0, 2.25, 0), tin)
	mold.tube(0.42, 2.2, Vector3(2.2, 1.98, 0), tin, Vector3(90, 0, 0), -1.0, 16)
	mold.tube(0.42, 2.2, Vector3(-2.2, 1.98, 0), tin, Vector3(90, 0, 0), -1.0, 16)
	mold.box(Vector3(0.7, 0.16, 0.7), Vector3(0.6, 2.52, 0), band)
	for z: float in [-1.0, 1.0]:
		mold.tube(0.36, 0.2, Vector3(0.1, 0.42, z), black, Vector3(90, 0, 0), -1.0, 16)
		mold.tube(0.16, 0.22, Vector3(0.1, 0.42, z), iron, Vector3(90, 0, 0))
	mold.rod(Vector3(2.3, 0.6, 0.6), Vector3(3.5, 0.5, 0), 0.05, iron)
	mold.rod(Vector3(2.3, 0.6, -0.6), Vector3(3.5, 0.5, 0), 0.05, iron)
	mold.rod(Vector3(3.4, 0.5, 0), Vector3(3.4, 0, 0), 0.04, iron)
	var shine: Material = pane if lit else Kit.paint(Color(0.05, 0.07, 0.1), 0.1, 0.3)
	for x: float in [-1.5, 1.5]:
		mold.box(Vector3(1.0, 0.7, 0.05), Vector3(x, 1.75, 1.11), shine)
		mold.box(Vector3(1.12, 0.07, 0.09), Vector3(x, 2.12, 1.12), dark)
		mold.box(Vector3(1.12, 0.07, 0.12), Vector3(x, 1.38, 1.12), dark)
		mold.sheet(PackedVector3Array([Vector3(x - 0.48, 2.08, 1.145), Vector3(x - 0.05, 2.08, 1.145), Vector3(x - 0.4, 1.42, 1.145), Vector3(x - 0.48, 1.42, 1.145)]), cloths[0])
		mold.sheet(PackedVector3Array([Vector3(x + 0.48, 2.08, 1.145), Vector3(x + 0.05, 2.08, 1.145), Vector3(x + 0.4, 1.42, 1.145), Vector3(x + 0.48, 1.42, 1.145)]), cloths[0])
	mold.box(Vector3(0.75, 1.55, 0.06), Vector3(0, 1.45, 1.11), band)
	mold.ball(0.04, Vector3(0.28, 1.4, 1.17), brass)
	for i in 2:
		mold.box(Vector3(0.8, 0.1, 0.32), Vector3(0, 0.18 + i * 0.2, 1.62 - i * 0.3), pale)
	# Markise
	for i in 7:
		mold.sheet(PackedVector3Array([Vector3(-1.75 + i * 0.5, 2.4, 1.1), Vector3(-1.25 + i * 0.5, 2.4, 1.1), Vector3(-1.25 + i * 0.5, 2.1, 2.7), Vector3(-1.75 + i * 0.5, 2.1, 2.7)]), cloths[i % 2])
	for x: float in [-1.7, 1.7]:
		mold.tube(0.03, 2.1, Vector3(x, 1.05, 2.68), iron)
	mold.done()
	var body := Kit.solid(self, Vector3(4.7, 2.6, 2.3), at + Vector3(0, 1.3, 0), Vector3(0, turn, 0))
	if lit:
		Kit.lamp(body, Vector3(0, 0.75, 1.9), Color(1.0, 0.7, 0.4), 1.6, 5.0)


## ---- Festplatz ----

const RING: Array[Vector3] = [Vector3(16, 0, 0), Vector3(22, 0, -2.6), Vector3(33, 0, -2.6), Vector3(39.6, 0, 0.6), Vector3(41.6, 0, 7.5), Vector3(35, 0, 14.6), Vector3(20.5, 0, 14.6), Vector3(14.6, 0, 7.6)]

func _plaza() -> void:
	var mold := Mold.new(self)
	# Lichtermast mit Dach aus Lichterketten
	mold.tube(0.16, 8.4, PLAZA + Vector3(0, 4.2, 0), wood, Vector3.ZERO, 0.11)
	for i in 9:
		mold.tube(0.17, 0.34, PLAZA + Vector3(0, 0.8 + i * 0.75, 0), red if i % 2 == 0 else pale, Vector3.ZERO, 0.165)
	mold.tube(0.5, 0.1, PLAZA + Vector3(0, 8.2, 0), iron, Vector3.ZERO, -1.0, 16)
	mold.ball(0.34, PLAZA + Vector3(0, 8.75, 0), Kit.paint(Color(1.0, 0.8, 0.45), 0.4, 0.0, 5.0))
	for i in 5:
		var angle := i * TAU / 5.0
		mold.rod(PLAZA + Vector3(0, 8.75, 0), PLAZA + Vector3(sin(angle) * 0.75, 8.75 + cos(angle) * 0.75, 0), 0.05, brass)
	for i in RING.size():
		var post := RING[i]
		mold.tube(0.075, 4.1, post + Vector3(0, 2.05, 0), wood)
		mold.tube(0.09, 0.3, post + Vector3(0, 1.1, 0), red)
		mold.bulbs(PLAZA + Vector3(0, 8.1, 0), post + Vector3(0, 4.0, 0), black, glow, 1.1, 0.85)
		mold.flags(post + Vector3(0, 3.9, 0), RING[(i + 1) % RING.size()] + Vector3(0, 3.9, 0), black, cloths, 0.55)
		Kit.solid(self, Vector3(0.2, 4, 0.2), post + Vector3(0, 2, 0))
	mold.done()
	Kit.solid(self, Vector3(0.4, 8, 0.4), PLAZA + Vector3(0, 4, 0))
	Kit.lamp(self, PLAZA + Vector3(0, 6.4, 0), Color(1.0, 0.74, 0.44), 5.5, 17.0, true)
	for spot: Vector3 in [Vector3(18, 3.6, 5), Vector3(37, 3.6, 5), Vector3(27, 3.6, -1.4), Vector3(27, 3.4, 11)]:
		Kit.lamp(self, spot, Color(1.0, 0.7, 0.42), 2.2, 9.0)
	for side: float in [-1.0, 1.0]:  # Suchscheinwerfer, von überall zu sehen
		var beam := Node3D.new()
		add_child(beam)
		beam.position = PLAZA + Vector3(side * 9.0, 0.3, 8.6)
		Kit.tube(beam, 0.45, 0.5, Vector3(0, 0.2, 0), iron, Vector3.ZERO, 0.55)
		var ray := Kit.tube(beam, 0.4, 60.0, Vector3(0, 30.4, 0), _ray(), Vector3.ZERO, 3.4)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(ray.mesh as CylinderMesh).cap_top = false
		(ray.mesh as CylinderMesh).cap_bottom = false
		_beams.append(beam)
	var bunch := Props.Bunch.new(self)
	var tables: Array[Vector3] = [Vector3(23.2, 0, 3.0), Vector3(23.4, 0, 8.6), Vector3(31.6, 0, 8.8)]
	for i in tables.size():
		var turn: float = [12.0, -20.0, 8.0][i]
		bunch.put(&"picknick", tables[i], turn, 0.85, Vector3(1.0, 0.65, 2.4))
		var turned := Basis(Vector3.UP, deg_to_rad(turn))
		for seat: Vector3 in [Vector3(-0.72, 0.4, -0.6), Vector3(-0.72, 0.4, 0.55), Vector3(0.72, 0.4, 0.1)]:
			var place := tables[i] + turned * seat
			spots.append([place, tables[i] + turned * (seat * Vector3(0, 0, 1)), &"sitzt"])
		bunch.put(&"dose", tables[i] + turned * Vector3(0.2, 0.64, 0.7), 20 * i, 0.8).put(&"broetchen", tables[i] + turned * Vector3(-0.2, 0.64, 0.2), 0, 1.1)
	bunch.put(&"torte", tables[0] + Vector3(0.05, 0.64, -0.4), 0, 1.0).put(&"bananen", tables[2] + Vector3(0.1, 0.64, -0.5), 0, 1.0).put(&"hoernchen", tables[1] + Vector3(0.1, 0.64, -0.3), 40, 1.2)
	bunch.put(&"tonne", Vector3(20.2, 0, 1.2), 0, 1.0, Vector3(0.6, 0.9, 0.6)).put(&"muellsack", Vector3(19.7, 0, 0.7), 0, 1.0).put(&"tonne2", Vector3(34.6, 0, 11.0), 70, 1.0, Vector3(0.6, 0.9, 0.6)).put(&"deckel", Vector3(35.0, 0, 11.5), 10, 1.0, Vector3.ZERO, Vector3(0, 0, 78))
	bunch.put(&"warnschild", Vector3(33.4, 0, 4.6), 40, 1.1).put(&"kaffeewagen", Vector3(38.6, 0, -2.4), 200, 1.0, Vector3(1.6, 1.4, 0.9)).put(&"hydrant", Vector3(41.6, 0, 3.0), -90, 1.0, Vector3(0.4, 0.8, 0.5))
	bunch.put(&"fass", Vector3(15.0, 0, 9.0), 0, 1.0, Vector3(0.7, 0.9, 0.7)).put(&"kiste", Vector3(14.7, 0, 4.9), 95, 1.0, Vector3(1.1, 0.5, 0.6)).put(&"korb", Vector3(14.7, 0.46, 4.8), 10, 1.0).put(&"engel", Vector3(41.8, 0, -1.4), -50, 0.8, Vector3(0.9, 1.3, 0.9))
	bunch.done()
	wall(PLAZA.x, PLAZA.z, 0.7)
	for table in tables:
		wall(table.x, table.z, 1.5)
	block(PLAZA.x, PLAZA.z, 10.0)
	block(18.5, 6, 6.5)
	block(38, 6, 6.5)
	spots.append([Vector3(28.6, 0, 6.4), Vector3(27, 0, 14), &"steht"])
	spots.append([Vector3(26.0, 0, 5.6), Vector3(27, 0, 14), &"steht"])


func _ray() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://modelle/strahl.gdshader")
	return look


## ---- Teich ----

func _pond() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(17, 17)
	var look := ShaderMaterial.new()
	look.shader = load("res://modelle/wasser.gdshader")
	var water := Kit.show(self, _oval(POND_SIZE.x, POND_SIZE.y), POND + Vector3(0, 0.05, 0), look)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bunch := Props.Bunch.new(self, POND)
	bunch.put(&"steg", Vector3(-5.6, -1.35, 0.0), 90, 0.8).put(&"steg", Vector3(-3.3, -1.35, 0.0), 90, 0.8)
	bunch.put(&"rettungsring", Vector3(-7.7, 1.1, 1.0), 70, 1.0).put(&"eimer", Vector3(-3.2, 0.42, 0.7), 0, 1.0).put(&"stiefel", Vector3(-6.4, 0.42, 0.75), 200, 1.0).put(&"stiefel", Vector3(-6.2, 0.42, 0.6), 170, 1.0).put(&"hocker", Vector3(-2.7, 0.42, -0.6), 0, 0.9)
	for i in 22:
		var angle := i * TAU / 22.0 + _rng.randf() * 0.2
		if absf(angle - PI) < 0.32:
			continue
		var edge := Vector3(cos(angle) * (POND_SIZE.x + 0.15), 0, sin(angle) * (POND_SIZE.y + 0.15))
		bunch.put(_pick([&"stein", &"stein2", &"stein3", &"felsen"]), edge - Vector3(0, 0.12, 0), _rng.randf() * 360.0, _rng.randf_range(0.25, 0.62))
	bunch.put(&"stamm", Vector3(4.6, 0.1, 4.0), 40, 1.1).put(&"ast", Vector3(5.0, 0.4, 3.4), 0, 1.4)
	bunch.done()
	# Schilf, Seerosen
	var mold := Mold.new(self)
	var reed := Kit.paint(Color(0.2, 0.26, 0.12), 0.9)
	var head := Kit.paint(Color(0.24, 0.13, 0.07), 0.9)
	var leaf := Kit.cloth(Color(0.1, 0.26, 0.12))
	for i in 95:
		var angle := _rng.randf() * TAU
		if absf(wrapf(angle - PI, -PI, PI)) < 0.5 or sin(angle * 3.0) < -0.3:
			continue
		var spot := POND + Vector3(cos(angle) * POND_SIZE.x, 0, sin(angle) * POND_SIZE.y) * _rng.randf_range(0.86, 1.03)
		var tall := _rng.randf_range(0.9, 1.9)
		var lean := Vector3(_rng.randf_range(-0.2, 0.2), tall, _rng.randf_range(-0.2, 0.2))
		mold.rod(spot, spot + lean, 0.013, reed, 4)
		if i % 2 == 0:
			mold.rod(spot + lean * 0.86, spot + lean, 0.035, head, 6)
	for i in 17:
		var angle := _rng.randf() * TAU
		var far := _rng.randf_range(0.35, 0.8)
		var spot := POND + Vector3(cos(angle) * POND_SIZE.x * far, 0.075, sin(angle) * POND_SIZE.y * far)
		if absf(spot.z - POND.z) < 1.6 and spot.x < POND.x:
			continue
		mold.tube(_rng.randf_range(0.2, 0.42), 0.015, spot, leaf, Vector3.ZERO, -1.0, 10)
		if i % 3 == 0:
			for k in 6:
				mold.ball(0.06, spot + Vector3(cos(k * 1.05) * 0.07, 0.07, sin(k * 1.05) * 0.07), Kit.paint(Color(1.0, 0.75, 0.85), 0.6, 0.0, 0.25), Vector3(0.7, 1.5, 0.7), 8)
	mold.done(false)
	for side: float in [-1.0, 1.0]:
		var lamp := Mold.new(self)
		lamp.tube(0.06, 1.6, POND + Vector3(-7.6, 0.8, side * 1.05), wood)
		lamp.ball(0.12, POND + Vector3(-7.6, 1.7, side * 1.05), glow)
		lamp.done()
	Kit.lamp(self, POND + Vector3(-7.4, 1.7, 0), Color(1.0, 0.75, 0.45), 2.0, 7.0)
	Kit.lamp(self, POND + Vector3(1.0, 1.6, -1.0), Color(0.3, 0.6, 0.75), 0.9, 9.0)
	Kit.solid(self, Vector3(6.4, 0.42, 2.0), POND + Vector3(-5.2, 0.2, 0))
	Kit.solid(self, Vector3(1.2, 0.1, 1.9), POND + Vector3(-8.7, 0.17, 0), Vector3(0, 0, 18))
	Kit.block(self, Vector3(1.4, 0.07, 1.8), POND + Vector3(-8.8, 0.2, 0), wood, Vector3(0, 0, 17))
	block(POND.x, POND.z, 9.0)
	wall(POND.x, POND.z, 8.0)
	spots.append([POND + Vector3(-2.4, 0.42, 0.3), POND + Vector3(5, 0, 0), &"sitzt"])


func _oval(a: float, b: float) -> ArrayMesh:
	var points := PackedVector3Array([Vector3.ZERO])
	var normals := PackedVector3Array([Vector3.UP])
	var index := PackedInt32Array()
	for i in 41:
		var angle := i * TAU / 40.0
		points.append(Vector3(cos(angle) * a, 0, sin(angle) * b) * (1.0 + 0.05 * sin(angle * 5.0)))
		normals.append(Vector3.UP)
		if i > 0:
			index.append_array([0, i, i + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## ---- Rand: Zaun, Parkwiese, das andere Ufer der Gleise ----

func _border() -> void:
	var mold := Mold.new(self)
	for i in 58:
		var x := -44.0 + i * 1.92
		if absf(x) < 5.2:
			continue
		mold.tube(0.07, 1.4, Vector3(x, 0.7, 18.6), dark, Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(-4, 4)))
		for y: float in [0.5, 1.05]:
			if _rng.randf() > 0.08:
				mold.box(Vector3(1.98, 0.13, 0.05), Vector3(x + 0.96, y, 18.56), wood, Vector3(0, 0, _rng.randf_range(-3, 3)))
	# Tor zum Parkplatz
	for side: float in [-1.0, 1.0]:
		mold.box(Vector3(0.5, 4.8, 0.5), Vector3(side * 4.2, 2.4, 18.2), red)
		mold.box(Vector3(0.7, 0.3, 0.7), Vector3(side * 4.2, 4.9, 18.2), pale)
		mold.ball(0.3, Vector3(side * 4.2, 5.3, 18.2), glow)
		mold.box(Vector3(2.4, 2.2, 0.12), Vector3(side * 5.8, 1.1, 18.2), pale)
		for i in 5:
			mold.box(Vector3(0.24, 2.2, 0.14), Vector3(side * 5.8 - 0.96 + i * 0.48, 1.1, 18.2), red)
	for i in 15:
		var share := (i - 7) / 7.0
		mold.box(Vector3(0.62, 1.15, 0.18), Vector3(share * 4.2, 5.5 - share * share * 0.6, 18.2), teal if i % 2 == 0 else Kit.skin("dielen", Color(0.15, 0.3, 0.38), 1.4), Vector3(0, 0, -share * 9.0))
		mold.ball(0.08, Vector3(share * 4.3, 6.15 - share * share * 0.6, 18.12), glow, Vector3.ONE, 8)
	mold.done()
	for side: float in [1.0, -1.0]:
		Kit.sign(self, "JAHRMARKT", Vector3(0, 5.35, 18.2 + side * 0.14), 0.85, Color(1.0, 0.85, 0.55), Vector3(0, 0 if side > 0.0 else 180, 0), 1.3)
		Kit.solid(self, Vector3(2.8, 5, 0.6), Vector3(side * 5.6, 2.5, 18.2))
	Kit.lamp(self, Vector3(0, 4.0, 16.6), Color(1.0, 0.75, 0.45), 2.6, 10.0)
	# Kassenhaus
	mold.at(Vector3(6.6, 0, 14.6), -128)
	mold.box(Vector3(1.7, 1.05, 1.7), Vector3(0, 0.52, 0), red)
	mold.box(Vector3(1.8, 0.08, 1.9), Vector3(0, 1.08, 0.05), pale)
	mold.box(Vector3(1.6, 1.2, 0.08), Vector3(0, 1.7, -0.76), red)
	for x: float in [-0.76, 0.76]:
		mold.box(Vector3(0.1, 1.3, 1.6), Vector3(x, 1.72, 0), dark)
	mold.box(Vector3(1.5, 0.05, 0.05), Vector3(0, 1.6, 0.76), brass)
	for i in 8:
		var angle := i * TAU / 8.0
		mold.sheet(PackedVector3Array([Vector3(0, 3.5, 0), Vector3(cos(angle) * 1.5, 2.35, sin(angle) * 1.5), Vector3(cos(angle + TAU / 8.0) * 1.5, 2.35, sin(angle + TAU / 8.0) * 1.5)]), cloths[i % 2])
		mold.ball(0.07, Vector3(cos(angle) * 1.5, 2.33, sin(angle) * 1.5), glow, Vector3.ONE, 8)
	mold.ball(0.14, Vector3(0, 3.55, 0), brass)
	mold.done()
	Kit.solid(self, Vector3(1.8, 2.4, 1.8), Vector3(6.6, 1.2, 14.6), Vector3(0, -128, 0))
	Kit.sign(self, "KASSE", Vector3(5.6, 2.15, 13.85), 0.3, Color(1, 0.9, 0.6), Vector3(0, -128, 0), 1.3)
	Kit.lamp(self, Vector3(6.2, 1.9, 14.3), Color(1.0, 0.75, 0.45), 1.2, 4.0)
	block(6.6, 14.6, 1.8)
	wall(6.6, 14.6, 1.3)
	var bunch := Props.Bunch.new(self)
	bunch.put(&"kasse", Vector3(6.4, 1.12, 14.4), 52, 0.8).put(&"betonklotz", Vector3(-7.6, 0, 16.4), 8, 1.0, Vector3(1.5, 0.8, 0.6)).put(&"betonklotz", Vector3(9.2, 0, 16.9), -6, 1.0, Vector3(1.5, 0.8, 0.6)).put(&"warnschild", Vector3(-5.6, 0, 15.6), 30, 1.1).put(&"tonne", Vector3(-4.6, 0, 16.9), 0, 1.0)
	for i in 6:  # Wegweiserlampen vom Tor zum Platz
		var spot: Vector3 = [Vector3(-2.8, 0, 12.5), Vector3(2.8, 0, 9.4), Vector3(-3.0, 0, 6.4), Vector3(6.0, 0, 5.4), Vector3(12.8, 0, 3.0), Vector3(20.4, 0, -7.4)][i]
		bunch.put(&"strassenlampe", spot, i * 40, 0.8, Vector3(0.3, 3.0, 0.3))
		block(spot.x, spot.z, 0.4)
		wall(spot.x, spot.z, 0.5)
		Kit.lamp(self, spot + Vector3(0, 2.75, 0), Color(1.0, 0.76, 0.45), 1.8, 7.0)
	bunch.done()
	for i in 5:
		var from: Vector3 = [Vector3(-2.8, 2.9, 12.5), Vector3(2.8, 2.9, 9.4), Vector3(-3.0, 2.9, 6.4), Vector3(6.0, 2.9, 5.4), Vector3(12.8, 2.9, 3.0)][i]
		var to: Vector3 = [Vector3(2.8, 2.9, 9.4), Vector3(-3.0, 2.9, 6.4), Vector3(6.0, 2.9, 5.4), Vector3(12.8, 2.9, 3.0), Vector3(20.4, 2.9, -7.4)][i]
		mold.at(Vector3.ZERO)
		mold.bulbs(from, to, black, glow, 0.6, 0.8)
	mold.done(false)


func _car(mold: Mold, at: Vector3, turn: float, color: Color, on: bool) -> void:
	mold.at(at, turn)
	var paint := Kit.paint(color, 0.25, 0.4)
	mold.box(Vector3(1.75, 0.55, 4.2), Vector3(0, 0.62, 0), paint)
	mold.box(Vector3(1.55, 0.55, 2.0), Vector3(0, 1.12, -0.25), Kit.paint(Color(0.05, 0.07, 0.1), 0.1, 0.4))
	mold.box(Vector3(1.6, 0.1, 1.8), Vector3(0, 1.43, -0.25), paint)
	for x: float in [-0.78, 0.78]:
		for z: float in [-1.3, 1.35]:
			mold.tube(0.33, 0.24, Vector3(x, 0.33, z), black, Vector3(0, 0, 90), -1.0, 14)
			mold.tube(0.17, 0.26, Vector3(x, 0.33, z), brass if on else iron, Vector3(0, 0, 90), -1.0, 10)
		mold.ball(0.14, Vector3(x * 0.8, 0.68, 2.08), Kit.paint(Color(1.0, 0.92, 0.7), 0.2, 0.0, 5.0 if on else 0.2), Vector3(1.2, 0.8, 0.4))
		mold.box(Vector3(0.3, 0.12, 0.05), Vector3(x * 0.8, 0.7, -2.1), Kit.paint(Color(1.0, 0.08, 0.05), 0.3, 0.0, 2.0 if on else 0.2))
	mold.box(Vector3(1.7, 0.14, 0.12), Vector3(0, 0.42, 2.12), iron)


func _lot() -> void:
	var mold := Mold.new(self)
	var tints: Array[Color] = [Color(0.6, 0.12, 0.1), Color(0.12, 0.3, 0.45), Color(0.75, 0.7, 0.55), Color(0.15, 0.32, 0.2), Color(0.8, 0.5, 0.1), Color(0.25, 0.25, 0.3), Color(0.45, 0.5, 0.5)]
	for i in 15:
		var x := -31.0 + i * 4.6
		if absf(x) < 5.5 or i == 9:
			continue
		_car(mold, Vector3(x, 0, 23.8 + (i % 3) * 0.35), 180.0 + _rng.randf_range(-6, 6), tints[i % 7], i % 4 == 1)
	_car(mold, Vector3(-9.5, 0, 31.5), 90, tints[4], true)
	mold.done()
	for i: int in [1, 5, 13]:
		var x := -31.0 + i * 4.6
		Kit.spot(self, Vector3(x, 0.8, 21.4), Vector3(x, 0.4, 10), Color(1.0, 0.9, 0.7), 5.0, 14.0, 24.0, false)
	Kit.spot(self, Vector3(-7.2, 0.8, 31.5), Vector3(6, 0.3, 31.5), Color(1.0, 0.9, 0.7), 5.0, 16.0, 24.0, false)
	var bunch := Props.Bunch.new(self)
	bunch.put(&"auto", Vector3(10.4, 0, 23.9), 176, 1.0).put(&"strassenlampe", Vector3(-15, 0, 21), 0, 1.3).put(&"strassenlampe", Vector3(20, 0, 21), 0, 1.3)
	bunch.done()
	Kit.lamp(self, Vector3(-15, 4.4, 21.4), Color(1.0, 0.8, 0.5), 3.0, 11.0)
	Kit.lamp(self, Vector3(20, 4.4, 21.4), Color(1.0, 0.8, 0.5), 3.0, 11.0)


## Alte Geisterbahn, die hier keiner mehr abgebaut hat, und Kram hinter den Gleisen.
func _far_side() -> void:
	var mold := Mold.new(self)
	mold.at(Vector3(-38.2, 0, -14.4), 62)
	var plum := Kit.skin("dielen", Color(0.35, 0.18, 0.4), 1.5)
	for i in 13:
		var x := -3.6 + i * 0.6
		var tall := 3.4 + 1.7 * cos((x) * 0.62) + (0.3 if i % 3 == 0 else 0.0)
		if absf(x) < 0.95:
			mold.box(Vector3(0.58, tall - 2.3, 0.1), Vector3(x, 2.3 + (tall - 2.3) / 2.0, 0), plum if i % 2 == 0 else dark)
		else:
			mold.box(Vector3(0.58, tall, 0.1), Vector3(x, tall / 2.0, 0), plum if i % 2 == 0 else dark, Vector3(0, 0, _rng.randf_range(-1.5, 1.5)))
	var bone := Kit.paint(Color(0.85, 0.83, 0.7), 0.8, 0.0, 0.12)
	mold.ball(0.85, Vector3(0, 4.0, 0.15), bone, Vector3(1, 0.95, 0.35), 20)
	mold.box(Vector3(0.95, 0.55, 0.3), Vector3(0, 3.2, 0.15), bone)
	for x: float in [-0.34, 0.34]:
		mold.ball(0.22, Vector3(x, 3.95, 0.4), black, Vector3(1, 1.1, 0.4))
		mold.ball(0.07, Vector3(x, 3.92, 0.5), Kit.paint(Color(1.0, 0.1, 0.05), 0.3, 0.0, 6.0))
	for i in 5:
		mold.box(Vector3(0.13, 0.3, 0.1), Vector3(-0.36 + i * 0.18, 2.95, 0.3), bone)
	for i in 3:
		mold.box(Vector3(2.3, 0.2, 0.06), Vector3(0, 0.7 + i * 0.6, 0.12), wood, Vector3(0, 0, [14.0, -9.0, 5.0][i]))
	for side: float in [-1.0, 1.0]:
		mold.rod(Vector3(side * 3.2, 3.0, -0.1), Vector3(side * 3.2, 0, -2.2), 0.07, wood)
	mold.done()
	Kit.solid(self, Vector3(7.8, 4, 0.5), Vector3(-38.2, 2, -14.4), Vector3(0, 62, 0))
	var label := Kit.sign(self, "GEISTERBAHN", Vector3(-38.2, 0, -14.4) + Basis(Vector3.UP, deg_to_rad(62)) * Vector3(0, 5.25, 0.2), 0.7, Color(0.6, 1.0, 0.55), Vector3(0, 62, -7), 1.2)
	label.name = "Geist"
	Kit.lamp(self, Vector3(-36.6, 2.6, -13.6), Color(0.45, 1.0, 0.4), 1.4, 6.0)
	block(-38.2, -14.4, 4.6)
	var bunch := Props.Bunch.new(self)
	for i in 9:
		var x := 36.0 - i * 9.5
		bunch.put(_pick([&"kiste", &"fass", &"reifen", &"betonklotz", &"stumpf", &"kasten", &"soldatenkiste"]), Vector3(x + _rng.randf_range(-2, 2), 0, -31.8 - _rng.randf() * 1.5), _rng.randf() * 360.0, 1.1)
	bunch.put(&"telefon", Vector3(46.2, 1.05, -18.2), 0, 1.0).put(&"kasten", Vector3(45.0, 0, -21.6), 90, 1.1, Vector3(0.5, 1.1, 0.5))
	bunch.done()
	# Lichter eines Dorfs hinter den Bäumen
	for i in 14:
		mold.at(Vector3.ZERO)
		mold.box(Vector3(0.7, 0.8, 0.1), Vector3(-70 + i * 11.5 + _rng.randf_range(-3, 3), 8.0 + _rng.randf() * 5.0, -96), pane)
	mold.done(false)


func _fireflies() -> void:
	for middle: Vector3 in [POND + Vector3(0, 1.0, 0), Vector3(-30, 1.2, -8), Vector3(0, 1.0, -14), Vector3(50, 1.2, -10)]:
		var bugs := CPUParticles3D.new()
		bugs.position = middle
		bugs.amount = 22
		bugs.lifetime = 6.0
		bugs.preprocess = 6.0
		bugs.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bugs.emission_box_extents = Vector3(8, 0.9, 6)
		bugs.gravity = Vector3.ZERO
		bugs.initial_velocity_min = 0.15
		bugs.initial_velocity_max = 0.45
		bugs.spread = 180
		bugs.tangential_accel_min = -0.3
		bugs.tangential_accel_max = 0.3
		var blink := Curve.new()
		for i in 9:
			blink.add_point(Vector2(i / 8.0, 1.0 if i % 2 == 1 else 0.0))
		bugs.scale_amount_curve = blink
		var dot := SphereMesh.new()
		dot.radius = 0.022
		dot.height = 0.044
		dot.radial_segments = 6
		dot.rings = 3
		bugs.mesh = dot
		bugs.material_override = Kit.paint(Color(0.75, 1.0, 0.35), 0.5, 0.0, 6.0)
		add_child(bugs)
