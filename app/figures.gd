class_name Figures
extends RefCounted
## Blechfiguren in Abendgarderobe: Füße bei 0, etwa 1,75 hoch, Blick nach +Z.
## Alle tragen einen Aufziehschlüssel im Rücken.

const GOLD := Color(0.9, 0.69, 0.38)
const BLACK := Color(0.045, 0.04, 0.05)
const STEEL := Color(0.7, 0.71, 0.76)
const CREAM := Color(0.9, 0.84, 0.74)
const WINE := Color(0.36, 0.02, 0.07)
const PORCELAIN := Color(0.82, 0.66, 0.54)


## Schaffner im Frack mit flacher Mütze.
static func conductor() -> TinMesh:
	var figure := _gentleman(BLACK, WINE, PORCELAIN)
	figure.cylinder(0.145, 0.19, 0.09, BLACK, Vector3(0, 1.72, 0))
	figure.cylinder(0.148, 0.148, 0.035, GOLD, Vector3(0, 1.675, 0), Vector3.ZERO, TinMesh.Finish.METAL)
	figure.box(Vector3(0.22, 0.02, 0.11), BLACK, Vector3(0, 1.655, 0.16), Vector3(14, 0, 0))
	figure.sphere(0.03, GOLD, Vector3(0, 1.72, 0.175), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	_moustache(figure)
	return figure


## Zinnsoldat a. D.: Offizier in Galauniform, Halbmaske.
static func tin_soldier() -> TinMesh:
	var figure := _gentleman(WINE, BLACK, PORCELAIN)
	for side: float in [-1.0, 1.0]:
		figure.cylinder(0.1, 0.1, 0.035, GOLD, Vector3(side * 0.225, 1.335, 0), Vector3(0, 0, side * -12), TinMesh.Finish.METAL)
	figure.box(Vector3(0.05, 0.62, 0.015), GOLD, Vector3(0, 1.08, 0.185), Vector3(-4, 0, 34), TinMesh.Finish.METAL)
	figure.sphere(0.145, Color(0.09, 0.05, 0.035), Vector3(0, 1.6, -0.025), Vector3(1.03, 0.85, 1.0))
	_mask(figure, BLACK)
	_moustache(figure)
	return figure


## Mottendame: Abendkleid, lange Handschuhe, Flügel wie ein Cape.
static func moth_lady() -> TinMesh:
	var dress := Color(0.1, 0.045, 0.17)
	var skin := PORCELAIN.lightened(0.12)
	var figure := TinMesh.new()
	figure.cylinder(0.33, 0.13, 0.95, dress, Vector3(0, 0.475, 0))
	figure.ring(0.3, 0.335, GOLD, Vector3(0, 0.05, 0))
	figure.cylinder(0.12, 0.165, 0.28, dress, Vector3(0, 1.07, 0))
	figure.ring(0.105, 0.14, GOLD, Vector3(0, 0.95, 0))
	figure.sphere(0.165, skin, Vector3(0, 1.22, 0), Vector3(1.15, 0.55, 0.8))
	figure.cylinder(0.045, 0.04, 0.16, skin, Vector3(0, 1.36, 0))
	figure.ring(0.045, 0.065, GOLD, Vector3(0, 1.33, 0))
	figure.sphere(0.125, skin, Vector3(0, 1.51, 0), Vector3(0.95, 1.15, 1.0))
	figure.sphere(0.14, Color(0.05, 0.03, 0.04), Vector3(0, 1.56, -0.035), Vector3(1.0, 0.95, 0.95))
	figure.sphere(0.075, Color(0.05, 0.03, 0.04), Vector3(0, 1.67, -0.1))
	figure.sphere(0.024, Color(0.65, 0.02, 0.07), Vector3(0, 1.45, 0.122), Vector3(1.3, 0.6, 0.5))
	_mask(figure, GOLD)
	for side: float in [-1.0, 1.0]:
		figure.cylinder(0.035, 0.045, 0.3, skin, Vector3(side * 0.215, 1.1, 0.03), Vector3(-12, 0, side * 14))
		figure.cylinder(0.034, 0.04, 0.32, dress, Vector3(side * 0.235, 0.87, 0.13), Vector3(-46, 0, side * -8))
		figure.sphere(0.32, Color(0.42, 0.32, 0.24), Vector3(side * 0.2, 0.98, -0.17), Vector3(0.75, 1.3, 0.07), Vector3(4, side * 16, side * -16))
		figure.sphere(0.075, WINE, Vector3(side * 0.27, 1.1, -0.2), Vector3(1, 1.3, 0.45), Vector3(0, side * 16, 0))
		figure.cylinder(0.01, 0.006, 0.24, GOLD, Vector3(side * 0.08, 1.75, 0.04), Vector3(16, 0, side * -26), TinMesh.Finish.METAL)
	_back_key(figure, 1.0)
	return figure


## Die Staubmaus hinter der Bar: Weste, Fliege, wache Augen.
static func dust_mouse() -> TinMesh:
	var fur := Color(0.3, 0.27, 0.29)
	var figure := _suit(Color(0.85, 0.8, 0.74), BLACK)
	figure.cylinder(0.168, 0.205, 0.4, WINE, Vector3(0, 1.08, 0.012))
	figure.sphere(0.155, fur, Vector3(0, 1.55, 0), Vector3(0.95, 1.0, 1.0))
	figure.cylinder(0.1, 0.025, 0.2, fur, Vector3(0, 1.51, 0.18), Vector3(96, 0, 0))
	figure.sphere(0.026, BLACK, Vector3(0, 1.5, 0.285))
	for side: float in [-1.0, 1.0]:
		figure.cylinder(0.125, 0.125, 0.03, fur, Vector3(side * 0.15, 1.71, -0.02), Vector3(90, 0, 0))
		figure.cylinder(0.085, 0.085, 0.034, Color(0.45, 0.22, 0.25), Vector3(side * 0.15, 1.71, -0.018), Vector3(90, 0, 0))
		figure.sphere(0.022, Color(0.95, 0.75, 0.35), Vector3(side * 0.07, 1.59, 0.135))
	return figure


static func guest(type: StringName) -> TinMesh:
	match type:
		&"moth_lady":
			return moth_lady()
		_:
			return tin_soldier()


## Der Bankier: schwarz lackiert, Messingbeschläge, Monokel.
static func piggy_bank() -> TinMesh:
	var figure := TinMesh.new()
	figure.sphere(0.5, BLACK, Vector3(0, 0.6, 0), Vector3(0.95, 0.88, 1.15))
	figure.ring(0.43, 0.47, GOLD, Vector3(0, 0.6, 0.12), Vector3(90, 0, 0))
	figure.cylinder(0.19, 0.16, 0.2, GOLD, Vector3(0, 0.62, 0.58), Vector3(90, 0, 0), TinMesh.Finish.METAL)
	for side: float in [-1.0, 1.0]:
		figure.sphere(0.03, BLACK, Vector3(side * 0.06, 0.63, 0.685))
		figure.sphere(0.045, Color(0.95, 0.9, 0.8), Vector3(side * 0.19, 0.82, 0.44))
		figure.sphere(0.024, BLACK, Vector3(side * 0.185, 0.815, 0.478))
		figure.box(Vector3(0.17, 0.03, 0.04), GOLD, Vector3(side * 0.19, 0.89, 0.43), Vector3(-30, 0, side * 16), TinMesh.Finish.METAL)
		figure.cylinder(0.12, 0.0, 0.24, GOLD, Vector3(side * 0.27, 1.02, 0.2), Vector3(12, 0, side * -22), TinMesh.Finish.METAL)
		for z: float in [-0.3, 0.3]:
			figure.cylinder(0.09, 0.12, 0.26, GOLD, Vector3(side * 0.25, 0.13, z), Vector3.ZERO, TinMesh.Finish.METAL)
	figure.ring(0.062, 0.08, GOLD, Vector3(0.19, 0.82, 0.475), Vector3(80, 0, 0))
	figure.cylinder(0.006, 0.006, 0.34, GOLD, Vector3(0.27, 0.66, 0.44), Vector3(0, 0, 10), TinMesh.Finish.METAL)
	figure.box(Vector3(0.07, 0.03, 0.34), GOLD, Vector3(0, 1.03, -0.1), Vector3.ZERO, TinMesh.Finish.METAL)
	return figure


## Hose, Rumpf, Arme. Kopf und Kragen kommen darüber.
static func _suit(coat: Color, trousers: Color) -> TinMesh:
	var figure := TinMesh.new()
	for side: float in [-1.0, 1.0]:
		figure.sphere(0.075, BLACK, Vector3(side * 0.085, 0.035, 0.045), Vector3(0.8, 0.5, 1.5))
		figure.cylinder(0.062, 0.085, 0.8, trousers, Vector3(side * 0.085, 0.45, 0))
		figure.cylinder(0.05, 0.062, 0.32, coat, Vector3(side * 0.25, 1.17, 0.02), Vector3(-8, 0, side * 14))
		figure.cylinder(0.042, 0.05, 0.3, coat, Vector3(side * 0.265, 0.94, 0.12), Vector3(-48, 0, side * -10))
		figure.sphere(0.046, CREAM, Vector3(side * 0.24, 0.84, 0.24))
	figure.cylinder(0.16, 0.2, 0.42, coat, Vector3(0, 1.07, 0))
	figure.sphere(0.2, coat, Vector3(0, 1.28, 0), Vector3(1.22, 0.42, 0.85))
	figure.cylinder(0.055, 0.055, 0.12, CREAM, Vector3(0, 1.38, 0))
	for side: float in [-1.0, 1.0]:
		figure.box(Vector3(0.06, 0.042, 0.025), WINE, Vector3(side * 0.036, 1.335, 0.13), Vector3(0, 0, side * 14))
	_back_key(figure, 1.1)
	return figure


static func _gentleman(coat: Color, trousers: Color, skin: Color) -> TinMesh:
	var figure := _suit(coat, trousers if trousers == BLACK else BLACK)
	figure.cylinder(0.15, 0.185, 0.24, coat, Vector3(0, 0.8, -0.02))  # Frackschoß
	figure.box(Vector3(0.12, 0.3, 0.02), CREAM, Vector3(0, 1.18, 0.182), Vector3(-6, 0, 0))
	for i in 2:
		figure.sphere(0.016, GOLD, Vector3(0, 1.0 - i * 0.09, 0.18), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	figure.sphere(0.13, skin, Vector3(0, 1.54, 0), Vector3(0.95, 1.18, 1.0))
	figure.sphere(0.024, skin.darkened(0.12), Vector3(0, 1.53, 0.13), Vector3(0.8, 1.4, 1.0))
	for side: float in [-1.0, 1.0]:
		figure.sphere(0.016, BLACK, Vector3(side * 0.048, 1.57, 0.118))
		figure.box(Vector3(0.05, 0.012, 0.02), BLACK, Vector3(side * 0.05, 1.605, 0.116), Vector3(0, 0, side * 8))
	return figure


static func _moustache(figure: TinMesh) -> void:
	for side: float in [-1.0, 1.0]:
		figure.box(Vector3(0.055, 0.016, 0.02), BLACK, Vector3(side * 0.028, 1.488, 0.13), Vector3(0, side * 18, side * -12))


static func _mask(figure: TinMesh, color: Color) -> void:
	var finish := TinMesh.Finish.METAL if color == GOLD else TinMesh.Finish.LACQUER
	for side: float in [-1.0, 1.0]:
		figure.sphere(0.052, color, Vector3(side * 0.05, 1.555, 0.105), Vector3(1.15, 0.75, 0.5), Vector3(0, side * 22, side * 12), finish)
		figure.sphere(0.015, Color(0.95, 0.92, 0.85), Vector3(side * 0.05, 1.553, 0.13))


static func _back_key(figure: TinMesh, height: float) -> void:
	figure.cylinder(0.015, 0.015, 0.14, GOLD, Vector3(0, height, -0.24), Vector3(90, 0, 0), TinMesh.Finish.METAL)
	for side: float in [-1.0, 1.0]:
		figure.ring(0.025, 0.052, GOLD, Vector3(side * 0.045, height, -0.31), Vector3(90, 0, 0))


## Aufziehschlüssel, steht auf seinem Dorn. Etwa 0,75 hoch.
static func key() -> TinMesh:
	var figure := TinMesh.new()
	figure.cylinder(0.055, 0.055, 0.42, GOLD, Vector3(0, 0.18, 0), Vector3.ZERO, TinMesh.Finish.METAL)
	figure.cylinder(0.12, 0.12, 0.06, GOLD, Vector3(0, 0.06, 0), Vector3.ZERO, TinMesh.Finish.METAL)
	for side: float in [-1.0, 1.0]:
		figure.ring(0.12, 0.24, GOLD, Vector3(side * 0.22, 0.52, 0), Vector3(90, 0, 0))
	return figure
