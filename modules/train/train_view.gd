extends ModuleView
## Gleis, Lok und Waggon. In Fahrzeugkoordinaten zeigt -Z nach vorn.

const RAIL_TOP := 0.2
const GAUGE := 0.7
const WHEEL_RADIUS := 0.2
const COUPLER_OVERHANG := 0.62  ## vom Drehpunkt bis zum Kupplungshaken
const COUPLER_HEIGHT := 0.3
const SLEEPER_SPACING := 0.62
const INTERIOR_SCALE := 0.28
const WAGON_FLOOR := 0.47
const WAGON_LENGTH := 2.65
const WINDUP_TURNS := 4.0

var _sim: TrainSim
var _bodies: Array[Node3D] = []
var _bogies: Array[Node3D] = []
var _axles: Array[Node3D] = []
var _key: Node3D
var _trip: TripSim
var _roof: Node3D
var _front: Node3D
var _panes: Array[MeshInstance3D] = []
var _fading: Array[StandardMaterial3D] = []
var _openness := -1.0
var _steam := CPUParticles3D.new()
var _drawbar: Node3D

var _red := Shapes.tin(Color(0.62, 0.03, 0.025))
var _green := Shapes.tin(Color(0.02, 0.22, 0.13))
var _cream := Shapes.tin(Color(0.85, 0.72, 0.48), 0.2)
var _black := Shapes.tin(Color(0.03, 0.03, 0.035), 0.4, 0.3)
var _brass := Shapes.tin(Color(0.9, 0.62, 0.22), 1.0, 0.2)
var _steel := Shapes.tin(Color(0.62, 0.63, 0.65), 0.6, 0.28)
var _window := Shapes.glowing(Color(1.0, 0.72, 0.32), 0.9)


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
	for axle in _axles:
		axle.rotation.x = roll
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
	return _bodies[index].transform * Vector3(0, COUPLER_HEIGHT, end * (TrainSim.WHEELBASES[index] / 2.0 + COUPLER_OVERHANG))


func _build_track() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 96
	for rail_offset: float in [-GAUGE / 2.0, GAUGE / 2.0]:
		for i in steps:
			_add_rail_piece(tool, rail_offset, TrackPath.LENGTH * i / steps, TrackPath.LENGTH * (i + 1) / steps)
	Shapes.add_mesh(self, tool.commit(), _steel, Vector3.ZERO)

	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(1.15, 0.07, 0.2)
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


func _build_locomotive(wheelbase: float) -> Node3D:
	var body := Node3D.new()
	add_child(body)
	var tin := TinMesh.new()
	tin.box(Vector3(0.95, 0.14, 2.45), _black.albedo_color, Vector3(0, 0.32, 0))
	tin.box(Vector3(0.99, 0.05, 2.49), _brass.albedo_color, Vector3(0, 0.39, 0), Vector3.ZERO, TinMesh.Finish.METAL)
	tin.box(Vector3(1.0, 0.18, 0.08), _red.albedo_color, Vector3(0, 0.3, -1.25))
	for x: float in [-0.32, 0.32]:
		tin.cylinder(0.09, 0.09, 0.1, _steel.albedo_color, Vector3(x, 0.3, -1.33), Vector3(90, 0, 0), TinMesh.Finish.METAL)

	# Kessel mit Messingringen
	tin.cylinder(0.4, 0.4, 1.55, _red.albedo_color, Vector3(0, 0.8, -0.35), Vector3(90, 0, 0))
	for z: float in [-1.06, -0.6, 0.1]:
		tin.cylinder(0.415, 0.415, 0.05, _brass.albedo_color, Vector3(0, 0.8, z), Vector3(90, 0, 0), TinMesh.Finish.METAL)
	tin.cylinder(0.34, 0.34, 0.06, _black.albedo_color, Vector3(0, 0.8, -1.14), Vector3(90, 0, 0))
	Shapes.cylinder(body, 0.1, 0.08, _window, Vector3(0, 0.8, -1.18), Vector3(90, 0, 0))
	tin.cylinder(0.11, 0.17, 0.4, _black.albedo_color, Vector3(0, 1.32, -0.85))
	tin.cylinder(0.18, 0.18, 0.05, _brass.albedo_color, Vector3(0, 1.53, -0.85), Vector3.ZERO, TinMesh.Finish.METAL)

	# Führerhaus
	tin.box(Vector3(0.92, 0.95, 0.75), _red.albedo_color, Vector3(0, 0.88, 0.75))
	Shapes.box(body, Vector3(0.94, 0.3, 0.4), _window, Vector3(0, 1.08, 0.75))
	tin.box(Vector3(1.08, 0.07, 0.98), _black.albedo_color, Vector3(0, 1.39, 0.75))

	tin.build(body)
	_key = Figures.key().build(body)
	_key.position = Vector3(0, 1.16, -0.12)
	_build_steam(body)

	for z: float in [-wheelbase / 2.0, wheelbase / 2.0]:
		_add_axle(body, Vector3(0, WHEEL_RADIUS, z), _red)
	return body


func _build_steam(body: Node3D) -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.13
	puff.height = 0.26
	puff.radial_segments = 14
	puff.rings = 7
	puff.material = Shapes.tin(Color(0.9, 0.87, 0.82), 0.1, 0.5)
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
	var green: StandardMaterial3D = _green.duplicate()
	var cream: StandardMaterial3D = _cream.duplicate()
	var brass: StandardMaterial3D = _brass.duplicate()
	var window: StandardMaterial3D = _window.duplicate()
	_fading = [green, cream, brass, window]

	tin.box(Vector3(0.95, 0.1, 2.75), _black.albedo_color, Vector3(0, WAGON_FLOOR - 0.05, 0))
	for side: float in [-1.0, 1.0]:
		var x := side * 0.445
		tin.box(Vector3(0.03, 0.1, WAGON_LENGTH), _green.albedo_color, Vector3(x, 0.51, 0))
		tin.box(Vector3(0.05, 0.03, WAGON_LENGTH + 0.03), _brass.albedo_color, Vector3(x, 0.565, 0), Vector3.ZERO, TinMesh.Finish.METAL)
		_add_wall(tin if side < 0.0 else null, Vector3(0.03, 0.31, WAGON_LENGTH), green, Vector3(x, 0.725, 0))
		_add_wall(tin if side < 0.0 else null, Vector3(0.05, 0.04, WAGON_LENGTH + 0.03), brass, Vector3(x, 0.88, 0))
		_add_wall(tin if side < 0.0 else null, Vector3(0.03, 0.06, WAGON_LENGTH), cream, Vector3(x, 0.93, 0))
		_add_wall(tin if side < 0.0 else null, Vector3(0.03, 0.08, WAGON_LENGTH), cream, Vector3(x, 1.28, 0))
		for i in 6:
			var outer := i == 0 or i == 5
			_add_wall(tin if side < 0.0 else null, Vector3(0.03, 0.28, 0.175 if outer else 0.2), cream, Vector3(x, 1.1, (i - 2.5) * (0.495 if outer else 0.5)))
		for i in 5:
			_panes.append(Shapes.box(body, Vector3(0.012, 0.28, 0.3), window, Vector3(x, 1.1, (i - 2) * 0.5)))
	for end: float in [-1.0, 1.0]:
		tin.box(Vector3(0.9, 0.42, 0.03), _green.albedo_color, Vector3(0, 0.67, end * (WAGON_LENGTH / 2.0 - 0.015)))
		tin.box(Vector3(0.9, 0.44, 0.03), _cream.albedo_color, Vector3(0, 1.1, end * (WAGON_LENGTH / 2.0 - 0.015)))
	var barrel := Shapes.cylinder(_roof, 0.52, 2.85, green, Vector3(0, 1.32, 0), Vector3(90, 0, 0))
	barrel.scale = Vector3(1.0, 1.0, 0.36)  # flache Tonne

	tin.build(body)

	stage.interior = _build_interior(body)
	for i in 2:
		var bogie := Node3D.new()
		add_child(bogie)
		_bogies.append(bogie)
		Shapes.box(bogie, Vector3(0.5, 0.12, 0.7), _black, Vector3(0, 0.27, 0))
		for z: float in [-0.24, 0.24]:
			_add_axle(bogie, Vector3(0, WHEEL_RADIUS, z), _steel)
	assert(wheelbase < WAGON_LENGTH)
	return body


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
	var wood := Color(0.42, 0.21, 0.1)
	var room := TinMesh.new()
	room.box(Vector3(half * 2.0, 0.04, 3.1), Color(0.5, 0.36, 0.24), Vector3(0, 0.02, 0))
	room.box(Vector3(half * 2.0, 0.02, 1.15), Color(0.45, 0.09, 0.09), Vector3(0, 0.05, 0.75))
	for z: float in [0.22, 1.28]:
		room.box(Vector3(half * 2.0, 0.022, 0.05), Figures.GOLD, Vector3(0, 0.052, z))
	for i in 9:
		room.box(Vector3(0.2, 0.022, 0.2), Figures.GOLD, Vector3((i - 4) * 1.02, 0.053, 0.75), Vector3(0, 45, 0))
	room.box(Vector3(half * 2.0, 1.4, 0.04), wood, Vector3(0, 0.72, -1.5))
	room.box(Vector3(half * 2.0, 0.07, 0.08), Figures.GOLD, Vector3(0, 1.44, -1.49), Vector3.ZERO, TinMesh.Finish.METAL)
	for side: float in [-1.0, 1.0]:
		room.box(Vector3(0.04, 1.4, 3.0), wood, Vector3(side * half, 0.72, 0))
	room.box(Vector3(0.05, 1.95, 0.95), wood.darkened(0.4), Vector3(half - 0.02, 1.0, 0.75))
	room.sphere(0.05, Figures.GOLD, Vector3(half - 0.07, 0.95, 0.42), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL)
	room.build(interior)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 4.2, 2.2)
	lamp.light_color = Color(1.0, 0.86, 0.66)
	lamp.light_energy = 0.4
	lamp.light_specular = 0.2
	lamp.omni_range = 3.2
	lamp.omni_attenuation = 0.8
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


func _add_axle(parent: Node3D, position: Vector3, wheel_material: Material) -> void:
	var axle := Node3D.new()
	axle.position = position
	parent.add_child(axle)
	_axles.append(axle)
	Shapes.cylinder(axle, 0.04, GAUGE + 0.2, _steel, Vector3.ZERO, Vector3(0, 0, 90))
	for side: float in [-1.0, 1.0]:
		var x := side * GAUGE / 2.0
		Shapes.cylinder(axle, WHEEL_RADIUS, 0.08, wheel_material, Vector3(x, 0, 0), Vector3(0, 0, 90))
		# Außermittiger Zapfen, damit man das Rollen sieht.
		Shapes.cylinder(axle, 0.035, 0.05, _brass, Vector3(x + side * 0.05, 0.11, 0), Vector3(0, 0, 90))
