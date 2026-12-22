class_name Works
extends RefCounted
## Baut Lok und Waggon in drei Bauarten. -Z ist vorn, Maße in 10 cm, Schienenoberkante = 0.

enum Style { BOILER, SCRAP, ANTIQUE }

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint

const BLACK := Color(0.2, 0.19, 0.19)
const IRON := Color(0.36, 0.33, 0.31)
const STEEL := Color(0.62, 0.58, 0.53)
const BRASS := Color(0.8, 0.56, 0.27)
const COPPER := Color(0.75, 0.4, 0.24)
const GLASS := Color(1.0, 0.56, 0.2)
const DARK_GLASS := Color(0.05, 0.05, 0.055)

const DRIVER := 0.3  ## Radius der Treibräder
const DRIVERS: Array[float] = [-0.68, -0.02, 0.64]
const PONY := 0.17
const PONIES: Array[float] = [-1.32, 1.36]
const BOILER_Y := 1.03
const BOILER_R := 0.41

static var style: Style = Style.BOILER


static func paint(slot: int) -> Color:
	match style:
		Style.BOILER:  # Schwarz, Weinrot, dunkles Grün
			return [Color(0.23, 0.215, 0.21), Color(0.47, 0.13, 0.11), Color(0.17, 0.25, 0.21), Color(0.3, 0.28, 0.27)][slot]
		Style.SCRAP:  # was der Schrottplatz hergab
			return [Color(0.45, 0.28, 0.2), Color(0.31, 0.38, 0.36), Color(0.62, 0.47, 0.24), Color(0.42, 0.4, 0.38)][slot]
		_:  # Flaschengrün, Elfenbein, Rot
			return [Color(0.1, 0.25, 0.19), Color(0.1, 0.25, 0.19), Color(0.75, 0.65, 0.46), Color(0.52, 0.12, 0.09)][slot]


static func locomotive() -> TinMesh:
	var t := TinMesh.new()
	var scrap := style == Style.SCRAP
	var antique := style == Style.ANTIQUE
	var chassis := paint(3) if antique else BLACK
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
		t.box(Vector3(1.2, 0.27, 0.07), Color(0.5, 0.12, 0.09) if not scrap else paint(2), Vector3(0, 0.5, end * 1.73), Vector3(0, 0, 0 if not scrap else end * 2))
		t.with_joint(Joint.NONE)
		for x: float in [-0.4, 0.4]:
			t.barrel(0.055, 0.14, IRON, Vector3(x, 0.5, end * 1.82), Vector3(90, 0, 0), Finish.LACQUER, 14)
			t.disc(0.1, 0.03, STEEL, Vector3(x, 0.5, end * 1.9), Finish.METAL, 20)
		t.box(Vector3(0.05, 0.05, 0.16), STEEL, Vector3(0, 0.48, end * 1.8), Vector3.ZERO, Finish.METAL)
	# Schienenräumer
	if scrap:
		for i in 9:
			t.box(Vector3(0.035, 0.42, 0.02), [IRON, paint(2), STEEL][i % 3], Vector3((i - 4) * 0.125, 0.22, -1.83 + absf(i - 4) * 0.045), Vector3(-30, 0, (i - 4) * 2.0))
		t.pipe([Vector3(-0.55, 0.06, -1.76), Vector3(0, 0.05, -1.97), Vector3(0.55, 0.06, -1.76)], 0.022, IRON)
	else:
		for side: float in [-1.0, 1.0]:
			t.box(Vector3(0.05, 0.34, 0.03), IRON, Vector3(side * 0.42, 0.24, -1.72), Vector3(-14, 0, 0))

	_boiler(t)
	_motion(t)
	_cab(t)
	return t


static func _boiler(t: TinMesh) -> void:
	var y := BOILER_Y
	var r := BOILER_R
	var scrap := style == Style.SCRAP
	var antique := style == Style.ANTIQUE
	t.with_joint(Joint.RIVETS_SIDES if not scrap else Joint.NONE, 0.013)
	var shots: Array[Array] = [[-1.6, -1.17, r + 0.012], [-1.17, -0.62, r], [-0.62, -0.1, r - 0.012], [-0.1, 0.42, r]]
	if antique:
		shots = [[-1.6, -1.2, r + 0.01], [-1.2, 0.42, r]]
	for i in shots.size():
		var a: float = shots[i][0]
		var b: float = shots[i][1]
		var color: Color = BLACK if i == 0 else paint(0)
		if scrap:
			color = [BLACK, paint(0), paint(3), paint(1)][i]
		t.drum(shots[i][2], b - a + 0.02, color, Vector3(0, y, (a + b) / 2.0))
	# Spannbänder
	t.with_joint(Joint.NONE)
	for z: float in ([-1.17, -0.62, -0.1, 0.36] if not antique else [-1.17, -0.78, -0.4, -0.02, 0.36]):
		if scrap:
			for k in 2:
				t.weld(Vector3(0, y + r + 0.004, z), Vector3(0.001, y + r + 0.004, z + 0.001), 0.001)
			var steps := 22
			for k in steps:
				var a0 := TAU * k / steps
				var a1 := TAU * (k + 1.0) / steps
				t.weld(Vector3(cos(a0) * r, y + sin(a0) * r, z), Vector3(cos(a1) * r, y + sin(a1) * r, z), 0.014)
		else:
			t.drum(r + 0.02, 0.05 if not antique else 0.022, BRASS if antique else IRON, Vector3(0, y, z), Finish.METAL if antique else Finish.LACQUER)
			if not antique:
				for side: float in [-1.0, 1.0]:
					t.sphere(0.016, STEEL, Vector3(side * (r + 0.02), y - 0.06, z), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
	# Rauchkammer mit Tür
	t.disc(r + 0.02, 0.03, BLACK, Vector3(0, y, -1.61), Finish.LACQUER, 36)
	for i in 20:
		var angle := TAU * i / 20.0
		t.sphere(0.017, STEEL if not antique else BRASS, Vector3(cos(angle) * (r - 0.025), y + sin(angle) * (r - 0.025), -1.628), Vector3(1, 1, 0.7), Vector3.ZERO, Finish.METAL, 8)
	t.sphere(0.33, BLACK if not scrap else paint(2), Vector3(0, y, -1.62), Vector3(1, 1, 0.2), Vector3.ZERO, Finish.LACQUER, 28)
	t.ring(0.31, 0.345, IRON, Vector3(0, y, -1.63), Vector3(90, 0, 0), Finish.METAL, 32)
	for dy: float in [-0.12, 0.12]:
		t.box(Vector3(0.36, 0.035, 0.02), IRON, Vector3(-0.17, y + dy, -1.685), Vector3(0, -10, 0))
	t.ring(0.065, 0.085, BRASS if not scrap else COPPER, Vector3(0, y, -1.74), Vector3(90, 0, 0), Finish.METAL, 18)
	for i in 3:
		t.box(Vector3(0.15, 0.014, 0.014), BRASS, Vector3(0, y, -1.74), Vector3(0, 0, i * 60.0), Finish.METAL)
	t.barrel(0.014, 0.1, STEEL, Vector3(0, y, -1.7), Vector3(90, 0, 0), Finish.METAL, 8)
	# Laterne
	t.barrel(0.12, 0.15, BLACK if not scrap else paint(2), Vector3(0, y + 0.5, -1.55), Vector3(90, 0, 0), Finish.LACQUER, 20)
	t.ring(0.1, 0.135, BRASS, Vector3(0, y + 0.5, -1.63), Vector3(90, 0, 0), Finish.METAL, 24)
	t.disc(0.1, 0.02, Color(1.0, 0.8, 0.5), Vector3(0, y + 0.5, -1.625), Finish.GLOW)
	t.barrel(0.035, 0.1, BLACK, Vector3(0, y + 0.65, -1.55), Vector3.ZERO, Finish.LACQUER, 10)
	t.box(Vector3(0.1, 0.08, 0.1), BLACK, Vector3(0, y + 0.4, -1.55))
	_chimney(t)
	# Dampfdom und Sandkasten
	if scrap:  # Konservendosen
		t.barrel(0.17, 0.24, STEEL, Vector3(0, y + r + 0.08, -0.36), Vector3(0, 0, 2), Finish.METAL, 24)
		t.cylinder(0.175, 0.175, 0.02, STEEL, Vector3(0, y + r + 0.2, -0.36), Vector3(0, 0, 2), Finish.METAL, 24)
		for k in 4:
			t.ring(0.165, 0.18, STEEL, Vector3(0, y + r + 0.02 + k * 0.045, -0.36), Vector3(0, 0, 2), Finish.METAL, 24)
		t.barrel(0.1, 0.16, paint(1), Vector3(0.03, y + r + 0.06, -0.8), Vector3(0, 0, -4), Finish.LACQUER, 18)
		t.cylinder(0.105, 0.03, 0.05, IRON, Vector3(0.03, y + r + 0.16, -0.8), Vector3(0, 0, -4))
	else:
		var dome := BRASS if antique else paint(0)
		var finish := Finish.METAL if antique else Finish.LACQUER
		t.with_joint(Joint.RIVETS_LEVEL if not antique else Joint.NONE, 0.011)
		t.cylinder(0.22, 0.17, 0.06, dome, Vector3(0, y + r - 0.005, -0.36), Vector3.ZERO, finish, 28)
		t.barrel(0.165, 0.2, dome, Vector3(0, y + r + 0.1, -0.36), Vector3.ZERO, finish, 28)
		t.sphere(0.165, BRASS if antique else dome, Vector3(0, y + r + 0.2, -0.36), Vector3(1, 0.7, 1), Vector3.ZERO, finish, 24)
		t.barrel(0.13, 0.14, paint(0), Vector3(0, y + r + 0.05, -0.85), Vector3.ZERO, Finish.LACQUER, 22)
		t.sphere(0.13, paint(0), Vector3(0, y + r + 0.12, -0.85), Vector3(1, 0.45, 1), Vector3.ZERO, Finish.LACQUER, 20)
		t.with_joint(Joint.NONE)
	# Pfeife und Sicherheitsventil
	for x: float in [-0.07, 0.07]:
		t.barrel(0.022, 0.14, BRASS, Vector3(x, y + r + 0.05, 0.12), Vector3.ZERO, Finish.METAL, 10)
		t.sphere(0.028, BRASS, Vector3(x, y + r + 0.13, 0.12), Vector3(1, 0.8, 1), Vector3.ZERO, Finish.METAL, 10)
	for side: float in [-1.0, 1.0]:
		# Handlauf auf Stützen
		t.pipe([Vector3(side * 0.47, y + 0.16, -1.5), Vector3(side * 0.47, y + 0.16, 0.42)], 0.013, BRASS if not scrap else COPPER, Finish.METAL)
		for z: float in [-1.4, -0.9, -0.4, 0.1]:
			t.sphere(0.022, STEEL, Vector3(side * 0.462, y + 0.16, z), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
			t.barrel(0.01, 0.08, STEEL, Vector3(side * 0.425, y + 0.16, z), Vector3(0, 0, 90), Finish.METAL, 6)
		# Leitungen
		t.pipe([Vector3(side * 0.38, y + 0.3, 0.4), Vector3(side * 0.38, y + 0.3, -0.36), Vector3(side * 0.44, y - 0.02, -0.5), Vector3(side * 0.44, y - 0.02, -1.0), Vector3(side * 0.47, 0.72, -1.12)], 0.02, COPPER, Finish.METAL)
		t.pipe([Vector3(side * 0.12, y + r + 0.02, -0.85), Vector3(side * 0.36, y + 0.24, -0.8), Vector3(side * 0.455, y - 0.1, -0.76), Vector3(side * 0.42, 0.5, -0.72)], 0.012, IRON)
		# Luftkessel auf dem Umlauf
		if side > 0.0 or scrap:
			t.with_joint(Joint.RIVETS_SIDES, 0.009)
			t.drum(0.09, 0.44, paint(1) if not antique else paint(3), Vector3(side * 0.49, 0.83, 0.06))
			t.with_joint(Joint.NONE)
			for e: float in [-0.22, 0.22]:
				t.sphere(0.09, paint(1) if not antique else paint(3), Vector3(side * 0.49, 0.83, 0.06 + e), Vector3(1, 1, 0.35), Vector3.ZERO, Finish.LACQUER, 14)
			for e: float in [-0.13, 0.13]:
				t.drum(0.096, 0.02, IRON, Vector3(side * 0.49, 0.83, 0.06 + e))
	if style == Style.BOILER:
		t.patch(Vector3(r + 0.005, y + 0.03, -0.86), Vector2(0.3, 0.2), 1.0, paint(1), 3.0)
	if scrap:
		t.patch(Vector3(r + 0.008, y - 0.02, -0.88), Vector2(0.36, 0.24), 1.0, paint(2), 5.0, true)
		t.patch(Vector3(r + 0.002, y + 0.04, -0.33), Vector2(0.22, 0.17), 1.0, STEEL, -7.0, true)
		t.patch(Vector3(-r - 0.008, y, -0.6), Vector2(0.4, 0.22), -1.0, paint(1), 4.0, true)


static func _chimney(t: TinMesh) -> void:
	var at := Vector3(0, BOILER_Y + BOILER_R, -1.36)
	match style:
		Style.BOILER:
			t.with_joint(Joint.RIVETS_LEVEL, 0.011)
			t.cylinder(0.2, 0.13, 0.08, BLACK, at + Vector3(0, 0.0, 0), Vector3.ZERO, Finish.LACQUER, 26)
			t.barrel(0.12, 0.42, BLACK, at + Vector3(0, 0.24, 0), Vector3.ZERO, Finish.LACQUER, 26)
			t.with_joint(Joint.NONE)
			t.cylinder(0.12, 0.17, 0.07, BLACK, at + Vector3(0, 0.48, 0), Vector3.ZERO, Finish.LACQUER, 26)
			t.ring(0.13, 0.18, COPPER, at + Vector3(0, 0.52, 0), Vector3.ZERO, Finish.METAL, 28)
			t.ring(0.115, 0.135, IRON, at + Vector3(0, 0.12, 0), Vector3.ZERO, Finish.LACQUER, 26)
		Style.SCRAP:
			t.barrel(0.115, 0.32, IRON, at + Vector3(0, 0.12, 0), Vector3(0, 0, 3), Finish.LACQUER, 20)
			t.weld(at + Vector3(-0.12, 0.27, 0.0), at + Vector3(0.12, 0.27, 0.02), 0.012)
			t.barrel(0.1, 0.34, STEEL, at + Vector3(-0.03, 0.4, 0), Vector3(0, 0, 7), Finish.METAL, 20)
			t.cylinder(0.1, 0.2, 0.2, COPPER, at + Vector3(-0.06, 0.62, 0), Vector3(0, 0, 7), Finish.METAL, 20)
			t.ring(0.185, 0.21, COPPER, at + Vector3(-0.072, 0.72, 0), Vector3(0, 0, 7), Finish.METAL, 24)
			t.ring(0.1, 0.13, IRON, at + Vector3(-0.012, 0.28, 0), Vector3(0, 0, 4), Finish.LACQUER, 20)
		_:
			t.cylinder(0.19, 0.12, 0.09, BLACK, at, Vector3.ZERO, Finish.LACQUER, 26)
			t.cylinder(0.105, 0.15, 0.44, BLACK, at + Vector3(0, 0.25, 0), Vector3.ZERO, Finish.LACQUER, 26)
			t.ring(0.13, 0.185, BRASS, at + Vector3(0, 0.48, 0), Vector3.ZERO, Finish.METAL, 28)
			t.ring(0.1, 0.13, BRASS, at + Vector3(0, 0.06, 0), Vector3.ZERO, Finish.METAL, 28)


## Zylinder, Kreuzkopf, Federn. Die Stangen bewegt die Ansicht.
static func _motion(t: TinMesh) -> void:
	for side: float in [-1.0, 1.0]:
		t.with_joint(Joint.RIVETS_SIDES, 0.01)
		t.drum(0.14, 0.42, paint(1) if style != Style.ANTIQUE else paint(3), Vector3(side * 0.53, 0.36, -1.3))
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
	var scrap := style == Style.SCRAP
	var antique := style == Style.ANTIQUE
	var body := paint(1)
	var x := 0.55
	var front := 0.42
	var back := 1.34
	var middle := (front + back) / 2.0
	var floor_y := 0.73
	var sill := 1.24
	var top := 1.86
	var joint := Joint.RIVETS if not antique else Joint.NONE
	t.with_joint(joint, 0.012)
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(0.03, sill - floor_y, back - front), body, Vector3(side * x, (sill + floor_y) / 2.0, middle))
		t.box(Vector3(0.03, 0.17, back - front), body, Vector3(side * x, top - 0.085, middle))
		t.with_joint(Joint.NONE)
		for z: float in [front + 0.05, middle, back - 0.05]:
			t.box(Vector3(0.034, top - sill, 0.1 if z != middle else 0.07), body, Vector3(side * x, (sill + top) / 2.0, z))
		for z: float in [front + 0.255, back - 0.255]:
			_window(t, Vector3(side * x, 1.465, z), Vector2(0.31, 0.44), side, z < middle or not scrap)
		t.box(Vector3(0.07, 0.03, back - front + 0.04), BRASS if not scrap else IRON, Vector3(side * (x + 0.01), sill, middle), Vector3.ZERO, Finish.METAL)
		t.with_joint(joint, 0.012)
		# Kohlenkasten
		t.box(Vector3(0.03, 0.62, 0.36), body if not scrap else paint(2), Vector3(side * x, 1.04, 1.52))
		if antique:
			_lines(t, Vector3(side * (x + 0.017), (sill + floor_y) / 2.0, middle), Vector2(back - front - 0.12, 0.38), side)
			_lines(t, Vector3(side * (x + 0.017), 1.04, 1.52), Vector2(0.26, 0.5), side)
	if scrap:
		t.patch(Vector3(x + 0.022, 0.98, 1.05), Vector2(0.4, 0.3), 1.0, paint(0), 6.0, true)
		t.patch(Vector3(x + 0.022, 0.93, 0.6), Vector2(0.24, 0.26), 1.0, paint(3), -5.0, true)
		t.patch(Vector3(-x - 0.022, 0.96, 0.8), Vector2(0.5, 0.3), -1.0, paint(2), 4.0, true)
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
	t.with_joint(Joint.RIVETS if not scrap else Joint.NONE, 0.012)
	if scrap:
		for half: Array in [[20, 90], [160, 90]]:
			t.curved(Vector2(0.72, 0.2), 1.2, half[0], half[1], paint(3), Vector3(0, top - 0.03, middle + 0.02), Finish.METAL, 8, 0.016, 15)
	else:
		for k in 2:
			for half: Array in [[14, 90], [166, 90]]:
				t.curved(Vector2(0.7, 0.2), 0.6, half[0], half[1], BLACK if not antique else paint(2), Vector3(0, top - 0.03, middle - 0.29 + k * 0.58), Finish.LACQUER, 8)
	t.with_joint(Joint.NONE)
	for side: float in [-1.0, 1.0]:
		t.pipe([Vector3(side * 0.69, top + 0.015, middle - 0.6), Vector3(side * 0.69, top + 0.015, middle + 0.6)], 0.014, IRON)
	for z: float in [front, back]:
		for half: Array in [[14, 90], [166, 90]]:
			t.curved(Vector2(0.55, 0.17), 0.03, half[0], half[1], body, Vector3(0, top - 0.02, z))


## Fenster mit Rahmen, Sprossen und Glut dahinter.
static func _window(t: TinMesh, at: Vector3, size: Vector2, side: float, lit := true, dim := 0.0) -> void:
	var frame := BRASS if style == Style.ANTIQUE else IRON
	var finish := Finish.METAL if style == Style.ANTIQUE else Finish.LACQUER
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
	var chassis := paint(3) if style == Style.ANTIQUE else BLACK
	t.box(Vector3(0.66, 0.08, 0.3), chassis, Vector3(0, 0.33, 0))
	for side: float in [-1.0, 1.0]:
		t.with_joint(Joint.RIVETS_LEVEL, 0.011)
		t.box(Vector3(0.03, 0.12, 0.98), chassis, Vector3(side * 0.52, 0.3, 0))
		t.with_joint(Joint.NONE)
		for z: float in [-0.3, 0.3]:
			t.box(Vector3(0.08, 0.13, 0.13), IRON, Vector3(side * 0.55, 0.2, z))
			t.box(Vector3(0.02, 0.07, 0.08), BRASS if style == Style.ANTIQUE else STEEL, Vector3(side * 0.595, 0.2, z), Vector3.ZERO, Finish.METAL)
		for k in 4:
			t.box(Vector3(0.05, 0.014, 0.42 - k * 0.09), STEEL, Vector3(side * 0.56, 0.36 - k * 0.017, 0), Vector3.ZERO, Finish.METAL)
	return t


## ---- Waggon ----

const LENGTH := 4.2
const WIDTH := 1.26
const FLOOR := 0.47
const TOP := 1.66
const WINDOWS := 7


static func underframe(t: TinMesh) -> void:
	var chassis := paint(3) if style == Style.ANTIQUE else BLACK
	t.with_joint(Joint.RIVETS_DOUBLE, 0.013)
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(0.05, 0.15, LENGTH + 0.06), chassis, Vector3(side * (WIDTH / 2.0 - 0.01), FLOOR - 0.045, 0))
		t.with_joint(Joint.NONE)
		# Sprengwerk
		var x := side * (WIDTH / 2.0 - 0.1)
		t.pipe([Vector3(x, FLOOR - 0.1, -1.0), Vector3(x, 0.17, -0.5), Vector3(x, 0.17, 0.5), Vector3(x, FLOOR - 0.1, 1.0)], 0.016, IRON)
		for z: float in [-0.5, 0.5]:
			t.box(Vector3(0.03, 0.24, 0.03), IRON, Vector3(x, 0.29, z))
		t.with_joint(Joint.RIVETS, 0.01)
		t.box(Vector3(0.2, 0.19, 0.42), paint(1), Vector3(side * 0.42, 0.29, -0.16 * side))
		t.with_joint(Joint.RIVETS_SIDES, 0.01)
		t.drum(0.09, 0.34, IRON, Vector3(side * 0.4, 0.28, 0.32 * side))
		t.with_joint(Joint.RIVETS_DOUBLE, 0.013)
	t.with_joint(Joint.RIVETS, 0.016)
	for end: float in [-1.0, 1.0]:
		t.box(Vector3(WIDTH, 0.17, 0.06), paint(3) if style == Style.ANTIQUE else IRON, Vector3(0, FLOOR - 0.05, end * (LENGTH / 2.0 + 0.05)))
		for x: float in [-0.4, 0.4]:
			t.barrel(0.05, 0.1, IRON, Vector3(x, FLOOR - 0.04, end * (LENGTH / 2.0 + 0.12)), Vector3(90, 0, 0), Finish.LACQUER, 12)
			t.disc(0.09, 0.025, STEEL, Vector3(x, FLOOR - 0.04, end * (LENGTH / 2.0 + 0.18)), Finish.METAL, 18)
	t.with_joint(Joint.NONE)
	t.box(Vector3(WIDTH - 0.04, 0.05, LENGTH), BLACK, Vector3(0, FLOOR - 0.03, 0))


static func ends(t: TinMesh) -> void:
	t.with_joint(Joint.RIVETS if style != Style.ANTIQUE else Joint.NONE, 0.013)
	for end: float in [-1.0, 1.0]:
		var z := end * (LENGTH / 2.0 - 0.015)
		for x: float in [-0.42, 0.42]:
			t.box(Vector3(0.4, TOP - FLOOR, 0.03), paint(1), Vector3(x, (TOP + FLOOR) / 2.0, z))
		t.box(Vector3(0.44, TOP - FLOOR, 0.03), paint(0), Vector3(0, (TOP + FLOOR) / 2.0, z + end * 0.012))
		for half: Array in [[2, 90], [178, 90]]:
			t.curved(Vector2(WIDTH / 2.0 - 0.02, 0.2), 0.03, half[0], half[1], paint(1), Vector3(0, TOP, z))
		t.box(Vector3(WIDTH - 0.1, 0.2, 0.02), paint(1), Vector3(0, TOP + 0.02, z))
		for x: float in [-0.27, 0.27]:
			t.pipe([Vector3(x, FLOOR + 0.1, z + end * 0.05), Vector3(x, TOP - 0.2, z + end * 0.05)], 0.012, BRASS if style != Style.SCRAP else IRON, Finish.METAL)


static func side_wall(t: TinMesh, boards: TinMesh, side: float) -> void:
	var x := side * (WIDTH / 2.0 - 0.02)
	var gap := LENGTH / WINDOWS
	var sill := 0.99
	var head := 1.45
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var dims: Array[float] = [0.05, 0.5, 0.25, 0.0, 0.4, 0.45, 0.12]
	match style:
		Style.BOILER:
			# Zwei Reihen überlappender Bleche, Nieten ringsum, Winkel auf jedem Stoß
			t.with_joint(Joint.RIVETS, 0.013)
			for i in WINDOWS:
				var z := (i - 3) * gap
				var color := paint(1).darkened(random.randf_range(0.0, 0.18))
				t.box(Vector3(0.03, sill - FLOOR + 0.01, gap + 0.02), color, Vector3(x + side * 0.004 * (i % 2), (sill + FLOOR) / 2.0, z))
			t.with_joint(Joint.RIVETS_LEVEL, 0.012)
			for i in 3:
				t.box(Vector3(0.03, TOP - head, LENGTH / 3.0), paint(0), Vector3(x + side * 0.003 * (i % 2), (TOP + head) / 2.0, (i - 1) * LENGTH / 3.0))
			t.with_joint(Joint.RIVETS_SIDES, 0.011)
			for i in WINDOWS + 1:
				t.box(Vector3(0.036, head - sill, 0.16), paint(1).darkened(0.12), Vector3(x, (head + sill) / 2.0, clampf((i - 3.5) * gap, -LENGTH / 2.0 + 0.08, LENGTH / 2.0 - 0.08)))
			t.with_joint(Joint.RIVETS_LEVEL, 0.01)
			t.box(Vector3(0.055, 0.05, LENGTH + 0.03), IRON, Vector3(x + side * 0.008, sill, 0))
			t.box(Vector3(0.05, 0.045, LENGTH + 0.03), IRON, Vector3(x + side * 0.006, head, 0))
			t.with_joint(Joint.RIVETS_SIDES, 0.01)
			for i in WINDOWS + 1:
				t.box(Vector3(0.05, sill - FLOOR, 0.055), IRON, Vector3(x + side * 0.004, (sill + FLOOR) / 2.0, clampf((i - 3.5) * gap, -LENGTH / 2.0 + 0.027, LENGTH / 2.0 - 0.027)))
			t.with_joint(Joint.NONE)
			for i in WINDOWS:
				_window(t, Vector3(x, (head + sill) / 2.0, (i - 3) * gap), Vector2(gap - 0.16, head - sill - 0.05), side, true, dims[i])
			t.with_joint(Joint.NONE, 0.012)
			t.patch(Vector3(x + side * 0.03, 0.74, side * 0.88), Vector2(0.4, 0.26), side, paint(2), 4.0)
			t.patch(Vector3(x + side * 0.03, 0.7, -side * 1.42), Vector2(0.3, 0.3), side, IRON, -6.0)
		Style.SCRAP:
			var z := -LENGTH / 2.0
			var k := 0
			while z < LENGTH / 2.0 - 0.01:
				var wide := minf([0.46, 0.7, 0.34, 0.58, 0.82, 0.4][k % 6], LENGTH / 2.0 - z)
				if LENGTH / 2.0 - z - wide < 0.2:
					wide = LENGTH / 2.0 - z
				var color: Color = [paint(1), paint(0), STEEL, paint(2), paint(0).darkened(0.2), paint(3), Color(0.42, 0.14, 0.11)][k * 3 % 7]
				t.with_joint(Joint.RIVETS if k % 3 == 1 else Joint.NONE, 0.013)
				t.box(Vector3(0.026, sill - FLOOR + random.randf_range(-0.01, 0.05), wide), color, Vector3(x + side * random.randf_range(0, 0.012), (sill + FLOOR) / 2.0, z + wide / 2.0), Vector3(random.randf_range(-0.5, 0.5), 0, random.randf_range(-1.2, 1.2)), Finish.METAL if color == STEEL else Finish.LACQUER)
				if z > -LENGTH / 2.0:
					t.weld(Vector3(x + side * 0.02, FLOOR, z), Vector3(x + side * 0.02, sill, z + random.randf_range(-0.01, 0.01)), 0.014)
				z += wide
				k += 1
			t.with_joint(Joint.NONE)
			for i in 5:
				var color: Color = [paint(2), paint(0), paint(1), STEEL, paint(0)][i]
				t.box(Vector3(0.026, TOP - head, LENGTH / 5.0), color, Vector3(x + side * 0.004 * (i % 2), (TOP + head) / 2.0, (i - 2) * LENGTH / 5.0))
				if i > 0:
					t.weld(Vector3(x + side * 0.018, head, (i - 2.5) * LENGTH / 5.0), Vector3(x + side * 0.018, TOP, (i - 2.5) * LENGTH / 5.0))
			for i in WINDOWS + 1:
				var pz := clampf((i - 3.5) * gap, -LENGTH / 2.0 + 0.08, LENGTH / 2.0 - 0.08)
				t.box(Vector3(0.034, head - sill + 0.03, 0.17), [paint(0), paint(3), paint(1)][i % 3], Vector3(x, (head + sill) / 2.0, pz), Vector3(random.randf_range(-2, 2), 0, 0))
			t.weld(Vector3(x + side * 0.02, sill + 0.01, -LENGTH / 2.0), Vector3(x + side * 0.02, sill, LENGTH / 2.0), 0.014)
			t.pipe([Vector3(x + side * 0.03, head, -LENGTH / 2.0), Vector3(x + side * 0.03, head - 0.01, LENGTH / 2.0)], 0.022, IRON)
			for i in WINDOWS:
				if i == 2 or i == 5:  # Bullaugen aus alten Deckeln
					var at := Vector3(x, (head + sill) / 2.0, (i - 3) * gap)
					t.box(Vector3(0.02, head - sill, gap - 0.14), paint(3), at)
					t.ring(0.13, 0.18, BRASS, at + Vector3(side * 0.02, 0, 0), Vector3(0, 0, 90), Finish.METAL, 26)
					t.cylinder(0.14, 0.14, 0.03, GLASS.darkened(dims[i]), at + Vector3(side * 0.004, 0, 0), Vector3(0, 0, 90), Finish.GLOW, 26)
					for b in 8:
						t.sphere(0.014, STEEL, at + Vector3(side * 0.036, cos(TAU * b / 8.0) * 0.155, sin(TAU * b / 8.0) * 0.155), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
				else:
					_window(t, Vector3(x, (head + sill) / 2.0, (i - 3) * gap), Vector2(gap - 0.17, head - sill - 0.05), side, true, dims[i])
			t.patch(Vector3(x + side * 0.032, 0.74, side * 0.62), Vector2(0.46, 0.3), side, paint(2), 7.0, true)
			t.patch(Vector3(x + side * 0.032, 0.72, -side * 0.75), Vector2(0.3, 0.24), side, STEEL, -9.0, true)
			t.patch(Vector3(x + side * 0.032, 0.8, -side * 1.6), Vector2(0.36, 0.2), side, Color(0.42, 0.14, 0.11), 3.0, true)
		_:
			t.with_joint(Joint.NONE)
			t.box(Vector3(0.03, sill - FLOOR, LENGTH), paint(1), Vector3(x, (sill + FLOOR) / 2.0, 0))
			t.box(Vector3(0.03, TOP - head, LENGTH), paint(2), Vector3(x, (TOP + head) / 2.0, 0))
			for i in WINDOWS + 1:
				var pz := clampf((i - 3.5) * gap, -LENGTH / 2.0 + 0.08, LENGTH / 2.0 - 0.08)
				t.box(Vector3(0.034, head - sill, 0.16), paint(2), Vector3(x, (head + sill) / 2.0, pz))
			for i in WINDOWS:
				var z := (i - 3) * gap
				_window(t, Vector3(x, (head + sill) / 2.0, z), Vector2(gap - 0.16, head - sill - 0.05), side, true, dims[i])
				_lines(t, Vector3(x + side * 0.016, (sill + FLOOR) / 2.0, z), Vector2(gap - 0.07, 0.4), side)
				# geprägte Fensterhauben und Blechlaschen
				for half: Array in [[5, 90], [175, 90]]:
					var arch := TinMesh.new()
					arch.curved(Vector2(0.23, 0.06), 0.045, half[0], half[1], BRASS, Vector3.ZERO, Finish.METAL, 6)
					t.merge(arch, Vector3(x + side * 0.012, head - 0.005, z), Vector3(0, 90, 0))
			for y: float in [sill, FLOOR + 0.03, TOP - 0.02]:
				t.box(Vector3(0.05, 0.022, LENGTH + 0.03), BRASS, Vector3(x + side * 0.004, y, 0), Vector3.ZERO, Finish.METAL)
			for i in 15:
				t.box(Vector3(0.012, 0.05, 0.05), STEEL, Vector3(x + side * 0.018, FLOOR + 0.005, (i - 7) * 0.29), Vector3.ZERO, Finish.METAL)
	for i: int in ([1, 5] if style != Style.ANTIQUE else [5]):
		for k in 3:
			boards.box(Vector3(0.024, 0.11, gap + 0.06), Color(0.42, 0.32, 0.24).lightened(0.05 * k), Vector3(x + side * 0.05, 1.08 + k * 0.135, (i - 3) * gap), Vector3([6, -5, 3][k], 0, 0), Finish.WOOD)
			for e: float in [-0.24, 0.24]:
				boards.sphere(0.012, IRON, Vector3(x + side * 0.064, 1.08 + k * 0.135 - e * sin(deg_to_rad([6, -5, 3][k])), (i - 3) * gap + e), Vector3.ONE, Vector3.ZERO, Finish.METAL, 6)


static func roof(t: TinMesh) -> void:
	var span := Vector2(WIDTH / 2.0 + 0.055, 0.25)
	var random := RandomNumberGenerator.new()
	random.seed = 21
	if style == Style.SCRAP:
		for k in 3:
			var length := LENGTH / 3.0 + 0.1
			for half: Array in [[0, 90], [180, 90]]:
				var color: Color = [STEEL, paint(1), STEEL.darkened(0.15)][(k + int(half[0]) / 90) % 3]
				t.with_joint(Joint.NONE)
				t.curved(span + Vector2.ONE * 0.008 * (k % 2), length, half[0], half[1], color, Vector3(0, TOP - 0.01, (k - 1) * LENGTH / 3.0), Finish.METAL if color != paint(1) else Finish.LACQUER, 10, 0.017, 19)
	else:
		t.with_joint(Joint.RIVETS if style == Style.BOILER else Joint.NONE, 0.013)
		var sheets := 6 if style == Style.BOILER else 3
		for k in sheets:
			for half: Array in [[0, 90], [180, 90]]:
				var color := (BLACK.lightened(random.randf_range(0.0, 0.1)) if style == Style.BOILER else Color(0.34, 0.35, 0.34))
				t.curved(span + Vector2.ONE * 0.006 * (k % 2), LENGTH / sheets + 0.05, half[0], half[1], color, Vector3(0, TOP - 0.01, (k - (sheets - 1) / 2.0) * (LENGTH + 0.14) / sheets), Finish.LACQUER, 10)
		# Oberlichtaufbau
		t.with_joint(Joint.RIVETS_LEVEL if style == Style.BOILER else Joint.NONE, 0.01)
		var up := TOP + 0.21
		for side: float in [-1.0, 1.0]:
			t.box(Vector3(0.03, 0.17, LENGTH - 0.5), paint(1) if style == Style.BOILER else paint(2), Vector3(side * 0.29, up + 0.05, 0))
			for i in 9:
				t.box(Vector3(0.012, 0.075, 0.24), GLASS.darkened([0.2, 0.6, 0.35, 0.7, 0.15, 0.5, 0.3, 0.65, 0.4][i]), Vector3(side * 0.304, up + 0.065, (i - 4) * 0.4), Vector3.ZERO, Finish.GLOW)
		for end: float in [-1.0, 1.0]:
			t.box(Vector3(0.6, 0.17, 0.03), paint(1), Vector3(0, up + 0.05, end * (LENGTH / 2.0 - 0.25)))
		t.with_joint(Joint.RIVETS if style == Style.BOILER else Joint.NONE, 0.012)
		for k in 3:
			for half: Array in [[0, 90], [180, 90]]:
				t.curved(Vector2(0.36, 0.09), (LENGTH - 0.4) / 3.0 + 0.02, half[0], half[1], BLACK if style == Style.BOILER else Color(0.34, 0.35, 0.34), Vector3(0, up + 0.13, (k - 1) * (LENGTH - 0.4) / 3.0), Finish.LACQUER, 6)
	t.with_joint(Joint.NONE)
	var crest := TOP + (0.24 if style == Style.SCRAP else 0.43)
	# Lüfter und Ofenrohr
	for z: float in [-0.95, 0.75, 1.55]:
		if style == Style.SCRAP:
			t.barrel(0.06, 0.14, STEEL, Vector3(-0.22, crest + 0.03, z), Vector3(0, 0, 8), Finish.METAL, 14)
			t.cylinder(0.1, 0.02, 0.06, paint(2), Vector3(-0.235, crest + 0.12, z), Vector3(0, 0, 8), Finish.LACQUER, 14)
		else:
			t.barrel(0.05, 0.1, IRON, Vector3(-0.1, crest + 0.03, z), Vector3.ZERO, Finish.LACQUER, 14)
			t.cylinder(0.1, 0.05, 0.05, BRASS if style == Style.ANTIQUE else IRON, Vector3(-0.1, crest + 0.1, z), Vector3.ZERO, Finish.METAL, 16)
	t.with_joint(Joint.RIVETS_LEVEL, 0.009)
	t.barrel(0.065, 0.5, IRON, Vector3(-0.4, TOP + 0.38, -1.62), Vector3(3, 0, 5), Finish.LACQUER, 16)
	t.with_joint(Joint.NONE)
	t.cylinder(0.12, 0.03, 0.07, IRON, Vector3(-0.42, TOP + 0.67, -1.63), Vector3(3, 0, 5), Finish.LACQUER, 16)
	# Dachrinne
	for side: float in [-1.0, 1.0]:
		t.pipe([Vector3(side * span.x, TOP - 0.01, -LENGTH / 2.0 - 0.06), Vector3(side * span.x, TOP - 0.01, LENGTH / 2.0 + 0.06)], 0.018, IRON if style != Style.ANTIQUE else BRASS, Finish.LACQUER if style != Style.ANTIQUE else Finish.METAL)
	if style == Style.SCRAP:
		t.box(Vector3(0.5, 0.012, 0.62), paint(0), Vector3(0.3, TOP + 0.235, -0.75), Vector3(0, 14, -13))
		t.box(Vector3(0.42, 0.012, 0.4), Color(0.42, 0.14, 0.11), Vector3(0.34, TOP + 0.225, 1.3), Vector3(0, -18, -15))
	# Schildträger
	for z: float in [-1.0, 0.0, 1.0]:
		t.box(Vector3(0.024, 0.52, 0.024), IRON, Vector3(0.12, crest + 0.22, z * 1.06))
		t.pipe([Vector3(-0.2, crest, z * 1.06), Vector3(0.12, crest + 0.36, z * 1.06)], 0.01, IRON)
	for y: float in [0.06, 0.48]:
		t.box(Vector3(0.024, 0.024, 2.4), IRON, Vector3(0.12, crest + y, 0))


## ---- Innenraum, Maße in Figurengröße, +Z ist die offene Seite ----

static func interior(room: TinMesh, nailed: TinMesh, half: float, back: float, random: RandomNumberGenerator) -> void:
	var top := 3.62
	var scrap := style == Style.SCRAP
	var antique := style == Style.ANTIQUE
	var wide := half * 2.0
	# Boden
	for row in 14:
		var z := back + (row + 0.5) * -back * 2.0 / 14.0
		var from := -half
		while from < half:
			var to := minf(half, from + random.randf_range(2.2, 4.6))
			var color := Color(0.44, 0.31, 0.21).darkened(random.randf_range(0.0, 0.35))
			if scrap and random.randf() < 0.16:
				room.with_joint(Joint.RIVETS, 0.035)
				room.box(Vector3(to - from - 0.02, 0.06, -back * 2.0 / 14.0 - 0.012), [paint(1), paint(0), paint(3)][row % 3], Vector3((from + to) / 2.0, 0.0, z))
				room.with_joint(Joint.NONE)
			else:
				room.box(Vector3(to - from - 0.02, 0.05, -back * 2.0 / 14.0 - 0.012), color, Vector3((from + to) / 2.0, 0.0, z), Vector3.ZERO, Finish.WOOD)
			from = to
	var windows := 9
	var gap := wide / windows
	var low := paint(2) if style == Style.BOILER else paint(1)
	var high := Color(0.46, 0.33, 0.25) if style == Style.BOILER else (paint(0) if scrap else paint(2))
	# Rückwand
	for i in windows:
		var x := (i - (windows - 1) / 2.0) * gap
		var plate_low: Color = low if not scrap else [paint(1), paint(2), paint(0), STEEL, paint(3)][(i * 2) % 5]
		var plate_high: Color = high if not scrap else [paint(0), paint(3), paint(1), paint(2)][(i * 3) % 4]
		var finish := Finish.METAL if plate_low == STEEL else Finish.LACQUER
		room.with_joint(Joint.NONE if antique or (scrap and i % 2 == 0) else Joint.RIVETS, 0.032)
		room.box(Vector3(gap + 0.03, 1.05, 0.07), plate_low, Vector3(x, 0.525, back + 0.006 * (i % 2)), Vector3(0, 0, random.randf_range(-0.6, 0.6) if scrap else 0.0), finish)
		room.box(Vector3(gap + 0.03, top - 2.2, 0.07), plate_high, Vector3(x, (top + 2.2) / 2.0, back + 0.006 * (i % 2)))
		room.with_joint(Joint.NONE)
		if antique:
			var lines := TinMesh.new()
			_lines(lines, Vector3.ZERO, Vector2(gap - 0.3, 0.74), 1.0)
			room.merge(lines, Vector3(x, 0.54, back + 0.045), Vector3(0, -90, 0))
			lines = TinMesh.new()
			_lines(lines, Vector3.ZERO, Vector2(gap - 0.3, 0.9), 1.0, paint(3))
			room.merge(lines, Vector3(x, 2.95, back + 0.045), Vector3(0, -90, 0))
		# Fenster in die Nacht
		room.box(Vector3(gap - 0.4, 1.2, 0.02), Color(0.045, 0.07, 0.11), Vector3(x, 1.65, back - 0.01), Vector3.ZERO, Finish.GLOW)
		var frame := BRASS if antique else IRON
		var shine := Finish.METAL if antique else Finish.LACQUER
		for dx: float in [-0.5, 0.0, 0.5]:
			room.box(Vector3(0.06, 1.22, 0.08), frame, Vector3(x + dx * (gap - 0.4), 1.65, back + 0.04), Vector3.ZERO, shine)
		for y: float in [1.07, 1.9, 2.24]:
			room.box(Vector3(gap - 0.36, 0.055, 0.08), frame, Vector3(x, y, back + 0.045), Vector3.ZERO, shine)
		if i % 3 != 0 and not (antique and i % 3 == 1):
			for k in 4:
				nailed.box(Vector3(gap - 0.06, 0.25, 0.05), Color(0.46, 0.35, 0.26).darkened(random.randf_range(0.0, 0.3)), Vector3(x, 1.26 + k * 0.275, back + 0.11), Vector3(0, 0, [5, -4, 2, -6][(k + i) % 4]), Finish.WOOD)
				for e: float in [-0.7, 0.7]:
					nailed.sphere(0.025, IRON, Vector3(x + e, 1.26 + k * 0.275 + e * sin(deg_to_rad([5, -4, 2, -6][(k + i) % 4])), back + 0.137), Vector3(1, 1, 0.6), Vector3.ZERO, Finish.METAL, 8)
	for i in windows + 1:
		var x := clampf((i - windows / 2.0) * gap, -half + 0.05, half - 0.05)
		room.with_joint(Joint.RIVETS_SIDES if not antique else Joint.NONE, 0.028)
		room.box(Vector3(0.44, 1.2, 0.07), high if not scrap else [paint(3), paint(1), paint(0)][i % 3], Vector3(x, 1.65, back + 0.004))
		if not scrap:
			# Spanten, oben als Bogen nach vorn gezogen
			room.with_joint(Joint.RIVETS_SIDES if not antique else Joint.NONE, 0.026)
			room.box(Vector3(0.17, top, 0.05), IRON if not antique else low, Vector3(x, top / 2.0, back + 0.075))
			room.with_joint(Joint.NONE)
			room.box(Vector3(0.05, top, 0.13), IRON if not antique else BRASS, Vector3(x, top / 2.0, back + 0.1), Vector3.ZERO, Finish.LACQUER if not antique else Finish.METAL)
			for k in 4:
				var a := deg_to_rad(12.0 + k * 22.0)
				room.box(Vector3(0.06, 0.42, 0.13), IRON if not antique else BRASS, Vector3(x, top - 0.75 + sin(a) * 0.95, back + 1.02 - cos(a) * 0.95), Vector3(rad_to_deg(a), 0, 0), Finish.LACQUER if not antique else Finish.METAL)
		elif i > 0 and i < windows:
			room.weld(Vector3(x, 0.03, back + 0.045), Vector3(x + 0.02, 1.05, back + 0.045), 0.035)
			room.weld(Vector3(x, 2.25, back + 0.045), Vector3(x - 0.02, top, back + 0.045), 0.035)
	room.with_joint(Joint.RIVETS_LEVEL if style == Style.BOILER else Joint.NONE, 0.026)
	room.box(Vector3(wide, 0.14, 0.12), BRASS if antique else IRON, Vector3(0, 1.0, back + 0.05), Vector3.ZERO, Finish.METAL if antique else Finish.LACQUER)
	room.box(Vector3(wide, 0.16, 0.22), IRON if not antique else BRASS, Vector3(0, top, back + 0.03), Vector3.ZERO, Finish.METAL if antique else Finish.LACQUER)
	room.box(Vector3(wide, 0.13, 0.1), BLACK if not antique else paint(3), Vector3(0, 0.065, back + 0.06))
	room.with_joint(Joint.NONE)
	if scrap:
		for at: Array in [[-3.4, 0.55, 1.0, 0.6, 6, 2], [0.4, 0.5, 0.8, 0.5, -8, 0], [3.3, 0.6, 1.2, 0.5, 4, 3], [-0.5, 2.9, 1.1, 0.7, -5, 1], [5.6, 2.9, 0.9, 0.8, 7, 2]]:
			var p := TinMesh.new()
			p.patch(Vector3.ZERO, Vector2(at[2], at[3]) , 1.0, paint(at[5]), at[4], false)
			room.with_joint(Joint.NONE)
			var fix := TinMesh.new().with_joint(Joint.RIVETS, 0.03)
			fix.box(Vector3(at[2], at[3], 0.05), paint(at[5]), Vector3.ZERO)
			room.merge(fix, Vector3(at[0], at[1], back + 0.06), Vector3(0, 0, at[4]))
	# Rohre unter der Decke, mit Schellen, Ventilen und Manometer
	var pipe_finish := Finish.METAL
	room.pipe([Vector3(-half, 2.86, back + 0.27), Vector3(2.2, 2.86, back + 0.27), Vector3(2.2, 2.5, back + 0.27), Vector3(half, 2.5, back + 0.27)], 0.07, COPPER, pipe_finish)
	room.pipe([Vector3(-half, 2.62, back + 0.22), Vector3(half, 2.62, back + 0.22)], 0.036, IRON)
	for i in 9:
		var x := (i - 4) * 1.62 + 0.3
		room.barrel(0.1, 0.07, IRON, Vector3(x, 2.86 if x < 2.2 else 2.5, back + 0.27), Vector3(0, 0, 90), Finish.METAL, 14)
	room.ring(0.09, 0.13, Color(0.5, 0.1, 0.08), Vector3(1.2, 2.86, back + 0.5), Vector3(90, 0, 0), Finish.LACQUER, 20)
	room.cylinder(0.02, 0.02, 0.24, STEEL, Vector3(1.2, 2.86, back + 0.38), Vector3(90, 0, 0), Finish.METAL, 8)
	# Stirnwände und Tür zur Lok
	room.with_joint(Joint.RIVETS if not antique else Joint.NONE, 0.032)
	for side: float in [-1.0, 1.0]:
		for k in 2:
			room.box(Vector3(0.08, 2.9, (-back - 0.1) / 2.0), high.darkened(0.1 * k) if not scrap else paint(k + 1), Vector3(side * half, 1.45, back * (0.25 + 0.5 * k)))
		room.with_joint(Joint.RIVETS_SIDES if not antique else Joint.NONE, 0.028)
		room.box(Vector3(0.16, 2.95, 0.2), IRON if not antique else BRASS, Vector3(side * half, 1.47, -0.02), Vector3.ZERO, Finish.LACQUER if not antique else Finish.METAL)
		room.with_joint(Joint.RIVETS if not antique else Joint.NONE, 0.032)
	room.box(Vector3(0.06, 2.2, 1.1), Color(0.47, 0.13, 0.11), Vector3(half - 0.01, 1.12, 0.95))
	room.with_joint(Joint.NONE)
	for z: float in [0.38, 1.52]:
		room.box(Vector3(0.12, 2.3, 0.08), IRON, Vector3(half - 0.02, 1.15, z))
	room.sphere(0.05, BRASS, Vector3(half - 0.09, 1.05, 0.56), Vector3.ONE, Vector3.ZERO, Finish.METAL, 10)
