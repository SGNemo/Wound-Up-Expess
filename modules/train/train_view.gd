extends ModuleView
## Gleis, Lok und Waggon. In Fahrzeugkoordinaten zeigt -Z nach vorn.

const RAIL_TOP := 0.2
const GAUGE := 0.84
const WHEEL_RADIUS := 0.2
const LOCOMOTIVE_SCALE := 1.2
const COUPLER_OVERHANGS: Array[float] = [0.76, 0.78]  ## vom Drehpunkt bis zum Kupplungshaken
const COUPLER_HEIGHT := 0.3
const SLEEPER_SPACING := 0.62
const INTERIOR_SCALE := 0.28
const WAGON_FLOOR := 0.47
const WAGON_LENGTH := 4.2
const WAGON_WIDTH := 1.26
const WALL_TOP := 1.66
const WINDUP_TURNS := 4.0

var _sim: TrainSim
var _bodies: Array[Node3D] = []
var _bogies: Array[Node3D] = []
var _axles: Array[Node3D] = []
var _key: Node3D
var _trip: TripSim
var _roof: Node3D
var _front: Node3D
var _panes: Array[GeometryInstance3D] = []
var _fading: Array[StandardMaterial3D] = []
var _openness := -1.0
var _steam := CPUParticles3D.new()
var _drawbar: Node3D

var _wine := Shapes.tin(Color(0.3, 0.012, 0.045), 0.5, 0.18)
var _black := Shapes.tin(Color(0.028, 0.025, 0.034), 0.5, 0.2)
var _brass := Shapes.tin(Color(0.9, 0.68, 0.36), 1.0, 0.22)
var _steel := Shapes.tin(Color(0.62, 0.63, 0.65), 0.6, 0.28)
var _window := Shapes.glowing(Color(1.0, 0.6, 0.28), 1.0)
var _neon := Shapes.glowing(Color(1.0, 0.1, 0.26), 1.7)


func setup(sim: SimModule) -> void:
	_sim = sim
	_trip = simulation.get_module(&"trip")
	_build_track()
	_bodies = [_build_locomotive(TrainSim.WHEELBASES[0]), _build_wagon(TrainSim.WHEELBASES[1])]
	stage.locomotive = _bodies[0]
	_drawbar = Node3D.new()
	add_child(_drawbar)
	Shapes.box(_drawbar, Vector3(0.09, 0.05, 1.0), _steel, Vector3(0, 0, -0.5))
	refresh(0.0)


func refresh(_delta: float) -> void:
	for i in _bodies.size():
		var pose := _sim.vehicles[i]
		var front := _on_rail(pose.front)
		var rear := _on_rail(pose.rear)
		_bodies[i].transform = Transform3D(Basis.looking_at(front - rear), (front + rear) / 2.0)
	var wagon := _sim.vehicles[1]
	_bogies[0].transform = _bogie_transform(wagon.front, wagon.front_direction)
	_bogies[1].transform = _bogie_transform(wagon.rear, wagon.rear_direction)

	var roll := -fposmod(_sim.distance / WHEEL_RADIUS, TAU)
	for i in _axles.size():
		_axles[i].rotation.x = roll if i >= 2 else roll / LOCOMOTIVE_SCALE
	_key.visible = _trip.unlocked
	var elapsed := (simulation.now_usec - _trip.phase_start_usec) / 1e6 if _trip.phase == TripSim.Phase.DRIVING and _trip.stop_index == 0 else INF
	var windup := ease(clampf(elapsed / TrainSim.BOARDING_SECONDS, 0.0, 1.0), -1.8) * WINDUP_TURNS * TAU
	_key.rotation.y = windup - _sim.key_angle
	_steam.emitting = elapsed > TrainSim.BOARDING_SECONDS and elapsed < TrainSim.BOARDING_SECONDS + 7.0 and not stage.small
	_open(stage.openness)

	var hook := _coupler(0, 1.0)
	var eye := _coupler(1, -1.0)
	_drawbar.transform = Transform3D(Basis.looking_at(eye - hook).scaled_local(Vector3(1, 1, hook.distance_to(eye))), hook)


func _on_rail(point: Vector2) -> Vector3:
	return Vector3(point.x, RAIL_TOP, point.y)


func _bogie_transform(point: Vector2, direction: Vector2) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(direction.x, 0, direction.y)), _on_rail(point))


## Kupplungspunkt am Fahrzeug; end = 1 hinten, -1 vorn.
func _coupler(index: int, end: float) -> Vector3:
	return _bodies[index].transform * Vector3(0, COUPLER_HEIGHT, end * (TrainSim.WHEELBASES[index] / 2.0 + COUPLER_OVERHANGS[index]))


func _build_track() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 96
	for rail_offset: float in [-GAUGE / 2.0, GAUGE / 2.0]:
		for i in steps:
			_add_rail_piece(tool, rail_offset, TrackPath.LENGTH * i / steps, TrackPath.LENGTH * (i + 1) / steps)
	Shapes.add_mesh(self, tool.commit(), _steel, Vector3.ZERO)

	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(1.35, 0.07, 0.2)
	sleeper.material = _black
	var sleepers := MultiMesh.new()
	sleepers.transform_format = MultiMesh.TRANSFORM_3D
	sleepers.mesh = sleeper
	sleepers.instance_count = roundi(TrackPath.LENGTH / SLEEPER_SPACING)
	for i in sleepers.instance_count:
		var s := TrackPath.LENGTH * i / sleepers.instance_count
		var placed := _bogie_transform(TrackPath.point_at(s), TrackPath.direction_at(s))
		placed.origin.y = 0.035
		sleepers.set_instance_transform(i, placed)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = sleepers
	add_child(instance)


func _add_rail_piece(tool: SurfaceTool, offset: float, from: float, to: float) -> void:
	var ends: Array[Vector3] = []
	var sides: Array[Vector3] = []
	for s: float in [from, to]:
		var direction := TrackPath.direction_at(s)
		var side := Vector3(-direction.y, 0, direction.x)
		sides.append(side)
		ends.append(_on_rail(TrackPath.point_at(s)) + side * offset)
	var half := 0.035
	var down := Vector3.DOWN * (RAIL_TOP - 0.06)
	var left := [ends[0] - sides[0] * half, ends[1] - sides[1] * half]
	var right := [ends[0] + sides[0] * half, ends[1] + sides[1] * half]
	_add_quad(tool, [left[0], left[1], right[1], right[0]], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	_add_quad(tool, [right[0], right[1], right[1] + down, right[0] + down], [sides[0], sides[1], sides[1], sides[0]])
	_add_quad(tool, [left[1], left[0], left[0] + down, left[1] + down], [-sides[1], -sides[0], -sides[0], -sides[1]])


## Ecken im Uhrzeigersinn, von außen gesehen.
func _add_quad(tool: SurfaceTool, corners: Array, normals: Array) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(normals[i])
		tool.add_vertex(corners[i])


## Gebaut in halber Handgröße, dann um LOCOMOTIVE_SCALE vergrößert.
func _build_locomotive(wheelbase: float) -> Node3D:
	var frame := Node3D.new()
	add_child(frame)
	var body := Node3D.new()
	body.scale = Vector3.ONE * LOCOMOTIVE_SCALE
	frame.add_child(body)
	var black := _black.albedo_color
	var wine := _wine.albedo_color
	var brass := _brass.albedo_color
	var metal := TinMesh.Finish.METAL
	var tin := TinMesh.new()
	tin.box(Vector3(0.95, 0.14, 2.45), black, Vector3(0, 0.32, 0))
	tin.box(Vector3(0.99, 0.04, 2.49), brass, Vector3(0, 0.39, 0), Vector3.ZERO, metal)
	tin.box(Vector3(1.0, 0.18, 0.08), wine, Vector3(0, 0.3, -1.25))
	for x: float in [-0.32, 0.32]:
		tin.cylinder(0.09, 0.09, 0.1, _steel.albedo_color, Vector3(x, 0.3, -1.33), Vector3(90, 0, 0), metal)

	# Kessel mit Messingringen, davor ein Strahlenkranz
	tin.cylinder(0.4, 0.4, 1.55, black, Vector3(0, 0.8, -0.35), Vector3(90, 0, 0))
	for z: float in [-1.06, -0.6, -0.14, 0.32]:
		tin.cylinder(0.412, 0.412, 0.035, brass, Vector3(0, 0.8, z), Vector3(90, 0, 0), metal)
	tin.cylinder(0.35, 0.35, 0.06, wine, Vector3(0, 0.8, -1.14), Vector3(90, 0, 0))
	for i in 12:
		var angle := TAU * i / 12.0
		tin.box(Vector3(0.018, 0.16, 0.02), brass, Vector3(sin(angle) * 0.24, 0.8 + cos(angle) * 0.24, -1.175), Vector3(0, 0, -rad_to_deg(angle)), metal)
	tin.cylinder(0.14, 0.14, 0.06, brass, Vector3(0, 0.8, -1.18), Vector3(90, 0, 0), metal)
	Shapes.cylinder(body, 0.11, 0.05, _window, Vector3(0, 0.8, -1.2), Vector3(90, 0, 0))
	tin.cylinder(0.1, 0.13, 0.42, black, Vector3(0, 1.33, -0.85))
	tin.cylinder(0.145, 0.145, 0.05, brass, Vector3(0, 1.55, -0.85), Vector3.ZERO, metal)
	tin.sphere(0.14, brass, Vector3(0, 1.18, -0.38), Vector3(1, 0.9, 1), Vector3.ZERO, metal)

	# Führerhaus
	tin.box(Vector3(0.92, 0.95, 0.75), wine, Vector3(0, 0.88, 0.75))
	tin.box(Vector3(0.94, 0.03, 0.77), brass, Vector3(0, 0.88, 0.75), Vector3.ZERO, metal)
	Shapes.box(body, Vector3(0.94, 0.3, 0.4), _window, Vector3(0, 1.1, 0.75))
	tin.box(Vector3(1.04, 0.07, 0.94), black, Vector3(0, 1.39, 0.75))
	tin.box(Vector3(1.06, 0.025, 0.96), brass, Vector3(0, 1.35, 0.75), Vector3.ZERO, metal)

	tin.build(body)
	_key = Figures.key().build(body)
	_key.position = Vector3(0, 1.16, 0.08)
	_build_steam(body)

	for z: float in [-wheelbase / 2.0, wheelbase / 2.0]:
		_add_axle(body, Vector3(0, WHEEL_RADIUS, z / LOCOMOTIVE_SCALE), _wine, GAUGE / LOCOMOTIVE_SCALE)
	return frame


func _build_steam(body: Node3D) -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.13
	puff.height = 0.26
	puff.radial_segments = 14
	puff.rings = 7
	puff.material = Shapes.tin(Color(0.5, 0.46, 0.5), 0.1, 0.5)
	_steam.mesh = puff
	_steam.emitting = false
	_steam.amount = 9
	_steam.lifetime = 1.8
	_steam.local_coords = false
	_steam.direction = Vector3.UP
	_steam.spread = 10.0
	_steam.initial_velocity_min = 0.7
	_steam.initial_velocity_max = 1.0
	_steam.gravity = Vector3.ZERO
	var growth := Curve.new()
	growth.add_point(Vector2(0, 0.35))
	growth.add_point(Vector2(0.6, 1.0))
	growth.add_point(Vector2(1, 0.0))
	_steam.scale_amount_curve = growth
	_steam.position = Vector3(0, 1.6, -0.85)
	body.add_child(_steam)


## Hohler Waggon. Dach und Vorderwand (rechts in Fahrtrichtung) verschwinden beim Hineinzoomen.
func _build_wagon(wheelbase: float) -> Node3D:
	var body := Node3D.new()
	add_child(body)
	var tin := TinMesh.new()  # alles, was stehen bleibt
	_roof = Node3D.new()
	body.add_child(_roof)
	_front = Node3D.new()
	body.add_child(_front)
	var wine: StandardMaterial3D = _wine.duplicate()
	var black: StandardMaterial3D = _black.duplicate()
	var brass: StandardMaterial3D = _brass.duplicate()
	var window: StandardMaterial3D = _window.duplicate()
	var neon: StandardMaterial3D = _neon.duplicate()
	_fading = [wine, black, brass, window, neon]
	var metal := TinMesh.Finish.METAL
	var wall_x := WAGON_WIDTH / 2.0 - 0.03
	var windows := 8
	var gap := WAGON_LENGTH / windows

	tin.box(Vector3(WAGON_WIDTH, 0.1, WAGON_LENGTH + 0.1), _black.albedo_color, Vector3(0, WAGON_FLOOR - 0.05, 0))
	for side: float in [-1.0, 1.0]:
		var x := side * wall_x
		var fixed := tin if side < 0.0 else null
		tin.box(Vector3(0.03, 0.08, WAGON_LENGTH), _wine.albedo_color, Vector3(x, 0.5, 0))
		tin.box(Vector3(0.05, 0.025, WAGON_LENGTH + 0.03), _brass.albedo_color, Vector3(x, 0.55, 0), Vector3.ZERO, metal)
		_add_wall(fixed, Vector3(0.03, 0.42, WAGON_LENGTH), wine, Vector3(x, 0.77, 0))
		_add_wall(fixed, Vector3(0.05, 0.03, WAGON_LENGTH + 0.03), brass, Vector3(x, 0.995, 0))
		_add_wall(fixed, Vector3(0.03, 0.07, WAGON_LENGTH), black, Vector3(x, 1.045, 0))
		_add_wall(fixed, Vector3(0.03, 0.2, WAGON_LENGTH), black, Vector3(x, WALL_TOP - 0.1, 0))
		_add_wall(fixed, Vector3(0.05, 0.025, WAGON_LENGTH + 0.03), brass, Vector3(x, WALL_TOP - 0.2, 0))
		for i in windows + 1:
			var outer := i == 0 or i == windows
			var z := clampf((i - windows / 2.0) * gap, -WAGON_LENGTH / 2.0 + 0.06, WAGON_LENGTH / 2.0 - 0.06)
			_add_wall(fixed, Vector3(0.034, 0.4, 0.12 if outer else 0.14), black, Vector3(x, 1.26, z))
		_panes.append(Shapes.box(body, Vector3(0.012, 0.4, WAGON_LENGTH - 0.1), window, Vector3(x, 1.26, 0)))
		_panes.append(Shapes.box(body, Vector3(0.03, 0.035, WAGON_LENGTH - 0.04), neon, Vector3(side * (wall_x + 0.03), 0.505, 0)))
		_panes.append(_build_neon_sign(body, side * (wall_x + 0.032)))
	for end: float in [-1.0, 1.0]:
		tin.box(Vector3(WAGON_WIDTH - 0.06, WALL_TOP - WAGON_FLOOR, 0.03), _black.albedo_color, Vector3(0, (WALL_TOP + WAGON_FLOOR) / 2.0, end * (WAGON_LENGTH / 2.0 - 0.015)))
		tin.box(Vector3(WAGON_WIDTH - 0.04, 0.03, 0.02), _brass.albedo_color, Vector3(0, 0.995, end * (WAGON_LENGTH / 2.0 + 0.005)), Vector3.ZERO, metal)
	var barrel := Shapes.cylinder(_roof, WAGON_WIDTH / 2.0 + 0.03, WAGON_LENGTH + 0.16, black, Vector3(0, WALL_TOP, 0), Vector3(90, 0, 0))
	barrel.scale = Vector3(1.0, 1.0, 0.34)  # flache Tonne
	for i in 3:
		Shapes.box(_roof, Vector3(0.5, 0.05, 0.6), brass, Vector3(0, WALL_TOP + 0.21, (i - 1) * 1.3))
	tin.build(body)

	stage.interior = _build_interior(body)
	for i in 2:
		var bogie := Node3D.new()
		add_child(bogie)
		_bogies.append(bogie)
		Shapes.box(bogie, Vector3(0.6, 0.12, 0.8), _black, Vector3(0, 0.27, 0))
		for z: float in [-0.28, 0.28]:
			_add_axle(bogie, Vector3(0, WHEEL_RADIUS, z), _steel, GAUGE)
	assert(wheelbase < WAGON_LENGTH)
	return body


func _build_neon_sign(body: Node3D, x: float) -> Label3D:
	var sign := Label3D.new()
	sign.text = "CASINO  EXPRESS"
	sign.font = Hud.FONT
	sign.font_size = 96
	sign.pixel_size = 0.0028
	sign.outline_size = 0
	sign.modulate = Color(1.0, 0.72, 0.4)
	sign.position = Vector3(x, 0.77, 0)
	sign.rotation_degrees.y = 90.0 * signf(x)
	body.add_child(sign)
	return sign


## Teil der Rückwand (fest) oder, ohne tin, der Vorderwand, die ausblendet.
func _add_wall(tin: TinMesh, size: Vector3, material: StandardMaterial3D, position: Vector3) -> void:
	if tin:
		tin.box(size, material.albedo_color, position)
	else:
		Shapes.box(_front, size, material, position)


## Im Innenraum zeigt +X zur Lok und +Z zur offenen Seite, Maße in Figurengröße.
func _build_interior(body: Node3D) -> Node3D:
	var interior := Node3D.new()
	interior.position.y = WAGON_FLOOR
	interior.rotation_degrees.y = 90.0
	interior.scale = Vector3.ONE * INTERIOR_SCALE
	body.add_child(interior)
	var half := WAGON_LENGTH / 2.0 / INTERIOR_SCALE - 0.12
	var back := -WAGON_WIDTH / 2.0 / INTERIOR_SCALE + 0.2
	var velvet := Color(0.17, 0.012, 0.035)
	var black := Color(0.03, 0.026, 0.035)
	var gold := Figures.GOLD
	var metal := TinMesh.Finish.METAL
	var room := TinMesh.new()
	# Schwarzer Boden, darauf ein Läufer mit Rautenmuster
	room.box(Vector3(half * 2.0, 0.04, -back * 2.0), Color(0.06, 0.04, 0.05), Vector3(0, 0.02, 0))
	room.box(Vector3(half * 2.0, 0.02, 1.7), Color(0.22, 0.012, 0.045), Vector3(0, 0.05, 0.95))
	for z: float in [0.14, 1.76]:
		room.box(Vector3(half * 2.0, 0.022, 0.035), gold, Vector3(0, 0.052, z))
	for i in 13:
		var x := (i - 6) * 1.12
		room.box(Vector3(0.52, 0.021, 0.52), Color(0.32, 0.03, 0.07), Vector3(x, 0.051, 0.95), Vector3(0, 45, 0))
		room.box(Vector3(0.14, 0.023, 0.14), gold, Vector3(x, 0.052, 0.95), Vector3(0, 45, 0))
	# Samtpaneele zwischen Messingleisten
	var top := 1.86
	room.box(Vector3(half * 2.0, top, 0.04), black, Vector3(0, top / 2.0, back))
	var panels := 14
	var wide := half * 2.0 / panels
	for i in panels:
		var x := (i - (panels - 1) / 2.0) * wide
		room.box(Vector3(wide - 0.12, top - 0.5, 0.05), velvet, Vector3(x, 0.98, back + 0.02))
		room.box(Vector3(0.03, top - 0.3, 0.06), gold, Vector3(x + wide / 2.0, 0.98, back + 0.03), Vector3.ZERO, metal)
	for y: float in [0.26, top - 0.14, top]:
		room.box(Vector3(half * 2.0, 0.045, 0.09), gold, Vector3(0, y, back + 0.02), Vector3.ZERO, metal)
	for side: float in [-1.0, 1.0]:
		room.box(Vector3(0.05, 1.7, -back - 0.3), velvet, Vector3(side * half, 0.95, back / 2.0 - 0.05))
	# Tür zur Lok
	room.box(Vector3(0.06, 2.3, 1.1), Color(0.13, 0.045, 0.04), Vector3(half - 0.01, 1.17, 0.95))
	for z: float in [0.38, 1.52]:
		room.box(Vector3(0.08, 2.36, 0.05), gold, Vector3(half - 0.02, 1.18, z), Vector3.ZERO, metal)
	room.sphere(0.05, gold, Vector3(half - 0.09, 1.05, 0.56), Vector3.ONE, Vector3.ZERO, metal)
	room.build(interior)
	for x: float in [-4.6, 0.0, 4.6]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, 3.8, 1.9)
		lamp.light_color = Color(1.0, 0.82, 0.64)
		lamp.light_energy = 0.85
		lamp.light_specular = 0.12
		lamp.omni_range = 2.0
		lamp.omni_attenuation = 0.9
		interior.add_child(lamp)
	return interior


func _open(value: float) -> void:
	if value == _openness:
		return
	_openness = value
	stage.interior.visible = value > 0.0
	_roof.visible = value < 1.0
	_front.visible = value < 1.0
	for pane in _panes:
		pane.visible = value < 1.0
	for material in _fading:
		material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if value <= 0.0 else BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = 1.0 - value
	for part: Node3D in [_roof, _front]:
		for mesh: MeshInstance3D in part.get_children():
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if value <= 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_axle(parent: Node3D, position: Vector3, wheel_material: Material, gauge: float) -> void:
	var axle := Node3D.new()
	axle.position = position
	parent.add_child(axle)
	_axles.append(axle)
	Shapes.cylinder(axle, 0.04, gauge + 0.2, _steel, Vector3.ZERO, Vector3(0, 0, 90))
	for side: float in [-1.0, 1.0]:
		var x := side * gauge / 2.0
		Shapes.cylinder(axle, WHEEL_RADIUS, 0.08, wheel_material, Vector3(x, 0, 0), Vector3(0, 0, 90))
		# Außermittiger Zapfen, damit man das Rollen sieht.
		Shapes.cylinder(axle, 0.035, 0.05, _brass, Vector3(x + side * 0.05, 0.11, 0), Vector3(0, 0, 90))
