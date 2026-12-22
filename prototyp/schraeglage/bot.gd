extends RefCounted
## Spielt von allein, um die Zahlen einzustellen: --bot=gut plant voraus, --bot=wild wirft sofort.

var gut := true
var faehrt := false  ## bedient auch den Regler
var _spiel: Node3D


func _init(spiel: Node3D, art: String) -> void:
	_spiel = spiel
	gut = art.begins_with("gut")
	faehrt = art.ends_with("2")


func eingabe() -> Dictionary:
	var s := _spiel
	var ergebnis := {"weg": Vector2.ZERO, "aktion": false, "halten": false, "kurt": false, "gas": 0.0}
	var ort := Vector2(s.spieler.position.x, s.spieler.position.z)
	var ziel := ort
	ergebnis.halten = gut and absf(s.neigung) > s.WANKT - 1.5
	var wunsch: float = -1.0 if s.gaeste_farbe > 0.0 else 1.0
	if faehrt:
		var soll := 0.9
		if s.kugel_rest > 0.0:  # so fahren, dass die Kugel in der richtigen Kurve fällt
			var beste := -INF
			for i in 9:
				var probe := 0.5 + i * 0.08
				var dann: float = minf(s.strecke.neigung(s.weg + probe * s.kugel_rest, probe) * wunsch, 7.0) - absf(probe - s.tempo) * 2.0
				if dann > beste:
					beste = dann
					soll = probe
		ergebnis.gas = clampf((soll - s.tempo) * 6.0, -1.0, 1.0)
	var fuchs: Node3D = s.fuchs
	if fuchs != null and gut:
		ziel = Vector2(fuchs.position.x, fuchs.position.z)
		ergebnis.aktion = ort.distance_to(ziel) < 1.0
	elif s.getragen >= (8 if gut else 14) or (s.getragen > 0 and s.lose.is_empty()):
		ziel = Vector2(s.Waggon.KASSE.x - 0.9, s.Waggon.KASSE.z + 0.8)
	elif s.phase == s.Phase.WETTE and (s.lose.size() < 5 or not gut):
		ziel = Vector2(s.Waggon.TISCH.x + 0.5, s.Waggon.TISCH.z + 1.55)
		if ort.distance_to(ziel) < 0.5:
			var dann: float = s.strecke.neigung(s.weg + s.tempo * (s.ROLLT - 0.3), s.tempo) * wunsch
			ergebnis.aktion = not gut or dann > 4.0
	elif not s.lose.is_empty():
		var weite := INF
		for chip: Node3D in s.lose:
			var da := Vector2(chip.position.x, chip.position.z)
			if ort.distance_to(da) < weite:
				weite = ort.distance_to(da)
				ziel = da
	if ort.distance_to(ziel) > 0.15:
		ergebnis.weg = ort.direction_to(ziel)
	return ergebnis
