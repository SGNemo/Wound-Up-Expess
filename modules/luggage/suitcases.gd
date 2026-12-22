class_name Suitcases
extends RefCounted
## Koffer aus Leder, Blech und Holz, dazu was darin liegt. Ursprung ist die Mitte der Unterseite,
## +Z zeigt zum Betrachter.

const Finish := TinMesh.Finish

const MEASURES: Array[Vector3] = [Vector3(0.44, 0.17, 0.32), Vector3(0.52, 0.24, 0.36), Vector3(0.62, 0.32, 0.42)]
const HIDES: Array[Color] = [Color(0.36, 0.2, 0.11), Color(0.2, 0.25, 0.19), Color(0.3, 0.09, 0.07)]
const LID := 0.3  ## Anteil des Deckels an der Höhe


static func closed(size: int) -> TinMesh:
	var all := body(size)
	return all.merge(lid(size), hinge(size))


## Drehpunkt des Deckels, hinten oben am Unterteil.
static func hinge(size: int) -> Vector3:
	var m := MEASURES[size]
	return Vector3(0, m.y * (1.0 - LID), -m.z / 2.0)


static func body(size: int) -> TinMesh:
	var m := MEASURES[size]
	var tall := m.y * (1.0 - LID)
	var tin := TinMesh.new().with_rust(0.3)
	var hide := HIDES[size]
	var wall := 0.018
	tin.box(Vector3(m.x, wall, m.z), hide.darkened(0.3), Vector3(0, wall / 2.0, 0), Vector3.ZERO, Finish.LEATHER)
	for side: float in [-1.0, 1.0]:
		tin.box(Vector3(m.x, tall, wall), hide, Vector3(0, tall / 2.0, side * (m.z - wall) / 2.0), Vector3.ZERO, Finish.LEATHER)
		tin.box(Vector3(wall, tall, m.z), hide, Vector3(side * (m.x - wall) / 2.0, tall / 2.0, 0), Vector3.ZERO, Finish.LEATHER)
		# Riemen und Schlösser
		tin.box(Vector3(0.035, tall, 0.012), hide.darkened(0.45), Vector3(side * m.x * 0.27, tall / 2.0, m.z / 2.0 + 0.005), Vector3.ZERO, Finish.LEATHER)
		tin.box(Vector3(0.05, 0.035, 0.018), Figures.BRASS, Vector3(side * m.x * 0.27, tall - 0.02, m.z / 2.0 + 0.012), Vector3.ZERO, Finish.METAL)
		for y: float in [0.03, tall - 0.012]:
			tin.box(Vector3(0.05, 0.045, 0.05), Figures.BRASS if size != 1 else Figures.IRON, Vector3(side * (m.x / 2.0 - 0.018), y, m.z / 2.0 - 0.018), Vector3.ZERO, Finish.METAL)
	tin.pipe([Vector3(-0.07, tall - 0.045, m.z / 2.0), Vector3(-0.05, tall - 0.045, m.z / 2.0 + 0.035), Vector3(0.05, tall - 0.045, m.z / 2.0 + 0.035), Vector3(0.07, tall - 0.045, m.z / 2.0)], 0.011, hide.darkened(0.5), Finish.LEATHER)
	if size == 2:
		# Aufkleber von weit her
		tin.box(Vector3(0.12, 0.08, 0.004), Color(0.62, 0.5, 0.33), Vector3(0.0, 0.07, m.z / 2.0 + 0.002), Vector3(0, 0, 9), Finish.PLAIN)
	return tin


## Ursprung ist der Drehpunkt.
static func lid(size: int) -> TinMesh:
	var m := MEASURES[size]
	var tall := m.y * LID
	var tin := TinMesh.new().with_rust(0.3)
	var hide := HIDES[size]
	tin.box(Vector3(m.x, 0.018, m.z), hide, Vector3(0, tall - 0.009, m.z / 2.0), Vector3.ZERO, Finish.LEATHER)
	for side: float in [-1.0, 1.0]:
		tin.box(Vector3(m.x, tall, 0.018), hide, Vector3(0, tall / 2.0, m.z / 2.0 + side * (m.z - 0.018) / 2.0), Vector3.ZERO, Finish.LEATHER)
		tin.box(Vector3(0.018, tall, m.z), hide, Vector3(side * (m.x - 0.018) / 2.0, tall / 2.0, m.z / 2.0), Vector3.ZERO, Finish.LEATHER)
		tin.box(Vector3(0.037, 0.012, m.z + 0.01), hide.darkened(0.45), Vector3(side * m.x * 0.27, tall + 0.002, m.z / 2.0), Vector3.ZERO, Finish.LEATHER)
	return tin


## Was im offenen Koffer liegt, je nach LuggageGame.LOADS.
static func contents(size: int, load: int) -> TinMesh:
	var m := MEASURES[size]
	var tin := TinMesh.new().with_rust(0.1)
	var top := m.y * (1.0 - LID)
	var wide := m.x * 0.42
	var random := RandomNumberGenerator.new()
	random.seed = load + 3
	match load:
		0:
			for i in 5:
				tin.sphere(0.022, Color(0.75, 0.73, 0.68), Vector3((i - 2) * wide * 0.4, 0.045, (i * 2 % 3 - 1) * 0.06), Vector3.ONE, Vector3.ZERO, Finish.PLAIN, 10)
		1, 2:
			for i in 3:
				var tone: Color = [Color(0.35, 0.36, 0.38), Color(0.4, 0.22, 0.16), Color(0.24, 0.3, 0.25)][i] if load == 1 else [Color(0.36, 0.07, 0.07), Color(0.1, 0.11, 0.16), Color(0.55, 0.44, 0.28)][i]
				tin.sphere(0.12, tone, Vector3((i - 1) * wide * 0.72, top * 0.72, (i % 2) * 0.05 - 0.02), Vector3(0.95, 0.5, 1.05), Vector3(0, i * 25, 0), Finish.CLOTH, 16)
			if load == 1:
				_coins(tin, 5, wide, top + 0.03, random)
		3:
			tin.box(Vector3(m.x * 0.88, 0.02, m.z * 0.84), Color(0.25, 0.04, 0.05), Vector3(0, top - 0.03, 0), Vector3.ZERO, Finish.VELVET)
			for i in 7:
				var x := (i - 3) * wide * 0.3
				tin.box(Vector3(0.016, 0.01, m.z * 0.6), Color(0.78, 0.76, 0.72), Vector3(x, top - 0.012, 0.0), Vector3.ZERO, Finish.METAL)
				tin.sphere(0.024, Color(0.78, 0.76, 0.72), Vector3(x, top - 0.01, -m.z * 0.3), Vector3(1, 0.4, 1.5), Vector3.ZERO, Finish.METAL, 10)
		4:
			tin.sphere(0.2, Color(0.55, 0.33, 0.1), Vector3(0, top * 0.55, 0), Vector3(m.x * 2.1, 0.55, m.z * 1.9), Vector3.ZERO, Finish.METAL, 18)
			_coins(tin, 46, wide, top + 0.02, random)
	return tin


static func _coins(tin: TinMesh, count: int, wide: float, height: float, random: RandomNumberGenerator) -> void:
	for i in count:
		var x := random.randf_range(-wide, wide)
		var z := random.randf_range(-0.11, 0.11)
		var up := height - 0.09 * (x * x / (wide * wide) + z * z / 0.0121) * 0.5
		tin.cylinder(0.03, 0.03, 0.009, Figures.BRASS, Vector3(x, up, z), Vector3(random.randf_range(-35, 35), 0, random.randf_range(-35, 35)), Finish.METAL, 12)
