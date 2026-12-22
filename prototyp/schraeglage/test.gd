extends SceneTree
## Bedient den Spaßtest mit echten Tasten: Menü, laufen, werfen, fahren, Pause, noch eine Runde.
##   godot --headless --path prototyp/schraeglage --script res://test.gd

var _fehler := 0
var _spiel: Node3D


func _init() -> void:
	_los.call_deferred()


func _los() -> void:
	_spiel = load("res://spiel.tscn").instantiate()
	root.add_child(_spiel)
	_spiel.runden = 0
	_spiel.merken = false
	await _warte(0.3)
	_pruefe(_spiel.zustand == _spiel.Zustand.MENUE, "beginnt nicht im Menü")
	await _tippe(KEY_1)
	_pruefe(_spiel.zustand == _spiel.Zustand.FAHRT and _spiel.allein, "1 startet nicht allein")
	await _warte(2.4)
	_pruefe(_spiel.phase == _spiel.Phase.WETTE, "Gäste setzen nicht")
	await _tippe(KEY_E)
	_pruefe(_spiel.phase == _spiel.Phase.ROLLT, "E wirft die Kugel nicht")
	var vorher: Vector3 = _spiel.spieler.position
	_taste(KEY_D, true)
	await _warte(0.5)
	_taste(KEY_D, false)
	_pruefe(_spiel.spieler.position.x > vorher.x + 0.5, "D läuft nicht nach rechts")
	await _tippe(KEY_ESCAPE)
	var zeit: float = _spiel.zeit
	await _warte(0.3)
	_pruefe(_spiel.pause and _spiel.zeit == zeit, "Esc hält nicht an")
	await _tippe(KEY_M)
	_pruefe(_spiel.zustand == _spiel.Zustand.MENUE, "M führt nicht zum Menü")

	await _tippe(KEY_2)
	_pruefe(not _spiel.allein, "2 startet nicht zu zweit")
	var tempo: float = _spiel.tempo
	_taste(KEY_UP, true)
	await _warte(0.8)
	_taste(KEY_UP, false)
	_pruefe(_spiel.tempo > tempo + 0.2, "Pfeil hoch gibt kein Gas")

	# Chips einsammeln und abliefern.
	_spiel._verstreue(4, _spiel.spieler.position + Vector3(0, 0.5, 0))
	await _warte(1.0)
	_pruefe(_spiel.getragen > 0, "Chips lassen sich nicht einsammeln")
	var kasse: int = _spiel.kasse
	_spiel.spieler.position = Vector3(4.0, 0, 0.0)
	await _warte(0.2)
	_pruefe(_spiel.kasse > kasse and _spiel.getragen == 0, "Kasse nimmt nichts an")

	# Der Fuchs fliegt hinaus.
	_spiel._fuchs_in = 0.0
	await _warte(0.2)
	_spiel.spieler.position = _spiel.fuchs.position + Vector3(0.7, 0, 0)
	await _tippe(KEY_E)
	_pruefe(_spiel.fuchs == null and _spiel.fuechse == 1, "Fuchs lässt sich nicht packen")

	_spiel.kasse = 900
	_spiel.zeit = 0.05
	await _warte(1.6)
	_pruefe(_spiel.zustand == _spiel.Zustand.ENDE and _spiel.runden == 1, "Runde endet nicht")
	await _tippe(KEY_SPACE)
	_pruefe(_spiel.zustand == _spiel.Zustand.FAHRT and _spiel.ziel == 700 and _spiel.kasse == 60, "Leertaste startet keine neue Runde")
	print("Schräglage: %s" % ("alles in Ordnung" if _fehler == 0 else "%d Fehler" % _fehler))
	quit(1 if _fehler > 0 else 0)


func _tippe(taste: Key) -> void:
	_taste(taste, true)
	await _warte(0.05)
	_taste(taste, false)
	await _warte(0.05)


func _taste(taste: Key, gedrueckt: bool) -> void:
	var ereignis := InputEventKey.new()
	ereignis.keycode = taste
	ereignis.physical_keycode = taste
	ereignis.pressed = gedrueckt
	Input.parse_input_event(ereignis)


func _warte(sekunden: float) -> void:
	await create_timer(sekunden).timeout


func _pruefe(gut: bool, text: String) -> void:
	if not gut:
		_fehler += 1
		printerr("FEHLER: " + text)
