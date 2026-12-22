extends ModuleView
## Fahrgäste im Waggon, das Sparschwein mit dem Schlüssel, Fahrplan und Meldungen.

const SPOTS: Array[float] = [1.17, 3.63, -0.75, 1.95, 4.65]  ## Mitte je Stellplatz im eigenen Waggon
const AISLE_Z := 0.95
const DOOR := Vector3(7.0, 0, AISLE_Z)
const GUEST_SPEED := 1.9
const ELBOW_ROOM := 0.62  ## so viel Abstand halten Gäste im Gang vom Heizer

var _trip: TripSim
var _region: Region
var _seats: Array[Passenger] = []  ## je Platz, null = frei
var _leaving: Array[Passenger] = []
var _tables: Array[GuestTable] = []  ## je Stellplatz, null = noch leer
var _shown_games: Array[StringName] = []
var _tarps: Array[Node3D] = []  ## je Stellplatz, was dort liegt, bevor er gekauft ist
var _key: Node3D
var _station: Station
var _calling := false
var _clock := 0.0
var _crowd: PlatformCrowd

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
var _goal_bar := ProgressBar.new()
var _route: RouteStrip
var _route_label := Hud.label("", 20, Hud.CREAM)


func setup(sim: SimModule) -> void:
	_trip = sim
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
		"title": "Sparschwein", "range_x": Vector2(4.75, 9.0), "stand": Vector2(4.85, 0.7), "facing": 105.0,
		"camera_from": Vector3(5.3, 2.9, 6.0), "camera_at": Vector3(5.5, 0.85, -0.4),
		"panel": _build_panel(), "primary": _press_depart,
	})
	stage.stations.append(_station)
	stage.stirred.connect(_turn_heads)
	_add_table_station("Tische vorn", Vector2(-0.35, 4.75), 2.4, range(TripSim.FRONT_SPOTS))
	_add_table_station("Tische hinten", Vector2(-2.35, 9.0), 1.95, range(TripSim.FRONT_SPOTS, TripSim.MAX_SPOTS))
	_crowd = PlatformCrowd.new(simulation)
	add_child(_crowd)
	_remember()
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
	var corner := Vector3(6.15, 0, -1.05)
	var pedestal := TinMesh.new()
	pedestal.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(0, 0.02, 0), Vector3(0, 4, 0), 1.5)
	pedestal.box(Vector3(1.2, 0.05, 0.8), Color(0.34, 0.24, 0.17), Vector3(0, 0.56, 0.02), Vector3(0, -3, 0), TinMesh.Finish.WOOD)
	pedestal.build(stage.interior, corner)
	Figures.piggy_bank().build(stage.interior, corner + Vector3(0, 0.58, 0), -32.0)
	_key = Node3D.new()
	_key.position = Vector3(5.75, 0, -0.05)
	stage.interior.add_child(_key)
	Figures.key().build(_key, Vector3(0, 0.12, 0), 20.0).scale = Vector3.ONE * 1.2


func _build_panel() -> Control:
	var panel := Hud.panel()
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
	var panel := Hud.panel()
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
		row.add_child(box)
	var station := Station.new({
		"title": title, "back": spots[0] >= TripSim.FRONT_SPOTS, "range_x": range_x, "stand": Vector2(middle if spots[0] < TripSim.FRONT_SPOTS else 0.6, 1.25), "facing": 180.0,
		"camera_from": Vector3(middle, 3.5, 8.6), "camera_at": Vector3(middle, 0.75, -0.5),
		"panel": panel, "primary": func() -> void: pass,
	})
	_table_stations.append(station)
	stage.stations.append(station)


func _build_top() -> void:
	var plate := Hud.panel()
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 330
	plate.add_child(rows)
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_bar.show_percentage = false
	_goal_bar.max_value = TripSim.FIRST_DEPARTURE_PRICE
	_goal_bar.custom_minimum_size.y = 14
	_goal_bar.add_theme_stylebox_override("background", Hud.plate(Hud.SHADE, Hud.EDGE, 1, 1, Vector2.ZERO))
	_goal_bar.add_theme_stylebox_override("fill", Hud.plate(Hud.GLOW, Hud.GOLD, 0, 1, Vector2.ZERO))
	_goal_box.add_child(_goal_label)
	_goal_box.add_child(_goal_bar)
	rows.add_child(_goal_box)
	_route = RouteStrip.new()
	rows.add_child(_route)
	_route_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_route_label)
	stage.hud.corner.add_child(plate)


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
	if ready != _calling:
		_calling = ready
		stage.hud.set_calling(_station, ready)
	_depart_button.disabled = not ready
	if maxf(stage.openness, stage.back_openness) > 0.0:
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
	_furnish()
	_seat_guests(maxf(stage.openness, stage.back_openness) <= 0.0)
	_key.visible = not _trip.unlocked
	_remember()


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
	_depart_button.visible = waiting
	_route_row.visible = _trip.unlocked and waiting
	_rule_button.visible = _trip.unlocked
	_rule_button.text = "Einstieg: nur wer sein Spiel findet" if _trip.only_fitting else "Einstieg: alle dürfen mit"
	if not _trip.unlocked:
		_speech.text = "„Den Schlüssel? Gern. Für %s Knöpfe.“" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE)
		_depart_button.text = "Schlüssel auslösen und losfahren"
	elif waiting:
		_speech.text = "„%s, %s Knöpfe.%s“" % [_guests(_trip.guests_carried), Hud.number(_trip.last_income), _complaint()]
		_depart_button.text = "Aufziehen und losfahren"
	else:
		_speech.text = "„Augen auf die Gäste. Die Knöpfe zähle ich am Ende der Fahrt.“"
	for route in _region.routes:
		_cards[route.id].show_route(_demand(route), _places(), _fit(route), route.id == _trip.rush, _trip.records.get(route.id, -1), route.id == _trip.route)

	var games := _trip.games(simulation)
	var plural := games.size() > 1
	for station in _table_stations:
		station.open = plural
	for entry in _place_buttons:
		var button: Button = entry["button"]
		var spot: int = entry["spot"]
		(button.get_parent().get_parent() as Control).visible = spot < _trip.spots(simulation)
		button.set_pressed_no_signal(_trip.tables[spot] == entry["game"])
		# Nicht sperren: Eine gesperrte Taste zeigt nicht mehr, was dort steht.
		button.mouse_filter = Control.MOUSE_FILTER_STOP if waiting else Control.MOUSE_FILTER_IGNORE
		button.modulate.a = 1.0 if waiting else 0.6
	var route := _region.route(_trip.route)
	for hint in _table_hints:
		hint.text = "%s: %s" % [route.name, _wishes(route)] if waiting else "Umbauen geht nur, wenn der Zug steht."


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
		places[_trip.tables[spot]] = places.get(_trip.tables[spot], 0.0) + TripSim.SEATS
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
		result.append(seat.figure if seat != null and seat.path.is_empty() else null)
	return result


func _update_top() -> void:
	var route := _region.route(_trip.route)
	var driving := _trip.phase != TripSim.Phase.WAITING
	_goal_box.visible = not _trip.unlocked
	_route.visible = _trip.unlocked
	_route_label.visible = _trip.unlocked
	if not _trip.unlocked:
		var saved := mini(stage.hud.visible_buttons(), TripSim.FIRST_DEPARTURE_PRICE)
		_goal_bar.value = saved
		_set_text(_goal_label, "Schlüssel: %s von %s Knöpfen" % [Hud.number(saved), Hud.number(TripSim.FIRST_DEPARTURE_PRICE)])
		stage.hud.set_small_status("Schlüssel ab %s" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE))
		return
	if not driving:
		_route.show_lap(route, 0.0)
		_set_text(_route_label, "Der Zug steht. Zieh ihn wieder auf!")
		stage.hud.set_small_status("Zug steht")
		return
	var stops := _trip.stops(simulation)
	var next := (_trip.stop_index + 1) % stops.size()
	var left := ceili((_trip.phase_end_usec - simulation.now_usec) / 1e6)
	var time := "%d:%02d" % [left / 60, left % 60]
	if _trip.phase == TripSim.Phase.AT_STOP:
		_route.show_lap(route, _trip.stop_index)
		_set_text(_route_label, "%s: %s" % [stops[_trip.stop_index].name, _moves_here] if _moves_here else "Halt %s, weiter in %s" % [stops[_trip.stop_index].name, time])
		stage.hud.set_small_status("Halt, weiter %s" % time)
	else:
		var length := _trip.phase_end_usec - _trip.phase_start_usec
		_route.show_lap(route, _trip.stop_index + float(simulation.now_usec - _trip.phase_start_usec) / length)
		_set_text(_route_label, "%s in %s, %s an Bord" % ["Ankunft am Ziel" if next == 0 else stops[next].name, time, _guests(_trip.guests.size())])
		stage.hud.set_small_status("%s %s" % ["Ziel" if next == 0 else stops[next].name, time])


static func _set_text(target: Label, text: String) -> void:
	if target.text != text:
		target.text = text


## Gleicht die Figuren mit den Gästen der Simulation ab.
func _seat_guests(at_once: bool) -> void:
	for i in _seats.size():
		var seat := _seats[i]
		if seat != null and not _trip.guests.has(seat.guest):
			_seats[i] = null
			seat.path = _way(seat.figure.position)
			seat.path.reverse()
			seat.path.pop_front()
			seat.path.append(DOOR)
			if at_once:
				seat.figure.queue_free()
			else:
				_leaving.append(seat)
	var delay := 0.0
	for guest in _trip.guests:
		if _seats[guest.seat] != null:
			continue
		var spot := guest.seat / TripSim.SEATS
		var place := _tables[spot].seats[guest.seat % TripSim.SEATS] + Vector3(SPOTS[spot], 0, 0)
		var seat := Passenger.new()
		seat.guest = guest
		seat.turn = _tables[spot].turns[guest.seat % TripSim.SEATS]
		seat.figure = Figure.new(guest.type)
		seat.figure.bored = not guest.happy
		_home(spot).add_child(seat.figure)
		if at_once:
			seat.figure.position = place
			seat.figure.heading = seat.turn
			seat.figure.seated = _has_stool(place)
		else:
			seat.figure.position = DOOR
			seat.path = _way(place)
			seat.delay = delay
			delay += 0.75
			seat.figure.visible = false
		seat.figure.settle()
		_seats[guest.seat] = seat


static func _has_stool(place: Vector3) -> bool:
	return place.z > -1.2


## Großer Gewinn am großen Automaten: Alle schauen hin, einer nach dem anderen.
func _turn_heads(place: Vector3, back: bool) -> void:
	for i in _seats.size():
		if _seats[i] != null and back == (i >= TripSim.FRONT_SPOTS * TripSim.SEATS) and _seats[i].figure.is_settled():
			_seats[i].figure.stare(place, randf_range(0.1, 0.9), randf_range(2.0, 3.5))


## Vom Gang zum Platz. Wer hinten am Tisch steht, geht außen herum.
static func _way(place: Vector3) -> Array[Vector3]:
	if _has_stool(place):
		return [Vector3(place.x, 0, AISLE_Z), place]
	var side := place.x + 1.32
	return [Vector3(side, 0, AISLE_Z), Vector3(side, 0, place.z), place]


func _move_guests(delta: float) -> void:
	for i in _seats.size():
		if _seats[i] != null and not _step(_seats[i], delta):
			_seats[i].figure.heading = _seats[i].turn
			_seats[i].figure.seated = _has_stool(_seats[i].figure.position)
	for seat: Passenger in _leaving.duplicate():
		if not _step(seat, delta):
			seat.figure.queue_free()
			_leaving.erase(seat)
	for seats: Array[Passenger] in [_seats, _leaving]:
		for seat in seats:
			if seat != null and seat.figure.visible and seat.figure.is_visible_in_tree():
				seat.figure.advance(delta)


## Liefert false, sobald der Weg zu Ende ist.
func _step(seat: Passenger, delta: float) -> bool:
	if seat.path.is_empty():
		return false
	seat.delay -= delta
	if seat.delay > 0.0:
		return true
	var figure := seat.figure
	figure.visible = true
	figure.seated = false
	if not figure.is_up():
		return true
	var at := figure.position - Vector3(0, 0, seat.dodge)
	var way := seat.path[0] - at
	# Das letzte Stück langsamer, damit niemand auf dem Punkt stehen bleibt.
	seat.speed = move_toward(seat.speed, GUEST_SPEED if seat.path.size() > 1 else minf(GUEST_SPEED, 0.5 + 2.5 * way.length()), delta * 5.0)
	at = at.move_toward(seat.path[0], seat.speed * delta)
	var dodge := move_toward(seat.dodge, _dodge(at, figure.get_parent()), 1.6 * delta)
	if way.length_squared() > 0.0001:
		figure.heading = rad_to_deg(atan2(way.x, way.z + (dodge - seat.dodge) / delta * 0.6))
	seat.dodge = dodge
	figure.position = at + Vector3(0, 0, dodge)
	if at.is_equal_approx(seat.path[0]) and (seat.path.size() > 1 or is_zero_approx(dodge)):
		seat.path.pop_front()
	return true


## Wie weit jemand im Gang zur Seite geht, damit er am Heizer vorbeikommt.
func _dodge(at: Vector3, room: Node) -> float:
	var stoker := stage.stoker
	if stoker.get_parent() != room or absf(at.z - AISLE_Z) > 0.05 or absf(at.x - stoker.position.x) > 1.15:
		return 0.0
	# Dort vorbei, wo mehr Platz ist.
	var side := -1.0 if stoker.position.z > (Stage.WALK_Z.x + Stage.WALK_Z.y) / 2.0 else 1.0
	var beside := stoker.position.z + side * ELBOW_ROOM
	return minf(beside - at.z, 0.0) if side < 0.0 else maxf(beside - at.z, 0.0)


class Passenger:
	extends RefCounted
	var guest: TripSim.Guest
	var figure: Figure
	var turn := 0.0
	var path: Array[Vector3] = []
	var delay := 0.0
	var speed := 0.0
	var dodge := 0.0  ## Ausweichen quer zum Gang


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
			draw_string(font, at + Vector2(-gap / 2.0, 30), _names[i], HORIZONTAL_ALIGNMENT_CENTER, gap, 15, Hud.DIM)
		draw_texture_rect_region(Hud.SYMBOLS, Rect2(here - 16, y - 18, 32, 32), Hud.symbol_region(Hud.LOCOMOTIVE))


## Eine Strecke zur Wahl: wer dort wartet und ob es zum Zug passt.
class RouteCard:
	extends Button
	const WIDE := 280.0
	const VERDICTS: Array[Array] = [[0.85, "passt gut zum Zug", Hud.GOLD], [0.6, "passt halb", Hud.CREAM], [0.0, "passt schlecht", Color(0.86, 0.36, 0.24)]]
	var _title := Hud.label("", 21, Hud.CREAM)
	var _rush := Hud.label("Andrang!", 17, Hud.GOLD)
	var _verdict := Hud.label("", 17, Hud.CREAM)
	var _record := Hud.label("", 15, Hud.DIM)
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
		var x := 12.0
		for game: StringName in [&"slot", &"curve_roulette"]:
			if game == &"slot":
				draw_texture_rect_region(Hud.SYMBOLS, Rect2(x, 42, 27, 27), Hud.symbol_region(SlotGame.SEVEN))
			else:
				draw_texture_rect(RouletteWheel.FACE, Rect2(x + 1, 43, 25, 25), false, Color(1.3, 1.2, 1.1))
			var wanted := str(roundi(_wanted.get(game, 0.0)))
			draw_string(Hud.TEXT_FONT, Vector2(x + 32, 63), wanted, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Hud.CREAM)
			var after := x + 37 + Hud.TEXT_FONT.get_string_size(wanted, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			draw_string(Hud.TEXT_FONT, Vector2(after, 62), "für %d Plätze" % _places.get(game, 0.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Hud.DIM)
			x += 134.0
