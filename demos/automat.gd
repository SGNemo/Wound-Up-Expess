extends Demo
## Im Automaten: winzige Leute halten einen Snackautomaten von innen am Laufen.

const GOODS := {
	&"cola": ["Cola", "A1", 10, Color(0.85, 0.1, 0.12)],
	&"riegel": ["Riegel", "B2", 9, Color(0.5, 0.25, 0.75)],
	&"chips": ["Chips", "C3", 12, Color(1.0, 0.72, 0.1)],
	&"ente": ["Ente", "D4", 18, Color(1.0, 0.85, 0.15)],
}
const ORDER := [&"cola", &"riegel", &"chips", &"ente"]
const PATIENCE := 38.0
const DOOR := Vector2i(8, 3)
const TILL := Vector2i(-8, -3)

var orders: Array[Dictionary] = []
var next_order := 4.0
var served := 0
var missed := 0
var banked := 0
var giant: Folk
var _screen: Label3D
var _hand: Node3D
var _coins_from := Vector3(-8, 5.5, 3)


func setup() -> void:
	title = "Im Automaten"
	accent = Color(0.35, 0.85, 1.0)
	money = 30
	player.capacity = 1
	player.home = Vector3(0, 0, 1)
	player.look(PI, 0.12)
	factory.allowed = func(cell: Vector2i) -> bool: return absi(cell.x) <= 8 and absi(cell.y) <= 3
	_kinds()
	_case()
	factory.place(&"klappe", DOOR, 2, true)
	factory.place(&"kasse", TILL, 0, true)
	build_list = [&"band", &"spender", &"magnet"]
	steps = [
		["Der Riese hat etwas gedrückt! Hol es hinten aus dem Regal und wirf es rechts vorn in die Ausgabe.", func() -> bool: return served > 0],
		["Er hat bezahlt. Die Riesenmünze liegt links vorn, bring sie hinten links in die Kasse.", func() -> bool: return banked > 0],
		[func() -> String: return "Halt die Riesen bei Laune (%d von 5 bedient)" % served, func() -> bool: return served >= 5],
		["Ein Spender (Taste 2) wirft von allein aus, was bestellt ist. Stell einen auf und führ ein Band zur Ausgabe.", func() -> bool: return factory.count(&"spender") > 0 and factory.count(&"band") > 1],
		["Der Magnet (Taste 3) holt Münzen vom Boden. Bring sie per Band zur Kasse.", func() -> bool: return factory.count(&"magnet") > 0],
		[func() -> String: return "Mach 25 Riesen glücklich (%d). Mit E stellst du Spender auf andere Ware um." % served, func() -> bool: return served >= 25],
	]


func make(kind: StringName) -> Item:
	var item: Item
	if kind == &"muenze":
		item = Item.new(kind, 0.3, "Riesenmünze", 10)
		Kit.tube(item, 0.42, 0.1, Vector3.ZERO, Kit.paint(Color(1.0, 0.75, 0.25), 0.2, 0.9, 0.15))
		Kit.ring(item, 0.36, 0.45, Vector3.ZERO, Kit.paint(Color(0.95, 0.65, 0.2), 0.2, 0.9))
		Kit.sign(item, "1", Vector3(0, 0.056, 0), 0.5, Color(0.6, 0.35, 0.05), Vector3(-90, 0, 0))
	else:
		item = Item.new(kind, 0.27, GOODS[kind][0], GOODS[kind][2])
		var color: Color = GOODS[kind][3]
		match kind:
			&"cola":
				Kit.tube(item, 0.25, 0.62, Vector3(0, 0.03, 0), Kit.paint(color, 0.2, 0.5))
				Kit.tube(item, 0.252, 0.16, Vector3(0, 0.03, 0), Kit.paint(Color.WHITE, 0.3, 0.2))
				Kit.tube(item, 0.21, 0.68, Vector3(0, 0.03, 0), Kit.paint(Color(0.8, 0.82, 0.85), 0.2, 0.9))
				for turn: float in [0.0, 180.0]:
					Kit.sign(item, "KNALL", Vector3(0, 0.03, 0.256 if turn == 0.0 else -0.256), 0.13, color, Vector3(0, turn, 0))
			&"riegel":
				Kit.box(item, Vector3(0.36, 0.22, 0.7), Vector3.ZERO, Kit.paint(color, 0.25, 0.3))
				Kit.box(item, Vector3(0.38, 0.03, 0.86), Vector3.ZERO, Kit.paint(Color(0.9, 0.8, 0.4), 0.2, 0.8))
				Kit.sign(item, "ZACK", Vector3(0, 0.115, 0), 0.17, Color(1, 0.9, 0.4), Vector3(-90, 90, 0))
			&"chips":
				Kit.ball(item, 0.36, Vector3(0, 0.06, 0), Kit.paint(color, 0.3, 0.3), Vector3(0.85, 1.0, 0.5))
				Kit.box(item, Vector3(0.52, 0.06, 0.05), Vector3(0, 0.42, 0), Kit.paint(color, 0.3, 0.4))
				Kit.box(item, Vector3(0.52, 0.06, 0.05), Vector3(0, -0.28, 0), Kit.paint(color, 0.3, 0.4))
				Kit.sign(item, "KRACH", Vector3(0, 0.08, 0.185), 0.15, Color(0.8, 0.1, 0.05))
			&"ente":
				var yellow := Kit.paint(color, 0.35)
				Kit.ball(item, 0.27, Vector3(0, -0.05, 0), yellow, Vector3(0.95, 0.8, 1.2))
				Kit.ball(item, 0.18, Vector3(0, 0.24, 0.16), yellow)
				Kit.box(item, Vector3(0.16, 0.05, 0.14), Vector3(0, 0.22, 0.36), Kit.paint(Color(1.0, 0.45, 0.05), 0.4))
				for side: float in [-0.08, 0.08]:
					Kit.ball(item, 0.03, Vector3(side, 0.3, 0.31), Kit.paint(Color.BLACK, 0.2))
	return add_item(item, Vector3(0, 2, 0))


func _kinds() -> void:
	factory.add_belt(3, Color(0.35, 0.37, 0.42))
	factory.add_kind(&"spender", "Spender", 30, func(piece: Factory.Piece) -> void:
		Kit.box(piece, Vector3(0.9, 0.5, 0.9), Vector3(0, 0.25, 0), Kit.skin("stahl", Color(0.7, 0.75, 0.8), 1.0, 0.6))
		Kit.box(piece, Vector3(0.7, 0.9, 0.8), Vector3(-0.1, 0.95, 0), Kit.paint(Color(0.2, 0.55, 0.7), 0.35, 0.3))
		var coil := Node3D.new()
		coil.position = Vector3(0.1, 0.62, 0)
		piece.add_child(coil)
		for i in 5:
			Kit.ring(coil, 0.2, 0.25, Vector3(-0.3 + i * 0.16, 0.18, 0), Kit.paint(Color(0.85, 0.87, 0.9), 0.2, 0.9), Vector3(0, 0, 80))
		var label := Kit.sign(piece, "Cola", Vector3(0, 1.75, 0), 0.24, GOODS[&"cola"][3].lightened(0.3))
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		piece.data = {"want": &"cola", "time": 0.0, "label": label, "coil": coil},
		{"tall": 1.4,
			"hint": func(piece: Factory.Piece) -> String: return "umstellen, spendet jetzt: %s" % GOODS[piece.data["want"]][0],
			"use": func(piece: Factory.Piece) -> void:
				piece.data["want"] = ORDER[(ORDER.find(piece.data["want"]) + 1) % _known()]
				var label: Label3D = piece.data["label"]
				label.text = GOODS[piece.data["want"]][0]
				label.modulate = GOODS[piece.data["want"]][3].lightened(0.3)
				Kit.noise(self, "switch"),
			"tick": func(piece: Factory.Piece, delta: float) -> void:
				piece.data["time"] -= delta
				if piece.data["time"] > 0.0:
					(piece.data["coil"] as Node3D).rotation.x += delta * 9.0
					return
				for order in orders:
					if order["kind"] == piece.data["want"] and order["sent"] < clock and factory.is_free(piece):
						order["sent"] = clock + 22.0
						piece.data["time"] = 1.2
						factory.give(piece, make(order["kind"]))
						Kit.noise(self, "bolt", -4.0)
						return})
	factory.add_kind(&"magnet", "Magnet", 40, func(piece: Factory.Piece) -> void:
		Kit.box(piece, Vector3(0.9, 0.45, 0.9), Vector3(0, 0.22, 0), Kit.skin("stahl", Color(0.6, 0.6, 0.65), 1.0, 0.6))
		var spin := Node3D.new()
		spin.position.y = 1.0
		piece.add_child(spin)
		for side: float in [-0.25, 0.25]:
			Kit.box(spin, Vector3(0.2, 0.55, 0.2), Vector3(side, -0.1, 0), Kit.paint(Color(0.85, 0.1, 0.1), 0.35, 0.3))
			Kit.box(spin, Vector3(0.21, 0.16, 0.21), Vector3(side, -0.36, 0), Kit.paint(Color(0.9, 0.9, 0.92), 0.2, 0.8))
		Kit.box(spin, Vector3(0.7, 0.2, 0.2), Vector3(0, 0.25, 0), Kit.paint(Color(0.85, 0.1, 0.1), 0.35, 0.3))
		piece.data = {"spin": spin},
		{"tall": 1.2, "tick": func(piece: Factory.Piece, delta: float) -> void:
			(piece.data["spin"] as Node3D).rotation.y += delta * 2.0
			for item in items:
				if item.kind != &"muenze" or item.held:
					continue
				var gap := piece.global_position - item.global_position
				if factory.cells.has(factory.cell_at(item.global_position)) and item.global_position.y > 0.6 and gap.length() > 1.3:
					continue
				gap.y = 0.0
				if item.has_meta(&"moved") or gap.length() > 7.0:
					continue
				if gap.length() < 1.15:
					if factory.is_free(piece):
						item.set_meta(&"moved", true)
						factory.give(piece, item)
				else:
					item.linear_velocity = gap.normalized() * 4.5 + Vector3(0, item.linear_velocity.y, 0)})
	factory.add_kind(&"klappe", "Ausgabe", 0, func(piece: Factory.Piece) -> void:
		var steel := Kit.skin("stahl", Color(0.5, 0.55, 0.6), 1.0, 0.6)
		Kit.box(piece, Vector3(1.1, 0.5, 1.3), Vector3(0, 0.25, 0), steel)
		Kit.box(piece, Vector3(0.9, 0.05, 1.0), Vector3(0, 0.51, 0), Kit.paint(Color(0.02, 0.02, 0.03)))
		for z: float in [-0.6, 0.6]:
			Kit.box(piece, Vector3(1.1, 0.5, 0.12), Vector3(0, 0.7, z), Kit.paint(Color(0.3, 1.0, 0.5), 0.4, 0.0, 1.0))
		Kit.sign(piece, "AUSGABE ↓", Vector3(0, 1.6, 0), 0.36, Color(0.4, 1.0, 0.6), Vector3.ZERO, 1.5).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		Kit.lamp(piece, Vector3(0, 1.4, 0), Color(0.3, 1.0, 0.5), 1.4, 4.0),
		{"tall": 0.75, "takes": _deliver})
	factory.add_kind(&"kasse", "Kasse", 0, func(piece: Factory.Piece) -> void:
		Kit.box(piece, Vector3(1.0, 1.0, 1.1), Vector3(0, 0.5, 0), Kit.paint(Color(0.95, 0.65, 0.15), 0.35, 0.5))
		Kit.box(piece, Vector3(0.7, 0.03, 0.16), Vector3(0, 1.01, 0), Kit.paint(Color(0.02, 0.02, 0.03)))
		Kit.sign(piece, "KASSE", Vector3(0, 1.6, 0), 0.36, Color(1.0, 0.8, 0.3), Vector3.ZERO, 1.5).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		Kit.lamp(piece, Vector3(0.5, 1.6, 0), Color(1.0, 0.75, 0.3), 1.4, 4.0),
		{"tall": 1.0, "takes": func(piece: Factory.Piece, item: Item) -> bool:
			if item.kind != &"muenze":
				return false
			banked += 1
			earn(item.value, piece.global_position + Vector3(0, 1.4, 0))
			Kit.noise(self, "muenze", 0.0, 0.7)
			drop(item)
			return true})


func _known() -> int:
	return 2 if served < 5 else (3 if served < 12 else 4)


func _deliver(piece: Factory.Piece, item: Item) -> bool:
	if item.kind == &"muenze":
		return false
	var hit: Dictionary = {}
	for order in orders:
		if order["kind"] == item.kind:
			hit = order
			break
	drop(item)
	Kit.noise(self, "door_slam", -4.0, 1.4)
	if hit.is_empty():
		money = maxi(0, money - 2)
		say("Das wollte keiner. 2 € weg.")
		Kit.noise(self, "summer", -8.0)
		return true
	orders.erase(hit)
	served += 1
	Kit.pop(self, piece.global_position + Vector3.UP, Color(0.4, 1.0, 0.6), 24, 5.0)
	Kit.noise(self, "ding")
	var coin := make(&"muenze")
	coin.value = GOODS[hit["kind"]][2]
	coin.global_position = _coins_from
	coin.linear_velocity = Vector3(randf_range(0.5, 2.5), 0, randf_range(-2.5, 0))
	coin.angular_velocity = Vector3(3, 0, 5)
	Kit.noise(self, "bolt", -2.0, 0.6)
	_change_giant()
	return true


func _case() -> void:
	Kit.world(self, Color(0.5, 0.6, 0.7), Color(0.85, 0.88, 0.9), 1.1)
	var wall := Kit.skin("stahl", Color(0.75, 0.88, 0.95), 4.0, 0.15)
	Kit.block(self, Vector3(20, 0.4, 13), Vector3(0, -0.2, 0), Kit.skin("stahl", Color(0.45, 0.48, 0.55), 3.0, 0.35))
	Kit.block(self, Vector3(20, 0.4, 13), Vector3(0, 9.0, 0), wall)
	Kit.block(self, Vector3(20, 9.4, 0.4), Vector3(0, 4.4, -6.0), wall)
	Kit.block(self, Vector3(0.4, 9.4, 13), Vector3(-9.4, 4.4, 0), wall)
	Kit.block(self, Vector3(0.4, 9.4, 13), Vector3(9.4, 4.4, 0), wall)
	Kit.solid(self, Vector3(20, 9.4, 0.3), Vector3(0, 4.4, 4.7))
	Kit.box(self, Vector3(19, 8.8, 0.06), Vector3(0, 4.5, 4.7), Kit.paint(Color(0.7, 0.9, 1.0, 0.07), 0.05))
	var frame := Kit.paint(Color(0.75, 0.08, 0.1), 0.3, 0.3)
	for x: float in [-9.2, 9.2]:
		Kit.box(self, Vector3(0.7, 9.4, 0.7), Vector3(x, 4.4, 4.7), frame)
	Kit.box(self, Vector3(19, 0.9, 0.6), Vector3(0, 8.6, 4.7), frame)
	Kit.box(self, Vector3(19, 0.35, 0.5), Vector3(0, 0.1, 4.75), frame)
	Kit.sign(self, "SNACKS", Vector3(0, 8.6, 5.05), 0.8, Color(1, 0.95, 0.8))
	# Leuchtröhren
	for z: float in [-3.5, 3.2]:
		Kit.tube(self, 0.12, 15.0, Vector3(0, 8.4, z), Kit.paint(Color(0.92, 0.97, 1.0), 0.5, 0.0, 4.0), Vector3(0, 0, 90))
		for x: float in [-5.0, 5.0]:
			Kit.spot(self, Vector3(x, 8.2, z), Vector3(x, 0, z * 0.6), Color(0.9, 0.96, 1.0), 9.0, 13.0, 62.0)
	# Regale mit Nachschub
	for i in ORDER.size():
		var kind: StringName = ORDER[i]
		var x := -4.8 + i * 3.2
		var shelf := Kit.block(self, Vector3(2.6, 1.2, 1.1), Vector3(x, 0.6, -5.2), Kit.paint(Color(0.18, 0.2, 0.25), 0.5, 0.4))
		Kit.usable(shelf, func() -> String: return "" if i >= _known() or not player.hands.is_empty() else "%s nehmen" % GOODS[kind][0], func(by: Player) -> void:
			var item := make(kind)
			item.global_position = by.camera.global_position
			by.grab(item))
		Kit.sign(self, GOODS[kind][1], Vector3(x, 0.75, -4.62), 0.5, GOODS[kind][3].lightened(0.2), Vector3.ZERO, 1.3)
		for level in 3:
			Kit.box(self, Vector3(2.7, 0.08, 1.3), Vector3(x, 1.24 + level * 1.7, -5.25), Kit.paint(Color(0.8, 0.82, 0.86), 0.3, 0.7))
			for n in 3:
				var show_piece := make(kind)
				items.erase(show_piece)
				show_piece.rest(true)
				show_piece.scale = Vector3.ONE * 1.35
				show_piece.position = Vector3(x - 0.8 + n * 0.8, 1.7 + level * 1.7, -5.1)
				show_piece.rotation.y = randf_range(-0.2, 0.2) + (PI / 2 if kind == &"riegel" else 0.0)
	_screen = Kit.sign(self, "", Vector3(0, 7.2, 4.4), 0.5, Color(1.0, 0.65, 0.15), Vector3(0, 180, 0), 1.8)
	Kit.box(self, Vector3(10, 1.5, 0.15), Vector3(0, 7.2, 4.52), Kit.paint(Color(0.03, 0.03, 0.04), 0.4))
	Kit.box(self, Vector3(1.6, 1.0, 1.2), Vector3(-8.3, 6.0, 3.6), Kit.paint(Color(0.3, 0.32, 0.36), 0.4, 0.6))
	Kit.sign(self, "MÜNZEN", Vector3(-7.45, 6.0, 3.6), 0.3, Color(1.0, 0.8, 0.3), Vector3(0, 90, 0), 1.3)
	# Draußen: ein Pausenraum für Riesen
	Kit.box(self, Vector3(420, 1, 140), Vector3(0, -13.5, 60), Kit.skin("dielen", Color(0.75, 0.6, 0.45), 26.0))
	Kit.box(self, Vector3(420, 200, 1), Vector3(0, 80, 95), Kit.paint(Color(0.62, 0.74, 0.7), 0.9))
	Kit.box(self, Vector3(34, 26, 1), Vector3(26, 30, 94), Kit.paint(Color(0.85, 0.93, 1.0), 0.5, 0.0, 1.6))
	for part: Array in [[Vector3(36, 1.5, 2), Vector3(26, 30, 93.5)], [Vector3(1.5, 27, 2), Vector3(26, 30, 93.5)]]:
		Kit.box(self, part[0], part[1], Kit.paint(Color.WHITE, 0.6))
	Kit.box(self, Vector3(40, 1.6, 22), Vector3(-34, 4, 66), Kit.paint(Color(0.9, 0.9, 0.88), 0.4))
	for x: float in [-50.0, -18.0]:
		Kit.tube(self, 0.9, 16, Vector3(x, -4, 66), Kit.paint(Color(0.4, 0.4, 0.42), 0.3, 0.8))
	Kit.tube(self, 2.6, 5, Vector3(-28, 7.3, 62), Kit.paint(Color(0.9, 0.3, 0.25), 0.4))
	Kit.ring(self, 1.2, 1.9, Vector3(-24.6, 7.3, 62), Kit.paint(Color(0.9, 0.3, 0.25), 0.4), Vector3(90, 0, 0))
	Kit.sign(self, "BITTE NICHT TRETEN", Vector3(-30, 32, 93), 4.0, Color(0.7, 0.15, 0.1), Vector3(0, 180, 0))
	var day := DirectionalLight3D.new()
	day.light_energy = 0.9
	day.light_color = Color(1.0, 0.95, 0.88)
	day.rotation_degrees = Vector3(-50, 25, 0)
	add_child(day)
	_hand = Node3D.new()
	add_child(_hand)
	_hand.position = Vector3(6.5, 5, 40)
	var flesh := Kit.paint(Color(0.93, 0.72, 0.58), 0.7)
	Kit.ball(_hand, 1.7, Vector3(0, -1.6, 2.6), flesh, Vector3(1, 1, 0.8))
	var finger := CapsuleMesh.new()
	finger.radius = 0.55
	finger.height = 4.2
	Kit.show(_hand, finger, Vector3(0, -0.6, 0.6), flesh, Vector3(78, 0, 0))
	for i in 3:
		Kit.ball(_hand, 0.75, Vector3(-0.9 + i * 0.9, -2.3, 1.6), flesh)
	_change_giant()


func _change_giant() -> void:
	if giant != null:
		var old := giant
		old.path = [Vector3(-60, old.position.y, 34)]
		create_tween().tween_callback(old.queue_free).set_delay(3.0)
	giant = Folk.new(Color.from_hsv(randf(), 0.6, 0.75), [&"", &"kappe", &"muetze", &"tolle", &"zylinder"].pick_random())
	giant.scale = Vector3.ONE * 13.0
	giant.pace = 30.0
	add_child(giant)
	giant.position = Vector3(60, -13.0, 30)
	giant.path = [Vector3(randf_range(-2.5, 2.5), -13.0, 15)]


func order_now() -> void:
	var kind: StringName = ORDER[randi() % _known()]
	orders.append({"kind": kind, "left": PATIENCE, "sent": 0.0})
	Kit.noise(self, "ding", 0.0, 0.8)
	var tween := create_tween()
	tween.tween_property(_hand, "position", Vector3(6.5, 5, 6.2), 0.35).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_hand, "position", Vector3(6.5, 5, 40), 0.6).set_delay(0.25)


func kick() -> void:
	missed += 1
	player.shake = 1.6
	player.velocity += Vector3(randf_range(-4, 4), 6.0, -5.0)
	Kit.noise(self, "door_slam", 4.0, 0.5)
	Kit.noise(self, "hammer", 6.0, 0.6)
	Kit.noise(self, "grunt_1", 8.0, 0.5)
	say("Er TRITT gegen den Automaten!", 3.5)
	for item in items:
		if not item.held and not item.freeze:
			item.linear_velocity += Vector3(randf_range(-4, 4), randf_range(3, 7), randf_range(-6, 1))
	_change_giant()


func status() -> String:
	var lines := "Glücklich: %d   Wütend: %d" % [served, missed]
	for order in orders:
		lines += "\n%s  noch %d s" % [GOODS[order["kind"]][0], ceili(order["left"])]
	return lines


func tick(delta: float) -> void:
	for folk in get_children():
		if folk is Folk:
			(folk as Folk).walk(delta)
	if giant.path.is_empty():
		giant.face(player.position)
	next_order -= delta
	if next_order <= 0.0 and orders.size() < 5:
		order_now()
		next_order = maxf(4.5, 14.0 - served * 0.4) if served > 0 else 25.0
	var shown := ""
	for order: Dictionary in orders.duplicate():
		order["left"] -= delta if served > 0 else delta * 0.4
		if order["left"] <= 0.0:
			orders.erase(order)
			kick()
			continue
		shown += "%s %s  %s\n" % [GOODS[order["kind"]][1], GOODS[order["kind"]][0], "I".repeat(ceili(order["left"] / PATIENCE * 10.0))]
	var lines := shown.strip_edges().split("\n")
	_screen.text = "   ".join(lines.slice(0, 2)) + "\n" + "   ".join(lines.slice(2, 4)) if shown != "" else "BITTE WÄHLEN"
	giant.arms_up = orders.any(func(order: Dictionary) -> bool: return order["left"] < 9.0)


func pose() -> void:
	money = 200
	served = 14
	step = 5
	banked = 2
	for i in 3:
		order_now()
	if "--riese" in OS.get_cmdline_user_args():  # fürs Bild in der Auswahl
		giant.position = Vector3(0.5, -13, 14)
		giant.path = []
		for i in 5:
			make(ORDER[i % 4]).position = Vector3(-3.4 + i * 1.5, 0.5, 2.6 + (i % 2) * 0.7)
		return
	for z: int in [-1, 1]:
		factory.place(&"spender", Vector2i(-2, z), 0)
	factory.cells[Vector2i(-2, 1)].data["want"] = &"chips"
	for x in range(-1, 8):
		factory.place(&"band", Vector2i(x, -1), 0)
		factory.place(&"band", Vector2i(x, 1), 0)
	for z in range(-1, 3):
		factory.place(&"band", Vector2i(8, z), 1)
	factory.place(&"magnet", Vector2i(-6, 1), 3)
	factory.place(&"band", Vector2i(-6, 0), 3)
	for i in 4:
		make([&"cola", &"ente", &"chips", &"riegel"][i]).position = Vector3(i * 2, 1.0, -1)
	make(&"muenze").position = Vector3(-4, 1, 2)
