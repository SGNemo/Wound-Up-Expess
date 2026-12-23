class_name Stimme
extends Node
## Hört auf Wunsch das Mikrofon ab und sagt nur, wie laut es gerade ist. Nichts wird gespeichert oder verschickt.

const BUS := &"Mikrofon"

var on := false
var loud := 0.0  ## 0 bis 1, so weit geht der Mund auf

var _player: AudioStreamPlayer
var _tap: AudioEffectCapture
var _top := 0.06  # lauteste Stelle der letzten Zeit, danach richtet sich, was laut ist
var _quiet := 0.004


func switch() -> void:
	on = not on
	loud = 0.0
	if on and _player == null:
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_mute(bus, true)  # man hört sich nicht selbst
		_tap = AudioEffectCapture.new()
		AudioServer.add_bus_effect(bus, _tap)
		_player = AudioStreamPlayer.new()
		_player.stream = AudioStreamMicrophone.new()
		_player.bus = BUS
		add_child(_player)
	if on:
		_player.play()
	elif _player != null:
		_player.stop()


func _exit_tree() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus > 0:
		AudioServer.remove_bus(bus)


func _process(delta: float) -> void:
	if not on:
		loud = 0.0
		return
	var count := _tap.get_frames_available()
	if count > 0:
		loud = maxf(loud * exp(-14.0 * delta), hear(_tap.get_buffer(count), delta))
	else:
		loud *= exp(-14.0 * delta)


## Lautstärke in Mundöffnung umrechnen, passt sich leisen und lauten Mikrofonen an.
func hear(frames: PackedVector2Array, delta: float) -> float:
	var sum := 0.0
	for frame in frames:
		sum += frame.x * frame.x
	var level := sqrt(sum / frames.size())
	_top = maxf(maxf(level, _top * exp(-0.12 * delta)), 0.02)
	_quiet = minf(lerpf(_quiet, level, 1.0 - exp(-0.15 * delta)), level * 1.2 + 0.0005)
	return clampf((level - _quiet * 2.5) / maxf(_top - _quiet * 2.5, 0.01), 0.0, 1.0) ** 0.7
