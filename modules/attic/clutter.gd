class_name Clutter
extends RefCounted
## Was auf einem Dachboden eben herumliegt, in echter Größe neben dem kleinen Zug, dazu die
## Bahnanlagen am Gleis. Je Ecke ein Mesh. Der Test prüft, dass nichts ins Gleis ragt.

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint
const COVERS: Array[Color] = [Color(0.3, 0.1, 0.08), Color(0.13, 0.18, 0.15), Color(0.32, 0.22, 0.12), Color(0.12, 0.13, 0.18), Color(0.22, 0.16, 0.13)]
const PAPER := Color(0.4, 0.325, 0.22)
const IVORY := Color(0.47, 0.39, 0.27)
const EBONY := Color(0.13, 0.1, 0.09)
const RED := Color(0.46, 0.09, 0.07)
const PLANK := Color(0.3, 0.2, 0.13)


static func build(view: Node3D) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	for part: Callable in [_rug, _back_wall_left, _back_wall_right, _game, _book_gate, _left_corner, _right_corner, _front, _line]:
		var t := TinMesh.new()
		part.call(t)
		made.append(t.build(view, Vector3.ZERO, 0.0, Patina.Use.HOUSE))
	return made


## ---- Einzelteile ----

## Buch, flach liegend, Rücken nach +Z. at ist die Mitte der Unterseite.
static func book(t: TinMesh, at: Vector3, size: Vector3, color: Color, turn := 0.0, tilt := 0.0) -> void:
	var one := TinMesh.new()
	var y := size.y / 2.0
	for s: float in [-1.0, 1.0]:
		one.box(Vector3(size.x, 0.05, size.z), color, Vector3(0, y + s * (y - 0.025), 0), Vector3.ZERO, Finish.LEATHER)
	one.box(Vector3(size.x, size.y, 0.06), color, Vector3(0, y, size.z / 2.0), Vector3.ZERO, Finish.LEATHER)
	one.box(Vector3(size.x - 0.12, size.y - 0.09, size.z - 0.1), PAPER.darkened(0.12), Vector3(0, y, -0.02), Vector3.ZERO, Finish.CLOTH)
	for x: float in [-0.34, -0.18, 0.18, 0.34]:
		one.box(Vector3(0.05, size.y + 0.01, 0.05), Works.BRASS.darkened(0.35), Vector3(size.x * x, y, size.z / 2.0 + 0.025), Vector3.ZERO, Finish.METAL)
	t.merge(one, at, Vector3(0, turn, tilt))


static func stack(t: TinMesh, at: Vector3, count: int, seed: int, turn := 0.0) -> float:
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var y := at.y
	for i in count:
		var size := Vector3(random.randf_range(2.3, 3.0), random.randf_range(0.28, 0.62), random.randf_range(1.6, 2.0)) * (1.0 - 0.02 * i)
		book(t, Vector3(at.x + random.randf_range(-0.1, 0.1), y, at.z + random.randf_range(-0.08, 0.08)), size, COVERS[random.randi() % COVERS.size()], turn + random.randf_range(-9.0, 9.0))
		y += size.y
	return y


static func card(t: TinMesh, at: Vector3, turn: Vector3, red: bool, value := 1) -> void:
	var one := TinMesh.new()
	one.box(Vector3(0.86, 0.02, 1.26), IVORY, Vector3.ZERO, Vector3.ZERO, Finish.CLOTH)
	one.box(Vector3(0.74, 0.004, 1.14), Color(0.3, 0.07, 0.06), Vector3(0, -0.0105, 0), Vector3.ZERO, Finish.CLOTH)
	var ink := RED if red else EBONY
	for i in value:
		one.box(Vector3(0.17, 0.006, 0.17), ink, Vector3(0.0 if value < 4 else (0.17 if i % 2 else -0.17), 0.0105, (i - (value - 1) / 2.0) * 0.8 / maxf(value, 2.0)), Vector3(0, 45, 0), Finish.CLOTH)
	for s: float in [-1.0, 1.0]:
		one.box(Vector3(0.09, 0.006, 0.09), ink, Vector3(s * 0.32, 0.0105, s * 0.5), Vector3(0, 45, 0), Finish.CLOTH)
	t.merge(one, at, turn)


static func die(t: TinMesh, at: Vector3, turn: Vector3, size := 0.55) -> void:
	var one := TinMesh.new()
	one.box(Vector3.ONE * size, IVORY, Vector3.ZERO, Vector3.ZERO, Finish.LACQUER)
	var h := size / 2.0
	for k in 5:
		var p: Vector2 = [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2.ZERO][k] * size * 0.27
		one.sphere(size * 0.09, EBONY, Vector3(p.x, h, p.y), Vector3(1, 0.2, 1), Vector3.ZERO, Finish.PLAIN, 8)
		if k < 3:
			one.sphere(size * 0.09, EBONY, Vector3(p.x if k < 2 else 0.0, p.y if k < 2 else 0.0, h), Vector3(1, 1, 0.2), Vector3.ZERO, Finish.PLAIN, 8)
		if k < 2:
			one.sphere(size * 0.09, EBONY, Vector3(h, p.x, p.y), Vector3(0.2, 1, 1), Vector3.ZERO, Finish.PLAIN, 8)
	t.merge(one, at + Vector3(0, h, 0), turn)


static func chips(t: TinMesh, at: Vector3, count: int, color: Color) -> void:
	for i in count:
		var off := Vector3(0.03 * sin(i * 2.7), 0.05 + i * 0.1, 0.03 * cos(i * 1.9))
		t.cylinder(0.46, 0.46, 0.094, color if i % 5 else IVORY.darkened(0.2), at + off, Vector3.ZERO, Finish.LACQUER, 24)
		t.cylinder(0.3, 0.3, 0.1, IVORY.darkened(0.12), at + off, Vector3.ZERO, Finish.LACQUER, 20)


## Schachfigur: gedrechselter Fuß, oben je nach Sorte. "turm", "bauer", "könig".
static func chess(t: TinMesh, at: Vector3, kind: String, color: Color, lying := false, turn := 0.0) -> void:
	var one := TinMesh.new()
	var high: float = {"bauer": 1.25, "turm": 1.5, "könig": 2.3}[kind]
	one.cylinder(0.46, 0.42, 0.16, color, Vector3(0, 0.08, 0), Vector3.ZERO, Finish.WOOD, 22)
	one.cylinder(0.4, 0.24, 0.16, color, Vector3(0, 0.24, 0), Vector3.ZERO, Finish.WOOD, 22)
	one.cylinder(0.24, 0.15, high * 0.52, color, Vector3(0, 0.32 + high * 0.26, 0), Vector3.ZERO, Finish.WOOD, 22)
	var top := 0.32 + high * 0.52
	one.cylinder(0.28, 0.28, 0.07, color, Vector3(0, top, 0), Vector3.ZERO, Finish.WOOD, 22)
	match kind:
		"bauer":
			one.sphere(0.25, color, Vector3(0, top + 0.24, 0), Vector3.ONE, Vector3.ZERO, Finish.WOOD, 18)
		"turm":
			one.cylinder(0.25, 0.32, 0.3, color, Vector3(0, top + 0.17, 0), Vector3.ZERO, Finish.WOOD, 22)
			for i in 5:
				var a := TAU * i / 5.0
				one.box(Vector3(0.16, 0.14, 0.12), color, Vector3(cos(a) * 0.25, top + 0.38, sin(a) * 0.25), Vector3(0, 90 - rad_to_deg(a), 0), Finish.WOOD)
		"könig":
			one.cylinder(0.18, 0.32, 0.5, color, Vector3(0, top + 0.28, 0), Vector3.ZERO, Finish.WOOD, 22)
			one.sphere(0.3, color, Vector3(0, top + 0.52, 0), Vector3(1, 0.45, 1), Vector3.ZERO, Finish.WOOD, 18)
			one.box(Vector3(0.09, 0.36, 0.09), color, Vector3(0, top + 0.78, 0), Vector3.ZERO, Finish.WOOD)
			one.box(Vector3(0.27, 0.09, 0.09), color, Vector3(0, top + 0.82, 0), Vector3.ZERO, Finish.WOOD)
	t.merge(one, at + (Vector3(0, 0.42, 0) if lying else Vector3.ZERO), Vector3(0, turn, 87.0 if lying else 0.0))


static func domino(t: TinMesh, at: Vector3, turn: Vector3) -> void:
	var one := TinMesh.new()
	one.box(Vector3(0.6, 1.2, 0.17), EBONY, Vector3(0, 0.6, 0), Vector3.ZERO, Finish.LACQUER)
	one.box(Vector3(0.5, 0.025, 0.02), IVORY, Vector3(0, 0.6, 0.082), Vector3.ZERO, Finish.PLAIN)
	for p: Vector2 in [Vector2(-0.15, 0.24), Vector2(0.15, 0.42), Vector2(-0.15, 0.78), Vector2(0.15, 0.78), Vector2(-0.15, 1.0), Vector2(0.15, 1.0)]:
		one.sphere(0.05, IVORY, Vector3(p.x, p.y, 0.085), Vector3(1, 1, 0.2), Vector3.ZERO, Finish.PLAIN, 8)
	t.merge(one, at, turn)


## Mantelknopf, die Währung des Hauses.
static func button(t: TinMesh, at: Vector3, size: float, color: Color, tilt := Vector3.ZERO) -> void:
	var one := TinMesh.new()
	one.cylinder(size, size, size * 0.16, color, Vector3.ZERO, Vector3.ZERO, Finish.LACQUER, 24)
	one.ring(size * 0.8, size * 1.02, color.lightened(0.08), Vector3(0, size * 0.07, 0), Vector3.ZERO, Finish.LACQUER, 24)
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		one.cylinder(size * 0.11, size * 0.11, size * 0.17, Color(0.03, 0.025, 0.02), Vector3(p.x * size * 0.22, 0.004, p.y * size * 0.22), Vector3.ZERO, Finish.PLAIN, 6)
	t.merge(one, at + Vector3(0, size * 0.08, 0), tilt)


static func spool(t: TinMesh, at: Vector3, color: Color, turn := Vector3.ZERO) -> void:
	var one := TinMesh.new()
	for y: float in [0.07, 1.03]:
		one.cylinder(0.42, 0.42, 0.14, Color(0.42, 0.3, 0.19), Vector3(0, y, 0), Vector3.ZERO, Finish.WOOD, 22)
	one.barrel(0.32, 0.84, color, Vector3(0, 0.55, 0), Vector3.ZERO, Finish.CLOTH, 20)
	for i in 9:
		one.ring(0.3, 0.345, color.darkened(0.16 * (i % 2)), Vector3(0, 0.18 + i * 0.093, 0), Vector3(3, 0, 0), Finish.CLOTH, 20)
	t.merge(one, at, turn)


## Zeitungsblatt mit Spalten.
static func newspaper(t: TinMesh, at: Vector3, turn: float) -> void:
	var one := TinMesh.new()
	one.box(Vector3(3.6, 0.03, 4.8), PAPER.darkened(0.12), Vector3.ZERO, Vector3.ZERO, Finish.CLOTH)
	one.box(Vector3(3.5, 0.03, 4.7), PAPER.darkened(0.2), Vector3(0.22, -0.008, 0.14), Vector3(0, 5, 0), Finish.CLOTH)
	var ink := Color(0.2, 0.17, 0.14)
	one.box(Vector3(3.0, 0.004, 0.4), ink, Vector3(0, 0.0155, -1.95), Vector3.ZERO, Finish.CLOTH)
	one.box(Vector3(1.4, 0.004, 1.0), ink.lightened(0.12), Vector3(-0.8, 0.0155, -0.85), Vector3.ZERO, Finish.CLOTH)
	for column in 3:
		for row in 21:
			var z := -1.45 + row * 0.18
			if column < 2 and z < -0.2:
				continue
			one.box(Vector3(0.88 - (0.16 if (row * 7 + column * 3) % 4 == 0 else 0.0), 0.004, 0.05), ink.lightened(0.18), Vector3((column - 1) * 1.05, 0.0155, z), Vector3.ZERO, Finish.CLOTH)
	t.merge(one, at, Vector3(0, turn, 0))


static func jar(t: TinMesh, at: Vector3, size: float, color: Color) -> void:
	t.barrel(0.42 * size, 1.1 * size, color, at + Vector3(0, 0.55 * size, 0), Vector3.ZERO, Finish.PLAIN, 16)
	t.cylinder(0.42 * size, 0.34 * size, 0.12 * size, color, at + Vector3(0, 1.16 * size, 0), Vector3.ZERO, Finish.PLAIN, 16)
	t.cylinder(0.37 * size, 0.37 * size, 0.18 * size, Works.IRON, at + Vector3(0, 1.3 * size, 0), Vector3.ZERO, Finish.METAL, 16)
	t.barrel(0.43 * size, 0.42 * size, PAPER.darkened(0.25), at + Vector3(0, 0.55 * size, 0), Vector3.ZERO, Finish.CLOTH, 16)


static func paint_can(t: TinMesh, at: Vector3, color: Color) -> void:
	t.with_rust(0.6).with_joint(Joint.RIVETS_SIDES, 0.03).barrel(0.75, 1.5, Color(0.3, 0.28, 0.26), at + Vector3(0, 0.75, 0), Vector3.ZERO, Finish.LACQUER, 22)
	t.with_joint(Joint.NONE).with_rust(-1.0)
	for y: float in [0.04, 1.46]:
		t.ring(0.7, 0.8, Works.IRON, at + Vector3(0, y, 0), Vector3.ZERO, Finish.METAL, 22)
	t.cylinder(0.7, 0.7, 0.03, color, at + Vector3(0, 1.45, 0), Vector3.ZERO, Finish.LACQUER, 22)
	t.box(Vector3(0.2, 0.8, 0.04), color, at + Vector3(0.1, 1.1, 0.75), Vector3.ZERO, Finish.LACQUER)


## Möbel unter einem Staubtuch: rows sind Halbachsen (x, z) von unten nach oben.
static func sheeted(t: TinMesh, at: Vector3, rows: Array, turn: float) -> void:
	var rings: Array = []
	for row: Array in rows:
		rings.append([Vector3(row[3], row[0], row[4]) if row.size() > 3 else Vector3(0, row[0], 0), row[1], row[2]])
	t.tube(rings, Color(0.3, 0.27, 0.22), Finish.CLOTH, 0.11, 0.12, at, Vector3(0, turn, 0), 60)


static func rope(t: TinMesh, at: Vector3, size: float) -> void:
	for i in 5:
		t.ring(size * 0.72 - 0.03 * i, size * 0.72 - 0.03 * i + 0.2, Color(0.4, 0.31, 0.2).darkened(0.1 * (i % 2)), at + Vector3(0.05 * sin(i * 2.0), -size, 0.12 + i * 0.1), Vector3(90, 0, 14.0 * sin(i * 1.7)), Finish.CLOTH, 26)
	t.cylinder(0.05, 0.05, 0.7, Works.IRON, at + Vector3(0, -0.12, 0.3), Vector3(90, 0, 0), Finish.METAL, 10)


## ---- Ecken ----

## Abgetretener Teppich, der große Farbfleck in der Mitte. Das Gleis läuft darüber.
static func _rug(t: TinMesh) -> void:
	var one := TinMesh.new()
	var half := Vector2(11.5, 7.0)
	var red := Color(0.235, 0.085, 0.068)
	var blue := Color(0.135, 0.12, 0.115)
	var sand := Color(0.3, 0.215, 0.135)
	one.box(Vector3(half.x * 2.0, 0.02, half.y * 2.0), red, Vector3.ZERO, Vector3.ZERO, Finish.CLOTH)
	var frames: Array[Array] = [[0.0, 0.35, blue], [0.42, 0.12, sand], [0.62, 1.15, blue.lightened(0.03)], [1.85, 0.12, sand], [2.1, 0.3, Color(0.22, 0.06, 0.05)]]
	for k in frames.size():
		var edge: float = frames[k][0]
		var wide: float = frames[k][1]
		for s: float in [-1.0, 1.0]:
			one.box(Vector3((half.x - edge) * 2.0, 0.02, wide), frames[k][2], Vector3(0, 0.002 + 0.001 * k, s * (half.y - edge - wide / 2.0)), Vector3.ZERO, Finish.CLOTH)
			one.box(Vector3(wide, 0.02, (half.y - edge - wide) * 2.0), frames[k][2], Vector3(s * (half.x - edge - wide / 2.0), 0.002 + 0.001 * k, 0), Vector3.ZERO, Finish.CLOTH)
	for i in 14:  # Rauten im Rand
		for s: float in [-1.0, 1.0]:
			var x := (i - 6.5) * 1.55
			for k in 2:
				one.box(Vector3(0.62 - 0.32 * k, 0.02, 0.62 - 0.32 * k), [sand, red][k], Vector3(x, 0.009 + 0.001 * k, s * (half.y - 1.2)), Vector3(0, 45, 0), Finish.CLOTH)
			if i < 7:
				for k in 2:
					one.box(Vector3(0.62 - 0.32 * k, 0.02, 0.62 - 0.32 * k), [sand, red][k], Vector3(s * (half.x - 1.2), 0.0095 + 0.001 * k, (i - 3) * 1.45), Vector3(0, 45, 0), Finish.CLOTH)
	for spot: Array in [[Vector3(0, 0, 0), 4.2], [Vector3(-5.6, 0, 0), 2.1], [Vector3(5.6, 0, 0), 2.1]]:
		for k in 4:
			var size: float = spot[1] * (1.0 - 0.23 * k)
			one.box(Vector3(size, 0.02, size), [blue, sand.darkened(0.1), red.darkened(0.15), sand][k], (spot[0] as Vector3) + Vector3(0, 0.012 + 0.0012 * k, 0), Vector3(0, 45, 0), Finish.CLOTH)
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for i in 60:  # abgetretene Stellen, dünn übereinander
		var spot := Vector3(random.randf_range(-10.5, 10.5), 0.0215 + 0.00004 * i, random.randf_range(-6.4, 6.4))
		one.box(Vector3(random.randf_range(0.5, 2.8), 0.004, random.randf_range(0.03, 0.09)), Color(0.27, 0.19, 0.13).darkened(random.randf_range(0.0, 0.4)), spot, Vector3(0, random.randf_range(-3, 3), 0), Finish.CLOTH)
	for i in 70:  # Fransen
		for s: float in [-1.0, 1.0]:
			one.box(Vector3(0.62, 0.012, 0.05), sand.darkened(0.2), Vector3(s * (half.x + 0.28), 0.0, (i - 34.5) * 0.2), Vector3(0, 14.0 * sin(i * 2.3 + s), 0), Finish.CLOTH)
	t.merge(one, Vector3(-1.2, 0.012, 7.4), Vector3(0, -3.0, 0))


static func _shelf(t: TinMesh, at: Vector3, wide: float, deep := 2.0) -> void:
	t.box(Vector3(wide, 0.22, deep), PLANK, at + Vector3(0, -0.11, deep / 2.0), Vector3(0.6, 0, 0.3), Finish.WOOD)
	for s: float in [-0.4, 0.4]:
		t.box(Vector3(0.24, 1.7, 0.2), Works.IRON, at + Vector3(wide * s, -1.0, 0.12), Vector3.ZERO, Finish.METAL)
		t.box(Vector3(0.18, 2.1, 0.12), Works.IRON, at + Vector3(wide * s, -0.95, deep * 0.45), Vector3(48, 0, 0), Finish.METAL)


## Hinten links, über dem Gleis zum Rostfass: Borde mit Einmachgläsern und Farbdosen.
static func _back_wall_left(t: TinMesh) -> void:
	var wall := -20.9
	_shelf(t, Vector3(-36.0, 5.4, wall), 9.0)
	for i in 6:
		jar(t, Vector3(-39.6 + i * 1.15, 5.4, wall + 1.0 + 0.2 * (i % 2)), 1.0 + 0.16 * (i % 3), [Color(0.24, 0.12, 0.05), Color(0.12, 0.15, 0.08), Color(0.28, 0.2, 0.08)][i % 3])
	paint_can(t, Vector3(-32.6, 5.4, wall + 1.05), Color(0.35, 0.1, 0.07))
	_shelf(t, Vector3(-36.6, 8.6, wall), 7.5)
	Decor.case(t, Vector3(-38.3, 8.6, wall + 1.0), Vector3(3.0, 1.0, 1.5), COVERS[2])
	stack(t, Vector3(-34.6, 8.6, wall + 1.1), 3, 5)
	# Säge und Seil
	rope(t, Vector3(-21.7, 7.4, wall), 1.5)
	var saw := TinMesh.new()
	saw.plate([Vector2(-2.3, -0.12), Vector2(2.3, -0.6), Vector2(2.3, 0.6), Vector2(-2.3, 0.35)] as Array[Vector2], 0.05, Works.STEEL, Vector3.ZERO, Vector3.ZERO, Finish.METAL)
	saw.box(Vector3(1.3, 1.5, 0.2), Color(0.36, 0.22, 0.12), Vector3(2.8, 0.05, 0), Vector3(0, 0, 8), Finish.WOOD)
	saw.box(Vector3(0.5, 0.75, 0.22), Color(0.03, 0.025, 0.02), Vector3(2.85, 0.05, 0), Vector3(0, 0, 8), Finish.PLAIN)
	t.merge(saw, Vector3(-21.6, 2.9, wall + 0.2), Vector3(0, 0, 76))
	# Leiter und Bretter, angelehnt
	var ladder := TinMesh.new()
	for s: float in [-1.0, 1.0]:
		ladder.box(Vector3(0.3, 13.0, 0.45), PLANK.lightened(0.05), Vector3(s * 1.4, 6.5, 0), Vector3.ZERO, Finish.WOOD)
	for i in 9:
		ladder.barrel(0.13, 2.8, PLANK.darkened(0.1), Vector3(0, 1.0 + i * 1.4, 0), Vector3(0, 0, 90), Finish.WOOD, 10)
	t.merge(ladder, Vector3(-28.8, 0, wall + 3.0), Vector3(-12.5, 0, 0))
	for i in 3:
		t.box(Vector3(1.4, 12.0 - i, 0.24), PLANK.darkened(0.08 * i), Vector3(-13.2 + i * 0.7, 5.8 - i * 0.5, wall + 1.5 + i * 0.2), Vector3(-11, 0, 2.0 - 3 * i), Finish.WOOD)
	stack(t, Vector3(-11.6, 0, -15.6), 6, 21, 35.0)


## Hinten rechts zwischen Ofen und Schrank: abgedeckter Sessel, Bilder an der Wand, Kanister.
static func _back_wall_right(t: TinMesh) -> void:
	var wall := -20.8
	Decor.picture(t, Vector3(15.6, 7.3, wall + 0.2), Vector2(3.0, 3.8), Vector3.ZERO, 1, true)
	Decor.picture(t, Vector3(3.6, 6.8, wall + 0.2), Vector2(2.6, 3.2), Vector3(0, 0, -5), 0, false)
	sheeted(t, Vector3(17.0, 0, -15.6), [[0.0, 3.8, 3.2], [1.6, 3.4, 2.9], [3.3, 3.2, 2.7], [3.9, 2.9, 2.3, 0.0, -0.2], [4.6, 2.4, 1.0, 0.0, -1.7], [7.4, 2.1, 0.7, 0.0, -2.0], [8.0, 1.5, 0.35, 0.0, -2.0], [8.1, 0.2, 0.05, 0.0, -2.0]], -14.0)
	for i in 3:
		paint_can(t, Vector3(11.8 + i * 1.7, 0, -11.6 - 0.7 * (i % 2)), [Color(0.35, 0.1, 0.07), Color(0.14, 0.2, 0.17), Color(0.4, 0.3, 0.14)][i])
	paint_can(t, Vector3(12.7, 1.52, -11.9), Color(0.13, 0.15, 0.2))
	# Kohlen und Schaufel am Ofen
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in 40:
		var a := random.randf_range(0, TAU)
		var far := sqrt(random.randf()) * 1.7
		t.box(Vector3.ONE * random.randf_range(0.25, 0.55), Color(0.06, 0.055, 0.055), Vector3(12.0 + cos(a) * far, (1.7 - far) * 0.5 + 0.1, -7.2 + sin(a) * far), Vector3(random.randf_range(0, 90), random.randf_range(0, 90), 0), Finish.LACQUER)
	for i in 5:  # Holzscheite
		t.barrel(0.42, 3.4, Color(0.27, 0.18, 0.12), Vector3(-0.4 + (i % 3) * 0.86 + (0.43 if i > 2 else 0.0), 0.42 + (0.74 if i > 2 else 0.0), -9.6), Vector3(90, 5.0 * sin(i * 2.0), 0), Finish.WOOD, 10)
		for s: float in [-1.0, 1.0]:
			t.cylinder(0.41, 0.41, 0.03, Color(0.45, 0.33, 0.2), Vector3(-0.4 + (i % 3) * 0.86 + (0.43 if i > 2 else 0.0), 0.42 + (0.74 if i > 2 else 0.0), -9.6 + s * 1.71), Vector3(90, 0, 0), Finish.WOOD, 10)


## Auf dem Teppich: Hier hat wohl jemand um einen Zug gespielt.
static func _game(t: TinMesh) -> void:
	var at := Vector3(2.4, 0.03, 6.6)
	for row in 3:  # Kartenhaus
		var y := at.y + row * 1.2
		for i in 3 - row:
			var x := at.x + (i - (2 - row) / 2.0) * 1.0
			for s: float in [-1.0, 1.0]:
				card(t, Vector3(x + s * 0.21, y + 0.6, at.z), Vector3(0, 90, 0) + Vector3(90.0 - s * 19.0, 0, 0), (i + row) % 2 == 0, 3 + i)
			if i < 2 - row:
				card(t, Vector3(x + 0.5, y + 1.2, at.z), Vector3(0, 90, 0), i == 1, 5)
	var hand: Array[Array] = [[Vector3(-3.0, 0, 5.4), 24, true, 5], [Vector3(-2.3, 0, 5.9), 8, false, 3], [Vector3(-1.5, 0, 5.7), -14, true, 1], [Vector3(4.9, 0, 8.7), 70, false, 4], [Vector3(-0.6, 0, 8.9), -38, true, 2], [Vector3(5.7, 0, 5.0), 130, true, 4]]
	for i in hand.size():
		card(t, hand[i][0] + Vector3(0, 0.05 + 0.012 * i, 0), Vector3(0, hand[i][1], 0), hand[i][2], hand[i][3])
	chips(t, Vector3(-0.2, 0.03, 4.0), 9, RED)
	chips(t, Vector3(0.85, 0.03, 4.4), 6, Color(0.12, 0.16, 0.14))
	chips(t, Vector3(0.1, 0.03, 5.0), 3, EBONY)
	die(t, Vector3(0.9, 0.03, 9.7), Vector3(0, 24, 0))
	die(t, Vector3(1.9, 0.03, 10.1), Vector3(0, -40, 90))
	chess(t, Vector3(5.6, 0.03, 7.0), "könig", EBONY)
	chess(t, Vector3(6.9, 0.03, 6.0), "bauer", IVORY)
	chess(t, Vector3(4.7, 0.03, 5.6), "turm", IVORY, true, 40.0)
	button(t, Vector3(-3.5, 0.03, 9.9), 0.42, Color(0.4, 0.26, 0.12))
	button(t, Vector3(-2.6, 0.03, 10.3), 0.32, Color(0.14, 0.15, 0.19))
	button(t, Vector3(3.6, 0.03, 9.6), 0.38, RED)


## Tor aus Büchern über dem Gleis.
static func _book_gate(t: TinMesh) -> void:
	var s := 69.2
	var at := TrackPath.point_at(s)
	var along := TrackPath.direction_at(s)
	var turn := -rad_to_deg(atan2(along.y, along.x))
	var side := Vector3(-along.y, 0, along.x)
	var foot := Vector3(at.x, 0, at.y)
	for e: float in [-1.0, 1.0]:
		var y := 0.0
		for i in 6:
			var high := 0.52 + 0.07 * ((i * 3 + int(e)) % 4)
			if i == 5:
				high = 3.35 - y
			book(t, foot + side * e * (2.35 + 0.05 * (i % 2)) + Vector3(0, y, 0), Vector3(2.5 - 0.06 * i, high, 1.9), COVERS[(i * 2 + int(e) + 1) % COVERS.size()], turn + 5.0 * sin(i * 2.1 + e) + (180.0 if e < 0.0 else 0.0))
			y += high
	book(t, foot + Vector3(0, 3.35, 0), Vector3(2.9, 0.6, 6.4), COVERS[0], turn + 2.0)
	book(t, foot + side * 0.5 + Vector3(0, 3.95, 0), Vector3(2.4, 0.42, 1.8), COVERS[2], turn + 28.0)


## Links am Bett: Umzugskram.
static func _left_corner(t: TinMesh) -> void:
	sheeted(t, Vector3(-37.6, 0, -13.6), [[0.0, 3.2, 3.0], [2.0, 2.9, 2.7], [5.4, 2.6, 2.4], [7.4, 2.4, 2.2], [7.9, 1.9, 1.7], [8.0, 0.2, 0.2]], 10.0)
	stack(t, Vector3(-23.6, 0, 3.4), 5, 31, -20.0)
	stack(t, Vector3(-20.6, 0, 1.6), 3, 33, 50.0)
	spool(t, Vector3(-24.6, 0, -1.6), RED.darkened(0.1))
	spool(t, Vector3(-23.4, 0.42, -2.4), Color(0.13, 0.17, 0.2), Vector3(0, 30, 90))
	newspaper(t, Vector3(-17.6, 0.02, -4.4), 38.0)
	chess(t, Vector3(-19.4, 0.0, 6.4), "turm", EBONY)
	_boots(t, Vector3(-25.6, 0, 13.4), -30.0)


## Alte Stiefel, einer ist umgefallen.
static func _boots(t: TinMesh, at: Vector3, turn: float) -> void:
	for k in 2:
		var one := TinMesh.new()
		var hide := Color(0.2, 0.13, 0.09)
		one.tube([[Vector3(0, 0.3, 0.0), 0.72, 0.85], [Vector3(0, 1.0, -0.1), 0.62, 0.8], [Vector3(0, 1.7, -0.25), 0.6, 0.68], [Vector3(0, 3.4, -0.3), 0.75, 0.82], [Vector3(0, 3.42, -0.3), 0.65, 0.72], [Vector3(0, 2.4, -0.3), 0.55, 0.6]], hide, Finish.LEATHER, 0.0, 0.06, Vector3.ZERO, Vector3.ZERO, 26)
		one.sphere(0.72, hide, Vector3(0, 0.55, 1.2), Vector3(0.95, 0.72, 1.45), Vector3.ZERO, Finish.LEATHER, 22)
		one.sphere(0.78, EBONY, Vector3(0, 0.14, 0.75), Vector3(0.96, 0.2, 2.0), Vector3.ZERO, Finish.LEATHER, 22)
		one.box(Vector3(1.2, 0.34, 1.0), EBONY, Vector3(0, 0.17, -0.3), Vector3.ZERO, Finish.LEATHER)
		t.merge(one, at + Vector3(k * 2.2, 0.72 * k, k * 0.6), Vector3(0, turn + 24.0 * k, 88.0 * k))


## Rechts neben der Schleife und am Rand.
static func _right_corner(t: TinMesh) -> void:
	stack(t, Vector3(29.0, 0, 9.4), 7, 51, 70.0)
	stack(t, Vector3(28.4, 0, 13.0), 4, 52, 95.0)
	newspaper(t, Vector3(17.4, 0.02, 13.6), -24.0)
	spool(t, Vector3(26.2, 0, 14.8), Color(0.4, 0.28, 0.13))
	for i in 9:  # Dominosteine, die ersten sind schon gefallen
		var a := 0.13 * i
		var at := Vector3(6.4 + i * 0.86, 0, 13.0 + 1.6 * sin(a * 1.6))
		if i < 3:
			domino(t, at + Vector3(0, 0.07 + 0.05 * i, 0), Vector3(0, 90, 0) + Vector3(76.0 - i * 5.0, 0, 0))
		else:
			domino(t, at, Vector3(0, 90.0 - i * 4.0, 0))


## Vorn am Bildrand, nah an der Kamera: flach, damit nichts den Zug verdeckt.
static func _front(t: TinMesh) -> void:
	newspaper(t, Vector3(-7.4, 0.02, 21.8), 14.0)
	stack(t, Vector3(-3.4, 0, 22.0), 2, 71, -15.0)
	card(t, Vector3(3.2, 0.03, 23.4), Vector3(0, 35, 0), true, 1)
	card(t, Vector3(4.2, 0.045, 23.9), Vector3(0, 12, 0), false, 5)
	die(t, Vector3(1.6, 0, 22.8), Vector3(0, 33, 0))
	button(t, Vector3(5.6, 0, 22.4), 0.4, Color(0.4, 0.26, 0.12))
	button(t, Vector3(-9.8, 0, 9.4), 0.36, Color(0.2, 0.22, 0.17))
	chess(t, Vector3(-15.6, 0, 9.0), "bauer", EBONY, true, 20.0)


## ---- Am Gleis ----

## Telegrafenmasten mit Draht, Kilometersteine und Signale. Nie auf der Seite eines Bahnsteigs.
static func _line(t: TinMesh) -> void:
	var far := 2.05
	var spans: Array[Vector3] = [Vector3(1.0, 19.5, -1.0), Vector3(52.0, 66.5, 1.0), Vector3(105.0, 128.0, -1.0), Vector3(140.0, 151.0, 1.0)]
	for span in spans:
		var count := roundi((span.y - span.x) / 4.6)
		var tops: Array[Vector3] = []
		for i in count + 1:
			var s := lerpf(span.x, span.y, float(i) / count)
			var foot := _beside(s, far * span.z)
			var along := TrackPath.direction_at(s)
			var turn := -rad_to_deg(atan2(along.y, along.x))
			var lean := Vector3(1.6 * sin(i * 2.6), turn, 2.2 * sin(i * 1.7))
			var one := TinMesh.new()
			one.barrel(0.06, 3.4, Color(0.25, 0.17, 0.11), Vector3(0, 1.7, 0), Vector3.ZERO, Finish.WOOD, 10)
			one.cylinder(0.2, 0.12, 0.12, Works.IRON, Vector3(0, 0.06, 0), Vector3.ZERO, Finish.LACQUER, 12)
			for k in 2:
				one.box(Vector3(0.07, 0.07, 0.86 - 0.2 * k), Color(0.25, 0.17, 0.11), Vector3(0, 3.2 - 0.3 * k, 0), Vector3.ZERO, Finish.WOOD)
			for z: float in [-0.36, 0.36]:
				one.cylinder(0.045, 0.03, 0.11, Color(0.5, 0.46, 0.38), Vector3(0, 3.29, z), Vector3.ZERO, Finish.LACQUER, 10)
			t.merge(one, foot, lean)
			tops.append(foot + Vector3(0, 3.31, 0))
		for i in count:
			for z: float in [-0.36, 0.36]:
				var wire: Array[Vector3] = []
				var way := (tops[i + 1] - tops[i]).normalized().cross(Vector3.UP) * z
				for k in 7:
					var share := k / 6.0
					wire.append(tops[i].lerp(tops[i + 1], share) + way + Vector3(0, -0.34 * (1.0 - pow(share * 2.0 - 1.0, 2.0)), 0))
				t.wire(wire, 0.011, Color(0.12, 0.1, 0.09))
	for stop: Array in [[19.2, -1.0], [41.0, 1.0], [79.4, -1.0], [94.8, -1.0], [128.6, -1.0]]:
		_signal(t, stop[0], stop[1])
	for i in 7:
		var s := 9.0 + i * 21.0
		var foot := _beside(s, 1.65 * (1.0 if i % 2 else -1.0))
		t.box(Vector3(0.3, 0.46, 0.16), Color(0.3, 0.27, 0.22), foot + Vector3(0, 0.23, 0), Vector3(3, 20.0 * i, 0), Finish.CLOTH)


static func _beside(s: float, away: float) -> Vector3:
	var at := TrackPath.point_at(s)
	var along := TrackPath.direction_at(s)
	return Vector3(at.x - along.y * away, 0, at.y + along.x * away)


## Flügelsignal vor dem Halt, der Arm zeigt vom Gleis weg.
static func _signal(t: TinMesh, s: float, side: float) -> void:
	var along := TrackPath.direction_at(s)
	var one := TinMesh.new()
	one.with_joint(Joint.RIVETS, 0.012)
	one.box(Vector3(0.34, 0.1, 0.34), Works.BLACK, Vector3(0, 0.05, 0))
	one.with_joint(Joint.NONE)
	for x: float in [-0.07, 0.07]:
		one.box(Vector3(0.035, 2.7, 0.05), Works.IRON, Vector3(x, 1.4, 0))
	for i in 8:
		one.box(Vector3(0.18, 0.025, 0.03), Works.IRON, Vector3(0, 0.3 + i * 0.32, 0), Vector3(0, 0, 38.0 if i % 2 else -38.0))
	one.box(Vector3(0.86, 0.17, 0.03), Color(0.45, 0.1, 0.07), Vector3(0.42 * side, 2.62, 0.05), Vector3(0, 0, 32.0 * side))
	one.box(Vector3(0.09, 0.18, 0.032), IVORY, Vector3(0.62 * side, 2.745, 0.05), Vector3(0, 0, 32.0 * side))
	one.sphere(0.075, Color(0.35, 0.75, 0.4), Vector3(0, 2.36, 0.07), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 12)
	one.disc(0.12, 0.04, Works.BLACK, Vector3(0, 2.36, 0.03), Finish.LACQUER, 16)
	one.cylinder(0.05, 0.0, 0.14, Works.BRASS, Vector3(0, 2.84, 0), Vector3.ZERO, Finish.METAL, 10)
	t.merge(one, _beside(s, 1.65 * side), Vector3(0, -rad_to_deg(atan2(along.y, along.x)) - 90.0, 0))
