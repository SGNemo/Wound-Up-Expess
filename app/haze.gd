class_name Haze
extends MultiMeshInstance3D
## Qualm aus wenigen großen Schwaden, alle zusammen ein Zeichenaufruf.

const PUFFS := preload("res://app/textures/smoke.webp")

var _material := ShaderMaterial.new()
var _clock := 0.0


## puffs: je [Ort, Größe, Deckkraft, Steigtempo]; Steigtempo 0 heißt, sie hängt in der Luft.
func _init(puffs: Array, color := Color(0.42, 0.34, 0.27), layer := 1) -> void:
	_material.shader = preload("res://app/haze.gdshader")
	_material.set_shader_parameter("puffs", PUFFS)
	_material.set_shader_parameter("color", color)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = puffs.size()
	for i in puffs.size():
		var puff: Array = puffs[i]
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * puff[1]), puff[0]))
		multimesh.set_instance_custom_data(i, Color(i % 4, fposmod(i * 0.381966, 1.0), puff[3] if puff.size() > 3 else 0.0, puff[2]))
	layers = layer
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_density(1.0)


func set_density(value: float) -> void:
	visible = value > 0.01
	_material.set_shader_parameter("density", value)


func advance(delta: float) -> void:
	_clock += delta
	_material.set_shader_parameter("clock", _clock)


## Rauchfahne aus Teilchen, die in der Welt stehen bleiben, während der Zug weiterfährt.
static func plume(amount: int, seconds: float, size: float, color: Color) -> CPUParticles3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.particles_anim_h_frames = 2
	material.particles_anim_v_frames = 2
	material.albedo_texture = PUFFS
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	quad.material = material
	var plume := CPUParticles3D.new()
	plume.mesh = quad
	plume.amount = amount
	plume.lifetime = seconds
	plume.local_coords = false
	plume.direction = Vector3.UP
	plume.spread = 9.0
	plume.gravity = Vector3.ZERO
	plume.initial_velocity_min = 0.5
	plume.initial_velocity_max = 0.75
	plume.angle_max = 360.0
	plume.anim_offset_max = 1.0
	var growth := Curve.new()
	growth.add_point(Vector2(0, 0.18))
	growth.add_point(Vector2(1, 1.0))
	plume.scale_amount_curve = growth
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.add_point(0.08, color)
	fade.set_color(fade.get_point_count() - 1, Color(color.lightened(0.15), 0.0))
	plume.color_ramp = fade
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.custom_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 9, 12))
	return plume
