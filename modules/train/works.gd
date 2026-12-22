class_name Works
extends RefCounted
## Baut Lok und Waggon: genietetes Blech, anfangs mit aufgeschweißten Flicken, die beim Ausbau
## verschwinden. -Z ist vorn, Maße in 10 cm, Schienenoberkante = 0.

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint

const BLACK := Color(0.2, 0.19, 0.19)
const IRON := Color(0.36, 0.33, 0.31)
const STEEL := Color(0.62, 0.58, 0.53)
const BRASS := Color(0.8, 0.56, 0.27)
const COPPER := Color(0.75, 0.4, 0.24)
const GLASS := Color(1.0, 0.56, 0.2)
## Bleche vom Schrottplatz
const OCHRE := Color(0.6, 0.45, 0.24)
const SCRAP_RED := Color(0.45, 0.17, 0.12)
const SCRAP_GREEN := Color(0.29, 0.37, 0.33)
const DARK_GLASS := Color(0.05, 0.05, 0.055)

const DRIVER := 0.3  ## Radius der Treibräder
const DRIVERS: Array[float] = [-0.68, -0.02, 0.64]
const PONY := 0.17
const PONIES: Array[float] = [-1.32, 1.36]
const BOILER_Y := 1.03
const BOILER_R := 0.41

static func paint(slot: int) -> Color:
	return [Color(0.23, 0.215, 0.21), Color(0.47, 0.13, 0.11), Color(0.17, 0.25, 0.21), Color(0.3, 0.28, 0.27)][slot]


static func locomotive() -> TinMesh:
	var t := TinMesh.new()
	var chassis := BLACK
	# Rahmen, Umlauf, Pufferbohlen
	t.with_joint(Joint.RIVETS_DOUBLE, 0.013)
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(0.04, 0.2, 3.3), chassis, Vector3(side * 0.3, 0.38, 0))
		t.with_joint(Joint.RIVETS_LEVEL, 0.013)
		t.box(Vector3(0.025, 0.1, 3.42), chassis, Vector3(side * 0.575, 0.66, 0))
		t.with_joint(Joint.RIVETS_DOUBLE, 0.013)
	t.with_joint(Joint.RIVETS, 0.014)
	for i in 5:
		t.box(Vector3(1.17, 0.03, 0.69), IRON, Vector3(0, 0.715 + 0.003 * (i % 2), -1.37 + i * 0.685))
	for end: float in [-1.0, 1.0]:
		t.with_joint(Joint.RIVETS, 0.02)
		t.box(Vector3(1.2, 0.27, 0.07), Color(0.5, 0.12, 0.09), Vector3(0, 0.5, end * 1.73), Vector3(0, 0, 0))
		t.with_joint(Joint.NONE)
		for x: float in [-0.4, 0.4]:
			t.barrel(0.055, 0.14, IRON, Vector3(x, 0.5, end * 1.82), Vector3(90, 0, 0), Finish.LACQUER, 14)
			t.disc(0.1, 0.03, STEEL, Vector3(x, 0.5, end * 1.9), Finish.METAL, 20)
		t.box(Vector3(0.05, 0.05, 0.16), STEEL, Vector3(0, 0.48, end * 1.8), Vector3.ZERO, Finish.METAL)
	# Schienenräumer
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(0.05, 0.34, 0.03), IRON, Vector3(side * 0.42, 0.24, -1.72), Vector3(-14, 0, 0))

	_boiler(t)
	_motion(t)
	_cab(t)
	return t


static func _boiler(t: TinMesh) -> void:
	var y := BOILER_Y
	var r := BOILER_R
	t.with_joint(Joint.RIVETS_SIDES, 0.013)
	var shots: Array[Array] = [[-1.6, -1.17, r + 0.012], [-1.17, -0.62, r], [-0.62, -0.1, r - 0.012], [-0.1, 0.42, r]]
	for i in shots.size():
		var a: float = shots[i][0]
		var b: float = shots[i][1]
		var color: Color = BLACK if i == 0 else paint(0)
		t.drum(shots[i][2], b - a + 0.02, color, Vector3(0, y, (a + b) / 2.0))
	# Spannbänder
	t.with_joint(Joint.NONE)
	for z: float in ([-1.17, -0.62, -0.1, 0.36]):
		t.drum(r + 0.02, 0.05, IRON, Vector3(0, y, z), Finish.LACQUER)
		for side: float in [-1.0, 1.0]:
			t.sphere(0.016, STEEL, Vector3(side * (r + 0.02), y - 0.06, z), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
	# Rauchkammer mit Tür
	t.disc(r + 0.02, 0.03, BLACK, Vector3(0, y, -1.61), Finish.LACQUER, 36)
	for i in 20:
		var angle := TAU * i / 20.0
		t.sphere(0.017, STEEL, Vector3(cos(angle) * (r - 0.025), y + sin(angle) * (r - 0.025), -1.628), Vector3(1, 1, 0.7), Vector3.ZERO, Finish.METAL, 8)
	t.sphere(0.33, BLACK, Vector3(0, y, -1.62), Vector3(1, 1, 0.2), Vector3.ZERO, Finish.LACQUER, 28)
	t.ring(0.31, 0.345, IRON, Vector3(0, y, -1.63), Vector3(90, 0, 0), Finish.METAL, 32)
	for dy: float in [-0.12, 0.12]:
		t.box(Vector3(0.36, 0.035, 0.02), IRON, Vector3(-0.17, y + dy, -1.685), Vector3(0, -10, 0))
	t.ring(0.065, 0.085, BRASS, Vector3(0, y, -1.74), Vector3(90, 0, 0), Finish.METAL, 18)
	for i in 3:
		t.box(Vector3(0.15, 0.014, 0.014), BRASS, Vector3(0, y, -1.74), Vector3(0, 0, i * 60.0), Finish.METAL)
	t.barrel(0.014, 0.1, STEEL, Vector3(0, y, -1.7), Vector3(90, 0, 0), Finish.METAL, 8)
	# Laterne
	t.barrel(0.12, 0.15, BLACK, Vector3(0, y + 0.5, -1.55), Vector3(90, 0, 0), Finish.LACQUER, 20)
	t.ring(0.1, 0.135, BRASS, Vector3(0, y + 0.5, -1.63), Vector3(90, 0, 0), Finish.METAL, 24)
	t.disc(0.1, 0.02, Color(1.0, 0.8, 0.5), Vector3(0, y + 0.5, -1.625), Finish.GLOW)
	t.barrel(0.035, 0.1, BLACK, Vector3(0, y + 0.65, -1.55), Vector3.ZERO, Finish.LACQUER, 10)
	t.box(Vector3(0.1, 0.08, 0.1), BLACK, Vector3(0, y + 0.4, -1.55))
	_chimney(t)
	# Dampfdom und Sandkasten
	var dome := paint(0)
	var finish := Finish.LACQUER
	t.with_joint(Joint.RIVETS_LEVEL, 0.011)
	t.cylinder(0.22, 0.17, 0.06, dome, Vector3(0, y + r - 0.005, -0.36), Vector3.ZERO, finish, 28)
	t.barrel(0.165, 0.2, dome, Vector3(0, y + r + 0.1, -0.36), Vector3.ZERO, finish, 28)
	t.sphere(0.165, dome, Vector3(0, y + r + 0.2, -0.36), Vector3(1, 0.7, 1), Vector3.ZERO, finish, 24)
	t.barrel(0.13, 0.14, paint(0), Vector3(0, y + r + 0.05, -0.85), Vector3.ZERO, Finish.LACQUER, 22)
	t.sphere(0.13, paint(0), Vector3(0, y + r + 0.12, -0.85), Vector3(1, 0.45, 1), Vector3.ZERO, Finish.LACQUER, 20)
	t.with_joint(Joint.NONE)
	# Pfeife und Sicherheitsventil
	for x: float in [-0.07, 0.07]:
		t.barrel(0.022, 0.14, BRASS, Vector3(x, y + r + 0.05, 0.345), Vector3.ZERO, Finish.METAL, 10)
		t.sphere(0.028, BRASS, Vector3(x, y + r + 0.13, 0.345), Vector3(1, 0.8, 1), Vector3.ZERO, Finish.METAL, 10)
	for side: float in [-1.0, 1.0]:
		# Handlauf auf Stützen
		t.pipe([Vector3(side * 0.47, y + 0.16, -1.5), Vector3(side * 0.47, y + 0.16, 0.42)], 0.013, BRASS, Finish.METAL)
		for z: float in [-1.4, -0.9, -0.4, 0.1]:
			t.sphere(0.022, STEEL, Vector3(side * 0.462, y + 0.16, z), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
			t.barrel(0.01, 0.08, STEEL, Vector3(side * 0.425, y + 0.16, z), Vector3(0, 0, 90), Finish.METAL, 6)
		# Leitungen
		t.pipe([Vector3(side * 0.38, y + 0.3, 0.4), Vector3(side * 0.38, y + 0.3, -0.36), Vector3(side * 0.44, y - 0.02, -0.5), Vector3(side * 0.44, y - 0.02, -1.0), Vector3(side * 0.47, 0.72, -1.12)], 0.02, COPPER, Finish.METAL)
		t.pipe([Vector3(side * 0.12, y + r + 0.02, -0.85), Vector3(side * 0.36, y + 0.24, -0.8), Vector3(side * 0.455, y - 0.1, -0.76), Vector3(side * 0.42, 0.5, -0.72)], 0.012, IRON)
		# Luftkessel auf dem Umlauf
		if side > 0.0:
			t.with_joint(Joint.RIVETS_SIDES, 0.009)
			t.drum(0.09, 0.44, paint(1), Vector3(side * 0.49, 0.83, 0.06))
			t.with_joint(Joint.NONE)
			for e: float in [-0.22, 0.22]:
				t.sphere(0.09, paint(1), Vector3(side * 0.49, 0.83, 0.06 + e), Vector3(1, 1, 0.35), Vector3.ZERO, Finish.LACQUER, 14)
			for e: float in [-0.13, 0.13]:
				t.drum(0.096, 0.02, IRON, Vector3(side * 0.49, 0.83, 0.06 + e))


static func _chimney(t: TinMesh) -> void:
	var at := Vector3(0, BOILER_Y + BOILER_R, -1.36)
	t.with_joint(Joint.RIVETS_LEVEL, 0.011)
	t.cylinder(0.2, 0.13, 0.08, BLACK, at + Vector3(0, 0.0, 0), Vector3.ZERO, Finish.LACQUER, 26)
	t.barrel(0.12, 0.42, BLACK, at + Vector3(0, 0.24, 0), Vector3.ZERO, Finish.LACQUER, 26)
	t.with_joint(Joint.NONE)
	t.cylinder(0.12, 0.17, 0.07, BLACK, at + Vector3(0, 0.48, 0), Vector3.ZERO, Finish.LACQUER, 26)
	t.ring(0.13, 0.18, COPPER, at + Vector3(0, 0.52, 0), Vector3.ZERO, Finish.METAL, 28)
	t.ring(0.115, 0.135, IRON, at + Vector3(0, 0.12, 0), Vector3.ZERO, Finish.LACQUER, 26)


## Zylinder, Kreuzkopf, Federn. Die Stangen bewegt die Ansicht.
static func _motion(t: TinMesh) -> void:
	for side: float in [-1.0, 1.0]:
		t.with_joint(Joint.RIVETS_SIDES, 0.01)
		t.drum(0.14, 0.42, paint(1), Vector3(side * 0.53, 0.36, -1.3))
		t.with_joint(Joint.NONE)
		for e: float in [-0.21, 0.21]:
			t.disc(0.15, 0.03, STEEL, Vector3(side * 0.53, 0.36, -1.3 + e), Finish.METAL, 22)
		t.drum(0.075, 0.36, BLACK, Vector3(side * 0.53, 0.55, -1.3))
		t.barrel(0.018, 0.4, STEEL, Vector3(side * 0.53, 0.36, -0.92), Vector3(90, 0, 0), Finish.METAL, 10)
		for y: float in [0.29, 0.43]:
			t.box(Vector3(0.05, 0.022, 0.46), STEEL, Vector3(side * 0.53, y, -0.86), Vector3.ZERO, Finish.METAL)
		for z in DRIVERS:
			for k in 4:
				t.box(Vector3(0.05, 0.014, 0.34 - k * 0.07), IRON, Vector3(side * 0.34, 0.62 - k * 0.016, z), Vector3.ZERO, Finish.METAL)
			t.box(Vector3(0.06, 0.1, 0.1), IRON, Vector3(side * 0.33, 0.33, z))
		# Trittstufen
		for k in 2:
			t.box(Vector3(0.12, 0.02, 0.24), IRON, Vector3(side * 0.57, 0.26 + k * 0.2, 1.02))
		for z: float in [0.9, 1.14]:
			t.box(Vector3(0.015, 0.45, 0.03), IRON, Vector3(side * 0.61, 0.45, z))


static func _cab(t: TinMesh) -> void:
	var body := paint(1)
	var x := 0.55
	var front := 0.42
	var back := 1.34
	var middle := (front + back) / 2.0
	var floor_y := 0.73
	var sill := 1.24
	var top := 1.86
	var joint := Joint.RIVETS
	t.with_joint(joint, 0.012)
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(0.03, sill - floor_y, back - front), body, Vector3(side * x, (sill + floor_y) / 2.0, middle))
		t.box(Vector3(0.03, 0.17, back - front), body, Vector3(side * x, top - 0.085, middle))
		t.with_joint(Joint.NONE)
		for z: float in [front + 0.05, middle, back - 0.05]:
			t.box(Vector3(0.034, top - sill, 0.1 if z != middle else 0.07), body, Vector3(side * x, (sill + top) / 2.0, z))
		for z: float in [front + 0.255, back - 0.255]:
			_window(t, Vector3(side * x, 1.465, z), Vector2(0.31, 0.44), side)
		t.box(Vector3(0.07, 0.03, back - front + 0.04), BRASS, Vector3(side * (x + 0.01), sill, middle), Vector3.ZERO, Finish.METAL)
		t.with_joint(joint, 0.012)
		# Kohlenkasten
		t.box(Vector3(0.03, 0.62, 0.36), body, Vector3(side * x, 1.04, 1.52))
	t.box(Vector3(1.08, 0.62, 0.03), body, Vector3(0, 1.04, 1.7))
	t.box(Vector3(1.08, sill - floor_y + 0.1, 0.03), body, Vector3(0, (sill + floor_y) / 2.0, front))
	t.box(Vector3(1.08, sill - floor_y + 0.1, 0.03), body, Vector3(0, (sill + floor_y) / 2.0 + 0.05, back))
	t.with_joint(Joint.NONE)
	for z: float in [front, back]:
		t.box(Vector3(1.08, 0.2, 0.03), body, Vector3(0, top - 0.1, z))
		for px: float in [-0.5, 0.0, 0.5]:
			t.box(Vector3(0.1, top - sill, 0.034), body, Vector3(px, (sill + top) / 2.0, z))
		t.box(Vector3(1.0, 0.4, 0.012), GLASS.darkened(0.35), Vector3(0, 1.5, z), Vector3.ZERO, Finish.GLOW)
	# Kohlen
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for i in 46:
		var s := random.randf_range(0.06, 0.12)
		t.box(Vector3(s, s * 0.8, s), Color(0.07, 0.065, 0.065), Vector3(random.randf_range(-0.47, 0.47), 1.32 + random.randf_range(0, 0.08), random.randf_range(1.38, 1.65)), Vector3(random.randf() * 90, random.randf() * 90, 20), Finish.PLAIN)
	# Dach
	t.with_joint(Joint.RIVETS, 0.012)
	for k in 2:
		for half: Array in [[14, 90], [166, 90]]:
			t.curved(Vector2(0.7, 0.2), 0.6, half[0], half[1], BLACK, Vector3(0, top - 0.03, middle - 0.29 + k * 0.58), Finish.LACQUER, 8)
	t.with_joint(Joint.NONE)
	for side: float in [-1.0, 1.0]:
		t.pipe([Vector3(side * 0.69, top + 0.015, middle - 0.6), Vector3(side * 0.69, top + 0.015, middle + 0.6)], 0.014, IRON)
	for z: float in [front, back]:
		for half: Array in [[14, 90], [166, 90]]:
			t.curved(Vector2(0.55, 0.17), 0.03, half[0], half[1], body, Vector3(0, top - 0.02, z))


## Fenster mit Rahmen, Sprossen und Glut dahinter.
static func _window(t: TinMesh, at: Vector3, size: Vector2, side: float, lit := true, dim := 0.0) -> void:
	var frame := IRON
	var finish := Finish.LACQUER
	t.box(Vector3(0.008, size.y, size.x), GLASS.darkened(dim) if lit else DARK_GLASS, at, Vector3.ZERO, Finish.GLOW if lit else Finish.PLAIN)
	for dy: float in [-0.5, 0.5]:
		t.box(Vector3(0.05, 0.026, size.x + 0.03), frame, at + Vector3(side * 0.012, dy * size.y, 0), Vector3.ZERO, finish)
	for dz: float in [-0.5, 0.5]:
		t.box(Vector3(0.05, size.y, 0.026), frame, at + Vector3(side * 0.012, 0, dz * size.x), Vector3.ZERO, finish)
	t.box(Vector3(0.022, size.y, 0.013), frame, at + Vector3(side * 0.01, 0, 0), Vector3.ZERO, finish)
	t.box(Vector3(0.022, 0.013, size.x), frame, at + Vector3(side * 0.01, size.y * 0.18, 0), Vector3.ZERO, finish)


## Zierlinien wie auf altem Blechspielzeug, aufgemalt und darum hauchdünn.
static func _lines(t: TinMesh, at: Vector3, size: Vector2, side: float, color := Color(0.85, 0.66, 0.34)) -> void:
	for inset: Array in [[0.0, 0.012], [0.035, 0.005]]:
		var w: float = inset[1]
		var half: Vector2 = size / 2.0 - Vector2.ONE * inset[0]
		for d: float in [-1.0, 1.0]:
			t.box(Vector3(0.003, w, half.x * 2.0), color, at + Vector3(side * 0.001, d * half.y, 0))
			t.box(Vector3(0.003, half.y * 2.0, w), color, at + Vector3(side * 0.001, 0, d * half.x))


## Rad mit Spurkranz, Speichen und Gegengewicht. x zeigt nach außen.
static func wheel(radius: float, color: Color, spokes: int, heavy := false) -> TinMesh:
	var t := TinMesh.new()
	for side: float in [-1.0, 1.0]:
		var x := side * 0.42
		t.barrel(radius, 0.075, STEEL, Vector3(x, 0, 0), Vector3(0, 0, 90), Finish.METAL, 32)
		t.ring(radius * 0.84, radius * 1.0, color, Vector3(x + side * 0.012, 0, 0), Vector3(0, 0, 90), Finish.LACQUER, 32)
		t.ring(radius * 0.96, radius * 1.1, STEEL, Vector3(x - side * 0.04, 0, 0), Vector3(0, 0, 90), Finish.METAL, 32)
		for i in spokes:
			var a := TAU * i / spokes
			t.box(Vector3(0.03, radius * 0.86, 0.026), color, Vector3(x, cos(a) * radius * 0.45, sin(a) * radius * 0.45), Vector3(rad_to_deg(a), 0, 0))
		t.cylinder(0.05, 0.05, 0.12, color, Vector3(x, 0, 0), Vector3(0, 0, 90), Finish.LACQUER, 14)
		t.cylinder(0.022, 0.022, 0.15, STEEL, Vector3(x, 0, 0), Vector3(0, 0, 90), Finish.METAL, 10)
		if heavy:
			t.box(Vector3(0.04, 0.09, 0.26), color, Vector3(x, -radius * 0.66, 0))
			t.cylinder(0.04, 0.04, 0.12, color, Vector3(x + side * 0.02, radius * 0.46, 0), Vector3(0, 0, 90), Finish.LACQUER, 12)
	t.cylinder(0.03, 0.03, 0.84, IRON, Vector3.ZERO, Vector3(0, 0, 90), Finish.METAL, 10)
	return t


## Kuppelstange beider Seiten, Nullpunkt = Kurbelzapfen des mittleren Rads.
static func rods() -> TinMesh:
	var t := TinMesh.new()
	for side: float in [-1.0, 1.0]:
		var x := side * 0.53
		t.box(Vector3(0.03, 0.055, DRIVERS[2] - DRIVERS[0]), STEEL, Vector3(x, 0, 0), Vector3.ZERO, Finish.METAL)
		for z: float in DRIVERS:
			t.cylinder(0.052, 0.052, 0.05, STEEL, Vector3(x, 0, z - DRIVERS[1]), Vector3(0, 0, 90), Finish.METAL, 16)
			t.cylinder(0.025, 0.025, 0.07, BRASS, Vector3(x, 0, z - DRIVERS[1]), Vector3(0, 0, 90), Finish.METAL, 12)
	return t


static func bogie() -> TinMesh:
	var t := TinMesh.new()
	var chassis := BLACK
	t.box(Vector3(0.66, 0.08, 0.3), chassis, Vector3(0, 0.33, 0))
	for side: float in [-1.0, 1.0]:
		t.with_joint(Joint.RIVETS_LEVEL, 0.011)
		t.box(Vector3(0.03, 0.12, 0.98), chassis, Vector3(side * 0.52, 0.3, 0))
		t.with_joint(Joint.NONE)
		for z: float in [-0.3, 0.3]:
			t.box(Vector3(0.08, 0.13, 0.13), IRON, Vector3(side * 0.55, 0.2, z))
			t.box(Vector3(0.02, 0.07, 0.08), STEEL, Vector3(side * 0.595, 0.2, z), Vector3.ZERO, Finish.METAL)
		for k in 4:
			t.box(Vector3(0.05, 0.014, 0.42 - k * 0.09), STEEL, Vector3(side * 0.56, 0.36 - k * 0.017, 0), Vector3.ZERO, Finish.METAL)
	return t


## ---- Waggon ----

const LENGTH := 6.2
const WIDTH := 1.46
const FLOOR := 0.47
const TOP := 1.66
const WINDOWS := 11
const PANES := 13  ## Fenster in der Rückwand innen


static func underframe(t: TinMesh) -> void:
	var chassis := BLACK
	t.with_joint(Joint.RIVETS_DOUBLE, 0.013)
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(0.05, 0.15, LENGTH + 0.06), chassis, Vector3(side * (WIDTH / 2.0 - 0.01), FLOOR - 0.045, 0))
		t.with_joint(Joint.NONE)
		# Sprengwerk
		var x := side * (WIDTH / 2.0 - 0.1)
		t.pipe([Vector3(x, FLOOR - 0.1, -1.6), Vector3(x, 0.17, -0.85), Vector3(x, 0.17, 0.85), Vector3(x, FLOOR - 0.1, 1.6)], 0.016, IRON)
		for z: float in [-0.85, 0.0, 0.85]:
			t.box(Vector3(0.03, 0.24, 0.03), IRON, Vector3(x, 0.29, z))
		t.with_joint(Joint.RIVETS, 0.01)
		t.box(Vector3(0.2, 0.19, 0.56), paint(1), Vector3(side * 0.48, 0.29, -0.4 * side))
		t.with_joint(Joint.RIVETS_SIDES, 0.01)
		t.drum(0.09, 0.34, IRON, Vector3(side * 0.46, 0.28, 0.24 * side))
		t.drum(0.09, 0.34, IRON, Vector3(side * 0.46, 0.28, 0.62 * side))
		t.with_joint(Joint.RIVETS_DOUBLE, 0.013)
	t.with_joint(Joint.RIVETS, 0.016)
	for end: float in [-1.0, 1.0]:
		t.box(Vector3(WIDTH, 0.17, 0.06), IRON, Vector3(0, FLOOR - 0.05, end * (LENGTH / 2.0 + 0.05)))
		for x: float in [-0.4, 0.4]:
			t.barrel(0.05, 0.1, IRON, Vector3(x, FLOOR - 0.04, end * (LENGTH / 2.0 + 0.12)), Vector3(90, 0, 0), Finish.LACQUER, 12)
			t.disc(0.09, 0.025, STEEL, Vector3(x, FLOOR - 0.04, end * (LENGTH / 2.0 + 0.18)), Finish.METAL, 18)
	t.with_joint(Joint.NONE)
	t.box(Vector3(WIDTH - 0.04, 0.05, LENGTH), BLACK, Vector3(0, FLOOR - 0.03, 0))


static func ends(t: TinMesh, coat: Color) -> void:
	t.with_joint(Joint.RIVETS, 0.013)
	for end: float in [-1.0, 1.0]:
		var z := end * (LENGTH / 2.0 - 0.015)
		for x: float in [-0.47, 0.47]:
			t.box(Vector3(WIDTH / 2.0 - 0.23, TOP - FLOOR, 0.03), coat, Vector3(x, (TOP + FLOOR) / 2.0, z))
		t.box(Vector3(0.44, TOP - FLOOR, 0.03), paint(0), Vector3(0, (TOP + FLOOR) / 2.0, z + end * 0.012))
		for half: Array in [[2, 90], [178, 90]]:
			t.curved(Vector2(WIDTH / 2.0 - 0.02, 0.2), 0.03, half[0], half[1], coat, Vector3(0, TOP, z))
		t.box(Vector3(WIDTH - 0.1, 0.2, 0.02), coat, Vector3(0, TOP + 0.02, z))
		for x: float in [-0.27, 0.27]:
			t.pipe([Vector3(x, FLOOR + 0.1, z + end * 0.05), Vector3(x, TOP - 0.2, z + end * 0.05)], 0.012, BRASS, Finish.METAL)


static func side_wall(t: TinMesh, boards: TinMesh, side: float, coat: Color, nailed: Array) -> void:
	var x := side * (WIDTH / 2.0 - 0.02)
	var gap := LENGTH / WINDOWS
	var sill := 0.99
	var head := 1.45
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var dims: Array[float] = [0.05, 0.5, 0.25, 0.0, 0.4, 0.45, 0.12, 0.3, 0.55, 0.1, 0.35]
	# Zwei Reihen überlappender Bleche, Nieten ringsum, Winkel auf jedem Stoß
	t.with_joint(Joint.RIVETS, 0.013)
	for i in WINDOWS:
		var z := (i - 5) * gap
		var color := coat.darkened(random.randf_range(0.0, 0.18))
		t.box(Vector3(0.03, sill - FLOOR + 0.01, gap + 0.02), color, Vector3(x + side * 0.004 * (i % 2), (sill + FLOOR) / 2.0, z))
	t.with_joint(Joint.RIVETS_LEVEL, 0.012)
	for i in 3:
		t.box(Vector3(0.03, TOP - head, LENGTH / 3.0), paint(0), Vector3(x + side * 0.003 * (i % 2), (TOP + head) / 2.0, (i - 1) * LENGTH / 3.0))
	t.with_joint(Joint.RIVETS_SIDES, 0.011)
	for i in WINDOWS + 1:
		t.box(Vector3(0.036, head - sill, 0.16), coat.darkened(0.12), Vector3(x, (head + sill) / 2.0, clampf((i - 5.5) * gap, -LENGTH / 2.0 + 0.08, LENGTH / 2.0 - 0.08)))
	t.with_joint(Joint.RIVETS_LEVEL, 0.01)
	t.box(Vector3(0.055, 0.05, LENGTH + 0.03), IRON, Vector3(x + side * 0.008, sill, 0))
	t.box(Vector3(0.05, 0.045, LENGTH + 0.03), IRON, Vector3(x + side * 0.006, head, 0))
	t.with_joint(Joint.RIVETS_SIDES, 0.01)
	for i in WINDOWS + 1:
		t.box(Vector3(0.05, sill - FLOOR, 0.055), IRON, Vector3(x + side * 0.004, (sill + FLOOR) / 2.0, clampf((i - 5.5) * gap, -LENGTH / 2.0 + 0.027, LENGTH / 2.0 - 0.027)))
	t.with_joint(Joint.NONE)
	for i in WINDOWS:
		_window(t, Vector3(x, (head + sill) / 2.0, (i - 5) * gap), Vector2(gap - 0.16, head - sill - 0.05), side, true, dims[i])
	t.with_joint(Joint.NONE, 0.012)
	for i: int in nailed:
		for k in 3:
			boards.box(Vector3(0.024, 0.11, gap + 0.06), Color(0.42, 0.32, 0.24).lightened(0.05 * k), Vector3(x + side * 0.05, 1.08 + k * 0.135, (i - 5) * gap), Vector3([6, -5, 3][k], 0, 0), Finish.WOOD)
			for e: float in [-0.24, 0.24]:
				boards.sphere(0.012, IRON, Vector3(x + side * 0.064, 1.08 + k * 0.135 - e * sin(deg_to_rad([6, -5, 3][k])), (i - 5) * gap + e), Vector3.ONE, Vector3.ZERO, Finish.METAL, 6)


static func roof(t: TinMesh) -> void:
	var span := Vector2(WIDTH / 2.0 + 0.055, 0.25)
	var random := RandomNumberGenerator.new()
	random.seed = 21
	t.with_joint(Joint.RIVETS, 0.013)
	var sheets := 9
	for k in sheets:
		for half: Array in [[0, 90], [180, 90]]:
			var color := (BLACK.lightened(random.randf_range(0.0, 0.1)))
			t.curved(span + Vector2.ONE * 0.006 * (k % 2), LENGTH / sheets + 0.05, half[0], half[1], color, Vector3(0, TOP - 0.01, (k - (sheets - 1) / 2.0) * (LENGTH + 0.14) / sheets), Finish.LACQUER, 10)
	# Oberlichtaufbau
	t.with_joint(Joint.RIVETS_LEVEL, 0.01)
	var up := TOP + 0.21
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(0.03, 0.17, LENGTH - 0.5), paint(1), Vector3(side * 0.29, up + 0.05, 0))
		for i in 14:
			t.box(Vector3(0.012, 0.075, 0.24), GLASS.darkened([0.2, 0.6, 0.35, 0.7, 0.15, 0.5, 0.3, 0.65, 0.4][i % 9]), Vector3(side * 0.304, up + 0.065, (i - 6.5) * 0.4), Vector3.ZERO, Finish.GLOW)
	for end: float in [-1.0, 1.0]:
		t.box(Vector3(0.6, 0.17, 0.03), paint(1), Vector3(0, up + 0.05, end * (LENGTH / 2.0 - 0.25)))
	t.with_joint(Joint.RIVETS, 0.012)
	for k in 3:
		for half: Array in [[0, 90], [180, 90]]:
			t.curved(Vector2(0.36, 0.09), (LENGTH - 0.4) / 3.0 + 0.02, half[0], half[1], BLACK, Vector3(0, up + 0.13, (k - 1) * (LENGTH - 0.4) / 3.0), Finish.LACQUER, 6)
	t.with_joint(Joint.NONE)
	var crest := TOP + (0.43)
	# Lüfter und Ofenrohr
	for z: float in [-1.75, -0.65, 0.75, 1.55, 2.4]:
		t.barrel(0.05, 0.1, IRON, Vector3(-0.1, crest + 0.03, z), Vector3.ZERO, Finish.LACQUER, 14)
		t.cylinder(0.1, 0.05, 0.05, IRON, Vector3(-0.1, crest + 0.1, z), Vector3.ZERO, Finish.METAL, 16)
	t.with_joint(Joint.RIVETS_LEVEL, 0.009)
	t.barrel(0.065, 0.5, IRON, Vector3(-0.45, TOP + 0.38, -2.41), Vector3(3, 0, 5), Finish.LACQUER, 16)
	t.with_joint(Joint.NONE)
	t.cylinder(0.12, 0.03, 0.07, IRON, Vector3(-0.47, TOP + 0.67, -2.42), Vector3(3, 0, 5), Finish.LACQUER, 16)
	# Dachrinne
	for side: float in [-1.0, 1.0]:
		t.pipe([Vector3(side * span.x, TOP - 0.01, -LENGTH / 2.0 - 0.06), Vector3(side * span.x, TOP - 0.01, LENGTH / 2.0 + 0.06)], 0.018, IRON, Finish.LACQUER)
	# Schildträger
	for z: float in [-1.3, 0.0, 1.3]:
		t.box(Vector3(0.024, 0.52, 0.024), IRON, Vector3(0.12, crest + 0.22, z * 1.06))
		t.pipe([Vector3(-0.2, crest, z * 1.06), Vector3(0.12, crest + 0.36, z * 1.06)], 0.01, IRON)
	for y: float in [0.06, 0.48]:
		t.box(Vector3(0.024, 0.024, 3.0), IRON, Vector3(0.12, crest + y, 0))


## ---- Innenraum, Maße in Figurengröße, +Z ist die offene Seite ----

static func interior(room: TinMesh, nailed: TinMesh, half: float, back: float, front: float, random: RandomNumberGenerator, low: Color, has_back_door: bool) -> void:
	var top := 3.62
	var wide := half * 2.0
	# Boden
	var plank := (front - back) / 17.0
	for row in 17:
		var z := back + (row + 0.5) * plank
		var from := -half
		while from < half:
			var to := minf(half, from + random.randf_range(2.2, 4.6))
			var color := Color(0.44, 0.31, 0.21).darkened(random.randf_range(0.0, 0.35))
			room.box(Vector3(to - from - 0.02, 0.05, plank - 0.012), color, Vector3((from + to) / 2.0, 0.0, z), Vector3.ZERO, Finish.WOOD)
			from = to
	var windows := PANES
	var gap := wide / windows
	var high := Color(0.46, 0.33, 0.25)
	# Rückwand
	for i in windows:
		var x := (i - (windows - 1) / 2.0) * gap
		var plate_low: Color = low
		var plate_high: Color = high
		var finish := Finish.METAL if plate_low == STEEL else Finish.LACQUER
		room.with_joint(Joint.RIVETS, 0.032)
		room.box(Vector3(gap + 0.03, 1.05, 0.07), plate_low, Vector3(x, 0.525, back + 0.006 * (i % 2)), Vector3(0, 0, 0.0), finish)
		room.box(Vector3(gap + 0.03, top - 2.2, 0.07), plate_high, Vector3(x, (top + 2.2) / 2.0, back + 0.006 * (i % 2)))
		room.with_joint(Joint.NONE)
		# Fenster in die Nacht
		room.box(Vector3(gap - 0.4, 1.2, 0.02), Color(0.045, 0.07, 0.11), Vector3(x, 1.65, back - 0.01), Vector3.ZERO, Finish.GLOW)
		var frame := IRON
		var shine := Finish.LACQUER
		for dx: float in [-0.5, 0.0, 0.5]:
			room.box(Vector3(0.06, 1.22, 0.08), frame, Vector3(x + dx * (gap - 0.4), 1.65, back + 0.04), Vector3.ZERO, shine)
		for y: float in [1.07, 1.9, 2.24]:
			room.box(Vector3(gap - 0.36, 0.055, 0.08), frame, Vector3(x, y, back + 0.045), Vector3.ZERO, shine)
		if i % 3 != 0:
			for k in 4:
				nailed.box(Vector3(gap - 0.06, 0.25, 0.05), Color(0.46, 0.35, 0.26).darkened(random.randf_range(0.0, 0.3)), Vector3(x, 1.26 + k * 0.275, back + 0.11), Vector3(0, 0, [5, -4, 2, -6][(k + i) % 4]), Finish.WOOD)
				for e: float in [-0.7, 0.7]:
					nailed.sphere(0.025, IRON, Vector3(x + e, 1.26 + k * 0.275 + e * sin(deg_to_rad([5, -4, 2, -6][(k + i) % 4])), back + 0.137), Vector3(1, 1, 0.6), Vector3.ZERO, Finish.METAL, 8)
	for i in windows + 1:
		var x := clampf((i - windows / 2.0) * gap, -half + 0.05, half - 0.05)
		room.with_joint(Joint.RIVETS_SIDES, 0.028)
		room.box(Vector3(0.44, 1.2, 0.07), high, Vector3(x, 1.65, back + 0.004))
		# Spanten, oben als Bogen nach vorn gezogen
		room.with_joint(Joint.RIVETS_SIDES, 0.026)
		room.box(Vector3(0.17, top, 0.05), IRON, Vector3(x, top / 2.0, back + 0.075))
		room.with_joint(Joint.NONE)
		room.box(Vector3(0.05, top, 0.13), IRON, Vector3(x, top / 2.0, back + 0.1), Vector3.ZERO, Finish.LACQUER)
		for k in 4:
			var a := deg_to_rad(12.0 + k * 22.0)
			room.box(Vector3(0.06, 0.42, 0.13), IRON, Vector3(x, top - 0.75 + sin(a) * 0.95, back + 1.02 - cos(a) * 0.95), Vector3(rad_to_deg(a), 0, 0), Finish.LACQUER)
	room.with_joint(Joint.RIVETS_LEVEL, 0.026)
	room.box(Vector3(wide, 0.14, 0.12), IRON, Vector3(0, 1.0, back + 0.05), Vector3.ZERO, Finish.LACQUER)
	room.box(Vector3(wide, 0.16, 0.22), IRON, Vector3(0, top, back + 0.03), Vector3.ZERO, Finish.LACQUER)
	room.box(Vector3(wide, 0.13, 0.1), BLACK, Vector3(0, 0.065, back + 0.06))
	room.with_joint(Joint.NONE)
	# Rohre unter der Decke, mit Schellen, Ventilen und Manometer
	var pipe_finish := Finish.METAL
	room.pipe([Vector3(-half, 2.86, back + 0.27), Vector3(7.9, 2.86, back + 0.27), Vector3(7.9, 2.5, back + 0.27), Vector3(half, 2.5, back + 0.27)], 0.07, COPPER, pipe_finish)
	room.pipe([Vector3(-half, 2.62, back + 0.22), Vector3(half, 2.62, back + 0.22)], 0.036, IRON)
	for i in 13:
		var x := (i - 6) * 1.62 + 0.3
		room.barrel(0.1, 0.07, IRON, Vector3(x, 2.86 if x < 7.9 else 2.5, back + 0.27), Vector3(0, 0, 90), Finish.METAL, 14)
	room.ring(0.09, 0.13, Color(0.5, 0.1, 0.08), Vector3(1.2, 2.86, back + 0.5), Vector3(90, 0, 0), Finish.LACQUER, 20)
	room.cylinder(0.02, 0.02, 0.24, STEEL, Vector3(1.2, 2.86, back + 0.38), Vector3(90, 0, 0), Finish.METAL, 8)
	# Stirnwände und Tür zur Lok
	room.with_joint(Joint.RIVETS, 0.032)
	for side: float in [-1.0, 1.0]:
		for k in 2:
			room.box(Vector3(0.08, 2.9, (-back - 0.1) / 2.0), high.darkened(0.1 * k), Vector3(side * half, 1.45, back * (0.25 + 0.5 * k)))
		room.with_joint(Joint.RIVETS_SIDES, 0.028)
		room.box(Vector3(0.16, 2.95, 0.2), IRON, Vector3(side * half, 1.47, -0.02), Vector3.ZERO, Finish.LACQUER)
		room.with_joint(Joint.RIVETS, 0.032)
	# Türen: vorn zur Lok oder zum ersten Waggon, hinten zum zweiten
	for side: float in [1.0, -1.0] if has_back_door else [1.0]:
		room.with_joint(Joint.RIVETS, 0.032)
		room.box(Vector3(0.06, 2.2, 1.1), paint(1), Vector3(side * (half - 0.01), 1.12, 0.95))
		room.with_joint(Joint.NONE)
		for z: float in [0.38, 1.52]:
			room.box(Vector3(0.12, 2.3, 0.08), IRON, Vector3(side * (half - 0.02), 1.15, z))
		room.sphere(0.05, BRASS, Vector3(side * (half - 0.09), 1.05, 0.56), Vector3.ONE, Vector3.ZERO, Finish.METAL, 10)


## ---- Flicken ----
## late = false: verschwinden mit dem ersten Umbau; late = true: halten bis zum Luxuszug.

static func locomotive_patches(late: bool) -> TinMesh:
	var t := TinMesh.new()
	var x := BOILER_R + 0.008
	if late:
		t.patch(Vector3(x, BOILER_Y + 0.02, -0.88), Vector2(0.36, 0.24), 1.0, OCHRE, 5.0, true)
		t.patch(Vector3(-x, BOILER_Y, -0.6), Vector2(0.4, 0.22), -1.0, paint(1), 4.0, true)
		t.patch(Vector3(0.577, 0.98, 1.06), Vector2(0.38, 0.28), 1.0, STEEL.darkened(0.25), 6.0, true)
		return t
	t.patch(Vector3(x - 0.006, BOILER_Y + 0.05, -0.3), Vector2(0.24, 0.18), 1.0, STEEL.darkened(0.2), -7.0, true)
	t.patch(Vector3(x + 0.004, BOILER_Y - 0.06, -1.38), Vector2(0.22, 0.2), 1.0, SCRAP_RED, -4.0, true)
	t.patch(Vector3(-x + 0.006, BOILER_Y + 0.04, 0.08), Vector2(0.3, 0.2), -1.0, OCHRE, -6.0, true)
	t.patch(Vector3(0.577, 0.95, 0.66), Vector2(0.22, 0.26), 1.0, OCHRE, -5.0, true)
	t.patch(Vector3(-0.577, 0.97, 0.8), Vector2(0.5, 0.28), -1.0, STEEL.darkened(0.3), 4.0, true)
	t.patch(Vector3(0.577, 1.06, 1.53), Vector2(0.26, 0.34), 1.0, SCRAP_GREEN, 3.0, true)
	t.patch(Vector3(-0.577, 1.02, 1.52), Vector2(0.24, 0.3), -1.0, SCRAP_RED, -5.0, true)
	return t


static func wagon_patches(late: bool) -> TinMesh:
	var t := TinMesh.new()
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH / 2.0 + 0.014)
		if late:
			t.patch(Vector3(x, 0.74, side * 1.1), Vector2(0.48, 0.3), side, OCHRE, 5.0, true)
			t.patch(Vector3(x, 0.73, -side * 2.2), Vector2(0.4, 0.28), side, STEEL.darkened(0.25), -4.0, true)
			continue
		t.patch(Vector3(x, 0.78, -side * 1.65), Vector2(0.3, 0.24), side, OCHRE, 7.0, true)
		t.patch(Vector3(x, 0.69, side * 0.25), Vector2(0.42, 0.2), side, STEEL.darkened(0.2), -3.0, true)
		t.patch(Vector3(x, 0.71, -side * 0.8), Vector2(0.34, 0.26), side, SCRAP_GREEN, -8.0, true)
		t.patch(Vector3(x, 0.8, side * 2.5), Vector2(0.38, 0.22), side, SCRAP_RED, 3.0, true)
		t.patch(Vector3(x + side * 0.012, 0.66, side * 1.6), Vector2(0.24, 0.2), side, STEEL.darkened(0.35), -11.0, true)
		t.patch(Vector3(x, 1.56, -side * 1.4), Vector2(0.52, 0.13), side, OCHRE.darkened(0.15), 2.0, true)
		t.patch(Vector3(x, 1.55, side * 2.0), Vector2(0.3, 0.14), side, SCRAP_GREEN, -3.0, true)
	return t


## Flicken an der Rückwand, in Figurengröße.
static func interior_patches(late: bool, back: float) -> TinMesh:
	var room := TinMesh.new()
	var spots: Array[Array] = [[-3.4, 0.5, 1.0, 0.56, 6.0, OCHRE], [3.3, 0.52, 1.1, 0.5, 4.0, STEEL.darkened(0.3)], [-9.2, 0.5, 0.9, 0.5, -4.0, SCRAP_GREEN], [7.4, 0.55, 0.9, 0.6, 5.0, SCRAP_RED]]
	if not late:
		spots = [[0.4, 0.5, 0.8, 0.5, -8.0, SCRAP_GREEN], [-5.6, 0.55, 0.7, 0.6, -5.0, SCRAP_RED], [-0.5, 3.25, 1.1, 0.45, -5.0, OCHRE], [5.6, 0.5, 0.9, 0.5, 7.0, SCRAP_GREEN], [-10.1, 0.6, 0.6, 0.5, 9.0, OCHRE], [-4.4, 3.2, 0.8, 0.5, 4.0, STEEL.darkened(0.3)]]
	for spot in spots:
		var one := TinMesh.new()
		var half := Vector2(spot[2], spot[3]) / 2.0
		one.box(Vector3(half.x * 2.0, half.y * 2.0, 0.03), spot[5], Vector3.ZERO)
		var corners: Array[Vector3] = [Vector3(-half.x, -half.y, 0.01), Vector3(half.x, -half.y, 0.01), Vector3(half.x, half.y, 0.01), Vector3(-half.x, half.y, 0.01)]
		for i in 4:
			one.weld(corners[i], corners[(i + 1) % 4], 0.03)
		room.merge(one, Vector3(spot[0], spot[1], back + 0.055), Vector3(0, 0, spot[4]))
	return room
