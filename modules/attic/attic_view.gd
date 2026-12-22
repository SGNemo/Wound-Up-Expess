extends ModuleView
## Dachboden in echter Größe: Der Zug ist ein Spielzeug, alles andere ragt über ihm auf.

const LEFT := -42.0
const RIGHT := 34.0
const BACK := -21.0
const FRONT := 34.0
const STOVE := Vector3(6.4, 0, -6.6)

const BEAM := Color(0.3, 0.215, 0.16)
const Finish := TinMesh.Finish
const Joint := TinMesh.Joint

var _haze: Haze
var _dust: Dust
var _fire: OmniLight3D
var _shafts: Node3D  ## Lichtbahnen aus der Luke, im kleinen Fenster aus
var _clock := 0.0
var _small := false
var _clutter: Array[MeshInstance3D] = []
var _details: Array[MeshInstance3D] = []  ## Kleinkram der Bahnsteige
var _shut := TinMesh.new()  ## Wände, durch die das Lampenlicht fällt
var _environment := Environment.new()
var _random := RandomNumberGenerator.new()


func setup(_sim: SimModule) -> void:
	_random.seed = 7
	var room := TinMesh.new()
	_build_room(room)
	room.build(self, Vector3.ZERO, 0.0, Patina.Use.HOUSE)
	_shut.build(self, Vector3.ZERO, 0.0, Patina.Use.HOUSE).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_furnish()
	_clutter = Clutter.build(self)
	_details = StationWorks.build(self)
	_build_light()
	var puffs := []
	for i in 9:
		puffs.append([Vector3(-22.0 + i * 6.0, 3.5 + 1.6 * sin(i * 2.3), -12.0 + 2.0 * sin(i * 1.3)), 13.0 + 2.0 * sin(i * 1.9), 0.3])
	for i in 6:
		puffs.append([Vector3(-26.0 + i * 9.0, 1.2, 8.0 + 3.0 * sin(i * 2.0)), 8.0, 0.14])
	for i in 4:
		puffs.append([STOVE + Vector3(-1.4 + i * 0.9, 3.2 + i * 1.3, 1.6), 4.2, 0.5, 0.05])
	stage.room_from = Vector3(14, 16, 34)
	stage.room_at = Vector3(-2, 1, 3)
	_haze = Haze.new(puffs, Color(0.46, 0.38, 0.32))
	add_child(_haze)
	_dust = Dust.new([[Vector3(14, 6, 9), Vector3(6, 6, 9), 90, 0.7], [Vector3(-4, 5, 5), Vector3(14, 5, 9), 110, 0.4], [Vector3(-24, 5, 4), Vector3(10, 5, 12), 70, 0.35]], 0.085, 0.9, Color(1.0, 0.82, 0.62))
	add_child(_dust)
	_build_shafts()
	stage.follow_from = Vector3(4, 20, 30)  # von hier verdeckt auf der ganzen Strecke kein Möbel den Zug


func refresh(delta: float) -> void:
	_environment.glow_enabled = not stage.small
	if _small != stage.small:
		_save(stage.small)
	if not stage.small and maxf(stage.openness, stage.back_openness) < 1.0:
		_haze.advance(delta)
		_dust.advance(delta)
		_clock += delta
		_fire.light_energy = 3.6 * (1.0 + 0.09 * sin(_clock * 5.3) + 0.07 * sin(_clock * 8.9 + 1.7))


## Das kleine Fenster zeigt nur die Gegend um den Zug: Kleinkram fern vom Bild fällt weg, Staub
## und Schatten des Gerümpels auch.
func _save(small: bool) -> void:
	_small = small
	_dust.visible = not small
	_shafts.visible = not small
	for node in _details:
		node.visibility_range_end = 21.0 if small else 0.0
	for node: MeshInstance3D in _details + _clutter:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _build_room(room: TinMesh) -> void:
	# Breite Dielen, jede mit eigener Maserung
	var width := 1.75
	var rows := ceili((FRONT - BACK) / width)
	for i in rows:
		var from := LEFT - _random.randf_range(0.0, 16.0)
		while from < RIGHT:
			var to := from + _random.randf_range(17.0, 30.0)
			room.box(Vector3(to - from - 0.05, 0.2, width - _random.randf_range(0.04, 0.09)), Color(0.4, 0.31, 0.225).darkened(_random.randf_range(0.0, 0.32)), Vector3((from + to) / 2.0, -0.1 - _random.randf_range(0.0, 0.04), BACK + (i + 0.5) * width), Vector3(_random.randf_range(-0.35, 0.35), 0, 0), Finish.WOOD)
			for end: float in [from + 0.35, to - 0.35]:
				for side: float in [-0.5, 0.5]:
					room.cylinder(0.055, 0.055, 0.02, Color(0.14, 0.11, 0.1), Vector3(end, -0.012, BACK + (i + 0.5) * width + side), Vector3.ZERO, Finish.METAL, 8)
			from = to
	room.box(Vector3(RIGHT - LEFT, 0.02, FRONT - BACK), Figures.SOOT, Vector3((LEFT + RIGHT) / 2.0, -0.32, (FRONT + BACK) / 2.0), Vector3.ZERO, Finish.PLAIN)
	# Bretterwand hinten, darüber die Dachschräge
	var x := LEFT
	while x < RIGHT:
		var wide := _random.randf_range(1.5, 2.4)
		room.box(Vector3(wide - 0.06, 10.0, 0.2), Color(0.34, 0.25, 0.19).darkened(_random.randf_range(0.0, 0.35)), Vector3(x + wide / 2.0, 5.0, BACK - 0.1), Vector3(0, 0, _random.randf_range(-0.2, 0.2)), Finish.WOOD)
		x += wide
	x = LEFT
	while x < RIGHT:
		var wide := _random.randf_range(1.5, 2.4)
		_shut.box(Vector3(wide - 0.06, 34.0, 0.2), Color(0.34, 0.25, 0.19).darkened(_random.randf_range(0.0, 0.35)), Vector3(x + wide / 2.0, 17.0, FRONT + 0.1), Vector3.ZERO, Finish.WOOD)
		x += wide
	room.box(Vector3(RIGHT - LEFT, 0.9, 0.35), BEAM, Vector3((LEFT + RIGHT) / 2.0, 0.45, BACK + 0.1), Vector3.ZERO, Finish.WOOD)
	room.box(Vector3(RIGHT - LEFT, 1.3, 1.3), BEAM, Vector3((LEFT + RIGHT) / 2.0, 10.0, BACK), Vector3.ZERO, Finish.WOOD)
	var slope := TinMesh.new()
	for i in 13:
		var at := LEFT - _random.randf_range(0, 12)
		while at < RIGHT:
			var long := _random.randf_range(16, 26)
			slope.box(Vector3(long - 0.06, 1.95, 0.2), Color(0.32, 0.235, 0.18).darkened(_random.randf_range(0.05, 0.4)), Vector3(at + long / 2.0, 1.0 + i * 2.0, -0.4), Vector3.ZERO, Finish.WOOD)
			at += long
	for i in 10:
		slope.box(Vector3(1.0, 27.0, 1.5), BEAM.darkened(_random.randf_range(0, 0.2)), Vector3(LEFT + 4.0 + i * 8.2, 13.0, 0.2), Vector3.ZERO, Finish.WOOD)
	_hatch(slope, Vector3(16.1, 6.0, 0.0), Vector2(5.6, 7.0))
	room.merge(slope, Vector3(0, 10.0, BACK), Vector3(48, 0, 0))
	# Ständer mit Kopfband
	for px: float in [-14.5, 26.5]:
		room.box(Vector3(1.5, 30.0, 1.5), BEAM, Vector3(px, 15.0, 5.5), Vector3.ZERO, Finish.WOOD)
		room.box(Vector3(1.9, 0.5, 1.9), BEAM.darkened(0.2), Vector3(px, 0.25, 5.5), Vector3.ZERO, Finish.WOOD)
	# Giebelwand links mit rundem Fenster
	var z := BACK
	while z < FRONT:
		var wide := _random.randf_range(1.5, 2.4)
		room.box(Vector3(0.2, 34.0, wide - 0.06), Color(0.34, 0.25, 0.19).darkened(_random.randf_range(0.0, 0.35)), Vector3(LEFT - 0.1, 17.0, z + wide / 2.0), Vector3.ZERO, Finish.WOOD)
		z += wide
	z = BACK
	while z < FRONT:
		var wide := _random.randf_range(1.5, 2.4)
		_shut.box(Vector3(0.2, 34.0, wide - 0.06), Color(0.34, 0.25, 0.19).darkened(_random.randf_range(0.0, 0.35)), Vector3(RIGHT + 0.1, 17.0, z + wide / 2.0), Vector3.ZERO, Finish.WOOD)
		z += wide
	var window := Vector3(LEFT, 14.0, 4.0)
	room.ring(3.4, 4.3, BEAM, window + Vector3(0.1, 0, 0), Vector3(0, 0, 90), Finish.WOOD, 36)
	room.cylinder(3.5, 3.5, 0.3, Color(0.2, 0.29, 0.42), window, Vector3(0, 0, 90), Finish.GLOW, 36)
	room.box(Vector3(0.6, 7.0, 0.3), BEAM, window, Vector3.ZERO, Finish.WOOD)
	room.box(Vector3(0.6, 0.3, 7.0), BEAM, window, Vector3.ZERO, Finish.WOOD)
	# Feuerklappe mit glühenden Schlitzen
	var door := TinMesh.new().with_joint(Joint.RIVETS, 0.06)
	door.box(Vector3(2.5, 2.1, 0.14), Color(0.2, 0.19, 0.19), Vector3.ZERO)
	door.with_joint(Joint.NONE)
	for i in 5:
		door.box(Vector3(1.8, 0.13, 0.06), Color(1.0, 0.42, 0.1), Vector3(0, -0.6 + i * 0.3, 0.07), Vector3.ZERO, Finish.GLOW)
	for y: float in [-0.7, 0.7]:
		door.box(Vector3(0.7, 0.16, 0.1), Color(0.3, 0.28, 0.26), Vector3(-1.2, y, 0.08), Vector3.ZERO, Finish.METAL)
	door.ring(0.13, 0.22, Color(0.6, 0.55, 0.5), Vector3(1.0, 0.1, 0.14), Vector3(90, 0, 0), Finish.METAL, 18)
	room.merge(door, STOVE + Vector3(-0.45, 3.5, 2.78), Vector3(0, -10, 0))
	# Ofen: Ziegelsockel und Rohr bis unters Dach
	for i in 6:
		for k in 6:
			room.box(Vector3(1.55, 0.34, 1.3), Color(0.42, 0.22, 0.16).darkened(_random.randf_range(0, 0.4)), STOVE + Vector3((i - 2.5) * 1.62 + (k % 2) * 0.4, 0.17, (k - 2.5) * 1.36), Vector3(0, _random.randf_range(-1.5, 1.5), 0), Finish.CLOTH)
	room.with_joint(Joint.RIVETS_SIDES, 0.05)
	for k in 4:
		room.with_rust(0.7).barrel(0.72 + 0.02 * (k % 2), 5.2, Color(0.24, 0.22, 0.21), STOVE + Vector3(0, 11.4 + k * 5.0, -0.3), Vector3.ZERO, Finish.LACQUER, 26)
		room.ring(0.7, 0.86, Color(0.24, 0.22, 0.21), STOVE + Vector3(0, 9.0 + k * 5.0, -0.3), Vector3.ZERO, Finish.LACQUER, 26)
	room.with_joint(Joint.NONE).with_rust(-1.0)


func _hatch(slope: TinMesh, at: Vector3, size: Vector2) -> void:
	slope.box(Vector3(size.x + 0.8, size.y + 0.8, 0.9), BEAM, at, Vector3.ZERO, Finish.WOOD)
	slope.box(Vector3(size.x, size.y, 1.0), Color(0.2, 0.3, 0.44), at, Vector3.ZERO, Finish.GLOW)
	slope.box(Vector3(0.25, size.y, 1.2), BEAM, at, Vector3.ZERO, Finish.WOOD)
	slope.box(Vector3(size.x, 0.25, 1.2), BEAM, at, Vector3.ZERO, Finish.WOOD)


## Je Ecke ein Stück, damit die Kamera auslassen kann, was sie nicht sieht.
func _furnish() -> void:
	# Hinten an der Wand
	(Furniture.new()
		.put("wooden_bookshelf_worn", Vector3(-7, 0, -17.6), 4, 1.0, Vector3.ZERO, Color(0.42, 0.33, 0.27))
		.put("vintage_grandfather_clock_01", Vector3(-17.5, 0, -18.0), 12)
		.put("rockingchair_01", Vector3(-4.5, 0, -11.5), 32, 1.05)
		.put("hanging_picture_frame_01", Vector3(-26, 7.0, -20.6))
		.put("ornate_mirror_01", Vector3(9.6, 0, -19.3), 0, 1.3, Vector3(-9, 0, 0))
		.build(self))
	(Furniture.new()
		.put("barrel_stove", STOVE + Vector3(0, 0.34, 0), -14)
		.put("vintage_suitcase_01", Vector3(-6.8, 0, -6.4), 10, 1.0)
		.put("vintage_suitcase_02", Vector3(-6.4, 5.65, -6.5), 24, 0.8)
		.build(self))
	(Furniture.new()
		.put("wooden_crate_02", Vector3(17.5, 0, -8.5), 62)
		.put("wooden_crate_01", Vector3(16.8, 4.6, -8.9), 14)
		.put("vintage_suitcase_01", Vector3(27.5, 0, 1.5), -62, 1.1)
		.put("gothiccabinet_01", Vector3(27, 0, -15), -20)
		.build(self))
	# Bett: das Gleis läuft darunter durch
	(Furniture.new()
		.put("old_bed_frame", Vector3(-31, 0, 7))
		.put("classicnightstand_01", Vector3(-39, 0, 21), 90)
		.put("vintage_radio_transceiver", Vector3(-38.6, 7.0, 21), 80)
		.put("woodenchair_01", Vector3(-22, 0, 9.5), 200, 0.55)
		.build(self))
	var bottles := TinMesh.new()
	bottles.prop(preload("res://app/props/wine_bottles_01.res"), Vector3(-34.6, 0, 6), Vector3(0, 70, 0), 9.0, Color(0.36, 0.4, 0.27))
	bottles.prop(preload("res://app/props/barrel_02.res"), Vector3(-32.8, 0, -11.6), Vector3(0, 40, 0), 7.0, Color(1.6, 0.7, 0.3))
	bottles.build(self, Vector3.ZERO, 0.0, Patina.Use.HOUSE)
	# In der Schleife
	(Furniture.new()
		.put("spinning_wheel_01", Vector3(14, 0, 9), 30)
		.put("vintage_oil_lamp", Vector3(8.4, 0, 9.5), 10, 0.75)
		.put("vintage_suitcase_01", Vector3(-6.4, 0, 8.6), 4, 0.75)
		.put("mousetrap", Vector3(1.0, 0.0, 16.4), 70, 1.6)
		.put("cigarette_pack", Vector3(12.4, 0, 3.4), 65, 1.6, Vector3(-90, 0, 0))
		.put("cross_pein_hammer", Vector3(-12.6, 0, 17.6), 25, 1.2, Vector3(90, 0, 0))
		.build(self))


func _build_light() -> void:
	# Eine Lampe unter dem First. Als gerichtetes Licht bleiben die Schatten überall scharf.
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-52, 38, 0)
	lamp.light_color = Color(1.0, 0.87, 0.72)
	lamp.light_energy = 1.5
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.2
	lamp.shadow_bias = 0.04
	lamp.shadow_normal_bias = 1.2
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 46.0
	lamp.light_cull_mask = 1
	add_child(lamp)
	_fire = _add_glow(STOVE + Vector3(0.4, 2.2, 4.4), Color(1.0, 0.45, 0.18), 3.6, 12.0)
	_fire.omni_attenuation = 1.2
	_add_glow(Vector3(8.4, 5.6, 9.5), Color(1.0, 0.6, 0.26), 4.0, 12.0)
	_add_glow(Vector3(LEFT + 6.0, 11.0, 3.0), Color(0.42, 0.56, 0.95), 5.0, 24.0)
	_add_glow(Vector3(-20, 9.0, -8), Color(1.0, 0.62, 0.34), 3.0, 20.0)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28, 205, 0)
	rim.light_color = Color(0.66, 0.76, 1.0)
	rim.light_energy = 0.16
	rim.light_cull_mask = 1
	add_child(rim)
	# Mondlicht aus der Dachluke
	var moon := SpotLight3D.new()
	moon.look_at_from_position(Vector3(16, 26, -14), Vector3(14, 0, 18))
	moon.light_color = Color(0.5, 0.66, 1.0)
	moon.light_energy = 7.0
	moon.spot_range = 60.0
	moon.spot_attenuation = 0.4
	moon.spot_angle = 14.0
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
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.56, 0.55, 0.54)
	_environment.ambient_light_energy = 0.5
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.glow_intensity = 0.7
	_environment.glow_bloom = 0.03
	_environment.glow_hdr_threshold = 0.95
	_environment.fog_enabled = true
	_environment.fog_light_color = Color(0.2, 0.15, 0.12)
	_environment.fog_density = 0.006
	_environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)


## Mondlicht steht als blasse Bahn im Staub: von der Luke bis auf den Boden der Schleife.
func _build_shafts() -> void:
	_shafts = Node3D.new()
	add_child(_shafts)
	var material := ShaderMaterial.new()
	material.shader = preload("res://modules/attic/shaft.gdshader")
	var from := Vector3(16.0, 17.0, -9.0)
	var to := Vector3(14.0, 0.0, 14.0)
	var way := to - from
	for i in 3:
		var quad := QuadMesh.new()
		quad.size = Vector2([3.4, 1.7, 2.2][i], way.length())
		quad.material = material
		var shaft := MeshInstance3D.new()
		shaft.mesh = quad
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Die Breite zeigt quer zum Blick der Übersicht, die Länge am Licht entlang.
		var up := -way.normalized()
		var side := up.cross(stage.room_from - from).normalized()
		shaft.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) / 2.0 + side * [-1.9, 0.9, 2.9][i])
		_shafts.add_child(shaft)


func _add_glow(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.position = at
	glow.light_color = color
	glow.light_energy = energy
	glow.omni_range = reach
	glow.light_cull_mask = 1
	add_child(glow)
	return glow
