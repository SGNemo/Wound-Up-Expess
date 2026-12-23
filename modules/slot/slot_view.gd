extends ModuleView
## Der Automat, das Prunkstück des Waggons, steckt in einem alten Lokkessel. Nieten heizen
## das Feuer unten an, die große Druckanzeige zeigt, wie nah die Freispiele sind.
## Das Ergebnis steht beim Ziehen fest, hier wird es nur gezeigt: Walzen halten, Ketten
## leuchten, Glutzeichen füllen ihre Walzen, dann erst zählt der Gewinn.

const SPOT := Vector3(-6.5, 0, -1.15)
const SCREEN := Vector3(0, 2.05, 0.54)
const GAUGE := Vector3(0, 3.44, 0.56)
const GAUGE_SWING := 125.0  ## Grad links und rechts der Mitte
const HIT_SECONDS := 1.0  ## so lange bleibt jede Gewinnlinie stehen
## Der Hebel: Drehpunkt, Länge bis zum Knauf, Winkel in Ruhe und so weit zieht ihn der Heizer.
const LEVER := Vector3(2.02, 1.0, 0.15)
const LEVER_KNOB := Vector3(0.08, 0.78, 0)
const LEVER_REST := 0.3
const LEVER_SWING := 0.75
const START_GRID: Array[int] = [0, 7, 4, 1, 7, 6, 9, 7, 2, 5, 7, 3, 6, 7, 1]
const REEL_STOPS: Array[StringName] = [&"reel_stop_1", &"reel_stop_2", &"reel_stop_3"]
const SWALLOWS: Array[StringName] = [&"swallow_1", &"swallow_2", &"swallow_3"]
## Ab diesem Vielfachen des Einsatzes die große Meldung.
const TITLES: Dictionary[int, String] = {75: "Jackpot!", 30: "Riesengewinn!", 12: "Großer Gewinn!"}
## Ablauf nach neuen Freispielen, in Sekunden: große Meldung, Ziehung, Glutzeichen steht.
const DRAW_FROM := 1.9
const DRAW_TO := 5.2
const DRAW_LAPS := 4  ## so oft läuft der ganze Satz Symbole durch
const SIGN_WIDTH := 0.44  ## Platz je Glutzeichen auf dem Schild
const NORMAL_TINT := Color(0.15, 0.06, 0.045)
const FREE_TINT := Color(0.34, 0.09, 0.02)

var _sim: SlotSim
var _reels: ReelScreen
var _grid := PackedInt32Array(START_GRID)
var _seen_spin := 0
var _busy := false  ## der Gewinn des letzten Drehs steht noch nicht fest
var _drawing := false  ## das neue Glutzeichen ist noch nicht gezogen
var _shown_free := 0  ## Freispiele vor dem laufenden Dreh, damit nichts verraten wird
var _shown_glow := PackedInt32Array()
var _shown_total := 0
var _shown_pressure := 0
var _handle: Node3D
var _gripped := false
var _needle: Node3D
var _heat := 0.0  ## gezeigter Druck, 0 bis 1
var _embers := ShaderMaterial.new()
var _fire := OmniLight3D.new()
var _steam: Haze
var _smoke: Haze
var _marquee := Label3D.new()
var _marquee_symbols: Array[Sprite3D] = []
var _pips := MultiMesh.new()  ## je Glutzeichen drei Lämpchen: auf so vielen Walzen liegt es schon
var _surge := 0.0  ## Feuer schlägt hoch, wenn der Kessel eine Niete schluckt
var _whistle := 0.0  ## Dampfstoß bei großen Gewinnen
var _flash := OmniLight3D.new()
var _coins := CPUParticles3D.new()
var _clock := 0.0
var _since_stop := 0.0
var _festive := 0.0
var _chase := 0.0
var _shown_hit := -1
var _heard_reels := 0  ## so viele Walzen sind hörbar eingerastet
var _heard_fills := 0
var _heard_symbol := 0

var _stake := SlotSim.STAKES[0]
var _stake_buttons: Array[Button] = []
var _stake_label := Hud.label("", 19, Hud.DIM)
var _spin_button: Button
var _auto_button: Button
var _result: Label
var _kettle := Hud.bar(130)
var _kettle_label := Hud.label("", 18, Hud.DIM)
var _station: Station
var _board := SlotBoard.new()
var _board_button: Button


func setup(sim: SimModule) -> void:
	_sim = sim
	_seen_spin = _sim.spin_usec
	_shown_free = _sim.free_left
	_shown_glow = _sim.glow.duplicate()
	_shown_total = _sim.free_total
	_shown_pressure = _sim.pressure
	var machine := Node3D.new()
	machine.position = SPOT
	stage.interior.add_child(machine)
	_build_machine(machine)
	_station = Station.new({
		"title": "Automat", "icon": Hud.Icon.SLOT, "range_x": Vector2(-8.6, -4.1), "stand": Vector2(-4.22, -0.2), "facing": -112.0,
		"camera_from": Vector3(-6.15, 2.6, 7.9), "camera_at": Vector3(-6.15, 1.36, -0.6),
		"panel": _build_panel(), "primary": _spin,
	})
	stage.stations.append(_station)
	_board.visible = false
	stage.hud.corner.add_child(_board)
	_show_result("Drei gleiche, die sich auf Nachbarwalzen berühren, zahlen schon.", Hud.DIM, 20)


func _build_machine(machine: Node3D) -> void:
	var iron := Color(0.3, 0.24, 0.21)
	var rusty := Color(0.55, 0.33, 0.2)
	var brass := Figures.BRASS
	var metal := TinMesh.Finish.METAL
	var middle := Vector3(0, 1.97, 0)
	var radius := 1.84
	var facing := Vector3(90, 0, 0)
	var tin := TinMesh.new()
	# Kessel, von vorn gesehen, mit genietetem Ring
	tin.cylinder(radius, radius, 1.2, iron, middle + Vector3(0, 0, -0.2), facing, TinMesh.Finish.LACQUER, 48)
	tin.ring(radius - 0.09, radius + 0.09, rusty, middle + Vector3(0, 0, 0.4), facing, TinMesh.Finish.LACQUER, 56)
	tin.ring(radius - 0.04, radius + 0.06, brass, middle + Vector3(0, 0, 0.05), facing, metal, 48)
	for i in 30:
		var angle := TAU * i / 30.0
		tin.sphere(0.045, brass, middle + Vector3(cos(angle) * (radius - 0.17), sin(angle) * (radius - 0.17), 0.41), Vector3(1, 1, 0.7), Vector3.ZERO, metal, 8)
	tin.box(Vector3(3.36, 2.2, 0.14), rusty, SCREEN + Vector3(0, 0, -0.08))
	tin.box(Vector3(3.22, 2.08, 0.16), Figures.SOOT, SCREEN + Vector3(0, 0, -0.085), Vector3.ZERO, TinMesh.Finish.PLAIN)
	for x: float in [-1.62, 1.62]:
		for y: float in [-1.04, 1.04]:
			tin.sphere(0.05, brass, SCREEN + Vector3(x, y, 0), Vector3.ONE, Vector3.ZERO, metal, 8)
	# Schild und Feuerloch
	# Das Schild bleibt sauber, sonst liest man die Schrift nicht.
	tin.box(Vector3(2.3, 0.3, 0.1), Color(0.045, 0.03, 0.025), Vector3(0, 0.79, 0.56), Vector3(0, 0, -0.6), TinMesh.Finish.PLAIN)
	tin.box(Vector3(2.38, 0.38, 0.06), rusty, Vector3(0, 0.79, 0.54), Vector3(0, 0, -0.6))
	tin.box(Vector3(2.1, 0.6, 1.15), rusty, Vector3(0, 0.3, 0.02))
	tin.box(Vector3(1.4, 0.46, 0.04), Figures.SOOT, Vector3(0, 0.32, 0.6), Vector3.ZERO, TinMesh.Finish.PLAIN)
	for i in 6:
		tin.box(Vector3(0.06, 0.44, 0.05), iron, Vector3((i - 2.5) * 0.24, 0.32, 0.63))
	for y: float in [0.09, 0.55]:
		tin.box(Vector3(1.5, 0.05, 0.06), iron, Vector3(0, y, 0.63))
	for side: float in [-1.0, 1.0]:
		tin.box(Vector3(0.42, 0.75, 1.0), iron, Vector3(side * 1.32, 0.34, -0.05), Vector3(0, 0, side * 16))
	# Anzeigen: die große läuft mit, die kleinen klemmen
	_add_dial(tin, GAUGE, 0.36)
	for side: float in [-1.0, 1.0]:
		var at := GAUGE + Vector3(side * 0.82, -0.17, -0.03)
		_add_dial(tin, at, 0.19)
		tin.box(Vector3(0.018, 0.15, 0.012), Color(0.55, 0.06, 0.04), at + Vector3(side * 0.03, 0.03, 0.05), Vector3(0, 0, side * -40), TinMesh.Finish.PLAIN)
	# Schlot, Rohre, Ventilrad, Pfeife
	tin.cylinder(0.24, 0.32, 0.9, iron, Vector3(-0.95, 3.95, -0.35), Vector3(0, 0, 2))
	tin.cylinder(0.05, 0.05, 0.45, brass, Vector3(0.85, 3.8, 0.0), Vector3.ZERO, metal, 12)
	tin.cylinder(0.08, 0.08, 0.16, brass, Vector3(0.85, 4.05, 0.0), Vector3.ZERO, metal, 12)
	tin.cylinder(0.075, 0.075, 2.6, rusty, Vector3(-2.06, 1.9, 0.1), Vector3.ZERO, TinMesh.Finish.LACQUER, 14)
	for y: float in [0.62, 3.18]:
		tin.cylinder(0.075, 0.075, 0.75, rusty, Vector3(-1.72, y, 0.1), Vector3(0, 0, 90), TinMesh.Finish.LACQUER, 14)
		tin.sphere(0.1, rusty, Vector3(-2.06, y, 0.1), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.LACQUER, 12)
	for y: float in [1.2, 2.6]:
		tin.cylinder(0.11, 0.11, 0.1, iron, Vector3(-2.06, y, 0.1))
	tin.ring(0.17, 0.22, Color(0.62, 0.16, 0.12), Vector3(-2.06, 1.9, 0.28), facing, TinMesh.Finish.LACQUER)
	for i in 3:
		tin.box(Vector3(0.03, 0.4, 0.025), iron, Vector3(-2.06, 1.9, 0.28), Vector3(0, 0, i * 60))
	tin.build(machine)

	var glow := TinMesh.new()
	glow.box(Vector3(1.3, 0.4, 0.02), Color.WHITE, Vector3(0, 0.32, 0.615))
	_embers.shader = preload("res://app/fire.gdshader")
	_embers.set_shader_parameter("middle", Vector2(0, 0.32))
	glow.build(machine).material_override = _embers
	_fire.position = Vector3(0, 0.4, 1.15)
	_fire.light_color = Color(1.0, 0.4, 0.1)
	_fire.omni_range = 0.85
	_fire.light_cull_mask = Patina.INSIDE_LAYER
	machine.add_child(_fire)
	_needle = Node3D.new()
	_needle.position = GAUGE + Vector3(0, 0, 0.055)
	machine.add_child(_needle)
	TinMesh.new() \
		.box(Vector3(0.028, 0.32, 0.012), Color(0.62, 0.05, 0.03), Vector3(0, 0.1, 0), Vector3.ZERO, TinMesh.Finish.PLAIN) \
		.cylinder(0.035, 0.035, 0.03, brass, Vector3.ZERO, facing, metal, 12) \
		.build(_needle)

	_reels = ReelScreen.new(Hud.SYMBOLS, SlotGame.PAYING, _grid)
	_reels.position = SCREEN
	machine.add_child(_reels)

	_marquee.font = Hud.FONT
	_marquee.font_size = 96
	_marquee.pixel_size = 0.0026
	_marquee.outline_size = 0
	_marquee.modulate = Color(1.0, 0.66, 0.3)
	_marquee.position = Vector3(0, 0.79, 0.625)
	machine.add_child(_marquee)
	for i in SlotSim.MAX_GLOW:
		var sprite := Sprite3D.new()
		sprite.texture = Hud.SYMBOLS
		sprite.region_enabled = true
		sprite.pixel_size = 0.3 / Hud.SYMBOLS.get_width()
		sprite.position = Vector3(0.88 - SIGN_WIDTH * i, 0.79, 0.625)
		sprite.visible = false
		machine.add_child(sprite)
		_marquee_symbols.append(sprite)
	_build_pips(machine)

	_flash.position = Vector3(0, 2.0, 2.0)
	_flash.light_color = Hud.GOLD
	_flash.light_energy = 0.0
	_flash.omni_range = 1.6
	_flash.light_cull_mask = Patina.INSIDE_LAYER
	machine.add_child(_flash)

	_handle = Node3D.new()
	_handle.position = LEVER
	_handle.rotation.x = LEVER_REST
	machine.add_child(_handle)
	TinMesh.new() \
		.cylinder(0.13, 0.13, 0.2, iron, Vector3.ZERO, Vector3(0, 0, 90)) \
		.cylinder(0.04, 0.03, LEVER_KNOB.y, brass, Vector3(0.08, LEVER_KNOB.y / 2.0, 0), Vector3.ZERO, metal) \
		.sphere(0.085, Color(0.7, 0.2, 0.13), LEVER_KNOB) \
		.build(_handle)
	_smoke = Haze.new([
		[Vector3(-0.97, 4.4, -0.35), 1.7, 1.0, 0.1], [Vector3(-0.97, 4.4, -0.35), 1.7, 1.0, 0.1], [Vector3(-0.97, 4.4, -0.35), 1.7, 1.0, 0.1],
	], Color(0.3, 0.25, 0.22))
	_steam = Haze.new([
		[Vector3(0.85, 4.1, 0.1), 1.3, 1.0, 0.5], [Vector3(0.85, 4.1, 0.1), 1.3, 1.0, 0.5],
		[Vector3(-2.05, 3.2, 0.3), 1.0, 0.9, 0.4], [Vector3(2.0, 0.5, 0.5), 1.1, 0.8, 0.35], [Vector3(-1.9, 0.5, 0.5), 1.1, 0.8, 0.35],
	], Color(0.72, 0.66, 0.6))
	machine.add_child(_smoke)
	machine.add_child(_steam)
	_build_coins(machine)


func _build_pips(machine: Node3D) -> void:
	var lamp := SphereMesh.new()
	lamp.radius = 0.03
	lamp.height = 0.03
	lamp.radial_segments = 10
	lamp.rings = 4
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	lamp.material = look
	_pips.transform_format = MultiMesh.TRANSFORM_3D
	_pips.use_colors = true
	_pips.mesh = lamp
	_pips.instance_count = SlotSim.MAX_GLOW * SlotGame.FILLS_NEEDED
	_pips.visible_instance_count = 0
	for i in _pips.instance_count:
		var at := Vector3(1.075 - SIGN_WIDTH * (i / SlotGame.FILLS_NEEDED), 0.7 + 0.09 * (i % SlotGame.FILLS_NEEDED), 0.62)
		_pips.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	var lamps := MultiMeshInstance3D.new()
	lamps.multimesh = _pips
	machine.add_child(lamps)


## Zifferblatt mit Strichen, die letzten beiden rot.
func _add_dial(tin: TinMesh, at: Vector3, radius: float) -> void:
	var facing := Vector3(90, 0, 0)
	tin.cylinder(radius, radius, 0.08, Figures.BRASS, at, facing, TinMesh.Finish.METAL, 28)
	tin.with_rust(0.05)
	tin.cylinder(radius * 0.86, radius * 0.86, 0.085, Color(0.82, 0.74, 0.58), at + Vector3(0, 0, 0.002), facing, TinMesh.Finish.LACQUER, 28)
	tin.with_rust(-1.0)
	for i in 9:
		var angle := lerpf(-GAUGE_SWING, GAUGE_SWING, i / 8.0)
		var out := Vector3(sin(deg_to_rad(angle)), cos(deg_to_rad(angle)), 0)
		tin.box(Vector3(radius * 0.06, radius * 0.22, 0.01), Color(0.65, 0.07, 0.04) if i > 6 else Figures.SOOT, at + out * radius * 0.68 + Vector3(0, 0, 0.045), Vector3(0, 0, -angle), TinMesh.Finish.PLAIN)


func _build_coins(machine: Node3D) -> void:
	var coin := CylinderMesh.new()
	coin.top_radius = 0.08
	coin.bottom_radius = 0.08
	coin.height = 0.025
	coin.radial_segments = 12
	coin.rings = 0
	coin.material = Shapes.tin(Color(1.0, 0.72, 0.25), 0.6, 0.25)
	_coins.mesh = coin
	_coins.emitting = false
	_coins.one_shot = true
	_coins.local_coords = true
	_coins.lifetime = 1.5
	_coins.explosiveness = 0.6
	_coins.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_coins.emission_box_extents = Vector3(1.1, 0.02, 0.1)
	_coins.direction = Vector3(0, 1.0, 0.5)
	_coins.spread = 22.0
	_coins.initial_velocity_min = 2.6
	_coins.initial_velocity_max = 4.6
	_coins.gravity = Vector3(0, -7.0, 0)
	_coins.angle_max = 360.0
	_coins.particle_flag_rotate_y = true
	_coins.position = Vector3(0, 0.85, 0.75)
	machine.add_child(_coins)


func _build_panel() -> Control:
	var panel := Hud.panel("Automat")
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 800
	rows.add_theme_constant_override("separation", 7)
	panel.add_child(rows)
	_result = Hud.label("", 24, Hud.CREAM)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result.custom_minimum_size.y = 40
	rows.add_child(_result)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 8)
	controls.add_child(_stake_label)
	var group := ButtonGroup.new()
	for stake in SlotSim.STAKES:
		var choice := Hud.toggle(str(stake))
		choice.button_group = group
		choice.button_pressed = stake == _stake
		choice.pressed.connect(func() -> void: _stake = stake)
		controls.add_child(choice)
		_stake_buttons.append(choice)
	_spin_button = Hud.button("Drehen", true)
	_spin_button.custom_minimum_size.x = 190
	_spin_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	controls.add_child(_spin_button)
	_auto_button = Hud.toggle("Auto")
	controls.add_child(_auto_button)
	rows.add_child(controls)

	var below := HBoxContainer.new()
	below.add_theme_constant_override("separation", 12)
	below.add_child(Hud.icon(Hud.Icon.GAUGE, 24, Hud.GOLD))
	below.add_child(_kettle)
	_kettle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	below.add_child(_kettle_label)
	_board_button = Hud.toggle("Gewinnchancen")
	_board_button.add_theme_font_size_override("font_size", 16)
	_board_button.tooltip_text = "2,5× heißt: zweieinhalb Mal der Einsatz.\nSchlüssel ersetzen alles außer Fahrscheine."
	below.add_child(_board_button)
	rows.add_child(below)
	return panel


func _spin() -> void:
	if simulation.now_usec >= _sim.ready_usec:
		submitted.emit(&"slot", &"spin", {"stake": _playable_stake()})


## Reicht es nicht für den gewählten Einsatz, geht der größte mögliche.
func _playable_stake() -> int:
	var best := SlotSim.STAKES[0]
	for stake in SlotSim.STAKES.slice(0, _sim.open_stakes(simulation)):
		if stake <= mini(_stake, simulation.buttons):
			best = stake
	return best


func refresh(delta: float) -> void:
	_clock += delta
	if _sim.spin_usec != _seen_spin:
		_seen_spin = _sim.spin_usec
		_start_reels()
	if _busy and simulation.now_usec >= _sim.filled_usec:
		_busy = false
		_since_stop = 0.0
		_shown_hit = -1
		_shown_free = _sim.free_left
		_shown_total = _sim.free_total
		_shown_pressure = _sim.pressure
		_celebrate()
	if _drawing and _since_filled() >= DRAW_TO:
		_drawing = false
		_shown_glow = _sim.glow.duplicate()
		_whistle = 1.0
		_hear(&"forge", -6.0)
		_hear(&"steam_burst", -9.0)
		_show_result("%s ist %sGlutzeichen: Ab %d Walzen füllt es sie ganz." % [
			SlotGame.NAMES[_sim.last_drawn], "das " if _sim.glow.size() == 1 else "auch ein ", SlotGame.FILLS_NEEDED], Hud.GOLD)
	stage.hud.hide_buttons(&"slot", _sim.last_payout if _busy else 0)
	var here := stage.active == _station and not stage.scripted
	if here and (_auto_button.button_pressed or _shown_free > 0 or _spin_button.button_pressed):
		_spin()
	_since_stop += delta
	_festive = move_toward(_festive, 1.0 if _shown_free > 0 else 0.0, delta * 0.7)
	if stage.openness <= 0.0:
		return
	_draw_reels()
	_draw_stamp()
	_chase = fposmod(_chase + delta * lerpf(0.25, 1.6, clampf(_festive, 0.0, 1.0)), 1.0)
	_reels.animate(0.5 - 0.5 * cos(_clock * 7.0), _chase, clampf(_festive, 0.0, 1.0), 0.5 * stage.wear,
		FREE_TINT if _shown_free > 0 or (_busy and _sim.last_free) else NORMAL_TINT)
	_move_lever(here)
	_stoke(delta)
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 0.9)
	_flash.visible = _flash.light_energy > 0.0
	_write_panel()
	_board.visible = here and _board_button.button_pressed and not stage.hud.corner_taken
	if _board.visible:
		_board.move_to_front()  # in der Ecke unter den Fahrplan
		if not _busy and not _drawing:
			_board.want(_sim.is_lucky(), _shown_glow if _shown_free > 0 else PackedInt32Array(),
				SlotSim.EXTRA_FREE_SPINS * UpgradeSim.level_of(simulation, &"tickets"), _sim.pressure_full(simulation), _sim.free_stake)
		_board.refresh()


## Der Heizer hat die Hand am Hebel, solange er hier steht, und schaut den Walzen zu.
func _move_lever(here: bool) -> void:
	# Eine Zehntelsekunde Vorlauf, damit die Hand schon da ist.
	var pull := (simulation.now_usec - _sim.spin_usec) / 7e5 - 0.15 if _busy else 1.0
	_handle.rotation.x = LEVER_REST + sin(clampf(pull, 0.0, 1.0) * PI) * LEVER_SWING
	var machine := _handle.get_parent_node_3d().transform
	if here and stage.stoker.is_settled():
		stage.stoker.hold(0, machine * _handle.transform * (LEVER_KNOB + Vector3(0, 0.05, 0.05)))
		if _busy or _drawing:
			stage.stoker.watch(machine * SCREEN)
	elif _gripped:
		stage.stoker.release(0)
	_gripped = here


## Sekunden, seit der Gewinn des letzten Drehs feststeht.
func _since_filled() -> float:
	return (simulation.now_usec - _sim.filled_usec) / 1e6


## Feuer, Zeiger und Dampf folgen dem Druck im Kessel.
func _stoke(delta: float) -> void:
	var goal := 1.0 if _shown_free > 0 else float(_shown_pressure) / _sim.pressure_full(simulation)
	_heat = lerpf(_heat, goal, 1.0 - exp(-3.0 * delta))
	var flicker := 0.85 + 0.1 * sin(_clock * 11.0) + 0.05 * sin(_clock * 23.7)
	_surge = move_toward(_surge, 0.0, delta * 0.7)
	# Der Schluck kommt an, wenn man ihn hört: kurz nach dem Stillstand.
	var blaze := _surge * smoothstep(0.05, 0.2, _since_stop)
	Sound.keep(&"fire", lerpf(-25.0, -15.0, _heat) + 4.0 * blaze, lerpf(0.9, 1.1, _heat))
	_needle.rotation_degrees.z = -lerpf(-GAUGE_SWING, GAUGE_SWING, minf(_heat + 0.12 * blaze, 1.0)) + sin(_clock * 31.0) * 2.5 * _heat * _heat
	_embers.set_shader_parameter("heat", minf(_heat + 0.45 * blaze, 1.0))
	_embers.set_shader_parameter("clock", fposmod(_clock, 600.0))
	_fire.light_energy = (lerpf(0.7, 3.4, _heat) + 3.0 * blaze) * flicker
	_whistle = move_toward(_whistle, 0.0, delta * 0.5)
	_steam.set_density(clampf(maxf((_heat - 0.55) * 1.6, 0.0) + 0.6 * _whistle, 0.0, 1.0))
	_smoke.set_density(lerpf(0.4, 0.95, _heat) * lerpf(0.4, 1.0, stage.wear))
	_smoke.advance(delta)
	_steam.advance(delta)


func _write_panel() -> void:
	var free := _shown_free > 0
	_set_text(_spin_button, "Freispiel" if free else "Drehen")
	# Freispiele laufen mit dem Einsatz, der sie gewonnen hat. Da gibt es nichts zu wählen.
	_set_text(_stake_label, "Mit Einsatz %d" % _sim.free_stake if free else "Einsatz")
	# Nicht bei jedem Dreh sperren: Eine gesperrte Taste vergisst, dass sie gehalten wird.
	_spin_button.modulate.a = 0.6 if simulation.now_usec < _sim.reels_usec else 1.0
	for i in _stake_buttons.size():
		_stake_buttons[i].visible = i < _sim.open_stakes(simulation) and not free
		_stake_buttons[i].disabled = i > 0 and simulation.buttons < SlotSim.STAKES[i] and not _busy
	var full := _sim.pressure_full(simulation)
	_kettle.visible = not free
	_kettle.max_value = full
	_kettle.value = _shown_pressure
	var left := full - _shown_pressure
	var text := "Noch %d Nieten bis zu sicheren Freispielen." % left
	if left == 1:
		text = "Noch eine Niete bis zu sicheren Freispielen."
	elif left < 1:  # „Heißer Kessel“ gekauft, als er fast voll war
		text = "Der Kessel ist voll, der nächste Dreh bringt Freispiele."
	if _sim.is_lucky():
		text = "Noch %d Nieten bis Freispiele. Er klemmt und zahlt zu viel!" % maxi(left, 1)
	if free:
		text = "Freispiele bisher: +%s Knöpfe" % Hud.number(_shown_total)
	_set_text(_kettle_label, text)
	_write_marquee(free or (_busy and _sim.last_free))


## Das Schild am Kessel: Glutzeichen und übrige Freispiele, sonst der letzte Gewinn, der hochzählt.
func _write_marquee(free: bool) -> void:
	var text := "GLÜCK"
	if _drawing:
		text = "GLUTZEICHEN" if _since_filled() >= DRAW_FROM else "FREISPIELE"
	elif free:
		text = "NOCH %d" % _shown_free
	elif not _busy and _sim.last_payout > 0:
		var counted := 1.0 - pow(1.0 - clampf(_since_stop / clampf(0.12 * _sim.last_payout / _sim.last_stake, 0.3, 1.3), 0.0, 1.0), 2.0)
		text = "+%s" % Hud.number(ceili(_sim.last_payout * counted))
	_set_text(_marquee, text)
	var icons := _shown_glow.size() if free and not _drawing else 0
	_marquee.position.x = -SIGN_WIDTH / 2.0 * icons
	_pips.visible_instance_count = icons * SlotGame.FILLS_NEEDED
	for i in _marquee_symbols.size():
		_marquee_symbols[i].visible = i < icons
		if i < icons:
			_marquee_symbols[i].region_rect = Hud.symbol_region(_shown_glow[i])


static func _set_text(target: Object, text: String) -> void:
	if target.get("text") != text:
		target.set("text", text)


func _start_reels() -> void:
	_busy = true
	_drawing = _sim.last_drawn >= 0
	_grid = _sim.last_grid
	_heard_reels = 0
	_heard_fills = 0
	_hear(&"slot_pull", -8.0, randf_range(0.96, 1.04))
	_reels.spin_to(_grid)
	_reels.clear_fill()
	_reels.light([])
	_shown_free = _sim.free_left - _sim.last_award
	_shown_glow = _sim.last_glow
	if _sim.last_free:
		_shown_total = _sim.free_total - _sim.last_payout
		_show_result("Freispiel. Glutzeichen: %s" % ", ".join(_names(_shown_glow)), Hud.GOLD)
	else:
		_show_result("Viel Glück …" if _sim.last_stake <= SlotSim.STAKES[0] else "%d Knöpfe gesetzt …" % _sim.last_stake, Hud.DIM)


static func _names(symbols: PackedInt32Array) -> PackedStringArray:
	var names := PackedStringArray()
	for symbol in symbols:
		names.append(SlotGame.NAMES[symbol])
	return names


func _draw_reels() -> void:
	if not _busy:
		_reels.rest()
		_glow_cells(SlotGame.REELS)
		_show_wins(_since_stop)
		return
	var from := SlotSim.suspense_from(_grid, _sim.last_glow)
	var length := (_sim.reels_usec - _sim.spin_usec) / 1e6
	var extra := SlotSim.SUSPENSE_USEC / 1e6 if from < SlotGame.REELS else 0.0
	var now := (simulation.now_usec - _sim.spin_usec) / 1e6
	var stops := PackedFloat32Array()
	var stopped := 0
	for i in SlotGame.REELS:
		var stop := (length - extra) * (0.42 + 0.145 * i)
		if i >= from:
			stop += extra * (i - from + 1) / (SlotGame.REELS - from)
		stops.append(stop)
		stopped += int(now >= stop)
	_reels.roll(now, stops, from)
	_hear_reels(now, stopped, from)
	_glow_cells(stopped)
	_tell_hope(from, stopped)
	if now < length:
		# Liegende Fahrscheine leuchten schon, während der Rest noch läuft.
		var lit := PackedFloat32Array()
		for i in _grid.size():
			lit.append(0.8 if _grid[i] == SlotGame.TICKET and i / SlotGame.ROWS < stopped else 0.0)
		_reels.light(lit)
	else:
		_show_fills(now - length)


## Glutzeichen glühen auf allen Walzen, die schon stehen.
func _glow_cells(stopped: int) -> void:
	var cells := PackedFloat32Array()
	for i in _grid.size():
		cells.append(float(_sim.last_glow.has(_grid[i]) and i / SlotGame.ROWS < stopped))
	_reels.glow(cells)
	_light_pips(stopped)


## Zählt auf dem Schild mit, wie viele Walzen das Glutzeichen schon hat.
func _light_pips(stopped: int) -> void:
	for i in _shown_glow.size():
		var found := 0
		for reel in stopped:
			found += int(_sim.last_glow.has(_shown_glow[i]) and SlotGame.on_reel(_grid, reel, _shown_glow[i]))
		for k in SlotGame.FILLS_NEEDED:
			var color := Color(0.32, 0.13, 0.06)
			if k < found:
				color = Color(1.0, 0.8, 0.42) if found >= SlotGame.FILLS_NEEDED else Color(1.0, 0.4, 0.08)
			_pips.set_instance_color(i * SlotGame.FILLS_NEEDED + k, color)


## Solange noch Walzen laufen: worauf man gerade hofft.
func _tell_hope(from: int, stopped: int) -> void:
	if stopped < from or stopped >= SlotGame.REELS:
		return
	var hopes := PackedStringArray()
	var text := ""
	for symbol: int in [SlotGame.TICKET] + Array(_sim.last_glow):
		var found := 0
		for reel in stopped:
			found += int(SlotGame.on_reel(_grid, reel, symbol))
		if found == 2:
			hopes.append(SlotGame.NAMES[symbol])
		elif found > 2:
			text = "%s auf %d Walzen!" % [SlotGame.NAMES[symbol], found]
	if text == "" and not hopes.is_empty():
		text = "Noch einmal %s …" % " oder ".join(hopes)
	if text != "" and _result.text != text:
		_show_result(text, Hud.GOLD)


## Erst kurz die beste Kette, dann füllt jedes Glutzeichen seine Walzen, eine nach der anderen.
func _show_fills(now: float) -> void:
	if not _sim.last_hits.is_empty():
		if now < SlotSim.HITS_USEC / 1e6:
			_light_hit(_sim.last_hits[0])
			return
		now -= SlotSim.HITS_USEC / 1e6
	var amounts := PackedFloat32Array([0, 0, 0, 0, 0])
	var symbols := PackedInt32Array([0, 0, 0, 0, 0])
	for fill in _sim.last_fills:
		if now < 0.0:
			break
		_set_text(_result, "%s füllt %d Walzen!" % [SlotGame.NAMES[fill[0]], fill.size() - 2])
		for i in range(2, fill.size()):
			var amount := clampf(now / (SlotSim.FILL_REEL_USEC / 1e6) - (i - 2), 0.0, 1.0)
			if amount > 0.0:
				amounts[fill[i]] = amount
				symbols[fill[i]] = fill[0]
		now -= SlotSim.fill_usec(fill) / 1e6
	var filled := 0
	for amount in amounts:
		filled += int(amount > 0.0)
	if filled > _heard_fills:
		_heard_fills = filled
		_hear(&"piston", -9.0, randf_range(0.95, 1.04))
	_reels.light([])
	_reels.fill(amounts, symbols)


## Ketten nacheinander, danach von vorn. Fahrscheine leuchten zuerst.
## Gefüllte Walzen bleiben stehen, sie sind der größere Gewinn.
func _show_wins(now: float) -> void:
	var tickets := _sim.last_award > 0 and _grid.count(SlotGame.TICKET) >= SlotGame.TICKETS_NEEDED
	var hits: Array[PackedInt32Array] = []
	if _sim.last_fills.is_empty():
		hits = _sim.last_hits
	var steps := hits.size() + int(tickets)
	var step := int(now / HIT_SECONDS) % steps if steps > 0 else -2
	if step == _shown_hit:
		return
	_shown_hit = step
	if step < 0:
		var lit := PackedFloat32Array()
		for i in _grid.size():
			lit.append(float(_sim.last_fills.any(func(fill: PackedInt32Array) -> bool: return fill.slice(2).has(i / SlotGame.ROWS))))
		_reels.light(lit, 0.0 if _sim.last_fills.is_empty() else 1.0)
		if not _sim.last_fills.is_empty():
			_fill_completely()
	elif tickets and step == 0:
		var lit := PackedFloat32Array()
		for symbol in _grid:
			lit.append(float(symbol == SlotGame.TICKET))
		_reels.light(lit, 1.0)
	else:
		_light_hit(hits[step - int(tickets)])


## Auch wenn das Bild dazwischen nicht gezeichnet wurde, steht am Ende das volle.
func _fill_completely() -> void:
	var amounts := PackedFloat32Array([0, 0, 0, 0, 0])
	var symbols := PackedInt32Array([0, 0, 0, 0, 0])
	for fill in _sim.last_fills:
		for reel in fill.slice(2):
			amounts[reel] = 1.0
			symbols[reel] = fill[0]
	_reels.fill(amounts, symbols)


func _light_hit(hit: PackedInt32Array) -> void:
	_reels.light_chain(hit[2], hit.slice(3))


## Die Ziehung: Das Fenster geht auf, alle Symbole laufen durch, immer langsamer, eines bleibt.
func _draw_stamp() -> void:
	var now := _since_filled()
	if _busy or _sim.last_drawn < 0 or now < DRAW_FROM or simulation.now_usec >= _sim.ready_usec:
		_reels.stamp(0.0)
		return
	var closing := (_sim.ready_usec - simulation.now_usec) / 1e6
	var open := smoothstep(0.0, 1.0, minf((now - DRAW_FROM) / 0.35, closing / 0.35))
	var left := 1.0 - clampf((now - DRAW_FROM) / (DRAW_TO - 0.25 - DRAW_FROM), 0.0, 1.0)
	var way := float(DRAW_LAPS * SlotGame.PAYING)
	# Zahlen bleiben positiv, sonst springt das Bild beim Durchlauf.
	var at := _sim.last_drawn + way * left * left * left
	var speed := 3.0 * way * left * left / (DRAW_TO - DRAW_FROM)
	if floori(at) != _heard_symbol:
		_heard_symbol = floori(at)
		_hear(&"knock", -12.0, randf_range(0.96, 1.04))
	_reels.stamp(maxf(open, 0.001), at, clampf(speed * 0.02, 0.0, 0.8), smoothstep(0.0, 0.5, now - DRAW_TO))


func _celebrate() -> void:
	var payout := _sim.last_payout
	var stake := _sim.last_stake
	var times := payout / stake
	_hear_result(times)
	if stage.active == _station:
		var joy := 1.0 if _sim.last_award > 0 else 0.25 + times / 16.0 if times >= 1 else 0.0
		# Über jede Niete den Kopf hängen zu lassen, hielte keiner aus.
		stage.react(clampf(joy, 0.0, 1.0) if joy > 0.0 or payout > 0 or randf() < 0.75 else -0.7, SPOT + SCREEN)
	if payout > 0:
		var text := ""
		if _sim.last_fills.is_empty():
			var best := _sim.last_hits[0]
			text = "%d× %s" % [SlotGame.hit_length(best), SlotGame.NAMES[best[0]]]
			if _sim.last_hits.size() > 1:
				text += " und %d weitere" % (_sim.last_hits.size() - 1)
		else:
			var parts := PackedStringArray()
			for fill in _sim.last_fills:
				parts.append("%d Walzen voll %s" % [fill.size() - 2, SlotGame.NAMES[fill[0]]])
			text = ", ".join(parts)
		# Kleine Gewinne bleiben leise, damit die großen auffallen.
		var small := payout < stake
		_show_result("%s:  +%s" % [text, Hud.number(payout)], Hud.CREAM if small else Hud.GOLD, clampi(26 + times, 26, 38) if not small else 24)
		_festive = maxf(_festive, clampf(times / 4.0, 0.0, 3.0))
		if not small and stage.openness > 0.0:
			_coins.amount = clampi(times * 5, 6, 90)
			_coins.restart()
		_flash.light_energy = clampf(times / 12.0, 0.0, 1.4)
		if times >= SlotSim.BIG_WIN:
			_whistle = 1.0
	else:
		_show_result("Niete. Der nächste Dreh geht aufs Haus." if simulation.buttons < SlotSim.STAKES[0] else "Niete. Der Kessel wird heißer." if not _sim.last_free else "Nichts dabei. Weiter geht’s.", Hud.DIM)
	if _sim.last_award > 0:
		if payout == 0:
			_show_result("Drei Fahrscheine!" if _grid.count(SlotGame.TICKET) >= SlotGame.TICKETS_NEEDED else "Der Kessel kocht über!", Hud.GOLD)
		_festive = 3.0
		_flash.light_energy = 1.4
		_whistle = 1.0
		var text := "Gleich zieht der Kessel dein Glutzeichen"
		if _sim.last_free:
			text = "Und ein weiteres Glutzeichen" if _drawing else "Es geht weiter"
		var why := "Kessel voll: %d Freispiele!"
		if _sim.last_free:
			why = "+%d Freispiele!"
		elif _grid.count(SlotGame.TICKET) >= SlotGame.TICKETS_NEEDED:
			why = "%d Freispiele!"
		stage.hud.announce(why % _sim.last_award, text, DRAW_FROM + 0.2 if _drawing else Hud.MESSAGE_SECONDS)
	elif _sim.last_free and _sim.free_left == 0:
		stage.hud.announce("+%s Knöpfe" % Hud.number(_sim.free_total), "Gewinn aus den Freispielen, das %d-Fache vom Einsatz" % (_sim.free_total / stake))
	else:
		for limit in TITLES:
			if times >= limit:
				stage.hud.announce(TITLES[limit], "+%s Knöpfe" % Hud.number(payout))
				break


func _hear(id: StringName, db: float, pitch := 1.0) -> void:
	if stage.openness > 0.0:
		Sound.play(id, db, pitch)


## Jede Walze schlägt satt an, Fahrscheine bekommen einen Hammerschlag dazu, jeder schwerer als der
## letzte. Das Brummen läuft an und wird mit jeder stehenden Walze tiefer und leiser. Wer noch
## hoffen darf, hört die letzten lauter und schneller. Keine Melodie.
func _hear_reels(now: float, stopped: int, from: int) -> void:
	if stopped < SlotGame.REELS:
		var hoping := stopped >= from
		var pitch := 1.18 if hoping else (1.0 - 0.06 * stopped) * lerpf(0.55, 1.0, smoothstep(0.1, 0.7, now))
		Sound.keep(&"reels", -10.0 if hoping else -14.0 - 1.2 * stopped, pitch)
	while _heard_reels < stopped:
		_hear(REEL_STOPS.pick_random(), -7.0 + 0.5 * _heard_reels, randf_range(0.95, 1.05))
		if SlotGame.on_reel(_grid, _heard_reels, SlotGame.TICKET):
			var tickets := 0
			for reel in _heard_reels + 1:
				tickets += int(SlotGame.on_reel(_grid, reel, SlotGame.TICKET))
			_hear(&"hammer", -12.0 + 3.0 * tickets, randf_range(0.94, 0.98))
		_heard_reels += 1


## Nur ein Klang je Ergebnis, die Knöpfe klimpern im Geldbeutel. Auch eine Niete bewirkt etwas:
## Der Kessel schluckt sie, das Feuer schlägt hoch, und je voller er ist, desto wuchtiger.
func _hear_result(times: int) -> void:
	if _sim.last_award > 0:
		_hear(&"chime_whistle", -9.0, 0.8)
		_hear(&"swell_big", -7.0)
	elif times >= TITLES.keys().min():
		_hear(&"swell_big", -3.0, 0.92)
		_hear(&"vent", -12.0, 0.8)
	elif times >= SlotSim.BIG_WIN:
		_hear(&"swell_big", -7.0, 1.06)
	elif _sim.last_payout > 0:
		_hear(&"swell", -7.0 + minf(times, 3.0), 1.0 + 0.03 * mini(times, 4))
	else:
		var full := 0.3 if _sim.last_free else float(_shown_pressure) / _sim.pressure_full(simulation)
		_surge = lerpf(0.5, 1.0, full)
		_hear(SWALLOWS.pick_random(), lerpf(-14.0, -9.0, full), lerpf(1.08, 0.88, full) * randf_range(0.97, 1.03))


func _show_result(text: String, color := Hud.CREAM, size := 24) -> void:
	_result.add_theme_font_size_override("font_size", size)
	_result.text = text
	_result.add_theme_color_override("font_color", color)
