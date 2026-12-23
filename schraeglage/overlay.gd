extends CanvasLayer
## Alles Flache: Streckenband, Kasse, Zeit, Hinweise, Menü, Wahl zwischen den Etappen, Abrechnung.
## Tafeln und Tasten kommen aus Hud, damit es aussieht wie im Spiel.

const World := preload("world.gd")
const Perks := preload("perks.gd")
const Route := preload("route.gd")
const Snapshot := preload("snapshot.gd")
const Puppet := preload("puppet.gd")
const Net := preload("net.gd")

const RED := Color(1.0, 0.36, 0.2)
const BLACK := Color(0.66, 0.74, 0.92)  ## Schwarz auf dunklem Grund wäre unsichtbar
const TONES: Array[Color] = [Color(1.0, 0.78, 0.42), Color(1.0, 0.55, 0.2), Color(1.0, 0.36, 0.24)]
const STRIP := Rect2(302, 14, 676, 104)
const AHEAD := 12.0  ## so viel Weg zeigt das Band
const HINTS: Array[String] = [
	"", "E: hereinziehen!", "E: packen", "E: hinauswerfen, am besten zur Tür", "E: löschen!", "E: Eimer nehmen",
	"E: selbst fahren", "Hoch: Gas   Runter: bremsen   E: aufhören", "E: Kugel werfen", "E: einschenken", "E: Flasche holen, da hat einer Durst",
	"E: 10 einwerfen, in der Kurve rüttelt es besser", "E: Kollegen packen", "E drücken, drücken, drücken!", "E: Flasche werfen", "E: Eimer abstellen",
]

var main: Node3D
var over_since := 0.0

var _board := Board.new()
var _root := Control.new()
var _menu := Hud.panel("Schräglage")
var _lobby := Hud.panel("Zusammen fahren")
var _pause := Hud.panel("Pause")
var _choice := Hud.panel("Eine kommt mit an Bord", true)
var _over := Hud.panel("Endstation")
var _problem := Hud.label("", 18, RED)
var _name := LineEdit.new()
var _address := LineEdit.new()
var _sizes: Array[Button] = []
var _best := Hud.label("", 17, Hud.DIM)
var _crew := Hud.label("", 21, Hud.CREAM)
var _where := Hud.label("", 18, Hud.GOLD)
var _go := Hud.button("Abfahrt", true)
var _copy := Hud.button("Adresse kopieren", false)
var _found := ""
var _cards: Array[Button] = []
var _choose_rest := Hud.label("", 18, Hud.DIM)
var _again := Hud.button("Noch eine Fahrt", true)
var _bill := Hud.label("", 21, Hud.CREAM)
var _bill_title := Hud.label("", 34, Hud.GOLD, true)
var _route: Route
var _route_key := Vector2i(-1, -1)
var _said := ""
var _tone := 0
var _said_rest := 0.0
var _paid := 0
var _paid_rest := 0.0


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_board.overlay = self
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_board)
	_build_menu()
	_build_lobby()
	_build_pause()
	_build_choice()
	_build_over()
	refresh()


func _center(panel: Control, wide: float) -> VBoxContainer:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)
	holder.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size.x = wide
	panel.add_child(box)
	return box


func _text(text: String, size := 17, color := Hud.DIM) -> Label:
	var label := Hud.label(text, size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _build_menu() -> void:
	var box := _center(_menu, 700)
	var title := Hud.label("Der Zug kippt. Rettet das Casino.", 29, Hud.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_text("Die Gäste setzen auf eine Farbe. Fällt die Kugel auf die andere, gehört das Geld euch.\nIn der Kurve rollt sie mit: links Rot, rechts Schwarz. Dann die Chips zur Kasse tragen,\nbevor sie zur Tür hinausrutschen. Jede Etappe will das Sparschwein eine höhere Rate."))
	box.add_child(Hud.rule())
	var alone := Hud.button("Allein losfahren", true)
	alone.pressed.connect(func() -> void: main.play_here(1))
	box.add_child(alone)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for entry: Array in [["Zu zweit an diesem PC", func() -> void: main.play_here(2)], ["Freunde einladen", func() -> void: main.host()]]:
		var button := Hud.button(entry[0], false)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(entry[1])
		row.add_child(button)
	var joining := HBoxContainer.new()
	joining.add_theme_constant_override("separation", 10)
	box.add_child(joining)
	_dress_field(_address, "Adresse vom Freund, z. B. 84.12.3.4")
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	joining.add_child(_address)
	var join := Hud.button("Mitfahren", false)
	join.pressed.connect(func() -> void: main.join(_address.text))
	_address.text_submitted.connect(func(text: String) -> void: main.join(text))
	joining.add_child(join)
	var row_two := HBoxContainer.new()
	row_two.add_theme_constant_override("separation", 8)
	box.add_child(row_two)
	row_two.add_child(Hud.label("Name", 18, Hud.CREAM))
	_dress_field(_name, "Heizer")
	_name.custom_minimum_size.x = 170
	_name.max_length = 14
	_name.text = main.player_name
	_name.text_changed.connect(func(text: String) -> void: main.set_name_of_mine(text))
	row_two.add_child(_name)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_two.add_child(gap)
	row_two.add_child(Hud.label("Mannschaft", 18, Hud.CREAM))
	for i in 4:
		var size := Hud.toggle(str(i + 1))
		size.tooltip_text = "So viele seid ihr mindestens. Wer fehlt, wird vom Rechner gespielt."
		size.pressed.connect(func() -> void:
			main.set_crew_size(i + 1)
			refresh())
		_sizes.append(size)
		row_two.add_child(size)
	box.add_child(Hud.rule())
	box.add_child(_text("WASD laufen   E alles andere   Umschalt festhalten   Q Kurt soll Gas geben\nZweiter am selben PC: Pfeile, Enter, rechte Umschalttaste, oder ein Gamepad"))
	_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_best)
	_problem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_problem)


func _dress_field(field: LineEdit, hint: String) -> void:
	field.placeholder_text = hint
	field.add_theme_font_override("font", Hud.TEXT_FONT)
	field.add_theme_font_size_override("font_size", 18)
	field.add_theme_color_override("font_color", Hud.CREAM)
	field.add_theme_color_override("font_placeholder_color", Hud.FAINT)
	for look: String in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(look, Plate.of(Plate.Kind.WELL, Vector2(14, 9)))


func _build_lobby() -> void:
	var box := _center(_lobby, 560)
	for label: Label in [_where, _crew]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	_copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_found)
		_copy.text = "Kopiert")
	box.add_child(_copy)
	_go.pressed.connect(func() -> void: main.start())
	box.add_child(_go)
	var back := Hud.button("Zurück", false)
	back.pressed.connect(func() -> void: main.to_menu())
	box.add_child(back)


func _build_pause() -> void:
	var box := _center(_pause, 320)
	var on := Hud.button("Weiter", true)
	on.pressed.connect(func() -> void: main.toggle_pause())
	box.add_child(on)
	var out := Hud.button("Zum Menü", false)
	out.pressed.connect(func() -> void: main.to_menu())
	box.add_child(out)


func _build_choice() -> void:
	var box := _center(_choice, 820)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	for i in 3:
		var card := Hud.button("", false)
		card.custom_minimum_size = Vector2(262, 128)
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.pressed.connect(func() -> void: main.vote(i))
		_cards.append(card)
		row.add_child(card)
	_choose_rest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_choose_rest)


func _build_over() -> void:
	var box := _center(_over, 520)
	for label: Label in [_bill_title, _bill]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	_again.pressed.connect(func() -> void: main.start())
	box.add_child(_again)
	var back := Hud.button("Zum Menü", false)
	back.pressed.connect(func() -> void: main.to_menu())
	box.add_child(back)


func show_address(address: String, open: bool) -> void:
	_found = address
	if address != "" and open:
		_where.text = "Schick deinem Freund diese Adresse: %s" % address
	else:
		var home := Net.home_addresses()
		_found = home[0] if not home.is_empty() else ""
		_where.text = "Dein Router macht nicht von allein auf.\nIm selben WLAN geht es mit: %s\nSonst im Router UDP-Port %d freigeben." % [_found if _found != "" else "keine Adresse gefunden", Net.PORT]
	_copy.visible = _found != ""
	_copy.text = "Adresse kopieren"


func refresh() -> void:
	if not is_node_ready():
		return
	var game := int(main.state.values[&"game"])
	var playing: bool = main.screen == main.Screen.PLAY
	_menu.visible = main.screen == main.Screen.MENU
	if main.screen == main.Screen.LOBBY and not _lobby.visible:
		_where.text = "Öffne den Weg durch deinen Router ..." if main.hosting else "Klopfe beim Gastgeber an ..."
		_copy.visible = false
	_lobby.visible = main.screen == main.Screen.LOBBY
	_pause.visible = playing and main.paused
	_choice.visible = playing and game == World.Game.CHOOSE and not main.paused
	_over.visible = playing and game == World.Game.OVER and over_since > 1.0 and not main.paused
	_problem.text = main.problem
	_problem.visible = main.problem != ""
	_best.text = "Weiteste Fahrt: Etappe %d, gefahren: %d" % [main.best_leg, main.rides]
	_best.visible = main.rides > 0
	for i in _sizes.size():
		_sizes[i].button_pressed = main.crew_size == i + 1
	var names := PackedStringArray()
	for entry: Dictionary in main.roster:
		names.append(entry["name"])
	_crew.text = "An Bord: %s" % ", ".join(names) if not names.is_empty() else ""
	if not main.hosting and not names.is_empty():
		_where.text = "Gleich geht es los, der Gastgeber fährt ab."
	_go.visible = main.hosting
	_again.visible = main.hosting


func say(text: String, tone: int) -> void:
	_said = text
	_tone = clampi(tone, 0, TONES.size() - 1)
	_said_rest = 2.6


func pay(amount: int) -> void:
	_paid = amount
	_paid_rest = 1.4


func advance(delta: float) -> void:
	_said_rest = maxf(0.0, _said_rest - delta)
	_paid_rest = maxf(0.0, _paid_rest - delta)
	var v: Dictionary = main.state.values
	var game := int(v[&"game"])
	over_since = over_since + delta if game == World.Game.OVER else 0.0
	var key := Vector2i(int(v[&"seed"]), int(v[&"leg"]))
	if key != _route_key:
		_route_key = key
		_route = Route.new(key.x, key.y)
		Plate.set_tier(clampi((key.y - 1) / 2, 0, 2))
	var playing: bool = main.screen == main.Screen.PLAY and not main.paused
	if _choice.visible != (playing and game == World.Game.CHOOSE) or _over.visible != (playing and game == World.Game.OVER and over_since > 1.0):
		refresh()
	if _choice.visible:
		for i in 3:
			var which := int(v[[&"offer_a", &"offer_b", &"offer_c"][i]])
			_cards[i].visible = which >= 0
			if which >= 0:
				var votes := int(v[[&"vote_a", &"vote_b", &"vote_c"][i]])
				_cards[i].text = "%d  %s\n%s%s" % [i + 1, Perks.ALL[which]["title"], Perks.ALL[which]["text"], "\n%d dafür" % votes if votes > 0 else ""]
		_choose_rest.text = "Rate bezahlt. Taste 1, 2 oder 3, die Mehrheit entscheidet. Noch %d" % ceili(v[&"choose_rest"])
	if _over.visible:
		_bill_title.text = "Etappe %d nicht geschafft" % v[&"leg"]
		_bill.text = "%d in der Kasse, die Rate war %d\nAbbezahlt: %d\n%d von %d Würfen gewonnen, %d Gäste bedient\n%d Diebe hinausgeworfen, %d zur Tür hinausgerutscht\n%d Flaschen und %d Stürze" % [v[&"till"], v[&"rate"], v[&"total"], v[&"wins"], v[&"throws"], v[&"served"], v[&"foxes"], v[&"lost"], v[&"broken"], v[&"fallen"]]
	_board.queue_redraw()


## Was während der Fahrt ständig zu sehen ist, in einem Stück gezeichnet.
class Board extends Control:
	var overlay: Node

	func _draw() -> void:
		var main: Node = overlay.main
		if main.screen != main.Screen.PLAY:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.015, 0.5))
			return
		draw_set_transform(Vector2((size.x - 1280.0) / 2.0, 0))
		var v: Dictionary = main.state.values
		_strip(v)
		_till(v)
		_time(v)
		_gauge(v)
		_line(overlay._said, 640, 634, 34, Color(TONES[overlay._tone], minf(1.0, overlay._said_rest * 2.0)), Hud.FONT)
		if int(v[&"game"]) == World.Game.RIDE:
			_hints(v)

	func _plate(area: Rect2) -> void:
		draw_style_box(Plate.of(Plate.Kind.PANEL, Vector2.ZERO), area)

	func _line(text: String, x: float, y: float, tall: int, color: Color, font: Font = Hud.TEXT_FONT) -> void:
		if text == "" or color.a <= 0.01:
			return
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
		draw_string_outline(font, Vector2(x - wide / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 9, Color(0.03, 0.015, 0.01, color.a * 0.9))
		draw_string(font, Vector2(x - wide / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)

	func _left(text: String, x: float, y: float, tall: int, color: Color, font: Font = Hud.TEXT_FONT) -> void:
		draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)

	## Die nächsten Kurven. Ausschlag nach oben: alles rutscht nach rechts, zu Schwarz.
	func _strip(v: Dictionary) -> void:
		_plate(STRIP)
		var route: Route = overlay._route
		if route == null:
			return
		var middle := STRIP.position.y + 48.0
		var from := STRIP.position.x + 14.0
		var room := STRIP.size.x - 28.0
		var step := room / AHEAD
		var grip := 0.8 if Perks.has(int(v[&"perks"]), Perks.SANDBAGS) else 1.0
		for tunnel in route.tunnels:
			var a: float = clampf(tunnel.x - v[&"way"], 0.0, AHEAD)
			var b: float = clampf(tunnel.y - v[&"way"], 0.0, AHEAD)
			if b > a:
				draw_rect(Rect2(from + a * step, STRIP.position.y + 9, (b - a) * step, 76), Color(0, 0, 0, 0.6))
				if b - a > 2.0:
					_left("Tunnel", from + a * step + 8, STRIP.position.y + 25, 16, Hud.DIM)
		draw_line(Vector2(from, middle), Vector2(from + room, middle), Color(Hud.EDGE, 0.9), 2.0)
		for i in 130:
			var ahead := i * AHEAD / 130.0
			var angle := route.tilt(v[&"way"] + ahead, v[&"speed"], grip)
			if absf(angle) < 0.3:
				continue
			var tone := BLACK if angle > 0.0 else RED
			if absf(angle) < World.SLIDES:
				tone = tone.darkened(0.45)
			draw_rect(Rect2(from + ahead * step, middle, room / 130.0 + 0.3, -signf(angle) * minf(absf(angle) * 2.1, 38.0)).abs(), tone)
		_left("▲ SCHWARZ", STRIP.position.x + 16, STRIP.end.y - 10, 16, BLACK)
		_left("▼ ROT", STRIP.position.x + 122, STRIP.end.y - 10, 16, RED)
		_left("hell: festhalten!", STRIP.end.x - 142, STRIP.end.y - 10, 16, Hud.DIM)
		var phase := int(v[&"phase"])
		if int(v[&"game"]) != World.Game.RIDE:
			return
		if phase == World.Phase.BET or phase == World.Phase.ROLLS:
			var rolls := phase == World.Phase.ROLLS
			var x: float = from + v[&"speed"] * (v[&"ball_rest"] if rolls else World.ROLL_SECONDS) * step
			if x < from + room:
				draw_line(Vector2(x, STRIP.position.y + 8), Vector2(x, STRIP.end.y - 26), Hud.GOLD, 5.0 if rolls else 3.0)
				_line("Kugel fällt" if rolls else "jetzt geworfen, fällt sie hier", clampf(x, 420, 860), STRIP.end.y + 20, 17, Hud.GOLD)

	func _till(v: Dictionary) -> void:
		var area := Rect2(16, 14, 270, 104)
		_plate(area)
		var enough: bool = v[&"till"] >= v[&"rate"]
		_left(Hud.number(int(v[&"till"])), 34, 60, 42, Hud.GOLD, Hud.FONT)
		_left("Rate %s, Etappe %d" % [Hud.number(int(v[&"rate"])), v[&"leg"]], 34, 84, 17, Hud.HOT if enough else Hud.DIM)
		_bar(Rect2(34, 94, 234, 10), v[&"till"] / maxf(v[&"rate"], 1.0))
		if overlay._paid_rest > 0.0:
			_line("+%d" % overlay._paid, 226, 60 - (1.4 - overlay._paid_rest) * 14.0, 28, Color(Hud.HOT, minf(1.0, overlay._paid_rest * 2.0)))

	func _time(v: Dictionary) -> void:
		var area := Rect2(994, 14, 270, 104)
		_plate(area)
		var rest := ceili(v[&"time"])
		_left("%d:%02d" % [rest / 60, rest % 60], 1012, 60, 42, RED if rest <= 20 else Hud.CREAM, Hud.FONT)
		_left("Laune der Gäste", 1012, 84, 17, Hud.DIM)
		_bar(Rect2(1012, 94, 234, 10), v[&"mood"])

	func _bar(area: Rect2, share: float) -> void:
		draw_style_box(Plate.of(Plate.Kind.WELL, Vector2.ZERO), area)
		share = clampf(share, 0.0, 1.0)
		if share > 0.03:
			draw_style_box(Plate.of(Plate.Kind.EMBER, Vector2.ZERO), Rect2(area.position, Vector2(area.size.x * share, area.size.y)))

	func _gauge(v: Dictionary) -> void:
		var driver := int(v[&"driver"])
		var who := "Kurt fährt"
		for entry: Dictionary in overlay.main.roster:
			if entry["id"] == driver:
				who = "%s fährt" % entry["name"]
		_plate(Rect2(1040, 652, 224, 52))
		_left(who, 1056, 676, 17, Hud.CREAM)
		_bar(Rect2(1056, 684, 192, 10), (v[&"speed"] - World.SLOW) / (World.FAST - World.SLOW))

	func _hints(v: Dictionary) -> void:
		var main: Node = overlay.main
		var list: PackedFloat32Array = main.state.figures
		var lines: Array[String] = []
		for id: int in main.mine:
			for at in range(0, list.size(), Snapshot.FIGURE):
				if int(list[at]) != id:
					continue
				var text := HINTS[clampi(int(list[at + 10]), 0, HINTS.size() - 1)]
				if overlay._route != null and absf(overlay._route.tilt(v[&"way"] + v[&"speed"] * 0.7, v[&"speed"])) > World.SLIDES - 1.0 and int(list[at + 11]) == 0:
					text = "Umschalt: festhalten!"
				elif text == "" and list[at + 8] > 0.0:
					text = "%d %s dabei, ab zur Kasse" % [list[at + 8], "Chip" if list[at + 8] == 1 else "Chips"]
				if main.mine.size() > 1:
					text = text.replace("E:", "Enter:") if id == 2 else text
				lines.append(text)
		for i in lines.size():
			if lines[i] != "":
				var x := 640.0 if lines.size() == 1 else 400.0 + i * 460.0
				var wide := Hud.TEXT_FONT.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 44.0
				_plate(Rect2(x - wide / 2.0, 656, wide, 46))
				_line(lines[i], x, 687, 22, Hud.CREAM)
