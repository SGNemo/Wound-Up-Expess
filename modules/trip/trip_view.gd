extends ModuleView
## Fahrgäste im Waggon, das Sparschwein mit dem Schlüssel, Fahrplan und Meldungen.

const SPOTS: Array[float] = [1.17, 3.63, -0.75, 1.95, 4.65]  ## Mitte je Stellplatz im eigenen Waggon
const AISLE_Z := 0.95
const DOOR := Vector3(10.5, 0, AISLE_Z)
const AISLE := Vector2(0.45, 1.65)  ## Grenzen des Gangs in z
const STOVE := Vector3(8.6, 0.75, -0.95)
const STOVE_STAND := Vector3(8.55, 0, -0.15)
const BAR_STANDS: Array[Vector3] = [Vector3(-1.15, 0, -0.08), Vector3(-2.3, 0, -0.08)]
const KEEPER := Vector3(-1.7, 1.45, -1.37)  ## da steht ungefähr die Ratte
const BIG_SLOT := Vector3(-4.8, 1.4, -1.0)
const ERRAND_EVERY := Vector2(9.0, 24.0)  ## Sekunden, bis im selben Waggon wieder jemand aufsteht
const STAY_BEFORE_STOP := 16.0  ## so kurz vor dem Halt steht keiner mehr auf

var _trip: TripSim
var _region: Region
var _seats: Array[Passenger] = []  ## je Platz, null = frei
var _leaving: Array[Passenger] = []
var _tables: Array[GuestTable] = []  ## je Stellplatz, null = noch leer
var _shown_games: Array[StringName] = []
var _edge_rows: Dictionary[int, EdgeRow] = {}  ## je Stellplatz
var _edge_signs: Array[EdgeSign] = []
var _tarps: Array[Node3D] = []  ## je Stellplatz, was dort liegt, bevor er gekauft ist
var _key: Node3D
var _station: Station
var _calling := false
var _clock := 0.0
var _crowd: PlatformCrowd
var _train: TrainSim
var _pull := 0.0  ## geglättete Beschleunigung, 1 = Anfahren
var _last_speed := 0.0
var _next_errand: Array[float] = [6.0, 9.0]  ## je Waggon

var _seen_phase: TripSim.Phase
var _seen_stop := 0
var _seen_trips := 0
var _seen_revision := -1
var _aboard := 0
var _moves_here := ""  ## wer an diesem Halt ein- und aussteigt

var _speech: Label
var _depart_button: Button
var _rule_button: Button
var _route_row := HBoxContainer.new()
var _cards: Dictionary[StringName, RouteCard] = {}
var _table_stations: Array[Station] = []
var _table_hints: Array[Label] = []
var _place_buttons: Array[Dictionary] = []  ## {"button", "spot", "game"}
var _goal_box := VBoxContainer.new()
var _goal_label := Hud.label("", 20, Hud.CREAM)
var _goal_bar := Hud.bar(372, 14)
var _route: RouteStrip
var _travel := VBoxContainer.new()
var _route_label := Hud.label("", 20, Hud.CREAM)
var _time := Hud.label("", 23, Hud.GOLD, true)
var _people := Hud.label("", 17, Hud.DIM)
var _aboard_row := HBoxContainer.new()  ## Boni, die gerade mitfahren
var _shown_boni: Array[StringName] = []
var _bonus_panel := BonusPanel.new()
var _bonus_props := BonusProps.new()


func setup(sim: SimModule) -> void:
	_trip = sim
	_train = simulation.get_module(&"train")
	_region = simulation.regions[TripSim.REGION]
	_tables.resize(TripSim.MAX_SPOTS)
	_tarps.resize(TripSim.MAX_SPOTS)
	_shown_games.resize(TripSim.MAX_SPOTS)
	_shown_games.fill(&"?")
	_seats.resize(TripSim.MAX_SPOTS * TripSim.SEATS)
	_furnish()
	_build_piggy()
	_build_top()
	_station = Station.new({
		"title": "Sparschwein", "icon": Hud.Icon.PIGGY, "range_x": Vector2(8.25, 12.0), "stand": Vector2(8.35, 0.7), "facing": 105.0,
		"camera_from": Vector3(8.8, 2.9, 6.0), "camera_at": Vector3(9.0, 0.85, -0.4),
		"panel": _build_panel(), "primary": _press_depart,
	})
	stage.stations.append(_station)
	stage.stirred.connect(_turn_heads)
	_add_table_station("Tische vorn", Vector2(-0.35, 4.75), 2.4, range(TripSim.FRONT_SPOTS))
	_add_table_station("Tische hinten", Vector2(-2.35, 5.9), 1.95, range(TripSim.FRONT_SPOTS, TripSim.MAX_SPOTS))
	stage.interior.add_child(_bonus_props)
	for spot in TripSim.MAX_SPOTS:
		var sign := EdgeSign.new()
		sign.position = Vector3(SPOTS[spot], 2.4, -1.5)
		_home(spot).add_child(sign)
		_edge_signs.append(sign)
	_crowd = PlatformCrowd.new(simulation)
	add_child(_crowd)
	_remember()
	_show_boni()
	_seat_guests(true)


func _home(spot: int) -> Node3D:
	return stage.interior if spot < TripSim.FRONT_SPOTS else stage.back_interior


## Stellt auf jeden Stellplatz, was die Simulation dort vorsieht.
func _furnish() -> void:
	for spot in TripSim.MAX_SPOTS:
		var game := _trip.tables[spot] if spot < _trip.spots(simulation) else &""
		if game == _shown_games[spot]:
			continue
		_shown_games[spot] = game
		if _tables[spot] != null:
			_tables[spot].queue_free()
			_tables[spot] = null
		if _tarps[spot] != null:
			_tarps[spot].queue_free()
			_tarps[spot] = null
		if game == &"":
			_tarps[spot] = _build_tarp(spot)
			continue
		var table := ModuleRegistry.create_table(game)
		table.position.x = SPOTS[spot]
		_home(spot).add_child(table)
		table.build(spot)
		_tables[spot] = table


## Gerümpel unter einer Plane: Hier passt noch ein Tisch hin.
func _build_tarp(spot: int) -> Node3D:
	var junk := TinMesh.new()
	var cloth := Color(0.27, 0.25, 0.2)
	junk.prop(preload("res://app/props/wooden_crate_02.res"), Vector3(-0.35, 0.02, -1.35), Vector3(0, 80, 0), 1.0)
	junk.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(0.5, 0.02, -1.3), Vector3(0, -14, 0), 1.0)
	junk.tube([[Vector3(0, 0.02, -1.35), 1.02, 0.55], [Vector3(0, 0.38, -1.38), 0.9, 0.46], [Vector3(-0.05, 0.72, -1.42), 0.66, 0.34], [Vector3(-0.1, 0.84, -1.44), 0.3, 0.16], [Vector3(-0.1, 0.86, -1.44), 0.01, 0.01]], cloth, TinMesh.Finish.CLOTH, 0.1, 0.13, Vector3.ZERO, Vector3.ZERO, 30)
	return junk.build(_home(spot), Vector3(SPOTS[spot], 0, 0), spot * 9.0 - 20.0)


func _build_piggy() -> void:
	var corner := Vector3(9.65, 0, -1.05)
	var pedestal := TinMesh.new()
	pedestal.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(0, 0.02, 0), Vector3(0, 4, 0), 1.5)
	pedestal.box(Vector3(1.2, 0.05, 0.8), Color(0.34, 0.24, 0.17), Vector3(0, 0.56, 0.02), Vector3(0, -3, 0), TinMesh.Finish.WOOD)
	pedestal.build(stage.interior, corner)
	Figures.piggy_bank().build(stage.interior, corner + Vector3(0, 0.58, 0), -32.0)
	_key = Node3D.new()
	_key.position = Vector3(9.25, 0, -0.05)
	stage.interior.add_child(_key)
	Figures.key().build(_key, Vector3(0, 0.12, 0), 20.0).scale = Vector3.ONE * 1.2


func _build_panel() -> Control:
	var panel := Hud.panel("Sparschwein")
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	_speech = Hud.label("", 21, Hud.CREAM)
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.custom_minimum_size.x = 560
	rows.add_child(_speech)
	_route_row.add_theme_constant_override("separation", 8)
	rows.add_child(_route_row)
	var group := ButtonGroup.new()
	for route in _region.routes:
		var card := RouteCard.new(route.name)
		card.button_group = group
		card.pressed.connect(func() -> void: submitted.emit(&"trip", &"route", {"id": String(route.id)}))
		_route_row.add_child(card)
		card.name = String(route.id)
		_cards[route.id] = card
	var below := HBoxContainer.new()
	below.alignment = BoxContainer.ALIGNMENT_CENTER
	below.add_theme_constant_override("separation", 12)
	_rule_button = Hud.button("", false)
	_rule_button.custom_minimum_size.x = 340
	_rule_button.pressed.connect(func() -> void: submitted.emit(&"trip", &"rule", {"only_fitting": not _trip.only_fitting}))
	below.add_child(_rule_button)
	_depart_button = Hud.button("", true)
	_depart_button.pressed.connect(_depart)
	below.add_child(_depart_button)
	rows.add_child(below)
	return panel


## Hier wird umgebaut: je Stellplatz im Waggon ein Spiel.
func _add_table_station(title: String, range_x: Vector2, middle: float, spots: Array) -> void:
	var panel := Hud.panel(title)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var hint := Hud.label("", 20, Hud.CREAM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(hint)
	_table_hints.append(hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	rows.add_child(row)
	for spot: int in spots:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		var name := Hud.label("Stellplatz %d" % (spot + 1), 17, Hud.DIM)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(name)
		var choices := HBoxContainer.new()
		choices.add_theme_constant_override("separation", 6)
		var group := ButtonGroup.new()
		for game: StringName in simulation.games:
			var choice := Hud.toggle(simulation.games[game].title)
			choice.button_group = group
			choice.pressed.connect(func() -> void: submitted.emit(&"trip", &"place", {"spot": spot, "game": String(game)}))
			choices.add_child(choice)
			_place_buttons.append({"button": choice, "spot": spot, "game": game})
		box.add_child(choices)
		_edge_rows[spot] = EdgeRow.new()
		_edge_rows[spot].chosen.connect(func(level: int) -> void: submitted.emit(&"trip", &"edge", {"spot": spot, "level": level}))
		box.add_child(_edge_rows[spot])
		row.add_child(box)
	var station := Station.new({
		"title": title, "icon": Hud.Icon.TABLES, "back": spots[0] >= TripSim.FRONT_SPOTS, "range_x": range_x, "stand": Vector2(middle if spots[0] < TripSim.FRONT_SPOTS else 0.6, 1.25), "facing": 180.0,
		"camera_from": Vector3(middle, 3.5, 8.6), "camera_at": Vector3(middle, 0.75, -0.5),
		"panel": panel, "primary": func() -> void: pass,
	})
	_table_stations.append(station)
	stage.stations.append(station)


func _build_top() -> void:
	var plate := Hud.panel()
	var rows := VBoxContainer.new()
	plate.add_child(rows)
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_bar.max_value = TripSim.FIRST_DEPARTURE_PRICE
	_goal_box.add_child(_goal_label)
	_goal_box.add_child(_goal_bar)
	rows.add_child(_goal_box)
	rows.add_child(_travel)
	var top := HBoxContainer.new()
	_route_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_route_label)
	top.add_child(_time)
	_travel.add_child(top)
	_route = RouteStrip.new()
	_travel.add_child(_route)
	var below := HBoxContainer.new()
	below.custom_minimum_size.y = 32
	below.add_theme_constant_override("separation", 8)
	below.add_child(Hud.icon(Hud.Icon.GUEST, 20))
	_people.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	below.add_child(_people)
	_aboard_row.add_theme_constant_override("separation", 6)
	below.add_child(_aboard_row)
	_travel.add_child(below)
	stage.hud.corner.add_theme_constant_override("separation", 20)
	stage.hud.corner.add_child(plate)
	stage.hud.corner.add_child(_bonus_panel)
	_bonus_panel.chosen.connect(func(id: StringName) -> void: submitted.emit(&"trip", &"bonus", {"id": String(id)}))


## Leertaste: nur ein frischer Druck, sonst führe man beim Festhalten versehentlich los.
func _press_depart() -> void:
	if Input.is_action_just_pressed(&"ui_accept"):
		_depart()


func _depart() -> void:
	if _trip.can_depart(simulation):
		submitted.emit(&"trip", &"depart", {})


func refresh(delta: float) -> void:
	_clock += delta
	if simulation.revision != _seen_revision:
		_seen_revision = simulation.revision
		_react()
		_write_panel()
	_update_top()
	var ready := _trip.can_depart(simulation) and stage.hud.hidden_buttons == 0
	var needed := ready and _trip.phase_end_usec == SimModule.NEVER
	if needed != _calling:
		_calling = needed
		stage.hud.set_calling(_station, needed)
	_depart_button.disabled = not ready
	if maxf(stage.openness, stage.back_openness) > 0.0:
		_feel_ride(delta)
		for wagon in 2:
			if (stage.back_openness if wagon else stage.openness) > 0.0:
				_send_on_errand(wagon)
		_move_guests(delta)
	_crowd.refresh(delta)
	for spot in _tables.size():
		if _tables[spot] != null and (stage.openness if spot < TripSim.FRONT_SPOTS else stage.back_openness) > 0.0:
			_tables[spot].refresh(_clock, _players(spot))


## Vergleicht mit dem zuletzt gezeigten Stand. Nach langer Pause zählt nur das Neueste.
func _react() -> void:
	var before := _aboard
	if _trip.trips_done != _seen_trips and _trip.phase == TripSim.Phase.WAITING:
		stage.hud.announce("Fahrt beendet", "%s waren an Bord. +%s Knöpfe" % [_guests(_trip.guests_carried), Hud.number(_trip.last_income)])
	elif _trip.phase != _seen_phase or _trip.stop_index != _seen_stop:
		if _trip.phase == TripSim.Phase.AT_STOP:
			var stayed := _seats.filter(func(seat: Passenger) -> bool: return seat != null and _trip.guests.has(seat.guest)).size()
			# Der Zug hält jede Minute, darum steht das nur in der Tafel und nicht als große Meldung da.
			_moves_here = "%s, %s" % [
				_moves(before - stayed, "steigt aus", "steigen aus"),
				_moves(_trip.guests.size() - stayed, "steigt ein", "steigen ein"),
			]
		elif _trip.phase == TripSim.Phase.DRIVING and _trip.stop_index == 0:
			var first := _trip.trips_done == 0
			stage.hud.announce("Die erste Abfahrt!" if first else "Abfahrt!", "%s an Bord" % _guests(_trip.guests.size()))
			# Nah an der Lok: Der Schlüssel dreht sich, der Zug fährt an.
			stage.play_shot(Vector3(7.6, 2.9, 10.6), 11.0 if first else 6.0)
	_show_boni()
	_furnish()
	_seat_guests(maxf(stage.openness, stage.back_openness) <= 0.0)
	_key.visible = not _trip.unlocked
	_remember()


func _show_boni() -> void:
	var offer := _trip.offer
	_bonus_panel.show_offer(offer, &"" if offer.is_empty() else _trip.default_bonus(), _trip.stops(simulation)[_trip.stop_index].name)
	stage.hud.corner_taken = _bonus_panel.visible
	if _shown_boni == _trip.boni:
		return
	_shown_boni = _trip.boni.duplicate()
	_bonus_props.show_boni(_shown_boni)
	for old in _aboard_row.get_children():
		old.queue_free()
	for id in _shown_boni:
		_aboard_row.add_child(BonusPanel.icon(id, 32))


## Bleibt vom Angebot noch übrig, 1 bis 0: Es gilt bis zur Ankunft am nächsten Halt.
func _offer_left() -> float:
	var stop := _trip.stops(simulation)[_trip.stop_index]
	var length := (stop.dwell_seconds + stop.leg_seconds) * 1e6
	var left := float(_trip.phase_end_usec - simulation.now_usec)
	if _trip.phase == TripSim.Phase.AT_STOP:
		left += stop.leg_seconds * 1e6
	return clampf(left / length, 0.0, 1.0)


func _remember() -> void:
	_seen_phase = _trip.phase
	_seen_stop = _trip.stop_index
	_seen_trips = _trip.trips_done
	_aboard = _trip.guests.size()


static func _guests(count: int) -> String:
	return "Ein Gast" if count == 1 else "%d Gäste" % count


static func _moves(count: int, one: String, many: String) -> String:
	return "%s %s" % ["niemand" if count == 0 else "einer" if count == 1 else str(count), many if count > 1 else one]


func _write_panel() -> void:
	var waiting := _trip.phase == TripSim.Phase.WAITING
	var plannable := _trip.can_plan(simulation)
	_depart_button.visible = waiting
	_route_row.visible = _trip.unlocked and plannable
	_rule_button.visible = _trip.unlocked
	_rule_button.text = "Einstieg: nur wer sein Spiel findet" if _trip.only_fitting else "Einstieg: alle dürfen mit"
	if not _trip.unlocked:
		_speech.text = "„Den Schlüssel? Gern. Für %s Knöpfe.“" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE)
		_depart_button.text = "Schlüssel auslösen und losfahren"
	elif waiting:
		_speech.text = "„%s, %s Knöpfe.%s“" % [_guests(_trip.guests_carried), Hud.number(_trip.last_income), _complaint()]
		_depart_button.text = "Aufziehen und losfahren"
	elif not plannable:
		_speech.text = "„Augen auf die Gäste. Die Knöpfe zähle ich am Ende der Fahrt.“"
	elif _trip.planned_route != &"":
		_speech.text = "„Gut, ab der nächsten Fahrt: %s. Kurt stellt die Weiche am Ziel.“" % _region.route(_trip.planned_route).name
	else:
		_speech.text = "„Wohin danach? Such dir was aus, Kurt stellt die Weiche am Ziel.“"
	for route in _region.routes:
		_cards[route.id].show_route(_demand(route), _places(), _fit(route), route.id == _trip.rush, _trip.records.get(route.id, -1), route.id == _trip.next_route())

	var games := _trip.games(simulation)
	var plural := games.size() > 1 or TripSim.has_edges(simulation)
	for spot in TripSim.MAX_SPOTS:
		_edge_rows[spot].show_edge(simulation, spot, plannable)
		_edge_signs[spot].visible = TripSim.has_edges(simulation) and spot < _trip.spots(simulation)
		_edge_signs[spot].show_edge(simulation.games[_trip.tables[spot]], _trip.edges[spot])
	for station in _table_stations:
		station.open = plural and (not station.back or _trip.spots(simulation) > TripSim.FRONT_SPOTS)
	for entry in _place_buttons:
		var button: Button = entry["button"]
		var spot: int = entry["spot"]
		(button.get_parent().get_parent() as Control).visible = spot < _trip.spots(simulation)
		button.set_pressed_no_signal(_trip.next_tables()[spot] == entry["game"])
		# Nicht sperren: Eine gesperrte Taste zeigt nicht mehr, was dort steht.
		button.mouse_filter = Control.MOUSE_FILTER_STOP if plannable else Control.MOUSE_FILTER_IGNORE
		button.modulate.a = 1.0 if plannable else 0.6
		button.visible = games.has(entry["game"])
	var route := _region.route(_trip.next_route())
	for hint in _table_hints:
		if not plannable:
			hint.text = "Umbauen geht nur, wenn der Zug steht."
		elif waiting:
			hint.text = "%s: %s" % [route.name, _wishes(route)]
		else:
			hint.text = "%s: %s%s" % [route.name, _wishes(route), ". Kurt baut am Ziel um." if not _trip.planned_tables.is_empty() or not _trip.planned_edges.is_empty() else ""]


## Was das Sparschwein nach der Fahrt zu meckern hat: der knappste Platz.
func _complaint() -> String:
	var worst := &""
	for game in _trip.missed:
		if _trip.missed[game] > _trip.missed.get(worst, 0):
			worst = game
	if worst == &"":
		return " Aufziehen, weiterfahren!"
	var count := _trip.missed[worst]
	return " %s keinen Platz am %s." % ["Einer fand" if count == 1 else "%d fanden" % count, "Automaten" if worst == &"slot" else simulation.games[worst].title]


## Wie viele Gäste je Spiel im Schnitt zugleich mitfahren wollen. Jeder bleibt nur einen Teil der Fahrt.
func _demand(route: Region.Route) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	var crowd := _trip.waiting_factor(simulation, route.id)
	for stop in route.stops:
		for guest in stop.pool:
			var type := _region.guest_types[guest]
			var game := type.favorite
			result[game] = result.get(game, 0.0) + (stop.guests_min + stop.guests_max) / 2.0 * crowd / stop.pool.size() * type.legs_happy / route.stops.size()
	return result


## Anteil derer, die ihr Spiel finden könnten, an dem, was der Zug bestenfalls schafft.
func _fit(route: Region.Route) -> float:
	var demand := _demand(route)
	var places := _places()
	var found := 0.0
	var people := 0.0
	for game in demand:
		found += minf(demand[game], places.get(game, 0.0))
		people += demand[game]
	return found / minf(people, _trip.seats(simulation))


func _places() -> Dictionary[StringName, float]:
	var places: Dictionary[StringName, float] = {}
	for spot in _trip.spots(simulation):
		var game := _trip.next_tables()[spot]
		places[game] = places.get(game, 0.0) + TripSim.SEATS
	return places


func _wishes(route: Region.Route) -> String:
	var demand := _demand(route)
	var parts: Array[String] = []
	for game: StringName in simulation.games:
		parts.append("etwa %d wollen %s" % [roundi(demand.get(game, 0.0)), simulation.games[game].title])
	return ", ".join(parts)


## Wer an diesem Tisch angekommen ist, null = Platz frei.
func _players(spot: int) -> Array[Figure]:
	var result: Array[Figure] = []
	for i in TripSim.SEATS:
		var seat := _seats[spot * TripSim.SEATS + i]
		result.append(seat.figure if seat != null and seat.walk == null else null)
	return result


func _update_top() -> void:
	var route := _region.route(_trip.route)
	var driving := _trip.phase != TripSim.Phase.WAITING
	_goal_box.visible = not _trip.unlocked
	_travel.visible = _trip.unlocked
	if not _trip.unlocked:
		var saved := mini(stage.hud.visible_buttons(), TripSim.FIRST_DEPARTURE_PRICE)
		_goal_bar.value = saved
		_set_text(_goal_label, "Schlüssel: %s von %s Knöpfen" % [Hud.number(saved), Hud.number(TripSim.FIRST_DEPARTURE_PRICE)])
		stage.hud.set_small_status("Schlüssel ab %s" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE), float(saved) / TripSim.FIRST_DEPARTURE_PRICE, saved == TripSim.FIRST_DEPARTURE_PRICE)
		return
	if not driving:
		_route.show_lap(route, 0.0)
		_set_text(_people, "Noch niemand an Bord")
		if _trip.phase_end_usec == SimModule.NEVER:
			_set_text(_route_label, "Der Zug steht. Zieh ihn wieder auf!")
			_set_text(_time, "")
			stage.hud.set_small_status("Zug steht", -1.0, true)
		else:
			_show_time("Kurt zieht auf, Abfahrt in", "Abfahrt", 1.0 - (_trip.phase_end_usec - simulation.now_usec) / 1e6 / TripSim.WIND_SECONDS)
		return
	if _bonus_panel.visible:
		_bonus_panel.show_left(_offer_left())
	var stops := _trip.stops(simulation)
	var next := (_trip.stop_index + 1) % stops.size()
	var share := float(simulation.now_usec - _trip.phase_start_usec) / (_trip.phase_end_usec - _trip.phase_start_usec)
	if _trip.phase == TripSim.Phase.AT_STOP:
		_route.show_lap(route, _trip.stop_index)
		_set_text(_people, _moves_here if _moves_here else "%s an Bord" % _guests(_trip.guests.size()))
		_show_time("%s, weiter in" % stops[_trip.stop_index].name, "Halt, weiter", -1.0)
	else:
		_route.show_lap(route, _trip.stop_index + share)
		_set_text(_people, "%s an Bord" % _guests(_trip.guests.size()))
		var place := "Ziel" if next == 0 else stops[next].name
		_show_time("Nächster Halt: %s" % place if next > 0 else "Ankunft am Ziel", place, share)


## Restzeit der Phase, oben rechts und im kleinen Fenster.
func _show_time(text: String, small_text: String, share: float) -> void:
	var left := ceili((_trip.phase_end_usec - simulation.now_usec) / 1e6)
	var time := "%d:%02d" % [left / 60, left % 60]
	_set_text(_route_label, text)
	_set_text(_time, time)
	stage.hud.set_small_status("%s %s" % [small_text, time], share, _bonus_panel.visible)


static func _set_text(target: Label, text: String) -> void:
	if target.text != text:
		target.text = text


## Gleicht die Figuren mit den Gästen der Simulation ab.
func _seat_guests(at_once: bool) -> void:
	var delay := 0.0
	for i in _seats.size():
		var seat := _seats[i]
		if seat != null and not _trip.guests.has(seat.guest):
			_seats[i] = null
			if at_once:
				seat.figure.queue_free()
			else:
				_send_off(seat, delay)
				delay += randf_range(0.2, 1.3)
	delay = 0.4 * delay
	var fresh: Array[Passenger] = []
	for guest in _trip.guests:
		if _seats[guest.seat] != null:
			continue
		var table := _tables[guest.seat / TripSim.SEATS]
		var number := guest.seat % TripSim.SEATS
		var seat := Passenger.new()
		seat.guest = guest
		seat.place = table.position + table.seats[number]
		seat.turn = table.turns[number]
		seat.stool = _has_stool(seat.place)
		seat.entry = seat.place
		if seat.stool:
			# Man tritt schräg von hinten an den Hocker und setzt sich seitlich darauf.
			var front := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(seat.turn))
			seat.entry += front * -0.3 + front.cross(Vector3.UP) * (0.27 if randf() < 0.5 else -0.27)
		seat.figure = Figure.new(guest.type)
		seat.figure.bored = not guest.happy
		seat.figure.focus = table.in_room(table.focuses[number])
		seat.figure.ledge = table.ledges[number]
		_home(guest.seat / TripSim.SEATS).add_child(seat.figure)
		_seats[guest.seat] = seat
		if at_once:
			seat.figure.position = seat.place
			seat.figure.heading = seat.turn
			seat.figure.seated = seat.stool
			seat.figure.settle()
		else:
			fresh.append(seat)
	fresh.shuffle()
	for i in fresh.size():
		# Manche kommen zu zweit, dazwischen reißt die Schlange ab.
		var mate := fresh[i - 1] if i > 0 and fresh[i - 1].mate == null and fresh[i - 1].figure.get_parent() == fresh[i].figure.get_parent() and randf() < 0.4 else null
		delay += 0.25 if mate else randf_range(0.7, 2.0) if i > 0 else 0.2
		_send_in(fresh[i], delay, mate)


static func _has_stool(place: Vector3) -> bool:
	return place.z > -1.2


## Vom Durchgang zum Platz. Jeder hat seine Spur, und mancher lässt sich unterwegs Zeit.
func _send_in(seat: Passenger, delay: float, mate: Passenger) -> void:
	var figure := seat.figure
	var lane := randf_range(0.7, 1.3)
	if mate:
		lane = mate.lane - 0.42 if mate.lane > 1.0 else mate.lane + 0.42
		seat.mate = mate.figure
		mate.mate = figure
	seat.lane = lane
	seat.greets = randf() < 0.45
	figure.position = DOOR + Vector3(0, 0, lane - AISLE_Z)
	figure.heading = -90.0
	figure.visible = false
	figure.settle()
	var walk := Walk.new(figure, [], delay)
	var errand := randf()
	var front_wagon := figure.get_parent() == stage.interior
	var here := seat.entry.x
	if mate:
		walk.hurry = mate.figure.cruise() / figure.cruise()
	elif errand < 0.18 and front_wagon and not _seats.any(func(other: Passenger) -> bool: return other != null and other.at_stove):
		seat.at_stove = true
		walk.stops.append(Walk.Stop.new(Vector3(9.1, 0, lane)))
		walk.pause(STOVE_STAND, randf_range(3.2, 5.0), STOVE, &"warm")
	elif errand < 0.36:
		# Bleibt hinter dem Durchgang stehen und schaut sich erst einmal um.
		walk.pause(Vector3(randf_range(8.4, 9.4), 0, lane), randf_range(2.0, 4.0), Vector3(randf_range(4.0, 7.0), 1.5, -1.0), &"look_round")
	elif errand < 0.5 and here < 4.0:
		# Schaut im Vorbeigehen jemandem über die Schulter.
		var x := randf_range(here + 0.6, 4.6)
		walk.pause(Vector3(x, 0, 0.35), randf_range(1.6, 3.2), Vector3(x - 0.3, 1.2, -1.3))
	else:
		walk.hurry = randf_range(0.92, 1.18)
	for stop in _way(seat, lane):
		walk.stops.append(Walk.Stop.new(stop))
	seat.walk = walk


## Aufstehen, vom Hocker treten, hinaus.
func _send_off(seat: Passenger, delay: float) -> void:
	var figure := seat.figure
	for side in 2:
		figure.release(side)
	figure.focus = Vector3.INF
	figure.bored = false
	seat.mate = null
	seat.lane = randf_range(0.7, 1.35)
	var stops: Array[Vector3] = []
	if seat.walk == null:
		stops = _way(seat, seat.lane)
		stops.reverse()
		if not seat.stool:
			stops.pop_front()
	stops.append(DOOR + Vector3(0, 0, seat.lane - AISLE_Z))
	seat.walk = Walk.new(figure, stops, delay)
	seat.walk.hurry = randf_range(0.95, 1.25)
	_leaving.append(seat)


## Großer Gewinn am großen Automaten: Alle schauen hin, einer nach dem anderen.
func _turn_heads(place: Vector3, back: bool) -> void:
	for i in _seats.size():
		if _seats[i] != null and back == (i >= TripSim.FRONT_SPOTS * TripSim.SEATS) and _seats[i].figure.is_settled():
			_seats[i].figure.stare(place, randf_range(0.1, 0.9), randf_range(2.0, 3.5))


## Vom Gang zum Platz. Wer hinten am Tisch steht, geht außen herum.
static func _way(seat: Passenger, lane: float) -> Array[Vector3]:
	if seat.stool:
		return [Vector3(seat.entry.x + 0.35, 0, lane), seat.entry]
	var side := seat.place.x + 1.32
	return [Vector3(side + 0.2, 0, lane), Vector3(side, 0, -0.6), Vector3(side - 0.15, 0, seat.place.z), seat.place]


func _move_guests(delta: float) -> void:
	var others: Array[Figure] = [stage.stoker]
	for seats: Array[Passenger] in [_seats, _leaving]:
		for seat in seats:
			if seat != null:
				others.append(seat.figure)
	for seat in _seats:
		if seat != null:
			if seat.walk != null and not _step(seat, delta, others):
				seat.walk = null
				_welcome(seat)
			if seat.walk == null:
				_sit_down(seat)
	for seat: Passenger in _leaving.duplicate():
		if not _step(seat, delta, others):
			seat.figure.queue_free()
			_leaving.erase(seat)
	for seats: Array[Passenger] in [_seats, _leaving]:
		for seat in seats:
			if seat != null and seat.figure.visible and seat.figure.is_visible_in_tree():
				seat.figure.advance(delta)


## Erst umdrehen, dann hinsetzen, dabei auf den Hocker rutschen.
func _sit_down(seat: Passenger) -> void:
	var figure := seat.figure
	figure.heading = seat.turn
	if seat.stool:
		if absf(angle_difference(figure.rotation.y, deg_to_rad(seat.turn))) < 0.4:
			figure.seated = true
		figure.position = seat.entry.lerp(seat.place, figure.sit_share())


## Anfahren, Bremsen, Kurven und Schienenstöße, wie sie jeder im Zug spürt.
func _feel_ride(delta: float) -> void:
	var pace := _train.speed / TrainSim.SPEED
	if delta > 0.0:
		var change := clampf((pace - _last_speed) / delta * TrainSim.RAMP_SECONDS, -1.2, 1.2)
		_pull = lerpf(_pull, change, 1.0 - exp(-3.0 * delta))
	_last_speed = pace
	var wagon := _train.vehicles[2 if stage.back_openness > stage.openness else 1]
	var bend := wagon.rear_direction.angle_to(wagon.front_direction) / (TrainSim.WHEELBASES[1] / TrackPath.RADIUS)
	var way := _train.distance
	var shake := Vector2(sin(way * 4.3), sin(way * 5.7) + sin(way * 2.9)) * 0.13 * pace
	Figure.ride = Vector2(-_pull, -clampf(bend, -1.2, 1.2) * pace * pace) + shake


## Ab und zu steht jemand auf: an die Bar, an den Ofen, jemandem zusehen, Beine vertreten.
func _send_on_errand(wagon: int) -> void:
	if _clock < _next_errand[wagon]:
		return
	_next_errand[wagon] = _clock + randf_range(ERRAND_EVERY.x, ERRAND_EVERY.y)
	if _trip.phase != TripSim.Phase.DRIVING or _trip.phase_end_usec - simulation.now_usec < STAY_BEFORE_STOP * 1e6:
		return
	var first := wagon * TripSim.FRONT_SPOTS * TripSim.SEATS
	var end := _seats.size() if wagon else TripSim.FRONT_SPOTS * TripSim.SEATS
	var away := 0
	var restless: Array[int] = []
	for i in range(first, end):
		var seat := _seats[i]
		if seat == null:
			continue
		if seat.walk != null:
			away += 1
			continue
		var table := _tables[i / TripSim.SEATS]
		if seat.figure.is_settled() and not seat.figure.is_acting() and (table == null or not table.is_chatting(i % TripSim.SEATS)):
			restless.append(i)
			if seat.figure.bored:
				restless.append(i)  # wen nichts hält, den zieht es eher weg
	if away >= 2 - wagon:
		return
	if restless.is_empty():
		_next_errand[wagon] = _clock + 1.5
		return
	_start_errand(_seats[restless.pick_random()], wagon)


func _start_errand(seat: Passenger, wagon: int) -> void:
	var figure := seat.figure
	for side in 2:
		figure.release(side)
	figure.focus = Vector3.INF
	figure.ledge = Vector2.ZERO
	seat.lane = randf_range(0.7, 1.3)
	var out := _way(seat, seat.lane)
	out.reverse()
	if not seat.stool:
		out.pop_front()
	var walk := Walk.new(figure, out)
	walk.hurry = randf_range(0.8, 1.05)
	var taken := func(place: Vector3) -> bool:
		return _seats.any(func(other: Passenger) -> bool: return other != null and other.walk != null and other.aim.is_equal_approx(place))
	var stands := BAR_STANDS.filter(func(place: Vector3) -> bool: return not taken.call(place))
	var luck := randf()
	seat.aim = Vector3.INF
	if wagon == 0 and luck < 0.5 and not stands.is_empty():
		seat.aim = stands.pick_random()
		seat.orders = true
		walk.pause(seat.aim, randf_range(7.5, 8.5), KEEPER, &"nod")
		walk.pause(seat.aim, randf_range(5.8, 6.8), KEEPER, &"drink")
	elif wagon == 0 and luck < 0.65 and not taken.call(STOVE_STAND) and not _seats.any(func(other: Passenger) -> bool: return other != null and other.at_stove):
		seat.aim = STOVE_STAND
		walk.pause(STOVE_STAND, randf_range(4.5, 6.5), STOVE, &"warm")
	elif wagon == 0 and luck < 0.8 and stage.active != null and stage.active.title == "Automat" and stage.stoker.get_parent() == stage.interior:
		# Dem Heizer am großen Automaten zusehen, mit Abstand.
		walk.pause(Vector3(-3.55, 0, 0.45), randf_range(6.0, 10.0), BIG_SLOT, &"lean_in")
	elif luck < 0.9:
		# Einem anderen Tisch über die Schulter schauen.
		var spots := range(TripSim.FRONT_SPOTS) if wagon == 0 else range(TripSim.FRONT_SPOTS, TripSim.MAX_SPOTS)
		var others := spots.filter(func(spot: int) -> bool: return _tables[spot] != null and absf(SPOTS[spot] - seat.place.x) > 1.3)
		if others.is_empty():
			_add_stroll(walk, seat)
		else:
			var x: float = SPOTS[others.pick_random()]
			walk.pause(Vector3(x + randf_range(-0.3, 0.3), 0, 0.42), randf_range(4.0, 7.0), Vector3(x, 1.1, -1.0), [&"", &"nod", &"scratch", &"laugh"].pick_random())
	else:
		_add_stroll(walk, seat)
	for stop in _way(seat, seat.lane):
		walk.stops.append(Walk.Stop.new(stop))
	seat.walk = walk


## Ein paar Schritte den Gang entlang, strecken, umschauen.
func _add_stroll(walk: Walk, seat: Passenger) -> void:
	var x := clampf(seat.place.x + (1.0 if randf() < 0.5 else -1.0) * randf_range(1.6, 4.5), -8.5, 8.7)
	var there := Vector3(x, 0, seat.lane)
	walk.pause(there, randf_range(3.8, 5.0), there + Vector3(randf_range(-1.0, 1.0), 1.4, 2.0), [&"stretch", &"tie_shoe", &"neck_roll"].pick_random())
	if randf() < 0.5:
		walk.pause(there + Vector3(0.05, 0, 0.0), randf_range(2.5, 3.5), there + Vector3(randf_range(-2.0, 2.0), 1.3, -2.0), &"look_round")


## Wer schon sitzt, schaut manchmal kurz auf, wenn sich jemand dazusetzt.
func _welcome(seat: Passenger) -> void:
	seat.at_stove = false
	seat.orders = false
	seat.aim = Vector3.INF
	var spot := seat.guest.seat / TripSim.SEATS
	if _tables[spot] != null:
		var number := seat.guest.seat % TripSim.SEATS
		seat.figure.focus = _tables[spot].in_room(_tables[spot].focuses[number])
		seat.figure.ledge = _tables[spot].ledges[number]
	for player in _players(spot):
		if player != null and player != seat.figure and player.is_settled() and randf() < 0.5:
			player.stare(seat.entry + Vector3(0, 1.4, 0), randf_range(0.0, 0.7), randf_range(0.8, 1.6))


## Liefert false, sobald der Weg zu Ende ist.
func _step(seat: Passenger, delta: float, others: Array[Figure]) -> bool:
	var figure := seat.figure
	if seat.stool and seat.walk.delay <= 0.0 and not figure.is_up():
		# Vom Hocker rutschen, bevor es losgeht.
		figure.position = seat.entry.lerp(seat.place, figure.sit_share())
	if not seat.walk.advance(delta, others, AISLE):
		return false
	if seat.walk.delay > 0.0:
		return true
	figure.visible = true
	if seat.orders and figure.position.distance_to(seat.aim) < 0.1:
		seat.orders = false
		stage.ordered.emit(seat.aim)
	if seat.greets and figure.is_walking() and stage.stoker.get_parent() == figure.get_parent():
		var way := stage.stoker.position - figure.position
		if way.length() < 1.7 and way.dot(Vector3.BACK.rotated(Vector3.UP, figure.rotation.y)) > 0.5:
			seat.greets = false
			figure.perform(&"greet")
			figure.watch(stage.stoker.face(), 1.3)
	if is_instance_valid(seat.mate) and seat.mate.is_walking() and figure.is_walking() and seat.mate.position.distance_to(figure.position) < 1.3:
		# Zu zweit: einer erzählt, der andere hört zu, dann umgekehrt.
		if sin(_clock * 1.3 + seat.lane * 9.0) > -0.2:
			figure.watch(seat.mate.face(), 0.2)
	return true


class Passenger:
	extends RefCounted
	var guest: TripSim.Guest
	var figure: Figure
	var place: Vector3
	var entry: Vector3  ## hier steht er neben dem Hocker
	var stool := false
	var turn := 0.0
	var walk: Walk  ## null = am Platz
	var lane := 0.0
	var mate: Figure  ## mit wem er zusammen einsteigt
	var greets := false
	var at_stove := false
	var aim := Vector3.INF  ## wo er unterwegs stehen bleibt, damit dort kein zweiter hingeht
	var orders := false  ## will an der Bar etwas


## Strecke als Linie mit Halten, darauf der Zug.
class RouteStrip:
	extends Control
	var _names: Array[String] = []
	var _shown: Region.Route
	var _lap := -1
	var _progress := -1.0  ## 0 = Start, 1 = erster Halt und so weiter

	func _init() -> void:
		custom_minimum_size = Vector2(372, 48)

	## Zeigt die Runde, die gerade läuft. Am Ende steht der erste Halt der nächsten oder das Ziel.
	func show_lap(route: Region.Route, reached: float) -> void:
		var lap := clampi(floori(reached / route.per_lap), 0, route.stops.size() / route.per_lap - 1)
		if route != _shown or lap != _lap:
			_shown = route
			_lap = lap
			_progress = -1.0
			_names.clear()
			for i in route.per_lap:
				_names.append(route.stops[i].name)
			_names.append("Ziel" if (lap + 1) * route.per_lap == route.stops.size() else route.stops[0].name)
		var value := reached - lap * route.per_lap
		if absf(value - _progress) * size.x / _names.size() < 0.5:
			return
		_progress = value
		queue_redraw()

	func _draw() -> void:
		var font := Hud.TEXT_FONT
		var left := 40.0
		var gap := (size.x - 2.0 * left) / (_names.size() - 1)
		var y := 14.0
		var here := left + gap * _progress
		draw_line(Vector2(left, y), Vector2(size.x - left, y), Hud.EDGE, 4.0)
		draw_line(Vector2(left, y), Vector2(here, y), Hud.GOLD, 4.0)
		for i in _names.size():
			var at := Vector2(left + gap * i, y)
			draw_circle(at, 7.0, Hud.GOLD if i <= _progress else Hud.EDGE)
			draw_string(font, at + Vector2(-gap / 2.0, 30), _names[i], HORIZONTAL_ALIGNMENT_CENTER, gap, 16, Hud.DIM)
		draw_texture_rect_region(Hud.SYMBOLS, Rect2(here - 16, y - 18, 32, 32), Hud.symbol_region(Hud.LOCOMOTIVE))


## Eine Strecke zur Wahl: wer dort wartet und ob es zum Zug passt.
class RouteCard:
	extends Button
	const WIDE := 274.0
	const VERDICTS: Array[Array] = [[0.85, "passt gut zum Zug", Hud.GOLD], [0.6, "passt halb", Hud.CREAM], [0.0, "passt schlecht", Color(0.86, 0.36, 0.24)]]
	var _title := Hud.label("", 21, Hud.CREAM)
	var _rush := Hud.label("Andrang!", 18, Hud.GOLD)
	var _verdict := Hud.label("", 17, Hud.CREAM)
	var _record := Hud.label("", 16, Hud.DIM)
	var _wanted := {}
	var _places := {}

	func _init(route_name: String) -> void:
		Hud.style_toggle(self)
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		custom_minimum_size = Vector2(WIDE, 128)
		_title.text = route_name
		for entry: Array in [[_title, 14, 8], [_verdict, 14, 78], [_record, 14, 101], [_rush, 0, 11]]:
			var label: Label = entry[0]
			label.position = Vector2(entry[1], entry[2])
			add_child(label)
		_rush.custom_minimum_size.x = WIDE - 14
		_rush.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	func show_route(demand: Dictionary[StringName, float], places: Dictionary[StringName, float], fit: float, rush: bool, record: int, chosen: bool) -> void:
		set_pressed_no_signal(chosen)
		_wanted = demand
		_places = places
		_rush.visible = rush
		for verdict in VERDICTS:
			if fit >= verdict[0]:
				_verdict.text = verdict[1]
				_verdict.add_theme_color_override("font_color", verdict[2])
				break
		_record.text = "noch nicht gefahren" if record < 0 else "letztes Mal %s Knöpfe" % Hud.number(record)
		queue_redraw()

	## Je Spiel: wie viele es wollen und wie viele Plätze der Zug dafür hat.
	func _draw() -> void:
		var x := 11.0
		for game: StringName in [&"slot", &"curve_roulette"]:
			if game == &"slot":
				draw_texture_rect_region(Hud.SYMBOLS, Rect2(x, 43, 25, 25), Hud.symbol_region(SlotGame.SEVEN))
			else:
				draw_texture_rect(RouletteWheel.FACE, Rect2(x + 1, 44, 23, 23), false, Color(1.3, 1.2, 1.1))
			var wanted := str(roundi(_wanted.get(game, 0.0)))
			draw_string(Hud.TEXT_FONT, Vector2(x + 29, 63), wanted, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Hud.CREAM)
			var after := x + 33 + Hud.TEXT_FONT.get_string_size(wanted, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			var seats := "für %d" % _places.get(game, 0.0)
			draw_string(Hud.TEXT_FONT, Vector2(after, 62), seats, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Hud.DIM)
			after += Hud.TEXT_FONT.get_string_size(seats, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4.0
			draw_texture_rect_region(Hud.ICONS, Rect2(after, 47, 18, 18), Hud.icon_region(Hud.Icon.SEAT), Hud.DIM)
			x += 129.0
