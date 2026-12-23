class_name Sound
extends Node
## Spielt Klänge nach Namen und weiß nichts vom Spiel, darum taugt es auch für andere Projekte.
## Einmaliges über play(), Dauerndes über keep(): Das ruft man in jedem Bild neu, wer damit
## aufhört, lässt den Klang ausklingen. Ohne Sound-Knoten oder ohne Datei bleibt es still.

const FOLDER := "res://app/sounds/"  ## ein Klang je Datei, gerechnet von tools/sounds.py
const SETTINGS := "user://einstellungen.cfg"
const LEVELS: Array[Dictionary] = [
	{"name": "Aus", "db": -80.0},
	{"name": "Leise", "db": -12.0},
	{"name": "Mittel", "db": -3.0},
	{"name": "Laut", "db": 5.0},
]
const VOICES := 10  ## so viele einmalige Klänge zugleich
const REPEAT_USEC := 35_000  ## derselbe Klang nicht dichter
const SILENT := -50.0  ## leiser läuft eine Schleife gar nicht erst
const FADE := 7.0  ## je Sekunde

static var _one: Sound

var level := 2
var in_small := false  ## auch im kleinen Fenster
var persistent := true  ## Einstellungen lesen und schreiben

var _streams: Dictionary[StringName, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _played: Dictionary[StringName, int] = {}
var _loops: Dictionary[StringName, AudioStreamPlayer] = {}
var _loudness: Dictionary[StringName, float] = {}  ## gerade zu hören, 0 bis 1
var _wanted: Dictionary[StringName, Vector2] = {}  ## in diesem Bild verlangt: Lautstärke, Tonhöhe
var _other := -1  ## Prozess, der gerade selbst Ton macht, zum Beispiel die Schräglage
var _state := WindowStates.State.LARGE


func _init(with_settings := true) -> void:
	persistent = with_settings
	for i in VOICES:
		_voices.append(AudioStreamPlayer.new())
		add_child(_voices[i])
	for file in ResourceLoader.list_directory(FOLDER):
		_streams[StringName(file.get_basename())] = load(FOLDER + file)
	if persistent:
		var file := ConfigFile.new()
		if file.load(SETTINGS) == OK:
			level = clampi(int(file.get_value("ton", "stufe", level)), 0, LEVELS.size() - 1)
			in_small = bool(file.get_value("ton", "im_kleinen_fenster", in_small))


func _enter_tree() -> void:
	_one = self


func _exit_tree() -> void:
	if _one == self:
		_one = null


## db: lauter oder leiser als aufgenommen. pitch: Tonhöhe und Tempo.
static func play(id: StringName, db := 0.0, pitch := 1.0) -> void:
	if _one != null:
		_one._play(id, db, pitch)


## Hält eine Schleife am Laufen, bis zum nächsten Bild.
static func keep(id: StringName, db := 0.0, pitch := 1.0) -> void:
	if _one != null and db > SILENT:
		_one._wanted[id] = Vector2(db_to_linear(db), pitch)


## Für jede Blechtaste.
static func click(button: Button) -> void:
	if button.get_meta(&"big", false):
		play(&"switch", -11.0)
	elif button.toggle_mode and not button.button_pressed:
		play(&"switch_off", -15.0)
	else:
		play(&"switch", -16.0, 1.06)


func set_level(value: int) -> void:
	level = value
	_save()


func set_in_small(value: bool) -> void:
	in_small = value
	_save()


func set_window(state: WindowStates.State) -> void:
	_state = state
	if not is_audible():
		_silence()


## Schweigt, solange ein anderes Fenster des Spiels läuft.
func hush_for(process: int) -> void:
	if process <= 0:
		return
	_other = process
	_silence()
	while _other == process and OS.is_process_running(process):
		await get_tree().create_timer(1.0).timeout
	if _other == process:
		_other = -1


func is_audible() -> bool:
	return level > 0 and _other < 0 and (_state == WindowStates.State.LARGE or _state == WindowStates.State.SMALL and in_small)


func _save() -> void:
	if not is_audible():
		_silence()
	if not persistent:
		return
	var file := ConfigFile.new()
	file.set_value("ton", "stufe", level)
	file.set_value("ton", "im_kleinen_fenster", in_small)
	file.save(SETTINGS)


## Angehaltene Spieler mischt Godot nicht, Stille kostet also nichts.
func _silence() -> void:
	for voice in _voices:
		voice.stop()
	for id in _loops:
		_loops[id].stop()
		_loudness[id] = 0.0


func _play(id: StringName, db: float, pitch: float) -> void:
	if not is_audible() or not _streams.has(id):
		return
	var now := Time.get_ticks_usec()
	if now - _played.get(id, -REPEAT_USEC) < REPEAT_USEC:
		return
	_played[id] = now
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _streams[id]
	voice.volume_db = db + LEVELS[level]["db"]
	voice.pitch_scale = pitch
	voice.play()


## Läuft nach dem Elternknoten, dann haben alle Ansichten schon gesagt, was sie wollen.
func _process(delta: float) -> void:
	if is_audible():
		for id in _wanted:
			if not _loops.has(id) and _streams.has(id):
				_loops[id] = AudioStreamPlayer.new()
				_loops[id].stream = _streams[id]
				_loudness[id] = 0.0
				add_child(_loops[id])
		for id in _loops:
			var goal: Vector2 = _wanted.get(id, Vector2(0, _loops[id].pitch_scale))
			var loud := lerpf(_loudness[id], goal.x, 1.0 - exp(-FADE * delta))
			_loudness[id] = loud
			if loud < db_to_linear(SILENT):
				_loops[id].stop()
				continue
			_loops[id].volume_db = linear_to_db(loud) + LEVELS[level]["db"]
			_loops[id].pitch_scale = goal.y
			if not _loops[id].playing:
				_loops[id].play()
	_wanted.clear()
