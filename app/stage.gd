class_name Stage
extends Node3D
## Bühne für alle Ansichten: Kamera vom Dachboden bis in den Waggon, der Heizer
## und seine Plätze. Herumlaufen und Zoomen sind reine Darstellung und ändern im
## Spiel nichts, darum laufen sie nicht als Befehl durch die Simulation.

signal stirred(place: Vector3, back: bool)  ## etwas Großes ist passiert, alle schauen hin
signal ordered(place: Vector3)  ## ein Gast steht vor der Theke und will etwas trinken

const WALK_SPEED := 4.8
const RUN_SPEED := 7.2
const WALK_X := 9.95
const DOOR_X := 10.45  ## Durchgang zwischen den Waggons
const DOOR_Z := 0.95
const WALK_Z := Vector2(0.35, 1.65)
const WAGON_FROM := Vector3(0, 11.2, 17.6)
const WAGON_AT := Vector3(0, 0.9, 0.1)
const FRONT_EDGE := Vector2(3.1, 2.4)  ## Vorderkante des offenen Waggons: z und Höhe
const NEAR := 0.1
const FOLLOW_DISTANCE := 17.5
const ZOOM_STEP := 0.25

var hud: Hud
## Innenräume beider Waggons, kommen von der Zug-Ansicht.
var interior: Node3D
var back_interior: Node3D
var has_back := false  ## zweiter Waggon hängt am Zug
var locomotive: Node3D
var room_from := Vector3(0, 8, 14)
var room_at := Vector3.ZERO
var follow_from := Vector3(0, 8, 14)  ## aus dieser Richtung begleitet die Kamera den Zug im kleinen Fenster
var stations: Array[Station] = []
var guest_spots: Array[GuestSpot] = []  ## Sitz- und Stehplätze abseits der Spieltische, trägt ein, wer die Möbel stellt
var active: Station
var scripted := false  ## die Geschichte führt Regie, Eingaben ruhen
var small := false
var zoom_goal := 1.0  ## 0 = ganzer Dachboden, 1 = im Waggon
var key_turn := 0.0  ## so hält der Aufzieher den Schlüssel, Bogenmaß
var key_grip := 0.0  ## und so fest: 0 = gar nicht
var wear := 1.0  ## 1 = Bruchbude, 0 = Luxuszug, kommt von der Zug-Ansicht
var openness := 0.0  ## 0 = Waggon zu, 1 = Dach und Vorderwand weg
var back_openness := 0.0  ## dasselbe für den zweiten

var _zoom := 0.0
var _focus := 0.0
var _focus_from := WAGON_FROM
var _focus_at := WAGON_AT
var _shot := 0.0
var _shot_seconds := 0.0
var _shot_from: Vector3
var _shot_of: Node3D
var _camera := Camera3D.new()
var stoker: Figure  ## der Spieler
var _position := Vector2(1.6, 1.1)
var _target := Vector2(1.6, 1.1)
var _goal_station: Station
var _in_back := false
var _target_in_back := false
var _between := 0.0  ## Kamera: 0 = erster Waggon, 1 = zweiter
var _pace := 0.0
var _key_free := false  ## erst wieder loslassen, sonst löst das letzte „Weiter“ gleich etwas aus


func _init(new_hud: Hud) -> void:
	hud = new_hud
	add_child(_camera)
	_camera.fov = 34.0
	_camera.near = NEAR
	_camera.far = 130.0


## Nach dem Aufbau aller Ansichten.
func start() -> void:
	stoker = Figure.new(&"stoker")
	stoker.position = Vector3(_position.x, 0, _position.y)
	stoker.loiters = true
	interior.add_child(stoker)
	stoker.settle()
	for station in stations:
		hud.add_station(station, walk_to.bind(station))
	refresh(0.0)


func walk_to(station: Station) -> void:
	_goal_station = station
	_target = station.stand
	_target_in_back = station.back
	zoom_goal = 1.0


## Schaut der Lok oder einem anderen Fahrzeug von einem festen Ort im Raum aus nach, danach
## geht es zurück.
func play_shot(from: Vector3, seconds: float, of := locomotive) -> void:
	_shot_from = from
	_shot_of = of
	_shot_seconds = seconds


func is_inside() -> bool:
	return not small and _shot_seconds <= 0.0 and zoom_goal > 0.5


func set_small(value: bool) -> void:
	small = value
	Patina.set_relief(0.0 if small else 1.0)
	_shot_seconds = 0.0
	_shot = 0.0
	_zoom = 0.0 if small else zoom_goal


func refresh(delta: float) -> void:
	_walk(delta)
	_zoom = _approach(_zoom, 0.0 if small else zoom_goal, delta * 3.5)
	_shot_seconds = maxf(0.0, _shot_seconds - delta)
	_shot = _approach(_shot, 1.0 if _shot_seconds > 0.0 else 0.0, delta * 3.0)
	var focused := active != null and is_inside()
	if focused:
		var ease_in := 1.0 if _focus <= 0.0 else 1.0 - exp(-4.0 * delta)
		_focus_from = _focus_from.lerp(active.camera_from, ease_in)
		_focus_at = _focus_at.lerp(active.camera_at, ease_in)
	_focus = _approach(_focus, 1.0 if focused else 0.0, delta * 4.0)
	var blend := smoothstep(0.0, 1.0, _zoom)
	_between = _approach(_between, float(_in_back), delta * 4.5)
	var open := smoothstep(0.45, 0.85, _zoom) * (1.0 - smoothstep(0.1, 0.5, _shot))
	openness = open * (1.0 - smoothstep(0.5, 0.95, _between))
	back_openness = open * smoothstep(0.05, 0.5, _between)
	var wagon := interior.global_transform
	if _between > 0.0:
		wagon = wagon.interpolate_with(back_interior.global_transform, smoothstep(0.0, 1.0, _between))
	var near := smoothstep(0.0, 1.0, _focus)
	var from := room_from.lerp(wagon * WAGON_FROM.lerp(_focus_from, near), blend)
	var at := room_at.lerp(wagon * WAGON_AT.lerp(_focus_at, near), blend)
	if small:
		at = interior.global_position + Vector3(0, 0.9, 0)
		from = at + (follow_from - at).normalized() * FOLLOW_DISTANCE
	var shot := smoothstep(0.0, 1.0, _shot)
	var seen := (_shot_of if _shot_of else locomotive).global_position
	_camera.look_at_from_position(from.lerp(_shot_from, shot), at.lerp(seen + Vector3(-0.8, 1.35, 0), shot))
	_cut_away(wagon, WAGON_AT.lerp(_focus_at, near).x, maxf(openness, back_openness))
	hud.show_station(active if is_inside() and _zoom > 0.6 and not scripted else null)
	hud.set_wayfinder_visible(is_inside() and not scripted)
	var down := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
	_key_free = not scripted and (_key_free or not down)
	if active and is_inside() and down and _key_free:
		active.primary.call()


## Bei offenem Waggon fällt alles weg, was zwischen Kamera und Waggon steht. Der Zug fährt
## dicht an Möbeln vorbei, und die Kamera steckt dann mittendrin.
func _cut_away(wagon: Transform3D, x: float, open: float) -> void:
	var ahead := -_camera.global_basis.z
	var depth := INF
	for y: float in [0.0, FRONT_EDGE.y]:
		depth = minf(depth, (wagon * Vector3(x, y, FRONT_EDGE.x) - _camera.global_position).dot(ahead))
	_camera.near = maxf(NEAR, depth * open)


static func _approach(value: float, goal: float, amount: float) -> float:
	var next := lerpf(value, goal, 1.0 - exp(-amount))
	return goal if absf(next - goal) < 0.002 else next


func _walk(delta: float) -> void:
	var keys := Vector2.ZERO
	if is_inside() and not scripted:
		keys.x = _axis(KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT)
		keys.y = _axis(KEY_W, KEY_UP, KEY_S, KEY_DOWN)
	if keys != Vector2.ZERO:
		_goal_station = null
		_target = _position + keys.normalized() * WALK_SPEED * delta * 2.0
		# Am Ende des Waggons geht es durch die Tür in den nächsten.
		_target_in_back = _in_back
		if _in_back and _target.x > WALK_X:
			_target_in_back = false
		elif has_back and not _in_back and _target.x < -WALK_X:
			_target_in_back = true
		_target = _clamp(_target)
	var goal := _target
	if _in_back != _target_in_back:
		goal = Vector2(DOOR_X if _in_back else -DOOR_X, DOOR_Z)
		if _position.distance_to(goal) < 0.05:
			_change_wagon()
			goal = _target
	var way := goal - _position
	# Zügig los, am Ziel kurz abbremsen. Weite Wege rennt er.
	var top := RUN_SPEED if _in_back != _target_in_back or way.length() > 9.0 else WALK_SPEED
	_pace = move_toward(_pace, minf(top, 0.6 + 7.0 * way.length()), delta * 14.0)
	if way.length() > 0.01:
		_position = _position.move_toward(goal, _pace * delta)
		stoker.heading = rad_to_deg(atan2(way.x, way.y))
	else:
		_pace = 0.0
		if active and active == _goal_station:
			stoker.heading = active.facing
	active = null
	for station in stations:
		hud.set_station_open(station, station.open)
		if station.open and station.back == _in_back and station.contains(_position.x) and (_goal_station == null or _goal_station == station):
			# Der Platz mit dem engeren Bereich gewinnt.
			if active == null or station.width() < active.width():
				active = station
	if maxf(openness, back_openness) <= 0.0:
		return
	stoker.position = Vector3(_position.x, 0, _position.y)
	stoker.advance(delta)


## Wie der Heizer einen Gewinn (bis 1) oder Verlust (bis -1) aufnimmt. Bei großen Gewinnen
## schaut der ganze Waggon hin.
func react(strength: float, place: Vector3) -> void:
	if maxf(openness, back_openness) <= 0.0:
		return
	stoker.react(strength)
	if strength >= 0.8:
		stirred.emit(place, _in_back)


func _change_wagon() -> void:
	_in_back = not _in_back
	_position.x = -_position.x
	stoker.reparent(back_interior if _in_back else interior, false)


static func _axis(minus: Key, minus_too: Key, plus: Key, plus_too: Key) -> float:
	var positive := Input.is_physical_key_pressed(plus) or Input.is_physical_key_pressed(plus_too)
	var negative := Input.is_physical_key_pressed(minus) or Input.is_physical_key_pressed(minus_too)
	return float(positive) - float(negative)


static func _clamp(point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, -WALK_X, WALK_X), clampf(point.y, WALK_Z.x, WALK_Z.y))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and is_inside() and not small and not scripted:
		var called := hud.station_at(10 if event.physical_keycode == KEY_0 else event.physical_keycode - KEY_0)
		if called:
			walk_to(called)
	if small or scripted or not event is InputEventMouseButton or not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			zoom_goal = minf(1.0, zoom_goal + ZOOM_STEP)
		MOUSE_BUTTON_WHEEL_DOWN:
			zoom_goal = maxf(0.0, zoom_goal - ZOOM_STEP)
		MOUSE_BUTTON_LEFT:
			if is_inside():
				_click(event.position)
			else:
				zoom_goal = 1.0


## Klick auf den Boden des Waggons, auch hinter Möbeln.
func _click(at: Vector2) -> void:
	var to_wagon := (back_interior if _in_back else interior).global_transform.affine_inverse()
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(to_wagon * _camera.project_ray_origin(at), to_wagon.basis * _camera.project_ray_normal(at))
	if hit == null:
		return
	var meant: Station
	for station in stations:
		if station.open and station.back == _in_back and station.contains(hit.x) and (meant == null or station.width() < meant.width()):
			meant = station
	if meant != null:
		walk_to(meant)
		return
	_goal_station = null
	_target = _clamp(Vector2(hit.x, hit.z))
	_target_in_back = _in_back
