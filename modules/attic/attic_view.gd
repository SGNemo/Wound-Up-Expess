extends ModuleView
## Dachbodenecke: Dielen, zwei Wände, Dachschräge, Kram, Licht und Kamera.

const BACK_Z := -5.6
const LEFT_X := -8.6
const EXTENT := 22.0

var _wood := Shapes.matte(Color(0.3, 0.17, 0.09))
var _dark_wood := Shapes.matte(Color(0.16, 0.09, 0.05))
var _plaster := Shapes.matte(Color(0.5, 0.38, 0.27))


func setup(_sim: SimModule) -> void:
	_build_room()
	_build_clutter()
	_build_light()
	var camera := Camera3D.new()
	camera.fov = 34.0
	camera.look_at_from_position(Vector3(6.2, 8.2, 13.6), Vector3(-0.5, 0.35, -0.3))
	add_child(camera)


func _build_room() -> void:
	_build_floor()
	var center_x := LEFT_X + EXTENT / 2.0
	var center_z := BACK_Z + EXTENT / 2.0
	# Kniestock hinten, darüber die Dachschräge mit Sparren
	Shapes.box(self, Vector3(EXTENT, 2.4, 0.2), _plaster, Vector3(center_x, 1.2, BACK_Z - 0.1))
	Shapes.box(self, Vector3(EXTENT, 0.25, 0.3), _dark_wood, Vector3(center_x, 2.4, BACK_Z))
	var slope := Node3D.new()
	slope.position = Vector3(0, 2.4, BACK_Z)
	slope.rotation_degrees.x = 45.0
	add_child(slope)
	Shapes.box(slope, Vector3(EXTENT, 9.0, 0.1), _wood, Vector3(center_x, 4.5, -0.15))
	for i in 7:
		Shapes.box(slope, Vector3(0.28, 9.0, 0.3), _dark_wood, Vector3(LEFT_X + 1.2 + i * 2.6, 4.5, 0.0))
	# Giebelwand links mit rundem Fenster
	Shapes.box(self, Vector3(0.2, 10.0, EXTENT), _plaster, Vector3(LEFT_X - 0.1, 5.0, center_z))
	Shapes.cylinder(self, 0.95, 0.1, _dark_wood, Vector3(LEFT_X, 2.9, -1.2), Vector3(0, 0, 90))
	Shapes.cylinder(self, 0.8, 0.14, Shapes.glowing(Color(1.0, 0.8, 0.55), 1.1), Vector3(LEFT_X, 2.9, -1.2), Vector3(0, 0, 90))
	Shapes.box(self, Vector3(0.2, 1.6, 0.08), _dark_wood, Vector3(LEFT_X, 2.9, -1.2))
	Shapes.box(self, Vector3(0.2, 0.08, 1.6), _dark_wood, Vector3(LEFT_X, 2.9, -1.2))


## Alle Dielen in einem Zeichenaufruf, jede leicht anders gefärbt.
func _build_floor() -> void:
	var width := 0.9
	var material := Shapes.tin(Color.WHITE, 0.0, 0.6)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var plank := BoxMesh.new()
	plank.size = Vector3(EXTENT, 0.1, width - 0.03)
	plank.material = material
	var planks := MultiMesh.new()
	planks.transform_format = MultiMesh.TRANSFORM_3D
	planks.use_colors = true
	planks.mesh = plank
	planks.instance_count = ceili(EXTENT / width)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for i in planks.instance_count:
		planks.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(LEFT_X + EXTENT / 2.0, -0.05, BACK_Z + (i + 0.5) * width)))
		planks.set_instance_color(i, Color(0.36, 0.2, 0.1).darkened(random.randf_range(0.0, 0.35)))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = planks
	add_child(instance)
	Shapes.box(self, Vector3(EXTENT, 0.02, EXTENT), _dark_wood, Vector3(LEFT_X + EXTENT / 2.0, -0.09, BACK_Z + EXTENT / 2.0))


func _build_clutter() -> void:
	var brass := Shapes.tin(Color(0.7, 0.48, 0.2), 0.9, 0.35)
	var leather := Shapes.tin(Color(0.22, 0.09, 0.05), 0.0, 0.5)
	# Truhe
	var chest := _group(Vector3(-6.7, 0, -4.4), 12.0)
	Shapes.box(chest, Vector3(2.4, 1.1, 1.3), leather, Vector3(0, 0.55, 0))
	Shapes.cylinder(chest, 0.65, 2.4, leather, Vector3(0, 1.1, 0), Vector3(0, 0, 90))
	for x: float in [-0.8, 0.8]:
		Shapes.box(chest, Vector3(0.14, 1.12, 1.34), brass, Vector3(x, 0.56, 0))
		Shapes.cylinder(chest, 0.67, 0.14, brass, Vector3(x, 1.1, 0), Vector3(0, 0, 90))
	# Kisten
	var crates := _group(Vector3(1.9, 0, -4.7), -8.0)
	Shapes.box(crates, Vector3(1.5, 1.3, 1.2), _wood, Vector3(0, 0.65, 0))
	Shapes.box(crates, Vector3(1.0, 0.9, 0.9), _dark_wood, Vector3(0.1, 1.75, 0), Vector3(0, 20, 0))
	# Bücherstapel in der Mitte des Ovals
	var books := _group(Vector3(-1.4, 0, -0.3), 25.0)
	var colors: Array[Color] = [Color(0.12, 0.2, 0.32), Color(0.42, 0.11, 0.08), Color(0.48, 0.34, 0.13)]
	for i in colors.size():
		Shapes.box(books, Vector3(1.7 - i * 0.2, 0.24, 1.2 - i * 0.1), Shapes.matte(colors[i]), Vector3(0, 0.12 + i * 0.24, 0), Vector3(0, i * 14.0, 0))
	# Bauklötze und Ball
	Shapes.box(self, Vector3.ONE * 0.6, Shapes.matte(Color(0.65, 0.42, 0.1)), Vector3(1.3, 0.3, 0.5), Vector3(0, 30, 0))
	Shapes.box(self, Vector3.ONE * 0.6, Shapes.matte(Color(0.13, 0.3, 0.33)), Vector3(2.1, 0.3, 0.1), Vector3(0, -15, 0))
	var ball := SphereMesh.new()
	ball.radius = 0.55
	ball.height = 1.1
	Shapes.add_mesh(self, ball, Shapes.tin(Color(0.6, 0.12, 0.06), 0.0, 0.35), Vector3(-7.2, 0.55, 1.8))


func _group(at: Vector3, turn: float) -> Node3D:
	var group := Node3D.new()
	group.position = at
	group.rotation_degrees.y = turn
	add_child(group)
	return group


func _build_light() -> void:
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(1.0, 9.0, 2.5)
	lamp.rotation_degrees = Vector3(-90, 0, 0)
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 9.0
	lamp.spot_range = 20.0
	lamp.spot_angle = 58.0
	lamp.spot_attenuation = 1.0
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.5
	lamp.shadow_bias = 0.12
	lamp.shadow_normal_bias = 3.0
	add_child(lamp)

	# Warmer Schein vom Giebelfenster, ohne Schatten
	var glow := OmniLight3D.new()
	glow.position = Vector3(LEFT_X + 1.4, 3.0, -1.0)
	glow.light_color = Color(1.0, 0.78, 0.55)
	glow.light_energy = 1.6
	glow.omni_range = 9.0
	add_child(glow)

	var shader := ShaderMaterial.new()
	shader.shader = preload("res://modules/attic/room_reflection.gdshader")
	var sky := Sky.new()
	sky.sky_material = shader
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.03, 0.02, 0.015)
	environment.sky = sky
	# Grundlicht als Farbe statt aus dem Himmel: sonst ist Compatibility viel dunkler als Forward+.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.6, 0.48)
	environment.ambient_light_energy = 0.55
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
