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
enum Drink { FLASK, CUP, OIL_CAN, GLASS }
enum Extra { NONE, PAPER, CARDS, SNACK, BOTTLE, WRENCH }  ## was jemand immer bei sich hat; Essen und Karten kann jeder Gast kaufen
enum Smoke { CIGARETTE, HOLDER, PIPE, CLOTH }

## Gelenke. Links und rechts aus Sicht der Kamera, wenn die Figur sie ansieht.
enum Bone {
	HIPS, CHEST, HEAD, EYES, EAR_L, EAR_R, HAT, ARM_L, ARM_R, FORE_L, FORE_R, HAND_L, HAND_R,
	LEG_L, LEG_R, SHIN_L, SHIN_R, FOOT_L, FOOT_R, SKIRT_L, SKIRT_R, SMOKE, DRINK, COIN, EXTRA, SNACK, CARDS,
}

const HEAD := Vector3(0, 1.66, 0.07)
const HEAD_TILT := Vector3(4, 0, 2)
const HAT_AT := Vector3(0, 1.748, -0.02)
## Gelenke in Ruhe, rechte Seite; links gespiegelt. Was hier fehlt, hängt vom Tier ab.
const RESTS: Dictionary[Bone, Vector3] = {
	Bone.HIPS: Vector3(0, 0.9, 0), Bone.CHEST: Vector3(0, 1.1, 0.01), Bone.HEAD: Vector3(0, 1.52, 0.045), Bone.HAT: HAT_AT,
	Bone.ARM_R: Vector3(0.18, 1.39, 0.045), Bone.FORE_R: Vector3(0.262, 1.115, 0.018), Bone.HAND_R: Vector3(0.292, 0.88, 0.115),
	Bone.LEG_R: Vector3(0.1, 0.88, 0), Bone.SKIRT_R: Vector3(0.1, 0.88, 0), Bone.SHIN_R: Vector3(0.11, 0.48, 0.035), Bone.FOOT_R: Vector3(0.115, 0.09, 0),
}

## Fertige Körper, damit beim Einsteigen nichts neu gebaut wird.
static var _ready_made: Dictionary[StringName, Body] = {}


## Alles, was sich Figuren einer Sorte teilen.
class Body:
	extends RefCounted
	var mesh: ArrayMesh
	var skin := Skin.new()
	var rests := PackedVector3Array()
	var mouth := Vector3(0, -0.08, 0.2)  ## im Kopf, hier landen Zigarette und Glas
	var vents: Array[Vector3] = []  ## im Kopf, hier kommt Rauch heraus
	var frames := {}  ## Gelenkrahmen in Ruhe, siehe Figure._limb


## Baut eine Figur aus Teilen und merkt sich, an welchen Gelenken sie hängen.
class Rig:
	extends RefCounted
	var tin := TinMesh.new()
	var body := Body.new()
	var _bones := PackedInt32Array()
	var _weights := PackedFloat32Array()

	func _init() -> void:
		body.rests.resize(Bone.size())
		for bone in RESTS:
			body.rests[bone] = RESTS[bone]
			if String(Bone.find_key(bone)).ends_with("_R"):
				body.rests[bone - 1] = RESTS[bone] * Vector3(-1, 1, 1)

	## Alles seit dem letzten Aufruf hängt fest an einem Gelenk.
	func fix(bone: Bone) -> void:
		bend(func(_point: Vector3) -> Dictionary: return {bone: 1.0})

	## Dasselbe weich: rule(Punkt) nennt bis zu vier Gelenke mit Gewicht.
	func bend(rule: Callable) -> void:
		var points := tin.vertices()
		for i in range(_bones.size() / 4, points.size()):
			var shares: Dictionary = rule.call(points[i])
			var bones: Array = shares.keys()
			for k in 4:
				_bones.append(bones[k] if k < bones.size() else 0)
				_weights.append(shares[bones[k]] if k < bones.size() else 0.0)

	func finish() -> Body:
		var plain := tin.mesh()
		var arrays := plain.surface_get_arrays(0)
		arrays[Mesh.ARRAY_BONES] = _bones
		arrays[Mesh.ARRAY_WEIGHTS] = _weights
		# Lage in Ruhe, damit der Stoff nicht über den Körper schwimmt.
		arrays[Mesh.ARRAY_CUSTOM2] = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array().to_float32_array()
		arrays[Mesh.ARRAY_CUSTOM3] = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array().to_float32_array()
		var format := plain.surface_get_format(0) & ~((1 << Mesh.ARRAY_FORMAT_CUSTOM_BASE) - 1)
		format |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
		body.mesh = ArrayMesh.new()
		body.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
		for bone in Bone.size():
			body.skin.add_bind(bone, Transform3D(Basis.IDENTITY, -body.rests[bone]))
		return body


## type: eine Gästesorte, "stoker" für den Spieler, "barkeeper" für die Ratte hinter der Bar oder "badger" für den Aufzieher.
static func body(type: StringName) -> Body:
	if not _ready_made.has(type):
		_ready_made[type] = _build(type)
	return _ready_made[type]


static func _build(type: StringName) -> Body:
	var rig := Rig.new()
	match type:
		&"stoker":  # Schaffnermütze, Gasmaske, zweireihiger Mantel
			_person(rig, Color(0.15, 0.18, 0.27), Finish.CLOTH, Color(0.36, 0.05, 0.07))
			_dress_stoker(rig)
			_put_hat(rig, Hat.STOKER, Color(0.12, 0.13, 0.2), -5.0)
			_put_props(rig, Smoke.CIGARETTE, Drink.OIL_CAN, Extra.PAPER)
		&"barkeeper":
			_person(rig, Color(0.27, 0.19, 0.14), Finish.LEATHER, Color(0.38, 0.1, 0.09))
			_put_hat(rig, Hat.CAP, Color(0.24, 0.17, 0.14), 4.0)
			_put_props(rig, Smoke.CLOTH, Drink.GLASS, Extra.BOTTLE)
		&"badger":  # der Aufzieher: Lederschürze, Schiebermütze, Ölkanne
			_person(rig, Color(0.24, 0.24, 0.2), Finish.LEATHER, Color(0.5, 0.34, 0.12), 1.1)
			_put_hat(rig, Hat.CAP, Color(0.2, 0.19, 0.17), -7.0)
			_put_props(rig, Smoke.PIPE, Drink.OIL_CAN, Extra.WRENCH)
		&"pig":
			_person(rig, Color(0.31, 0.12, 0.13), Finish.VELVET, Color(0.66, 0.55, 0.36), 1.12)
			_put_hat(rig, Hat.FELT, FELT, 8.0)
			_put_props(rig, Smoke.CIGARETTE, Drink.CUP)
		&"goat":
			_person(rig, Color(0.46, 0.37, 0.27), Finish.CLOTH, Color(0.2, 0.15, 0.13))
			_put_props(rig, Smoke.PIPE, Drink.FLASK, Extra.PAPER)
		&"fox":
			_person(rig, Color(0.36, 0.21, 0.12), Finish.LEATHER, Color(0.12, 0.25, 0.18), 0.95)
			_put_hat(rig, Hat.FELT, Color(0.13, 0.17, 0.13), -9.0)
			_put_props(rig, Smoke.HOLDER, Drink.FLASK)
		&"owl":
			_person(rig, Color(0.18, 0.2, 0.29), Finish.CLOTH, Color(0.38, 0.1, 0.09), 1.06)
			_put_props(rig, Smoke.PIPE, Drink.CUP, Extra.PAPER)
		_:
			_person(rig, Color(0.13, 0.13, 0.15), Finish.CLOTH, Color(0.42, 0.38, 0.33))
			_put_hat(rig, Hat.FELT, Color(0.09, 0.09, 0.1), -4.0)
			_put_props(rig, Smoke.CIGARETTE, Drink.FLASK)
	_put_mask(rig, {&"stoker": &"gas", &"barkeeper": &"rat"}.get(type, type))
	return rig.finish()


## Hose, Mantel, Schal, Arme und Kopf. girth = Leibesumfang.
static func _person(rig: Rig, coat: Color, cloth: Finish, scarf: Color, girth := 1.0) -> void:
	var tin := rig.tin
	var trousers := Color(0.17, 0.14, 0.14)
	for right in 2:
		var side := right * 2.0 - 1.0
		var hip := rig.body.rests[Bone.LEG_L + right]
		var knee := rig.body.rests[Bone.SHIN_L + right]
		var ankle := rig.body.rests[Bone.FOOT_L + right]
		tin.tube([[ankle + Vector3(0, -0.01, 0), 0.07, 0.078], [ankle.lerp(knee, 0.55), 0.07, 0.076], [knee + Vector3(0, -0.06, -0.005), 0.072, 0.078], [knee, 0.074, 0.078], [knee + Vector3(0, 0.06, -0.005), 0.07, 0.074], [knee.lerp(hip, 0.35), 0.066, 0.068], [knee.lerp(hip, 0.7), 0.045, 0.045], [hip, 0.03, 0.03]],
			trousers, Finish.CLOTH, 0, 0, Vector3.ZERO, Vector3.ZERO, 10)
		rig.bend(func(p: Vector3) -> Dictionary:
			var upper := smoothstep(-0.07, 0.07, p.y - knee.y)
			return {Bone.LEG_L + right: upper, Bone.SHIN_L + right: 1.0 - upper})
		tin.sphere(0.5, LEATHER, Vector3(side * 0.12, 0.047, 0.06), Vector3(0.115, 0.1, 0.3), Vector3(0, side * 9, 0), Finish.LEATHER, 12)
		tin.cylinder(0.062, 0.066, 0.1, LEATHER, ankle + Vector3(0, 0.0, -0.005), Vector3.ZERO, Finish.LEATHER, 10)
		rig.fix(Bone.FOOT_L + right)
	tin.tube([
		[Vector3(0, 0.38, -0.02), 0.255 * girth, 0.215 * girth], [Vector3(0, 0.6, -0.01), 0.232 * girth, 0.19 * girth], [Vector3(0, 0.8, 0), 0.205 * girth, 0.168 * girth], [Vector3(0, 1.03, 0.0), 0.168 * girth, 0.127 * girth],
		[Vector3(0, 1.25, 0.03), 0.187, 0.132], [Vector3(0, 1.39, 0.048), 0.205, 0.118], [Vector3(0, 1.455, 0.06), 0.16, 0.1], [Vector3(0, 1.5, 0.06), 0.08, 0.08],
	], coat, cloth, 0.12, 0.11, Vector3.ZERO, Vector3.ZERO, 28)
	tin.tube([[Vector3(0, 1.0, 0), 0.188 * girth, 0.15 * girth], [Vector3(0, 1.05, 0), 0.186 * girth, 0.149 * girth]], LEATHER, Finish.LEATHER)
	tin.box(Vector3(0.055, 0.06, 0.02), BRASS, Vector3(0.01, 1.025, 0.15 * girth), Vector3.ZERO, Finish.METAL)
	tin.tube([[Vector3(0, 1.45, 0.065), 0.115, 0.115], [Vector3(0, 1.49, 0.07), 0.125, 0.125], [Vector3(0, 1.53, 0.06), 0.1, 0.105]], scarf, Finish.CLOTH, 0.0, 0.1)
	for side: float in [-1.0, 1.0]:
		tin.plate([Vector2(side * 0.012, -0.2), Vector2(side * 0.115, -0.02), Vector2(side * 0.085, 0), Vector2(side * 0.1, 0.05), Vector2(side * 0.05, 0.075)],
			0.014, coat.lightened(0.07), Vector3(0, 1.37, 0.18), Vector3(-5, side * 12, 0), cloth)
	for i in 3:
		tin.sphere(0.013, BRASS, Vector3(0.035, 1.17 - i * 0.1 - (0.05 if i == 2 else 0.0), 0.165), Vector3(1, 1, 0.6), Vector3.ZERO, Finish.METAL, 8)
	rig.bend(_drape)
	for right in 2:
		_add_arm(rig, right, coat, cloth)
	# Kopf im Schatten hinter der Maske
	tin.tube([[Vector3(0, -0.16, -0.02), 0.045, 0.05], [Vector3(0, -0.1, -0.035), 0.058, 0.075], [Vector3(0, -0.03, -0.045), 0.074, 0.094], [Vector3(0, 0.05, -0.055), 0.078, 0.1], [Vector3(0, 0.12, -0.06), 0.05, 0.06], [Vector3(0, 0.135, -0.06), 0.002, 0.002]],
		Color(0.2, 0.15, 0.13), Finish.LEATHER, 0, 0, HEAD, Vector3.ZERO, 14)
	rig.fix(Bone.HEAD)


## Mantel: oben fest am Brustkorb, unten nehmen ihn vorn die Schenkel mit.
static func _drape(p: Vector3) -> Dictionary:
	if p.y > 0.95:
		var up := smoothstep(0.98, 1.22, p.y)
		return {Bone.CHEST: up, Bone.HIPS: 1.0 - up}
	var pull := smoothstep(0.95, 0.66, p.y) * lerpf(0.3, 0.95, smoothstep(-0.14, 0.1, p.z))
	var right := smoothstep(-0.11, 0.11, p.x)
	return {Bone.HIPS: 1.0 - pull, Bone.SKIRT_L: pull * (1.0 - right), Bone.SKIRT_R: pull * right}


static func _add_arm(rig: Rig, right: int, coat: Color, cloth: Finish) -> void:
	var side := right * 2.0 - 1.0
	var tin := rig.tin
	var shoulder := rig.body.rests[Bone.ARM_L + right]
	var elbow := rig.body.rests[Bone.FORE_L + right]
	var hand := rig.body.rests[Bone.HAND_L + right]
	var cuff := hand.lerp(elbow, 0.2)
	tin.sphere(0.068, coat, shoulder + Vector3(side * 0.002, -0.012, 0), Vector3.ONE, Vector3.ZERO, cloth, 12)
	tin.tube([[shoulder + Vector3(side * 0.01, -0.02, 0), 0.067, 0.067], [shoulder.lerp(elbow, 0.55), 0.059, 0.059], [shoulder.lerp(elbow, 0.85), 0.058, 0.058], [elbow, 0.058, 0.058], [elbow.lerp(cuff, 0.2), 0.056, 0.056], [elbow.lerp(cuff, 0.6), 0.052, 0.052], [cuff, 0.058, 0.058]],
		coat, cloth, 0.0, 0.12, Vector3.ZERO, Vector3.ZERO, 12)
	var along := (hand - shoulder).normalized()
	rig.bend(func(p: Vector3) -> Dictionary:
		var fore := smoothstep(-0.06, 0.06, (p - elbow).dot(along))
		var top := 0.5 * smoothstep(0.03, -0.05, (p - shoulder).dot(along))
		return {Bone.CHEST: top, Bone.ARM_L + right: (1.0 - top) * (1.0 - fore), Bone.FORE_L + right: (1.0 - top) * fore})
	var way := (hand - elbow).normalized()
	tin.tube([[hand - way * 0.05, 0.03, 0.03], [hand, 0.037, 0.03], [hand + way * 0.05, 0.036, 0.026], [hand + way * 0.085, 0.026, 0.02], [hand + way * 0.1, 0.004, 0.004]], LEATHER, Finish.LEATHER, 0, 0, Vector3.ZERO, Vector3.ZERO, 10)
	tin.tube([[hand + Vector3(side * -0.02, 0, 0.012), 0.013, 0.013], [hand + way * 0.05 + Vector3(side * -0.04, 0, 0.012), 0.011, 0.011], [hand + way * 0.07 + Vector3(side * -0.036, 0, 0.012), 0.003, 0.003]], LEATHER, Finish.LEATHER, 0, 0, Vector3.ZERO, Vector3.ZERO, 8)
	rig.fix(Bone.HAND_L + right)


static func _dress_stoker(rig: Rig) -> void:
	var tin := rig.tin
	for row in 4:
		for side: float in [-1.0, 1.0]:
			tin.sphere(0.014, BRASS, Vector3(side * 0.075, 1.2 - row * 0.055, 0.155), Vector3(1, 1, 0.6), Vector3.ZERO, Finish.METAL, 8)
	for side: float in [-1.0, 1.0]:
		tin.box(Vector3(0.1, 0.016, 0.085), BRASS, Vector3(side * 0.16, 1.465, 0.04), Vector3(0, 0, side * -14), Finish.METAL)
	tin.box(Vector3(0.012, 0.5, 0.012), BRASS, Vector3(0, 1.16, 0.17), Vector3(0, 0, 42), Finish.METAL)
	rig.bend(_drape)
	tin.box(Vector3(0.17, 0.13, 0.07), Color(0.34, 0.2, 0.12), Vector3(-0.2, 0.9, 0.1), Vector3(0, -30, 0), Finish.LEATHER)
	rig.fix(Bone.HIPS)


## Was die Figur aus der Tasche zieht. Ursprung ist, wo die Hand zugreift; gezeigt wird es
## nur, solange sie es hält.
static func _put_props(rig: Rig, smoke: Smoke, drink: Drink, extra := Extra.NONE) -> void:
	var tin := rig.tin
	match smoke:
		Smoke.CIGARETTE:
			tin.cylinder(0.009, 0.009, 0.11, Color(0.85, 0.8, 0.7), Vector3(0, 0, 0.015), Vector3(90, 0, 0), Finish.PLAIN, 8)
			tin.cylinder(0.0095, 0.0095, 0.03, Color(0.6, 0.34, 0.16), Vector3(0, 0, -0.042), Vector3(90, 0, 0), Finish.PLAIN, 8)
			tin.sphere(0.0105, EMBER, Vector3(0, 0, 0.072), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 8)
		Smoke.HOLDER:
			tin.cylinder(0.006, 0.01, 0.2, SOOT, Vector3(0, 0, 0.045), Vector3(90, 0, 0), Finish.PLAIN, 8)
			tin.cylinder(0.009, 0.009, 0.07, Color(0.85, 0.8, 0.7), Vector3(0, 0, 0.175), Vector3(90, 0, 0), Finish.PLAIN, 8)
			tin.cylinder(0.0115, 0.0115, 0.02, BRASS, Vector3(0, 0, 0.14), Vector3(90, 0, 0), Finish.METAL, 8)
			tin.sphere(0.0105, EMBER, Vector3(0, 0, 0.212), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 8)
		Smoke.PIPE:
			tin.tube([[Vector3(0, 0.012, -0.06), 0.006, 0.005], [Vector3(0, 0, 0.02), 0.008, 0.008], [Vector3(0, -0.03, 0.085), 0.012, 0.012]], SOOT, Finish.PLAIN, 0, 0, Vector3.ZERO, Vector3.ZERO, 8)
			tin.cylinder(0.02, 0.028, 0.07, Color(0.36, 0.17, 0.09), Vector3(0, 0, 0.1), Vector3(8, 0, 0), Finish.WOOD, 12)
			tin.cylinder(0.02, 0.02, 0.006, EMBER, Vector3(0, 0.034, 0.105), Vector3(8, 0, 0), Finish.GLOW, 10)
		Smoke.CLOTH:
			tin.tube([[Vector3(0, -0.13, 0.02), 0.075, 0.02], [Vector3(0.01, -0.05, 0.01), 0.055, 0.03], [Vector3(0, 0.02, 0), 0.03, 0.03], [Vector3(0, 0.045, 0), 0.003, 0.003]], Color(0.4, 0.34, 0.27), Finish.CLOTH, 0.3, 0.15, Vector3.ZERO, Vector3.ZERO, 14)
	rig.fix(Bone.SMOKE)
	match drink:
		Drink.FLASK:
			tin.tube([[Vector3(0, -0.076, 0), 0.001, 0.001], [Vector3(0, -0.075, 0), 0.05, 0.02], [Vector3(0, -0.07, 0), 0.054, 0.024], [Vector3(0, 0.05, 0), 0.054, 0.024], [Vector3(0, 0.068, 0), 0.02, 0.016], [Vector3(0, 0.105, 0), 0.015, 0.015], [Vector3(0, 0.107, 0), 0.001, 0.001]], Color(0.62, 0.58, 0.52), Finish.METAL, 0, 0, Vector3.ZERO, Vector3.ZERO, 14)
		Drink.CUP:
			tin.tube([[Vector3(0, -0.061, 0), 0.001, 0.001], [Vector3(0, -0.06, 0), 0.04, 0.04], [Vector3(0, -0.055, 0), 0.044, 0.044], [Vector3(0, 0.055, 0), 0.05, 0.05], [Vector3(0, 0.055, 0), 0.043, 0.043], [Vector3(0, 0.03, 0), 0.04, 0.04], [Vector3(0, 0.03, 0), 0.001, 0.001]], Color(0.6, 0.55, 0.48), Finish.METAL, 0, 0, Vector3.ZERO, Vector3.ZERO, 14)
			tin.ring(0.022, 0.034, Color(0.6, 0.55, 0.48), Vector3(0.062, 0, 0), Vector3(90, 0, 0), Finish.METAL, 10)
		Drink.GLASS:
			tin.tube([[Vector3(0, -0.071, 0), 0.001, 0.001], [Vector3(0, -0.07, 0), 0.034, 0.034], [Vector3(0, 0.07, 0), 0.044, 0.044], [Vector3(0, 0.07, 0), 0.037, 0.037], [Vector3(0, -0.04, 0), 0.028, 0.028], [Vector3(0, -0.04, 0), 0.001, 0.001]], Color(0.42, 0.45, 0.42), Finish.METAL, 0, 0, Vector3.ZERO, Vector3.ZERO, 14)
		Drink.OIL_CAN:
			tin.tube([[Vector3(0, -0.071, 0), 0.001, 0.001], [Vector3(0, -0.07, 0), 0.05, 0.05], [Vector3(0, -0.065, 0), 0.055, 0.055], [Vector3(0, 0.0, 0), 0.054, 0.054], [Vector3(0, 0.045, 0), 0.018, 0.018], [Vector3(0, 0.06, 0), 0.01, 0.01], [Vector3(0, 0.17, 0.0), 0.004, 0.004], [Vector3(0, 0.171, 0), 0.001, 0.001]], BRASS, Finish.METAL, 0, 0, Vector3.ZERO, Vector3.ZERO, 14)
	rig.fix(Bone.DRINK)
	tin.cylinder(0.024, 0.024, 0.008, BRASS, Vector3.ZERO, Vector3(90, 0, 0), Finish.METAL, 12)
	rig.fix(Bone.COIN)
	_put_extra(tin, extra)
	rig.fix(Bone.EXTRA)
	_put_extra(tin, Extra.SNACK)
	rig.fix(Bone.SNACK)
	_put_extra(tin, Extra.CARDS)
	rig.fix(Bone.CARDS)


static func _put_extra(tin: TinMesh, extra: Extra) -> void:
	match extra:
		Extra.PAPER:  # der Nachtkurier, halb aufgeschlagen; Ursprung ist die Mitte der Unterkante
			var page := Color(0.6, 0.54, 0.42)
			var ink := Color(0.13, 0.11, 0.1)
			for side: float in [-1.0, 1.0]:
				var turn := Vector3(0, side * 16, side * -1.5)
				var way := Basis.from_euler(turn * (PI / 180.0))
				var middle := way * Vector3(side * 0.095, 0.13, 0)
				tin.box(Vector3(0.19, 0.27, 0.004), page.darkened(0.06 if side > 0.0 else 0.0), middle, turn, Finish.PLAIN)
				for face: float in [-1.0, 1.0]:
					var out := way * Vector3(0, 0, face * 0.003)
					tin.box(Vector3(0.15, 0.024, 0.002), ink, middle + out + way * Vector3(0, 0.098, 0), turn, Finish.PLAIN)
					for i in 6:
						tin.box(Vector3(0.068, 0.007, 0.002), ink.lightened(0.25), middle + out + way * Vector3(-0.041, 0.06 - i * 0.028, 0), turn, Finish.PLAIN)
						if i > 2:
							tin.box(Vector3(0.068, 0.007, 0.002), ink.lightened(0.25), middle + out + way * Vector3(0.041, 0.06 - i * 0.028, 0), turn, Finish.PLAIN)
					tin.box(Vector3(0.068, 0.07, 0.002), ink.lightened(0.15), middle + out + way * Vector3(0.041, 0.035, 0), turn, Finish.PLAIN)
		Extra.CARDS:  # aufgefächert, Ursprung unten
			for i in 5:
				var turn := Vector3(-6, 0, (2 - i) * 13.0)
				var way := Basis.from_euler(turn * (PI / 180.0))
				tin.box(Vector3(0.05, 0.08, 0.003), Color(0.68, 0.62, 0.5), way * Vector3(0, 0.055, 0) + Vector3(0, 0, i * 0.003), turn, Finish.PLAIN)
				tin.box(Vector3(0.036, 0.064, 0.002), Color(0.42, 0.09, 0.07), way * Vector3(0, 0.055, 0) + Vector3(0, 0, i * 0.003 + 0.002), turn, Finish.PLAIN)
		Extra.SNACK:  # belegtes Brot
			tin.sphere(0.055, Color(0.5, 0.31, 0.15), Vector3(0, 0.014, 0), Vector3(1.0, 0.5, 1.2), Vector3.ZERO, Finish.CLOTH, 14)
			tin.sphere(0.052, Color(0.42, 0.25, 0.12), Vector3(0, -0.018, 0), Vector3(1.0, 0.35, 1.2), Vector3.ZERO, Finish.CLOTH, 14)
			tin.cylinder(0.056, 0.056, 0.012, Color(0.5, 0.16, 0.12), Vector3(0, -0.003, 0), Vector3(3, 0, 2), Finish.PLAIN, 14)
		Extra.BOTTLE:
			tin.tube([[Vector3(0, -0.121, 0), 0.001, 0.001], [Vector3(0, -0.12, 0), 0.04, 0.04], [Vector3(0, 0.06, 0), 0.042, 0.042], [Vector3(0, 0.11, 0), 0.016, 0.016], [Vector3(0, 0.18, 0), 0.015, 0.015], [Vector3(0, 0.181, 0), 0.001, 0.001]], Color(0.16, 0.24, 0.15), Finish.LACQUER, 0, 0, Vector3.ZERO, Vector3.ZERO, 12)
			tin.cylinder(0.043, 0.043, 0.07, Color(0.6, 0.52, 0.38), Vector3(0, -0.03, 0), Vector3.ZERO, Finish.PLAIN, 12)
		Extra.WRENCH:
			tin.box(Vector3(0.03, 0.26, 0.014), IRON.lightened(0.25), Vector3(0, 0.06, 0), Vector3.ZERO, Finish.METAL)
			tin.ring(0.022, 0.044, IRON.lightened(0.25), Vector3(0, 0.21, 0), Vector3(90, 0, 0), Finish.METAL, 12)


static func _put_hat(rig: Rig, kind: Hat, color: Color, tilt: float) -> void:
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
	rig.tin.merge(hat, HAT_AT, Vector3(-7, 0, tilt))
	rig.fix(Bone.HAT)


static func _put_mask(rig: Rig, kind: StringName) -> void:
	var mask := TinMesh.new().with_rust(0.5)
	var eyes := TinMesh.new()
	var ears: Array[TinMesh] = [TinMesh.new().with_rust(0.5), TinMesh.new().with_rust(0.5)]
	var eye := Vector3(0, 0.035, 0.1)
	var ear := Vector3(0.08, 0.09, 0.05)
	var body := rig.body
	mask.cylinder(0.088, 0.088, 0.03, DARK, Vector3(0, 0.03, -0.1), Vector3.ZERO, Finish.LEATHER)
	match kind:
		&"gas":
			body.mouth = Vector3(0, -0.12, 0.135)
			body.vents = [Vector3(-0.07, -0.08, 0.1), Vector3(0.07, -0.08, 0.1)]
			eye = Vector3(0, 0.014, 0.11)
			mask.prop(preload("res://app/props/old_gas_mask.res"), Vector3(0, -0.005, 0.005), Vector3.ZERO, 1.1)
			for side: float in [-1.0, 1.0]:
				eyes.sphere(0.012, EMBER, Vector3(side * 0.045, 0.014, 0.113), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 8)
		&"rat":
			body.mouth = Vector3(0, -0.075, 0.2)
			body.vents = [body.mouth]
			ear = Vector3(0.075, 0.07, 0.02)
			var fur := Color(0.5, 0.4, 0.34)
			mask.shell([[-0.1, 0.06, 0.075], [-0.03, 0.095, 0.11], [0.05, 0.1, 0.112], [0.11, 0.08, 0.08]], fur, Finish.LACQUER)
			mask.tube([[Vector3(0, -0.03, 0.06), 0.07, 0.062], [Vector3(0, -0.045, 0.14), 0.045, 0.04], [Vector3(0, -0.06, 0.205), 0.022, 0.02], [Vector3(0, -0.06, 0.215), 0.002, 0.002]], fur, Finish.LACQUER)
			mask.sphere(0.013, SOOT, Vector3(0, -0.056, 0.215), Vector3.ONE, Vector3.ZERO, Finish.PLAIN, 8)
			for side: float in [-1.0, 1.0]:
				ears[int(side > 0.0)].cylinder(0.05, 0.05, 0.012, DARK, Vector3(side * 0.1, 0.09, 0.03), Vector3(80, side * 25, 0))
				for i in 3:
					mask.cylinder(0.002, 0.002, 0.12, PALE, Vector3(side * 0.07, -0.055 + i * 0.012, 0.175), Vector3(0, side * 20, 90 + (i - 1) * 12), Finish.METAL, 4)
			mask.box(Vector3(0.024, 0.03, 0.008), PALE, Vector3(0, -0.092, 0.195))
			eye = _put_eyes(mask, eyes, 0.045, 0.035, 0.1, 0.02, EMBER, DARK)
		&"badger":  # breite Schnauze, zwei dunkle Streifen durch die Augen
			body.mouth = Vector3(0, -0.085, 0.205)
			body.vents = [Vector3(-0.015, -0.045, 0.23), Vector3(0.015, -0.045, 0.23)]
			ear = Vector3(0.095, 0.075, 0.0)
			var chalk := Color(0.8, 0.74, 0.64)
			var stripe := Color(0.1, 0.09, 0.09)
			mask.shell([[-0.12, 0.072, 0.082], [-0.05, 0.108, 0.115], [0.04, 0.112, 0.116], [0.12, 0.084, 0.08]], chalk, Finish.LACQUER)
			mask.tube([[Vector3(0, -0.03, 0.07), 0.074, 0.062], [Vector3(0, -0.045, 0.15), 0.05, 0.043], [Vector3(0, -0.055, 0.22), 0.032, 0.026], [Vector3(0, -0.055, 0.228), 0.002, 0.002]], chalk, Finish.LACQUER)
			mask.sphere(0.022, SOOT, Vector3(0, -0.044, 0.222), Vector3(1.2, 0.8, 0.8), Vector3.ZERO, Finish.PLAIN, 10)
			for side: float in [-1.0, 1.0]:
				mask.tube([[Vector3(side * 0.03, -0.028, 0.185), 0.008, 0.012], [Vector3(side * 0.043, 0.005, 0.118), 0.02, 0.016], [Vector3(side * 0.052, 0.04, 0.102), 0.027, 0.016], [Vector3(side * 0.058, 0.09, 0.074), 0.026, 0.018], [Vector3(side * 0.055, 0.125, 0.03), 0.014, 0.016]], stripe, Finish.LACQUER, 0.0, 0.0, Vector3.ZERO, Vector3.ZERO, 10)
				ears[int(side > 0.0)].cylinder(0.036, 0.036, 0.014, stripe, Vector3(side * 0.103, 0.085, 0.01), Vector3(80, side * 25, 0))
				ears[int(side > 0.0)].cylinder(0.022, 0.022, 0.018, chalk, Vector3(side * 0.104, 0.087, 0.013), Vector3(80, side * 25, 0))
			eye = _put_eyes(mask, eyes, 0.05, 0.036, 0.108, 0.018, EMBER, BRASS)
		&"pig":
			body.mouth = Vector3(0, -0.085, 0.15)
			body.vents = [Vector3(-0.02, -0.03, 0.19), Vector3(0.02, -0.03, 0.19)]
			ear = Vector3(0.075, 0.085, 0.07)
			var hide := Color(0.72, 0.33, 0.27)
			mask.shell([[-0.12, 0.075, 0.085], [-0.05, 0.11, 0.115], [0.04, 0.112, 0.118], [0.12, 0.085, 0.08]], hide, Finish.LACQUER)
			mask.cylinder(0.05, 0.045, 0.08, hide.lightened(0.12), Vector3(0, -0.035, 0.135), Vector3(86, 0, 0))
			for side: float in [-1.0, 1.0]:
				mask.cylinder(0.011, 0.011, 0.02, SOOT, Vector3(side * 0.018, -0.032, 0.17), Vector3(86, 0, 0), Finish.PLAIN, 10)
				ears[int(side > 0.0)].plate([Vector2(-0.035, 0), Vector2(0.035, 0), Vector2(side * 0.03, 0.075)], 0.012, DARK, Vector3(side * 0.075, 0.085, 0.07), Vector3(20, side * 20, side * -18))
			eye = _put_eyes(mask, eyes, 0.046, 0.04, 0.103, 0.02, EMBER, DARK)
		&"fox":
			body.mouth = Vector3(0.012, -0.075, 0.235)
			body.vents = [body.mouth]
			ear = Vector3(0.08, 0.085, 0.045)
			var fur := Color(0.8, 0.38, 0.14)
			mask.shell([[-0.11, 0.055, 0.07], [-0.03, 0.1, 0.11], [0.05, 0.105, 0.112], [0.12, 0.08, 0.08]], fur, Finish.LACQUER)
			mask.tube([[Vector3(0, -0.03, 0.06), 0.068, 0.055], [Vector3(0, -0.045, 0.15), 0.036, 0.034], [Vector3(0, -0.062, 0.25), 0.014, 0.014], [Vector3(0, -0.063, 0.258), 0.002, 0.002]], PALE, Finish.LACQUER)
			mask.sphere(0.015, SOOT, Vector3(0, -0.056, 0.255), Vector3.ONE, Vector3.ZERO, Finish.PLAIN, 8)
			for side: float in [-1.0, 1.0]:
				ears[int(side > 0.0)].plate([Vector2(-0.045, 0), Vector2(0.045, 0), Vector2(side * 0.02, 0.15)], 0.012, fur, Vector3(side * 0.08, 0.085, 0.045), Vector3(0, side * 25, side * -14))
			eye = _put_eyes(mask, eyes, 0.05, 0.035, 0.1, 0.019, EMBER, DARK)
		&"goat":
			body.mouth = Vector3(0.015, -0.15, 0.115)
			body.vents = [Vector3(-0.02, -0.12, 0.14), Vector3(0.02, -0.12, 0.14)]
			ear = Vector3(0.088, 0.055, 0.02)
			mask.shell([[-0.17, 0.045, 0.1], [-0.09, 0.066, 0.135], [0.0, 0.088, 0.118], [0.06, 0.095, 0.105], [0.12, 0.075, 0.08]], PALE, Finish.LACQUER)
			for side: float in [-1.0, 1.0]:
				mask.tube([[Vector3(side * 0.045, 0.1, 0.05), 0.026, 0.026], [Vector3(side * 0.075, 0.2, 0.01), 0.022, 0.022], [Vector3(side * 0.13, 0.27, -0.06), 0.015, 0.015], [Vector3(side * 0.18, 0.27, -0.13), 0.003, 0.003]], DARK, Finish.LACQUER, 0.0, 0.08, Vector3.ZERO, Vector3.ZERO, 10)
				ears[int(side > 0.0)].plate([Vector2(0, 0.025), Vector2(side * 0.1, -0.01), Vector2(side * 0.11, -0.05), Vector2(0, -0.025)], 0.012, PALE, Vector3(side * 0.088, 0.055, 0.02), Vector3(0, side * 15, 0))
				mask.sphere(0.006, SOOT, Vector3(side * 0.02, -0.125, 0.124), Vector3.ONE, Vector3.ZERO, Finish.PLAIN, 6)
			mask.tube([[Vector3(0, -0.27, 0.1), 0.004, 0.004], [Vector3(0, -0.16, 0.085), 0.03, 0.022]], Color(0.5, 0.45, 0.4), Finish.CLOTH, 0.0, 0.0, Vector3.ZERO, Vector3.ZERO, 8)
			eye = _put_eyes(mask, eyes, 0.055, 0.035, 0.098, 0.019, EMBER, DARK)
		&"owl":
			body.mouth = Vector3(0, -0.085, 0.14)
			body.vents = [body.mouth]
			ear = Vector3(0.09, 0.09, 0.07)
			mask.shell([[-0.12, 0.085, 0.08], [-0.03, 0.125, 0.11], [0.06, 0.125, 0.11], [0.13, 0.09, 0.07]], DARK, Finish.LACQUER)
			mask.tube([[Vector3(0, -0.02, 0.1), 0.022, 0.022], [Vector3(0, -0.045, 0.14), 0.014, 0.018], [Vector3(0, -0.085, 0.135), 0.002, 0.002]], BRASS, Finish.METAL, 0, 0, Vector3.ZERO, Vector3.ZERO, 10)
			for side: float in [-1.0, 1.0]:
				ears[int(side > 0.0)].plate([Vector2(-0.03, 0), Vector2(0.03, 0), Vector2(side * 0.05, 0.1)], 0.012, BRASS, Vector3(side * 0.09, 0.09, 0.07), Vector3(0, side * 15, side * -20))
			for i in 9:
				var x := -0.07 + (i % 5) * 0.035 + (0.0175 if i > 4 else 0.0)
				mask.plate([Vector2(-0.018, 0), Vector2(0, -0.035), Vector2(0.018, 0)], 0.008, BRASS, Vector3(x, -0.06 - (i / 5) * 0.025, 0.112 - absf(x) * 0.3))
			eye = _put_eyes(mask, eyes, 0.056, 0.02, 0.105, 0.04, Color(1.0, 0.62, 0.15), PALE)
		_:  # Krähe
			body.mouth = Vector3(0, -0.09, 0.3)
			body.vents = [Vector3(-0.03, -0.035, 0.17), Vector3(0.03, -0.035, 0.17)]
			mask.shell([[-0.1, 0.07, 0.08], [-0.03, 0.098, 0.112], [0.05, 0.098, 0.112], [0.11, 0.08, 0.08]], Color(0.26, 0.24, 0.25), Finish.LACQUER)
			mask.tube([[Vector3(0, -0.02, 0.07), 0.062, 0.06], [Vector3(0, -0.03, 0.14), 0.045, 0.045], [Vector3(0, -0.055, 0.23), 0.026, 0.028], [Vector3(0, -0.1, 0.31), 0.004, 0.005]], Color(0.55, 0.43, 0.32), Finish.LACQUER)
			eye = _put_eyes(mask, eyes, 0.052, 0.045, 0.092, 0.026, EMBER, BRASS)
	var place := Transform3D(Basis.from_euler(HEAD_TILT * (PI / 180.0)), HEAD)
	rig.tin.merge(mask, HEAD, HEAD_TILT)
	# Der Schlauch der Gasmaske hängt unten am Mantel und biegt sich, wenn der Kopf sich dreht.
	rig.bend(func(p: Vector3) -> Dictionary:
		var up := smoothstep(1.33, 1.52, p.y)
		var low := 0.5 * smoothstep(1.02, 0.82, p.y)
		return {Bone.HEAD: up, Bone.CHEST: 1.0 - up - 2.0 * low, Bone.SKIRT_L: low, Bone.SKIRT_R: low})
	body.rests[Bone.EYES] = place * eye
	rig.tin.merge(eyes, HEAD, HEAD_TILT)
	rig.fix(Bone.EYES)
	for right in 2:
		body.rests[Bone.EAR_L + right] = place * (ear * Vector3(right * 2 - 1, 1, 1))
		rig.tin.merge(ears[right], HEAD, HEAD_TILT)
		rig.fix(Bone.EAR_L + right)


static func _put_eyes(mask: TinMesh, eyes: TinMesh, x: float, y: float, z: float, size: float, color: Color, rim: Color) -> Vector3:
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(90, side * 14, 0)
		mask.cylinder(size * 1.35, size * 1.35, 0.022, rim, Vector3(side * x, y, z), turn, Finish.METAL, 14)
		mask.cylinder(size, size, 0.026, SOOT, Vector3(side * x, y, z + 0.001), turn, Finish.PLAIN, 14)
		eyes.sphere(size * 0.42, color, Vector3(side * x, y, z + 0.013), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 8)
	return Vector3(0, y, z)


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
