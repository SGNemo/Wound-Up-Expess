extends ModuleView
## Die Bar: Hier schenkt die Ratte aus, liefert gefundene Knöpfe ab und
## verkauft Verbesserungen.

const SPOT := Vector3(-1.75, 0, -1.25)
const BEHIND := -1.37  ## da steht die Ratte, z
const REACH := Vector2(-2.45, -1.05)  ## so weit geht sie hinter der Theke hin und her, x
const TILL := -1.05  ## vor der Kasse

var _sim: UpgradeSim
var _mouse: MouseSim
var _keeper: Figure
var _cards: Dictionary[StringName, Button] = {}
var _names: Dictionary[StringName, Label] = {}
var _effects: Dictionary[StringName, Label] = {}
var _prices: Dictionary[StringName, Label] = {}
var _found := Hud.label("", 20, Hud.CREAM)
var _collect_button: Button
var _station: Station
var _calling := false
var _clock := 0.0
var _seen_bought := -1
var _walk: Walk  ## hinter der Theke unterwegs, null = steht
var _next_chore := 4.0


func setup(sim: SimModule) -> void:
	_sim = sim
	_mouse = simulation.get_module(&"mouse")
	_build_bar()
	_station = Station.new({
		"title": "Bar", "range_x": Vector2(-2.7, -0.35), "stand": Vector2(-1.75, 0.75), "facing": 180.0,
		"camera_from": Vector3(-1.75, 3.5, 6.6), "camera_at": Vector3(-1.75, 0.75, -0.3),
		"panel": _build_panel(), "primary": _press_collect,
	})
	stage.stations.append(_station)
	stage.ordered.connect(_pour_for)


## Eine Theke aus dem, was am Bahndamm lag.
func _build_bar() -> void:
	var wood := Color(0.36, 0.25, 0.18)
	var iron := Figures.IRON
	var bar := TinMesh.new()
	for i in 5:
		var plank := i % 2 == 0
		bar.box(Vector3(2.3, 0.18, 0.06), Color(0.45, 0.28, 0.19) if plank else Color(0.2, 0.3, 0.25), Vector3(0, 0.12 + i * 0.19, 0.6), Vector3(0, 0, [0.8, -0.6, 0.3, -0.9, 0.4][i]))
	for side: float in [-1.12, 1.12]:
		bar.box(Vector3(0.1, 0.98, 0.52), iron, Vector3(side, 0.49, 0.36))
	bar.box(Vector3(2.5, 0.08, 0.72), Color(0.42, 0.29, 0.2), Vector3(0, 1.0, 0.37), Vector3(0, 0, 0.6), TinMesh.Finish.WOOD)
	bar.box(Vector3(2.52, 0.03, 0.05), Figures.BRASS, Vector3(0, 0.99, 0.74), Vector3(0, 0, 0.6), TinMesh.Finish.METAL)
	# Regal aus Brettern
	bar.box(Vector3(2.2, 1.75, 0.04), wood.darkened(0.45), Vector3(0, 1.75, -0.72), Vector3.ZERO, TinMesh.Finish.WOOD)
	for side: float in [-1.1, 1.1]:
		bar.box(Vector3(0.07, 1.9, 0.32), wood, Vector3(side, 1.7, -0.58), Vector3.ZERO, TinMesh.Finish.WOOD)
	for row in 4:
		bar.box(Vector3(2.24, 0.045, 0.32), wood, Vector3(0, 1.1 + row * 0.5, -0.58), Vector3(0, 0, [0.4, -0.9, 0.7, 0][row]), TinMesh.Finish.WOOD)
	var glass: Array[Color] = [Color(0.3, 0.17, 0.07), Color(0.12, 0.2, 0.14), Color(0.35, 0.3, 0.22), Color(0.3, 0.08, 0.07), Color(0.2, 0.22, 0.24)]
	for row in 3:
		for i in 8:
			if (i * 5 + row * 3) % 7 < 2:
				continue  # ausgetrunken
			var x := (i - 3.5) * 0.26 + (row % 2) * 0.05
			var tall := 0.2 + ((i * 7 + row * 5) % 4) * 0.03
			var color := glass[(i * 3 + row * 2) % glass.size()]
			bar.cylinder(0.05, 0.05, tall, color, Vector3(x, 1.125 + row * 0.5 + tall / 2.0, -0.55), Vector3.ZERO, TinMesh.Finish.PLAIN, 10)
			bar.cylinder(0.045, 0.02, 0.06, color, Vector3(x, 1.155 + row * 0.5 + tall, -0.55), Vector3.ZERO, TinMesh.Finish.PLAIN, 10)
			bar.cylinder(0.018, 0.018, 0.08, color.lightened(0.15), Vector3(x, 1.22 + row * 0.5 + tall, -0.55), Vector3.ZERO, TinMesh.Finish.PLAIN, 8)
	bar.prop(preload("res://app/props/wine_bottles_01.res"), Vector3(-1.05, 1.045, 0.3), Vector3(0, 8, 0), 0.85, Color(0.36, 0.4, 0.27))
	bar.prop(preload("res://app/props/cashregister_01.res"), Vector3(0.8, 1.04, 0.35), Vector3(0, -12, 0), 0.72, Color(0.5, 0.42, 0.34))
	for x: float in [-0.28, 0.42]:
		bar.cylinder(0.04, 0.05, 0.11, Color(0.42, 0.4, 0.36), Vector3(x, 1.095, 0.5), Vector3.ZERO, TinMesh.Finish.METAL, 12)
	bar.build(stage.interior, SPOT)
	_keeper = Figure.new(&"barkeeper")
	_keeper.position = Vector3(SPOT.x + 0.1, 0, BEHIND)
	stage.interior.add_child(_keeper)
	_keeper.settle()
	var sign := Label3D.new()
	sign.text = "BAR"
	sign.font = Hud.FONT
	sign.font_size = 96
	sign.pixel_size = 0.0036
	sign.outline_size = 0
	sign.modulate = Color(1.0, 0.36, 0.16)
	sign.position = SPOT + Vector3(0.75, 2.78, -0.4)
	sign.rotation_degrees.z = -4.0
	stage.interior.add_child(sign)


func _build_panel() -> Control:
	var panel := Hud.panel()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	_found.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_found)
	_collect_button = Hud.button("Einsammeln", false)
	_collect_button.pressed.connect(_collect)
	top.add_child(_collect_button)
	rows.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for id in UpgradeSim.ALL:
		if not UpgradeSim.ALL[id].has("staff"):  # Personal stellt man an seinem Platz ein
			grid.add_child(_build_card(id))
	rows.add_child(grid)
	return panel


func _build_card(id: StringName) -> Button:
	var card := Hud.button("", false)
	card.name = String(id)
	card.custom_minimum_size = Vector2(282, 72)
	card.pressed.connect(func() -> void: submitted.emit(&"upgrades", &"buy", {"id": String(id)}))
	var name_label := Hud.label("", 19, Hud.CREAM)
	name_label.position = Vector2(14, 6)
	var effect := Hud.label("", 15, Hud.DIM)
	effect.position = Vector2(14, 29)
	var price := Hud.label("", 19, Hud.GOLD)
	price.position = Vector2(14, 47)
	for label: Label in [name_label, effect, price]:
		card.add_child(label)
	_cards[id] = card
	_names[id] = name_label
	_effects[id] = effect
	_prices[id] = price
	return card


func _collect() -> void:
	submitted.emit(&"mouse", &"collect", {})
	_keeper.perform(&"flip_coin")


func _press_collect() -> void:
	if Input.is_action_just_pressed(&"ui_accept"):
		_collect()


func refresh(delta: float) -> void:
	_clock += delta
	var pouch := _mouse.pouch(simulation)
	var affordable := false
	for id in _cards:
		if _sim.is_open(id) and not _sim.is_full(id) and stage.hud.visible_buttons() >= _sim.price(id):
			affordable = true
	# Der volle Beutel ruft auch, sonst sucht die Ratte umsonst.
	var calling := affordable or pouch >= int(_mouse.per_minute(simulation) * 60.0 * MouseSim.POUCH_HOURS)
	if calling != _calling:
		_calling = calling
		stage.hud.set_calling(_station, calling)
	if stage.openness > 0.0:
		_tend_bar(delta)
	if not _station.panel.visible:
		return
	_set_text(_found, "Die Ratte hat %s Knöpfe gefunden, %d pro Minute." % [Hud.number(pouch), roundi(_mouse.per_minute(simulation))])
	_collect_button.disabled = pouch <= 0
	for id in _cards:
		var level: int = _sim.levels.get(id, 0)
		var full := _sim.is_full(id)
		var rich := not full and _sim.is_open(id) and stage.hud.visible_buttons() >= _sim.price(id)
		_set_text(_names[id], "%s  %d/%d" % [UpgradeSim.ALL[id]["name"], level, UpgradeSim.ALL[id]["levels"]])
		_set_text(_effects[id], _effect(id, level, full))
		_set_text(_prices[id], "Fertig ausgebaut" if full else "braucht den zweiten Waggon" if not _sim.is_open(id) else "%s Knöpfe" % Hud.number(_sim.price(id)))
		_prices[id].modulate = Color.WHITE if rich or full else Color(0.65, 0.6, 0.62)
		_cards[id].disabled = not rich


## Kundschaft ansehen, Gekauftes über die Theke schieben, Knöpfe hinzählen.
func _tend_bar(delta: float) -> void:
	var bought := 0
	for level: int in _sim.levels.values():
		bought += level
	if bought != _seen_bought:
		if bought > _seen_bought and _seen_bought >= 0:
			_keeper.perform(&"serve")
		_seen_bought = bought
	if _walk != null:
		if not _walk.advance(delta):
			_walk = null
	elif _clock >= _next_chore and not _keeper.is_acting():
		_next_chore = _clock + randf_range(4.0, 13.0)
		_do_chore()
	if stage.active == _station and _walk == null and not _keeper.is_acting():
		_keeper.watch(stage.stoker.position + Vector3(0, 1.6, 0))
	_keeper.advance(delta)


## Was hinter einer Theke immer zu tun ist.
func _do_chore() -> void:
	var x := randf_range(REACH.x, REACH.y)
	_walk = Walk.new(_keeper)
	_walk.hurry = 0.8
	match randi() % 7:
		0, 1:  # Flaschen zurechtrücken, dann wieder nach vorn
			_walk.pause(Vector3(x, 0, BEHIND), 3.1, Vector3(x, 1.7, -2.4), &"reach_shelf")
			_walk.pause(Vector3(x, 0, BEHIND), 5.4, _across(x), &"pour")
		2:
			_walk.pause(Vector3(TILL, 0, BEHIND), 4.6, _across(TILL), &"count")
		3, 4:
			_walk.pause(Vector3(x, 0, BEHIND), 5.2, _across(x), &"wipe_bar")
		5:
			_walk.pause(Vector3(x, 0, BEHIND), 8.2, _across(x), &"polish")
		6:
			if stage.active == _station:
				_walk.pause(Vector3(x, 0, BEHIND), 3.5, _across(x), &"stretch")
			else:
				_walk.pause(Vector3(x, 0, BEHIND), 9.0, _across(x), &"doze")


## Ein Gast steht vor der Theke: hingehen, einschenken, hinschieben.
func _pour_for(place: Vector3) -> void:
	if stage.openness <= 0.0:
		return
	# Etwas zur Mitte versetzt, sonst steht der Gast genau davor.
	var x := move_toward(place.x, SPOT.x, 0.42)
	_walk = Walk.new(_keeper)
	_walk.hurry = 1.2
	_walk.pause(Vector3(x, 0, BEHIND), 5.3, place + Vector3(0, 1.4, 0), &"pour")
	_walk.pause(Vector3(x, 0, BEHIND), 2.5, place + Vector3(0, 1.4, 0), &"serve")


## In den Waggon hinein, über die Theke weg.
static func _across(x: float) -> Vector3:
	return Vector3(x, 1.3, 1.0)


func _effect(id: StringName, level: int, full: bool) -> String:
	var now := ""
	var next := ""
	match id:
		&"mouse":
			now = "%d" % roundi(MouseSim.PER_MINUTE * pow(MouseSim.GROWTH, level))
			next = "%d Knöpfe pro Minute" % roundi(MouseSim.PER_MINUTE * pow(MouseSim.GROWTH, level + 1))
		&"speed":
			now = _seconds(level)
			next = "%s s pro Dreh" % _seconds(level + 1)
		&"pressure":
			now = str(SlotSim.PRESSURE_FULL - SlotSim.PRESSURE_STEP * level)
			next = "%d Nieten bis Freispiele" % (SlotSim.PRESSURE_FULL - SlotSim.PRESSURE_STEP * (level + 1))
		&"stake":
			now = str(SlotSim.STAKES[SlotSim.START_STAKES + level - 1])
			next = "" if full else "%d Höchsteinsatz" % SlotSim.STAKES[SlotSim.START_STAKES + level]
		&"tickets":
			now = str(SlotSim.FREE_SPINS[0] + SlotSim.EXTRA_FREE_SPINS * level)
			next = "%d Freispiele" % (SlotSim.FREE_SPINS[0] + SlotSim.EXTRA_FREE_SPINS * (level + 1))
		&"seats":
			now = "%d %%" % roundi(100 + 100 * TripSim.SEAT_BONUS * level)
			next = "%d %% je Fahrt" % roundi(100 + 100 * TripSim.SEAT_BONUS * (level + 1))
		&"wagon":
			now = "Kurvenroulette an Bord" if full else "Kurvenroulette und mehr Platz"
			return now
		&"spots":
			now = str(TripSim.FRONT_SPOTS + 1 + level)
			next = "%d Stellplätze" % (TripSim.FRONT_SPOTS + 2 + level)
		&"chips":
			now = str(RouletteSim.CHIPS[RouletteSim.START_CHIPS + level - 1])
			next = "" if full else "%d je Chip am Roulette" % RouletteSim.CHIPS[RouletteSim.START_CHIPS + level]
	return "jetzt %s" % now if full else "%s, dann %s" % [now, next]


static func _seconds(level: int) -> String:
	return String.num((SlotSim.SPIN_USEC - SlotSim.FASTER_USEC * level) / 1e6, 1).replace(".", ",")


static func _set_text(target: Label, text: String) -> void:
	if target.text != text:
		target.text = text
