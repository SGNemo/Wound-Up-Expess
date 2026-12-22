class_name Lounge
extends RefCounted
## Sitztische und Stehtische zwischen den Spielen, Maße in Figurengröße. PLACES nennt jeden Platz,
## die Möbel dazu stehen in TABLES. Wer die Plätze benutzt, entscheidet die Ansicht der Gäste.

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint

enum Kind { SIT = 1, STAND = 2 }

const SIT_TOP := 0.92
const STAND_TOP := 1.14
const SIT_RADIUS := 0.42
const STAND_RADIUS := 0.27
const SIT_AWAY := 0.75  ## vom Hocker zur Tischmitte
const STAND_AWAY := 0.55
const STOOL := preload("res://app/props/metal_stool_01.res")

## Je Gruppe ein Tisch: Art, Waggon (false = vorn) und Mitte. Der Rand zur Kamera bleibt frei.
const TABLES: Array[Dictionary] = [
	{"kind": Kind.SIT, "back": false, "at": Vector3(6.6, 0, -0.85)},
	{"kind": Kind.SIT, "back": false, "at": Vector3(-9.75, 0, -0.85)},
	{"kind": Kind.STAND, "back": false, "at": Vector3(5.6, 0, 2.3)},
	{"kind": Kind.STAND, "back": false, "at": Vector3(-9.3, 0, 2.3)},
	{"kind": Kind.SIT, "back": true, "at": Vector3(7.6, 0, -0.85)},
	{"kind": Kind.SIT, "back": true, "at": Vector3(-8.6, 0, -0.85)},
	{"kind": Kind.STAND, "back": true, "at": Vector3(6.4, 0, 2.3)},
	{"kind": Kind.STAND, "back": true, "at": Vector3(-7.8, 0, 2.3)},
]

## Je Platz: kind, back, place (hier sitzt oder steht man), turn (Grad, 0 = zur Kamera), look
## (Tischmitte), ledge (Abstand und Höhe der Tischkante wie Figure.ledge), group (Nummer in TABLES).
static var PLACES: Array[Dictionary] = _places()


static func _places() -> Array[Dictionary]:
	var places: Array[Dictionary] = []
	for group in TABLES.size():
		var table := TABLES[group]
		var sits: bool = table["kind"] == Kind.SIT
		var away := SIT_AWAY if sits else STAND_AWAY
		var top := Vector3(0, SIT_TOP if sits else STAND_TOP, 0)
		for turn: float in ([90.0, -90.0, 0.0] if sits else [90.0, -90.0]):
			var out := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(turn))
			places.append({
				"kind": table["kind"], "back": table["back"], "group": group, "turn": turn,
				"place": table["at"] - out * away, "look": table["at"] + top,
				"ledge": Vector2(away - (SIT_RADIUS if sits else STAND_RADIUS), top.y),
			})
	return places


## Tische eines Waggons in einer Ausbaustufe: Kabeltrommeln und Fässer, dann Blech, dann Messing.
static func tables(wagon: int, tier: int) -> TinMesh:
	var t := TinMesh.new()
	for group in TABLES.size():
		var table := TABLES[group]
		if int(table["back"]) != wagon:
			continue
		if table["kind"] == Kind.SIT:
			_sit_table(t, table["at"], tier, group)
		else:
			_stand_table(t, table["at"], tier, group)
	return t


static func stools(wagon: int) -> TinMesh:
	var t := TinMesh.new()
	for place in PLACES:
		if int(place["back"]) == wagon and place["kind"] == Kind.SIT:
			t.prop(STOOL, place["place"] + Vector3(0, 0.02, 0), Vector3(0, place["turn"] + 17.0 * place["group"], 0), 0.82)
	return t


static func _sit_table(t: TinMesh, at: Vector3, tier: int, group: int) -> void:
	var r := SIT_RADIUS
	var y := SIT_TOP
	var wood := Color(0.38, 0.27, 0.18)
	match tier:
		0:  # Kabeltrommel
			t.cylinder(r, r, 0.06, wood, at + Vector3(0, y - 0.03, 0), Vector3.ZERO, Finish.WOOD, 24)
			t.cylinder(r * 0.94, r * 0.94, 0.06, wood.darkened(0.25), at + Vector3(0, 0.06, 0), Vector3.ZERO, Finish.WOOD, 24)
			t.barrel(0.2, y - 0.12, wood.darkened(0.35), at + Vector3(0, y / 2.0, 0), Vector3.ZERO, Finish.WOOD, 16)
			t.ring(r - 0.012, r + 0.008, Works.IRON, at + Vector3(0, y - 0.03, 0), Vector3.ZERO, Finish.METAL, 28)
			for i in 6:
				var a := TAU * i / 6.0 + group
				t.sphere(0.02, Works.IRON, at + Vector3(cos(a) * 0.27, y + 0.002, sin(a) * 0.27), Vector3(1, 0.5, 1), Vector3.ZERO, Finish.METAL, 8)
		1:
			_leg(t, at, y, Works.IRON, 0.27, Finish.LACQUER)
			t.cylinder(r, r, 0.045, wood.darkened(0.1), at + Vector3(0, y - 0.024, 0), Vector3.ZERO, Finish.WOOD, 28)
			t.ring(r - 0.015, r + 0.01, Works.STEEL, at + Vector3(0, y - 0.024, 0), Vector3.ZERO, Finish.METAL, 32)
			t.cylinder(r * 0.8, r * 0.8, 0.006, Color(0.1, 0.17, 0.12), at + Vector3(0, y + 0.002, 0), Vector3.ZERO, Finish.CLOTH, 28)
		2:
			_leg(t, at, y, Works.BRASS, 0.3, Finish.METAL)
			t.cylinder(r, r, 0.05, Color(0.27, 0.13, 0.08), at + Vector3(0, y - 0.026, 0), Vector3.ZERO, Finish.WOOD, 32)
			t.ring(r - 0.02, r + 0.016, Works.BRASS, at + Vector3(0, y - 0.02, 0), Vector3.ZERO, Finish.METAL, 36)
			t.cylinder(r * 0.86, r * 0.86, 0.006, Color(0.32, 0.03, 0.05), at + Vector3(0, y + 0.002, 0), Vector3.ZERO, Finish.VELVET, 32)
	_candle(t, at + Vector3(0.05, y + 0.005, -0.05), tier)
	_ashtray(t, at + Vector3(-0.1, y + 0.005, 0.1), tier)


static func _stand_table(t: TinMesh, at: Vector3, tier: int, group: int) -> void:
	var r := STAND_RADIUS
	var y := STAND_TOP
	match tier:
		0:  # Ölfass mit Brett
			var tin: Color = [Works.SCRAP_RED, Works.SCRAP_GREEN, Works.OCHRE, Works.STEEL.darkened(0.35)][group % 4]
			t.with_joint(Joint.RIVETS_SIDES, 0.016).with_rust(0.7)
			t.cylinder(0.225, 0.225, y - 0.08, tin.darkened(0.15), at + Vector3(0, (y - 0.08) / 2.0 + 0.02, 0), Vector3.ZERO, Finish.LACQUER, 20)
			t.with_joint(Joint.NONE)
			for k in 4:
				t.ring(0.215, 0.24, tin.darkened(0.3), at + Vector3(0, 0.05 + k * 0.33, 0), Vector3.ZERO, Finish.LACQUER, 22)
			t.with_rust(0.5)
			t.cylinder(r, r, 0.045, Color(0.36, 0.26, 0.17), at + Vector3(0, y - 0.024, 0), Vector3(0, 20.0 * group, 0), Finish.WOOD, 14)
		1:
			_leg(t, at, y, Works.IRON, 0.22, Finish.LACQUER)
			t.cylinder(r, r, 0.035, Works.STEEL.darkened(0.2), at + Vector3(0, y - 0.018, 0), Vector3.ZERO, Finish.METAL, 26)
			t.ring(r - 0.012, r + 0.012, Works.COPPER, at + Vector3(0, y - 0.018, 0), Vector3.ZERO, Finish.METAL, 28)
		2:
			_leg(t, at, y, Works.BRASS, 0.23, Finish.METAL)
			t.cylinder(r, r, 0.04, Color(0.09, 0.075, 0.07), at + Vector3(0, y - 0.02, 0), Vector3.ZERO, Finish.LACQUER, 28)
			t.ring(r - 0.014, r + 0.014, Works.BRASS, at + Vector3(0, y - 0.02, 0), Vector3.ZERO, Finish.METAL, 32)
			t.ring(0.17, 0.195, Works.BRASS, at + Vector3(0, 0.3, 0), Vector3.ZERO, Finish.METAL, 26)
			for i in 3:
				t.box(Vector3(0.18, 0.018, 0.018), Works.BRASS, at + Vector3(0.09, 0.3, 0).rotated(Vector3.UP, TAU * i / 3.0), Vector3(0, i * 120.0, 0), Finish.METAL)
	_ashtray(t, at + Vector3(0.02, y + 0.005, 0.0), tier)


## Säulenfuß aus Guss.
static func _leg(t: TinMesh, at: Vector3, top: float, color: Color, foot: float, finish: TinMesh.Finish) -> void:
	t.cylinder(foot * 0.55, foot, 0.06, color, at + Vector3(0, 0.055, 0), Vector3.ZERO, finish, 24)
	t.cylinder(0.05, foot * 0.5, 0.07, color, at + Vector3(0, 0.115, 0), Vector3.ZERO, finish, 20)
	t.barrel(0.042, top - 0.2, color, at + Vector3(0, top / 2.0 + 0.03, 0), Vector3.ZERO, finish, 14)
	t.sphere(0.07, color, at + Vector3(0, top * 0.55, 0), Vector3(1, 0.6, 1), Vector3.ZERO, finish, 14)
	t.cylinder(foot * 0.62, 0.05, 0.06, color, at + Vector3(0, top - 0.075, 0), Vector3.ZERO, finish, 18)


## Kerze in einer Flasche, im Luxuszug ein Lämpchen mit Schirm.
static func _candle(t: TinMesh, at: Vector3, tier: int) -> void:
	if tier == 2:
		t.cylinder(0.03, 0.055, 0.03, Works.BRASS, at + Vector3(0, 0.015, 0), Vector3.ZERO, Finish.METAL, 14)
		t.barrel(0.01, 0.16, Works.BRASS, at + Vector3(0, 0.1, 0), Vector3.ZERO, Finish.METAL, 8)
		t.cylinder(0.04, 0.085, 0.09, Color(0.9, 0.42, 0.18), at + Vector3(0, 0.2, 0), Vector3.ZERO, Finish.GLOW, 16)
		return
	var glass := Color(0.09, 0.14, 0.07)
	t.cylinder(0.045, 0.045, 0.15, glass, at + Vector3(0, 0.075, 0), Vector3.ZERO, Finish.PLAIN, 10)
	t.cylinder(0.016, 0.045, 0.06, glass, at + Vector3(0, 0.18, 0), Vector3.ZERO, Finish.PLAIN, 10)
	t.barrel(0.016, 0.09, Color(0.55, 0.48, 0.36), at + Vector3(0, 0.25, 0), Vector3.ZERO, Finish.CLOTH, 8)
	t.sphere(0.014, Color(1.0, 0.66, 0.28), at + Vector3(0, 0.315, 0), Vector3(1, 1.8, 1), Vector3.ZERO, Finish.GLOW, 8)


static func _ashtray(t: TinMesh, at: Vector3, tier: int) -> void:
	t.cylinder(0.06, 0.045, 0.022, Works.BRASS if tier == 2 else Works.IRON, at + Vector3(0, 0.011, 0), Vector3.ZERO, Finish.METAL, 14)
	t.cylinder(0.048, 0.048, 0.003, Color(0.12, 0.11, 0.1), at + Vector3(0, 0.0225, 0), Vector3.ZERO, Finish.CLOTH, 12)
	t.barrel(0.008, 0.055, Color(0.5, 0.42, 0.3), at + Vector3(0.03, 0.03, 0.01), Vector3(80, 60, 0), Finish.CLOTH, 6)
