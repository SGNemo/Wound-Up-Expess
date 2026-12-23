extends Demo
## Schrottzug: Die Welt zieht vorbei, der Zug steht im Ursprung. Lok bei +x, Wagen dahinter.

const DECK := 1.2
const GOODS := {
	&"eisen": ["Schrott", Color(0.62, 0.4, 0.3)],
	&"kohle": ["Kohle", Color(0.07, 0.07, 0.08)],
	&"holz": ["Holz", Color(0.62, 0.42, 0.24)],
	&"platte": ["Platte", Color(0.65, 0.75, 0.85)],
}
const PRICES := [12, 20, 30]

var way := 0.0
var speed := 6.0
var fuel := 55.0
var wagons := 1
var stored := 0
var pulled := 0
var smelted := 0
var burned := 0
var sleepers := MultiMeshInstance3D.new()
var ground: StandardMaterial3D
var wheels: Array[Node3D] = []
var passing: Array[Node3D] = []

var _next := 0.0
var _smoke: CPUParticles3D
var _sun: DirectionalLight3D
var _rail: AudioStreamPlayer
var _chuff: AudioStreamPlayer
var _world: WorldEnvironment


func setup() -> void:
	title = "Schrottzug"
	currency = "Platten"
	unit = "%d Platten"
	accent = Color(1.0, 0.66, 0.25)
	money = 16
	player.capacity = 4
	player.far_reach = 17.0
	player.home = Vector3(-4, DECK, 0)
	player.bottom = 0.25
	player.look(deg_to_rad(-60), -0.12)
	factory.position.y = DECK
	factory.allowed = func(cell: Vector2i) -> bool: return cell.x <= -1 and cell.x >= 1 - wagons * 10 and absi(cell.y) <= (1 if cell.x % 10 == 0 else 2)
	_kinds()
	_land()
	_loco()
	_wagon(0)
	factory.place(&"kessel", Vector2i(-1, 0), 2, true)
	factory.place(&"lager", Vector2i(-1, 2), 2, true)
	factory.place(&"kupplung", Vector2i(-1, -2), 2, true)
	build_list = [&"band", &"ofen", &"kran"]
	steps = [
		[func() -> String: return "Neben dem Gleis liegt Schrott. Ziel drauf und klick, dann fliegt er dir in die Hand (%d von 3)" % pulled, func() -> bool: return pulled >= 3],
		["Stell einen Schmelzofen auf (Taste 2) und leg Schrott hinein.", func() -> bool: return smelted > 0],
		[func() -> String: return "Aus dem Ofen kommen Platten. Trag sie ins blaue Lager vorn (%d von 2)" % stored, func() -> bool: return stored >= 2],
		["Der Kessel braucht Futter. Wirf Kohle oder Holz hinein, dann wird der Zug schneller.", func() -> bool: return burned >= 2],
		["Lass Maschinen schleppen: Ein Kran (Taste 3) holt Schrott, ein Band bringt ihn in den Ofen, noch eins ins Lager.", func() -> bool: return factory.count(&"kran") > 0 and factory.count(&"band") > 1],
		[func() -> String: return "Zieh am gelben Hebel vorn und häng einen Wagen an (%d Platten)" % PRICES[0], func() -> bool: return wagons >= 2],
		[func() -> String: return "Bau den Zug auf vier Wagen aus (%d von 4)" % wagons, func() -> bool: return wagons >= 4],
	]


func make(kind: StringName) -> Item:
	var item := Item.new(kind, 0.19, GOODS[kind][0], 1)
	var color: Color = GOODS[kind][1]
	match kind:
		&"eisen":
			Kit.box(item, Vector3(0.38, 0.16, 0.3), Vector3.ZERO, Kit.skin("rost", Color(1.1, 0.8, 0.7), 0.6, 0.5), Vector3(8, 20, 5))
			Kit.tube(item, 0.09, 0.42, Vector3(0.02, 0.1, 0), Kit.paint(color, 0.5, 0.7), Vector3(80, 30, 0))
		&"kohle":
			for i in 4:
				Kit.box(item, Vector3.ONE * (0.2 + i * 0.02), Vector3(randf_range(-0.09, 0.09), randf_range(-0.06, 0.08), randf_range(-0.09, 0.09)), Kit.paint(color, 0.35), Vector3(randf() * 90, randf() * 90, 0))
		&"holz":
			for i in 3:
				Kit.tube(item, 0.075, 0.46, Vector3(0, -0.06 + (i / 2) * 0.13, (i % 2) * 0.15 - 0.07 + (i / 2) * 0.07), Kit.skin("dielen", Color(1.0, 0.75, 0.5), 0.5), Vector3(0, 0, 90))
		&"platte":
			Kit.box(item, Vector3(0.36, 0.08, 0.3), Vector3(0, -0.04, 0), Kit.paint(color, 0.25, 0.9))
			Kit.box(item, Vector3(0.36, 0.08, 0.3), Vector3(0.02, 0.06, 0.01), Kit.paint(color, 0.25, 0.9), Vector3(0, 6, 0))
	return add_item(item, Vector3(0, 3, 0))


func _kinds() -> void:
	factory.add_belt(1, Color(0.3, 0.22, 0.16))
	factory.add_kind(&"ofen", "Schmelzofen", 6, func(piece: Factory.Piece) -> void:
		Kit.box(piece, Vector3(0.94, 0.95, 0.94), Vector3(0, 0.48, 0), Kit.skin("ziegel", Color(1.1, 0.75, 0.6), 1.0))
		Kit.tube(piece, 0.24, 0.8, Vector3(-0.15, 1.3, 0), Kit.skin("rost", Color(0.6, 0.5, 0.45), 1.0, 0.5), Vector3.ZERO, 0.17)
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.2, 0.05, 0.02)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.35, 0.05)
		for turn in 4:
			var hole := Kit.box(piece, Vector3(0.04, 0.36, 0.5), Vector3(0.48, 0.55, 0).rotated(Vector3.UP, turn * PI / 2), glow)
			hole.rotation.y = turn * PI / 2
		piece.data = {"load": 0, "time": 0.0, "glow": glow, "light": Kit.lamp(piece, Vector3(0.7, 0.9, 0), Color(1.0, 0.45, 0.1), 0.0, 3.0)},
		{"tall": 1.0,
			"takes": func(piece: Factory.Piece, item: Item) -> bool:
				if item.kind != &"eisen" or piece.data["load"] >= 4:
					return false
				piece.data["load"] += 1
				Kit.noise(self, "steam_burst", -12.0)
				drop(item)
				return true,
			"tick": func(piece: Factory.Piece, delta: float) -> void:
				var busy: bool = piece.data["load"] > 0
				(piece.data["glow"] as StandardMaterial3D).emission_energy_multiplier = 3.0 + sin(clock * 13.0) * 0.6 if busy else 0.15
				(piece.data["light"] as OmniLight3D).light_energy = 1.8 if busy else 0.0
				if busy:
					piece.data["time"] += delta
				if piece.data["time"] > 2.2 and factory.is_free(piece):
					piece.data["time"] = 0.0
					piece.data["load"] -= 1
					smelted += 1
					factory.give(piece, make(&"platte"))
					Kit.noise(self, "hammer", -8.0, 1.4)})
	factory.add_kind(&"kran", "Magnetkran", 8, func(piece: Factory.Piece) -> void:
		var yellow := Kit.paint(Color(0.95, 0.68, 0.12), 0.45, 0.3)
		Kit.box(piece, Vector3(0.8, 0.4, 0.8), Vector3(0, 0.2, 0), Kit.skin("stahl", Color(0.5, 0.5, 0.52), 1.0, 0.5))
		var turn := Node3D.new()
		turn.position.y = 0.4
		piece.add_child(turn)
		Kit.box(turn, Vector3(0.22, 1.5, 0.22), Vector3(0, 0.75, 0), yellow)
		Kit.box(turn, Vector3(0.18, 0.18, 1.7), Vector3(0, 1.5, 0.6), yellow)
		Kit.tube(turn, 0.02, 0.5, Vector3(0, 1.2, 1.35), Kit.paint(Color.BLACK))
		Kit.tube(turn, 0.24, 0.14, Vector3(0, 0.95, 1.35), Kit.paint(Color(0.8, 0.12, 0.1), 0.3, 0.6))
		var label := Kit.sign(piece, "Schrott", Vector3(0, 2.2, 0), 0.2, Color(1, 0.8, 0.4))
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		piece.data = {"want": &"eisen", "time": 0.0, "turn": turn, "label": label},
		{"tall": 1.6,
			"hint": func(piece: Factory.Piece) -> String: return "umstellen, holt jetzt: %s" % GOODS[piece.data["want"]][0],
			"use": func(piece: Factory.Piece) -> void:
				piece.data["want"] = {&"eisen": &"kohle", &"kohle": &"holz", &"holz": &"eisen"}[piece.data["want"]]
				(piece.data["label"] as Label3D).text = GOODS[piece.data["want"]][0]
				Kit.noise(self, "switch"),
			"tick": _tick_crane})
	factory.add_kind(&"kessel", "Kessel", 0, func(piece: Factory.Piece) -> void:
		Kit.box(piece, Vector3(0.9, 1.3, 1.1), Vector3(0, 0.65, 0), Kit.skin("rost", Color(0.35, 0.33, 0.36), 1.0, 0.6))
		Kit.box(piece, Vector3(0.05, 0.5, 0.6), Vector3(0.46, 0.7, 0), Kit.paint(Color(1.0, 0.4, 0.08), 0.6, 0.0, 3.0))
		Kit.sign(piece, "KESSEL", Vector3(0.5, 1.18, 0), 0.2, Color(1, 0.8, 0.5), Vector3(0, 90, 0))
		Kit.lamp(piece, Vector3(0.9, 0.8, 0), Color(1.0, 0.45, 0.1), 1.5, 3.5),
		{"tall": 1.3, "takes": func(_piece: Factory.Piece, item: Item) -> bool:
			if item.kind not in [&"kohle", &"holz"] or fuel > 97.0:
				return false
			fuel = minf(100.0, fuel + (15.0 if item.kind == &"kohle" else 9.0))
			burned += 1
			Kit.noise(self, "swell", -8.0)
			drop(item)
			return true})
	factory.add_kind(&"lager", "Lager", 0, func(piece: Factory.Piece) -> void:
		var blue := Kit.paint(Color(0.16, 0.42, 0.72), 0.5, 0.3)
		Kit.box(piece, Vector3(0.95, 0.9, 0.95), Vector3(0, 0.45, 0), blue)
		Kit.box(piece, Vector3(0.75, 0.06, 0.75), Vector3(0, 0.91, 0), Kit.paint(Color(0.05, 0.08, 0.12)))
		Kit.sign(piece, "LAGER", Vector3(0.49, 0.55, 0), 0.24, Color.WHITE, Vector3(0, 90, 0)),
		{"tall": 0.9, "takes": func(piece: Factory.Piece, item: Item) -> bool:
			if item.kind != &"platte":
				return false
			stored += 1
			earn(1, piece.global_position + Vector3(0, 1.3, 0))
			Kit.noise(self, "bolt", -5.0)
			drop(item)
			return true})
	factory.add_kind(&"kupplung", "Kupplung", 0, func(piece: Factory.Piece) -> void:
		Kit.box(piece, Vector3(0.5, 0.9, 0.6), Vector3(0, 0.45, 0), Kit.paint(Color(0.9, 0.7, 0.1), 0.5))
		Kit.tube(piece, 0.04, 0.7, Vector3(0.1, 1.15, 0), Kit.paint(Color(0.2, 0.2, 0.2), 0.3, 0.8), Vector3(0, 0, -20))
		Kit.ball(piece, 0.1, Vector3(0.22, 1.5, 0), Kit.paint(Color(0.9, 0.1, 0.08), 0.3))
		Kit.sign(piece, "WAGEN", Vector3(0.27, 0.6, 0), 0.2, Color.BLACK, Vector3(0, 90, 0)),
		{"tall": 1.4,
			"hint": func(_piece: Factory.Piece) -> String: return "Der Zug ist voll" if wagons > PRICES.size() else "neuen Wagen anhängen (%d Platten)" % PRICES[wagons - 1],
			"use": func(_piece: Factory.Piece) -> void: _buy_wagon()})


func _tick_crane(piece: Factory.Piece, delta: float) -> void:
	piece.data["time"] += delta
	var turn: Node3D = piece.data["turn"]
	if piece.data["time"] < 1.8:
		return
	if not factory.is_free(piece):
		return
	for item in items:
		if item.wild and item.kind == piece.data["want"] and item.global_position.distance_to(piece.global_position) < 10.5:
			piece.data["time"] = 0.0
			item.wild = false
			item.held = true
			var start := item.global_position
			var aim := start - piece.global_position
			turn.global_rotation.y = atan2(aim.x, aim.z)
			var goal_at := piece.global_position + piece.forward() * 0.72 + Vector3(0, 1.0, 0)
			var tween := create_tween()
			tween.tween_method(func(share: float) -> void:
				if is_instance_valid(item):
					item.global_position = start.lerp(goal_at, share) + Vector3(0, sin(share * PI) * 2.2, 0), 0.0, 1.0, 0.55)
			tween.tween_callback(func() -> void:
				if is_instance_valid(item):
					item.held = false
					item.rest(false)
					factory.give(piece, item))
			Kit.noise(self, "swish", -14.0)
			return


func _land() -> void:
	_world = Kit.world(self, Color(0.16, 0.24, 0.5), Color(1.0, 0.62, 0.36), 0.75, 0.004, Color(1.0, 0.75, 0.55))
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.76, 0.5)
	_sun.light_energy = 2.4
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 90
	_sun.rotation_degrees = Vector3(-24, 140, 0)
	add_child(_sun)
	ground = Kit.skin("wueste", Color(1.0, 0.78, 0.62), 6.0).duplicate()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	Kit.show(self, plane, Vector3.ZERO, ground)
	Kit.solid(self, Vector3(600, 1, 600), Vector3(0, -0.5, 0))
	Kit.box(self, Vector3(400, 0.24, 3.2), Vector3(0, 0.08, 0), Kit.paint(Color(0.42, 0.33, 0.28), 1.0))
	for side: float in [-0.85, 0.85]:
		Kit.box(self, Vector3(400, 0.14, 0.1), Vector3(0, 0.36, side), Kit.paint(Color(0.55, 0.5, 0.48), 0.25, 0.9))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Kit.box_mesh(Vector3(0.3, 0.14, 2.5))
	many.instance_count = 260
	for i in 260:
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(-90 + i * 0.8, 0.24, 0)))
	sleepers.multimesh = many
	sleepers.material_override = Kit.skin("dielen", Color(0.6, 0.45, 0.35), 1.0)
	add_child(sleepers)
	var rock := Kit.skin("wueste", Color(0.95, 0.6, 0.45), 3.0)
	for i in 34:  # Tafelberge und Felsen
		var node := Node3D.new()
		var far := i < 14
		var side := 1.0 if i % 2 == 0 else -1.0
		node.position = Vector3(randf_range(-150, 190), 0, side * (randf_range(60, 130) if far else randf_range(11, 40)))
		var big := randf_range(7, 18) if far else randf_range(0.5, 1.8)
		Kit.tube(node, big, big * 1.1, Vector3(0, big * 0.4, 0), rock, Vector3.ZERO, big * 0.7)
		Kit.tube(node, big * 0.75, big * 0.5, Vector3(big * 0.1, big * 1.1, 0), rock, Vector3.ZERO, big * 0.62)
		_pass(node)
	var green := Kit.paint(Color(0.25, 0.42, 0.24), 0.9)
	for i in 40:
		var node := Node3D.new()
		node.position = Vector3(randf_range(-150, 190), 0, (1.0 if i % 2 == 0 else -1.0) * randf_range(8, 45))
		var tall := randf_range(1.6, 3.4)
		for part: Array in [[0.0, 0.0, tall, 0.26], [0.55, tall * 0.35, tall * 0.4, 0.17], [-0.55, tall * 0.5, tall * 0.3, 0.17]]:
			var stem := CapsuleMesh.new()
			stem.radius = part[3]
			stem.height = part[2] + part[3]
			Kit.show(node, stem, Vector3(part[0], part[1] + part[2] / 2.0, 0), green)
			if part[0] != 0.0:
				Kit.tube(node, 0.14, 0.5, Vector3(part[0] / 2.0, part[1] + 0.15, 0), green, Vector3(0, 0, 90))
		_pass(node)
	for i in 9:
		var node := Node3D.new()
		node.position = Vector3(-150 + i * 38, 0, -5.4)
		Kit.tube(node, 0.12, 6.0, Vector3(0, 3, 0), Kit.skin("dielen", Color(0.6, 0.45, 0.35), 1.0))
		Kit.box(node, Vector3(0.12, 0.12, 1.8), Vector3(0, 5.6, 0), Kit.skin("dielen", Color(0.6, 0.45, 0.35), 1.0))
		for z: float in [-0.7, 0.7]:
			Kit.box(node, Vector3(38, 0.03, 0.03), Vector3(19, 5.75, z), Kit.paint(Color(0.05, 0.05, 0.05)))
		_pass(node)
	_rail = Kit.hum(self, "rail_fast", -16.0) as AudioStreamPlayer
	_chuff = Kit.hum(self, "chuff", -20.0) as AudioStreamPlayer
	_rail.play()
	_chuff.play()


func _pass(node: Node3D) -> void:
	add_child(node)
	node.set_meta(&"x", node.position.x)
	passing.append(node)


func _wheel(parent: Node3D, at: Vector3, radius: float) -> void:
	var wheel := Node3D.new()
	wheel.position = at
	parent.add_child(wheel)
	Kit.tube(wheel, radius, 0.14, Vector3.ZERO, Kit.paint(Color(0.2, 0.17, 0.17), 0.4, 0.8), Vector3(90, 0, 0))
	Kit.box(wheel, Vector3(radius * 1.7, 0.09, 0.18), Vector3.ZERO, Kit.paint(Color(0.75, 0.2, 0.12), 0.5, 0.4))
	Kit.box(wheel, Vector3(0.09, radius * 1.7, 0.18), Vector3.ZERO, Kit.paint(Color(0.75, 0.2, 0.12), 0.5, 0.4))
	wheel.set_meta(&"radius", radius)
	wheels.append(wheel)


func _loco() -> void:
	var node := Node3D.new()
	add_child(node)
	var black := Kit.skin("stahl", Color(0.24, 0.24, 0.28), 1.5, 0.6)
	var red := Kit.paint(Color(0.66, 0.15, 0.1), 0.4, 0.4)
	var brass := Kit.paint(Color(0.95, 0.68, 0.3), 0.25, 0.9)
	Kit.box(node, Vector3(9.4, 0.35, 2.6), Vector3(4.8, 1.1, 0), red)
	Kit.solid(node, Vector3(9.4, 4.5, 4.0), Vector3(4.75, 2.9, 0))
	Kit.tube(node, 0.95, 5.6, Vector3(6.2, 2.4, 0), black, Vector3(0, 0, 90))
	for x: float in [4.2, 6.0, 7.8]:
		Kit.tube(node, 0.98, 0.12, Vector3(x, 2.4, 0), brass, Vector3(0, 0, 90))
	Kit.tube(node, 0.3, 1.3, Vector3(8.2, 3.9, 0), black, Vector3.ZERO, 0.45)
	Kit.ball(node, 0.42, Vector3(6.4, 3.35, 0), brass)
	Kit.ball(node, 0.3, Vector3(9.05, 2.9, 0), Kit.paint(Color(1, 0.9, 0.6), 0.2, 0.0, 4.0))
	Kit.box(node, Vector3(2.6, 0.15, 3.4), Vector3(1.7, 4.4, 0), red)
	Kit.box(node, Vector3(0.12, 1.4, 3.0), Vector3(0.5, 1.9, 0), red)
	for x: float in [0.55, 2.8]:
		for z: float in [-1.4, 1.4]:
			Kit.box(node, Vector3(0.14, 3.2, 0.14), Vector3(x, 2.8, z), red)
	Kit.box(node, Vector3(0.12, 3.0, 2.9), Vector3(2.8, 2.7, 0), black)
	for x: float in [2.0, 4.0, 6.0]:
		for z: float in [-1.0, 1.0]:
			_wheel(node, Vector3(x, 1.12, z), 0.72)
	for z: float in [-1.0, 1.0]:
		_wheel(node, Vector3(8.2, 0.85, z), 0.45)
	Kit.box(node, Vector3(1.0, 0.7, 2.4), Vector3(9.8, 0.8, 0), red, Vector3(0, 0, -35))
	_smoke = CPUParticles3D.new()
	_smoke.position = Vector3(8.2, 4.8, 0)
	_smoke.amount = 46
	_smoke.lifetime = 3.2
	_smoke.direction = Vector3(-1, 1.1, 0)
	_smoke.spread = 14
	_smoke.gravity = Vector3(-1.5, 0.6, 0)
	_smoke.initial_velocity_min = 4.0
	_smoke.initial_velocity_max = 6.0
	var puff := QuadMesh.new()
	puff.size = Vector2(1.6, 1.6)
	_smoke.mesh = puff
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	_smoke.scale_amount_curve = grow
	_smoke.scale_amount_max = 2.2
	_smoke.scale_amount_min = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(0.95, 0.8, 0.72, 0.75))
	fade.set_color(1, Color(0.9, 0.85, 0.82, 0.0))
	_smoke.color_ramp = fade
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 1.0
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	var round_look := GradientTexture2D.new()
	round_look.gradient = soft
	round_look.fill = GradientTexture2D.FILL_RADIAL
	round_look.fill_from = Vector2(0.5, 0.5)
	round_look.fill_to = Vector2(1.0, 0.5)
	look.albedo_texture = round_look
	_smoke.material_override = look
	add_child(_smoke)


func _wagon(which: int, rolling := false) -> void:
	var node := AnimatableBody3D.new()
	node.sync_to_physics = false
	var center := -5.0 - which * 10.0
	node.position = Vector3(center, 0, 0)
	add_child(node)
	var planks := Kit.skin("dielen", [Color(0.95, 0.75, 0.55), Color(0.6, 0.7, 0.6), Color(0.8, 0.55, 0.5), Color(0.6, 0.65, 0.8)][which], 2.0)
	var steel := Kit.skin("rost", Color(0.5, 0.4, 0.38), 1.5, 0.5)
	for part: Array in [[Vector3(9.5, 0.2, 5.4), Vector3(0, DECK - 0.1, 0)], [Vector3(1.0, 0.12, 3.0), Vector3(-5.0, DECK - 0.07, 0)]]:
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = part[0]
		shape.shape = form
		shape.position = part[1]
		node.add_child(shape)
		Kit.box(node, part[0], part[1], planks if part[0].x > 2.0 else steel)
	Kit.box(node, Vector3(9.5, 0.3, 0.2), Vector3(0, DECK - 0.35, 1.3), steel)
	Kit.box(node, Vector3(9.5, 0.3, 0.2), Vector3(0, DECK - 0.35, -1.3), steel)
	for x: float in [-3.4, -2.2, 2.2, 3.4]:
		for z: float in [-1.0, 1.0]:
			_wheel(node, Vector3(x, 0.82, z), 0.42)
	for x: float in [-4.6, 4.6]:
		for z: float in [-2.6, 2.6]:
			Kit.tube(node, 0.05, 0.9, Vector3(x, DECK + 0.45, z), steel)
			Kit.ball(node, 0.09, Vector3(x, DECK + 0.95, z), Kit.paint(Color(1.0, 0.75, 0.4), 0.3, 0.0, 2.5))
	if rolling:
		node.position.x -= 45.0
		var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(node, "position:x", center, 2.4)
		tween.tween_callback(func() -> void:
			wagons += 1
			player.shake = 0.5
			Kit.noise(self, "coupling", 6.0)
			Kit.noise(self, "whistle", 2.0)
			say("Wagen %d hängt dran!" % wagons))


func _buy_wagon() -> void:
	if wagons > PRICES.size() or has_meta(&"rolling"):
		return
	if money < PRICES[wagons - 1]:
		say("Dafür brauchst du %d Platten" % PRICES[wagons - 1])
		return
	spend(PRICES[wagons - 1])
	set_meta(&"rolling", true)
	_wagon(wagons, true)
	say("Da kommt er angerollt.")
	get_tree().create_timer(2.6, false).timeout.connect(remove_meta.bind(&"rolling"))


func status() -> String:
	return "Kessel %d %%   %d km/h   %d m gefahren" % [int(fuel), int(speed * 5.0), int(way)]


func on_fall() -> void:
	super()
	say("Hoppla! Die Draisine hat dich zurückgebracht.")


func tick(delta: float) -> void:
	fuel = maxf(0.0, fuel - delta * 0.75)
	speed = lerpf(speed, 2.5 + fuel * 0.11, delta * 0.4)
	var before := way
	way += speed * delta
	ground.uv1_offset.x = fmod(way / 6.0, 1.0)
	sleepers.position.x = -fmod(way, 0.8)
	_smoke.speed_scale = 0.4 + speed / 11.0
	_rail.pitch_scale = clampf(speed / 9.0, 0.45, 1.5)
	_chuff.pitch_scale = clampf(speed / 9.0, 0.4, 1.6)
	for wheel in wheels:
		wheel.rotation.z -= speed * delta / float(wheel.get_meta(&"radius"))
	for node in passing:
		node.position.x = wrapf(float(node.get_meta(&"x")) - way, -150.0, 192.0)
	_next -= way - before
	if _next <= 0.0:
		_next = randf_range(1.6, 3.4)
		var luck := randf()
		var item := make(&"eisen" if luck < 0.5 else (&"kohle" if luck < 0.76 else &"holz"))
		item.wild = true
		item.rest(true)
		item.scale = Vector3.ONE * 1.7
		item.position = Vector3(42, 0.35, (1.0 if randf() < 0.5 else -1.0) * randf_range(4.0, 8.5))
		item.rotation.y = randf() * 6.0
	for item: Item in items.duplicate():
		if item.wild:
			item.position.x -= speed * delta
			if item.position.x < -60.0:
				drop(item)
		elif not item.held and item.global_position.y < 0.5:  # vom Zug gefallen, bleibt zurück
			item.wild = true
			item.rest(true)
		if item.held and item.has_meta(&"counted") == false and item in player.hands:
			item.set_meta(&"counted", true)
			item.scale = Vector3.ONE
			pulled += 1


func pose() -> void:
	money = 60
	step = 5
	wagons = 3
	_wagon(1)
	_wagon(2)
	for z: int in [-2, 2]:
		factory.place(&"kran", Vector2i(-8, z), 0)
		factory.place(&"band", Vector2i(-7, z), 0)
		factory.place(&"ofen", Vector2i(-6, z), 0)
		for x in range(-5, -1):
			factory.place(&"band", Vector2i(x, z), 0)
	factory.place(&"kran", Vector2i(-13, 2), 0)
	way = 30.0
	for i in 26:
		var item := make([&"eisen", &"kohle", &"holz"][i % 3])
		item.wild = true
		item.rest(true)
		item.scale = Vector3.ONE * 1.7
		item.position = Vector3(-30 + i * 2.7, 0.35, (1.0 if i % 2 == 0 else -1.0) * randf_range(4.0, 8.5))
