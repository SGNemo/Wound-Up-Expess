extends ModuleView
## Kurzer Einstieg in die Geschichte. Läuft nur, solange noch nichts gespielt wurde.

var _lines: Array[Dictionary] = [
	{"text": "Tock. Irgendwo auf dem Dachboden springt eine Feder an. Du wachst auf: Blech, Frack, Mütze. Ein Schaffner."},
	{"text": "Dein Casino-Zug steht noch da. Das Kind, dem er gehört hat, nicht. Also fährst du los und suchst es. Nur fehlt der Schlüssel zum Aufziehen."},
	{"speaker": "Sparschwein", "station": "Sparschwein", "text": "„Suchst du den hier? %s Knöpfe, dann gehört er dir. Ich bin ein Sparschwein, kein Schenkschwein.“" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE)},
	{"speaker": "Sparschwein", "station": "Automat", "text": "„Zweihundert leih ich dir. Der alte Automat klemmt und zahlt zu viel, nutz das aus. Und wenn das Glück streikt: Die Staubmaus an der Bar findet immer ein paar Knöpfe.“"},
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
	if _line == _lines.size():
		stage.hud.end_story()
		stage.scripted = false
		return
	var line := _lines[_line]
	for station in stage.stations:
		if station.title == line.get("station", ""):
			stage.walk_to(station)
	stage.hud.tell(line.get("speaker", ""), line["text"], _next, "Los geht’s" if _line == _lines.size() - 1 else "Weiter")
