extends Node
## Alle Geräusche von Schräglage, beim Start ausgerechnet. Dateien braucht es dafür keine.

const RATE := 22050

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rumble := AudioStreamPlayer.new()
var _clack := 0.0


func _ready() -> void:
	for i in 18:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_sounds = {
		&"chip": _make(0.09, func(t: float) -> float: return (sin(t * 21000.0) + sin(t * 33500.0)) * 0.3 * exp(-t * 55.0)),
		&"clack": _make(0.14, func(t: float) -> float: return (sin(t * 520.0) * 0.6 + randf_range(-0.35, 0.35)) * exp(-t * 38.0)),
		&"glass": _make(0.4, func(t: float) -> float: return randf_range(-0.5, 0.5) * exp(-t * 26.0) + sin(t * 19000.0) * 0.25 * exp(-t * 12.0) + sin(t * 27700.0) * 0.2 * exp(-t * 16.0)),
		&"glass_clink": _make(0.35, func(t: float) -> float: return (sin(t * 15000.0) + 0.6 * sin(t * 22700.0)) * 0.22 * (exp(-t * 14.0) + (exp(-(t - 0.12) * 16.0) if t > 0.12 else 0.0))),
		&"throw": _make(0.3, func(t: float) -> float: return randf_range(-0.35, 0.35) * sin(minf(t * 10.0, PI)) * exp(-t * 4.0)),
		&"tick": _make(0.04, func(t: float) -> float: return sin(t * 9500.0) * 0.3 * exp(-t * 90.0)),
		&"win": _make(0.75, func(t: float) -> float: return _tune(t, [523.0, 659.0, 784.0, 1047.0], 0.1)),
		&"lose": _make(0.6, func(t: float) -> float: return _tune(t, [330.0, 277.0, 220.0], 0.14)),
		&"till": _make(0.5, func(t: float) -> float: return (sin(t * 13200.0) + sin(t * 19800.0) * 0.5) * 0.25 * exp(-t * 7.0)),
		&"fox": _make(0.5, func(t: float) -> float: return signf(sin(t * TAU * (620.0 if fmod(t, 0.2) < 0.1 else 470.0))) * 0.14),
		&"thud": _make(0.35, func(t: float) -> float: return (sin(t * 420.0 * exp(-t * 4.0)) * 0.8 + randf_range(-0.3, 0.3)) * exp(-t * 11.0)),
		&"rumble": _make(0.5, func(t: float) -> float: return (sin(t * 260.0) * 0.5 + randf_range(-0.4, 0.4)) * exp(-t * 7.0)),
		&"whistle": _make(0.9, func(t: float) -> float: return (sin(t * TAU * 587.0) + sin(t * TAU * 740.0) + randf_range(-0.4, 0.4)) * 0.16 * minf(1.0, t * 14.0) * minf(1.0, (0.9 - t) * 6.0)),
		&"sneeze": _make(0.7, func(t: float) -> float: return randf_range(-0.7, 0.7) * exp(-(t - 0.35) * 9.0) if t > 0.35 else sin(t * TAU * (240.0 + t * 500.0)) * 0.25 * t * 3.0),
		&"ouch": _make(0.3, func(t: float) -> float: return signf(sin(t * TAU * (430.0 - t * 700.0))) * 0.16 * exp(-t * 6.0) + sin(t * TAU * (860.0 - t * 1400.0)) * 0.1 * exp(-t * 6.0)),
		&"splash": _make(0.7, func(t: float) -> float: return randf_range(-0.6, 0.6) * exp(-t * 5.0) * (0.6 + 0.4 * sin(t * 90.0))),
		&"fire": _make(0.8, func(t: float) -> float: return randf_range(-0.5, 0.5) * minf(1.0, t * 8.0) * exp(-t * 3.5)),
		&"reels": _make(2.4, func(t: float) -> float: return sin(t * 5200.0) * 0.22 * exp(-fmod(t, 0.075) * 70.0)),
		# Alle Tasten auf einmal, leicht verstimmt
		&"piano": _make(1.4, func(t: float) -> float:
			var sum := 0.0
			for pitch: float in [131.0, 139.5, 165.0, 185.6, 220.5, 262.0, 278.0, 371.0]:
				sum += sin(t * TAU * pitch) + 0.4 * sin(t * TAU * pitch * 2.01)
			return sum * 0.085 * exp(-t * 2.6)),
	}
	var rolling := _make(2.0, func(t: float) -> float: return (sin(t * TAU * 48.0) * 0.35 + sin(t * TAU * 71.0) * 0.2 + randf_range(-0.12, 0.12)) * (0.8 + 0.2 * sin(t * TAU * 3.0)))
	rolling.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rolling.loop_end = int(2.0 * RATE)
	_rumble.stream = rolling
	_rumble.volume_db = -60.0
	add_child(_rumble)
	_rumble.play()


func play(which: StringName, loud := 0.0, pitch := 1.0) -> void:
	if not _sounds.has(which):
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _sounds[which]
	player.volume_db = loud
	player.pitch_scale = clampf(pitch, 0.3, 3.0)
	player.play()


## Fahrgeräusch: Rollen und Schienenstöße im Takt des Tempos.
func roll(delta: float, speed: float, loud: bool) -> void:
	_rumble.volume_db = lerpf(_rumble.volume_db, -26.0 + speed * 9.0 if loud and speed > 0.05 else -60.0, minf(1.0, delta * 4.0))
	_rumble.pitch_scale = 0.7 + speed * 0.45
	_clack += speed * delta
	if _clack > 0.62:
		_clack = 0.0
		if loud:
			play(&"clack", -14.0, randf_range(0.92, 1.05))


static func _tune(t: float, notes: Array, length: float) -> float:
	var at := mini(int(t / length), notes.size() - 1)
	var since := t - at * length
	return (sin(t * TAU * notes[at]) + 0.4 * sin(t * TAU * notes[at] * 2.0)) * 0.3 * exp(-since * 6.0)


static func _make(seconds: float, wave: Callable) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := int(seconds * RATE)
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / RATE), -1.0, 1.0) * 26000.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = data
	return sound
