class_name TrainParts
## Lok und Räder für die Demos mit Zug.


static func wheel(parent: Node3D, at: Vector3, radius: float, wheels: Array[Node3D]) -> void:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	Kit.tube(node, radius, 0.14, Vector3.ZERO, Kit.paint(Color(0.2, 0.17, 0.17), 0.4, 0.8), Vector3(90, 0, 0))
	Kit.box(node, Vector3(radius * 1.7, 0.09, 0.18), Vector3.ZERO, Kit.paint(Color(0.75, 0.2, 0.12), 0.5, 0.4))
	Kit.box(node, Vector3(0.09, radius * 1.7, 0.18), Vector3.ZERO, Kit.paint(Color(0.75, 0.2, 0.12), 0.5, 0.4))
	node.set_meta(&"radius", radius)
	wheels.append(node)


## Lok, Hinterkante bei x = 0. Gibt den Rauch zurück.
static func loco(parent: Node3D, wheels: Array[Node3D]) -> CPUParticles3D:
	var node := Node3D.new()
	parent.add_child(node)
	var black := Kit.skin("stahl", Color(0.24, 0.24, 0.28), 1.5, 0.6)
	var red := Kit.paint(Color(0.66, 0.15, 0.1), 0.4, 0.4)
	var brass := Kit.paint(Color(0.95, 0.68, 0.3), 0.25, 0.9)
	Kit.box(node, Vector3(9.4, 0.35, 2.6), Vector3(4.8, 1.1, 0), red)
	Kit.solid(node, Vector3(9.4, 4.5, 4.0), Vector3(4.75, 2.9, 0))
	Kit.tube(node, 0.95, 5.6, Vector3(6.2, 2.4, 0), black, Vector3(0, 0, 90))
	for x: float in [4.2, 6.0, 7.8]:
		Kit.tube(node, 0.98, 0.12, Vector3(x, 2.4, 0), brass, Vector3(0, 0, 90))
	Kit.tube(node, 0.3, 1.3, Vector3(8.2, 3.9, 0), black, Vector3.ZERO, 0.45)
	Kit.ball(node, 0.42, Vector3(6.4, 3.35, 0), brass)
	Kit.ball(node, 0.3, Vector3(9.05, 2.9, 0), Kit.paint(Color(1, 0.9, 0.6), 0.2, 0.0, 4.0))
	Kit.box(node, Vector3(2.6, 0.15, 3.4), Vector3(1.7, 4.4, 0), red)
	Kit.box(node, Vector3(0.12, 1.4, 3.0), Vector3(0.5, 1.9, 0), red)
	for x: float in [0.55, 2.8]:
		for z: float in [-1.4, 1.4]:
			Kit.box(node, Vector3(0.14, 3.2, 0.14), Vector3(x, 2.8, z), red)
	Kit.box(node, Vector3(0.12, 3.0, 2.9), Vector3(2.8, 2.7, 0), black)
	for x: float in [2.0, 4.0, 6.0]:
		for z: float in [-1.0, 1.0]:
			wheel(node, Vector3(x, 1.12, z), 0.72, wheels)
	for z: float in [-1.0, 1.0]:
		wheel(node, Vector3(8.2, 0.85, z), 0.45, wheels)
	Kit.box(node, Vector3(1.0, 0.7, 2.4), Vector3(9.8, 0.8, 0), red, Vector3(0, 0, -35))
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(8.2, 4.8, 0)
	smoke.amount = 46
	smoke.lifetime = 3.2
	smoke.direction = Vector3(-1, 1.1, 0)
	smoke.spread = 14
	smoke.gravity = Vector3(-1.5, 0.6, 0)
	smoke.initial_velocity_min = 4.0
	smoke.initial_velocity_max = 6.0
	var puff := QuadMesh.new()
	puff.size = Vector2(1.6, 1.6)
	smoke.mesh = puff
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	smoke.scale_amount_curve = grow
	smoke.scale_amount_max = 2.2
	smoke.scale_amount_min = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(0.95, 0.8, 0.72, 0.75))
	fade.set_color(1, Color(0.9, 0.85, 0.82, 0.0))
	smoke.color_ramp = fade
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 1.0
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	var round_look := GradientTexture2D.new()
	round_look.gradient = soft
	round_look.fill = GradientTexture2D.FILL_RADIAL
	round_look.fill_from = Vector2(0.5, 0.5)
	round_look.fill_to = Vector2(1.0, 0.5)
	look.albedo_texture = round_look
	smoke.material_override = look
	node.add_child(smoke)
	return smoke
