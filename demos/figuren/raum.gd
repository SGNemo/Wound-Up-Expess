class_name Raum
extends Node3D
## Leerer Raum mit ruhigem Fensterlicht. Nichts soll von den Figuren ablenken.
## Mit `wide` ringsum geschlossen, zum Herumlaufen; sonst nur eine Rückwand wie beim Fotografen.

const WIDE := 7.5  ## So weit vom Mittelpunkt kommt man, bevor die Wand hochgeht.

var sun := DirectionalLight3D.new()


func _init(wide := false) -> void:
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://figuren/studio.hdr")
	sky.sky_material = pano
	var env := Environment.new()
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.37, 0.33)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.4
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.sky_rotation = Vector3(0, 0.6, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 2.2
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	sun.rotation_degrees = Vector3(-38, -42, 0)
	sun.light_color = Color(1.0, 0.90, 0.76)
	sun.light_energy = 2.3
	sun.light_angular_distance = 3.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.shadow_normal_bias = 2.5
	sun.shadow_bias = 0.06
	sun.directional_shadow_max_distance = 16.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	if wide:
		env.ambient_light_energy = 0.55  # hier sieht man auch die Schattenseite
		_bowl()
	else:
		_shell()


## Boden und Rückwand aus einem Stück mit weicher Kehle, wie beim Fotografen.
func _shell() -> void:
	var floor_ := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line: Array[Vector2] = [Vector2(40, 0), Vector2(-3, 0)]
	for i in range(1, 13):
		var a := PI / 2.0 * i / 12.0
		line.append(Vector2(-3 - sin(a) * 1.6, 1.6 - cos(a) * 1.6))
	line.append(Vector2(-4.6, 8))
	var along := 0.0
	for i in line.size() - 1:
		var step := line[i].distance_to(line[i + 1])
		for corner: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			var at := line[i].lerp(line[i + 1], corner.y)
			tool.set_uv(Vector2(corner.x * 40.0, along + step * corner.y) / 2.6)
			tool.set_normal(_up(line, i + int(corner.y)))
			tool.add_vertex(Vector3(corner.x * 40.0, at.y, at.x))
		along += step
	tool.generate_tangents()
	floor_.mesh = tool.commit()
	floor_.material_override = _plaster()
	add_child(floor_)


func _plaster() -> StandardMaterial3D:
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color(0.50, 0.47, 0.42)
	plaster.normal_enabled = true
	plaster.normal_texture = load("res://textures/beton_normal.webp")
	plaster.normal_scale = 0.35
	plaster.roughness = 0.95
	plaster.cull_mode = BaseMaterial3D.CULL_DISABLED
	return plaster


static func _up(line: Array[Vector2], i: int) -> Vector3:
	var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
	if i == 1:
		way = Vector2(-1, 0)
	return Vector3(0, -way.x, way.y)


## Rundes Zimmer: Boden, weiche Kehle, Wand, alles ein gedrehtes Profil.
func _bowl() -> void:
	const AROUND := 96
	var line: Array[Vector2] = [Vector2(0.0002, 0), Vector2(WIDE * 0.5, 0), Vector2(WIDE, 0)]
	for i in range(1, 13):
		var a := PI / 2.0 * i / 12.0
		line.append(Vector2(WIDE + sin(a) * 1.6, 1.6 - cos(a) * 1.6))
	line.append(Vector2(WIDE + 1.6, 9))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in line.size() - 1:
		var step := line[i].distance_to(line[i + 1])
		for k in AROUND:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]:
				var at := line[i].lerp(line[i + 1], corner.y)
				var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + corner.x) / AROUND)
				var high := smoothstep(WIDE, WIDE + 1.6, at.x)
				tool.set_normal((Vector3.UP * (1.0 - high) - out * high).normalized())
				tool.set_uv(Vector2(out.x, out.z) * at.x / 2.6 if at.y <= 0.0 else Vector2(TAU * WIDE * (k + corner.x) / AROUND, along + step * corner.y) / 2.6)
				tool.add_vertex(out * at.x + Vector3.UP * at.y)
		along += step
	tool.generate_tangents()
	var room := MeshInstance3D.new()
	room.mesh = tool.commit()
	room.material_override = _plaster()
	room.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(room)
