extends ModuleView
## Fahrgäste im Waggon, das Sparschwein mit dem Schlüssel, Fahrplan und Meldungen.

const SEAT_X := 0.35  ## erster Platz an der Automatenbank
const SEAT_GAP := 0.82
const BANK_Z := -1.55
const SEAT_Z := -0.8
const STOOL := preload("res://app/props/metal_stool_01.res")
const AISLE_Z := 0.95
const DOOR := Vector3(7.0, 0, AISLE_Z)
const GUEST_SPEED := 2.6

var _trip: TripSim
var _region: Region
var _seats: Array[Passenger] = []  ## je Platz, null = frei
var _leaving: Array[Passenger] = []
var _screens: Array[MeshInstance3D] = []
var _screen_on := Shapes.glowing(Color(1.0, 0.46, 0.18), 1.3)
var _screen_off := Shapes.matte(Color(0.05, 0.04, 0.035))
var _key: Node3D
var _station: Station
var _calling := false
var _clock := 0.0

var _seen_phase: TripSim.Phase
var _seen_stop := 0
var _seen_trips := 0
var _seen_revision := -1
var _aboard := 0

var _speech: Label
var _depart_button: Button
var _goal_box := VBoxContainer.new()
var _goal_label := Hud.label("", 20, Hud.CREAM)
var _goal_bar := ProgressBar.new()
var _route: RouteStrip
var _route_label := Hud.label("", 20, Hud.CREAM)


func setup(sim: SimModule) -> void:
	_trip = sim
	_region = simulation.regions[TripSim.REGION]
	_build_bank()
	_build_piggy()
	_build_top()
	_station = Station.new({
		"title": "Sparschwein", "range_x": Vector2(4.75, 9.0), "stand": Vector2(4.85, 0.7), "facing": 105.0,
		"camera_from": Vector3(5.3, 2.9, 6.0), "camera_at": Vector3(5.5, 0.85, -0.4),
		"panel": _build_panel(), "primary": _press_depart,
	})
	stage.stations.append(_station)
	_remember()
	_seat_guests(true)


func _build_bank() -> void:
	var bank := TinMesh.new()
	for i in _trip.seats:
		var x := SEAT_X + i * SEAT_GAP
		var color: Color = [Color(0.55, 0.16, 0.12), Color(0.3, 0.36, 0.3), Color(0.5, 0.33, 0.16)][i % 3]
		var crooked := Vector3(0, 0, [1.5, -1.0, 0.6][i % 3])
		bank.box(Vector3(0.68, 0.76, 0.56), [Color(0.2, 0.3, 0.25), Color(0.3, 0.2, 0.16)][i % 2], Vector3(x, 0.38, BANK_Z - 0.1))
		bank.box(Vector3(0.6, 0.72, 0.42), color, Vector3(x, 1.12, BANK_Z - 0.1), crooked)
		bank.cylinder(0.3, 0.3, 0.42, color, Vector3(x, 1.48, BANK_Z - 0.1), Vector3(90, 0, 0), TinMesh.Finish.LACQUER, 24)
		bank.ring(0.27, 0.32, Figures.BRASS, Vector3(x, 1.48, BANK_Z + 0.12), Vector3(90, 0, 0))
		bank.box(Vector3(0.66, 0.05, 0.52), Figures.BRASS, Vector3(x, 0.78, BANK_Z - 0.08), Vector3.ZERO, TinMesh.Finish.METAL)
		bank.box(Vector3(0.46, 0.32, 0.03), Figures.IRON, Vector3(x, 1.22, BANK_Z + 0.115), crooked)
		bank.cylinder(0.018, 0.018, 0.4, Figures.IRON, Vector3(x + 0.35, 1.22, BANK_Z), Vector3(0, 0, -8), TinMesh.Finish.METAL, 8)
		bank.sphere(0.045, Color(0.8, 0.2, 0.14), Vector3(x + 0.38, 1.43, BANK_Z), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.LACQUER, 10)
		bank.prop(STOOL, Vector3(x, 0.02, SEAT_Z), Vector3(0, i * 37, 0), 0.82)
		var screen := Shapes.box(stage.interior, Vector3(0.4, 0.26, 0.02), _screen_off, Vector3(x, 1.22, BANK_Z + 0.13), crooked)
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		screen.layers = Patina.INSIDE_LAYER
		_screens.append(screen)
	bank.build(stage.interior)
	_seats.resize(_trip.seats)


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
	_speech = Hud.label("", 22, Hud.CREAM)
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.custom_minimum_size.x = 560
	rows.add_child(_speech)
	_depart_button = Hud.button("", true)
	_depart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_depart_button.pressed.connect(_depart)
	rows.add_child(_depart_button)
	return panel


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
	_route = RouteStrip.new(_region)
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
	if stage.openness > 0.0:
		_move_guests(delta)


## Vergleicht mit dem zuletzt gezeigten Stand. Nach langer Pause zählt nur das Neueste.
func _react() -> void:
	var before := _aboard
	if _trip.trips_done != _seen_trips and _trip.phase == TripSim.Phase.WAITING:
		stage.hud.announce("Fahrt beendet", "%s waren an Bord. +%s Knöpfe" % [_guests(_trip.guests_carried), Hud.number(_trip.last_income)])
	elif _trip.phase != _seen_phase or _trip.stop_index != _seen_stop:
		if _trip.phase == TripSim.Phase.AT_STOP:
			var stayed := _seats.filter(func(seat: Passenger) -> bool: return seat != null and _trip.guests.has(seat.guest)).size()
			var moves := "%s, %s" % [
				_moves(before - stayed, "steigt aus", "steigen aus"),
				_moves(_trip.guests.size() - stayed, "steigt ein", "steigen ein"),
			]
			stage.hud.announce(_region.stops[_trip.stop_index].name, moves[0].to_upper() + moves.substr(1))
		elif _trip.phase == TripSim.Phase.DRIVING and _trip.stop_index == 0:
			var first := _trip.trips_done == 0
			stage.hud.announce("Die erste Abfahrt!" if first else "Abfahrt!", "%s an Bord" % _guests(_trip.guests.size()))
			# Nah an der Lok: Der Schlüssel dreht sich, der Zug fährt an.
			stage.play_shot(Vector3(7.6, 2.9, 10.6), 11.0 if first else 6.0)
	_seat_guests(stage.openness <= 0.0)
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
	_depart_button.visible = _trip.phase == TripSim.Phase.WAITING
	if not _trip.unlocked:
		_speech.text = "„Den Schlüssel? Gern. Für %s Knöpfe.“" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE)
		_depart_button.text = "Schlüssel auslösen und losfahren"
	elif _trip.phase == TripSim.Phase.WAITING:
		_speech.text = "„%s, %s Knöpfe. Aufziehen, weiterfahren!“" % [_guests(_trip.guests_carried), Hud.number(_trip.last_income)]
		_depart_button.text = "Aufziehen und losfahren"
	else:
		_speech.text = "„Augen auf die Gäste. Die Knöpfe zähle ich am Ende der Fahrt.“"


func _update_top() -> void:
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
		_route.show_progress(0.0)
		_set_text(_route_label, "Der Zug steht. Zieh ihn wieder auf!")
		stage.hud.set_small_status("Zug steht")
		return
	var stops := _region.stops
	var next := (_trip.stop_index + 1) % stops.size()
	var left := ceili((_trip.next_event_usec - simulation.now_usec) / 1e6)
	var time := "%d:%02d" % [left / 60, left % 60]
	if _trip.phase == TripSim.Phase.AT_STOP:
		_route.show_progress(_trip.stop_index)
		_set_text(_route_label, "Halt %s, weiter in %s" % [stops[_trip.stop_index].name, time])
		stage.hud.set_small_status("Halt, weiter %s" % time)
	else:
		var length := _trip.next_event_usec - _trip.phase_start_usec
		_route.show_progress(_trip.stop_index + float(simulation.now_usec - _trip.phase_start_usec) / length)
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
			seat.path = [Vector3(seat.figure.position.x, 0, AISLE_Z), DOOR]
			seat.body.mesh = Figures.guest(seat.guest.type)
			if at_once:
				seat.figure.queue_free()
			else:
				_leaving.append(seat)
	var delay := 0.0
	for guest in _trip.guests:
		if _seats.any(func(seat: Passenger) -> bool: return seat != null and seat.guest == guest):
			continue
		var i := _seats.find(null)
		var place := Vector3(SEAT_X + i * SEAT_GAP, 0, SEAT_Z)
		var seat := Passenger.new()
		seat.guest = guest
		seat.happy = _trip.tables.has(_region.guest_types[guest.type].favorite)
		seat.figure = Node3D.new()
		stage.interior.add_child(seat.figure)
		seat.body = TinMesh.place_mesh(seat.figure, Figures.guest(guest.type))
		if at_once:
			seat.figure.position = place
		else:
			seat.figure.position = DOOR
			seat.path = [Vector3(place.x, 0, AISLE_Z), place]
			seat.delay = delay
			delay += 0.6
		_seats[i] = seat
	for i in _screens.size():
		_screens[i].material_override = _screen_on if _seats[i] != null else _screen_off


func _move_guests(delta: float) -> void:
	for i in _seats.size():
		if _seats[i] != null and not _step(_seats[i], delta):
			_play(_seats[i], i)
			_seats[i].body.mesh = Figures.guest(_seats[i].guest.type, true)
	for seat: Passenger in _leaving.duplicate():
		if not _step(seat, delta):
			seat.figure.queue_free()
			_leaving.erase(seat)


## Liefert false, sobald der Weg zu Ende ist.
func _step(seat: Passenger, delta: float) -> bool:
	if seat.path.is_empty():
		return false
	seat.delay -= delta
	seat.figure.visible = seat.delay <= 0.0
	if seat.delay > 0.0:
		return true
	var way := seat.path[0] - seat.figure.position
	seat.figure.position = seat.figure.position.move_toward(seat.path[0], GUEST_SPEED * delta)
	seat.figure.rotation = Vector3(0, atan2(way.x, way.z), sin(_clock * 14.0) * 0.08)
	if seat.figure.position.is_equal_approx(seat.path[0]):
		seat.path.pop_front()
	return true


## Spielen: ruhiges Wippen am Automaten. Wer sein Lieblingsspiel vermisst, dreht
## sich um und schaut sich im Waggon um.
func _play(seat: Passenger, index: int) -> void:
	var rhythm := _clock * (1.1 if seat.happy else 0.35) + index * 1.7
	if seat.happy:
		var pull := pow(maxf(0.0, sin(rhythm)), 8.0)
		seat.figure.rotation = Vector3(-pull * 0.12, deg_to_rad(130.0 + (index % 2) * 100.0), 0)
	else:
		seat.figure.rotation = Vector3(0, deg_to_rad(20.0) + sin(rhythm) * 0.7, 0)


class Passenger:
	extends RefCounted
	var guest: TripSim.Guest
	var figure: Node3D
	var body: MeshInstance3D
	var happy := false
	var path: Array[Vector3] = []
	var delay := 0.0


## Strecke als Linie mit Halten, darauf der Zug.
class RouteStrip:
	extends Control
	var _names: Array[String] = []
	var _progress := -1.0  ## 0 = Start, 1 = erster Halt und so weiter

	func _init(region: Region) -> void:
		for stop in region.stops:
			_names.append(stop.name)
		_names.append("Ziel")
		custom_minimum_size = Vector2(330, 48)

	func show_progress(value: float) -> void:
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
