extends ModuleView
## Kurzer Einstieg in die Geschichte. Läuft nur, solange noch nichts gespielt wurde.

const LINES: Array[Dictionary] = [
	{"text": "Tock. Irgendwo auf dem Dachboden springt eine Feder an. Du wachst auf: Blech, Mütze, Trillerpfeife. Ein Schaffner."},
	{"text": "Dein Zug steht noch da. Das Kind, dem er gehört hat, nicht. Also fährst du los und suchst es. Nur fehlt der Schlüssel zum Aufziehen."},
	{"speaker": "Sparschwein", "station": "Sparschwein", "text": "„Suchst du den hier? %d Knöpfe, dann gehört er dir. Ich bin ein Sparschwein, kein Schenkschwein.“" % TripSim.FIRST_DEPARTURE_PRICE},
	{"speaker": "Sparschwein", "station": "Alter Automat", "text": "„Zehn leih ich dir. Der alte Automat da drüben ist kaputt, er zahlt zu viel. Hol dir den Rest, bevor es jemand merkt.“"},
]

var _line := -1
var _key_was_down := true


func setup(_sim: SimModule) -> void:
	if simulation.now_usec > 0 or simulation.revision > 0:
		return
	stage.scripted = true
	stage.zoom_goal = 0.0
	_next()


func refresh(_delta: float) -> void:
	if not stage.scripted or stage.small:
		return
	var down := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
	if down and not _key_was_down:
		_next()
	_key_was_down = down


func _next() -> void:
	_line += 1
	if _line == LINES.size():
		stage.hud.end_story()
		stage.scripted = false
		return
	var line := LINES[_line]
	for station in stage.stations:
		if station.title == line.get("station", ""):
			stage.walk_to(station)
	stage.hud.tell(line.get("speaker", ""), line["text"], _next, "Los geht’s" if _line == LINES.size() - 1 else "Weiter")
