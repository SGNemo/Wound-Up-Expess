extends ModuleView
## Gleis, Lok und Waggons. In Fahrzeugkoordinaten zeigt -Z nach vorn.

const RAIL_TOP := 0.2
const GAUGE := 0.84
const WHEEL_RADIUS := 0.2
const COUPLER_OVERHANGS: Array[float] = [1.02, 0.96, 0.96]  ## vom Drehpunkt bis zum Kupplungshaken
const COUPLER_HEIGHT := 0.46
const SLEEPER_SPACING := 0.62
const TRACK_SECTIONS := 10
const INTERIOR_SCALE := 0.28
const WAGON_FLOOR := 0.47
const WAGON_LENGTH := Works.LENGTH
const WAGON_WIDTH := Works.WIDTH
const BACK := -2.05  ## Rückwand des Innenraums in Figurengröße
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
const COATS: Array[Color] = [Color(0.47, 0.13, 0.11), Color(0.17, 0.25, 0.21)]  ## Weinrot, dunkles Grün
const NAILED: Array[Array] = [[1, 5, 9], [2, 3, 8]]  ## vernagelte Fenster
const SHELLS: Array[Patina.Use] = [Patina.Use.SHELL, Patina.Use.SHELL_BACK]

const IRON := Color(0.33, 0.3, 0.28)

const Finish := TinMesh.Finish

var _sim: TrainSim
var _upgrades: UpgradeSim
var _bodies: Array[Node3D] = []
var _bogies: Array[Node3D] = []
var _axles: Array[Node3D] = []
var _radii: Array[float] = []
var _rods: Node3D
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
var _dusts: Array[Dust] = []
var _straps: Array[Node3D] = []  ## Halteschlaufen, schwingen mit dem Zug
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
		# Der Zug kann gerade überall sein: aus Richtung der Übersicht steht nichts im Weg.
		var pose := _sim.vehicles[TrainSim.ROULETTE_WAGON]
		var at := (_on_rail(pose.front) + _on_rail(pose.rear)) / 2.0
		var away := (stage.room_from - at) * Vector3(1, 0, 1)
		stage.play_shot(at + away.normalized() * 7.5 + Vector3(0, 3.2, 0), 5.0, _bodies[TrainSim.ROULETTE_WAGON])
	var vehicles := _sim.vehicles
	for i in _bodies.size():
		var pose := vehicles[i]
		var front := _on_rail(pose.front)
		var rear := _on_rail(pose.rear)
		_bodies[i].transform = Transform3D(Basis.looking_at(front - rear), (front + rear) / 2.0)
		if i > 0:
			_bogies[2 * i - 2].transform = _bogie_transform(pose.front, pose.front_direction)
			_bogies[2 * i - 1].transform = _bogie_transform(pose.rear, pose.rear_direction)

	for i in _axles.size():
		_axles[i].rotation.x = -fposmod(_sim.distance / _radii[i], TAU)
	var crank := _axles[0].rotation.x
	_rods.position = Vector3(0, Works.DRIVER + cos(crank) * Works.DRIVER * 0.46, Works.DRIVERS[1] + sin(crank) * Works.DRIVER * 0.46)
	_key.visible = _trip.unlocked
	# Hat der Aufzieher schon gedreht, zieht sich der Schlüssel beim Anfahren nicht noch einmal auf.
	var by_hand := not (_trip.auto and _trip.has_winder(simulation))
	var elapsed := (simulation.now_usec - _trip.phase_start_usec) / 1e6 if by_hand and _trip.phase == TripSim.Phase.DRIVING and _trip.stop_index == 0 else INF
	var windup := ease(clampf(elapsed / TrainSim.BOARDING_SECONDS, 0.0, 1.0), -1.8) * WINDUP_TURNS * TAU
	_key.rotation.y = lerp_angle(windup - _sim.key_angle, stage.key_turn, stage.key_grip) if stage.key_grip > 0.0 else windup - _sim.key_angle
	# Im Waggon sieht man die Lok nicht, also raucht sie dort auch nicht.
	_plume.emitting = maxf(stage.openness, stage.back_openness) < 1.0
	_plume.visible = _plume.emitting
	_plume.speed_scale = 1.0 if _trip.phase == TripSim.Phase.DRIVING else 0.45
	_open(0, stage.openness)
	_open(1, stage.back_openness)
	for i in 2:
		if _openness[i] > 0.0:
			_hazes[i].advance(delta)
			_dusts[i].advance(delta)
			_swing(i, delta)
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
	Plate.set_tier(tier)  # die Tafeln altern mit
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


## Schienen mit Fuß, Laschen und Nägeln. Sie gehören zum Haus und bleiben rostig.
func _build_track() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	# In Abschnitten, damit nur das Gleis gezeichnet wird, das man sieht
	var sections: Array[TinMesh] = []
	for i in TRACK_SECTIONS:
		sections.append(TinMesh.new())
	var steps := roundi(TrackPath.LENGTH / 0.42)
	var length := TrackPath.LENGTH / steps
	for i in steps:
		var s := (i + 0.5) * length
		var track := sections[i * TRACK_SECTIONS / steps]
		var direction := TrackPath.direction_at(s)
		var turn := Vector3(0, rad_to_deg(atan2(direction.x, direction.y)), 0)
		for side: float in [-GAUGE / 2.0, GAUGE / 2.0]:
			var out := Vector3(-direction.y, 0, direction.x)
			var at := _on_rail(TrackPath.point_at(s)) + out * side
			track.with_rust(0.12).box(Vector3(0.06, 0.028, length + 0.02), Color(0.62, 0.57, 0.52), at + Vector3.DOWN * 0.014, turn, Finish.METAL)
			track.with_rust(0.75).box(Vector3(0.022, 0.085, length + 0.02), Color(0.33, 0.25, 0.2), at + Vector3.DOWN * 0.065, turn)
			track.box(Vector3(0.12, 0.018, length + 0.02), Color(0.33, 0.25, 0.2), at + Vector3.DOWN * 0.11, turn)
			if i % 9 == 0:
				track.with_joint(TinMesh.Joint.RIVETS_LEVEL, 0.012).box(Vector3(0.05, 0.06, 0.34), Color(0.4, 0.33, 0.27), at + Vector3.DOWN * 0.062, turn).with_joint(TinMesh.Joint.NONE)
	var sleepers := roundi(TrackPath.LENGTH / SLEEPER_SPACING)
	for i in sleepers:
		var s := TrackPath.LENGTH * i / sleepers
		var track := sections[i * TRACK_SECTIONS / sleepers]
		var direction := TrackPath.direction_at(s)
		var at := TrackPath.point_at(s)
		var angle := rad_to_deg(atan2(direction.x, direction.y)) + random.randf_range(-3, 3)
		var out := Vector3(-direction.y, 0, direction.x)
		track.box(Vector3(1.4 + random.randf_range(-0.08, 0.08), 0.085, 0.2), Color(0.3, 0.215, 0.16).darkened(random.randf_range(0.0, 0.4)), Vector3(at.x, 0.04, at.y), Vector3(0, angle, 0), Finish.WOOD)
		for side: float in [-1.0, 1.0]:
			track.box(Vector3(0.22, 0.012, 0.13), Color(0.35, 0.26, 0.2), Vector3(at.x, 0.087, at.y) + out * side * GAUGE / 2.0, Vector3(0, angle, 0))
	for section in sections:
		section.build(self, Vector3.ZERO, 0.0, Patina.Use.HOUSE).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_locomotive(_wheelbase: float) -> Node3D:
	var frame := Node3D.new()
	add_child(frame)
	Works.locomotive().build(frame, Vector3.ZERO, 0.0, Patina.Use.TRAIN)
	_add_patches(frame, Works.locomotive_patches, Patina.Use.TRAIN)
	_key = Figures.key().build(frame, Vector3(0, 1.4, 0.24), 0.0, Patina.Use.TRAIN)
	_key.scale = Vector3.ONE * 0.62
	_plume = Haze.plume(30, 5.5, 2.1, Color(0.4, 0.35, 0.31, 1.0))
	_plume.position = Vector3(0, 2.0, -1.36)
	frame.add_child(_plume)
	var heavy := (Works.IRON)
	for z in Works.DRIVERS:
		_add_axle(frame, Vector3(0, Works.DRIVER, z), Works.wheel(Works.DRIVER, heavy, 12, true), Works.DRIVER)
	for z in Works.PONIES:
		_add_axle(frame, Vector3(0, Works.PONY, z), Works.wheel(Works.PONY, heavy, 8), Works.PONY)
	_rods = Works.rods().build(frame, Vector3.ZERO, 0.0, Patina.Use.TRAIN)
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0, 1.5, -1.75)
	lamp.rotation_degrees.x = -12
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 5.0
	lamp.spot_range = 9.0
	lamp.spot_angle = 26.0
	lamp.light_cull_mask = 1
	frame.add_child(lamp)
	return frame


## Hohler Waggon. Dach und Vorderwand (rechts in Fahrtrichtung) verschwinden beim Hineinzoomen.
func _build_wagon(index: int) -> Node3D:
	var body := Node3D.new()
	add_child(body)
	var shell := Node3D.new()
	body.add_child(shell)
	_shells.append(shell)
	var use := SHELLS[index]
	var coat := COATS[index]
	var fixed := TinMesh.new()
	var front := TinMesh.new()
	var boards := TinMesh.new()
	Works.underframe(fixed)
	Works.ends(fixed, coat)
	for side: float in [-1.0, 1.0]:
		Works.side_wall(front if side > 0.0 else fixed, boards, side, coat, NAILED[index])
	Works.roof(front)
	fixed.build(body, Vector3.ZERO, 0.0, Patina.Use.TRAIN)
	front.build(shell, Vector3.ZERO, 0.0, use)
	_add_part(boards.build(shell, Vector3.ZERO, 0.0, use), 0, 0)
	_add_patches(shell, Works.wagon_patches, use)
	_build_sign(index)
	var chain := TinMesh.new()
	for side: float in [-1.0, 1.0]:
		for i in 50:
			chain.sphere(0.02, Color(1.0, 0.7, 0.35), Vector3(side * (WAGON_WIDTH / 2.0 + 0.045), WALL_TOP - 0.02 - 0.05 * absf(sin(i * PI / 6.0)), (i - 24.5) * WAGON_LENGTH / 50.0), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 6)
	_add_part(chain.build(shell, Vector3.ZERO, 0.0, use), 2, 2)

	_interiors.append(_build_interior(body, index))
	for i in 2:
		var bogie := Node3D.new()
		add_child(bogie)
		_bogies.append(bogie)
		Works.bogie().build(bogie, Vector3.ZERO, 0.0, Patina.Use.TRAIN)
		for z: float in [-0.3, 0.3]:
			_add_axle(bogie, Vector3(0, WHEEL_RADIUS, z), Works.wheel(WHEEL_RADIUS, IRON, 8), WHEEL_RADIUS)
	return body


## Leuchtbuchstaben auf dem Dach. Anfangs sind zwei davon tot.
func _build_sign(index: int) -> void:
	var text := SIGNS[index]
	var gap := minf(0.42, 3.0 / text.length())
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
			letter.position = Vector3(0.12 + side * 0.02, WALL_TOP + 0.7, side * (text.length() / 2.0 - 0.5 - i) * gap)
			letter.rotation_degrees = Vector3(0, 90.0 * side, -9.0 if i == 4 else 0.0)
			_shells[index].add_child(letter)
			letters.append(letter)
	_letters.append(letters)


## Die Schlaufen hängen dem Gleisbogen hinterher und zittern, solange der Zug rollt.
func _swing(wagon: int, delta: float) -> void:
	var pose := _sim.vehicles[wagon + 1]
	var turn := pose.rear_direction.angle_to(pose.front_direction)
	var rolling := 1.0 if _trip.phase == TripSim.Phase.DRIVING else 0.12
	var goal := clampf(turn * 0.6, -0.35, 0.35) + rolling * 0.045 * sin(_clock * 2.6 + wagon)
	_straps[wagon].rotation.x = lerpf(_straps[wagon].rotation.x, goal, 1.0 - exp(-delta * 3.0))


func _add_part(node: Node3D, from: int, to: int) -> void:
	_tier_parts.append({"node": node, "from": from, "to": to})


## Ein Teil der Flicken verschwindet mit dem ersten Umbau, der Rest erst am Luxuszug.
func _add_patches(parent: Node3D, make: Callable, use: Patina.Use) -> void:
	for late: bool in [false, true]:
		_add_part((make.call(late) as TinMesh).build(parent, Vector3.ZERO, 0.0, use), 0, int(late))


## Im Innenraum zeigt +X zur Lok und +Z zur offenen Seite, Maße in Figurengröße.
func _build_interior(body: Node3D, index: int) -> Node3D:
	var interior := Node3D.new()
	# Die Rückwand liegt fest, breiter wird der Waggon zur offenen Seite hin.
	interior.position = Vector3(-WAGON_WIDTH / 2.0 + (0.2 - BACK) * INTERIOR_SCALE, WAGON_FLOOR, 0)
	interior.rotation_degrees.y = 90.0
	interior.scale = Vector3.ONE * INTERIOR_SCALE
	body.add_child(interior)
	var half := WAGON_LENGTH / 2.0 / INTERIOR_SCALE - 0.12
	var back := BACK
	var random := RandomNumberGenerator.new()
	random.seed = 5 + index
	var room := TinMesh.new()
	var nailed := TinMesh.new()
	Works.interior(room, nailed, half, back, WAGON_WIDTH / INTERIOR_SCALE + BACK - 0.4, random, COATS[1 - index], index == 0)
	TinMesh.place_mesh(interior, room.mesh())
	_add_part(nailed.build(interior), 0, 0)
	_add_patches(interior, Works.interior_patches.bind(back), Patina.Use.INSIDE)
	if index == 0:
		_furnish(interior, back)
	else:
		_furnish_back(interior, back)
	_decorate(interior, index, half, back)
	_light_interior(interior, index)
	return interior


## Der zweite Waggon stand lange auf dem Abstellgleis. Den Rest bringen Roulette und Stellplätze mit.
func _furnish_back(interior: Node3D, back: float) -> void:
	var junk := TinMesh.new()
	junk.prop(preload("res://app/props/barrel_02.res"), Vector3(-10.5, 0.02, 1.95), Vector3(0, 40, 0), 0.75, Color(1.6, 0.7, 0.3))
	_add_part(junk.build(interior), 0, 0)
	_lay_carpets(interior, back)


func _furnish(interior: Node3D, back: float) -> void:
	var junk := TinMesh.new()
	junk.prop(preload("res://app/props/wooden_crate_02.res"), Vector3(9.0, 0.02, 2.5), Vector3(0, 8, 0), 0.9)
	junk.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(10.4, 0.02, 0.1), Vector3(0, 20, 0), 0.7)
	junk.prop(preload("res://app/props/old_tyre.res"), Vector3(-10.6, 0.12, 1.95), Vector3(84, 0, 0), 0.9)
	junk.prop(preload("res://app/props/small_oil_can_01.res"), Vector3(9.0, 0.5, 2.5), Vector3(0, 30, 0), 1.1)
	_add_part(junk.build(interior), 0, 0)
	var stove := TinMesh.new()
	stove.prop(preload("res://app/props/barrel_stove.res"), Vector3(8.6, 0.02, back + 0.62), Vector3(0, -20, 0))
	stove.cylinder(0.085, 0.085, 2.4, IRON, Vector3(8.6, 2.0, back + 0.5), Vector3(0, 0, 1.5), Finish.LACQUER, 12)
	stove.build(interior)
	_lay_carpets(interior, back)


## Stimmung: Was fest hängt, steckt in einem Mesh. Nur die Halteschlaufen bewegen sich.
func _decorate(interior: Node3D, index: int, half: float, back: float) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11 + index
	var fixed := Decor.end_walls(index, half, random)
	for part: Array in ([[-10.6, -8.6], [-0.3, 7.7]] if index == 0 else [[-10.5, -7.2], [-2.7, 2.2], [2.7, 8.8]]):
		fixed.merge(Decor.rack(part[0], part[1], back, random), Vector3.ZERO)
	fixed.merge(Decor.foreground(index), Vector3.ZERO)
	if index == 1:
		Decor.gramophone(fixed, Vector3(-2.15, 0.02, back + 0.5), 14.0)
	fixed.build(interior)
	Lounge.stools(index).build(interior)
	for place in Lounge.PLACES:
		if int(place["back"]) == index:
			stage.guest_spots.append(GuestSpot.from(place))
	for tier in TIERS.size():
		_add_part(Lounge.tables(index, tier).build(interior), tier, tier)
	_add_part(Decor.litter(index).build(interior), 0, 1)
	var hung := TinMesh.new()
	for spot: Array in ([[-0.35, 0], [2.4, 1], [6.6, 2], [-9.75, 1]] if index == 0 else [[-2.6, 2], [0.6, 0], [3.3, 1], [7.6, 0], [-8.6, 2]]):
		Decor.picture(hung, Vector3(spot[0], 1.68, back + 0.2), Vector2(0.62, 0.78), Vector3(-6, 0, 0), spot[1], true)
	_add_part(hung.build(interior), 1, 2)
	var rich := Decor.drapes(half, back, [Vector2(-4.4, -0.6), Vector2(8.4, 10.0)] if index == 0 else [Vector2(8.9, 10.9)])
	for x: float in ([-9.75, -0.35, 2.4, 4.9, 6.6] if index == 0 else [-8.6, -2.6, 0.6, 3.3, 7.6]):
		Decor.sconce(rich, Vector3(x, 2.62, back + 0.14))
	for x: float in ([7.95, -0.15] if index == 0 else [-10.5, 0.6, 6.05]):
		Decor.palm(rich, Vector3(x, 0.02, back + 0.5))
	_add_part(rich.build(interior), 2, 2)
	var straps := Decor.straps(-10.0, 10.0).build(interior, Vector3(0, 3.3, -1.0))
	straps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_straps.append(straps)


func _lay_carpets(interior: Node3D, back: float) -> void:
	var worn := TinMesh.new()
	var turn := Vector3(0, 1.3, 0)
	worn.box(Vector3(7.4, 0.015, 1.2), Color(0.3, 0.07, 0.065), Vector3(0.6, 0.035, 0.95), turn, Finish.CLOTH)
	for z: float in [-0.52, 0.52]:
		worn.box(Vector3(7.2, 0.018, 0.035), Color(0.55, 0.4, 0.22), Vector3(0.6, 0.036, 0.95 + z), turn, Finish.CLOTH)
		worn.box(Vector3(7.0, 0.018, 0.1), Color(0.12, 0.13, 0.13), Vector3(0.6, 0.036, 0.95 + z * 0.84), turn, Finish.CLOTH)
	for i in 13:
		worn.box(Vector3(0.3, 0.018, 0.3), Color(0.5, 0.36, 0.2), Vector3(0.6 + (i - 6) * 0.54, 0.037, 0.95 - (i - 6) * 0.0122), Vector3(0, 45, 0), Finish.CLOTH)
		worn.box(Vector3(0.18, 0.019, 0.18), Color(0.1, 0.11, 0.11), Vector3(0.6 + (i - 6) * 0.54, 0.038, 0.95 - (i - 6) * 0.0122), Vector3(0, 45, 0), Finish.CLOTH)
	for i in 30:
		for e: float in [-3.74, 3.74]:
			worn.box(Vector3(0.1, 0.01, 0.02), Color(0.5, 0.42, 0.3), Vector3(0.6 + e, 0.033, 0.38 + i * 0.04 - e * 0.0226), turn, Finish.CLOTH)
	_add_part(worn.build(interior), 0, 1)
	var runner := TinMesh.new()
	runner.box(Vector3(21.4, 0.02, 1.5), Color(0.3, 0.035, 0.055), Vector3(0, 0.035, 0.95), Vector3.ZERO, Finish.VELVET)
	for z: float in [0.26, 1.64]:
		runner.box(Vector3(21.4, 0.024, 0.05), Figures.BRASS, Vector3(0, 0.035, z), Vector3.ZERO, Finish.METAL)
	for i in 104:
		runner.sphere(0.035, Color(1.0, 0.7, 0.36), Vector3((i - 51.5) * 0.208, 3.05 - 0.08 * absf(sin(i * PI / 7.0)), back + 0.16), Vector3.ONE, Vector3.ZERO, Finish.GLOW, 6)
	_add_part(runner.build(interior), 2, 2)


const LAMPS: Array[Array] = [[-9.75, -2.75, 1.6, 6.6], [-8.6, -0.75, 3.3, 7.6]]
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
		spot.light_energy = [6.0, 6.0, 7.5, 6.0][i]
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
	key.position = Vector3(1.5, 9.5, 12.5)
	key.rotation_degrees = Vector3(-38, 5, 0)
	key.light_color = Color(1.0, 0.86, 0.72)
	key.light_energy = 7.0
	key.light_specular = 0.3
	key.spot_range = 6.5
	key.spot_angle = 44.0
	key.spot_attenuation = 0.6
	key.shadow_enabled = true
	key.shadow_blur = 1.4
	key.shadow_bias = 0.03
	key.light_cull_mask = Patina.INSIDE_LAYER
	interior.add_child(key)
	# Glut des Ofens, hinten ein Schein über dem Fundbüro
	var glow := OmniLight3D.new()
	glow.position = Vector3(8.6, 0.55, -0.75) if index == 0 else Vector3(9.4, 1.9, -0.5)
	glow.light_color = Color(1.0, 0.42, 0.13) if index == 0 else Color(1.0, 0.58, 0.26)
	glow.light_energy = 1.6 if index == 0 else 1.0
	glow.omni_range = 0.62 if index == 0 else 0.8
	glow.light_cull_mask = Patina.INSIDE_LAYER
	interior.add_child(glow)
	var puffs := []
	for i in 13:
		puffs.append([Vector3(-9.3 + i * 1.55, 2.55 + 0.25 * sin(i * 2.4), -0.9 + 0.3 * sin(i * 1.7)), 2.9 + 0.5 * sin(i * 3.1), 0.75])
	for i in 6:
		puffs.append([Vector3(-0.4 + i * 1.3, 1.5 + 0.2 * sin(i * 2.1), -1.6), 2.0, 0.55])
	var haze := Haze.new(puffs)
	interior.add_child(haze)
	_hazes.append(haze)
	var motes := []
	for x: float in LAMPS[index]:
		motes.append([Vector3(x, 1.75, 0.2), Vector3(0.95, 1.1, 0.8), 18, 0.6])
	var dust := Dust.new(motes, 0.05, 0.28)
	interior.add_child(dust)
	_dusts.append(dust)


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


func _add_axle(parent: Node3D, position: Vector3, wheel: TinMesh, radius: float) -> void:
	_axles.append(wheel.build(parent, position, 0.0, Patina.Use.TRAIN))
	_radii.append(radius)
