class_name Kit
## Bausteine für alle Demos: abgerundete Klötze, Zylinder, Schilder, Lampen, Klänge.

const FONT := preload("res://fonts/JosefinSans-SemiBold.woff2")
const TITLE_FONT := preload("res://fonts/Limelight.woff2")

static var _paints: Dictionary[String, StandardMaterial3D] = {}
static var _boxes: Dictionary[Vector3, ArrayMesh] = {}


static func paint(color: Color, rough := 0.7, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := "%s %s %s %s" % [color, rough, metal, glow]
	if not _paints.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = rough
		material.metallic = metal
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = glow
		_paints[key] = material
	return _paints[key]


## Stoff, von beiden Seiten zu sehen.
static func cloth(color: Color) -> StandardMaterial3D:
	var key := "stoff %s" % color
	if not _paints.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.backlight_enabled = true
		material.backlight = color * 0.4
		_paints[key] = material
	return _paints[key]


## Ein Material für alles, was seine Farbe in den Eckpunkten trägt (Mold.tint).
static func colored() -> StandardMaterial3D:
	if not _paints.has("bunt"):
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.75
		material.rim_enabled = true
		material.rim = 0.16
		material.rim_tint = 0.4
		_paints["bunt"] = material
	return _paints["bunt"]


## Wie colored, aber lackiert: Karussellpferde, Gondeln, Wagen.
static func lacquer() -> StandardMaterial3D:
	if not _paints.has("lack"):
		var material := colored().duplicate() as StandardMaterial3D
		material.roughness = 0.34
		material.metallic_specular = 0.7
		material.clearcoat_enabled = true
		material.clearcoat = 0.6
		material.clearcoat_roughness = 0.2
		_paints["lack"] = material
	return _paints["lack"]


## Fototextur für alles, was sich bewegt: Sie klebt am Ding statt an der Welt.
static func own_skin(what: String, tint := Color.WHITE, size := 2.0, metal := 0.0) -> StandardMaterial3D:
	var key := "eigen %s %s %s" % [what, tint, size]
	if not _paints.has(key):
		var material := skin(what, tint, size, metal).duplicate() as StandardMaterial3D
		material.uv1_world_triplanar = false
		_paints[key] = material
	return _paints[key]


## Weicher Fleck für Rauch und Feuer.
static func puff(shining := false) -> StandardMaterial3D:
	var key := "fleck %s" % shining
	if not _paints.has(key):
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		look.billboard_keep_scale = true  # sonst sieht man die Teilchen, die noch gar nicht fliegen, als schwarzen Fleck
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if shining:
			look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var soft := Gradient.new()
		soft.set_color(0, Color.WHITE)
		soft.set_color(1, Color(1, 1, 1, 0))
		var spot := GradientTexture2D.new()
		spot.gradient = soft
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(1.0, 0.5)
		look.albedo_texture = spot
		_paints[key] = look
	return _paints[key]


## Fototextur (Poly Haven, CC0), von allen Seiten aufgelegt. size: Meter je Kachel.
static func skin(what: String, tint := Color.WHITE, size := 2.0, metal := 0.0) -> StandardMaterial3D:
	var key := "%s %s %s" % [what, tint, size]
	if not _paints.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://textures/%s_farbe.webp" % what)
		material.albedo_color = tint
		material.normal_enabled = true
		material.normal_texture = load("res://textures/%s_normal.webp" % what)
		material.roughness_texture = load("res://textures/%s_rau.webp" % what)
		material.metallic = metal
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE / size
		_paints[key] = material
	return _paints[key]


## Klotz mit gebrochenen Kanten, damit Licht darauf entlangläuft.
static func box_mesh(size: Vector3) -> ArrayMesh:
	if _boxes.has(size):
		return _boxes[size]
	var bevel := minf(0.05, minf(size.x, minf(size.y, size.z)) * 0.22)
	var half := size / 2.0
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	for corner in 8:
		var side := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
		for axis in 3:
			var inset := Vector3.ONE * bevel
			inset[axis] = 0.0
			spots.append(side * (half - inset))
			var normal := Vector3.ZERO
			normal[axis] = side[axis]
			normals.append(normal)
	var index := PackedInt32Array()
	var add := func(a: int, b: int, c: int) -> void:
		var face := (spots[b] - spots[a]).cross(spots[c] - spots[a])
		if face.dot(normals[a] + normals[b] + normals[c]) > 0.0:
			index.append_array([a, c, b])
		else:
			index.append_array([a, b, c])
	for axis in 3:
		var u: int = 1 << ((axis + 1) % 3)
		var v: int = 1 << ((axis + 2) % 3)
		for side in 2:
			var base: int = side << axis
			var ring := [base, base | u, base | u | v, base | v]
			add.call(ring[0] * 3 + axis, ring[1] * 3 + axis, ring[2] * 3 + axis)
			add.call(ring[0] * 3 + axis, ring[2] * 3 + axis, ring[3] * 3 + axis)
		# Kanten längs dieser Achse
		for corner in 4:
			var a: int = (u if corner & 1 else 0) | (v if corner & 2 else 0)
			var b: int = a | (1 << axis)
			var p: int = (axis + 1) % 3
			var q: int = (axis + 2) % 3
			add.call(a * 3 + p, b * 3 + p, b * 3 + q)
			add.call(a * 3 + p, b * 3 + q, a * 3 + q)
	for corner in 8:
		add.call(corner * 3, corner * 3 + 1, corner * 3 + 2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_boxes[size] = mesh
	return mesh


static func show(parent: Node3D, mesh: Mesh, at: Vector3, material: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation_degrees = turn
	node.material_override = material
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, at: Vector3, material: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	return show(parent, box_mesh(size), at, material, turn)


static func tube(parent: Node3D, radius: float, height: float, at: Vector3, material: Material, turn := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	return show(parent, mesh, at, material, turn)


static func ball(parent: Node3D, radius: float, at: Vector3, material: Material, squash := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var node := show(parent, mesh, at, material)
	node.scale = squash
	return node


static func ring(parent: Node3D, inner: float, outer: float, at: Vector3, material: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 40
	mesh.ring_segments = 10
	return show(parent, mesh, at, material, turn)


## Fester Körper ohne Bild.
static func solid(parent: Node3D, size: Vector3, at: Vector3, turn := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation_degrees = turn
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	body.add_child(shape)
	parent.add_child(body)
	return body


static func block(parent: Node3D, size: Vector3, at: Vector3, material: Material, turn := Vector3.ZERO) -> StaticBody3D:
	var body := solid(parent, size, at, turn)
	box(body, size, Vector3.ZERO, material)
	return body


## Macht etwas mit E benutzbar. hint darf Text oder Funktion sein; leerer Text heißt: gerade nicht.
## Alles Bedienbare in der Reihenfolge, in der es entsteht. Die ist auf allen Rechnern gleich.
static var usables: Array[CollisionObject3D] = []


## Alle Sitze außerhalb der Bahnen, auf allen Rechnern in derselben Reihenfolge.
static var seats: Array[Node3D] = []


static func usable(body: CollisionObject3D, hint: Variant, use: Callable) -> CollisionObject3D:
	usables.append(body)
	body.set_meta(&"hint", hint)
	body.set_meta(&"use", use)
	return body


static func sign(parent: Node3D, text: String, at: Vector3, height: float, color := Color.WHITE, turn := Vector3.ZERO, glow := 1.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = TITLE_FONT if height > 0.35 else FONT
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = Color(color.r * glow, color.g * glow, color.b * glow)
	label.outline_size = 16
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.position = at
	label.rotation_degrees = turn
	parent.add_child(label)
	return label


static func lamp(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float, shadow := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadow
	light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	parent.add_child(light)
	return light


static func spot(parent: Node3D, at: Vector3, target: Vector3, color: Color, energy: float, reach: float, angle: float, shadow := true) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.shadow_enabled = shadow
	parent.add_child(light)
	light.look_at_from_position(at, target, Vector3.UP if absf((target - at).normalized().y) < 0.99 else Vector3.RIGHT)
	return light


static func world(parent: Node, sky_top: Color, horizon: Color, light: float, fog := 0.0, fog_color := Color.BLACK) -> WorldEnvironment:
	var environment := Environment.new()
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = sky_top
	look.sky_horizon_color = horizon
	look.ground_horizon_color = horizon
	look.ground_bottom_color = sky_top.darkened(0.4)
	look.sun_angle_max = 6.0
	sky.sky_material = look
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = horizon.lerp(Color.WHITE, 0.35)
	environment.ambient_light_energy = light
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.25
	environment.ssao_enabled = true
	environment.ssao_intensity = 2.5
	environment.glow_enabled = true
	environment.glow_intensity = 0.7
	environment.glow_bloom = 0.05
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.2
	environment.adjustment_contrast = 1.05
	if fog > 0.0:
		environment.volumetric_fog_enabled = true
		environment.volumetric_fog_density = fog
		environment.volumetric_fog_albedo = fog_color
		environment.volumetric_fog_ambient_inject = 0.25
		environment.volumetric_fog_length = 60.0
	var node := WorldEnvironment.new()
	node.environment = environment
	parent.add_child(node)
	return node


## Im Coop hört der Gastgeber hier mit und Mitspieler lassen nur Eigenes durch. Rückgabe false heißt: nicht abspielen.
static var gate: Callable


static func noise(parent: Node, what: String, loud := 0.0, pitch := 1.0, at := Vector3.INF) -> void:
	if gate.is_valid() and not gate.call(&"ton", [what, loud, pitch] if at == Vector3.INF else [what, loud, pitch, at]):
		return
	var path := "res://sounds/%s.wav" % what
	if not ResourceLoader.exists(path) or not parent.is_inside_tree():
		return
	if at != Vector3.INF:  # weiter weg heißt leiser
		var ear := parent.get_viewport().get_camera_3d()
		if ear != null:
			var far := ear.global_position.distance_to(at)
			if far > 45.0:
				return
			loud -= maxf(0.0, far - 4.0) * 0.62
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.volume_db = loud - 6.0
	player.pitch_scale = pitch * randf_range(0.96, 1.04)
	player.finished.connect(player.queue_free)
	parent.add_child(player)
	player.play()


static func hum(parent: Node3D, what: String, loud: float, reach := 0.0) -> Node:
	var stream := (load("res://sounds/%s.wav" % what) as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	if reach > 0.0:
		var near := AudioStreamPlayer3D.new()
		near.stream = stream
		near.volume_db = loud
		near.max_distance = reach
		parent.add_child(near)
		return near
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = loud
	parent.add_child(player)
	return player


static func pop(parent: Node3D, at: Vector3, color: Color, count := 14, force := 3.0) -> void:
	if gate.is_valid() and not gate.call(&"funken", [at, color, count, force]):
		return
	var bits := CPUParticles3D.new()
	bits.one_shot = true
	bits.emitting = true
	bits.amount = count
	bits.lifetime = 0.8
	bits.explosiveness = 1.0
	bits.direction = Vector3.UP
	bits.spread = 70.0
	bits.initial_velocity_min = force * 0.5
	bits.initial_velocity_max = force
	bits.scale_amount_min = 0.4
	bits.mesh = box_mesh(Vector3.ONE * 0.08)
	(bits.mesh as ArrayMesh)
	bits.material_override = paint(color, 0.6, 0.0, 1.5)
	parent.add_child(bits)
	bits.global_position = at
	bits.finished.connect(bits.queue_free)
