extends ModuleView
## Der Schuldschein hängt über dem Sparschwein am Heizrohr. Jede Rate bekommt einen Stempel, nach
## der letzten hängt dort der Zugbrief im Messingrahmen.

const SPOT := Vector3(9.92, 2.2, -1.52)
const PAPER := Vector2(0.62, 0.82)

var _debt: DebtSim
var _paper: Node3D
var _shown := -1
var _station: Station
var _calling := false
var _seen_revision := -1
var _speech := Hud.label("", 21, Hud.CREAM)
var _rows: Array[Dictionary] = []  ## {"mark", "price", "perk"}
var _saved := Hud.bar(420, 14)  ## wie viel von der nächsten Rate schon da ist
var _pay := Hud.button("", true)


func setup(sim: SimModule) -> void:
	_debt = sim
	_station = Station.new({
		"title": "Schuldschein", "icon": Hud.Icon.PAPER, "range_x": Vector2(9.5, 10.1), "stand": Vector2(9.6, 0.5), "facing": 170.0,
		"camera_from": Vector3(9.2, 2.7, 4.4), "camera_at": Vector3(9.55, 1.3, -1.0),
		"panel": _build_panel(), "primary": func() -> void: pass, "open": _debt.is_known(simulation),
	})
	stage.stations.append(_station)


func _build_panel() -> Control:
	var panel := Hud.panel("Schuldschein")
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_speech)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 3)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for rate in DebtSim.RATES:
		var mark := Hud.label("", 17, Hud.DIM)
		var price := Hud.label(Hud.number(rate["price"]), 18, Hud.CREAM)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var perk := Hud.label(rate["perk"], 18, Hud.CREAM)
		for line: Label in [mark, price, perk]:
			grid.add_child(line)
		_rows.append({"mark": mark, "price": price, "perk": perk})
	rows.add_child(grid)
	_saved.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(_saved)
	_pay.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pay.pressed.connect(func() -> void: submitted.emit(&"debt", &"pay", {}))
	rows.add_child(_pay)
	return panel


func refresh(_delta: float) -> void:
	if simulation.revision != _seen_revision:
		_seen_revision = simulation.revision
		_station.open = _debt.is_known(simulation)
		_hang()
		_write()
	var ready := _debt.is_open(simulation) and stage.hud.visible_buttons() >= _debt.price() and _debt.can_pay(simulation)
	_pay.disabled = not ready
	if _saved.is_visible_in_tree():
		_saved.value = 100.0 * minf(1.0, float(stage.hud.visible_buttons()) / _debt.price())
	if ready != _calling:
		_calling = ready
		stage.hud.set_calling(_station, ready)


func _write() -> void:
	for i in _rows.size():
		var paid := i < _debt.paid
		_rows[i]["mark"].text = "bezahlt" if paid else "Rate %d" % (i + 1)
		for part: String in _rows[i]:
			(_rows[i][part] as Label).modulate = Color(0.62, 0.55, 0.5) if paid else Color(1.0, 0.72, 0.42) if i == _debt.paid else Color.WHITE
	_pay.visible = not _debt.is_free()
	_saved.visible = not _debt.is_free()
	if _debt.is_free():
		_speech.text = "„Bezahlt ist bezahlt. Der Zug gehört dir, bis zur letzten Niete.“"
		return
	_pay.text = "Rate %d zahlen: %s Knöpfe" % [_debt.paid + 1, Hud.number(_debt.price())]
	if not _debt.is_open(simulation):
		_speech.text = "„Fürs Fundbüro brauchst du erst einen zweiten Waggon. Frag an der Bar.“"
	else:
		_speech.text = "„Noch %s Knöpfe. Keine Frist, ich laufe nicht weg.“" % Hud.number(_debt.rest())


func _hang() -> void:
	var shown := _debt.paid if _debt.is_known(simulation) else -1
	if shown == _shown:
		return
	if _shown >= 0 and shown > _shown:
		Sound.play(&"piston", -7.0, 0.85)  # der Stempel
	_shown = shown
	if _paper != null:
		_paper.queue_free()
	_paper = Node3D.new()
	_paper.position = SPOT
	stage.interior.add_child(_paper)
	var tin := TinMesh.new()
	var ink := Color(0.13, 0.08, 0.06)
	if _debt.is_free():
		tin.box(Vector3(PAPER.x + 0.16, PAPER.y + 0.16, 0.05), Figures.BRASS, Vector3.ZERO, Vector3.ZERO, TinMesh.Finish.METAL)
	else:
		tin.barrel(0.02, 0.06, Figures.IRON, Vector3(0, PAPER.y / 2.0 - 0.05, 0.05), Vector3(90, 0, 0), TinMesh.Finish.METAL, 8)
	tin.box(Vector3(PAPER.x, PAPER.y, 0.012), Color(0.66, 0.56, 0.4), Vector3(0, 0, 0.026), Vector3.ZERO, TinMesh.Finish.CLOTH)
	for i in 5:
		tin.box(Vector3([0.4, 0.46, 0.36, 0.44, 0.3][i], 0.012, 0.004), ink, Vector3([-0.05, -0.02, -0.07, -0.03, -0.1][i], 0.13 - i * 0.1, 0.034), Vector3.ZERO, TinMesh.Finish.PLAIN)
	for i in _debt.paid:
		# Stempel, nie ganz gerade
		var at := Vector3([0.12, -0.14, 0.13, -0.1, 0.02][i], 0.1 - i * 0.095, 0.036 + i * 0.001)
		tin.ring(0.052, 0.068, Color(0.6, 0.07, 0.03), at, Vector3(90, 0, 0), TinMesh.Finish.PLAIN, 24)
		tin.box(Vector3(0.17, 0.035, 0.006), Color(0.6, 0.07, 0.03), at, Vector3(0, 0, [14, -9, 6, -16, 10][i]), TinMesh.Finish.PLAIN)
	tin.build(_paper)
	var title := Label3D.new()
	title.text = "Zugbrief" if _debt.is_free() else "Schuldschein"
	title.font = Hud.FONT
	title.font_size = 64
	title.pixel_size = 0.0013
	title.outline_size = 0
	title.modulate = ink
	title.position = Vector3(0, 0.26, 0.036)
	_paper.add_child(title)
	_paper.rotation_degrees.z = 0.0 if _debt.is_free() else -2.5
