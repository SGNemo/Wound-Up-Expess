extends ModuleView
## Das Fundbüro in der Ecke des zweiten Waggons: Regal, Theke und ein Schaukasten für die
## Sammelstücke. Der gewählte Koffer steht auf der Theke. Nach dem Gebot decken erst Fuchs und Krähe
## auf, dann fällt der Hammer, dann geht der Deckel auf.

const CORNER := Vector3(10.0, 0, -1.25)
const COUNTER := Vector3(9.85, 0, -0.42)
const COUNTER_TOP := 0.86
const BOARDS: Array[float] = [0.36, 0.86, 1.36]
const LIFT := 4.0  ## Tempo, mit dem ein Koffer auf die Theke kommt

const FOX := 0.7  ## Sekunden nach dem Gebot
const CROW := 1.6
const HAMMER := 2.6
const OPEN := 3.1
const SHOWN := 4.0

var _sim: LuggageSim
var _station: Station
var _office := Node3D.new()  ## alles, was erst mit der zweiten Rate kommt
var _junk := Node3D.new()  ## liegt vorher in der Ecke
var _on_shelf: Array[MeshInstance3D] = []
var _shown_cases: Array = []
var _stage_case: Node3D  ## auf der Theke
var _lid: Node3D
var _picked := 0
var _on_counter: LuggageSim.Case
var _collection := Node3D.new()
var _shown_pieces := -1
var _prize := Sprite3D.new()
var _seen_sold := 0
var _since := INF  ## Sekunden seit dem Gebot
var _step := 0
var _calling := false
var _seen_revision := -1

var _title := Hud.label("", 21, Hud.CREAM)
var _hint := Hud.label("", 17, Hud.DIM)
var _case_row := HFlowContainer.new()
var _case_buttons: Array[Button] = []
var _bid_row := HBoxContainer.new()
var _bids: Array[Button] = []
var _icons: Dictionary[StringName, PieceIcon] = {}
var _set_lines: Dictionary[StringName, Label] = {}


func setup(sim: SimModule) -> void:
	_sim = sim
	_seen_sold = _sim.sold
	stage.back_interior.add_child(_junk)
	stage.back_interior.add_child(_office)
	var junk := TinMesh.new()
	junk.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(10.2, 0.02, -1.35), Vector3(0, 12, 0), 0.9)
	junk.prop(preload("res://app/props/old_tyre.res"), Vector3(10.25, 0.75, -1.3), Vector3(84, 20, 0), 0.7)
	junk.build(_junk)
	_furnish()
	_station = Station.new({
		"title": "Fundbüro", "icon": Hud.Icon.CASE, "back": true, "range_x": Vector2(9.05, 10.4), "stand": Vector2(9.12, 0.45), "facing": 135.0,
		"camera_from": Vector3(9.85, 2.6, 3.7), "camera_at": Vector3(9.8, 0.98, -0.7),
		"panel": _build_panel(), "primary": func() -> void: pass, "open": LuggageSim.is_open(simulation),
	})
	stage.stations.append(_station)


func _furnish() -> void:
	var wood := Color(0.36, 0.25, 0.17)
	var iron := Figures.IRON
	var tin := TinMesh.new()
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.24, 0.24]:
			tin.box(Vector3(0.05, 1.9, 0.05), iron, CORNER + Vector3(x, 0.95, z))
		tin.box(Vector3(0.03, 0.05, 0.46), iron, CORNER + Vector3(x, 1.86, 0))
	for i in BOARDS.size():
		tin.box(Vector3(1.4, 0.045, 0.54), wood.darkened(0.08 * i), CORNER + Vector3(0, BOARDS[i] - 0.024, 0), Vector3(0, 0, [0.5, -0.4, 0.3][i]), TinMesh.Finish.WOOD)
	# Theke aus Kofferblech
	tin.with_joint(TinMesh.Joint.RIVETS, 0.014)
	tin.box(Vector3(1.0, COUNTER_TOP - 0.05, 0.4), Color(0.2, 0.26, 0.22), COUNTER + Vector3(0, (COUNTER_TOP - 0.05) / 2.0, 0))
	tin.with_joint(TinMesh.Joint.NONE)
	tin.box(Vector3(1.12, 0.05, 0.54), wood, COUNTER + Vector3(0, COUNTER_TOP - 0.025, 0), Vector3.ZERO, TinMesh.Finish.WOOD)
	tin.box(Vector3(1.13, 0.02, 0.03), Figures.BRASS, COUNTER + Vector3(0, COUNTER_TOP - 0.02, 0.275), Vector3.ZERO, TinMesh.Finish.METAL)
	# Hammer und Klotz des Auktionators
	tin.cylinder(0.06, 0.065, 0.025, wood.darkened(0.3), COUNTER + Vector3(0.45, COUNTER_TOP + 0.012, 0.13), Vector3.ZERO, TinMesh.Finish.WOOD, 18)
	tin.barrel(0.03, 0.1, wood.lightened(0.05), COUNTER + Vector3(0.45, COUNTER_TOP + 0.055, 0.13), Vector3(0, 25, 90), TinMesh.Finish.WOOD, 14)
	tin.barrel(0.011, 0.2, wood.lightened(0.1), COUNTER + Vector3(0.42, COUNTER_TOP + 0.05, 0.05), Vector3(80, -25, 0), TinMesh.Finish.WOOD, 8)
	# Schaukasten für zwölf Fundstücke
	tin.box(Vector3(1.24, 0.86, 0.05), wood.darkened(0.2), CORNER + Vector3(0, 2.4, -0.42), Vector3.ZERO, TinMesh.Finish.WOOD)
	tin.box(Vector3(1.14, 0.76, 0.02), Color(0.16, 0.05, 0.05), CORNER + Vector3(0, 2.4, -0.39), Vector3.ZERO, TinMesh.Finish.VELVET)
	tin.build(_office)
	_collection.position = CORNER + Vector3(0, 2.4, -0.37)
	_office.add_child(_collection)
	_prize.texture = PieceIcon.ICONS
	_prize.region_enabled = true
	_prize.pixel_size = 0.0014
	_prize.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prize.visible = false
	_office.add_child(_prize)


func _build_panel() -> Control:
	var panel := Hud.panel("Fundbüro")
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 12)
	panel.add_child(halves)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 470
	rows.add_theme_constant_override("separation", 8)
	halves.add_child(rows)
	for line: Label in [_title, _hint]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # sonst schiebt langer Text die Tafel unter die Wegweiser
	rows.add_child(_title)
	_case_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_bid_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bid_row.add_theme_constant_override("separation", 6)
	rows.add_child(_case_row)
	var group := ButtonGroup.new()
	for i in LuggageSim.SHELF + LuggageSim.MORE_SHELF:
		var button := Hud.toggle("")
		button.name = "koffer%d" % i
		button.button_group = group
		button.pressed.connect(_pick.bind(i))
		_case_buttons.append(button)
		_case_row.add_child(button)
	rows.add_child(_hint)
	for level in LuggageGame.BIDS.size():
		var button := Hud.button("", false)
		button.name = "gebot%d" % level
		button.custom_minimum_size.x = 108
		button.pressed.connect(func() -> void: submitted.emit(&"luggage", &"bid", {"case": _picked, "level": level}))
		_bids.append(button)
		_bid_row.add_child(button)
	rows.add_child(_bid_row)
	var sets := GridContainer.new()
	sets.columns = 2
	sets.add_theme_constant_override("h_separation", 8)
	sets.add_theme_constant_override("v_separation", 2)
	for id in LuggageSim.SETS:
		var icons := HBoxContainer.new()
		icons.add_theme_constant_override("separation", 2)
		for piece: StringName in LuggageSim.SETS[id]["pieces"]:
			_icons[piece] = PieceIcon.new(34)
			icons.add_child(_icons[piece])
		sets.add_child(icons)
		_set_lines[id] = Hud.label("%s\n%s" % [LuggageSim.SETS[id]["name"], LuggageSim.SETS[id]["effect"]], 16, Hud.DIM)
		sets.add_child(_set_lines[id])
	halves.add_child(sets)
	return panel


func _pick(at: int) -> void:
	_since = INF
	_picked = at
	_write()
	_place_cases()


func _is_busy() -> bool:
	return _since < SHOWN


func refresh(delta: float) -> void:
	if _sim.sold != _seen_sold:
		_seen_sold = _sim.sold
		if _sim.last != null:
			_since = 0.0
			_step = 0
			# Der Einsatz geht sofort weg, der Inhalt kommt erst mit dem Deckel.
			stage.hud.hide_buttons(&"luggage", _sim.last.value)
	if simulation.revision != _seen_revision:
		_seen_revision = simulation.revision
		var open := LuggageSim.is_open(simulation)
		_station.open = open
		_office.visible = open
		_junk.visible = not open
		if open and not _is_busy():
			_picked = clampi(_picked, 0, maxi(0, _sim.cases.size() - 1))
			_place_cases()
		_write()
	var calling := _station.open and not _is_busy() and _sim.cases.size() >= _sim.shelf()
	if calling != _calling:
		_calling = calling
		stage.hud.set_calling(_station, calling)
	if _is_busy():
		_auction(delta)
	if _station.panel.visible:
		for level in _bids.size():
			_bids[level].disabled = _is_busy() or _since < INF or _sim.cases.is_empty() or stage.hud.visible_buttons() < LuggageGame.bid(_sim.cases[_picked].size, level)
	if stage.back_openness > 0.0 and _stage_case != null:
		_stage_case.position = _stage_case.position.lerp(COUNTER + Vector3(-0.08, COUNTER_TOP, 0.02), 1.0 - exp(-LIFT * delta))


## Schritt für Schritt aufdecken.
func _auction(delta: float) -> void:
	_since += delta
	var result := _sim.last
	var fox := "Fuchs %s" % Hud.number(result.case.rivals[0])
	var crow := "Krähe %s" % Hud.number(result.case.rivals[1])
	if _step == 0:
		_step = 1
		_title.text = "Du bietest %s. Die Umschläge gehen auf …" % Hud.number(result.bid)
		_hint.text = ""
	if _step == 1 and _since >= FOX:
		_step = 2
		_hint.text = fox
		Sound.play(&"latch", -8.0)
	if _step == 2 and _since >= CROW:
		_step = 3
		_hint.text = "%s   ·   %s" % [fox, crow]
		Sound.play(&"latch", -8.0, 0.9)
	if _step == 3 and _since >= HAMMER:
		_step = 4
		Sound.play(&"tock", 0.0, 0.55)  # der Hammer
		var winner := LuggageGame.RIVALS[0] if result.case.rivals[0] >= result.case.rivals[1] else LuggageGame.RIVALS[1]
		_title.text = "Zum Dritten! Der Koffer gehört dir." if result.won else "Zum Dritten! Der Koffer geht an: %s" % winner
		if not result.won:
			_hint.text += "   ·   Dein Gebot behältst du."
			_drop_case()
			_since = SHOWN
			stage.react(-0.3, COUNTER)
	if _step == 4 and result.won and _lid != null and _since < SHOWN:
		_lid.rotation_degrees.x = -105.0 * smoothstep(OPEN, OPEN + 0.6, _since)
	if _step == 4 and result.won and _since >= SHOWN - 0.3:
		_step = 5
		_since = SHOWN
		if _lid != null:
			_lid.rotation_degrees.x = -105.0
		_reveal(result)
	if _since >= SHOWN:
		_write_cases()


func _reveal(result: LuggageSim.Result) -> void:
	stage.hud.hide_buttons(&"luggage", 0)
	Sound.play(&"latch", -5.0, 0.7)
	var gain := result.value - result.bid
	_title.text = "%s: %s Knöpfe wert" % [result.words, Hud.number(result.value)] if result.value > 0 else "%s. Nichts wert." % result.words
	_hint.text = "Bezahlt %s, %s %s" % [Hud.number(result.bid), "Gewinn" if gain >= 0 else "Verlust", Hud.number(absi(gain))]
	stage.react(clampf(float(gain) / (result.bid * 2.0), -0.6, 1.0), COUNTER + Vector3(0, 1, 0))
	if result.piece == &"":
		return
	_hint.text += "   ·   Dazu: %s" % LuggageSim.PIECES[result.piece]
	_prize.region_rect = PieceIcon.region(result.piece)
	_prize.position = COUNTER + Vector3(-0.08, COUNTER_TOP + 0.55, 0.1)
	_prize.visible = true
	Sound.play(&"bell", -10.0)
	_write_sets()
	if result.completed != &"":
		var full := LuggageSim.SETS[result.completed]
		stage.hud.announce("%s ist komplett!" % full["name"], full["effect"])
	else:
		stage.hud.announce("Ein Sammelstück!", LuggageSim.PIECES[result.piece])


func _write() -> void:
	if _is_busy():
		return
	_write_cases()
	_write_sets()
	if _since < INF:
		return  # das letzte Ergebnis bleibt stehen, bis jemand weitermacht
	if _sim.cases.is_empty():
		_title.text = "Das Regal ist leer. Nach der nächsten Fahrt bleibt bestimmt etwas liegen."
		_hint.text = "%d Koffer versteigert, %d davon an dich" % [_sim.sold, _sim.opened] if _sim.sold > 0 else ""
		return
	var case := _sim.cases[_picked]
	_title.text = "%s: %s und %s" % [LuggageGame.SIZES[case.size]["name"], LuggageGame.WEIGHTS[case.weight], LuggageGame.SOUNDS[case.sound]]
	_hint.text = "Solche Koffer sind im Schnitt %s wert." % Hud.number(roundi(LuggageGame.estimate(case.weight, case.sound) * LuggageGame.SIZES[case.size]["base"]))
	if _sim.is_complete(&"marten"):
		_hint.text += " Der Fuchs bietet %s." % Hud.number(case.rivals[0])


func _write_cases() -> void:
	var waiting := _since < INF  # Ergebnis liegt noch da
	for i in _case_buttons.size():
		var button := _case_buttons[i]
		button.visible = i < _sim.cases.size()
		button.set_pressed_no_signal(i == _picked and not waiting)
		if button.visible:
			button.text = "%s %d" % [LuggageGame.SIZES[_sim.cases[i].size]["name"], i + 1]
	_bid_row.visible = not waiting and not _sim.cases.is_empty()
	if _bid_row.visible:
		var size := _sim.cases[_picked].size
		for level in _bids.size():
			_bids[level].text = "%s\n%s" % [LuggageGame.BID_NAMES[level], Hud.number(LuggageGame.bid(size, level))]


func _write_sets() -> void:
	for id in LuggageSim.SETS:
		for piece: StringName in LuggageSim.SETS[id]["pieces"]:
			_icons[piece].show_piece(piece, _sim.pieces.has(piece))
		_set_lines[id].modulate = Color(1.45, 1.35, 1.1) if _sim.is_complete(id) else Color.WHITE
	if _sim.pieces.size() == _shown_pieces:
		return
	_shown_pieces = _sim.pieces.size()
	for old in _collection.get_children():
		old.queue_free()
	var all := LuggageSim.PIECES.keys()
	for piece in _sim.pieces:
		var at := all.find(piece)
		var picture := Sprite3D.new()
		picture.texture = PieceIcon.ICONS
		picture.region_enabled = true
		picture.region_rect = PieceIcon.region(piece)
		picture.pixel_size = 0.0009
		picture.shaded = true
		picture.layers = Patina.INSIDE_LAYER
		picture.position = Vector3((at % 4 - 1.5) * 0.27, (1 - at / 4) * 0.245, 0)
		_collection.add_child(picture)


## Stellt den gewählten Koffer auf die Theke und den Rest ins Regal.
func _place_cases() -> void:
	var picked: LuggageSim.Case = _sim.cases[_picked] if _picked < _sim.cases.size() and _since == INF else null
	if _shown_cases != _sim.cases or picked != _on_counter:
		_shown_cases = _sim.cases.duplicate()
		for old in _on_shelf:
			old.queue_free()
		_on_shelf.clear()
		for i in _sim.cases.size():
			if _sim.cases[i] != picked:
				_on_shelf.append(Suitcases.closed(_sim.cases[i].size).build(_office, _place(i), [-4.0, 5.0, -7.0, 3.0, 6.0][i]))
	if picked == _on_counter:
		return
	if picked == null:
		return  # der offene Koffer bleibt stehen, bis der nächste drankommt
	_drop_case()
	_on_counter = picked
	_stage_case = Node3D.new()
	_stage_case.position = _place(_picked)
	_office.add_child(_stage_case)
	Suitcases.body(picked.size).build(_stage_case)
	Suitcases.contents(picked.size, picked.load).build(_stage_case)
	_lid = Node3D.new()
	_lid.position = Suitcases.hinge(picked.size)
	_stage_case.add_child(_lid)
	Suitcases.lid(picked.size).build(_lid)


static func _place(at: int) -> Vector3:
	return CORNER + Vector3([-0.33, 0.33, -0.33, 0.33, 0.0][at], BOARDS[[1, 1, 0, 0, 2][at]], 0.02)


func _drop_case() -> void:
	_prize.visible = false
	_on_counter = null
	if _stage_case != null:
		_stage_case.queue_free()
		_stage_case = null
		_lid = null
