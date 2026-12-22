class_name StationWorks
extends RefCounted
## Die Halte: genietetes Eisen wie bei einer alten Hochbahn. Wo der Zug hält, steht in attic_region.gd.

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint
const TOP := 0.5
const NEAR := 0.88
const DEEP := 1.75
const BACK := -1.55

## Bahnsteige nach Name. "s" ist die Mitte auf dem Gleis, "flip" legt den Bahnsteig auf die linke
## Seite. Alle liegen auf geraden Stücken. "node" kommt beim Bauen dazu.
static var _plans: Dictionary[String, Dictionary] = {
	"Reisekoffer": {"s": 46.6, "length": 7.4, "flip": true, "roof": true, "paint": Works.SCRAP_GREEN, "luggage": true},
	"Alter Ofen": {"s": 134.25, "length": 8.9, "flip": false, "roof": true, "paint": Color(0.47, 0.13, 0.11), "luggage": false},
	"Dachluke": {"s": 24.3, "length": 6.2, "flip": true, "roof": false, "paint": Color(0.2, 0.25, 0.32), "luggage": false},
	"Flaschenecke": {"s": 84.8, "length": 8.0, "flip": false, "roof": false, "paint": Color(0.18, 0.27, 0.2), "luggage": false},
	"Rostfass": {"s": 99.3, "length": 6.4, "flip": false, "roof": true, "paint": Works.OCHRE, "luggage": true},
}


## Leer, solange die Ansicht des Dachbodens ihn nicht gebaut hat.
static func platform(name: String) -> Dictionary:
	var plan: Dictionary = _plans.get(name, {})
	return plan if is_instance_valid(plan.get("node")) else {}


## Gibt den Kleinkram je Bahnsteig zurück, damit das kleine Fenster ihn sparen kann.
static func build(view: Node3D) -> Array[MeshInstance3D]:
	var details: Array[MeshInstance3D] = []
	for name in _plans:
		var plan := _plans[name]
		var at := TrackPath.point_at(plan["s"])
		var along := TrackPath.direction_at(plan["s"]) * (-1.0 if plan["flip"] else 1.0)
		var place := Node3D.new()
		place.position = Vector3(at.x, 0, at.y)
		place.rotation.y = -atan2(along.y, along.x)
		view.add_child(place)
		plan["node"] = place
		var t := TinMesh.new()
		var lamps := _iron(t, plan)
		t.build(place, Vector3.ZERO, 0.0, Patina.Use.HOUSE)
		var decor := TinMesh.new()
		StationDecor.dress(decor, name, plan)
		details.append(decor.build(place, Vector3.ZERO, 0.0, Patina.Use.HOUSE))
		_letters(place, name, Vector3(0, 3.62 if plan["roof"] else 3.32, BACK + 1.34), 0.44, Color(0.95, 0.62, 0.3))
		# Ein Licht je Bahnsteig, der Rest leuchtet nur selbst. Sonst rechnet jedes Dielenbrett alle mit.
		var glow := OmniLight3D.new()
		glow.position = lamps[lamps.size() / 2] + Vector3(0, 0.2, 0.6)
		glow.light_color = Color(1.0, 0.68, 0.36)
		glow.light_energy = 4.5
		glow.omni_range = 7.0
		glow.light_cull_mask = 1
		place.add_child(glow)
	return details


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


## x läuft am Gleis entlang, der Bahnsteig liegt bei +z, Dach und Tafel bei -z.
static func _iron(t: TinMesh, plan: Dictionary) -> Array[Vector3]:
	var black := Works.BLACK
	var color: Color = plan["paint"]
	var from: float = -plan["length"] / 2.0
	var to := -from
	var z := NEAR + DEEP / 2.0
	t.with_joint(Joint.RIVETS, 0.016)
	for i in 8:
		var wide := (to - from) / 8.0
		t.box(Vector3(wide + 0.02, 0.03, DEEP), Works.IRON.darkened(0.1 * (i % 3)), Vector3(from + (i + 0.5) * wide, TOP - 0.015 - 0.004 * (i % 2), z))
	t.with_joint(Joint.RIVETS_DOUBLE, 0.015)
	for side: float in [NEAR + 0.03, NEAR + DEEP - 0.03]:
		t.box(Vector3(to - from + 0.05, 0.2, 0.05), color, Vector3(0, TOP - 0.13, side))
	t.with_joint(Joint.RIVETS_LEVEL, 0.014)
	for i in 6:
		var x := lerpf(from + 0.25, to - 0.25, i / 5.0)
		for side: float in [NEAR + 0.1, NEAR + DEEP - 0.1]:
			t.box(Vector3(0.12, 0.3, 0.1), black, Vector3(x, 0.15, side))
			t.box(Vector3(0.26, 0.03, 0.2), black, Vector3(x, 0.015, side))
	t.with_joint(Joint.NONE)
	# Geländer zur Kamera hin offen, Stufen am Ende
	for k in 3:
		t.box(Vector3(0.24, 0.03, 0.9), Works.IRON, Vector3(from - 0.14 - k * 0.22, 0.38 - k * 0.13, z))
	var back := BACK
	var lamps: Array[Vector3] = []
	if plan["roof"]:
		# Dach auf Stützen hinter dem Gleis
		for i in 4:
			var x := lerpf(from + 0.4, to - 0.4, i / 3.0)
			t.with_joint(Joint.RIVETS_DOUBLE, 0.016)
			t.box(Vector3(0.16, 3.1, 0.16), black, Vector3(x, 1.55, back))
			t.with_joint(Joint.RIVETS, 0.02)
			t.box(Vector3(0.36, 0.05, 0.36), black, Vector3(x, 0.025, back))
			t.with_joint(Joint.RIVETS_LEVEL, 0.012)
			t.box(Vector3(0.08, 0.1, 1.5), black, Vector3(x, 2.85, back + 0.5), Vector3(-10, 0, 0))
			t.box(Vector3(0.05, 0.07, 0.8), black, Vector3(x, 2.55, back + 0.3), Vector3(-48, 0, 0))
		t.with_joint(Joint.RIVETS, 0.016)
		for i in 6:
			var wide := (to - from + 0.6) / 6.0
			t.box(Vector3(wide + 0.04, 0.03, 1.9), color.darkened(0.1 * (i % 2)), Vector3(from - 0.3 + (i + 0.5) * wide, 3.05 + 0.006 * (i % 2), back + 0.4), Vector3(-10, 0, 0))
		t.with_joint(Joint.RIVETS_LEVEL, 0.014)
		t.box(Vector3(to - from + 0.7, 0.22, 0.03), color, Vector3(0, 3.13, back + 1.35))
		# Tafel
		t.with_joint(Joint.RIVETS, 0.018)
		t.box(Vector3(2.9, 0.56, 0.05), Color(0.13, 0.12, 0.12), Vector3(0, 3.62, back + 1.3))
		t.with_joint(Joint.NONE)
		for x: float in [-1.1, 1.1]:
			t.box(Vector3(0.05, 0.5, 0.05), black, Vector3(x, 3.4, back + 1.26))
		for x: float in [from * 0.65, 0.0, to * 0.65]:
			t.pipe([Vector3(x, 3.0, back + 1.2), Vector3(x, 2.72, back + 1.2)], 0.02, black)
			t.cylinder(0.24, 0.05, 0.12, Works.paint(2), Vector3(x, 2.68, back + 1.2), Vector3.ZERO, Finish.LACQUER, 22)
			t.sphere(0.075, Color(1.0, 0.74, 0.42), Vector3(x, 2.6, back + 1.2), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 12)
			lamps.append(Vector3(x, 2.45, back + 1.3))
	else:
		# Freie Tafel auf zwei Pfosten, darunter steht man im Mondlicht
		t.with_joint(Joint.RIVETS, 0.018)
		t.box(Vector3(2.9, 0.56, 0.05), Color(0.13, 0.12, 0.12), Vector3(0, 3.32, back + 1.3))
		t.with_joint(Joint.RIVETS_LEVEL, 0.012)
		for x: float in [-1.3, 1.3]:
			t.box(Vector3(0.09, 3.5, 0.09), black, Vector3(x, 1.75, back + 0.3))
			t.box(Vector3(0.05, 0.05, 1.05), black, Vector3(x, 3.4, back + 0.78))
		t.with_joint(Joint.NONE)
	if plan["luggage"]:
		t.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(to - 0.9, TOP, z + 0.35), Vector3(0, 12, 0), 0.42)
		t.prop(preload("res://app/props/wooden_crate_02.res"), Vector3(to - 0.85, TOP + 0.17, z + 0.35), Vector3(0, 70, 0), 0.3)
		t.prop(preload("res://app/props/wooden_crate_02.res"), Vector3(from + 1.3, TOP, z + 0.45), Vector3(0, -25, 0), 0.36)
	# Laternen auf dem Bahnsteig
	for x: float in [from + 0.35, to - 0.3]:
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
