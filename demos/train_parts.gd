class_name TrainParts
## Lok und Räder für die Demos mit Zug.


static func wheel(parent: Node3D, at: Vector3, radius: float, wheels: Array[Node3D]) -> void:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	var mold := Mold.new(node)
	var iron := Kit.paint(Color(0.2, 0.17, 0.17), 0.4, 0.8)
	var paint := Kit.paint(Color(0.75, 0.2, 0.12), 0.5, 0.3)
	mold.lathe([Vector2(radius * 0.84, -0.07), Vector2(radius, -0.07), Vector2(radius, 0.07), Vector2(radius * 0.84, 0.07), Vector2(radius * 0.84, -0.07)], Vector3.ZERO, iron, 28, true, Vector3(90, 0, 0))
	for i in 10:
		var angle := i * TAU / 10.0
		mold.rod(Vector3.ZERO, Vector3(sin(angle), cos(angle), 0) * radius * 0.88, 0.035, paint, 6)
	mold.tube(radius * 0.22, 0.18, Vector3.ZERO, paint, Vector3(90, 0, 0), -1.0, 14)
	mold.sheet(PackedVector3Array([Vector3(-0.3, 0.86, 0.05) * radius, Vector3(0.3, 0.86, 0.05) * radius, Vector3(0.42, 0.62, 0.05) * radius, Vector3(-0.42, 0.62, 0.05) * radius]), Kit.cloth(Color(0.55, 0.12, 0.08)))
	mold.done()
	node.set_meta(&"radius", radius)
	wheels.append(node)


## Lok, Hinterkante bei x = 0. Gibt den Rauch zurück.
static func loco(parent: Node3D, wheels: Array[Node3D]) -> CPUParticles3D:
	var node := Node3D.new()
	parent.add_child(node)
	var black := Kit.skin("stahl", Color(0.24, 0.24, 0.28), 1.5, 0.6)
	var red := Kit.paint(Color(0.66, 0.15, 0.1), 0.4, 0.4)
	var brass := Kit.paint(Color(0.95, 0.68, 0.3), 0.25, 0.9)
	var mold := Mold.new(node)
	var dark := Kit.paint(Color(0.07, 0.07, 0.09), 0.35, 0.5)
	var glowing := Kit.paint(Color(1.0, 0.45, 0.15), 0.6, 0.0, 2.5)
	Kit.solid(node, Vector3(9.4, 4.5, 4.0), Vector3(4.75, 2.9, 0))
	mold.box(Vector3(9.4, 0.35, 2.6), Vector3(4.8, 1.1, 0), red)
	for z: float in [-1.32, 1.32]:
		mold.box(Vector3(9.4, 0.05, 0.05), Vector3(4.8, 1.25, z), brass)
		mold.box(Vector3(6.6, 0.07, 0.5), Vector3(6.0, 1.62, z * 0.95), dark)  # Laufblech
		mold.box(Vector3(6.6, 0.12, 0.05), Vector3(6.0, 1.62, z * 1.13), red)
		mold.rod(Vector3(3.2, 3.0, z * 0.82), Vector3(8.6, 3.0, z * 0.82), 0.035, brass, 8)  # Handlauf
		for x: float in [3.4, 5.1, 6.9, 8.5]:
			mold.ball(0.06, Vector3(x, 3.0, z * 0.8), brass, Vector3.ONE, 8)
		mold.tube(0.32, 1.1, Vector3(8.25, 1.15, z * 0.98), dark, Vector3(0, 0, 90), -1.0, 18)  # Zylinder
		mold.tube(0.34, 0.08, Vector3(8.78, 1.15, z * 0.98), brass, Vector3(0, 0, 90), -1.0, 18)
	# Kessel mit Bändern und Nieten
	mold.lathe([Vector2(0.95, -2.8), Vector2(0.95, 2.4), Vector2(1.0, 2.4), Vector2(1.0, 3.0)], Vector3(6.2, 2.4, 0), black, 28, true, Vector3(0, 0, -90))
	mold.lathe([Vector2(1.0, 3.0), Vector2(0.86, 3.12), Vector2(0.4, 3.2), Vector2(0, 3.22)], Vector3(6.2, 2.4, 0), dark, 28, false, Vector3(0, 0, -90))
	for x: float in [3.6, 4.9, 6.2, 7.5, 8.65]:
		mold.tube(0.985 if x < 8.0 else 1.03, 0.1, Vector3(x, 2.4, 0), brass, Vector3(0, 0, 90), -1.0, 28)
	for x: float in [4.2, 5.55, 6.85, 8.9]:
		for i in 12:
			var angle := i * TAU / 12.0
			mold.ball(0.03, Vector3(x, 2.4 + cos(angle) * (0.95 if x < 8.0 else 1.0), sin(angle) * (0.95 if x < 8.0 else 1.0)), brass, Vector3.ONE, 6)
	for i in 8:  # Rauchkammertür
		var angle := i * TAU / 8.0
		mold.ball(0.045, Vector3(9.33, 2.4 + cos(angle) * 0.62, sin(angle) * 0.62), brass, Vector3.ONE, 6)
	mold.tube(0.3, 0.06, Vector3(9.42, 2.4, 0), red, Vector3(0, 0, 90), -1.0, 20)
	mold.tube(0.22, 0.09, Vector3(9.42, 2.4, 0), brass, Vector3(0, 0, 90), -1.0, 5)
	# Schornstein, Dome, Pfeife, Glocke
	mold.lathe([Vector2(0.42, 0), Vector2(0.27, 0.2), Vector2(0.25, 0.75), Vector2(0.52, 1.25), Vector2(0.52, 1.35), Vector2(0.44, 1.35), Vector2(0.24, 0.8)], Vector3(8.2, 3.25, 0), dark, 22, false)
	mold.lathe([Vector2(0.53, 1.18), Vector2(0.57, 1.26), Vector2(0.53, 1.34)], Vector3(8.2, 3.25, 0), brass, 22, false)
	for x: float in [6.6, 4.4]:
		mold.lathe([Vector2(0.48, 0), Vector2(0.4, 0.12), Vector2(0.4, 0.4), Vector2(0.28, 0.6), Vector2(0, 0.68)], Vector3(x, 3.28, 0), brass if x > 5.0 else red, 20, false)
	mold.tube(0.06, 0.35, Vector3(3.6, 3.55, 0.25), brass)
	mold.ball(0.08, Vector3(3.6, 3.76, 0.25), brass, Vector3.ONE, 8)
	mold.lathe([Vector2(0.17, 0), Vector2(0.11, 0.14), Vector2(0.08, 0.24), Vector2(0, 0.27)], Vector3(5.5, 3.5, 0), brass, 14, false)
	for z: float in [-0.22, 0.22]:
		mold.rod(Vector3(5.5, 3.3, z), Vector3(5.5, 3.82, z), 0.03, brass)
	mold.rod(Vector3(5.5, 3.82, -0.22), Vector3(5.5, 3.82, 0.22), 0.03, brass)
	# Laterne
	mold.box(Vector3(0.42, 0.5, 0.46), Vector3(9.0, 3.62, 0), dark)
	mold.tube(0.21, 0.08, Vector3(9.23, 3.62, 0), brass, Vector3(0, 0, 90), -1.0, 18)
	mold.tube(0.17, 0.1, Vector3(9.24, 3.62, 0), Kit.paint(Color(1, 0.9, 0.6), 0.2, 0.0, 4.0), Vector3(0, 0, 90), -1.0, 18)
	mold.box(Vector3(0.3, 0.1, 0.34), Vector3(9.0, 3.92, 0), brass)
	# Führerhaus mit Fenstern, Tonnendach und offener Feuerbüchse
	mold.box(Vector3(2.5, 0.1, 2.9), Vector3(1.65, 1.35, 0), dark)
	mold.box(Vector3(0.12, 3.0, 2.9), Vector3(2.8, 2.7, 0), black)
	mold.tube(0.42, 0.08, Vector3(2.72, 2.2, 0), brass, Vector3(0, 0, 90), -1.0, 20)
	mold.tube(0.34, 0.1, Vector3(2.71, 2.2, 0), glowing, Vector3(0, 0, 90), -1.0, 20)
	for i in 3:
		mold.tube(0.12, 0.06, Vector3(2.72, 3.1, -0.5 + i * 0.5), brass, Vector3(0, 0, 90), -1.0, 14)
		mold.tube(0.095, 0.08, Vector3(2.71, 3.1, -0.5 + i * 0.5), Kit.paint(Color(0.95, 0.94, 0.88), 0.4), Vector3(0, 0, 90), -1.0, 14)
	for z: float in [-1.42, 1.42]:
		mold.box(Vector3(2.4, 1.25, 0.1), Vector3(1.65, 2.0, z), red)
		mold.box(Vector3(2.0, 0.9, 0.03), Vector3(1.65, 2.0, z * 1.04), brass)
		mold.box(Vector3(1.9, 0.8, 0.04), Vector3(1.65, 2.0, z * 1.045), red)
		mold.box(Vector3(2.5, 0.08, 0.2), Vector3(1.65, 2.65, z), brass)
		for x: float in [0.5, 1.65, 2.8]:
			mold.box(Vector3(0.12, 1.6, 0.12), Vector3(x, 3.45, z), red)
		mold.box(Vector3(2.4, 0.14, 0.12), Vector3(1.65, 4.18, z), red)
	Kit.sign(node, "NACHTZUG", Vector3(1.65, 2.0, 1.52), 0.34, Color(1.0, 0.82, 0.45), Vector3.ZERO, 1.2)
	var roof: Array[PackedVector3Array] = []
	for end in 2:
		var row := PackedVector3Array()
		for i in 13:
			var angle := lerpf(-1.05, 1.05, i / 12.0)
			row.append(Vector3(0.1 + end * 3.1, 2.62 + cos(angle) * 2.0, sin(angle) * 2.0))
		roof.append(row)
	mold.surface(roof, Kit.cloth(Color(0.16, 0.13, 0.14)), true)
	mold.rod(Vector3(0.1, 3.62, -1.74), Vector3(3.2, 3.62, -1.74), 0.05, brass)
	mold.rod(Vector3(0.1, 3.62, 1.74), Vector3(3.2, 3.62, 1.74), 0.05, brass)
	# Kuhfänger
	for i in 9:
		var z := -1.2 + i * 0.3
		mold.rod(Vector3(9.5, 1.25, z), Vector3(10.35 - absf(z) * 0.45, 0.28, z * 1.05), 0.05, red, 6)
	mold.rod(Vector3(9.5, 1.25, -1.25), Vector3(9.5, 1.25, 1.25), 0.09, red, 8)
	for z: float in [-1.0, 1.0]:
		mold.rod(Vector3(9.78, 0.28, z * 1.26), Vector3(10.38, 0.28, 0), 0.06, brass, 6)
	mold.done()
	Kit.lamp(node, Vector3(2.2, 2.2, 0), Color(1.0, 0.5, 0.2), 1.6, 4.0)
	for x: float in [2.0, 4.0, 6.0]:
		for z: float in [-1.0, 1.0]:
			wheel(node, Vector3(x, 1.12, z), 0.72, wheels)
	for z: float in [-1.0, 1.0]:
		wheel(node, Vector3(8.2, 0.85, z), 0.45, wheels)
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(8.2, 4.8, 0)
	smoke.amount = 110
	smoke.lifetime = 3.2
	smoke.direction = Vector3(-1, 1.1, 0)
	smoke.spread = 14
	smoke.gravity = Vector3(-1.5, 0.6, 0)
	smoke.initial_velocity_min = 2.6
	smoke.initial_velocity_max = 3.8
	var puff := QuadMesh.new()
	puff.size = Vector2(1.7, 1.7)
	smoke.mesh = puff
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	smoke.scale_amount_curve = grow
	smoke.scale_amount_max = 2.2
	smoke.scale_amount_min = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(0.95, 0.82, 0.76, 0.42))
	fade.set_color(1, Color(0.9, 0.85, 0.82, 0.0))
	smoke.color_ramp = fade
	smoke.material_override = Kit.puff()
	node.add_child(smoke)
	return smoke
