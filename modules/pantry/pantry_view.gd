extends ModuleView
## Das Vorratsregal neben der Bar. Seine zwölf Fächer sind die Fächer des Zettels: Was darin steht,
## ist der Vorrat, geviertelt. Käufe zeigen die Gäste selbst (trip_view.gd).

const SPOT := Vector3(-3.65, 0, -1.62)
const COLUMNS := 3
const CELL := Vector2(0.32, 0.44)
const FOOT := 0.12  ## Höhe des untersten Bodens
const STEPS := 4  ## so viele Dinge stehen in einem vollen Fach
const ICONS: Dictionary[StringName, int] = {&"drink": Hud.Icon.DRINK, &"food": Hud.Icon.FOOD, &"cards": Hud.Icon.CARDS}

var _sim: PantrySim
var _trip: TripSim
var _region: Region
var _upgrades: UpgradeSim
var _station: Station
var _calling := false
var _seen_revision := -1
var _seen_buttons := -1
var _goods: MeshInstance3D
var _shown: Array[Vector2i] = []  ## je Fach: Ware und Zahl der Dinge darin

var _head := Hud.label("", 19, Hud.CREAM)
var _rows: Dictionary[StringName, GoodRow] = {}
var _prices: Array[Button] = []
var _hint := Hud.label("", 17, Hud.DIM)
var _fill := Hud.button("", true)
var _deeper := TinCard.new(Vector2(274, 78))


func setup(sim: SimModule) -> void:
	_sim = sim
	_trip = simulation.get_module(&"trip")
	_region = simulation.regions[TripSim.REGION]
	_upgrades = simulation.get_module(&"upgrades")
	_build_shelf()
	_station = Station.new({
		"title": "Vorräte", "icon": Hud.Icon.PANTRY, "range_x": Vector2(-4.15, -3.1), "stand": Vector2(SPOT.x, 0.55), "facing": 180.0,
		"camera_from": Vector3(SPOT.x + 1.9, 2.6, 4.3), "camera_at": Vector3(SPOT.x + 0.35, 0.5, -0.8),
		"panel": _build_panel(), "primary": _press_fill, "open": _sim.is_known(simulation),
	})
	stage.stations.append(_station)


func _build_panel() -> Control:
	var panel := Hud.panel("Vorräte")
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 9)
	panel.add_child(rows)
	rows.add_child(_head)
	for good in PantrySim.GOODS:
		var row := GoodRow.new(good)
		row.changed.connect(func(change: int) -> void: submitted.emit(&"pantry", &"plan", {"good": String(good), "change": change}))
		_rows[good] = row
		rows.add_child(row)
	rows.add_child(Hud.rule())
	var prices := HBoxContainer.new()
	prices.add_theme_constant_override("separation", 8)
	prices.add_child(Hud.label("Preise", 19, Hud.CREAM))
	for level in PantrySim.PRICES.size():
		var choice := Hud.toggle(PantrySim.PRICES[level]["name"])
		choice.pressed.connect(func() -> void:
			submitted.emit(&"pantry", &"price", {"level": level})
			_write())
		_prices.append(choice)
		prices.add_child(choice)
	prices.add_child(_hint)
	rows.add_child(prices)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill.pressed.connect(_buy)
	bottom.add_child(_fill)
	_deeper.picture = 36
	_deeper.show_picture(Hud.ICONS, Hud.icon_region(Hud.Icon.PANTRY), Hud.GOLD)
	_deeper.pressed.connect(func() -> void: submitted.emit(&"upgrades", &"buy", {"id": "pantry"}))
	bottom.add_child(_deeper)
	rows.add_child(bottom)
	return panel


func _buy() -> void:
	submitted.emit(&"pantry", &"fill", {})


func _press_fill() -> void:
	if Input.is_action_just_pressed(&"ui_accept") and not _fill.disabled:
		_buy()


func refresh(_delta: float) -> void:
	var buttons := stage.hud.visible_buttons()
	if simulation.revision != _seen_revision or buttons != _seen_buttons:
		_seen_revision = simulation.revision
		_seen_buttons = buttons
		_station.open = _sim.is_known(simulation)
		var calling := _station.open and _is_out() and _can_restock(buttons)
		if calling != _calling:
			_calling = calling
			stage.hud.set_calling(_station, calling)
		_write()
	if stage.openness > 0.0:
		_stack_goods()


## Eine Ware vom Zettel ist ausverkauft.
func _is_out() -> bool:
	for good in PantrySim.GOODS:
		if _sim.plan[good] > 0 and _sim.stock[good] == 0:
			return true
	return false


## Das Geld reicht für mindestens ein Fach, sonst lohnt der Weg nicht.
func _can_restock(buttons: int) -> bool:
	return buttons >= _sim.depth(simulation) * _sim.cost(simulation, &"cards")


func _write() -> void:
	var buttons := stage.hud.visible_buttons()
	var route := _region.route(_trip.next_route())
	var wanted := PantrySim.demand(route, _region.guest_types)
	_head.text = "Was die Gäste kaufen. Prozente: Geschmack auf der Strecke „%s“." % route.name
	for good in PantrySim.GOODS:
		_rows[good].show_good(_sim, simulation, wanted[good])
	for level in _prices.size():
		_prices[level].set_pressed_no_signal(level == _sim.price_level)
	_hint.text = ["Alle kaufen.", "Jeder Zweite kauft, hält länger.", "Jeder Vierte kauft, hält ewig."][_sim.price_level]
	var bill := _sim.bill(simulation, _sim.missing(simulation))
	var now := _sim.bill(simulation, _sim.delivery(simulation))
	# Knöpfe aus einem laufenden Dreh sind noch geheim, bis dahin wartet die Taste.
	_fill.disabled = now <= 0 or now > buttons
	if bill <= 0:
		_fill.text = "Alles eingeräumt"
	elif now <= 0:
		_fill.text = "Auffüllen: %s Knöpfe" % Hud.number(bill)
	else:
		_fill.text = ("Auffüllen: %s Knöpfe" if now == bill else "Für %s Knöpfe auffüllen") % Hud.number(now)
	var full := _upgrades.is_full(&"pantry")
	var rich := not full and buttons >= _upgrades.price(&"pantry")
	var depth := _sim.depth(simulation)
	_deeper.show_text(UpgradeSim.ALL[&"pantry"]["name"], "Jetzt %d Stück je Fach" % depth if full else "%d › %d Stück je Fach" % [depth, depth * 2])
	_deeper.show_level(_upgrades.levels.get(&"pantry", 0), UpgradeSim.ALL[&"pantry"]["levels"])
	if full:
		_deeper.show_note("Fertig ausgebaut", Hud.GOLD)
	else:
		_deeper.show_price(_upgrades.price(&"pantry"), rich)
	_deeper.disabled = not rich


## Brettergestell aus dem, was am Bahndamm lag.
func _build_shelf() -> void:
	var wood := Color(0.33, 0.23, 0.16)
	var wide := COLUMNS * CELL.x + 0.05
	var rows := PantrySim.SHELVES / COLUMNS
	var high := FOOT + rows * CELL.y
	var shelf := TinMesh.new()
	shelf.box(Vector3(wide, high, 0.03), wood.darkened(0.5), Vector3(0, high / 2.0, -0.2), Vector3.ZERO, TinMesh.Finish.WOOD)
	for side: float in [-1.0, 1.0]:
		shelf.box(Vector3(0.06, high + 0.1, 0.42), wood, Vector3(side * wide / 2.0, (high + 0.1) / 2.0, 0), Vector3.ZERO, TinMesh.Finish.WOOD)
		shelf.box(Vector3(0.075, 0.05, 0.44), Figures.IRON, Vector3(side * wide / 2.0, 0.3, 0), Vector3.ZERO, TinMesh.Finish.METAL)
	for row in rows + 1:
		shelf.box(Vector3(wide, 0.035, 0.4), wood.lightened(0.04 * (row % 2)), Vector3(0, FOOT + row * CELL.y, 0), Vector3(0, 0, [0.5, -0.6, 0.3, -0.4, 0.2][row % 5]), TinMesh.Finish.WOOD)
	for column in range(1, COLUMNS):
		shelf.box(Vector3(0.025, high - FOOT, 0.36), wood.darkened(0.15), Vector3((column - COLUMNS / 2.0) * CELL.x, (high + FOOT) / 2.0, -0.01), Vector3.ZERO, TinMesh.Finish.WOOD)
	shelf.prop(preload("res://app/props/wooden_crate_02.res"), Vector3(-0.2, high + 0.02, 0), Vector3(0, 9, 0), 0.45, Color(0.5, 0.42, 0.34))
	shelf.build(stage.interior, SPOT)


## Räumt die Fächer neu ein, sobald sich eines sichtbar geändert hat.
func _stack_goods() -> void:
	var cells: Array[Vector2i] = []
	var depth := _sim.depth(simulation)
	for i in PantrySim.GOODS.size():
		var good: StringName = PantrySim.GOODS.keys()[i]
		var left := _sim.stock[good]
		for shelf in _sim.plan[good]:
			cells.append(Vector2i(i, ceili(clampf(float(left) / depth, 0.0, 1.0) * STEPS)))
			left -= depth
	if cells == _shown:
		return
	_shown = cells
	if _goods != null:
		_goods.queue_free()
		_goods = null
	var tin := TinMesh.new()
	var any := false
	for at in cells.size():
		var corner := Vector3((at % COLUMNS + 0.5 - COLUMNS / 2.0) * CELL.x, FOOT + 0.018 + (PantrySim.SHELVES / COLUMNS - 1 - at / COLUMNS) * CELL.y, 0.04)
		for thing in cells[at].y:
			any = true
			[_bottle, _tin_can, _card_box][cells[at].x].call(tin, corner, thing, at)
	if any:
		_goods = tin.build(stage.interior, SPOT)


static func _bottle(tin: TinMesh, corner: Vector3, thing: int, at: int) -> void:
	var glass: Color = [Color(0.3, 0.17, 0.07), Color(0.12, 0.22, 0.14), Color(0.32, 0.09, 0.07)][(at + thing) % 3]
	var foot := corner + Vector3([-0.09, 0.03, -0.03, 0.09][thing], 0, [0.07, 0.08, -0.06, -0.05][thing])
	tin.cylinder(0.042, 0.042, 0.2, glass, foot + Vector3(0, 0.1, 0), Vector3.ZERO, TinMesh.Finish.PLAIN, 10)
	tin.cylinder(0.016, 0.04, 0.06, glass, foot + Vector3(0, 0.23, 0), Vector3.ZERO, TinMesh.Finish.PLAIN, 10)
	tin.cylinder(0.016, 0.016, 0.07, glass.lightened(0.15), foot + Vector3(0, 0.29, 0), Vector3.ZERO, TinMesh.Finish.PLAIN, 8)
	tin.cylinder(0.044, 0.044, 0.08, Color(0.42, 0.34, 0.22), foot + Vector3(0, 0.1, 0), Vector3.ZERO, TinMesh.Finish.CLOTH, 10)


static func _tin_can(tin: TinMesh, corner: Vector3, thing: int, at: int) -> void:
	var label: Color = [Color(0.42, 0.13, 0.08), Color(0.4, 0.29, 0.1), Color(0.17, 0.24, 0.18)][(at + thing / 2) % 3]
	var foot := corner + Vector3([-0.075, 0.07, -0.06, 0.075][thing], 0.155 if thing > 1 else 0.0, [0.05, 0.06, 0.04, 0.05][thing])
	tin.cylinder(0.064, 0.064, 0.15, Color(0.45, 0.42, 0.38), foot + Vector3(0, 0.075, 0), Vector3.ZERO, TinMesh.Finish.METAL, 14)
	tin.cylinder(0.066, 0.066, 0.09, label, foot + Vector3(0, 0.075, 0), Vector3.ZERO, TinMesh.Finish.CLOTH, 14)


static func _card_box(tin: TinMesh, corner: Vector3, thing: int, at: int) -> void:
	var color: Color = [Color(0.38, 0.07, 0.05), Color(0.1, 0.16, 0.2), Color(0.38, 0.28, 0.12)][(at + thing) % 3]
	var middle := corner + Vector3(0, 0.04 + thing * 0.076, 0.04)
	var turn := Vector3(0, [4.0, -7.0, 9.0, -3.0][(thing + at) % 4], 0)
	tin.box(Vector3(0.22, 0.072, 0.17), color, middle, turn, TinMesh.Finish.WOOD)
	tin.box(Vector3(0.07, 0.045, 0.175), Color(0.45, 0.38, 0.27), middle, turn, TinMesh.Finish.CLOTH)


## Eine Ware: Vorrat, Preise, Geschmack der Strecke und ihre Fächer.
class GoodRow:
	extends HBoxContainer
	signal changed(change: int)

	var _bar := Hud.bar(190, 14)
	var _amount := Hud.label("", 17, Hud.CREAM)
	var _taste := Hud.label("", 21, Hud.GOLD, true)
	var _trade := Hud.label("", 17, Hud.DIM)
	var _shelves := Hud.label("", 19, Hud.CREAM)
	var _less := Hud.button("−", false)
	var _more := Hud.button("+", false)

	func _init(good: StringName) -> void:
		add_theme_constant_override("separation", 12)
		add_child(Hud.icon(ICONS[good], 32, Hud.GOLD))
		_add(Hud.label(PantrySim.GOODS[good]["name"], 20, Hud.CREAM), 92)
		_add(_taste, 58)
		var level := VBoxContainer.new()
		level.alignment = BoxContainer.ALIGNMENT_CENTER
		level.add_theme_constant_override("separation", 3)
		level.add_child(_bar)
		level.add_child(_amount)
		_add(level, 230)
		_add(_trade, 178)
		_add(_shelves, 78)
		_less.name = "weniger-%s" % good
		_more.name = "mehr-%s" % good
		_less.tooltip_text = "Ein Fach weniger"
		_more.tooltip_text = "Ein Fach mehr"
		_less.pressed.connect(func() -> void: changed.emit(-1))
		_more.pressed.connect(func() -> void: changed.emit(1))
		_add(_less, 40)
		_add(_more, 40)

	func _add(part: Control, wide: float) -> void:
		part.custom_minimum_size.x = wide
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(part)

	func show_good(sim: PantrySim, simulation: Simulation, taste: float) -> void:
		var good: StringName = PantrySim.GOODS.keys()[get_index() - 1]
		var room := sim.room(simulation, good)
		var stock := sim.stock[good]
		_bar.max_value = maxi(room, 1)
		_bar.value = mini(stock, room)
		_taste.text = "%d %%" % roundi(taste * 100.0)
		_amount.text = "%s von %s%s" % [Hud.number(stock), Hud.number(room), _lasts(sim, good, stock)]
		_trade.text = "kostet %s, bringt %s" % [Hud.number(sim.cost(simulation, good)), Hud.number(sim.price(simulation, good))]
		_shelves.text = "%d %s" % [sim.plan[good], "Fach" if sim.plan[good] == 1 else "Fächer"]
		_less.disabled = sim.plan[good] == 0
		_more.disabled = sim.free_shelves() == 0

	static func _lasts(sim: PantrySim, good: StringName, stock: int) -> String:
		if stock == 0:
			return ", ausverkauft"
		if sim.pace.get(good, 0) < 500:
			return ""
		var trips := roundi(stock * 1000.0 / sim.pace[good])
		return ", keine Fahrt mehr" if trips == 0 else ", noch eine Fahrt" if trips == 1 else ", noch %d Fahrten" % trips
