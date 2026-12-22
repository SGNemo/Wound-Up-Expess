extends Control
## Alles Flache: Streckenband, Kasse, Zeit, Tempo, Menü und Abrechnung. Liest das Spiel nur.

const HELL := Color(0.96, 0.92, 0.82)
const MATT := Color(0.72, 0.68, 0.6)
const GOLD := Color(1.0, 0.75, 0.3)
const ROT := Color(0.95, 0.3, 0.2)
const DUNKEL := Color(0.62, 0.68, 0.82)  ## Schwarz auf dunklem Grund wäre unsichtbar
const GRUND := Color(0.06, 0.055, 0.05, 0.86)
const BAND := Rect2(300, 16, 680, 104)
const VORSCHAU := 12.0  ## so viel Weg zeigt das Band

var spiel: Node3D
var _schrift: Font


func _ready() -> void:
	_schrift = ThemeDB.fallback_font
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var breit := get_viewport_rect().size.x
	draw_set_transform(Vector2((breit - 1280.0) / 2.0, 0))
	if spiel.zustand != spiel.Zustand.MENUE:
		_band()
		_zahlen()
		_tempo()
		if spiel.meldung_zeit > 0.0:
			_text(Vector2(640, 196), spiel.meldung, 34, Color(spiel.meldung_farbe, minf(1.0, spiel.meldung_zeit * 2.0)))
		if spiel.hinweis != "":
			draw_rect(Rect2(290, 660, 700, 42), GRUND)
			_text(Vector2(640, 689), spiel.hinweis, 24, HELL)
	if spiel.zustand == spiel.Zustand.MENUE:
		_menue()
	elif spiel.zustand == spiel.Zustand.ENDE:
		_ende()
	elif spiel.pause:
		_tafel(Rect2(390, 270, 500, 160))
		_text(Vector2(640, 335), "Pause", 44, GOLD)
		_text(Vector2(640, 390), "Esc weiter   ·   M zum Menü", 24, HELL)


func _band() -> void:
	draw_rect(BAND, GRUND)
	var mitte := BAND.position.y + 56.0
	var schritt := BAND.size.x / VORSCHAU
	draw_line(Vector2(BAND.position.x, mitte), Vector2(BAND.end.x, mitte), Color(1, 1, 1, 0.25), 2.0)
	for i in 136:
		var voraus := i * VORSCHAU / 136.0
		var grad: float = spiel.strecke.neigung(spiel.weg + voraus, spiel.tempo)
		if absf(grad) < 0.3:
			continue
		var hoch := -signf(grad) * minf(absf(grad) * 1.9, 40.0)
		var ton := DUNKEL if grad > 0.0 else ROT
		if absf(grad) > spiel.RUTSCHT:
			ton = ton.lightened(0.35)
		draw_rect(Rect2(BAND.position.x + voraus * schritt, mitte, 5.2, hoch).abs(), ton)
	_text(Vector2(BAND.position.x + 8, BAND.position.y + 98), "▲ kippt nach rechts: SCHWARZ     ▼ kippt nach links: ROT", 14, MATT, false)
	# Wo der Zug ist, wenn die Kugel liegen bleibt.
	var rest: float = spiel.kugel_rest if spiel.kugel_rest > 0.0 else spiel.ROLLT
	var x: float = BAND.position.x + spiel.tempo * rest * schritt
	if x < BAND.end.x and spiel.zustand == spiel.Zustand.FAHRT and spiel.phase != spiel.Phase.PAUSE:
		var rollt: bool = spiel.kugel_rest > 0.0
		draw_line(Vector2(x, BAND.position.y + 2), Vector2(x, BAND.end.y - 18), GOLD, 5.0 if rollt else 3.0)
		_text(Vector2(clampf(x, 380, 900), BAND.end.y + 22), "Kugel fällt!" if rollt else "wirfst du jetzt, fällt sie hier", 18, GOLD)


func _zahlen() -> void:
	draw_rect(Rect2(16, 16, 268, 104), GRUND)
	_text(Vector2(32, 62), "%d" % spiel.kasse, 44, GOLD, false)
	_text(Vector2(32, 86), "in der Kasse, Ziel %d" % spiel.ziel, 18, MATT, false)
	draw_rect(Rect2(32, 98, 236, 10), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(32, 98, 236.0 * clampf(float(spiel.kasse) / spiel.ziel, 0.0, 1.0), 10), GOLD)
	draw_rect(Rect2(996, 16, 268, 104), GRUND)
	var zeit := ceili(spiel.zeit)
	_text(Vector2(1012, 62), "%d:%02d" % [zeit / 60, zeit % 60], 44, ROT if zeit <= 30 else HELL, false)
	_text(Vector2(1012, 86), "Laune der Gäste", 18, MATT, false)
	draw_rect(Rect2(1012, 98, 236, 10), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(1012, 98, 236.0 * spiel.laune, 10), Color(0.45, 0.8, 0.4).lerp(ROT, 1.0 - spiel.laune))
	if spiel.getragen > 0:
		_text(Vector2(1250, 62), "+%d" % (spiel.getragen * spiel.WERT), 32, GOLD, false, true)


func _tempo() -> void:
	draw_rect(Rect2(1216, 440, 48, 216), GRUND)
	var hoch: float = 196.0 * (spiel.tempo - spiel.LANGSAM) / (spiel.SCHNELL - spiel.LANGSAM)
	draw_rect(Rect2(1226, 646 - hoch, 28, hoch), Color(0.5, 0.8, 0.45).lerp(ROT, clampf((spiel.tempo - 0.8) / 0.6, 0.0, 1.0)))
	_text(Vector2(1240, 432), "Tempo", 18, HELL)
	_text(Vector2(1264, 684), "Kurt fährt" if spiel.allein else "Pfeile ↑ ↓", 18, MATT, false, true)


func _menue() -> void:
	draw_rect(Rect2(-600, 0, 2480, 720), Color(0.04, 0.035, 0.03, 0.55))
	_tafel(Rect2(230, 110, 820, 500))
	_text(Vector2(640, 185), "Schräglage", 62, GOLD)
	_text(Vector2(640, 225), "Der Zug kippt in jeder Kurve. Macht was draus.", 24, HELL)
	var zeilen := [
		"Die Gäste setzen auf eine Farbe. Fällt die Kugel auf die andere, gehört das Geld euch.",
		"Rot ist links, Schwarz ist rechts. In der Kurve rollt die Kugel mit.",
		"Gewonnene Chips einsammeln und zur Kasse bringen, bevor sie zur Tür hinausrutschen.",
		"Schnelle Kurven kippen stärker und bringen Halte mit Fahrgeld. Sie werfen aber alles um.",
	]
	for i in zeilen.size():
		_text(Vector2(640, 278 + i * 28), zeilen[i], 17, MATT)
	_text(Vector2(640, 432), "1   Allein, Kurt fährt", 32, HELL)
	_text(Vector2(640, 478), "2   Zu zweit, einer fährt", 32, HELL)
	_text(Vector2(640, 534), "Im Waggon: WASD laufen, E werfen und packen, Umschalt festhalten", 18, MATT)
	_text(Vector2(640, 562), "Am Regler: Pfeile ↑ ↓ oder Gamepad. Allein: Q, dann gibt Kurt Gas", 18, MATT)
	if spiel.runden > 0:
		_text(Vector2(640, 594), "Runden bisher: %d   ·   Bestes: %d" % [spiel.runden, spiel.bestes], 18, GOLD)


func _ende() -> void:
	var gut: bool = spiel.kasse >= spiel.ziel
	_tafel(Rect2(390, 180, 500, 370))
	_text(Vector2(640, 250), "Geschafft!" if gut else "Knapp ist auch vorbei" if spiel.kasse > spiel.ziel * 0.7 else "Pleite angekommen", 42, GOLD if gut else ROT)
	_text(Vector2(640, 312), "%d in der Kasse, Ziel %d" % [spiel.kasse, spiel.ziel], 28, HELL)
	_text(Vector2(640, 352), "%d von %d Würfen gewonnen" % [spiel.gewonnen, spiel.geworfen], 21, MATT)
	_text(Vector2(640, 382), "%d zur Tür hinausgerutscht, %d Füchse geworfen" % [spiel.verloren, spiel.fuechse], 21, MATT)
	_text(Vector2(640, 412), "%d Flaschen und %d Gäste umgefallen" % [spiel.scherben, spiel.gestuerzt], 21, MATT)
	_text(Vector2(640, 442), "Bestes bisher: %d" % spiel.bestes, 21, GOLD)
	if spiel.ende_seit > 1.2:
		_text(Vector2(640, 505), ("Leertaste: weiter, jetzt mit Ziel %d" % (spiel.ziel + spiel.MEHR) if gut else "Leertaste: noch eine Runde") + "   ·   M: Menü", 23, HELL)


func _tafel(ort: Rect2) -> void:
	draw_rect(ort, Color(0.07, 0.06, 0.055, 0.95))
	draw_rect(ort, Color(0.6, 0.42, 0.22), false, 3.0)


func _text(ort: Vector2, text: String, groesse: int, ton: Color, mittig := true, rechts := false) -> void:
	var weit := _schrift.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse).x
	if mittig:
		ort.x -= weit / 2.0
	elif rechts:
		ort.x -= weit
	draw_string_outline(_schrift, ort, text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, 6, Color(0, 0, 0, ton.a * 0.8))
	draw_string(_schrift, ort, text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, ton)
