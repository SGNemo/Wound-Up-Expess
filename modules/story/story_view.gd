extends ModuleView
## Die Geschichte: der Einstieg, solange noch nichts gespielt wurde, danach die Kapitel. Ein Kapitel
## kommt, sobald der Spieler im Waggon ist und gerade nichts anderes läuft. Wann es fällig ist, weiß
## StorySim.

const QUIET := 2.5  ## Sekunden Ruhe, bevor ein Kapitel beginnt

var _opening: Array[Dictionary] = [
	{"text": "Letzte Nacht am Kartentisch hattest du endlich ein gutes Blatt. Der Einsatz des anderen: ein ganzer Casino-Zug. Du hast gewonnen."},
	{"text": "Heute siehst du ihn zum ersten Mal bei Licht. Rost, vernagelte Fenster, ein Automat, der klemmt. Die Runde lacht noch immer: Daraus wird nie etwas."},
	{"speaker": "Sparschwein", "station": "Sparschwein", "text": "„Glückwunsch zum Zug. Die Schulden gehören dazu, und die hast du bei mir. %s Knöpfe, vorher bleibt der Schlüssel zum Aufziehen hier.“" % Hud.number(TripSim.FIRST_DEPARTURE_PRICE)},
	{"speaker": "Sparschwein", "station": "Automat", "text": "„Zweihundert leih ich dir noch. Der alte Kessel klemmt und zahlt zu viel, nutz das aus. Und wenn das Glück streikt: Die Ratte an der Bar findet immer ein paar Knöpfe. Mach was draus, dann schauen die dumm.“"},
]

const CHAPTERS: Dictionary[StringName, Array] = {
	&"note": [
		{"text": "Einmal um den Dachboden, und nichts Wichtiges ist abgefallen. Am Kartentisch ist es still geworden."},
		{"speaker": "Sparschwein", "station": "Schuldschein", "text": "„Ordentlich. Dann reden wir über den Rest. Der Schlüssel war nur die Anzahlung.“"},
		{"speaker": "Sparschwein", "station": "Schuldschein", "text": "„Fünf Raten, keine Frist. Herr Marder, dein Vorgänger, hat bei mir den halben Zug versetzt. Für jede Rate rücke ich etwas davon heraus.“"},
	],
	&"rate_1": [
		{"speaker": "Sparschwein", "station": "Tische vorn", "text": "„Marders Stellschrauben. Damit hat er nachts den Hausvorteil an den Tischen verdreht. Jetzt drehst du.“"},
		{"speaker": "Sparschwein", "station": "Tische vorn", "text": "„Ist viel los, darfst du gierig sein, da rücken Neue nach. Bleiben Plätze leer, sei nett. Sonst steigen dir auch die Letzten aus.“"},
	],
	&"wagon": [
		{"speaker": "Brief von Marder", "text": "„Mein Lieber, ich höre, du hast einen zweiten Waggon angehängt. Doppelt so viel Rost, Kompliment. Die Runde hat darauf angestoßen. Dein Marder“"},
	],
	&"rate_2": [
		{"speaker": "Sparschwein", "station": "Fundbüro", "text": "„Das Fundbüro. Gäste vergessen ständig ihre Koffer, und Marder hat nie einen zurückgegeben. Zwei stehen noch da.“"},
		{"speaker": "Sparschwein", "station": "Fundbüro", "text": "„Heb sie an, schüttel sie, dann biete. Fuchs und Krähe bieten verdeckt mit. Wer am meisten bietet, zahlt und darf aufmachen. Mehr als dein Gebot verlierst du nie.“"},
	],
	&"half": [
		{"speaker": "Brief von der Kartenrunde", "text": "„Man erzählt sich, bei dir kleben die Sitze nicht mehr. Wir glauben kein Wort. Fährt der Zug eigentlich auch donnerstags?“"},
	],
	&"rate_3": [
		{"speaker": "Sparschwein", "station": "Schuldschein", "text": "„Drei Stempel. So weit kam Marder nie, der hat lieber neue Schulden gemacht als alte bezahlt. Ab jetzt kommen auch die Schrankkoffer zu dir.“"},
	],
	&"marten": [
		{"text": "Ein Ass, ein Etui, ein Glasauge. Alles Marders Sachen, und das Ass ist gezinkt. Im Glas des Auges spiegelt sich jedes Blatt am Tisch."},
		{"text": "Wer so spielt, verliert nicht. Außer er will. Marder hat dir den Zug an jenem Abend mit Absicht überlassen, samt Schuldschein."},
		{"speaker": "Sparschwein", "station": "Fundbüro", "text": "„Ich hab mich schon gewundert. Behalt das Auge. Wenn der Fuchs bietet, siehst du ihm damit in die Karten.“"},
	],
	&"rate_4": [
		{"speaker": "Brief von Marder", "text": "„Vier Raten? Mit diesem Zug? Das muss ein Irrtum sein. Ich komme bei Gelegenheit vorbei und sehe nach dem Rechten. Dein besorgter Marder“"},
	],
	&"shine": [
		{"text": "Kein Brett mehr vor den Fenstern, die Nieten glänzen. Auf dem Bahnsteig steht die Kartenrunde, in Sonntagsmänteln, und sucht umständlich nach Kleingeld."},
		{"speaker": "Einer aus der Runde", "text": "„Wir haben ja immer gesagt, dass daraus etwas wird.“"},
	],
	&"rate_5": [
		{"speaker": "Sparschwein", "station": "Schuldschein", "text": "„Fünf Stempel. So voll war ich noch nie, und so schwer ist mir noch kein Abschied von einem Zettel gefallen. Hier ist der Zugbrief. Der Zug gehört dir.“"},
		{"speaker": "Brief von Marder", "text": "„Ein schöner Zug. Schuldenfrei, höre ich. Ich hätte ihn gern zurück. Eine Partie, nur wir zwei, du bestimmst den Abend. Marder“"},
		{"text": "Du legst den Brief zu den anderen. Die Partie läuft nicht weg. Fortsetzung folgt."},
	],
}

var _sim: StorySim
var _lines: Array = []
var _chapter := &""  ## leer = Einstieg
var _line := -1
var _quiet := 0.0
var _key_was_down := true


func setup(sim: SimModule) -> void:
	_sim = sim
	if simulation.now_usec > 0 or simulation.revision > 0:
		return
	stage.zoom_goal = 0.0
	_begin(&"", _opening)


func refresh(delta: float) -> void:
	if _lines.is_empty():
		_wait_for_chapter(delta)
		return
	if stage.small:
		return
	var down := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
	if down and not _key_was_down:
		_next()
	_key_was_down = down


## Erst wenn die Walzen stehen, die Kamera im Waggon ist und kein Blatt offen liegt.
func _wait_for_chapter(delta: float) -> void:
	if stage.scripted or not stage.is_inside() or stage.hud.hidden_buttons != 0 or stage.hud.is_announcing():
		_quiet = 0.0
		return
	_quiet += delta
	if _quiet < QUIET:
		return
	_quiet = 0.0
	var id := _sim.pending(simulation)
	if id != &"":
		_begin(id, CHAPTERS[id])


func _begin(id: StringName, lines: Array) -> void:
	_chapter = id
	_lines = lines
	_line = -1
	_key_was_down = true
	stage.scripted = true
	_next()


func _next() -> void:
	_line += 1
	if _line == _lines.size():
		_lines = []
		stage.hud.end_story()
		stage.scripted = false
		if _chapter != &"":
			submitted.emit(&"story", &"told", {"id": String(_chapter)})
		return
	var line: Dictionary = _lines[_line]
	for station in stage.stations:
		if station.open and station.title == line.get("station", ""):
			stage.walk_to(station)
	var last := _line == _lines.size() - 1
	stage.hud.tell(line.get("speaker", ""), line["text"], _next, "Weiter" if not last else "Los geht’s" if _chapter == &"" else "Weiter geht’s")
