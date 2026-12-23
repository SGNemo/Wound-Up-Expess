extends RefCounted
## Der Waggon von Schräglage, gebaut aus denselben Teilen wie der Zug im Spiel. Maße aus world.gd.
## An beiden Enden stehen die Türen offen.

const World := preload("world.gd")
const Finish := TinMesh.Finish
const Joint := TinMesh.Joint
const TOP := 3.7
const LOW := Color(0.27, 0.33, 0.3)
const HIGH := Color(0.46, 0.33, 0.25)


static func shell() -> TinMesh:
	var t := TinMesh.new()
	var random := RandomNumberGenerator.new()
	random.seed = 12
	var half := World.HALF
	var back := World.BACK
	var front := World.FRONT
	var plank := (front - back) / 15.0
	for row in 15:
		var z := back + (row + 0.5) * plank
		var from := -half
		while from < half:
			var to := minf(half, from + random.randf_range(1.8, 4.4))
			t.box(Vector3(to - from - 0.02, 0.06, plank - 0.014), Color(0.46, 0.33, 0.22).darkened(random.randf_range(0.0, 0.35)), Vector3((from + to) / 2.0, -0.03, z), Vector3.ZERO, Finish.WOOD)
			from = to
	t.box(Vector3(half * 2.0, 0.34, front - back - 0.1), Works.BLACK, Vector3(0, -0.24, (front + back) / 2.0))
	# Kante zur Kamera
	t.with_joint(Joint.RIVETS_LEVEL, 0.026)
	t.box(Vector3(half * 2.0 + 0.2, 0.44, 0.1), LOW.darkened(0.2), Vector3(0, -0.02, front + 0.05))
	t.with_joint(Joint.NONE)
	t.pipe([Vector3(-half, 0.24, front + 0.05), Vector3(half, 0.24, front + 0.05)], 0.035, Works.COPPER, Finish.METAL)
	# Rückwand mit offenen Fenstern, dahinter zieht das Haus vorbei
	var count := 9
	var gap := half * 2.0 / count
	for i in count:
		var x := (i - (count - 1) / 2.0) * gap
		t.with_joint(Joint.RIVETS, 0.032)
		t.box(Vector3(gap + 0.02, 1.3, 0.08), LOW.darkened(0.12 * (i % 2)), Vector3(x, 0.65, back + 0.006 * (i % 2)))
		t.box(Vector3(gap + 0.02, TOP - 2.65, 0.08), HIGH.darkened(0.1 * (i % 2)), Vector3(x, (TOP + 2.65) / 2.0, back))
		t.with_joint(Joint.NONE)
		t.box(Vector3(0.05, 1.35, 0.07), Works.IRON, Vector3(x, 1.98, back + 0.03))
		t.box(Vector3(gap - 0.3, 0.05, 0.07), Works.IRON, Vector3(x, 2.3, back + 0.03))
	for i in count + 1:
		var x := clampf((i - count / 2.0) * gap, -half + 0.06, half - 0.06)
		t.with_joint(Joint.RIVETS_SIDES, 0.028)
		t.box(Vector3(0.32, 1.4, 0.08), HIGH, Vector3(x, 1.97, back))
		t.box(Vector3(0.17, TOP, 0.06), Works.IRON, Vector3(x, TOP / 2.0, back + 0.07))
		t.with_joint(Joint.NONE)
		for k in 4:
			var a := deg_to_rad(12.0 + k * 22.0)
			t.box(Vector3(0.07, 0.42, 0.13), Works.IRON, Vector3(x, TOP - 0.75 + sin(a) * 0.95, back + 1.02 - cos(a) * 0.95), Vector3(rad_to_deg(a), 0, 0))
	t.with_joint(Joint.RIVETS_LEVEL, 0.026)
	t.box(Vector3(half * 2.0, 0.14, 0.12), Works.IRON, Vector3(0, 1.28, back + 0.05))
	t.box(Vector3(half * 2.0, 0.16, 0.22), Works.IRON, Vector3(0, TOP, back + 0.03))
	t.with_joint(Joint.NONE)
	t.pipe([Vector3(-half, 2.92, back + 0.27), Vector3(half, 2.92, back + 0.27)], 0.07, Works.COPPER, Finish.METAL)
	for i in 10:
		t.barrel(0.1, 0.07, Works.IRON, Vector3((i - 4.5) * 1.8, 2.92, back + 0.27), Vector3(0, 0, 90), Finish.METAL, 14)
	# Haltestange, daran die Schlaufen
	t.pipe([Vector3(-half + 0.2, 3.25, 0.4), Vector3(half - 0.2, 3.25, 0.4)], 0.035, Works.BRASS, Finish.METAL)
	for end: float in [-1.0, 1.0]:
		var x := end * half
		t.with_joint(Joint.RIVETS, 0.032)
		t.box(Vector3(0.09, TOP, World.DOOR.x - back), HIGH.darkened(0.1), Vector3(x, TOP / 2.0, (World.DOOR.x + back) / 2.0))
		t.box(Vector3(0.09, 0.7, front - World.DOOR.y), LOW, Vector3(x, 0.35, (front + World.DOOR.y) / 2.0))
		t.with_joint(Joint.RIVETS_SIDES, 0.03)
		for z: float in [World.DOOR.x, World.DOOR.y]:
			t.box(Vector3(0.18, TOP if z == World.DOOR.x else 2.5, 0.12), Works.IRON, Vector3(x, (TOP if z == World.DOOR.x else 2.5) / 2.0, z))
		t.with_joint(Joint.NONE)
		t.box(Vector3(0.18, 0.14, World.DOOR.y + 0.12), Works.IRON, Vector3(x, 2.5, World.DOOR.y / 2.0))
		t.box(Vector3(0.3, 0.03, World.DOOR.y), Works.OCHRE, Vector3(x, 0.0, World.DOOR.y / 2.0))
		for k in 4:  # Warnstreifen auf der Schwelle
			t.box(Vector3(0.3, 0.034, 0.16), Works.BLACK, Vector3(x, 0.0, 0.17 + k * 0.36), Vector3(0, 32, 0))
		Decor.lantern(t, Vector3(x - end * 0.24, 2.62, World.DOOR.y + 0.1))
	# Welche Seite welche Farbe ist, steht auch an den Türen.
	for end: float in [-1.0, 1.0]:
		t.box(Vector3(0.05, 0.5, 0.9), Color(0.62, 0.09, 0.06) if end < 0.0 else Color(0.06, 0.06, 0.07), Vector3(end * (half - 0.06), 2.95, World.DOOR.y / 2.0))
	return t


static func furniture() -> TinMesh:
	var t := TinMesh.new()
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var wood := Color(0.36, 0.22, 0.13)
	# Theke
	var bar := World.BAR
	t.box(Vector3(3.1, 1.0, 0.6), wood, bar + Vector3(0, 0.5, 0), Vector3.ZERO, Finish.WOOD)
	for i in 5:
		t.box(Vector3(0.5, 0.74, 0.03), wood.lightened(0.08), bar + Vector3(-1.2 + i * 0.6, 0.5, 0.31), Vector3.ZERO, Finish.WOOD)
	t.box(Vector3(3.3, 0.07, 0.78), wood.darkened(0.35), bar + Vector3(0, 1.03, 0), Vector3.ZERO, Finish.WOOD)
	t.pipe([bar + Vector3(-1.55, 0.2, 0.46), bar + Vector3(1.55, 0.2, 0.46)], 0.03, Works.BRASS, Finish.METAL)
	# Kasse
	var till := World.TILL
	t.box(Vector3(1.4, 0.85, 0.75), Works.SCRAP_RED, till + Vector3(0, 0.43, 0))
	t.with_joint(Joint.RIVETS_LEVEL, 0.02)
	t.box(Vector3(1.5, 0.08, 0.85), Works.IRON, till + Vector3(0, 0.89, 0))
	t.with_joint(Joint.NONE)
	t.prop(preload("res://app/props/cashregister_01.res"), till + Vector3(-0.1, 0.93, 0.05), Vector3.ZERO, 1.35, Color(0.42, 0.33, 0.24))
	# Ofen
	t.prop(preload("res://app/props/barrel_stove.res"), World.STOVE + Vector3(0, 0, 0), Vector3(0, -20, 0), 1.05)
	t.cylinder(0.085, 0.085, 2.6, Works.IRON, World.STOVE + Vector3(0, 2.2, -0.12), Vector3(0, 0, 1.5), Finish.LACQUER, 12)
	# Regler
	var drive := World.DRIVE
	t.with_joint(Joint.RIVETS, 0.024)
	t.box(Vector3(0.95, 1.0, 0.5), Works.SCRAP_GREEN, drive + Vector3(0, 0.5, -0.05))
	t.with_joint(Joint.NONE)
	t.box(Vector3(1.05, 0.07, 0.62), Works.IRON, drive + Vector3(0, 1.02, -0.05))
	for i in 3:
		t.cylinder(0.15, 0.15, 0.07, Works.BRASS, drive + Vector3(-0.32 + i * 0.32, 1.4 + 0.12 * (i % 2), -0.3), Vector3(90, 0, 0), Finish.METAL, 20)
		t.cylinder(0.125, 0.125, 0.074, Color(0.62, 0.54, 0.4), drive + Vector3(-0.32 + i * 0.32, 1.4 + 0.12 * (i % 2), -0.295), Vector3(90, 0, 0), Finish.PLAIN, 18)
		t.box(Vector3(0.012, 0.1, 0.012), Works.BLACK, drive + Vector3(-0.32 + i * 0.32, 1.43 + 0.12 * (i % 2), -0.255), Vector3(0, 0, 30 - i * 40), Finish.PLAIN)
		t.pipe([drive + Vector3(-0.32 + i * 0.32, 1.3, -0.33), drive + Vector3(-0.32 + i * 0.32, 1.0, -0.33)], 0.02, Works.COPPER, Finish.METAL)
	# Automat, ein kleiner Kessel
	var reels := World.REELS
	t.with_joint(Joint.RIVETS, 0.022)
	t.box(Vector3(0.95, 1.05, 0.62), Works.SCRAP_RED.darkened(0.15), reels + Vector3(0, 0.52, 0))
	t.box(Vector3(1.0, 0.85, 0.5), Works.STEEL.darkened(0.4), reels + Vector3(0, 1.42, -0.04))
	t.with_joint(Joint.NONE)
	t.barrel(0.3, 1.0, Works.BRASS, reels + Vector3(0, 1.86, -0.06), Vector3(0, 0, 90), Finish.METAL, 24)
	t.box(Vector3(0.84, 0.46, 0.04), Works.BRASS, reels + Vector3(0, 1.42, 0.21), Vector3.ZERO, Finish.METAL)
	t.box(Vector3(0.74, 0.36, 0.045), Color(0.03, 0.025, 0.02), reels + Vector3(0, 1.42, 0.215), Vector3.ZERO, Finish.PLAIN)
	t.box(Vector3(0.6, 0.12, 0.2), Works.IRON, reels + Vector3(0, 0.8, 0.36))
	# Kleinkram, der fest hängt
	t.merge(Decor.rack(-8.2, -3.0, World.BACK, random), Vector3(0, 0.1, 0))
	t.merge(Decor.rack(0.9, 5.4, World.BACK, random), Vector3(0, 0.1, 0))
	Decor.clock(t, Vector3(World.HALF - 0.1, 2.9, -1.1), -90.0)
	Decor.notices(t, Vector3(-World.HALF + 0.1, 1.9, -1.15), 90.0, random)
	return t


## Runder Tisch: links rot, rechts schwarz, rundherum eine Bande.
static func table() -> TinMesh:
	var t := TinMesh.new()
	var at := World.TABLE
	var radius := World.TABLE_RADIUS
	var wood := Color(0.33, 0.18, 0.1)
	t.cylinder(0.72, 0.5, 0.12, wood.darkened(0.3), Vector3(at.x, 0.06, at.z), Vector3.ZERO, Finish.WOOD, 28)
	t.barrel(0.3, at.y - 0.12, wood, Vector3(at.x, at.y / 2.0, at.z), Vector3.ZERO, Finish.WOOD, 20)
	t.cylinder(radius * 0.7, radius + 0.04, 0.16, wood.darkened(0.15), at + Vector3(0, -0.1, 0), Vector3.ZERO, Finish.WOOD, 40)
	t.ring(radius - 0.03, radius + 0.13, wood.lightened(0.05), at + Vector3(0, 0.02, 0), Vector3.ZERO, Finish.WOOD, 48)
	t.ring(radius - 0.06, radius - 0.01, Works.BRASS, at + Vector3(0, 0.05, 0), Vector3.ZERO, Finish.METAL, 48)
	for side: float in [-1.0, 1.0]:
		var outline: Array[Vector2] = []
		for i in 25:
			var angle := lerpf(-PI / 2.0, PI / 2.0, i / 24.0)
			outline.append(Vector2(cos(angle) * side, sin(angle) * side) * (radius - 0.03))
		t.plate(outline, 0.03, Color(0.72, 0.07, 0.05) if side < 0.0 else Color(0.055, 0.055, 0.065), at + Vector3(0, 0.0, 0), Vector3(-90, 0, 0), Finish.CLOTH)
	t.box(Vector3(0.02, 0.012, radius * 2.0 - 0.1), Works.BRASS, at + Vector3(0, 0.02, 0), Vector3.ZERO, Finish.METAL)
	for i in 24:
		var angle := TAU * i / 24.0
		t.sphere(0.022, Works.BRASS, at + Vector3(cos(angle) * (radius + 0.05), 0.085, sin(angle) * (radius + 0.05)), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
	return t


static func piano() -> TinMesh:
	var t := TinMesh.new()
	var wood := Color(0.2, 0.1, 0.07)
	t.box(Vector3(1.5, 1.05, 0.36), wood, Vector3(0, 0.67, -0.14), Vector3.ZERO, Finish.WOOD)
	t.box(Vector3(1.56, 0.06, 0.46), wood.darkened(0.3), Vector3(0, 1.22, -0.12), Vector3.ZERO, Finish.WOOD)
	t.box(Vector3(1.5, 0.12, 0.34), wood.darkened(0.15), Vector3(0, 0.7, 0.16), Vector3.ZERO, Finish.WOOD)
	t.box(Vector3(1.38, 0.03, 0.2), Color(0.62, 0.55, 0.42), Vector3(0, 0.775, 0.2), Vector3.ZERO, Finish.PLAIN)
	for i in 26:
		if i % 7 not in [2, 6]:
			t.box(Vector3(0.028, 0.025, 0.12), Color(0.03, 0.03, 0.03), Vector3(-0.65 + i * 0.052, 0.795, 0.16), Vector3.ZERO, Finish.PLAIN)
	for x: float in [-0.68, 0.68]:
		t.box(Vector3(0.08, 0.55, 0.08), wood.darkened(0.2), Vector3(x, 0.4, 0.28), Vector3.ZERO, Finish.WOOD)
		for z: float in [-0.22, 0.28]:
			t.cylinder(0.07, 0.07, 0.05, Works.BRASS, Vector3(x, 0.07, z), Vector3(90, 0, 0), Finish.METAL, 14)
		Decor.lantern(t, Vector3(x * 0.8, 1.25, -0.12))
	return t


static func bucket() -> TinMesh:
	var t := TinMesh.new()
	t.cylinder(0.15, 0.21, 0.34, Color(0.6, 0.12, 0.08), Vector3(0, 0.18, 0), Vector3.ZERO, Finish.LACQUER, 20)
	t.cylinder(0.185, 0.185, 0.02, Color(0.16, 0.3, 0.36), Vector3(0, 0.33, 0), Vector3.ZERO, Finish.METAL, 18)
	t.ring(0.2, 0.225, Works.IRON, Vector3(0, 0.35, 0), Vector3.ZERO, Finish.METAL, 22)
	t.pipe([Vector3(-0.2, 0.34, 0), Vector3(-0.12, 0.52, 0), Vector3(0.12, 0.52, 0), Vector3(0.2, 0.34, 0)], 0.012, Works.IRON, Finish.METAL)
	return t


static func bottle(kind: int) -> TinMesh:
	var t := TinMesh.new()
	var glass: Color = [Color(0.1, 0.3, 0.14), Color(0.42, 0.2, 0.06), Color(0.12, 0.24, 0.34)][kind % 3]
	t.cylinder(0.085, 0.085, 0.26, glass, Vector3(0, -0.08, 0), Vector3.ZERO, Finish.METAL, 14)
	t.cylinder(0.03, 0.085, 0.08, glass, Vector3(0, 0.09, 0), Vector3.ZERO, Finish.METAL, 14)
	t.cylinder(0.028, 0.03, 0.09, glass, Vector3(0, 0.17, 0), Vector3.ZERO, Finish.METAL, 10)
	t.cylinder(0.088, 0.088, 0.1, Color(0.62, 0.52, 0.36), Vector3(0, -0.07, 0), Vector3.ZERO, Finish.CLOTH, 14)
	return t


static func chip(color: Color) -> TinMesh:
	var t := TinMesh.new()
	t.cylinder(0.15, 0.15, 0.06, color, Vector3.ZERO, Vector3.ZERO, Finish.LACQUER, 18)
	t.cylinder(0.09, 0.09, 0.066, Color(0.75, 0.62, 0.4), Vector3.ZERO, Vector3.ZERO, Finish.METAL, 14)
	return t
