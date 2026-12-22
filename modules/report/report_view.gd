extends ModuleView
## Der Nachtkurier: Was ohne dich passiert ist. Kommt von selbst, wenn beim Start oder nach dem
## kleinen Fenster Fahrten zu Ende gegangen sind, sonst liegt er oben rechts bereit.

const AWAY_USEC := 120_000_000  ## so lange kein Bild heißt: Fenster war minimiert

var _trip: TripSim
var _region: Region
var _button := Hud.button("", false, Hud.Icon.PAPER)
var _sheet := Hud.panel()
var _date := Hud.label("", 16, Hud.DIM)
var _headline := Hud.label("", 26, Hud.CREAM)
var _sum := Hud.label("", 50, Hud.GOLD, true)
var _length := Hud.label("", 18, Hud.DIM)
var _chart := Chart.new()
var _facts := VBoxContainer.new()
var _boni := HBoxContainer.new()
var _advice := Hud.label("", 18, Hud.CREAM)
var _open := false
var _key_was_down := true
var _seen_revision := -1
var _seen_trips := 0
var _last_usec := 0
var _due := false


func setup(_sim: SimModule) -> void:
	_trip = simulation.get_module(&"trip")
	_region = simulation.regions[TripSim.REGION]
	_button.name = "bericht"
	_button.pressed.connect(_show)
	stage.hud.corner.add_child(_button)
	_build()
	_seen_trips = _trip.trips_done
	_last_usec = simulation.now_usec
	_due = not _trip.report.seen


func refresh(_delta: float) -> void:
	if stage.small or simulation.now_usec - _last_usec > AWAY_USEC:
		_due = _due or _trip.trips_done != _seen_trips
	_last_usec = simulation.now_usec
	_seen_trips = _trip.trips_done
	if simulation.revision != _seen_revision:
		_seen_revision = simulation.revision
		_button.visible = not _trip.report.seen
		_button.text = "Der Nachtkurier: %s" % ("1 neue Fahrt" if _trip.report.trips == 1 else "%d neue Fahrten" % _trip.report.trips)
		if _open:
			_write()
	if _due and not stage.small and not stage.scripted:
		_due = false
		if not _trip.report.seen:
			_show()
	if not _open or stage.small:
		return
	var down := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_ESCAPE)
	if down and not _key_was_down:
		_close()
	_key_was_down = down


func _show() -> void:
	if _open or stage.scripted:
		return
	_open = true
	_key_was_down = true
	stage.scripted = true
	_write()
	stage.hud.show_sheet(_sheet)


func _close() -> void:
	_open = false
	stage.scripted = false
	stage.hud.close_sheet(_sheet)
	submitted.emit(&"trip", &"report_read", {})


func _build() -> void:
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 690
	rows.add_theme_constant_override("separation", 7)
	_sheet.add_child(rows)
	var title := Hud.label("Der Nachtkurier", 40, Hud.GOLD, true)
	for line: Label in [title, _date, _headline, _sum, _length, _advice]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)
	rows.add_child(Hud.rule())
	rows.add_child(_date)
	_headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_headline)
	var sum := HBoxContainer.new()
	sum.alignment = BoxContainer.ALIGNMENT_CENTER
	sum.add_theme_constant_override("separation", 12)
	sum.add_child(Hud.symbol(Hud.BUTTON, 46))
	sum.add_child(_sum)
	rows.add_child(sum)
	rows.add_child(_length)
	rows.add_child(_chart)
	rows.add_child(Hud.rule())
	_facts.add_theme_constant_override("separation", 3)
	rows.add_child(_facts)
	_boni.alignment = BoxContainer.ALIGNMENT_CENTER
	_boni.add_theme_constant_override("separation", 6)
	rows.add_child(_boni)
	rows.add_child(Hud.rule())
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_advice)
	var done := Hud.button("Weiter geht’s", true)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(_close)
	rows.add_child(done)


func _write() -> void:
	var report := _trip.report
	var guests := TripReport.total(report.guests)
	var missed := TripReport.total(report.missed)
	_date.text = "Ausgabe Nr. %d, gedruckt auf Packpapier, 0 Knöpfe" % _trip.trips_done
	_headline.text = _find_headline(report, guests, missed)
	_sum.text = "+%s" % Hud.number(report.income)
	_length.text = "in %s%s" % [_span(report), ", hier die letzten %d Fahrten" % report.last.size() if report.trips > report.last.size() else ""]
	_chart.values = report.last
	_chart.queue_redraw()
	_chart.visible = report.last.size() > 1
	for old in _facts.get_children():
		old.queue_free()
	if report.trips > 1:
		_fact("Beste Fahrt", "%s, +%s" % [_region.route(report.best_route).name, Hud.number(report.best)])
	var favourite := TripReport.most(report.guests)
	if favourite != &"":
		_fact("Gäste an Bord", "%s, am häufigsten: %s" % [Hud.number(guests), _region.guest_types[favourite].name])
	_fact("Fanden keinen Platz am Lieblingsspiel", Hud.number(missed) if missed > 0 else "niemand")
	if report.sales > 0:
		_fact("Essen, Trinken, Spielsets", "%s verkauft, +%s" % [Hud.number(TripReport.total(report.sold)), Hud.number(report.sales)])
	if not report.short.is_empty():
		_fact("Gingen am leeren Regal leer aus", Hud.number(TripReport.total(report.short)))
	var luggage: LuggageSim = simulation.get_module(&"luggage")
	if not luggage.cases.is_empty():
		_fact("Koffer im Fundbüro", "%d von %d" % [luggage.cases.size(), luggage.shelf()])
	for old in _boni.get_children():
		old.queue_free()
	_boni.visible = not report.boni.is_empty()
	for id: StringName in Boni.ALL:
		if report.boni.has(id):
			_boni.add_child(BonusPanel.icon(id, 38))
			_boni.add_child(Hud.label("%d×  " % report.boni[id], 18, Hud.DIM))
	_advice.text = _advise(report, guests, missed)


func _fact(what: String, value: String) -> void:
	var row := HBoxContainer.new()
	var left := Hud.label(what, 18, Hud.DIM)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(Hud.label(value, 18, Hud.CREAM))
	_facts.add_child(row)


static func _span(report: TripReport) -> String:
	var minutes := roundi((report.until_usec - report.since_usec) / 60e6)
	var time := "%d Minuten" % minutes if minutes < 60 else "%d Std. %02d Min." % [minutes / 60, minutes % 60]
	return "%s und %s" % ["einer Fahrt" if report.trips == 1 else "%d Fahrten" % report.trips, time]


func _find_headline(report: TripReport, guests: int, missed: int) -> String:
	if report.income == 0:
		return "Gäste räumen ab, Kasse bleibt leer"
	if _trip.trips_done == 1:
		return "Casino-Zug erreicht das Ziel, Kartenrunde schweigt"
	if missed * 3 > guests:
		return "Gedränge an Bord: Viele finden ihr Spiel nicht"
	if report.trips >= 12:
		return "Schrottzug rollt die ganze Nacht, der Aufzieher schläft auf der Kiste"
	if report.trips > 2 and report.last[-1] == report.best:
		return "Rekord auf der letzten Fahrt"
	return "Der Zug, dem keiner was zutraut, ist schon wieder angekommen"


## Der eine Hinweis, der am meisten bringt.
func _advise(report: TripReport, guests: int, missed: int) -> String:
	var worst := TripReport.most(report.missed)
	if worst != &"" and missed * 6 > guests:
		if not _trip.games(simulation).has(worst):
			return "Leserbrief: „%d Mal kein %s gefunden. Die Bar verkauft doch Waggons!“" % [report.missed[worst], simulation.games[worst].title]
		return "Leserbrief: „%d Mal kein Platz am %s. Stellt mal um!“" % [report.missed[worst], "Automaten" if worst == &"slot" else simulation.games[worst].title]
	if not _trip.has_winder(simulation):
		return "Stellenmarkt: Dachs mit eigener Werkzeugkiste zieht Züge auf. Sitzt beim Sparschwein."
	return "Aus der Region: Heute ist auf der Strecke „%s“ besonders viel los." % _region.route(_trip.rush).name if _trip.rush != &"" else "Wetter: Staub, später Qualm."


## Ertrag der letzten Fahrten als Säulen, die beste glüht.
class Chart:
	extends Control
	const TALL := 74.0
	const WIDE := 34.0
	const GAP := 8.0
	var values: Array[int] = []

	func _init() -> void:
		custom_minimum_size.y = TALL + 22.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if values.is_empty():
			return
		var most := maxi(values.max(), 1)
		var left := (size.x - values.size() * (WIDE + GAP) + GAP) / 2.0
		for i in values.size():
			var high := maxf(2.0, TALL * values[i] / most)
			var bar := Rect2(left + i * (WIDE + GAP), TALL - high, WIDE, high)
			var best := values[i] == most
			if best:
				draw_style_box(Plate.of(Plate.Kind.EMBER, Vector2.ZERO), bar)
			else:
				draw_rect(bar, Color(0.36, 0.18, 0.085))
				draw_rect(Rect2(bar.position, Vector2(WIDE, 2)), Hud.RUST)
			if best or values.size() <= 6:
				Hud.write(self, Hud.number(values[i]), Rect2(bar.position.x - 20, TALL + 3, WIDE + 40, 18), 16, Hud.GOLD if best else Hud.DIM)
