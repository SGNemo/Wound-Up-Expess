class_name Figures
extends RefCounted
## Blechfiguren: Füße bei 0, etwa 1,3 hoch, Blick nach +Z.

const GOLD := Color(0.95, 0.72, 0.28)
const BLACK := Color(0.09, 0.08, 0.1)
const STEEL := Color(0.75, 0.76, 0.8)
const CREAM := Color(0.95, 0.87, 0.7)


static func conductor() -> TinMesh:
	var figure := _body(Color(0.13, 0.27, 0.55), Color(0.93, 0.7, 0.53))
	figure.cylinder(0.25, 0.3, 0.17, Color(0.13, 0.27, 0.55), Vector3(0, 1.42, 0))
	figure.cylinder(0.265, 0.27, 0.05, Color(0.75, 0.12, 0.1), Vector3(0, 1.36, 0))
	figure.box(Vector3(0.36, 0.035, 0.2), BLACK, Vector3(0, 1.34, 0.26), Vector3(12, 0, 0))
	figure.sphere(0.045, GOLD, Vector3(0, 1.43, 0.3), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	return figure


## Zinnsoldat: roter Rock, weißes Kreuzband, hohe Bärenfellmütze.
static func tin_soldier() -> TinMesh:
	var figure := _body(Color(0.78, 0.12, 0.1), Color(0.95, 0.76, 0.6))
	for side: float in [-1.0, 1.0]:
		figure.box(Vector3(0.07, 0.62, 0.02), CREAM, Vector3(0, 0.68, 0.27), Vector3(-16, 0, side * 32))
		figure.box(Vector3(0.07, 0.62, 0.02), CREAM, Vector3(0, 0.68, -0.27), Vector3(16, 0, side * 32))
	figure.cylinder(0.24, 0.27, 0.4, BLACK, Vector3(0, 1.5, 0))
	figure.sphere(0.27, BLACK, Vector3(0, 1.7, 0), Vector3(1, 0.55, 1))
	figure.sphere(0.05, GOLD, Vector3(0, 1.5, 0.27), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	return figure


## Mottendame: violettes Kleid, Pelzkragen, staubige Flügel, Fühler.
static func moth_lady() -> TinMesh:
	var figure := _body(Color(0.45, 0.25, 0.55), Color(0.83, 0.74, 0.68))
	figure.sphere(0.27, CREAM, Vector3(0, 0.97, 0), Vector3(1, 0.4, 1))
	var wing := Color(0.8, 0.68, 0.5)
	for side: float in [-1.0, 1.0]:
		figure.sphere(0.4, wing, Vector3(side * 0.36, 0.78, -0.26), Vector3(0.95, 1.1, 0.08), Vector3(0, side * 22, side * -28))
		figure.sphere(0.27, wing.darkened(0.2), Vector3(side * 0.32, 0.4, -0.26), Vector3(0.95, 1.1, 0.08), Vector3(0, side * 22, side * 20))
		figure.sphere(0.1, Color(0.45, 0.25, 0.55), Vector3(side * 0.42, 0.85, -0.23), Vector3(1, 1, 0.3), Vector3(0, side * 22, 0))
		figure.cylinder(0.018, 0.012, 0.34, BLACK, Vector3(side * 0.14, 1.54, 0.04), Vector3(8, 0, side * -26))
		figure.sphere(0.04, GOLD, Vector3(side * 0.22, 1.7, 0.06), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	figure.cylinder(0.27, 0.2, 0.1, Color(0.3, 0.14, 0.38), Vector3(0, 1.39, 0))
	return figure


static func guest(type: StringName) -> TinMesh:
	match type:
		&"moth_lady":
			return moth_lady()
		_:
			return tin_soldier()


static func piggy_bank() -> TinMesh:
	var pink := Color(0.95, 0.55, 0.55)
	var figure := TinMesh.new()
	figure.sphere(0.5, pink, Vector3(0, 0.58, 0), Vector3(0.95, 0.88, 1.15))
	figure.cylinder(0.19, 0.17, 0.2, pink.darkened(0.08), Vector3(0, 0.6, 0.6), Vector3(90, 0, 0))
	for side: float in [-1.0, 1.0]:
		figure.sphere(0.035, BLACK, Vector3(side * 0.07, 0.61, 0.7))
		figure.sphere(0.055, BLACK, Vector3(side * 0.2, 0.8, 0.46))
		figure.cylinder(0.13, 0.0, 0.24, pink.darkened(0.12), Vector3(side * 0.27, 1.02, 0.22), Vector3(12, 0, side * -22))
		# Streng hochgezogene Brauen
		figure.box(Vector3(0.17, 0.035, 0.03), BLACK, Vector3(side * 0.2, 0.91, 0.42), Vector3(-30, 0, side * 18))
		for z: float in [-0.3, 0.3]:
			figure.cylinder(0.11, 0.13, 0.26, pink.darkened(0.08), Vector3(side * 0.25, 0.13, z))
	figure.box(Vector3(0.07, 0.03, 0.34), BLACK, Vector3(0, 1.015, -0.06))
	figure.ring(0.05, 0.09, pink.darkened(0.12), Vector3(0, 0.7, -0.6), Vector3(0, 0, 90), TinMesh.Finish.LACQUER)
	return figure


static func _body(coat: Color, skin: Color) -> TinMesh:
	var figure := TinMesh.new()
	figure.cylinder(0.37, 0.37, 0.07, BLACK, Vector3(0, 0.035, 0))
	figure.cylinder(0.33, 0.31, 0.48, coat, Vector3(0, 0.31, 0))
	figure.cylinder(0.31, 0.17, 0.43, coat, Vector3(0, 0.765, 0))
	figure.ring(0.29, 0.345, GOLD, Vector3(0, 0.36, 0))
	for i in 3:
		figure.sphere(0.032, GOLD, Vector3(0, 0.52 + i * 0.14, 0.315 - i * 0.045), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	for side: float in [-1.0, 1.0]:
		figure.cylinder(0.075, 0.06, 0.46, coat.lightened(0.06), Vector3(side * 0.3, 0.72, 0.08), Vector3(-24, 0, side * 20))
		figure.sphere(0.075, skin, Vector3(side * 0.37, 0.5, 0.18))
		figure.sphere(0.036, BLACK, Vector3(side * 0.09, 1.2, 0.235))
		figure.sphere(0.05, Color(0.9, 0.42, 0.36), Vector3(side * 0.16, 1.1, 0.19), Vector3(1, 1, 0.35), Vector3(0, side * 40, 0))
	figure.sphere(0.25, skin, Vector3(0, 1.17, 0))
	figure.sphere(0.042, skin.darkened(0.15), Vector3(0, 1.14, 0.25))
	# Aufziehschlüssel im Rücken
	figure.cylinder(0.022, 0.022, 0.2, STEEL, Vector3(0, 0.62, -0.36), Vector3(90, 0, 0), TinMesh.Finish.METAL)
	for side: float in [-1.0, 1.0]:
		figure.ring(0.04, 0.085, STEEL, Vector3(side * 0.075, 0.62, -0.47), Vector3(90, 0, 0))
	return figure


## Aufziehschlüssel, steht auf seinem Dorn. Etwa 0,75 hoch.
static func key() -> TinMesh:
	var figure := TinMesh.new()
	figure.cylinder(0.055, 0.055, 0.42, GOLD, Vector3(0, 0.18, 0), Vector3.ZERO, TinMesh.Finish.METAL)
	figure.cylinder(0.12, 0.12, 0.06, GOLD, Vector3(0, 0.06, 0), Vector3.ZERO, TinMesh.Finish.METAL)
	for side: float in [-1.0, 1.0]:
		figure.ring(0.12, 0.24, GOLD, Vector3(side * 0.22, 0.52, 0), Vector3(90, 0, 0))
	return figure
