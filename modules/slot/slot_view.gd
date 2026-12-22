extends ModuleView
## Der Automat, das Prunkstück des Waggons, steckt in einem alten Lokkessel. Nieten heizen
## das Feuer unten an, die große Druckanzeige zeigt, wie nah die Freispiele sind. Das Ergebnis steht beim Ziehen fest, hier wird es nur gezeigt.

const SPOT := Vector3(-5.1, 0, -1.15)
const SCREEN := Vector3(0, 2.05, 0.54)
const GAUGE := Vector3(0, 3.44, 0.56)
const GAUGE_SWING := 125.0  ## Grad links und rechts der Mitte
const OVERSHOOT := 0.4  ## Walzen federn beim Halten leicht nach
const HIT_SECONDS := 1.0  ## so lange bleibt jede Gewinnlinie stehen
const START_GRID: Array[int] = [0, 5, 3, 1, 5, 4, 7, 5, 6, 4, 5, 2, 3, 5, 0]
## Ab diesem Vielfachen des Einsatzes die große Meldung.
const TITLES: Dictionary[int, String] = {75: "Jackpot!", 30: "Riesengewinn!", 12: "Großer Gewinn!"}
const NORMAL_TINT := Color(0.15, 0.06, 0.045)
const FREE_TINT := Color(0.34, 0.09, 0.02)

var _sim: SlotSim
var _reels := ShaderMaterial.new()
var _grid := PackedInt32Array(START_GRID)
var _seen_spin := 0
var _spinning := false
var _shown_free := 0  ## Freispiele vor dem laufenden Dreh, damit nichts verraten wird
var _shown_factor := 1
var _shown_pressure := 0
var _handle: Node3D
var _needle: Node3D
var _heat := 0.0  ## gezeigter Druck, 0 bis 1
var _embers := Shapes.glowing(Color(1.0, 0.34, 0.06), 1.0)
var _fire := OmniLight3D.new()
var _steam: Haze
var _smoke: Haze
var _marquee := Label3D.new()
var _flash := OmniLight3D.new()
var _coins := CPUParticles3D.new()
var _clock := 0.0
var _since_stop := 0.0
var _festive := 0.0
var _chase := 0.0
var _shown_hit := -1

var _stake := SlotSim.STAKES[0]
var _stake_buttons: Array[Button] = []
var _spin_button: Button
var _auto_button: Button
var _result: Label
var _kettle := ProgressBar.new()
var _kettle_label := Hud.label("", 17, Hud.DIM)
var _station: Station


func setup(sim: SimModule) -> void:
	_sim = sim
	_seen_spin = _sim.spin_usec
	_shown_free = _sim.free_left
	_shown_factor = _sim.free_factor
	_shown_pressure = _sim.pressure
	var machine := Node3D.new()
	machine.position = SPOT
	stage.interior.add_child(machine)
	_build_machine(machine)
	_station = Station.new({
		"title": "Automat", "range_x": Vector2(-9.0, -2.95), "stand": Vector2(-3.05, 0.35), "facing": -95.0,
		"camera_from": Vector3(-4.75, 2.6, 7.9), "camera_at": Vector3(-4.75, 1.36, -0.6),
		"panel": _build_panel(), "primary": _spin,
	})
	stage.stations.append(_station)
	_show_result("10 Linien, von links nach rechts. Gewinne zählen als Vielfaches vom Einsatz.", Hud.DIM, 20)
	_draw_reels()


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
	tin.box(Vector3(2.3, 0.3, 0.1), Color(0.12, 0.09, 0.08), Vector3(0, 0.79, 0.56), Vector3(0, 0, -0.6))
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

	var quad := QuadMesh.new()
	quad.size = Vector2(3.12, 1.98)
	_reels.shader = preload("res://modules/slot/reels.gdshader")
	_reels.set_shader_parameter("symbols", Hud.SYMBOLS)
	_reels.set_shader_parameter("surfaces", Patina.SURFACES)
	_reels.set_shader_parameter("grid", _grid)
	Shapes.add_mesh(machine, quad, _reels, SCREEN)

	_marquee.font = Hud.FONT
	_marquee.font_size = 96
	_marquee.pixel_size = 0.0026
	_marquee.outline_size = 0
	_marquee.modulate = Color(1.0, 0.55, 0.2)
	_marquee.position = Vector3(0, 0.79, 0.625)
	machine.add_child(_marquee)

	_flash.position = Vector3(0, 2.0, 2.0)
	_flash.light_color = Hud.GOLD
	_flash.light_energy = 0.0
	_flash.omni_range = 1.6
	_flash.light_cull_mask = Patina.INSIDE_LAYER
	machine.add_child(_flash)

	_handle = Node3D.new()
	_handle.position = Vector3(2.02, 1.3, 0.15)
	machine.add_child(_handle)
	TinMesh.new() \
		.cylinder(0.13, 0.13, 0.2, iron, Vector3.ZERO, Vector3(0, 0, 90)) \
		.cylinder(0.045, 0.035, 1.05, brass, Vector3(0.08, 0.52, 0), Vector3.ZERO, metal) \
		.sphere(0.13, Color(0.7, 0.2, 0.13), Vector3(0.08, 1.1, 0)) \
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
	var panel := Hud.panel()
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 780
	rows.add_theme_constant_override("separation", 7)
	panel.add_child(rows)
	var prizes := _build_prizes()
	prizes.visible = false
	rows.add_child(prizes)
	_result = Hud.label("", 24, Hud.CREAM)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result.custom_minimum_size.y = 40
	rows.add_child(_result)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 8)
	controls.add_child(Hud.label("Einsatz", 19, Hud.DIM))
	var group := ButtonGroup.new()
	for stake in SlotSim.STAKES:
		var choice := _toggle(str(stake))
		choice.button_group = group
		choice.button_pressed = stake == _stake
		choice.pressed.connect(func() -> void: _stake = stake)
		controls.add_child(choice)
		_stake_buttons.append(choice)
	_spin_button = Hud.button("Drehen", true)
	_spin_button.custom_minimum_size.x = 190
	_spin_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	controls.add_child(_spin_button)
	_auto_button = _toggle("Auto")
	controls.add_child(_auto_button)
	rows.add_child(controls)

	var below := HBoxContainer.new()
	below.add_theme_constant_override("separation", 12)
	_kettle.show_percentage = false
	_kettle.custom_minimum_size = Vector2(150, 12)
	_kettle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kettle.add_theme_stylebox_override("background", Hud.plate(Hud.SHADE, Hud.EDGE, 1, 1, Vector2.ZERO))
	_kettle.add_theme_stylebox_override("fill", Hud.plate(Hud.GLOW, Hud.GOLD, 1, 1, Vector2.ZERO))
	below.add_child(_kettle)
	_kettle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	below.add_child(_kettle_label)
	var help := _toggle("Gewinne")
	help.add_theme_font_size_override("font_size", 16)
	help.toggled.connect(func(on: bool) -> void: prizes.visible = on)
	below.add_child(help)
	rows.add_child(below)
	return panel


static func _toggle(text: String) -> Button:
	var button := Hud.button(text, false)
	button.toggle_mode = true
	for state: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, Hud.plate(Color(0.34, 0.12, 0.04), Hud.GOLD, 2, 1, Vector2(16, 9)))
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color(1.0, 0.82, 0.55))
	return button


## Gewinne als Vielfaches des Einsatzes.
func _build_prizes() -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 4)
	for symbol: int in [SlotGame.SEVEN, SlotGame.DIAMOND, SlotGame.BELL, SlotGame.CHERRY, SlotGame.HEART, SlotGame.SPADE, SlotGame.WILD, SlotGame.TICKET]:
		var row := HBoxContainer.new()
		row.add_child(Hud.symbol(symbol, 42))
		var text := ""
		if symbol == SlotGame.WILD:
			text = "ersetzt alles\nFreispiele: Faktor +1"
		elif symbol == SlotGame.TICKET:
			text = "3 / 4 / 5 irgendwo:\n%d / %d / %d Freispiele" % SlotSim.FREE_SPINS
		else:
			for i in 3:
				text += "%d×  %s%s" % [i + 3, String.num(SlotGame.PAYS[symbol][i] / 10.0).trim_suffix(".0").replace(".", ","), "\n" if i < 2 else ""]
		row.add_child(Hud.label(text, 15, Hud.CREAM))
		grid.add_child(row)
	return grid


func _spin() -> void:
	if not _spinning and simulation.now_usec >= _sim.ready_usec:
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
	if _spinning and simulation.now_usec >= _sim.reels_usec:
		_spinning = false
		_since_stop = 0.0
		_shown_hit = -1
		_shown_free = _sim.free_left
		_shown_factor = _sim.free_factor
		_shown_pressure = _sim.pressure
		_celebrate()
	stage.hud.hide_buttons(&"slot", _sim.last_payout if _spinning else 0)
	var here := stage.active == _station and not stage.scripted
	if here and (_auto_button.button_pressed or _shown_free > 0 or _spin_button.button_pressed):
		_spin()
	_since_stop += delta
	_festive = move_toward(_festive, 1.0 if _shown_free > 0 else 0.0, delta * 0.7)
	if stage.openness <= 0.0:
		return
	_draw_reels()
	_chase = fposmod(_chase + delta * lerpf(0.25, 1.6, _festive), 1.0)
	_reels.set_shader_parameter("chase", _chase)
	_reels.set_shader_parameter("festive", clampf(_festive, 0.0, 1.0))
	var pull := (simulation.now_usec - _sim.spin_usec) / 6e5 if _spinning else 1.0
	_handle.rotation.x = sin(clampf(pull, 0.0, 1.0) * PI) * 1.2
	_stoke(delta)
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 0.9)
	_flash.visible = _flash.light_energy > 0.0
	_write_panel()


## Feuer, Zeiger und Dampf folgen dem Druck im Kessel.
func _stoke(delta: float) -> void:
	var goal := 1.0 if _shown_free > 0 else float(_shown_pressure) / _sim.pressure_full(simulation)
	_heat = lerpf(_heat, goal, 1.0 - exp(-3.0 * delta))
	var flicker := 0.85 + 0.1 * sin(_clock * 11.0) + 0.05 * sin(_clock * 23.7)
	_needle.rotation_degrees.z = -lerpf(-GAUGE_SWING, GAUGE_SWING, _heat) + sin(_clock * 31.0) * 2.5 * _heat * _heat
	_embers.emission_energy_multiplier = lerpf(0.55, 3.2, _heat) * flicker
	_fire.light_energy = lerpf(0.7, 3.4, _heat) * flicker
	_steam.set_density(clampf((_heat - 0.55) * 1.6, 0.0, 0.75))
	_smoke.set_density(lerpf(0.4, 0.95, _heat) * lerpf(0.4, 1.0, stage.wear))
	_smoke.advance(delta)
	_steam.advance(delta)
	_reels.set_shader_parameter("aged", 0.5 * stage.wear)


func _write_panel() -> void:
	var free := _shown_free > 0
	_set_text(_spin_button, "Freispiel" if free else "Drehen")
	# Nicht bei jedem Dreh sperren: Eine gesperrte Taste vergisst, dass sie gehalten wird.
	_spin_button.modulate.a = 0.6 if _spinning else 1.0
	for i in _stake_buttons.size():
		_stake_buttons[i].visible = i < _sim.open_stakes(simulation)
		_stake_buttons[i].disabled = i > 0 and simulation.buttons < SlotSim.STAKES[i] and not _spinning
	var full := _sim.pressure_full(simulation)
	_kettle.max_value = full
	_kettle.value = _shown_pressure
	var left := full - _shown_pressure
	var text := "Noch %d Nieten im Kessel, dann sicher Freispiele." % left
	if left == 1:
		text = "Noch eine Niete im Kessel, dann sicher Freispiele."
	elif left < 1:  # „Heißer Kessel“ gekauft, als er fast voll war
		text = "Der Kessel ist voll, der nächste Dreh bringt Freispiele."
	if _sim.is_lucky():
		text += " Er klemmt und zahlt zu viel!"
	_set_text(_kettle_label, text)
	_set_text(_marquee, "NOCH %d   × %d" % [_shown_free, _shown_factor] if free else "GLÜCK")


static func _set_text(target: Object, text: String) -> void:
	if target.get("text") != text:
		target.set("text", text)


func _start_reels() -> void:
	_spinning = true
	_reels.set_shader_parameter("old_grid", _grid)
	_grid = _sim.last_grid
	_reels.set_shader_parameter("grid", _grid)
	if _sim.last_free:
		_shown_free = maxi(_shown_free - 1, 0)
		_show_result("Freispiel, Gewinne × %d" % _shown_factor, Hud.GOLD)
	else:
		_show_result("Viel Glück …" if _sim.last_stake <= SlotSim.STAKES[0] else "%d Knöpfe gesetzt …" % _sim.last_stake, Hud.DIM)


func _draw_reels() -> void:
	var rest := PackedFloat32Array([0, 0, 0, 0, 0])
	var blur := rest.duplicate()
	var heat := rest.duplicate()
	var travel := PackedInt32Array([99, 99, 99, 99, 99])
	if _spinning:
		var from := SlotSim.suspense_from(_grid)
		var length := (_sim.reels_usec - _sim.spin_usec) / 1e6
		var extra := SlotSim.SUSPENSE_USEC / 1e6 if from < SlotGame.REELS else 0.0
		var now := (simulation.now_usec - _sim.spin_usec) / 1e6
		var last_stop := 0.0
		for i in SlotGame.REELS:
			var stop := (length - extra) * (0.42 + 0.145 * i)
			if i >= from:
				stop += extra * (i - from + 1) / (SlotGame.REELS - from)
			travel[i] = roundi(stop * 11.0) + 3
			var left := clampf(now / stop, 0.0, 1.0) - 1.0
			rest[i] = -travel[i] * left * left * ((1.0 + OVERSHOOT) * left + OVERSHOOT)
			blur[i] = clampf(travel[i] / stop * absf(3.0 * (1.0 + OVERSHOOT) * left * left + 2.0 * OVERSHOOT * left) * 0.02, 0.0, 0.9)
			if i >= from and now >= last_stop and now < stop:
				heat[i] = 1.0
			last_stop = stop
	_reels.set_shader_parameter("travel", travel)
	_reels.set_shader_parameter("rest", rest)
	_reels.set_shader_parameter("blur", blur)
	_reels.set_shader_parameter("heat", heat)
	_reels.set_shader_parameter("pulse", 0.5 - 0.5 * cos(_clock * 7.0))
	_reels.set_shader_parameter("tint", FREE_TINT if _shown_free > 0 or (_spinning and _sim.last_free) else NORMAL_TINT)
	_show_hits()


## Gewinnlinien nacheinander, danach von vorn. Fahrscheine leuchten zuerst.
func _show_hits() -> void:
	var hits: Array[PackedInt32Array] = []
	if not _spinning:
		hits = _sim.last_hits
	var tickets := not _spinning and _sim.last_award > 0 and _grid.count(SlotGame.TICKET) >= SlotGame.TICKETS_NEEDED
	var steps := hits.size() + int(tickets)
	var step := int(_since_stop / HIT_SECONDS) % steps if steps > 0 else -1
	if step == _shown_hit and not _spinning:
		return
	_shown_hit = step
	var lit := PackedFloat32Array()
	lit.resize(SlotGame.REELS * SlotGame.ROWS)
	var strength := 0.0
	if step >= 0:
		if tickets and step == 0:
			for i in lit.size():
				lit[i] = float(_grid[i] == SlotGame.TICKET)
		else:
			var hit: PackedInt32Array = hits[step - int(tickets)]
			var rows: Array = SlotGame.LINES[hit[0]]
			for reel in hit[2]:
				lit[reel * SlotGame.ROWS + rows[reel]] = 1.0
			_reels.set_shader_parameter("line_rows", PackedInt32Array(rows))
			_reels.set_shader_parameter("line_length", hit[2])
			strength = 1.0
	_reels.set_shader_parameter("lit", lit)
	_reels.set_shader_parameter("dim", 1.0 if step >= 0 else 0.0)
	_reels.set_shader_parameter("line_strength", strength)


func _celebrate() -> void:
	var payout := _sim.last_payout
	var times := payout / _sim.last_stake
	if payout > 0:
		var best := _sim.last_hits[0]
		for hit in _sim.last_hits:
			if hit[3] > best[3]:
				best = hit
		var text := "%d× %s" % [best[2], SlotGame.NAMES[best[1]]]
		if _sim.last_hits.size() > 1:
			text += ", %d Linien" % _sim.last_hits.size()
		if _sim.last_factor > 1:
			text += ", × %d" % _sim.last_factor
		_show_result("%s:  +%s" % [text, Hud.number(payout)], Hud.GOLD, clampi(26 + times, 26, 38))
		_festive = maxf(_festive, clampf(times / 4.0, 0.4, 3.0))
		if payout >= _sim.last_stake and stage.openness > 0.0:
			_coins.amount = clampi(times * 5, 6, 90)
			_coins.restart()
		_flash.light_energy = clampf(times / 12.0, 0.0, 1.4)
	else:
		_show_result("Niete. Der nächste Dreh geht aufs Haus." if simulation.buttons < SlotSim.STAKES[0] else "Niete. Der Kessel wird heißer.", Hud.DIM)
	if _sim.last_award > 0:
		_festive = 3.0
		_flash.light_energy = 1.4
		if _sim.last_free:
			stage.hud.announce("+%d Freispiele!" % _sim.last_award, "Es geht weiter")
		else:
			var why := "%d Freispiele!" if _grid.count(SlotGame.TICKET) >= SlotGame.TICKETS_NEEDED else "Kessel voll: %d Freispiele!"
			stage.hud.announce(why % _sim.last_award, "Jeder Joker erhöht den Faktor für alle weiteren Gewinne")
	elif _sim.last_free and _sim.free_left == 0:
		stage.hud.announce("+%s Knöpfe" % Hud.number(_sim.free_total), "Gewinn aus den Freispielen")
	else:
		for limit in TITLES:
			if times >= limit:
				stage.hud.announce(TITLES[limit], "+%s Knöpfe" % Hud.number(payout))
				break


func _show_result(text: String, color := Hud.CREAM, size := 24) -> void:
	_result.add_theme_font_size_override("font_size", size)
	_result.text = text
	_result.add_theme_color_override("font_color", color)
