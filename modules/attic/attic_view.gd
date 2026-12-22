extends ModuleView
## Dachbodenecke: morsche Dielen, zwei Wände, Dachschräge, vergessener Kram, Qualm und Licht.
## Der Zug ist handgroß, darum ist hier alles andere riesig.

## Hinter dem Gleis bleibt Platz für die Kamera, wenn sie dem Waggon folgt.
const BACK_Z := -9.0
const LEFT_X := -11.6
const EXTENT := 29.0
const STOVE := Vector3(2.7, 0, -0.9)
const LAMP := Vector3(5.1, 0, 0.9)

const WOOD := Color(0.36, 0.26, 0.2)
const BEAM := Color(0.24, 0.165, 0.125)
const PLASTER := Color(0.31, 0.26, 0.23)

const Finish := TinMesh.Finish

var _haze: Haze
var _environment := Environment.new()


func setup(_sim: SimModule) -> void:
	var room := TinMesh.new()
	_build_room(room)
	_build_clutter(room)
	room.build(self, Vector3.ZERO, 0.0, Patina.Use.HOUSE)
	_build_light()
	var puffs := []
	for i in 7:
		puffs.append([Vector3(-9.0 + i * 3.3, 1.6 + 0.9 * sin(i * 2.3), -6.4 + 0.8 * sin(i * 1.3)), 6.0 + sin(i * 1.9), 0.42])
	for i in 4:
		puffs.append([Vector3(-6.0 + i * 4.2, 5.4 + 0.6 * sin(i * 2.0), -5.6), 7.5, 0.34])
	for i in 3:
		puffs.append([STOVE + Vector3(-0.05, 3.6, -0.1), 1.6, 0.9, 0.07])
	_haze = Haze.new(puffs, Color(0.42, 0.36, 0.31))
	add_child(_haze)
	stage.room_from = Vector3(6.6, 8.0, 15.4)
	stage.room_at = Vector3(-0.5, 0.7, -0.3)


func refresh(delta: float) -> void:
	# Das kleine Fenster läuft nebenbei: ohne Leuchten und mit stehendem Dunst.
	_environment.glow_enabled = not stage.small
	if not stage.small and maxf(stage.openness, stage.back_openness) < 1.0:
		_haze.advance(delta)


func _build_room(room: TinMesh) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var center_x := LEFT_X + EXTENT / 2.0
	var center_z := BACK_Z + EXTENT / 2.0
	var width := 0.9
	for i in ceili(EXTENT / width):
		var from := LEFT_X - random.randf_range(0.0, 6.0)
		while from < LEFT_X + EXTENT:
			var to := from + random.randf_range(7.0, 13.0)
			room.box(Vector3(to - from - 0.04, 0.1, width - 0.04), WOOD.darkened(random.randf_range(0.0, 0.4)), Vector3((from + to) / 2.0, -0.05 - random.randf_range(0.0, 0.025), BACK_Z + (i + 0.5) * width), Vector3(random.randf_range(-0.4, 0.4), 0, 0), Finish.WOOD)
			from = to
	room.box(Vector3(EXTENT, 0.02, EXTENT), Figures.SOOT, Vector3(center_x, -0.16, center_z), Vector3.ZERO, Finish.PLAIN)
	# Kniestock hinten, darüber die Dachschräge mit Sparren
	room.box(Vector3(EXTENT, 2.4, 0.2), PLASTER, Vector3(center_x, 1.2, BACK_Z - 0.1), Vector3.ZERO, Finish.CLOTH)
	room.box(Vector3(EXTENT, 0.3, 0.34), BEAM, Vector3(center_x, 2.4, BACK_Z), Vector3.ZERO, Finish.WOOD)
	var slope := TinMesh.new()
	for i in 10:
		slope.box(Vector3(EXTENT, 0.86, 0.1), WOOD.darkened(random.randf_range(0.1, 0.45)), Vector3(center_x, 0.45 + i * 0.9, -0.15), Vector3(0, 0, random.randf_range(-0.15, 0.15)), Finish.WOOD)
	for i in 9:
		slope.box(Vector3(0.3, 9.0, 0.34), BEAM, Vector3(LEFT_X + 1.2 + i * 2.6, 4.5, 0.0), Vector3.ZERO, Finish.WOOD)
	# Dachluke, durch die der Mond scheint
	var hatch := Vector3(-8.0, 2.1, 0.0)
	slope.box(Vector3(2.0, 2.3, 0.24), BEAM, hatch, Vector3.ZERO, Finish.WOOD)
	slope.box(Vector3(1.7, 2.0, 0.28), Color(0.26, 0.36, 0.52), hatch, Vector3.ZERO, Finish.GLOW)
	slope.box(Vector3(0.1, 2.0, 0.34), BEAM, hatch, Vector3.ZERO, Finish.WOOD)
	slope.box(Vector3(1.7, 0.1, 0.34), BEAM, hatch, Vector3.ZERO, Finish.WOOD)
	room.merge(slope, Vector3(0, 2.4, BACK_Z), Vector3(45, 0, 0))
	# Giebelwand links mit rundem Fenster
	room.box(Vector3(0.2, 10.0, EXTENT), PLASTER, Vector3(LEFT_X - 0.1, 5.0, center_z), Vector3.ZERO, Finish.CLOTH)
	room.cylinder(0.98, 0.98, 0.12, BEAM, Vector3(LEFT_X, 3.3, -0.6), Vector3(0, 0, 90), Finish.WOOD, 28)
	room.cylinder(0.8, 0.8, 0.16, Color(0.24, 0.32, 0.46), Vector3(LEFT_X, 3.3, -0.6), Vector3(0, 0, 90), Finish.GLOW, 28)
	room.box(Vector3(0.24, 1.6, 0.09), BEAM, Vector3(LEFT_X, 3.3, -0.6), Vector3.ZERO, Finish.WOOD)
	room.box(Vector3(0.24, 0.09, 1.6), BEAM, Vector3(LEFT_X, 3.3, -0.6), Vector3.ZERO, Finish.WOOD)


## Fünf Halte am Gleis, dazu Kram. Hohes steht nur dort, wo es der Kamera am
## Waggon nicht im Weg ist: innen im Oval oder mindestens 5 hinter dem Gleis.
func _build_clutter(room: TinMesh) -> void:
	room.prop(preload("res://app/props/vintage_suitcase.res"), Vector3(-1.5, 0, 0.7), Vector3(0, 6, 0), 2.6, Color(1.1, 0.85, 0.62))
	# Alter Ofen: Ziegel darunter, krummes Rohr
	room.box(Vector3(2.4, 0.16, 2.0), Color(0.34, 0.2, 0.15), STOVE + Vector3(0, 0.08, 0), Vector3(0, -8, 0))
	room.prop(preload("res://app/props/barrel_stove.res"), STOVE + Vector3(0, 0.16, 0), Vector3(0, -12, 0), 2.5)
	room.cylinder(0.2, 0.2, 1.7, Color(0.24, 0.21, 0.19), STOVE + Vector3(0, 2.6, -0.1), Vector3(-4, 0, 3))
	room.cylinder(0.34, 0.1, 0.22, Color(0.45, 0.28, 0.19), STOVE + Vector3(-0.05, 3.55, -0.17), Vector3(-4, 0, 3))
	room.prop(preload("res://app/props/vintage_oil_lamp.res"), LAMP, Vector3(0, 30, 0), 3.0)
	room.cylinder(0.15, 0.1, 0.42, Color(1.0, 0.62, 0.25), LAMP + Vector3(0, 1.02, 0), Vector3.ZERO, Finish.GLOW, 10)
	room.prop(preload("res://app/props/wooden_crate_01.res"), Vector3(-1.6, 0.02, -7.5), Vector3(0, -8, 0), 4.2)
	room.prop(preload("res://app/props/wooden_crate_02.res"), Vector3(-2.0, 1.45, -7.6), Vector3(0, 70, 0), 2.2)
	room.prop(preload("res://app/props/small_oil_can_01.res"), Vector3(-4.6, 0, -7.0), Vector3(0, -25, 0), 7.0)
	room.prop(preload("res://app/props/old_tyre.res"), Vector3(9.4, 1.15, -7.6), Vector3(14, -20, 0), 4.0)
	room.prop(preload("res://app/props/barrel_02.res"), Vector3(12.4, 0, -6.6), Vector3(0, 40, 0), 3.2, Color(1.6, 0.7, 0.3))
	room.prop(preload("res://app/props/wine_bottles_01.res"), Vector3(-9.6, 0, 2.8), Vector3(0, 70, 0), 3.4)
	_build_ladder(room, Vector3(-9.1, 0, -6.2))
	_build_sign(room, "Reisekoffer", Vector3(-4.6, 0, 2.1))
	_build_sign(room, "Alter Ofen", Vector3(1.0, 0, -2.3))
	_build_sign(room, "Dachluke", Vector3(-5.6, 0, -1.2))
	_build_sign(room, "Rostfass", Vector3(5.5, 0, -1.6))
	_build_sign(room, "Flaschenecke", Vector3(-5.55, 0, 0.8))


func _build_ladder(room: TinMesh, at: Vector3) -> void:
	for x: float in [-0.42, 0.42]:
		room.box(Vector3(0.1, 5.2, 0.1), WOOD, at + Vector3(x, 2.5, -1.0), Vector3(-22, 0, 0), Finish.WOOD)
	for i in 9:
		if i != 5:  # eine Sprosse fehlt
			room.box(Vector3(0.84, 0.07, 0.07), WOOD.lightened(0.08), at + Vector3(0, 0.35 + i * 0.52, -0.13 - i * 0.21), Vector3(0, 0, [0, 3, -2][i % 3]), Finish.WOOD)


## Haltestellenschild aus einem Brett.
func _build_sign(room: TinMesh, text: String, at: Vector3) -> void:
	var width := 0.5 + text.length() * 0.125
	var sign := TinMesh.new()
	sign.box(Vector3(0.08, 0.95, 0.06), BEAM, Vector3(0, 0.47, -0.04), Vector3(0, 0, 2), Finish.WOOD)
	sign.box(Vector3(width, 0.38, 0.06), Color(0.2, 0.13, 0.1), Vector3(0, 1.05, 0), Vector3(0, 0, -2), Finish.WOOD)
	for side: float in [-1.0, 1.0]:
		sign.sphere(0.025, Figures.BRASS, Vector3(side * (width / 2.0 - 0.08), 1.05 - side * width * 0.017, 0.035), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
	room.merge(sign, at, Vector3(0, 22, 0))
	var label := Label3D.new()
	label.text = text
	label.font = Hud.FONT
	label.font_size = 64
	label.pixel_size = 0.004
	label.outline_size = 0
	label.modulate = Color(0.92, 0.62, 0.34)
	label.rotation_degrees = Vector3(0, 22, -2)
	label.position = at + Vector3(0, 1.05, 0) + Vector3(0, 0, 0.04).rotated(Vector3.UP, deg_to_rad(22.0))
	add_child(label)


func _build_light() -> void:
	# Eine Funzel unter dem First, das einzige Licht im Raum mit Schatten
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(2.5, 9.0, 4.0)
	lamp.rotation_degrees = Vector3(-76, 14, 0)
	lamp.light_color = Color(1.0, 0.82, 0.62)
	lamp.light_energy = 17.0
	lamp.spot_range = 20.0
	lamp.spot_angle = 52.0
	lamp.spot_attenuation = 1.0
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.5
	lamp.shadow_bias = 0.12
	lamp.shadow_normal_bias = 3.0
	lamp.light_cull_mask = 1
	add_child(lamp)
	_add_glow(STOVE + Vector3(0.2, 1.0, 1.4), Color(1.0, 0.42, 0.13), 3.0, 5.0)
	_add_glow(LAMP + Vector3(0, 1.3, 0.2), Color(1.0, 0.58, 0.24), 2.6, 5.5)
	_add_glow(Vector3(LEFT_X + 1.4, 3.0, -1.0), Color(0.45, 0.58, 0.9), 1.7, 9.0)
	# Mondlicht aus der Dachluke
	var moon := SpotLight3D.new()
	moon.look_at_from_position(Vector3(-7.6, 5.8, -7.0), Vector3(-6.8, 0, -2.6))
	moon.light_color = Color(0.5, 0.65, 0.95)
	moon.light_energy = 4.0
	moon.spot_range = 9.0
	moon.spot_angle = 26.0
	moon.light_cull_mask = 1
	add_child(moon)

	var shader := ShaderMaterial.new()
	shader.shader = preload("res://modules/attic/room_reflection.gdshader")
	var sky := Sky.new()
	sky.sky_material = shader
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color(0.03, 0.026, 0.024)
	_environment.sky = sky
	# Grundlicht als Farbe statt aus dem Himmel: sonst ist Compatibility viel dunkler als Forward+.
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.72, 0.6, 0.52)
	_environment.ambient_light_energy = 0.8
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.glow_intensity = 0.7
	_environment.glow_bloom = 0.03
	_environment.glow_hdr_threshold = 0.95
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)


func _add_glow(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var glow := OmniLight3D.new()
	glow.position = at
	glow.light_color = color
	glow.light_energy = energy
	glow.omni_range = reach
	glow.light_cull_mask = 1
	add_child(glow)
