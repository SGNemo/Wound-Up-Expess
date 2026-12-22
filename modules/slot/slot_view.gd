extends ModuleView
## Der alte Automat am Ende des Waggons und seine Bedienung.

const SPOT := Vector3(-3.55, 0, -0.85)
const REEL_STOPS: Array[float] = [0.42, 0.66, 0.92]  ## Anteil der Drehzeit, zu dem Walze i steht
const REEL_TURNS: Array[int] = [5, 8, 11]
const SYMBOL_COUNT := 5
const VISIBLE_SYMBOLS := 1.5
## Vielfaches -> Streifenplatz in symbols.svg. Die Staubmaus gewinnt nie.
const SYMBOL_OF: Dictionary[int, int] = {2: 0, 3: 1, 5: 2, 12: 3}
const NAME_OF: Dictionary[int, String] = {2: "Knöpfe", 3: "Kirschen", 5: "Glocken", 12: "Loks"}

var _sim: SlotSim
var _reels: Array[StandardMaterial3D] = []
var _stops: Array[int] = [0, 4, 1]  ## Symbol je Walze
var _seen_ready := 0
var _spinning := false
var _handle: Node3D
var _lamp := Shapes.glowing(Color(1.0, 0.75, 0.3), 0.25)
var _glow := 0.0
var _flash := OmniLight3D.new()
var _coins := CPUParticles3D.new()
var _stake := 1
var _stake_buttons: Array[Button] = []
var _spin_button: Button
var _result: Label
var _hoard: Label


func setup(sim: SimModule) -> void:
	_sim = sim
	_seen_ready = _sim.ready_usec
	var machine := Node3D.new()
	machine.position = SPOT
	machine.rotation_degrees = Vector3(0, 6, 2.5)  # steht schon lange schief
	stage.interior.add_child(machine)
	_build_machine(machine)
	stage.stations.append(Station.new({
		"title": "Alter Automat", "range_x": Vector2(-9.0, -2.2), "stand": Vector2(-2.45, 0.4), "facing": -75.0,
		"camera_from": Vector3(-2.7, 2.7, 6.0), "camera_at": Vector3(-3.05, 1.02, -0.6),
		"panel": _build_panel(), "primary": _spin,
	}))
	_show_result("Drei gleiche gewinnen.")


func _build_machine(machine: Node3D) -> void:
	var red := Color(0.7, 0.1, 0.08)
	var gold := Figures.GOLD
	var tin := TinMesh.new()
	tin.box(Vector3(1.5, 0.12, 0.95), Figures.BLACK, Vector3(0, 0.06, 0))
	tin.box(Vector3(1.4, 1.55, 0.85), red, Vector3(0, 0.87, 0))
	tin.cylinder(0.7, 0.7, 0.85, red, Vector3(0, 1.64, 0), Vector3(90, 0, 0))
	tin.cylinder(0.74, 0.74, 0.1, gold, Vector3(0, 1.64, 0.4), Vector3(90, 0, 0), TinMesh.Finish.METAL)
	tin.cylinder(0.63, 0.63, 0.03, Color(0.42, 0.05, 0.05), Vector3(0, 1.66, 0.445), Vector3(90, 0, 0))
	tin.box(Vector3(1.28, 0.62, 0.06), gold, Vector3(0, 1.24, 0.42), Vector3.ZERO, TinMesh.Finish.METAL)
	tin.box(Vector3(1.3, 0.05, 0.5), gold, Vector3(0, 0.62, 0.5), Vector3.ZERO, TinMesh.Finish.METAL)
	tin.box(Vector3(1.3, 0.16, 0.05), gold, Vector3(0, 0.68, 0.74), Vector3.ZERO, TinMesh.Finish.METAL)
	tin.box(Vector3(0.5, 0.2, 0.03), Figures.BLACK, Vector3(0, 0.8, 0.43))
	# Flicken und Nieten: Der Kasten hat schon einiges hinter sich.
	tin.box(Vector3(0.34, 0.24, 0.02), Color(0.5, 0.42, 0.33), Vector3(-0.42, 0.32, 0.435), Vector3(0, 0, 9))
	for corner: Vector2 in [Vector2(-0.55, 0.24), Vector2(-0.3, 0.28), Vector2(-0.55, 0.36), Vector2(-0.31, 0.4)]:
		tin.sphere(0.02, gold, Vector3(corner.x, corner.y, 0.45), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	tin.build(machine)

	for i in 3:
		var material := StandardMaterial3D.new()
		material.albedo_texture = Hud.SYMBOLS
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.uv1_scale = Vector3(1.0, VISIBLE_SYMBOLS / SYMBOL_COUNT, 1.0)
		var x := (i - 1) * 0.4
		Shapes.box(machine, Vector3(0.36, 0.54, 0.02), Shapes.glowing(Color(0.93, 0.87, 0.74), 0.25), Vector3(x, 1.24, 0.475))
		var quad := QuadMesh.new()
		quad.size = Vector2(0.34, 0.34 * VISIBLE_SYMBOLS)
		Shapes.add_mesh(machine, quad, material, Vector3(x, 1.24, 0.497))
		_reels.append(material)
	Shapes.box(machine, Vector3(1.2, 0.012, 0.01), Shapes.tin(Color(0.8, 0.1, 0.08)), Vector3(0, 1.24, 0.505))

	var name_plate := Label3D.new()
	name_plate.text = "GLÜCK"
	name_plate.font = Hud.FONT
	name_plate.font_size = 64
	name_plate.pixel_size = 0.0042
	name_plate.modulate = Hud.GOLD
	name_plate.outline_size = 0
	name_plate.position = Vector3(0, 1.86, 0.47)
	machine.add_child(name_plate)
	var bulb := SphereMesh.new()
	bulb.radius = 0.12
	bulb.height = 0.24
	Shapes.add_mesh(machine, bulb, _lamp, Vector3(0, 2.42, 0))

	_flash.position = Vector3(0, 1.6, 1.6)
	_flash.light_color = Hud.GOLD
	_flash.light_energy = 0.0
	_flash.omni_range = 1.4
	machine.add_child(_flash)

	_handle = Node3D.new()
	_handle.position = Vector3(0.78, 0.95, 0.1)
	machine.add_child(_handle)
	TinMesh.new() \
		.cylinder(0.09, 0.09, 0.16, Figures.STEEL, Vector3.ZERO, Vector3(0, 0, 90), TinMesh.Finish.METAL) \
		.cylinder(0.035, 0.03, 0.75, Figures.STEEL, Vector3(0.06, 0.38, 0), Vector3.ZERO, TinMesh.Finish.METAL) \
		.sphere(0.11, Color(0.85, 0.1, 0.08), Vector3(0.06, 0.8, 0)) \
		.build(_handle)

	var coin := CylinderMesh.new()
	coin.top_radius = 0.07
	coin.bottom_radius = 0.07
	coin.height = 0.025
	coin.radial_segments = 10
	coin.rings = 0
	coin.material = Shapes.tin(Color(1.0, 0.75, 0.25), 0.6, 0.3)
	_coins.mesh = coin
	_coins.emitting = false
	_coins.one_shot = true
	_coins.local_coords = true
	_coins.lifetime = 1.1
	_coins.explosiveness = 0.75
	_coins.direction = Vector3(0.1, 1.0, 0.9)
	_coins.spread = 24.0
	_coins.initial_velocity_min = 2.0
	_coins.initial_velocity_max = 3.4
	_coins.gravity = Vector3(0, -7.0, 0)
	_coins.angle_max = 360.0
	_coins.particle_flag_rotate_y = true
	_coins.position = Vector3(0, 0.8, 0.55)
	machine.add_child(_coins)


func _build_panel() -> Control:
	var panel := Hud.panel()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	var prizes := HBoxContainer.new()
	prizes.alignment = BoxContainer.ALIGNMENT_CENTER
	prizes.add_theme_constant_override("separation", 6)
	for multiplier in SYMBOL_OF:
		prizes.add_child(Hud.symbol(SYMBOL_OF[multiplier], 28))
		var text := Hud.label("× %d" % multiplier, 20, Hud.CREAM)
		text.custom_minimum_size.x = 58
		prizes.add_child(text)
	rows.add_child(prizes)
	_result = Hud.label("", 24, Hud.CREAM, true)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result.custom_minimum_size = Vector2(500, 62)  # Platz für den größten Gewinn, sonst springt das Feld
	rows.add_child(_result)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 10)
	controls.add_child(Hud.label("Einsatz", 20, Hud.DIM))
	var group := ButtonGroup.new()
	for stake in range(1, SlotSim.MAX_STAKE + 1):
		var choice := Hud.button(str(stake), false)
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = stake == _stake
		choice.add_theme_stylebox_override("pressed", Hud.plate(Hud.GOLD, Hud.CREAM, 2, 10, Vector2(18, 9)))
		choice.add_theme_stylebox_override("hover_pressed", Hud.plate(Hud.GOLD, Hud.CREAM, 2, 10, Vector2(18, 9)))
		choice.add_theme_color_override("font_pressed_color", Color(0.2, 0.1, 0.05))
		choice.add_theme_color_override("font_hover_pressed_color", Color(0.2, 0.1, 0.05))
		choice.pressed.connect(func() -> void: _stake = stake)
		controls.add_child(choice)
		_stake_buttons.append(choice)
	_spin_button = Hud.button("Hebel ziehen", true)
	_spin_button.custom_minimum_size.x = 230
	_spin_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	controls.add_child(_spin_button)
	rows.add_child(controls)
	_hoard = Hud.label("", 16, Hud.DIM)
	_hoard.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_hoard)
	return panel


## Gehalten zieht es weiter, sobald die Walzen stehen.
func _spin() -> void:
	if not _can_spin():
		return
	submitted.emit(&"slot", &"spin", {"stake": _playable_stake()})


func _can_spin() -> bool:
	return not _spinning and not _sim.is_empty() and simulation.now_usec >= _sim.ready_usec


## Reicht es nicht für den gewählten Einsatz, geht der größte mögliche.
func _playable_stake() -> int:
	return clampi(simulation.buttons, 1, _stake)


func refresh(delta: float) -> void:
	if _sim.ready_usec != _seen_ready:
		_seen_ready = _sim.ready_usec
		_spinning = true
		_choose_symbols()
		_show_result("…")
	var progress := 1.0 - (_sim.ready_usec - simulation.now_usec) / float(SlotSim.SPIN_USEC)
	if _spinning and progress >= 1.0:
		_spinning = false
		_celebrate()
	stage.hud.hidden_buttons = _sim.last_payout if _spinning else 0
	if stage.openness <= 0.0:
		return
	for i in 3:
		var turn := clampf(progress / REEL_STOPS[i], 0.0, 1.0) if _spinning else 1.0
		var rest := 1.0 - ease(turn, 0.45)
		var center := (_stops[i] + 0.5) / SYMBOL_COUNT
		_reels[i].uv1_offset.y = center - VISIBLE_SYMBOLS / SYMBOL_COUNT / 2.0 + rest * REEL_TURNS[i]
	var pull := sin(clampf(progress / 0.22, 0.0, 1.0) * PI) if _spinning else 0.0
	_handle.rotation.x = pull * 1.2
	_glow = maxf(0.0, _glow - delta)
	_lamp.emission_energy_multiplier = 0.25 + (2.5 * (0.5 + 0.5 * sin(_glow * 22.0)) if _glow > 0.0 else 0.0)
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 1.2)
	_flash.visible = _flash.light_energy > 0.0
	# Nicht bei jedem Dreh sperren: Eine gesperrte Taste vergisst, dass sie gehalten wird.
	_spin_button.disabled = _sim.is_empty() and not _spinning
	_spin_button.modulate.a = 0.6 if _spinning else 1.0
	if _spin_button.button_pressed:
		_spin()
	for i in _stake_buttons.size():
		_stake_buttons[i].disabled = i > 0 and simulation.buttons < i + 1 and not _spinning
	var hoard := _sim.hoard + (_sim.last_payout if _spinning else 0)
	_hoard.text = "Im Kasten klappern noch %d vergessene Knöpfe." % hoard if hoard > 0 else ""


func _choose_symbols() -> void:
	if SYMBOL_OF.has(_sim.last_multiplier):
		_stops.fill(SYMBOL_OF[_sim.last_multiplier])
		return
	for i in 3:
		_stops[i] = randi_range(0, SYMBOL_COUNT - 1)
	if _stops[0] == _stops[1] and _stops[1] == _stops[2]:
		_stops[2] = (_stops[2] + 1) % SYMBOL_COUNT


func _celebrate() -> void:
	var payout := _sim.last_payout
	if payout > 0:
		_show_result("Drei %s!  +%d" % [NAME_OF[_sim.last_multiplier], payout], Hud.GOLD, 26 + 2 * _sim.last_multiplier)
		_glow = 0.6 if _sim.last_multiplier < 5 else 1.8
		_coins.amount = clampi(payout, 4, 40)
		if stage.openness > 0.0:
			_coins.restart()
		if _sim.last_multiplier >= 5:
			_flash.light_energy = 1.0
	else:
		_show_result("Niete." if simulation.buttons > 0 else "Niete. Der nächste Zug geht aufs Haus.")
	if _sim.is_empty():
		_show_result("Leer geklappert. Ab jetzt verdient der Zug.")


func _show_result(text: String, color := Hud.CREAM, size := 24) -> void:
	_result.add_theme_font_size_override("font_size", size)
	_result.text = text
	_result.add_theme_color_override("font_color", color)
