class_name StationWorks
extends RefCounted
## Halt „Alter Ofen“ in den drei Bauarten: Bahnsteig vor dem Gleis, Haus dahinter.

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint
const TOP := 0.5
const FROM := -5.2
const TO := 3.7
const NEAR := 0.88
const DEEP := 1.75


static func build(view: Node3D, _simulation: Simulation) -> void:
	var t := TinMesh.new()
	var lamps: Array[Vector3] = []
	match Works.style:
		Works.Style.BOILER:
			lamps = _iron(t)
			_letters(view, "Alter Ofen", Vector3(-0.6, 3.62, -0.21), 0.44, Color(0.95, 0.62, 0.3))
		Works.Style.SCRAP:
			lamps = _junk(t, view)
		_:
			lamps = _tin(t, view)
	t.build(view, Vector3.ZERO, 0.0, Patina.Use.HOUSE)
	for at in lamps:
		var glow := OmniLight3D.new()
		glow.position = at
		glow.light_color = Color(1.0, 0.68, 0.36)
		glow.light_energy = 2.4
		glow.omni_range = 4.2
		glow.light_cull_mask = 1
		view.add_child(glow)
	# Wartende
	var spots: Array[Array] = [[&"crow", -0.4, 1.35, 200], [&"pig", 0.5, 1.7, 165], [&"goat", 1.0, 1.45, 215], [&"fox", -2.2, 1.5, 120], [&"owl", 2.5, 1.35, 190], [&"crow", -2.7, 1.75, 60]]
	for spot in spots:
		TinMesh.place_mesh(view, Figures.guest(spot[0]), Vector3(spot[1], TOP, spot[2]), spot[3], Patina.Use.HOUSE, 0.28)


static func _letters(view: Node3D, text: String, at: Vector3, size: float, color: Color, turn := 0.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = Hud.FONT
	label.font_size = 96
	label.pixel_size = size / 96.0
	label.outline_size = 0
	label.modulate = color
	label.position = at
	label.rotation_degrees.y = turn
	label.double_sided = false
	view.add_child(label)


## A: genietetes Eisen wie bei einer alten Hochbahn
static func _iron(t: TinMesh) -> Array[Vector3]:
	var black := Works.BLACK
	var z := NEAR + DEEP / 2.0
	t.with_joint(Joint.RIVETS, 0.016)
	for i in 8:
		var wide := (TO - FROM) / 8.0
		t.box(Vector3(wide + 0.02, 0.03, DEEP), Works.IRON.darkened(0.1 * (i % 3)), Vector3(FROM + (i + 0.5) * wide, TOP - 0.015 - 0.004 * (i % 2), z))
	t.with_joint(Joint.RIVETS_DOUBLE, 0.015)
	for side: float in [NEAR + 0.03, NEAR + DEEP - 0.03]:
		t.box(Vector3(TO - FROM + 0.05, 0.2, 0.05), Works.paint(1), Vector3((FROM + TO) / 2.0, TOP - 0.13, side))
	t.with_joint(Joint.RIVETS_LEVEL, 0.014)
	for i in 6:
		var x := lerpf(FROM + 0.25, TO - 0.25, i / 5.0)
		for side: float in [NEAR + 0.1, NEAR + DEEP - 0.1]:
			t.box(Vector3(0.12, 0.3, 0.1), black, Vector3(x, 0.15, side))
			t.box(Vector3(0.26, 0.03, 0.2), black, Vector3(x, 0.015, side))
	t.with_joint(Joint.NONE)
	# Geländer zur Kamera hin offen, Stufen am Ende
	for k in 3:
		t.box(Vector3(0.24, 0.03, 0.9), Works.IRON, Vector3(FROM - 0.14 - k * 0.22, 0.38 - k * 0.13, z))
	# Dach auf Stützen hinter dem Gleis
	var back := -1.55
	for i in 4:
		var x := lerpf(FROM + 0.4, TO - 0.4, i / 3.0)
		t.with_joint(Joint.RIVETS_DOUBLE, 0.016)
		t.box(Vector3(0.16, 3.1, 0.16), black, Vector3(x, 1.55, back))
		t.with_joint(Joint.RIVETS, 0.02)
		t.box(Vector3(0.36, 0.05, 0.36), black, Vector3(x, 0.025, back))
		t.with_joint(Joint.RIVETS_LEVEL, 0.012)
		t.box(Vector3(0.08, 0.1, 1.5), black, Vector3(x, 2.85, back + 0.5), Vector3(-10, 0, 0))
		t.box(Vector3(0.05, 0.07, 0.8), black, Vector3(x, 2.55, back + 0.3), Vector3(-48, 0, 0))
	t.with_joint(Joint.RIVETS, 0.016)
	for i in 6:
		var wide := (TO - FROM + 0.6) / 6.0
		t.box(Vector3(wide + 0.04, 0.03, 1.9), Works.paint(1).darkened(0.1 * (i % 2)), Vector3(FROM - 0.3 + (i + 0.5) * wide, 3.05 + 0.006 * (i % 2), back + 0.4), Vector3(-10, 0, 0))
	t.with_joint(Joint.RIVETS_LEVEL, 0.014)
	t.box(Vector3(TO - FROM + 0.7, 0.22, 0.03), Works.paint(1), Vector3((FROM + TO) / 2.0, 3.13, back + 1.35))
	# Tafel
	t.with_joint(Joint.RIVETS, 0.018)
	t.box(Vector3(2.9, 0.56, 0.05), Color(0.13, 0.12, 0.12), Vector3(-0.6, 3.62, back + 1.3))
	t.with_joint(Joint.NONE)
	for x: float in [-1.7, 0.5]:
		t.box(Vector3(0.05, 0.5, 0.05), black, Vector3(x, 3.4, back + 1.26))
	var lamps: Array[Vector3] = []
	for x: float in [-3.6, -0.7, 2.3]:
		t.pipe([Vector3(x, 3.0, back + 1.2), Vector3(x, 2.72, back + 1.2)], 0.02, black)
		t.cylinder(0.24, 0.05, 0.12, Works.paint(2), Vector3(x, 2.68, back + 1.2), Vector3.ZERO, Finish.LACQUER, 22)
		t.sphere(0.075, Color(1.0, 0.74, 0.42), Vector3(x, 2.6, back + 1.2), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 12)
		lamps.append(Vector3(x, 2.45, back + 1.3))
	# Laternen auf dem Bahnsteig
	for x: float in [FROM + 0.35, TO - 0.3]:
		_post(t, Vector3(x, TOP, NEAR + DEEP - 0.2), black)
		lamps.append(Vector3(x, TOP + 1.7, NEAR + DEEP - 0.25))
	return lamps


static func _post(t: TinMesh, at: Vector3, color: Color, finish := Finish.LACQUER) -> void:
	t.cylinder(0.11, 0.05, 0.16, color, at + Vector3(0, 0.08, 0), Vector3.ZERO, finish, 18)
	t.barrel(0.03, 1.5, color, at + Vector3(0, 0.75, 0), Vector3.ZERO, finish, 14)
	for y: float in [0.35, 1.2]:
		t.ring(0.02, 0.055, color, at + Vector3(0, y, 0), Vector3.ZERO, finish, 16)
	t.cylinder(0.06, 0.11, 0.05, color, at + Vector3(0, 1.52, 0), Vector3.ZERO, finish, 6)
	t.cylinder(0.075, 0.1, 0.22, Color(1.0, 0.7, 0.38), at + Vector3(0, 1.66, 0), Vector3.ZERO, Finish.GLOW, 6)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		t.box(Vector3(0.014, 0.24, 0.014), color, at + Vector3(cos(a) * 0.095, 1.66, sin(a) * 0.095), Vector3.ZERO, finish)
	t.cylinder(0.14, 0.02, 0.12, color, at + Vector3(0, 1.83, 0), Vector3.ZERO, finish, 6)
	t.sphere(0.025, Works.BRASS, at + Vector3(0, 1.91, 0), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)


## B: zusammengesucht aus Kistenbrettern, Garnrollen, Wellblech und einer nackten Glühbirne
static func _junk(t: TinMesh, view: Node3D) -> Array[Vector3]:
	var random := RandomNumberGenerator.new()
	random.seed = 9
	var x := FROM
	while x < TO:
		var wide := random.randf_range(0.26, 0.5)
		t.box(Vector3(DEEP + random.randf_range(-0.1, 0.2), 0.05, wide - 0.02), Color(0.5, 0.37, 0.26).darkened(random.randf_range(0, 0.45)), Vector3(x + wide / 2.0, TOP - 0.025 + random.randf_range(-0.012, 0.0), NEAR + DEEP / 2.0 + random.randf_range(-0.02, 0.05)), Vector3(0, 90 + random.randf_range(-2, 2), 0), Finish.WOOD)
		x += wide
	for z: float in [NEAR + 0.2, NEAR + DEEP - 0.2]:
		t.box(Vector3(TO - FROM, 0.09, 0.09), Color(0.36, 0.26, 0.19), Vector3((FROM + TO) / 2.0, TOP - 0.1, z), Vector3.ZERO, Finish.WOOD)
		for i in 6:  # Garnrollen als Stützen
			var at := Vector3(lerpf(FROM + 0.3, TO - 0.3, i / 5.0), 0, z)
			var thread: Color = [Color(0.45, 0.12, 0.1), Color(0.2, 0.3, 0.28), Color(0.6, 0.45, 0.22), Color(0.3, 0.27, 0.25)][(i + int(z * 3.0)) % 4]
			t.cylinder(0.2, 0.15, 0.06, Color(0.55, 0.42, 0.29), at + Vector3(0, 0.03, 0), Vector3.ZERO, Finish.WOOD, 20)
			t.cylinder(0.15, 0.2, 0.06, Color(0.55, 0.42, 0.29), at + Vector3(0, 0.33, 0), Vector3.ZERO, Finish.WOOD, 20)
			t.cylinder(0.14, 0.14, 0.24, thread, at + Vector3(0, 0.18, 0), Vector3.ZERO, Finish.CLOTH, 20)
	# Schuppen hinter dem Gleis
	var back := -1.75
	for i in 5:
		var colors: Array[Color] = [Works.STEEL, Works.paint(1), Works.paint(0), Works.paint(2), Works.STEEL.darkened(0.2)]
		t.with_joint(Joint.RIVETS if i % 2 == 0 else Joint.NONE, 0.018)
		t.box(Vector3(1.2, 2.2 + 0.2 * sin(i * 2.0), 0.04), colors[i], Vector3(-3.6 + i * 1.16, 1.1, back - 0.8 + 0.02 * (i % 2)), Vector3(0, 0, random.randf_range(-1.5, 1.5)))
	t.with_joint(Joint.NONE)
	for i in 6:
		t.box(Vector3(2.9, 0.1, 0.1), Color(0.4, 0.29, 0.21), Vector3(-4.1 + i * 1.12, 1.35, back + 0.28), Vector3(0, 0, 90 + random.randf_range(-2, 2)), Finish.WOOD)
	var tin := TinMesh.new()
	for i in 3:
		for half: Array in [[80, 100]]:
			tin.curved(Vector2(3.4, 3.4), 2.3, half[0], half[1], [Works.STEEL, Works.paint(0), Works.STEEL.darkened(0.15)][i], Vector3(0, -3.4 + 0.01 * i, (i - 1) * 2.2), Finish.METAL if i != 1 else Finish.LACQUER, 6, 0.035, 16)
	t.merge(tin, Vector3(-1.3, 2.86, back - 0.15), Vector3(0, 90, 0))
	_letters(view, "Alter Ofen", Vector3(-1.2, 1.98, back + 0.46), 0.42, Color(0.95, 0.62, 0.3))
	t.box(Vector3(2.7, 0.5, 0.06), Color(0.3, 0.21, 0.15), Vector3(-1.2, 1.98, back + 0.4), Vector3(0, 0, -1), Finish.WOOD)
	# Kronkorken, Dosen, Streichholzkiste
	t.barrel(0.42, 1.1, Works.STEEL, Vector3(2.9, 0.55, back - 0.1), Vector3.ZERO, Finish.METAL, 28)
	for k in 5:
		t.ring(0.4, 0.44, Works.STEEL, Vector3(2.9, 0.2 + k * 0.17, back - 0.1), Vector3.ZERO, Finish.METAL, 28)
	t.pipe([Vector3(2.9, 1.05, back - 0.1), Vector3(2.9, 1.5, back - 0.1), Vector3(2.9, 1.62, back + 0.5)], 0.035, Works.COPPER, Finish.METAL)
	var lamps: Array[Vector3] = []
	# Glühbirnen an krummem Draht
	for spot: Array in [[-3.9, 1.0], [0.0, 1.0], [2.9, 1.0]]:
		var at := Vector3(spot[0], TOP, NEAR + DEEP - 0.15)
		t.pipe([at, at + Vector3(0.04, 1.2, 0), at + Vector3(0.0, 1.65, -0.05), at + Vector3(-0.1, 1.78, -0.35), at + Vector3(-0.1, 1.68, -0.5)], 0.018, Works.IRON, Finish.METAL)
		t.barrel(0.05, 0.1, Works.BRASS, at + Vector3(-0.1, 1.62, -0.5), Vector3.ZERO, Finish.METAL, 12)
		t.sphere(0.1, Color(1.0, 0.72, 0.38), at + Vector3(-0.1, 1.48, -0.5), Vector3(1, 1.25, 1), Vector3.ZERO, Finish.GLOW, 14)
		lamps.append(at + Vector3(-0.1, 1.4, -0.5))
	return lamps


## C: Bahnhof aus bedrucktem Blech, wie aus einem alten Katalog
static func _tin(t: TinMesh, view: Node3D) -> Array[Vector3]:
	var green := Works.paint(1)
	var cream := Works.paint(2)
	var red := Works.paint(3)
	var gold := Color(0.85, 0.66, 0.34)
	t.box(Vector3(TO - FROM, TOP, DEEP), red.darkened(0.25), Vector3((FROM + TO) / 2.0, TOP / 2.0 - 0.02, NEAR + DEEP / 2.0))
	for i in 9:  # Fliesen aufgedruckt
		for k in 2:
			t.box(Vector3(0.96, 0.02, 0.85), cream if (i + k) % 2 == 0 else Color(0.3, 0.27, 0.25), Vector3(FROM + 0.5 + i * 0.985, TOP - 0.01, NEAR + 0.44 + k * 0.87))
	for z: float in [NEAR + 0.01, NEAR + DEEP - 0.01]:
		t.box(Vector3(TO - FROM + 0.05, 0.05, 0.05), Works.BRASS, Vector3((FROM + TO) / 2.0, TOP - 0.01, z), Vector3.ZERO, Finish.METAL)
	for i in 18:
		t.box(Vector3(0.36, 0.26, 0.004), gold.darkened(0.3), Vector3(FROM + 0.27 + i * 0.494, 0.23, NEAR + DEEP + 0.002))
		t.box(Vector3(0.32, 0.22, 0.008), red.darkened(0.25), Vector3(FROM + 0.27 + i * 0.494, 0.23, NEAR + DEEP + 0.002))
	# Empfangsgebäude
	var back := -2.6
	var middle := -0.8
	t.box(Vector3(6.4, 0.5, 1.6), Color(0.36, 0.33, 0.3), Vector3(middle, 0.25, back))
	t.box(Vector3(6.2, 2.0, 1.4), cream, Vector3(middle, 1.5, back))
	t.box(Vector3(1.9, 3.1, 1.7), cream, Vector3(middle, 2.05, back))
	for x: float in [-3.1, -0.97, 0.97, 3.1]:
		for z: float in [back + 0.72, back + 0.87]:
			if (absf(x) > 2.0) == (z < back + 0.8):
				t.box(Vector3(0.12, 2.0 if absf(x) > 2.0 else 3.1, 0.04), green, Vector3(middle + x * 0.985, 1.5 if absf(x) > 2.0 else 2.05, z))
	for y: float in [0.62, 2.42]:
		t.box(Vector3(6.3, 0.07, 1.5), green, Vector3(middle, y, back))
	for x: float in [-2.55, -1.55, 1.55, 2.55]:
		t.box(Vector3(0.62, 1.1, 0.03), green, Vector3(middle + x, 1.45, back + 0.71))
		t.box(Vector3(0.5, 0.96, 0.04), Works.GLASS.darkened(0.15 if x < 2.0 else 0.5), Vector3(middle + x, 1.45, back + 0.715), Vector3.ZERO, Finish.GLOW)
		t.box(Vector3(0.03, 0.96, 0.06), green, Vector3(middle + x, 1.45, back + 0.715))
		t.box(Vector3(0.5, 0.03, 0.06), green, Vector3(middle + x, 1.62, back + 0.715))
	for x: float in [-0.24, 0.24]:
		t.box(Vector3(0.44, 1.3, 0.04), red, Vector3(middle + x, 1.1, back + 0.87))
		t.box(Vector3(0.3, 0.5, 0.05), Works.GLASS, Vector3(middle + x, 1.4, back + 0.872), Vector3.ZERO, Finish.GLOW)
		t.sphere(0.03, Works.BRASS, Vector3(middle + x * 0.25, 1.02, back + 0.91), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
	# Dächer: rot bedruckte Schindeln
	for side: float in [-1.0, 1.0]:
		t.box(Vector3(6.8, 0.04, 1.15), red, Vector3(middle, 2.78, back + side * 0.48), Vector3(side * 32, 0, 0))
		var gable := TinMesh.new()
		gable.box(Vector3(2.1, 0.04, 1.3), red, Vector3(0, 0, side * 0.52), Vector3(side * 38, 0, 0))
		t.merge(gable, Vector3(middle, 3.92, back), Vector3(0, 90, 0))
	for k in 6:
		t.box(Vector3(6.82, 0.05, 0.02), red.darkened(0.3), Vector3(middle, 2.52 + k * 0.105, back + 0.94 - k * 0.168), Vector3(32, 0, 0))
	t.plate([Vector2(-0.98, 0), Vector2(0.98, 0), Vector2(0, 0.78)], 1.66, cream, Vector3(middle, 3.58, back))
	for x: float in [-0.7, 0.7]:
		t.barrel(0.05, 0.7, Works.BRASS, Vector3(middle + x * 4.0, 3.35, back), Vector3.ZERO, Finish.METAL, 12)
	# Taschenuhr als Bahnhofsuhr
	t.ring(0.3, 0.37, Works.BRASS, Vector3(middle, 3.0, back + 0.9), Vector3(90, 0, 0), Finish.METAL, 32)
	t.cylinder(0.32, 0.32, 0.04, Color(0.95, 0.78, 0.5), Vector3(middle, 3.0, back + 0.88), Vector3(90, 0, 0), Finish.GLOW, 32)
	t.box(Vector3(0.025, 0.24, 0.02), Works.DARK_GLASS, Vector3(middle + 0.03, 3.1, back + 0.92), Vector3(0, 0, -14), Finish.PLAIN)
	t.box(Vector3(0.03, 0.17, 0.02), Works.DARK_GLASS, Vector3(middle - 0.07, 2.97, back + 0.92), Vector3(0, 0, 70), Finish.PLAIN)
	t.box(Vector3(2.3, 0.42, 0.05), green, Vector3(middle, 2.2, back + 0.93))
	t.box(Vector3(2.2, 0.32, 0.06), green.darkened(0.3), Vector3(middle, 2.2, back + 0.93))
	_letters(view, "Alter Ofen", Vector3(middle, 2.2, back + 0.97), 0.34, gold)
	var lamps: Array[Vector3] = [Vector3(middle, 1.9, back + 1.7)]
	for x: float in [FROM + 0.35, TO - 0.3]:
		_post(t, Vector3(x, TOP, NEAR + DEEP - 0.2), Works.BRASS, Finish.METAL)
		lamps.append(Vector3(x, TOP + 1.7, NEAR + DEEP - 0.25))
	return lamps
