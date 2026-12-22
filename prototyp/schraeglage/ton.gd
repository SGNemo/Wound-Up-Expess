extends Node
## Alle Geräusche, beim Start ausgerechnet. Dateien braucht es dafür keine.

const RATE := 22050

var _klaenge := {}
var _spieler: Array[AudioStreamPlayer] = []
var _naechster := 0


func _ready() -> void:
	for i in 14:
		var spieler := AudioStreamPlayer.new()
		add_child(spieler)
		_spieler.append(spieler)
	_klaenge = {
		"chip": _klang(0.09, func(t: float) -> float: return (sin(t * 21000.0) + sin(t * 33500.0)) * 0.3 * exp(-t * 55.0)),
		"schiene": _klang(0.14, func(t: float) -> float: return (sin(t * 520.0) * 0.6 + randf_range(-0.35, 0.35)) * exp(-t * 38.0)),
		"glas": _klang(0.4, func(t: float) -> float: return (randf_range(-0.5, 0.5) * exp(-t * 26.0) + sin(t * 19000.0) * 0.25 * exp(-t * 12.0) + sin(t * 27700.0) * 0.2 * exp(-t * 16.0))),
		"wurf": _klang(0.3, func(t: float) -> float: return randf_range(-0.35, 0.35) * sin(minf(t * 10.0, PI)) * exp(-t * 4.0)),
		"tick": _klang(0.04, func(t: float) -> float: return sin(t * 9500.0) * 0.3 * exp(-t * 90.0)),
		"gewinn": _klang(0.75, func(t: float) -> float: return _ton(t, [523.0, 659.0, 784.0, 1047.0], 0.1)),
		"verloren": _klang(0.6, func(t: float) -> float: return _ton(t, [330.0, 277.0, 220.0], 0.14)),
		"kasse": _klang(0.5, func(t: float) -> float: return (sin(t * 13200.0) + sin(t * 19800.0) * 0.5) * 0.25 * exp(-t * 7.0)),
		"fuchs": _klang(0.5, func(t: float) -> float: return signf(sin(t * TAU * (620.0 if fmod(t, 0.2) < 0.1 else 470.0))) * 0.14),
		"rumms": _klang(0.35, func(t: float) -> float: return (sin(t * 420.0 * exp(-t * 4.0)) * 0.8 + randf_range(-0.3, 0.3)) * exp(-t * 11.0)),
		"pfeife": _klang(0.9, func(t: float) -> float: return (sin(t * TAU * 587.0) + sin(t * TAU * 740.0) + randf_range(-0.4, 0.4)) * 0.16 * minf(1.0, t * 14.0) * minf(1.0, (0.9 - t) * 6.0)),
	}


func spiele(name: String, laut := 0.0, hoehe := 1.0) -> void:
	var spieler := _spieler[_naechster]
	_naechster = (_naechster + 1) % _spieler.size()
	spieler.stream = _klaenge[name]
	spieler.volume_db = laut
	spieler.pitch_scale = hoehe
	spieler.play()


static func _ton(t: float, folge: Array, dauer: float) -> float:
	var stelle := mini(int(t / dauer), folge.size() - 1)
	var seit := t - stelle * dauer
	return (sin(t * TAU * folge[stelle]) + 0.4 * sin(t * TAU * folge[stelle] * 2.0)) * 0.3 * exp(-seit * 6.0)


static func _klang(dauer: float, welle: Callable) -> AudioStreamWAV:
	var daten := PackedByteArray()
	var menge := int(dauer * RATE)
	daten.resize(menge * 2)
	for i in menge:
		daten.encode_s16(i * 2, int(clampf(welle.call(float(i) / RATE), -1.0, 1.0) * 26000.0))
	var klang := AudioStreamWAV.new()
	klang.format = AudioStreamWAV.FORMAT_16_BITS
	klang.mix_rate = RATE
	klang.data = daten
	return klang
