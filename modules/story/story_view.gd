extends ModuleView
## Kurzer Einstieg in die Geschichte. Läuft nur, solange noch nichts gespielt wurde.

var _lines: Array[Dictionary] = [
	{"text": "Letzte Nacht am Kartentisch hattest du endlich ein gutes Blatt. Der Einsatz des anderen: ein ganzer Casino-Zug. Du hast gewonnen."},
	{"text": "Heute siehst du ihn zum ersten Mal bei Licht. Rost, vernagelte Fenster, ein Automat, der klemmt. Die Runde lacht noch immer: Daraus wird nie etwas."},
	{"speaker": "Sparschwein", "station": "Sparschwein", "text": "„Glückwunsch zum Zug. Die Schulden gehören dazu, und die hast du bei mir. %s Knöpfe, vorher bleibt der Schlüssel zum Aufziehen hier.“" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE)},
	{"speaker": "Sparschwein", "station": "Automat", "text": "„Zweihundert leih ich dir noch. Der alte Kessel klemmt und zahlt zu viel, nutz das aus. Und wenn das Glück streikt: Die Ratte an der Bar findet immer ein paar Knöpfe. Mach was draus, dann schauen die dumm.“"},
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
	if not stage.scripted or stage.small or _line < 0 or _line >= _lines.size():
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
