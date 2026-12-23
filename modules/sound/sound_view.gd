extends ModuleView
## Der Zug und die Bahnsteige, wie man sie hört. Was wann klingt, folgt aus dem Fahrplan.
## Von außen und im kleinen Fenster hört man die Lok, im Waggon vor allem die Schienen.
## Was einzelne Spiele klingen lassen, steht in deren Ansicht.

const PULL_SECONDS := 4.6  ## so lange klingt das Anfahren
const BRAKE_SECONDS := 3.05  ## so lange das Bremsen

var _trip: TripSim
var _train: TrainSim
var _phase_start := -1
var _last := 0.0  ## Sekunden in dieser Phase, beim letzten Bild
var _last_left := 0.0
var _inside := 0.0


func setup(_sim: SimModule) -> void:
	_trip = simulation.get_module(&"trip")
	_train = simulation.get_module(&"train")
	_look_up()


func refresh(_delta: float) -> void:
	_inside = maxf(stage.openness, stage.back_openness)
	var now := (simulation.now_usec - _trip.phase_start_usec) / 1e6
	var left := (_trip.phase_end_usec - simulation.now_usec) / 1e6
	if _trip.phase_start_usec != _phase_start:
		_phase_start = _trip.phase_start_usec
		_last = -0.001
		_last_left = INF
	# Nach einem Sprung (Pause, Vorspulen) klingt nichts nach.
	if now - _last < 1.0:
		_cues(now, left)
	_last = now
	_last_left = left
	_ride(now)


func _look_up() -> void:
	_phase_start = _trip.phase_start_usec
	_last = (simulation.now_usec - _phase_start) / 1e6
	_last_left = (_trip.phase_end_usec - simulation.now_usec) / 1e6


func _cues(now: float, left: float) -> void:
	match _trip.phase:
		TripSim.Phase.DRIVING:
			var hold := 0.0
			if _trip.stop_index == 0:
				hold = TrainSim.BOARDING_SECONDS
				for i in 3:
					if _at(now, 0.25 + 0.42 * i):
						Sound.play(&"gear_engage", _outside(-6.0, -12.0), 0.8 + 0.07 * i)
				if _at(now, 1.7):
					Sound.play(&"guard_whistle", _outside(-13.0, -20.0))
				if _at(now, hold - 1.4):
					Sound.play(&"chime_whistle", _outside(-7.0, -14.0))
			if _at(now, hold):
				Sound.play(&"pull_away", _outside(-5.0, -14.0))
			if _at(now, hold + 0.12):
				Sound.play(&"coupling", _outside(-14.0, -13.0), randf_range(0.92, 1.06))
			if left <= BRAKE_SECONDS and _last_left > BRAKE_SECONDS:
				Sound.play(&"loco_stop", _outside(-9.0, -17.0))
		TripSim.Phase.AT_STOP:
			if _at(now, 0.2):
				Sound.play(&"steam_burst", _outside(-10.0, -18.0), 0.85)
			if _at(now, 1.1):
				Sound.play(&"door_slam", _outside(-14.0, -13.0), randf_range(0.93, 1.05))
		TripSim.Phase.WAITING:
			if _at(now, 0.4) and _trip.trips_done > 0:
				Sound.play(&"hour_chime", _outside(-9.0, -11.0))


## Kam dieser Zeitpunkt der Phase seit dem letzten Bild vorbei?
func _at(now: float, moment: float) -> bool:
	return _last < moment and now >= moment


func _ride(now: float) -> void:
	if _trip.phase == TripSim.Phase.AT_STOP:
		Sound.keep(&"platform", _outside(-20.0, -28.0))
	var pace := _train.speed / TrainSim.SPEED
	if pace <= 0.02:
		return
	var fast := smoothstep(0.45, 0.9, pace)
	Sound.keep(&"rail_slow", _outside(-19.0, -17.0) + linear_to_db(sqrt(1.0 - fast) * smoothstep(0.0, 0.3, pace) + 0.0001))
	Sound.keep(&"rail_fast", _outside(-20.0, -18.0) + linear_to_db(sqrt(fast) + 0.0001))
	# Beim Anfahren klingt die Lok aus pull_away, beim Bremsen bekommt sie keinen Dampf.
	var hold := TrainSim.BOARDING_SECONDS if _trip.stop_index == 0 else 0.0
	if now > hold + PULL_SECONDS and pace > 0.85:
		Sound.keep(&"chuff", _outside(-17.0, -27.0))


func _outside(out: float, inside: float) -> float:
	return lerpf(out, inside, _inside)
