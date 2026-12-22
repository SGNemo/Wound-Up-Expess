extends ModuleView
## Die Bar: Hier schenkt die Staubmaus aus, liefert gefundene Knöpfe ab und
## verkauft Verbesserungen.

const SPOT := Vector3(-1.75, 0, -1.25)

var _sim: UpgradeSim
var _mouse: MouseSim
var _keeper: Node3D
var _cards: Dictionary[StringName, Button] = {}
var _names: Dictionary[StringName, Label] = {}
var _effects: Dictionary[StringName, Label] = {}
var _prices: Dictionary[StringName, Label] = {}
var _found := Hud.label("", 20, Hud.CREAM)
var _collect_button: Button
var _station: Station
var _calling := false
var _clock := 0.0


func setup(sim: SimModule) -> void:
	_sim = sim
	_mouse = simulation.get_module(&"mouse")
	_build_bar()
	_station = Station.new({
		"title": "Bar", "range_x": Vector2(-2.95, -0.35), "stand": Vector2(-1.75, 0.75), "facing": 180.0,
		"camera_from": Vector3(-1.75, 3.5, 6.6), "camera_at": Vector3(-1.75, 0.75, -0.3),
		"panel": _build_panel(), "primary": _press_collect,
	})
	stage.stations.append(_station)


func _build_bar() -> void:
	var black := Color(0.04, 0.032, 0.045)
	var wood := Color(0.13, 0.045, 0.04)
	var gold := Figures.GOLD
	var bar := TinMesh.new()
	bar.box(Vector3(2.3, 0.95, 0.5), wood, Vector3(0, 0.475, 0.35))
	bar.box(Vector3(2.5, 0.07, 0.7), black, Vector3(0, 0.985, 0.37))
	bar.box(Vector3(2.52, 0.03, 0.72), gold, Vector3(0, 0.94, 0.37), Vector3.ZERO, TinMesh.Finish.METAL)
	bar.cylinder(0.025, 0.025, 2.3, gold, Vector3(0, 0.2, 0.72), Vector3(0, 0, 90), TinMesh.Finish.METAL)
	for i in 5:
		bar.box(Vector3(0.36, 0.6, 0.02), Color(0.27, 0.02, 0.06), Vector3((i - 2) * 0.45, 0.55, 0.605))
	# Regal mit Flaschen
	bar.box(Vector3(2.3, 1.7, 0.08), black, Vector3(0, 1.75, -0.72))
	var glass: Array[Color] = [Color(0.45, 0.2, 0.04), Color(0.05, 0.25, 0.16), Color(0.4, 0.03, 0.08), Color(0.6, 0.45, 0.2), Color(0.1, 0.12, 0.35)]
	for row in 3:
		bar.box(Vector3(2.3, 0.035, 0.26), gold, Vector3(0, 1.12 + row * 0.52, -0.58), Vector3.ZERO, TinMesh.Finish.METAL)
		for i in 9:
			var x := (i - 4) * 0.24 + (row % 2) * 0.05
			var tall := 0.22 + ((i * 7 + row * 5) % 4) * 0.035
			var color := glass[(i * 3 + row * 2) % glass.size()]
			bar.cylinder(0.06, 0.06, tall, color, Vector3(x, 1.14 + row * 0.52 + tall / 2.0, -0.58))
			bar.cylinder(0.022, 0.022, 0.1, color.lightened(0.2), Vector3(x, 1.18 + row * 0.52 + tall, -0.58))
	# Gläser auf der Theke
	for x: float in [-0.85, -0.68, 0.8]:
		bar.cylinder(0.012, 0.012, 0.12, Figures.STEEL, Vector3(x, 1.08, 0.45))
		bar.cylinder(0.01, 0.075, 0.1, Color(0.75, 0.55, 0.3), Vector3(x, 1.18, 0.45))
	bar.build(stage.interior, SPOT)
	_keeper = Node3D.new()
	_keeper.position = SPOT + Vector3(0.15, 0, -0.15)
	stage.interior.add_child(_keeper)
	Figures.dust_mouse().build(_keeper)
	var sign := Label3D.new()
	sign.text = "BAR"
	sign.font = Hud.FONT
	sign.font_size = 96
	sign.pixel_size = 0.0045
	sign.outline_size = 0
	sign.modulate = Color(1.0, 0.25, 0.4)
	sign.position = SPOT + Vector3(0, 2.86, -0.6)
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
		grid.add_child(_build_card(id))
	rows.add_child(grid)
	return panel


func _build_card(id: StringName) -> Button:
	var card := Hud.button("", false)
	card.name = String(id)
	card.custom_minimum_size = Vector2(282, 78)
	card.pressed.connect(func() -> void: submitted.emit(&"upgrades", &"buy", {"id": String(id)}))
	var name_label := Hud.label("", 19, Hud.CREAM)
	name_label.position = Vector2(14, 9)
	var effect := Hud.label("", 15, Hud.DIM)
	effect.position = Vector2(14, 33)
	var price := Hud.label("", 19, Hud.GOLD)
	price.position = Vector2(14, 52)
	for label: Label in [name_label, effect, price]:
		card.add_child(label)
	_cards[id] = card
	_names[id] = name_label
	_effects[id] = effect
	_prices[id] = price
	return card


func _collect() -> void:
	submitted.emit(&"mouse", &"collect", {})


func _press_collect() -> void:
	if Input.is_action_just_pressed(&"ui_accept"):
		_collect()


func refresh(delta: float) -> void:
	_clock += delta
	var pouch := _mouse.pouch(simulation)
	var affordable := false
	for id in UpgradeSim.ALL:
		if not _sim.is_full(id) and stage.hud.visible_buttons() >= _sim.price(id):
			affordable = true
	# Der volle Beutel ruft auch, sonst sucht die Maus umsonst.
	var calling := affordable or pouch >= int(_mouse.per_minute(simulation) * 60.0 * MouseSim.POUCH_HOURS)
	if calling != _calling:
		_calling = calling
		stage.hud.set_calling(_station, calling)
	if stage.openness > 0.0:
		_keeper.rotation = Vector3(0, sin(_clock * 0.7) * 0.35, sin(_clock * 1.4) * 0.03)
	if not _station.panel.visible:
		return
	_set_text(_found, "Die Staubmaus hat %s Knöpfe gefunden, %d pro Minute." % [Hud.number(pouch), roundi(_mouse.per_minute(simulation))])
	_collect_button.disabled = pouch <= 0
	for id in _cards:
		var level: int = _sim.levels.get(id, 0)
		var full := _sim.is_full(id)
		var rich := not full and stage.hud.visible_buttons() >= _sim.price(id)
		_set_text(_names[id], "%s  %d/%d" % [UpgradeSim.ALL[id]["name"], level, UpgradeSim.ALL[id]["levels"]])
		_set_text(_effects[id], _effect(id, level, full))
		_set_text(_prices[id], "Fertig ausgebaut" if full else "%s Knöpfe" % Hud.number(_sim.price(id)))
		_prices[id].modulate = Color.WHITE if rich or full else Color(0.65, 0.6, 0.62)
		_cards[id].disabled = not rich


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
	return "jetzt %s" % now if full else "%s, dann %s" % [now, next]


static func _seconds(level: int) -> String:
	return String.num((SlotSim.SPIN_USEC - SlotSim.FASTER_USEC * level) / 1e6, 1).replace(".", ",")


static func _set_text(target: Label, text: String) -> void:
	if target.text != text:
		target.text = text
