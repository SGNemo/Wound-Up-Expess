extends ModuleView
## Das große Kurvenroulette: ein ausgemustertes Treibrad, schräg aufgebockt. Wohin die Kugel
## fällt, steht beim Wurf fest, hier rollt sie nur noch dorthin.

const SPOT := Vector3(-4.75, 0, -0.95)
const TILT := -44.0
const RADIUS := 1.22  ## Scheibe mit den Fächern
const TRACK := 1.3  ## hier läuft die Kugel, bevor sie fällt
const DIAL := Vector3(-1.62, 2.72, -0.5)
const DIAL_SWING := 70.0
const TURNS := 6.0  ## Runden der Kugel gegen das Rad
const DROP := Vector2(0.6, 0.93)  ## Anteil der Rollzeit: verlässt die Bahn, liegt im Fach
const HOP_SECONDS := 0.45
const JERK_WAIT_USEC := 2_500_000  ## so lange wartet die gehaltene Wurftaste auf einen Ruck

var _sim: RouletteSim
var _station: Station
var _heard_pocket := 0
var _seen_throw := 0
var _rolling := false
var _jerked_at := -10.0
var _clock := 0.0

var _tilt := Node3D.new()
var _rotor := Node3D.new()
var _ball: Node3D
var _needle := Node3D.new()
var _face := RouletteWheel.make_material()
var _turn := 0.0
var _speed := 0.25
var _lean := 0.0
var _flash := OmniLight3D.new()
var _ember := OmniLight3D.new()
var _sparks := CPUParticles3D.new()
var _coins := CPUParticles3D.new()
var _steam: Haze

var _bets: Dictionary[int, int] = {RouletteGame.RED: 1}
var _follow := false  ## Chips wandern mit den glühenden Fächern
var _chip := RouletteSim.CHIPS[0]
var _chip_buttons: Array[Button] = []
var _result := Hud.label("", 22, Hud.CREAM)
var _numbers := RouletteControls.LastNumbers.new()
var _board := RouletteControls.Board.new()
var _track := RouletteControls.Track.new()
var _outlook := Hud.label("", 16, Hud.DIM)
var _throw_button: Button
var _follow_button: Button
var _jerk_button: Button


func setup(sim: SimModule) -> void:
	_sim = sim
	_seen_throw = _sim.throw_usec
	var machine := Node3D.new()
	machine.position = SPOT
	stage.back_interior.add_child(machine)
	_build_machine(machine)
	_station = Station.new({
		"title": "Roulette", "icon": Hud.Icon.WHEEL, "back": true, "range_x": Vector2(-7.0, -2.35), "stand": Vector2(-2.75, 0.5), "facing": -110.0,
		"camera_from": Vector3(-4.6, 4.9, 6.7), "camera_at": Vector3(-4.6, 0.86, -0.45),
		"panel": _build_panel(), "primary": _throw, "open": false,
	})
	stage.stations.append(_station)
	_say("In der Kurve fällt die Kugel leichter in die Glut.", Hud.DIM)


func _build_machine(machine: Node3D) -> void:
	var iron := Color(0.3, 0.24, 0.21)
	var rusty := Color(0.55, 0.33, 0.2)
	var brass := Figures.BRASS
	var metal := TinMesh.Finish.METAL
	var facing := Vector3(90, 0, 0)
	_tilt.position = Vector3(0, 1.62, 0)
	_tilt.rotation_degrees.x = TILT
	machine.add_child(_tilt)

	# Bock aus genieteten Trägern
	var frame := TinMesh.new()
	frame.box(Vector3(2.7, 0.16, 1.1), iron, Vector3(0, 0.1, 0.0))
	frame.box(Vector3(1.5, 0.62, 0.7), rusty, Vector3(0, 0.48, 0.02))
	frame.box(Vector3(1.6, 0.07, 0.8), iron, Vector3(0, 0.8, 0.02))
	for side: float in [-1.0, 1.0]:
		frame.box(Vector3(0.14, 1.75, 0.2), iron, Vector3(side * 1.18, 0.9, -0.42), Vector3(-14, 0, side * 7))
		frame.box(Vector3(0.12, 0.95, 0.18), iron, Vector3(side * 1.12, 0.5, 0.36), Vector3(16, 0, side * 5))
		for i in 6:
			frame.sphere(0.032, brass, Vector3(side * (1.28 - i * 0.035), 0.3 + i * 0.26, -0.29 - i * 0.063), Vector3.ONE, Vector3.ZERO, metal, 8)
		for i in 4:
			frame.sphere(0.03, brass, Vector3(side * (0.2 + i * 0.15), 0.71, 0.375), Vector3.ONE, Vector3.ZERO, metal, 8)
			frame.sphere(0.03, brass, Vector3(side * (0.2 + i * 0.15), 0.25, 0.375), Vector3.ONE, Vector3.ZERO, metal, 8)
	# Säule mit Neigungsmesser
	frame.cylinder(0.05, 0.06, 2.6, rusty, Vector3(DIAL.x, 1.35, DIAL.z - 0.1), Vector3.ZERO, TinMesh.Finish.LACQUER, 12)
	frame.cylinder(0.14, 0.16, 0.08, iron, Vector3(DIAL.x, 0.06, DIAL.z - 0.1))
	frame.cylinder(0.36, 0.36, 0.1, brass, DIAL, facing, metal, 32)
	frame.with_rust(0.05)
	frame.cylinder(0.31, 0.31, 0.11, Color(0.82, 0.74, 0.58), DIAL + Vector3(0, 0, 0.002), facing, TinMesh.Finish.LACQUER, 32)
	frame.with_rust(-1.0)
	for i in 9:
		var angle := lerpf(-DIAL_SWING, DIAL_SWING, i / 8.0)
		var out := Vector3(sin(deg_to_rad(angle)), cos(deg_to_rad(angle)), 0)
		frame.box(Vector3(0.022, 0.08, 0.01), Color(0.65, 0.07, 0.04) if i > 5 else Figures.SOOT, DIAL + out * 0.24 + Vector3(0, -0.06, 0.058), Vector3(0, 0, -angle), TinMesh.Finish.PLAIN)
	# Rohr mit Ventil, das den Dampf ablässt
	frame.cylinder(0.06, 0.06, 1.5, rusty, Vector3(1.62, 0.8, -0.35), Vector3.ZERO, TinMesh.Finish.LACQUER, 12)
	frame.cylinder(0.09, 0.09, 0.14, brass, Vector3(1.62, 1.56, -0.35), Vector3.ZERO, metal, 12)
	frame.ring(0.12, 0.16, Color(0.62, 0.16, 0.12), Vector3(1.62, 1.1, -0.24), facing, TinMesh.Finish.LACQUER)
	frame.box(Vector3(0.28, 0.025, 0.02), iron, Vector3(1.62, 1.1, -0.24))
	frame.build(machine)

	# Radreifen und Kugelbahn stehen still
	var bowl := TinMesh.new()
	bowl.cylinder(1.44, 1.3, 0.22, iron, Vector3(0, 0, -0.1), facing, TinMesh.Finish.LACQUER, 56)
	bowl.ring(1.35, 1.52, rusty, Vector3(0, 0, 0.05), facing, TinMesh.Finish.LACQUER, 64)
	bowl.ring(1.345, 1.385, brass, Vector3(0, 0, 0.12), facing, metal, 64)
	bowl.ring(1.21, 1.26, brass, Vector3(0, 0, 0.035), facing, metal, 64)
	bowl.cylinder(1.36, 1.36, 0.03, Color(0.24, 0.13, 0.08), Vector3(0, 0, 0.015), facing, TinMesh.Finish.WOOD, 56)
	for i in 28:
		bowl.sphere(0.034, brass, RouletteWheel.at(TAU * i / 28.0, 1.46, 0.125), Vector3(1, 1, 0.7), Vector3.ZERO, metal, 8)
	for i in 8:  # Rauten, an denen die Kugel abprallt
		bowl.box(Vector3(0.045, 0.1, 0.03), brass, RouletteWheel.at(TAU * (i + 0.5) / 8.0, TRACK, 0.03), Vector3(0, 0, -rad_to_deg(TAU * (i + 0.5) / 8.0)), metal)
	bowl.build(_tilt)

	_rotor.position.z = 0.05
	_tilt.add_child(_rotor)
	_face.set_shader_parameter("sector_length", RouletteGame.SECTOR)
	RouletteWheel.disc(_rotor, RADIUS, _face)
	# Nabe mit Speichen und Gegengewicht wie an einer Lok
	var hub := TinMesh.new()
	hub.cylinder(0.5, 0.56, 0.05, Color(0.16, 0.11, 0.09), Vector3(0, 0, 0.012), facing, TinMesh.Finish.LACQUER, 40)
	hub.ring(0.5, 0.57, brass, Vector3(0, 0, 0.035), facing, metal, 48)
	for i in 10:
		var angle := TAU * i / 10.0
		hub.box(Vector3(0.055, 0.42, 0.06), rusty, RouletteWheel.at(angle, 0.31, 0.06), Vector3(0, 0, -rad_to_deg(angle)))
	for i in 7:
		var angle := TAU * (i - 3.0) / 34.0
		hub.box(Vector3(0.1, 0.13, 0.07), iron, RouletteWheel.at(angle, 0.43, 0.065), Vector3(0, 0, -rad_to_deg(angle)))
	hub.cylinder(0.15, 0.18, 0.12, iron, Vector3(0, 0, 0.09), facing, TinMesh.Finish.LACQUER, 24)
	hub.cylinder(0.06, 0.09, 0.14, brass, Vector3(0, 0, 0.2), facing, metal, 16)
	hub.sphere(0.075, brass, Vector3(0, 0, 0.29), Vector3.ONE, Vector3.ZERO, metal, 14)
	for i in 6:
		hub.sphere(0.02, brass, RouletteWheel.at(TAU * i / 6.0, 0.115, 0.155), Vector3.ONE, Vector3.ZERO, metal, 6)
	hub.build(_rotor)
	_ball = TinMesh.new().with_rust(0.0).sphere(0.058, Color(0.93, 0.9, 0.84), Vector3.ZERO, Vector3.ONE, Vector3.ZERO, metal, 14).build(_tilt)

	_needle.position = DIAL + Vector3(0, -0.06, 0.075)
	machine.add_child(_needle)
	TinMesh.new() \
		.box(Vector3(0.022, 0.25, 0.012), Color(0.62, 0.05, 0.03), Vector3(0, 0.09, 0), Vector3.ZERO, TinMesh.Finish.PLAIN) \
		.cylinder(0.032, 0.032, 0.03, brass, Vector3.ZERO, facing, metal, 12) \
		.build(_needle)

	for light: OmniLight3D in [_flash, _ember]:
		light.light_cull_mask = Patina.INSIDE_LAYER
		light.light_energy = 0.0
		machine.add_child(light)
	_flash.position = Vector3(0, 2.7, 1.3)
	_flash.light_color = Hud.GOLD
	_flash.omni_range = 2.2
	_ember.position = Vector3(0, 2.0, 0.75)
	_ember.light_color = Color(1.0, 0.36, 0.08)
	_ember.omni_range = 1.7
	_steam = Haze.new([
		[Vector3(1.62, 1.75, -0.3), 1.1, 0.9, 0.5], [Vector3(1.62, 1.75, -0.3), 1.1, 0.9, 0.5],
		[Vector3(0.9, 0.35, 0.5), 1.0, 0.6, 0.3], [Vector3(-0.9, 0.35, 0.5), 1.0, 0.6, 0.3],
	], Color(0.66, 0.58, 0.5))
	machine.add_child(_steam)
	_build_particles()


func _build_particles() -> void:
	var spark := BoxMesh.new()
	spark.size = Vector3(0.012, 0.07, 0.012)
	spark.material = Shapes.glowing(Color(1.0, 0.55, 0.15), 3.0)
	_sparks.mesh = spark
	_sparks.amount = 26
	_sparks.lifetime = 0.45
	_sparks.local_coords = true
	_sparks.layers = Patina.INSIDE_LAYER
	_sparks.emitting = false
	_sparks.direction = Vector3(0, 0.4, 1)
	_sparks.spread = 50.0
	_sparks.initial_velocity_min = 0.8
	_sparks.initial_velocity_max = 2.2
	_sparks.gravity = Vector3(0, -5.0, 0)
	_sparks.particle_flag_align_y = true
	_tilt.add_child(_sparks)

	var coin := CylinderMesh.new()
	coin.top_radius = 0.065
	coin.bottom_radius = 0.065
	coin.height = 0.02
	coin.radial_segments = 12
	coin.rings = 0
	coin.material = Shapes.tin(Color(1.0, 0.72, 0.25), 0.6, 0.25)
	_coins.mesh = coin
	_coins.local_coords = true
	_coins.layers = Patina.INSIDE_LAYER
	_coins.emitting = false
	_coins.one_shot = true
	_coins.lifetime = 1.4
	_coins.explosiveness = 0.75
	_coins.direction = Vector3(0, 1, 0.45)
	_coins.spread = 30.0
	_coins.initial_velocity_min = 2.2
	_coins.initial_velocity_max = 4.2
	_coins.gravity = Vector3(0, -7.0, 0)
	_coins.angle_max = 360.0
	_coins.particle_flag_rotate_y = true
	_coins.position = _tilt.position
	_tilt.get_parent().add_child(_coins)


func _build_panel() -> Control:
	var panel := Hud.panel("Roulette")
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result.custom_minimum_size = Vector2(0, 32)
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result.clip_text = true
	top.add_child(_result)
	top.add_child(_numbers)
	rows.add_child(top)

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 18)
	var way := VBoxContainer.new()
	way.add_theme_constant_override("separation", 2)
	way.add_child(_track)
	_outlook.custom_minimum_size = Vector2(RouletteControls.Track.SIZE.x, 38)
	_outlook.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	way.add_child(_outlook)
	middle.add_child(way)
	_board.clicked.connect(_bet)
	middle.add_child(_board)
	rows.add_child(middle)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for value in RouletteSim.CHIPS:
		var choice := Hud.toggle(str(value))
		choice.button_group = group
		choice.button_pressed = value == _chip
		choice.pressed.connect(func() -> void: _chip = value)
		controls.add_child(choice)
		_chip_buttons.append(choice)
	_throw_button = Hud.button("Werfen", true)
	_throw_button.custom_minimum_size.x = 150
	_throw_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_throw_button.pressed.connect(_throw.bind(true))
	controls.add_child(_throw_button)
	_follow_button = Hud.toggle("Auf Glut")
	_follow_button.toggled.connect(_set_follow)
	controls.add_child(_follow_button)
	var clear := Hud.button("Leeren", false)
	clear.pressed.connect(func() -> void:
		_bets.clear()
		_follow_button.button_pressed = false)
	controls.add_child(clear)
	_jerk_button = Hud.button("", false)
	_jerk_button.custom_minimum_size.x = 160
	_jerk_button.pressed.connect(func() -> void: submitted.emit(&"curve_roulette", &"jerk", {}))
	controls.add_child(_jerk_button)
	rows.add_child(controls)
	return panel


func _set_follow(on: bool) -> void:
	_follow = on


func _bet(field: int, amount: int) -> void:
	if _follow:
		_follow_button.button_pressed = false
	var count: int = _bets.get(field, 0) + amount
	if amount > 0 and _placed() >= RouletteSim.MAX_CHIPS:
		_say("Mehr als %d Chips nimmt der Tisch nicht. Rechtsklick nimmt einen zurück." % RouletteSim.MAX_CHIPS, Hud.CREAM)
		return
	if count > 0:
		_bets[field] = count
	else:
		_bets.erase(field)


func _placed() -> int:
	var sum := 0
	for count: int in _bets.values():
		sum += count
	return sum


## Leertaste und gehaltene Taste warten kurz, solange ein Ruck angeboten wird.
func _throw(at_once := false) -> void:
	if _rolling or _bets.is_empty() or simulation.now_usec < _sim.ready_usec:
		return
	if not at_once and _sim.jerk_gain(simulation) > 0 and simulation.now_usec < _sim.ready_usec + JERK_WAIT_USEC:
		return
	var chip := _playable_chip()
	var bets := []
	if _placed() * chip > simulation.buttons:
		bets.append([_bets.keys()[0], 1])  # blank: ein Chip geht aufs Haus
	else:
		for field in _bets:
			bets.append([field, _bets[field]])
	submitted.emit(&"curve_roulette", &"throw", {"chip": chip, "bets": bets})


## Reicht es nicht für den gewählten Chip, geht der größte mögliche.
func _playable_chip() -> int:
	var best := RouletteSim.CHIPS[0]
	for value in RouletteSim.CHIPS.slice(0, _sim.open_chips(simulation)):
		if value <= _chip and value * _placed() <= simulation.buttons:
			best = value
	return best


func refresh(delta: float) -> void:
	_clock += delta
	_station.open = _sim.is_open(simulation)
	if not _station.open:
		return
	if _sim.throw_usec != _seen_throw:
		_seen_throw = _sim.throw_usec
		_rolling = true
		_say("Die Kugel rollt …", Hud.DIM)
		if stage.active == _station:
			stage.stoker.perform(&"throw")
		_hear(&"lever_throw", -14.0, 1.2)
	if _rolling and simulation.now_usec >= _sim.fall_usec:
		_rolling = false
		_jerked_at = -10.0
		_numbers.push(_sim.number())
		_celebrate()
	elif _sim.last_jerked and _jerked_at < 0.0 and not _rolling:
		_jerked_at = _clock
		_hear(&"coupling", -6.0)
		_numbers.replace(_sim.number())
		_celebrate()
	stage.hud.hide_buttons(&"curve_roulette", _sim.last_payout if _rolling else 0)
	if _follow and not _rolling and simulation.now_usec >= _sim.ready_usec:
		_bets.clear()
		for i in RouletteGame.SECTOR:
			_bets[RouletteGame.WHEEL[(_sim.sector + i) % RouletteGame.POCKETS]] = 1
	var here := stage.active == _station and not stage.scripted
	if here and _throw_button.button_pressed:
		_throw()
	if stage.back_openness <= 0.0:
		_sparks.emitting = false
		return
	_move_wheel(delta)
	if here and _rolling:
		stage.stoker.watch(SPOT + _tilt.transform * _ball.position)
	if here:
		_write_panel()


func _move_wheel(delta: float) -> void:
	var train: TrainSim = simulation.get_module(&"train")
	var lean := train.lean_at(simulation, simulation.now_usec)
	_lean = lerpf(_lean, lean, 1.0 - exp(-5.0 * delta))
	_speed = move_toward(_speed, 1.1 if _rolling else 0.2, delta * 0.8)
	_turn = fposmod(_turn + _speed * delta, TAU)
	_rotor.rotation.z = -_turn
	var jolt := exp(-(_clock - _jerked_at) * 7.0) * sin((_clock - _jerked_at) * 42.0) * 2.5
	_tilt.rotation_degrees = Vector3(TILT, 0, -3.0 * _lean + jolt)
	_needle.rotation_degrees.z = -lerpf(-DIAL_SWING, DIAL_SWING, _lean) + sin(_clock * 27.0) * 1.5 * _lean
	_place_ball()
	_glow(delta)
	_steam.set_density(lerpf(0.2, 0.7, _lean) * lerpf(0.45, 1.0, stage.wear))
	_steam.advance(delta)


func _place_ball() -> void:
	var pocket := RouletteWheel.pocket_angle(_sim.last_pocket)
	var one := TAU / RouletteGame.POCKETS
	var part := clampf((simulation.now_usec - _sim.throw_usec) / float(RouletteSim.ROLL_USEC), 0.0, 1.0) if _rolling else 1.0
	var pits := RADIUS * RouletteWheel.PITS
	var ahead := TURNS * TAU * pow(maxf(0.0, 1.0 - part / DROP.y), 1.9)
	var fallen := smoothstep(DROP.x, DROP.x + 0.12, part)
	var hop := 0.0
	if fallen > 0.0 and part < DROP.y:
		# Springt von Fach zu Fach, statt zu gleiten.
		var steps := ahead / one
		var between := steps - floorf(steps)
		ahead = lerpf(ahead, (floorf(steps) + smoothstep(0.35, 0.65, between)) * one, fallen)
		hop = sin(between * PI) * minf(steps * 0.05, 0.13) * fallen
	var since := _clock - _jerked_at
	if since < HOP_SECONDS:
		var way := since / HOP_SECONDS
		ahead = -one * (1.0 - smoothstep(0.0, 1.0, way))
		hop = sin(way * PI) * 0.2
	var at := lerpf(TRACK, pits, fallen)
	if _rolling and fallen < 1.0:
		Sound.keep(&"ball", lerpf(-13.0, -30.0, fallen), lerpf(0.8, 1.25, clampf(ahead / (TURNS * TAU), 0.0, 1.0)))
	if fallen > 0.0 and part < DROP.y and floori(ahead / one) != _heard_pocket:
		_heard_pocket = floori(ahead / one)
		_hear(&"tick", lerpf(-16.0, -9.0, fallen), randf_range(1.3, 1.6))
	if _rolling and fallen <= 0.0:
		at += 0.012 * sin(_clock * 23.0)
	_ball.position = RouletteWheel.at(_turn + pocket + ahead, at, lerpf(0.105, 0.11, fallen) + hop)
	_sparks.position = _ball.position
	_sparks.emitting = _rolling and fallen < 0.5 and _lean > 0.55


## Die Fächer glühen umso heller, je mehr sie gerade ziehen.
func _glow(delta: float) -> void:
	var resting := simulation.now_usec >= _sim.ready_usec
	var pull := _sim.lean_if_thrown(simulation) if resting else _sim.last_lean
	var heat := lerpf(0.45, 1.0, pull) * (0.85 + 0.15 * sin(_clock * 5.0))
	var won := 0.0 if resting or _rolling else 0.6 + 0.4 * sin(_clock * 14.0)
	_face.set_shader_parameter("sector", _sim.sector if resting else _sim.last_sector)
	_face.set_shader_parameter("sector_heat", heat * (1.0 if resting or _rolling else 0.35))
	_face.set_shader_parameter("winner", _sim.last_pocket)
	_face.set_shader_parameter("winner_heat", won)
	_face.set_shader_parameter("aged", 0.75 * stage.wear)
	_ember.light_energy = lerpf(_ember.light_energy, heat * 0.55, 1.0 - exp(-4.0 * delta))
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 1.1)
	_flash.visible = _flash.light_energy > 0.0


func _celebrate() -> void:
	var number := _sim.number()
	var color := "" if number == 0 else ", Rot" if RouletteGame.covers(RouletteGame.RED, number) else ", Schwarz"
	var name := "%d%s" % [number, color]
	var payout := _sim.last_payout
	_hear(&"tock", -8.0, 1.2)
	if payout > 0:
		_hear(&"bell", -12.0, 1.2)
	if stage.active == _station:
		stage.react(clampf(0.35 + payout / (12.0 * _sim.last_chip), 0.0, 1.0) if payout > 0 else -0.7 if randf() < 0.3 else 0.0, SPOT + _tilt.position)
	if payout == 0:
		_say("%s. Nichts dabei%s" % [name, ", aber der Ruckhebel ist geladen." if _sim.losses >= RouletteSim.JERK_FULL else ", der Ruckhebel lädt."], Hud.DIM)
		return
	var chips := 0
	for count: int in _sim.last_bets.values():
		chips += count
	var times := payout / maxi(1, chips * _sim.last_chip)
	_say("%s%s:  +%s" % ["Geruckt! " if _sim.last_jerked else "", name, Hud.number(payout)], Hud.GOLD)
	_flash.light_energy = clampf(0.5 + times / 8.0, 0.6, 2.2)
	if stage.back_openness > 0.0:
		_coins.amount = clampi(10 + times * 6, 12, 80)
		_coins.restart()
	if times >= 9:
		_hear(&"hour_chime", -7.0, 1.25)
		stage.hud.announce("Volltreffer!", "Die %d bringt %s Knöpfe" % [number, Hud.number(payout)])


func _write_panel() -> void:
	var waiting := simulation.now_usec >= _sim.ready_usec
	_throw_button.modulate.a = 1.0 if waiting and not _bets.is_empty() else 0.6
	for i in _chip_buttons.size():
		_chip_buttons[i].visible = i < _sim.open_chips(simulation)
		_chip_buttons[i].disabled = i > 0 and simulation.buttons < RouletteSim.CHIPS[i] and waiting
	_board.show_bets(_bets, _sim.last_sector if not waiting else _sim.sector, -1 if waiting or _rolling else _sim.number())
	var gain := _sim.jerk_gain(simulation)
	_jerk_button.disabled = gain <= 0
	if gain > 0:
		_set_text(_jerk_button, "Ruck!  +%s" % Hud.number(gain))
	elif _sim.losses >= RouletteSim.JERK_FULL:
		_set_text(_jerk_button, "Ruck bereit")
	else:
		_set_text(_jerk_button, "Ruck  %d / %d" % [_sim.losses, RouletteSim.JERK_FULL])
	_jerk_button.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.7, 1.2, 0.8), 0.5 + 0.5 * sin(_clock * 8.0)) if gain > 0 else Color.WHITE

	var trip: TripSim = simulation.get_module(&"trip")
	var train: TrainSim = simulation.get_module(&"train")
	var driving := trip.phase == TripSim.Phase.DRIVING
	var fall_usec := _sim.fall_usec if _rolling else simulation.now_usec + RouletteSim.ROLL_USEC
	var lean := _sim.last_lean if _rolling else _sim.lean_if_thrown(simulation)
	_track.show_way(train.roulette_place(simulation, simulation.now_usec), train.roulette_place(simulation, fall_usec), driving, lean)
	var text := "Zug steht:\nkeine Schräglage"
	if driving:
		text = "Kugel fällt in der Kurve,\ndie Glut zieht" if lean > 0.5 else "Kugel fällt fast gerade" if lean > 0.1 else "Kugel fällt auf der Geraden,\ndie Glut zieht nicht"
	_set_text(_outlook, text)
	_outlook.add_theme_color_override("font_color", Hud.GOLD if lean > 0.5 else Hud.DIM)


func _hear(id: StringName, db: float, pitch := 1.0) -> void:
	if stage.back_openness > 0.0:
		Sound.play(id, db, pitch)


func _say(text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)


static func _set_text(target: Object, text: String) -> void:
	if target.get("text") != text:
		target.set("text", text)
