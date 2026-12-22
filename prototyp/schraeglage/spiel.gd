extends Node3D
## Spaßtest „Schräglage“: Einer fährt, die Kurven kippen das Casino, der andere rettet und zockt.
## Bewusst grau und getrennt vom richtigen Spiel. Prüfen soll er nur eins: Will man noch eine Runde?
##
## Startparameter hinter "--": --bot=gut|wild|gut2 spielt allein, --start=N setzt den Zufall,
## --bilder=ORDNER speichert unterwegs Bilder, --dauer=SEKUNDEN beendet nach so viel Spielzeit.

const Strecke := preload("strecke.gd")
const Waggon := preload("waggon.gd")
const Figur := preload("figur.gd")
const Ton := preload("ton.gd")
const Anzeige := preload("anzeige.gd")
const Bot := preload("bot.gd")

enum Zustand { MENUE, FAHRT, ENDE }
enum Phase { PAUSE, WETTE, ROLLT, ERGEBNIS }

const RUNDE := 300.0  ## Sekunden
const ZIEL := 500
const MEHR := 200  ## so viel höher liegt das Ziel nach einer geschafften Runde
const ANFANG := 60  ## in der Kasse
const WERT := 5  ## je Chip

const LANGSAM := 0.45
const SCHNELL := 1.45
const RUTSCHT := 8.5  ## Grad, ab hier rutschen Chips
const WANKT := 13.0  ## ab hier hält sich nur, wer sich festhält
const STUERZT := 17.0  ## ab hier fallen die Gäste um

const ROLLT := 5.0  ## Sekunden vom Wurf, bis die Kugel liegt
const TRAGEN := 20

var zustand := Zustand.MENUE
var phase := Phase.PAUSE
var pause := false
var allein := true
var strecke: Strecke
var weg := 0.0
var tempo := 0.8
var neigung := 0.0
var zeit := RUNDE
var kasse := ANFANG
var ziel := ZIEL
var laune := 1.0
var getragen := 0
var spieler: Figur
var fuchs: Figur
var lose: Array[RigidBody3D] = []
var gaeste_farbe := 1.0  ## worauf die Gäste setzen: -1 = Rot, 1 = Schwarz
var einsatz := 0
var kugel_rest := 0.0
var meldung := ""
var meldung_farbe := Color.WHITE
var meldung_zeit := 0.0
var hinweis := ""
var ende_seit := 0.0

var geworfen := 0
var gewonnen := 0
var verloren := 0
var fuechse := 0
var scherben := 0
var gestuerzt := 0
var runden := 0
var merken := true  ## der Test lässt die gezählten Runden in Ruhe
var bestes := 0

var _rng := RandomNumberGenerator.new()
var _kamera := Camera3D.new()
var _waggon := Waggon.new()
var _ton := Ton.new()
var _wette := Label3D.new()
var _gaeste: Array[Figur] = []
var _liegt: Array[float] = []  ## so lange liegt der Gast noch
var _flaschen: Array[RigidBody3D] = []
var _chipfarben: Array[StandardMaterial3D] = []
var _phase_rest := 0.0
var _kugel_ort := Vector2.ZERO
var _kugel_tempo := Vector2.ZERO
var _tick := 0.0
var _stolpert := 0.0
var _draussen := 0.0
var _kurt_gas := 0.0
var _kurt_pause := 0.0
var _kurt_niest := 0.0  ## bis zum nächsten Mal
var _niesen := 0.0
var _halt := 0
var _schiene := 0.0
var _fuchs_in := 40.0
var _fuchs_phase := 0  ## 0 schleicht, 1 stiehlt, 2 flieht
var _fuchs_rest := 0.0
var _beute := 0
var _fuchs_liegt := 0.0
var _flieger: Array[Dictionary] = []
var _wackeln := 0.0
var _bot: Bot
var _bilder := ""
var _bilder_in := 0.0
var _nummer := 0
var _schluss := 0.0


func _ready() -> void:
	_rng.randomize()
	for wort in OS.get_cmdline_user_args():
		var wert := wort.get_slice("=", 1)
		match wort.get_slice("=", 0):
			"--bot": _bot = Bot.new(self, wert)
			"--start": _rng.seed = wert.to_int()
			"--bilder": _bilder = wert
			"--dauer": _schluss = wert.to_float()
	_lade()
	for ton: Color in [Color(0.9, 0.3, 0.2), Color(0.25, 0.7, 0.62), Color(1.0, 0.75, 0.25)]:
		_chipfarben.append(Waggon.farbe(ton))
	var himmel := WorldEnvironment.new()
	himmel.environment = Environment.new()
	himmel.environment.background_mode = Environment.BG_COLOR
	himmel.environment.background_color = Color(0.2, 0.22, 0.28)
	himmel.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	himmel.environment.ambient_light_color = Color(0.75, 0.76, 0.85)
	himmel.environment.ambient_light_energy = 0.55
	add_child(himmel)
	var sonne := DirectionalLight3D.new()
	sonne.rotation_degrees = Vector3(-55, -25, 0)
	sonne.light_energy = 1.1
	sonne.light_color = Color(1.0, 0.92, 0.8)
	sonne.shadow_enabled = true
	add_child(sonne)
	add_child(_waggon)
	add_child(_ton)
	_kamera.fov = 36.0
	add_child(_kamera)
	_wette.font_size = 72
	_wette.pixel_size = 0.006
	_wette.outline_size = 20
	_wette.position = Waggon.TISCH + Vector3(0, 1.75, -0.6)
	add_child(_wette)
	var ebene := CanvasLayer.new()
	var anzeige := Anzeige.new()
	anzeige.spiel = self
	ebene.add_child(anzeige)
	add_child(ebene)
	_baue_auf()
	if _bot != null:
		starte(not _bot.faehrt)


func starte(ohne_freund: bool) -> void:
	allein = ohne_freund
	_baue_auf()
	zustand = Zustand.FAHRT
	pause = false
	_ton.spiele("pfeife")
	_sage("Alle einsteigen!", Color(1.0, 0.8, 0.4))


func _baue_auf() -> void:
	for ding: Node in lose + _flaschen + _gaeste:
		ding.queue_free()
	for flug in _flieger:
		flug.figur.queue_free()
	for figur: Figur in [spieler, fuchs]:
		if figur != null:
			figur.queue_free()
	lose.clear()
	_flaschen.clear()
	_gaeste.clear()
	_liegt.clear()
	_flieger.clear()
	fuchs = null
	strecke = Strecke.new(_rng)
	weg = 0.0
	tempo = 0.8
	zeit = RUNDE
	kasse = ANFANG
	laune = 1.0
	getragen = 0
	kugel_rest = 0.0
	geworfen = 0
	gewonnen = 0
	verloren = 0
	fuechse = 0
	scherben = 0
	gestuerzt = 0
	ende_seit = 0.0
	_halt = 0
	_draussen = 0.0
	_stolpert = 0.0
	_kurt_gas = 0.0
	_kurt_pause = 0.0
	_kurt_niest = 24.0
	_niesen = 0.0
	_fuchs_in = 38.0
	phase = Phase.PAUSE
	_phase_rest = 2.0
	_kugel_ort = Vector2.ZERO
	_kugel_tempo = Vector2.ZERO
	_waggon.kugel.position = Waggon.TISCH + Vector3(0, 0.16, 0)

	spieler = Figur.new(Color(0.2, 0.42, 0.75), Color(0.85, 0.72, 0.58))
	spieler.position = Vector3(1.2, 0, 1.0)
	add_child(spieler)
	var plaetze := [Vector3(-2.3, 0, -0.6), Vector3(-1.6, 0, -1.55), Vector3(-0.4, 0, -1.78), Vector3(0.8, 0, -1.55), Vector3(1.5, 0, -0.6)]
	var maentel := [Color(0.35, 0.33, 0.36), Color(0.5, 0.36, 0.36), Color(0.36, 0.42, 0.36), Color(0.46, 0.42, 0.34), Color(0.34, 0.38, 0.47)]
	var koepfe := [Color(0.16, 0.16, 0.18), Color(0.9, 0.62, 0.62), Color(0.62, 0.52, 0.42), Color(0.88, 0.86, 0.8), Color(0.55, 0.55, 0.6)]
	for i in 5:
		var gast := Figur.new(maentel[i], koepfe[i], [0.42, 0.14, 0.18, 0.28, 0.22][i], i != 0)
		gast.position = plaetze[i]
		gast.rotation.y = atan2(Waggon.TISCH.x - gast.position.x, Waggon.TISCH.z - gast.position.z)
		add_child(gast)
		_gaeste.append(gast)
		_liegt.append(0.0)
	for i in 9:
		var form := CylinderShape3D.new()
		form.radius = 0.09
		form.height = 0.42
		var netz := CylinderMesh.new()
		netz.top_radius = 0.04
		netz.bottom_radius = 0.09
		netz.height = 0.42
		_flaschen.append(_ding(form, netz, Waggon.farbe(Color(0.2, 0.5, 0.3) if i % 2 else Color(0.6, 0.35, 0.15)),
			Waggon.THEKE + Vector3(-1.35 + i * 0.33, 1.17, 0.1 if i % 2 else -0.1), 0.24, 0.6))


func _physics_process(delta: float) -> void:
	if _schluss > 0.0:
		_schluss -= delta
		if _schluss <= 0.0:
			get_tree().quit()
	if _bilder != "":
		_bilder_in -= delta
		if _bilder_in <= 0.0:
			_bilder_in = 6.0
			_bild()
	match zustand:
		Zustand.MENUE:
			tempo = 0.8
			if weg > 200.0:
				weg = 0.0
			_fahre(delta, 0.0)
		Zustand.ENDE:
			ende_seit += delta
			_fahre(delta, -1.0)
		Zustand.FAHRT:
			_runde(delta)
	_bewege_welt(delta)


func _runde(delta: float) -> void:
	var tun := _bot.eingabe() if _bot != null else _eingabe()
	zeit = maxf(0.0, zeit - delta)
	meldung_zeit = maxf(0.0, meldung_zeit - delta)
	var gas: float = _kurt(delta, tun.kurt) if allein else tun.gas
	_fahre(delta, gas)
	_halte()
	_spiele_kugel(delta)
	_fuchs(delta)
	_spieler(delta, tun)
	_gaeste_stehen(delta)
	_sachen()
	_hinweise()
	if zeit <= 0.0:
		_beende()


func _eingabe() -> Dictionary:
	var lauf := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var gas := float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN))
	for geraet in Input.get_connected_joypads():
		gas += Input.get_joy_axis(geraet, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(geraet, JOY_AXIS_TRIGGER_LEFT)
		var knueppel := Input.get_joy_axis(geraet, JOY_AXIS_LEFT_Y)
		if absf(knueppel) > 0.25:
			gas -= knueppel
	var tun := {"weg": lauf.limit_length(), "aktion": _aktion, "halten": Input.is_physical_key_pressed(KEY_SHIFT), "kurt": _kurt_ruf, "gas": clampf(gas, -1.0, 1.0)}
	_aktion = false
	_kurt_ruf = false
	return tun


var _aktion := false
var _kurt_ruf := false


func _unhandled_input(ereignis: InputEvent) -> void:
	if not (ereignis is InputEventKey and ereignis.pressed and not ereignis.echo):
		return
	var taste: Key = ereignis.physical_keycode
	match zustand:
		Zustand.MENUE:
			if taste in [KEY_1, KEY_KP_1]:
				starte(true)
			elif taste in [KEY_2, KEY_KP_2]:
				starte(false)
			elif taste == KEY_ESCAPE:
				get_tree().quit()
		Zustand.ENDE:
			if ende_seit > 1.2 and taste in [KEY_SPACE, KEY_ENTER]:
				ziel = ziel + MEHR if kasse >= ziel else ZIEL
				starte(allein)
			elif taste in [KEY_M, KEY_ESCAPE]:
				_zum_menue()
		Zustand.FAHRT:
			if taste == KEY_ESCAPE:
				pause = not pause
				_halte_an(pause)
			elif pause and taste == KEY_M:
				_zum_menue()
			elif not pause and taste in [KEY_E, KEY_SPACE]:
				_aktion = true
			elif not pause and taste == KEY_Q:
				_kurt_ruf = true


func _zum_menue() -> void:
	_halte_an(false)
	pause = false
	ziel = ZIEL
	_baue_auf()
	zustand = Zustand.MENUE


func _halte_an(ja: bool) -> void:
	set_physics_process(not ja)
	PhysicsServer3D.set_active(not ja)


## Kurt fährt vorsichtig. Auf Zuruf gibt er kurz Gas, danach muss er durchatmen.
func _kurt(delta: float, ruf: bool) -> float:
	_kurt_gas = maxf(0.0, _kurt_gas - delta)
	_kurt_pause = maxf(0.0, _kurt_pause - delta)
	if ruf and _kurt_pause <= 0.0:
		_kurt_gas = 3.5
		_kurt_pause = 7.0
		_ton.spiele("pfeife", -4.0)
		_sage("Kurt: „Festhalten!“", Color(1.0, 0.8, 0.4))
	_kurt_niest -= delta
	_niesen = maxf(0.0, _niesen - delta)
	if _kurt_niest <= 0.0:
		_kurt_niest = _rng.randf_range(20.0, 32.0)
		_niesen = 3.0
		_ton.spiele("rumms", -4.0, 1.6)
		_sage("Kurt niest auf den Regler!", Color(1.0, 0.55, 0.2))
	var soll := 1.3 if _kurt_gas > 0.0 else 1.25 if _niesen > 0.0 else 0.82
	return clampf((soll - tempo) * 5.0, -1.0, 1.0)


func _fahre(delta: float, gas: float) -> void:
	tempo = clampf(tempo + gas * delta * 0.55, 0.0 if zustand == Zustand.ENDE else LANGSAM, SCHNELL)
	weg += tempo * delta
	neigung = lerpf(neigung, strecke.neigung(weg, tempo), 1.0 - exp(-6.0 * delta))
	var schief := deg_to_rad(neigung)
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3(sin(schief), -cos(schief), 0))
	_schiene += tempo * delta
	if _schiene > 0.62 and zustand != Zustand.MENUE:
		_schiene = 0.0
		_ton.spiele("schiene", -14.0, randf_range(0.92, 1.05))


## Jeder Halt, an dem der Zug vorbeikommt, bringt Fahrgeld und frische Laune.
func _halte() -> void:
	if weg < (_halt + 1) * Strecke.HALT_ALLE:
		return
	_halt += 1
	kasse += 30
	laune = minf(1.0, laune + 0.15)
	_ton.spiele("pfeife", -5.0)
	_sage("Halt %d: 30 Fahrgeld" % _halt, Color(1.0, 0.8, 0.4))


func _spiele_kugel(delta: float) -> void:
	_phase_rest -= delta
	match phase:
		Phase.PAUSE:
			_wette.text = ""
			if _phase_rest <= 0.0 and _stehende() >= 3:
				phase = Phase.WETTE
				gaeste_farbe = -1.0 if _rng.randf() < 0.5 else 1.0
				var spaet := 1.0 - zeit / RUNDE
				einsatz = roundi((40.0 + 50.0 * spaet) * (0.4 + 0.6 * laune) / 10.0) * 10
				_ton.spiele("chip")
		Phase.WETTE:
			_wette.text = "Gäste: %d auf %s\nihr braucht %s" % [einsatz, _farbname(gaeste_farbe), _farbname(-gaeste_farbe)]
			_wette.modulate = Color(1.0, 0.5, 0.4) if gaeste_farbe > 0.0 else Color(0.8, 0.86, 1.0)
		Phase.ROLLT:
			kugel_rest = maxf(0.0, kugel_rest - delta)
			var zug := Vector2(sin(deg_to_rad(neigung)) * 14.0, 0) - _kugel_ort * 7.0 - _kugel_tempo * 1.3
			_kugel_tempo += zug * delta
			_kugel_ort += _kugel_tempo * delta
			if _kugel_ort.length() > Waggon.TISCH_RADIUS - 0.14:
				_kugel_ort = _kugel_ort.limit_length(Waggon.TISCH_RADIUS - 0.14)
				var nach_aussen := _kugel_ort.normalized()
				_kugel_tempo -= nach_aussen * maxf(0.0, _kugel_tempo.dot(nach_aussen)) * 1.4
			_tick -= delta * (1.0 + _kugel_tempo.length() * 2.0)
			if _tick <= 0.0:
				_tick = 0.55
				_ton.spiele("tick", -6.0)
			_waggon.kugel.position = Waggon.TISCH + Vector3(_kugel_ort.x, 0.16, _kugel_ort.y)
			_wette.text = "%s!  %.0f" % [_farbname(-gaeste_farbe), ceilf(kugel_rest)]
			if kugel_rest <= 0.0:
				_kugel_liegt()
		Phase.ERGEBNIS:
			if _phase_rest <= 0.0:
				phase = Phase.PAUSE
				_phase_rest = 0.8


func _wirf() -> void:
	phase = Phase.ROLLT
	kugel_rest = ROLLT
	geworfen += 1
	var winkel := _rng.randf() * TAU
	var dreh := 1.0 if _rng.randf() < 0.5 else -1.0
	_kugel_ort = Vector2.from_angle(winkel) * 1.0
	_kugel_tempo = Vector2.from_angle(winkel + PI / 2 * dreh) * _rng.randf_range(3.0, 4.2)
	_ton.spiele("wurf")


func _kugel_liegt() -> void:
	phase = Phase.ERGEBNIS
	_phase_rest = 1.6
	var seite := signf(_kugel_ort.x) if _kugel_ort.x != 0.0 else 1.0
	_wette.text = _farbname(seite)
	if seite != gaeste_farbe:
		gewonnen += 1
		_ton.spiele("gewinn")
		_sage("%s! %d für euch" % [_farbname(seite), einsatz], Color(1.0, 0.8, 0.35))
		_verstreue(einsatz / WERT, Waggon.TISCH + Vector3(0, 0.55, 0.3))
	else:
		var weg_damit := mini(kasse, einsatz)
		kasse -= weg_damit
		laune = minf(1.0, laune + 0.1)
		_ton.spiele("verloren")
		_sage("%s. Die Gäste kassieren %d" % [_farbname(seite), weg_damit], Color(0.95, 0.4, 0.3))


func _fuchs(delta: float) -> void:
	if fuchs == null:
		_fuchs_in -= delta
		if _fuchs_in <= 0.0 and zeit > 20.0:
			fuchs = Figur.new(Color(0.3, 0.24, 0.2), Color(0.95, 0.48, 0.14), 0.36, true)
			fuchs.position = Vector3(-Waggon.HALB + 0.3, 0, 0.1)
			add_child(fuchs)
			_fuchs_phase = 0
			_beute = 0
			_fuchs_liegt = 0.0
			_ton.spiele("fuchs")
			_sage("Der Fuchs will an die Kasse!", Color(1.0, 0.55, 0.2))
		return
	if _fuchs_liegt > 0.0:
		_fuchs_liegt -= delta
		fuchs.kippen = move_toward(fuchs.kippen, 1.0 if _fuchs_liegt > 0.4 else 0.0, delta * 5.0)
		fuchs.position.x = clampf(fuchs.position.x + sin(deg_to_rad(neigung)) * 9.0 * delta, -Waggon.HALB - 0.4, Waggon.HALB + 0.4)
		if absf(fuchs.position.x) > Waggon.HALB + 0.2 and absf(fuchs.position.z) < 0.95:
			_fuchs_fliegt(signf(fuchs.position.x))
		return
	fuchs.kippen = 0.0
	if absf(neigung) > WANKT + 1.0:
		_fuchs_liegt = 1.6
		fuchs.kippseite = signf(neigung)
		_ton.spiele("rumms")
		_verstreue(_beute, fuchs.position + Vector3(0, 0.8, 0))
		_beute = 0
		return
	if _fuchs_phase == 1:
		_fuchs_rest -= delta
		if _fuchs_rest <= 0.0:
			_fuchs_rest = 0.4
			var griff := mini(1, kasse / WERT)
			kasse -= griff * WERT
			_beute += griff
			_ton.spiele("chip", -3.0, 0.8)
			if _beute >= 10 or griff == 0:
				_fuchs_phase = 2
				_sage("Er haut ab!", Color(1.0, 0.55, 0.2))
		fuchs.zeige_stapel(_beute, _chipfarben[2])
		return
	var ziel := Vector3(4.1, 0, -0.35) if _fuchs_phase == 0 else Vector3(-Waggon.HALB - 0.5, 0, 0.1)
	var hin := ziel - fuchs.position
	if absf(hin.x) > 1.0 and absf(fuchs.position.x - Waggon.TISCH.x) < 3.2:
		hin.z = 1.25 - fuchs.position.z  # vorn um den Tisch
	var schritt := 1.9 if _fuchs_phase == 0 else 2.5
	fuchs.position += hin.normalized() * schritt * delta
	fuchs.rotation.y = lerp_angle(fuchs.rotation.y, atan2(hin.x, hin.z), delta * 9.0)
	if fuchs.position.distance_to(ziel) < 0.2:
		if _fuchs_phase == 0:
			_fuchs_phase = 1
			_fuchs_rest = 0.4
		else:
			verloren += _beute * WERT
			_sage("Der Fuchs ist weg, mit %d" % (_beute * WERT), Color(0.95, 0.4, 0.3))
			fuchs.queue_free()
			fuchs = null
			_fuchs_in = _rng.randf_range(28.0, 42.0)


func _fuchs_fliegt(seite: float) -> void:
	fuechse += 1
	_ton.spiele("rumms")
	_ton.spiele("gewinn", -8.0)
	_sage("Raus mit dem Fuchs!", Color(1.0, 0.8, 0.35))
	_verstreue(_beute, fuchs.position + Vector3(0, 0.8, 0))
	_beute = 0
	fuchs.zeige_stapel(0, null)
	_flieger.append({"figur": fuchs, "tempo": Vector3(seite * 9.0, 5.0, 0.0), "alter": 0.0})
	fuchs = null
	_fuchs_in = _rng.randf_range(28.0, 42.0)


func _spieler(delta: float, tun: Dictionary) -> void:
	if _draussen > 0.0:  # rennt dem Zug hinterher
		_draussen -= delta
		if _draussen <= 0.0:
			spieler.visible = true
			spieler.position = Vector3(-signf(spieler.position.x) * (Waggon.HALB - 0.7), 0, 0)
			_sage("Gerade noch aufgesprungen!", Color(1.0, 0.8, 0.4))
		return
	var hang := sin(deg_to_rad(neigung))
	var haelt: bool = tun.halten and _stolpert <= 0.0
	var lauf := Vector3.ZERO
	if _stolpert > 0.0:
		_stolpert -= delta
		spieler.kippen = move_toward(spieler.kippen, 1.0 if _stolpert > 0.35 else 0.0, delta * 6.0)
		lauf = Vector3(hang * 16.0, 0, 0)
	else:
		spieler.kippen = move_toward(spieler.kippen, 0.0, delta * 6.0)
		if not haelt:
			lauf = Vector3(tun.weg.x, 0, tun.weg.y) * (4.4 - 0.07 * getragen)
			lauf.x += hang * 7.0
			if absf(neigung) > WANKT:
				_stolpert = 1.1
				_wackeln = 0.4
				spieler.kippseite = signf(neigung)
				_ton.spiele("rumms")
				_verstreue(getragen / 2 + getragen % 2, spieler.position + Vector3(0, 0.9, 0))
				getragen /= 2
	var ort := spieler.position + lauf * delta
	ort.z = clampf(ort.z, -1.7, 1.75)
	if ort.x < -3.1:
		ort.z = maxf(ort.z, -0.85)
	var vom_tisch := Vector2(ort.x - Waggon.TISCH.x, ort.z - Waggon.TISCH.z)
	if vom_tisch.length() < 1.6:
		vom_tisch = vom_tisch.normalized() * 1.6
		ort = Vector3(Waggon.TISCH.x + vom_tisch.x, 0, minf(Waggon.TISCH.z + vom_tisch.y, 1.75))
	if ort.x > 4.15 and ort.z < -0.35:
		if spieler.position.z >= -0.35:
			ort.z = -0.35
		else:
			ort.x = 4.15
	if absf(ort.z) > 0.85:  # neben der Tür ist Wand
		ort.x = clampf(ort.x, -Waggon.HALB + 0.35, Waggon.HALB - 0.35)
	elif _stolpert <= 0.0:  # von allein läuft niemand hinaus
		ort.x = clampf(ort.x, -Waggon.HALB + 0.3, Waggon.HALB - 0.3)
	spieler.position = ort
	if tun.weg.length() > 0.1 and not haelt and _stolpert <= 0.0:
		spieler.rotation.y = lerp_angle(spieler.rotation.y, atan2(tun.weg.x, tun.weg.y), delta * 14.0)
	if absf(ort.x) > Waggon.HALB + 0.3:
		_draussen = 3.0
		_stolpert = 0.0
		spieler.visible = false
		verloren += getragen * WERT
		getragen = 0
		_ton.spiele("verloren")
		_sage("Mann über Bord!", Color(0.95, 0.4, 0.3))
		return
	if _stolpert <= 0.0:
		_sammle()
		if getragen > 0 and Vector2(ort.x - Waggon.KASSE.x, ort.z - Waggon.KASSE.z).length() < 1.7:
			kasse += getragen * WERT
			_ton.spiele("kasse")
			_sage("+%d in die Kasse" % (getragen * WERT), Color(1.0, 0.8, 0.35))
			getragen = 0
		if tun.aktion:
			if fuchs != null and ort.distance_to(fuchs.position) < 1.35:
				_fuchs_fliegt(1.0 if ort.x > 0.0 else -1.0)
			elif phase == Phase.WETTE and vom_tisch.length() < 2.5:
				_wirf()
	spieler.zeige_stapel(getragen, _chipfarben[2])


func _sammle() -> void:
	for i in range(lose.size() - 1, -1, -1):
		var chip := lose[i]
		if getragen >= TRAGEN:
			return
		var ab := chip.position - spieler.position
		if ab.y < 1.0 and Vector2(ab.x, ab.z).length() < 0.75:
			getragen += 1
			_ton.spiele("chip", -6.0, 1.0 + getragen * 0.03)
			chip.queue_free()
			lose.remove_at(i)


func _gaeste_stehen(delta: float) -> void:
	for i in _gaeste.size():
		var gast := _gaeste[i]
		if _liegt[i] > 0.0:
			_liegt[i] -= delta
			gast.kippen = move_toward(gast.kippen, 1.0 if _liegt[i] > 0.6 else 0.0, delta * 5.0)
		elif absf(neigung) > STUERZT + i * 0.5:
			_liegt[i] = 3.5 + i * 0.3
			gast.kippseite = signf(neigung)
			gestuerzt += 1
			laune = maxf(0.0, laune - 0.07)
			_wackeln = 0.3
			_ton.spiele("rumms", -4.0, 1.1 + i * 0.08)
			_verstreue(1, gast.position + Vector3(0, 1.0, 0.5))
		else:
			gast.kippen = move_toward(gast.kippen, 0.0, delta * 5.0)
	laune = minf(1.0, laune + delta * 0.004)


func _stehende() -> int:
	return _liegt.count(0.0) + _liegt.filter(func(rest: float) -> bool: return rest < 0.0).size()


## Was hinausrutscht, ist weg. Was von der Theke fällt, zerbricht.
func _sachen() -> void:
	for i in range(lose.size() - 1, -1, -1):
		var chip := lose[i]
		if chip.position.y < -0.6 or absf(chip.position.x) > Waggon.HALB + 0.5:
			verloren += WERT
			chip.queue_free()
			lose.remove_at(i)
		elif Engine.get_physics_frames() % 90 == 0 and chip.linear_velocity.length() < 0.4 and _unerreichbar(chip.position):
			chip.linear_velocity = Vector3(0, 2.5 if chip.position.y > 0.5 else 4.5, 3.6)
	for i in range(_flaschen.size() - 1, -1, -1):
		var flasche := _flaschen[i]
		if flasche.position.y < 0.45:
			scherben += 1
			laune = maxf(0.0, laune - 0.03)
			_ton.spiele("glas", -3.0, randf_range(0.85, 1.15))
			flasche.queue_free()
			_flaschen.remove_at(i)


## Hinter dem Tisch und auf Möbeln kommt niemand heran. Von dort schubst es einer der Gäste nach vorn.
func _unerreichbar(ort: Vector3) -> bool:
	return ort.y > 0.7 or ort.z < -0.9 or Vector2(ort.x - Waggon.TISCH.x, ort.z - Waggon.TISCH.z).length() < 1.1


func _hinweise() -> void:
	hinweis = ""
	if _bot != null and _bilder == "":
		return
	var ort := spieler.position
	if fuchs != null:
		hinweis = "E: Fuchs packen und hinauswerfen" if ort.distance_to(fuchs.position) < 1.35 else "Fang den Fuchs!"
	elif absf(strecke.neigung(weg + tempo * 0.7, tempo)) > WANKT - 1.0:
		hinweis = "Umschalt: festhalten!"
	elif phase == Phase.WETTE and Vector2(ort.x - Waggon.TISCH.x, ort.z - Waggon.TISCH.z).length() < 2.5:
		hinweis = "E: Kugel werfen, wenn der goldene Strich in der richtigen Kurve steht" if geworfen < 3 else "E: Kugel werfen"
	elif getragen > 0 and lose.is_empty():
		hinweis = "Chips zur Kasse bringen"
	elif not lose.is_empty() and gewonnen < 3:
		hinweis = "Chips einsammeln!"
	elif phase == Phase.WETTE and geworfen < 2:
		hinweis = "Lauf an den Tisch"


func _bewege_welt(delta: float) -> void:
	_waggon.zeige_strecke(strecke, weg)
	_wackeln = maxf(0.0, _wackeln - delta)
	var stoss := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _wackeln * 0.12
	_kamera.position = Vector3(0, 5.6, 13.6) + stoss
	_kamera.look_at(Vector3(0, 1.55, 0) + stoss * 0.5)
	_kamera.rotate_object_local(Vector3.BACK, deg_to_rad(neigung))
	spieler.bewege(delta, 3.0 if zustand == Zustand.FAHRT else 0.0, neigung)
	for gast in _gaeste:
		gast.bewege(delta, 0.15, neigung)
	if fuchs != null:
		fuchs.bewege(delta, 2.0, neigung)
	for i in range(_flieger.size() - 1, -1, -1):
		var flug := _flieger[i]
		flug.alter += delta
		flug.tempo.y -= 13.0 * delta
		flug.figur.position += flug.tempo * delta
		flug.figur.rotation.z -= delta * 9.0 * signf(flug.tempo.x)
		if flug.alter > 2.0:
			flug.figur.queue_free()
			_flieger.remove_at(i)


func _verstreue(menge: int, ort: Vector3) -> void:
	for i in menge:
		var form := CylinderShape3D.new()
		form.radius = 0.15
		form.height = 0.06
		var netz := CylinderMesh.new()
		netz.top_radius = 0.15
		netz.bottom_radius = 0.15
		netz.height = 0.06
		var chip := _ding(form, netz, _chipfarben[i % 3], ort + Vector3(_rng.randf_range(-0.3, 0.3), i * 0.05, _rng.randf_range(0.0, 0.3)), 0.15, 0.08)
		chip.linear_velocity = Vector3(_rng.randf_range(-2.4, 2.4), _rng.randf_range(2.0, 4.0), _rng.randf_range(0.8, 2.6))
		chip.angular_velocity = Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))
		lose.append(chip)


func _ding(form: Shape3D, netz: Mesh, material: Material, ort: Vector3, reibung: float, masse: float) -> RigidBody3D:
	var ding := RigidBody3D.new()
	var huelle := CollisionShape3D.new()
	huelle.shape = form
	ding.add_child(huelle)
	var teil := MeshInstance3D.new()
	teil.mesh = netz
	teil.material_override = material
	ding.add_child(teil)
	ding.mass = masse
	ding.can_sleep = false  # die Schwerkraft dreht sich ständig
	ding.physics_material_override = PhysicsMaterial.new()
	ding.physics_material_override.friction = reibung
	ding.position = ort
	add_child(ding)
	return ding


func _beende() -> void:
	kasse += getragen * WERT
	getragen = 0
	zustand = Zustand.ENDE
	hinweis = ""
	runden += 1
	bestes = maxi(bestes, kasse)
	_ton.spiele("gewinn" if kasse >= ziel else "verloren")
	if _bot != null:
		print("kasse=%d wuerfe=%d/%d verloren=%d fuechse=%d scherben=%d gestuerzt=%d halte=%d" % [kasse, gewonnen, geworfen, verloren, fuechse, scherben, gestuerzt, _halt])
		if _bilder == "":
			get_tree().quit()
	elif merken:
		_sichere()


func _farbname(seite: float) -> String:
	return "ROT" if seite < 0.0 else "SCHWARZ"


func _sage(text: String, ton: Color) -> void:
	meldung = text
	meldung_farbe = ton
	meldung_zeit = 2.4


## Die Zahl der Runden ist das eigentliche Ergebnis des Tests.
func _sichere() -> void:
	var datei := FileAccess.open("user://runden.json", FileAccess.WRITE)
	if datei != null:
		datei.store_string(JSON.stringify({"runden": runden, "bestes": bestes}))


func _lade() -> void:
	if _bot != null or not FileAccess.file_exists("user://runden.json"):
		return
	var stand: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://runden.json"))
	if stand is Dictionary:
		runden = int(stand.get("runden", 0))
		bestes = int(stand.get("bestes", 0))


func _bild() -> void:
	await RenderingServer.frame_post_draw
	_nummer += 1
	get_viewport().get_texture().get_image().save_png(_bilder.path_join("bild-%02d.png" % _nummer))
