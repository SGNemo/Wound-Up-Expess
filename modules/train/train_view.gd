extends ModuleView
## Gleis, Lok und Waggon. In Fahrzeugkoordinaten zeigt -Z nach vorn.

const RAIL_TOP := 0.2
const GAUGE := 0.7
const WHEEL_RADIUS := 0.2
const COUPLER_OVERHANG := 0.62  ## vom Drehpunkt bis zum Kupplungshaken
const COUPLER_HEIGHT := 0.3
const SLEEPER_SPACING := 0.62

var _sim: TrainSim
var _bodies: Array[Node3D] = []
var _bogies: Array[Node3D] = []
var _axles: Array[Node3D] = []
var _key: Node3D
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
	_build_track()
	_bodies = [_build_locomotive(TrainSim.WHEELBASES[0]), _build_wagon(TrainSim.WHEELBASES[1])]
	_drawbar = Node3D.new()
	add_child(_drawbar)
	Shapes.box(_drawbar, Vector3(0.09, 0.05, 1.0), _steel, Vector3(0, 0, -0.5))
	refresh()


func refresh() -> void:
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
	_key.rotation.y = -_sim.key_angle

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
	Shapes.box(body, Vector3(0.95, 0.14, 2.45), _black, Vector3(0, 0.32, 0))
	Shapes.box(body, Vector3(0.99, 0.05, 2.49), _brass, Vector3(0, 0.39, 0))
	Shapes.box(body, Vector3(1.0, 0.18, 0.08), _red, Vector3(0, 0.3, -1.25))
	for x: float in [-0.32, 0.32]:
		Shapes.cylinder(body, 0.09, 0.1, _steel, Vector3(x, 0.3, -1.33), Vector3(90, 0, 0))

	# Kessel mit Messingringen
	Shapes.cylinder(body, 0.4, 1.55, _red, Vector3(0, 0.8, -0.35), Vector3(90, 0, 0))
	for z: float in [-1.06, -0.6, 0.1]:
		Shapes.cylinder(body, 0.415, 0.05, _brass, Vector3(0, 0.8, z), Vector3(90, 0, 0))
	Shapes.cylinder(body, 0.34, 0.06, _black, Vector3(0, 0.8, -1.14), Vector3(90, 0, 0))
	Shapes.cylinder(body, 0.1, 0.08, _window, Vector3(0, 0.8, -1.18), Vector3(90, 0, 0))
	Shapes.cylinder(body, 0.11, 0.4, _black, Vector3(0, 1.32, -0.85), Vector3.ZERO, 0.17)
	Shapes.cylinder(body, 0.18, 0.05, _brass, Vector3(0, 1.53, -0.85))

	# Führerhaus
	Shapes.box(body, Vector3(0.92, 0.95, 0.75), _red, Vector3(0, 0.88, 0.75))
	Shapes.box(body, Vector3(0.94, 0.3, 0.4), _window, Vector3(0, 1.08, 0.75))
	Shapes.box(body, Vector3(1.08, 0.07, 0.98), _black, Vector3(0, 1.39, 0.75))

	_key = _build_key()
	_key.position = Vector3(0, 1.16, -0.12)
	body.add_child(_key)

	for z: float in [-wheelbase / 2.0, wheelbase / 2.0]:
		_add_axle(body, Vector3(0, WHEEL_RADIUS, z), _red)
	return body


func _build_key() -> Node3D:
	var key := Node3D.new()
	Shapes.cylinder(key, 0.055, 0.42, _brass, Vector3(0, 0.18, 0))
	Shapes.cylinder(key, 0.12, 0.06, _brass, Vector3(0, 0.06, 0))
	for side: float in [-1.0, 1.0]:
		Shapes.torus(key, 0.12, 0.24, _brass, Vector3(side * 0.22, 0.52, 0), Vector3(90, 0, 0))
	return key


func _build_wagon(wheelbase: float) -> Node3D:
	var body := Node3D.new()
	add_child(body)
	Shapes.box(body, Vector3(0.95, 0.1, 2.75), _black, Vector3(0, 0.42, 0))
	Shapes.box(body, Vector3(0.92, 0.42, 2.65), _green, Vector3(0, 0.67, 0))
	Shapes.box(body, Vector3(0.95, 0.04, 2.68), _brass, Vector3(0, 0.88, 0))
	Shapes.box(body, Vector3(0.9, 0.44, 2.62), _cream, Vector3(0, 1.1, 0))
	for i in 5:
		Shapes.box(body, Vector3(0.93, 0.28, 0.3), _window, Vector3(0, 1.1, -1.0 + i * 0.5))
	var roof := Shapes.cylinder(body, 0.52, 2.85, _green, Vector3(0, 1.32, 0), Vector3(90, 0, 0))
	roof.scale = Vector3(1.0, 1.0, 0.36)  # flache Tonne
	for i in 2:
		var bogie := Node3D.new()
		add_child(bogie)
		_bogies.append(bogie)
		Shapes.box(bogie, Vector3(0.5, 0.12, 0.7), _black, Vector3(0, 0.27, 0))
		for z: float in [-0.24, 0.24]:
			_add_axle(bogie, Vector3(0, WHEEL_RADIUS, z), _steel)
	assert(wheelbase < 2.65)
	return body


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
