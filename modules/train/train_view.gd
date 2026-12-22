extends ModuleView
## Gleis, Lok und Waggons. In Fahrzeugkoordinaten zeigt -Z nach vorn.

const RAIL_TOP := 0.2
const GAUGE := 0.84
const WHEEL_RADIUS := 0.2
const LOCOMOTIVE_SCALE := 1.2
const COUPLER_OVERHANGS: Array[float] = [0.76, 0.78, 0.78]  ## vom Drehpunkt bis zum Kupplungshaken
const COUPLER_HEIGHT := 0.3
const SLEEPER_SPACING := 0.62
const INTERIOR_SCALE := 0.28
const WAGON_FLOOR := 0.47
const WAGON_LENGTH := 4.2
const WAGON_WIDTH := 1.26
const WALL_TOP := 1.66
const WINDUP_TURNS := 4.0

## Ab diesem Ausbau (0 bis 1) sieht der Zug hergerichtet aus, dann wie ein Luxuszug.
const TIERS: Array[float] = [0.0, 0.35, 0.85]
const TIER_NEWS: Array[Array] = [
	["", ""],
	["Es wird was!", "Die Bretter sind ab, die Fenster sind dicht. Aus der Bruchbude wird ein Zug."],
	["Luxuszug!", "Kronleuchter, roter Läufer, Lichterkette. Das hat dir keiner zugetraut."],
]
const SIGNS: Array[String] = ["CASINO", "ROULETTE"]
const DEAD_LETTERS: Array[Array] = [[1, 4], [4], []]
const SHELLS: Array[Patina.Use] = [Patina.Use.SHELL, Patina.Use.SHELL_BACK]

const IRON := Color(0.33, 0.3, 0.28)
const WINE := Color(0.6, 0.2, 0.15)
const RUSTY := Color(0.55, 0.38, 0.27)
const GREEN := Color(0.27, 0.38, 0.31)
const PLANK := Color(0.34, 0.24, 0.17)
const LIT := Color(0.95, 0.5, 0.2)

const Finish := TinMesh.Finish

var _sim: TrainSim
var _upgrades: UpgradeSim
var _bodies: Array[Node3D] = []
var _bogies: Array[Node3D] = []
var _axles: Array[Node3D] = []
var _key: Node3D
var _trip: TripSim
var _shells: Array[Node3D] = []  ## je Waggon Vorderwand, Dach und Schild; verschwinden beim Hineinzoomen
var _interiors: Array[Node3D] = []
var _letters: Array[Array] = []  ## je Waggon
var _tier_parts: Array[Dictionary] = []  ## {"node", "from", "to"}: sichtbar von Stufe bis Stufe
var _tier := -1
var _wear := -1.0
var _openness: Array[float] = [-1.0, -1.0]
var _plume: CPUParticles3D
var _hazes: Array[Haze] = []
var _drawbars: Array[Node3D] = []
var _has_back := false
var _clock := 0.0


func setup(sim: SimModule) -> void:
	_sim = sim
	_trip = simulation.get_module(&"trip")
	_upgrades = simulation.get_module(&"upgrades")
	_build_track()
	_bodies = [_build_locomotive(TrainSim.WHEELBASES[0]), _build_wagon(0), _build_wagon(1)]
	stage.locomotive = _bodies[0]
	stage.interior = _interiors[0]
	stage.back_interior = _interiors[1]
	for i in 2:
		_drawbars.append(TinMesh.new().box(Vector3(0.09, 0.05, 1.0), IRON, Vector3(0, 0, -0.5)).build(self, Vector3.ZERO, 0.0, Patina.Use.TRAIN))
	_couple(_upgrades.levels.get(&"wagon", 0) > 0)
	refresh(0.0)


func refresh(delta: float) -> void:
	_clock += delta
	_age(delta)
	var bought: bool = _upgrades.levels.get(&"wagon", 0) > 0
	if bought != _has_back:
		_couple(bought)
		stage.hud.announce("Ein zweiter Waggon!", "Darin steht ein altes Kurvenroulette, dazu ein neuer Stellplatz.")
		stage.play_shot(Vector3(-9.2, 3.0, 10.4), 5.0, _bodies[TrainSim.ROULETTE_WAGON])
	var vehicles := _sim.vehicles
	for i in _bodies.size():
		var pose := vehicles[i]
		var front := _on_rail(pose.front)
		var rear := _on_rail(pose.rear)
		_bodies[i].transform = Transform3D(Basis.looking_at(front - rear), (front + rear) / 2.0)
		if i > 0:
			_bogies[2 * i - 2].transform = _bogie_transform(pose.front, pose.front_direction)
			_bogies[2 * i - 1].transform = _bogie_transform(pose.rear, pose.rear_direction)

	var roll := -fposmod(_sim.distance / WHEEL_RADIUS, TAU)
	for i in _axles.size():
		_axles[i].rotation.x = roll if i >= 2 else roll / LOCOMOTIVE_SCALE
	_key.visible = _trip.unlocked
	var elapsed := (simulation.now_usec - _trip.phase_start_usec) / 1e6 if _trip.phase == TripSim.Phase.DRIVING and _trip.stop_index == 0 else INF
	var windup := ease(clampf(elapsed / TrainSim.BOARDING_SECONDS, 0.0, 1.0), -1.8) * WINDUP_TURNS * TAU
	_key.rotation.y = windup - _sim.key_angle
	# Im Waggon sieht man die Lok nicht, also raucht sie dort auch nicht.
	_plume.emitting = maxf(stage.openness, stage.back_openness) < 1.0
	_plume.visible = _plume.emitting
	_plume.speed_scale = 1.0 if _trip.phase == TripSim.Phase.DRIVING else 0.45
	_open(0, stage.openness)
	_open(1, stage.back_openness)
	for i in 2:
		if _openness[i] > 0.0:
			_hazes[i].advance(delta)
		var hook := _coupler(i, 1.0)
		var eye := _coupler(i + 1, -1.0)
		_drawbars[i].transform = Transform3D(Basis.looking_at(eye - hook).scaled_local(Vector3(1, 1, hook.distance_to(eye))), hook)


func _couple(back: bool) -> void:
	_has_back = back
	stage.has_back = back
	for node: Node3D in [_bodies[2], _bogies[2], _bogies[3], _drawbars[1]]:
		node.visible = back


## Jede Verbesserung nimmt dem Zug ein Stück Rost und Qualm. Ganze Stufen tauschen Teile aus.
func _age(delta: float) -> void:
	var progress := _upgrades.progress()
	var goal := lerpf(1.0, 0.04, progress)
	if goal != _wear:
		_wear = goal if _wear < 0.0 else move_toward(_wear, goal, delta * 0.05)
		stage.wear = _wear
		Patina.set_wear(_wear)
		for haze in _hazes:
			haze.set_density(lerpf(0.12, 0.8, _wear))
	var tier := 0
	for i in TIERS.size():
		if progress >= TIERS[i]:
			tier = i
	if tier == _tier:
		return
	if _tier >= 0:
		stage.hud.announce(TIER_NEWS[tier][0], TIER_NEWS[tier][1])
	_tier = tier
	for part in _tier_parts:
		(part["node"] as Node3D).visible = tier >= part["from"] and tier <= part["to"]
	for wagon in _letters.size():
		for i: int in _letters[wagon].size():
			_letters[wagon][i].modulate = Color(0.2, 0.1, 0.08) if i % SIGNS[wagon].length() in DEAD_LETTERS[tier] else Color(1.0, 0.3, 0.16)


func _on_rail(point: Vector2) -> Vector3:
	return Vector3(point.x, RAIL_TOP, point.y)


func _bogie_transform(point: Vector2, direction: Vector2) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(direction.x, 0, direction.y)), _on_rail(point))


## Kupplungspunkt am Fahrzeug; end = 1 hinten, -1 vorn.
func _coupler(index: int, end: float) -> Vector3:
	return _bodies[index].transform * Vector3(0, COUPLER_HEIGHT, end * (TrainSim.WHEELBASES[index] / 2.0 + COUPLER_OVERHANGS[index]))


## Schienen und Schwellen in einem Stück. Sie gehören zum Haus und bleiben rostig.
func _build_track() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var track := TinMesh.new()
	var steps := 96
	var length := TrackPath.LENGTH / steps
	for i in steps:
		var s := (i + 0.5) * length
		var direction := TrackPath.direction_at(s)
		var turn := Vector3(0, rad_to_deg(atan2(direction.x, direction.y)), 0)
		for side: float in [-GAUGE / 2.0, GAUGE / 2.0]:
			var at := _on_rail(TrackPath.point_at(s)) + Vector3(-direction.y, 0, direction.x) * side
			track.box(Vector3(0.07, 0.03, length + 0.05), Color(0.5, 0.42, 0.36), at + Vector3.DOWN * 0.015, turn, Finish.METAL)
			track.box(Vector3(0.03, 0.11, length + 0.03), Color(0.36, 0.25, 0.19), at + Vector3.DOWN * 0.08, turn)
	var sleepers := roundi(TrackPath.LENGTH / SLEEPER_SPACING)
	for i in sleepers:
		var s := TrackPath.LENGTH * i / sleepers
		var direction := TrackPath.direction_at(s)
		var at := TrackPath.point_at(s)
		track.box(Vector3(1.35 + random.randf_range(-0.08, 0.08), 0.07, 0.2), PLANK.darkened(random.randf_range(0.1, 0.45)), Vector3(at.x, 0.035, at.y),
			Vector3(0, rad_to_deg(atan2(direction.x, direction.y)) + random.randf_range(-3, 3), 0), Finish.WOOD)
	track.build(self, Vector3.ZERO, 0.0, Patina.Use.HOUSE)


## Gebaut in halber Handgröße, dann um LOCOMOTIVE_SCALE vergrößert.
func _build_locomotive(wheelbase: float) -> Node3D:
	var frame := Node3D.new()
	add_child(frame)
	var body := Node3D.new()
	body.scale = Vector3.ONE * LOCOMOTIVE_SCALE
	frame.add_child(body)
	var brass := Figures.BRASS
	var tin := TinMesh.new()
	tin.box(Vector3(0.95, 0.14, 2.45), IRON, Vector3(0, 0.32, 0))
	tin.box(Vector3(0.99, 0.03, 2.49), RUSTY, Vector3(0, 0.395, 0))
	tin.box(Vector3(1.0, 0.18, 0.08), WINE, Vector3(0, 0.3, -1.25), Vector3(0, 0, 1.5))
	for x: float in [-0.32, 0.32]:
		tin.cylinder(0.09, 0.09, 0.1, IRON, Vector3(x, 0.3, -1.33), Vector3(90, 0, 0), Finish.METAL)
	for i in 7:  # Schienenräumer
		tin.box(Vector3(0.035, 0.3, 0.03), IRON, Vector3((i - 3) * 0.14, 0.13, -1.36 + absf(i - 3) * 0.035), Vector3(-32, 0, 0))

	# Kessel: geflickt, mit Reifen und Nieten
	tin.tube([[Vector3(0, 0.8, -1.14), 0.395, 0.395], [Vector3(0, 0.8, -0.8), 0.4, 0.4], [Vector3(0, 0.8, -0.2), 0.405, 0.4], [Vector3(0, 0.8, 0.42), 0.4, 0.4]], IRON, Finish.LACQUER, 0.0, 0.03, Vector3.ZERO, Vector3.ZERO, 28)
	for z: float in [-1.06, -0.6, -0.14, 0.32]:
		tin.cylinder(0.418, 0.418, 0.035, RUSTY, Vector3(0, 0.8, z), Vector3(90, 0, 0), Finish.LACQUER, 28)
		for i in 14:
			var angle := TAU * i / 14.0
			tin.box(Vector3.ONE * 0.025, brass, Vector3(cos(angle) * 0.42, 0.8 + sin(angle) * 0.42, z), Vector3(0, 0, rad_to_deg(angle)), Finish.METAL)
	tin.cylinder(0.36, 0.36, 0.06, IRON.darkened(0.3), Vector3(0, 0.8, -1.15), Vector3(90, 0, 0), Finish.LACQUER, 24)
	tin.cylinder(0.3, 0.3, 0.05, RUSTY, Vector3(0, 0.8, -1.175), Vector3(90, 0, 0), Finish.LACQUER, 24)
	tin.box(Vector3(0.5, 0.04, 0.03), IRON, Vector3(0, 0.72, -1.21), Vector3(0, 0, -8))
	tin.cylinder(0.12, 0.14, 0.14, brass, Vector3(0, 1.02, -1.2), Vector3(90, 0, 0), Finish.METAL)
	tin.cylinder(0.1, 0.1, 0.02, Color(1.0, 0.78, 0.45), Vector3(0, 1.02, -1.275), Vector3(90, 0, 0), Finish.GLOW)
	for side: float in [-1.0, 1.0]:
		tin.cylinder(0.022, 0.022, 1.7, brass, Vector3(side * 0.44, 0.98, -0.3), Vector3(90, 0, 0), Finish.METAL, 8)
		tin.cylinder(0.03, 0.03, 0.9, RUSTY, Vector3(side * 0.42, 0.58, -0.1), Vector3(90, 0, 0), Finish.LACQUER, 8)
		tin.box(Vector3(0.18, 0.2, 0.42), IRON, Vector3(side * 0.42, 0.42, -0.85))
	tin.box(Vector3(0.02, 0.26, 0.3), GREEN, Vector3(0.405, 0.85, -0.36), Vector3(5, 0, 0))  # Flicken
	tin.cylinder(0.1, 0.13, 0.42, IRON, Vector3(0, 1.33, -0.85), Vector3(0, 0, 2))
	tin.cylinder(0.12, 0.16, 0.1, RUSTY, Vector3(-0.01, 1.56, -0.85), Vector3(0, 0, 2))
	tin.cylinder(0.13, 0.13, 0.2, RUSTY, Vector3(0, 1.22, -0.38))
	tin.sphere(0.13, brass, Vector3(0, 1.32, -0.38), Vector3(1, 0.7, 1), Vector3.ZERO, Finish.METAL)

	# Führerhaus aus zusammengesuchten Blechen
	tin.box(Vector3(0.92, 0.55, 0.75), GREEN, Vector3(0, 0.68, 0.75))
	tin.box(Vector3(0.9, 0.4, 0.73), LIT, Vector3(0, 1.13, 0.75), Vector3.ZERO, Finish.GLOW)
	for x: float in [-0.44, 0.44]:
		for z: float in [0.4, 0.75, 1.1]:
			tin.box(Vector3(0.07, 0.45, 0.09), GREEN, Vector3(x, 1.14, z))
	for side: float in [-1.0, 1.0]:
		tin.box(Vector3(0.02, 0.24, 0.3), WINE, Vector3(side * 0.465, 0.66, 0.86), Vector3(4, 0, 0))
	tin.box(Vector3(0.94, 0.04, 0.77), RUSTY, Vector3(0, 0.945, 0.75))
	tin.box(Vector3(1.06, 0.06, 0.96), IRON, Vector3(0, 1.38, 0.75), Vector3(0, 0, -1.5))
	tin.build(body, Vector3.ZERO, 0.0, Patina.Use.TRAIN)
	_key = Figures.key().build(body, Vector3(0, 1.16, 0.08), 0.0, Patina.Use.TRAIN)
	_plume = Haze.plume(30, 5.5, 2.1, Color(0.4, 0.35, 0.31, 1.0))
	_plume.position = Vector3(0, 1.66, -0.85)
	body.add_child(_plume)

	for z: float in [-wheelbase / 2.0, wheelbase / 2.0]:
		_add_axle(body, Vector3(0, WHEEL_RADIUS, z / LOCOMOTIVE_SCALE), WINE, GAUGE / LOCOMOTIVE_SCALE)
	return frame


## Hohler Waggon. Dach und Vorderwand (rechts in Fahrtrichtung) verschwinden beim Hineinzoomen.
func _build_wagon(index: int) -> Node3D:
	var body := Node3D.new()
	add_child(body)
	var shell := Node3D.new()
	body.add_child(shell)
	_shells.append(shell)
	var use := SHELLS[index]
	var paint := WINE if index == 0 else GREEN
	var fixed := TinMesh.new()
	var front := TinMesh.new()
	var boards := TinMesh.new()
	fixed.box(Vector3(WAGON_WIDTH, 0.1, WAGON_LENGTH + 0.1), IRON, Vector3(0, WAGON_FLOOR - 0.05, 0))
	for side: float in [-1.0, 1.0]:
		_build_side(front if side > 0.0 else fixed, boards, side, index)
	for end: float in [-1.0, 1.0]:
		fixed.box(Vector3(WAGON_WIDTH - 0.06, WALL_TOP - WAGON_FLOOR, 0.03), paint.darkened(0.3), Vector3(0, (WALL_TOP + WAGON_FLOOR) / 2.0, end * (WAGON_LENGTH / 2.0 - 0.015)))
		fixed.box(Vector3(WAGON_WIDTH - 0.04, 0.03, 0.02), RUSTY, Vector3(0, 0.995, end * (WAGON_LENGTH / 2.0 + 0.005)))
	fixed.build(body, Vector3.ZERO, 0.0, Patina.Use.TRAIN)

	# Dach: flache Tonne aus Blechen, Ofenrohr, Flicken
	var end := WAGON_LENGTH / 2.0 + 0.08
	var span := WAGON_WIDTH / 2.0 + 0.04
	front.tube([[Vector3(0, WALL_TOP, -end), 0.01, 0.01], [Vector3(0, WALL_TOP, -end), span, 0.22], [Vector3(0, WALL_TOP, end), span, 0.22], [Vector3(0, WALL_TOP, end), 0.01, 0.01]],
		IRON, Finish.LACQUER, 0.0, 0.0, Vector3.ZERO, Vector3.ZERO, 28)
	for i in 6:
		front.box(Vector3(0.62, 0.012, 0.03), RUSTY, Vector3(0, WALL_TOP + 0.215, (i - 2.5) * 0.72))
	front.box(Vector3(0.42, 0.015, 0.5), GREEN, Vector3(0.16, WALL_TOP + 0.212, -1.2), Vector3(0, 12, -6))
	front.box(Vector3(0.36, 0.015, 0.4), WINE, Vector3(0.22, WALL_TOP + 0.2, 0.9), Vector3(0, -20, -10))
	front.cylinder(0.055, 0.055, 0.4, IRON, Vector3(-0.2, WALL_TOP + 0.36, -1.45), Vector3(4, 0, 3))
	front.cylinder(0.1, 0.03, 0.06, RUSTY, Vector3(-0.2, WALL_TOP + 0.58, -1.46))
	# Gerüst für das Schild
	for z: float in [-1.0, 0.0, 1.0]:
		front.box(Vector3(0.02, 0.62, 0.02), IRON, Vector3(0.12, WALL_TOP + 0.42, z * 1.06))
	for y: float in [0.2, 0.7]:
		front.box(Vector3(0.02, 0.02, 2.4), RUSTY, Vector3(0.12, WALL_TOP + y, 0), Vector3(0.6, 0, 0))
	front.build(shell, Vector3.ZERO, 0.0, use)
	_add_part(boards.build(shell, Vector3.ZERO, 0.0, use), 0, 0)
	_build_sign(index)
	var chain := TinMesh.new()
	for side: float in [-1.0, 1.0]:
		for i in 34:
			chain.sphere(0.02, Color(1.0, 0.7, 0.35), Vector3(side * (WAGON_WIDTH / 2.0 + 0.045), WALL_TOP - 0.02 - 0.05 * absf(sin(i * PI / 6.0)), (i - 16.5) * WAGON_LENGTH / 34.0), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 6)
	_add_part(chain.build(shell, Vector3.ZERO, 0.0, use), 2, 2)

	_interiors.append(_build_interior(body, index))
	for i in 2:
		var bogie := Node3D.new()
		add_child(bogie)
		_bogies.append(bogie)
		TinMesh.new() \
			.box(Vector3(0.6, 0.12, 0.8), IRON, Vector3(0, 0.27, 0)) \
			.box(Vector3(0.06, 0.1, 0.9), RUSTY, Vector3(-0.52, 0.22, 0)) \
			.box(Vector3(0.06, 0.1, 0.9), RUSTY, Vector3(0.52, 0.22, 0)) \
			.build(bogie, Vector3.ZERO, 0.0, Patina.Use.TRAIN)
		for z: float in [-0.28, 0.28]:
			_add_axle(bogie, Vector3(0, WHEEL_RADIUS, z), IRON, GAUGE)
	return body


## Seitenwand aus einzelnen Blechen, nicht zwei gleich. Zwei Fenster sind anfangs vernagelt.
func _build_side(tin: TinMesh, boards: TinMesh, side: float, index: int) -> void:
	var paint := WINE if index == 0 else GREEN
	var patch := GREEN if index == 0 else WINE
	var random := RandomNumberGenerator.new()
	random.seed = 11 + index
	var x := side * (WAGON_WIDTH / 2.0 - 0.03)
	var plates := 12
	var wide := WAGON_LENGTH / plates
	for i in plates:
		var z := (i - (plates - 1) / 2.0) * wide
		var color: Color = [paint, paint, paint.darkened(0.15), RUSTY, paint, patch, paint.darkened(0.08)][(i * (5 - 2 * index)) % 7]
		tin.box(Vector3(0.03, 0.46, wide - 0.008), color, Vector3(x, 0.74, z), Vector3(random.randf_range(-0.8, 0.8), 0, random.randf_range(-1.0, 1.0)))
		tin.box(Vector3(0.03, 0.2, wide - 0.008), color.darkened(0.12), Vector3(x, WALL_TOP - 0.1, z))
		for k in 4:
			tin.box(Vector3.ONE * 0.018, Figures.BRASS, Vector3(x + side * 0.016, 0.57 + k * 0.115, z - wide / 2.0), Vector3.ZERO, Finish.METAL)
	for y: float in [0.51, 0.985, WALL_TOP - 0.2]:
		tin.box(Vector3(0.05, 0.028, WAGON_LENGTH + 0.03), RUSTY, Vector3(x, y, 0))
	var windows := 7
	var gap := WAGON_LENGTH / windows
	for i in windows + 1:
		tin.box(Vector3(0.034, 0.47, 0.15), paint.darkened(0.2), Vector3(x, 1.22, (i - windows / 2.0) * gap))
	for i in windows:
		var z := (i - (windows - 1) / 2.0) * gap
		var nailed := i in ([1, 5] if index == 0 else [2, 3])
		tin.box(Vector3(0.012, 0.44, gap - 0.1), LIT.darkened([0.1, 0.55, 0.3, 0.0, 0.45, 0.5, 0.15][i]), Vector3(x, 1.22, z), Vector3.ZERO, Finish.GLOW)
		tin.box(Vector3(0.026, 0.018, gap - 0.1), IRON, Vector3(x, 1.29, z))
		for k: float in [-0.12, 0.12]:
			tin.box(Vector3(0.026, 0.44, 0.016), IRON, Vector3(x, 1.22, z + k))
		if nailed:
			for k in 4:
				boards.box(Vector3(0.022, 0.095, gap + 0.02), PLANK.lightened(0.05 * k), Vector3(x + side * 0.03, 1.05 + k * 0.115, z), Vector3([6, -4, 2, -7][k], 0, 0), Finish.WOOD)
	boards.box(Vector3(0.02, 0.3, 0.42), patch.lightened(0.1), Vector3(x + side * 0.03, 0.74, side * 0.5), Vector3(8, 0, 0))


## Leuchtbuchstaben auf dem Dach. Anfangs sind zwei davon tot.
func _build_sign(index: int) -> void:
	var text := SIGNS[index]
	var gap := minf(0.37, 2.3 / text.length())
	var letters: Array[Label3D] = []
	for side: float in [1.0, -1.0]:
		for i in text.length():
			var letter := Label3D.new()
			letter.text = text[i]
			letter.font = Hud.FONT
			letter.font_size = 128
			letter.pixel_size = 0.0034 * gap / 0.37
			letter.outline_size = 0
			letter.double_sided = false
			letter.position = Vector3(0.12 + side * 0.02, WALL_TOP + 0.46, side * (text.length() / 2.0 - 0.5 - i) * gap)
			letter.rotation_degrees = Vector3(0, 90.0 * side, -9.0 if i == 4 else 0.0)
			_shells[index].add_child(letter)
			letters.append(letter)
	_letters.append(letters)


func _add_part(node: Node3D, from: int, to: int) -> void:
	_tier_parts.append({"node": node, "from": from, "to": to})


## Im Innenraum zeigt +X zur Lok und +Z zur offenen Seite, Maße in Figurengröße.
func _build_interior(body: Node3D, index: int) -> Node3D:
	var interior := Node3D.new()
	interior.position.y = WAGON_FLOOR
	interior.rotation_degrees.y = 90.0
	interior.scale = Vector3.ONE * INTERIOR_SCALE
	body.add_child(interior)
	var half := WAGON_LENGTH / 2.0 / INTERIOR_SCALE - 0.12
	var back := -WAGON_WIDTH / 2.0 / INTERIOR_SCALE + 0.2
	var random := RandomNumberGenerator.new()
	random.seed = 5 + index
	var room := TinMesh.new()
	var nailed := TinMesh.new()
	# Dielen
	for row in 14:
		var z := back + (row + 0.5) * -back * 2.0 / 14.0
		var from := -half
		while from < half:
			var to := minf(half, from + random.randf_range(2.2, 4.6))
			room.box(Vector3(to - from - 0.02, 0.05, -back * 2.0 / 14.0 - 0.015), Color(0.35, 0.22, 0.15).darkened(random.randf_range(0.0, 0.4)), Vector3((from + to) / 2.0, 0.0, z), Vector3.ZERO, Finish.WOOD)
			from = to
	# Rückwand: unten Blech in altem Grün, oben Rost, dazwischen Fenster in die Nacht
	var wall := Color(0.4, 0.29, 0.22)
	var top := 3.62
	room.box(Vector3(half * 2.0, 1.05, 0.08), GREEN if index == 0 else WINE.darkened(0.25), Vector3(0, 0.525, back))
	room.box(Vector3(half * 2.0, top - 2.2, 0.08), wall, Vector3(0, (top + 2.2) / 2.0, back))
	room.box(Vector3(half * 2.0, 0.07, 0.14), Figures.BRASS, Vector3(0, 1.07, back + 0.03), Vector3.ZERO, Finish.METAL)
	room.box(Vector3(half * 2.0, 0.09, 0.2), RUSTY, Vector3(0, top, back + 0.02))
	var windows := 9
	var gap := half * 2.0 / windows
	for i in windows + 1:
		room.box(Vector3(0.45, 1.2, 0.08), wall, Vector3((i - windows / 2.0) * gap, 1.65, back))
		room.box(Vector3(0.09, top, 0.12), IRON, Vector3(clampf((i - windows / 2.0) * gap, -half + 0.05, half - 0.05), top / 2.0, back + 0.03))
		for k in 5:
			room.sphere(0.028, Figures.BRASS, Vector3(clampf((i - windows / 2.0) * gap, -half + 0.05, half - 0.05), 0.2 + k * 0.62, back + 0.1), Vector3.ONE, Vector3.ZERO, Finish.METAL, 6)
	for i in windows:
		var x := (i - (windows - 1) / 2.0) * gap
		room.box(Vector3(gap - 0.4, 1.2, 0.02), Color(0.035, 0.055, 0.085), Vector3(x, 1.65, back - 0.01), Vector3.ZERO, Finish.GLOW)
		room.box(Vector3(0.05, 1.2, 0.06), IRON, Vector3(x, 1.65, back + 0.02))
		room.box(Vector3(gap - 0.4, 0.05, 0.06), IRON, Vector3(x, 1.85, back + 0.02))
		if i % 3 != 0:
			for k in 4:
				nailed.box(Vector3(gap - 0.1, 0.24, 0.05), PLANK.lightened(random.randf_range(0.0, 0.2)), Vector3(x, 1.26 + k * 0.27, back + 0.09), Vector3(0, 0, [5, -4, 2, -6][(k + i) % 4]), Finish.WOOD)
	# Rohre unter der Decke
	room.cylinder(0.06, 0.06, half * 2.0, Color(0.55, 0.33, 0.2), Vector3(0, 2.84, back + 0.2), Vector3(0, 0, 90), Finish.LACQUER, 12)
	room.cylinder(0.035, 0.035, half * 2.0, IRON, Vector3(0, 2.66, back + 0.16), Vector3(0, 0, 90), Finish.LACQUER, 10)
	for i in 7:
		room.cylinder(0.085, 0.085, 0.1, IRON, Vector3((i - 3) * 2.1 + 0.4, 2.84, back + 0.2), Vector3(0, 0, 90), Finish.LACQUER, 12)
	for side: float in [-1.0, 1.0]:
		room.box(Vector3(0.08, 2.9, -back - 0.1), wall, Vector3(side * half, 1.45, back / 2.0))
		room.box(Vector3(0.16, 2.95, 0.14), IRON, Vector3(side * half, 1.47, -0.02))
	# Türen: vorn zur Lok oder zum ersten Waggon, hinten zum zweiten
	for side: float in [1.0, -1.0] if index == 0 else [1.0]:
		room.box(Vector3(0.06, 2.2, 1.1), WINE if index == 0 else GREEN, Vector3(side * (half - 0.01), 1.12, 0.95))
		for z: float in [0.38, 1.52]:
			room.box(Vector3(0.12, 2.3, 0.08), IRON, Vector3(side * (half - 0.02), 1.15, z))
		room.sphere(0.05, Figures.BRASS, Vector3(side * (half - 0.09), 1.05, 0.56), Vector3.ONE, Vector3.ZERO, Finish.METAL, 10)
	TinMesh.place_mesh(interior, room.mesh())
	_add_part(nailed.build(interior), 0, 0)
	if index == 0:
		_furnish(interior, back)
	else:
		_furnish_back(interior, back)
	_light_interior(interior, index)
	return interior


## Der zweite Waggon stand lange auf dem Abstellgleis. Den Rest bringen Roulette und Stellplätze mit.
func _furnish_back(interior: Node3D, back: float) -> void:
	var junk := TinMesh.new()
	junk.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(6.7, 0.02, -1.35), Vector3(0, 12, 0), 0.9)
	junk.prop(preload("res://app/props/barrel_02.res"), Vector3(-7.0, 0.02, 1.2), Vector3(0, 40, 0), 0.75, Color(1.6, 0.7, 0.3))
	junk.prop(preload("res://app/props/old_tyre.res"), Vector3(6.75, 0.75, -1.3), Vector3(84, 20, 0), 0.7)
	_add_part(junk.build(interior), 0, 0)
	_lay_carpets(interior, back)


func _furnish(interior: Node3D, back: float) -> void:
	var junk := TinMesh.new()
	junk.prop(preload("res://app/props/wooden_crate_02.res"), Vector3(-6.7, 0.02, 0.35), Vector3(0, 75, 0), 0.9)
	junk.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(6.75, 0.02, 0.05), Vector3(0, 20, 0), 0.7)
	junk.prop(preload("res://app/props/old_tyre.res"), Vector3(-7.05, 0.12, 1.25), Vector3(84, 0, 0), 0.9)
	junk.prop(preload("res://app/props/small_oil_can_01.res"), Vector3(-6.7, 0.5, 0.35), Vector3(0, 30, 0), 1.1)
	_add_part(junk.build(interior), 0, 0)
	var stove := TinMesh.new()
	stove.prop(preload("res://app/props/barrel_stove.res"), Vector3(5.1, 0.02, back + 0.62), Vector3(0, -20, 0))
	stove.cylinder(0.085, 0.085, 2.4, IRON, Vector3(5.1, 2.0, back + 0.5), Vector3(0, 0, 1.5), Finish.LACQUER, 12)
	stove.build(interior)
	_lay_carpets(interior, back)


func _lay_carpets(interior: Node3D, back: float) -> void:
	var worn := TinMesh.new()
	worn.box(Vector3(7.4, 0.015, 1.15), Color(0.25, 0.2, 0.17), Vector3(0.6, 0.035, 0.95), Vector3(0, 1.3, 0), Finish.CLOTH)
	worn.box(Vector3(7.4, 0.016, 0.07), Color(0.3, 0.12, 0.1), Vector3(0.6, 0.036, 0.52), Vector3(0, 1.3, 0), Finish.CLOTH)
	worn.box(Vector3(7.4, 0.016, 0.07), Color(0.3, 0.12, 0.1), Vector3(0.6, 0.036, 1.38), Vector3(0, 1.3, 0), Finish.CLOTH)
	_add_part(worn.build(interior), 0, 1)
	var runner := TinMesh.new()
	runner.box(Vector3(14.4, 0.02, 1.5), Color(0.3, 0.035, 0.055), Vector3(0, 0.035, 0.95), Vector3.ZERO, Finish.VELVET)
	for z: float in [0.26, 1.64]:
		runner.box(Vector3(14.4, 0.024, 0.05), Figures.BRASS, Vector3(0, 0.035, z), Vector3.ZERO, Finish.METAL)
	for i in 70:
		runner.sphere(0.035, Color(1.0, 0.7, 0.36), Vector3((i - 34.5) * 0.208, 3.05 - 0.08 * absf(sin(i * PI / 7.0)), back + 0.16), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 6)
	_add_part(runner.build(interior), 2, 2)


const LAMPS: Array[Array] = [[-2.75, 1.6, 5.35], [-0.75, 1.95, 4.65]]
const LAMP_Z := -0.15


func _light_interior(interior: Node3D, index: int) -> void:
	var warm := Color(1.0, 0.8, 0.58)
	var lamps := TinMesh.new()
	var lustre := TinMesh.new()
	var beams := CylinderMesh.new()
	beams.top_radius = 0.12
	beams.bottom_radius = 1.35
	beams.height = 2.2
	beams.radial_segments = 32
	beams.rings = 1
	beams.cap_top = false
	beams.cap_bottom = false
	beams.material = ShaderMaterial.new()
	(beams.material as ShaderMaterial).shader = preload("res://app/beam.gdshader")
	for i in LAMPS[index].size():
		var at := Vector3(LAMPS[index][i], 3.85, LAMP_Z)
		lamps.prop(preload("res://app/props/hanging_industrial_lamp.res"), at, Vector3(0, i * 40.0, 0), 0.9)
		_add_chandelier(lustre, at + Vector3(0, -1.25, 0))
		var spot := SpotLight3D.new()
		spot.position = at + Vector3(0, -1.0, 0.35)
		spot.rotation_degrees.x = -90
		spot.light_color = warm
		spot.light_energy = [6.0, 7.5, 6.0][i]
		spot.light_specular = 0.4
		spot.spot_range = 1.75
		spot.spot_angle = 62.0
		spot.light_cull_mask = Patina.INSIDE_LAYER
		interior.add_child(spot)
		var beam := MeshInstance3D.new()
		beam.mesh = beams
		beam.position = at + Vector3(0, -2.25, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		interior.add_child(beam)
	_add_part(lamps.build(interior), 0, 1)
	_add_part(lustre.build(interior), 2, 2)
	# Schräges Licht von der offenen Seite, das einzige mit Schatten
	var key := SpotLight3D.new()
	key.position = Vector3(2.5, 7.5, 9.0)
	key.rotation_degrees = Vector3(-42, 10, 0)
	key.light_color = Color(1.0, 0.86, 0.72)
	key.light_energy = 5.0
	key.light_specular = 0.3
	key.spot_range = 5.0
	key.spot_angle = 42.0
	key.spot_attenuation = 0.6
	key.shadow_enabled = true
	key.shadow_blur = 1.4
	key.shadow_bias = 0.03
	key.light_cull_mask = Patina.INSIDE_LAYER
	interior.add_child(key)
	if index == 0:
		var stove := OmniLight3D.new()
		stove.position = Vector3(5.1, 0.55, -0.75)
		stove.light_color = Color(1.0, 0.42, 0.13)
		stove.light_energy = 1.6
		stove.omni_range = 0.62
		stove.light_cull_mask = Patina.INSIDE_LAYER
		interior.add_child(stove)
	var puffs := []
	for i in 9:
		puffs.append([Vector3(-6.0 + i * 1.5, 2.55 + 0.25 * sin(i * 2.4), -0.9 + 0.3 * sin(i * 1.7)), 2.9 + 0.5 * sin(i * 3.1), 0.75])
	for i in 6:
		puffs.append([Vector3(-0.4 + i * 1.3, 1.5 + 0.2 * sin(i * 2.1), -1.6), 2.0, 0.55])
	var haze := Haze.new(puffs)
	interior.add_child(haze)
	_hazes.append(haze)


func _add_chandelier(tin: TinMesh, at: Vector3) -> void:
	tin.cylinder(0.014, 0.014, 1.3, Figures.BRASS, at + Vector3(0, 0.75, 0), Vector3.ZERO, Finish.METAL, 8)
	for ring: Array in [[0.42, 0.0], [0.24, 0.24]]:
		tin.ring(ring[0] - 0.02, ring[0] + 0.02, Figures.BRASS, at + Vector3(0, ring[1], 0), Vector3.ZERO, Finish.METAL, 24)
		for i in 8:
			var spot := at + Vector3(cos(TAU * i / 8.0) * ring[0], ring[1] + 0.06, sin(TAU * i / 8.0) * ring[0])
			tin.cylinder(0.014, 0.014, 0.1, Figures.PALE, spot, Vector3.ZERO, Finish.PLAIN, 6)
			tin.sphere(0.024, Color(1.0, 0.76, 0.42), spot + Vector3(0, 0.08, 0), Vector3(1, 1.6, 1), Vector3.ZERO, Finish.GLOW, 8)


func _open(wagon: int, value: float) -> void:
	if value == _openness[wagon]:
		return
	_openness[wagon] = value
	_interiors[wagon].visible = value > 0.0
	_shells[wagon].visible = value < 1.0
	Patina.set_fade(SHELLS[wagon], value)
	for letter: Label3D in _letters[wagon]:
		letter.modulate.a = 1.0 - value
	for part in _shells[wagon].get_children():
		if part is MeshInstance3D:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if value <= 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_axle(parent: Node3D, position: Vector3, color: Color, gauge: float) -> void:
	var axle := TinMesh.new()
	axle.cylinder(0.04, 0.04, gauge + 0.2, IRON, Vector3.ZERO, Vector3(0, 0, 90), Finish.METAL, 10)
	for side: float in [-1.0, 1.0]:
		var x := side * gauge / 2.0
		axle.ring(WHEEL_RADIUS * 0.78, WHEEL_RADIUS, color, Vector3(x, 0, 0), Vector3(0, 0, 90), Finish.LACQUER, 22)
		axle.cylinder(0.05, 0.05, 0.09, color, Vector3(x, 0, 0), Vector3(0, 0, 90), Finish.LACQUER, 10)
		for i in 3:
			axle.box(Vector3(0.03, WHEEL_RADIUS * 1.8, 0.03), color, Vector3(x, 0, 0), Vector3(i * 60.0, 0, 0))
	_axles.append(axle.build(parent, position, 0.0, Patina.Use.TRAIN))
