extends ModuleView
## Dachbodenecke: Dielen, zwei Wände, Dachschräge, Kram, Licht und Kamera.

## Hinter dem Gleis bleibt Platz für die Kamera, wenn sie dem Waggon folgt.
const BACK_Z := -9.0
const LEFT_X := -11.6
const EXTENT := 29.0

var _wood := Shapes.matte(Color(0.13, 0.085, 0.08))
var _dark_wood := Shapes.matte(Color(0.06, 0.04, 0.045))
var _plaster := Shapes.matte(Color(0.2, 0.16, 0.19))


func setup(_sim: SimModule) -> void:
	_build_room()
	_build_clutter()
	_build_light()
	stage.room_from = Vector3(6.6, 8.6, 15.4)
	stage.room_at = Vector3(-0.5, 0.35, -0.3)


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
	for i in 9:
		Shapes.box(slope, Vector3(0.28, 9.0, 0.3), _dark_wood, Vector3(LEFT_X + 1.2 + i * 2.6, 4.5, 0.0))
	_build_skylight(slope)
	# Giebelwand links mit rundem Fenster
	Shapes.box(self, Vector3(0.2, 10.0, EXTENT), _plaster, Vector3(LEFT_X - 0.1, 5.0, center_z))
	Shapes.cylinder(self, 0.95, 0.1, _dark_wood, Vector3(LEFT_X, 3.3, -0.6), Vector3(0, 0, 90))
	Shapes.cylinder(self, 0.8, 0.14, Shapes.glowing(Color(0.42, 0.52, 0.85), 0.8), Vector3(LEFT_X, 3.3, -0.6), Vector3(0, 0, 90))
	Shapes.box(self, Vector3(0.2, 1.6, 0.08), _dark_wood, Vector3(LEFT_X, 3.3, -0.6))
	Shapes.box(self, Vector3(0.2, 0.08, 1.6), _dark_wood, Vector3(LEFT_X, 3.3, -0.6))


## Alle Dielen in einem Zeichenaufruf, jede leicht anders gefärbt.
func _build_floor() -> void:
	var width := 0.9
	var material := Shapes.tin(Color.WHITE, 0.0, 0.45)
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
		planks.set_instance_color(i, Color(0.17, 0.1, 0.085).darkened(random.randf_range(0.0, 0.35)))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = planks
	add_child(instance)
	Shapes.box(self, Vector3(EXTENT, 0.02, EXTENT), _dark_wood, Vector3(LEFT_X + EXTENT / 2.0, -0.09, BACK_Z + EXTENT / 2.0))


## Dachluke mit Mondlicht.
func _build_skylight(slope: Node3D) -> void:
	var at := Vector3(-8.0, 2.1, 0.0)
	Shapes.box(slope, Vector3(2.0, 2.3, 0.24), _dark_wood, at)
	Shapes.box(slope, Vector3(1.7, 2.0, 0.28), Shapes.glowing(Color(0.5, 0.66, 0.95), 0.9), at)
	Shapes.box(slope, Vector3(0.1, 2.0, 0.34), _dark_wood, at)
	Shapes.box(slope, Vector3(1.7, 0.1, 0.34), _dark_wood, at)


## Drei Halte am Gleis, dazu Kram. Hohes steht nur dort, wo es der Kamera am
## Waggon nicht im Weg ist: innen im Oval oder mit Abstand dahinter.
func _build_clutter() -> void:
	_build_suitcase(Vector3(-1.2, 0, 0.5))
	_build_rocking_horse(Vector3(4.6, 0, -7.5))
	_build_ladder(Vector3(-9.7, 0, -6.8))
	_build_sign("Reisekoffer", Vector3(-4.6, 0, 2.1))
	_build_sign("Schaukelpferd", Vector3(1.4, 0, -2.3))
	_build_sign("Dachluke", Vector3(-5.6, 0, -1.2))

	var crates := _group(Vector3(-1.2, 0, -7.6), -8.0)
	Shapes.box(crates, Vector3(1.5, 1.3, 1.2), _wood, Vector3(0, 0.65, 0))
	Shapes.box(crates, Vector3(1.0, 0.9, 0.9), _dark_wood, Vector3(0.1, 1.75, 0), Vector3(0, 20, 0))
	var books := _group(Vector3(2.9, 0, -0.5), 25.0)
	var colors: Array[Color] = [Color(0.05, 0.07, 0.13), Color(0.2, 0.03, 0.05), Color(0.2, 0.13, 0.06)]
	for i in colors.size():
		Shapes.box(books, Vector3(1.7 - i * 0.2, 0.24, 1.2 - i * 0.1), Shapes.matte(colors[i]), Vector3(0, 0.12 + i * 0.24, 0), Vector3(0, i * 14.0, 0))
	Shapes.box(self, Vector3.ONE * 0.6, Shapes.matte(Color(0.28, 0.17, 0.05)), Vector3(2.6, 0.3, 1.3), Vector3(0, 30, 0))
	Shapes.box(self, Vector3.ONE * 0.6, Shapes.matte(Color(0.06, 0.12, 0.15)), Vector3(3.5, 0.3, 1.0), Vector3(0, -15, 0))
	var ball := SphereMesh.new()
	ball.radius = 0.55
	ball.height = 1.1
	Shapes.add_mesh(self, ball, Shapes.tin(Color(0.25, 0.02, 0.05), 0.3, 0.3), Vector3(-9.2, 0.55, 3.0))


## Aufgeklappter Koffer, Start und Ziel der Rundstrecke.
func _build_suitcase(at: Vector3) -> void:
	var leather := Color(0.2, 0.085, 0.045)
	var lining := Color(0.25, 0.02, 0.06)
	var brass := Color(0.85, 0.6, 0.25)
	var suitcase := TinMesh.new()
	suitcase.box(Vector3(2.3, 0.55, 1.2), leather, Vector3(0, 0.275, 0))
	suitcase.box(Vector3(2.1, 0.02, 1.0), lining, Vector3(0, 0.56, 0))
	suitcase.box(Vector3(2.3, 1.2, 0.22), leather, Vector3(0, 1.1, -0.8), Vector3(-18, 0, 0))
	suitcase.box(Vector3(2.1, 1.0, 0.03), lining, Vector3(0, 1.14, -0.68), Vector3(-18, 0, 0))
	for x: float in [-1.0, 1.0]:
		suitcase.box(Vector3(0.36, 0.57, 0.3), brass, Vector3(x, 0.28, 0.46), Vector3.ZERO, TinMesh.Finish.METAL)
	for x: float in [-0.55, 0.55]:
		suitcase.box(Vector3(0.14, 0.58, 1.22), leather.darkened(0.4), Vector3(x, 0.27, 0))
	suitcase.ring(0.13, 0.19, brass, Vector3(0, 0.3, 0.62), Vector3(90, 0, 0))
	suitcase.build(self, at, 6.0)


func _build_rocking_horse(at: Vector3) -> void:
	var coat := Color(0.1, 0.08, 0.09)
	var mane := Color(0.6, 0.42, 0.2)
	var red := Color(0.3, 0.02, 0.06)
	var horse := TinMesh.new()
	for z: float in [-0.32, 0.32]:
		# Kufe aus kurzen Stücken auf einem Kreisbogen
		for i in 9:
			var angle := (i - 4) * 0.13
			horse.box(Vector3(0.4, 0.1, 0.12), red, Vector3(sin(angle) * 2.6, 2.65 - cos(angle) * 2.6, z), Vector3(0, 0, rad_to_deg(angle)))
		for x: float in [-0.5, 0.5]:
			horse.cylinder(0.08, 0.13, 0.85, coat, Vector3(x * 1.15, 0.6, z * 0.85), Vector3(0, 0, x * 26))
	horse.sphere(0.42, coat, Vector3(0, 1.15, 0), Vector3(1.6, 0.9, 0.85))
	horse.cylinder(0.3, 0.19, 0.85, coat, Vector3(0.68, 1.6, 0), Vector3(0, 0, -32))
	horse.sphere(0.23, coat, Vector3(1.05, 1.95, 0), Vector3(1.55, 0.9, 0.85), Vector3(0, 0, -28))
	horse.sphere(0.035, Figures.BLACK, Vector3(1.08, 2.04, 0.18))
	for i in 5:
		horse.sphere(0.13, mane, Vector3(0.42 + i * 0.11, 1.5 + i * 0.15, 0), Vector3(1, 1.2, 0.6))
	horse.cylinder(0.05, 0.12, 0.6, mane, Vector3(-0.78, 1.05, 0), Vector3(0, 0, -28))
	horse.box(Vector3(0.55, 0.1, 0.72), red, Vector3(-0.05, 1.52, 0))
	horse.build(self, at, -18.0)


func _build_ladder(at: Vector3) -> void:
	var ladder := TinMesh.new()
	var wood := Color(0.5, 0.31, 0.16)
	for x: float in [-0.42, 0.42]:
		ladder.box(Vector3(0.1, 5.2, 0.1), wood, Vector3(x, 2.5, -1.0), Vector3(-22, 0, 0))
	for i in 9:
		ladder.box(Vector3(0.84, 0.07, 0.07), wood.lightened(0.1), Vector3(0, 0.35 + i * 0.52, -0.13 - i * 0.21))
	ladder.build(self, at + Vector3(0.6, 0, 0.6))


func _build_sign(text: String, at: Vector3) -> void:
	var sign := _group(at, 22.0)
	var width := 0.5 + text.length() * 0.125
	TinMesh.new() \
		.cylinder(0.05, 0.05, 0.9, Figures.GOLD, Vector3(0, 0.45, 0)) \
		.box(Vector3(width, 0.38, 0.07), Color(0.04, 0.03, 0.045), Vector3(0, 1.05, 0)) \
		.box(Vector3(width + 0.07, 0.45, 0.04), Figures.GOLD, Vector3(0, 1.05, -0.01), Vector3.ZERO, TinMesh.Finish.METAL) \
		.build(sign)
	var label := Label3D.new()
	label.text = text
	label.font = Hud.FONT
	label.font_size = 64
	label.pixel_size = 0.004
	label.outline_size = 0
	label.modulate = Hud.GOLD
	label.position = Vector3(0, 1.05, 0.045)
	sign.add_child(label)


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
	lamp.light_color = Color(1.0, 0.68, 0.42)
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
	glow.light_color = Color(0.5, 0.6, 1.0)
	glow.light_energy = 1.6
	glow.omni_range = 9.0
	add_child(glow)

	# Mondlicht aus der Dachluke
	var moon := SpotLight3D.new()
	moon.look_at_from_position(Vector3(-7.6, 5.8, -7.0), Vector3(-6.8, 0, -2.6))
	moon.light_color = Color(0.55, 0.7, 1.0)
	moon.light_energy = 3.0
	moon.spot_range = 9.0
	moon.spot_angle = 26.0
	add_child(moon)

	var shader := ShaderMaterial.new()
	shader.shader = preload("res://modules/attic/room_reflection.gdshader")
	var sky := Sky.new()
	sky.sky_material = shader
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.015, 0.012, 0.025)
	environment.sky = sky
	# Grundlicht als Farbe statt aus dem Himmel: sonst ist Compatibility viel dunkler als Forward+.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.52, 0.72)
	environment.ambient_light_energy = 0.55
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
