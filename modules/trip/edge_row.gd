class_name EdgeRow
extends VBoxContainer
## Stellschraube für den Hausvorteil eines Stellplatzes: vier Stufen und was sie für die Gäste heißen.

signal chosen(level: int)

var _choices: Array[Button] = []
var _effect := Hud.label("", 16, Hud.DIM)


func _init() -> void:
	add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for level in TripSim.EDGES.size():
		var choice := Hud.toggle("")
		choice.button_group = group
		choice.tooltip_text = TripSim.EDGES[level]["name"]
		choice.pressed.connect(func() -> void: chosen.emit(level))
		_choices.append(choice)
		row.add_child(choice)
	add_child(row)
	_effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_effect)


## Hausvorteil dieses Spiels auf dieser Stufe, in Prozent.
static func percent(rules: GameRules, level: int) -> int:
	return roundi(100.0 * (1.0 - rules.guest_table.mean) * TripSim.EDGES[level]["factor"])


func show_edge(simulation: Simulation, spot: int, usable: bool) -> void:
	visible = TripSim.has_edges(simulation)
	var trip: TripSim = simulation.get_module(&"trip")
	var game := trip.next_tables()[spot]
	var level := trip.next_edges()[spot]
	for i in _choices.size():
		_choices[i].text = "%d %%" % percent(simulation.games[game], i)
		_choices[i].set_pressed_no_signal(i == level)
		_choices[i].mouse_filter = Control.MOUSE_FILTER_STOP if usable else Control.MOUSE_FILTER_IGNORE
		_choices[i].modulate.a = 1.0 if usable else 0.6
	var region: Region = simulation.regions[TripSim.REGION]
	for type: Region.GuestType in region.guest_types.values():
		if type.favorite == game:
			_effect.text = "%s: Gäste bleiben %d Halte" % [TripSim.EDGES[level]["name"], mini(TripSim.stay(type, level), region.route(trip.route).stops.size())]
			break
