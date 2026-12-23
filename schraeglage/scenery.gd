extends Node3D
## Das Haus, durch das der Zug fährt: Gleis, Dielen, Lampen und haushohe Möbel, die vorbeiziehen.
## In der Kurve schwenkt alles zur Seite.

const SLEEPERS := 64
const SPACING := 1.6
const PACE := 9.0  ## so viele Meter sind eine Sekunde bei Tempo 1
const MODELS: Array[Array] = [
	["vintage_grandfather_clock_01", 1.2], ["gothiccabinet_01", 1.1], ["woodenchair_01", 1.2], ["vintage_suitcase_01", 1.7],
	["wooden_bookshelf_worn", 1.2], ["rockingchair_01", 1.6], ["vintage_oil_lamp", 1.8], ["wooden_crate_01", 1.6],
	["spinning_wheel_01", 1.5], ["vintage_radio_transceiver", 1.8], ["classicnightstand_01", 1.6], ["ornate_mirror_01", 1.8],
]

var _sleepers := MultiMesh.new()
var _posts := MultiMesh.new()
var _lamps := MultiMesh.new()
var _rails: Array[MultiMesh] = []
var _giants: Array[Node3D] = []
var _floor: MeshInstance3D


func _ready() -> void:
	var wood := Shapes.matte(Color(0.3, 0.21, 0.14))
	_sleepers = _many(Vector3(3.6, 0.14, 0.5), SLEEPERS, wood)
	for i in 2:
		_rails.append(_many(Vector3(0.12, 0.16, SPACING * 1.05), SLEEPERS, Shapes.tin(Color(0.55, 0.5, 0.45), 0.7, 0.35)))
	_posts = _many(Vector3(0.16, 4.6, 0.16), 30, Shapes.tin(Color(0.26, 0.23, 0.2), 0.5, 0.6))
	_lamps = _many(Vector3(0.3, 0.3, 0.3), 30, Shapes.glowing(Color(1.0, 0.6, 0.25), 3.0))
	var boards := PlaneMesh.new()
	boards.size = Vector2(260, 260)
	_floor = MeshInstance3D.new()
	_floor.mesh = boards
	_floor.position = Vector3(0, -1.75, -110)
	var stripes := ShaderMaterial.new()
	stripes.shader = preload("floor.gdshader")
	stripes.set_shader_parameter("surfaces", Patina.SURFACES)
	_floor.material_override = stripes
	add_child(_floor)
	for i in MODELS.size():
		var pile := Furniture.new()
		pile.put(MODELS[i][0], Vector3.ZERO, [20.0, -30.0, 160.0, 65.0][i % 4], MODELS[i][1])
		var giant := Node3D.new()
		pile.build(giant)
		add_child(giant)
		_giants.append(giant)


func show_way(route: RefCounted, way: float, dark: float) -> void:
	var gone := way * PACE
	(_floor.material_override as ShaderMaterial).set_shader_parameter("gone", gone)
	var offset := fmod(gone, SPACING)
	var x := 0.0
	var turn := 0.0
	var post := 0
	var places: Array[Transform3D] = []
	for i in SLEEPERS:
		var ahead := i * SPACING - offset + 3.0
		turn -= route.bend(way + ahead / PACE) * 0.026  # was nach rechts rutscht, liegt in einer Linkskurve
		x += turn * SPACING
		var basis := Basis(Vector3.UP, -turn)
		var here := Transform3D(basis, Vector3(x, -1.6, -ahead))
		places.append(here)
		_sleepers.set_instance_transform(i, here)
		for rail in 2:
			_rails[rail].set_instance_transform(i, here.translated_local(Vector3([-1.1, 1.1][rail], 0.14, 0)))
		if (int(floorf(gone / SPACING)) + i) % 6 == 0 and post < 29:
			for side: float in [-1.0, 1.0]:
				_posts.set_instance_transform(post, here.translated_local(Vector3(side * 5.4, 2.1, 0)))
				_lamps.set_instance_transform(post, here.translated_local(Vector3(side * 5.0, 4.3, 0)))
				post += 1
	for i in range(post, 30):
		_posts.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -90, 0)))
		_lamps.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -90, 0)))
	var ring := _giants.size() * 11.0
	for i in _giants.size():
		var ahead := fposmod(i * 11.0 - gone, ring) + 13.0
		var at := mini(int(ahead / SPACING), SLEEPERS - 1)
		var side := 1.0 if i % 2 else -1.0
		_giants[i].transform = places[at].translated_local(Vector3(side * (15.0 + i % 3 * 3.0), -0.15, int(ahead / SPACING) * SPACING - ahead))
		_giants[i].visible = dark < 0.5 and ahead < SLEEPERS * SPACING


func _many(size: Vector3, count: int, material: Material) -> MultiMesh:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = box
	many.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-150, -60, -200), Vector3(300, 90, 220))
	add_child(node)
	return many
