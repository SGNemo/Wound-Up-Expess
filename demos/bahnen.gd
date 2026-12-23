class_name Looks
## Wie Bahnen, Buden, Schaltkästen und Wagen aussehen. Rechnet und entscheidet nichts,
## Plätze und Tasten setzt jahrmarkt.gd. Was sich bewegt, wird mit _gloss zu einem lackierten Stück.

static var gold := Kit.paint(Color(0.95, 0.7, 0.3), 0.28, 0.75)
static var red := Kit.paint(Color(0.72, 0.1, 0.13), 0.4)
static var cream := Kit.paint(Color(0.93, 0.87, 0.74), 0.5)
static var navy := Kit.paint(Color(0.1, 0.14, 0.34), 0.45)
static var teal := Kit.paint(Color(0.1, 0.42, 0.42), 0.45)
static var black := Kit.paint(Color(0.04, 0.04, 0.05), 0.4)
static var steel := Kit.paint(Color(0.55, 0.57, 0.62), 0.35, 0.6)
static var mirror := Kit.paint(Color(0.6, 0.72, 0.85), 0.08, 0.6, 0.12)
static var white := Kit.paint(Color(0.95, 0.94, 0.9), 0.5)
static var pink := Kit.paint(Color(0.95, 0.5, 0.62), 0.5)
static var stripes: Array = [Kit.cloth(Color(0.76, 0.1, 0.14)), Kit.cloth(Color(0.94, 0.89, 0.78))]


static func _gloss(node: Node3D) -> void:
	Mold.tint(node)
	for child in node.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = Kit.lacquer()


## Hängt loses Aussehen an einen festen Körper: Klotz zum Anfassen, Hülle zum Ansehen.
static func _shell(parent: Node3D, size: Vector3, at: Vector3) -> Array:
	var body := Kit.solid(parent, size, at)
	return [body, Mold.new(body)]


## ---- Schilder ----

## Bemaltes Brett mit Goldrahmen und Glühbirnen, von vorn und hinten zu lesen.
static func board(parent: Node3D, text: String, at: Vector3, wide: float, tall: float, back: Material, glow: Material, color := Color(1.0, 0.88, 0.6), turn := 0.0, both := true) -> Array[Label3D]:
	var node := Node3D.new()
	node.position = at
	node.rotation_degrees.y = turn
	parent.add_child(node)
	var mold := Mold.new(node)
	mold.box(Vector3(wide, tall, 0.12), Vector3.ZERO, back)
	for side: float in [-1.0, 1.0]:
		mold.box(Vector3(wide + 0.14, 0.09, 0.18), Vector3(0, side * tall / 2.0, 0), gold)
		mold.box(Vector3(0.09, tall + 0.14, 0.18), Vector3(side * wide / 2.0, 0, 0), gold)
		mold.ball(0.1, Vector3(side * wide / 2.0, tall / 2.0 + 0.1, 0), gold)
	mold.lathe([Vector2(tall * 0.42, 0), Vector2(tall * 0.42, 0.12), Vector2(0, 0.12)], Vector3(0, tall / 2.0, -0.06), gold, 14, true, Vector3(90, 0, 0), PI * 0.5, PI * 1.5)
	var count := maxi(3, int(wide / 0.42))
	for i in count:
		var x := -wide / 2.0 + wide * (i + 0.5) / count
		for face: float in ([-1.0, 1.0] if both else [1.0]):
			mold.ball(0.05, Vector3(x, tall / 2.0, face * 0.12), glow, Vector3.ONE, 8)
			mold.ball(0.05, Vector3(x, -tall / 2.0, face * 0.12), glow, Vector3.ONE, 8)
	mold.done()
	var out: Array[Label3D] = [Kit.sign(node, text, Vector3(0, -0.02, 0.075), tall * 0.62, color, Vector3.ZERO, 1.3)]
	if both:
		out.append(Kit.sign(node, text, Vector3(0, -0.02, -0.075), tall * 0.62, color, Vector3(0, 180, 0), 1.3))
	return out


## ---- Bedienung ----

static func panel(parent: Node3D, at: Vector3, lit: Material) -> StaticBody3D:
	var made := _shell(parent, Vector3(0.7, 1.3, 0.4), at)
	var mold: Mold = made[1]
	var yellow := Kit.paint(Color(0.88, 0.62, 0.1), 0.45, 0.1)
	mold.box(Vector3(0.62, 0.14, 0.36), Vector3(0, -0.58, 0), black)
	mold.box(Vector3(0.56, 0.72, 0.3), Vector3(0, -0.18, 0), yellow)
	for i in 5:  # Warnstreifen
		mold.box(Vector3(0.07, 0.2, 0.02), Vector3(-0.22 + i * 0.11, -0.4, 0.155), black, Vector3(0, 0, -28))
	mold.box(Vector3(0.7, 0.5, 0.34), Vector3(0, 0.34, 0.0), Kit.paint(Color(0.2, 0.23, 0.27), 0.5, 0.4), Vector3(-14, 0, 0))
	mold.box(Vector3(0.6, 0.4, 0.02), Vector3(0, 0.345, 0.175), Kit.paint(Color(0.36, 0.39, 0.43), 0.35, 0.6), Vector3(-14, 0, 0))
	for i in 2:  # Zeigergeräte
		var spot := Vector3(-0.17 + i * 0.2, 0.44, 0.165)
		mold.tube(0.085, 0.03, spot, gold, Vector3(76, 0, 0), -1.0, 14)
		mold.tube(0.07, 0.04, spot, white, Vector3(76, 0, 0), -1.0, 14)
		mold.box(Vector3(0.012, 0.06, 0.012), spot + Vector3(0.015, 0.02, 0.02), red, Vector3(-14, 0, -40 + i * 65))
	for i in 3:
		mold.ball(0.03, Vector3(-0.2 + i * 0.09, 0.27, 0.215), [Kit.paint(Color(1.0, 0.2, 0.15), 0.3, 0.0, 2.0), lit, Kit.paint(Color(0.3, 1.0, 0.4), 0.3, 0.0, 1.5)][i], Vector3.ONE, 8)
	mold.box(Vector3(0.07, 0.24, 0.03), Vector3(0.24, 0.33, 0.19), black, Vector3(-14, 0, 0))
	mold.rod(Vector3(0.24, 0.3, 0.19), Vector3(0.24, 0.48, 0.4), 0.018, steel)
	mold.ball(0.05, Vector3(0.24, 0.5, 0.42), red)
	mold.rod(Vector3(-0.3, 0.6, -0.1), Vector3(-0.3, 0.78, -0.1), 0.02, steel)
	mold.ball(0.07, Vector3(-0.3, 0.82, -0.1), lit)
	mold.done()
	return made[0]


## Registrierkasse auf einem Fass.
static func till(parent: Node3D, at: Vector3) -> StaticBody3D:
	var made := _shell(parent, Vector3(0.55, 0.8, 0.45), at)
	var mold: Mold = made[1]
	var wood := Kit.skin("dielen", Color(0.62, 0.42, 0.3), 0.7)
	mold.lathe([Vector2(0.2, -0.4), Vector2(0.27, -0.2), Vector2(0.27, -0.12), Vector2(0.2, 0.06), Vector2(0, 0.06)], Vector3.ZERO, wood, 14, false)
	for y: float in [-0.32, 0.0]:
		mold.tube(0.245, 0.04, Vector3(0, y, 0), steel, Vector3.ZERO, -1.0, 14)
	var green := Kit.paint(Color(0.1, 0.42, 0.26), 0.35, 0.3)
	mold.box(Vector3(0.5, 0.12, 0.42), Vector3(0, 0.13, 0), green)
	mold.box(Vector3(0.44, 0.04, 0.02), Vector3(0, 0.13, 0.215), gold)
	mold.box(Vector3(0.42, 0.24, 0.24), Vector3(0, 0.29, -0.06), green)
	mold.box(Vector3(0.36, 0.1, 0.14), Vector3(0, 0.44, -0.08), gold)
	for i in 4:
		for k in 3:
			mold.tube(0.02, 0.05, Vector3(-0.13 + i * 0.087, 0.25 + k * 0.055, 0.09 - k * 0.025), white, Vector3(40, 0, 0), -1.0, 8)
	mold.rod(Vector3(0.23, 0.25, 0), Vector3(0.31, 0.36, 0.08), 0.015, steel)
	mold.ball(0.03, Vector3(0.32, 0.37, 0.09), red)
	mold.done()
	return made[0]


## Drehkreuz mit rot-weißem Pfosten.
static func gate(parent: Node3D, at: Vector3) -> StaticBody3D:
	var made := _shell(parent, Vector3(0.4, 1.0, 0.4), at)
	var mold: Mold = made[1]
	var blue := Kit.paint(Color(0.12, 0.34, 0.75), 0.35, 0.3)
	mold.box(Vector3(0.3, 0.95, 0.42), Vector3(0, -0.02, 0), blue)
	mold.box(Vector3(0.34, 0.06, 0.46), Vector3(0, 0.47, 0), steel)
	mold.box(Vector3(0.36, 0.1, 0.48), Vector3(0, -0.45, 0), black)
	mold.box(Vector3(0.31, 0.1, 0.43), Vector3(0, 0.12, 0), gold)
	mold.ball(0.09, Vector3(-0.19, 0.28, 0), steel)
	for i in 3:
		var angle := i * TAU / 3.0 + 0.5
		mold.rod(Vector3(-0.19, 0.28, 0), Vector3(-0.42, 0.28 + sin(angle) * 0.42, cos(angle) * 0.42), 0.022, steel)
	for x: float in [-0.95]:
		for i in 5:
			mold.tube(0.045, 0.2, Vector3(x, -0.4 + i * 0.2, 0), red if i % 2 == 0 else white, Vector3.ZERO, -1.0, 10)
		mold.ball(0.07, Vector3(x, 0.56, 0), gold)
	mold.ball(0.05, Vector3(0, 0.54, 0), Kit.paint(Color(0.3, 1.0, 0.45), 0.3, 0.0, 2.5), Vector3.ONE, 8)
	mold.done()
	return made[0]


## Werkzeugschrank mit Stern: hier wird ausgebaut.
static func workshop(parent: Node3D, at: Vector3) -> StaticBody3D:
	var made := _shell(parent, Vector3(0.4, 1.0, 0.4), at)
	var mold: Mold = made[1]
	mold.box(Vector3(0.5, 0.78, 0.36), Vector3(0, -0.03, 0), red)
	mold.box(Vector3(0.53, 0.05, 0.4), Vector3(0, 0.38, 0), steel)
	for i in 4:
		mold.box(Vector3(0.44, 0.13, 0.02), Vector3(0, -0.31 + i * 0.17, 0.185), Kit.paint(Color(0.85, 0.16, 0.17), 0.35))
		mold.box(Vector3(0.26, 0.022, 0.03), Vector3(0, -0.28 + i * 0.17, 0.205), steel)
	for x: float in [-0.18, 0.18]:
		for z: float in [-0.12, 0.12]:
			mold.tube(0.05, 0.05, Vector3(x, -0.45, z), black, Vector3(0, 0, 90), -1.0, 10)
	# Hammer, Schlüssel und Ölkanne obendrauf
	mold.rod(Vector3(-0.2, 0.43, 0.1), Vector3(0.08, 0.43, 0.06), 0.016, Kit.paint(Color(0.55, 0.35, 0.18), 0.8))
	mold.box(Vector3(0.05, 0.05, 0.13), Vector3(0.09, 0.44, 0.06), steel)
	mold.tube(0.07, 0.1, Vector3(0.14, 0.46, -0.08), gold, Vector3.ZERO, 0.03)
	mold.rod(Vector3(0.14, 0.5, -0.08), Vector3(0.02, 0.6, -0.08), 0.01, gold)
	mold.done()
	return made[0]


## ---- Karussell ----

const BEASTS: Array[StringName] = [&"pferd", &"ente", &"pferd", &"schwein", &"pferd", &"huhn"]

## Alles, was sich mit der Platte dreht.
static func carousel(plate: Node3D, glow: Material) -> void:
	var mold := Mold.new(plate)
	var floor_look := Kit.own_skin("dielen", Color(0.75, 0.5, 0.42), 1.4)
	mold.lathe([Vector2(4.0, -0.15), Vector2(4.0, 0.15), Vector2(0, 0.15)], Vector3.ZERO, floor_look, 36)
	mold.lathe([Vector2(4.02, -0.17), Vector2(4.08, -0.17), Vector2(4.08, -0.08), Vector2(4.02, -0.08)], Vector3.ZERO, gold, 36)
	mold.lathe([Vector2(4.03, 0.02), Vector2(4.14, 0.02), Vector2(4.14, 0.12), Vector2(4.03, 0.12)], Vector3.ZERO, glow, 36)
	# Säule mit Spiegeln
	mold.lathe([Vector2(1.05, 0.15), Vector2(1.05, 0.4), Vector2(0.85, 0.55), Vector2(0.75, 0.6)], Vector3.ZERO, gold, 12)
	mold.lathe([Vector2(0.75, 0.6), Vector2(0.75, 3.0)], Vector3.ZERO, red, 12)
	mold.lathe([Vector2(0.75, 3.0), Vector2(0.95, 3.2), Vector2(1.25, 3.6), Vector2(1.25, 3.7)], Vector3.ZERO, gold, 12)
	for i in 12:
		var angle := i * TAU / 12.0 + PI / 12.0
		var out := Vector3(sin(angle), 0, cos(angle))
		if i % 2 == 0:
			mold.box(Vector3(0.28, 1.7, 0.05), out * 0.74 + Vector3(0, 1.8, 0), mirror, Vector3(0, rad_to_deg(angle), 0))
			mold.box(Vector3(0.36, 0.08, 0.1), out * 0.75 + Vector3(0, 2.7, 0), gold, Vector3(0, rad_to_deg(angle), 0))
			mold.box(Vector3(0.36, 0.08, 0.1), out * 0.75 + Vector3(0, 0.9, 0), gold, Vector3(0, rad_to_deg(angle), 0))
		else:
			for k in 5:
				mold.ball(0.045, out * 0.76 + Vector3(0, 1.0 + k * 0.4, 0), glow, Vector3.ONE, 8)
	# Dach, Blenden mit Spiegeln, Birnen an den Sparren
	mold.canopy(4.35, 4.15, 6.0, 24, stripes, 1.5, 0.0)
	mold.lathe([Vector2(4.2, 3.7), Vector2(1.2, 3.95)], Vector3.ZERO, Kit.cloth(Color(0.12, 0.13, 0.32)), 24)
	for i in 12:
		var angle := (i + 0.5) * TAU / 12.0
		var turned := Vector3(0, rad_to_deg(angle), 0)
		var out := Vector3(sin(angle), 0, cos(angle))
		var wide := 2.0 * 4.28 * tan(PI / 12.0)
		mold.box(Vector3(wide, 0.62, 0.08), out * 4.24 + Vector3(0, 3.92, 0), red if i % 2 == 0 else teal, turned)
		mold.box(Vector3(wide, 0.07, 0.16), out * 4.26 + Vector3(0, 4.24, 0), gold, turned)
		mold.box(Vector3(wide, 0.07, 0.16), out * 4.26 + Vector3(0, 3.6, 0), gold, turned)
		mold.tube(0.2, 0.05, out * 4.3 + Vector3(0, 3.92, 0), gold, Vector3(90, rad_to_deg(angle), 0), -1.0, 16)
		mold.tube(0.15, 0.07, out * 4.3 + Vector3(0, 3.92, 0), mirror, Vector3(90, rad_to_deg(angle), 0), -1.0, 16)
		var corner := i * TAU / 12.0
		var edge := Vector3(sin(corner), 0, cos(corner))
		mold.ball(0.12, edge * 4.42 + Vector3(0, 4.26, 0), glow, Vector3.ONE, 10)
		mold.lathe([Vector2(0.07, -0.42), Vector2(0.11, -0.3), Vector2(0.11, 0.3), Vector2(0.05, 0.4)], edge * 4.42 + Vector3(0, 3.92, 0), gold, 8)
		for k in 3:
			mold.ball(0.06, (edge * (1.7 + k * 0.95)) + Vector3(0, 3.78 - k * 0.08, 0), glow, Vector3.ONE, 8)
		for k in 3:  # unter der Blende
			mold.ball(0.045, out.rotated(Vector3.UP, (k - 1) * 0.15) * 4.3 + Vector3(0, 3.53, 0), glow, Vector3.ONE, 8)
	mold.lathe([Vector2(0.3, 5.85), Vector2(0.16, 6.1), Vector2(0.3, 6.3), Vector2(0.06, 6.6), Vector2(0.03, 7.3), Vector2(0, 7.3)], Vector3.ZERO, gold, 12)
	mold.sheet(PackedVector3Array([Vector3(0.03, 7.25, 0), Vector3(0.85, 7.05, 0.1), Vector3(0.03, 6.85, 0)]), stripes[0])
	mold.done()


## Reittier, Rücken etwa bei y = 0,3, Nase nach +z.
static func beast(kind: StringName, parent: Node3D, number: int) -> void:
	var node := Node3D.new()
	parent.add_child(node)
	var mold := Mold.new(node)
	match kind:
		&"pferd":
			_horse(mold, [Color(0.94, 0.92, 0.88), Color(0.24, 0.16, 0.13), Color(0.83, 0.62, 0.36)][number % 3], [Color(0.75, 0.1, 0.16), Color(0.1, 0.5, 0.5), Color(0.3, 0.16, 0.5)][number % 3])
		&"ente":
			var yellow := Kit.paint(Color(1.0, 0.78, 0.1))
			mold.ball(0.5, Vector3(0, -0.05, -0.05), yellow, Vector3(0.95, 0.78, 1.25), 18)
			mold.ball(0.3, Vector3(0, 0.1, -0.62), yellow, Vector3(0.7, 0.9, 0.7), 12)
			mold.ball(0.34, Vector3(0, 0.62, 0.45), yellow, Vector3.ONE, 16)
			mold.ball(0.2, Vector3(0, 0.55, 0.78), Kit.paint(Color(1.0, 0.42, 0.08)), Vector3(1.1, 0.35, 1.0), 12)
			for side: float in [-1.0, 1.0]:
				mold.ball(0.06, Vector3(side * 0.16, 0.74, 0.71), Kit.paint(Color(0.02, 0.02, 0.02)), Vector3.ONE, 8)
				mold.ball(0.3, Vector3(side * 0.44, 0.02, -0.12), Kit.paint(Color(0.95, 0.66, 0.06)), Vector3(0.35, 0.6, 1.1), 12)
			_saddle(mold, Color(0.15, 0.3, 0.7), 0.36)
		&"schwein":
			var skin := Kit.paint(Color(0.96, 0.6, 0.64))
			var dark := Kit.paint(Color(0.85, 0.42, 0.5))
			mold.ball(0.44, Vector3(0, -0.08, -0.05), skin, Vector3(0.9, 0.86, 1.3), 18)
			mold.ball(0.31, Vector3(0, 0.22, 0.6), skin, Vector3.ONE, 16)
			mold.tube(0.13, 0.16, Vector3(0, 0.18, 0.92), dark, Vector3(90, 0, 0), -1.0, 12)
			for side: float in [-1.0, 1.0]:
				mold.ball(0.03, Vector3(side * 0.05, 0.18, 1.0), Kit.paint(Color(0.4, 0.12, 0.18)), Vector3.ONE, 6)
				mold.ball(0.045, Vector3(side * 0.13, 0.33, 0.86), Kit.paint(Color(0.02, 0.02, 0.02)), Vector3.ONE, 8)
				mold.tube(0.12, 0.2, Vector3(side * 0.2, 0.5, 0.56), dark, Vector3(20, 0, -side * 28), 0.01, 8)
				for z: float in [-0.36, 0.32]:
					mold.limb(Vector3(side * 0.22, -0.3, z), Vector3(side * 0.23, -0.62, z + 0.08 * side), 0.11, 0.09, skin, 8)
					mold.tube(0.1, 0.08, Vector3(side * 0.23, -0.68, z + 0.08 * side), dark, Vector3.ZERO, -1.0, 8)
				for k in 4:  # Flügelchen
					mold.limb(Vector3(side * 0.36, 0.12, -0.05 - k * 0.07), Vector3(side * (0.95 - k * 0.12), 0.6 - k * 0.16, -0.25 - k * 0.09), 0.07, 0.035, Kit.paint(Color(0.97, 0.96, 0.93)), 7)
			for k in 7:
				mold.ball(0.03, Vector3(sin(k * 1.1) * 0.06, 0.08 + cos(k * 1.1) * 0.06, -0.62 - k * 0.025), dark, Vector3.ONE, 6)
			_saddle(mold, Color(0.35, 0.2, 0.6), 0.32)
		&"huhn":
			var bird := Booths._chicken(Color(0.8, 0.28, 0.1))
			parent.add_child(bird)
			bird.scale = Vector3.ONE * 2.5
			bird.rotation_degrees.y = -90
			bird.position = Vector3(0, -0.88, -0.1)
			_saddle(mold, Color(0.1, 0.45, 0.4), 0.4)
	mold.tube(0.035, 5.0, Vector3(0, 1.0, 0), gold, Vector3.ZERO, -1.0, 8)
	mold.ball(0.07, Vector3(0, 0.95, 0), gold, Vector3.ONE, 8)
	mold.done()
	_gloss(node)


static func _saddle(mold: Mold, color: Color, y: float) -> void:
	var cloth := Kit.paint(color)
	mold.ball(0.34, Vector3(0, y - 0.13, -0.08), cloth, Vector3(1.05, 0.55, 0.85), 12)
	mold.ball(0.13, Vector3(0, y + 0.07, -0.32), Kit.paint(Color(0.35, 0.18, 0.1)), Vector3(1.5, 0.9, 0.5), 10)
	mold.ball(0.09, Vector3(0, y + 0.08, 0.14), Kit.paint(Color(0.35, 0.18, 0.1)), Vector3(1.0, 1.0, 0.6), 8)


static func _horse(mold: Mold, coat_color: Color, cloth: Color) -> void:
	var coat := Kit.paint(coat_color)
	var hair := Kit.paint(Color(0.96, 0.86, 0.6) if coat_color.v < 0.5 else Color(0.32, 0.2, 0.14))
	var trim := Kit.paint(cloth)
	mold.ball(0.29, Vector3(0, 0, 0.3), coat, Vector3(0.95, 1.05, 1.1), 16)
	mold.ball(0.3, Vector3(0, 0.02, -0.4), coat, Vector3(0.98, 1.02, 1.0), 16)
	mold.limb(Vector3(0, -0.01, 0.3), Vector3(0, 0, -0.4), 0.27, 0.27, coat, 14)
	mold.limb(Vector3(0, 0.12, 0.42), Vector3(0, 0.66, 0.72), 0.2, 0.125, coat, 12)
	mold.limb(Vector3(0, 0.72, 0.76), Vector3(0, 0.5, 1.12), 0.135, 0.085, coat, 12)
	mold.ball(0.075, Vector3(0, 0.45, 1.16), Kit.paint(coat_color.darkened(0.3)), Vector3(1.0, 0.8, 0.9), 8)
	for side: float in [-1.0, 1.0]:
		mold.tube(0.045, 0.17, Vector3(side * 0.07, 0.9, 0.7), coat, Vector3(-10, 0, -side * 12), 0.005, 8)
		mold.ball(0.028, Vector3(side * 0.11, 0.7, 0.88), Kit.paint(Color(0.02, 0.02, 0.02)), Vector3.ONE, 8)
		mold.rod(Vector3(side * 0.09, 0.52, 1.08), Vector3(side * 0.13, 0.78, 0.72), 0.014, trim)
		mold.rod(Vector3(side * 0.09, 0.52, 1.08), Vector3(side * 0.2, 0.35, 0.2), 0.012, trim)
		# Galopp: vorn angezogen und gestreckt, hinten abgestoßen
		var near := side > 0.0
		var knee := Vector3(side * 0.16, -0.36, 0.78 if near else 0.62)
		mold.limb(Vector3(side * 0.15, -0.1, 0.42), knee, 0.12, 0.065, coat, 8)
		var hoof := knee + (Vector3(0, -0.3, -0.18) if near else Vector3(0, -0.12, 0.36))
		mold.limb(knee, hoof, 0.062, 0.045, coat, 8)
		mold.tube(0.07, 0.09, hoof, hair, Vector3(35 if near else -60, 0, 0), 0.055, 8)
		var hock := Vector3(side * 0.17, -0.36, -0.72 if near else -0.5)
		mold.limb(Vector3(side * 0.16, -0.06, -0.45), hock, 0.15, 0.065, coat, 8)
		var heel := hock + Vector3(0, -0.28, -0.2)
		mold.limb(hock, heel, 0.062, 0.045, coat, 8)
		mold.tube(0.07, 0.09, heel, hair, Vector3(30, 0, 0), 0.055, 8)
	for i in 7:  # Mähne
		var share := i / 6.0
		mold.ball(0.1 - share * 0.02, Vector3(sin(i * 2.0) * 0.04, 0.3 + share * 0.6, 0.36 + share * 0.26), hair, Vector3(0.6, 1.2, 0.8), 8)
	mold.ball(0.06, Vector3(0, 0.86, 0.85), hair, Vector3(0.8, 1.0, 1.2), 8)
	for i in 6:  # Schweif
		mold.ball(0.1 - i * 0.008, Vector3(sin(i * 0.9) * 0.05, 0.16 - i * 0.09, -0.68 - sin(i * 0.5) * 0.14), hair, Vector3(0.7, 1.2, 0.8), 8)
	mold.tube(0.3, 0.05, Vector3(0, 0, 0.32), trim, Vector3(90, 0, 0), -1.0, 16)
	mold.ball(0.05, Vector3(0, -0.02, 0.62), Kit.paint(Color(0.95, 0.75, 0.3)), Vector3.ONE, 8)
	_saddle(mold, cloth, 0.34)


## ---- Riesenrad ----

static func wheel_frame(ride: Node3D, glow: Material) -> void:
	var mold := Mold.new(ride)
	var iron := Kit.paint(Color(0.86, 0.86, 0.9), 0.4, 0.25)
	for z: float in [-1.45, 1.45]:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(side * 4.0, 0, z)
			var top := Vector3(side * 0.15, 7.4, z)
			var inner := Vector3(side * 3.2, 0, z)
			mold.rod(foot, top, 0.13, iron, 8)
			mold.rod(inner, top, 0.09, iron, 8)
			mold.box(Vector3(1.4, 0.3, 0.7), Vector3(side * 3.6, 0.15, z), Kit.paint(Color(0.35, 0.35, 0.38), 0.9))
			for i in 6:  # Streben im Zickzack
				var a := foot.lerp(top, i / 7.0)
				var b := inner.lerp(top, (i + 1) / 7.0)
				mold.rod(a, b, 0.035, iron, 5)
			for i in 14:
				mold.ball(0.065, foot.lerp(top, (i + 0.5) / 14.0) + Vector3(0, 0, signf(z) * 0.15), glow, Vector3.ONE, 8)
		mold.rod(Vector3(-2.6, 2.4, z), Vector3(2.6, 2.4, z), 0.06, iron)
	for side: float in [-1.0, 1.0]:  # Geländer, nur zum Ansehen
		for k in 2:
			mold.rod(Vector3(side * 6.4, 0.5 + k * 0.45, -1.8), Vector3(side * 4.4, 0.5 + k * 0.45, -1.8), 0.03, gold)
		for i in 3:
			mold.rod(Vector3(side * (4.4 + i), 0, -1.8), Vector3(side * (4.4 + i), 1.0, -1.8), 0.04, red)
	mold.done()
	board(ride, "RIESENRAD", Vector3(0, 3.1, 1.75), 4.0, 0.85, navy, glow)


static func wheel_hub(hub: Node3D, glow: Material) -> void:
	var mold := Mold.new(hub)
	var spoke := Kit.paint(Color(0.86, 0.86, 0.9), 0.4, 0.25)
	for z: float in [-0.8, 0.8]:
		mold.lathe([Vector2(5.9, -0.05), Vector2(6.08, -0.05), Vector2(6.08, 0.05), Vector2(5.9, 0.05), Vector2(5.9, -0.05)], Vector3(0, 0, z), glow, 64, true, Vector3(90, 0, 0))
		mold.lathe([Vector2(4.3, -0.03), Vector2(4.4, -0.03), Vector2(4.4, 0.03), Vector2(4.3, 0.03), Vector2(4.3, -0.03)], Vector3(0, 0, z), spoke, 48, true, Vector3(90, 0, 0))
		for i in 16:
			var angle := i * TAU / 16.0
			var out := Vector3(sin(angle), cos(angle), 0)
			mold.rod(Vector3(0, 0, z * 1.4), out * 5.95 + Vector3(0, 0, z), 0.045 if i % 2 == 0 else 0.022, spoke, 6)
			var next := Vector3(sin(angle + TAU / 16.0), cos(angle + TAU / 16.0), 0)
			mold.rod(out * 4.35 + Vector3(0, 0, z), next * 5.95 + Vector3(0, 0, z), 0.022, spoke, 5)
			mold.rod(next * 4.35 + Vector3(0, 0, z), out * 5.95 + Vector3(0, 0, z), 0.022, spoke, 5)
			if i % 2 == 0:
				for k in 6:
					mold.ball(0.07, out * (0.9 + k * 0.62) + Vector3(0, 0, z * (1.32 - k * 0.05) + signf(z) * 0.05), glow, Vector3.ONE, 8)
				mold.rod(out * 6.0 - Vector3(0, 0, 0.85), out * 6.0 + Vector3(0, 0, 0.85), 0.05, spoke, 8)
		# Sonne in der Mitte
		var face := signf(z)
		for i in 12:
			var angle := i * TAU / 12.0
			var out := Vector3(sin(angle), cos(angle), 0)
			var side := Vector3(cos(angle), -sin(angle), 0)
			mold.sheet(PackedVector3Array([out * 0.5 + side * 0.17 + Vector3(0, 0, face * 1.4), out * (1.15 if i % 2 == 0 else 0.85) + Vector3(0, 0, face * 1.4), out * 0.5 - side * 0.17 + Vector3(0, 0, face * 1.4)]), Kit.cloth(Color(1.0, 0.72, 0.2)))
		mold.tube(0.58, 0.16, Vector3(0, 0, face * 1.4), gold, Vector3(90, 0, 0), -1.0, 24)
		mold.tube(0.42, 0.2, Vector3(0, 0, face * 1.4), red, Vector3(90, 0, 0), -1.0, 24)
		mold.ball(0.2, Vector3(0, 0, face * 1.5), glow, Vector3(1, 1, 0.5), 12)
	mold.tube(0.28, 2.9, Vector3.ZERO, spoke, Vector3(90, 0, 0))
	mold.done()


## Runde Gondel mit Schirm, hängt am Ursprung.
static func gondola(cabin: Node3D, color: Color) -> void:
	var mold := Mold.new(cabin)
	var paint := Kit.paint(color)
	var trim := Kit.paint(Color(0.95, 0.9, 0.78))
	mold.lathe([Vector2(0.35, -1.46), Vector2(0.62, -1.4), Vector2(0.8, -1.2), Vector2(0.84, -0.9)], Vector3.ZERO, paint, 20, false)
	mold.lathe([Vector2(0.79, -0.9), Vector2(0.76, -1.2), Vector2(0.55, -1.35), Vector2(0, -1.36)], Vector3.ZERO, Kit.paint(color.darkened(0.5)), 20, false)
	mold.lathe([Vector2(0.86, -0.93), Vector2(0.9, -0.88), Vector2(0.86, -0.82), Vector2(0.77, -0.86)], Vector3.ZERO, trim, 20, false)
	mold.lathe([Vector2(0.835, -1.12), Vector2(0.855, -1.06), Vector2(0.86, -1.0)], Vector3.ZERO, trim, 20, false)
	for i in 5:
		var angle := i * TAU / 5.0 + 0.6
		var out := Vector3(sin(angle), 0, cos(angle))
		mold.rod(out * 0.82 + Vector3(0, -0.85, 0), out * 0.82 + Vector3(0, 0.12, 0), 0.025, trim, 6)
	for i in 10:
		var a := (i - 0.5) * TAU / 10.0
		var b := (i + 0.5) * TAU / 10.0
		var look := paint if i % 2 == 0 else trim
		var rows: Array[PackedVector3Array] = []
		for point: Vector2 in [Vector2(1.02, 0.0), Vector2(1.04, 0.12), Vector2(0.66, 0.34), Vector2(0.03, 0.52)]:
			rows.append(PackedVector3Array([Vector3(sin(b) * point.x, point.y, cos(b) * point.x), Vector3(sin(a) * point.x, point.y, cos(a) * point.x)]))
		mold.surface(rows, look, true)
		rows.reverse()  # von unten zu sehen
		mold.surface(rows, look, true)
	mold.ball(0.09, Vector3(0, 0.56, 0), trim, Vector3.ONE, 8)
	mold.done()
	_gloss(cabin)


## ---- Schiffschaukel ----

static func ship_frame(ride: Node3D, glow: Material) -> void:
	var mold := Mold.new(ride)
	var paint := Kit.paint(Color(0.42, 0.2, 0.55), 0.4, 0.1)
	for z: float in [-1.6, 1.6]:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(side * 4.6, 0, z)
			var top := Vector3(side * 0.1, 6.55, z)
			var inner := Vector3(side * 3.9, 0, z)
			mold.rod(foot, top, 0.15, paint, 8)
			mold.rod(inner, top, 0.1, paint, 8)
			for i in 6:
				mold.rod(foot.lerp(top, i / 7.0), inner.lerp(top, (i + 1) / 7.0), 0.04, gold, 5)
			for i in 13:
				mold.ball(0.07, foot.lerp(top, (i + 0.5) / 13.0) + Vector3(0, 0, signf(z) * 0.17), glow, Vector3.ONE, 8)
			mold.box(Vector3(1.5, 0.28, 0.8), Vector3(side * 4.25, 0.14, z), Kit.skin("dielen", Color(0.5, 0.35, 0.3), 1.0))
	mold.rod(Vector3(0, 6.5, -1.9), Vector3(0, 6.5, 1.9), 0.2, steel, 14)
	for z: float in [-1.9, 1.9]:
		mold.tube(0.4, 0.12, Vector3(0, 6.45, z), gold, Vector3(90, 0, 0), -1.0, 20)
		mold.tube(0.27, 0.16, Vector3(0, 6.45, z), red, Vector3(90, 0, 0), -1.0, 20)
	for side: float in [-1.0, 1.0]:
		mold.rod(Vector3(side * 0.12, 6.6, 0.0), Vector3(side * 1.4, 7.4, 0), 0.05, paint)
	mold.done()
	board(ride, "SCHIFFSCHAUKEL", Vector3(0, 7.75, 0), 5.2, 0.85, teal, glow)


static func _hull(t: float) -> Vector3:  ## Kiel, Bordwand, halbe Breite an der Stelle t von -1 bis 1
	var far := absf(t)
	return Vector3(-5.75 + 1.35 * pow(far, 2.8), -4.72 + 1.15 * pow(far, 2.2), 1.02 * (1.0 - pow(far, 3.4)) + 0.05)


static func ship(swing: Node3D, glow: Material) -> void:
	var mold := Mold.new(swing)
	var planks := Kit.own_skin("dielen", Color(0.85, 0.5, 0.3), 1.2)
	var dark := Kit.own_skin("dielen", Color(0.5, 0.32, 0.25), 1.0)
	var paint := Kit.paint(Color(0.62, 0.09, 0.12), 0.45)
	for layer in 3:  # unten bemalt, oben Holz, innen dunkel
		var rows: Array[PackedVector3Array] = []
		for i in 21:
			var t := i / 10.0 - 1.0
			var form := _hull(t)
			var row := PackedVector3Array()
			for k in 17:
				var s := k / 8.0 - 1.0
				if layer == 0:
					s *= 0.6
				var tall := 1.0 - cos(s * PI / 2.0)
				var spot := Vector3(t * 3.75, lerpf(form.x, form.y, tall), sin(s * PI / 2.0) * form.z)
				if layer == 0:
					spot += Vector3(0, -0.012, signf(s) * 0.012)
				elif layer == 2:
					spot = Vector3(spot.x * 0.985, spot.y + 0.05 * (1.0 - tall), spot.z * 0.93)
				row.append(spot)
			rows.append(row)
		mold.surface(rows, [paint, planks, dark][layer], false, layer == 2)
	mold.box(Vector3(4.6, 0.06, 1.7), Vector3(0, -5.08, 0), dark)
	for i in 4:
		mold.box(Vector3(0.3, 0.07, 1.6), Vector3(-1.75 + i * 1.12, -4.72, 0), Kit.own_skin("dielen", Color(0.8, 0.55, 0.4), 0.8))
	for side: float in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for i in 21:
			var t := i / 10.0 - 1.0
			var form := _hull(t)
			var spot := Vector3(t * 3.75, form.y, side * form.z)
			if i > 0:
				mold.rod(last, spot, 0.05, gold, 6)
				mold.rod(last + Vector3(0, -0.5, side * 0.015), spot + Vector3(0, -0.5, side * 0.015), 0.035, glow, 6) if absf(t) < 0.75 else null
			if i % 2 == 1:
				mold.ball(0.055, spot + Vector3(0, 0.07, 0), glow, Vector3.ONE, 8)
			last = spot
		for i in 6:  # Schilde an der Bordwand
			var t := (-2.5 + i) * 0.21
			var form := _hull(t)
			var spot := Vector3(t * 3.75, form.y - 0.2, side * (form.z + 0.03))
			mold.tube(0.24, 0.05, spot, [cream, navy, gold][i % 3], Vector3(90, 0, 0), -1.0, 16)
			mold.tube(0.15, 0.07, spot, [red, gold, red][i % 3], Vector3(90, 0, 0), -1.0, 16)
			mold.ball(0.06, spot + Vector3(0, 0, side * 0.04), steel, Vector3.ONE, 8)
		for x: float in [-1.0, 1.0]:  # Gestänge
			mold.rod(Vector3(0, 0, side * 0.75), Vector3(x * 1.7, -4.7, side * 0.98), 0.07, steel, 8)
			mold.rod(Vector3(x * 0.75, -2.2, side * 0.86), Vector3(-x * 1.7, -4.7, side * 0.98), 0.03, steel, 6)
		mold.tube(0.3, 0.1, Vector3(0, 0, side * 0.75), gold, Vector3(90, 0, 0), -1.0, 16)
	# Drachenkopf vorn, Schwanz hinten
	var green := Kit.paint(Color(0.12, 0.5, 0.32), 0.4)
	var neck: Array[Vector3] = [Vector3(3.55, -3.75, 0), Vector3(3.95, -3.2, 0), Vector3(3.95, -2.65, 0), Vector3(4.2, -2.25, 0)]
	for i in 3:
		mold.limb(neck[i], neck[i + 1], 0.27 - i * 0.03, 0.24 - i * 0.03, green, 12)
	for i in 7:
		var share := i / 6.0 * 2.99
		var spot := neck[int(share)].lerp(neck[int(share) + 1], fmod(share, 1.0))
		mold.tube(0.1, 0.24, spot + Vector3(-0.27, 0.05, 0), gold, Vector3(0, 0, 65), 0.0, 6)
	mold.ball(0.3, Vector3(4.3, -2.15, 0), green, Vector3(1.15, 0.9, 0.95), 14)
	mold.limb(Vector3(4.45, -2.15, 0), Vector3(4.95, -2.2, 0), 0.2, 0.14, green, 12)
	mold.limb(Vector3(4.4, -2.38, 0), Vector3(4.8, -2.5, 0), 0.12, 0.09, green, 10)
	mold.box(Vector3(0.45, 0.04, 0.16), Vector3(4.65, -2.37, 0), red, Vector3(0, 0, -8))
	for side: float in [-1.0, 1.0]:
		mold.ball(0.08, Vector3(4.42, -1.95, side * 0.18), Kit.paint(Color(1.0, 0.75, 0.2), 0.3, 0.0, 3.0), Vector3.ONE, 10)
		mold.tube(0.07, 0.4, Vector3(4.12, -1.8, side * 0.16), gold, Vector3(side * 16, 0, 40), 0.0, 8)
		mold.ball(0.035, Vector3(5.05, -2.12, side * 0.07), black, Vector3.ONE, 6)
		for i in 4:
			mold.tube(0.03, 0.1, Vector3(4.6 + i * 0.12, -2.33, side * 0.12), white, Vector3(180, 0, 0), 0.0, 6)
	var tail: Array[Vector3] = [Vector3(-3.55, -3.75, 0), Vector3(-3.95, -3.2, 0), Vector3(-3.85, -2.65, 0), Vector3(-3.45, -2.5, 0), Vector3(-3.3, -2.75, 0)]
	for i in 4:
		mold.limb(tail[i], tail[i + 1], 0.24 - i * 0.045, 0.2 - i * 0.045, green, 10)
	mold.tube(0.16, 0.3, Vector3(-3.27, -2.92, 0), gold, Vector3(180, 0, 0), 0.0, 4)
	mold.done()


## ---- Buden ----

static func teddy(mold: Mold, at: Vector3, scale: float, color: Color) -> void:
	var fur := Kit.paint(color)
	var light := Kit.paint(color.lightened(0.45))
	mold.ball(0.16 * scale, at + Vector3(0, 0.16, 0) * scale, fur, Vector3(1, 1.05, 0.9), 10)
	mold.ball(0.13 * scale, at + Vector3(0, 0.4, 0) * scale, fur, Vector3.ONE, 10)
	mold.ball(0.06 * scale, at + Vector3(0, 0.37, 0.11) * scale, light, Vector3.ONE, 8)
	mold.ball(0.02 * scale, at + Vector3(0, 0.39, 0.165) * scale, Kit.paint(Color(0.05, 0.03, 0.03)), Vector3.ONE, 6)
	for side: float in [-1.0, 1.0]:
		mold.ball(0.055 * scale, at + Vector3(side * 0.1, 0.51, 0) * scale, fur, Vector3(1, 1, 0.6), 8)
		mold.ball(0.018 * scale, at + Vector3(side * 0.05, 0.44, 0.115) * scale, Kit.paint(Color(0.05, 0.03, 0.03)), Vector3.ONE, 6)
		mold.ball(0.07 * scale, at + Vector3(side * 0.17, 0.22, 0.05) * scale, fur, Vector3(0.8, 1.3, 0.8), 8)
		mold.ball(0.075 * scale, at + Vector3(side * 0.1, 0.04, 0.14) * scale, fur, Vector3(0.9, 0.9, 1.2), 8)


## Bude mit Theke bei z = 1,0 und Rückwand bei z = -1,4.
static func stall(ride: Node3D, color: Color, text: String, glow: Material) -> void:
	var mold := Mold.new(ride)
	var wood := Kit.skin("dielen", Color(0.62, 0.42, 0.36), 1.2)
	var paint := Kit.paint(color.darkened(0.25), 0.5)
	var cloths: Array = [Kit.cloth(color), stripes[1]]
	Kit.solid(ride, Vector3(3.6, 1.0, 0.6), Vector3(0, 0.5, 1.0))
	Kit.solid(ride, Vector3(3.8, 3.0, 0.15), Vector3(0, 1.5, -1.4))
	mold.box(Vector3(3.8, 0.08, 2.6), Vector3(0, 0.04, -0.2), wood)
	mold.box(Vector3(3.5, 0.92, 0.5), Vector3(0, 0.46, 1.0), wood)
	mold.box(Vector3(3.8, 0.09, 0.74), Vector3(0, 0.97, 1.0), Kit.skin("dielen", Color(0.85, 0.65, 0.48), 0.9))
	for i in 9:
		mold.box(Vector3(0.3, 0.72, 0.03), Vector3(-1.6 + i * 0.4, 0.42, 1.265), paint if i % 2 == 0 else cream)
	mold.box(Vector3(3.7, 0.07, 0.06), Vector3(0, 0.84, 1.28), gold)
	mold.box(Vector3(3.7, 0.07, 0.06), Vector3(0, 0.08, 1.28), gold)
	mold.box(Vector3(3.8, 3.0, 0.1), Vector3(0, 1.5, -1.42), wood)
	for i in 13:  # Stoffbahn an der Rückwand
		mold.lathe([Vector2(0.15, 1.05), Vector2(0.15, 2.75)], Vector3(-1.68 + i * 0.28, 0, -1.38), cloths[i % 2], 6, false, Vector3.ZERO, -PI / 2.0, PI / 2.0)
	for side: float in [-1.0, 1.0]:
		mold.box(Vector3(0.08, 1.9, 2.3), Vector3(side * 1.86, 1.0, -0.25), wood)
		for z: float in [1.3, -1.35]:
			for i in 10:
				mold.tube(0.075, 0.31, Vector3(side * 1.86, 0.15 + i * 0.31, z), paint if i % 2 == 0 else cream, Vector3.ZERO, -1.0, 10)
			mold.ball(0.12, Vector3(side * 1.86, 3.25, z), gold)
	mold.awning(4.3, Vector3(0, 3.35, -1.6), Vector3(0, 2.72, 1.95), 11, cloths)
	mold.box(Vector3(4.2, 0.07, 0.07), Vector3(0, 2.72, 1.93), wood)
	for i in 11:
		mold.ball(0.065, Vector3(-1.95 + i * 0.39, 2.4, 1.98), glow, Vector3.ONE, 8)
	mold.done()
	board(ride, text, Vector3(0, 3.55, 1.5), 3.7, 0.72, paint, glow)


## Eimer voller Bälle.
static func bucket(body: Node3D) -> void:
	var mold := Mold.new(body)
	var tin := Kit.paint(Color(0.2, 0.45, 0.75), 0.35, 0.4)
	mold.lathe([Vector2(0.2, -0.17), Vector2(0.28, 0.15)], Vector3.ZERO, tin, 18)
	mold.lathe([Vector2(0.27, 0.15), Vector2(0.19, -0.15)], Vector3.ZERO, black, 18)
	mold.tube(0.255, 0.05, Vector3(0, 0.0, 0), cream, Vector3.ZERO, -1.0, 18)
	for i in 8:
		var angle := i * TAU / 7.0
		var out := 0.0 if i == 7 else 0.15
		mold.ball(0.1, Vector3(sin(angle) * out, 0.13 + (0.07 if i == 7 else 0.0), cos(angle) * out), Kit.paint([Color(0.9, 0.2, 0.18), Color(0.95, 0.85, 0.3), Color(0.95, 0.94, 0.9)][i % 3], 0.6), Vector3.ONE, 10)
	mold.done()


static func tins_shelf(ride: Node3D) -> void:
	var mold := Mold.new(ride)
	Kit.solid(ride, Vector3(2.6, 1.1, 0.5), Vector3(0, 0.55, -1.0))
	mold.box(Vector3(2.6, 1.02, 0.44), Vector3(0, 0.51, -1.0), navy)
	mold.box(Vector3(2.7, 0.08, 0.52), Vector3(0, 1.06, -1.0), gold)
	for i in 5:
		mold.tube(0.13, 0.02, Vector3(-1.0 + i * 0.5, 0.6, -0.77), gold if i % 2 == 0 else red, Vector3(90, 0, 0), -1.0, 5)
	mold.box(Vector3(3.5, 0.06, 0.34), Vector3(0, 2.18, -1.15), gold)
	mold.done()
	var prizes := Node3D.new()
	ride.add_child(prizes)
	var toys := Mold.new(prizes)
	var colors: Array[Color] = [Color(0.6, 0.36, 0.18), Color(0.95, 0.55, 0.7), Color(0.4, 0.65, 0.9), Color(0.9, 0.85, 0.75), Color(0.5, 0.3, 0.7), Color(0.45, 0.75, 0.4)]
	for i in 6:
		teddy(toys, Vector3(-1.45 + i * 0.58, 2.22, -1.12), 0.95 if i % 2 == 0 else 0.75, colors[i])
	teddy(toys, Vector3(1.45, 1.02, 0.95), 1.05, Color(0.78, 0.5, 0.24))
	for side: float in [-1.0, 1.0]:
		teddy(toys, Vector3(side * 1.6, 1.0, -1.05), 1.3, colors[2 if side > 0.0 else 1])
	toys.done()
	Mold.tint(prizes)


static func candy_shelf(ride: Node3D) -> void:
	var goods := Node3D.new()
	ride.add_child(goods)
	var mold := Mold.new(goods)
	var bright: Array[Color] = [Color(1.0, 0.45, 0.65), Color(0.45, 0.85, 1.0), Color(1.0, 0.85, 0.3), Color(0.6, 1.0, 0.5), Color(0.75, 0.5, 1.0)]
	for i in 7:  # Bonbongläser
		var x := -1.5 + i * 0.5
		if absf(x) < 0.7:
			continue
		mold.tube(0.13, 0.28, Vector3(x, 1.15, 1.0), Kit.paint(bright[i % 5]), Vector3.ZERO, -1.0, 12)
		mold.tube(0.1, 0.07, Vector3(x, 1.32, 1.0), Kit.paint(Color(0.85, 0.65, 0.3)), Vector3.ZERO, -1.0, 12)
	for i in 6:  # fertige Zuckerwatte am Dach
		var spot := Vector3(-1.5 + i * 0.6, 2.15, 1.2)
		mold.tube(0.012, 0.5, spot - Vector3(0, 0.3, 0), Kit.paint(Color(0.95, 0.9, 0.8)), Vector3.ZERO, -1.0, 6)
		for k in 5:
			mold.ball(0.15, spot + Vector3(sin(k * 2.4) * 0.08, k * 0.045 - 0.05, cos(k * 2.4) * 0.08), Kit.paint([Color(1.0, 0.66, 0.82), Color(0.65, 0.85, 1.0), Color(1.0, 0.92, 0.6)][i % 3]), Vector3.ONE, 8)
	for i in 4:  # Lutscher
		var spot := Vector3(-0.45 + i * 0.3, 1.5, 1.2)
		mold.rod(Vector3(spot.x, 1.0, 1.2), spot, 0.012, Kit.paint(Color(0.95, 0.9, 0.8)))
		mold.tube(0.11, 0.03, spot, Kit.paint(bright[i]), Vector3(90, 0, 0), -1.0, 14)
		mold.tube(0.06, 0.04, spot, Kit.paint(Color(0.97, 0.95, 0.9)), Vector3(90, 0, 0), -1.0, 12)
	mold.done()
	_gloss(goods)


## ---- Wahrsagerzelt ----

static func tent(ride: Node3D, glow: Material) -> void:
	var mold := Mold.new(ride)
	var violet := Kit.cloth(Color(0.33, 0.12, 0.46))
	var pale := Kit.cloth(Color(0.86, 0.76, 0.55))
	var open := deg_to_rad(36.0)
	mold.tube(3.45, 0.08, Vector3(0, 0.04, 0), Kit.skin("dielen", Color(0.55, 0.34, 0.36), 1.5), Vector3.ZERO, -1.0, 28)
	mold.tube(2.3, 0.02, Vector3(0, 0.09, -0.2), Kit.paint(Color(0.45, 0.06, 0.12), 0.95), Vector3.ZERO, -1.0, 28)
	mold.tube(1.9, 0.02, Vector3(0, 0.1, -0.2), Kit.paint(Color(0.75, 0.5, 0.2), 0.95), Vector3.ZERO, -1.0, 28)
	mold.tube(1.75, 0.02, Vector3(0, 0.11, -0.2), Kit.paint(Color(0.2, 0.07, 0.28), 0.95), Vector3.ZERO, -1.0, 28)
	for i in 22:  # Wände in Falten
		var a := open + i * (TAU - open * 2.0) / 22.0
		var b := open + (i + 1) * (TAU - open * 2.0) / 22.0
		var rows: Array[PackedVector3Array] = []
		for y: float in [0.0, 1.35, 2.72]:
			var row := PackedVector3Array()
			for k in 9:
				var angle := lerpf(b, a, k / 8.0)
				var out := 3.42 + sin(k * PI / 2.0) * 0.06 * (1.6 - y * 0.35)
				row.append(Vector3(sin(angle) * out, y, cos(angle) * out))
			rows.append(row)
		mold.surface(rows, violet if i % 2 == 0 else pale)
	for side: float in [-1.0, 1.0]:  # geraffte Vorhänge
		var rows: Array[PackedVector3Array] = []
		for step in 9:
			var share := step / 8.0
			var tight := 1.0 - 0.75 * sin(share * PI * 0.62)
			var row := PackedVector3Array()
			for k in 13:
				var angle := side * (open - (k / 12.0) * open * 0.92 * lerpf(1.0, tight, 1.0))
				var out := 3.5 + sin(k * PI / 1.5) * 0.07
				row.append(Vector3(sin(angle) * out, 2.72 * (1.0 - share), cos(angle) * out))
			rows.append(row)
		mold.surface(rows, Kit.cloth(Color(0.62, 0.08, 0.2)))
		mold.ball(0.09, Vector3(sin(open * side) * 3.55, 1.15, cos(open) * 3.55), gold)
		mold.tube(0.09, 3.0, Vector3(sin(open * side) * 3.5, 1.5, cos(open) * 3.5), gold)
		mold.ball(0.16, Vector3(sin(open * side) * 3.5, 3.05, cos(open) * 3.5), glow)
	mold.canopy(3.85, 2.75, 5.2, 22, [violet, pale], 1.7, 0.42)
	for i in 22:
		var angle := (i + 0.5) * TAU / 22.0
		mold.ball(0.07, Vector3(sin(angle) * 3.88, 2.66, cos(angle) * 3.88), glow, Vector3.ONE, 8)
	for i in 8:  # Sterne auf dem Dach
		var angle := i * TAU / 8.0 + 0.2
		var share := 0.35 if i % 2 == 0 else 0.55
		var spot := Vector3(sin(angle) * 3.85 * (1.0 - share), lerpf(2.75, 5.2, pow(share, 1.7)) + 0.1, cos(angle) * 3.85 * (1.0 - share))
		mold.tube(0.16, 0.02, spot, gold, Vector3(28, rad_to_deg(angle), 0), -1.0, 5)
	mold.tube(0.05, 1.5, Vector3(0, 5.7, 0), gold)
	for i in 11:  # Mondsichel
		var angle := deg_to_rad(-120.0 + i * 24.0)
		mold.ball(0.05 + 0.055 * sin(i / 10.0 * PI), Vector3(sin(angle) * 0.36 - 0.0, 6.75 + cos(angle) * 0.36, 0), glow, Vector3.ONE, 8)
	for i in 6:  # Abspannseile
		var angle := deg_to_rad(62.0 + i * 47.0)
		var out := Vector3(sin(angle), 0, cos(angle))
		mold.rod(out * 3.85 + Vector3(0, 2.7, 0), out * 5.0, 0.018, cream, 4)
		mold.rod(out * 5.0 + Vector3(0, -0.05, 0), out * 5.08 + Vector3(0, 0.25, 0), 0.035, black)
	for i in 5:  # Kissen
		var angle := deg_to_rad(110.0 + i * 12.0)
		mold.ball(0.3, Vector3(sin(angle) * 2.8, 0.2, cos(angle) * 2.8), [red, teal, gold, navy, pink][i], Vector3(1, 0.45, 1), 12)
	mold.done()
	board(ride, "MADAME ZUKUNFT", Vector3(0, 3.5, 3.75), 4.5, 0.66, Kit.paint(Color(0.2, 0.06, 0.3), 0.5), glow, Color(1.0, 0.82, 1.0))


## Einarmiger Bandit, 0,9 breit, 1,7 hoch, Mitte im Ursprung.
static func bandit(body: Node3D, color: Color) -> void:
	var mold := Mold.new(body)
	var shell := Kit.paint(color, 0.3, 0.35)
	var lit := Kit.paint(color.lightened(0.35), 0.4, 0.0, 1.6)
	var bulb := Kit.paint(Color(1.0, 0.8, 0.45), 0.4, 0.0, 3.5)
	mold.box(Vector3(0.96, 0.16, 0.76), Vector3(0, -0.77, 0), gold)
	mold.box(Vector3(0.88, 1.3, 0.66), Vector3(0, -0.1, 0), shell)
	mold.box(Vector3(0.66, 0.46, 0.03), Vector3(0, -0.42, 0.335), navy)
	for y: float in [-0.62, -0.22]:
		mold.box(Vector3(0.66, 0.03, 0.05), Vector3(0, y, 0.34), lit)
	mold.box(Vector3(0.7, 0.05, 0.24), Vector3(0, -0.66, 0.4), steel)
	mold.box(Vector3(0.7, 0.08, 0.03), Vector3(0, -0.62, 0.51), steel)
	mold.box(Vector3(0.92, 0.1, 0.26), Vector3(0, -0.02, 0.38), gold)  # Tasten
	for i in 4:
		mold.tube(0.045, 0.04, Vector3(-0.24 + i * 0.16, 0.05, 0.4), [red, lit, bulb, lit][i], Vector3.ZERO, -1.0, 10)
	mold.box(Vector3(0.78, 0.42, 0.04), Vector3(0, 0.35, 0.33), gold)
	mold.box(Vector3(0.7, 0.34, 0.04), Vector3(0, 0.35, 0.345), black)
	for x: float in [-0.115, 0.115]:
		mold.box(Vector3(0.02, 0.34, 0.05), Vector3(x, 0.35, 0.35), gold)
	mold.lathe([Vector2(0.44, -0.33), Vector2(0.44, 0.33), Vector2(0, 0.33)], Vector3(0, 0.58, 0), shell, 18, true, Vector3(90, 0, 0), PI / 2.0, PI * 1.5)
	mold.lathe([Vector2(0.36, 0.335), Vector2(0.36, 0.37), Vector2(0, 0.37)], Vector3(0, 0.6, 0), lit, 18, true, Vector3(90, 0, 0), PI / 2.0, PI * 1.5)
	for i in 9:
		var angle := deg_to_rad(-90.0 + i * 22.5)
		mold.ball(0.03, Vector3(sin(angle) * 0.42, 0.6 + cos(angle) * 0.42, 0.34), bulb, Vector3.ONE, 8)
	mold.tube(0.06, 0.1, Vector3(0.48, 0.1, 0.05), steel, Vector3(0, 0, 90))
	mold.rod(Vector3(0.53, 0.1, 0.05), Vector3(0.55, 0.62, 0.12), 0.022, steel)
	mold.ball(0.065, Vector3(0.55, 0.66, 0.125), red)
	mold.done()


## Tarnung: Kristallkugel auf dem Tisch, Regale voller Krempel.
static func fortune(node: Node3D) -> void:
	var mold := Mold.new(node)
	var wood := Kit.skin("dielen", Color(0.45, 0.3, 0.3), 1.0)
	mold.lathe([Vector2(0.95, 0.02), Vector2(0.86, 0.35), Vector2(0.8, 0.74)], Vector3(0, 0, -1.5), Kit.cloth(Color(0.3, 0.1, 0.46)), 20)
	mold.lathe([Vector2(0.83, 0.6), Vector2(0.83, 0.77), Vector2(0, 0.78)], Vector3(0, 0, -1.5), Kit.cloth(Color(0.8, 0.58, 0.22)), 20)
	mold.lathe([Vector2(0.26, 0.77), Vector2(0.2, 0.84), Vector2(0.24, 0.92)], Vector3(0, 0, -1.5), gold, 14)
	mold.ball(0.3, Vector3(0, 1.12, -1.5), Kit.paint(Color(0.55, 0.75, 1.0), 0.05, 0.2, 1.3), Vector3.ONE, 20)
	for i in 5:
		mold.box(Vector3(0.13, 0.01, 0.2), Vector3(-0.5 + i * 0.09, 0.79 + i * 0.002, -1.12), cream if i % 2 == 0 else red, Vector3(0, -24 + i * 12, 0))
	for x: float in [-1.7, 1.7]:
		mold.box(Vector3(0.95, 0.06, 0.4), Vector3(x, 0.4, -2.2), wood)
		mold.box(Vector3(0.95, 0.06, 0.4), Vector3(x, 1.0, -2.2), wood)
		mold.box(Vector3(0.95, 0.06, 0.4), Vector3(x, 1.6, -2.2), wood)
		mold.box(Vector3(0.95, 1.9, 0.05), Vector3(x, 0.95, -2.4), wood)
		for side: float in [-1.0, 1.0]:
			mold.box(Vector3(0.05, 1.9, 0.42), Vector3(x + side * 0.47, 0.95, -2.2), wood)
		for shelf in 3:
			for i in 4:
				var spot := Vector3(x - 0.33 + i * 0.21, 0.43 + shelf * 0.6, -2.18)
				match (i + shelf * 2 + (1 if x > 0.0 else 0)) % 4:
					0:
						mold.tube(0.06, 0.2, spot + Vector3(0, 0.1, 0), [teal, red, navy][shelf], Vector3.ZERO, 0.03, 10)
						mold.tube(0.022, 0.1, spot + Vector3(0, 0.24, 0), gold, Vector3.ZERO, -1.0, 8)
					1:
						for k in 3:
							mold.box(Vector3(0.05, 0.28 - k * 0.03, 0.2), spot + Vector3(-0.05 + k * 0.055, 0.14, 0), [red, navy, teal][k])
					2:
						mold.ball(0.08, spot + Vector3(0, 0.1, 0), cream, Vector3(0.9, 1.0, 1.0), 10)
						for side: float in [-1.0, 1.0]:
							mold.ball(0.022, spot + Vector3(side * 0.03, 0.11, 0.07), black, Vector3.ONE, 6)
					3:
						mold.tube(0.03, 0.16, spot + Vector3(0, 0.08, 0), cream, Vector3.ZERO, -1.0, 8)
						mold.ball(0.025, spot + Vector3(0, 0.19, 0), Kit.paint(Color(1.0, 0.65, 0.25), 0.4, 0.0, 4.0), Vector3(1, 1.6, 1), 6)
	mold.done()


## ---- Kanone ----

static func cannon_base(ride: Node3D, glow: Material) -> void:
	var mold := Mold.new(ride)
	var wood := Kit.skin("dielen", Color(0.7, 0.28, 0.22), 1.2)
	Kit.solid(ride, Vector3(2.2, 0.8, 3.0), Vector3(0, 0.4, 0))
	mold.box(Vector3(1.9, 0.35, 3.0), Vector3(0, 0.55, 0), wood)
	mold.box(Vector3(2.0, 0.06, 3.1), Vector3(0, 0.74, 0), gold)
	for side: float in [-1.0, 1.0]:
		mold.sheet(PackedVector3Array([Vector3(side * 0.8, 0.75, -1.3), Vector3(side * 0.8, 0.75, 0.5), Vector3(side * 0.8, 1.55, -0.3), Vector3(side * 0.8, 1.55, -0.9)]), Kit.cloth(Color(0.62, 0.1, 0.12)))
		mold.rod(Vector3(side * 0.8, 0.75, 0.5), Vector3(side * 0.8, 1.55, -0.3), 0.05, gold)
		mold.rod(Vector3(side * 0.8, 1.55, -0.3), Vector3(side * 0.8, 1.55, -0.9), 0.05, gold)
		mold.rod(Vector3(side * 0.8, 0.75, -1.3), Vector3(side * 0.8, 1.55, -0.9), 0.05, gold)
		var hub := Vector3(side * 1.2, 0.8, -0.5)  # Speichenrad
		mold.lathe([Vector2(0.68, -0.09), Vector2(0.8, -0.09), Vector2(0.8, 0.09), Vector2(0.68, 0.09), Vector2(0.68, -0.09)], hub, Kit.paint(Color(0.85, 0.6, 0.15), 0.4), 28, true, Vector3(0, 0, 90))
		for i in 10:
			var angle := i * TAU / 10.0
			mold.rod(hub, hub + Vector3(0, sin(angle), cos(angle)) * 0.7, 0.04, red, 6)
		mold.ball(0.16, hub, gold, Vector3(1.2, 1, 1), 12)
		for i in 5:
			mold.ball(0.06, Vector3(side * 1.02, 0.6, -1.2 + i * 0.6), glow, Vector3.ONE, 8)
	for i in 7:  # Kugelstapel
		mold.ball(0.2, Vector3(1.75 + (i % 3) * 0.36 - (0.0 if i < 6 else 0.36), 0.2 + (0.3 if i == 6 else 0.0), -1.2 + (i / 3) * 0.36 - (0.54 if i == 6 else 0.0)), black, Vector3.ONE, 12)
	mold.done()
	board(ride, "MENSCHENKANONE", Vector3(0, 0.0, 0) + Vector3(0, 4.7, -1.6), 5.6, 0.8, Kit.paint(Color(0.5, 0.08, 0.08), 0.5), glow)
	var posts := Mold.new(ride)
	for side: float in [-1.0, 1.0]:
		posts.tube(0.07, 4.5, Vector3(side * 2.5, 2.25, -1.6), gold)
	posts.done()


static func cannon_barrel(barrel: Node3D, glow: Material) -> void:
	var mold := Mold.new(barrel)
	mold.ball(0.64, Vector3(0, -0.6, 0), black, Vector3.ONE, 20)
	mold.ball(0.16, Vector3(0, -1.3, 0), gold)
	for i in 6:
		var low := -0.6 + i * 0.6
		mold.lathe([Vector2(0.66 - i * 0.02, low), Vector2(0.64 - i * 0.02, low + 0.6)], Vector3.ZERO, red if i % 2 == 0 else cream, 24)
	for y: float in [-0.6, 0.6, 1.8]:
		mold.tube(0.7, 0.1, Vector3(0, y, 0), gold, Vector3.ZERO, -1.0, 24)
	mold.lathe([Vector2(0.55, 2.9), Vector2(0.74, 3.0), Vector2(0.74, 3.14), Vector2(0.52, 3.14)], Vector3.ZERO, gold, 24)
	mold.lathe([Vector2(0.52, 3.14), Vector2(0.48, 1.9), Vector2(0, 1.9)], Vector3.ZERO, black, 24)
	mold.lathe([Vector2(0.76, 3.02), Vector2(0.8, 3.07), Vector2(0.76, 3.12)], Vector3.ZERO, glow, 24)
	for i in 5:  # Sterne auf dem Rohr
		mold.tube(0.13, 0.03, Vector3(0.0, 0.0 + i * 0.6, 0.655 - i * 0.02), gold, Vector3(90, 0, 0), -1.0, 5)
	mold.done()


## ---- Achterbahn ----

static func coaster_station(parent: Node3D, long: float, glow: Material) -> void:
	var mold := Mold.new(parent)
	var wood := Kit.skin("dielen", Color(0.6, 0.42, 0.36), 1.0)
	for side: float in [-1.0, 1.0]:
		Kit.solid(parent, Vector3(2.2, 0.7, long), Vector3(side * 2.0, 0.35, 0))
		mold.box(Vector3(2.2, 0.14, long), Vector3(side * 2.0, 0.63, 0), wood)
		mold.box(Vector3(0.06, 0.12, long), Vector3(side * 0.92, 0.65, 0), Kit.paint(Color(0.95, 0.75, 0.15), 0.6))
		var count := int(long / 0.5)
		for i in count:  # bemalte Front
			mold.box(Vector3(0.05, 0.56, long / count * 0.88), Vector3(side * 3.07, 0.28, (i + 0.5) * long / count - long / 2.0), red if i % 2 == 0 else cream)
		for z: float in [-3.8, 0.0, 3.8]:
			for i in 9:
				mold.tube(0.08, 0.34, Vector3(side * 2.8, 0.85 + i * 0.34, z), red if i % 2 == 0 else cream, Vector3.ZERO, -1.0, 10)
			mold.rod(Vector3(side * 2.8, 3.0, z), Vector3(side * 1.9, 3.8, z), 0.05, gold)
		var cloths: Array = stripes
		for i in 14:  # Satteldach
			var from := -long / 2.0 - 0.3 + i * (long + 0.6) / 14.0
			var to := from + (long + 0.6) / 14.0
			mold.surface([PackedVector3Array([Vector3(side * 3.6, 3.45, from), Vector3(side * 3.6, 3.45, to)]), PackedVector3Array([Vector3(side * 1.8, 3.85, from), Vector3(side * 1.8, 3.85, to)]), PackedVector3Array([Vector3(0, 4.7, from), Vector3(0, 4.7, to)])] as Array[PackedVector3Array], cloths[i % 2], true, side > 0.0)
			var points := PackedVector3Array([Vector3(side * 3.6, 3.45, from), Vector3(side * 3.6, 3.45, to)])
			for k in 6:
				points.append(Vector3(side * 3.6, 3.45 - 0.32 * (0.5 + 0.5 * sin(k / 5.0 * PI)), lerpf(to, from, k / 5.0)))
			mold.sheet(points, cloths[i % 2])
			mold.ball(0.06, Vector3(side * 3.62, 3.06, (from + to) / 2.0), glow, Vector3.ONE, 8)
	for end: float in [-1.0, 1.0]:
		var z := end * (long / 2.0 + 0.2)
		for side: float in [-1.0, 1.0]:
			mold.rod(Vector3(side * 3.6, 3.45, z), Vector3(side * 1.8, 3.85, z), 0.07, gold)
			mold.rod(Vector3(side * 1.8, 3.85, z), Vector3(0, 4.7, z), 0.07, gold)
			for k in 7:
				mold.ball(0.06, Vector3(side * 3.6, 3.5, z + end * 0.1).lerp(Vector3(0, 4.75, z + end * 0.1), k / 6.5) - Vector3(0, 0.12 * sin(k / 6.5 * PI), 0), glow, Vector3.ONE, 8)
		mold.ball(0.18, Vector3(0, 4.85, z), gold)
		mold.rod(Vector3(0, 4.85, z), Vector3(0, 5.8, z), 0.025, gold)
		mold.sheet(PackedVector3Array([Vector3(0, 5.78, z), Vector3(0, 5.55, z + 0.75), Vector3(0, 5.35, z)]), cloths_of(end))
	for x: float in [2.0, 2.5]:  # Bank auf dem Bahnsteig
		mold.box(Vector3(0.2, 0.05, 1.6), Vector3(x + 0.1, 1.12, -2.4), wood)
	mold.done()


static func cloths_of(which: float) -> Material:
	return Kit.cloth(Color(0.95, 0.7, 0.15)) if which > 0.0 else Kit.cloth(Color(0.1, 0.45, 0.5))


## Achterbahnwagen, fährt nach +z.
static func coaster_car(car: Node3D, which: int) -> void:
	var node := Node3D.new()
	car.add_child(node)
	var mold := Mold.new(node)
	var color: Color = [Color(0.85, 0.12, 0.14), Color(0.13, 0.36, 0.72), Color(0.95, 0.66, 0.1)][which]
	var paint := Kit.paint(color)
	var trim := Kit.paint(Color(0.96, 0.92, 0.82))
	var dark := Kit.paint(Color(0.1, 0.1, 0.12))
	var leather := Kit.paint(Color(0.28, 0.13, 0.09))
	mold.box(Vector3(1.2, 0.14, 2.0), Vector3(0, 0.24, 0), dark)
	for side: float in [-1.0, 1.0]:
		var wall: Array[PackedVector3Array] = []  # geschwungene Seitenwand
		for low in 2:
			var row := PackedVector3Array()
			for i in 11:
				var z := lerpf(1.05, -0.95, i / 10.0) * side
				var share := (z + 0.95) / 2.0
				var top := 0.95 - 0.5 * smoothstep(0.0, 0.55, share) + 0.12 * smoothstep(0.7, 1.0, share)
				row.append(Vector3(side * 0.62, 0.26 if low == 0 else top, z))
			wall.append(row)
		mold.surface(wall, paint, true)
		var inner: Array[PackedVector3Array] = []
		for row in wall:
			var moved := PackedVector3Array()
			for spot in row:
				moved.append(spot - Vector3(side * 0.07, 0, 0))
			inner.append(moved)
		mold.surface(inner, leather, true, true)
		for i in 10:
			mold.rod(wall[1][i] - Vector3(side * 0.035, 0, 0), wall[1][i + 1] - Vector3(side * 0.035, 0, 0), 0.045, trim, 6)
		mold.box(Vector3(0.02, 0.07, 1.8), Vector3(side * 0.635, 0.42, 0.05), trim)
		for z: float in [-0.65, 0.65]:
			mold.tube(0.14, 0.1, Vector3(side * 0.45, 0.13, z), dark, Vector3(0, 0, 90), -1.0, 14)
			mold.tube(0.07, 0.12, Vector3(side * 0.45, 0.13, z), trim, Vector3(0, 0, 90), -1.0, 10)
		mold.box(Vector3(0.48, 0.62, 0.14), Vector3(side * 0.28, 0.78, -0.62), leather, Vector3(-8, 0, 0))
		mold.ball(0.14, Vector3(side * 0.28, 1.14, -0.68), leather, Vector3(1.2, 0.8, 0.6), 10)
		mold.box(Vector3(0.5, 0.14, 0.5), Vector3(side * 0.28, 0.38, -0.35), leather)
	mold.rod(Vector3(-0.55, 0.72, 0.22), Vector3(0.55, 0.72, 0.22), 0.04, trim, 8)
	mold.box(Vector3(1.24, 0.7, 0.1), Vector3(0, 0.6, -0.92), paint)
	mold.ball(0.62, Vector3(0, 0.36, 0.95), paint, Vector3(1.0, 0.5, 0.75 if which == 0 else 0.3), 18)
	if which == 0:
		mold.box(Vector3(0.12, 0.05, 0.6), Vector3(0, 0.66, 1.05), trim, Vector3(22, 0, 0))
		for side: float in [-1.0, 1.0]:  # Haifischmaul
			mold.ball(0.08, Vector3(side * 0.34, 0.55, 1.22), trim, Vector3.ONE, 10)
			mold.ball(0.04, Vector3(side * 0.36, 0.56, 1.29), dark, Vector3.ONE, 8)
		for i in 7:
			var angle := deg_to_rad(-54.0 + i * 18.0)
			mold.tube(0.05, 0.12, Vector3(sin(angle) * 0.56, 0.27, 0.95 + cos(angle) * 0.44), trim, Vector3(180, 0, 0), 0.0, 5)
	mold.done()
	_gloss(node)


## ---- Wagen ----

static func wagon(node: Node3D, deck: float, slot: int, planks: Material, rust: Material) -> void:
	var mold := Mold.new(node)
	var sill := Kit.paint([Color(0.5, 0.1, 0.12), Color(0.12, 0.3, 0.42), Color(0.16, 0.36, 0.24), Color(0.45, 0.28, 0.1), Color(0.3, 0.14, 0.4)][slot % 5], 0.5, 0.2)
	mold.box(Vector3(9.5, 0.2, 3.4), Vector3(0, deck - 0.1, 0), planks)
	mold.box(Vector3(1.0, 0.12, 2.0), Vector3(-5.0, deck - 0.07, 0), planks)
	for z: float in [-1.0, 1.0]:
		mold.box(Vector3(9.5, 0.42, 0.14), Vector3(0, deck - 0.35, z * 1.66), sill)
		mold.box(Vector3(9.5, 0.05, 0.18), Vector3(0, deck - 0.12, z * 1.67), gold)
		mold.box(Vector3(9.5, 0.05, 0.18), Vector3(0, deck - 0.57, z * 1.67), gold)
		for i in 9:
			mold.ball(0.035, Vector3(-4.4 + i * 1.1, deck - 0.35, z * 1.74), gold, Vector3.ONE, 6)
		mold.box(Vector3(8.6, 0.28, 0.12), Vector3(0, deck - 0.75, z * 0.75), rust)
		for side: float in [-1.0, 1.0]:  # Drehgestell und Sprengwerk
			mold.box(Vector3(2.3, 0.26, 0.14), Vector3(side * 2.8, 0.82, z * 1.2), rust)
			mold.rod(Vector3(side * 1.6, deck - 0.6, z * 1.3), Vector3(side * 0.7, 0.75, z * 1.3), 0.045, rust)
			mold.tube(0.2, 0.25, Vector3(side * 4.95, deck - 0.4, z * 0.95), rust, Vector3(0, 0, 90), -1.0, 12)
		mold.rod(Vector3(-0.7, 0.75, z * 1.3), Vector3(0.7, 0.75, z * 1.3), 0.045, rust)
	# Laternenmast
	mold.tube(0.06, 3.4, Vector3(-4.6, deck + 1.7, 1.5), rust)
	mold.lathe([Vector2(0.05, 0), Vector2(0.13, 0.08), Vector2(0.17, 0.12)], Vector3(-4.6, deck + 3.3, 1.5), gold, 8)
	mold.ball(0.14, Vector3(-4.6, deck + 3.53, 1.5), Kit.paint(Color(1.0, 0.8, 0.5), 0.4, 0.0, 4.0))
	mold.lathe([Vector2(0.24, 0.32), Vector2(0.05, 0.5), Vector2(0, 0.56)], Vector3(-4.6, deck + 3.3, 1.5), sill, 8)
	mold.done()


## Verladene Bahn: Plane in Streifen über Spriegeln, verzurrt, mit Schild.
static func bundle(node: Node3D, title: String, color: Color, glow: Material) -> void:
	var mold := Mold.new(node)
	var cloths: Array = [Kit.cloth(color.darkened(0.35)), Kit.cloth(Color(0.86, 0.8, 0.68))]
	for i in 8:
		var rows: Array[PackedVector3Array] = []
		for end in 2:
			var x := -3.6 + (i + end) * 0.9
			var row := PackedVector3Array()
			for k in 13:
				var angle := lerpf(-PI / 2.0, PI / 2.0, k / 12.0)
				var z := 1.38 * signf(sin(angle)) * pow(absf(sin(angle)), 0.6)
				row.append(Vector3(x, 0.05 + 2.2 * pow(cos(angle), 0.55) + (0.08 if end == 0 else 0.0), z))
			rows.append(row)
		mold.surface(rows, cloths[i % 2], true, true)
	for side: float in [-1.0, 1.0]:
		var points := PackedVector3Array()
		for k in 13:
			var angle := lerpf(-PI / 2.0, PI / 2.0, k / 12.0)
			points.append(Vector3(side * 3.6, 0.05 + 2.2 * pow(cos(angle), 0.55), 1.38 * signf(sin(angle)) * pow(absf(sin(angle)), 0.6)))
		mold.sheet(points, cloths[0])
		for x: float in [-2.7, -0.9, 0.9, 2.7]:
			mold.rod(Vector3(x, 1.9, side * 1.36), Vector3(x + 0.35, 0.05, side * 1.5), 0.025, cream, 5)
			mold.box(Vector3(0.12, 0.12, 0.12), Vector3(x + 0.35, 0.05, side * 1.52), steel)
		# Kisten und Kegel, die nicht mehr drunterpassten
		mold.box(Vector3(0.6, 0.6, 0.7), Vector3(side * 4.05 - 0.1, 0.3, -0.6), Kit.skin("dielen", Color(0.8, 0.6, 0.4), 0.8), Vector3(0, side * 14, 0))
	mold.tube(0.25, 0.5, Vector3(4.05, 0.25, 0.5), red, Vector3.ZERO, -1.0, 14)
	mold.done()
	board(node, title, Vector3(0, 1.2, 1.46), maxf(2.6, title.length() * 0.36), 0.62, Kit.paint(color.darkened(0.7), 0.6), glow, color.lightened(0.45), 0.0, false)


## Pfandkiste aus Latten, voller Flaschen.
static func bottle_crate(body: Node3D) -> void:
	var mold := Mold.new(body)
	var slat := Kit.skin("dielen", Color(0.9, 0.62, 0.36), 0.8)
	for i in 3:
		var y := -0.28 + i * 0.27
		for side: float in [-1.0, 1.0]:
			mold.box(Vector3(1.5, 0.2, 0.05), Vector3(0, y, side * 0.52), slat)
			mold.box(Vector3(0.05, 0.2, 1.05), Vector3(side * 0.72, y, 0), slat)
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.47, 0.47]:
			mold.box(Vector3(0.1, 0.84, 0.1), Vector3(x, 0.0, z), slat)
	mold.box(Vector3(1.4, 0.05, 1.0), Vector3(0, -0.1, 0), black)
	var glass: Array = [Kit.paint(Color(0.12, 0.5, 0.22), 0.1, 0.1, 0.25), Kit.paint(Color(0.45, 0.24, 0.08), 0.1, 0.1, 0.25), Kit.paint(Color(0.5, 0.75, 0.8), 0.1, 0.1, 0.2)]
	for x in 6:
		for z in 4:
			if (x * 7 + z * 3) % 5 == 0:
				continue
			var spot := Vector3(-0.55 + x * 0.22, 0.12, -0.33 + z * 0.22)
			var look: Material = glass[(x + z * 2) % 3]
			mold.tube(0.075, 0.38, spot, look, Vector3.ZERO, -1.0, 10)
			mold.tube(0.075, 0.12, spot + Vector3(0, 0.25, 0), look, Vector3.ZERO, 0.03, 10)
			mold.tube(0.03, 0.12, spot + Vector3(0, 0.36, 0), look, Vector3.ZERO, -1.0, 8)
	mold.done()


static func hatch(body: Node3D, color: Color) -> void:
	var mold := Mold.new(body)
	mold.box(Vector3(1.3, 0.85, 0.2), Vector3.ZERO, Kit.paint(color, 0.45, 0.2))
	mold.box(Vector3(1.36, 0.07, 0.25), Vector3(0, 0.41, 0.01), gold)
	mold.box(Vector3(1.36, 0.07, 0.25), Vector3(0, -0.41, 0.01), gold)
	for x: float in [-0.64, 0.64]:
		mold.box(Vector3(0.07, 0.85, 0.25), Vector3(x, 0, 0.01), gold)
	for x: float in [-0.5, 0.5]:
		mold.tube(0.05, 0.14, Vector3(x, 0.45, 0.06), steel, Vector3(0, 0, 90), -1.0, 10)
	mold.rod(Vector3(-0.14, -0.27, 0.13), Vector3(-0.14, -0.27, 0.19), 0.02, steel)
	mold.rod(Vector3(0.14, -0.27, 0.13), Vector3(0.14, -0.27, 0.19), 0.02, steel)
	mold.rod(Vector3(-0.17, -0.27, 0.19), Vector3(0.17, -0.27, 0.19), 0.025, steel, 8)
	mold.done()
