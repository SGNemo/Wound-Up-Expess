class_name Decor
extends RefCounted
## Einrichtung der Waggons, in Figurengröße: alles, was nur Stimmung macht. Der Gang
## (z 0,45 bis 1,65) bleibt frei, die Plätze zum Sitzen und Stehen stehen in Lounge. x = +10,9 ist die Seite zur Lok.

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint
const HIDES: Array[Color] = [Color(0.27, 0.16, 0.09), Color(0.2, 0.22, 0.13), Color(0.3, 0.09, 0.07), Color(0.36, 0.25, 0.14), Color(0.15, 0.13, 0.12)]
const PAPER := Color(0.6, 0.52, 0.38)
const DARK_WOOD := Color(0.24, 0.15, 0.1)
const EDGE_Z := 2.62  ## Vordergrund: flach genug, um den Blick auf die Tische nicht zu stören


## Koffer mit Riemen, Ecken und Griff. at ist die Mitte der Unterseite.
static func case(t: TinMesh, at: Vector3, size: Vector3, color: Color, turn := 0.0) -> void:
	var one := TinMesh.new()
	one.box(size, color, Vector3(0, size.y / 2.0, 0), Vector3.ZERO, Finish.LEATHER)
	one.box(Vector3(size.x + 0.012, 0.018, size.z + 0.012), color.darkened(0.55), Vector3(0, size.y * 0.62, 0), Vector3.ZERO, Finish.LEATHER)
	for x: float in [-0.28, 0.28]:
		one.box(Vector3(0.05, size.y + 0.016, size.z + 0.016), color.darkened(0.45), Vector3(size.x * x, size.y / 2.0, 0), Vector3.ZERO, Finish.LEATHER)
		one.box(Vector3(0.07, 0.05, 0.02), Works.BRASS, Vector3(size.x * x, size.y * 0.62, size.z / 2.0 + 0.012), Vector3.ZERO, Finish.METAL)
	for x: float in [-1.0, 1.0]:
		for y: float in [0.03, size.y - 0.03]:
			one.box(Vector3(0.07, 0.07, 0.07), Works.IRON, Vector3(x * (size.x / 2.0 - 0.028), y, size.z / 2.0 - 0.028), Vector3.ZERO, Finish.METAL)
	one.box(Vector3(0.2, 0.03, 0.035), color.darkened(0.5), Vector3(0, size.y * 0.72, size.z / 2.0 + 0.035), Vector3.ZERO, Finish.LEATHER)
	t.merge(one, at, Vector3(0, turn, 0))


## Gepäcknetz unter der Decke, vollgestopft mit dem, was Gäste liegen ließen.
static func rack(from: float, to: float, back: float, random: RandomNumberGenerator) -> TinMesh:
	var t := TinMesh.new()
	var y := 3.02
	var deep := 0.5
	for z: float in [0.12, 0.3, deep]:
		t.pipe([Vector3(from, y, back + z), Vector3(to, y, back + z)], 0.016, Works.IRON, Finish.METAL)
	t.pipe([Vector3(from, y + 0.13, back + deep), Vector3(to, y + 0.13, back + deep)], 0.012, Works.IRON, Finish.METAL)
	var count := ceili((to - from) / 1.3)
	for i in count + 1:
		var x := lerpf(from + 0.04, to - 0.04, float(i) / count)
		t.box(Vector3(0.03, 0.03, deep), Works.IRON, Vector3(x, y - 0.02, back + deep / 2.0), Vector3.ZERO, Finish.METAL)
		t.box(Vector3(0.025, 0.42, 0.025), Works.IRON, Vector3(x, y - 0.17, back + deep * 0.42), Vector3(52, 0, 0), Finish.METAL)
		t.box(Vector3(0.02, 0.15, 0.02), Works.IRON, Vector3(x, y + 0.06, back + deep), Vector3.ZERO, Finish.METAL)
	var x := from + 0.1
	while x < to - 0.7:
		var wide := random.randf_range(0.5, 0.86)
		var high := random.randf_range(0.2, 0.32)
		var color := HIDES[random.randi() % HIDES.size()].lightened(random.randf_range(0.0, 0.08))
		match random.randi() % 5:
			0:  # Hutschachtel
				t.cylinder(0.2, 0.2, 0.24, color, Vector3(x + 0.22, y + 0.14, back + 0.29), Vector3.ZERO, Finish.CLOTH, 18)
				t.cylinder(0.212, 0.212, 0.06, color.darkened(0.4), Vector3(x + 0.22, y + 0.25, back + 0.29), Vector3.ZERO, Finish.CLOTH, 18)
				wide = 0.46
			1:  # Decke, zusammengerollt
				t.barrel(0.13, 0.62, color.lightened(0.05), Vector3(x + 0.32, y + 0.14, back + 0.3), Vector3(0, 0, 90), Finish.CLOTH, 12)
				for e: float in [0.14, 0.5]:
					t.ring(0.125, 0.15, color.darkened(0.6), Vector3(x + e, y + 0.14, back + 0.3), Vector3(0, 0, 90), Finish.LEATHER, 14)
				wide = 0.66
			_:
				case(t, Vector3(x + wide / 2.0, y + 0.015, back + 0.29), Vector3(wide, high, 0.36), color, random.randf_range(-5.0, 5.0))
				if random.randf() < 0.4:
					case(t, Vector3(x + wide / 2.0, y + 0.015 + high, back + 0.27), Vector3(wide * 0.7, 0.14, 0.27), HIDES[random.randi() % HIDES.size()], random.randf_range(-12.0, 12.0))
		x += wide + random.randf_range(0.05, 0.3)
	return t


## Rahmen mit dunklem Bild an einer Wand, die nach +Z schaut.
static func picture(t: TinMesh, at: Vector3, size: Vector2, turn: Vector3, motif: int, gilt: bool) -> void:
	var one := TinMesh.new()
	var frame := Works.BRASS.darkened(0.25) if gilt else DARK_WOOD
	var finish := Finish.METAL if gilt else Finish.WOOD
	one.box(Vector3(size.x, size.y, 0.02), [Color(0.12, 0.1, 0.08), Color(0.1, 0.13, 0.12), Color(0.17, 0.09, 0.07)][motif % 3], Vector3.ZERO, Vector3.ZERO, Finish.CLOTH)
	var w := 0.05
	for s: float in [-1.0, 1.0]:
		one.box(Vector3(size.x + 2.0 * w, w, 0.05), frame, Vector3(0, s * (size.y + w) / 2.0, 0.01), Vector3.ZERO, finish)
		one.box(Vector3(w, size.y, 0.05), frame, Vector3(s * (size.x + w) / 2.0, 0, 0.01), Vector3.ZERO, finish)
	var light := Color(0.5, 0.4, 0.26)
	match motif % 3:
		0:  # Ahnenbild: Schultern, Kopf, Hut
			one.sphere(size.x * 0.34, light.darkened(0.6), Vector3(0, -size.y * 0.42, 0.005), Vector3(1, 0.8, 0.06), Vector3.ZERO, Finish.CLOTH, 12)
			one.sphere(size.x * 0.17, light, Vector3(0, 0.0, 0.012), Vector3(0.8, 1.1, 0.08), Vector3.ZERO, Finish.CLOTH, 12)
			one.box(Vector3(size.x * 0.44, 0.025, 0.012), Works.BLACK, Vector3(0, size.y * 0.15, 0.018), Vector3.ZERO, Finish.CLOTH)
			one.box(Vector3(size.x * 0.27, size.y * 0.16, 0.012), Works.BLACK, Vector3(0, size.y * 0.23, 0.018), Vector3.ZERO, Finish.CLOTH)
		1:  # Lok vor Mond
			one.sphere(size.y * 0.16, light.lightened(0.15), Vector3(size.x * 0.24, size.y * 0.2, 0.01), Vector3(1, 1, 0.05), Vector3.ZERO, Finish.CLOTH, 12)
			one.box(Vector3(size.x * 0.52, size.y * 0.2, 0.012), Works.BLACK, Vector3(-size.x * 0.06, -size.y * 0.16, 0.014), Vector3.ZERO, Finish.CLOTH)
			one.box(Vector3(size.x * 0.17, size.y * 0.36, 0.012), Works.BLACK, Vector3(-size.x * 0.24, -size.y * 0.1, 0.015), Vector3.ZERO, Finish.CLOTH)
			one.box(Vector3(size.x * 0.06, size.y * 0.24, 0.012), Works.BLACK, Vector3(size.x * 0.12, size.y * 0.0, 0.015), Vector3.ZERO, Finish.CLOTH)
			for x: float in [-0.24, -0.06, 0.1]:
				one.disc(size.y * 0.08, 0.012, Works.BLACK, Vector3(size.x * x, -size.y * 0.29, 0.016), Finish.CLOTH, 12)
		2:  # Spielkarte
			one.box(Vector3(size.x * 0.56, size.y * 0.74, 0.01), PAPER, Vector3(0, 0, 0.012), Vector3(0, 0, 6), Finish.CLOTH)
			one.box(Vector3(size.x * 0.22, size.x * 0.22, 0.01), Color(0.4, 0.05, 0.04), Vector3(0, 0, 0.019), Vector3(0, 0, 51), Finish.CLOTH)
	t.merge(one, at, turn)


## Mantel am Haken, an einer Wand, die nach +Z schaut.
static func coat(t: TinMesh, at: Vector3, turn: float, color: Color, hat: bool) -> void:
	var one := TinMesh.new()
	one.tube([[Vector3(0, -1.22, 0.13), 0.24, 0.11], [Vector3(0.01, -0.7, 0.13), 0.21, 0.1], [Vector3(0, -0.24, 0.12), 0.2, 0.09], [Vector3(0, -0.07, 0.1), 0.1, 0.06], [Vector3(0, 0.0, 0.08), 0.03, 0.03]], color, Finish.CLOTH, 0.16, 0.05)
	for s: float in [-1.0, 1.0]:
		one.tube([[Vector3(s * 0.24, -0.84, 0.15), 0.05, 0.06], [Vector3(s * 0.23, -0.5, 0.15), 0.06, 0.065], [Vector3(s * 0.15, -0.16, 0.13), 0.06, 0.06]], color.darkened(0.12), Finish.CLOTH, 0.0, 0.04)
	one.pipe([Vector3(0, 0.03, 0.0), Vector3(0, 0.0, 0.12), Vector3(0, 0.07, 0.15)], 0.014, Works.BRASS, Finish.METAL)
	if hat:
		one.cylinder(0.2, 0.2, 0.02, Works.BLACK, Vector3(0, 0.1, 0.16), Vector3(28, 0, 0), Finish.CLOTH, 18)
		one.cylinder(0.12, 0.1, 0.14, Works.BLACK, Vector3(0, 0.17, 0.2), Vector3(28, 0, 0), Finish.CLOTH, 18)
	t.merge(one, at, Vector3(0, turn, 0))


## Zettelwand: Steckbriefe, Rechnungen, Fahrpläne.
static func notices(t: TinMesh, at: Vector3, turn: float, random: RandomNumberGenerator) -> void:
	var one := TinMesh.new()
	one.box(Vector3(1.24, 0.86, 0.04), Color(0.3, 0.2, 0.12), Vector3.ZERO, Vector3.ZERO, Finish.CLOTH)
	for s: float in [-1.0, 1.0]:
		one.box(Vector3(1.32, 0.05, 0.06), DARK_WOOD, Vector3(0, s * 0.44, 0.0), Vector3.ZERO, Finish.WOOD)
		one.box(Vector3(0.05, 0.86, 0.06), DARK_WOOD, Vector3(s * 0.64, 0, 0.0), Vector3.ZERO, Finish.WOOD)
	for i in 9:
		var size := Vector2(random.randf_range(0.18, 0.3), random.randf_range(0.2, 0.34))
		var spot := Vector3((i % 5 - 2) * 0.23 + random.randf_range(-0.03, 0.03), 0.2 if i < 5 else -0.2, 0.024 + 0.003 * i)
		var tilt := Vector3(0, 0, random.randf_range(-9.0, 9.0))
		one.box(Vector3(size.x, size.y, 0.004), PAPER.darkened(random.randf_range(0.0, 0.35)), spot, tilt, Finish.CLOTH)
		for k in 3:
			one.box(Vector3(size.x * 0.66, 0.012, 0.004), Color(0.16, 0.11, 0.08), spot + Vector3(0, size.y * (0.26 - 0.2 * k), 0.002), tilt, Finish.CLOTH)
		one.sphere(0.014, Works.SCRAP_RED, spot + Vector3(0, size.y * 0.42, 0.008), Vector3.ONE, Vector3.ZERO, Finish.METAL, 6)
	t.merge(one, at, Vector3(0, turn, 0))


## Werkzeug des Heizers am Brett.
static func tools(t: TinMesh, at: Vector3, turn: float) -> void:
	var one := TinMesh.new()
	one.box(Vector3(1.3, 0.92, 0.04), DARK_WOOD.lightened(0.05), Vector3.ZERO, Vector3.ZERO, Finish.WOOD)
	for i in 4:  # Schraubenschlüssel, der Größe nach
		var high := 0.34 + i * 0.1
		var x := -0.5 + i * 0.17
		one.box(Vector3(0.035, high, 0.02), Works.STEEL, Vector3(x, 0.32 - high / 2.0, 0.035), Vector3(0, 0, 2.0 - i), Finish.METAL)
		for e: float in [0.0, -1.0]:
			one.ring(0.022, 0.055, Works.STEEL, Vector3(x, 0.33 + e * high, 0.035), Vector3(90, 0, 0), Finish.METAL, 12)
	one.box(Vector3(0.045, 0.66, 0.035), Color(0.36, 0.25, 0.15), Vector3(0.27, -0.04, 0.05), Vector3.ZERO, Finish.WOOD)
	one.box(Vector3(0.26, 0.1, 0.09), Works.IRON, Vector3(0.27, 0.3, 0.06), Vector3.ZERO, Finish.METAL)
	one.ring(0.1, 0.13, Works.COPPER, Vector3(0.52, 0.2, 0.05), Vector3(90, 0, 0), Finish.METAL, 18)
	one.ring(0.08, 0.12, Works.BLACK, Vector3(0.52, -0.2, 0.05), Vector3(90, 0, 0), Finish.LEATHER, 18)
	t.merge(one, at, Vector3(0, turn, 0))


static func clock(t: TinMesh, at: Vector3, turn: float) -> void:
	var one := TinMesh.new()
	one.disc(0.27, 0.09, Works.BRASS, Vector3.ZERO, Finish.METAL, 26)
	one.disc(0.23, 0.02, Color(0.66, 0.6, 0.47), Vector3(0, 0, 0.045), Finish.CLOTH, 26)
	for i in 12:
		var a := TAU * i / 12.0
		one.box(Vector3(0.015, 0.04, 0.006), Works.BLACK, Vector3(sin(a) * 0.19, cos(a) * 0.19, 0.057), Vector3(0, 0, -rad_to_deg(a)), Finish.PLAIN)
	one.box(Vector3(0.018, 0.13, 0.008), Works.BLACK, Vector3(0.045, 0.04, 0.062), Vector3(0, 0, -50), Finish.PLAIN)
	one.box(Vector3(0.012, 0.19, 0.008), Works.BLACK, Vector3(-0.035, 0.08, 0.066), Vector3(0, 0, 22), Finish.PLAIN)
	t.merge(one, at, Vector3(0, turn, 0))


## Stirnwände: vorn wohnt der Heizer, hinten hängt, was Gäste angeht.
static func end_walls(index: int, half: float, random: RandomNumberGenerator) -> TinMesh:
	var t := TinMesh.new()
	var right := half - 0.06
	if index == 0:
		tools(t, Vector3(-right, 1.95, -1.05), 90.0)
		_hook_lantern(t, Vector3(-right + 0.2, 2.55, -0.24))
		t.box(Vector3(0.05, 0.07, 1.7), DARK_WOOD, Vector3(right, 2.16, -0.95), Vector3.ZERO, Finish.WOOD)
		coat(t, Vector3(right - 0.02, 2.16, -0.42), -90.0, Color(0.14, 0.16, 0.22), false)
		coat(t, Vector3(right - 0.02, 2.16, -1.66), -90.0, Color(0.27, 0.17, 0.1), true)
		clock(t, Vector3(right - 0.04, 2.66, 0.95), -90.0)
		clock(t, Vector3(-right + 0.04, 2.66, 0.95), 90.0)
	else:
		notices(t, Vector3(-right + 0.03, 1.9, -1.15), 90.0, random)
		clock(t, Vector3(right - 0.04, 2.66, 0.95), -90.0)
		t.box(Vector3(0.05, 0.07, 2.2), DARK_WOOD, Vector3(-right, 2.16, 0.75), Vector3.ZERO, Finish.WOOD)
		coat(t, Vector3(-right + 0.02, 2.16, 0.0), 90.0, Color(0.3, 0.1, 0.09), true)
		coat(t, Vector3(-right + 0.02, 2.16, 0.62), 90.0, Color(0.36, 0.29, 0.19), false)
		coat(t, Vector3(-right + 0.02, 2.16, 1.34), 90.0, Color(0.15, 0.17, 0.15), true)
	return t


static func _hook_lantern(t: TinMesh, at: Vector3) -> void:
	t.pipe([at + Vector3(-0.2, 0.3, 0), at + Vector3(0, 0.3, 0), at + Vector3(0, 0.2, 0)], 0.014, Works.IRON, Finish.METAL)
	lantern(t, at + Vector3(0, -0.2, 0))


## Sturmlaterne, 40 cm hoch in Figurengröße.
static func lantern(t: TinMesh, at: Vector3) -> void:
	t.cylinder(0.12, 0.1, 0.07, Works.IRON, at + Vector3(0, 0.035, 0), Vector3.ZERO, Finish.LACQUER, 14)
	t.cylinder(0.065, 0.075, 0.18, Color(0.9, 0.46, 0.16), at + Vector3(0, 0.16, 0), Vector3.ZERO, Finish.GLOW, 12)
	t.cylinder(0.1, 0.04, 0.09, Works.IRON, at + Vector3(0, 0.3, 0), Vector3.ZERO, Finish.LACQUER, 14)
	for x: float in [-0.1, 0.1]:
		t.box(Vector3(0.016, 0.3, 0.016), Works.IRON, at + Vector3(x, 0.18, 0), Vector3.ZERO, Finish.METAL)
	t.ring(0.07, 0.085, Works.IRON, at + Vector3(0, 0.38, 0), Vector3(90, 0, 0), Finish.METAL, 14)


## Was vorn an der offenen Kante steht. Gibt dem Raum einen Vordergrund.
static func foreground(index: int) -> TinMesh:
	var t := TinMesh.new()
	var crate := preload("res://app/props/wooden_crate_02.res")
	if index == 0:
		t.prop(crate, Vector3(-7.6, 0.02, EDGE_Z), Vector3(0, 4, 0), 0.62)
		for i in 5:
			_bottle(t, Vector3(-7.87 + i * 0.13, 0.12, EDGE_Z + 0.05 * (i % 2)), i)
		_spittoon(t, Vector3(-3.0, 0.02, EDGE_Z))
		case(t, Vector3(7.6, 0.025, EDGE_Z), Vector3(0.92, 0.27, 0.34), HIDES[0], 3.0)
		case(t, Vector3(7.52, 0.295, EDGE_Z), Vector3(0.66, 0.17, 0.28), HIDES[2], -7.0)
		_papers(t, Vector3(3.6, 0.025, EDGE_Z), 5)
		t.prop(preload("res://app/props/barrel_02.res"), Vector3(10.4, 0.02, 2.4), Vector3(0, 10, 0), 0.62, Color(1.6, 0.7, 0.3))
		lantern(t, Vector3(10.4, 0.57, 2.4))
	else:
		t.prop(crate, Vector3(8.0, 0.02, EDGE_Z), Vector3(0, -6, 0), 0.62)
		_papers(t, Vector3(7.9, 0.24, EDGE_Z), 3)
		case(t, Vector3(9.0, 0.025, EDGE_Z), Vector3(0.8, 0.3, 0.34), HIDES[1], 8.0)
		_spittoon(t, Vector3(3.3, 0.02, EDGE_Z))
		case(t, Vector3(-2.6, 0.025, EDGE_Z), Vector3(0.86, 0.24, 0.34), HIDES[3], -4.0)
		lantern(t, Vector3(-3.6, 0.025, EDGE_Z))
	return t


static func _bottle(t: TinMesh, at: Vector3, i: int) -> void:
	var color: Color = [Color(0.09, 0.14, 0.07), Color(0.2, 0.1, 0.04), Color(0.1, 0.12, 0.12)][i % 3]
	t.cylinder(0.045, 0.045, 0.24, color, at + Vector3(0, 0.12, 0), Vector3.ZERO, Finish.PLAIN, 10)
	t.cylinder(0.045, 0.016, 0.08, color, at + Vector3(0, 0.28, 0), Vector3.ZERO, Finish.PLAIN, 10)
	t.cylinder(0.016, 0.016, 0.09, color, at + Vector3(0, 0.36, 0), Vector3.ZERO, Finish.PLAIN, 8)
	t.cylinder(0.047, 0.047, 0.09, PAPER.darkened(0.2), at + Vector3(0, 0.12, 0), Vector3.ZERO, Finish.CLOTH, 10)


static func _spittoon(t: TinMesh, at: Vector3) -> void:
	t.cylinder(0.12, 0.17, 0.12, Works.BRASS, at + Vector3(0, 0.06, 0), Vector3.ZERO, Finish.METAL, 18)
	t.cylinder(0.17, 0.08, 0.07, Works.BRASS, at + Vector3(0, 0.155, 0), Vector3.ZERO, Finish.METAL, 18)
	t.cylinder(0.08, 0.19, 0.09, Works.BRASS, at + Vector3(0, 0.235, 0), Vector3.ZERO, Finish.METAL, 18)
	t.cylinder(0.165, 0.165, 0.005, Works.BLACK, at + Vector3(0, 0.28, 0), Vector3.ZERO, Finish.PLAIN, 18)


## Zeitungsstapel, mit Schnur gebunden.
static func _papers(t: TinMesh, at: Vector3, count: int) -> void:
	for i in count:
		t.box(Vector3(0.46, 0.045, 0.32), PAPER.darkened(0.1 + 0.12 * (i % 3)), at + Vector3(0.01 * (i % 3), 0.024 + i * 0.047, 0), Vector3(0, [2.0, -5.0, 4.0][i % 3], 0), Finish.CLOTH)
	t.box(Vector3(0.02, count * 0.047 + 0.01, 0.35), Color(0.3, 0.22, 0.14), at + Vector3(0, count * 0.0235, 0), Vector3.ZERO, Finish.CLOTH)


## Verlorenes auf den Dielen: Karten, Kippen, Knöpfe, Flecken. seed je Waggon.
static func litter(index: int) -> TinMesh:
	var t := TinMesh.new()
	var random := RandomNumberGenerator.new()
	random.seed = 40 + index
	for i in 9:  # Öl und verschütteter Schnaps, jeder Fleck aus ein paar Pfützen
		var at := Vector3(random.randf_range(-10.0, 10.0), 0.0262, random.randf_range(-0.3, 1.5))
		for k in 4:
			var off := Vector3(random.randf_range(-0.3, 0.3), 0.0003 * (i * 4 + k), random.randf_range(-0.12, 0.12))
			t.sphere(random.randf_range(0.07, 0.2), Color(0.3, 0.21, 0.145), at + off, Vector3(1.7, 0.004, 0.7), Vector3(0, random.randf_range(-15, 15), 0), Finish.WOOD, 12)
	for i in 24:
		var at := Vector3(random.randf_range(-10.4, 10.4), 0.05, random.randf_range(-0.35, 2.7))
		var turn := Vector3(0, random.randf_range(0, 180), 0)
		if i % 3 == 0:
			t.box(Vector3(0.1, 0.004, 0.15), PAPER.lightened(0.05), at, turn, Finish.CLOTH)
			t.box(Vector3(0.035, 0.004, 0.035), Color(0.35, 0.05, 0.04) if i % 2 else Works.BLACK, at + Vector3(0, 0.002, 0), turn + Vector3(0, 45, 0), Finish.CLOTH)
		else:
			t.barrel(0.011, 0.07, PAPER.darkened(0.15), at, turn + Vector3(90, 0, 0), Finish.CLOTH, 6)
	for i in 6:
		var at := Vector3(random.randf_range(-10.2, 10.2), 0.052, random.randf_range(-0.3, 2.6))
		t.cylinder(0.035, 0.035, 0.012, Works.BRASS.darkened(0.2), at, Vector3.ZERO, Finish.METAL, 12)
	return t


## Lederschlaufen an einer Stange. Hängt an einem Drehpunkt, damit sie mit dem Zug schwingt.
static func straps(from: float, to: float) -> TinMesh:
	var t := TinMesh.new()
	var count := floori((to - from) / 0.82)
	for i in count + 1:
		var x := from + (to - from) * i / count
		t.box(Vector3(0.045, 0.34, 0.014), Color(0.2, 0.12, 0.07), Vector3(x, -0.17, 0), Vector3.ZERO, Finish.LEATHER)
		t.ring(0.055, 0.08, Color(0.26, 0.17, 0.1), Vector3(x, -0.41, 0), Vector3(90, 0, 0), Finish.WOOD, 14)
	return t


## Samtvorhänge zwischen den Fenstern. free: Wandstücke, vor denen schon etwas steht.
static func drapes(half: float, back: float, free: Array) -> TinMesh:
	var t := TinMesh.new()
	var windows := Works.PANES
	var gap := half * 2.0 / windows
	var red := Color(0.46, 0.05, 0.06)
	for i in windows + 1:
		var x := clampf((i - windows / 2.0) * gap, -half + 0.2, half - 0.2)
		if free.any(func(span: Vector2) -> bool: return x > span.x and x < span.y):
			continue
		t.tube([[Vector3(x, 0.98, back + 0.2), 0.3, 0.09], [Vector3(x, 1.4, back + 0.2), 0.15, 0.07], [Vector3(x, 1.9, back + 0.2), 0.32, 0.08], [Vector3(x, 2.36, back + 0.2), 0.4, 0.08]], red, Finish.VELVET, 0.32, 0.0, Vector3.ZERO, Vector3.ZERO, 24)
		t.ring(0.1, 0.13, Works.BRASS, Vector3(x, 1.4, back + 0.2), Vector3.ZERO, Finish.METAL, 16)
		t.cylinder(0.05, 0.015, 0.16, Works.BRASS, Vector3(x + 0.05, 1.27, back + 0.3), Vector3.ZERO, Finish.CLOTH, 8)
	t.pipe([Vector3(-half, 2.4, back + 0.2), Vector3(half, 2.4, back + 0.2)], 0.03, Works.BRASS, Finish.METAL)
	return t


## Wandleuchten mit Messingarm, über den Fenstern zwischen den Tischen.
static func sconce(t: TinMesh, at: Vector3) -> void:
	t.disc(0.09, 0.03, Works.BRASS, at, Finish.METAL, 16)
	for s: float in [-1.0, 1.0]:
		t.pipe([at + Vector3(0, 0, 0.02), at + Vector3(s * 0.1, -0.05, 0.12), at + Vector3(s * 0.16, 0.04, 0.16)], 0.013, Works.BRASS, Finish.METAL)
		t.cylinder(0.05, 0.075, 0.13, Color(0.95, 0.62, 0.32), at + Vector3(s * 0.16, 0.13, 0.16), Vector3.ZERO, Finish.GLOW, 12)


## Palme im Messingkübel, für den Luxuszug.
static func palm(t: TinMesh, at: Vector3, turn := 0.0) -> void:
	var one := TinMesh.new()
	one.cylinder(0.15, 0.22, 0.34, Works.BRASS, Vector3(0, 0.17, 0), Vector3.ZERO, Finish.METAL, 18)
	one.cylinder(0.2, 0.2, 0.01, Color(0.1, 0.07, 0.05), Vector3(0, 0.335, 0), Vector3.ZERO, Finish.CLOTH, 18)
	one.barrel(0.035, 0.6, Color(0.2, 0.14, 0.08), Vector3(0, 0.62, 0), Vector3.ZERO, Finish.WOOD, 8)
	for i in 11:
		var a := TAU * i / 11.0 + 0.2 * (i % 2)
		var out := Vector3(cos(a), 0, sin(a))
		var long := 0.62 + 0.14 * (i % 3)
		var green := Color(0.09, 0.16, 0.07).lightened(0.05 * (i % 3))
		for k in 3:
			var from := 0.02 + k * long / 3.0
			var pitch := 42.0 - k * 38.0 - 8.0 * (i % 2)
			var high: float = 0.92 + [0.1, 0.21, 0.15][k]
			one.box(Vector3(long / 2.6, 0.008, 0.12 - 0.03 * k), green, out * (from + long / 6.0) + Vector3(0, high, 0), Vector3(0, -rad_to_deg(a), pitch), Finish.CLOTH)
	t.merge(one, at, Vector3(0, turn, 0))


## Grammophon auf einem Schränkchen.
static func gramophone(t: TinMesh, at: Vector3, turn: float) -> void:
	var one := TinMesh.new()
	one.box(Vector3(0.72, 0.78, 0.56), DARK_WOOD.lightened(0.06), Vector3(0, 0.39, 0), Vector3.ZERO, Finish.WOOD)
	one.box(Vector3(0.78, 0.04, 0.62), DARK_WOOD, Vector3(0, 0.8, 0), Vector3.ZERO, Finish.WOOD)
	for x: float in [-0.17, 0.17]:
		one.box(Vector3(0.3, 0.6, 0.02), DARK_WOOD.darkened(0.2), Vector3(x, 0.4, 0.285), Vector3.ZERO, Finish.WOOD)
		one.sphere(0.02, Works.BRASS, Vector3(x * 0.3, 0.42, 0.305), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
	one.box(Vector3(0.42, 0.14, 0.4), Color(0.34, 0.2, 0.11), Vector3(0, 0.89, 0), Vector3.ZERO, Finish.WOOD)
	one.cylinder(0.17, 0.17, 0.02, Works.BLACK, Vector3(0, 0.975, 0.02), Vector3.ZERO, Finish.LACQUER, 24)
	one.cylinder(0.05, 0.05, 0.022, Works.SCRAP_RED, Vector3(0, 0.977, 0.02), Vector3.ZERO, Finish.CLOTH, 14)
	one.pipe([Vector3(-0.16, 0.95, -0.16), Vector3(-0.16, 1.22, -0.16), Vector3(-0.08, 1.33, -0.1)], 0.024, Works.BRASS, Finish.METAL)
	one.tube([[Vector3(-0.08, 1.33, -0.1), 0.03, 0.03], [Vector3(0.0, 1.42, 0.0), 0.07, 0.07], [Vector3(0.06, 1.5, 0.1), 0.15, 0.15], [Vector3(0.1, 1.56, 0.17), 0.29, 0.29], [Vector3(0.085, 1.54, 0.145), 0.25, 0.25], [Vector3(0.03, 1.46, 0.05), 0.08, 0.08]], Works.BRASS, Finish.METAL, 0.0, 0.0, Vector3.ZERO, Vector3.ZERO, 20)
	t.merge(one, at, Vector3(0, turn, 0))
