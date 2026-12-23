extends ModuleView
## Kurt, der Dachs: zieht den Zug nach jeder Fahrt wieder auf. Unterwegs schläft er auf seiner
## Werkzeugkiste, am Ziel steigt er auf die Lok und dreht am Schlüssel. An seinem Platz wird
## er eingestellt, dort steht auch, welche Boni der Zug ohne dich nimmt.
## Was er tut, folgt aus der Uhr der Simulation.

const SEAT := Vector3(9.22, 0, -0.12)
const EXIT := Vector3(10.5, 0, 0.95)
const AISLE := Vector2(0.45, 1.5)
const LEAVES := 1.2  ## Sekunden nach der Ankunft
const CLIMBS := 6.0  ## dann ist er oben auf der Lok
const HOP := 0.7
const DOWN := 3.5  ## Sekunden vor der Abfahrt springt er ab
## Oben auf dem Kessel, gleich vor dem Schlüssel. Maße der Lok.
const PERCH := Vector3(0, 1.44, 0.115)
const BESIDE := Vector3(0.95, 0.1, 0.3)
const KEY := Vector3(0, 1.72, 0.24)
const GRIP := 0.1
const SIZE := 0.28
const STROKE := 1.15  ## Sekunden je Zug am Schlüssel
const SWING := 0.75  ## halber Weg eines Zugs, Bogenmaß

var _trip: TripSim
var _upgrades: UpgradeSim
var _station: Station
var _inside: Figure  ## im Waggon
var _outside: Figure  ## auf der Lok
var _walk: Walk
var _seated := true
var _corner: Node3D
var _speech := Hud.label("", 21, Hud.CREAM)
var _hire := Hud.button("", true)
var _auto := Hud.button("", false)
var _wishes: Array[BonusPanel.Card] = []
var _calling := false
var _seen_revision := -1
var _heard_stroke := -1
var _was_hired := false


func setup(_sim: SimModule) -> void:
	_trip = simulation.get_module(&"trip")
	_upgrades = simulation.get_module(&"upgrades")
	_was_hired = _trip.has_winder(simulation)
	_corner = Node3D.new()
	stage.interior.add_child(_corner)
	_furnish()
	_inside = Figure.new(&"badger")
	_inside.position = SEAT
	_inside.heading = 12.0
	_inside.seated = true
	_corner.add_child(_inside)
	_inside.settle()
	_outside = Figure.new(&"badger", true)
	_outside.scale = Vector3.ONE * SIZE
	_outside.strides = SIZE
	_outside.still = true
	_outside.visible = false
	stage.locomotive.add_child(_outside)
	_station = Station.new({
		"title": "Aufzieher", "icon": Hud.Icon.KEY, "range_x": Vector2(8.48, 9.5), "stand": Vector2(8.55, 0.95), "facing": 128.0,
		"camera_from": Vector3(8.7, 2.7, 5.6), "camera_at": Vector3(9.05, 0.75, -0.4),
		"panel": _build_panel(), "primary": func() -> void: pass, "open": _is_known(),
	})
	stage.stations.append(_station)
	_corner.visible = _station.open


## Vor der ersten Fahrt kennt ihn keiner.
func _is_known() -> bool:
	return _trip.trips_done > 0 or _trip.has_winder(simulation)


## Werkzeugkiste zum Schlafen, Schlüsselbrett und was ein Aufzieher sonst braucht.
func _furnish() -> void:
	var tin := TinMesh.new().with_rust(0.6)
	var green := Color(0.24, 0.31, 0.26)
	var iron := Figures.IRON
	tin.with_joint(TinMesh.Joint.RIVETS, 0.018)
	tin.box(Vector3(0.66, 0.42, 0.44), green, SEAT + Vector3(0, 0.28, -0.05))
	tin.box(Vector3(0.7, 0.1, 0.48), green.darkened(0.25), SEAT + Vector3(0, 0.54, -0.05))
	tin.with_joint(TinMesh.Joint.NONE)
	for x: float in [-0.24, 0.24]:
		tin.box(Vector3(0.09, 0.15, 0.025), Figures.BRASS, SEAT + Vector3(x, 0.47, 0.18), Vector3.ZERO, TinMesh.Finish.METAL)
		tin.box(Vector3(0.08, 0.09, 0.4), iron, SEAT + Vector3(x, 0.045, -0.05))
	for side: float in [-1.0, 1.0]:
		tin.ring(0.05, 0.075, iron, SEAT + Vector3(side * 0.35, 0.36, -0.05), Vector3(0, 0, 90))
	# Kissen, flach gesessen
	tin.sphere(0.27, Color(0.36, 0.12, 0.1), SEAT + Vector3(0, 0.6, -0.04), Vector3(1.1, 0.22, 0.78), Vector3(0, 7, 0), TinMesh.Finish.CLOTH, 20)
	# Schlüsselbrett an der Wand
	var board := Vector3(9.22, 1.98, -1.86)
	tin.box(Vector3(0.92, 0.5, 0.045), Color(0.33, 0.23, 0.15), board, Vector3(0, 0, -1.5), TinMesh.Finish.WOOD)
	for i in 4:
		var hook := board + Vector3((i - 1.5) * 0.21, 0.12, 0.05)
		tin.barrel(0.012, 0.07, iron, hook, Vector3(90, 0, 0), TinMesh.Finish.METAL, 8)
		if i == 2:
			continue  # der hängt an der Lok
		var long := [0.2, 0.15, 0.0, 0.24][i] as float
		var tone := Figures.BRASS if i != 1 else Color(0.5, 0.45, 0.4)
		tin.ring(0.032, 0.056, tone, hook + Vector3(0, -0.05, 0.015), Vector3(90, 0, [6, -4, 0, 3][i]), TinMesh.Finish.METAL, 16)
		tin.barrel(0.012, long, tone, hook + Vector3(0, -0.1 - long / 2.0, 0.015), Vector3.ZERO, TinMesh.Finish.METAL, 8)
		tin.box(Vector3(0.05, 0.05, 0.012), tone, hook + Vector3(0.025, -0.08 - long, 0.015), Vector3.ZERO, TinMesh.Finish.METAL)
	tin.prop(preload("res://app/props/small_oil_can_01.res"), SEAT + Vector3(0.5, 0.02, 0.12), Vector3(0, -35, 0), 1.1)
	# Schraubenschlüssel lehnt an der Kiste
	tin.box(Vector3(0.05, 0.5, 0.022), Color(0.5, 0.47, 0.43), SEAT + Vector3(-0.4, 0.27, 0.1), Vector3(-8, 0, -12), TinMesh.Finish.METAL)
	tin.ring(0.035, 0.07, Color(0.5, 0.47, 0.43), SEAT + Vector3(-0.35, 0.53, 0.065), Vector3(82, 0, -12), TinMesh.Finish.METAL, 14)
	tin.build(_corner)


func _build_panel() -> Control:
	var panel := Hud.panel("Kurt, Aufzieher")
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_speech)
	var below := HBoxContainer.new()
	below.alignment = BoxContainer.ALIGNMENT_CENTER
	_hire.pressed.connect(func() -> void: submitted.emit(&"upgrades", &"buy", {"id": "winder"}))
	_auto.custom_minimum_size.x = 380
	_auto.pressed.connect(func() -> void: submitted.emit(&"trip", &"auto", {"on": not _trip.auto}))
	below.add_child(_hire)
	below.add_child(_auto)
	rows.add_child(below)
	var order := Hud.label("Wählst du an einem Halt nichts, nimmt der Zug den Bonus, der hier am weitesten vorn steht:", 16, Hud.DIM)
	order.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(order)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for id in Boni.ALL:
		var card := BonusPanel.Card.new(Vector2(272, 58))
		card.tooltip_text = "Klick: ganz nach vorn"
		card.pressed.connect(func() -> void: submitted.emit(&"trip", &"wish", {"id": String(card.id)}))
		_wishes.append(card)
		grid.add_child(card)
	rows.add_child(grid)
	return panel


func refresh(delta: float) -> void:
	var hired := _trip.has_winder(simulation)
	if simulation.revision != _seen_revision:
		_seen_revision = simulation.revision
		_station.open = _is_known()
		_corner.visible = _station.open
		_write_panel(hired)
		if hired and not _was_hired:
			_inside.perform(&"nod")
			stage.hud.announce("Kurt ist an Bord!", "Er zieht den Zug nach jeder Fahrt wieder auf, auch über Nacht.")
		_was_hired = hired
	var rich := stage.hud.visible_buttons() >= _upgrades.price(&"winder")
	_hire.disabled = not rich
	var calling := _station.open and not hired and rich
	if calling != _calling:
		_calling = calling
		stage.hud.set_calling(_station, calling)
	if not _station.open:
		return
	var waited := (simulation.now_usec - _trip.phase_start_usec) / 1e6
	var winding := hired and _trip.phase == TripSim.Phase.WAITING and _trip.phase_end_usec != SimModule.NEVER
	var left := (_trip.phase_end_usec - simulation.now_usec) / 1e6 if winding else 0.0
	_wind(delta, winding, TripSim.WIND_SECONDS - left, left)
	_live(delta, winding and TripSim.WIND_SECONDS - left > LEAVES and left > 1.0, hired, waited)


## Auf der Lok. passed und left: Sekunden seit dem Anfang und bis zur Abfahrt.
func _wind(delta: float, winding: bool, passed: float, left: float) -> void:
	var up := winding and passed > CLIMBS - HOP and left > DOWN - HOP
	stage.key_grip = 0.0
	if not up:
		_outside.visible = false
		return
	var first := not _outside.visible
	_outside.visible = true
	var ground := 1.0 - clampf((passed - CLIMBS + HOP) / HOP, 0.0, 1.0)
	ground = maxf(ground, clampf((DOWN - left) / HOP, 0.0, 1.0))
	var place := PERCH.lerp(BESIDE, ground)
	place.y += sin(ground * PI) * 0.32
	_outside.position = place
	_outside.heading = 0.0
	if first:
		_outside.settle()
	stage.key_grip = 1.0 - ground
	stage.key_turn = _stroke(maxf(0.0, passed - CLIMBS))
	if ground <= 0.0:
		var stroke := floori((passed - CLIMBS) / STROKE)
		if stroke != _heard_stroke:
			_heard_stroke = stroke
			Sound.play(&"gear_engage", lerpf(-12.0, -20.0, maxf(stage.openness, stage.back_openness)), randf_range(0.72, 0.82))
		var turn := stage.key_turn
		for side in 2:
			var out := side * 2.0 - 1.0
			_outside.hold(side, KEY + Vector3(out * GRIP * cos(turn), -0.02, -out * GRIP * sin(turn)))
		_outside.watch(KEY)
	else:
		for side in 2:
			_outside.release(side)
	_outside.advance(delta)


## Ein Zug: kräftig herum, dann schnappt der Schlüssel in der Ratsche zurück.
static func _stroke(seconds: float) -> float:
	var t := fposmod(seconds / STROKE, 1.0)
	return SWING * (lerpf(-1.0, 1.0, ease(t / 0.68, -1.9)) if t < 0.68 else lerpf(1.0, -1.0, smoothstep(0.0, 1.0, (t - 0.68) / 0.32)))


## Im Waggon: sitzen, schlafen, hinaus und wieder herein.
func _live(delta: float, away: bool, hired: bool, waited: float) -> void:
	if away == _seated:
		_seated = not away
		if stage.openness <= 0.0:
			_walk = null
			_inside.position = EXIT if away else SEAT
			_inside.heading = 12.0
			_inside.seated = not away
			_inside.visible = not away
			_inside.settle()
		elif away:
			_walk = Walk.new(_inside, [SEAT + Vector3(0.1, 0, 0.75), EXIT] as Array[Vector3])
		else:
			_inside.visible = true
			_walk = Walk.new(_inside, [Vector3(9.6, 0, 0.8), SEAT + Vector3(0, 0, 0.34)] as Array[Vector3])
	if stage.openness <= 0.0:
		return
	if _walk != null:
		if not _walk.advance(delta, [stage.stoker] as Array[Figure], AISLE):
			_walk = null
			if away:
				_inside.visible = false
			else:
				_inside.heading = 12.0
	elif _seated:
		# Erst umgedreht, dann rückwärts auf die Kiste.
		if absf(angle_difference(_inside.rotation.y, deg_to_rad(_inside.heading))) < 0.5:
			_inside.seated = true
			_inside.position = _inside.position.move_toward(SEAT, delta * 0.7)
		var asleep := hired and _trip.phase != TripSim.Phase.WAITING and stage.active != _station
		if asleep and not _inside.is_acting() and _inside.is_settled():
			# Ab und zu rührt er sich im Schlaf.
			_inside.perform(&"doze" if randf() < 0.8 else [&"scratch", &"sigh", &"wipe_mask"].pick_random())
		elif not asleep and _inside.is_dozing():
			_inside.perform(&"look_round" if waited < 3.0 else &"yawn")
	if _inside.visible:
		_inside.advance(delta)


func _write_panel(hired: bool) -> void:
	_hire.visible = not hired
	_hire.text = "Kurt einstellen: %s Knöpfe" % Hud.number(_upgrades.price(&"winder"))
	_auto.visible = hired
	_auto.text = "Am Ziel: gleich weiterfahren" if _trip.auto else "Am Ziel: auf dich warten"
	if not hired:
		_speech.text = "„Kurt. Ich zieh auf, was eine Feder hat. Dann fährt der Zug auch, wenn du schläfst.“"
	elif not _trip.auto:
		_speech.text = "„Am Ziel rühr ich nichts an. Du sagst Bescheid.“"
	elif _trip.phase == TripSim.Phase.WAITING:
		_speech.text = "„Bin schon dran. Halbe Minute, dann rollt er.“"
	else:
		_speech.text = "„Weck mich am Ziel. Oder nein, ich merk das schon.“"
	for i in _wishes.size():
		_wishes[i].show_bonus(_trip.wishes[i], i + 1)
