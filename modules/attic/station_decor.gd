class_name StationDecor
extends RefCounted
## Einrichtung der Halte, jeder mit eigenem Gesicht. x läuft am Gleis, der Bahnsteig liegt bei +z,
## die Rückseite bei -z. Gäste warten zwischen NEAR + 0,6 und NEAR + 1,4 und gehen zum Ende bei -x
## ab, dort steht nichts im Weg.

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint
const TOP := StationWorks.TOP
const EDGE := StationWorks.NEAR + StationWorks.DEEP - 0.17  ## hintere Kante des Bahnsteigs
const WOOD := Color(0.33, 0.22, 0.14)
const GLOW := Color(1.0, 0.6, 0.27)


static func dress(t: TinMesh, name: String, plan: Dictionary) -> void:
	var half: float = plan["length"] / 2.0
	var color: Color = plan["paint"]
	for x: float in [-half * 0.42, half * 0.34]:
		_bench(t, Vector3(x, TOP, EDGE), color)
	_bulbs(t, Vector3(-half + 0.35, TOP + 1.46, EDGE - 0.03), Vector3(half - 0.3, TOP + 1.46, EDGE - 0.03))
	_clock(t, Vector3(half * 0.62, 0, -1.2), 2.5)
	_board(t, Vector3(-half - 0.75, 0, -1.75), color)
	_goods(t, half, name.length(), color)
	match name:
		"Reisekoffer":
			_booth(t, Vector3(0.5, 0, -2.13), Vector3(2.3, 1.75, 0.95), color)
			_cart(t, Vector3(-2.1, 0, -1.6), 7)
		"Alter Ofen":
			_crane(t, Vector3(half + 0.9, 0, -1.3))
			_bunker(t, Vector3(0, 0, -1.85))
			_brazier(t, Vector3(2.0, 0, -1.5))
		"Dachluke":
			_telescope(t, Vector3(-1.9, 0, -1.9))
			_booth(t, Vector3(1.6, 0, -2.2), Vector3(1.3, 1.6, 0.85), color)
		"Flaschenecke":
			_crates(t, Vector3(-1.6, 0, -1.6))
			_cork_bar(t, Vector3(1.3, 0, -1.75))
			_cork(t, Vector3(3.5, 0.24, -2.0), Vector3(0, 30, 90))
			_cork(t, Vector3(3.0, 0, -2.7), Vector3.ZERO)
		"Rostfass":
			_tank(t, Vector3(0.6, 0, -2.35))
			_drums(t, Vector3(-1.85, 0, -1.65))


## Was am Bahnsteig herumsteht: Süßigkeitenautomat, Postsäcke, Fässchen, Koffer. Alles an der hinteren Kante.
static func _goods(t: TinMesh, half: float, seed: int, color: Color) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var x := half * 0.66
	t.with_joint(Joint.RIVETS, 0.01)
	t.box(Vector3(0.3, 0.62, 0.2), color.lightened(0.05), Vector3(x, TOP + 0.33, EDGE))
	t.with_joint(Joint.NONE)
	t.box(Vector3(0.2, 0.2, 0.01), Color(0.9, 0.5, 0.2), Vector3(x, TOP + 0.47, EDGE - 0.105), Vector3.ZERO, Finish.GLOW)
	for i in 3:
		t.box(Vector3(0.05, 0.05, 0.03), Works.BRASS, Vector3(x - 0.08 + i * 0.08, TOP + 0.28, EDGE - 0.11), Vector3.ZERO, Finish.METAL)
	t.box(Vector3(0.34, 0.03, 0.24), Works.BLACK, Vector3(x, TOP + 0.65, EDGE))
	for i in 2 + seed % 3:  # Postsäcke
		var at := Vector3(-0.32 + i * random.randf_range(0.17, 0.2) + half * 0.02, TOP, EDGE - 0.03 * (i % 2))
		var high := random.randf_range(0.2, 0.3)
		t.tube([[Vector3(0, 0, 0), 0.1, 0.085], [Vector3(0, high * 0.4, 0), 0.115, 0.095], [Vector3(0.01, high * 0.8, 0), 0.07, 0.06], [Vector3(0.01, high * 0.88, 0), 0.03, 0.03], [Vector3(0.02, high, 0), 0.06, 0.05]], Color(0.36, 0.28, 0.18).darkened(random.randf_range(0, 0.3)), Finish.CLOTH, 0.1, 0.1, at)
	for i in 1 + seed % 4:
		Decor.case(t, Vector3(x - 0.36, TOP + 0.13 * i, EDGE), Vector3(0.34 - 0.05 * i, 0.13, 0.17), Decor.HIDES[(seed + i) % Decor.HIDES.size()], 7.0 * sin(i * 2.0 + seed))
	for i in 9:  # Zettel und Kippen
		t.box(Vector3(0.05, 0.004, 0.07) if i % 3 == 0 else Vector3(0.045, 0.012, 0.012), Clutter.PAPER, Vector3(random.randf_range(-half * 0.9, half * 0.9), TOP + 0.022, random.randf_range(1.2, 2.5)), Vector3(0, random.randf_range(0, 180), 0), Finish.CLOTH)


static func _bench(t: TinMesh, at: Vector3, color: Color) -> void:
	for i in 3:
		t.box(Vector3(0.92, 0.018, 0.045), WOOD.darkened(0.08 * i), at + Vector3(0, 0.15, -0.11 + i * 0.052), Vector3.ZERO, Finish.WOOD)
	for i in 2:
		t.box(Vector3(0.92, 0.042, 0.016), WOOD.darkened(0.1 * i), at + Vector3(0, 0.22 + i * 0.06, 0.05), Vector3(8, 0, 0), Finish.WOOD)
	for x: float in [-0.38, 0.38]:
		t.box(Vector3(0.024, 0.15, 0.17), color.darkened(0.3), at + Vector3(x, 0.075, -0.05), Vector3.ZERO, Finish.LACQUER)
		t.box(Vector3(0.024, 0.32, 0.024), color.darkened(0.3), at + Vector3(x, 0.16, 0.065), Vector3(6, 0, 0), Finish.LACQUER)


## Lichterkette von Laterne zu Laterne, ein paar Birnen sind tot.
static func _bulbs(t: TinMesh, from: Vector3, to: Vector3) -> void:
	var points: Array[Vector3] = []
	for i in 17:
		var share := i / 16.0
		points.append(from.lerp(to, share) + Vector3(0, -0.3 * (1.0 - pow(share * 2.0 - 1.0, 2.0)), 0))
	t.wire(points, 0.008, Works.BLACK)
	for i in range(1, 16):
		var dead := i % 6 == 4
		t.cylinder(0.018, 0.018, 0.04, Works.IRON, points[i] + Vector3(0, -0.02, 0), Vector3.ZERO, Finish.METAL, 8)
		t.sphere(0.032, Color(0.12, 0.1, 0.08) if dead else GLOW, points[i] + Vector3(0, -0.06, 0), Vector3(1, 1.25, 1), Vector3.ZERO, Finish.LACQUER if dead else Finish.GLOW, 8)


static func _clock(t: TinMesh, at: Vector3, high: float) -> void:
	t.barrel(0.035, high, Works.BLACK, at + Vector3(0, high / 2.0, 0), Vector3.ZERO, Finish.LACQUER, 12)
	t.cylinder(0.13, 0.06, 0.16, Works.BLACK, at + Vector3(0, 0.08, 0), Vector3.ZERO, Finish.LACQUER, 14)
	var small := TinMesh.new()
	small.disc(0.25, 0.14, Works.BLACK, Vector3.ZERO, Finish.LACQUER, 24)
	small.disc(0.215, 0.15, Color(0.95, 0.72, 0.42), Vector3.ZERO, Finish.GLOW, 24)
	small.box(Vector3(0.016, 0.12, 0.01), Works.BLACK, Vector3(0.04, 0.035, 0.08), Vector3(0, 0, -50), Finish.PLAIN)
	small.box(Vector3(0.012, 0.18, 0.01), Works.BLACK, Vector3(-0.03, 0.075, 0.082), Vector3(0, 0, 22), Finish.PLAIN)
	t.merge(small, at + Vector3(0, high + 0.2, 0))


## Aushang mit Fahrplan und Steckbriefen.
static func _board(t: TinMesh, at: Vector3, color: Color) -> void:
	for x: float in [-0.46, 0.46]:
		t.box(Vector3(0.05, 1.35, 0.05), Works.BLACK, at + Vector3(x, 0.67, 0))
	t.box(Vector3(0.94, 0.7, 0.03), color.darkened(0.35), at + Vector3(0, 0.96, 0))
	t.box(Vector3(1.04, 0.03, 0.16), Works.BLACK, at + Vector3(0, 1.36, 0.02), Vector3(12, 0, 0))
	for i in 5:
		var spot := at + Vector3(-0.33 + i * 0.165, 0.97 + 0.06 * (i % 2), 0.02)
		var tilt := Vector3(0, 0, [2, -5, 3, -2, 7][i])
		t.box(Vector3(0.15, 0.27 - 0.05 * (i % 2), 0.006), Clutter.PAPER.darkened(0.07 * i), spot, tilt, Finish.CLOTH)
		for k in 3:
			t.box(Vector3(0.1, 0.012, 0.006), Clutter.EBONY, spot + Vector3(0, 0.07 - 0.05 * k, 0.002), tilt, Finish.CLOTH)


## Fahrkartenschalter, zusammengenietet, mit Licht im Fenster.
static func _booth(t: TinMesh, at: Vector3, size: Vector3, color: Color) -> void:
	var front := size.z / 2.0
	t.with_joint(Joint.RIVETS, 0.016)
	var parts := ceili(size.x / 0.8)
	for i in parts:
		var wide := size.x / parts
		t.box(Vector3(wide - 0.01, size.y, size.z), color.darkened(0.12 * (i % 2)), at + Vector3((i - (parts - 1) / 2.0) * wide, size.y / 2.0, 0.004 * (i % 2)))
	t.with_joint(Joint.RIVETS_LEVEL, 0.014)
	t.box(Vector3(size.x + 0.08, 0.1, size.z + 0.08), Works.BLACK, at + Vector3(0, 0.05, 0))
	t.box(Vector3(size.x + 0.06, 0.07, size.z + 0.06), Works.IRON, at + Vector3(0, 0.74, 0))
	t.with_joint(Joint.RIVETS, 0.016)
	t.box(Vector3(size.x + 0.4, 0.035, size.z + 0.5), Works.IRON, at + Vector3(0, size.y + 0.08, 0.05), Vector3(7, 0, 0))
	t.with_joint(Joint.NONE)
	var windows := maxi(1, roundi(size.x / 1.1))
	for i in windows:
		var x := (i - (windows - 1) / 2.0) * size.x / windows
		t.box(Vector3(0.62, 0.56, 0.02), Color(0.95, 0.5, 0.18), at + Vector3(x, 1.12, front + 0.012), Vector3.ZERO, Finish.GLOW)
		for dx: float in [-0.31, -0.1, 0.1, 0.31]:
			t.box(Vector3(0.022, 0.6, 0.03), Works.BLACK, at + Vector3(x + dx, 1.12, front + 0.03))
		for y: float in [0.83, 1.41]:
			t.box(Vector3(0.7, 0.04, 0.05), Works.BLACK, at + Vector3(x, y, front + 0.03))
		t.box(Vector3(0.74, 0.025, 0.17), WOOD, at + Vector3(x, 0.8, front + 0.09), Vector3.ZERO, Finish.WOOD)
	t.pipe([at + Vector3(size.x * 0.36, size.y, -front * 0.4), at + Vector3(size.x * 0.36, size.y + 0.5, -front * 0.4)], 0.055, Works.IRON)
	t.cylinder(0.11, 0.02, 0.09, Works.IRON, at + Vector3(size.x * 0.36, size.y + 0.56, -front * 0.4), Vector3.ZERO, Finish.LACQUER, 12)


## Gepäckkarren, hoch beladen.
static func _cart(t: TinMesh, at: Vector3, seed: int) -> void:
	t.box(Vector3(1.5, 0.05, 0.62), WOOD, at + Vector3(0, 0.3, 0), Vector3.ZERO, Finish.WOOD)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.33, 0.33]:
			t.ring(0.11, 0.15, Works.IRON, at + Vector3(x, 0.15, z), Vector3(90, 0, 0), Finish.METAL, 18)
			for k in 3:
				t.box(Vector3(0.24, 0.02, 0.02), Works.IRON, at + Vector3(x, 0.15, z), Vector3(0, 0, k * 60), Finish.METAL)
	t.pipe([at + Vector3(-0.75, 0.3, 0), at + Vector3(-1.05, 0.5, 0), at + Vector3(-1.15, 0.82, 0)], 0.02, Works.IRON, Finish.METAL)
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var y := [0.325, 0.325, 0.325]
	for i in 8:
		var k := i % 3
		var size := Vector3(random.randf_range(0.36, 0.48), random.randf_range(0.13, 0.22), random.randf_range(0.26, 0.4))
		Decor.case(t, at + Vector3((k - 1) * 0.48, y[k], 0), size, Decor.HIDES[random.randi() % Decor.HIDES.size()], random.randf_range(-9, 9))
		y[k] += size.y


## Wasserkran für die Lok.
static func _crane(t: TinMesh, at: Vector3) -> void:
	t.cylinder(0.24, 0.16, 0.2, Works.BLACK, at + Vector3(0, 0.1, 0), Vector3.ZERO, Finish.LACQUER, 18)
	t.with_rust(0.6)
	t.pipe([at, at + Vector3(0, 2.75, 0), at + Vector3(-0.12, 2.9, 0.0), at + Vector3(-0.72, 2.9, 0.08), at + Vector3(-0.82, 2.76, 0.1), at + Vector3(-0.82, 2.62, 0.1)], 0.08, Works.IRON)
	t.with_rust(-1.0)
	for y: float in [0.6, 1.5, 2.4]:
		t.cylinder(0.12, 0.12, 0.05, Works.IRON, at + Vector3(0, y, 0), Vector3.ZERO, Finish.METAL, 14)
	t.ring(0.11, 0.15, Clutter.RED, at + Vector3(0, 1.15, 0.2), Vector3(90, 0, 0), Finish.LACQUER, 18)
	t.cylinder(0.02, 0.02, 0.2, Works.STEEL, at + Vector3(0, 1.15, 0.1), Vector3(90, 0, 0), Finish.METAL, 8)
	t.tube([[Vector3(0, 0, 0), 0.075, 0.075], [Vector3(0.01, 0.2, 0), 0.085, 0.085], [Vector3(0, 0.36, 0), 0.08, 0.08]], Color(0.2, 0.13, 0.09), Finish.LEATHER, 0.1, 0.05, at + Vector3(-0.82, 2.28, 0.1))


## Kohlenkasten mit Schaufel.
static func _bunker(t: TinMesh, at: Vector3) -> void:
	for i in 3:
		for s: float in [-1.0, 1.0]:
			t.box(Vector3(2.0, 0.2, 0.05), WOOD.darkened(0.1 * i), at + Vector3(0, 0.12 + i * 0.22 - (0.2 if s > 0.0 and i == 2 else 0.0), s * 0.5), Vector3(0, 0, 0.8 * s * (i - 1)), Finish.WOOD)
			t.box(Vector3(0.05, 0.2, 1.0), WOOD.darkened(0.1 * i), at + Vector3(s * 1.0, 0.12 + i * 0.22, 0), Vector3.ZERO, Finish.WOOD)
	var random := RandomNumberGenerator.new()
	random.seed = 12
	for i in 70:
		var x := random.randf_range(-0.92, 0.92)
		var z := random.randf_range(-0.42, 0.42)
		t.box(Vector3.ONE * random.randf_range(0.1, 0.22), Color(0.07, 0.065, 0.065), at + Vector3(x, 0.38 + 0.34 * (1.0 - absf(x)) * (1.0 - absf(z)), z), Vector3(random.randf_range(0, 90), random.randf_range(0, 90), 0), Finish.LACQUER)
	t.box(Vector3(0.03, 0.9, 0.03), Color(0.4, 0.29, 0.18), at + Vector3(0.62, 0.62, 0.62), Vector3(-14, 0, 6), Finish.WOOD)
	t.box(Vector3(0.2, 0.26, 0.02), Works.STEEL, at + Vector3(0.56, 0.16, 0.74), Vector3(-14, 0, 6), Finish.METAL)


## Feuerkorb, an dem man sich wärmt.
static func _brazier(t: TinMesh, at: Vector3) -> void:
	for i in 10:
		var a := TAU * i / 10.0
		t.box(Vector3(0.025, 0.5, 0.025), Works.IRON, at + Vector3(cos(a) * 0.24, 0.42, sin(a) * 0.24), Vector3(6.0 * sin(a), 0, -6.0 * cos(a)), Finish.METAL)
	for y: float in [0.2, 0.42, 0.66]:
		t.ring(0.21 + y * 0.05, 0.245 + y * 0.05, Works.IRON, at + Vector3(0, y, 0), Vector3.ZERO, Finish.METAL, 20)
	for i in 14:
		var a := i * 2.4
		t.box(Vector3.ONE * (0.11 + 0.03 * (i % 3)), Color(1.0, 0.32, 0.07) if i % 3 else Color(0.09, 0.06, 0.05), at + Vector3(cos(a) * 0.13, 0.32 + 0.03 * i * 0.6, sin(a) * 0.13), Vector3(i * 31, i * 47, 0), Finish.GLOW if i % 3 else Finish.LACQUER)


## Fernrohr, auf die Dachluke gerichtet.
static func _telescope(t: TinMesh, at: Vector3) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		t.pipe([at + Vector3(cos(a) * 0.62, 0, sin(a) * 0.62), at + Vector3(0, 1.45, 0)], 0.035, WOOD, Finish.WOOD)
	t.sphere(0.1, Works.BRASS, at + Vector3(0, 1.48, 0), Vector3.ONE, Vector3.ZERO, Finish.METAL, 14)
	var one := TinMesh.new()
	one.barrel(0.15, 1.1, Works.BLACK, Vector3(0, 0.55, 0), Vector3.ZERO, Finish.LACQUER, 20)
	one.barrel(0.1, 0.7, Works.BRASS, Vector3(0, -0.3, 0), Vector3.ZERO, Finish.METAL, 18)
	one.barrel(0.07, 0.3, Works.BLACK, Vector3(0, -0.76, 0), Vector3.ZERO, Finish.LACQUER, 14)
	for y: float in [0.02, 1.08]:
		one.ring(0.13, 0.18, Works.BRASS, Vector3(0, y, 0), Vector3.ZERO, Finish.METAL, 22)
	one.cylinder(0.14, 0.14, 0.02, Color(0.2, 0.32, 0.5), Vector3(0, 1.09, 0), Vector3.ZERO, Finish.GLOW, 18)
	t.merge(one, at + Vector3(0, 1.62, 0), Vector3(0, 35, -48))


static func _crates(t: TinMesh, at: Vector3) -> void:
	for i in 5:
		var spot := at + Vector3([-0.62, 0.0, 0.62, -0.32, 0.34][i], 0.0 if i < 3 else 0.34, 0.04 * sin(i * 2.0))
		var turn := Vector3(0, 5.0 * sin(i * 1.7), 0)
		var one := TinMesh.new()
		for y: float in [0.05, 0.16, 0.27]:
			for s: float in [-1.0, 1.0]:
				one.box(Vector3(0.58, 0.08, 0.02), WOOD.darkened(0.3 * fposmod(i * 0.37 + y, 0.8)), Vector3(0, y, s * 0.2), Vector3.ZERO, Finish.WOOD)
				one.box(Vector3(0.02, 0.08, 0.4), WOOD, Vector3(s * 0.29, y, 0), Vector3.ZERO, Finish.WOOD)
		if i != 1:
			for k in 6:
				var color: Color = [Color(0.1, 0.17, 0.08), Color(0.2, 0.1, 0.04)][(i + k) % 2]
				var foot := Vector3((k % 3 - 1) * 0.18, 0.03, (k / 3 - 0.5) * 0.18)
				one.cylinder(0.07, 0.07, 0.24, color, foot + Vector3(0, 0.12, 0), Vector3.ZERO, Finish.PLAIN, 10)
				one.cylinder(0.07, 0.025, 0.08, color, foot + Vector3(0, 0.28, 0), Vector3.ZERO, Finish.PLAIN, 10)
				one.cylinder(0.025, 0.025, 0.1, color, foot + Vector3(0, 0.36, 0), Vector3.ZERO, Finish.PLAIN, 8)
		t.merge(one, spot, turn)


static func _cork(t: TinMesh, at: Vector3, turn: Vector3) -> void:
	var one := TinMesh.new()
	one.cylinder(0.24, 0.26, 0.9, Color(0.42, 0.3, 0.18), Vector3(0, 0.45, 0), Vector3.ZERO, Finish.CLOTH, 18)
	for i in 9:
		one.sphere(0.03, Color(0.2, 0.13, 0.08), Vector3(cos(i * 2.4) * 0.245, 0.1 + i * 0.085, sin(i * 2.4) * 0.245), Vector3(1, 1.6, 1), Vector3.ZERO, Finish.CLOTH, 6)
	t.merge(one, at, turn)


## Ausschank aus zwei Korken, einem Brett und einem Dach aus einem Flaschenetikett.
static func _cork_bar(t: TinMesh, at: Vector3) -> void:
	for x: float in [-0.6, 0.6]:
		_cork(t, at + Vector3(x, 0, 0), Vector3(0, x * 60, 0))
		t.box(Vector3(0.05, 1.9, 0.05), WOOD, at + Vector3(x * 1.3, 0.95, -0.3), Vector3.ZERO, Finish.WOOD)
	t.box(Vector3(2.0, 0.06, 0.6), WOOD.lightened(0.04), at + Vector3(0, 0.93, 0), Vector3.ZERO, Finish.WOOD)
	t.box(Vector3(2.1, 0.03, 1.0), Clutter.RED.darkened(0.2), at + Vector3(0, 1.9, 0.02), Vector3(14, 0, 0), Finish.CLOTH)
	for i in 6:
		t.box(Vector3(0.17, 0.034, 1.0), Clutter.PAPER, at + Vector3(-0.87 + i * 0.35, 1.901, 0.02), Vector3(14, 0, 0), Finish.CLOTH)
	for i in 5:
		t.cylinder(0.045, 0.045, 0.15, [Color(0.1, 0.17, 0.08), Color(0.2, 0.1, 0.04)][i % 2], at + Vector3(-0.7 + i * 0.13, 1.035, -0.1), Vector3.ZERO, Finish.PLAIN, 10)
		t.cylinder(0.018, 0.018, 0.1, [Color(0.1, 0.17, 0.08), Color(0.2, 0.1, 0.04)][i % 2], at + Vector3(-0.7 + i * 0.13, 1.15, -0.1), Vector3.ZERO, Finish.PLAIN, 8)
	var light := TinMesh.new()
	Decor.lantern(light, Vector3.ZERO)
	t.merge(light, at + Vector3(0.62, 0.96, 0))


## Öltank auf Beinen mit Rohr, Rad und Pfütze.
static func _tank(t: TinMesh, at: Vector3) -> void:
	t.with_joint(Joint.RIVETS_SIDES, 0.02).with_rust(0.85)
	t.barrel(0.55, 1.9, Works.OCHRE, at + Vector3(0, 1.25, 0), Vector3(0, 0, 90), Finish.LACQUER, 26, 3)
	t.with_joint(Joint.NONE)
	for x: float in [-0.95, 0.95]:
		t.sphere(0.55, Works.OCHRE, at + Vector3(x, 1.25, 0), Vector3(0.3, 1, 1), Vector3.ZERO, Finish.LACQUER, 24)
	for x: float in [-0.5, 0.5]:
		t.ring(0.53, 0.59, Works.IRON, at + Vector3(x, 1.25, 0), Vector3(0, 0, 90), Finish.METAL, 26)
		for z: float in [-0.35, 0.35]:
			t.box(Vector3(0.07, 0.95, 0.07), Works.IRON, at + Vector3(x, 0.46, z), Vector3(z * -18, 0, 0))
	t.pipe([at + Vector3(0.2, 0.72, 0.1), at + Vector3(0.2, 0.45, 0.1), at + Vector3(0.2, 0.42, 0.55), at + Vector3(0.2, 0.26, 0.6)], 0.05, Works.COPPER, Finish.METAL)
	t.with_rust(-1.0)
	t.ring(0.09, 0.13, Clutter.RED, at + Vector3(0.2, 0.62, 0.52), Vector3.ZERO, Finish.LACQUER, 16)
	t.cylinder(0.015, 0.015, 0.2, Works.STEEL, at + Vector3(0.2, 0.52, 0.52), Vector3.ZERO, Finish.METAL, 8)
	for i in 4:
		t.sphere(0.3 - 0.05 * i, Color(0.05, 0.04, 0.035), at + Vector3(0.2 + 0.16 * sin(i * 2.2), 0.004 + 0.001 * i, 0.55 + 0.1 * cos(i * 2.9)), Vector3(1.5, 0.012, 0.8), Vector3.ZERO, Finish.LACQUER, 18)


static func _drums(t: TinMesh, at: Vector3) -> void:
	var barrel := preload("res://app/props/barrel_02.res")
	for i in 3:
		t.prop(barrel, at + Vector3(-0.55 + i * 0.5, 0, 0.12 * (i % 2)), Vector3(0, i * 70, 0), 0.62, [Color(1.6, 0.7, 0.3), Color(0.9, 0.9, 0.8), Color(1.5, 0.5, 0.35)][i])
	t.prop(barrel, at + Vector3(-0.3, 0.56, 0.05), Vector3(0, 20, 0), 0.62, Color(1.2, 0.8, 0.4))
