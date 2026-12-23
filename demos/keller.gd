extends Demo
## Kellercasino: Automaten nach vorn, Münzen hinten raus, per Band in den Tresor. Razzia: Hebel.

const FIRST_RAID := 95.0
const RAID_EVERY := 85.0
const WARNING := 15.0
const WISHES := ["Komm schon!", "Fast!", "Einer noch.", "Der spinnt doch.", "Meine Oma gewinnt öfter."]

var hidden := false
var raid_in := FIRST_RAID
var officer: Folk
var officer_paid := 0
var raids := 0
var stored := 0
var washed := 0
var guests: Array[Folk] = []
var guest_in := 2.0
var grid := AStarGrid2D.new()

var _cover := Node3D.new()
var _alarm: OmniLight3D
var _siren: AudioStreamPlayer
var _lever: Node3D


func setup() -> void:
	title = "Kellercasino"
	accent = Color(1.0, 0.36, 0.5)
	money = 150
	player.capacity = 8
	player.home = Vector3(-4, 0, 3)
	player.look(deg_to_rad(-60), -0.1)
	factory.allowed = func(cell: Vector2i) -> bool: return absi(cell.x) <= 7 and absi(cell.y) <= 4 and not (cell.x <= -6 and cell.y >= 3) and not hidden
	_kinds()
	_room()
	grid.region = Rect2i(-9, -5, 18, 11)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	factory.place(&"tresor", Vector2i(7, -4), 2, true)
	build_list = [&"automat", &"band", &"waesche"]
	steps = [
		["Stell einen Automaten auf: Taste 1, dann Linksklick. Vorn spielen die Gäste, hinten fallen die Münzen raus.", func() -> bool: return factory.count(&"automat") > 0],
		[func() -> String: return "Heb die Münzen auf und trag sie zum Tresor hinten rechts (%d von 4)" % stored, func() -> bool: return stored >= 4],
		["Schleppen ist blöd. Leg Bänder (Taste 2) von der Rückseite bis in den Tresor.", func() -> bool: return factory.count(&"band") >= 4],
		["Verdiene Geld und stell mehr Automaten auf. Bald kommt die Polizei. Der rote Hebel links an der Wand tarnt alles.", func() -> bool: return raids > 0],
		["Razzia überstanden! Leg wieder um und setz eine Waschmaschine (Taste 3) ins Band: Aus Münzen werden Scheine, dreimal so viel wert.", func() -> bool: return washed >= 3],
		[func() -> String: return "Nimm 1000 € ein (%d)" % earned, func() -> bool: return earned >= 1000],
	]


func _kinds() -> void:
	factory.add_belt(5)
	factory.add_kind(&"automat", "Automat", 60, func(piece: Factory.Piece) -> void:
		var color := Color.from_hsv([0.95, 0.78, 0.55, 0.12, 0.35][randi() % 5], 0.75, 0.75)
		var shell := Kit.paint(color, 0.3, 0.4)
		var gold := Kit.paint(Color(1.0, 0.75, 0.3), 0.25, 0.9)
		Kit.box(piece, Vector3(0.7, 0.8, 0.86), Vector3(0, 0.4, 0), shell)
		Kit.box(piece, Vector3(0.55, 0.85, 0.82), Vector3(-0.07, 1.2, 0), shell)
		Kit.box(piece, Vector3(0.62, 0.3, 0.9), Vector3(-0.05, 1.75, 0), Kit.paint(color.lightened(0.3), 0.4, 0.0, 1.3))
		Kit.box(piece, Vector3(0.05, 0.5, 0.7), Vector3(0.2, 1.25, 0), gold)
		var glass := Kit.sign(piece, "7 7 7", Vector3(0.24, 1.25, 0), 0.24, Color(1, 0.95, 0.8), Vector3(0, 90, 0), 1.5)
		Kit.box(piece, Vector3(0.3, 0.05, 0.8), Vector3(0.3, 0.83, 0), gold)
		var arm := Node3D.new()
		arm.position = Vector3(0, 1.0, 0.48)
		piece.add_child(arm)
		Kit.tube(arm, 0.025, 0.5, Vector3(0, 0.25, 0), gold)
		Kit.ball(arm, 0.07, Vector3(0, 0.52, 0), Kit.paint(Color(0.9, 0.1, 0.1), 0.2))
		Kit.box(piece, Vector3(0.12, 0.12, 0.4), Vector3(-0.4, 0.62, 0), gold)
		Kit.lamp(piece, Vector3(0.6, 1.5, 0), color.lightened(0.2), 0.7, 2.6)
		piece.data = {"glass": glass, "arm": arm, "jam": false},
		{"tall": 1.8, "tick": _tick_slot,
			"hint": func(piece: Factory.Piece) -> String: return "dagegenhauen, er klemmt" if piece.data["jam"] else "",
			"use": func(piece: Factory.Piece) -> void:
				piece.data["jam"] = false
				Kit.noise(self, "hammer")
				Kit.pop(self, piece.global_position + Vector3.UP, Color(1, 0.8, 0.3))})
	factory.add_kind(&"waesche", "Waschmaschine", 90, func(piece: Factory.Piece) -> void:
		Kit.box(piece, Vector3(0.9, 1.0, 0.9), Vector3(0, 0.5, 0), Kit.paint(Color(0.88, 0.9, 0.92), 0.35))
		for side: float in [-1.0, 1.0]:
			var drum := Node3D.new()
			drum.position = Vector3(0, 0.5, side * 0.46)
			piece.add_child(drum)
			Kit.ring(drum, 0.22, 0.3, Vector3.ZERO, Kit.paint(Color(0.5, 0.55, 0.6), 0.2, 0.9), Vector3(90, 0, 0))
			Kit.tube(drum, 0.23, 0.02, Vector3.ZERO, Kit.paint(Color(0.15, 0.4, 0.7), 0.1, 0.2, 0.5), Vector3(90, 0, 0))
			Kit.box(drum, Vector3(0.3, 0.07, 0.04), Vector3.ZERO, Kit.paint(Color(0.3, 0.8, 0.5), 0.6))
			piece.data["drum%d" % int(side)] = drum
		Kit.sign(piece, "GELDWÄSCHE", Vector3(0, 1.12, 0), 0.13, Color(0.6, 0.9, 1.0)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		piece.data.merge({"load": 0, "time": 0.0}),
		{"tall": 1.0,
			"takes": func(piece: Factory.Piece, item: Item) -> bool:
				if item.kind != &"muenze" or piece.data["load"] >= 4:
					return false
				piece.data["load"] += 1
				drop(item)
				Kit.noise(self, "plopp", -8.0)
				return true,
			"tick": func(piece: Factory.Piece, delta: float) -> void:
				if piece.data["load"] == 0:
					return
				piece.data["drum1"].rotation.z += delta * 11.0
				piece.data["drum-1"].rotation.z += delta * 11.0
				piece.data["time"] += delta
				if piece.data["time"] > 1.0 and factory.is_free(piece):
					piece.data["time"] = 0.0
					piece.data["load"] -= 1
					washed += 1
					factory.give(piece, _note())})
	factory.add_kind(&"tresor", "Tresor", 0, func(piece: Factory.Piece) -> void:
		var steel := Kit.skin("stahl", Color(0.6, 0.65, 0.7), 1.0, 0.7)
		Kit.box(piece, Vector3(1.0, 1.5, 1.1), Vector3(0, 0.75, 0), steel)
		for angle in 2:
			Kit.ring(piece, 0.2, 0.26, Vector3(0.52, 0.95, 0) if angle == 0 else Vector3(0, 0.95, 0.57), Kit.paint(Color(1, 0.8, 0.35), 0.2, 0.9), Vector3(0, 0, 90) if angle == 0 else Vector3(90, 0, 0))
		Kit.lamp(piece, Vector3(0.6, 1.9, 0), Color(1.0, 0.8, 0.4), 1.2, 4.0),
		{"tall": 1.5, "takes": func(piece: Factory.Piece, item: Item) -> bool:
			stored += 1
			earn(item.value, piece.global_position + Vector3(0, 1.7, 0))
			Kit.noise(self, "muenze", -8.0)
			drop(item)
			return true})


func _coin() -> Item:
	var coin := Item.new(&"muenze", 0.13, "Münze", 5)
	Kit.tube(coin, 0.15, 0.05, Vector3.ZERO, Kit.paint(Color(1.0, 0.72, 0.2), 0.25, 0.9, 0.12))
	Kit.ring(coin, 0.12, 0.16, Vector3.ZERO, Kit.paint(Color(0.9, 0.6, 0.15), 0.3, 0.9))
	return add_item(coin, Vector3(0, 1, 0))


func _note() -> Item:
	var note := Item.new(&"schein", 0.14, "Scheine", 15)
	Kit.box(note, Vector3(0.36, 0.14, 0.2), Vector3.ZERO, Kit.paint(Color(0.35, 0.75, 0.45), 0.8))
	Kit.box(note, Vector3(0.08, 0.15, 0.21), Vector3.ZERO, Kit.paint(Color(0.95, 0.9, 0.75), 0.8))
	return add_item(note, Vector3(0, 1, 0))


func _room() -> void:
	Kit.world(self, Color(0.02, 0.02, 0.03), Color(0.2, 0.15, 0.2), 1.5, 0.008, Color(0.8, 0.7, 0.9))
	var brick := Kit.skin("ziegel", Color(0.75, 0.6, 0.62), 2.2)
	var floor_look := Kit.skin("beton", Color(0.62, 0.6, 0.64), 3.0)
	Kit.block(self, Vector3(18, 0.4, 14), Vector3(0, -0.2, 0), floor_look)
	Kit.block(self, Vector3(18, 0.3, 14), Vector3(0, 3.55, 0), Kit.skin("dielen", Color(0.4, 0.35, 0.33), 2.0))
	Kit.block(self, Vector3(18, 3.6, 0.4), Vector3(0, 1.7, -5.0), brick)
	Kit.block(self, Vector3(18, 3.6, 0.4), Vector3(0, 1.7, 5.6), brick)
	Kit.block(self, Vector3(0.4, 3.6, 12), Vector3(7.95, 1.7, 0), brick)
	Kit.block(self, Vector3(0.4, 3.6, 7.8), Vector3(-7.95, 1.7, -1.2), brick)
	Kit.solid(self, Vector3(0.3, 4, 3), Vector3(-8.6, 1.5, 4.2))
	# Treppe zur Werkstatt
	for i in 6:
		Kit.box(self, Vector3(0.45, 0.3, 2.4), Vector3(-8.1 - i * 0.4, 0.15 + i * 0.3, 4.2), Kit.skin("dielen", Color(0.7, 0.55, 0.45), 1.0))
	Kit.sign(self, "AUSGANG", Vector3(-7.7, 2.9, 4.2), 0.3, Color(0.4, 1.0, 0.5), Vector3(0, 90, 0), 1.6)
	for x: float in [-5.5, 0.0, 5.5]:
		Kit.box(self, Vector3(0.3, 0.35, 11), Vector3(x, 3.25, 0.3), Kit.skin("rost", Color(0.5, 0.45, 0.45), 1.5, 0.4))
		for z: float in [-2.5, 2.6]:
			Kit.tube(self, 0.02, 0.6, Vector3(x + 1.2, 3.1, z), Kit.paint(Color(0.05, 0.05, 0.05)))
			Kit.tube(self, 0.3, 0.2, Vector3(x + 1.2, 2.75, z), Kit.paint(Color(0.15, 0.35, 0.3), 0.4, 0.4), Vector3.ZERO, 0.08)
			Kit.ball(self, 0.09, Vector3(x + 1.2, 2.66, z), Kit.paint(Color(1.0, 0.8, 0.5), 0.5, 0.0, 6.0))
			Kit.spot(self, Vector3(x + 1.2, 2.6, z), Vector3(x + 1.2, 0, z), Color(1.0, 0.78, 0.5), 9.0, 7.0, 66.0)
	for pipe: float in [3.2, 2.2]:
		Kit.tube(self, 0.09, 15.6, Vector3(0, pipe, -4.6), Kit.skin("rost", Color(0.8, 0.5, 0.35), 1.0, 0.5), Vector3(0, 0, 90))
	Kit.sign(self, "GLÜCK IM KELLER", Vector3(0.5, 2.75, -4.45), 0.62, Color(1.0, 0.25, 0.45), Vector3.ZERO, 2.6)
	Kit.lamp(self, Vector3(1.5, 2.1, -4.0), Color(1.0, 0.2, 0.4), 2.2, 6.0)
	Kit.lamp(self, Vector3(-6.5, 1.8, -3.5), Color(0.2, 0.6, 1.0), 2.5, 7.0)
	Kit.lamp(self, Vector3(6.5, 2.4, 4.0), Color(0.5, 0.3, 1.0), 2.0, 7.0)
	# Hebel
	var board := Kit.block(self, Vector3(0.12, 0.9, 0.7), Vector3(-7.7, 1.4, 0.5), Kit.paint(Color(0.95, 0.75, 0.1), 0.5))
	_lever = Node3D.new()
	_lever.position = Vector3(0.1, 0, 0)
	board.add_child(_lever)
	Kit.tube(_lever, 0.05, 0.6, Vector3(0.22, 0.2, 0), Kit.paint(Color(0.2, 0.2, 0.22), 0.3, 0.8), Vector3(0, 0, -50))
	Kit.ball(_lever, 0.12, Vector3(0.46, 0.4, 0), Kit.paint(Color(0.95, 0.08, 0.08), 0.2, 0.0, 0.4))
	Kit.sign(self, "TARNUNG", Vector3(-7.62, 2.05, 0.5), 0.24, Color(1, 0.85, 0.2), Vector3(0, 90, 0), 1.3)
	Kit.usable(board, func() -> String: return "Casino wieder hoch" if hidden else "Alles verschwinden lassen!", func(_player: Player) -> void: toggle())
	_alarm = Kit.lamp(self, Vector3(-7, 3.0, 2.2), Color(0.2, 0.3, 1.0), 0.0, 16.0)
	_siren = Kit.hum(self, "sirene", -16.0) as AudioStreamPlayer
	# Was nach oben kommt, wenn das Casino im Boden verschwindet
	add_child(_cover)
	_cover.position.y = -3.0
	var red := Kit.paint(Color(0.7, 0.12, 0.1), 0.25, 0.4)
	var dark := Kit.paint(Color(0.05, 0.05, 0.06), 0.9)
	Kit.box(_cover, Vector3(3.8, 0.55, 1.7), Vector3(0.5, 0.75, 0), red)
	Kit.box(_cover, Vector3(2.0, 0.55, 1.5), Vector3(0.2, 1.25, 0), Kit.paint(Color(0.5, 0.75, 0.85), 0.1, 0.3))
	Kit.box(_cover, Vector3(1.9, 0.08, 1.5), Vector3(0.2, 1.55, 0), red)
	for x: float in [-0.8, 1.8]:
		for z: float in [-0.8, 0.8]:
			Kit.tube(_cover, 0.36, 0.25, Vector3(x, 0.38, z), dark, Vector3(90, 0, 0))
			Kit.tube(_cover, 0.18, 0.27, Vector3(x, 0.38, z), Kit.paint(Color(0.7, 0.7, 0.72), 0.2, 0.9), Vector3(90, 0, 0))
	for i in 9:
		Kit.ring(_cover, 0.2, 0.42, Vector3(-4.5 + (i % 3) * 0.9, 0.12 + (i / 3) * 0.24, -3.2), dark)
	Kit.box(_cover, Vector3(2.4, 0.9, 0.8), Vector3(4.6, 0.45, 2.8), Kit.skin("dielen", Color(0.8, 0.6, 0.45), 1.0))
	Kit.box(_cover, Vector3(0.6, 0.4, 0.4), Vector3(4.2, 1.1, 2.8), Kit.paint(Color(0.15, 0.4, 0.75), 0.4, 0.5))


func toggle() -> void:
	hidden = not hidden
	factory.stopped = hidden
	Kit.noise(self, "lever_throw", 2.0)
	Kit.noise(self, "door_slam", -2.0, 0.8)
	player.shake = 0.35
	if player.building != &"":
		player.choose(&"")
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(factory, "position:y", -2.6 if hidden else 0.0, 1.1)
	tween.tween_property(_cover, "position:y", 0.0 if hidden else -3.0, 1.1)
	tween.tween_property(_lever, "rotation:z", -1.6 if hidden else 0.0, 0.3)
	for item in items:
		if not item.held and factory.cells.has(factory.cell_at(item.global_position)) and hidden:
			item.rest(true)
			item.visible = false
		elif not item.held and not hidden:
			item.rest(false)
			item.visible = true


func status() -> String:
	if officer != null:
		return "POLIZEI IST DA"
	if raid_in < WARNING:
		return "RAZZIA in %d" % ceili(raid_in)
	return "Gäste: %d" % guests.size()


func _tick_slot(piece: Factory.Piece, delta: float) -> void:
	var arm: Node3D = piece.data["arm"]
	arm.rotation.x = lerpf(arm.rotation.x, 0.0, delta * 5.0)
	if piece.data["jam"]:
		(piece.data["glass"] as Label3D).text = "KLEMMT"
		(piece.data["glass"] as Label3D).modulate = Color(2.0, 0.3, 0.2) if fmod(clock, 0.6) < 0.3 else Color(0.4, 0.1, 0.1)


func tick(delta: float) -> void:
	_raid(delta)
	guest_in -= delta
	var slots := factory.count(&"automat")
	if guest_in <= 0.0 and not hidden and officer == null and raid_in > WARNING and guests.size() < slots + 1 and slots > 0:
		guest_in = 2.4
		var guest := Folk.new(Color.from_hsv(randf(), 0.55, 0.7), [&"", &"zylinder", &"muetze", &"tolle"].pick_random())
		add_child(guest)
		guest.position = Vector3(-10.2, 1.9, 4.2)
		guest.path = [Vector3(-8.0, 0, 4.2), Vector3(-7, 0, 4)]
		guest.data = {"piece": null, "rounds": 6 + randi() % 6, "wait": 0.0}
		guests.append(guest)
	for guest: Folk in guests.duplicate():
		if hidden or guest.walk(delta):
			continue
		_play(guest, delta)


func _route(guest: Folk, to: Vector2i) -> bool:
	grid.fill_solid_region(grid.region, false)
	for cell in factory.cells:
		if grid.region.has_point(cell):
			grid.set_point_solid(cell, true)
	var from := factory.cell_at(guest.position)
	if not grid.region.has_point(from) or grid.is_point_solid(to):
		return false
	grid.set_point_solid(from, false)
	var way := grid.get_id_path(from, to)
	if way.is_empty():
		return false
	for cell in way:
		guest.path.append(Vector3(cell.x, 0, cell.y))
	return true


func _play(guest: Folk, delta: float) -> void:
	var piece: Factory.Piece = guest.data["piece"] if is_instance_valid(guest.data["piece"]) else null
	if guest.data["rounds"] <= 0:
		if guest.data.has("leaving"):
			guests.erase(guest)
			guest.queue_free()
			return
		guest.data["leaving"] = true
		if not _route(guest, Vector2i(-7, 4)):
			guest.path = [Vector3(-7, 0, 4)]
		guest.path.append_array([Vector3(-8, 0, 4.2), Vector3(-10.2, 1.9, 4.2)])
		return
	guest.data["wait"] -= delta
	if guest.data["wait"] > 0.0:
		return
	if piece == null:
		guest.data["wait"] = 1.0
		var free: Array[Factory.Piece] = []
		for cell in factory.cells:
			var slot := factory.cells[cell]
			if slot.kind == &"automat" and not guests.any(func(other: Folk) -> bool: return is_same(other.data["piece"], slot)):
				free.append(slot)
		free.shuffle()
		for slot in free:
			if _route(guest, slot.ahead()):
				guest.data["piece"] = slot
				return
		return
	guest.face(piece.global_position)
	if piece.data["jam"]:
		guest.data["wait"] = 0.5
		return
	var label: Label3D = piece.data["glass"]
	label.modulate = Color(1.5, 1.4, 1.2)
	var loose := 0
	for item in items:
		if not item.held and item.global_position.distance_to(piece.global_position) < 1.6:
			loose += 1
	if loose > 14:
		label.text = "VOLL"
		guest.data["wait"] = 0.5
		return
	guest.data["wait"] = randf_range(1.3, 1.9)
	guest.data["rounds"] -= 1
	piece.data["arm"].rotation.x = 1.5
	label.text = "%d %d %d" % [randi() % 9 + 1, randi() % 9 + 1, randi() % 9 + 1]
	Kit.noise(self, "reel_stop_1", -12.0, 1.2)
	var luck := randf()
	if luck < 0.04 and clock > 40.0:
		label.text = "7 7 7"
		say("JACKPOT! Der Automat spuckt.")
		Kit.noise(self, "swell_big")
		guest.arms_up = true
		for i in 7:
			var coin := _coin()
			coin.global_position = piece.global_position + piece.forward() * 0.7 + Vector3(0, 1.0 + i * 0.15, 0)
			coin.linear_velocity = piece.forward() * randf_range(1, 4) + Vector3(randf_range(-1, 1), 3, randf_range(-1, 1))
	elif luck < 0.09 and clock > 60.0:
		piece.data["jam"] = true
		Kit.noise(self, "summer", -10.0)
	else:
		guest.arms_up = false
		var behind := piece.cell - Factory.WAYS[piece.way]
		var coin := _coin()
		factory.give(piece, coin, piece.way + 2)
		if not factory.cells.has(behind):
			coin.linear_velocity = -piece.forward() * randf_range(0.5, 1.6) + Vector3(randf_range(-0.5, 0.5), 0.5, randf_range(-0.5, 0.5))
		if randf() < 0.12:
			var talk := Kit.sign(guest, WISHES.pick_random(), Vector3(0, 2.1, 0), 0.17)
			talk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			get_tree().create_timer(1.6, false).timeout.connect(talk.queue_free)


func _raid(delta: float) -> void:
	if factory.count(&"automat") == 0 or stored < 4:
		return
	raid_in -= delta
	var loud := raid_in < WARNING or officer != null
	_alarm.light_energy = (7.0 if fmod(clock, 0.8) < 0.4 else 1.0) if loud else 0.0
	_alarm.light_color = Color(0.2, 0.35, 1.0) if fmod(clock, 1.6) < 0.8 else Color(1.0, 0.1, 0.1)
	if loud != _siren.playing:
		if loud:
			_siren.play()
			say("RAZZIA! Zum roten Hebel, und keine Münze liegen lassen!", 5.0)
		else:
			_siren.stop()
	if raid_in <= 0.0 and officer == null:
		officer = Folk.new(Color(0.1, 0.16, 0.4), &"kappe")
		officer.scale = Vector3.ONE * 1.2
		officer.pace = 2.3
		add_child(officer)
		officer.position = Vector3(-10.2, 1.9, 4.2)
		officer.path = [Vector3(-8.0, 0, 4.2), Vector3(-5.5, 0, 3.6), Vector3(0, 0, 3.4), Vector3(5.5, 0, 3.4), Vector3(6.2, 0, 0), Vector3(5, 0, -3), Vector3(0, 0, -3.4), Vector3(-5, 0, -2.6), Vector3(-6, 0, 2.5), Vector3(-7, 0, 4.2), Vector3(-10.2, 1.9, 4.2)]
		officer_paid = 0
		Kit.spot(officer, Vector3(0.3, 1.3, 0.4), Vector3(0.3, 0.2, 4), Color(0.95, 0.97, 1.0), 9.0, 9.0, 26.0)
	if officer == null:
		return
	if not officer.walk(delta) and officer.path.is_empty():
		officer.queue_free()
		officer = null
		raids += 1
		raid_in = RAID_EVERY
		say("Er ist weg. %s" % ("Nichts gefunden!" if officer_paid == 0 else "Das hat dich %d € gekostet." % officer_paid), 4.0)
		return
	if officer.position.y > 0.2:
		return
	if not hidden and not officer.data.has("shock"):
		officer.data["shock"] = true
		var fine := maxi(20, int(money * 0.5))
		fine = mini(fine, money)
		money -= fine
		officer_paid += fine
		say("ERWISCHT! Die Hälfte ist weg.", 4.0)
		Kit.noise(self, "whistle", 4.0)
	for item: Item in items.duplicate():
		if item.visible and not item.held and item.global_position.y < 0.45 and item.global_position.distance_to(officer.position) < 1.9:
			var fine := mini(10, money)
			money -= fine
			officer_paid += fine
			Kit.noise(self, "whistle", -6.0, 1.3)
			drop(item)


func pose() -> void:
	money = 700
	stored = 5
	step = 3
	for i in 4:
		factory.place(&"automat", Vector2i(-3 + i * 2, -1), 1)
	for x in range(-3, 7):
		factory.place(&"band", Vector2i(x, -2), 0)
	factory.place(&"waesche", Vector2i(7, -2), 3)
	factory.place(&"band", Vector2i(7, -3), 3)
	if "--razzia" in OS.get_cmdline_user_args():
		raid_in = 1.0
