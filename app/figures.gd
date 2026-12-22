class_name Figures
extends RefCounted
## Gestalten im langen Mantel: Füße bei 0, etwa 1,8 hoch, Blick nach +Z.
## Jede Gästesorte trägt ein eigenes Tier als Blechmaske. Nur der Heizer, also der
## Spieler, trägt eine Gasmaske.

const BRASS := Color(0.74, 0.47, 0.22)
const IRON := Color(0.25, 0.21, 0.19)
const DARK := Color(0.4, 0.31, 0.26)
const PALE := Color(0.78, 0.66, 0.52)
const LEATHER := Color(0.23, 0.16, 0.12)
const SOOT := Color(0.03, 0.025, 0.025)
const EMBER := Color(1.0, 0.5, 0.12)
const FELT := Color(0.16, 0.14, 0.14)

const Finish := TinMesh.Finish

enum Hat { NONE, FELT, CAP, STOKER }

## Fertige Figuren, damit beim Einsteigen nichts neu gebaut wird.
static var _ready_made: Dictionary[String, ArrayMesh] = {}


## Der Spieler: Schaffnermütze, Gasmaske, zweireihiger Mantel.
static func stoker() -> ArrayMesh:
	return _once("stoker", func() -> TinMesh:
		var figure := _person(Color(0.15, 0.18, 0.27), Finish.CLOTH, Color(0.36, 0.05, 0.07), false)
		_put_mask(figure, &"gas")
		_put_hat(figure, Hat.STOKER, Color(0.12, 0.13, 0.2), -5.0)
		for row in 4:
			for side: float in [-1.0, 1.0]:
				figure.sphere(0.014, BRASS, Vector3(side * 0.075, 1.2 - row * 0.055, 0.152), Vector3(1, 1, 0.6), Vector3.ZERO, Finish.METAL, 8)
		for side: float in [-1.0, 1.0]:
			figure.box(Vector3(0.1, 0.016, 0.085), BRASS, Vector3(side * 0.175, 1.465, 0.04), Vector3(0, 0, side * -14), Finish.METAL)
		figure.box(Vector3(0.012, 0.5, 0.012), BRASS, Vector3(0, 1.16, 0.168), Vector3(0, 0, 42), Finish.METAL)
		figure.box(Vector3(0.17, 0.13, 0.07), Color(0.34, 0.2, 0.12), Vector3(-0.2, 0.9, 0.1), Vector3(0, -30, 0), Finish.LEATHER)
		return figure)


## Die Ratte steht hinter der Bar und findet Knöpfe.
static func rat() -> ArrayMesh:
	return _once("rat", func() -> TinMesh:
		var figure := _person(Color(0.27, 0.19, 0.14), Finish.LEATHER, Color(0.38, 0.1, 0.09), false, Vector3(0.27, 1.06, 0.3))
		_put_mask(figure, &"rat")
		_put_hat(figure, Hat.CAP, Color(0.24, 0.17, 0.14), 4.0)
		return figure)


static func guest(type: StringName, sitting := false) -> ArrayMesh:
	return _once("%s %s" % [type, sitting], func() -> TinMesh:
		var hand := Vector3(0.18, 1.12, 0.42) if sitting else Vector3(0.24, 0.98, 0.16)
		var figure: TinMesh
		match type:
			&"pig":
				figure = _person(Color(0.31, 0.12, 0.13), Finish.VELVET, Color(0.66, 0.55, 0.36), sitting, hand)
				_put_hat(figure, Hat.FELT, FELT, 8.0, sitting)
			&"goat":
				figure = _person(Color(0.46, 0.37, 0.27), Finish.CLOTH, Color(0.2, 0.15, 0.13), sitting, hand)
			&"fox":
				figure = _person(Color(0.36, 0.21, 0.12), Finish.LEATHER, Color(0.12, 0.25, 0.18), sitting, hand)
				_put_hat(figure, Hat.FELT, Color(0.13, 0.17, 0.13), -9.0, sitting)
			&"owl":
				figure = _person(Color(0.18, 0.2, 0.29), Finish.CLOTH, Color(0.38, 0.1, 0.09), sitting, hand)
			_:
				figure = _person(Color(0.13, 0.13, 0.15), Finish.CLOTH, Color(0.42, 0.38, 0.33), sitting, hand)
				_put_hat(figure, Hat.FELT, Color(0.09, 0.09, 0.1), -4.0, sitting)
		_put_mask(figure, type, sitting)
		return figure)


static func _once(name: String, make: Callable) -> ArrayMesh:
	if not _ready_made.has(name):
		_ready_made[name] = (make.call() as TinMesh).mesh()
	return _ready_made[name]


const SITTING_DROP := 0.15
const HEAD := Vector3(0, 1.66, 0.07)


## Hose, Mantel, Schal, Arme und Kopf. hand = rechte Hand, die linke gespiegelt.
static func _person(coat: Color, cloth: Finish, scarf: Color, sitting: bool, hand := Vector3(0.24, 0.98, 0.16)) -> TinMesh:
	var figure := TinMesh.new()
	var trousers := Color(0.17, 0.14, 0.14)
	var drop := Vector3(0, -SITTING_DROP if sitting else 0.0, 0)
	for side: float in [-1.0, 1.0]:
		if sitting:
			figure.tube([[Vector3(side * 0.11, 0.8, 0), 0.1, 0.1], [Vector3(side * 0.13, 0.8, 0.25), 0.09, 0.09], [Vector3(side * 0.13, 0.76, 0.42), 0.075, 0.075], [Vector3(side * 0.13, 0.55, 0.44), 0.065, 0.065], [Vector3(side * 0.13, 0.32, 0.38), 0.06, 0.06]], trousers, Finish.CLOTH, 0, 0, Vector3.ZERO, Vector3.ZERO, 10)
			figure.sphere(0.5, LEATHER, Vector3(side * 0.13, 0.28, 0.43), Vector3(0.11, 0.09, 0.28), Vector3.ZERO, Finish.LEATHER, 10)
		else:
			figure.tube([[Vector3(side * 0.11, 0.06, 0.02 + side * 0.05), 0.075, 0.085], [Vector3(side * 0.11, 0.45, 0.02), 0.075, 0.08], [Vector3(side * 0.1, 0.9, 0), 0.1, 0.11]], trousers, Finish.CLOTH, 0, 0, Vector3.ZERO, Vector3.ZERO, 10)
			figure.sphere(0.5, LEATHER, Vector3(side * 0.115, 0.045, 0.07 + side * 0.05), Vector3(0.11, 0.1, 0.3), Vector3(0, side * 9, 0), Finish.LEATHER, 10)
	figure.tube([
		[Vector3(0, 0.62 if sitting else 0.38, -0.02), 0.255, 0.215], [Vector3(0, 0.8, 0) + drop, 0.205, 0.165], [Vector3(0, 1.03, 0) + drop, 0.165, 0.122],
		[Vector3(0, 1.25, 0.03) + drop, 0.185, 0.13], [Vector3(0, 1.39, 0.048) + drop, 0.205, 0.118], [Vector3(0, 1.455, 0.06) + drop, 0.16, 0.1], [Vector3(0, 1.5, 0.06) + drop, 0.08, 0.08],
	], coat, cloth, 0.12, 0.11, Vector3.ZERO, Vector3.ZERO, 28)
	figure.tube([[Vector3(0, 1.0, 0) + drop, 0.186, 0.146], [Vector3(0, 1.05, 0) + drop, 0.184, 0.145]], LEATHER, Finish.LEATHER)
	figure.box(Vector3(0.055, 0.06, 0.02), BRASS, Vector3(0.01, 1.025, 0.146) + drop, Vector3.ZERO, Finish.METAL)
	figure.tube([[Vector3(0, 1.45, 0.065) + drop, 0.115, 0.115], [Vector3(0, 1.49, 0.07) + drop, 0.125, 0.125], [Vector3(0, 1.53, 0.06) + drop, 0.1, 0.105]], scarf, Finish.CLOTH, 0.0, 0.1)
	for side: float in [-1.0, 1.0]:
		figure.plate([Vector2(side * 0.012, -0.2), Vector2(side * 0.115, -0.02), Vector2(side * 0.085, 0), Vector2(side * 0.1, 0.05), Vector2(side * 0.05, 0.075)],
			0.014, coat.lightened(0.07), Vector3(0, 1.37, 0.18) + drop, Vector3(-5, side * 12, 0), cloth)
		_add_arm(figure, side, hand * Vector3(side, 1, 1), coat, cloth, drop)
	for i in 3:
		figure.sphere(0.013, BRASS, Vector3(0.035, 1.17 - i * 0.1 - (0.05 if i == 2 else 0.0), 0.162) + drop, Vector3(1, 1, 0.6), Vector3.ZERO, Finish.METAL, 8)
	# Kopf im Schatten hinter der Maske
	figure.tube([[Vector3(0, -0.13, -0.03), 0.04, 0.045], [Vector3(0, -0.1, -0.035), 0.058, 0.075], [Vector3(0, -0.03, -0.045), 0.074, 0.094], [Vector3(0, 0.05, -0.055), 0.078, 0.1], [Vector3(0, 0.12, -0.06), 0.05, 0.06], [Vector3(0, 0.135, -0.06), 0.002, 0.002]],
		Color(0.2, 0.15, 0.13), Finish.LEATHER, 0, 0, HEAD + drop, Vector3.ZERO, 14)
	return figure


static func _add_arm(figure: TinMesh, side: float, hand: Vector3, coat: Color, cloth: Finish, drop: Vector3) -> void:
	var shoulder := Vector3(side * 0.175, 1.4, 0.048) + drop
	var elbow := (shoulder + hand) / 2.0 + Vector3(side * 0.045, -0.05, -0.075)
	var cuff := hand.lerp(elbow, 0.2)
	figure.sphere(0.066, coat, shoulder + Vector3(side * 0.006, -0.018, 0), Vector3.ONE, Vector3.ZERO, cloth, 12)
	figure.tube([[shoulder + Vector3(side * 0.01, -0.02, 0), 0.067, 0.067], [shoulder.lerp(elbow, 0.55), 0.059, 0.059], [elbow, 0.058, 0.058], [elbow.lerp(cuff, 0.5), 0.052, 0.052], [cuff, 0.058, 0.058]], coat, cloth, 0.0, 0.12, Vector3.ZERO, Vector3.ZERO, 12)
	var way := (hand - elbow).normalized()
	figure.tube([[hand - way * 0.05, 0.03, 0.03], [hand, 0.037, 0.03], [hand + way * 0.05, 0.036, 0.026], [hand + way * 0.085, 0.026, 0.02], [hand + way * 0.1, 0.004, 0.004]], LEATHER, Finish.LEATHER, 0, 0, Vector3.ZERO, Vector3.ZERO, 10)
	figure.tube([[hand + Vector3(side * -0.02, 0, 0.012), 0.013, 0.013], [hand + way * 0.05 + Vector3(side * -0.04, 0, 0.012), 0.011, 0.011], [hand + way * 0.07 + Vector3(side * -0.036, 0, 0.012), 0.003, 0.003]], LEATHER, Finish.LEATHER, 0, 0, Vector3.ZERO, Vector3.ZERO, 8)


static func _put_hat(figure: TinMesh, kind: Hat, color: Color, tilt: float, sitting := false) -> void:
	var hat := TinMesh.new()
	match kind:
		Hat.STOKER:
			hat.tube([[Vector3(0, -0.01, 0), 0.112, 0.128], [Vector3(0, 0.05, 0), 0.115, 0.13], [Vector3(0, 0.1, 0), 0.15, 0.165], [Vector3(0, 0.125, -0.01), 0.14, 0.15], [Vector3(0, 0.13, -0.01), 0.002, 0.002]], color, Finish.CLOTH, 0.0, 0.03)
			hat.tube([[Vector3(0, 0, 0), 0.118, 0.134], [Vector3(0, 0.03, 0), 0.12, 0.136]], Color(0.42, 0.05, 0.07), Finish.VELVET)
			hat.sphere(0.5, SOOT, Vector3(0, -0.012, 0.125), Vector3(0.21, 0.02, 0.15), Vector3(16, 0, 0), Finish.LACQUER, 14)
			hat.cylinder(0.03, 0.03, 0.014, BRASS, Vector3(0, 0.068, 0.145), Vector3(76, 0, 0), Finish.METAL, 12)
		Hat.CAP:
			hat.sphere(0.5, color, Vector3(0, 0.03, 0.01), Vector3(0.25, 0.12, 0.28), Vector3.ZERO, Finish.CLOTH, 16)
			hat.sphere(0.5, color, Vector3(0, 0, 0.13), Vector3(0.18, 0.025, 0.14), Vector3(10, 0, 0), Finish.CLOTH, 12)
		Hat.FELT:
			hat.tube([[Vector3(0, -0.012, 0), 0.165, 0.19], [Vector3(0, 0, 0), 0.16, 0.185], [Vector3(0, 0.004, 0), 0.095, 0.115], [Vector3(0, 0.05, 0), 0.09, 0.11], [Vector3(0, 0.12, 0), 0.075, 0.1], [Vector3(0, 0.125, 0), 0.03, 0.07], [Vector3(0, 0.105, 0), 0.002, 0.03]], color, Finish.CLOTH, 0.03, 0.03)
			hat.tube([[Vector3(0, 0.008, 0), 0.099, 0.119], [Vector3(0, 0.04, 0), 0.096, 0.116]], Color(0.33, 0.08, 0.08), Finish.VELVET)
	figure.merge(hat, HEAD + Vector3(0, 0.088 - (SITTING_DROP if sitting else 0.0), -0.09), Vector3(-7, 0, tilt))


static func _put_mask(figure: TinMesh, kind: StringName, sitting := false) -> void:
	var mask := TinMesh.new().with_rust(0.5)
	mask.cylinder(0.088, 0.088, 0.03, DARK, Vector3(0, 0.03, -0.1), Vector3.ZERO, Finish.LEATHER)
	match kind:
		&"gas":
			mask.prop(preload("res://app/props/old_gas_mask.res"), Vector3(0, -0.005, 0.005), Vector3.ZERO, 1.1)
			for side: float in [-1.0, 1.0]:
				mask.sphere(0.012, EMBER, Vector3(side * 0.045, 0.028, 0.112), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 8)
		&"rat":
			var fur := Color(0.5, 0.4, 0.34)
			mask.shell([[-0.1, 0.06, 0.075], [-0.03, 0.095, 0.11], [0.05, 0.1, 0.112], [0.11, 0.08, 0.08]], fur, Finish.LACQUER)
			mask.tube([[Vector3(0, -0.03, 0.06), 0.07, 0.062], [Vector3(0, -0.045, 0.14), 0.045, 0.04], [Vector3(0, -0.06, 0.205), 0.022, 0.02], [Vector3(0, -0.06, 0.215), 0.002, 0.002]], fur, Finish.LACQUER)
			mask.sphere(0.013, SOOT, Vector3(0, -0.056, 0.215), Vector3.ONE, Vector3.ZERO, Finish.PLAIN, 8)
			for side: float in [-1.0, 1.0]:
				mask.cylinder(0.05, 0.05, 0.012, DARK, Vector3(side * 0.1, 0.09, 0.03), Vector3(80, side * 25, 0))
				for i in 3:
					mask.cylinder(0.002, 0.002, 0.12, PALE, Vector3(side * 0.07, -0.055 + i * 0.012, 0.175), Vector3(0, side * 20, 90 + (i - 1) * 12), Finish.METAL, 4)
			mask.box(Vector3(0.024, 0.03, 0.008), PALE, Vector3(0, -0.092, 0.195))
			_put_eyes(mask, 0.045, 0.035, 0.1, 0.02, EMBER, DARK)
		&"pig":
			var hide := Color(0.72, 0.33, 0.27)
			mask.shell([[-0.12, 0.075, 0.085], [-0.05, 0.11, 0.115], [0.04, 0.112, 0.118], [0.12, 0.085, 0.08]], hide, Finish.LACQUER)
			mask.cylinder(0.05, 0.045, 0.08, hide.lightened(0.12), Vector3(0, -0.035, 0.135), Vector3(86, 0, 0))
			for side: float in [-1.0, 1.0]:
				mask.cylinder(0.011, 0.011, 0.02, SOOT, Vector3(side * 0.018, -0.032, 0.17), Vector3(86, 0, 0), Finish.PLAIN, 10)
				mask.plate([Vector2(-0.035, 0), Vector2(0.035, 0), Vector2(side * 0.03, 0.075)], 0.012, DARK, Vector3(side * 0.075, 0.085, 0.07), Vector3(20, side * 20, side * -18))
			_put_eyes(mask, 0.046, 0.04, 0.103, 0.02, EMBER, DARK)
		&"fox":
			var fur := Color(0.8, 0.38, 0.14)
			mask.shell([[-0.11, 0.055, 0.07], [-0.03, 0.1, 0.11], [0.05, 0.105, 0.112], [0.12, 0.08, 0.08]], fur, Finish.LACQUER)
			mask.tube([[Vector3(0, -0.03, 0.06), 0.068, 0.055], [Vector3(0, -0.045, 0.15), 0.036, 0.034], [Vector3(0, -0.062, 0.25), 0.014, 0.014], [Vector3(0, -0.063, 0.258), 0.002, 0.002]], PALE, Finish.LACQUER)
			mask.sphere(0.015, SOOT, Vector3(0, -0.056, 0.255), Vector3.ONE, Vector3.ZERO, Finish.PLAIN, 8)
			for side: float in [-1.0, 1.0]:
				mask.plate([Vector2(-0.045, 0), Vector2(0.045, 0), Vector2(side * 0.02, 0.15)], 0.012, fur, Vector3(side * 0.08, 0.085, 0.045), Vector3(0, side * 25, side * -14))
			_put_eyes(mask, 0.05, 0.035, 0.1, 0.019, EMBER, DARK)
		&"goat":
			mask.shell([[-0.17, 0.045, 0.1], [-0.09, 0.066, 0.135], [0.0, 0.088, 0.118], [0.06, 0.095, 0.105], [0.12, 0.075, 0.08]], PALE, Finish.LACQUER)
			for side: float in [-1.0, 1.0]:
				mask.tube([[Vector3(side * 0.045, 0.1, 0.05), 0.026, 0.026], [Vector3(side * 0.075, 0.2, 0.01), 0.022, 0.022], [Vector3(side * 0.13, 0.27, -0.06), 0.015, 0.015], [Vector3(side * 0.18, 0.27, -0.13), 0.003, 0.003]], DARK, Finish.LACQUER, 0.0, 0.08, Vector3.ZERO, Vector3.ZERO, 10)
				mask.plate([Vector2(0, 0.025), Vector2(side * 0.1, -0.01), Vector2(side * 0.11, -0.05), Vector2(0, -0.025)], 0.012, PALE, Vector3(side * 0.088, 0.055, 0.02), Vector3(0, side * 15, 0))
				mask.sphere(0.006, SOOT, Vector3(side * 0.02, -0.125, 0.124), Vector3.ONE, Vector3.ZERO, Finish.PLAIN, 6)
			mask.tube([[Vector3(0, -0.27, 0.1), 0.004, 0.004], [Vector3(0, -0.16, 0.085), 0.03, 0.022]], Color(0.5, 0.45, 0.4), Finish.CLOTH, 0.0, 0.0, Vector3.ZERO, Vector3.ZERO, 8)
			_put_eyes(mask, 0.055, 0.035, 0.098, 0.019, EMBER, DARK)
		&"owl":
			mask.shell([[-0.12, 0.085, 0.08], [-0.03, 0.125, 0.11], [0.06, 0.125, 0.11], [0.13, 0.09, 0.07]], DARK, Finish.LACQUER)
			mask.tube([[Vector3(0, -0.02, 0.1), 0.022, 0.022], [Vector3(0, -0.045, 0.14), 0.014, 0.018], [Vector3(0, -0.085, 0.135), 0.002, 0.002]], BRASS, Finish.METAL, 0, 0, Vector3.ZERO, Vector3.ZERO, 10)
			for side: float in [-1.0, 1.0]:
				mask.plate([Vector2(-0.03, 0), Vector2(0.03, 0), Vector2(side * 0.05, 0.1)], 0.012, BRASS, Vector3(side * 0.09, 0.09, 0.07), Vector3(0, side * 15, side * -20))
			for i in 9:
				var x := -0.07 + (i % 5) * 0.035 + (0.0175 if i > 4 else 0.0)
				mask.plate([Vector2(-0.018, 0), Vector2(0, -0.035), Vector2(0.018, 0)], 0.008, BRASS, Vector3(x, -0.06 - (i / 5) * 0.025, 0.112 - absf(x) * 0.3))
			_put_eyes(mask, 0.056, 0.02, 0.105, 0.04, Color(1.0, 0.62, 0.15), PALE)
		_:  # Krähe
			mask.shell([[-0.1, 0.07, 0.08], [-0.03, 0.098, 0.112], [0.05, 0.098, 0.112], [0.11, 0.08, 0.08]], Color(0.26, 0.24, 0.25), Finish.LACQUER)
			mask.tube([[Vector3(0, -0.02, 0.07), 0.062, 0.06], [Vector3(0, -0.03, 0.14), 0.045, 0.045], [Vector3(0, -0.055, 0.23), 0.026, 0.028], [Vector3(0, -0.1, 0.31), 0.004, 0.005]], Color(0.55, 0.43, 0.32), Finish.LACQUER)
			_put_eyes(mask, 0.052, 0.045, 0.092, 0.026, EMBER, BRASS)
	figure.merge(mask, HEAD + Vector3(0, -SITTING_DROP if sitting else 0.0, 0), Vector3(4, 0, 2))


static func _put_eyes(mask: TinMesh, x: float, y: float, z: float, size: float, color: Color, rim: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(90, side * 14, 0)
		mask.cylinder(size * 1.35, size * 1.35, 0.022, rim, Vector3(side * x, y, z), turn, Finish.METAL, 14)
		mask.cylinder(size, size, 0.026, SOOT, Vector3(side * x, y, z + 0.001), turn, Finish.PLAIN, 14)
		mask.sphere(size * 0.42, color, Vector3(side * x, y, z + 0.013), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 8)


## Der Geldgeber: ein schweres Sparschwein aus genietetem Blech, mit Monokel.
static func piggy_bank() -> TinMesh:
	var figure := TinMesh.new().with_rust(0.6)
	var hide := Color(0.5, 0.2, 0.17)
	figure.tube([[Vector3(0, 0.62, -0.62), 0.03, 0.03], [Vector3(0, 0.62, -0.56), 0.28, 0.28], [Vector3(0, 0.61, -0.3), 0.46, 0.43], [Vector3(0, 0.6, 0), 0.49, 0.46], [Vector3(0, 0.61, 0.28), 0.44, 0.42], [Vector3(0, 0.63, 0.5), 0.3, 0.3], [Vector3(0, 0.63, 0.55), 0.03, 0.03]], hide, Finish.LACQUER, 0.0, 0.05, Vector3.ZERO, Vector3.ZERO, 24)
	for z: float in [-0.26, 0.2]:
		figure.tube([[Vector3(0, 0.605, z - 0.03), 0.485, 0.455], [Vector3(0, 0.605, z + 0.03), 0.485, 0.455]], BRASS, Finish.METAL, 0, 0, Vector3.ZERO, Vector3.ZERO, 24)
		for i in 12:
			var angle := TAU * i / 12.0
			figure.sphere(0.02, BRASS, Vector3(cos(angle) * 0.485, 0.605 + sin(angle) * 0.455, z), Vector3.ONE, Vector3.ZERO, Finish.METAL, 6)
	figure.cylinder(0.19, 0.16, 0.2, hide.lightened(0.15), Vector3(0, 0.62, 0.6), Vector3(90, 0, 0))
	for side: float in [-1.0, 1.0]:
		figure.cylinder(0.035, 0.035, 0.02, SOOT, Vector3(side * 0.06, 0.63, 0.7), Vector3(90, 0, 0), Finish.PLAIN, 10)
		figure.cylinder(0.075, 0.075, 0.05, BRASS, Vector3(side * 0.18, 0.84, 0.42), Vector3(66, side * 24, 0), Finish.METAL, 16)
		figure.sphere(0.035, EMBER, Vector3(side * 0.187, 0.852, 0.442), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 10)
		figure.plate([Vector2(-0.12, 0), Vector2(0.12, 0), Vector2(side * 0.1, 0.26)], 0.03, DARK, Vector3(side * 0.27, 0.95, 0.2), Vector3(-12, side * 20, side * -20))
		for z: float in [-0.3, 0.3]:
			figure.cylinder(0.1, 0.13, 0.26, DARK, Vector3(side * 0.25, 0.13, z))
	figure.ring(0.085, 0.105, BRASS, Vector3(0.19, 0.845, 0.455), Vector3(66, 24, 0))
	figure.box(Vector3(0.07, 0.03, 0.34), SOOT, Vector3(0, 1.055, 0.0), Vector3.ZERO, Finish.PLAIN)
	figure.box(Vector3(0.15, 0.02, 0.42), BRASS, Vector3(0, 1.05, 0.0), Vector3.ZERO, Finish.METAL)
	return figure


## Aufziehschlüssel, steht auf seinem Dorn. Etwa 0,75 hoch.
static func key() -> TinMesh:
	var figure := TinMesh.new().with_rust(0.35)
	figure.cylinder(0.055, 0.055, 0.42, BRASS, Vector3(0, 0.18, 0), Vector3.ZERO, Finish.METAL)
	figure.cylinder(0.12, 0.12, 0.06, BRASS, Vector3(0, 0.06, 0), Vector3.ZERO, Finish.METAL)
	for side: float in [-1.0, 1.0]:
		figure.ring(0.12, 0.24, BRASS, Vector3(side * 0.22, 0.52, 0), Vector3(90, 0, 0))
	return figure
